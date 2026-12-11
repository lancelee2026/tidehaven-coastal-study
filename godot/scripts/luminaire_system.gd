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
const DIFFUSE_SHADE_ENERGY_SCALE := 0.092
const PRIMARY_INDIRECT_ENERGY := 1.35

# Physics layers:
#   Layer 1 (bit 1): Walls, doors, structural colliders, floors/terrain
#   Layer 2 (bit 2): Support surfaces tagged with meta "surface_type" (floor/porch/terrain/tabletop/counter/desk/bench/shelf)
#   Layer 4 (bit 4): Player capsule
#   Layer 8 (bit 8): Placed item footprint colliders (prevents overlapping items!)
const LAYER_WALLS := 1
const LAYER_SURFACES := 2
const LAYER_ITEMS := 8
const LAYER_PLAYER := 4

var contract: Dictionary = {}
var library
var lighting
var storage_scope: String = "cottage"
var town_layout: Node3D
var home_placement_guard: Callable
signal item_changed(instance_id: String)
var _placement_shapes: Dictionary = {}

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
	var types := ["shared_coastal_table_lamp", "shared_coastal_floor_lamp", "shared_coastal_flashlight",
		"shared_coastal_candlestick", "shared_cove_aspidistra", "shared_cove_stoneware"]
	if home_placement_guard.is_valid():
		for aid in contract["items"]:
			if contract["items"][aid].get("feature") == "g31":
				types.append(aid)
	for aid in types:
		if contract["items"].has(aid) and bool(contract["items"][aid].get("placeableByPlayer", false)):
			out.append(aid)
	return out

func get_label(asset_id: String) -> String:
	return str(contract["items"].get(asset_id, {}).get("label", asset_id))

func validate_placement(space: PhysicsDirectSpaceState3D, ray_origin: Vector3, ray_dir: Vector3, asset_id: String, ignore_uid: String = "",
		yaw_offset: float = 0.0, fixed_yaw: float = NAN) -> Dictionary:
	if not contract["items"].has(asset_id):
		return {"valid": false, "reason": "UNKNOWN_ITEM"}
	var spec: Dictionary = contract["items"][asset_id]
	var strict := home_placement_guard.is_valid()
	if not bool(spec.get("placeableByPlayer", false)) or (spec.has("feature") and not strict):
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

	var he: Array = spec["halfExtentsM"]
	var half_ext := Vector3(float(he[0]), float(he[1]), float(he[2]))
	var bottom := hit_pos + Vector3.UP * float(spec.get("bottomAnchorY", 0.0))
	var yaw := (atan2(ray_dir.x, ray_dir.z) + yaw_offset) if is_nan(fixed_yaw) else fixed_yaw
	var axes := Basis(Vector3.UP, yaw)
	var result := {"valid": false, "at": bottom, "yaw": yaw, "surfaceType": surface_type, "halfExtents": half_ext}

	# Floor and tabletop physics use the dimensions of the committed instance.
	var shape_key := asset_id + ("_strict" if strict else "")
	if not _placement_shapes.has(shape_key):
		var shape := BoxShape3D.new()
		shape.size = half_ext * 2.0
		shape.size.y = maxf(.009 if strict else .04, shape.size.y - (.012 if strict else .04))
		_placement_shapes[shape_key] = shape
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = _placement_shapes[shape_key]
	var lift := .006 if strict else float(spec.get("minClearanceM", .02))
	shape_q.transform = Transform3D(axes, bottom + Vector3.UP * (half_ext.y + lift))
	shape_q.collision_mask = LAYER_WALLS | LAYER_ITEMS
	if strict:
		shape_q.collision_mask |= LAYER_PLAYER | LAYER_SURFACES
	var shape_exclude := exclude_rids.duplicate()
	if collider is CollisionObject3D:
		shape_exclude.append(collider.get_rid())
	shape_q.exclude = shape_exclude
	var hits := space.intersect_shape(shape_q, 1)
	if not hits.is_empty():
		var blocker: Object = hits[0].get("collider")
		result.reason = "OVERLAP_OR_CLIPPING:" + (str(blocker.name) if blocker is Node else "obstacle")
		return result

	var elevated: bool = surface_type in ["tabletop", "counter", "desk", "bench", "shelf"]
	if elevated or (strict and spec.get("feature") == "g31"):
		var inset := .985 if strict else .72
		var rx := half_ext.x * inset if strict else minf(half_ext.x, half_ext.z) * inset
		var rz := half_ext.z * inset if strict else rx
		for x: float in [-rx, rx]:
			for z: float in [-rz, rz]:
				var corner := Vector3(x, 0, z)
				var cp := hit_pos + (axes * corner if strict else corner)
				var dq := PhysicsRayQueryParameters3D.create(cp + Vector3.UP * .08, cp - Vector3.UP * .10, LAYER_SURFACES)
				dq.exclude = exclude_rids
				var dh := space.intersect_ray(dq)
				if dh.is_empty() or absf(dh.position.y - hit_pos.y) > .04 or (strict and dh.collider != collider):
					result.reason = "UNSUPPORTED_OVERHANG"
					return result
	if strict:
		var reason: String = home_placement_guard.call(spec, result, exclude_rids)
		if reason != "":
			result.reason = reason
			return result
	result.valid = true
	result.reason = "OK"
	return result

