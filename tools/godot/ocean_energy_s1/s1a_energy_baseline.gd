extends "../g22/route.gd"
## TE-OCEAN-ENERGY-01 S1-A: Sustained performance, FPS cap comparison, and A/B/A bottleneck attribution.
## ZERO production source modifications. Uses RenderingServer viewport GPU/CPU render time measurement
## and writes phase markers to /tmp/s1a_phase_marker.txt for simultaneous non-sudo host power telemetry.

const MARKER_PATH := "/tmp/s1a_phase_marker.txt"
const ABORT_PATH := "/tmp/s1a_thermal_abort"

var s1_mode := "caps-and-attrib"
var cat: CatCompanion = null
var _frame_ms_buf: Array[float] = []
var _gpu_ms_buf: Array[float] = []
var _cpu_ms_buf: Array[float] = []
var _prev_us := 0
var _sampling := false


func _parse_s1_mode() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--s1-mode")
	if idx >= 0 and idx + 1 < args.size():
		s1_mode = args[idx + 1]


func _set_marker(tag: String) -> void:
	var f := FileAccess.open(MARKER_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(tag)
		f.close()


func _on_sample_frame() -> void:
	if not _sampling:
		return
	var now_us := Time.get_ticks_usec()
	if _prev_us > 0:
		_frame_ms_buf.append(float(now_us - _prev_us) / 1000.0)
	_prev_us = now_us
	var vp_rid := root.get_viewport_rid()
	_gpu_ms_buf.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
	_cpu_ms_buf.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))


func _stats_ms(arr: Array[float]) -> Dictionary:
	if arr.is_empty():
		return {"n": 0, "mean": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s := arr.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	var n := s.size()
	return {
		"n": n,
		"mean": snapped(sum / float(n), 0.001),
		"p50": snapped(s[n / 2], 0.001),
		"p95": snapped(s[int(clampf(float(n - 1) * 0.95, 0.0, float(n - 1)))], 0.001),
		"p99": snapped(s[int(clampf(float(n - 1) * 0.99, 0.0, float(n - 1)))], 0.001),
		"max": snapped(s[n - 1], 0.001),
	}


func _snapshot_perf_counters() -> Dictionary:
	var stream_chunks := 0
	if app.worlds != null and app.worlds.get("coast_stream") != null and is_instance_valid(app.worlds.get("coast_stream")):
		var cs = app.worlds.get("coast_stream")
		if cs.get("loaded_chunks") is Dictionary:
			stream_chunks = cs.get("loaded_chunks").size()
	return {
		"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"primitives": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"renderObjects": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"vramMiB": snapped(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.1),
		"texMemMiB": snapped(float(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)) / (1024.0 * 1024.0), 0.1),
		"objectCount": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resourceCount": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"nodeCount": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"staticMemMiB": snapped(float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0), 0.1),
		"loadedCoastChunks": stream_chunks,
	}


func _sample_window(tag: String, duration_sec: float, nudge_cat: bool = false) -> Dictionary:
	_set_marker(tag)
	_frame_ms_buf.clear()
	_gpu_ms_buf.clear()
	_cpu_ms_buf.clear()
	_prev_us = 0
	_sampling = true
	var t0 := Time.get_ticks_msec()
	var dur_ms := int(duration_sec * 1000.0)
	var next_nudge_ms := 2500
	while Time.get_ticks_msec() - t0 < dur_ms:
		if nudge_cat and cat != null and is_instance_valid(cat):
			var elapsed := Time.get_ticks_msec() - t0
			if elapsed >= next_nudge_ms:
				next_nudge_ms += 9000
				if cat.state in ["idle", "sit"]:
					var nxt: Dictionary = cat._pick_next_anchor("indoor")
					if not nxt.is_empty():
						cat._begin_nav_to_anchor(nxt, "roam")
		await _pause(0.25)
	_sampling = false

	var f_st := _stats_ms(_frame_ms_buf)
	var g_st := _stats_ms(_gpu_ms_buf)
	var c_st := _stats_ms(_cpu_ms_buf)
	var total_ms := 0.0
	var gt25 := 0
	var gt33 := 0
	var gt50 := 0
	for v in _frame_ms_buf:
		total_ms += v
		if v > 25.0: gt25 += 1
		if v > 33.33: gt33 += 1
		if v > 50.0: gt50 += 1
	var sec := total_ms / 1000.0
	var fps := float(_frame_ms_buf.size()) / maxf(sec, 0.001)
	var mean_f := float(f_st["mean"])
	var var_sum := 0.0
	for v in _frame_ms_buf:
		var dv := v - mean_f
		var_sum += dv * dv
	var jitter_std := sqrt(var_sum / maxf(1.0, float(_frame_ms_buf.size())))

	return {
		"tag": tag,
		"seconds": snapped(sec, 0.02),
		"frames": _frame_ms_buf.size(),
		"avgFps": snapped(fps, 0.02),
		"frameMs": f_st,
		"frameStdMs": snapped(jitter_std, 0.01),
		"longFramesGt25ms": gt25,
		"longFramesGt33ms": gt33,
		"longFramesGt50ms": gt50,
		"gpuRenderMs": g_st,
		"cpuRenderMs": c_st,
		"counters": _snapshot_perf_counters(),
		"maxFpsCap": Engine.max_fps,
		"vsyncMode": DisplayServer.window_get_vsync_mode(),
	}


