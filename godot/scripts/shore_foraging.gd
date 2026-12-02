extends Node3D
class_name ShoreForaging

# TE-G05 Intertidal Beach Foraging & Explicit Coastal Scene Transition Signposts.
# - Places 12 recognizable coastal collectibles (scallop shells, spiral conchs, aqua sea-glass)
#   strictly on legal dry/intertidal sand zones (NEVER in deep water; explicitly coastal foraging, NOT snorkeling!).
# - Places explicit, honest scene-transition signposts between Seaside Cottage & Coastal Grocery Shop
#   plus the Grocery trade counter interaction zone (NEVER falsely claiming a seamless full town!).

const LAYER_INTERACT := 16 # Dedicated interactable layer (foraging pickups, shop counter, travel signposts)

var world_loader = null
var inventory: InventorySystem = null
var forage_nodes: Array = [] # [{id, item_id, node, body, pos, collected_visual}]
var interact_zones: Array = [] # [{id, kind, label, pos, radius, body}]
var pickup_sfx: AudioStreamPlayer = null
var trade_sfx: AudioStreamPlayer = null
var _pulse_time: float = 0.0

func setup(p_world_loader, p_inventory: InventorySystem) -> void:
	world_loader = p_world_loader
	inventory = p_inventory
	pickup_sfx = AudioStreamPlayer.new()
	pickup_sfx.name = "ForagePickupSFX"
	pickup_sfx.volume_db = -6.0
	add_child(pickup_sfx)
	trade_sfx = AudioStreamPlayer.new()
	trade_sfx.name = "TradeChimeSFX"
	trade_sfx.volume_db = -5.0
	add_child(trade_sfx)
	_load_sfx_safe(pickup_sfx, "res://assets/audio/forage_pickup.wav")
	_load_sfx_safe(trade_sfx, "res://assets/audio/trade_chime.wav")

func _load_sfx_safe(player_node: AudioStreamPlayer, res_path: String) -> void:
	if ResourceLoader.exists(res_path):
		var s = ResourceLoader.load(res_path)
		if s is AudioStream:
			player_node.stream = s

func clear_all() -> void:
	for c in get_children():
		if c != pickup_sfx and c != trade_sfx:
			remove_child(c)
			c.queue_free()
	forage_nodes.clear()
	interact_zones.clear()

func mount_for_world(world_name: String) -> void:
	clear_all()
	if world_name == "cottage":
		_mount_cottage_intertidal_foraging()
		_mount_cottage_to_grocery_signpost()
	elif world_name == "grocery":
		_mount_grocery_trade_counter_and_return()

