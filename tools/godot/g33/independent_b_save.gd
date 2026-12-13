extends "story_b_runner.gd"
## Independent save observations. Shared launcher, manifest, and input helpers only.

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	if _arg("--independent-case", "") == "off" and not app.town_story_enabled:
		errors.erase("TOWN_STORY_CANDIDATE_MISMATCH")
	return errors

func _extra_check() -> void:
	_data["cases"] = {}
	match _arg("--independent-case", ""):
		"import": await _import_and_save()
		"replay": await _restart_and_guard()
		"mixed", "off": await _older_candidate()
		_: checks.caseSelected = false

func _live() -> Dictionary:
	var actors := {}
	for id: String in app.residents.actors:
		actors[id] = _row(id)
	return {"player": _vec(pilot.global_position), "weather": app.lighting.current_weather,
		"relationships": app.residents.relationships.duplicate(true), "actors": actors}

func _files() -> Dictionary:
	var result := {}
	for suffix in ["", ".bak", ".corrupt", ".tmp", ".bak.tmp"]:
		var path: String = app.session_path + suffix
		result["main" if suffix.is_empty() else suffix] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null
	return result

func _read_key(key: Key) -> Dictionary:
	await _tap(key)
	await _pause(.28)
	return {"state": _live(), "files": _files(), "notice": app.life_ui.toast_label.text}

func _write(path: String, raw: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(raw)
		file.close()

func _park(suffix: String, label: String) -> bool:
	var path: String = app.session_path + suffix
	return DirAccess.rename_absolute(path, path + ".qa-" + label) == OK

func _import_and_save() -> void:
	var source: String = app.g33b_import_path
	var sha := FileAccess.get_sha256(source)
	var initial := _files()
	var loaded := await _read_key(KEY_F9)
	var saved := await _read_key(KEY_F5)
	_data.cases.importA = {"initial": initial, "load": loaded, "save": saved, "aBefore": sha,
		"aAfter": FileAccess.get_sha256(source), "aBackupExists": FileAccess.file_exists(source + ".bak")}
	checks.importReadOnly = initial == loaded.files and initial.main == null and sha == FileAccess.get_sha256(source)
	var on_disk := _fixture_json(app.session_path)
	checks.bDisk = on_disk.get("townStory") == "g33b" and on_disk.get("residentLife", {}).get("poses", {}).size() == 6
	if checks.bDisk:
		checks.aStoryOnDisk = on_disk.residentLife.relationships == _fixture_json(source).residentLife.relationships

func _restart_and_guard() -> void:
	var slot: String = app.session_path
	var raw := FileAccess.get_file_as_string(slot)
	var disk := _fixture_json(slot)
	if disk.get("townStory") != "g33b":
		checks.fixtureB = false
		return
	var restart := await _read_key(KEY_F9)
	var initial: Dictionary = restart.state
	var forward := -cam.global_basis.z
	forward.y = 0.0
	var target: Vector3 = pilot.global_position + forward.normalized() * 2.0
	await _walk_player(target.x, target.z, .30, 3)
	await _tap(KEY_R)
	await _pause(.35)
	var different := _live()
	var restored := await _read_key(KEY_F9)
	var error_m: float = pilot.global_position.distance_to(_point(disk.player.pos))
	checks.restartRestored = error_m < .2 and restored.state.weather == disk.weather and restored.state.relationships == disk.residentLife.relationships
	checks.positionAndWeatherDeviation = _point(different.player).distance_to(_point(initial.player)) > .3 and different.weather != initial.weather
	checks.f9NoFileWrites = restart.files == restored.files
	_data.cases.restart = {"restart": restart, "deviation": different, "restored": restored, "playerErrorM": error_m}
	_write(slot + ".bak", raw)
	var atomic_before := _files()
	var transaction: Dictionary = app.save_session_state("", {"simulateRenameFail": true})
	var atomic_after := _files()
	checks.atomicFailurePreservesPair = not transaction.saved and atomic_before == atomic_after
	_data.cases.atomic = {"before": atomic_before, "after": atomic_after, "reason": transaction.reason}
	if not _park("", "valid-primary"):
		checks.parkPrimary = false
		return
	await _tap(KEY_R)
	await _pause(.2)
	var backup := await _read_key(KEY_F9)
	checks.validBackupF9 = backup.files.main == null and backup.state.weather == disk.weather and backup.state.relationships == disk.residentLife.relationships
	_data.cases.backup = backup
	if not _park(".bak", "valid-backup"):
		checks.parkBackup = false
		return
	_write(slot + ".bak", "{invalid B backup")
	var before := _files()
	var broken_backup := await _read_key(KEY_F9)
	var backup_only_save := await _read_key(KEY_F5)
	_data.cases.brokenBackupOnly = {"before": before, "f9": broken_backup, "f5": backup_only_save}
	if backup_only_save.files.main != null and not _park("", "backup-only-created"):
		checks.parkCreated = false
		return
	_write(slot, "{invalid B primary")
	before = _files()
	var corrupt_read := await _read_key(KEY_F9)
	var corrupt_save := await _read_key(KEY_F5)
	checks.bothCorruptPreserved = before == corrupt_read.files and before == corrupt_save.files
	_data.cases.bothCorrupt = {"before": before, "f9": corrupt_read, "f5": corrupt_save}
	if not _park("", "broken-primary"):
		checks.parkBrokenPrimary = false
		return
	var invalid := disk.duplicate(true)
	invalid.erase("townStory")
	_write(slot, JSON.stringify(invalid))
	before = _files()
	var missing_read := await _read_key(KEY_F9)
	var missing_write := await _read_key(KEY_F5)
	checks.missingMarkerFilesPreserved = missing_read.files == before and missing_write.files == before
	_data.cases.missingMarker = {"before": before, "f9": missing_read, "f5": missing_write}

func _older_candidate() -> void:
	var slot: String = app.session_path
	var b_raw := FileAccess.get_file_as_string(_arg("--independent-b", ""))
	var a_raw := FileAccess.get_file_as_string(slot)
	if JSON.parse_string(b_raw) == null or JSON.parse_string(a_raw) == null:
		checks.fixturesValid = false
		return
	_write(slot + ".bak", b_raw)
	var before := _files()
	var first := await _read_key(KEY_F9)
	var second := await _read_key(KEY_F5)
	checks.mixedPreserved = first.files == before and second.files == before
	if app.town_story_enabled:
		var a: Dictionary = JSON.parse_string(a_raw)
		checks.mixedReadsOnlyA = first.state.relationships == a.residentLife.relationships and pilot.global_position.distance_to(_point(a.player.pos)) < .2
	_data.cases.mixed = {"before": before, "f9": first, "f5": second}
	for suffix in ["", ".bak"]:
		if not _park("", "older-" + suffix) or (FileAccess.file_exists(slot + ".bak") and not _park(".bak", "older-" + suffix)):
			checks.olderFixturePark = false
			return
		_write(slot + suffix, b_raw)
		before = _files()
		var live := _live()
		first = await _read_key(KEY_F9)
		second = await _read_key(KEY_F5)
		checks["olderPreserved" + suffix] = first.files == before and second.files == before and first.state.relationships == live.relationships
		_data.cases["olderB" + suffix] = {"before": before, "liveBefore": live, "f9": first, "f5": second}
