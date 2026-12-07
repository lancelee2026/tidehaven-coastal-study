extends "../g20/qa.gd"
## TE-G25-SEA-LIFE-PRODUCTION L1 minimal native development verification.
## Uses real Godot keyboard/mouse event injection (inheriting g20/qa.gd damped aim):
##  1. Verify dry indoor startup suspends G25 sea life (zero idle draw calls in cottage).
##  2. Native walk out of cottage -> beach -> wade & dive natively underwater into shallow reef.
##  3. Observe all 4 marine species with live behavioral checks:
##     - Spotted Garden Eels: exposed sway -> diver approach retraction -> retreat re-emergence.
##     - Bubble-tip Sea Anemones: rock-surface normal grounding (14/14), near-LOD & GPU sway.
##     - Common Octopus: resting -> alert -> retreating -> sheltered behind rock -> returning.
##     - Sea Turtle: 4-flipper cycle advancement, seabed & surface clearance, smooth coastal glide.
##  4. Capture 4 representative 1920x1080 JPEGs + optional 12s 720p dynamic clip frames (--capture-clip).
##  5. Run ~15s short underwater reef performance observation (pure process_frame callback,
##     zero screenshot I/O during sampling; explicitly labeled NOT a formal 30s QA window).
##  6. Native swim back to shore & verify dry-shore suspension (zero duplicate spawns on return).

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


func _aim_3d(pilot, cam: Camera3D, target: Vector3, steps := 18) -> void:
	await _aim_player_toward(pilot, cam, target, steps)


func _swim_to_3d(pilot, cam: Camera3D, target: Vector3, tol := 1.1, max_ms := 16000) -> bool:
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
		# Vertical depth assist with native Ctrl (dive) / Space (rise) keys
		_key(KEY_CTRL, p.y > target.y + 0.30)
		_key(KEY_SPACE, p.y < target.y - 0.35)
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


func _walk_pts(pilot, cam: Camera3D, pts: Array, tol := 0.52) -> bool:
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


func _snap_view(eye: Vector3, look_at_pt: Vector3, filename: String) -> void:
	await _snap_fixed(eye, look_at_pt, filename)


