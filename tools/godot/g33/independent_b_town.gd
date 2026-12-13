extends "story_b_720_runner.gd"
## Independent predicates on shared thermal, walking, capture, and input utilities.

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	if _arg("--independent-case", "") != "keyboard":
		errors.erase("G33B_720_EXPECTED_PROFILE_MISMATCH")
	return errors

func _extra_check() -> void:
	_data["fixtures"] = travel_fixtures
	_data["input"] = conversation
	match _arg("--independent-case", ""):
		"performance": await _performance()
		"keyboard": await _keyboard()
		"shops", "routes": await _shops()
		"trade": await _trade()
		"weather": await _weather_and_distance()
		"progress": await _progress()
		_: checks.caseSelected = false

func _actors() -> Dictionary:
	var rows := {}
	for id: String in app.residents.actors:
		rows[id] = _row(id)
	return rows

func _load_now() -> Dictionary:
	var active := []
	for lot: String in STORES.values():
		var record: Dictionary = app.worlds.town.records[lot]
		if record.furnishings.mesh != null:
			active.append(lot)
	return {"position": _vec(pilot.global_position), "weather": app.lighting.current_weather,
		"shops": active, "actors": _actors(), "captured": Input.mouse_mode == Input.MOUSE_MODE_CAPTURED,
		"dialogue": app.life_ui.is_dialogue_open(), "counters": _counters(), "t": Time.get_ticks_msec()}

func _performance() -> void:
	await _fixture_at(-30, -181, "saltwind road, one player start position")
	for i in 3:
		if app.lighting.current_weather == "night":
			break
		await _tap(KEY_R)
		await _pause(.28)
	await _pause(2.0)
	var origin: Dictionary = _load_now()
	checks.prerequisites = origin.shops.size() == 3 and origin.actors.size() == 6 and origin.weather == "night" and origin.captured and not origin.dialogue
	if not checks.prerequisites:
		_data["prerequisites"] = origin
		return
	var trace: Array = [origin]
	var control := Timer.new()
	root.add_child(control)
	control.wait_time = .5
	control.timeout.connect(func(): trace.append(_load_now()))
	control.start()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_walk_loop()
	await _window("independent_rain_night_30s", 30.0)
	control.stop()
	control.queue_free()
	process_frame.disconnect(_on_sample_frame_s2a)
	trace.append(_load_now())
	var traveled := 0.0
	for i in range(1, trace.size()):
		traveled += _point(trace[i - 1].position).distance_to(_point(trace[i].position))
	_data["routeTrace"] = trace
	_data["travelM"] = traveled
	var win: Dictionary = _data.windows.back()
	checks.movingFullStack = traveled >= 20.0 and trace.all(func(row): return row.shops.size() == 3 and row.actors.size() == 6 and row.weather == "night" and row.captured and not row.dialogue)
	checks.performance = win.stop.is_empty() and win.endUnix - win.startUnix >= 30.0 and win.fps >= 45.0 and win.frameMs.p95 <= 23.012

func _walk_loop() -> void:
	var started := Time.get_ticks_msec()
	var destination := -172.0
	while Time.get_ticks_msec() - started < 30600 and _stop.is_empty():
		await _walk_player(-30, destination, .36, 13.0)
		destination = -181.0 if destination == -172.0 else -172.0

func _shop_probe(id: String, lot: String) -> Dictionary:
	var record: Dictionary = app.worlds.town.records[lot]
	var building: Node3D = record.node
	var d: float = record.spec.size[1] / 2.0
	var road: Vector3 = record.walkableEntry
	var apron := building.to_global(Vector3(0, .065, d + .40))
	var room := building.to_global(Vector3(0, .065, .8))
	pilot.place_at_look(road + Vector3.UP * pilot.eye_height, apron + Vector3.UP * pilot.eye_height, pilot.eye_height)
	travel_fixtures.append({"id": lot, "road": _vec(road)})
	await _pause(.35)
	var step := await _walk_player(apron.x, apron.z, .25, 9.0)
	var moved := step and await _walk_player(room.x, room.z, .26, 7.0)
	var town = app.worlds.town
	var entered: bool = moved and town.building_at(pilot.global_position) == lot
	var row := {"entered": entered, "entryPose": _vec(building.to_local(pilot.global_position))}
	if entered:
		var actor := _actor(id)
		await _aim(actor.global_position + Vector3.UP * 1.25)
		row["image"] = await _photo(id)
		var lamp_rows: Array = []
		for child in building.find_children("*", "Light3D", true, false):
			lamp_rows.append({"name": child.name, "visible": child.is_visible_in_tree(), "energy": child.light_energy})
		row["lights"] = lamp_rows
		row["globalFixtures"] = app.lighting.fixtures_enabled
		row["furnishingsMounted"] = record.furnishings.mesh != null
		await _tap(KEY_E)
		await _pause(.25)
		row["naturalE"] = app.residents.active_id == id and app.life_ui.is_dialogue_open()
		if row.naturalE and _arg("--independent-case", "") == "shops":
			var branch := "g33_fish_price" if id == "fish_shopkeeper" else ("g33_repair_fix" if id == "repair_keeper" else "g33_craft_light")
			row["story"] = await _story(id, branch, false)
		if app.life_ui.is_dialogue_open():
			await _end_with_escape()
		row["unblockedAfterEscape"] = not pilot.ui_input_blocked
		row["captureWithoutClick"] = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if _arg("--independent-case", "") == "routes":
			await _capture_mouse()
		row["capturedAfterExit"] = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		var out := await _walk_player(room.x, room.z, .30, 4.0)
		out = out and await _walk_player(apron.x, apron.z, .28, 7.0)
		out = out and await _walk_player(road.x, road.z, .38, 9.0)
		row["exited"] = out and town.building_at(pilot.global_position) != lot
		row["roadErrorM"] = Vector2(pilot.global_position.x - road.x, pilot.global_position.z - road.z).length()
	return row

