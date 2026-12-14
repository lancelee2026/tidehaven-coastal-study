extends Node3D
class_name ShoreForaging

# TE-G06 Intertidal Beach Foraging, Detailed Coastal Props, Grocery Display & Occlusion-Checked Zones.
# - G06-03: Enforces real 3D physics ray visibility check + facing cone on ALL pickups, signposts, and trade counter!
#   Refuses picking/trading through walls, rocks, furniture, or behind the player's back.
# - G06-05c: Loads detailed recognizable Blender GLB models (scallop shell, spiral conch, frosted sea-glass)
#   and believable Seaside Grocery shop displays (shelves, crates, stoneware, jars, baskets) — zero floating glowing markers!
# - Uses legal SIL OFL NotoSansSC font on all 3D Label3D signposts so zero Chinese glyphs drop.

const LAYER_WALLS := 1
const LAYER_FLOOR := 2
const LAYER_ITEMS := 4
const LAYER_INTERACT := 16
const OCCLUDE_MASK := LAYER_WALLS | LAYER_FLOOR | LAYER_ITEMS
const FORAGE_GLB_PATH := "res://assets/glb/coastal_forage_props.glb"
const CJK_FONT_PATH := "res://assets/fonts/NotoSansSC-Regular.otf"
const ABALONE_RENEWAL := {"seconds": 90.0, "distance": 22.0}

var world_loader = null
var inventory: InventorySystem = null
var observer: CharacterBody3D
var forage_nodes: Array = [] # [{id, item_id, node, body, shape, pos}]
var interact_zones: Array = [] # [{id, kind, label, pos, radius, body}]
var shore_sound: AudioStream
var water_sound: AudioStreamWAV
var pickup_sfx: AudioStreamPlayer = null
var trade_sfx: AudioStreamPlayer = null
var _stream: Node3D
var _stream_specs: Dictionary = {}
var _forage_pack: Node = null
var _cjk_font: Font = null

func setup(p_world_loader, p_inventory: InventorySystem) -> void:
	world_loader = p_world_loader
	inventory = p_inventory
	if ResourceLoader.exists(CJK_FONT_PATH):
		var f = ResourceLoader.load(CJK_FONT_PATH)
		if f is Font:
			_cjk_font = f
	if ResourceLoader.exists(FORAGE_GLB_PATH):
		var ps = ResourceLoader.load(FORAGE_GLB_PATH)
		if ps is PackedScene:
			_forage_pack = ps.instantiate()
	pickup_sfx = AudioStreamPlayer.new()
	pickup_sfx.name = "ForagePickupSFX"
	pickup_sfx.volume_db = -6.0
	add_child(pickup_sfx)
	trade_sfx = AudioStreamPlayer.new()
	trade_sfx.name = "TradeChimeSFX"
	trade_sfx.volume_db = -5.0
	add_child(trade_sfx)
	_load_sfx_safe(pickup_sfx, "res://assets/audio/forage_pickup.wav")
	shore_sound = pickup_sfx.stream
	water_sound = _dive_ping()
	_load_sfx_safe(trade_sfx, "res://assets/audio/trade_chime.wav")

# Blue Hour src/audio.ts non-whale ping. Reused here only after a successful catch.
func _dive_ping() -> AudioStreamWAV:
	var data := PackedByteArray()
	var rate := 24000
	data.resize(2 * int(rate * 0.35))
	var phase := 0.0
	for i in int(rate * 0.35):
		var t := float(i)/rate
		var hz := 660.0 * pow(2.0/3.0,minf(1.0,t/0.18))
		var envelope := minf(1.0,t/0.03) * pow(1.0/600.0,clampf((t-0.03)/0.27,0.0,1.0))
		data.encode_s16(i*2,int(sin(phase)*envelope*5200.0))
		phase += TAU*hz/rate
	var sound := AudioStreamWAV.new()
	sound.mix_rate = rate
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.data = data
	return sound

