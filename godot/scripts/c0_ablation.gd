extends Node

# TE-G04 C0 Matched-Condition Performance, SDFGI Weather Ablation & Bedroom 3-Mode Lighting Runner.
# Directly resolves G03-DIFF-01, G03-DIFF-02, G03-DIFF-03, G03-DIFF-04 with controlled A/B data!

var host: Node3D
var out_json: String = ""
var shot_dir: String = "/tmp/te-g04-c0"
var stage: int = 0
var stage_frames: int = 0
var stage_start_usec: int = 0
var prev_frame_usec: int = 0
var wall_ms_samples: Array = []
var cpu_ms_samples: Array = []
var draw_calls_samples: Array = []
var report: Dictionary = {}

var weather_seq: Array = ["overcast", "night", "day", "overcast", "night", "day"]
var w_idx: int = 0
var w_events: Array = []
var w_step_frames: int = 0
var w_step_max_ms: float = 0.0
var w_step_wall: Array = []

func start_run(p_host: Node3D) -> void:
	host = p_host
	var uargs = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--out" and i + 1 < uargs.size(): out_json = uargs[i + 1]
		elif uargs[i] == "--shots" and i + 1 < uargs.size(): shot_dir = uargs[i + 1]
	if out_json == "":
		out_json = ProjectSettings.globalize_path("user://te_g04_c0_ablation.json")
	DirAccess.make_dir_recursive_absolute(shot_dir)
	prev_frame_usec = Time.get_ticks_usec()
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["gpuRenderMs"] = "NOT_AVAILABLE"
	_enter_stage(1)

func _stats(arr: Array) -> Dictionary:
	if arr.is_empty(): return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s = arr.duplicate(); s.sort()
	var n = s.size(); var sum = 0.0
	for v in s: sum += float(v)
	return {
		"n": n,
		"avg": snapped(sum / float(n), 0.02),
		"p50": snapped(float(s[int(floor(0.50 * (n - 1)))]), 0.02),
		"p95": snapped(float(s[int(floor(0.95 * (n - 1)))]), 0.02),
		"p99": snapped(float(s[int(floor(0.99 * (n - 1)))]), 0.02),
		"max": snapped(float(s[n - 1]), 0.02),
	}

func _sample_srgb_y(img: Image) -> float:
	var w = img.get_width(); var h = img.get_height()
	var sy = 0.0; var cnt = 0
	for py in range(0, h, 2):
		for px in range(0, w, 2):
			var c = img.get_pixel(px, py)
			sy += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			cnt += 1
	return sy / max(1, cnt)

func _save_shot(name: String) -> Image:
	var img = host.get_viewport().get_texture().get_image()
	img.save_jpg(shot_dir.path_join(name), 0.90)
	return img

func _set_cam(key: String) -> void:
	var c = host.current_world_def["cameras"][key]
	var p = c["pos"]; var l = c["look"]
	host.player.set_camera_free_pose(Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(l[0]), float(l[1]), float(l[2])))

func _reset_samples() -> void:
	wall_ms_samples.clear(); cpu_ms_samples.clear(); draw_calls_samples.clear()
	stage_frames = 0; stage_start_usec = Time.get_ticks_usec()

func _record(wall_ms: float) -> void:
	var rid = host.get_viewport().get_viewport_rid()
	wall_ms_samples.append(wall_ms)
	cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	draw_calls_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

func _summarize(desc: String) -> Dictionary:
	var el = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	return {
		"desc": desc,
		"elapsedSec": snapped(el, 0.02),
		"frames": wall_ms_samples.size(),
		"avgFps": snapped(float(wall_ms_samples.size()) / max(0.001, el), 0.02),
		"wallMs": _stats(wall_ms_samples),
		"cpuRenderMs": _stats(cpu_ms_samples),
		"drawCalls": _stats(draw_calls_samples),
		"gpuRenderMs": "NOT_AVAILABLE",
		"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
	}

