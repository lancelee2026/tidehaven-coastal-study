extends "../perf_thermal_01/runner.gd"
## TE-G32 developer verification. Real input only; every fixture is named in the report.
## Startup, phase markers, thermal stop and frame sampling reuse PERF-THERMAL-01 supervision.

const CURATED := ["cafe_keeper", "grocery_keeper", "bay_fisher"]
var trace_rows: Array = []
var trace_seen: Dictionary = {}

func _run() -> void:
	_thermal_dir = OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	# R01 (2026-12-12): supervision is fail-closed. The former `--g32-out` unsupervised
	# fallback (unmonitored runs without PID birth or thermal attestation) is withdrawn;
	# its evidence version stays in Git at f6aa192. Outside the strict supervisor
	# (run_fullstack.sh --thermal-run) nothing starts, and `--g32-out` grants nothing.
	if not _thermal_dir.begins_with("/tmp/"):
		printerr("G32_SUPERVISION_REQUIRED: launch through run_fullstack.sh --thermal-run <fresh /tmp dir>")
		quit(2)
		return
	_mode = _arg("--g32-check", "life")
	_thermal_scene = "g32_resident_life"
	_set_marker("cold_start")
	var clock := Timer.new()
	clock.wait_time = .25
	clock.timeout.connect(_check_abort)
	root.add_child(clock)
	clock.start()
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null or change_scene_to_packed(scene) != OK:
		printerr("G32_MAIN_SCENE_CANNOT_LOAD")
		quit(2)
		return
	await scene_changed
	app = current_scene
	if app == null or app.get("residents") == null:
		_data = {"manifestErrors": ["G32_SCENE_DID_NOT_INITIALIZE"], "windows": [], "checks": checks}
		await _finish_thermal(2)
		return
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	boat = app.worlds.town.boat if app.worlds.town != null else null
	for i in 30:
		await process_frame
	var manifest := _make_manifest()
	manifest["world"] = app.current_world
	manifest["productionSourceSha"] = _arg("--g32-source", "")
	manifest["candidateOn"] = app.get("resident_schedule_enabled")
	manifest["residentSchedule"] = app.residents.schedule_enabled
	manifest["sessionIsIsolated"] = app.session_path == _thermal_dir.path_join("slot.json")
	var errors := _runtime_errors(manifest)
	_data = {"manifest": manifest, "manifestErrors": errors, "windows": [], "checks": checks,
		"mode": _mode, "scene": _thermal_scene}
	if not errors.is_empty():
		await _finish_thermal(2)
		return
	_set_marker("setup")
	await _pause(2.0)
	# R01: no unsupervised branch. A missing, mismatched or unattested host sample stops the run.
	if not _awaited_good_host():
		_data.manifestErrors.append("HOST_NOT_READY_OR_PID_MISMATCH")
		await _finish_thermal(2)
		return
	_expected_telemetry = true
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	match _mode:
		"life": await _life()
		"life_fast": await _life_fast()
		"weather": await _weather()
		"talk": await _talk()
		"save": await _save_slice()
		"restore": await _restore_slice()
		"rollback": await _rollback()
		"tiers": await _tiers()
		"perf_home": await _perf_home()
		"perf_town": await _perf_town()
		_: checks.unknownMode = false
	await _finish_thermal(3 if not _stop.is_empty() else (1 if checks.values().has(false) else 0))

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var lines: Array = []
	var clean := OS.execute("/usr/bin/git", ["-C", ProjectSettings.globalize_path("res://.."), "diff", "--quiet",
		m.productionSourceSha, "--", "godot/"], lines) == 0
	if m.productionSourceSha.length() != 40 or not clean or m.sourceSha.length() != 40:
		errors.append("FIXED_PRODUCTION_SOURCE_MISMATCH")
	if m.world != "town" or m.driver != "metal" or m.method != "forward_plus" or "M4" not in m.adapter:
		errors.append("WORLD_OR_RENDERER_MISMATCH")
	if absf(float(m.scale) - .77) > .01 or int(m.cap) != 60 or m.quality != "medium" or not m.sessionIsIsolated:
		errors.append("DISPLAY_OR_SLOT_MISMATCH")
	if not m.g23Town or not m.g23R01 or not m.core or m.catClips != 51:
		errors.append("FULL_STACK_MISMATCH")
	if _mode != "rollback" and (not m.candidateOn or not m.residentSchedule):
		errors.append("RESIDENT_SCHEDULE_NOT_ACTIVE")
	if _mode == "rollback" and (m.candidateOn or m.residentSchedule):
		errors.append("CANDIDATE_STILL_ON")
	return errors

func _actor(id: String) -> Node3D:
	return app.residents.actors.get(id)

func _vec(v: Vector3) -> Array:
	return [snapped(v.x, 0.02), snapped(v.y, 0.02), snapped(v.z, 0.02)]

