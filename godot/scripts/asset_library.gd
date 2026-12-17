extends RefCounted
class_name AssetLibrary

# Self-Contained glTF 2.0 / PackedScene Asset Library for TE-G02.
# - Loads 100% from res://assets/ (ZERO repo_root or developer-machine absolute paths!).
# - Prefers Godot native imported PackedScene via ResourceLoader.load() (works inside exported .pck!),
#   with in-memory GLTFDocument.append_from_buffer() fallback for unimported CLI runs.
# - NEVER silently skips a missing assetId.
# - Properly frees cached template roots on dispose() for clean reload & exit.

var catalog: Dictionary = {}
var manifest: Dictionary = {}
var _pack_roots: Array = []
var templates: Dictionary = {} # assetId -> Node3D
var import_errors: Array = []
var glass_override_mat: StandardMaterial3D
var modular_glazing: ShaderMaterial
var perf_render_01_gi_enabled: bool = true
var _perf_gi_demoted_meshes: Array[MeshInstance3D] = []

# The cottage shell and outdoor kit mount together. Retain two imported packs
# across shop visits while releasing their instance trees and physics.
const MONOLITHIC_PACK_LIMIT := 2
const DIFFUSER_LAYER := 1 << 8
var _monolithic_packs: Dictionary[String, PackedScene] = {}

func initialize() -> void:
	import_errors.clear()
	_build_shared_materials()

	var cat_txt = FileAccess.get_file_as_string("res://assets/data/catalog.json")
	catalog = JSON.parse_string(cat_txt)
	assert(catalog is Dictionary and catalog.size() > 0, "Failed to parse res://assets/data/catalog.json")

	if FileAccess.file_exists("res://assets/data/manifest.json"):
		var m_parsed = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/manifest.json"))
		if m_parsed is Dictionary:
			manifest = m_parsed

	var packs = [
		"res://assets/glb/kit.glb",
		"res://assets/glb/props.glb",
		"res://assets/glb/luminaires.glb",
	]
	for res_path in packs:
		var root_node = _load_glb_scene(res_path)
		if root_node == null:
			continue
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

	if templates.has("coastal_roof_bay"):
		_mount_roof_boarding(templates["coastal_roof_bay"])

	for aid in catalog.keys():
		if not templates.has(aid):
			var msg = "Catalog assetId missing from Godot GLB packs: " + str(aid)
			import_errors.append(msg)
			push_error(msg)

	# Optional authored replacement of an outdated template. Keep its public ID,
	# nominal meter bounds and original scene placement.
	var replacement_scenes: Dictionary = {}
	for aid in catalog:
		var row: Dictionary = catalog[aid]
		if not row.has("replacementMesh"):
			continue
		var replacement: Dictionary = row["replacementMesh"]
		var scene_path: String = replacement["scene"]
		if not replacement_scenes.has(scene_path):
			var pack := _load_glb_scene(scene_path)
			if pack != null:
				replacement_scenes[scene_path] = pack
				_pack_roots.append(pack)
		if not replacement_scenes.has(scene_path):
			continue
		var donor := replacement_scenes[scene_path].find_child(replacement["node"], true, false) as MeshInstance3D
		if donor == null or donor.mesh == null:
			push_error("Replacement mesh unavailable: " + aid)
			continue
		var replacement_root := Node3D.new()
		var visual := MeshInstance3D.new()
		visual.mesh = donor.mesh
		var extents: Array = replacement["dimensions"]
		var full_size := donor.mesh.get_aabb().size
		visual.scale = Vector3(extents[0], extents[1], extents[2]) / full_size
		replacement_root.add_child(visual)
		_pack_roots.append(replacement_root)
		templates[aid] = replacement_root

func _mount_roof_boarding(roof: Node3D) -> void:
	# Share the existing GLB's timber textures, including on a fresh import.
	var boarding := preload("res://scenes/assets/coastal_roof_boarding.tscn").instantiate()
	var deck: BoxMesh = boarding.get_node("NorthDeck").mesh
	var finish: StandardMaterial3D = deck.material
	for beam: MeshInstance3D in roof.find_children("*", "MeshInstance3D", true, false):
		var timber := beam.get_active_material(0) as StandardMaterial3D
		if timber != null and timber.resource_name == "Dark roof oak":
			finish.albedo_texture = timber.albedo_texture
			finish.normal_texture = timber.normal_texture
			break
	roof.add_child(boarding)

