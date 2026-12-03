extends SceneTree
## Native rendering, world physics and formal input. State fixtures are kept outside the gameplay route.

class RouteCheck extends "res://scripts/g08_validation.gd":
	func _run() -> void:
		if check_mode != "g07_water_perf":
			await super._run()
			return
		await _wait_frames(25)
		await _await_scene()
		await _performance_route()
		evidence["resident_count"] = host.residents.actors.size()
		await _finish_g07()

	func _street_performance() -> void:
		await super._street_performance()
		evidence["resident_count"] = host.residents.actors.size()

	func _stress() -> void:
		await super._stress()
		evidence["resident_count"] = host.residents.actors.size()
		var activities := {}
		for id in host.residents.actors:
			var actor = host.residents.actors[id]
			activities[id] = {"meters":actor.meters, "arrivals":actor.arrivals, "pose":actor.snapshot()}
		evidence["resident_activities"] = activities

	func _visit(role: String, go_inside: bool = true) -> bool:
		var entered: bool = await super._visit(role, go_inside)
		if check_mode != "g08_stress" or not entered or not go_inside:
			return entered
		var id := role + "_keeper"
		var actor = host.residents.actors[id]
		var at: Vector3 = actor.global_position
		await _aim_player_via_mouse_motion(at + Vector3.UP * 1.10, 6)
		await _tap_key(KEY_E)
		var opened: bool = host.residents.active_id == id
		var metric := "stress_" + id + "_dialogues"
		if opened:
			evidence[metric] = int(evidence.get(metric,0)) + 1
		if host.life_ui.any_panel_open():
			await _tap_key(KEY_ESCAPE)
			await _await_scene()
		return entered

	func _town_before_dive() -> bool:
		return await _fisher_offer()

	func _town_after_reef() -> bool:
		if not await _follow([Vector3(5.18,0,-15.1),Vector3(5.18,0,-23.8)]):
			return false
		if not await _speak_to_fisher():
			return _mark("return_to_fisher",false)
		await _click(_button(host.life_ui.dialogue_choices,"浅礁的收获"))
		await _shot("04-task-proof")
		await _click(_button(host.life_ui.dialogue_choices,"告诉陈汐"))
		var completed: bool = host.residents.progress.get("first_reef_visit",{}).get("phase") == "completed"
		_mark("claim_committed",completed and host.inventory.get_count("decor_stoneware_cup") == 1)
		await _shot("04-task-reward")
		await _tap_key(KEY_ESCAPE)
		return completed

	func _speak_to_fisher() -> bool:
		if not host.residents.actors.has("bay_fisher"):
			return false
		var actor: Node3D = host.residents.actors["bay_fisher"]
		for retry in 3:
			var at := actor.global_position
			var approach := at - Vector3(1.0,0,0)
			await _walk(approach,.35,5.0)
			await _aim_player_via_mouse_motion(actor.global_position+Vector3.UP*1.1,6)
			await _tap_key(KEY_E)
			if host.residents.active_id == "bay_fisher":
				return true
		return false

	func _fisher_offer() -> bool:
		if not await _speak_to_fisher():
			return _mark("first_fisher_dialogue",false)
		_mark("first_fisher_dialogue",true)
		await _shot("01-fisher")
		await _click(_button(host.life_ui.dialogue_choices,"聊聊浅礁"))
		await _click(_button(host.life_ui.dialogue_choices,"想随便走走"))
		_mark("optional_refusal",not host.life_ui.is_dialogue_open() and host.residents.progress.is_empty())
		await _await_scene()
		if not await _speak_to_fisher():
			return _mark("fisher_can_be_reapproached",false)
		await _click(_button(host.life_ui.dialogue_choices,"聊聊浅礁"))
		await _click(_button(host.life_ui.dialogue_choices,"下次遇见"))
		var accepted: bool = host.residents.progress.get("first_reef_visit",{}).get("phase") == "active"
		_mark("accept_optional_quest",accepted)
		await _tap_key(KEY_ESCAPE)
		await _await_scene()
		return accepted

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var output_index := args.find("--g07-evidence")
	var dest := args[output_index+1] if output_index >= 0 else "/tmp/hs09-g09-results"
	DirAccess.make_dir_recursive_absolute(dest)
	var host = load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	host.session_path = dest.get_base_dir().path_join("g09-qa-slot.json")
	var runner := RouteCheck.new()
	host.add_child(runner)
	runner.host = host
	runner.district = dest
	runner.route_clock = Time.get_ticks_usec()
	await runner._wait_frames(30)
	match args[args.find("--check")+1] if args.has("--check") else "route":
		"probe":
			host.session_path = dest.path_join("menu-test-slot.json")
			await probe(host, runner, dest)
		"route":
			runner.start_g07("g08_input",host)
		"restart":
			await runner._tap_key(KEY_F9)
			await runner._await_scene()
			runner._mark("quest_reward_unique",host.inventory.get_count("decor_stoneware_cup")==1 and host.residents.progress.get("first_reef_visit",{}).get("phase")=="completed")
			runner._mark("fisher_relationship_restored",host.residents.relationships.get("bay_fisher") == "met")
			runner._mark("same_single_lamp",runner._owned_lamps().size()==1)
			runner._mark("duplicate_claim_rejected",not host.residents.commit_reward("first_reef_visit").ok and host.inventory.get_count("decor_stoneware_cup")==1)
			await runner._shot("05-restarted")
			_save(dest.path_join("restart.json"),{"pid":OS.get_process_id(), "build":host.G07_BUILD,"checks":runner.evidence})
			quit()
		"street":
			runner.start_g07("g08_street_perf",host)
		"water":
			runner.start_g07("g07_water_perf",host)
		"stress":
			runner.start_g07("g08_stress",host)