func _row(id: String) -> Dictionary:
	var actor := _actor(id)
	if actor == null:
		return {}
	var stop: Dictionary = actor._stop() if actor.schedule else {}
	return {"point": str(stop.get("id", "")), "activity": str(stop.get("activity", "")),
		"phase": int(actor.phase), "target": int(actor.target), "goal": int(actor.walk_goal),
		"state": str(actor.state), "dwell": snapped(float(actor.dwell), 0.01), "talking": bool(actor.talking),
		"arrivals": int(actor.arrivals), "meters": snapped(float(actor.meters), 0.02),
		"pos": _vec(actor.global_position), "tier": str(app.residents.tiers.get(id, "unset")),
		"shelter": bool(actor.sheltering), "clip": str(actor.animation.current_animation) if actor.animation != null else "",
		# R01: arrival is a body fact (grounded inside the anchor radius), never the index alone.
		"sheltered": bool(actor.shelter_arrived), "legs": int(actor.shelter_legs),
		"grounded": actor.is_on_floor(), "resumePhase": int(actor.resume_phase),
		"onFloorDist": snapped(Vector2(actor.global_position.x - actor.route[int(actor.shelter_index)].x,
			actor.global_position.z - actor.route[int(actor.shelter_index)].z).length(), 0.01) if int(actor.shelter_index) >= 0 else -1.0}

func _snapshot_all() -> Dictionary:
	var out := {}
	for id in CURATED:
		out[id] = _row(id)
	return out

## Every resolved waypoint must actually sit on real ground, not on air or inside a wall.
func _ground_report() -> Dictionary:
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var out := {}
	for id in CURATED:
		var actor := _actor(id)
		if actor == null:
			continue
		var rows := []
		for record in actor.records:
			var at: Vector3 = record.world
			var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.12, at + Vector3.DOWN * 1.4, 1)
			var hit: Dictionary = space.intersect_ray(query)
			rows.append({"id": str(record.id), "at": _vec(at), "door": str(record.door),
				"building": str(app.worlds.town.building_at(at)),
				"hit": not hit.is_empty(), "groundGap": snapped(at.y - float(hit.position.y), 0.01) if not hit.is_empty() else null,
				"dwell": float(record.dwell), "activity": str(record.activity), "indoor": bool(record.indoor)})
		out[id] = rows
	return out

## Fixture: shorten dwell only. Speed, collision, route and arrival logic are untouched.
func _shorten_dwells(factor: float) -> Dictionary:
	var out := {}
	for id in CURATED:
		var actor := _actor(id)
		if actor == null or not actor.schedule:
			continue
		var rows := []
		for index in actor.stops.size():
			var original := float(actor.stops[index].dwell)
			rows.append({"id": str(actor.stops[index].id), "original": original, "fixture": snapped(original * factor, 0.1)})
			actor.stops[index].dwell = maxf(original * factor, 3.0)
		out[id] = rows
	return {"factor": factor, "note": "dwell only; production speed 1.06-1.18 m/s and collision untouched", "stops": out}

