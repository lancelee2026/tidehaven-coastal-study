extends "../g22/route.gd"
## TE-G30 Track B (AUTHORIZED_TRIAL) Real-Camera Dynamic Verification Driver.
## Verifies mature Cat_Simple (50 bones, eyelid.L/R, 43 IP clips) in the real cottage:
##   - tb-showcase: idle -> sit -> rest -> true closed-eye sleep -> wake/rise -> walk/turn
##                  + Caress (idle/sit/lie) + autonomous groom + mid-transition interrupt
##                  + real native KEY_F5 save while in true sleep (sideLying=true)
##                  + real player.camera stills & Master-audio dynamic clip (local-only trial evidence).
##   - tb-sleep-restore: fresh OS process native KEY_F9 restoring real sleep save.
##   - tb-g29-fallback: fresh OS process G29 OFF native KEY_F9 safely downgrading real sleep save -> sit.

var cat: CatCompanion = null
var _clip_active := false
var _clip_dir := ""
var _clip_frame_idx := 0
var _clip_accum := 0.0
var _clip_prev_us := 0
const CLIP_FPS := 20.0
var _audio_rec: AudioEffectRecord = null
var _audio_rec_idx := -1


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 22:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await process_frame

	if qa_mode == "tb-showcase":
		await _run_tb_showcase()
	elif qa_mode == "tb-sleep-restore":
		await _run_tb_sleep_restore()
	elif qa_mode == "tb-g29-fallback":
		await _run_tb_g29_fallback()
	else:
		push_error("Track B unknown qa_mode: " + qa_mode)
		quit(2)


func _on_frame_hook() -> void:
	var now := Time.get_ticks_usec()
	if _clip_active:
		var dt := float(now - _clip_prev_us) / 1000000.0 if _clip_prev_us > 0 else 0.016
		_clip_prev_us = now
		_clip_accum += clampf(dt, 0.0, 0.1)
		if _clip_accum >= 1.0 / CLIP_FPS:
			_clip_accum -= 1.0 / CLIP_FPS
			var img := root.get_texture().get_image()
			img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(_clip_dir + ("/f_%04d.jpg" % _clip_frame_idx), 0.80)
			_clip_frame_idx += 1


func _aim_player_at_cat(dist_m: float = 1.55) -> void:
	if cat == null:
		return
	var cpos := cat.global_position
	var side := Vector3(sin(cat.rotation.y + 0.55), 0.0, cos(cat.rotation.y + 0.55)).normalized()
	var target_p := cpos + side * dist_m
	target_p.x = clampf(target_p.x, -11.5, -1.2)
	target_p.z = clampf(target_p.z, -6.5, -0.8)
	target_p.y = pilot.global_position.y
	pilot.global_position = target_p
	var eye: Vector3 = pilot.global_position + Vector3(0.0, 1.56, 0.0)
	var look: Vector3 = cat.pet_focus() - eye
	pilot.rotation.y = atan2(-look.x, -look.z)
	var horiz := maxf(Vector2(look.x, look.z).length(), 0.001)
	pilot.pitch = clampf(atan2(look.y, horiz), -1.15, 0.9)
	if pilot.head != null:
		pilot.head.rotation.x = pilot.pitch
	await process_frame
	await process_frame


func _snap_real_cam(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg(out_dir + "/" + fname, 0.90)


func _start_master_audio_rec() -> void:
	_audio_rec = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, _audio_rec)
	_audio_rec_idx = AudioServer.get_bus_effect_count(0) - 1
	_audio_rec.set_recording_active(true)


func _stop_master_audio_rec(wav_path: String) -> Dictionary:
	var info := {"saved": false, "durationSec": 0.0}
	if _audio_rec == null:
		return info
	_audio_rec.set_recording_active(false)
	var rec := _audio_rec.get_recording()
	if _audio_rec_idx >= 0 and _audio_rec_idx < AudioServer.get_bus_effect_count(0):
		AudioServer.remove_bus_effect(0, _audio_rec_idx)
	_audio_rec = null
	_audio_rec_idx = -1
	if rec != null and rec.data.size() > 0:
		var err := rec.save_to_wav(wav_path)
		if err == OK:
			var bps := 2 * (2 if rec.stereo else 1)
			info["saved"] = true
			info["durationSec"] = snapped(float(rec.data.size()) / float(max(1, rec.mix_rate * bps)), 0.02)
	return info


