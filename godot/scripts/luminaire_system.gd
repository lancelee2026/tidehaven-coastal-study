extends Node3D
class_name LuminaireSystem

# TE-G02 Unified Public Item & Luminaire Runtime (schemaVersion 1.0.0).
# - 100% driven by res://assets/data/items_contract.json (shared by placeable lamps AND held flashlight!).
# - STRICT Godot native physics placement validation (raycast + allowed surface_type + BoxShape3D overlap check):
#   * REJECTS ray miss (ZERO fixed-height fallback!), steep slopes, disallowed surfaces (walls/doors/tabletop for floor lamp),
#     out-of-range, wall clipping, and overlapping with other placed items!
#   * Failed move preserves the item's original transform untouched.
# - Stable instanceIds, world-scoped user:// persistence (no cross-scene bleed).

const SCHEMA_VERSION := "1.0.0"
const SPOT_ENERGY_SCALE := 0.30
const OMNI_ENERGY_SCALE := 0.34
const SHADE_UP_INDIRECT_ENERGY := 1.45
const PRIMARY_INDIRECT_ENERGY := 1.35

# Physics layers:
#   Layer 1 (bit 1): Walls, doors, structural colliders, floors/terrain
#   Layer 2 (bit 2): Support surfaces tagged with meta "surface_type" (floor/porch/terrain/tabletop/counter/desk/bench/shelf)
#   Layer 4 (bit 4): Player capsule
#   Layer 8 (bit 8): Placed item footprint colliders (prevents overlapping items!)
const LAYER_WALLS := 1
const LAYER_SURFACES := 2
const LAYER_ITEMS := 8

var contract: Dictionary = {}
var library
var lighting
var storage_scope: String = "cottage"
var town_layout: Node3D

var entries: Array = [] # Array[Dictionary]
var by_id: Dictionary = {}
var seq: int = 0

func setup(p_library, p_lighting) -> void:
	library = p_library
	lighting = p_lighting
	var ctxt = FileAccess.get_file_as_string("res://assets/data/items_contract.json")
	contract = JSON.parse_string(ctxt)
	assert(contract is Dictionary and contract.has("items"), "Invalid res://assets/data/items_contract.json")

func get_item_spec(asset_id: String) -> Dictionary:
	assert(contract["items"].has(asset_id), "Unknown item assetId in contract: " + asset_id)
	return contract["items"][asset_id]

func get_placeable_types() -> Array:
	var out: Array = []
	for aid in ["shared_coastal_table_lamp", "shared_coastal_floor_lamp", "shared_coastal_flashlight", "shared_coastal_candlestick", "shared_cove_aspidistra", "shared_cove_stoneware"]:
		if contract["items"].has(aid) and bool(contract["items"][aid].get("placeableByPlayer", false)):
			out.append(aid)
	return out

func get_label(asset_id: String) -> String:
	return str(contract["items"].get(asset_id, {}).get("label", asset_id))

