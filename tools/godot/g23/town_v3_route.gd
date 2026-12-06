extends "development_route.gd"
## Development input route. Test reads world positions but never writes player poses.

const HOME_APPROACH := [Vector2(-6.52, 2.6), Vector2(-6.61, 4.05), Vector2(-0.6, 3.65),
	Vector2(2.55, 1.45), Vector2(3.45, -5.7), Vector2(4.85, -8.35)]

var observations: Array = []
var travel_m := 0.0
var prev := Vector3.ZERO
var travel_started := 0
var routes := {}

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	await _pause(1.0)
	app._dismiss_intro("skipped")
	await _capture_mouse()
	if qa_mode.begins_with("baseline-"):
		await _baseline_view()
		return
	if qa_mode == "v3-street-view":
		await _tap(KEY_F9)
		await _pause(1.0)
		var exited := await _path([Vector2(-26.9, -187), Vector2(-30, -187), Vector2(-30, -177.6)],
			"street_view_from_save")
		if exited:
			await _aim_player_toward(pilot, cam, Vector3(-25.1, 9.45, -169.0), 28)
			await _snap("03-market-signs")
		var link_ok := false
		if exited:
			process_frame.connect(_observe_frame)
			link_ok = await _path([Vector2(-22, -178), Vector2(-14, -178), Vector2(-14, -166),
				Vector2(-17, -159), Vector2(-24, -156), Vector2(-30, -156)], "east_junction_from_town_save")
			process_frame.disconnect(_observe_frame)
		await _complete(link_ok)
		return
	if not town.production_buildings.has("saltwind_tide_hall") or not is_instance_valid(app.cat_companion):
		steps.append({"stage":"candidate_world_ready","ok":false})
		await _complete(false)
		return
	_inventory()
	for spec in town.production.roads:
		routes[spec.id] = spec.points.map(func(at): return Vector2(at[0], at[2]))
	_measure_roads()
	if not await _path([Vector2(-6.49, -1.15)], "home"):
		await _complete(false)
		return
	if not app.worlds.is_front_door_open():
		await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 24)
		await _tap(KEY_E)
	_observe_site("home")
	var independent := qa_mode == "v3-independent"
	var lane: Array = routes.terrace_lane
	var north_join := lane.find(Vector2(-10.9, -19.5))
	var north: Array = lane.slice(1, north_join + 1)
	var commute: Array = routes.saltwind_commute.slice(0, 20)
	var each_pass := true
	for pass_no in range(1, 3):
		_observe_site("home_%d" % pass_no)
		if not await _path(HOME_APPROACH.slice(0, 1), "door"):
			await _complete(false)
			return
		prev = pilot.global_position
		var door := prev
		travel_m = 0.0
		travel_started = Time.get_ticks_msec()
		physics_frame.connect(_walk_distance)
		var outbound := await _path(HOME_APPROACH.slice(1) + north + commute.slice(1, 12), "north_approach")
		if outbound:
			_observe_site("outbound_wind_chime_%d" % pass_no)
		if outbound and pass_no == 1:
			await _aim_player_toward(pilot, cam, Vector3(-24, 9, -166), 24)
			await _snap("01-coastal-commute")
		if not outbound or not await _path(commute.slice(12), "arrival_at_saltwind"):
			physics_frame.disconnect(_walk_distance)
			await _complete(false)
			return
		if not await _path([Vector2(-28.9, -187), Vector2(-25.1, -187), Vector2(-23.6, -187)], "tide_station", 0.27):
			physics_frame.disconnect(_walk_distance)
			await _complete(false)
			return
		physics_frame.disconnect(_walk_distance)
		var elapsed := (Time.get_ticks_msec() - travel_started) / 1000.0
		var in_service: bool = town.building_at(pilot.global_position) == "saltwind_tide_hall"
		observations.append({"stage":"commute_distance", "pass":pass_no, "walkM":travel_m, "secondsIncludingStops":elapsed,
			"straightM":Vector2(door.x, door.z).distance_to(Vector2(pilot.global_position.x, pilot.global_position.z)), "indoors":in_service})
		_observe_site("town_%d" % pass_no)
		each_pass = each_pass and in_service and travel_m >= 150.0
		if pass_no == 1:
			var resident: Node3D = app.residents.actors.get("bay_fisher")
			await _aim_player_toward(pilot, cam, resident.global_position + Vector3.UP * 0.95, 24)
			await _tap(KEY_E)
			var dialogue: bool = app.residents.active_id == "bay_fisher"
			steps.append({"stage":"town_service_dialogue","ok":dialogue})
			if dialogue:
				await _snap("05-dialogue")
				await _tap(KEY_ESCAPE)
				await _capture_mouse()
			each_pass = each_pass and dialogue
			await _aim_player_toward(pilot, cam, Vector3(-23.0, pilot.global_position.y + 1.27, -185.6), 24)
			await _snap("04-tide-station")
			await _tap(KEY_F5)
			await _pause(0.4)
		if not await _path([Vector2(-26.9, -187), Vector2(-30.0, -187)], "tide_station_exit"):
			await _complete(false)
			return
		if pass_no == 1:
			await _aim_player_toward(pilot, cam, Vector3(-29, 9.5, -164), 24)
			await _snap("02-saltwind-street")
			process_frame.connect(_observe_frame)
			var branch := await _path([Vector2(-30, -178), Vector2(-22, -178), Vector2(-14, -178),
				Vector2(-14, -166), Vector2(-17,-159), Vector2(-24,-156), Vector2(-30,-156)], "public_shore_walk")
			process_frame.disconnect(_observe_frame)
			each_pass = each_pass and branch
			if not branch:
				await _complete(false)
				return
		else:
			if not await _path([Vector2(-30,-178), Vector2(-39,-181), Vector2(-48,-183), Vector2(-48,-173),
				Vector2(-44.3,-166.6), Vector2(-37.5,-165), Vector2(-30,-165), Vector2(-30,-156)], "residential_loop"):
				await _complete(false)
				return
		var homebound := commute.slice(0, 17)
		homebound.reverse()
		if not await _path(homebound.slice(0, 7), "return_coastal_road"):
			await _complete(false)
			return
		_observe_site("inbound_wind_chime_%d" % pass_no)
		var near_harbor: Array = lane.slice(north_join + 1)
		if not await _path(homebound.slice(7) + near_harbor, "return_residential_or_harbor"):
			await _complete(false)
			return
		if independent and pass_no == 2:
			each_pass = await _qa_near_home_interiors() and each_pass
		var to_home := [Vector2(5.18,-23.8), Vector2(5.18,-16.5), Vector2(5.18,-10.3),
			Vector2(3.5,-6.3), Vector2(3.05,-2.3), Vector2(1.9,1.6), Vector2(-0.5,3.6),
			Vector2(-6.4,4.05), Vector2(-6.52,2.6), Vector2(-6.5,0.8), Vector2(-6.49,-1.15)]
		if not await _path(to_home, "return_home"):
			await _complete(false)
			return
		await _pause(2.0)
		_observe_site("returned_home_%d" % pass_no)
		var home: bool = town.building_at(pilot.global_position) == "cottage"
		each_pass = each_pass and home
	await _complete(each_pass)

