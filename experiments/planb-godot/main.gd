extends Node3D

# TE-RC2-FINAL Plan B Minimal Control Experiment (Godot 4.7 Forward+ Metal)
# Reuses exact published GLBs (kit.glb, props.glb, luminaires.glb), exact world JSONs
# (coastal_cafe_01, coastal_grocery_01, rendering_lab_01), exact luminaires.json contract,
# exact physical sky EXRs, exact cameras (fov=58), and 1280x720 resolution.

var repo_root: String = ""
var catalog: Dictionary = {}
var lum_contract: Dictionary = {}
var env_presets: Dictionary = {}
var glb_roots: Dictionary = {} # pack_file -> Node3D
var asset_templates: Dictionary = {} # assetId -> Node3D

var world_env: WorldEnvironment
var env_res: Environment
var cam_attrs: CameraAttributesPractical
var sun_light: DirectionalLight3D
var camera: Camera3D
var scene_root: Node3D
var dyn_root: Node3D
var buildings_root: Node3D
var sky_mats: Dictionary = {}

var fixed_lights: Array = []
var dyn_entries: Array = []
var current_weather: String = "day"
var fixtures_on: bool = true

# Benchmark state machine
var is_bench: bool = false
var bench_out_dir: String = "/tmp/rc2-final-planb"
var bench_json_path: String = ""
var bench_stage: int = 0
var stage_frames: int = 0
var frame_times_ms: Array = []
var bench_report: Dictionary = {}
var weather_seq: Array = ["overcast", "night", "day", "overcast", "night", "day"]
var weather_idx: int = 0
var weather_events: Array = []
var weather_step_frames: int = 0
var weather_step_max_ms: float = 0.0

# Colored wall test nodes
var cw_root: Node3D = null
var cw_panel_mat: StandardMaterial3D = null
var cw_occ_node: MeshInstance3D = null
var cw_variants: Array = [
	{"name": "white_wall", "color": Color(0.863, 0.863, 0.863), "occ": false},
	{"name": "dark_wall", "color": Color(0.122, 0.122, 0.122), "occ": false},
	{"name": "red_wall", "color": Color(0.722, 0.196, 0.157), "occ": false},
	{"name": "white_wall_with_furniture_occluder", "color": Color(0.863, 0.863, 0.863), "occ": true},
]
var cw_idx: int = 0
var cw_results: Dictionary = {}

# Interactive walk state
var yaw: float = 0.0
var pitch: float = 0.0
var t0_load_ms: int = 0

func _ready() -> void:
	t0_load_ms = Time.get_ticks_msec()
	var proj_dir = ProjectSettings.globalize_path("res://")
	repo_root = proj_dir.path_join("../..").simplify_path()
	bench_json_path = repo_root.path_join("docs/engine/RC2-FINAL-PLANB-GODOT.json")

	for arg in OS.get_cmdline_user_args():
		if arg == "--benchmark":
			is_bench = true

	DirAccess.make_dir_recursive_absolute(bench_out_dir)

	catalog = _load_json(repo_root.path_join("web/assets/te01/catalog.json"))
	lum_contract = _load_json(repo_root.path_join("web/assets/rc2/luminaires.json"))
	env_presets = _load_json(repo_root.path_join("web/engine/environment-presets.json"))

	_load_packs()
	_setup_environment()
	_setup_camera()

	scene_root = Node3D.new()
	scene_root.name = "SceneRoot"
	add_child(scene_root)

	buildings_root = Node3D.new()
	buildings_root.name = "Buildings"
	scene_root.add_child(buildings_root)

	dyn_root = Node3D.new()
	dyn_root.name = "DynamicLuminaires"
	scene_root.add_child(dyn_root)

	# Mount Cafe solo first (identical to Plan A Cafe)
	_mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false)
	_add_ocean_plane()
	_set_weather("day")

	var load_ms = Time.get_ticks_msec() - t0_load_ms
	print("PLANB_GODOT_READY load_ms=", load_ms, " driver=", RenderingServer.get_video_adapter_name())
	bench_report["engine"] = "Godot " + Engine.get_version_info()["string"]
	bench_report["renderer"] = "Forward+ (Metal)"
	bench_report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	bench_report["loadTimeMs"] = load_ms
	bench_report["resolution"] = [get_viewport().size.x, get_viewport().size.y]
	bench_report["giConfig"] = {
		"sdfgi": true,
		"ssil": true,
		"ssao": true,
		"offlineRebakeRequired": false,
		"autoExposure": true,
	}

	if is_bench:
		_enter_stage(1)
	else:
		_set_camera_look(Vector3(1.8, 1.55, 1.5), Vector3(-2.2, 1.35, -1.2))
		_spawn_sample_cafe_luminaires()

