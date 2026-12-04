extends "verify_g13_quality.gd"
## Native diagnostic. Taps precede shared outdoor filtering. Master is the final mix.

const PAWS := ["paw3_L", "paw3_R", "feet_L", "feet_R"]
const JOINTS := ["leg1_L", "leg2_L", "leg3_L", "leg1_R", "leg2_R", "leg3_R"]
var captures := {}
var players := {}


func _smoke() -> void:
	await _record("render")
	var cat = game.cat_companion
	var env = game.audio_env
	players = {"surf": env.ocean_player, "wind": env.wind_player, "rain": env.rain_ext_player,
		"glass": env.rain_glass_player, "hearth": env.hearth_player,
		"purr": cat.purr_audio, "meow": cat.chirp_audio}
	for label in players:
		_tap_source(label, players[label])
	_add_capture("master", 0)
	if "--g141-pet-only" in OS.get_cmdline_user_args():
		await _pet_mix(cat)
		return
	_pose(COTTAGE_EYE, COTTAGE_LOOK)
	cat.force_state("idle", 100)
	game.worlds.set_door_open_by_id("cottage_front_door", false)
	game.worlds.sea_window_open = false
	game.worlds.set_hearth_enabled(false)
	game.lighting.set_weather("day")
	await _sound("day-closed", 3.0)
	game.worlds.set_hearth_enabled(true)
	await _sound("day-hearth", 3.0)
	game.worlds.set_hearth_enabled(false)
	game.lighting.set_weather("overcast")
	await _sound("overcast-closed", 3.0)
	game.lighting.set_weather("night")
	await _sound("night-closed", 3.0)
	game.worlds.sea_window_open = true
	await _sound("night-window-open", 3.0)
	game.worlds.sea_window_open = false
	game.worlds.set_door_open_by_id("cottage_front_door", true)
	await _sound("night-door-open", 3.0)
	game.worlds.set_door_open_by_id("cottage_front_door", false)
	# Real ambience lifecycle with controlled water-blend input. Traversal belongs to independent QA.
	var update = func():
		env.update_environment(1.0 / 60.0, "day", false, false, false, false, true, 1.0)
	game.set_process(false)
	for i in 120:
		update.call()
		await process_frame
	if is_instance_valid(env.reef_ambience):
		players["reef"] = env.reef_ambience
		_tap_source("reef", env.reef_ambience)
	await _sound("submerged-fixture", 2.5, 0.0)
	game.set_process(true)
	game.lighting.set_weather("day")
	await _sound("returned-dry", 3.0, 2.5)

	var rig: Skeleton3D = cat.glb_instance.find_children("*", "Skeleton3D", true, false)[0]
	await _measure_clip(cat, rig)
	await _measure_motion(cat, rig)
	var variant := OS.get_cmdline_user_args()
	if variant.has("--g141-mix-only"):
		return

	await _pet_mix(cat)