func validate_placement(space: PhysicsDirectSpaceState3D, ray_origin: Vector3, ray_dir: Vector3, asset_id: String, ignore_uid: String = "") -> Dictionary:
	if not contract["items"].has(asset_id):
		return {"valid": false, "reason": "UNKNOWN_ITEM"}
	var spec: Dictionary = contract["items"][asset_id]
	if not bool(spec.get("placeableByPlayer", false)):
		return {"valid": false, "reason": "NOT_PLACEABLE_FIXED_TYPE"}

	var max_dist = float(spec.get("maxPlaceDistM", 4.2))
	var exclude_rids: Array = []
	if ignore_uid != "" and by_id.has(ignore_uid):
		var col_body = by_id[ignore_uid].get("colliderBody", null)
		if is_instance_valid(col_body):
			exclude_rids.append(col_body.get_rid())

	# 1. Raycast against BOTH walls/doors (layer 1) AND support surfaces (layer 2) AND items (layer 8)
	var ray_q = PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir.normalized() * max_dist, LAYER_WALLS | LAYER_SURFACES | LAYER_ITEMS)
	ray_q.exclude = exclude_rids
	var hit = space.intersect_ray(ray_q)
	if hit.is_empty():
		return {"valid": false, "reason": "NO_SURFACE_HIT_OUT_OF_RANGE"}

	var collider = hit["collider"]
	var hit_pos: Vector3 = hit["position"]
	var hit_norm: Vector3 = hit["normal"]
	var max_slope_cos = float(contract.get("maxSlopeCos", 0.90))
	if hit_norm.y < max_slope_cos:
		return {"valid": false, "reason": "SURFACE_TOO_STEEP_OR_WALL", "at": hit_pos}

	var surface_type = str(collider.get_meta("surface_type", "wall")) if collider != null else "unknown"
	var allowed: Array = spec.get("allowedSurfaces", [])
	if not (surface_type in allowed):
		return {"valid": false, "reason": "DISALLOWED_SURFACE:" + surface_type, "at": hit_pos, "surfaceType": surface_type}

	# 2. Native Godot BoxShape3D clearance & overlap query (reject wall clipping, door clipping, or item overlap!)
	var he = spec["halfExtentsM"]
	var half_ext = Vector3(float(he[0]), float(he[1]), float(he[2]))
	var clearance = float(spec.get("minClearanceM", 0.02))
	var shape = BoxShape3D.new()
	# Lift box slightly above supporting surface (+0.03m) so we only test side/top obstruction & other items
	shape.size = Vector3(max(0.04, half_ext.x * 2.0), max(0.04, half_ext.y * 2.0 - 0.04), max(0.04, half_ext.z * 2.0))
	var shape_q = PhysicsShapeQueryParameters3D.new()
	shape_q.shape = shape
	var yaw = atan2(ray_dir.x, ray_dir.z)
	var center = hit_pos + Vector3(0.0, half_ext.y + clearance, 0.0)
	shape_q.transform = Transform3D(Basis(Vector3.UP, yaw), center)
	shape_q.collision_mask = LAYER_WALLS | LAYER_ITEMS
	var shape_exclude = exclude_rids.duplicate()
	if collider != null and collider is CollisionObject3D:
		shape_exclude.append(collider.get_rid())
	shape_q.exclude = shape_exclude

	var hits = space.intersect_shape(shape_q, 4)
	if not hits.is_empty():
		var blocker = hits[0].get("collider", null)
		var bname = str(blocker.name) if blocker != null else "obstacle"
		return {"valid": false, "reason": "OVERLAP_OR_CLIPPING:" + bname, "at": hit_pos, "surfaceType": surface_type}

	# 3. Four-corner support check for elevated surfaces (prevents overhanging half-floating off table edge!)
	if surface_type in ["tabletop", "counter", "desk", "bench", "shelf"]:
		var r_chk = min(half_ext.x, half_ext.z) * 0.72
		for offs in [Vector3(r_chk, 0, r_chk), Vector3(-r_chk, 0, r_chk), Vector3(r_chk, 0, -r_chk), Vector3(-r_chk, 0, -r_chk)]:
			var cp = hit_pos + offs
			var dq = PhysicsRayQueryParameters3D.create(cp + Vector3(0, 0.08, 0), cp - Vector3(0, 0.10, 0), LAYER_SURFACES)
			dq.exclude = exclude_rids
			var dh = space.intersect_ray(dq)
			if dh.is_empty() or abs(dh["position"].y - hit_pos.y) > 0.04:
				return {"valid": false, "reason": "UNSUPPORTED_OVERHANG", "at": hit_pos, "surfaceType": surface_type}

	return {
		"valid": true,
		"reason": "OK",
		"at": hit_pos + Vector3(0.0, float(spec.get("bottomAnchorY", 0.0)), 0.0),
		"yaw": yaw,
		"surfaceType": surface_type,
	}

