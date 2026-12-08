extends Node3D
class_name SeaArtA01

## SEA-ART-A01 · Private Coast & Shallow Reef Visual Quality Sample Module.
## Opt-in strictly via `--sea-art-a01` (chained on `--g28-wreck-interior`).
## - ZERO impact when OFF; ZERO G18 contamination; ZERO save schema changes;
##   100% preserves rain-night warm cozy cottage, 26 m deep wreck atmosphere,
##   and all home/town/berth/foraging layouts and traversal corridors.
## - Reuses verified local assets ONLY (`outdoors_a8.glb`, `g11a-coast-scans.glb`,
##   `coast_stream.rock_profiles`, `herring-color.jpg`, `wave-focus.webp`).

const HERRING_SHADER_PATH := "res://shaders/reef_herring_a01.gdshader"
const HERRING_TEX_PATH := "res://assets/reef/herring-color.jpg"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"
const OUTDOORS_GLB_PATH := "res://assets/glb/outdoors_a8.glb"
const COAST_SCANS_PATH := "res://assets/town/g11a-coast-scans.glb"

var world_loader = null
var reef_water = null
var coast_stream = null
var reef_habitat = null
var sea_life = null

var coast_dressing_root: Node3D = null
var reef_dressing_root: Node3D = null
var reef_motes: GPUParticles3D = null

var _a01_mats: Array[ShaderMaterial] = []
var _herring_mat: ShaderMaterial = null
var _paused := false
var _stopping := false
var _last_weather := ""
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

var summary: Dictionary = {
	"coastRocks": 0,
	"coastFoliage": 0,
	"seagrassSwapped": false,
	"seagrassEdgeTufts": 0,
	"reefRubble": 0,
	"herringMaterialsUpgraded": 0,
	"motesActive": false,
}


func setup(p_world_loader) -> void:
	world_loader = p_world_loader
	if world_loader == null:
		return
	reef_water = world_loader.reef_water
	coast_stream = reef_water.g20_stream if reef_water != null else null
	reef_habitat = world_loader.reef_habitat
	sea_life = world_loader.sea_life

	if reef_water != null:
		reef_water.sea_art_a01_enabled = true

	_activate_shader_weights()
	_upgrade_herring_materials()
	_upgrade_seagrass_geometry()
	_build_private_coast_framing()
	_build_shallow_reef_ground_dressing()
	_build_shallow_water_motes()


func _register_a01_mat(mat: Material) -> void:
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		sm.set_shader_parameter("a01_art_weight", 1.0)
		if not _a01_mats.has(sm):
			_a01_mats.append(sm)


func _activate_shader_weights() -> void:
	if coast_stream != null and is_instance_valid(coast_stream):
		_register_a01_mat(coast_stream.surface_mat)
		_register_a01_mat(coast_stream.open_sea_mat)
		_register_a01_mat(coast_stream.stone_mat)
		for g_mat in coast_stream.grasses.values():
			if g_mat is Material:
				_register_a01_mat(g_mat)
	if reef_water != null and is_instance_valid(reef_water):
		for m in reef_water.materials:
			_register_a01_mat(m)
	if reef_habitat != null and is_instance_valid(reef_habitat):
		for m in reef_habitat._shader_mats:
			_register_a01_mat(m)
	if sea_life != null and is_instance_valid(sea_life):
		for child in sea_life.find_children("*", "GeometryInstance3D", true, false):
			var gi := child as GeometryInstance3D
			if gi != null and gi.material_override != null:
				_register_a01_mat(gi.material_override)


