extends Node3D
class_name SeaArtA03

## SEA-ART-A03 · Marine Motion, Coastal Spatial Audio, Wreck Weathering & Boat Waterline Production Module.
## Opt-in strictly via `--sea-art-a03` (chained on `--sea-art-a02`).
## - ZERO impact when OFF; preserves A02 fallback, A01 deep-wreck 26 m optics, G18 isolation,
##   rain-night warm cozy cottage, home/town layout, wreck breach clearance (>=2.5 m), and dinghy
##   steering/berth/32-item cargo/dry_hull cutout contracts.
## - Slice A (OUT-05 + G24-COAST-LIFE-AV):
##   * Bounded nearshore cellular surf, asymmetric swash run-up/backwash, rock-contact foam collars,
##     single-draw-call wave-synced rock sea-spray wisps, underwater Snell TIR opacity fix.
##   * Spatial coastal audio mix removing OceanSurf3D/CoastNearshoreSwell3D overlap, enriching
##     daytime soothing surf vs outdoor rain-night storm power vs cozy warm indoor cottage shelter,
##     plus smoother gull flight banking/glide cadence.
## - Slice B (G28-WRECK-INTERIOR-AV + G22-HULL-WATER-EDGE + G27-DIVE-EXPERIENCE-AV):
##   * Curved Blender CC0 weathered oak hull ribs, jagged broken strakes, cambered beams, seabed silt
##     drifts & sculpted helm wheel replacing straight-plank box walls inside Point Reyes aft hold.
##   * Deep-water reef_optics shader on all barnacles & interior props (zero chalk-white glowing dots!).
##   * World-space wet waterline band + marine algae patina + bow stem trim on moored clinker dinghy,
##     coupled with localized hull meniscus lap-foam collar in coastal_ocean.gdshader.
##   * Slimmer translucent G27 dive mask perimeter & softer crystalline bubble highlights.

const WreckExploration := preload("res://scripts/wreck_exploration_g34a.gd")
const WRECK_PACK_PATH := "res://assets/reef/wreck_assets_a03_cc0.glb"
const SPRAY_SHADER_PATH := "res://shaders/surf_spray_a03.gdshader"
const S2B_SPLASH_SHADER_PATH := "res://shaders/rock_splash_s2b.gdshader"
const WRECK_PROP_SHADER_PATH := "res://shaders/wreck_barnacle_prop_a03.gdshader"
const BOAT_HULL_SHADER_PATH := "res://shaders/boat_hull_a03.gdshader"
const FOCUS_ATLAS_PATH := "res://assets/reef/wave-focus.webp"
const WOOD_NORMAL_PATH := "res://assets/town/floor-n.webp"
const WATERLINE_Y := 0.034

var world_loader = null
var town = null
var reef_water = null
var coast_stream = null
var coast_life = null
var wreck_interior = null
var dive_experience = null
var audio_env = null
var ocean_mat: ShaderMaterial = null

var _protos: Dictionary = {}
var _spray_mmi: MultiMeshInstance3D = null
var _spray_mat: ShaderMaterial = null
var _wreck_a03_root: Node3D = null
var wreck_exploration: Node3D = null
var _wreck_prop_mats: Array[ShaderMaterial] = []
var life_art_01_bound: Dictionary = {}

const LIFE_SURFACE := preload("res://shaders/reef_life_surface.gdshader")
const WRECK_LIFE_MODELS := {
	"res://assets/reef/pacific-herring.glb": "herring",
	"res://assets/reef/sand_star_cc0.glb": "wreck_sand_star",
	"res://assets/reef/pencil_urchin_cc0.glb": "wreck_pencil_urchin",
}
var _boat_hull_mat: ShaderMaterial = null
var _boat_patched_hull_id := -1

var _sim_time := 0.0
var _paused := false
var _stopping := false
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

var summary: Dictionary = {
	"surfShaderEnabled": false,
	"rockSprayWisps": 0,
	"audioMixA03Enabled": false,
	"wreckCurvedRibs": 0,
	"wreckBrokenStrakes": 0,
	"wreckSiltDrifts": 0,
	"wreckBarnaclesOpticsUpgraded": false,
	"wreckPropsOpticsUpgraded": 0,
	"boatWaterlineUpgraded": false,
	"boatBowTrimMounted": false,
	"diveMaskBubblePolished": false,
}


func setup(p_world_loader, p_audio_env = null, complete_dive_stack := false) -> void:
	world_loader = p_world_loader
	audio_env = p_audio_env
	if world_loader == null:
		return
	town = world_loader.town
	reef_water = world_loader.reef_water
	coast_stream = reef_water.g20_stream if reef_water != null else null
	coast_life = world_loader.coast_life
	wreck_interior = world_loader.wreck_interior
	dive_experience = world_loader.dive_experience
	ocean_mat = town.ocean if (town != null and town.ocean != null) else null

	if coast_stream != null and is_instance_valid(coast_stream):
		_solar = float(coast_stream._solar)
		_sun = coast_stream._sun

	_protos = _load_glb_meshes(WRECK_PACK_PATH)

	_setup_slice_a_surf_and_spray()
	_setup_slice_a_audio()
	var bind_marine_life: bool = complete_dive_stack and is_instance_valid(reef_water) \
		and is_instance_valid(coast_stream) and is_instance_valid(wreck_interior) \
		and world_loader.sea_art_a01_enabled and world_loader.sea_art_a02_enabled \
		and world_loader.ocean_s2b_enabled and not OS.get_cmdline_user_args().has("--no-life-art-01")
	_setup_slice_b_wreck_visuals(bind_marine_life)
	if bind_marine_life:
		_bind_reef_specimens()
	if world_loader.g34a_wreck_exploration_enabled and wreck_interior != null:
		wreck_exploration = WreckExploration.new()
		wreck_exploration.name = "G34AWreckExploration"
		add_child(wreck_exploration)
		var sediment := _make_wreck_optics_mat(Color(0.30, 0.34, 0.32), false, .96, 0.0, .55)
		wreck_exploration.setup(world_loader, wreck_interior, _protos, sediment)
	_setup_slice_b_dive_polish()
	_try_upgrade_mounted_boat()


