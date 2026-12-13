extends "story_b_runner.gd"
## Bounded departure and return along the existing town road. Actor counts are sampled from live tiers.

func _sample_district() -> Dictionary:
	var town: Node3D = app.worlds.town
	var furnished: Array = []
	for id: String in STORES.values():
		if town.records[id].furnishings.mesh != null:
			furnished.append(id)
	var tiers := {}
	for id: String in app.residents.actors.keys():
		tiers[id] = _row(id).tier
	return {"furnished": furnished, "tiers": tiers, "mounts": town.interior_mounts,
		"releases": town.interior_releases, "player": _vec(pilot.global_position)}

func _extra_check() -> void:
	await _fixture_at(-30, -177.5, "departure starts on saltwind road")
	await _capture_mouse()
	var before := _sample_district()
	_data["startFixture"] = travel_fixtures
	var waypoints := [Vector2(-30,-165),Vector2(-31.2,-156),Vector2(-34.5,-145),Vector2(-37.1,-133),Vector2(-37.7,-121)]
	var transit: Array = []
	var reached := true
	for point: Vector2 in waypoints:
		reached = reached and await _walk_player(point.x, point.y, .70, 12.0)
		transit.append(_sample_district())
		if not reached or not _stop.is_empty():
			break
	var away := _sample_district()
	checks.departureReached = reached
	checks.roomMeshesRelease = away.furnished.is_empty() and away.releases > before.releases
	checks.farTierReached = away.tiers.values().has("far")
	waypoints.reverse()
	waypoints.pop_front()
	waypoints.append(Vector2(-30,-177.5))
	for point: Vector2 in waypoints:
		if not reached or not _stop.is_empty():
			break
		reached = await _walk_player(point.x, point.y, .70, 12.0)
		transit.append(_sample_district())
	var returned := _sample_district()
	checks.returnReached = reached
	checks.meshesRemount = returned.furnished.size() == 3 and returned.mounts > away.mounts
	checks.midTierObserved = transit.any(func(state): return state.tiers.values().has("mid"))
	_data["lifecycle"] = {"before": before, "away": away, "returned": returned, "transit": transit}
