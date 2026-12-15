extends Node3D
class_name WreckInteriorG28

## TE-G28-WRECK-INTERIOR-PRODUCTION: Optional opt-in (--g28-wreck-interior) breached aft hold
## interior exploration space built seamlessly inside the real open eastern stern breach of the
## Point Reyes Shipwreck scan (HistoricalPointReyesWreck, AABB X=[57.53..70.34], Z=[58.29..61.88]).
##
## Engineering & Reuse First contract:
## - Zero modifications to existing Point Reyes hull mesh, hull trimesh collider, discovery ID
##   ("coast_wreck_point_reyes"), 3 harvestable resources, seabed terrain, player capsule, or save files.
## - Reuses Poly Haven CC0 weathered timber textures (wreck-timber-color.webp, wreck-timber-relief.jpg),
##   shared reef_optics.gdshaderinc, legal CC0 coastal_forage_props.glb nautical crates/jars/bottles,
##   local CC0 pencil_urchin_cc0.glb, sand_star_cc0.glb, and pacific-herring.glb.
## - Restores bluetime@72c124f6 wreck.ts procedural 6-plate acorn barnacles (hullBarnacles) in a single
##   MultiMeshInstance3D draw call across the hull and interior ribs.
## - Non-persistent optional observation clue integrates cleanly with existing J Dive Journal.
## - Suspends visuals & animations when player is >54 m away, indoors, or far from water.

const TIMBER_SHADER_PATH := "res://shaders/wreck_interior_timber_g28.gdshader"
const SHAFT_SHADER_PATH := "res://shaders/wreck_light_shaft_g28.gdshader"
const REEF_ROOT := "res://assets/reef/"
const FORAGE_PROPS_PATH := "res://assets/glb/coastal_forage_props.glb"

# Anchored inside the surveyed open aft/stern breach of HistoricalPointReyesWreck (X=65.35..70.34, Z=58.29..61.88)
const HOLD_ORIGIN := Vector3(67.75, -27.28, 60.06)
const HOLD_YAW := 0.0337 # Matches surveyed Point Reyes hull longitudinal axis (-1.93 deg)
const ACTIVE_RADIUS := 54.0
const ACTIVE_RADIUS_OFF := 60.0

# Key reference points in hold-local coordinates (for telemetry & observation)
const CLUE_LOCAL := Vector3(-1.35, 0.55, 0.65)
const OBSERVATION_LOCAL := Vector3(-0.65, 0.85, 0.05)
const STERN_ENTRY_LOCAL := Vector3(2.35, 0.95, 0.0)
const STARBOARD_BREACH_LOCAL := Vector3(0.85, 0.95, -1.95)

var world_loader = null
var coast_stream = null

var enabled := true
var life_art_02_enabled := false
var paused := false
var active_visuals := false
var _stopping := false
var _sim_time := 0.0
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

# Non-persistent exploration state (ZERO save schema pollution)
var player_inside_hold := false
var entered_hold_ever := false
var clue_observed := false
var clue_toast_pending := ""

var _hold_root: Node3D = null
var _visual_group: Node3D = null
var _collider_group: Node3D = null
var _timber_mat: ShaderMaterial = null
var _shaft_mat: ShaderMaterial = null
var _fill_light: OmniLight3D = null
var _barnacle_count := 0
var _fish_agents: Array = [] # [{node, base_local, phase, speed, radius_x, radius_z, y_amp}]
var _la02_fish_updates := 0
var _prop_count := 0
var _marine_count := 0

const CLUE_TEXT := "沉船残舱 · 褪色航行板写着「雾季前在沉木湾抛锚避风」，船肋间栖着海胆与小鱼。"
const JOURNAL_NOTE := "沉木湾旧船残舱 · 褪色航行板：「雾季前在沉木湾抛锚避风」（本次下潜观察）"


func setup(p_world_loader) -> void:
	world_loader = p_world_loader
	if p_world_loader != null and p_world_loader.reef_water != null:
		coast_stream = p_world_loader.reef_water.g20_stream

	_hold_root = Node3D.new()
	_hold_root.name = "WreckAftHoldRoot"
	_hold_root.position = HOLD_ORIGIN
	_hold_root.rotation.y = HOLD_YAW
	add_child(_hold_root)

	_visual_group = Node3D.new()
	_visual_group.name = "Visuals"
	_hold_root.add_child(_visual_group)

	_collider_group = Node3D.new()
	_collider_group.name = "LocalColliders"
	_hold_root.add_child(_collider_group)

	_init_materials()
	_build_hold_structure()
	_build_local_colliders()
	_build_nautical_traces()
	_build_light_shafts()
	_build_hull_barnacles()
	_build_sheltering_marine_life()

	# Start hidden until player approaches the wreck offshore
	_set_visuals_active(false)


func _init_materials() -> void:
	var focus_atlas = load(REEF_ROOT + "wave-focus.webp")
	var t_shader := load(TIMBER_SHADER_PATH) as Shader
	if t_shader != null:
		_timber_mat = ShaderMaterial.new()
		_timber_mat.shader = t_shader
		_timber_mat.set_shader_parameter("detail_color", load(REEF_ROOT + "wreck-timber-color.webp"))
		_timber_mat.set_shader_parameter("detail_relief", load(REEF_ROOT + "wreck-timber-relief.jpg"))
		_timber_mat.set_shader_parameter("focus_atlas", focus_atlas)
		_timber_mat.set_shader_parameter("waterline", 0.034)
		_timber_mat.set_shader_parameter("floor_y", HOLD_ORIGIN.y)
		_timber_mat.set_shader_parameter("solar_weight", _solar)
		_timber_mat.set_shader_parameter("sun_direction", _sun)

	var s_shader := load(SHAFT_SHADER_PATH) as Shader
	if s_shader != null:
		_shaft_mat = ShaderMaterial.new()
		_shaft_mat.shader = s_shader
		_shaft_mat.set_shader_parameter("solar_weight", _solar)
		_shaft_mat.set_shader_parameter("sim_time", 0.0)


func _add_box_to_st(st: SurfaceTool, center: Vector3, size: Vector3, rot: Vector3, col: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var basis := Basis.from_euler(rot)
	var faces := [
		[Vector3(0, 0, 1),  Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz)],
		[Vector3(0, 0, -1), Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz)],
		[Vector3(1, 0, 0),  Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz)],
		[Vector3(-1, 0, 0), Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, 1, 0),  Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz)],
		[Vector3(0, -1, 0), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz)],
	]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for f in faces:
		var n: Vector3 = (basis * (f[0] as Vector3)).normalized()
		var p0: Vector3 = center + basis * (f[1] as Vector3)
		var p1: Vector3 = center + basis * (f[2] as Vector3)
		var p2: Vector3 = center + basis * (f[3] as Vector3)
		var p3: Vector3 = center + basis * (f[4] as Vector3)
		for idx in [0, 1, 2, 0, 2, 3]:
			var pts := [p0, p1, p2, p3]
			st.set_color(col)
			st.set_normal(n)
			st.set_uv(uvs[idx])
			st.add_vertex(pts[idx])


