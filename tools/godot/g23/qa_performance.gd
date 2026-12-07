extends "../g22/formal_performance.gd"
## Extend the frozen render probe and timing method for the G23 street window.

const STREETS := [Vector2(-30,-178), Vector2(-22,-178), Vector2(-14,-178),
	Vector2(-14,-166), Vector2(-17,-159), Vector2(-24,-156), Vector2(-30,-156),
	Vector2(-30,-165), Vector2(-30,-178), Vector2(-30,-187), Vector2(-30,-198)]

var next_corner := 0

func _run() -> void:
	if qa_mode != "street-walk":
		await super._run()
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	boat = app.worlds.town.boat
	await _pause(1.0)
	app._dismiss_intro("skipped")
	await _capture_mouse()
	await _tap(KEY_F9)
	await _pause(1.0)
	var town: Node = app.worlds.town
	var reached: bool = town.building_at(pilot.global_position) == "saltwind_tide_hall"
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var expected: Vector3 = town.vector(saved.player.pos)
	_write_json("f9-restore.json", {"sameInterior":reached,
		"savedLayout":saved.get("townLayout"),"position":str(pilot.global_position),
		"savedPosition":saved.player.pos,"positionErrorM":expected.distance_to(pilot.global_position),
		"residents":app.residents.actors.keys(),"relationships":app.residents.relationships,
		"cat":is_instance_valid(app.cat_companion),"boat":boat.snapshot()})
	var departure: Array = [Vector2(-26.9,-187), Vector2(-30,-187)]
	if app.worlds.g23_r01_enabled and saved.get("townLayout") == "g23-r01-v1":
		reached = Vector2(pilot.global_position.x,pilot.global_position.z).distance_to(Vector2(-30,-187)) < 1.0
		departure.clear()
	for at: Vector2 in departure:
		if reached:
			reached = await _move_toward_xz(pilot, cam, Vector3(at.x, 0, at.y), 0.30, 8.0, false)
	if not reached:
		_write_json("formal.json", {"pass":false,"case":"street-walk","windowTaken":false,
			"position":str(pilot.global_position),"reason":"Could not walk from the F9 tide hall slot to the street."})
		await app.request_game_exit()
		return
	await _aim_at_corner(26)
	await _street_window()

func _context(stream: Node) -> Dictionary:
	var result := super._context(stream)
	result["g23"] = app.worlds.g23_town_enabled
	result["r01"] = app.worlds.g23_r01_enabled
	result["boatRiding"] = pilot.boat_riding
	return result

func _aim_at_corner(iterations: int) -> void:
	var at: Vector2 = STREETS[next_corner]
	await _aim_player_toward(pilot, cam, Vector3(at.x, cam.global_position.y, at.y), iterations)

func _street_window() -> void:
	var probe := BufferProbe.new()
	var compositor := Compositor.new()
	compositor.compositor_effects = [probe]
	cam.compositor = compositor
	for i in 3:
		await RenderingServer.frame_post_draw
	var render := probe.read()
	cam.compositor = null
	render.merge({"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"device":RenderingServer.get_video_adapter_name(), "engine":Engine.get_version_info().string,
		"weather":app.lighting.current_weather,"quality":app.lighting.quality_tier,
		"g12A":app.worlds.space_budget.active, "scale":root.scaling_3d_scale,
		"sdfgi":app.lighting.env_res.sdfgi_enabled, "sunShadow":app.lighting.sun_light.shadow_enabled})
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
		if point.distance_to(STREETS[next_corner]) < 0.58 and next_corner < STREETS.size() - 1:
			next_corner += 1
		if now >= steering_due:
			_aim_at_corner(1)
			steering_due = now + 32000
		if now >= next_sample:
			var step_m := point.distance_to(previous)
			distance += step_m
			least_m_per_second = minf(least_m_per_second, step_m)
			course.append({"seconds":float(now - start) / 1000000.0, "position":[point.x,point.y],
				"nextCorner":next_corner, "tile":[stream.center.x,stream.center.y], "movedM":step_m})
			next_sample += 1000000
			previous = point
	var drawn := Engine.get_frames_drawn() - draw_start
	_key(KEY_W, false)
	var after := _context(stream)
	var seconds := float(last - start) / 1000000.0
	var fps := drawn / seconds
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var p95 := _percentile(sorted, 0.95)
	var render_ok: bool = render.renderer == "forward_plus" and render.driver == "metal"
	render_ok = render_ok and render.internal == "(1478, 831)" and render.output == "(1920, 1080)"
	render_ok = render_ok and render.g12A and render.sdfgi and render.sunShadow
	render_ok = render_ok and render.quality == "medium" and is_equal_approx(render.scale, 0.77)
	var scene_ok: bool = before.g23 and after.g23 and render.weather == "day"
	scene_ok = scene_ok and next_corner >= 6 and distance >= 62.0 and least_m_per_second >= 0.8
	var ok := render_ok and scene_ok and unfocused == 0 and fps >= 45.0 and p95 <= 23.012
	_write_json("formal.json", {"pass":ok, "case":"street-walk","renderValid":render_ok,"sceneValid":scene_ok,
		"render":render,"seconds":seconds,"drawnFrames":drawn,"frameCount":frame_ms.size(),"fps":fps,
		"p95Ms":p95,"p99Ms":_percentile(sorted,0.99),"maxMs":sorted.back(), "course":course,
		"displacementM":origin.distance_to(previous), "sampledPathM":distance,"paceMinMPerSecond":least_m_per_second,
		"before":before,"after":after,"menuOrUnfocusedFrames":unfocused,
		"inputs":"Godot InputEventKey W plus shared damped relative mouse. F9 before window."})
	_write_json("frames.json", {"framesMs":frame_ms})
	await _capture_after_window("qa-street-performance")
	await app.request_game_exit()

func _capture_after_window(name: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
