class_name ReefG21Life
extends RefCounted
## TE-G21-REEF-LIFE-RECOVERY: Modular historical marine life recovery for --g20-coast.
## Restores:
## 1) Mudflat Crab (Chasmagnathus convexus) — scanned carapace + articulated 4-joint claws
##    + 8 articulated 3-segment walking legs with alternating tripod IK, wander, raised-claw
##    warning/defense, sideways startle flee, and renewable foraging integration.
## 2) Moon Jellyfish (Aurelia) — project-original double-walled scalloped bell, 4 horseshoe
##    gonads, 4 ruffled oral arms, 16 radial canals, 72 marginal tentacles, GPU pulsation,
##    deterministic pelagic drift (observation-only).
## 3) Representative shallow seagrass meadow tuft (ecology.ts meadowGeometry) in tile (0, 1).

const CRAB_GLB_PATH := "res://assets/reef/mudflat-crab.glb"
const CRAB_TEX_PATH := "res://assets/reef/crab-color.webp"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"
const CRAB_SHADER_PATH := "res://shaders/reef_crab.gdshader"
const JELLY_SHADER_PATH := "res://shaders/moon_jelly.gdshader"
const FOLIAGE_SHADER_PATH := "res://shaders/reef_foliage.gdshader"

const CRAB_WARNING_S := 0.24
const CRAB_RUN_S := 1.85
const CRAB_RECOVERY_S := 3.60
const CRAB_RENEW_S := 55.0
const CRAB_STARTLE_DIST := 2.15
const CRAB_REARM_DIST := 2.65
const CRAB_POSE_DIST := 11.5
const CRAB_VIS_DIST := 24.0

# --- TE-G21-DS-R01 benthic obstacle clearance ---------------------------------
# Crab route selection previously validated seabed height and slope only, so a
# wandering or fleeing crab could walk into forage props (scallop/conch/cucumber)
# or streamed reef boulders. Clearance reuses the existing physics world instead
# of a second occupancy registry: seabed tiles and outcrop boulders are layer 3
# (reached through bit 0) and forage props are layer 16, so a small sphere query
# lifted above the local bed sees every static obstacle, follows streamed tile
# life-cycles for free, and stops blocking once a forage prop is collected
# (its CollisionShape3D is disabled). Probes only run when a crab picks a new
# route, never per frame.
const CRAB_FOOT_RADIUS := 0.24    # leg-tip footprint radius at model scale ~0.9
const CRAB_FOOT_SAMPLES := 8      # footprint ring resolution around the body
const CRAB_SAMPLES_PER_M := 1.0 / 0.35 # along-route footprint spacing
const CRAB_STEP_CLEARANCE := 0.16 # vertical gap a crab needs over the bed
const CRAB_PROBE_RADIUS := 0.06   # sphere radius per footprint sample
# LAYER_WALLS(1) | LAYER_INTERACT(16). Reef seabed tiles, outcrop boulders and
# scanned coast rocks are layer 3 (bits 0+1), so bit 0 still reaches them; bit 1
# is deliberately omitted because the world-wide furniture support slab
# ("Support_tabletop", layer 2 only) spans the whole seabed and is not an obstacle.
const CRAB_OBSTACLE_MASK := 1 | 16
const CRAB_STARTLE_RETRY_S := 0.35
const CRAB_ESCAPE_SKIP_M := 0.45    # route head ignored only when a crab is wedged
const CRAB_OBSTACLE_HEADROOM := 2.6 # ray start height above bed (above props/boulders)

# Exact walking-leg joint layout from bluetime@72c124f shore-models.ts (hip, knee, ankle, toe).
const WALKING_LEGS := [
	[Vector3(0.090, 0.130, -0.121), Vector3(0.217, 0.151, -0.183), Vector3(0.262, 0.043, -0.221), Vector3(0.286, 0.005, -0.259)],
	[Vector3(0.102, 0.139, -0.086), Vector3(0.261, 0.145, -0.102), Vector3(0.278, 0.047, -0.131), Vector3(0.257, 0.005, -0.149)],
	[Vector3(0.103, 0.134, -0.051), Vector3(0.244, 0.131, 0.004), Vector3(0.214, 0.041, 0.030), Vector3(0.182, 0.005, 0.061)],
	[Vector3(0.089, 0.129, -0.017), Vector3(0.180, 0.114, 0.055), Vector3(0.151, 0.036, 0.088), Vector3(0.119, 0.005, 0.109)],
]
const LEG_ROW_SCALE := [1.0, 0.947, 0.894, 0.841]

# Exact claw aim vectors from bluetime@72c124f shore-models.ts.
const CLAW_SCAN_AIM_R := Vector3(0.002, -0.665, -0.747)
const CLAW_SCAN_AIM_L := Vector3(-0.002, -0.665, -0.747)
const CLAW_TUCKED_R := Vector3(-0.266, -0.585, -0.766)
const CLAW_TUCKED_L := Vector3(0.266, -0.585, -0.766)
const CLAW_FORWARD_R := Vector3(0.098, 0.116, -0.988)
const CLAW_FORWARD_L := Vector3(-0.098, 0.116, -0.988)
const CLAW_RAISED_R := Vector3(0.261, 0.743, -0.617)
const CLAW_RAISED_L := Vector3(-0.261, 0.743, -0.617)

# Shared singleton caches across all streamed tiles.
static var _initialized := false
static var _crab_scene: PackedScene = null
static var _crab_mat: ShaderMaterial = null
static var _leg_limb_mesh: ArrayMesh = null
static var _leg_tarsus_mesh: ArrayMesh = null
static var _jelly_bell_mesh: ArrayMesh = null
static var _jelly_tissue_mesh: ArrayMesh = null
static var _jelly_mats: Array[ShaderMaterial] = []
static var _seagrass_mesh: ArrayMesh = null
static var _seagrass_mat: ShaderMaterial = null


static func ensure_shared_assets() -> void:
	if _initialized:
		return
	_initialized = true

	var focus_tex: Texture2D = load(FOCUS_ATLAS_PATH) as Texture2D

	if ResourceLoader.exists(CRAB_GLB_PATH):
		_crab_scene = load(CRAB_GLB_PATH) as PackedScene
	var crab_shader: Shader = load(CRAB_SHADER_PATH) as Shader
	var crab_tex: Texture2D = load(CRAB_TEX_PATH) as Texture2D
	if crab_shader != null:
		_crab_mat = ShaderMaterial.new()
		_crab_mat.shader = crab_shader
		if crab_tex != null:
			_crab_mat.set_shader_parameter("albedo_tex", crab_tex)
		if focus_tex != null:
			_crab_mat.set_shader_parameter("focus_atlas", focus_tex)
		_crab_mat.set_shader_parameter("roughness_val", 0.61)
		_crab_mat.set_shader_parameter("specular_val", 0.28)

	_leg_limb_mesh = _build_leg_segment_mesh(1.0, 0.70, 8, false)
	_leg_tarsus_mesh = _build_leg_segment_mesh(1.0, 0.16, 8, true)

	_jelly_bell_mesh = _build_jelly_bell_mesh()
	_jelly_tissue_mesh = _build_jelly_tissue_mesh()
	var jelly_shader: Shader = load(JELLY_SHADER_PATH) as Shader
	_jelly_mats.clear()
	if jelly_shader != null:
		for i in 6:
			var jm := ShaderMaterial.new()
			jm.shader = jelly_shader
			jm.set_shader_parameter("phase", fmod(float(i) * 0.167 + 0.09, 1.0))
			jm.set_shader_parameter("fade", 1.0)
			if focus_tex != null:
				jm.set_shader_parameter("focus_atlas", focus_tex)
			_jelly_mats.append(jm)

	_seagrass_mesh = _build_seagrass_meadow_mesh(731)
	var foliage_shader: Shader = load(FOLIAGE_SHADER_PATH) as Shader
	if foliage_shader != null:
		_seagrass_mat = ShaderMaterial.new()
		_seagrass_mat.shader = foliage_shader
		_seagrass_mat.set_shader_parameter("broad_frond", false)
		_seagrass_mat.set_shader_parameter("blade_height", 0.78)
		if focus_tex != null:
			_seagrass_mat.set_shader_parameter("focus_atlas", focus_tex)


