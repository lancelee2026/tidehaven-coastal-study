extends "../g22/route.gd"

## SEA-01-A & SEA-01-B · Single-Process Real Combined Ocean Gameplay Loop (L3 Integration QA).
## Reuses g22/route.gd native input & boat steering primitives with zero teleports, zero capsule shrink,
## zero forced octopus/clock writes, and 100% REAL player.camera captures (with live underwater_env).

var _shot_dir := ""
var _octo_log: Array = []

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _save_real_jpeg(filename: String) -> bool:
	var was_hud := false
	if app.hud_layer != null:
		was_hud = app.hud_layer.visible
		app.hud_layer.visible = false
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if app.hud_layer != null:
		app.hud_layer.visible = was_hud
	if img == null:
		return false
	return img.save_jpg(_shot_dir.path_join(filename), 0.88) == OK

func _swim_3d_native(target: Vector3, tol: float, max_sec: float) -> Dictionary:
	var t0 := Time.get_ticks_msec() / 1000.0
	var min_d := 9999.0
	var stuck := 0
	var last_p: Vector3 = pilot.global_position
	while (Time.get_ticks_msec() / 1000.0) - t0 < max_sec:
		var cur: Vector3 = pilot.global_position
		var dist := cur.distance_to(target)
		min_d = minf(min_d, dist)
		if dist <= tol:
			break
		var eye: Vector3 = cam.global_position
		var d: Vector3 = (target + Vector3(0.0, 0.66, 0.0) - eye).normalized()
		pilot.rotation.y = atan2(-d.x, -d.z)
		pilot.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
		pilot.head.rotation.x = pilot.pitch_rad
		var dy := target.y - cur.y
		_key(KEY_W, true)
		_key(KEY_CTRL, dy < -0.22)
		_key(KEY_SPACE, dy > 0.25)
		await physics_frame
		await process_frame
		if pilot.global_position.distance_to(last_p) < 0.004:
			stuck += 1
		else:
			stuck = 0
		last_p = pilot.global_position
		if stuck > 110:
			break
	_key(KEY_W, false)
	_key(KEY_CTRL, false)
	_key(KEY_SPACE, false)
	for _i in 5:
		await physics_frame
		await process_frame
	var fd: float = pilot.global_position.distance_to(target)
	return {
		"ok": fd <= tol + 0.25,
		"finalDist": snappedf(fd, 0.01),
		"minDist": snappedf(min_d, 0.01),
		"pos": [snappedf(pilot.global_position.x, 0.01), snappedf(pilot.global_position.y, 0.01), snappedf(pilot.global_position.z, 0.01)],
		"elapsedS": snappedf((Time.get_ticks_msec() / 1000.0) - t0, 0.02),
	}

func _sample_octo(tag: String) -> Dictionary:
	var sl = app.worlds.sea_life
	if sl == null:
		return {}
	var st: Dictionary = sl.get_status()
	var oct_dict: Dictionary = st.get("octopuses", {})
	var octs: Array = oct_dict.get("items", [])
	var entry := {"tag": tag, "tS": snappedf(Time.get_ticks_msec() / 1000.0, 0.1), "states": []}
	for o in octs:
		var p_arr: Array = o.get("pos", [0.0, 0.0, 0.0])
		var opos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		entry["states"].append({
			"id": o.get("id", ""),
			"state": o.get("state", ""),
			"statesVisited": o.get("statesVisited", []),
			"retreats": int(o.get("retreats", 0)),
			"returns": int(o.get("returns", 0)),
			"distToDiver": snappedf(pilot.global_position.distance_to(opos), 0.1),
		})
	_octo_log.append(entry)
	return entry

