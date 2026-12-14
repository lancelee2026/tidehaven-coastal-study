extends "develop.gd"
## A focused W01 boat reboard check, with one disclosed offshore boat and player setup.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	_set_marker("g34a_offshore_boat_fixture")
	boat.restore({"xz": [73.8,54.4], "yaw": 1.25, "cargo": {}})
	var at: Vector3 = boat.local_anchor(Vector3(1.53, 0, 0))
	at.y = reef.waterline() - .43
	pilot.global_position = at
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	await _pause(1.4)
	var initial: Vector3 = boat.anchor
	var hull_id: int = boat.hull.get_instance_id() if boat.hull != null else 0
	_data["fixture"] = {"boat": _bare(initial), "player": _bare(at), "yaw": 1.25,
		"scope": "One offshore fixture; all boarding, disembark, swimming and surfacing use native input."}
	await _aim(Vector3(initial.x, reef.waterline() + .45, initial.z))
	await _tap(KEY_E)
	await _pause(.38)
	checks.firstBoard = pilot.boat_riding and hull_id != 0
	if not checks.firstBoard:
		_data["boardNotice"] = app.life_ui.toast_label.text
		return
	await _tap(KEY_E)
	await _pause(.55)
	checks.disembarkedToWater = not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM
	if not checks.disembarkedToWater:
		return
	_set_marker("g34a_return_dive")
	_key(KEY_CTRL, true)
	var deadline := Time.get_ticks_msec() + 16000
	while pilot.global_position.y > -25.45 and Time.get_ticks_msec() < deadline and _stop.is_empty():
		await physics_frame
	_key(KEY_CTRL, false)
	await _pause(.22)
	var legs := []
	for target in [Vector3(70.7,-26.03,55.3), ROUTE[4], ROUTE[5], ROUTE[6]]:
		var leg := await _swim_leg(target, .35, 8.0)
		legs.append(leg)
		if not leg.arrived:
			break
	_data["legs"] = legs
	checks.cargoVisitedByBoatRoute = legs.size() == 4 and legs.back().arrived and extension.get_status().physicsActive
	if not checks.cargoVisitedByBoatRoute:
		return
	await _rise()
	_set_marker("g34a_reboard_native")
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0, 0))
	var swam := await _walk_player(gunwale.x, gunwale.z, .47, 15.0)
	var anchor: Vector3 = boat.anchor
	await _aim(Vector3(anchor.x, reef.waterline() + .45, anchor.z))
	await _tap(KEY_E)
	await _pause(.36)
	var same_id: int = boat.hull.get_instance_id()
	checks.returnedSameHull = swam and pilot.boat_riding and same_id == hull_id
	_data["reboard"] = {"boatId": str(boat.ID), "beforeHullId": hull_id, "afterHullId": same_id, "swamToGunwale": swam,
		"driftM": initial.distance_to(boat.anchor), "nativeERiding": pilot.boat_riding}
