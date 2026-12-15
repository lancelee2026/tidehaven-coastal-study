extends Node3D
class_name SeaArtA02

## SEA-ART-A02 · Scene Entity Geometry, Natural Shoreline & Ecological Asset Quality Module.
## Opt-in strictly via `--sea-art-a02` (chained on `--sea-art-a01`).
## - ZERO impact when OFF; preserves A01 fallback, G28/G18 isolation, rain-night warm cozy cottage,
##   26 m deep wreck optics, and all home/town/berth/foraging layouts and traversal corridors.
## - Resolves SEA-ART-A01-ROCK-COLLIDER: every coastal boulder/outcrop with substantial physical volume
##   carries a simplified StaticBody3D collider while guaranteeing unobstructed footpaths, berth, and foraging.
## - Upgrades shallow-reef seagrass meadow, seamless 3D brain corals, graceful marine kelp,
##   and interlocking stratified limestone/plate-coral reef micro-colonies using CC0-1.0 Blender assets.

const COAST_PACK_PATH := "res://assets/town/coast_assets_a02_cc0.glb"
const REEF_PACK_PATH := "res://assets/reef/reef_assets_a02_cc0.glb"
const LA03_PACK_PATH := "res://assets/reef/reef_flora_coral_la03_cc0.glb"
const COAST_SCANS_PATH := "res://assets/town/g11a-coast-scans.glb"
const COAST_FLORA_SHADER_PATH := "res://shaders/coast_flora_a02.gdshader"
const BRAIN_CORAL_SHADER_PATH := "res://shaders/reef_brain_coral_a02.gdshader"
const FOLIAGE_SHADER_PATH := "res://shaders/reef_foliage.gdshader"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"
const TISSUE_PATH := "res://assets/reef/living-tissue-atlas.jpg"

var world_loader = null
var reef_water = null
var coast_stream = null
var reef_habitat = null
var sea_life = null
var sea_art_a01 = null
var lighting = null

var coast_root: Node3D = null
var reef_root: Node3D = null

var _coast_flora_mat: ShaderMaterial = null
var _brain_coral_mat: ShaderMaterial = null
var _plate_coral_mat: ShaderMaterial = null
var _seagrass_mat: ShaderMaterial = null
var _kelp_mat: ShaderMaterial = null
var _giant_kelp_mat: ShaderMaterial = null
var _reef_mats: Array[ShaderMaterial] = []

var _sg_mid_mesh: Mesh = null
var _kelp_mesh: Mesh = null
var _giant_kelp_mesh: Mesh = null

var _flora_ground_records: Array = [] # [{mmi, points: [[x, z, sc, yaw]]}]
var _rock_ground_records: Array = []  # [{mesh_node, collider_node, x, z, embed, radii}]
var _coast_grounded := false
var _la03_reef_grounded := false
var life_art_03_enabled := false
var life_art_03_flora_enabled := false
var life_art_03_coral_enabled := false
var _la03_brain_mmi: MultiMeshInstance3D = null
var _la03_brain_specs: Array = []
var _la03_plate_mmi: MultiMeshInstance3D = null
var _la03_plate_specs: Array = []
var _la03_sg_records: Array = [] # [{mmi, points, tier}]
var _la03_dropoff_kelp_mmi: MultiMeshInstance3D = null
var _la03_protected_sand: Array[Vector3] = []
var private_bay_art_enabled := false
var private_bay_shoulder_r01_applied := false

var _paused := false
var _stopping := false
var _last_weather := ""
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

var summary: Dictionary = {
	"coastRocksPlaced": 0,
	"coastRockColliders": 0,
	"coastCobbleClusters": 0,
	"coastDriftwood": 0,
	"coastFloraClusters": 0,
	"coastFloraGrounded": 0,
	"seagrassMeadowTufts": 0,
	"streamedTilesUpgraded": 0,
	"legacyEcologyReseated": 0,
	"legacyBanksReseated": 0,
	"brainCoralsUpgraded": 0,
	"plateCoralShelves": 0,
	"reefMicroLedges": 0,
	"reefRubbleCobbles": 0,
	"rockColliderProbes": [],
	"la03Enabled": false,
	"la03FloraEnabled": false,
	"la03CoralEnabled": false,
	"la03ReefGrounded": false,
	"la03GroundingQueries": 0,
	"la03SeagrassUnburied": 0,
	"la03BrainsGrounded": 0,
	"la03PlatesGrounded": 0,
	"la03DropoffKelpGrounded": 0,
}


func setup(p_world_loader) -> void:
	world_loader = p_world_loader
	if world_loader == null:
		return
	reef_water = world_loader.reef_water
	coast_stream = reef_water.g20_stream if reef_water != null else null
	reef_habitat = world_loader.reef_habitat
	sea_life = world_loader.sea_life
	sea_art_a01 = world_loader.sea_art_a01
	lighting = world_loader.lighting

	if coast_stream != null and is_instance_valid(coast_stream):
		_solar = float(coast_stream._solar)
		_sun = coast_stream._sun

	var coast_protos := _load_glb_meshes(COAST_PACK_PATH)
	var reef_protos := _load_glb_meshes(REEF_PACK_PATH)

	_clean_cottage_outdoors_blue_halo()
	private_bay_art_enabled = world_loader.g23_r01_enabled and not OS.get_cmdline_user_args().has("--no-env-art-01")
	_build_private_coast_a02(coast_protos)
	if private_bay_art_enabled:
		_apply_private_bay_junction_materials()
		if not OS.get_cmdline_user_args().has("--no-env-art-01-r01"):
			private_bay_shoulder_r01_applied = preload("res://scripts/private_bay_shoulder_r01.gd").apply(world_loader.town)
	_build_shallow_reef_a02(reef_protos)


func _apply_private_bay_junction_materials() -> void:
	var town: Node3D = world_loader.town
	if town == null:
		return
	var junction: Shader = preload("res://shaders/private_bay_junction.gdshader")
	for path in ["coast_walk", "coast_walk/GradedVerge", "saltwind_commute", "saltwind_commute/GradedVerge"]:
		var node := town.get_node_or_null(path) as MeshInstance3D
		if node == null:
			continue
		var original := node.material_override as ShaderMaterial
		var material := ShaderMaterial.new()
		material.shader = junction
		for setting in ["gravel_map", "gravel_normal", "verge_map", "rain_wetness", "shoulder", "a02_art_weight"]:
			material.set_shader_parameter(setting, original.get_shader_parameter(setting))
		node.material_override = material
		lighting.register_terrain_material(material)


# Replace a few existing instances near the porch. The A02 ground seating pass still owns height and tilt.
const PORCH_PLANT_LAYOUT := {
	"CoastMarramGrass_Tall": {
		Vector2(-2.2, 1.9): Vector3(-1.85, 1.62, 0.72),
		Vector2(-1.8, 2.7): Vector3(-1.61, 2.25, 0.89),
		Vector2(-1.1, 1.5): Vector3(-1.36, 1.4, 0.57),
	},
	"CoastFescue_Tuft": {
		Vector2(-2.5, 2.2): Vector3(-3.68, 2.26, 0.85),
		Vector2(-1.4, 1.7): Vector3(-3.18, 1.92, 0.64),
		Vector2(-1.5, 2.6): Vector3(-2.78, 2.52, 0.93),
	},
	"CoastSeaThrift": {
		Vector2(-0.4, 2.3): Vector3(-2.37, 2.24, 0.65),
	},
}


func _load_glb_meshes(path: String) -> Dictionary:
	var out: Dictionary = {}
	if not ResourceLoader.exists(path):
		push_warning("SEA-ART-A02 missing pack: " + path)
		return out
	var pack := ResourceLoader.load(path) as PackedScene
	if pack == null:
		return out
	var root_n := pack.instantiate()
	for child in root_n.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi != null and mi.mesh != null:
			out[str(mi.name)] = mi.mesh
	root_n.free()
	return out


func _clean_cottage_outdoors_blue_halo() -> void:
	## Eliminates the sky-blue mipmap alpha-fringe on cottage outdoors_a8.glb lavender & daisy cards
	## without altering cottage layout or porch flowers.
	if world_loader == null or world_loader.town == null:
		return
	var cottage_rec: Dictionary = world_loader.town.records.get("cottage", {})
	var cottage_node: Node3D = cottage_rec.get("node", null)
	if cottage_node == null or not is_instance_valid(cottage_node):
		return
	for target_name in ["A8_MM_lavender", "A8_MM_daisies"]:
		var mmi := cottage_node.find_child(target_name, true, false) as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null:
			continue
		var mesh_dup: Mesh = mmi.multimesh.mesh.duplicate(true)
		for si in mesh_dup.get_surface_count():
			var sm := mesh_dup.surface_get_material(si) as StandardMaterial3D
			if sm != null:
				var m2 := sm.duplicate() as StandardMaterial3D
				m2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m2.alpha_scissor_threshold = 0.78
				m2.cull_mode = BaseMaterial3D.CULL_DISABLED
				mesh_dup.surface_set_material(si, m2)
		mmi.multimesh.mesh = mesh_dup


func _sample_coast_y(wx: float, wz: float) -> float:
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return _sample_reef_y(wx, wz)


