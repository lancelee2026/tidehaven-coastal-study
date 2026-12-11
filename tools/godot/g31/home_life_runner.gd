extends "../perf_thermal_01/runner.gd"
## G31 developer checks. Startup, phase markers and frame sampling reuse
## PERF-THERMAL-01 strict supervision. This runner writes only to its /tmp slot.

const CHAIR := "g31_oak_chair"
const BOOK := "g31_tide_book"
const TEA := "g31_lemon_tea"
const SCRATCH := "g31_scratch_board"
const TOY := "g31_cat_toy"
const TABLE := "g31_side_table"
var travel_fixtures: Array = []
var dynamic_distance := 0.0
var dynamic_points := 0
var dynamic_until := 0

func _run() -> void:
	_thermal_dir = OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	if not _thermal_dir.begins_with("/tmp/"):
		printerr("G31_STRICT_RUN_DIRECTORY_REQUIRED")
		quit(2)
		return
	_mode = _arg("--g31-check", "contract")
	_thermal_scene = "g31_home"
	_set_marker("cold_start")
	var clock := Timer.new()
	clock.wait_time = .25
	clock.timeout.connect(_check_abort)
	root.add_child(clock)
	clock.start()
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null or change_scene_to_packed(scene) != OK:
		printerr("G31_MAIN_SCENE_CANNOT_LOAD")
		quit(2)
		return
	await scene_changed
	app = current_scene
	if app == null or app.get("player") == null:
		app = null
		_data = {"manifestErrors": ["G31_SCENE_DID_NOT_INITIALIZE"], "windows": [], "checks": checks}
		await _finish_thermal(2)
		return
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	boat = app.worlds.town.boat if app.worlds.town != null else null
	for i in 24:
		await process_frame
	var manifest := _make_manifest()
	var source := _arg("--g31-source", "")
	manifest["productionSourceSha"] = source
	manifest["candidateOn"] = app.home_life != null
	manifest["sessionIsIsolated"] = app.session_path == _thermal_dir.path_join("slot.json")
	manifest["world"] = app.current_world
	var errors := _runtime_errors(manifest)
	_data = {"manifest": manifest, "manifestErrors": errors, "windows": [], "checks": checks,
		"fixtureRelocations": travel_fixtures, "mode": _mode, "scene": _thermal_scene}
	if not errors.is_empty():
		await _finish_thermal(2)
		return
	_set_marker("setup")
	await _pause(5.5)
	if not _awaited_good_host():
		_data.manifestErrors.append("HOST_NOT_READY_OR_PID_MISMATCH")
		await _finish_thermal(2)
		return
	_expected_telemetry = true
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	match _mode:
		"contract": await _contracts()
		"route": await _route()
		"furnish": await _furnish_from_trade_slot()
		"restore": await _restore_home()
		"rollback": await _rollback_home()
		"old": await _restore_old()
		"perf": await _perf_home()
		"cat": await _observe_home_cat()
		"cat_clear": await _observe_clear_scratch_approach()
		"yard": await _porch_planter_and_transport()
		"yard_garden": await _porch_planter_and_transport(true)
		_: checks.unknownMode = false
	await _finish_thermal(3 if not _stop.is_empty() else (1 if checks.values().has(false) else 0))

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := _validate_runtime_manifest_or_fail(m)
	var lines: Array = []
	var clean := OS.execute("/usr/bin/git", ["-C", ProjectSettings.globalize_path("res://.."), "diff", "--quiet",
		m.productionSourceSha, "--", "godot/"], lines) == 0
	if m.productionSourceSha.length() != 40 or not clean or m.sourceSha.length() != 40:
		errors.append("FIXED_PRODUCTION_SOURCE_MISMATCH")
	if m.world != "town" or m.driver != "metal" or m.method != "forward_plus" or "M4" not in m.adapter:
		errors.append("WORLD_OR_RENDERER_MISMATCH")
	if m.window != [1920, 1080] or absf(m.scale - .77) > .01 or m.scalingMode != Viewport.SCALING_3D_MODE_FSR2 		or m.cap != 60 or m.vsync != DisplayServer.VSYNC_ENABLED or m.quality != "medium":
		errors.append("DISPLAY_PROFILE_MISMATCH")
	if not m.core or not m.bike or m.catClips != 51 or m.bowls != 2 or not m.worldIdentity.oceanS2bPresent 		or not m.worldIdentity.a03NodePresent or not m.sessionIsIsolated or m.candidateOn != (_mode != "rollback"):
		errors.append("FULL_STACK_OR_SLOT_MISMATCH")
	return errors

func _load_slot() -> Dictionary:
	var path: String = app.session_path
	if not FileAccess.file_exists(path):
		return {}
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	_data["inputSlotSha256"] = FileAccess.get_sha256(path)
	await _tap(KEY_F9)
	await _pause(.7)
	cat = app.cat_companion
	return saved

func _fixture_at(x: float, z: float, label: String) -> void:
	var at := Vector3(x, app.worlds.town.supported_height(x, z) + .02, z)
	travel_fixtures.append({"label": label, "position": [at.x, at.y, at.z]})
	pilot.place_at_look(at + Vector3.UP * pilot.eye_height, at + Vector3(0, pilot.eye_height, -2), pilot.eye_height)
	await _pause(.45)