static var _burrow_sand_mesh: QuadMesh

# Same historic chance curve as BlueTime shallow-life.ts.
static func long_escape_chance(scares: int) -> float:
	return 0.0 if scares < 2 else minf(.28, .10 + (scares-2)*.04)

static func burrow_sand_mesh() -> QuadMesh:
	if _burrow_sand_mesh == null:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = Color(.44,.40,.30,.66)
		_burrow_sand_mesh = QuadMesh.new()
		_burrow_sand_mesh.size = Vector2(.026,.026)
		_burrow_sand_mesh.material = mat
	return _burrow_sand_mesh

static func update_sun(solar_weight: float, sun_direction: Vector3) -> void:
	if not _initialized:
		return
	if _crab_mat != null:
		_crab_mat.set_shader_parameter("solar_weight", solar_weight)
		_crab_mat.set_shader_parameter("sun_direction", sun_direction)
	for jm in _jelly_mats:
		jm.set_shader_parameter("solar_weight", solar_weight)
		jm.set_shader_parameter("sun_direction", sun_direction)
	if _seagrass_mat != null:
		_seagrass_mat.set_shader_parameter("solar_weight", solar_weight)
		_seagrass_mat.set_shader_parameter("sun_direction", sun_direction)


static func _make_obstacle_probe() -> PhysicsShapeQueryParameters3D:
	var sphere := SphereShape3D.new()
	sphere.radius = CRAB_PROBE_RADIUS
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = sphere
	probe.collision_mask = CRAB_OBSTACLE_MASK
	probe.collide_with_areas = false
	return probe


## True when no static geometry stands more than CRAB_STEP_CLEARANCE above the
## local seabed at this spot, i.e. the crab body/legs fit there.
## A lifted sphere catches obstacles the footprint straddles; the downward ray
## catches spots buried inside a boulder, where a concave shape has no interior
## and would otherwise report a false all-clear.
static func _spot_clear(
	space: PhysicsDirectSpaceState3D,
	probe: PhysicsShapeQueryParameters3D,
	x: float,
	z: float,
	bed_y: float
) -> bool:
	if space == null:
		return true
	probe.transform = Transform3D(
		Basis.IDENTITY,
		Vector3(x, bed_y + CRAB_STEP_CLEARANCE + CRAB_PROBE_RADIUS, z)
	)
	if not space.intersect_shape(probe, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(x, bed_y + CRAB_OBSTACLE_HEADROOM, z),
		Vector3(x, bed_y - 0.15, z),
		CRAB_OBSTACLE_MASK
	)
	ray.collide_with_areas = false
	ray.hit_back_faces = true
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return true
	return float(hit["position"].y) <= bed_y + CRAB_STEP_CLEARANCE


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	if absf(edge1 - edge0) < 1e-6:
		return 1.0 if x >= edge1 else 0.0
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


static func _smootherstep(edge0: float, edge1: float, x: float) -> float:
	if absf(edge1 - edge0) < 1e-6:
		return 1.0 if x >= edge1 else 0.0
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


