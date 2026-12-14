extends "survey.gd"
## Authored candidate development tests. Native controls start at one offshore surface fixture.

const ROUTE := [
	Vector3(71.80,-26.40,60.00), Vector3(68.50,-26.46,60.00), Vector3(67.25,-26.42,60.18),
	Vector3(68.58,-26.40,58.68), Vector3(68.48,-26.22,56.58), Vector3(65.60,-26.10,56.03),
	Vector3(62.50,-25.90,55.96), Vector3(59.70,-25.55,56.18), Vector3(56.60,-25.13,56.80),
	Vector3(54.45,-24.90,57.10), Vector3(52.65,-24.66,57.45),
]
const OVERVIEW_FEET := Vector3(66.40, -22.8, 49.8)
const OVERVIEW_LOOK := Vector3(62.3, -25.35, 57.2)
var extension
var _route_trace: Array = []
var _run_mode: String


func _runtime_errors(m: Dictionary) -> Array[String]:
	var errs := super._runtime_errors(m)
	var actual: bool = app.worlds.g34a_wreck_exploration_enabled
	m["g34aEnabled"] = actual
	m["g34aNodePresent"] = app.worlds.sea_art_a03 != null and is_instance_valid(app.worlds.sea_art_a03.wreck_exploration)
	if actual != (_arg("--g34a-case", "active") != "off") or m.g34aNodePresent != actual:
		errs.append("G34A_SWITCH_MISMATCH")
	return errs


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	_run_mode = _arg("--g34a-case", "active")
	if _run_mode in ["off", "restore_old"]:
		await _cross_process_replay()
		return
	_set_marker("g34a_mount_from_water")
	_data["outsideAtSpawn"] = extension.get_status()
	var at := Vector3(74.80, -.43, 58.20)
	travel_fixtures.append({"label": "At sea surface above W01 before real keyboard descend", "position": _bare(at)})
	pilot.global_position = at
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	await _pause(1.05)
	_key(KEY_CTRL, true)
	var depth_deadline := Time.get_ticks_msec() + 16000
	while pilot.global_position.y > -25.10 and _stop.is_empty() and Time.get_ticks_msec() < depth_deadline:
		await physics_frame
	_key(KEY_CTRL, false)
	await _pause(.17)
	checks.descendedByInput = pilot.water_mode == pilot.WaterMode.SUBMERGED and pilot.global_position.y < -24.7 and cam.environment != null
	if not checks.descendedByInput:
		return
	_data["descentFeet"] = _bare(pilot.global_position)
	_data["activeAfterDive"] = extension.get_status()
	checks.extensionMounted = extension.get_status().physicsActive
	await _verify_clearance()
	var steps: Array = []
	_data["outbound"] = steps
	_data["nativeCameraStills"] = {}
	_set_marker("g34a_native_three_areas")
	for i in ROUTE.size():
		var leg := await _swim_leg(ROUTE[i], .28, 8.0)
		steps.append(leg)
		if not leg.arrived or not _stop.is_empty():
			break
		if i == 0:
			await _still("01_stern_entrance", Vector3(66.3,-25.87,60.08))
		if i == 2:
			await _legacy_hold()
		if i == 6:
			await _save_candidate()
			await _still("02_central_cargo", Vector3(59.65,-24.93,56.18))
		if i == 8:
			await _still("03_forward_bones", Vector3(54.01,-24.48,57.37))
		if i == 10:
			await _still("04_exit_looking_back", Vector3(59.5,-24.67,56.46))
	checks.threeAreasAndWestExit = steps.size() == ROUTE.size() and steps.back().arrived
	_data["routeLengthM"] = _length(ROUTE)
	_data["nativeRouteTrace"] = _route_trace
	_write_report()
	if not checks.threeAreasAndWestExit:
		return
	await _sample_reverse()
	await _legacy_harvest()
	await _rise()
	await _restore_candidate()
	await _lifecycle()
	await _matched_overview()