func _shops() -> void:
	_data["shops"] = {}
	for id: String in STORES:
		_set_marker("shop_" + id)
		await _capture_mouse()
		var row := await _shop_probe(id, STORES[id])
		_data.shops[id] = row
		checks[id + "_route"] = row.entered and row.get("naturalE", false) and row.get("capturedAfterExit", false) and row.get("exited", false)
		if _arg("--independent-case", "") == "shops":
			checks[id + "_story"] = row.get("story", {}).get("complete", false)
		_write_report()
	if _arg("--independent-case", "") == "routes":
		return
	await _tap(KEY_F5)
	await _pause(.30)
	var payload := _fixture_json(app.session_path)
	checks.storySave = payload.get("townStory") == "g33b"
	if checks.storySave:
		_validation_matrix(payload)

func _pick(choice: Dictionary, keyboard: bool) -> bool:
	if keyboard:
		return await _pick_with_keyboard(choice.label)
	var clicked := await _click_story(choice.label)
	return clicked and conversation.back().get("input") == "pointer" and conversation.back().get("pointerHitTarget", false)

func _story(id: String, tag: String, keyboard: bool) -> Dictionary:
	var greeting: Dictionary = graph[app.residents.active_node]
	var eligible: Dictionary = greeting.choices.filter(func(c): return c.get("when") == "story_new").front()
	var other_before: Dictionary = app.residents.relationships.duplicate(true)
	other_before.erase(id)
	var row := {"branch": tag, "greeting": _dialogue(), "complete": false}
	if not await _pick(eligible, keyboard) or app.residents.active_node != eligible.next:
		return row
	var first: Dictionary = graph[eligible.next].choices.filter(func(c): return c.get("setTag") == tag).front()
	if not await _pick(first, keyboard) or app.residents.active_node != first.next:
		return row
	row["pending"] = _dialogue()
	var stand: Vector3 = pilot.global_position
	row["escape"] = await _end_with_escape()
	await _tap(KEY_E)
	await _pause(.3)
	row["reopenedFromSamePlace"] = app.residents.active_node == greeting.id and pilot.global_position.distance_to(stand) < .15
	if not row.reopenedFromSamePlace:
		return row
	var pending: Dictionary = greeting.choices.filter(func(c): return c.get("tag") == tag).front()
	if not await _pick(pending, keyboard) or app.residents.active_node != first.next:
		return row
	var onward: Dictionary = graph[first.next].choices[0]
	if not await _pick(onward, keyboard) or app.residents.active_node != onward.next:
		return row
	var ending: Dictionary = graph[onward.next]
	row["variant"] = _dialogue().text == ending.textByTag[tag]
	row["ending"] = _dialogue()
	var done: Dictionary = ending.choices[0]
	var explicitly_done := await _pick(done, keyboard)
	row["tags"] = app.residents.relationships.get(id, []).duplicate()
	await _tap(KEY_E)
	await _pause(.3)
	var echo: Dictionary = greeting.choices.filter(func(c): return c.get("when") == "story_done").front()
	row["echo"] = app.residents.active_node == greeting.id and await _pick(echo, keyboard) and app.residents.active_node == echo.next
	var others: Dictionary = app.residents.relationships.duplicate(true)
	others.erase(id)
	row["otherResidentsUnchanged"] = others == other_before
	row["complete"] = row.escape and row.variant and explicitly_done and row.tags == ["met", tag, done.setTag] and row.echo and row.otherResidentsUnchanged
	return row

