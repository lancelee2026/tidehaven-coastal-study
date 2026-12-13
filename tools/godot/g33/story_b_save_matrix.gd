extends "story_b_runner.gd"
## The suspended save file is copied by the already-supervised runner for backup-only cases.

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	if _mode == "g33b_off" and not app.town_story_enabled and app.residents.available:
		errors.erase("TOWN_STORY_CANDIDATE_MISMATCH")
	return errors

func _extra_check() -> void:
	if _mode == "g33b_off":
		await _refusals()
	else:
		await _deviate_and_restore()

func _refusals() -> void:
	var fixture := _arg("--g33b-guard-fixture", "")
	if not fixture.begins_with("/tmp/") or _fixture_json(fixture).get("townStory") != "g33b":
		checks.guardFixtureValid = false
		return
	var input_hash := FileAccess.get_sha256(fixture)
	var raw := FileAccess.get_file_as_bytes(fixture)
	var slot: String = app.session_path
	var backup := slot + ".bak"
	var samples: Array = []
	for path in [slot, backup]:
		if FileAccess.file_exists(slot) or FileAccess.file_exists(backup):
			checks.isolatedStart = false
			return
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(raw)
		file.close()
		var before := _fingerprints(slot)
		await _tap(KEY_F9)
		await _pause(.25)
		var f9: String = app.life_ui.toast_label.text
		await _tap(KEY_F5)
		await _pause(.25)
		var f5: String = app.life_ui.toast_label.text
		var unchanged := before == _fingerprints(slot)
		samples.append({"slot": "main" if path == slot else "backup", "f9": f9, "f5": f5, "unchanged": unchanged, "hash": input_hash})
		checks["refusedMain" if path == slot else "refusedBackup"] = unchanged and f9.contains("候选") and f5.contains("候选")
		# Archive only the copy created above. Never rename the source fixture.
		if DirAccess.rename_absolute(path, path + ".guarded-fixture") != OK:
			checks.archivedFixture = false
			break
	checks.sourceFixtureUnchanged = FileAccess.get_sha256(fixture) == input_hash
	_data["refusals"] = samples

func _deviate_and_restore() -> void:
	var input: Dictionary = _fixture_json(app.session_path)
	if input.get("townStory") != "g33b":
		checks.bSaveFixture = false
		return
	await _tap(KEY_F9)
	await _pause(.4)
	await _capture_mouse()
	await _tap(KEY_F5)
	await _pause(.35)
	var saved := _fixture_json(app.session_path)
	var before := FileAccess.get_sha256(app.session_path)
	checks.f5B = saved.get("townStory") == "g33b" and saved.get("residentLife", {}).get("poses", {}).size() == 6
	var at: Vector3 = pilot.global_position
	var forward := -cam.global_basis.z
	forward.y = 0
	var aim: Vector3 = at + forward.normalized() * 2.5
	await _walk_player(aim.x, aim.z, .25, 4)
	var walked := at.distance_to(pilot.global_position)
	await _tap(KEY_R)
	await _pause(.25)
	var weather: String = app.lighting.current_weather
	checks.movedOrChangedWeather = walked > .65 or weather != saved.weather
	await _tap(KEY_F9)
	await _pause(.30)
	checks.restored = _app_pose_near(_point(saved.player.pos)) and app.lighting.current_weather == saved.weather
	checks.replayFileUntouched = before == FileAccess.get_sha256(app.session_path)
	_data["deviation"] = {"worldTravelM": walked, "changedWeather": weather, "savedWeather": saved.weather, "sha256": before}
	for kind in ["bad_marker", "missing_marker", "unknown_resident", "invalid_tags"]:
		var bad := saved.duplicate(true)
		match kind:
			"bad_marker": bad.townStory = "g33"
			"missing_marker": bad.erase("townStory")
			"unknown_resident": bad.residentLife.relationships["unknown"] = ["met"]
			"invalid_tags": bad.residentLife.relationships["craft_keeper"] = ["met", "g33_craft_done"]
		var attempt: Dictionary = app.validate_save_payload(bad)
		checks[kind] = not attempt.valid
		_data[kind] = attempt
