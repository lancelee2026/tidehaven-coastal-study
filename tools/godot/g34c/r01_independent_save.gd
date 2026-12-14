extends "r01_save.gd"

# QA-only detached node. It executes the locked transaction and base atomic writer.
# The scene supplies the same schema validator as its real F5/F9 entry points.
class BoundaryProbe extends "res://scripts/main.gd":
	var scene: Node
	var slot: String
	var fault: String
	var next_digest: String
	var witness_callback: Callable
	var writes: Array = []
	var observed_commit := false
	var archive_blocked := false

	func _read_and_validate_save_file(path: String, legacy := false, g33a := false, g34b := false) -> Dictionary:
		var decoded: Dictionary = scene._read_and_validate_save_file(path,legacy,g33a,g34b)
		if path == slot and fault in ["post","post-double","first-post"] and not observed_commit \
				and decoded.get("ok") and FileAccess.get_sha256(path) == next_digest:
			observed_commit = true
			return {"ok":false,"reason":"QA_VERIFIER_REJECTED_COMMITTED_C"}
		return decoded

	func _g34c_stamp(path: String) -> String:
		var actual := super._g34c_stamp(path)
		if fault == "archive" and not archive_blocked and path == slot+".bak" and actual.length() == 64:
			archive_blocked = DirAccess.make_dir_absolute(slot+".g34c-transaction/backup") == OK
		return actual

	func _atomic_write_verified_json(path: String, data: String, fail_write := false, fail_rename := false) -> Dictionary:
		var restoring := path == slot and data.sha256_text() != next_digest
		var blocked := false
		if restoring and fault in ["rotation-double","post-double"]:
			blocked = DirAccess.make_dir_absolute(slot+".tmp") == OK
		var result := super._atomic_write_verified_json(path,data,fail_write,fail_rename)
		writes.append({"leaf":path.get_file(),"result":result,"rollback":restoring,"tempBlocked":blocked,
			"sha256AtReturn":FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null})
		if fault == "interrupt-primary" and path == slot and not restoring and result.ok:
			witness_callback.call("after primary verified, before backup rotation",writes)
			OS.kill(OS.get_process_id())
		return result

	func _g34c_finish_transaction(path: String, previous_hash: String) -> bool:
		if fault == "interrupt-rotation":
			witness_callback.call("primary and rotation verified, before cleanup",writes)
			OS.kill(OS.get_process_id())
		if fault == "cleanup-obstruction":
			DirAccess.make_dir_absolute(path+".g34c-transaction/qa-residue")
		return super._g34c_finish_transaction(path,previous_hash)

const PENDING := ".g34c-previous"
const TX := ".g34c-transaction"

func _extra_check() -> void:
	var mode := _arg("--g34c-case","")
	var path: String = app.session_path
	_set_marker("r01_iqa_"+mode)
	checks.sandbox = path == _thermal_dir.path_join("slot.json")
	if not checks.sandbox:
		return
	match mode:
		"matrix": await _matrix(path)
		"interrupt-primary","interrupt-rotation","cleanup-obstruction":
			_probe(path,mode,_versions())
		"restart": await _restart(path)
		"variants": await _variants(path)
		"pending-only": await _pending_only(path)
		"operator": await _resolved(path)
		"off": await _off_recovery(path)
		"sold":
			await _sold(path)
			var y: float = pilot.global_position.y
			var line: float = app.worlds.reef_water.waterline()
			_data.sold["waterline"] = line
			_data.sold["positionDelta"] = _bare(pilot.global_position-_point(_data.sold.savedFeet))
			checks.nearSafeSurface = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM and absf((line-.43)-y)<.30
		_: checks.unknownCase = false

func _versions() -> Array[String]:
	var vault := _arg("--iqa-versions","")
	assert(vault.begins_with("/tmp/te-g34c-iqa-r01-") and not vault.contains(".."))
	return [FileAccess.get_file_as_string(vault+"/A.json"),FileAccess.get_file_as_string(vault+"/B.json"),
		FileAccess.get_file_as_string(vault+"/C.json")]

