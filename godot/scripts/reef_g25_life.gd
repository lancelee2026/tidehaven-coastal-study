extends Node3D
class_name ReefG25Life

## TE-G25-SEA-LIFE-PRODUCTION: Opt-in (--g25-sea-life) coastal marine life observation module.
## Restores 4 historical bluetime@72c124f6 marine species on top of G20/G21/G24 without
## persistence pollution or renderer/seabed rewrites:
##  1. Sea Turtle (Grab3D CC0-1.0) — GPU 4-flipper power-stroke/glide & smooth coastal routes.
##  2. Common Octopus (Innerscene CC0-1.0) — 5-state machine (resting/alert/retreating/sheltered/returning),
##     obstacle-checked rock shelter escape, chromatophore camouflage, mantle ventilation & 8-arm wave.
##  3. Bubble-tip Sea Anemones (project-original CC0-1.0) — procedural pedal disc + 89 bulb-tipped
##     tentacles in 2 palettes, near/far LOD, raycast-aligned onto reef rocks, GPU current sway.
##  4. Spotted Garden Eels (project-original CC0-1.0) — procedural curved eel + eyes, sand burrow
##     rims, GPU current sway, shy diver-proximity burrow retraction & gradual re-emergence.

const CONFIG_PATH := "res://assets/data/sea_life_g25.json"
const TURTLE_GLB_PATH := "res://assets/reef/sea_turtle_cc0.glb"
const TURTLE_TEX_PATH := "res://assets/reef/turtle_albedo_cc0.webp"
const OCTOPUS_GLB_PATH := "res://assets/reef/common_octopus_cc0.glb"
const EEL_COLOR_PATH := "res://assets/reef/eel_color_cc0.webp"
const EEL_NORMAL_PATH := "res://assets/reef/eel_normal_cc0.webp"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"

const TURTLE_SHADER_PATH := "res://shaders/reef_turtle.gdshader"
const OCTOPUS_SHADER_PATH := "res://shaders/reef_octopus.gdshader"
const ANEMONE_SHADER_PATH := "res://shaders/reef_anemone.gdshader"
const EEL_SHADER_PATH := "res://shaders/reef_eel.gdshader"
const BURROW_SHADER_PATH := "res://shaders/reef_burrow.gdshader"

const OBSTACLE_MASK := 1 | 16
const EEL_LENGTH := 0.58

const ANEMONE_PALETTES := [
	{
		"foot": Color(0.467, 0.239, 0.196),
		"disc": Color(0.537, 0.337, 0.282),
		"stalk": Color(0.592, 0.369, 0.310),
		"bubble": Color(0.800, 0.475, 0.408),
		"band": Color(0.886, 0.667, 0.557),
		"tip": Color(0.784, 0.431, 0.400),
	},
	{
		"foot": Color(0.290, 0.318, 0.212),
		"disc": Color(0.396, 0.447, 0.302),
		"stalk": Color(0.522, 0.573, 0.365),
		"bubble": Color(0.631, 0.682, 0.412),
		"band": Color(0.761, 0.741, 0.537),
		"tip": Color(0.631, 0.435, 0.510),
	},
]

var config: Dictionary = {}
var world_loader = null
var coast_stream = null

var waterline := 0.034
var anchor_xz := Vector2(41.5, 10.5)
var active_radius_m := 88.0
var suspend_radius_m := 102.0
var above_water_hide_margin := 1.15
var turtle_vis_dist := 46.0
var octopus_vis_dist := 26.0
var anemone_vis_dist := 34.0
var anemone_near_lod_dist := 11.5
var eel_vis_dist := 22.0

var budget_active := true
var life_art_02_enabled := false
var paused := false
var _stopping := false
var _la02_turtle_updates := 0
var _la02_turtle_queries := 0
var _sim_time := 0.0
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)
var _last_dist_m := 0.0
var _last_cam_y := 0.0
var _last_above_water_hidden := false
var _anemones_grounded := false

var outcrops_root: Node3D = null
var turtles_root: Node3D = null
var octopuses_root: Node3D = null
var anemones_root: Node3D = null
var eels_root: Node3D = null

var _outcrop_rocks: Dictionary = {} # outcrop_id -> Array[{node, body, center, size}]
var _turtles: Array = []
var _octopuses: Array = []
var _anemones: Array = []
var _eels: Array = []

var _anemone_meshes: Array = [] # [{near: ArrayMesh, far: ArrayMesh}, ...]
var _anemone_mat: ShaderMaterial = null
var _eel_mmi: MultiMeshInstance3D = null
var _eel_mat: ShaderMaterial = null
var _burrow_mat: ShaderMaterial = null
var _focus_tex: Texture2D = null


func setup(p_world_loader) -> void:
	world_loader = p_world_loader
	coast_stream = p_world_loader.reef_water.g20_stream if (p_world_loader != null and p_world_loader.reef_water != null) else null

	if not FileAccess.file_exists(CONFIG_PATH):
		push_error("G25 sea_life_g25.json missing")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not (parsed is Dictionary):
		push_error("G25 sea_life_g25.json invalid")
		return
	config = parsed

	waterline = float(config.get("waterline", 0.034))
	var anc: Array = config.get("anchorXZ", [41.5, 10.5])
	anchor_xz = Vector2(float(anc[0]), float(anc[1]))
	var b: Dictionary = config.get("budget", {})
	active_radius_m = float(b.get("activeRadiusM", 88.0))
	suspend_radius_m = float(b.get("suspendRadiusM", 102.0))
	above_water_hide_margin = float(b.get("aboveWaterHideMarginM", 1.15))
	turtle_vis_dist = float(b.get("turtleVisDistM", 46.0))
	octopus_vis_dist = float(b.get("octopusVisDistM", 26.0))
	anemone_vis_dist = float(b.get("anemoneVisDistM", 34.0))
	anemone_near_lod_dist = float(b.get("anemoneNearLodDistM", 11.5))
	eel_vis_dist = float(b.get("eelVisDistM", 22.0))

	_focus_tex = load(FOCUS_ATLAS_PATH) as Texture2D

	_build_reef_outcrops()
	_build_sea_turtles()
	_build_common_octopuses()
	_build_anemones()
	_build_garden_eels()
	update_sun(_solar, _sun)


func _sample_bed(wx: float, wz: float) -> float:
	if coast_stream != null and is_instance_valid(coast_stream) and coast_stream.has_method("sample_world_height"):
		return float(coast_stream.sample_world_height(wx, wz))
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return -3.0


func _build_reef_outcrops() -> void:
	outcrops_root = Node3D.new()
	outcrops_root.name = "G25ReefOutcrops"
	add_child(outcrops_root)
	if coast_stream == null or not is_instance_valid(coast_stream):
		return
	var profiles: Array = coast_stream.rock_profiles
	var stone_mat: Material = coast_stream.stone_mat
	if profiles.is_empty():
		return

	for cluster in config.get("reefOutcrops", []):
		var cid := str(cluster.get("id", "outcrop"))
		var rock_list: Array = []
		var idx := 0
		for spec in cluster.get("rocks", []):
			var pidx := int(spec.get("profile", 0)) % profiles.size()
			var rx := float(spec.get("x", 40.0))
			var rz := float(spec.get("z", 10.0))
			var sc_a: Array = spec.get("scale", [2.0, 1.3, 1.6])
			var sz := Vector3(float(sc_a[0]), float(sc_a[1]), float(sc_a[2]))
			var yaw := float(spec.get("yaw", 0.0))
			var embed := float(spec.get("embed", 0.32))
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
			outcrops_root.add_child(mi)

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
			body.set_meta("g25_outcrop", cid)
			var cs := CollisionShape3D.new()
			cs.shape = shape
			body.add_child(cs)
			outcrops_root.add_child(body)

			rock_list.append({
				"node": mi,
				"body": body,
				"center": pos,
				"size": sz,
				"bed_y": bed_y,
			})
			idx += 1
		_outcrop_rocks[cid] = rock_list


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


