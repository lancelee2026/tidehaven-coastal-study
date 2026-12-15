extends Node3D
class_name ReefG26Habitat

## TE-G26-REEF-HABITAT-PRODUCTION: Opt-in (--g26-reef-habitat) shallow reef ecological habitat
## and layered underwater landscape module, mounted cleanly on top of G25 (--g25-sea-life).
##
## Strictly reuses verified local & historical CC0-1.0 assets:
##  - Local reef-canyon-ecology.glb: Smithsonian Acropora branching & Goniastrea massive corals,
##    seagrass border tufts, and tall drop-off kelp ribbons.
##  - Local CoastWorldStream.rock_profiles + stone_mat: tiered limestone terraces & drop-off rim.
##  - Local pacific-herring.glb: drop-off rim shimmering baitball with blend-shape tail swimming.
##  - Extracted bluetime@72c124f6 CC0-1.0: Palette Surgeonfish (Blue Tang) reef schools,
##    Grab3D Clownfish symbiotic clusters over G25 Bubble-tip Anemones, Sand Sea Stars,
##    and Slate-pencil Sea Urchins tucked into rock crevices.
##  - Enables bounded organic tissue polish on G25 anemones (zero change when G26 is OFF).
##  - Strictly non-persistent (zero save schema changes), distance & above-water budgeted.

const CONFIG_PATH := "res://assets/data/reef_habitat_g26.json"
const ECOLOGY_GLB_PATH := "res://assets/reef/reef-canyon-ecology.glb"
const HERRING_GLB_PATH := "res://assets/reef/pacific-herring.glb"
const BRANCHING_TEX_PATH := "res://assets/reef/branching-color.webp"
const MASSIVE_TEX_PATH := "res://assets/reef/massive-color.webp"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"
const TISSUE_PATH := "res://assets/reef/living-tissue-atlas.jpg"

const TANG_GLB_PATH := "res://assets/reef/blue_tang_cc0.glb"
const TANG_TEX_PATH := "res://assets/reef/tang_albedo_cc0.webp"
const CLOWN_GLB_PATH := "res://assets/reef/clownfish_cc0.glb"
const CLOWN_TEX_PATH := "res://assets/reef/clownfish_albedo_cc0.webp"
const STAR_GLB_PATH := "res://assets/reef/sand_star_cc0.glb"
const STAR_TEX_PATH := "res://assets/reef/star_albedo_cc0.webp"
const URCHIN_GLB_PATH := "res://assets/reef/pencil_urchin_cc0.glb"
const URCHIN_TEX_PATH := "res://assets/reef/urchin_albedo_cc0.webp"

const CORAL_SHADER_PATH := "res://shaders/reef_coral_g26.gdshader"
const FISH_SHADER_PATH := "res://shaders/reef_fish_g26.gdshader"
const FOLIAGE_SHADER_PATH := "res://shaders/reef_foliage.gdshader"

var config: Dictionary = {}
var world_loader = null
var coast_stream = null
var sea_life = null

var waterline := 0.034
var anchor_xz := Vector2(42.5, 10.5)
var active_radius_m := 90.0
var suspend_radius_m := 104.0
var above_water_hide_margin := 1.15

var budget_active := true
var life_art_02_enabled := false
var paused := false
var _stopping := false
var _la02_rock_queries := 0
var _la02_fish_updates := 0

# LIFE-ART-02 (OP-16): Strictly bounded O(1) lazy rock-roof cache over the shallow reef habitat (~15 KiB fixed).
const ROOF_X0 := 24.0
const ROOF_Z0 := -2.0
const ROOF_STEP := 0.5
const ROOF_NX := 72 # X in [24.0 .. 59.5]
const ROOF_NZ := 52 # Z in [-2.0 .. 23.5]
var _rock_roof_cache := PackedFloat32Array()
var _rock_roof_cached_cells := 0
var _sim_time := 0.0
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)
var _last_dist_m := 0.0
var _last_above_water_hidden := false
var _props_grounded := false

var terraces_root: Node3D = null
var corals_root: Node3D = null
var flora_root: Node3D = null
var benthic_root: Node3D = null
var fish_root: Node3D = null

var _focus_tex: Texture2D = null
var _shader_mats: Array[ShaderMaterial] = []
var _fish_mats: Array[ShaderMaterial] = []

var _terrace_rock_count := 0
var _coral_records: Array = [] # [{kind, mmi, idx, spec, grounded}]
var _branching_mmi: MultiMeshInstance3D = null
var _massive_mmi: MultiMeshInstance3D = null
var _seagrass_count := 0
var _kelp_count := 0
var _star_records: Array = []
var _urchin_records: Array = []

var _tang_mmi: MultiMeshInstance3D = null
var _tang_fish: Array = []
var _clown_mmi: MultiMeshInstance3D = null
var _clown_fish: Array = []
var _herring_nodes: Array[MeshInstance3D] = []
var _herring_state: Array = []
var _herring_spec: Dictionary = {}


func setup(p_world_loader) -> void:
	world_loader = p_world_loader
	coast_stream = p_world_loader.reef_water.g20_stream if (p_world_loader != null and p_world_loader.reef_water != null) else null
	sea_life = p_world_loader.sea_life if p_world_loader != null else null

	if not FileAccess.file_exists(CONFIG_PATH):
		push_error("G26 reef_habitat_g26.json missing")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not (parsed is Dictionary):
		push_error("G26 reef_habitat_g26.json invalid")
		return
	config = parsed

	waterline = float(config.get("waterline", 0.034))
	var anc: Array = config.get("anchorXZ", [42.5, 10.5])
	anchor_xz = Vector2(float(anc[0]), float(anc[1]))
	var b: Dictionary = config.get("budget", {})
	active_radius_m = float(b.get("activeRadiusM", 90.0))
	suspend_radius_m = float(b.get("suspendRadiusM", 104.0))
	above_water_hide_margin = float(b.get("aboveWaterHideMarginM", 1.15))

	_focus_tex = load(FOCUS_ATLAS_PATH) as Texture2D
	_reset_rock_roof_cache()

	_build_terraces()
	_build_corals_and_flora()
	_build_benthic_accents()
	_build_tropical_fish_and_herring()
	_apply_anemone_organic_polish()
	update_sun(_solar, _sun)


