extends "develop.gd"
## Focused W01 regression with both G34 candidates active.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	await _surface_fixture(74.8,58.2)
	_data["fixtures"] = travel_fixtures
	checks.dived = await _descend(-25.1)
	var legs := []
	for point in [ROUTE[0],ROUTE[1],ROUTE[2]]:
		var leg := await _swim_leg(point,.28,8)
		legs.append(leg)
		if not leg.arrived:
			break
	_data["oldHoldApproach"] = legs
	checks.reachedOldHold = legs.size()==3 and legs.back().arrived
	if not checks.reachedOldHold:
		return
	await _legacy_hold()
	var escaped := true
	for point in [ROUTE[3],ROUTE[4]]:
		escaped = escaped and (await _swim_leg(point,.30,8)).arrived
	checks.oldBreachExits = escaped
	if escaped:
		await _legacy_harvest()
		await _rise()
