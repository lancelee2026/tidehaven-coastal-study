extends "verify_g141_cat.gd"


func _smoke() -> void:
	if "--g141-side-only" in OS.get_cmdline_user_args():
		await _record("render")
		_add_capture("master", 0)
		var cat = game.cat_companion
		var rig: Skeleton3D = cat.glb_instance.find_children("*", "Skeleton3D", true, false)[0]
		await _measure_motion(cat, rig)
		return
	await super._smoke()


func _measure_motion(cat, rig: Skeleton3D) -> void:
	game.lighting.set_weather("day")
	var home := Vector3(-3.45, 2.68, -1.45)
	var results := {}
	var views := ["side"] if "--g141-side-only" in OS.get_cmdline_user_args() else ["side", "rear"]
	for view in views:
		var target := home + Vector3(-1.48, 0.0, 0.0)
		cat.global_position = home
		cat.rotation.y = -PI / 2.0 if view == "side" else 0.0
		cat.force_state("idle", 30.0)
		var eye := Vector3(-4.14, 3.29, -2.31) if view == "side" else Vector3(-2.60, 3.37, -0.72)
		_pose(eye, home.lerp(target, .53) + Vector3.UP * .13)
		await _settle(.65)
		await _video(view, cat, rig, target)
		results[view] = evidence[view]
	evidence["navigation"] = results


func _video(label: String, cat, rig: Skeleton3D, target: Vector3) -> void:
	var frames_dir := output.path_join(label)
	DirAccess.make_dir_recursive_absolute(frames_dir)
	var samples := []
	var images := []
	var start := Time.get_ticks_usec()
	var next_capture := 0.0
	var requested := false
	_clear_captures()
	while true:
		await process_frame
		var elapsed := float(Time.get_ticks_usec() - start) / 1e6
		if elapsed >= 5.8:
			break
		if not requested and elapsed >= .35:
			requested = cat.command_walk_to_pos(target)
		samples.append(_frame(cat, rig))
		if elapsed < next_capture:
			continue
		var image := root.get_texture().get_image()
		if image.is_empty():
			continue
		image.resize(960, 540, Image.INTERPOLATE_BILINEAR)
		image.save_jpg(frames_dir.path_join("%04d.jpg" % images.size()), .84)
		images.append(elapsed)
		next_capture = elapsed + .037
	_save_mix(label + "-video")
	evidence[label] = {"camera_eye":str(game.player.camera.global_position),
		"samples":samples,"image_seconds":images,"requested":requested}