func _qa_near_home_interiors() -> bool:
	var walked := await _path([Vector2(4.8,-31.1), Vector2(7.6,-33), Vector2(9.3,-32.36),
		Vector2(9.3,-33.5), Vector2(9.3,-35.45)], "qa_reading_room_entry", 0.27)
	var entered: bool = walked and town.building_at(pilot.global_position) == "harbor_reading_room"
	if entered:
		await _aim_player_toward(pilot, cam, Vector3(8.85,6.2,-37.4), 24)
		await _snap("qa-reading-room")
	var left := await _path([Vector2(9.3,-32.36), Vector2(7.6,-33), Vector2(4.8,-31.1),
		Vector2(4.9,-29.3), Vector2(5.12,-26.0)], "qa_reading_room_exit")
	steps.append({"stage":"qa_reading_room_in_out","ok":entered and left})
	var grocery := left and await _visit_shop("grocery_harbor", -2.4)
	var approach := await _path([Vector2(5.18,-20), Vector2(5.18,-15.15)], "qa_cafe_approach")
	var cafe := approach and await _visit_shop("cafe_wharf", 2.4)
	steps.append({"stage":"qa_shops_in_out","ok":grocery and cafe,"grocery":grocery,"cafe":cafe})
	return entered and left and grocery and cafe

func _path(points: Array, label: String, tolerance := 0.36) -> bool:
	var passed := await super._path(points, label, tolerance)
	if passed or qa_mode != "v3-independent":
		return passed
	var actor := pilot as CharacterBody3D
	var hit := KinematicCollision3D.new()
	var direction := -actor.global_basis.z
	var collision := actor.test_move(actor.global_transform, direction * 0.5, hit)
	var diagnostic := {"stage":label + "_diagnostic","ok":false,"facing":str(direction),
		"position":str(actor.global_position),"testMoveHit":collision,"windowFocused":root.has_focus()}
	if collision:
		diagnostic.merge({"collider":str(hit.get_collider().get_path()),
			"point":str(hit.get_position()),"normal":str(hit.get_normal())})
	steps.append(diagnostic)
	await _snap("qa-stopped")
	return false

