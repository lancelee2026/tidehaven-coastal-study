extends "../ocean_energy_s1/s2_l3_qa_runner.gd"
## CORE-01 development self-test. Navigation and actions use the G20 Godot input driver.
## Candidate inputs are synthetic Godot events. The runner does not set position, inventory, cat or story state.

const G29Route = preload("../g29/dev_verify_g29.gd")
const TownAccess = preload("../g23/r01/access_development.gd")
const PORCH_EXIT := [Vector2(-6.49, -1.15), Vector2(-6.52, 2.6), Vector2(-6.61, 4.05)]
const DOCK_APPROACH := [
	Vector2(-0.6, 3.65), Vector2(2.55, 1.45), Vector2(3.45, -5.7),
	Vector2(5.18, -8.6), Vector2(5.18, -17.7), Vector2(5.15, -23.8),
	Vector2(6.1, -23.8), Vector2(8.3, -23.8), Vector2(13.9, -23.8), Vector2(15.75, -23.8),
]
const CUP := "decor_stoneware_cup"
var _report: Dictionary = {}
var _exit_started := false


func _run() -> void:
	_parse_qa_args()
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	boat = app.worlds.town.boat if app.worlds.town != null else null
	for _i in 24:
		await process_frame
	var m := _build_strict_runtime_manifest()
	m["worldIdentity"]["currentWorld"] = str(app.current_world)
	m["pid"] = OS.get_process_id()
	m["sourceSha"] = _source_sha()
	m["renderingMethod"] = RenderingServer.get_current_rendering_method()
	m["renderingDriver"] = RenderingServer.get_current_rendering_driver_name()
	m["quality"] = app.lighting.quality_tier
	m["coreCatLife"] = bool(app.worlds.core_cat_life_enabled and cat != null and cat.core_life_enabled)
	m["catBodyActive"] = bool(cat != null and cat.get("_mature_body_active"))
	m["catClipCount"] = cat.get_animation_list_names().size() if cat != null else 0
	m["bicyclePresent"] = app.worlds.town != null and is_instance_valid(app.worlds.town.bicycle)
	m["bowlCount"] = app.worlds.core_cat_bowls.size()
	var errors := _validate_runtime_manifest_or_fail(m)
	var viewport_scale_ok := root.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2
	if not viewport_scale_ok or m.quality != "medium" or m.maxFpsCap != 60 or m.vsyncMode != DisplayServer.VSYNC_ENABLED:
		errors.append("INVALID_RENDER_PROFILE")
	if m.sourceSha.length() != 40 or m.worldIdentity.currentWorld != "town" or m.renderingDriver != "metal" or m.renderingMethod != "forward_plus":
		errors.append("INVALID_SOURCE_WORLD_OR_RENDERER")
	if not m.energyOptEnabled or not m.lightingEnergyOptEnabled or not m.worldIdentity.oceanS2bPresent or not m.bicyclePresent:
		errors.append("MISSING_S2_A_B_OR_TRANSIT")
	var core_expected := l3_qa_mode != "rollback"
	if m.coreCatLife != core_expected or not m.catBodyActive or m.bowlCount != (2 if core_expected else 0):
		errors.append("UNEXPECTED_CORE_SWITCH_OR_MISSING_LOCAL_TRIAL")
	_report = {"manifest": m, "manifestErrors": errors, "input": "GODOT_INPUT_EVENTS", "checks": {}}
	if not errors.is_empty():
		await _finish_core(2)
		return
	var thermal_check := Timer.new()
	thermal_check.wait_time = 0.25
	thermal_check.timeout.connect(_check_thermal_stop)
	root.add_child(thermal_check)
	thermal_check.start()
	# The introduction has a real skip button. No story flags are seeded.
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	_report.checks["introSkippedOrAlreadySeen"] = str(app.residents.story.intro) in ["skipped", "legacy", "seen", "read"]
	match l3_qa_mode:
		"home": await _home()
		"restore": await _restore()
		"shore": await _shore()
		"voyage": await _voyage()
		"town": await _town()
		"rain": await _rain()
		"rollback": await _rollback()
		"company": await _company()
		"placement": await _placement()
		_: _report.checks["unknownMode"] = false
	await _finish_core(0)


func _source_sha() -> String:
	var lines: Array = []
	var code := OS.execute("/usr/bin/git", ["-C", ProjectSettings.globalize_path("res://.."), "rev-parse", "HEAD"], lines)
	return str(lines[0]).strip_edges() if code == 0 and not lines.is_empty() else ""


