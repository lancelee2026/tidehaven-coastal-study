extends "../g34a/survey.gd"
## B0 read-only habitat soundings and live reef contacts.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	_set_marker("g34b_b0")
	await _stage(Vector3(43,-3.1,12))
	var rows: Array = []
	for x in range(26, 155, 2):
		await physics_frame
		for z in range(-22, 90, 2):
			rows.append([x,z,snappedf(stream.sample_world_height(x,z), .001)])
	_data["bedGrid"] = rows
	_data["mooring"] = _bare(boat.berth)
	_data["wreck"] = hold.get_status()
	_data["surveyScope"] = "Loaded terrain physics for reef contacts; authoritative bed sampler (not point-by-point physics) for outer lanes."
	var reef_rows: Array = []
	for x in range(36, 52):
		await physics_frame
		space = pilot.get_world_3d().direct_space_state
		for z in range(3, 21):
			var bed: float = stream.sample_world_height(x,z)
			var q := PhysicsRayQueryParameters3D.create(Vector3(x,bed+3,z),Vector3(x,bed-.65,z), 1|16, [pilot.get_rid()])
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				reef_rows.append({"xz":[x,z],"bed":bed,"hit":_bare(hit.position),"normal":_bare(hit.normal),"body":String(hit.collider.name)})
	_data["reefHits"] = reef_rows
	_data["crabs"] = []
	for crab in stream.get_active_g21_crabs():
		_data.crabs.append({"id":crab.stable_id,"spawn":_bare(crab.origin_w)})
	checks.habitatSoundings = not rows.is_empty() and not reef_rows.is_empty()
	checks.a0WreckPreserved = is_instance_valid(app.worlds.sea_art_a03.wreck_exploration)