func _click_offer(iid: String) -> bool:
	for child in app.life_ui.shop_offers_box.find_children("*", "Button", true, false):
		var btn := child as Button
		if btn.get_meta("offer_id", "") == "offer_" + iid:
			var scroll := app.life_ui.shop_offers_box.get_parent() as ScrollContainer
			scroll.ensure_control_visible(btn)
			await process_frame
			return await _press_button(btn.get_parent(), btn.text)
	return false

func _inventory_button(iid: String, action: String) -> bool:
	await _tap(KEY_I)
	await process_frame
	var caption: String = app.inventory.get_def(iid).get("name", "")
	for row in app.life_ui.inv_items_box.get_children():
		if row is HBoxContainer and row.get_child(0).text.begins_with(caption + " ×"):
			app.life_ui.inv_items_scroll.ensure_control_visible(row)
			await process_frame
			return await _press_button(row, action)
	return false

func _route() -> void:
	_set_marker("route_f9")
	var saved := await _load_slot()
	checks.actualCoreF9 = not saved.is_empty() and app.inventory.get_total_shell_value() == 3 and saved.get("homeLife") == null
	if not checks.actualCoreF9:
		return
	await _fixture_at(-5.1, 4.4, "CORE dock to start of short shoreline collection")
	var collected: Array = []
	for id in ["cove_scallop_01", "cove_scallop_03", "cove_conch_03", "cove_glass_04", "cove_glass_01"]:
		var resource: Dictionary = _find_forage(id)
		if resource.is_empty():
			continue
		var p: Vector3 = resource.pos
		var ok := await _go(p.x, p.z - .85, .29) and await _collect(id)
		collected.append({"node": id, "pickup": ok})
		if app.inventory.get_total_shell_value() >= 8:
			break
	_data["harvest"] = collected
	checks.harvestFunded = app.inventory.get_total_shell_value() >= 8
	if not checks.harvestFunded:
		return
	_set_marker("route_trade")
	await _fixture_at(TownAccess.GROCERY_TIE.x, TownAccess.GROCERY_TIE.y, "shorten established road trip to market lane")
	checks.groceryDoor = await _open_grocery(app.worlds.town)
	checks.groceryDialogue = checks.groceryDoor and await _resident("grocery_keeper")
	checks.shopOpened = checks.groceryDialogue and await _press_button(app.life_ui.dialogue_panel, "看看兑换清单")
	if not checks.shopOpened:
		return
	checks.twelveOffers = app.life_ui.shop_offers_box.get_child_count() == 12
	var trades: Array = []
	for iid in [CHAIR, SCRATCH, BOOK, TEA, TOY]:
		var before: int = app.inventory.get_total_shell_value()
		var owned: int = app.inventory.get_count(iid)
		var clicked := await _click_offer(iid)
		var after: int = app.inventory.get_total_shell_value()
		var granted: int = app.inventory.get_count(iid) - owned
		var cost: int = app.inventory.get_def(iid).shellValue
		trades.append({"item": iid, "before": before, "after": after, "granted": granted})
		checks["trade_" + iid] = clicked and granted == 1 and before - after == cost
	_data["trades"] = trades
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	await _tap(KEY_F5)
	checks.tradeCheckpointF5 = FileAccess.get_sha256(app.session_path) != _data.inputSlotSha256
	if checks.tradeCheckpointF5:
		_data["tradeSlotSha256"] = FileAccess.get_sha256(app.session_path)
	_write_report()
	await _furnish()

func _furnish_from_trade_slot() -> void:
	await _load_slot()
	checks.actualTradeF9 = app.inventory.get_count(CHAIR) == 1 and app.inventory.get_count(TOY) == 1 and app.inventory.get_count(TEA) == 1
	if checks.actualTradeF9:
		await _furnish()