func _check_thermal_stop() -> void:
	if not _exit_started and FileAccess.file_exists(ABORT_PATH):
		_report["thermalStop"] = FileAccess.get_file_as_string(ABORT_PATH).strip_edges()
		_clear_drive()
		await _finish_core(3)


func _finish_core(exit_code: int) -> void:
	if _exit_started:
		return
	_exit_started = true
	_report["mode"] = l3_qa_mode
	_report["pass"] = exit_code == 0 and not _report.checks.values().has(false)
	_write_json(l3_qa_tag + ".json", _report)
	print("CORE_01 ", l3_qa_tag, " ", JSON.stringify(_report.checks))
	await app.request_game_exit()
	quit(exit_code if exit_code != 0 else (0 if _report.pass else 1))


func _go(x: float, z: float, tolerance: float = 0.34) -> bool:
	var reached := await _move_toward_xz(pilot, cam, Vector3(x, 0.0, z), tolerance, 9.0, false)
	if not reached:
		_report["lastWalkBlock"] = {"target": [x, z], "player": str(pilot.global_position)}
	return reached


func _aim(at: Vector3) -> void:
	await _aim_player_toward(pilot, cam, at, 24)


func _fill(kind: String) -> bool:
	var bowl: MeshInstance3D = app.worlds.core_cat_bowls[kind]
	await _aim(bowl.global_position)
	var ray: Dictionary = pilot.get_aim_ray()
	if cat.find_bowl_target(ray.origin, ray.dir) != kind:
		_report["missedBowl"] = {"kind": kind, "bowl": str(bowl.global_position), "eye": str(ray.origin), "dir": str(ray.dir)}
		return false
	await _tap(KEY_E)
	return bool(cat.bowl_portions[kind]) and bowl.visible


func _home() -> void:
	_report["start"] = str(pilot.global_position)
	var checks_home: Dictionary = _report.checks
	checks_home["bowlsEmpty"] = not cat.bowl_portions.food and not cat.bowl_portions.water
	# Both the kitchen and the sofa use the default home spawn. No relocation fixtures.
	checks_home["walkToBowls"] = await _go(-7.15, -1.85)
	if not checks_home.walkToBowls:
		return
	checks_home["playerFilledFood"] = await _fill("food")
	checks_home["playerFilledWater"] = await _fill("water")
	var shells: int = app.inventory.get_total_shell_value()
	checks_home["repeatFillHasNoCost"] = await _fill("water") and app.inventory.get_total_shell_value() == shells
	checks_home["walkToSofa"] = await _go(-3.68, -2.68)
	if checks_home.walkToSofa:
		await _tap(KEY_C)
	checks_home["satOnSofa"] = str(pilot.active_seat.get("id", "")) == "living_sofa"
	var valid_until := Time.get_ticks_msec() + 95000
	var observed: Dictionary = {}
	var observed_pos: Array = []
	while Time.get_ticks_msec() < valid_until:
		var at_bed: bool = cat.last_anchor_id == "cat_bed_spot" and cat.state in ["sleep", "rest"]
		if at_bed and not observed.has("bed"):
			observed["bed"] = cat.state
		if cat.get("_company_waiting") and not observed.has("seatWait"):
			var mode := str(cat.get("_company_mode"))
			observed[mode + "Wait"] = true
			if mode == "seat":
				await _aim(cat.pet_focus())
				var pets: int = cat.stats.petAccepted
				await _tap(KEY_B)
				observed["seatPet"] = cat.stats.petAccepted > pets
				await _tap_key(KEY_C)
				observed["stoodUp"] = not pilot.is_seated
		var uses: Dictionary = cat.get("_bowl_uses")
		if uses.food > 0 and uses.water > 0 and observed.has("seatWait"):
			break
		if observed_pos.size() == 0 or str(cat.state) != observed_pos.back().state:
			observed_pos.append({"state": cat.state, "position": str(cat.global_position), "anchor": cat.last_anchor_id})
		await _pause(0.25)
	checks_home["usedFoodAutonomously"] = cat.get("_bowl_uses").food > 0 and not cat.bowl_portions.food
	checks_home["usedWaterAutonomously"] = cat.get("_bowl_uses").water > 0 and not cat.bowl_portions.water
	checks_home["adjacentSofaCompany"] = bool(observed.get("seatPet", false))
	checks_home["stoodUpSafely"] = bool(observed.get("stoodUp", false))
	_report["observed"] = observed
	_report["catTrace"] = observed_pos
	_report["catStats"] = cat.stats
	_report["bowlUses"] = cat.get("_bowl_uses")
	if pilot.is_seated:
		if app.life_ui.any_panel_open():
			await _tap_key(KEY_ESCAPE)
		await _tap_key(KEY_C)
	if await _go(-7.15, -1.85):
		checks_home["refilledForSave"] = await _fill("water")
	var wrote_save := await _save_core()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.session_path)) if wrote_save else null
	_report["afterSaveKeys"] = {"seated": pilot.is_seated, "panelOpen": app.life_ui.any_panel_open(),
		"focused": root.has_focus(), "status": app.life_ui.toast_label.text}

	checks_home["newBowlFieldSaved"] = saved is Dictionary and saved.get("cat", {}).get("bowlPortions", {}).get("water", false)
	_report["savedCat"] = saved.get("cat", {}) if saved is Dictionary else {}