func _upgrade_herring_materials() -> void:
	var h_shader := load(HERRING_SHADER_PATH) as Shader
	var h_tex := load(HERRING_TEX_PATH) as Texture2D
	var focus_tex := load(FOCUS_ATLAS_PATH) as Texture2D
	if h_shader == null:
		return
	_herring_mat = ShaderMaterial.new()
	_herring_mat.shader = h_shader
	if h_tex != null:
		_herring_mat.set_shader_parameter("albedo_tex", h_tex)
	if focus_tex != null:
		_herring_mat.set_shader_parameter("focus_atlas", focus_tex)
	_herring_mat.set_shader_parameter("waterline", reef_water.waterline() if reef_water != null else 0.034)
	_herring_mat.set_shader_parameter("a01_art_weight", 1.0)
	_herring_mat.set_shader_parameter("solar_weight", _solar)
	_herring_mat.set_shader_parameter("sun_direction", _sun)
	_a01_mats.append(_herring_mat)

	var upgraded := 0
	if reef_habitat != null and is_instance_valid(reef_habitat) and "_herring_nodes" in reef_habitat:
		for mi in reef_habitat._herring_nodes:
			if mi is MeshInstance3D and is_instance_valid(mi):
				mi.material_override = _herring_mat
				upgraded += 1
	# Also upgrade ReefWater's historical marine_life herring school if mounted
	if reef_water != null and is_instance_valid(reef_water) and reef_water.marine_life != null:
		for child in reef_water.marine_life.find_children("*", "MeshInstance3D", true, false):
			var mi := child as MeshInstance3D
			if mi != null and ("herring" in mi.name.to_lower() or (mi.mesh != null and "herring" in str(mi.mesh.resource_name).to_lower())):
				mi.material_override = _herring_mat
				upgraded += 1
	summary["herringMaterialsUpgraded"] = upgraded


func _build_curved_seagrass_tuft_mesh() -> ArrayMesh:
	## Smooth multi-segment tapered coastal eelgrass/seagrass tuft (11 organically arched ribbons, 6 height segments)
	## replacing stiff polygonal papery blades while staying lightweight for single-MultiMesh batching.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var blade_count := 11
	var segs := 6
	for b in blade_count:
		var ang := float(b) * (TAU / float(blade_count)) + fposmod(sin(float(b) * 19.37) * 4375.5, 0.42)
		var radial := 0.035 + fposmod(float(b) * 0.37, 0.14)
		var base_pos := Vector3(cos(ang) * radial, 0.0, sin(ang) * radial)
		var dir_xz := Vector2(cos(ang + 0.18), sin(ang + 0.18)).normalized()
		var side_xz := Vector2(-dir_xz.y, dir_xz.x)
		var height := 0.42 + fposmod(float(b) * 0.29 + 0.11, 0.38)
		var arch := 0.14 + fposmod(float(b) * 0.23, 0.19)
		var base_half_w := 0.020 + fposmod(float(b) * 0.011, 0.008)

		for s in segs:
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var w0 := base_half_w * (1.0 - pow(t0, 1.55) * 0.88)
			var w1 := base_half_w * (1.0 - pow(t1, 1.55) * 0.94)
			var bend0 := arch * t0 * t0
			var bend1 := arch * t1 * t1
			var c0 := base_pos + Vector3(dir_xz.x * bend0, height * t0, dir_xz.y * bend0)
			var c1 := base_pos + Vector3(dir_xz.x * bend1, height * t1, dir_xz.y * bend1)
			var off0 := Vector3(side_xz.x * w0, 0.0, side_xz.y * w0)
			var off1 := Vector3(side_xz.x * w1, 0.0, side_xz.y * w1)

			var tan0 := Vector3(dir_xz.x * (2.0 * arch * t0), height, dir_xz.y * (2.0 * arch * t0)).normalized()
			var tan1 := Vector3(dir_xz.x * (2.0 * arch * t1), height, dir_xz.y * (2.0 * arch * t1)).normalized()
			var n0 := tan0.cross(Vector3(side_xz.x, 0.0, side_xz.y)).normalized()
			var n1 := tan1.cross(Vector3(side_xz.x, 0.0, side_xz.y)).normalized()

			# Tri 1
			st.set_normal(n0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - off0)
			st.set_normal(n0); st.set_uv(Vector2(1.0, t0)); st.add_vertex(c0 + off0)
			st.set_normal(n1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + off1)
			# Tri 2
			st.set_normal(n0); st.set_uv(Vector2(0.0, t0)); st.add_vertex(c0 - off0)
			st.set_normal(n1); st.set_uv(Vector2(1.0, t1)); st.add_vertex(c1 + off1)
			st.set_normal(n1); st.set_uv(Vector2(0.0, t1)); st.add_vertex(c1 - off1)

	return st.commit()


