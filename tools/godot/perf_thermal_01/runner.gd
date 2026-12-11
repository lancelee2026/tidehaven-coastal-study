extends "../core01/route.gd"
## Full-stack thermal development instrumentation. Staged controls are never production defaults.

const SOURCE := "20a53fcce00e10d151827db01f6b3890a81d4198"
var _thermal_dir := ""
var _thermal_scene := ""
var _mode := ""
var _stop := ""
var _data: Dictionary = {}
var _expected_telemetry := false
var _finishing := false


func _arg(key: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	var index := args.find(key)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback


func _run() -> void:
	_thermal_dir = OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	if not _thermal_dir.begins_with("/tmp/"):
		printerr("THERMAL_RUN_DIRECTORY_REQUIRED")
		quit(2)
		return
	_thermal_scene = _arg("--thermal-scene", "home")
	_mode = _arg("--thermal-mode", "baseline")
	var clock := Timer.new()
	clock.wait_time = 0.25
	clock.timeout.connect(_check_abort)
	root.add_child(clock)
	clock.start()
	_set_marker("cold_start")
	if _thermal_scene == "empty":
		_setup_empty()
	else:
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		app = current_scene
		pilot = app.player
		cam = pilot.camera
		cat = app.cat_companion
		boat = app.worlds.town.boat if app.worlds.town != null else null
	for _i in 24:
		await process_frame
	var manifest := _make_manifest()
	var errors := _manifest_errors(manifest)
	_data = {"manifest": manifest, "manifestErrors": errors, "windows": [], "scene": _thermal_scene, "mode": _mode}
	if not errors.is_empty():
		await _finish_thermal(2)
		return
	_set_marker("setup")
	match _thermal_scene:
		"home":
			if app.life_ui.is_dialogue_open():
				await _tap_key(KEY_ESCAPE)
			await _capture_mouse()
			await _go(-3.68, -2.68)
			await _tap_key(KEY_C)
			if not pilot.is_seated or pilot.active_seat.get("id", "") != "living_sofa":
				_data.manifestErrors.append("SOFA_FIXTURE_DID_NOT_SEAT")
				await _finish_thermal(2)
				return
			# Known seat by native input, then a reproducible view-only fixture.
			# Bounded mouse aiming can stop early after the sofa's initial large yaw.
			var view := (Vector3(12.0, 2.84, -2.55) - cam.global_position).normalized()
			pilot.rotation.y = atan2(-view.x, -view.z)
			pilot.pitch_rad = asin(view.y)
			pilot.head.rotation.x = pilot.pitch_rad
		"reef":
			if app.life_ui.is_dialogue_open():
				await _tap_key(KEY_ESCAPE)
			# Performance fixture sets only the camera/ground position. Ctrl enters
			# SUBMERGED through the live physics path before motion settles.
			_aim_at(Vector3(24.0, -2.0, 4.0), Vector3(38.0, -2.6, -2.0))
			await _hold(KEY_CTRL, 0.12)
		"empty":
			pass
		_:
			_data.manifestErrors.append("UNKNOWN_SCENE")
			await _finish_thermal(2)
			return
	await _pause(8.0)
	if not _awaited_good_host():
		_data.manifestErrors.append("HOST_NOT_READY_OR_PID_MISMATCH")
		await _finish_thermal(2)
		return
	if _thermal_scene == "reef" and pilot.water_mode != pilot.WaterMode.SUBMERGED:
		_data.manifestErrors.append("REEF_FIXTURE_NOT_SUBMERGED")
	if _thermal_scene == "home":
		if app.lighting.current_weather != "night":
			_data.manifestErrors.append("HOME_FIXTURE_NOT_NIGHT")
		if (-cam.global_basis.z).x < 0.98:
			_data.manifestErrors.append("HOME_CAMERA_NOT_FACING_SEA")
	if not _data.manifestErrors.is_empty():
		await _finish_thermal(2)
		return
	_expected_telemetry = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	if _mode == "probe":
		await _simulated_stop()
	elif _mode == "profile":
		await _profile_probe()
	elif _mode == "smoke":
		_report = {"checks": {}}
		await _restore()
		_data["smoke"] = {"checks": _report.checks, "ownedCups": _report.get("savedCups")}
		if _report.checks.is_empty() or _report.checks.values().has(false):
			_data.manifestErrors.append("ISOLATED_F9_SMOKE_FAILED")
	elif _mode in ["sdfgi", "native", "cap30", "fft_pause"]:
		await _ablation()
	else:
		await _window("baseline", float(_arg("--thermal-seconds", "75")))
	await _finish_thermal(3 if not _stop.is_empty() else 0)


func _setup_empty() -> void:
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	root.scaling_3d_scale = 0.77
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	cam = camera


func _make_manifest() -> Dictionary:
	var m := {} if _thermal_scene == "empty" else _build_strict_runtime_manifest()
	m.merge({"pid": OS.get_process_id(), "sourceSha": _source_sha(), "productionSourceSha": SOURCE,
		"version": Engine.get_version_info().string, "debugBuild": OS.is_debug_build(),
		"os": OS.get_name(), "model": OS.get_model_name(), "architecture": Engine.get_architecture_name(),
		"driver": RenderingServer.get_current_rendering_driver_name(), "method": RenderingServer.get_current_rendering_method(),
		"screenRefreshHz": DisplayServer.screen_get_refresh_rate(), "window": [root.size.x, root.size.y],
		"scale": root.scaling_3d_scale, "scalingMode": root.scaling_3d_mode, "cap": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(), "adapter": RenderingServer.get_video_adapter_name(),
		"argv": Array(OS.get_cmdline_user_args())}, true)
	if _thermal_scene != "empty":
		m.merge({"quality": app.lighting.quality_tier, "core": bool(app.worlds.core_cat_life_enabled and cat != null and cat.core_life_enabled),
			"catClips": cat.get_animation_list_names().size() if cat != null else 0, "bowls": app.worlds.core_cat_bowls.size(),
			"bike": is_instance_valid(app.worlds.town.bicycle) if app.worlds.town != null else false}, true)
	return m


func _manifest_errors(m: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if _thermal_scene != "empty":
		errors = _validate_runtime_manifest_or_fail(m)
	var output: Array = []
	var source_ok := OS.execute("/usr/bin/git", ["-C", ProjectSettings.globalize_path("res://.."),
		"diff", "--quiet", SOURCE, "--", "godot/"], output) == 0
	if not source_ok:
		errors.append("PRODUCTION_SOURCE_DRIFT")
	if m.sourceSha.length() != 40 or m.driver != "metal" or m.method != "forward_plus" or "M4" not in m.adapter:
		errors.append("ENGINE_PLATFORM_MISMATCH")
	if m.window != [1920, 1080] or absf(m.scale - 0.77) > 0.01 or m.scalingMode != Viewport.SCALING_3D_MODE_FSR2 or m.cap != 60 or m.vsync != DisplayServer.VSYNC_ENABLED:
		errors.append("RENDER_PROFILE_MISMATCH")
	if _thermal_scene != "empty":
		if m.worldIdentity.appCurrentWorld != "town" or not m.worldIdentity.a03NodePresent or not m.worldIdentity.oceanS2bPresent:
			errors.append("WORLD_AND_SEA_STACK_MISMATCH")
		if not m.energyOptEnabled or not m.lightingEnergyOptEnabled or not m.core or not m.bike or m.catClips != 51 or m.bowls != 2 or m.quality != "medium":
			errors.append("FULL_STACK_MISMATCH")
		if m.worldIdentity.oceanS2bMode != "MIT_FFT_128x128_2C_30HZ":
			errors.append("FFT_PROFILE_MISMATCH")
	return errors


func _set_marker(tag: String) -> void:
	var f := FileAccess.open(_thermal_dir.path_join("phase.tmp"), FileAccess.WRITE)
	if f != null:
		f.store_string(tag)
		f.close()
		DirAccess.rename_absolute(_thermal_dir.path_join("phase.tmp"), _thermal_dir.path_join("phase"))


func _awaited_good_host() -> bool:
	var host: Variant = JSON.parse_string(FileAccess.get_file_as_string(_thermal_dir.path_join("host.json")))
	if not host is Dictionary or int(host.get("pid", 0)) != OS.get_process_id() or host.samples.is_empty() or host.thermalAbortTriggered != null:
		return false
	var last: Dictionary = host.samples.back()
	return last.thermalStateRaw != null and last.thermalStateRaw < 2 and last.systemLoadApiW != null and last.godotCpuPct != null


func _check_abort() -> void:
	var abort_path := _thermal_dir.path_join("abort")
	if FileAccess.file_exists(abort_path):
		_stop = FileAccess.get_file_as_string(abort_path).strip_edges()
	elif _expected_telemetry:
		var changed := FileAccess.get_modified_time(_thermal_dir.path_join("host.json"))
		if Time.get_unix_time_from_system() - changed > 15.0:
			_stop = "TELEMETRY_STALE"
	if not _stop.is_empty() and not _sampling and not _finishing and _data.has("manifestErrors") and _mode != "probe":
		await _finish_thermal(3)


func _simulated_stop() -> void:
	_set_marker("simulated_stop_wait")
	var probe := FileAccess.open(_thermal_dir.path_join("abort"), FileAccess.WRITE)
	probe.store_string("SIMULATED_STOP_MARKER")
	probe.close()
	var deadline := Time.get_ticks_msec() + 3000
	while _stop.is_empty() and Time.get_ticks_msec() < deadline:
		await _pause(0.1)


func _audit_window() -> Dictionary:
	var forward := -cam.global_basis.z
	var at := cam.global_position
	var audit := {"eye": [at.x, at.y, at.z], "direction": [forward.x, forward.y, forward.z],
		"focused": root.has_focus(), "scale": root.scaling_3d_scale, "scalingMode": root.scaling_3d_mode,
		"cap": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode()}
	if _thermal_scene == "empty":
		return audit
	audit.merge(_audit_active_scene_state())
	var stream: Node = app.worlds.reef_water.g20_stream
	var active_env: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	audit.merge({"weather": app.lighting.current_weather, "waterMode": pilot.water_mode, "seat": pilot.active_seat.get("id", ""),
		"hearth": app.worlds.hearth_enabled, "fixtures": app.lighting.fixtures_enabled,
		"activeCameraSdfgi": active_env.sdfgi_enabled, "cameraUsesOverrideEnvironment": cam.environment != null,
		"ocean": app.worlds.ocean_s2b.get_diagnostics(), "chunkLoads": stream.loads,
		"chunkReleases": stream.releases, "chunkActive": stream.get("active").size() if stream.get("active") is Dictionary else null,
		"catState": cat.state, "catStats": cat.stats.duplicate(true), "residentActors": app.residents.actors.size(),
		"audioMuted": app.audio_env.muted})
	return audit


func _window(label: String, seconds: float) -> void:
	if not _stop.is_empty():
		return
	var before := _audit_window()
	_frame_ms_buf.clear()
	_gpu_ms_buf.clear()
	_cpu_ms_buf.clear()
	_spike_events.clear()
	_prev_us = 0
	_window_t0_ms = Time.get_ticks_msec()
	var start := Time.get_unix_time_from_system()
	_set_marker(label)
	_sampling = true
	var next_audit := _window_t0_ms + 15000
	var counters: Array = []
	while Time.get_ticks_msec() - _window_t0_ms < seconds * 1000 and _stop.is_empty():
		if Time.get_ticks_msec() >= next_audit:
			next_audit += 15000
			var row := _counters()
			row["unixSec"] = Time.get_unix_time_from_system()
			counters.append(row)
		await _pause(0.23)
	_sampling = false
	var end := Time.get_unix_time_from_system()
	_set_marker("between_windows")
	var secs := 0.0
	for v in _frame_ms_buf:
		secs += v * 0.001
	var nonzero_gpu := _gpu_ms_buf.any(func(value): return value > 0.0)
	_data.windows.append({"label": label, "startUnix": start, "endUnix": end, "secs": secs, "frameMs": _stats_ms(_frame_ms_buf),
		"fps": _frame_ms_buf.size() / maxf(secs, 0.001), "rawFrameMs": _frame_ms_buf.duplicate(),
		"gpuRenderMs": _stats_ms(_gpu_ms_buf) if nonzero_gpu else null, "gpuTimerStatus": "AVAILABLE" if nonzero_gpu else "NOT_AVAILABLE",
		"cpuRenderMs": _stats_ms(_cpu_ms_buf), "before": before, "after": _audit_window(),
		"counters": counters, "finalCounters": _counters(), "stop": _stop})
	_write_report()


func _counters() -> Dictionary:
	return {"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"triangles": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"nodeCount": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resourceCount": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"vramMiB": float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0}


func _ablation() -> void:
	_data["diagnosticOnly"] = true
	await _window("control_a", 35.0)
	if not _stop.is_empty():
		return
	var env: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	var ocean: Node = app.worlds.ocean_s2b
	var original_gi: bool = env.sdfgi_enabled
	match _mode:
		"sdfgi":
			if not original_gi:
				_data.manifestErrors.append("SDFGI_ALREADY_OFF")
				return
			env.sdfgi_enabled = false
		"native":
			root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			root.scaling_3d_scale = 1.0
		"cap30":
			Engine.max_fps = 30
		"fft_pause":
			ocean.fft_enabled = false
	await _pause(4.0)
	await _window("diagnostic_" + _mode, 35.0)
	Engine.max_fps = 60
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	root.scaling_3d_scale = 0.77
	env.sdfgi_enabled = original_gi
	if _mode == "fft_pause":
		ocean.fft_enabled = true
	if _mode in ["sdfgi", "fft_pause"]:
		await _pause(4.0)
		await _window("control_a_return", 35.0)


func _profile_probe() -> void:
	_data["diagnosticOnly"] = true
	_data["sampleToolPid"] = OS.create_process("/usr/bin/sample",
		[str(OS.get_process_id()), "4", "1", "-file", _thermal_dir.path_join("cpu-sample.txt")])
	await _pause(6.0)


func _write_report() -> void:
	var temp_path := _thermal_dir.path_join("run.json.tmp")
	var f := FileAccess.open(temp_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_data))
		f.close()
		DirAccess.rename_absolute(temp_path, _thermal_dir.path_join("run.json"))


func _finish_thermal(code: int) -> void:
	if _finishing:
		return
	_finishing = true
	_data["stop"] = _stop
	_data["exitCode"] = code if _data.manifestErrors.is_empty() else 2
	_write_report()
	print("THERMAL ", JSON.stringify({"scene": _thermal_scene, "mode": _mode, "windows": _data.windows.size(),
		"errors": _data.manifestErrors, "stop": _stop}))
	_set_marker("exit")
	if is_instance_valid(app):
		await app.request_game_exit()
	quit(_data.exitCode)
