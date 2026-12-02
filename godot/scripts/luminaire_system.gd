extends Node3D
class_name LuminaireSystem

# Declarative Luminaire Runtime for TE-G01 Godot Pilot.
# - 100% driven by web/assets/rc2/luminaires.json (zero per-room or per-prop light tweaks!).
# - Supports all 5 formal luminaires: coastal_opal_pendant, shared_coastal_table_lamp,
#   shared_coastal_floor_lamp, shared_coastal_flashlight, shared_coastal_candlestick.
# - Single enabled/intensity state drives both emissive/shade materials & real lights (no double-count).
# - Real JSON save & reload to user://te_g01_luminaires_<scope>.json.

# Transparent, documented mapping from luminaires.json relative intensity -> Godot light_energy
const SPOT_ENERGY_SCALE := 0.30
const OMNI_ENERGY_SCALE := 0.34
const SHADE_UP_INDIRECT_ENERGY := 1.45
const PRIMARY_INDIRECT_ENERGY := 1.35

var contract: Dictionary = {}
var library
var lighting
var storage_scope: String = "cafe"

var entries: Array = [] # Array[Dictionary]
var by_id: Dictionary = {}
var seq: int = 0

func setup(repo_root: String, p_library, p_lighting) -> void:
	library = p_library
	lighting = p_lighting
	var cpath = repo_root.path_join("web/assets/rc2/luminaires.json")
	contract = JSON.parse_string(FileAccess.get_file_as_string(cpath))
	assert(contract is Dictionary and contract.has("luminaires"), "Invalid luminaires.json")

func get_placeable_types() -> Array:
	return [
		"shared_coastal_table_lamp",
		"shared_coastal_floor_lamp",
		"shared_coastal_flashlight",
		"shared_coastal_candlestick",
	]

func get_label(asset_id: String) -> String:
	return str(contract["luminaires"].get(asset_id, {}).get("label", asset_id))

func spawn(asset_id: String, at: Vector3, yaw: float = 0.0, enabled: bool = true, intensity_scale: float = 1.0, custom_id: String = "") -> Dictionary:
	assert(contract["luminaires"].has(asset_id), "Unknown luminaire contract id: " + asset_id)
	var spec: Dictionary = contract["luminaires"][asset_id]
	seq += 1
	var uid = custom_id if custom_id != "" else ("dyn-" + asset_id.replace("shared_coastal_", "") + "-" + str(seq))
	if by_id.has(uid):
		remove(uid)

	var root = Node3D.new()
	root.name = "luminaire_" + uid
	root.position = at
	root.rotation.y = yaw
	add_child(root)

	var model = library.instantiate(asset_id, false)
	root.add_child(model)

	var emissive_mats: Array = []
	var shade_mats: Array = []
	var hints: Array = spec.get("emissiveMeshHints", [])
	var shade_hint: String = str(spec.get("shade", {}).get("shadeMeshHint", ""))
	var light_col = Color.html(spec["color"])
	var shade_col = Color.html(spec.get("shade", {}).get("translucencyTint", spec["color"]))
	_bind_luminaire_meshes(model, hints, shade_hint, light_col, shade_col, emissive_mats, shade_mats)

	var anc = spec["localEmitterAnchor"]
	var ldir = spec["localDirection"]
	var anchor = Vector3(float(anc[0]), float(anc[1]), float(anc[2]))
	var dir_v = Vector3(float(ldir[0]), float(ldir[1]), float(ldir[2])).normalized()
	var beam: Dictionary = spec["beam"]
	var lt: String = str(spec["lightType"])
	var primary_light: Light3D = null
	var up_light: SpotLight3D = null

	if lt == "candle-omni":
		var pt = OmniLight3D.new()
		pt.name = uid + "_omni"
		pt.position = anchor
		pt.light_color = light_col
		pt.omni_range = float(beam["distance"])
		pt.omni_attenuation = 2.0
		pt.light_size = float(spec["physicalRadiusM"])
		pt.light_indirect_energy = PRIMARY_INDIRECT_ENERGY
		pt.shadow_enabled = bool(spec.get("shadowPolicy", {}).get("castShadow", true))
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
		spot.light_size = float(spec["physicalRadiusM"])
		spot.light_indirect_energy = PRIMARY_INDIRECT_ENERGY
		spot.shadow_enabled = bool(spec.get("shadowPolicy", {}).get("castShadow", true))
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
		"spec": spec,
		"root": root,
		"primaryLight": primary_light,
		"upLight": up_light,
		"emissiveMats": emissive_mats,
		"shadeMats": shade_mats,
		"enabled": enabled,
		"intensityScale": intensity_scale,
	}
	entries.append(rec)
	by_id[uid] = rec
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

	# Single state drives both emissive bulb & translucent shade (zero double-counting!)
	var bulb_e = min(1.8, 0.95 * eff) if eff > 0.001 else 0.0
	for m in rec["emissiveMats"]:
		m.emission_energy_multiplier = bulb_e
	var shade_gain = float(spec.get("shade", {}).get("shadeEmissiveGain", 0.0))
	var shade_e = shade_gain * min(1.4, eff) * 1.15 if eff > 0.001 else 0.0
	for m in rec["shadeMats"]:
		m.emission_energy_multiplier = shade_e

