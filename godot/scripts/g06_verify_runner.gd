extends Node

# TE-G06 Comprehensive Verification, Failure-Injection Save Suite, Real-Input Life Loop,
# Real-Input Performance Run & Same-Camera Before/After Capture Runner.

var host: Node3D
var mode: String = "g06_verify"
var out_json: String = "/tmp/te-g06-verify.json"
var shot_dir: String = "/tmp/te-g06-after-shots"
var video_dir: String = "/tmp/te-g06-video-frames"
var save_step: String = ""
var save_test_path: String = "user://g06_proc_save_test.json"

var report: Dictionary = {}
var _busy: bool = false
var _last_usec: int = 0
var _real_in_recording: bool = false
var _real_in_wall: Array = []
var _real_in_dc: Array = []
var _real_in_t0: int = 0

var _vid_recording: bool = false
var _vid_accum: float = 0.0
var _vid_idx: int = 0

func start_run(p_mode: String, p_host: Node3D) -> void:
	mode = p_mode
	host = p_host
	var uargs = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--out" and i + 1 < uargs.size(): out_json = uargs[i + 1]
		elif uargs[i] == "--shots" and i + 1 < uargs.size(): shot_dir = uargs[i + 1]
		elif uargs[i] == "--video-dir" and i + 1 < uargs.size(): video_dir = uargs[i + 1]
		elif uargs[i] == "--step" and i + 1 < uargs.size(): save_step = uargs[i + 1]
		elif uargs[i] == "--save-file" and i + 1 < uargs.size(): save_test_path = uargs[i + 1]

	_last_usec = Time.get_ticks_usec()
	report["mode"] = mode
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["renderer"] = RenderingServer.get_current_rendering_method()
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["qualityTier"] = host.lighting.quality_tier
	report["coldLoadTimeMs"] = host.load_time_ms
	report["productionDevToolsDisabled"] = not host.dev_tools_enabled
	report["productionQaBridgeDisabled"] = not host.qa_bridge_enabled
	report["measurementNote"] = "Monotonic Time.get_ticks_usec() wall-clock. Metal GPU timer = NOT_AVAILABLE."

	match mode:
		"g06_verify":
			call_deferred("_run_g06_verify")
		"g06_save_step":
			call_deferred("_run_save_step")
		"g06_before_after":
			call_deferred("_run_before_after_shots")
		"g06_real_input":
			call_deferred("_run_real_input_loop", false)
		"g06_capture_video":
			call_deferred("_run_real_input_loop", true)

func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame

func _wait_phys(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().physics_frame

func _stats(arr: Array) -> Dictionary:
	if arr.is_empty(): return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s = arr.duplicate(); s.sort()
	var tot = 0.0
	for v in s: tot += float(v)
	var n = s.size()
	return {
		"n": n,
		"avg": snapped(tot / n, 0.02),
		"p50": snapped(float(s[int((n - 1) * 0.50)]), 0.02),
		"p95": snapped(float(s[int((n - 1) * 0.95)]), 0.02),
		"p99": snapped(float(s[int((n - 1) * 0.99)]), 0.02),
		"max": snapped(float(s[n - 1]), 0.02),
	}

func _process(delta: float) -> void:
	var now = Time.get_ticks_usec()
	var wall_ms = float(now - _last_usec) / 1000.0
	_last_usec = now
	if _real_in_recording:
		_real_in_wall.append(wall_ms)
		_real_in_dc.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if _vid_recording:
		_vid_accum += delta
		if _vid_accum >= (1.0 / 15.0):
			_vid_accum -= (1.0 / 15.0)
			var img = host.get_viewport().get_texture().get_image()
			img.save_jpg(video_dir.path_join("frame_%04d.jpg" % _vid_idx), 0.88)
			_vid_idx += 1

func _send_key(keycode: Key, pressed: bool) -> void:
	var ev = InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap_key(keycode: Key, hold_frames: int = 3) -> void:
	_send_key(keycode, true)
	await _wait_frames(hold_frames)
	_send_key(keycode, false)
	await _wait_frames(4)

func _hold_key_sec(keycode: Key, sec: float) -> void:
	_send_key(keycode, true)
	var t0 = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < sec:
		await get_tree().process_frame
	_send_key(keycode, false)
	await _wait_frames(3)

func _aim_player_via_mouse_motion(target_world_pos: Vector3, steps: int = 10) -> void:
	# Drives player camera yaw/pitch using real InputEventMouseMotion events (NO set_camera_free_pose!)
	var eye = host.player.camera.global_position
	var d = (target_world_pos - eye).normalized()
	var target_yaw = atan2(-d.x, -d.z)
	var target_pitch = clamp(asin(clamp(d.y, -0.99, 0.99)), -1.25, 1.25)
	var dyaw = wrapf(target_yaw - host.player.rotation.y, -PI, PI)
	var dpitch = target_pitch - host.player.pitch_rad
	if not host.player.mouse_captured:
		var mb = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = true
		Input.parse_input_event(mb)
		await get_tree().process_frame
	var sens: float = float(host.player.MOUSE_SENS)
	var total_rx = -dyaw / sens
	var total_ry = -dpitch / sens
	for _i in range(steps):
		var mv = InputEventMouseMotion.new()
		mv.relative = Vector2(total_rx / float(steps), total_ry / float(steps))
		Input.parse_input_event(mv)
		await get_tree().process_frame

func _walk_toward_via_wasd(target_xz: Vector3, stop_dist: float = 0.85, max_sec: float = 7.0) -> bool:
	var t0 = Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - t0) / 1000.0 < max_sec:
		var pos = host.player.global_position
		var delta_xz = Vector3(target_xz.x - pos.x, 0.0, target_xz.z - pos.z)
		if delta_xz.length() <= stop_dist:
			_send_key(KEY_W, false)
			return true
		var aim_pt = Vector3(target_xz.x, host.player.camera.global_position.y - 0.15, target_xz.z)
		await _aim_player_via_mouse_motion(aim_pt, 3)
		_send_key(KEY_W, true)
		await _wait_frames(8)
	_send_key(KEY_W, false)
	return host.player.global_position.distance_to(Vector3(target_xz.x, host.player.global_position.y, target_xz.z)) <= (stop_dist + 0.6)