func spawn(asset_id: String, at: Vector3, yaw: float = 0.0, enabled: bool = true, intensity_scale: float = 1.0, custom_id: String = "", surface_type: String = "floor", owned_by_player: bool = false, catalog_item_id: String = "") -> Dictionary:
	var item_spec: Dictionary = get_item_spec(asset_id)
	var lspec = item_spec.get("luminaire", null)
	var is_luminaire = (lspec is Dictionary) and not lspec.is_empty()
	seq += 1
	var uid = custom_id if custom_id != "" else ("%s-%s-%d" % [storage_scope, asset_id.replace("shared_coastal_", "").replace("shared_cove_", ""), seq])
	if by_id.has(uid):
		remove(uid)

	var root = Node3D.new()
	root.name = "item_" + uid
	root.position = at
	root.rotation.y = yaw
	add_child(root)

	var model = library.instantiate(asset_id, false)
	root.add_child(model)

	# Native Godot footprint collider on LAYER_ITEMS (and LAYER_WALLS on floor/porch/terrain so Cat & Player physically collide!)
	var he = item_spec["halfExtentsM"]
	var col_body = StaticBody3D.new()
	col_body.name = "ItemFootprint_" + uid
	var block_walk = (surface_type in ["floor", "porch", "terrain"])
	col_body.collision_layer = (LAYER_ITEMS | LAYER_WALLS) if block_walk else LAYER_ITEMS
	col_body.collision_mask = 0
	col_body.set_meta("surface_type", "item")
	col_body.set_meta("item_id", uid)
	var cs = CollisionShape3D.new()
	var cbox = BoxShape3D.new()
	cbox.size = Vector3(float(he[0]) * 2.0, float(he[1]) * 2.0, float(he[2]) * 2.0)
	cs.shape = cbox
	cs.position = Vector3(0.0, float(he[1]), 0.0)
	col_body.add_child(cs)
	root.add_child(col_body)

	var emissive_mats: Array = []
	var shade_mats: Array = []
	var primary_light: Light3D = null
	var up_light: SpotLight3D = null

	if is_luminaire:
		var hints: Array = lspec.get("emissiveMeshHints", [])
		var shade_hint: String = str(lspec.get("shade", {}).get("shadeMeshHint", ""))
		var light_col = Color.html(lspec["color"])
		var shade_col = Color.html(lspec.get("shade", {}).get("translucencyTint", lspec["color"]))
		_bind_luminaire_meshes(model, hints, shade_hint, light_col, shade_col, emissive_mats, shade_mats)

		var anc = lspec["localEmitterAnchor"]
		var ldir = lspec["localDirection"]
		var anchor = Vector3(float(anc[0]), float(anc[1]), float(anc[2]))
		var dir_v = Vector3(float(ldir[0]), float(ldir[1]), float(ldir[2])).normalized()
		var beam: Dictionary = lspec["beam"]
		var lt: String = str(lspec["lightType"])

		if lt == "candle-omni":
			var pt = OmniLight3D.new()
			pt.name = uid + "_omni"
			pt.position = anchor
			pt.light_color = light_col
			pt.omni_range = float(beam["distance"])
			pt.omni_attenuation = 2.0
			pt.light_size = float(lspec["physicalRadiusM"])
			pt.light_indirect_energy = PRIMARY_INDIRECT_ENERGY
			pt.shadow_enabled = bool(lspec.get("shadowPolicy", {}).get("castShadow", true))
			pt.shadow_bias = 0.035
			pt.shadow_normal_bias = 1.1
			root.add_child(pt)
			primary_light = pt
		else:
			var spot = SpotLight3D.new()
			spot.name = uid + "_primary"
			spot.position = anchor
			spot.light_color = light_col
			spot.spot_range = float(beam["distance"])
			spot.spot_angle = rad_to_deg(float(beam["angle"]))
			spot.spot_angle_attenuation = float(beam["penumbra"])
			spot.spot_attenuation = 2.0
			spot.light_size = float(lspec["physicalRadiusM"])
			spot.light_indirect_energy = PRIMARY_INDIRECT_ENERGY
			spot.shadow_enabled = bool(lspec.get("shadowPolicy", {}).get("castShadow", true))
			spot.shadow_bias = 0.03
			spot.shadow_normal_bias = 1.15
			root.add_child(spot)
			var up_vec = Vector3.FORWARD if abs(dir_v.y) > 0.9 else Vector3.UP
			spot.look_at(root.to_global(anchor + dir_v), up_vec)
			primary_light = spot

			var up_ratio = float(beam.get("upwardFillRatio", 0.0))
			if up_ratio > 0.01:
				var us = SpotLight3D.new()
				us.name = uid + "_shade_up"
				var up_off = 0.14 if lt == "shaded-floor" else 0.10
				us.position = anchor + Vector3(0.0, up_off, 0.0)
				us.light_color = shade_col
				us.spot_range = float(beam["distance"]) * 0.85
				us.spot_angle = rad_to_deg(1.38)
				us.spot_angle_attenuation = 0.90
				us.spot_attenuation = 2.0
				us.light_indirect_energy = SHADE_UP_INDIRECT_ENERGY
				us.shadow_enabled = false
				root.add_child(us)
				us.look_at(root.to_global(us.position + Vector3.UP), Vector3.FORWARD)
				up_light = us

	var rec = {
		"id": uid,
		"assetId": asset_id,
		"catalogItemId": catalog_item_id,
		"ownedByPlayer": owned_by_player,
		"isLuminaire": is_luminaire,
		"itemSpec": item_spec,
		"spec": lspec if is_luminaire else {},
		"root": root,
		"colliderBody": col_body,
		"primaryLight": primary_light,
		"upLight": up_light,
		"emissiveMats": emissive_mats,
		"shadeMats": shade_mats,
		"enabled": enabled if is_luminaire else false,
		"intensityScale": intensity_scale,
		"surfaceType": surface_type,
		"worldScope": storage_scope,
	}
	entries.append(rec)
	by_id[uid] = rec
	if is_luminaire:
		_apply_state(rec)
	lighting.refresh_reflection_probes()
	return rec

