extends "../g23/qa_performance.gd"
## TE-G24-COAST-LIFE Independent QA formal 3x30s performance windows + affected town short observation.
## Modes:
##   make-rain-fixture : creates isolated rain-night cottage slot with player-owned lit ceramic table lamp + cat
##   coast-walk        : formal 30s near-shore real continuous walking (FPS >= 45, P95 <= 23.012 ms)
##   rain-cottage      : formal 30s rainy-night cottage with active cat & lit shadow-casting owned lamp (FPS >= 45, P95 <= 23.012 ms)
##   sunny-sailing     : formal 30s sunny continuous boat driving across chunks (FPS >= 45, P95 <= 33.3 ms)
##   town-short        : 18s affected Saltwind town district short observation (NOT a formal 30s gate)

const COAST_LOOP := [
	Vector2(-1.2, 8.8), Vector2(1.8, 10.2), Vector2(3.4, 12.2),
	Vector2(1.5, 9.8), Vector2(-1.4, 8.5), Vector2(-4.2, 6.4),
	Vector2(-5.95, 4.12), Vector2(-4.9, 4.1), Vector2(-0.5, 3.6),
	Vector2(1.9, 1.6), Vector2(3.05, -2.5), Vector2(3.55, -6.5),
	Vector2(4.85, -8.35), Vector2(5.18, -10.3), Vector2(5.18, -16.5),
	Vector2(5.18, -19.35), Vector2(5.0, -23.8),
	Vector2(5.18, -19.35), Vector2(5.18, -16.5), Vector2(5.18, -10.3),
	Vector2(4.85, -8.35), Vector2(3.55, -6.5), Vector2(3.05, -2.5),
	Vector2(1.9, 1.6), Vector2(-0.5, 3.6), Vector2(-4.9, 4.1),
]

var coast_idx := 0

func _run() -> void:
	if qa_mode == "make-rain-fixture":
		await _make_rain_fixture()
		return
	if qa_mode == "coast-walk":
		await _run_coast_walk()
		return
	if qa_mode == "town-short":
		await _run_town_short()
		return
	await super._run()


func _context(stream: Node) -> Dictionary:
	var result := super._context(stream)
	var cl = app.worlds.coast_life
	result["g24Enabled"] = app.worlds.g24_coast_life_enabled
	result["g24"] = cl.get_status() if cl != null else null
	return result


func _make_rain_fixture() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	await _pause(1.2)
	app._dismiss_intro("skipped")
	await _pause(0.5)
	# Grant and place player-owned ceramic table lamp on cottage table (exact G05/G22/G23 contract)
	if app.inventory.get_count("lamp_table_ceramic") == 0:
		app.inventory.add_item("lamp_table_ceramic", 1)
	app.place_owned_item_at_ray("lamp_table_ceramic", Vector3(-5.15, 4.13, -1.75), Vector3(0, -1, 0))
	await _pause(0.4)
	# Toggle weather to night rainstorm (day -> overcast -> night)
	await _tap(KEY_R)
	await _pause(0.3)
	await _tap(KEY_R)
	await _pause(0.6)
	var saved: Dictionary = app.save_session_state(app.session_path)
	var lamp_ok := false
	for e in app.luminaires.entries:
		if e.get("ownedByPlayer", false) and e.get("catalogItemId") == "lamp_table_ceramic":
			var lt: Light3D = e.primaryLight
			lamp_ok = e.enabled and lt.is_visible_in_tree() and lt.shadow_enabled and lt.light_energy > 0.0
	print("G24_RAIN_FIXTURE ok=", saved.get("saved", false) and lamp_ok and app.lighting.current_weather == "night", " weather=", app.lighting.current_weather, " lampOk=", lamp_ok)
	if app.worlds.coast_life != null:
		app.worlds.coast_life.stop_for_exit()
	await app.request_game_exit()