func _build_sea_turtles() -> void:
	turtles_root = Node3D.new()
	turtles_root.name = "G25SeaTurtles"
	add_child(turtles_root)

	var mesh := _extract_first_mesh(TURTLE_GLB_PATH, "SeaTurtle")
	var shader := load(TURTLE_SHADER_PATH) as Shader
	var tex := load(TURTLE_TEX_PATH) as Texture2D
	if mesh == null or shader == null:
		push_warning("G25 sea turtle mesh or shader missing")
		return

	for spec in config.get("seaTurtles", []):
		var mat := ShaderMaterial.new()
		mat.shader = shader
		if tex != null:
			mat.set_shader_parameter("albedo_tex", tex)
		if _focus_tex != null:
			mat.set_shader_parameter("focus_atlas", _focus_tex)
		mat.set_shader_parameter("waterline", waterline)
		mat.set_shader_parameter("solar_weight", _solar)
		mat.set_shader_parameter("sun_direction", _sun)

		var mi := MeshInstance3D.new()
		mi.name = str(spec.get("id", "turtle"))
		mi.mesh = mesh
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var sc := float(spec.get("scale", 0.56))
		mi.scale = Vector3.ONE * sc
		# Expand custom AABB slightly so flipper stroke never frustum-culls early
		mi.custom_aabb = AABB(Vector3(-2.0, -1.2, -1.9), Vector3(4.0, 2.4, 3.8))
		turtles_root.add_child(mi)

		var c_a: Array = spec.get("centerXZ", [38.8, 10.8])
		var rec := {
			"id": str(spec.get("id", "turtle")),
			"node": mi,
			"mat": mat,
			"center": Vector2(float(c_a[0]), float(c_a[1])),
			"amp_x": float(spec.get("ampX", 7.0)),
			"amp_z": float(spec.get("ampZ", 8.0)),
			"freq_x": float(spec.get("freqX", 0.088)),
			"freq_z": float(spec.get("freqZ", 0.061)),
			"phase": float(spec.get("phaseOffset", 0.0)),
			"scale": sc,
			"height_above_bed": float(spec.get("heightAboveBed", 1.45)),
			"min_bed_clear": float(spec.get("minBedClearance", 1.10)),
			"min_surf_clear": float(spec.get("minSurfaceClearance", 1.05)),
			"avoid_offset": Vector3.ZERO,
			"last_cycle": 0.0,
			"last_bed_clear": 0.0,
			"last_surf_clear": 0.0,
			"last_yaw": 0.0,
			"smooth_pos": Vector3.ZERO,
			"smooth_cruise_y": -2.5,
			"smooth_yaw": 0.0,
			"smooth_pitch": 0.0,
			"smooth_roll": 0.0,
			"rock_roof": -10.0,
			"ahead_roof": -10.0,
			"next_probe": 0.0,
			"la02_init": false,
		}
		_turtles.append(rec)
		_update_single_turtle(rec, 0.0, 0.0, Vector3(0.0, 10.0, 0.0), false)


func _build_common_octopuses() -> void:
	octopuses_root = Node3D.new()
	octopuses_root.name = "G25CommonOctopuses"
	add_child(octopuses_root)

	var skin_mesh := _extract_first_mesh(OCTOPUS_GLB_PATH, "OctopusSkin")
	var feat_mesh := _extract_first_mesh(OCTOPUS_GLB_PATH, "OctopusFeatures")
	var shader := load(OCTOPUS_SHADER_PATH) as Shader
	if skin_mesh == null or shader == null:
		push_warning("G25 common octopus mesh or shader missing")
		return

	for spec in config.get("commonOctopuses", []):
		var root := Node3D.new()
		root.name = str(spec.get("id", "octopus"))
		var h_a: Array = spec.get("homeXZ", [43.9, 6.9])
		var sh_a: Array = spec.get("shelterCenterXZ", [45.8, 7.0])
		var hx := float(h_a[0])
		var hz := float(h_a[1])
		var hy := _sample_bed(hx, hz) + 0.015
		var sc := float(spec.get("scale", 1.0))
		root.position = Vector3(hx, hy, hz)
		root.rotation.y = float(spec.get("yaw", 1.95))
		root.scale = Vector3.ONE * sc
		octopuses_root.add_child(root)

		var skin_mat := ShaderMaterial.new()
		skin_mat.shader = shader
		skin_mat.set_shader_parameter("is_features", false)
		skin_mat.set_shader_parameter("waterline", waterline)
		skin_mat.set_shader_parameter("solar_weight", _solar)
		skin_mat.set_shader_parameter("sun_direction", _sun)
		skin_mat.set_shader_parameter("camouflage", 0.25)
		if _focus_tex != null:
			skin_mat.set_shader_parameter("focus_atlas", _focus_tex)

		var skin_mi := MeshInstance3D.new()
		skin_mi.name = "Skin"
		skin_mi.mesh = skin_mesh
		skin_mi.material_override = skin_mat
		skin_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		skin_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		skin_mi.custom_aabb = AABB(Vector3(-1.1, -0.2, -1.1), Vector3(2.2, 1.0, 2.5))
		root.add_child(skin_mi)

		var feat_mat: ShaderMaterial = null
		if feat_mesh != null:
			feat_mat = ShaderMaterial.new()
			feat_mat.shader = shader
			feat_mat.set_shader_parameter("is_features", true)
			feat_mat.set_shader_parameter("waterline", waterline)
			feat_mat.set_shader_parameter("solar_weight", _solar)
			feat_mat.set_shader_parameter("sun_direction", _sun)
			if _focus_tex != null:
				feat_mat.set_shader_parameter("focus_atlas", _focus_tex)
			var feat_mi := MeshInstance3D.new()
			feat_mi.name = "Features"
			feat_mi.mesh = feat_mesh
			feat_mi.material_override = feat_mat
			feat_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			feat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(feat_mi)

		_octopuses.append({
			"id": str(spec.get("id", "octopus")),
			"node": root,
			"skin_mat": skin_mat,
			"feat_mat": feat_mat,
			"home": Vector3(hx, hy, hz),
			"home_yaw": float(spec.get("yaw", 1.95)),
			"shelter_center": Vector2(float(sh_a[0]), float(sh_a[1])),
			"scale": sc,
			"alert_dist": float(spec.get("alertDist", 4.3)),
			"alert_hold_s": float(spec.get("alertHoldS", 0.48)),
			"rehide_dist": float(spec.get("rehideDist", 2.8)),
			"return_dist": float(spec.get("returnDist", 7.0)),
			"min_shelter_s": float(spec.get("minShelterS", 4.0)),
			"state": "resting",
			"since": 0.0,
			"hidden_since": 0.0,
			"route": [],
			"trail": [],
			"waypoint": 0,
			"compress": 0.0,
			"glide": 0.0,
			"jet": 0.0,
			"flow_phase": 0.0,
			"turn_rate": 0.0,
			"turn_flex": 0.0,
			"camouflage": 0.25,
			"states_visited": {"resting": true},
			"retreats": 0,
			"returns": 0,
		})


# --- Procedural Bubble-tip Sea Anemones (exact port of bluetime anemones.ts) ---

static func _anemone_rim(angle: float) -> float:
	return 1.0 + 0.067 * sin(angle * 6.0) + 0.029 * cos(angle * 11.0 + 0.6)


static func _anemone_disc_height(radius: float, angle: float) -> float:
	return 0.075 + 0.040 * (1.0 - pow(radius, 1.4)) + 0.015 * pow(radius, 3.0) * sin(angle * 6.0 + 0.52) + 0.006 * sin(angle * 19.0 + 2.5 * radius) * radius


static func _compute_normals_cw(verts: PackedVector3Array, idx: PackedInt32Array, seams: Array) -> PackedVector3Array:
	var nrms := PackedVector3Array()
	nrms.resize(verts.size())
	nrms.fill(Vector3.ZERO)
	var i := 0
	while i + 2 < idx.size():
		var ia := idx[i]
		var ib := idx[i + 1]
		var ic := idx[i + 2]
		var e1 := verts[ib] - verts[ia]
		var e2 := verts[ic] - verts[ia]
		# Godot CW front-face outward normal: e2 x e1
		var fn := e2.cross(e1)
		nrms[ia] += fn
		nrms[ib] += fn
		nrms[ic] += fn
		i += 3
	for k in nrms.size():
		var v := nrms[k]
		nrms[k] = v.normalized() if v.length_squared() > 1e-12 else Vector3.UP
	for pair in seams:
		var a := int(pair[0])
		var b := int(pair[1])
		var avg := (nrms[a] + nrms[b])
		avg = avg.normalized() if avg.length_squared() > 1e-12 else Vector3.UP
		nrms[a] = avg
		nrms[b] = avg
	return nrms