func _load_glb_meshes(path: String) -> Dictionary:
	var out: Dictionary = {}
	if not ResourceLoader.exists(path):
		push_warning("SEA-ART-A03 missing pack: " + path)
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


func _collect_cove_waterline_rocks() -> Array[Vector4]:
	## Dynamically discovers actual cove waterline boulders/outcrops touching the sea surface
	## across A02, A01, G24 & coastal_town so rock-impact surf rings & spray lock 1:1 onto live geometry!
	var found: Array = [] # [{x, z, r, priority}]
	var search_roots: Array = []
	if world_loader.sea_art_a02 != null and world_loader.sea_art_a02.coast_root != null:
		search_roots.append(world_loader.sea_art_a02.coast_root)
	if world_loader.sea_art_a01 != null and world_loader.sea_art_a01.coast_dressing_root != null:
		search_roots.append(world_loader.sea_art_a01.coast_dressing_root)
	if coast_life != null and coast_life.shore_root != null:
		search_roots.append(coast_life.shore_root)
	if town != null:
		search_roots.append(town)

	for sr in search_roots:
		if not is_instance_valid(sr):
			continue
		for node in sr.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or not mi.visible or mi.mesh == null:
				continue
			var nm := mi.name.to_lower()
			if not ("rock" in nm or "boulder" in nm or "ledge" in nm or "outcrop" in nm or "stone" in nm):
				continue
			if "cobble" in nm or "wall" in nm or "house" in nm or "shop" in nm or "step" in nm or "dock" in nm:
				continue
			var aabb := mi.mesh.get_aabb()
			var xf := mi.global_transform
			var c_w := xf * aabb.get_center()
			if c_w.x < 4.0 or c_w.x > 22.0 or c_w.z < -20.0 or c_w.z > 24.0:
				continue
			var sx := xf.basis.x.length() * aabb.size.x * 0.5
			var sy := xf.basis.y.length() * aabb.size.y * 0.5
			var sz := xf.basis.z.length() * aabb.size.z * 0.5
			var rad := maxf(sx, sz)
			if rad < 0.45 or rad > 3.2:
				continue
			var min_y := c_w.y - sy
			var max_y := c_w.y + sy
			# Must straddle or hug the cove waterline (not dry hilltop rocks!)
			if min_y > 0.24 or max_y < 0.06:
				continue
			# Deduplicate closely overlapping boulders
			var dup := false
			for ex in found:
				if Vector2(c_w.x - float(ex["x"]), c_w.z - float(ex["z"])).length() < 0.85:
					if rad > float(ex["r"]):
						ex["r"] = rad
					dup = true
					break
			if not dup:
				# Prioritize boulders near the private cove hero view (z in [-8..18]) and larger size
				var cove_prio := rad + (1.2 if (c_w.z > -8.0 and c_w.z < 16.0) else 0.0)
				found.append({"x": c_w.x, "z": c_w.z, "r": clampf(rad * 0.92, 0.55, 1.85), "prio": cove_prio})

		for node in sr.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := node as MultiMeshInstance3D
			if mmi == null or not mmi.visible or mmi.multimesh == null or mmi.multimesh.mesh == null:
				continue
			var nm := mmi.name.to_lower()
			if not ("boulder" in nm or "ledge" in nm or "rock" in nm):
				continue
			if "cobble" in nm:
				continue
			var aabb := mmi.multimesh.mesh.get_aabb()
			for i in range(mmi.multimesh.instance_count):
				var xf := mmi.global_transform * mmi.multimesh.get_instance_transform(i)
				var c_w := xf * aabb.get_center()
				if c_w.x < 4.5 or c_w.x > 22.0 or c_w.z < -18.0 or c_w.z > 24.0:
					continue
				var sx := xf.basis.x.length() * aabb.size.x * 0.5
				var sy := xf.basis.y.length() * aabb.size.y * 0.5
				var sz := xf.basis.z.length() * aabb.size.z * 0.5
				var rad := maxf(sx, sz)
				if rad < 0.50 or rad > 3.2:
					continue
				if (c_w.y - sy) > 0.24 or (c_w.y + sy) < 0.06:
					continue
				var dup := false
				for ex in found:
					if Vector2(c_w.x - float(ex["x"]), c_w.z - float(ex["z"])).length() < 0.85:
						if rad > float(ex["r"]):
							ex["r"] = rad
						dup = true
						break
				if not dup:
					var cove_prio := rad + (1.2 if (c_w.z > -8.0 and c_w.z < 16.0) else 0.0)
					found.append({"x": c_w.x, "z": c_w.z, "r": clampf(rad * 0.92, 0.55, 1.85), "prio": cove_prio})

	found.sort_custom(func(a, b): return float(a["prio"]) > float(b["prio"]))
	var out: Array[Vector4] = []
	for i in range(mini(10, found.size())):
		var r: Dictionary = found[i]
		out.append(Vector4(float(r["x"]), float(r["z"]), float(r["r"]), float(i) * 0.78))
	if out.is_empty():
		out = [
			Vector4(11.4, -4.1, 1.48, 0.0), Vector4(12.6, -4.8, 1.25, 0.8),
			Vector4(10.4, -3.1, 0.90, 1.5), Vector4(6.9, 14.6, 1.08, 2.3),
			Vector4(7.8, 12.9, 0.92, 3.1),
		]
	return out


