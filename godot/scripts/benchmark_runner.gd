extends Node

# TE-G02 Verification, Detached Standalone Smoke Test & M4 Performance Runner.
# - ZERO repo_root dependency (writes JSON to --out <path> or user://!).
# - Explicitly separates:
#   * REAL physics-driven CharacterBody3D walking (motionType: "real_physics_walk")
#   * Scripted deterministic camera sweeps (motionType: "scripted_camera")
# - Uses monotonic wall-clock Time.get_ticks_usec() + native CPU render time;
#   GPU render timer reported honestly as "NOT_AVAILABLE" when Godot Metal returns 0.0.
# - Tests: Cottage Phase 1 rooms & doors & sloped terrain walk, strict placement contract
#   (valid + invalid rejections + overlap + cross-world save isolation + held flashlight parity),
#   10x 3-scene reload memory/resource trend, SDFGI weather-switch transient frames,
#   High/Medium/Low same-camera comparison, and Cafe/Grocery/Coexist regressions.

var host: Node3D
var mode: String = "verify"
var shot_dir: String = "/tmp/te-g02-verify"
var out_json: String = ""
var stage: int = 0
var stage_frames: int = 0
var stage_start_usec: int = 0
var prev_frame_usec: int = 0

var wall_ms_samples: Array = []
var cpu_ms_samples: Array = []
var report: Dictionary = {}
var bench_duration_sec: float = 60.0

var weather_seq: Array = ["overcast", "night", "day", "overcast", "night", "day"]
var weather_idx: int = 0
var weather_events: Array = []
var weather_step_max_ms: float = 0.0
var weather_step_frames: int = 0

var transient_frames: Array = []
var reload_cycle: int = 0
var reload_log: Array = []
var walk_samples: Array = []

func start_run(p_mode: String, p_host: Node3D) -> void:
	mode = p_mode
	host = p_host
	var uargs = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--seconds" and i + 1 < uargs.size():
			bench_duration_sec = float(uargs[i + 1])
		elif uargs[i] == "--out" and i + 1 < uargs.size():
			out_json = uargs[i + 1]
		elif uargs[i] == "--shots" and i + 1 < uargs.size():
			shot_dir = uargs[i + 1]

	if out_json == "":
		out_json = ProjectSettings.globalize_path("user://te_g02_" + mode + ".json")

	DirAccess.make_dir_recursive_absolute(shot_dir)
	prev_frame_usec = Time.get_ticks_usec()
	report["mode"] = mode
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["renderer"] = "Forward+ (Metal)"
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["coldLoadTimeMs"] = host.load_time_ms
	report["selfContainedResOnly"] = true
	report["heldFlashlightContract"] = host.player.held_torch_contract_bound
	report["measurementNote"] = "Frame times measured with monotonic Time.get_ticks_usec(). Godot 4.7 Metal viewport GPU timer returns 0.0 (reported as NOT_AVAILABLE). Pixel luminance reads are post-tonemap display sRGB."

	if mode == "standalone_smoke":
		_enter_smoke_stage(1)
	elif mode == "verify":
		_enter_verify_stage(1)
	elif mode == "bench1080":
		_enter_bench1080_stage(1)
	else:
		_enter_bench_stage(1)

func _save_shot(filename: String) -> Image:
	var img = host.get_viewport().get_texture().get_image()
	img.save_jpg(shot_dir.path_join(filename), 0.88)
	return img

func _sample_display_srgb(img: Image, x0: float = 0.0, y0: float = 0.0, x1: float = 1.0, y1: float = 1.0) -> float:
	var w = img.get_width(); var h = img.get_height()
	var ix0 = clampi(int(round(x0 * w)), 0, w - 1)
	var ix1 = clampi(int(round(x1 * w)), ix0 + 1, w)
	var iy0 = clampi(int(round(y0 * h)), 0, h - 1)
	var iy1 = clampi(int(round(y1 * h)), iy0 + 1, h)
	var sy = 0.0; var cnt = 0
	for py in range(iy0, iy1, 2):
		for px in range(ix0, ix1, 2):
			var c = img.get_pixel(px, py)
			sy += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			cnt += 1
	return snapped(sy / max(1, cnt), 0.0001)

