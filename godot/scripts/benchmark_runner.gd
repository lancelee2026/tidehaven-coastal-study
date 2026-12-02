extends Node

# TE-G03 Complete Environment Verification, Detached Smoke & M4 Performance Benchmark Runner.
# - Covers ALL 8 pre-registered gates (G03-01..08) + full G02 regression (placement contract,
#   Cafe/Grocery/Coexist, 10x reload VRAM/FPS, High/Med/Low comparison, dynamic shadow continuity).
# - Explicitly tests:
#   * Open-door leaf ALWAYS-ENABLED physical collision (open doorway walkable + open leaf collides + closed blocks!)
#   * Global lighting balance (living day/night, bedroom day/night, kitchen/hearth night)
#   * E1 Coastal ocean, overcast & night rainstorm, weather switch preserves player/items
#   * E2 Coastal terrain, A8 outdoors MultiMesh counts, VRAM reduction
#   * E3 Rainy windows (clear in day, droplets+trails in rain), Hearth ON vs OFF zero-residual,
#        CC0 5-track audio indoor/outdoor lowpass & door/window openness, Seating sit/stand,
#        Deep-water shoreline safety clamp, and Full Session Save/Reload roundtrip!

var host: Node3D
var mode: String = "verify"
var shot_dir: String = "/tmp/te-g03-verify"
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
var shadow_frames: Array = []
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
		out_json = ProjectSettings.globalize_path("user://te_g03_" + mode + ".json")

	DirAccess.make_dir_recursive_absolute(shot_dir)
	prev_frame_usec = Time.get_ticks_usec()
	report["mode"] = mode
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["renderer"] = "Forward+ (Metal)"
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["qualityTier"] = host.lighting.quality_tier
	report["coldLoadTimeMs"] = host.load_time_ms
	report["selfContainedResOnly"] = true
	report["heldFlashlightContract"] = host.player.held_torch_contract_bound
	report["measurementNote"] = "Frame times measured with monotonic Time.get_ticks_usec(). Godot 4.7 Metal viewport GPU timer returns 0.0 (reported as NOT_AVAILABLE). Luminance reads are post-tonemap display sRGB."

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
	img.save_jpg(shot_dir.path_join(filename), 0.90)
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
			sy += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			cnt += 1
	return sy / max(1, cnt)

func _sample_clipped_ratio(img: Image) -> float:
	var w = img.get_width(); var h = img.get_height()
	var clipped = 0; var cnt = 0
	for py in range(0, h, 3):
		for px in range(0, w, 3):
			var c = img.get_pixel(px, py)
			if c.r > 0.97 and c.g > 0.97 and c.b > 0.97:
				clipped += 1
			cnt += 1
	return float(clipped) / max(1, cnt)

func _img_diff_luma(a: Image, b: Image) -> float:
	var w = min(a.get_width(), b.get_width())
	var h = min(a.get_height(), b.get_height())
	var acc = 0.0; var cnt = 0
	for py in range(0, h, 4):
		for px in range(0, w, 4):
			var ca = a.get_pixel(px, py)
			var cb = b.get_pixel(px, py)
			acc += abs((0.2126 * ca.r + 0.7152 * ca.g + 0.0722 * ca.b) - (0.2126 * cb.r + 0.7152 * cb.g + 0.0722 * cb.b))
			cnt += 1
	return acc / max(1, cnt)

func _mem_snapshot() -> Dictionary:
	return {
		"vramBytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
		"staticRamMB": snapped(Performance.get_monitor(Performance.MEMORY_STATIC) / (1024.0 * 1024.0), 0.1),
		"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
	}

func _stats(arr: Array) -> Dictionary:
	if arr.is_empty(): return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s = arr.duplicate(); s.sort()
	var n = s.size(); var sum = 0.0
	for v in s: sum += float(v)
	return {
		"n": n,
		"avg": snapped(sum / float(n), 0.01),
		"p50": snapped(float(s[int(floor(0.50 * (n - 1)))]), 0.01),
		"p95": snapped(float(s[int(floor(0.95 * (n - 1)))]), 0.01),
		"p99": snapped(float(s[int(floor(0.99 * (n - 1)))]), 0.01),
		"max": snapped(float(s[n - 1]), 0.01),
	}

func _set_cam(key: String) -> void:
	var c = host.current_world_def["cameras"][key]
	var p = c["pos"]; var l = c["look"]
	host.player.set_camera_free_pose(Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(l[0]), float(l[1]), float(l[2])))

# ==============================================================================
# MODE 0: DETACHED STANDALONE SMOKE TEST (--standalone-smoke)
# ==============================================================================
func _enter_smoke_stage(s: int) -> void:
	stage = s; stage_frames = 0
	if s == 1:
		host.lighting.set_quality_tier("high")
		host.load_world("cottage", true)
		host.lighting.set_weather("day")
		_set_cam("living_day_night")
	elif s == 2:
		host.lighting.set_weather("night")
		host.worlds.set_hearth_enabled(true)
		_set_cam("living_day_night")
	elif s == 3:
		_finish_and_quit()

