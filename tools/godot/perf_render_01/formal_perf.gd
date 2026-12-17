extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01 formal performance & protection runner:
## - surface_on (45.6s PERF ON + OA01 ON + post-window visuals, shore-loop, boat/dry_hull, FFT pause/resume)
## - surface_off (45.6s PERF OFF + OA01 ON + post-window paired visuals)
## - surface_oa_off (45.6s PERF ON + OA01 OFF)
## - reef_on (30.6s PERF ON + OA01 ON + post-window reef visual, torch, harvest/observe, isolated F5/F9)
## - rain_night_on (30.6s PERF ON + OA01 ON rain-night V09 cottage lamps/hearth/cat protection)
## Zero per-frame I/O or screenshots during any timed window.

const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

var _p_route: Array = []
var _p_next := 0
var _p_last_thermal := 0
var _p_prev_yaw := 0.0
var _p_has_prev_yaw := false

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["perfRender01Vis"] = app.worlds.perf_render_01_vis_enabled
	m["perfRender01Gi"] = app.worlds.perf_render_01_gi_enabled
	m["perfGiDemotedMeshes"] = app.library._perf_gi_demoted_meshes.size()
	m["perfCase"] = _arg("--perf-case", "")
	var exp_path := "res://shaders/coastal_ocean.gdshader" if bool(m.get("oceanArt01FlagOff", false)) else "res://shaders/coastal_ocean_oa01.gdshader"
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha or m.shaderResourcePath != exp_path:
		errors.append("PERF_FORMAL_RUNTIME")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - (0.0 if m.oceanArt01FlagOff else 1.0)) > 0.001:
		errors.append("PERF_FORMAL_MATERIAL")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("PERF_FORMAL_DISPLAY")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _p_last_thermal + 1000:
		_p_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "PERF_HOST_THERMAL"
	super._check_abort()

func _on_sample_frame_s2a() -> void:
	if not _sampling:
		return
	super._on_sample_frame_s2a()
	var ms := Time.get_ticks_msec()
	var last_wall: float = float(_frame_ms_buf.back()) if not _frame_ms_buf.is_empty() else 0.0
	if ms < _p_next and last_wall < 33.333:
		return
	_p_next = ms + 200
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var dyaw := wrapf(yaw_deg - _p_prev_yaw, -180.0, 180.0) if _p_has_prev_yaw else 0.0
	_p_prev_yaw = yaw_deg
	_p_has_prev_yaw = true
	_p_route.append({
		"ms": ms - _window_t0_ms,
		"frameEnd": _frame_ms_buf.size() - 1,
		"wallMs": snappedf(last_wall, 0.001),
		"leg": _oa01_turns.size(),
		"feet": _bare(pilot.global_position),
		"look": _bare(forward),
		"eye": _bare(cam.global_position),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"mode": pilot.water_mode,
		"focused": root.has_focus(),
		"menu": app.life_ui.any_panel_open(),
		"aboveFar": stream._above_water_far,
		"outcropShadows": stream._daylight_outcrop_shadows,
		"offshoreTownCull": app.worlds._perf_offshore_town_cull,
		"farTownCull": app.worlds._energy_far_town_cull,
		"loaded": stream.loads,
		"released": stream.releases,
		"active": stream.active.size(),
		"visible": stream.visible_tiles_count,
		"lastCommitUs": stream.last_commit_us,
		"fft": app.worlds.ocean_s2b.wave_generator.dispatch_count,
		"cat": cat.state,
		"counters": _counters(),
	})

func _align_clean_logger_exit() -> void:
	if not _expected_telemetry:
		return
	var deadline := Time.get_ticks_msec() + 5500
	while Time.get_ticks_msec() < deadline:
		var h: Dictionary = _host_now()
		var age := Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
		if age >= 3.7 and age <= 4.6:
			break
		await _pause(0.15)