func _swim_leg(target: Vector3, tolerance: float, seconds: float) -> Dictionary:
	var at: Vector3 = pilot.global_position
	var start := Time.get_ticks_msec()
	var next_sample := start
	var initial_correction: bool = at.distance_to(target) > tolerance
	if initial_correction:
		await _aim(target + Vector3.UP * .66)
	var closest: float = pilot.global_position.distance_to(target)
	while closest > tolerance and Time.get_ticks_msec() - start < seconds * 1000.0 and _stop.is_empty():
		_key(KEY_W, true)
		await _aim_player_toward(pilot, cam, target + Vector3.UP * .66, 1)
		await physics_frame
		var now := Time.get_ticks_msec()
		closest = pilot.global_position.distance_to(target)
		if now >= next_sample:
			_route_trace.append({"atMs": now, "feet": _bare(pilot.global_position), "to": _bare(target)})
			next_sample = now + 160
	_key(KEY_W, false)
	await _pause(.09)
	return {"from": _bare(at), "to": _bare(target), "end": _bare(pilot.global_position),
		"arrived": pilot.global_position.distance_to(target) <= tolerance + .28,
		"residualM": pilot.global_position.distance_to(target), "elapsedS": (Time.get_ticks_msec() - start) * .001}


func _still(name: String, look: Vector3) -> void:
	await _aim(look)
	await _pause(.18)
	_data.nativeCameraStills[name] = {"saved": await _photo(name), "feet": _bare(pilot.global_position),
		"look": _bare(look), "camera": "player.camera"}


func _legacy_hold() -> void:
	await _aim(hold.hold_to_world(hold.CLUE_LOCAL))
	await _tap(KEY_E)
	var journal: Dictionary = app.dive_journal()
	checks.legacyClueAndDiscovery = hold.clue_observed and journal.sites.has(hold.JOURNAL_NOTE) and app.residents.story.facts.has("arrive:coast_wreck_point_reyes")
	await _tap(KEY_J)
	await _pause(.15)
	checks.nativeJ = app.life_ui.any_panel_open()
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	await _tap(KEY_N)
	await _tap(KEY_Y)
	await _pause(2.1)
	var dive: Dictionary = app.worlds.dive_experience.get_status()
	var water_scuba: bool = app.audio_env.scuba_gear_mode
	await _tap(KEY_N)
	await _tap(KEY_Y)
	await _tap(KEY_F)
	var light_on: bool = pilot.held_torch_on and pilot.held_torch.is_visible_in_tree()
	await _tap(KEY_F)
	checks.nativeScubaMaskTorch = water_scuba and not app.audio_env.scuba_gear_mode and not bool(dive.get("maskRimEnabled", true)) and app.worlds.dive_experience.mask_rim_enabled and light_on and not pilot.held_torch_on
	_data["equipmentAndJournal"] = {"dive": dive, "oldClue": journal.sites.has(hold.JOURNAL_NOTE), "torch": light_on}


func _save_candidate() -> void:
	await _tap(KEY_F5)
	await _pause(.22)
	var saved := _fixture_json(app.session_path)
	checks.nativeBSave = saved.get("schemaVersion") == "2.1.0" and saved.get("townStory") == "g33b" and saved.get("residentLife", {}).get("poses", {}).size() == 6
	if not checks.nativeBSave:
		_data["saveNotice"] = app.life_ui.toast_label.text


func _restore_candidate() -> void:
	if not checks.get("nativeBSave", false):
		return
	var saved := _fixture_json(app.session_path)
	var checksum := FileAccess.get_sha256(app.session_path)
	var deviation := _xz_error(pilot.global_position, _point(saved.player.pos))
	await _tap(KEY_R)
	await _pause(.25)
	var displaced_weather: String = app.lighting.current_weather
	await _tap(KEY_F9)
	await _pause(.65)
	await _capture_mouse()
	var restore_error := _xz_error(pilot.global_position, _point(saved.player.pos))
	var state := _restore_state(saved)
	checks.nativeBRestore = deviation > 2.0 and displaced_weather != saved.weather and restore_error < .18 and state.values().all(func(ok): return ok) and FileAccess.get_sha256(app.session_path) == checksum
	_data["saveReplay"] = {"marker": saved.townStory, "schema": saved.schemaVersion, "savedPlayer": saved.player.pos,
		"slotSha256": checksum, "deviationXZM": deviation, "restoredHorizontalErrorM": restore_error,
		"restoredPlayer": _bare(pilot.global_position), "fileUnchanged": FileAccess.get_sha256(app.session_path) == checksum,
		"restoredState": state, "recovery": "Existing deep-save behavior restores at surface in same water column."}