func _restore() -> void:
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	if not saved is Dictionary:
		_report.checks["savePresent"] = false
		return
	await _tap_key(KEY_F9)
	cat = app.cat_companion
	var expected: Dictionary = saved.get("cat", {}).get("bowlPortions", {"food": false, "water": false})
	_report.checks["catPresent"] = cat != null
	if cat == null:
		return
	_report.checks["bowlRoundTrip"] = cat.bowl_portions == expected
	_report.checks["visibleFoodRoundTrip"] = app.worlds.core_cat_bowls.food.visible == expected.food
	_report.checks["visibleWaterRoundTrip"] = app.worlds.core_cat_bowls.water.visible == expected.water
	_report.checks["noTransientCatCompany"] = str(cat.get("_company_mode")).is_empty()
	_report["savedCat"] = saved.get("cat", {})
	_report["restoredCat"] = cat.serialize()
	var inv: Dictionary = JSON.parse_string(JSON.stringify(app.inventory.serialize()))
	var expected_inv: Dictionary = saved.inventory.duplicate(true)
	var elapsed: float = float(inv.get("simulatedSeconds", 0.0)) - float(expected_inv.get("simulatedSeconds", 0.0))
	inv.erase("simulatedSeconds")
	expected_inv.erase("simulatedSeconds")
	_report["saveClockElapsedSec"] = elapsed
	_report.checks["inventoryClockContinued"] = elapsed >= 0.0 and elapsed < 4.0
	_report.checks["restoredInventory"] = inv == expected_inv
	_report.checks["restoredPlaced"] = JSON.parse_string(JSON.stringify(app.luminaires.serialize().items)) == saved.placedByWorld.get(app.current_world, [])
	_report.checks["residentFactsPreserved"] = app.residents.story.facts == saved.residentLife.story.facts
	_report["savedCups"] = _owned_cups()
	_report["restoredBike"] = app.worlds.town.bicycle.snapshot()
	var expected_bike: Dictionary = saved.get("worldStates", {}).get("town", {}).get("coastalBicycle", {})
	_report.checks["bikePosPreserved"] = expected_bike.is_empty() or Vector2(_report.restoredBike.xz[0], _report.restoredBike.xz[1]).distance_to(Vector2(expected_bike.xz[0], expected_bike.xz[1])) < 0.02


func _walk_points(points: Array, tolerance := 0.44) -> bool:
	for point in points:
		if FileAccess.file_exists(ABORT_PATH) or not await _go(point.x, point.y, tolerance):
			return false
	return true


func _cottage_exit() -> bool:
	if not await _walk_points([PORCH_EXIT[0]]):
		return false
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48, 3.68, -0.02))
		await _tap(KEY_E)
	return app.worlds.is_front_door_open() and await _walk_points(PORCH_EXIT.slice(1))


func _save_core() -> bool:
	await _tap_key(KEY_F5)
	return FileAccess.file_exists(app.session_path)


func _load_previous_slice() -> bool:
	_report["slotInput"] = "Unmodified F5 from the preceding development run"
	if not FileAccess.file_exists(app.session_path):
		return false
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	await _tap_key(KEY_F9)
	await _pause(0.6)
	cat = app.cat_companion
	boat = app.worlds.town.boat
	var pos := Vector3(saved.player.pos[0], saved.player.pos[1], saved.player.pos[2])
	_report["restoredStartOffsetM"] = pilot.global_position.distance_to(pos)
	return is_instance_valid(cat) and is_instance_valid(boat) and _report.restoredStartOffsetM < 0.65


func _collect(forage_id: String) -> bool:
	var target := _find_forage(forage_id)
	if target.is_empty():
		_report["missingForage"] = forage_id
		return false
	var iid: String = target.item_id
	var before: int = app.inventory.get_count(iid)
	await _aim(target.pos + Vector3.UP * 0.09)
	await _tap(KEY_E)
	var after: int = app.inventory.get_count(iid)
	_report["harvest_" + forage_id] = {"item": iid, "before": before, "after": after,
		"player": str(pilot.global_position), "resource": str(target.pos), "waterMode": pilot.water_mode}
	return after == before + 1 and app.inventory.collected_forage.has(forage_id)


