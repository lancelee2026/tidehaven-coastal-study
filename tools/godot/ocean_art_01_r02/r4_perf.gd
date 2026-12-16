extends "../ocean_art_01/native.gd"
## TE-OCEAN-ART-01-R02 R4 formal performance runner (surface 45s ON/OFF, reef 30s ON/OFF,
## optional V09 15s ON risk screen). Preserves exact original routes, targets, Leg-5 turn,
## M4 Metal 1080p Medium FSR2 0.77, VSync cap60, and strict nominal thermal supervision.
## Zero screenshots or GPU readbacks during the measured window.

var _r4_route: Array = []
var _r4_next := 0
var _r4_last_thermal := 0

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
	var exp_path := "res://shaders/coastal_ocean.gdshader" if bool(m.get("oceanArt01FlagOff", false)) else "res://shaders/coastal_ocean_oa01.gdshader"
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha or m.shaderResourcePath != exp_path:
		errors.append("R02_R4_RUNTIME")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - (0.0 if m.oceanArt01FlagOff else 1.0)) > 0.001:
		errors.append("R02_R4_MATERIAL")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("R02_R4_DISPLAY")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _r4_last_thermal + 1000:
		_r4_last_thermal = Time.get_ticks_msec()
		var h := _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "R02_HOST_THERMAL"
	super._check_abort()

func _on_sample_frame_s2a() -> void:
	if not _sampling:
		return
	super._on_sample_frame_s2a()
	var ms := Time.get_ticks_msec()
	if ms < _r4_next and (_frame_ms_buf.is_empty() or _frame_ms_buf.back() < 33.333):
		return
	_r4_next = ms + 200
	_r4_route.append({
		"ms": ms - _window_t0_ms,
		"frameEnd": _frame_ms_buf.size() - 1,
		"feet": _bare(pilot.global_position),
		"look": _bare(-cam.global_basis.z),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"focused": root.has_focus(),
		"menu": app.life_ui.any_panel_open(),
		"aboveFar": stream._above_water_far,
		"outcropShadows": stream._daylight_outcrop_shadows,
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

func _record_window(zone: String, seconds: float) -> void:
	_data["route"] = _r4_route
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
	await _window("r02_" + zone, seconds)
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
	checks.focus = not _r4_route.is_empty() and _r4_route.all(func(r): return r.focused and not r.menu)
	if zone != "v09":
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
	# Bracket the end with a host sample outside the measured interval.
	await _pause(5.3)

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	var zone := _arg("--oa01-case", "")
	_data["case"] = zone
	_data["r02Tag"] = _arg("--oa01-tag", "")
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	_data["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	_set_marker("r02_setup_" + zone)
	app.lighting.set_weather("night" if zone == "v09" else "day")
	app.worlds.set_hearth_enabled(zone == "v09")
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
	elif zone == "v09":
		travel_fixtures.append({"kind": "window pose only, live physics"})
		pilot.place_at_look(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5), pilot.eye_height)
		await _capture_mouse()
	else:
		checks.invalidCase = false
		return
	await _pause(3.0)
	if zone == "v09":
		var deadline := Time.get_ticks_msec() + 11500
		while cat.state != "rest" and Time.get_ticks_msec() < deadline and _stop.is_empty():
			await _pause(0.10)
	_data["floraStart"] = _la03_counts_snapshot()
	_data["faunaStart"] = _la02_module_snapshot()
	var dur: float = 45.60 if zone == "surface" else (30.60 if zone == "reef" else 15.40)
	await _record_window(zone, dur)
	_data["floraAfter"] = _la03_counts_snapshot()
	if zone == "reef" and _data.manifest.oceanArt01Enabled and checks.get("validReef", false):
		var b: Dictionary = app.worlds.town.boat.snapshot()
		await _tap(KEY_F)
		var torch: bool = pilot.held_torch_on
		await _tap(KEY_F)
		checks.torch = torch and not pilot.held_torch_on
		await _controls_and_save()
		checks.boatPreserved = (b == app.worlds.town.boat.snapshot())
		_data["boatBeforeAfter"] = [b, app.worlds.town.boat.snapshot()]
	_data["waypoints"] = _route_trace
	_write_report()
	await _align_clean_logger_exit()
