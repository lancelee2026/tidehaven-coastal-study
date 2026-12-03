extends SceneTree
## Native rendering and keyboard/physics where noted, isolated state fixtures for other assertions.

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--evidence")
	var dest := args[idx+1] if idx >= 0 else "/tmp/g08-invariants"
	DirAccess.make_dir_recursive_absolute(dest)
	var host = load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	var runner = load("res://scripts/g08_validation.gd").new()
	host.add_child(runner)
	runner.host = host
	runner.district = dest
	runner.route_clock = Time.get_ticks_usec()
	await runner._wait_frames(45)
	await runner._await_scene()
	var town = host.worlds.town
	var checks := {}
	var rows: Array = []
	var active_route: bool = await runner._depart() and await runner._follow(runner.STREET)
	checks["street_walk"] = active_route
	if active_route:
		checks["cafe_entry"] = await runner._visit("cafe")
		checks["cafe_exit"] = await runner._visit("cafe",false)
		var id := "cafe_wharf"
		var door_id := "cafe_wharf.door.2.40.2.40"
		var street: Vector3 = town.local_to_world(id,Vector3(2.4,0,3.5))
		var inside: Vector3 = town.local_to_world(id,Vector3(2.4,0,1.25))
		var focus: Vector3 = town.local_to_world(id,Vector3(2.4,1.0,2.40))
		await runner._walk(street,.30,7)
		var previous: Dictionary = host.worlds.get_doors_state_dict()
		await runner._aim_player_via_mouse_motion(focus,5)
		if previous.get(door_id,false):
			await runner._tap_key(KEY_E)
		var blocked: bool = not await runner._walk(inside,.24,2.5)
		var closed: Dictionary = host.worlds.get_doors_state_dict()
		checks["real_closed_door_blocked"] = blocked and not closed.get(door_id,true)
		checks["other_building_door_unaffected"] = closed.get("grocery_harbor.door.-2.40.2.40") == previous.get("grocery_harbor.door.-2.40.2.40")
		await runner._aim_player_via_mouse_motion(focus,5)
		await runner._tap_key(KEY_E)
		checks["real_reopened_door_entered"] = await runner._walk(inside,.28,5)
		await runner._visit("cafe",false)
		await runner._walk(Vector3(5.18,0,-15.1),.34,6)
		await runner._tap_key(KEY_R)
		await runner._tap_key(KEY_R)
		await runner._aim_player_via_mouse_motion(Vector3(3,4,-22.7),7)
		await runner._shot("night-street-northbound")

	# Isolate storage coordinates for two copies under the production serializer.
	for id in ["cafe_wharf","grocery_harbor"]:
		var pos: Vector3 = town.local_to_world(id,Vector3(1.6,0,0.8))
		host.luminaires.spawn("shared_coastal_table_lamp",pos,0.64,true,1.0,id+".fixture_test","floor",true,"lamp_table_ceramic")
	var saved: Dictionary = host.save_session_state(dest.path_join("g08-fixture-save.json"))
	var full: Dictionary = saved.get("payload", {})
	var item_list: Array = full.get("placedByWorld", {}).get("town", [])
	var scopes: Array = []
	for item in item_list:
		if str(item["instanceId"]).ends_with(".fixture_test"):
			scopes.append(item["buildingInstanceId"])
	checks["same_asset_different_building_scopes"] = scopes.has("cafe_wharf") and scopes.has("grocery_harbor")
	var loaded: Dictionary = host.load_session_state(dest.path_join("g08-fixture-save.json"))
	checks["instance_local_save_reload"] = loaded.get("loaded",false)
	if checks["same_asset_different_building_scopes"]:
		for item in item_list:
			if not str(item["instanceId"]).ends_with(".fixture_test"):
				continue
			var copied: Dictionary = full.duplicate(true)
			for candidate in copied["placedByWorld"]["town"]:
				if candidate["instanceId"] == item["instanceId"]:
					candidate["buildingInstanceId"] = "unknown_room"
			checks["unknown_instance_rejected"] = not host.validate_save_payload(copied).get("valid",true)
			break

	# Exercise the same zone activation directly to isolate resource lifetimes.
	# The player stays on the legitimate street. The 10 consecutive cycles
	# represent mocked distance readings, not 10 walks through the harbor.
	host.set_process(false)
	for i in 10:
		var begin := Time.get_ticks_usec()
		town.update_transit(Vector3(112,2,0))
		await runner._wait_frames(3)
		var released: bool = town.port_group == null and not town.records.has("east_wharf")
		var nodes_off := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		town.update_transit(Vector3(10,2,-24))
		await runner._wait_frames(3)
		rows.append({"cycle":i+1,"released":released,
			"reactivated":town.port_group != null and town.records.has("east_wharf"),
			"nodes_off":nodes_off,"nodes_on":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"objects_on":Performance.get_monitor(Performance.OBJECT_COUNT),"peak_mount_ms":town.port_mount_ms,
			"wall_ms":float(Time.get_ticks_usec()-begin)/1000.0})
	host.set_process(true)
	checks["harbor_releases"] = rows.all(func(item): return item["released"] and item["reactivated"])
	var legacy_idx := args.find("--legacy")
	if legacy_idx >= 0:
		var path := args[legacy_idx+1]
		var old_sha := FileAccess.get_sha256(path)
		var old: Dictionary = host.load_session_state(path)
		checks["frozen_g07_legacy_read_only"] = old.get("loaded",false) and old_sha == FileAccess.get_sha256(path)
	var report := {"build":host.G07_BUILD,"checks":checks,"harbor_cycles":rows,
		"input":"Godot key/mouse for street and doors; isolated APIs for synthetic two-building save and stream distances"}
	var file := FileAccess.open(dest.path_join("invariants.json"),FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report,"  "))
		file.close()
	quit(0)
