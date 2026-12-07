extends "development.gd"
## Independent native route. All positions on the route come from normal input.

var cycles := []
var scene_checks := {}

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	_run_start_us = Time.get_ticks_usec()
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	await _pause(1.0)
	app._dismiss_intro("skipped")
	await _capture_mouse()
	if qa_mode == "r01-player-import":
		await _player_import()
		return
	if qa_mode == "r01-trade":
		await _trade_from_fixture()
		return
	if qa_mode == "r01-seat-capture":
		await _seat_from_fixture()
		return
	if qa_mode in ["r01-cafe-door", "r01-north-loop"]:
		await _tap(KEY_F9)
		await _pause(0.4)
		if qa_mode == "r01-cafe-door":
			var visited := await _shop("cafe_wharf",2.4)
			await _report(visited)
		else:
			var walked := await _walk([Vector2(-34.7,-214.7),Vector2(-38.8,-215.3),Vector2(-43.1,-213.9),
				Vector2(-46.05,-208.6),Vector2(-47.4,-203),Vector2(-42,-210),Vector2(-36,-210),
				Vector2(-30,-208)],"native_north_court_loop")
			await _report(walked)
		return
	if qa_mode == "r01-seat-restart":
		await _tap(KEY_F9)
		await _pause(0.5)
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var error: float = pilot.global_position.distance_to(town.vector(saved.player.pos))
		var yaw_error := absf(wrapf(pilot.rotation.y - float(saved.player.yaw),-PI,PI))
		checks_s2 = {"positionErrorM":error, "yawErrorRad":yaw_error, "building":town.building_at(pilot.global_position),
			"seatedAfterReload":pilot.is_seated,"savedSeat":saved.player.isSeated,
			"layout":saved.townLayout,"onFloor":pilot.is_on_floor()}
		await _report(error < 0.10 and yaw_error < 0.01 and checks_s2.building == "cafe_wharf" and not pilot.is_seated and pilot.is_on_floor())
		return
	var inside := Vector2(-6.50,-1.15)
	var outside := Vector2(-6.52,0.8)
	var route: Array = town.production.roads.filter(func(r): return r.id == "saltwind_commute").front().points
	var commute: Array = route.map(func(at): return Vector2(at[0],at[2]))
	var tide := commute.find(Vector2(-30,-187))
	var back: Array = commute.slice(0,tide)
	back.reverse()
	var porch := HOME_APPROACH.duplicate()
	porch.reverse()
	await _walk([inside],"home_alignment",0.20)
	await _pause(12.0)
	_residency("initial_home")
	for lap in range(1,3):
		if not await _cottage_door(inside):
			await _finish_qa(false)
			return
		var door: Vector3 = pilot.global_position
		prev = door
		travel_m = 0
		var started := Time.get_ticks_msec()
		physics_frame.connect(_walk_distance)
		var reached := await _walk(HOME_APPROACH + commute.slice(1,tide+1),"lap_%d_outbound" % lap)
		physics_frame.disconnect(_walk_distance)
		cycles.append({"lap":lap,"reached":reached,"walkM":travel_m,
			"seconds":(Time.get_ticks_msec()-started)/1000.0})
		if not reached:
			await _finish_qa(false)
			return
		if lap == 1 and qa_mode != "r01-lifecycle":
			await _tap(KEY_F5)
			_copy_slot("street-start.json")
			if not await _town_visits() or not await _walk([Vector2(-30,-208),Vector2(-29.45,-203),
				Vector2(-30,-198),Vector2(-30.6,-193),Vector2(-30,-187)],"north_to_tide"):
				await _finish_qa(false)
				return
		if not await _walk([Vector2(-27.1,-187),Vector2(-26.6,-187),Vector2(-25.6,-187)],"hall_residency",0.29):
			await _finish_qa(false)
			return
		await _pause(10.0)
		_residency("town_%d" % lap)
		var returned := await _walk([Vector2(-26.9,-187),Vector2(-30,-187)],"hall_exit",0.28)
		returned = returned and await _walk(back + porch.slice(1) + [outside],"lap_%d_return" % lap)
		returned = returned and await _cottage_door(outside,true)
		if not returned:
			await _finish_qa(false)
			return
		await _pause(12.0)
		_residency("returned_home_%d" % lap)
		cycles.back()["returned"] = town.building_at(pilot.global_position) == "cottage"
	await _finish_qa(cycles.all(func(lap): return lap.get("returned",false)))

