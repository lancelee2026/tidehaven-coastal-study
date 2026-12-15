extends "../life_art_03/native.gd"
## TE-LIFE-ART-03 Independent L2 QA Formal 30s Performance (asymmetric routes to test 460-frame spikes),
## Native Gameplay/Controls, Isolated F5/F9, and Two-Type Departure/Return.

const QA_MEADOW_START := Vector3(41.2, -1.65, 9.8)
const QA_MEADOW_WPS := [
	Vector3(46.6, -1.70, 7.8),
	Vector3(45.0, -1.65, 11.8),
	Vector3(40.6, -1.65, 11.0),
	Vector3(44.2, -1.68, 8.6),
]
const QA_DROPOFF_START := Vector3(55.2, -3.15, 13.8)
const QA_DROPOFF_WPS := [
	Vector3(54.8, -3.25, 7.8),
	Vector3(55.4, -3.15, 13.4),
]


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	manifest["qaIndependentHarness"] = "life_art_03/qa_perf.gd"
	return errors


func _meadow_pass() -> void:
	_set_marker("la03_qa_meadow_entry")
	await _surface_fixture(42.0, 10.0)
	checks.nativeDive = await _descend(-1.65)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(QA_MEADOW_START, 0.55, 13.0)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	await _aim(Vector3(45.5, -2.15, 8.2))
	await _pause(0.35)
	_data["nativeRouteView"] = {
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"depth": snappedf(reef.waterline() - cam.global_position.y, 0.001),
		"cameraKind": "REAL_PLAYER_CAMERA_NATIVE_MEADOW",
		"photo": await _photo("la03-qa-native-meadow"),
	}
	var before_la02: Dictionary = _la02_module_snapshot()
	var before_la03: Dictionary = _la03_counts_snapshot()
	await _window_native("meadow", QA_MEADOW_WPS, QA_MEADOW_WPS)
	var after_la02: Dictionary = _la02_module_snapshot()
	var after_la03: Dictionary = _la03_counts_snapshot()
	_data["la02WindowCounters"] = {"before": before_la02, "after": after_la02}
	_data["la03WindowCounters"] = {
		"before": before_la03,
		"after": after_la03,
		"groundingQueryDelta": int(after_la03.la03GroundingQueries) - int(before_la03.la03GroundingQueries),
	}
	if not OS.get_cmdline_user_args().has("--no-life-art-03"):
		await _controls_and_save()
		await _la03_two_type_lifecycle()
	_write_report()


func _dropoff_pass() -> void:
	_set_marker("la03_qa_dropoff_entry")
	await _surface_fixture(55.4, 13.6)
	checks.nativeDive = await _descend(-3.15)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(QA_DROPOFF_START, 0.65, 13.0)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position)
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	await _aim(Vector3(51.8, -3.40, 10.6))
	await _pause(0.35)
	_data["nativeRouteView"] = {
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"depth": snappedf(reef.waterline() - cam.global_position.y, 0.001),
		"cameraKind": "REAL_PLAYER_CAMERA_NATIVE_DROPOFF",
		"photo": await _photo("la03-qa-native-dropoff"),
	}
	var before_la02: Dictionary = _la02_module_snapshot()
	var before_la03: Dictionary = _la03_counts_snapshot()
	await _window_native("dropoff", QA_DROPOFF_WPS, QA_DROPOFF_WPS)
	var after_la02: Dictionary = _la02_module_snapshot()
	var after_la03: Dictionary = _la03_counts_snapshot()
	_data["la02WindowCounters"] = {"before": before_la02, "after": after_la02}
	_data["la03WindowCounters"] = {
		"before": before_la03,
		"after": after_la03,
		"groundingQueryDelta": int(after_la03.la03GroundingQueries) - int(before_la03.la03GroundingQueries),
	}
	_write_report()