func _sample_reef_y(wx: float, wz: float) -> float:
	if coast_stream != null and is_instance_valid(coast_stream) and coast_stream.has_method("sample_world_height"):
		return float(coast_stream.sample_world_height(wx, wz))
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return -3.0


func _dist_to_coast_walk(px: float, pz: float) -> float:
	if world_loader == null or world_loader.town == null:
		return 999.0
	var p := Vector2(px, pz)
	var best := 999.0
	for road in world_loader.town.data.get("roads", []):
		if str(road.get("id", "")) != "coast_walk":
			continue
		var pts: Array = road.get("points", [])
		for i in range(1, pts.size()):
			var a := Vector2(float(pts[i - 1][0]), float(pts[i - 1][2]))
			var b := Vector2(float(pts[i][0]), float(pts[i][2]))
			var ab := b - a
			var lsq := ab.length_squared()
			var t := 0.0 if lsq < 1e-5 else clampf((p - a).dot(ab) / lsq, 0.0, 1.0)
			best = minf(best, p.distance_to(a + ab * t))
	return best


func _is_clear_for_rock(wx: float, wz: float, min_road_dist: float, keep_clear: Array[Vector2], foraging_pts: Array[Vector2]) -> bool:
	if _dist_to_coast_walk(wx, wz) < min_road_dist:
		return false
	var p := Vector2(wx, wz)
	for kc in keep_clear:
		if p.distance_to(kc) < 2.15:
			return false
	for fp in foraging_pts:
		if p.distance_to(fp) < 1.45:
			return false
	return true


func _add_rock_collider(parent: Node3D, rock_id: String, pos: Vector3, yaw: float, radii: Vector3) -> StaticBody3D:
	## Clean simplified collider matching visible coastal boulder volume (resolves SEA-ART-A01-ROCK-COLLIDER).
	var body := StaticBody3D.new()
	body.name = "A02RockCollider_" + rock_id
	body.collision_layer = 3
	body.collision_mask = 0
	body.set_meta("surface_type", "terrain")
	body.set_meta("a02_rock_collider", true)
	body.set_meta("rock_id", rock_id)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(maxf(0.35, radii.x * 1.66), maxf(0.35, radii.y * 1.54), maxf(0.35, radii.z * 1.66))
	cs.shape = box
	body.add_child(cs)
	body.transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0.0, radii.y * 0.25, 0.0))
	parent.add_child(body)
	summary["coastRockColliders"] = int(summary["coastRockColliders"]) + 1
	(summary["rockColliderProbes"] as Array).append({"id": rock_id, "pos": [pos.x, pos.y, pos.z], "halfExtents": [box.size.x * 0.5, box.size.y * 0.5, box.size.z * 0.5]})
	return body


