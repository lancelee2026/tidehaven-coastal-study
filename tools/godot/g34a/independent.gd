extends "develop.gd"
## Independent L2 assertions. Reuses only staged entry and input/observation helpers.

var frames: Array = []
var tracks: Array = []
var contacts: Dictionary = {}
var last_us := 0
var start_us := 0
var next_track := 0
var invalid_frames := 0

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	m["version"] = Engine.get_version_info().string
	if not str(m.version).begins_with("4.7.2"):
		errors.append("GODOT_VERSION_MISMATCH")
	if m.worldIdentity.oceanS2bMode != "MIT_FFT_128x128_2C_30HZ" or not m.worldIdentity.a03NodePresent or not m.energyOptEnabled or not m.lightingEnergyOptEnabled or not m.bike:
		errors.append("ACTUAL_S2_A03_G29_MISMATCH")
	return errors

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	_run_mode = _arg("--g34a-case", "active")
	if _run_mode != "active":
		await _verify_restart()
		return
	if FileAccess.file_exists(app.session_path):
		await _tap(KEY_F9)
		await _pause(.8)
		await _capture_mouse()
		_data["isolatedFixtureLoaded"] = {"items": app.inventory.stacks.size(), "cargo": boat.cargo.size(), "storyFacts": app.residents.story.facts.size()}

	_set_marker("qa_surface_fixture_native_dive")
	var entry := Vector3(74.8, -.43, 58.2)
	pilot.global_position = entry
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	_data["fixture"] = {"oneSurfacePlayerPlacement": _bare(entry), "input": "Godot keyboard and relative mouse events"}
	await _pause(1.05)
	_key(KEY_CTRL, true)
	var limit := Time.get_ticks_msec() + 16000
	while pilot.global_position.y > -25.1 and _stop.is_empty() and Time.get_ticks_msec() < limit:
		await physics_frame
	_key(KEY_CTRL, false)
	await _pause(.17)
	checks.surfaceToDepth = pilot.water_mode == pilot.WaterMode.SUBMERGED and pilot.global_position.y < -24.7
	if not checks.surfaceToDepth:
		return
	await _audit_clearance()
	_data["nativeCameraStills"] = {}
	_data["outbound"] = []
	_data["nativeRouteTrace"] = _route_trace
	for i in ROUTE.size():
		var leg := await _swim_leg(ROUTE[i], .28, 8.0)
		_data.outbound.append(leg)
		_write_report()
		if not leg.arrived or not _stop.is_empty():
			checks.outbound = false
			return
		if i == 0:
			await _still("qa01-approach", Vector3(66.3,-25.87,60.08))
		if i == 2:
			await _legacy_hold()
		if i == 6:
			await _candidate_slot_write()
			await _still("qa02-cargo", Vector3(59.65,-24.93,56.18))
		if i == 8:
			await _still("qa03-forward", Vector3(54.01,-24.48,57.37))
		if i == 10:
			await _still("qa04-exit", Vector3(59.5,-24.67,56.46))
	checks.outbound = true
	await _formal_swim()
	if not checks.get("reverse", false):
		return
	await _legacy_harvest()
	await _rise()
	await _check_restore()
	await _stage(OVERVIEW_FEET)
	await _aim(OVERVIEW_LOOK)
	_data["onCamera"] = await _photo("qa05-new-wreck")

func _audit_clearance() -> void:
	await physics_frame
	var cap := pilot.body_shape.shape as CapsuleShape3D
	var surplus := CapsuleShape3D.new()
	surplus.radius = cap.radius + .07
	surplus.height = cap.height + .14
	var offset: Vector3 = pilot.body_shape.global_position - pilot.global_position
	var rows: Array = []
	var normal_ok := true
	for i in range(1, ROUTE.size()):
		await physics_frame
		var normal := [_qa_cast(ROUTE[i-1], ROUTE[i], cap, offset), _qa_cast(ROUTE[i], ROUTE[i-1], cap, offset)]
		var wide_offset := offset + Vector3.UP * .07
		var wide := [_qa_cast(ROUTE[i-1], ROUTE[i], surplus, wide_offset), _qa_cast(ROUTE[i], ROUTE[i-1], surplus, wide_offset)]
		normal_ok = normal_ok and normal[0].clear and normal[1].clear
		rows.append({"from": _bare(ROUTE[i-1]), "to": _bare(ROUTE[i]), "real": normal, "wide": wide})
	_data["independentClearance"] = {"segments": rows, "realRH": [cap.radius, cap.height], "wideRH": [surplus.radius, surplus.height], "offset": _bare(offset), "mask": pilot.collision_mask, "queryMarginM": .025}
	checks.clearance = normal_ok