static func _tile_hash(ix: int, iz: int, salt: int) -> float:
	var n: int = (ix * 374761393 + iz * 668265263 + salt * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	n = n ^ (n >> 16)
	return float(n & 0x00ffffff) / 16777216.0


static func _build_leg_segment_mesh(r0: float, r1: float, facets: int, pointed_tip: bool) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	var rings := 5
	for ring in rings + 1:
		var t := float(ring) / float(rings)
		var bulge := 1.0 + 0.16 * sin(t * PI) if not pointed_tip else (1.0 - 0.12 * t)
		var rad := lerpf(r0, r1, t) * bulge
		var seam := 0.12 if (ring == 0 or ring == rings) else 0.0
		for edge in facets:
			var ang := float(edge) / float(facets) * TAU
			var ca := cos(ang)
			var sa := sin(ang)
			var w := rad * (0.96 + 0.08 * cos(3.0 * ang))
			var h := rad * (0.79 - 0.09 * sin(2.0 * ang))
			verts.append(Vector3(ca * w, t, sa * h))
			norms.append(Vector3(ca, 0.08 * (r0 - r1), sa).normalized())
			# Sample walking-leg material island in crab-color.webp (flipY=false top-down V).
			var u := (523.0 + ca * 12.0) / 768.0
			var v := (338.0 + t * 95.0) / 768.0
			uvs.append(Vector2(u, v))
			var facing := 0.5 + 0.5 * sa
			var tint := clampf(0.66 + facing * 0.24 - seam - (0.12 * t if pointed_tip else 0.0), 0.35, 1.0)
			cols.append(Color(minf(1.0, tint * 1.08), tint * 0.93, tint * 0.79, 1.0))

	for ring in rings:
		for edge in facets:
			var next_e := (edge + 1) % facets
			var i00 := ring * facets + edge
			var i01 := ring * facets + next_e
			var i10 := (ring + 1) * facets + edge
			var i11 := (ring + 1) * facets + next_e
			# Godot CW front-face winding for outward normals.
			idx.append(i00)
			idx.append(i01)
			idx.append(i10)
			idx.append(i01)
			idx.append(i11)
			idx.append(i10)

	# Cap tip cleanly.
	var tip_idx := verts.size()
	verts.append(Vector3(0.0, 1.02 if pointed_tip else 1.0, 0.0))
	norms.append(Vector3(0.0, 1.0, 0.0))
	uvs.append(Vector2(0.68, 0.44))
	cols.append(Color(0.67, 0.55, 0.43, 1.0))
	var last_ring := rings * facets
	for edge in facets:
		var next_e := (edge + 1) % facets
		idx.append(last_ring + edge)
		idx.append(last_ring + next_e)
		idx.append(tip_idx)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _compute_smooth_normals(verts: PackedVector3Array, idx: PackedInt32Array, cw_front: bool) -> PackedVector3Array:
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
		var fn := e2.cross(e1) if cw_front else e1.cross(e2)
		nrms[ia] += fn
		nrms[ib] += fn
		nrms[ic] += fn
		i += 3
	for k in nrms.size():
		var v := nrms[k]
		nrms[k] = v.normalized() if v.length_squared() > 1e-12 else Vector3.UP
	return nrms


static func _bell_point(r: float, a: float) -> Vector3:
	var scallop := 0.991 + 0.012 * cos(a * 8.0) + 0.007 * sin(a * 19.0)
	var edge := pow(r, 5.0) * (0.008 * sin(a * 8.0) + 0.003 * sin(a * 19.0))
	var h := 0.115 * (1.0 - pow(r, 2.32)) + 0.020 * sin(r * PI) + edge
	return Vector3(cos(a) * r * scallop * 0.30, h, sin(a) * r * scallop * 0.30)


static func _build_jelly_bell_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	var segments := 64
	var rings := 16
	var columns := segments + 1
	for layer in 2:
		var start := verts.size()
		var kind_packed := (float(layer) * 0.49) / 5.0
		for ring in rings + 1:
			var v := float(ring) / float(rings)
			var r := maxf(0.001, v)
			for i in segments + 1:
				var u := float(i) / float(segments)
				var p := _bell_point(r, u * TAU)
				if layer == 1:
					p.y -= 0.0035 + 0.028 * (1.0 - r * r)
				verts.append(p)
				uvs.append(Vector2(u, v))
				cols.append(Color(kind_packed, 0.0, 0.0, 1.0))
				if ring < rings and i < segments:
					var k := start + ring * columns + i
					# Swap b/c from Three.js CCW -> Godot CW.
					if layer == 1:
						idx.append(k)
						idx.append(k + 1)
						idx.append(k + columns)
						idx.append(k + 1)
						idx.append(k + columns + 1)
						idx.append(k + columns)
					else:
						idx.append(k)
						idx.append(k + columns)
						idx.append(k + 1)
						idx.append(k + 1)
						idx.append(k + columns)
						idx.append(k + columns + 1)
	var upper := rings * columns
	var lower := (2 * rings + 1) * columns
	for i in segments:
		idx.append(upper + i)
		idx.append(upper + i + 1)
		idx.append(lower + i)
		idx.append(upper + i + 1)
		idx.append(lower + i + 1)
		idx.append(lower + i)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _compute_smooth_normals(verts, idx, true)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _add_filament(
	verts: PackedVector3Array,
	uvs: PackedVector2Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
	path_fn: Callable,
	width_fn: Callable,
	steps: int,
	sides: int,
	kind: float
) -> void:
	var base := verts.size()
	var kind_packed := kind / 5.0
	var axis_y := Vector3.UP
	for j in steps + 1:
		var t := float(j) / float(steps)
		var p: Vector3 = path_fn.call(t)
		var p_next: Vector3 = path_fn.call(minf(1.0, t + 0.007))
		var p_prev: Vector3 = path_fn.call(maxf(0.0, t - 0.007))
		var tangent := (p_next - p_prev).normalized()
		var side := tangent.cross(axis_y)
		if side.length_squared() < 0.001:
			side = tangent.cross(Vector3.RIGHT)
		side = side.normalized()
		var up_v := tangent.cross(side).normalized()
		var w: float = width_fn.call(t)
		for k in sides:
			var a := float(k) / float(sides) * TAU
			var q := p + side * (w * cos(a)) + up_v * (w * sin(a))
			verts.append(q)
			uvs.append(Vector2(float(k) / float(sides), t))
			cols.append(Color(kind_packed, 0.0, 0.0, 1.0))
			if j < steps:
				var i := base + j * sides + k
				var next_i := base + j * sides + ((k + 1) % sides)
				idx.append(i)
				idx.append(i + sides)
				idx.append(next_i)
				idx.append(next_i)
				idx.append(i + sides)
				idx.append(next_i + sides)


static func _build_jelly_tissue_mesh() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()

	# 4 horseshoe gonads (outer & inner lobes) + 4 twisted ruffled oral arms.
	for i in 4:
		var a := (float(i) + 0.5) * TAU / 4.0
		var ca := cos(a)
		var sa := sin(a)
		_add_filament(
			verts, uvs, cols, idx,
			func(t: float) -> Vector3:
				var arc := (t - 0.5) * 4.63
				var d := 0.064 - 0.033 * cos(arc)
				var w := 0.032 * sin(arc)
				return Vector3(ca * d - sa * w, 0.067 + 0.004 * sin(t * 11.0), sa * d + ca * w),
			func(t: float) -> float:
				return 0.0037 + 0.0046 * pow(maxf(0.0, sin(t * PI)), 0.67),
			22, 6, 1.0
		)
		_add_filament(
			verts, uvs, cols, idx,
			func(t: float) -> Vector3:
				var arc := (t - 0.5) * 4.63
				var d := 0.065 - 0.033 * cos(arc)
				var w := 0.031 * sin(arc)
				return Vector3(ca * d - sa * w, 0.070 + 0.004 * sin(t * 11.0), sa * d + ca * w),
			func(t: float) -> float:
				return 0.0016 + 0.0021 * sin(t * PI),
			22, 5, 1.32
		)

		var base := verts.size()
		var arm_kind := 2.0 / 5.0
		for j in 18:
			var t := float(j) / 17.0
			for k in 7:
				var u := float(k) / 6.0
				var v := u * 2.0 - 1.0
				var angle := a + t * 1.45 + 0.35 * sin(5.0 * t + float(i))
				var outward := 0.012 + 0.059 * t + 0.016 * sin(t * 5.0)
				var spread := (0.007 + 0.029 * pow(maxf(0.0, sin(t * PI)), 0.65)) * (1.0 + 0.16 * sin(t * 31.0 + float(i)))
				var margin := v * spread
				var fold := 0.0052 * sin(v * 6.0 + t * 20.0) * (1.0 - t * 0.65)
				verts.append(Vector3(
					cos(angle) * outward - sin(angle) * margin,
					0.044 - t * (0.19 + 0.017 * float(i)) + fold,
					sin(angle) * outward + cos(angle) * margin
				))
				uvs.append(Vector2(u, t))
				cols.append(Color(arm_kind, 0.0, 0.0, 1.0))
				if j < 17 and k < 6:
					var n := base + j * 7 + k
					idx.append(n)
					idx.append(n + 7)
					idx.append(n + 1)
					idx.append(n + 1)
					idx.append(n + 7)
					idx.append(n + 8)

	# 16 radial canals along the underside of the bell.
	for i in 16:
		var a := (float(i) + 0.10) * TAU / 16.0
		_add_filament(
			verts, uvs, cols, idx,
			func(t: float) -> Vector3:
				var r := 0.28 + 0.69 * t
				var theta := a + 0.037 * sin(t * 5.0 + float(i)) * (1.0 - t * 0.4)
				var p := _bell_point(r, theta)
				p.y -= 0.009
				return p,
			func(t: float) -> float:
				return 0.00085 - 0.00042 * t,
			10, 4, 4.0
		)

	# 72 staggered marginal tentacles around the scalloped rim.
	for i in 72:
		var a := (float(i) + 0.3) * TAU / 72.0
		var root := _bell_point(1.0, a)
		var length := 0.024 + 0.046 * pow(0.5 + 0.5 * sin(float(i) * 7.43), 0.9)
		var ca := cos(a)
		var sa := sin(a)
		var s_coef := 0.008 + 0.009 * sin(float(i) * 2.7)
		_add_filament(
			verts, uvs, cols, idx,
			func(t: float) -> Vector3:
				var sweep := s_coef * t * t
				return Vector3(
					root.x - ca * sweep - sa * 0.012 * t * t,
					root.y - 0.003 - t * length,
					root.z - sa * sweep + ca * 0.012 * t * t
				),
			func(t: float) -> float:
				return 0.0014 * (1.0 - 0.86 * t),
			5, 3, 3.0
		)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _compute_smooth_normals(verts, idx, true)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _build_seagrass_meadow_mesh(seed_val: int) -> ArrayMesh:
	# Port of bluetime@72c124f ecology.ts meadowGeometry() multi-blade curved/twisted seagrass tuft.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()

	var shoots := 14
	var rows := 6
	var cols := 3
	for i in shoots:
		var root_angle := float(i) * 2.399963 + rng.randf() * 0.5
		var radius := 0.72 * sqrt(rng.randf())
		var ox := cos(root_angle) * radius
		var oz := sin(root_angle) * radius * 0.81
		var baseline := 0.39 + rng.randf() * 0.38
		var lean := rng.randf() * TAU
		var blades := 3 if (i % 4 == 0) else 2
		for j in blades:
			var a := lean + (float(j) - 0.75) * 0.80 + (rng.randf() - 0.5) * 0.7
			var height := baseline * (0.69 + 0.38 * rng.randf())
			var width := 0.015 + 0.012 * rng.randf()
			var bend := 0.12 + 0.36 * rng.randf()
			var twist := (rng.randf() - 0.5) * 2.4
			var base := verts.size()
			for r_i in rows + 1:
				var t := float(r_i) / float(rows)
				var ax := a + twist * t
				var taper := (0.59 + 0.41 * sin(PI * t * 0.84)) * maxf(0.10, 1.0 - pow(maxf(0.0, (t - 0.88) / 0.12), 1.65))
				var shift := bend * pow(t, 1.76)
				var riser := height * (t - 0.23 * t * t * t) + 0.028 * sin(t * PI)
				for c_i in cols + 1:
					var u := float(c_i) / float(cols)
					var v := u * 2.0 - 1.0
					var span := v * width * taper
					var fold := (0.0065 * pow(absf(v), 1.4) + 0.0037 * sin(t * 18.0 + float(i))) * taper
					verts.append(Vector3(
						ox + cos(a) * shift + sin(ax) * span + cos(ax) * fold,
						riser + 0.008 * v * sin(t * 10.0 + float(i)),
						oz + sin(a) * shift - cos(ax) * span + sin(ax) * fold
					))
					uvs.append(Vector2(u, t))
					if r_i < rows and c_i < cols:
						var n := base + r_i * (cols + 1) + c_i
						idx.append(n)
						idx.append(n + 1)
						idx.append(n + cols + 1)
						idx.append(n + 1)
						idx.append(n + cols + 2)
						idx.append(n + cols + 1)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _compute_smooth_normals(verts, idx, true)
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


class CrabActor extends Node3D:
	var stable_id := ""
	var tile_id := ""
	var item_id := "reef_crab"
	var origin_w := Vector3.ZERO
	var scale_val := 0.88
	var rest_yaw := 0.0
	var base_yaw := 0.0
	var move_yaw := 0.0

	var from_w := Vector3.ZERO
	var to_w := Vector3.ZERO
	var state := "idle" # "idle" | "wander" | "flee" | "collected"
	var state_start := -9.0
	var state_until := -9.0
	var state_duration := 1.0
	var leave_at := 3.0
	var gait := 0.0
	var last_pose := -1.0
	var startle_armed := true
	var collected := false
	var collected_at := -1.0
	var escapes := 0
	var defense_peak := 0.0
	var last_defense := 0.0
	var last_bed_delta := 0.0
	var next_startle_at := 0.0
	var blocked_routes := 0
	var escape_routes := 0
	var _rng := RandomNumberGenerator.new()

	var _burrow_enabled := false
	var _burrow_rng := RandomNumberGenerator.new()
	var _recent_scares: Dictionary = {}
	var scares := 0
	var burrows := 0
	var reappearances := 0
	var last_burrow_roll := -1.0
	var _burrow_after_run := false
	var _burrow_t := 0.0
	var _sand: CPUParticles3D

	func enable_burrowing(recent: Dictionary) -> void:
		_burrow_enabled = true
		_recent_scares = recent
		scares = int(recent.get(stable_id,0))

	var _body_pivot: Node3D = null
	var _carapace: Node3D = null
	var _arm_r: Node3D = null
	var _forearm_r: Node3D = null
	var _palm_r: Node3D = null
	var _finger_r: Node3D = null
	var _arm_l: Node3D = null
	var _forearm_l: Node3D = null
	var _palm_l: Node3D = null
	var _finger_l: Node3D = null
	var _limbs_mmi: MultiMeshInstance3D = null
	var _tarsus_mmi: MultiMeshInstance3D = null
	var _limbs_mm: MultiMesh = null
	var _tarsus_mm: MultiMesh = null

	func setup(
		p_id: String,
		p_tile_id: String,
		p_origin: Vector3,
		p_scale: float,
		p_yaw: float,
		seed_int: int,
		is_available: bool
	) -> void:
		stable_id = p_id
		tile_id = p_tile_id
		name = p_id.replace(":", "_")
		origin_w = p_origin
		scale_val = p_scale
		rest_yaw = p_yaw
		base_yaw = p_yaw
		move_yaw = p_yaw
		from_w = p_origin
		to_w = p_origin
		_rng.seed = seed_int
		leave_at = 2.0 + _rng.randf() * 4.4

		position = origin_w
		rotation = Vector3(0.0, rest_yaw, 0.0)
		scale = Vector3.ONE * scale_val

		_body_pivot = Node3D.new()
		_body_pivot.name = "BodyPivot"
		add_child(_body_pivot)

		if ReefG21Life._crab_scene != null:
			var inst := ReefG21Life._crab_scene.instantiate()
			inst.name = "CrabRig"
			_body_pivot.add_child(inst)
			_apply_crab_material(inst)
			_carapace = inst.find_child("Carapace", true, false) as Node3D
			_arm_r = inst.find_child("ArmR", true, false) as Node3D
			_forearm_r = inst.find_child("ForearmR", true, false) as Node3D
			_palm_r = inst.find_child("PalmR", true, false) as Node3D
			_finger_r = inst.find_child("FingerR", true, false) as Node3D
			_arm_l = inst.find_child("ArmL", true, false) as Node3D
			_forearm_l = inst.find_child("ForearmL", true, false) as Node3D
			_palm_l = inst.find_child("PalmL", true, false) as Node3D
			_finger_l = inst.find_child("FingerL", true, false) as Node3D

		_limbs_mm = MultiMesh.new()
		_limbs_mm.transform_format = MultiMesh.TRANSFORM_3D
		_limbs_mm.mesh = ReefG21Life._leg_limb_mesh
		_limbs_mm.instance_count = 16
		_limbs_mmi = MultiMeshInstance3D.new()
		_limbs_mmi.name = "WalkingLegsLimbs"
		_limbs_mmi.multimesh = _limbs_mm
		_limbs_mmi.material_override = ReefG21Life._crab_mat
		_limbs_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_limbs_mmi)

		_tarsus_mm = MultiMesh.new()
		_tarsus_mm.transform_format = MultiMesh.TRANSFORM_3D
		_tarsus_mm.mesh = ReefG21Life._leg_tarsus_mesh
		_tarsus_mm.instance_count = 8
		_tarsus_mmi = MultiMeshInstance3D.new()
		_tarsus_mmi.name = "WalkingLegsTarsus"
		_tarsus_mmi.multimesh = _tarsus_mm
		_tarsus_mmi.material_override = ReefG21Life._crab_mat
		_tarsus_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_tarsus_mmi)

		collected = not is_available
		visible = is_available
		if collected:
			state = "collected"
		_pose_body_and_legs(0.0, 0.0, 1.0, 0.0, Callable())

	func _apply_crab_material(node: Node) -> void:
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			mi.material_override = ReefG21Life._crab_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for child in node.get_children():
			_apply_crab_material(child)

	func get_aim_point() -> Vector3:
		return global_position + Vector3(0.0, 0.14 * scale_val, 0.0)

	func is_catchable() -> bool:
		return not collected and visible and state not in ["burrowing", "hidden", "emerging"]

	func mark_collected(sim_t: float) -> void:
		if collected:
			return
		collected = true
		collected_at = sim_t
		state = "collected"

	func sync_availability(is_available: bool) -> void:
		if not is_available and not collected:
			collected = true
			collected_at = -1.0
			state = "collected"
			visible = false
		elif is_available and collected and collected_at < 0.0:
			collected = false
			state = "idle"
			position = origin_w
			scale = Vector3.ONE * scale_val
			visible = true

	func _choose_target(heading: float, min_dist: float, max_dist: float, waterline: float, height_fn: Callable) -> Dictionary:
		var space: PhysicsDirectSpaceState3D = null
		if is_inside_tree() and get_world_3d() != null:
			space = get_world_3d().direct_space_state
		var probe: PhysicsShapeQueryParameters3D = null
		if space != null:
			probe = ReefG21Life._make_obstacle_probe()
		var pick := _scan_routes(heading, min_dist, max_dist, waterline, height_fn, space, probe, 0.0)
		if bool(pick.get("ok", false)) or space == null:
			return pick
		# Every direction was refused. When a newly streamed boulder or prop lands
		# on top of a crab that was standing clear, the sweep keeps colliding with
		# the obstacle it is already touching. Retry with a longer reach and ignore
		# the first CRAB_ESCAPE_SKIP_M of the route so the crab steps out instead of
		# freezing on the spot.
		return _scan_routes(heading, min_dist, max_dist * 2.2, waterline, height_fn, space, probe, CRAB_ESCAPE_SKIP_M)

	func _scan_routes(
		heading: float,
		min_dist: float,
		max_dist: float,
		waterline: float,
		height_fn: Callable,
		space: PhysicsDirectSpaceState3D,
		probe: PhysicsShapeQueryParameters3D,
		near_start_skip: float
	) -> Dictionary:
		var offsets := [0.0, 0.46, -0.46, 0.91, -0.91, 1.44, -1.44, 2.15, -2.15]
		var start_p := position
		var escaping := near_start_skip > 0.0
		for off in offsets:
			var ang := heading + float(off)
			var dist := lerpf(min_dist, max_dist, _rng.randf())
			var tx := start_p.x + cos(ang) * dist
			var tz := start_p.z + sin(ang) * dist
			var ok := true
			var ty := float(height_fn.call(tx, tz))
			if ty > waterline - 0.55 or ty < waterline - 14.0:
				ok = false
			else:
				var prev_y := start_p.y
				for step_i in range(1, 6):
					var f := float(step_i) / 5.0
					var sx := lerpf(start_p.x, tx, f)
					var sz := lerpf(start_p.z, tz, f)
					var sy := float(height_fn.call(sx, sz))
					if sy > waterline - 0.50 or absf(sy - prev_y) > 0.38:
						ok = false
						break
					prev_y = sy
			if ok and space != null:
				ok = _footprint_path_clear(space, probe, start_p, Vector3(tx, ty, tz), height_fn, near_start_skip)
			if ok:
				return {"ok": true, "to": Vector3(tx, ty, tz), "heading": ang, "escaping": escaping}
		return {"ok": false, "escaping": escaping}

	## Sweeps the whole 8-leg footprint along the straight route in short steps, so
	## neither the body nor a leg can pass through a prop or boulder.
	func _footprint_path_clear(
		space: PhysicsDirectSpaceState3D,
		probe: PhysicsShapeQueryParameters3D,
		from_p: Vector3,
		to_p: Vector3,
		height_fn: Callable,
		near_start_skip: float = 0.0
	) -> bool:
		var dist := Vector2(to_p.x - from_p.x, to_p.z - from_p.z).length()
		var steps := maxi(3, int(ceil(dist * CRAB_SAMPLES_PER_M)))
		var first := 1
		if near_start_skip > 0.0 and dist > 0.01:
			first = maxi(1, int(ceil(near_start_skip / dist * float(steps))))
		for step_i in range(first, steps + 1):
			var f := float(step_i) / float(steps)
			var cx := lerpf(from_p.x, to_p.x, f)
			var cz := lerpf(from_p.z, to_p.z, f)
			for k in CRAB_FOOT_SAMPLES:
				var ring := TAU * float(k) / float(CRAB_FOOT_SAMPLES)
				var fx := cx + cos(ring) * CRAB_FOOT_RADIUS
				var fz := cz + sin(ring) * CRAB_FOOT_RADIUS
				var fy := float(height_fn.call(fx, fz))
				if not ReefG21Life._spot_clear(space, probe, fx, fz, fy):
					return false
		return true

	func _start_wander(sim_t: float, waterline: float, height_fn: Callable) -> void:
		var back := origin_w - position
		var prefer_home := back.length() > 3.2
		var heading := atan2(back.z, back.x) if prefer_home else (_rng.randf() * TAU)
		var pick := _choose_target(heading, 0.72, 1.55, waterline, height_fn)
		if not bool(pick.get("ok", false)):
			blocked_routes += 1
			leave_at = sim_t + 2.5 + _rng.randf() * 3.0
			return
		var target: Vector3 = pick["to"]
		var ang: float = pick["heading"]
		if bool(pick.get("escaping", false)):
			escape_routes += 1
		state = "wander"
		from_w = position
		to_w = target
		state_start = sim_t
		state_duration = clampf(from_w.distance_to(to_w) / 0.48, 1.15, 3.4)
		state_until = sim_t + state_duration
		base_yaw = rotation.y
		# Crabs walk sideways: body faces perpendicular to travel heading.
		var side_sign := 1.0 if _rng.randf() < 0.5 else -1.0
		move_yaw = -ang + side_sign * (PI * 0.5)

	func trigger_startle(sim_t: float, diver_w: Vector3, waterline: float, height_fn: Callable) -> bool:
		if collected or state in ["flee", "burrowing", "hidden", "emerging"]:
			return false
		var away := Vector2(position.x - diver_w.x, position.z - diver_w.z)
		var heading := atan2(away.y, away.x) if away.length_squared() > 1e-4 else (_rng.randf() * TAU)
		var pick := _choose_target(heading, 1.55, 2.55, waterline, height_fn)
		if not bool(pick.get("ok", false)):
			return false
		var target: Vector3 = pick["to"]
		var ang: float = pick["heading"]
		if bool(pick.get("escaping", false)):
			escape_routes += 1
		if _burrow_enabled:
			scares += 1
			_recent_scares.erase(stable_id)
			if _recent_scares.size() >= 256:
				_recent_scares.erase(_recent_scares.keys().front())
			_recent_scares[stable_id] = scares
			last_burrow_roll = _burrow_rng.randf() if scares >= 2 else -1.0
			_burrow_after_run = scares >= 2 and last_burrow_roll < ReefG21Life.long_escape_chance(scares) and _sand_site(target, height_fn)
		state = "flee"
		startle_armed = false
		escapes += 1
		from_w = position
		to_w = target
		state_start = sim_t
		state_duration = CRAB_RUN_S
		state_until = sim_t + CRAB_WARNING_S + CRAB_RUN_S + CRAB_RECOVERY_S
		base_yaw = rotation.y
		# Face claws partly toward diver while scuttling sideways away.
		var face_diver := atan2(diver_w.x - position.x, diver_w.z - position.z) + PI
		move_yaw = face_diver
		return true

	func update_crab(sim_t: float, diver_w: Vector3, diver_underwater: bool, waterline: float, height_fn: Callable, tile_visible: bool) -> void:
		if collected:
			if collected_at >= 0.0:
				var u := clampf((sim_t - collected_at) / 0.28, 0.0, 1.0)
				scale = Vector3.ONE * maxf(0.001, scale_val * (1.0 - u * u))
				if u >= 1.0:
					collected_at = -1.0
					visible = false
			return

		if not tile_visible:
			return

		var dx := diver_w.x - position.x
		var dz := diver_w.z - position.z
		var horiz_dist := sqrt(dx * dx + dz * dz)
		visible = horiz_dist < CRAB_VIS_DIST
		if not visible:
			return

		if state in ["burrowing", "hidden", "emerging"]:
			_update_burrow(sim_t, diver_w, height_fn)
			return

		var dist_3d := diver_w.distance_to(position + Vector3(0.0, 0.12, 0.0))
		if state != "flee" and dist_3d > CRAB_REARM_DIST:
			startle_armed = true

		# Startle trigger when diver gets close underwater or wading.
		var can_startle := (
			state != "flee"
			and startle_armed
			and sim_t >= next_startle_at
			and dist_3d < CRAB_STARTLE_DIST
			and (diver_underwater or diver_w.y < waterline + 0.55)
		)
		if can_startle:
			if not trigger_startle(sim_t, diver_w, waterline, height_fn):
				# Every escape direction is blocked: hold still, then re-test later
				# instead of hammering physics queries every frame.
				next_startle_at = sim_t + CRAB_STARTLE_RETRY_S
				blocked_routes += 1
		elif state == "idle" and sim_t > leave_at and sim_t > state_until:
			_start_wander(sim_t, waterline, height_fn)

		var elapsed := sim_t - state_start
		var warning := CRAB_WARNING_S if state == "flee" else 0.0
		var seconds := elapsed - warning
		var progress := clampf(seconds / maxf(0.05, state_duration), 0.0, 1.0)
		var moving := (state == "wander" or state == "flee") and progress < 1.0

		if state == "wander":
			var u := ReefG21Life._smootherstep(0.0, 1.0, progress)
			position = from_w.lerp(to_w, u)
			if not moving:
				state = "idle"
				leave_at = sim_t + 1.4 + _rng.randf() * 4.4
		elif state == "flee":
			if seconds >= 0.0:
				var run_u := progress * progress * (6.0 - 8.0 * progress + 3.0 * progress * progress)
				position = from_w.lerp(to_w, run_u)
			if progress >= 1.0:
				if _burrow_after_run:
					_burrow_after_run = false
					_burrow_t = sim_t
					burrows += 1
					state = "burrowing"
					_emit_sand()
					return
				state = "idle"
				leave_at = sim_t + 2.2 + _rng.randf() * 3.8

		var bed_y := float(height_fn.call(position.x, position.z))
		position.y = bed_y
		last_bed_delta = absf(position.y - bed_y)

		if moving or (state == "flee" and elapsed < warning):
			var turn := wrapf(move_yaw - base_yaw, -PI, PI)
			var turn_u := ReefG21Life._smoothstep(0.0, 0.24, clampf(elapsed / maxf(0.24, state_duration), 0.0, 1.0))
			rotation.y = base_yaw + turn * turn_u

		var defense := 0.0
		if state == "flee":
			defense = ReefG21Life._smoothstep(0.0, 0.22, elapsed) * (1.0 - ReefG21Life._smootherstep(0.39, 0.99, progress))
		last_defense = defense
		defense_peak = maxf(defense_peak, defense)

		var pose_interval := 0.025 if moving else 0.060
		if horiz_dist < CRAB_POSE_DIST and (last_pose < 0.0 or sim_t - last_pose >= pose_interval):
			var dt := minf(0.12, sim_t - maxf(0.0, last_pose)) if last_pose >= 0.0 else 0.033
			last_pose = sim_t
			var running := ReefG21Life._smoothstep(0.0, 0.23, progress) * (1.0 - ReefG21Life._smoothstep(0.47, 1.0, progress))
			var effort := 0.055
			if state == "flee" and moving:
				effort = 0.055 + 0.85 * running
			elif state == "wander" and moving:
				effort = 0.32 + 0.38 * sin(progress * PI)
			gait += dt * (0.41 + effort * 0.79)
			var dir_sign := 1.0 if cos(move_yaw - base_yaw) >= 0.0 else -1.0
			_pose_body_and_legs(gait + rest_yaw, effort, dir_sign, defense, height_fn)

	func _sand_site(at: Vector3, height_fn: Callable) -> bool:
		for d in [Vector2(.3,0),Vector2(-.3,0),Vector2(0,.3),Vector2(0,-.3)]:
			if absf(float(height_fn.call(at.x+d.x,at.z+d.y))-at.y) > .095:
				return false
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
			at+Vector3.UP*.28,at+Vector3.DOWN*.19,CRAB_OBSTACLE_MASK))
		return not hit.is_empty() and absf(hit.position.y-at.y) < .08 and hit.normal.y > .92

	func _emit_sand() -> void:
		if _sand == null:
			_sand = CPUParticles3D.new()
			_sand.name = "SandFromBurrowing"
			_sand.emitting = false
			_sand.one_shot = true
			_sand.local_coords = false
			_sand.amount = 18
			_sand.lifetime = 1.15
			_sand.explosiveness = .88
			_sand.direction = Vector3.UP
			_sand.spread = 74.0
			_sand.gravity = Vector3(0,-.28,0)
			_sand.initial_velocity_min = .08
			_sand.initial_velocity_max = .32
			_sand.mesh = ReefG21Life.burrow_sand_mesh()
			add_child(_sand)
			_sand.position.y = .065
		_sand.restart()
		_sand.emitting = true

	func _update_burrow(t: float, diver: Vector3, height_fn: Callable) -> void:
		var bed := float(height_fn.call(position.x,position.z))
		var elapsed := t-_burrow_t
		match state:
			"burrowing":
				position.y = bed-.34*smoothstep(0.0,1.92,elapsed)
				var effort := .34*(1.0-smoothstep(0.0,1.92,elapsed))
				if elapsed < 1.1 and (last_pose < 0.0 or t-last_pose > .045):
					last_pose = t
					_pose_body_and_legs(gait+elapsed*1.76,effort,1.0,0.0,height_fn)
				if elapsed >= 1.92:
					state = "hidden"
					visible = false
			"hidden":
				visible = false
				if elapsed >= 4.2 and diver.distance_to(Vector3(position.x,bed,position.z)) > CRAB_REARM_DIST:
					state = "emerging"
					_burrow_t = t
			"emerging":
				position.y = bed-.34*(1.0-smoothstep(0.0,.82,elapsed))
				if elapsed >= .82:
					state = "idle"
					reappearances += 1
					startle_armed = true
					leave_at = t+2.2
					state_until = t

	func _pose_body_and_legs(t: float, effort: float, direction: float, defense: float, height_fn: Callable) -> void:
		var moving := ReefG21Life._smoothstep(0.11, 0.48, effort)
		var lead := direction * moving * 0.025
		var pitch := 0.425 - moving * 0.130 + 0.21 * defense + 0.009 * sin(t * 10.0)
		var roll := moving * 0.030 * sin(t * 17.0)
		var body_rot := Basis.from_euler(Vector3(pitch, 0.0, roll))
		var body_quat := body_rot.get_rotation_quaternion()
		var rear_pivot := Vector3(0.0, 0.17, 0.047)
		var body_pos := rear_pivot - (body_rot * rear_pivot)
		body_pos.y += -0.086 + moving * 0.003 * sin(t * 16.0)
		if _body_pivot != null:
			_body_pivot.position = body_pos
			_body_pivot.basis = body_rot

		_pose_claws(t, moving, defense, body_quat)

		var yaw := rotation.y
		var cy := cos(yaw) * scale_val
		var sy := sin(yaw) * scale_val
		var has_ground := height_fn.is_valid()
		var limb_i := 0
		for leg in 8:
			var row := leg % 4
			var side := 1.0 if leg < 4 else -1.0
			var path: Array = WALKING_LEGS[row]
			var turns := t * 4.4 + float(row) * 0.5 + (0.0 if side > 0.0 else 0.5)
			var phase := turns - floorf(turns)
			var planted := phase < 0.62
			var swing := maxf(0.0, (phase - 0.62) / 0.38)
			var stride_len := 0.047 * moving * (1.0 - float(row) * 0.094)
			var slide := direction * stride_len * ((1.0 - 2.0 * phase / 0.62) if planted else (2.0 * ReefG21Life._smoothstep(0.0, 1.0, swing) - 1.0))
			var lift := 0.0 if planted else (sin(swing * PI) * (0.048 - float(row) * 0.004) * moving)

			var p0: Vector3 = path[0]
			var p1: Vector3 = path[1]
			var p2: Vector3 = path[2]
			var p3: Vector3 = path[3]
			var hip := body_rot * Vector3(side * p0.x, p0.y, p0.z) + body_pos
			var knee := Vector3(side * p1.x + slide * 0.42 + lead, p1.y + lift * 0.36 + maxf(0.0, hip.y - p0.y) * 0.68, p1.z)
			var ankle := Vector3(side * p2.x + slide * 0.85 + lead, p2.y + lift * 0.78, p2.z)
			var toe := Vector3(side * p3.x + slide + lead, p3.y + lift, p3.z)
			if has_ground:
				var wx := position.x + toe.x * cy + toe.z * sy
				var wz := position.z - toe.x * sy + toe.z * cy
				var g_loc := clampf((float(height_fn.call(wx, wz)) - position.y) / scale_val, -0.14, 0.14)
				toe.y += g_loc
				ankle.y += (toe.y - p3.y - lift) * 0.56

			var row_r: float = LEG_ROW_SCALE[row]
			_limbs_mm.set_instance_transform(limb_i, _seg_xform(hip, knee, 0.021 * row_r))
			limb_i += 1
			_limbs_mm.set_instance_transform(limb_i, _seg_xform(knee, ankle, 0.0155 * row_r))
			limb_i += 1
			_tarsus_mm.set_instance_transform(leg, _seg_xform(ankle, toe, 0.0095 * row_r))

	func _pose_claws(t: float, walking: float, defense: float, body_quat: Quaternion) -> void:
		var inv_body := body_quat.inverse()
		_pose_one_claw(1.0, t, walking, defense, inv_body, _arm_r, _forearm_r, _palm_r, _finger_r,
			CLAW_SCAN_AIM_R, CLAW_TUCKED_R, CLAW_FORWARD_R, CLAW_RAISED_R)
		_pose_one_claw(-1.0, t, walking, defense, inv_body, _arm_l, _forearm_l, _palm_l, _finger_l,
			CLAW_SCAN_AIM_L, CLAW_TUCKED_L, CLAW_FORWARD_L, CLAW_RAISED_L)

	func _pose_one_claw(
		side: float,
		t: float,
		walking: float,
		defense: float,
		inv_body: Quaternion,
		arm_n: Node3D,
		forearm_n: Node3D,
		palm_n: Node3D,
		finger_n: Node3D,
		scan_aim: Vector3,
		tucked_aim: Vector3,
		forward_aim: Vector3,
		raised_aim: Vector3
	) -> void:
		if arm_n == null or forearm_n == null or palm_n == null or finger_n == null:
			return
		var sway := sin(t * 6.8 + side * 1.3) * 0.026 * walking
		var lift := ReefG21Life._smoothstep(0.0, 0.96, defense) if side > 0.0 else ReefG21Life._smoothstep(0.055, 1.0, defense)
		var bend := 1.0 - lift
		var shoulder_lift := ReefG21Life._smoothstep(0.0, 0.82, lift)
		var elbow_bend := ReefG21Life._smoothstep(0.13, 0.94, lift)

		var q_s_yaw := Quaternion(Vector3.UP, side * 0.19 * shoulder_lift)
		var q_s_roll := Quaternion(Vector3.BACK, side * (0.04 + 0.40 * shoulder_lift))
		var shoulder_turn := q_s_yaw * q_s_roll

		var q_e_yaw := Quaternion(Vector3.UP, side * 0.44 * elbow_bend)
		var q_e_roll := Quaternion(Vector3.BACK, side * 0.43 * elbow_bend)
		var elbow_turn := q_e_yaw * q_e_roll

		var inv_arm := (shoulder_turn * elbow_turn).inverse()
		var raised_local := inv_arm * (inv_body * raised_aim)
		var aim := (tucked_aim * (bend * bend) + forward_aim * (2.0 * lift * bend) + raised_local * (lift * lift)).normalized()
		var wrist_turn := Quaternion(scan_aim.normalized(), aim)
		var reveal := ReefG21Life._smoothstep(0.42, 0.92, lift)
		wrist_turn = Quaternion(aim, -side * 0.84 * reveal + sway) * wrist_turn

		var hinge_axis := Vector3(0.0, 0.25, -side * 0.968).normalized()
		var finger_turn := Quaternion(hinge_axis, 0.45 * ReefG21Life._smoothstep(0.51, 0.96, lift))

		arm_n.quaternion = shoulder_turn
		forearm_n.quaternion = elbow_turn
		palm_n.quaternion = wrist_turn
		finger_n.quaternion = finger_turn

	static func _seg_xform(a: Vector3, b: Vector3, rad: float) -> Transform3D:
		var d := b - a
		var length := d.length()
		if length < 1e-5:
			return Transform3D(Basis.from_scale(Vector3(rad, 0.001, rad)), a)
		var y_ax := d / length
		var ref := Vector3.UP if absf(y_ax.y) < 0.92 else Vector3.RIGHT
		var x_ax := ref.cross(y_ax).normalized()
		var z_ax := y_ax.cross(x_ax).normalized()
		var basis := Basis(x_ax * rad, y_ax * length, z_ax * rad)
		return Transform3D(basis, a)