func _run_coast_walk() -> void:
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	boat = app.worlds.town.boat
	await _pause(1.5)
	app._dismiss_intro("skipped")
	app.life_ui.close_all_panels()
	await _capture_mouse()

	# Walk out of cottage front door down to cove start point before the 30s window
	if not app.worlds.is_front_door_open():
		await _move_toward_xz(pilot, cam, Vector3(-6.51, 2.68, -1.15), 0.35, 8.0, true)
		await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
		await _tap(KEY_E)
		await _pause(0.3)
	for wp: Vector3 in [Vector3(-6.51, 2.68, 1.55), Vector3(-6.55, 2.42, 4.15), Vector3(-4.2, 1.95, 6.4)]:
		await _move_toward_xz(pilot, cam, wp, 0.50, 8.0, true)
	coast_idx = 0
	await _aim_player_toward(pilot, cam, Vector3(COAST_LOOP[0].x, cam.global_position.y, COAST_LOOP[0].y), 24)

	# Pre-window BufferProbe (disconnected before window starts)
	var probe := BufferProbe.new()
	var compositor := Compositor.new()
	compositor.compositor_effects = [probe]
	cam.compositor = compositor
	for i in 3:
		await RenderingServer.frame_post_draw
	var render := probe.read()
	cam.compositor = null
	render.merge({
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"device": RenderingServer.get_video_adapter_name(),
		"engine": Engine.get_version_info().string,
		"weather": app.lighting.current_weather,
		"quality": app.lighting.quality_tier,
		"g12A": app.worlds.space_budget.active,
		"scale": root.scaling_3d_scale,
		"sdfgi": app.lighting.env_res.sdfgi_enabled,
		"sunShadow": app.lighting.sun_light.shadow_enabled,
		"g24CoastLife": app.worlds.g24_coast_life_enabled,
	})
	await _pause(2.0)

	var stream: Node = app.worlds.reef_water.g20_stream
	var before := _context(stream)
	var draw_start := Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	var last := start
	var next_sample := start + 1000000
	var origin := Vector2(pilot.global_position.x, pilot.global_position.z)
	var previous := origin
	var course := []
	var distance := 0.0
	var least_m_per_second := INF
	var unfocused := 0
	var steering_due := 0
	_key(KEY_W, true)
	while last - start < WINDOW_US:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - last) / 1000.0)
		last = now
		unfocused += int(app.life_ui.any_panel_open() or not root.has_focus())
		var point := Vector2(pilot.global_position.x, pilot.global_position.z)
		if point.distance_to(COAST_LOOP[coast_idx]) < 0.72:
			coast_idx = (coast_idx + 1) % COAST_LOOP.size()
		if now >= steering_due:
			var target: Vector2 = COAST_LOOP[coast_idx]
			_aim_player_toward(pilot, cam, Vector3(target.x, cam.global_position.y, target.y), 1)
			steering_due = now + 32000
		if now >= next_sample:
			var step_m := point.distance_to(previous)
			distance += step_m
			least_m_per_second = minf(least_m_per_second, step_m)
			course.append({
				"seconds": float(now - start) / 1000000.0,
				"position": [snappedf(point.x, 0.01), snappedf(point.y, 0.01)],
				"nextCorner": coast_idx,
				"tile": [stream.center.x, stream.center.y],
				"movedM": snappedf(step_m, 0.02),
			})
			next_sample += 1000000
			previous = point
	var drawn := Engine.get_frames_drawn() - draw_start
	_key(KEY_W, false)
	var after := _context(stream)
	var seconds := float(last - start) / 1000000.0
	var fps := float(drawn) / seconds
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var p95 := _percentile(sorted, 0.95)
	var render_ok: bool = render.renderer == "forward_plus" and render.driver == "metal"
	render_ok = render_ok and render.internal == "(1478, 831)" and render.output == "(1920, 1080)"
	render_ok = render_ok and render.g12A and render.sdfgi and render.sunShadow and render.g24CoastLife
	render_ok = render_ok and render.quality == "medium" and is_equal_approx(render.scale, 0.77)
	var scene_ok: bool = before.g24Enabled and after.g24Enabled and render.weather == "day"
	scene_ok = scene_ok and before.g24.seabirdsVisible == 5 and after.g24.seabirdsVisible == 5
	scene_ok = scene_ok and distance >= 45.0 and least_m_per_second >= 0.5
	var ok := render_ok and scene_ok and unfocused == 0 and fps >= 45.0 and p95 <= 23.012
	_write_json("formal.json", {
		"pass": ok, "case": "coast-walk", "renderValid": render_ok, "sceneValid": scene_ok,
		"render": render, "seconds": seconds, "drawnFrames": drawn, "frameCount": frame_ms.size(),
		"fps": fps, "p95Ms": p95, "p99Ms": _percentile(sorted, 0.99), "maxMs": sorted.back(),
		"course": course, "displacementM": origin.distance_to(previous), "sampledPathM": distance,
		"paceMinMPerSecond": least_m_per_second, "before": before, "after": after,
		"menuOrUnfocusedFrames": unfocused,
		"inputs": "Godot InputEventKey W plus shared damped relative mouse along natural coastline.",
	})
	_write_json("frames.json", {"framesMs": frame_ms})
	print("G24_FORMAL coast-walk ", JSON.stringify({"pass": ok, "fps": fps, "p95Ms": p95, "seconds": seconds, "sampledPathM": distance}))
	if app.worlds.coast_life != null:
		app.worlds.coast_life.stop_for_exit()
	await app.request_game_exit()


func _run_town_short() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	await _pause(1.2)
	app._dismiss_intro("skipped")
	app.life_ui.close_all_panels()
	await _capture_mouse()
	# Place at Saltwind street start for affected-district short observation (~18s)
	var sy: float = app.worlds.sample_bed_height(-30.0, -187.0)
	pilot.global_position = Vector3(-30.0, sy + 0.15, -187.0)
	pilot.velocity = Vector3.ZERO
	await _pause(2.0)
	next_corner = 0
	await _aim_at_corner(24)

	var stream: Node = app.worlds.reef_water.g20_stream
	var before := _context(stream)
	var draw_start := Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	var last := start
	var steering_due := 0
	var short_us := 18000000
	_key(KEY_W, true)
	while last - start < short_us:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - last) / 1000.0)
		last = now
		var point := Vector2(pilot.global_position.x, pilot.global_position.z)
		if point.distance_to(STREETS[next_corner]) < 0.65 and next_corner < STREETS.size() - 1:
			next_corner += 1
		if now >= steering_due:
			_aim_at_corner(1)
			steering_due = now + 32000
	var drawn := Engine.get_frames_drawn() - draw_start
	_key(KEY_W, false)
	var after := _context(stream)
	var seconds := float(last - start) / 1000000.0
	var fps := float(drawn) / seconds
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var p95 := _percentile(sorted, 0.95)
	_write_json("formal.json", {
		"purpose": "affected-town-short-observation (not a formal 30s gate)",
		"case": "town-short",
		"seconds": seconds, "drawnFrames": drawn, "frameCount": frame_ms.size(),
		"fps": fps, "p95Ms": p95, "p99Ms": _percentile(sorted, 0.99), "maxMs": sorted.back(),
		"before": before, "after": after,
	})
	_write_json("frames.json", {"framesMs": frame_ms})
	print("G24_TOWN_SHORT ", JSON.stringify({"fps": fps, "p95Ms": p95, "seconds": seconds, "g24BudgetActive": after.g24.budgetActive}))
	if app.worlds.coast_life != null:
		app.worlds.coast_life.stop_for_exit()
	await app.request_game_exit()