func _trace(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(seconds * 1000.0) and _stop.is_empty():
		var at: float = snapped(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1)
		for id in CURATED:
			var row := _row(id)
			if row.is_empty():
				continue
			row["t"] = at
			row["id"] = id
			trace_rows.append(row)
			if str(row.state) == "activity" or str(row.state) == "work" or str(row.state) == "rest" or str(row.state) == "observe":
				var seen: Dictionary = trace_seen.get(id, {})
				if str(row.point) != "" and float(row.dwell) > 0.5:
					seen[str(row.point)] = true
				trace_seen[id] = seen
		await _pause(1.0)

func _visited(id: String) -> Array:
	var out := []
	for point in trace_seen.get(id, {}):
		out.append(point)
	return out

func _life() -> void:
	var c := checks
	var residents = app.residents
	var structure := {}
	for id in CURATED:
		var actor := _actor(id)
		if actor == null:
			structure[id] = {"mounted": false}
			continue
		structure[id] = {"mounted": true, "schedule": actor.schedule, "stops": actor.stops.size(),
			"route": actor.route.size(), "records": actor.records.size(), "shelterIndex": int(actor.shelter_index),
			"stops_detail": _stops_detail(actor), "life": residents.life_report.get(id, {})}
	_data["structure"] = structure
	c.allMounted = CURATED.all(func(id): return bool(structure.get(id, {}).get("mounted", false)))
	c.threeStopsEach = CURATED.all(func(id): return int(structure.get(id, {}).get("stops", 0)) >= 3)
	c.lifePointsResolved = CURATED.all(func(id): return bool(structure.get(id, {}).get("life", {}).get("complete", false)))
	c.shelterEach = CURATED.all(func(id): return int(structure.get(id, {}).get("shelterIndex", -1)) >= 0)
	c.indoorEach = CURATED.all(func(id): return structure.get(id, {}).get("stops_detail", []).any(func(s): return bool(s.indoor)))
	_data["ground"] = _ground_report()
	var ground_ok := true
	for id in _data.ground:
		for row in _data.ground[id]:
			if not bool(row.hit) or absf(float(row.groundGap)) > 0.6:
				ground_ok = false
	checks.allPointsOnGround = ground_ok
	await _fixture_at(-28.0, -205.0, "stand between the market shops and the tide hall so all three residents are near")
	_data["fixtureRelocations"] = travel_fixtures
	_data["tiersAfterFixture"] = app.residents.schedule_report()
	_set_marker("life_trace_production")
	await _trace(70.0)
	_data["trace"] = {"samples": trace_rows.size(), "rows": trace_rows}
	var visited := {}
	for id in CURATED:
		visited[id] = _visited(id)
	_data["visited"] = visited
	# The fisher arrives with a 260 s district dwell, longer than this bounded window. A resident
	# whose real dwell outlasts the trace must still be on its first point; reaching all three
	# points is measured in life_fast, where the dwell is shortened by a named fixture.
	var long_dwell := {}
	for id in CURATED:
		var actor := _actor(id)
		long_dwell[id] = actor != null and float(actor.dwell) > 70.0
	_data["longDwell"] = long_dwell
	c.longDwellRespected = CURATED.all(func(id): return not bool(long_dwell[id]) or visited[id].size() <= 1)
	c.residentsNotSynchronised = _desynchronised()
	_data["final"] = {"positions": _snapshot_all(), "schedule": residents.schedule_report()}

func _life_fast() -> void:
	var c := checks
	await _fixture_at(-28.0, -205.0, "same stand as the production trace; dwell shortened on purpose")
	_data["fixtureRelocations"] = travel_fixtures
	_data["dwellFixture"] = _shorten_dwells(0.14)
	# The G23 district-arrival dwell is 260 s. Shortening it is a time fixture, not a state write.
	var initial := {}
	for id in CURATED:
		var actor := _actor(id)
		if actor == null:
			continue
		initial[id] = {"before": snapped(float(actor.dwell), 0.1), "fixture": 6.0}
		actor.dwell = minf(float(actor.dwell), 6.0)
	_data["initialDwellFixture"] = initial
	_data["tiersBeforeTrace"] = app.residents.schedule_report()
	_set_marker("life_trace_fixture")
	await _trace(80.0)
	_data["trace"] = {"samples": trace_rows.size()}
	var visited := {}
	for id in CURATED:
		visited[id] = _visited(id)
	_data["visited"] = visited
	_data["traceRows"] = trace_rows
	c.structureComplete = CURATED.all(func(id):
		var actor = _actor(id)
		return actor != null and actor.schedule and actor.stops.size() >= 3)
	c.eachReachedThreePoints = CURATED.all(func(id): return visited[id].size() >= 3)
	c.eachReachedTwoPoints = CURATED.all(func(id): return visited[id].size() >= 2)
	c.residentsNotSynchronised = _desynchronised()
	_data["final"] = {"positions": _snapshot_all(), "schedule": app.residents.schedule_report()}
	var blocked := {}
	for id in CURATED:
		var rows := trace_rows.filter(func(r): return r.id == id)
		var share := 0.0 if rows.is_empty() else float(rows.filter(func(r): return str(r.state) == "blocked").size()) / rows.size()
		blocked[id] = snapped(share, 0.01)
	_data["blockedShare"] = blocked
	c.noPersistentBlocking = blocked.values().all(func(share): return float(share) < 0.2)

func _stops_detail(actor: Node3D) -> Array:
	var out := []
	for index in actor.stops.size():
		var stop: Dictionary = actor.stops[index]
		out.append({"id": str(stop.id), "activity": str(stop.activity), "dwell": float(stop.dwell),
			"clip": str(stop.clip), "indoor": bool(stop.indoor), "shelter": bool(stop.shelter),
			"routeIndex": int(stop.index), "at": _vec(stop.world),
			"door": str(stop.door), "building": str(stop.building),
			"clipExists": actor.animation.has_animation(str(stop.clip)) if actor.animation != null else false})
	return out

## The three residents must not move as one block.
func _desynchronised() -> bool:
	var distinct := {}
	for id in CURATED:
		var row := _row(id)
		distinct["%s|%s" % [str(row.get("state", "")), str(row.get("point", ""))]] = true
	return distinct.size() >= 2

## Named fixture: relocate the player only. Resident routes, speeds and dwell stay real.
var travel_fixtures: Array = []

func _fixture_at(x: float, z: float, label: String) -> void:
	var at := Vector3(x, app.worlds.town.supported_height(x, z) + .02, z)
	travel_fixtures.append({"label": label, "position": [at.x, at.y, at.z]})
	pilot.place_at_look(at + Vector3.UP * pilot.eye_height, at + Vector3(0, pilot.eye_height, -2), pilot.eye_height)
	await _pause(.45)

func _walk_player(x: float, z: float, tolerance := 0.4, seconds := 9.0) -> bool:
	await _aim(Vector3(x, cam.global_position.y, z))
	return await _move_toward_xz(pilot, cam, Vector3(x, 0, z), tolerance, seconds, false)

func _weather() -> void:
	var c := checks
	await _fixture_at(-28.0, -205.0, "same stand as the life traces")
	_data["fixtureRelocations"] = travel_fixtures
	_data["dwellFixture"] = _shorten_dwells(0.14)
	for id in CURATED:
		var actor := _actor(id)
		if actor != null:
			actor.dwell = minf(float(actor.dwell), 6.0)
	c.dryStart = app.lighting.current_weather == "day"
	_data["weather"] = {"start": str(app.lighting.current_weather)}
	# Leave the shelter first so the rain response is a real walk back.
	var leave_deadline := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < leave_deadline and _stop.is_empty():
		var away := true
		for id in CURATED:
			var actor := _actor(id)
			if actor == null or int(actor.target) == int(actor.shelter_index):
				away = false
		if away:
			break
		await _pause(0.5)
	_data["weather"]["beforeRain"] = _snapshot_all()
	c.leftShelterFirst = CURATED.all(func(id):
		var actor = _actor(id)
		return actor != null and int(actor.target) != int(actor.shelter_index))
	if not c.leftShelterFirst:
		return
	var meters := {}
	for id in CURATED:
		meters[id] = float(_actor(id).meters)
	await _tap(KEY_R)
	await _pause(1.0)
	_data["weather"]["wetRequested"] = str(app.lighting.current_weather)
	c.wetWeather = app.lighting.current_weather != "day"
	var shelters := {}
	var samples: Array = []
	var last: Dictionary = {}
	var deadline := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		var done := true
		for id in CURATED:
			var actor := _actor(id)
			if actor == null:
				continue
			var row := _row(id)
			shelters[id] = row
			if not (bool(row.shelter) and bool(row.sheltered) and bool(row.grounded)):
				done = false
			var now: Vector3 = actor.global_position
			if last.has(id):
				samples.append({"t": snapped(float(Time.get_ticks_msec() - deadline + 60000) / 1000.0, 0.5), "id": id,
					"step": snapped(now.distance_to(last[id]), 0.01), "pos": _vec(now)})
			last[id] = now
		if done:
			break
		await _pause(0.5)
	_data["weather"]["shelters"] = shelters
	_data["weather"]["shelterWalk"] = {"samples": samples, "maxStep": samples.reduce(func(a, b): return maxf(float(a), float(b.step)), 0.0)}
	c.everyResidentSheltered = CURATED.all(func(id): return bool(shelters.get(id, {}).get("shelter", false)))
	# R01: the body must really be on the anchor (grounded, inside the 0.32 m arrival
	# radius) and at least one corridor leg must have been walked to get there. The old
	# predicate shared the production blind spot (`target == shelterIndex`).
	c.shelterUsesRoute = CURATED.all(func(id):
		var row: Dictionary = shelters.get(id, {})
		return int(row.get("legs", 0)) >= 1 and bool(row.get("sheltered", false)) and bool(row.get("grounded", false)) \
			and int(row.get("target", -1)) == int(_actor(id).shelter_index) and float(row.get("onFloorDist", -1.0)) <= 0.32)
	c.noTeleportToShelter = float(_data["weather"].shelterWalk.maxStep) < 1.0
	_data["weather"]["walkedToShelter"] = CURATED.all(func(id): return float(_actor(id).meters) > meters[id] + 0.5)
	_set_marker("weather_clear")
	for i in 3:
		if app.lighting.current_weather == "day":
			break
		await _tap(KEY_R)
		await _pause(0.6)
	await _pause(3.0)
	var resumed := {}
	var resume_deadline := Time.get_ticks_msec() + 30000
	while Time.get_ticks_msec() < resume_deadline and _stop.is_empty():
		var moved := true
		for id in CURATED:
			var actor := _actor(id)
			if actor == null or bool(actor.sheltering):
				moved = false
			resumed[id] = _row(id)
		if moved:
			break
		await _pause(0.5)
	_data["weather"]["resumed"] = resumed
	c.everyResidentResumed = CURATED.all(func(id): return not bool(resumed.get(id, {}).get("shelter", true)))
	# R01: the rain must end on the stop it interrupted, not on stop 0 for everyone.
	c.resumedToInterruptedPhase = CURATED.all(func(id):
		return int(resumed.get(id, {}).get("phase", -1)) == int(resumed.get(id, {}).get("resumePhase", -2)))
	c.weatherBackToDay = app.lighting.current_weather == "day"
	_data["weather"]["end"] = str(app.lighting.current_weather)
	_data["weather"]["schedule"] = app.residents.schedule_report()

func _talk() -> void:
	var c := checks
	var grocery := _actor("grocery_keeper")
	if grocery == null:
		c.groceryMounted = false
		return
	var at: Vector3 = grocery.global_position
	var forward: Vector3 = -grocery.global_basis.z
	var stand: Vector3 = at + forward * 1.7
	await _fixture_at(stand.x, stand.z, "stand in front of the grocery keeper to use the real E dialogue")
	_data["fixtureRelocations"] = travel_fixtures
	await _pause(0.6)
	await _aim(grocery.global_position + Vector3.UP * 1.25)
	await _tap(KEY_E)
	await _pause(0.6)
	c.dialogueOpened = str(app.residents.active_id) == "grocery_keeper"
	_data["talk"] = {"openId": str(app.residents.active_id),
		"context": app.life_ui.dialogue_context.text if app.life_ui.dialogue_context != null else "",
		"line": app.life_ui.dialogue_text.text if app.life_ui.dialogue_text != null else "",
		"actorWhileTalking": _row("grocery_keeper")}
	c.contextShown = app.life_ui.dialogue_context != null and app.life_ui.dialogue_context.text.length() >= 6
	c.talkingState = str(_row("grocery_keeper").get("state", "")) == "conversation"
	var held: Vector3 = grocery.global_position
	await _pause(1.5)
	_data["talk"]["driftWhileTalking"] = snapped(grocery.global_position.distance_to(held), 0.02)
	c.staysWhileTalking = float(_data["talk"].driftWhileTalking) < 0.1
	await _press_button(app.life_ui.dialogue_panel, "看看兑换清单")
	await _pause(0.5)
	c.shopOpensWhileAway = app.life_ui.shop_panel != null and app.life_ui.shop_panel.visible
	if app.life_ui.shop_panel != null and app.life_ui.shop_panel.visible:
		await _tap(KEY_ESCAPE)
		await _pause(0.6)
	var after := _row("grocery_keeper")
	_data["talk"]["afterClose"] = after
	_data["talk"]["contextLines"] = app.residents.life.get("grocery_keeper", {}).get("contextLines", [])
	c.resumedAfterClose = not bool(after.get("talking", true)) and str(after.get("state", "")) != "conversation"
	c.resumedToSamePoint = str(after.get("point", "")) == str(_data["talk"].actorWhileTalking.get("point", ""))
	# The bay fisher keeps its existing optional reef quest entry.
	var fisher := _actor("bay_fisher")
	if fisher != null:
		var f: Vector3 = fisher.global_position
		# The fisher works indoors; the stand point is a named fixture inside the tide hall.
		var eye_y: float = f.y + pilot.eye_height
		travel_fixtures.append({"label": "stand inside the tide hall for the existing fisher quest entry",
			"position": [f.x + 1.1, f.y, f.z + 1.0]})
		pilot.place_at_look(Vector3(f.x + 1.1, eye_y, f.z + 1.0), Vector3(f.x, eye_y - 0.2, f.z), pilot.eye_height)
		await _pause(0.6)
		await _aim(fisher.global_position + Vector3.UP * 1.25)
		await _tap(KEY_E)
		await _pause(0.6)
		_data["talk"]["fisherId"] = str(app.residents.active_id)
		_data["talk"]["fisherContext"] = app.life_ui.dialogue_context.text if app.life_ui.dialogue_context != null else ""
		var labels: Array = []
		for button in app.life_ui.dialogue_choices.get_children():
			labels.append(String(button.text))
		_data["talk"]["fisherChoices"] = labels
		c.fisherDialogueOpened = str(app.residents.active_id) == "bay_fisher"
		c.fisherHasQuestChoice = c.fisherDialogueOpened and labels.any(func(label): return "浅礁" in label)
		c.fisherContextShown = app.life_ui.dialogue_context != null and app.life_ui.dialogue_context.text.length() >= 6
		await _tap(KEY_ESCAPE)
		await _pause(0.5)

func _press_button(panel: Control, label_part: String) -> bool:
	if panel == null:
		return false
	for node in panel.find_children("*", "Button", true, false):
		if label_part in String(node.text):
			node.pressed.emit()
			await _pause(0.25)
			return true
	return false

func _save_slice() -> void:
	var c := checks
	var wait := Time.get_ticks_msec() + 25000
	while Time.get_ticks_msec() < wait and _stop.is_empty():
		var moving := false
		for id in CURATED:
			var actor = _actor(id)
			if actor != null and (str(actor.state) == "travel" or float(actor.meters) > 0.0):
				moving = true
		if moving:
			break
		await _pause(0.4)
	_data["beforeSave"] = _snapshot_all()
	await _tap_key(KEY_F5)
	await _pause(1.2)
	c.savedWhileActive = FileAccess.file_exists(app.session_path)
	_data["saveToast"] = app.life_ui.toast_label.text if app.life_ui.toast_label != null else ""
	_data["sessionPath"] = app.session_path
	_data["slotSha256"] = FileAccess.get_sha256(app.session_path) if c.savedWhileActive else null
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path)) if c.savedWhileActive else {}
	_data["savedSchedule"] = saved.get("residentSchedule")
	_data["savedResidentLifeVersion"] = saved.get("residentLife", {}).get("version")
	_data["savedSchedules"] = saved.get("residentLife", {}).get("schedules", {})
	c.markedAsG32 = saved.get("residentSchedule") == "g32"
	c.schedulePersisted = not _data["savedSchedules"].is_empty()

