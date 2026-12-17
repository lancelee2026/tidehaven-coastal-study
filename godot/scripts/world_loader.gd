extends Node3D
class_name WorldLoader

# TE-G03 Complete Coastal Cottage & Multi-Building World Loader (res:// ONLY).
# - Supports modular worlds (Cafe, Grocery, Lab, Coexist) AND Seaside Cottage complete environment.
# - CRITICAL FIX (TE-G03): Open door leaves ALWAYS retain physical StaticBody3D collision at their
#   actual world position (ZERO shape.disabled = true on open doors!).
# - E1: Coastal ocean shader (A7 5-wave + ground-height.bin bathymetry + wind-waves ripples + organic foam),
#       GPU 3D rain streaks with analytical cottage roof/porch occlusion, deep-water shore boundary.
# - E2: Coastal terrain tri-blend PBR shader + A8 outdoors_a8.glb MultiMesh vegetation/rocks/olives/steps.
# - E3: Rainy window shader on all Casement glass, interactive sea-window listening toggle,
#       layered 7-tongue hearth fireplace + embers + flickering light (H toggle, zero residual when OFF),
#       and seating anchors (window bench, living sofa, porch chair).

const CoastalBoatScript = preload("res://scripts/coastal_boat.gd")
const CoastalBicycleScript = preload("res://scripts/coastal_bicycle.gd")
const ReefWaterScript = preload("res://scripts/reef_water.gd")
const LightingEnvScript = preload("res://scripts/lighting_env.gd")

var library
var lighting

var mounted_buildings: Array = [] # [{id, node, def, offset, reflProbes, voxelGI}]
var interactive_doors: Array = [] # [{id, label, kind, pivot, nodes, ..., isOpen, body, shape}]
var foliage_nodes: Array = []     # [{node, baseX, baseZ, phase}]
var wind_enabled: bool = true
var wind_time: float = 0.0

# Cottage E1/E2/E3 live state
var reef_water = null
var g22_boating_enabled := false
var g23_town_enabled := false
var g23_r01_enabled := false
var g33b_shops_enabled := false
var g24_coast_life_enabled := false
const CoastLifeScript = preload("res://scripts/coast_life.gd")
var coast_life: Node3D = null
var g25_sea_life_enabled := false
const SeaLifeScript = preload("res://scripts/reef_g25_life.gd")
var sea_life: Node3D = null
var g26_reef_habitat_enabled := false
const ReefHabitatScript = preload("res://scripts/reef_g26_habitat.gd")
var reef_habitat: Node3D = null
var g27_dive_experience_enabled := false
const DiveExperienceScript = preload("res://scripts/dive_experience_g27.gd")
var dive_experience: Node3D = null
var g28_wreck_interior_enabled := false
var g34a_wreck_exploration_enabled := false
var g34b_marine_ecology_enabled := false
const G34BMarine := preload("res://scripts/reef_marine_g34b.gd")
var g34b_marine: Node3D
const WreckInteriorScript = preload("res://scripts/wreck_interior_g28.gd")
var wreck_interior: Node3D = null
var sea_art_a01_enabled := false
const SeaArtA01Script = preload("res://scripts/sea_art_a01.gd")
var sea_art_a01: Node3D = null
var sea_art_a02_enabled := false
var life_art_03_enabled := false
var life_art_03_flora_enabled := false
var life_art_03_coral_enabled := false
const SeaArtA02Script = preload("res://scripts/sea_art_a02.gd")
var sea_art_a02: Node3D = null
var sea_art_a03_enabled := false
const SeaArtA03Script = preload("res://scripts/sea_art_a03.gd")
var sea_art_a03: Node3D = null
var g29_bicycle_enabled := false
var g30_cat_enabled := false
var core_cat_life_enabled := false
var home_life_enabled := false
var core_cat_bowls: Dictionary = {}
var ocean_s2b_enabled := false
var ocean_s2b_256 := false
var ocean_art_01_enabled := false
var ocean_s2b: Node = null
var ocean_mesh: MeshInstance3D = null
var is_cottage_active: bool = false
var town: Node3D
var cottage_ocean_material: ShaderMaterial
var reef_enabled := true
var g20_coast_enabled := false
const SpaceBudget := preload("res://scripts/space_render_budget.gd")
var space_budget: SpaceBudget
const TownScript = preload("res://scripts/coastal_town.gd")
var height_samples: PackedFloat32Array = PackedFloat32Array()
var height_grid: Array = [] # [xmin, xmax, ymin, ymax, nx, ny]
var safe_wade_min_bed_y: float = -0.18
var rain_drops_mat: ShaderMaterial = null
var rain_drops_node: MultiMeshInstance3D = null
var cottage_glb_root: Node3D = null
var cottage_outdoors_node: Node3D = null
var energy_opt_enabled: bool = true
var _energy_submerged_cull: bool = false
var _energy_far_town_cull: bool = false
var perf_render_01_vis_enabled: bool = true
var perf_render_01_gi_enabled: bool = true
var _perf_offshore_town_cull: bool = false

var hearth_enabled: bool = true
var hearth_fire_mesh: MeshInstance3D = null
var hearth_fire_mat: ShaderMaterial = null
var hearth_embers: GPUParticles3D = null
var hearth_light: OmniLight3D = null
var hearth_base_energy: float = 1.55
var hearth_time: float = 0.0

var sea_window_open: bool = false
var sea_window_anchor: Vector3 = Vector3(-0.35, 4.10, -2.52)
var seating_spots: Array = []
var outdoors_summary: Dictionary = {}
var _cottage_stone_ref_mat: StandardMaterial3D = null
var door_nav_links: Dictionary = {} # door_id -> NavigationLink3D
var active_cat_anchors: Array = []
var active_cat_hazards: Array = []

func setup(p_library, p_lighting) -> void:
	library = p_library
	lighting = p_lighting

func clear_all() -> void:
	g34b_marine = null
	if coast_life != null and is_instance_valid(coast_life):
		coast_life.stop_for_exit()
	coast_life = null
	if sea_life != null and is_instance_valid(sea_life):
		sea_life.stop_for_exit()
	sea_life = null
	if reef_habitat != null and is_instance_valid(reef_habitat):
		reef_habitat.stop_for_exit()
	reef_habitat = null
	if dive_experience != null and is_instance_valid(dive_experience):
		dive_experience.stop_for_exit()
	dive_experience = null
	if wreck_interior != null and is_instance_valid(wreck_interior):
		wreck_interior.stop_for_exit()
	wreck_interior = null
	if town != null and is_instance_valid(town) and town.bicycle != null and is_instance_valid(town.bicycle):
		town.bicycle.stop_for_exit()
	if ocean_s2b != null and is_instance_valid(ocean_s2b):
		ocean_s2b.stop_for_exit()
	ocean_s2b = null
	if reef_water != null and is_instance_valid(reef_water):
		reef_water.ocean_s2b_ctrl = null
	ocean_mesh = null
	if sea_art_a03 != null and is_instance_valid(sea_art_a03):
		sea_art_a03.stop_for_exit()
	sea_art_a03 = null
	if sea_art_a02 != null and is_instance_valid(sea_art_a02):
		sea_art_a02.stop_for_exit()
	sea_art_a02 = null
	if sea_art_a01 != null and is_instance_valid(sea_art_a01):
		sea_art_a01.stop_for_exit()
	sea_art_a01 = null
	space_budget = null
	town = null
	cottage_ocean_material = null
	reef_water = null
	lighting.clear_scene_bindings()
	interactive_doors.clear()
	foliage_nodes.clear()
	mounted_buildings.clear()
	is_cottage_active = false
	height_samples = PackedFloat32Array()
	height_grid.clear()
	rain_drops_mat = null
	rain_drops_node = null
	cottage_glb_root = null
	cottage_outdoors_node = null
	_energy_submerged_cull = false
	_energy_far_town_cull = false
	hearth_fire_mesh = null
	hearth_fire_mat = null
	hearth_embers = null
	hearth_light = null
	sea_window_open = false
	seating_spots.clear()
	core_cat_bowls.clear()
	outdoors_summary.clear()
	door_nav_links.clear()
	active_cat_anchors.clear()
	active_cat_hazards.clear()
	for c in get_children():
		remove_child(c)
		c.free()

func load_world_def(world_id: String) -> Dictionary:
	var def_path = "res://assets/data/worlds/" + world_id + ".json"
	assert(FileAccess.file_exists(def_path), "Missing world JSON in res://assets/data/worlds/: " + def_path)
	var def = JSON.parse_string(FileAccess.get_file_as_string(def_path))
	assert(def is Dictionary, "Invalid world JSON: " + def_path)
	return def

func _load_tex_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			return loaded
	if FileAccess.file_exists(res_path):
		var bytes = FileAccess.get_file_as_bytes(res_path)
		var img = Image.new()
		var err = ERR_FILE_UNRECOGNIZED
		if res_path.ends_with(".png"):
			err = img.load_png_from_buffer(bytes)
		elif res_path.ends_with(".jpg") or res_path.ends_with(".jpeg"):
			err = img.load_jpg_from_buffer(bytes)
		if err == OK:
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null

func mount_world(world_id: String, offset: Vector3 = Vector3.ZERO, yaw: float = 0.0, scale_s: float = 1.0, skip_terrain: bool = false, layout_variant: String = "default") -> Dictionary:
	var def: Dictionary = load_world_def(world_id)
	if str(def.get("kind", "modular")) == "monolithic_glb":
		return _mount_monolithic_world(world_id, def, offset, yaw, scale_s)
	return _mount_modular_world(world_id, def, offset, yaw, scale_s, skip_terrain, layout_variant)

func _space_requested() -> bool:
	return "--g12-space" in OS.get_cmdline_user_args() and RenderingServer.get_current_rendering_method() == "forward_plus"

func mount_town() -> Dictionary:
	var layout := TownScript.definition()
	var home: Dictionary = layout["buildings"][0]
	var cottage := mount_world(home["templateId"])
	town = TownScript.new()
	town.name = "CoastalTown"
	town.sea_art_a02_enabled = sea_art_a02_enabled
	add_child(town)
	town.g33b_shops_enabled = g33b_shops_enabled
	town.setup(cottage, lighting, _sample_existing_bed_height, g23_town_enabled, g23_r01_enabled)
	town.mount_verge(cottage["node"], sample_bed_height)
	town.mount_headland_trees(library)
	if g23_town_enabled:
		for group in town.production["retiredPanoramaGroups"]:
			for node in cottage["node"].find_children(str(group) + "*", "MeshInstance3D", true, false):
				node.hide()
	else:
		_apply_town_scenery_cut(cottage["node"], layout.get("legacySceneryCut", {}))
	town.ocean = cottage_ocean_material
	if g22_boating_enabled and reef_water != null and reef_water.g20_stream != null:
		town.boat = CoastalBoatScript.new()
		town.boat.name = "CoastalBoat"
		town.add_child(town.boat)
		town.boat.setup(town, self)
	if g29_bicycle_enabled:
		town.bicycle = CoastalBicycleScript.new()
		town.bicycle.name = "CoastalBicycle"
		town.add_child(town.bicycle)
		town.bicycle.setup(town, self)
	for original in layout["buildings"].slice(1):
		var template_id: String = original["templateId"]
		var instance_id: String = original["instanceId"]
		var def := load_world_def(template_id)
		if g23_r01_enabled and original.has("siteRelocations"):
			_retain_cottage_site_planting(original, def)
		var building: Dictionary = town.place_relocated_shop(original, def)
		for relocation in building.get("siteRelocations", []):
			for item in def["instances"]:
				if item["asset"] == relocation["asset"] and TownScript.vector(item["at"]).is_equal_approx(TownScript.vector(relocation["from"])):
					item["at"] = relocation["to"]
					item["terrainSeating"] = relocation.get("terrainSeating", {})
		var record := _mount_modular_world(template_id, def, TownScript.vector(building["at"]),
			float(building["yaw"]), 1.0, true, "default", instance_id)
		town.records[instance_id] = record
		town.build_relocated_shop_access(building, record)
		town.add_building_sign(instance_id, "海边咖啡馆" if building["role"] == "cafe" else "海边杂货铺",
			Vector3(float(def["region"]["portal"][0]),2.60,2.57))
	town.mount_production_buildings()
	for spec in town.correction.get("seats", []):
		var seat: Dictionary = spec.duplicate()
		for key in ["anchor", "sitEye", "lookAt", "standPos"]:
			var at: Vector3 = town.local_to_world(seat.building, TownScript.vector(seat[key]))
			seat[key] = [at.x, at.y, at.z]
		seating_spots.append(seat)
	for id in town.production_buildings:
		var lot: Dictionary = town.production_buildings[id]
		_mount_fixed_fixtures(lot.node, lot.spec.get("fixtures", []), id)
	_configure_town_rain_shelter()
	if _space_requested():
		space_budget = SpaceBudget.new()
		town.add_child(space_budget)
		for instance_id in town.records:
			var rec: Dictionary = town.records[instance_id]
			space_budget.install_space(instance_id, rec.node, rec.def.region, rec.static_shell)
		space_budget.set_active(true)
	if g24_coast_life_enabled:
		coast_life = CoastLifeScript.new()
		coast_life.name = "G24CoastLife"
		add_child(coast_life)
		coast_life.setup(self, library, cottage_ocean_material)
	if g25_sea_life_enabled:
		sea_life = SeaLifeScript.new()
		sea_life.name = "G25SeaLife"
		add_child(sea_life)
		sea_life.setup(self)
	if g26_reef_habitat_enabled:
		reef_habitat = ReefHabitatScript.new()
		reef_habitat.name = "G26ReefHabitat"
		add_child(reef_habitat)
		reef_habitat.setup(self)
	if g28_wreck_interior_enabled:
		wreck_interior = WreckInteriorScript.new()
		wreck_interior.name = "G28WreckInterior"
		add_child(wreck_interior)
		wreck_interior.setup(self)
	if sea_art_a01_enabled:
		sea_art_a01 = SeaArtA01Script.new()
		sea_art_a01.name = "SeaArtA01"
		add_child(sea_art_a01)
		sea_art_a01.setup(self)
	if sea_art_a02_enabled:
		sea_art_a02 = SeaArtA02Script.new()
		sea_art_a02.name = "SeaArtA02"
		sea_art_a02.life_art_03_enabled = life_art_03_enabled
		sea_art_a02.life_art_03_flora_enabled = life_art_03_flora_enabled
		sea_art_a02.life_art_03_coral_enabled = life_art_03_coral_enabled
		add_child(sea_art_a02)
		sea_art_a02.setup(self)
	return cottage