func _sample_bed(wx: float, wz: float) -> float:
	if coast_stream != null and is_instance_valid(coast_stream) and coast_stream.has_method("sample_world_height"):
		return float(coast_stream.sample_world_height(wx, wz))
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return -3.0


func _sample_bed_normal(wx: float, wz: float) -> Vector3:
	var eps := 0.35
	var hx1 := _sample_bed(wx + eps, wz)
	var hx0 := _sample_bed(wx - eps, wz)
	var hz1 := _sample_bed(wx, wz + eps)
	var hz0 := _sample_bed(wx, wz - eps)
	return Vector3(hx0 - hx1, 2.0 * eps, hz0 - hz1).normalized()


static func _quat_from_up_to(target_n: Vector3) -> Quaternion:
	var n := target_n.normalized()
	var d := Vector3.UP.dot(n)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		return Quaternion(Vector3.RIGHT, PI)
	return Quaternion(Vector3.UP.cross(n).normalized(), acos(clampf(d, -1.0, 1.0)))


func _extract_first_mesh(scene_path: String, preferred_name := "") -> Mesh:
	if not ResourceLoader.exists(scene_path):
		return null
	var pack := load(scene_path) as PackedScene
	if pack == null:
		return null
	var inst := pack.instantiate()
	var found: Mesh = null
	if preferred_name != "":
		var target := inst.find_child(preferred_name, true, false)
		if target is MeshInstance3D and target.mesh != null:
			found = target.mesh
	if found == null:
		var stack: Array[Node] = [inst]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			if n is MeshInstance3D and n.mesh != null:
				found = n.mesh
				break
			for c in n.get_children():
				stack.append(c)
	inst.free()
	return found


func _make_coral_material(tex_path: String, rough := 0.84, spec := 0.16, flip_v := false) -> ShaderMaterial:
	var shader := load(CORAL_SHADER_PATH) as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	var tex := load(tex_path) as Texture2D
	if tex != null:
		mat.set_shader_parameter("albedo_tex", tex)
	if _focus_tex != null:
		mat.set_shader_parameter("focus_atlas", _focus_tex)
	mat.set_shader_parameter("waterline", waterline)
	mat.set_shader_parameter("roughness_val", rough)
	mat.set_shader_parameter("specular_val", spec)
	mat.set_shader_parameter("flip_v", flip_v)
	mat.set_shader_parameter("solar_weight", _solar)
	mat.set_shader_parameter("sun_direction", _sun)
	_shader_mats.append(mat)
	return mat


func _build_terraces() -> void:
	terraces_root = Node3D.new()
	terraces_root.name = "G26ReefTerraces"
	add_child(terraces_root)
	if coast_stream == null or not is_instance_valid(coast_stream):
		return
	var profiles: Array = coast_stream.rock_profiles
	var stone_mat: Material = coast_stream.stone_mat
	if profiles.is_empty():
		return

	for cluster in config.get("reefTerraces", []):
		var cid := str(cluster.get("id", "terrace"))
		var idx := 0
		for spec in cluster.get("rocks", []):
			var pidx := int(spec.get("profile", 0)) % profiles.size()
			var rx := float(spec.get("x", 40.0))
			var rz := float(spec.get("z", 10.0))
			var sc_a: Array = spec.get("scale", [2.0, 1.3, 1.6])
			var sz := Vector3(float(sc_a[0]), float(sc_a[1]), float(sc_a[2]))
			var yaw := float(spec.get("yaw", 0.0))
			var embed := float(spec.get("embed", 0.36))
			var bed_y := _sample_bed(rx, rz)
			var pos := Vector3(rx, bed_y + sz.y * (0.50 - embed), rz)

			var mi := MeshInstance3D.new()
			mi.name = "%s_%d" % [cid, idx]
			mi.mesh = profiles[pidx]
			if stone_mat != null:
				mi.material_override = stone_mat
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(sz), pos)
			terraces_root.add_child(mi)

			var faces := mi.mesh.get_faces()
			for k in faces.size():
				faces[k] = mi.transform * faces[k]
			var shape := ConcavePolygonShape3D.new()
			shape.set_faces(faces)
			var body := StaticBody3D.new()
			body.name = "%s_Body_%d" % [cid, idx]
			body.collision_layer = 3
			body.collision_mask = 0
			body.set_meta("surface_type", "terrain")
			body.set_meta("g26_terrace", cid)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			terraces_root.add_child(body)
			_terrace_rock_count += 1
			idx += 1