func _qa_cast(from: Vector3, to: Vector3, shape: CapsuleShape3D, offset: Vector3) -> Dictionary:
	var state: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = Transform3D(pilot.body_shape.global_basis, from + offset)
	q.collision_mask = pilot.collision_mask
	q.exclude = [pilot.get_rid()]
	q.margin = .025
	var at_start := _overlaps(state, q)
	q.motion = to - from
	var fractions := state.cast_motion(q)
	q.motion = Vector3.ZERO
	q.transform.origin = to + offset
	var at_end := _overlaps(state, q)
	var contact: Array = []
	if fractions.size() == 2 and fractions[0] < .999:
		q.transform.origin = from.lerp(to, minf(fractions[1] + .03, 1.0)) + offset
		contact = _overlaps(state, q)
	return {"clear": at_start.is_empty() and at_end.is_empty() and fractions.size() == 2 and fractions[0] >= .999,
		"startOverlap": at_start, "endOverlap": at_end, "fractions": Array(fractions), "sweepContacts": contact}

func _overlaps(state: PhysicsDirectSpaceState3D, q: PhysicsShapeQueryParameters3D) -> Array:
	var paths: Array = []
	for hit in state.intersect_shape(q, 12):
		if is_instance_valid(hit.collider):
			var path := str(hit.collider.get_path())
			if not paths.has(path):
				paths.append(path)
	return paths

func _formal_swim() -> void:
	_set_marker("qa_formal_underwater")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	start_us = Time.get_ticks_usec()
	process_frame.connect(_formal_sample)
	var route_legs: Array = []
	var reverse_ok := true
	for i in range(ROUTE.size() - 2, -1, -1):
		var leg := await _swim_leg(ROUTE[i], .28, 8.0)
		route_legs.append(leg)
		if not leg.arrived or not _stop.is_empty():
			reverse_ok = false
			break
	checks.reverse = reverse_ok and route_legs.size() == ROUTE.size() - 1
	if checks.reverse:
		for i in range(1, ROUTE.size()):
			var leg := await _swim_leg(ROUTE[i], .28, 8.0)
			route_legs.append(leg)
			if not leg.arrived or not _stop.is_empty():
				break
	# Preserve continuous movement past the 30-second boundary and finish at the east exit.
	if route_legs.size() == 2 * (ROUTE.size() - 1) and route_legs.back().arrived:
		for i in range(ROUTE.size() - 2, -1, -1):
			var leg := await _swim_leg(ROUTE[i], .28, 8.0)
			route_legs.append(leg)
			if not leg.arrived or not _stop.is_empty():
				break
	if process_frame.is_connected(_formal_sample):
		process_frame.disconnect(_formal_sample)
	var meters := 0.0
	for i in range(1, tracks.size()):
		meters += _point(tracks[i-1].feet).distance_to(_point(tracks[i].feet))
	var sum_ms := 0.0
	for dt: float in frames:
		sum_ms += dt
	var sorted := frames.duplicate()
	sorted.sort()
	var p95 := float(sorted[clampi(int(.95 * (sorted.size() - 1)), 0, sorted.size()-1)]) if not sorted.is_empty() else 0.0
	var fps := frames.size() * 1000.0 / maxf(sum_ms, 1.0)
	checks.formalWindowValid = sum_ms >= 30000.0 and meters >= 30.0 and invalid_frames == 0 and _stop.is_empty()
	checks.formalBudget = checks.formalWindowValid and fps >= 45.0 and p95 <= 23.012
	_data["formal"] = {"framesMs": frames, "tracks": tracks, "contacts": contacts, "badStateFrames": invalid_frames,
		"inputLegs": route_legs, "observedM": meters, "sumMs": sum_ms, "fps": fps, "p95HistoricalMs": p95}
	_write_report()

func _formal_sample() -> void:
	var now := Time.get_ticks_usec()
	if last_us > 0:
		frames.append((now - last_us) * .001)
	last_us = now
	var valid: bool = pilot.water_mode == pilot.WaterMode.SUBMERGED and is_instance_valid(extension.get_node_or_null("W01ConnectedFragments")) and not app.life_ui.any_panel_open() and DisplayServer.window_is_focused() and root.get_camera_3d() == cam
	if not valid:
		invalid_frames += 1
	if now >= next_track:
		next_track = now + 100000
		tracks.append({"ms": (now - start_us) * .001, "feet": _bare(pilot.global_position), "valid": valid})
		for i in pilot.get_slide_collision_count():
			var hit: Object = pilot.get_slide_collision(i).get_collider()
			if is_instance_valid(hit):
				var path := str(hit.get_path())
				contacts[path] = 1 + int(contacts.get(path, 0))
		if tracks.size() % 10 == 1:
			tracks.back()["render"] = {"drawCalls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				"videoMemoryBytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
				"cpuRenderMs": RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),
				"gpuRenderMs": RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())}
	if now - start_us >= 31200000:
		process_frame.disconnect(_formal_sample)
		_set_marker("qa_formal_sample_complete")