func _exit_tree() -> void:
	if _forage_pack != null and is_instance_valid(_forage_pack):
		_forage_pack.free()
		_forage_pack = null

func _load_sfx_safe(player_node: AudioStreamPlayer, res_path: String) -> void:
	if ResourceLoader.exists(res_path):
		var s = ResourceLoader.load(res_path)
		if s is AudioStream:
			player_node.stream = s

func clear_all() -> void:
	if is_instance_valid(_stream):
		if _stream.sector_mounted.is_connected(_mount_stream_resources):
			_stream.sector_mounted.disconnect(_mount_stream_resources)
		if _stream.sector_removing.is_connected(_forget_stream_resources):
			_stream.sector_removing.disconnect(_forget_stream_resources)
		for rec in forage_nodes:
			if rec.has("sector") and is_instance_valid(rec.node):
				rec.node.queue_free()
	_stream = null
	_stream_specs.clear()
	for c in get_children():
		if c != pickup_sfx and c != trade_sfx:
			remove_child(c)
			c.queue_free()
	forage_nodes.clear()
	interact_zones.clear()

func mount_for_world(world_name: String, town: Node3D = null) -> void:
	clear_all()
	if world_loader != null and world_loader.reef_water != null and world_loader.reef_water.g20_stream != null:
		world_loader.reef_water.g20_stream.g21_inventory = inventory
	if world_name == "cottage":
		_mount_cottage_intertidal_foraging()
		_mount_reef_foraging()
		_mount_cottage_to_grocery_signpost()
	elif town != null:
		_mount_cottage_intertidal_foraging()
		_mount_reef_foraging()
		for building in town.data["buildings"]:
			if building["role"] == "grocery":
				var id: String = building["instanceId"]
				var parent: Node3D = town.records[id]["node"]
				_mount_grocery_trade_counter_and_return(parent, id)
				_mount_grocery_shop_displays(parent)
	elif world_name == "grocery":
		_mount_grocery_trade_counter_and_return()
		_mount_grocery_shop_displays()

func _clone_pack_prop(node_name: String) -> Node3D:
	if _forage_pack == null:
		return null
	var found = _forage_pack.find_child(node_name, true, false)
	if found == null:
		return null
	var dup = found.duplicate()
	if dup is Node3D:
		dup.position = Vector3.ZERO
		return dup
	return null

func _mount_cottage_intertidal_foraging() -> void:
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
		if world_loader != null and world_loader.is_deep_water_pos(Vector3(x, y, z)):
			z -= 2.2
			y = world_loader.sample_bed_height(x, z)
		# Rest naturally ON the sand surface (no floating!)
		var pos = Vector3(x, max(0.18, y) + 0.004, z)
		var root = _build_collectible_mesh(str(sp["item_id"]), str(sp["id"]))
		root.position = pos
		root.rotation.y = fmod(abs(x * 1.7 + z * 2.3), TAU)
		# Gentle terrain slope alignment so shells sit flush in coastal sand
		if world_loader != null:
			var hx = world_loader.sample_bed_height(x + 0.15, z) - world_loader.sample_bed_height(x - 0.15, z)
			var hz = world_loader.sample_bed_height(x, z + 0.15) - world_loader.sample_bed_height(x, z - 0.15)
			root.rotation.z = clamp(-atan2(hx, 0.30) * 0.6, -0.35, 0.35)
			root.rotation.x = clamp(atan2(hz, 0.30) * 0.6, -0.35, 0.35)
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
		sph.radius = 0.24
		cs.shape = sph
		cs.position = Vector3(0.0, 0.05, 0.0)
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

