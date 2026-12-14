extends "development.gd"

# G23 independent land corridor and the G22 original wharf deck.
const HOME_DOCK := [
	Vector3(-6.48,0,-1.12),Vector3(-6.52,0,2.60),Vector3(-6.61,0,4.05),
	Vector3(-0.50,0,3.60),Vector3(1.9,0,1.60),Vector3(3.05,0,-2.30),Vector3(3.50,0,-6.30),
	Vector3(5.18,0,-10.30),Vector3(5.18,0,-16.50),Vector3(5.15,0,-23.80),
	Vector3(6.1,0,-23.80),Vector3(8.30,0,-23.80),Vector3(13.90,0,-23.80),Vector3(15.75,0,-23.80),
]
var helm_trace: Array = []

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["loop"] = []
	_data["helm"] = helm_trace
	_data["input"] = "Native Godot Input.parse_input_event, no human input."
	match _arg("--g34c-case",""):
		"home": await _home()
		"sea": await _sea(false)
		"berth": await _sea(true)
		"town": await _town()
		"return": await _shop_return()

func _walk_route(points: Array, tolerance: float, sprint: bool) -> bool:
	for point: Vector3 in points:
		if not _stop.is_empty():
			return false
		var start: Vector3 = pilot.global_position
		await _aim_player_toward(pilot,cam,Vector3(point.x,cam.global_position.y,point.z),16)
		var arrived := await _move_toward_xz(pilot,cam,point,tolerance,9.0,sprint)
		var hits := []
		for i in pilot.get_slide_collision_count():
			var hit: KinematicCollision3D = pilot.get_slide_collision(i)
			var collider: Node = hit.get_collider()
			hits.append({"path":str(collider.get_path()) if collider != null else "", "normal":_bare(hit.get_normal())})
		var residual := Vector3(point.x-pilot.global_position.x,0,point.z-pilot.global_position.z)
		var probe := KinematicCollision3D.new()
		if not arrived and pilot.test_move(pilot.global_transform,residual.limit_length(.32),probe):
			hits.append({"path":str(probe.get_collider().get_path()),"normal":_bare(probe.get_normal()),"probe":true})
		_data.loop.append({"atMs":Time.get_ticks_msec(),"goal":_bare(point),"start":_bare(start),
			"feet":_bare(pilot.global_position),"arrived":arrived,"waterMode":pilot.water_mode,"contacts":hits})
		if not arrived:
			await _photo("iqa-route-stop")
			return false
	return true

func _home() -> void:
	_data["fixtureScope"] = "No fixture; starts at the normal new-game home spawn."
	_data["initialFeet"] = _bare(pilot.global_position)
	_data["marineAtHouse"] = marine.status()
	await _tap(KEY_B)
	_data["catNearHome"] = {"feet":_bare(cat.global_position),"state":cat.state}
	if not await _walk_route(HOME_DOCK.slice(0,1),.34,false):
		checks.homeInteriorPass = false
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.homeInteriorPass = await _walk_route(HOME_DOCK.slice(1,2),.35,false)
	if not checks.homeInteriorPass:
		return
	if await _walk_route([Vector3(-5.60,0,2.68)],.36,false):
		await _aim(app.dive_gear.to_global(Vector3(0,.36,.22)))
		await _tap(KEY_E)
		checks.homeGear = app.audio_env.scuba_gear_mode
		await _tap(KEY_N)
		await _walk_route([Vector3(-6.48,0,2.60)],.33,false)
	checks.walkOriginalBerth = await _walk_route(HOME_DOCK.slice(2),.34,false)
	if checks.walkOriginalBerth:
		await _checkpoint("home-to-original-berth")

func _checkpoint(label: String) -> void:
	await _tap(KEY_F5)
	await _pause(.4)
	var saved := _fixture_json(app.session_path)
	var checksum := FileAccess.get_sha256(app.session_path)
	_data["checkpoint"] = {"label":label,"sha256":checksum,"feet":_bare(pilot.global_position),
		"version":saved.get("diveJournal"),"aboard":saved.get("player",{}).get("aboard"),"caught":app.inventory.get_count(ITEM)}