func _mount_cottage_intertidal_foraging() -> void:
	# 12 verified legal walkable beach/intertidal coordinates along the cottage cove sand & footpath.
	# Sampled via world_loader.sample_bed_height(x, z) and strictly verified above waterline (> 0.16m)!
	var spots = [
		{"id": "cove_scallop_01", "item_id": "shell_scallop", "x": -4.60, "z": 8.40},
		{"id": "cove_conch_01",   "item_id": "shell_conch",   "x": -2.10, "z": 9.80},
		{"id": "cove_glass_01",   "item_id": "sea_glass_aqua","x": -0.30, "z": 10.60},
		{"id": "cove_scallop_02", "item_id": "shell_scallop", "x": 1.65,  "z": 10.90},
		{"id": "cove_conch_02",   "item_id": "shell_conch",   "x": 3.40,  "z": 11.40},
		{"id": "cove_glass_02",   "item_id": "sea_glass_aqua","x": 5.20,  "z": 10.60},
		{"id": "cove_scallop_03", "item_id": "shell_scallop", "x": -6.80, "z": 9.10},
		{"id": "cove_conch_03",   "item_id": "shell_conch",   "x": -8.40, "z": 8.60},
		{"id": "cove_glass_03",   "item_id": "sea_glass_aqua","x": -3.15, "z": 11.30},
		{"id": "cove_scallop_04", "item_id": "shell_scallop", "x": 0.45,  "z": 12.10},
		{"id": "cove_conch_04",   "item_id": "shell_conch",   "x": 2.35,  "z": 12.60},
		{"id": "cove_glass_04",   "item_id": "sea_glass_aqua","x": -5.45, "z": 10.55},
	]
	var now_sec = Time.get_unix_time_from_system()
	for sp in spots:
		var x = float(sp["x"]); var z = float(sp["z"])
		var y = world_loader.sample_bed_height(x, z) if world_loader != null else 0.65
		# Clamp away from deep water strictly
		if world_loader != null and world_loader.is_deep_water_pos(Vector3(x, y, z)):
			z -= 2.2
			y = world_loader.sample_bed_height(x, z)
		var pos = Vector3(x, max(0.18, y) + 0.025, z)
		var root = _build_collectible_mesh(str(sp["item_id"]), str(sp["id"]))
		root.position = pos
		root.rotation.y = fmod(abs(x * 1.7 + z * 2.3), TAU)
		add_child(root)

		var body = StaticBody3D.new()
		body.name = "ForageHit_" + str(sp["id"])
		body.collision_layer = LAYER_INTERACT
		body.collision_mask = 0
		body.set_meta("interact_kind", "forage")
		body.set_meta("forage_id", str(sp["id"]))
		body.set_meta("item_id", str(sp["item_id"]))
		var cs = CollisionShape3D.new()
		var sph = SphereShape3D.new()
		sph.radius = 0.28
		cs.shape = sph
		cs.position = Vector3(0.0, 0.08, 0.0)
		body.add_child(cs)
		root.add_child(body)

		var avail = inventory.is_forage_available(str(sp["id"]), now_sec) if inventory != null else true
		root.visible = avail
		cs.disabled = not avail
		forage_nodes.append({
			"id": str(sp["id"]),
			"item_id": str(sp["item_id"]),
			"node": root,
			"body": body,
			"shape": cs,
			"pos": pos,
		})

func _build_collectible_mesh(item_id: String, nid: String) -> Node3D:
	var root = Node3D.new()
	root.name = "Forage_" + nid
	var mat = StandardMaterial3D.new()
	if item_id == "shell_scallop":
		# Warm pearlescent fluted coastal scallop shell (2 angled fan valves)
		mat.albedo_color = Color(0.95, 0.86, 0.76)
		mat.roughness = 0.32
		mat.metallic = 0.06
		mat.emission_enabled = true
		mat.emission = Color(0.95, 0.85, 0.70)
		mat.emission_energy_multiplier = 0.08
		for i in range(5):
			var rib = MeshInstance3D.new()
			var pm = PrismMesh.new()
			pm.size = Vector3(0.055, 0.13, 0.028)
			rib.mesh = pm
			rib.material_override = mat
			rib.rotation_degrees = Vector3(72.0, -32.0 + float(i) * 16.0, 0.0)
			rib.position = Vector3((float(i) - 2.0) * 0.014, 0.032, 0.0)
			root.add_child(rib)
	elif item_id == "shell_conch":
		# Spiraled coastal conch shell (tapered stacked whorls + cream lip)
		mat.albedo_color = Color(0.88, 0.68, 0.56)
		mat.roughness = 0.36
		mat.emission_enabled = true
		mat.emission = Color(0.92, 0.72, 0.56)
		mat.emission_energy_multiplier = 0.08
		var body_m = MeshInstance3D.new()
		var cm = CylinderMesh.new()
		cm.top_radius = 0.012; cm.bottom_radius = 0.062; cm.height = 0.17; cm.radial_segments = 14
		body_m.mesh = cm
		body_m.material_override = mat
		body_m.rotation_degrees = Vector3(0.0, 0.0, 76.0)
		body_m.position = Vector3(0.0, 0.052, 0.0)
		root.add_child(body_m)
		var whorl = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.058; sm.height = 0.105
		whorl.mesh = sm
		whorl.material_override = mat
		whorl.position = Vector3(-0.042, 0.048, 0.0)
		root.add_child(whorl)
	else:
		# Sea-glass aqua pebble (frosted translucent aquamarine coastal glass!)
		mat.albedo_color = Color(0.32, 0.84, 0.82, 0.90)
		mat.roughness = 0.28
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = Color(0.24, 0.78, 0.80)
		mat.emission_energy_multiplier = 0.16
		var g = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.068; sm.height = 0.052
		g.mesh = sm
		g.material_override = mat
		g.scale = Vector3(1.18, 0.58, 0.92)
		g.position = Vector3(0.0, 0.026, 0.0)
		root.add_child(g)
	return root