func _furnish() -> void:
	_set_marker("route_home")
	await _fixture_at(-6.55, 4.00, "shorten established return from market to cottage path")
	checks.walkedOntoPorch = await _go(-6.55, 2.71, .20)
	if not checks.walkedOntoPorch:
		return
	if not app.worlds.is_front_door_open():
		await _go(-6.48, .7, .21)
		await _aim(Vector3(-6.48, 3.68, -.02))
		await _tap(KEY_E)
	checks.enteredHome = await _walk_points([Vector2(-6.48, .62), Vector2(-6.48, -1.08), Vector2(-5.57, -1.29)], .27)
	if not checks.enteredHome:
		return
	var chair := await _place_via_input(CHAIR, [], 2)
	checks.placedChair = not chair.is_empty()
	if not checks.placedChair:
		return
	checks.cancelPreserves = await _cancel_or_move(chair, false)
	checks.movedChair = await _cancel_or_move(chair, true)
	await _aim(chair.root.global_position + Vector3.UP * .43)
	await _tap(KEY_Z)
	checks.reclaimedChair = not app.luminaires.by_id.has(chair.id) and app.inventory.get_count(CHAIR) == 1
	var repl := await _place_via_input(CHAIR, [], 2)
	checks.replacedSameChair = not repl.is_empty() and repl.id == chair.id
	if checks.replacedSameChair:
		await _approach_seat(repl)
	checks.satInNewChair = not repl.is_empty() and pilot.active_seat.get("id") == repl.id
	if checks.satInNewChair:
		checks.readBook = await _inventory_button(BOOK, "阅读") and app.life_ui.is_dialogue_open()
		if app.life_ui.is_dialogue_open():
			await _tap(KEY_ESCAPE)
		checks.readRestoresMouseAndSeat = pilot.is_seated and pilot.mouse_captured
		var before: int = app.inventory.get_count(TEA)
		checks.cancelledDrink = await _inventory_button(TEA, "饮用") and await _press_button(app.life_ui.dialogue_panel, "留着以后喝") \
		and app.inventory.get_count(TEA) == before
		checks.drinkOnce = await _inventory_button(TEA, "饮用") and await _press_button(app.life_ui.dialogue_panel, "喝一杯") \
		and app.inventory.get_count(TEA) == before - 1
		await _tap(KEY_C)
		checks.stoodSafely = not pilot.is_seated
		_data["chairExit"] = {"toast": app.life_ui.toast_label.text, "playerPosition": str(pilot.global_position),
			"blockedByPanel": app.life_ui.any_panel_open(), "waterMode": pilot.water_mode}
	await _capture_mouse()
	var scratch := await _place_via_input(SCRATCH, [Vector3(-5.42, 2.68, -.68), Vector3(-5.57, 2.68, -.58), Vector3(-4.85, 2.68, -1.52)], 0)
	var toy := await _place_via_input(TOY, [Vector3(-5.8, 2.68, -1.89), Vector3(-5.2, 2.68, -2.38), Vector3(-4.82, 2.68, -.87)], 0)
	checks.placedScratchAndToy = not scratch.is_empty() and not toy.is_empty()
	if not toy.is_empty():
		await _aim(toy.root.global_position + Vector3.UP * .038)
		await _tap(KEY_E)
		_data["toyPrompt"] = app.life_ui.toast_label.text
	await _tap(KEY_F5)
	checks.nativeF5 = FileAccess.file_exists(app.session_path) and FileAccess.get_sha256(app.session_path) != _data.inputSlotSha256
	if checks.nativeF5:
		_data["outputSlotSha256"] = FileAccess.get_sha256(app.session_path)
	_data["placement"] = _g31_items()
	_write_report()
	if not scratch.is_empty():
		_set_marker("observe_cat")
		var deadline := Time.get_ticks_msec() + 26000
		while Time.get_ticks_msec() < deadline and _stop.is_empty():
			var target_id: String = str(cat.target_anchor.get("homeItem", ""))
			if target_id == scratch.id and cat.get("_living_action") == "scratch":
				_data["autonomousScratch"] = {"instanceId": target_id, "catState": cat.state, "action": cat.get("_living_action")}
			if _data.has("autonomousScratch") and int(cat.stats.get("homeToyVisits", 0)) > 0:
				break
			await _pause(.25)
	_data["catActions"] = cat.stats.duplicate(true)
	_write_report()

func _place_via_input(iid: String, points: Array, quarter_turns: int) -> Dictionary:
	if not await _inventory_button(iid, "选择摆放"):
		return {}
	await _capture_mouse()
	for i in quarter_turns:
		await _tap(KEY_Q)
	var aid: String = app.inventory.get_def(iid).assetId
	var attempts: Array = []
	var candidates := points + _scan_fit(aid)
	for point in candidates:
		await _aim(point)
		var ray: Dictionary = pilot.get_aim_ray()
		var fit: Dictionary = app.home_life.preview(ray, aid)
		attempts.append({"target": str(point), "fit": str(fit)})
		if not fit.valid:
			continue
		await _tap(KEY_E)
		var id: String = app.selected_lum_id
		var rec: Dictionary = app.luminaires.by_id.get(id, {})
		if not rec.is_empty() and rec.get("catalogItemId") == iid and app.active_place_item_id == "":
			_data["lastPlacement_" + iid] = attempts
			return rec
	_data["lastPlacement_" + iid] = attempts
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	return {}

func _scan_fit(aid: String, uid: String = "") -> Array:
	# Probe line of sight and real support from the actual camera before aiming.
	# This changes neither inventory, pose, edit state nor physics.
	var eye: Vector3 = cam.global_position
	var candidates: Array = []
	for x in range(-79, -34, 2):
		for z in range(-35, 5, 2):
			var point := Vector3(x * .1, 2.68, z * .1)
			var offset := point - eye
			if offset.length() > 3.5 or Vector2(offset.x, offset.z).length() < .7:
				continue
			if not uid.is_empty() and point.distance_to(app.luminaires.by_id[uid].root.global_position) < .35:
				continue
			var fit: Dictionary = app.home_life.preview({"origin": eye, "dir": offset.normalized()}, aid, uid)
			if fit.valid and fit.at.distance_to(point) <= .1:
				candidates.append(point)
	candidates.sort_custom(func(a: Vector3, b: Vector3): return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	return candidates.slice(0, 10)

func _cancel_or_move(rec: Dictionary, commit: bool) -> bool:
	var old: Transform3D = rec.root.transform
	await _aim(rec.root.global_position + Vector3.UP * .37)
	await _tap(KEY_G)
	if app.home_life.moving_id != rec.id:
		return false
	await _tap(KEY_Q)
	if not commit:
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
		return app.home_life.moving_id == "" and rec.root.transform.is_equal_approx(old) and not pilot.preview_mesh.visible
	for point in _scan_fit(rec.assetId, rec.id):
		await _aim(point)
		var valid: Dictionary = app.home_life.preview(pilot.get_aim_ray(), rec.assetId, rec.id)
		if valid.valid:
			await _tap(KEY_E)
			return not rec.root.transform.is_equal_approx(old) and app.home_life.moving_id == "" and app.home_life.seats.has(rec.id)
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	return false

func _approach_seat(rec: Dictionary) -> void:
	var seat: Dictionary = app.home_life.seats.get(rec.id, {})
	if seat.is_empty():
		return
	var stand := Vector3(seat.standPos[0], seat.standPos[1], seat.standPos[2])
	await _home_walk_to(Vector2(stand.x, stand.z), .28, 4.0)
	await _aim(rec.root.global_position + Vector3.UP * .38)
	await _tap(KEY_C)

func _g31_items() -> Array:
	return app.luminaires.serialize().items.filter(func(row): return str(row.catalogItemId).begins_with("g31_"))

func _restore_home() -> void:
	var saved := await _load_slot()
	if saved.get("homeLife") != "g31":
		checks.g31Slot = false
		return
	var loaded: Array = _g31_items()
	var original: Array = saved.placedByWorld.town.filter(func(row): return str(row.catalogItemId).begins_with("g31_"))
	checks.restoreItems = not original.is_empty() and loaded.size() == original.size()
	for row in original:
		var match_row: Dictionary = {}
		for actual in loaded:
			if actual.instanceId == row.instanceId:
				match_row = actual
		checks["pose_" + row.catalogItemId] = not match_row.is_empty() and JSON.stringify(match_row.at) == JSON.stringify(row.at) \
		and absf(match_row.yaw - row.yaw) < .001 and match_row.enabled == row.enabled and match_row.ownedByPlayer == row.ownedByPlayer
	checks.consumableCountAndHistory = int(saved.inventory.stats.get("homeDrinksUsed", 0)) == int(app.inventory.stats.homeDrinksUsed) \
		and app.inventory.get_count(TEA) == int(saved.inventory.stacks.get(TEA, 0))
	checks.coreBowlData = JSON.stringify(saved.cat.get("bowlPortions", {})) == JSON.stringify(cat.serialize().get("bowlPortions", {}))
	var expected_residents: Dictionary = saved.residentLife
	var actual_residents: Dictionary = app.residents.serialize()
	var expected_story: Dictionary = expected_residents.story
	var actual_story: Dictionary = actual_residents.story
	var missing_facts: Array = expected_story.facts.keys().filter(func(fact): return not actual_story.facts.get(fact, false))
	checks.residentFacts = missing_facts.is_empty() and actual_story.intro == expected_story.intro \
		and actual_story.chapter >= expected_story.chapter and actual_story.endingSeen == expected_story.endingSeen \
		and actual_residents.relationships == expected_residents.relationships and actual_residents.quests == expected_residents.quests
	_data["residentAudit"] = {"missingFacts": missing_facts, "priorChapter": expected_story.chapter, "currentChapter": actual_story.chapter,
		"sameRelationships": actual_residents.relationships == expected_residents.relationships, "sameQuests": actual_residents.quests == expected_residents.quests}
	checks.transport = is_instance_valid(boat) and app.worlds.town.bicycle != null
	for chair in loaded:
		if chair.catalogItemId == CHAIR:
			await _capture_mouse()
			var rec: Dictionary = app.luminaires.by_id[chair.instanceId]
			await _approach_seat(rec)
			if not pilot.is_seated:
				# The restored cat can briefly stand at the chair's exit.
				# Wait through normal autonomous motion with the original pose intact.
				await _pause(6.0)
				await _aim(rec.root.global_position + Vector3.UP * .38)
				await _tap(KEY_C)
			_data["restoredChairSeat"] = {"activeSeat": pilot.active_seat.get("id", ""),
				"playerPosition": str(pilot.global_position), "catPosition": str(cat.global_position),
				"toast": app.life_ui.toast_label.text}
			checks.satAfterF9 = pilot.active_seat.get("id") == chair.instanceId
			if checks.satAfterF9:
				await _tap(KEY_C)
				checks.stoodAfterF9 = not pilot.is_seated
			break

func _rollback_home() -> void:
	var saved := await _load_slot()
	var path: String = app.session_path
	var file_sha := FileAccess.get_sha256(path)
	checks.rejectedF9 = saved.get("homeLife") == "g31" and app.life_ui.toast_label.text.contains("开启小屋家装候选")
	await _tap(KEY_F5)
	checks.rejectedF5AndUnchanged = app.life_ui.toast_label.text.contains("原档保留") and file_sha == FileAccess.get_sha256(path)
	checks.legacyOffers = app.inventory.grocery_offers.size() == 5 and not app.inventory.items_def.has(CHAIR)
	_data["outputSlotSha256"] = FileAccess.get_sha256(path)

func _restore_old() -> void:
	var saved := await _load_slot()
	if saved.is_empty():
		checks.oldF9 = false
		return
	var stacks: Dictionary = saved.get("inventory", {}).get("stacks", {})
	var same_counts: bool = stacks.size() == app.inventory.stacks.size() and stacks.keys().all(
		func(id): return int(stacks[id]) == app.inventory.get_count(id))
	var expected := Vector3(saved.player.pos[0], saved.player.pos[1], saved.player.pos[2])
	var offset: float = pilot.global_position.distance_to(expected)
	checks.oldF9 = saved.get("homeLife") == null and saved.world == app.current_world and same_counts and offset < .7
	checks.coreState = is_instance_valid(cat) and is_instance_valid(boat) and app.worlds.town.bicycle != null
	var before_items: Array = saved.get("placedByWorld", {}).get(saved.world, [])
	checks.oldPlacements = before_items.all(func(row): return app.luminaires.by_id.has(row.instanceId))
	checks.oldBowlState = cat.serialize().get("bowlPortions", {}) == saved.get("cat", {}).get("bowlPortions", cat.bowl_portions)
	_data["oldPlayerOffsetM"] = offset
	_data["oldPlacedCount"] = app.luminaires.entries.size()
	_data["legacyInventoryCountsMatch"] = same_counts

func _contracts() -> void:
	var inv = app.inventory
	var sys = app.luminaires
	checks.twelveOffers = inv.grocery_offers.size() == 12
	var footprint_rows: Array = []
	for iid in [CHAIR, TABLE, BOOK, SCRATCH, TOY, "g31_porch_planter"]:
		var aid: String = inv.get_def(iid).assetId
		var spec: Dictionary = sys.get_item_spec(aid)
		footprint_rows.append({"item": iid, "asset": aid, "surfaces": spec.allowedSurfaces, "halfExtents": spec.halfExtentsM})
		checks["registered_" + iid] = app.library.has_asset(aid) and spec.halfExtentsM.size() == 3
	_data["footprints"] = footprint_rows
	var before: Dictionary = inv.stacks.duplicate()
	checks.invalidOffer = inv.try_trade_offer("no_such_offer").reason == "UNKNOWN_OFFER" and inv.stacks == before
	checks.brokeNoDeduct = not inv.try_trade_offer("offer_" + CHAIR).ok and inv.stacks == before
	var ray: Dictionary = pilot.get_aim_ray()
	checks.unownedPlacement = app.place_owned_item_at_ray(CHAIR, ray.origin, ray.dir).reason == "NOT_OWNED_IN_INVENTORY"
	# Fault injections use synthetic inventory and a regular production transaction.
	inv.add_item("shell_scallop", 8)
	before = inv.stacks.duplicate()
	checks.tradeGrantRollback = inv.try_trade_offer("offer_" + CHAIR, true).reason == "GRANT_ROLLED_BACK" and inv.stacks == before
	inv.add_item(CHAIR, 3)
	before = inv.stacks.duplicate()
	checks.tradeFull = inv.try_trade_offer("offer_" + CHAIR).reason == "INVENTORY_FULL" and inv.stacks == before
	var duplicate: Dictionary = sys.entries[0]
	var count: int = sys.entries.size()
	var at: Vector3 = duplicate.root.position
	var rejected: Dictionary = sys.spawn(duplicate.assetId, at + Vector3.UP, 1.4, true, 1.0, duplicate.id)
	checks.duplicateUid = rejected.is_empty() and duplicate.root.position == at and sys.entries.size() == count
	checks.noFixedReclaim = app.reclaim_placed_item(duplicate.id).reason == "NOT_PLAYER_OWNED"
	var door_ray := Vector3(-6.48, 4.0, 1.92)
	var reserved: Dictionary = sys.validate_placement(app.get_world_3d().direct_space_state, door_ray, Vector3.DOWN, TABLE)
	checks.cannotBlockDoor = not reserved.valid
	_data["doorBoundary"] = reserved.reason
	var mismatch: Array = []
	for x in range(-80, -36):
		if not mismatch.is_empty():
			break
		for z in range(3, 31):
			var top := Vector3(x / 10.0, 4.0, z / 10.0)
			var flat: Dictionary = sys.validate_placement(app.get_world_3d().direct_space_state, top, Vector3.DOWN, TABLE, "", 0, 0)
			var turn: Dictionary = sys.validate_placement(app.get_world_3d().direct_space_state, top, Vector3.DOWN, TABLE, "", 0, PI * .25)
			var side: Dictionary = sys.validate_placement(app.get_world_3d().direct_space_state, top, Vector3.DOWN, TABLE, "", 0, PI * .5)
			if flat.valid and not turn.valid and not side.valid:
				mismatch = [str(top), turn.reason, side.reason, top]
				var table: Dictionary = app.place_owned_item_at_ray(TABLE, top, Vector3.DOWN)
				checks.unownedTable = not table.ok
				inv.add_item(TABLE, 1)
				app.active_place_yaw_offset = PI * .25
				checks.finalYawRejectsAndKeepsItem = not app.place_owned_item_at_ray(TABLE, top, Vector3.DOWN).ok and inv.get_count(TABLE) == 1
				app.active_place_yaw_offset = 0
				checks.spawnFaultRollsBack = app.place_owned_item_at_ray(TABLE, top, Vector3.DOWN, true).reason == "SPAWN_FAILED_ROLLED_BACK" 					and inv.get_count(TABLE) == 1
				break
	checks.rectangularYawChangesFit = not mismatch.is_empty()
	_data["yawFixture"] = mismatch.slice(0, 3)
	if not mismatch.is_empty():
		await _instance_contracts(mismatch[3])

func _instance_contracts(table_ray: Vector3) -> void:
	var inv = app.inventory
	var sys = app.luminaires
	var space := app.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var built: Dictionary = app.place_owned_item_at_ray(TABLE, table_ray, Vector3.DOWN)
	checks.validTable = built.ok
	if not built.ok:
		return
	await physics_frame
	var id: String = built.instanceId
	var rec: Dictionary = sys.by_id[id]
	var original: Transform3D = rec.root.transform
	var bad_move: Dictionary = sys.validate_placement(space, table_ray, Vector3.DOWN, TABLE, id, 0, PI * .25)
	checks.invalidRotationLeavesTable = not bad_move.valid and rec.root.transform.is_equal_approx(original)
	var top: Vector3 = rec.root.global_position + Vector3.UP * 1.3
	var stack: Dictionary = sys.validate_placement(space, top, Vector3.DOWN, "g31_tide_book")
	checks.sideTableDoesNotStack = not stack.valid and stack.reason == "DISALLOWED_SURFACE:item"
	inv.add_item(TABLE, 3)
	checks.fullReclaimLeavesTable = app.reclaim_placed_item(id).reason == "INVENTORY_FULL" and sys.by_id.has(id)
	inv.remove_item(TABLE, 3)
	var base_count: int = sys.entries.size()
	var base_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var base_resources := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	for i in 2:
		var ok: Dictionary = app.reclaim_placed_item(id)
		if not ok.ok:
			break
		await physics_frame
		built = app.place_owned_item_at_ray(TABLE, table_ray, Vector3.DOWN)
		checks["stableLifecycle_%d" % i] = built.ok and built.instanceId == id and inv.get_count(TABLE) == 0
		await _pause(.4)
	checks.validInstanceCount = sys.entries.size() == base_count
	_data["boundedLifecycle"] = {"iterations": 2, "placedBefore": base_count, "placedAfter": sys.entries.size(),
		"nodeDelta": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - base_nodes,
		"resourceDelta": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)) - base_resources}
	var empty_aim: Dictionary = {"origin": Vector3(-6.47, 4.16, 1.1), "dir": Vector3.UP}
	var before_items: Array = sys.serialize().items
	await _aim(cam.global_position + empty_aim.dir * 4)
	await _tap(KEY_Z)
	checks.aimMissDoesNotReclaimSelected = sys.serialize().items == before_items
	pilot.water_mode = pilot.WaterMode.SUBMERGED
	checks.cannotPlaceUnderwater = not app.place_owned_item_at_ray(TABLE, table_ray, Vector3.DOWN).ok
	pilot.water_mode = pilot.WaterMode.LAND