func _keyboard() -> void:
	checks.stagedRepairE = await _open_story("repair_keeper")
	if not checks.stagedRepairE:
		return
	var row := await _story("repair_keeper", "g33_repair_fix", true)
	_data["story"] = row
	checks.story = row.complete
	if row.get("echo", false):
		var echo: Dictionary = graph[app.residents.active_node]
		var neighbor: Dictionary = echo.choices.filter(func(c): return c.get("when") == "knows_resident").front()
		checks.neighborLocked = not _dialogue().labels.has(neighbor.label)
		await _end_with_escape()
		checks.realNeighborE = await _open_story("grocery_keeper")
		await _end_with_escape()
		checks.reopenRepair = await _open_story("repair_keeper")
		var revisit: Dictionary = graph[app.residents.active_node].choices.filter(func(c): return c.get("when") == "story_done").front()
		checks.neighborUnlocked = await _pick(revisit, true) and _dialogue().labels.has(neighbor.label)
		if checks.neighborUnlocked:
			await _photo("repair-720-keyboard")
		checks.neighborLine = await _pick(neighbor, true) and app.residents.active_node == neighbor.next
	checks.worldControl = await _end_with_escape() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _validation_matrix(payload: Dictionary) -> void:
	var matrix := {}
	for name in ["legalUnmet", "wrongMarker", "unknownResident", "illegalTag", "duplicateTag", "crossTag", "doneWithoutBranch", "twoBranches", "badPhase", "badIndex", "badPoint"]:
		var sample := payload.duplicate(true)
		var life: Dictionary = sample.residentLife
		var id := "repair_keeper"
		match name:
			"legalUnmet": life.relationships.erase(id)
			"wrongMarker": sample.townStory = "g33"
			"unknownResident": life.relationships["unknown_resident"] = ["met"]
			"illegalTag": life.relationships[id] = ["met", "g33_repair_unknown"]
			"duplicateTag": life.relationships[id] = ["met", "met"]
			"crossTag": life.relationships[id] = ["met", "g33_fish_price"]
			"doneWithoutBranch": life.relationships[id] = ["met", "g33_repair_done"]
			"twoBranches": life.relationships[id] = ["met", "g33_repair_diagnose", "g33_repair_fix"]
			"badPhase": life.schedules[id].phase = 999
			"badIndex": life.schedules[id].index = 999
			"badPoint": life.schedules[id].point = "qa_invalid_point"
		matrix[name] = app.validate_save_payload(sample)
		checks["api_" + name] = matrix[name].valid == (name == "legalUnmet")
	_data["validationApi"] = matrix

func _trade() -> void:
	await _tap(KEY_F9)
	await _pause(.35)
	checks.oldNativeE = await _open_story("grocery_keeper")
	if not checks.oldNativeE:
		return
	checks.exchangeOpen = await _pick({"label": "看看兑换清单"}, false) and app.life_ui.shop_panel.visible
	if not checks.exchangeOpen:
		return
	var before := [app.inventory.get_total_shell_value(), app.inventory.get_count("g31_scratch_board")]
	for child in app.life_ui.shop_offers_box.find_children("*", "Button", true, false):
		if child.disabled or child.get_meta("offer_id", "") != "offer_g31_scratch_board":
			continue
		var scroll: ScrollContainer = app.life_ui.shop_offers_box.get_parent()
		scroll.ensure_control_visible(child)
		await process_frame
		var at: Vector2 = child.get_global_rect().get_center()
		var pointer := InputEventMouseMotion.new()
		pointer.position = at
		Input.parse_input_event(pointer)
		await process_frame
		for pressed in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.position = at
			click.pressed = pressed
			Input.parse_input_event(click)
			await process_frame
		await _pause(.3)
		break
	var after := [app.inventory.get_total_shell_value(), app.inventory.get_count("g31_scratch_board")]
	_data["walletAndItem"] = {"before": before, "after": after}
	checks.exactActualExchange = before[0] == 2 and after == [0, before[1] + 1]
	await _tap(KEY_ESCAPE)
	await _pause(.2)
	checks.shopClosed = not app.life_ui.shop_panel.visible and not pilot.ui_input_blocked