func _build_corals_and_flora() -> void:
	corals_root = Node3D.new()
	corals_root.name = "G26Corals"
	add_child(corals_root)

	flora_root = Node3D.new()
	flora_root.name = "G26Flora"
	add_child(flora_root)

	var pack := load(ECOLOGY_GLB_PATH) as PackedScene
	if pack == null:
		push_warning("G26 reef-canyon-ecology.glb missing")
		return
	var src := pack.instantiate()
	var proto: Dictionary = {}
	for child in src.get_children():
		if not (child is MeshInstance3D) or child.mesh == null or child.mesh.get_surface_count() == 0:
			continue
		var sm: Material = child.mesh.surface_get_material(0)
		if sm == null:
			continue
		var kind := str(sm.resource_name)
		if kind in ["branching", "massive", "seagrass", "kelp"] and not proto.has(kind):
			proto[kind] = child.mesh
	src.free()

	# 1. Smithsonian CC0 Acropora branching & Goniastrea massive corals (batched via MultiMesh)
	var b_specs: Array = []
	var m_specs: Array = []
	for spec in config.get("corals", []):
		if str(spec.get("kind", "")) == "massive":
			m_specs.append(spec)
		else:
			b_specs.append(spec)

	if proto.has("branching") and not b_specs.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = proto["branching"]
		mm.instance_count = b_specs.size()
		_branching_mmi = MultiMeshInstance3D.new()
		_branching_mmi.name = "BranchingCorals"
		_branching_mmi.multimesh = mm
		_branching_mmi.material_override = _make_coral_material(BRANCHING_TEX_PATH, 0.86, 0.14, false)
		_branching_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_branching_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_branching_mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(36.0, 12.0, 30.0))
		corals_root.add_child(_branching_mmi)
		for i in b_specs.size():
			_place_coral_instance(_branching_mmi, i, b_specs[i], "branching")

	if proto.has("massive") and not m_specs.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = proto["massive"]
		mm.instance_count = m_specs.size()
		_massive_mmi = MultiMeshInstance3D.new()
		_massive_mmi.name = "MassiveCorals"
		_massive_mmi.multimesh = mm
		_massive_mmi.material_override = _make_coral_material(MASSIVE_TEX_PATH, 0.88, 0.12, false)
		_massive_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_massive_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_massive_mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(36.0, 12.0, 30.0))
		corals_root.add_child(_massive_mmi)
		for i in m_specs.size():
			_place_coral_instance(_massive_mmi, i, m_specs[i], "massive")

	# 2. Intentional edge-framing seagrass borders & reef drop-off tall kelp ribbons
	var foliage_shader := load(FOLIAGE_SHADER_PATH) as Shader
	var tissue := load(TISSUE_PATH) as Texture2D
	if foliage_shader != null:
		if proto.has("seagrass"):
			var sg_specs: Array = config.get("seagrassBorders", [])
			if not sg_specs.is_empty():
				var sg_mesh: Mesh = proto["seagrass"]
				var sg_mat := ShaderMaterial.new()
				sg_mat.shader = foliage_shader
				sg_mat.set_shader_parameter("focus_atlas", _focus_tex)
				sg_mat.set_shader_parameter("tissue", tissue)
				sg_mat.set_shader_parameter("blade_height", sg_mesh.get_aabb().size.y)
				sg_mat.set_shader_parameter("broad_frond", false)
				sg_mat.set_shader_parameter("waterline", waterline)
				sg_mat.set_shader_parameter("solar_weight", _solar)
				sg_mat.set_shader_parameter("sun_direction", _sun)
				_shader_mats.append(sg_mat)

				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = sg_mesh
				mm.instance_count = sg_specs.size()
				for i in sg_specs.size():
					var s: Dictionary = sg_specs[i]
					var sx := float(s["x"])
					var sz := float(s["z"])
					var sy := _sample_bed(sx, sz) - 0.06
					var sc := float(s.get("scale", 0.85))
					var tr := Transform3D(Basis(Vector3.UP, float(s.get("yaw", 0.0))).scaled_local(Vector3(sc, sc * 0.92, sc)), Vector3(sx, sy, sz))
					mm.set_instance_transform(i, tr)
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "SeagrassBorders"
				mmi.multimesh = mm
				mmi.material_override = sg_mat
				mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flora_root.add_child(mmi)
				_seagrass_count = sg_specs.size()

		if proto.has("kelp"):
			var k_specs: Array = config.get("dropoffKelp", [])
			if not k_specs.is_empty():
				var k_mesh: Mesh = proto["kelp"]
				var k_mat := ShaderMaterial.new()
				k_mat.shader = foliage_shader
				k_mat.set_shader_parameter("focus_atlas", _focus_tex)
				k_mat.set_shader_parameter("tissue", tissue)
				k_mat.set_shader_parameter("blade_height", k_mesh.get_aabb().size.y)
				k_mat.set_shader_parameter("broad_frond", true)
				k_mat.set_shader_parameter("waterline", waterline)
				k_mat.set_shader_parameter("solar_weight", _solar)
				k_mat.set_shader_parameter("sun_direction", _sun)
				_shader_mats.append(k_mat)

				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = k_mesh
				mm.instance_count = k_specs.size()
				var kh := maxf(0.5, k_mesh.get_aabb().size.y)
				for i in k_specs.size():
					var s: Dictionary = k_specs[i]
					var kx := float(s["x"])
					var kz := float(s["z"])
					var ky := _sample_bed(kx, kz) - 0.08
					var sc := float(s.get("scale", 0.85))
					var max_sc_y := clampf((waterline - 0.65 - ky) / kh, 0.25, sc * 1.15)
					var tr := Transform3D(Basis(Vector3.UP, float(s.get("yaw", 0.0))).scaled_local(Vector3(sc, max_sc_y, sc)), Vector3(kx, ky, kz))
					mm.set_instance_transform(i, tr)
				var mmi := MultiMeshInstance3D.new()
				mmi.name = "DropoffKelp"
				mmi.multimesh = mm
				mmi.material_override = k_mat
				mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				flora_root.add_child(mmi)
				_kelp_count = k_specs.size()


func _place_coral_instance(mmi: MultiMeshInstance3D, idx: int, spec: Dictionary, kind: String) -> void:
	var cx := float(spec["x"])
	var cz := float(spec["z"])
	var cy := _sample_bed(cx, cz) - 0.06
	var sc := float(spec.get("scale", 0.85))
	var yaw := float(spec.get("yaw", 0.0))
	var t_a: Array = spec.get("tint", [1.0, 0.9, 0.8])
	var tr := Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * sc), Vector3(cx, cy, cz))
	mmi.multimesh.set_instance_transform(idx, tr)
	mmi.multimesh.set_instance_custom_data(idx, Color(float(t_a[0]), float(t_a[1]), float(t_a[2]), 1.0))
	_coral_records.append({"kind": kind, "mmi": mmi, "idx": idx, "spec": spec, "grounded": false})