func _audit_window() -> Dictionary:
	var snapshot := super._audit_window()
	snapshot["placedItems"] = app.luminaires.entries.size()
	snapshot["newItems"] = _g31_items().size()
	snapshot["enabledLights"] = app.luminaires.entries.filter(func(item): return item.isLuminaire and item.enabled).size()
	snapshot["mobileSeats"] = app.home_life.seats.size()
	snapshot["furnitureCatAnchors"] = app.home_life.cat_anchors.size()
	return snapshot

func _perf_home() -> void:
	var saved := await _load_slot()
	checks.authenticLoadedFurnishing = saved.get("homeLife") == "g31" and _g31_items().size() >= 3
	if not checks.authenticLoadedFurnishing:
		return
	await _capture_mouse()
	# Rain and seat go through player input, with a repeatable eye direction.
	for i in 3:
		if app.lighting.current_weather == "night":
			break
		await _tap(KEY_R)
	var sofa_path := [Vector2(-6.43, -1.31), Vector2(-5.12, -1.34), Vector2(-3.84, -1.46), Vector2(-3.68, -2.68)]
	var sofa_steps := []
	for point in sofa_path:
		sofa_steps.append(await _home_walk_to(point, .22, 4.0))
	_data["sofaApproachSteps"] = sofa_steps
	await _tap(KEY_C)
	checks.rainSeat = pilot.is_seated and app.lighting.current_weather == "night"
	await _aim(Vector3(12.0, 2.84, -2.55))
	await _pause(1.5)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	await _window("g31_rain_home", 31.0)
	if pilot.is_seated:
		await _tap(KEY_C)
	await _capture_mouse()
	for point in [Vector2(-3.84, -1.46), Vector2(-5.12, -1.34), Vector2(-6.48, -1.05)]:
		await _home_walk_to(point, .23, 4.0)
	_data["dynamicDoorOpen"] = app.worlds.is_front_door_open()
	dynamic_until = Time.get_ticks_msec() + 31000
	_move_during_perf()
	await _window("g31_dynamic_home_porch", 31.0)
	_data["dynamic"] = {"distanceM": dynamic_distance, "waypoints": dynamic_points}
	checks.dynamicMovement = dynamic_distance >= 18.0 and dynamic_points >= 6
	for row in _data.windows:
		checks[row.label] = row.secs >= 30.0 and row.fps >= 45.0 and row.frameMs.p95 <= 23.012

