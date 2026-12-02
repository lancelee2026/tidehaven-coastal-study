extends Node

# TE-G01 Strict Verification & Monotonic Wall-Clock / Native GPU Benchmark Runner.
# - Uses monotonic wall-clock Time.get_ticks_usec() (NOT _process(delta)).
# - Uses native Godot Metal GPU & CPU viewport render timestamps.
# - Explicitly labels all viewport pixel reads as post-tonemap display sRGB (NEVER disguised as HDR scene-linear).

const LightingEnvScript = preload("res://scripts/lighting_env.gd")
const LuminaireSysScript = preload("res://scripts/luminaire_system.gd")

var host: Node3D # main.gd
var mode: String = "verify"
var out_dir: String = "/tmp/te-g01-verify"
var stage: int = 0
var stage_frames: int = 0
var stage_start_usec: int = 0
var prev_frame_usec: int = 0

var wall_ms_samples: Array = []
var gpu_ms_samples: Array = []
var cpu_ms_samples: Array = []
var report: Dictionary = {}

# Dynamic boundary / shadow helper state
var temp_nodes: Array = []
var shadow_snaps: Array = []
var bench_duration_sec: float = 60.0
var weather_seq: Array = ["overcast", "night", "day", "overcast", "night", "day"]
var weather_idx: int = 0
var weather_events: Array = []
var weather_step_max_ms: float = 0.0
var weather_step_frames: int = 0

func start_run(p_mode: String, p_host: Node3D) -> void:
	mode = p_mode
	host = p_host
	for i in range(OS.get_cmdline_user_args().size()):
		var a = OS.get_cmdline_user_args()[i]
		if a == "--seconds" and i + 1 < OS.get_cmdline_user_args().size():
			bench_duration_sec = float(OS.get_cmdline_user_args()[i + 1])
		elif a == "--bench1080":
			mode = "bench1080"

	DirAccess.make_dir_recursive_absolute(out_dir)
	prev_frame_usec = Time.get_ticks_usec()
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["renderer"] = "Forward+ (Metal)"
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["coldLoadTimeMs"] = host.load_time_ms
	report["measurementNote"] = "All frame intervals use monotonic wall-clock Time.get_ticks_usec() + RenderingServer native GPU/CPU render timestamps. All viewport pixel reads are explicitly post-tonemap display sRGB (NOT HDR scene-linear)."
	report["lightingContract"] = {
		"fixedSpotEnergyScale": LightingEnvScript.FIXED_SPOT_ENERGY_SCALE,
		"fixedSpotIndirectEnergy": LightingEnvScript.FIXED_SPOT_INDIRECT_ENERGY,
		"sunEnergyScale": LightingEnvScript.SUN_ENERGY_SCALE,
		"sunIndirectEnergy": LightingEnvScript.SUN_INDIRECT_ENERGY,
		"dynSpotEnergyScale": LuminaireSysScript.SPOT_ENERGY_SCALE,
		"dynOmniEnergyScale": LuminaireSysScript.OMNI_ENERGY_SCALE,
		"dynPrimaryIndirectEnergy": LuminaireSysScript.PRIMARY_INDIRECT_ENERGY,
		"dynShadeUpIndirectEnergy": LuminaireSysScript.SHADE_UP_INDIRECT_ENERGY,
	}

	if mode == "verify":
		_enter_verify_stage(1)
	elif mode == "bench1080":
		_enter_bench1080_stage(1)
	else:
		_enter_bench_stage(1)

func _save_shot(filename: String) -> Image:
	var img = host.get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join(filename), 0.90)
	return img