func _build_benthic_accents() -> void:
	benthic_root = Node3D.new()
	benthic_root.name = "G26BenthicAccents"
	add_child(benthic_root)

	# 1. Sand Sea Stars on open sandy pockets
	var star_mesh := _extract_first_mesh(STAR_GLB_PATH, "SandSeaStar")
	if star_mesh != null:
		var star_mat := _make_coral_material(STAR_TEX_PATH, 0.80, 0.16, false)
		var idx := 0
		for spec in config.get("sandStars", []):
			var sx := float(spec["x"])
			var sz := float(spec["z"])
			var sy := _sample_bed(sx, sz) + 0.008
			var nrm := _sample_bed_normal(sx, sz)
			var sc := float(spec.get("scale", 0.40))
			var yaw := float(spec.get("yaw", 0.0))
			var mi := MeshInstance3D.new()
			mi.name = "SandStar_%02d" % idx
			mi.mesh = star_mesh
			mi.material_override = star_mat
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.position = Vector3(sx, sy, sz)
			mi.quaternion = _quat_from_up_to(nrm) * Quaternion(Vector3.UP, yaw)
			mi.scale = Vector3.ONE * sc
			benthic_root.add_child(mi)
			_star_records.append({"node": mi, "spec": spec})
			idx += 1

	# 2. Slate-pencil Sea Urchins tucked into rock crevices (raycast-aligned after physics ticks)
	var urchin_mesh := _extract_first_mesh(URCHIN_GLB_PATH, "PencilUrchin")
	if urchin_mesh != null:
		var urchin_mat := _make_coral_material(URCHIN_TEX_PATH, 0.72, 0.22, false)
		var idx := 0
		for spec in config.get("pencilUrchins", []):
			var ux := float(spec["x"])
			var uz := float(spec["z"])
			var uy := _sample_bed(ux, uz)
			var sc := float(spec.get("scale", 1.0))
			var yaw := float(spec.get("yaw", 0.0))
			var mi := MeshInstance3D.new()
			mi.name = "PencilUrchin_%02d" % idx
			mi.mesh = urchin_mesh
			mi.material_override = urchin_mat
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.position = Vector3(ux, uy, uz)
			mi.rotation.y = yaw
			mi.scale = Vector3.ONE * sc
			benthic_root.add_child(mi)
			_urchin_records.append({"node": mi, "spec": spec, "grounded": false})
			idx += 1


func _ground_corals_and_urchins() -> void:
	if _props_grounded or not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var any_hit := false

	for rec in _coral_records:
		var spec: Dictionary = rec["spec"]
		var cx := float(spec["x"])
		var cz := float(spec["z"])
		var sc := float(spec.get("scale", 0.85))
		var yaw := float(spec.get("yaw", 0.0))
		var ray := PhysicsRayQueryParameters3D.create(Vector3(cx, waterline - 0.15, cz), Vector3(cx, -18.0, cz), 3)
		ray.collide_with_areas = false
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"].normalized()
			# Corals grow largely upward with gentle rock-slope lean (blend 35% rock normal + 65% UP)
			var grow_up := hn.lerp(Vector3.UP, 0.65).normalized()
			var embed := (0.14 if str(rec["kind"]) == "massive" else 0.08) * sc
			var basis := Basis(_quat_from_up_to(grow_up) * Quaternion(Vector3.UP, yaw)).scaled_local(Vector3.ONE * sc)
			var mmi: MultiMeshInstance3D = rec["mmi"]
			mmi.multimesh.set_instance_transform(int(rec["idx"]), Transform3D(basis, hp - grow_up * embed))
			rec["grounded"] = true
			any_hit = true

	for rec in _urchin_records:
		var spec: Dictionary = rec["spec"]
		var ux := float(spec["x"])
		var uz := float(spec["z"])
		var sc := float(spec.get("scale", 1.0))
		var yaw := float(spec.get("yaw", 0.0))
		var ray := PhysicsRayQueryParameters3D.create(Vector3(ux, waterline - 0.15, uz), Vector3(ux, -18.0, uz), 3)
		ray.collide_with_areas = false
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			var hn: Vector3 = hit["normal"].normalized()
			var mi: MeshInstance3D = rec["node"]
			mi.position = hp - hn * 0.018
			mi.quaternion = _quat_from_up_to(hn) * Quaternion(Vector3.UP, yaw)
			mi.scale = Vector3.ONE * sc
			rec["grounded"] = true
			any_hit = true

	if any_hit:
		_props_grounded = true


