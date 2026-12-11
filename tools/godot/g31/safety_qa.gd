extends "independent.gd"
## Late-obstruction and duplicate-save fixtures, never written to a player slot.

func _restore_home() -> void:
	var saved := await _load_slot()
	var expected: Array = saved.get("placedByWorld", {}).get("town", [])
	if expected.is_empty():
		checks.fixtureFurnishedSave = false
		return
	var duplicate: Dictionary = expected[0].duplicate(true)
	var uid: String = duplicate.instanceId
	var cross_world := saved.duplicate(true)
	duplicate.erase("buildingInstanceId")
	cross_world.placedByWorld["grocery"] = [duplicate]
	var world_result: Dictionary = app.validate_save_payload(cross_world)
	var bank := saved.duplicate(true)
	bank.inventory.stacks[BOOK] = 1
	bank.inventory.storedInstanceMeta = {BOOK: [{"instanceId": uid}]}
	var bank_result: Dictionary = app.validate_save_payload(bank)
	checks.crossWorldDuplicateRejected = world_result.get("reason", "").begins_with("DUPLICATE_INSTANCE_ID")
	checks.crossBankDuplicateRejected = bank_result.get("reason", "").begins_with("DUPLICATE_INSTANCE_ID")
	_data["duplicateSaveReasons"] = [world_result.get("reason"), bank_result.get("reason")]

	var chair := _record_for(CHAIR)
	if chair.is_empty():
		checks.fixtureFurnishedSave = false
		return
	await _approach_seat(chair)
	checks.satBeforeObstruction = pilot.active_seat.get("id") == chair.id
	if checks.satBeforeObstruction:
		await _blocked_chair_exit(chair)
	if not pilot.is_seated:
		await _late_placement_obstruction()


func _obstacle(point: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "IndependentQAObstacle"
	body.collision_layer = LuminaireSystem.LAYER_ITEMS
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	app.add_child(body)
	body.global_position = point + Vector3.UP * size.y * .5
	return body


func _blocked_chair_exit(chair: Dictionary) -> void:
	var seat: Dictionary = pilot.active_seat
	var preferred := Vector3(seat.standPos[0], seat.standPos[1], seat.standPos[2])
	var origin: Vector3 = chair.root.global_position
	var points: Array[Vector3] = [preferred, pilot.get_pre_seat_position()]
	for angle: float in [.64, -.64, 1.18, -1.18]:
		points.append(origin + (preferred - origin).rotated(Vector3.UP, angle))
	var obstacles: Array[StaticBody3D] = []
	for point in points:
		obstacles.append(_obstacle(point, Vector3(.38, 1.5, .38)))
	await _pause(.15)
	var prior := FileAccess.get_sha256(app.session_path)
	var no_exit: bool = not app.home_life.mobile_chair_exit().is_finite()
	await _tap(KEY_F5)
	var save_toast: String = app.life_ui.toast_label.text
	await _tap(KEY_C)
	checks.blockedCAndF5PreserveSeatAndSave = no_exit and pilot.is_seated and FileAccess.get_sha256(app.session_path) == prior
	_data["chairObstruction"] = {"fixtureCount": obstacles.size(), "f5Toast": save_toast,
		"cToast": app.life_ui.toast_label.text, "noPhysicalExit": no_exit}
	for obstacle in obstacles:
		obstacle.queue_free()
	await _pause(.20)
	await _tap(KEY_C)
	checks.exitAfterClearing = not pilot.is_seated


func _late_placement_obstruction() -> void:
	checks.fixtureTableGranted = app.inventory.add_item(TABLE, 1).ok
	checks.selectedForLateBlocker = await _inventory_button(TABLE, "选择摆放")
	if not checks.selectedForLateBlocker:
		return
	await _capture_mouse()
	for position in _scan_fit(TABLE):
		await _aim(position)
		var first_ray: Dictionary = pilot.get_aim_ray()
		var legal: Dictionary = app.home_life.preview(first_ray, TABLE)
		if not legal.valid:
			continue
		var before: Array = app.luminaires.serialize().items
		var stock: int = app.inventory.get_count(TABLE)
		var blocker := _obstacle(legal.at, Vector3(.20, .65, .20))
		await _pause(.15)
		var blocked: Dictionary = app.home_life.preview(pilot.get_aim_ray(), TABLE)
		await _tap(KEY_E)
		_data["latePlacementBlocker"] = {"before": legal.reason, "after": blocked.reason, "toast": app.life_ui.toast_label.text}
		checks.lateBlockerRejected = not blocked.valid and stock == app.inventory.get_count(TABLE) and before == app.luminaires.serialize().items
		blocker.queue_free()
		await _tap(KEY_ESCAPE)
		return
	checks.validPreviewBeforeBlocker = false


func _observe_home_cat() -> void:
	# Fresh natural invitation first, then authentic furnished F9 and toy cancellation.
	var deadline := Time.get_ticks_msec() + 10000
	while Time.get_ticks_msec() < deadline and _stop.is_empty() and not cat.get("_company_waiting"):
		await _pause(.15)
	checks.activeStandingInvitation = bool(cat.get("_company_waiting")) and cat.get("_company_mode") == "standing"
	if checks.activeStandingInvitation:
		await _aim(cat.pet_focus())
		var accepted: int = cat.stats.petAccepted
		var exits: int = cat.get("_company_exits")
		await _tap(KEY_E)
		checks.invitationAcceptedAndEnded = cat.stats.petAccepted == accepted + 1 and cat.get("_company_exits") > exits
		if checks.invitationAcceptedAndEnded:
			await _pause(float(cat.pet_cooldown) + .40)
			await _aim(cat.pet_focus())
			await _tap(KEY_B)
			checks.ordinaryB = cat.stats.petAccepted == accepted + 2 and cat.get("_company_mode") == ""
		_data["freshCompany"] = {"attempts": cat.stats.petAttempts, "accepted": cat.stats.petAccepted, "exits": cat.get("_company_exits")}
	await _load_slot()
	var toy := _record_for(TOY)
	checks.toyRestored = not toy.is_empty() and _anchor_count(toy.id) == 1
	if not checks.toyRestored:
		return
	await _aim(toy.root.global_position + Vector3.UP * .044)
	await _tap(KEY_E)
	var pending: bool = cat.get("_home_toy_request") == toy.id
	var active: bool = cat.target_anchor.get("homeItem", "") == toy.id
	var before: String = app.life_ui.toast_label.text
	await _tap(KEY_Z)
	checks.nativeToyRequest = pending or active
	checks.reclaimClearsRequest = checks.nativeToyRequest and not app.luminaires.by_id.has(toy.id) 		and _anchor_count(toy.id) == 0 and cat.get("_home_toy_request") != toy.id and cat.target_anchor.get("homeItem", "") != toy.id
	_data["nativeToyCancellation"] = {"pendingBeforeZ": pending, "movingTowardToyBeforeZ": active,
		"interactionToast": before, "reclaimToast": app.life_ui.toast_label.text}