func _setup_rain_night_cottage() -> void:
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	if app.luminaires != null:
		var has_lamp := false
		for e in app.luminaires.entries:
			if str(e.get("assetId", "")) == "shared_coastal_table_lamp":
				has_lamp = true
				break
		if not has_lamp:
			var rec: Dictionary = app.luminaires.spawn("shared_coastal_table_lamp", Vector3(-4.20, 3.16, -3.50), 0.0, true, 1.0, "", "table", true, "lamp_table_brass")
			if rec.has("light") and is_instance_valid(rec["light"]):
				rec["light"].shadow_enabled = true
	pilot.global_position = Vector3(-6.2, 2.68, -1.3)
	var target := Vector3(-3.6, 3.3, -3.6)
	var eye: Vector3 = pilot.global_position + Vector3.UP * 1.60
	var d: Vector3 = target - eye
	pilot.rotation.y = atan2(-d.x, -d.z)
	var p := clampf(atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length())), -1.2, 1.2)
	pilot.pitch_rad = p
	if pilot.head != null:
		pilot.head.rotation.x = p
	for _i in 30:
		await process_frame


func _collect_nodes_by_predicate(node: Node, out: Array, pred: Callable) -> void:
	if pred.call(node):
		out.append(node)
	for c in node.get_children():
		_collect_nodes_by_predicate(c, out, pred)


func _run() -> void:
	_parse_s1_mode()
	_set_marker("boot")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 24:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 10:
		await process_frame

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame)

	if s1_mode == "caps-and-attrib":
		await _run_caps_and_attrib()
	elif s1_mode == "sunny-and-reef":
		await _run_sunny_and_reef()
	elif s1_mode == "rain-10m":
		await _run_rain_10m()

	process_frame.disconnect(_on_sample_frame)
	_set_marker("done")
	await app.request_game_exit()
	quit(0)