static func _build_anemone_mesh(variant: int, detail: bool) -> ArrayMesh:
	var pal: Dictionary = ANEMONE_PALETTES[variant % ANEMONE_PALETTES.size()]
	var disc_radius := 0.174
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var seams: Array = []

	# 1. Pedal column & folded oral disc
	var segments := 48 if detail else 26
	var profile := [
		[0.12, -0.028], [0.25, 0.005], [0.34, 0.037], [0.49, 0.062], [0.74, 0.074],
		[0.94, 0.099], [1.0, 0.091], [0.89, 0.095], [0.72, 0.101], [0.52, 0.110],
		[0.32, 0.116], [0.14, 0.113], [0.070, 0.103], [0.001, 0.101],
	]
	var base := verts.size()
	var foot_col: Color = pal["foot"]
	var disc_col: Color = pal["disc"]
	for row in profile.size():
		var r := float(profile[row][0])
		var y := float(profile[row][1])
		for k in segments + 1:
			var u := float(k) / float(segments)
			var a := u * TAU
			var depth := y + 0.009 * sin(a * 6.0 + 0.37) * r * r + 0.005 * sin(a * 12.0 + float(row) * 0.38) * r
			var width := r * disc_radius * _anemone_rim(a)
			verts.append(Vector3(width * cos(a), depth, width * sin(a) * 0.94))
			uvs.append(Vector2(u, float(row) / float(profile.size() - 1)))
			var folds := 0.5 + 0.5 * sin(a * 23.0 + r * 10.0 + 0.73 * sin(a * 7.0) + 0.44 * sin(a * 13.0 + r * 9.0))
			var central := 0.75 if row > 10 else 0.95
			var c := (foot_col if row < 5 else disc_col) * (central * (0.80 + 0.33 * folds))
			c.a = 1.0
			cols.append(c)
			if k == 0:
				seams.append([base + row * (segments + 1), base + row * (segments + 1) + segments])
			if row + 1 < profile.size() and k < segments:
				var first := base + row * (segments + 1) + k
				var nxt := first + segments + 1
				# Swap winding from Three.js CCW (first, next, first+1) -> Godot CW (first, first+1, next)
				idx.append(first)
				idx.append(first + 1)
				idx.append(nxt)
				idx.append(first + 1)
				idx.append(nxt + 1)
				idx.append(nxt)

	# 2. Five concentric rings of bulb-tipped tentacles (89 tentacles total)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29417 if variant == 0 else 12649
	var rings := [
		{"count": 8, "radius": 0.31},
		{"count": 14, "radius": 0.48},
		{"count": 19, "radius": 0.64},
		{"count": 23, "radius": 0.80},
		{"count": 25, "radius": 0.94},
	]
	var rows := 14 if detail else 8
	var sides := 8 if detail else 5
	var body_c: Color = pal["stalk"]
	var bulb_c: Color = pal["bubble"]
	var band_c: Color = pal["band"]
	var tip_c: Color = pal["tip"]

	for ring_i in rings.size():
		var r_count := int(rings[ring_i]["count"])
		var r_rad := float(rings[ring_i]["radius"])
		for i in r_count:
			var a := (float(i) + 0.32 * rng.randf() + float(ring_i) * 0.47) * TAU / float(r_count)
			var ca := cos(a)
			var sa := sin(a)
			var root_r := (r_rad + (rng.randf() - 0.5) * 0.095) * disc_radius * _anemone_rim(a)
			var root_h := _anemone_disc_height(r_rad, a) - 0.020
			var reach := (0.025 + 0.086 * rng.randf()) * (0.44 + 0.76 * r_rad)
			var length := (0.056 + 0.090 * rng.randf()) * (1.08 - r_rad * 0.23)
			var curl := (rng.randf() - 0.5) * 0.15
			var bulb_center := 0.79 + rng.randf() * 0.085
			var bulb_width := 0.122 + rng.randf() * 0.038
			var slender := 0.0049 + 0.0054 * rng.randf()
			var swollen := (0.0055 + 0.0098 * rng.randf()) * (0.42 if (i % 8 == 0) else 1.0)
			var pigment := 0.86 + 0.26 * rng.randf()
			var wave := rng.randf() * TAU
			var radial := Vector3(ca, 0.0, sa)
			var t_base := verts.size()

			var eval_path := func(t: float) -> Vector3:
				var tr := pow(t, 1.2)
				return Vector3(
					ca * (root_r + reach * tr) - sa * curl * t * t + 0.007 * t * sin(t * 4.4 + wave),
					root_h + length * sin(t * (1.54 + 0.31 * sin(wave))) + 0.010 * t,
					sa * (root_r + reach * tr) * 0.94 + ca * curl * t * t + 0.007 * t * cos(t * 4.9 + wave)
				)

			for j in rows + 1:
				var t := float(j) / float(rows)
				var p: Vector3 = eval_path.call(t)
				var p_next: Vector3 = eval_path.call(minf(1.0, t + 0.008))
				var p_prev: Vector3 = eval_path.call(maxf(0.0, t - 0.008))
				var tangent := (p_next - p_prev).normalized()
				var side_v := tangent.cross(radial)
				if side_v.length_squared() < 1e-6:
					side_v = tangent.cross(Vector3.RIGHT)
				side_v = side_v.normalized()
				var cross_v := tangent.cross(side_v).normalized()

				var sw_arg := (t - bulb_center) / bulb_width
				var swelling := exp(-(sw_arg * sw_arg))
				var cl_arg := maxf(0.0, (t - 0.85) / 0.15)
				var closure := sqrt(maxf(0.0004, 1.0 - cl_arg * cl_arg))
				var rad := (slender * (1.0 - 0.38 * t) + swollen * swelling) * closure

				var b_arg := (t - bulb_center + 0.067) / 0.047
				var shade := body_c.lerp(bulb_c, swelling * 0.93).lerp(band_c, exp(-(b_arg * b_arg)) * 0.31).lerp(tip_c, smoothstep(0.83, 1.0, t) * 0.72)
				shade *= pigment * (0.80 + 0.25 * smoothstep(0.05, 0.67, t))
				shade.a = 1.0

				for k in sides + 1:
					var u := float(k) / float(sides)
					var theta := u * TAU
					var variation := 1.0 + 0.034 * sin(theta * 3.0 + wave) + 0.026 * cos(theta * 7.0 + t * 14.0)
					var pt := p + side_v * (cos(theta) * rad * variation) + cross_v * (sin(theta) * rad * (1.0 - 0.064 * swelling))
					verts.append(pt)
					uvs.append(Vector2(u, t))
					cols.append(shade)
					if k == 0:
						seams.append([t_base + j * (sides + 1), t_base + j * (sides + 1) + sides])
					if j < rows and k < sides:
						var first := t_base + j * (sides + 1) + k
						var nxt := first + sides + 1
						# Swap winding from Three.js CCW (first, first+1, next) -> Godot CW (first, next, first+1)
						idx.append(first)
						idx.append(nxt)
						idx.append(first + 1)
						idx.append(first + 1)
						idx.append(nxt)
						idx.append(nxt + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _compute_normals_cw(verts, idx, seams)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_anemones() -> void:
	anemones_root = Node3D.new()
	anemones_root.name = "G25SeaAnemones"
	add_child(anemones_root)

	_anemone_meshes = [
		{"near": _build_anemone_mesh(0, true), "far": _build_anemone_mesh(0, false)},
		{"near": _build_anemone_mesh(1, true), "far": _build_anemone_mesh(1, false)},
	]

	var shader := load(ANEMONE_SHADER_PATH) as Shader
	if shader != null:
		_anemone_mat = ShaderMaterial.new()
		_anemone_mat.shader = shader
		_anemone_mat.set_shader_parameter("waterline", waterline)
		_anemone_mat.set_shader_parameter("solar_weight", _solar)
		_anemone_mat.set_shader_parameter("sun_direction", _sun)
		if _focus_tex != null:
			_anemone_mat.set_shader_parameter("focus_atlas", _focus_tex)

	for spec in config.get("anemones", []):
		var cid := str(spec.get("outcrop", ""))
		var ridx := int(spec.get("rockIdx", 0))
		var rocks: Array = _outcrop_rocks.get(cid, [])
		if rocks.is_empty() or ridx >= rocks.size():
			continue
		var rock_rec: Dictionary = rocks[ridx]
		var face_a: Array = spec.get("face", [0.0, 1.0, 0.0])
		var outward := Vector3(float(face_a[0]), float(face_a[1]), float(face_a[2])).normalized()
		var variant := int(spec.get("variant", 0)) % _anemone_meshes.size()
		var sc := float(spec.get("scale", 1.0))
		var turn := float(spec.get("turn", 0.0))

		# Initial placement on rock bounding shell; refined onto exact rock mesh face via physics raycast once tree physics ticks.
		var rc: Vector3 = rock_rec["center"]
		var rsz: Vector3 = rock_rec["size"]
		var approx_pt := rc + Vector3(outward.x * rsz.x * 0.42, outward.y * rsz.y * 0.42, outward.z * rsz.z * 0.42)

		var mi := MeshInstance3D.new()
		mi.name = str(spec.get("id", "anemone"))
		mi.mesh = _anemone_meshes[variant]["far"]
		mi.material_override = _anemone_mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.position = approx_pt
		mi.quaternion = _quat_from_up_to(outward) * Quaternion(Vector3.UP, turn)
		mi.scale = Vector3.ONE * sc
		anemones_root.add_child(mi)

		_anemones.append({
			"id": str(spec.get("id", "anemone")),
			"node": mi,
			"rock_rec": rock_rec,
			"outward": outward,
			"variant": variant,
			"scale": sc,
			"turn": turn,
			"normal": outward,
			"ray_grounded": false,
			"lod": "far",
		})


static func _quat_from_up_to(target_n: Vector3) -> Quaternion:
	var n := target_n.normalized()
	var d := Vector3.UP.dot(n)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		return Quaternion(Vector3.RIGHT, PI)
	var axis := Vector3.UP.cross(n).normalized()
	return Quaternion(axis, acos(clampf(d, -1.0, 1.0)))


func _ground_anemones_to_rocks() -> void:
	if _anemones_grounded or not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var grounded_any := false
	for a in _anemones:
		var rock_rec: Dictionary = a["rock_rec"]
		var rc: Vector3 = rock_rec["center"]
		var outward: Vector3 = a["outward"]
		var from_p := rc + outward * 4.5
		var to_p := rc - outward * 1.2
		var ray := PhysicsRayQueryParameters3D.create(from_p, to_p, 3)
		ray.collide_with_areas = false
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			var hit_p: Vector3 = hit["position"]
			var hit_n: Vector3 = hit["normal"].normalized()
			if hit_n.y < 0.15:
				hit_n = (hit_n + Vector3.UP * 0.45).normalized()
			var mi: MeshInstance3D = a["node"]
			mi.position = hit_p - hit_n * 0.036
			mi.quaternion = _quat_from_up_to(hit_n) * Quaternion(Vector3.UP, float(a["turn"]))
			a["normal"] = hit_n
			a["ray_grounded"] = true
			grounded_any = true
	if grounded_any:
		_anemones_grounded = true


# --- Procedural Spotted Garden Eels (exact port of bluetime reef-discoveries.ts) ---

static func _build_garden_eel_mesh() -> ArrayMesh:
	var rows := 28
	var sides := 14
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var seams: Array = []

	for row in rows + 1:
		var t := float(row) / float(rows)
		var h_arg := (t - 0.909) / 0.074
		var head := exp(-(h_arg * h_arg))
		var c_arg := maxf(0.0, (t - 0.924) / 0.076)
		var cap := sqrt(maxf(0.0002, 1.0 - c_arg * c_arg))
		var radius := (0.0135 + 0.0028 * sin(t * 2.2) + head * 0.0078) * cap
		var bow := 0.066 * pow(t, 4.0) + 0.019 * t * t
		for side in sides + 1:
			var u := float(side) / float(sides)
			var a := u * TAU
			verts.append(Vector3(sin(a) * radius, t * EEL_LENGTH, bow + cos(a) * radius * (1.0 + 0.22 * head)))
			uvs.append(Vector2(u, t))
			cols.append(Color.WHITE)
			if side == 0:
				seams.append([row * (sides + 1), row * (sides + 1) + sides])
			if row < rows and side < sides:
				var i := row * (sides + 1) + side
				# Swap Three.js CCW (i, i+1, i+sides+1) -> Godot CW (i, i+sides+1, i+1)
				idx.append(i)
				idx.append(i + sides + 1)
				idx.append(i + 1)
				idx.append(i + 1)
				idx.append(i + sides + 1)
				idx.append(i + sides + 2)

	var base_v := verts.size()
	var tip_v := base_v + 1
	var end_row := rows * (sides + 1)
	verts.append(Vector3(0.0, 0.0, 0.0))
	verts.append(Vector3(0.0, EEL_LENGTH, 0.085))
	uvs.append(Vector2(0.5, 0.0))
	uvs.append(Vector2(0.5, 1.0))
	cols.append(Color.WHITE)
	cols.append(Color.WHITE)
	for side in sides:
		idx.append(side)
		idx.append(side + 1)
		idx.append(base_v)
		idx.append(end_row + side)
		idx.append(tip_v)
		idx.append(end_row + side + 1)

	# Add golden-iris & dark-pupil eyes on both sides of the head
	var eye_specs := [
		[0.0062, 0.0205, Color(0.60, 0.486, 0.314)],
		[0.0038, 0.0245, Color(0.067, 0.063, 0.075)],
	]
	for sign_v in [-1.0, 1.0]:
		for es in eye_specs:
			var er := float(es[0])
			var ex := float(es[1]) * float(sign_v)
			var ec: Color = es[2]
			var eb := verts.size()
			var stacks := 5
			var slices := 8
			for st in stacks + 1:
				var phi := PI * float(st) / float(stacks)
				for sl in slices + 1:
					var th := TAU * float(sl) / float(slices)
					var vx := er * 0.62 * sin(phi) * cos(th) + ex
					var vy := er * 1.00 * cos(phi) + 0.529
					var vz := er * 0.87 * sin(phi) * sin(th) + 0.070
					verts.append(Vector3(vx, vy, vz))
					uvs.append(Vector2(0.08, 0.91))
					cols.append(ec)
					if st < stacks and sl < slices:
						var i := eb + st * (slices + 1) + sl
						idx.append(i)
						idx.append(i + 1)
						idx.append(i + slices + 1)
						idx.append(i + 1)
						idx.append(i + slices + 2)
						idx.append(i + slices + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _compute_normals_cw(verts, idx, seams)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _build_garden_eels() -> void:
	eels_root = Node3D.new()
	eels_root.name = "G25GardenEels"
	add_child(eels_root)

	var eel_mesh := _build_garden_eel_mesh()
	var eel_shader := load(EEL_SHADER_PATH) as Shader
	var eel_col := load(EEL_COLOR_PATH) as Texture2D
	var eel_nrm := load(EEL_NORMAL_PATH) as Texture2D
	if eel_shader != null:
		_eel_mat = ShaderMaterial.new()
		_eel_mat.shader = eel_shader
		if eel_col != null:
			_eel_mat.set_shader_parameter("albedo_tex", eel_col)
		if eel_nrm != null:
			_eel_mat.set_shader_parameter("normal_tex", eel_nrm)
		if _focus_tex != null:
			_eel_mat.set_shader_parameter("focus_atlas", _focus_tex)
		_eel_mat.set_shader_parameter("waterline", waterline)
		_eel_mat.set_shader_parameter("solar_weight", _solar)
		_eel_mat.set_shader_parameter("sun_direction", _sun)

	var burrow_shader := load(BURROW_SHADER_PATH) as Shader
	if burrow_shader != null:
		_burrow_mat = ShaderMaterial.new()
		_burrow_mat.shader = burrow_shader

	var b_verts := PackedVector3Array()
	var b_uvs := PackedVector2Array()
	var b_idx := PackedInt32Array()

	for col_spec in config.get("gardenEelColonies", []):
		var cid := str(col_spec.get("id", "eel_colony"))
		var c_a: Array = col_spec.get("centerXZ", [33.4, 13.6])
		var cx := float(c_a[0])
		var cz := float(c_a[1])
		var count := int(col_spec.get("count", 10))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(col_spec.get("seed", 4101))

		for i in count:
			var angle := float(i) * 2.39996 + 0.25 * rng.randf()
			var rad := 0.0 if i == 0 else 0.48 * sqrt(float(i))
			var ex := cx + cos(angle) * rad
			var ez := cz + sin(angle) * rad * 0.78
			var ey := _sample_bed(ex, ez)
			if ey > waterline - 1.2:
				continue
			var s := rng.randf()
			_eels.append({
				"id": "%s_%02d" % [cid, i],
				"colony": cid,
				"x": ex,
				"y": ey,
				"z": ez,
				"seed": s,
				"size": 0.85 + s * 0.30,
				"yaw": s * 0.90 + 0.27,
				"alert": 2.65 + s * 0.75,
				"exposed": 1.0,
				"hold": 0.0,
				"ever_retracted": false,
				"ever_reemerged": false,
			})
			# 3x3 terrain-conforming burrow opening decal (exact reef-discoveries.ts)
			var base_b := b_verts.size()
			for r in 3:
				for c in 3:
					var bx := ex + float(c - 1) * 0.135
					var bz := ez + float(r - 1) * 0.135
					b_verts.append(Vector3(bx, _sample_bed(bx, bz) + 0.012, bz))
					b_uvs.append(Vector2(float(c) * 0.5, float(r) * 0.5))
					if r < 2 and c < 2:
						var bi := base_b + r * 3 + c
						b_idx.append(bi)
						b_idx.append(bi + 1)
						b_idx.append(bi + 3)
						b_idx.append(bi + 1)
						b_idx.append(bi + 4)
						b_idx.append(bi + 3)

	if not b_verts.is_empty() and _burrow_mat != null:
		var b_arr := []
		b_arr.resize(Mesh.ARRAY_MAX)
		b_arr[Mesh.ARRAY_VERTEX] = b_verts
		b_arr[Mesh.ARRAY_TEX_UV] = b_uvs
		b_arr[Mesh.ARRAY_INDEX] = b_idx
		var b_mesh := ArrayMesh.new()
		b_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b_arr)
		var b_mi := MeshInstance3D.new()
		b_mi.name = "BurrowOpenings"
		b_mi.mesh = b_mesh
		b_mi.material_override = _burrow_mat
		b_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		b_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eels_root.add_child(b_mi)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = eel_mesh
	mm.instance_count = maxi(1, _eels.size())
	mm.visible_instance_count = 0

	_eel_mmi = MultiMeshInstance3D.new()
	_eel_mmi.name = "GardenEelsMultiMesh"
	_eel_mmi.multimesh = mm
	_eel_mmi.material_override = _eel_mat
	_eel_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_eel_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Large enough AABB to cover all 3 colonies cleanly
	_eel_mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(36.0, 12.0, 30.0))
	eels_root.add_child(_eel_mmi)


