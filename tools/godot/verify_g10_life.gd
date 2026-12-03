extends SceneTree
## One uninterrupted native gameplay run: free ending, post-catch quest, trade and a second generation.

class Route extends "res://scripts/g08_validation.gd":
	const CATCHES := ["reef_canyon_conch_01", "reef_canyon_cucumber_01"]
	const RETURN := [Vector3(-4.0,0,6.5), Vector3(-6.62,0,4.07), Vector3(-4.65,0,3.99), Vector3(-0.60,0,3.65)]
	const HOUSE := [Vector3(-6.60,0,4.05),Vector3(-6.51,0,1.25),Vector3(-6.51,0,-1.22)]

	func _run() -> void:
		await _wait_frames(25)
		route_clock = Time.get_ticks_usec()
		if check_mode == "g10_restart":
			await _tap_key(KEY_F9)
			await _await_scene()
			var s = host.residents.story
			_mark("restored_prologue_and_refusal_route", s.ending_seen and s.intro == "skipped" and s.chapter == 3)
			_mark("restored_unique_reward",host.inventory.get_count("decor_stoneware_cup")==1 and not host.residents.commit_reward("first_reef_visit").ok)
			_mark("restored_second_generation",host.inventory.renewable.get(CATCHES[0],{}).get("generation") == 2 and host.inventory.get_count("reef_conch") == 1)
			_mark("restored_owned_lamp",_owned_lamps().size()==1)
			await _shot("05-restart")
		elif check_mode == "g10_continue":
			await _tap_key(KEY_F9)
			await _await_scene()
			var cycle: Dictionary = host.inventory.renewable.get(CATCHES[0],{})
			if _mark("reward_checkpoint_loaded",not cycle.is_empty() and host.inventory.get_count("decor_stoneware_cup")==1):
				await _after_reward(float(cycle.nextAt)-55.0)
		else:
			_recording_start()
			await _coastal_day()
		await _finish_g07()

	func _coastal_day() -> void:
		await _shot("01-letter")
		if not _mark("intro_presented",host.life_ui.is_dialogue_open()):
			return
		await _click(_button(host.life_ui.dialogue_choices,"略过"))
		await _await_scene()
		if not _mark("intro_skips_to_controls",host.residents.story.intro=="skipped" and not host.life_ui.any_panel_open()) or not await _depart() or not await _follow(STREET):
			return
		if not await _visit("grocery") or not await _speak("grocery_keeper"):
			return
		await _tap_key(KEY_ESCAPE)
		await _await_scene()
		if not await _follow([host.worlds.town.local_to_world("grocery_harbor",Vector3(-2.4,0,1.26))]) or not await _visit("grocery",false):
			return
		if not await _follow([Vector3(5.18,0,-20.9),Vector3(5.18,0,-9.2)]) or not await _visit("cafe") or not await _speak("cafe_keeper"):
			return
		await _click(_button(host.life_ui.dialogue_choices,"这条街通到哪儿"))
		await _shot("02-resident")
		await _tap_key(KEY_ESCAPE)
		await _await_scene()
		if not await _follow([host.worlds.town.local_to_world("cafe_wharf",Vector3(2.4,0,1.26))]) or not await _visit("cafe",false):
			return
		if not await _follow([Vector3(5.18,0,-15.1),Vector3(5.18,0,-23.8)]) or not await _speak("bay_fisher",true):
			return
		await _click(_button(host.life_ui.dialogue_choices,"聊聊浅礁"))
		await _click(_button(host.life_ui.dialogue_choices,"想随便走走"))
		if not _mark("refusal_has_no_penalty",host.residents.progress.is_empty() and host.residents.story.chapter==2):
			return
		await _await_scene()
		if not await _walk_home():
			return
		await _wait_frames(55)
		if not _mark("free_ending_without_economy",host.life_ui.is_dialogue_open() and host.residents.story.chapter==3 and host.inventory.get_total_shell_value()==0 and host.residents.progress.is_empty()):
			return
		await _shot("04-free-ending")
		await _tap_key(KEY_ESCAPE)
		if not _mark("ending_returns_control",host.residents.story.ending_seen and not host.life_ui.any_panel_open()):
			return
		await _await_scene()
		if not await _depart() or not await _reef_catch(CATCHES):
			return
		var first_time: float = host.inventory.simulated_seconds
		await _shot("03-first-catch")
		if not await _back_to_street() or not await _follow([STREET[1],STREET[2],Vector3(5.18,0,-15.1),Vector3(5.18,0,-23.8)]) or not await _speak("bay_fisher",true):
			return
		await _click(_button(host.life_ui.dialogue_choices,"聊聊浅礁"))
		await _click(_button(host.life_ui.dialogue_choices,"下次遇见"))
		await _click(_button(host.life_ui.dialogue_choices,"告诉陈汐"))
		if not _mark("preexisting_forage_satisfies_optional_quest",host.inventory.get_count("decor_stoneware_cup")==1 and host.inventory.get_total_shell_value()==5):
			return
		await _shot("04-reward")
		await _tap_key(KEY_ESCAPE)
		await _await_scene()
		await _after_reward(first_time)

	func _after_reward(first_time: float) -> void:
		if host.player.global_position.x > 6.3:
			if not await _follow([Vector3(8.28,0,-23.8),Vector3(15.10,0,-23.8),Vector3(16.90,0,-23.8),Vector3(20.40,0,-23.8)]):
				return
			if not await _follow([Vector3(23.5,0,-16.0),Vector3(17.5,0,5.0),Vector3(12.0,0,10.1),Vector3(3.2,0,10.2)]) or not await _follow(RETURN) or not await _follow([STREET[1],STREET[2]]):
				_mark("continuous_return_via_original_shore", false)
				return
			_mark("continuous_return_via_original_shore", true)
		if not await _visit("grocery"):
			return
		await _walk(host.worlds.town.local_to_world("grocery_harbor",Vector3(-1.1,0,.50)),.30,5.0)
		await _aim_player_via_mouse_motion(host.foraging.interact_zones[0].pos,7)
		await _tap_key(KEY_E)
		await _click(_button(host.life_ui.shop_offers_box,"兑换 (5值)"))
		if not _mark("exact_exchange",host.inventory.get_count("lamp_table_ceramic")==1 and host.inventory.get_total_shell_value()==0):
			return
		await _tap_key(KEY_ESCAPE)
		await _await_scene()
		if not await _follow([host.worlds.town.local_to_world("grocery_harbor",Vector3(-2.4,0,1.26))]) or not await _visit("grocery",false):
			return
		await _tap_key(KEY_R)
		await _tap_key(KEY_R)
		await _wait_frames(100)
		var at: Vector3 = host.residents.actors["grocery_keeper"].global_position
		await _aim_player_via_mouse_motion(at+Vector3.UP*1.25,7)
		_mark("rain_shelter_observed",host.residents.actors["cafe_keeper"].sheltering or host.residents.actors["grocery_keeper"].sheltering)
		await _shot("05-rain")
		if not await _walk_home() or not await _walk(Vector3(-5.1,0,-.92),.42,7):
			return
		await _tap_key(KEY_I)
		await _click(_inventory_placement_button("lamp_table_ceramic"))
		await _aim_player_via_mouse_motion(Vector3(-4.35,2.68,-1.45),8)
		await _tap_key(KEY_E)
		if not _mark("lamp_owned_and_placed",_owned_lamps().size()==1):
			return
		await _shot("04-home")
		await _tap_key(KEY_R)
		var limit := Time.get_ticks_msec()+35000
		while not host.inventory.renewable_available(CATCHES[0]) and Time.get_ticks_msec() < limit:
			await _wait_frames(30)
		if not _mark("natural_reappearance_away",host.inventory.renewable_available(CATCHES[0]) and host.inventory.simulated_seconds-first_time>=48.0):
			return
		if not await _depart() or not await _reef_catch([CATCHES[0]]):
			return
		_mark("second_real_generation",host.inventory.renewable[CATCHES[0]].generation==2 and host.inventory.get_count("reef_conch")==1)
		await _shot("03-second-catch")
		await _hold_key_sec(KEY_SPACE,3.7)
		await _follow([Vector3(12,0,10.1),Vector3(3.2,0,10.2)])
		await _tap_key(KEY_F5)
		_mark("saved_natural_progress_on_land",FileAccess.file_exists(host.session_path) and host.player.water_mode==host.player.WaterMode.LAND)

	func _speak(id: String, approach := false) -> bool:
		var actor: Node3D = host.residents.actors[id]
		for retry in 3:
			if approach and actor.global_position.distance_to(host.player.global_position) > 1.9:
				await _walk(actor.global_position-Vector3(1.0,0,0),.38,4.5)
			await _aim_player_via_mouse_motion(actor.global_position+Vector3.UP*1.36,8)
			await _tap_key(KEY_E)
			if host.residents.active_id==id:
				return _mark("speaks_"+id,true)
			if host.life_ui.any_panel_open():
				await _tap_key(KEY_ESCAPE)
			await _await_scene()
		return _mark("speaks_"+id,false)

	func _walk_home() -> bool:
		return await _follow([Vector3(5.18,0,-20.9),Vector3(5.18,0,-9.0),STREET[2],STREET[1],STREET[0]]) and await _follow(HOUSE)

	func _back_to_street() -> bool:
		await _hold_key_sec(KEY_SPACE,3.7)
		if not await _follow([Vector3(12,0,10.1),Vector3(3.2,0,10.2)]):
			return false
		return _mark("return_edge_crossed",await _follow(RETURN))

	func _reef_catch(ids: Array) -> bool:
		if not await _enter_water() or not await _walk(Vector3(37.9,0,10.45),.44,18.0):
			return false
		await _hold_key_sec(KEY_CTRL,.55)
		for id in ids:
			for resource in host.foraging.forage_nodes:
				if resource.id!=id:
					continue
				var at: Vector3 = resource.pos
				await _move_in_column(at+Vector3(-.62,.65,.2),12.0,.93)
				await _aim_player_via_mouse_motion(at+Vector3.UP*.12,8)
				var before: int = host.inventory.get_count(resource.item_id)
				await _tap_key(KEY_E)
				await _tap_key(KEY_E)
				var one_grant: bool = host.inventory.get_count(resource.item_id)==before+1
				if not _mark("capture_"+id+"_"+str(before),one_grant):
					return false
		return true

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--check")
	var check := args[index+1] if index>=0 else "g10_route"
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	var runner := Route.new()
	current_scene.add_child(runner)
	runner.start_g07(check,current_scene)
