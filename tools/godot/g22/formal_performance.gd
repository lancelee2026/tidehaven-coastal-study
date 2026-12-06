extends "route.gd"
## Two 30-second native performance windows. Render probes and captures are outside the window.

const COTTAGE_EYE := Vector3(-3.49, 4.27, -1.52)
const COTTAGE_LOOK := Vector3(-6.25, 3.80, -5.50)
const WINDOW_US := 30000000

func _run() -> void:
	if qa_mode != "rain-cottage":
		await super._run()
		return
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
	await _tap(KEY_F9)
	# Match the frozen G21 night comparison camera using a pre-window QA pose.
	pilot.place_at_look(COTTAGE_EYE, COTTAGE_LOOK, pilot.eye_height)
	pilot.velocity = Vector3.ZERO
	await _pause(4.0)
	await _measure(false)

func _snap(_name: String) -> void:
	pass

func _offshore() -> void:
	if not await _sail_to(Vector2(29.4, -23.8), 0.5) or not await _align(0.59, 10.0):
		_finish(false)
		return
	await _measure(true)

func _measure(sailing: bool) -> void:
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
		"weather": app.lighting.current_weather, "quality": app.lighting.quality_tier,
		"g12A": app.worlds.space_budget.active, "scale": root.scaling_3d_scale,
		"sdfgi": app.lighting.env_res.sdfgi_enabled, "sunShadow": app.lighting.sun_light.shadow_enabled,
		"candidate": app.worlds.g22_boating_enabled,
	})
	await _pause(2.0)
	if sailing:
		_key(KEY_W, true)
		await _pause(1.35)
	var stream: Node = app.worlds.reef_water.g20_stream
	var before := _context(stream)
	var draw_start := Engine.get_frames_drawn()
	var origin: Vector3 = boat.anchor if sailing else pilot.global_position
	var started := Time.get_ticks_usec()
	var latest := started
	var next_position := started + 1000000
	var course: Array[Dictionary] = []
	var panel_or_focus_frames := 0
	var minimum_speed := float(boat.speed)
	var distances := []
	var position := origin
	while latest - started < WINDOW_US:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - latest) / 1000.0)
		latest = now
		panel_or_focus_frames += int(app.life_ui.any_panel_open() or not root.has_focus())
		if sailing:
			minimum_speed = minf(minimum_speed, boat.speed)
		if now >= next_position or now - started >= WINDOW_US:
			var point: Vector3 = boat.anchor if sailing else pilot.global_position
			distances.append(Vector2(point.x - position.x, point.z - position.z).length())
			course.append({"seconds": float(now - started) / 1000000.0, "position": [point.x, point.z],
				"tile": [stream.center.x, stream.center.y], "speed": boat.speed, "notice": boat.notice})
			position = point
			next_position += 1000000
	var draws := Engine.get_frames_drawn() - draw_start
	var end_position: Vector3 = boat.anchor if sailing else pilot.global_position
	if sailing:
		_key(KEY_W, false)
	var after := _context(stream)
	var elapsed := float(latest - started) / 1000000.0
	var fps := float(draws) / elapsed
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var p95 := _percentile(sorted, 0.95)
	var displacement := Vector2(end_position.x - origin.x, end_position.z - origin.z).length()
	var context_ok: bool = render.get("renderer") == "forward_plus" and render.get("driver") == "metal"
	context_ok = context_ok and render.get("internal") == "(1478, 831)" and render.get("output") == "(1920, 1080)"
	context_ok = context_ok and render.g12A and render.candidate and render.sdfgi and render.sunShadow
	context_ok = context_ok and render.quality == "medium" and is_equal_approx(render.scale, 0.77)
	var setup_ok: bool
	if sailing:
		setup_ok = render.weather == "day" and displacement > 85.0 and minimum_speed > 1.0
		setup_ok = setup_ok and after.center != before.center and after.loads > before.loads and after.releases > before.releases
	else:
		setup_ok = render.weather == "night" and displacement < 0.01 and not before.lamp.is_empty()
		setup_ok = setup_ok and before.lamp.enabled and before.lamp.visible and before.lamp.shadow and before.lamp.energy > 0.0
		setup_ok = setup_ok and before.lamp == after.lamp and after.hasCat and before.room == "cottage"
	var p95_limit := 33.3 if sailing else 23.012
	var passed: bool = context_ok and setup_ok and panel_or_focus_frames == 0 and fps >= 45.0 and p95 <= p95_limit
	var report := {"pass": passed, "renderValid": context_ok, "sceneValid": setup_ok, "render": render,
		"case": "sunny-sailing" if sailing else "rain-cottage", "seconds": elapsed,
		"frameCount": frame_ms.size(), "drawnFrames": draws, "fps": fps, "p95Ms": p95,
		"p99Ms": _percentile(sorted, 0.99), "maxMs": sorted.back(),
		"displacementM": displacement, "minDriveSpeed": minimum_speed, "course": course,
		"minIntervalDisplacementM": distances.min(), "before": before, "after": after,
		"menuOrUnfocusedFrames": panel_or_focus_frames,
		"inputs": "Godot InputEventKey (W held throughout)" if sailing else "isolated F9 fixture, fixed comparison camera"}
	_write_json("formal.json", report)
	_write_json("frames.json", {"framesMs": frame_ms})
	print("G22_FORMAL ", JSON.stringify({"pass": passed, "fps": fps, "p95Ms": p95, "seconds": elapsed, "displacementM": displacement}))
	if not sailing:
		await super._snap("rain-cottage")
	await app.request_game_exit()

func _context(stream: Node) -> Dictionary:
	var result := _prod_snapshot(stream, stream.center)
	var lamp := {}
	for entry in app.luminaires.entries:
		if not entry.get("ownedByPlayer", false) or entry.get("catalogItemId") != "lamp_table_ceramic":
			continue
		var light: Light3D = entry.primaryLight
		lamp = {"enabled": entry.enabled, "visible": light.is_visible_in_tree(),
			"shadow": light.shadow_enabled, "energy": light.light_energy}
		break
	var cat: Node = app.cat_companion
	result.merge({"hasCat": is_instance_valid(cat), "catActivity": cat.state if cat != null else null,
		"catDistanceM": cat.stats.distanceWalkedM if cat != null else null, "lamp": lamp,
		"room": app.worlds.town.building_at(pilot.global_position),
		"g21": stream.get_g21_life_stats()})
	return result
