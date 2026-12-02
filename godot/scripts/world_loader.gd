extends Node3D
class_name WorldLoader

# TE-G02 Self-Contained Data-Driven World Loader (res:// ONLY, ZERO repo_root!).
# - Supports BOTH:
#   1. Modular architecture worlds (coastal_cafe_01, coastal_grocery_01, rendering_lab_01, coexist)
#   2. Migrated A-series Seaside Cottage Phase 1 (cottage_a87_phase1) with:
#      * Real HeightMapShape3D sloped coastal terrain from res://assets/data/ground-height.bin
#      * House interior floor slab + pergola porch + stone steps ramp colliders (ZERO walking on air!)
#      * All survey.json wall & furniture colliders (blocks)
#      * Interactive Front Door (hinged) AND Bedroom Pocket Door (sliding) with real AnimatableBody3D collision
#      * Real A8.5 fixed fixtures via shared LightingEnvironment (ZERO cottage-specific GI/exposure hacks!)
#      * Explicit "surface_type" physics metadata on ALL support surfaces for strict item placement!

const LightingEnvScript = preload("res://scripts/lighting_env.gd")

var library
var lighting

var mounted_buildings: Array = [] # [{id, node, def, offset, reflProbes, voxelGI}]
var interactive_doors: Array = [] # [{id, label, kind, pivot, nodes, openVal, closedVal, isOpen, body}]
var foliage_nodes: Array = []     # [{node, baseX, baseZ, phase}]
var wind_enabled: bool = true
var wind_time: float = 0.0

func setup(p_library, p_lighting) -> void:
	library = p_library
	lighting = p_lighting

func clear_all() -> void:
	lighting.clear_scene_bindings()
	interactive_doors.clear()
	foliage_nodes.clear()
	mounted_buildings.clear()
	for c in get_children():
		remove_child(c)
		c.free()

func load_world_def(world_id: String) -> Dictionary:
	var def_path = "res://assets/data/worlds/" + world_id + ".json"
	assert(FileAccess.file_exists(def_path), "Missing world JSON in res://assets/data/worlds/: " + def_path)
	var def = JSON.parse_string(FileAccess.get_file_as_string(def_path))
	assert(def is Dictionary, "Invalid world JSON: " + def_path)
	return def

func mount_world(world_id: String, offset: Vector3 = Vector3.ZERO, yaw: float = 0.0, scale_s: float = 1.0, skip_terrain: bool = false, layout_variant: String = "default") -> Dictionary:
	var def: Dictionary = load_world_def(world_id)
	if str(def.get("kind", "modular")) == "monolithic_glb":
		return _mount_monolithic_world(world_id, def, offset, yaw, scale_s)
	return _mount_modular_world(world_id, def, offset, yaw, scale_s, skip_terrain, layout_variant)

