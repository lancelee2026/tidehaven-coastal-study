extends "../life_art_03/native.gd"
## TE-OCEAN-ART-01 O2 formal 4-segment native performance (surface 45s ON/OFF + reef 30s ON/OFF),
## real-input V06 waterline crossings, V08 boat boarding/sailing/dismount/reboard, V09 rain-night
## protection, FFT indoor-pause/sea-resume lifecycle, native gameplay/controls, and isolated F5/F9.

const OA01_REEF_START := Vector3(39.2, -1.45, 9.2)
var _oa01_surface_timing := false
var _oa01_surface_moving := false
var _oa01_surface_samples: Array = []
var _oa01_surface_legs: Array = []
var _oa01_turns: Array = []


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["oceanArt01FlagOff"] = args.has("--no-ocean-art-01")
	manifest["oceanS2bEnabled"] = (app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b))
	manifest["oceanArt01Enabled"] = (app.get("ocean_art_01_enabled") == true)
	var expect_oa01: bool = bool(manifest.get("g34cEnabled", false)) and bool(manifest["oceanS2bEnabled"]) \
		and app.worlds.sea_art_a03_enabled and not args.has("--no-ocean-art-01")
	if bool(manifest["oceanArt01Enabled"]) != expect_oa01:
		errors.append("OCEAN_ART_01_FLAG_MISMATCH")
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var oa_w: float = float(sm.get_shader_parameter("oa01_optics_weight")) if sm != null else -1.0
	manifest["oa01OpticsWeight"] = snappedf(oa_w, 0.001)
	if absf(oa_w - (1.0 if expect_oa01 else 0.0)) > 0.001:
		errors.append("OCEAN_ART_01_UNIFORM_MISMATCH")
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	_mount_counts = marine.mounts.duplicate()
	_mount_prev = Time.get_ticks_usec()
	process_frame.connect(_observe_mount)
	var zone := _arg("--oa01-case", "surface")
	_data["oa01Case"] = zone
	match zone:
		"reef": await _oa01_reef_pass()
		_: await _oa01_surface_pass()
	_data["mountFrames"] = _mount_frames
	_data["nativeWaypoints"] = _route_trace
	_data["oa01TurnTrace"] = _oa01_turns
	process_frame.disconnect(_observe_mount)
	_write_report()


func _oa01_surface_pass() -> void:
	_set_marker("ocean_art_01_surface_entry")
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(19.5, 6.2)
	await _aim(Vector3(36.0, 0.2, 1.5))
	await _pause(0.6)
	var s2b_before: Dictionary = app.worlds.ocean_s2b.get_diagnostics() if app.worlds.ocean_s2b != null else {}
	var la03_before := _la03_counts_snapshot()

	# Formal >= 45 s real-input surface swim/cruise covering V01 open sea + V02 shallow oblique bay.
	# ZERO GPU probes / screenshots during the formal window!
	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_oa01_surface_moving = false
	_oa01_surface_timing = true
	var start_ms := Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred([
		Vector2(27.5, 3.8),
		Vector2(34.0, -2.2),
		Vector2(27.5, 9.6),
		Vector2(18.5, 7.2),
	])
	await _window("ocean_art_01_surface_45s", 45.60)
	_oa01_surface_timing = false
	process_frame.disconnect(_on_sample_frame_s2a)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame

	var total_dist := 0.0
	var valid_samples := true
	for i in range(_oa01_surface_samples.size()):
		var row: Dictionary = _oa01_surface_samples[i]
		valid_samples = valid_samples and row.focused and not row.menu
		if i > 0:
			total_dist += _point(row.feet).distance_to(_point(_oa01_surface_samples[i - 1].feet))
	var w: Dictionary = _data.windows.back()
	var s2b_after: Dictionary = app.worlds.ocean_s2b.get_diagnostics() if app.worlds.ocean_s2b != null else {}
	var la03_after := _la03_counts_snapshot()
	_data["surfaceMotion"] = {
		"zone": "surface",
		"distanceM": snappedf(total_dist, 0.01),
		"initialAtMs": start_ms,
		"sampleCount": _oa01_surface_samples.size(),
		"legs": _oa01_surface_legs,
		"allSamplesValid": valid_samples,
	}
	_data["s2bWindowCounters"] = {"before": s2b_before, "after": s2b_after}
	_data["la03WindowCounters"] = {
		"before": la03_before,
		"after": la03_after,
		"groundingQueryDeltaDuringWindow": int(la03_after.la03GroundingQueries) - int(la03_before.la03GroundingQueries),
	}
	checks.surfaceActiveRoute = valid_samples and float(w.secs) >= 45.0 and total_dist >= 25.0 and _oa01_surface_legs.size() >= 2
	checks.surfaceFrameBudget = checks.surfaceActiveRoute and float(w.fps) >= 45.0 and float(w.frameMs.p95) <= 27.5
	checks.zeroPerFrameFloraPhysics = (int(la03_after.la03GroundingQueries) - int(la03_before.la03GroundingQueries)) == 0

	# Extended real-input cross-system checks on OA01 ON run (after formal 45 s window!)
	if not OS.get_cmdline_user_args().has("--no-ocean-art-01"):
		await _oa01_v06_waterline_crossings()
		await _oa01_v08_boat_lifecycle()
		await _oa01_v09_night_protection()
		await _oa01_fft_pause_resume_lifecycle()
	_write_report()