func _mount_reef_foraging() -> void:
	var reef = world_loader.reef_water if world_loader != null else null
	if reef == null:
		return
	for spec in reef.survey["spawns"]:
		_register_reef_resource(spec,self)
	_stream = reef.coast
	if reef.g20_coast_mode:
		# Opt-in G20 mode preserves all historical coast.json stable forage IDs & renewal without mounting legacy s0..s8 GLB beds!
		for id in _stream.cells:
			for spec in _stream.cells[id].get("forage", []):
				_register_reef_resource(spec, self)
	else:
		_stream.sector_mounted.connect(_mount_stream_resources)
		_stream.sector_removing.connect(_forget_stream_resources)
		for id in _stream.cells:
			for spec in _stream.cells[id].get("forage",[]):
				_stream_specs[spec.id] = {"pos":reef.vector(spec.at),"renewal":reef.survey.renewal}
		for id in _stream.active:
			_mount_stream_resources(id,_stream.active[id].node)
	refresh_forage_visibility()

func _mount_stream_resources(id: String, node: Node3D) -> void:
	for spec in _stream.cells[id].get("forage",[]):
		_register_reef_resource(spec,node,id)
	refresh_forage_visibility()

func _forget_stream_resources(id: String) -> void:
	for i in range(forage_nodes.size()-1,-1,-1):
		if forage_nodes[i].get("sector","") == id:
			forage_nodes.remove_at(i)

func _register_reef_resource(spec: Dictionary, parent: Node3D, sector := "") -> void:
	var reef = world_loader.reef_water
	var root: Node3D = reef.spawn_mesh(spec)
	if root == null:
		return
	root.name = str(spec["id"])
	var pos: Vector3 = reef.vector(spec["at"])
	root.position = pos
	parent.add_child(root)
	var aim_height := float(spec.get("aim_height", 0.12))
	_register_mounted_reef_resource(str(spec.id), str(spec.item), str(spec.water_id), root, pos,
		pos + Vector3.UP * aim_height, reef.survey.get("renewal", {}), sector)


func track_abalone_renewal(id: String, contact: Vector3) -> void:
	_stream_specs[id] = {"pos": contact, "renewal": ABALONE_RENEWAL}


func mount_abalone(id: String, node: Node3D, contact: Vector3, normal: Vector3) -> void:
	track_abalone_renewal(id, contact)
	_register_mounted_reef_resource(id, "reef_abalone", id, node, contact, contact + normal * .04,
		ABALONE_RENEWAL, "g34c_abalone")
	var record: Dictionary = forage_nodes.back()
	var available := inventory.renewable_available(id)
	node.visible = available
	record.shape.disabled = not available


func unmount_abalone() -> void:
	# Keep the recorded rock positions for the existing LAND + simulated-time renewal.
	_forget_stream_resources("g34c_abalone")


func _register_mounted_reef_resource(id: String, item: String, water_id: String, node: Node3D,
		pos: Vector3, aim: Vector3, renewal: Dictionary, sector: String) -> void:
	var body := StaticBody3D.new()
	body.name = "ReefCaptureShape"
	body.collision_layer = LAYER_INTERACT
	body.collision_mask = 0
	node.add_child(body)
	body.global_basis = Basis.IDENTITY
	body.global_position = aim
	var shape := CollisionShape3D.new()
	var hit := SphereShape3D.new()
	hit.radius = 0.24
	shape.shape = hit
	body.add_child(shape)
	var record := {"id": id, "item_id": item, "world_id": "cottage", "water_id": water_id,
		"node": node, "body": body, "shape": shape, "pos": pos, "aim": aim, "renewal": renewal}
	if not sector.is_empty():
		record["sector"] = sector
	forage_nodes.append(record)

