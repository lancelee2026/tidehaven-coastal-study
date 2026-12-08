extends "../g20/qa.gd"
## TE-G26-REEF-HABITAT-PRODUCTION L1 minimal native development verification.
## Uses real Godot keyboard/mouse event injection and captures REAL first-person
## player.camera 1920x1080 JPEGs (with real underwater_env fog & caustics active!).
##  1. Verify dry indoor startup suspends G26 reef habitat.
##  2. Native walk out of cottage -> foraging beach -> wade & dive natively underwater.
##  3. Swim continuously across all 5 shallow reef habitat zones:
##     - Entry sand apron & seagrass border + Sand Sea Star + Garden Eel vista (01)
##     - North Coral & Anemone Terrace close-up with Smithsonian corals, urchins, clownfish (02)
##     - Central foraging clearing + real native E-key shallow foraging pickup (03)
##     - Reef Drop-Off Overlook with coral rim, kelp wall, Blue Tang & Herring schools (04)
##  4. Run ~15s pure underwater reef habitat short performance observation (process_frame).
##  5. Swim natively back to dry shore and confirm above-water suspension.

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


func _snap_player_fp(pilot, cam: Camera3D, look_target: Vector3, filename: String) -> void:
	await _aim_player_toward(pilot, cam, look_target, 26)
	await _wait_frames(8)
	var img := root.get_texture().get_image()
	img.save_jpg(out_dir.path_join(filename), 0.86)