func _retain_cottage_site_planting(original: Dictionary, definition: Dictionary) -> void:
	# These late v3 relocations belong to the cottage view, outside the shop shell.
	# Reject any retained olive/tree whose trunk or canopy intrudes into the private cottage interior
	# (cottage region X=[-12.85..0.0], Z=[-7.35..0.0]; olive canopy radius ~2.65 m).
	var old_frame := TownScript.frame(original)
	for placement in original.siteRelocations:
		for item in definition.instances:
			if item.asset != placement.asset or not TownScript.vector(item.at).is_equal_approx(TownScript.vector(placement.from)):
				continue
			var at := old_frame * TownScript.vector(placement.to)
			var is_tree := "olive" in str(item.asset) or "tree" in str(item.asset)
			var margin := 2.75 if is_tree else 0.45
			if at.x >= -12.85 - margin and at.x <= 0.0 + margin and at.z >= -7.35 - margin and at.z <= 0.0 + margin:
				break
			var node: Node3D = library.instantiate(item.asset, false, item.get("uvRepeat"))
			if node == null:
				break
			at.y = sample_bed_height(at.x, at.z) - float(placement.terrainSeating.embedM)
			node.position = at
			node.rotation.y = float(original.yaw) + float(item.get("yaw", 0.0))
			node.scale = Vector3.ONE * float(item.get("scale", 1.0))
			town.add_child(node)
			_set_asset_lod(node, item.get("lod", {}), false, item.get("uvRepeat"))
			_collect_foliage(node, at.x * 1.45 + at.z * 0.29)
			break

func _apply_town_scenery_cut(cottage: Node3D, spec: Dictionary) -> void:
	if spec.is_empty():
		return
	var bounds := AABB(TownScript.vector(spec["min"]), TownScript.vector(spec["max"]) - TownScript.vector(spec["min"]))
	var removed := 0
	# The legacy panorama groups a keeper's house and a second tower by
	# material. Strip only tower triangles from the assembled town.
	for node: MeshInstance3D in cottage.find_children(spec["group"] + "*", "MeshInstance3D", true, false):
		var relative := cottage.global_transform.affine_inverse() * node.global_transform
		var kept := ArrayMesh.new()
		for surface in node.mesh.get_surface_count():
			var arrays := node.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var source_indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if source_indices.is_empty():
				source_indices = PackedInt32Array(range(vertices.size()))
			var indices := PackedInt32Array()
			for i in range(0, source_indices.size(), 3):
				var center := (vertices[source_indices[i]] + vertices[source_indices[i+1]] + vertices[source_indices[i+2]]) / 3.0
				if not bounds.has_point(relative * center):
					for j in range(3):
						indices.append(source_indices[i+j])
				else:
					removed += 1
			if not indices.is_empty():
				arrays[Mesh.ARRAY_INDEX] = indices
				kept.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				kept.surface_set_material(kept.get_surface_count()-1, node.get_active_material(surface))
		if kept.get_surface_count() == 0:
			node.queue_free()
		else:
			node.mesh = kept
	cottage.set_meta("legacy_scenery_triangles_removed", removed)

func _configure_town_rain_shelter() -> void:
	var bounds := PackedVector4Array()
	var axes := PackedVector4Array()
	var canopies := PackedVector4Array()
	var canopy_axes := PackedVector4Array()
	var buildings := mounted_buildings.duplicate()
	if g23_town_enabled:
		for building in town.production_buildings.values():
			if building.spec.get("interior", false):
				buildings.push_front(building)
	for building in buildings:
		if building["node"].name == "cottage_a87_phase1":
			continue
		var root: Node3D = building["node"]
		var volume: Dictionary = building["def"]["region"]
		var minimum := TownScript.vector(volume["min"])
		var maximum := TownScript.vector(volume["max"])
		var roof := (maximum - minimum) * 0.5
		var anchor := root.to_global((maximum + minimum) * 0.5)
		var roof_top := float(volume.get("rainRoofHeight", maximum.y))
		var eaves := float(volume.get("rainRoofEaves", 0.08))
		bounds.append(Vector4(anchor.x, anchor.z, roof.x + eaves, roof.z + eaves))
		axes.append(Vector4(cos(root.rotation.y), sin(root.rotation.y),
			root.to_global(Vector3.UP * roof_top).y, root.global_position.y))
		if volume.has("canopy"):
			var canopy: Array = volume["canopy"]
			var north := Vector2(canopy[0][0],canopy[0][1])
			var south := Vector2(canopy[1][0],canopy[1][1])
			var middle := (north+south)*0.5
			var extent := (south-north)*0.5
			var center := root.to_global(Vector3(middle.x,0,middle.y))
			var canopy_bound := Vector4(center.x,center.z,extent.x,extent.y)
			var canopy_axis := Vector4(cos(root.rotation.y),sin(root.rotation.y),center.y+float(canopy[2]),center.y)
			if g23_town_enabled:
				canopies.append(canopy_bound)
				canopy_axes.append(canopy_axis)
			else:
				bounds.append(canopy_bound)
				axes.append(canopy_axis)
	bounds.append_array(canopies)
	axes.append_array(canopy_axes)
	var count := mini(bounds.size(),4)
	bounds.resize(4)
	axes.resize(4)
	rain_drops_mat.set_shader_parameter("district_roof_bounds",bounds)
	rain_drops_mat.set_shader_parameter("district_roof_axes",axes)
	rain_drops_mat.set_shader_parameter("district_roof_count",count)

func _mount_monolithic_world(world_id: String, def: Dictionary, offset: Vector3, yaw: float, scale_s: float) -> Dictionary:
	var bld_root = Node3D.new()
	bld_root.name = world_id
	bld_root.position = offset
	bld_root.rotation.y = yaw
	bld_root.scale = Vector3.ONE * scale_s
	add_child(bld_root)

	is_cottage_active = true
	seating_spots = def.get("seating", []).duplicate(true)
	if def.has("seaWindowInteractive"):
		var sw = def["seaWindowInteractive"]
		var swa = sw["anchor"]
		sea_window_anchor = Vector3(float(swa[0]), float(swa[1]), float(swa[2]))
		sea_window_open = bool(sw.get("startOpen", false))

	var fixture_emissives: Array = []
	var glb_root = library.load_monolithic_world_glb(str(def["glbResPath"]), fixture_emissives)
	bld_root.add_child(glb_root)
	cottage_glb_root = glb_root
	lighting.register_fixture_emissives(fixture_emissives)

	if reef_enabled:
		var reef_candidate = ReefWaterScript.new()
		reef_candidate.g20_coast_mode = g20_coast_enabled
		reef_candidate.g34b_crab_burrow = g34b_marine_ecology_enabled
		reef_candidate.perf_render_01_vis_enabled = perf_render_01_vis_enabled
		bld_root.add_child(reef_candidate)
		if reef_candidate.setup(lighting):
			reef_water = reef_candidate
		else:
			reef_candidate.queue_free()
			push_warning("Reef Canyon assets unavailable. The existing shore stays in safe-wading mode.")

	# 1. Build HeightMapShape3D sloped terrain + interior/porch floor slab + steps ramp
	_build_cottage_terrain_and_floor_colliders(bld_root, def)

	# 2. Apply E2 coastal terrain tri-blend PBR shader & E3 rain-window shader on Casement glass
	_apply_cottage_environment_shaders(glb_root)

	# 3. Build E1 coastal ocean (A7 5-wave + bathymetry + wind-waves ripples + organic foam)
	_build_cottage_ocean(bld_root, def)

	# 4. Build E1 GPU 3D rain streaks (analytical cottage roof + porch occlusion)
	_build_cottage_rain(bld_root)

	# 5. Mount E2 A8 outdoor vegetation/rocks/olives/steps via MultiMeshInstance3D
	_mount_outdoors_a8(bld_root, def)

	# 6. Build all survey.json wall & furniture colliders (layer 1)
	var col_body = StaticBody3D.new()
	col_body.name = "CottageWallColliders"
	col_body.collision_layer = 1
	col_body.collision_mask = 0
	col_body.set_meta("surface_type", "wall")
	bld_root.add_child(col_body)
	var fy = float(def.get("floorY", 2.68))
	for rect in def.get("colliders", []):
		var x0 = float(rect[0]); var x1 = float(rect[1])
		var z0 = float(rect[2]); var z1 = float(rect[3])
		var dx = max(0.05, abs(x1 - x0))
		var dz = max(0.05, abs(z1 - z0))
		var is_wall_slab = (dx < 0.30 or dz < 0.30)
		var h = 2.95 if is_wall_slab else 0.72
		var cs = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(dx, h, dz)
		cs.shape = box
		cs.position = Vector3((x0 + x1) * 0.5, fy + h * 0.5, (z0 + z1) * 0.5)
		col_body.add_child(cs)

	# 7. Tag cottage tabletops/counters/desks/benches as Layer-2 support surfaces
	_add_cottage_support_surface_colliders(glb_root)

	# 8. Hook BOTH interactive doors with ALWAYS-ENABLED real leaf-position collision!
	_setup_cottage_doors(bld_root, glb_root, def.get("doors", []))

	# 8b. Build native Godot NavigationRegion3D + door-linked NavigationLink3D for reusable animal companions!
	_build_cottage_navigation(bld_root, def)

	# 9. Build E3 Layered Hearth Fireplace (7-tongue flame + rising embers + warm light, H toggle)
	if def.has("hearth"):
		_build_cottage_hearth(bld_root, def["hearth"])

	_mount_fixed_fixtures(bld_root, def.get("fixtures", []), world_id)

	# 11. Per-room Box-Projected ReflectionProbes (unified public probe contract) + optional VoxelGI
	var probes: Array = []
	for rm in def.get("rooms", []):
		var rmin = Vector3(float(rm["min"][0]), float(rm["min"][1]), float(rm["min"][2]))
		var rmax = Vector3(float(rm["max"][0]), float(rm["max"][1]), float(rm["max"][2]))
		var rc = (rmin + rmax) * 0.5
		var rs = (rmax - rmin)
		var probe = _create_room_reflection_probe(world_id + "_" + str(rm["id"]) + "_ReflProbe", rc, rs + Vector3(0.2, 0.25, 0.2), bool(rm.get("windowless", false)))
		bld_root.add_child(probe)
		lighting.register_reflection_probe(probe)
		probes.append(probe)

	var reg = def["region"]
	var rmin_all = Vector3(float(reg["min"][0]), float(reg["min"][1]), float(reg["min"][2]))
	var rmax_all = Vector3(float(reg["max"][0]), float(reg["max"][1]), float(reg["max"][2]))
	var vgi = VoxelGI.new()
	vgi.name = world_id + "_VoxelGI"
	vgi.position = (rmin_all + rmax_all) * 0.5
	vgi.size = (rmax_all - rmin_all) + Vector3(1.2, 1.2, 1.2)
	vgi.subdiv = VoxelGI.SUBDIV_128
	vgi.visible = false
	bld_root.add_child(vgi)
	lighting.register_voxel_gi(vgi)

	var static_shell: Array = []
	for prefix: String in def.get("fixedShellPrefixes", []) if _space_requested() else []:
		static_shell.append_array(glb_root.find_children(prefix + "*", "MeshInstance3D", true, false))
	var rec = {
		"id": world_id,
		"static_shell": static_shell,
		"layout": "default",
		"node": bld_root,
		"def": def,
		"offset": offset,
		"instanceCount": 1,
		"reflProbes": probes,
		"voxelGI": vgi,
		"outdoorsSummary": outdoors_summary,
	}
	mounted_buildings.append(rec)
	return rec