func _wait_and_collect_anims(sec: float, log_arr: Array[String], stop_when_state: String = "") -> void:
	var t := 0.0
	while t < sec:
		await process_frame
		_on_frame_hook()
		t += 1.0 / 60.0
		var an := str(cat.current_anim)
		if not an.is_empty() and (log_arr.is_empty() or log_arr[-1] != an):
			log_arr.append(an)
		if not stop_when_state.is_empty() and cat.state == stop_when_state and t > 0.25:
			break


func _read_eyelid_deg() -> Dictionary:
	var skel := _find_skeleton(cat)
	if skel == null:
		return {}
	var idx_l := skel.find_bone("eyelid.L")
	var idx_r := skel.find_bone("eyelid.R")
	if idx_l < 0 or idx_r < 0:
		return {}
	var rl := skel.get_bone_pose_rotation(idx_l).get_euler()
	var rr := skel.get_bone_pose_rotation(idx_r).get_euler()
	var rest_l := skel.get_bone_rest(idx_l).basis.get_rotation_quaternion().get_euler()
	var delta_l := (skel.get_bone_rest(idx_l).basis.get_rotation_quaternion().inverse() * skel.get_bone_pose_rotation(idx_l)).get_euler()
	return {
		"poseL_deg": [snapped(rad_to_deg(rl.x), 0.1), snapped(rad_to_deg(rl.y), 0.1), snapped(rad_to_deg(rl.z), 0.1)],
		"poseR_deg": [snapped(rad_to_deg(rr.x), 0.1), snapped(rad_to_deg(rr.y), 0.1), snapped(rad_to_deg(rr.z), 0.1)],
		"deltaFromRestL_deg": [snapped(rad_to_deg(delta_l.x), 0.1), snapped(rad_to_deg(delta_l.y), 0.1), snapped(rad_to_deg(delta_l.z), 0.1)],
		"restL_deg": [snapped(rad_to_deg(rest_l.x), 0.1), snapped(rad_to_deg(rest_l.y), 0.1), snapped(rad_to_deg(rest_l.z), 0.1)],
	}


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


