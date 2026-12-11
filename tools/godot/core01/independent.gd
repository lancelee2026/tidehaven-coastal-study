extends "route.gd"
## Independent CORE-01 QA. Reuses the full-stack manifest and native input driver.
## Reads simulation state and physics for evidence. Never mutates live gameplay state.

const LOCKED_HEAD := "1fc3e27193c14e14d4b0146a858b6cf9392e8a41"
const PRODUCTION := "20a53fcce00e10d151827db01f6b3890a81d4198"


func _build_strict_runtime_manifest() -> Dictionary:
	var manifest := super._build_strict_runtime_manifest()
	manifest.currentWorld = app.current_world
	manifest.productionSourceSha = PRODUCTION
	return manifest


func _validate_runtime_manifest_or_fail(manifest: Dictionary) -> Array[String]:
	var errors := super._validate_runtime_manifest_or_fail(manifest)
	if manifest.sourceSha != LOCKED_HEAD or manifest.catClipCount != 51:
		errors.append("INVALID_QA_HEAD_OR_CLIP_COUNT")
	if not manifest.worldIdentity.a03NodePresent or not manifest.catG30Active:
		errors.append("MISSING_SEA_ART_OR_G30")
	return errors


func _home() -> void:
	var c: Dictionary = _report.checks
	var clear_kitchen := "--core-qa-clear-kitchen" in OS.get_cmdline_user_args()
	if not clear_kitchen:
		c["normalPetAccepted"] = await _pet_with_evidence(KEY_B, "normalPet")
		var normal: Dictionary = _report.normalPet
		c["normalPetOutsideInvitation"] = normal.before.mode == ""
	_report["bowlsAtStart"] = _bowls()
	c["freshBowlsEmpty"] = not cat.bowl_portions.food and not cat.bowl_portions.water
	c["walkedToBowls"] = await _go(-7.15, -1.85)
	if not c.walkedToBowls:
		return
	var stock: Dictionary = app.inventory.stacks.duplicate()
	for kind in ["food", "water"]:
		c[kind + "Filled"] = await _fill(kind)
		var before_repeat: Dictionary = cat.bowl_portions.duplicate()
		c[kind + "RepeatConserved"] = await _fill(kind) and cat.bowl_portions == before_repeat and stock == app.inventory.stacks
	_report["bowlsAfterFill"] = _bowls()
	if clear_kitchen:
		c["clearedTheKitchen"] = await _go(-3.68, -2.68)
		if c.clearedTheKitchen:
			await _tap_key(KEY_C)
			c["satAwayFromBowls"] = pilot.active_seat.get("id", "") == "living_sofa"
	var deadline := Time.get_ticks_msec() + 65000
	var previous: Dictionary = {}
	var trace: Array = []
	while Time.get_ticks_msec() < deadline and not FileAccess.file_exists(ABORT_PATH):
		var state := _bowls()
		if state != previous:
			trace.append(state)
			previous = state
		if clear_kitchen and not _report.has("seatPet") and cat.get("_company_mode") == "seat" and cat.get("_company_waiting") and cat.state == "sit":
			c["seatPetAccepted"] = await _pet_with_evidence(KEY_B, "seatPet")
		if cat.get("_bowl_uses").food >= 1 and cat.get("_bowl_uses").water >= 1 and str(cat.get("_living_action")).is_empty():
			break
		await _pause(0.20)
	_report["bowlTrace"] = trace
	if clear_kitchen and pilot.is_seated:
		_report["seatObservation"] = _company_observation()
		await _tap_key(KEY_C)
		await _wait_for_exit(2)
		_report["afterStanding"] = _company_observation()
		c["stoodAndReleasedCompany"] = not pilot.is_seated and cat.get("_company_mode") == ""
	for kind in ["food", "water"]:
		c[kind + "UsedAutonomouslyOnce"] = cat.get("_bowl_uses")[kind] == 1 and not cat.bowl_portions[kind] and not app.worlds.core_cat_bowls[kind].visible
	_report["catStats"] = cat.stats.duplicate(true)