func _build_private_coast_a02(protos: Dictionary) -> void:
	## A02-1 Private Cove:
	## - Replaces A01 visual-only boulders & blue-base lavender/daisy cards with stratified limestone outcrops,
	##   scanned boulders WITH simplified colliders, cobble aprons, driftwood, and lush 3D coastal vegetation
	##   raycast-seated directly onto the smoothed GradedVerge hillside and cove bluffs!
	coast_root = Node3D.new()
	coast_root.name = "A02PrivateCoastEntities"
	add_child(coast_root)

	# Hide A01's visual-only coast props individually so A01.update() never re-enables them!
	if sea_art_a01 != null and is_instance_valid(sea_art_a01) and sea_art_a01.coast_dressing_root != null:
		for c in sea_art_a01.coast_dressing_root.get_children():
			if c is Node3D:
				(c as Node3D).visible = false

	var keep_clear: Array[Vector2] = [
		Vector2(-3.2, 4.0),   # cottage front steps
		Vector2(-1.0, 5.2),   # yard stepping path
		Vector2(0.0, 7.0),    # beach access footpath
		Vector2(4.0, 9.5),    # open central sandy beach entry
		Vector2(7.0, 6.5),    # open cove swash entry
		Vector2(10.5, 2.5),   # foraging / swim approach
		Vector2(0.4, 9.8),    # shoreline camera vantage
	]
	if world_loader.town != null and world_loader.town.boat != null:
		var bp: Vector3 = world_loader.town.boat.berth
		keep_clear.append(Vector2(bp.x, bp.z))

	var foraging_pts: Array[Vector2] = []
	if world_loader.get("shore_foraging") != null and is_instance_valid(world_loader.shore_foraging):
		for child in world_loader.shore_foraging.get_children():
			if child is Node3D:
				foraging_pts.append(Vector2(child.global_position.x, child.global_position.z))

	var rock_dry_mat := StandardMaterial3D.new()
	rock_dry_mat.albedo_texture = load("res://assets/town/coast_land_rocks_01.jpg")
	rock_dry_mat.albedo_color = Color(0.95, 0.92, 0.86)
	rock_dry_mat.normal_enabled = true
	rock_dry_mat.normal_texture = load("res://assets/town/coast_land_rocks_01-n.jpg")
	rock_dry_mat.normal_scale = 0.82
	rock_dry_mat.roughness = 0.90
	rock_dry_mat.uv1_triplanar = true
	rock_dry_mat.uv1_world_triplanar = true
	rock_dry_mat.uv1_scale = Vector3(0.38, 0.38, 0.38)

	var rock_wet_mat := rock_dry_mat.duplicate() as StandardMaterial3D
	rock_wet_mat.albedo_color = Color(0.68, 0.68, 0.65)
	rock_wet_mat.roughness = 0.54

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_texture = load("res://assets/town/floor-c.webp")
	wood_mat.albedo_color = Color(0.76, 0.72, 0.64)
	wood_mat.normal_enabled = true
	wood_mat.normal_texture = load("res://assets/town/floor-n.webp")
	wood_mat.normal_scale = 0.55
	wood_mat.roughness = 0.88
	wood_mat.uv1_scale = Vector3(1.5, 1.5, 1.0)

	var scan_boulder: Mesh = null
	if ResourceLoader.exists(COAST_SCANS_PATH):
		var scans_root: Node3D = world_loader.library.load_monolithic_world_glb(COAST_SCANS_PATH, [])
		if scans_root != null:
			for sc in scans_root.find_children("*", "MeshInstance3D", true, false):
				var mi := sc as MeshInstance3D
				if mi != null and mi.mesh != null and "boulder" in mi.name.to_lower():
					scan_boulder = mi.mesh
					break
			scans_root.free()

	var outcrop_a: Mesh = protos.get("CoastLimestone_OutcropA", null)
	var outcrop_b: Mesh = protos.get("CoastLimestone_OutcropB", null)
	var cobble_mesh: Mesh = protos.get("CoastCobble_Cluster", null)
	var drift_mesh: Mesh = protos.get("CoastDriftwood_Log", null)

	# 1. Stratified coastal limestone outcrops & substantial boulders WITH simplified colliders!
	# Format: [id, kind("A"|"B"|"scan"), wx, wz, sx, sy, sz, yaw, embed, wet, raycast_seat]
	var major_rocks := [
		# Hillside retaining outcrops embedded visibly right into the smoothed berm slope (Shot 01, 02 & 04!)
		["berm_anchor_n1", "B", 3.9, 2.2, 0.82, 0.72, 0.74, 0.42, 0.24, false, true],
		["berm_anchor_n2", "A", 4.9, 0.9, 0.68, 0.58, 0.62, 1.85, 0.20, false, true],
		["berm_anchor_n3", "scan", 5.8, -0.4, 0.44, 0.30, 0.40, 2.70, 0.14, false, true],
		["berm_anchor_mid", "A", 2.9, 4.9, 0.62, 0.48, 0.54, 0.95, 0.18, false, true],
		["berm_slope_toe", "B", 1.8, 5.9, 0.68, 0.52, 0.58, 2.40, 0.20, false, true],
		# North cove headland stratified outcrop group (visible in Shot 04 midground & Shot 02!)
		["north_head_main", "B", 11.4, -4.1, 1.12, 1.02, 0.98, 0.35, 0.28, true, false],
		["north_head_step", "A", 12.6, -4.8, 0.86, 0.78, 0.80, 1.92, 0.24, true, false],
		["north_head_toe", "scan", 10.4, -3.1, 0.48, 0.32, 0.44, 3.10, 0.14, true, false],
		["north_bluff_ledge", "B", 7.6, -3.5, 0.98, 0.84, 0.88, 0.75, 0.24, false, true],
		["north_bluff_cap", "A", 6.5, -2.5, 0.72, 0.62, 0.64, 2.20, 0.20, false, true],
		# South cove natural bank framing outcrops (visible right margin of Shot 01 & Shot 04!)
		["south_cove_main", "B", 5.8, 13.8, 1.04, 0.88, 0.92, 2.15, 0.26, false, false],
		["south_cove_side", "A", 6.9, 14.6, 0.74, 0.64, 0.68, 0.65, 0.20, true, false],
		["south_cove_toe", "scan", 4.7, 14.8, 0.46, 0.30, 0.42, 3.80, 0.14, false, false],
		["south_shore_boulder", "A", 7.8, 12.9, 0.58, 0.46, 0.52, 1.40, 0.16, true, false],
	]

	var rocks_placed := 0
	for spec in major_rocks:
		var rid := str(spec[0])
		var kind := str(spec[1])
		var wx := float(spec[2])
		var wz := float(spec[3])
		var sx := float(spec[4]); var sy := float(spec[5]); var sz := float(spec[6])
		var yaw := float(spec[7])
		var embed := float(spec[8])
		var is_wet := bool(spec[9])
		var do_ray := bool(spec[10])

		if not _is_clear_for_rock(wx, wz, 1.58, keep_clear, foraging_pts):
			continue
		var m: Mesh = null
		if kind == "A": m = outcrop_a
		elif kind == "B": m = outcrop_b
		else: m = scan_boulder
		if m == null:
			continue

		var wy := _sample_coast_y(wx, wz) - embed
		var mi := MeshInstance3D.new()
		mi.name = "A02CoastRock_" + rid
		mi.mesh = m
		mi.material_override = rock_wet_mat if (is_wet or wy < 0.35) else rock_dry_mat
		if private_bay_art_enabled and rid == "south_cove_side":
			var tidal_material := ShaderMaterial.new()
			tidal_material.shader = preload("res://shaders/private_bay_tide_rock.gdshader")
			tidal_material.set_shader_parameter("stone_color", rock_dry_mat.albedo_texture)
			tidal_material.set_shader_parameter("stone_normal", rock_dry_mat.normal_texture)
			mi.material_override = tidal_material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(sx, sy, sz)), Vector3(wx, wy, wz))
		coast_root.add_child(mi)
		rocks_placed += 1

		var aabb_sz := m.get_aabb().size
		var world_radii := Vector3(aabb_sz.x * sx * 0.5, aabb_sz.y * sy * 0.5, aabb_sz.z * sz * 0.5)
		var cbody: StaticBody3D = null
		if maxf(world_radii.x, maxf(world_radii.y, world_radii.z)) >= 0.32:
			cbody = _add_rock_collider(coast_root, rid, Vector3(wx, wy, wz), yaw, world_radii)
		if do_ray:
			_rock_ground_records.append({
				"mesh_node": mi,
				"collider_node": cbody,
				"x": wx,
				"z": wz,
				"embed": embed,
				"radii": world_radii,
			})

	summary["coastRocksPlaced"] = rocks_placed

	# 2. Sea-rounded tidal cobble clusters (low walkable shore transitions, non-blocking!)
	if cobble_mesh != null:
		var cobble_specs := [
			[8.6, 1.7, 1.15, 0.5], [9.4, 0.9, 0.85, 2.2], [8.8, -1.5, 1.25, 3.7],
			[9.8, -2.3, 0.95, 1.1], [10.8, -2.6, 1.10, 4.4], [8.1, 11.4, 1.15, 0.8],
			[8.9, 10.7, 0.88, 2.9], [6.4, 12.6, 1.05, 5.1], [4.2, 2.4, 0.92, 1.6],
			[5.3, 0.2, 0.88, 3.2], [7.2, -2.1, 1.08, 4.9],
		]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cobble_mesh
		mm.instance_count = cobble_specs.size()
		for i in cobble_specs.size():
			var c: Array = cobble_specs[i]
			var cx := float(c[0]); var cz := float(c[1]); var sc := float(c[2]); var yaw := float(c[3])
			var cy := _sample_coast_y(cx, cz) - 0.04
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3(sc, sc * 0.82, sc)), Vector3(cx, cy, cz)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "A02TidalCobbleClusters"
		mmi.multimesh = mm
		mmi.material_override = rock_wet_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		coast_root.add_child(mmi)
		summary["coastCobbleClusters"] = cobble_specs.size()

	# 3. Sun-bleached coastal driftwood resting along the upper wrack line
	if drift_mesh != null:
		var drift_specs := [
			[6.2, -0.9, 0.82, 0.52],
			[5.6, 12.4, 0.76, 2.48],
		]
		var d_cnt := 0
		for i in drift_specs.size():
			var ds: Array = drift_specs[i]
			var dx := float(ds[0]); var dz := float(ds[1]); var sc := float(ds[2]); var yaw := float(ds[3])
			if not _is_clear_for_rock(dx, dz, 1.8, keep_clear, foraging_pts):
				continue
			var dy := _sample_coast_y(dx, dz) - 0.04
			var mi := MeshInstance3D.new()
			mi.name = "A02Driftwood_%d" % i
			mi.mesh = drift_mesh
			mi.material_override = wood_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * sc), Vector3(dx, dy, dz))
			coast_root.add_child(mi)
			d_cnt += 1
		summary["coastDriftwood"] = d_cnt

	# 4. Natural 3D coastal vegetation colonies — RAYCAST-SEATED ON TOP OF GradedVerge & hillside!
	var flora_shader := load(COAST_FLORA_SHADER_PATH) as Shader
	if flora_shader != null:
		_coast_flora_mat = ShaderMaterial.new()
		_coast_flora_mat.shader = flora_shader
		_coast_flora_mat.set_shader_parameter("wind_strength", 0.048)
		_coast_flora_mat.set_shader_parameter("roughness_base", 0.78)
		if lighting != null and lighting.has_method("register_terrain_material"):
			lighting.register_terrain_material(_coast_flora_mat)

	var flora_total := 0
	var flora_batches := [
		# Tall coastal marram / dune grass clothing the smoothed berm slope, porch verge & Shot 04 left mound!
		["A02CoastMarramGrass", "CoastMarramGrass_Tall", [
			# Seaward outer berm slope (directly framed in Shot 01, Shot 02 & Shot 04 left bluff!)
			[-0.8, 5.2, 1.08], [0.0, 5.4, 1.14], [0.8, 5.6, 1.18], [1.6, 5.5, 1.12],
			[2.3, 5.1, 1.22], [2.9, 4.5, 1.16], [3.5, 3.8, 1.20], [4.0, 3.0, 1.12],
			[4.4, 2.2, 1.18], [4.9, 1.4, 1.10], [5.3, 0.5, 1.14], [5.8, -0.5, 1.08],
			# Upper seaward shoulder crown (organic irregular clusters with open sea-view breathing gaps!)
			[0.2, 4.8, 0.86], [0.7, 4.6, 1.08], [1.9, 4.0, 0.92], [2.3, 3.6, 1.14],
			[3.5, 2.0, 0.88], [3.9, 1.4, 1.06], [4.6, -0.2, 0.94],
			# Mid-slope natural grass clumps clothing Shot 04 bare left hillside!
			[1.2, 6.2, 1.14], [2.0, 6.0, 1.18], [2.7, 5.6, 1.12], [3.4, 4.9, 1.16],
			[4.1, 4.1, 1.10], [4.7, 3.2, 1.14], [5.2, 2.3, 1.06], [5.7, 1.3, 1.08],
			# Landward cottage lawn-side berm shoulder (left side of Shot 01 & 02!)
			[-1.8, 2.7, 0.94], [-0.8, 2.4, 1.02], [0.2, 1.9, 1.06], [1.0, 1.1, 1.08],
			[1.6, 0.1, 1.04], [2.0, -1.0, 1.10], [2.3, -2.2, 1.06],
			[-2.2, 1.9, 0.98], [-1.1, 1.5, 1.04], [-0.1, 0.9, 1.08], [0.7, 0.0, 1.02],
			# North coastal headland bluff & rock crevices
			[6.2, -1.4, 1.16], [6.8, -2.2, 1.12], [7.4, -3.0, 1.20], [8.1, -3.8, 1.12],
			[8.8, -4.4, 1.06], [7.0, -4.1, 1.14], [6.0, -3.2, 1.08], [5.2, -2.4, 1.04],
			# South cove upper bluff above high-tide line
			[1.2, 11.4, 1.14], [2.0, 11.9, 1.06], [2.8, 12.5, 1.16], [3.7, 13.1, 1.10],
			[4.5, 13.7, 1.18], [5.3, 14.2, 1.08], [0.3, 12.3, 1.08], [-0.6, 11.8, 0.98],
		]],
		# Soft low coastal fescue tussocks filling gaps between marram grass & softening shoulder bands
		["A02CoastFescueTufts", "CoastFescue_Tuft", [
			[-1.2, 5.0, 1.16], [-0.4, 5.1, 1.12], [0.4, 5.2, 1.20], [1.2, 5.1, 1.14],
			[1.9, 4.7, 1.18], [2.6, 4.1, 1.12], [3.2, 3.4, 1.16], [3.8, 2.6, 1.10],
			[4.3, 1.7, 1.14], [4.8, 0.8, 1.08], [5.3, -0.2, 1.12], [5.7, -1.1, 1.06],
			[0.7, 6.0, 1.14], [1.6, 6.1, 1.18], [2.5, 5.7, 1.12], [3.2, 5.1, 1.16],
			[3.9, 4.4, 1.10], [4.5, 3.6, 1.14], [5.0, 2.7, 1.08],
			[-1.5, 2.6, 1.06], [-0.5, 2.2, 1.12], [0.5, 1.6, 1.14], [1.3, 0.7, 1.10],
			[1.8, -0.4, 1.14], [2.2, -1.5, 1.08], [-2.5, 2.2, 1.04], [-1.4, 1.7, 1.10],
			[6.5, -1.8, 1.12], [7.2, -2.6, 1.08], [7.9, -3.4, 1.14], [8.5, -4.1, 1.04],
			[0.8, 11.6, 1.12], [1.6, 12.1, 1.08], [2.4, 12.7, 1.14], [3.3, 13.3, 1.10],
			[4.1, 13.9, 1.14], [5.0, 14.4, 1.06], [0.0, 12.6, 1.08],
		]],
		# Woody Mediterranean rosemary/sage coastal scrub anchoring berm corners, Shot 04 slope & bluffs!
		["A02CoastRosemaryScrub", "CoastRosemaryScrub", [
			[0.6, 5.5, 0.96], [2.2, 5.1, 1.02], [3.4, 3.9, 0.98], [4.4, 2.4, 1.04],
			[5.3, 0.7, 0.94], [1.5, 6.2, 0.92], [3.0, 5.2, 0.96],
			[-0.9, 2.1, 0.90], [0.8, 1.2, 0.96], [1.9, -0.7, 0.94],
			[6.6, -2.1, 1.00], [7.8, -3.6, 0.94], [2.7, 12.6, 0.96], [4.6, 13.9, 0.90],
		]],
		# Coastal sea thrift (subtle dusty-rose & cream wildflower tussocks, ZERO blue bases!)
		["A02CoastSeaThrift", "CoastSeaThrift", [
			[-0.2, 4.9, 1.10], [1.1, 5.2, 1.06], [2.5, 4.4, 1.12], [3.7, 3.1, 1.06],
			[4.6, 1.5, 1.08], [1.8, 5.8, 1.04], [3.3, 4.7, 1.08],
			[-0.4, 2.3, 1.02], [1.1, 1.0, 1.06], [6.3, -1.6, 1.06], [7.5, -3.2, 1.10],
			[1.8, 11.8, 1.08], [3.5, 13.0, 1.04],
		]],
	]

	for fb in flora_batches:
		var node_name := str(fb[0])
		var mesh_key := str(fb[1])
		var pts: Array = fb[2]
		var fmesh: Mesh = protos.get(mesh_key, null)
		if fmesh == null:
			continue
		var valid: Array = []
		var layout: Dictionary = PORCH_PLANT_LAYOUT.get(mesh_key, {}) if private_bay_art_enabled else {}
		for p in pts:
			var planted := Vector3(p[0], p[1], p[2])
			var position: Vector3 = layout.get(Vector2(planted.x, planted.y), planted)
			var fx := position.x
			var fz := position.y
			var fsc := position.z
			# Keep strictly off the gravel walking strip of coast_walk (halfWidth=0.95m -> keep >= 1.05m clear!)
			if _dist_to_coast_walk(fx, fz) < 1.04:
				continue
			var fy := _sample_coast_y(fx, fz)
			# Allow points on GradedVerge shoulders (which rise above underlying terrain!) as long as xz is dry bank
			if fy < 0.35 and _dist_to_coast_walk(fx, fz) > 3.6:
				continue
			var yaw := fposmod(planted.x * 1.93 + planted.y * 2.71 + float(valid.size()) * 1.13, TAU)
			valid.append([fx, fy, fz, fsc, yaw])
		if valid.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = fmesh
		mm.instance_count = valid.size()
		for i in valid.size():
			var v: Array = valid[i]
			var sc := float(v[3])
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(v[4])).scaled_local(Vector3(sc, sc, sc)), Vector3(float(v[0]), float(v[1]) - 0.025, float(v[2]))))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = node_name
		mmi.multimesh = mm
		if _coast_flora_mat != null:
			mmi.material_override = _coast_flora_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if mesh_key == "CoastRosemaryScrub" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		coast_root.add_child(mmi)
		_flora_ground_records.append({"mmi": mmi, "points": valid})
		flora_total += valid.size()

	summary["coastFloraClusters"] = flora_total


func _ground_coast_entities() -> void:
	## Raycasts coastal flora & berm-slope rocks strictly onto ground/GradedVerge (collision_mask = 2,
	## excluding roofs/walls/canopies on layer 1!) starting from y = 4.2 m so every tuft and retaining
	## outcrop seats flush onto the visible smoothed hillside with ZERO sky-floating hits!
	if _coast_grounded or not is_inside_tree() or get_world_3d() == null:
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return

	var exclude_rids: Array[RID] = []
	if coast_root != null:
		for c in coast_root.get_children():
			if c is StaticBody3D:
				exclude_rids.append((c as StaticBody3D).get_rid())

	var grounded_cnt := 0
	for rec in _flora_ground_records:
		var mmi: MultiMeshInstance3D = rec["mmi"]
		var pts: Array = rec["points"]
		var mm := mmi.multimesh
		for i in pts.size():
			var v: Array = pts[i]
			var fx := float(v[0]); var base_y := float(v[1]); var fz := float(v[2]); var sc := float(v[3]); var yaw := float(v[4])
			# collision_mask = 2 hits ONLY walkable terrain/GradedVerge/floor (never layer-1 walls/roofs/trees!)
			var ray_top := minf(4.2, base_y + 2.6)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(fx, ray_top, fz), Vector3(fx, -1.5, fz), 2)
			ray.collide_with_areas = false
			ray.exclude = exclude_rids
			var hit := space.intersect_ray(ray)
			var fy := base_y
			var tilt := Basis(Vector3.UP, yaw)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = hit["normal"].normalized()
				# Sanity-guard height within [0.62, base_y + 2.2] so flora never lands on beach sand or roofs!
				if hp.y >= 0.62 and hp.y <= base_y + 2.2 and hn.y > 0.35:
					fy = hp.y
					var up_dir := hn.lerp(Vector3.UP, 0.72).normalized()
					var q := _quat_from_up_to(up_dir) * Quaternion(Vector3.UP, yaw)
					tilt = Basis(q)
					grounded_cnt += 1
				else:
					mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(fx, -50.0, fz)))
					continue
			elif fy < 0.62:
				mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3(fx, -50.0, fz)))
				continue
			mm.set_instance_transform(i, Transform3D(tilt.scaled_local(Vector3(sc, sc, sc)), Vector3(fx, fy - 0.035, fz)))

	# Also raycast-seat berm retaining outcrops & update their simplified colliders cleanly!
	for rrec in _rock_ground_records:
		var mi: MeshInstance3D = rrec["mesh_node"]
		var cbody: StaticBody3D = rrec["collider_node"]
		var rx := float(rrec["x"]); var rz := float(rrec["z"]); var emb := float(rrec["embed"])
		var radii: Vector3 = rrec["radii"]
		var base_y := _sample_coast_y(rx, rz)
		var ray_top := minf(4.2, base_y + 2.6)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(rx, ray_top, rz), Vector3(rx, -1.5, rz), 2)
		ray.collide_with_areas = false
		ray.exclude = exclude_rids
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			if hp.y >= base_y - 0.5 and hp.y <= base_y + 2.2:
				var new_y := hp.y - emb
				mi.position.y = new_y
				if cbody != null and is_instance_valid(cbody):
					cbody.position.y = new_y + radii.y * 0.25

	summary["coastFloraGrounded"] = grounded_cnt
	_coast_grounded = true


static func _quat_from_up_to(target_n: Vector3) -> Quaternion:
	var n := target_n.normalized()
	var d := Vector3.UP.dot(n)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		return Quaternion(Vector3.RIGHT, PI)
	return Quaternion(Vector3.UP.cross(n).normalized(), acos(clampf(d, -1.0, 1.0)))


func _upgrade_streamed_tile_flora(tile_node: Node3D) -> void:
	if tile_node == null or not is_instance_valid(tile_node):
		return
	var near := tile_node.get_node_or_null("Near")
	if near == null:
		return
	var upgraded := false
	for child in near.get_children():
		if child is MultiMeshInstance3D:
			var mmi := child as MultiMeshInstance3D
			var sm := mmi.material_override as ShaderMaterial
			if sm != null and sm.shader != null and "reef_foliage" in str(sm.shader.resource_path):
				var is_broad := bool(sm.get_shader_parameter("broad_frond"))
				if is_broad and _kelp_mesh != null and _kelp_mat != null:
					mmi.multimesh.mesh = _kelp_mesh
					mmi.material_override = _kelp_mat
					upgraded = true
				elif not is_broad and _sg_mid_mesh != null and _seagrass_mat != null:
					mmi.multimesh.mesh = _sg_mid_mesh
					mmi.material_override = _seagrass_mat
					upgraded = true
	# Also hide legacy G21 flat-ribbon seagrass blades in shallow reef zone so A02's 3-tier meadow shines cleanly!
	var g21 := near.get_node_or_null("G21Life")
	if g21 != null:
		for gchild in g21.get_children():
			if "seagrass" in str(gchild.name).to_lower() and gchild is Node3D:
				(gchild as Node3D).visible = false
				upgraded = true
	if upgraded:
		summary["streamedTilesUpgraded"] = int(summary["streamedTilesUpgraded"]) + 1


func _on_stream_tile_mounted(_id: Vector2i, node: Node3D) -> void:
	_upgrade_streamed_tile_flora(node)


