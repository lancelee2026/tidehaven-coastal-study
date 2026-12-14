extends "independent.gd"
## Original berth fixture moves only the player. Subsequent sailing uses W/A/D.

var events: Array = []
var sail_track: Array = []
var previous_mount := false
var prior_tick := 0
var latest_tick := 0
var probe_poses := [Vector2(62.8,56.07), Vector2(63.76,56.07), Vector2(64.72,56.07)]

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	_data["events"] = events
	_data["sail"] = sail_track
	var dock: Vector3 = boat.dock_hint
	var original: Dictionary = boat.snapshot()
	pilot.place_at_look(dock + Vector3.UP * pilot.eye_height, boat.anchor + Vector3.UP * .42, pilot.eye_height)
	await _capture_mouse()
	await _pause(.55)
	await _aim(boat.anchor + Vector3.UP * .42)
	var hull_id: int = boat.hull.get_instance_id() if boat.hull != null else 0
	_data["launch"] = {"original": original, "dockFixture": _bare(dock), "berth": _bare(boat.berth), "initialHull": hull_id}
	await _tap(KEY_E)
	await _pause(.36)
	checks.originalBerthBoard = pilot.boat_riding and hull_id != 0 and _xz_error(boat.anchor, boat.berth) < .04
	if not checks.originalBerthBoard:
		_data["boardNotice"] = app.life_ui.toast_label.text
		return
	_set_marker("qa_native_berth_sail_first_mount")
	process_frame.connect(_lifecycle_frame)
	var cruise := await _sail_leg(Vector3(47, 0, boat.berth.z), 1.35, 18.0)
	if cruise:
		cruise = await _sail_leg(Vector3(73.8, 0, 54.4), 1.4, 43.0)
	checks.arrivedFromBerth = cruise and _xz_error(boat.anchor, boat.berth) > 77.0
	_data["arrival"] = {"boat": boat.snapshot(), "waterline": reef.waterline(), "dryHull": str(boat.ocean.get_shader_parameter("dry_hull"))}
	_write_report()
	if not checks.arrivedFromBerth:
		process_frame.disconnect(_lifecycle_frame)
		return
	await _pause(1.25)
	var landed_anchor: Vector3 = boat.anchor
	await _tap(KEY_E)
	await _pause(.50)
	checks.nativeDisembark = not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM
	if checks.nativeDisembark:
		await _dive_reboard(landed_anchor, hull_id, original.cargo)
	_set_marker("qa_natural_release_and_return")
	if pilot.boat_riding:
		var departed := await _sail_leg(Vector3(121, 0, 104), 2.0, 34.0)
		var returned := false
		if departed:
			returned = await _sail_leg(Vector3(75, 0, 56), 2.0, 35.0)
		checks.actualAwayReturn = departed and returned
	process_frame.disconnect(_lifecycle_frame)
	var first: Dictionary = events[0] if events.size() > 0 else {}
	var detached: Dictionary = events[1] if events.size() > 1 else {}
	var remounted: Dictionary = events[2] if events.size() > 2 else {}
	checks.firstMount = first.get("mounted", false) and first.get("builds") == 1
	checks.realGeometryUnload = not detached.is_empty() and not detached.get("mounted", true) and detached.meshIds.is_empty() and detached.rayFragmentHits == 0
	checks.sameResourcesOnReturn = not remounted.is_empty() and first.get("meshIds", []).size() == 3 and remounted.meshIds == first.meshIds and remounted.shapeId == first.shapeId and remounted.builds == 1 and remounted.rayFragmentHits > 0