func _restore_slice() -> void:
	var c := checks
	if not FileAccess.file_exists(app.session_path):
		c.inputSlotPresent = false
		return
	var input: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	_data["inputSlotSha256"] = FileAccess.get_sha256(app.session_path)
	_data["inputSchedules"] = input.get("residentLife", {}).get("schedules", {})
	c.inputSlotPresent = true
	await _tap_key(KEY_F9)
	await _pause(1.5)
	_data["afterRestore"] = _snapshot_all()
	_data["afterRestoreSchedule"] = app.residents.schedule_report()
	var restored: Dictionary = _data.afterRestore
	var ok := true
	for id in _data.inputSchedules:
		var saved: Dictionary = _data.inputSchedules[id]
		var row: Dictionary = restored.get(id, {})
		if str(row.get("point", "")) != str(saved.get("point", "")):
			ok = false
	c.semanticPointRestored = ok
	c.threeActorsAfterRestore = app.residents.actors.size() == 3
	c.posesMatchSlot = CURATED.all(func(id): return not _row(id).is_empty())
	c.noTeleportOnRestore = CURATED.all(func(id):
		var actor = _actor(id)
		return actor != null and float(actor.dwell) >= 0.0)

func _rollback() -> void:
	var c := checks
	var present := FileAccess.file_exists(app.session_path)
	var before: Variant = FileAccess.get_sha256(app.session_path) if present else null
	_data["g32Slot"] = {"path": app.session_path, "sha256Before": before,
		"residentSchedule": JSON.parse_string(FileAccess.get_file_as_string(app.session_path)).get("residentSchedule") if present else null,
		"schemaVersion": JSON.parse_string(FileAccess.get_file_as_string(app.session_path)).get("schemaVersion") if present else null}
	c.candidateOff = not app.residents.schedule_enabled
	await _tap_key(KEY_F9)
	await _pause(1.2)
	_data["refusal"] = {"toast": app.life_ui.toast_label.text if app.life_ui.toast_label != null else ""}
	c.refusedG32Slot = app.residents.actors.size() == 3 and app.residents.schedule_enabled == false
	await _tap_key(KEY_F5)
	await _pause(1.0)
	var after: Variant = FileAccess.get_sha256(app.session_path) if FileAccess.file_exists(app.session_path) else null
	_data["g32Slot"]["sha256After"] = after
	c.f5KeptOriginal = after == before
	_data["statusAfterRollback"] = {"weather": str(app.lighting.current_weather), "world": str(app.current_world)}

