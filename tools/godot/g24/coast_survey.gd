extends SceneTree
## G24 S1 baseline survey: measures home shoreline elevations & captures sunny/rain fixed views.

var out_dir := "/tmp/g24-s1-before"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--out-dir")
	if idx >= 0 and idx + 1 < args.size():
		out_dir = args[idx + 1]
	call_deferred("_run")

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	app._dismiss_intro("skipped")
	await _wait_frames(15)

	var wl = app.worlds
	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var waterline := 0.034

	# Survey elevation grid around cottage, cove, and wharf
	var shoreline_pts: Array = []
	var dry_cove_pts: Array = []
	var grid_rows: Array = []
	for zi in range(-32, 26, 2):
		var row: Array = []
		for xi in range(-14, 28, 2):
			var y: float = wl.sample_bed_height(float(xi), float(zi))
			row.append(snappedf(y, 0.01))
			if y >= -0.08 and y <= 0.35:
				shoreline_pts.append([xi, zi, snappedf(y, 0.001)])
			if zi >= 4 and zi <= 18 and xi >= -10 and xi <= 14 and y >= 0.15 and y <= 1.8:
				dry_cove_pts.append([xi, zi, snappedf(y, 0.001)])
		grid_rows.append({"z": zi, "x_start": -14, "step": 2, "y": row})

	# Check exact anchor heights
	var anchors := {
		"cottage_door_out": Vector2(-6.51, 1.5),
		"porch_steps_bottom": Vector2(-6.60, 4.10),
		"forage_west": Vector2(-6.80, 9.10),
		"forage_mid": Vector2(-0.30, 10.60),
		"forage_east": Vector2(5.20, 10.60),
		"safe_shore_south": Vector2(3.2, 10.4),
		"cove_east_shoulder": Vector2(9.5, 6.0),
		"cove_northeast_shelf": Vector2(11.0, -3.5),
		"east_wharf_ramp_top": Vector2(5.2, -23.8),
		"east_wharf_embark": Vector2(15.8, -23.8),
	}
	var anchor_heights := {}
	for k in anchors:
		var p: Vector2 = anchors[k]
		anchor_heights[k] = {"xz": [p.x, p.y], "y": snappedf(wl.sample_bed_height(p.x, p.y), 0.001)}

	var f := FileAccess.open(out_dir.path_join("s1-shore-survey.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"waterline": waterline,
		"anchors": anchor_heights,
		"shorelinePointsCount": shoreline_pts.size(),
		"shorelinePoints": shoreline_pts,
		"dryCovePointsCount": dry_cove_pts.size(),
		"grid": grid_rows,
		"audioLastStateDay": app.audio_env.last_state,
	}, "  "))
	f.close()

	# Capture fixed baseline views (day & rain-night) using a temporary survey camera
	var survey_cam := Camera3D.new()
	survey_cam.fov = 64.0
	survey_cam.near = 0.08
	survey_cam.far = 450.0
	app.add_child(survey_cam)
	survey_cam.current = true

	var cove_y: float = wl.sample_bed_height(0.8, 9.2)
	var views := [
		{"name": "01-window-day", "weather": "day", "pos": Vector3(-1.35, 4.18, -3.2), "look": Vector3(14.0, 1.3, 1.0)},
		{"name": "02-porch-to-cove-day", "weather": "day", "pos": Vector3(-5.8, 4.10, 2.1), "look": Vector3(6.5, 0.3, 14.5)},
		{"name": "03-cove-shore-day", "weather": "day", "pos": Vector3(0.8, cove_y + 1.64, 9.2), "look": Vector3(8.5, 0.8, 17.5)},
		{"name": "04-berth-coast-day", "weather": "day", "pos": Vector3(8.5, 2.35, -18.5), "look": Vector3(13.0, 0.3, -7.0)},
		{"name": "05-cove-shore-rain", "weather": "night", "pos": Vector3(0.8, cove_y + 1.64, 9.2), "look": Vector3(8.5, 0.8, 17.5)},
	]
	var coast_status = wl.coast_life.get_status() if wl.coast_life != null else {"enabled": false}
	var sf := FileAccess.open(out_dir.path_join("coast-life-status.json"), FileAccess.WRITE)
	sf.store_string(JSON.stringify(coast_status, "  "))
	sf.close()
	for v in views:
		app.lighting.set_weather(v["weather"])
		survey_cam.global_position = v["pos"]
		survey_cam.look_at(v["look"], Vector3.UP)
		await _wait_frames(12)
		var img := root.get_texture().get_image()
		img.save_jpg(out_dir.path_join(v["name"] + ".jpg"), 0.88)

	survey_cam.queue_free()
	await app.audio_env.stop_for_exit()
	print("G24_SURVEY_DONE ", out_dir)
	quit(0)

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame
