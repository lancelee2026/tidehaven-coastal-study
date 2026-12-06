extends "route.gd"
## Native input follow-up. Only the observer reads vessel and avatar state.

var observations: Array[Dictionary] = []
var last_observation := 0
var motion_min_speed := INF
var motion_max_speed := 0.0

func _run() -> void:
	process_frame.connect(_observe_motion)
	await super._run()

func _sail_to(target: Vector2, tolerance: float, reverse: bool = false) -> bool:
	if target == Vector2(29.0, -23.8):
		return await super._sail_to(Vector2(29.4, -22.95), 0.55)
	if target == Vector2(30.0, -23.8):
		if not await super._sail_to(Vector2(32.3, -22.4), 0.65):
			return false
		if not await super._sail_to(Vector2(29.4, -23.8), 0.4):
			return false
		return await _align(boat.berth_yaw, 10.0)
	if reverse:
		var reached := await super._sail_to(target, tolerance, true)
		if not reached:
			return false
		# Continue reversing in the slip and check that the vessel stays on the
		# seaward side of the walkable deck and can pull forward again.
		await _hold(KEY_S, 1.55)
		_record("inner_slip_boundary", boat.anchor.x > boat.dock_hint.x and not boat.notice.is_empty(),
			{"deckEndX": boat.dock_hint.x, "clearanceX": boat.anchor.x - boat.dock_hint.x})
		await _hold(KEY_W, 0.4)
		await _pause(1.35)
		_record("leave_inner_slip", boat.near_dock() and boat.notice.is_empty())
		return true
	return await super._sail_to(target, tolerance, reverse)

func _cargo_round_trip() -> bool:
	if not await super._cargo_round_trip():
		return false
	var start_yaw := boat.yaw as float
	var start_look: float = pilot.rotation.y
	await _aim_player_toward(pilot, cam, boat.anchor + Vector3.RIGHT * 8 + Vector3.UP, 24)
	var look_delta := absf(wrapf(pilot.rotation.y - start_look, -PI, PI))
	_record("independent_look", look_delta > 0.50 and is_equal_approx(start_yaw, boat.yaw),
		{"cameraYawDelta": look_delta, "boatYawDelta": boat.yaw - start_yaw})
	for i in 2:
		if not await _swim_round_trip(i + 1):
			return false
	return true

func _swim_round_trip(index: int) -> bool:
	var label := "swim_%d_" % index
	var start: Dictionary = boat.snapshot()
	var original_hull: int = boat.hull.get_instance_id()
	var original_mounts: int = boat.mounts
	var original_releases: int = boat.releases
	_record(label + "before", true, _residency())
	await _tap(KEY_E)
	if pilot.boat_riding or pilot.water_mode != pilot.WaterMode.SURFACE_SWIM:
		_record(label + "surface_exit", false)
		return false
	var distant: Vector3 = boat.local_anchor(Vector3(47, 0, 0.05))
	var reached := await _move_toward_xz(pilot, cam, distant, 0.7, 31.0, true)
	await _pause(0.35)
	var released: bool = reached and boat.hull == null and boat.releases == original_releases + 1
	released = released and not boat.town.records.has(boat.ID) and boat.ocean.get_shader_parameter("dry_hull") == Vector4.ZERO
	_record(label + "released", released, _residency())
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46, 0, 0))
	await _move_toward_xz(pilot, cam, gunwale, 0.38, 31.0, true)
	if boat.hull == null:
		_record(label + "remounted", false, _residency())
		return false
	var new_hull: int = boat.hull.get_instance_id()
	var target: Vector3 = boat.anchor + Vector3.UP * (boat.heave + 0.53)
	await _aim_player_toward(pilot, cam, target, 22)
	if index == 1:
		await _snap("06-remounted")
	await _tap(KEY_E)
	var mask: Vector4 = boat.ocean.get_shader_parameter("dry_hull")
	var same: bool = pilot.boat_riding and boat.snapshot() == start and new_hull != original_hull
	same = same and boat.mounts == original_mounts + 1 and boat.get_child_count() == 1
	same = same and boat.town.records[boat.ID].node == boat.hull
	same = same and mask.is_equal_approx(Vector4(boat.anchor.x, boat.anchor.z, boat.yaw, 1))
	await _pause(1.2)
	_record(label + "remounted", same, _residency())
	return released and same

func _residency() -> Dictionary:
	var stream: Node = app.worlds.reef_water.g20_stream
	var result := _prod_snapshot(stream, stream.center)
	var center: Vector3 = boat.anchor
	var player_pos: Vector3 = pilot.global_position
	var audio_count := 0
	for kind in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
		audio_count += app.find_children("*", kind, true, false).size()
	result.merge({
		"distanceXZ": Vector2(player_pos.x - center.x, player_pos.z - center.z).length(),
		"boatMounts": boat.mounts, "boatReleases": boat.releases, "boatChildren": boat.get_child_count(),
		"boatInstance": boat.hull.get_instance_id() if boat.hull != null else 0,
		"boatSnapshot": boat.snapshot(), "audioNodes": audio_count,
	})
	return result

func _observe_motion() -> void:
	var now := Time.get_ticks_msec()
	if now - last_observation < 100 or not is_instance_valid(boat):
		return
	last_observation = now
	var mask: Vector4 = boat.ocean.get_shader_parameter("dry_hull")
	var hull_y: Variant = boat.hull.global_position.y if boat.hull != null else null
	if pilot.boat_riding:
		motion_min_speed = minf(motion_min_speed, absf(boat.speed))
		motion_max_speed = maxf(motion_max_speed, absf(boat.speed))
	observations.append({"ms": now, "camera": str(cam.global_transform), "boat": str(boat.anchor),
		"speed": boat.speed, "yaw": boat.yaw, "hullY": hull_y, "dryHull": str(mask),
		"riding": pilot.boat_riding, "waterMode": pilot.water_mode})

func _finish(passed: bool) -> void:
	passed = passed and checks.get("independent_look", {}).get("ok", false)
	passed = passed and checks.get("inner_slip_boundary", {}).get("ok", false)
	passed = passed and checks.get("leave_inner_slip", {}).get("ok", false)
	_write_json("independent-route.json", {"pass": passed, "scope": "Native Godot Input.parse_input_event",
		"checks": checks, "minSpeed": motion_min_speed if is_finite(motion_min_speed) else null,
		"maxSpeed": motion_max_speed})
	_write_json("motion.json", {"intervalMinMs": 100, "samples": observations})
	await app.request_game_exit()