func _build_shared_materials() -> void:
	glass_override_mat = StandardMaterial3D.new()
	glass_override_mat.resource_name = "TE_G02_Clear_Architectural_Glass"
	glass_override_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_override_mat.albedo_color = Color(0.95, 0.99, 0.99, 0.09)
	glass_override_mat.roughness = 0.13
	glass_override_mat.metallic = 0.0
	glass_override_mat.metallic_specular = 0.48
	glass_override_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	modular_glazing = ShaderMaterial.new()
	modular_glazing.shader = preload("res://shaders/rain_window.gdshader")
	modular_glazing.render_priority = -2

func _load_glb_scene(res_path: String) -> Node3D:
	# 1. Native Godot imported PackedScene (always used in exported .pck & post-import runs!)
	if ResourceLoader.exists(res_path):
		var res = ResourceLoader.load(res_path)
		if res is PackedScene:
			var inst = res.instantiate()
			if inst is Node3D:
				return inst
	# 2. Clean in-memory buffer fallback (works even from res:// without globalize_path!)
	if not FileAccess.file_exists(res_path):
		var msg = "Missing GLB resource: " + res_path
		import_errors.append(msg)
		push_error(msg)
		return null
	var bytes = FileAccess.get_file_as_bytes(res_path)
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_buffer(bytes, "", state)
	if err != OK:
		var msg = "GLTFDocument buffer error (%d) on %s" % [err, res_path]
		import_errors.append(msg)
		push_error(msg)
		return null
	return doc.generate_scene(state)

func load_monolithic_world_glb(res_path: String, fixture_emissive_out: Array) -> Node3D:
	var pack: PackedScene = _monolithic_packs.get(res_path)
	if pack == null and ResourceLoader.exists(res_path):
		pack = ResourceLoader.load(res_path) as PackedScene
		if pack != null:
			if _monolithic_packs.size() == MONOLITHIC_PACK_LIMIT:
				_monolithic_packs.erase(_monolithic_packs.keys()[0])
			_monolithic_packs[res_path] = pack
	var root = pack.instantiate() if pack != null else _load_glb_scene(res_path)
	assert(root != null, "Failed to load monolithic world GLB: " + res_path)
	_configure_cottage_subtree(root, fixture_emissive_out)
	return root

func register_home_items() -> void:
	var models: Dictionary = preload("res://scripts/home_item_models.gd").build()
	for id in models:
		templates[id] = models[id]
		_pack_roots.append(models[id])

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
		if "spun steel shell" in nm.replace("_", " "):
			# The opaque reflector bounds the beam but should not receive the
			# co-located virtual emitter a few millimetres from its inner face.
			mi.layers = DIFFUSER_LAYER
		var is_glass = false
		var is_foliage = false
		var is_diffuse_shade = false
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat = mi.get_active_material(s)
				if mat == null:
					continue
				var mname = mat.resource_name.to_lower()
				if "glazing" in nm or ("glass" in mname and not ("opal" in mname or "bulb" in mname or "lens" in mname or "jar" in mname or "bottle" in mname)):
					is_glass = true
					mi.set_surface_override_material(s, modular_glazing)
				elif mat is StandardMaterial3D and ("opal globe" in nm or "opal glass" in mname):
					is_diffuse_shade = true
					mi.set_meta("diffuse_fixture_shade", true)
					mi.layers = DIFFUSER_LAYER
					var shade: StandardMaterial3D = mat.duplicate()
					shade.roughness = maxf(shade.roughness, 0.65)
					shade.albedo_color = Color(0.62, 0.56, 0.47)
					shade.metallic_specular = 0.20
					shade.backlight_enabled = true
					shade.backlight = Color(0.10, 0.075, 0.055)
					shade.emission = Color.html("#ffe9d5")
					mi.set_surface_override_material(s, shade)
				elif "foliage" in nm or "leaf" in mname or "grass" in nm or "olive" in nm:
					is_foliage = true
					if mat is StandardMaterial3D:
						var fm: StandardMaterial3D = mat.duplicate()
						fm.cull_mode = BaseMaterial3D.CULL_DISABLED
						fm.emission_enabled = false
						fm.metallic_specular = 0.28
						if fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
							fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							fm.alpha_scissor_threshold = 0.50
						mi.set_surface_override_material(s, fm)
				elif uv_repeat is Array and uv_repeat.size() >= 2 and mat is StandardMaterial3D:
					var um: StandardMaterial3D = mat.duplicate()
					um.uv1_scale = Vector3(float(uv_repeat[0]), float(uv_repeat[1]), 1.0)
					mi.set_surface_override_material(s, um)

		if is_glass or is_diffuse_shade:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC if (is_static_gi and not is_foliage) else GeometryInstance3D.GI_MODE_DYNAMIC
	for child in node.get_children():
		_configure_subtree(child, is_static_gi, uv_repeat)

