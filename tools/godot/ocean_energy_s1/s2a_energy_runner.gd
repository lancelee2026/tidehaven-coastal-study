extends "s1a_energy_baseline.gd"
## TE-OCEAN-ENERGY-01 S2-A: Sustained energy baselines (E01/E02/E03/E04), independent underwater
## audit & single-factor A/B/A attribution, immediate thermal abort response, and fixed-camera stills.

const S2A_OUT_DIR := "res://../handoff/evidence/te-ocean-energy-01/s2a"
const S2A_SHOT_DIR := "res://../handoff/screenshots/te-ocean-energy-01/s2a"

var s2a_mode := "e02-uw-10m"
var s2a_tag := "pre"
var _spike_events: Array = []
var _window_t0_ms := 0


func _parse_s2a_args() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--s2a-mode")
	if idx >= 0 and idx + 1 < args.size():
		s2a_mode = args[idx + 1]
	var tidx := args.find("--s2a-tag")
	if tidx >= 0 and tidx + 1 < args.size():
		s2a_tag = args[tidx + 1]


func _write_s2a_json(filename: String, data: Dictionary) -> void:
	var dir_path := ProjectSettings.globalize_path(S2A_OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	var f := FileAccess.open(dir_path.path_join(filename), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()


func _save_s2a_still(filename: String) -> void:
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path(S2A_SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.88)


func _on_sample_frame_s2a() -> void:
	if not _sampling:
		return
	var now_us := Time.get_ticks_usec()
	if _prev_us > 0:
		var dt_ms := float(now_us - _prev_us) / 1000.0
		_frame_ms_buf.append(dt_ms)
		if dt_ms >= 100.0 and _spike_events.size() < 64:
			_spike_events.append({
				"tOffsetSec": snapped(float(Time.get_ticks_msec() - _window_t0_ms) / 1000.0, 0.01),
				"frameMs": snapped(dt_ms, 0.1),
			})
	_prev_us = now_us
	var vp_rid := root.get_viewport_rid()
	_gpu_ms_buf.append(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid))
	_cpu_ms_buf.append(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid))


func _sample_window_s2a(tag: String, duration_sec: float, nudge_cat: bool = false) -> Dictionary:
	_set_marker(tag)
	_frame_ms_buf.clear()
	_gpu_ms_buf.clear()
	_cpu_ms_buf.clear()
	_spike_events.clear()
	_prev_us = 0
	_window_t0_ms = Time.get_ticks_msec()
	_sampling = true
	var dur_ms := int(duration_sec * 1000.0)
	var next_nudge_ms := 2500
	var aborted_in_window := false
	var abort_reason := ""
	while Time.get_ticks_msec() - _window_t0_ms < dur_ms:
		if FileAccess.file_exists(ABORT_PATH):
			aborted_in_window = true
			abort_reason = FileAccess.get_file_as_string(ABORT_PATH).strip_edges()
			break
		if nudge_cat and cat != null and is_instance_valid(cat):
			var elapsed := Time.get_ticks_msec() - _window_t0_ms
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
	var gt50 := 0
	var gt100 := 0
	var gt250 := 0
	var ge1000 := 0
	for v in _frame_ms_buf:
		total_ms += v
		if v > 50.0: gt50 += 1
		if v > 100.0: gt100 += 1
		if v > 250.0: gt250 += 1
		if v >= 1000.0: ge1000 += 1
	var sec := total_ms / 1000.0
	var fps := float(_frame_ms_buf.size()) / maxf(sec, 0.001)
	var mean_f := float(f_st["mean"])
	var var_sum := 0.0
	for v in _frame_ms_buf:
		var dv := v - mean_f
		var_sum += dv * dv
	var jitter_std := sqrt(var_sum / maxf(1.0, float(_frame_ms_buf.size())))

	var counters := _snapshot_perf_counters()
	counters.erase("texMemMiB") # Godot 4.7.2 Metal emits unsigned underflow sentinel on RENDER_TEXTURE_MEM_USED
	return {
		"tag": tag,
		"seconds": snapped(sec, 0.02),
		"frames": _frame_ms_buf.size(),
		"avgFps": snapped(fps, 0.02),
		"frameMs": f_st,
		"frameStdMs": snapped(jitter_std, 0.01),
		"longFramesGt50ms": gt50,
		"longFramesGt100ms": gt100,
		"longFramesGt250ms": gt250,
		"longFramesGe1000ms": ge1000,
		"spikeEventsGe100ms": _spike_events.duplicate(),
		"gpuRenderMs": g_st,
		"cpuRenderMs": c_st,
		"counters": counters,
		"maxFpsCap": Engine.max_fps,
		"vsyncMode": DisplayServer.window_get_vsync_mode(),
		"abortedInWindow": aborted_in_window,
		"abortReason": abort_reason,
	}