func _save_shot(filename: String, eye: Vector3, look_target: Vector3, eye_h: float, wmode: int, settle_frames: int = 12) -> Dictionary:
	var out_dir := OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	if out_dir.is_empty():
		out_dir = "/tmp"
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(eye, look_target, eye_h)
	pilot.water_mode = wmode
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED if wmode == pilot.WaterMode.LAND else CharacterBody3D.MOTION_MODE_FLOATING
	for _i in settle_frames:
		await process_frame
	var img := root.get_texture().get_image()
	var full_path := out_dir.path_join(filename)
	var err := img.save_jpg(full_path, 0.90)
	return {
		"file": filename,
		"saved": err == OK,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"counters": _counters(),
		"offshoreTownCull": app.worlds._perf_offshore_town_cull,
		"farTownCull": app.worlds._energy_far_town_cull,
		"g20AboveWaterFar": stream._above_water_far,
		"g20VisibleTiles": stream.visible_tiles_count,
		"g20ActiveTiles": stream.active.size(),
	}

func _run_shore_loop_r02_fixture() -> Dictionary:
	pilot.set_physics_process(true)
	pilot.set_process_unhandled_input(true)
	var bed_start: float = app.worlds.sample_bed_height(SHORE_START_XZ.x, SHORE_START_XZ.y)
	var y0: float = bed_start + 0.12
	pilot.place_at_look(Vector3(SHORE_START_XZ.x, y0 + 1.6, SHORE_START_XZ.y), Vector3(SHORE_LOOK_X, y0 + 0.4, SHORE_START_XZ.y), 1.6)
	await _capture_mouse()
	await _pause(0.65)
	var settled: Vector3 = pilot.global_position
	var start_mode: int = pilot.water_mode
	var start_offshore: bool = app.worlds._perf_offshore_town_cull

	await _hold(KEY_W, WALK_IN_SEC)
	var sea_pos: Vector3 = pilot.global_position
	var sea_mode: int = pilot.water_mode
	var sea_offshore: bool = app.worlds._perf_offshore_town_cull
	var sea_above_far: bool = stream._above_water_far

	var down := await _descend(DIVE_TARGET_Y)
	var down_pos: Vector3 = pilot.global_position
	var down_mode: int = pilot.water_mode
	var down_above_far: bool = stream._above_water_far
	var down_vis_tiles: int = stream.visible_tiles_count

	await _rise()
	await _pause(0.8)
	var rise_pos: Vector3 = pilot.global_position
	var rise_mode: int = pilot.water_mode

	var back := await _walk_player(SHORE_START_XZ.x, SHORE_START_XZ.y, RETURN_RADIUS_M, RETURN_TIMEOUT_SEC)
	var back_pos: Vector3 = pilot.global_position
	var final_mode: int = pilot.water_mode
	var final_offshore: bool = app.worlds._perf_offshore_town_cull
	var final_dist := Vector2(back_pos.x, back_pos.z).distance_to(SHORE_START_XZ)
	return {
		"startXZ": [SHORE_START_XZ.x, SHORE_START_XZ.y],
		"settledFeet": _bare(settled),
		"startMode": start_mode,
		"startOffshoreTownCull": start_offshore,
		"afterWalkInFeet": _bare(sea_pos),
		"afterWalkInMode": sea_mode,
		"afterWalkInOffshoreTownCull": sea_offshore,
		"afterWalkInAboveFar": sea_above_far,
		"downReached": down,
		"afterDownFeet": _bare(down_pos),
		"afterDownMode": down_mode,
		"afterDownAboveFar": down_above_far,
		"afterDownVisibleTiles": down_vis_tiles,
		"afterRiseFeet": _bare(rise_pos),
		"afterRiseMode": rise_mode,
		"backReached": back,
		"finalFeet": _bare(back_pos),
		"finalDistXZ": snappedf(final_dist, 0.0001),
		"finalMode": final_mode,
		"finalOffshoreTownCull": final_offshore,
		"passed": (start_mode == pilot.WaterMode.LAND and sea_mode == pilot.WaterMode.SURFACE_SWIM and down and down_mode == pilot.WaterMode.SUBMERGED and not down_above_far and back and final_mode == pilot.WaterMode.LAND and not final_offshore),
	}