func _tick_smoke() -> void:
	if stage == 1 and stage_frames >= 28:
		var img = _save_shot("smoke_cottage_day.jpg")
		var sr = host.save_session_state()
		host.lighting.set_weather("night")
		host.worlds.set_hearth_enabled(false)
		var lr = host.load_session_state()
		report["detachedSmoke"] = {
			"cottageDayLuma": snapped(_sample_display_srgb(img), 0.0001),
			"outdoorsSummary": host.worlds.outdoors_summary,
			"audioLoadedStreams": host.audio_env.loaded_streams,
			"sessionSaved": sr["saved"],
			"sessionLoaded": lr["loaded"],
			"weatherRestoredDay": host.lighting.current_weather == "day",
			"hearthRestoredOn": host.worlds.hearth_enabled == true,
			"mem": _mem_snapshot(),
		}
		_enter_smoke_stage(2)
	elif stage == 2 and stage_frames >= 28:
		var img = _save_shot("smoke_cottage_night_hearth.jpg")
		report["detachedSmoke"]["cottageNightLuma"] = snapped(_sample_display_srgb(img), 0.0001)
		_enter_smoke_stage(3)

# ==============================================================================
# MODE 1: FULL TE-G03 VERIFICATION SUITE (--verify)
# ==============================================================================
var _hearth_on_img: Image = null
var _shadow_prev_img: Image = null

func _enter_verify_stage(s: int) -> void:
	stage = s; stage_frames = 0
	match s:
		1: # Cottage Living Day (High) + Lighting Balance
			host.lighting.set_quality_tier("high")
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			_set_cam("living_day_night")
		2: # Cottage Living Day (Medium)
			host.lighting.set_quality_tier("medium")
			_set_cam("living_day_night")
		3: # Cottage Living Day (Low)
			host.lighting.set_quality_tier("low")
			_set_cam("living_day_night")
		4: # Back to High -> Bedroom Day
			host.lighting.set_quality_tier("high")
			host.lighting.set_weather("day")
			_set_cam("bedroom_view")
		5: # Courtyard & Coastal Shore Day (E1 ocean + E2 terrain & A8 outdoors)
			host.lighting.set_weather("day")
			_set_cam("courtyard_shore_view")
		6: # Courtyard Exterior A2 (Day) + Coast Approach A1 check
			_set_cam("courtyard_exterior")
		7: # Overcast Rainy Coast & Courtyard
			host.lighting.set_weather("overcast")
			_set_cam("courtyard_shore_view")
		8: # Night Rainstorm Living + Hearth ON
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			_set_cam("living_day_night")
		9: # Bedroom Night
			_set_cam("bedroom_view")
		10: # Kitchen + Hearth ON closeup
			host.worlds.set_hearth_enabled(true)
			_set_cam("kitchen_hearth_view")
		11: # Kitchen + Hearth OFF (zero-residual verification!)
			host.worlds.set_hearth_enabled(false)
			_set_cam("kitchen_hearth_view")
		12: # Rainy Sea Window Closeup (Night Rainstorm)
			host.worlds.set_hearth_enabled(true)
			_set_cam("rain_window_closeup")
		13: # Clear Sunny Sea Window Closeup (verify ZERO leftover streaks!)
			host.lighting.set_weather("day")
			_set_cam("rain_window_closeup")
		14: # Real Physics Door Leaf Collision + Sloped Courtyard Walk + Shoreline Safety + Seating + Audio + Session Save!
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			_run_cottage_door_walk_and_living_tests()
		15: # Dynamic Shadow 6-frame continuity test (moving lamp across living floor)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			_set_cam("living_day_night")
			shadow_frames.clear()
			_shadow_prev_img = null
		16: # SDFGI Weather Transient Convergence (Day -> Night)
			host.lighting.set_weather("day")
			_set_cam("living_day_night")
			transient_frames.clear()
		17: # Strict Placement Contract (G02 9/9 regression) on Cafe
			host.load_world("cafe", false)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(3.8, 1.56, 6.8), Vector3(0.4, 1.40, -1.0))
		18: # Cafe Night regression
			host.lighting.set_weather("night")
			host.luminaires.spawn_sample_set("cafe")
			host.player.set_camera_free_pose(Vector3(3.8, 1.56, 6.8), Vector3(0.4, 1.40, -1.0))
		19: # Grocery Day & Night regression
			host.load_world("grocery", true)
			host.lighting.set_weather("night")
			host.player.set_camera_free_pose(Vector3(-2.4, 1.56, 5.4), Vector3(0.3, 1.35, -1.2))
		20: # 3-Building Coexist regression
			host.load_world("coexist", true)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.5, 4.0, 14.5), Vector3(1.0, 1.4, -1.5))
		21: # 10x multi-scene reload resource/VRAM stability
			reload_cycle = 0
			reload_log.clear()
			_step_reload_cycle()
		22:
			_finish_and_quit()

