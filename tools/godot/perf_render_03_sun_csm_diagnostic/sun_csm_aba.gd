extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-03-SUN-CSM-DIAGNOSTIC | Single-Variable WorldSun.shadow_enabled A/B/A Runner (E1)
## - Locked production source b58ff448 (R02 equivalent, ZERO production edits)
## - Single supervised process running C1 (ON) -> T (OFF) -> C2 (ON), each 16.5 s on exact original route
## - ZERO profiler / sample / xctrace / GPU readback / per-frame I/O / screenshots during timed windows
## - Shared pre-C1 streaming/cache warmup lap (untimed, native default ON), followed by identical
##   per-segment preparation (reset fixture -> aim -> fixed 5.0 s settle with transition frames logged
##   separately and excluded from timed windows).
## - Records WorldSun.shadow_enabled on EVERY frame without re-writing; prevents set_weather() during T;
##   always releases inputs and restores original WorldSun.shadow_enabled before exit.

const SEG_WINDOW_SECS := 16.50
const SEG_SETTLE_SECS := 5.00
const PRE_WARMUP_LAP_MAX_SECS := 16.00
const ROUTE_WAYPOINTS: Array = [
	Vector2(27.5, 3.8),
	Vector2(34.0, -2.2),
	Vector2(27.5, 9.6),
	Vector2(18.5, 7.2),
]

var _sun_orig: Dictionary = {}
var _sun_restored_checked := false
var _e1_last_thermal := 0

# Active recording state (used for both transition logging and timed window logging)
var _rec_mode := "" # "" | "transition" | "timed"
var _rec_seg := ""
var _rec_t0_us := 0
var _rec_t0_ms := 0
var _rec_prev_pf_us := 0
var _rec_first_incomplete: Dictionary = {}
var _rec_has_first := false
var _rec_frames: Array = []
var _rec_chunk_events: Array = []
var _rec_prev_yaw := 0.0
var _rec_has_prev_yaw := false
var _trans_frames: Array = []
var _trans_prev_pf_us := 0
var _trans_t0_us := 0
var _pre_warmup_running := false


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
	m["sunNodePresent"] = (app.lighting.sun_light != null and is_instance_valid(app.lighting.sun_light))
	m["sunShadowEnabledAtEntry"] = bool(app.lighting.sun_light.shadow_enabled) if m["sunNodePresent"] else false
	m["sunShadowMode"] = int(app.lighting.sun_light.directional_shadow_mode) if m["sunNodePresent"] else -1
	m["sunShadowMaxDist"] = float(app.lighting.sun_light.directional_shadow_max_distance) if m["sunNodePresent"] else -1.0
	m["diagPhase"] = "TE_PERF_RENDER_03_SUN_CSM_DIAGNOSTIC_E1"
	m["pid"] = OS.get_process_id()
	m["removedRollbackCandidateSymbolsAbsent"] = {
		"worldsPerfVisPropAbsent": app.worlds.get("perf_render_01_vis_enabled") == null,
		"worldsPerfGiPropAbsent": app.worlds.get("perf_render_01_gi_enabled") == null,
		"worldsOffshoreCullPropAbsent": app.worlds.get("_perf_offshore_town_cull") == null,
		"libraryDemotedArrayAbsent": app.library.get("_perf_gi_demoted_meshes") == null,
	}
	if m["removedRollbackCandidateSymbolsAbsent"].values().has(false):
		errors.append("E1_RESIDUAL_CANDIDATE_SYMBOLS")
	if not bool(m["sunNodePresent"]) or not bool(m["sunShadowEnabledAtEntry"]):
		errors.append("E1_WORLDSUN_DEFAULT_INVALID")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("E1_RUNTIME_MISMATCH")
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader":
		errors.append("E1_SHADER_MISMATCH")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.waveWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - 1.0) > 0.001:
		errors.append("E1_OCEAN_WEIGHT_MISMATCH")
	if not bool(m.sdfgiEnabled) or not bool(m.sdfgiUseOcclusion):
		errors.append("E1_SDFGI_MISMATCH")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("E1_DISPLAY_MISMATCH")
	return errors


func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _e1_last_thermal + 1000:
		_e1_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if not h.is_empty():
			if str(h.get("thermalState", "")) != "nominal":
				_stop = "E1_NON_NOMINAL_THERMAL"
			elif h.get("pmsetThermWarn") != false:
				_stop = "E1_PMSET_THERMAL_WARN"
			elif h.get("externalConnected") != true:
				_stop = "E1_AC_POWER_LOST"
			elif str(h.get("powerMode", "")) != "AC_FULL":
				_stop = "E1_POWER_NOT_AC_FULL"
	super._check_abort()