func update_sun(solar_weight: float, sun_direction: Vector3) -> void:
	_solar = solar_weight
	_sun = sun_direction
	for t in _turtles:
		var m: ShaderMaterial = t["mat"]
		m.set_shader_parameter("solar_weight", solar_weight)
		m.set_shader_parameter("sun_direction", sun_direction)
	for o in _octopuses:
		var sm: ShaderMaterial = o["skin_mat"]
		sm.set_shader_parameter("solar_weight", solar_weight)
		sm.set_shader_parameter("sun_direction", sun_direction)
		if o["feat_mat"] != null:
			var fm: ShaderMaterial = o["feat_mat"]
			fm.set_shader_parameter("solar_weight", solar_weight)
			fm.set_shader_parameter("sun_direction", sun_direction)
	if _anemone_mat != null:
		_anemone_mat.set_shader_parameter("solar_weight", solar_weight)
		_anemone_mat.set_shader_parameter("sun_direction", sun_direction)
	if _eel_mat != null:
		_eel_mat.set_shader_parameter("solar_weight", solar_weight)
		_eel_mat.set_shader_parameter("sun_direction", sun_direction)


func set_paused(is_paused: bool) -> void:
	paused = is_paused


func stop_for_exit() -> void:
	_stopping = true
	visible = false