func _build_hold_structure() -> void:
	## Build a single merged ArrayMesh of weathered ship ribs, broken hull planks,
	## forward cabin bulkhead (with barred dark doorway into intact hull), bilge floorboards,
	## and broken overhead deck cross-beams. 1 draw call, cohesive triplanar timber finish.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_rib := Color(0.84, 0.78, 0.72)
	var col_plank := Color(0.92, 0.87, 0.80)
	var col_floor := Color(0.76, 0.73, 0.66)
	var col_dark := Color(0.54, 0.50, 0.46)
	var col_beam := Color(0.88, 0.82, 0.74)

	# 1. Bilge sleepers & sand-drifted oak hold floorboards (local Y ~ +0.06..+0.16)
	for i in range(6):
		var sx := -1.85 + float(i) * 0.74
		_add_box_to_st(st, Vector3(sx, 0.02, 0.05), Vector3(0.14, 0.14, 2.75), Vector3(0.0, 0.0, 0.02), col_dark)
	# Longitudinal deck planks with natural gaps & slight settlement tilt
	var plank_zs := [-1.08, -0.74, -0.38, -0.02, 0.34, 0.70, 1.06]
	for pi in range(plank_zs.size()):
		var pz: float = plank_zs[pi]
		var len_x := 3.85 if pi >= 2 else 3.35
		var cx := -0.10 if pi >= 2 else -0.30
		var tilt_x := 0.018 * sin(float(pi) * 1.7)
		var tilt_z := 0.022 * cos(float(pi) * 1.3)
		var y_off := 0.13 + 0.015 * sin(float(pi) * 2.1)
		_add_box_to_st(st, Vector3(cx, y_off, pz), Vector3(len_x, 0.075, 0.31), Vector3(tilt_x, 0.008 * float(pi - 3), tilt_z), col_floor)

	# 2. Port sheltering curved hull ribs & strake planks (local Z = +1.46..+1.66)
	# Taper aft-most ribs & stagger broken plank lengths so the silhouette reads as a storm-broken hull, not a box
	var rib_xs := [-2.02, -1.36, -0.70, -0.04, 0.62, 1.28, 1.90]
	var rib_tops := [2.74, 2.74, 2.74, 2.72, 1.95, 1.45, 0.92]
	for ri in range(rib_xs.size()):
		var rx: float = rib_xs[ri]
		var top_h: float = rib_tops[ri]
		# Slight stern hull beam taper on the last 2 ribs
		var z_taper := 0.0 if ri < 5 else (-0.14 if ri == 5 else -0.34)
		# Lower curved bilge knee
		_add_box_to_st(st, Vector3(rx, 0.28, 1.36 + z_taper), Vector3(0.15, 0.85, 0.16), Vector3(-0.34, 0.0, 0.0), col_rib)
		# Mid upright hull frame
		if top_h > 1.05:
			var mid_h := minf(1.32, top_h - 0.55)
			_add_box_to_st(st, Vector3(rx, 0.60 + mid_h * 0.5, 1.54 + z_taper), Vector3(0.15, mid_h, 0.16), Vector3(0.04, 0.0, 0.0), col_rib)
		# Upper tumblehome gunwale rib
		if top_h > 1.85:
			var up_h := top_h - 1.72
			_add_box_to_st(st, Vector3(rx, 1.74 + up_h * 0.5, 1.48 + z_taper), Vector3(0.14, up_h, 0.15), Vector3(0.20, 0.0, 0.0), col_rib)

	# Port horizontal hull strakes (jagged storm-broken taper toward stern)
	var strake_specs := [
		[0.32, 1.48, 3.95, -0.22, 0.27],
		[0.68, 1.56, 3.65, -0.36, 0.28],
		[1.06, 1.60, 3.25, -0.56, 0.27],
		[1.46, 1.61, 2.85, -0.76, 0.26],
		[1.86, 1.58, 2.38, -0.98, 0.25],
		[2.26, 1.52, 1.92, -1.20, 0.24],
		[2.58, 1.46, 1.45, -1.42, 0.21],
	]
	for sp in strake_specs:
		_add_box_to_st(st, Vector3(sp[3], sp[0], sp[1]), Vector3(sp[2], sp[4], 0.085), Vector3(0.04, 0.0, 0.0), col_plank)
	# Scattered broken timber planks resting naturally on the sand at the stern breach edge
	_add_box_to_st(st, Vector3(2.32, 0.04, 0.72), Vector3(1.18, 0.06, 0.24), Vector3(0.06, -0.38, -0.08), col_dark)
	_add_box_to_st(st, Vector3(2.15, 0.02, -0.78), Vector3(0.95, 0.06, 0.22), Vector3(-0.05, 0.44, 0.07), col_dark)

	# 3. Starboard wall: forward sheltered corner (X=-2.15..-0.30) + wide open breach (X=-0.25..+2.15)
	for ri in range(3):
		var rx: float = rib_xs[ri]
		_add_box_to_st(st, Vector3(rx, 0.24, -1.32), Vector3(0.15, 0.82, 0.16), Vector3(0.32, 0.0, 0.0), col_rib)
		_add_box_to_st(st, Vector3(rx, 1.18, -1.48), Vector3(0.15, 1.24, 0.16), Vector3(-0.04, 0.0, 0.0), col_rib)
		if ri < 2:
			_add_box_to_st(st, Vector3(rx, 2.15, -1.43), Vector3(0.14, 0.96, 0.15), Vector3(-0.18, 0.0, 0.0), col_rib)
	# Forward starboard strakes (staggered jagged breach edge)
	var stbd_strakes := [
		[0.28, -1.42, 2.25, -1.10, 0.26],
		[0.64, -1.51, 2.00, -1.22, 0.27],
		[1.02, -1.55, 1.78, -1.32, 0.27],
		[1.42, -1.55, 1.55, -1.44, 0.26],
		[1.82, -1.51, 1.32, -1.55, 0.25],
		[2.20, -1.46, 1.05, -1.68, 0.22],
	]
	for sp in stbd_strakes:
		_add_box_to_st(st, Vector3(sp[3], sp[0], sp[1]), Vector3(sp[2], sp[4], 0.085), Vector3(-0.04, 0.0, 0.0), col_plank)

	# Low broken starboard gunwale stub & sheared rib stumps along the wide side breach (local Y <= +0.34)
	_add_box_to_st(st, Vector3(0.95, 0.14, -1.42), Vector3(2.15, 0.24, 0.14), Vector3(0.0, 0.02, -0.04), col_dark)
	_add_box_to_st(st, Vector3(0.62, 0.24, -1.38), Vector3(0.14, 0.56, 0.15), Vector3(0.28, 0.0, 0.08), col_rib)
	_add_box_to_st(st, Vector3(1.52, 0.22, -1.34), Vector3(0.14, 0.48, 0.15), Vector3(0.22, 0.0, -0.10), col_rib)

	# 4. Forward midship cabin bulkhead (local X = -2.18) with dark recessed hatchway & shelf
	# Left (starboard) & right (port) bulkhead walls framing the recessed central doorway (Z=-0.45..+0.45)
	_add_box_to_st(st, Vector3(-2.16, 1.38, -0.98), Vector3(0.14, 2.75, 1.06), Vector3.ZERO, col_plank)
	_add_box_to_st(st, Vector3(-2.16, 1.38, 1.00), Vector3(0.14, 2.75, 1.12), Vector3.ZERO, col_plank)
	# Doorway lintel header & sill
	_add_box_to_st(st, Vector3(-2.16, 2.26, 0.0), Vector3(0.16, 0.98, 0.96), Vector3.ZERO, col_plank)
	_add_box_to_st(st, Vector3(-2.16, 0.24, 0.0), Vector3(0.18, 0.30, 0.96), Vector3.ZERO, col_dark)
	# Doorframe jambs
	_add_box_to_st(st, Vector3(-2.08, 1.06, -0.46), Vector3(0.14, 1.56, 0.10), Vector3.ZERO, col_rib)
	_add_box_to_st(st, Vector3(-2.08, 1.06, 0.46), Vector3(0.14, 1.56, 0.10), Vector3.ZERO, col_rib)
	_add_box_to_st(st, Vector3(-2.08, 1.80, 0.0), Vector3(0.14, 0.12, 1.02), Vector3.ZERO, col_rib)
	# Dark shadowed recess box behind doorway (gives real depth looking forward into intact hull!)
	_add_box_to_st(st, Vector3(-2.62, 1.05, 0.0), Vector3(0.10, 1.75, 1.10), Vector3.ZERO, Color(0.18, 0.20, 0.22))
	# Two storm-splintered crossed timbers partially barring the dark collapsed forward hatch
	_add_box_to_st(st, Vector3(-2.12, 1.12, 0.02), Vector3(0.07, 0.14, 1.06), Vector3(0.24, 0.04, 0.0), col_beam)
	_add_box_to_st(st, Vector3(-2.10, 0.78, -0.02), Vector3(0.07, 0.13, 1.04), Vector3(-0.18, -0.03, 0.0), col_beam)

	# Bulkhead wall shelf (port side of doorway, Y = +1.08) for sunken jar/bottle
	_add_box_to_st(st, Vector3(-1.94, 1.06, 0.98), Vector3(0.32, 0.06, 0.82), Vector3(0.0, 0.0, -0.03), col_beam)
	_add_box_to_st(st, Vector3(-1.98, 0.93, 0.66), Vector3(0.22, 0.20, 0.06), Vector3.ZERO, col_dark)
	_add_box_to_st(st, Vector3(-1.98, 0.93, 1.30), Vector3(0.22, 0.20, 0.06), Vector3.ZERO, col_dark)

	# 5. Shattered overhead deck cross-beams (local Y = +2.74, >= 2.50 m above floor!)
	# Only 3 beams strictly resting on full-height ribs (X = -1.82, -1.00, -0.18) -> ZERO floating beams!
	var beam_xs := [-1.82, -1.00, -0.18]
	for bi in range(beam_xs.size()):
		var bx: float = beam_xs[bi]
		var span_z := 2.95 if bi < 2 else 2.15
		var cz := 0.04 if bi < 2 else 0.48
		_add_box_to_st(st, Vector3(bx, 2.75, cz), Vector3(0.18, 0.16, span_z), Vector3(0.02 * float(bi - 1), 0.0, 0.015 * float(bi)), col_beam)

	# Partial broken upper deck planks over port/forward corner (creates caustic light-shaft slots!)
	_add_box_to_st(st, Vector3(-1.30, 2.86, 1.18), Vector3(2.15, 0.07, 0.34), Vector3(0.02, 0.0, 0.0), col_plank)
	_add_box_to_st(st, Vector3(-1.45, 2.86, 0.78), Vector3(1.85, 0.07, 0.32), Vector3(0.01, 0.02, 0.0), col_plank)
	_add_box_to_st(st, Vector3(-1.62, 2.86, -0.92), Vector3(1.25, 0.07, 0.36), Vector3(-0.02, -0.02, 0.0), col_plank)
	# One dramatic broken stern knee post at port stern
	_add_box_to_st(st, Vector3(1.88, 0.62, 1.20), Vector3(0.16, 1.28, 0.16), Vector3(0.12, 0.0, -0.22), col_rib)

	var m := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "AftHoldTimberStructure"
	mi.mesh = m
	mi.material_override = _timber_mat
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_visual_group.add_child(mi)