func _record_window(zone: String, seconds: float) -> void:
	_data["route"] = _p_route
	_data["entryTicksMs"] = Time.get_ticks_msec()
	_data["entryHost"] = _host_now()
	var h: Dictionary = _data.entryHost
	var age: float = Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and _nominal(h) and age >= 0.0 and age < 6.0 and h.pmsetThermWarn == false
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	if zone == "surface":
		_oa01_surface_timing = true
		_oa01_surface_sampler()
		_oa01_follow_surface.call_deferred([Vector2(27.5, 3.8), Vector2(34.0, -2.2), Vector2(27.5, 9.6), Vector2(18.5, 7.2)])
	elif zone == "reef":
		timing = true
		_native_samples("reef")
		_follow_native.call_deferred([Vector3(46.2, -1.42, 7.8), Vector3(43.8, -1.52, 12.1)], [Vector3(38.6, -1.46, 9.4)])
	await _window("perf_" + _arg("--perf-case", zone), seconds)
	_oa01_surface_timing = false
	timing = false
	process_frame.disconnect(_on_sample_frame_s2a)
	_data["timerCpuMs"] = _cpu_ms_buf.duplicate()
	_data["timerGpuMs"] = _gpu_ms_buf.duplicate()
	_data["turns"] = _oa01_turns
	_data["windowTicksMs"] = _window_t0_ms
	while (swimming or _oa01_surface_moving) and _stop.is_empty():
		await physics_frame
	if _data.windows.is_empty():
		checks.recorded = false
		return
	var w: Dictionary = _data.windows[0]
	checks.recorded = float(w.secs) >= floor(seconds) and not w.rawFrameMs.is_empty()
	checks.focus = not _p_route.is_empty() and _p_route.all(func(r): return r.focused and not r.menu)
	if zone != "rain_night":
		var samples: Array = swam if zone == "reef" else _oa01_surface_samples
		var dist := 0.0
		for i in range(1, samples.size()):
			dist += _point(samples[i].feet).distance_to(_point(samples[i - 1].feet))
		_data["motion"] = {"distanceM": dist, "samples": samples, "legs": swim_result if zone == "reef" else _oa01_surface_legs}
		if zone == "surface":
			checks.validSurface = dist > 140.0 and _oa01_surface_legs.size() >= 12 and _oa01_surface_legs.slice(0, -1).all(func(r): return r.arrived) and samples.all(func(r): return r.waterMode == pilot.WaterMode.SURFACE_SWIM)
		else:
			checks.validReef = dist > 55.0 and swim_result.size() >= 6 and swim_result.all(func(r): return r.arrived) and swam.all(func(r): return r.submerged and r.ready and r.targetLoaded)
	else:
		checks.rainNight = w.before.hearth and w.after.hearth and w.before.weather == "night" and w.after.weather == "night" and w.before.fixtures and w.after.fixtures
	_write_report()
	await _pause(5.3)

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	var pcase := _arg("--perf-case", "surface_on")
	_data["perfCase"] = pcase
	var zone := "surface" if pcase.begins_with("surface") else ("reef" if pcase == "reef_on" else "rain_night")
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	_data["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	_set_marker("perf_setup_" + pcase)
	app.lighting.set_weather("night" if zone == "rain_night" else "day")
	app.worlds.set_hearth_enabled(zone == "rain_night")

	if zone == "surface":
		await _surface_fixture(19.5, 6.2)
		await _aim(Vector3(36.0, 0.2, 1.5))
	elif zone == "reef":
		await _surface_fixture(42.0, 10.0)
		checks.nativeDive = await _descend(-1.35)
		await _equip()
		_data["entryLeg"] = await _swim_leg(OA01_REEF_START, 0.55, 13.0)
		checks.reefReady = _data.entryLeg.arrived and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
		await _aim(cam.global_position + Vector3(8.0, 6.15, -4.0))
		_data["upLook"] = _bare(-cam.global_basis.z)
	elif zone == "rain_night":
		travel_fixtures.append({"kind": "window pose only, live physics"})
		pilot.place_at_look(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5), pilot.eye_height)
		await _capture_mouse()

	await _pause(3.0)
	if zone == "rain_night":
		var deadline := Time.get_ticks_msec() + 11500
		while cat.state != "rest" and Time.get_ticks_msec() < deadline and _stop.is_empty():
			await _pause(0.10)

	_data["floraStart"] = _la03_counts_snapshot()
	_data["faunaStart"] = _la02_module_snapshot()
	var dur: float = 45.60 if zone == "surface" else 30.60
	await _record_window(zone, dur)
	_data["floraAfter"] = _la03_counts_snapshot()

	# Post-window protection & visuals (strictly outside timed windows!)
	if _stop.is_empty():
		if pcase == "surface_on" or pcase == "surface_off":
			var sfx := "on" if pcase == "surface_on" else "off"
			var shots := {}
			shots["poseA"] = await _save_shot("surface_poseA_" + sfx + ".jpg", Vector3(18.93, 0.35, 7.16), Vector3(18.93, 0.35, 7.16) + Vector3(-0.692, -0.088, -0.716).normalized() * 20.0, 0.66, pilot.WaterMode.SURFACE_SWIM)
			shots["poseB"] = await _save_shot("surface_poseB_" + sfx + ".jpg", Vector3(30.5, 0.35, 0.8), Vector3(30.5, 0.35, 0.8) + Vector3(0.745, -0.008, -0.668).normalized() * 20.0, 0.66, pilot.WaterMode.SURFACE_SWIM)
			shots["indoorDay"] = await _save_shot("indoor_cottage_day_" + sfx + ".jpg", Vector3(-2.6, 4.15, 1.2), Vector3(1.8, 3.85, -0.4), 1.62, pilot.WaterMode.LAND)
			_data["visualShots"] = shots
			pilot.set_physics_process(true)
			pilot.set_process_unhandled_input(true)
			if pcase == "surface_on":
				_data["shoreLoop"] = await _run_shore_loop_r02_fixture()
				checks.shoreLoopPassed = bool(_data.shoreLoop.passed)
				await _oa01_v08_boat_lifecycle()
				await _oa01_fft_pause_resume_lifecycle()
		elif pcase == "reef_on" and checks.get("validReef", false):
			var shots := {}
			shots["reefUp"] = await _save_shot("reef_underwater_on.jpg", Vector3(34.0, -2.35, 7.5), Vector3(42.0, 3.80, 3.5), 0.66, pilot.WaterMode.SUBMERGED, 24)
			_data["visualShots"] = shots
			pilot.set_physics_process(true)
			pilot.set_process_unhandled_input(true)
			await _surface_fixture(42.0, 10.0)
			await _descend(-1.35)
			await _swim_leg(OA01_REEF_START, 0.55, 13.0)
			var b_before: Dictionary = app.worlds.town.boat.snapshot()
			await _tap(KEY_F)
			var torch_on: bool = pilot.held_torch_on
			await _tap(KEY_F)
			checks.torch = torch_on and not pilot.held_torch_on
			await _controls_and_save()
			var b_after: Dictionary = app.worlds.town.boat.snapshot()
			checks.boatPreserved = (b_before == b_after)
			_data["boatBeforeAfter"] = [b_before, b_after]
			_data["isolatedSlotPath"] = app.session_path
			_data["isolatedSlotSha256"] = FileAccess.get_sha256(app.session_path)
			var slot_txt := FileAccess.get_file_as_string(app.session_path)
			var parsed = JSON.parse_string(slot_txt)
			if parsed is Dictionary:
				_data["isolatedSlotMeta"] = {
					"schemaVersion": parsed.get("schemaVersion", ""),
					"townStory": parsed.get("townStory", ""),
					"world": parsed.get("world", ""),
					"nonEmpty": slot_txt.length() > 100,
				}
				checks.isolatedSaveSchema = str(parsed.get("schemaVersion", "")) == "2.1.0" and str(parsed.get("townStory", "")) == "g33b"
		elif pcase == "rain_night_on":
			# Capture window-outward night shot (no cat in frame: standing right at sea window looking out + frame/lamp edge)
			var shots := {}
			shots["nightWindow"] = await _save_shot("rain_night_window_on.jpg", Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5), pilot.eye_height, pilot.WaterMode.LAND, 18)
			_data["visualShots"] = shots
			_data["lightingState"] = app.lighting.get_state_dict()
			_data["catPosAtEnd"] = _bare(cat.global_position)

	_data["waypoints"] = _route_trace
	_write_report()
	await _align_clean_logger_exit()