func _bind_luminaire_meshes(node: Node, hints: Array, shade_hint: String, light_col: Color, shade_col: Color, emissive_mats: Array, shade_mats: Array) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var base_name = mi.name
		var is_emit = (base_name in hints)
		var is_shade = (shade_hint != "" and base_name == shade_hint)
		if is_emit or is_shade:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh:
				for s in range(mi.mesh.get_surface_count()):
					var m = mi.get_active_material(s)
					if m is StandardMaterial3D:
						var dup: StandardMaterial3D = m.duplicate()
						dup.emission_enabled = true
						dup.emission = light_col if is_emit else shade_col
						mi.set_surface_override_material(s, dup)
						if is_emit: emissive_mats.append(dup)
						else: shade_mats.append(dup)
	for c in node.get_children():
		_bind_luminaire_meshes(c, hints, shade_hint, light_col, shade_col, emissive_mats, shade_mats)

func _apply_state(rec: Dictionary) -> void:
	if not bool(rec.get("isLuminaire", true)) or rec.get("primaryLight", null) == null:
		return
	var eff = max(0.0, float(rec["intensityScale"])) if bool(rec["enabled"]) else 0.0
	var spec: Dictionary = rec["spec"]
	var base_i = float(spec["intensity"]) * eff
	var up_ratio = float(spec["beam"].get("upwardFillRatio", 0.0))
	var p_light: Light3D = rec["primaryLight"]
	var u_light = rec["upLight"]

	if p_light is OmniLight3D:
		p_light.light_energy = base_i * OMNI_ENERGY_SCALE
		p_light.visible = eff > 0.001
	else:
		var primary_share = (1.0 - up_ratio * 0.36) if u_light != null else 1.0
		p_light.light_energy = base_i * primary_share * SPOT_ENERGY_SCALE
		p_light.visible = eff > 0.001
		if u_light != null:
			u_light.light_energy = base_i * up_ratio * 0.58 * SPOT_ENERGY_SCALE
			u_light.visible = eff > 0.001

	var bulb_e = min(1.8, 0.95 * eff) if eff > 0.001 else 0.0
	for m in rec["emissiveMats"]:
		m.emission_energy_multiplier = bulb_e
	var shade_gain = float(spec.get("shade", {}).get("shadeEmissiveGain", 0.0))
	var shade_e = shade_gain * min(1.4, eff) * 1.15 if eff > 0.001 else 0.0
	for m in rec["shadeMats"]:
		m.emission_energy_multiplier = shade_e