func _setup_slice_a_surf_and_spray() -> void:
	var rock_vec4s := _collect_cove_waterline_rocks()
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("a03_surf_weight", 1.0)
		var padded: Array[Vector4] = []
		for i in range(10):
			padded.append(rock_vec4s[i] if i < rock_vec4s.size() else Vector4.ZERO)
		ocean_mat.set_shader_parameter("a03_cove_rocks", padded)
		ocean_mat.set_shader_parameter("a03_cove_rock_count", rock_vec4s.size())
		summary["surfShaderEnabled"] = true
		summary["coveWaterlineRocksBound"] = rock_vec4s.size()

	var use_s2b_ballistic: bool = (world_loader != null and bool(world_loader.get("ocean_s2b_enabled")))
	var spray_shader := load(S2B_SPLASH_SHADER_PATH if use_s2b_ballistic else SPRAY_SHADER_PATH) as Shader
	if spray_shader == null:
		return
	_spray_mat = ShaderMaterial.new()
	_spray_mat.shader = spray_shader
	_spray_mat.set_shader_parameter("sim_time", 0.0)
	_spray_mat.set_shader_parameter("storm", 0.0)
	_spray_mat.set_shader_parameter("solar_weight", _solar)

	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad

	var rng := RandomNumberGenerator.new()
	rng.seed = 3092026
	var anchor_count := mini(7, rock_vec4s.size())
	var idx := 0
	if use_s2b_ballistic:
		# TE-OCEAN-ENERGY-01 S2-B B3: Wave-contact-triggered ballistic droplets & water curtains (1 single draw call)
		mm.use_colors = true
		var droplets_per_rock := 18
		var total_particles := anchor_count * droplets_per_rock
		mm.instance_count = total_particles
		for ri in range(anchor_count):
			var rk := rock_vec4s[ri]
			var rx := rk.x; var rz := rk.y; var rad := rk.z
			# Stagger strike phase by real incoming wave propagation across each boulder XZ
			var wave_phase := rx * 0.366 - rz * 0.092 + float(ri) * 1.17
			for di in range(droplets_per_rock):
				var is_curtain := 1.0 if di < 3 else 0.0
				# Strike concentrates on seaward (+X) & flank arc of each waterline boulder
				var ang := rng.randf_range(-1.18, 1.18)
				var wx := rx + cos(ang) * rad * rng.randf_range(0.84, 1.06)
				var wz := rz + sin(ang) * rad * rng.randf_range(0.84, 1.06)
				var wy := WATERLINE_Y + rng.randf_range(0.04, 0.16)
				mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(wx, wy, wz)))
				var vy := rng.randf_range(2.2, 3.3) if is_curtain > 0.5 else rng.randf_range(2.6, 4.7)
				var vout := rng.randf_range(0.8, 1.55) if is_curtain > 0.5 else rng.randf_range(1.1, 2.45)
				var seed_v := rng.randf()
				mm.set_instance_custom_data(idx, Color(wave_phase, vy, vout, seed_v))
				# Outward splash fan direction (biased upward/seaward & glancing off boulder flanks)
				var splash_ang := ang + rng.randf_range(-0.45, 0.45)
				var dx := cos(splash_ang)
				var dz := sin(splash_ang)
				var sz := rng.randf_range(0.24, 0.42) if is_curtain > 0.5 else rng.randf_range(0.055, 0.125)
				mm.set_instance_color(idx, Color(dx * 0.5 + 0.5, dz * 0.5 + 0.5, sz, is_curtain))
				idx += 1
		summary["rockSplashMode"] = "S2B_BALLISTIC_DROPLETS"
		summary["rockSprayWisps"] = total_particles
	else:
		# Legacy A03 fallback when --no-ocean-s2b
		var wisps_per_rock := 4
		var total_wisps := anchor_count * wisps_per_rock
		mm.instance_count = total_wisps
		for ri in range(anchor_count):
			var rk := rock_vec4s[ri]
			var rx := rk.x; var rz := rk.y; var rad := rk.z; var ph := rk.w
			for wi in range(wisps_per_rock):
				var ang := rng.randf_range(-1.25, 1.25)
				var wx := rx + cos(ang) * rad * rng.randf_range(0.86, 1.08)
				var wz := rz + sin(ang) * rad * rng.randf_range(0.86, 1.08)
				var wy := WATERLINE_Y + rng.randf_range(0.06, 0.18)
				mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(wx, wy, wz)))
				var rise_h := rng.randf_range(0.38, 0.78)
				var spread := rng.randf_range(0.52, 0.96)
				var seed_v := rng.randf()
				mm.set_instance_custom_data(idx, Color(ph + rng.randf_range(-0.22, 0.22), rise_h, spread, seed_v))
				idx += 1
		summary["rockSplashMode"] = "A03_LEGACY_WISPS"
		summary["rockSprayWisps"] = total_wisps

	_spray_mmi = MultiMeshInstance3D.new()
	_spray_mmi.name = "S2BRockBallisticSplash" if use_s2b_ballistic else "A03CoveRockSpray"
	_spray_mmi.multimesh = mm
	_spray_mmi.material_override = _spray_mat
	_spray_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_spray_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spray_mmi.visibility_range_end = 56.0 if use_s2b_ballistic else 72.0
	_spray_mmi.custom_aabb = AABB(Vector3(-2.0, -2.0, -14.0), Vector3(26.0, 10.0, 42.0))
	add_child(_spray_mmi)


