extends "independent_navigation.gd"
## R01 development replay. Reuses the recorded native-input drivers. This script never seeds player pose or gameplay fields.

func _extra_check() -> void:
	var signatures := {}
	for method in get_method_list():
		if method.name in ["_walk_route","_move_toward_xz","_aim_player_toward"]:
			signatures[method.name] = method.args.map(func(arg): return arg.name)
	_data["driverSignatures"] = signatures
	checks.driverSignatures = signatures.get("_walk_route") == ["points","tolerance","sprint"] \
		and signatures.get("_move_toward_xz") == ["player","cam","target","tol","max_secs","sprint"] \
		and signatures.get("_aim_player_toward") == ["player","cam","target","steps"]
	if not checks.driverSignatures or _arg("--g34c-case","") == "preflight":
		return
	await super._extra_check()

func _centerline(layout: Dictionary, road_id: String) -> Array:
	for road in layout.roads:
		if road.id == road_id:
			return road.points.map(func(at): return Vector3(at[0],at[1],at[2]))
	return []

func _berth_route() -> Array:
	var shore := _centerline(app.worlds.town.data, "coast_walk")
	var route := shore.slice(0,10)
	route.append(Vector3(5.18,3.02,-23.8))
	route.append_array(HOME_DOCK.slice(10))
	return route

func _walk_route(points: Array, tolerance: float, sprint: bool) -> bool:
	for goal: Vector3 in points:
		if not _stop.is_empty():
			return false
		var started := Time.get_ticks_msec()
		var begin: Vector3 = pilot.global_position
		await _aim_player_toward(pilot,cam,Vector3(goal.x,cam.global_position.y,goal.z),16)
		var reached := await _move_toward_xz(pilot,cam,goal,tolerance,9.0,sprint)
		var feet: Vector3 = pilot.global_position
		var delta := goal - feet
		delta.y = 0
		var seconds := maxf((Time.get_ticks_msec() - started) / 1000.0,.001)
		var support := PhysicsRayQueryParameters3D.create(feet + Vector3.UP*.32,feet - Vector3.UP*.55,2,[pilot.get_rid()])
		var ground: Dictionary = pilot.get_world_3d().direct_space_state.intersect_ray(support)
		var clearance := KinematicCollision3D.new()
		var blocked: bool = delta.length() > .035 and pilot.test_move(pilot.global_transform, delta.limit_length(.30), clearance)
		var normal: Vector3 = ground.get("normal",Vector3.ZERO)
		_data.loop.append({"atMs":Time.get_ticks_msec(),"goal":_bare(goal),"start":_bare(begin),"feet":_bare(feet),
			"camera":_bare(cam.global_position),"reached":reached,"remainingM":delta.length(),"waterMode":pilot.water_mode,
			"averageMps":feet.distance_to(begin)/seconds,"velocity":_bare(pilot.velocity),"grounded":pilot.is_on_floor(),
			"support":str(ground.collider.get_path()) if ground.has("collider") else "",
			"slopeDegrees":rad_to_deg(Vector3.UP.angle_to(normal)) if normal != Vector3.ZERO else null,
			"capsuleProbe":{"blocked":blocked,"collider":str(clearance.get_collider().get_path()) if blocked else "",
				"normal":_bare(clearance.get_normal()) if blocked else [],"probeM":minf(delta.length(),.30)}})
		_write_report()
		if not reached:
			await _photo("route-stop-player-camera")
			return false
	return true

func _home() -> void:
	_set_marker("r01_walk_home_to_berth")
	_data["fixtureScope"] = "Normal home spawn, native keyboard and mouse only. No F9 unless continuing an earlier natural F5."
	_data["initialFeet"] = _bare(pilot.global_position)
	await _tap(KEY_B)
	if not await _walk_route(HOME_DOCK.slice(0,1),.28,false):
		checks.homeInterior = false
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.homeInterior = await _walk_route(HOME_DOCK.slice(1,2),.29,false)
	if not checks.homeInterior:
		return
	checks.gearApproach = await _walk_route([Vector3(-5.60,0,2.68)],.32,false)
	if checks.gearApproach:
		await _aim(app.dive_gear.to_global(Vector3(0,.36,.22)))
		await _tap(KEY_E)
		checks.preparedGear = app.audio_env.scuba_gear_mode
		await _tap(KEY_N)
		await _walk_route([HOME_DOCK[1]],.25,false)
	if not await _walk_route([HOME_DOCK[2]],.24,false):
		checks.homeSteps = false
		return
	checks.homeSteps = true
	checks.homeToBerth = await _walk_route(_berth_route(),.18,false)
	if checks.homeToBerth:
		await _aim(boat.anchor + Vector3.UP*.42)
		await _photo("original-berth-from-home")
		await _checkpoint("home-to-original-berth")

