extends "../g22/route.gd"
## TE-G29 · L2 Targeted Closure Verification Driver (PF2.0)
## Explicitly labels every POSITION_FIXTURE_START vs NATIVE_INPUT_SCRIPTED_DRIVER vs DIRECT_API_CHECK.
## Verifies ONLY the 3 L2 targeted boundaries:
##   A. Final home-return stretch (low-speed steering/braking, park/dismount, walk into cottage)
##   B. Riding save safety (ok==false guard, native F5 + direct API rejection, byte-identical primary & .bak, escape)
##   C. Real waterline stop + escape, wall / low-obstacle / NPC collision + escape

var town: Node3D = null
var bike: Node3D = null
var _perf_active: bool = false
var _perf_prev_us: int = 0
var _perf_frames_ms: Array[float] = []


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat if town != null else null
	bike = town.bicycle if town != null else null
	for _i in 22:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await process_frame

	if qa_mode == "l2-all":
		await _run_l2_all()
	elif qa_mode == "l2-restore":
		await _run_l2_restore()
	elif qa_mode == "l2-short-perf":
		await _run_l2_short_perf()
	else:
		push_error("G29 L2 unknown qa_mode: " + qa_mode)
		quit(2)


func _place_bike_fixture(xz: Vector2, heading: float) -> void:
	var gy: float = bike._sample_ground_y(xz.x, xz.y)
	bike.anchor = Vector3(xz.x, gy + 0.03, xz.y)
	bike.yaw = wrapf(heading, -PI, PI)
	bike.speed = 0.0
	bike.steer_angle = 0.0
	bike.notice = ""
	bike.notice_timer = 0.0
	if bike.body == null or not is_instance_valid(bike.body):
		bike._mount()
	bike.body.global_position = bike.anchor
	bike.body.rotation = Vector3(0.0, bike.yaw, 0.0)
	if not pilot.bike_riding:
		pilot.enter_bike(bike.seat_world_feet(), wrapf(bike.yaw + PI, -PI, PI))
	else:
		pilot.global_position = bike.seat_world_feet()
		pilot.rotation.y = wrapf(bike.yaw + PI, -PI, PI)
	bike._must_release_controls = false
	for _i in 4:
		await physics_frame


func _ride_controlled(target: Vector2, tol: float, max_secs: float, slow_corner: bool = false) -> Dictionary:
	var t_end := Time.get_ticks_msec() + int(max_secs * 1000.0)
	var achieved := false
	var start_pos: Vector3 = bike.anchor
	var max_spd := 0.0
	var hit_colliders: Array = []
	while Time.get_ticks_msec() < t_end:
		var pos := Vector2(bike.anchor.x, bike.anchor.z)
		var off := target - pos
		var dist := off.length()
		if dist <= tol:
			achieved = true
			break
		var desired := atan2(off.x, off.y)
		var err := wrapf(desired - bike.yaw, -PI, PI)
		_key(KEY_A, err > 0.055)
		_key(KEY_D, err < -0.055)
		var spd := absf(bike.speed)
		max_spd = maxf(max_spd, spd)
		var want_brake := slow_corner and ((absf(err) > 0.55 and spd > 2.2) or (dist < 2.2 and spd > 2.0))
		var want_w := (not want_brake) and (absf(err) < (0.62 if slow_corner else 0.95)) and ((not slow_corner) or spd < 2.8)
		_key(KEY_SPACE, want_brake)
		_key(KEY_W, want_w)
		_key(KEY_S, false)
		for _i in 2:
			await physics_frame
		if bike.body != null and bike.body.get_slide_collision_count() > 0:
			for ci in bike.body.get_slide_collision_count():
				var sc: KinematicCollision3D = bike.body.get_slide_collision(ci)
				var n: Vector3 = sc.get_normal()
				if n.y < 0.65:
					var col_obj: Object = sc.get_collider()
					var cname := str(col_obj.name) if col_obj != null else "unknown"
					if not hit_colliders.has(cname):
						hit_colliders.append(cname)
	for code in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_SPACE]:
		_key(code, false)
	return {
		"ok": achieved,
		"endPos": [snapped(bike.anchor.x, 0.001), snapped(bike.anchor.y, 0.001), snapped(bike.anchor.z, 0.001)],
		"movedM": snapped((bike.anchor as Vector3).distance_to(start_pos), 0.02),
		"maxSpeed": snapped(max_spd, 0.02),
		"wallHits": hit_colliders,
		"notice": str(bike.notice),
	}