func _setup_slice_a_audio() -> void:
	if audio_env != null and is_instance_valid(audio_env) and audio_env.has_method("set_sea_art_a03_enabled"):
		audio_env.set_sea_art_a03_enabled(true)
		summary["audioMixA03Enabled"] = true
	if coast_life != null and is_instance_valid(coast_life) and coast_life.has_method("set_sea_art_a03_enabled"):
		coast_life.set_sea_art_a03_enabled(true)


func _make_wreck_optics_mat(albedo: Color, use_vcol: bool, rough: float, metal: float, silt: float) -> ShaderMaterial:
	var sh := load(WRECK_PROP_SHADER_PATH) as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("focus_atlas", load(FOCUS_ATLAS_PATH))
	mat.set_shader_parameter("waterline", WATERLINE_Y)
	mat.set_shader_parameter("solar_weight", _solar)
	mat.set_shader_parameter("sun_direction", _sun)
	mat.set_shader_parameter("floor_y", -27.28)
	mat.set_shader_parameter("base_albedo", albedo)
	mat.set_shader_parameter("use_vertex_color", 1.0 if use_vcol else 0.0)
	mat.set_shader_parameter("roughness_val", rough)
	mat.set_shader_parameter("metallic_val", metal)
	mat.set_shader_parameter("silt_amount", silt)
	_wreck_prop_mats.append(mat)
	return mat