class JellyActor extends Node3D:
	var stable_id := ""
	var tile_id := ""
	var species_role := "observation" # Strictly non-catchable pelagic wildlife
	var center_w := Vector3.ZERO
	var heading := 0.5
	var phase := 0.0
	var height_above_bed := 2.4
	var member_index := 0
	var scale_val := 1.0
	var pulse_phase := 0.25
	var last_clearance_below_water := 0.0
	var last_clearance_above_bed := 0.0

	func setup(
		p_id: String,
		p_tile_id: String,
		p_center: Vector3,
		p_heading: float,
		p_phase: float,
		p_height: float,
		p_member: int,
		p_scale: float,
		mat_idx: int
	) -> void:
		stable_id = p_id
		tile_id = p_tile_id
		name = p_id.replace(":", "_")
		center_w = p_center
		heading = p_heading
		phase = p_phase
		height_above_bed = p_height
		member_index = p_member
		scale_val = p_scale
		scale = Vector3.ONE * scale_val

		var mat: ShaderMaterial = ReefG21Life._jelly_mats[mat_idx % ReefG21Life._jelly_mats.size()]
		pulse_phase = float(mat.get_shader_parameter("phase"))

		# Internal anatomy renders first; translucent mesoglea bell veils it.
		var tissue_mi := MeshInstance3D.new()
		tissue_mi.name = "Tissue"
		tissue_mi.mesh = ReefG21Life._jelly_tissue_mesh
		tissue_mi.material_override = mat
		tissue_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tissue_mi.sorting_offset = 1.0
		add_child(tissue_mi)

		var bell_mi := MeshInstance3D.new()
		bell_mi.name = "Bell"
		bell_mi.mesh = ReefG21Life._jelly_bell_mesh
		bell_mi.material_override = mat
		bell_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bell_mi.sorting_offset = 2.0
		add_child(bell_mi)

		position = center_w

	func update_drift(sim_t: float, waterline: float, height_fn: Callable, tile_visible: bool) -> void:
		if not tile_visible:
			return
		var along := (float(member_index) - 1.0) * 1.9 + 2.3 * sin(sim_t * 0.093 + phase * 0.19)
		var across := sin(phase) * 1.5 + 0.68 * cos(sim_t * 0.13 + phase)
		var px := center_w.x + along * cos(heading) - across * sin(heading)
		var pz := center_w.z + along * sin(heading) + across * cos(heading)
		var bed := float(height_fn.call(px, pz))
		var max_y := waterline - 0.95
		var min_y := bed + 0.85
		if max_y <= min_y + 0.15:
			visible = false
			return
		visible = true
		var bob := 0.24 * sin(sim_t * 0.55 + phase)
		var py := clampf(bed + height_above_bed + float(member_index) * 0.26 + bob, min_y, max_y)
		position = Vector3(px, py, pz)
		last_clearance_below_water = waterline - py
		last_clearance_above_bed = py - bed
		var wave := TAU * (sim_t * (0.37 + pulse_phase * 0.055) + pulse_phase)
		rotation = Vector3(
			0.11 * sin(sim_t * 0.42 + phase) + 0.04 * cos(wave),
			heading + 0.18 * sin(sim_t * 0.23 + phase),
			0.10 * cos(sim_t * 0.37 + phase)
		)


