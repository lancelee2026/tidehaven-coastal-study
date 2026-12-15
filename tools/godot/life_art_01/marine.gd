extends "../g34c/independent_performance.gd"
## Developer-only observation of the complete production stack and its actual active materials.

const LOCK := "c7078db8744f9509024f49be09d2f29c2f5686ec"
const HOLD_CENTER := Vector3(67.8,-25.67,60.0)
const SHALLOW := Vector3(45.2,-1.45,10.9)
var observations: Dictionary = {}
var material_defs: Dictionary = {}
var mesh_defs: Dictionary = {}
var _capture_live := false
var _clip_count := 0
var _clip_last := 0
var _clip_label := ""


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var envart: Node = app.worlds.sea_art_a02
	manifest["lifeBindings"] = {} if manifest.productionSourceSha == LOCK else app.worlds.sea_art_a03.get("life_art_01_bound")
	var expected: Dictionary = {} if manifest.productionSourceSha == LOCK or not manifest.g34cEnabled or OS.get_cmdline_user_args().has("--no-life-art-01") \
		else {"herring":6,"wreck_sand_star":2,"wreck_pencil_urchin":4,"conch":1,"cucumber":1}
	if manifest.lifeBindings != expected:
		errors.append("LIFE_ART_SCOPE_OR_REQUIRED_BINDING_MISMATCH")
	manifest["envArt01R01"] = bool(envart.get("private_bay_shoulder_r01_applied"))
	if not manifest.envArt01R01 or manifest.worldIdentity.oceanS2bMode != "MIT_FFT_128x128_2C_30HZ" \
		or manifest.worldIdentity.appCurrentWorld != "town" or not str(Engine.get_version_info().string).begins_with("4.7.2"):
		errors.append("PROTECTED_ENV_OR_OCEAN_RUNTIME_MISMATCH")
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["views"] = {}
	_data["audit"] = observations
	_data["materials"] = material_defs
	_data["meshes"] = mesh_defs
	_data["fixtures"] = travel_fixtures
	if OS.get_cmdline_user_args().has("--life-art-manual"):
		_set_marker("life_art_01_manual")
		checks.manualPlayerCamera = root.get_camera_3d() == pilot.camera
		_write_report()
		await _pause(120.0)
	elif not app.g34c_enabled:
		await _survey_move(Vector3(69.0,-25.97,60.55),HOLD_CENTER)
		_collect_phase("legacy-wreck-and-specimens")
		checks.olderEntryUnchanged = hold._fish_agents.size()==6 and _data.manifest.lifeBindings.is_empty()
	else:
		await _survey()


func _survey() -> void:
	_set_marker("life_art_01_m0_bindings")
	_collect_phase("initial")
	await _figure(Vector3(44,1.52,10.4),Vector3(47,-1.65,9.3),"reef-surface")
	await _figure(Vector3(44.1,-1.18,9.2),Vector3(48.2,-1.28,10.3),"reef-level")
	_collect_phase("shallow")
	await _figure(Vector3(47.65,-1.15,10.4),Vector3(46.8,-3.25,11.8),"reef-down")
	await _figure(Vector3(44.0,-1.62,9.8),Vector3(48.3,1.2,12.5),"reef-up")
	await _figure(Vector3(38.93,-2.63,11.28),Vector3(38.5,-2.90,10.7),"conch")
	await _figure(Vector3(40.78,-2.67,8.88),Vector3(40.3,-2.93,8.3),"cucumber")
	if app.worlds.reef_habitat._star_records.size() > 0:
		var star: Node3D = app.worlds.reef_habitat._star_records.front().node
		var at: Vector3 = star.global_position
		await _figure(at + Vector3(.58,.57,.82),at,"sand-star")
	if marine.shells.size() == 3:
		var abalone: Vector3 = marine.shells[1].contact
		var normal: Vector3 = marine.shells[1].normal
		await _figure(abalone + normal * .85 + Vector3(.33,.35,.52),abalone,"abalone")
	_collect_phase("reef-close")
	_set_marker("life_art_01_wreck_camera")
	await _figure(Vector3(69.0,-25.97,60.55), HOLD_CENTER, "herring-near")
	_collect_phase("wreck")
	_data["wreckAgents"] = hold._fish_agents.map(func(r):return {"anchor":_bare(r.base_local),
		"phase":r.phase,"speed":r.speed,"radiusX":r.radius_x,"radiusZ":r.radius_z,
		"scale":_bare(r.node.scale),"name":str(r.node.name),"actorId":str(r.node.get_path())})
	checks.sixHerring = hold._fish_agents.size() == 6
	await _figure(Vector3(70.25,-25.80,60.55), HOLD_CENTER,"herring-mid")
	await _figure(Vector3(68.97,-26.55,60.48),Vector3(68.188,-27.02,59.695),"wreck-star")
	await _figure(Vector3(70.25,-25.80,60.55),HOLD_CENTER,"herring-dynamic-view")
	await _clip("herring", 3.5)
	_write_report()
	_set_marker("life_art_01_marine_census")
	await _survey_move(Vector3(89,-7.8,24),Vector3(100,-8.6,27))
	_collect_phase("outer")
	await _survey_move(Vector3(73,-24.75,12.2),Vector3(75,-25.2,13.0))
	_collect_phase("deep-specimens")
	await _survey_move(Vector3(55,-21.5,83),Vector3(63,-22,85))
	_collect_phase("outer-canyon")
	_data["licenseLookup"] = "See static source inventory and LICENSES.md. Runtime bindings do not attest licenses."
	_write_report()