func _setup_slice_b_wreck_visuals(bind_marine_life: bool) -> void:
	## Upgrades Point Reyes breached aft hold visuals in-place while leaving 100% of G28
	## colliders, breach clearances (>=2.50 m), clues, Point Reyes scan, and 26 m optics untouched.
	if wreck_interior == null or not is_instance_valid(wreck_interior):
		return
	var visual_group: Node3D = wreck_interior._visual_group
	var timber_mat: ShaderMaterial = wreck_interior._timber_mat
	if visual_group == null or timber_mat == null:
		return

	# 1. Activate A03 weathered driftwood harmonization on the shared timber shader
	timber_mat.set_shader_parameter("a03_art_weight", 1.0)
	if wreck_interior._fill_light != null and is_instance_valid(wreck_interior._fill_light):
		# Soften fill slightly so curved ribs & light shafts show richer underwater sculpting
		wreck_interior._fill_light.light_energy = 0.28

	# 2. Hide legacy boxy timber mesh (colliders stay 100% intact!) and mount curved Blender ribs/strakes/silt
	var old_struct := visual_group.get_node_or_null("AftHoldTimberStructure") as MeshInstance3D
	if old_struct != null:
		old_struct.visible = false

	_wreck_a03_root = Node3D.new()
	_wreck_a03_root.name = "A03WreckCurvedHold"
	visual_group.add_child(_wreck_a03_root)

	var rib_port: Mesh = _protos.get("WreckCurvedRib_Port", null)
	var rib_stbd: Mesh = _protos.get("WreckCurvedRib_Stbd", null)
	var strake_a: Mesh = _protos.get("WreckBrokenStrake_A", null)
	var strake_b: Mesh = _protos.get("WreckBrokenStrake_B", null)
	var beam_curved: Mesh = _protos.get("WreckBrokenBeam_Curved", null)
	var silt_port: Mesh = _protos.get("WreckSiltDrift_Port", null)
	var silt_stbd: Mesh = _protos.get("WreckSiltDrift_Stbd", null)
	var wheel_sculpt: Mesh = _protos.get("WreckHelmWheel_Sculpt", null)

	var rib_count := 0
	var strake_count := 0

	# A. Port curved ship ribs (matching surveyed breach taper toward stern)
	if rib_port != null:
		var port_ribs := [
			[-2.02, 1.00, 0.00],
			[-1.36, 1.00, 0.00],
			[-0.70, 0.99, 0.00],
			[-0.04, 0.96, 0.00],
			[ 0.62, 0.72, -0.06],
			[ 1.28, 0.54, -0.14],
			[ 1.90, 0.36, -0.26],
		]
		for pr in port_ribs:
			var mi := MeshInstance3D.new()
			mi.mesh = rib_port
			mi.material_override = timber_mat
			mi.position = Vector3(float(pr[0]), 0.0, float(pr[2]))
			mi.scale = Vector3(1.0, float(pr[1]), 1.0)
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_wreck_a03_root.add_child(mi)
			rib_count += 1

	# B. Starboard forward curved ribs + sheared low breach stumps (leaving wide starboard breach & crate 100% clear!)
	if rib_stbd != null:
		var stbd_ribs := [
			[-2.02, 0.98, -0.06],
			[-1.36, 0.92, -0.08],
			[-0.70, 0.64, -0.06],
			[ 0.62, 0.22, -0.14],  # Low broken rib stump along open breach
			[ 1.52, 0.19, -0.10],  # Low broken rib stump along open breach
		]
		for sr in stbd_ribs:
			var mi := MeshInstance3D.new()
			mi.mesh = rib_stbd
			mi.material_override = timber_mat
			mi.position = Vector3(float(sr[0]), 0.0, float(sr[2]))
			mi.scale = Vector3(1.0, float(sr[1]), 1.0)
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_wreck_a03_root.add_child(mi)
			rib_count += 1

	# C. Curved jagged storm-broken port hull strakes (organic ragged silhouette, not straight fence!)
	if strake_a != null and strake_b != null:
		var port_strakes := [
			[strake_a, Vector3(-0.28, 0.36, 1.44), Vector3(1.10, 1.05, 1.0), Vector3( 0.12, 0.0, 0.0)],
			[strake_a, Vector3(-0.42, 0.72, 1.56), Vector3(1.02, 1.08, 1.0), Vector3( 0.05, 0.0, 0.0)],
			[strake_a, Vector3(-0.60, 1.10, 1.62), Vector3(0.92, 1.04, 1.0), Vector3( 0.00, 0.0, 0.0)],
			[strake_b, Vector3(-0.84, 1.48, 1.62), Vector3(1.14, 1.04, 1.0), Vector3(-0.04, 0.0, 0.0)],
			[strake_b, Vector3(-1.05, 1.86, 1.57), Vector3(0.96, 1.00, 1.0), Vector3(-0.10, 0.0, 0.0)],
			[strake_b, Vector3(-1.28, 2.24, 1.49), Vector3(0.76, 0.94, 1.0), Vector3(-0.16, 0.0, 0.0)],
		]
		for ps in port_strakes:
			var mi := MeshInstance3D.new()
			mi.mesh = ps[0]
			mi.material_override = timber_mat
			mi.position = ps[1]
			mi.scale = ps[2]
			mi.rotation = ps[3]
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_wreck_a03_root.add_child(mi)
			strake_count += 1

		# Forward starboard curved broken strakes (jagged breach opening!)
		var stbd_strakes := [
			[strake_b, Vector3(-1.12, 0.34, -1.40), Vector3(0.88, 1.02, -1.0), Vector3(-0.12, 0.0, 0.0)],
			[strake_b, Vector3(-1.22, 0.70, -1.52), Vector3(0.78, 1.04, -1.0), Vector3(-0.04, 0.0, 0.0)],
			[strake_b, Vector3(-1.34, 1.08, -1.57), Vector3(0.68, 1.02, -1.0), Vector3( 0.02, 0.0, 0.0)],
			[strake_b, Vector3(-1.46, 1.46, -1.56), Vector3(0.58, 0.98, -1.0), Vector3( 0.08, 0.0, 0.0)],
			[strake_b, Vector3(-1.58, 1.84, -1.50), Vector3(0.48, 0.92, -1.0), Vector3( 0.14, 0.0, 0.0)],
		]
		for ss in stbd_strakes:
			var mi := MeshInstance3D.new()
			mi.mesh = ss[0]
			mi.material_override = timber_mat
			mi.position = ss[1]
			mi.scale = ss[2]
			mi.rotation = ss[3]
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_wreck_a03_root.add_child(mi)
			strake_count += 1

	# D. Cambered overhead deck beams (strictly Y >= 2.74 -> preserves >=2.52 m vertical headroom!)
	if beam_curved != null:
		for bx in [-1.82, -1.00, -0.18]:
			var mi := MeshInstance3D.new()
			mi.mesh = beam_curved
			mi.material_override = timber_mat
			mi.position = Vector3(bx, 2.74, 0.06 if bx < -0.5 else 0.44)
			mi.scale = Vector3(1.0, 1.0, 1.0 if bx < -0.5 else 0.76)
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_wreck_a03_root.add_child(mi)

	# E. Retain weathered forward midship cabin bulkhead & settled hold floorboards (built with cleaner aged tone)
	var floor_bulk_st := SurfaceTool.new()
	floor_bulk_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_floor := Color(0.72, 0.70, 0.63)
	var col_bulk := Color(0.80, 0.76, 0.70)
	var col_dark := Color(0.48, 0.46, 0.42)
	var plank_zs := [-0.96, -0.60, -0.24, 0.12, 0.48, 0.84]
	for pi in range(plank_zs.size()):
		var pz: float = plank_zs[pi]
		var len_x := 3.65 if pi >= 2 else 3.15
		var cx := -0.15 if pi >= 2 else -0.35
		wreck_interior._add_box_to_st(floor_bulk_st, Vector3(cx, 0.11 + 0.015 * sin(float(pi) * 2.1), pz), Vector3(len_x, 0.07, 0.30), Vector3(0.02 * sin(float(pi)), 0.01 * float(pi - 2), 0.02 * cos(float(pi))), col_floor)
	# Forward bulkhead framing dark collapsed doorway into intact hull
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.16, 1.38, -0.96), Vector3(0.14, 2.75, 1.04), Vector3.ZERO, col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.16, 1.38, 0.98), Vector3(0.14, 2.75, 1.08), Vector3.ZERO, col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.16, 2.26, 0.0), Vector3(0.16, 0.98, 0.96), Vector3.ZERO, col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.16, 0.24, 0.0), Vector3(0.18, 0.30, 0.96), Vector3.ZERO, col_dark)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.08, 1.06, -0.46), Vector3(0.14, 1.56, 0.10), Vector3.ZERO, col_dark)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.08, 1.06, 0.46), Vector3(0.14, 1.56, 0.10), Vector3.ZERO, col_dark)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.08, 1.80, 0.0), Vector3(0.14, 0.12, 1.02), Vector3.ZERO, col_dark)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.62, 1.05, 0.0), Vector3(0.10, 1.75, 1.10), Vector3.ZERO, Color(0.14, 0.17, 0.19))
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.12, 1.12, 0.02), Vector3(0.07, 0.13, 1.06), Vector3(0.24, 0.04, 0.0), col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-2.10, 0.78, -0.02), Vector3(0.07, 0.12, 1.04), Vector3(-0.18, -0.03, 0.0), col_bulk)
	# Wall shelf for sunken stoneware jars
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-1.94, 1.06, 0.98), Vector3(0.32, 0.06, 0.82), Vector3(0.0, 0.0, -0.03), col_bulk)
	# Partial broken upper deck planks casting real light-shaft slots
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-1.32, 2.86, 1.14), Vector3(2.05, 0.07, 0.34), Vector3(0.02, 0.0, 0.0), col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-1.48, 2.86, 0.76), Vector3(1.72, 0.07, 0.32), Vector3(0.01, 0.02, 0.0), col_bulk)
	wreck_interior._add_box_to_st(floor_bulk_st, Vector3(-1.62, 2.86, -0.92), Vector3(1.22, 0.07, 0.36), Vector3(-0.02, -0.02, 0.0), col_bulk)
	var fb_mi := MeshInstance3D.new()
	fb_mi.name = "A03BulkheadAndDeck"
	fb_mi.mesh = floor_bulk_st.commit()
	fb_mi.material_override = timber_mat
	fb_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	fb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_wreck_a03_root.add_child(fb_mi)

	# F. Organic seabed sand/silt accumulation mounds banking softly against the bilge walls & floor edges!
	var silt_mat := _make_wreck_optics_mat(Color(0.32, 0.34, 0.28), false, 0.96, 0.0, 0.55)
	var silt_count := 0
	if silt_port != null and silt_mat != null:
		var sp_mi := MeshInstance3D.new()
		sp_mi.name = "A03SiltDriftPort"
		sp_mi.mesh = silt_port
		sp_mi.material_override = silt_mat
		sp_mi.position = Vector3(-0.15, 0.03, 1.08)
		sp_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		sp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wreck_a03_root.add_child(sp_mi)
		silt_count += 1
	if silt_stbd != null and silt_mat != null:
		var ss_mi := MeshInstance3D.new()
		ss_mi.name = "A03SiltDriftStbd"
		ss_mi.mesh = silt_stbd
		ss_mi.material_override = silt_mat
		ss_mi.position = Vector3(-0.35, 0.03, -1.04)
		ss_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		ss_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wreck_a03_root.add_child(ss_mi)
		silt_count += 1

	# Gently tuck the wooden crate & pitcher 0.18 m inward from the curved starboard bilge rib so zero clip!
	for ch_p in visual_group.get_children():
		if ch_p is Node3D:
			var nm_p := ch_p.name.to_lower()
			if "crate" in nm_p or "pitcher" in nm_p:
				(ch_p as Node3D).position.z += 0.24

	# G. Swap primitive torus+cylinder helm wheel for sculpted Blender oak wheel!
	var old_helm := visual_group.get_node_or_null("BrokenHelmWheel") as Node3D
	if old_helm != null and wheel_sculpt != null:
		old_helm.visible = false
		var new_wheel := MeshInstance3D.new()
		new_wheel.name = "A03SculptHelmWheel"
		new_wheel.mesh = wheel_sculpt
		new_wheel.material_override = timber_mat
		new_wheel.position = old_helm.position + Vector3(-0.08, -0.06, -0.05)
		new_wheel.rotation = old_helm.rotation
		new_wheel.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		new_wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wreck_a03_root.add_child(new_wheel)

	# H. Upgrade ALL barnacles (`WreckAcornBarnacles`) to true 26 m reef_optics shader (eliminating chalk-white dots!)
	var barnacles := visual_group.get_node_or_null("WreckAcornBarnacles") as MultiMeshInstance3D
	if barnacles != null:
		# Multiply vertex colors cleanly by warm weathered stone so 26 m reef_optics gives dark calcified barnacles
		var barnacle_mat := _make_wreck_optics_mat(Color(1.05, 1.02, 0.94), true, 0.92, 0.0, 0.55)
		if barnacle_mat != null:
			barnacles.material_override = barnacle_mat
			summary["wreckBarnaclesOpticsUpgraded"] = true

	# I. Upgrade all StandardMaterial3D interior props (crate, rope, lantern, chest bands, jars, bottles) to true 26 m optics!
	var prop_upgraded := 0
	var crate_mat := _make_wreck_optics_mat(Color(0.42, 0.39, 0.32), false, 0.92, 0.0, 0.50)
	var brass_mat := _make_wreck_optics_mat(Color(0.52, 0.46, 0.28), false, 0.56, 0.45, 0.35)
	var ceramic_mat := _make_wreck_optics_mat(Color(0.46, 0.48, 0.42), false, 0.72, 0.0, 0.42)
	var rope_mat := _make_wreck_optics_mat(Color(0.40, 0.38, 0.30), false, 0.96, 0.0, 0.55)
	var life_materials: Dictionary = {}
	var fish_roots: Array[Node] = []
	if bind_marine_life:
		for fish in wreck_interior._fish_agents:
			fish_roots.append(fish.node)
	for child in visual_group.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi == null or mi.material_override == null:
			continue
		if mi.material_override is StandardMaterial3D:
			if bind_marine_life and _bind_hold_life(mi, visual_group, fish_roots, life_materials):
				continue
			var nm := mi.name.to_lower()
			var pnm := mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
			if "rope" in nm:
				mi.material_override = rope_mat
			elif "lantern" in pnm or "compass" in nm or "chest" in pnm:
				mi.material_override = brass_mat
			elif "jar" in nm or "jar" in pnm or "bottle" in nm or "bottle" in pnm or "pitcher" in nm or "pitcher" in pnm:
				mi.material_override = ceramic_mat
			else:
				mi.material_override = crate_mat
			prop_upgraded += 1

	summary["wreckCurvedRibs"] = rib_count
	summary["wreckBrokenStrakes"] = strake_count
	summary["wreckSiltDrifts"] = silt_count
	summary["wreckPropsOpticsUpgraded"] = prop_upgraded


func _bind_hold_life(mesh_node: MeshInstance3D, visuals: Node3D, fish_roots: Array[Node], cache: Dictionary) -> bool:
	if mesh_node.mesh == null or mesh_node.get_parent().get_parent() != visuals:
		return false
	var life_id: String = WRECK_LIFE_MODELS.get(mesh_node.mesh.resource_path.get_slice("::", 0), "")
	if life_id.is_empty() or (life_id == "herring" and mesh_node.get_parent() not in fish_roots):
		return false
	if not cache.has(life_id):
		var source := mesh_node.material_override as StandardMaterial3D
		# The herring's authored flank markings are the source of color. The former
		# G28 tint predates downwelling optics, unlike the star and urchin scan factors.
		var base := Color.WHITE if life_id == "herring" else source.albedo_color
		cache[life_id] = _make_life_surface(mesh_node, source, base, 0.0)
	if cache[life_id] == null:
		return false
	mesh_node.material_override = cache[life_id]
	life_art_01_bound[life_id] = int(life_art_01_bound.get(life_id, 0)) + 1
	return true


func _bind_reef_specimens() -> void:
	# ReefWater.spawn_mesh duplicates these two recovered scan prototypes.
	# Their bindings therefore survive normal scene capture, regeneration and remount.
	var prototypes: Node3D = reef_water.specimens
	if not is_instance_valid(prototypes):
		return
	for species in ["conch", "cucumber"]:
		var node := prototypes.find_child(species, true, false) as MeshInstance3D
		if node == null:
			push_warning("LIFE-ART-01 missing reef scan prototype: " + species)
			continue
		var source := node.get_active_material(0) as StandardMaterial3D
		if source == null:
			push_warning("LIFE-ART-01 unexpected reef scan binding: " + species)
			continue
		var optical := _make_life_surface(node, source, source.albedo_color, 1.0)
		if optical != null:
			node.material_override = optical
			life_art_01_bound[species] = 1