func _sail_leg(target: Vector3, radius: float, budget: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(budget * 1000)
	var tick := 0
	while _xz_error(boat.anchor, target) > radius and Time.get_ticks_msec() < deadline and _stop.is_empty():
		var dir: Vector3 = target - boat.anchor
		var error := wrapf(atan2(dir.x, dir.z) - float(boat.yaw), -PI, PI)
		_key(KEY_W, absf(error) < .61)
		_key(KEY_A, error > .075)
		_key(KEY_D, error < -.075)
		if tick % 5 == 0:
			var at: Vector3 = boat.anchor
			sail_track.append({"tMs": Time.get_ticks_msec(), "boat": _bare(at), "target": _bare(target),
				"yaw": boat.yaw, "notice": boat.notice, "speed": boat.speed, "rangeM": cam.global_position.distance_to(extension.ANCHOR)})
		tick += 1
		await _pause(.09)
	for key in [KEY_W, KEY_A, KEY_D]:
		_key(key, false)
	return _xz_error(boat.anchor, target) <= radius

func _dive_reboard(landed_anchor: Vector3, hull_id: int, initial_cargo: Dictionary) -> void:
	_set_marker("qa_voyage_dive_and_same_hull")
	_key(KEY_CTRL, true)
	var deadline := Time.get_ticks_msec() + 18000
	while pilot.global_position.y > -25.3 and Time.get_ticks_msec() < deadline and _stop.is_empty():
		await physics_frame
	_key(KEY_CTRL, false)
	await _pause(.17)
	var legs: Array = []
	if pilot.water_mode == pilot.WaterMode.SUBMERGED:
		for target in [Vector3(71.5,-25.9,55.1), ROUTE[4], ROUTE[5], ROUTE[6]]:
			var leg := await _swim_leg(target, .36, 10.0)
			legs.append(leg)
			if not leg.arrived:
				break
	checks.visitedCargoFromOriginalBerth = legs.size() == 4 and legs.back().arrived
	_data["voyageDive"] = {"legs": legs, "end": _bare(pilot.global_position)}
	if checks.visitedCargoFromOriginalBerth:
		var side := await _swim_leg(Vector3(62.45,-25.35,55.45), .29, 5.0)
		_data["voyageDive"]["offAxis"] = side
		checks.offAxisSwim = side.arrived
	await _rise()
	var landing: Vector3 = boat.local_anchor(Vector3(1.46, 0.0, .05))
	var swam := await _walk_player(landing.x, landing.z, .47, 21.0)
	await _aim(Vector3(landed_anchor.x, boat.heave + .54, landed_anchor.z))
	await _tap(KEY_E)
	await _pause(.4)
	var new_id: int = boat.hull.get_instance_id() if boat.hull != null else 0
	checks.sameHull = swam and pilot.boat_riding and new_id == hull_id and boat.cargo == initial_cargo and _xz_error(boat.anchor, landed_anchor) < .2
	_data["reboard"] = {"id": boat.ID, "firstHull": hull_id, "returnHull": new_id, "swamBack": swam,
		"aboard": pilot.boat_riding, "positionErrorM": _xz_error(boat.anchor, landed_anchor), "cargoUnchanged": boat.cargo == initial_cargo}

func _lifecycle_frame() -> void:
	var now := Time.get_ticks_usec()
	var mounted := is_instance_valid(extension.get_node_or_null("W01ConnectedFragments"))
	if mounted != previous_mount:
		var event := {"tMs": Time.get_ticks_msec(), "mounted": mounted, "priorFrameMs": (latest_tick-prior_tick)*.001,
			"transitionFrameMs": (now-latest_tick)*.001, "cameraRangeM": cam.global_position.distance_to(extension.ANCHOR),
			"builds": extension.builds, "bedBeforeThisFrame": _data.get("bedReadyLastFrame", false)}
		events.append(event)
		_lifecycle_physics(event)
	previous_mount = mounted
	_data["bedReadyLastFrame"] = stream.ready_at_world(WRECK) and stream.ready_at_world(Vector3(54.21,-25.0,57.19))
	prior_tick = latest_tick
	latest_tick = now

func _lifecycle_physics(event: Dictionary) -> void:
	await physics_frame
	await physics_frame
	var mesh_ids: Array = []
	var mesh_root: Node = extension.get_node_or_null("W01ConnectedFragments")
	var shape_id := 0
	if mesh_root != null:
		for node in mesh_root.find_children("*", "MeshInstance3D", true, false):
			mesh_ids.append(node.mesh.get_instance_id())
		var shapes := mesh_root.find_children("*", "CollisionShape3D", true, false)
		if not shapes.is_empty():
			shape_id = shapes[0].shape.get_instance_id()
	var state: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var beds: Array = []
	var hits := 0
	for point: Vector2 in probe_poses:
		var bed: float = app.worlds.sample_bed_height(point.x, point.y)
		var q := PhysicsRayQueryParameters3D.create(Vector3(point.x, bed + .45, point.y), Vector3(point.x, bed - .60, point.y), 1, [pilot.get_rid()])
		var hit := state.intersect_ray(q)
		var candidate: bool = not hit.is_empty() and hit.collider.get_meta("sector", "") == "g34a_wreck_fragments"
		if candidate:
			hits += 1
		beds.append({"xz": [point.x, point.y], "bed": bed, "hit": _bare(hit.position) if not hit.is_empty() else null, "candidate": candidate})
	event.merge({"meshIds": mesh_ids, "shapeId": shape_id, "rayFragmentHits": hits, "beds": beds,
		"stageReady": stream.ready_at_world(WRECK), "nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"drawCalls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)}, true)