func _shore() -> void:
	_report["start"] = str(pilot.global_position)
	var c: Dictionary = _report.checks
	c["walkedOutFromCottage"] = await _cottage_exit()
	if not c.walkedOutFromCottage:
		return
	c["reachedIntertidalOnFoot"] = await _walk_points([Vector2(-4.0, 6.5), Vector2(-2.0, 8.8)])
	c["shoreHarvest"] = c.reachedIntertidalOnFoot and await _collect("cove_conch_01")
	if c.shoreHarvest:
		await _snap("01-intertidal-harvest")
	c["nativeSave"] = await _save_core()


func _voyage() -> void:
	var c: Dictionary = _report.checks
	c["loadedShoreSave"] = await _load_previous_slice()
	if not c.loadedShoreSave:
		return
	c["walkedFromShoreToDock"] = await _walk_points([Vector2(-4.2, 6.4), Vector2(-4.9, 4.1)]) and await _walk_points(DOCK_APPROACH, 0.30)
	if not c.walkedFromShoreToDock:
		return
	var hull: int = boat.hull.get_instance_id()
	await _aim(Vector3(boat.anchor.x, 0.65, boat.anchor.z))
	await _tap(KEY_E)
	c["boarded"] = pilot.boat_riding
	if not c.boarded:
		return
	await _hold(KEY_W, 2.7)
	await _pause(0.65)
	c["sailedFromBerth"] = await _sail_to(Vector2(29.0, -23.8), 1.0) and await _sail_to(Vector2(52.0, 10.5), 1.2)
	if not c.sailedFromBerth:
		return
	await _pause(0.85)
	await _snap("02-boat-before-dive")
	await _tap(KEY_E)
	c["enteredWaterFromBoat"] = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM and not pilot.boat_riding
	await _hold(KEY_CTRL, 0.65)
	c["freeDived"] = pilot.water_mode == pilot.WaterMode.SUBMERGED
	var conch := _find_forage("reef_canyon_scallop_01")
	if not conch.is_empty() and c.freeDived:
		await _move_in_3d(pilot, cam, conch.pos + Vector3(0.85, 0.56, 0.0), 0.72, 14.0, false)
		c["freeDiveHarvest"] = await _collect("reef_canyon_scallop_01")
	else:
		c["freeDiveHarvest"] = false
	if c.freeDiveHarvest:
		await _snap("03-freedive-harvest")
	await _hold(KEY_SPACE, 2.3)
	c["surfaced"] = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0, 0))
	await _move_toward_xz(pilot, cam, gunwale, 0.40, 18.0, false)
	await _aim(Vector3(boat.anchor.x, 0.55, boat.anchor.z))
	await _tap(KEY_E)
	c["sameBoat"] = pilot.boat_riding and boat.hull.get_instance_id() == hull
	if not c.sameBoat:
		return
	c["sailedBack"] = await _sail_to(Vector2(32.3, -22.4), 1.25) and await _sail_to(Vector2(29.4, -23.8), 0.85)
	c["backInBerth"] = c.sailedBack and await _align(boat.berth_yaw, 12.0) and await _sail_to(Vector2(boat.berth.x + 0.75, boat.berth.z), 0.55, true)
	await _pause(0.9)
	await _tap(KEY_E)
	c["disembarkedOnDock"] = not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.LAND
	_report["boat"] = checks
	if c.disembarkedOnDock:
		c["nativeSave"] = await _save_core()


func _owned_cups() -> int:
	var found: int = app.inventory.get_count(CUP)
	for rec in app.luminaires.serialize().get("items", []):
		if rec.get("catalogItemId") == CUP and rec.get("ownedByPlayer") == true:
			found += 1
	return found


func _press_button(panel: Control, label_part: String) -> bool:
	await process_frame
	for candidate in panel.find_children("*", "Button", true, false):
		var button := candidate as Button
		if not button.is_visible_in_tree() or button.disabled or not button.text.contains(label_part):
			continue
		var point := button.get_global_rect().get_center()
		for pressed in [true, false]:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = pressed
			click.position = point
			click.global_position = point
			Input.parse_input_event(click)
			await process_frame
		await _pause(0.25)
		return true
	return false