func _sea(fixture: bool) -> void:
	if fixture:
		await _surface_dock_start()
	else:
		_data["fixtureScope"] = "Continuation from the preceding F5 bytes; production F9 with no pose or inventory edits."
		_data["inputSaveSha"] = FileAccess.get_sha256(app.session_path)
		await _tap(KEY_F9)
		await _pause(.5)
		await _capture_mouse()
	var hull_id: int = boat.hull.get_instance_id() if is_instance_valid(boat.hull) else -1
	await _aim(boat.anchor+Vector3.UP*.42)
	await _tap(KEY_E)
	await _pause(.4)
	checks.nativeBoard = pilot.boat_riding and hull_id != -1
	if not checks.nativeBoard:
		return
	if fixture:
		checks.nativeBerthDeparture = await _sail_to(Vector2(29.4,-23.8),.24)
		if not checks.nativeBerthDeparture:
			return
	else:
		_set_marker("iqa_native_voyage")
		for target in [Vector3(47,0,-23.8),Vector3(77,0,12),Vector3(90,0,25)]:
			if not await _sail_habitat(target,helm_trace):
				checks.outerSail = false
				return
		checks.outerSail = true
		await _pause(.85)
		await _tap(KEY_E)
		checks.freeDive = await _descend(-6.05) and not app.audio_env.scuba_gear_mode
		await _tap(KEY_N)
		checks.scuba = app.audio_env.scuba_gear_mode
		await _observe_wildlife()
		checks.sameOuterHull = await _reboard(hull_id)
		if not checks.sameOuterHull or not await _sail_habitat(Vector3(52,0,10.5),helm_trace):
			return
		await _pause(.85)
		await _tap(KEY_E)
		await _pause(.35)
		await _descend(-1.34)
		checks.anchors = marine.shells.size() == 3
		if not checks.anchors:
			return
		var shell: Dictionary = marine.shells[1]
		await _reach_shell(shell)
		await _aim(shell.contact+shell.normal*.04)
		await _pause(1.8)
		checks.nativeCatch = await _collect_shell(shell)
		if not checks.nativeCatch:
			return
		await _tap(KEY_J)
		checks.journal = is_instance_valid(app.life_ui.journal_panel) and app.dive_journal().counts.get(ITEM,0) == 1
		await _tap(KEY_ESCAPE)
		checks.sameReefHull = await _reboard(hull_id)
		if not checks.sameReefHull:
			return
		await _cargo_checks()
		if not await _sail_habitat(Vector3(38,0,-23.8),helm_trace):
			checks.returnApproach = false
			return
		checks.returnApproach = await _sail_to(Vector2(29.4,-23.8),.24)
		if not checks.returnApproach:
			return
	await _align(boat.berth_yaw, 10.0)
	await _pause(.4)
	var expected := Vector2(boat.berth.x+.67,boat.berth.z)
	var approached := await _sail_to(expected,.42,true)
	await _pause(.9)
	_data["landings"] = _landing_diagnostics()
	var before := _helm_row()
	await _tap(KEY_E)
	await _pause(.45)
	checks.originalBerthLanding = not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.LAND and pilot.is_on_floor()
	_data["berth"] = {"approachedTarget":approached,"beforeE":before,"afterE":_helm_row(),"feetAfter":_bare(pilot.global_position),"grounded":pilot.is_on_floor()}
	if checks.originalBerthLanding:
		await _aim(boat.anchor+Vector3.UP*.5)
		await _photo("iqa-original-berth-return")
		if not fixture:
			await _checkpoint("sea-to-original-berth")

func _surface_dock_start() -> void:
	var dock: Vector3 = boat.dock_hint
	pilot.place_at_look(dock+Vector3.UP*pilot.eye_height,boat.anchor+Vector3.UP*.42,pilot.eye_height)
	_data["fixtureScope"] = "Player at original dock at initialization only. Boat never repositioned."
	await _capture_mouse()
	await _pause(.55)