func _mount_monolithic_world(world_id: String, def: Dictionary, offset: Vector3, yaw: float, scale_s: float) -> Dictionary:
	var bld_root = Node3D.new()
	bld_root.name = world_id
	bld_root.position = offset
	bld_root.rotation.y = yaw
	bld_root.scale = Vector3.ONE * scale_s
	add_child(bld_root)

	var fixture_emissives: Array = []
	var glb_root = library.load_monolithic_world_glb(str(def["glbResPath"]), fixture_emissives)
	bld_root.add_child(glb_root)
	lighting.register_fixture_emissives(fixture_emissives)

	# 1. Build REAL HeightMapShape3D sloped coastal terrain + interior/porch floor slab + steps ramp!
	_build_cottage_terrain_and_floor_colliders(bld_root, def)

	# 2. Build all survey.json wall & furniture colliders (layer 1)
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

	# 3. Tag cottage tabletops/counters/desks/benches as Layer-2 support surfaces for strict item placement!
	_add_cottage_support_surface_colliders(glb_root)

	# 4. Hook BOTH interactive Front Door (hinged) AND Bedroom Pocket Door (sliding)!
	_setup_cottage_doors(bld_root, glb_root, def.get("doors", []))

	# 5. Mount clean courtyard instanced olive trees from shared AssetLibrary
	for cp in def.get("courtyardProps", []):
		var aid = str(cp["asset"])
		if library.has_asset(aid):
			var copy = library.instantiate(aid, false)
			var at = cp["at"]
			copy.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
			copy.rotation.y = float(cp.get("yaw", 0.0))
			copy.scale = Vector3.ONE * float(cp.get("scale", 1.0))
			bld_root.add_child(copy)
			_collect_foliage(copy, float(at[0]) * 1.1 + float(at[2]) * 0.4)

	# 6. Mount standardized A8.5 fixed fixtures through shared LightingEnvironment (zero cottage hacks!)
	for fx in def.get("fixtures", []):
		var at = fx["at"]
		var pos = Vector3(float(at[0]), float(at[1]), float(at[2]))
		var col = Color.html(str(fx["color"]))
		var ftype = str(fx.get("type", "omni"))
		if ftype == "spot" and fx.has("target"):
			var spot = SpotLight3D.new()
			spot.name = str(fx["id"])
			spot.position = pos
			spot.light_color = col
			var base_e = float(fx["intensity"]) * LightingEnvScript.FIXED_SPOT_ENERGY_SCALE
			spot.light_energy = base_e
			spot.light_indirect_energy = LightingEnvScript.FIXED_SPOT_INDIRECT_ENERGY
			spot.spot_range = 7.5
			spot.spot_angle = rad_to_deg(float(fx.get("angle", 0.88)))
			spot.spot_angle_attenuation = float(fx.get("penumbra", 0.62))
			spot.spot_attenuation = 2.0
			spot.light_size = float(fx.get("radius", 0.06))
			spot.shadow_enabled = bool(fx.get("shadow", false))
			spot.shadow_bias = 0.03
			spot.shadow_normal_bias = 1.15
			bld_root.add_child(spot)
			var tgt = fx["target"]
			spot.look_at(bld_root.to_global(Vector3(float(tgt[0]), float(tgt[1]), float(tgt[2]))), Vector3.UP)
			lighting.register_fixed_light(spot, base_e, world_id)
		else:
			var pt = OmniLight3D.new()
			pt.name = str(fx["id"])
			pt.position = pos
			pt.light_color = col
			var base_e = float(fx["intensity"]) * LightingEnvScript.FIXED_OMNI_ENERGY_SCALE
			pt.light_energy = base_e
			pt.light_indirect_energy = LightingEnvScript.FIXED_SPOT_INDIRECT_ENERGY
			pt.omni_range = 6.8
			pt.omni_attenuation = 2.0
			pt.light_size = float(fx.get("radius", 0.055))
			pt.shadow_enabled = bool(fx.get("shadow", false))
			pt.shadow_bias = 0.035
			pt.shadow_normal_bias = 1.1
			bld_root.add_child(pt)
			lighting.register_fixed_light(pt, base_e, world_id)

	# 7. Per-room Box-Projected ReflectionProbes + optional local VoxelGI volume
	var probes: Array = []
	for rm in def.get("rooms", []):
		var rmin = Vector3(float(rm["min"][0]), float(rm["min"][1]), float(rm["min"][2]))
		var rmax = Vector3(float(rm["max"][0]), float(rm["max"][1]), float(rm["max"][2]))
		var rc = (rmin + rmax) * 0.5
		var rs = (rmax - rmin)
		var probe = ReflectionProbe.new()
		probe.name = world_id + "_" + str(rm["id"]) + "_ReflProbe"
		probe.position = rc
		probe.size = rs + Vector3(0.2, 0.25, 0.2)
		probe.box_projection = true
		probe.interior = true
		probe.enable_shadows = true
		probe.intensity = 1.0
		probe.max_distance = 18.0
		probe.update_mode = ReflectionProbe.UPDATE_ONCE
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

	var rec = {
		"id": world_id,
		"layout": "default",
		"node": bld_root,
		"def": def,
		"offset": offset,
		"instanceCount": 1,
		"reflProbes": probes,
		"voxelGI": vgi,
	}
	mounted_buildings.append(rec)
	return rec