func _build_tropical_fish_and_herring() -> void:
	fish_root = Node3D.new()
	fish_root.name = "G26TropicalFish"
	add_child(fish_root)

	var fish_shader := load(FISH_SHADER_PATH) as Shader

	# 1. Palette Surgeonfish / Blue Tang reef schools (batched single MultiMeshInstance3D)
	var tang_mesh := _extract_first_mesh(TANG_GLB_PATH, "BlueTang")
	if tang_mesh != null and fish_shader != null:
		var tang_mat := ShaderMaterial.new()
		tang_mat.shader = fish_shader
		tang_mat.set_shader_parameter("albedo_tex", load(TANG_TEX_PATH))
		tang_mat.set_shader_parameter("focus_atlas", _focus_tex)
		tang_mat.set_shader_parameter("waterline", waterline)
		tang_mat.set_shader_parameter("swim_amp", 0.21)
		tang_mat.set_shader_parameter("roughness_val", 0.36)
		tang_mat.set_shader_parameter("specular_val", 0.48)
		_shader_mats.append(tang_mat)
		_fish_mats.append(tang_mat)

		for s_spec in config.get("blueTangSchools", []):
			var cnt := int(s_spec.get("count", 10))
			var c_a: Array = s_spec.get("centerXZ", [40.2, 7.6])
			for i in cnt:
				_tang_fish.append({
					"school": str(s_spec.get("id", "tang")),
					"center": Vector2(float(c_a[0]), float(c_a[1])),
					"rx": float(s_spec.get("radiusX", 6.0)),
					"rz": float(s_spec.get("radiusZ", 4.5)),
					"speed": float(s_spec.get("speed", 0.24)),
					"hab": float(s_spec.get("heightAboveBed", 1.15)),
					"scale": float(s_spec.get("scale", 0.34)) * (0.86 + fposmod(float(i) * 0.37, 0.28)),
					"slot": i,
					"phase_off": float(s_spec.get("phaseOffset", 0.0)),
					"lat_off": (float(i % 5) - 2.0) * 0.42,
					"vert_off": (float((i * 3) % 5) - 2.0) * 0.14,
					"tail_phase": float(i) * 1.41,
					"tail_freq": 9.8 + fposmod(float(i) * 0.73, 2.2),
					"cur_y": -2.0,
					"cur_lat": 0.0,
					"la02_init": false,
				})
		if not _tang_fish.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = tang_mesh
			mm.instance_count = _tang_fish.size()
			_tang_mmi = MultiMeshInstance3D.new()
			_tang_mmi.name = "BlueTangSchools"
			_tang_mmi.multimesh = mm
			_tang_mmi.material_override = tang_mat
			_tang_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			_tang_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tang_mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(40.0, 12.0, 32.0))
			fish_root.add_child(_tang_mmi)

	# 2. Grab3D Clownfish symbiotic clusters hovering over G25 Bubble-tip Sea Anemones
	var clown_mesh := _extract_first_mesh(CLOWN_GLB_PATH, "Clownfish")
	if clown_mesh != null and fish_shader != null:
		var clown_mat := ShaderMaterial.new()
		clown_mat.shader = fish_shader
		clown_mat.set_shader_parameter("albedo_tex", load(CLOWN_TEX_PATH))
		clown_mat.set_shader_parameter("focus_atlas", _focus_tex)
		clown_mat.set_shader_parameter("waterline", waterline)
		clown_mat.set_shader_parameter("swim_amp", 0.24)
		clown_mat.set_shader_parameter("roughness_val", 0.40)
		clown_mat.set_shader_parameter("specular_val", 0.42)
		_shader_mats.append(clown_mat)
		_fish_mats.append(clown_mat)

		for c_spec in config.get("clownfishClusters", []):
			var anc_a: Array = c_spec.get("anchor", [34.4, -2.05, 4.4])
			var anchor := Vector3(float(anc_a[0]), float(anc_a[1]), float(anc_a[2]))
			var cnt := int(c_spec.get("count", 3))
			for i in cnt:
				_clown_fish.append({
					"cluster": str(c_spec.get("id", "clown")),
					"anchor": anchor,
					"radius": float(c_spec.get("radius", 0.70)) * (0.68 + 0.14 * float(i % 3)),
					"scale": float(c_spec.get("scale", 0.17)) * (0.85 + 0.12 * float(i % 3)),
					"phase": float(i) * 1.95,
					"speed": 0.95 + 0.16 * float(i % 3),
					"vert_bias": (float(i % 3) - 1.0) * 0.16,
					"tail_phase": float(i) * 2.13,
					"tail_freq": 11.5 + float(i % 3) * 1.1,
					"cur_y": anchor.y,
					"la02_init": false,
				})
		if not _clown_fish.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = clown_mesh
			mm.instance_count = _clown_fish.size()
			_clown_mmi = MultiMeshInstance3D.new()
			_clown_mmi.name = "ClownfishClusters"
			_clown_mmi.multimesh = mm
			_clown_mmi.material_override = clown_mat
			_clown_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			_clown_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_clown_mmi.custom_aabb = AABB(Vector3(28.0, -6.0, 0.0), Vector3(26.0, 6.0, 22.0))
			fish_root.add_child(_clown_mmi)

	# 3. Reef Drop-Off Silver Herring Baitball (reuses existing local pacific-herring.glb!)
	_herring_spec = config.get("herringRimSchool", {})
	if not _herring_spec.is_empty() and ResourceLoader.exists(HERRING_GLB_PATH):
		var h_pack := load(HERRING_GLB_PATH) as PackedScene
		if h_pack != null:
			var h_root := Node3D.new()
			h_root.name = "DropoffHerringBaitball"
			fish_root.add_child(h_root)
			var cnt := mini(int(_herring_spec.get("count", 12)), 16)
			for i in cnt:
				var inst := h_pack.instantiate() as Node3D
				h_root.add_child(inst)
				var mi := inst.find_child("PacificHerring", true, false) as MeshInstance3D
				if mi == null and inst is MeshInstance3D:
					mi = inst
				if mi == null:
					inst.queue_free()
					continue
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mi.extra_cull_margin = 0.16
				_herring_nodes.append(mi)
				_herring_state.append({"cur_y": -2.35, "cur_lat": 0.0, "la02_init": false})

	_update_fish(0.0)


func _apply_anemone_organic_polish() -> void:
	if sea_life != null and is_instance_valid(sea_life) and "_anemone_mat" in sea_life and sea_life._anemone_mat != null:
		sea_life._anemone_mat.set_shader_parameter("organic_polish", 1.0)


