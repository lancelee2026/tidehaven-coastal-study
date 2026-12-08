extends "../g24/qa_performance.gd"
## SEA-01-C · Formal 3x30s Cumulative Performance Windows under FULL G12..G28 Stack.
## Modes:
##   make-rain-fixture : creates isolated rain-night cottage slot with player-owned lit ceramic table lamp + cat
##   reef-dive         : formal 30s shallow reef full G25+G26 ecology + active G27 scuba bubbles + continuous swim (FPS >= 45, P95 <= 23.012 ms)
##   sunny-sailing     : inherited G22/G23/G24 formal 30s sunny continuous boat driving across chunks (FPS >= 45, P95 <= 33.3 ms)
##   rain-cottage      : inherited G23/G24 formal 30s rainy-night cottage with active cat & lit shadow-casting owned lamp (FPS >= 45, P95 <= 23.012 ms)

const REEF_SWIM_LOOP := [
	Vector3(34.5, -3.2, 6.2),
	Vector3(41.5, -3.6, 8.2),
	Vector3(46.0, -4.4, 13.5),
	Vector3(41.5, -3.8, 16.5),
	Vector3(35.0, -3.0, 12.8),
	Vector3(31.5, -2.6, 8.8),
]

var reef_wp_idx := 0

func _run() -> void:
	if qa_mode == "reef-dive":
		await _run_reef_dive()
		return
	await super._run()

func _context(stream: Node) -> Dictionary:
	var result := super._context(stream)
	var sl = app.worlds.sea_life
	var rh = app.worlds.reef_habitat
	var dg = app.worlds.dive_experience
	var wi = app.worlds.wreck_interior
	result["g25Enabled"] = app.worlds.g25_sea_life_enabled
	result["g26Enabled"] = app.worlds.g26_reef_habitat_enabled
	result["g27Enabled"] = app.worlds.g27_dive_experience_enabled
	result["g28Enabled"] = app.worlds.g28_wreck_interior_enabled
	result["g25"] = sl.get_status() if sl != null else null
	result["g26"] = rh.get_status() if rh != null else null
	result["g27"] = dg.get_status() if dg != null else null
	result["g28"] = wi.get_status() if wi != null else null
	return result

func _stop_all_candidates() -> void:
	if app != null and app.worlds != null:
		if app.worlds.wreck_interior != null: app.worlds.wreck_interior.stop_for_exit()
		if app.worlds.dive_experience != null: app.worlds.dive_experience.stop_for_exit()
		if app.worlds.reef_habitat != null: app.worlds.reef_habitat.stop_for_exit()
		if app.worlds.sea_life != null: app.worlds.sea_life.stop_for_exit()
		if app.worlds.coast_life != null: app.worlds.coast_life.stop_for_exit()

