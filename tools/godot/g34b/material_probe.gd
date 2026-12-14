extends "develop.gd"
## Read-only comparison of the live material bindings. No change to production visuals.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	marine = app.worlds.g34b_marine
	_set_marker("g34b_g28_herring_material_read")
	await _stage(Vector3(68.4,-26.42,60.03))
	var out: Array = []
	for agent in hold._fish_agents:
		for each in agent.node.find_children("*","MeshInstance3D",true,false):
			var mesh := each as MeshInstance3D
			var authored := mesh.mesh.surface_get_material(0) as StandardMaterial3D
			var applied := mesh.material_override as ShaderMaterial
			out.append({"mesh":String(mesh.name),"originalMaterial":authored.resource_name if authored != null else "",
				"originalEmbeddedColor":authored.albedo_texture != null if authored != null else false,
				"originalHasUV":not mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV].is_empty(),
				"appliedShader":applied.shader.resource_path if applied != null else "",
				"appliedUniforms":applied.shader.get_shader_uniform_list().map(func(v):return v.name) if applied != null else []})
	_data["shelteringHerringMaterials"] = out
	checks.boundOldHerringMaterials = out.size()==6
	_set_marker("g34b_new_optics_bindings_read")
	await _stage(Vector3(47,-1.45,10))
	var mats := {}
	for id in marine.actors:
		var mi: MeshInstance3D = marine.actors[id].node
		var mat := mi.material_override as ShaderMaterial
		var color := mat.get_shader_parameter("body_color") as Texture2D
		var normal := mat.get_shader_parameter("normal_tex") as Texture2D
		mats[id] = {"shader":mat.shader.resource_path,"color":color.resource_path if color != null else "",
			"normal":normal.resource_path if normal != null else "","roughness":mat.get_shader_parameter("roughness_val")}
	_data["newMaterials"] = mats
	checks.newMaterialsBound = mats.size() == 7 and mats.values().all(func(m):return m.shader.ends_with("reef_marine_g34b.gdshader") and m.color.ends_with("color.webp"))