func _matrix(path: String) -> void:
	var source_before := _stage_b()
	await _tap(KEY_F5)
	checks.requiresImport = _hashes(path)[""].type == "absent" and app.life_ui.toast_label.text.contains("F9")
	await _tap(KEY_F9)
	await _pause(.4)
	var imported := _fixture_json(app.g34c_import_path)
	var rich := _loaded_rich(imported)
	_data["importedB"] = {"fields":rich,"files":source_before}
	checks.richB = app._g34c_imported and not rich.values().has(false)
	var natural := []
	var values: Array[String] = []
	for key in [KEY_NONE,KEY_R,KEY_N]:
		if key != KEY_NONE:
			await _tap(key)
		await _tap(KEY_F5)
		await _pause(.2)
		var saved := _fixture_json(path)
		checks.normalPayload = not saved.is_empty() and saved.get("schemaVersion") == "2.1.0" \
			and saved.get("townStory") == "g33b" and saved.get("residentLife",{}).get("version") == 3 and saved.get("diveJournal") == "g34c"
		if not checks.normalPayload:
			return
		values.append(FileAccess.get_file_as_string(path))
		natural.append({"files":_hashes(path),"fields":_semantic(saved),"toast":app.life_ui.toast_label.text})
	_data["native"] = natural
	checks.twoRotations = natural[1].files[".bak"] == natural[0].files[""] and natural[2].files[".bak"] == natural[1].files[""] \
		and _clean(natural[2].files) and natural[0].fields != natural[1].fields and natural[1].fields != natural[2].fields
	await _tap(KEY_N)
	await _tap(KEY_F9)
	await _pause(.4)
	var expected := _fixture_json(path)
	checks.nativeF9Restored = app.audio_env.scuba_gear_mode == expected.audio.scubaGearMode \
		and not _loaded_rich(expected).values().has(false)
	checks.readOnlyB = source_before == _hashes(app.g34c_import_path)
	var dir := _thermal_dir+"/versions"
	DirAccess.make_dir_absolute(dir)
	var versions: Array[String] = [values[1],values[0],values[2]]
	var identities := {}
	for i in 3:
		var label: String = ["A","B","C"][i]
		_write_fixture(dir+"/"+label+".json",versions[i])
		identities[label] = {"sha256":versions[i].sha256_text(),"fields":_semantic(JSON.parse_string(versions[i]))}
	_data["versions"] = identities
	checks.threeDistinct = identities.A.sha256 != identities.B.sha256 and identities.A.sha256 != identities.C.sha256 and identities.B.sha256 != identities.C.sha256
	for fault in ["write","invalid","rename","rotation-single","rotation-double","post","post-double","first-post","archive"]:
		var folder: String = _thermal_dir+"/"+fault
		DirAccess.make_dir_absolute(folder)
		_probe(folder+"/slot.json",fault,versions)
		_write_report()
		if not checks[fault] and fault in ["rotation-double","post-double","first-post"]:
			return

func _clean(snapshot: Dictionary) -> bool:
	for suffix in SUFFIXES:
		if suffix not in ["",".bak"] and snapshot[suffix].type != "absent":
			return false
	return true