func _snapshot_sun_props() -> Dictionary:
	var sl: DirectionalLight3D = app.lighting.sun_light
	if sl == null or not is_instance_valid(sl):
		return {"present": false}
	var c: Color = sl.light_color
	var fdir: Vector3 = -sl.global_basis.z
	return {
		"present": true,
		"path": str(sl.get_path()),
		"name": str(sl.name),
		"instanceId": sl.get_instance_id(),
		"shadowEnabled": bool(sl.shadow_enabled),
		"directionalShadowMode": int(sl.directional_shadow_mode),
		"directionalShadowMaxDistance": snappedf(float(sl.directional_shadow_max_distance), 0.001),
		"lightEnergy": snappedf(float(sl.light_energy), 0.0001),
		"lightColor": [snappedf(c.r, 0.0001), snappedf(c.g, 0.0001), snappedf(c.b, 0.0001)],
		"lightAngularDistance": snappedf(float(sl.light_angular_distance), 0.001),
		"forwardDir": [snappedf(fdir.x, 0.0001), snappedf(fdir.y, 0.0001), snappedf(fdir.z, 0.0001)],
	}


func _snapshot_stream_state() -> Dictionary:
	var tile_keys: Array[String] = []
	for k in stream.active.keys():
		var v: Vector2i = k
		tile_keys.append("%d,%d" % [v.x, v.y])
	tile_keys.sort()
	var key_str := ";".join(PackedStringArray(tile_keys))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(key_str.to_utf8_buffer())
	var digest := ctx.finish().hex_encode()
	var twn = app.worlds.town
	return {
		"activeCount": stream.active.size(),
		"visibleCount": stream.visible_tiles_count,
		"pendingCount": stream.pending.size(),
		"loadsTotal": stream.loads,
		"releasesTotal": stream.releases,
		"activeTilesSha256": digest,
		"aboveWaterFar": bool(stream._above_water_far),
		"outcropShadows": bool(stream._daylight_outcrop_shadows),
		"farTownCull": bool(app.worlds._energy_far_town_cull),
		"interiorMountsTotal": int(twn.interior_mounts) if twn != null else 0,
		"interiorReleasesTotal": int(twn.interior_releases) if twn != null else 0,
		"waterlineY": snappedf(float(reef.waterline()), 0.0001),
		"oceanDiag": app.worlds.ocean_s2b.get_diagnostics() if app.worlds.ocean_s2b != null else {},
	}


func _on_tile_mounted_e1(id: Vector2i, _node: Node) -> void:
	if _rec_mode != "timed":
		return
	var now_us := Time.get_ticks_usec()
	_rec_chunk_events.append({
		"type": "mount",
		"windowMs": snappedf(float(now_us - _rec_t0_us) * 0.001, 0.001),
		"intervalIdx": _rec_frames.size(),
		"tile": [id.x, id.y],
		"genUs": stream.last_generate_us,
		"commitUs": stream.last_commit_us,
		"active": stream.active.size(),
	})


func _on_tile_removing_e1(id: Vector2i) -> void:
	if _rec_mode != "timed":
		return
	var now_us := Time.get_ticks_usec()
	_rec_chunk_events.append({
		"type": "remove",
		"windowMs": snappedf(float(now_us - _rec_t0_us) * 0.001, 0.001),
		"intervalIdx": _rec_frames.size(),
		"tile": [id.x, id.y],
		"active": stream.active.size(),
	})