func spawn(asset_id: String, at: Vector3, yaw: float = 0.0, enabled: bool = true, intensity_scale: float = 1.0, custom_id: String = "", surface_type: String = "floor", owned_by_player: bool = false, catalog_item_id: String = "") -> Dictionary:
	if not contract["items"].has(asset_id) or not library.has_asset(asset_id):
		return {}
	if custom_id != "" and by_id.has(custom_id):
		return {}
	var item_spec: Dictionary = get_item_spec(asset_id)
	var lspec = item_spec.get("luminaire", null)
	var is_luminaire = (lspec is Dictionary) and not lspec.is_empty()
	seq += 1
	var uid = custom_id if custom_id != "" else ("%s-%s-%d" % [storage_scope, asset_id.replace("shared_coastal_", "").replace("shared_cove_", ""), seq])
	while by_id.has(uid):
		seq += 1
		uid = "%s-%s-%d" % [storage_scope, asset_id.replace("shared_coastal_", "").replace("shared_cove_", ""), seq]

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

		if lt != "flashlight-beam":
			var pt = OmniLight3D.new()
			pt.name = uid + "_omni"
			pt.position = anchor
			pt.light_color = light_col
			pt.omni_range = float(beam["distance"])
			pt.omni_attenuation = 2.0 if lt == "candle-omni" else 1.65
			pt.light_size = float(lspec["physicalRadiusM"])
			pt.light_indirect_energy = PRIMARY_INDIRECT_ENERGY
			if lt.begins_with("shaded-"):
				pt.light_cull_mask &= ~AssetLibrary.DIFFUSER_LAYER
				pt.light_specular = 0.18
			pt.shadow_enabled = bool(lspec.get("shadowPolicy", {}).get("castShadow", true))
			pt.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID if (lighting == null or lighting.energy_opt_enabled) else OmniLight3D.SHADOW_CUBE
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
	item_changed.emit(uid)
	return rec

func _bind_luminaire_meshes(node: Node, hints: Array, shade_hint: String, light_col: Color, shade_col: Color, emissive_mats: Array, shade_mats: Array) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var base_name = mi.name
		var is_emit = (base_name in hints)
		var is_shade = (shade_hint != "" and base_name == shade_hint)
		if is_emit or is_shade:
			if is_shade:
				mi.layers = AssetLibrary.DIFFUSER_LAYER
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh:
				for s in range(mi.mesh.get_surface_count()):
					var m = mi.get_active_material(s)
					if m is StandardMaterial3D:
						var dup: StandardMaterial3D = m.duplicate()
						dup.emission_enabled = true
						dup.emission = light_col if is_emit else shade_col
						if is_shade:
							dup.roughness = maxf(dup.roughness, 0.76)
							dup.backlight_enabled = true
							dup.backlight = shade_col * 0.08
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
	var p_light: Light3D = rec["primaryLight"]
	var energy_scale := SPOT_ENERGY_SCALE
	if p_light is OmniLight3D:
		# One bulb at the model's emitter anchor. A diffuse shade redistributes
		# the outgoing beam and its cloth radiance only describes the visible shade.
		energy_scale = OMNI_ENERGY_SCALE if spec["lightType"] == "candle-omni" else DIFFUSE_SHADE_ENERGY_SCALE
	p_light.light_energy = base_i * energy_scale
	p_light.visible = eff > 0.001

	var bulb_e = min(1.25, 0.63 * eff) if eff > 0.001 else 0.0
	for m in rec["emissiveMats"]:
		m.emission_energy_multiplier = bulb_e
	var shade_gain = float(spec.get("shade", {}).get("shadeEmissiveGain", 0.0))
	var shade_e = shade_gain * min(1.4, eff) if eff > 0.001 else 0.0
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
	item_changed.emit(uid)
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
	item_changed.emit(uid)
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
