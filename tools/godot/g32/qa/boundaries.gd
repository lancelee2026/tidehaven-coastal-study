extends "../pose_closure.gd"
## Test-driver fixtures for cross-world F9 and a deliberately impossible save.

func _restore_slice() -> void:
	var saved := _fixture_json(app.session_path)
	var prior: String = app.current_world
	# The canonical town mounts the continuous shops. Use the API only to put
	# the player in the standalone cottage before invoking native F9.
	app.travel_to_world("cottage")
	await _pause(1.0)
	checks.fixtureUnmountedTown = prior == "town" and app.current_world == "cottage" and app.worlds.town == null
	_data["crossWorldFixture"] = {"from": prior, "worldBeforeF9": app.current_world,
		"mountedResidents": app.residents.actors.keys(), "mode": "API travel fixture, then native F9"}
	pilot = app.player
	cam = pilot.camera
	var prior_slot_sha: String = FileAccess.get_sha256(app.session_path)
	var prior_tick := Engine.get_physics_frames()
	_key(KEY_F9, true)
	Input.flush_buffered_events()
	_key(KEY_F9, false)
	Input.flush_buffered_events()
	checks.trueF9Synchronous = app.life_ui.toast_label.text.contains("已恢复") and Engine.get_physics_frames() == prior_tick
	checks.nativeF9RemountedTown = app.current_world == "town" and app.worlds.town != null
	if not checks.nativeF9RemountedTown or not checks.get("trueF9Synchronous", false):
		return
	var positions := {}
	for id in CURATED:
		var actor := _actor(id)
		var on_disk: Dictionary = saved.residentLife.poses[id]
		var current := _actor_sample(actor)
		var ground := _geometry_at(actor, _point(current.at))
		var xz := _xz_distance(_point(on_disk.at), _point(current.at))
		checks["crossP0_" + id] = xz <= .10 and absf(float(current.at[1]) - float(on_disk.at[1])) <= .10 \
			and absf(wrapf(float(current.yaw) - float(on_disk.yaw), -PI, PI)) <= .26 and ground.supported and ground.unoccupied
		checks["crossState_" + id] = current.target == int(on_disk.target) and current.phase == int(on_disk.phase) \
			and current.point == on_disk.point and absf(float(current.dwell) - float(on_disk.dwell)) <= .001
		positions[id] = {"disk":on_disk,"p0":current,"geometry":ground}
	_data["crossP0"] = positions
	checks.crossDiskUnchanged = prior_slot_sha == FileAccess.get_sha256(app.session_path)
	var actual_doors: Dictionary = app.worlds.get_doors_state_dict()
	var saved_doors: Dictionary = saved.get("doors", {})
	checks.restoredDoorStates = saved_doors.keys().all(func(id): return actual_doors.get(id) == saved_doors[id])
	_data["doorsAfterNativeF9"] = {"expected": saved_doors, "actual": actual_doors}
	await _impossible_pose(saved)


func _impossible_pose(saved: Dictionary) -> void:
	var slot: String = app.session_path
	var source_sha := FileAccess.get_sha256(slot)
	var fault := saved.duplicate(true)
	var before := _actor_sample(_actor("bay_fisher"))
	var at: Array = fault.residentLife.poses.bay_fisher.at
	at[1] += 4.0
	var path := _thermal_dir.path_join("fault-slot.json")
	var output := FileAccess.open(path, FileAccess.WRITE)
	output.store_string(JSON.stringify(fault))
	output.close()
	var fault_sha := FileAccess.get_sha256(path)
	app.session_path = path
	_key(KEY_F9, true)
	Input.flush_buffered_events()
	_key(KEY_F9, false)
	Input.flush_buffered_events()
	var after := _actor_sample(_actor("bay_fisher"))
	var geometry := _geometry_at(_actor("bay_fisher"), _point(after.at))
	var toast: String = app.life_ui.toast_label.text
	var unchanged := FileAccess.get_sha256(path) == fault_sha and FileAccess.get_sha256(slot) == source_sha
	var next_path := _thermal_dir.path_join("fault-resaved.json")
	app.session_path = next_path
	_key(KEY_F5, true)
	Input.flush_buffered_events()
	_key(KEY_F5, false)
	Input.flush_buffered_events()
	app.session_path = slot
	var recovered := _fixture_json(next_path)
	var resaved: Dictionary = recovered.get("residentLife", {}).get("poses", {}).get("bay_fisher", {})
	_data["noSafePoint"] = {"scope":"synthetic +4m only, native F9, F5 to separate slot",
		"inputAt":at,"pre":before,"post":after,"geometry":geometry,"toast":toast,
		"resavedFisher":resaved,"unchangedHashes":unchanged}
	checks.faultInputsNotOverwritten = unchanged and not FileAccess.file_exists(path + ".corrupt")
	checks.noAirborneTeleport = geometry.supported and geometry.unoccupied and _point(before.at).distance_to(_point(after.at)) <= .10
	checks.faultResavesActualPose = not resaved.is_empty() and _point(resaved.at).distance_to(_point(after.at)) <= .001
