extends "../g20/qa.gd"
## TE-G27-DIVE-EXPERIENCE-PRODUCTION L1 minimal native development verification.
## Strictly captures ALL JPEGs and dynamic clip frames through the REAL first-person
## player.camera (inheriting live underwater_env fog/optics/exposure; ZERO debug camera!).
##  1. Native walk cottage -> beach -> dive underwater into G26 shallow reef.
##  2. Freedive baseline: quiet, 0 scuba bubbles, mask rim hidden (01-freedive-calm-reef.jpg).
##  3. Native KEY_N -> Scuba mode ON: observe >= 2 complete breath/exhalation cycles,
##     verify breath-synchronized bubble plume + low-occlusion mask rim (02-scuba-exhale-bubbles-mask.jpg),
##     verify inter-breath calm (not a continuous smoke column).
##  4. Native KEY_Y -> Mask rim OFF while bubbles keep rising (03-scuba-bubbles-mask-off.jpg),
##     capture 14s real player.camera dynamic clip frames (--capture-clip).
##  5. Pause (Esc) / resume freeze smoke check.
##  6. Native KEY_N -> Switch back to quiet freedive; re-enable scuba briefly for 15s pure
##     underwater reef+bubble short performance observation (zero screenshot I/O).
##  7. Native surface & swim back to shore (04-surfaced-return-shore.jpg), verify clean cleanup.

var capture_clip := false
var _short_perf_frames: Array[float] = []
var _short_perf_prev_us := 0


func _on_dev_frame() -> void:
	var now_u := Time.get_ticks_usec()
	if _short_perf_prev_us > 0:
		_short_perf_frames.append(float(now_u - _short_perf_prev_us) / 1000.0)
	_short_perf_prev_us = now_u


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _swim_to_3d(pilot, cam: Camera3D, target: Vector3, tol := 1.15, max_ms := 15000) -> bool:
	var t0 := Time.get_ticks_msec()
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var ok := false
	while Time.get_ticks_msec() - t0 < max_ms:
		var p: Vector3 = pilot.global_position
		var diff := target - p
		if diff.length() <= tol:
			ok = true
			break
		_key(KEY_CTRL, p.y > target.y + 0.28)
		_key(KEY_SPACE, p.y < target.y - 0.32)
		var desired_yaw := atan2(-diff.x, -diff.z)
		var yaw_err := wrapf(desired_yaw - pilot.rotation.y, -PI, PI)
		var horiz := maxf(0.01, Vector2(diff.x, diff.z).length())
		var desired_pitch := clampf(atan2(diff.y, horiz), -0.95, 0.95)
		var cur_pitch: float = float(pilot.head.rotation.x)
		var pitch_err: float = desired_pitch - cur_pitch
		_mouse_rel(clampf(-yaw_err * AIM_GAIN / 0.0022, -70.0, 70.0), clampf(-pitch_err * AIM_GAIN / 0.0022, -55.0, 55.0))
		await process_frame
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	_key(KEY_CTRL, false)
	_key(KEY_SPACE, false)
	await _wait_frames(3)
	return ok


func _walk_pts(pilot, cam: Camera3D, pts: Array, tol := 0.55) -> bool:
	var all_ok := true
	for pt: Vector3 in pts:
		await _aim_player_toward(pilot, cam, Vector3(pt.x, cam.global_position.y, pt.z), 16)
		var t0 := Time.get_ticks_msec()
		var ok := false
		_key(KEY_SHIFT, true)
		_key(KEY_W, true)
		while Time.get_ticks_msec() - t0 < 14000:
			var p: Vector3 = pilot.global_position
			if Vector2(pt.x - p.x, pt.z - p.z).length() <= tol:
				ok = true
				break
			var ang := atan2(-(pt.x - p.x), -(pt.z - p.z))
			var err := wrapf(ang - pilot.rotation.y, -PI, PI)
			if absf(err) > 0.05:
				_mouse_rel(clampf(-err * AIM_GAIN / 0.0022, -70.0, 70.0), 0.0)
			await process_frame
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
		await _wait_frames(3)
		if not ok:
			all_ok = false
	return all_ok