func update(delta: float, diver_pos: Vector3, camera_pos: Vector3, indoors: bool, water_mix: float) -> void:
	if _stopping or paused:
		return
	var dt := clampf(delta, 0.0, 0.05)

	# Ground anemones via physics raycast once StaticBody3D outcrops are registered in physics world
	if not _anemones_grounded and Engine.get_physics_frames() >= 3:
		_ground_anemones_to_rocks()

	var horiz_dist := Vector2(camera_pos.x - anchor_xz.x, camera_pos.z - anchor_xz.y).length()
	_last_dist_m = horiz_dist
	_last_cam_y = camera_pos.y

	var above_far := (indoors or (water_mix < 0.01 and camera_pos.y > waterline + above_water_hide_margin))
	_last_above_water_hidden = above_far

	if budget_active and (above_far or horiz_dist > suspend_radius_m):
		budget_active = false
		visible = false
		return
	elif not budget_active and (not above_far and horiz_dist < active_radius_m):
		budget_active = true
		visible = true
	if not budget_active:
		return

	if coast_stream != null and is_instance_valid(coast_stream):
		var cs_solar := float(coast_stream._solar)
		var cs_sun: Vector3 = coast_stream._sun
		if absf(cs_solar - _solar) > 0.002 or cs_sun.distance_squared_to(_sun) > 1e-4:
			update_sun(cs_solar, cs_sun)
	_sim_time += dt
	var diver_underwater := water_mix > 0.05 or diver_pos.y < waterline + 0.25

	for t in _turtles:
		_update_single_turtle(t, _sim_time, dt, diver_pos, diver_underwater)

	for o in _octopuses:
		_update_single_octopus(o, _sim_time, dt, diver_pos, camera_pos, diver_underwater)

	_update_anemones(_sim_time, camera_pos)
	_update_garden_eels(_sim_time, dt, diver_pos, camera_pos, diver_underwater)


# --- Species 1: Sea Turtle ---

static func _turtle_cycle(t: float) -> float:
	return t * 0.61 + 0.071 * sin(t * 0.24)


static func _turtle_route_time(t: float, cycle: float) -> float:
	return t - 0.112 * sin(cycle * TAU + 0.54)


func _eval_turtle_pos(rec: Dictionary, rt: float, cycle: float) -> Vector3:
	var c: Vector2 = rec["center"]
	var fx := float(rec["freq_x"])
	var fz := float(rec["freq_z"])
	var ph := float(rec["phase"])
	var ax := float(rec["amp_x"])
	var az := float(rec["amp_z"])
	var x := c.x + sin(rt * fx + ph) * ax
	var z := c.y + sin(rt * fz + ph * 1.37) * az
	var bed := _sample_bed(x, z)
	var bob := 0.12 * sin(rt * 0.30 + ph) + 0.055 * cos(cycle * TAU)
	var min_y := maxf(bed + float(rec["min_bed_clear"]), -7.8)
	var max_y := waterline - float(rec["min_surf_clear"])
	var desired_y := maxf(bed + float(rec["height_above_bed"]), -6.5) + bob
	var y := clampf(desired_y, min_y, maxf(min_y, max_y))
	return Vector3(x, y, z)


func _probe_turtle_rock_roof(wx: float, wz: float, dir_xz: Vector2) -> Vector2:
	var base_bed := _sample_bed(wx, wz)
	if not is_inside_tree() or get_world_3d() == null or Engine.get_physics_frames() < 3:
		return Vector2(base_bed, base_bed)
	var space := get_world_3d().direct_space_state
	if space == null:
		return Vector2(base_bed, base_bed)
	var fwd := dir_xz.normalized() if dir_xz.length_squared() > 1e-6 else Vector2(1.0, 0.0)
	var side := Vector2(-fwd.y, fwd.x)
	var local_top := base_bed
	var ahead_top := base_bed
	var local_probes: Array[Vector2] = [
		Vector2.ZERO,
		fwd * 0.80,
		-fwd * 0.80,
		side * 1.10,
		-side * 1.10,
	]
	for off: Vector2 in local_probes:
		var px: float = wx + off.x
		var pz: float = wz + off.y
		var ray := PhysicsRayQueryParameters3D.create(Vector3(px, waterline + 0.05, pz), Vector3(px, -20.0, pz), 1)
		ray.collide_with_areas = false
		ray.hit_back_faces = true
		var hit := space.intersect_ray(ray)
		_la02_turtle_queries += 1
		if not hit.is_empty():
			local_top = maxf(local_top, float(hit["position"].y))
	ahead_top = local_top
	var ahead_probes: Array[Vector2] = [
		fwd * 1.45,
		fwd * 1.45 + side * 1.05,
		fwd * 1.45 - side * 1.05,
		fwd * 2.75,
		fwd * 2.75 + side * 1.05,
		fwd * 2.75 - side * 1.05,
	]
	for off: Vector2 in ahead_probes:
		var px: float = wx + off.x
		var pz: float = wz + off.y
		var ray := PhysicsRayQueryParameters3D.create(Vector3(px, waterline + 0.05, pz), Vector3(px, -20.0, pz), 1)
		ray.collide_with_areas = false
		ray.hit_back_faces = true
		var hit := space.intersect_ray(ray)
		_la02_turtle_queries += 1
		if not hit.is_empty():
			ahead_top = maxf(ahead_top, float(hit["position"].y))
	return Vector2(local_top, ahead_top)


