extends "development.gd"

# Reuse the locked pair writer. This detached node delegates validation and
# atomic I/O to the running scene. Only this QA node supplies the fault seam.
class PairFaultProbe extends "res://scripts/main.gd":
	var live_scene: Node
	var primary: String
	var mode: String
	var writes: Array = []

	func _atomic_write_verified_json(dst_path: String, json_str: String, simulate_write_fail: bool = false, simulate_rename_fail: bool = false) -> Dictionary:
		var rollback := dst_path == primary and writes.size() == 2
		if rollback and mode == "double":
			DirAccess.make_dir_absolute(primary + ".tmp")
		var result: Dictionary = live_scene._atomic_write_verified_json(dst_path, json_str, simulate_write_fail, simulate_rename_fail)
		writes.append({"file": dst_path.get_file(), "rollback": rollback, "result": result.duplicate()})
		return result

func _save_contract() -> void:
	var path: String = app.session_path
	var mode := _arg("--g34c-case", "save")
	_set_marker("independent_save_" + mode)
	var b_path: String = app.g34c_import_path
	if mode == "off":
		var before := _pair(path)
		var c_name := path.get_base_dir().path_join(C.SLOT.get_file())
		for suffix in ["", ".bak"]:
			checks["canonicalCopy"+suffix] = DirAccess.copy_absolute(path+suffix, c_name+suffix) == OK
		var canonical := _pair(c_name)
		var denied := _try_pair(path)
		var default_save: Dictionary = app.save_session_state()
		checks.offRejectsInjectedPair = denied.load == "INCOMPATIBLE_G34C" and denied.save == "INCOMPATIBLE_G34C" and before == _pair(path)
		checks.offRejectsCanonicalPair = _try_pair(c_name).load == "INCOMPATIBLE_G34C" and _try_pair(c_name).save == "INCOMPATIBLE_G34C" and canonical == _pair(c_name)
		checks.offActiveSlotRefusesC = not default_save.saved
		_data["offPairs"] = {"active": before, "protected": canonical}
		return
	if mode == "replay":
		if _arg("--qa-sold-backup", "no") == "yes":
			checks.soldOutBackupStaged = DirAccess.copy_absolute(path,path+".bak") == OK
			_write_fixture(path,"{corrupt primary")
		var before := _pair(path)
		var expected := _fixture_json(path) if not _fixture_json(path).is_empty() else _fixture_json(path+".bak")
		await _tap(KEY_F9)
		await _pause(.55)
		checks.nativeColdF9 = not expected.is_empty() and _loaded_fields(expected).values().all(func(v): return v)
		checks.soldOutHistory = _sold_out(expected)
		checks.readOnly = before == _pair(path)
		_data["reload"] = {"paths": before, "state": _loaded_fields(expected), "soldOut": checks.soldOutHistory}
		return

	var fixture := _arg("--g34c-seed", "")
	checks.stagedB = b_path.begins_with(_thermal_dir+"/") and DirAccess.copy_absolute(fixture,b_path) == OK 		and DirAccess.copy_absolute(fixture,b_path+".bak") == OK
	if not checks.stagedB:
		return
	var original_b := _pair(b_path)
	var b := _fixture_json(b_path)
	var f5_first: Dictionary = app.save_session_state()
	checks.requiresImportBeforeF5 = f5_first.get("reason") == "G34C_IMPORT_REQUIRED" and not app._slot_pair_exists(path)
	await _tap(KEY_F9)
	await _pause(.45)
	var imported := _loaded_fields(b)
	checks.mainImport = app._g34c_imported and imported.values().all(func(v): return v)
	_write_fixture(b_path, "{damaged primary")
	var backup_import: Dictionary = app.load_session_state()
	checks.backupImport = backup_import.get("importedG34B",false) and _loaded_fields(b).values().all(func(v): return v)
	checks.backupImportReadOnly = FileAccess.get_file_as_string(b_path) == "{damaged primary" and _pair(b_path).backup == original_b.backup
	DirAccess.copy_absolute(fixture,b_path)
	await _tap(KEY_F5)
	await _pause(.3)
	var first := _fixture_json(path)
	checks.firstNativeC = first.get("diveJournal") == "g34c" and first.get("diveObservationsV1") == []
	if not checks.firstNativeC:
		return
	var first_pair := _pair(path)
	await _tap(KEY_N)
	await _tap(KEY_F5)
	await _pause(.3)
	var second := _fixture_json(path)
	var second_pair := _pair(path)
	await _tap(KEY_N)
	await _tap(KEY_F9)
	await _pause(.4)
	checks.nativeF9Restored = app.audio_env.scuba_gear_mode == second.audio.scubaGearMode
	await _tap(KEY_N)
	await _tap(KEY_Y)
	await _tap(KEY_F5)
	await _pause(.3)
	var third := _fixture_json(path)
	var third_pair := _pair(path)
	checks.twoNativeRotations = second_pair.backup == first_pair.primary and third_pair.backup == second_pair.primary and third.audio != second.audio and second.audio != first.audio
	_data["rotations"] = {"first":first_pair,"second":second_pair,"third":third_pair,
		"changedFieldsSecond":_changed(first,second),"changedFieldsThird":_changed(second,third)}
	var storage_only := _arg("--qa-actual-sale", "")
	if not storage_only.is_empty():
		var sold := _fixture_json(storage_only)
		checks.developmentSaleFixture = _sold_out(sold)
		_data["saleFixture"] = {"sha256":FileAccess.get_sha256(storage_only),"soldOutWithHistory":checks.developmentSaleFixture}
	var primary_text := FileAccess.get_file_as_string(path)
	var backup_text := FileAccess.get_file_as_string(path+".bak")
	for fault in ["simulateWriteFail","simulateRenameFail"]:
		var write: Dictionary = app.save_session_state("",{fault:true})
		checks[fault] = not write.saved and _pair(path) == third_pair
		_data[fault] = write.reason
	_rejection_matrix(path, primary_text, backup_text, b)
	checks.bUnchanged = _pair(b_path) == original_b
	_data["bImport"] = {"before":original_b,"after":_pair(b_path),"fieldChecks":imported}
	# Exercise actual backup rename failure with the normal app save entry point.
	DirAccess.remove_absolute(path+".bak")
	DirAccess.make_dir_absolute(path+".bak")
	_write_fixture(path+".bak/sentinel",backup_text)
	await _tap(KEY_N)
	var single: Dictionary = app.save_session_state()
	_data["singleFault"] = {"reason":single.get("reason"),"result":_pair(path),
		"obstructedBackup":_fingerprint(path+".bak/sentinel")}
	checks.singleFaultRestoresOldPrimary = single.get("reason") == "BACKUP_ROTATION_FAILED" and _pair(path).primary == third_pair.primary
	_dir_fixture_cleanup(path+".bak")
	_write_fixture(path+".bak",backup_text)
	# Last: loss is an immediate stop for the affected path. A QA-only hook
	# puts a directory in the actual rollback temp path just before opening it.
	var fault_dir := _thermal_dir + "/double"
	DirAccess.make_dir_absolute(fault_dir)
	var probe_path := fault_dir + "/slot.json"
	_write_fixture(probe_path,primary_text)
	DirAccess.make_dir_absolute(probe_path+".bak")
	_write_fixture(probe_path+".bak/sentinel",backup_text)
	var probe := PairFaultProbe.new()
	probe.live_scene = app
	probe.primary = probe_path
	probe.mode = "double"
	var probe_before := _pair(probe_path)
	var old: Dictionary = app._read_and_validate_save_file(probe_path)
	var result := probe._write_g34c_pair(probe_path,old,backup_text,false,false)
	var probe_after := _pair(probe_path)
	var older := _fingerprint(probe_path+".bak/sentinel")
	_data["doubleFault"] = {"before":probe_before,"after":probe_after,"olderBackup":older,
		"writes":probe.writes,"result":result,"oldVersionLost":probe_before.primary != probe_after.primary and not probe_after.pending.exists and older != probe_before.primary,
		"fixture":"Filesystem obstruction at backup destination, timed rollback temp obstruction scoped to a detached QA subclass. Locked staging/rename/cleanup algorithm and production validation/I/O."}
	checks.doubleFaultPreservedLastVerifiedPrimary = not _data.doubleFault.oldVersionLost
	probe.free()

