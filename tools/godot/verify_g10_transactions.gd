extends SceneTree
## Isolated only. The physical route is driven by verify_g10_life.gd.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--out")
	var output := args[index+1] if index>=0 else "/tmp/g10-transactions.json"
	var slot := output.get_basename()+"-fixture.json"
	var main_scene = load("res://scenes/main.tscn")
	var host = main_scene.instantiate()
	root.add_child(host)
	var state = host.residents
	var inv: InventorySystem = host.inventory
	var checks := {}
	checks["definitions_loaded"] = state.available
	var graph: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(state.GRAPH_PATH))
	var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(state.SPEC_PATH))
	var invalid := graph.duplicate(true)
	invalid.quests[0].evidence = ["some_unregistered_event:1"]
	checks["invalid_event_rejected"] = not state.verify_definitions(definitions,invalid)
	invalid = graph.duplicate(true)
	invalid.nodes[0].choices[0].next = "missing"
	checks["invalid_dialogue_link_rejected"] = not state.verify_definitions(definitions,invalid)
	var id := "reef_canyon_conch_01"
	var item := "reef_conch"
	var cup := "decor_stoneware_cup"
	var amount := int(inv.get_def(cup).stackMax)
	checks["first_generation"] = inv.collect_renewable(id,item,55).get("generation")==1
	checks["duplicate_economic_grant_rejected"] = not inv.collect_renewable(id,item,55).ok and inv.get_count(item)==1
	inv.simulated_seconds = 55.0
	checks["never_regenerates_in_view"] = not inv.update_renewable(id,55,false)
	checks["regenerates_when_away"] = inv.update_renewable(id,55,true)
	checks["second_generation_preserves_first_evidence"] = inv.collect_renewable(id,item,55).get("generation")==2 and inv.collected_forage.has(id)
	state.relationships["bay_fisher"] = ["met"]
	state.progress["first_reef_visit"] = {"phase":"active"}
	inv.add_item(cup,amount)
	checks["full_reward_stack_unchanged"] = not state.commit_reward("first_reef_visit",slot).ok and state.progress.first_reef_visit.phase=="active" and inv.get_count(cup)==amount
	inv.remove_item(cup,amount)
	checks["reward_write_failure_rolls_back"] = not state.commit_reward("first_reef_visit",slot,{"simulateRenameFail":true}).ok and inv.get_count(cup)==0 and state.progress.first_reef_visit.phase=="active" and state.relationships.bay_fisher==["met"]
	checks["successful_atomic_reward_and_duplicate_guard"] = state.commit_reward("first_reef_visit",slot).ok and not state.commit_reward("first_reef_visit",slot).ok and inv.get_count(cup)==1
	if host.save_session_state(slot).saved:
		var truncated := FileAccess.open(slot,FileAccess.WRITE)
		if truncated:
			truncated.store_string('{"schemaVersion":')
			truncated.close()
		var recover: Dictionary = host.load_session_state(slot)
		checks["truncated_primary_recovers_reward_from_backup"] = recover.get("loaded",false) and recover.get("recoveredFromBackup",false) and inv.get_count(cup)==1 and state.progress.get("first_reef_visit",{}).get("phase")=="completed"
	var legacy_index := args.find("--legacy")
	if legacy_index>=0:
		var legacy := args[legacy_index+1]
		var before := FileAccess.get_sha256(legacy)
		var loaded: Dictionary = host.load_session_state(legacy)
		checks["g09_legacy_has_no_intro_replay_or_repeat_reward"] = loaded.get("loaded",false) and state.story.intro=="legacy" and not state.commit_reward("first_reef_visit",slot).ok and inv.get_count(cup)==1 and before==FileAccess.get_sha256(legacy)
	var file := FileAccess.open(output,FileAccess.WRITE)
	file.store_string(JSON.stringify({"build":host.G07_BUILD,"kind":"isolated transaction fixture", "checks":checks},"  ")+"\n")
	file.close()
	quit(0 if checks.values().all(func(value): return value==true) else 2)
