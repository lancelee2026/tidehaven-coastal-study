extends SceneTree

## SEA-ART-A02 · Real player.camera A01 -> A02 Before/After Fixed-Pose Visual Capture Tool.
## Captures the 4 required normal coastal views (doorway, porch/terrace, sea window, shoreline)
## plus 2 shallow reef close-ups (representative seagrass meadow + brain coral / reef colony)
## and 1 protective rain-night cottage view using ONLY the live player.camera + WorldEnvironment/underwater_env.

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

func _set_pose(main_scn: Node3D, eye_pos: Vector3, look_target: Vector3, submerged: bool) -> void:
	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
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
	for _i in 40:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break
	for _i in 32:
		await process_frame

func _run() -> void:
	var tag := _arg_val("--a02-tag=", "a01_before")
	var out_dir := _arg_val("--a02-out=", "/tmp/a02_ab")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")
	main_scn.player.benchmark_override = true

	var shots := [
		# 4 required normal coastal views (Section 4 A02-1)
		{"id": "01_cottage_doorway", "weather": "day", "submerged": false, "eye": Vector3(-5.8, 4.15, 4.2), "look": Vector3(12.0, 1.0, 6.2)},
		{"id": "02_porch_terrace_berm", "weather": "day", "submerged": false, "eye": Vector3(-3.6, 4.15, 3.8), "look": Vector3(24.0, 0.25, 7.2)},
		{"id": "03_sea_window_view", "weather": "day", "submerged": false, "eye": Vector3(-4.85, 4.25, -0.65), "look": Vector3(16.0, 1.65, 2.0)},
		{"id": "04_cove_shoreline", "weather": "day", "submerged": false, "eye": Vector3(0.4, 2.25, 9.8), "look": Vector3(21.0, -0.15, -1.8)},
		# 2 required shallow reef views (Section 4 A02-2: seagrass meadow + brain coral & reef colony closeup)
		{"id": "05_reef_seagrass_meadow", "weather": "day", "submerged": true, "eye": Vector3(36.4, -2.55, 8.2), "look": Vector3(41.8, -3.55, 6.6)},
		{"id": "06_reef_coral_colony_closeup", "weather": "day", "submerged": true, "eye": Vector3(36.6, -1.85, 5.4), "look": Vector3(38.5, -2.55, 2.4)},
		# Rain-night protection check
		{"id": "07_rain_night_cottage_protect", "weather": "night", "submerged": false, "eye": Vector3(-5.05, 4.25, -0.85), "look": Vector3(6.5, 3.45, 2.2)},
	]

	var meta := {
		"tag": tag,
		"kind": "REAL_PLAYER_CAMERA_FIXED_POSE_FIXTURE_NOT_MANUAL_PLAYTEST",
		"a01Enabled": bool(main_scn.worlds.sea_art_a01_enabled),
		"a02Enabled": bool(main_scn.worlds.get("sea_art_a02_enabled")) if main_scn.worlds.get("sea_art_a02_enabled") != null else false,
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"fov": main_scn.player.camera.fov,
		"shots": [],
	}

	for s in shots:
		if main_scn.lighting.current_weather != str(s["weather"]):
			main_scn.lighting.set_weather(str(s["weather"]))
			for _i in 15:
				await process_frame
		await _set_pose(main_scn, s["eye"], s["look"], bool(s["submerged"]))
		var fname := "%s_%s.jpg" % [tag, s["id"]]
		var ok := await _save_shot(main_scn, out_dir.path_join(fname))
		meta["shots"].append({"id": s["id"], "file": fname, "weather": s["weather"], "submerged": s["submerged"], "ok": ok})

	if main_scn.worlds.get("sea_art_a02") != null:
		meta["a02Summary"] = main_scn.worlds.sea_art_a02.summary
	var f := FileAccess.open(out_dir.path_join(tag + "_meta.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(meta, "  "))
	f.close()
	print("A02_CAPTURE_DONE tag=%s a02=%s count=%d" % [tag, str(meta["a02Enabled"]), meta["shots"].size()])
	if main_scn.worlds.get("sea_art_a02") != null:
		print("A02_SUMMARY ", JSON.stringify(main_scn.worlds.sea_art_a02.summary))

	if main_scn.worlds.get("sea_art_a02") != null: main_scn.worlds.sea_art_a02.stop_for_exit()
	if main_scn.worlds.sea_art_a01 != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
