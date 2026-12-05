extends SceneTree
## TE-G20.1 Short Dev Verification (Quota-Protected)
## Verifies:
##   --verify-mode coast-and-sea : Seam views (north Pelican Point, shallow W.x=21.93, SW, tier boundary) + 10s cross-zone dev perf
##   --verify-mode rain-cottage  : Rain-night cottage (4s settle + 10s dev perf with cat & owned lit lamp ON + window view shot)

const BufferProbe := preload("../verify_g13_quality.gd").BufferProbe
const COTTAGE_EYE := Vector3(-1.18, 4.18, -5.65)
const COTTAGE_LOOK := Vector3(-6.45, 3.62, -2.55)

var out_dir := "/tmp/g20_1-verify"
var verify_mode := "coast-and-sea"
var app: Node = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--out-dir")
	if idx >= 0 and idx + 1 < args.size():
		out_dir = args[idx + 1]
	var midx := args.find("--verify-mode")
	if midx >= 0 and midx + 1 < args.size():
		verify_mode = args[midx + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap(code: Key) -> void:
	_key(code, true)
	await physics_frame
	await physics_frame
	_key(code, false)
	await physics_frame

func _mouse_rel(dx: float, dy: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(dx, dy)
	Input.parse_input_event(ev)

func _aim(player: Node3D, cam: Camera3D, target: Vector3, steps: int = 12) -> void:
	for _i in steps:
		var eye := cam.global_position
		var dir := (target - eye).normalized()
		var dyaw := wrapf(atan2(-dir.x, -dir.z) - player.rotation.y, -PI, PI)
		var cur_pitch := float(player.head.rotation.x) if ("head" in player and player.head != null) else float(cam.rotation.x)
		var dpitch := asin(clampf(dir.y, -0.92, 0.92)) - cur_pitch
		if absf(dyaw) < 0.015 and absf(dpitch) < 0.015:
			break
		_mouse_rel(clampf(-dyaw / 0.0022, -140.0, 140.0), clampf(-dpitch / 0.0022, -90.0, 90.0))
		await process_frame

func _move_xz(player: Node3D, cam: Camera3D, target: Vector3, tol: float, max_secs: float, sprint: bool = true) -> bool:
	if app.life_ui != null and app.life_ui.any_panel_open():
		app.life_ui.close_all_panels()
		app.player.set_ui_input_blocked(false)
		app.player.set_mouse_capture(true)
	var t0 := Time.get_ticks_msec()
	if sprint: _key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var ok := false
	while Time.get_ticks_msec() - t0 < int(max_secs * 1000.0):
		var p := player.global_position
		if Vector2(target.x - p.x, target.z - p.z).length() <= tol:
			ok = true
			break
		await _aim(player, cam, Vector3(target.x, cam.global_position.y, target.z), 2)
		await physics_frame
	_key(KEY_W, false)
	if sprint: _key(KEY_SHIFT, false)
	await physics_frame
	return ok

func _hold(code: Key, secs: float) -> void:
	_key(code, true)
	if app.life_ui != null and app.life_ui.any_panel_open():
		app.life_ui.close_all_panels()
		app.player.set_ui_input_blocked(false)
		app.player.set_mouse_capture(true)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await physics_frame
	_key(code, false)
	await physics_frame

func _snap(name: String) -> void:
	for _i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("G20_1_SHOT " + name)

func _pct(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty(): return 0.0
	return sorted_arr[mini(sorted_arr.size() - 1, maxi(0, int(ceil(q * float(sorted_arr.size()))) - 1))]

func _ray_check(world3d: World3D, stream: Node, wx: float, wz: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var survey_y: float = stream.sample_world_height(wx, wz)
	var start_y := 2.0 if survey_y < 0.0 else 40.0
	var mask := 1 if survey_y < 0.0 else 3
	var q := PhysicsRayQueryParameters3D.create(Vector3(wx, start_y, wz), Vector3(wx, -60.0, wz), mask)
	q.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(q)
	var ray_y := -999.0 if hit.is_empty() else float(hit["position"].y)
	return {
		"wx": wx, "wz": wz, "hit": not hit.is_empty(),
		"rayY": snappedf(ray_y, 0.0001), "surveyY": snappedf(survey_y, 0.0001),
		"deltaM": snappedf(absf(ray_y - survey_y), 0.0001) if not hit.is_empty() else -1.0
	}

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 12: await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 4: await process_frame

	var rw: Node3D = app.worlds.reef_water
	var stream: Node = rw.g20_stream
	var player: CharacterBody3D = app.player
	var cam: Camera3D = player.camera

	if verify_mode == "rain-cottage":
		await _tap(KEY_F9)
		for _i in 10: await process_frame
		player.benchmark_override = true
		player.global_position = COTTAGE_EYE - Vector3(0.0, player.head.position.y, 0.0)
		var dir := (COTTAGE_LOOK - COTTAGE_EYE).normalized()
		player.rotation.y = atan2(-dir.x, -dir.z)
		player.head.rotation.x = asin(clampf(dir.y, -0.92, 0.92))
		# Match qa_g17_cottage 4.0s settle (NO 12s extra wait!) to verify startup pacing eliminates 315ms spike
		var t_settle := Time.get_ticks_usec()
		while Time.get_ticks_usec() - t_settle < 4000000:
			await process_frame
		var samples: Array[float] = []
		var dc_sum := 0.0
		var t0 := Time.get_ticks_usec()
		var prev := t0
		while Time.get_ticks_usec() - t0 < 10000000:
			await process_frame
			var now := Time.get_ticks_usec()
			samples.append(float(now - prev) / 1000.0)
			prev = now
			dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var sorted := samples.duplicate()
		sorted.sort()
		var tot := 0.0
		for ms in samples: tot += ms / 1000.0
		# Also pose cleanly in the living room facing the sea picture window + owned table lamp (clear of indoor plants!)
		var win_eye := Vector3(-5.2, 4.15, -2.0)
		player.global_position = win_eye - Vector3(0.0, player.head.position.y, 0.0)
		var win_dir := (Vector3(8.0, 2.3, -1.6) - win_eye).normalized()
		player.rotation.y = atan2(-win_dir.x, -win_dir.z)
		player.head.rotation.x = asin(clampf(win_dir.y, -0.92, 0.92))
		await _snap("05_cottage_rain_night_window")
		var rep := {
			"mode": "dev_short_rain_cottage_10s",
			"seconds": snappedf(tot, 0.003),
			"samples": samples.size(),
			"fps": snappedf(float(samples.size()) / maxf(tot, 0.001), 0.02),
			"p95_ms": snappedf(_pct(sorted, 0.95), 0.003),
			"p99_ms": snappedf(_pct(sorted, 0.99), 0.003),
			"max_ms": snappedf(sorted[sorted.size() - 1] if not sorted.is_empty() else 0.0, 0.003),
			"avg_draw_calls": snappedf(dc_sum / maxf(1.0, float(samples.size())), 0.1),
			"stream": {
				"active": stream.active.size(),
				"visible": stream.visible_tiles_count,
				"coastal": stream.coastal_tiles_count,
				"open_sea": stream.open_sea_tiles_count,
				"pending": stream.pending.size(),
				"above_water_far": stream._above_water_far,
				"dry_inland": stream._dry_inland
			}
		}
		var f := FileAccess.open(out_dir.path_join("dev_rain_cottage.json"), FileAccess.WRITE)
		f.store_string(JSON.stringify(rep, "\t"))
		f.close()
		print("G20_1_DEV_RAIN " + JSON.stringify(rep))
		quit()
		return

	# Mode: coast-and-sea (real walk out door -> north Pelican Point seam -> shallow reef seam -> SW -> open-sea 10s swimming)
	player.set_mouse_capture(true)
	# Real walk out of Cottage front door
	await _move_xz(player, cam, Vector3(-6.49, 2.68, -1.15), 0.35, 8.0, false)
	if not app.worlds.is_front_door_open():
		await _aim(player, cam, Vector3(-6.48, 3.68, -0.02), 10)
		await _tap(KEY_E)
		for _i in 6: await physics_frame
	await _move_xz(player, cam, Vector3(-6.52, 2.68, 2.6), 0.35, 8.0, false)
	await _move_xz(player, cam, Vector3(-6.61, 2.40, 4.05), 0.45, 8.0, false)
	await _move_xz(player, cam, Vector3(-4.0, 1.80, 6.5), 0.65, 8.0, false)
	await _move_xz(player, cam, Vector3(2.7, 0.40, 10.1), 0.65, 8.0, false)
	await _move_xz(player, cam, Vector3(13.5, 0.0, 10.0), 1.2, 8.0, true)

	# 1. North off-angle Pelican Point seam check (exact QA camera angle!)
	await _move_xz(player, cam, Vector3(36.0, 0.0, -24.0), 3.0, 16.0, true)
	await _aim(player, cam, Vector3(12.0, 3.5, -36.0), 16)
	await _snap("01_north_pelican_seam_fixed")

	# 2. Shallow reef underwater lookback at W.x=21.93 seam & Town
	await _move_xz(player, cam, Vector3(36.0, 0.0, 10.0), 2.5, 14.0, true)
	await _hold(KEY_CTRL, 2.0)
	await _aim(player, cam, Vector3(14.0, 0.5, 10.0), 16)
	await _snap("02_shallow_seam_lookback")

	# 3. SW failed-angle underwater natural slope
	await _hold(KEY_SPACE, 2.2)
	await _move_xz(player, cam, Vector3(36.0, 0.0, 42.0), 2.5, 14.0, true)
	await _hold(KEY_CTRL, 2.2)
	await _aim(player, cam, Vector3(14.0, 0.2, 34.0), 16)
	await _snap("03_sw_underwater_natural")

	# 4. Open-sea tier boundary view + 10s cross-zone streaming dev perf check (true 1-sample-per-frame!)
	await _hold(KEY_SPACE, 2.4)
	await _move_xz(player, cam, Vector3(76.0, 0.0, 10.0), 3.0, 18.0, true)
	var t_settle2 := Time.get_ticks_msec()
	while (stream._job >= 0 or not stream.pending.is_empty()) and Time.get_ticks_msec() - t_settle2 < 8000:
		await process_frame

	await _aim(player, cam, Vector3(260.0, -3.0, 10.0), 14)
	var loads_before: int = stream.loads
	var samples_sea: Array[float] = []
	var dc_sea := 0.0
	var t0_sea := Time.get_ticks_usec()
	var prev_sea := t0_sea
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	while Time.get_ticks_usec() - t0_sea < 10000000:
		if app.life_ui != null and app.life_ui.any_panel_open():
			app.life_ui.close_all_panels()
			player.set_ui_input_blocked(false)
			player.set_mouse_capture(true)
		await process_frame
		var now := Time.get_ticks_usec()
		samples_sea.append(float(now - prev_sea) / 1000.0)
		prev_sea = now
		dc_sea += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	var loads_10s: int = stream.loads - loads_before
	await _hold(KEY_CTRL, 2.5)
	await _aim(player, cam, Vector3(135.0, -18.0, 10.0), 12)
	await _snap("04_open_sea_tier_transition")

	var sorted_sea := samples_sea.duplicate()
	sorted_sea.sort()
	var tot_sea := 0.0
	for ms in samples_sea: tot_sea += ms / 1000.0
	var checks := [
		_ray_check(player.get_world_3d(), stream, 21.93, 10.0),
		_ray_check(player.get_world_3d(), stream, 36.0, -24.0),
		_ray_check(player.get_world_3d(), stream, 36.0, 42.0),
		_ray_check(player.get_world_3d(), stream, player.global_position.x, player.global_position.z)
	]
	var rep := {
		"mode": "dev_short_coast_and_sea_10s",
		"perf_10s_cross_zone": {
			"seconds": snappedf(tot_sea, 0.003),
			"samples": samples_sea.size(),
			"fps": snappedf(float(samples_sea.size()) / maxf(tot_sea, 0.001), 0.02),
			"p95_ms": snappedf(_pct(sorted_sea, 0.95), 0.003),
			"p99_ms": snappedf(_pct(sorted_sea, 0.99), 0.003),
			"max_ms": snappedf(sorted_sea[sorted_sea.size() - 1] if not sorted_sea.is_empty() else 0.0, 0.003),
			"avg_draw_calls": snappedf(dc_sea / maxf(1.0, float(samples_sea.size())), 0.1),
			"loads_during_10s": loads_10s
		},
		"stream": {
			"active": stream.active.size(),
			"visible": stream.visible_tiles_count,
			"coastal": stream.coastal_tiles_count,
			"open_sea": stream.open_sea_tiles_count,
			"pending": stream.pending.size(),
			"loads": stream.loads,
			"releases": stream.releases
		},
		"ray_checks": checks
	}
	var f2 := FileAccess.open(out_dir.path_join("dev_coast_sea.json"), FileAccess.WRITE)
	f2.store_string(JSON.stringify(rep, "\t"))
	f2.close()
	print("G20_1_DEV_SEA " + JSON.stringify(rep))
	quit()