func _update_single_turtle(rec: Dictionary, t: float, dt: float, diver_pos: Vector3, diver_underwater: bool) -> void:
	var node: MeshInstance3D = rec["node"]
	var mat: ShaderMaterial = rec["mat"]
	if not life_art_02_enabled:
		var cycle := _turtle_cycle(t + float(rec["phase"]) * 2.1)
		var rt := _turtle_route_time(t, cycle)
		var base_pos := _eval_turtle_pos(rec, rt, cycle)
		var next_pos := _eval_turtle_pos(rec, rt + 0.25, cycle + 0.15)

		# Gentle diver personal-space steering (calmly curves aside rather than colliding)
		var target_avoid := Vector3.ZERO
		if diver_underwater:
			var from_diver := base_pos - diver_pos
			var d := from_diver.length()
			if d < 3.4 and d > 0.01:
				var push := (1.0 - d / 3.4) * 1.35
				target_avoid = Vector3(from_diver.x, maxf(0.0, from_diver.y) * 0.35, from_diver.z).normalized() * push
		var avoid: Vector3 = rec["avoid_offset"]
		if dt > 0.0:
			avoid = avoid.lerp(target_avoid, 1.0 - exp(-dt * 2.2))
		else:
			avoid = target_avoid
		rec["avoid_offset"] = avoid

		var pos := base_pos + avoid
		var bed := _sample_bed(pos.x, pos.z)
		var min_y := bed + float(rec["min_bed_clear"])
		var max_y := waterline - float(rec["min_surf_clear"])
		pos.y = clampf(pos.y, min_y, maxf(min_y, max_y))

		var vel := (next_pos - base_pos)
		var horiz_spd := maxf(0.001, Vector2(vel.x, vel.z).length())
		var yaw := atan2(-vel.z, vel.x)
		var climb := clampf(atan2(vel.y, horiz_spd), -0.32, 0.32)
		var stroke_roll := 0.042 * sin(cycle * TAU)

		var dist_sq := pos.distance_squared_to(diver_pos)
		node.visible = dist_sq < turtle_vis_dist * turtle_vis_dist and pos.y < waterline - 0.35
		node.position = pos
		# Turtle mesh forward is +X, up is +Y, left/right is +/-Z
		node.rotation = Vector3(stroke_roll, yaw, climb)
		mat.set_shader_parameter("swim_cycle", cycle)

		rec["last_cycle"] = cycle
		rec["last_bed_clear"] = pos.y - bed
		rec["last_surf_clear"] = waterline - pos.y
		rec["last_yaw"] = yaw
		return

	# LIFE-ART-02 (OP-15): Calm stroke-glide cadence, decoupled body bob (no seesaw derivative!),
	# smooth attitude/turn banking, and throttled lookahead rock-outcrop clearance.
	var ph := float(rec["phase"])
	var cycle := (t + ph * 2.1) * 0.44 + 0.055 * sin((t + ph) * 0.22)
	var rt := t - 0.145 * sin(cycle * TAU + 0.54)
	var c: Vector2 = rec["center"]
	var fx := float(rec["freq_x"])
	var fz := float(rec["freq_z"])
	var ax := float(rec["amp_x"])
	var az := float(rec["amp_z"])
	var x := c.x + sin(rt * fx + ph) * ax
	var z := c.y + sin(rt * fz + ph * 1.37) * az
	var dx := cos(rt * fx + ph) * ax * fx
	var dz := cos(rt * fz + ph * 1.37) * az * fz
	var route_dir := Vector2(dx, dz)

	var base_bed := _sample_bed(x, z)
	var rough_y := clampf(maxf(base_bed + float(rec["height_above_bed"]), -6.5), maxf(base_bed + float(rec["min_bed_clear"]), -7.8), waterline - float(rec["min_surf_clear"]))
	var base_pos_approx := Vector3(x, rough_y, z)

	var target_avoid := Vector3.ZERO
	if diver_underwater:
		var from_diver := base_pos_approx - diver_pos
		var d := from_diver.length()
		if d < 3.4 and d > 0.01:
			var push := (1.0 - d / 3.4) * 1.35
			target_avoid = Vector3(from_diver.x, maxf(0.0, from_diver.y) * 0.35, from_diver.z).normalized() * push
	var avoid: Vector3 = rec["avoid_offset"]
	if dt > 0.0:
		avoid = avoid.lerp(target_avoid, 1.0 - exp(-dt * 2.0))
	else:
		avoid = target_avoid
	rec["avoid_offset"] = avoid

	var px := x + avoid.x
	var pz := z + avoid.z
	var bed := _sample_bed(px, pz)

	if t >= float(rec["next_probe"]) or not bool(rec["la02_init"]):
		var roofs := _probe_turtle_rock_roof(px, pz, route_dir)
		rec["rock_roof"] = roofs.x
		rec["ahead_roof"] = roofs.y
		rec["next_probe"] = t + 0.12
	var local_roof := maxf(bed, float(rec["rock_roof"]))
	var ahead_roof := maxf(local_roof, float(rec["ahead_roof"]))
	var sc := float(rec["scale"])
	var rock_clear := 0.88 * sc + 0.32
	var bed_floor := maxf(bed + float(rec["min_bed_clear"]), -7.8)
	var min_y := maxf(bed_floor, local_roof + rock_clear)
	var cruise_max_y := waterline - float(rec["min_surf_clear"])
	var surf_safe_max_y := waterline - 0.58
	var max_y := maxf(cruise_max_y, minf(ahead_roof + rock_clear, surf_safe_max_y))
	var desired_cruise_y := clampf(maxf(maxf(bed + float(rec["height_above_bed"]), ahead_roof + rock_clear), -6.5) + avoid.y, min_y, maxf(min_y, max_y))

	if not bool(rec["la02_init"]):
		rec["smooth_cruise_y"] = desired_cruise_y
		rec["smooth_yaw"] = atan2(-route_dir.y, route_dir.x)
		rec["smooth_pitch"] = 0.0
		rec["smooth_roll"] = 0.0
		rec["smooth_pos"] = Vector3(px, desired_cruise_y, pz)
		rec["la02_init"] = true

	var prev_cruise_y := float(rec["smooth_cruise_y"])
	var y_rate := 3.2 if desired_cruise_y > prev_cruise_y else 1.05
	var smooth_cruise_y := lerpf(prev_cruise_y, desired_cruise_y, 1.0 - exp(-dt * y_rate)) if dt > 0.0 else desired_cruise_y
	if dt > 0.0:
		var max_step := 1.45 * dt
		smooth_cruise_y = clampf(smooth_cruise_y, prev_cruise_y - max_step, prev_cruise_y + max_step)
	smooth_cruise_y = clampf(smooth_cruise_y, bed_floor, maxf(bed_floor, max_y))
	rec["smooth_cruise_y"] = smooth_cruise_y

	# Apply buoyant stroke-coupled vertical bob AFTER cruise height (never differentiated into climb!)
	var bob := 0.070 * sin(rt * 0.28 + ph) + 0.045 * cos(cycle * TAU - 0.35)
	var pos := Vector3(px, clampf(smooth_cruise_y + bob, bed_floor, maxf(bed_floor, surf_safe_max_y)), pz)

	var prev_pos: Vector3 = rec["smooth_pos"]
	rec["smooth_pos"] = pos
	var disp := Vector2(pos.x - prev_pos.x, pos.z - prev_pos.z)
	var h_dir := (disp / dt) if (dt > 0.001 and disp.length() > 0.0015) else route_dir
	var target_yaw := atan2(-h_dir.y, h_dir.x)
	var prev_yaw := float(rec["smooth_yaw"])
	var yaw_err := wrapf(target_yaw - prev_yaw, -PI, PI)
	var cur_yaw := prev_yaw + yaw_err * (1.0 - exp(-dt * 3.6)) if dt > 0.0 else target_yaw
	var yaw_rate := wrapf(cur_yaw - prev_yaw, -PI, PI) / maxf(dt, 0.001) if dt > 0.001 else 0.0
	rec["smooth_yaw"] = cur_yaw

	# Low-frequency terrain/rock climb pitch + subtle living stroke-glide pitch (~+-2.6 deg, no seesaw!)
	var cruise_dy := (smooth_cruise_y - prev_cruise_y) / maxf(dt, 0.001) if dt > 0.001 else 0.0
	var horiz_spd := maxf(0.28, h_dir.length())
	var terrain_pitch := clampf(atan2(cruise_dy, horiz_spd), -0.18, 0.18)
	var stroke_pitch := 0.046 * sin(cycle * TAU - 0.55)
	var target_pitch := clampf(terrain_pitch + stroke_pitch, -0.22, 0.22)
	var cur_pitch := lerpf(float(rec["smooth_pitch"]), target_pitch, 1.0 - exp(-dt * 3.0)) if dt > 0.0 else target_pitch
	rec["smooth_pitch"] = cur_pitch

	# Gentle turn banking + subtle stroke roll
	var target_roll := clampf(-yaw_rate * 0.40 + 0.028 * sin(cycle * TAU), -0.20, 0.20)
	var cur_roll := lerpf(float(rec["smooth_roll"]), target_roll, 1.0 - exp(-dt * 2.8)) if dt > 0.0 else target_roll
	rec["smooth_roll"] = cur_roll

	var dist_sq := pos.distance_squared_to(diver_pos)
	node.visible = dist_sq < turtle_vis_dist * turtle_vis_dist and pos.y < waterline - 0.35
	# Turtle mesh forward is +X, up is +Y, right is +Z
	var basis := Basis(Vector3.UP, cur_yaw) * Basis(Vector3.BACK, cur_pitch) * Basis(Vector3.RIGHT, cur_roll)
	node.transform = Transform3D(basis.scaled_local(Vector3.ONE * sc), pos)
	mat.set_shader_parameter("swim_cycle", cycle)

	rec["last_cycle"] = cycle
	rec["last_bed_clear"] = pos.y - bed
	rec["last_surf_clear"] = waterline - pos.y
	rec["last_yaw"] = cur_yaw
	_la02_turtle_updates += 1


# --- Species 2: Common Octopus (5-state machine + obstacle-checked rock shelter escape) ---

func _octopus_spot_walkable(space: PhysicsDirectSpaceState3D, wx: float, wz: float) -> bool:
	var bed := _sample_bed(wx, wz)
	if bed > waterline - 1.1 or bed < waterline - 18.0:
		return false
	if space == null:
		return true
	var sphere := SphereShape3D.new()
	sphere.radius = 0.34
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = OBSTACLE_MASK
	probe.collide_with_areas = false
	probe.transform = Transform3D(Basis.IDENTITY, Vector3(wx, bed + 0.44, wz))
	return space.intersect_shape(probe, 1).is_empty()


