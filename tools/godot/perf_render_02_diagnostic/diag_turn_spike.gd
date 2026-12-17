extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-02-DIAGNOSTIC | Bounded L3 Root-Cause Diagnostic Runner (D1)
## - Locked production source b58ff448 (R02 equivalent, ZERO production edits)
## - Single bounded diagnostic window (16.5 s <= 20 s) on the EXACT original surface route:
##     entry (19.5, 6.2) -> aim (36.0, 0.2, 1.5) -> 3.0 s settle ->
##     waypoints [(27.5, 3.8), (34.0, -2.2), (27.5, 9.6), (18.5, 7.2)]
##   covering Leg 1..4 (pre-turn straight), Leg 4->5 turn (yaw ~ -135 deg),
##   same-view recovery, and Leg 5..6 post-turn control.
## - Zero per-frame I/O, zero screenshots during timing, zero GPU readback/sync.
## - Exact 4-timestamp per-frame CPU/engine decomposition via temporary process/physics priority probes.
## - Writes ONE tiny trigger JSON on Leg 4 (x <= 22.8, ~1.1 s pre-turn) to arm a single
##   bounded /usr/bin/sample (3 s, 1 ms interval) from the supervisor wrapper.

class _DiagSpanProbe extends Node:
	var _cb: Callable

	func _init(proc_prio: int, phys_prio: int, cb: Callable) -> void:
		process_priority = proc_prio
		process_physics_priority = phys_prio
		_cb = cb

	func _process(_delta: float) -> void:
		_cb.call(0, Time.get_ticks_usec())

	func _physics_process(_delta: float) -> void:
		_cb.call(1, Time.get_ticks_usec())


const DIAG_WINDOW_SECS := 16.50
const SAMPLE_TRIGGER_LEG := 4
const SAMPLE_TRIGGER_MAX_X := 22.8

var _diag_frames: Array = []
var _diag_chunk_events: Array = []
var _diag_clock_bridge: Array = []
var _diag_recording := false
var _diag_t0_us := 0
var _diag_prev_pf_us := 0
var _diag_proc_start_us := 0
var _diag_proc_end_us := 0
var _diag_phys_cur_start_us := 0
var _diag_phys_sum_us := 0
var _diag_phys_ticks := 0
var _diag_prev_yaw := 0.0
var _diag_has_prev_yaw := false
var _diag_last_thermal := 0
var _diag_sample_trigger_path := ""
var _diag_sample_trigger_sent := false
var _diag_sample_trigger_info: Dictionary = {}
var _probe_start: Node = null
var _probe_end: Node = null


func _on_probe_start(kind: int, ts_us: int) -> void:
	if kind == 0:
		_diag_proc_start_us = ts_us
	else:
		_diag_phys_cur_start_us = ts_us


func _on_probe_end(kind: int, ts_us: int) -> void:
	if kind == 0:
		_diag_proc_end_us = ts_us
	else:
		if _diag_phys_cur_start_us > 0 and ts_us >= _diag_phys_cur_start_us:
			_diag_phys_sum_us += (ts_us - _diag_phys_cur_start_us)
			_diag_phys_ticks += 1
		_diag_phys_cur_start_us = 0