func _baseline_view() -> void:
	if qa_mode == "baseline-rain":
		await _tap(KEY_F9)
		pilot.place_at_look(Vector3(-3.49, 4.27, -1.52), Vector3(-6.25, 3.80, -5.50), pilot.eye_height)
	else:
		pilot.place_at_look(Vector3(-5.3, 4.46, 2.43), Vector3(24.0, 3.6, 9.0), pilot.eye_height)
	await _pause(4.0)
	await _snap(qa_mode)
	_write_json("baseline.json", {"case":qa_mode, "scope":"fixed diagnostic comparison pose", "candidate":app.worlds.g23_town_enabled,
		"weather":app.lighting.current_weather, "quality":app.lighting.quality_tier, "scale":root.scaling_3d_scale,
		"viewport":str(root.size), "renderer":RenderingServer.get_current_rendering_driver_name(),
		"camera":str(cam.global_transform), "g12A": app.worlds.space_budget.active,
		"sdfgi":app.lighting.env_res.sdfgi_enabled, "sunShadow":app.lighting.sun_light.shadow_enabled})
	await app.request_game_exit()

func _walk_distance() -> void:
	travel_m += prev.distance_to(pilot.global_position)
	prev = pilot.global_position

func _measure_roads() -> void:
	var road_data := []
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	for route in town.data.roads:
		if not route.get("groundProfile", false):
			continue
		var length := 0.0
		var grade := 0.0
		var misses := 0
		for i in range(1, route.points.size()):
			var start: Vector3 = town.vector(route.points[i-1])
			var finish: Vector3 = town.vector(route.points[i])
			var along := finish - start
			grade = maxf(grade, absf(along.y) / Vector2(along.x, along.z).length())
			length += along.length()
			var midpoint := start.lerp(finish, 0.5)
			var edge := Vector3(-along.z, 0, along.x).normalized() * float(route.halfWidth) * 0.86
			for at: Vector3 in [midpoint, midpoint + edge, midpoint - edge]:
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.36, at - Vector3.UP * 0.42, 1)
				if space.intersect_ray(ray).is_empty():
					misses += 1
		road_data.append({"id":route.id,"lengthM":length,"nominalWidthM":2 * float(route.halfWidth),
			"maxGrade":grade,"surfaceRayMisses":misses})
	_write_json("road-profile.json", {"routes":road_data})

func _observe_site(label: String) -> void:
	var region: Node3D = town.production_buildings.saltwind_tide_hall.node
	var stream: Node = app.worlds.reef_water.g20_stream
	var furnishings := []
	var room_details := {}
	var shells := 0
	for rec in town.production_buildings.values():
		shells += int(rec.node.is_visible_in_tree())
		if rec.has("furnishings") and rec.furnishings.mesh != null:
			furnishings.append(rec.spec.id)
		if rec.has("furnishings"):
			room_details[rec.spec.id] = {"cached": rec.get("furnishingsMesh") != null,
				"mounted": rec.furnishings.mesh != null, "visibleInTree": rec.furnishings.is_visible_in_tree(),
				"inFrustum": cam.is_position_in_frustum(rec.furnishings.global_position)}
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var foot: Vector3 = pilot.global_position
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.2,
		foot - Vector3.UP * 0.5, 1))
	observations.append({"stage":label, "position":str(pilot.global_position), "tile":str(stream.center),
		"lots":town.production_buildings.size(), "rooms":town.records.size(), "zoneDistanceM":pilot.global_position.distance_to(region.global_position),
		"roomDetails":room_details, "visibleShellRootsInTree":shells, "atBuilding":town.building_at(foot),
		"onFloor":pilot.is_on_floor(), "floorHit":str(ground.collider.get_path()) if not ground.is_empty() else "",
		"readyTiles":stream.ready_tiles.size(), "activeTiles":stream.active.size(), "pendingTiles":stream.pending.size(),
		"portMounted":is_instance_valid(town.port_group),
		"furnishedRooms":furnishings, "interiorMounts":town.interior_mounts, "interiorReleases":town.interior_releases,
		"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), "nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"vram":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED), "loads":stream.loads, "releases":stream.releases})

func _complete(ok: bool) -> void:
	_write_json("town-v3-observations.json", {"runtime":observations})
	await super._complete(ok)