func _upgrade_seagrass_geometry() -> void:
	if reef_habitat == null or not is_instance_valid(reef_habitat) or reef_habitat.flora_root == null:
		return
	var sg_mmi := reef_habitat.flora_root.find_child("SeagrassBorders", false, false) as MultiMeshInstance3D
	if sg_mmi == null or sg_mmi.multimesh == null:
		return
	var smooth_mesh := _build_curved_seagrass_tuft_mesh()
	sg_mmi.multimesh.mesh = smooth_mesh
	var sg_mat := sg_mmi.material_override as ShaderMaterial
	if sg_mat != null:
		sg_mat.set_shader_parameter("blade_height", smooth_mesh.get_aabb().size.y)
		sg_mat.set_shader_parameter("a01_art_weight", 1.0)
	summary["seagrassSwapped"] = true

	# Add subtle edge-hugging seagrass tufts tucked right beside existing terrace rock bases
	# (strictly outside central foraging clearing & keeping open leading sand channel!)
	var edge_specs := [
		[37.4, 5.1, 0.92, 0.4], [38.2, 4.7, 0.80, 2.1], [39.6, 5.4, 1.05, 1.2],
		[41.1, 5.1, 0.88, 3.8], [42.6, 5.8, 0.96, 0.9], [44.2, 6.9, 1.10, 2.6],
		[36.2, 10.6, 0.82, 1.7], [36.9, 12.1, 0.88, 4.1], [43.4, 12.6, 1.04, 2.9],
		[45.0, 11.4, 0.92, 5.0], [46.2, 9.2, 1.08, 1.4],
		[35.8, 6.9, 0.82, 3.2], [36.5, 9.2, 0.88, 0.2], [44.8, 14.5, 1.02, 2.3],
		[47.1, 12.8, 1.12, 4.5], [40.4, 14.6, 0.94, 1.1], [42.2, 15.6, 0.86, 3.6],
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = smooth_mesh
	mm.instance_count = edge_specs.size()
	for i in edge_specs.size():
		var e: Array = edge_specs[i]
		var sx := float(e[0])
		var sz := float(e[1])
		var sc := float(e[2])
		var yaw := float(e[3])
		var sy := _sample_bed(sx, sz) - 0.04
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(sc, sc, sc)), Vector3(sx, sy, sz)))
	var extra_mmi := MultiMeshInstance3D.new()
	extra_mmi.name = "A01SeagrassEdgeClusters"
	extra_mmi.multimesh = mm
	extra_mmi.material_override = sg_mat
	extra_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reef_habitat.flora_root.add_child(extra_mmi)
	summary["seagrassEdgeTufts"] = edge_specs.size()


func _sample_bed(wx: float, wz: float) -> float:
	if coast_stream != null and is_instance_valid(coast_stream) and coast_stream.has_method("sample_world_height"):
		return float(coast_stream.sample_world_height(wx, wz))
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return 0.0


