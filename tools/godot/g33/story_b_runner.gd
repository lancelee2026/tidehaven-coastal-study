extends "story_runner.gd"
## G33-B development smoke and compatibility evidence. Road staging and API negative controls are labelled.

const STORES := {
	"fish_shopkeeper": "saltwind_fish_shop", "repair_keeper": "stone_steps_repair", "craft_keeper": "sea_glass_studio",
}
const B_DATA := "res://assets/data/g33b_town_story.json"
var graph: Dictionary = {}
var store_steps: Dictionary = {}

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	errors.append_array(_validate_runtime_manifest_or_fail(m))
	m["g33b"] = app.g33b_enabled
	m["actors"] = app.residents.actors.keys()
	if app.g33b_enabled != (_mode != "g33b_off"):
		errors.append("G33B_FLAG_MISMATCH")
	if m.actors.size() != (6 if app.g33b_enabled else 3):
		errors.append("G33B_ACTOR_COUNT")
	return errors

func _before_check() -> void:
	for n: Dictionary in _fixture_json(B_DATA).nodes:
		graph[n.id] = n
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()

func _extra_check() -> void:
	_data["walkingFixtures"] = travel_fixtures
	_data["conversation"] = conversation
	_data["stores"] = store_steps
	match _mode:
		"g33b_smoke":
			await _stores()
			await _save_b()
			await _load_sample()
		"g33b_weather":
			await _load_sample()
		"g33b_import":
			await _import_a()
		"g33b_replay":
			await _replay_b()
		"g33b_off":
			await _off_b()
		_:
			checks.unknownMode = false

func _stores() -> void:
	var town: Node3D = app.worlds.town
	for id: String in STORES:
		if not _stop.is_empty():
			return
		var lot: String = STORES[id]
		var record: Dictionary = town.records[lot]
		var entry: Vector3 = record.walkableEntry
		var shell: Node3D = record.node
		var half_depth: float = float(record.spec.size[1]) / 2
		var apron: Vector3 = shell.to_global(Vector3(0, .065, half_depth + .4))
		var inside: Vector3 = shell.to_global(Vector3(0, .065, .8))
		_set_marker("walk_" + id)
		travel_fixtures.append({"stage": "outside on existing road", "lot": lot, "at": _vec(entry)})
		pilot.place_at_look(entry + Vector3.UP * pilot.eye_height, apron + Vector3.UP * pilot.eye_height, pilot.eye_height)
		await _capture_mouse()
		var approached := await _walk_player(apron.x, apron.z, .24, 10)
		var entered := approached and await _walk_player(inside.x, inside.z, .26, 7)
		var local: Vector3 = shell.to_local(pilot.global_position)
		checks[id + "_entered"] = entered and absf(local.z) < half_depth - .20 and absf(local.x) < float(record.spec.size[0]) / 2
		store_steps[id] = {"entered": checks[id + "_entered"], "enteredLocal": _vec(local)}
		if entered:
			var actor := _actor(id)
			await _aim(actor.global_position.lerp(shell.to_global(Vector3(0, 0, -1.35)), .36) + Vector3.UP * 1.12)
			store_steps[id]["image"] = await _photo("g33b_" + id)
			await _aim(actor.global_position + Vector3.UP * 1.25)
			await _tap(KEY_E)
			await _pause(.2)
			var opened: bool = app.residents.active_id == id
			store_steps[id]["naturalE"] = opened
			if not opened:
				opened = await _open_story(id)
				store_steps[id]["stagedE"] = opened
			checks[id + "_dialogue"] = opened
			if opened:
				await _finish_story(id)
			# Any dialogue staging requires a fresh interior waypoint reached on foot before the outbound case.
			if town.building_at(pilot.global_position) == lot:
				var outbound := await _walk_player(inside.x, inside.z, .30, 5)
				outbound = outbound and await _walk_player(apron.x, apron.z, .28, 7)
				outbound = outbound and await _walk_player(entry.x, entry.z, .35, 10)
				checks[id + "_exited"] = outbound
			else:
				checks[id + "_exited"] = false

