extends SceneTree
## Contract fixture for loading a v3 non-town save and entering town later.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var slot := args.find("--g10-qa-slot")
	if slot < 0 or slot + 1 >= args.size() or not args[slot + 1].begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	app._dismiss_intro("skipped")
	var source := args[slot + 1]
	var source_hash := FileAccess.get_sha256(source)
	var loaded: Dictionary = app.load_session_state()
	if args.has("--outdoor"):
		var at: Vector3 = app.player.global_position
		for i in 12:
			await physics_frame
		var after: Vector3 = app.player.global_position
		var unchanged := source_hash == FileAccess.get_sha256(source)
		var on_ground: bool = app.player.is_on_floor() and absf(after.y - app.worlds.sample_bed_height(after.x,after.z)) < 0.12
		var same_xz := Vector2(after.x,after.z).distance_to(Vector2(-15.3,-12.8)) < 0.10
		var ok: bool = loaded.get("loaded",false) and on_ground and same_xz and unchanged
		print("R01_SAVE_CHECK ",JSON.stringify({"ok":ok,"restored":str(at),"settled":str(after),
			"onRestoredGround":on_ground,"sameXZ":same_xz,"sourceUnchanged":unchanged}))
		await app.audio_env.stop_for_exit()
		quit(0 if ok else 1)
		return
	var checks := {"loadedOutsideTown":loaded.get("loaded",false) and app.current_world == "cottage",
		"placedPending":app.r01_placed_items_pending, "residentPosePending":app.residents.r01_legacy_poses_pending}
	var next := source.get_base_dir().path_join("delayed-r01.json")
	var saved: Dictionary = app.save_session_state(next)
	checks["pendingSaved"] = saved.get("saved",false) and saved.get("payload",{}).get("legacyR01TownState",false)
	if checks.pendingSaved:
		var resumed: Dictionary = app.load_session_state(next)
		checks["pendingReloaded"] = resumed.get("loaded",false) and app.r01_placed_items_pending
		app.load_world("town",true,"default",true)
		var town: Node = app.worlds.town
		var porch := false
		var room := false
		for item in app.luminaires.serialize().items:
			var at: Vector3 = town.world_to_local("cafe_wharf",town.vector(item.at))
			if item.instanceId == "r01-migration-porch-lamp":
				porch = at.distance_to(Vector3(2.32,0.03,3.12)) < 0.025
			if item.instanceId == "r01-migration-room-lamp":
				room = at.distance_to(Vector3(0.60,0,-0.40)) < 0.025
		checks["bothAnchorsMigrated"] = room and porch
		checks["pendingCleared"] = not app.r01_placed_items_pending and not app.residents.r01_legacy_poses_pending
		var fisher: Node3D = app.residents.actors.bay_fisher
		checks["fisherAndQuest"] = town.building_at(fisher.global_position) == "saltwind_tide_hall" and app.residents.progress.get("first_reef_visit",{}).get("phase") == "active"
		checks["boatAndCargo"] = town.boat.cargo.get("reef_scallop") == 2 and town.boat.anchor.distance_to(town.boat.berth) < 0.01
		var final: Dictionary = app.save_session_state(next)
		checks["finalMarkerCleared"] = final.get("saved",false) and not final.get("payload",{}).has("legacyR01TownState")
	checks["sourceUnchanged"] = source_hash == FileAccess.get_sha256(source)
	print("R01_SAVE_CHECK ",JSON.stringify({"ok":not checks.values().has(false),"checks":checks,"scope":"isolated non-town contract fixture"}))
	await app.audio_env.stop_for_exit()
	quit(0 if not checks.values().has(false) else 1)