func _rejection_matrix(path: String, primary: String, backup: String, b: Dictionary) -> void:
	var good := _fixture_json(path)
	var cases := {
		"wrongMarker":{"diveJournal":"g34b"},
		"unknownSpecies":{"diveObservationsV1":["unknown_species"]},
		"duplicateSpecies":{"diveObservationsV1":["dolphin","dolphin"]},
		"nonArraySpecies":{"diveObservationsV1":"dolphin"},
		"oversizeSpecies":{"diveObservationsV1":range(33)},
	}
	var rows := {}
	for label in cases.keys()+["missingMarker","unknownItem","invalidResource","mixedPrimary","mixedBackup","corruptBoth"]:
		var mutated := good.duplicate(true)
		mutated.merge(cases.get(label,{}),true)
		var backup_bytes := backup
		match label:
			"missingMarker": mutated.erase("diveJournal")
			"unknownItem": mutated.inventory.stacks["qa_invalid_item"] = 1
			"invalidResource": mutated.inventory.renewable["abalone_01"] = {"generation":-4,"available":false,"nextAt":42}
			"mixedPrimary": mutated = b
			"mixedBackup": backup_bytes = JSON.stringify(b)
			"corruptBoth": backup_bytes = "{also broken"
		# No valid backup for malformed non-marker items, so rejection is required.
		if label in ["unknownItem","invalidResource"]:
			backup_bytes = "{also broken"
		_write_fixture(path,"{broken" if label=="corruptBoth" else JSON.stringify(mutated))
		_write_fixture(path+".bak",backup_bytes)
		var before := _pair(path)
		var before_state := _live_digest()
		var refused := _try_pair("")
		refused["pairUnchanged"] = before == _pair(path)
		refused["stateUnchanged"] = before_state == _live_digest()
		checks["reject_"+label] = not refused.loaded and not refused.saved and refused.pairUnchanged and refused.stateUnchanged
		rows[label] = refused
	_write_fixture(path+".bak",backup)
	_write_fixture(path,"{corrupt")
	var before_recovery := _pair(path)
	var recovered: Dictionary = app.load_session_state()
	checks.backupRecoveryReadOnly = recovered.get("recoveredFromBackup",false) and before_recovery == _pair(path)
	DirAccess.remove_absolute(path)
	var only_backup: Dictionary = app.load_session_state()
	checks.onlyBackupPreferredOverB = only_backup.get("recoveredFromBackup",false) and not only_backup.get("importedG34B",false)
	_write_fixture(path,primary)
	_data["rejections"] = rows

