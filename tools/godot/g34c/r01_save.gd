extends "development.gd"

# Detached development-only fault seam, following the original QA's filesystem obstruction.
class FaultWriter extends "res://scripts/main.gd":
	var live: Node
	var primary: String
	var mode: String
	var candidate: String
	var writes: Array = []
	var post_commit := false

	func _read_and_validate_save_file(path: String, legacy := false, g33a := false, g34b := false) -> Dictionary:
		var result: Dictionary = live._read_and_validate_save_file(path, legacy, g33a, g34b)
		if path == primary and mode in ["post", "post-double", "first-post"] and not post_commit \
				and result.ok and FileAccess.get_sha256(path) == candidate.sha256_text():
			post_commit = true
			return {"ok": false, "reason": "R01_INJECTED_AFTER_RENAME"}
		return result

	func _atomic_write_verified_json(path: String, text: String, fail_write := false, fail_rename := false) -> Dictionary:
		var rollback := path == primary and text != candidate
		var obstruction := 0
		if rollback and mode in ["double", "post-double"]:
			obstruction = DirAccess.make_dir_absolute(primary + ".tmp")
		var result := super._atomic_write_verified_json(path, text, fail_write, fail_rename)
		writes.append({"file":path.get_file(),"rollback":rollback,"tempObstructionResult":obstruction,"result":result})
		if mode == "interrupt" and path == primary and result.ok and not rollback:
			var witness := FileAccess.open(primary.get_base_dir().path_join("interruption.json"), FileAccess.WRITE)
			witness.store_string(JSON.stringify({"pid":OS.get_process_id(), "at":"after_verified_primary_before_rotation",
				"sha256":FileAccess.get_sha256(primary),"writes":writes}))
			witness.close()
			OS.kill(OS.get_process_id())
		return result

const SUFFIXES := ["", ".bak", ".tmp", ".bak.tmp", ".g34c-previous", ".g34c-previous.tmp",
	".g34c-transaction", ".g34c-transaction/intent", ".g34c-transaction/backup", ".bak/sentinel"]

func _extra_check() -> void:
	_set_marker("r01_save_" + _arg("--g34c-case",""))
	var path: String = app.session_path
	if path != _thermal_dir.path_join("slot.json") or not app.g34c_import_path.is_empty() and app.g34c_import_path != _thermal_dir.path_join("b-source.json"):
		checks.isolated = false
		return
	checks.isolated = true
	match _arg("--g34c-case",""):
		"faults": await _fault_matrix(path)
		"interruption": _interrupted(path)
		"recovery": await _cold_recovery(path)
		"off": await _off_recovery(path)
		"sold": await _sold(path)
		_: checks.unknownCase = false

func _hashes(path: String) -> Dictionary:
	var entries := {}
	for suffix in SUFFIXES:
		var file: String = path + suffix
		var exists := FileAccess.file_exists(file)
		var directory := DirAccess.dir_exists_absolute(file)
		entries[suffix] = {"type":"directory" if directory else ("file" if exists else "absent"),
			"bytes":FileAccess.get_file_as_bytes(file).size() if exists and not directory else null,
			"sha256":FileAccess.get_sha256(file) if exists and not directory else null}
	return entries

func _semantic(saved: Dictionary) -> Dictionary:
	return {"marker":saved.get("diveJournal"),"weather":saved.get("weather"),"audio":saved.get("audio"),
		"position":saved.get("player",{}).get("pos"),"observations":saved.get("diveObservationsV1")}

func _source_arg() -> String:
	var source := _arg("--r01-source-slot","")
	assert(source.begins_with("/tmp/te-g34c-") and not source.contains(".."))
	return source

func _stage_b() -> Dictionary:
	var source := _arg("--r01-b-source","")
	assert(source.begins_with("/tmp/te-g34c-") and not source.contains(".."))
	assert(DirAccess.copy_absolute(source, app.g34c_import_path) == OK)
	assert(DirAccess.copy_absolute(source, app.g34c_import_path + ".bak") == OK)
	return _hashes(app.g34c_import_path)