func _run() -> void:
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	if not app.worlds.g26_reef_habitat_enabled or app.worlds.reef_habitat == null:
		push_error("G26 reef_habitat not enabled")
		quit(2)
		return

	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var rh = wl.reef_habitat
	var sl = wl.sea_life

	app._dismiss_intro("skipped")
	await _wait_frames(24)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	var report := {
		"stage": "TE-G26-REEF-HABITAT-PRODUCTION",
		"role": "development",
		"qaLevel": "L1",
		"input": "native Godot keyboard/mouse event injection (real first-person player.camera captures)",
		"renderer": RenderingServer.get_current_rendering_method(),
		"output": str(root.size),
		"quality": app.lighting.quality_tier,
		"scale": root.scaling_3d_scale,
		"checks": {},
	}

	# 1. Dry indoor startup suspended check
	var indoor_st: Dictionary = rh.get_status()
	report.checks["indoorStartupSuspended"] = (
		not bool(indoor_st.get("budgetActive", true))
		and not bool(indoor_st.get("visibleInTree", true))
		and bool(indoor_st.get("aboveWaterHidden", false))
	)
	report.checks["indoorStatus"] = indoor_st

	# 2. Native walk cottage -> foraging beach -> wade & dive into shallow reef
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
	var dive_entry := await _swim_to_3d(pilot, cam, Vector3(26.8, -1.75, 11.2), 1.3, 16000)
	await _wait_frames(18)
	var uw_st: Dictionary = rh.get_status()
	report.checks["nativeWalkAndDiveEntry"] = walk1 and walk2 and dive_entry
	report.checks["underwaterActive"] = bool(uw_st.get("budgetActive", false)) and bool(uw_st.get("visibleInTree", false))
	report.checks["underwaterEnvActive"] = cam.environment != null and cam.environment.fog_enabled

	# Shot 01: Real first-person entry vista across shallow reef sanctuary
	await _snap_player_fp(pilot, cam, Vector3(38.0, -2.55, 10.2), "01-reef-entry-overview.jpg")

	# Shot 02: Real first-person close-up of North Coral & Anemone Terrace (Smithsonian corals, matte anemones, urchins, clownfish)
	await _swim_to_3d(pilot, cam, Vector3(32.5, -2.05, 6.4), 1.1, 14000)
	await _snap_player_fp(pilot, cam, Vector3(34.6, -2.35, 4.3), "02-north-coral-anemone-clownfish.jpg")

	# Shot 03: Central foraging clearing + real native E-key pickup of existing shallow conch/scallop
	var inv_before: int = app.inventory.get_total_items() if app.inventory != null and app.inventory.has_method("get_total_items") else 0
	var conch_before: int = app.inventory.get_count("reef_conch") if app.inventory != null and app.inventory.has_method("get_count") else 0
	await _swim_to_3d(pilot, cam, Vector3(37.4, -2.35, 10.7), 0.95, 14000)
	await _snap_player_fp(pilot, cam, Vector3(39.2, -2.70, 9.8), "03-central-lagoon-foraging-tangs.jpg")

	# Aim directly at existing reef_canyon_conch_01 at (38.5, -2.97, 10.7) and press native E
	await _aim_player_toward(pilot, cam, Vector3(38.5, -2.90, 10.7), 24)
	await _wait_frames(8)
	await _tap(KEY_E)
	await _wait_frames(15)
	var conch_after: int = app.inventory.get_count("reef_conch") if app.inventory != null and app.inventory.has_method("get_count") else 0
	var inv_after: int = app.inventory.get_total_items() if app.inventory != null and app.inventory.has_method("get_total_items") else 0
	report.checks["existingForagePickup"] = {
		"target": "reef_canyon_conch_01",
		"conchBefore": conch_before,
		"conchAfter": conch_after,
		"invBefore": inv_before,
		"invAfter": inv_after,
		"pickedUp": conch_after > conch_before or inv_after > inv_before,
	}

	# Shot 04: Real first-person Reef Drop-Off Overlook (higher rim vantage showing coral rim, kelp wall, Blue Tangs & Herring over deep abyss)
	await _swim_to_3d(pilot, cam, Vector3(47.4, -1.25, 9.6), 1.1, 14000)
	await _snap_player_fp(pilot, cam, Vector3(53.0, -2.65, 11.4), "04-reef-dropoff-overlook.jpg")

	# Shot 05: Real first-person wide south-to-north sanctuary view (showing layered foreground corals, mid-ground lagoon/turtle/tangs, and reef terrace)
	await _swim_to_3d(pilot, cam, Vector3(42.2, -1.95, 14.8), 1.2, 14000)
	await _snap_player_fp(pilot, cam, Vector3(45.2, -2.55, 7.6), "05-reef-sanctuary-layers.jpg")

	# 4. Pure 15s short underwater reef habitat performance observation (zero screenshot I/O)
	await _wait_frames(12)
	_short_perf_frames.clear()
	_short_perf_prev_us = 0
	var p_start_us := Time.get_ticks_usec()
	var p_drawn_start := Engine.get_frames_drawn()
	process_frame.connect(_on_dev_frame)

	var perf_waypoints := [
		Vector3(35.0, -1.85, 6.8),
		Vector3(41.5, -1.85, 7.8),
		Vector3(48.2, -1.95, 11.2),
		Vector3(41.0, -1.85, 13.8),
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
		"label": "DEVELOPMENT_SHORT_REEF_HABITAT_OBSERVATION_NOT_FORMAL_30S_QA",
		"durationS": snappedf(p_elapsed_s, 0.01),
		"drawnFrames": p_drawn,
		"samples": n,
		"avgFps": snappedf(float(p_drawn) / maxf(0.1, p_elapsed_s), 0.1),
		"avgMs": snappedf(avg_ms, 0.01),
		"p95Ms": snappedf(p95_ms, 0.01),
		"p99Ms": snappedf(p99_ms, 0.01),
		"maxMs": snappedf(sorted[n - 1], 0.01) if n > 0 else 0.0,
		"g26StatusAtEnd": rh.get_status(),
		"g25StatusAtEnd": sl.get_status() if sl != null else {},
	}

	var raw_f := FileAccess.open(out_dir.path_join("dev-reef-habitat-short-frames.json"), FileAccess.WRITE)
	if raw_f != null:
		raw_f.store_string(JSON.stringify({
			"label": "DEVELOPMENT_SHORT_REEF_HABITAT_OBSERVATION_NOT_FORMAL_30S_QA",
			"durationS": snappedf(p_elapsed_s, 0.01),
			"drawnFrames": p_drawn,
			"frameTimesMs": _short_perf_frames,
		}))
		raw_f.close()

	# 5. Native swim back to dry shore & suspension check
	var back1 := await _swim_to_3d(pilot, cam, Vector3(14.0, -0.5, 10.6), 2.0, 14000)
	var back2 := await _walk_pts(pilot, cam, [Vector3(2.8, 0.55, 10.4), Vector3(-2.5, 1.5, 7.2)], 1.1)
	await _wait_frames(20)
	var shore_st: Dictionary = rh.get_status()
	report.checks["nativeReturnToShore"] = back1 and back2
	report.checks["shoreDrySuspended"] = not bool(shore_st.get("budgetActive", true)) and not bool(shore_st.get("visibleInTree", true))

	var end_st: Dictionary = report["shortPerfObservation"]["g26StatusAtEnd"]
	var all_ok := (
		bool(report.checks["indoorStartupSuspended"])
		and bool(report.checks["nativeWalkAndDiveEntry"])
		and bool(report.checks["underwaterActive"])
		and bool(report.checks["underwaterEnvActive"])
		and bool(report.checks["existingForagePickup"]["pickedUp"])
		and int(end_st.get("corals", {}).get("rayGrounded", 0)) == 22
		and int(end_st.get("pencilUrchins", {}).get("rayGrounded", 0)) == 8
		and int(end_st.get("fish", {}).get("total", 0)) == 39
		and bool(report.checks["nativeReturnToShore"])
		and bool(report.checks["shoreDrySuspended"])
	)
	report["ok"] = all_ok

	var rf := FileAccess.open(out_dir.path_join("dev-verify-summary.json"), FileAccess.WRITE)
	if rf != null:
		rf.store_string(JSON.stringify(report, "  "))
		rf.close()

	print("G26_DEV_VERIFY ", JSON.stringify({
		"ok": all_ok,
		"avgFps": report["shortPerfObservation"]["avgFps"],
		"p95Ms": report["shortPerfObservation"]["p95Ms"],
		"foragePickup": report.checks["existingForagePickup"],
		"corals": end_st.get("corals", {}),
		"urchins": end_st.get("pencilUrchins", {}),
		"fish": end_st.get("fish", {}),
		"indoorSuspended": report.checks["indoorStartupSuspended"],
		"shoreDrySuspended": report.checks["shoreDrySuspended"],
		"underwaterEnvActive": report.checks["underwaterEnvActive"],
	}))

	rh.stop_for_exit()
	if sl != null:
		sl.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	quit(0 if all_ok else 1)