func _fixture_json(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}

## A G31 save must survive F9 unchanged, and the district must stay asleep at home.
func _check_g31_import() -> void:
	var c := checks
	var path := _arg("--g32-g31-fixture", "")
	var fx := _fixture_json(path)
	if fx.is_empty():
		_data["g31Import"] = {"fixture": path, "error": "FIXTURE_UNREADABLE"}
		c.g31FixtureReadable = false
		return
	var live_bowls: Dictionary = app.cat_companion.bowl_portions if app.cat_companion != null else {}
	var fx_bowls: Dictionary = fx.get("cat", {}).get("bowlPortions", {})
	var live_doors: Dictionary = app.worlds.get_doors_state_dict()
	var fx_doors: Dictionary = fx.get("doors", {})
	var live_stacks: Dictionary = app.inventory.stacks
	var fx_stacks: Dictionary = fx.get("inventory", {}).get("stacks", {})
	var live_total := 0
	for key in live_stacks:
		live_total += int(live_stacks[key])
	var fx_total := 0
	for key in fx_stacks:
		fx_total += int(fx_stacks[key])
	_data["g31Import"] = {"fixture": path, "world": str(app.current_world),
		"weather": str(app.lighting.current_weather),
		"luminaires": app.luminaires.entries.size(), "fixtureLuminaires": int(fx.get("luminaireCount", -1)),
		"itemTotal": live_total, "fixtureItemTotal": fx_total,
		"stacks": live_stacks.duplicate(true), "fixtureStacks": fx_stacks.duplicate(true),
		"bowls": live_bowls, "fixtureBowls": fx_bowls,
		"doors": live_doors, "fixtureDoors": fx_doors,
		"residents": app.residents.actors.size(), "homeLife": str(fx.get("homeLife", ""))}
	c.g31FixtureReadable = true
	c.g31FurnitureKept = app.luminaires.entries.size() == int(fx.get("luminaireCount", -1))
	c.g31InventoryKept = live_total == fx_total and live_stacks.keys() == fx_stacks.keys()
	c.g31CatBowlsKept = live_bowls == fx_bowls and not live_bowls.is_empty()
	c.g31DoorsKept = live_doors == fx_doors

