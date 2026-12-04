extends "qa_g141_motion_mix.gd"

func _smoke() -> void:
	evidence["render"] = {"weather":game.lighting.current_weather,"viewport":str(root.size),"scale":root.scaling_3d_scale}
	var cat = game.cat_companion
	var rig: Skeleton3D = cat.glb_instance.find_children("*","Skeleton3D",true,false)[0]
	_add_capture("master",0)
	game.lighting.set_weather("night")
	var home := Vector3(-3.45,2.68,-1.45)
	var target := home + Vector3(-1.48,0,0)
	for view in ["side","rear"]:
		cat.global_position = home
		cat.rotation.y = -PI * .5 if view == "side" else 0.0
		cat.force_state("idle",30)
		var eye := Vector3(-3.95,3.57,-2.43) if view == "side" else Vector3(-2.58,3.37,-.73)
		_pose(eye, home.lerp(target,.43)+Vector3.UP*.14)
		await _settle(.6)
		await _video(view,cat,rig,target)
	var voice: AudioStreamPlayer3D = cat.chirp_audio
	players["meow"] = voice
	_tap_source("meow",voice)
	var purr: AudioStreamPlayer3D = cat.purr_audio
	players["purr"] = purr
	_tap_source("purr",purr)
	# The camera position is fixed for the sample. Normal approach arrival drives the voice.
	cat.force_state("idle",30)
	cat.global_position = home
	cat.rotation.y = PI*.5
	_pose(Vector3(-3.49,3.62,-1.10), Vector3(-4.25,2.90,-1.45))
	cat.rng.seed = 20260404
	cat.chirp_cooldown = 0.0
	var calls: int = cat.stats.chirpsPlayed
	_clear_captures()
	cat.command_walk_to_pos(Vector3(-4.70,2.68,-1.45),"approach")
	await _settle(4.9)
	_save_mix("cat-approach")
	evidence["approach"] = {"natural_calls":cat.stats.chirpsPlayed-calls, "state":cat.state,
		"end_m":str(cat.global_position),"distance":cat.global_position.distance_to(game.player.global_position)}
	cat.global_position = Vector3(-4.24,2.68,-1.45)
	cat.force_state("sit",30)
	cat.rotation.y = -.8
	_pose(COTTAGE_EYE,cat.pet_focus())
	await _settle(.5)
	var pets: int = cat.stats.petAccepted
	var yaw: float = cat.rotation.y
	_clear_captures()
	await _tap(KEY_E)
	await _settle(5.7)
	_save_mix("cat-pet")
	evidence["pet"] = {"accepted":cat.stats.petAccepted-pets,"yaw_before":yaw,"yaw_after":cat.rotation.y}