func _cargo_checks() -> void:
	_set_marker("r01_reef_catch_and_native_cargo")
	await _checkpoint("reef-catch-and-same-boat-before-cargo")
	_data["observedOnReef"] = app.marine_journal.observed.duplicate()
	_write_report()
	var initial: int = app.inventory.get_count(ITEM)
	await _tap(KEY_I)
	await _pause(.3)
	var ui = app.life_ui
	var pick: OptionButton = ui.cargo_pick
	if not pick.is_visible_in_tree() or pick.item_count != 1 or pick.get_item_metadata(0) != ITEM:
		checks.cargoSelection = false
		return
	for control: Button in [ui.cargo_put,ui.cargo_take]:
		var scroll := _scroll_ancestor(control)
		if scroll != null:
			scroll.ensure_control_visible(control)
			await process_frame
		await _pointer_click(control.get_global_rect().get_center())
		await _pause(.3)
		if control == ui.cargo_put:
			checks.cargoStow = app.inventory.get_count(ITEM) == initial - 1 and boat.cargo.get(ITEM,0) == 1
	checks.cargoReturn = app.inventory.get_count(ITEM) == initial and not boat.cargo.has(ITEM)
	await _tap(KEY_ESCAPE)
	await _capture_mouse()

func _town() -> void:
	_set_marker("r01_port_to_grocery")
	_data["inputSaveSha"] = FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.55)
	await _capture_mouse()
	var from_port := _berth_route().slice(6)
	from_port.reverse()
	checks.portToRoad = await _walk_route(from_port,.30,false)
	if not checks.portToRoad:
		return
	var town: Node3D = app.worlds.town
	var commute := _centerline(town.correction, "saltwind_commute")
	checks.groceryCommute = await _walk_route(commute,.56,true)
	if not checks.groceryCommute:
		return
	var front: Vector3 = town.local_to_world("grocery_harbor",Vector3(-2.4,0,4.65))
	var porch: Vector3 = town.local_to_world("grocery_harbor",Vector3(-2.4,0,3.55))
	var entry: Vector3 = town.local_to_world("grocery_harbor",Vector3(-2.4,0,1.43))
	checks.shopDoorApproach = await _walk_route([Vector3(-26.85,0,-212.45),Vector3(-26.65,0,-213.83),front,porch],.24,false)
	if not checks.shopDoorApproach:
		return
	if not app.worlds.get_doors_state_dict().get("grocery_harbor.door.-2.40.2.40",false):
		await _aim(town.local_to_world("grocery_harbor",Vector3(-2.4,1.17,2.4)))
		await _tap(KEY_E)
	checks.enteredGrocery = await _walk_route([entry],.24,false) and town.building_at(pilot.global_position) == "grocery_harbor"
	if not checks.enteredGrocery:
		return
	if _arg("--r01-port-only","no") == "yes":
		_data["fixtureScope"] = "Exact F5 from the naturally walked home-to-berth leg. This verifies port-to-shop access without a sea/catch/transaction claim."
		await _photo("port-to-grocery-arrival")
		return
	await _exchange_natively()
	if checks.get("traded",false):
		await _checkpoint("grocery-exchange-before-home")

func _exchange_natively() -> void:
	var keeper: Node3D = app.residents.actors.grocery_keeper
	await _aim(keeper.global_position + Vector3.UP*1.38)
	await _tap(KEY_E)
	await _pause(.3)
	var ui = app.life_ui
	for button in ui.dialogue_panel.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and "兑换清单" in button.text:
			await _pointer_click(button.get_global_rect().get_center())
			break
	await _pause(.2)
	var initial := [app.inventory.get_count(ITEM), app.inventory.get_count("decor_stoneware_cup")]
	if ui.shop_panel.visible:
		for button in ui.shop_offers_box.find_children("*","Button",true,false):
			if button.get_meta("offer_id","") == "offer_stoneware_cup" and not button.disabled:
				var scroll := _scroll_ancestor(button)
				if scroll != null:
					scroll.ensure_control_visible(button)
					await process_frame
				await _pointer_click(button.get_global_rect().get_center())
				break
	await _pause(.3)
	var final := [app.inventory.get_count(ITEM), app.inventory.get_count("decor_stoneware_cup")]
	checks.traded = initial == [1,0] and final == [0,1] and app.dive_journal().counts.get(ITEM,0) == 1
	_data["exchange"] = {"before":initial,"after":final,"journal":app.dive_journal()}
	await _photo("grocery-exchange")
	if ui.any_panel_open():
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