func _sample_display_srgb_box(img: Image, x0: float, y0: float, x1: float, y1: float) -> Dictionary:
	# Explicitly post-tonemap display sRGB luminance (0..1), NOT HDR scene-linear!
	var w = img.get_width()
	var h = img.get_height()
	var ix0 = clampi(int(round(x0 * w)), 0, w - 1)
	var ix1 = clampi(int(round(x1 * w)), ix0 + 1, w)
	var iy0 = clampi(int(round(y0 * h)), 0, h - 1)
	var iy1 = clampi(int(round(y1 * h)), iy0 + 1, h)
	var sr = 0.0; var sg = 0.0; var sb = 0.0; var sy = 0.0; var cnt = 0
	for py in range(iy0, iy1):
		for px in range(ix0, ix1):
			var c = img.get_pixel(px, py)
			sr += c.r; sg += c.g; sb += c.b
			sy += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			cnt += 1
	return {
		"displaySrgbMeanY": snapped(sy / max(1, cnt), 0.0001),
		"displaySrgbRgb": [snapped(sr / max(1, cnt), 0.0001), snapped(sg / max(1, cnt), 0.0001), snapped(sb / max(1, cnt), 0.0001)],
	}

func _diff_display_images(snaps: Array) -> Dictionary:
	var worst_max = 0.0
	var worst_mean = 0.0
	var max_over = 0
	for i in range(1, snaps.size()):
		var a: Image = snaps[i - 1]
		var b: Image = snaps[i]
		var w = a.get_width(); var h = a.get_height()
		var sum = 0.0; var md = 0.0; var over = 0; var cnt = 0
		# Subsample 2x2 for fast deterministic diff over 1280x720
		for py in range(0, h, 2):
			for px in range(0, w, 2):
				var ca = a.get_pixel(px, py)
				var cb = b.get_pixel(px, py)
				var ya = ca.r * 0.2126 + ca.g * 0.7152 + ca.b * 0.0722
				var yb = cb.r * 0.2126 + cb.g * 0.7152 + cb.b * 0.0722
				var d = abs(yb - ya)
				sum += d; cnt += 1
				if d > md: md = d
				if d > 0.04: over += 1
		worst_max = max(worst_max, md)
		worst_mean = max(worst_mean, sum / max(1, cnt))
		max_over = max(max_over, over)
	return {
		"displaySrgbWorstMaxDiff": snapped(worst_max, 0.0001),
		"displaySrgbWorstMeanDiff": snapped(worst_mean, 0.00001),
		"pixelsOver004": max_over,
	}

func _cleanup_temp() -> void:
	for n in temp_nodes:
		if is_instance_valid(n):
			n.queue_free()
	temp_nodes.clear()

func _reset_perf_buffers() -> void:
	wall_ms_samples.clear()
	gpu_ms_samples.clear()
	cpu_ms_samples.clear()
	stage_frames = 0
	stage_start_usec = Time.get_ticks_usec()
	prev_frame_usec = stage_start_usec