func _octopus_los_blocked(space: PhysicsDirectSpaceState3D, eye_p: Vector3, target_p: Vector3) -> bool:
	if space == null:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye_p, target_p + Vector3(0.0, 0.28, 0.0), 3)
	ray.collide_with_areas = false
	var hit := space.intersect_ray(ray)
	return not hit.is_empty()


func _compute_octopus_escape_path(rec: Dictionary, diver_pos: Vector3) -> Array:
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree() and get_world_3d() != null:
		space = get_world_3d().direct_space_state
	var origin: Vector3 = rec["node"].position
	var home: Vector3 = rec["home"]
	var sh_center: Vector2 = rec["shelter_center"]
	var step := 0.72

	var cells: Array = [{"gx": 0, "gz": 0, "steps": 0, "parent": -1}]
	var visited := {0: true}
	var dirs := [[1, 0], [0, -1], [-1, 0], [0, 1]]
	var ci := 0
	while ci < cells.size():
		var p: Dictionary = cells[ci]
		ci += 1
		if int(p["steps"]) >= 12:
			continue
		for d in dirs:
			var gx := int(p["gx"]) + int(d[0])
			var gz := int(p["gz"]) + int(d[1])
			var key := gx + gz * 64
			if visited.has(key):
				continue
			var wx := origin.x + float(gx) * step
			var wz := origin.z + float(gz) * step
			if Vector2(wx - home.x, wz - home.z).length() > 8.5:
				continue
			if not _octopus_spot_walkable(space, wx, wz):
				visited[key] = true
				continue
			var mx := origin.x + (float(gx) - float(d[0]) * 0.5) * step
			var mz := origin.z + (float(gz) - float(d[1]) * 0.5) * step
			if not _octopus_spot_walkable(space, mx, mz):
				continue
			visited[key] = true
			cells.append({"gx": gx, "gz": gz, "steps": int(p["steps"]) + 1, "parent": ci - 1})

	var best_idx := -1
	var best_score := -1e9
	for i in cells.size():
		var cell: Dictionary = cells[i]
		if int(cell["steps"]) < 3:
			continue
		var wx := origin.x + float(cell["gx"]) * step
		var wz := origin.z + float(cell["gz"]) * step
		var wy := _sample_bed(wx, wz)
		var end_p := Vector3(wx, wy, wz)
		var dist_diver := Vector2(wx - diver_pos.x, wz - diver_pos.z).length()
		var dist_rock := Vector2(wx - sh_center.x, wz - sh_center.y).length()
		var blocked := _octopus_los_blocked(space, diver_pos, end_p)
		# Prefer spots shielded behind the rock outcrop and close to the rock flank
		var score := dist_diver * 0.9 - float(cell["steps"]) * 0.18 + (6.5 if blocked else 0.0) - maxf(0.0, dist_rock - 3.6) * 0.85
		if score > best_score:
			best_score = score
			best_idx = i

	if best_idx < 0:
		return []
	var path: Array = []
	var cur := best_idx
	while cur > 0:
		var c: Dictionary = cells[cur]
		var wx := origin.x + float(c["gx"]) * step
		var wz := origin.z + float(c["gz"]) * step
		path.append(Vector3(wx, _sample_bed(wx, wz), wz))
		cur = int(c["parent"])
	path.reverse()
	return path


func _octopus_follow_route(rec: Dictionary, dt: float, speed: float) -> bool:
	var route: Array = rec["route"]
	var wp := int(rec["waypoint"])
	if wp >= route.size():
		return true
	var node: Node3D = rec["node"]
	var target: Vector3 = route[wp]
	var dx := target.x - node.position.x
	var dz := target.z - node.position.z
	var dist := sqrt(dx * dx + dz * dz)
	if dist < 0.05:
		rec["waypoint"] = wp + 1
		return int(rec["waypoint"]) >= route.size()

	# Lead with dorsal mantle (-Z local) like bluetime octopus.ts
	var yaw := node.rotation.y
	var desired_yaw := atan2(-dx, -dz)
	var err := wrapf(desired_yaw - yaw, -PI, PI)
	var turn_rate := float(rec["turn_rate"])
	var wanted := clampf(err * 4.4, -2.1, 2.1)
	turn_rate += clampf(wanted - turn_rate, -dt * 8.0, dt * 8.0)
	rec["turn_rate"] = turn_rate
	var rot_step := clampf(turn_rate * dt, minf(0.0, err), maxf(0.0, err))
	node.rotation.y = yaw + rot_step

	var facing := 1.0 - smoothstep(0.21, 1.62, absf(err) - absf(rot_step))
	var travel := minf(dist, dt * speed * maxf(0.25, facing))
	node.position.x += dx * travel / dist
	node.position.z += dz * travel / dist
	if travel >= dist - 0.02:
		rec["waypoint"] = wp + 1
	return int(rec["waypoint"]) >= route.size()


func _update_single_octopus(rec: Dictionary, t: float, dt: float, diver_pos: Vector3, camera_pos: Vector3, diver_underwater: bool) -> void:
	var node: Node3D = rec["node"]
	var dist_cam := node.position.distance_to(camera_pos)
	node.visible = dist_cam < octopus_vis_dist
	if not node.visible and str(rec["state"]) == "resting":
		return

	var dist := node.position.distance_to(diver_pos)
	var state := str(rec["state"])

	if state == "resting" and diver_underwater and dist < float(rec["alert_dist"]):
		state = "alert"
		rec["since"] = t
		rec["trail"] = [node.position]
		rec["states_visited"]["alert"] = true
	elif state == "alert" and (t - float(rec["since"])) > float(rec["alert_hold_s"]):
		var route := _compute_octopus_escape_path(rec, diver_pos)
		rec["route"] = route
		rec["waypoint"] = 0
		rec["hidden_since"] = t
		rec["retreats"] = int(rec["retreats"]) + 1
		if route.is_empty():
			state = "sheltered"
			rec["states_visited"]["sheltered"] = true
		else:
			state = "retreating"
			rec["states_visited"]["retreating"] = true

	var is_retreating := (state == "retreating")
	var is_returning := (state == "returning")
	var target_glide := 1.0 if is_retreating else (0.08 if is_returning else 0.0)
	var glide := float(rec["glide"])
	glide += (target_glide - glide) * (1.0 - exp(-dt * (5.7 if is_retreating else 4.4)))
	rec["glide"] = glide

	var flow_phase := float(rec["flow_phase"]) + dt * (5.4 if is_retreating else 3.5)
	rec["flow_phase"] = flow_phase
	var jet := pow(maxf(0.0, sin(flow_phase)), 2.0)
	rec["jet"] = jet

	if is_retreating:
		var prev_wp := int(rec["waypoint"])
		var arrived := _octopus_follow_route(rec, dt, (0.88 + 1.35 * jet) * (0.46 + 0.54 * glide))
		var route: Array = rec["route"]
		var trail: Array = rec["trail"]
		for k in range(prev_wp, int(rec["waypoint"])):
			if k < route.size():
				trail.append(route[k])
		if arrived:
			state = "sheltered"
			rec["hidden_since"] = t
			rec["states_visited"]["sheltered"] = true
	elif state == "sheltered":
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if (is_inside_tree() and get_world_3d() != null) else null
		if diver_underwater and dist < float(rec["rehide_dist"]) and (t - float(rec["hidden_since"])) > 1.5 and not _octopus_los_blocked(space, diver_pos, node.position):
			var route := _compute_octopus_escape_path(rec, diver_pos)
			if not route.is_empty():
				rec["route"] = route
				rec["waypoint"] = 0
				state = "retreating"
				rec["retreats"] = int(rec["retreats"]) + 1
		elif dist > float(rec["return_dist"]) and (t - float(rec["hidden_since"])) > float(rec["min_shelter_s"]):
			var back: Array = rec["trail"].duplicate()
			back.reverse()
			if back.is_empty():
				back.append(rec["home"])
			rec["route"] = back
			rec["waypoint"] = 0
			state = "returning"
			rec["states_visited"]["returning"] = true
	elif is_returning:
		if diver_underwater and dist < float(rec["alert_dist"]) * 0.80:
			var route := _compute_octopus_escape_path(rec, diver_pos)
			rec["route"] = route
			rec["waypoint"] = 0
			state = "sheltered" if route.is_empty() else "retreating"
		elif _octopus_follow_route(rec, dt, 0.42 + 0.14 * jet):
			state = "resting"
			rec["returns"] = int(rec["returns"]) + 1

	rec["state"] = state
	if not is_retreating and not is_returning:
		rec["turn_rate"] = float(rec["turn_rate"]) * exp(-dt * 6.0)
	rec["turn_flex"] = float(rec["turn_flex"]) + (float(rec["turn_rate"]) / 2.1 - float(rec["turn_flex"])) * (1.0 - exp(-dt * 7.0))

	var target_comp := 1.0 if state == "sheltered" else (0.62 if is_retreating else (0.34 if state == "alert" else 0.0))
	rec["compress"] = float(rec["compress"]) + (target_comp - float(rec["compress"])) * (1.0 - exp(-dt * 3.6))

	var target_camo := 1.0 if state == "sheltered" else (0.25 if state == "resting" else 0.45)
	rec["camouflage"] = float(rec["camouflage"]) + (target_camo - float(rec["camouflage"])) * (1.0 - exp(-dt * 1.4))

	node.position.y = _sample_bed(node.position.x, node.position.z) + 0.014 + glide * (0.068 + 0.078 * jet)

	var breath := sin(t * 2.52 + 0.12 * sin(t * 0.8))
	var sm: ShaderMaterial = rec["skin_mat"]
	sm.set_shader_parameter("sim_time", t)
	sm.set_shader_parameter("breath", breath)
	sm.set_shader_parameter("compress", float(rec["compress"]))
	sm.set_shader_parameter("glide", glide)
	sm.set_shader_parameter("jet", jet)
	sm.set_shader_parameter("turn_flex", float(rec["turn_flex"]))
	sm.set_shader_parameter("flow_phase", flow_phase)
	sm.set_shader_parameter("camouflage", float(rec["camouflage"]))
	if rec["feat_mat"] != null:
		var fm: ShaderMaterial = rec["feat_mat"]
		fm.set_shader_parameter("breath", breath)
		fm.set_shader_parameter("compress", float(rec["compress"]))
		fm.set_shader_parameter("glide", glide)
		fm.set_shader_parameter("jet", jet)
		fm.set_shader_parameter("turn_flex", float(rec["turn_flex"]))