func _ride_points(bike: Node3D, points: Array, tolerance: float, careful := false) -> bool:
	for point in points:
		var deadline := Time.get_ticks_msec() + 16000
		var offset: Vector2 = point - Vector2(bike.anchor.x, bike.anchor.z)
		while offset.length() > tolerance and Time.get_ticks_msec() < deadline and not FileAccess.file_exists(ABORT_PATH):
			var error: float = wrapf(atan2(offset.x, offset.y) - bike.yaw, -PI, PI)
			_steer(error)
			var slowing: bool = careful and (bike.speed > 1.15 or (absf(error) > 0.35 and bike.speed > 0.1))
			_key(KEY_SPACE, slowing)
			_key(KEY_W, not slowing and absf(error) < (0.35 if careful else 1.05))
			for _i in 2:
				await physics_frame
			offset = point - Vector2(bike.anchor.x, bike.anchor.z)
		if offset.length() > tolerance:
			_clear_drive()
			_key(KEY_SPACE, false)
			_report["bikeBlock"] = {"target": str(point), "actual": str(bike.anchor), "yaw": bike.yaw, "notice": bike.notice}
			return false
	_clear_drive()
	_key(KEY_SPACE, false)
	return true


func _mount_core_bike(bike: Node3D) -> bool:
	await _aim(bike.anchor + Vector3.UP * 0.72)
	await _tap(KEY_E)
	await _pause(0.15)
	return pilot.bike_riding


func _town() -> void:
	var c: Dictionary = _report.checks
	c["loadedPriorHarvest"] = await _load_previous_slice() and app.inventory.get_count("shell_conch") > 0
	if not c.loadedPriorHarvest:
		return
	var bike: Node3D = app.worlds.town.bicycle
	var home: Vector3 = bike.anchor
	var dock_to_yard := DOCK_APPROACH.duplicate()
	dock_to_yard.reverse()
	# Rejoin the same yard on foot from the actual F5 location, whether shore or dock.
	var path := dock_to_yard if pilot.global_position.z < -10.0 else [Vector2(-4.2, 6.4), Vector2(-4.9, 4.1)]
	c["walkedToBike"] = await _walk_points(path) and await _go(home.x - 1.1, home.z - 0.35, 0.52)
	c["mountedBike"] = c.walkedToBike and await _mount_core_bike(bike)
	if not c.mountedBike:
		return
	var stream: Node = app.worlds.reef_water.g20_stream
	var tile_loads: int = stream.loads
	var start_distance: float = bike.total_distance_ridden
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	var initial_drive := await _ride_points(bike, G29Route.COTTAGE_DRIVE_OUT, 1.45)
	var sample_task_started := false
	if initial_drive and not "--core-skip-bike-window" in OS.get_cmdline_user_args():
		_sample_riding(bike, tile_loads)
		sample_task_started = true
	c["rodeToSaltwind"] = initial_drive and await _ride_points(bike, G29Route.SALTWIND_COMMUTE_XZ, 1.65)
	await _hold(KEY_SPACE, 1.6)
	var at_town: Vector3 = bike.anchor
	_report["bikeOutbound"] = {"distanceM": bike.total_distance_ridden - start_distance, "parked": str(at_town), "id": bike.ID}
	await _tap(KEY_E)
	c["parkedTown"] = not pilot.bike_riding and pilot.water_mode == pilot.WaterMode.LAND
	if sample_task_started:
		while not _report.has("perfs"):
			await process_frame
	process_frame.disconnect(_on_sample_frame_s2a)
	if not c.rodeToSaltwind or not c.parkedTown:
		return
	await _aim(at_town + Vector3.UP * 0.5)
	await _snap("04-saltwind-arrival")
	await _shop_and_story()
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	c["townCheckpoint"] = await _save_core()
	var return_lane := [Vector2(-28.4, -209.6), Vector2(-29.6, -201.0), Vector2(-30.5, -193.1),
		Vector2(at_town.x, at_town.z - 1.30)]
	c["returnedToSameBike"] = await _walk_points(return_lane, 0.7) and await _mount_core_bike(bike)
	if not c.returnedToSameBike:
		return
	var back := G29Route.SALTWIND_COMMUTE_XZ.duplicate()
	back.reverse()
	# Brake at the road junction before the tight turn into the cottage drive.
	# The first run overshot the junction into the downhill shoulder.
	back.pop_back()
	var reached_junction := await _ride_points(bike, back, 1.65)
	await _hold(KEY_SPACE, 1.6)
	var junction_turn := [Vector2(4.55, -8.30), Vector2(3.55, -6.55), Vector2(3.45, -5.7)]
	var home_drive := [Vector2(2.55, 1.45), Vector2(-0.6, 3.65), Vector2(home.x, home.z)]
	c["rodeBackHome"] = reached_junction and await _ride_points(bike, junction_turn, 0.40, true) and await _ride_points(bike, home_drive, 1.25)
	await _hold(KEY_SPACE, 1.6)
	_report["bikeRoundTripM"] = bike.total_distance_ridden - start_distance
	await _tap(KEY_E)
	c["parkedAtHome"] = not pilot.bike_riding and bike.anchor.distance_to(home) < 3.5
	if c.parkedAtHome:
		await _place_at_home()