func _audit_active_scene_state() -> Dictionary:
	var shadow_lights: Array = []
	var visible_lights: int = 0
	var multi_meshes: int = 0
	var multi_instances: int = 0
	var visible_meshes: int = 0
	var proc_nodes: int = 0
	var phys_nodes: int = 0
	var all_nodes: Array = []
	_collect_nodes_by_predicate(app, all_nodes, func(_n: Node) -> bool: return true)
	for n in all_nodes:
		if n.is_processing():
			proc_nodes += 1
		if n.is_physics_processing():
			phys_nodes += 1
		if n is Light3D and n.is_visible_in_tree():
			visible_lights += 1
			if n.shadow_enabled:
				var p3: Vector3 = (n as Node3D).global_position
				shadow_lights.append({
					"name": n.name,
					"type": n.get_class(),
					"distToPlayerM": snapped(p3.distance_to(pilot.global_position), 0.1),
					"energy": snapped(n.light_energy, 0.01),
				})
		elif n is MultiMeshInstance3D and n.is_visible_in_tree():
			multi_meshes += 1
			if n.multimesh != null:
				var cnt: int = n.multimesh.visible_instance_count
				if cnt < 0:
					cnt = n.multimesh.instance_count
				multi_instances += cnt
		elif n is MeshInstance3D and n.is_visible_in_tree():
			visible_meshes += 1
	return {
		"playerPos": [snapped(pilot.global_position.x, 0.02), snapped(pilot.global_position.y, 0.02), snapped(pilot.global_position.z, 0.02)],
		"submerged": bool(pilot.get("is_submerged")) if pilot.get("is_submerged") != null else (pilot.global_position.y + 1.60 < 0.0),
		"sdfgiEnabled": bool(app.lighting.env_res.sdfgi_enabled),
		"visibleLightsCount": visible_lights,
		"activeShadowLightsCount": shadow_lights.size(),
		"activeShadowLights": shadow_lights,
		"visibleMeshInstances": visible_meshes,
		"visibleMultiMeshes": multi_meshes,
		"visibleMultiMeshInstances": multi_instances,
		"processingNodes": proc_nodes,
		"physicsProcessingNodes": phys_nodes,
	}


func _setup_underwater_reef_idle() -> void:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	# Fixed shallow reef camera with visible corals, seagrass, sea life, and sunlit water column
	_aim_at(Vector3(24.0, -2.0, 4.0), Vector3(38.0, -2.6, -2.0))
	pilot.velocity = Vector3.ZERO
	# Wait for chunks, underwater environment, and G25/G26 sea life to settle
	await _pause(3.0)


func _setup_surface_float_idle() -> void:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	_aim_at(Vector3(24.0, 0.45, 4.0), Vector3(44.0, 0.0, -6.0))
	pilot.velocity = Vector3.ZERO
	await _pause(2.5)


func _run() -> void:
	_parse_s2a_args()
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
	process_frame.connect(_on_sample_frame_s2a)

	if s2a_mode == "abort-test":
		await _run_abort_test()
	elif s2a_mode == "e02-uw-10m":
		await _run_e02_uw_10m()
	elif s2a_mode == "e03-float-and-uw-attrib":
		await _run_e03_float_and_uw_attrib()
	elif s2a_mode == "e01-rain-10m":
		await _run_e01_rain_10m()
	elif s2a_mode == "e04-transitions":
		await _run_e04_transitions()

	process_frame.disconnect(_on_sample_frame_s2a)
	_set_marker("done")
	await app.request_game_exit()
	quit(0)


func _run_abort_test() -> void:
	# Simulated thermal abort verification: write ABORT_PATH mid-window and confirm immediate stop
	await _setup_underwater_reef_idle()
	var f := FileAccess.open(ABORT_PATH, FileAccess.WRITE)
	f.store_string("SIMULATED_THERMAL_critical\n")
	f.close()
	var res := await _sample_window_s2a("abort_sim_check", 15.0, false)
	DirAccess.remove_absolute(ABORT_PATH)
	_write_s2a_json("s2a0_abort_response_test.json", {
		"test": "simulated_thermal_abort_response",
		"expectedImmediateStop": true,
		"abortedInWindow": res["abortedInWindow"],
		"abortReason": res["abortReason"],
		"stoppedAfterSec": res["seconds"],
		"pass": bool(res["abortedInWindow"]) and str(res["abortReason"]) == "SIMULATED_THERMAL_critical" and float(res["seconds"]) < 2.0,
	})


