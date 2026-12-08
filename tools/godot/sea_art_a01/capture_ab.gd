extends SceneTree

## SEA-ART-A01 · Fixed-Pose Real player.camera A/B Visual Capture Tool.
## Uses ONLY the real running player.camera (with live WorldEnvironment & underwater_env) at identical
## world coordinates, orientation, FOV, weather, quality tier (medium), and FSR2 (0.77) for strict
## BEFORE (G28) vs AFTER (--sea-art-a01) visual comparisons.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _save_shot(main_scn: Node3D, path: String) -> bool:
	var was_hud := false
	if main_scn.hud_layer != null:
		was_hud = main_scn.hud_layer.visible
		main_scn.hud_layer.visible = false
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = false
	for _i in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if main_scn.hud_layer != null:
		main_scn.hud_layer.visible = was_hud
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = true
	if img == null:
		return false
	return img.save_jpg(path, 0.90) == OK

func _set_player_camera_pose(main_scn: Node3D, eye_pos: Vector3, look_target: Vector3, submerged: bool) -> void:
	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream
	p.water_mode = p.WaterMode.SUBMERGED if submerged else p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	p.velocity = Vector3.ZERO
	var head_h: float = 0.66 if submerged else float(p.DEFAULT_EYE_HEIGHT)
	p.head.position = Vector3(0.0, head_h, 0.0)
	p.global_position = Vector3(eye_pos.x, eye_pos.y - head_h, eye_pos.z)
	var d: Vector3 = (look_target - eye_pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	p.camera.position = Vector3.ZERO
	p.camera.rotation = Vector3.ZERO
	for _i in 35:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break
	# Let auto-exposure, underwater_env, caustics & ecology settle cleanly (~1.0 s)
	for _i in 35:
		await process_frame

func _run() -> void:
	var tag := _arg_val("--a01-tag=", "before")
	var out_dir := _arg_val("--a01-out=", "/tmp/a01_capture")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")
	main_scn.player.benchmark_override = true # Freeze gravity/drift strictly for identical fixed-pose A/B framing!

	var shots := [
		{"id": "01_cottage_sea_view", "weather": "day", "submerged": false, "eye": Vector3(-3.6, 4.15, 3.8), "look": Vector3(24.0, 0.25, 7.2)},
		{"id": "02_shore_water_foam", "weather": "day", "submerged": false, "eye": Vector3(0.4, 2.25, 9.8), "look": Vector3(21.0, -0.15, -1.8)},
		{"id": "03_shallow_reef_closeup", "weather": "day", "submerged": true, "eye": Vector3(36.4, -2.55, 8.2), "look": Vector3(41.8, -3.55, 6.6)},
		{"id": "04_reef_depth_overview", "weather": "day", "submerged": true, "eye": Vector3(37.6, -2.15, 11.4), "look": Vector3(48.8, -4.10, 14.0)},
		{"id": "05_rain_night_cottage_protect", "weather": "night", "submerged": false, "eye": Vector3(-5.05, 4.25, -0.85), "look": Vector3(6.5, 3.45, 2.2)},
	]

	var meta := {
		"tag": tag,
		"camera": "REAL_PLAYER_CAMERA_ONLY (player.camera with live WorldEnvironment & underwater_env)",
		"a01Enabled": bool(main_scn.worlds.get("sea_art_a01_enabled")) if main_scn.worlds.get("sea_art_a01_enabled") != null else false,
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"scale": main_scn.lighting.upsampling_scale,
		"fov": main_scn.player.camera.fov,
		"shots": [],
	}

	for s in shots:
		if main_scn.lighting.current_weather != str(s["weather"]):
			main_scn.lighting.set_weather(str(s["weather"]))
			for _i in 15:
				await process_frame
		await _set_player_camera_pose(main_scn, s["eye"], s["look"], bool(s["submerged"]))
		var fname := "%s_%s.jpg" % [tag, s["id"]]
		var ok := await _save_shot(main_scn, out_dir.path_join(fname))
		meta["shots"].append({
			"file": fname,
			"id": s["id"],
			"weather": s["weather"],
			"submerged": s["submerged"],
			"eye": [s["eye"].x, s["eye"].y, s["eye"].z],
			"look": [s["look"].x, s["look"].y, s["look"].z],
			"underwaterEnvActive": main_scn.player.camera.environment != null,
			"ok": ok,
		})

	var f := FileAccess.open(out_dir.path_join(tag + "_meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	print("A01_CAPTURE_DONE tag=%s a01=%s count=%d" % [tag, str(meta["a01Enabled"]), meta["shots"].size()])
	if main_scn.worlds.get("sea_art_a01") != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