func _add_box_collider(col_name: String, center: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = col_name
	body.collision_layer = 1 # Standard solid wall/floor mask matching player.collision_mask = 1
	body.collision_mask = 0
	body.set_meta("surface_type", "wood")
	body.set_meta("sector", "g28_wreck_interior")
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = center
	body.add_child(cs)
	_collider_group.add_child(body)


func _build_local_colliders() -> void:
	## Smooth, snag-free primitive BoxShape3D colliders matching the aft hold timbers while
	## preserving >= 2.50 m clear vertical height and wide reversible breaches at stern (+X) and starboard (-Z).
	# Hold floor deck (top at local Y = +0.16)
	_add_box_collider("HoldFloorCol", Vector3(-0.05, 0.04, 0.05), Vector3(4.15, 0.24, 2.75))
	# Forward midship bulkhead (keeps player from snagging on uneven scan back wall)
	_add_box_collider("ForwardBulkheadCol", Vector3(-2.18, 1.40, 0.02), Vector3(0.24, 2.85, 3.15))
	# Port sheltering hull wall
	_add_box_collider("PortWallCol", Vector3(-0.05, 1.42, 1.62), Vector3(4.35, 2.85, 0.22))
	# Starboard forward corner wall (leaves wide open breach X = -0.25..+2.15!)
	_add_box_collider("StarboardForwardWallCol", Vector3(-1.32, 1.22, -1.52), Vector3(1.85, 2.40, 0.22))
	# Starboard low breach sill (local Y <= +0.26, leaves > 2.4 m vertical breach clearance!)
	_add_box_collider("StarboardBreachSillCol", Vector3(0.95, 0.12, -1.44), Vector3(2.20, 0.28, 0.22))
	# Overhead forward deck beams (underside at local Y = +2.68 -> 2.52 m clear headroom!)
	_add_box_collider("OverheadBeamsCol", Vector3(-0.70, 2.82, 0.28), Vector3(2.90, 0.28, 2.55))


func _make_underwater_prop_mat(albedo: Color, rough: float = 0.80, metal: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	# Strong 26m deep underwater red-absorption + silt-darkened patina so props match reef_optics timber
	mat.albedo_color = Color(albedo.r * 0.26, albedo.g * 0.42, albedo.b * 0.44, 1.0)
	mat.roughness = rough
	mat.metallic = metal
	return mat


func _build_nautical_traces() -> void:
	## Quiet human life traces inside the aft hold:
	## 1) Procedural weathered mariner's chart chest + slate logbook + brass compass (observation point)
	## 2) Verdigris brass storm lantern hanging beside bulkhead hatch
	## 3) Coiled hemp mooring rope + leaning wooden tiller/helm bar
	## 4) Reused legal CC0 coastal_forage_props.glb crate, jars, stoneware pitcher & bottles.
	var wood_mat := _timber_mat
	var brass_mat := _make_underwater_prop_mat(Color(0.46, 0.40, 0.22), 0.52, 0.55)
	var verdigris_mat := _make_underwater_prop_mat(Color(0.20, 0.38, 0.34), 0.78, 0.30)
	var slate_mat := _make_underwater_prop_mat(Color(0.20, 0.26, 0.28), 0.82, 0.05)
	var rope_mat := _make_underwater_prop_mat(Color(0.36, 0.34, 0.26), 0.96, 0.0)

	# 1. Mariner's Chart Chest resting cleanly atop port-side sand slope (local Y = +0.30)
	var chest := Node3D.new()
	chest.name = "MarinersChartChest"
	chest.position = Vector3(-1.38, 0.30, 0.72)
	chest.rotation.y = 0.34
	_visual_group.add_child(chest)

	var chest_st := SurfaceTool.new()
	chest_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Chest body
	_add_box_to_st(chest_st, Vector3(0.0, 0.20, 0.0), Vector3(0.74, 0.40, 0.44), Vector3.ZERO, Color(0.76, 0.70, 0.62))
	# Hinged weathered lid opened cleanly BACKWARD (-Z) so the interior slate & compass are unobstructed
	_add_box_to_st(chest_st, Vector3(0.0, 0.52, -0.34), Vector3(0.76, 0.06, 0.44), Vector3(-0.92, 0.0, 0.0), Color(0.80, 0.74, 0.66))
	var chest_mi := MeshInstance3D.new()
	chest_mi.mesh = chest_st.commit()
	chest_mi.material_override = wood_mat
	chest_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	chest_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(chest_mi)

	# Tarnished dark bronze corner straps & clasp on chest
	var band_st := SurfaceTool.new()
	band_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box_to_st(band_st, Vector3(-0.33, 0.20, 0.0), Vector3(0.035, 0.41, 0.46), Vector3.ZERO, Color.WHITE)
	_add_box_to_st(band_st, Vector3(0.33, 0.20, 0.0), Vector3(0.035, 0.41, 0.46), Vector3.ZERO, Color.WHITE)
	_add_box_to_st(band_st, Vector3(0.0, 0.32, 0.225), Vector3(0.10, 0.08, 0.022), Vector3.ZERO, Color.WHITE)
	var band_mi := MeshInstance3D.new()
	band_mi.mesh = band_st.commit()
	band_mi.material_override = brass_mat
	band_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	band_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(band_mi)

	# Carved slate logbook board & tarnished brass compass resting cleanly on chest top (+0.41)
	var slate_mi := MeshInstance3D.new()
	var slate_box := BoxMesh.new()
	slate_box.size = Vector3(0.32, 0.024, 0.24)
	slate_mi.mesh = slate_box
	slate_mi.material_override = slate_mat
	slate_mi.position = Vector3(-0.10, 0.415, 0.02)
	slate_mi.rotation = Vector3(0.0, -0.22, 0.0)
	slate_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(slate_mi)

	var compass_mi := MeshInstance3D.new()
	var comp_cyl := CylinderMesh.new()
	comp_cyl.top_radius = 0.072
	comp_cyl.bottom_radius = 0.078
	comp_cyl.height = 0.038
	comp_cyl.radial_segments = 16
	compass_mi.mesh = comp_cyl
	compass_mi.material_override = brass_mat
	compass_mi.position = Vector3(0.17, 0.422, 0.05)
	compass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(compass_mi)
	_prop_count += 3

	# 2. Verdigris Brass Storm Lantern hanging on bulkhead hook
	var lantern := Node3D.new()
	lantern.name = "VerdigrisStormLantern"
	lantern.position = Vector3(-1.95, 1.66, 0.64)
	lantern.rotation = Vector3(0.08, 0.25, -0.11)
	_visual_group.add_child(lantern)
	var l_body := MeshInstance3D.new()
	var l_cyl := CylinderMesh.new()
	l_cyl.top_radius = 0.075; l_cyl.bottom_radius = 0.095; l_cyl.height = 0.22; l_cyl.radial_segments = 12
	l_body.mesh = l_cyl
	l_body.material_override = verdigris_mat
	l_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(l_body)
	var l_cap := MeshInstance3D.new()
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.03; cap_cyl.bottom_radius = 0.11; cap_cyl.height = 0.08; cap_cyl.radial_segments = 12
	l_cap.mesh = cap_cyl
	l_cap.material_override = brass_mat
	l_cap.position = Vector3(0.0, 0.14, 0.0)
	l_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lantern.add_child(l_cap)
	_prop_count += 1

	# 3. Coiled Mooring Rope + Broken Wooden Tiller/Helm Bar resting atop port sand slope
	var rope := MeshInstance3D.new()
	rope.name = "CoiledMooringRope"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.18; torus.outer_radius = 0.29; torus.rings = 18; torus.ring_segments = 10
	rope.mesh = torus
	rope.material_override = rope_mat
	rope.position = Vector3(-0.34, 0.36, 1.02)
	rope.rotation = Vector3(0.12, 0.0, 0.0)
	rope.scale = Vector3(1.0, 0.62, 1.0)
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_group.add_child(rope)

	var helm := Node3D.new()
	helm.name = "BrokenHelmWheel"
	helm.position = Vector3(0.58, 0.72, 1.32)
	helm.rotation = Vector3(-0.24, -0.18, 0.16)
	_visual_group.add_child(helm)
	var wheel_rim := MeshInstance3D.new()
	var w_tor := TorusMesh.new()
	w_tor.inner_radius = 0.29; w_tor.outer_radius = 0.35; w_tor.rings = 20; w_tor.ring_segments = 10
	wheel_rim.mesh = w_tor
	wheel_rim.material_override = wood_mat
	wheel_rim.rotation.x = PI * 0.5
	wheel_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	helm.add_child(wheel_rim)
	for si in range(6):
		var spoke := MeshInstance3D.new()
		var sp_cyl := CylinderMesh.new()
		sp_cyl.top_radius = 0.018; sp_cyl.bottom_radius = 0.022; sp_cyl.height = 0.78; sp_cyl.radial_segments = 8
		spoke.mesh = sp_cyl
		spoke.material_override = wood_mat
		spoke.rotation.z = float(si) * PI / 3.0
		spoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		helm.add_child(spoke)
	_prop_count += 2

	# 4. Reuse legal CC0 coastal_forage_props.glb (wooden crate, stoneware jars, pitcher, bottles)
	if ResourceLoader.exists(FORAGE_PROPS_PATH):
		var pack := ResourceLoader.load(FORAGE_PROPS_PATH) as PackedScene
		if pack != null:
			var src := pack.instantiate()
			var prop_specs := [
				["grocery_wooden_crate", Vector3(-1.48, 0.17, -0.96), Vector3(0.0, 0.42, 0.06), Vector3(1.12, 1.12, 1.12), _make_underwater_prop_mat(Color(0.38, 0.34, 0.28), 0.92)],
				["grocery_jar_trio", Vector3(-1.90, 1.09, 0.94), Vector3(0.0, 0.15, 0.0), Vector3(0.92, 0.92, 0.92), _make_underwater_prop_mat(Color(0.36, 0.42, 0.38), 0.68)],
				["pitcher_1", Vector3(-1.42, 0.50, -0.94), Vector3(0.18, 0.6, 0.45), Vector3(1.00, 1.00, 1.00), _make_underwater_prop_mat(Color(0.38, 0.36, 0.32), 0.75)],
				["bottle_0", Vector3(-1.05, 0.34, 0.98), Vector3(1.52, 0.55, 0.15), Vector3(1.10, 1.10, 1.10), _make_underwater_prop_mat(Color(0.18, 0.38, 0.32), 0.42)],
			]
			for ps in prop_specs:
				var found = src.find_child(ps[0], true, false)
				if found != null:
					var dup := found.duplicate() as Node3D
					if dup != null:
						dup.position = ps[1]
						dup.rotation = ps[2]
						dup.scale = ps[3]
						_apply_prop_override(dup, ps[4])
						_visual_group.add_child(dup)
						_prop_count += 1
			src.free()


func _apply_prop_override(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_apply_prop_override(ch, mat)


func _build_light_shafts() -> void:
	## 4 soft angled sunbeam shaft quads streaming through gaps between broken overhead deck beams,
	## plus 1 non-shadow lightweight turquoise fill OmniLight3D so interior ribs & traces read clearly.
	if _shaft_mat != null:
		var quad := QuadMesh.new()
		quad.size = Vector2(1.05, 2.75)
		var shafts := [
			[Vector3(-1.38, 1.48, -0.05), Vector3(0.18, 0.35, -0.22)],
			[Vector3(-0.56, 1.46, 0.22),  Vector3(0.16, -0.42, -0.20)],
			[Vector3(0.26, 1.45, -0.10),  Vector3(0.20, 0.28, -0.24)],
			[Vector3(1.10, 1.42, 0.32),   Vector3(0.15, -0.30, -0.18)],
		]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad
		mm.instance_count = shafts.size()
		for i in range(shafts.size()):
			var b := Basis.from_euler(shafts[i][1])
			mm.set_instance_transform(i, Transform3D(b, shafts[i][0]))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "WreckSunbeamShafts"
		mmi.multimesh = mm
		mmi.material_override = _shaft_mat
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_group.add_child(mmi)

	# Lightweight non-shadow underwater ambient bounce inside the hold (zero shadow map cost!)
	_fill_light = OmniLight3D.new()
	_fill_light.name = "WreckHoldAmbientBounce"
	_fill_light.position = Vector3(-0.75, 1.65, 0.20)
	_fill_light.light_color = Color(0.46, 0.80, 0.84)
	_fill_light.light_energy = 0.38
	_fill_light.omni_range = 6.2
	_fill_light.omni_attenuation = 1.6
	_fill_light.shadow_enabled = false
	_visual_group.add_child(_fill_light)


func _build_acorn_barnacle_mesh() -> ArrayMesh:
	## Exact port of bluetime@72c124f6 apps/blue-hour/studies/reef-canyon/wreck.ts acornShell()
	## (6 uneven calcareous plates rising from a broad foot to an open aperture and inner wall).
	const SIDES := 16
	const RINGS := [
		[1.04, 0.00], [1.00, 0.18], [0.79, 0.55], [0.61, 0.87],
		[0.51, 1.00], [0.33, 1.02], [0.23, 0.80], [0.16, 0.61], [0.015, 0.55]
	]
	var palette := [
		Color.html("#686253"), Color.html("#aaa28c"), Color.html("#cac1a6"),
		Color.html("#cec3a0"), Color.html("#e2d9b8"), Color.html("#aaa086"),
		Color.html("#726a5d"), Color.html("#4a5047"), Color.html("#343c37")
	]
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	var seed_val := 0.83

	for j in range(RINGS.size()):
		var radius: float = RINGS[j][0]
		var height: float = RINGS[j][1]
		var base_col: Color = palette[j]
		for k in range(SIDES):
			var angle := float(k) / float(SIDES) * TAU
			var plates := 0.5 + 0.5 * cos(angle * 6.0 + seed_val)
			var ripple := 0.5 + 0.5 * cos(angle * 18.0 + seed_val * 0.7)
			var r := radius * (1.0 + 0.115 * plates + 0.051 * ripple + 0.055 * sin(angle * 3.0 + 0.61 * seed_val))
			var h := height * (1.0 + 0.055 * sin(angle * 4.0 + seed_val) + 0.042 * cos(angle * 2.0 + seed_val * 0.45))
			verts.append(Vector3(cos(angle) * r + h * 0.14, h, sin(angle) * r + 0.06 * h))
			var shade := 0.63 + 0.27 * plates + 0.12 * ripple
			# Attenuate heavily for 26 m deep water absorption so shells read as calcified marine stone, not bright white
			cols.append(Color(base_col.r * shade * 0.26, base_col.g * shade * 0.36, base_col.b * shade * 0.36, 1.0))
			if j + 1 < RINGS.size():
				var a := j * SIDES + k
				var b := j * SIDES + ((k + 1) % SIDES)
				indices.append(a); indices.append(b); indices.append(a + SIDES)
				indices.append(b); indices.append(b + SIDES); indices.append(a + SIDES)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for idx in indices:
		st.set_color(cols[idx])
		st.add_vertex(verts[idx])
	st.generate_normals()
	return st.commit()


func _build_hull_barnacles() -> void:
	## Places ~136 clustered bluetime@72c124f6 acorn barnacles across interior port/starboard ribs,
	## deck beams, and exterior Point Reyes hull side planks in 1 MultiMeshInstance3D draw call.
	var shell_mesh := _build_acorn_barnacle_mesh()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.86
	mat.metallic = 0.0

	var rng := RandomNumberGenerator.new()
	rng.seed = 206919 # Same deterministic seed as bluetime wreck.ts!

	var xforms: Array[Transform3D] = []
	# A. Interior port hull strakes & ribs (strictly bounded within existing plank extent -> ZERO floating barnacles!)
	var port_bands := [
		[-1.85, 1.15, 0.30, 0.72],
		[-1.85, 0.65, 0.72, 1.12],
		[-1.85, 0.15, 1.12, 1.50],
		[-1.85, -0.30, 1.50, 1.88],
	]
	for bi in range(port_bands.size()):
		var bd: Array = port_bands[bi]
		for _cluster in range(3):
			var cx := rng.randf_range(float(bd[0]), float(bd[1]))
			var cy := rng.randf_range(float(bd[2]), float(bd[3]))
			for _j in range(6):
				var p := Vector3(clampf(cx + rng.randf_range(-0.14, 0.14), float(bd[0]), float(bd[1])), clampf(cy + rng.randf_range(-0.08, 0.08), float(bd[2]), float(bd[3])), 1.51)
				var sz := rng.randf_range(0.017, 0.034)
				var b := Basis(Vector3.RIGHT, -PI * 0.5).rotated(Vector3(0, 0, -1), rng.randf_range(0.0, TAU))
				b = b.scaled(Vector3(sz, sz * rng.randf_range(0.60, 0.95), sz))
				xforms.append(Transform3D(b, p))

	# B. Interior forward starboard strakes (strictly within X=[-1.95..-0.85], Y=[0.30..1.45])
	for _cluster in range(6):
		var cx := rng.randf_range(-1.90, -0.92)
		var cy := rng.randf_range(0.32, 1.38)
		for _j in range(5):
			var p := Vector3(clampf(cx + rng.randf_range(-0.14, 0.14), -1.96, -0.82), clampf(cy + rng.randf_range(-0.08, 0.08), 0.28, 1.44), -1.46)
			var sz := rng.randf_range(0.016, 0.032)
			var b := Basis(Vector3.RIGHT, PI * 0.5).rotated(Vector3(0, 0, 1), rng.randf_range(0.0, TAU))
			b = b.scaled(Vector3(sz, sz * rng.randf_range(0.60, 0.92), sz))
			xforms.append(Transform3D(b, p))

	# C. Underside of the 3 supported overhead deck beams ONLY (bx = -1.82, -1.00, -0.18)
	var b_xs := [-1.82, -1.00, -0.18]
	for bxi in range(b_xs.size()):
		var bx: float = b_xs[bxi]
		var z_lo := -0.95 if bxi < 2 else -0.35
		var z_hi := 1.15
		for _j in range(7):
			var p := Vector3(bx + rng.randf_range(-0.04, 0.04), 2.67, rng.randf_range(z_lo, z_hi))
			var sz := rng.randf_range(0.016, 0.030)
			var b := Basis(Vector3.RIGHT, PI).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
			b = b.scaled(Vector3(sz, sz * rng.randf_range(0.55, 0.90), sz))
			xforms.append(Transform3D(b, p))

	# D. Low broken starboard breach sill (strictly on top of sill beam X=[-0.05..1.85], Z=-1.42)
	for _k in range(14):
		var p := Vector3(rng.randf_range(-0.02, 1.82), 0.26, -1.42 + rng.randf_range(-0.03, 0.03))
		var sz := rng.randf_range(0.018, 0.033)
		var b := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(sz, sz * rng.randf_range(0.60, 0.95), sz))
		xforms.append(Transform3D(b, p))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = shell_mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	_barnacle_count = xforms.size()

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "WreckAcornBarnacles"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_group.add_child(mmi)


func _build_sheltering_marine_life() -> void:
	## Reuses local CC0-1.0 pencil_urchin_cc0.glb (4), sand_star_cc0.glb (2),
	## and pacific-herring.glb (6 small sheltering fish lazily circling beneath the broken beams).
	# 1. Pencil urchins in rib crevices
	var urchin_path := REEF_ROOT + "pencil_urchin_cc0.glb"
	if ResourceLoader.exists(urchin_path):
		var upack := ResourceLoader.load(urchin_path) as PackedScene
		var u_alb = load(REEF_ROOT + "urchin_albedo_cc0.webp")
		var umat := StandardMaterial3D.new()
		if u_alb != null:
			umat.albedo_texture = u_alb
		umat.albedo_color = Color(0.62, 0.72, 0.74)
		umat.roughness = 0.85
		var u_sites := [
			[Vector3(-1.72, 0.26, 1.32), Vector3(-0.35, 0.4, 0.1), 0.16],
			[Vector3(-0.70, 0.24, 1.34), Vector3(-0.28, 1.2, -0.1), 0.15],
			[Vector3(-1.35, 0.25, -1.28), Vector3(0.32, 2.1, 0.1), 0.15],
			[Vector3(1.26, 0.24, 1.32), Vector3(-0.30, 0.8, 0.0), 0.14],
		]
		for us in u_sites:
			if upack == null: break
			var inst := upack.instantiate() as Node3D
			inst.position = us[0]
			inst.rotation = us[1]
			inst.scale = Vector3.ONE * float(us[2])
			_apply_prop_override(inst, umat)
			_visual_group.add_child(inst)
			_marine_count += 1

	# 2. Sand stars on the sandy hold floor
	var star_path := REEF_ROOT + "sand_star_cc0.glb"
	if ResourceLoader.exists(star_path):
		var spack := ResourceLoader.load(star_path) as PackedScene
		var s_alb = load(REEF_ROOT + "star_albedo_cc0.webp")
		var smat := StandardMaterial3D.new()
		if s_alb != null:
			smat.albedo_texture = s_alb
		smat.albedo_color = Color(0.68, 0.78, 0.78)
		smat.roughness = 0.88
		var s_sites := [
			[Vector3(0.45, 0.18, -0.35), 0.55, 0.22],
			[Vector3(1.48, 0.17, 0.48), 2.10, 0.20],
		]
		for ss in s_sites:
			if spack == null: break
			var inst := spack.instantiate() as Node3D
			inst.position = ss[0]
			inst.rotation.y = float(ss[1])
			inst.scale = Vector3.ONE * float(ss[2])
			_apply_prop_override(inst, smat)
			_visual_group.add_child(inst)
			_marine_count += 1

	# 3. 6 quiet sheltering herring beneath the broken deck beams (authentic 24-30cm scale, deep-water muted silver)
	var fish_path := REEF_ROOT + "pacific-herring.glb"
	if ResourceLoader.exists(fish_path):
		var fpack := ResourceLoader.load(fish_path) as PackedScene
		var f_alb = load(REEF_ROOT + "herring-color.jpg")
		var fmat := StandardMaterial3D.new()
		if f_alb != null:
			fmat.albedo_texture = f_alb
		fmat.albedo_color = Color(0.28, 0.44, 0.48)
		fmat.roughness = 0.48
		fmat.metallic = 0.10
		for fi in range(6):
			if fpack == null: break
			var inst := fpack.instantiate() as Node3D
			var sc := 0.25 + float(fi % 3) * 0.035
			inst.scale = Vector3.ONE * sc
			_apply_prop_override(inst, fmat)
			_visual_group.add_child(inst)
			var base_local := Vector3(-0.30 + float(fi) * 0.22, 1.62 + float(fi % 3) * 0.20, 0.18 + (float(fi % 2) - 0.5) * 0.48)
			inst.position = base_local
			var hmesh := inst.find_child("PacificHerring", true, false) as MeshInstance3D
			if hmesh == null and inst is MeshInstance3D:
				hmesh = inst as MeshInstance3D
			if hmesh != null:
				hmesh.extra_cull_margin = 0.16
			var init_ph := float(fi) * 1.15
			var init_dir := Vector3(-sin(init_ph), 0.0, cos(init_ph * 1.35)).normalized()
			_fish_agents.append({
				"node": inst,
				"mesh_node": hmesh,
				"scale_val": sc,
				"base_local": base_local,
				"phase": init_ph,
				"route_t": init_ph,
				"stroke_phase": float(fi) * 1.93,
				"speed": 0.42 + float(fi % 3) * 0.08,
				"radius_x": 0.58 + float(fi % 2) * 0.22,
				"radius_z": 0.38 + float((fi + 1) % 2) * 0.18,
				"y_amp": 0.09,
				"dir": init_dir,
				"yaw_rate": 0.0,
				"bank": 0.0,
				"effort": 0.55,
			})
			_marine_count += 1


func _set_visuals_active(on: bool) -> void:
	active_visuals = on
	if _visual_group != null:
		_visual_group.visible = on
	if _fill_light != null:
		_fill_light.visible = on


func update_sun(solar: float, sun_dir: Vector3) -> void:
	_solar = solar
	_sun = sun_dir
	if _timber_mat != null:
		_timber_mat.set_shader_parameter("solar_weight", solar)
		_timber_mat.set_shader_parameter("sun_direction", sun_dir)
	if _shaft_mat != null:
		_shaft_mat.set_shader_parameter("solar_weight", solar)
	if _fill_light != null:
		_fill_light.light_energy = 0.38 * clampf(solar, 0.12, 1.0)


func set_paused(p: bool) -> void:
	paused = p


func stop_for_exit() -> void:
	_stopping = true
	_set_visuals_active(false)


func hold_to_world(local_p: Vector3) -> Vector3:
	return _hold_root.to_global(local_p) if _hold_root != null else (HOLD_ORIGIN + local_p)


func world_to_hold(world_p: Vector3) -> Vector3:
	return _hold_root.to_local(world_p) if _hold_root != null else (world_p - HOLD_ORIGIN)


func is_point_inside_hold(world_p: Vector3) -> bool:
	var lp := world_to_hold(world_p)
	return lp.x >= -2.15 and lp.x <= 2.05 and lp.z >= -1.48 and lp.z <= 1.52 and lp.y >= -0.10 and lp.y <= 2.75


func inspect_clue_if_near(cam_pos: Vector3) -> String:
	## Optional explicit E-key close-up inspection inside the aft hold (non-persistent).
	if not enabled or not active_visuals:
		return ""
	var clue_world := hold_to_world(CLUE_LOCAL)
	if cam_pos.distance_to(clue_world) <= 3.4:
		clue_observed = true
		return CLUE_TEXT
	return ""


func update(delta: float, player_pos: Vector3, cam_pos: Vector3, indoors: bool, water_mix: float) -> void:
	if _stopping or not enabled:
		return
	var dist := cam_pos.distance_to(HOLD_ORIGIN)
	var should_show := (not indoors) and (dist < (ACTIVE_RADIUS_OFF if active_visuals else ACTIVE_RADIUS))
	if should_show != active_visuals:
		_set_visuals_active(should_show)
	if not active_visuals:
		player_inside_hold = false
		return

	if paused:
		return

	_sim_time += minf(delta, 0.05)
	if _shaft_mat != null:
		_shaft_mat.set_shader_parameter("sim_time", _sim_time)

	# Sync solar optics if lighting changed
	if world_loader != null and world_loader.lighting != null:
		var l_env = world_loader.lighting
		var sol := 1.0
		if l_env.current_weather == "overcast":
			sol = 0.55
		elif l_env.current_weather == "rain_night":
			sol = 0.14
		if absf(sol - _solar) > 0.01:
			update_sun(sol, _sun)

	# Track whether player is inside the aft hold & trigger one-time quiet observation clue near chart chest
	var now_inside := is_point_inside_hold(cam_pos) or is_point_inside_hold(player_pos + Vector3(0.0, 0.66, 0.0))
	player_inside_hold = now_inside
	if now_inside:
		entered_hold_ever = true
		if not clue_observed and water_mix > 0.4:
			var clue_world := hold_to_world(CLUE_LOCAL)
			if cam_pos.distance_to(clue_world) <= 2.45:
				clue_observed = true
				clue_toast_pending = CLUE_TEXT

	# Gently animate the 6 sheltering fish beneath the broken deck beams
	var diver_local := world_to_hold(cam_pos)
	var dt := minf(delta, 0.05)
	for f in _fish_agents:
		var node: Node3D = f["node"]
		if not is_instance_valid(node):
			continue
		if not life_art_02_enabled:
			var ph: float = float(f["phase"]) + _sim_time * float(f["speed"])
			var base: Vector3 = f["base_local"]
			var tx: float = base.x + cos(ph) * float(f["radius_x"])
			var tz: float = base.z + sin(ph * 1.35) * float(f["radius_z"])
			var ty: float = base.y + sin(ph * 0.9) * float(f["y_amp"])
			var target := Vector3(tx, ty, tz)
			# Softly yield away from diver inside the hold
			var away := target - diver_local
			var d2 := away.length()
			if d2 < 1.35 and d2 > 0.01:
				target += (away / d2) * (1.35 - d2) * 0.55
				target.x = clampf(target.x, -1.75, 1.85)
				target.y = clampf(target.y, 0.85, 2.35)
				target.z = clampf(target.z, -1.15, 1.15)
			var prev := node.position
			node.position = prev.lerp(target, 1.0 - exp(-delta * 2.8))
			var vel := node.position - prev
			if vel.length_squared() > 0.000004:
				node.rotation.y = atan2(vel.x, vel.z)
			continue

		# LIFE-ART-02 (OP-13): Active propulsion, +X head alignment, turn banking & built-in blend-shape tail wave.
		var spd_param: float = float(f["speed"])
		var ph0: float = float(f["phase"])
		var cadence := 0.5 + 0.5 * sin(_sim_time * (1.15 + spd_param * 0.65) + ph0 * 2.31)
		var glide_mod := 0.78 + 0.44 * pow(cadence, 1.35)
		var ph: float = float(f["route_t"]) + dt * spd_param * glide_mod
		f["route_t"] = ph

		var base: Vector3 = f["base_local"]
		var rx: float = float(f["radius_x"])
		var rz: float = float(f["radius_z"])
		var ya: float = float(f["y_amp"])
		var tx: float = base.x + cos(ph) * rx
		var tz: float = base.z + sin(ph * 1.35) * rz
		var ty: float = base.y + sin(ph * 0.9) * ya
		var target := Vector3(tx, ty, tz)

		var yield_boost := 0.0
		var away := target - diver_local
		var d2 := away.length()
		if d2 < 1.35 and d2 > 0.01:
			var push_frac := (1.35 - d2) / 1.35
			target += (away / d2) * (1.35 - d2) * 0.55
			target.x = clampf(target.x, -1.65, 1.75)
			target.y = clampf(target.y, 1.05, 2.28)
			target.z = clampf(target.z, -1.02, 1.02)
			yield_boost = 0.35 * push_frac

		var prev := node.position
		var new_pos := prev.lerp(target, 1.0 - exp(-dt * 4.2))
		var vel := (new_pos - prev) / maxf(dt, 0.001)
		var spd := vel.length()

		var lane_tan := Vector3(-sin(ph) * rx, 0.9 * cos(ph * 0.9) * ya, 1.35 * cos(ph * 1.35) * rz)
		var desired_dir: Vector3 = vel.normalized() if spd > 0.04 else (lane_tan.normalized() if lane_tan.length_squared() > 1e-6 else Vector3.RIGHT)
		desired_dir.y = clampf(desired_dir.y, -0.36, 0.36)
		desired_dir = desired_dir.normalized()

		var cur_dir: Vector3 = f["dir"]
		var prev_yaw := atan2(-cur_dir.z, cur_dir.x)
		cur_dir = cur_dir.lerp(desired_dir, 1.0 - exp(-dt * 7.8)).normalized()
		f["dir"] = cur_dir
		var cur_yaw := atan2(-cur_dir.z, cur_dir.x)
		var raw_yaw_rate := wrapf(cur_yaw - prev_yaw, -PI, PI) / maxf(dt, 0.001)
		var yaw_rate := lerpf(float(f["yaw_rate"]), clampf(raw_yaw_rate, -2.5, 2.5), 1.0 - exp(-dt * 6.0))
		f["yaw_rate"] = yaw_rate
		var target_bank := clampf(-yaw_rate * 0.24, -0.28, 0.28)
		var bank := lerpf(float(f["bank"]), target_bank, 1.0 - exp(-dt * 6.0))
		f["bank"] = bank

		var target_effort := clampf(0.34 + 0.52 * cadence + absf(yaw_rate) * 0.22 + yield_boost, 0.30, 1.0)
		var effort := lerpf(float(f["effort"]), target_effort, 1.0 - exp(-dt * 5.5))
		f["effort"] = effort
		var beat_freq := clampf(9.2 + spd * 9.5 + absf(yaw_rate) * 2.4, 9.0, 16.5)
		var stroke_ph := fposmod(float(f["stroke_phase"]) + dt * beat_freq, TAU)
		f["stroke_phase"] = stroke_ph

		# Align pacific-herring.glb local +X (head) with cur_dir, +Y dorsal, +Z across.
		var across := cur_dir.cross(Vector3.UP)
		if across.length_squared() < 1e-6:
			across = Vector3.BACK
		else:
			across = across.normalized()
		var up_v := across.cross(cur_dir).normalized()
		var roll_ang := bank + 0.055 * effort * sin(stroke_ph)
		var b := Basis(cur_dir, up_v, across).rotated(cur_dir, roll_ang)
		var sc: float = float(f["scale_val"])
		node.transform = Transform3D(b.scaled_local(Vector3.ONE * sc), new_pos)

		var mi: MeshInstance3D = f["mesh_node"]
		if mi != null and is_instance_valid(mi) and mi.get_blend_shape_count() >= 2:
			var amp := 0.44 + 0.52 * effort
			mi.set_blend_shape_value(0, amp * cos(stroke_ph))
			mi.set_blend_shape_value(1, amp * sin(stroke_ph))
		_la02_fish_updates += 1


func consume_pending_toast() -> String:
	var msg := clue_toast_pending
	clue_toast_pending = ""
	return msg


func get_status() -> Dictionary:
	return {
		"enabled": enabled,
		"lifeArt02Enabled": life_art_02_enabled,
		"la02FishUpdates": _la02_fish_updates,
		"activeVisuals": active_visuals,
		"paused": paused,
		"playerInsideHold": player_inside_hold,
		"enteredHoldEver": entered_hold_ever,
		"clueObserved": clue_observed,
		"barnacleCount": _barnacle_count,
		"propCount": _prop_count,
		"marineCount": _marine_count,
		"holdOrigin": [HOLD_ORIGIN.x, HOLD_ORIGIN.y, HOLD_ORIGIN.z],
		"observationPointWorld": [
			snapped(hold_to_world(OBSERVATION_LOCAL).x, 0.01),
			snapped(hold_to_world(OBSERVATION_LOCAL).y, 0.01),
			snapped(hold_to_world(OBSERVATION_LOCAL).z, 0.01),
		],
		"sternEntryWorld": [
			snapped(hold_to_world(STERN_ENTRY_LOCAL).x, 0.01),
			snapped(hold_to_world(STERN_ENTRY_LOCAL).y, 0.01),
			snapped(hold_to_world(STERN_ENTRY_LOCAL).z, 0.01),
		],
		"starboardBreachWorld": [
			snapped(hold_to_world(STARBOARD_BREACH_LOCAL).x, 0.01),
			snapped(hold_to_world(STARBOARD_BREACH_LOCAL).y, 0.01),
			snapped(hold_to_world(STARBOARD_BREACH_LOCAL).z, 0.01),
		],
	}