func update_sun(solar_weight: float, sun_direction: Vector3) -> void:
	_solar = solar_weight
	_sun = sun_direction
	for m in _shader_mats:
		m.set_shader_parameter("solar_weight", solar_weight)
		m.set_shader_parameter("sun_direction", sun_direction)


func set_paused(is_paused: bool) -> void:
	paused = is_paused


func stop_for_exit() -> void:
	_stopping = true
	visible = false


func update(delta: float, _diver_pos: Vector3, camera_pos: Vector3, indoors: bool, water_mix: float) -> void:
	if _stopping or paused:
		return
	var dt := clampf(delta, 0.0, 0.05)

	if not _props_grounded and Engine.get_physics_frames() >= 3:
		_ground_corals_and_urchins()

	var horiz_dist := Vector2(camera_pos.x - anchor_xz.x, camera_pos.z - anchor_xz.y).length()
	_last_dist_m = horiz_dist
	var above_far := (indoors or (water_mix < 0.01 and camera_pos.y > waterline + above_water_hide_margin))
	_last_above_water_hidden = above_far

	if budget_active and (above_far or horiz_dist > suspend_radius_m):
		budget_active = false
		visible = false
		return
	elif not budget_active and (not above_far and horiz_dist < active_radius_m):
		budget_active = true
		visible = true
		_reset_rock_roof_cache()
	if not budget_active:
		return

	if coast_stream != null and is_instance_valid(coast_stream):
		var cs_solar := float(coast_stream._solar)
		var cs_sun: Vector3 = coast_stream._sun
		if absf(cs_solar - _solar) > 0.002 or cs_sun.distance_squared_to(_sun) > 1e-4:
			update_sun(cs_solar, cs_sun)

	_sim_time += dt
	_update_fish(_sim_time, _diver_pos, dt)


func _reset_rock_roof_cache() -> void:
	_rock_roof_cache.resize(ROOF_NX * ROOF_NZ)
	_rock_roof_cache.fill(-999.0)
	_rock_roof_cached_cells = 0


func _sample_rock_roof(wx: float, wz: float, space: PhysicsDirectSpaceState3D) -> float:
	if _rock_roof_cache.size() != ROOF_NX * ROOF_NZ:
		_reset_rock_roof_cache()
	var gx := clampi(int(round((wx - ROOF_X0) / ROOF_STEP)), 0, ROOF_NX - 1)
	var gz := clampi(int(round((wz - ROOF_Z0) / ROOF_STEP)), 0, ROOF_NZ - 1)
	var idx := gz * ROOF_NX + gx
	var cached := _rock_roof_cache[idx]
	if cached > -900.0:
		return cached
	var cx := ROOF_X0 + float(gx) * ROOF_STEP
	var cz := ROOF_Z0 + float(gz) * ROOF_STEP
	var roof := _sample_bed(cx, cz)
	if space != null and Engine.get_physics_frames() >= 5:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(cx, waterline + 0.05, cz), Vector3(cx, -20.0, cz), 1)
		ray.collide_with_areas = false
		ray.hit_back_faces = true
		var hit := space.intersect_ray(ray)
		_la02_rock_queries += 1
		if not hit.is_empty():
			roof = maxf(roof, float(hit["position"].y))
		var tile_ready := true
		if coast_stream != null and is_instance_valid(coast_stream) and coast_stream.has_method("ready_at_world"):
			tile_ready = bool(coast_stream.ready_at_world(Vector3(cx, -3.0, cz)))
		if tile_ready and _props_grounded:
			_rock_roof_cache[idx] = roof
			_rock_roof_cached_cells += 1
	return roof


func _sample_footprint_roof(wx: float, wz: float, r: float, dir_x: float, dir_z: float, space: PhysicsDirectSpaceState3D) -> Vector2:
	var local_r := _sample_rock_roof(wx, wz, space)
	local_r = maxf(local_r, _sample_rock_roof(wx + r, wz, space))
	local_r = maxf(local_r, _sample_rock_roof(wx - r, wz, space))
	local_r = maxf(local_r, _sample_rock_roof(wx, wz + r, space))
	local_r = maxf(local_r, _sample_rock_roof(wx, wz - r, space))
	var ahead_r := maxf(local_r, _sample_rock_roof(wx + dir_x * (r + 0.65), wz + dir_z * (r + 0.65), space))
	ahead_r = maxf(ahead_r, _sample_rock_roof(wx + dir_x * (r + 1.45), wz + dir_z * (r + 1.45), space))
	return Vector2(local_r, ahead_r)