func _load_json(path: String) -> Dictionary:
	var txt = FileAccess.get_file_as_string(path)
	return JSON.parse_string(txt)

func _load_packs() -> void:
	var pack_files = [
		"/assets/te01/kit.glb",
		"/assets/te01/props.glb",
		"/assets/rc2/luminaires.glb",
	]
	for rel in pack_files:
		var abs_path = repo_root.path_join("web" + rel)
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		var err = doc.append_from_file(abs_path, state)
		if err != OK:
			push_error("Failed to load GLB: " + abs_path)
			continue
		var root_node = doc.generate_scene(state)
		glb_roots[rel] = root_node
		for child in root_node.get_children():
			var aid = child.name
			# Match glTF extras assetId or node name
			if child.has_meta("extras") and child.get_meta("extras").has("assetId"):
				aid = child.get_meta("extras")["assetId"]
			asset_templates[aid] = child

func _patch_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var m_name = mi.name.to_lower()
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat = mi.get_active_material(s)
				if mat == null:
					continue
				var mat_name = mat.resource_name.to_lower()
				if "glass" in mat_name or "glazing" in m_name:
					var gm = StandardMaterial3D.new()
					gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					gm.albedo_color = Color(1.0, 1.0, 1.0, 0.10)
					gm.roughness = 0.02
					gm.metallic = 0.0
					gm.cull_mode = BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(s, gm)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif "foliage" in m_name or "leaf" in mat_name or "grass" in m_name or "olive" in m_name:
					if mat is StandardMaterial3D:
						var fm = mat.duplicate()
						fm.cull_mode = BaseMaterial3D.CULL_DISABLED
						mi.set_surface_override_material(s, fm)
	for c in node.get_children():
		_patch_materials(c)

func _mount_world(world_id: String, offset: Vector3, rot_y: float, scale_s: float, skip_terrain: bool) -> Node3D:
	var def = _load_json(repo_root.path_join("web/worlds/" + world_id + ".json"))
	var grp = Node3D.new()
	grp.name = world_id
	grp.position = offset
	grp.rotation.y = rot_y
	grp.scale = Vector3.ONE * scale_s
	buildings_root.add_child(grp)

	for inst in def["instances"]:
		if skip_terrain and (inst.get("purpose", "") == "terrain" or inst.get("asset", "") == "shared_cove_grass"):
			continue
		var aid: String = inst["asset"]
		if not asset_templates.has(aid):
			continue
		var copy: Node3D = asset_templates[aid].duplicate()
		var at = inst["at"]
		copy.position = Vector3(at[0], at[1], at[2])
		copy.rotation.y = float(inst.get("yaw", 0.0))
		var sc = inst.get("scale", 1.0)
		if sc is Array:
			copy.scale = Vector3(sc[0], sc[1], sc[2])
		else:
			copy.scale = Vector3.ONE * float(sc)
		_patch_materials(copy)
		grp.add_child(copy)

	# Mount fixed world spot fixtures (matching RENDERING_CONTRACT intensity scaling)
	for fx in def.get("fixtures", []):
		var spot = SpotLight3D.new()
		spot.name = world_id + "_" + fx["id"]
		var at = fx["at"]
		var tgt = fx["target"]
		spot.position = Vector3(at[0], at[1], at[2])
		spot.light_color = Color.html(fx["color"])
		# Map relative intensity to Godot physical/non-physical candela-equivalent energy
		spot.light_energy = float(fx["intensity"]) * 0.22
		spot.light_indirect_energy = 1.6
		spot.spot_range = 8.5 * scale_s
		spot.spot_angle = rad_to_deg(float(fx["angle"]))
		spot.spot_angle_attenuation = 0.72
		spot.spot_attenuation = 2.0
		spot.shadow_enabled = bool(fx.get("shadow", true))
		spot.shadow_bias = 0.03
		spot.shadow_normal_bias = 1.2
		spot.light_size = 0.08
		grp.add_child(spot)
		spot.look_at(grp.to_global(Vector3(tgt[0], tgt[1], tgt[2])), Vector3.UP)
		fixed_lights.append({"light": spot, "baseEnergy": spot.light_energy})
	return grp