func _build_private_coast_framing() -> void:
	## A01-1 Private Coast Sample: organic nested rock/cobble clusters & clumped coastal dune
	## grass/wildflowers softening the harsh berm edge and framing the sandy cove sweep.
	## Strictly reuses existing outdoors_a8.glb & g11a-coast-scans.glb with ZERO collision blockage
	## of walkways, porch steps, private berth, or foraging points!
	coast_dressing_root = Node3D.new()
	coast_dressing_root.name = "A01PrivateCoastFraming"
	add_child(coast_dressing_root)

	var keep_clear: Array[Vector2] = [
		Vector2(-3.2, 4.0),   # cottage front steps
		Vector2(0.0, 7.0),    # beach access footpath
		Vector2(4.0, 9.5),    # open central sandy beach entry
		Vector2(7.0, 6.5),    # open cove swash entry
		Vector2(10.5, 2.5),   # foraging / swim approach
	]
	if world_loader.town != null and world_loader.town.boat != null:
		var bp: Vector3 = world_loader.town.boat.berth
		keep_clear.append(Vector2(bp.x, bp.z))

	# 1. Reuse existing legal scanned rocks (g11a-coast-scans.glb) for nested coastal boulder + cobble clusters
	var rock_count := 0
	if ResourceLoader.exists(COAST_SCANS_PATH):
		var scans_root: Node3D = world_loader.library.load_monolithic_world_glb(COAST_SCANS_PATH, [])
		if scans_root != null:
			var boulder_mesh: Mesh = null
			var ledge_mesh: Mesh = null
			for scan in scans_root.find_children("*", "MeshInstance3D", true, false):
				var mi := scan as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				var nm := mi.name.to_lower()
				if "boulder" in nm and boulder_mesh == null:
					boulder_mesh = mi.mesh
				elif "ledge" in nm and ledge_mesh == null:
					ledge_mesh = mi.mesh

			# Nested multi-scale coastal rock clusters framing cove flanks & berm toe (visual only, non-blocking!)
			var boulder_specs := [
				# North cove tidal rock cluster (visible in Shot 02 midground & Shot 01 left cove rim)
				[11.4, -3.8, 0.56, 0.34, 0.48, 0.4, 0.14],
				[12.3, -4.5, 0.34, 0.22, 0.30, 1.9, 0.09],
				[10.6, -3.2, 0.24, 0.15, 0.22, 2.7, 0.07],
				[12.8, -2.9, 0.28, 0.17, 0.26, 0.9, 0.08],
				# Upper berm toe anchor stones breaking polygonal gravel slope (visible in Shot 01 foreground)
				[3.6, 2.2, 0.42, 0.24, 0.36, 1.1, 0.12],
				[4.4, 1.6, 0.24, 0.15, 0.22, 2.8, 0.08],
				[5.3, 0.4, 0.38, 0.22, 0.32, 0.5, 0.10],
				[6.1, -0.5, 0.22, 0.14, 0.20, 4.1, 0.07],
				# South cove framing cluster near bank edge (visible right of Shot 01 / Shot 02 foreground margin)
				[5.8, 13.8, 0.52, 0.30, 0.44, 2.2, 0.14],
				[6.7, 14.5, 0.30, 0.18, 0.28, 0.7, 0.09],
				[4.9, 14.9, 0.26, 0.16, 0.24, 3.4, 0.08],
				[7.6, 13.1, 0.22, 0.13, 0.20, 1.5, 0.06],
				# Wet tidal cobbles nestled near shoreline water edge (visible through clear shallow turquoise!)
				[8.4, 1.8, 0.20, 0.11, 0.18, 0.8, 0.06],
				[9.2, 1.2, 0.15, 0.09, 0.14, 2.4, 0.05],
				[8.9, -1.6, 0.24, 0.13, 0.20, 3.7, 0.06],
				[9.7, -2.1, 0.16, 0.09, 0.15, 1.2, 0.05],
				[8.1, 11.4, 0.22, 0.12, 0.19, 4.4, 0.06],
				[8.9, 10.8, 0.15, 0.08, 0.14, 0.3, 0.04],
			]
			if boulder_mesh != null:
				var kept_boulders: Array = []
				for bs in boulder_specs:
					var p2 := Vector2(float(bs[0]), float(bs[1]))
					var clear := true
					for kc in keep_clear:
						if p2.distance_to(kc) < 2.2:
							clear = false
							break
					if clear:
						kept_boulders.append(bs)
				if not kept_boulders.is_empty():
					var mm := MultiMesh.new()
					mm.transform_format = MultiMesh.TRANSFORM_3D
					mm.mesh = boulder_mesh
					mm.instance_count = kept_boulders.size()
					for i in kept_boulders.size():
						var s: Array = kept_boulders[i]
						var wx := float(s[0]); var wz := float(s[1])
						var wy: float = float(world_loader.sample_bed_height(wx, wz)) - float(s[6])
						var basis := Basis(Vector3.UP, float(s[5])).scaled_local(Vector3(float(s[2]), float(s[3]), float(s[4])))
						mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy, wz)))
					var mmi := MultiMeshInstance3D.new()
					mmi.name = "A01CoastBoulderClusters"
					mmi.multimesh = mm
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
					coast_dressing_root.add_child(mmi)
					rock_count += kept_boulders.size()

			if ledge_mesh != null:
				var ledge_specs := [
					[13.4, -5.2, 0.48, 0.42, 0.46, 0.6, 0.18],
					[7.2, 15.6, 0.46, 0.38, 0.42, 2.5, 0.16],
				]
				var mm_l := MultiMesh.new()
				mm_l.transform_format = MultiMesh.TRANSFORM_3D
				mm_l.mesh = ledge_mesh
				mm_l.instance_count = ledge_specs.size()
				for i in ledge_specs.size():
					var s: Array = ledge_specs[i]
					var wx := float(s[0]); var wz := float(s[1])
					var wy: float = float(world_loader.sample_bed_height(wx, wz)) - float(s[6])
					var basis := Basis(Vector3.UP, float(s[5])).scaled_local(Vector3(float(s[2]), float(s[3]), float(s[4])))
					mm_l.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy, wz)))
				var mmi_l := MultiMeshInstance3D.new()
				mmi_l.name = "A01CoastLedgeAccents"
				mmi_l.multimesh = mm_l
				mmi_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mmi_l.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				coast_dressing_root.add_child(mmi_l)
				rock_count += ledge_specs.size()

			scans_root.free()
	summary["coastRocks"] = rock_count

	# 2. Reuse outdoors_a8.glb grass-a, grass-b, daisies, lavender to soften berm edge & upper beach grass fringe
	var foliage_count := 0
	if ResourceLoader.exists(OUTDOORS_GLB_PATH):
		var out_root: Node3D = world_loader.library.load_monolithic_world_glb(OUTDOORS_GLB_PATH, [])
		if out_root != null:
			var protos: Dictionary = {}
			for n in out_root.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				if mi == null or mi.mesh == null:
					continue
				var nm := mi.name.replace("_", " ").to_lower()
				if "grass-a" in nm or "grass a" in nm: protos["grass-a"] = mi.mesh
				elif "grass-b" in nm or "grass b" in nm: protos["grass-b"] = mi.mesh
				elif "low-shrub" in nm or "low shrub" in nm: protos["low-shrub"] = mi.mesh
				elif "daisies" in nm: protos["daisies"] = mi.mesh
				elif "lavender" in nm: protos["lavender"] = mi.mesh

			# Natural clumped dune grass, coastal shrubs & wildflowers softening the gravel berm edge
			# in Shot 01 AND the sandy-bluff toe in Shot 02 (strictly above high-tide y >= 0.65m!)
			var grass_a_pts := [
				# Berm crest & lawn-to-gravel lip right in Shot 01 foreground (softens polygonal berm facet!)
				[-1.2, 3.6, 1.12], [-0.4, 3.8, 1.04], [0.4, 4.1, 1.16], [1.2, 4.5, 1.08],
				[2.0, 5.0, 1.14], [2.7, 5.6, 1.02], [1.6, 6.4, 0.98], [0.8, 6.2, 1.06],
				[-0.3, 5.6, 0.96], [-1.1, 5.2, 1.08], [2.4, 3.3, 1.18], [3.1, 2.8, 1.04],
				[3.8, 2.3, 1.12], [4.5, 1.7, 0.98], [5.1, 1.0, 1.06], [5.6, 0.2, 0.94],
				# Upper bluff toe on left of Shot 02 (softens grassy mound meeting beach sand!)
				[3.2, 4.8, 1.08], [3.9, 4.1, 1.02], [4.5, 3.4, 0.96], [5.1, 2.6, 1.04],
				[6.4, -2.2, 1.06], [7.0, -2.9, 0.94], [7.6, -3.6, 1.12], [8.3, -4.1, 0.98],
				[6.8, -1.5, 0.88], [7.5, -2.2, 0.92], [8.8, -4.8, 1.04], [9.4, -5.2, 0.90],
				# South bank above high-tide line (keeping wet sand around stepping stones clean!)
				[1.2, 11.4, 1.16], [1.9, 11.8, 1.02], [2.6, 12.3, 1.10], [3.4, 12.9, 0.95],
				[4.2, 13.6, 1.12], [4.9, 14.1, 1.04], [0.4, 12.4, 1.08], [-0.4, 11.9, 0.96],
			]
			var shrub_pts := [
				# Low coastal Mediterranean shrubs softening the stark berm corner & bluff toe
				[0.9, 4.3, 0.62], [2.3, 5.2, 0.56], [3.6, 2.5, 0.66],
				[5.3, 0.6, 0.58], [2.9, 12.6, 0.64], [7.2, -3.1, 0.60],
			]
			var daisy_pts := [
				[-0.2, 4.0, 0.82], [1.4, 4.7, 0.86], [2.8, 3.0, 0.84], [4.2, 1.9, 0.78],
				[1.5, 11.6, 0.88], [3.0, 12.5, 0.80], [6.6, -2.5, 0.78], [7.8, -3.8, 0.82],
			]
			var lav_pts := [
				[0.5, 4.2, 0.76], [2.1, 5.1, 0.78], [3.2, 2.4, 0.76], [4.8, 1.2, 0.72],
				[2.3, 12.0, 0.80], [3.9, 13.2, 0.78], [7.2, -3.2, 0.74],
			]

			var batches := [
				["A01CoastGrassA", "grass-a", grass_a_pts],
				["A01CoastShrubs", "low-shrub", shrub_pts],
				["A01CoastDaisies", "daisies", daisy_pts],
				["A01CoastLavender", "lavender", lav_pts],
			]
			for b in batches:
				var m_key: String = b[1]
				if not protos.has(m_key):
					continue
				var pts: Array = b[2]
				var valid_pts: Array = []
				for p in pts:
					var wy_chk: float = float(world_loader.sample_bed_height(float(p[0]), float(p[1])))
					if wy_chk >= 0.62:
						valid_pts.append([float(p[0]), float(p[1]), float(p[2]), wy_chk])
				if valid_pts.is_empty():
					continue
				var mesh_copy: Mesh = protos[m_key].duplicate(true)
				if world_loader.has_method("_sanitize_outdoor_mesh_materials"):
					world_loader._sanitize_outdoor_mesh_materials(mesh_copy, m_key)
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = mesh_copy
				mm.instance_count = valid_pts.size()
				for i in valid_pts.size():
					var p: Array = valid_pts[i]
					var wx := float(p[0]); var wz := float(p[1]); var sc := float(p[2])
					var wy: float = float(p[3]) - 0.04
					var yaw := fposmod(wx * 1.73 + wz * 2.41 + float(i) * 0.9, TAU)
					var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(sc, sc, sc))
					mm.set_instance_transform(i, Transform3D(basis, Vector3(wx, wy, wz)))
				var mmi := MultiMeshInstance3D.new()
				mmi.name = str(b[0])
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m_key == "low-shrub" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
				coast_dressing_root.add_child(mmi)
				foliage_count += valid_pts.size()

			out_root.free()
	summary["coastFoliage"] = foliage_count