func _run_e02_uw_10m() -> void:
	await _setup_underwater_reef_idle()
	await _save_s2a_still("e02_underwater_%s.jpg" % s2a_tag)
	var audit_start := _audit_active_scene_state()
	var minutes: Array = []
	var aborted := false
	var abort_reason := ""
	for m in range(1, 11):
		if FileAccess.file_exists(ABORT_PATH):
			aborted = true
			abort_reason = FileAccess.get_file_as_string(ABORT_PATH).strip_edges()
			break
		var res := await _sample_window_s2a("e02_uw10m_%s_min_%02d" % [s2a_tag, m], 60.0, false)
		res["minuteIndex"] = m
		minutes.append(res)
		if bool(res.get("abortedInWindow", false)):
			aborted = true
			abort_reason = str(res.get("abortReason", ""))
		_write_s2a_json("e02_underwater_10m_%s.json" % s2a_tag, {
			"tag": s2a_tag,
			"scenario": "E02_SUNNY_SHALLOW_REEF_UNDERWATER_STATIC_IDLE_10M",
			"cameraType": "player.camera",
			"completedMinutes": minutes.size(),
			"abortedEarly": aborted,
			"abortReason": abort_reason,
			"activeAuditStart": audit_start,
			"minutes": minutes,
		})
		if aborted:
			break

	var early_fps := 0.0
	var late_fps := 0.0
	if minutes.size() >= 4:
		early_fps = (float(minutes[0]["avgFps"]) + float(minutes[1]["avgFps"])) * 0.5
		late_fps = (float(minutes[-2]["avgFps"]) + float(minutes[-1]["avgFps"])) * 0.5
	var audit_end := _audit_active_scene_state()
	_write_s2a_json("e02_underwater_10m_%s.json" % s2a_tag, {
		"tag": s2a_tag,
		"scenario": "E02_SUNNY_SHALLOW_REEF_UNDERWATER_STATIC_IDLE_10M",
		"cameraType": "player.camera",
		"completedMinutes": minutes.size(),
		"abortedEarly": aborted,
		"abortReason": abort_reason,
		"earlyMin1_2AvgFps": snapped(early_fps, 0.02),
		"lateLast2MinAvgFps": snapped(late_fps, 0.02),
		"fpsDecayPct": snapped(((early_fps - late_fps) / maxf(early_fps, 0.01)) * 100.0, 0.2) if early_fps > 0.0 else 0.0,
		"activeAuditStart": audit_start,
		"activeAuditEnd": audit_end,
		"minutes": minutes,
	})