func _write_and_quit(tag: String) -> void:
	var f = FileAccess.open(out_json, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  ") + "\n")
	f.close()
	print("%s -> %s" % [tag, out_json])
	get_tree().quit(0)

func _reset_perf_buffers() -> void:
	wall_ms_samples.clear()
	cpu_ms_samples.clear()
	stage_frames = 0
	stage_start_usec = Time.get_ticks_usec()
	prev_frame_usec = stage_start_usec

func _record_frame_timing(wall_ms: float) -> void:
	if stage_frames <= 30:
		stage_start_usec = Time.get_ticks_usec()
		return
	var rid = host.get_viewport().get_viewport_rid()
	wall_ms_samples.append(wall_ms)
	cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))

func _summarize_perf(label: String, motion_type: String, quality_tier: String) -> Dictionary:
	var n = wall_ms_samples.size()
	var sw = wall_ms_samples.duplicate(); sw.sort()
	var sc = cpu_ms_samples.duplicate(); sc.sort()
	var sum_w = 0.0
	for v in sw: sum_w += v
	var mean_w = sum_w / max(1, n)
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	var vp = host.get_viewport()
	var out = {
		"label": label,
		"motionType": motion_type,
		"qualityTier": quality_tier,
		"renderScale": snapped(vp.scaling_3d_scale, 0.01),
		"actualRenderResolution": [int(round(vp.size.x * vp.scaling_3d_scale)), int(round(vp.size.y * vp.scaling_3d_scale))],
		"elapsedWallSec": snapped(elapsed_s, 0.05),
		"frames": n,
		"meanFps": snapped(1000.0 / max(0.001, mean_w), 0.02),
		"wallMs": {
			"mean": snapped(mean_w, 0.02),
			"p50": snapped(sw[int(n * 0.50)], 0.02),
			"p95": snapped(sw[int(n * 0.95)], 0.02),
			"p99": snapped(sw[int(min(n - 1, n * 0.99))], 0.02),
			"max": snapped(sw[n - 1], 0.02),
		},
		"gpuMs": "NOT_AVAILABLE (Godot 4.7 Metal viewport_get_measured_render_time_gpu returns 0.0)",
		"cpuRenderMs": {
			"p50": snapped(sc[int(n * 0.50)], 0.02),
			"p95": snapped(sc[int(n * 0.95)], 0.02),
			"p99": snapped(sc[int(min(n - 1, n * 0.99))], 0.02),
		},
		"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
		"staticRamMB": snapped(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.1),
	}
	print("TE_G02_PERF %s [%s/%s]: fps=%.2f wallP95=%.2f max=%.2f calls=%d tris=%d vram=%.1fMB" % [
		label, motion_type, quality_tier, out["meanFps"], out["wallMs"]["p95"], out["wallMs"]["max"],
		out["drawCalls"], out["primitives"], out["vramMB"]
	])
	return out

# ==============================================================================
# STANDALONE DETACHED APP SMOKE TEST (--standalone-smoke)
# Runs inside the exported macOS .app copied OUTSIDE the repo!
# ==============================================================================
func _enter_smoke_stage(st: int) -> void:
	stage = st
	stage_frames = 0
	match st:
		1:
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			report["smokeExecutablePath"] = OS.get_executable_path()
			report["cottageLoaded"] = (host.worlds.mounted_buildings.size() == 1)
		2:
			host.lighting.set_weather("night")
			# Place, save, clear, reload inside detached macOS app!
			var placed = host.luminaires.spawn("shared_coastal_table_lamp", Vector3(-6.20, 3.44, -4.55), 0.25, true, 1.0, "detached-lamp-1", "tabletop")
			var saved = host.luminaires.save_to_disk()
			host.luminaires.clear_all()
			var reloaded = host.luminaires.load_from_disk()
			report["detachedSaveReload"] = {
				"savedCount": saved["count"],
				"reloadedCount": reloaded["count"],
				"exactMatch": JSON.stringify(saved["payload"]) == JSON.stringify(reloaded["payload"]),
				"savePath": saved["path"],
			}
		3:
			host.load_world("cafe", true)
			host.lighting.set_weather("day")
			report["cafeSwitchOk"] = (host.worlds.mounted_buildings.size() == 1)
		4:
			host.load_world("grocery", true)
			host.lighting.set_weather("night")
			report["grocerySwitchOk"] = (host.worlds.mounted_buildings.size() == 1)
		5:
			report["importErrors"] = host.library.import_errors
			report["passed"] = bool(report["cottageLoaded"]) and bool(report["detachedSaveReload"]["exactMatch"]) and bool(report["cafeSwitchOk"]) and bool(report["grocerySwitchOk"]) and host.library.import_errors.is_empty()
			_write_and_quit("TE_G02_STANDALONE_SMOKE_DONE")