func _add_ocean_plane() -> void:
	var plane = MeshInstance3D.new()
	var pm = PlaneMesh.new()
	pm.size = Vector2(310, 210)
	plane.mesh = pm
	var wm = StandardMaterial3D.new()
	wm.albedo_color = Color.html("#246c79")
	wm.roughness = 0.28
	wm.metallic = 0.32
	plane.material_override = wm
	plane.position = Vector3(0, -0.28, -110)
	scene_root.add_child(plane)

func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.0
	# Native Godot 4 Forward+ real-time dynamic GI (ZERO offline rebake!)
	env_res.sdfgi_enabled = true
	env_res.sdfgi_use_occlusion = true
	env_res.sdfgi_bounce_feedback = 0.65
	env_res.sdfgi_cascades = 4
	env_res.sdfgi_min_cell_size = 0.18
	env_res.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env_res.sdfgi_energy = 1.2
	env_res.sdfgi_normal_bias = 1.1
	env_res.sdfgi_probe_bias = 1.1
	env_res.ssil_enabled = true
	env_res.ssil_radius = 3.5
	env_res.ssil_intensity = 1.15
	env_res.ssao_enabled = true
	env_res.ssao_radius = 0.85
	env_res.ssao_intensity = 0.9

	for mode_id in ["day", "overcast", "night"]:
		var exr_path = repo_root.path_join("web/assets/te03/physical-" + mode_id + ".exr")
		var img = Image.new()
		var err = img.load(exr_path)
		var sky_mat = PanoramaSkyMaterial.new()
		if err == OK:
			var tex = ImageTexture.create_from_image(img)
			sky_mat.panorama = tex
		var sky = Sky.new()
		sky.sky_material = sky_mat
		sky_mats[mode_id] = sky

	world_env.environment = env_res
	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.auto_exposure_enabled = true
	cam_attrs.auto_exposure_scale = 0.35
	cam_attrs.auto_exposure_speed = 4.0
	cam_attrs.auto_exposure_min_sensitivity = 40.0
	cam_attrs.auto_exposure_max_sensitivity = 600.0
	world_env.camera_attributes = cam_attrs
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "WorldSun"
	var sdir = env_presets["sunDirection"]
	var vdir = Vector3(sdir[0], sdir[1], sdir[2]).normalized()
	sun_light.position = vdir * 20.0
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 55.0
	sun_light.shadow_bias = 0.04
	sun_light.shadow_normal_bias = 1.3
	sun_light.light_angular_distance = 0.53 # ~0.00918 rad sun diameter
	sun_light.light_indirect_energy = 1.35
	add_child(sun_light)
	sun_light.look_at(Vector3.ZERO, Vector3.UP)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 58.0
	camera.near = 0.055
	camera.far = 380.0
	add_child(camera)
	camera.current = true

func _set_camera_look(pos: Vector3, target: Vector3) -> void:
	camera.position = pos
	camera.look_at(target, Vector3.UP)