func _probe(path: String, fault: String, versions: Array[String]) -> void:
	assert(path.begins_with(_thermal_dir+"/"))
	if fault != "first-post":
		_write_fixture(path,versions[0])
	if fault.begins_with("rotation-"):
		DirAccess.make_dir_absolute(path+".bak")
		_write_fixture(path+".bak/sentinel",versions[1])
	else:
		_write_fixture(path+".bak",versions[1])
	var before := _hashes(path)
	var primary_sha := versions[0].sha256_text()
	var backup_sha := versions[1].sha256_text()
	var candidate := "{qa-invalid" if fault == "invalid" else versions[2]
	var probe := BoundaryProbe.new()
	probe.scene = app
	probe.slot = path
	probe.fault = fault
	probe.next_digest = candidate.sha256_text()
	probe.g34c_enabled = true
	probe.witness_callback = func(boundary, trail):
		var witness := {"pid":OS.get_process_id(),"boundary":boundary,"before":before,"atSignal":_hashes(path),
			"A":primary_sha,"B":backup_sha,"C":candidate.sha256_text(),"writerTrace":trail}
		_write_fixture(_thermal_dir+"/interruption.json",JSON.stringify(witness))
		_data["interruption"] = witness
		_write_report()
	var previous: Dictionary = app._read_and_validate_save_file(path)
	var answer := probe._write_g34c_pair(path,previous,candidate,fault=="write",fault=="rename")
	var after := _hashes(path)
	var expected := {"write":"WRITE_OPEN_FAILED","invalid":"TEMP_VERIFY_FAILED","rename":"ATOMIC_RENAME_FAILED",
		"rotation-single":"BACKUP_ROTATION_FAILED","rotation-double":"SAVE_ROLLBACK_FAILED",
		"post":"POST_COMMIT_VERIFY_FAILED","post-double":"SAVE_ROLLBACK_FAILED","first-post":"POST_COMMIT_VERIFY_FAILED",
		"archive":"G34C_BACKUP_STAGE_FAILED"}
	var okay: bool = not answer.ok and str(answer.get("reason","")).begins_with(expected.get(fault,"never"))
	if fault in ["write","invalid","rename","rotation-single","post"]:
		okay = okay and before == after and answer.message.contains("保持原样")
	elif fault == "rotation-double":
		okay = okay and after[PENDING].sha256 == primary_sha and after[".bak/sentinel"].sha256 == backup_sha \
			and after[""].sha256 == probe.next_digest and after[".tmp"].type == "directory"
	elif fault == "post-double":
		okay = okay and after[PENDING].sha256 == primary_sha and after[".bak"].sha256 == backup_sha \
			and after[TX+"/backup"].sha256 == backup_sha and after[""].sha256 == probe.next_digest and after[".tmp"].type == "directory"
	elif fault == "first-post":
		okay = okay and after[PENDING].type == "absent" and after[".bak"].sha256 == backup_sha \
			and after[TX+"/backup"].sha256 == backup_sha and after[""].sha256 == probe.next_digest
	elif fault == "archive":
		okay = okay and after[""] == before[""] and after[".bak"] == before[".bak"] and probe.archive_blocked
	elif fault == "cleanup-obstruction":
		okay = answer.ok and answer.get("cleanupPending",false) and after[""].sha256 == probe.next_digest \
			and after[".bak"].sha256 == primary_sha and after[PENDING].type == "absent" and after[TX].type == "directory"
	if fault in ["post","post-double","first-post"]:
		okay = okay and probe.observed_commit
	var hashes := {"A":primary_sha,"B":backup_sha,"C":probe.next_digest}
	var intent := _fixture_json(path+TX+"/intent")
	_data[fault] = {"before":before,"after":after,"result":answer,"matchedVersions":hashes,"intent":intent,
		"verifiedCBeforeInjectedFailure":probe.observed_commit,"writerTrace":probe.writes}
	checks[fault] = okay
	probe.free()

func _hashes(path: String) -> Dictionary:
	var files := super._hashes(path)
	var residue := path+TX+"/qa-residue"
	files[TX+"/qa-residue"] = {"type":"directory" if DirAccess.dir_exists_absolute(residue) else "absent",
		"bytes":null,"sha256":null}
	return files

func _stage_artifacts(path: String, source: String) -> void:
	super._stage_artifacts(path,source)
	if DirAccess.dir_exists_absolute(source+TX+"/qa-residue"):
		assert(DirAccess.make_dir_absolute(path+TX+"/qa-residue") == OK)

func _restart(path: String) -> void:
	var source := _source_arg()
	_stage_artifacts(path,source)
	var transfer := _hashes(path)
	var b := _stage_b()
	var expect := _fixture_json(path+PENDING)
	var confirmed := not expect.is_empty() and _arg("--iqa-blocked","no") != "yes"
	var log_rows := []
	_data["crossProcess"] = {"source":_hashes(source),"onEntry":transfer,"isolatedB":b,"rounds":log_rows}
	checks.equalHandoff = transfer == _hashes(source)
	for i in 2:
		await _tap(KEY_F9)
		await _pause(.4)
		var read: String = app.life_ui.toast_label.text
		var fields := _loaded_rich(expect) if confirmed else {}
		await _tap(KEY_F5)
		var write: String = app.life_ui.toast_label.text
		var after := _hashes(path)
		checks["round%d"%i] = after == transfer and not app._g34c_imported and write.contains("暂停") \
			and (read.contains("只读载入") and not fields.values().has(false) if confirmed else read.contains("无法确认"))
		log_rows.append({"readNotice":read,"writeNotice":write,"after":after,"fields":fields})
	checks.bSourceRetained = _hashes(app.g34c_import_path) == b