func _copy_slot(name: String) -> void:
	if FileAccess.file_exists(app.session_path):
		DirAccess.copy_absolute(app.session_path,out_dir.path_join(name))

func _player_import() -> void:
	var source := out_dir.path_join("v3-input.json")
	var source_hash := FileAccess.get_sha256(source)
	# Redirect the built-in default-source reader to the disposable fixture.
	app.r01_import_path = source
	await _tap(KEY_F9)
	await _pause(0.4)
	var at: Vector3 = town.world_to_local("cafe_wharf",pilot.global_position)
	var yaw_error := absf(wrapf(pilot.rotation.y - town.records.cafe_wharf.node.global_rotation.y - 0.45,-PI,PI))
	var imported := at.distance_to(Vector3(0.42,0.06,0.8)) < 0.09 and yaw_error < 0.02
	await _tap(KEY_F5)
	await _pause(0.3)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	checks_s2 = {"f9Imported":imported,"localPosition":str(at),"yawErrorRad":yaw_error,
		"f5WroteNewLayout":saved is Dictionary and saved.get("townLayout") == "g23-r01-v1",
		"sourceUnchanged":not source_hash.is_empty() and source_hash == FileAccess.get_sha256(source)}
	if imported and await _walk([_local_xz("cafe_wharf",2.90,0.95),_local_xz("cafe_wharf",2.90,0),
		_local_xz("cafe_wharf",2.85,-0.77)],"imported_cafe_seat",0.24):
		await _tap(KEY_C)
		checks_s2["seated"] = pilot.is_seated and pilot.active_seat.id == "cafe_wharf.sea_bench"
		if checks_s2.seated:
			await _snap("cafe_sea_window_input")
			await _tap(KEY_C)
			checks_s2["stood"] = not pilot.is_seated
			checks_s2["cafeSeat"] = scene_checks.cafeSeat
	await _report(checks_s2.f9Imported and checks_s2.f5WroteNewLayout and checks_s2.sourceUnchanged)

func _trade_from_fixture() -> void:
	await _tap(KEY_F9)
	await _pause(0.4)
	var value: int = app.inventory.get_total_shell_value()
	var cup: int = app.inventory.get_count("decor_stoneware_cup")
	var keeper: Node3D = app.residents.actors.grocery_keeper
	await _aim_player_toward(pilot,cam,keeper.global_position + Vector3.UP * 1.4,25)
	await _tap(KEY_E)
	var dialogue: bool = app.residents.active_id == "grocery_keeper"
	if dialogue:
		await _tap(KEY_ENTER)
	var opened: bool = app.life_ui.shop_panel.visible
	var clicked := false
	if opened:
		await process_frame
		for row in app.life_ui.shop_offers_box.get_children():
			if not str(row.get_child(0).text).contains("陶杯"):
				continue
			var button: Button = row.get_child(1)
			var center := button.get_global_rect().get_center()
			for pressed in [true,false]:
				var event := InputEventMouseButton.new()
				event.position = center
				event.global_position = center
				event.button_index = MOUSE_BUTTON_LEFT
				event.pressed = pressed
				Input.parse_input_event(event)
				await process_frame
			clicked = true
			break
	checks_s2 = {"actualShopPanel":opened,"keeperDialogue":dialogue,"clickedCupButton":clicked,
		"startingValue":value,"endingValue":app.inventory.get_total_shell_value(),
		"startingCups":cup,"endingCups":app.inventory.get_count("decor_stoneware_cup"),
		"boatCargo":boat.cargo}
	await _report(opened and clicked and checks_s2.endingValue == value - 2 and checks_s2.endingCups == cup + 1)

