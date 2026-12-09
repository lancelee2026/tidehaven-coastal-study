extends "../g22/route.gd"
## Standalone 3-condition lighting & material verification on locked source 5fbcb220.
## Captures Day, Rain Night + Hearth ON, and Rain Night + Hearth OFF + Zero Direct Lights (AFTER vs BEFORE)
## using await RenderingServer.frame_post_draw to guarantee fresh GPU frames.

var cat: CatCompanion = null


func _stats_of(arr: Array[float]) -> Dictionary:
	if arr.is_empty():
		return {"n": 0, "mean": 0.0, "p50": 0.0, "p95": 0.0, "max": 0.0}
	var s := arr.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	var n := s.size()
	var p95_i := int(clampf(float(n - 1) * 0.95, 0.0, float(n - 1)))
	return {
		"n": n,
		"mean": snapped(sum / float(n), 0.001),
		"p50": snapped(s[n / 2], 0.001),
		"p95": snapped(s[p95_i], 0.001),
		"max": snapped(s[n - 1], 0.001),
	}


func _sample_luma_roi(img: Image, x0_f: float, y0_f: float, x1_f: float, y1_f: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := clampi(int(x0_f * w), 0, w - 1)
	var x1 := clampi(int(x1_f * w), x0 + 1, w)
	var y0 := clampi(int(y0_f * h), 0, h - 1)
	var y1 := clampi(int(y1_f * h), y0 + 1, h)
	var cx := w / 2
	var cy := h / 2
	var vals: Array[float] = []
	for y in range(y0, y1, 2):
		for x in range(x0, x1, 2):
			if abs(x - cx) <= 10 and abs(y - cy) <= 10:
				continue
			var c := img.get_pixel(x, y)
			vals.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	return _stats_of(vals)


func _save_shot(filename: String) -> Image:
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path("res://../handoff/g30_trial_evidence")
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.90)
	return img


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 24:
		await RenderingServer.frame_post_draw
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await RenderingServer.frame_post_draw

	cat.global_position = Vector3(-5.85, 2.68, -3.15)
	cat.rotation.y = -0.55
	cat.force_state("sit", 60.0)
	var eye_pos := Vector3(-4.45, 3.45, -2.20)
	var target := Vector3(-5.85, 2.90, -3.15)
	pilot.global_position = Vector3(eye_pos.x, eye_pos.y - 1.60, eye_pos.z)
	var d := target - eye_pos
	pilot.rotation.y = atan2(-d.x, -d.z)
	var p := clampf(atan2(d.y, maxf(0.01, Vector2(d.x, d.z).length())), -1.2, 1.2)
	pilot.pitch_rad = p
	if pilot.head != null:
		pilot.head.rotation.x = p

	# 1. Day
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	for _i in 15: await RenderingServer.frame_post_draw
	var img_day := await _save_shot("ml_01_day_cat_pbr.jpg")
	var day_cat := _sample_luma_roi(img_day, 0.42, 0.42, 0.58, 0.62)
	var day_bg := _sample_luma_roi(img_day, 0.12, 0.65, 0.30, 0.85)

	# 2. Rain Night + Hearth ON
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	for _i in 20: await RenderingServer.frame_post_draw
	var img_nh := await _save_shot("ml_02_night_hearth_on_cat_pbr.jpg")
	var nh_cat := _sample_luma_roi(img_nh, 0.42, 0.42, 0.58, 0.62)
	var nh_bg := _sample_luma_roi(img_nh, 0.12, 0.65, 0.30, 0.85)

	# 3. Rain Night + Hearth OFF + Zero Direct Lights
	app.worlds.set_hearth_enabled(false)
	var muted: Array = []
	var lq: Array[Node] = [app]
	while not lq.is_empty():
		var ln: Node = lq.pop_front()
		if (ln is OmniLight3D or ln is SpotLight3D) and ln.visible and ln.light_energy > 0.0:
			muted.append({"node": ln, "energy": ln.light_energy})
			ln.light_energy = 0.0
		for lc in ln.get_children():
			lq.append(lc)
	for _i in 45: await RenderingServer.frame_post_draw
	var img_dark_after := await _save_shot("ml_03_night_dark_AFTER_opaque_norim.jpg")
	var dark_after_cat := _sample_luma_roi(img_dark_after, 0.42, 0.42, 0.58, 0.62)
	var dark_after_bg := _sample_luma_roi(img_dark_after, 0.12, 0.65, 0.30, 0.85)

	# Also test BEFORE (old BLEND + rim=0.24 + albedo=1.06 + spec=0.50) in the same dark room
	var meshes: Array = []
	var mq: Array[Node] = [cat]
	while not mq.is_empty():
		var cur: Node = mq.pop_front()
		if cur is MeshInstance3D and cur.mesh != null:
			meshes.append(cur)
		for ch in cur.get_children():
			mq.append(ch)
	for mi in meshes:
		for si in range(mi.mesh.get_surface_count()):
			var om: Material = mi.get_surface_override_material(si)
			if om is StandardMaterial3D:
				om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				om.cull_mode = BaseMaterial3D.CULL_DISABLED
				om.rim_enabled = true
				om.rim = 0.24
				om.rim_tint = 0.55
				om.metallic_specular = 0.50
				om.albedo_color = Color(1.06, 1.04, 1.01, 1.0)
	for _i in 15: await RenderingServer.frame_post_draw
	var img_dark_before := await _save_shot("ml_04_night_dark_BEFORE_blend_rim.jpg")
	var dark_before_cat := _sample_luma_roi(img_dark_before, 0.42, 0.42, 0.58, 0.62)

	cat._sanitize_cat_materials(cat.glb_instance)
	for ml in muted:
		ml["node"].light_energy = float(ml["energy"])

	var ok := float(dark_after_cat["mean"]) < 0.02 and float(dark_after_cat["p95"]) <= float(dark_after_bg["p95"]) + 0.015 and float(nh_cat["mean"]) > float(dark_after_cat["mean"]) * 5.0
	_write_json("g30_light_ab.json", {
		"pass": ok,
		"sourceCommit": "5fbcb2204d1b656b9f604ee0b40ddc0662ffbc3c",
		"dayCatLuma": day_cat,
		"dayBgLuma": day_bg,
		"nightHearthOnCatLuma": nh_cat,
		"nightHearthOnBgLuma": nh_bg,
		"nightDarkAfterCatLuma": dark_after_cat,
		"nightDarkAfterBgLuma": dark_after_bg,
		"nightDarkBeforeCatLuma": dark_before_cat,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)
