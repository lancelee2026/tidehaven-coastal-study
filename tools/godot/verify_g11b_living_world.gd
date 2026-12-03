extends SceneTree
## One normal keyboard/mouse route on the native gameplay viewport.
## No pose setters, economy injection or recorded video.

class Route extends "res://scripts/g08_validation.gd":
	const SHORE_RETURN := [Vector3(-4.0,0,6.5), Vector3(-6.62,0,4.07)]
	const CONCH := "reef_canyon_conch_01"

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _wait_frames(28)
		if host.life_ui.is_dialogue_open():
			await _click(_button(host.life_ui.dialogue_choices,"略过"))
		await _await_scene()
		match check_mode:
			"g11b_near_night":
				await _near_night()
				await _finish_g07()
				return
			"g11b_cafe_night":
				await _cafe_night()
				await _finish_g07()
				return
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		await _wait_frames(80)
		await _aim_player_via_mouse_motion(Vector3(-6.25,3.65,-5.50),10)
		await _shot("04-cottage-rain")
		await _tap_key(KEY_R)

		if not await _depart() or not await _follow(STREET):
			await _finish_g07()
			return
		await _walk(Vector3(5.05,0,-9.3),0.35,7.0)
		await _aim_player_via_mouse_motion(Vector3(0.65,3.7,-3.1),10)
		await _shot("01-grounded-coast")
		if not await _follow([STREET[2],STREET[1],STREET[0]]) or not await _enter_water():
			await _finish_g07()
			return
		if not await _walk(Vector3(37.80,0,10.43),0.42,18.0):
			_mark("reached_shallow_reef",false)
			await _finish_g07()
			return
		await _hold_key_sec(KEY_CTRL,0.68)
		if not _mark("dove_to_shallow_reef",host.player.water_mode == host.player.WaterMode.SUBMERGED):
			await _finish_g07()
			return
		await _aim_player_via_mouse_motion(Vector3(56,-3.6,10.1),9)
		await _wait_frames(12)
		await _shot("02-sunlit-reef")
		await _sample_water()
		for item in host.foraging.forage_nodes:
			if item.id == CONCH:
				var point: Vector3 = item.pos
				await _move_in_column(point + Vector3(-.57,.62,.20),10.0,.85)
				await _aim_player_via_mouse_motion(point + Vector3(0,.10,0),8)
				await _tap_key(KEY_E)
				_mark("in_world_conch_capture",host.inventory.get_count("reef_conch") == 1)
				break
		await _walk(Vector3(51.15,0,10.1),0.44,13.0)
		await _move_in_column(Vector3(53.7,-5.9,10.35),8.0,1.35)
		await _aim_player_via_mouse_motion(Vector3(70,-9.5,10.4),9)
		await _shot("03-canyon")
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		await _tap_key(KEY_F)
		await _wait_frames(45)
		_mark("rain_night_below_water",host.lighting.current_weather == "night" and host.player.water_mode == host.player.WaterMode.SUBMERGED)
		await _shot("03b-canyon-rain")
		await _tap_key(KEY_F)
		await _hold_key_sec(KEY_SPACE,5.4)
		if not await _follow([Vector3(34,0,10.1),Vector3(12,0,10.1),Vector3(3.2,0,10.2)]):
			_mark("returned_to_shore",false)
			await _finish_g07()
			return
		_mark("returned_to_shore",host.player.water_mode == host.player.WaterMode.LAND)
		if await _follow(SHORE_RETURN) and await _follow(STREET) and _mark("entered_cafe",await _visit("cafe")):
			var town = host.worlds.town
			var resident = host.residents.actors.get("cafe_keeper")
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(-1.02,1.83,-2.18)),9)
			await _shot("05-cafe-glass")
			if resident != null:
				var until := Time.get_ticks_msec() + 4500
				while resident.animation.current_animation != "Think" and Time.get_ticks_msec() < until:
					await _wait_frames(10)
				if _mark("cafe_inherited_activity_playing",resident.animation.current_animation == "Think"):
					await _aim_player_via_mouse_motion(resident.global_position + Vector3.UP*1.42,9)
					await _shot("05b-cafe-activity")
		await _finish_g07()

	func _near_night() -> void:
		if not await _depart() or not await _enter_water():
			return
		if not await _walk(Vector3(37.82,0,10.50),0.43,18.0):
			return
		await _hold_key_sec(KEY_CTRL,0.78)
		await _wait_frames(10)
		var cucumber := Vector3(40.3,-2.94,8.3)
		await _aim_player_via_mouse_motion(cucumber,9)
		await _shot("night-near-light-off")
		await _tap_key(KEY_F)
		await _wait_frames(130)
		_mark("night_near_with_light",host.player.water_mode == host.player.WaterMode.SUBMERGED and host.player.held_torch.visible and host.lighting.current_weather == "night")
		await _shot("night-near-light-on")

	func _cafe_night() -> void:
		if not await _depart() or not await _follow(STREET) or not _mark("entered_cafe",await _visit("cafe")):
			return
		var town = host.worlds.town
		await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(-1.02,1.83,-2.18)),9)
		await _shot("cafe-diffuser")
		var resident = host.residents.actors.get("cafe_keeper")
		if resident == null:
			return
		var until := Time.get_ticks_msec() + 17500
		while resident.animation.current_animation != "Think" and Time.get_ticks_msec() < until:
			await _wait_frames(8)
		evidence["cafe_activity"] = {"clip": resident.animation.current_animation,
			"has_think": resident.animation.has_animation("Think"), "state": resident.state}
		if _mark("cafe_inherited_activity_playing",resident.animation.current_animation == "Think"):
			await _aim_player_via_mouse_motion(resident.global_position + Vector3.UP*1.42,9)
			await _shot("cafe-activity")

	func _sample_water() -> void:
		var times := PackedFloat32Array()
		var start := Time.get_ticks_usec()
		var last := start
		while float(last-start)/1000000.0 < 30.0:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			times.append(float(now-last)/1000.0)
			last = now
		var raw := Array(times)
		times.sort()
		evidence["shallow_reef_sample"] = {
			"seconds": float(last-start)/1000000.0,
			"fps": times.size()*1000000.0/float(last-start),
			"p95_ms": times[floori((times.size()-1)*0.95)],
			"max_ms": times[-1],
			"raw_frame_ms": raw,
		}

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	var runner := Route.new()
	current_scene.add_child(runner)
	var args := OS.get_cmdline_user_args()
	var mode := "g11b_living_world"
	if args.has("--g11b-near-night"):
		mode = "g11b_near_night"
	elif args.has("--g11b-cafe-night"):
		mode = "g11b_cafe_night"
	runner.start_g07(mode,current_scene)