func _configure_cottage_subtree(node: Node, fixture_emissive_out: Array) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var nm = mi.name.to_lower()
		var is_glass = false
		var is_fixture_emit = false
		var is_curtain = false
		var is_ground = ("ground" in nm or "far meadow" in nm or "cove and intertidal" in nm)
		var is_door_or_prop = ("door" in nm or "pocket" in nm or "chair" in nm or "cup" in nm or "book" in nm or "kettle" in nm or "aspidistra" in nm)
		var toks := nm.replace("|", " ").replace("_", " ").strip_edges().split(" ", false)
		var cat_tok: String = toks[0] if toks.size() > 0 else ""
		var is_non_structural_prop := (
			cat_tok in ["furniture", "collected", "botanical", "a3", "a5", "a6", "a87"]
			or (cat_tok == "a85" and not ("shutter" in nm or "masonry" in nm or "chimney" in nm or "wall" in nm or "mantel" in nm))
		)
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat = mi.get_active_material(s)
				if mat == null:
					continue
				var mname = mat.resource_name.to_lower()
				if "casement glass" in mname or "casement glass" in nm:
					is_glass = true
					mi.set_surface_override_material(s, glass_override_mat)
				elif mname.begins_with("a5 light") or mname.begins_with("a85 light") or mname == "a5 bedside linen" or mname == "glass lamp":
					is_fixture_emit = true
					if mat is StandardMaterial3D:
						var em: StandardMaterial3D = mat.duplicate()
						em.emission_enabled = true
						em.emission = Color.html("#ffe2c1")
						em.emission_energy_multiplier = 0.0
						mi.set_surface_override_material(s, em)
						fixture_emissive_out.append({
							"mat": em,
							"nightEnergy": 0.20 if "linen" in mname else (0.35 if "glass lamp" == mname else 0.82),
						})
				elif "curtain" in nm or "curtains_open" in mname:
					is_curtain = true
					if mat is StandardMaterial3D:
						var cm: StandardMaterial3D = mat.duplicate()
						cm.cull_mode = BaseMaterial3D.CULL_DISABLED
						mi.set_surface_override_material(s, cm)
				elif "leaves" in mname or "leaf" in mname or "vine" in mname or "aspidistra" in nm:
					if mat is StandardMaterial3D:
						var fm: StandardMaterial3D = mat.duplicate()
						fm.cull_mode = BaseMaterial3D.CULL_DISABLED
						if fm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
							fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							fm.alpha_scissor_threshold = 0.45
						mi.set_surface_override_material(s, fm)
		if is_glass:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		elif is_fixture_emit or is_curtain:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if is_ground else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if is_door_or_prop:
				mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
			elif is_non_structural_prop:
				_perf_gi_demoted_meshes.append(mi)
				mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC if perf_render_01_gi_enabled else GeometryInstance3D.GI_MODE_STATIC
			else:
				mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	for child in node.get_children():
		_configure_cottage_subtree(child, fixture_emissive_out)

func set_perf_render_01_gi_runtime(enabled: bool) -> void:
	perf_render_01_gi_enabled = enabled
	var target_mode := GeometryInstance3D.GI_MODE_DYNAMIC if enabled else GeometryInstance3D.GI_MODE_STATIC
	for mi in _perf_gi_demoted_meshes:
		if is_instance_valid(mi):
			mi.gi_mode = target_mode

func dispose() -> void:
	_perf_gi_demoted_meshes.clear()
	_monolithic_packs.clear()
	templates.clear()
	for r in _pack_roots:
		if is_instance_valid(r):
			r.free()
	_pack_roots.clear()
	glass_override_mat = null
	modular_glazing = null