func _summarize_perf(label: String, vsync_mode_name: String) -> Dictionary:
	var n = wall_ms_samples.size()
	var sw = wall_ms_samples.duplicate(); sw.sort()
	var sg = gpu_ms_samples.duplicate(); sg.sort()
	var sc = cpu_ms_samples.duplicate(); sc.sort()
	var sum_w = 0.0
	for v in sw: sum_w += v
	var mean_w = sum_w / max(1, n)
	var sum_g = 0.0
	for v in sg: sum_g += v
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	var out = {
		"label": label,
		"vsyncMode": vsync_mode_name,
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
		"gpuMs": {
			"mean": snapped(sum_g / max(1, n), 0.02),
			"p50": snapped(sg[int(n * 0.50)], 0.02),
			"p95": snapped(sg[int(n * 0.95)], 0.02),
			"p99": snapped(sg[int(min(n - 1, n * 0.99))], 0.02),
			"max": snapped(sg[n - 1], 0.02),
		},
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
	print("TE_G01_PERF %s [%s]: fps=%.2f wallP95=%.2f max=%.2f gpuP95=%.2f calls=%d tris=%d vram=%.1fMB" % [
		label, vsync_mode_name, out["meanFps"], out["wallMs"]["p95"], out["wallMs"]["max"],
		out["gpuMs"]["p95"], out["drawCalls"], out["primitives"], out["vramMB"]
	])
	return out

# ==============================================================================
# VERIFY PIPELINE (--verify): Visuals, Solo Luminaires, Night Glass Reflection,
# SDFGI vs VoxelGI Dynamic Boundaries, Grocery Cross-Room Isolation, Shadows
# ==============================================================================
func _enter_verify_stage(st: int) -> void:
	stage = st
	stage_frames = 0
	match st:
		1: # Cafe Day interior (product auto-exposure)
			host.load_world("cafe", false)
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_lock_exposure(false)
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.8, 1.55, 1.5), Vector3(-2.2, 1.35, -1.2))
		2: # Cafe Day interior (LOCKED 0 EV)
			host.lighting.set_lock_exposure(true)
		3: # Cafe Day exterior (product auto-exposure) + Overcast check
			host.lighting.set_lock_exposure(false)
			host.player.set_camera_free_pose(Vector3(0.2, 1.55, 5.2), Vector3(0.0, 1.35, 2.4))
		4: # Cafe Overcast interior
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("overcast")
			host.player.set_camera_free_pose(Vector3(1.8, 1.55, 1.5), Vector3(-2.2, 1.35, -1.2))
		5: # Cafe Night glass reflection test (ReflectionProbe ON vs OFF with warm interior lamps lit!)
			host.lighting.set_weather("night")
			host.lighting.set_fixtures_enabled(true)
			host.luminaires.spawn_sample_set("cafe")
			host.lighting.refresh_reflection_probes()
			host.player.set_camera_free_pose(Vector3(0.4, 1.52, 1.45), Vector3(0.0, 1.45, -2.35))
		6: # Same shot with ReflectionProbe disabled to measure true night window specular lift!
			for p in host.lighting.refl_probes:
				p.visible = false
		7: # Solo Pendant ONLY (night)
			for p in host.lighting.refl_probes:
				p.visible = true
			host.luminaires.clear_all()
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			host.player.set_camera_free_pose(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		8: # Solo Table Lamp ONLY
			host.lighting.set_fixtures_enabled(false)
			host.luminaires.clear_all()
			host.luminaires.spawn("shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "solo-table")
		9: # Solo Floor Lamp ONLY
			host.luminaires.clear_all()
			host.luminaires.spawn("shared_coastal_floor_lamp", Vector3(2.90, 0.0, -1.80), -0.6, true, 1.0, "solo-floor")
		10: # Solo Flashlight ONLY
			host.luminaires.clear_all()
			host.luminaires.spawn("shared_coastal_flashlight", Vector3(-2.18, 1.056, -0.30), 1.45, true, 1.0, "solo-torch")
		11: # Solo Candlestick ONLY
			host.luminaires.clear_all()
			host.luminaires.spawn("shared_coastal_candlestick", Vector3(-0.59, 0.76, -1.37), 0.2, true, 1.0, "solo-candle")
		12: # All 4 Dynamic Luminaires BEFORE move (fixed pendants OFF)
			host.luminaires.spawn_sample_set("cafe")
		13: # All 4 Dynamic Luminaires AFTER move & rotate + Save/Reload verification!
			host.luminaires.move_luminaire("demo-table", Vector3(-0.59, 0.76, -1.37), 0.9)
			host.luminaires.move_luminaire("demo-candle", Vector3(1.55, 0.76, -1.03), 0.5)
			host.luminaires.move_luminaire("demo-floor", Vector3(-1.45, 0.0, -1.80), 0.8)
			host.luminaires.move_luminaire("demo-torch", Vector3(1.15, 0.76, -0.95), 2.6)
			var saved = host.luminaires.save_to_disk()
			host.luminaires.clear_all()
			var reloaded = host.luminaires.load_from_disk()
			report["saveReloadRoundtrip"] = {
				"savedCount": saved["count"],
				"reloadedCount": reloaded["count"],
				"exactMatch": JSON.stringify(saved["records"]) == JSON.stringify(reloaded["records"]),
				"savePath": saved["path"],
			}
		14: # Removal residual test: remove all dynamic lamps -> room should return to moonless night baseline!
			host.luminaires.clear_all()
		15: # SDFGI vs VoxelGI Boundary Test A: Entry Door Open vs Closed (Cafe Day, locked 0 EV, looking at interior floor/wall receiving doorway light!)
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_lock_exposure(true)
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			host.worlds.set_all_doors_open(true)
			host.player.set_camera_free_pose(Vector3(0.4, 1.45, 0.2), Vector3(2.3, 0.65, 1.35))
		16: # SDFGI Entry Door CLOSED
			host.worlds.set_all_doors_open(false)
		17: # SDFGI Dynamic Furniture Occluder Test (Night: table lamp + tall dynamic partition moved in vs out)
			host.worlds.set_all_doors_open(true)
			host.lighting.set_weather("night")
			host.lighting.set_fixtures_enabled(false)
			host.luminaires.clear_all()
			host.luminaires.spawn("shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "occ-lamp")
			# Place tall opaque movable partition (GI_MODE_DYNAMIC) between lamp and west wall
			var part = MeshInstance3D.new()
			var bm = BoxMesh.new(); bm.size = Vector3(0.18, 2.4, 2.2)
			part.mesh = bm
			var pm = StandardMaterial3D.new(); pm.albedo_color = Color(0.18, 0.25, 0.22); pm.roughness = 0.85
			part.material_override = pm
			part.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
			part.position = Vector3(0.45, 1.2, -1.03)
			host.add_child(part)
			temp_nodes.append(part)
			host.player.set_camera_free_pose(Vector3(-0.3, 1.45, 1.15), Vector3(-2.6, 1.35, -1.03))
		18: # Move tall furniture occluder away (x=+2.8, out of path) under SDFGI
			if temp_nodes.size() > 0:
				temp_nodes[0].position = Vector3(2.8, 1.2, 1.8)
		19: # Local VoxelGI Control on Cafe Day + Night (bake once on static shell, compare with SDFGI!)
			_cleanup_temp()
			var bake_ms = host.worlds.bake_all_voxel_gi()
			report["voxelGiControl"] = {"bakeTimeMs": snapped(bake_ms, 0.1)}
			host.lighting.set_gi_mode("voxelgi")
			host.lighting.set_lock_exposure(false)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.8, 1.55, 1.5), Vector3(-2.2, 1.35, -1.2))
		20: # VoxelGI Night 4 dynamic luminaires
			host.lighting.set_weather("night")
			host.luminaires.spawn_sample_set("cafe")
			host.player.set_camera_free_pose(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		21: # Cross-Building Reuse: Grocery OPEN doorway + dynamic luminaires (SDFGI)
			host.lighting.set_gi_mode("sdfgi")
			host.load_world("grocery", true, "default")
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			host.player.set_camera_free_pose(Vector3(-2.2, 1.52, 1.85), Vector3(1.4, 1.20, -1.10))
		22: # Grocery CLOSED wall room isolation: Sales lamps ON, Storage lamps OFF -> view inside Storage room!
			host.load_world("grocery", false, "closed")
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("night")
			host.luminaires.spawn("shared_coastal_table_lamp", Vector3(0.55, 0.76, -1.05), 0.0, true, 1.0, "sales-lamp-1")
			host.luminaires.spawn("shared_coastal_floor_lamp", Vector3(0.65, 0.0, 0.45), 0.0, true, 1.0, "sales-lamp-2")
			# Camera inside sealed Storage room (x in [1.2, 3.6]) looking at partition wall x=1.2
			host.player.set_camera_free_pose(Vector3(2.8, 1.45, 0.6), Vector3(1.3, 1.30, -0.6))
		23: # Move table lamp INTO Storage room -> verify immediate bright illumination!
			host.luminaires.move_luminaire("sales-lamp-1", Vector3(2.15, 0.76, -0.65), 0.0)
		24: # Shadow stability Group 1 (frozen wind, locked 0 EV so auto-exposure ramp never contaminates static shadow diff!)
			host.load_world("cafe", false, "default")
			host.lighting.set_lock_exposure(true)
			host.lighting.set_fixtures_enabled(false)
			host.lighting.set_weather("day")
			host.worlds.wind_enabled = false
			shadow_snaps.clear()
			host.player.set_camera_free_pose(Vector3(2.2, 1.35, 5.1), Vector3(3.2, 0.35, 3.8))
		25: # Live wind shadow stability
			host.worlds.wind_enabled = true
			shadow_snaps.clear()
		26: # Slow camera walk on static porch wall shadow
			host.worlds.wind_enabled = false
			shadow_snaps.clear()
		27: # 3-Building Coexist Day clean visual capture (zero missing textures!)
			host.lighting.set_lock_exposure(false)
			host.load_world("coexist", true, "default")
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.5, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
		28: # Save TE-G01-VERIFY.json and exit cleanly!
			var p = host.repo_root.path_join("docs/engine/TE-G01-VERIFY.json")
			var f = FileAccess.open(p, FileAccess.WRITE)
			f.store_string(JSON.stringify(report, "  ") + "\n")
			f.close()
			print("TE_G01_VERIFY_DONE -> ", p)
			get_tree().quit(0)

# ==============================================================================
# FORMAL M4 BENCHMARK PIPELINE (--benchmark):
#   1-3: Solo Cafe 6-light 3x60s (VSync ON)
#   4:   Solo Cafe 6-light 20s Uncapped (VSync OFF)
#   5:   3-Building Coexist Day 60s (VSync ON)
#   6:   3-Building Coexist Day 20s Uncapped (VSync OFF)
#   7:   3-Building Coexist Night 60s (VSync ON)
#   8:   3-Building Coexist Night 20s Uncapped (VSync OFF)
#   9:   Interactive Walk + Live Lamp Move/Toggle + 6 Weather Switches (20s)
#   10:  Low-Quality Tier 3-Building Day 15s Uncapped
# ==============================================================================
func _enter_bench_stage(st: int) -> void:
	stage = st
	_reset_perf_buffers()
	match st:
		1:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			Engine.max_fps = 0
			host.load_world("cafe", true, "default")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			report["runs"] = {}
		2, 3:
			pass # Continue Solo Cafe run 2 & 3
		4: # Solo Cafe Uncapped capacity
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			Engine.max_fps = 0
		5: # 3-Building Coexist Day 60s VSync
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			host.load_world("coexist", true, "default")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("day")
		6: # 3-Building Coexist Day Uncapped
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		7: # 3-Building Coexist Night 60s VSync
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			host.lighting.set_weather("night")
		8: # 3-Building Coexist Night Uncapped
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		9: # Interactive Walk + Lamp Ops + Weather Switch (Cafe, VSync ON)
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
			host.load_world("cafe", true, "default")
			host.lighting.set_weather("day")
			weather_idx = 0
			weather_events.clear()
			weather_step_frames = 0
			weather_step_max_ms = 0.0
		10: # Low-Quality Tier 3-Building Day Uncapped
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			host.load_world("coexist", true, "default")
			host.lighting.set_gi_mode("low")
			host.lighting.set_weather("day")
		11:
			var p = host.repo_root.path_join("docs/engine/TE-G01-PERF-M4.json")
			var f = FileAccess.open(p, FileAccess.WRITE)
			f.store_string(JSON.stringify(report, "  ") + "\n")
			f.close()
			print("TE_G01_BENCH_DONE -> ", p)
			get_tree().quit(0)

func _enter_bench1080_stage(st: int) -> void:
	stage = st
	_reset_perf_buffers()
	match st:
		1:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
			host.load_world("cafe", true, "default")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_fixtures_enabled(true)
			host.lighting.set_weather("night")
			report["runs1080p"] = {}
		2:
			host.load_world("coexist", true, "default")
			host.lighting.set_gi_mode("sdfgi")
			host.lighting.set_weather("day")
		3:
			var p = host.repo_root.path_join("docs/engine/TE-G01-PERF-1080P.json")
			var f = FileAccess.open(p, FileAccess.WRITE)
			f.store_string(JSON.stringify(report, "  ") + "\n")
			f.close()
			print("TE_G01_BENCH1080_DONE -> ", p)
			get_tree().quit(0)

func _process(_delta: float) -> void:
	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - prev_frame_usec) / 1000.0
	prev_frame_usec = now_usec
	stage_frames += 1

	if mode == "verify":
		_tick_verify()
	elif mode == "bench1080":
		_tick_bench1080(wall_ms)
	else:
		_tick_bench(wall_ms)

func _tick_verify() -> void:
	match stage:
		1:
			if stage_frames == 45:
				var img = _save_shot("g01-cafe-day-autoexp.jpg")
				report["dayAutoExposure"] = {
					"far_wall_left": _sample_display_srgb_box(img, 0.05, 0.25, 0.28, 0.52),
					"window_view_sea_sky": _sample_display_srgb_box(img, 0.74, 0.28, 0.92, 0.60),
				}
				_enter_verify_stage(2)
		2:
			if stage_frames == 25:
				var img = _save_shot("g01-cafe-day-0ev.jpg")
				report["dayLocked0EV"] = {
					"far_wall_left": _sample_display_srgb_box(img, 0.05, 0.25, 0.28, 0.52),
					"window_view_sea_sky": _sample_display_srgb_box(img, 0.74, 0.28, 0.92, 0.60),
				}
				_enter_verify_stage(3)
		3:
			if stage_frames == 35:
				var img = _save_shot("g01-cafe-day-exterior.jpg")
				report["dayExterior"] = _sample_display_srgb_box(img, 0.05, 0.25, 0.45, 0.75)
				_enter_verify_stage(4)
		4:
			if stage_frames == 35:
				_save_shot("g01-cafe-overcast.jpg")
				_enter_verify_stage(5)
		5:
			if stage_frames == 30:
				var img = _save_shot("g01-night-glass-refl-on.jpg")
				report["nightGlassReflection"] = {"probeOn": _sample_display_srgb_box(img, 0.30, 0.25, 0.70, 0.62)}
				_enter_verify_stage(6)
		6:
			if stage_frames == 20:
				var img = _save_shot("g01-night-glass-refl-off.jpg")
				var on_y = float(report["nightGlassReflection"]["probeOn"]["displaySrgbMeanY"])
				var off_s = _sample_display_srgb_box(img, 0.30, 0.25, 0.70, 0.62)
				report["nightGlassReflection"]["probeOff"] = off_s
				report["nightGlassReflection"]["specularLiftDisplaySrgbY"] = snapped(on_y - float(off_s["displaySrgbMeanY"]), 0.0001)
				_enter_verify_stage(7)
		7, 8, 9, 10, 11:
			if stage_frames == 30:
				var names = {7: "pendant_only", 8: "table_lamp_only", 9: "floor_lamp_only", 10: "flashlight_only", 11: "candlestick_only"}
				var img = _save_shot("g01-solo-" + names[stage] + ".jpg")
				if not report.has("soloLuminaires"): report["soloLuminaires"] = {}
				report["soloLuminaires"][names[stage]] = {
					"wholeFrame": _sample_display_srgb_box(img, 0.0, 0.0, 1.0, 1.0),
					"left_wall": _sample_display_srgb_box(img, 0.04, 0.32, 0.18, 0.60),
					"upper_wall": _sample_display_srgb_box(img, 0.32, 0.12, 0.62, 0.28),
				}
				_enter_verify_stage(stage + 1)
		12:
			if stage_frames == 35:
				_save_shot("g01-cafe-night-before-move.jpg")
				_enter_verify_stage(13)
		13:
			if stage_frames == 35:
				_save_shot("g01-cafe-night-after-move.jpg")
				_enter_verify_stage(14)
		14:
			if stage_frames == 30:
				var img = _save_shot("g01-cafe-night-removed-all.jpg")
				report["removalResidualDisplaySrgb"] = _sample_display_srgb_box(img, 0.10, 0.20, 0.90, 0.85)
				_enter_verify_stage(15)
		15:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				report["sdfgiDoorBoundary"] = {"doorOpen": _sample_display_srgb_box(img, 0.25, 0.45, 0.75, 0.85)}
				_enter_verify_stage(16)
		16:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				var closed = _sample_display_srgb_box(img, 0.25, 0.45, 0.75, 0.85)
				report["sdfgiDoorBoundary"]["doorClosed"] = closed
				report["sdfgiDoorBoundary"]["deltaDisplaySrgbY"] = snapped(float(closed["displaySrgbMeanY"]) - float(report["sdfgiDoorBoundary"]["doorOpen"]["displaySrgbMeanY"]), 0.0001)
				_enter_verify_stage(17)
		17:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				report["sdfgiDynamicFurnitureBoundary"] = {"occluderBlocking": _sample_display_srgb_box(img, 0.25, 0.25, 0.75, 0.70)}
				_enter_verify_stage(18)
		18:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				var clear_s = _sample_display_srgb_box(img, 0.25, 0.25, 0.75, 0.70)
				report["sdfgiDynamicFurnitureBoundary"]["occluderMovedAway"] = clear_s
				report["sdfgiDynamicFurnitureBoundary"]["deltaDisplaySrgbY"] = snapped(float(clear_s["displaySrgbMeanY"]) - float(report["sdfgiDynamicFurnitureBoundary"]["occluderBlocking"]["displaySrgbMeanY"]), 0.0001)
				_enter_verify_stage(19)
		19:
			if stage_frames == 35:
				var img = _save_shot("g01-voxelgi-cafe-day.jpg")
				report["voxelGiControl"]["dayFarWall"] = _sample_display_srgb_box(img, 0.05, 0.25, 0.28, 0.52)
				_enter_verify_stage(20)
		20:
			if stage_frames == 30:
				var img = _save_shot("g01-voxelgi-cafe-night.jpg")
				report["voxelGiControl"]["nightLeftWall"] = _sample_display_srgb_box(img, 0.04, 0.32, 0.18, 0.60)
				_enter_verify_stage(21)
		21:
			if stage_frames == 35:
				_save_shot("g01-grocery-night-open.jpg")
				_enter_verify_stage(22)
		22:
			if stage_frames == 35:
				var img = _save_shot("g01-grocery-closed-storage-isolated.jpg")
				report["grocerySealedWallIsolation"] = {"storageWithSalesLampsOnly": _sample_display_srgb_box(img, 0.25, 0.25, 0.75, 0.75)}
				_enter_verify_stage(23)
		23:
			if stage_frames == 35:
				var img = host.get_viewport().get_texture().get_image()
				var moved_in = _sample_display_srgb_box(img, 0.25, 0.25, 0.75, 0.75)
				report["grocerySealedWallIsolation"]["storageAfterLampMovedIn"] = moved_in
				_enter_verify_stage(24)
		24:
			if stage_frames >= 75 and stage_frames % 4 == 0:
				shadow_snaps.append(host.get_viewport().get_texture().get_image())
				if shadow_snaps.size() >= 6:
					report["shadowStability"] = {"group1_frozenWind": _diff_display_images(shadow_snaps)}
					_enter_verify_stage(25)
		25:
			if stage_frames >= 10 and stage_frames % 4 == 0:
				shadow_snaps.append(host.get_viewport().get_texture().get_image())
				if shadow_snaps.size() >= 8:
					report["shadowStability"]["group2_liveWind"] = _diff_display_images(shadow_snaps)
					_enter_verify_stage(26)
		26:
			var step_i = shadow_snaps.size()
			host.player.set_camera_free_pose(Vector3(0.2 + step_i * 0.04, 1.55, 5.2), Vector3(2.4, 1.2, 2.4))
			if stage_frames >= 6 and stage_frames % 3 == 0:
				shadow_snaps.append(host.get_viewport().get_texture().get_image())
				if shadow_snaps.size() >= 8:
					report["shadowStability"]["group3_slowWalkRaw"] = _diff_display_images(shadow_snaps)
					_enter_verify_stage(27)
		27:
			if stage_frames == 35:
				_save_shot("g01-coexist-3bld-day.jpg")
				_enter_verify_stage(28)

func _record_frame_timing(wall_ms: float) -> void:
	if stage_frames <= 30:
		stage_start_usec = Time.get_ticks_usec()
		return
	var rid = host.get_viewport().get_viewport_rid()
	wall_ms_samples.append(wall_ms)
	gpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
	cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))