func move_luminaire(uid: String, at: Vector3, yaw: float) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["root"].position = at
	rec["root"].rotation.y = yaw
	lighting.refresh_reflection_probes()
	return true

func rotate_by(uid: String, delta_rad: float) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["root"].rotation.y += delta_rad
	lighting.refresh_reflection_probes()
	return true

func toggle_enabled(uid: String) -> bool:
	if not by_id.has(uid): return false
	var rec = by_id[uid]
	rec["enabled"] = not bool(rec["enabled"])
	_apply_state(rec)
	lighting.refresh_reflection_probes()
	return bool(rec["enabled"])

func set_enabled(uid: String, enabled: bool) -> void:
	if not by_id.has(uid): return
	var rec = by_id[uid]
	rec["enabled"] = enabled
	_apply_state(rec)
	lighting.refresh_reflection_probes()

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

func serialize() -> Array:
	var out: Array = []
	for rec in entries:
		var p: Vector3 = rec["root"].position
		out.append({
			"id": rec["id"],
			"assetId": rec["assetId"],
			"at": [snapped(p.x, 0.0001), snapped(p.y, 0.0001), snapped(p.z, 0.0001)],
			"yaw": snapped(rec["root"].rotation.y, 0.0001),
			"enabled": bool(rec["enabled"]),
			"intensityScale": snapped(float(rec["intensityScale"]), 0.001),
		})
	return out

func _save_path() -> String:
	return "user://te_g01_luminaires_" + storage_scope + ".json"

func save_to_disk() -> Dictionary:
	var data = serialize()
	var f = FileAccess.open(_save_path(), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  ") + "\n")
	f.close()
	return {"path": ProjectSettings.globalize_path(_save_path()), "count": data.size(), "records": data}

func load_from_disk() -> Dictionary:
	var p = _save_path()
	if not FileAccess.file_exists(p):
		return {"loaded": false, "count": 0, "records": []}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if not (parsed is Array):
		return {"loaded": false, "count": 0, "records": []}
	clear_all()
	for rec in parsed:
		var a = rec["at"]
		spawn(str(rec["assetId"]), Vector3(float(a[0]), float(a[1]), float(a[2])), float(rec["yaw"]), bool(rec["enabled"]), float(rec.get("intensityScale", 1.0)), str(rec["id"]))
	return {"loaded": true, "count": entries.size(), "records": serialize()}

func spawn_sample_set(world_name: String, base_offset: Vector3 = Vector3.ZERO) -> void:
	clear_all()
	if world_name == "cafe":
		spawn("shared_coastal_table_lamp", base_offset + Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "demo-table")
		spawn("shared_coastal_floor_lamp", base_offset + Vector3(2.90, 0.0, -1.80), -0.6, true, 1.0, "demo-floor")
		spawn("shared_coastal_candlestick", base_offset + Vector3(-0.59, 0.76, -1.37), 0.2, true, 1.0, "demo-candle")
		spawn("shared_coastal_flashlight", base_offset + Vector3(-2.18, 1.056, -0.30), 1.45, true, 1.0, "demo-torch")
	elif world_name == "grocery":
		spawn("shared_coastal_table_lamp", base_offset + Vector3(-0.35, 0.76, 0.35), 0.2, true, 1.0, "groc-table")
		spawn("shared_coastal_floor_lamp", base_offset + Vector3(-3.05, 0.0, -1.80), 0.5, true, 1.0, "groc-floor")
		spawn("shared_coastal_candlestick", base_offset + Vector3(2.45, 0.76, -1.35), 0.0, true, 1.0, "groc-candle")
		spawn("shared_coastal_flashlight", base_offset + Vector3(-0.45, 1.056, -1.45), 0.15, true, 1.0, "groc-torch")
	elif world_name == "coexist":
		spawn("shared_coastal_table_lamp", Vector3(1.55, 0.76, -1.03), 0.3, true, 1.0, "co-table")
		spawn("shared_coastal_floor_lamp", Vector3(11.5 - 2.4, 0.0, -1.0 - 1.5), 0.5, true, 1.0, "co-floor")
		spawn("shared_coastal_candlestick", Vector3(-10.0 + 0.3, 0.0, -2.0 - 0.6), 0.0, true, 1.0, "co-candle")