func _make_life_surface(node: MeshInstance3D, source: StandardMaterial3D, factor: Color, shallow: float) -> ShaderMaterial:
	if node.mesh == null or node.mesh.get_surface_count() != 1 or source.albedo_texture == null \
		or node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV] == null:
		push_warning("LIFE-ART-01 texture binding skipped: " + str(node.name))
		return null
	var optical := ShaderMaterial.new()
	optical.shader = LIFE_SURFACE
	optical.set_shader_parameter("body_color", source.albedo_texture)
	optical.set_shader_parameter("base_factor", Vector3(factor.r, factor.g, factor.b))
	if source.normal_enabled and source.normal_texture != null:
		optical.set_shader_parameter("normal_tex", source.normal_texture)
		optical.set_shader_parameter("normal_strength", source.normal_scale)
	optical.set_shader_parameter("roughness_val", source.roughness)
	optical.set_shader_parameter("metallic_val", source.metallic)
	optical.set_shader_parameter("specular_val", minf(source.metallic_specular, 0.35))
	optical.set_shader_parameter("focus_atlas", load(FOCUS_ATLAS_PATH))
	optical.set_shader_parameter("waterline", reef_water.waterline())
	optical.set_shader_parameter("solar_weight", _solar)
	optical.set_shader_parameter("sun_direction", _sun)
	optical.set_shader_parameter("a01_art_weight", shallow)
	_wreck_prop_mats.append(optical)
	return optical


func _setup_slice_b_dive_polish() -> void:
	if dive_experience == null or not is_instance_valid(dive_experience):
		return
	var polished := false
	if dive_experience._bubble_mat != null:
		dive_experience._bubble_mat.set_shader_parameter("a03_art_weight", 1.0)
		polished = true
	if dive_experience._mask_mat != null:
		dive_experience._mask_mat.set_shader_parameter("a03_art_weight", 1.0)
		polished = true
	summary["diveMaskBubblePolished"] = polished