func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = float(sm.get_shader_parameter("s2b_optics_weight")) if sm != null else -1.0
	m["waveWeight"] = float(sm.get_shader_parameter("s2b_fft_weight")) if sm != null else -1.0
	m["oaWeight"] = float(sm.get_shader_parameter("oa01_optics_weight")) if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["energyOptEnabled"] = app.worlds.energy_opt_enabled
	m["sdfgiEnabled"] = app.lighting.env_res.sdfgi_enabled
	m["sdfgiCascades"] = app.lighting.env_res.sdfgi_cascades
	m["sdfgiUseOcclusion"] = app.lighting.env_res.sdfgi_use_occlusion
	m["useOcclusionCulling"] = root.use_occlusion_culling
	m["ssaoEnabled"] = app.lighting.env_res.ssao_enabled
	m["ssilEnabled"] = app.lighting.env_res.ssil_enabled
	m["sunShadowMode"] = app.lighting.sun_light.directional_shadow_mode if app.lighting.sun_light != null else -1
	m["sunShadowMaxDist"] = float(app.lighting.sun_light.directional_shadow_max_distance) if app.lighting.sun_light != null else -1.0
	m["diagPhase"] = "TE_PERF_RENDER_02_DIAGNOSTIC_D1"
	m["pid"] = OS.get_process_id()
	m["removedRollbackCandidateSymbolsAbsent"] = {
		"worldsPerfVisPropAbsent": app.worlds.get("perf_render_01_vis_enabled") == null,
		"worldsPerfGiPropAbsent": app.worlds.get("perf_render_01_gi_enabled") == null,
		"worldsOffshoreCullPropAbsent": app.worlds.get("_perf_offshore_town_cull") == null,
		"libraryDemotedArrayAbsent": app.library.get("_perf_gi_demoted_meshes") == null,
	}
	if m["removedRollbackCandidateSymbolsAbsent"].values().has(false):
		errors.append("DIAG_RESIDUAL_CANDIDATE_SYMBOLS")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("DIAG_RUNTIME_MISMATCH")
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader":
		errors.append("DIAG_SHADER_MISMATCH")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.waveWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - 1.0) > 0.001:
		errors.append("DIAG_OCEAN_WEIGHT_MISMATCH")
	if not bool(m.sdfgiEnabled) or not bool(m.sdfgiUseOcclusion):
		errors.append("DIAG_SDFGI_MISMATCH")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("DIAG_DISPLAY_MISMATCH")
	return errors


func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _diag_last_thermal + 1000:
		_diag_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if not h.is_empty():
			if str(h.get("thermalState", "")) != "nominal":
				_stop = "DIAG_NON_NOMINAL_THERMAL"
			elif h.get("pmsetThermWarn") != false:
				_stop = "DIAG_PMSET_THERMAL_WARN"
			elif h.get("externalConnected") != true:
				_stop = "DIAG_AC_POWER_LOST"
	super._check_abort()


func _on_tile_mounted_diag(id: Vector2i, _node: Node) -> void:
	if not _diag_recording:
		return
	var now_us := Time.get_ticks_usec()
	_diag_chunk_events.append({
		"type": "mount",
		"windowMs": snappedf(float(now_us - _diag_t0_us) * 0.001, 0.001),
		"frameIdx": _diag_frames.size(),
		"tile": [id.x, id.y],
		"genUs": stream.last_generate_us,
		"commitUs": stream.last_commit_us,
		"active": stream.active.size(),
	})


func _on_tile_removing_diag(id: Vector2i) -> void:
	if not _diag_recording:
		return
	var now_us := Time.get_ticks_usec()
	_diag_chunk_events.append({
		"type": "remove",
		"windowMs": snappedf(float(now_us - _diag_t0_us) * 0.001, 0.001),
		"frameIdx": _diag_frames.size(),
		"tile": [id.x, id.y],
		"active": stream.active.size(),
	})


func _fire_sample_trigger(now_us: int, leg_idx: int, yaw_deg: float) -> void:
	_diag_sample_trigger_sent = true
	var unix_sec := Time.get_unix_time_from_system()
	var payload := {
		"pid": OS.get_process_id(),
		"frameIdx": _diag_frames.size(),
		"godotTicksUsec": now_us,
		"godotWindowMs": snappedf(float(now_us - _diag_t0_us) * 0.001, 0.001),
		"godotUnixSec": unix_sec,
		"leg": leg_idx,
		"yaw": snappedf(yaw_deg, 0.01),
		"feet": [
			snappedf(pilot.global_position.x, 0.001),
			snappedf(pilot.global_position.y, 0.001),
			snappedf(pilot.global_position.z, 0.001),
		],
	}
	var tmp_path := _diag_sample_trigger_path + ".tmp"
	var fa := FileAccess.open(tmp_path, FileAccess.WRITE)
	var write_ok := false
	if fa != null:
		fa.store_string(JSON.stringify(payload))
		fa.close()
		var rerr := DirAccess.rename_absolute(tmp_path, _diag_sample_trigger_path)
		write_ok = (rerr == OK)
	var write_us := Time.get_ticks_usec() - now_us
	payload["writeOk"] = write_ok
	payload["writeDurationUs"] = write_us
	_diag_sample_trigger_info = payload
	_diag_clock_bridge.append({
		"label": "sample_trigger",
		"godotTicksUsec": now_us,
		"godotUnixSec": unix_sec,
		"godotWindowMs": payload["godotWindowMs"],
	})