static func populate_tile(
	tile_id: String,
	tx: int,
	tz: int,
	parent: Node3D,
	height_fn: Callable,
	waterline: float,
	is_renewable_available_fn: Callable
) -> Dictionary:
	ensure_shared_assets()
	var result := {"crabs": [] as Array, "jellies": [] as Array, "seagrass": null}
	var root := Node3D.new()
	root.name = "G21Life"
	parent.add_child(root)

	# Tile origin in Reef R -> World W:
	# rx in [tx*32, (tx+1)*32), rz in [tz*32, (tz+1)*32)
	# W.x = 79.0 - rz, W.z = rx + 9.2
	var rx0 := float(tx) * 32.0
	var rz0 := float(tz) * 32.0

	# 1. Mudflat Crabs (benthic, catchable, renewable stable IDs g21_crab:<tx>:<tz>:<slot>).
	var crab_specs: Array = []
	if tx == 0 and tz == 1:
		# Iconic shallow-reef crab bed near cottage dive-entry shelf (W ~ (41, bed, 10)).
		crab_specs = [
			[0, 40.6, 11.6, 0.92, 2.90],
			[1, 38.4, 7.6, 0.85, 2.35],
			[2, 43.8, 12.6, 0.96, 1.30],
			[3, 36.2, 13.4, 0.82, 1.05],
			[4, 45.6, 8.9, 0.88, -2.10],
		]
	else:
		# Deterministic habitat crabs on submerged near/mid coastal tiles (avoid dry land tiles).
		var h0 := _tile_hash(tx, tz, 11)
		var count := 2 if h0 < 0.65 else 3
		for slot in count:
			var u := 0.16 + 0.68 * _tile_hash(tx, tz, 31 + slot * 7)
			var v := 0.16 + 0.68 * _tile_hash(tx, tz, 53 + slot * 11)
			var rx := rx0 + u * 32.0
			var rz := rz0 + v * 32.0
			var wx := 79.0 - rz
			var wz := rx + 9.2
			var sc := 0.80 + 0.18 * _tile_hash(tx, tz, 89 + slot * 5)
			var yaw := _tile_hash(tx, tz, 107 + slot * 13) * TAU
			crab_specs.append([slot, wx, wz, sc, yaw])

	for spec in crab_specs:
		var slot: int = spec[0]
		var wx: float = spec[1]
		var wz: float = spec[2]
		var sc: float = spec[3]
		var yaw: float = spec[4]
		var bed := float(height_fn.call(wx, wz))
		# Crabs live on submerged sandy/reef beds (0.70m..10.5m depth), never dry beach or steep cliffs.
		if bed > waterline - 0.70 or bed < waterline - 10.5:
			continue
		var gx := absf(float(height_fn.call(wx + 0.45, wz)) - float(height_fn.call(wx - 0.45, wz)))
		var gz := absf(float(height_fn.call(wx, wz + 0.45)) - float(height_fn.call(wx, wz - 0.45)))
		if maxf(gx, gz) > 0.42:
			continue
		var sid := "g21_crab:%d:%d:%d" % [tx, tz, slot]
		var avail := true
		if is_renewable_available_fn.is_valid():
			avail = bool(is_renewable_available_fn.call(sid))
		var crab := CrabActor.new()
		crab.setup(sid, tile_id, Vector3(wx, bed, wz), sc, yaw, hash(sid), avail)
		root.add_child(crab)
		result["crabs"].append(crab)

	# 2. Moon Jellyfish (pelagic, observation-only, stable IDs g21_jelly:<tx>:<tz>:<member>).
	var jelly_center := Vector3.ZERO
	var jelly_count := 0
	var jelly_heading := 0.55
	var jelly_seed := _tile_hash(tx, tz, 211)
	if tx == 0 and tz == 1:
		# Iconic shallow-to-mid dropoff colony right off the cottage dive shelf.
		jelly_center = Vector3(31.5, waterline - 2.2, 16.5)
		jelly_count = 4
		jelly_heading = 0.68
	elif tx == 0 and tz == 0:
		# Open-water mid-column colony heading toward the wreck & kelp edge.
		jelly_center = Vector3(55.0, waterline - 2.6, 20.0)
		jelly_count = 4
		jelly_heading = 1.15
	elif jelly_seed > 0.34:
		var rx := rx0 + (0.26 + 0.48 * _tile_hash(tx, tz, 223)) * 32.0
		var rz := rz0 + (0.26 + 0.48 * _tile_hash(tx, tz, 229)) * 32.0
		var wx := 79.0 - rz
		var wz := rx + 9.2
		var bed := float(height_fn.call(wx, wz))
		if bed <= waterline - 2.45:
			jelly_center = Vector3(wx, waterline - 2.0, wz)
			jelly_count = 2 + int(floorf(_tile_hash(tx, tz, 241) * 3.0))
			jelly_heading = 0.52 + 0.73 * sin(wx * 0.024 + wz * 0.017)

	if jelly_count > 0:
		var base_bed := float(height_fn.call(jelly_center.x, jelly_center.z))
		if base_bed <= waterline - 2.35:
			for m in jelly_count:
				var sid := "g21_jelly:%d:%d:%d" % [tx, tz, m]
				var j_scale := 1.05 if m == 0 else (0.64 + float((m * 7 + absi(tx) * 3 + absi(tz) * 5) % 11) * 0.036)
				var j_phase := float(m) * 2.39996 + jelly_seed * TAU
				var h_above := clampf(1.35 + 1.45 * _tile_hash(tx, tz, 263 + m * 7), 1.15, maxf(1.25, (waterline - base_bed) - 1.25))
				var jelly := JellyActor.new()
				jelly.setup(sid, tile_id, jelly_center, jelly_heading, j_phase, h_above, m, j_scale, m + absi(tx + tz))
				jelly.update_drift(0.0, waterline, height_fn, true)
				root.add_child(jelly)
				result["jellies"].append(jelly)

	# 3. Representative ecological zone vegetation upgrade (TE-G21 §4.A.5):
	#    Multi-blade curved/twisted shallow seagrass meadow in tile (0, 1) around cottage dive entry.
	if tx == 0 and tz == 1 and _seagrass_mesh != null and _seagrass_mat != null:
		var transforms: Array[Transform3D] = []
		var rng := RandomNumberGenerator.new()
		rng.seed = 210101
		for k in 46:
			var wx := 31.0 + rng.randf() * 17.5
			var wz := 4.5 + rng.randf() * 14.0
			# Keep a natural sunlit sandy pocket clear around iconic shallow crab 0 (40.6, 11.6).
			if Vector2(wx - 40.6, wz - 11.6).length() < 1.85:
				continue
			var bed := float(height_fn.call(wx, wz))
			if bed > waterline - 0.55 or bed < waterline - 6.8:
				continue
			var gx := absf(float(height_fn.call(wx + 0.4, wz)) - float(height_fn.call(wx - 0.4, wz)))
			var gz := absf(float(height_fn.call(wx, wz + 0.4)) - float(height_fn.call(wx, wz - 0.4)))
			if maxf(gx, gz) > 0.36:
				continue
			var s := 0.85 + rng.randf() * 0.48
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * (0.90 + rng.randf() * 0.25), s))
			transforms.append(Transform3D(b, Vector3(wx, bed - 0.03, wz)))
		if not transforms.is_empty():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _seagrass_mesh
			mm.instance_count = transforms.size()
			for i in transforms.size():
				mm.set_instance_transform(i, transforms[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "G21ShallowSeagrassMeadow"
			mmi.multimesh = mm
			mmi.material_override = _seagrass_mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
			result["seagrass"] = mmi

	return result