func _run_caps_and_attrib() -> void:
	await _setup_rain_night_cottage()

	# Part 1: 60 / 45 / 30 FPS cap comparison (same quality, same camera, 30s each after 5s settle)
	var caps_results := {}
	for cap_val in [0, 45, 30]:
		var label := "cap_60_vsync" if cap_val == 0 else ("cap_%d" % cap_val)
		Engine.max_fps = cap_val
		_set_marker(label + "_settle")
		await _pause(5.0)
		caps_results[label] = await _sample_window(label, 30.0, true)
	Engine.max_fps = 0
	await _pause(3.0)

	# Part 2: A/B/A Bounded Bottleneck Attribution (10s per toggle, runtime diagnostic only!)
	var attrib := []
	attrib.append(await _sample_window("attrib_baseline_A", 10.0, false))

	# 2a. Ocean surface visibility while indoors
	var ocean_nodes: Array = []
	_collect_nodes_by_predicate(app.worlds, ocean_nodes, func(n: Node) -> bool:
		return n is MeshInstance3D and ("ocean" in n.name.to_lower() or "sea" in n.name.to_lower() or "water" in n.name.to_lower())
	)
	var ocean_vis: Array[bool] = []
	for n in ocean_nodes:
		ocean_vis.append(n.visible)
		n.visible = false
	await _pause(1.5)
	var r_ocean := await _sample_window("attrib_hide_ocean_meshes", 10.0, false)
	r_ocean["toggledNodesCount"] = ocean_nodes.size()
	attrib.append(r_ocean)
	for i in range(ocean_nodes.size()):
		ocean_nodes[i].visible = ocean_vis[i]

	# 2b. Reef water + sea life + coast life + wreck while indoors
	var marine_roots: Array[Node3D] = []
	for prop in ["reef_water", "coast_life", "wreck_interior", "coast_stream"]:
		var v = app.worlds.get(prop)
		if v is Node3D and is_instance_valid(v):
			marine_roots.append(v)
	var m_vis: Array[bool] = []
	for mr in marine_roots:
		m_vis.append(mr.visible)
		mr.visible = false
	await _pause(1.5)
	var r_marine := await _sample_window("attrib_hide_reef_sealife_stream", 10.0, false)
	r_marine["toggledRoots"] = marine_roots.map(func(x): return x.name)
	attrib.append(r_marine)
	for i in range(marine_roots.size()):
		marine_roots[i].visible = m_vis[i]

	# 2c. Exterior CoastalTown while indoors
	var town_was_vis := false
	if app.worlds.town != null and is_instance_valid(app.worlds.town):
		town_was_vis = app.worlds.town.visible
		app.worlds.town.visible = false
	await _pause(1.5)
	attrib.append(await _sample_window("attrib_hide_town_exterior", 10.0, false))
	if app.worlds.town != null and is_instance_valid(app.worlds.town):
		app.worlds.town.visible = town_was_vis

	# 2d. 3D Rain drops + Rain windows
	var rain_nodes: Array = []
	if app.worlds.rain_drops_node != null:
		rain_nodes.append(app.worlds.rain_drops_node)
	_collect_nodes_by_predicate(app.worlds, rain_nodes, func(n: Node) -> bool:
		return n is MeshInstance3D and ("rain" in n.name.to_lower() or "glass" in n.name.to_lower() or "window" in n.name.to_lower())
	)
	var r_vis: Array[bool] = []
	for rn in rain_nodes:
		r_vis.append(rn.visible)
		rn.visible = false
	await _pause(1.5)
	var r_rain := await _sample_window("attrib_hide_rain_and_glass", 10.0, false)
	r_rain["toggledNodesCount"] = rain_nodes.size()
	attrib.append(r_rain)
	for i in range(rain_nodes.size()):
		rain_nodes[i].visible = r_vis[i]

	# 2e. SDFGI diagnostic toggle (NEVER disabled in prod — purely for GPU cost attribution!)
	var env_res: Environment = app.lighting.env_res
	var sdfgi_was := env_res.sdfgi_enabled
	env_res.sdfgi_enabled = false
	await _pause(1.5)
	attrib.append(await _sample_window("attrib_disable_sdfgi_diag", 10.0, false))
	env_res.sdfgi_enabled = sdfgi_was

	# 2f. Dynamic light shadows diagnostic toggle
	var shadow_lights: Array = []
	_collect_nodes_by_predicate(app, shadow_lights, func(n: Node) -> bool:
		return n is Light3D and n.visible and n.shadow_enabled
	)
	for sl in shadow_lights:
		sl.shadow_enabled = false
	await _pause(1.5)
	var r_shd := await _sample_window("attrib_disable_shadows_diag", 10.0, false)
	r_shd["shadowLightsCount"] = shadow_lights.size()
	r_shd["shadowLightNames"] = shadow_lights.map(func(x): return x.name)
	attrib.append(r_shd)
	for sl in shadow_lights:
		sl.shadow_enabled = true

	# 2g. Cat & residents diagnostic pause/hide
	var cat_was := cat.visible if cat != null else false
	var res_was: bool = app.residents.visible if (app.residents != null and app.residents is Node3D) else false
	if cat != null:
		cat.visible = false
		cat.set_physics_process(false)
	if app.residents != null and app.residents is Node3D:
		app.residents.visible = false
	await _pause(1.5)
	attrib.append(await _sample_window("attrib_hide_cat_and_residents", 10.0, false))
	if cat != null:
		cat.visible = cat_was
		cat.set_physics_process(true)
	if app.residents != null and app.residents is Node3D:
		app.residents.visible = res_was

	# 2h. Restored baseline A verification
	await _pause(2.0)
	attrib.append(await _sample_window("attrib_baseline_A_restored", 10.0, false))

	_write_json("s1a_caps_and_attrib.json", {
		"sourceCommit": "5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c",
		"resolution": "1920x1080",
		"quality": "medium",
		"upsampling": "fsr2-77",
		"capsComparison": caps_results,
		"attributionABA": attrib,
	})