func _update_fish(t: float, diver_pos := Vector3(0.0, 10.0, 0.0), dt := 0.0) -> void:
	for fm in _fish_mats:
		fm.set_shader_parameter("sim_time", t)

	var space: PhysicsDirectSpaceState3D = null
	if life_art_02_enabled and is_inside_tree() and get_world_3d() != null:
		space = get_world_3d().direct_space_state

	# 1. Blue Tang reef schools (smooth elliptical & figure-8 sunlit tracks)
	if _tang_mmi != null and _tang_mmi.multimesh != null:
		var mm := _tang_mmi.multimesh
		for i in _tang_fish.size():
			var f: Dictionary = _tang_fish[i]
			var c: Vector2 = f["center"]
			var rx := float(f["rx"])
			var rz := float(f["rz"])
			var ang := t * float(f["speed"]) + float(f["phase_off"]) - float(f["slot"]) * 0.165
			var x := c.x + cos(ang) * rx
			var z := c.y + sin(ang) * rz + 0.55 * sin(ang * 2.0)
			var dx := -sin(ang) * rx
			var dz := cos(ang) * rz + 1.10 * cos(ang * 2.0)
			var heading := atan2(-dz, dx)
			# Offset laterally from school spine
			var side_v := Vector2(-dz, dx).normalized()
			var lat := float(f["lat_off"]) + 0.16 * sin(t * 1.1 + float(f["slot"]))
			var px := x + side_v.x * lat
			var pz := z + side_v.y * lat
			var bed := _sample_bed(px, pz)
			var base_y := maxf(bed + float(f["hab"]), -4.2)
			var py := clampf(base_y + float(f["vert_off"]) + 0.12 * sin(t * 1.45 + float(f["slot"]) * 1.3), bed + 0.55, waterline - 0.55)
			var pos := Vector3(px, py, pz)
			# Gentle diver personal-space deflection so fish never swim through the player's camera lens
			var from_diver := pos - diver_pos
			var dd := from_diver.length()
			if dd < 2.2 and dd > 0.01:
				var push := (1.0 - dd / 2.2) * 1.45
				pos += Vector3(from_diver.x, from_diver.y * 0.4, from_diver.z).normalized() * push
				pos.y = clampf(pos.y, bed + 0.45, waterline - 0.45)
			var climb := 0.05 * sin(ang * 2.0)
			if life_art_02_enabled:
				var hdir := Vector2(dx, dz).normalized()
				var roofs := _sample_footprint_roof(pos.x, pos.z, 0.50, hdir.x, hdir.y, space)
				var clear_y := 0.38
				var max_y := waterline - 0.40
				var target_lat := 0.0
				if roofs.x + clear_y > max_y:
					var left_r := _sample_rock_roof(pos.x + side_v.x * 1.25, pos.z + side_v.y * 1.25, space)
					var right_r := _sample_rock_roof(pos.x - side_v.x * 1.25, pos.z - side_v.y * 1.25, space)
					target_lat = 1.35 if left_r <= right_r else -1.35
				var cur_lat := lerpf(float(f["cur_lat"]), target_lat, 1.0 - exp(-dt * 3.8)) if dt > 0.0 else target_lat
				f["cur_lat"] = cur_lat
				if absf(cur_lat) > 0.005:
					pos.x += side_v.x * cur_lat
					pos.z += side_v.y * cur_lat
					roofs = _sample_footprint_roof(pos.x, pos.z, 0.50, hdir.x, hdir.y, space)
				var hard_y := roofs.x + clear_y
				var look_y := maxf(hard_y, roofs.y + clear_y * 0.94)
				var target_y := clampf(maxf(pos.y, look_y), hard_y, maxf(hard_y, max_y))
				var prev_y := target_y if not bool(f["la02_init"]) else float(f["cur_y"])
				f["la02_init"] = true
				var y_rate := 10.5 if target_y > prev_y else 2.4
				var smooth_y := lerpf(prev_y, target_y, 1.0 - exp(-dt * y_rate)) if dt > 0.0 else target_y
				smooth_y = clampf(maxf(smooth_y, hard_y - 0.02), hard_y - 0.02, maxf(hard_y - 0.02, waterline - 0.34))
				f["cur_y"] = smooth_y
				pos.y = smooth_y
				if dt > 0.001:
					var dy := (smooth_y - prev_y) / dt
					climb = clampf(atan2(dy, maxf(0.45, Vector2(dx, dz).length() * float(f["speed"]))), -0.32, 0.32)
				_la02_fish_updates += 1
			var bank := 0.08 * sin(t * 1.6 + float(f["slot"]))
			var sc := float(f["scale"])
			var basis := Basis.from_euler(Vector3(bank, heading, climb)).scaled_local(Vector3.ONE * sc)
			mm.set_instance_transform(i, Transform3D(basis, pos))
			mm.set_instance_custom_data(i, Color(float(f["tail_phase"]), float(f["tail_freq"]), 0.0, 1.0))

	# 2. Symbiotic Clownfish hovering playfully over G25 Bubble-tip Sea Anemones
	if _clown_mmi != null and _clown_mmi.multimesh != null:
		var mm := _clown_mmi.multimesh
		for i in _clown_fish.size():
			var f: Dictionary = _clown_fish[i]
			var anc: Vector3 = f["anchor"]
			var rad := float(f["radius"])
			var ang := t * float(f["speed"]) + float(f["phase"])
			var px := anc.x + cos(ang) * rad
			var pz := anc.z + sin(ang * 1.35) * rad * 0.82
			var dx := -sin(ang) * rad
			var dz := 1.35 * cos(ang * 1.35) * rad * 0.82
			var heading := atan2(-dz, dx)
			var py := clampf(anc.y + float(f["vert_bias"]) + 0.14 * sin(ang * 1.8 + 0.4), _sample_bed(px, pz) + 0.35, waterline - 0.45)
			if life_art_02_enabled:
				var hdir := Vector2(dx, dz).normalized()
				var roofs := _sample_footprint_roof(px, pz, 0.42, hdir.x, hdir.y, space)
				var hard_y := roofs.x + 0.34
				var look_y := maxf(hard_y, roofs.y + 0.30)
				var target_y := clampf(maxf(py, look_y), hard_y, maxf(hard_y, waterline - 0.36))
				var prev_y := target_y if not bool(f["la02_init"]) else float(f["cur_y"])
				f["la02_init"] = true
				var y_rate := 10.0 if target_y > prev_y else 3.0
				var smooth_y := lerpf(prev_y, target_y, 1.0 - exp(-dt * y_rate)) if dt > 0.0 else target_y
				smooth_y = clampf(maxf(smooth_y, hard_y - 0.02), hard_y - 0.02, maxf(hard_y - 0.02, waterline - 0.32))
				f["cur_y"] = smooth_y
				py = smooth_y
				_la02_fish_updates += 1
			var sc := float(f["scale"])
			var basis := Basis.from_euler(Vector3(0.06 * sin(ang * 2.0), heading, 0.09 * cos(ang * 1.8))).scaled_local(Vector3.ONE * sc)
			mm.set_instance_transform(i, Transform3D(basis, Vector3(px, py, pz)))
			mm.set_instance_custom_data(i, Color(float(f["tail_phase"]), float(f["tail_freq"]), 0.0, 1.0))

	# 3. Drop-off Silver Herring Baitball (reuses pacific-herring.glb 2 blend shapes!)
	if not _herring_nodes.is_empty():
		var c_a: Array = _herring_spec.get("centerXZ", [52.6, 11.2])
		var cx := float(c_a[0])
		var cz := float(c_a[1])
		var rx := float(_herring_spec.get("radiusX", 2.8))
		var rz := float(_herring_spec.get("radiusZ", 5.6))
		var spd := float(_herring_spec.get("speed", 0.34))
		var depth_y := float(_herring_spec.get("depthY", -2.35))
		var base_sc := float(_herring_spec.get("scale", 0.27))
		for i in _herring_nodes.size():
			var mi := _herring_nodes[i]
			var ang := t * spd - float(i) * 0.115 - 0.02 * sin(float(i) * 5.7)
			var px := cx + cos(ang) * rx
			var pz := cz + sin(ang) * rz
			var tangent := Vector3(-sin(ang) * rx, 0.0, cos(ang) * rz).normalized()
			var side := tangent.cross(Vector3.UP).normalized()
			var spread := (float(i % 3) - 1.0) * 0.28 + 0.08 * sin(float(i) * 4.1 + t * 1.4)
			var rise := (float((i * 7) % 5) - 2.0) * 0.11 + 0.07 * sin(t * 2.1 + float(i) * 1.2)
			var pos := Vector3(px, depth_y + rise, pz) + side * spread
			if life_art_02_enabled and i < _herring_state.size():
				var st: Dictionary = _herring_state[i]
				var roofs := _sample_footprint_roof(pos.x, pos.z, 0.45, tangent.x, tangent.z, space)
				var clear_y := 0.36
				var max_y := waterline - 0.44
				var target_lat := 0.0
				if roofs.x + clear_y > max_y:
					# Bias gently seaward (+X) if a rim rock peak reaches near the surface
					target_lat = 1.15
				var cur_lat := lerpf(float(st["cur_lat"]), target_lat, 1.0 - exp(-dt * 3.5)) if dt > 0.0 else target_lat
				st["cur_lat"] = cur_lat
				if absf(cur_lat) > 0.005:
					pos.x += cur_lat
					roofs = _sample_footprint_roof(pos.x, pos.z, 0.45, tangent.x, tangent.z, space)
				var hard_y := roofs.x + clear_y
				var look_y := maxf(hard_y, roofs.y + clear_y * 0.94)
				var target_y := clampf(maxf(pos.y, look_y), hard_y, maxf(hard_y, max_y))
				var prev_y := target_y if not bool(st["la02_init"]) else float(st["cur_y"])
				st["la02_init"] = true
				var y_rate := 10.5 if target_y > prev_y else 2.5
				var smooth_y := lerpf(prev_y, target_y, 1.0 - exp(-dt * y_rate)) if dt > 0.0 else target_y
				smooth_y = clampf(maxf(smooth_y, hard_y - 0.02), hard_y - 0.02, maxf(hard_y - 0.02, waterline - 0.38))
				st["cur_y"] = smooth_y
				pos.y = smooth_y
				if dt > 0.001:
					var dy := clampf((smooth_y - prev_y) / dt, -0.75, 0.75)
					tangent = Vector3(tangent.x, dy * 0.35, tangent.z).normalized()
				_la02_fish_updates += 1
			var sc := base_sc * (0.85 + fposmod(float(i) * 0.29, 0.30))
			var stroke := t * (15.0 + fposmod(float(i) * 0.61, 2.0)) + float(i) * 1.83
			var facing := Basis.looking_at(tangent, Vector3.UP) * Basis(Vector3.UP, PI * 0.5)
			facing = facing * Basis(Vector3.RIGHT, 0.06 * sin(stroke))
			mi.transform = Transform3D(facing.scaled_local(Vector3.ONE * sc), pos)
			if mi.get_blend_shape_count() >= 2:
				mi.set_blend_shape_value(0, cos(stroke))
				mi.set_blend_shape_value(1, sin(stroke))