func move_luminaire(uid: String, at: Vector3, yaw: float = 0.0, surface_type: String = "") -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["root"].position = at
	rec["root"].rotation.y = yaw
	if surface_type != "":
		rec["surfaceType"] = surface_type
		var block_walk = (surface_type in ["floor", "porch", "terrain"])
		if is_instance_valid(rec["colliderBody"]):
			rec["colliderBody"].collision_layer = (LAYER_ITEMS | LAYER_WALLS) if block_walk else LAYER_ITEMS
	lighting.refresh_reflection_probes()
	return true

func find_item_at_ray(space: PhysicsDirectSpaceState3D, origin: Vector3, dir: Vector3, max_dist: float = 3.2) -> Dictionary:
	var q = PhysicsRayQueryParameters3D.create(origin, origin + dir.normalized() * max_dist, LAYER_ITEMS | LAYER_WALLS)
	var hit = space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var col = hit.get("collider", null)
	if col != null and col.has_meta("item_id"):
		var uid = str(col.get_meta("item_id", ""))
		if by_id.has(uid):
			return by_id[uid]
	return {}

func rotate_by(uid: String, delta_rad: float) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["root"].rotation.y += delta_rad
	lighting.refresh_reflection_probes()
	return true

func set_enabled(uid: String, on: bool) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["enabled"] = on
	_apply_state(rec)
	lighting.refresh_reflection_probes()
	return on

func toggle_enabled(uid: String) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["enabled"] = not bool(rec["enabled"])
	_apply_state(rec)
	lighting.refresh_reflection_probes()
	return bool(rec["enabled"])

func remove(uid: String) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	var r: Node3D = rec["root"]
	if is_instance_valid(r):
		remove_child(r)
		r.queue_free()
	by_id.erase(uid)
	entries.erase(rec)
	lighting.refresh_reflection_probes()
	return true

func clear_all() -> void:
	for rec in entries.duplicate():
		remove(rec["id"])

func serialize() -> Dictionary:
	var items_out: Array = []
	for rec in entries:
		var p: Vector3 = rec["root"].position
		var item := {
			"instanceId": rec["id"],
			"assetId": rec["assetId"],
			"catalogItemId": str(rec.get("catalogItemId", "")),
			"ownedByPlayer": bool(rec.get("ownedByPlayer", false)),
			"worldScope": storage_scope,
			"surfaceType": rec.get("surfaceType", "floor"),
			"at": [snapped(p.x, 0.0001), snapped(p.y, 0.0001), snapped(p.z, 0.0001)],
			"yaw": snapped(rec["root"].rotation.y, 0.0001),
			"enabled": bool(rec["enabled"]),
			"intensityScale": snapped(float(rec["intensityScale"]), 0.001),
		}
		if is_instance_valid(town_layout):
			var building: String = town_layout.building_at(p)
			if building != "":
				var local: Vector3 = town_layout.world_to_local(building, p)
				item["buildingInstanceId"] = building
				item["localAt"] = [snappedf(local.x, 0.0001), snappedf(local.y, 0.0001), snappedf(local.z, 0.0001)]
				item["localYaw"] = snappedf(float(item["yaw"]) - town_layout.records[building]["node"].rotation.y, 0.0001)
		items_out.append(item)
	return {
		"schemaVersion": SCHEMA_VERSION,
		"worldScope": storage_scope,
		"items": items_out,
	}

