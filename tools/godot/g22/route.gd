extends "../g20/qa.gd"
## Representative development route using the shared real-input driver.

var checks := {}
var pilot: Node
var cam: Camera3D
var boat: Node3D
var frame_ms: Array[float] = []
var prev_frame_us := 0

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	boat = app.worlds.town.boat
	for i in 18:
		await process_frame
	if app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	await _capture_mouse()
	if boat == null or not await _walk_to_berth():
		_finish(false)
		return
	await _aim_player_toward(pilot, cam, Vector3(boat.anchor.x, 0.65, boat.anchor.z), 24)
	await _tap(KEY_E)
	_record("boarded", pilot.boat_riding)
	if not pilot.boat_riding:
		_finish(false)
		return
	await _snap("01-berth")
	await _hold(KEY_W, 2.7)
	await _pause(0.9)
	_record("cleared_berth", boat.anchor.x > boat.berth.x + 4.0)
	if not checks.cleared_berth.ok:
		_finish(false)
		return
	if qa_mode == "boat-s1":
		await _reverse_to_berth()
		_finish(checks.deck_exit.ok)
		return
	await _offshore()

func _capture_mouse() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await process_frame
	click = click.duplicate()
	click.pressed = false
	Input.parse_input_event(click)
	await process_frame

func _walk_to_berth() -> bool:
	var points := [
		Vector3(-6.49, 0, -1.15), Vector3(-6.52, 0, 2.6), Vector3(-6.61, 0, 4.05),
		Vector3(-0.6, 0, 3.65), Vector3(2.55, 0, 1.45), Vector3(3.45, 0, -5.7),
		Vector3(5.18, 0, -8.6), Vector3(5.18, 0, -17.7), Vector3(5.15, 0, -23.8),
		Vector3(6.1, 0, -23.8), Vector3(8.3, 0, -23.8), Vector3(13.9, 0, -23.8), Vector3(15.75, 0, -23.8),
	]
	for i in points.size():
		if i == 1 and not app.worlds.is_front_door_open():
			await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 22)
			await _tap(KEY_E)
		if not await _move_toward_xz(pilot, cam, points[i], 0.37 if i < 9 else 0.23, 9.0, false):
			_record("walk_blocked", false, {"goal": str(points[i]), "waypoint": i})
			return false
	_record("dock_walk", true)
	return true

func _pause(seconds: float) -> void:
	await create_timer(seconds).timeout

func _reverse_to_berth() -> void:
	_key(KEY_S, true)
	var end := Time.get_ticks_msec() + 14000
	while boat.anchor.x > boat.berth.x + 0.65 and Time.get_ticks_msec() < end:
		await physics_frame
	_key(KEY_S, false)
	await _pause(0.85)
	await _tap(KEY_E)
	_record("deck_exit", not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.LAND)

func _offshore() -> void:
	var stream: Node = app.worlds.reef_water.g20_stream
	var first_tile: Vector2i = stream.center
	var first_loads: int = stream.loads
	var boat_instance: int = boat.hull.get_instance_id()
	process_frame.connect(_observe_frame)
	var approached := await _sail_to(Vector2(29.0, -23.8), 1.0)
	var sailed := approached and await _sail_to(Vector2(52.0, 10.5), 1.2)
	process_frame.disconnect(_observe_frame)
	if not sailed:
		_record("offshore_waypoint", false)
		_finish(false)
		return
	await _pause(0.9)
	_record("crossed_tile", stream.center != first_tile, {"from": str(first_tile), "to": str(stream.center), "tileLoads": stream.loads - first_loads, "tileReleases": stream.releases})
	await _aim_player_toward(pilot, cam, boat.anchor + boat.forward() * 5.0, 20)
	await _snap("02-offshore")
	await _tap(KEY_E)
	_record("offshore_exit", not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM)
	if not checks.offshore_exit.ok:
		_finish(false)
		return
	await _hold(KEY_CTRL, 0.6)
	_record("dived", pilot.water_mode == pilot.WaterMode.SUBMERGED)
	var target := Vector3(boat.anchor.x, app.worlds.reef_water.waterline() + 0.40, boat.anchor.z)
	await _aim_player_toward(pilot, cam, target, 20)
	await _snap("03-underwater")
	var scallop := _find_forage("reef_canyon_scallop_01")
	if not scallop.is_empty():
		var at: Vector3 = scallop.pos
		await _move_in_3d(pilot, cam, at + Vector3(0.85, 0.56, 0.0), 0.72, 14.0, false)
		await _aim_player_toward(pilot, cam, at + Vector3.UP * 0.11, 24)
		await _tap(KEY_E)
	_record("caught_scallop", app.inventory.collected_forage.has("reef_canyon_scallop_01"))
	await _hold(KEY_SPACE, 1.8)
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0, 0))
	await _move_toward_xz(pilot, cam, gunwale, 0.32, 14.0, false)
	await _aim_player_toward(pilot, cam, target, 20)
	await _tap(KEY_E)
	_record("same_boat", pilot.boat_riding and boat.hull.get_instance_id() == boat_instance)
	if not checks.same_boat.ok:
		_finish(false)
		return
	if qa_mode == "boat-cargo" and not await _cargo_round_trip():
		_finish(false)
		return
	if not await _sail_to(Vector2(30.0, -23.8), 0.95) or not await _align(boat.berth_yaw, 10.0):
		_record("return_waypoint", false)
		_finish(false)
		return
	if not await _sail_to(Vector2(boat.berth.x + 0.75, boat.berth.z), 0.42, true):
		_record("return_approach", false)
		_finish(false)
		return
	await _pause(0.85)
	await _tap(KEY_E)
	_record("deck_exit", not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.LAND)
	if checks.deck_exit.ok:
		await _aim_player_toward(pilot, cam, boat.anchor + Vector3.UP * 0.55, 20)
		await _snap("04-return")
	_finish(checks.crossed_tile.ok and checks.dived.ok and checks.caught_scallop.ok and checks.deck_exit.ok)

