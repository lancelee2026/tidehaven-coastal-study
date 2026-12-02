extends Node3D
class_name WorldLoader

# Data-driven World Loader for TE-G01 Godot Pilot.
# - Mounts coastal_cafe_01, coastal_grocery_01, rendering_lab_01, or 3-building coexist
#   using the EXACT repo world JSONs (zero per-building rendering shaders or hacks!).
# - Builds real StaticBody3D colliders from def.colliders + floor/ground slabs.
# - Hooks real interactive hinged doors ('Door hinge') with open/close toggle & collision.
# - Mounts per-building box-projected ReflectionProbes & optional local VoxelGI volumes.

const LightingEnvScript = preload("res://scripts/lighting_env.gd")

var repo_root: String = ""
var library
var lighting

var mounted_buildings: Array = [] # [{id, node, def, offset, reflProbe, voxelGI}]
var interactive_doors: Array = [] # [{pivot, closedYaw, openYaw, isOpen, collider}]
var foliage_nodes: Array = []     # [{node, baseRotX, baseRotZ, phase}]
var wind_enabled: bool = true
var wind_time: float = 0.0

func setup(p_repo_root: String, p_library, p_lighting) -> void:
	repo_root = p_repo_root
	library = p_library
	lighting = p_lighting

func clear_all() -> void:
	lighting.clear_scene_bindings()
	interactive_doors.clear()
	foliage_nodes.clear()
	mounted_buildings.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()

func mount_world(world_id: String, offset: Vector3 = Vector3.ZERO, yaw: float = 0.0, scale_s: float = 1.0, skip_terrain: bool = false, layout_variant: String = "default") -> Dictionary:
	var def_path = repo_root.path_join("web/worlds/" + world_id + ".json")
	var def: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(def_path))
	assert(def is Dictionary and def.has("instances"), "Invalid world JSON: " + def_path)

	# Apply optional layout edits from transport.json (e.g. grocery closed doorway!)
	var instances: Array = def["instances"].duplicate(true)
	var colliders: Array = def.get("colliders", []).duplicate(true)
	if layout_variant != "default":
		var tdefs = JSON.parse_string(FileAccess.get_file_as_string(repo_root.path_join("web/worlds/transport.json")))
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
	bld_root.name = world_id + "_" + layout_variant
	bld_root.position = offset
	bld_root.rotation.y = yaw
	bld_root.scale = Vector3.ONE * scale_s
	add_child(bld_root)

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
		instance_count += 1

		# Register interactive doors inside coastal_entry_bay
		if aid == "coastal_entry_bay":
			_register_door_hinges(copy)
		# Register foliage for live vs frozen wind shadow testing
		if "olive" in aid or "aspidistra" in aid or "grass" in aid:
			_collect_foliage(copy, float(at[0]) * 1.45 + float(at[2]) * 0.29)
		# Add collision to tabletops & counters so player can place lamps accurately via raycast!
		if aid in ["cafe_bistro_table", "cafe_service_counter", "cafe_window_bench", "coastal_oak_floor", "coastal_stone_paving", "coastal_gravel_terrain", "coastal_lime_wall", "coastal_window_bay", "coastal_entry_bay"]:
			_add_raycast_surface_colliders(copy, purpose)

	# Build player wall colliders from def.colliders
	var col_body = StaticBody3D.new()
	col_body.name = "WallColliders"
	col_body.collision_layer = 1
	bld_root.add_child(col_body)
	for rect in colliders:
		var x0 = float(rect[0]); var x1 = float(rect[1])
		var z0 = float(rect[2]); var z1 = float(rect[3])
		var cs = CollisionShape3D.new()
		var box = BoxShape3D.new()
		box.size = Vector3(max(0.05, abs(x1 - x0)), 3.1, max(0.05, abs(z1 - z0)))
		cs.shape = box
		cs.position = Vector3((x0 + x1) * 0.5, 1.55, (z0 + z1) * 0.5)
		col_body.add_child(cs)

	# Ground / floor slab collider for CharacterBody3D walking
	var floor_cs = CollisionShape3D.new()
	var floor_box = BoxShape3D.new()
	floor_box.size = Vector3(36.0, 0.2, 30.0)
	floor_cs.shape = floor_box
	floor_cs.position = Vector3(0.0, -0.1, 3.0)
	col_body.add_child(floor_cs)

	# Mount fixed world fixtures (unified contract formula!)
	for fx in def.get("fixtures", []):
		var spot = SpotLight3D.new()
		spot.name = world_id + "_" + str(fx["id"])
		var at = fx["at"]
		var tgt = fx["target"]
		spot.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
		spot.light_color = Color.html(fx["color"])
		var base_e = float(fx["intensity"]) * LightingEnvScript.FIXED_SPOT_ENERGY_SCALE * scale_s * scale_s
		spot.light_energy = base_e
		spot.light_indirect_energy = LightingEnvScript.FIXED_SPOT_INDIRECT_ENERGY
		spot.spot_range = 8.5 * scale_s
		spot.spot_angle = rad_to_deg(float(fx["angle"]))
		spot.spot_angle_attenuation = float(fx.get("penumbra", 0.56))
		spot.spot_attenuation = 2.0
		spot.shadow_enabled = bool(fx.get("shadow", true))
		spot.shadow_bias = 0.03
		spot.shadow_normal_bias = 1.2
		spot.light_size = 0.06 * scale_s
		bld_root.add_child(spot)
		spot.look_at(bld_root.to_global(Vector3(float(tgt[0]), float(tgt[1]), float(tgt[2]))), Vector3.UP)
		lighting.register_fixed_light(spot, base_e, world_id)

	# Per-building Box-Projected ReflectionProbe (restores crisp night interior glass & metal reflections!)
	var region = def["region"]
	var rmin = Vector3(float(region["min"][0]), max(0.0, float(region["min"][1])), float(region["min"][2]))
	var rmax = Vector3(float(region["max"][0]), float(region["max"][1]) + 0.65, float(region["max"][2]))
	var rcenter = (rmin + rmax) * 0.5
	var rsize = (rmax - rmin)

	var probe = ReflectionProbe.new()
	probe.name = world_id + "_ReflProbe"
	probe.position = Vector3(rcenter.x, 1.55, rcenter.z)
	probe.size = rsize + Vector3(0.15, 0.25, 0.15)
	probe.box_projection = true
	probe.interior = true
	probe.enable_shadows = true
	probe.intensity = 1.0
	probe.max_distance = 18.0
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	bld_root.add_child(probe)
	lighting.register_reflection_probe(probe)

	# Local VoxelGI volume (kept hidden by default in SDFGI mode; baked on demand for SDFGI vs VoxelGI control!)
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
		"layout": layout_variant,
		"node": bld_root,
		"def": def,
		"offset": offset,
		"instanceCount": instance_count,
		"reflProbe": probe,
		"voxelGI": vgi,
	}
	mounted_buildings.append(rec)
	return rec