func _survey_move(eye: Vector3, look: Vector3) -> void:
	travel_fixtures.append({"kind":"read-only player camera diagnosis / census","eye":_bare(eye)})
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(eye,look,.66)
	pilot.water_mode = pilot.WaterMode.SUBMERGED if eye.y < -.1 else pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for _i in 24:
		await process_frame
	await _pause(.52)


func _figure(eye: Vector3, look: Vector3, label: String) -> void:
	await _survey_move(eye,look)
	var metrics: Array = []
	for _i in 20:
		await RenderingServer.frame_post_draw
		metrics.append(_counters())
	var environment: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	var solar: float = stream._solar
	_data.views[label] = {"screen":[root.size.x,root.size.y],"actualPlayerCamera":root.get_camera_3d()==pilot.camera,
		"eye":_bare(cam.global_position),"look":_bare(-cam.global_basis.z),"target":_bare(look),
		"fov":cam.fov,"weather":app.lighting.current_weather,"exposure":environment.tonemap_exposure,
		"depth":maxf(0.0,reef.waterline()-cam.global_position.y),"underwaterEnv":cam.environment==reef.underwater_env,
		"scuba":app.audio_env.scuba_gear_mode,"solar":solar,"readings":metrics,
		"captured":await _photo(label)}
	_write_report()


func _collect_phase(label: String) -> void:
	var world: Node = app.worlds
	var zones := {"reef-legacy":reef.ecology,"reef-stream":stream,"g25":world.sea_life,
		"g26":world.reef_habitat,"g28":hold._visual_group,"a02":world.sea_art_a02.reef_root,
		"g34a":extension,"g34b":marine,"forage":app.foraging}
	var census := {}
	for zone in zones:
		var segment: Node = zones[zone]
		if not is_instance_valid(segment):
			continue
		var rows: Array = []
		_collect_renderables(segment, rows, zone)
		census[zone] = rows
	var forage: Array = []
	for item in app.foraging.forage_nodes:
		forage.append({"id":item.get("id"),"item":item.get("item_id"),"pos":_bare(item.pos),
			"sector":item.get("sector",""),"waterId":item.get("water_id","")})
	observations[label] = {"zones":census,"forage":forage,"g25":world.sea_life.get_status(),
		"g26":world.reef_habitat.get_status(),"g34b":marine.status(),"hold":hold.get_status(),
		"streamTiles":stream.active.keys().map(func(v):return str(v))}


