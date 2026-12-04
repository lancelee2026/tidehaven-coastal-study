extends SceneTree
## Normal input through the shipped controls. One isolated slot spans two native processes.

class Route extends "res://scripts/g08_validation.gd":
	const RETURN_PATH := [Vector3(-4.0,0,6.5), Vector3(-6.61,0,4.08)]
	const DIVE_POINT := Vector3(37.9,0,10.45)

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _wait_frames(28)
		if host.life_ui.is_dialogue_open():
			await _click(_button(host.life_ui.dialogue_choices,"略过"))
		await _await_scene()
		evidence["ready_uptime_ms"] = Time.get_ticks_msec()
		if OS.get_cmdline_user_args().has("--c0-reload"):
			await _tap_key(KEY_F9)
			await _wait_frames(65)
			_mark("saved_owned_lamp_reopened",_owned_lamps().size() == 1)
			_mark("saved_catch_and_exact_spend",host.inventory.get_total_shell_value() == 0
				and host.inventory.collected_forage.has("reef_canyon_conch_01")
				and host.inventory.collected_forage.has("reef_canyon_cucumber_01"))
			_mark("saved_home",host.worlds.town.building_at(host.player.global_position) == "cottage")
			if OS.get_cmdline_user_args().has("--g12-expect-lit"):
				_mark("reopened_lit_lamp", _owned_lamp_lit())
		elif OS.get_cmdline_user_args().has("--g12-lamp-only"):
			await _tap_key(KEY_F9)
			await _wait_frames(65)
			for i in 3:
				if host.lighting.current_weather == "night": break
				await _tap_key(KEY_R)
			if _owned_lamps().size() == 1:
				var lamp: Node3D = _owned_lamps()[0].root
				await _aim_player_via_mouse_motion(lamp.global_position + Vector3.UP * .20,8)
				if not _owned_lamp_lit(): await _tap_key(KEY_E)
				if _mark("owned_lamp_lit", _owned_lamp_lit() and host.lighting.current_weather == "night"):
					await _shot("owned-lamp-night")
					await _tap_key(KEY_F5)
		elif OS.get_cmdline_user_args().has("--g12-lifecycle-only"):
			await _tap_key(KEY_F9)
			await _wait_frames(65)
			if await _depart() and await _follow(STREET) and await _visit("cafe") and await _visit("cafe",false):
				await _g12_lifecycle()
		else:
			await _journey(OS.get_cmdline_user_args().has("--c0-transaction"))
			if OS.get_cmdline_user_args().has("--c01-cafe-after-save") and evidence.get("saved",{}).get("pass",false):
				await _cafe_door_followup()
			if OS.get_cmdline_user_args().has("--g12-lifecycle") and evidence.get("followup_cafe_exit",{}).get("pass",false):
				await _g12_lifecycle()
		var file := FileAccess.open(district.path_join(check_mode + ".json"),FileAccess.WRITE)
		file.store_string(JSON.stringify({"build":host.G07_BUILD,"pid":OS.get_process_id(),
			"input":"Godot Input.parse_input_event; no player pose setters", "evidence":evidence}, "  "))
		file.close()
		await _tap_key(KEY_ESCAPE)
		await _wait_frames(6)
		var quit_button := _button(host.life_ui,"退出游戏")
		if quit_button != null: await _click(quit_button)
		if is_instance_valid(host): host.request_game_exit()

	func _owned_lamp_lit() -> bool:
		var items := _owned_lamps()
		if items.size() != 1:
			return false
		var light: Light3D = items[0].primaryLight
		return items[0].enabled and is_instance_valid(light) and light.is_visible_in_tree() and light.shadow_enabled

	func _cafe_door_followup() -> void:
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		if not await _follow([Vector3(-6.48,0,-1.17),Vector3(-6.51,0,1.28),Vector3(-6.55,0,3.86)]):
			return
		await _aim_player_via_mouse_motion(Vector3(5,3,-9),9)
		await _shot("outdoor-rain")
		if not await _follow(STREET) or not _mark("followup_cafe_entry",await _visit("cafe")):
			return
		var town = host.worlds.town
		if OS.get_cmdline_user_args().has("--g12-lifecycle"):
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf", Vector3(-2.4,1.35,-2.4)),8)
			await _shot("cafe-window")
		var keeper = host.residents.actors.get("cafe_keeper")
		if keeper != null:
			await _walk(town.local_to_world("cafe_wharf",Vector3(1.90,0,.89)),.24,4.5)
			await _aim_player_via_mouse_motion(keeper.global_position+Vector3.UP*1.46,8)
			await _tap_key(KEY_E)
			if _mark("followup_cafe_dialogue",host.life_ui.is_dialogue_open()):
				await _tap_key(KEY_ESCAPE)
		var x := float(_entry("cafe")["local"][0])
		var threshold: Vector3 = town.local_to_world("cafe_wharf",Vector3(x,0,1.33))
		await _walk(threshold,.20,5)
		var doors: Dictionary = host.worlds.get_doors_state_dict()
		for key in doors:
			if not str(key).begins_with("cafe_wharf.door."): continue
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(x,1.3,2.4)),7)
			await _tap_key(KEY_E)
			var changed := bool(host.worlds.get_doors_state_dict().get(key)) != bool(doors[key])
			if changed:
				await _wait_frames(12)
				await _tap_key(KEY_E)
			_mark("followup_cafe_door_toggled",changed and bool(host.worlds.get_doors_state_dict().get(key)) == bool(doors[key]))
			break
		_mark("followup_cafe_exit",await _visit("cafe",false))
		if OS.get_cmdline_user_args().has("--g12-lifecycle"):
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf", Vector3(2.4,1.4,2.4)),3)
			await _shot("cafe-threshold")

	func _g12_lifecycle() -> void:
		var points := [Vector3(5.18,0,host.player.global_position.z),Vector3(5.18,0,-10.7),STREET[2],STREET[1],STREET[0],Vector3(-6.61,0,4.08)]
		var start := Time.get_ticks_msec()
		var samples: Array = []
		evidence["lifecycle_samples"] = samples
		var round := 0
		var position: Vector3 = host.player.global_position
		while Time.get_ticks_msec()-start < 300000:
			if not await _follow(points) or not await _enter_water():
				break
			for i in 3:
				await _tap_key(KEY_R)
				await _wait_frames(12)
			if not await _follow([Vector3(3.2,0,10.2), RETURN_PATH[0], RETURN_PATH[1]]) or not await _follow(STREET) or not await _visit("cafe"):
				break
			var town = host.worlds.town
			var x := float(_entry("cafe")["local"][0])
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(x,1.3,2.4)),7)
			var doors: Dictionary = host.worlds.get_doors_state_dict()
			await _tap_key(KEY_E)
			var flipped: bool = host.worlds.get_doors_state_dict() != doors
			await _tap_key(KEY_E)
			var restored: bool = host.worlds.get_doors_state_dict() == doors
			if not _mark("lifecycle_door_%d" % round,flipped and restored) or not await _visit("cafe",false):
				break
			await _wait_frames(45)
			var row := _cycle_metrics()
			row.erase("texture_bytes")
			row["elapsed_ms"] = Time.get_ticks_msec()-start
			row["distance_from_reference_m"] = host.player.global_position.distance_to(position)
			row["port_mounted"] = town.port_group != null
			var budget = host.worlds.space_budget
			row["active_proxy_spaces"] = budget.areas.size() if budget != null and budget.active else 0
			samples.append(row)
			round += 1
		_mark("lifecycle_5_minutes", Time.get_ticks_msec()-start >= 300000 and round >= 3
			and not samples.is_empty() and samples.back().elapsed_ms >= 300000)


	func _cycle_metrics() -> Dictionary:
		return {"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
			"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
			"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			"texture_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
			"buffer_bytes":Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
			"water":int(host.player.water_mode),"weather":host.lighting.current_weather,
			"audio_players":host.audio_env.get_child_count()}

	func _journey(transaction_only: bool) -> void:
		if not await _depart() or not await _enter_water() or not await _walk(DIVE_POINT,.42,18):
			return
		if not transaction_only:
			evidence["settled_water_cycles"] = []
			for cycle in 3:
				await _hold_key_sec(KEY_CTRL,.65)
				_mark("cycle_%d_dive" % cycle,host.player.water_mode == host.player.WaterMode.SUBMERGED)
				for weather_key in 3:
					await _tap_key(KEY_R)
					await _wait_frames(12)
				await _hold_key_sec(KEY_SPACE,1.3)
				await _wait_frames(115)
				_mark("cycle_%d_surface" % cycle,host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)
				evidence["settled_water_cycles"].append(_cycle_metrics())

		await _hold_key_sec(KEY_CTRL,.68)
		for wanted in ["reef_canyon_conch_01","reef_canyon_cucumber_01"]:
			for entry in host.foraging.forage_nodes:
				if entry.id != wanted: continue
				var at: Vector3 = entry.pos
				await _move_in_column(at + Vector3(-.58,.56,.18),12.0,.85)
				await _aim_player_via_mouse_motion(at + Vector3(0,.12,0),8)
				await _tap_key(KEY_E)
				var value: int = host.inventory.get_total_shell_value()
				await _tap_key(KEY_E)
				_mark("caught_once_" + wanted,host.inventory.collected_forage.has(wanted)
					and host.inventory.get_total_shell_value() == value)
				break
		if not _mark("catch_value_5",host.inventory.get_total_shell_value() == 5): return
		if not transaction_only:
			await _walk(Vector3(51.15,0,10.1),.44,12)
			await _move_in_column(Vector3(53.7,-5.9,10.35),8,1.4)
			await _aim_player_via_mouse_motion(Vector3(70,-9.5,10.4),9)
			await _shot("canyon")
			await _tap_key(KEY_R)
			await _tap_key(KEY_R)
			await _hold_key_sec(KEY_SPACE,5.4)
		else:
			await _hold_key_sec(KEY_SPACE,3.7)
		if not await _follow([Vector3(34,0,10.1),Vector3(12,0,10.1),Vector3(3.2,0,10.2)]) or not _mark("return_to_shore",host.player.water_mode == host.player.WaterMode.LAND):
			return
		if not await _follow(RETURN_PATH) or not await _follow(STREET):
			return
		var town = host.worlds.town
		if not transaction_only:
			if not _mark("walked_into_cafe",await _visit("cafe")): return
			await _walk(town.local_to_world("cafe_wharf",Vector3(1.9,0,.88)),.24,4.5)
			var keeper = host.residents.actors.get("cafe_keeper")
			if keeper != null:
				await _aim_player_via_mouse_motion(keeper.global_position + Vector3.UP * 1.46,9)
				await _tap_key(KEY_E)
				if _mark("cafe_dialogue",host.life_ui.is_dialogue_open()): await _tap_key(KEY_ESCAPE)
			var door_x := float(_entry("cafe")["local"][0])
			await _walk(town.local_to_world("cafe_wharf",Vector3(door_x,0,1.26)),.26,5)
			if not _mark("left_cafe",await _visit("cafe",false)): return
			await _walk(Vector3(5.18,0,-15.1),.4,7)
		if not _mark("walked_into_grocery",await _visit("grocery")): return
		await _walk(town.local_to_world("grocery_harbor",Vector3(-1.1,0,.5)),.30,5)
		await _aim_player_via_mouse_motion(host.foraging.interact_zones[0].pos,7)
		await _tap_key(KEY_E)
		await _wait_frames(12)
		if not _mark("grocery_counter",host.life_ui.shop_panel.visible): return
		if OS.get_cmdline_user_args().has("--c01-cafe-after-save"):
			await _shot("grocery-counter")
			if OS.get_cmdline_user_args().has("--g12-lifecycle"):
				var start := Time.get_ticks_usec()
				var previous := start
				var draws := Engine.get_frames_drawn()
				var frames: Array[float] = []
				while previous - start < 4000000:
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					frames.append((now-previous)/1000.0)
					previous = now
				evidence["grocery_counter_sample"] = {"weather":host.lighting.current_weather,
					"frames_drawn":Engine.get_frames_drawn()-draws,"frame_ms":frames}
		await _click(_button(host.life_ui.shop_offers_box,"兑换 (5值)"))
		if not _mark("exact_exchange",host.inventory.get_count("lamp_table_ceramic")==1
			and host.inventory.get_total_shell_value()==0): return
		await _tap_key(KEY_ESCAPE)
		if not await _follow([town.local_to_world("grocery_harbor",Vector3(-2.4,0,1.25))]) or not await _visit("grocery",false):
			return
		if not await _follow([Vector3(5.18,0,-20.9),Vector3(5.18,0,-9.0),STREET[2],STREET[1],STREET[0],
			Vector3(-6.59,0,4.03),Vector3(-6.51,0,1.26),Vector3(-6.51,0,-1.22)]):
			return
		_mark("returned_home",town.building_at(host.player.global_position)=="cottage")
		await _walk(Vector3(-5.10,0,-.92),.42,5)
		await _tap_key(KEY_I)
		await _wait_frames(10)
		await _click(_inventory_placement_button("lamp_table_ceramic"))
		await _aim_player_via_mouse_motion(Vector3(-4.35,2.68,-1.45),8)
		await _tap_key(KEY_E)
		if _mark("placed_owned_lamp",_owned_lamps().size()==1 and host.inventory.get_count("lamp_table_ceramic")==0):
			var lamp_node: Node3D = _owned_lamps()[0].root
			var lamp_was_on := bool(_owned_lamps()[0].enabled)
			await _aim_player_via_mouse_motion(lamp_node.global_position + Vector3.UP * .20,8)
			await _tap_key(KEY_E)
			_mark("owned_lamp_switched",bool(_owned_lamps()[0].enabled) != lamp_was_on)
			if OS.get_cmdline_user_args().has("--c01-cafe-after-save"):
				var owned_light: Light3D = _owned_lamps()[0].primaryLight
				_mark("owned_lamp_native_shadow",is_instance_valid(owned_light)
					and owned_light.shadow_enabled and not owned_light.distance_fade_enabled)
			await _wait_frames(12)
		if OS.get_cmdline_user_args().has("--g12-lifecycle"):
			await _shot("owned-lamp")
		await _tap_key(KEY_F5)
		_mark("saved",FileAccess.file_exists(host.session_path))

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	var runner := Route.new()
	current_scene.add_child(runner)
	var reload := OS.get_cmdline_user_args().has("--c0-reload")
	var name := "transaction" if OS.get_cmdline_user_args().has("--c0-transaction") else "journey"
	if OS.get_cmdline_user_args().has("--g12-lifecycle-only"):
		name = "lifecycle"
	elif OS.get_cmdline_user_args().has("--g12-lamp-only"):
		name = "lamp-night"
	runner.start_g07("restart" if reload else name,current_scene)
