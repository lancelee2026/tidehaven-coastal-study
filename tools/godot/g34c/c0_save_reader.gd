extends "res://../tools/godot/g34b/develop.gd"
## C0 diagnostic of the locked save reader. Synthetic variants are in memory only.

func _extra_check() -> void:
	_set_marker("g34c_c0_legacy_reader")
	var base := _fixture_json(app.session_path)
	var original_sha := FileAccess.get_sha256(app.session_path)
	var backpack := base.duplicate(true)
	backpack.inventory.stacks["reef_abalone"] = 1
	var storage := base.duplicate(true)
	storage.worldStates.town.coastalBoat.cargo["reef_abalone"] = 1
	var caught := base.duplicate(true)
	caught.inventory.collectedForage["abalone_01"] = 1
	caught.inventory.renewable["abalone_01"] = {"generation":1,"available":false,"nextAt":caught.inventory.simulatedSeconds+90.0}
	caught["diveJournal"] = "g34c"
	caught["diveObservationsV1"] = ["dolphin_bottlenose"]
	var results := {"oldFixture":app.validate_save_payload(base),"unknownBackpack":app.validate_save_payload(backpack),
		"unknownCargo":app.validate_save_payload(storage),"historyAndUnknownMarkerOnly":app.validate_save_payload(caught)}
	checks.expectedOldReaderBehavior = results.oldFixture.valid and results.unknownBackpack.get("reason")=="UNKNOWN_ITEM_ID:reef_abalone" and results.unknownCargo.get("reason")=="INVALID_COASTAL_BOAT" and results.historyAndUnknownMarkerOnly.valid
	checks.fixtureReadOnly = original_sha==FileAccess.get_sha256(app.session_path)
	_data["validatorProbe"] = {"checks":results,"fixtureSha256":original_sha,"variations":"in memory only, no load or writes"}