func _variants(path: String) -> void:
	var source := _source_arg()
	var b := _stage_b()
	_stage_artifacts(path,source)
	var expected := _fixture_json(path+PENDING)
	var data := {}
	_data["variantCases"] = data
	for variant in ["missing-main","corrupt-main","bad-intent","valid-conflict","bad-pending","orphan-pending"]:
		_write_fixture(path,FileAccess.get_file_as_string(source))
		_write_fixture(path+PENDING,FileAccess.get_file_as_string(source+PENDING))
		_write_fixture(path+TX+"/intent",FileAccess.get_file_as_string(source+TX+"/intent"))
		match variant:
			"missing-main": DirAccess.remove_absolute(path)
			"corrupt-main": _write_fixture(path,"{bad primary")
			"bad-intent": _write_fixture(path+TX+"/intent","{damaged intent")
			"valid-conflict": _write_fixture(path,FileAccess.get_file_as_string(source+".bak"))
			"bad-pending": _write_fixture(path+PENDING,"{damaged pending")
			"orphan-pending": DirAccess.remove_absolute(path+TX+"/intent")
		var before := _hashes(path)
		var live_before := _live_witness()
		var loaded: Dictionary = app.load_session_state()
		var save: Dictionary = app.save_session_state()
		var after := _hashes(path)
		var valid: bool = variant in ["missing-main","corrupt-main"]
		var fields := _loaded_rich(expected) if valid else {}
		var unchanged_state := _live_witness() == live_before
		checks[variant] = before == after and not save.saved and save.reason == "G34C_RECOVERY_PENDING" \
			and (loaded.get("recoveryReadOnly",false) and not fields.values().has(false) if valid else \
				not loaded.loaded and loaded.reason == "G34C_RECOVERY_UNCONFIRMED" and unchanged_state)
		data[variant] = {"before":before,"after":after,"read":loaded.get("reason"),"readOnly":loaded.get("recoveryReadOnly",false),
			"stateUnchanged":unchanged_state,"write":save.reason,"fields":fields}
	checks.bSourceRetained = _hashes(app.g34c_import_path) == b

func _pending_only(path: String) -> void:
	var source := _source_arg()
	var b := _stage_b()
	assert(DirAccess.copy_absolute(source+PENDING,path+PENDING) == OK)
	var prior := _hashes(path)
	var state := _live_witness()
	for i in 2:
		var loaded: Dictionary = app.load_session_state()
		var saved: Dictionary = app.save_session_state()
		var now := _hashes(path)
		checks["pendingOnly%d"%i] = not loaded.loaded and loaded.reason == "G34C_RECOVERY_UNCONFIRMED" \
			and not saved.saved and saved.reason == "G34C_RECOVERY_PENDING" and state == _live_witness() and now == prior
		_data["pendingOnly%d"%i] = {"load":loaded.reason,"save":saved.reason,"before":prior,"after":now}
	checks.pendingOnlyNoBImport = not app._g34c_imported and _hashes(app.g34c_import_path) == b

func _live_witness() -> String:
	return JSON.stringify([pilot.get_pose_dict(),app.inventory.serialize(),app.marine_journal.observed,
		app.lighting.current_weather,app.residents.story.facts]).sha256_text()

func _resolved(path: String) -> void:
	var archive := _source_arg()
	var expected := _fixture_json(path)
	var before := _hashes(path)
	var staged := DirAccess.copy_absolute(archive+".bak",path+".bak") == OK
	checks.manualStagedHashMatch = staged and _hashes(path)[".bak"] == _hashes(archive)[".bak"] \
		and before[""] == _hashes(archive)[PENDING]
	await _tap(KEY_F9)
	await _pause(.4)
	var fields := _loaded_rich(expected)
	checks.nativeF9ManualSelection = not fields.values().has(false)
	await _tap(KEY_R)
	await _tap(KEY_F5)
	await _pause(.25)
	var after := _hashes(path)
	checks.normalRotationResumed = after[".bak"] == before[""] and after[""] != before[""] and _clean(after)
	_data["manualSelection"] = {"archive":_hashes(archive),"selected":before[""],"after":after,"fields":fields,"manual":true}