func _observe_frame() -> void:
	var now := Time.get_ticks_usec()
	if prev_frame_us > 0:
		frame_ms.append(float(now - prev_frame_us) / 1000.0)
	prev_frame_us = now

func _cargo_round_trip() -> bool:
	await _tap(KEY_I)
	var ui: LifeLoopUI = app.life_ui
	var item := "reef_scallop"
	var initial_pos: Vector3 = boat.anchor
	_key(KEY_W, true)
	await _pause(0.35)
	_key(KEY_W, false)
	_record("inventory_releases_throttle", boat.anchor == initial_pos and is_zero_approx(boat.speed))
	await _click(ui.cargo_put)
	_record("cargo_stow", boat.cargo.get(item, 0) == 1 and app.inventory.get_count(item) == 0 and app.inventory.get_total_shell_value() == 0)
	await _snap("05-cargo")
	await _click(ui.cargo_take)
	_record("cargo_take", boat.cargo.is_empty() and app.inventory.get_count(item) == 1)
	await _click(ui.cargo_put)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var dock_state: Dictionary = saved.get("worldStates", {}).get("town", {}).get("coastalBoat", {}) if saved is Dictionary else {}
	_record("cargo_saved_offshore", saved is Dictionary and dock_state.get("cargo", {}).get(item, 0) == 1 and saved.get("player", {}).get("aboard") == boat.ID)
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	await _pause(0.1)
	return checks.inventory_releases_throttle.ok and checks.cargo_stow.ok and checks.cargo_take.ok and checks.cargo_saved_offshore.ok

func _click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for state in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = state
		Input.parse_input_event(event)
		for i in 3:
			await process_frame

func _sail_to(target: Vector2, tolerance: float, reverse: bool = false) -> bool:
	var end := Time.get_ticks_msec() + 37000
	var achieved := false
	var previous_distance := INF
	var stagnant := 0
	while Time.get_ticks_msec() < end:
		var offset := target - Vector2(boat.anchor.x, boat.anchor.z)
		if offset.length() <= tolerance:
			achieved = true
			break
		var desired := atan2(offset.x, offset.y) + (PI if reverse else 0.0)
		var error := wrapf(desired - boat.yaw, -PI, PI)
		var drive := not reverse and absf(error) < 0.35
		_key(KEY_W, drive)
		_key(KEY_S, reverse and absf(error) < 0.23)
		_steer(error)
		for i in 4:
			await physics_frame
		if absf(previous_distance - offset.length()) < 0.001 and absf(boat.slew) < 0.025:
			stagnant += 1
		else:
			stagnant = 0
		if stagnant > 45:
			break
		previous_distance = offset.length()
	_clear_drive()
	_record("waypoint_" + str(target), achieved)
	return achieved

func _align(heading: float, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < end:
		var error := wrapf(heading - boat.yaw, -PI, PI)
		if absf(error) < 0.083:
			_clear_drive()
			return true
		_steer(error)
		await physics_frame
	_clear_drive()
	return false

func _steer(error: float) -> void:
	_key(KEY_A, error > 0.073)
	_key(KEY_D, error < -0.073)

func _clear_drive() -> void:
	for code in [KEY_W, KEY_S, KEY_A, KEY_D]:
		_key(code, false)

func _record(label: String, passed: bool, extra: Dictionary = {}) -> void:
	var row := {
		"ok": passed, "player": str(pilot.global_position), "riding": pilot.boat_riding,
		"waterMode": pilot.water_mode, "windowFocused": root.has_focus(),
	}
	if boat != null:
		row.merge({"ship": str(boat.anchor), "heave": boat.heave, "yaw": boat.yaw, "speed": boat.speed, "notice": boat.notice, "shipId": boat.ID})
	row.merge(extra)
	checks[label] = row
	print("G22 ", label, " ", JSON.stringify(row))

func _finish(passed: bool) -> void:
	var report := {"pass": passed, "mode": qa_mode, "inputs": "Godot Input.parse_input_event", "checks": checks}
	if not frame_ms.is_empty():
		var ordered := frame_ms.duplicate()
		ordered.sort()
		report["observation"] = {
			"window": "offshore waypoints, development observation",
			"seconds": frame_ms.reduce(func(total, value): return total + value, 0.0) / 1000.0,
			"frames": frame_ms.size(), "p95Ms": _percentile(ordered, 0.95),
			"p99Ms": _percentile(ordered, 0.99), "maxMs": ordered.back(),
			"renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"output": str(root.size), "scale": root.scaling_3d_scale,
		}
		_write_json("frame-ms.json", {"framesMs": frame_ms})
	_write_json("route.json", report)
	quit(0 if passed else 1)