func _build_collectible_mesh(item_id: String, nid: String) -> Node3D:
	var root = Node3D.new()
	root.name = "Forage_" + nid
	var prop_map = {
		"shell_scallop": "forage_scallop_shell",
		"shell_conch": "forage_spiral_conch",
		"sea_glass_aqua": "forage_sea_glass_pebble",
	}
	var cloned = _clone_pack_prop(str(prop_map.get(item_id, "")))
	if cloned != null:
		root.add_child(cloned)
		return root

	# Fallback PBR geometry (zero neon emission!)
	var mat = StandardMaterial3D.new()
	if item_id == "shell_scallop":
		mat.albedo_color = Color(0.92, 0.84, 0.74); mat.roughness = 0.34; mat.metallic = 0.04
		for i in range(5):
			var rib = MeshInstance3D.new()
			var pm = PrismMesh.new(); pm.size = Vector3(0.05, 0.12, 0.024)
			rib.mesh = pm; rib.material_override = mat
			rib.rotation_degrees = Vector3(78.0, -30.0 + float(i) * 15.0, 0.0)
			rib.position = Vector3((float(i) - 2.0) * 0.013, 0.022, 0.0)
			root.add_child(rib)
	elif item_id == "shell_conch":
		mat.albedo_color = Color(0.84, 0.64, 0.52); mat.roughness = 0.38
		var body_m = MeshInstance3D.new()
		var cm = CylinderMesh.new(); cm.top_radius = 0.01; cm.bottom_radius = 0.058; cm.height = 0.16; cm.radial_segments = 16
		body_m.mesh = cm; body_m.material_override = mat
		body_m.rotation_degrees = Vector3(0.0, 0.0, 80.0); body_m.position = Vector3(0.0, 0.042, 0.0)
		root.add_child(body_m)
	else:
		mat.albedo_color = Color(0.30, 0.78, 0.76, 0.86); mat.roughness = 0.24
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g = MeshInstance3D.new()
		var sm = SphereMesh.new(); sm.radius = 0.058; sm.height = 0.042
		g.mesh = sm; g.material_override = mat; g.scale = Vector3(1.18, 0.54, 0.90); g.position = Vector3(0.0, 0.018, 0.0)
		root.add_child(g)
	return root

func _mount_grocery_shop_displays(parent: Node3D = null) -> void:
	if parent == null: parent = self
	# Upgrade Coastal Grocery from sparse lab room into a cozy believable seaside shop (G06-05c)
	var display_root = Node3D.new()
	display_root.name = "GroceryShopDisplays"
	parent.add_child(display_root)
	var specs = [
		{"name": "grocery_display_shelf", "pos": Vector3(-2.35, 0.0, -1.85), "yaw": 0.0},
		{"name": "grocery_display_shelf", "pos": Vector3(1.95, 0.0, -1.85),  "yaw": 0.0},
		{"name": "grocery_wooden_crate",  "pos": Vector3(-3.05, 0.0, 0.15),  "yaw": 0.18},
		{"name": "grocery_wooden_crate",  "pos": Vector3(-3.05, 0.0, -0.55), "yaw": -0.14},
		{"name": "grocery_woven_basket",  "pos": Vector3(1.75, 0.0, 0.75),   "yaw": 0.35},
		{"name": "grocery_jar_trio",      "pos": Vector3(-0.96, 0.94, -0.78),"yaw": 0.12},
		{"name": "grocery_jar_trio",      "pos": Vector3(-0.74, 0.94, -0.82),"yaw": -0.40},
		{"name": "forage_scallop_shell",  "pos": Vector3(-0.62, 0.94, -0.62),"yaw": 0.45},
		{"name": "forage_spiral_conch",   "pos": Vector3(-0.46, 0.94, -0.58),"yaw": 1.20},
		{"name": "forage_sea_glass_pebble","pos": Vector3(-0.28, 0.94, -0.60),"yaw": 0.80},
	]
	for sp in specs:
		var prop = _clone_pack_prop(str(sp["name"]))
		if prop != null:
			prop.position = sp["pos"]
			prop.rotation.y = float(sp["yaw"])
			display_root.add_child(prop)