func _set_weather(mode_id: String) -> void:
	current_weather = mode_id
	var p = env_presets["modes"][mode_id]
	env_res.sky = sky_mats[mode_id]
	var sn = p["sunNormal"]
	var strength = max(sn[0], max(sn[1], sn[2]))
	if strength > 0.01:
		sun_light.visible = true
		sun_light.light_energy = strength * 0.85
		sun_light.light_color = Color(sn[0] / strength, sn[1] / strength, sn[2] / strength)
	else:
		sun_light.visible = false
		sun_light.light_energy = 0.0

	var fix_lvl = float(p["fixture"]) if fixtures_on else 0.0
	for item in fixed_lights:
		item["light"].visible = fix_lvl > 0.001
		item["light"].light_energy = item["baseEnergy"] * fix_lvl

	if mode_id == "night":
		cam_attrs.auto_exposure_enabled = false
		env_res.tonemap_exposure = 1.0
	else:
		cam_attrs.auto_exposure_enabled = true
		env_res.tonemap_exposure = 1.0

func _clear_dyn_luminaires() -> void:
	for c in dyn_root.get_children():
		c.queue_free()
	dyn_entries.clear()

func _spawn_luminaire(id: String, asset_id: String, at: Vector3, yaw_rad: float) -> Node3D:
	var spec = lum_contract["luminaires"][asset_id]
	var root = Node3D.new()
	root.name = id
	root.position = at
	root.rotation.y = yaw_rad
	dyn_root.add_child(root)

	if asset_templates.has(asset_id):
		var model: Node3D = asset_templates[asset_id].duplicate()
		_patch_materials(model)
		# Disable shadows on emissive bulb & linen shade matching contract
		var hints: Array = spec.get("emissiveMeshHints", [])
		var shade_hint = spec.get("shade", {}).get("shadeMeshHint", "")
		_apply_luminaire_mesh_props(model, hints, shade_hint, Color.html(spec["color"]), float(spec.get("shade", {}).get("shadeEmissiveGain", 0.0)))
		root.add_child(model)

	var anc = spec["localEmitterAnchor"]
	var ldir = spec["localDirection"]
	var anchor = Vector3(anc[0], anc[1], anc[2])
	var dir_v = Vector3(ldir[0], ldir[1], ldir[2]).normalized()
	var col = Color.html(spec["color"])
	var intensity = float(spec["intensity"])
	var beam = spec["beam"]
	var lt = spec["lightType"]

	if lt == "candle-omni":
		var pt = OmniLight3D.new()
		pt.position = anchor
		pt.light_color = col
		pt.light_energy = intensity * 0.42
		pt.light_indirect_energy = 1.8
		pt.omni_range = float(beam["distance"])
		pt.omni_attenuation = 2.0
		pt.light_size = float(spec["physicalRadiusM"])
		pt.shadow_enabled = true
		pt.shadow_bias = 0.04
		root.add_child(pt)
	else:
		var up_ratio = float(beam.get("upwardFillRatio", 0.0))
		var primary_share = (1.0 - up_ratio * 0.36) if up_ratio > 0.01 else 1.0
		var spot = SpotLight3D.new()
		spot.position = anchor
		spot.light_color = col
		spot.light_energy = intensity * primary_share * 0.35
		spot.light_indirect_energy = 1.8
		spot.spot_range = float(beam["distance"])
		spot.spot_angle = rad_to_deg(float(beam["angle"]))
		spot.spot_angle_attenuation = float(beam["penumbra"])
		spot.spot_attenuation = 2.0
		spot.light_size = float(spec["physicalRadiusM"])
		spot.shadow_enabled = true
		spot.shadow_bias = 0.03
		root.add_child(spot)
		var up_vec = Vector3.FORWARD if abs(dir_v.y) > 0.9 else Vector3.UP
		spot.look_at(root.to_global(anchor + dir_v), up_vec)

		if up_ratio > 0.01:
			var up_spot = SpotLight3D.new()
			var up_off = 0.14 if lt == "shaded-floor" else 0.10
			up_spot.position = anchor + Vector3(0, up_off, 0)
			up_spot.light_color = Color.html(spec.get("shade", {}).get("translucencyTint", spec["color"]))
			up_spot.light_energy = intensity * up_ratio * 0.62 * 0.35
			up_spot.light_indirect_energy = 2.2
			up_spot.spot_range = float(beam["distance"]) * 0.85
			up_spot.spot_angle = rad_to_deg(1.38)
			up_spot.spot_angle_attenuation = 0.90
			up_spot.spot_attenuation = 2.0
			up_spot.shadow_enabled = false
			root.add_child(up_spot)
			up_spot.look_at(root.to_global(up_spot.position + Vector3.UP), Vector3.FORWARD)

	dyn_entries.append({"id": id, "node": root, "assetId": asset_id})
	return root