func get_status() -> Dictionary:
	var c_grounded := 0
	for r in _coral_records:
		if bool(r["grounded"]):
			c_grounded += 1
	var u_grounded := 0
	for r in _urchin_records:
		if bool(r["grounded"]):
			u_grounded += 1
	return {
		"enabled": true,
		"lifeArt02Enabled": life_art_02_enabled,
		"la02RockQueries": _la02_rock_queries,
		"la02RockCachedCells": _rock_roof_cached_cells,
		"la02FishUpdates": _la02_fish_updates,
		"budgetActive": budget_active,
		"visibleInTree": is_visible_in_tree(),
		"aboveWaterHidden": _last_above_water_hidden,
		"paused": paused,
		"simTimeS": snappedf(_sim_time, 0.02),
		"cameraDistM": snappedf(_last_dist_m, 0.1),
		"zones": config.get("habitatZones", []),
		"terraceRocks": _terrace_rock_count,
		"corals": {"mounted": _coral_records.size(), "rayGrounded": c_grounded},
		"seagrassBorders": _seagrass_count,
		"dropoffKelp": _kelp_count,
		"sandStars": _star_records.size(),
		"pencilUrchins": {"mounted": _urchin_records.size(), "rayGrounded": u_grounded},
		"fish": {
			"blueTangs": _tang_fish.size(),
			"clownfish": _clown_fish.size(),
			"herringRim": _herring_nodes.size(),
			"total": _tang_fish.size() + _clown_fish.size() + _herring_nodes.size(),
		},
	}