func probe(host: Node3D, runner: RouteCheck, dest: String) -> void:
	var report := {"build":host.G07_BUILD,"pid":OS.get_process_id(),"checks":{},"actors":{},"navigationSamples":[]}
	var cases: Dictionary = report["checks"]
	cases["three_rigged_residents"] = host.residents.actors.size() == 3
	if not cases.three_rigged_residents:
		_save(dest.path_join("probe.json"),report)
		quit(2)
		return
	await runner._tap_key(KEY_ESCAPE)
	for tier in ["low","high","medium"]:
		await runner._click(host.life_ui.quality_buttons[tier])
		cases["mouse_"+tier] = host.lighting.quality_tier == tier and host.life_ui.quality_buttons[tier].button_pressed
	await runner._click(host.life_ui.quality_buttons["high"])
	await runner._click(runner._button(host.life_ui.menu_panel,"保存进度"))
	await runner._click(host.life_ui.quality_buttons["low"])
	await runner._tap_key(KEY_ESCAPE)
	await runner._tap_key(KEY_F9)
	cases["quality_loaded_high"] = host.lighting.quality_tier == "high" and host.life_ui.quality_buttons.high.button_pressed
	await runner._tap_key(KEY_ESCAPE)
	await runner._click(host.life_ui.quality_buttons["medium"])
	await runner._tap_key(KEY_ESCAPE)
	await runner._await_scene()
	if FileAccess.file_exists("/tmp/hs09-g09-legacy-g08.json"):
		var digest := FileAccess.get_sha256("/tmp/hs09-g09-legacy-g08.json")
		var old: Dictionary = host._read_and_validate_save_file("/tmp/hs09-g09-legacy-g08.json")
		cases["g08_archive_read_only"] = old.ok and digest == FileAccess.get_sha256("/tmp/hs09-g09-legacy-g08.json")
	var state = host.residents
	var broken: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(state.GRAPH_PATH))
	broken.nodes[0].choices[0].next = "unavailable"
	var specs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(state.SPEC_PATH))
	cases["broken_dialogue_rejected"] = not state.verify_definitions(specs,broken)
	cases["unknown_resident_rejected"] = not state.validate({"version":1,"relationships":{"unknown":"met"},"quests":{},"poses":{}})
	# Dry transaction fixture, independent of the true player route.
	var snap: Dictionary = host.inventory.snapshot_state()
	state.relationships = {"bay_fisher":"met"}
	state.progress = {"first_reef_visit":{"phase":"active"}}
	cases["reward_requires_forage_event"] = not state.commit_reward("first_reef_visit").ok
	host.inventory.record_forage_pickup("reef_canyon_conch_01","reef_conch",Time.get_unix_time_from_system(),true)
	var cup := "decor_stoneware_cup"
	var cap: int = host.inventory.get_def(cup).stackMax
	host.inventory.add_item(cup,cap)
	cases["full_stack_keeps_quest_active"] = not state.commit_reward("first_reef_visit").ok and host.inventory.get_count(cup)==cap and state.progress.first_reef_visit.phase=="active"
	host.inventory.remove_item(cup,cap)
	var fixture := dest.path_join("txn-fixture.json")
	cases["rename_failure_rollback"] = not state.commit_reward("first_reef_visit",fixture,{"simulateRenameFail":true}).ok and host.inventory.get_count(cup)==0 and state.progress.first_reef_visit.phase=="active"
	cases["retry_and_duplicate_guard"] = state.commit_reward("first_reef_visit",fixture).ok and not state.commit_reward("first_reef_visit",fixture).ok and host.inventory.get_count(cup)==1
	host.inventory.restore_snapshot(snap)
	state.reset()
	_save(dest.path_join("probe.json"),report)
	var walked: bool = await runner._depart() and await runner._follow(runner.STREET) and await runner._visit("cafe")
	cases["walked_to_cafe"] = walked
	if walked:
		var cafe: Node3D = state.actors["cafe_keeper"]
		await runner._aim_player_via_mouse_motion(cafe.global_position+Vector3.UP*1.10,8)
		await runner._tap_key(KEY_E)
		cases["cafe_real_dialogue"] = state.active_id == "cafe_keeper"
		await runner._shot("02-cafe-conversation")
		if host.life_ui.is_dialogue_open():
			await runner._tap_key(KEY_ESCAPE)
		await runner._await_scene()
		await runner._visit("cafe",false)
		await runner._walk(Vector3(5.14,0,-15.1),.42,8.0)
	for sample in 15:
		var values := {}
		for id in state.actors:
			var actor = state.actors[id]
			values[id] = {"pose":actor.snapshot(),"state":actor.state,"animation":actor.animation.current_animation,"arrivals":actor.arrivals,"meters":actor.meters,"onFloor":actor.is_on_floor()}
		report.navigationSamples.append(values)
		if sample in [2,5,8]:
			await runner._aim_player_via_mouse_motion(Vector3(2.7,4.35,-15.1),7)
			await runner._shot("03-cafe-" + str(sample))
		await create_timer(4.0).timeout
	for id in state.actors:
		var actor = state.actors[id]
		report.actors[id] = {"meters":actor.meters,"arrivals":actor.arrivals,"animationClips":actor.animation.get_animation_list()}
	for leaf in ["g08", "g07"]:
		var sample_path := "/tmp/hs09-g09-legacy-%s.json" % leaf
		if FileAccess.file_exists(sample_path):
			var before := FileAccess.get_sha256(sample_path)
			var loaded: Dictionary = host.load_session_state(sample_path)
			cases[leaf + "_legacy_defaults"] = loaded.get("loaded",false) and before == FileAccess.get_sha256(sample_path) and state.progress.is_empty() and state.relationships.is_empty()
	_save(dest.path_join("probe.json"),report)
	quit()

func _save(path: String, value: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(value,"  "))
	file.close()