func _tick_bench(wall_ms: float) -> void:
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	var short_s = min(20.0, bench_duration_sec)
	match stage:
		1, 2, 3:
			var t = float(stage_frames) * 0.02
			host.player.set_camera_free_pose(Vector3(-0.2 + sin(t) * 0.3, 1.52, 2.05 + cos(t) * 0.15), Vector3(0.9, 1.05, -1.35))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["solo_cafe_6lights_run" + str(stage)] = _summarize_perf("solo_cafe_run" + str(stage), "VSYNC_ON")
				_enter_bench_stage(stage + 1)
		4:
			var t = float(stage_frames) * 0.02
			host.player.set_camera_free_pose(Vector3(-0.2 + sin(t) * 0.3, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= short_s:
				report["runs"]["solo_cafe_6lights_uncapped"] = _summarize_perf("solo_cafe_uncapped", "VSYNC_OFF_UNCAPPED")
				_enter_bench_stage(5)
		5:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["coexist_3bld_day_vsync"] = _summarize_perf("coexist_3bld_day", "VSYNC_ON")
				_enter_bench_stage(6)
		6:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= short_s:
				report["runs"]["coexist_3bld_day_uncapped"] = _summarize_perf("coexist_3bld_day_uncapped", "VSYNC_OFF_UNCAPPED")
				_enter_bench_stage(7)
		7:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= bench_duration_sec:
				report["runs"]["coexist_3bld_night_vsync"] = _summarize_perf("coexist_3bld_night", "VSYNC_ON")
				_enter_bench_stage(8)
		8:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= short_s:
				report["runs"]["coexist_3bld_night_uncapped"] = _summarize_perf("coexist_3bld_night_uncapped", "VSYNC_OFF_UNCAPPED")
				_enter_bench_stage(9)
		9: # Interactive walk + live lamp moves + 6 weather switches
			var t = float(stage_frames) * 0.015
			host.player.set_camera_free_pose(Vector3(1.4 + sin(t) * 0.9, 1.55, 1.2 + cos(t) * 2.2), Vector3(0.4, 1.2, -1.1))
			if stage_frames > 30 and stage_frames % 12 == 0:
				host.luminaires.move_luminaire("demo-table", Vector3(1.3 + sin(t) * 0.4, 0.76, -1.0 + cos(t) * 0.3), t)
				host.luminaires.rotate_by("demo-torch", 0.35)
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
			if stage_frames > 30 and elapsed_s >= short_s and weather_idx >= weather_seq.size():
				report["runs"]["interactive_walk_lamps_weather"] = _summarize_perf("interactive_walk_lamps_weather", "VSYNC_ON")
				report["weatherSwitchEvents"] = weather_events
				_enter_bench_stage(10)
		10:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			_record_frame_timing(wall_ms)
			if stage_frames > 30 and elapsed_s >= 15.0:
				report["runs"]["coexist_3bld_day_low_tier_uncapped"] = _summarize_perf("coexist_3bld_day_low_uncapped", "VSYNC_OFF_UNCAPPED")
				_enter_bench_stage(11)

func _tick_bench1080(wall_ms: float) -> void:
	var elapsed_s = float(Time.get_ticks_usec() - stage_start_usec) / 1000000.0
	if stage == 1:
		var t = float(stage_frames) * 0.02
		host.player.set_camera_free_pose(Vector3(-0.2 + sin(t) * 0.3, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		_record_frame_timing(wall_ms)
		if stage_frames > 30 and elapsed_s >= 15.0:
			report["runs1080p"]["solo_cafe_6lights_1080p_uncapped"] = _summarize_perf("solo_cafe_1080p", "VSYNC_OFF_UNCAPPED")
			_enter_bench1080_stage(2)
	elif stage == 2:
		var t = float(stage_frames) * 0.018
		host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
		_record_frame_timing(wall_ms)
		if stage_frames > 30 and elapsed_s >= 15.0:
			report["runs1080p"]["coexist_3bld_day_1080p_uncapped"] = _summarize_perf("coexist_3bld_day_1080p", "VSYNC_OFF_UNCAPPED")
			_enter_bench1080_stage(3)