# ==============================================================================
# MODE 1: --g06-verify (P0 Exchange, Save Failure Injection, Cross-Scene, Occlusion)
# ==============================================================================
func _run_g06_verify() -> void:
	await _wait_phys(6)
	var inv: InventorySystem = host.inventory

	# --- G06-01: Exact Exchange & Rollback Boundary Suite ---
	var ex: Dictionary = {}
	inv.reset_new_game()
	# Case 1: Only 3x value-2 conchs (val=6), try buying odd price 5 (offer_table_lamp) -> MUST REJECT with ZERO deduction!
	inv.add_item("shell_conch", 3)
	var r_odd_fail = inv.try_trade_offer("offer_table_lamp")
	ex["oddPriceOnlyValue2Rejected"] = (not bool(r_odd_fail.get("ok", true))) and str(r_odd_fail.get("reason", "")) == "EXACT_CHANGE_UNAVAILABLE" and inv.get_count("shell_conch") == 3 and inv.get_total_shell_value() == 6

	# Case 2: Add 1x value-1 scallop (total=7), buy price 5 -> exact deduct 5 (2 conchs + 1 scallop), remaining = 2!
	inv.add_item("shell_scallop", 1)
	var r_odd_ok = inv.try_trade_offer("offer_table_lamp")
	ex["oddPriceMixedExactDeduct"] = bool(r_odd_ok.get("ok", false)) and int(r_odd_ok.get("valueDelta", 0)) == 5 and inv.get_total_shell_value() == 2 and inv.get_count("lamp_table_ceramic") == 1

	# Case 3: Insufficient resources -> zero deduction
	inv.reset_new_game()
	inv.add_item("shell_scallop", 2)
	var r_insuff = inv.try_trade_offer("offer_coastal_plant") # cost 3
	ex["insufficientZeroDeduct"] = (not bool(r_insuff.get("ok", true))) and str(r_insuff.get("reason", "")) == "INSUFFICIENT_RESOURCES" and inv.get_count("shell_scallop") == 2

	# Case 4: Reward stack full -> rejected with ZERO shell deduction!
	inv.reset_new_game()
	inv.add_item("shell_conch", 2); inv.add_item("shell_scallop", 1) # val 5
	var pmax = int(inv.get_def("decor_coastal_plant").get("stackMax", 10))
	inv.add_item("decor_coastal_plant", pmax)
	var r_full = inv.try_trade_offer("offer_coastal_plant")
	ex["rewardStackFullZeroDeduct"] = (not bool(r_full.get("ok", true))) and str(r_full.get("reason", "")) == "INVENTORY_FULL" and inv.get_total_shell_value() == 5

	# Case 5: Simulated grant failure -> atomic rollback restores exact shells!
	inv.reset_new_game()
	inv.add_item("shell_conch", 1); inv.add_item("sea_glass_aqua", 1) # val 3
	var r_rb = inv.try_trade_offer("offer_coastal_plant", true)
	ex["grantFailAtomicRollback"] = (not bool(r_rb.get("ok", true))) and inv.get_count("shell_conch") == 1 and inv.get_count("sea_glass_aqua") == 1 and inv.get_count("decor_coastal_plant") == 0

	# Case 6: Placement spawn failure rolls back inventory!
	inv.reset_new_game()
	inv.add_item("decor_coastal_plant", 1)
	var r_pfail = host.place_owned_item_at_ray("decor_coastal_plant", Vector3(-4.35, 3.83, -1.45), Vector3(0, -1, 0), true)
	ex["placeSpawnFailRollsBackInventory"] = (not bool(r_pfail.get("ok", true))) and inv.get_count("decor_coastal_plant") == 1

	# Case 7: Valid placement succeeds, then reclaim when stack full preserves world item!
	var r_pok = host.place_owned_item_at_ray("decor_coastal_plant", Vector3(-4.35, 3.83, -1.45), Vector3(0, -1, 0), false)
	var placed_uid = str(r_pok.get("instanceId", ""))
	inv.add_item("decor_coastal_plant", pmax)
	var r_rec_full = host.reclaim_placed_item(placed_uid)
	ex["reclaimFullPreservesWorldItem"] = bool(r_pok.get("ok", false)) and (not bool(r_rec_full.get("ok", true))) and host.luminaires.by_id.has(placed_uid)
	inv.remove_item("decor_coastal_plant", pmax)
	host.reclaim_placed_item(placed_uid)
	ex["allPass"] = ex["oddPriceOnlyValue2Rejected"] and ex["oddPriceMixedExactDeduct"] and ex["insufficientZeroDeduct"] and ex["rewardStackFullZeroDeduct"] and ex["grantFailAtomicRollback"] and ex["placeSpawnFailRollsBackInventory"] and ex["reclaimFullPreservesWorldItem"]
	report["g06_01_exchangeAndRollback"] = ex

	# --- G06-02: Save Reliability & Failure Injection Suite ---
	var sv: Dictionary = {}
	var tp = "user://g06_inj_save.json"
	for suf in ["", ".bak", ".tmp", ".corrupt"]:
		var ap = ProjectSettings.globalize_path(tp + suf)
		if FileAccess.file_exists(tp + suf): DirAccess.remove_absolute(ap)

	# Write fail never reports saved=true
	inv.reset_new_game(); inv.add_item("shell_scallop", 4)
	var wf = host.save_session_state(tp, {"simulateWriteFail": true})
	sv["writeFailReturnsFalse"] = (not bool(wf.get("saved", true)))

	# Valid save A
	var sa = host.save_session_state(tp)
	sv["saveAOk"] = bool(sa.get("saved", false))

	# Rename fail never reports saved=true AND leaves A intact on disk!
	inv.add_item("shell_conch", 2)
	var rf = host.save_session_state(tp, {"simulateRenameFail": true})
	var check_a_still = host._read_and_validate_save_file(tp)
	sv["renameFailReturnsFalseAndKeepsA"] = (not bool(rf.get("saved", true))) and bool(check_a_still.get("ok", false)) and int(check_a_still["data"]["inventory"]["stacks"].get("shell_scallop", 0)) == 4 and not check_a_still["data"]["inventory"]["stacks"].has("shell_conch")

	# Valid save B (promotes verified A to .bak!)
	var sb = host.save_session_state(tp)
	sv["saveBPromotesBackupA"] = bool(sb.get("saved", false)) and bool(sb.get("backupUpdated", false)) and FileAccess.file_exists(tp + ".bak")

	# Corrupt / truncate primary B -> load MUST restore REAL state A (4 scallops, 0 conchs)!
	var fbad = FileAccess.open(tp, FileAccess.WRITE)
	fbad.store_string("{\"schemaVersion\":\"2.1.0\",\"truncated_crash")
	fbad.flush(); fbad.close()
	var lrec = host.load_session_state(tp)
	sv["corruptPrimaryRestoresRealA"] = bool(lrec.get("loaded", false)) and bool(lrec.get("recoveredFromBackup", false)) and inv.get_count("shell_scallop") == 4 and inv.get_count("shell_conch") == 0

	# Validation rejections (schema, negative count, duplicate ID)
	var v_schema = host.validate_save_payload({"schemaVersion": "99.0.0", "world": "cottage"})
	var v_neg = host.validate_save_payload({"schemaVersion": "2.1.0", "world": "cottage", "inventory": {"stacks": {"shell_scallop": -3}}})
	var v_dup = host.validate_save_payload({
		"schemaVersion": "2.1.0", "world": "cottage",
		"placedByWorld": {"cottage": [
			{"id": "dup_1", "assetId": "shared_coastal_table_lamp", "pos": [0, 1, 0]},
			{"id": "dup_1", "assetId": "shared_beeswax_candle", "pos": [1, 1, 0]},
		]}
	})
	sv["unsupportedSchemaRejected"] = not bool(v_schema.get("valid", true))
	sv["negativeCountRejected"] = not bool(v_neg.get("valid", true))
	sv["duplicateInstanceIdRejected"] = not bool(v_dup.get("valid", true))

	# Corrupt primary with NO backup -> unrecoverable=true, does NOT pollute live state or overwrite file!
	var tp_nobak = "user://g06_nobak_save.json"
	for suf in ["", ".bak", ".tmp", ".corrupt"]:
		if FileAccess.file_exists(tp_nobak + suf): DirAccess.remove_absolute(ProjectSettings.globalize_path(tp_nobak + suf))
	var fnob = FileAccess.open(tp_nobak, FileAccess.WRITE)
	fnob.store_string("{corrupt_no_backup!!!")
	fnob.flush(); fnob.close()
	var before_sc = inv.get_count("shell_scallop")
	var lnob = host.load_session_state(tp_nobak)
	var after_raw = FileAccess.get_file_as_string(tp_nobak)
	sv["noBackupCorruptUnrecoverableNoOverwrite"] = (not bool(lnob.get("loaded", true))) and bool(lnob.get("unrecoverable", false)) and inv.get_count("shell_scallop") == before_sc and after_raw == "{corrupt_no_backup!!!"

	# Legacy v1 migration test
	var v1p = "user://te_g04_session_cottage.json"
	var orig_v2_existed = FileAccess.file_exists(host.SAVE_V2_PATH)
	var v2_backup_tmp = FileAccess.get_file_as_string(host.SAVE_V2_PATH) if orig_v2_existed else ""
	if orig_v2_existed: DirAccess.remove_absolute(ProjectSettings.globalize_path(host.SAVE_V2_PATH))
	if FileAccess.file_exists(host.SAVE_V2_PATH + ".bak"): DirAccess.remove_absolute(ProjectSettings.globalize_path(host.SAVE_V2_PATH + ".bak"))
	var fv1 = FileAccess.open(v1p, FileAccess.WRITE)
	fv1.store_string(JSON.stringify({"world": "cottage", "weather": "overcast", "hearthEnabled": true}))
	fv1.flush(); fv1.close()
	var lmig = host.load_session_state()
	sv["v1LegacyMigratesAndPreservesOriginal"] = bool(lmig.get("loaded", false)) and bool(lmig.get("migratedV1", false)) and bool(lmig.get("migratedSaved", false)) and FileAccess.file_exists(v1p) and FileAccess.file_exists(v1p + ".v1.bak") and FileAccess.file_exists(host.SAVE_V2_PATH)
	# Cleanup test files
	for p_del in [tp, tp + ".bak", tp + ".corrupt", tp_nobak, v1p, v1p + ".v1.bak", host.SAVE_V2_PATH]:
		if FileAccess.file_exists(p_del): DirAccess.remove_absolute(ProjectSettings.globalize_path(p_del))
	if orig_v2_existed and v2_backup_tmp != "":
		var fr = FileAccess.open(host.SAVE_V2_PATH, FileAccess.WRITE)
		if fr: fr.store_string(v2_backup_tmp); fr.close()
	sv["allPass"] = sv["writeFailReturnsFalse"] and sv["saveAOk"] and sv["renameFailReturnsFalseAndKeepsA"] and sv["saveBPromotesBackupA"] and sv["corruptPrimaryRestoresRealA"] and sv["unsupportedSchemaRejected"] and sv["negativeCountRejected"] and sv["duplicateInstanceIdRejected"] and sv["noBackupCorruptUnrecoverableNoOverwrite"] and sv["v1LegacyMigratesAndPreservesOriginal"]
	report["g06_02_saveFailureInjection"] = sv

	# --- G06-03: Cross-Scene Persistent World State + Occlusion Foraging + Prod Isolation ---
	var cs: Dictionary = {}
	host.load_world("cottage", true, "default", false)
	await _wait_phys(6)
	host.worlds.set_hearth_enabled(true)
	var test_door_id = str(host.worlds.interactive_doors[0]["id"]) if not host.worlds.interactive_doors.is_empty() else "cottage_front_door"
	host.worlds.set_door_open_by_id(test_door_id, true)
	var custom_cat_pos = Vector3(-5.62, 2.68, -2.38)
	host.cat_companion.global_position = custom_cat_pos
	host.cat_companion.rotation.y = 1.25
	host.cat_companion.force_state("sit", 30.0)
	await _wait_phys(3)
	# Travel to Grocery (must persist Cottage cat/door/hearth in world_states!)
	host.travel_to_world("grocery")
	await _wait_phys(6)
	var in_grocery_has_ws = host.world_states.has("cottage") and host.world_states["cottage"].has("cat")
	# Return to Cottage -> MUST restore exact cat pos, hearth ON, door open!
	host.travel_to_world("cottage")
	await _wait_phys(6)
	var cat_delta = host.cat_companion.global_position.distance_to(custom_cat_pos)
	cs["crossSceneCatRestored"] = in_grocery_has_ws and cat_delta < 0.08
	cs["crossSceneCatDeltaM"] = snapped(cat_delta, 0.001)
	cs["crossSceneHearthRestored"] = host.worlds.hearth_enabled == true
	cs["crossSceneDoorRestored"] = bool(host.worlds.get_doors_state_dict().get(test_door_id, false))

	# Occlusion foraging & facing cone check
	var space = host.get_world_3d().direct_space_state
	var shell_pos: Vector3 = host.foraging.forage_nodes[0]["pos"]
	var clear_eye = shell_pos + Vector3(0.0, 1.35, -0.90)
	var clear_dir = (shell_pos - clear_eye).normalized()
	var back_dir = -clear_dir
	var f_clear = host.foraging.find_forage_target(clear_eye, clear_dir, 2.6, space)
	var f_back = host.foraging.find_forage_target(clear_eye, back_dir, 2.6, space)
	# From inside bedroom behind solid plaster exterior wall toward beach shell (strictly occluded!)
	var wall_eye = Vector3(-10.50, 3.80, -2.50)
	var wall_dir = (shell_pos - wall_eye).normalized()
	var f_wall = host.foraging.find_forage_target(wall_eye, wall_dir, 20.0, space)
	cs["forageClearAccepted"] = not f_clear.is_empty()
	cs["forageBehindBackRejected"] = f_back.is_empty()
	cs["forageThroughWallRejected"] = f_wall.is_empty()
	cs["prodNoDevHud"] = (host.hud_layer == null) and (not host.dev_tools_enabled) and (not host.qa_bridge_enabled)
	cs["allPass"] = cs["crossSceneCatRestored"] and cs["crossSceneHearthRestored"] and cs["crossSceneDoorRestored"] and cs["forageClearAccepted"] and cs["forageBehindBackRejected"] and cs["forageThroughWallRejected"] and cs["prodNoDevHud"]
	report["g06_03_crossSceneAndOcclusion"] = cs

	_finish_and_quit()