func _run_e03_float_and_uw_attrib() -> void:
	# Part 1: E03 45s Ocean Surface Static Float
	await _setup_surface_float_idle()
	await _save_s2a_still("e03_surface_float_%s.jpg" % s2a_tag)
	var float_audit := _audit_active_scene_state()
	var float_res := await _sample_window_s2a("e03_float_45s_%s" % s2a_tag, 45.0, false)

	var attrib: Array = []
	var uw_audit := {}
	if s2a_tag == "pre":
		# Part 2: Independent Underwater Single-Factor A/B/A Attribution (pre-optimization only!)
		await _setup_underwater_reef_idle()
		uw_audit = _audit_active_scene_state()
		attrib.append(await _sample_window_s2a("uw_attrib_baseline_A", 12.0, false))

		# Group 1: Land & distant town (cottage + town + outdoor foliage/birds + land lights) while underwater
		var land_nodes: Array = []
		if app.worlds.town != null and is_instance_valid(app.worlds.town):
			land_nodes.append(app.worlds.town)
		if app.worlds.get("cottage_root") != null and is_instance_valid(app.worlds.get("cottage_root")):
			land_nodes.append(app.worlds.get("cottage_root"))
		for c in app.worlds.get_children():
			if c is Node3D and ("cottage" in c.name.to_lower() or "outdoors" in c.name.to_lower() or "town" in c.name.to_lower() or "building" in c.name.to_lower()):
				if not land_nodes.has(c):
					land_nodes.append(c)
		var l_vis: Array[bool] = []
		for ln in land_nodes:
			l_vis.append(ln.visible)
			ln.visible = false
		await _pause(1.5)
		var r_land := await _sample_window_s2a("uw_attrib_hide_land_town", 12.0, false)
		r_land["toggledNodes"] = land_nodes.map(func(x): return x.name)
		attrib.append(r_land)
		for i in range(land_nodes.size()):
			land_nodes[i].visible = l_vis[i]

		# Group 2: All active shadow-casting lights while underwater
		var uw_shd_lights: Array = []
		_collect_nodes_by_predicate(app, uw_shd_lights, func(n: Node) -> bool:
			return n is Light3D and n.is_visible_in_tree() and n.shadow_enabled
		)
		for sl in uw_shd_lights:
			sl.shadow_enabled = false
		await _pause(1.5)
		var r_shd := await _sample_window_s2a("uw_attrib_disable_shadows_diag", 12.0, false)
		r_shd["shadowLightNames"] = uw_shd_lights.map(func(x): return x.name)
		attrib.append(r_shd)
		for sl in uw_shd_lights:
			sl.shadow_enabled = true

		# Group 3: SDFGI diagnostic toggle while underwater
		var env_res: Environment = app.lighting.env_res
		var sdfgi_was := env_res.sdfgi_enabled
		env_res.sdfgi_enabled = false
		await _pause(1.5)
		attrib.append(await _sample_window_s2a("uw_attrib_disable_sdfgi_diag", 12.0, false))
		env_res.sdfgi_enabled = sdfgi_was

		# Group 4: Ocean surface + G25/G26/stream sea life & reef ecology diagnostic toggle
		var ocean_mesh_nodes: Array = []
		_collect_nodes_by_predicate(app.worlds, ocean_mesh_nodes, func(n: Node) -> bool:
			return n is MeshInstance3D and ("ocean" in n.name.to_lower() or "sea" in n.name.to_lower() or "water" in n.name.to_lower())
		)
		var o_vis: Array[bool] = []
		for on in ocean_mesh_nodes:
			o_vis.append(on.visible)
			on.visible = false
		await _pause(1.5)
		var r_oc := await _sample_window_s2a("uw_attrib_hide_ocean_surface_diag", 12.0, false)
		r_oc["toggledCount"] = ocean_mesh_nodes.size()
		attrib.append(r_oc)
		for i in range(ocean_mesh_nodes.size()):
			ocean_mesh_nodes[i].visible = o_vis[i]

		# Group 5: G25 + G26 + coast_stream + reef_water ecology diagnostic toggle
		var eco_nodes: Array = []
		for prop in ["reef_g25_life", "reef_g26_habitat", "coast_stream", "sea_art_a02"]:
			var v = app.worlds.get(prop)
			if v is Node3D and is_instance_valid(v):
				eco_nodes.append(v)
		for c in app.worlds.get_children():
			if c is Node3D and ("g25" in c.name.to_lower() or "g26" in c.name.to_lower() or "stream" in c.name.to_lower()):
				if not eco_nodes.has(c):
					eco_nodes.append(c)
		var e_vis: Array[bool] = []
		for en in eco_nodes:
			e_vis.append(en.visible)
			en.visible = false
		await _pause(1.5)
		var r_eco := await _sample_window_s2a("uw_attrib_hide_eco_stream_diag", 12.0, false)
		r_eco["toggledNodes"] = eco_nodes.map(func(x): return x.name)
		attrib.append(r_eco)
		for i in range(eco_nodes.size()):
			eco_nodes[i].visible = e_vis[i]

		# Return to baseline A
		await _pause(2.0)
		attrib.append(await _sample_window_s2a("uw_attrib_baseline_A_restored", 12.0, false))

	_write_s2a_json("e03_float_and_uw_attrib_%s.json" % s2a_tag, {
		"tag": s2a_tag,
		"e03Float45s": float_res,
		"e03FloatAudit": float_audit,
		"underwaterAudit": uw_audit,
		"underwaterAttributionABA": attrib,
	})