func _oa01_follow_surface(goals: Array) -> void:
	_oa01_surface_moving = true
	var idx := 0
	while _oa01_surface_timing and _stop.is_empty():
		var g: Vector2 = goals[idx % goals.size()]
		idx += 1
		var t0 := Time.get_ticks_msec()
		_oa01_turns.append({"atMs": t0, "legIndex": idx, "target": [g.x, g.y], "from": _bare(pilot.global_position)})
		var ok := await _oa01_swim_surface_to(g.x, g.y, 1.35, 11.5)
		_oa01_surface_legs.append({
			"legIndex": idx,
			"target": [g.x, g.y],
			"arrived": ok,
			"secs": snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.01),
			"end": _bare(pilot.global_position),
		})
	_oa01_surface_moving = false


func _oa01_swim_surface_to(tx: float, tz: float, tol: float, max_secs: float) -> bool:
	await _capture_mouse()
	var deadline := Time.get_ticks_msec() + int(max_secs * 1000.0)
	_key(KEY_W, true)
	var arrived := false
	while _oa01_surface_timing and _stop.is_empty() and Time.get_ticks_msec() < deadline:
		var p: Vector3 = pilot.global_position
		var dx: float = tx - p.x
		var dz: float = tz - p.z
		if Vector2(dx, dz).length() <= tol:
			arrived = true
			break
		# Gently vary pitch slightly between shallow top-down (-0.25) and horizon (0.02)
		var look_y: float = float(cam.global_position.y) - (0.35 if tx < 23.0 else 0.06)
		await _aim_player_toward(pilot, cam, Vector3(tx, look_y, tz), 1)
		await physics_frame
	_key(KEY_W, false)
	return arrived


func _oa01_surface_sampler() -> void:
	while _oa01_surface_timing and _stop.is_empty():
		_oa01_surface_samples.append({
			"atMs": Time.get_ticks_msec(),
			"feet": _bare(pilot.global_position),
			"eyeY": snappedf(cam.global_position.y, 0.003),
			"look": _bare(-cam.global_basis.z),
			"waterMode": int(pilot.water_mode),
			"focused": root.has_focus(),
			"menu": app.life_ui.any_panel_open(),
		})
		await _pause(0.25)


func _oa01_v06_waterline_crossings() -> void:
	_set_marker("ocean_art_01_v06_crossings")
	await _surface_fixture(25.0, 5.0)
	await _pause(0.45)
	var cycles: Array = []
	var all_ok := true
	for ci in range(3):
		var dived: bool = await _descend(-1.35)
		await _pause(0.35)
		var sub_blend: float = snappedf(float(reef.water_blend), 0.001)
		var sub_env: bool = (cam.environment == reef.underwater_env)
		var sub_mode: bool = (pilot.water_mode == pilot.WaterMode.SUBMERGED)
		await _rise()
		await _pause(0.90)
		var surf_blend: float = snappedf(float(reef.water_blend), 0.001)
		var surf_env: bool = (cam.environment != reef.underwater_env)
		var surf_mode: bool = (pilot.water_mode != pilot.WaterMode.SUBMERGED)
		var ok: bool = dived and sub_env and sub_mode and sub_blend > 0.75 and surf_env and surf_mode and surf_blend < 0.25
		all_ok = all_ok and ok
		cycles.append({
			"cycle": ci + 1,
			"dived": dived,
			"subBlend": sub_blend,
			"subUnderwaterEnv": sub_env,
			"surfBlend": surf_blend,
			"surfRestoredEnv": surf_env,
			"ok": ok,
		})
	checks.v06WaterlineCrossings = all_ok
	_data["v06WaterlineCrossings"] = {"cycles": cycles, "allOk": all_ok}