func _build_shallow_reef_ground_dressing() -> void:
	## A01-2 Shallow Reef Sample: single batched MultiMesh of small calcareous reef rubble cobbles
	## tucked strictly at the toes of existing G26 terrace rocks (zero collision, open central clearing!).
	reef_dressing_root = Node3D.new()
	reef_dressing_root.name = "A01ShallowReefDressing"
	add_child(reef_dressing_root)

	if coast_stream == null or not is_instance_valid(coast_stream) or coast_stream.rock_profiles.is_empty():
		return
	var cobble_mesh: Mesh = coast_stream.rock_profiles[0]
	var stone_mat: Material = coast_stream.stone_mat

	# Deterministic cobble clusters hugging the existing G26 terrace edges (NOT central sand clearing)
	var rubble_specs := [
		[38.2, 5.4, 0.34, 0.16, 0.28], [38.7, 5.8, 0.22, 0.11, 0.19], [39.3, 5.1, 0.28, 0.14, 0.24],
		[40.4, 5.7, 0.36, 0.18, 0.30], [41.0, 5.3, 0.20, 0.10, 0.18], [41.7, 6.0, 0.26, 0.13, 0.22],
		[42.9, 6.2, 0.32, 0.15, 0.26], [43.5, 6.7, 0.21, 0.10, 0.18], [44.1, 7.3, 0.29, 0.14, 0.25],
		[37.2, 6.4, 0.24, 0.12, 0.20], [37.9, 7.1, 0.18, 0.09, 0.16], [38.6, 8.9, 0.30, 0.15, 0.26],
		[39.2, 9.4, 0.22, 0.11, 0.19], [40.2, 9.8, 0.34, 0.16, 0.28], [40.9, 10.3, 0.20, 0.10, 0.17],
		[41.8, 10.8, 0.28, 0.13, 0.24], [42.6, 11.4, 0.35, 0.17, 0.30], [43.2, 12.1, 0.23, 0.11, 0.20],
		[44.4, 11.9, 0.31, 0.15, 0.26], [45.1, 10.7, 0.26, 0.12, 0.22], [45.8, 9.8, 0.33, 0.16, 0.28],
		[46.5, 11.2, 0.29, 0.14, 0.24], [47.2, 12.4, 0.36, 0.18, 0.30], [44.6, 13.8, 0.28, 0.13, 0.24],
		[43.8, 14.3, 0.21, 0.10, 0.18], [41.2, 13.2, 0.25, 0.12, 0.22], [40.5, 12.7, 0.19, 0.09, 0.16],
		[36.3, 8.1, 0.24, 0.11, 0.20], [35.9, 7.5, 0.17, 0.09, 0.15], [45.4, 8.2, 0.30, 0.14, 0.25],
	]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cobble_mesh
	mm.instance_count = rubble_specs.size()
	for i in rubble_specs.size():
		var r: Array = rubble_specs[i]
		var rx := float(r[0]); var rz := float(r[1])
		var sy := float(r[3])
		var ry := _sample_bed(rx, rz) + sy * 0.18
		var yaw := fposmod(rx * 2.13 + rz * 1.47 + float(i) * 1.1, TAU)
		var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(float(r[2]), sy, float(r[4])))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(rx, ry, rz)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "A01ReefRubbleCobbles"
	mmi.multimesh = mm
	if stone_mat != null:
		mmi.material_override = stone_mat
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	reef_dressing_root.add_child(mmi)
	summary["reefRubble"] = rubble_specs.size()