func _build_cottage_terrain_and_floor_colliders(bld_root: Node3D, def: Dictionary) -> void:
	var terr: Dictionary = def["terrain"]
	var fy = float(def.get("floorY", 2.68))
	safe_wade_min_bed_y = float(terr.get("safeWadeMinBedY", -0.18))

	var hpath = str(terr["heightFile"])
	if FileAccess.file_exists(hpath):
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(hpath)
		var g = terr["grid"] # [xmin, xmax, ymin, ymax, nx, ny]
		height_grid = g
		var xmin = float(g[0]); var xmax = float(g[1])
		var ymin = float(g[2]); var ymax = float(g[3])
		var nx = int(g[4]); var ny = int(g[5])
		var floats: PackedFloat32Array = raw.to_float32_array()
		if floats.size() == nx * ny:
			height_samples = floats
			var map_data := PackedFloat32Array()
			var collision_width: int = nx if reef_water == null else int(reef_water.survey["cottageCutColumn"]) + 1
			map_data.resize(collision_width * ny)
			for iz in range(ny):
				var by_idx = (ny - 1) - iz
				for ix in range(collision_width):
					map_data[iz * collision_width + ix] = floats[by_idx * nx + ix]
			var hm = HeightMapShape3D.new()
			hm.map_width = collision_width
			hm.map_depth = ny
			hm.map_data = map_data
			var tbody = StaticBody3D.new()
			tbody.name = "CoastalTerrainCollider"
			tbody.collision_layer = 3
			tbody.collision_mask = 0
			tbody.set_meta("surface_type", "terrain")
			var tcs = CollisionShape3D.new()
			tcs.shape = hm
			var sx = (xmax - xmin) / float(nx - 1)
			var sz = (ymax - ymin) / float(ny - 1)
			tcs.scale = Vector3(sx, 1.0, sz)
			tcs.position = Vector3(xmin + float(collision_width - 1) * sx * 0.5, 0.0, -(ymin + ymax) * 0.5)
			tbody.add_child(tcs)
			bld_root.add_child(tbody)

	var hw = terr["houseRectBlenderXY"]
	var fbody = StaticBody3D.new()
	fbody.name = "CottageInteriorFloor"
	fbody.collision_layer = 3
	fbody.collision_mask = 0
	fbody.set_meta("surface_type", "floor")
	var fcs = CollisionShape3D.new()
	var fbox = BoxShape3D.new()
	fbox.size = Vector3((float(hw[1]) - float(hw[0])) + 0.20, 0.24, (float(hw[3]) - float(hw[2])) + 0.20)
	fcs.shape = fbox
	fcs.position = Vector3((float(hw[0]) + float(hw[1])) * 0.5, fy - 0.12, -(float(hw[2]) + float(hw[3])) * 0.5)
	fbody.add_child(fcs)
	bld_root.add_child(fbody)

	var pw = terr["porchRectBlenderXY"]
	var pbody = StaticBody3D.new()
	pbody.name = "CottagePorchDeck"
	pbody.collision_layer = 3
	pbody.collision_mask = 0
	pbody.set_meta("surface_type", "porch")
	var pcs = CollisionShape3D.new()
	var pbox = BoxShape3D.new()
	pbox.size = Vector3(float(pw[1]) - float(pw[0]), 0.24, float(pw[3]) - float(pw[2]))
	pcs.shape = pbox
	pcs.position = Vector3((float(pw[0]) + float(pw[1])) * 0.5, fy - 0.12, -(float(pw[2]) + float(pw[3])) * 0.5)
	pbody.add_child(pcs)
	bld_root.add_child(pbody)

	var rbody = StaticBody3D.new()
	rbody.name = "CottagePorchStepsRamp"
	rbody.collision_layer = 3
	rbody.collision_mask = 0
	rbody.set_meta("surface_type", "porch")
	var rcs = CollisionShape3D.new()
	var rbox = BoxShape3D.new()
	rbox.size = Vector3(1.60, 0.16, 0.90)
	rcs.shape = rbox
	rcs.position = Vector3(-6.61, fy - 0.18, 3.38)
	rcs.rotation.x = atan(0.34)
	rbody.add_child(rcs)
	bld_root.add_child(rbody)

func sample_bed_height(wx: float, wz: float) -> float:
	if is_instance_valid(town) and town.upland != null:
		return town.supported_height(wx, wz)
	return _sample_existing_bed_height(wx, wz)

func _sample_existing_bed_height(wx: float, wz: float) -> float:
	if g20_coast_enabled and reef_water != null and reef_water.g20_stream != null:
		if wx > float(reef_water.survey["seamX"]) or wz < -71.0 or wz > 38.0:
			return reef_water.g20_stream.sample_world_height(wx, wz)
	if height_samples.is_empty() or height_grid.size() < 6:
		return 1.0
	var bx = wx
	var by = -wz
	var xmin = float(height_grid[0]); var xmax = float(height_grid[1])
	var ymin = float(height_grid[2]); var ymax = float(height_grid[3])
	var nx = int(height_grid[4]); var ny = int(height_grid[5])
	if bx < xmin or bx > xmax or by < ymin or by > ymax:
		return -5.0
	var gx = clamp((bx - xmin) / (xmax - xmin) * float(nx - 1), 0.0, float(nx - 1) - 0.001)
	var gy = clamp((by - ymin) / (ymax - ymin) * float(ny - 1), 0.0, float(ny - 1) - 0.001)
	var ix = int(gx); var iy = int(gy)
	var fx = gx - float(ix); var fy = gy - float(iy)
	var a = height_samples[iy * nx + ix]
	var b = height_samples[iy * nx + ix + 1]
	var c = height_samples[(iy + 1) * nx + ix + 1]
	var d = height_samples[(iy + 1) * nx + ix]
	if fx >= fy:
		return a + fx * (b - a) + fy * (c - b)
	return a + fx * (c - d) + fy * (d - a)

func is_deep_water_pos(pos: Vector3) -> bool:
	if not is_cottage_active or height_samples.is_empty():
		return false
	# Inside house or on porch is always dry
	if pos.x >= -13.5 and pos.x <= 0.5 and pos.z >= -8.0 and pos.z <= 3.8 and pos.y >= 2.0:
		return false
	var bed_y = sample_bed_height(pos.x, pos.z)
	return bed_y < safe_wade_min_bed_y

func is_player_indoors(pos: Vector3) -> bool:
	if town != null:
		return town.building_at(pos) != ""
	if is_cottage_active:
		return pos.x >= -12.95 and pos.x <= 0.10 and pos.z >= -7.45 and pos.z <= 0.08 and pos.y >= 2.2 and pos.y <= 6.2
	for b in mounted_buildings:
		var def: Dictionary = b["def"]
		if def.has("region"):
			var off: Vector3 = b["offset"]
			var rmin = def["region"]["min"]
			var rmax = def["region"]["max"]
			if pos.x >= off.x + float(rmin[0]) and pos.x <= off.x + float(rmax[0]) and pos.z >= off.z + float(rmin[2]) and pos.z <= off.z + float(rmax[2]):
				return true
	return false

func _build_cottage_ocean(bld_root: Node3D, def: Dictionary) -> void:
	var terr: Dictionary = def["terrain"]
	var g = terr["grid"]
	var xmin = float(g[0]); var xmax = float(g[1])
	var ymin = float(g[2]); var ymax = float(g[3])
	var nx = int(g[4]); var ny = int(g[5])
	var wl = float(terr.get("waterlineY", 0.034))

	# Build dense-near-shore / coarse-to-horizon coastal sea mesh.
	# In S2-B mode, extend smooth geometric tessellation out to 240 m so 3D FFT swells have real crests.
	var xs: Array = []
	var zs: Array = []
	if ocean_s2b_enabled:
		xs = [-260.0, -90.0, -45.0]
		var x := -28.0
		while x < 6.0:
			xs.append(x)
			x += 1.25
		x = 6.0
		while x <= 64.0:
			xs.append(x)
			x += 0.80
		x = 65.2
		while x <= 128.0:
			xs.append(x)
			x += 1.35
		var step_x := 2.0
		x = 130.0
		while x <= 260.0:
			xs.append(x)
			step_x = minf(step_x * 1.10, 8.5)
			x += step_x
		for extra_x in [280.0, 310.0, 350.0, 395.0, 440.0]:
			xs.append(extra_x)

		zs = [-380.0, -180.0, -105.0]
		var z := -74.0
		while z < -36.0:
			zs.append(z)
			z += 2.2
		z = -36.0
		while z <= 36.0:
			zs.append(z)
			z += 0.90
		z = 38.2
		while z <= 112.0:
			zs.append(z)
			z += 2.4
		for extra_z in [145.0, 195.0, 265.0, 345.0, 420.0]:
			zs.append(extra_z)
	else:
		xs = [-300.0, -90.0, -48.0]
		var x = -34.0
		while x <= 62.0:
			xs.append(x)
			x += 0.85
		for extra_x in [72.0, 92.0, 122.0, 165.0, 225.0, 310.0, 440.0]:
			xs.append(extra_x)

		zs = [-420.0, -140.0, -72.0]
		var z = -60.0
		while z <= 44.0:
			zs.append(z)
			z += 0.90
		for extra_z in [54.0, 74.0, 108.0, 158.0, 230.0, 320.0, 420.0]:
			zs.append(extra_z)

	var nx_m = xs.size()
	var nz_m = zs.size()
	var verts := PackedVector3Array()
	verts.resize(nx_m * nz_m)
	var idx = 0
	for zi in range(nz_m):
		var zv = float(zs[zi])
		for xi in range(nx_m):
			verts[idx] = Vector3(float(xs[xi]), wl, zv)
			idx += 1

	var indices := PackedInt32Array()
	indices.resize((nx_m - 1) * (nz_m - 1) * 6)
	var ii = 0
	for zi in range(nz_m - 1):
		for xi in range(nx_m - 1):
			var p = zi * nx_m + xi
			var nxt = p + nx_m
			indices[ii] = p; indices[ii + 1] = nxt + 1; indices[ii + 2] = nxt
			indices[ii + 3] = p; indices[ii + 4] = p + 1; indices[ii + 5] = nxt + 1
			ii += 6

	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var am = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var use_oa01_variant: bool = ocean_s2b_enabled and ocean_art_01_enabled
	var sh: Shader = load("res://shaders/coastal_ocean_oa01.gdshader" if use_oa01_variant else "res://shaders/coastal_ocean.gdshader")
	var sm = ShaderMaterial.new()
	sm.shader = sh
	if ocean_s2b_enabled:
		sm.render_priority = -3
	sm.set_shader_parameter("survey", Vector4(xmin, ymin, xmax, ymax))
	sm.set_shader_parameter("waterline_y", wl)
	sm.set_shader_parameter("s2b_optics_weight", 1.0 if ocean_s2b_enabled else 0.0)
	sm.set_shader_parameter("oa01_optics_weight", 1.0 if use_oa01_variant else 0.0)
	if reef_water != null:
		sm.set_shader_parameter("reef_seam_x", float(reef_water.survey["seamX"]))

	# Upload raw float32 bathymetry directly to GPU FORMAT_RF texture
	if g20_coast_enabled and reef_water != null and reef_water.g20_stream != null:
		reef_water.g20_stream.apply_bathymetry_to_ocean(sm)
	else:
		var hpath = str(terr["heightFile"])
		if FileAccess.file_exists(hpath):
			var raw = FileAccess.get_file_as_bytes(hpath)
			if raw.size() == nx * ny * 4:
				var himg = Image.create_from_data(nx, ny, false, Image.FORMAT_RF, raw)
				var htex = ImageTexture.create_from_image(himg)
				sm.set_shader_parameter("heights", htex)

	var rtex = _load_tex_safe("res://assets/textures/wind-waves.png")
	if rtex != null:
		sm.set_shader_parameter("ripples", rtex)

	var sea_mi = MeshInstance3D.new()
	sea_mi.name = "CoastalOceanA7"
	sea_mi.mesh = am
	sea_mi.material_override = sm
	sea_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	sea_mi.extra_cull_margin = 16.0
	bld_root.add_child(sea_mi)
	ocean_mesh = sea_mi
	cottage_ocean_material = sm
	lighting.register_ocean_material(sm)
	if ocean_s2b_enabled:
		var s2b_script := preload("res://scripts/ocean_s2b.gd")
		ocean_s2b = s2b_script.new()
		ocean_s2b.name = "OceanS2BController"
		bld_root.add_child(ocean_s2b)
		var fft_sz := 256 if ocean_s2b_256 else 128
		var fft_casc := 3 if ocean_s2b_256 else 2
		ocean_s2b.setup(sm, sea_mi, wl, fft_sz, fft_casc, 30.0)
		if reef_water != null and is_instance_valid(reef_water):
			reef_water.ocean_s2b_ctrl = ocean_s2b
		if lighting != null:
			ocean_s2b.set_weather(lighting.current_weather)