func _live_digest() -> String:
	return JSON.stringify([pilot.get_pose_dict(), app.inventory.stacks, app.inventory.collected_forage,
		app.inventory.renewable, app.marine_journal.observed, app.lighting.current_weather, app.residents.story.facts]).sha256_text()

func _try_pair(path: String) -> Dictionary:
	var read: Dictionary = app.load_session_state(path)
	var save: Dictionary = app.save_session_state(path)
	return {"loaded":read.loaded,"saved":save.saved,"load":read.get("reason"),"save":save.get("reason")}

func _fingerprint(path: String) -> Dictionary:
	var exists := FileAccess.file_exists(path)
	var bytes := FileAccess.get_file_as_bytes(path).size() if exists else 0
	return {"exists":exists,"dir":DirAccess.dir_exists_absolute(path),"bytes":bytes,"sha256":FileAccess.get_sha256(path) if exists else null}

func _pair(path: String) -> Dictionary:
	return {"primary":_fingerprint(path),"backup":_fingerprint(path+".bak"),"pending":_fingerprint(path+".g34c-previous"),
		"temp":_fingerprint(path+".tmp"),"backupTemp":_fingerprint(path+".bak.tmp"),"pendingTemp":_fingerprint(path+".g34c-previous.tmp")}

func _dir_fixture_cleanup(path: String) -> void:
	DirAccess.remove_absolute(path+"/sentinel")
	DirAccess.remove_absolute(path)

func _changed(a: Dictionary, b: Dictionary) -> Array:
	return a.keys().filter(func(k): return a.get(k) != b.get(k))

func _loaded_fields(saved: Dictionary) -> Dictionary:
	if saved.is_empty():
		return {"payloadPresent":false}
	var state: Dictionary = saved.get("worldStates",{}).get("town",{})
	var expected: Dictionary = saved.get("residentLife", {})
	var pose: Dictionary = saved.get("player",{})
	var saved_feet := _point(pose.get("pos",[0,0,0]))
	var current_feet: Vector3 = pilot.global_position
	var inventory: Dictionary = app.inventory.serialize()
	return {"inventory":_same_counts(inventory.stacks,saved.inventory.stacks),
		"collected":_same_counts(inventory.collectedForage,saved.inventory.collectedForage),
		"renewable":JSON.stringify(inventory.renewable) == JSON.stringify(saved.inventory.renewable),
		"cargo":_same_counts(boat.cargo,state.get("coastalBoat",{}).get("cargo",{})),
		"tasks":app.residents.progress == expected.get("quests",{}),
		"relationships":app.residents.relationships == expected.get("relationships",{}),
		"story":app.residents.story.facts == expected.get("story",{}).get("facts",{}),
		"playerWithin1m":current_feet.distance_to(saved_feet) <= 1.0,
		"observations":app.marine_journal.observed == saved.get("diveObservationsV1",[]),
		"weather":app.lighting.current_weather == saved.get("weather")}

func _sold_out(saved: Dictionary) -> bool:
	return not saved.is_empty() and int(saved.get("inventory",{}).get("stacks",{}).get(ITEM,0)) == 0 \
		and int(saved.get("worldStates",{}).get("town",{}).get("coastalBoat",{}).get("cargo",{}).get(ITEM,0)) == 0 \
		and C.ABALONE_IDS.any(func(id): return saved.inventory.get("renewable",{}).has(id)) \
		and not saved.get("diveObservationsV1",[]).is_empty()