func _observe_wildlife() -> void:
	var rows := []
	for id in ["whale_01","dolphin_01","dolphin_02"]:
		if not marine.actors.has(id):
			continue
		var actor: Node3D = marine.actors[id].node
		var start := Time.get_ticks_msec()
		while Time.get_ticks_msec()-start < 2000 and _stop.is_empty():
			await _aim_player_toward(pilot,cam,actor.global_position,2)
			await physics_frame
		rows.append({"id":id,"inFrustum":cam.is_position_in_frustum(actor.global_position),
			"rangeM":cam.global_position.distance_to(actor.global_position),"observed":app.marine_journal.observed.duplicate()})
	_data["whaleAndDolphin"] = rows

func _helm_row() -> Dictionary:
	return {"atMs":Time.get_ticks_msec(),"boat":_bare(boat.anchor),"yaw":boat.yaw,"speed":boat.speed,"slew":boat.slew,
		"nearDock":boat.near_dock(),"distance":_xz_error(boat.anchor,boat.berth),"notice":boat.notice,"prompt":boat.prompt(pilot),
		"endToDock":minf(_xz_error(boat.local_anchor(Vector3(0,0,2.1)),boat.dock_hint),
			_xz_error(boat.local_anchor(Vector3(0,0,-2.1)),boat.dock_hint))}

func _landing_diagnostics() -> Array:
	var rows := []
	var space: PhysicsDirectSpaceState3D = boat.get_world_3d().direct_space_state
	for off in [Vector3(-.23,0,.60),Vector3(-.23,0,-.60),Vector3.ZERO]:
		var end: Vector3 = boat.dock_hint+off
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(end+Vector3.UP*1.4,end-Vector3.UP*.15,1))
		var row := {"ray":_bare(end),"floor":not floor_hit.is_empty()}
		if not floor_hit.is_empty():
			var floor_body: Node = floor_hit.collider
			row["landing"] = _bare(floor_hit.position+Vector3.UP*.06)
			row["floorBody"] = str(floor_body.get_path())
			row["capsuleClear"] = boat._landing_clear(pilot,floor_hit.position+Vector3.UP*.06)
		rows.append(row)
	return rows

func _town() -> void:
	_data["inputSaveSha"] = FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.55)
	await _capture_mouse()
	var walk := HOME_DOCK.slice(8)
	walk.reverse()
	walk.append(Vector3(4.85,0,-8.35))
	checks.portToRoad = await _walk_route(walk,.45,false)
	if not checks.portToRoad:
		return
	await _town_and_return()

func _shop_return() -> void:
	_data["inputSaveSha"] = FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.55)
	await _capture_mouse()
	var town: Node3D = app.worlds.town
	var shop := "grocery_harbor"
	checks.startedInGrocery = town.building_at(pilot.global_position) == shop
	if not checks.startedInGrocery:
		return
	var inside: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,1.43))
	var door_at: Vector3 = town.local_to_world(shop,Vector3(-2.4,1.17,2.4))
	var apron: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,3.55))
	var front: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,4.65))
	if not await _walk_route([inside],.20,false):
		checks.groceryInteriorAisle = false
		return
	checks.groceryInteriorAisle = true
	if not app.worlds.get_doors_state_dict().get("grocery_harbor.door.-2.40.2.40",false):
		await _aim(door_at)
		await _tap(KEY_E)
	var road: Array = []
	for row in town.correction.roads:
		if row.id == "saltwind_commute":
			for at in row.points:
				road.append(Vector3(at[0],0,at[2]))
	await _return_home([apron,front,Vector3(-26.65,0,-213.83),Vector3(-26.85,0,-212.45)],road)

func _return_home(exit_route: Array, road: Array) -> void:
	checks.groceryExit = await _walk_route(exit_route,.33,false)
	if not checks.groceryExit:
		return
	var homeward := road.duplicate()
	homeward.reverse()
	checks.returnedByRoad = await _walk_route(homeward,.70,true)
	if not checks.returnedByRoad:
		return
	var home := HOME_DOCK.slice(0,9)
	home.reverse()
	checks.returnedHome = await _walk_route(home,.38,false)
	if checks.returnedHome:
		await _tap(KEY_C)
		_data["restedHome"] = pilot.is_seated
		if pilot.is_seated:
			await _tap(KEY_C)
		await _tap(KEY_B)
		await _checkpoint("shop-to-home")
