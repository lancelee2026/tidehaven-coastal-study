extends RefCounted
class_name AssetLibrary

# Strictly validated glTF 2.0 Asset Library for TE-G01.
# - Loads sanitized GLBs from res://assets/glb/ (zero developer-machine absolute paths).
# - NEVER silently skips a missing assetId: fails loudly with error log + assertion.
# - Properly frees prototype roots on dispose() -> zero leaked RIDs/ObjectDBs at exit.

var repo_root: String = ""
var catalog: Dictionary = {}
var _pack_roots: Array = []
var templates: Dictionary = {} # assetId -> Node3D
var import_errors: Array = []

func initialize(p_repo_root: String) -> void:
	repo_root = p_repo_root
	var cat_path = repo_root.path_join("web/assets/te01/catalog.json")
	catalog = JSON.parse_string(FileAccess.get_file_as_string(cat_path))
	assert(catalog is Dictionary and catalog.size() > 0, "Failed to parse catalog.json: " + cat_path)

	var packs = [
		"res://assets/glb/kit.glb",
		"res://assets/glb/props.glb",
		"res://assets/glb/luminaires.glb",
	]
	for res_path in packs:
		var abs_path = ProjectSettings.globalize_path(res_path)
		if not FileAccess.file_exists(abs_path):
			var msg = "Missing sanitized GLB pack: " + abs_path
			import_errors.append(msg)
			push_error(msg)
			continue
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		var err = doc.append_from_file(abs_path, state)
		if err != OK:
			var msg = "GLTFDocument load error (%d) on %s" % [err, res_path]
			import_errors.append(msg)
			push_error(msg)
			continue
		var root_node = doc.generate_scene(state)
		_pack_roots.append(root_node)
		for child in root_node.get_children():
			var aid: String = child.name
			if child.has_meta("extras"):
				var ex = child.get_meta("extras")
				if ex is Dictionary and ex.has("assetId"):
					aid = str(ex["assetId"])
			if templates.has(aid):
				import_errors.append("Duplicate assetId across packs: " + aid)
			templates[aid] = child

	# Strict catalog completeness verification (ZERO silent skips!)
	for aid in catalog.keys():
		if not templates.has(aid):
			var msg = "Catalog assetId missing from Godot GLB packs: " + str(aid)
			import_errors.append(msg)
			push_error(msg)

func has_asset(asset_id: String) -> bool:
	return templates.has(asset_id)

func instantiate(asset_id: String, is_static_gi: bool, uv_repeat = null) -> Node3D:
	if not templates.has(asset_id):
		var msg = "FATAL: Unknown assetId requested (zero silent skip policy): " + asset_id
		push_error(msg)
		assert(false, msg)
		return null
	var copy: Node3D = templates[asset_id].duplicate()
	copy.set_meta("assetId", asset_id)
	_configure_subtree(copy, is_static_gi, uv_repeat)
	return copy

func _configure_subtree(node: Node, is_static_gi: bool, uv_repeat) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var nm = mi.name.to_lower()
		var is_glass = false
		var is_foliage = false
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat = mi.get_active_material(s)
				if mat == null:
					continue
				var mname = mat.resource_name.to_lower()
				if "glazing" in nm or ("glass" in mname and not ("opal" in mname or "bulb" in mname or "lens" in mname or "jar" in mname or "bottle" in mname)):
					is_glass = true
					var gm = StandardMaterial3D.new()
					gm.resource_name = "TE_G01_Clear_Architectural_Glass"
					# Alpha-blended physical Fresnel clear glass:
					# Godot preserves 100% specular reflection on alpha materials so night
					# box-projected ReflectionProbe reflections remain crisp without frosting daylight!
					gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					gm.albedo_color = Color(0.95, 0.99, 0.99, 0.09)
					gm.roughness = 0.025
					gm.metallic = 0.04
					gm.metallic_specular = 0.95
					gm.clearcoat_enabled = true
					gm.clearcoat = 0.85
					gm.clearcoat_roughness = 0.03
					gm.cull_mode = BaseMaterial3D.CULL_DISABLED
					mi.set_surface_override_material(s, gm)
				elif "foliage" in nm or "leaf" in mname or "grass" in nm or "olive" in nm:
					is_foliage = true
					if mat is StandardMaterial3D:
						var fm: StandardMaterial3D = mat.duplicate()
						fm.cull_mode = BaseMaterial3D.CULL_DISABLED
						if fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
							fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							fm.alpha_scissor_threshold = 0.50
						mi.set_surface_override_material(s, fm)
				elif uv_repeat is Array and uv_repeat.size() >= 2 and mat is StandardMaterial3D:
					var um: StandardMaterial3D = mat.duplicate()
					um.uv1_scale = Vector3(float(uv_repeat[0]), float(uv_repeat[1]), 1.0)
					mi.set_surface_override_material(s, um)

		if is_glass:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			# Explicitly distinguish static shell (contributes to SDFGI/VoxelGI) vs movable/foliage (receives GI dynamically)
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if (is_static_gi and not is_foliage) else GeometryInstance3D.GI_MODE_DYNAMIC
	for child in node.get_children():
		_configure_subtree(child, is_static_gi, uv_repeat)

func dispose() -> void:
	templates.clear()
	for r in _pack_roots:
		if is_instance_valid(r):
			r.free()
	_pack_roots.clear()