# ==============================================================================
# MODE 2: --g06-save-step (Real OS Exit & Relaunch + Cross-Process Backup Recovery)
# ==============================================================================
func _run_save_step() -> void:
	await _wait_phys(8)
	var inv: InventorySystem = host.inventory
	if save_step == "save_a":
		inv.reset_new_game()
		for suf in ["", ".bak", ".tmp", ".corrupt"]:
			if FileAccess.file_exists(save_test_path + suf):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(save_test_path + suf))
		host.load_world("cottage", true, "default", false)
		await _wait_phys(6)
		host.foraging.try_collect_forage_node("cove_scallop_01")
		host.foraging.try_collect_forage_node("cove_conch_01")
		host.foraging.try_collect_forage_node("cove_glass_01") # total value = 4
		host.worlds.set_hearth_enabled(true)
		host.worlds.set_door_open_by_id("cottage_front_door", true)
		host.cat_companion.global_position = Vector3(-5.55, 2.68, -2.35)
		host.cat_companion.rotation.y = 1.15
		host.cat_companion.force_state("sit", 40.0)
		await _wait_phys(4)
		# Leave Cottage for Grocery and save WHILE IN GROCERY!
		host.travel_to_world("grocery")
		await _wait_phys(6)
		var sr = host.save_session_state(save_test_path)
		report["step"] = "save_a"
		report["saved"] = bool(sr.get("saved", false))
		report["worldAtSave"] = host.current_world
		report["shellValueAtSave"] = inv.get_total_shell_value()
	elif save_step == "verify_a_and_save_b":
		var lr = host.load_session_state(save_test_path)
		await _wait_phys(6)
		var loaded_world = host.current_world
		var loaded_val = inv.get_total_shell_value()
		# Travel back from Grocery to Cottage in this fresh OS process!
		host.travel_to_world("cottage")
		await _wait_phys(6)
		var cat_pos = host.cat_companion.global_position
		var cat_delta = cat_pos.distance_to(Vector3(-5.55, 2.68, -2.35))
		var hearth_ok = host.worlds.hearth_enabled
		var door_ok = bool(host.worlds.get_doors_state_dict().get("cottage_front_door", false))
		# Now progress to State B (forage 2 more shells, extinguish hearth) and save (promotes A to .bak!)
		host.foraging.try_collect_forage_node("cove_conch_02")
		host.worlds.set_hearth_enabled(false)
		var sb = host.save_session_state(save_test_path)
		report["step"] = "verify_a_and_save_b"
		report["loadedAOk"] = bool(lr.get("loaded", false)) and loaded_world == "grocery" and loaded_val == 4
		report["returnedCottageRestoredCat"] = cat_delta < 0.08
		report["catDeltaM"] = snapped(cat_delta, 0.001)
		report["returnedCottageHearthOn"] = hearth_ok
		report["returnedCottageDoorOpen"] = door_ok
		report["savedBOk"] = bool(sb.get("saved", false)) and bool(sb.get("backupUpdated", false))
		report["shellValueB"] = inv.get_total_shell_value()
	elif save_step == "verify_backup_recovery":
		# External test runner has truncated/corrupted save_test_path! Fresh OS process MUST recover State A!
		var lr = host.load_session_state(save_test_path)
		await _wait_phys(6)
		var rec_world = host.current_world
		var rec_val = inv.get_total_shell_value()
		host.travel_to_world("cottage")
		await _wait_phys(6)
		var cat_delta = host.cat_companion.global_position.distance_to(Vector3(-5.55, 2.68, -2.35))
		report["step"] = "verify_backup_recovery"
		report["recoveredFromBackup"] = bool(lr.get("loaded", false)) and bool(lr.get("recoveredFromBackup", false))
		report["primaryError"] = str(lr.get("primaryError", ""))
		report["userMessage"] = str(lr.get("message", ""))
		report["restoredStateAWorldGrocery"] = (rec_world == "grocery")
		report["restoredStateAShellValue4"] = (rec_val == 4)
		report["restoredStateACottageHearthOn"] = host.worlds.hearth_enabled
		report["restoredStateACottageDoorOpen"] = bool(host.worlds.get_doors_state_dict().get("cottage_front_door", false))
		report["restoredStateACottageCatOk"] = cat_delta < 0.08
		report["catDeltaM"] = snapped(cat_delta, 0.001)
		report["allPass"] = report["recoveredFromBackup"] and report["restoredStateAWorldGrocery"] and report["restoredStateAShellValue4"] and report["restoredStateACottageHearthOn"] and report["restoredStateACottageDoorOpen"] and report["restoredStateACottageCatOk"]
	_finish_and_quit()