func _sample_riding(bike: Node3D, starting_loads: int) -> void:
	var distance: float = bike.total_distance_ridden
	var time_start := Time.get_ticks_msec()
	var frame_data := await _sample_window_s2a("core-bicycle-dynamic", 30.0)
	var stream: Node = app.worlds.reef_water.g20_stream
	frame_data["distanceM"] = bike.total_distance_ridden - distance
	frame_data["chunkLoadsDelta"] = stream.loads - starting_loads
	frame_data["wallSec"] = (Time.get_ticks_msec() - time_start) / 1000.0
	frame_data["framesMs"] = _frame_ms_buf.duplicate()
	_report["perfs"] = frame_data
	_report.checks["bikePerfPass"] = frame_data.seconds >= 29.0 and not frame_data.abortedInWindow and frame_data.distanceM >= 30.0 and frame_data.avgFps >= 45.0 and frame_data.frameMs.p95 <= 33.3


func _open_grocery(town: Node3D) -> bool:
	var door: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 1.17, 2.4))
	var porch: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 0.0, 3.55))
	var front: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 0.0, 4.65))
	var pts := [TownAccess.HISTORICAL_STOP, Vector2(front.x, front.z), Vector2(porch.x, porch.z)]
	if not await _walk_points(pts, 0.25):
		return false
	if not app.worlds.get_doors_state_dict().get("grocery_harbor.door.-2.40.2.40", false):
		await _aim(door)
		await _tap(KEY_E)
	var inside: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 0.0, 1.43))
	return await _go(inside.x, inside.z, 0.28)


func _resident(resident_id: String) -> bool:
	var actor: Node3D = app.residents.actors.get(resident_id)
	if not is_instance_valid(actor):
		return false
	await _aim(actor.global_position + Vector3.UP * 1.30)
	await _tap(KEY_E)
	return str(app.residents.active_id) == resident_id


func _shop_and_story() -> void:
	var c: Dictionary = _report.checks
	var town: Node3D = app.worlds.town
	var cafe_apron: Vector3 = town.local_to_world(TownAccess.CAFE, Vector3(2.4, 0.0, 4.64))
	var cafe_porch: Vector3 = town.local_to_world(TownAccess.CAFE, Vector3(2.4, 0.0, 3.55))
	c["reachedCafe"] = await _walk_points([
		Vector2(-29.8, -197.6), Vector2(-29.8, -207.0), Vector2(-30.6, -213.6),
		Vector2(cafe_apron.x, cafe_apron.z), Vector2(cafe_porch.x, cafe_porch.z)], 0.45)
	if c.reachedCafe and await _resident("cafe_keeper"):
		var ui: Control = app.life_ui.dialogue_panel
		c["optionalCafeStoryOpening"] = await _press_button(ui, "这条街通到哪儿") and app.residents.active_node == "cafe_street"
		c["optionalCafeStoryClose"] = await _press_button(ui, "知道了") and not app.life_ui.any_panel_open()
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	c["walkedToGroceryLane"] = await _walk_points([Vector2(cafe_apron.x, cafe_apron.z), Vector2(-30.6, -213.6), TownAccess.GROCERY_TIE]) if c.reachedCafe else await _walk_points([Vector2(-29.8, -207.0), TownAccess.GROCERY_TIE])
	c["enteredGrocery"] = c.walkedToGroceryLane and await _open_grocery(town)
	if not c.enteredGrocery:
		return
	c["talkedToShopkeeper"] = await _resident("grocery_keeper")
	if not c.talkedToShopkeeper:
		return
	var wallet: int = app.inventory.get_total_shell_value()
	var resources_before: Dictionary = app.inventory.stacks.duplicate()
	var cups: int = _owned_cups()
	var ui: Control = app.life_ui.dialogue_panel
	if c.get("optionalCafeStoryOpening", false):
		c["neighborStoryPayoff"] = await _press_button(ui, "避风的地方") and app.residents.active_node == "grocery_neighbors"
		c["neighborStoryGrantsNoItem"] = await _press_button(ui, "回头也去坐坐") and _owned_cups() == cups
		await _capture_mouse()
		await _resident("grocery_keeper")
	c["cancelledWithoutCost"] = await _press_button(ui, "今天先不换") and wallet == app.inventory.get_total_shell_value()
	await _capture_mouse()
	await _resident("grocery_keeper")
	c["openedExchange"] = await _press_button(ui, "看看兑换清单") and app.life_ui.shop_panel.visible
	if c.openedExchange:
		await _snap("05-grocery-exchange")
		c["paidAndReceivedCup"] = await _press_button(app.life_ui.shop_panel, "兑换 (2值)") and app.inventory.get_total_shell_value() == wallet - 2 and _owned_cups() == cups + 1
	_report["trade"] = {"shellValueBefore": wallet, "shellValueAfter": app.inventory.get_total_shell_value(), "cupsBefore": cups, "cupsAfter": _owned_cups(),
		"inventoryBefore": resources_before, "inventoryAfter": app.inventory.stacks.duplicate()}
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	var porch: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 0.0, 3.55))
	var front: Vector3 = town.local_to_world(TownAccess.GROCERY, Vector3(-2.4, 0.0, 4.65))
	c["exitedGrocery"] = await _walk_points([Vector2(porch.x, porch.z), Vector2(front.x, front.z), TownAccess.HISTORICAL_STOP, TownAccess.GROCERY_TIE])