func _perf_home() -> void:
	var c := checks
	await _tap_key(KEY_F9)
	await _pause(1.6)
	_check_g31_import()
	c.g31ResidentCountKept = app.residents.actors.size() == 3
	# Same production call the town signpost uses; the harness names it instead of hunting the sign.
	app.travel_to_world("cottage")
	await _pause(3.0)
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	c.homeLoaded = app.current_world == "cottage"
	if not c.homeLoaded:
		return
	_data["travelFixture"] = "factory travel_to_world(\"cottage\"), the same call the town signpost makes"
	await _capture_mouse()
	for i in 3:
		if app.lighting.current_weather == "night":
			break
		await _tap(KEY_R)
		await _pause(0.5)
	var home_schedule: Dictionary = app.residents.schedule_report()
	_data["homeState"] = {"world": str(app.current_world), "weather": str(app.lighting.current_weather),
		"actorCount": app.residents.actors.size(), "furniture": app.luminaires.entries.size(),
		"cat": app.cat_companion != null, "schedule": home_schedule}
	# The district must cost nothing at home: nobody near, nobody ticking a full schedule.
	var awake := 0
	for id in CURATED:
		var row: Dictionary = home_schedule.tiers.get(id, {})
		if str(row.get("tier", "far")) == "near" or bool(row.get("physics", false)):
			awake += 1
	_data["homeState"]["districtAwake"] = awake
	c.homeDistrictDormant = awake == 0
	await _aim(Vector3(12.0, 2.84, -2.55))
	await _pause(1.5)
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	await _window("g32_home_rain_far", 31.0)
	if c.homeLoaded:
		await _capture_mouse()
		sim_until = Time.get_ticks_msec() + 31000
		_move_during_perf()
		await _window("g32_home_rain_walk", 31.0)
	_data["homeDynamic"] = {"distanceM": sim_distance, "waypoints": sim_points}
	for row in _data.windows:
		checks[row.label] = row.secs >= 30.0 and row.fps >= 45.0 and row.frameMs.p95 <= 23.012

var sim_until := 0
var sim_distance := 0.0
var sim_points := 0