func _finish_story(id: String) -> void:
	var entry: Dictionary = graph[app.residents.active_node]
	var initial: Array = entry.choices.filter(func(c): return c.get("when", "") == "story_new")
	if initial.is_empty() or initial[0].label not in _dialogue().labels:
		checks[id + "_initial"] = false
		await _end_with_escape()
		return
	var start: Dictionary = initial[0]
	checks[id + "_greeting"] = _dialogue().text in [entry.text, entry.familiarText]
	if not await _say(start.label, start.next):
		checks[id + "_initial"] = false
		await _end_with_escape()
		return
	var select_first: Dictionary = graph[start.next].choices[0]
	if not await _say(select_first.label, select_first.next):
		checks[id + "_variant"] = false
		await _end_with_escape()
		return
	checks[id + "_resumeEsc"] = await _end_with_escape()
	if not await _open_story(id):
		checks[id + "_reopen"] = false
		return
	var pending: Dictionary = entry.choices.filter(func(c): return c.get("tag") == select_first.setTag).front()
	var branch: Dictionary = graph[pending.next].choices[0]
	var resumed := await _say(pending.label, pending.next)
	resumed = resumed and await _say(branch.label, branch.next)
	checks[id + "_resume"] = resumed
	if resumed:
		var ending: Dictionary = graph[branch.next]
		checks[id + "_variant"] = _dialogue().text == ending.textByTag[select_first.setTag]
		await _click_story(ending.choices[0].label)
		checks[id + "_completed"] = ending.choices[0].setTag in app.residents.relationships[id]
	if app.life_ui.is_dialogue_open():
		await _end_with_escape()
	await _capture_mouse()

func _save_b() -> void:
	_set_marker("b_save_and_restore")
	await _capture_mouse()
	await _tap(KEY_F5)
	await _pause(.3)
	var saved := _fixture_json(app.session_path)
	checks.f5 = saved.get("townStory") == "g33b" and saved.get("residentLife", {}).get("poses", {}).size() == 6
	if not checks.f5:
		_data["saveToast"] = app.life_ui.toast_label.text
		return
	var before := FileAccess.get_sha256(app.session_path)
	var saved_at := _point(saved.player.pos)
	await _fixture_at(-30, -187, "intentional live player displacement before real F9")
	checks.liveDisplacement = pilot.global_position.distance_to(saved_at) > 1.0
	await _tap(KEY_F9)
	await _pause(.3)
	checks.f9 = _app_pose_near(saved_at) and app.residents.relationships == saved.residentLife.relationships
	checks.f9NoWrite = FileAccess.get_sha256(app.session_path) == before
	_data["nativeSave"] = {"sha256": before, "residents": saved.residentLife, "f9Toast": app.life_ui.toast_label.text}
	for label in ["missing_marker", "wrong_marker", "unknown_resident", "illegal_tag"]:
		var bad := saved.duplicate(true)
		match label:
			"missing_marker": bad.erase("townStory")
			"wrong_marker": bad.townStory = "g33"
			"unknown_resident": bad.residentLife.relationships["g33b_unknown"] = ["met"]
			"illegal_tag": bad.residentLife.relationships["fish_shopkeeper"] = ["met", "g33_illegal"]
		var result: Dictionary = app.validate_save_payload(bad)
		checks["api_" + label] = not result.valid
		_data[label] = result

func _app_pose_near(at: Vector3) -> bool:
	var current: Vector3 = pilot.global_position
	return Vector2(current.x, current.z).distance_to(Vector2(at.x, at.z)) < .30