func _restore_state(saved: Dictionary) -> Dictionary:
	return {"surface": pilot.water_mode == pilot.WaterMode.SURFACE_SWIM and absf(pilot.global_position.y - reef.waterline()) < .9,
		"weather": app.lighting.current_weather == saved.weather,
		"relationships": app.residents.relationships == saved.residentLife.relationships,
		"discovery": app.residents.story.facts.has("arrive:coast_wreck_point_reyes") == saved.residentLife.story.facts.has("arrive:coast_wreck_point_reyes"),
		"inventory": app.inventory.stacks == saved.inventory.stacks,
		"boatXZMeters": _xz_error(boat.anchor, Vector3(saved.worldStates.town.coastalBoat.xz[0], 0, saved.worldStates.town.coastalBoat.xz[1])) < .02,
		"boatCargo": boat.cargo == saved.worldStates.town.coastalBoat.cargo}


func _xz_error(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _verify_clearance() -> void:
	var origin: CapsuleShape3D = pilot.body_shape.shape
	var surplus := CapsuleShape3D.new()
	surplus.radius = origin.radius + .07
	surplus.height = origin.height + .14
	var slices: Array = []
	var ok := true
	var reserve_ok := true
	for i in range(1, ROUTE.size()):
		await physics_frame
		space = pilot.get_world_3d().direct_space_state
		var a: Vector3 = ROUTE[i-1]
		var b: Vector3 = ROUTE[i]
		var passes := _sweep(a, b, origin) and _sweep(b, a, origin)
		var reserve := _sweep(a, b, surplus) and _sweep(b, a, surplus)
		ok = ok and passes
		reserve_ok = reserve_ok and reserve
		slices.append({"from": _bare(a), "to": _bare(b), "runtimeCapsuleBothWays": passes, "extraMarginBothWays": reserve})
	var mounted: Node3D = extension.get_node_or_null("W01ConnectedFragments")
	var bounds: Array = []
	if mounted != null:
		for geometry in mounted.find_children("*", "MeshInstance3D", true, false):
			var aabb: AABB = geometry.global_transform * geometry.get_aabb()
			bounds.append({"part": str(geometry.name), "min": _bare(aabb.position), "max": _bare(aabb.end)})
	_data["candidateBounds"] = bounds
	_data["clearance"] = {"normal": [origin.radius, origin.height], "reserve": [surplus.radius, surplus.height],
		"sweepsBidirectional": slices, "reserveAll": reserve_ok}
	checks.physicsCapsuleClear = ok


func _sweep(a: Vector3, b: Vector3, cap: CapsuleShape3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, a + Vector3.UP * cap.height / 2.0)
	q.collision_mask = pilot.collision_mask
	q.exclude = [pilot.get_rid()]
	q.margin = .025
	if not space.intersect_shape(q, 1).is_empty():
		return false
	q.motion = b - a
	var fractions := space.cast_motion(q)
	return fractions.size() == 2 and fractions[0] >= .999


func _sample_reverse() -> void:
	var reverse: Array = []
	var trace_offset := _route_trace.size()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_swim_reverse(reverse)
	await _window("g34a_development_live_swim", 13.0)
	process_frame.disconnect(_on_sample_frame_s2a)
	var capture: Dictionary = _data.windows.back()
	var sampled := _route_trace.slice(trace_offset)
	var movement := 0.0
	for i in range(1, sampled.size()):
		if sampled[i].atMs - sampled[0].atMs > 13000:
			break
		movement += _point(sampled[i].feet).distance_to(_point(sampled[i-1].feet))
	checks.shortSwimBudget = capture.fps >= 45 and capture.frameMs.p95 <= 23.012 and movement > 15.0
	var deadline := Time.get_ticks_msec() + 13000
	while not _reverse_complete and _stop.is_empty() and Time.get_ticks_msec() < deadline:
		await _pause(.14)
	checks.reverseFullRoute = reverse.size() >= ROUTE.size() - 1 and reverse.slice(0, ROUTE.size() - 1).all(func(leg): return leg.arrived)
	_data["reverse"] = reverse
	_data["shortSwim"] = {"movementDuringSampleM": movement, "scope": "13s development window, not formal independent QA"}


var _reverse_complete := false


func _swim_reverse(rows: Array) -> void:
	for i in range(ROUTE.size() - 2, -1, -1):
		var row := await _swim_leg(ROUTE[i], .28, 6.0)
		rows.append(row)
		if not row.arrived or not _stop.is_empty():
			_reverse_complete = true
			return
	if _sampling:
		rows.append(await _swim_leg(Vector3(73.2,-25.6,57.4), .35, 5.0))
		if _sampling:
			rows.append(await _swim_leg(Vector3(70.2,-25.9,54.4), .35, 5.0))
	_reverse_complete = true


func _legacy_harvest() -> void:
	_set_marker("g34a_existing_forage")
	await _swim_leg(Vector3(72.3,-25.65,56.4), .48, 7.0)
	var site := Vector3(68,-26.197,51.5)
	var approach := await _swim_leg(Vector3(68.2,-25.79,52.85), .44, 10.0)
	await _aim(site + Vector3.UP * .065)
	var before: int = app.inventory.get_count("reef_scallop")
	await _tap(KEY_E)
	await _pause(.25)
	var after: int = app.inventory.get_count("reef_scallop")
	checks.oldHarvest = after == before + 1 and app.inventory.collected_forage.has("reef_coast_s2_0_wreck_scallop")
	_data["harvest"] = {"before": before, "after": after, "approach": approach, "journal": app.dive_journal()}


func _rise() -> void:
	_set_marker("g34a_native_ascent")
	_key(KEY_SPACE, true)
	var deadline := Time.get_ticks_msec() + 14500
	while Time.get_ticks_msec() < deadline and _stop.is_empty() and pilot.water_mode != pilot.WaterMode.SURFACE_SWIM:
		await physics_frame
	_key(KEY_SPACE, false)
	checks.nativeSurface = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM
	_data["surface"] = _bare(pilot.global_position)


func _lifecycle() -> void:
	_set_marker("g34a_distance_and_indoor_fixture")
	var before: Dictionary = extension.get_status()
	var safe_place := Vector3(120,-.43,106)
	pilot.global_position = safe_place
	pilot.velocity = Vector3.ZERO
	await _pause(.60)
	var far: Dictionary = extension.get_status()
	await _stage(Vector3(68.48,-26.22,56.58))
	var near: Dictionary = extension.get_status()
	# The known cottage floor fixture measures the real main scene's indoor policy.
	pilot.place_at_look(Vector3(-6.4, 4.5, 0), Vector3(-5.4, 4.5, 0), pilot.eye_height)
	await _pause(.45)
	var indoor: Dictionary = extension.get_status()
	checks.distanceRemountReusesGeometry = before.mounted and not far.mounted and near.mounted and before.builds == near.builds and near.mounts == before.mounts + 1
	checks.cottageSuspendsG34A = app.worlds.is_player_indoors(cam.global_position) and not indoor.mounted
	_data["lifecycle"] = {"fixtureOnly": true, "initial": before, "far": far, "returned": near, "cottage": indoor}


func _matched_overview() -> void:
	_set_marker("g34a_matched_still")
	await _stage(OVERVIEW_FEET)
	await _capture_mouse()
	await _aim(OVERVIEW_LOOK)
	await _pause(.35)
	_data["comparisonStill"] = {"camera": "player.camera staged match", "feet": _bare(pilot.global_position),
		"aim": _bare(OVERVIEW_LOOK), "yawPitch": [pilot.rotation.y, pilot.pitch_rad],
		"saved": await _photo("match_" + _run_mode)}


func _cross_process_replay() -> void:
	var saved := _fixture_json(app.session_path)
	var before := FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.65)
	await _capture_mouse()
	var valid: bool = saved.get("townStory") == "g33b" and saved.get("schemaVersion") == "2.1.0"
	if not valid:
		checks.validIsolatedBInput = false
		return
	var error_m := _xz_error(pilot.global_position, _point(saved.player.pos))
	var state := _restore_state(saved)
	checks.crossProcessReadsB = error_m < .18 and before == FileAccess.get_sha256(app.session_path) and state.values().all(func(ok): return ok)
	_data["crossProcessReplay"] = {"marker": saved.townStory, "saved": saved.player.pos, "restored": _bare(pilot.global_position),
		"horizontalErrorM": error_m, "slotSha256": before, "state": state, "oldHoldMounted": hold.active_visuals}
	if _run_mode != "off":
		return
	await _stage(Vector3(69.17,-26.40,60.0))
	await _tap(KEY_F5)
	await _pause(.20)
	var legacy := _fixture_json(app.session_path)
	checks.offProducesCompatibleInteriorB = extension == null and legacy.get("townStory") == "g33b" and absf(legacy.player.pos[1] + 26.4) < .10
	_data["offInteriorSave"] = {"marker": legacy.get("townStory"), "player": legacy.get("player", {}).get("pos"), "sha256": FileAccess.get_sha256(app.session_path)}
	await _matched_overview()


func _length(points: Array) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += points[i-1].distance_to(points[i])
	return total