func _brake_stop() -> void:
	_key(KEY_SPACE, true)
	var t_end := Time.get_ticks_msec() + 2500
	while absf(bike.speed) > 0.05 and Time.get_ticks_msec() < t_end:
		await physics_frame
	_key(KEY_SPACE, false)
	await _pause(0.2)


func _sha256_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var f := FileAccess.open(path, FileAccess.READ)
	ctx.update(f.get_buffer(f.get_length()))
	f.close()
	return ctx.finish().hex_encode()


func _run_l2_all() -> void:
	await _capture_mouse()
	var report := {
		"mode": "l2-all",
		"windowFocused": root.has_focus(),
		"mouseCaptured": pilot.mouse_captured,
		"benchmarkOverride": pilot.benchmark_override,
		"sliceA_homeReturn": {},
		"sliceB_saveSafety": {},
		"sliceC_waterAndCollision": {},
	}

	# =========================================================================
	# SLICE A: Final home-return stretch (explicit fixture on verified road -> native input -> walk into cottage)
	# =========================================================================
	var a_start := Vector2(-6.95, -10.52)
	await _place_bike_fixture(a_start, atan2(1.35 - a_start.x, -8.63 - a_start.y))
	var dist_before_a: float = bike.total_distance_ridden
	var a_waypoints := [
		{"pt": Vector2(-2.85, -9.17), "tol": 1.4, "slow": false},
		{"pt": Vector2(1.35, -8.63), "tol": 1.3, "slow": false},
		{"pt": Vector2(4.85, -8.35), "tol": 1.2, "slow": true},
		{"pt": Vector2(3.45, -5.70), "tol": 1.1, "slow": true},
		{"pt": Vector2(2.55, 1.45), "tol": 1.2, "slow": true},
		{"pt": Vector2(-0.60, 3.65), "tol": 1.2, "slow": true},
		{"pt": Vector2(-2.80, 4.10), "tol": 1.2, "slow": true},
	]
	var a_legs: Array = []
	var a_reached := true
	for leg in a_waypoints:
		var res := await _ride_controlled(leg["pt"], float(leg["tol"]), 16.0, bool(leg["slow"]))
		a_legs.append(res)
		if not bool(res["ok"]):
			a_reached = false
			break
	await _brake_stop()
	var parked_home_pos: Vector3 = bike.anchor
	var a_ridden_m: float = bike.total_distance_ridden - dist_before_a
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	var a_dismounted: bool = not pilot.bike_riding and pilot.water_mode == pilot.WaterMode.LAND
	if a_dismounted:
		await _aim_player_toward(pilot, cam, parked_home_pos + Vector3(0.0, 0.65, 0.0), 20)
		await _pause(0.15)
		await _snap("l2_01_home_return_parked")
	# Walk natively on foot back into the private cottage!
	var walked_in := false
	if a_dismounted:
		var w1 := await _move_toward_xz(pilot, cam, Vector3(-6.55, pilot.global_position.y, 4.05), 0.55, 10.0, false)
		var w2 := w1 and await _move_toward_xz(pilot, cam, Vector3(-6.52, pilot.global_position.y, 2.55), 0.45, 8.0, false)
		if w2 and not app.worlds.is_front_door_open():
			await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, 0.12), 20)
			await _tap(KEY_E)
			for _i in 8:
				await physics_frame
		var w3 := w2 and await _move_toward_xz(pilot, cam, Vector3(-6.49, pilot.global_position.y, -1.25), 0.48, 8.0, false)
		walked_in = w3 and bike._is_indoor_point(pilot.global_position)
		if walked_in:
			await _aim_player_toward(pilot, cam, Vector3(-4.5, 3.8, -3.0), 18)
			await _snap("l2_02_walked_into_cottage")
	report["sliceA_homeReturn"] = {
		"fixtureStart": "POSITION_FIXTURE_START on verified saltwind_commute (-6.95, -10.52)",
		"scoredMethod": "NATIVE_INPUT_SCRIPTED_DRIVER (Input.parse_input_event)",
		"reachedNearCottage": a_reached,
		"riddenDisplacementM": snapped(a_ridden_m, 0.02),
		"parkedPos": [snapped(parked_home_pos.x, 0.001), snapped(parked_home_pos.y, 0.001), snapped(parked_home_pos.z, 0.001)],
		"distToDefaultParkM": snapped(Vector2(parked_home_pos.x + 3.20, parked_home_pos.z - 4.25).length(), 0.02),
		"dismounted": a_dismounted,
		"walkedIntoCottage": walked_in,
		"finalPlayerPos": [snapped(pilot.global_position.x, 0.001), snapped(pilot.global_position.y, 0.001), snapped(pilot.global_position.z, 0.001)],
		"legs": a_legs,
		"pass": a_reached and a_dismounted and walked_in,
	}

	# =========================================================================
	# SLICE B: Riding save safety (normal native F5 + all-7-blocked native E/F5 + direct API + byte invariance + escape)
	# =========================================================================
	await _place_bike_fixture(Vector2(-3.20, 4.25), 1.65)
	# 1. Two native F5 saves in safe open riding pose so BOTH primary & .bak exist and are verified!
	await _tap(KEY_F5)
	await _pause(0.25)
	await _hold(KEY_W, 0.25)
	await _brake_stop()
	await _tap(KEY_F5)
	await _pause(0.25)
	var sess_path: String = app.session_path
	var bak_path: String = sess_path + ".bak"
	var primary_sha_before := _sha256_file(sess_path)
	var bak_sha_before := _sha256_file(bak_path)
	var both_saves_exist := (not primary_sha_before.is_empty()) and (not bak_sha_before.is_empty())

	# 2. Build tight test-only 3-sided alley (layer 1) around bike blocking ALL 7 dismount offsets while leaving +Z front open for escape!
	var box_holder := StaticBody3D.new()
	box_holder.name = "L2BlockedDismountTestAlley"
	box_holder.collision_layer = 1
	box_holder.collision_mask = 0
	var bbasis := Basis(Vector3.UP, bike.yaw)
	var bcenter: Vector3 = bike.anchor
	var wall_specs := [
		{"off": Vector3(-0.98, 1.0, 0.0), "sz": Vector3(0.55, 2.2, 2.8)},
		{"off": Vector3(0.98, 1.0, 0.0), "sz": Vector3(0.55, 2.2, 2.8)},
		{"off": Vector3(0.0, 1.0, -1.28), "sz": Vector3(2.6, 2.2, 0.65)},
	]
	for ws in wall_specs:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = ws["sz"]
		cs.shape = bx
		cs.transform = Transform3D(bbasis, bcenter + bbasis * (ws["off"] as Vector3))
		box_holder.add_child(cs)
	app.worlds.town.add_child(box_holder)
	for _i in 4:
		await physics_frame

	# 2a. Native E dismount must be REJECTED while blocked!
	await _tap(KEY_E)
	for _i in 5:
		await physics_frame
	var blocked_e_rejected: bool = pilot.bike_riding and str(bike.notice).contains("受阻")

	# 2b. Native F5 save must be REJECTED and primary + .bak bytes 100% UNCHANGED!
	await _tap(KEY_F5)
	await _pause(0.25)
	var primary_sha_after_f5 := _sha256_file(sess_path)
	var bak_sha_after_f5 := _sha256_file(bak_path)
	var f5_bytes_unchanged := (primary_sha_after_f5 == primary_sha_before) and (bak_sha_after_f5 == bak_sha_before)

	# 2c. Direct save_session_state() API check (explicitly labeled DIRECT_API_CHECK)
	var direct_res: Dictionary = app.save_session_state()
	var direct_rejected := (not bool(direct_res.get("saved", true)))
	var primary_sha_after_api := _sha256_file(sess_path)
	var bak_sha_after_api := _sha256_file(bak_path)
	var api_bytes_unchanged := (primary_sha_after_api == primary_sha_before) and (bak_sha_after_api == bak_sha_before)

	# 2d. Escape forward out of open alley using NATIVE KEY_W, then dismount with NATIVE KEY_E!
	await _hold(KEY_W, 1.1)
	await _brake_stop()
	var escaped_dist: float = (bike.anchor as Vector3).distance_to(bcenter)
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	var escaped_and_dismounted: bool = (not pilot.bike_riding) and escaped_dist >= 1.5

	box_holder.queue_free()
	for _i in 3:
		await physics_frame

	report["sliceB_saveSafety"] = {
		"nativeNormalF5PrimaryAndBakCreated": both_saves_exist,
		"primaryShaBefore": primary_sha_before.left(16),
		"bakShaBefore": bak_sha_before.left(16),
		"blockedNativeERejected": blocked_e_rejected,
		"blockedNativeENotice": str(bike.notice),
		"blockedNativeF5BytesUnchanged": f5_bytes_unchanged,
		"blockedDirectApiRejected": direct_rejected,
		"blockedDirectApiReason": str(direct_res.get("reason", "")),
		"blockedDirectApiBytesUnchanged": api_bytes_unchanged,
		"escapedAlleyDistanceM": snapped(escaped_dist, 0.02),
		"escapedAndNativeEDismountOk": escaped_and_dismounted,
		"pass": both_saves_exist and blocked_e_rejected and f5_bytes_unchanged and direct_rejected and api_bytes_unchanged and escaped_and_dismounted,
	}

	# =========================================================================
	# SLICE C: Real waterline stop + escape, wall & low-obstacle & NPC collision + escape
	# =========================================================================
	# C1. Waterline arrival & escape (find exact dry beach contour y~1.05m along cove Z=14.0 facing +X toward waterline)
	var water_start_x := 2.0
	for xi in range(0, 26):
		var tx := float(xi) * 0.8
		var ty: float = bike._sample_ground_y(tx, 14.0)
		if ty >= 0.90 and ty <= 1.45:
			water_start_x = tx
			break
	await _place_bike_fixture(Vector2(water_start_x, 14.0), PI * 0.5)
	var water_start_pos: Vector3 = bike.anchor
	var water_triggered := false
	var water_notice_seen := ""
	var t_w := Time.get_ticks_msec() + 9000
	_key(KEY_W, true)
	while Time.get_ticks_msec() < t_w:
		await physics_frame
		if str(bike.notice).contains("水域"):
			water_triggered = true
			water_notice_seen = str(bike.notice)
			break
	_key(KEY_W, false)
	await _pause(0.25)
	var water_stop_pos: Vector3 = bike.anchor
	var water_wl: float = bike._waterline()
	var water_dry: bool = water_stop_pos.y > water_wl + 0.15 and pilot.water_mode == pilot.WaterMode.LAND
	await _snap("l2_03_waterline_blocked")
	# Escape: reverse + steer + ride uphill away from water!
	await _hold(KEY_S, 1.6)
	await _key(KEY_A, true)
	await _hold(KEY_W, 1.6)
	_key(KEY_A, false)
	await _brake_stop()
	var water_escape_pos: Vector3 = bike.anchor
	var water_escape_dist: float = Vector2(water_escape_pos.x - water_stop_pos.x, water_escape_pos.z - water_stop_pos.z).length()
	var water_escaped: bool = water_escape_dist >= 2.0 and water_escape_pos.y > water_wl + 0.15 and pilot.water_mode == pilot.WaterMode.LAND

	# C2. Representative Solid Exterior Wall Collision (cottage east stone wall X≈-1.65; start at (1.5, -2.5) facing -X)
	await _place_bike_fixture(Vector2(1.5, -2.5), -PI * 0.5)
	await _hold(KEY_W, 2.2)
	var wall_stop_pos: Vector3 = bike.anchor
	var wall_fwd: Vector3 = bike.forward()
	var space := bike.get_world_3d().direct_space_state
	var wrq := PhysicsRayQueryParameters3D.create(
		wall_stop_pos + Vector3(0.0, 0.85, 0.0),
		wall_stop_pos + Vector3(0.0, 0.85, 0.0) + wall_fwd * 1.5
	)
	wrq.collision_mask = 1
	var whit := space.intersect_ray(wrq)
	var wall_clearance_m := -1.0
	if not whit.is_empty():
		wall_clearance_m = (wall_stop_pos + Vector3(0.0, 0.85, 0.0)).distance_to(whit["position"])
	var wall_not_inside_cottage: bool = not bike._is_indoor_point(wall_stop_pos)
	await _snap("l2_04_wall_collision")
	await _hold(KEY_S, 1.4)
	await _brake_stop()
	var wall_escape_dist: float = (bike.anchor as Vector3).distance_to(wall_stop_pos)

	# C3. Representative Low-Obstacle Collision (prefer dry-beach south_cove boulder with open reverse space)
	var rock_node: Node3D = null
	if app.worlds.sea_art_a02 != null:
		for sub in app.worlds.sea_art_a02.find_children("*south_cove*", "StaticBody3D", true, false):
			rock_node = sub as Node3D
			break
		if rock_node == null:
			for sub in app.worlds.sea_art_a02.find_children("*", "StaticBody3D", true, false):
				if (sub as Node3D).global_position.y > 0.55 and (sub as Node3D).global_position.y < 1.9:
					rock_node = sub as Node3D
					break
	var rock_tested := false
	var rock_blocked := false
	var rock_escaped := false
	var rock_name := ""
	var rock_clear_m := -1.0
	if rock_node != null:
		rock_tested = true
		rock_name = rock_node.name
		var rp: Vector3 = rock_node.global_position
		var start_r := Vector2(rp.x - 3.0, rp.z)
		await _place_bike_fixture(start_r, atan2(rp.x - start_r.x, rp.z - start_r.y))
		await _hold(KEY_W, 1.8)
		var rstop: Vector3 = bike.anchor
		rock_clear_m = Vector2(rstop.x - rp.x, rstop.z - rp.z).length()
		rock_blocked = rock_clear_m >= 0.55
		await _hold(KEY_S, 1.4)
		await _brake_stop()
		rock_escaped = (bike.anchor as Vector3).distance_to(rstop) >= 0.8

	# C4. Representative Outdoor NPC Encounter (prefer outdoor resident in Saltwind Street on layer 32)
	var npc_tested := false
	var npc_blocked := false
	var npc_escaped := false
	var npc_id := ""
	var npc_min_sep := -1.0
	if app.residents != null and not app.residents.actors.is_empty():
		for rid in app.residents.actors.keys():
			var act: Node3D = app.residents.actors[rid]
			if not is_instance_valid(act):
				continue
			if bike._is_indoor_point(act.global_position):
				continue
			npc_id = str(rid)
			npc_tested = true
			var np: Vector3 = act.global_position
			var nstart := Vector2(np.x, np.z + 2.8)
			await _place_bike_fixture(nstart, atan2(np.x - nstart.x, np.z - nstart.y))
			await _hold(KEY_W, 1.6)
			var nstop: Vector3 = bike.anchor
			npc_min_sep = Vector2(nstop.x - act.global_position.x, nstop.z - act.global_position.z).length()
			npc_blocked = npc_min_sep >= 0.65
			await _snap("l2_05_npc_collision")
			await _hold(KEY_S, 1.2)
			await _brake_stop()
			npc_escaped = (bike.anchor as Vector3).distance_to(nstop) >= 0.8
			break

	# Safe dismount at end of C
	await _tap(KEY_E)
	for _i in 5:
		await physics_frame

	report["sliceC_waterAndCollision"] = {
		"waterFixtureStart": "POSITION_FIXTURE_START dry beach (%.2f, %.2f, %.2f) facing +X waterline" % [water_start_pos.x, water_start_pos.y, water_start_pos.z],
		"waterMovedToShoreM": snapped(Vector2(water_stop_pos.x - water_start_pos.x, water_stop_pos.z - water_start_pos.z).length(), 0.02),
		"waterTriggered": water_triggered,
		"waterNotice": water_notice_seen,
		"waterStopPos": [snapped(water_stop_pos.x, 0.001), snapped(water_stop_pos.y, 0.001), snapped(water_stop_pos.z, 0.001)],
		"waterEscapePos": [snapped(water_escape_pos.x, 0.001), snapped(water_escape_pos.y, 0.001), snapped(water_escape_pos.z, 0.001)],
		"waterEscapeDistM": snapped(water_escape_dist, 0.02),
		"waterlineY": snapped(water_wl, 0.001),
		"waterStayedDry": water_dry,
		"waterEscaped": water_escaped,
		"wallFixtureStart": "POSITION_FIXTURE_START (1.5, -2.5) facing cottage east wall -X",
		"wallStopPos": [snapped(wall_stop_pos.x, 0.001), snapped(wall_stop_pos.y, 0.001), snapped(wall_stop_pos.z, 0.001)],
		"wallCenterToSurfaceM": snapped(wall_clearance_m, 0.001),
		"wallFrontBasketCleared": wall_clearance_m >= 0.68,
		"wallNotInsideCottage": wall_not_inside_cottage,
		"wallEscapeDistM": snapped(wall_escape_dist, 0.02),
		"lowObstacleTested": rock_tested,
		"lowObstacleName": rock_name,
		"lowObstacleCenterDistM": snapped(rock_clear_m, 0.02),
		"lowObstacleBlocked": rock_blocked,
		"lowObstacleEscaped": rock_escaped,
		"npcTested": npc_tested,
		"npcId": npc_id,
		"npcCenterSepM": snapped(npc_min_sep, 0.02),
		"npcBlocked": npc_blocked,
		"npcEscaped": npc_escaped,
		"pass": water_triggered and water_dry and water_escaped and wall_not_inside_cottage and wall_clearance_m >= 0.68 and wall_escape_dist >= 0.8 and (not rock_tested or (rock_blocked and rock_escaped)) and (not npc_tested or (npc_blocked and npc_escaped)),
	}

	report["pass"] = bool(report["sliceA_homeReturn"]["pass"]) and bool(report["sliceB_saveSafety"]["pass"]) and bool(report["sliceC_waterAndCollision"]["pass"])
	_write_json("l2_all_report.json", report)
	await app.request_game_exit()
	quit(0 if bool(report["pass"]) else 1)