func _home_walk_to(point: Vector2, tolerance: float, deadline: float) -> bool:
	# Aim at the next short straight segment before holding W. Aiming while
	# already walking caused lateral drift in the narrow doorway.
	await _aim(Vector3(point.x, cam.global_position.y, point.y))
	return await _move_toward_xz(pilot, cam, Vector3(point.x, 0, point.y), tolerance, deadline, false)

func _move_during_perf() -> void:
	var points := [Vector2(-6.48, 1.65), Vector2(-6.48, 2.55), Vector2(-6.48, .65), Vector2(-6.48, -1.07)]
	var segments: Array = []
	_data["dynamicSegments"] = segments
	while Time.get_ticks_msec() < dynamic_until and _stop.is_empty():
		for point in points:
			var before: Vector3 = pilot.global_position
			var ok := await _home_walk_to(point, .16, 3.5)
			var distance := Vector2(pilot.global_position.x - before.x, pilot.global_position.z - before.z).length()
			dynamic_distance += distance
			dynamic_points += int(ok)
			segments.append({"aim": str(point), "gotThere": ok, "distanceM": distance, "end": str(pilot.global_position)})
			if Time.get_ticks_msec() >= dynamic_until or not _stop.is_empty():
				_clear_drive()
				return

func _observe_home_cat() -> void:
	var saved := await _load_slot()
	checks.loadedFurnishings = saved.get("homeLife") == "g31" and _g31_items().size() >= 3
	if not checks.loadedFurnishings:
		return
	_set_marker("home_cat_observation")
	var toy: Dictionary = {}
	var scratch: Dictionary = {}
	for rec in app.luminaires.entries:
		if rec.catalogItemId == TOY:
			toy = rec
		elif rec.catalogItemId == SCRATCH:
			scratch = rec
	var anchors: Dictionary = app.home_life.cat_anchors
	checks.anchorsRestored = not scratch.is_empty() and not toy.is_empty() and anchors.has(toy.id) and anchors.has(scratch.id)
	if not checks.anchorsRestored:
		return
	await _aim(toy.root.global_position + Vector3.UP * .044)
	await _tap(KEY_E)
	checks.naturalToyRequest = app.life_ui.toast_label.text.contains("浮球晃了几下")
	for point in [Vector2(-6.48, -.76), Vector2(-6.48, .77)]:
		await _home_walk_to(point, .16, 4.0)
	var trace: Array = []
	var deadline := Time.get_ticks_msec() + 43000
	var used := false
	var toys_before: int = cat.stats.get("homeToyVisits", 0)
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		var anchor: String = str(cat.target_anchor.get("homeItem", ""))
		var act: String = str(cat.get("_living_action"))
		var state: String = cat.state
		trace.append({"relativeSec": (43000 + Time.get_ticks_msec() - deadline) / 1000.0,
			"target": anchor, "action": act, "state": state, "position": str(cat.global_position)})
		if anchor == scratch.id and act == "scratch":
			used = true
		if used and act != "scratch" and int(cat.stats.get("homeToyVisits", 0)) > toys_before:
			break
		await _pause(.50)
	checks.scratchNaturallyUsed = used
	checks.toyVisitObserved = int(cat.stats.get("homeToyVisits", 0)) > toys_before
	_data["catTrace"] = trace
	_data["catActions"] = cat.stats.duplicate(true)