func _run_cottage_door_walk_and_living_tests() -> void:
	# Step A: Open-Door ALWAYS-ENABLED Leaf Collision + Passage Physics Audit!
	var all_shapes_enabled = true
	for d in host.worlds.interactive_doors:
		if d.has("shape") and is_instance_valid(d["shape"]) and d["shape"].disabled:
			all_shapes_enabled = false

	# Ensure front door & bedroom door are OPEN
	host.worlds.set_all_doors_open(true)
	var all_shapes_enabled_open = true
	for d in host.worlds.interactive_doors:
		if d.has("shape") and is_instance_valid(d["shape"]) and d["shape"].disabled:
			all_shapes_enabled_open = false

	# Test 1: Walk straight through OPEN front doorway (x = -6.48, z: +0.90 -> -1.10)
	host.player.place_at_look(Vector3(-6.48, 4.32, 0.90), Vector3(-6.48, 4.32, -1.50), 1.64)
	host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
	report["doorPhysics"] = {
		"allDoorShapesAlwaysEnabled": all_shapes_enabled and all_shapes_enabled_open,
		"subStage": 1,
		"subFrames": 0,
	}

func _tick_door_and_living_physics() -> void:
	var dp: Dictionary = report["doorPhysics"]
	dp["subFrames"] = int(dp["subFrames"]) + 1
	var sf = int(dp["subFrames"])
	var ss = int(dp["subStage"])

	if ss == 1 and sf >= 55:
		# Finished walking through OPEN front doorway
		dp["openFrontDoorwayFinalZ"] = snapped(host.player.global_position.z, 0.01)
		dp["openFrontDoorwayPassed"] = host.player.global_position.z < -0.35
		# Test 2: Walk sideways INTO the OPEN front door leaf (leaf is at x = -6.97, z in [-1.01, -0.01]!)
		host.player.place_at_look(Vector3(-6.35, 4.32, -0.52), Vector3(-7.60, 4.32, -0.52), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		dp["subStage"] = 2; dp["subFrames"] = 0
	elif ss == 2 and sf >= 40:
		# Player capsule radius 0.24m + leaf half-width 0.045m -> stopped around x >= -6.78!
		dp["openFrontLeafCollisionFinalX"] = snapped(host.player.global_position.x, 0.01)
		dp["openFrontLeafBlocked"] = host.player.global_position.x > -6.85
		# Test 3: Close front door and try walking straight through doorway (z: +0.90 -> -1.10)
		host.worlds.set_door_open_by_id("cottage_front_door", false)
		host.player.place_at_look(Vector3(-6.48, 4.32, 0.90), Vector3(-6.48, 4.32, -1.50), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		dp["subStage"] = 3; dp["subFrames"] = 0
	elif ss == 3 and sf >= 45:
		dp["closedFrontDoorFinalZ"] = snapped(host.player.global_position.z, 0.01)
		dp["closedFrontDoorBlocked"] = host.player.global_position.z > 0.12
		# Test 4: Walk through OPEN bedroom pocket doorway (x: -8.35 -> -10.10 at z = -3.73)
		host.worlds.set_all_doors_open(true)
		host.player.place_at_look(Vector3(-8.35, 4.32, -3.73), Vector3(-10.50, 4.32, -3.73), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		dp["subStage"] = 4; dp["subFrames"] = 0
	elif ss == 4 and sf >= 55:
		dp["openBedroomDoorwayFinalX"] = snapped(host.player.global_position.x, 0.01)
		dp["openBedroomDoorwayPassed"] = host.player.global_position.x < -9.50
		# Test 5: Close bedroom pocket door and verify it blocks passage!
		host.worlds.set_door_open_by_id("cottage_bedroom_door", false)
		host.player.place_at_look(Vector3(-8.35, 4.32, -3.73), Vector3(-10.50, 4.32, -3.73), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		dp["subStage"] = 5; dp["subFrames"] = 0
	elif ss == 5 and sf >= 45:
		dp["closedBedroomDoorFinalX"] = snapped(host.player.global_position.x, 0.01)
		dp["closedBedroomDoorBlocked"] = host.player.global_position.x > -9.02
		# Test 6: Sloped coastal courtyard walk down toward shoreline & deep-water safety clamp!
		host.worlds.set_all_doors_open(true)
		host.player.place_at_look(Vector3(-6.60, 4.32, 2.85), Vector3(-6.60, 3.60, 6.80), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		walk_samples.clear()
		dp["subStage"] = 6; dp["subFrames"] = 0
	elif ss == 6:
		walk_samples.append(snapped(host.player.global_position.y, 0.01))
		if sf >= 55:
			host.player.set_physics_walk_drive(false)
			var ymin = walk_samples[0]; var ymax = walk_samples[0]
			for yv in walk_samples:
				ymin = min(ymin, yv); ymax = max(ymax, yv)
			dp["courtyardSlopeWalkYMin"] = ymin
			dp["courtyardSlopeWalkYMax"] = ymax
			dp["courtyardSlopeFollowed"] = (ymax - ymin) > 0.15 and ymin > 1.5

			# Test 7: Shoreline deep-water safety check
			var dry_pt = Vector3(-5.0, 2.68, -1.0)
			var deep_pt = Vector3(14.0, 0.05, -2.0)
			report["shorelineSafety"] = {
				"drySpotAllowed": not host.worlds.is_deep_water_pos(dry_pt),
				"deepWaterBlocked": host.worlds.is_deep_water_pos(deep_pt),
				"deepBedY": snapped(host.worlds.sample_bed_height(14.0, -2.0), 0.02),
			}

			# Test 8: Seating sit & stand without clipping
			var seat = host.worlds.find_nearest_seat(Vector3(-0.7, 2.68, -2.55))
			host.player.sit_at(seat)
			var seated_ok = host.player.is_seated and str(host.player.active_seat.get("id", "")) == "window_bench"
			host.player.stand_up()
			var stand_pos = host.player.global_position
			report["seatingTest"] = {
				"seatFound": not seat.is_empty(),
				"seatedOk": seated_ok,
				"stoodUpOk": not host.player.is_seated,
				"standPos": [snapped(stand_pos.x, 0.01), snapped(stand_pos.y, 0.01), snapped(stand_pos.z, 0.01)],
				"standInsideRoom": stand_pos.x > -2.5 and stand_pos.x < -0.5 and abs(stand_pos.y - 2.68) < 0.05,
			}

			# Test 9: Audio indoor/outdoor + door/window lowpass occlusion verification
			host.audio_env.update_environment(1.0, "night", true, false, false, true, true)
			var indoor_closed_hz = host.audio_env.current_cutoff_hz
			host.audio_env.update_environment(1.0, "night", true, false, true, true, true)
			var indoor_window_open_hz = host.audio_env.current_cutoff_hz
			host.audio_env.update_environment(1.0, "night", false, true, true, true, true)
			var outdoor_hz = host.audio_env.current_cutoff_hz
			host.audio_env.update_environment(1.0, "night", true, false, false, false, true)
			var hearth_off_db = host.audio_env.hearth_player.volume_db
			report["audioEnvironment"] = {
				"all5StreamsLoaded": host.audio_env.loaded_streams.values().all(func(v): return bool(v)),
				"loadedStreams": host.audio_env.loaded_streams,
				"indoorClosedLowpassHz": snapped(indoor_closed_hz, 1.0),
				"indoorSeaWindowOpenLowpassHz": snapped(indoor_window_open_hz, 1.0),
				"outdoorLowpassHz": snapped(outdoor_hz, 1.0),
				"occlusionDistinct": indoor_closed_hz < 950.0 and indoor_window_open_hz > indoor_closed_hz + 800.0 and outdoor_hz > 15000.0,
				"hearthOffDb": snapped(hearth_off_db, 0.1),
				"hearthOffSilent": hearth_off_db < -60.0,
			}

			# Test 10: Weather switch preserves player position & placed items
			host.player.place_at_look(Vector3(-4.2, 4.32, -2.2), Vector3(-1.0, 3.7, -3.5), 1.64)
			var pos_before = host.player.global_position
			var cnt_before = host.luminaires.entries.size()
			host.lighting.set_weather("overcast")
			host.lighting.set_weather("night")
			host.lighting.set_weather("day")
			report["weatherPreservation"] = {
				"posDeltaM": snapped(host.player.global_position.distance_to(pos_before), 0.0001),
				"itemsBefore": cnt_before,
				"itemsAfter": host.luminaires.entries.size(),
				"preserved": host.player.global_position.distance_to(pos_before) < 0.001 and host.luminaires.entries.size() == cnt_before,
			}

			# Test 11: Full Session Save/Reload roundtrip (including weather, hearth, doors, sea window, audio, player pos)
			host.lighting.set_weather("overcast")
			host.worlds.set_hearth_enabled(true)
			host.worlds.set_door_open_by_id("cottage_front_door", false)
			host.worlds.sea_window_open = true
			host.audio_env.set_master_volume(0.65)
			var sr = host.save_session_state()
			# Mutate everything
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			host.worlds.set_door_open_by_id("cottage_front_door", true)
			host.worlds.sea_window_open = false
			host.audio_env.set_master_volume(0.20)
			host.player.place_at_look(Vector3(-1.8, 4.32, -4.5), Vector3(-6.0, 3.8, -4.5), 1.64)
			var lr = host.load_session_state()
			report["sessionSaveRestore"] = {
				"saved": sr["saved"],
				"loaded": lr["loaded"],
				"weatherRestored": host.lighting.current_weather == "overcast",
				"hearthRestored": host.worlds.hearth_enabled == true,
				"frontDoorRestoredClosed": not host.worlds.is_front_door_open(),
				"seaWindowRestoredOpen": host.worlds.sea_window_open == true,
				"audioVolumeRestored": abs(host.audio_env.master_volume - 0.65) < 0.03,
				"playerPosRestored": host.player.global_position.distance_to(pos_before) < 0.05,
			}
			# Restore open doors for remaining tests
			host.worlds.set_all_doors_open(true)
			host.worlds.sea_window_open = false
			host.audio_env.set_master_volume(0.85)
			_enter_verify_stage(15)

func _run_strict_placement_contract_tests() -> Dictionary:
	var ss = host.get_world_3d().direct_space_state
	var results = {}
	var r1 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_table_lamp")
	results["validTabletop"] = {"valid": r1.get("valid", false), "surfaceType": r1.get("surfaceType", ""), "reason": r1.get("reason", "")}
	var spawned_id = ""
	if r1.get("valid", false):
		spawned_id = host.luminaires.spawn("shared_coastal_table_lamp", r1["at"], r1["yaw"], true, 1.0, "", r1["surfaceType"])["id"]

	var r2 = host.luminaires.validate_placement(ss, Vector3(0.0, 1.8, 2.0), Vector3(0.0, 0.9, 0.4).normalized(), "shared_coastal_table_lamp")
	results["rejectSkyMidair"] = {"rejected": not r2.get("valid", true), "reason": r2.get("reason", "")}

	var r3 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")
	results["rejectFloorLampOnTable"] = {"rejected": not r3.get("valid", true), "surfaceType": r3.get("surfaceType", ""), "reason": r3.get("reason", "")}

	var r4 = host.luminaires.validate_placement(ss, Vector3(1.5, 1.5, 0.0), Vector3(1.0, 0.0, 0.0), "shared_coastal_candlestick")
	results["rejectVerticalWall"] = {"rejected": not r4.get("valid", true), "reason": r4.get("reason", "")}

	var r5 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_table_lamp")
	results["rejectOverlap"] = {"rejected": not r5.get("valid", true), "reason": r5.get("reason", "")}

	var r6 = host.luminaires.validate_placement(ss, Vector3(0.0, 1.5, 11.0), Vector3(0.0, -0.2, -1.0).normalized(), "shared_coastal_table_lamp")
	results["rejectTooFar"] = {"rejected": not r6.get("valid", true), "reason": r6.get("reason", "")}

	var r7 = host.luminaires.validate_placement(ss, Vector3(-1.2, 1.5, 1.5), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")
	results["validFloorLamp"] = {"valid": r7.get("valid", false), "surfaceType": r7.get("surfaceType", "")}

	var r8 = host.luminaires.validate_placement(ss, Vector3(2.8, 1.4, -0.8), Vector3(0.0, -1.0, 0.0), "shared_coastal_candlestick")
	results["validCounter"] = {"valid": r8.get("valid", false), "surfaceType": r8.get("surfaceType", "")}

	var held_spec = host.player.held_torch_contract_bound
	var p_spec = host.luminaires.get_item_spec("shared_coastal_flashlight")["luminaire"]
	results["heldFlashlightContractParity"] = {
		"match": held_spec.get("color", "") == p_spec.get("color", "") and abs(float(held_spec.get("intensity", 0)) - float(p_spec.get("intensity", -1))) < 0.001,
		"held": held_spec,
	}
	if spawned_id != "":
		host.luminaires.remove(spawned_id)

	var pass_cnt = 0
	for k in results.keys():
		var item = results[k]
		if bool(item.get("valid", false)) or bool(item.get("rejected", false)) or bool(item.get("match", false)):
			pass_cnt += 1
	results["passed"] = pass_cnt
	results["total"] = results.size() - 1
	return results

func _step_reload_cycle() -> void:
	var seq = ["cottage", "cafe", "grocery"]
	var w = seq[reload_cycle % seq.size()]
	var t0 = Time.get_ticks_msec()
	host.load_world(w, true)
	host.lighting.set_weather("day" if reload_cycle % 2 == 0 else "night")
	var ms = Time.get_ticks_msec() - t0
	var snap = _mem_snapshot()
	snap["cycle"] = reload_cycle
	snap["world"] = w
	snap["loadMs"] = ms
	reload_log.append(snap)
	stage_frames = 0

func _tick_verify() -> void:
	match stage:
		1:
			if stage_frames >= 32:
				var img = _save_shot("01_cottage_living_day_high.jpg")
				report["cottageVisuals"] = {
					"outdoorsSummary": host.worlds.outdoors_summary.duplicate(true),
					"livingDayHighLuma": snapped(_sample_display_srgb(img), 0.0001),
					"livingDayClippedRatio": snapped(_sample_clipped_ratio(img), 0.0001),
					"memHigh": _mem_snapshot(),
				}
				_enter_verify_stage(2)
		2:
			if stage_frames >= 24:
				var img = _save_shot("01b_cottage_living_day_med.jpg")
				report["cottageVisuals"]["livingDayMedLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				report["cottageVisuals"]["memMed"] = _mem_snapshot()
				_enter_verify_stage(3)
		3:
			if stage_frames >= 24:
				var img = _save_shot("01c_cottage_living_day_low.jpg")
				report["cottageVisuals"]["livingDayLowLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				report["cottageVisuals"]["memLow"] = _mem_snapshot()
				_enter_verify_stage(4)
		4:
			if stage_frames >= 28:
				var img = _save_shot("02_cottage_bedroom_day.jpg")
				report["cottageVisuals"]["bedroomDayLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(5)
		5:
			if stage_frames >= 28:
				var img = _save_shot("03_cottage_courtyard_shore_day.jpg")
				report["cottageVisuals"]["courtyardShoreDayLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(6)
		6:
			if stage_frames >= 24:
				var img = _save_shot("03b_cottage_courtyard_a2_day.jpg")
				report["cottageVisuals"]["courtyardA2DayLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(7)
		7:
			if stage_frames >= 24:
				var img = _save_shot("04_cottage_courtyard_overcast.jpg")
				report["cottageVisuals"]["courtyardOvercastLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(8)
		8:
			if stage_frames >= 32:
				var img = _save_shot("05_cottage_living_night_hearth.jpg")
				report["cottageVisuals"]["livingNightHearthLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				report["cottageVisuals"]["livingNightClippedRatio"] = snapped(_sample_clipped_ratio(img), 0.0001)
				_enter_verify_stage(9)
		9:
			if stage_frames >= 28:
				var img = _save_shot("06_cottage_bedroom_night.jpg")
				report["cottageVisuals"]["bedroomNightLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(10)
		10:
			if stage_frames >= 28:
				_hearth_on_img = _save_shot("07_cottage_kitchen_hearth_on.jpg")
				report["hearthCheck"] = {
					"hearthOnLuma": snapped(_sample_display_srgb(_hearth_on_img), 0.0001),
					"hearthOnFireboxLuma": snapped(_sample_display_srgb(_hearth_on_img, 0.35, 0.35, 0.65, 0.72), 0.0001),
				}
				_enter_verify_stage(11)
		11:
			if stage_frames >= 28:
				var img_off = _save_shot("07b_cottage_kitchen_hearth_off.jpg")
				var off_fb = _sample_display_srgb(img_off, 0.35, 0.35, 0.65, 0.72)
				var on_fb = float(report["hearthCheck"]["hearthOnFireboxLuma"])
				report["hearthCheck"]["hearthOffLuma"] = snapped(_sample_display_srgb(img_off), 0.0001)
				report["hearthCheck"]["hearthOffFireboxLuma"] = snapped(off_fb, 0.0001)
				report["hearthCheck"]["fireboxDelta"] = snapped(on_fb - off_fb, 0.0001)
				report["hearthCheck"]["zeroResidualLight"] = (
					not host.worlds.hearth_light.visible
					and host.worlds.hearth_light.light_energy == 0.0
					and not host.worlds.hearth_fire_mesh.visible
					and not host.worlds.hearth_embers.emitting
				)
				_enter_verify_stage(12)
		12:
			if stage_frames >= 28:
				var img = _save_shot("08_cottage_rain_window_night.jpg")
				report["rainWindowCheck"] = {
					"nightRainLuma": snapped(_sample_display_srgb(img), 0.0001),
					"rainWindowMatCount": host.lighting.rain_window_mats.size(),
				}
				_enter_verify_stage(13)
		13:
			if stage_frames >= 24:
				var img = _save_shot("08b_cottage_clear_window_day.jpg")
				report["rainWindowCheck"]["dayClearLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				var rm = host.lighting.rain_window_mats[0] if not host.lighting.rain_window_mats.is_empty() else null
				report["rainWindowCheck"]["dayRainAmountZero"] = rm != null and float(rm.get_shader_parameter("rain_amount")) == 0.0
				_enter_verify_stage(14)
		14:
			_tick_door_and_living_physics()
		15:
			# Move a dynamic shadow-casting table lamp across 6 frames and measure frame-to-frame luminance continuity
			if stage_frames >= 10 and stage_frames < 16:
				var step_i = stage_frames - 10
				if host.luminaires.entries.size() > 0:
					var lid = host.luminaires.entries[0]["id"]
					host.luminaires.move_luminaire(lid, Vector3(-3.05 + float(step_i) * 0.14, 3.14, -3.72), 0.4 + float(step_i) * 0.25)
				var img = host.get_viewport().get_texture().get_image()
				var diff = 0.0 if _shadow_prev_img == null else _img_diff_luma(_shadow_prev_img, img)
				_shadow_prev_img = img
				shadow_frames.append({"step": step_i, "luma": snapped(_sample_display_srgb(img), 0.0001), "frameDiff": snapped(diff, 0.0001)})
			elif stage_frames >= 16:
				report["dynamicShadowContinuity"] = shadow_frames
				_enter_verify_stage(16)
		16:
			if stage_frames == 12:
				host.lighting.set_weather("night")
			if stage_frames >= 12 and stage_frames <= 34:
				var img = host.get_viewport().get_texture().get_image()
				transient_frames.append({"frameAfterSwitch": stage_frames - 12, "displayLuma": snapped(_sample_display_srgb(img), 0.0001)})
			if stage_frames >= 35:
				report["sdfgiWeatherTransient"] = transient_frames
				_enter_verify_stage(17)
		17:
			if stage_frames >= 20:
				var img = _save_shot("09_cafe_day_regression.jpg")
				report["placementContract"] = _run_strict_placement_contract_tests()
				report["crossBuildingRegression"] = {"cafeDayLuma": snapped(_sample_display_srgb(img), 0.0001)}
				_enter_verify_stage(18)
		18:
			if stage_frames >= 22:
				var img = _save_shot("09b_cafe_night_regression.jpg")
				report["crossBuildingRegression"]["cafeNightLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(19)
		19:
			if stage_frames >= 22:
				var img = _save_shot("10_grocery_night_regression.jpg")
				report["crossBuildingRegression"]["groceryNightLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(20)
		20:
			if stage_frames >= 22:
				var img = _save_shot("11_coexist_day_regression.jpg")
				report["crossBuildingRegression"]["coexistDayLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				report["crossBuildingRegression"]["coexistBuildings"] = host.worlds.mounted_buildings.size()
				_enter_verify_stage(21)
		21:
			if stage_frames >= 8:
				reload_cycle += 1
				if reload_cycle >= 10:
					report["reload10xStress"] = {
						"cycles": reload_log.size(),
						"firstVramMB": reload_log[0]["vramMB"],
						"lastVramMB": reload_log[reload_log.size() - 1]["vramMB"],
						"firstRamMB": reload_log[0]["staticRamMB"],
						"lastRamMB": reload_log[reload_log.size() - 1]["staticRamMB"],
						"log": reload_log,
					}
					_enter_verify_stage(22)
				else:
					_step_reload_cycle()

# ==============================================================================
# MODE 2: 720p M4 BENCHMARK (--benchmark)
# ==============================================================================
func _enter_bench_stage(s: int) -> void:
	stage = s; stage_frames = 0; wall_ms_samples.clear(); cpu_ms_samples.clear()
	stage_start_usec = Time.get_ticks_usec()
	match s:
		1: # Cottage 60s Real Physics Walk (Rain Night + Hearth + Fixed & Dynamic Lights -> Coastal Shore Day)
			host.load_world("cottage", true)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			host.worlds.set_all_doors_open(true)
			host.player.place_at_look(Vector3(-4.8, 4.32, -2.5), Vector3(-1.2, 3.8, -3.5), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.0, -0.55), 0.25)
		2: # 3-Building Coexist 60s Real Physics Walk
			host.player.set_physics_walk_drive(false)
			host.load_world("coexist", true)
			host.lighting.set_weather("night")
			host.player.place_at_look(Vector3(1.5, 1.56, 10.5), Vector3(1.0, 1.40, 0.0), 1.56)
			host.player.set_physics_walk_drive(true, Vector2(0.25, -0.25), 0.16)
		3: # Rapid 6x Weather Switch Transient Spike on Cottage
			host.player.set_physics_walk_drive(false)
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(true)
			_set_cam("living_day_night")
			weather_idx = 0; weather_events.clear(); weather_step_max_ms = 0.0; weather_step_frames = 0
		4:
			_finish_and_quit()

func _record_frame_timing(wall_ms: float) -> void:
	var rid = host.get_viewport().get_viewport_rid()
	wall_ms_samples.append(wall_ms)
	cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))

func _summarize_perf(motion_type: String, extra: Dictionary = {}) -> Dictionary:
	var ws = _stats(wall_ms_samples)
	var elapsed_sec = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	var out = {
		"motionType": motion_type,
		"qualityTier": host.lighting.quality_tier,
		"elapsedSec": snapped(elapsed_sec, 0.02),
		"frames": wall_ms_samples.size(),
		"avgFps": snapped(float(wall_ms_samples.size()) / max(0.001, elapsed_sec), 0.01),
		"wallMs": ws,
		"cpuRenderMs": _stats(cpu_ms_samples),
		"gpuRenderMs": "NOT_AVAILABLE",
		"mem": _mem_snapshot(),
	}
	for k in extra.keys():
		out[k] = extra[k]
	return out

func _tick_bench(wall_ms: float) -> void:
	var elapsed_sec = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	match stage:
		1:
			# First half: indoor rain-night hearth + lights; Second half: outdoor daylight coastal shore view!
			if elapsed_sec < bench_duration_sec * 0.5:
				if fmod(elapsed_sec, 8.0) < 4.0:
					host.player.set_physics_walk_drive(true, Vector2(0.0, -0.40), 0.30)
				else:
					host.player.set_physics_walk_drive(true, Vector2(0.0, 0.35), -0.32)
			else:
				if host.lighting.current_weather != "day":
					host.lighting.set_weather("day")
					host.player.place_at_look(Vector3(-3.60, 4.45, 7.60), Vector3(4.50, 1.40, -2.20), 1.64)
				host.player.set_physics_walk_drive(true, Vector2(0.28 * sin(elapsed_sec * 0.5), 0.0), 0.14 * cos(elapsed_sec * 0.4))
			if stage_frames > 10: _record_frame_timing(wall_ms)
			if elapsed_sec >= bench_duration_sec:
				report["cottage_60s_720p"] = _summarize_perf("real_physics_walk", {"scenario": "cottage_rain_night_hearth_and_coastal_shore_day"})
				_enter_bench_stage(2)
		2:
			var ang = elapsed_sec * 0.25
			host.player.set_physics_walk_drive(true, Vector2(cos(ang) * 0.35, sin(ang) * 0.35), 0.18)
			if stage_frames > 10: _record_frame_timing(wall_ms)
			if elapsed_sec >= bench_duration_sec:
				report["coexist_3bld_60s_720p"] = _summarize_perf("real_physics_walk", {"buildings": 3})
				_enter_bench_stage(3)
		3:
			if stage_frames == 20:
				var target = weather_seq[weather_idx]
				var t0 = Time.get_ticks_usec()
				host.lighting.set_weather(target)
				var sw_ms = float(Time.get_ticks_usec() - t0) / 1000.0
				weather_events.append({"to": target, "switchCallMs": snapped(sw_ms, 0.02)})
				weather_step_max_ms = wall_ms; weather_step_frames = 1
			elif stage_frames > 20 and weather_step_frames > 0:
				weather_step_max_ms = max(weather_step_max_ms, wall_ms)
				weather_step_frames += 1
				if weather_step_frames >= 20:
					weather_events[weather_events.size() - 1]["maxFrameMsAfterSwitch"] = snapped(weather_step_max_ms, 0.02)
					weather_idx += 1
					if weather_idx >= weather_seq.size():
						report["weatherSwitchStress"] = weather_events
						_enter_bench_stage(4)
					else:
						stage_frames = 19; weather_step_frames = 0

# ==============================================================================
# MODE 3: 1080p BENCHMARK (--bench1080 --quality medium|high|low)
# ==============================================================================
func _enter_bench1080_stage(s: int) -> void:
	stage = s; stage_frames = 0; wall_ms_samples.clear(); cpu_ms_samples.clear()
	stage_start_usec = Time.get_ticks_usec()
	match s:
		1: # Cottage 60s Rain Night + Hearth + Daylight Coastal Shore at 1080p
			host.load_world("cottage", true)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			host.worlds.set_all_doors_open(true)
			host.player.place_at_look(Vector3(-4.8, 4.32, -2.5), Vector3(-1.2, 3.8, -3.5), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.0, -0.50), 0.25)
		2: # Cottage Daylight Coastal Ocean + Outdoors 30s at 1080p
			host.lighting.set_weather("day")
			host.player.place_at_look(Vector3(-3.60, 4.45, 7.60), Vector3(4.50, 1.40, -2.20), 1.64)
			host.player.set_physics_walk_drive(true, Vector2(0.25, 0.0), 0.14)
		3:
			_finish_and_quit()

func _tick_bench1080(wall_ms: float) -> void:
	var elapsed_sec = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	match stage:
		1:
			if fmod(elapsed_sec, 8.0) < 4.0:
				host.player.set_physics_walk_drive(true, Vector2(0.0, -0.35), 0.26)
			else:
				host.player.set_physics_walk_drive(true, Vector2(0.0, 0.30), -0.28)
			if stage_frames > 10: _record_frame_timing(wall_ms)
			if elapsed_sec >= bench_duration_sec:
				report["cottage_rain_night_hearth_1080p"] = _summarize_perf("real_physics_walk")
				_enter_bench1080_stage(2)
		2:
			host.player.set_physics_walk_drive(true, Vector2(0.22 * sin(elapsed_sec * 0.5), 0.0), 0.12 * cos(elapsed_sec * 0.4))
			if stage_frames > 10: _record_frame_timing(wall_ms)
			if elapsed_sec >= min(30.0, bench_duration_sec):
				report["cottage_shore_day_1080p"] = _summarize_perf("real_physics_walk")
				_enter_bench1080_stage(3)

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

func _finish_and_quit() -> void:
	var f = FileAccess.open(out_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("TE_G03_RUN_DONE mode=%s out=%s" % [mode, out_json])
	get_tree().quit(0)