func _apply_luminaire_mesh_props(node: Node, hints: Array, shade_hint: String, col: Color, shade_gain: float) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var base_name = mi.name
		if base_name in hints or (shade_hint != "" and base_name == shade_hint):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh:
				for s in range(mi.mesh.get_surface_count()):
					var m = mi.get_active_material(s)
					if m is StandardMaterial3D:
						var dup = m.duplicate()
						dup.emission_enabled = true
						dup.emission = col
						dup.emission_energy_multiplier = 1.4 if (base_name in hints) else (shade_gain * 1.4)
						mi.set_surface_override_material(s, dup)
	for c in node.get_children():
		_apply_luminaire_mesh_props(c, hints, shade_hint, col, shade_gain)

func _spawn_sample_cafe_luminaires() -> void:
	_clear_dyn_luminaires()
	_spawn_luminaire("demo-table", "shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3)
	_spawn_luminaire("demo-floor", "shared_coastal_floor_lamp", Vector3(2.90, 0.0, -1.80), -0.6)
	_spawn_luminaire("demo-candle", "shared_coastal_candlestick", Vector3(-0.59, 0.76, -1.37), 0.2)
	_spawn_luminaire("demo-torch", "shared_coastal_flashlight", Vector3(-2.18, 1.056, -0.30), 1.45)

func _save_shot(filename: String) -> Image:
	var img = get_viewport().get_texture().get_image()
	img.save_jpg(bench_out_dir.path_join(filename), 0.90)
	return img

func _sample_img_box_rgb(img: Image, x0: float, y0: float, x1: float, y1: float) -> Dictionary:
	var w = img.get_width()
	var h = img.get_height()
	var ix0 = int(round(x0 * w))
	var ix1 = int(round(x1 * w))
	var iy0 = int(round(y0 * h))
	var iy1 = int(round(y1 * h))
	var sr = 0.0; var sg = 0.0; var sb = 0.0; var sy = 0.0; var cnt = 0
	for py in range(iy0, iy1):
		for px in range(ix0, ix1):
			var c = img.get_pixel(px, py).srgb_to_linear()
			sr += c.r; sg += c.g; sb += c.b
			sy += c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722
			cnt += 1
	return {
		"meanY": snapped(sy / max(1, cnt), 0.000001),
		"rgbMean": [snapped(sr / max(1, cnt), 0.000001), snapped(sg / max(1, cnt), 0.000001), snapped(sb / max(1, cnt), 0.000001)]
	}

func _summarize_perf(times_ms: Array) -> Dictionary:
	var sorted = times_ms.duplicate()
	sorted.sort()
	var n = sorted.size()
	var total = 0.0
	for v in sorted:
		total += v
	var mean_ms = total / max(1, n)
	return {
		"frames": n,
		"fps": snapped(1000.0 / max(0.001, mean_ms), 0.01),
		"meanFrameMs": snapped(mean_ms, 0.02),
		"p50Ms": snapped(sorted[int(n * 0.50)], 0.02),
		"p95Ms": snapped(sorted[int(n * 0.95)], 0.02),
		"p99Ms": snapped(sorted[int(min(n - 1, n * 0.99))], 0.02),
		"maxMs": snapped(sorted[n - 1], 0.02),
		"drawCalls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
	}

func _setup_colored_wall_box() -> void:
	buildings_root.visible = false
	_clear_dyn_luminaires()
	fixtures_on = false
	_set_weather("night")
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0, 0, 0)

	cw_root = Node3D.new()
	scene_root.add_child(cw_root)

	var make_box = func(pos: Vector3, sz: Vector3, col: Color) -> MeshInstance3D:
		var mi = MeshInstance3D.new()
		var bm = BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		var mat = StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.85
		mi.material_override = mat
		mi.position = pos
		cw_root.add_child(mi)
		return mi

	make_box.call(Vector3(0, -0.05, 0), Vector3(5, 0.1, 5), Color(0.4, 0.4, 0.4))
	make_box.call(Vector3(0, 3.05, 0), Vector3(5, 0.1, 5), Color(0.4, 0.4, 0.4))
	make_box.call(Vector3(-2.05, 1.5, 0), Vector3(0.1, 3.2, 5), Color(0.533, 0.533, 0.533)) # Neutral left receiver wall
	make_box.call(Vector3(2.05, 1.5, 0), Vector3(0.1, 3.2, 5), Color(0.4, 0.4, 0.4))
	make_box.call(Vector3(0, 1.5, 2.05), Vector3(5, 3.2, 0.1), Color(0.4, 0.4, 0.4))
	var target_wall = make_box.call(Vector3(0, 1.5, -2.05), Vector3(5, 3.2, 0.1), Color(0.863, 0.863, 0.863))
	cw_panel_mat = target_wall.material_override
	cw_occ_node = make_box.call(Vector3(-1.15, 1.1, -1.1), Vector3(0.25, 2.2, 1.4), Color(0.2, 0.27, 0.24))
	cw_occ_node.visible = false

	_spawn_luminaire("cw-torch", "shared_coastal_flashlight", Vector3(-0.6, 1.2, 0.2), PI)
	_set_camera_look(Vector3(0.8, 1.35, 1.4), Vector3(-2.0, 1.25, -0.6))

