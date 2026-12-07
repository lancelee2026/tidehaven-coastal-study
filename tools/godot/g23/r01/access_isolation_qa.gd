extends SceneTree
## Check an actual pre-S3 R01 save on isolated copies and each frozen entry point.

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
	var town: Node = app.worlds.town
	app._dismiss_intro("skipped")
	var file: String = app.session_path
	var hash := FileAccess.get_sha256(file)
	var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	var saved: Dictionary = payload.residentLife.poses.cafe_keeper
	var old: Vector3 = town.vector(saved.at)
	var result: Dictionary = app.load_session_state()
	var keeper: Node3D = app.residents.actors.cafe_keeper
	var local_stop: Vector3 = town.world_to_local("cafe_wharf",keeper.route.back())
	var checks := {"slotUnchanged":not hash.is_empty() and hash == FileAccess.get_sha256(file),
		"routeSize":keeper.route.size(),"runtimeLastLocal":str(local_stop),
		"town":app.worlds.g23_town_enabled,"r01":app.worlds.g23_r01_enabled,"boat":town.boat != null,
		"coast":app.worlds.g20_coast_enabled,"fixtureHash":hash}
	var ok: bool = checks.slotUnchanged and keeper.route.size() == 5
	if app.worlds.g23_r01_enabled:
		var new_local: Vector3 = town.world_to_local("cafe_wharf",keeper.global_position)
		checks.merge({"legacyLocal":str(town.world_to_local("cafe_wharf",old)), "restoredLocal":str(new_local),
			"savedDwell":saved.dwell,"restoredDwell":keeper.dwell,"savedTarget":saved.target,
			"restoredTarget":keeper.target,"savedDirection":saved.direction,"restoredDirection":keeper.direction})
		ok = ok and result.get("loaded",false) and new_local.distance_to(Vector3(3.18,0,3.85)) < 0.08
		ok = ok and keeper.target == saved.target and keeper.direction == saved.direction and absf(keeper.dwell - saved.dwell) < 0.2
	else:
		checks["reason"] = result.get("reason")
		ok = ok and town.correction.is_empty() and local_stop.distance_to(Vector3(2.4,0,3.85)) < 0.01
		ok = ok and not result.get("loaded",true) and checks.reason == "INCOMPATIBLE_TOWN_LAYOUT"
	print("S3_ISOLATION ", JSON.stringify({"ok":ok,"checks":checks}))
	await app.audio_env.stop_for_exit()
	quit(int(not ok))
