extends SceneTree

# Builds the persistent W1Room.tscn scene from formal cottage_w1_dedup.glb, luminaires.glb, and cat_domestic_tabby.glb.
# Preserves ALL walls, ceiling, floor, windows, adjacent occluders, and static furniture (ZERO occluder deletion!).
# Sets GI_MODE_STATIC on static architecture/furniture and GI_MODE_DYNAMIC on movable table lamp & cat!

func _init() -> void:
	var root = Node3D.new()
	root.name = "W1Room"
	root.set_script(load("res://w1_room.gd"))

	# 1. WorldEnvironment with physical ProceduralSkyMaterial (matches G05 Cottage)
	var we = WorldEnvironment.new()
	we.name = "WorldEnvironment"
	var env = Environment.new()
	var sky = Sky.new()
	var smat = ProceduralSkyMaterial.new()
	smat.sky_top_color = Color(0.28, 0.50, 0.80)
	smat.sky_horizon_color = Color(0.68, 0.78, 0.88)
	smat.ground_horizon_color = Color(0.55, 0.62, 0.66)
	smat.ground_bottom_color = Color(0.22, 0.28, 0.34)
	smat.sun_angle_max = 1.5
	sky.sky_material = smat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.28
	env.sdfgi_use_occlusion = true
	we.environment = env
	root.add_child(we); we.owner = root

	# 2. SunLight (BAKE_DYNAMIC so direct sun shadows remain real-time while sky/sun bounce bakes into LightmapGI!)
	var sun = DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-34.0, 26.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 2.65
	sun.shadow_enabled = true
	sun.light_bake_mode = Light3D.BAKE_DYNAMIC
	root.add_child(sun); sun.owner = root

	# 3. Formal Cottage Static Architecture + Furniture (ALL occluders intact, UV2 generated via meshes/light_baking=2)
	var cottage_ps: PackedScene = load("res://assets/glb/cottage_w1_dedup.glb")
	assert(cottage_ps != null, "Failed to load cottage_w1_dedup.glb")
	var cottage = cottage_ps.instantiate()
	cottage.name = "FormalCottage"
	root.add_child(cottage); cottage.owner = root
	var static_mesh_count = 0
	var uv2_mesh_count = 0
	for n in cottage.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var has_uv2 = false
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var arrs = mi.mesh.surface_get_arrays(0)
			if arrs.size() > Mesh.ARRAY_TEX_UV2 and arrs[Mesh.ARRAY_TEX_UV2] != null and arrs[Mesh.ARRAY_TEX_UV2].size() > 0:
				has_uv2 = true
		if has_uv2:
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			uv2_mesh_count += 1
		else:
			mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		static_mesh_count += 1
	print("W1_BUILD total_cottage_meshes=%d static_with_uv2=%d probe_lit=%d" % [static_mesh_count, uv2_mesh_count, static_mesh_count - uv2_mesh_count])

	# 4. Night Fixed Room Lights (for Night LightmapGI + real-time shadows; BAKE_DYNAMIC avoids double-counting!)
	var nf = Node3D.new()
	nf.name = "NightFixtures"
	nf.visible = false
	root.add_child(nf); nf.owner = root
	var dining_spot = SpotLight3D.new()
	dining_spot.name = "DiningPendantSpot"
	dining_spot.position = Vector3(-6.35, 4.95, -2.55)
	dining_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	dining_spot.light_color = Color(1.0, 0.82, 0.56)
	dining_spot.light_energy = 3.2
	dining_spot.spot_range = 7.5
	dining_spot.spot_angle = 72.0
	dining_spot.shadow_enabled = true
	dining_spot.light_bake_mode = Light3D.BAKE_DYNAMIC
	nf.add_child(dining_spot); dining_spot.owner = root

	var hearth_omni = OmniLight3D.new()
	hearth_omni.name = "HearthGlowOmni"
	hearth_omni.position = Vector3(-7.90, 3.15, -5.05)
	hearth_omni.light_color = Color(1.0, 0.56, 0.24)
	hearth_omni.light_energy = 2.6
	hearth_omni.omni_range = 6.5
	hearth_omni.shadow_enabled = true
	hearth_omni.light_bake_mode = Light3D.BAKE_DYNAMIC
	nf.add_child(hearth_omni); hearth_omni.owner = root

	# 5. Dynamic Movable Table Lamp (real formal assetId = shared_coastal_table_lamp, GI_MODE_DYNAMIC!)
	var lamp_root = Node3D.new()
	lamp_root.name = "DynamicTableLamp"
	lamp_root.position = Vector3(-5.15, 3.13, -1.75)
	root.add_child(lamp_root); lamp_root.owner = root
	var lum_ps: PackedScene = load("res://assets/glb/luminaires.glb")
	if lum_ps != null:
		var lum_inst = lum_ps.instantiate()
		var target_node = lum_inst.find_child("shared_coastal_table_lamp", true, false)
		if target_node == null:
			# Fallback to first table lamp child
			for ch in lum_inst.get_children():
				if "table" in ch.name.to_lower():
					target_node = ch; break
		if target_node != null:
			var dup = target_node.duplicate()
			dup.position = Vector3.ZERO
			lamp_root.add_child(dup); dup.owner = root
			for m in dup.find_children("*", "MeshInstance3D", true, false):
				m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		lum_inst.queue_free()
	var lamp_omni = OmniLight3D.new()
	lamp_omni.name = "LampOmni"
	lamp_omni.position = Vector3(0.0, 0.34, 0.0)
	lamp_omni.light_color = Color(1.0, 0.84, 0.62)
	lamp_omni.light_energy = 2.1
	lamp_omni.omni_range = 5.2
	lamp_omni.shadow_enabled = true
	lamp_omni.light_bake_mode = Light3D.BAKE_DISABLED # Purely dynamic player light!
	lamp_omni.visible = false
	lamp_root.add_child(lamp_omni); lamp_omni.owner = root

	# 6. Dynamic Cat (GI_MODE_DYNAMIC — NOT baked into static lightmap; receives LightmapGI probes!)
	var cat_ps: PackedScene = load("res://assets/glb/cat_domestic_tabby.glb")
	if cat_ps != null:
		var cat = cat_ps.instantiate()
		cat.name = "DynamicCat"
		cat.position = Vector3(-5.50, 2.68, -2.65)
		cat.rotation_degrees = Vector3(0.0, 35.0, 0.0)
		root.add_child(cat); cat.owner = root
		for m in cat.find_children("*", "MeshInstance3D", true, false):
			m.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC

	# 7. Real LightmapGI nodes (Daylight & Night)
	var lm_day = LightmapGI.new()
	lm_day.name = "LightmapGIDay"
	lm_day.quality = LightmapGI.BAKE_QUALITY_MEDIUM
	lm_day.bounces = 3
	lm_day.bounce_indirect_energy = 1.15
	lm_day.directional = true
	lm_day.use_texture_for_bounces = true
	lm_day.use_denoiser = true
	lm_day.bias = 0.001
	lm_day.texel_scale = 1.0
	lm_day.max_texture_size = 4096
	lm_day.environment_mode = LightmapGI.ENVIRONMENT_MODE_SCENE
	lm_day.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_SUBDIV_8
	root.add_child(lm_day); lm_day.owner = root

	var lm_night = LightmapGI.new()
	lm_night.name = "LightmapGINight"
	lm_night.quality = LightmapGI.BAKE_QUALITY_LOW
	lm_night.bounces = 2
	lm_night.bounce_indirect_energy = 1.0
	lm_night.directional = true
	lm_night.use_texture_for_bounces = true
	lm_night.use_denoiser = true
	lm_night.bias = 0.001
	lm_night.texel_scale = 1.0
	lm_night.max_texture_size = 2048
	lm_night.environment_mode = LightmapGI.ENVIRONMENT_MODE_CUSTOM_COLOR
	lm_night.environment_custom_color = Color(0.06, 0.09, 0.14)
	lm_night.environment_custom_energy = 0.18
	lm_night.generate_probes_subdiv = LightmapGI.GENERATE_PROBES_SUBDIV_8
	lm_night.visible = false
	root.add_child(lm_night); lm_night.owner = root

	# 8. Camera & Minimal HUD
	var cam = Camera3D.new()
	cam.name = "PlayerCamera"
	cam.fov = 62.0
	cam.current = true
	cam.position = Vector3(-3.35, 4.18, -0.35)
	root.add_child(cam); cam.owner = root

	var hud = CanvasLayer.new()
	hud.name = "HUD"
	root.add_child(hud); hud.owner = root
	var lbl = Label.new()
	lbl.name = "InfoLabel"
	lbl.position = Vector2(14, 10)
	hud.add_child(lbl); lbl.owner = root

	var ps = PackedScene.new()
	var err = ps.pack(root)
	assert(err == OK, "pack W1Room failed: " + str(err))
	err = ResourceSaver.save(ps, "res://W1Room.tscn")
	assert(err == OK, "save W1Room.tscn failed: " + str(err))
	print("W1_SCENE_SAVED res://W1Room.tscn")
	quit(0)