func _porch_planter_and_transport(garden: bool = false) -> void:
	var saved := await _load_slot()
	checks.loadedFurnishings = saved.get("homeLife") == "g31" and _g31_items().size() >= 3
	if not checks.loadedFurnishings:
		return
	_set_marker("porch_planter")
	var state: Dictionary = saved.worldStates.town
	var current_boat: Dictionary = boat.snapshot()
	var current_bike: Dictionary = app.worlds.town.bicycle.snapshot()
	var boat_delta := _xz(current_boat.xz).distance_to(_xz(state.coastalBoat.xz))
	var bike_delta := _xz(current_bike.xz).distance_to(_xz(state.coastalBicycle.xz))
	var same_cargo: bool = current_boat.cargo.size() == state.coastalBoat.cargo.size() and state.coastalBoat.cargo.keys().all(
		func(iid): return int(state.coastalBoat.cargo[iid]) == int(current_boat.cargo.get(iid, -1)))
	checks.transportPoseAndCargo = boat_delta < .02 and bike_delta < .02 and same_cargo
	_data["transportAudit"] = {"boatErrorM": boat_delta, "bicycleErrorM": bike_delta, "cargoMatches": same_cargo}
	var reached := await _home_walk_to(Vector2(-6.48, -.91), .17, 5.0)
	reached = reached and await _home_walk_to(Vector2(-6.48, 1.9), .17, 5.0)
	checks.realPorchWalk = reached
	if not reached:
		return
	var iid := "g31_porch_planter"
	# Contract fixture grants one item. A and the representative E route
	# prove separate native shop payments; this grant tests outdoor placement.
	checks.fixtureStock = app.inventory.add_item(iid, 1).ok
	var points := [Vector3(-7.47, 2.68, 2.54), Vector3(-7.52, 2.68, .64),
		Vector3(-5.99, 2.68, 2.62), Vector3(-5.22, 2.68, 2.68)]
	if garden:
		checks.walkedIntoPrivateYard = await _home_walk_to(Vector2(-6.48, 4.1), .20, 5.0)
		points = _scan_outdoor_planter(iid)
		_data["eligibleOutdoorTargets"] = points.size()
		if points.is_empty():
			checks.placedOutdoorPlanter = false
			return
	var planter := await _place_via_input(iid, points, 0)
	checks.placedOutdoorPlanter = not planter.is_empty() and planter.surfaceType in ["porch", "terrain"]
	if not planter.is_empty():
		await _aim(planter.root.global_position + Vector3.UP * .22)
		await _tap(KEY_E)
		checks.observedPlanter = app.life_ui.toast_label.text.contains("迷迭香")