func _try_upgrade_mounted_boat() -> void:
	## Upgrades the moored G08/G22 clinker dinghy hull material & bow stem trim whenever mounted.
	## ZERO changes to AnimatableBody3D collision shape, steering, berth, cargo, or dry_hull cutout!
	if town == null or town.boat == null or not is_instance_valid(town.boat):
		return
	var hull: Node3D = town.boat.hull
	if hull == null or not is_instance_valid(hull):
		_boat_patched_hull_id = -1
		return
	var hid := hull.get_instance_id()
	if hid == _boat_patched_hull_id:
		return
	_boat_patched_hull_id = hid

	if _boat_hull_mat == null:
		var sh := load(BOAT_HULL_SHADER_PATH) as Shader
		if sh != null:
			_boat_hull_mat = ShaderMaterial.new()
			_boat_hull_mat.shader = sh
			_boat_hull_mat.set_shader_parameter("base_albedo", Color(0.115, 0.215, 0.195))
			_boat_hull_mat.set_shader_parameter("waterline_y", WATERLINE_Y)
			_boat_hull_mat.set_shader_parameter("base_roughness", 0.62)
			_boat_hull_mat.set_shader_parameter("wood_normal", load(WOOD_NORMAL_PATH))
			_boat_hull_mat.set_shader_parameter("plank_normal_scale", 0.34)

	var upgraded_surfaces := 0
	if _boat_hull_mat != null:
		for ch in hull.find_children("*", "MeshInstance3D", true, false):
			var mi := ch as MeshInstance3D
			if mi == null or mi.mesh == null or mi.name == "A03DinghyBowStemTrim":
				continue
			for si in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(si) as StandardMaterial3D
				if sm == null:
					continue
				# Target painted dark-green/slate hull planks (NOT warm orange gunwale oak or thwarts!)
				var c := sm.albedo_color
				var is_painted_hull := (c.r < 0.35 and (c.g > c.r * 1.1 or c.b > c.r * 1.1)) or ("hull" in sm.resource_name.to_lower()) or ("sage" in sm.resource_name.to_lower()) or ("paint" in sm.resource_name.to_lower())
				if is_painted_hull:
					var m_copy := _boat_hull_mat.duplicate() as ShaderMaterial
					m_copy.set_shader_parameter("base_albedo", Color(c.r, c.g, c.b))
					mi.set_surface_override_material(si, m_copy)
					upgraded_surfaces += 1
				elif c.r > 0.38 and c.g > 0.22:
					# Subtle weathered coastal sheen on oak gunwale & bench planks (still wood!)
					var wm := sm.duplicate() as StandardMaterial3D
					wm.roughness = clampf(sm.roughness * 0.92, 0.48, 0.86)
					mi.set_surface_override_material(si, wm)

	# Mount subtle curved oak bow stem cap to seal the visual bow-tip slit cleanly
	var bow_mesh: Mesh = _protos.get("DinghyBowStemTrim", null)
	if bow_mesh != null and hull.get_node_or_null("A03DinghyBowStemTrim") == null:
		var bow_mi := MeshInstance3D.new()
		bow_mi.name = "A03DinghyBowStemTrim"
		bow_mi.mesh = bow_mesh
		var bow_mat := StandardMaterial3D.new()
		bow_mat.albedo_texture = load("res://assets/town/floor-c.webp")
		bow_mat.normal_enabled = true
		bow_mat.normal_texture = load(WOOD_NORMAL_PATH)
		bow_mat.normal_scale = 0.35
		bow_mat.albedo_color = Color(0.58, 0.38, 0.22)
		bow_mat.roughness = 0.72
		bow_mi.material_override = bow_mat
		bow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hull.add_child(bow_mi)
		summary["boatBowTrimMounted"] = true

	if upgraded_surfaces > 0:
		summary["boatWaterlineUpgraded"] = true


func set_paused(p: bool) -> void:
	_paused = p


func stop_for_exit() -> void:
	_stopping = true
	if wreck_exploration != null:
		wreck_exploration.release()
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("a03_surf_weight", 0.0)
	if audio_env != null and is_instance_valid(audio_env) and audio_env.has_method("set_sea_art_a03_enabled"):
		audio_env.set_sea_art_a03_enabled(false)
	if coast_life != null and is_instance_valid(coast_life) and coast_life.has_method("set_sea_art_a03_enabled"):
		coast_life.set_sea_art_a03_enabled(false)
	if wreck_interior != null and is_instance_valid(wreck_interior) and wreck_interior._timber_mat != null:
		wreck_interior._timber_mat.set_shader_parameter("a03_art_weight", 0.0)
	if dive_experience != null and is_instance_valid(dive_experience):
		if dive_experience._bubble_mat != null:
			dive_experience._bubble_mat.set_shader_parameter("a03_art_weight", 0.0)
		if dive_experience._mask_mat != null:
			dive_experience._mask_mat.set_shader_parameter("a03_art_weight", 0.0)
	if _spray_mmi != null and is_instance_valid(_spray_mmi):
		_spray_mmi.visible = false


func update(delta: float, player_pos: Vector3, camera_pos: Vector3, weather: String, is_indoors: bool, water_mix: float) -> void:
	if _stopping or _paused:
		return
	if wreck_exploration != null:
		wreck_exploration.update(camera_pos, is_indoors)
	var dt := minf(delta, 0.05)
	_sim_time += dt

	# Keep wave-synced rock spray matched to coastal_ocean.gdshader clock & storm factor
	var cove_dist := Vector2(player_pos.x - 8.0, player_pos.z - 4.0).length()
	if _spray_mmi != null and is_instance_valid(_spray_mmi):
		var show_spray := (cove_dist < 68.0) and (water_mix < 0.25)
		_spray_mmi.visible = show_spray
		if show_spray and _spray_mat != null:
			var t_clock := float(ocean_mat.get_shader_parameter("boat_wave_clock")) if (ocean_mat != null and bool(ocean_mat.get_shader_parameter("boat_wave_clock_enabled"))) else _sim_time
			var storm_v := 1.0 if weather == "night" else (0.35 if weather == "overcast" else 0.0)
			_spray_mat.set_shader_parameter("sim_time", t_clock)
			_spray_mat.set_shader_parameter("storm", storm_v)
			_spray_mat.set_shader_parameter("solar_weight", _solar)

	# Duck open-sea OceanSurf3D smoothly when near the private cove so CoastNearshoreSwell3D leads cleanly
	if audio_env != null and is_instance_valid(audio_env) and audio_env.has_method("set_a03_cove_duck"):
		var duck := 1.0 - smoothstep(26.0, 56.0, cove_dist)
		audio_env.set_a03_cove_duck(duck)

	# Sync solar/sun to deep-water wreck optics materials
	if coast_stream != null and is_instance_valid(coast_stream):
		var sw := float(coast_stream._solar)
		if absf(sw - _solar) > 0.005:
			_solar = sw
			_sun = coast_stream._sun
			for m in _wreck_prop_mats:
				m.set_shader_parameter("solar_weight", _solar)
				m.set_shader_parameter("sun_direction", _sun)

	# Upgrade dinghy hull/bow visuals automatically whenever CoastalBoat mounts/remounts
	_try_upgrade_mounted_boat()