func bake_all_voxel_gi() -> float:
	var t0 = Time.get_ticks_usec()
	for b in mounted_buildings:
		var vgi: VoxelGI = b["voxelGI"]
		if is_instance_valid(vgi):
			vgi.bake(b["node"], false)
	return float(Time.get_ticks_usec() - t0) / 1000.0

func add_ocean_plane() -> MeshInstance3D:
	var plane = MeshInstance3D.new()
	plane.name = "CoastalOceanPlane"
	var pm = PlaneMesh.new()
	pm.size = Vector2(310, 210)
	plane.mesh = pm
	var wm = StandardMaterial3D.new()
	wm.albedo_color = Color.html("#246c79")
	wm.roughness = 0.26
	wm.metallic = 0.28
	plane.material_override = wm
	plane.position = Vector3(0, -0.28, -110)
	plane.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(plane)
	lighting.register_ocean_material(wm)
	return plane

func _register_door_hinges(entry_bay: Node3D) -> void:
	for c in entry_bay.get_children():
		if "door hinge" in c.name.to_lower() or "door_hinge" in c.name.to_lower():
			# In kit.glb, default door leaf is held open at +83 deg (1.4486 rad); closed is 0 rad!
			var open_y = c.rotation.y
			var closed_y = 0.0
			# Add dynamic door collision box on layer 1+2 so closing door physically blocks passage!
			var sb = AnimatableBody3D.new()
			sb.name = "DoorLeafCollider"
			sb.collision_layer = 3
			var cs = CollisionShape3D.new()
			var b = BoxShape3D.new()
			b.size = Vector3(1.16, 2.34, 0.08)
			cs.shape = b
			cs.position = Vector3(0.58, 1.18, 0.0)
			sb.add_child(cs)
			c.add_child(sb)
			interactive_doors.append({
				"pivot": c,
				"openYaw": open_y,
				"closedYaw": closed_y,
				"isOpen": true,
				"body": sb,
			})

func toggle_nearest_door(player_pos: Vector3, max_dist: float = 3.2) -> String:
	var best = null
	var best_d = max_dist
	for d in interactive_doors:
		var dist = d["pivot"].global_position.distance_to(player_pos)
		if dist < best_d:
			best_d = dist
			best = d
	if best == null:
		return "附近无可交互门"
	best["isOpen"] = not best["isOpen"]
	best["pivot"].rotation.y = best["openYaw"] if best["isOpen"] else best["closedYaw"]
	lighting.refresh_reflection_probes()
	return "门已打开" if best["isOpen"] else "门已关闭"

func set_all_doors_open(open_state: bool) -> void:
	for d in interactive_doors:
		d["isOpen"] = open_state
		d["pivot"].rotation.y = d["openYaw"] if open_state else d["closedYaw"]

func _add_raycast_surface_colliders(node: Node3D, purpose: String) -> void:
	# Layer 2 = placement raycast targets (tables, counters, floors, walls)
	for child in node.get_children():
		if child is MeshInstance3D and child.mesh != null:
			var nm = child.name.to_lower()
			if "glazing" in nm or "glass" in nm:
				continue
			var aabb = child.mesh.get_aabb()
			if aabb.size.length() < 0.05:
				continue
			var sb = StaticBody3D.new()
			sb.collision_layer = 2
			sb.collision_mask = 0
			var cs = CollisionShape3D.new()
			var box = BoxShape3D.new()
			box.size = Vector3(max(0.02, aabb.size.x), max(0.02, aabb.size.y), max(0.02, aabb.size.z))
			cs.shape = box
			cs.position = aabb.position + aabb.size * 0.5
			sb.add_child(cs)
			child.add_child(sb)
		elif child is Node3D:
			_add_raycast_surface_colliders(child, purpose)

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

func update_wind(dt: float) -> void:
	if not wind_enabled:
		return
	wind_time += dt
	var amp = 0.032 if lighting.current_weather == "day" else 0.055
	for f in foliage_nodes:
		if is_instance_valid(f["node"]):
			f["node"].rotation.x = f["baseX"] + sin(wind_time * 1.62 + f["phase"]) * amp * 0.65
			f["node"].rotation.z = f["baseZ"] + sin(wind_time * 1.29 + f["phase"] * 0.71) * amp
