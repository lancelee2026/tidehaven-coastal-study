extends "../g22/route.gd"
## G30-CAT-LIVING-POLISH Verification Driver:
## 1) Real world-space stance-phase paw-slip measurement BEFORE (old 0.36) vs AFTER (RM-calibrated 0.52)
## 2) Cozy living actions: bowl eat/drink, scratching post, cozy bed sleep + post-wake stretch
## 3) Local-only real player.camera stills + close-up Master-audio dynamic clip.

var cat: CatCompanion = null
var skel: Skeleton3D = null
var _clip_active := false
var _clip_dir := ""
var _clip_frame_idx := 0
var _clip_accum := 0.0
var _clip_prev_us := 0
const CLIP_FPS := 20.0
var _audio_rec: AudioEffectRecord = null
var _audio_rec_idx := -1


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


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
	skel = _find_skeleton(cat) if cat != null else null
	await _run_polish_verify()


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


func _aim_at(target_world: Vector3, cam_pos: Vector3) -> void:
	pilot.global_position = Vector3(cam_pos.x, pilot.global_position.y, cam_pos.z)
	var eye: Vector3 = pilot.global_position + Vector3(0.0, 1.56, 0.0)
	var look: Vector3 = target_world - eye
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
		if rec.save_to_wav(wav_path) == OK:
			var bps := 2 * (2 if rec.stereo else 1)
			info["saved"] = true
			info["durationSec"] = snapped(float(rec.data.size()) / float(max(1, rec.mix_rate * bps)), 0.02)
	return info


func _measure_straight_walk_paw_slip(label: String, capture_mid_still: String = "") -> Dictionary:
	var paw_names: Array[String] = ["claw_f.L", "claw_f.R", "claw_b.L", "claw_b.R"]
	var paw_ids: Array[int] = []
	for pn in paw_names:
		paw_ids.append(skel.find_bone(pn))

	# Clean unobstructed straight walk across oak floor (-6.8, 2.68, -2.25) -> (-3.6, 2.68, -2.25)
	cat.global_position = Vector3(-6.80, 2.68, -2.25)
	cat.rotation.y = -PI * 0.5 # facing +X toward target
	cat.force_state("idle", 8.0)
	await process_frame
	await process_frame

	await _aim_at(Vector3(-5.20, 2.85, -2.25), Vector3(-5.20, 2.68, -0.75))
	cat.command_walk_to_pos(Vector3(-3.60, 2.68, -2.25), "roam")

	var prev_pos: Array[Vector3] = []
	var prev_t_us := Time.get_ticks_usec()
	var slip_samples: Array[float] = []
	var body_speeds: Array[float] = []
	var prev_cat_pos := cat.global_position
	var snapped_mid := false
	var floor_y := 2.68

	for step_i in range(210): # ~3.5s
		await physics_frame
		_on_frame_hook()
		var now_us := Time.get_ticks_usec()
		var dt := clampf(float(now_us - prev_t_us) / 1000000.0, 0.004, 0.05)
		prev_t_us = now_us
		var cat_spd := Vector2(cat.global_position.x - prev_cat_pos.x, cat.global_position.z - prev_cat_pos.z).length() / dt
		prev_cat_pos = cat.global_position

		var cur_pos: Array[Vector3] = []
		for bid in paw_ids:
			var wp := skel.global_transform * skel.get_bone_global_pose(bid).origin
			cur_pos.append(wp)

		# Sample steady straight walk (after initial ramp, while walking at steady pace)
		if prev_pos.size() == cur_pos.size() and cat.state == "roam" and cat_spd > 0.25 and "Walk" in str(cat.current_anim):
			body_speeds.append(cat_spd)
			for pi in range(cur_pos.size()):
				var p0 := prev_pos[pi]
				var p1 := cur_pos[pi]
				# Stance phase: paw planted near oak floor
				if p0.y <= floor_y + 0.032 and p1.y <= floor_y + 0.032:
					var h_slip := Vector2(p1.x - p0.x, p1.z - p0.z).length() / dt
					slip_samples.append(h_slip)
			if not snapped_mid and not capture_mid_still.is_empty() and step_i >= 95:
				snapped_mid = true
				await _snap_real_cam(capture_mid_still)
		prev_pos = cur_pos
		if cat.state != "roam" and step_i > 30:
			break

	slip_samples.sort()
	var mean_slip := 0.0
	for v in slip_samples:
		mean_slip += v
	if not slip_samples.is_empty():
		mean_slip /= float(slip_samples.size())
	var p95_slip := slip_samples[int(clampf(float(slip_samples.size() - 1) * 0.95, 0.0, float(max(0, slip_samples.size() - 1))))] if not slip_samples.is_empty() else 0.0
	var mean_body := 0.0
	for v in body_speeds:
		mean_body += v
	if not body_speeds.is_empty():
		mean_body /= float(body_speeds.size())

	# Stance duration per paw ~ 0.44s -> drift cm per step = mean_slip * 0.44 * 100
	return {
		"label": label,
		"stanceSamples": slip_samples.size(),
		"meanBodySpeedMps": snapped(mean_body, 0.001),
		"meanStancePawSlipMps": snapped(mean_slip, 0.001),
		"p95StancePawSlipMps": snapped(p95_slip, 0.001),
		"estDriftCmPerStep": snapped(mean_slip * 44.0, 0.1),
	}


