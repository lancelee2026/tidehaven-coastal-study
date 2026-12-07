extends SceneTree
## Save compatibility fixture. Seeded poses and business calls are not player-input evidence.

const OLD_LOCAL := Vector3(0.42, 0.06, 0.80)
const PORCH_LOCAL := Vector3(2.32, 0.03, 3.12)
const LAMP_ID := "r01-migration-room-lamp"
const PORCH_ID := "r01-migration-porch-lamp"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var index := args.find("--g10-qa-slot")
	if index < 0 or index + 1 >= args.size() or not args[index+1].begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var town: Node3D = app.worlds.town
	app._dismiss_intro("skipped")
	var checks := {}
	var source_hash := FileAccess.get_sha256(app.session_path) if FileAccess.file_exists(app.session_path) else ""
	if args.has("--write-v3"):
		app.player.global_position = town.local_to_world("cafe_wharf", OLD_LOCAL)
		app.player.rotation.y = town.records.cafe_wharf.node.global_rotation.y + 0.45
		app.luminaires.spawn("shared_coastal_floor_lamp",town.local_to_world("cafe_wharf",Vector3(0.6,0,-0.4)),
			1.93,true,1.0,LAMP_ID,"floor",true)
		app.luminaires.spawn("shared_coastal_floor_lamp",town.local_to_world("cafe_wharf",PORCH_LOCAL),
			2.01,false,1.0,PORCH_ID,"porch",true)
		app.inventory.add_item("reef_conch",3)
		app.inventory.add_item("shell_scallop",2)
		town.boat.cargo["reef_scallop"] = 2
		app.residents.relationships["bay_fisher"] = ["met"]
		app.residents.progress["first_reef_visit"] = {"phase":"active"}
		var saved: Dictionary = app.save_session_state()
		checks["wrote_real_v3_slot"] = saved.saved and saved.payload.townLayout == "g23-v3"
		if checks.wrote_real_v3_slot:
			var items: Array = saved.payload.placedByWorld.town
			checks["anchor_forms"] = items.any(func(item): return item.instanceId == LAMP_ID and item.get("buildingInstanceId") == "cafe_wharf") \
				and items.any(func(item): return item.instanceId == PORCH_ID and not item.has("buildingInstanceId"))
	elif args.has("--reject-r01"):
		var rejected: Dictionary = app.load_session_state()
		checks["refused_incompatible_slot"] = not rejected.get("loaded",true) and rejected.get("reason") == "INCOMPATIBLE_TOWN_LAYOUT"
		checks["refused_slot_untouched"] = not source_hash.is_empty() and source_hash == FileAccess.get_sha256(app.session_path)
	else:
		var state: Dictionary = app.load_session_state()
		checks["loaded"] = state.get("loaded",false)
		if checks.loaded:
			var old: Dictionary = state.state
			var phase := str(old.get("townLayout",""))
			var expected_phase := "g23-v3" if args.has("--read-v3") else "g23-r01-v1"
			checks["expected_source_layout"] = phase == expected_phase
			var at: Vector3 = town.world_to_local("cafe_wharf",app.player.global_position)
			checks["player_local_position"] = at.distance_to(OLD_LOCAL) < 0.025
			checks["player_local_yaw"] = absf(wrapf(app.player.rotation.y-town.records.cafe_wharf.node.global_rotation.y-0.45,-PI,PI)) < 0.01
			var owned := {}
			for item in app.luminaires.serialize().items:
				if item.ownedByPlayer:
					var position: Vector3 = town.world_to_local("cafe_wharf",town.vector(item.at))
					owned[item.instanceId] = {"at":position, "enabled":item.enabled, "yaw":item.yaw}
			checks["inside_item_id_and_position"] = owned.has(LAMP_ID) and owned[LAMP_ID].at.distance_to(Vector3(0.6,0,-0.4)) < 0.015
			checks["porch_item_id_position_and_state"] = owned.has(PORCH_ID) and owned[PORCH_ID].at.distance_to(PORCH_LOCAL) < 0.015 and not owned[PORCH_ID].enabled
			checks["bag"] = app.inventory.get_count("reef_conch") == 3
			checks["same_boat_and_cargo"] = int(town.boat.cargo.get("reef_scallop",0)) == 2 and town.boat.anchor.distance_to(town.boat.berth) < 0.01
			checks["resident_relationship_quest_and_actors"] = app.residents.relationships.get("bay_fisher",[]) == ["met"] \
				and app.residents.progress.get("first_reef_visit",{}).get("phase") == "active" and app.residents.actors.size() == 3
			var shop: Node3D = app.residents.actors.cafe_keeper
			checks["resident_shop_local"] = town.world_to_local("cafe_wharf",shop.global_position).length() < 5.1
			var fisher: Node3D = app.residents.actors.bay_fisher
			checks["resident_tide_anchor"] = town.building_at(fisher.global_position) == "saltwind_tide_hall"
			checks["cat_restored"] = state.catRestored
			checks["stable_door_keys"] = old.doors.keys().all(func(id): return app.worlds.get_doors_state_dict().has(id))
			checks["read_did_not_mutate_source"] = source_hash == FileAccess.get_sha256(app.session_path)
			if args.has("--read-v3"):
				var next: String = app.session_path.get_base_dir().path_join("r01-new.json")
				var written: Dictionary = app.save_session_state(next)
				checks["independent_versioned_write"] = written.saved and written.payload.townLayout == "g23-r01-v1" \
					and source_hash == FileAccess.get_sha256(app.session_path)
			else:
				var previous_value: int = app.inventory.get_total_shell_value()
				var traded: Dictionary = app.execute_trade_offer("offer_stoneware_cup")
				checks["trade_and_ownership_contract"] = traded.ok and app.inventory.get_count("decor_stoneware_cup") == 1 \
					and app.inventory.get_total_shell_value() == previous_value - 2 and int(town.boat.cargo["reef_scallop"]) == 2
	var pass_all := not checks.is_empty() and not checks.values().has(false)
	print("R01_SAVE_CHECK ",JSON.stringify({"ok":pass_all,"checks":checks,"scope":"isolated Godot process fixture"}))
	await app.audio_env.stop_for_exit()
	quit(0 if pass_all else 1)