func _pet_mix(cat) -> void:
	for weather in ["day", "night"]:
		game.lighting.set_weather(weather)
		cat.pet_cooldown = 0.0
		cat.force_state("sit", 30)
		cat.global_position = Vector3(-4.24, 2.68, -1.45)
		cat.rotation.y = -0.8
		_pose(COTTAGE_EYE, cat.pet_focus())
		await _settle(1.2)
		_clear_captures()
		var before: int = cat.stats.petAccepted
		await _tap(KEY_E)
		var accepted: int = cat.stats.petAccepted - before
		var result := {}
		if accepted == 0:
			var ray: Dictionary = game.player.get_aim_ray()
			result = cat.try_pet(ray["origin"], ray["dir"])
		await _settle(5.7)
		_save_mix(weather + "-pet")
		evidence[weather + "-pet"]["e_accepted"] = accepted
		evidence[weather + "-pet"]["direct_fallback"] = result
		if weather == "night":
			await _snapshot("night-pet")

	# Collect one ordinary approach arrival with the random roll fixed. Player and
	# actor spawn points here are QA setup; motion and arrival run through navigation.
	_pose(COTTAGE_EYE, cat.pet_focus())
	cat.force_state("idle", 30)
	cat.rotation.y = PI * .5
	cat.global_position = Vector3(-3.45, 2.68, -1.45)
	cat.rng.seed = 20260404
	cat.chirp_cooldown = 0.0
	var before: int = cat.stats.chirpsPlayed
	_clear_captures()
	cat.command_walk_to_pos(Vector3(-4.55, 2.68, -1.45), "approach")
	await _settle(4.2)
	_save_mix("approach")
	evidence["approach"]["vocalizations"] = cat.stats.chirpsPlayed - before
	cat.chirp_cooldown = 0.0
	_clear_captures()
	# Deterministic emitter capture. Normal trigger remains probabilistic.
	cat._play_chirp_if_ready()
	await _settle(2.0)
	_save_mix("near-meow")
	_pose(Vector3(-7.7, 4.0, -4.7), cat.pet_focus())
	await _settle(0.5)
	_clear_captures()
	cat.chirp_cooldown = 0.0
	cat._play_chirp_if_ready()
	await _settle(2.0)
	_save_mix("far-meow")
	for label in players:
		var p = players[label]
		p.bus = AudioServer.get_bus_send(AudioServer.get_bus_index(p.bus))


func _tap_source(label: String, player: Node) -> void:
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, "G141_" + label)
	AudioServer.set_bus_send(index, player.bus)
	player.bus = AudioServer.get_bus_name(index)
	_add_capture(label, index)


func _add_capture(label: String, index: int) -> void:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 7.0
	AudioServer.add_bus_effect(index, capture)
	captures[label] = capture


func _clear_captures() -> void:
	for c in captures.values():
		c.clear_buffer()


func _sound(label: String, duration: float, settle: float = 1.3) -> void:
	await _settle(settle)
	_clear_captures()
	await _settle(duration)
	_save_mix(label)


func _save_mix(label: String) -> void:
	var sources := {}
	for key in captures:
		var capture: AudioEffectCapture = captures[key]
		var frames := capture.get_buffer(capture.get_frames_available())
		var pcm := PackedByteArray()
		pcm.resize(frames.size() * 4)
		var power := 0.0
		var peak := 0.0
		for i in frames.size():
			var frame := frames[i]
			pcm.encode_s16(i * 4, int(clampf(frame.x, -1.0, 1.0) * 32767.0))
			pcm.encode_s16(i * 4 + 2, int(clampf(frame.y, -1.0, 1.0) * 32767.0))
			power += frame.length_squared() * 0.5
			peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
		var rms := linear_to_db(maxf(sqrt(power / maxf(float(frames.size()), 1.0)), 1.0e-8))
		if frames.size() > 0 and (rms > -75.0 or key == "master"):
			var wave := AudioStreamWAV.new()
			wave.mix_rate = int(AudioServer.get_mix_rate())
			wave.stereo = true
			wave.format = AudioStreamWAV.FORMAT_16_BITS
			wave.data = pcm
			wave.save_to_wav(output.path_join(label + "-" + key + ".wav"))
		var rec := {"frames": frames.size(), "rms_dbfs":rms, "peak":peak}
		if key in players:
			var p = players[key]
			rec.merge({"length_s":p.stream.get_length() if p.stream else 0.0,
				"format":p.stream.format, "loop_end_frames":p.stream.loop_end,
				"stream_rate_hz":p.stream.mix_rate,
				"position_s":p.get_playback_position(), "db":p.volume_db,
				"playing":p.playing, "send":AudioServer.get_bus_send(AudioServer.get_bus_index(p.bus)),
				"pos_m":str(p.global_position) if p is Node3D else "2D"})
		sources[key] = rec
	evidence[label] = {"listener_m":str(game.player.camera.global_position),
		"acoustics":game.audio_env.last_state.duplicate(), "sources":sources}


