extends "../g20/qa.gd"
## TE-G24-COAST-LIFE Independent QA: Native functional verification for COAST-01, COAST-02, COAST-03, COAST-04.
## Uses real Godot keyboard/mouse input injection (g20/qa.gd damped aim).

func _run() -> void:
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	if not app.worlds.g24_coast_life_enabled or app.worlds.coast_life == null:
		push_error("G24 coast_life not enabled")
		quit(2)
		return

	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var cl = wl.coast_life
	var ae = app.audio_env

	app._dismiss_intro("skipped")
	await _wait_frames(20)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	var report := {
		"stage": "TE-G24-COAST-LIFE",
		"role": "independentQA",
		"input": "native Godot keyboard/mouse event injection (g20/qa.gd damped aim)",
		"renderer": RenderingServer.get_current_rendering_method(),
		"output": str(root.size),
		"quality": app.lighting.quality_tier,
		"scale": root.scaling_3d_scale,
		"coast01": {},
		"coast02": {},
		"coast03": {},
		"coast04": {},
		"routeSteps": [],
	}

	# --- 1. COAST-01: Audit all 7 shore rocks & 13 grass tufts grounding + collisions ---
	var rocks_audit := []
	var max_rock_gap := 0.0
	var rock_col_count := 0
	for child in cl.shore_root.get_children():
		if child is MeshInstance3D and child.name.begins_with("G24Rock_"):
			var mi := child as MeshInstance3D
			var aabb := mi.mesh.get_aabb()
			var min_y := INF
			for cx in [aabb.position.x, aabb.end.x]:
				for cy in [aabb.position.y, aabb.end.y]:
					for cz in [aabb.position.z, aabb.end.z]:
						var wp: Vector3 = mi.transform * Vector3(cx, cy, cz)
						min_y = minf(min_y, wp.y)
			var gy: float = wl.sample_bed_height(mi.global_position.x, mi.global_position.z)
			var gap := min_y - gy
			max_rock_gap = maxf(max_rock_gap, gap)
			rocks_audit.append({
				"name": mi.name,
				"pos": [snappedf(mi.global_position.x, 0.01), snappedf(mi.global_position.y, 0.01), snappedf(mi.global_position.z, 0.01)],
				"groundY": snappedf(gy, 0.01),
				"aabbMinY": snappedf(min_y, 0.01),
				"bottomMinusGroundM": snappedf(gap, 0.01),
			})
		elif child is StaticBody3D and child.name.begins_with("Col_"):
			rock_col_count += 1

	var grass_audit := []
	var max_grass_gap := 0.0
	for child in cl.shore_root.get_children():
		if child is Node3D and child.name.begins_with("G24Grass_"):
			var gy: float = wl.sample_bed_height(child.global_position.x, child.global_position.z)
			var gap: float = child.global_position.y - gy
			max_grass_gap = maxf(max_grass_gap, gap)
			grass_audit.append({"name": child.name, "groundY": snappedf(gy, 0.01), "y": snappedf(child.global_position.y, 0.01), "deltaM": snappedf(gap, 0.01)})

	report.coast01["rocksCount"] = rocks_audit.size()
	report.coast01["rockCollisionsCount"] = rock_col_count
	report.coast01["maxRockBottomAboveGroundM"] = snappedf(max_rock_gap, 0.001)
	report.coast01["rocksAudit"] = rocks_audit
	report.coast01["grassCount"] = grass_audit.size()
	report.coast01["maxGrassAboveGroundM"] = snappedf(max_grass_gap, 0.001)

	# --- 2. COAST-03: Indoor audio states (closed door & closed window -> open sea window -> close sea window) ---
	# Ensure front door is closed first
	if wl.is_front_door_open():
		await _walk_pts(pilot, cam, [Vector3(-6.51, 2.68, -1.15)], 0.35, "close_door_setup", report)
		await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
		await _tap(KEY_E)
		await _wait_frames(10)
	await _pause(1.2)
	report.coast03["audioIndoorClosed"] = _audio_snapshot(ae, cl, pilot)

	# Walk to sea window and open it with E
	await _walk_pts(pilot, cam, [Vector3(-1.65, 2.68, -2.15)], 0.55, "to_sea_window", report)
	await _aim_player_toward(pilot, cam, Vector3(-0.35, 4.10, -2.52), 16)
	await _tap(KEY_E)
	await _pause(1.2)
	report.coast03["audioIndoorSeaWindowOpen"] = _audio_snapshot(ae, cl, pilot)
	# Close sea window back
	await _tap(KEY_E)
	await _wait_frames(10)

	# --- 3. COAST-01: Native walk out front door -> porch -> steps -> foraging cove ---
	var walk_ok := true
	walk_ok = walk_ok and await _walk_pts(pilot, cam, [Vector3(-6.51, 2.68, -1.15)], 0.38, "to_front_door", report)
	if not wl.is_front_door_open():
		await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
		await _tap(KEY_E)
		await _wait_frames(10)
	walk_ok = walk_ok and await _walk_pts(pilot, cam, [
		Vector3(-6.51, 2.68, 1.55),
		Vector3(-6.55, 2.42, 4.15),
		Vector3(-4.2, 1.95, 6.4),
		Vector3(-1.2, 1.15, 8.8),
	], 0.50, "cottage_to_cove", report)

	# Count all 12 cove forage spots & perform a real E pickup on cove_glass_01 (-0.30, 10.60) or cove_scallop_02 (1.65, 10.90)
	var cove_spots := []
	var target_spot: Dictionary = {}
	for rec in app.foraging.forage_nodes:
		var rid := str(rec.get("id", ""))
		if rid.begins_with("cove_"):
			cove_spots.append(rid)
			if rid == "cove_scallop_02":
				target_spot = rec
	if target_spot.is_empty() and not app.foraging.forage_nodes.is_empty():
		for rec in app.foraging.forage_nodes:
			if str(rec.get("id", "")).begins_with("cove_"):
				target_spot = rec
				break

	var pickup_ok := false
	var pickup_info := {"coveSpotsCount": cove_spots.size()}
	if not target_spot.is_empty():
		var spos: Vector3 = target_spot.node.global_position
		var item_id := str(target_spot.get("item_id", ""))
		var inv_before_val: int = app.inventory.get_total_shell_value()
		var inv_before_cnt: int = app.inventory.get_count(item_id)
		# Walk near target spot
		var approach := Vector3(spos.x - 0.65, spos.y, spos.z - 0.65)
		await _walk_pts(pilot, cam, [approach], 0.65, "approach_forage_pickup", report)
		await _aim_player_toward(pilot, cam, spos, 20)
		await _wait_frames(6)
		await _tap(KEY_E)
		await _wait_frames(12)
		var inv_after_val: int = app.inventory.get_total_shell_value()
		var inv_after_cnt: int = app.inventory.get_count(item_id)
		pickup_ok = (inv_after_cnt == inv_before_cnt + 1) and (inv_after_val > inv_before_val)
		pickup_info.merge({
			"targetId": str(target_spot.get("id", "")),
			"itemId": item_id,
			"countBefore": inv_before_cnt,
			"countAfter": inv_after_cnt,
			"shellValueBefore": inv_before_val,
			"shellValueAfter": inv_after_val,
			"pickupOk": pickup_ok,
		})
	report.coast01["foragingPickup"] = pickup_info

	# --- 4. COAST-02 & COAST-03: Outdoor audio, 8s soaring wing/clearance audit, perched gull photo + flush + full return & landing ---
	await _walk_pts(pilot, cam, [Vector3(1.5, 0.55, 10.2)], 0.55, "cove_observe_spot", report)
	await _aim_player_toward(pilot, cam, Vector3(6.0, 1.5, 16.5), 18)
	await _pause(0.8)
	# Capture normal player-height view of cove surf + perched gull + soaring gulls
	root.get_texture().get_image().save_jpg(out_dir.path_join("02-cove-player-view-gull.jpg"), 0.88)
	report.coast03["audioOutdoorCove"] = _audio_snapshot(ae, cl, pilot)

	# Sample 4 soaring gulls for 8.0s to verify flapping + gliding wing articulation and clearances
	var min_ground_clear := INF
	var min_roof_clear := INF
	var min_cam_dist := INF
	var wing_l_in_min := INF
	var wing_l_in_max := -INF
	var wing_l_out_min := INF
	var wing_l_out_max := -INF
	var soar_start_pos := {}
	var soar_max_disp := 0.0
	for b in cl.soaring_birds:
		soar_start_pos[b.id] = b.node.global_position
	for _s in 40:
		await _pause(0.2)
		for b in cl.soaring_birds:
			var p: Vector3 = b.node.global_position
			var gy: float = maxf(cl.WATERLINE_Y, wl.sample_bed_height(p.x, p.z))
			min_ground_clear = minf(min_ground_clear, p.y - gy)
			if p.x > -14.5 and p.x < 2.0 and p.z > -9.5 and p.z < 3.0:
				min_roof_clear = minf(min_roof_clear, p.y - 6.4)
			min_cam_dist = minf(min_cam_dist, p.distance_to(cam.global_position))
			soar_max_disp = maxf(soar_max_disp, p.distance_to(soar_start_pos[b.id]))
			if b.rig.l_in != null:
				wing_l_in_min = minf(wing_l_in_min, b.rig.l_in.rotation.z)
				wing_l_in_max = maxf(wing_l_in_max, b.rig.l_in.rotation.z)
			if b.rig.l_out != null:
				wing_l_out_min = minf(wing_l_out_min, b.rig.l_out.rotation.z)
				wing_l_out_max = maxf(wing_l_out_max, b.rig.l_out.rotation.z)

	report.coast02["soaringAudit"] = {
		"count": cl.soaring_birds.size(),
		"maxDisplacementM": snappedf(soar_max_disp, 0.01),
		"minGroundClearanceM": snappedf(min_ground_clear, 0.01),
		"minRoofClearanceM": "not_over_roof" if min_roof_clear == INF else snappedf(min_roof_clear, 0.01),
		"minCameraDistM": snappedf(min_cam_dist, 0.01),
		"wingInnerRollRangeRad": [snappedf(wing_l_in_min, 0.001), snappedf(wing_l_in_max, 0.001)],
		"wingOuterRollRangeRad": [snappedf(wing_l_out_min, 0.001), snappedf(wing_l_out_max, 0.001)],
		"wingArticulated": (wing_l_in_max - wing_l_in_min) > 0.45,
		"gullCallsPlayedSoFar": cl.gull_calls_played,
	}

	# Perched gull: verify perched -> approach (<5.5m) -> fleeing -> retreat (>12m) -> returning -> perched (landed)
	var perch_trace := []
	var saw_perched_init := false
	var saw_fleeing := false
	var saw_returning := false
	var saw_landed := false
	var pb_ref = cl.perched_birds[0] if not cl.perched_birds.is_empty() else null
	if pb_ref != null:
		saw_perched_init = (pb_ref.state == "perched")
		perch_trace.append({"phase": "init", "state": pb_ref.state, "y": snappedf(pb_ref.node.global_position.y, 0.02)})
		# Walk near rock to trigger flush
		await _walk_pts(pilot, cam, [Vector3(3.8, 0.25, 13.5), Vector3(4.5, 0.25, 14.6)], 0.65, "flush_perched_gull", report)
		await _pause(0.6)
		if pb_ref.state == "fleeing":
			saw_fleeing = true
		perch_trace.append({"phase": "after_approach", "state": pb_ref.state, "y": snappedf(pb_ref.node.global_position.y, 0.02)})
		# Retreat >12m away from perch (5.6, 16.4) back up to (-1.5, 6.5) -> dist ~12.2m, go to (-4.2, 6.4) -> dist ~14.0m
		await _walk_pts(pilot, cam, [Vector3(1.5, 0.58, 10.0), Vector3(-1.4, 1.44, 8.5), Vector3(-4.2, 2.37, 6.4)], 0.60, "retreat_for_gull_return", report)
		# Wait up to 16s for fleeing -> returning -> perched
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 16500:
			await _pause(0.4)
			var st := str(pb_ref.state)
			if st == "returning" and not saw_returning:
				saw_returning = true
				perch_trace.append({"phase": "returning", "elapsedS": snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1), "y": snappedf(pb_ref.node.global_position.y, 0.02)})
			elif st == "perched" and saw_returning:
				saw_landed = true
				var err: float = pb_ref.node.global_position.distance_to(pb_ref.perch_pos)
				perch_trace.append({"phase": "landed", "elapsedS": snappedf((Time.get_ticks_msec() - t0) / 1000.0, 0.1), "landingErrorM": snappedf(err, 0.001)})
				break
	report.coast02["perchedLifecycle"] = {
		"perchedInit": saw_perched_init,
		"flushed": saw_fleeing,
		"returned": saw_returning,
		"landedBack": saw_landed,
		"trace": perch_trace,
	}

	# --- 5. COAST-03: Weather (day -> overcast -> night rain -> day) & Pause/Resume ---
	await _walk_pts(pilot, cam, [Vector3(-1.2, 1.5, 8.8), Vector3(1.4, 0.6, 10.0)], 0.55, "return_cove_weather", report)
	await _aim_player_toward(pilot, cam, Vector3(8.5, 1.0, 17.0), 16)
	var day_y0: float = cl.soaring_birds[0].node.global_position.y
	await _tap(KEY_R) # overcast
	await _pause(1.0)
	var st_overcast: Dictionary = cl.get_status()
	var audio_overcast := _audio_snapshot(ae, cl, pilot)
	await _tap(KEY_R) # night rainstorm
	await _pause(1.2)
	var st_night: Dictionary = cl.get_status()
	var audio_night := _audio_snapshot(ae, cl, pilot)
	root.get_texture().get_image().save_jpg(out_dir.path_join("03-cove-rain-night-qa.jpg"), 0.88)
	await _tap(KEY_R) # back to day
	await _pause(1.0)
	var st_day_back: Dictionary = cl.get_status()

	report.coast02["weatherBudget"] = {
		"overcastWeather": st_overcast.get("weather"),
		"overcastBirdsVisible": st_overcast.get("seabirdsVisible"),
		"nightWeather": st_night.get("weather"),
		"nightBirdsVisible": st_night.get("seabirdsVisible"),
		"nightGullAudioPlaying": st_night.get("gullAudioPlaying"),
		"dayResumedBirdsVisible": st_day_back.get("seabirdsVisible"),
		"ok": st_overcast.get("seabirdsVisible") == 5 and st_night.get("seabirdsVisible") == 0 and not st_night.get("gullAudioPlaying", true) and st_day_back.get("seabirdsVisible") == 5,
	}
	report.coast03["audioOvercast"] = audio_overcast
	report.coast03["audioRainNight"] = audio_night

	# Pause / resume check (Esc)
	await _tap(KEY_ESCAPE)
	await _wait_frames(10)
	var pause_check := {
		"clPaused": cl.paused,
		"gullStreamPaused": cl.gull_audio_player.stream_paused if cl.gull_audio_player != null else null,
		"swellStreamPaused": cl.swell_audio_player.stream_paused if cl.swell_audio_player != null else null,
	}
	await _tap(KEY_ESCAPE)
	await _wait_frames(10)
	pilot.set_mouse_capture(true)
	await _wait_frames(4)
	pause_check["resumedClPaused"] = cl.paused
	pause_check["resumedSwellStreamPaused"] = cl.swell_audio_player.stream_paused if cl.swell_audio_player != null else null
	pause_check["ok"] = pause_check.clPaused and pause_check.swellStreamPaused and not pause_check.resumedClPaused and not pause_check.resumedSwellStreamPaused
	report.coast02["pauseBudget"] = pause_check

	# --- 6. COAST-01/04: Walk from cove up to legitimate coast_walk -> east_wharf berth ---
	print("QA_STEP walk_to_wharf")
	walk_ok = walk_ok and await _walk_pts(pilot, cam, [
		Vector3(-1.4, 1.44, 8.5),
		Vector3(-4.2, 2.37, 6.4),
		Vector3(-5.95, 2.42, 4.12),
		Vector3(-4.9, 2.52, 4.1),
		Vector3(-0.5, 2.57, 3.6),
		Vector3(1.9, 2.54, 1.6),
		Vector3(3.05, 2.65, -2.5),
		Vector3(3.55, 2.95, -6.5),
		Vector3(4.85, 3.25, -8.35),
		Vector3(5.18, 3.25, -10.3),
		Vector3(5.18, 3.25, -16.5),
		Vector3(5.18, 3.01, -19.35),
		Vector3(5.0, 3.02, -23.8),
		Vector3(6.54, 3.026, -23.8),
		Vector3(13.9, 0.226, -23.8),
		Vector3(15.75, 0.226, -23.8),
	], 0.45, "cove_to_wharf_berth", report)
	print("QA_STEP at_wharf pos=", pilot.global_position)

	# --- 7. COAST-04: Boat boarding, short drive, return to berth, disembark, waterline capture ---
	var boat = wl.town.boat if wl.town != null else null
	var boat_ok := false
	var boat_info := {"mounted": boat != null}
	if boat != null:
		var berth_pos: Vector3 = boat.anchor
		await _aim_player_toward(pilot, cam, Vector3(boat.anchor.x, 0.65, boat.anchor.z), 24)
		await _tap(KEY_E) # board
		await _pause(0.6)
		var boarded: bool = pilot.boat_riding
		print("QA_STEP boat_boarded=", boarded, " pos=", boat.anchor)
		# Drive out short range (~12m)
		_key(KEY_W, true)
		await _pause(4.2)
		_key(KEY_W, false)
		await _pause(0.8)
		var out_pos: Vector3 = boat.anchor
		var drive_dist := Vector2(out_pos.x - berth_pos.x, out_pos.z - berth_pos.z).length()
		# Look slightly down/forward across hull & waterline for photo
		await _aim_player_toward(pilot, cam, out_pos + Vector3(3.0, -0.8, 0.0), 14)
		await _wait_frames(8)
		root.get_texture().get_image().save_jpg(out_dir.path_join("04-boat-waterline-coast.jpg"), 0.88)
		# Reverse back to berth (S key)
		_key(KEY_S, true)
		var t_rev := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t_rev < 9000:
			await physics_frame
			var bp: Vector3 = boat.anchor
			if bp.x <= boat.berth.x + 0.65:
				break
		_key(KEY_S, false)
		await _pause(0.8)
		var back_pos: Vector3 = boat.anchor
		var back_err := Vector2(back_pos.x - berth_pos.x, back_pos.z - berth_pos.z).length()
		await _tap(KEY_E) # disembark
		await _pause(0.6)
		var disembarked: bool = not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.LAND
		print("QA_STEP boat_disembarked=", disembarked, " driveDist=", drive_dist, " backErr=", back_err)
		boat_ok = boarded and drive_dist > 5.0 and disembarked and back_err < 3.5
		boat_info.merge({
			"boarded": boarded,
			"driveDistM": snappedf(drive_dist, 0.01),
			"returnBerthErrM": snappedf(back_err, 0.01),
			"disembarked": disembarked,
			"ok": boat_ok,
		})
	report.coast04["boatCycle"] = boat_info

	# --- 8. Return to cottage + Native F5 Save & F9 Reload + Zero G24 Save Pollution ---
	walk_ok = walk_ok and await _walk_pts(pilot, cam, [
		Vector3(6.54, 3.026, -23.8),
		Vector3(5.0, 3.02, -23.8),
		Vector3(5.18, 3.01, -19.35),
		Vector3(5.18, 3.25, -16.5),
		Vector3(5.18, 3.25, -10.3),
		Vector3(4.85, 3.25, -8.35),
		Vector3(3.55, 2.95, -6.5),
		Vector3(3.05, 2.65, -2.5),
		Vector3(1.9, 2.54, 1.6),
		Vector3(-0.5, 2.57, 3.6),
		Vector3(-4.9, 2.52, 4.1),
		Vector3(-6.45, 2.42, 4.12),
		Vector3(-6.51, 2.68, 1.55),
		Vector3(-6.51, 2.68, -1.2),
	], 0.60, "wharf_return_cottage", report)

	# Native F5 save
	await _tap(KEY_F5)
	await _pause(0.6)
	var save_txt := FileAccess.get_file_as_string(app.session_path)
	var save_data = JSON.parse_string(save_txt)
	var save_clean := false
	var save_keys_found := []
	if save_data is Dictionary:
		for k in ["coastLife", "seabirds", "g24", "g24CoastLife", "shoreAccents", "g24_surf_enabled"]:
			if save_data.has(k) or save_txt.find(k) != -1:
				save_keys_found.append(k)
		save_clean = save_keys_found.is_empty() and str(save_data.get("townLayout", "")) == "g23-r01-v1"
	# Native F9 reload
	await _tap(KEY_F9)
	await _pause(1.0)
	var post_f9_shell_val: int = app.inventory.get_total_shell_value()
	var post_f9_birds: int = cl.get_status().get("seabirdsMounted", 0)
	report.coast04["nativeF5F9"] = {
		"saveExists": not save_txt.is_empty(),
		"townLayout": save_data.get("townLayout", "") if save_data is Dictionary else "",
		"g24PollutionKeys": save_keys_found,
		"noG24Pollution": save_clean,
		"shellValueAfterF9": post_f9_shell_val,
		"seabirdsAfterF9": post_f9_birds,
		"ok": save_clean and post_f9_birds == 5 and (not pickup_ok or post_f9_shell_val == pickup_info.get("shellValueAfter", -1)),
	}
	print("QA_STEP f5_f9_done clean=", save_clean)

	# --- 9. COAST-03: Diving / Underwater audio verification ---
	await _walk_pts(pilot, cam, [
		Vector3(-6.51, 2.68, 1.55),
		Vector3(-6.55, 2.42, 4.15),
		Vector3(-4.2, 1.95, 6.4),
		Vector3(-1.2, 1.15, 8.8),
		Vector3(3.0, 0.4, 9.5),
		Vector3(10.0, -0.2, 9.5),
		Vector3(17.5, -0.6, 9.5),
	], 1.4, "walk_to_dive_audio", report)
	_key(KEY_CTRL, true)
	var t_dive := Time.get_ticks_msec()
	var peak_water_mix := 0.0
	while Time.get_ticks_msec() - t_dive < 4500:
		await physics_frame
		peak_water_mix = maxf(peak_water_mix, float(cl._last_water_mix))
		if float(cl._last_water_mix) >= 0.95 and Time.get_ticks_msec() - t_dive > 1500:
			break
	await _pause(2.0)
	report.coast03["audioUnderwater"] = _audio_snapshot(ae, cl, pilot)
	report.coast03["audioUnderwater"]["peakWaterMix"] = snappedf(peak_water_mix, 0.01)
	_key(KEY_CTRL, false)
	print("QA_STEP underwater_done waterMix=", peak_water_mix)

	report.coast01["walkOk"] = walk_ok
	var overall_ok: bool = (
		walk_ok
		and pickup_ok
		and rocks_audit.size() == 7
		and rock_col_count == 7
		and grass_audit.size() == 13
		and report.coast02.soaringAudit.wingArticulated
		and saw_perched_init and saw_fleeing and saw_returning and saw_landed
		and report.coast02.weatherBudget.ok
		and report.coast02.pauseBudget.ok
		and boat_ok
		and report.coast04.nativeF5F9.ok
	)
	report["ok"] = overall_ok

	var f := FileAccess.open(out_dir.path_join("qa-coast-functional.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()

	wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_QA_FUNC_DONE ok=", overall_ok, " out=", out_dir)
	quit(0 if overall_ok else 1)


func _audio_snapshot(ae, cl, pilot) -> Dictionary:
	var st: Dictionary = cl.get_status()
	var ae_st: Dictionary = ae.last_state.duplicate()
	return {
		"isIndoors": ae_st.get("isIndoors", false),
		"frontDoorOpen": ae_st.get("frontDoorOpen", false),
		"seaWindowOpen": ae_st.get("seaWindowOpen", false),
		"waterMix": snappedf(float(cl._last_water_mix), 0.01),
		"outdoorLowpassHz": ae_st.get("outdoorLowpassHz", 0.0),
		"outdoorBusDb": ae_st.get("outdoorBusDb", 0.0),
		"legacyOceanSurfDb": snappedf(ae.ocean_player.volume_db, 0.1) if ae.ocean_player != null else null,
		"legacyOceanSurfPlaying": ae.ocean_player.playing if ae.ocean_player != null else false,
		"g24SwellDb": st.get("swellVolumeDb", -80.0),
		"g24SwellPlaying": st.get("swellAudioPlaying", false),
		"g24SurfAudioPoint": st.get("surfAudioPoint", []),
		"g24GullAudioPlaying": st.get("gullAudioPlaying", false),
		"g24GullCallsPlayed": st.get("gullCallsPlayed", 0),
	}


func _walk_pts(pilot, cam: Camera3D, pts: Array, tol: float, leg_name: String, report: Dictionary) -> bool:
	var all_ok := true
	for pt: Vector3 in pts:
		await _aim_player_toward(pilot, cam, Vector3(pt.x, maxf(cam.global_position.y, pt.y + 1.5), pt.z), 14)
		var t_leg := Time.get_ticks_msec()
		var ok := false
		_key(KEY_SHIFT, true)
		_key(KEY_W, true)
		while Time.get_ticks_msec() - t_leg < 8000:
			var p: Vector3 = pilot.global_position
			if Vector2(pt.x - p.x, pt.z - p.z).length() <= tol:
				ok = true
				break
			await _aim_player_toward(pilot, cam, Vector3(pt.x, maxf(cam.global_position.y, pt.y + 1.5), pt.z), 2)
			await physics_frame
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
		await physics_frame
		var end_p: Vector3 = pilot.global_position
		report.routeSteps.append({
			"leg": leg_name,
			"goal": [pt.x, pt.z],
			"pos": [snappedf(end_p.x, 0.01), snappedf(end_p.y, 0.01), snappedf(end_p.z, 0.01)],
			"grounded": pilot.is_on_floor(),
			"ok": ok,
		})
		if not ok:
			all_ok = false
	return all_ok


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _pause(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	var ms := int(seconds * 1000.0)
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