func _snap_real_player_cam(filename: String) -> void:
	await _wait_frames(4)
	var img := root.get_texture().get_image()
	img.save_jpg(out_dir.path_join(filename), 0.86)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	capture_clip = args.has("--capture-clip")
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	if not app.worlds.g27_dive_experience_enabled or app.worlds.dive_experience == null:
		push_error("G27 dive_experience not enabled")
		quit(2)
		return

	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var de = wl.dive_experience

	app._dismiss_intro("skipped")
	await _wait_frames(24)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	var report := {
		"stage": "TE-G27-DIVE-EXPERIENCE-PRODUCTION",
		"role": "development",
		"qaLevel": "L1",
		"camera": "REAL_PLAYER_CAMERA_ONLY (player.camera with live underwater_env)",
		"input": "native Godot keyboard/mouse event injection (KEY_N, KEY_Y, KEY_ESCAPE, WASD/Ctrl/Space)",
		"renderer": RenderingServer.get_current_rendering_method(),
		"output": str(root.size),
		"quality": app.lighting.quality_tier,
		"scale": root.scaling_3d_scale,
		"checks": {},
	}

	# 1. Native walk out of cottage -> beach -> dive underwater into G26 shallow reef
	var front_door_open: bool = wl.is_front_door_open()
	var walk1 := await _walk_pts(pilot, cam, [Vector3(-6.51, 2.68, -1.15)], 0.36)
	if not front_door_open:
		await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
		await _tap(KEY_E)
		await _wait_frames(8)
	var walk2 := await _walk_pts(pilot, cam, [
		Vector3(-6.51, 2.68, 1.55),
		Vector3(-6.55, 2.42, 4.15),
		Vector3(-4.2, 1.95, 6.4),
		Vector3(-1.2, 1.15, 8.8),
		Vector3(3.2, 0.45, 10.4),
		Vector3(11.5, -0.4, 11.4),
	], 0.85)
	var dive_entry := await _swim_to_3d(pilot, cam, Vector3(33.2, -1.85, 9.8), 1.2, 16000)
	await _aim_player_toward(pilot, cam, Vector3(44.5, -2.1, 8.8), 22)
	await _wait_frames(12)

	# 2. Freedive baseline (quiet, zero scuba bubbles, mask rim hidden)
	var freedive_st: Dictionary = de.get_status()
	await _snap_real_player_cam("01-freedive-calm-reef.jpg")
	report.checks["nativeWalkAndDive"] = walk1 and walk2 and dive_entry
	report.checks["underwaterEnvActive"] = cam.environment != null and cam.environment.fog_enabled
	report.checks["freediveQuietBaseline"] = (
		not bool(freedive_st.get("scubaMode", true))
		and int(freedive_st.get("activeBubbles", -1)) == 0
		and not bool(freedive_st.get("maskVisible", true))
	)

	# 3. Native KEY_N -> Enable Scuba Mode & observe >= 2 complete breath/exhalation cycles
	await _tap(KEY_N)
	var t_wait := Time.get_ticks_msec()
	var breath1_peak := 0
	var breath1_captured := false
	var inter_breath_min := 9999
	var breath2_peak := 0
	var breath2_captured := false
	var mask_toggled_off := false
	var clip_dir := out_dir.path_join("clip_frames")
	var clip_idx := 0
	if capture_clip:
		DirAccess.make_dir_recursive_absolute(clip_dir)

	var frame_tick := 0
	while Time.get_ticks_msec() - t_wait < 20000:
		await process_frame
		frame_tick += 1
		var st: Dictionary = de.get_status()
		var synced := int(st.get("breathsSynced", 0))
		var act := int(st.get("activeBubbles", 0))
		var qd := int(st.get("queuedBubbles", 0))

		if synced == 1:
			breath1_peak = maxi(breath1_peak, act)
			if not breath1_captured and act >= 75 and bool(st.get("maskVisible", false)):
				await _snap_real_player_cam("02-scuba-exhale-bubbles-mask.jpg")
				breath1_captured = true
			if breath1_captured and qd == 0:
				inter_breath_min = mini(inter_breath_min, act)

		# Toggle mask rim OFF via native KEY_Y once first breath settles, before breath #2!
		if synced == 1 and breath1_captured and qd == 0 and not mask_toggled_off and act < 45:
			await _tap(KEY_Y)
			mask_toggled_off = true

		if synced >= 2:
			breath2_peak = maxi(breath2_peak, act)
			if not breath2_captured and act >= 75 and not bool(st.get("maskVisible", true)):
				await _snap_real_player_cam("03-scuba-bubbles-mask-off.jpg")
				breath2_captured = true

		# Record real first-person dynamic clip frames (~14s @ 15fps = every 4th process_frame ~210 frames)
		if capture_clip and clip_idx < 210 and (frame_tick % 4 == 0):
			var img := root.get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(clip_dir.path_join("f_%04d.jpg" % clip_idx), 0.84)
			clip_idx += 1

		if synced >= 2 and breath2_captured and (not capture_clip or clip_idx >= 180):
			break

	var scuba_after_2: Dictionary = de.get_status()
	# Turn mask rim back ON via native KEY_Y
	if mask_toggled_off:
		await _tap(KEY_Y)
		await _wait_frames(6)

	report.checks["scubaTwoBreathsObserved"] = {
		"breathsSynced": scuba_after_2.get("breathsSynced", 0),
		"audioBreathsPlayed": app.audio_env.scuba_breaths_played,
		"totalBubblesSpawned": scuba_after_2.get("totalBubblesSpawned", 0),
		"breath1PeakActive": breath1_peak,
		"interBreathMinActive": inter_breath_min,
		"breath2PeakActive": breath2_peak,
		"pulsedNotContinuous": breath1_peak >= 60 and inter_breath_min < breath1_peak * 0.55 and breath2_peak >= 60,
		"maskToggleOffVerified": mask_toggled_off and breath2_captured,
		"clipFramesCaptured": clip_idx,
	}

	# 4. Pause (Esc) / Resume freeze smoke check
	await _tap(KEY_ESCAPE)
	await _wait_frames(6)
	var pause_st0: Dictionary = de.get_status()
	await _wait_frames(22)
	var pause_st1: Dictionary = de.get_status()
	await _tap(KEY_ESCAPE)
	await _wait_frames(12)
	var resume_st: Dictionary = de.get_status()
	report.checks["pauseFreezeResume"] = {
		"pausedFlag": bool(pause_st0.get("paused", false)),
		"simTimeFrozen": absf(float(pause_st1.get("simTimeS", 0.0)) - float(pause_st0.get("simTimeS", 0.0))) < 0.001,
		"resumedFlag": not bool(resume_st.get("paused", true)),
		"simTimeResumed": float(resume_st.get("simTimeS", 0.0)) > float(pause_st1.get("simTimeS", 0.0)) + 0.05,
	}
	pilot.set_mouse_capture(true)
	await _wait_frames(4)

	# 5. Pure 15s short underwater performance observation (ALL G24+G25+G26+G27 scuba bubbles active, zero I/O)
	_short_perf_frames.clear()
	_short_perf_prev_us = 0
	var p_start_us := Time.get_ticks_usec()
	var p_drawn_start := Engine.get_frames_drawn()
	process_frame.connect(_on_dev_frame)

	var perf_waypoints := [
		Vector3(35.0, -1.85, 7.2),
		Vector3(41.5, -1.85, 8.2),
		Vector3(47.2, -1.85, 10.8),
		Vector3(39.0, -1.85, 13.0),
	]
	var wp_i := 0
	while float(Time.get_ticks_usec() - p_start_us) / 1000000.0 < 15.0:
		var tgt: Vector3 = perf_waypoints[wp_i % perf_waypoints.size()]
		await _swim_to_3d(pilot, cam, tgt, 1.8, 4200)
		wp_i += 1
	process_frame.disconnect(_on_dev_frame)

	var p_elapsed_s := float(Time.get_ticks_usec() - p_start_us) / 1000000.0
	var p_drawn := Engine.get_frames_drawn() - p_drawn_start
	var sorted := _short_perf_frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var avg_ms := 0.0
	for ms in sorted:
		avg_ms += ms
	avg_ms = avg_ms / maxf(1.0, float(n))
	var p95_ms: float = float(sorted[mini(n - 1, int(floor(float(n) * 0.95)))]) if n > 0 else 0.0
	var p99_ms: float = float(sorted[mini(n - 1, int(floor(float(n) * 0.99)))]) if n > 0 else 0.0

	report["shortPerfObservation"] = {
		"label": "DEVELOPMENT_SHORT_DIVE_SCUBA_OBSERVATION_NOT_FORMAL_30S_QA",
		"durationS": snappedf(p_elapsed_s, 0.01),
		"drawnFrames": p_drawn,
		"samples": n,
		"avgFps": snappedf(float(p_drawn) / maxf(0.1, p_elapsed_s), 0.1),
		"avgMs": snappedf(avg_ms, 0.01),
		"p95Ms": snappedf(p95_ms, 0.01),
		"p99Ms": snappedf(p99_ms, 0.01),
		"maxMs": snappedf(sorted[n - 1], 0.01) if n > 0 else 0.0,
		"g27StatusAtEnd": de.get_status(),
	}

	var raw_f := FileAccess.open(out_dir.path_join("dev-dive-short-frames.json"), FileAccess.WRITE)
	if raw_f != null:
		raw_f.store_string(JSON.stringify({
			"label": "DEVELOPMENT_SHORT_DIVE_SCUBA_OBSERVATION_NOT_FORMAL_30S_QA",
			"durationS": snappedf(p_elapsed_s, 0.01),
			"drawnFrames": p_drawn,
			"frameTimesMs": _short_perf_frames,
		}))
		raw_f.close()

	# 6. Native KEY_N -> Switch back to quiet freedive, surface & swim natively back to dry shore
	await _tap(KEY_N)
	await _wait_frames(10)
	var off_st: Dictionary = de.get_status()
	var back1 := await _swim_to_3d(pilot, cam, Vector3(14.0, -0.35, 10.6), 2.0, 14000)
	var back2 := await _walk_pts(pilot, cam, [Vector3(2.8, 0.55, 10.4), Vector3(-1.8, 1.35, 7.6)], 1.1)
	await _aim_player_toward(pilot, cam, Vector3(18.0, 1.0, 10.0), 16)
	await _wait_frames(14)
	await _snap_real_player_cam("04-surfaced-return-shore.jpg")
	var shore_st: Dictionary = de.get_status()

	report.checks["scubaOffAndReturnShore"] = {
		"scubaOffAfterToggle": not bool(off_st.get("scubaMode", true)),
		"nativeReturnToShore": back1 and back2,
		"shoreZeroBubbles": int(shore_st.get("activeBubbles", -1)) == 0 and not bool(shore_st.get("bubblesVisible", true)),
		"shoreMaskHidden": not bool(shore_st.get("maskVisible", true)),
	}

	var two_b: Dictionary = report.checks["scubaTwoBreathsObserved"]
	var pfr: Dictionary = report.checks["pauseFreezeResume"]
	var ret_c: Dictionary = report.checks["scubaOffAndReturnShore"]
	var all_ok := (
		bool(report.checks["nativeWalkAndDive"])
		and bool(report.checks["underwaterEnvActive"])
		and bool(report.checks["freediveQuietBaseline"])
		and int(two_b["breathsSynced"]) >= 2
		and bool(two_b["pulsedNotContinuous"])
		and bool(two_b["maskToggleOffVerified"])
		and bool(pfr["pausedFlag"])
		and bool(pfr["simTimeFrozen"])
		and bool(pfr["resumedFlag"])
		and bool(pfr["simTimeResumed"])
		and bool(ret_c["scubaOffAfterToggle"])
		and bool(ret_c["nativeReturnToShore"])
		and bool(ret_c["shoreZeroBubbles"])
		and bool(ret_c["shoreMaskHidden"])
	)
	report["ok"] = all_ok

	var rf := FileAccess.open(out_dir.path_join("dev-verify-summary.json"), FileAccess.WRITE)
	if rf != null:
		rf.store_string(JSON.stringify(report, "  "))
		rf.close()

	print("G27_DEV_VERIFY ", JSON.stringify({
		"ok": all_ok,
		"avgFps": report["shortPerfObservation"]["avgFps"],
		"p95Ms": report["shortPerfObservation"]["p95Ms"],
		"freediveQuiet": report.checks["freediveQuietBaseline"],
		"twoBreaths": two_b,
		"pauseFreeze": pfr,
		"returnShore": ret_c,
	}))

	de.stop_for_exit()
	if wl.reef_habitat != null:
		wl.reef_habitat.stop_for_exit()
	if wl.sea_life != null:
		wl.sea_life.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	quit(0 if all_ok else 1)