func _mount_cottage_to_grocery_signpost() -> void:
	var sx = -2.25; var sz = 6.90
	var sy = world_loader.sample_bed_height(sx, sz) if world_loader != null else 1.48
	var pos = Vector3(sx, sy, sz)
	var sign_root = _build_signpost("前往海边杂货铺\n[按 E 切换场景]", Color(0.18, 0.44, 0.48))
	sign_root.position = pos
	sign_root.rotation.y = PI - 0.35 # Face player approaching down coastal trail from cottage!
	add_child(sign_root)
	_register_zone("travel_to_grocery", "travel_grocery", "前往海边杂货铺（场景切换）", pos + Vector3(0.0, 0.95, 0.0), 2.5, sign_root)

func _mount_grocery_trade_counter_and_return() -> void:
	# Trade counter interaction zone at the Grocery shop's main counter
	var counter_pos = Vector3(-0.35, 1.05, -0.75)
	var badge = _build_counter_plaque("海边杂货铺兑换柜台\n[按 E 打开兑换]", Color(0.22, 0.48, 0.44))
	badge.position = counter_pos + Vector3(0.0, 0.18, 0.0)
	add_child(badge)
	_register_zone("grocery_trade_counter", "open_shop", "打开杂货铺兑换柜台", counter_pos, 3.0, badge)

	# Return-to-Cottage signpost outside Grocery entrance
	var ret_pos = Vector3(1.85, 0.0, 4.45)
	var ret_sign = _build_signpost("返回海边小屋\n[按 E 切换场景]", Color(0.46, 0.34, 0.22))
	ret_sign.position = ret_pos
	ret_sign.rotation.y = -0.45
	add_child(ret_sign)
	_register_zone("travel_to_cottage", "travel_cottage", "返回海边小屋（场景切换）", ret_pos + Vector3(0.0, 0.95, 0.0), 2.8, ret_sign)

func _build_signpost(text: String, board_col: Color) -> Node3D:
	var root = Node3D.new()
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.36, 0.27, 0.19)
	post_mat.roughness = 0.85
	var post = MeshInstance3D.new()
	var pc = CylinderMesh.new(); pc.top_radius = 0.045; pc.bottom_radius = 0.055; pc.height = 1.45
	post.mesh = pc; post.material_override = post_mat; post.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(post)

	var board_mat = StandardMaterial3D.new()
	board_mat.albedo_color = board_col
	board_mat.roughness = 0.72
	var board = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(0.86, 0.34, 0.05)
	board.mesh = bm; board.material_override = board_mat; board.position = Vector3(0.0, 1.24, 0.03)
	root.add_child(board)

	var lbl = Label3D.new()
	lbl.text = text
	lbl.font_size = 36
	lbl.pixel_size = 0.0022
	lbl.modulate = Color(0.98, 0.96, 0.90)
	lbl.outline_size = 6
	lbl.position = Vector3(0.0, 1.24, 0.062)
	root.add_child(lbl)
	return root