func _xz(pair: Array) -> Vector2:
	return Vector2(pair[0], pair[1])

func _observe_clear_scratch_approach() -> void:
	var saved := await _load_slot()
	checks.loadedFurnishings = saved.get("homeLife") == "g31"
	if not checks.loadedFurnishings:
		return
	_set_marker("cat_clear_approach")
	var rec: Dictionary = {}
	for entry in app.luminaires.entries:
		if entry.catalogItemId == SCRATCH:
			rec = entry
			break
	if rec.is_empty():
		checks.scratchLoaded = false
		return
	await _aim(rec.root.global_position + Vector3.UP * .14)
	await _tap(KEY_G)
	checks.selectedScratch = app.home_life.moving_id == rec.id
	if not checks.selectedScratch:
		return
	var choice := _scratch_pose_toward_cat(rec)
	_data["scratchApproachFixture"] = choice
	checks.clearApproachFound = not choice.is_empty()
	if choice.is_empty():
		await _tap(KEY_ESCAPE)
		return
	for i in int(choice.turns):
		await _tap(KEY_Q)
	await _aim(Vector3(choice.point[0], choice.point[1], choice.point[2]))
	await _tap(KEY_E)
	checks.realScratchMove = app.home_life.moving_id == "" and rec.root.position.distance_to(
		Vector3(choice.point[0], choice.point[1], choice.point[2])) < .10
	if not checks.realScratchMove:
		return
	for point in [Vector2(-6.48, -.76), Vector2(-6.48, .77)]:
		await _home_walk_to(point, .16, 4.0)
	var observations: Array = []
	var deadline := Time.get_ticks_msec() + 45000
	var observed_scratch := false
	var left_action := false
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		var target: String = str(cat.target_anchor.get("homeItem", ""))
		var action: String = str(cat.get("_living_action"))
		observations.append({"target": target, "action": action, "state": cat.state, "position": str(cat.global_position)})
		if target == rec.id and action == "scratch":
			observed_scratch = true
		elif observed_scratch:
			left_action = true
			break
		await _pause(.35)
	_data["catTrace"] = observations
	_data["catActions"] = cat.stats.duplicate(true)
	checks.scratchNaturallyUsed = observed_scratch
	checks.finishedScratch = left_action

func _scratch_pose_toward_cat(rec: Dictionary) -> Dictionary:
	var sys: Node = app.luminaires
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var here: Vector3 = cat.global_position
	var eye: Vector3 = cam.global_position
	var yaw: float = rec.root.rotation.y
	var chosen: Dictionary = {}
	var best := INF
	for turn in range(8):
		var axes := Basis(Vector3.UP, yaw + turn * PI * .25)
		for x in range(-77, -45, 2):
			for z in range(-35, -13, 2):
				var point := Vector3(x * .1, 2.68, z * .1)
				var gaze := point - eye
				if gaze.length() > 3.4 or gaze.length() < 1.72 or point.distance_to(rec.root.global_position) < .4:
					continue
				var fit: Dictionary = sys.validate_placement(space, eye, gaze.normalized(), rec.assetId, rec.id, 0, yaw + turn * PI * .25)
				if not fit.valid or fit.at.distance_to(point) > .06:
					continue
				var approach := point + axes * Vector3(0, 0, .39)
				var delta := here - approach
				if delta.length() < .48 or delta.length() >= best or delta.normalized().dot(axes.z) < .45:
					continue
				var ray := PhysicsRayQueryParameters3D.create(here + Vector3.UP * .14,
					approach + Vector3.UP * .14, LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS)
				ray.exclude = [cat.get_rid(), rec.colliderBody.get_rid()]
				if not space.intersect_ray(ray).is_empty() or not cat.can_reach_position(approach):
					continue
				best = delta.length()
				chosen = {"point": [point.x, point.y, point.z], "turns": turn, "approachDistanceM": best}
	return chosen

func _scan_outdoor_planter(iid: String) -> Array:
	var eye: Vector3 = cam.global_position
	var aid: String = app.inventory.get_def(iid).assetId
	var hits: Array = []
	for x in range(-91, -36, 2):
		for z in range(21, 61, 2):
			var height: float = 2.68 if z < 31 else app.worlds.sample_bed_height(x * .1, z * .1)
			var aim := Vector3(x * .1, height, z * .1)
			var delta := aim - eye
			if delta.length() < 1.78 or delta.length() > 3.6:
				continue
			var fit: Dictionary = app.home_life.preview({"origin": eye, "dir": delta.normalized()}, aid)
			if fit.valid and fit.at.distance_to(aim) < .1:
				hits.append(aim)
	hits.sort_custom(func(a: Vector3, b: Vector3): return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	return hits.slice(0, 6)