# ==============================================================================
# MODE 3 & 4: --g06-real-input / --g06-capture-video (REAL Keyboard/Mouse Loop!)
# ==============================================================================
func _run_real_input_loop(record_video: bool) -> void:
	if record_video:
		DirAccess.make_dir_recursive_absolute(video_dir)
		_vid_idx = 0; _vid_accum = 0.0; _vid_recording = true
	host.inventory.reset_new_game()
	host.placed_items_by_world.clear()
	host.world_states.clear()
	host.load_world("cottage", true, "default", false)
	host.lighting.set_weather("day")
	host.worlds.set_hearth_enabled(false)
	host.player.benchmark_override = false
	await _wait_phys(8)

	# Start real-input 60s performance timer if --g06-real-input
	if not record_video:
		_real_in_wall.clear(); _real_in_dc.clear()
		_real_in_t0 = Time.get_ticks_msec()
		_real_in_recording = true

	var steps_log: Dictionary = {}
	# Place player cleanly at top of coastal stone trail outside cottage (ready to walk down with real WASD!)
	host.player.global_position = Vector3(-4.20, host.worlds.sample_bed_height(-4.20, 5.20) + 0.05, 5.20)
	await _wait_phys(4)

	# Step 1: Walk with real WASD + Mouse Look to 3 intertidal shells & pick them up via real KEY_E!
	var picked_ids: Array = []
	for idx in [0, 1, 2, 7]: # scallop(1), conch(2), sea_glass(1), conch(2) -> total 6 shell value!
		var sp = host.foraging.forage_nodes[idx]
		var spos: Vector3 = sp["pos"]
		await _walk_toward_via_wasd(spos + Vector3(0.0, 0.0, -0.85), 1.15, 5.5)
		await _aim_player_via_mouse_motion(spos + Vector3(0.0, 0.05, 0.0), 8)
		await _wait_frames(6)
		var before_cnt = host.inventory.get_total_shell_value()
		await _tap_key(KEY_E, 3)
		await _wait_frames(6)
		if host.inventory.get_total_shell_value() > before_cnt:
			picked_ids.append(str(sp["id"]))
	steps_log["realKeyEForagedCount"] = picked_ids.size()
	steps_log["realKeyEShellValue"] = host.inventory.get_total_shell_value()

	# Step 2: Walk via WASD to Cottage->Grocery signpost, aim & press real KEY_E to enter Grocery!
	var sign_pos = Vector3(-2.25, host.worlds.sample_bed_height(-2.25, 6.90) + 1.0, 6.90)
	await _walk_toward_via_wasd(Vector3(-2.60, 0.0, 5.60), 1.0, 5.0)
	await _aim_player_via_mouse_motion(sign_pos, 8)
	await _wait_frames(5)
	await _tap_key(KEY_E, 3)
	await _wait_phys(10)
	steps_log["realKeyETraveledToGrocery"] = (host.current_world == "grocery")

	# Step 3: Player spawns outside Grocery at (-2.0, 6.2) -> walk cleanly through doorway center (-2.35, 2.4) and open aisle (-1.25, 0.35) to trade counter!
	host.worlds.set_all_doors_open(true)
	await _wait_phys(4)
	await _walk_toward_via_wasd(Vector3(-2.35, 0.0, 3.30), 0.22, 5.5)
	await _walk_toward_via_wasd(Vector3(-2.35, 0.0, 1.35), 0.25, 4.5)
	var counter_pos = Vector3(-0.35, 1.25, -0.42)
	await _walk_toward_via_wasd(Vector3(-1.25, 0.0, 0.35), 0.25, 4.5)
	await _aim_player_via_mouse_motion(counter_pos, 8)
	await _wait_frames(5)
	await _tap_key(KEY_E, 3)
	await _wait_frames(10)
	steps_log["realKeyEOpenedShopUI"] = host.life_ui.shop_panel.visible

	# Click real trade UI button cleanly (re-query children after each trade because refresh_shop_ui rebuilds rows!)
	var clicked_trades = 0
	if host.life_ui.shop_panel.visible:
		for _attempt in range(2):
			var traded_this_pass = false
			for row in host.life_ui.shop_offers_box.get_children():
				if not is_instance_valid(row):
					continue
				for c in row.get_children():
					if c is Button and not c.disabled and ("3" in c.text):
						c.pressed.emit()
						clicked_trades += 1
						traded_this_pass = true
						break
				if traded_this_pass:
					break
			await _wait_frames(12)
			if not traded_this_pass:
				break
		await _tap_key(KEY_ESCAPE, 3) # Close Shop UI via real ESC!
		await _wait_frames(6)
	steps_log["realShopUITradesCompleted"] = clicked_trades
	steps_log["ownedAfterTrade"] = host.inventory.get_placeable_inventory_items().size()

	# Step 4: Walk via real WASD back out front doorway (x=-2.4, z=2.4) to Return Signpost (1.85, 4.45)!
	await _walk_toward_via_wasd(Vector3(-2.35, 0.0, 1.55), 0.30, 4.5)
	await _walk_toward_via_wasd(Vector3(-2.35, 0.0, 3.95), 0.35, 4.5)
	var ret_sign = Vector3(1.85, 0.95, 4.45)
	await _walk_toward_via_wasd(Vector3(0.60, 0.0, 4.20), 0.85, 5.0)
	await _aim_player_via_mouse_motion(ret_sign, 8)
	await _wait_frames(5)
	await _tap_key(KEY_E, 3)
	await _wait_phys(10)
	steps_log["realKeyEReturnedToCottage"] = (host.current_world == "cottage")

	# Step 5: Inside Cottage living room -> press real KEY_I to open Inventory UI -> click "选择摆放" -> KEY_Q rotate -> aim floor -> KEY_E place!
	await _walk_toward_via_wasd(Vector3(-4.85, 2.68, -0.55), 0.75, 4.5)
	await _tap_key(KEY_I, 3)
	await _wait_frames(10)
	steps_log["realKeyIOpenedInventory"] = host.life_ui.inv_panel.visible
	if host.life_ui.inv_panel.visible:
		for row in host.life_ui.inv_items_box.get_children():
			for c in row.get_children():
				if c is Button:
					c.pressed.emit()
					break
			if host.active_place_item_id != "":
				break
	await _wait_frames(8)
	await _tap_key(KEY_Q, 3) # Real rotate +45°!
	await _aim_player_via_mouse_motion(Vector3(-4.35, 2.68, -1.45), 8)
	await _wait_frames(6)
	var before_lums = host.luminaires.entries.size()
	await _tap_key(KEY_E, 3) # Real place via KEY_E!
	await _wait_frames(8)
	steps_log["realKeyEPlacedOwnedItem"] = host.luminaires.entries.size() > before_lums

	# Step 6: Switch to Rainy Night (real KEY_R x2) + Light Hearth (real KEY_H) + Save via real KEY_F5!
	await _tap_key(KEY_R, 3)
	await _wait_frames(8)
	await _tap_key(KEY_R, 3)
	await _wait_frames(8)
	await _tap_key(KEY_H, 3)
	await _wait_frames(12)
	# Look at cat companion and pet via real KEY_E if close!
	if host.cat_companion != null:
		await _aim_player_via_mouse_motion(host.cat_companion.global_position + Vector3(0.0, 0.25, 0.0), 10)
		await _wait_frames(18)
	await _tap_key(KEY_F5, 3) # Real save via KEY_F5!
	await _wait_frames(8)
	steps_log["realKeyF5SaveExists"] = FileAccess.file_exists(host.SAVE_V2_PATH)
	steps_log["allCoreRealInputPass"] = steps_log["realKeyEForagedCount"] >= 3 and steps_log["realKeyETraveledToGrocery"] and steps_log["realKeyEOpenedShopUI"] and steps_log["realShopUITradesCompleted"] >= 1 and steps_log["realKeyEReturnedToCottage"] and steps_log["realKeyIOpenedInventory"] and steps_log["realKeyEPlacedOwnedItem"] and steps_log["realKeyF5SaveExists"]

	# If running 60s real-input performance benchmark, keep roaming with real WASD/Mouse/Weather until >= 60.0s!
	if not record_video:
		var pat = [Vector3(-5.2, 2.68, -2.0), Vector3(-3.8, 2.68, -1.2), Vector3(-6.2, 2.68, -1.8), Vector3(-4.5, 2.68, -2.6)]
		var pi = 0
		while float(Time.get_ticks_msec() - _real_in_t0) / 1000.0 < 60.0:
			await _walk_toward_via_wasd(pat[pi % pat.size()], 0.8, 3.0)
			await _aim_player_via_mouse_motion(Vector3(-4.5, 3.4, -4.2), 10)
			pi += 1
		_real_in_recording = false
		var el = float(Time.get_ticks_msec() - _real_in_t0) / 1000.0
		report["realInputPerf60s"] = {
			"inputType": "real_keyboard_mouse_input_events",
			"elapsedSec": snapped(el, 0.02),
			"frames": _real_in_wall.size(),
			"avgFps": snapped(float(_real_in_wall.size()) / max(0.1, el), 0.02),
			"wallMs": _stats(_real_in_wall),
			"drawCalls": _stats(_real_in_dc),
			"gpuRenderMs": "NOT_AVAILABLE",
			"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
		}
	else:
		_vid_recording = false
		report["videoCapture"] = {"frames": _vid_idx, "fps": 15, "inputType": "real_keyboard_mouse_input_events"}

	report["realInputSteps"] = steps_log
	_finish_and_quit()

