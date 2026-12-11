extends "home_life_runner.gd"
## Bounded independent checks. All state injection is identified as a fixture.

func _route() -> void:
	var saved := await _load_slot()
	var before: int = app.inventory.get_total_shell_value()
	var count: int = app.inventory.get_count(TEA)
	checks.authenticFunds = not saved.is_empty() and saved.get("homeLife") == null and before >= 1
	if not checks.authenticFunds:
		return
	await _fixture_at(TownAccess.GROCERY_TIE.x, TownAccess.GROCERY_TIE.y, "shortened travel only; original CORE inventory")
	checks.shopOpened = await _open_grocery(app.worlds.town) and await _resident("grocery_keeper") 		and await _press_button(app.life_ui.dialogue_panel, "看看兑换清单")
	if not checks.shopOpened:
		return
	var clicked := await _click_offer(TEA)
	var after: int = app.inventory.get_total_shell_value()
	var granted: int = app.inventory.get_count(TEA) - count
	_data["teaTransaction"] = {"valueBefore": before, "valueAfter": after, "granted": granted}
	checks.nativeTeaTrade = clicked and before - after == 1 and granted == 1


func _instance_contracts(table_ray: Vector3) -> void:
	await super._instance_contracts(table_ray)
	var table := _record_for(TABLE)
	if table.is_empty():
		return
	await _fixture_at(-7.40, 1.55, "porch view of the real wall-angle rejection fixture")
	var before: Array = app.luminaires.serialize().items
	var stock: int = app.inventory.get_count(TABLE)
	await _aim(table.root.global_position + Vector3.UP * .32)
	await _tap(KEY_Q)
	var ray: Dictionary = pilot.get_aim_ray()
	checks.nativeQTargetsTable = app.home_life.moving_id == table.id and app.home_life.rotate_in_place
	if not checks.nativeQTargetsTable:
		return
	var preview: Dictionary = app.home_life.preview(ray, table.assetId, table.id)
	await _tap(KEY_E)
	_data["nativeWallRotation"] = {"preview": preview.get("reason"), "toast": app.life_ui.toast_label.text}
	checks.nativeERejectsWallAngle = not preview.valid and app.home_life.moving_id == table.id 		and app.luminaires.serialize().items == before and app.inventory.get_count(TABLE) == stock
	await _tap(KEY_ESCAPE)
	checks.cancelLeavesOriginal = app.home_life.moving_id == "" and app.luminaires.serialize().items == before


func _record_for(iid: String) -> Dictionary:
	for record in app.luminaires.entries:
		if record.catalogItemId == iid:
			return record
	return {}


func _restore_home() -> void:
	await super._restore_home()
	var chair := _record_for(CHAIR)
	if not checks.get("stoodAfterF9", false) or chair.is_empty():
		return
	await _aim(chair.root.global_position + Vector3.UP * .38)
	await _tap(KEY_C)
	checks.satForNativeF5 = pilot.active_seat.get("id") == chair.id
	if not checks.satForNativeF5:
		return
	var prior_hash := FileAccess.get_sha256(app.session_path)
	var previous: Array = app.luminaires.serialize().items
	await _tap(KEY_G)
	await _tap(KEY_Q)
	await _tap(KEY_Z)
	checks.seatedEditDenied = pilot.is_seated and app.home_life.moving_id == "" and app.luminaires.serialize().items == previous
	await _tap(KEY_F5)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var exit := Vector3(saved.player.pos[0], saved.player.pos[1], saved.player.pos[2])
	checks.seatedF5SavesSafeStandingPose = FileAccess.get_sha256(app.session_path) != prior_hash and not saved.player.isSeated 		and saved.player.seatId.is_empty() and pilot.is_seated and app.home_life._safe_stand(exit)
	_data["seatedF5"] = {"savedPosition": saved.player.pos, "standingPose": not saved.player.isSeated,
		"schema": saved.schemaVersion, "candidate": saved.homeLife, "backupSha": FileAccess.get_sha256(app.session_path + ".bak")}
	checks.backupPreservedPrior = _data.seatedF5.backupSha == prior_hash
	await _tap(KEY_C)