func _on_diag_frame() -> void:
	if not _diag_recording:
		return
	var now_us := Time.get_ticks_usec()
	var wall_ms := float(now_us - _diag_prev_pf_us) * 0.001 if _diag_prev_pf_us > 0 else 0.0
	var inter_to_proc_ms := float(_diag_proc_start_us - _diag_prev_pf_us) * 0.001 if (_diag_prev_pf_us > 0 and _diag_proc_start_us >= _diag_prev_pf_us) else -1.0
	var scene_proc_ms := float(_diag_proc_end_us - _diag_proc_start_us) * 0.001 if (_diag_proc_start_us > 0 and _diag_proc_end_us >= _diag_proc_start_us) else -1.0
	var proc_to_pf_ms := float(now_us - _diag_proc_end_us) * 0.001 if (_diag_proc_end_us > 0 and now_us >= _diag_proc_end_us) else -1.0
	var phys_sum_ms := float(_diag_phys_sum_us) * 0.001
	var phys_ticks := _diag_phys_ticks
	var draw_sync_residual_ms := maxf(0.0, inter_to_proc_ms - phys_sum_ms) if inter_to_proc_ms >= 0.0 else -1.0

	_diag_prev_pf_us = now_us
	_diag_phys_sum_us = 0
	_diag_phys_ticks = 0

	if wall_ms <= 0.0:
		return

	var vp_rid := root.get_viewport_rid()
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var pitch_deg := rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
	var dyaw := 0.0
	if _diag_has_prev_yaw:
		dyaw = wrapf(yaw_deg - _diag_prev_yaw, -180.0, 180.0)
	_diag_prev_yaw = yaw_deg
	_diag_has_prev_yaw = true

	var leg_idx := _oa01_turns.size()
	var twn = app.worlds.town
	var s2b = app.worlds.ocean_s2b
	var fft_d := int(s2b.wave_generator.dispatch_count) if (s2b != null and is_instance_valid(s2b) and s2b.wave_generator != null) else -1

	var triggered_this_frame := false
	if not _diag_sample_trigger_sent and not _diag_sample_trigger_path.is_empty():
		if (leg_idx == SAMPLE_TRIGGER_LEG and pilot.global_position.x <= SAMPLE_TRIGGER_MAX_X) or leg_idx > SAMPLE_TRIGGER_LEG:
			_fire_sample_trigger(now_us, leg_idx, yaw_deg)
			triggered_this_frame = true

	var turn_phase := "turn_step" if absf(dyaw) > 0.5 else "straight"
	_diag_frames.append({
		"frameIdx": _diag_frames.size(),
		"ticksUsec": now_us,
		"windowMs": snappedf(float(now_us - _diag_t0_us) * 0.001, 0.001),
		"leg": leg_idx,
		"turnPhase": turn_phase,
		"wallMs": snappedf(wall_ms, 0.001),
		"interToProcStartMs": snappedf(inter_to_proc_ms, 0.001),
		"sceneProcSpanMs": snappedf(scene_proc_ms, 0.001),
		"procEndToPfMs": snappedf(proc_to_pf_ms, 0.001),
		"physTicks": phys_ticks,
		"physSpanSumMs": snappedf(phys_sum_ms, 0.001),
		"drawSyncOtherResidualMs": snappedf(draw_sync_residual_ms, 0.001),
		"perfTimeProcessMs": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.001),
		"perfTimePhysicsMs": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.001),
		"renderCpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), 0.001),
		"renderGpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid), 0.001),
		"dc": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"vramMiB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"pitch": snappedf(pitch_deg, 0.01),
		"feet": [
			snappedf(pilot.global_position.x, 0.001),
			snappedf(pilot.global_position.y, 0.001),
			snappedf(pilot.global_position.z, 0.001),
		],
		"eye": [
			snappedf(cam.global_position.x, 0.001),
			snappedf(cam.global_position.y, 0.001),
			snappedf(cam.global_position.z, 0.001),
		],
		"inputW": Input.is_key_pressed(KEY_W),
		"focused": root.has_focus(),
		"menu": app.life_ui.any_panel_open(),
		"waterMode": int(pilot.water_mode),
		"aboveFar": bool(stream._above_water_far),
		"outcropShadows": bool(stream._daylight_outcrop_shadows),
		"farTownCull": bool(app.worlds._energy_far_town_cull),
		"act": stream.active.size(),
		"vis": stream.visible_tiles_count,
		"loads": stream.loads,
		"rels": stream.releases,
		"pend": stream.pending.size(),
		"commitUs": stream.last_commit_us,
		"genUs": stream.last_generate_us,
		"iMnt": int(twn.interior_mounts) if twn != null else 0,
		"iRel": int(twn.interior_releases) if twn != null else 0,
		"fft": fft_d,
		"sampleTriggerFrame": triggered_this_frame,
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


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_diag_sample_trigger_path = OS.get_environment("DIAG_SAMPLE_TRIGGER_PATH")
	_data["fixtures"] = travel_fixtures
	_data["diagnosticContract"] = {
		"windowLimitSecs": 20.0,
		"plannedWindowSecs": DIAG_WINDOW_SECS,
		"sampleTriggerLeg": SAMPLE_TRIGGER_LEG,
		"sampleTriggerMaxX": SAMPLE_TRIGGER_MAX_X,
		"timingFieldDefinitions": {
			"wallMs": "ms between consecutive SceneTree.process_frame callbacks (ticksUsec[i] - ticksUsec[i-1]) / 1000.0",
			"interToProcStartMs": "ms from process_frame[i-1] to DiagSpanStart._process[i] (priority -100000); contains call_deferred[i-1] + RenderingServer::draw[i-1] + VSync/OS/present wait + physics_process steps[i]",
			"sceneProcSpanMs": "ms from DiagSpanStart._process[i] (-100000) to DiagSpanEnd._process[i] (+100000); covers all production Node._process(delta) callbacks",
			"procEndToPfMs": "ms from DiagSpanEnd._process[i] to SceneTree.process_frame[i]",
			"physSpanSumMs": "sum of (DiagSpanEnd._physics_process - DiagSpanStart._physics_process) in ms across physTicks since process_frame[i-1]",
			"drawSyncOtherResidualMs": "max(0, interToProcStartMs - physSpanSumMs); wall-clock residual OUTSIDE Node._process and Node._physics_process — NOT GPU-exclusive time",
			"perfTimeProcessMs": "Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0 (Godot ~1 Hz monitor)",
			"perfTimePhysicsMs": "Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 (Godot ~1 Hz monitor)",
			"renderCpuMs": "RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid) in ms",
			"renderGpuMs": "RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid) in ms (0.0 on Metal Forward+ -> UNKNOWN)",
		},
	}

	# Attach lightweight process/physics bracket probes strictly for this diagnostic run
	_probe_start = _DiagSpanProbe.new(-100000, -100000, Callable(self, "_on_probe_start"))
	_probe_start.name = "DiagSpanStart"
	_probe_end = _DiagSpanProbe.new(100000, 100000, Callable(self, "_on_probe_end"))
	_probe_end.name = "DiagSpanEnd"
	root.add_child(_probe_start)
	root.add_child(_probe_end)

	# Exact original surface route entry & initial state (verbatim from p0_diag.gd / ocean_art_01/native.gd)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(19.5, 6.2)
	await _aim(Vector3(36.0, 0.2, 1.5))
	await _pause(3.0)

	var h0: Dictionary = _host_now()
	var age0: float = Time.get_unix_time_from_system() - float(h0.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and str(h0.get("thermalState", "")) == "nominal" \
		and age0 >= 0.0 and age0 < 6.0 and h0.get("pmsetThermWarn") == false \
		and str(h0.get("powerMode", "")) == "AC_FULL"
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	checks.entryWaterMode = (pilot.water_mode == pilot.WaterMode.SURFACE_SWIM)
	_data["entryHost"] = h0
	_data["entryHostAgeSec"] = snappedf(age0, 0.001)
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		_cleanup_probes()
		await _align_clean_logger_exit()
		return

	# Snapshot SpaceBudget static config once BEFORE window (read-only, outside timing)
	var sb_summary := {}
	if app.worlds.space_budget != null and is_instance_valid(app.worlds.space_budget):
		var sb = app.worlds.space_budget
		var areas_meta := {}
		for aid in sb.areas.keys():
			var a: Dictionary = sb.areas[aid]
			var fr = a.get("frame")
			areas_meta[str(aid)] = {
				"visible": bool(fr.visible) if (fr != null and is_instance_valid(fr)) else false,
				"sourceSurfaces": int(a.get("source_surfaces", 0)),
				"shadowTriangles": int(a.get("shadow_triangles", 0)),
				"occluderTriangles": int(a.get("occluder_triangles", 0)),
			}
		sb_summary = {"active": bool(sb.active), "areaCount": sb.areas.size(), "areas": areas_meta}
	_data["spaceBudgetSummary"] = sb_summary

	# Run single bounded 16.5 s diagnostic window on the exact original 4-waypoint surface route
	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_diag_frames.clear()
	_diag_chunk_events.clear()
	_diag_clock_bridge.clear()
	_oa01_surface_moving = false
	_oa01_surface_timing = true
	_diag_t0_us = Time.get_ticks_usec()
	_diag_prev_pf_us = _diag_t0_us
	_diag_phys_sum_us = 0
	_diag_phys_ticks = 0
	_diag_has_prev_yaw = false
	_diag_sample_trigger_sent = false
	_diag_clock_bridge.append({
		"label": "window_start",
		"godotTicksUsec": _diag_t0_us,
		"godotUnixSec": Time.get_unix_time_from_system(),
		"godotWindowMs": 0.0,
	})
	_diag_recording = true

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	stream.tile_mounted.connect(_on_tile_mounted_diag)
	stream.tile_removing.connect(_on_tile_removing_diag)
	process_frame.connect(_on_sample_frame_s2a)
	process_frame.connect(_on_diag_frame)
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred([
		Vector2(27.5, 3.8),
		Vector2(34.0, -2.2),
		Vector2(27.5, 9.6),
		Vector2(18.5, 7.2),
	])
	await _window("perf_render_02_diag_16p5s", DIAG_WINDOW_SECS)

	_diag_recording = false
	_oa01_surface_timing = false
	var end_us := Time.get_ticks_usec()
	_diag_clock_bridge.append({
		"label": "window_end",
		"godotTicksUsec": end_us,
		"godotUnixSec": Time.get_unix_time_from_system(),
		"godotWindowMs": snappedf(float(end_us - _diag_t0_us) * 0.001, 0.001),
	})
	process_frame.disconnect(_on_diag_frame)
	process_frame.disconnect(_on_sample_frame_s2a)
	stream.tile_mounted.disconnect(_on_tile_mounted_diag)
	stream.tile_removing.disconnect(_on_tile_removing_diag)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame
	_cleanup_probes()

	_data["diagFrames"] = _diag_frames
	_data["diagChunkEvents"] = _diag_chunk_events
	_data["clockBridge"] = _diag_clock_bridge
	_data["sampleTrigger"] = _diag_sample_trigger_info
	_data["turns"] = _oa01_turns
	_data["legs"] = _oa01_surface_legs
	_data["windowT0Usec"] = _diag_t0_us
	_data["surfaceSamples"] = _oa01_surface_samples

	var focus_ok: bool = (not _diag_frames.is_empty()) and _diag_frames.all(func(r): return bool(r.focused) and not bool(r.menu))
	var swim_ok: bool = (not _diag_frames.is_empty()) and _diag_frames.all(func(r): return int(r.waterMode) == pilot.WaterMode.SURFACE_SWIM)
	checks.diagRecorded = _diag_frames.size() >= 300 and _oa01_turns.size() >= 5
	checks.diagFocusAndNoMenu = focus_ok
	checks.diagSurfaceSwim = swim_ok
	checks.sampleTriggerSent = _diag_sample_trigger_sent and bool(_diag_sample_trigger_info.get("writeOk", false))
	_write_report()

	# Keep process alive briefly after window so /usr/bin/sample finishes symbolization cleanly
	# and host_telemetry records final clean nominal sample before exit.
	await _pause(5.2)
	await _align_clean_logger_exit()


func _cleanup_probes() -> void:
	if _probe_start != null and is_instance_valid(_probe_start):
		_probe_start.queue_free()
	if _probe_end != null and is_instance_valid(_probe_end):
		_probe_end.queue_free()
	_probe_start = null
	_probe_end = null
