extends SceneTree

## Real keyboard/mouse smoke + visual inspection of isolated TE-G20 coast_slice.tscn
## Uses real InputEventKey / InputEventMouseMotion + exact G19 SceneTree pattern.

var lab: Node3D
var out_dir := "/tmp/g20-slice-smoke"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		if args[i] == "--output":
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("run")

func _key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func _turn_mouse(dx: float, dy: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(dx, dy)
	Input.parse_input_event(e)

func _aim(target: Vector3, steps := 6) -> void:
	var p: CharacterBody3D = lab.player
	var cam: Camera3D = lab.camera
	var dir := (target - cam.global_position).normalized()
	var target_yaw := atan2(-dir.x, -dir.z)
	var target_pitch := clampf(asin(clampf(dir.y, -0.99, 0.99)), -1.4, 1.4)
	var dyaw := wrapf(target_yaw - p.rotation.y, -PI, PI)
	var dpitch := target_pitch - cam.rotation.x
	var rx := -dyaw / 0.0022
	var ry := -dpitch / 0.0022
	for _i in steps:
		_turn_mouse(rx / float(steps), ry / float(steps))
		await process_frame

func _move_to(target: Vector3, tol := 1.8, max_sec := 8.0, sprint := true) -> void:
	var t0 := Time.get_ticks_msec()
	if sprint: _key(KEY_SHIFT, true)
	while float(Time.get_ticks_msec() - t0) / 1000.0 < max_sec:
		var pos: Vector3 = lab.player.global_position
		var delta := target - pos
		var swimming := pos.y < 0.034 - 0.18
		var dist := delta.length() if swimming else Vector2(delta.x, delta.z).length()
		if dist <= tol:
			break
		var aim_pt := target if swimming else Vector3(target.x, lab.camera.global_position.y - 0.1, target.z)
		await _aim(aim_pt, 2)
		_key(KEY_W, true)
		if swimming and delta.y < -0.7:
			_key(KEY_CTRL, true); _key(KEY_SPACE, false)
		elif swimming and delta.y > 0.7:
			_key(KEY_SPACE, true); _key(KEY_CTRL, false)
		else:
			_key(KEY_CTRL, false); _key(KEY_SPACE, false)
		for _f in 4: await process_frame
	_key(KEY_W, false); _key(KEY_CTRL, false); _key(KEY_SPACE, false); _key(KEY_SHIFT, false)
	await physics_frame

func _check_ray_vs_survey(wx: float, wz: float) -> Dictionary:
	var q_y: float = lab.stream.sample_world_height(wx, wz)
	var space: PhysicsDirectSpaceState3D = lab.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, q_y + 20.0, wz), Vector3(wx, q_y - 20.0, wz), 1, [lab.player.get_rid()])
	ray.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(ray)
	var hit_y := -999.0 if hit.is_empty() else float(hit.position.y)
	return {
		"wx": snapped(wx, 0.01), "wz": snapped(wz, 0.01),
		"surveyY": snapped(q_y, 0.0001),
		"rayY": snapped(hit_y, 0.0001),
		"deltaM": snapped(absf(hit_y - q_y), 0.0001) if not hit.is_empty() else -1.0,
		"hit": not hit.is_empty(),
	}

func _snap(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(shot_name + ".jpg"), 0.88)
	print("G20_SHOT " + shot_name)

func run() -> void:
	print("G20_SLICE_START")
	change_scene_to_file("res://experiments/g20/coast_slice.tscn")
	await scene_changed
	lab = current_scene
	var t0 := Time.get_ticks_msec()
	while (not lab.stream.ready_at_world(lab.player.global_position) or lab.stream.loads < 80) and Time.get_ticks_msec() - t0 < 14000:
		await process_frame
	print("G20_SLICE_READY loads=%d ms=%d pos=%s" % [lab.stream.loads, Time.get_ticks_msec() - t0, str(lab.player.global_position)])
	for _i in 6: await process_frame

	var report := {"initialMs": Time.get_ticks_msec() - t0, "checks": [], "route": {}}

	# 1. Shore view from Cottage anchor overlooking beach, foam & rocky southern cape
	await _aim(Vector3(18.0, -0.5, 16.0), 6)
	await _snap("01_slice_shore_view")
	report["checks"].append(_check_ray_vs_survey(lab.player.global_position.x, lab.player.global_position.z))

	# 2. Walk down beach -> swim across sunlit sandy cove to Shallow Reef Pocket (39, -2.0, 10)
	await _move_to(Vector3(4.0, 0.2, 10.4), 1.6, 7.0, false)
	report["route"]["reachedShore"] = str(lab.player.global_position)
	report["checks"].append(_check_ray_vs_survey(4.0, 10.4))

	await _move_to(Vector3(26.0, -0.6, 10.0), 2.2, 8.0, true)
	await _move_to(Vector3(39.0, -2.0, 10.0), 2.4, 8.0, true)
	report["route"]["reachedShallowReef"] = str(lab.player.global_position)
	report["checks"].append(_check_ray_vs_survey(39.0, 10.0))

	# Look back from shallow reef toward Cottage beach & rocky headlands
	await _aim(Vector3(4.0, 1.2, 10.0), 8)
	await _snap("02_slice_cove_lookback_underwater")

	# 3. Swim to OLD G17/G18/G19 FAILED SHORELINE ANGLE (surface & underwater!)
	await _move_to(Vector3(32.0, -0.9, 34.0), 2.5, 8.0, true)
	await _aim(Vector3(10.0, 0.5, 38.0), 8)
	await _snap("03_slice_old_failed_sw_angle_surface")
	report["checks"].append(_check_ray_vs_survey(32.0, 34.0))

	await _move_to(Vector3(38.0, -4.5, 44.0), 2.8, 8.0, true)
	await _aim(root_look(12.0, -2.5, 42.0), 8)
	await _snap("04_slice_sw_slope_underwater")
	report["checks"].append(_check_ray_vs_survey(38.0, 44.0))

	# 4. Swim to deep canyon dropoff & rock outcrops (verify triplanar rock + deep water!)
	await _move_to(Vector3(58.0, -14.0, 14.0), 3.0, 10.0, true)
	await _aim(Vector3(42.0, -4.0, 10.0), 8)
	await _snap("05_slice_deep_reef_triplanar_lookback")
	report["checks"].append(_check_ray_vs_survey(58.0, 14.0))

	# 5. Return smoothly all the way back onto Cottage dry beach!
	await _move_to(Vector3(24.0, -0.4, 10.0), 2.6, 10.0, true)
	await _move_to(Vector3(2.2, 0.4, 10.4), 2.0, 9.0, false)
	report["route"]["returnedToLand"] = str(lab.player.global_position)
	report["route"]["returnedAboveWater"] = lab.player.global_position.y >= 0.034
	report["stream"] = {"loads": lab.stream.loads, "releases": lab.stream.releases, "active": lab.stream.active.size()}

	var f := FileAccess.open(out_dir.path_join("slice_smoke.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("TE_G20_SLICE_SMOKE_DONE " + JSON.stringify(report))
	quit(0)

func root_look(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)