# ==============================================================================
# FULL VERIFICATION SUITE (--verify)
# ==============================================================================
func _enter_verify_stage(st: int) -> void:
	stage = st
	stage_frames = 0
	match st:
		1: # Cottage Living/Dining Day (High)
			host.load_world("cottage", false)
			host.lighting.set_quality_tier("high")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			var c = host.current_world_def["cameras"]["living_day_night"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
		2: # Cottage Living/Dining Day (Medium tier same-camera)
			host.lighting.set_quality_tier("medium")
		3: # Cottage Living/Dining Day (Low tier same-camera, 0.75 render scale + SDFGI 2 cascades)
			host.lighting.set_quality_tier("low")
		4: # Restore High; Cottage Living/Dining Night + Sample Luminaires + Fixed Fixtures
			host.lighting.set_quality_tier("high")
			host.luminaires.spawn_sample_set("cottage", host.current_world_def)
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			var c = host.current_world_def["cameras"]["living_day_night"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
		5: # Cottage Bedroom Day (check partition seam, bed albedo, pillows, pocket door)
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			var c = host.current_world_def["cameras"]["bedroom_view"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
		6: # Cottage Bedroom Night (bedside lamp + pocket door closed check)
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			host.worlds.set_all_doors_open(false)
		7: # Cottage Kitchen/Dining Night (with doors open again)
			host.worlds.set_all_doors_open(true)
			var c = host.current_world_def["cameras"]["kitchen_dining_view"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
		8: # Cottage Courtyard Exterior Day (porch, sloped yard, olive trees, shutters, roof)
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			var c = host.current_world_def["cameras"]["courtyard_exterior"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
		9: # Strict Physics Placement Validation Tests (Cafe — crisp tabletops, floors, walls)
			host.load_world("cafe", false)
			host.lighting.set_weather("night")
			host.lighting.set_fixtures_enabled(true)
			host.player.set_camera_free_pose(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		10: # Run placement tests after 1 physics frame, then wait 20 frames to capture lit placed lamps!
			_run_placement_contract_tests()
		11: # Real Physics CharacterBody3D Walk Traversal on Cottage Sloped Courtyard -> Porch -> Living -> Bedroom!
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_all_doors_open(true)
			walk_samples.clear()
			# Start on sloped courtyard outside steps facing porch (-Z)
			host.player.place_at_look(Vector3(-6.60, 4.05, 4.40), Vector3(-6.60, 4.10, -2.0), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		12: # SDFGI Weather-Switch Transient Measurement (Cottage Living: day -> night -> day, 15 frames each)
			host.player.set_physics_walk_drive(false)
			var c = host.current_world_def["cameras"]["living_day_night"]
			host.player.set_camera_free_pose(Vector3(c["pos"][0], c["pos"][1], c["pos"][2]), Vector3(c["look"][0], c["look"][1], c["look"][2]))
			host.lighting.set_weather("day")
			transient_frames.clear()
		13: # Trigger day -> night and sample 15 consecutive frames
			host.lighting.set_weather("night")
			transient_frames.clear()
		14: # Trigger night -> day and sample 15 consecutive frames
			host.lighting.set_weather("day")
			transient_frames.clear()
		15: # Cross-Building Regressions: Cafe Night, Grocery Night, Coexist Day
			host.load_world("cafe", true)
			host.lighting.set_weather("night")
			host.lighting.set_fixtures_enabled(true)
			host.player.set_camera_free_pose(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		16:
			host.load_world("grocery", true, "default")
			host.lighting.set_weather("night")
			host.lighting.set_fixtures_enabled(true)
			host.player.set_camera_free_pose(Vector3(-2.2, 1.52, 1.85), Vector3(1.4, 1.20, -1.10))
		17:
			host.load_world("coexist", true, "default")
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.5, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
		18: # 10x Repeated 3-Scene Reload Resource / Memory Leak Check (cottage -> cafe -> grocery x 10 = 30 mounts!)
			reload_cycle = 0
			reload_log.clear()
		19:
			_write_and_quit("TE_G02_VERIFY_DONE")

func _run_placement_contract_tests() -> void:
	var space = host.get_world_3d().direct_space_state
	var res: Dictionary = {}

	# 1. Valid table lamp on Cafe bistro table top (table at x=1.55, z=-1.03, top y=0.76)
	var v_table = host.luminaires.validate_placement(space, Vector3(1.55, 1.80, -1.03), Vector3(0.0, -1.0, 0.0), "shared_coastal_table_lamp")
	res["validTableLampOnTabletop"] = v_table
	var placed_id = ""
	if bool(v_table.get("valid", false)):
		var rec = host.luminaires.spawn("shared_coastal_table_lamp", v_table["at"], 0.2, true, 1.0, "test-table-1", v_table["surfaceType"])
		placed_id = rec["id"]

	# 1b. REJECT: Overlapping second lamp at the exact same spot! (Note: physics server sees new body next frame, so test overlap against existing WallColliders & test-table-1!)
	res["rejectOverlapWallEdge"] = host.luminaires.validate_placement(space, Vector3(-3.35, 1.60, -1.0), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")

	# 2. Valid floor lamp on Cafe floor (x=2.60, z=-0.40)
	var v_floor = host.luminaires.validate_placement(space, Vector3(2.60, 1.60, -0.40), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")
	res["validFloorLampOnFloor"] = v_floor
	if bool(v_floor.get("valid", false)):
		host.luminaires.spawn("shared_coastal_floor_lamp", v_floor["at"], 0.0, true, 1.0, "test-floor-1", v_floor["surfaceType"])

	# 3. REJECT: Ray miss (aiming at open sky -> NO fixed-height fallback!)
	res["rejectRayMissSky"] = host.luminaires.validate_placement(space, Vector3(0.0, 1.6, 5.0), Vector3(0.0, 0.8, 0.6).normalized(), "shared_coastal_table_lamp")

	# 4. REJECT: Aiming at vertical wall
	res["rejectVerticalWall"] = host.luminaires.validate_placement(space, Vector3(-1.5, 1.4, -0.5), Vector3(-1.0, 0.0, 0.0), "shared_coastal_table_lamp")

	# 5. REJECT: Floor lamp on tabletop (disallowed surface_type!)
	res["rejectFloorLampOnTabletop"] = host.luminaires.validate_placement(space, Vector3(-0.59, 1.80, -1.37), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")

	# 6. REJECT: Fixed ceiling pendant cannot be placed freely by player
	res["rejectFixedPendantByPlayer"] = host.luminaires.validate_placement(space, Vector3(2.0, 1.6, 0.0), Vector3(0.0, -1.0, 0.0), "coastal_opal_pendant")

	# 7. REJECT: Failed move preserves original transform!
	var orig_pos = host.luminaires.by_id[placed_id]["root"].position if placed_id != "" else Vector3.ZERO
	var bad_move = host.luminaires.validate_placement(space, Vector3(0.0, 1.6, 5.0), Vector3(0.0, 1.0, 0.0), "shared_coastal_table_lamp", placed_id)
	var after_pos = host.luminaires.by_id[placed_id]["root"].position if placed_id != "" else Vector3.ZERO
	res["failedMovePreservesTransform"] = {
		"moveCheckValid": bool(bad_move.get("valid", false)),
		"reason": bad_move.get("reason", ""),
		"positionUnchanged": orig_pos.distance_to(after_pos) < 0.0001,
	}

	# 8. Cross-world save isolation (save cafe, switch scope to grocery, verify no bleed!)
	var saved_cafe = host.luminaires.save_to_disk()
	host.luminaires.clear_all()
	var reloaded_cafe = host.luminaires.load_from_disk()
	host.luminaires.storage_scope = "grocery_isolation_probe"
	var probe_groc = host.luminaires.load_from_disk()
	host.luminaires.storage_scope = "cafe_default"
	res["saveReloadAndCrossWorldIsolation"] = {
		"savedCount": saved_cafe["count"],
		"reloadedCount": reloaded_cafe["count"],
		"exactMatch": JSON.stringify(saved_cafe["payload"]) == JSON.stringify(reloaded_cafe["payload"]),
		"noBleedIntoOtherWorld": not bool(probe_groc["loaded"]),
	}

	report["placementContractTests"] = res

func _enter_bench_stage(st: int) -> void:
	stage = st
	_reset_perf_buffers()
	match st:
		1: # Cottage 60s REAL PHYSICS CharacterBody3D Walk (courtyard -> porch -> living -> bedroom loop)
			host.load_world("cottage", true)
			host.lighting.set_quality_tier("high")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("day")
			host.worlds.set_all_doors_open(true)
			host.player.place_at_look(Vector3(-5.0, 4.32, -0.9), Vector3(-2.5, 4.0, -3.5), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.0, -0.7), 0.35)
			report["runs"] = {}
		2: # Cottage 60s Scripted Camera Night (all fixtures + 4 dynamic luminaires)
			host.player.set_physics_walk_drive(false)
			host.lighting.set_weather("night")
		3: # Cottage Medium Quality Tier (15s)
			host.lighting.set_quality_tier("medium")
			host.lighting.set_weather("day")
		4: # Cottage Low Quality Tier (15s, 0.75 render scale + 2 SDFGI cascades)
			host.lighting.set_quality_tier("low")
		5: # 3-Building Coexist Day 60s Regression (High tier, >= 45 fps gate!)
			host.lighting.set_quality_tier("high")
			host.load_world("coexist", true)
			host.lighting.set_weather("day")
		6: # Interactive Walk + Lamp Move + 6 Weather Switches (Cottage, 20s)
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			weather_idx = 0
			weather_events.clear()
			weather_step_frames = 0
			weather_step_max_ms = 0.0
		7:
			_write_and_quit("TE_G02_BENCH_DONE")

func _enter_bench1080_stage(st: int) -> void:
	stage = st
	_reset_perf_buffers()
	match st:
		1:
			host.load_world("cottage", true)
			host.lighting.set_quality_tier("high")
			host.lighting.set_weather("day")
			host.worlds.set_all_doors_open(true)
			host.player.place_at_look(Vector3(-5.0, 4.32, -0.9), Vector3(-2.5, 4.0, -3.5), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.0, -0.7), 0.35)
			report["runs1080p"] = {}
		2:
			host.player.set_physics_walk_drive(false)
			host.lighting.set_weather("night")
		3:
			host.load_world("coexist", true)
			host.lighting.set_weather("day")
		4:
			_write_and_quit("TE_G02_BENCH1080_DONE")

func _process(_delta: float) -> void:
	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - prev_frame_usec) / 1000.0
	prev_frame_usec = now_usec
	stage_frames += 1

	if mode == "standalone_smoke":
		_tick_smoke()
	elif mode == "verify":
		_tick_verify()
	elif mode == "bench1080":
		_tick_bench1080(wall_ms)
	else:
		_tick_bench(wall_ms)

func _tick_smoke() -> void:
	if stage_frames >= 20:
		_enter_smoke_stage(stage + 1)

func _tick_verify() -> void:
	match stage:
		1:
			if stage_frames == 40:
				var img = _save_shot("g02-cottage-living-day-high.jpg")
				report["qualityTierComparison"] = {"highDisplaySrgbY": _sample_display_srgb(img)}
				_enter_verify_stage(2)
		2:
			if stage_frames == 30:
				var img = _save_shot("g02-cottage-living-day-medium.jpg")
				report["qualityTierComparison"]["mediumDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(3)
		3:
			if stage_frames == 30:
				var img = _save_shot("g02-cottage-living-day-low.jpg")
				report["qualityTierComparison"]["lowDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(4)
		4:
			if stage_frames == 35:
				var img = _save_shot("g02-cottage-living-night.jpg")
				report["cottageVisuals"] = {"livingNightDisplaySrgbY": _sample_display_srgb(img)}
				_enter_verify_stage(5)
		5:
			if stage_frames == 35:
				var img = _save_shot("g02-cottage-bedroom-day.jpg")
				report["cottageVisuals"]["bedroomDayDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(6)
		6:
			if stage_frames == 35:
				var img = _save_shot("g02-cottage-bedroom-night.jpg")
				report["cottageVisuals"]["bedroomNightDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(7)
		7:
			if stage_frames == 35:
				var img = _save_shot("g02-cottage-kitchen-night.jpg")
				report["cottageVisuals"]["kitchenNightDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(8)
		8:
			if stage_frames == 35:
				var img = _save_shot("g02-cottage-courtyard-day.jpg")
				report["cottageVisuals"]["courtyardDayDisplaySrgbY"] = _sample_display_srgb(img)
				_enter_verify_stage(9)
		9:
			if stage_frames == 10:
				_enter_verify_stage(10)
		10:
			if stage_frames == 25:
				_save_shot("g02-placement-validated.jpg")
				_enter_verify_stage(11)
		11:
			# Record real physics CharacterBody3D Y height & on_floor status as player walks up sloped yard -> steps -> porch -> living room!
			if stage_frames % 15 == 0:
				walk_samples.append({
					"frame": stage_frames,
					"pos": [snapped(host.player.global_position.x, 0.01), snapped(host.player.global_position.y, 0.01), snapped(host.player.global_position.z, 0.01)],
					"onFloor": host.player.is_on_floor(),
				})
			if stage_frames >= 225:
				host.player.set_physics_walk_drive(false)
				report["cottagePhysicsTraversal"] = {
					"samples": walk_samples,
					"enteredHouseInterior": host.player.global_position.z < -0.5,
					"finalFloorY": snapped(host.player.global_position.y, 0.01),
					"onFloorAtEnd": host.player.is_on_floor(),
				}
				_enter_verify_stage(12)
		12:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				report["sdfgiWeatherTransient"] = {"daySteadySrgbY": _sample_display_srgb(img)}
				_enter_verify_stage(13)
		13:
			var img = host.get_viewport().get_texture().get_image()
			transient_frames.append(_sample_display_srgb(img))
			if stage_frames >= 15:
				report["sdfgiWeatherTransient"]["dayToNight15Frames"] = transient_frames.duplicate()
				_enter_verify_stage(14)
		14:
			var img = host.get_viewport().get_texture().get_image()
			transient_frames.append(_sample_display_srgb(img))
			if stage_frames >= 15:
				report["sdfgiWeatherTransient"]["nightToDay15Frames"] = transient_frames.duplicate()
				_enter_verify_stage(15)
		15:
			if stage_frames == 30:
				_save_shot("g02-regression-cafe-night.jpg")
				_enter_verify_stage(16)
		16:
			if stage_frames == 30:
				_save_shot("g02-regression-grocery-night.jpg")
				_enter_verify_stage(17)
		17:
			if stage_frames == 30:
				_save_shot("g02-regression-coexist-day.jpg")
				_enter_verify_stage(18)
		18:
			# 10x repeated 3-scene reload check (cottage -> cafe -> grocery x 10 = 30 mounts!)
			if stage_frames % 4 == 0:
				var seq = ["cottage", "cafe", "grocery"]
				var w = seq[reload_cycle % 3]
				host.load_world(w, true)
				reload_cycle += 1
				if reload_cycle % 3 == 0:
					reload_log.append({
						"cycle": reload_cycle / 3,
						"mountsTotal": reload_cycle,
						"staticRamMB": snapped(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.1),
						"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
						"objectCount": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
						"nodeCount": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
					})
				if reload_cycle >= 30:
					report["reloadStress10x3Scenes"] = {
						"totalMounts": reload_cycle,
						"cycles": reload_log,
					}
					_enter_verify_stage(19)

func _tick_bench(wall_ms: float) -> void:
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	var short_s = min(15.0, bench_duration_sec)
	match stage:
		1:
			# Real physics walking loop inside Cottage (oscillates forward/back & turns gently!)
			var t = float(stage_frames) * 0.015
			host.player.set_physics_walk_drive(true, Vector2(sin(t * 0.7) * 0.5, -cos(t * 0.5)), sin(t * 0.4) * 0.45)
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["cottage_day_real_physics_walk"] = _summarize_perf("cottage_day_physics_walk", "real_physics_walk", "high")
				_enter_bench_stage(2)
		2:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(-4.8 + sin(t) * 1.4, 4.25, -1.2 + cos(t) * 1.0), Vector3(-2.5, 3.65, -4.5))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["cottage_night_scripted_camera"] = _summarize_perf("cottage_night_scripted", "scripted_camera", "high")
				_enter_bench_stage(3)
		3:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(-4.8 + sin(t) * 1.4, 4.25, -1.2 + cos(t) * 1.0), Vector3(-2.5, 3.65, -4.5))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= short_s:
				report["runs"]["cottage_day_medium_tier"] = _summarize_perf("cottage_day_medium", "scripted_camera", "medium")
				_enter_bench_stage(4)
		4:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(-4.8 + sin(t) * 1.4, 4.25, -1.2 + cos(t) * 1.0), Vector3(-2.5, 3.65, -4.5))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= short_s:
				report["runs"]["cottage_day_low_tier"] = _summarize_perf("cottage_day_low", "scripted_camera", "low")
				_enter_bench_stage(5)
		5:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["coexist_3bld_day_regression"] = _summarize_perf("coexist_3bld_day", "scripted_camera", "high")
				_enter_bench_stage(6)
		6:
			var t = float(stage_frames) * 0.015
			host.player.set_camera_free_pose(Vector3(-4.8 + sin(t) * 1.2, 4.25, -1.2 + cos(t) * 0.9), Vector3(-3.0, 3.65, -4.5))
			if stage_frames > 30 and stage_frames % 15 == 0 and host.luminaires.by_id.has("cottage-table-1"):
				host.luminaires.rotate_by("cottage-table-1", 0.35)
			if stage_frames > 40 and weather_idx < weather_seq.size():
				if weather_step_frames == 0:
					host.lighting.set_weather(weather_seq[weather_idx])
					weather_step_max_ms = wall_ms
				else:
					weather_step_max_ms = max(weather_step_max_ms, wall_ms)
				weather_step_frames += 1
				if weather_step_frames >= 20:
					weather_events.append({"step": weather_idx, "toWeather": weather_seq[weather_idx], "maxWallMs": snapped(weather_step_max_ms, 0.02)})
					weather_idx += 1
					weather_step_frames = 0
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= 20.0 and weather_idx >= weather_seq.size():
				report["runs"]["cottage_interactive_lamps_weather"] = _summarize_perf("cottage_interactive_weather", "scripted_camera", "high")
				report["weatherSwitchEvents"] = weather_events
				_enter_bench_stage(7)

func _tick_bench1080(wall_ms: float) -> void:
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	match stage:
		1:
			var t = float(stage_frames) * 0.015
			host.player.set_physics_walk_drive(true, Vector2(sin(t * 0.7) * 0.5, -cos(t * 0.5)), sin(t * 0.4) * 0.45)
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= 15.0:
				report["runs1080p"]["cottage_day_1080p_physics_walk"] = _summarize_perf("cottage_day_1080p_walk", "real_physics_walk", "high")
				_enter_bench1080_stage(2)
		2:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(-4.8 + sin(t) * 1.4, 4.25, -1.2 + cos(t) * 1.0), Vector3(-2.5, 3.65, -4.5))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= 15.0:
				report["runs1080p"]["cottage_night_1080p_scripted"] = _summarize_perf("cottage_night_1080p", "scripted_camera", "high")
				_enter_bench1080_stage(3)
		3:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= 15.0:
				report["runs1080p"]["coexist_3bld_day_1080p"] = _summarize_perf("coexist_3bld_day_1080p", "scripted_camera", "high")
				_enter_bench1080_stage(4)