func _save_public_still(filename: String) -> void:
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path("res://../handoff/screenshots/te-ocean-energy-01")
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.88)


func _aim_at(eye_pos: Vector3, target: Vector3) -> void:
	pilot.global_position = Vector3(eye_pos.x, eye_pos.y - 1.60, eye_pos.z)
	var d := target - eye_pos
	pilot.rotation.y = atan2(-d.x, -d.z)
	var p := clampf(atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length())), -1.2, 1.2)
	pilot.pitch_rad = p
	if pilot.head != null:
		pilot.head.rotation.x = p


func _run_sunny_and_reef() -> void:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	for _i in 20:
		await process_frame

	# Capture 3 real player.camera current-production (4/10) ocean baseline stills (NO cat in frame!)
	# 1. Cottage window looking out at ocean (day)
	_aim_at(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _save_public_still("01_prod_cottage_window_sea_day.jpg")

	# 2. Nearshore coast slope & rocks looking over sea
	_aim_at(Vector3(1.8, 3.1, 10.5), Vector3(16.0, 0.2, 6.0))
	await _save_public_still("02_prod_coast_surf_day.jpg")

	# 3. Representative 30s Sunny Coast walk (native KEY_W along east wharf / shoreline)
	_aim_at(Vector3(2.2, 3.1, 11.0), Vector3(4.5, 1.8, -18.0))
	await _pause(1.0)
	_set_marker("sunny_coast_30s")
	var ev_down := InputEventKey.new()
	ev_down.keycode = KEY_W
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	var sunny_res := await _sample_window("sunny_coast_30s", 30.0, false)
	var ev_up := InputEventKey.new()
	ev_up.keycode = KEY_W
	ev_up.pressed = false
	Input.parse_input_event(ev_up)

	# 4. Representative 30s Shallow Reef Dive (real underwater swim + still)
	_aim_at(Vector3(24.0, -1.6, 4.0), Vector3(42.0, -2.8, -4.0))
	await _pause(1.5)
	await _save_public_still("03_prod_shallow_reef_underwater.jpg")
	_set_marker("reef_dive_30s")
	Input.parse_input_event(ev_down)
	var reef_res := await _sample_window("reef_dive_30s", 30.0, false)
	Input.parse_input_event(ev_up)

	_write_json("s1a_sunny_and_reef.json", {
		"sourceCommit": "5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c",
		"sunnyCoast30s": sunny_res,
		"shallowReefDive30s": reef_res,
	})


func _run_rain_10m() -> void:
	await _setup_rain_night_cottage()
	var minutes: Array = []
	var aborted := false
	var abort_reason := ""
	for m in range(1, 11):
		if FileAccess.file_exists(ABORT_PATH):
			aborted = true
			abort_reason = FileAccess.get_file_as_string(ABORT_PATH).strip_edges()
			break
		var res := await _sample_window("rain10m_min_%02d" % m, 60.0, true)
		res["minuteIndex"] = m
		minutes.append(res)
		# Save incremental checkpoint every minute in case of abort!
		_write_json("s1a_rain_night_10min.json", {
			"sourceCommit": "5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c",
			"completedMinutes": minutes.size(),
			"abortedEarly": aborted,
			"abortReason": abort_reason,
			"minutes": minutes,
		})

	var early_fps := 0.0
	var late_fps := 0.0
	if minutes.size() >= 4:
		early_fps = (float(minutes[0]["avgFps"]) + float(minutes[1]["avgFps"])) * 0.5
		late_fps = (float(minutes[-2]["avgFps"]) + float(minutes[-1]["avgFps"])) * 0.5
	_write_json("s1a_rain_night_10min.json", {
		"sourceCommit": "5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c",
		"completedMinutes": minutes.size(),
		"abortedEarly": aborted,
		"abortReason": abort_reason,
		"earlyMin1_2AvgFps": snapped(early_fps, 0.02),
		"lateLast2MinAvgFps": snapped(late_fps, 0.02),
		"fpsDecayPct": snapped(((early_fps - late_fps) / maxf(early_fps, 0.01)) * 100.0, 0.2) if early_fps > 0.0 else 0.0,
		"minutes": minutes,
	})
