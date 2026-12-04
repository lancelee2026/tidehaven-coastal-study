extends "verify_g11c01_shadows.gd"
## Single native feasibility fixture. All generated receiver meshes stay local.
const LOCAL := "res://g12b_local/"
const TARGET := "cafe_wharf"

func _prepare(rec: Dictionary) -> bool:
	var scene := Node3D.new()
	scene.name = "BakeRoom"
	scene.set_script(load(LOCAL+"editor.gd"))
	var building: Node3D = rec.node
	var bindings := {}
	for src: MeshInstance3D in rec.static_shell:
		if src.gi_mode != GeometryInstance3D.GI_MODE_STATIC or not src.mesh:
			continue
		var mesh := ArrayMesh.new()
		var opaque := true
		for i in src.mesh.get_surface_count():
			var material := src.get_active_material(i) as BaseMaterial3D
			if not material or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				opaque = false
				break
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src.mesh.surface_get_arrays(i))
			mesh.surface_set_material(i,material)
		if not opaque:
			continue
		var local := building.global_transform.affine_inverse() * src.global_transform
		if mesh.lightmap_unwrap(local,0.25) != OK:
			continue
		var path := String(building.get_path_to(src))
		var file := LOCAL+"receiver_%03d.res" % bindings.size()
		if ResourceSaver.save(mesh,file,ResourceSaver.FLAG_COMPRESS) != OK:
			scene.free()
			return false
		mesh.take_over_path(file)
		var parent: Node3D = scene
		for part in path.split("/").slice(0,-1):
			if not parent.has_node(part):
				var group := Node3D.new()
				group.name = part
				parent.add_child(group)
				group.owner = scene
			parent = parent.get_node(part)
		var receiver := MeshInstance3D.new()
		receiver.name = path.get_file()
		receiver.mesh = mesh
		receiver.transform = local
		parent.add_child(receiver)
		receiver.owner = scene
		bindings[path] = file
	for entry in game.lighting.fixed_lights:
		if entry.buildingId == TARGET and entry.light.visible:
			var lamp: Light3D = entry.light.duplicate()
			scene.add_child(lamp)
			lamp.owner = scene
			lamp.transform = building.global_transform.affine_inverse()*entry.light.global_transform
			lamp.light_bake_mode = Light3D.BAKE_DYNAMIC
	var lm := LightmapGI.new()
	lm.name = "Indirect"
	lm.quality = LightmapGI.BAKE_QUALITY_LOW
	lm.environment_mode = LightmapGI.ENVIRONMENT_MODE_DISABLED
	scene.add_child(lm)
	lm.owner = scene
	var packed := PackedScene.new()
	var ok := packed.pack(scene) == OK and ResourceSaver.save(packed,LOCAL+"room.tscn") == OK
	scene.free()
	var f := FileAccess.open(LOCAL+"bindings.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(bindings))
	print("G12B_PREP ",bindings.size()," ",ok)
	return ok and not bindings.is_empty()

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	if not opts.has("--g12-space") or not opts.has("--g10-qa-slot") or not opts.has("--g12b-dir"):
		quit(2)
		return
	output = opts[opts.find("--g12b-dir")+1]
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	game = current_scene
	viewport_rid = root.get_viewport_rid()
	await _settle(1.5)
	game._dismiss_intro("skipped")
	game.life_ui.close_all_panels()
	var rec: Dictionary = game.worlds.town.records[TARGET]
	# Godot allocates @ names for duplicate kit roots. Give the diagnostic
	# assembly deterministic paths before packing and before binding.
	for src: MeshInstance3D in rec.static_shell:
		var part: Node = src
		while part != rec.node:
			if String(part.name).begins_with("@"):
				part.name = "KitPart_%d" % part.get_index()
			part = part.get_parent()
	if opts.has("--g12b-prepare"):
		_prepare(rec)
		game.request_game_exit()
		return
	var building: Node3D = rec.node
	var original := {}
	var bindings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LOCAL+"bindings.json"))
	var data := load(LOCAL+"night.lmbake") as LightmapGIData
	if data == null or data.get_user_count() == 0:
		printerr("Missing baked receiver data")
		game.request_game_exit()
		return
	var keeper = game.residents.actors.get("cafe_keeper")
	keeper.talking = true
	keeper.rotation.y = atan2(CAFE_EYE.x-keeper.position.x,CAFE_EYE.z-keeper.position.z)
	_pose(CAFE_EYE,CAFE_LOOK)
	var env: Environment = game.lighting.env_res
	evidence["config"] = {"engine":Engine.get_version_info().string,"hash":Engine.get_version_info().hash,
		"size":str(root.size),"scale":root.scaling_3d_scale,"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"weather":game.lighting.current_weather,
		"vsync":DisplayServer.window_get_vsync_mode(),"quality":game.lighting.quality_tier,"space_a":game.worlds.space_budget.active,"fixtures":_fixture_report()}
	await _settle(5)
	await _sample("A",5)
	await _snapshot("A")
	for path in bindings:
		var mesh: MeshInstance3D = building.get_node(path)
		original[path] = mesh.mesh
		mesh.mesh = load(bindings[path])
	var lm := LightmapGI.new()
	lm.name = "Indirect"
	building.add_child(lm)
	lm.light_data = data
	var matched := 0
	for i in data.get_user_count():
		var receiver := lm.get_node_or_null(data.get_user_path(i))
		if receiver is MeshInstance3D and bindings.has(String(building.get_path_to(receiver))):
			matched += 1
	evidence["bake"] = {"users":data.get_user_count(),"matched":matched,"receivers":bindings.size(),
		"sdfgi":env.sdfgi_enabled,"lm_visible":lm.is_visible_in_tree(),"textures":data.get_lightmap_textures().size()}
	await _settle(3)
	await _sample("A_plus_baked",5)
	await _snapshot("B")
	_pose(Vector3(1.69,4.88,-15.28),Vector3(-0.12,4.99,-13.70))
	await _settle(1)
	await _snapshot("face")
	# From the cafe threshold, look along the street toward the next shop.
	_pose(Vector3(4.0,4.88,-15.1),Vector3(1.5,4.4,-22.0))
	await _settle(2)
	await _snapshot("neighbor_on")
	env.sdfgi_enabled = false
	await _settle(2)
	await _snapshot("neighbor_off")
	_pose(CAFE_EYE,CAFE_LOOK)
	lm.light_data = null
	lm.free()
	for path in original:
		building.get_node(path).mesh = original[path]
	env.sdfgi_enabled = false
	await _sample("global_off_diagnostic",5)
	env.sdfgi_enabled = true
	var last := Time.get_ticks_usec()
	var recovery: Array = []
	for i in 45:
		await process_frame
		var now := Time.get_ticks_usec()
		recovery.append((now-last)/1000.0)
		last = now
	evidence["sdfgi_reenable_frame_ms"] = recovery
	await _sample("A_restored",5)
	var f := FileAccess.open(output.path_join("native.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(evidence))
	f.close()
	game.request_game_exit()