func _mount_cottage_to_grocery_signpost() -> void:
	var sx = -2.25; var sz = 6.90
	var sy = world_loader.sample_bed_height(sx, sz) if world_loader != null else 1.48
	var pos = Vector3(sx, sy, sz)
	var sign_root = _build_signpost("前往海边杂货铺\n[按 E 切换场景]", Color(0.18, 0.42, 0.46))
	sign_root.position = pos
	sign_root.rotation.y = PI - 0.35
	add_child(sign_root)
	_register_zone("travel_to_grocery", "travel_grocery", "前往海边杂货铺（场景切换）", pos + Vector3(0.0, 0.95, 0.0), 2.5, sign_root)

func _mount_grocery_trade_counter_and_return(parent: Node3D = null, instance_id: String = "") -> void:
	if parent == null: parent = self
	# Place interaction point cleanly at counter front-top plaque (unobstructed from shop floor, still occluded by exterior walls!)
	var counter_pos = Vector3(-0.35, 1.25, -0.42)
	var badge = _build_counter_plaque("海边杂货铺兑换柜台\n[按 E 打开兑换]", Color(0.20, 0.44, 0.40))
	badge.position = Vector3(-0.35, 1.23, -0.75)
	parent.add_child(badge)
	var key := "grocery_trade_counter" if instance_id == "" else instance_id + ".counter"
	_register_zone(key, "open_shop", "打开杂货铺兑换柜台", parent.to_global(counter_pos), 2.9, badge)
	if instance_id != "":
		return

	var ret_pos = Vector3(1.85, 0.0, 4.45)
	var ret_sign = _build_signpost("返回海边小屋\n[按 E 切换场景]", Color(0.44, 0.32, 0.21))
	ret_sign.position = ret_pos
	ret_sign.rotation.y = -0.45
	add_child(ret_sign)
	_register_zone("travel_to_cottage", "travel_cottage", "返回海边小屋（场景切换）", ret_pos + Vector3(0.0, 0.95, 0.0), 2.8, ret_sign)

func _apply_cjk_font(lbl: Label3D) -> void:
	if _cjk_font != null:
		lbl.font = _cjk_font

func _build_signpost(text: String, board_col: Color) -> Node3D:
	var root = Node3D.new()
	var post_mat = StandardMaterial3D.new()
	post_mat.albedo_color = Color(0.36, 0.27, 0.19)
	post_mat.roughness = 0.86
	var post = MeshInstance3D.new()
	var pc = CylinderMesh.new(); pc.top_radius = 0.045; pc.bottom_radius = 0.055; pc.height = 1.45
	post.mesh = pc; post.material_override = post_mat; post.position = Vector3(0.0, 0.72, 0.0)
	root.add_child(post)

	var board_mat = StandardMaterial3D.new()
	board_mat.albedo_color = board_col
	board_mat.roughness = 0.74
	var board = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(0.92, 0.36, 0.05)
	board.mesh = bm; board.material_override = board_mat; board.position = Vector3(0.0, 1.24, 0.03)
	root.add_child(board)

	var lbl = Label3D.new()
	lbl.text = text
	lbl.font_size = 34
	lbl.pixel_size = 0.0021
	lbl.modulate = Color(0.98, 0.96, 0.90)
	lbl.outline_size = 5
	lbl.position = Vector3(0.0, 1.24, 0.062)
	_apply_cjk_font(lbl)
	root.add_child(lbl)
	return root

func _build_counter_plaque(text: String, col: Color) -> Node3D:
	var root = Node3D.new()
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col; mat.roughness = 0.68
	var b = MeshInstance3D.new()
	var bm = BoxMesh.new(); bm.size = Vector3(0.62, 0.24, 0.035)
	b.mesh = bm; b.material_override = mat; b.position = Vector3(0.0, 0.12, 0.0)
	root.add_child(b)
	var lbl = Label3D.new()
	lbl.text = text
	lbl.font_size = 30
	lbl.pixel_size = 0.0017
	lbl.modulate = Color(0.99, 0.96, 0.88)
	lbl.outline_size = 4
	lbl.position = Vector3(0.0, 0.12, 0.025)
	_apply_cjk_font(lbl)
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