func _enter_stage(s: int) -> void:
	stage = s
	_reset_samples()
	match s:
		1: # Bedroom & Living Daylight 3-mode lighting check (ALL lamps strictly OFF!)
			host.lighting.set_quality_tier("high")
			host.lighting.set_lock_exposure(false)
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), false)
			_set_cam("bedroom_view")
		2: # Bedroom Day LOCKED 0 EV (ALL lamps OFF)
			host.lighting.set_lock_exposure(true)
			_set_cam("bedroom_view")
		3: # Living Day AUTO exposure (ALL lamps OFF - verify zero daytime lamp hotspot!)
			host.lighting.set_lock_exposure(false)
			_set_cam("living_day_night")
		4: # Bedroom Night (verify zero lampshade stripe on bedsheet!)
			host.lighting.set_weather("night")
			_set_cam("bedroom_view")
		5: # Weather-Switch Ablation A: sdfgi_flush_on_weather = TRUE (G03 baseline)
			host.lighting.set_quality_tier("high")
			host.lighting.sdfgi_flush_on_weather = true
			host.lighting.set_weather("day")
			_set_cam("living_day_night")
			w_idx = 0; w_events.clear(); w_step_frames = 0; w_step_max_ms = 0.0; w_step_wall.clear()
		6: # Weather-Switch Ablation B: sdfgi_flush_on_weather = FALSE (no hard SDFGI toggle)
			host.lighting.sdfgi_flush_on_weather = false
			host.lighting.set_weather("day")
			_set_cam("living_day_night")
			w_idx = 0; w_events.clear(); w_step_frames = 0; w_step_max_ms = 0.0; w_step_wall.clear()
		7: # Coexist 3-Building MATCHED G02 CONDITION: 720p High DAY scripted_camera (60s!)
			host.lighting.set_quality_tier("high")
			host.load_world("coexist", true)
			host.lighting.set_weather("day")
			report["coexistLeakCheck"] = {
				"isCottageActive": host.worlds.is_cottage_active,
				"rainActive": host.worlds.rain_drops_node != null,
				"fixedLightsCount": host.lighting.fixed_lights.size(),
				"probesCount": host.lighting.refl_probes.size(),
				"probeInteriorFlags": host.lighting.refl_probes.map(func(p): return p.interior),
			}
		8: # Coexist 3-Building MATCHED NIGHT scripted_camera (60s!)
			host.lighting.set_weather("night")
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), true)
		9:
			var f = FileAccess.open(out_json, FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify(report, "  "))
				f.close()
			print("TE_G04_C0_DONE out=" + out_json)
			get_tree().quit(0)

func _tick_weather_ablation(wall_ms: float, label_key: String, next_stage: int) -> void:
	if stage_frames == 20:
		var target = weather_seq[w_idx]
		var t0 = Time.get_ticks_usec()
		host.lighting.set_weather(target)
		var sw_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		w_events.append({"to": target, "switchCallMs": snapped(sw_ms, 0.02)})
		w_step_max_ms = wall_ms; w_step_frames = 1; w_step_wall = [wall_ms]
	elif stage_frames > 20 and w_step_frames > 0:
		w_step_max_ms = max(w_step_max_ms, wall_ms)
		w_step_wall.append(wall_ms)
		w_step_frames += 1
		if w_step_frames >= 25:
			var img = host.get_viewport().get_texture().get_image()
			w_events[w_events.size() - 1]["maxFrameMsAfterSwitch"] = snapped(w_step_max_ms, 0.02)
			w_events[w_events.size() - 1]["p95FrameMsAfterSwitch"] = _stats(w_step_wall)["p95"]
			w_events[w_events.size() - 1]["settledLumaAfter25f"] = snapped(_sample_srgb_y(img), 0.0001)
			w_idx += 1
			if w_idx >= weather_seq.size():
				report[label_key] = w_events.duplicate(true)
				_enter_stage(next_stage)
			else:
				stage_frames = 19; w_step_frames = 0

func _process(_delta: float) -> void:
	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - prev_frame_usec) / 1000.0
	prev_frame_usec = now_usec
	stage_frames += 1
	var el = float(now_usec - stage_start_usec) / 1e6

	match stage:
		1:
			if stage_frames >= 32:
				var img = _save_shot("c0_bedroom_day_auto_lamps_off.jpg")
				report["lightingC0"] = {
					"bedroomDayAutoLampsOff": snapped(_sample_srgb_y(img), 0.0001),
					"cottageProbeInteriorFlags": host.lighting.refl_probes.map(func(p): return p.interior),
				}
				_enter_stage(2)
		2:
			if stage_frames >= 28:
				var img = _save_shot("c0_bedroom_day_locked0ev_lamps_off.jpg")
				report["lightingC0"]["bedroomDayLocked0EvLampsOff"] = snapped(_sample_srgb_y(img), 0.0001)
				_enter_stage(3)
		3:
			if stage_frames >= 32:
				var img = _save_shot("c0_living_day_auto_lamps_off.jpg")
				report["lightingC0"]["livingDayAutoLampsOff"] = snapped(_sample_srgb_y(img), 0.0001)
				_enter_stage(4)
		4:
			if stage_frames >= 32:
				var img = _save_shot("c0_bedroom_night_no_stripes.jpg")
				report["lightingC0"]["bedroomNightLuma"] = snapped(_sample_srgb_y(img), 0.0001)
				_enter_stage(5)
		5:
			_tick_weather_ablation(wall_ms, "weatherAblation_FlushTrue", 6)
		6:
			_tick_weather_ablation(wall_ms, "weatherAblation_FlushFalse", 7)
		7:
			# Exact G02 coexist scripted camera trajectory: Vector3(1.5 + sin(t)*1.4, 2.8, 11.5) -> (1.0, 1.3, -1.0)
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			if stage_frames > 15: _record(wall_ms)
			if el >= 60.0:
				report["coexist_720p_High_Day_G02Matched"] = _summarize("G02-matched 720p High Day scripted_camera 60s")
				_enter_stage(8)
		8:
			var t = float(stage_frames) * 0.018
			host.player.set_camera_free_pose(Vector3(1.5 + sin(t) * 1.4, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
			if stage_frames > 15: _record(wall_ms)
			if el >= 60.0:
				report["coexist_720p_High_Night_Matched"] = _summarize("Matched 720p High Night scripted_camera 60s (all 3-bld lights ON)")
				_enter_stage(9)