func _build_shallow_reef_a02(protos: Dictionary) -> void:
	## A02-2 Shallow Reef Representative Habitat:
	## - Replaces legacy floating corn-stalk kelp & stiff seagrass across reef_water.ecology, G26, and G20/G21 tiles.
	## - Grounds floating legacy ReefBank_11/12 overhangs onto authoritative G20 drop-off seabed (corner-min check!).
	## - Replaces patchwork UV-atlas MassiveCorals with seamless sculpted 3D BrainCoral domes + labyrinthine shader.
	## - Builds a cohesive 3-tier representative botanical seagrass meadow (CoreTall/MidCluster/EdgeShoots).
	## - Grounds reef terraces with interlocking stratified limestone micro-ledges, plate coral shelves & rubble fans.
	reef_root = Node3D.new()
	reef_root.name = "A02ShallowReefHabitat"
	add_child(reef_root)

	var wl := float(reef_water.waterline()) if reef_water != null else 0.034
	var focus_tex := load(FOCUS_ATLAS_PATH) as Texture2D
	var tissue_tex := load(TISSUE_PATH) as Texture2D

	var sg_core: Mesh = protos.get("Seagrass_CoreTall", null)
	var sg_mid: Mesh = protos.get("Seagrass_MidCluster", null)
	var sg_edge: Mesh = protos.get("Seagrass_EdgeShoots", null)
	var kelp_mesh: Mesh = protos.get("Kelp_OceanFrond", null)
	var giant_kelp_mesh: Mesh = kelp_mesh
	var brain_a: Mesh = protos.get("BrainCoral_DomeA", null)
	var brain_b: Mesh = protos.get("BrainCoral_DomeB", null)
	var plate_mesh: Mesh = protos.get("PlateCoral_Shelf", null)
	var ledge_mesh: Mesh = protos.get("ReefStratified_Ledge", null)

	var la03_flora_on: bool = life_art_03_enabled and life_art_03_flora_enabled
	var la03_coral_on: bool = life_art_03_enabled and life_art_03_coral_enabled
	summary["la03Enabled"] = life_art_03_enabled
	summary["la03FloraEnabled"] = la03_flora_on
	summary["la03CoralEnabled"] = la03_coral_on
	if life_art_03_enabled:
		var la03_protos := _load_glb_meshes(LA03_PACK_PATH)
		if la03_flora_on:
			sg_core = la03_protos.get("LA03_Seagrass_Core", sg_core)
			sg_mid = la03_protos.get("LA03_Seagrass_Mid", sg_mid)
			sg_edge = la03_protos.get("LA03_Seagrass_Edge", sg_edge)
			kelp_mesh = la03_protos.get("LA03_Kelp_Laminaria", kelp_mesh)
			giant_kelp_mesh = la03_protos.get("LA03_Kelp_GiantDropoff", kelp_mesh)
		if la03_coral_on:
			brain_a = la03_protos.get("LA03_BrainCoral_DomeA", brain_a)
			brain_b = la03_protos.get("LA03_BrainCoral_DomeB", brain_b)
			plate_mesh = la03_protos.get("LA03_PlateCoral_Shelf", plate_mesh)

	_sg_mid_mesh = sg_mid
	_kelp_mesh = kelp_mesh
	_giant_kelp_mesh = giant_kelp_mesh

	var foliage_shader := load(FOLIAGE_SHADER_PATH) as Shader
	if foliage_shader != null:
		_seagrass_mat = ShaderMaterial.new()
		_seagrass_mat.shader = foliage_shader
		_seagrass_mat.set_shader_parameter("focus_atlas", focus_tex)
		_seagrass_mat.set_shader_parameter("tissue", tissue_tex)
		_seagrass_mat.set_shader_parameter("blade_height", 0.72)
		_seagrass_mat.set_shader_parameter("broad_frond", false)
		_seagrass_mat.set_shader_parameter("a01_art_weight", 1.0)
		_seagrass_mat.set_shader_parameter("a02_meadow_mode", 1.0)
		_seagrass_mat.set_shader_parameter("la03_flora_mode", 1.0 if la03_flora_on else 0.0)
		_seagrass_mat.set_shader_parameter("waterline", wl)
		_seagrass_mat.set_shader_parameter("solar_weight", _solar)
		_seagrass_mat.set_shader_parameter("sun_direction", _sun)
		_reef_mats.append(_seagrass_mat)

		_kelp_mat = ShaderMaterial.new()
		_kelp_mat.shader = foliage_shader
		_kelp_mat.set_shader_parameter("focus_atlas", focus_tex)
		_kelp_mat.set_shader_parameter("tissue", tissue_tex)
		_kelp_mat.set_shader_parameter("blade_height", 1.55 if la03_flora_on else 1.85)
		_kelp_mat.set_shader_parameter("broad_frond", true)
		_kelp_mat.set_shader_parameter("a01_art_weight", 1.0)
		_kelp_mat.set_shader_parameter("a02_meadow_mode", 1.0)
		_kelp_mat.set_shader_parameter("la03_flora_mode", 1.0 if la03_flora_on else 0.0)
		_kelp_mat.set_shader_parameter("waterline", wl)
		_kelp_mat.set_shader_parameter("solar_weight", _solar)
		_kelp_mat.set_shader_parameter("sun_direction", _sun)
		_reef_mats.append(_kelp_mat)

		if la03_flora_on:
			_giant_kelp_mat = _kelp_mat.duplicate() as ShaderMaterial
			_giant_kelp_mat.set_shader_parameter("blade_height", 4.75)
			_reef_mats.append(_giant_kelp_mat)
		else:
			_giant_kelp_mat = _kelp_mat

	var brain_shader := load(BRAIN_CORAL_SHADER_PATH) as Shader
	if brain_shader != null:
		_brain_coral_mat = ShaderMaterial.new()
		_brain_coral_mat.shader = brain_shader
		_brain_coral_mat.set_shader_parameter("focus_atlas", focus_tex)
		_brain_coral_mat.set_shader_parameter("plate_mode", false)
		_brain_coral_mat.set_shader_parameter("la03_coral_mode", 1.0 if la03_coral_on else 0.0)
		_brain_coral_mat.set_shader_parameter("waterline", wl)
		_brain_coral_mat.set_shader_parameter("a01_art_weight", 1.0)
		_brain_coral_mat.set_shader_parameter("solar_weight", _solar)
		_brain_coral_mat.set_shader_parameter("sun_direction", _sun)
		_reef_mats.append(_brain_coral_mat)

		_plate_coral_mat = ShaderMaterial.new()
		_plate_coral_mat.shader = brain_shader
		_plate_coral_mat.set_shader_parameter("focus_atlas", focus_tex)
		_plate_coral_mat.set_shader_parameter("plate_mode", true)
		_plate_coral_mat.set_shader_parameter("la03_coral_mode", 1.0 if la03_coral_on else 0.0)
		_plate_coral_mat.set_shader_parameter("roughness_val", 0.80)
		_plate_coral_mat.set_shader_parameter("waterline", wl)
		_plate_coral_mat.set_shader_parameter("a01_art_weight", 1.0)
		_plate_coral_mat.set_shader_parameter("solar_weight", _solar)
		_plate_coral_mat.set_shader_parameter("sun_direction", _sun)
		_reef_mats.append(_plate_coral_mat)

	# 1. Fix & upgrade legacy reef_water.ecology nodes (re-seat using exact bed height so ZERO floaters exist!)
	var legacy_reseated := 0
	var brains_upgraded := 0
	if reef_water != null and is_instance_valid(reef_water) and reef_water.ecology != null:
		for child in reef_water.ecology.get_children():
			var mi := child as MeshInstance3D
			if mi == null or mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			var surf: Material = mi.mesh.surface_get_material(0)
			var profile := str(surf.resource_name) if surf != null else ""
			var pos := mi.global_position
			var bed_y := _sample_reef_y(pos.x, pos.z)
			if profile == "seagrass" and sg_mid != null:
				# Hide legacy sparse seagrass right inside our curated A02 shallow reef meadow (x in 27..52, z in 0..20)
				if pos.x >= 27.0 and pos.x <= 52.0 and pos.z >= 0.0 and pos.z <= 20.0:
					mi.visible = false
				else:
					mi.mesh = sg_mid
					mi.material_override = _seagrass_mat
					mi.global_position.y = bed_y - 0.07
					mi.scale = Vector3.ONE * clampf(mi.scale.x, 0.78, 1.08)
				legacy_reseated += 1
			elif profile == "kelp" and kelp_mesh != null:
				mi.mesh = kelp_mesh
				mi.material_override = _kelp_mat
				mi.global_position.y = bed_y - 0.14
				var max_h := maxf(0.45, wl - 0.55 - bed_y)
				var sc_y := clampf(mi.scale.y * 0.72, 0.35, max_h / 1.85)
				mi.scale = Vector3(clampf(mi.scale.x * 0.82, 0.55, 1.02), sc_y, clampf(mi.scale.z * 0.82, 0.55, 1.02))
				legacy_reseated += 1
			elif profile == "massive" and brain_a != null and _brain_coral_mat != null:
				mi.mesh = brain_a
				mi.material_override = _brain_coral_mat
				if pos.y > bed_y + 0.35:
					mi.global_position.y = bed_y - 0.08
				brains_upgraded += 1
	summary["legacyEcologyReseated"] = legacy_reseated

	# 2. Keep legacy ReefBank_* colliders intact so G26 corals seated on top of them never float!
	summary["legacyBanksReseated"] = 0

	# 3. Upgrade G20 streamed tile prototypes + existing/future Near tiles so ZERO flat-ribbon remnants appear!
	if coast_stream != null and is_instance_valid(coast_stream):
		if sg_mid != null and _seagrass_mat != null and coast_stream.grasses.has("seagrass"):
			coast_stream.grasses["seagrass"] = [sg_mid, _seagrass_mat]
		if kelp_mesh != null and _kelp_mat != null and coast_stream.grasses.has("kelp"):
			coast_stream.grasses["kelp"] = [kelp_mesh, _kelp_mat]
		for tile_node in coast_stream.active.values():
			if tile_node is Node3D:
				_upgrade_streamed_tile_flora(tile_node)
		if not coast_stream.tile_mounted.is_connected(_on_stream_tile_mounted):
			coast_stream.tile_mounted.connect(_on_stream_tile_mounted)

	# 4. Upgrade G26 MassiveCorals (seamless sculpted BrainCoral_DomeA + 3D labyrinthine shader) & DropoffKelp!
	if reef_habitat != null and is_instance_valid(reef_habitat):
		if reef_habitat._massive_mmi != null and is_instance_valid(reef_habitat._massive_mmi) and brain_a != null and _brain_coral_mat != null:
			reef_habitat._massive_mmi.multimesh.mesh = brain_a
			reef_habitat._massive_mmi.material_override = _brain_coral_mat
			brains_upgraded += reef_habitat._massive_mmi.multimesh.instance_count
		if reef_habitat.flora_root != null:
			var old_sg: Node3D = reef_habitat.flora_root.find_child("SeagrassBorders", false, false) as Node3D
			if old_sg != null:
				old_sg.visible = false
			var old_a01_sg: Node3D = reef_habitat.flora_root.find_child("A01SeagrassEdgeClusters", false, false) as Node3D
			if old_a01_sg != null:
				old_a01_sg.visible = false
			var old_kelp := reef_habitat.flora_root.find_child("DropoffKelp", false, false) as MultiMeshInstance3D
			if old_kelp != null and old_kelp.multimesh != null and giant_kelp_mesh != null and _giant_kelp_mat != null:
				old_kelp.multimesh.mesh = giant_kelp_mesh
				old_kelp.material_override = _giant_kelp_mat
				if la03_flora_on:
					old_kelp.custom_aabb = AABB(Vector3(46.0, -14.0, -2.0), Vector3(14.0, 15.0, 26.0))
					_la03_dropoff_kelp_mmi = old_kelp
				# Sink holdfasts slightly deeper (-0.16 m) on the steep drop-off slope so zero holdfasts float!
				for ki in old_kelp.multimesh.instance_count:
					var xf := old_kelp.multimesh.get_instance_transform(ki)
					var ky := _sample_reef_y(xf.origin.x, xf.origin.z) - 0.16
					xf.origin.y = ky
					if la03_flora_on:
						var max_y_sc: float = clampf((wl - 1.35 - ky) / 4.75, 0.45, 1.05)
						var xz_sc: float = clampf(xf.basis.x.length(), 0.72, 1.05)
						var rot_b: Basis = xf.basis.orthonormalized()
						xf.basis = rot_b.scaled_local(Vector3(xz_sc, max_y_sc, xz_sc))
					old_kelp.multimesh.set_instance_transform(ki, xf)

	# Hide A01 uniform rubble cobbles individually so A01.update() never re-enables them!
	if sea_art_a01 != null and is_instance_valid(sea_art_a01) and sea_art_a01.reef_dressing_root != null:
		for c in sea_art_a01.reef_dressing_root.get_children():
			if c is Node3D:
				(c as Node3D).visible = false

	# 5. Hero & Companion sculpted BrainCoral_DomeB heads enriching North Coral Terrace & Drop-Off Rim
	if brain_b != null and _brain_coral_mat != null:
		var extra_brains := [
			# North Coral Terrace sunlit foreground shelf (directly visible in Shot 06!)
			[37.55, 3.85, 1.05, 0.5, Color(1.06, 0.94, 0.80, 1.0)],
			[38.55, 3.25, 0.84, 2.2, Color(0.94, 0.98, 0.84, 1.0)],
			[36.30, 3.70, 0.86, 1.4, Color(1.04, 0.92, 0.78, 1.0)],
			# East Octopus Shelter & Drop-Off Rim colonies
			[45.10, 6.20, 0.86, 1.1, Color(1.06, 0.90, 0.78, 1.0)],
			[49.30, 11.40, 0.98, 3.4, Color(1.00, 0.94, 0.80, 1.0)],
			[50.10, 10.30, 0.84, 5.1, Color(0.92, 0.96, 0.86, 1.0)],
			[48.75, 10.65, 0.88, 1.8, Color(1.04, 0.92, 0.78, 1.0)],
			[44.40, 15.60, 0.82, 0.7, Color(1.02, 0.92, 0.80, 1.0)],
		]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = brain_b
		mm.instance_count = extra_brains.size()
		for i in extra_brains.size():
			var eb: Array = extra_brains[i]
			var bx := float(eb[0]); var bz := float(eb[1]); var sc := float(eb[2]); var yaw := float(eb[3])
			var by := _sample_reef_y(bx, bz) - 0.06
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * sc), Vector3(bx, by, bz)))
			mm.set_instance_custom_data(i, eb[4])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "A02BrainCoralBoulders"
		mmi.multimesh = mm
		mmi.material_override = _brain_coral_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if la03_coral_on:
			mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(36.0, 12.0, 30.0))
			_la03_brain_mmi = mmi
			_la03_brain_specs = extra_brains
		reef_root.add_child(mmi)
		brains_upgraded += extra_brains.size()
	summary["brainCoralsUpgraded"] = brains_upgraded

	# 6. Tiered Encrusting Plate Coral Shelves (Montipora / Turbinaria) hugging reef terrace flanks
	if plate_mesh != null and _plate_coral_mat != null:
		var plate_specs := [
			[34.6, 5.1, 0.95, 0.6, Color(1.05, 0.88, 0.82, 1.0)],
			[37.9, 3.6, 1.10, 1.9, Color(0.98, 0.92, 0.80, 1.0)],
			[39.1, 2.9, 0.94, 3.4, Color(1.08, 0.86, 0.78, 1.0)],
			[46.3, 6.7, 1.04, 0.3, Color(0.98, 0.90, 0.82, 1.0)],
			[49.6, 11.7, 1.18, 2.5, Color(1.06, 0.88, 0.76, 1.0)],
			[50.6, 10.6, 1.02, 4.1, Color(0.94, 0.94, 0.84, 1.0)],
			[48.9, 10.1, 0.96, 0.9, Color(1.04, 0.86, 0.78, 1.0)],
			[50.0, 6.2, 1.06, 1.2, Color(1.02, 0.86, 0.80, 1.0)],
			[44.7, 16.8, 0.96, 5.2, Color(1.00, 0.90, 0.80, 1.0)],
			[49.3, 17.4, 1.08, 2.8, Color(0.96, 0.88, 0.84, 1.0)],
		]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = plate_mesh
		mm.instance_count = plate_specs.size()
		for i in plate_specs.size():
			var ps: Array = plate_specs[i]
			var px := float(ps[0]); var pz := float(ps[1]); var sc := float(ps[2]); var yaw := float(ps[3])
			var py := _sample_reef_y(px, pz) + 0.02
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * sc), Vector3(px, py, pz)))
			mm.set_instance_custom_data(i, ps[4])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "A02PlateCoralShelves"
		mmi.multimesh = mm
		mmi.material_override = _plate_coral_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if la03_coral_on:
			mmi.custom_aabb = AABB(Vector3(24.0, -10.0, -4.0), Vector3(36.0, 12.0, 30.0))
			_la03_plate_mmi = mmi
			_la03_plate_specs = plate_specs
		reef_root.add_child(mmi)
		summary["plateCoralShelves"] = plate_specs.size()

	# 7. Stratified Marine Limestone Micro-Ledges grounding reef boulders & creating organic crevices
	if ledge_mesh != null and coast_stream != null and coast_stream.stone_mat != null:
		var ledge_specs := [
			[34.2, 5.4, 0.95, 0.65, 0.82, 0.4],
			[37.4, 3.8, 1.12, 0.72, 0.90, 1.7],
			[39.6, 2.8, 0.88, 0.58, 0.74, 2.9],
			[45.6, 8.2, 1.05, 0.68, 0.88, 0.8],
			[49.2, 11.4, 1.24, 0.78, 0.98, 2.1],
			[50.6, 12.6, 0.98, 0.66, 0.84, 4.3],
			[50.2, 6.6, 1.08, 0.72, 0.88, 1.1],
			[43.8, 16.0, 1.02, 0.66, 0.84, 3.5],
			[30.5, 6.9, 0.92, 0.58, 0.76, 0.9],
			[31.4, 16.8, 0.98, 0.62, 0.80, 2.4],
		]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ledge_mesh
		mm.instance_count = ledge_specs.size()
		for i in ledge_specs.size():
			var ls: Array = ledge_specs[i]
			var lx := float(ls[0]); var lz := float(ls[1])
			var ly := _sample_reef_y(lx, lz) - 0.14
			var basis := Basis(Vector3.UP, float(ls[5])).scaled_local(Vector3(float(ls[2]), float(ls[3]), float(ls[4])))
			mm.set_instance_transform(i, Transform3D(basis, Vector3(lx, ly, lz)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "A02ReefStratifiedLedges"
		mmi.multimesh = mm
		mmi.material_override = coast_stream.stone_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		reef_root.add_child(mmi)
		summary["reefMicroLedges"] = ledge_specs.size()

	# 8. Representative 3-Tier Coastal Seagrass Meadow (dense organic clumps tapering cleanly into open sand channel!)
	var protected_sand: Array[Vector3] = [
		Vector3(33.4, 13.6, 2.0), # eel_colony_west_pocket
		Vector3(41.2, 4.4, 1.8),  # eel_colony_mid_channel
		Vector3(47.4, 13.4, 2.0), # eel_colony_south_flat
		Vector3(40.2, 10.4, 2.2), # central foraging conch clearing
	]
	_la03_protected_sand = protected_sand
	var core_pts: Array = []
	var mid_pts: Array = []
	var edge_pts: Array = []

	var meadow_patches := [
		# West-North primary representative meadow (directly framed left & midground in Shot 05!)
		[38.6, 6.2, 2.7, 1.7, 15, 16, 12, 101],
		# Right-flank sunlit meadow bank framing the open sandy foraging lane in Shot 05!
		[41.6, 8.2, 2.1, 1.4, 10, 12, 10, 155],
		# Entry west shoulder meadow apron
		[30.2, 7.6, 2.2, 1.6, 9, 12, 10, 202],
		# North terrace toe fringe
		[36.5, 5.2, 2.0, 1.2, 8, 10, 8, 303],
		# East terrace seagrass border
		[45.2, 9.4, 2.3, 1.8, 11, 13, 10, 404],
		# South-West reef skirt meadow
		[36.4, 15.6, 2.6, 1.6, 10, 12, 10, 505],
		# South-East coral garden meadow
		[44.8, 14.6, 2.2, 1.5, 9, 11, 9, 606],
	]

	for mp in meadow_patches:
		var cx := float(mp[0]); var cz := float(mp[1])
		var rx := float(mp[2]); var rz := float(mp[3])
		var rng := RandomNumberGenerator.new()
		rng.seed = int(mp[7])

		for tier in 3:
			var cnt := int(mp[4 + tier])
			var r_min := 0.0 if tier == 0 else (0.48 if tier == 1 else 0.78)
			var r_max := 0.62 if tier == 0 else (0.94 if tier == 1 else 1.26)
			for _k in cnt:
				var a := rng.randf_range(0.0, TAU)
				var rr := lerpf(r_min, r_max, sqrt(rng.randf()))
				var sx := cx + cos(a) * rx * rr
				var sz := cz + sin(a) * rz * rr
				var ok := true
				for ps in protected_sand:
					if Vector2(sx, sz).distance_to(Vector2(ps.x, ps.y)) < ps.z:
						ok = false
						break
				if not ok:
					continue
				var sy := _sample_reef_y(sx, sz)
				if sy > -0.65:
					continue
				var sc := rng.randf_range(0.84, 1.14) if tier == 0 else (rng.randf_range(0.80, 1.08) if tier == 1 else rng.randf_range(0.72, 1.02))
				var yaw := rng.randf_range(0.0, TAU)
				# Sink -0.068 m so basal rhizome sheath grounds seamlessly into reef sand!
				var rec := [sx, sy - 0.068, sz, sc, yaw]
				if tier == 0: core_pts.append(rec)
				elif tier == 1: mid_pts.append(rec)
				else: edge_pts.append(rec)

	var sg_total := 0
	var sg_tiers := [
		["A02SeagrassCore", sg_core, core_pts],
		["A02SeagrassMid", sg_mid, mid_pts],
		["A02SeagrassEdge", sg_edge, edge_pts],
	]
	for st in sg_tiers:
		var m_mesh: Mesh = st[1]
		var pts: Array = st[2]
		if m_mesh == null or pts.is_empty() or _seagrass_mat == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m_mesh
		mm.instance_count = pts.size()
		for i in pts.size():
			var p: Array = pts[i]
			var sc := float(p[3])
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(p[4])).scaled_local(Vector3(sc, sc, sc)), Vector3(float(p[0]), float(p[1]), float(p[2]))))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = str(st[0])
		mmi.multimesh = mm
		mmi.material_override = _seagrass_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if la03_flora_on:
			mmi.custom_aabb = AABB(Vector3(24.0, -8.0, -2.0), Vector3(32.0, 9.0, 26.0))
			_la03_sg_records.append({"mmi": mmi, "points": pts, "name": str(st[0])})
		reef_root.add_child(mmi)
		sg_total += pts.size()
	summary["seagrassMeadowTufts"] = sg_total

	# 9. Natural Multi-Scale Calcareous Reef Rubble Fans (tightly nested around rock toes!)
	if coast_stream != null and not coast_stream.rock_profiles.is_empty() and coast_stream.stone_mat != null:
		var cobble_m: Mesh = coast_stream.rock_profiles[0]
		var rubble_centers := [
			[34.4, 4.9, 5], [37.8, 3.2, 6], [45.6, 7.6, 6], [49.9, 11.4, 7],
			[50.4, 6.2, 6], [44.2, 16.2, 6], [49.8, 17.2, 6], [30.4, 6.5, 4],
		]
		var r_rng := RandomNumberGenerator.new()
		r_rng.seed = 202699
		var r_xfs: Array[Transform3D] = []
		for rc in rubble_centers:
			var rx := float(rc[0]); var rz := float(rc[1]); var n := int(rc[2])
			for _k in n:
				var a := r_rng.randf_range(0.0, TAU)
				var d := r_rng.randf_range(0.55, 1.85)
				var px := rx + cos(a) * d
				var pz := rz + sin(a) * d
				var sx := r_rng.randf_range(0.14, 0.34)
				var sy := sx * r_rng.randf_range(0.36, 0.54)
				var sz := sx * r_rng.randf_range(0.75, 1.15)
				var py := _sample_reef_y(px, pz) + sy * 0.14
				r_xfs.append(Transform3D(Basis(Vector3.UP, r_rng.randf_range(0.0, TAU)).scaled_local(Vector3(sx, sy, sz)), Vector3(px, py, pz)))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = cobble_m
		mm.instance_count = r_xfs.size()
		for i in r_xfs.size():
			mm.set_instance_transform(i, r_xfs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "A02ReefRubbleFans"
		mmi.multimesh = mm
		mmi.material_override = coast_stream.stone_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		reef_root.add_child(mmi)
		summary["reefRubbleCobbles"] = r_xfs.size()


func set_paused(is_paused: bool) -> void:
	_paused = is_paused
	if _coast_flora_mat != null:
		_coast_flora_mat.set_shader_parameter("pause_weight", 1.0 if _paused else 0.0)


func stop_for_exit() -> void:
	_stopping = true
	visible = false


func _is_clear_of_protected_sand(px: float, pz: float) -> bool:
	var p := Vector2(px, pz)
	for ps: Vector3 in _la03_protected_sand:
		if p.distance_to(Vector2(ps.x, ps.y)) < ps.z:
			return false
	return true


func _ground_reef_la03() -> void:
	## One-time startup grounding for LIFE-ART-03 reef flora & corals (ZERO per-frame physics queries).
	## Un-buries A02 brain/plate corals, dropoff kelp, and rock-buried seagrass tufts while preserving
	## exact instance counts, zones, foraging clearings, and MultiMesh batching.
	if _la03_reef_grounded or not life_art_03_enabled or not is_inside_tree() or get_world_3d() == null:
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return
	var wl: float = float(reef_water.waterline()) if reef_water != null else 0.034
	var queries := 0

	# 1. Ground A02BrainCoralBoulders (8) onto actual reef rock/bed surfaces
	if _la03_brain_mmi != null and is_instance_valid(_la03_brain_mmi) and _la03_brain_mmi.multimesh != null:
		var mm := _la03_brain_mmi.multimesh
		var b_cnt := 0
		for i in _la03_brain_specs.size():
			var eb: Array = _la03_brain_specs[i]
			var bx: float = float(eb[0])
			var bz: float = float(eb[1])
			var sc: float = float(eb[2])
			var yaw: float = float(eb[3])
			var ray := PhysicsRayQueryParameters3D.create(Vector3(bx, wl + 0.05, bz), Vector3(bx, -20.0, bz), 1 | 2)
			ray.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(ray)
			queries += 1
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var hn: Vector3 = hit["normal"].normalized()
				if hp.y <= wl - 0.72 and hn.y > 0.25:
					var up_dir: Vector3 = hn.lerp(Vector3.UP, 0.58).normalized()
					var b: Basis = Basis(_quat_from_up_to(up_dir) * Quaternion(Vector3.UP, yaw))
					var sc_v := Vector3(sc, sc * (0.94 + 0.12 * fposmod(float(i) * 0.37, 1.0)), sc)
					mm.set_instance_transform(i, Transform3D(b.scaled_local(sc_v), Vector3(bx, hp.y - 0.08, bz)))
					b_cnt += 1
		summary["la03BrainsGrounded"] = b_cnt

	# 2. Ground A02PlateCoralShelves (10) onto actual reef rock flanks & separate idx 1 from BrainCoralBoulders[0]
	if _la03_plate_mmi != null and is_instance_valid(_la03_plate_mmi) and _la03_plate_mmi.multimesh != null:
		var mm := _la03_plate_mmi.multimesh
		var p_cnt := 0
		for i in _la03_plate_specs.size():
			var ps: Array = _la03_plate_specs[i]
			var px: float = float(ps[0])
			var pz: float = float(ps[1])
			var sc: float = float(ps[2])
			var yaw: float = float(ps[3])
			# De-overlap PlateCoralShelves[1] (was 0.42 m from BrainCoralBoulders[0], stabbing straight through it)
			var candidates: Array[Vector2] = [Vector2(px, pz)]
			if i == 1:
				candidates = [Vector2(36.85, 4.15), Vector2(38.85, 3.75), Vector2(37.95, 3.35)]
			for cand: Vector2 in candidates:
				var ray := PhysicsRayQueryParameters3D.create(Vector3(cand.x, wl + 0.05, cand.y), Vector3(cand.x, -20.0, cand.y), 1 | 2)
				ray.collide_with_areas = false
				var hit: Dictionary = space.intersect_ray(ray)
				queries += 1
				if not hit.is_empty():
					var hp: Vector3 = hit["position"]
					var hn: Vector3 = hit["normal"].normalized()
					if hp.y <= wl - 0.68 and hn.y > 0.05:
						var up_dir: Vector3 = hn.lerp(Vector3.UP, 0.56).normalized()
						var b: Basis = Basis(_quat_from_up_to(up_dir) * Quaternion(Vector3.UP, yaw))
						mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3.ONE * sc), Vector3(cand.x, hp.y - 0.045, cand.y)))
						p_cnt += 1
						break
		summary["la03PlatesGrounded"] = p_cnt

	# 3. Ground G26 DropoffKelp (9) onto actual drop-off rock/seabed surface & enforce safe waterline clearance (>= 1.45 m)
	if _la03_dropoff_kelp_mmi != null and is_instance_valid(_la03_dropoff_kelp_mmi) and _la03_dropoff_kelp_mmi.multimesh != null:
		var mm := _la03_dropoff_kelp_mmi.multimesh
		var k_cnt := 0
		for ki in mm.instance_count:
			var xf: Transform3D = mm.get_instance_transform(ki)
			var kx: float = xf.origin.x
			var kz: float = xf.origin.z
			var ray := PhysicsRayQueryParameters3D.create(Vector3(kx, wl + 0.05, kz), Vector3(kx, -25.0, kz), 1 | 2)
			ray.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(ray)
			queries += 1
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				var new_y: float = hp.y - 0.14
				var max_y_sc: float = clampf((wl - 1.52 - new_y) / 4.55, 0.24, 1.02)
				var xz_sc: float = clampf(xf.basis.x.length(), 0.72, 1.05)
				var rot_b: Basis = xf.basis.orthonormalized()
				mm.set_instance_transform(ki, Transform3D(rot_b.scaled_local(Vector3(xz_sc, max_y_sc, xz_sc)), Vector3(kx, new_y, kz)))
				k_cnt += 1
		summary["la03DropoffKelpGrounded"] = k_cnt

	# 4. Un-bury rock-occluded seagrass meadow tufts (keep exact 206 count & 4 protected sand clearings!)
	var sg_unburied := 0
	var offsets: Array[Vector2] = [
		Vector2(0.0, 0.85), Vector2(0.0, -0.85), Vector2(0.85, 0.0), Vector2(-0.85, 0.0),
		Vector2(0.80, 0.80), Vector2(-0.80, 0.80), Vector2(0.80, -0.80), Vector2(-0.80, -0.80),
		Vector2(0.0, 1.45), Vector2(1.45, 0.0), Vector2(-1.45, 0.0), Vector2(0.0, -1.45),
	]
	for rec: Dictionary in _la03_sg_records:
		var mmi: MultiMeshInstance3D = rec["mmi"]
		var pts: Array = rec["points"]
		if mmi == null or not is_instance_valid(mmi) or mmi.multimesh == null:
			continue
		var mm := mmi.multimesh
		for i in pts.size():
			var p: Array = pts[i]
			var sx: float = float(p[0])
			var sz: float = float(p[2])
			var sc: float = float(p[3])
			var yaw: float = float(p[4])
			var bed_y: float = _sample_reef_y(sx, sz)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(sx, wl + 0.05, sz), Vector3(sx, -20.0, sz), 1 | 2)
			ray.collide_with_areas = false
			var hit: Dictionary = space.intersect_ray(ray)
			queries += 1
			var fx: float = sx
			var fz: float = sz
			var fy: float = bed_y - 0.045
			var hn: Vector3 = Vector3.UP
			var occluded: bool = (not hit.is_empty()) and (float(hit["position"].y) > bed_y + 0.22)
			if not occluded and not hit.is_empty():
				fy = float(hit["position"].y) - 0.045
				hn = hit["normal"].normalized()
			elif occluded:
				var found := false
				for off: Vector2 in offsets:
					var cx: float = sx + off.x
					var cz: float = sz + off.y
					if not _is_clear_of_protected_sand(cx, cz):
						continue
					var cbed: float = _sample_reef_y(cx, cz)
					if cbed > -0.65:
						continue
					var cray := PhysicsRayQueryParameters3D.create(Vector3(cx, wl + 0.05, cz), Vector3(cx, -20.0, cz), 1 | 2)
					cray.collide_with_areas = false
					var chit: Dictionary = space.intersect_ray(cray)
					queries += 1
					if chit.is_empty() or float(chit["position"].y) <= cbed + 0.20:
						fx = cx
						fz = cz
						fy = (float(chit["position"].y) if not chit.is_empty() else cbed) - 0.045
						hn = chit["normal"].normalized() if not chit.is_empty() else Vector3.UP
						found = true
						sg_unburied += 1
						break
				if not found and not hit.is_empty():
					# Keep instance count strictly conserved; seat gently at rock surface if no sand pocket within 1.45 m
					var r_y: float = float(hit["position"].y)
					if r_y <= wl - 0.70:
						fy = r_y - 0.05
						hn = hit["normal"].normalized()
			var up_dir: Vector3 = hn.lerp(Vector3.UP, 0.72).normalized()
			var b: Basis = Basis(_quat_from_up_to(up_dir) * Quaternion(Vector3.UP, yaw))
			var v_xz: float = sc * (0.94 + 0.14 * fposmod(float(i) * 0.43, 1.0))
			var v_y: float = sc * (0.90 + 0.22 * fposmod(float(i) * 0.67, 1.0))
			mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(v_xz, v_y, v_xz)), Vector3(fx, fy, fz)))
	summary["la03SeagrassUnburied"] = sg_unburied
	summary["la03GroundingQueries"] = queries
	summary["la03ReefGrounded"] = true
	_la03_reef_grounded = true


