extends SceneTree
## Native A/B camera route. Reads an isolated QA copy of the G10 placement save via F9.

class Route extends "res://scripts/g08_validation.gd":
	const HOUSE := [Vector3(-6.60,0,4.05),Vector3(-6.51,0,1.25),Vector3(-6.51,0,-1.22)]

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _wait_frames(22)
		await _tap_key(KEY_F9)
		await _await_scene()
		if check_mode == "g11_wharf_restore":
			await _check_restored_ramp()
			await _finish_g07()
			return
		if not _mark("loaded_g10_placed_lamp_fixture",host.luminaires.entries.any(func(item): return item.get("ownedByPlayer",false))):
			await _finish_g07()
			return

		_mark("legacy_tower_geometry_removed",int(host.worlds.town.records.cottage.node.get_meta("legacy_scenery_triangles_removed",0)) > 0)
		await _aim_player_via_mouse_motion(Vector3(-7.65,3.85,-5.65),9)
		await _shot("01-cottage-day")
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		await _wait_frames(50)
		for lamp in host.luminaires.entries:
			if not lamp.get("ownedByPlayer",false):
				continue
			await _aim_player_via_mouse_motion(lamp.root.global_position + Vector3.UP*0.28,9)
			var was_on: bool = lamp.enabled
			await _tap_key(KEY_E)
			_mark("player_lamp_switch",lamp.enabled != was_on)
			if not lamp.enabled:
				await _tap_key(KEY_E)
			break
		if check_mode != "g11_baseline":
			await _sample("cottage_rain_cat",32.0)
		await _shot("02-cottage-rain")
		await _tap_key(KEY_R)
		await _wait_frames(20)

		if not await _depart() or not _mark("street_on_foot",await _follow(STREET)):
			await _finish_g07()
			return
		await _aim_player_via_mouse_motion(Vector3(4.4,7.2,-25.0),9)
		await _shot("03-coastal-street")
		if check_mode != "g11_baseline":
			await _sample("town_day",32.0)
		if check_mode == "g11_optics":
			await _walk(Vector3(5.05,0,-9.3),0.35,7.0)
			await _aim_player_via_mouse_motion(Vector3(0.8,4.43,-3.1),9)
			await _shot("03b-coastal-street")
		if not _mark("cafe_entered",await _visit("cafe")):
			await _finish_g07()
			return
		var town = host.worlds.town
		await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(-1.0,1.85,-2.15)),9)
		await _shot("04-cafe")
		if check_mode == "g11_optics":
			await _tap_key(KEY_R)
			await _tap_key(KEY_R)
			await _wait_frames(110)
			await _shot("04b-cafe-night")
			await _tap_key(KEY_R)
		await _follow([town.local_to_world("cafe_wharf",Vector3(2.4,0,1.26))])
		if not await _visit("cafe",false) or not await _follow([Vector3(5.18,0,-15.1),Vector3(5.18,0,-23.8)]):
			await _finish_g07()
			return
		await _aim_player_via_mouse_motion(Vector3(12.6,2.20,-23.8),9)
		await _shot("05-wharf")
		var descent: Array = RAMP
		if check_mode == "g11_optics":
			descent = RAMP + [Vector3(12.1,0,-23.8),Vector3(15.2,0,-23.8)]
		if _mark("wharf_downhill",await _follow(descent)):
			var approach := [Vector3(6.12,0,-23.78),Vector3(5.15,0,-23.77)]
			if check_mode == "g11_optics":
				approach.push_front(Vector3(10.6,0,-23.78))
			var uphill := await _follow(approach)
			if not _mark("wharf_uphill",uphill):
				_trace_contacts()
			if check_mode != "g11_baseline":
				if not _mark("wharf_offcenter_roundtrip",await _follow([Vector3(6.25,0,-23.36),Vector3(8.25,0,-23.50),Vector3(6.35,0,-24.25),Vector3(5.16,0,-23.84)])):
					_trace_contacts()
				_mark("back_inside_cottage",await _follow([Vector3(5.18,0,-15),Vector3(5.18,0,-9),STREET[2],STREET[1],STREET[0]]) and await _follow(HOUSE))
		await _finish_g07()

	func _check_restored_ramp() -> void:
		_mark("g10_reward_and_story_loaded",host.inventory.get_count("decor_stoneware_cup") == 1 and host.residents.story.ending_seen)
		var fisher = host.residents.actors["bay_fisher"]
		_mark("g10_ramp_player_on_new_surface",host.player.global_position.y > 2.55 and host.player.is_on_floor())
		_mark("g10_fisher_on_new_surface",fisher.global_position.y > 2.35 and fisher.is_on_floor())
		if not _mark("uphill_after_legacy_restore",await _follow([Vector3(6.08,0,-23.57),Vector3(5.18,0,-23.75)])):
			_trace_contacts()
		await _aim_player_via_mouse_motion(Vector3(11.5,1.65,-23.8),9)
		await _shot("05-wharf")

	func _trace_contacts() -> void:
		for i in host.player.get_slide_collision_count():
			var contact: KinematicCollision3D = host.player.get_slide_collision(i)
			print("Wharf contact ",contact.get_collider(), " at ",contact.get_position(), " normal ",contact.get_normal())

	func _sample(key: String, seconds: float) -> void:
		var start := Time.get_ticks_usec()
		var tick := start
		var measurements := PackedFloat32Array()
		while float(tick-start)/1000000.0 < seconds:
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			measurements.append(float(now-tick)/1000.0)
			tick = now
		var raw := Array(measurements)
		measurements.sort()
		evidence[key] = {
			"seconds": float(tick-start)/1000000.0,
			"fps": measurements.size()*1000000.0/float(tick-start),
			"p95_ms": measurements[floori((measurements.size()-1)*0.95)],
			"max_ms": measurements[-1],
			"weather": host.lighting.current_weather,
			"cat": is_instance_valid(host.cat_companion),
			"raw_frame_ms": raw
		}

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--check")
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	var runner := Route.new()
	current_scene.add_child(runner)
	runner.start_g07(args[index+1] if index >= 0 else "g11_polish",current_scene)