func _oa01_v08_boat_lifecycle() -> void:
	_set_marker("ocean_art_01_v08_boat")
	var boat = app.worlds.town.boat if (app.worlds.town != null and app.worlds.town.boat != null) else null
	if boat == null:
		checks.v08BoatLifecycle = false
		_data["v08BoatLifecycle"] = {"present": false}
		return
	var snap0: Dictionary = boat.snapshot()
	var hull_id: int = boat.hull.get_instance_id()
	var bp: Vector3 = boat.anchor
	var dh: Vector3 = boat.dock_hint
	# Canonical berth boarding via place_at_look + real [E] (matching g34b/boat_approach.gd)
	pilot.benchmark_override = false
	pilot.place_at_look(dh + Vector3.UP * pilot.eye_height, bp + Vector3.UP * 0.42, pilot.eye_height)
	await _capture_mouse()
	await _pause(0.45)
	await _aim(bp + Vector3.UP * 0.42)
	var can_b0: bool = boat.can_board(pilot)
	await _tap(KEY_E)
	await _pause(0.45)
	var boarded1: bool = bool(pilot.boat_riding)
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var dry_hull_v: Vector4 = sm.get_shader_parameter("dry_hull") if sm != null else Vector4.ZERO
	var dry_hull_active: bool = dry_hull_v.w > 0.5
	var pos_before_sail: Vector3 = boat.anchor
	# Sail seaward (+X) by real KEY_W input
	var target: Vector3 = Vector3(bp.x + 14.0, 0.0, bp.z)
	var sail_deadline := Time.get_ticks_msec() + 8500
	while Vector2(boat.anchor.x - target.x, boat.anchor.z - target.z).length() > 1.5 and Time.get_ticks_msec() < sail_deadline and _stop.is_empty():
		var to: Vector3 = target - boat.anchor
		var err := wrapf(atan2(to.x, to.z) - float(boat.yaw), -PI, PI)
		_key(KEY_W, absf(err) < 0.61)
		_key(KEY_A, err > 0.075)
		_key(KEY_D, err < -0.075)
		await _pause(0.09)
	for k in [KEY_W, KEY_A, KEY_D]:
		_key(k, false)
	var sail_notice: String = str(boat.notice)
	# Coast smoothly to rest below disembark speed threshold (0.40 m/s)
	await _pause(1.80)
	var pos_after_sail: Vector3 = boat.anchor
	var sail_dist: float = Vector2(pos_after_sail.x - pos_before_sail.x, pos_after_sail.z - pos_before_sail.z).length()
	var heave_y: float = snappedf(boat.heave, 0.004)
	# Disembark into water via real [E]
	await _tap(KEY_E)
	await _pause(0.55)
	var dismounted: bool = (not bool(pilot.boat_riding)) and (pilot.water_mode == pilot.WaterMode.SURFACE_SWIM)
	# Swim briefly away, then back to gunwale & reboard original hull via real [E]
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0.0, 0.0))
	var back_ok := await _walk_player(gunwale.x, gunwale.z, 0.60, 10.0)
	await _aim(boat.anchor + Vector3.UP * 0.44)
	await _pause(0.25)
	var can_reboard: bool = boat.can_board(pilot)
	await _tap(KEY_E)
	await _pause(0.40)
	var reboarded: bool = bool(pilot.boat_riding) and boat.hull.get_instance_id() == hull_id
	var snap_after: Dictionary = boat.snapshot()
	if pilot.boat_riding:
		await _pause(0.45)
		await _tap(KEY_E)
		await _pause(0.35)
	var ok: bool = can_b0 and boarded1 and dry_hull_active and sail_dist >= 4.0 and dismounted and back_ok and can_reboard and reboarded \
		and int(snap_after.get("cargoCount", boat.cargo_count())) == int(snap0.get("cargoCount", boat.cargo_count()))
	checks.v08BoatLifecycle = ok
	_data["v08BoatLifecycle"] = {
		"present": true,
		"canBoardInitial": can_b0,
		"boardedFirst": boarded1,
		"dryHullActive": dry_hull_active,
		"dryHullVec": [snappedf(dry_hull_v.x, 0.01), snappedf(dry_hull_v.y, 0.01), snappedf(dry_hull_v.z, 0.01), snappedf(dry_hull_v.w, 0.01)],
		"sailDistanceM": snappedf(sail_dist, 0.02),
		"sailNotice": sail_notice,
		"boatHeaveY": heave_y,
		"dismounted": dismounted,
		"swamBack": back_ok,
		"canReboardFromWater": can_reboard,
		"reboardedSameHull": reboarded,
		"snapBefore": snap0,
		"snapAfter": snap_after,
		"ok": ok,
	}