func _run_l2_restore() -> void:
	await _tap(KEY_F9)
	await _pause(0.75)
	var b: Node3D = app.worlds.town.bicycle if app.worlds.town != null else null
	var sep := Vector2(pilot.global_position.x - b.anchor.x, pilot.global_position.z - b.anchor.z).length() if b != null else -1.0
	var ok: bool = b != null and (not pilot.bike_riding) and pilot.water_mode == pilot.WaterMode.LAND and sep >= 0.60 and sep <= 2.5
	_write_json("l2_restore_report.json", {
		"pass": ok,
		"bikePresent": b != null,
		"bikeRiding": pilot.bike_riding,
		"bikePos": [snapped(b.anchor.x, 0.001), snapped(b.anchor.y, 0.001), snapped(b.anchor.z, 0.001)] if b != null else [],
		"playerPos": [snapped(pilot.global_position.x, 0.001), snapped(pilot.global_position.y, 0.001), snapped(pilot.global_position.z, 0.001)],
		"playerBikeSepM": snapped(sep, 0.02),
	})
	await app.request_game_exit()
	quit(0 if ok else 1)


func _on_l2_perf_frame() -> void:
	var now := Time.get_ticks_usec()
	if _perf_active:
		if _perf_prev_us > 0:
			_perf_frames_ms.append(float(now - _perf_prev_us) / 1000.0)
		_perf_prev_us = now