func _build_shallow_water_motes() -> void:
	## Subtle sunlit suspended marine plankton/mote particles visible ONLY when submerged in shallow water.
	var p := GPUParticles3D.new()
	p.name = "A01ShallowWaterMotes"
	p.amount = 72
	p.lifetime = 5.5
	p.preprocess = 2.0
	p.visibility_aabb = AABB(Vector3(-12.0, -6.0, -12.0), Vector3(24.0, 12.0, 24.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(8.5, 3.2, 8.5)
	pmat.gravity = Vector3(0.06, 0.015, -0.04)
	pmat.initial_velocity_min = 0.03
	pmat.initial_velocity_max = 0.10
	pmat.scale_min = 0.65
	pmat.scale_max = 1.45
	pmat.color = Color(0.84, 0.98, 0.96, 0.30)
	p.process_material = pmat

	# Procedural soft circular radial-glow texture so suspended plankton motes NEVER render as squares!
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for py in 32:
		for px in 32:
			var dx := (float(px) + 0.5) / 16.0 - 1.0
			var dy := (float(py) + 0.5) / 16.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - smoothstep(0.15, 1.0, r), 0.0, 1.0)
			a = a * a
			img.set_pixel(px, py, Color(0.84, 0.98, 0.96, a))
	var mote_tex := ImageTexture.create_from_image(img)

	var q := QuadMesh.new()
	q.size = Vector2(0.015, 0.015)
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.no_depth_test = false
	dmat.albedo_texture = mote_tex
	dmat.albedo_color = Color(0.86, 0.99, 0.95, 0.24)
	dmat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	dmat.distance_fade_min_distance = 0.65
	dmat.distance_fade_max_distance = 1.60
	q.material = dmat
	p.draw_pass_1 = q
	p.emitting = false
	p.visible = false
	add_child(p)
	reef_motes = p


func set_paused(is_paused: bool) -> void:
	_paused = is_paused
	if reef_motes != null and is_instance_valid(reef_motes):
		reef_motes.speed_scale = 0.0 if _paused else 1.0


func stop_for_exit() -> void:
	_stopping = true
	visible = false
	if reef_motes != null and is_instance_valid(reef_motes):
		reef_motes.emitting = false
		reef_motes.visible = false


func update(_delta: float, _player_pos: Vector3, camera_pos: Vector3, weather: String, indoors: bool, water_mix: float) -> void:
	if _stopping or _paused:
		return

	# Sync sun/solar to herring shader + disable A01 optical tint during rain-night!
	if coast_stream != null and is_instance_valid(coast_stream):
		var cs_solar := float(coast_stream._solar)
		var cs_sun: Vector3 = coast_stream._sun
		if _herring_mat != null and (absf(cs_solar - _solar) > 0.002 or cs_sun.distance_squared_to(_sun) > 1e-4):
			_solar = cs_solar
			_sun = cs_sun
			_herring_mat.set_shader_parameter("solar_weight", _solar)
			_herring_mat.set_shader_parameter("sun_direction", _sun)

	if weather != _last_weather:
		_last_weather = weather
		var uw_w := 1.0 if weather != "night" else 0.0
		for m in _a01_mats:
			if is_instance_valid(m):
				m.set_shader_parameter("a01_art_weight", uw_w)

	# Distance/indoor budgeting for coast & shallow reef dressings
	var dist_cove := Vector2(camera_pos.x - 6.0, camera_pos.z - 4.0).length()
	if coast_dressing_root != null:
		coast_dressing_root.visible = (not indoors or dist_cove < 30.0) and dist_cove < 95.0

	var dist_reef := Vector2(camera_pos.x - 42.5, camera_pos.z - 10.5).length()
	var show_reef := (not indoors) and (water_mix > 0.05 or camera_pos.y < 1.2) and dist_reef < 92.0
	if reef_dressing_root != null:
		reef_dressing_root.visible = show_reef

	if reef_motes != null:
		var wl: float = float(reef_water.waterline()) if reef_water != null else 0.034
		var depth: float = wl - camera_pos.y
		var show_motes: bool = (not indoors) and water_mix > 0.35 and weather == "day" and depth > 0.35 and depth < 14.5
		if show_motes:
			reef_motes.global_position = Vector3(camera_pos.x, minf(camera_pos.y, -1.5), camera_pos.z)
		if reef_motes.visible != show_motes:
			reef_motes.visible = show_motes
			reef_motes.emitting = show_motes
		summary["motesActive"] = show_motes
