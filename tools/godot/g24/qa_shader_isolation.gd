extends "../g20/qa.gd"
## TE-G24-COAST-LIFE Independent QA: Fixed-camera shader isolation comparison.
## Captures identical fixed-camera views (cove nearshore, far open sea, and town coastline outside cove_bounds)
## with G24 OFF vs G24 ON, recording shader parameters and pixel comparison data.

func _run() -> void:
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	app._dismiss_intro("skipped")
	await _wait_frames(20)

	var wl = app.worlds
	var ocean_mat: ShaderMaterial = wl.cottage_ocean_material
	var g24_on: bool = wl.g24_coast_life_enabled
	var surf_enabled = ocean_mat.get_shader_parameter("g24_surf_enabled") if ocean_mat != null else null
	var cove_bounds = ocean_mat.get_shader_parameter("g24_cove_bounds") if ocean_mat != null else null

	# Pin boat_wave_clock so wave vertex & G24 surf clock are deterministic across frames
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("boat_wave_clock_enabled", true)
		ocean_mat.set_shader_parameter("boat_wave_clock", 12.5)

	var tag := "g24_on" if g24_on else "g24_off"
	var views := [
		{"name": "cove_nearshore", "pos": Vector3(0.8, 2.25, 9.2), "look": Vector3(9.5, 0.0, 16.5)},
		{"name": "far_open_sea", "pos": Vector3(14.0, 4.8, -23.8), "look": Vector3(72.0, 0.0, -23.8)},
		{"name": "town_coast_outside", "pos": Vector3(-8.0, 8.5, -140.0), "look": Vector3(26.0, 0.0, -152.0)},
	]

	var captured := {}
	for v in views:
		var fname := "%s_%s.jpg" % [tag, v.name]
		var sc := Camera3D.new()
		sc.fov = 64.0
		sc.near = 0.08
		sc.far = 450.0
		app.add_child(sc)
		sc.current = true
		sc.global_position = v.pos
		sc.look_at(v.look, Vector3.UP)
		await _wait_frames(12)
		var img := root.get_texture().get_image()
		img.save_jpg(out_dir.path_join(fname), 0.90)
		# Compute mean RGB over water region (lower half)
		var mean_rgb := _water_mean_rgb(img)
		captured[v.name] = {"file": fname, "waterMeanRgb": mean_rgb}
		sc.queue_free()
		await _wait_frames(3)

	var report := {
		"tag": tag,
		"g24Enabled": g24_on,
		"surfShaderEnabled": surf_enabled,
		"coveBounds": str(cove_bounds),
		"captured": captured,
	}
	var f := FileAccess.open(out_dir.path_join("shader_%s.json" % tag), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()

	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_SHADER_ISO_DONE ", tag, " surf=", surf_enabled)
	quit(0)


func _water_mean_rgb(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var sr := 0.0
	var sg := 0.0
	var sb := 0.0
	var n := 0
	for y in range(int(h * 0.45), int(h * 0.95), 8):
		for x in range(int(w * 0.1), int(w * 0.9), 8):
			var c := img.get_pixel(x, y)
			sr += c.r
			sg += c.g
			sb += c.b
			n += 1
	return [snappedf(sr / maxf(n, 1), 0.0001), snappedf(sg / maxf(n, 1), 0.0001), snappedf(sb / maxf(n, 1), 0.0001)]


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame
