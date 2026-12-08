extends SceneTree

## SEA-ART-A03 · Real player.camera A02 -> A03 Before/After Stills & Dynamic Audio+Video Capture Tool.
## Uses ONLY the live player.camera + active WorldEnvironment/underwater_env.
## Supports:
##   --a03-tag=<tag>         (default: a02_before)
##   --a03-out=<dir>         (default: /tmp/a03_media)
##   --a03-record-clips=1    (optional: records 2 dynamic player-camera frame sequences + real Godot Master bus WAV via AudioEffectRecord)

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _save_shot(main_scn: Node3D, path: String) -> bool:
	var was_hud := false
	if main_scn.hud_layer != null:
		was_hud = main_scn.hud_layer.visible
		main_scn.hud_layer.visible = false
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = false
	for _i in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if main_scn.hud_layer != null:
		main_scn.hud_layer.visible = was_hud
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = true
	if img == null:
		return false
	return img.save_jpg(path, 0.90) == OK

func _set_pose(main_scn: Node3D, eye_pos: Vector3, look_target: Vector3, submerged: bool, settle_frames: int = 32) -> void:
	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
	p.water_mode = p.WaterMode.SUBMERGED if submerged else p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	p.velocity = Vector3.ZERO
	var head_h: float = 0.66 if submerged else float(p.DEFAULT_EYE_HEIGHT)
	p.head.position = Vector3(0.0, head_h, 0.0)
	p.global_position = Vector3(eye_pos.x, eye_pos.y - head_h, eye_pos.z)
	var d: Vector3 = (look_target - eye_pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	p.camera.position = Vector3.ZERO
	p.camera.rotation = Vector3(0.0, 0.0, 0.0)
	for _i in 45:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break
	for _i in settle_frames:
		await process_frame

func _capture_audio_snapshot(main_scn: Node3D) -> Dictionary:
	var out: Dictionary = {}
	if main_scn.audio_env != null:
		out["audioEnv"] = main_scn.audio_env.last_state.duplicate(true)
		if main_scn.audio_env.ocean_player != null:
			out["oceanSurfDb"] = snappedf(main_scn.audio_env.ocean_player.volume_db, 0.1)
		if main_scn.audio_env.wind_player != null:
			out["windDb"] = snappedf(main_scn.audio_env.wind_player.volume_db, 0.1)
		if main_scn.audio_env.rain_ext_player != null:
			out["rainExtDb"] = snappedf(main_scn.audio_env.rain_ext_player.volume_db, 0.1)
	if main_scn.worlds.coast_life != null:
		var cs: Dictionary = main_scn.worlds.coast_life.get_status()
		out["coastSwellDb"] = cs.get("swellVolumeDb", -80.0)
		out["coastSwellPlaying"] = cs.get("swellAudioPlaying", false)
		out["gullCallsPlayed"] = cs.get("gullCallsPlayed", 0)
	return out

func _record_clip(main_scn: Node3D, clip_dir: String, wav_path: String, segments: Array, fps: int = 15) -> Dictionary:
	DirAccess.make_dir_recursive_absolute(clip_dir)
	var master_idx := AudioServer.get_bus_index("Master")
	var rec_fx := AudioEffectRecord.new()
	var rec_fx_idx := -1
	if master_idx >= 0:
		AudioServer.add_bus_effect(master_idx, rec_fx)
		rec_fx_idx = AudioServer.get_bus_effect_count(master_idx) - 1
		rec_fx.set_recording_active(true)

	var was_hud := false
	if main_scn.hud_layer != null:
		was_hud = main_scn.hud_layer.visible
		main_scn.hud_layer.visible = false
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = false

	var frame_idx := 0
	var dt_step := 1.0 / float(fps)
	var t_start_ms := Time.get_ticks_msec()
	var seg_logs: Array = []

	for seg in segments:
		var w_target := str(seg.get("weather", "day"))
		if main_scn.lighting.current_weather != w_target:
			main_scn.lighting.set_weather(w_target)
		var sub := bool(seg.get("submerged", false))
		var e0: Vector3 = seg["eyeStart"]
		var e1: Vector3 = seg["eyeEnd"]
		var l0: Vector3 = seg["lookStart"]
		var l1: Vector3 = seg["lookEnd"]
		var dur := float(seg.get("durationSec", 4.0))
		var n_frames := maxi(1, int(round(dur * float(fps))))
		var seg_t0 := Time.get_ticks_msec()

		# Initial settle for segment start (quick if continuing same area)
		if bool(seg.get("teleportSettle", false)):
			await _set_pose(main_scn, e0, l0, sub, 10)
			seg_t0 = Time.get_ticks_msec()

		for fi in range(n_frames):
			var u := float(fi) / float(maxi(1, n_frames - 1))
			var su := u * u * (3.0 - 2.0 * u)
			var eye := e0.lerp(e1, su)
			var look := l0.lerp(l1, su)
			var p: CharacterBody3D = main_scn.player
			p.water_mode = p.WaterMode.SUBMERGED if sub else p.WaterMode.LAND
			p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if sub else CharacterBody3D.MOTION_MODE_GROUNDED
			p.velocity = Vector3.ZERO
			var head_h: float = 0.66 if sub else float(p.DEFAULT_EYE_HEIGHT)
			p.head.position = Vector3(0.0, head_h, 0.0)
			p.global_position = Vector3(eye.x, eye.y - head_h, eye.z)
			var d: Vector3 = (look - eye).normalized()
			p.rotation.y = atan2(-d.x, -d.z)
			p.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
			p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
			p.camera.position = Vector3.ZERO
			p.camera.rotation = Vector3.ZERO

			# Pace in real wall-clock time so recorded Master bus audio stays 1:1 synced with video frames!
			var target_ms := seg_t0 + int(round(float(fi + 1) * dt_step * 1000.0))
			await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			if img != null:
				img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
				img.save_jpg(clip_dir.path_join("f_%04d.jpg" % frame_idx), 0.86)
				frame_idx += 1
			while Time.get_ticks_msec() < target_ms:
				await process_frame

		seg_logs.append({"name": str(seg.get("name", "seg")), "weather": w_target, "frames": n_frames, "audio": _capture_audio_snapshot(main_scn)})

	var wall_sec := float(Time.get_ticks_msec() - t_start_ms) / 1000.0
	var wav_saved := false
	var wav_duration := 0.0
	if rec_fx_idx >= 0 and master_idx >= 0:
		rec_fx.set_recording_active(false)
		var recording: AudioStreamWAV = rec_fx.get_recording()
		AudioServer.remove_bus_effect(master_idx, rec_fx_idx)
		if recording != null:
			wav_duration = recording.get_length()
			wav_saved = (recording.save_to_wav(wav_path) == OK)

	if main_scn.hud_layer != null:
		main_scn.hud_layer.visible = was_hud
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = true

	return {
		"frames": frame_idx,
		"fps": fps,
		"wallSec": snappedf(wall_sec, 0.01),
		"wavSaved": wav_saved,
		"wavDurationSec": snappedf(wav_duration, 0.02),
		"wavPath": wav_path,
		"segments": seg_logs,
	}

func _run() -> void:
	var tag := _arg_val("--a03-tag=", "a02_before")
	var out_dir := _arg_val("--a03-out=", "/tmp/a03_media")
	var record_clips := _arg_val("--a03-record-clips=", "0") == "1"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 28:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")
	main_scn.player.benchmark_override = true

	# Ensure dinghy mounts cleanly when visiting berth
	var shots := [
		{"id": "01_cove_surf_day", "weather": "day", "submerged": false, "eye": Vector3(0.4, 2.25, 9.8), "look": Vector3(15.5, -0.10, -1.2)},
		{"id": "02_cove_rocks_surf_closeup", "weather": "day", "submerged": false, "eye": Vector3(6.8, 1.50, 1.8), "look": Vector3(11.6, 0.05, -4.0)},
		{"id": "03_cove_rain_night_outdoor", "weather": "night", "submerged": false, "eye": Vector3(0.4, 2.25, 9.8), "look": Vector3(15.5, -0.10, -1.2)},
		{"id": "04_cottage_rain_night_indoor", "weather": "night", "submerged": false, "eye": Vector3(-5.05, 4.25, -0.85), "look": Vector3(6.5, 3.45, 2.2)},
		{"id": "05_wreck_aft_hold", "weather": "day", "submerged": true, "eye": Vector3(69.55, -26.15, 59.45), "look": Vector3(66.2, -26.35, 60.55)},
		{"id": "06_boat_waterline_berth", "weather": "day", "submerged": false, "eye": Vector3(14.3, 1.55, -20.6), "look": Vector3(17.5, 0.02, -23.8)},
		{"id": "07_scuba_bubbles_mask", "weather": "day", "submerged": true, "scuba": true, "eye": Vector3(35.8, -2.05, 7.2), "look": Vector3(40.8, -2.35, 5.2)},
	]

	var meta := {
		"tag": tag,
		"kind": "REAL_PLAYER_CAMERA_FIXED_POSE_AND_DYNAMIC_MEDIA_NOT_MANUAL_PLAYTEST",
		"a01Enabled": bool(main_scn.worlds.sea_art_a01_enabled),
		"a02Enabled": bool(main_scn.worlds.sea_art_a02_enabled),
		"a03Enabled": bool(main_scn.worlds.get("sea_art_a03_enabled")) if main_scn.worlds.get("sea_art_a03_enabled") != null else false,
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"fov": main_scn.player.camera.fov,
		"shots": [],
		"clips": {},
	}

	for s in shots:
		if main_scn.lighting.current_weather != str(s["weather"]):
			main_scn.lighting.set_weather(str(s["weather"]))
			for _i in 20:
				await process_frame
		var want_scuba := bool(s.get("scuba", false))
		if main_scn.audio_env != null and main_scn.audio_env.scuba_gear_mode != want_scuba:
			main_scn.audio_env.set_scuba_mode(want_scuba)
		await _set_pose(main_scn, s["eye"], s["look"], bool(s["submerged"]), 42 if want_scuba else 32)
		if want_scuba and main_scn.worlds.dive_experience != null:
			# Let one scuba breath surge trigger naturally
			for _i in 65:
				await process_frame
		var fname := "%s_%s.jpg" % [tag, s["id"]]
		var ok := await _save_shot(main_scn, out_dir.path_join(fname))
		meta["shots"].append({
			"id": s["id"],
			"file": fname,
			"weather": s["weather"],
			"submerged": s["submerged"],
			"ok": ok,
			"audio": _capture_audio_snapshot(main_scn),
		})

	if main_scn.audio_env != null and main_scn.audio_env.scuba_gear_mode:
		main_scn.audio_env.set_scuba_mode(false)

	if record_clips:
		# Clip 1 (~14s): Day cove surf + rock splash -> rain-night outdoor storm surf -> warm cozy indoor rain-night cottage (with REAL Godot Master bus audio!)
		main_scn.lighting.set_weather("day")
		await _set_pose(main_scn, Vector3(0.4, 2.25, 9.8), Vector3(15.5, -0.10, -1.2), false, 30)
		var clip1 := await _record_clip(
			main_scn,
			out_dir.path_join(tag + "_clip1_frames"),
			out_dir.path_join(tag + "_clip1_audio.wav"),
			[
				{"name": "day_cove_surf_pan", "weather": "day", "submerged": false, "durationSec": 5.0, "eyeStart": Vector3(0.4, 2.25, 9.8), "eyeEnd": Vector3(4.8, 1.85, 4.6), "lookStart": Vector3(15.5, -0.10, -1.2), "lookEnd": Vector3(12.2, 0.0, -4.1)},
				{"name": "rain_night_outdoor_surf", "weather": "night", "submerged": false, "durationSec": 4.5, "eyeStart": Vector3(4.8, 1.85, 4.6), "eyeEnd": Vector3(0.8, 2.20, 8.8), "lookStart": Vector3(12.2, 0.0, -4.1), "lookEnd": Vector3(14.8, -0.05, -0.8)},
				{"name": "rain_night_indoor_cottage", "weather": "night", "submerged": false, "teleportSettle": true, "durationSec": 4.5, "eyeStart": Vector3(-5.25, 4.25, -0.95), "eyeEnd": Vector3(-4.75, 4.25, -0.75), "lookStart": Vector3(6.5, 3.45, 2.2), "lookEnd": Vector3(8.5, 3.15, 1.4)},
			],
			15
		)
		meta["clips"]["coast_surf_day_to_rain_night"] = clip1

		# Clip 2 (~12s): Dinghy waterline bob at berth -> Point Reyes breached aft hold swim-through!
		main_scn.lighting.set_weather("day")
		await _set_pose(main_scn, Vector3(14.1, 1.55, -20.5), Vector3(17.5, 0.02, -23.8), false, 30)
		var clip2 := await _record_clip(
			main_scn,
			out_dir.path_join(tag + "_clip2_frames"),
			out_dir.path_join(tag + "_clip2_audio.wav"),
			[
				{"name": "boat_waterline_berth", "weather": "day", "submerged": false, "durationSec": 4.5, "eyeStart": Vector3(14.1, 1.55, -20.5), "eyeEnd": Vector3(15.6, 1.25, -21.2), "lookStart": Vector3(17.5, 0.02, -23.8), "lookEnd": Vector3(18.1, -0.02, -23.7)},
				{"name": "wreck_aft_hold_swim", "weather": "day", "submerged": true, "teleportSettle": true, "durationSec": 7.5, "eyeStart": Vector3(70.1, -26.05, 59.35), "eyeEnd": Vector3(67.25, -26.15, 60.05), "lookStart": Vector3(66.2, -26.35, 60.55), "lookEnd": Vector3(65.9, -26.25, 60.25)},
			],
			15
		)
		meta["clips"]["wreck_and_boat_dynamic"] = clip2

	if main_scn.worlds.get("sea_art_a03") != null:
		meta["a03Summary"] = main_scn.worlds.sea_art_a03.summary

	var f := FileAccess.open(out_dir.path_join(tag + "_meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	print("A03_CAPTURE_DONE tag=%s a03=%s shots=%d clips=%d" % [tag, str(meta["a03Enabled"]), meta["shots"].size(), meta["clips"].size()])

	if main_scn.worlds.get("sea_art_a03") != null: main_scn.worlds.sea_art_a03.stop_for_exit()
	if main_scn.worlds.sea_art_a02 != null: main_scn.worlds.sea_art_a02.stop_for_exit()
	if main_scn.worlds.sea_art_a01 != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