func _candidate_slot_write() -> void:
	await _tap(KEY_F5)
	await _pause(.25)
	var saved := _fixture_json(app.session_path)
	checks.candidateSave = not saved.is_empty() and saved.get("schemaVersion") == "2.1.0" and saved.get("townStory") == "g33b" and saved.player.pos[1] < -24.0

func _check_restore() -> void:
	if not checks.get("candidateSave", false):
		return
	var saved := _fixture_json(app.session_path)
	var deviation := _xz_error(pilot.global_position, _point(saved.player.pos))
	await _tap(KEY_R)
	await _pause(.3)
	var weather := str(app.lighting.current_weather)
	await _replay(saved)
	checks.restoreAfterDeviation = deviation > 2.0 and weather != saved.weather and checks.slotReplay
	_data.replay["deviationM"] = deviation
	_data.replay["deviatedWeather"] = weather
	if checks.slotReplay:
		_key(KEY_CTRL, true)
		await _pause(1.1)
		_key(KEY_CTRL, false)
		checks.safeRedive = pilot.water_mode == pilot.WaterMode.SUBMERGED

func _replay(saved: Dictionary) -> void:
	var hash_before := FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.8)
	await _capture_mouse()
	var current_position: Vector3 = pilot.global_position
	var error := _xz_error(current_position, _point(saved.player.pos))
	var legacy := _restore_state(saved)
	var inventory_live: Dictionary = app.inventory.stacks
	var inventory_saved: Dictionary = saved.inventory.stacks
	var cargo_live: Dictionary = boat.cargo
	var cargo_saved: Dictionary = saved.worldStates.town.coastalBoat.cargo
	legacy.inventory = _equal_counts(inventory_live, inventory_saved)
	legacy.boatCargo = _equal_counts(cargo_live, cargo_saved)
	var expected_facts: Dictionary = saved.residentLife.story.facts
	var same_facts: bool = app.residents.story.facts == expected_facts
	var harvested: bool = app.inventory.collected_forage == saved.inventory.get("collectedForage", {})
	var same_quests: bool = app.residents.progress == saved.residentLife.quests
	var slot_same := hash_before == FileAccess.get_sha256(app.session_path)
	checks.slotReplay = error < .18 and slot_same and same_facts and same_quests and harvested and legacy.values().all(func(ok): return ok)
	_data["replay"] = {"source": saved.player.pos, "restored": _bare(current_position), "errorXZ": error,
		"sha256": hash_before, "unchanged": slot_same, "checks": legacy, "allStoryFactsIdentical": same_facts, "questsIdentical": same_quests,
		"inventoryExpected": inventory_saved, "inventoryActual": inventory_live.duplicate(true),
		"cargoExpected": cargo_saved, "cargoActual": cargo_live.duplicate(true),
		"harvestStateIdentical": harvested, "inventoryItemTypes": saved.inventory.stacks.size(),
		"cargoItemTypes": saved.worldStates.town.coastalBoat.cargo.size(),
		"factCount": expected_facts.size(), "actorCount": saved.residentLife.poses.size()}

# JSON numbers are floats in Godot; live stack/cargo quantities are integers.
func _equal_counts(actual: Dictionary, expected: Dictionary) -> bool:
	if actual.size() != expected.size():
		return false
	for item: String in expected:
		if not actual.has(item) or float(actual[item]) != float(expected[item]):
			return false
	return true

func _verify_restart() -> void:
	var saved := _fixture_json(app.session_path)
	checks.fixtureContract = saved.get("townStory") == "g33b" and saved.get("schemaVersion") == "2.1.0"
	if not checks.fixtureContract:
		return
	await _replay(saved)
	if _run_mode == "redive":
		if not checks.slotReplay:
			return
		var initial: Vector3 = pilot.global_position
		_key(KEY_CTRL, true)
		await _pause(2.5)
		_key(KEY_CTRL, false)
		var deep: Vector3 = pilot.global_position
		checks.safeRedive = pilot.water_mode == pilot.WaterMode.SUBMERGED and initial.y - deep.y > 2.5
		await _rise()
		_data["redive"] = {"surfaceStart": _bare(initial), "deep": _bare(deep), "surfaceEnd": _bare(pilot.global_position)}
		return
	await _stage(OVERVIEW_FEET)
	await _aim(OVERVIEW_LOOK)
	checks.oldHold = hold.active_visuals
	if _run_mode == "off":
		checks.switchOff = extension == null and reef.find_child("W01ConnectedFragments", true, false) == null
		_data["offCamera"] = await _photo("qa05-old-a03")
		await _stage(Vector3(69.17,-26.40,60.0))
		await _tap(KEY_F5)
		await _pause(.25)
		var old := _fixture_json(app.session_path)
		checks.offSlotWritten = old.get("townStory") == "g33b" and absf(float(old.player.pos[1]) + 26.4) < .18
	else:
		checks.switchOn = extension != null and extension.get_node_or_null("W01ConnectedFragments") != null