func _run_l2_short_perf() -> void:
	await _capture_mouse()
	await _place_bike_fixture(Vector2(-25.8, -51.0), atan2(-26.7 + 25.8, -60.0 + 51.0))
	var pts := [
		Vector2(-26.7, -60.0), Vector2(-25.8, -69.0), Vector2(-25.6, -78.0),
		Vector2(-28.3, -88.0), Vector2(-33.0, -99.0), Vector2(-36.3, -109.0), Vector2(-37.7, -121.0),
	]
	_perf_frames_ms.clear()
	_perf_prev_us = 0
	var d0: float = bike.total_distance_ridden
	_perf_active = true
	process_frame.connect(_on_l2_perf_frame)
	for wp: Vector2 in pts:
		await _ride_controlled(wp, 1.85, 12.0, false)
	_perf_active = false
	process_frame.disconnect(_on_l2_perf_frame)
	var ordered := _perf_frames_ms.duplicate()
	ordered.sort()
	var total_ms := 0.0
	for v in _perf_frames_ms:
		total_ms += v
	var sec := total_ms / 1000.0
	var avg_fps := float(_perf_frames_ms.size()) / maxf(sec, 0.001)
	var p95 := _percentile(ordered, 0.95)
	var ok := avg_fps >= 45.0 and p95 <= 23.012
	_write_json("l2_short_perf_raw.json", {"framesMs": _perf_frames_ms})
	_write_json("l2_short_perf_summary.json", {
		"pass": ok,
		"fixtureStart": "POSITION_FIXTURE_START saltwind_commute (-25.8, -51.0)",
		"inputMethod": "NATIVE_INPUT_SCRIPTED_DRIVER",
		"benchmarkOverride": pilot.benchmark_override,
		"distanceRiddenM": snapped(bike.total_distance_ridden - d0, 0.1),
		"seconds": snapped(sec, 0.01),
		"frames": _perf_frames_ms.size(),
		"avgFps": snapped(avg_fps, 0.01),
		"p50Ms": snapped(_percentile(ordered, 0.50), 0.001),
		"p95Ms": snapped(p95, 0.001),
		"p99Ms": snapped(_percentile(ordered, 0.99), 0.001),
		"maxMs": snapped(ordered.back(), 0.001),
		"output": str(root.size),
		"scale": root.scaling_3d_scale,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)