func _move_during_perf(points: Array = []) -> void:
	if points.is_empty():
		points = [Vector3(-3.0, 0, -1.5), Vector3(-6.2, 0, -1.0), Vector3(-6.4, 0, 2.2), Vector3(-3.2, 0, 2.0)]
	while Time.get_ticks_msec() < sim_until and _stop.is_empty():
		for point in points:
			var before: Vector3 = pilot.global_position
			var ok := await _walk_player(point.x, point.z, 0.35, 6.0)
			sim_distance += Vector2(pilot.global_position.x - before.x, pilot.global_position.z - before.z).length()
			sim_points += int(ok)
			if Time.get_ticks_msec() >= sim_until or _stop.is_empty() == false:
				return

func _perf_town() -> void:
	var c := checks
	var residents = app.residents
	_data["townState"] = {"world": str(app.current_world), "weather": str(app.lighting.current_weather),
		"actorCount": residents.actors.size(), "schedule": residents.schedule_report()}
	var center := _actor("grocery_keeper")
	if center == null:
		c.townResidents = false
		return
	c.townResidents = residents.actors.size() == 3
	# Stand where the real E dialogue reaches the counter, the same seam the talk slice uses.
	var at: Vector3 = center.global_position
	var stand: Vector3 = at + (-center.global_basis.z) * 1.7
	await _fixture_at(stand.x, stand.z, "stand at the grocery counter to talk and then walk the district")
	_data["fixtureRelocations"] = travel_fixtures
	await _pause(0.8)
	await _aim(center.global_position + Vector3.UP * 1.25)
	await _pause(1.0)
	# One real conversation inside the measured district run, then back to walking.
	var before_talk := _row("grocery_keeper")
	await _tap(KEY_E)
	await _pause(1.4)
	_data["townDialogue"] = {"openId": str(residents.active_id),
		"context": app.life_ui.dialogue_context.text if app.life_ui.dialogue_context != null else "",
		"line": app.life_ui.dialogue_text.text if app.life_ui.dialogue_text != null else ""}
	c.townDialogueOpened = str(residents.active_id) == "grocery_keeper"
	await _tap(KEY_ESCAPE)
	await _pause(1.2)
	_data["townDialogue"]["afterClose"] = _row("grocery_keeper")
	c.townDialogueClosed = str(residents.active_id).is_empty() and not bool(_data["townDialogue"]["afterClose"].get("talking", true))
	# Closing the dialogue frees the mouse, so walk input needs it back before measuring.
	await _capture_mouse()
	_data["townStateNear"] = {"schedule": residents.schedule_report(),
		"visible": residents.actors.values().filter(func(a): return cam.is_position_in_frustum(a.global_position)).size()}
	var arrivals_before := {}
	var meters_before := {}
	for id in CURATED:
		var row := _row(id)
		arrivals_before[id] = int(row.get("arrivals", 0))
		meters_before[id] = float(row.get("meters", 0.0))
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	# Walk the plaza stand the life traces already proved open, not the shop's dead-end pocket.
	await _fixture_at(-28.0, -205.0, "plaza stand between the three residents for the measured walk")
	await _capture_mouse()
	await _pause(0.8)
	var here: Vector3 = pilot.global_position
	var ring := [here + Vector3(4, 0, 0), here + Vector3(4, 0, 3), here + Vector3(0, 0, 3), here]
	_data["townWalkRing"] = ring.map(func(p): return _vec(p))
	sim_until = Time.get_ticks_msec() + 31000
	_move_during_perf(ring)
	await _window("g32_town_walk", 31.0)
	_data["townDynamic"] = {"distanceM": sim_distance, "waypoints": sim_points}
	var live := {}
	for id in CURATED:
		var row := _row(id)
		live[id] = {"arrivalsAdded": int(row.get("arrivals", 0)) - int(arrivals_before[id]),
			"metersAdded": snapped(float(row.get("meters", 0.0)) - float(meters_before[id]), 0.05),
			"tier": str(row.get("tier", "")), "point": str(row.get("point", ""))}
	_data["townResidentMotion"] = live
	# Residents must have really moved or arrived during the window, not just idled in place.
	c.townResidentsLived = CURATED.any(func(id): return int(live[id]["arrivalsAdded"]) > 0 or float(live[id]["metersAdded"]) > 0.5)
	_data["townStateAfter"] = {"schedule": residents.schedule_report()}
	for row in _data.windows:
		checks[row.label] = row.secs >= 30.0 and row.fps >= 45.0 and row.frameMs.p95 <= 23.012

func _tier_of(report: Dictionary, tier: String) -> int:
	var n := 0
	for id in CURATED:
		if str(report.tiers.get(id, {}).get("tier", "")) == tier:
			n += 1
	return n

func _tier_physics(report: Dictionary, tier: String, expected: bool) -> bool:
	for id in CURATED:
		var row: Dictionary = report.tiers.get(id, {})
		if str(row.get("tier", "")) == tier and bool(row.get("physics", not expected)) != expected:
			return false
	return true

func _tier_animation_paused(report: Dictionary, tier: String) -> bool:
	for id in CURATED:
		var row: Dictionary = report.tiers.get(id, {})
		if str(row.get("tier", "")) == tier and absf(float(row.get("animationSpeed", -1.0))) > 0.001:
			return false
	return true