func _oa01_v09_night_protection() -> void:
	_set_marker("ocean_art_01_v09_night_15s")
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	await _survey_move(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _pause(1.2)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	await _window("ocean_art_01_v09_night_15s", 15.40)
	process_frame.disconnect(_on_sample_frame_s2a)
	var wn: Dictionary = _data.windows.back()
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(0.8)
	checks.v09NightProtection = float(wn.secs) >= 15.0 and float(wn.fps) >= 35.0
	_data["v09NightProtection"] = {
		"secs": wn.secs,
		"fps": wn.fps,
		"p95Ms": wn.frameMs.p95,
		"p99Ms": wn.frameMs.p99,
		"ok": checks.v09NightProtection,
	}


func _oa01_fft_pause_resume_lifecycle() -> void:
	_set_marker("ocean_art_01_fft_pause_resume")
	var s2b = app.worlds.ocean_s2b
	if s2b == null or not is_instance_valid(s2b):
		checks.fftPauseResume = false
		_data["fftPauseResume"] = {"present": false}
		return
	# Move to far town plaza (z < -75.0 triggers update_ocean_s2b sea_in_view = false -> S2-B FFT pauses)
	await _survey_move(Vector3(-18.0, 5.2, -92.0), Vector3(-18.0, 5.0, -108.0))
	await _pause(0.8)
	var d_away_0: Dictionary = s2b.get_diagnostics()
	await _pause(1.5)
	var d_away_1: Dictionary = s2b.get_diagnostics()
	var paused_ok: bool = bool(d_away_1.get("pausedByVisibility", false)) \
		and int(d_away_1.get("dispatchCount", -1)) == int(d_away_0.get("dispatchCount", -2))

	# Return to coast/sea (z > -75.0) -> FFT resumes at ~30 Hz
	await _survey_move(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(0.8)
	var d_back_0: Dictionary = s2b.get_diagnostics()
	await _pause(1.2)
	var d_back_1: Dictionary = s2b.get_diagnostics()
	var resumed_delta: int = int(d_back_1.get("dispatchCount", 0)) - int(d_back_0.get("dispatchCount", 0))
	var resumed_ok: bool = (not bool(d_back_1.get("pausedByVisibility", true))) and resumed_delta >= 15
	checks.fftPauseResume = paused_ok and resumed_ok
	_data["fftPauseResume"] = {
		"present": true,
		"awayPos": [-18.0, 5.2, -92.0],
		"awayDiag0": d_away_0,
		"awayDiag1": d_away_1,
		"awayDispatchDelta": int(d_away_1.get("dispatchCount", 0)) - int(d_away_0.get("dispatchCount", 0)),
		"pausedOk": paused_ok,
		"backPos": [24.0, 0.55, 4.0],
		"backDiag0": d_back_0,
		"backDiag1": d_back_1,
		"backDispatchDelta": resumed_delta,
		"resumedOk": resumed_ok,
		"ok": checks.fftPauseResume,
	}


func _oa01_reef_pass() -> void:
	_set_marker("ocean_art_01_reef_entry")
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(42.0, 10.0)
	checks.nativeDive = await _descend(-1.35)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(OA01_REEF_START, 0.55, 13.0)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	var before_la02 := _la02_module_snapshot()
	var before_la03 := _la03_counts_snapshot()
	var before_s2b: Dictionary = app.worlds.ocean_s2b.get_diagnostics() if app.worlds.ocean_s2b != null else {}
	# Asymmetric shallow-reef dive route covering V03 reef + V05 upward Snell ceiling
	await _window_native(
		"oa01_reef",
		[Vector3(46.2, -1.42, 7.8), Vector3(43.8, -1.52, 12.1)],
		[Vector3(38.6, -1.46, 9.4)]
	)
	var after_la02 := _la02_module_snapshot()
	var after_la03 := _la03_counts_snapshot()
	var after_s2b: Dictionary = app.worlds.ocean_s2b.get_diagnostics() if app.worlds.ocean_s2b != null else {}
	var per_frame_phys_delta: int = int(after_la03.la03GroundingQueries) - int(before_la03.la03GroundingQueries)
	checks.zeroPerFrameFloraPhysics = (per_frame_phys_delta == 0)
	_data["la02WindowCounters"] = {"before": before_la02, "after": after_la02}
	_data["la03WindowCounters"] = {
		"before": before_la03,
		"after": after_la03,
		"groundingQueryDeltaDuringWindow": per_frame_phys_delta,
	}
	_data["s2bWindowCounters"] = {"before": before_s2b, "after": after_s2b}
	if not OS.get_cmdline_user_args().has("--no-ocean-art-01"):
		var boat = app.worlds.town.boat if (app.worlds.town != null and app.worlds.town.boat != null) else null
		var boat_before_save: Dictionary = boat.snapshot() if boat != null else {}
		await _controls_and_save()
		var boat_after_save: Dictionary = boat.snapshot() if boat != null else {}
		_data["boatSaveProtection"] = {
			"before": boat_before_save,
			"after": boat_after_save,
			"preserved": boat_before_save == boat_after_save,
		}
		checks.boatSavePreserved = (boat_before_save == boat_after_save)
		await _la03_two_type_lifecycle()
	_write_report()