func _replay_b() -> void:
	var saved := _fixture_json(app.session_path)
	checks.fixtureB = saved.get("townStory") == "g33b"
	if not checks.fixtureB:
		return
	var before := FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.45)
	checks.crossProcessF9 = _app_pose_near(_point(saved.player.pos)) and app.residents.relationships == saved.residentLife.relationships
	checks.crossProcessNoWrite = FileAccess.get_sha256(app.session_path) == before
	_data["crossProcess"] = {"sourceSha256": before, "residents": _snapshot_all()}

func _off_b() -> void:
	var before := _fingerprints(app.session_path)
	var first := _fixture_json(app.session_path)
	var backup := _fixture_json(app.session_path + ".bak")
	checks.fixtureB = first.get("townStory") == "g33b" or backup.get("townStory") == "g33b"
	if not checks.fixtureB:
		return
	await _tap(KEY_F9)
	await _pause(.35)
	var after_load: String = app.life_ui.toast_label.text
	await _tap(KEY_F5)
	await _pause(.35)
	checks.offNoWrite = before == _fingerprints(app.session_path)
	_data["off"] = {"f9Toast": after_load, "f5Toast": app.life_ui.toast_label.text, "shape": before}


func _import_a() -> void:
	var from: String = app.g33b_import_path
	var before := _fingerprints(from)
	var source := _fixture_json(from)
	if from.is_empty() or source.get("townStory") != "g33":
		checks.aFixture = false
		return
	checks.aFixture = true
	await _tap(KEY_F9)
	await _pause(.45)
	checks.importPosition = _app_pose_near(_point(source.player.pos))
	checks.importOldRelationships = app.residents.relationships == source.residentLife.relationships
	checks.importOldQuests = app.residents.progress == source.residentLife.quests
	checks.importOldStory = app.residents.story.serialize() == source.residentLife.story
	checks.initializedSix = app.residents.actors.size() == 6
	await _tap(KEY_F5)
	await _pause(.35)
	var saved := _fixture_json(app.session_path)
	checks.savedInB = saved.get("townStory") == "g33b"
	if checks.savedInB:
		checks.importInventory = saved.inventory == source.inventory
		checks.importPlacement = saved.placedByWorld == source.placedByWorld
		checks.importExistingPosition = _point(saved.player.pos).distance_to(_point(source.player.pos)) < .35
		checks.newResidentsSaved = STORES.keys().all(func(id): return saved.residentLife.poses.has(id))
	checks.aReadOnly = before == _fingerprints(from)
	_data["import"] = {"aSha256": FileAccess.get_sha256(from), "bSha256": FileAccess.get_sha256(app.session_path)}


func _load_sample() -> void:
	if not _stop.is_empty():
		return
	await _capture_mouse()
	await _fixture_at(-30.0, -181.0, "local start on saltwind road for rain/night sample")
	for step in 2:
		if app.lighting.current_weather == "night":
			break
		await _tap(KEY_R)
		await _pause(.3)
	var before := pilot.global_position as Vector3
	var town: Node3D = app.worlds.town
	var furnished: Array = []
	for lot: String in STORES.values():
		if town.records[lot].furnishings.mesh != null:
			furnished.append(lot)
	_data["loadFixture"] = {"weather": app.lighting.current_weather, "shopsMounted": furnished,
		"actors": _snapshot_all()}
	checks.nightAndThreeShops = app.lighting.current_weather == "night" and furnished.size() == 3
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_walk_player(-30, -172, .28, 12.0)
	await _window("g33b_night_three_shops_live", 12.0)
	process_frame.disconnect(_on_sample_frame_s2a)
	var last: Dictionary = _data.windows.back()
	last["actualTravelM"] = before.distance_to(pilot.global_position)
	checks.shortWalk = last.actualTravelM > 2.0
	checks.shortPerformance = last.fps >= 45.0 and last.frameMs.p95 <= 23.012
	await _tap(KEY_R)
	await _pause(.30)
	_data["dayReturn"] = {"weather": app.lighting.current_weather, "actors": _snapshot_all()}
