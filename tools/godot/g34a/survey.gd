extends "../g33/story_b_runner.gd"
## Gate A0 only. Live physics queries and staged player-camera reference stills.

const WRECK := Vector3(67.75, -26.1, 60.06)
const BASELINE_STILLS := [
	["approach", Vector3(75.5, -24.4, 53.6), Vector3(65.6, -25.9, 60.1)],
	["stern", Vector3(71.6, -26.45, 60.1), Vector3(66.2, -25.9, 60.1)],
	["hold", Vector3(68.1, -26.5, 60), Vector3(66.1, -25.95, 60.4)],
	["starboard", Vector3(66, -25.8, 55.8), Vector3(66, -26, 61.1)],
]
var reef
var stream
var hold
var space: PhysicsDirectSpaceState3D

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	_set_marker("g34a_survey_live")
	await _stage(BASELINE_STILLS[0][1])
	var hull: Node3D = reef.find_child("HistoricalPointReyesWreck", true, false)
	if hull == null or not is_instance_valid(hold):
		checks.wreckMounted = false
		return
	var boxes: Array = []
	for model in hull.find_children("*", "MeshInstance3D", true, false):
		var aabb: AABB = model.global_transform * model.get_aabb()
		boxes.append({"name": str(model.name), "min": _bare(aabb.position), "max": _bare(aabb.end)})
	checks.wreckMounted = not boxes.is_empty() and hold.active_visuals
	_data["hull"] = boxes
	_data["hold"] = hold.get_status()
	_data["boat"] = {"berth": _bare(boat.berth), "anchor": _bare(boat.anchor), "port": "east_wharf_dinghy"}
	_data["waterlineM"] = reef.waterline()
	_data["shorelineDepthProfile"] = []
	for x in range(0, 73, 2):
		_data.shorelineDepthProfile.append([x, 60.0, snappedf(app.worlds.sample_bed_height(x, 60.0), .001)])
	_data["grid"] = await _survey_grid()
	_data["slices"] = await _survey_hull()
	_data["sites"] = _sites()
	_data["stills"] = {}
	for item: Array in BASELINE_STILLS:
		await _stage(item[1])
		await _aim(item[2])
		_data.stills[item[0]] = {"camera": "player.camera (staged reference)", "feet": _bare(pilot.global_position),
			"captured": await _photo("baseline-" + item[0])}
	checks.surveyGridComplete = _data.grid.size() == 41 * 42
	checks.noFixtureSave = not FileAccess.file_exists(app.session_path)
	_write_report()

func _stage(at: Vector3) -> void:
	pilot.global_position = at
	pilot.water_mode = pilot.WaterMode.SUBMERGED
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	var deadline := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		await physics_frame
		if stream.ready_at_world(at) and stream.ready_at_world(WRECK) and hold.active_visuals:
			break
	await _pause(.35)

func _survey_grid() -> Array:
	var grid: Array = []
	var capsule := pilot.body_shape.shape as CapsuleShape3D
	_data["capsule"] = {"rM": capsule.radius, "hM": capsule.height, "center": _bare(pilot.body_shape.position)}
	for x in range(47, 88):
		await physics_frame
		space = pilot.get_world_3d().direct_space_state
		for z in range(43, 85):
			var sampled: float = app.worlds.sample_bed_height(x, z)
			var ray := _ray(Vector3(x, sampled + 6.0, z), Vector3(x, sampled - 2.0, z))
			var gap: Array = []
			for offset in [.10, .40, .90, 1.50]:
				gap.append(_clear(Vector3(x, sampled + offset, z), capsule))
			grid.append({"x": x, "z": z, "bed": snappedf(sampled, .001), "top": ray.get("y"),
				"topBody": ray.get("body"), "clearAtBedOffsets": gap, "streamReady": stream.ready_at_world(Vector3(x, sampled,z))})
	return grid

func _survey_hull() -> Array:
	var rows: Array = []
	var capsule := pilot.body_shape.shape as CapsuleShape3D
	for xi in range(30):
		await physics_frame
		space = pilot.get_world_3d().direct_space_state
		var x := 57.0 + xi * .5
		for z in [58.5, 59.25, 60.0, 60.75, 61.5]:
			var occupied: Array = []
			for yi in range(20):
				var y := -27.7 + yi * .18
				if not _clear(Vector3(x, y, z), capsule):
					occupied.append(snappedf(y, .001))
			rows.append({"x": x, "z": z, "blockedFeetYM": occupied,
				"rayFromAbove": _ray(Vector3(x, -20.0, z), Vector3(x, -30.0, z))})
	return rows

func _sites() -> Dictionary:
	var data := _fixture_json("res://assets/reef/coast.json")
	var rows := {}
	for chunk in data.chunks:
		for site in chunk.get("forage", []):
			if site.id in ["reef_coast_s2_0_wreck_conch", "reef_coast_s2_0_wreck_scallop", "reef_coast_s2_1_sand_scallop"]:
				rows[site.id] = {"position": site.at, "tile": chunk.id, "sampledBedM": app.worlds.sample_bed_height(site.at[0], site.at[2])}
	return rows

func _clear(at: Vector3, capsule: CapsuleShape3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = capsule
	q.transform = Transform3D(Basis.IDENTITY, at + pilot.body_shape.position)
	q.collision_mask = pilot.collision_mask
	q.exclude = [pilot.get_rid()]
	q.margin = .02
	return space.intersect_shape(q, 1).is_empty()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [pilot.get_rid()])
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	return {"y": snappedf(hit.position.y, .001), "body": str(hit.collider.name), "sector": hit.collider.get_meta("sector", "")}

func _bare(v: Vector3) -> Array:
	return [snappedf(v.x, .001), snappedf(v.y, .001), snappedf(v.z, .001)]