func _build_cottage_terrain_and_floor_colliders(bld_root: Node3D, def: Dictionary) -> void:
	var terr: Dictionary = def["terrain"]
	var fy = float(def.get("floorY", 2.68))

	# A. Real HeightMapShape3D from res://assets/data/ground-height.bin (exact Blender sloped courtyard!)
	var hpath = str(terr["heightFile"])
	if FileAccess.file_exists(hpath):
		var raw: PackedByteArray = FileAccess.get_file_as_bytes(hpath)
		var g = terr["grid"] # [xmin, xmax, ymin, ymax, nx, ny] (Blender XY -> Godot X, Z=-Y)
		var xmin = float(g[0]); var xmax = float(g[1])
		var ymin = float(g[2]); var ymax = float(g[3])
		var nx = int(g[4]); var ny = int(g[5])
		var floats: PackedFloat32Array = raw.to_float32_array()
		if floats.size() == nx * ny:
			# HeightMapShape3D maps X in [-w/2..+w/2], Z in [-d/2..+d/2] where row 0 is min Z (= -ymax)!
			var map_data := PackedFloat32Array()
			map_data.resize(nx * ny)
			for iz in range(ny):
				var by_idx = (ny - 1) - iz # flip Y so row 0 corresponds to z_min = -ymax
				for ix in range(nx):
					map_data[iz * nx + ix] = floats[by_idx * nx + ix]
			var hm = HeightMapShape3D.new()
			hm.map_width = nx
			hm.map_depth = ny
			hm.map_data = map_data
			var tbody = StaticBody3D.new()
			tbody.name = "CoastalTerrainCollider"
			tbody.collision_layer = 3 # Layer 1 (walk) + Layer 2 (terrain surface placement)
			tbody.collision_mask = 0
			tbody.set_meta("surface_type", "terrain")
			var tcs = CollisionShape3D.new()
			tcs.shape = hm
			var sx = (xmax - xmin) / float(nx - 1)
			var sz = (ymax - ymin) / float(ny - 1)
			tcs.scale = Vector3(sx, 1.0, sz)
			tcs.position = Vector3((xmin + xmax) * 0.5, 0.0, -(ymin + ymax) * 0.5)
			tbody.add_child(tcs)
			bld_root.add_child(tbody)

	# B. Exact interior house floor slab (Y = 2.68) tagged surface_type="floor"
	var hw = terr["houseRectBlenderXY"] # [w, e, s, n]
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

	# C. Pergola porch slab (Y = 2.68) tagged surface_type="porch"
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

	# D. Smooth stone-steps ramp from sloped courtyard up onto porch (matches walk.js exact slope 0.34!)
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