func _fault_matrix(path: String) -> void:
	var b_before := _stage_b()
	await _tap(KEY_F5)
	checks.requiresBReadOnlyImport = not FileAccess.file_exists(path) and app.life_ui.toast_label.text.contains("F9")
	await _tap(KEY_F9)
	await _pause(.45)
	var imported := _fixture_json(app.g34c_import_path)
	var b_checks := _loaded_rich(imported)
	_data["richImport"] = b_checks
	checks.richB = not b_checks.values().has(false)
	var samples: Array[String] = []
	var rounds := []
	for key in [KEY_NONE, KEY_N, KEY_R]:
		if key != KEY_NONE:
			await _tap(key)
		await _tap(KEY_F5)
		await _pause(.2)
		var payload := _fixture_json(path)
		if payload.is_empty():
			checks.nativeF5 = false
			_data["toast"] = app.life_ui.toast_label.text
			return
		var raw := FileAccess.get_file_as_string(path)
		samples.append(raw)
		rounds.append({"files":_hashes(path),"fields":_semantic(payload),"toast":app.life_ui.toast_label.text})
	_data["rounds"] = rounds
	checks.nativeRotations = rounds[1].files[".bak"] == rounds[0].files[""] and rounds[2].files[".bak"] == rounds[1].files[""] \
		and rounds[0].fields != rounds[1].fields and rounds[1].fields != rounds[2].fields and rounds[0].fields != rounds[2].fields
	# These are three different, actually saved C versions. Newest serves as intended next candidate.
	for mode in ["write", "temp-verify", "rename", "single", "double", "post", "post-double", "first-post"]:
		var dir := _thermal_dir.path_join(mode)
		DirAccess.make_dir_absolute(dir)
		_run_fault(dir.path_join("slot.json"), samples, mode)
	checks.bReadOnly = _hashes(app.g34c_import_path) == b_before
	_data["bPair"] = b_before

func _run_fault(path: String, samples: Array[String], mode: String) -> void:
	assert(path.begins_with(_thermal_dir + "/"))
	if mode != "first-post":
		_write_fixture(path, samples[1])
	if mode in ["single", "double"]:
		DirAccess.make_dir_absolute(path + ".bak")
		_write_fixture(path + ".bak/sentinel", samples[0])
	else:
		_write_fixture(path + ".bak", samples[0])
	var before := _hashes(path)
	var candidate := "{invalid" if mode == "temp-verify" else samples[2]
	var probe := FaultWriter.new()
	probe.live = app
	probe.primary = path
	probe.mode = mode
	probe.candidate = candidate
	# Preserve the same production path, including C's fail-closed native atomic write behavior.
	probe.g34c_enabled = true
	var result := probe._write_g34c_pair(path, app._read_and_validate_save_file(path), candidate, mode == "write", mode == "rename")
	var after := _hashes(path)
	var row := {"before":before,"after":after,"result":result,"realPostCommit":probe.post_commit,"writes":probe.writes}
	_data[mode] = row
	var reasons := {"write":"WRITE_OPEN_FAILED", "temp-verify":"TEMP_VERIFY_FAILED", "rename":"ATOMIC_RENAME_FAILED",
		"single":"BACKUP_ROTATION_FAILED", "double":"SAVE_ROLLBACK_FAILED", "post":"POST_COMMIT_VERIFY_FAILED",
		"post-double":"SAVE_ROLLBACK_FAILED","first-post":"POST_COMMIT_VERIFY_FAILED"}
	var preserved: bool = before == after if mode in ["write","temp-verify","rename","single","post"] else (
		after[".bak"] == before[".bak"] and after[".bak/sentinel"] == before[".bak/sentinel"] and
		(after[".g34c-previous"] == before[""] if mode != "first-post" else after[".g34c-transaction/backup"] == before[".bak"]))
	if mode in ["double","post-double","first-post"]:
		preserved = preserved and after[""].sha256 == candidate.sha256_text() and not result.message.contains("保持原样")
	checks[mode] = not result.ok and str(result.reason).begins_with(reasons[mode]) and preserved \
		and (not mode.contains("post") or probe.post_commit)
	probe.free()

func _interrupted(path: String) -> void:
	var source := _source_arg()
	var samples: Array[String] = [FileAccess.get_file_as_string(source + ".bak"), FileAccess.get_file_as_string(source),
		FileAccess.get_file_as_string(source.get_base_dir().path_join("double/slot.json"))]
	# The stored candidate may match the newest source; use the two older proven A/B inputs.
	samples[0] = FileAccess.get_file_as_string(source.get_base_dir().path_join("double/slot.json.bak/sentinel"))
	samples[1] = FileAccess.get_file_as_string(source.get_base_dir().path_join("double/slot.json.g34c-previous"))
	assert(samples[0].sha256_text() != samples[1].sha256_text() and samples[1].sha256_text() != samples[2].sha256_text())
	_run_fault(path, samples, "interrupt")