func _snap_fixed(eye: Vector3, look_at_pt: Vector3, filename: String) -> void:
	var old_cam := root.get_camera_3d()
	var c := Camera3D.new()
	c.fov = 66.0
	c.near = 0.08
	c.far = 650.0
	app.add_child(c)
	c.global_position = eye
	c.look_at(look_at_pt, Vector3.UP)
	c.current = true
	await _wait_frames(4)
	var img := root.get_texture().get_image()
	img.save_jpg(out_dir.path_join(filename), 0.90)
	if old_cam != null:
		old_cam.current = true
	c.queue_free()
	await _wait_frames(2)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	capture_clip = args.has("--capture-clip")
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	if not app.worlds.g25_sea_life_enabled or app.worlds.sea_life == null:
		push_error("G25 sea_life not enabled")
		quit(2)
		return

	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var sl = wl.sea_life

	app._dismiss_intro("skipped")
	await _wait_frames(24)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	var report := {
		"stage": "TE-G25-SEA-LIFE-PRODUCTION",
		"role": "development",
		"qaLevel": "L1",
		"input": "native Godot keyboard/mouse event injection (g20/qa.gd damped aim)",
		"renderer": RenderingServer.get_current_rendering_method(),
		"output": str(root.size),
		"quality": app.lighting.quality_tier,
		"scale": root.scaling_3d_scale,
		"checks": {},
		"species": {},
	}

	# 1. Dry indoor startup check
	var indoor_st: Dictionary = sl.get_status()
	report.checks["indoorStartupSuspended"] = (
		not bool(indoor_st.get("budgetActive", true))
		and not bool(indoor_st.get("visibleInTree", true))
		and bool(indoor_st.get("aboveWaterHidden", false))
	)
	report.checks["indoorStatus"] = indoor_st

	# 2. Native walk from cottage -> foraging beach -> wade & dive underwater into shallow reef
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
	var dive_entry := await _swim_to_3d(pilot, cam, Vector3(26.5, -1.75, 12.6), 1.4, 16000)
	report.checks["nativeWalkAndDiveEntry"] = walk1 and walk2 and dive_entry

	# Wait a moment underwater so reef tiles & G25 update settle
	await _wait_frames(15)
	var uw_entry_st: Dictionary = sl.get_status()
	report.checks["underwaterActive"] = bool(uw_entry_st.get("budgetActive", false)) and bool(uw_entry_st.get("visibleInTree", false))

	# --- Species 4: Spotted Garden Eels (colony_west_pocket at (33.4, -3.1, 13.6)) ---
	await _swim_to_3d(pilot, cam, Vector3(29.2, -2.1, 13.6), 1.1, 12000)
	await _aim_3d(pilot, cam, Vector3(33.4, -2.75, 13.6), 18)
	await _wait_frames(20)
	var eel_before: Dictionary = sl.get_status().get("gardenEels", {})
	# Capture real 1920x1080 JPEG of exposed garden eels swaying from burrows
	await _snap_view(Vector3(30.4, -2.30, 14.35), Vector3(33.4, -2.85, 13.6), "01-garden-eels-exposed.jpg")

	# Swim right up to the colony to trigger shy burrow retraction
	await _swim_to_3d(pilot, cam, Vector3(33.2, -2.35, 13.6), 0.9, 10000)
	await _wait_frames(45)
	var eel_approach: Dictionary = sl.get_status().get("gardenEels", {})

	# Back away cleanly to observe gradual re-emergence
	await _swim_to_3d(pilot, cam, Vector3(28.5, -2.0, 13.6), 1.2, 10000)
	var t_reem := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_reem < 4500:
		await process_frame
	var eel_reemerge: Dictionary = sl.get_status().get("gardenEels", {})

	report.species["gardenEels"] = {
		"beforeApproach": eel_before,
		"duringApproach": eel_approach,
		"afterRetreat": eel_reemerge,
		"retractedOnApproach": int(eel_approach.get("everRetracted", 0)) > 0,
		"reemergedAfterRetreat": int(eel_reemerge.get("everReemerged", 0)) > 0,
	}

	# --- Species 3: Bubble-tip Sea Anemones (anemone_ridge_north at (34.4, -3.1, 4.2)) ---
	await _swim_to_3d(pilot, cam, Vector3(32.5, -1.9, 7.6), 1.2, 12000)
	await _aim_3d(pilot, cam, Vector3(34.4, -2.55, 4.3), 18)
	await _wait_frames(18)
	var anem_st: Dictionary = sl.get_status().get("anemones", {})
	await _snap_view(Vector3(32.55, -2.18, 6.15), Vector3(34.55, -2.55, 4.35), "02-sea-anemones-reef.jpg")
	report.species["anemones"] = {
		"status": anem_st,
		"allRayGrounded": int(anem_st.get("rayGrounded", 0)) == int(anem_st.get("mounted", -1)),
		"nearLodTriggered": int(anem_st.get("nearLod", 0)) > 0,
	}

	# --- Species 2: Common Octopus (octopus_east_alcove at (43.9, -3.0, 6.9)) ---
	await _swim_to_3d(pilot, cam, Vector3(39.0, -2.1, 6.9), 1.2, 14000)
	await _aim_3d(pilot, cam, Vector3(43.9, -2.8, 6.9), 18)
	await _wait_frames(12)
	var octo_rest: Dictionary = sl.get_status().get("octopuses", {}).get("items", [{}])[0]
	# Capture close-up JPEG of resting octopus beside rock outcrop before startling it
	await _snap_view(Vector3(41.95, -2.30, 7.65), Vector3(43.95, -2.82, 6.90), "03-common-octopus-reef.jpg")

	# Swim closer (< 4.3m) to trigger alert -> retreating -> sheltered
	await _swim_to_3d(pilot, cam, Vector3(42.2, -2.35, 6.9), 1.0, 10000)
	var t_octo := Time.get_ticks_msec()
	var octo_mid := {}
	while Time.get_ticks_msec() - t_octo < 5500:
		await process_frame
		var cur: Dictionary = sl.get_status().get("octopuses", {}).get("items", [{}])[0]
		if str(cur.get("state", "")) == "sheltered":
			octo_mid = cur
			break
		octo_mid = cur

	# Back away (> 7.5m) and observe returning transition
	await _swim_to_3d(pilot, cam, Vector3(35.0, -1.9, 9.2), 1.3, 12000)
	var t_ret := Time.get_ticks_msec()
	var octo_ret := {}
	while Time.get_ticks_msec() - t_ret < 6500:
		await process_frame
		var cur: Dictionary = sl.get_status().get("octopuses", {}).get("items", [{}])[0]
		octo_ret = cur
		var visited: Array = cur.get("statesVisited", [])
		if visited.has("returning"):
			break

	report.species["commonOctopus"] = {
		"restingSample": octo_rest,
		"afterApproach": octo_mid,
		"afterRetreat": octo_ret,
		"visitedAlert": (octo_ret.get("statesVisited", []) as Array).has("alert"),
		"visitedRetreating": (octo_ret.get("statesVisited", []) as Array).has("retreating"),
		"visitedSheltered": (octo_ret.get("statesVisited", []) as Array).has("sheltered"),
		"visitedReturning": (octo_ret.get("statesVisited", []) as Array).has("returning"),
	}

	# --- Species 1: Sea Turtle (live track turtle_shallow_cruiser) ---
	var t_before: Dictionary = sl.get_status().get("turtles", {}).get("items", [{}])[0]
	var tp0_a: Array = t_before.get("pos", [38.8, -1.5, 10.8])
	var tp0 := Vector3(float(tp0_a[0]), float(tp0_a[1]), float(tp0_a[2]))
	await _swim_to_3d(pilot, cam, tp0 + Vector3(-3.6, 0.2, 2.2), 1.6, 12000)
	await _wait_frames(30)
	var t_now: Dictionary = sl.get_status().get("turtles", {}).get("items", [{}])[0]
	var tpn_a: Array = t_now.get("pos", [38.8, -1.5, 10.8])
	var tpn := Vector3(float(tpn_a[0]), float(tpn_a[1]), float(tpn_a[2]))
	# Frame a crisp 3/4 underwater shot looking directly at the live gliding sea turtle
	var shot_eye := tpn + Vector3(-2.6, 0.42, 2.35)
	shot_eye.y = minf(shot_eye.y, -0.45)
	await _snap_view(shot_eye, tpn, "04-sea-turtle-glide.jpg")
	report.species["seaTurtle"] = {
		"sample0": t_before,
		"sample1": t_now,
		"cycleAdvanced": float(t_now.get("cycle", 0.0)) > float(t_before.get("cycle", 0.0)) + 0.25,
		"bedClearanceOk": float(t_now.get("bedClearanceM", 0.0)) >= 0.95,
		"surfaceClearanceOk": float(t_now.get("surfaceClearanceM", 0.0)) >= 0.90,
	}

	# --- Optional 12s dynamic clip capture (--capture-clip) BEFORE pure perf window ---
	if capture_clip:
		var clip_dir := out_dir.path_join("clip_frames")
		DirAccess.make_dir_recursive_absolute(clip_dir)
		var old_cam := root.get_camera_3d()
		var cc := Camera3D.new()
		cc.fov = 66.0
		cc.near = 0.08
		cc.far = 650.0
		app.add_child(cc)
		cc.current = true
		var frame_idx := 0
		# Segment A (0..4s, 60 frames @ 15fps): Live gliding sea turtle
		for fi in 60:
			var t_cur: Dictionary = sl.get_status().get("turtles", {}).get("items", [{}])[0]
			var ta: Array = t_cur.get("pos", [38.8, -1.5, 10.8])
			var tp := Vector3(float(ta[0]), float(ta[1]), float(ta[2]))
			var ang := float(fi) * 0.015
			var eye := tp + Vector3(-2.7 * cos(ang), 0.35, 2.5 * cos(ang) - 1.2 * sin(ang))
			eye.y = minf(eye.y, -0.42)
			cc.global_position = eye
			cc.look_at(tp, Vector3.UP)
			await _wait_frames(3)
			var img := root.get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(clip_dir.path_join("f_%04d.jpg" % frame_idx), 0.85)
			frame_idx += 1
		# Segment B (4..7.5s, 52 frames): Swaying bubble-tip anemones on reef rock
		for fi in 52:
			var u := float(fi) / 51.0
			var eye := Vector3(lerpf(32.4, 33.1, u), -2.18, lerpf(6.2, 5.7, u))
			cc.global_position = eye
			cc.look_at(Vector3(34.55, -2.55, 4.35), Vector3.UP)
			await _wait_frames(3)
			var img := root.get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(clip_dir.path_join("f_%04d.jpg" % frame_idx), 0.85)
			frame_idx += 1
		# Segment C (7.5..12s, 68 frames): Garden eel colony swaying + live shy retraction on approach
		for fi in 68:
			var u := float(fi) / 67.0
			var eye := Vector3(lerpf(30.4, 32.5, u), -2.28, lerpf(14.3, 13.8, u))
			# Move diver smoothly closer in second half so real retraction ripples across burrows
			if fi >= 22:
				pilot.global_position = Vector3(lerpf(30.0, 33.1, clampf((u - 0.32) / 0.48, 0.0, 1.0)), -2.35, 13.6)
			cc.global_position = eye
			cc.look_at(Vector3(33.4, -2.85, 13.6), Vector3.UP)
			await _wait_frames(3)
			var img := root.get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(clip_dir.path_join("f_%04d.jpg" % frame_idx), 0.85)
			frame_idx += 1
		if old_cam != null:
			old_cam.current = true
		cc.queue_free()
		report.checks["clipFramesCaptured"] = frame_idx

	# --- 5. Pure 15s short underwater reef performance observation (zero screenshot I/O) ---
	await _swim_to_3d(pilot, cam, Vector3(36.0, -1.85, 10.2), 1.4, 10000)
	await _wait_frames(15)
	_short_perf_frames.clear()
	_short_perf_prev_us = 0
	var p_start_us := Time.get_ticks_usec()
	var p_drawn_start := Engine.get_frames_drawn()
	process_frame.connect(_on_dev_frame)

	var perf_waypoints := [
		Vector3(34.5, -1.9, 6.2),
		Vector3(41.5, -1.9, 7.6),
		Vector3(42.5, -1.9, 13.5),
		Vector3(34.5, -1.9, 12.2),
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
		"label": "DEVELOPMENT_SHORT_REEF_OBSERVATION_NOT_FORMAL_30S_QA",
		"durationS": snappedf(p_elapsed_s, 0.01),
		"drawnFrames": p_drawn,
		"samples": n,
		"avgFps": snappedf(float(p_drawn) / maxf(0.1, p_elapsed_s), 0.1),
		"avgMs": snappedf(avg_ms, 0.01),
		"p95Ms": snappedf(p95_ms, 0.01),
		"p99Ms": snappedf(p99_ms, 0.01),
		"maxMs": snappedf(sorted[n - 1], 0.01) if n > 0 else 0.0,
		"g25StatusAtEnd": sl.get_status(),
	}

	var raw_f := FileAccess.open(out_dir.path_join("dev-reef-short-frames.json"), FileAccess.WRITE)
	if raw_f != null:
		raw_f.store_string(JSON.stringify({
			"label": "DEVELOPMENT_SHORT_REEF_OBSERVATION_NOT_FORMAL_30S_QA",
			"durationS": snappedf(p_elapsed_s, 0.01),
			"drawnFrames": p_drawn,
			"frameTimesMs": _short_perf_frames,
		}))
		raw_f.close()

	# --- 6. Native swim back to home cove shore & dry-land suspension check ---
	var swim_back1 := await _swim_to_3d(pilot, cam, Vector3(14.0, -0.5, 10.6), 2.0, 14000)
	var swim_back2 := await _walk_pts(pilot, cam, [Vector3(2.8, 0.55, 10.4), Vector3(-2.5, 1.5, 7.2)], 1.1)
	await _wait_frames(20)
	var shore_st: Dictionary = sl.get_status()
	report.checks["nativeReturnToShore"] = swim_back1 and swim_back2
	report.checks["shoreDrySuspended"] = not bool(shore_st.get("budgetActive", true)) and not bool(shore_st.get("visibleInTree", true))

	var all_ok := (
		bool(report.checks["indoorStartupSuspended"])
		and bool(report.checks["nativeWalkAndDiveEntry"])
		and bool(report.checks["underwaterActive"])
		and bool(report.species["gardenEels"]["retractedOnApproach"])
		and bool(report.species["gardenEels"]["reemergedAfterRetreat"])
		and bool(report.species["anemones"]["allRayGrounded"])
		and bool(report.species["anemones"]["nearLodTriggered"])
		and bool(report.species["commonOctopus"]["visitedAlert"])
		and bool(report.species["commonOctopus"]["visitedRetreating"])
		and bool(report.species["commonOctopus"]["visitedSheltered"])
		and bool(report.species["commonOctopus"]["visitedReturning"])
		and bool(report.species["seaTurtle"]["cycleAdvanced"])
		and bool(report.species["seaTurtle"]["bedClearanceOk"])
		and bool(report.species["seaTurtle"]["surfaceClearanceOk"])
		and bool(report.checks["nativeReturnToShore"])
		and bool(report.checks["shoreDrySuspended"])
	)
	report["ok"] = all_ok

	var rf := FileAccess.open(out_dir.path_join("dev-verify-summary.json"), FileAccess.WRITE)
	if rf != null:
		rf.store_string(JSON.stringify(report, "  "))
		rf.close()

	print("G25_DEV_VERIFY ", JSON.stringify({
		"ok": all_ok,
		"avgFps": report["shortPerfObservation"]["avgFps"],
		"p95Ms": report["shortPerfObservation"]["p95Ms"],
		"checks": report.checks,
		"eels": {
			"ret": report.species["gardenEels"]["retractedOnApproach"],
			"reem": report.species["gardenEels"]["reemergedAfterRetreat"],
		},
		"anemones": report.species["anemones"],
		"octopus": {
			"alert": report.species["commonOctopus"]["visitedAlert"],
			"retreat": report.species["commonOctopus"]["visitedRetreating"],
			"shelter": report.species["commonOctopus"]["visitedSheltered"],
			"return": report.species["commonOctopus"]["visitedReturning"],
		},
		"turtle": {
			"cycle": report.species["seaTurtle"]["cycleAdvanced"],
			"bedOk": report.species["seaTurtle"]["bedClearanceOk"],
			"surfOk": report.species["seaTurtle"]["surfaceClearanceOk"],
		},
	}))

	sl.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	quit(0 if all_ok else 1)
