extends "r01_route.gd"

func _extra_check() -> void:
	var mode := _arg("--g34c-case","")
	if mode == "rest":
		await _rest_probe()
	else:
		await super._extra_check()

func _tap(code: Key) -> void:
	if code != KEY_F9:
		await super._tap(code)
		return
	var file: String = app.session_path
	var payload := _fixture_json(file)
	var before := FileAccess.get_sha256(file)
	await super._tap(code)
	await _pause(.20)
	checks.inputHandoffHash = _arg("--iqa-expected","") == before and before == FileAccess.get_sha256(file)
	if payload.is_empty():
		checks.inputHandoffFields = false
		return
	var cargo: Dictionary = payload.get("worldStates",{}).get("town",{}).get("coastalBoat",{})
	var delta: Vector3 = pilot.global_position - _point(payload.player.pos)
	var fields := {"xz":Vector2(delta.x,delta.z).length()<.35,"height":absf(delta.y)<.70,
		"bag":_same_counts(app.inventory.stacks,payload.inventory.stacks),
		"cargo":_same_counts(boat.cargo,cargo.get("cargo",{})),
		"boatPosition":Vector2(boat.anchor.x,boat.anchor.z).distance_to(Vector2(cargo.xz[0],cargo.xz[1]))<.05,
		"history":_same_counts(app.inventory.collected_forage,payload.inventory.collectedForage),
		"observed":app.marine_journal.observed == payload.diveObservationsV1}
	_data["actualF9"] = {"sha256":before,"expectedSha256":_arg("--iqa-expected",""),"delta":_bare(delta),
		"fields":fields,"toast":app.life_ui.toast_label.text,"feet":_bare(pilot.global_position)}
	checks.inputHandoffFields = not fields.values().has(false)

func _seat_snapshot() -> Dictionary:
	var nearby: Dictionary = app.worlds.find_nearest_seat(pilot.global_position)
	var aimed: Dictionary = app.home_life.aimed_seat(pilot.get_aim_ray())
	return {"feet":_bare(pilot.global_position),"camera":_bare(cam.global_position),
		"aimed":aimed.get("id",""),"nearestEligible":nearby.get("id",""),
		"seated":pilot.is_seated,"seatId":pilot.active_seat.get("id",""),
		"waterMode":pilot.water_mode,"toast":app.life_ui.toast_label.text}

func _rest_probe() -> void:
	_set_marker("r01_iqa_rest_from_development_return_checkpoint")
	_data["loop"] = []
	await _tap(KEY_F9)
	await _capture_mouse()
	var before := _seat_snapshot()
	await _tap(KEY_C)
	await _pause(.30)
	var doorway := _seat_snapshot()
	_data["arrivalRest"] = {"before":before,"after":doorway}
	if pilot.is_seated:
		await _tap(KEY_C)
		checks.nativeSitStand = not pilot.is_seated
		return
	# Existing eligible seats and their declared normal standing points.
	var possible: Dictionary = {}
	var minimum := 5.0
	for row in app.worlds.seating_spots:
		if not row.has("standPos"):
			continue
		var point := _point(row.standPos)
		var distance: float = point.distance_to(pilot.global_position)
		if distance < minimum:
			minimum = distance
			possible = row
	if possible.is_empty():
		checks.nearbySeatFound = false
		return
	var standing := _point(possible.standPos)
	var arrived := await _walk_route([standing],.30,false)
	_data["seatApproach"] = {"seat":possible.get("id"),"distanceAtDoor":minimum,"naturalArrival":arrived,
		"standing":_bare(standing),"beforeC":_seat_snapshot()}
	if not arrived:
		checks.seatApproach = false
		return
	await _aim(_point(possible.anchor))
	await _tap(KEY_C)
	await _pause(.25)
	var seated := _seat_snapshot()
	if pilot.is_seated:
		await _tap(KEY_C)
		await _pause(.25)
	_data["seatingResult"] = {"seated":seated,"afterStand":_seat_snapshot()}
	checks.nativeSitStand = seated.seated and not pilot.is_seated