func _get_g21_crabs() -> Array:
	if world_loader == null or world_loader.reef_water == null:
		return []
	var stream = world_loader.reef_water.g20_stream
	if stream == null or not stream.has_method("get_active_g21_crabs"):
		return []
	return stream.get_active_g21_crabs()

func refresh_forage_visibility() -> void:
	if inventory == null:
		return
	var now_sec = Time.get_unix_time_from_system()
	# Known resource IDs remain eligible for the old time/return-to-land rule,
	# including while their visual sectors and interaction shapes are absent.
	for id in _stream_specs:
		var spec: Dictionary = _stream_specs[id]
		_update_bed_resource(id,spec.pos,spec.renewal)
	for rec in forage_nodes:
		var avail: bool
		if rec.has("renewal"):
			avail = inventory.renewable_available(rec.id) if rec.has("sector") else _update_bed_resource(rec.id,rec.pos,rec.renewal)
		else:
			avail = inventory.is_forage_available(rec.id, now_sec)
		if is_instance_valid(rec["node"]):
			rec["node"].visible = avail
		if is_instance_valid(rec["shape"]):
			rec["shape"].disabled = not avail
	var g21_renewal := {"seconds": 55.0, "distance": 22.0}
	for crab in _get_g21_crabs():
		if not is_instance_valid(crab):
			continue
		var avail := _update_bed_resource(crab.stable_id, crab.origin_w, g21_renewal)
		crab.sync_availability(avail)

func _update_bed_resource(id: String, pos: Vector3, renewal: Dictionary) -> bool:
	var away: bool = is_instance_valid(observer) and observer.water_mode == observer.WaterMode.LAND and observer.global_position.distance_to(pos) > float(renewal.get("distance",22.0))
	return inventory.update_renewable(id,float(renewal.get("seconds",55.0)),away)

func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 60 == 0:
		refresh_forage_visibility()

func _has_clear_line_of_sight(space_state: PhysicsDirectSpaceState3D, from_eye: Vector3, to_pt: Vector3, tolerance_m: float = 0.22) -> bool:
	if space_state == null:
		return true
	var dist = from_eye.distance_to(to_pt)
	if dist <= 0.15:
		return true
	var q = PhysicsRayQueryParameters3D.create(from_eye, to_pt, OCCLUDE_MASK)
	q.collide_with_areas = false
	var hit = space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var hit_dist = from_eye.distance_to(hit["position"])
	# Allow hitting the sand ground right beneath the shell within tolerance_m, block walls/furniture/rocks in between!
	return hit_dist >= (dist - tolerance_m)

func find_forage_target(player_eye: Vector3, aim_dir: Vector3, max_dist: float = 2.6, space_state: PhysicsDirectSpaceState3D = null, underwater: bool = false) -> Dictionary:
	# G06-03: Strict facing cone (>= 0.65 even when close — NEVER behind back!) + real 3D physics ray occlusion check!
	var now_sec = Time.get_unix_time_from_system()
	var best: Dictionary = {}
	var best_score = 999.0
	var ad = aim_dir.normalized()
	for rec in forage_nodes:
		if not (inventory.renewable_available(rec.id) if rec.has("renewal") else inventory.is_forage_available(rec.id, now_sec)):
			continue
		var in_reef: bool = rec.has("water_id")
		if in_reef != underwater:
			continue
		var target_pt: Vector3 = rec.get("aim", rec.pos + Vector3.UP * .05)
		var d = player_eye.distance_to(target_pt)
		if d > max_dist:
			continue
		var to_n = (target_pt - player_eye).normalized()
		var dot_v = ad.dot(to_n)
		# Strict forward visibility requirement (no behind-back pickup at any distance!)
		if dot_v < (0.94 if in_reef else 0.65):
			continue
		if not _has_clear_line_of_sight(space_state, player_eye, target_pt, .06 if rec.item_id == "reef_abalone" else .24):
			continue
		var score = d - dot_v * 0.6
		if score < best_score:
			best_score = score
			best = rec
	if underwater:
		for crab in _get_g21_crabs():
			if not is_instance_valid(crab) or not crab.is_catchable():
				continue
			if not inventory.renewable_available(crab.stable_id):
				continue
			var target_pt: Vector3 = crab.get_aim_point()
			var d := player_eye.distance_to(target_pt)
			if d > max_dist:
				continue
			var to_n := (target_pt - player_eye).normalized()
			var dot_v := ad.dot(to_n)
			if dot_v < 0.94:
				continue
			if not _has_clear_line_of_sight(space_state, player_eye, target_pt, 0.28):
				continue
			var score := d - dot_v * 0.6
			if score < best_score:
				best_score = score
				best = {
					"id": crab.stable_id,
					"item_id": crab.item_id,
					"water_id": crab.stable_id,
					"g21_crab": crab,
					"renewal": {"seconds": 55.0, "distance": 22.0},
				}
	return best