func _apply_cottage_environment_shaders(glb_root: Node3D) -> void:
	var terrain_sh: Shader = load("res://shaders/coastal_terrain.gdshader")
	var rw_sh: Shader = load("res://shaders/rain_window.gdshader")
	var t_grass = _load_tex_safe("res://assets/textures/grass.jpg")
	var t_sand = _load_tex_safe("res://assets/textures/sand.jpg")
	var t_trail = _load_tex_safe("res://assets/textures/trail.jpg")
	var t_snorm = _load_tex_safe("res://assets/textures/sand-normal.jpg")
	var t_glight = _load_tex_safe("res://assets/textures/ground-light.png")

	var rw_mat = ShaderMaterial.new()
	rw_mat.shader = rw_sh
	rw_mat.render_priority = -2 # Always render exterior window glass BEHIND interior sheer curtains!
	rw_mat.set_shader_parameter("rain_amount", 0.0)
	rw_mat.set_shader_parameter("mist_amount", 0.0)
	rw_mat.set_shader_parameter("interior_glow_strength", 0.0)
	lighting.register_rain_window_material(rw_mat)
	_cottage_stone_ref_mat = null

	var stack: Array = [glb_root]
	while not stack.is_empty():
		var node = stack.pop_back()
		if node is MeshInstance3D and node.mesh != null:
			var nm_low = node.name.to_lower()
			if reef_water != null and "far meadow" in nm_low:
				reef_water.join_apron(node, false)
			elif reef_water != null and g20_coast_enabled and "cove and intertidal" in nm_low:
				reef_water.join_apron(node, true)
			var scount = node.mesh.get_surface_count()
			for si in range(scount):
				var smat = node.get_active_material(si)
				var mname = smat.resource_name.to_lower() if smat != null else ""
				if mname == "ground" or ("cove and intertidal" in nm_low and "ground" in nm_low):
					var tmat = ShaderMaterial.new()
					tmat.shader = terrain_sh
					if reef_water != null:
						tmat.set_shader_parameter("reef_seam_x", float(reef_water.survey["seamX"]))
					if smat is StandardMaterial3D and smat.albedo_texture != null:
						tmat.set_shader_parameter("base_map", smat.albedo_texture)
						tmat.set_shader_parameter("has_base_map", 1.0)
					else:
						tmat.set_shader_parameter("has_base_map", 0.0)
					if t_grass: tmat.set_shader_parameter("grass_tile", t_grass)
					if t_sand: tmat.set_shader_parameter("sand_tile", t_sand)
					if t_trail: tmat.set_shader_parameter("trail_tile", t_trail)
					if t_snorm: tmat.set_shader_parameter("sand_normal", t_snorm)
					if t_glight: tmat.set_shader_parameter("ground_light", t_glight)
					tmat.set_shader_parameter("rain_wetness", 0.0)
					node.set_surface_override_material(si, tmat)
					lighting.register_terrain_material(tmat)
				elif "casement glass" in mname or "casement glass" in nm_low:
					node.set_surface_override_material(si, rw_mat)
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				elif smat is StandardMaterial3D:
					if "curtain" in nm_low or "curtain" in mname or "sheer" in mname:
						var cdup: StandardMaterial3D = smat.duplicate()
						cdup.render_priority = 4 # Always draw interior sheer curtains IN FRONT of exterior rain glass!
						node.set_surface_override_material(si, cdup)
					if mname == "footing" and _cottage_stone_ref_mat == null:
						_cottage_stone_ref_mat = smat
					# Prevent thin translucent cloth/glass lampshades from casting harsh self-shadow stripes
					if "shade" in mname or "shade" in nm_low or ("lamp" in nm_low and ("bedside" in nm_low or "table" in nm_low or "reading" in nm_low)):
						node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					# Guarantee zero accidental night glow on non-lamp foliage / wood / props
					if not ("lamp" in mname or "bulb" in mname or "shade" in mname or "window light" in mname or "candle" in mname or "ember" in mname):
						if smat.emission_enabled and smat.emission_energy_multiplier > 0.0:
							var dup = smat.duplicate()
							dup.emission_enabled = false
							dup.emission_energy_multiplier = 0.0
							node.set_surface_override_material(si, dup)
		for c in node.get_children():
			stack.append(c)

func _mount_outdoors_a8(bld_root: Node3D, def: Dictionary) -> void:
	var data_path = str(def.get("outdoorsDataResPath", ""))
	if data_path == "" or not FileAccess.file_exists(data_path):
		return
	var odata = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not (odata is Dictionary):
		return
	var glb_path = str(odata.get("glbResPath", ""))
	if glb_path == "":
		return

	var tmp_em: Array = []
	var proto_root = library.load_monolithic_world_glb(glb_path, tmp_em)
	if proto_root == null:
		return

	# Collect prototypes by node name
	var protos: Dictionary = {} # nodeName -> Array[MeshInstance3D]
	var stack: Array = [proto_root]
	while not stack.is_empty():
		var n = stack.pop_back()
		if n is MeshInstance3D and n.mesh != null:
			protos[n.name] = n
		for c in n.get_children():
			stack.append(c)

	var scans_path := "res://assets/town/g11a-coast-scans.glb"
	var coast_scans: Node3D = library.load_monolithic_world_glb(scans_path, []) if ResourceLoader.exists(scans_path) else null
	if coast_scans != null:
		for scan in coast_scans.find_children("*", "MeshInstance3D", true, false):
			protos["G11_" + str(scan.name).to_lower()] = scan

	var out_container = Node3D.new()
	out_container.name = "OutdoorsA8_MultiMesh"
	bld_root.add_child(out_container)
	cottage_outdoors_node = out_container

	var node_map: Dictionary = odata.get("nodeMap", {})
	var instances: Dictionary = odata.get("instances", {})
	var total_instances = 0
	var categories_mounted = 0

	var no_shadow_cats = ["grass-a", "grass-b", "grass-mat", "daisies", "ivy"]

	for cat in instances.keys():
		var mats: Array = instances[cat]
		if mats.is_empty():
			continue
		var target_name = str(node_map.get(cat, ""))
		var updated_scan: MeshInstance3D = protos.get("G11_" + ("boulder" if cat == "weathered" else str(cat))) if cat in ["weathered", "ledge"] else null
		var proto: MeshInstance3D = updated_scan if updated_scan != null else protos.get(target_name, null)
		if proto == null:
			# Try prefix match if GLB exporter normalized spaces/dots
			for pname in protos.keys():
				if pname.replace("_", " ").to_lower() == target_name.replace("_", " ").to_lower():
					proto = protos[pname]
					break
		if proto == null or proto.mesh == null:
			continue

		var mesh_copy: Mesh = proto.mesh
		if updated_scan == null:
			mesh_copy = proto.mesh.duplicate(true)
			_sanitize_outdoor_mesh_materials(mesh_copy, cat)

		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh_copy
		mm.instance_count = mats.size()
		for i in range(mats.size()):
			var placement := _mat16_to_transform(mats[i])
			if g23_town_enabled and cat in ["ledge", "weathered"] and reef_water != null:
				var at := bld_root.to_global(placement.origin)
				if at.x > float(reef_water.survey["seamX"]) and at.z < -28.0:
					var bed := sample_bed_height(at.x, at.z)
					if at.y - bed > 0.45:
						placement.origin.y += bed - at.y - 0.14
			mm.set_instance_transform(i, placement)

		var mmi = MultiMeshInstance3D.new()
		mmi.name = "A8_MM_" + str(cat)
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if (cat in no_shadow_cats) else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC if perf_render_01_gi_enabled else GeometryInstance3D.GI_MODE_STATIC
		out_container.add_child(mmi)
		total_instances += mats.size()
		categories_mounted += 1

	# Mount A8 olive trees (replacing legacy cove olive silhouettes cleanly!)
	var olives: Array = odata.get("olives", [])
	var olive_proto: MeshInstance3D = protos.get("A8 olive-near", null)
	if olive_proto == null:
		for pname in protos.keys():
			if "olive-near" in pname.to_lower() or "olive_near" in pname.to_lower():
				olive_proto = protos[pname]
				break
	if olive_proto != null and not olives.is_empty():
		var omesh: Mesh = olive_proto.mesh.duplicate(true)
		_sanitize_outdoor_mesh_materials(omesh, "olive")
		var omm = MultiMesh.new()
		omm.transform_format = MultiMesh.TRANSFORM_3D
		omm.mesh = omesh
		omm.instance_count = olives.size()
		for i in range(olives.size()):
			omm.set_instance_transform(i, _mat16_to_transform(olives[i]["matrix"]))
		var ommi = MultiMeshInstance3D.new()
		ommi.name = "A8_MM_olives"
		ommi.multimesh = omm
		ommi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		ommi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC if perf_render_01_gi_enabled else GeometryInstance3D.GI_MODE_STATIC
		out_container.add_child(ommi)
		total_instances += olives.size()
		categories_mounted += 1

	proto_root.free()
	if coast_scans != null:
		coast_scans.free()
	outdoors_summary = {
		"categories": categories_mounted,
		"totalInstances": total_instances,
		"olives": olives.size(),
	}

func _mat16_to_transform(m: Array) -> Transform3D:
	var bx = Vector3(float(m[0]), float(m[1]), float(m[2]))
	var by = Vector3(float(m[4]), float(m[5]), float(m[6]))
	var bz = Vector3(float(m[8]), float(m[9]), float(m[10]))
	var org = Vector3(float(m[12]), float(m[13]), float(m[14]))
	return Transform3D(Basis(bx, by, bz), org)

func _sanitize_outdoor_mesh_materials(mesh: Mesh, cat: String) -> void:
	var t_snorm = _load_tex_safe("res://assets/textures/sand-normal.jpg")
	var t_trail = _load_tex_safe("res://assets/textures/trail.jpg")
	for si in range(mesh.get_surface_count()):
		var mat = mesh.surface_get_material(si)
		if mat is StandardMaterial3D:
			var dup: StandardMaterial3D = mat.duplicate()
			var mname = dup.resource_name.to_lower()
			dup.emission_enabled = false
			dup.emission_energy_multiplier = 0.0
			dup.vertex_color_use_as_albedo = false
			dup.metallic_specular = 0.28
			if dup.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or dup.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
				dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				dup.alpha_scissor_threshold = 0.46
				dup.backlight_enabled = true
				dup.backlight = Color(0.075, 0.085, 0.035)
				dup.cull_mode = BaseMaterial3D.CULL_DISABLED
			# Keep Mediterranean olive/grass tones grounded (zero neon lime cast!)
			if cat.begins_with("grass"):
				dup.albedo_color = Color(0.76, 0.78, 0.62, 1.0)
				dup.roughness = 0.88
			elif cat in ["olive", "low-shrub", "ivy"] and ("leaf" in mname or "leaves" in mname or cat == "ivy"):
				dup.albedo_color = Color(0.76, 0.83, 0.72, 1.0)
				dup.roughness = 0.82
			elif cat in ["weathered", "ledge", "steps"] or "a8 reuse" in mname:
				# Replace A8 reuse placeholder white material with real weathered coastal stone/granite PBR!
				if _cottage_stone_ref_mat != null and _cottage_stone_ref_mat.albedo_texture != null:
					dup.albedo_texture = _cottage_stone_ref_mat.albedo_texture
					dup.normal_enabled = _cottage_stone_ref_mat.normal_enabled
					dup.normal_texture = _cottage_stone_ref_mat.normal_texture
					dup.uv1_scale = Vector3(2.2, 2.2, 2.2)
					dup.uv1_triplanar = true
				elif t_trail != null:
					dup.albedo_texture = t_trail
					dup.uv1_triplanar = true
					dup.uv1_scale = Vector3(0.9, 0.9, 0.9)
				if t_snorm != null and dup.normal_texture == null:
					dup.normal_enabled = true
					dup.normal_texture = t_snorm
					dup.normal_scale = 0.65
				if cat == "steps" or "granite" in mname:
					dup.albedo_color = Color(0.66, 0.63, 0.58, 1.0)
					dup.roughness = 0.86
				elif cat == "ledge" or "coast_rocks" in mname:
					dup.albedo_color = Color(0.45, 0.44, 0.42, 1.0)
					dup.roughness = 0.84
				else: # weathered coastal boulders
					dup.albedo_color = Color(0.54, 0.52, 0.48, 1.0)
					dup.roughness = 0.86
			mesh.surface_set_material(si, dup)