func _rollback_home() -> void:
	var path: String = app.session_path
	checks.fixtureBackupCopied = DirAccess.copy_absolute(path, path + ".bak") == OK
	var backup := FileAccess.get_sha256(path + ".bak")
	await super._rollback_home()
	checks.primaryAndBackupUnchanged = backup == FileAccess.get_sha256(path + ".bak")
	var fixture := FileAccess.open(path, FileAccess.WRITE)
	fixture.store_string("{}")
	fixture.close()
	var broken_primary := FileAccess.get_sha256(path)
	await _tap(KEY_F9)
	var f9: String = app.life_ui.toast_label.text
	await _tap(KEY_F5)
	var f5: String = app.life_ui.toast_label.text
	checks.incompatibleBackupSafe = f9.contains("备份需要开启") and f5.contains("原档保留") 		and broken_primary == FileAccess.get_sha256(path) and backup == FileAccess.get_sha256(path + ".bak")
	_data["backupCase"] = {"beforeAfterPrimarySha256": [broken_primary, FileAccess.get_sha256(path)],
		"beforeAfterBackupSha256": [backup, FileAccess.get_sha256(path + ".bak")], "f9": f9, "f5": f5}


func _observe_home_cat() -> void:
	await _load_slot()
	for iid in [SCRATCH, TOY]:
		var item := _record_for(iid)
		checks["anchor_rebuilt_" + iid] = not item.is_empty() and _anchor_count(item.id) == 1
		if item.is_empty():
			continue
		var before: Dictionary = app.home_life.cat_anchors[item.id]
		var old_yaw: float = item.root.rotation.y
		var old_at: Vector3 = item.root.global_position
		# Deliberate low-level lifecycle fixture. Does not certify player placement.
		app.luminaires.move_luminaire(item.id, old_at + Vector3(0.02, 0, 0), old_yaw + 0.12, item.surfaceType)
		var updated: Dictionary = app.home_life.cat_anchors[item.id]
		checks["anchor_changed_" + iid] = _anchor_count(item.id) == 1 and before.pos != updated.pos and before.yaw != updated.yaw
		var reclaimed: Dictionary = app.reclaim_placed_item(item.id)
		checks["anchor_removed_" + iid] = reclaimed.ok and _anchor_count(item.id) == 0 and not app.home_life.cat_anchors.has(item.id) 			and cat.target_anchor.get("homeItem", "") != item.id and cat.get("_home_toy_request") != item.id
	checks.walkedToBowls = await _go(-7.15, -1.85)
	if checks.walkedToBowls:
		checks.filledFood = await _fill("food")
		checks.filledWater = await _fill("water")
	var window_end := Time.get_ticks_msec() + 48000
	checks.walkedClearOfBowls = await _go(-3.68, -2.68)
	var pet_attempted := false
	while Time.get_ticks_msec() < window_end and _stop.is_empty():
		var eye: Vector3 = cam.global_position
		if not pet_attempted and cat.state in ["sit", "idle"] and not cat.get("_company_waiting") 				and eye.distance_to(cat.pet_focus()) < 2.2 and cat._core_clear_view(eye, cat.pet_focus()):
			await _aim(cat.pet_focus())
			var pets: int = cat.stats.petAccepted
			await _tap(KEY_B)
			checks.normalPet = cat.stats.petAccepted > pets
			pet_attempted = true
		var uses: Dictionary = cat.get("_bowl_uses")
		if uses.food > 0 and uses.water > 0 and pet_attempted:
			break
		await _pause(.25)
	_data["coreRegression"] = {"bowlUses": cat.get("_bowl_uses"), "portions": cat.bowl_portions,
		"normalPetAttempted": pet_attempted, "catStats": cat.stats}
	checks.autonomousBowlUses = int(cat.get("_bowl_uses").food) == 1 and int(cat.get("_bowl_uses").water) == 1


func _anchor_count(uid: String) -> int:
	return cat.anchors.filter(func(a): return a.get("homeItem") == uid).size()