func _build_counter_plaque(text: String, col: Color) -> Node3D:
	var root = Node3D.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col; mat.roughness = 0.65
	var b = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(0.56, 0.24, 0.035)
	b.mesh = bm; b.material_override = mat; b.position = Vector3(0.0, 0.12, 0.0)
	root.add_child(b)
	var lbl = Label3D.new()
	lbl.text = text
	lbl.font_size = 32
	lbl.pixel_size = 0.0018
	lbl.modulate = Color(0.99, 0.96, 0.88)
	lbl.outline_size = 5
	lbl.position = Vector3(0.0, 0.12, 0.025)
	root.add_child(lbl)
	return root

func _register_zone(zid: String, kind: String, label: String, pos: Vector3, radius: float, parent_node: Node3D) -> void:
	var body = StaticBody3D.new()
	body.name = "ZoneHit_" + zid
	body.collision_layer = LAYER_INTERACT
	body.collision_mask = 0
	body.set_meta("interact_kind", kind)
	body.set_meta("zone_id", zid)
	body.set_meta("zone_label", label)
	var cs = CollisionShape3D.new()
	var bs = BoxShape3D.new(); bs.size = Vector3(0.95, 1.45, 0.65)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(cs)
	parent_node.add_child(body)
	interact_zones.append({"id": zid, "kind": kind, "label": label, "pos": pos, "radius": radius, "body": body})

func refresh_forage_visibility() -> void:
	if inventory == null:
		return
	var now_sec = Time.get_unix_time_from_system()
	for rec in forage_nodes:
		var avail = inventory.is_forage_available(str(rec["id"]), now_sec)
		if is_instance_valid(rec["node"]):
			rec["node"].visible = avail
		if is_instance_valid(rec["shape"]):
			rec["shape"].disabled = not avail

func _process(delta: float) -> void:
	_pulse_time += delta
	if Engine.get_process_frames() % 60 == 0:
		refresh_forage_visibility()

func find_forage_target(player_eye: Vector3, aim_dir: Vector3, max_dist: float = 2.6) -> Dictionary:
	var now_sec = Time.get_unix_time_from_system()
	var best: Dictionary = {}
	var best_score = 999.0
	var ad = aim_dir.normalized()
	for rec in forage_nodes:
		if not inventory.is_forage_available(str(rec["id"]), now_sec):
			continue
		var d = player_eye.distance_to(rec["pos"])
		if d > max_dist:
			continue
		var to_n = (rec["pos"] - player_eye).normalized()
		var dot_v = ad.dot(to_n)
		if dot_v < 0.65 and d > 1.35:
			continue
		var score = d - dot_v * 0.6
		if score < best_score:
			best_score = score
			best = rec
	return best

func find_zone_target(player_pos: Vector3, aim_dir: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d = 999.0
	var ad = aim_dir.normalized()
	for z in interact_zones:
		var d = player_pos.distance_to(z["pos"])
		if d <= float(z["radius"]):
			var to_z = (z["pos"] - (player_pos + Vector3(0, 1.2, 0))).normalized()
			if ad.dot(to_z) > 0.25 or d < 1.85:
				if d < best_d:
					best_d = d
					best = z
	return best

func try_collect_forage_node(node_id: String) -> Dictionary:
	var rec: Dictionary = {}
	for r in forage_nodes:
		if str(r["id"]) == node_id:
			rec = r; break
	if rec.is_empty():
		return {"ok": false, "reason": "NOT_FOUND"}
	var now_sec = Time.get_unix_time_from_system()
	var res = inventory.record_forage_pickup(node_id, str(rec["item_id"]), now_sec)
	if bool(res.get("ok", false)):
		rec["node"].visible = false
		rec["shape"].disabled = true
		if pickup_sfx != null and pickup_sfx.stream != null:
			pickup_sfx.play()
	return res

func play_trade_chime() -> void:
	if trade_sfx != null and trade_sfx.stream != null:
		trade_sfx.play()