func _run() -> void:
	_shot_dir = _arg_val("--sea01-shots=", out_dir)
	DirAccess.make_dir_recursive_absolute(_shot_dir)

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	boat = app.worlds.town.boat
	for _i in 20:
		await process_frame
		await physics_frame
	if app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	await _capture_mouse()

	var sl = app.worlds.sea_life
	var rh = app.worlds.reef_habitat
	var dg = app.worlds.dive_experience
	var wi = app.worlds.wreck_interior
	var stream: Node = app.worlds.reef_water.g20_stream
	if boat == null or sl == null or rh == null or dg == null or wi == null or stream == null:
		_record("init_full_stack", false, {"error": "Missing one of boat/G25/G26/G27/G28/stream"})
		await _export_and_quit(false)
		return
	_record("init_full_stack", true, {
		"g25": app.worlds.g25_sea_life_enabled,
		"g26": app.worlds.g26_reef_habitat_enabled,
		"g27": app.worlds.g27_dive_experience_enabled,
		"g28": app.worlds.g28_wreck_interior_enabled,
		"boatId": boat.ID,
	})

	# === PHASE 1: Walk out of cottage into shallow reef ===
	var to_water := [
		Vector3(-6.49, 0, -1.15), Vector3(-6.52, 0, 2.6), Vector3(-6.61, 0, 4.05),
		Vector3(-0.6, 0, 3.65), Vector3(3.2, 0, 5.8), Vector3(8.5, 0, 8.2), Vector3(14.5, 0, 9.5),
	]
	var walked_to_shore := true
	for i in to_water.size():
		if i == 1 and not app.worlds.is_front_door_open():
			await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 22)
			await _tap(KEY_E)
		if not await _move_toward_xz(pilot, cam, to_water[i], 0.55, 10.0, false):
			walked_to_shore = false
			break
	_record("cottage_to_shore", walked_to_shore, {"pos": str(pilot.global_position), "waterMode": pilot.water_mode})
	if not walked_to_shore:
		await _export_and_quit(false)
		return

	# Dive into shallow reef & approach octopus_east_alcove (43.9, bed, 6.9) naturally
	await _hold(KEY_CTRL, 0.7)
	var octo_bed: float = stream.sample_world_height(42.0, 7.2)
	var leg_octo := await _swim_3d_native(Vector3(41.8, octo_bed + 1.05, 7.2), 1.35, 22.0)
	await _pause(0.8)
	_sample_octo("near_octopus_approach")
	# Wait up to 3.5s near octopus so it naturally alerts/retreats
	var t_alert := Time.get_ticks_msec() / 1000.0
	var octo_disturbed := false
	while (Time.get_ticks_msec() / 1000.0) - t_alert < 3.5:
		await _pause(0.4)
		var sample := _sample_octo("alert_watch")
		for o in sample.get("states", []):
			if o.get("id", "") == "octopus_east_alcove" and o.get("state", "") in ["alert", "retreating", "sheltered"]:
				octo_disturbed = true
		if octo_disturbed:
			break

	# Swim > 9 m away to reef_canyon_conch_01 for shallow reef coexistence shot + native E harvest + natural octopus return observation
	var conch := _find_forage("reef_canyon_conch_01")
	var conch_before := int(app.inventory.get_count("reef_conch"))
	var conch_pos: Vector3 = conch.pos if not conch.is_empty() else Vector3(33.5, -5.0, 12.5)
	var leg_conch := await _swim_3d_native(conch_pos + Vector3(0.0, 0.45, -1.15), 0.90, 18.0)
	await _aim_player_toward(pilot, cam, Vector3(39.0, conch_pos.y + 0.6, 10.0), 14)
	await _pause(0.5)
	var sl_st: Dictionary = sl.get_status()
	var rh_st: Dictionary = rh.get_status()
	await _save_real_jpeg("01-sea01-shallow-reef-coexistence.jpg")

	# Harvest shallow conch with native E
	if not conch.is_empty():
		await _aim_player_toward(pilot, cam, conch_pos + Vector3(0.0, 0.08, 0.0), 18)
		await _tap(KEY_E)
		await _pause(0.35)
	var conch_after := int(app.inventory.get_count("reef_conch"))
	_record("shallow_reef_coexistence_and_harvest", conch_after == conch_before + 1, {
		"conchBefore": conch_before, "conchAfter": conch_after,
		"g25Status": sl_st, "g26Status": rh_st,
		"legOcto": leg_octo, "legConch": leg_conch,
	})

	# Bounded natural observation of octopus full return (resting -> alert/retreating/sheltered -> returning -> resting)
	# Strictly zero forced state/clock writes; back away to X=33.0 (>11 m from octopus_east_alcove > returnDist 7.0 m!)
	await _swim_3d_native(Vector3(33.0, -2.5, 9.2), 1.0, 10.0)
	var t_ret := Time.get_ticks_msec() / 1000.0
	var octo_saw_sheltered := false
	var octo_saw_returning := false
	var octo_returned_resting := false
	while (Time.get_ticks_msec() / 1000.0) - t_ret < 14.0:
		await _pause(0.6)
		var sample := _sample_octo("return_watch")
		for o in sample.get("states", []):
			if o.get("id", "") == "octopus_east_alcove":
				var st_name: String = str(o.get("state", ""))
				var visited: Array = o.get("statesVisited", [])
				if st_name == "sheltered" or visited.has("sheltered"):
					octo_saw_sheltered = true
				if st_name == "returning" or visited.has("returning"):
					octo_saw_returning = true
				if st_name == "resting" and (int(o.get("returns", 0)) > 0 or octo_saw_returning):
					octo_returned_resting = true
		if octo_returned_resting:
			break
	_record("octopus_natural_return_observation", octo_returned_resting, {
		"disturbed": octo_disturbed,
		"sawSheltered": octo_saw_sheltered,
		"sawReturning": octo_saw_returning,
		"returnedToResting": octo_returned_resting,
		"samples": _octo_log.size(),
		"lastSample": _octo_log.back() if not _octo_log.is_empty() else {},
	})

	# === PHASE 2: Surface, return to beach/berth via proven G24 shore path, walk onto private dock, board boat ===
	var t_surf := Time.get_ticks_msec() / 1000.0
	_key(KEY_SPACE, true)
	while (Time.get_ticks_msec() / 1000.0) - t_surf < 8.0 and pilot.water_mode == pilot.WaterMode.SUBMERGED:
		await physics_frame
		await process_frame
	_key(KEY_SPACE, false)
	await _move_toward_xz(pilot, cam, Vector3(11.0, 0, 9.2), 0.9, 18.0, false)
	await _move_toward_xz(pilot, cam, Vector3(3.4, 0, 12.2), 0.9, 14.0, false)
	var dock_pts := [
		Vector3(1.5, 0, 9.8), Vector3(-1.4, 0, 8.5), Vector3(-4.2, 0, 6.4),
		Vector3(-4.9, 0, 4.1), Vector3(-0.5, 0, 3.6), Vector3(1.9, 0, 1.6),
		Vector3(3.05, 0, -2.5), Vector3(3.55, 0, -6.5), Vector3(4.85, 0, -8.35),
		Vector3(5.18, 0, -10.3), Vector3(5.18, 0, -17.7), Vector3(5.15, 0, -23.8),
		Vector3(6.1, 0, -23.8), Vector3(8.3, 0, -23.8), Vector3(13.9, 0, -23.8), Vector3(15.75, 0, -23.8),
	]
	var dock_ok := true
	for i in dock_pts.size():
		if not await _move_toward_xz(pilot, cam, dock_pts[i], 0.55 if i < 11 else 0.25, 10.0, false):
			dock_ok = false
			break
	await _aim_player_toward(pilot, cam, Vector3(boat.anchor.x, 0.65, boat.anchor.z), 24)
	await _tap(KEY_E)
	await _pause(0.3)
	var boat_id: String = str(boat.ID)
	var boat_hull_id_initial: int = boat.hull.get_instance_id() if boat.hull != null else 0
	var berth_anchor: Vector3 = boat.anchor
	_record("berth_board_boat", dock_ok and pilot.boat_riding, {
		"dockOk": dock_ok, "boatRiding": pilot.boat_riding, "boatId": boat_id,
		"hullInstanceId": boat_hull_id_initial, "berthAnchor": [snappedf(berth_anchor.x, 0.01), snappedf(berth_anchor.z, 0.01)],
	})
	if not pilot.boat_riding:
		await _export_and_quit(false)
		return

	# === PHASE 3: Sail boat natively to Wreck Bay (74.5, 54.5), stop & disembark ===
	var tile_start: Vector2i = stream.center
	var loads_start: int = stream.loads
	var rels_start: int = stream.releases
	await _hold(KEY_W, 2.7)
	await _pause(0.6)
	var s1 := await _sail_to(Vector2(29.0, -23.8), 1.2)
	var s2 := s1 and await _sail_to(Vector2(54.0, 14.0), 1.8)
	var s3 := s2 and await _sail_to(Vector2(74.2, 54.5), 2.0)
	await _pause(0.9)
	var wreck_bay_boat_anchor: Vector3 = boat.anchor
	var sail_dist_m := Vector2(berth_anchor.x, berth_anchor.z).distance_to(Vector2(wreck_bay_boat_anchor.x, wreck_bay_boat_anchor.z))
	await _aim_player_toward(pilot, cam, boat.anchor + boat.forward() * 6.0 + Vector3(0, -0.5, 0), 16)
	await _save_real_jpeg("02-sea01-boat-wreck-bay.jpg")
	await _tap(KEY_E)
	await _pause(0.4)
	_record("sail_to_wreck_bay_and_disembark", s3 and (not pilot.boat_riding) and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM, {
		"s1": s1, "s2": s2, "s3": s3,
		"boatAnchorAtWreckBay": [snappedf(wreck_bay_boat_anchor.x, 0.01), snappedf(wreck_bay_boat_anchor.z, 0.01)],
		"sailDisplacementM": snappedf(sail_dist_m, 0.1),
		"tileStart": str(tile_start), "tileAtWreckBay": str(stream.center),
		"tileLoadsDelta": stream.loads - loads_start, "tileReleasesDelta": stream.releases - rels_start,
		"waterMode": pilot.water_mode,
	})
	if pilot.boat_riding:
		await _export_and_quit(false)
		return

	# === PHASE 4: Dive to Wreck -> Discover -> Enter Stern Breach -> Observe & J Journal -> Scuba N -> Exit Starboard Breach -> Harvest Scallop ===
	var approach_pt: Vector3 = wi.hold_to_world(Vector3(3.4, 1.4, -2.5))
	var leg_w_app := await _swim_3d_native(approach_pt, 1.1, 24.0)
	var leg_w_in1 := await _swim_3d_native(wi.hold_to_world(Vector3(2.25, 0.68, 0.0)), 0.70, 12.0)
	var leg_w_in2 := await _swim_3d_native(wi.hold_to_world(Vector3(1.10, 0.68, 0.02)), 0.60, 10.0)
	var leg_w_obs := await _swim_3d_native(wi.hold_to_world(Vector3(-0.45, 0.62, 0.08)), 0.55, 10.0)
	await _aim_player_toward(pilot, cam, wi.hold_to_world(Vector3(-1.60, 0.72, 0.68)), 16)
	await _pause(0.4)
	await _tap(KEY_E)
	await _pause(0.3)

	# Open J Dive Journal natively, verify both discovery & non-persistent clue, close J
	await _tap(KEY_J)
	await _pause(0.3)
	var journal_open: bool = is_instance_valid(app.life_ui.journal_panel) and app.life_ui.journal_panel.visible
	var jdata: Dictionary = app.dive_journal()
	var j_sites: Array = jdata.get("sites", [])
	await _tap(KEY_J)
	await _pause(0.25)
	await _capture_mouse()

	# Toggle N Scuba mode inside aft hold -> wait for 1 real breath bubble surge -> capture Shot 3 -> toggle N back to freedive
	var breaths_before := int(dg.get_status().get("breathsSynced", 0))
	await _tap(KEY_N)
	var scuba_on: bool = app.audio_env.scuba_gear_mode
	var peak_bubbles := 0
	var t_scuba := Time.get_ticks_msec() / 1000.0
	var shot3_done := false
	await _aim_player_toward(pilot, cam, wi.hold_to_world(Vector3(-1.45, 1.30, 0.50)), 14)
	while (Time.get_ticks_msec() / 1000.0) - t_scuba < 7.5:
		await process_frame
		var ab := int(dg.get_status().get("activeBubbles", 0))
		if ab > peak_bubbles:
			peak_bubbles = ab
		if (not shot3_done) and ab >= 25:
			await _save_real_jpeg("03-sea01-wreck-interior-scuba.jpg")
			shot3_done = true
		if shot3_done and ((Time.get_ticks_msec() / 1000.0) - t_scuba) > 1.8:
			break
	if not shot3_done:
		await _save_real_jpeg("03-sea01-wreck-interior-scuba.jpg")
	var breaths_after := int(dg.get_status().get("breathsSynced", 0))
	await _tap(KEY_N)
	var scuba_off_back: bool = not app.audio_env.scuba_gear_mode

	# Exit reversibly through wide starboard breach & verify exterior does NOT false-trigger clue
	var leg_w_ex1 := await _swim_3d_native(wi.hold_to_world(Vector3(0.75, 0.72, -0.35)), 0.60, 10.0)
	var leg_w_ex2 := await _swim_3d_native(wi.hold_to_world(Vector3(0.95, 0.90, -4.4)), 0.80, 12.0)
	var outside_no_clue: bool = (not wi.player_inside_hold) and (wi.inspect_clue_if_near(cam.global_position) == "")

	# Harvest existing wreck scallop (reef_coast_s2_0_wreck_scallop at (68.0, -26.20, 51.5))
	var sc_before := int(app.inventory.get_count("reef_scallop"))
	var sc_pos := Vector3(68.0, -26.20, 51.5)
	var leg_sc := await _swim_3d_native(sc_pos + Vector3(0.0, 0.35, 1.25), 0.85, 14.0)
	await _aim_player_toward(pilot, cam, sc_pos + Vector3(0.0, 0.06, 0.0), 16)
	await _tap(KEY_E)
	await _pause(0.35)
	var sc_after := int(app.inventory.get_count("reef_scallop"))

	var wreck_loop_ok: bool = (
		leg_w_in2.ok and leg_w_obs.ok and wi.entered_hold_ever and wi.clue_observed
		and app.residents.story.facts.has("arrive:coast_wreck_point_reyes")
		and journal_open and j_sites.has("沉木湾的旧船") and j_sites.has(wi.JOURNAL_NOTE)
		and scuba_on and (breaths_after > breaths_before) and peak_bubbles >= 25 and scuba_off_back
		and leg_w_ex2.ok and outside_no_clue and (sc_after == sc_before + 1)
	)
	_record("wreck_interior_scuba_and_harvest", wreck_loop_ok, {
		"approach": leg_w_app, "sternIn": leg_w_in2, "obs": leg_w_obs,
		"discoveryRecorded": app.residents.story.facts.has("arrive:coast_wreck_point_reyes"),
		"clueObserved": wi.clue_observed, "journalOpened": journal_open, "journalSites": j_sites,
		"scubaOn": scuba_on, "breathsDelta": breaths_after - breaths_before, "peakBubbles": peak_bubbles, "scubaOffBack": scuba_off_back,
		"starboardExit": leg_w_ex2, "outsideNoClueInterference": outside_no_clue,
		"scallopBefore": sc_before, "scallopAfter": sc_after,
	})

	# === PHASE 5: Surface -> Swim back to SAME boat -> Re-board -> Sail back to private berth -> Disembark -> F5 Save ===
	var t_rise := Time.get_ticks_msec() / 1000.0
	_key(KEY_SPACE, true)
	while (Time.get_ticks_msec() / 1000.0) - t_rise < 16.0 and pilot.water_mode == pilot.WaterMode.SUBMERGED:
		await physics_frame
		await process_frame
	_key(KEY_SPACE, false)
	await _pause(0.5)
	var bubbles_at_surface := int(dg.get_status().get("activeBubbles", -1))

	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0, 0))
	var swim_to_boat := await _move_toward_xz(pilot, cam, gunwale, 0.55, 24.0, false)
	var target_board := Vector3(boat.anchor.x, app.worlds.reef_water.waterline() + 0.45, boat.anchor.z)
	await _aim_player_toward(pilot, cam, target_board, 20)
	await _tap(KEY_E)
	await _pause(0.4)
	var same_boat_ok: bool = pilot.boat_riding and str(boat.ID) == boat_id and boat.anchor.distance_to(wreck_bay_boat_anchor) < 1.0
	var boat_hull_id_reboard: int = boat.hull.get_instance_id() if boat.hull != null else 0
	await _save_real_jpeg("04-sea01-return-same-boat.jpg")
	_record("surface_and_reboard_same_boat", same_boat_ok and bubbles_at_surface == 0, {
		"swimToBoat": swim_to_boat, "bubblesAtSurface": bubbles_at_surface,
		"boatRiding": pilot.boat_riding, "boatId": str(boat.ID),
		"hullIdInitial": boat_hull_id_initial, "hullIdReboard": boat_hull_id_reboard,
		"sameHullInstance": boat_hull_id_reboard == boat_hull_id_initial,
		"boatAnchorDriftM": snappedf(boat.anchor.distance_to(wreck_bay_boat_anchor), 0.02),
	})
	if not pilot.boat_riding:
		await _export_and_quit(false)
		return

	# Sail back to private berth & disembark onto dock
	var r1 := await _sail_to(Vector2(52.0, 10.5), 1.8)
	var r2 := r1 and await _sail_to(Vector2(32.3, -22.4), 1.2)
	var r3 := r2 and await _sail_to(Vector2(29.4, -23.8), 0.8)
	var aligned := r3 and await _align(boat.berth_yaw, 12.0)
	var rev_in := aligned and await _sail_to(Vector2(boat.berth.x + 0.75, boat.berth.z), 0.55, true)
	await _pause(0.9)
	await _tap(KEY_E)
	await _pause(0.5)
	var returned_dock_ok: bool = rev_in and (not pilot.boat_riding) and pilot.water_mode == pilot.WaterMode.LAND
	var wreck_suspended_at_dock: bool = not wi.active_visuals
	_record("return_to_berth_and_disembark", returned_dock_ok and wreck_suspended_at_dock, {
		"r1": r1, "r2": r2, "r3": r3, "aligned": aligned, "revIn": rev_in,
		"boatRiding": pilot.boat_riding, "waterMode": pilot.water_mode,
		"finalBoatAnchor": [snappedf(boat.anchor.x, 0.01), snappedf(boat.anchor.z, 0.01)],
		"wreckSuspendedAtDock": wreck_suspended_at_dock,
		"bubblesAtDock": int(dg.get_status().get("activeBubbles", -1)),
	})

	# Native F5 save (consumed by Grocery UI trade slice AND SEA-01-D cross-process F9!)
	await _tap(KEY_F5)
	await _pause(0.4)
	var save_exists := FileAccess.file_exists(app.session_path)
	_record("native_f5_save", save_exists, {"sessionPath": app.session_path, "conch": app.inventory.get_count("reef_conch"), "scallop": app.inventory.get_count("reef_scallop")})

	var all_ok: bool = (
		checks.get("init_full_stack", {}).get("ok", false)
		and checks.get("cottage_to_shore", {}).get("ok", false)
		and checks.get("shallow_reef_coexistence_and_harvest", {}).get("ok", false)
		and checks.get("berth_board_boat", {}).get("ok", false)
		and checks.get("sail_to_wreck_bay_and_disembark", {}).get("ok", false)
		and checks.get("wreck_interior_scuba_and_harvest", {}).get("ok", false)
		and checks.get("surface_and_reboard_same_boat", {}).get("ok", false)
		and checks.get("return_to_berth_and_disembark", {}).get("ok", false)
		and checks.get("native_f5_save", {}).get("ok", false)
	)
	await _export_and_quit(all_ok)

func _export_and_quit(passed: bool) -> void:
	_write_json("sea01-ocean-loop.json", {
		"stage": "SEA-01",
		"gate": "SEA-01-A+B",
		"singleContinuousProcess": true,
		"startFixture": "NONE (native cottage spawn)",
		"camera": "REAL_PLAYER_CAMERA_ONLY",
		"pass": passed,
		"checks": checks,
		"octopusLog": _octo_log,
	})
	print("SEA01_OCEAN_LOOP_JSON=" + JSON.stringify({"pass": passed, "checksPassed": checks.keys().filter(func(k): return checks[k].get("ok", false)).size(), "checksTotal": checks.size()}))
	if app != null and app.worlds != null:
		if app.worlds.wreck_interior != null: app.worlds.wreck_interior.stop_for_exit()
		if app.worlds.dive_experience != null: app.worlds.dive_experience.stop_for_exit()
		if app.worlds.reef_habitat != null: app.worlds.reef_habitat.stop_for_exit()
		if app.worlds.sea_life != null: app.worlds.sea_life.stop_for_exit()
		if app.worlds.coast_life != null: app.worlds.coast_life.stop_for_exit()
	await app.request_game_exit()