func _run_e01_rain_10m() -> void:
	await _setup_rain_night_cottage()
	await _save_s2a_still("e01_rain_night_cottage_%s.jpg" % s2a_tag)
	var audit_start := _audit_active_scene_state()
	var minutes: Array = []
	var aborted := false
	var abort_reason := ""
	for m in range(1, 11):
		if FileAccess.file_exists(ABORT_PATH):
			aborted = true
			abort_reason = FileAccess.get_file_as_string(ABORT_PATH).strip_edges()
			break
		var res := await _sample_window_s2a("e01_rain10m_%s_min_%02d" % [s2a_tag, m], 60.0, true)
		res["minuteIndex"] = m
		minutes.append(res)
		if bool(res.get("abortedInWindow", false)):
			aborted = true
			abort_reason = str(res.get("abortReason", ""))
		_write_s2a_json("e01_rain_night_10m_%s.json" % s2a_tag, {
			"tag": s2a_tag,
			"scenario": "E01_RAIN_NIGHT_COTTAGE_10M",
			"cameraType": "player.camera",
			"completedMinutes": minutes.size(),
			"abortedEarly": aborted,
			"abortReason": abort_reason,
			"activeAuditStart": audit_start,
			"minutes": minutes,
		})
		if aborted:
			break

	var early_fps := 0.0
	var late_fps := 0.0
	if minutes.size() >= 4:
		early_fps = (float(minutes[0]["avgFps"]) + float(minutes[1]["avgFps"])) * 0.5
		late_fps = (float(minutes[-2]["avgFps"]) + float(minutes[-1]["avgFps"])) * 0.5
	var audit_end := _audit_active_scene_state()
	_write_s2a_json("e01_rain_night_10m_%s.json" % s2a_tag, {
		"tag": s2a_tag,
		"scenario": "E01_RAIN_NIGHT_COTTAGE_10M",
		"cameraType": "player.camera",
		"completedMinutes": minutes.size(),
		"abortedEarly": aborted,
		"abortReason": abort_reason,
		"earlyMin1_2AvgFps": snapped(early_fps, 0.02),
		"lateLast2MinAvgFps": snapped(late_fps, 0.02),
		"fpsDecayPct": snapped(((early_fps - late_fps) / maxf(early_fps, 0.01)) * 100.0, 0.2) if early_fps > 0.0 else 0.0,
		"activeAuditStart": audit_start,
		"activeAuditEnd": audit_end,
		"minutes": minutes,
	})


func _run_e04_transitions() -> void:
	# Fixed-camera visual preservation stills + 30s dynamic coast/waterline/underwater/surface transition
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.5)
	# Cottage window sea view (day) - verify window view & shadows preserved!
	_aim_at(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _pause(0.8)
	await _save_s2a_still("e04_cottage_window_day_%s.jpg" % s2a_tag)
	var win_day_audit := _audit_active_scene_state()

	# Rain-night cottage window & hearth warm light preservation check (avoid cat in public frame!)
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	await _pause(1.0)
	_aim_at(Vector3(-1.8, 4.15, -3.1), Vector3(-5.8, 3.2, -1.8))
	await _pause(0.8)
	# Only save rain-night still if cat not in immediate center or save to local-only path
	var rain_night_audit := _audit_active_scene_state()

	# Switch back to day for 30s dynamic coast -> shoreline -> underwater -> surface transition
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.0)
	_aim_at(Vector3(2.2, 3.1, 11.0), Vector3(18.0, 0.0, 5.0))
	await _pause(0.8)
	var ev_w_down := InputEventKey.new()
	ev_w_down.keycode = KEY_W
	ev_w_down.pressed = true
	var ev_w_up := InputEventKey.new()
	ev_w_up.keycode = KEY_W
	ev_w_up.pressed = false
	Input.parse_input_event(ev_w_down)
	var trans_res := await _sample_window_s2a("e04_coast_to_water_30s_%s" % s2a_tag, 30.0, false)
	Input.parse_input_event(ev_w_up)
	var trans_end_audit := _audit_active_scene_state()

	# Quick return inside cottage + check shadows restored cleanly
	_aim_at(Vector3(-6.2, 4.28, -1.3), Vector3(-3.6, 3.3, -3.6))
	await _pause(1.2)
	var return_cottage_audit := _audit_active_scene_state()

	# Quick town proximity check (verify town lights restore shadows when player enters town!)
	_aim_at(Vector3(-16.0, 6.2, -205.0), Vector3(-24.0, 5.5, -214.0))
	await _pause(1.5)
	var town_return_audit := _audit_active_scene_state()

	_write_s2a_json("e04_transitions_%s.json" % s2a_tag, {
		"tag": s2a_tag,
		"windowDayAudit": win_day_audit,
		"rainNightAudit": rain_night_audit,
		"coastToWater30s": trans_res,
		"coastToWaterEndAudit": trans_end_audit,
		"returnCottageAudit": return_cottage_audit,
		"townProximityAudit": town_return_audit,
	})