func _bowls() -> Dictionary:
	return {
		"portions": cat.bowl_portions.duplicate(), "uses": cat.get("_bowl_uses").duplicate(),
		"visibleFood": app.worlds.core_cat_bowls.food.visible, "visibleWater": app.worlds.core_cat_bowls.water.visible,
		"state": cat.state, "anchor": cat.last_anchor_id, "action": str(cat.get("_living_action")),
		"clip": str(cat.anim_player.current_animation),
	}


func _company() -> void:
	var c: Dictionary = _report.checks
	c["standingInvitation"] = await _wait_for_company("standing", 24)
	if c.standingInvitation:
		_report["standingInvitation"] = _company_observation()
		_report["softCalls"] = cat.stats.chirpsPlayed
		var exits: int = cat.get("_company_exits")
		if "--core-qa-respond" in OS.get_cmdline_user_args():
			c["standingRespondedViaE"] = await _pet_with_evidence(KEY_E, "standingPet")
			await _wait_for_exit(2)
			c["responseEndedInvitation"] = cat.get("_company_exits") > exits and not cat.get("_company_waiting")
			if c.standingRespondedViaE:
				await _pause(float(cat.pet_cooldown) + 0.35)
				c["normalPetAccepted"] = await _pet_with_evidence(KEY_B, "normalPetAfterCooldown")
				var normal: Dictionary = _report.normalPetAfterCooldown
				c["normalPetOutsideInvitation"] = normal.before.mode == ""
			return
		await _wait_for_exit(12)
		_report["unansweredExit"] = _company_observation()
		c["unansweredExitSafe"] = cat.get("_company_exits") > exits and not cat.get("_company_waiting") and cat.get("_company_mode") == ""
	if "--core-qa-respond" in OS.get_cmdline_user_args():
		return
	c["walkedToSofa"] = await _go(-3.68, -2.68)
	if not c.walkedToSofa:
		return
	await _tap_key(KEY_C)
	c["satOnSofa"] = pilot.active_seat.get("id", "") == "living_sofa"
	c["seatedInvitation"] = c.satOnSofa and await _wait_for_company("seat", 38)
	_report["seatObservation"] = _company_observation()
	if c.seatedInvitation:
		c["seatPetAccepted"] = await _pet_with_evidence(KEY_B, "seatPet")
	if pilot.is_seated:
		await _tap_key(KEY_C)
		await _wait_for_exit(2)
	_report["afterStanding"] = _company_observation()
	c["stoodAndReleasedCompany"] = not pilot.is_seated and cat.get("_company_mode") == "" and not cat.get("_company_waiting")
	_report["catStats"] = cat.stats.duplicate(true)


func _wait_for_company(mode: String, seconds: int) -> bool:
	var deadline := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < deadline and not FileAccess.file_exists(ABORT_PATH):
		if cat.get("_company_mode") == mode and cat.get("_company_waiting") and cat.state == "sit":
			return true
		await _pause(0.12)
	return false


func _wait_for_exit(seconds: int) -> void:
	var deadline := Time.get_ticks_msec() + seconds * 1000
	while cat.get("_company_mode") != "" and Time.get_ticks_msec() < deadline and not FileAccess.file_exists(ABORT_PATH):
		await _pause(0.12)


func _pet_with_evidence(key: Key, label: String) -> bool:
	await _aim(cat.pet_focus())
	var before := _company_observation()
	var pets: int = cat.stats.petAccepted
	var attempts: int = cat.stats.petAttempts
	await _tap_key(key)
	var accepted: bool = cat.stats.petAccepted == pets + 1
	_report[label] = {
		"before": before, "after": _company_observation(), "accepted": accepted,
		"attempts": cat.stats.petAttempts - attempts, "clip": str(cat.anim_player.current_animation),
		"status": app.hud_status.text if is_instance_valid(app.hud_status) else "",
		"toast": app.life_ui.toast_label.text,
	}
	return accepted


