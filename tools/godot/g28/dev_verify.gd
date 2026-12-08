extends SceneTree

## TE-G28-WRECK-INTERIOR-PRODUCTION · L1 Minimal Native Verification on Real Apple M4 Metal.
## - 100% REAL player.camera with live underwater_env (ZERO debug cameras!).
## - Transparently disclosed offshore surface start fixture at (75.5, -0.45, 56.5) above Wreck Bay
##   (no long boat commute repeated); from there ALL diving, swimming into the stern breach,
##   interior observation, scuba breath check, reversible exit through the starboard breach,
##   existing scallop harvest (KEY_E), and surfacing (KEY_SPACE) use real physics move_and_slide()
##   and native Godot InputEventKey / physics controls with unmodified player capsule (r=0.24, h=1.66).
## - Records ~15 s short underwater perf observation (zero I/O during sampling; NOT formal 30s QA).

var _out_dir := ""
var _shot_dir := ""

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _send_key(keycode: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap_key(keycode: int) -> void:
	_send_key(keycode, true)
	await process_frame
	await physics_frame
	_send_key(keycode, false)
	await process_frame

func _look_at(player: CharacterBody3D, target: Vector3) -> void:
	var eye: Vector3 = player.camera.global_position
	var d: Vector3 = (target - eye).normalized()
	player.rotation.y = atan2(-d.x, -d.z)
	player.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
	player.head.rotation.x = player.pitch_rad

func _swim_toward(player: CharacterBody3D, target: Vector3, tol: float, max_sec: float) -> Dictionary:
	## Drives the player capsule strictly via real player_controller physics (WASD + Ctrl/Space).
	var t0 := Time.get_ticks_msec() / 1000.0
	var min_dist := 9999.0
	var stuck_frames := 0
	var last_p: Vector3 = player.global_position
	while (Time.get_ticks_msec() / 1000.0) - t0 < max_sec:
		var cur: Vector3 = player.global_position
		var dist := cur.distance_to(target)
		min_dist = minf(min_dist, dist)
		if dist <= tol:
			break
		_look_at(player, target + Vector3(0.0, 0.66, 0.0))
		var dy := target.y - cur.y
		_send_key(KEY_W, true)
		_send_key(KEY_CTRL, dy < -0.22)
		_send_key(KEY_SPACE, dy > 0.25)
		await physics_frame
		await process_frame
		if player.global_position.distance_to(last_p) < 0.004:
			stuck_frames += 1
		else:
			stuck_frames = 0
		last_p = player.global_position
		if stuck_frames > 90:
			break
	_send_key(KEY_W, false)
	_send_key(KEY_CTRL, false)
	_send_key(KEY_SPACE, false)
	for _i in 6:
		await physics_frame
		await process_frame
	var final_dist: float = player.global_position.distance_to(target)
	return {
		"reached": final_dist <= tol + 0.15,
		"finalDist": snapped(final_dist, 0.01),
		"minDist": snapped(min_dist, 0.01),
		"pos": [snapped(player.global_position.x, 0.01), snapped(player.global_position.y, 0.01), snapped(player.global_position.z, 0.01)],
		"elapsedS": snapped((Time.get_ticks_msec() / 1000.0) - t0, 0.02),
	}

func _save_jpeg(path: String, main_scn: Node) -> bool:
	var was_hud := false
	if main_scn.hud_layer != null:
		was_hud = main_scn.hud_layer.visible
		main_scn.hud_layer.visible = false
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if main_scn.hud_layer != null:
		main_scn.hud_layer.visible = was_hud
	if img == null:
		return false
	var err := img.save_jpg(path, 0.88)
	return err == OK

func _run() -> void:
	_out_dir = _arg_val("--g28-out=", "/tmp/g28_verify")
	_shot_dir = _arg_val("--g28-shots=", "/tmp/g28_shots")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DirAccess.make_dir_recursive_absolute(_shot_dir)

	var main_scn: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame

	# Dismiss story intro cleanly if shown
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn.life_ui.close_all_panels()
		for _i in 6:
			await process_frame

	var worlds = main_scn.worlds
	var player: CharacterBody3D = main_scn.player
	var reef = worlds.reef_water
	var stream = reef.g20_stream
	var wi = worlds.wreck_interior
	var dive_g27 = worlds.dive_experience

	if wi == null or stream == null or dive_g27 == null:
		push_error("G28 modules not initialized")
		quit(1)
		return

	# Disclosed offshore surface start fixture above Wreck Bay (no long boat commute repeated)
	var start_surface := Vector3(74.8, -0.45, 58.2)
	player.global_position = start_surface
	player.water_mode = player.WaterMode.SURFACE_SWIM
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.velocity = Vector3.ZERO
	for _i in 60:
		stream.follow(Vector3(67.75, -26.0, 60.06))
		await physics_frame
		await process_frame
		if stream.ready_at_world(Vector3(67.75, -26.0, 60.06)) and stream.ready_at_world(start_surface):
			break
	for _i in 12:
		await physics_frame
		await process_frame

	var summary: Dictionary = {
		"stage": "TE-G28-WRECK-INTERIOR-PRODUCTION",
		"role": "development",
		"qaLevel": "L1",
		"camera": "REAL_PLAYER_CAMERA_ONLY (player.camera with live underwater_env)",
		"startFixtureDisclosed": "Surface swim start fixture at (74.8, -0.45, 58.2) offshore above Wreck Bay (explicitly not claiming full cottage-to-wreck commute); all diving, wreck entry, observation, scuba check, reversible exit, scallop harvest, and surfacing use real unmodified player capsule physics & native input.",
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"scale": main_scn.lighting.upsampling_scale,
		"renderer": ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"),
		"checks": {},
		"ok": false,
	}

	# 1. Native dive down to 3/4 exterior approach point framing BOTH intact Point Reyes hull and breached aft hold
	var approach_pt: Vector3 = wi.hold_to_world(Vector3(3.6, 2.0, -5.8))
	var leg_approach := await _swim_toward(player, approach_pt, 1.1, 22.0)
	_look_at(player, wi.hold_to_world(Vector3(-1.4, 1.15, 0.35)))
	for _i in 12:
		await process_frame
	# Trigger discovery tick
	var disc_ok: bool = main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes")
	await _save_jpeg(_shot_dir + "/01-wreck-approach-exterior.jpg", main_scn)
	summary["checks"]["exteriorApproach"] = leg_approach
	summary["checks"]["underwaterEnvActive"] = (player.camera.environment != null)

	# 2. Native swim into real open stern breach
	var entry_pt: Vector3 = wi.hold_to_world(Vector3(2.25, 0.68, 0.0))
	var leg_entry_outer := await _swim_toward(player, entry_pt, 0.65, 10.0)
	var inside_mid: Vector3 = wi.hold_to_world(Vector3(1.15, 0.68, 0.02))
	var leg_entry_inner := await _swim_toward(player, inside_mid, 0.55, 10.0)
	_look_at(player, wi.hold_to_world(Vector3(-1.55, 0.85, 0.45)))
	for _i in 10:
		await process_frame
	await _save_jpeg(_shot_dir + "/02-breach-entry-ribs.jpg", main_scn)
	summary["checks"]["sternBreachEntry"] = {"outer": leg_entry_outer, "inner": leg_entry_inner, "insideHold": wi.player_inside_hold}

	# 3. Native swim forward to primary interior observation point (chart chest / logbook / lantern / crates)
	var obs_pt: Vector3 = wi.hold_to_world(Vector3(-0.45, 0.62, 0.08))
	var leg_obs := await _swim_toward(player, obs_pt, 0.50, 10.0)
	_look_at(player, wi.hold_to_world(Vector3(-1.65, 0.72, 0.68)))
	for _i in 15:
		await process_frame
	# Press native E to verify optional clue interaction too
	await _tap_key(KEY_E)
	for _i in 8:
		await process_frame
	var jdata: Dictionary = main_scn.dive_journal()
	disc_ok = disc_ok or main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes")
	await _save_jpeg(_shot_dir + "/03-interior-observation-clue.jpg", main_scn)
	summary["checks"]["interiorObservation"] = {
		"swim": leg_obs,
		"playerInsideHold": wi.player_inside_hold,
		"enteredHoldEver": wi.entered_hold_ever,
		"clueObserved": wi.clue_observed,
		"journalHasClue": (jdata.get("sites", []) as Array).has(wi.JOURNAL_NOTE),
		"existingDiscoveryRecorded": disc_ok,
	}

	# 4. Representative Scuba mode observation inside the wreck (KEY_N on -> observe bubbles rising through broken beams -> KEY_N off)
	await _tap_key(KEY_N)
	var scuba_on_in_wreck: bool = main_scn.audio_env.scuba_gear_mode
	var peak_bubbles_in_wreck := 0
	var t_scuba := Time.get_ticks_msec() / 1000.0
	var shot4_saved := false
	_look_at(player, wi.hold_to_world(Vector3(-1.45, 1.35, 0.50)))
	while (Time.get_ticks_msec() / 1000.0) - t_scuba < 7.5:
		await process_frame
		var ds: Dictionary = dive_g27.get_status()
		var ab: int = int(ds.get("activeBubbles", 0))
		if ab > peak_bubbles_in_wreck:
			peak_bubbles_in_wreck = ab
		if (not shot4_saved) and ab >= 25:
			await _save_jpeg(_shot_dir + "/04-interior-scuba-bubbles.jpg", main_scn)
			shot4_saved = true
		if shot4_saved and ((Time.get_ticks_msec() / 1000.0) - t_scuba) > 2.2:
			break
	if not shot4_saved:
		await _save_jpeg(_shot_dir + "/04-interior-scuba-bubbles.jpg", main_scn)
	# Switch back to quiet freedive
	await _tap_key(KEY_N)
	summary["checks"]["interiorScuba"] = {
		"scubaEnabledInsideWreck": scuba_on_in_wreck,
		"peakBubblesInsideWreck": peak_bubbles_in_wreck,
		"returnedToFreedive": not main_scn.audio_env.scuba_gear_mode,
	}

	# 5. Short ~15s representative underwater performance observation (zero file I/O during sampling!)
	# Gentle slow look-around inside/around the aft hold with full G24+G25+G26+G27+G28 stack active
	var frame_ms: Array = []
	var prev_us := Time.get_ticks_usec()
	var perf_t0 := prev_us
	var drawn_frames := 0
	var base_yaw: float = player.rotation.y
	while float(Time.get_ticks_usec() - perf_t0) / 1000000.0 < 15.2:
		var elapsed := float(Time.get_ticks_usec() - perf_t0) / 1000000.0
		player.rotation.y = base_yaw + sin(elapsed * 0.45) * 0.55
		await process_frame
		var now_us := Time.get_ticks_usec()
		var dt_ms := float(now_us - prev_us) / 1000.0
		prev_us = now_us
		drawn_frames += 1
		if drawn_frames > 1:
			frame_ms.append(dt_ms)
	var perf_dur := float(Time.get_ticks_usec() - perf_t0) / 1000000.0
	var sorted_ms: Array = frame_ms.duplicate()
	sorted_ms.sort()
	var avg_ms := 0.0
	for v in frame_ms:
		avg_ms += float(v)
	avg_ms = avg_ms / float(maxi(1, frame_ms.size()))
	var p95_idx := clampi(int(floor(float(sorted_ms.size()) * 0.95)), 0, maxi(0, sorted_ms.size() - 1))
	var p99_idx := clampi(int(floor(float(sorted_ms.size()) * 0.99)), 0, maxi(0, sorted_ms.size() - 1))
	var p95_ms := float(sorted_ms[p95_idx]) if not sorted_ms.is_empty() else 0.0
	var p99_ms := float(sorted_ms[p99_idx]) if not sorted_ms.is_empty() else 0.0
	var max_ms := float(sorted_ms[sorted_ms.size() - 1]) if not sorted_ms.is_empty() else 0.0
	summary["shortPerfObservation"] = {
		"label": "DEVELOPMENT_SHORT_WRECK_OBSERVATION_NOT_FORMAL_30S_QA",
		"durationS": snapped(perf_dur, 0.01),
		"drawnFrames": drawn_frames,
		"samples": frame_ms.size(),
		"avgFps": snapped(float(drawn_frames) / maxf(perf_dur, 0.001), 0.1),
		"avgMs": snapped(avg_ms, 0.02),
		"p95Ms": snapped(p95_ms, 0.02),
		"p99Ms": snapped(p99_ms, 0.02),
		"maxMs": snapped(max_ms, 0.02),
		"wreckStatus": wi.get_status(),
	}
	# Write raw frame times JSON for gzipping
	var rf := FileAccess.open(_out_dir + "/dev-wreck-short-frames.json", FileAccess.WRITE)
	if rf != null:
		rf.store_string(JSON.stringify({
			"stage": "TE-G28-WRECK-INTERIOR-PRODUCTION",
			"label": "DEVELOPMENT_SHORT_WRECK_OBSERVATION_NOT_FORMAL_30S_QA",
			"durationS": perf_dur,
			"drawnFrames": drawn_frames,
			"frameMs": frame_ms,
		}))
		rf.close()

	# 6. Reversible native exit through the wide STARBOARD HULL BREACH into open water
	var exit_turn: Vector3 = wi.hold_to_world(Vector3(0.75, 0.72, -0.35))
	var leg_exit_turn := await _swim_toward(player, exit_turn, 0.55, 8.0)
	var exit_out: Vector3 = wi.hold_to_world(Vector3(0.95, 0.90, -4.2))
	var leg_exit_out := await _swim_toward(player, exit_out, 0.75, 10.0)
	_look_at(player, wi.hold_to_world(Vector3(-0.35, 1.05, 0.35)))
	for _i in 10:
		await process_frame
	await _save_jpeg(_shot_dir + "/05-exit-breach-open-water.jpg", main_scn)
	summary["checks"]["starboardBreachExit"] = {
		"turn": leg_exit_turn,
		"exitOut": leg_exit_out,
		"outsideHoldNow": not wi.player_inside_hold,
	}

	# 7. Existing Wreck Resource Harvest Smoke (reef_coast_s2_0_wreck_scallop at (68.0, -26.20, 51.5))
	var scallop_pos := Vector3(68.0, -26.20, 51.5)
	var scallop_before := int(main_scn.inventory.get_count("reef_scallop"))
	var leg_scallop := await _swim_toward(player, scallop_pos + Vector3(0.0, 0.35, 1.25), 0.85, 12.0)
	_look_at(player, scallop_pos + Vector3(0.0, 0.06, 0.0))
	for _i in 8:
		await process_frame
	await _tap_key(KEY_E)
	for _i in 10:
		await process_frame
	var scallop_after := int(main_scn.inventory.get_count("reef_scallop"))
	summary["checks"]["existingWreckHarvestSmoke"] = {
		"targetId": "reef_coast_s2_0_wreck_scallop",
		"swim": leg_scallop,
		"before": scallop_before,
		"after": scallop_after,
		"harvested": scallop_after == scallop_before + 1,
	}

	# 8. Native KEY_SPACE ascent safely back to open-water surface
	var t_rise := Time.get_ticks_msec() / 1000.0
	_send_key(KEY_SPACE, true)
	while (Time.get_ticks_msec() / 1000.0) - t_rise < 15.0:
		await physics_frame
		await process_frame
		if player.water_mode == player.WaterMode.SURFACE_SWIM or player.global_position.y >= -1.0:
			break
	_send_key(KEY_SPACE, false)
	for _i in 8:
		await process_frame
	summary["checks"]["safeSurfaceReturn"] = {
		"surfaced": player.water_mode == player.WaterMode.SURFACE_SWIM or player.global_position.y >= -1.0,
		"finalY": snapped(player.global_position.y, 0.02),
		"elapsedS": snapped((Time.get_ticks_msec() / 1000.0) - t_rise, 0.02),
	}

	summary["ok"] = (
		summary["checks"]["underwaterEnvActive"]
		and leg_entry_inner["reached"]
		and leg_obs["reached"]
		and summary["checks"]["interiorObservation"]["enteredHoldEver"]
		and summary["checks"]["interiorObservation"]["clueObserved"]
		and summary["checks"]["interiorObservation"]["journalHasClue"]
		and summary["checks"]["interiorObservation"]["existingDiscoveryRecorded"]
		and summary["checks"]["interiorScuba"]["scubaEnabledInsideWreck"]
		and summary["checks"]["interiorScuba"]["peakBubblesInsideWreck"] >= 20
		and summary["checks"]["interiorScuba"]["returnedToFreedive"]
		and leg_exit_out["reached"]
		and summary["checks"]["starboardBreachExit"]["outsideHoldNow"]
		and summary["checks"]["existingWreckHarvestSmoke"]["harvested"]
		and summary["checks"]["safeSurfaceReturn"]["surfaced"]
	)

	var sf := FileAccess.open(_out_dir + "/dev-verify-summary.json", FileAccess.WRITE)
	if sf != null:
		sf.store_string(JSON.stringify(summary, "  "))
		sf.close()

	print("G28_DEV_VERIFY_JSON=" + JSON.stringify(summary))
	if wi != null:
		wi.stop_for_exit()
	if dive_g27 != null:
		dive_g27.stop_for_exit()
	quit(0 if summary["ok"] else 1)