func apply_serialized_items(items_list: Array) -> void:
	clear_all()
	for rec in items_list:
		var a: Array = rec["at"]
		var at := Vector3(float(a[0]), float(a[1]), float(a[2]))
		var yaw := float(rec["yaw"])
		var building := str(rec.get("buildingInstanceId",""))
		if is_instance_valid(town_layout) and town_layout.records.has(building) and rec.has("localAt"):
			var local: Array = rec["localAt"]
			at = town_layout.local_to_world(building, Vector3(float(local[0]),float(local[1]),float(local[2])))
			yaw = float(rec["localYaw"]) + town_layout.records[building]["node"].rotation.y
		spawn(
			str(rec["assetId"]),
			at,
			yaw,
			bool(rec.get("enabled", true)),
			float(rec.get("intensityScale", 1.0)),
			str(rec["instanceId"]),
			str(rec.get("surfaceType", "floor")),
			bool(rec.get("ownedByPlayer", false)),
			str(rec.get("catalogItemId", ""))
		)

func _save_path() -> String:
	return "user://te_g02_items_" + storage_scope + ".json"

func save_to_disk() -> Dictionary:
	var payload = serialize()
	var f = FileAccess.open(_save_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(payload, "  ") + "\n")
	f.close()
	return {
		"path": ProjectSettings.globalize_path(_save_path()),
		"count": payload["items"].size(),
		"payload": payload,
	}

func load_from_disk() -> Dictionary:
	var p = _save_path()
	if not FileAccess.file_exists(p):
		return {"loaded": false, "count": 0, "payload": {}}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (parsed is Dictionary) or not parsed.has("items"):
		return {"loaded": false, "count": 0, "payload": {}}
	if str(parsed.get("worldScope", "")) != storage_scope:
		return {"loaded": false, "count": 0, "reason": "SCOPE_MISMATCH", "payload": {}}
	apply_serialized_items(parsed["items"])
	return {"loaded": true, "count": entries.size(), "payload": serialize()}

func spawn_sample_set(world_name: String, world_def: Dictionary = {}) -> void:
	clear_all()
	if world_def.has("sampleLuminaires"):
		for item in world_def["sampleLuminaires"]:
			var a = item["at"]
			spawn(str(item["assetId"]), Vector3(float(a[0]), float(a[1]), float(a[2])), float(item.get("yaw", 0.0)), true, 1.0, str(item["id"]))
		return
	if world_name == "cafe":
		spawn("shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "cafe-table-1", "tabletop")
		spawn("shared_coastal_floor_lamp", Vector3(2.90, 0.0, -1.80), -0.6, true, 1.0, "cafe-floor-1", "floor")
		spawn("shared_coastal_candlestick", Vector3(-0.59, 0.76, -1.37), 0.2, true, 1.0, "cafe-candle-1", "tabletop")
		spawn("shared_coastal_flashlight", Vector3(-2.18, 1.056, -0.30), 1.45, true, 1.0, "cafe-torch-1", "counter")
	elif world_name == "grocery":
		spawn("shared_coastal_table_lamp", Vector3(-0.35, 0.76, 0.35), 0.2, true, 1.0, "groc-table-1", "tabletop")
		spawn("shared_coastal_floor_lamp", Vector3(-3.05, 0.0, -1.80), 0.5, true, 1.0, "groc-floor-1", "floor")
		spawn("shared_coastal_candlestick", Vector3(2.45, 0.76, -1.35), 0.0, true, 1.0, "groc-candle-1", "tabletop")
		spawn("shared_coastal_flashlight", Vector3(-0.45, 1.056, -1.45), 0.15, true, 1.0, "groc-torch-1", "counter")
	elif world_name == "coexist":
		spawn("shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "co-table-1", "tabletop")
		spawn("shared_coastal_floor_lamp", Vector3(11.5 - 2.4, 0.0, -1.0 - 1.5), 0.5, true, 1.0, "co-floor-1", "floor")
		spawn("shared_coastal_candlestick", Vector3(-10.0 + 0.3, 0.0, -2.0 - 0.6), 0.0, true, 1.0, "co-candle-1", "floor")