func _company_observation() -> Dictionary:
	var ray: Dictionary = pilot.get_aim_ray()
	var focus: Vector3 = cat.pet_focus()
	var offset: Vector3 = focus - ray.origin
	var query := PhysicsRayQueryParameters3D.create(ray.origin, focus, 1)
	query.exclude = [cat.get_rid()]
	var hit: Dictionary = app.get_world_3d().direct_space_state.intersect_ray(query)
	var collider := ""
	var hit_distance := -1.0
	if not hit.is_empty():
		collider = str(hit.collider.name)
		hit_distance = ray.origin.distance_to(hit.position)
	return {
		"seatId": pilot.active_seat.get("id", ""), "player": str(pilot.global_position),
		"eye": str(ray.origin), "cat": str(cat.global_position), "state": cat.state,
		"anchor": cat.last_anchor_id, "mode": cat.get("_company_mode"), "waiting": cat.get("_company_waiting"),
		"cooldown": cat.get("_company_cooldown"), "exits": cat.get("_company_exits"), "visits": cat.get("_company_visits"),
		"distanceM": offset.length(), "lookDot": ray.dir.normalized().dot(offset.normalized()),
		"hitCollider": collider, "hitDistanceM": hit_distance,
	}


func _place_cup() -> void:
	var c: Dictionary = _report.checks
	_report["ownership"] = {"atStart": _cup_ownership()}
	await _tap_key(KEY_I)
	c["selectedCupForRejection"] = await _press_button(app.life_ui.inv_panel, "选择摆放") and app.active_place_item_id == CUP
	if not c.selectedCupForRejection:
		return
	await _capture_mouse()
	await _aim(cam.global_position + Vector3.UP * 3.0)
	var ray: Dictionary = pilot.get_aim_ray()
	var preview: Dictionary = app.luminaires.validate_placement(app.get_world_3d().direct_space_state,
		ray.origin, ray.dir, "shared_cove_stoneware")
	await _tap_key(KEY_E)
	_report.ownership["afterInvalidE"] = _cup_ownership()
	_report["invalidPlacement"] = {"valid": preview.get("valid", false), "reason": preview.get("reason", "")}
	c["invalidEConservedCup"] = not preview.get("valid", false) and _report.ownership.afterInvalidE == _report.ownership.atStart
	await _place_and_record(c)


func _place_and_record(c: Dictionary) -> void:
	c["validPlaced"] = await _cup_on_table()
	_report.ownership["placed"] = _cup_ownership()
	if not c.validPlaced:
		return
	await _tap_key(KEY_Z)
	_report.ownership["reclaimed"] = _cup_ownership()
	c["reclaimConservedCup"] = _report.ownership.reclaimed == _report.ownership.atStart
	if not c.reclaimConservedCup:
		return
	await _tap_key(KEY_I)
	c["selectedCupAgain"] = await _press_button(app.life_ui.inv_panel, "选择摆放") and app.active_place_item_id == CUP
	await _capture_mouse()
	c["replacedOnce"] = c.selectedCupAgain and await _cup_on_table()
	_report.ownership["replaced"] = _cup_ownership()
	c["actualWorldInstance"] = _report.ownership.replaced.total == 1 and _report.ownership.replaced.world.size() == 1
	c["ownershipConservedOnPlacement"] = c.replacedOnce and c.actualWorldInstance


func _cup_ownership() -> Dictionary:
	var instances: Array = []
	for entry in app.luminaires.entries:
		if entry.get("catalogItemId") == CUP and entry.get("ownedByPlayer") == true and is_instance_valid(entry.root):
			instances.append({"stableId": entry.id, "position": str(entry.root.global_position)})
	var stock: int = app.inventory.get_count(CUP)
	return {"inventory": stock, "world": instances, "total": stock + instances.size()}


func _restore() -> void:
	await super._restore()
	_report["restoredOwnership"] = _cup_ownership()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var expected: Dictionary = saved.get("worldStates", {}).get("town", {}).get("coastalBicycle", {})
	_report["checks"]["bikeStableId"] = expected.is_empty() or expected.id == _report.restoredBike.id
	if not expected.is_empty():
		_report["checks"]["bikeYawPreserved"] = absf(expected.yaw - _report.restoredBike.yaw) < 0.001
	_report["checks"]["catStableId"] = saved.get("cat", {}).get("catId", "") == cat.cat_id


func _rollback() -> void:
	await _tap_key(KEY_F9)
	cat = app.cat_companion
	_report["loadedTrialCopy"] = FileAccess.file_exists(app.session_path)
	await super._rollback()