func _run_tb_showcase() -> void:
	await _capture_mouse()
	var init_dbg: Dictionary = cat.get_debug_dict()
	var anim_log: Array[String] = []
	var checks := {}

	# Clear space on living room oak floor so lying collider raycast has unobstructed room
	cat.global_position = Vector3(-5.15, 2.68, -2.25)
	cat.force_state("idle", 12.0)
	await _aim_player_at_cat(1.35)
	await _wait_and_collect_anims(0.8, anim_log)
	var eyelid_awake := _read_eyelid_deg()
	await _snap_real_cam("tb_01_day_idle_standing.jpg")

	# Start dynamic Master-audio clip for walk -> sit -> caress -> lie -> true sleep -> wake -> rise!
	_clip_dir = out_dir + "/clip_frames"
	DirAccess.make_dir_recursive_absolute(_clip_dir)
	_clip_frame_idx = 0
	_clip_accum = 0.0
	_clip_prev_us = Time.get_ticks_usec()
	_clip_active = true
	_start_master_audio_rec()

	# 1. Walk + Turn-in-place (real NavAgent indoors)
	var d0 := float(cat.stats.get("distanceWalkedM", 0.0))
	cat.command_walk_to_pos(Vector3(-3.85, 2.68, -3.10), "roam")
	await _wait_and_collect_anims(3.2, anim_log, "sit")
	var walked_m: float = snapped(float(cat.stats.get("distanceWalkedM", 0.0)) - d0, 0.01)
	await _aim_player_at_cat(1.20)

	# 2. Sit + Caress_sit + Autonomous Groom (Lick/Scratching)
	cat._enter_state("sit", 12.0)
	await _wait_and_collect_anims(1.4, anim_log, "sit")
	cat.pet_cooldown = 0.0
	await _aim_player_at_cat(1.15)
	var pet_sit_res: Dictionary = cat.try_pet(pilot.global_position + Vector3(0, 1.56, 0), (cat.pet_focus() - (pilot.global_position + Vector3(0, 1.56, 0))).normalized(), false)
	var pet_sit_anim := str(cat.current_anim)
	await _wait_and_collect_anims(1.2, anim_log)
	await _snap_real_cam("tb_02_sit_caress.jpg")

	# Trigger autonomous grooming naturally via cooldown elapsed
	cat._groom_cooldown = 0.0
	cat.state_timer = 2.5
	cat.state_duration = 12.0
	cat._posture_pet_playing = false
	await _wait_and_collect_anims(1.5, anim_log)
	var groom_observed := int(cat.stats.get("groomsPlayed", 0)) >= 1 or anim_log.any(func(a): return "Lick" in a or "Scratch" in a)

	# 3. Sit -> Rest (Lie side/belly) + Caress_lie
	cat._enter_state("rest", 12.0)
	await _wait_and_collect_anims(2.0, anim_log, "rest")
	var rest_state := cat.state
	cat.pet_cooldown = 0.0
	await _aim_player_at_cat(1.15)
	var pet_lie_res: Dictionary = cat.try_pet(pilot.global_position + Vector3(0, 1.56, 0), (cat.pet_focus() - (pilot.global_position + Vector3(0, 1.56, 0))).normalized(), false)
	var pet_lie_anim := str(cat.current_anim)
	await _wait_and_collect_anims(1.2, anim_log)

	# 4. Rest -> TRUE SLEEP (closed eyelids!)
	cat._enter_state("sleep", 30.0)
	await _wait_and_collect_anims(2.0, anim_log, "sleep")
	await _wait_and_collect_anims(0.8, anim_log)
	var sleep_state := cat.state
	var sleep_anim := str(cat.current_anim)
	var eyelid_sleep := _read_eyelid_deg()
	await _aim_player_at_cat(0.95)
	await _snap_real_cam("tb_03_true_sleep_closeup.jpg")

	# Pet during sleep (gentle purr without waking!)
	cat.pet_cooldown = 0.0
	var pet_sleep_res: Dictionary = cat.try_pet(pilot.global_position + Vector3(0, 1.56, 0), (cat.pet_focus() - (pilot.global_position + Vector3(0, 1.56, 0))).normalized(), false)

	# Native KEY_F5 save WHILE IN TRUE SLEEP!
	await _tap(KEY_F5)
	await _wait_and_collect_anims(0.6, anim_log)
	var saved_sleep := cat.serialize()

	# 5. Wake & Rise (sleep -> idle)
	cat._enter_state("idle", 12.0)
	await _wait_and_collect_anims(3.2, anim_log, "idle")
	var risen_state := cat.state
	var eyelid_risen := _read_eyelid_deg()
	await _aim_player_at_cat(1.25)
	await _snap_real_cam("tb_04_woke_and_risen.jpg")

	# Stop dynamic clip & audio recording
	_clip_active = false
	var clip_audio := _stop_master_audio_rec(out_dir + "/clip_audio.wav")

	# 6. Mid-transition interrupt safety (start idle->sleep, interrupt to idle mid-way)
	cat._enter_state("sleep", 20.0)
	await _wait_and_collect_anims(0.45, anim_log)
	var interrupt_mid := cat.state
	cat._enter_state("idle", 10.0)
	await _wait_and_collect_anims(3.5, anim_log, "idle")
	var interrupt_final := cat.state

	var dl_sleep: Array = eyelid_sleep.get("deltaFromRestL_deg", [0.0, 0.0, 0.0])
	var eyelid_closed_in_sleep: bool = absf(float(dl_sleep[0])) > 20.0 or absf(float(dl_sleep[1])) > 20.0 or absf(float(dl_sleep[2])) > 20.0

	checks["matureBodyLoaded"] = str(init_dbg.get("g30SleepAssetStatus")) == "MATURE_BODY_LOADED" and bool(init_dbg.get("matureBodyActive", false))
	checks["bellyAndSideAvailable"] = bool(init_dbg.get("lyingAvailable", false)) and bool(init_dbg.get("bellyLyingAvailable", false))
	checks["walkedOnFloor"] = walked_m >= 0.45 and cat.is_on_floor()
	checks["sitAndCaressSit"] = bool(pet_sit_res.get("accepted")) and ("Caress_sit" in pet_sit_anim)
	checks["restAndCaressLie"] = rest_state == "rest" and bool(pet_lie_res.get("accepted")) and ("Caress_lie" in pet_lie_anim)
	checks["trueSleepEntered"] = sleep_state == "sleep" and ("_sleep" in sleep_anim)
	checks["eyelidsClosedInSleep"] = eyelid_closed_in_sleep
	checks["sleepPetGentlePurr"] = bool(pet_sleep_res.get("accepted")) and str(pet_sleep_res.get("reason")) == "OK_SLEEP_PURR"
	checks["nativeF5SavedTrueSleep"] = str(saved_sleep.get("state")) == "sleep" and bool(saved_sleep.get("sideLying", false))
	checks["wokeAndRisenToIdle"] = risen_state == "idle"
	checks["midTransitionInterruptSafe"] = interrupt_mid == "lie_down" and interrupt_final == "idle"
	checks["clipRecorded"] = _clip_frame_idx >= 80 and bool(clip_audio.get("saved", false))

	var all_pass := true
	for k in checks.keys():
		if not bool(checks[k]):
			all_pass = false

	_write_json("tb_showcase.json", {
		"pass": all_pass,
		"licenseStatus": "AUTHORIZED_TRIAL",
		"checks": checks,
		"groomObserved": groom_observed,
		"walkedM": walked_m,
		"animsObserved": anim_log,
		"eyelidAwake": eyelid_awake,
		"eyelidSleep": eyelid_sleep,
		"eyelidRisen": eyelid_risen,
		"savedSleepSnapshot": saved_sleep,
		"clipFrames": _clip_frame_idx,
		"clipAudio": clip_audio,
		"finalCatDebug": cat.get_debug_dict(),
	})
	await app.request_game_exit()
	quit(0 if all_pass else 1)