func _place_at_home() -> void:
	var c: Dictionary = _report.checks
	c["walkedBackInside"] = await _walk_points([Vector2(-6.61, 4.05), Vector2(-6.52, 2.6), Vector2(-6.49, -1.15), Vector2(-5.65, -2.02)])
	if not c.walkedBackInside:
		return
	await _place_cup()


func _placement() -> void:
	var c: Dictionary = _report.checks
	c["loadedActualExchange"] = await _load_previous_slice() and app.inventory.get_count(CUP) == 1
	if not c.loadedActualExchange:
		return
	c["playerAtCottage"] = app.worlds.town.building_at(pilot.global_position) == "cottage"
	if c.playerAtCottage:
		# Walk around the armchair before aiming down. From the doorway its
		# collider intercepts the dining-table aim, even though the table is visible.
		c["approachedDiningTable"] = await _walk_points([Vector2(-5.12, -2.75), Vector2(-5.42, -3.68)], 0.35)
		if not c.approachedDiningTable:
			return
		await _place_cup()
		if c.get("ownershipConservedOnPlacement", false) and await _go(-7.15, -1.85):
			c["filledWaterAfterTradeAndPlacement"] = await _fill("water")
			c["resavedWithPlacementAndBowl"] = await _save_core()


func _place_cup() -> void:
	var c: Dictionary = _report.checks
	await _tap_key(KEY_I)
	c["selectedCup"] = await _press_button(app.life_ui.inv_panel, "选择摆放") and app.active_place_item_id == CUP
	if c.selectedCup:
		await _capture_mouse()
		c["ownershipConservedOnPlacement"] = await _cup_on_table()
		if c.ownershipConservedOnPlacement:
			await _snap("06-home-cup-LOCAL-ONLY")
			await _tap_key(KEY_Z)
			c["reclaimPreservesOwnership"] = _owned_cups() == 1 and app.inventory.get_count(CUP) == 1
			if c.reclaimPreservesOwnership:
				await _tap_key(KEY_I)
				await _press_button(app.life_ui.inv_panel, "选择摆放")
				await _capture_mouse()
				c["replacedWithoutDuplication"] = await _cup_on_table()
	c["nativeSave"] = await _save_core()


func _cup_on_table() -> bool:
	for at in [Vector3(-5.92, 3.48, -4.53), Vector3(-6.25, 3.48, -4.61), Vector3(-3.60, 3.10, -3.85)]:
		await _aim(at)
		var ray: Dictionary = pilot.get_aim_ray()
		var place: Dictionary = app.luminaires.validate_placement(app.get_world_3d().direct_space_state,
			ray.origin, ray.dir, "shared_cove_stoneware")
		if not place.get("valid", false):
			if not _report.has("placementRejectedAims"):
				_report["placementRejectedAims"] = []
			var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
			var collision := space.intersect_ray(PhysicsRayQueryParameters3D.create(ray.origin, ray.origin + ray.dir * 4.2, 11))
			var hit = collision.get("collider")
			_report.placementRejectedAims.append({"aim": str(at), "reason": place.get("reason", ""),
				"hit": str(hit.name) if is_instance_valid(hit) else "", "at": str(collision.get("position", Vector3.ZERO))})
			continue
		_report["placementSurface"] = place.get("surfaceType")
		_report["placementAt"] = [place.at.x, place.at.y, place.at.z]
		await _tap_key(KEY_E)
		if _owned_cups() != 1 or app.inventory.get_count(CUP) != 0:
			return false
		await _aim(place.at + Vector3.UP * 0.035)
		return true
	return false