func _stage_artifacts(path: String, source: String) -> void:
	for suffix in SUFFIXES:
		if suffix == ".bak/sentinel" or suffix == "":
			continue
		if DirAccess.dir_exists_absolute(source + suffix):
			assert(DirAccess.make_dir_absolute(path + suffix) == OK)
		elif FileAccess.file_exists(source + suffix):
			assert(DirAccess.copy_absolute(source + suffix, path + suffix) == OK)

func _cold_recovery(path: String) -> void:
	var source := _source_arg()
	var b_before := _stage_b()
	var pending_path := path + ".g34c-previous"
	_stage_artifacts(path, source)
	var transfer := _hashes(path)
	_data["crossProcess"] = {"written":_hashes(source),"started":transfer}
	checks.crossProcessExact = transfer == _hashes(source)
	var expected := _fixture_json(pending_path)
	var variant := _arg("--r01-recovery-variant","intact")
	match variant:
		"corrupt-primary": _write_fixture(path, "{bad primary")
		"pending-only":
			DirAccess.remove_absolute(path)
			DirAccess.remove_absolute(path + ".bak")
		"missing-primary": DirAccess.remove_absolute(path)
		"corrupt-pending": _write_fixture(pending_path, "{bad previous")
		"conflict": _write_fixture(path, FileAccess.get_file_as_string(path + ".bak"))
		"legacy":
			for suffix in ["", ".bak", ".g34c-transaction/intent", ".g34c-transaction/backup", ".g34c-transaction"]:
				assert(DirAccess.remove_absolute(path + suffix) == OK)
	var clear := variant in ["intact", "corrupt-primary", "missing-primary", "post-double"]
	var before := _hashes(path)
	var rounds := []
	for cycle in 2:
		await _tap(KEY_F5)
		var save_toast: String = app.life_ui.toast_label.text
		await _tap(KEY_F9)
		await _pause(.35)
		var load_toast: String = app.life_ui.toast_label.text
		var fields := _loaded_rich(expected) if clear else {}
		rounds.append({"files":_hashes(path),"saveToast":save_toast,"loadToast":load_toast,"state":fields})
		checks["cycle%d" % cycle] = before == _hashes(path) and save_toast.contains("暂停") \
			and (load_toast.contains("只读载入") and not fields.values().has(false) if clear else load_toast.contains("无法确认")) \
			and not app._g34c_imported
	_data["recovery"] = {"variant":variant,"before":before,"rounds":rounds}
	checks.bSourceUnchanged = b_before == _hashes(app.g34c_import_path)
	if variant == "intact":
		# Demonstrate operator resolution on a second copy. Keep the original attempt's bytes.
		var archive := _thermal_dir.path_join("operator-archive")
		DirAccess.make_dir_absolute(archive)
		for suffix in SUFFIXES:
			if DirAccess.dir_exists_absolute(path + suffix) and suffix == ".g34c-transaction":
				DirAccess.make_dir_absolute(archive.path_join("slot.json") + suffix)
			elif FileAccess.file_exists(path + suffix):
				DirAccess.copy_absolute(path + suffix,archive.path_join("slot.json") + suffix)
		checks.archivedExact = _hashes(archive.path_join("slot.json")) == before
		if not checks.archivedExact:
			return
		assert(DirAccess.copy_absolute(pending_path,path) == OK)
		for suffix in [".g34c-previous", ".g34c-transaction/intent", ".g34c-transaction/backup", ".g34c-transaction"]:
			assert(DirAccess.remove_absolute(path + suffix) == OK)
		var restored := _hashes(path)
		await _tap(KEY_F9)
		await _pause(.35)
		await _tap(KEY_N)
		await _tap(KEY_F5)
		var rotated := _hashes(path)
		checks.savesAfterResolution = restored[""] == before[".g34c-previous"] and rotated[".bak"] == restored[""] \
			and rotated[""] != restored[""] and rotated[".g34c-transaction"].type == "absent"
		_data["operatorResolution"] = {"restored":restored,"rotated":rotated}