func _progress() -> void:
	var saved := _fixture_json(app.session_path)
	await _tap(KEY_F9)
	await _pause(.3)
	var base := _actors()
	var original: Dictionary = app.residents.relationships.duplicate(true)
	await _tap(KEY_R)
	await _pause(.35)
	var weather: String = app.lighting.current_weather
	checks.actualResidentChange = await _open_story("cafe_keeper") and app.residents.relationships.get("cafe_keeper", []).has("met") and not original.has("cafe_keeper")
	await _end_with_escape()
	await _capture_mouse()
	var deviant := _actors()
	var moved: float = pilot.global_position.distance_to(_point(saved.player.pos))
	await _tap(KEY_F9)
	await _pause(.3)
	var recovered := _actors()
	var error_m: float = pilot.global_position.distance_to(_point(saved.player.pos))
	checks.recoveredB = checks.actualResidentChange and error_m < .2 and weather != saved.weather and app.lighting.current_weather == saved.weather and app.residents.relationships == saved.residentLife.relationships
	checks.sixDistinctSchedules = saved.residentLife.schedules.size() == 6 and recovered.size() == 6 and saved.residentLife.schedules.values().all(func(row): return not row.point.is_empty())
	_data["progress"] = {"initial": base, "deviated": deviant, "recovered": recovered, "weatherAway": weather,
		"weatherRestored": app.lighting.current_weather, "displacementM": moved, "restoreErrorM": error_m,
		"beforeRelationships": original, "recoveredRelationships": app.residents.relationships.duplicate(true)}

func _weather_and_distance() -> void:
	await _fixture_at(-30, -194, "road near all six outdoor route anchors")
	var actors: Array = app.residents.actors.values()
	for actor in actors:
		var stop: Dictionary = actor.stops.filter(func(row): return row.get("activity") == "observe").front()
		var at: Vector3 = actor.route[stop.index]
		actor.restore({"at": _vec(at + Vector3.UP * .06), "target": stop.index, "direction": 1,
			"yaw": stop.lookYaw, "dwell": 12.0, "point": stop.id, "phase": actor.stops.find(stop)})
	await _pause(.55)
	_data["outdoorStartFixture"] = _actors()
	_set_marker("six_actor_weather_independent")
	await _tap(KEY_R)
	await _pause(.4)
	var rain := []
	var walked := {}
	var reached := {}
	var deadline := Time.get_ticks_msec() + 44000
	while Time.get_ticks_msec() < deadline and reached.size() < 6 and _stop.is_empty():
		var moment := {}
		for actor in actors:
			var id: String = actor.specification.id
			var state := _row(id)
			var old: Dictionary = _data.outdoorStartFixture[id]
			if not rain.is_empty():
				var segment := _point(state.pos).distance_to(_point(rain.back()[id].pos))
				walked[id] = walked.get(id, 0.0) + segment
			if actor.shelter_index >= 0 and state.grounded and state.onFloorDist <= .34 and walked.get(id, 0.0) > .20:
				reached[id] = {"last": state, "walkedM": walked[id], "from": old.pos}
			moment[id] = state
		rain.append(moment)
		await _pause(.52)
	checks.sixRainPhysical = app.lighting.current_weather == "overcast" and reached.size() == 6
	_data["rainTrace"] = rain
	_data["rainReached"] = reached
	for i in 3:
		if app.lighting.current_weather == "day":
			break
		await _tap(KEY_R)
		await _pause(.25)
	await _pause(1.0)
	var daylight := _actors()
	_data["daylight"] = daylight
	checks.sixLeaveShelterMode = app.lighting.current_weather == "day" and daylight.size() == 6 and daylight.values().all(func(row): return not row.shelter)
	_write_report()
	var town = app.worlds.town
	var waypoints := [Vector2(-30,-177.5), Vector2(-30,-165), Vector2(-31.2,-156), Vector2(-34.5,-145), Vector2(-37.1,-133), Vector2(-37.7,-121)]
	var trace: Array = []
	_set_marker("six_actor_departure_independent")
	for point: Vector2 in waypoints:
		var arrived := await _walk_player(point.x, point.y, .72, 13.0)
		trace.append(_load_now())
		if not arrived or not _stop.is_empty():
			checks.departureArrived = false
			break
	var far: Dictionary = trace.back()
	checks.allThreeRelease = far.shops.is_empty() and far.actors.values().any(func(row): return row.tier == "far")
	if checks.allThreeRelease:
		waypoints.reverse()
		waypoints.pop_front()
		_set_marker("six_actor_return_independent")
		for point: Vector2 in waypoints:
			var arrived := await _walk_player(point.x, point.y, .72, 13.0)
			trace.append(_load_now())
			if not arrived or not _stop.is_empty():
				checks.returnArrived = false
				break
	_data["districtTrace"] = trace
	_data["lifecycleCounters"] = {"mounts": town.interior_mounts, "releases": town.interior_releases}
	checks.allThreeRemount = trace.back().shops.size() == 3
	checks.midTierObserved = trace.any(func(moment): return moment.actors.values().any(func(row): return row.tier == "mid"))