func _run_reef_dive() -> void:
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

	# Walk out of cottage into shallow reef and dive natively before starting the 30s window
	# Exact proven waypoints from SEA-01-A qa_ocean_loop.gd (zero sprint indoors so door opens cleanly!)
	var to_reef := [
		Vector3(-6.49, 0, -1.15), Vector3(-6.52, 0, 2.6), Vector3(-6.61, 0, 4.05),
		Vector3(-0.6, 0, 3.65), Vector3(3.2, 0, 5.8), Vector3(8.5, 0, 8.2),
		Vector3(14.5, 0, 9.5), Vector3(32.5, 0, 9.2),
	]
	for i in to_reef.size():
		if i == 1 and not app.worlds.is_front_door_open():
			await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 22)
			await _tap(KEY_E)
			await _pause(0.25)
		await _move_toward_xz(pilot, cam, to_reef[i], 0.55 if i < 6 else 1.1, 14.0, false)
	await _hold(KEY_CTRL, 1.5)
	# Enable G27 optional scuba mode (N) so breath-synchronized bubbles are genuinely active throughout the 30s window!
	if not app.audio_env.scuba_gear_mode:
		await _tap(KEY_N)
	await _pause(0.8)

	# Pre-window BufferProbe (disconnected cleanly before the 30s window begins!)
	var probe := BufferProbe.new()
	var compositor := Compositor.new()
	compositor.compositor_effects = [probe]
	cam.compositor = compositor
	for _i in 3:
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
		"g25SeaLife": app.worlds.g25_sea_life_enabled,
		"g26ReefHabitat": app.worlds.g26_reef_habitat_enabled,
		"g27DiveExperience": app.worlds.g27_dive_experience_enabled,
		"g28WreckInterior": app.worlds.g28_wreck_interior_enabled,
	})
	await _pause(1.2)

	var stream: Node = app.worlds.reef_water.g20_stream
	var before := _context(stream)
	var breaths_before := int(before.g27.get("breathsSynced", 0)) if before.g27 != null else 0
	var peak_bubbles := 0
	var draw_start := Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	var last := start
	var next_sample := start + 1000000
	var origin: Vector3 = pilot.global_position
	var previous: Vector3 = origin
	var course := []
	var distance := 0.0
	var unfocused := 0
	var steering_due := 0
	reef_wp_idx = 0

	_key(KEY_W, true)
	while last - start < WINDOW_US:
		await process_frame
		var now := Time.get_ticks_usec()
		frame_ms.append(float(now - last) / 1000.0)
		last = now
		unfocused += int(app.life_ui.any_panel_open() or not root.has_focus())
		var p: Vector3 = pilot.global_position
		var target: Vector3 = REEF_SWIM_LOOP[reef_wp_idx]
		if Vector2(p.x - target.x, p.z - target.z).length() < 1.35:
			reef_wp_idx = (reef_wp_idx + 1) % REEF_SWIM_LOOP.size()
			target = REEF_SWIM_LOOP[reef_wp_idx]
		if now >= steering_due:
			var eye: Vector3 = cam.global_position
			var dir: Vector3 = (target + Vector3(0, 0.4, 0) - eye).normalized()
			pilot.rotation.y = atan2(-dir.x, -dir.z)
			pilot.pitch_rad = clampf(asin(clampf(dir.y, -0.85, 0.85)), -0.85, 0.85)
			pilot.head.rotation.x = pilot.pitch_rad
			_key(KEY_CTRL, target.y - p.y < -0.35)
			_key(KEY_SPACE, target.y - p.y > 0.35)
			steering_due = now + 48000
		if now >= next_sample:
			var step_m := p.distance_to(previous)
			distance += step_m
			var dg = app.worlds.dive_experience
			var ab := int(dg.last_active_bubbles) if dg != null else 0
			peak_bubbles = maxi(peak_bubbles, ab)
			course.append({
				"seconds": snappedf(float(now - start) / 1000000.0, 0.02),
				"position": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
				"movedM": snappedf(step_m, 0.02),
				"activeBubbles": ab,
			})
			next_sample += 1000000
			previous = p
	var drawn := Engine.get_frames_drawn() - draw_start
	_key(KEY_W, false)
	_key(KEY_CTRL, false)
	_key(KEY_SPACE, false)

	var after := _context(stream)
	var breaths_after := int(after.g27.get("breathsSynced", 0)) if after.g27 != null else 0
	var seconds := float(last - start) / 1000000.0
	var fps := float(drawn) / seconds
	var sorted := frame_ms.duplicate()
	sorted.sort()
	var p95 := _percentile(sorted, 0.95)

	var render_ok: bool = render.renderer == "forward_plus" and render.driver == "metal"
	render_ok = render_ok and render.internal == "(1478, 831)" and render.output == "(1920, 1080)"
	render_ok = render_ok and render.g12A and render.sdfgi and render.sunShadow
	render_ok = render_ok and render.g25SeaLife and render.g26ReefHabitat and render.g27DiveExperience and render.g28WreckInterior
	render_ok = render_ok and render.quality == "medium" and is_equal_approx(render.scale, 0.77)

	var scene_ok: bool = (
		before.g25 != null and before.g25.budgetActive and after.g25.budgetActive
		and before.g26 != null and before.g26.budgetActive and after.g26.budgetActive
		and (breaths_after - breaths_before) >= 2
		and distance >= 30.0
	)
	var ok := render_ok and scene_ok and unfocused == 0 and fps >= 45.0 and p95 <= 23.012
	_write_json("formal.json", {
		"pass": ok, "case": "reef-dive", "stage": "SEA-01", "renderValid": render_ok, "sceneValid": scene_ok,
		"render": render, "seconds": seconds, "drawnFrames": drawn, "frameCount": frame_ms.size(),
		"fps": fps, "p95Ms": p95, "p99Ms": _percentile(sorted, 0.99), "maxMs": sorted.back(),
		"sampledPathM": snappedf(distance, 0.1),
		"breathsSyncedDelta": breaths_after - breaths_before,
		"peakActiveBubblesSampled": peak_bubbles,
		"course": course, "before": before, "after": after,
		"menuOrUnfocusedFrames": unfocused,
		"inputs": "Real continuous underwater swimming across G25+G26 shallow reef zones with active G27 scuba breath bubbles.",
	})
	_write_json("frames.json", {"framesMs": frame_ms})
	print("SEA01_FORMAL reef-dive ", JSON.stringify({"pass": ok, "fps": snappedf(fps, 0.02), "p95Ms": snappedf(p95, 0.03), "seconds": snappedf(seconds, 0.02), "sampledPathM": snappedf(distance, 0.1), "breathsDelta": breaths_after - breaths_before, "peakBubbles": peak_bubbles}))
	_stop_all_candidates()
	await app.request_game_exit()