func _on_e1_frame() -> void:
	if _rec_mode.is_empty():
		return
	var now_us := Time.get_ticks_usec()
	if _rec_mode == "transition":
		if _trans_prev_pf_us > 0:
			var dt_ms := float(now_us - _trans_prev_pf_us) * 0.001
			_trans_frames.append({
				"ms": snappedf(float(now_us - _trans_t0_us) * 0.001, 0.001),
				"wallMs": snappedf(dt_ms, 0.001),
				"sunShadowEnabled": bool(app.lighting.sun_light.shadow_enabled),
				"pending": stream.pending.size(),
				"active": stream.active.size(),
			})
		_trans_prev_pf_us = now_us
		return

	# Timed window mode: strictly exclude first partial frame interval from complete stats
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var pitch_deg := rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
	if not _rec_has_first:
		_rec_has_first = true
		_rec_prev_pf_us = now_us
		_rec_prev_yaw = yaw_deg
		_rec_has_prev_yaw = true
		_rec_first_incomplete = {
			"ticksUsec": now_us,
			"windowMsSinceT0": snappedf(float(now_us - _rec_t0_us) * 0.001, 0.001),
			"yaw": snappedf(yaw_deg, 0.01),
			"feet": [
				snappedf(pilot.global_position.x, 0.001),
				snappedf(pilot.global_position.y, 0.001),
				snappedf(pilot.global_position.z, 0.001),
			],
			"sunShadowEnabled": bool(app.lighting.sun_light.shadow_enabled),
			"excludedFromCompleteIntervals": true,
		}
		return

	var start_us := _rec_prev_pf_us
	var wall_ms := float(now_us - start_us) * 0.001
	_rec_prev_pf_us = now_us
	if wall_ms <= 0.0:
		return

	var dyaw := wrapf(yaw_deg - _rec_prev_yaw, -180.0, 180.0) if _rec_has_prev_yaw else 0.0
	_rec_prev_yaw = yaw_deg
	_rec_has_prev_yaw = true

	var vp_rid := root.get_viewport_rid()
	var twn = app.worlds.town
	var s2b = app.worlds.ocean_s2b
	var fft_d := int(s2b.wave_generator.dispatch_count) if (s2b != null and is_instance_valid(s2b) and s2b.wave_generator != null) else -1
	_rec_frames.append({
		"intervalIdx": _rec_frames.size(),
		"startTicksUsec": start_us,
		"endTicksUsec": now_us,
		"startWindowMs": snappedf(float(start_us - _rec_t0_us) * 0.001, 0.001),
		"endWindowMs": snappedf(float(now_us - _rec_t0_us) * 0.001, 0.001),
		"wallMs": snappedf(wall_ms, 0.001),
		"segment": _rec_seg,
		"leg": _oa01_turns.size(),
		"sunShadowEnabled": bool(app.lighting.sun_light.shadow_enabled),
		"renderCpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), 0.001),
		"renderGpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid), 0.001),
		"dc": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"pitch": snappedf(pitch_deg, 0.01),
		"feet": [
			snappedf(pilot.global_position.x, 0.001),
			snappedf(pilot.global_position.y, 0.001),
			snappedf(pilot.global_position.z, 0.001),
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
		"iMnt": int(twn.interior_mounts) if twn != null else 0,
		"iRel": int(twn.interior_releases) if twn != null else 0,
		"fft": fft_d,
	})


func _run_shared_pre_warmup_lap() -> Dictionary:
	_set_marker("e1_shared_pre_warmup_lap")
	var t0_ms := Time.get_ticks_msec()
	var before_stream := _snapshot_stream_state()
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(19.5, 6.2)
	await _aim(Vector3(36.0, 0.2, 1.5))
	await _pause(2.0)

	# Swim ONE untimed native lap across the 4 waypoints so all tiles & caches along the loop are warm before C1
	_oa01_surface_timing = true
	var legs_done := 0
	var deadline := Time.get_ticks_msec() + int(PRE_WARMUP_LAP_MAX_SECS * 1000.0)
	for item in ROUTE_WAYPOINTS:
		var g: Vector2 = item
		if not _stop.is_empty() or Time.get_ticks_msec() >= deadline:
			break
		var rem_sec := maxf(1.5, float(deadline - Time.get_ticks_msec()) * 0.001)
		var ok := await _oa01_swim_surface_to(g.x, g.y, 1.35, minf(6.0, rem_sec))
		if ok:
			legs_done += 1
	_oa01_surface_timing = false
	_key(KEY_W, false)
	await _pause(0.5)
	var after_stream := _snapshot_stream_state()
	return {
		"durationSec": snappedf(float(Time.get_ticks_msec() - t0_ms) * 0.001, 0.01),
		"waypointsArrived": legs_done,
		"shadowEnabledDuringWarmup": bool(app.lighting.sun_light.shadow_enabled),
		"streamBefore": before_stream,
		"streamAfter": after_stream,
		"stop": _stop,
	}


func _run_aba_segment(seg_label: String, target_shadow: bool, apply_write: bool) -> Dictionary:
	_set_marker("e1_prep_" + seg_label)
	_key(KEY_W, false)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame

	# Ensure weather is day & hearth OFF strictly BEFORE any shadow toggle (never call set_weather during T!)
	if app.lighting.current_weather != "day":
		app.lighting.set_weather("day")
	if app.worlds.hearth_enabled:
		app.worlds.set_hearth_enabled(false)

	var sun_before_toggle := _snapshot_sun_props()
	var toggle_us := Time.get_ticks_usec()
	if apply_write:
		app.lighting.sun_light.shadow_enabled = target_shadow
	var sun_after_toggle := _snapshot_sun_props()

	# Reset to exact original surface entry fixture & aim
	await _surface_fixture(19.5, 6.2)
	await _aim(Vector3(36.0, 0.2, 1.5))

	# Fixed identical 5.0 s settle (3.0 s baseline + 2.0 s post-toggle transition exclusion)
	_trans_frames.clear()
	_trans_t0_us = Time.get_ticks_usec()
	_trans_prev_pf_us = 0
	_rec_seg = seg_label
	_rec_mode = "transition"
	await _pause(SEG_SETTLE_SECS)
	_rec_mode = ""

	var trans_max := 0.0
	var trans_gt50 := 0
	var trans_shadow_ok := true
	for tf in _trans_frames:
		var w: float = float(tf["wallMs"])
		if w > trans_max:
			trans_max = w
		if w > 50.0:
			trans_gt50 += 1
		if bool(tf["sunShadowEnabled"]) != target_shadow:
			trans_shadow_ok = false

	var pre_host: Dictionary = _host_now()
	var pre_host_age := Time.get_unix_time_from_system() - float(pre_host.get("unixSec", 0.0))
	var pre_stream := _snapshot_stream_state()
	var pre_sun := _snapshot_sun_props()
	var pre_ready := {
		"streamPendingZero": int(pre_stream["pendingCount"]) == 0,
		"streamActiveEqualsVisible": int(pre_stream["activeCount"]) == int(pre_stream["visibleCount"]),
		"waterModeSurfaceSwim": pilot.water_mode == pilot.WaterMode.SURFACE_SWIM,
		"focused": root.has_focus(),
		"noMenu": not app.life_ui.any_panel_open(),
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"sunShadowMatchesTarget": bool(pre_sun.get("shadowEnabled", false)) == target_shadow,
		"aboveWaterFarFalse": not bool(pre_stream["aboveWaterFar"]),
		"outcropShadowsTrue": bool(pre_stream["outcropShadows"]),
		"farTownCullFalse": not bool(pre_stream["farTownCull"]),
		"hostNominal": str(pre_host.get("thermalState", "")) == "nominal",
		"hostAcFull": str(pre_host.get("powerMode", "")) == "AC_FULL",
		"hostPmsetClean": pre_host.get("pmsetThermWarn") == false,
		"hostFresh": pre_host_age >= 0.0 and pre_host_age < 7.0,
	}

	# Timed 16.5 s exact original 4-waypoint route window (ZERO profiler / I/O / screenshots)
	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_rec_frames.clear()
	_rec_chunk_events.clear()
	_rec_first_incomplete = {}
	_rec_has_first = false
	_rec_has_prev_yaw = false
	_oa01_surface_moving = false
	_oa01_surface_timing = true
	_rec_t0_us = Time.get_ticks_usec()
	_rec_t0_ms = Time.get_ticks_msec()
	var start_unix := Time.get_unix_time_from_system()
	_rec_mode = "timed"

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred(ROUTE_WAYPOINTS.duplicate())
	await _window("e1_sun_csm_" + seg_label, SEG_WINDOW_SECS)

	_rec_mode = ""
	_oa01_surface_timing = false
	var end_us := Time.get_ticks_usec()
	var end_unix := Time.get_unix_time_from_system()
	process_frame.disconnect(_on_sample_frame_s2a)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame
	_key(KEY_W, false)

	var post_stream := _snapshot_stream_state()
	var post_sun := _snapshot_sun_props()
	var post_host: Dictionary = _host_now()

	return {
		"segment": seg_label,
		"targetShadowEnabled": target_shadow,
		"writePerformed": apply_write,
		"toggleTicksUsec": toggle_us,
		"sunBeforeToggle": sun_before_toggle,
		"sunAfterToggle": sun_after_toggle,
		"transitionPeriodExcluded": {
			"plannedSettleSec": SEG_SETTLE_SECS,
			"frameCount": _trans_frames.size(),
			"maxWallMs": snappedf(trans_max, 0.001),
			"gt50MsCount": trans_gt50,
			"allShadowMatchedTarget": trans_shadow_ok,
			"frames": _trans_frames.duplicate(true),
		},
		"preWindowReadiness": pre_ready,
		"preWindowStream": pre_stream,
		"preWindowSun": pre_sun,
		"preWindowHost": pre_host,
		"windowStartTicksUsec": _rec_t0_us,
		"windowStartTicksMsec": _rec_t0_ms,
		"windowEndTicksUsec": end_us,
		"windowStartUnixSec": start_unix,
		"windowEndUnixSec": end_unix,
		"firstIncompleteFrameExcluded": _rec_first_incomplete.duplicate(true),
		"frames": _rec_frames.duplicate(true),
		"turns": _oa01_turns.duplicate(true),
		"legs": _oa01_surface_legs.duplicate(true),
		"chunkEvents": _rec_chunk_events.duplicate(true),
		"postWindowStream": post_stream,
		"postWindowSun": post_sun,
		"postWindowHost": post_host,
		"stop": _stop,
	}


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


func _restore_sun_safety() -> void:
	_key(KEY_W, false)
	if app != null and app.lighting != null and app.lighting.sun_light != null and is_instance_valid(app.lighting.sun_light):
		if _sun_orig.has("shadowEnabled"):
			app.lighting.sun_light.shadow_enabled = bool(_sun_orig["shadowEnabled"])
	var after := _snapshot_sun_props()
	_sun_restored_checked = bool(after.get("present", false)) and bool(after.get("shadowEnabled", false)) == bool(_sun_orig.get("shadowEnabled", true))
	_data["restorationAudit"] = {
		"originalWorldSun": _sun_orig,
		"finalWorldSun": after,
		"restoredExactly": _sun_restored_checked,
	}


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["preregisteredProtocolPath"] = "handoff/evidence/perf-render-03-sun-csm-diagnostic/preregistered-protocol.json"

	# Save original WorldSun properties before touching anything
	_sun_orig = _snapshot_sun_props()
	_data["originalWorldSun"] = _sun_orig

	var h0: Dictionary = _host_now()
	var age0: float = Time.get_unix_time_from_system() - float(h0.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and str(h0.get("thermalState", "")) == "nominal" \
		and age0 >= 0.0 and age0 < 6.0 and h0.get("pmsetThermWarn") == false \
		and str(h0.get("powerMode", "")) == "AC_FULL"
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	checks.originalSunShadowTrue = bool(_sun_orig.get("shadowEnabled", false))
	_data["entryHost"] = h0
	_data["entryHostAgeSec"] = snappedf(age0, 0.001)
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		_restore_sun_safety()
		_write_report()
		await _align_clean_logger_exit()
		return

	stream.tile_mounted.connect(_on_tile_mounted_e1)
	stream.tile_removing.connect(_on_tile_removing_e1)
	process_frame.connect(_on_e1_frame)

	# Step 1: One-time shared pre-C1 route streaming/cache warmup lap (native default ON)
	_data["sharedPreWarmupLap"] = await _run_shared_pre_warmup_lap()

	# Step 2: Three identical-preparation 16.5 s A/B/A segments: C1 (ON) -> T (OFF) -> C2 (ON)
	var segments: Array = []
	if _stop.is_empty():
		segments.append(await _run_aba_segment("C1", true, false))
	if _stop.is_empty():
		segments.append(await _run_aba_segment("T", false, true))
	if _stop.is_empty():
		segments.append(await _run_aba_segment("C2", true, true))
	_data["abaSegments"] = segments

	process_frame.disconnect(_on_e1_frame)
	stream.tile_mounted.disconnect(_on_tile_mounted_e1)
	stream.tile_removing.disconnect(_on_tile_removing_e1)

	# Always restore original WorldSun state and verify
	_restore_sun_safety()

	var all_three := segments.size() == 3
	var all_frames_ok := all_three
	var toggle_ok := all_three
	for seg_item in segments:
		var s: Dictionary = seg_item
		var s_frames: Array = s["frames"]
		if s_frames.size() < 300:
			all_frames_ok = false
		var target_val: bool = bool(s["targetShadowEnabled"])
		for fr_item in s_frames:
			var fr: Dictionary = fr_item
			if bool(fr["sunShadowEnabled"]) != target_val:
				toggle_ok = false
	checks.allThreeSegmentsRecorded = all_frames_ok
	checks.toggleIntegrityPerFrame = toggle_ok
	checks.worldSunRestored = _sun_restored_checked
	_write_report()

	await _pause(5.2)
	await _align_clean_logger_exit()