func _off_recovery(path: String) -> void:
	var source := _source_arg()
	_stage_artifacts(path, source)
	var protected_path := path.get_base_dir().path_join(C.SLOT.get_file())
	assert(DirAccess.copy_absolute(path, protected_path) == OK)
	_stage_artifacts(protected_path, source)
	var before := _hashes(path)
	var canonical := _hashes(protected_path)
	await _tap(KEY_F5)
	var save_toast: String = app.life_ui.toast_label.text
	await _tap(KEY_F9)
	var load_toast: String = app.life_ui.toast_label.text
	var responses := {}
	for suffix in ["", ".bak", ".g34c-previous", ".g34c-transaction/backup", ".g34c-transaction/intent"]:
		responses[suffix] = {"load":app.load_session_state(protected_path + suffix).get("reason"),"save":app.save_session_state(protected_path + suffix).get("reason")}
	checks.offNative = load_toast.contains("不兼容") and save_toast.contains("不兼容") and before == _hashes(path)
	checks.offCanonical = canonical == _hashes(protected_path) and responses.values().all(func(row): return row.load == "INCOMPATIBLE_G34C" and row.save == "INCOMPATIBLE_G34C")
	_data["off"] = {"files":before,"canonical":canonical,"responses":responses,"loadToast":load_toast,"saveToast":save_toast}
	var b_source := _arg("--r01-b-source","")
	if not b_source.is_empty():
		assert(b_source.begins_with("/tmp/te-g34c-") and not b_source.contains(".."))
		var b_path := path.get_base_dir().path_join("b-with-c-recovery.json")
		assert(DirAccess.copy_absolute(b_source,b_path) == OK and DirAccess.copy_absolute(b_source,b_path + ".bak") == OK)
		assert(DirAccess.copy_absolute(source + ".g34c-previous",b_path + ".g34c-previous") == OK)
		var b_before := _hashes(b_path)
		var b_load: Dictionary = app.load_session_state(b_path)
		var b_save: Dictionary = app.save_session_state(b_path)
		checks.offBRemainsExact = not b_load.loaded and not b_save.saved and b_before == _hashes(b_path) \
			and b_load.reason == "INCOMPATIBLE_G34C" and b_save.reason == "INCOMPATIBLE_G34C"
		_data["offB"] = {"before":b_before,"after":_hashes(b_path),"read":b_load.reason,"write":b_save.reason}

func _sold(path: String) -> void:
	if _arg("--r01-sold-backup","no") == "yes":
		assert(DirAccess.copy_absolute(path,path + ".bak") == OK)
		_write_fixture(path,"{broken primary")
	var before := _hashes(path)
	var expected := _fixture_json(path) if before[".bak"].type == "absent" else _fixture_json(path + ".bak")
	await _tap(KEY_F9)
	await _pause(.4)
	var fields := _loaded_rich(expected, true)
	checks.coldSoldOut = int(expected.inventory.stacks.get(ITEM,0)) == 0 and int(boat.cargo.get(ITEM,0)) == 0 and \
		C.ABALONE_IDS.any(func(id): return expected.inventory.renewable.has(id)) and not app.marine_journal.observed.is_empty()
	checks.loadedHistoricalFields = not fields.values().has(false) and before == _hashes(path)
	_data["sold"] = {"before":before,"after":_hashes(path),"fields":fields,"savedFeet":expected.player.pos,
		"feet":_bare(pilot.global_position),"toast":app.life_ui.toast_label.text}

func _loaded_rich(saved: Dictionary, safe_water := false) -> Dictionary:
	var town: Dictionary = saved.worldStates.get("town",{})
	var inventory: Dictionary = app.inventory.serialize()
	var feet := _point(saved.player.pos)
	var delta: Vector3 = pilot.global_position - feet
	var cat_state: Dictionary = app.cat_companion.serialize()
	var expected_cat: Dictionary = saved.get("cat",{})
	return {"inventory":_same_counts(inventory.stacks,saved.inventory.stacks),
		"history":_same_counts(inventory.collectedForage,saved.inventory.collectedForage),
		"renewable":JSON.stringify(inventory.renewable) == JSON.stringify(saved.inventory.renewable),
		"cargo":_same_counts(boat.cargo,town.get("coastalBoat",{}).get("cargo",{})),
		"tasks":app.residents.progress == saved.residentLife.quests,
		"relationships":app.residents.relationships == saved.residentLife.relationships,
		"story":app.residents.story.facts == saved.residentLife.story.facts,
		"home":JSON.stringify(app.placed_items_by_world) == JSON.stringify(saved.placedByWorld),
		"cat":cat_state.get("catId") == expected_cat.get("catId") and cat_state.get("archetypeId") == expected_cat.get("archetypeId")
			and _point(cat_state.get("pos",[0,0,0])).distance_to(_point(expected_cat.get("pos",[0,0,0]))) < 2.5,
		"position":Vector2(delta.x,delta.z).length() < 1.0 and (pilot.water_mode != pilot.WaterMode.LAND if safe_water else absf(delta.y) < 1.0),
		"observations":app.marine_journal.observed == saved.get("diveObservationsV1",[]),
		"weather":app.lighting.current_weather == saved.weather}