func _collect_renderables(node: Node, output: Array, zone: String) -> void:
	var mesh: Mesh
	var count := 1
	if node is MeshInstance3D:
		mesh = node.mesh
	elif node is MultiMeshInstance3D and node.multimesh != null:
		mesh = node.multimesh.mesh
		count = node.multimesh.instance_count if node.multimesh.visible_instance_count == -1 else node.multimesh.visible_instance_count
	if mesh != null:
		var name := str(node.name)
		if zone != "reef-stream" or not RegEx.create_from_string("(?i)(^bed|^tile|^sand|^stone|^terrain|^foam|^boulder|^shore)").search(name):
			var override: Material = node.material_override
			var parts: Array = []
			var mesh_key := str(mesh.get_instance_id())
			var needs_mesh := not mesh_defs.has(mesh_key)
			var description: Array = []
			for surface in mesh.get_surface_count():
				var authored: Material = mesh.surface_get_material(surface)
				var applied: Material = node.get_surface_override_material(surface) if node is MeshInstance3D else null
				var active: Material = node.get_active_material(surface) if node is MeshInstance3D else (override if override != null else authored)
				parts.append([_record_material(authored),_record_material(applied),_record_material(active)])
				if needs_mesh:
					var arrays: Array = mesh.surface_get_arrays(surface)
					var uv: Variant = arrays[Mesh.ARRAY_TEX_UV]
					description.append({"vertices":_array_size(arrays[Mesh.ARRAY_VERTEX]),"indices":_array_size(arrays[Mesh.ARRAY_INDEX]),
						"uv":_array_size(uv),"uvFirst":[uv[0].x,uv[0].y] if _array_size(uv)>0 else [],
						"normal":_array_size(arrays[Mesh.ARRAY_NORMAL]),"tangent":_array_size(arrays[Mesh.ARRAY_TANGENT]),
						"color":_array_size(arrays[Mesh.ARRAY_COLOR])})
			if needs_mesh:
				mesh_defs[mesh_key] = {"source":mesh.resource_path,"name":mesh.resource_name,
					"class":mesh.get_class(),"blendShapes":mesh.get_blend_shape_count() if mesh is ArrayMesh else 0,"surfaceArrays":description}
			output.append({"path":str(node.get_path()),"name":name,"mesh":mesh_key,"instanceCount":count,"visible":node.is_visible_in_tree(),
				"position":_bare(node.global_position),"range":[node.visibility_range_begin,node.visibility_range_end],
				"instanceColors":node.multimesh.use_colors if node is MultiMeshInstance3D else false,
				"override":_record_material(override),"surfaces":parts})
	for child in node.get_children():
		_collect_renderables(child,output,zone)


func _array_size(v: Variant) -> int:
	return 0 if v == null else v.size()


func _record_material(material: Material) -> String:
	if material == null:
		return ""
	var key := str(material.get_instance_id())
	if material_defs.has(key):
		return key
	var row := {"class":material.get_class(),"source":material.resource_path,"name":material.resource_name}
	if material is StandardMaterial3D:
		row.merge({"albedo":_texture(material.albedo_texture),"normal":_texture(material.normal_texture),
			"roughnessTexture":_texture(material.roughness_texture),"metallicTexture":_texture(material.metallic_texture),
			"ao":_texture(material.ao_texture),"normalEnabled":material.normal_enabled,
			"base":str(material.albedo_color),"roughness":material.roughness,"metallic":material.metallic,
			"vertexColor":material.vertex_color_use_as_albedo,"shadingMode":material.shading_mode})
	elif material is ShaderMaterial and material.shader != null:
		row["shader"]=material.shader.resource_path
		var params := {}
		for uniform in material.shader.get_shader_uniform_list():
			var pname: String = uniform.name
			var value: Variant = material.get_shader_parameter(pname)
			params[pname] = _texture(value) if value is Texture2D else str(value)
		row["parameters"] = params
	material_defs[key] = row
	return key


func _texture(t: Texture2D) -> Dictionary:
	if t == null:
		return {}
	return {"source":t.resource_path,"class":t.get_class(),"size":[t.get_width(),t.get_height()]}


func _clip(label: String,length: float) -> void:
	_clip_label = label
	_clip_count = 0
	_clip_last = 0
	_capture_live = true
	RenderingServer.frame_post_draw.connect(_video_frame)
	_set_marker("life_art_01_dynamic_" + label)
	await _pause(length)
	_capture_live = false
	RenderingServer.frame_post_draw.disconnect(_video_frame)
	_data[label+"ClipFrames"] = _clip_count


func _video_frame() -> void:
	var now := Time.get_ticks_msec()
	if not _capture_live or now-_clip_last < 100:
		return
	_clip_last = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(960,540,Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("%s-%03d.jpg" % [_clip_label,_clip_count]),.8)==OK:
		_clip_count += 1