func _seat_from_fixture() -> void:
	await _tap(KEY_F9)
	await _pause(0.4)
	var id := "cafe_wharf"
	var inside: bool = town.building_at(pilot.global_position) == id
	var reached := inside and await _walk([_local_xz(id,2.90,0.95),_local_xz(id,2.90,0),
		_local_xz(id,2.85,-0.77)],"cafe_seat_approach",0.24)
	if reached:
		await _tap(KEY_C)
	var seated: bool = pilot.is_seated and pilot.active_seat.id == "cafe_wharf.sea_bench"
	if seated:
		await _snap("cafe_sea_window_input")
		await _tap(KEY_C)
	var stood: bool = seated and not pilot.is_seated and town.building_at(pilot.global_position) == id
	var landing := _local_xz(id,2.4,1.40)
	var exited := stood and await _walk([_local_xz(id,2.92,0.2),_local_xz(id,2.9,0.95),landing],
		"cafe_return_to_door",0.24)
	if exited:
		var door := "cafe_wharf.door.2.40.2.40"
		if not app.worlds.get_doors_state_dict().get(door,false):
			await _aim_player_toward(pilot,cam,town.local_to_world(id,Vector3(2.4,1.17,2.4)),24)
			await _tap(KEY_E)
		exited = await _walk([_local_xz(id,2.4,3.55),_local_xz(id,2.4,4.65)],"cafe_exit_to_apron",0.25)
		exited = exited and town.building_at(pilot.global_position) != id
	var reentered := exited and await _shop(id,2.4)
	var north_loop := reentered and await _walk([Vector2(-34.7,-214.7),Vector2(-38.8,-215.3),
		Vector2(-43.1,-213.9),Vector2(-46.05,-208.6),Vector2(-47.4,-203),Vector2(-42,-210),
		Vector2(-36,-210),Vector2(-30,-208)],"north_court_independent_loop")
	checks_s2["fixtureInside"] = inside
	checks_s2["seated"] = seated
	checks_s2["stood"] = stood
	checks_s2["exitedToApron"] = exited
	checks_s2["enteredAndExitedByDoor"] = reentered
	checks_s2["northLoop"] = north_loop
	checks_s2["cafeSeat"] = scene_checks.get("cafeSeat",{})
	await _report(stood and checks_s2.cafeSeat.get("saved",false))

func _snap(name: String) -> void:
	if name == "cafe_sea_window_input":
		await _tap(KEY_F5)
		_copy_slot("seated-f5.json")
		var seat: Dictionary = pilot.active_seat
		scene_checks["cafeSeat"] = {"id":seat.id,"position":str(cam.global_position),
			"view":str(-cam.global_basis.z),"staysSeatedAfterF5":pilot.is_seated,
			"saved":FileAccess.file_exists(out_dir.path_join("seated-f5.json"))}
	await super._snap(name)

func _residency(label: String) -> void:
	var stream: Node = app.worlds.reef_water.g20_stream
	var row := _prod_snapshot(stream,stream.center)
	var furnishings := {}
	var residents := {}
	var shell_count := 0
	for rec in town.production_buildings.values():
		shell_count += int(rec.node.is_inside_tree())
		if rec.has("furnishings"):
			furnishings[rec.spec.id] = {"mounted":rec.furnishings.mesh != null,
				"cached":rec.get("furnishingsMesh") != null}
	for id in app.residents.actors:
		var actor: Node3D = app.residents.actors[id]
		residents[id] = {"position":str(actor.global_position),"state":actor.snapshot(),
			"routePoints":actor.route.size()}
	row.merge({"stage":label,"furnishings":furnishings,"shells":shell_count,
		"mounts":town.interior_mounts,"interiorReleases":town.interior_releases,
		"portMounted":is_instance_valid(town.port_group),"onFloor":pilot.is_on_floor(),
		"building":town.building_at(pilot.global_position),"residents":residents})
	observations.append(row)

func _finish_qa(ok: bool) -> void:
	_write_json("cycles.json",{"ok":ok,"cycles":cycles,"residency":observations,"sceneChecks":scene_checks})
	await _report(ok)