func _build_cottage_rain(bld_root: Node3D) -> void:
	var count = 2400
	var qm = QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	var sh: Shader = load("res://shaders/rain_drops.gdshader")
	rain_drops_mat = ShaderMaterial.new()
	rain_drops_mat.shader = sh
	rain_drops_mat.set_shader_parameter("rain_intensity", 0.0)
	if reef_water != null:
		rain_drops_mat.set_shader_parameter("min_precipitation_y", reef_water.waterline())

	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = qm
	mm.instance_count = count
	var rng = RandomNumberGenerator.new()
	rng.seed = 20260303
	for i in range(count):
		var seed_v = Vector3(rng.randf(), rng.randf(), rng.randf())
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, seed_v))

	rain_drops_node = MultiMeshInstance3D.new()
	rain_drops_node.name = "CoastalRain3D"
	rain_drops_node.multimesh = mm
	rain_drops_node.material_override = rain_drops_mat
	rain_drops_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain_drops_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	rain_drops_node.extra_cull_margin = 60.0
	rain_drops_node.visible = false
	bld_root.add_child(rain_drops_node)
	lighting.register_rain_system(rain_drops_node, rain_drops_mat)

func _build_cottage_hearth(bld_root: Node3D, hcfg: Dictionary) -> void:
	hearth_enabled = bool(hcfg.get("startOn", true))
	hearth_base_energy = float(hcfg.get("baseEnergy", 1.55))

	# 1. Exact A8.5 7-tongue layered flame geometry (6 cols x 9 rows per tongue, seed in COLOR.r)
	var tongues: Array = hcfg.get("tongues", [])
	var cols = 6
	var rows = 9
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	for t_idx in range(tongues.size()):
		var tg = tongues[t_idx]
		var tx = float(tg[0]); var tz = float(tg[1]); var ty = float(tg[2])
		var w = float(tg[3]); var h = float(tg[4]); var ang = float(tg[5])
		var seed_c = Color(float(t_idx + 1) / 10.0, 0.0, 0.0, 1.0)
		var base_v = verts.size()
		for j in range(rows + 1):
			for i in range(cols + 1):
				var u = float(i) / float(cols)
				var v = float(j) / float(rows)
				var rr = (u - 0.5) * w
				verts.append(Vector3(tx + rr * sin(ang), ty + v * h, tz + rr * cos(ang)))
				uvs.append(Vector2(u, v))
				colors.append(seed_c)
				if i > 0 and j > 0:
					var a = base_v + (j - 1) * (cols + 1) + i - 1
					indices.append(a); indices.append(a + 1); indices.append(a + cols + 2)
					indices.append(a); indices.append(a + cols + 2); indices.append(a + cols + 1)

	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var am = ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var fsh: Shader = load("res://shaders/hearth_fire.gdshader")
	hearth_fire_mat = ShaderMaterial.new()
	hearth_fire_mat.shader = fsh
	hearth_fire_mat.set_shader_parameter("intensity", 1.0 if hearth_enabled else 0.0)
	hearth_fire_mat.set_shader_parameter("night_boost", 0.65)

	hearth_fire_mesh = MeshInstance3D.new()
	hearth_fire_mesh.name = "HearthLayeredFlames"
	hearth_fire_mesh.mesh = am
	hearth_fire_mesh.material_override = hearth_fire_mat
	hearth_fire_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hearth_fire_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	bld_root.add_child(hearth_fire_mesh)
	lighting.register_hearth_material(hearth_fire_mat)

	# 2. Rising glowing embers (GPUParticles3D)
	var fc = hcfg["fireCenter"]
	hearth_embers = GPUParticles3D.new()
	hearth_embers.name = "HearthEmbers"
	hearth_embers.position = Vector3(float(fc[0]), float(fc[1]), float(fc[2]))
	hearth_embers.amount = 26
	hearth_embers.lifetime = 1.65
	hearth_embers.randomness = 0.45
	hearth_embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hearth_embers.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var pm = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.14, 0.04, 0.16)
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 22.0
	pm.initial_velocity_min = 0.22
	pm.initial_velocity_max = 0.52
	pm.gravity = Vector3(0.0, 0.08, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.15
	hearth_embers.process_material = pm
	var sm = SphereMesh.new()
	sm.radius = 0.008; sm.height = 0.016
	var em_mat = StandardMaterial3D.new()
	em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em_mat.albedo_color = Color(1.0, 0.56, 0.16, 1.0)
	sm.material = em_mat
	hearth_embers.draw_pass_1 = sm
	bld_root.add_child(hearth_embers)

	# 3. Warm flickering firebox light (single-state coupled with hearth_enabled; ZERO glow when OFF!)
	var la = hcfg["lightAt"]
	hearth_light = OmniLight3D.new()
	hearth_light.name = "HearthFireLight"
	hearth_light.position = Vector3(float(la[0]), float(la[1]), float(la[2]))
	hearth_light.light_color = Color.html(str(hcfg.get("color", "#ff8d3b")))
	hearth_light.omni_range = float(hcfg.get("range", 7.5))
	hearth_light.omni_attenuation = 2.1
	hearth_light.light_indirect_energy = 0.55
	hearth_light.light_size = 0.10
	hearth_light.shadow_enabled = true
	hearth_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID if energy_opt_enabled else OmniLight3D.SHADOW_CUBE
	hearth_light.shadow_bias = 0.012
	hearth_light.shadow_normal_bias = 0.45
	bld_root.add_child(hearth_light)

	set_hearth_enabled(hearth_enabled)

func set_hearth_enabled(enabled: bool) -> void:
	hearth_enabled = enabled
	if hearth_fire_mesh != null and is_instance_valid(hearth_fire_mesh):
		hearth_fire_mesh.visible = enabled
	if hearth_fire_mat != null and is_instance_valid(hearth_fire_mat):
		hearth_fire_mat.set_shader_parameter("intensity", 1.0 if enabled else 0.0)
	if hearth_embers != null and is_instance_valid(hearth_embers):
		hearth_embers.emitting = enabled
		hearth_embers.visible = enabled
	if hearth_light != null and is_instance_valid(hearth_light):
		hearth_light.visible = enabled
		hearth_light.light_energy = hearth_base_energy if enabled else 0.0

func toggle_hearth() -> bool:
	set_hearth_enabled(not hearth_enabled)
	return hearth_enabled

func update_environment_effects(dt: float, camera_pos: Vector3) -> void:
	if town != null:
		town.update_transit(camera_pos)
		town.update_production_interiors(camera_pos)
	update_wind(dt)
	# Follow camera smoothly for GPU 3D rain volume
	if rain_drops_mat != null and is_instance_valid(rain_drops_mat):
		rain_drops_mat.set_shader_parameter("volume_center", camera_pos)
	# Gentle warm hearth flicker ONLY when hearth_enabled == true (strictly 0.0 when OFF!)
	if hearth_light != null and is_instance_valid(hearth_light):
		if hearth_enabled:
			hearth_time += dt
			var flick = 1.0 + 0.09 * sin(hearth_time * 7.3) + 0.05 * sin(hearth_time * 13.7) + 0.03 * cos(hearth_time * 21.1)
			hearth_light.light_energy = hearth_base_energy * flick
		else:
			hearth_light.light_energy = 0.0
			hearth_light.visible = false

func _add_cottage_support_surface_colliders(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var nm = node.name.to_lower()
		# The imported landscape node's geological shelf is terrain. Its
		# bounding box spans the whole cottage and is not a furniture support.
		if home_life_enabled and nm.begins_with("land |"):
			return
		var stype = ""
		if "worktop" in nm or "kitchen work wall" in nm or "counter" in nm or "range" in nm:
			stype = "counter"
		elif "writing desk" in nm or "bedside table" in nm or "nightstand" in nm:
			stype = "desk"
		elif "table" in nm or "shelf" in nm or "bookcase" in nm:
			stype = "tabletop"
		elif "bench" in nm or "window seat" in nm or "sofa" in nm:
			stype = "bench"
		if stype != "" and not ("chair" in nm or "lamp" in nm or "cup" in nm or "book" in nm or "glass" in nm):
			var aabb = node.mesh.get_aabb()
			if aabb.size.x > 0.25 and aabb.size.z > 0.25 and aabb.size.y > 0.04:
				var sb = StaticBody3D.new()
				sb.name = "Support_" + stype
				sb.collision_layer = 2
				sb.collision_mask = 0
				sb.set_meta("surface_type", stype)
				var cs = CollisionShape3D.new()
				var box = BoxShape3D.new()
				box.size = Vector3(max(0.05, aabb.size.x), max(0.04, aabb.size.y), max(0.05, aabb.size.z))
				cs.shape = box
				cs.position = aabb.position + aabb.size * 0.5
				sb.add_child(cs)
				node.add_child(sb)
	for c in node.get_children():
		_add_cottage_support_surface_colliders(c)

func _setup_cottage_doors(bld_root: Node3D, glb_root: Node3D, doors_cfg: Array) -> void:
	for dcfg in doors_cfg:
		var kind = str(dcfg.get("kind", "hinged"))
		if kind == "pocket_slide":
			var hints: Array = dcfg.get("nodeHints", [])
			var matched: Array = []
			_find_nodes_by_prefixes(glb_root, hints, matched)
			var base_positions: Array = []
			for mn in matched:
				base_positions.append(mn.position)
			var oa = dcfg.get("openAnchor", [-9.24, 3.73, -4.92])
			var open_anchor = Vector3(float(oa[0]), float(oa[1]), float(oa[2]))
			var cd = dcfg.get("closedSlideDelta", [0.0, 0.0, 1.18])
			var closed_delta = Vector3(float(cd[0]), float(cd[1]), float(cd[2]))

			var body = StaticBody3D.new()
			body.name = str(dcfg["id"]) + "_Collider"
			body.collision_layer = 1
			body.collision_mask = 0
			body.set_meta("surface_type", "door")
			var cs = CollisionShape3D.new()
			var b = BoxShape3D.new()
			var csz = dcfg["colliderSize"]
			b.size = Vector3(float(csz[0]), float(csz[1]), float(csz[2]))
			cs.shape = b
			cs.disabled = false # ALWAYS ENABLED in BOTH open and closed states!
			body.add_child(cs)
			bld_root.add_child(body)

			var rec = {
				"id": str(dcfg["id"]),
				"label": str(dcfg.get("label", "移门")),
				"kind": "pocket_slide",
				"openAnchor": open_anchor,
				"closedDelta": closed_delta,
				"interactPos": open_anchor + closed_delta, # doorway center for E proximity
				"nodes": matched,
				"basePositions": base_positions,
				"isOpen": bool(dcfg.get("startOpen", true)),
				"body": body,
				"shape": cs,
			}
			_apply_door_state(rec)
			interactive_doors.append(rec)
		else:
			var h = dcfg["hinge"]
			var pivot = Node3D.new()
			pivot.name = str(dcfg["id"]) + "_Hinge"
			pivot.position = Vector3(float(h[0]), float(h[1]), float(h[2]))
			bld_root.add_child(pivot)

			# Reparent actual visual front-door meshes under hinge pivot (rest pose = OPEN at openYaw=0.0!)
			var hints: Array = dcfg.get("nodeHints", [])
			var matched_vis: Array = []
			if not hints.is_empty():
				_find_nodes_by_prefixes(glb_root, hints, matched_vis)
				for vn in matched_vis:
					if vn is Node3D and vn.get_parent() != null:
						vn.reparent(pivot, true)

			var body = StaticBody3D.new()
			body.name = str(dcfg["id"]) + "_Collider"
			body.collision_layer = 1
			body.collision_mask = 0
			body.set_meta("surface_type", "door")
			var cs = CollisionShape3D.new()
			var b = BoxShape3D.new()
			var lsz = dcfg["leafSize"]
			b.size = Vector3(float(lsz[0]), float(lsz[1]), float(lsz[2]))
			cs.shape = b
			var lc = dcfg["leafCenterLocal"]
			cs.position = Vector3(float(lc[0]), float(lc[1]), float(lc[2]))
			cs.disabled = false # ALWAYS ENABLED in BOTH open and closed states!
			body.add_child(cs)
			pivot.add_child(body)

			var rec = {
				"id": str(dcfg["id"]),
				"label": str(dcfg.get("label", "门")),
				"kind": "hinged",
				"pivot": pivot,
				"openYaw": float(dcfg.get("openYaw", 0.0)),
				"closedYaw": float(dcfg.get("closedYaw", -1.5708)),
				"isOpen": bool(dcfg.get("startOpen", true)),
				"body": body,
				"shape": cs,
				"visualCount": matched_vis.size(),
			}
			_apply_door_state(rec)
			interactive_doors.append(rec)

func _find_nodes_by_prefixes(node: Node, prefixes: Array, out: Array) -> void:
	for p in prefixes:
		if node.name.begins_with(str(p)):
			out.append(node)
			break
	for c in node.get_children():
		_find_nodes_by_prefixes(c, prefixes, out)

func _apply_door_state(d: Dictionary) -> void:
	# TE-G03 CRITICAL FIX: Collision shape is NEVER disabled! Door panel always collides at its true world pose.
	if d.has("shape") and is_instance_valid(d["shape"]):
		d["shape"].disabled = false
	if d["kind"] == "pocket_slide":
		# Rest pose in GLB is OPEN inside the wall pocket; CLOSED slides into doorway by closedDelta
		var off: Vector3 = Vector3.ZERO if bool(d["isOpen"]) else d["closedDelta"]
		for i in range(d["nodes"].size()):
			var n = d["nodes"][i]
			if is_instance_valid(n):
				n.position = d["basePositions"][i] + off
		if is_instance_valid(d["body"]):
			d["body"].position = d["openAnchor"] + off
	else:
		if is_instance_valid(d["pivot"]):
			d["pivot"].rotation.y = d["openYaw"] if bool(d["isOpen"]) else d["closedYaw"]
	# Live door-state navigation sync: closed door immediately disables NavigationLink3D (zero rebake hitch!)
	var did = str(d.get("id", ""))
	if door_nav_links.has(did) and is_instance_valid(door_nav_links[did]):
		door_nav_links[did].enabled = bool(d["isOpen"])

func _mount_fixed_fixtures(parent: Node3D, fixtures: Array, building_id: String) -> void:
	var world_scale := parent.global_basis.x.length()
	for fx: Dictionary in fixtures:
		var profile := str(fx.get("type", "omni"))
		var anchor := _array_vec3(fx["at"])
		var distance := float(fx.get("range", 7.2)) * world_scale
		var emitter: Light3D
		var scale := LightingEnvScript.FIXED_OMNI_ENERGY_SCALE
		if profile in ["spot", "open-shade"] and fx.has("target"):
			var beam := SpotLight3D.new()
			beam.spot_range = distance
			beam.spot_angle = rad_to_deg(float(fx.get("angle", 0.92)))
			beam.spot_angle_attenuation = float(fx.get("penumbra", 0.65))
			beam.spot_attenuation = 2.0
			scale = LightingEnvScript.FIXED_SPOT_ENERGY_SCALE
			emitter = beam
		else:
			var bulb := OmniLight3D.new()
			bulb.omni_range = distance
			bulb.omni_attenuation = 1.85
			emitter = bulb
		emitter.name = str(fx["id"])
		emitter.set_meta("fixture_id",str(fx["id"]))
		emitter.position = anchor
		emitter.light_color = Color.html(str(fx["color"]))
		emitter.light_size = float(fx.get("radius", 0.12)) * world_scale
		emitter.light_indirect_energy = LightingEnvScript.FIXED_SPOT_INDIRECT_ENERGY
		emitter.shadow_enabled = bool(fx.get("shadow", false))
		emitter.shadow_bias = 0.025
		emitter.shadow_normal_bias = 0.95
		if emitter.shadow_enabled and fx.has("remoteShadow"):
			lighting.configure_fixed_shadow_fade(emitter, distance, fx["remoteShadow"], world_scale)
		if profile == "diffuse-shade":
			emitter.light_cull_mask &= ~AssetLibrary.DIFFUSER_LAYER
			# The emitter represents a broad diffuser, so avoid a sharp point-source
			# specular lobe while leaving the visible globe in room reflections.
			emitter.light_specular = 0.045
		parent.add_child(emitter)
		if emitter is SpotLight3D:
			var target := _array_vec3(fx["target"])
			var up := Vector3.FORWARD if absf((target - anchor).normalized().y) > 0.95 else Vector3.UP
			emitter.look_at(parent.to_global(target), parent.global_basis * up)
		var energy := float(fx["intensity"]) * scale * world_scale * world_scale
		lighting.register_fixed_light(emitter, energy, building_id)

func _array_vec3(data: Array) -> Vector3:
	return Vector3(float(data[0]), float(data[1]), float(data[2]))

func _set_asset_lod(near: Node3D, profile: Dictionary, static_gi: bool, uv_repeat) -> void:
	if profile.is_empty() or not library.has_asset(str(profile.get("asset", ""))):
		return
	var distance := float(profile["distance"])
	var far: Node3D = library.instantiate(profile["asset"], static_gi, uv_repeat)
	far.name = "DistanceLod"
	for geometry: GeometryInstance3D in near.find_children("*", "GeometryInstance3D", true, false):
		geometry.visibility_range_end = distance + 1.2
		geometry.visibility_range_end_margin = 1.2
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for geometry: GeometryInstance3D in far.find_children("*", "GeometryInstance3D", true, false):
		geometry.visibility_range_begin = distance - 1.2
		geometry.visibility_range_begin_margin = 1.2
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	near.add_child(far)

func _mount_modular_world(world_id: String, def: Dictionary, offset: Vector3, yaw: float, scale_s: float, skip_terrain: bool, layout_variant: String, instance_id: String = "") -> Dictionary:
	var instances: Array = def["instances"].duplicate(true)
	var colliders: Array = def.get("colliders", []).duplicate(true)
	if layout_variant != "default":
		var tdefs = JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/worlds/transport.json"))
		var tlayout = tdefs.get(world_id, {}).get("layouts", {}).get(layout_variant, {})
		for rep in tlayout.get("replace", []):
			for i in range(instances.size()):
				if instances[i]["asset"] == rep["from"] and instances[i]["at"] == rep["at"]:
					instances[i]["asset"] = rep["to"]
		for extra in tlayout.get("add", []):
			instances.append(extra)
		for col in tlayout.get("addColliders", []):
			colliders.append(col)

	var bld_root = Node3D.new()
	bld_root.name = instance_id if instance_id != "" else world_id + "_" + layout_variant
	bld_root.position = offset
	bld_root.rotation.y = yaw
	bld_root.scale = Vector3.ONE * scale_s
	add_child(bld_root)

	var static_shell: Array = []
	var instance_count = 0
	for inst in instances:
		var purpose: String = str(inst.get("purpose", "prop"))
		var aid: String = str(inst["asset"])
		if skip_terrain and (purpose == "terrain" or aid == "shared_cove_grass"):
			continue
		var is_static = purpose in ["architecture", "canopy", "terrain"]
		var copy = library.instantiate(aid, is_static, inst.get("uvRepeat", null))
		var at = inst["at"]
		copy.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
		copy.rotation.y = float(inst.get("yaw", 0.0))
		var sc = inst.get("scale", 1.0)
		if sc is Array:
			copy.scale = Vector3(float(sc[0]), float(sc[1]), float(sc[2]))
		else:
			copy.scale = Vector3.ONE * float(sc)
		if inst.has("id"):
			copy.name = str(inst["id"])
		bld_root.add_child(copy)
		var seating: Dictionary = inst.get("terrainSeating", {})
		if not seating.is_empty() and not height_samples.is_empty():
			var feet: Vector3 = copy.global_position
			feet.y = sample_bed_height(feet.x, feet.z) - float(seating.get("embedM", 0.04))
			copy.global_position = feet
		_set_asset_lod(copy, inst.get("lod", {}), is_static, inst.get("uvRepeat", null))
		if aid == "coastal_entry_bay":
			_register_door_hinges(copy, instance_id)
		if instance_id != "" and purpose == "architecture" and _space_requested() and inst.get("lod", {}).is_empty() and copy.find_children("*", "AnimationPlayer", true, false).is_empty():
			var shell_meshes := copy.find_children("*", "MeshInstance3D", true, false) as Array
			if copy is MeshInstance3D:
				shell_meshes.append(copy)
			# Hinged leaves and any future animated kit stay on their native path.
			for mesh: MeshInstance3D in shell_meshes:
				var dynamic_leaf := false
				for door: Dictionary in interactive_doors:
					var pivot := door.get("pivot") as Node3D
					if pivot != null and (pivot == mesh or pivot.is_ancestor_of(mesh)):
						dynamic_leaf = true
						break
				if not dynamic_leaf:
					static_shell.append(mesh)
		instance_count += 1
		var fixture_shades: Array = []
		for globe in copy.find_children("*", "MeshInstance3D", true, false):
			if globe.has_meta("diffuse_fixture_shade"):
				fixture_shades.append({"mat": globe.get_active_material(0), "nightEnergy": 0.36})
		if not fixture_shades.is_empty():
			lighting.register_fixture_emissives(fixture_shades)

		if "olive" in aid or "aspidistra" in aid or "grass" in aid:
			_collect_foliage(copy, float(at[0]) * 1.45 + float(at[2]) * 0.29)

		var stype = _surface_type_for_asset(aid)
		if stype != "":
			_add_raycast_surface_colliders(copy, stype)

	var col_body = StaticBody3D.new()
	col_body.name = "WallColliders"
	col_body.collision_layer = 1
	col_body.set_meta("surface_type", "wall")
	bld_root.add_child(col_body)
	for rect in colliders:
		var x0 = float(rect[0]); var x1 = float(rect[1])
		var z0 = float(rect[2]); var z1 = float(rect[3])
		var dx = max(0.05, abs(x1 - x0))
		var dz = max(0.05, abs(z1 - z0))
		var is_wall_slab = (dx < 0.35 or dz < 0.35 or max(dx, dz) > 3.2)
		var h = 3.1 if is_wall_slab else 0.72
		var cs = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(dx, h, dz)
		cs.shape = box
		cs.position = Vector3((x0 + x1) * 0.5, h * 0.5, (z0 + z1) * 0.5)
		col_body.add_child(cs)

	var floor_body = StaticBody3D.new()
	floor_body.name = "GroundFloorCollider"
	floor_body.collision_layer = 3
	floor_body.collision_mask = 0
	floor_body.set_meta("surface_type", "floor")
	var floor_cs = CollisionShape3D.new()
	var floor_box = BoxShape3D.new()
	floor_box.size = Vector3(7.2, 0.2, 4.8) if instance_id != "" else Vector3(36.0, 0.2, 30.0)
	floor_cs.shape = floor_box
	floor_cs.position = Vector3(0.0, -0.1, 0.0 if instance_id != "" else 3.0)
	floor_body.add_child(floor_cs)
	bld_root.add_child(floor_body)

	_mount_fixed_fixtures(bld_root, def.get("fixtures", []), instance_id if instance_id != "" else world_id)

	lighting.register_rain_window_material(library.modular_glazing)
	var region = def["region"]
	var rmin = Vector3(float(region["min"][0]), max(0.0, float(region["min"][1])), float(region["min"][2]))
	var rmax = Vector3(float(region["max"][0]), float(region["max"][1]) + 0.65, float(region["max"][2]))
	var rcenter = (rmin + rmax) * 0.5
	var rsize = (rmax - rmin)

	var probe = _create_room_reflection_probe(world_id + "_ReflProbe", Vector3(rcenter.x, 1.55, rcenter.z), rsize + Vector3(0.15, 0.25, 0.15), bool(def.get("windowless", false)))
	bld_root.add_child(probe)
	lighting.register_reflection_probe(probe)

	var vgi = VoxelGI.new()
	vgi.name = world_id + "_VoxelGI"
	vgi.position = rcenter
	vgi.size = rsize + Vector3(0.8, 1.0, 0.8)
	vgi.subdiv = VoxelGI.SUBDIV_128
	vgi.visible = false
	bld_root.add_child(vgi)
	lighting.register_voxel_gi(vgi)

	var rec = {
		"id": world_id,
		"static_shell": static_shell,
		"layout": layout_variant,
		"node": bld_root,
		"def": def,
		"offset": offset,
		"instanceCount": instance_count,
		"reflProbes": [probe],
		"voxelGI": vgi,
	}
	mounted_buildings.append(rec)
	if instance_id != "":
		_build_town_building_navigation(bld_root, def, instance_id)
	elif mounted_buildings.size() == 1:
		_build_modular_navigation(bld_root, world_id, def)
	return rec

func _create_room_reflection_probe(pname: String, pos: Vector3, sz: Vector3, windowless: bool) -> ReflectionProbe:
	# Box-projected radiance supplies local specular only. The coarsest
	# reflection mip is not a substitute for SDFGI/voxel diffuse irradiance:
	# blending it over those terms can black out a shadow-facing surface.
	var probe = ReflectionProbe.new()
	probe.name = pname
	probe.position = pos
	probe.size = sz
	probe.box_projection = true
	probe.interior = windowless
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.enable_shadows = true
	probe.intensity = 0.88
	probe.max_distance = 18.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	return probe

func _surface_type_for_asset(aid: String) -> String:
	match aid:
		"cafe_bistro_table": return "tabletop"
		"cafe_service_counter": return "counter"
		"cafe_window_bench": return "bench"
		"coastal_oak_floor": return "floor"
		"coastal_stone_paving": return "porch"
		"coastal_gravel_terrain": return "terrain"
		"coastal_lime_wall", "coastal_window_bay": return "wall" # coastal_entry_bay uses exact WallColliders jambs + swinging DoorLeafCollider so open doorway is walkable!
		_: return ""

func bake_all_voxel_gi() -> float:
	var t0 = Time.get_ticks_usec()
	for b in mounted_buildings:
		var vgi: VoxelGI = b["voxelGI"]
		if is_instance_valid(vgi):
			vgi.bake(b["node"], false)
	return float(Time.get_ticks_usec() - t0) / 1000.0

func add_ocean_plane(y_level: float = -0.28, z_center: float = -110.0) -> MeshInstance3D:
	var plane = MeshInstance3D.new()
	plane.name = "CoastalOceanPlane"
	var pm = PlaneMesh.new()
	pm.size = Vector2(360, 260)
	plane.mesh = pm
	var wm = StandardMaterial3D.new()
	wm.albedo_color = Color.html("#246c79")
	wm.roughness = 0.26
	wm.metallic = 0.28
	plane.material_override = wm
	plane.position = Vector3(0, y_level, z_center)
	plane.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	lighting.register_ocean_material(wm)
	return plane

func _register_door_hinges(entry_bay: Node3D, instance_id: String = "") -> void:
	for c in entry_bay.get_children():
		if "door hinge" in c.name.to_lower() or "door_hinge" in c.name.to_lower():
			var open_y = c.rotation.y
			var sb = StaticBody3D.new()
			sb.name = "DoorLeafCollider"
			sb.collision_layer = 1
			sb.set_meta("surface_type", "door")
			var cs = CollisionShape3D.new()
			var b = BoxShape3D.new()
			b.size = Vector3(1.16, 2.34, 0.08)
			cs.shape = b
			cs.position = Vector3(0.58, 1.18, 0.0)
			cs.disabled = false # ALWAYS ENABLED even when open!
			sb.add_child(cs)
			c.add_child(sb)
			interactive_doors.append({
				"id": ("entry_door_" + str(interactive_doors.size())) if instance_id == "" else
					("%s.door.%.2f.%.2f" % [instance_id,entry_bay.position.x,entry_bay.position.z]),
				"label": "入口门",
				"kind": "hinged",
				"pivot": c,
				"openYaw": open_y,
				"closedYaw": 0.0,
				"isOpen": true,
				"body": sb,
				"shape": cs,
			})

func toggle_nearest_door_or_window(player_pos: Vector3, max_dist: float = 3.5) -> String:
	var best = null
	var best_d = max_dist
	for d in interactive_doors:
		var pos: Vector3 = d["interactPos"] if d["kind"] == "pocket_slide" else d["pivot"].global_position
		var dist = pos.distance_to(player_pos)
		if dist < best_d:
			best_d = dist
			best = d
	if is_cottage_active:
		var sw_dist = sea_window_anchor.distance_to(player_pos)
		if sw_dist < best_d and sw_dist < 2.8:
			sea_window_open = not sea_window_open
			return "观海窗 " + ("已微开（海浪声更清晰）" if sea_window_open else "已关闭")
	if best == null:
		return "附近无可交互门窗"
	best["isOpen"] = not bool(best["isOpen"])
	_apply_door_state(best)
	lighting.trigger_probe_refresh()
	return str(best["label"]) + (" 已打开" if best["isOpen"] else " 已关闭")

func toggle_nearest_door(player_pos: Vector3, max_dist: float = 3.5) -> String:
	return toggle_nearest_door_or_window(player_pos, max_dist)

func is_front_door_open() -> bool:
	for d in interactive_doors:
		if str(d["id"]) == "cottage_front_door" or str(d["id"]).begins_with("entry_door_"):
			return bool(d["isOpen"])
	return false

func set_door_open_by_id(door_id: String, open_state: bool) -> bool:
	for d in interactive_doors:
		if str(d["id"]) == door_id:
			d["isOpen"] = open_state
			_apply_door_state(d)
			return true
	return false

func set_all_doors_open(open_state: bool) -> void:
	for d in interactive_doors:
		d["isOpen"] = open_state
		_apply_door_state(d)

func get_doors_state_dict() -> Dictionary:
	var res = {}
	for d in interactive_doors:
		res[str(d["id"])] = bool(d["isOpen"])
	return res

func apply_doors_state_dict(dmap: Dictionary) -> void:
	for d in interactive_doors:
		var did = str(d["id"])
		if dmap.has(did):
			d["isOpen"] = bool(dmap[did])
			_apply_door_state(d)

func find_nearest_seat(player_pos: Vector3, max_dist: float = 2.8) -> Dictionary:
	var best = {}
	var best_d = max_dist
	for s in seating_spots:
		if s.has("building") and (town == null or town.building_at(player_pos) != s.building):
			continue
		var a = s["anchor"]
		var ap = Vector3(float(a[0]), float(a[1]), float(a[2]))
		var dist = Vector2(player_pos.x - ap.x, player_pos.z - ap.z).length()
		if dist < best_d:
			best_d = dist
			best = s
	return best

func _add_raycast_surface_colliders(node: Node3D, surface_type: String) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh != null:
			var nm = child.name.to_lower()
			if "glazing" in nm or "glass" in nm:
				continue
			var aabb = child.mesh.get_aabb()
			if aabb.size.length() < 0.05:
				continue
			var sb = StaticBody3D.new()
			sb.name = "Surface_" + surface_type
			sb.collision_layer = 2 if surface_type != "wall" else 1
			sb.collision_mask = 0
			sb.set_meta("surface_type", surface_type)
			var cs = CollisionShape3D.new()
			var box = BoxShape3D.new()
			box.size = Vector3(max(0.02, aabb.size.x), max(0.02, aabb.size.y), max(0.02, aabb.size.z))
			cs.shape = box
			cs.position = aabb.position + aabb.size * 0.5
			sb.add_child(cs)
			child.add_child(sb)
		elif child is Node3D:
			_add_raycast_surface_colliders(child, surface_type)

func _collect_foliage(node: Node, phase: float) -> void:
	if node is MeshInstance3D:
		var nm = node.name.to_lower()
		if "foliage" in nm or "leaf" in nm or "olive" in nm or "grass" in nm:
			foliage_nodes.append({
				"node": node,
				"baseX": node.rotation.x,
				"baseZ": node.rotation.z,
				"phase": phase,
			})
	for c in node.get_children():
		_collect_foliage(c, phase)

func update_energy_visibility(camera_pos: Vector3, water_blend: float, indoors: bool) -> void:
	if not energy_opt_enabled:
		return
	var wl: float = float(reef_water.waterline()) if reef_water != null else 0.034
	var next_sub := _energy_submerged_cull
	if water_blend >= 0.85 and camera_pos.y <= wl - 0.80 and camera_pos.x >= 10.0:
		next_sub = true
	elif water_blend <= 0.50 or camera_pos.y >= wl - 0.40 or camera_pos.x <= 8.0:
		next_sub = false

	var in_private_cottage := indoors and is_cottage_active and camera_pos.z >= -12.0 and camera_pos.x >= -15.0 and camera_pos.x <= 5.0
	var offshore_far_town := false
	if perf_render_01_vis_enabled and is_cottage_active:
		var next_offshore := _perf_offshore_town_cull
		if (not indoors) and camera_pos.x >= 11.5 and camera_pos.z >= -16.0:
			next_offshore = true
		elif indoors or camera_pos.x <= 9.5 or camera_pos.z <= -22.0:
			next_offshore = false
		_perf_offshore_town_cull = next_offshore
		offshore_far_town = next_offshore
	else:
		_perf_offshore_town_cull = false
	var next_far_town := next_sub or in_private_cottage or offshore_far_town

	if next_sub != _energy_submerged_cull:
		_energy_submerged_cull = next_sub
		if cottage_glb_root != null and is_instance_valid(cottage_glb_root):
			cottage_glb_root.visible = not _energy_submerged_cull
		if cottage_outdoors_node != null and is_instance_valid(cottage_outdoors_node):
			cottage_outdoors_node.visible = not _energy_submerged_cull
		if hearth_light != null and is_instance_valid(hearth_light):
			hearth_light.visible = hearth_enabled and (not _energy_submerged_cull)
		if hearth_embers != null and is_instance_valid(hearth_embers):
			hearth_embers.visible = hearth_enabled and (not _energy_submerged_cull)
		if rain_drops_node != null and is_instance_valid(rain_drops_node):
			rain_drops_node.visible = (lighting.current_weather != "day") and (not _energy_submerged_cull)
	elif _energy_submerged_cull and rain_drops_node != null and is_instance_valid(rain_drops_node) and rain_drops_node.visible:
		rain_drops_node.visible = false

	if next_far_town != _energy_far_town_cull or (next_sub != _energy_submerged_cull):
		_energy_far_town_cull = next_far_town
	if town != null and is_instance_valid(town):
		town.set_far_district_culled(_energy_far_town_cull, _energy_submerged_cull)
	for b in mounted_buildings:
		var bid := str(b.get("id", ""))
		if bid == "cottage_a87_phase1" or bid == "cottage":
			continue
		var bnode: Node3D = b.get("node", null)
		if bnode != null and is_instance_valid(bnode):
			var want_vis := not _energy_far_town_cull
			if bnode.visible != want_vis:
				bnode.visible = want_vis
	if space_budget != null and is_instance_valid(space_budget):
		for area_id: String in space_budget.areas.keys():
			var is_cottage_area := (area_id == "cottage" or area_id == "cottage_a87_phase1")
			var cull_area := _energy_submerged_cull if is_cottage_area else _energy_far_town_cull
			space_budget.set_area_culled(area_id, cull_area)

func set_perf_render_01_runtime(vis_enabled: bool, gi_enabled: bool) -> void:
	perf_render_01_vis_enabled = vis_enabled
	perf_render_01_gi_enabled = gi_enabled
	if not vis_enabled:
		_perf_offshore_town_cull = false
	if reef_water != null and is_instance_valid(reef_water):
		reef_water.set_perf_render_01_vis_runtime(vis_enabled)
	if library != null:
		library.set_perf_render_01_gi_runtime(gi_enabled)
	if cottage_outdoors_node != null and is_instance_valid(cottage_outdoors_node):
		var target_gi := GeometryInstance3D.GI_MODE_DYNAMIC if gi_enabled else GeometryInstance3D.GI_MODE_STATIC
		for ch in cottage_outdoors_node.get_children():
			if ch is MultiMeshInstance3D:
				ch.gi_mode = target_gi

func update_ocean_s2b(dt: float, camera_pos: Vector3, indoors: bool) -> void:
	if ocean_s2b == null or not is_instance_valid(ocean_s2b):
		return
	if lighting != null:
		ocean_s2b.set_weather(lighting.current_weather)
	# S2-A energy synergy: pause GPU FFT dispatches when player is deep indoors away from sea window or far in town
	var sea_in_view := true
	if _energy_far_town_cull and indoors and camera_pos.x < -7.8:
		sea_in_view = false
	elif camera_pos.z < -75.0:
		sea_in_view = false
	ocean_s2b.step_simulation(dt, sea_in_view)

func update_wind(dt: float) -> void:
	if not wind_enabled or _energy_submerged_cull:
		return
	wind_time += dt
	var amp = 0.032 if lighting.current_weather == "day" else 0.055
	for f in foliage_nodes:
		if is_instance_valid(f["node"]):
			f["node"].rotation.x = f["baseX"] + sin(wind_time * 1.62 + f["phase"]) * amp * 0.65
			f["node"].rotation.z = f["baseZ"] + sin(wind_time * 1.29 + f["phase"] * 0.71) * amp

func _make_nav_region_from_rects(rname: String, rects: Array, sample_terrain: bool = false) -> NavigationRegion3D:
	# Builds a clean, deterministic native Godot NavigationRegion3D from verified non-overlapping floor/ground rects.
	# Adjacent touching rects share exact vertices so NavigationServer3D merges edges automatically!
	var reg = NavigationRegion3D.new()
	reg.name = rname
	var nm = NavigationMesh.new()
	var verts := PackedVector3Array()
	var vert_map: Dictionary = {}
	var polys: Array = []
	for r in rects:
		var x0 = float(r[0]); var x1 = float(r[1])
		var z0 = float(r[2]); var z1 = float(r[3])
		var y_def = float(r[4])
		var pts = [
			Vector3(x0, sample_bed_height(x0, z0) if sample_terrain else y_def, z0),
			Vector3(x1, sample_bed_height(x1, z0) if sample_terrain else y_def, z0),
			Vector3(x1, sample_bed_height(x1, z1) if sample_terrain else y_def, z1),
			Vector3(x0, sample_bed_height(x0, z1) if sample_terrain else y_def, z1),
		]
		var pidx := PackedInt32Array()
		for p in pts:
			var k = "%d_%d_%d" % [int(round(p.x * 1000.0)), int(round(p.y * 1000.0)), int(round(p.z * 1000.0))]
			if not vert_map.has(k):
				vert_map[k] = verts.size()
				verts.append(p)
			pidx.append(int(vert_map[k]))
		polys.append(pidx)
	nm.set_vertices(verts)
	for p in polys:
		nm.add_polygon(p)
	reg.navigation_mesh = nm
	return reg

func _add_door_nav_link(parent: Node3D, link_name: String, door_id: String, p_start: Vector3, p_end: Vector3) -> NavigationLink3D:
	var lnk = NavigationLink3D.new()
	lnk.name = link_name
	lnk.bidirectional = true
	lnk.start_position = p_start
	lnk.end_position = p_end
	var init_open = true
	for d in interactive_doors:
		if str(d.get("id", "")) == door_id:
			init_open = bool(d.get("isOpen", true))
			break
	lnk.enabled = init_open
	parent.add_child(lnk)
	if door_id != "":
		door_nav_links[door_id] = lnk
	return lnk

func _build_cottage_navigation(bld_root: Node3D, def: Dictionary) -> void:
	var fy = float(def.get("floorY", 2.68))
	var nav_root = Node3D.new()
	nav_root.name = "CottageNavigation"
	bld_root.add_child(nav_root)

	# Island 1: Living / Dining / Kitchen / Hearth-Approach clear floor corridors.
	# Built as a T-junction-free rectilinear grid with exact shared vertices so NavigationServer3D
	# merges every interior polygon edge reliably across the entire living/hearth/sea-window floor!
	var x_cuts = [-8.95, -8.10, -7.15, -5.30, -4.30, -1.05]
	var z_cuts = [-6.05, -4.15, -3.80, -2.95, -1.25, -0.45]
	# Each cell (ix, iz) enabled if it lies inside any clear walkable zone
	var living_zones = [
		[-8.10, -4.30, -3.80, -0.45], # Main living rug & front doorway vestibule
		[-4.30, -1.05, -2.95, -1.25], # Sea window & sofa companion zone
		[-5.30, -4.30, -6.05, -3.80], # Passage south of coffee table toward kitchen
		[-8.10, -7.15, -6.05, -3.80], # Warm hearth stone mat (strictly >=0.75m from firebox)
		[-8.95, -8.10, -4.15, -2.95], # Bedroom pocket doorway east approach (exact shared edge!)
	]
	var living_rects: Array = []
	for ix in range(x_cuts.size() - 1):
		for iz in range(z_cuts.size() - 1):
			var cx = 0.5 * (x_cuts[ix] + x_cuts[ix + 1])
			var cz = 0.5 * (z_cuts[iz] + z_cuts[iz + 1])
			var inside = false
			for lz in living_zones:
				if cx >= float(lz[0]) and cx <= float(lz[1]) and cz >= float(lz[2]) and cz <= float(lz[3]):
					inside = true
					break
			if inside:
				living_rects.append([x_cuts[ix], x_cuts[ix + 1], z_cuts[iz], z_cuts[iz + 1], fy])
	nav_root.add_child(_make_nav_region_from_rects("Nav_CottageLiving", living_rects, false))

	# Island 2: Bedroom interior clear floor (separated by bedroom pocket door!)
	var bed_rects = [
		[-11.30, -9.40, -4.35, -2.55, fy],
	]
	nav_root.add_child(_make_nav_region_from_rects("Nav_CottageBedroom", bed_rects, false))

	# Island 3: Wooden Front Porch Deck (separated by front hinged door!)
	var porch_rects = [
		[-7.65, -4.45, 0.45, 2.75, fy],
	]
	nav_root.add_child(_make_nav_region_from_rects("Nav_CottagePorch", porch_rects, false))

	# Island 4: Dry Sloped Courtyard Garden (strictly clear of deep water!)
	var yard_rects = [
		[-9.60, -6.60, 4.00, 7.00, 2.25],
		[-6.60, -3.40, 4.00, 7.00, 2.15],
	]
	nav_root.add_child(_make_nav_region_from_rects("Nav_CottageCourtyard", yard_rects, true))

	# Live door-linked NavigationLink3D bridges (closing a door disables its link instantly!)
	_add_door_nav_link(nav_root, "NavLink_BedroomDoor", "cottage_bedroom_door", Vector3(-8.45, fy, -3.55), Vector3(-9.75, fy, -3.55))
	_add_door_nav_link(nav_root, "NavLink_FrontDoor", "cottage_front_door", Vector3(-6.48, fy, -0.58), Vector3(-6.48, fy, 0.65))
	_add_door_nav_link(nav_root, "NavLink_PorchSteps", "", Vector3(-6.60, fy, 2.65), Vector3(-6.60, sample_bed_height(-6.60, 4.15), 4.15))

	# Named safe rest & companion anchors (data-driven for CatCompanion!)
	active_cat_anchors = [
		{"id": "living_rug_center", "pos": [-5.15, fy, -2.25], "yaw": -0.75, "tags": ["spawn", "indoor", "sunspot"]},
		{"id": "sea_window_floor", "pos": [-1.65, fy, -2.15], "yaw": -1.55, "tags": ["indoor", "window", "sunspot"]},
		{"id": "hearth_mat", "pos": [-8.02, fy, -4.95], "yaw": 1.65, "tags": ["indoor", "hearth"]},
		{"id": "living_entry_mat", "pos": [-6.45, fy, -1.15], "yaw": 0.0, "tags": ["indoor"]},
		{"id": "bedroom_rug", "pos": [-10.20, fy, -3.65], "yaw": -1.15, "tags": ["indoor", "bedroom"]},
		{"id": "porch_sunspot", "pos": [-5.45, fy, 1.85], "yaw": 2.65, "tags": ["porch", "sunspot"]},
		{"id": "courtyard_lawn", "pos": [-6.40, sample_bed_height(-6.40, 5.10), 5.10], "yaw": 2.90, "tags": ["outdoor", "sunspot"]},
	]
	if g30_cat_enabled:
		active_cat_anchors.append({"id": "cat_bowl_spot", "pos": [-7.45, fy, -1.42], "yaw": PI, "tags": ["indoor", "bowl"]})
		active_cat_anchors.append({"id": "cat_scratch_spot", "pos": [-2.05, fy, -1.42], "yaw": PI, "tags": ["indoor", "scratch_post"]})
		active_cat_anchors.append({"id": "cat_bed_spot", "pos": [-5.85, fy, -3.15], "yaw": -0.65, "tags": ["indoor", "hearth", "bed"]})
		_mount_g30_cat_props(nav_root, fy)
		if core_cat_life_enabled:
			active_cat_anchors.append({"id": "core_sofa_companion", "pos": [-3.85, fy, -2.65],
				"tags": ["indoor", "companion"], "seatId": "living_sofa"})
	active_cat_hazards = [
		{"center": Vector3(-8.81, fy, -5.83), "radius": 0.72, "label": "hearth_firebox"},
	]

func _mount_g30_cat_props(parent_node: Node3D, fy: float) -> void:
	var props_path := "res://assets/glb/cat_g30_props_local.glb"
	var props_scene: Node3D = null
	if ResourceLoader.exists(props_path):
		var packed = ResourceLoader.load(props_path)
		if packed is PackedScene:
			props_scene = packed.instantiate()
	if props_scene == null and FileAccess.file_exists(props_path):
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_buffer(FileAccess.get_file_as_bytes(props_path), "", st) == OK:
			props_scene = doc.generate_scene(st)
	if props_scene == null and not core_cat_life_enabled:
		return
	var holder := Node3D.new()
	holder.name = "G30CatCozyProps"
	parent_node.add_child(holder)
	var placements := {
		"CatBowls": {"pos": Vector3(-7.45, fy, -1.05), "yaw": 0.0},
		"CatScratchingPost": {"pos": Vector3(-2.05, fy, -0.95), "yaw": 0.0},
		"CatBed": {"pos": Vector3(-5.85, fy, -3.15), "yaw": -0.65},
	}
	for cname in placements.keys():
		if props_scene == null:
			break
		var src_n := props_scene.find_child(cname, true, false)
		if src_n is Node3D:
			src_n.get_parent().remove_child(src_n)
			src_n.owner = null
			src_n.position = placements[cname]["pos"]
			src_n.rotation = Vector3(0.0, float(placements[cname]["yaw"]), 0.0)
			holder.add_child(src_n)
			if core_cat_life_enabled and cname == "CatBed":
				# Calibrate the center cushion to the existing floor-supported sleep anchor.
				src_n.scale.y = 0.65
				src_n.position.y -= 0.075
	if core_cat_life_enabled:
		_mount_core_cat_bowls(holder, fy)
	if props_scene != null:
		props_scene.queue_free()


func _mount_core_cat_bowls(holder: Node3D, floor_y: float) -> void:
	var authored := holder.get_node_or_null("CatBowls")
	for spec in [
		["food", "Bowl_1", -7.63, 0.069, Color("#98754e")],
		["water", "Bowl_2", -7.27, 0.060, Color("#6ab6da")],
	]:
		var kind: String = spec[0]
		var at := Vector3(spec[2], floor_y, -1.04)
		var bowl := authored.get_node_or_null(NodePath(spec[1])) as MeshInstance3D if authored != null else null
		if bowl != null:
			bowl.reparent(holder, false)
			bowl.position = at
		else:
			_make_cat_bowl_mesh(holder, at + Vector3.UP * 0.019, 0.083, 0.038,
				Color("#705a43") if kind == "food" else Color("#4f6c75"))
			_make_cat_bowl_mesh(holder, at + Vector3.UP * 0.043, 0.080, 0.010,
				Color("#dbc8ae") if kind == "food" else Color("#8ba8b8"))
		var contents := _make_cat_bowl_mesh(holder, at + Vector3.UP * 0.036, spec[3],
			0.016 if kind == "food" else 0.005, spec[4])
		contents.name = "FoodPortion" if kind == "food" else "WaterSurface"
		contents.visible = false
		core_cat_bowls[kind] = contents
		var approach := at + Vector3(0.0, 0.0, -0.34)
		active_cat_anchors.append({"id": "core_cat_" + kind, "pos": [approach.x, approach.y, approach.z],
			"yaw": PI, "tags": ["core_bowl"], "bowlKind": kind})
	if authored != null:
		authored.queue_free()


func _make_cat_bowl_mesh(holder: Node3D, at: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85 if height > 0.01 else 0.2
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	holder.add_child(visual)
	return visual


func _build_town_building_navigation(root: Node3D, def: Dictionary, instance_id: String) -> void:
	var portal_x: float = def["region"]["portal"][0]
	root.add_child(_make_nav_region_from_rects("Nav_Indoor", [[-3.25,3.25,-2.07,2.15,0.0]]))
	root.add_child(_make_nav_region_from_rects("Nav_Patio", [[-3.25,3.25,2.68,4.18,0.0]]))
	var door_id := "%s.door.%.2f.2.40" % [instance_id,portal_x]
	_add_door_nav_link(root, "NavLink_EntryDoor", door_id, Vector3(portal_x,0,2.03), Vector3(portal_x,0,2.83))

func _build_modular_navigation(bld_root: Node3D, world_id: String, _def: Dictionary) -> void:
	# Generic navigation builder for Cafe / Grocery cross-building companion reuse (ZERO cat code changes!)
	var nav_root = Node3D.new()
	nav_root.name = world_id + "_Navigation"
	bld_root.add_child(nav_root)
	var indoor_rects = [
		[-2.40, 2.20, -2.20, 2.20, 0.0],
	]
	var patio_rects = [
		[-2.60, 2.60, 3.60, 6.20, 0.0],
	]
	nav_root.add_child(_make_nav_region_from_rects("Nav_ModularIndoor", indoor_rects, false))
	nav_root.add_child(_make_nav_region_from_rects("Nav_ModularPatio", patio_rects, false))
	var first_door = str(interactive_doors[0]["id"]) if not interactive_doors.is_empty() else ""
	_add_door_nav_link(nav_root, "NavLink_EntryDoor", first_door, Vector3(0.0, 0.0, 2.05), Vector3(0.0, 0.0, 3.75))
	active_cat_anchors = [
		{"id": world_id + "_indoor_center", "pos": [-0.85, 0.0, 0.45], "yaw": 0.5, "tags": ["spawn", "indoor", "sunspot"]},
		{"id": world_id + "_window_spot", "pos": [1.35, 0.0, -1.10], "yaw": -0.8, "tags": ["indoor", "window"]},
		{"id": world_id + "_patio_spot", "pos": [0.95, 0.0, 4.85], "yaw": 2.8, "tags": ["outdoor", "sunspot"]},
	]
	active_cat_hazards = []