func _add_cottage_support_surface_colliders(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		var nm = node.name.to_lower()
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
			var dc = dcfg["doorCenter"]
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
			body.add_child(cs)
			var closed_pos = Vector3(float(dc[0]), float(dc[1]), float(dc[2]))
			var delta_arr = dcfg["openSlideDelta"]
			var slide_delta = Vector3(float(delta_arr[0]), float(delta_arr[1]), float(delta_arr[2]))
			bld_root.add_child(body)
			var start_open = bool(dcfg.get("startOpen", true))
			var rec = {
				"id": str(dcfg["id"]),
				"label": str(dcfg.get("label", "移门")),
				"kind": "pocket_slide",
				"anchorPos": closed_pos,
				"nodes": matched,
				"basePositions": base_positions,
				"slideDelta": slide_delta,
				"isOpen": start_open,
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
			body.add_child(cs)
			pivot.add_child(body)
			var found_door: Array = []
			_find_nodes_by_prefixes(glb_root, [str(dcfg.get("nodeHint", "door"))], found_door)
			var door_vis = null
			for fd in found_door:
				if fd.name.to_lower() == "door":
					door_vis = fd
					break
			if door_vis == null:
				var mi = MeshInstance3D.new()
				var bm = BoxMesh.new()
				bm.size = Vector3(float(lsz[0]), float(lsz[1]), float(lsz[2]))
				mi.mesh = bm
				mi.position = cs.position
				var dm = StandardMaterial3D.new()
				dm.albedo_color = Color.html("#3d5a58")
				dm.roughness = 0.62
				mi.material_override = dm
				mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
				pivot.add_child(mi)
			var rec = {
				"id": str(dcfg["id"]),
				"label": str(dcfg.get("label", "门")),
				"kind": "hinged",
				"pivot": pivot,
				"openYaw": float(dcfg.get("openYaw", 1.48)),
				"closedYaw": float(dcfg.get("closedYaw", 0.0)),
				"isOpen": bool(dcfg.get("startOpen", true)),
				"body": body,
				"shape": cs,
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
	if d["kind"] == "pocket_slide":
		var off: Vector3 = d["slideDelta"] if bool(d["isOpen"]) else Vector3.ZERO
		for i in range(d["nodes"].size()):
			var n = d["nodes"][i]
			if is_instance_valid(n):
				n.position = d["basePositions"][i] + off
		if is_instance_valid(d["body"]):
			d["body"].position = d["anchorPos"] + off
	else:
		if is_instance_valid(d["pivot"]):
			d["pivot"].rotation.y = d["openYaw"] if bool(d["isOpen"]) else d["closedYaw"]
	if d.has("shape") and is_instance_valid(d["shape"]):
		d["shape"].disabled = bool(d["isOpen"])

func _mount_modular_world(world_id: String, def: Dictionary, offset: Vector3, yaw: float, scale_s: float, skip_terrain: bool, layout_variant: String) -> Dictionary:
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

		if aid == "coastal_entry_bay":
			_register_door_hinges(copy)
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
		# Thin structural walls get full 3.1m height; compact interior furniture blocks get waist height (0.72m)
		# so tabletops above 0.74m remain open air for valid item placement while still blocking player walk!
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
	floor_box.size = Vector3(36.0, 0.2, 30.0)
	floor_cs.shape = floor_box
	floor_cs.position = Vector3(0.0, -0.1, 3.0)
	floor_body.add_child(floor_cs)
	bld_root.add_child(floor_body)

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
		"reflProbes": [probe],
		"voxelGI": vgi,
	}
	mounted_buildings.append(rec)
	return rec

func _surface_type_for_asset(aid: String) -> String:
	match aid:
		"cafe_bistro_table": return "tabletop"
		"cafe_service_counter": return "counter"
		"cafe_window_bench": return "bench"
		"coastal_oak_floor": return "floor"
		"coastal_stone_paving": return "porch"
		"coastal_gravel_terrain": return "terrain"
		"coastal_lime_wall", "coastal_window_bay", "coastal_entry_bay": return "wall"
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

func _register_door_hinges(entry_bay: Node3D) -> void:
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
			cs.disabled = true
			sb.add_child(cs)
			c.add_child(sb)
			interactive_doors.append({
				"id": "entry_door_" + str(interactive_doors.size()),
				"label": "入口门",
				"kind": "hinged",
				"pivot": c,
				"openYaw": open_y,
				"closedYaw": 0.0,
				"isOpen": true,
				"body": sb,
				"shape": cs,
			})

func toggle_nearest_door(player_pos: Vector3, max_dist: float = 3.5) -> String:
	var best = null
	var best_d = max_dist
	for d in interactive_doors:
		var pos: Vector3 = d["anchorPos"] if d["kind"] == "pocket_slide" else d["pivot"].global_position
		var dist = pos.distance_to(player_pos)
		if dist < best_d:
			best_d = dist
			best = d
	if best == null:
		return "附近无可交互门"
	best["isOpen"] = not bool(best["isOpen"])
	_apply_door_state(best)
	lighting.refresh_reflection_probes()
	return str(best["label"]) + (" 已打开" if best["isOpen"] else " 已关闭")

func set_all_doors_open(open_state: bool) -> void:
	for d in interactive_doors:
		d["isOpen"] = open_state
		_apply_door_state(d)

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

func update_wind(dt: float) -> void:
	if not wind_enabled:
		return
	wind_time += dt
	var amp = 0.032 if lighting.current_weather == "day" else 0.055
	for f in foliage_nodes:
		if is_instance_valid(f["node"]):
			f["node"].rotation.x = f["baseX"] + sin(wind_time * 1.62 + f["phase"]) * amp * 0.65
			f["node"].rotation.z = f["baseZ"] + sin(wind_time * 1.29 + f["phase"] * 0.71) * amp
