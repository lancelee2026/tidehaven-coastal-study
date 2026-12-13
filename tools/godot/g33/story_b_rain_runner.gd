extends "story_b_runner.gd"
## Phase fixtures place actors on their production outdoor routes before real weather input.
## No actor positions are written after rainfall begins.

func _extra_check() -> void:
	var ids: Array = app.residents.actors.keys()
	await _fixture_at(-30, -194, "central road within physics range of the six resident routes")
	var before := {}
	var shelters := {}
	var max_step := 0.0
	for id: String in ids:
		var actor := _actor(id)
		var outside: Dictionary = actor.stops.filter(func(p): return p.get("activity") == "observe").front()
		var at: Vector3 = actor.route[outside.index]
		actor.restore({"at": _vec(at + Vector3.UP * .06), "target": outside.index, "direction": 1, "yaw": outside.lookYaw, "dwell": 12.0,
			"point": outside.id, "phase": actor.stops.find(outside)})
	await _pause(.55)
	for id: String in ids:
		before[id] = _row(id)
	_data["startOnOutdoorRouteFixture"] = before
	_set_marker("g33b_six_rain")
	await _tap(KEY_R)
	await _pause(.65)
	checks.rainInput = app.lighting.current_weather == "overcast"
	var deadline := Time.get_ticks_msec() + 42000
	var observed := {}
	var last := {}
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		for id: String in ids:
			var actor := _actor(id)
			var row := _row(id)
			var body := _shelter_body(actor)
			row["body"] = body
			shelters[id] = row
			var here: Vector3 = actor.global_position
			if last.has(id):
				max_step = maxf(max_step, here.distance_to(last[id]))
			last[id] = here
			if row.shelter and row.sheltered and body.grounded and body.distanceM <= .32 					and row.meters > before[id].meters + .2:
				observed[id] = true
		if observed.size() == 6:
			break
		await _pause(.50)
	checks.sixBodiesReachedShelter = observed.size() == 6
	checks.noLargePositionJump = max_step < 1.1
	_data["shelters"] = shelters
	_data["reached"] = observed
	_data["maxStepM"] = max_step
	for i in 3:
		if app.lighting.current_weather == "day":
			break
		await _tap(KEY_R)
		await _pause(.24)
	await _pause(1.2)
	var resumed := {}
	for id: String in ids:
		resumed[id] = _row(id)
	checks.sixResumed = app.lighting.current_weather == "day" and resumed.values().all(func(v): return not v.shelter)
	_data["resumed"] = resumed
