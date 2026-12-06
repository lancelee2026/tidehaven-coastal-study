extends SceneTree
## Separate process fixture. Seeded contents and positions are not player input evidence.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var slot := args.find("--g10-qa-slot")
	if slot < 0 or slot + 1 >= args.size() or not args[slot+1].begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var town: Node3D = app.worlds.town
	if app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	var checks := {}
	if args.has("--g23-fixture-write"):
		var point := Vector3(-15.3,0,-12.8)
		point.y = app.worlds.sample_bed_height(point.x,point.z)+0.06
		app.player.global_position = point
		town.boat.cargo["reef_scallop"] = 2
		app.inventory.add_item("reef_conch",3)
		app.residents.relationships["bay_fisher"] = ["met"]
		app.residents.progress["first_reef_visit"] = {"phase":"active"}
		app.luminaires.spawn("shared_coastal_floor_lamp",Vector3(-5.7,2.68,-1.6),0.3,true,1.0,"g23-fixture-owned","floor",true)
		checks["g22_write"] = not app.worlds.g23_town_enabled and app.save_session_state().saved
	elif args.has("--g23-fixture-read"):
		var state: Dictionary = app.load_session_state()
		checks["g22_read_in_g23"] = app.worlds.g23_town_enabled and state.get("loaded",false)
		if checks.g22_read_in_g23:
			var shell: Node3D = town.production_buildings["terrace_house"].node
			var player_before: Vector3 = app.player.global_position
			var local := shell.to_local(player_before)
			checks["old_outdoor_overlap_recovered"] = absf(local.z)>float(town.production_buildings["terrace_house"].spec.size[1])/2+0.45 or absf(local.x)>float(town.production_buildings["terrace_house"].spec.size[0])/2+0.45
			checks["bag_and_cargo"] = int(town.boat.cargo.get("reef_scallop",0))==2 and app.inventory.get_count("reef_conch")==3
			checks["same_berth"] = town.boat.anchor.distance_to(town.boat.berth)<0.001 and is_equal_approx(town.boat.yaw,town.boat.berth_yaw)
			checks["relationship_and_actors"] = app.residents.relationships.get("bay_fisher",[]) == ["met"] and app.residents.actors.size()==3
			checks["active_quest"] = app.residents.progress.get("first_reef_visit",{}).get("phase") == "active"
			checks["owned_lamp"] = app.luminaires.serialize().items.any(func(item): return item.instanceId=="g23-fixture-owned" and item.ownedByPlayer)
			checks["cat"] = is_instance_valid(app.cat_companion)
			app.inventory.add_item("shell_scallop",2)
			var value: int = app.inventory.get_total_shell_value()
			var sale: Dictionary = app.execute_trade_offer("offer_stoneware_cup")
			checks["exact_exchange"] = sale.ok and app.inventory.get_count("decor_stoneware_cup")==1 and app.inventory.get_total_shell_value()==value-2 and int(town.boat.cargo["reef_scallop"])==2
			for i in 12:
				await physics_frame
			checks["relocated_pose_supported"] = app.player.is_on_floor() and app.player.global_position.y > 0.14
	elif args.has("--g23-archive-read"):
		var archive: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var restored: Dictionary = app.load_session_state()
		checks["g22_archive_loaded"] = archive is Dictionary and not archive.has("townLayout") and restored.get("loaded", false)
		if checks.g22_archive_loaded:
			var expected: Dictionary = archive.worldStates.town.coastalBoat
			var actual: Dictionary = town.boat.snapshot()
			checks["aboard_original_boat"] = app.player.boat_riding and actual.id == expected.id
			checks["boat_pose"] = Vector2(actual.xz[0],actual.xz[1]).distance_to(Vector2(expected.xz[0],expected.xz[1])) < 0.01 and is_equal_approx(actual.yaw, expected.yaw)
			checks["cargo_and_capacity"] = town.boat.cargo_count() == 1 and int(actual.cargo.get("reef_scallop",0)) == 1 and town.boat.CARGO_CAPACITY == 32
			var resident_save: Dictionary = app.residents.serialize()
			checks["resident_progress"] = resident_save.relationships == archive.residentLife.relationships and resident_save.quests == archive.residentLife.quests and app.residents.actors.size() == 3
			checks["current_bag"] = app.inventory.serialize().stacks == archive.inventory.stacks
			checks["fixture_slot"] = app.session_path == args[slot + 1]
	else:
		checks["layout_and_save_isolation"] = town.production_buildings.is_empty() and not app.worlds.g23_town_enabled and app.session_path == args[slot+1]
		checks["legacy_world_mode"] = app.worlds.g20_coast_enabled == args.has("--g20-coast") and (town.boat != null) == (args.has("--g20-coast") and args.has("--g22-boating"))
		var source := args.find("--g23-reject-save")
		if source >= 0 and source + 1 < args.size():
			var candidate: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[source + 1]))
			checks["v3_save_rejected"] = candidate is Dictionary and app.validate_save_payload(candidate).get("reason") == "INCOMPATIBLE_TOWN_LAYOUT"
			if FileAccess.file_exists(app.session_path):
				var previous := FileAccess.get_sha256(app.session_path)
				var rejected: Dictionary = app.load_session_state()
				checks["v3_file_refused_intact"] = not rejected.get("loaded",true) and rejected.get("reason") == "INCOMPATIBLE_TOWN_LAYOUT" and previous == FileAccess.get_sha256(app.session_path)
	print("G23_CONTRACT ",JSON.stringify(checks))
	var ok := not checks.is_empty() and not checks.values().has(false)
	await app.audio_env.stop_for_exit()
	quit(0 if ok else 1)