func _enter_stage(st: int) -> void:
	bench_stage = st
	stage_frames = 0
	frame_times_ms.clear()
	match st:
		1: # Cafe Day shot (SDFGI + auto-exposure)
			fixtures_on = false
			_clear_dyn_luminaires()
			_set_weather("day")
			_set_camera_look(Vector3(1.8, 1.55, 1.5), Vector3(-2.2, 1.35, -1.2))
		2: # Cafe Night 4 dynamic luminaires BEFORE move (fixed pendants OFF)
			fixtures_on = false
			_set_weather("night")
			_spawn_sample_cafe_luminaires()
			_set_camera_look(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		3: # Cafe Night 4 dynamic luminaires AFTER move (zero offline rebake!)
			for e in dyn_entries:
				match e["id"]:
					"demo-table":
						e["node"].position = Vector3(-0.59, 0.76, -1.37)
						e["node"].rotation.y = 0.9
					"demo-candle":
						e["node"].position = Vector3(1.55, 0.76, -1.03)
					"demo-floor":
						e["node"].position = Vector3(-1.45, 0.0, -1.80)
					"demo-torch":
						e["node"].position = Vector3(1.15, 0.76, -0.95)
						e["node"].rotation.y = 2.6
		4: # Weather switch hitch measurement
			fixtures_on = true
			_set_weather("day")
			weather_idx = 0
			weather_step_frames = 0
			weather_step_max_ms = 0.0
			weather_events.clear()
		5: # Solo Cafe 6-light 20s M4 Perf (fixed 2 + dynamic 4)
			fixtures_on = true
			_set_weather("night")
			_spawn_sample_cafe_luminaires()
			_set_camera_look(Vector3(-0.2, 1.52, 2.05), Vector3(0.9, 1.05, -1.35))
		6: # 3-Building Coexist (Cafe + Grocery + Lab + 3 dynamic lamps) 20s M4 Perf (Day)
			_mount_world("coastal_grocery_01", Vector3(11.5, 0.0, -1.0), 0.0, 1.0, true)
			_mount_world("rendering_lab_01", Vector3(-10.0, 0.0, -2.0), 0.0, 1.0, true)
			_clear_dyn_luminaires()
			_spawn_luminaire("co-table", "shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3)
			_spawn_luminaire("co-floor", "shared_coastal_floor_lamp", Vector3(11.5 - 2.4, 0.0, -1.0 - 1.5), 0.5)
			_spawn_luminaire("co-candle", "shared_coastal_candlestick", Vector3(-10.0 + 0.3, 0.0, -2.0 - 0.6), 0.0)
			fixtures_on = true
			_set_weather("day")
			_set_camera_look(Vector3(1.5, 2.8, 11.5), Vector3(1.0, 1.3, -1.0))
		7: # 3-Building Coexist Night 20s M4 Perf
			_set_weather("night")
		8: # Colored wall bounce + furniture occlusion test (SDFGI real surface bounce!)
			cw_idx = 0
			_setup_colored_wall_box()
			var v = cw_variants[0]
			cw_panel_mat.albedo_color = v["color"]
			cw_occ_node.visible = v["occ"]
		9: # Finish and write JSON
			var f = FileAccess.open(bench_json_path, FileAccess.WRITE)
			f.store_string(JSON.stringify(bench_report, "  ") + "\n")
			f.close()
			print("PLANB_GODOT_DONE -> ", bench_json_path)
			get_tree().quit(0)

func _process(delta: float) -> void:
	var dt_ms = delta * 1000.0
	if not is_bench:
		_process_interactive(delta)
		return

	stage_frames += 1
	match bench_stage:
		1:
			if stage_frames == 45: # let SDFGI + auto-exposure converge
				var img = _save_shot("godot-cafe-day.jpg")
				bench_report["dayCafeIndoor"] = {
					"far_wall_left": _sample_img_box_rgb(img, 0.05, 0.25, 0.28, 0.52),
					"window_view_sea_sky": _sample_img_box_rgb(img, 0.74, 0.28, 0.92, 0.60),
				}
				_enter_stage(2)
		2:
			if stage_frames == 35:
				var img = _save_shot("godot-cafe-night-before.jpg")
				bench_report["nightCafeDynBefore"] = {
					"table_lamp_floor_pool": _sample_img_box_rgb(img, 0.55, 0.65, 0.72, 0.85),
					"floor_lamp_bench_wall": _sample_img_box_rgb(img, 0.76, 0.35, 0.94, 0.62),
					"candlestick_left_table": _sample_img_box_rgb(img, 0.22, 0.56, 0.38, 0.72),
					"left_wall_indirect": _sample_img_box_rgb(img, 0.04, 0.32, 0.18, 0.60),
					"center_floor_bounce": _sample_img_box_rgb(img, 0.36, 0.74, 0.56, 0.92),
					"upper_wall_bounce": _sample_img_box_rgb(img, 0.32, 0.12, 0.62, 0.28),
				}
				_enter_stage(3)
		3:
			if stage_frames == 35:
				_save_shot("godot-cafe-night-after.jpg")
				_enter_stage(4)
		4:
			if stage_frames == 10:
				_set_weather(weather_seq[weather_idx])
				weather_step_frames = 0
				weather_step_max_ms = 0.0
			elif stage_frames > 10:
				weather_step_frames += 1
				weather_step_max_ms = max(weather_step_max_ms, dt_ms)
				if weather_step_frames >= 10:
					weather_events.append({
						"step": weather_idx,
						"toWeather": weather_seq[weather_idx],
						"maxFrameMs": snapped(weather_step_max_ms, 0.02),
					})
					weather_idx += 1
					if weather_idx >= weather_seq.size():
						bench_report["weatherSwitch"] = weather_events
						_enter_stage(5)
					else:
						_set_weather(weather_seq[weather_idx])
						weather_step_frames = 0
						weather_step_max_ms = 0.0
		5:
			# Subtle smooth camera sway matching Plan A benchmark
			camera.position.x = -0.2 + sin(stage_frames * 0.02) * 0.25
			camera.look_at(Vector3(0.9, 1.05, -1.35), Vector3.UP)
			if stage_frames > 30:
				frame_times_ms.append(dt_ms)
			if frame_times_ms.size() >= 600: # ~10-15s at high FPS
				bench_report["perfSoloCafe6Lights"] = _summarize_perf(frame_times_ms)
				print("GODOT_PERF_SOLO:", bench_report["perfSoloCafe6Lights"])
				_enter_stage(6)
		6:
			camera.position.x = 1.5 + sin(stage_frames * 0.02) * 1.2
			camera.look_at(Vector3(1.0, 1.3, -1.0), Vector3.UP)
			if stage_frames > 30:
				frame_times_ms.append(dt_ms)
			if frame_times_ms.size() >= 600:
				bench_report["perfCoexist3BldDay"] = _summarize_perf(frame_times_ms)
				print("GODOT_PERF_3BLD_DAY:", bench_report["perfCoexist3BldDay"])
				_save_shot("godot-coexist-3bld-day.jpg")
				_enter_stage(7)
		7:
			camera.position.x = 1.5 + sin(stage_frames * 0.02) * 1.2
			camera.look_at(Vector3(1.0, 1.3, -1.0), Vector3.UP)
			if stage_frames > 30:
				frame_times_ms.append(dt_ms)
			if frame_times_ms.size() >= 600:
				bench_report["perfCoexist3BldNight"] = _summarize_perf(frame_times_ms)
				print("GODOT_PERF_3BLD_NIGHT:", bench_report["perfCoexist3BldNight"])
				_enter_stage(8)
		8:
			if stage_frames == 35:
				var v = cw_variants[cw_idx]
				var img = _save_shot("godot-cw-" + v["name"] + ".jpg")
				cw_results[v["name"]] = _sample_img_box_rgb(img, 0.25, 0.30, 0.65, 0.65)
				cw_idx += 1
				if cw_idx >= cw_variants.size():
					var wY = float(cw_results["white_wall"]["meanY"])
					var dY = float(cw_results["dark_wall"]["meanY"])
					var oY = float(cw_results["white_wall_with_furniture_occluder"]["meanY"])
					var rRGB = cw_results["red_wall"]["rgbMean"]
					bench_report["coloredWallAndOcclusion"] = {
						"variants": cw_results,
						"darkDropPct": snapped(((dY - wY) / max(0.000001, wY)) * 100.0, 0.1),
						"redToGreenRatio": snapped(float(rRGB[0]) / max(0.000001, float(rRGB[1])), 0.01),
						"furnitureOcclusionDropPct": snapped(((oY - wY) / max(0.000001, wY)) * 100.0, 0.1),
					}
					print("GODOT_CW_OCC:", bench_report["coloredWallAndOcclusion"])
					_enter_stage(9)
				else:
					var nxt = cw_variants[cw_idx]
					cw_panel_mat.albedo_color = nxt["color"]
					cw_occ_node.visible = nxt["occ"]
					stage_frames = 0

func _process_interactive(delta: float) -> void:
	var spd = 3.2 * delta
	var move = Vector3.ZERO
	if Input.is_key_pressed(KEY_W): move -= camera.global_transform.basis.z
	if Input.is_key_pressed(KEY_S): move += camera.global_transform.basis.z
	if Input.is_key_pressed(KEY_A): move -= camera.global_transform.basis.x
	if Input.is_key_pressed(KEY_D): move += camera.global_transform.basis.x
	move.y = 0
	if move.length_squared() > 0.001:
		camera.position += move.normalized() * spd

func _unhandled_input(event: InputEvent) -> void:
	if is_bench:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			var order = ["day", "overcast", "night"]
			_set_weather(order[(order.find(current_weather) + 1) % order.size()])
		elif event.keycode == KEY_L:
			fixtures_on = !fixtures_on
			_set_weather(current_weather)
		elif event.keycode == KEY_ESCAPE:
			get_tree().quit(0)