func _v(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


func _frame(cat, rig: Skeleton3D) -> Dictionary:
	var feet := {}
	for bone in PAWS:
		var at := rig.to_global(rig.get_bone_global_pose(rig.find_bone(bone)).origin)
		feet[bone] = {"world":_v(at),"body":_v(cat.to_local(at))}
	return {"phase_sec":cat.anim_player.current_animation_position, "feet":feet,
		"root":_v(cat.global_position),"yaw":cat.rotation.y,"actual_mps":_v(cat.get_real_velocity()),
		"requested_mps":_v(cat.velocity),"floor":cat.is_on_floor(),
		"collisions":cat.get_slide_collision_count(),"clip":cat.current_anim,
		"scale":cat.anim_player.speed_scale,"time_us":Time.get_ticks_usec()}


func _measure_clip(cat, rig: Skeleton3D) -> void:
	cat.set_physics_process(false)
	var out := {}
	for clip in ["walk", "turn_left", "turn_right"]:
		var anim: Animation = cat.anim_player.get_animation(clip)
		cat.anim_player.stop()
		cat.anim_player.speed_scale = 0.0
		cat.anim_player.play(clip)
		cat.anim_player.advance(0)
		var samples := []
		for i in 61:
			cat.anim_player.seek(anim.length * i / 60.0, true)
			rig.force_update_all_bone_transforms()
			var frame := _frame(cat, rig)
			var joints := {}
			for bone in JOINTS + ["CONTROLLER"]:
				var idx := rig.find_bone(bone)
				var q := rig.get_bone_pose_rotation(idx)
				joints[bone] = {"p":_v(rig.get_bone_pose_position(idx)), "q":[q.x,q.y,q.z,q.w]}
			frame["local_joint_tracks"] = joints
			samples.append(frame)
		out[clip] = {"duration_s":anim.length, "samples":samples}
	evidence["standalone_clips"] = out
	cat.anim_player.stop()
	cat.force_state("idle", 30)
	cat.set_physics_process(true)


func _measure_motion(cat, rig: Skeleton3D) -> void:
	var home := Vector3(-3.45, 2.68, -1.45)
	var results := {}
	game.lighting.set_weather("day")
	for label in ["walk-side", "approach-rear", "turn-90", "turn-180", "obstacle"]:
		cat.global_position = home
		cat.rotation.y = 0.0 if label == "turn-90" else (-0.5 * PI if label == "turn-180" else 0.5 * PI)
		cat.force_state("idle", 30)
		await _settle(.20)
		var obstacle: StaticBody3D
		if label == "obstacle":
			obstacle = StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(.10, 1.0, .7)
			shape.shape = box
			obstacle.add_child(shape)
			game.add_child(obstacle)
			obstacle.global_position = home + Vector3(-.50,.25,0)
		var target := home + Vector3(-1.48,0,0)
		var requested: bool = cat.command_walk_to_pos(target, "approach" if label == "approach-rear" else "roam")
		var samples := []
		var start := Time.get_ticks_msec()
		var captured := false
		while Time.get_ticks_msec() - start < (3500 if label == "approach-rear" else 2450):
			var at: Vector3 = cat.global_position
			var view: Vector3 = cat.global_basis.x * 1.0 + cat.global_basis.z * (.85 if label == "approach-rear" else .15)
			_pose(at + view + Vector3.UP * .52, at + Vector3.UP * .13)
			await process_frame
			samples.append(_frame(cat, rig))
			if not captured and label in ["walk-side", "approach-rear"] and Time.get_ticks_msec() - start > 930:
				await _snapshot(label)
				captured = true
		if is_instance_valid(obstacle):
			obstacle.queue_free()
		results[label] = {"target":_v(target), "requested":requested,"samples":samples}
	evidence["navigation"] = results
