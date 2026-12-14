extends "independent_voyage.gd"
## Focused surface swim at the hysteresis boundary, with registered shape and beam grid queries.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	_data["events"] = events
	var initial := Vector3(105, reef.waterline() - .43, 83)
	pilot.global_position = initial
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	_data["surfaceFixture"] = _bare(initial)
	_set_marker("qa_physics_grid_surface_swim")
	process_frame.connect(_lifecycle_frame)
	await _pause(1.0)
	var departed := await _walk_player(123, 92, .65, 18.0)
	await _pause(.45)
	var returned := await _walk_player(105, 83, .65, 18.0)
	await _pause(.45)
	process_frame.disconnect(_lifecycle_frame)
	_data["surfaceEnd"] = _bare(pilot.global_position)
	checks.nativeSurfaceRoundTrip = departed and returned
	if events.size() != 3:
		checks.cleanPhysicsRemount = false
		return
	var first: Dictionary = events[0]
	var away: Dictionary = events[1]
	var again: Dictionary = events[2]
	checks.cleanPhysicsRemount = first.registered and first.gridHits > 0 and not away.registered and away.gridHits == 0 and again.registered and again.gridHits == first.gridHits and again.gridSample == first.gridSample and first.meshIds == again.meshIds and first.shapeId == again.shapeId and again.builds == 1

func _lifecycle_physics(event: Dictionary) -> void:
	await super._lifecycle_physics(event)
	await physics_frame
	var body := extension.get_node_or_null("W01ConnectedFragments/FragmentTimberCollision") as StaticBody3D
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var samples: Array = []
	var hits := 0
	for i in range(13):
		for j in range(12):
			var x := 62.0 + .25 * i
			var z := 54.8 + .25 * j
			var bed: float = app.worlds.sample_bed_height(x, z)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, -22.5, z), Vector3(x, bed + .02, z), 1, [pilot.get_rid()])
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and hit.collider.get_meta("sector", "") == "g34a_wreck_fragments":
				hits += 1
				if samples.size() < 12:
					samples.append(_bare(hit.position))
	var registered: bool = body != null and PhysicsServer3D.body_get_space(body.get_rid()) == pilot.get_world_3d().space and PhysicsServer3D.body_get_shape_count(body.get_rid()) == 1
	event.merge({"registered": registered, "gridRays": 156, "gridHits": hits, "gridSample": samples}, true)