func find_zone_target(player_pos: Vector3, aim_dir: Vector3, space_state: PhysicsDirectSpaceState3D = null, player_eye: Vector3 = Vector3.ZERO) -> Dictionary:
	# G06-03: Strict facing cone + distance + real 3D physics ray occlusion (rejects trading/traveling through walls or behind back!)
	var best: Dictionary = {}
	var best_d = 999.0
	var ad = aim_dir.normalized()
	var eye = player_eye if player_eye != Vector3.ZERO else (player_pos + Vector3(0.0, 1.48, 0.0))
	for z in interact_zones:
		var zpos: Vector3 = z["pos"]
		var d = player_pos.distance_to(zpos)
		if d <= float(z["radius"]):
			var to_z = (zpos - eye).normalized()
			if ad.dot(to_z) < 0.35:
				continue
			if not _has_clear_line_of_sight(space_state, eye, zpos, 0.45):
				continue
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
		for crab in _get_g21_crabs():
			if is_instance_valid(crab) and crab.stable_id == node_id and crab.is_catchable():
				var cres := inventory.collect_renewable(node_id, crab.item_id, 55.0)
				if bool(cres.get("ok", false)):
					var sim_t := 0.0
					if world_loader != null and world_loader.reef_water != null and world_loader.reef_water.g20_stream != null:
						sim_t = float(world_loader.reef_water.g20_stream._g21_sim_time)
					crab.mark_collected(sim_t)
					if pickup_sfx != null:
						pickup_sfx.stream = water_sound
						if pickup_sfx.stream != null:
							pickup_sfx.play()
				return cres
		return {"ok": false, "reason": "NOT_FOUND"}
	if rec.item_id == "reef_abalone":
		if not is_instance_valid(observer) or not is_instance_valid(rec.node) or not rec.node.is_visible_in_tree():
			return {"ok": false, "reason": "NOT_FOUND"}
		var ray: Dictionary = observer.get_aim_ray()
		var target := find_forage_target(ray.origin, ray.dir, 2.6, get_world_3d().direct_space_state,
			observer.water_mode == observer.WaterMode.SUBMERGED)
		if target.get("id") != node_id:
			return {"ok": false, "reason": "OUT_OF_REACH"}
	var now_sec = Time.get_unix_time_from_system()
	var res := inventory.collect_renewable(node_id, rec.item_id, float(rec.renewal.get("seconds",55.0))) if rec.has("renewal") else inventory.record_forage_pickup(node_id, rec.item_id, now_sec)
	if bool(res.get("ok", false)):
		rec["node"].visible = false
		rec["shape"].disabled = true
		if pickup_sfx != null:
			pickup_sfx.stream = water_sound if rec.has("water_id") else shore_sound
			if pickup_sfx.stream != null:
				pickup_sfx.play()
	return res

func play_trade_chime() -> void:
	if trade_sfx != null and trade_sfx.stream != null:
		trade_sfx.play()