func _wait_frames_log(sec: float, anim_log: Array[String]) -> void:
	var n := int(ceil(sec * 60.0))
	for _i in range(n):
		await process_frame
		_on_frame_hook()
		var an := str(cat.current_anim)
		if not an.is_empty() and (anim_log.is_empty() or anim_log[-1] != an):
			anim_log.append(an)


func _run_polish_verify() -> void:
	await _capture_mouse()
	var checks := {}
	var anim_log: Array[String] = []

	# Check cozy props mounted
	var props_root: Node = app.worlds.find_child("G30CatCozyProps", true, false)
	var has_bowl := props_root != null and props_root.find_child("CatBowls", true, false) != null
	var has_post := props_root != null and props_root.find_child("CatScratchingPost", true, false) != null
	var has_bed := props_root != null and props_root.find_child("CatBed", true, false) != null
	checks["cozyPropsMounted"] = has_bowl and has_post and has_bed

	# 1A. BEFORE paw-slip baseline (temporarily apply old 0.36 / 1.65 config in memory ONLY for exact A/B measurement!)
	var mb_loc: Dictionary = cat.archetype["matureBody"]["locomotion"]
	var saved_walk_spd = mb_loc["walkSpeedMps"]
	var saved_cycle_spd = mb_loc["walkCycleSpeedMps"]
	var saved_turn_rad = mb_loc["turnCycleRadPerSec"]
	mb_loc["walkSpeedMps"] = 0.36
	mb_loc["walkCycleSpeedMps"] = 0.36
	mb_loc["turnCycleRadPerSec"] = 1.65
	var gait_before := await _measure_straight_walk_paw_slip("BEFORE_old_0.36")

	# 1B. AFTER paw-slip (restore locked production 9f17a9e8 config: 0.44 / 0.52 / 3.81!)
	mb_loc["walkSpeedMps"] = saved_walk_spd
	mb_loc["walkCycleSpeedMps"] = saved_cycle_spd
	mb_loc["turnCycleRadPerSec"] = saved_turn_rad

	_clip_dir = out_dir + "/clip_frames"
	DirAccess.make_dir_recursive_absolute(_clip_dir)
	_clip_frame_idx = 0
	_clip_accum = 0.0
	_clip_prev_us = Time.get_ticks_usec()
	_clip_active = true
	_start_master_audio_rec()

	var gait_after := await _measure_straight_walk_paw_slip("AFTER_calibrated_0.52", "polish_01_gait_closeup.jpg")

	# 2. Bowl Eat / Drink contextual living action
	cat._eat_drink_cooldown = 0.0
	cat.global_position = Vector3(-7.45, 2.68, -2.35)
	cat.force_state("idle", 8.0)
	await _aim_at(Vector3(-7.45, 2.85, -1.20), Vector3(-6.15, 2.68, -2.10))
	cat.command_walk_to_anchor("cat_bowl_spot")
	await _wait_frames_log(3.6, anim_log)
	await _snap_real_cam("polish_02_bowl_eat_drink.jpg")
	var bowl_ok: bool = int(cat.stats.get("eatDrinksPlayed", 0)) >= 1 and anim_log.any(func(a): return "Eat" in a or "Drink" in a)

	# 3. Scratching Post contextual living action
	cat._scratch_cooldown = 0.0
	cat.global_position = Vector3(-2.05, 2.68, -2.35)
	cat.force_state("idle", 8.0)
	await _aim_at(Vector3(-2.05, 3.00, -1.10), Vector3(-3.35, 2.68, -2.05))
	cat.command_walk_to_anchor("cat_scratch_spot")
	await _wait_frames_log(3.6, anim_log)
	await _snap_real_cam("polish_03_scratch_post.jpg")
	var scratch_ok: bool = int(cat.stats.get("scratchesPlayed", 0)) >= 1 and anim_log.any(func(a): return "SharpenClaws" in a)

	# 4. Cozy Bed Sleep -> Post-Wake Natural Stretch!
	cat.global_position = Vector3(-7.55, 2.68, -4.55)
	cat.rotation.y = -0.65
	cat.force_state("sleep", 15.0)
	await _aim_at(Vector3(-7.55, 2.85, -4.55), Vector3(-6.15, 2.68, -3.55))
	await _wait_frames_log(0.8, anim_log)
	await _snap_real_cam("polish_04_bed_sleep.jpg")
	# Force deterministic post-wake stretch check (set prob = 1.0 only for test observation, production default 0.65)
	cat.archetype["behavior"]["postWakeStretchProb"] = 1.0
	cat._enter_state("idle", 12.0)
	await _wait_frames_log(3.8, anim_log)
	await _snap_real_cam("polish_05_post_wake_stretch.jpg")
	var stretch_ok: bool = int(cat.stats.get("stretchesPlayed", 0)) >= 1 and ("CatSimple_Idle_4" in anim_log)

	_clip_active = false
	var clip_audio := _stop_master_audio_rec(out_dir + "/clip_audio.wav")

	var slip_improved: bool = float(gait_after["meanStancePawSlipMps"]) < float(gait_before["meanStancePawSlipMps"]) * 0.75
	checks["pawSlipSignificantlyReduced"] = slip_improved
	checks["bowlEatDrinkObserved"] = bowl_ok
	checks["scratchPostObserved"] = scratch_ok
	checks["postWakeStretchObserved"] = stretch_ok
	checks["clipRecorded"] = _clip_frame_idx >= 80 and bool(clip_audio.get("saved", false))

	var all_pass := true
	for k in checks.keys():
		if not bool(checks[k]):
			all_pass = false

	_write_json("g30_polish_verify.json", {
		"pass": all_pass,
		"checks": checks,
		"gaitBefore": gait_before,
		"gaitAfter": gait_after,
		"slipReductionPct": snapped((1.0 - float(gait_after["meanStancePawSlipMps"]) / maxf(float(gait_before["meanStancePawSlipMps"]), 0.001)) * 100.0, 0.1),
		"animsObserved": anim_log,
		"clipFrames": _clip_frame_idx,
		"clipAudio": clip_audio,
		"finalCatDebug": cat.get_debug_dict(),
	})
	await app.request_game_exit()
	quit(0 if all_pass else 1)
