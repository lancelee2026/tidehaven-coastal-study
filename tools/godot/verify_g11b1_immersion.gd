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
		if OS.get_cmdline_user_args().has("--g11b1-focused"):
			await _check_final_views()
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
		await _sample_frames("shallow_reef_sample")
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
			await _check_cafe()
		await _finish_g07()

	func _check_final_views() -> void:
		if not await _depart() or not await _enter_water():
			return
		if not await _walk(Vector3(37.80,0,10.43),0.42,18.0):
			return
		await _hold_key_sec(KEY_CTRL,0.68)
		if not _mark("final_shallow_reef",host.player.water_mode == host.player.WaterMode.SUBMERGED):
			return
		await _aim_player_via_mouse_motion(Vector3(56,-3.6,10.1),9)
		await _sample_frames("shallow_reef_sample")
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		await _aim_player_via_mouse_motion(Vector3(40.3,-2.94,8.3),9)
		await _shot("night-reef-torch-off")
		await _tap_key(KEY_F)
		await _wait_frames(95)
		_mark("night_reef_torch",host.player.held_torch.visible and host.lighting.current_weather == "night")
		await _shot("night-reef-torch-on")
		await _tap_key(KEY_F)
		await _hold_key_sec(KEY_SPACE,2.6)
		if not await _follow([Vector3(12,0,10.1),Vector3(3.2,0,10.2)]):
			return
		if await _follow(SHORE_RETURN) and await _follow(STREET) and _mark("entered_cafe",await _visit("cafe")):
			await _check_cafe()

	func _check_cafe() -> void:
		var town = host.worlds.town
		var resident = host.residents.actors.get("cafe_keeper")
		if not _mark("rain_night_cafe", resident != null and host.lighting.current_weather == "night"):
			return
		var inside: Vector3 = town.local_to_world("cafe_wharf", Vector3(1.90,0,0.88))
		await _walk(inside,0.24,4.5)
		var aim: Vector3 = resident.global_position + Vector3.UP * 1.48
		await _aim_player_via_mouse_motion(aim,8)
		await _tap_key(KEY_E)
		if host.life_ui.is_dialogue_open():
			_mark("cafe_resident_dialogue", true)
			await _tap_key(KEY_ESCAPE)
		var back: Vector3 = town.local_to_world("cafe_wharf", Vector3(2.68,0,1.57))
		await _walk(back,0.24,3.2)
		aim = resident.global_position.lerp(town.local_to_world("cafe_wharf",Vector3(-1.22,0,-2.23)),0.19)
		aim.y = resident.global_position.y + 1.81
		await _aim_player_via_mouse_motion(aim,10)
		await _shot("05-cafe-rain-resident")
		await _sample_frames("rain_night_cafe_sample")

	func _sample_frames(label: String) -> void:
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
		evidence[label] = {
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
	runner.start_g07("g11b1_immersion",current_scene)