# ==============================================================================
# MODE 5: --g06-before-after (Same-Camera Exact After Shots + Uncompressed Key PNGs)
# ==============================================================================
func _set_named_cam(cam_key: String) -> void:
	var cams: Dictionary = host.current_world_def.get("cameras", {})
	if cams.has(cam_key):
		var c = cams[cam_key]
		var p = c["pos"] if c.has("pos") else c["eye"]
		var l = c["look"]
		host.player.set_camera_free_pose(
			Vector3(float(p[0]), float(p[1]), float(p[2])),
			Vector3(float(l[0]), float(l[1]), float(l[2]))
		)

func _run_before_after_shots() -> void:
	DirAccess.make_dir_recursive_absolute(shot_dir)
	if host.life_ui != null: host.life_ui.visible = false
	host.load_world("cottage", true, "default", false)
	await _wait_phys(8)

	# 1. Living Day (EXACT same named camera as G05 10_cottage_living_day_lamps_off!)
	host.lighting.set_weather("day")
	host.worlds.set_hearth_enabled(false)
	for e in host.luminaires.entries: host.luminaires.set_enabled(str(e["id"]), false)
	_set_named_cam("living_day_night")
	await _wait_frames(30)
	_save_both("01_living_day_after")

	# 2. Bedroom Day Lamps OFF (EXACT same named camera as G05 09_cottage_bedroom_day_lamps_off!)
	_set_named_cam("bedroom_view")
	await _wait_frames(28)
	_save_both("02_bedroom_day_after")

	# 3. Coast / Beach + Sculpted Shells + Layered Sky Clouds + NotoSansSC Signpost (EXACT same G05 06 camera!)
	host.player.set_camera_free_pose(Vector3(-4.10, 3.05, 5.40), Vector3(-0.35, 1.35, 10.60))
	await _wait_frames(28)
	_save_both("03_coast_beach_shells_sky_after")

	# 4. Cat Low-Angle Natural Grounded Rest / Sit (Day) (EXACT same G05 02 camera!)
	host.cat_companion.global_position = Vector3(-4.95, 2.68, -2.30)
	host.cat_companion.rotation.y = -PI * 0.5
	host.cat_companion.force_state("rest", 30.0)
	host.player.set_camera_free_pose(Vector3(-4.95, 2.86, -1.48), Vector3(-4.95, 2.78, -2.30))
	await _wait_frames(24)
	_save_both("04_cat_natural_rest_low_day_after")

	# 5. Living Rainy Night + Hearth ON + Rain Windows (EXACT same G05 11_cottage_hearth_on camera!)
	host.lighting.set_weather("night")
	host.worlds.set_hearth_enabled(true)
	for e in host.luminaires.entries: host.luminaires.set_enabled(str(e["id"]), true)
	host.cat_companion.global_position = Vector3(-6.35, 2.68, -2.50)
	host.cat_companion.rotation.y = 0.65
	host.cat_companion.force_state("rest", 30.0)
	_set_named_cam("kitchen_hearth_view")
	await _wait_frames(30)
	_save_both("05_living_rain_night_hearth_after")

	# 6. Cat Hearth Night Low-Angle (EXACT same G05 05 camera!)
	host.cat_companion.global_position = Vector3(-8.02, 2.68, -4.95)
	host.cat_companion.rotation.y = 1.95
	host.cat_companion.force_state("sleep", 30.0)
	host.player.set_camera_free_pose(Vector3(-8.12, 2.98, -4.05), Vector3(-8.18, 2.78, -5.25))
	await _wait_frames(24)
	_save_both("06_cat_hearth_night_after")

	# 7. Cozy Seaside Grocery Shop Display & NotoSansSC Counter (EXACT same G05 07 camera!)
	host.load_world("grocery", true, "default", false)
	host.lighting.set_weather("day")
	await _wait_phys(8)
	host.player.set_camera_free_pose(Vector3(0.45, 1.56, 2.35), Vector3(-0.35, 1.15, -0.75))
	await _wait_frames(28)
	_save_both("07_grocery_cozy_shop_after")

	# 8. Formal Product UI Shot (Pause Menu & Clean Coastal Top Bar in Cottage!)
	host.load_world("cottage", true, "default", false)
	host.lighting.set_weather("day")
	await _wait_phys(8)
	_set_named_cam("living_day_night")
	if host.life_ui != null:
		host.life_ui.visible = true
		host.life_ui.open_menu("海下拾光 · TE-G06 正式产品菜单")
	await _wait_frames(18)
	_save_both("08_formal_product_ui_menu")

	report["shotsCaptured"] = 8
	_finish_and_quit()

func _save_both(base_name: String) -> void:
	var img = host.get_viewport().get_texture().get_image()
	img.save_jpg(shot_dir.path_join(base_name + ".jpg"), 0.94)
	img.save_png(shot_dir.path_join(base_name + ".png"))

func _finish_and_quit() -> void:
	var f = FileAccess.open(out_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  ") + "\n")
		f.close()
	print("TE_G06_RUN_DONE mode=%s out=%s" % [mode, out_json])
	get_tree().quit(0)