func update(_delta: float, _player_pos: Vector3, camera_pos: Vector3, weather: String, indoors: bool, water_mix: float) -> void:
	if _stopping or _paused:
		return

	if not _coast_grounded and Engine.get_physics_frames() >= 3:
		_ground_coast_entities()
	if not _la03_reef_grounded and life_art_03_enabled and Engine.get_physics_frames() >= 3:
		_ground_reef_la03()

	if coast_stream != null and is_instance_valid(coast_stream):
		var cs_solar := float(coast_stream._solar)
		var cs_sun: Vector3 = coast_stream._sun
		if absf(cs_solar - _solar) > 0.002 or cs_sun.distance_squared_to(_sun) > 1e-4:
			_solar = cs_solar
			_sun = cs_sun
			for m in _reef_mats:
				if is_instance_valid(m):
					m.set_shader_parameter("solar_weight", _solar)
					m.set_shader_parameter("sun_direction", _sun)

	if weather != _last_weather:
		_last_weather = weather
		var uw_w := 1.0 if weather != "night" else 0.0
		for m in _reef_mats:
			if is_instance_valid(m):
				m.set_shader_parameter("a01_art_weight", uw_w)

	var dist_cove := Vector2(camera_pos.x - 6.0, camera_pos.z - 4.0).length()
	if coast_root != null:
		coast_root.visible = (not indoors or dist_cove < 30.0) and dist_cove < 105.0

	var dist_reef := Vector2(camera_pos.x - 42.5, camera_pos.z - 10.5).length()
	if reef_root != null:
		reef_root.visible = (not indoors) and (water_mix > 0.05 or camera_pos.y < 1.2) and dist_reef < 95.0