func _run_tb_sleep_restore() -> void:
	await _tap(KEY_F9)
	await _pause(0.90)
	var dbg: Dictionary = cat.get_debug_dict() if cat != null else {}
	var eyelid_restored := _read_eyelid_deg()
	var ok: bool = (
		cat != null
		and bool(dbg.get("matureBodyActive", false))
		and str(dbg.get("state", "")) == "sleep"
		and ("_sleep" in str(dbg.get("currentAnim", "")))
		and int(cat.stats.get("petAccepted", 0)) >= 1
		and bool(cat.is_on_floor())
	)
	_write_json("tb_sleep_restore.json", {
		"pass": ok,
		"eyelidRestored": eyelid_restored,
		"catDebug": dbg,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)


func _run_tb_g29_fallback() -> void:
	await _tap(KEY_F9)
	await _pause(0.90)
	var dbg: Dictionary = cat.get_debug_dict() if cat != null else {}
	var ok: bool = (
		cat != null
		and (not bool(dbg.get("g30Enabled", true)))
		and (not bool(dbg.get("matureBodyActive", true)))
		and str(dbg.get("g30SleepAssetStatus", "")) == "DISABLED"
		and str(dbg.get("state", "")) == "sit"
		and str(dbg.get("chirpStreamPath", "")).ends_with("cat_chirp.wav")
		and int(cat.stats.get("petAccepted", 0)) >= 1
		and bool(cat.is_on_floor())
	)
	_write_json("tb_g29_fallback.json", {
		"pass": ok,
		"catDebug": dbg,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)