func _rain() -> void:
	var c: Dictionary = _report.checks
	c["satOnSofa"] = await _go(-3.68, -2.68)
	if not c.satOnSofa:
		return
	await _tap(KEY_C)
	c["satOnSofa"] = pilot.is_seated
	var visits: int = cat.get("_company_visits")
	var starts: int = cat.get("_company_starts")
	c["rainNight"] = app.lighting.current_weather == "night"
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	var perf := await _sample_window_s2a("core-rain-night", 30.0)
	process_frame.disconnect(_on_sample_frame_s2a)
	perf["framesMs"] = _frame_ms_buf.duplicate()
	perf["companyStarts"] = cat.get("_company_starts") - starts
	perf["companyVisits"] = cat.get("_company_visits") - visits
	perf["catStats"] = cat.stats
	_report["perfs"] = perf
	c["rainPerfPass"] = perf.seconds >= 29.0 and not perf.abortedInWindow and perf.avgFps >= 45.0 and perf.frameMs.p95 <= 23.012
	var after_sample_deadline := Time.get_ticks_msec() + 35000
	while not cat.get("_company_waiting") and Time.get_ticks_msec() < after_sample_deadline and not FileAccess.file_exists(ABORT_PATH):
		await _pause(0.20)
	c["settledBesideSofa"] = cat.get("_company_waiting") and str(cat.get("_company_mode")) == "seat" and cat.state == "sit"
	if c.settledBesideSofa:
		await _aim(cat.pet_focus())
		var pets: int = cat.stats.petAccepted
		await _tap_key(KEY_B)
		c["petAfterSettling"] = cat.stats.petAccepted == pets + 1
		await _tap_key(KEY_C)
		c["stoodSafely"] = not pilot.is_seated and str(cat.get("_company_mode")).is_empty()
	_report["catAfterSample"] = {"state": cat.state, "anchor": cat.last_anchor_id, "pets": cat.stats.petAccepted,
		"visits": cat.get("_company_visits"), "note": app.life_ui.toast_label.text}


func _rollback() -> void:
	_report.checks["g30StillPresent"] = cat.g30_enabled and cat.get_animation_list_names().size() == 51
	_report.checks["coreBowlFieldAbsent"] = not cat.serialize().has("bowlPortions")
	_report.checks["coreBowlInteractionAbsent"] = app.worlds.core_cat_bowls.is_empty()
	_report.checks["cottageExitAvailable"] = await _cottage_exit()


func _company() -> void:
	var c: Dictionary = _report.checks
	var started := Time.get_ticks_msec()
	while not cat.get("_company_waiting") and Time.get_ticks_msec() - started < 22000 and not FileAccess.file_exists(ABORT_PATH):
		await _pause(0.20)
	c["standingInvitation"] = cat.get("_company_waiting") and str(cat.get("_company_mode")) == "standing" and cat.state == "sit"
	if c.standingInvitation:
		_report["softCalls"] = cat.stats.chirpsPlayed
		var exits: int = cat.get("_company_exits")
		# Walk away from the invitation, then sit by the window-side end of the sofa.
		c["canIgnoreInvitation"] = await _go(-6.60, -1.18) and int(cat.get("_company_exits")) > exits
	c["reachedSofa"] = await _go(-3.68, -2.68)
	if not c.reachedSofa:
		return
	await _tap_key(KEY_C)
	c["satOnSofa"] = str(pilot.active_seat.get("id", "")) == "living_sofa"
	var deadline := Time.get_ticks_msec() + 100000
	while not cat.get("_company_waiting") and Time.get_ticks_msec() < deadline and not FileAccess.file_exists(ABORT_PATH):
		await _pause(0.20)
	c["settledBesideSofa"] = cat.get("_company_waiting") and str(cat.get("_company_mode")) == "seat" and cat.state == "sit"
	if c.settledBesideSofa:
		_report["catSeatedAnchor"] = cat.last_anchor_id
		await _aim(cat.pet_focus())
		var pets: int = cat.stats.petAccepted
		await _tap_key(KEY_B)
		c["petAfterSettling"] = cat.stats.petAccepted == pets + 1
		_report["petResponse"] = app.life_ui.toast_label.text
		await _tap_key(KEY_C)
		c["stoodSafely"] = not pilot.is_seated and str(cat.get("_company_mode")).is_empty()
	_report["catTraceSummary"] = cat.stats