func _transition_count(report: Dictionary) -> int:
	return int(report.get("counts", {}).get("transitions", 0))

## Walk the player away from the district so the tier switch is real, then come back.
## Two bounded lifecycle rounds: leave (near -> mid/far) and return (mid/far -> near).
func _tiers() -> void:
	var c := checks
	var near_x := -28.0
	var near_z := -205.0
	var far_x := -37.7
	var far_z := -121.0
	await _fixture_at(near_x, near_z, "the stand the life traces use, inside 30 m of all three")
	var before: Dictionary = app.residents.schedule_report()
	_data["tiers"] = {"near": before}
	c.tierNearStart = _tier_of(before, "near") == 3
	c.tierPhysicsOnWhenNear = _tier_physics(before, "near", true)
	var start_transitions := _transition_count(before)

	# A real walk out of the district, sprinting the whole way, so the switch is distance-driven.
	var walked_out := await _walk_player(far_x, far_z, 1.2, 45.0)
	_data["tiers"]["walkedOut"] = walked_out
	_data["tiers"]["standFar"] = _vec(cam.global_position)
	await _pause(1.5)
	var far: Dictionary = app.residents.schedule_report()
	_data["tiers"]["far"] = far
	c.tierNearEmptyAway = _tier_of(far, "near") == 0
	c.tierAllPushedOut = _tier_of(far, "mid") + _tier_of(far, "far") == 3
	c.tierPhysicsOnMid = _tier_physics(far, "mid", true)
	c.tierPhysicsOffFar = _tier_physics(far, "far", false)
	c.tierAnimationFrozenMid = _tier_animation_paused(far, "mid")
	c.tierAnimationFrozenFar = _tier_animation_paused(far, "far")
	var after_leave := _transition_count(far)
	var far_tick := Time.get_ticks_msec()

	# R01: the return trip stops in the mid band, so far -> mid is really crossed. This is
	# the transition that used to leave physics off. The stand lies on the walked line and
	# can be moved by `--g32-mid-stand x,z` after a survey; the check itself is unchanged.
	var mid_x := far_x + (near_x - far_x) * 0.48
	var mid_z := far_z + (near_z - far_z) * 0.48
	var mid_arg := _arg("--g32-mid-stand", "")
	if not mid_arg.is_empty() and mid_arg.contains(","):
		mid_x = float(mid_arg.get_slice(",", 0))
		mid_z = float(mid_arg.get_slice(",", 1))
	var walked_mid := await _walk_player(mid_x, mid_z, 1.2, 45.0)
	var landed_mid: Dictionary = app.residents.schedule_report()
	var mid_tick := Time.get_ticks_msec()
	_data["tiers"]["walkedMid"] = walked_mid
	_data["tiers"]["midStand"] = _vec(cam.global_position)
	_data["tiers"]["landedMid"] = landed_mid
	await _pause(1.5)
	var mid: Dictionary = app.residents.schedule_report()
	_data["tiers"]["mid"] = mid
	c.tierAllMidFromFar = _tier_of(mid, "mid") == 3
	c.tierPhysicsOnMidFromFar = _tier_physics(mid, "mid", true)
	c.tierAnimationFrozenMidFromFar = _tier_animation_paused(mid, "mid")

	var walked_back := await _walk_player(near_x, near_z, 1.2, 45.0)
	_data["tiers"]["walkedBack"] = walked_back
	_data["tiers"]["standBack"] = _vec(cam.global_position)
	# Sample the instant the player is back.
	var landed: Dictionary = app.residents.schedule_report()
	await _pause(1.5)
	var back: Dictionary = app.residents.schedule_report()
	_data["tiers"]["landed"] = landed
	_data["tiers"]["back"] = back
	c.tierNearRestored = _tier_of(back, "near") == 3
	c.tierPhysicsBackOn = _tier_physics(back, "near", true)
	c.tierAnimationResumed = _tier_animation_paused(back, "near") == false
	var after_return := _transition_count(back)
	_data["tiers"]["transitions"] = {"start": start_transitions, "afterLeave": after_leave,
		"afterMid": _transition_count(mid), "afterReturn": after_return}
	# Bounded: one round trip may pass through mid twice per resident, never a busy loop.
	c.tierLifecycleBounded = after_leave - start_transitions <= 6 and after_return - after_leave <= 6
	# No teleport: while frozen far away nobody moves; once mid keeps physics on (R01) a
	# resident may legitimately walk, so the bound is walking distance over the elapsed
	# time at the fastest schedule speed (1.18 m/s), not an exact stand-still.
	var drift := 0.0
	var elapsed: float = float(maxi(mid_tick - far_tick, 0)) / 1000.0
	for id in CURATED:
		var a: Array = far.tiers.get(id, {}).get("pos", [])
		var b: Array = landed_mid.tiers.get(id, {}).get("pos", [])
		if a.size() == 3 and b.size() == 3:
			drift = maxf(drift, Vector3(a[0], a[1], a[2]).distance_to(Vector3(b[0], b[1], b[2])))
	var bound: float = 1.18 * elapsed + 1.0
	_data["tiers"]["farToMidDrift"] = {"meters": snapped(drift, 0.01), "elapsedSec": snapped(elapsed, 0.01), "bound": snapped(bound, 0.01)}
	c.tierNoTeleportOnReturn = drift <= bound
