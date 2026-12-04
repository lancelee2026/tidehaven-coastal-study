extends "verify_g141_cat.gd"

func _smoke() -> void:
	await _record("render")
	var cat = game.cat_companion
	if "--g15-voice-only" in OS.get_cmdline_user_args():
		var voice: AudioStreamPlayer3D = cat.chirp_audio
		_tap_source("meow", voice)
		players["meow"] = voice
		_add_capture("master", 0)
		cat.force_state("idle", 30)
		cat.global_position = Vector3(-4.24,2.68,-1.45)
		_pose(COTTAGE_EYE, cat.pet_focus())
		await _settle(1.4)
		_clear_captures()
		cat._play_chirp_if_ready()
		await _settle(2.0)
		_save_mix("controlled-night-meow")
		return
	var rig: Skeleton3D = cat.glb_instance.find_children("*","Skeleton3D",true,false)[0]
	_add_capture("master", 0)
	var home := Vector3(-3.45,2.68,-1.45)
	for yaw in [0.0,-PI*.5]:
		cat.global_position = home
		cat.rotation.y = yaw
		cat.force_state("idle",30)
		_pose(Vector3(-4.14,3.29,-2.31), home + Vector3(-.55,.13,0))
		await _settle(.3)
		var start: int = Time.get_ticks_msec()
		var samples := []
		cat.command_walk_to_pos(home + Vector3(-1.48,0,0))
		while Time.get_ticks_msec() - start < 2800:
			await process_frame
			samples.append(_frame(cat,rig))
		evidence["turn_%d" % roundi(rad_to_deg(yaw))] = samples

	cat.force_state("sit",30)
	cat.global_position = Vector3(-4.24,2.68,-1.45)
	cat.rotation.y = -0.8
	_pose(COTTAGE_EYE,cat.pet_focus())
	var before: int = cat.stats.petAccepted
	var yaw_before: float = cat.rotation.y
	await _settle(.5)
	_clear_captures()
	await _tap(KEY_E)
	await _settle(5.7)
	_save_mix("night-pet")
	evidence["pet"] = {"accepted":cat.stats.petAccepted-before,"yaw_before":yaw_before,"yaw_after":cat.rotation.y,"state":cat.state}
	await _snapshot("night-pet")
	cat.force_state("idle",30)
	cat.global_position = home
	cat.rotation.y = PI*.5
	cat.rng.seed = 20260404
	cat.chirp_cooldown = 0.0
	before = cat.stats.chirpsPlayed
	_clear_captures()
	cat.command_walk_to_pos(Vector3(-4.55,2.68,-1.45),"approach")
	await _settle(4.3)
	_save_mix("night-approach")
	evidence["approach"] = {"calls":cat.stats.chirpsPlayed-before,"voice_db":cat.chirp_audio.volume_db}