# --- Species 3: Bubble-tip Sea Anemones ---

func _update_anemones(t: float, camera_pos: Vector3) -> void:
	if _anemone_mat != null:
		_anemone_mat.set_shader_parameter("sim_time", t)
	var vis_sq := anemone_vis_dist * anemone_vis_dist
	var near_sq := anemone_near_lod_dist * anemone_near_lod_dist
	for a in _anemones:
		var mi: MeshInstance3D = a["node"]
		var dsq := mi.position.distance_squared_to(camera_pos)
		mi.visible = dsq < vis_sq
		if not mi.visible:
			continue
		var want_near := dsq < near_sq
		var want_lod := "near" if want_near else "far"
		if str(a["lod"]) != want_lod:
			a["lod"] = want_lod
			mi.mesh = _anemone_meshes[int(a["variant"])][want_lod]


# --- Species 4: Spotted Garden Eels ---

func _update_garden_eels(t: float, dt: float, diver_pos: Vector3, camera_pos: Vector3, diver_underwater: bool) -> void:
	if _eel_mat != null:
		_eel_mat.set_shader_parameter("sim_time", t)
	if _eel_mmi == null or _eel_mmi.multimesh == null:
		return

	var mm := _eel_mmi.multimesh
	var vis_count := 0
	for eel in _eels:
		var ex := float(eel["x"])
		var ey := float(eel["y"])
		var ez := float(eel["z"])
		var cam_d := Vector3(ex, ey + 0.30, ez).distance_to(camera_pos)
		if cam_d > eel_vis_dist + 2.0:
			continue

		var dx := ex - diver_pos.x
		var dy := (ey + 0.32 - diver_pos.y) * 1.15
		var dz := ez - diver_pos.z
		var diver_d := sqrt(dx * dx + dy * dy + dz * dz)

		var alert := float(eel["alert"])
		var hold := maxf(0.0, float(eel["hold"]) - dt)
		if diver_underwater and diver_d < alert:
			hold = 1.45 + float(eel["seed"]) * 1.05
		eel["hold"] = hold

		var prev_exp := float(eel["exposed"])
		var target := 0.0 if hold > 0.0 else (1.0 if (not diver_underwater or diver_d > alert + 0.55) else prev_exp)
		var rate := 7.2 if target < prev_exp else 1.45
		var exposed := prev_exp + (target - prev_exp) * (1.0 - exp(-dt * rate))
		eel["exposed"] = exposed

		if exposed < 0.15:
			eel["ever_retracted"] = true
		elif bool(eel["ever_retracted"]) and exposed > 0.72:
			eel["ever_reemerged"] = true

		if exposed < 0.05:
			continue

		var fade := 1.0 - smoothstep(eel_vis_dist - 2.0, eel_vis_dist + 2.0, cam_d)
		if fade <= 0.01:
			continue

		var sz := float(eel["size"])
		var sink := (1.0 - exposed) * EEL_LENGTH * sz
		var pos := Vector3(ex, ey - 0.08 - sink, ez)
		var tr := Transform3D(Basis(Vector3.UP, float(eel["yaw"])).scaled_local(Vector3.ONE * (sz * fade)), pos)
		mm.set_instance_transform(vis_count, tr)
		mm.set_instance_custom_data(vis_count, Color(ey, exposed, 0.0, 1.0))
		vis_count += 1
	mm.visible_instance_count = vis_count


func get_status() -> Dictionary:
	var turtle_list: Array = []
	var turtles_vis := 0
	for t in _turtles:
		var vis := (t["node"] as Node3D).is_visible_in_tree()
		if vis:
			turtles_vis += 1
		var p: Vector3 = (t["node"] as Node3D).global_position
		turtle_list.append({
			"id": t["id"],
			"pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
			"visible": vis,
			"cycle": snappedf(float(t["last_cycle"]), 0.01),
			"bedClearanceM": snappedf(float(t["last_bed_clear"]), 0.02),
			"surfaceClearanceM": snappedf(float(t["last_surf_clear"]), 0.02),
		})

	var octo_list: Array = []
	var octo_vis := 0
	for o in _octopuses:
		var vis := (o["node"] as Node3D).is_visible_in_tree()
		if vis:
			octo_vis += 1
		var p: Vector3 = (o["node"] as Node3D).global_position
		octo_list.append({
			"id": o["id"],
			"pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
			"visible": vis,
			"state": o["state"],
			"statesVisited": (o["states_visited"] as Dictionary).keys(),
			"retreats": o["retreats"],
			"returns": o["returns"],
			"camouflage": snappedf(float(o["camouflage"]), 0.02),
			"glide": snappedf(float(o["glide"]), 0.02),
		})

	var anem_vis := 0
	var anem_grounded := 0
	var anem_near := 0
	for a in _anemones:
		if (a["node"] as Node3D).is_visible_in_tree():
			anem_vis += 1
		if bool(a["ray_grounded"]):
			anem_grounded += 1
		if str(a["lod"]) == "near":
			anem_near += 1

	var eels_exposed := 0
	var eels_retracted := 0
	var eels_ever_ret := 0
	var eels_ever_reem := 0
	var min_exp := 1.0
	var max_exp := 0.0
	for e in _eels:
		var ex := float(e["exposed"])
		min_exp = minf(min_exp, ex)
		max_exp = maxf(max_exp, ex)
		if ex >= 0.45:
			eels_exposed += 1
		elif ex < 0.15:
			eels_retracted += 1
		if bool(e["ever_retracted"]):
			eels_ever_ret += 1
		if bool(e["ever_reemerged"]):
			eels_ever_reem += 1

	return {
		"enabled": true,
		"lifeArt02Enabled": life_art_02_enabled,
		"la02TurtleUpdates": _la02_turtle_updates,
		"la02TurtleQueries": _la02_turtle_queries,
		"budgetActive": budget_active,
		"visibleInTree": is_visible_in_tree(),
		"aboveWaterHidden": _last_above_water_hidden,
		"paused": paused,
		"simTimeS": snappedf(_sim_time, 0.02),
		"cameraDistM": snappedf(_last_dist_m, 0.1),
		"outcropClusters": _outcrop_rocks.size(),
		"turtles": {"mounted": _turtles.size(), "visible": turtles_vis, "items": turtle_list},
		"octopuses": {"mounted": _octopuses.size(), "visible": octo_vis, "items": octo_list},
		"anemones": {"mounted": _anemones.size(), "visible": anem_vis, "rayGrounded": anem_grounded, "nearLod": anem_near},
		"gardenEels": {
			"mounted": _eels.size(),
			"visibleInstances": _eel_mmi.multimesh.visible_instance_count if (_eel_mmi != null and _eel_mmi.multimesh != null) else 0,
			"exposed": eels_exposed,
			"retracted": eels_retracted,
			"everRetracted": eels_ever_ret,
			"everReemerged": eels_ever_reem,
			"minExposure": snappedf(min_exp, 0.02),
			"maxExposure": snappedf(max_exp, 0.02),
		},
	}
