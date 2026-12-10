extends Node3D
## One G08 dinghy. Navigation state survives removal of its visual/physics mount.

const ID := "east_wharf_dinghy"
const CARGO_CAPACITY := 32
const FORWARD_SPEED := 3.15
const REVERSE_SPEED := 1.65
const HULL_LAYER := 32
const MOUNT_RADIUS := 34.0
const RELEASE_RADIUS := 43.0
const MAX_DOCK_DISTANCE := 2.4
const MIN_DRAFT := 0.24
const WATERLINE_OFFSET := -0.046
const WAVE_DIRECTIONS := [Vector2(-0.970, 0.243), Vector2(-0.854, -0.520), Vector2(-0.574, 0.819)]
const WAVE_NUMBER := [0.366, 0.588, 0.924, 1.47, 2.66]
const WAVE_HEIGHT := [0.105, 0.059, 0.041, 0.020, 0.010]
# Tapered section at the waterline of G08's 4.74 x 1.90 m imported hull.
const HULL_SECTION := [
	Vector2(-0.16, -2.28), Vector2(-0.66, -1.30), Vector2(-0.79, 0.0),
	Vector2(-0.56, 1.55), Vector2(-0.09, 2.28), Vector2(0.09, 2.28),
	Vector2(0.56, 1.55), Vector2(0.79, 0.0), Vector2(0.66, -1.30), Vector2(0.16, -2.28),
]

var town
var worlds
var reef
var ocean: ShaderMaterial
var spec: Dictionary
var berth: Vector3
var berth_yaw: float
var dock_hint: Vector3
var anchor: Vector3
var yaw := 0.0
var speed := 0.0
var slew := 0.0
var heave := 0.0
var notice := ""
var cargo: Dictionary = {}
var mounts := 0
var releases := 0
var hull: AnimatableBody3D
var _hull_query := PhysicsShapeQueryParameters3D.new()
var _landing_query := PhysicsShapeQueryParameters3D.new()
var _shape: ConvexPolygonShape3D
var _surface_clock := 0.0
var _camera_height := 0.0
var _must_release_controls := true

func setup(port, loader) -> void:
	town = port
	worlds = loader
	reef = worlds.reef_water
	ocean = town.ocean
	for item in town.data["transit"]:
		if item["instanceId"] == ID:
			spec = item
	for point in town.data["semanticPoints"]:
		if point["id"] == "east_wharf.embark":
			dock_hint = town.vector(point["at"])
	berth = town.vector(spec["at"])
	berth_yaw = float(spec["yaw"])
	reset_pose()
	_shape = ConvexPolygonShape3D.new()
	var vertices := PackedVector3Array()
	for point in HULL_SECTION:
		vertices.append(Vector3(point.x, -0.19, point.y))
		vertices.append(Vector3(point.x, 0.14, point.y))
	_shape.points = vertices
	_hull_query.shape = _shape
	_hull_query.collision_mask = 1
	ocean.set_shader_parameter("boat_wave_clock_enabled", true)

func reset_pose() -> void:
	anchor = berth
	yaw = berth_yaw
	stop()

func snapshot() -> Dictionary:
	return {"id": ID, "xz": [anchor.x, anchor.z], "yaw": yaw, "cargo": cargo.duplicate()}

static func validate_snapshot(saved: Variant, inventory: InventorySystem) -> bool:
	if not saved is Dictionary or saved.get("id") != ID:
		return false
	var xz: Variant = saved.get("xz")
	var heading: Variant = saved.get("yaw")
	if not xz is Array or xz.size() != 2:
		return false
	for component in [xz[0], xz[1], heading]:
		if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
			return false
	if xz[0] < 2.0 or xz[0] > 439.0 or absf(xz[1]) > 419.0 or absf(heading) > PI + 0.0001:
		return false
	var contents: Variant = saved.get("cargo")
	if not contents is Dictionary or contents.size() > CARGO_CAPACITY:
		return false
	var total := 0
	for item in contents:
		var count: Variant = contents[item]
		if inventory.get_def(str(item)).get("type") != "resource":
			return false
		if typeof(count) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(count)) or count < 1 or count > CARGO_CAPACITY or int(count) != count:
			return false
		total += int(count)
	return total <= CARGO_CAPACITY

func restore(saved: Dictionary) -> void:
	reset_pose()
	cargo.clear()
	if not saved.is_empty():
		anchor = Vector3(saved.xz[0], berth.y, saved.xz[1])
		yaw = float(saved.yaw)
		for item in saved.cargo:
			cargo[item] = int(saved.cargo[item])
	heave = reef.waterline() + WATERLINE_OFFSET
	if hull != null:
		_update_hull()

func cargo_count() -> int:
	var total := 0
	for count in cargo.values():
		total += int(count)
	return total

func transfer_resource(inventory: InventorySystem, item: String, stow: bool) -> Dictionary:
	if inventory.get_def(item).get("type") != "resource":
		return {"ok": false, "reason": "INVALID_RESOURCE", "message": "货仓仅收纳捕捞和赶海资源"}
	var cargo_quantity := int(cargo.get(item, 0))
	if stow:
		if cargo_count() >= CARGO_CAPACITY:
			return {"ok": false, "reason": "CARGO_FULL", "message": "船只货仓已满"}
		# Existing forage grants contain no instance metadata. Leave any legacy
		# customized item in the bag instead of discarding its ownership metadata.
		var metadata: Variant = inventory.stored_instance_meta.get(item, [])
		if not metadata is Array or not metadata.is_empty():
			return {"ok": false, "reason": "RESOURCE_HAS_METADATA", "message": "带有独立属性的物品保留在背包"}
		if not inventory.remove_item(item, 1).ok:
			return {"ok": false, "reason": "BAG_EMPTY", "message": "背包里没有这项资源"}
		cargo[item] = cargo_quantity + 1
	else:
		if cargo_quantity == 0:
			return {"ok": false, "reason": "CARGO_EMPTY", "message": "货仓里没有这项资源"}
		if not inventory.add_item(item, 1).ok:
			return {"ok": false, "reason": "BAG_FULL", "message": "背包已达到该资源的堆叠上限"}
		if cargo_quantity == 1:
			cargo.erase(item)
		else:
			cargo[item] = cargo_quantity - 1
	return {"ok": true, "reason": "", "message": ("已存入 1 件" if stow else "已取回 1 件")}

func stop() -> void:
	speed = 0.0
	slew = 0.0
	notice = ""
	_must_release_controls = true

func _xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _mount() -> void:
	var pack: Node3D = town.sector_resource.instantiate()
	var source := pack.find_child(spec["mesh"], true, false) as Node3D
	if source == null:
		pack.free()
		push_error("G22 missing frozen G08 dinghy")
		return
	var visual := source.duplicate() as Node3D
	pack.free()
	hull = AnimatableBody3D.new()
	hull.name = ID
	hull.sync_to_physics = false
	hull.collision_layer = HULL_LAYER
	hull.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = _shape
	hull.add_child(shape)
	hull.add_child(visual)
	visual.transform = Transform3D.IDENTITY
	town._apply_transit_materials(visual)
	add_child(hull)
	hull.global_transform = Transform3D(Basis(Vector3.UP, yaw), anchor)
	town.records[ID] = {"node": hull, "role": spec["role"]}
	mounts += 1

func _release() -> void:
	town.records.erase(ID)
	remove_child(hull)
	hull.queue_free()
	hull = null
	ocean.set_shader_parameter("dry_hull", Vector4.ZERO)
	releases += 1

func forward() -> Vector3:
	return Basis(Vector3.UP, yaw).z

func local_anchor(offset: Vector3) -> Vector3:
	return anchor + Basis(Vector3.UP, yaw) * offset

func physics_step(player: PlayerController, delta: float, blocked: bool) -> void:
	var riding := player.boat_riding
	var distance := _xz_distance(anchor, player.global_position)
	if hull == null and (riding or distance <= MOUNT_RADIUS) and town.transit_asset_ready():
		_mount()
	elif hull != null and not riding and distance >= RELEASE_RADIUS:
		_release()

	var s2b_contract = worlds.ocean_s2b.contract if (worlds != null and worlds.ocean_s2b != null and is_instance_valid(worlds.ocean_s2b)) else null
	if s2b_contract != null:
		_surface_clock = s2b_contract.surface_clock
	else:
		_surface_clock = fmod(_surface_clock + delta, 3600.0)
		ocean.set_shader_parameter("boat_wave_clock", _surface_clock)
	if hull == null:
		return
	if riding:
		_drive(delta, blocked or not player.mouse_captured or not get_window().has_focus())
	_update_hull()
	if riding:
		_camera_height = lerpf(_camera_height, heave, 1.0 - exp(-delta * 2.2))
		player.global_position = Vector3(anchor.x, _camera_height, anchor.z)
		player.velocity = Vector3.ZERO

func _drive(delta: float, blocked: bool) -> void:
	if blocked:
		stop()
		return
	var gas := float(Input.is_key_pressed(KEY_W)) - float(Input.is_key_pressed(KEY_S))
	var turn := float(Input.is_key_pressed(KEY_A)) - float(Input.is_key_pressed(KEY_D))
	if _must_release_controls:
		if gas == 0.0 and turn == 0.0:
			_must_release_controls = false
		return
	speed = lerpf(speed, gas * (FORWARD_SPEED if gas > 0.0 else REVERSE_SPEED), 1.0 - exp(-2.8 * delta))
	var steering := turn * 1.12 * lerpf(0.47, 1.0, absf(speed) / FORWARD_SPEED)
	slew = lerpf(slew, steering, 1.0 - exp(-4.5 * delta))
	var next_yaw := wrapf(yaw + slew * delta, -PI, PI)
	var next_anchor := anchor + Basis(Vector3.UP, next_yaw).z * speed * delta
	if absf(speed) < 0.015 and absf(slew) < 0.009:
		return
	var leading := Basis(Vector3.UP, next_yaw).z * signf(speed)
	reef.g20_stream.prioritize_passage(next_anchor + leading * (2.4 + absf(speed) * 1.25))
	notice = _navigation_block(next_anchor, next_yaw)
	if notice.is_empty():
		anchor = next_anchor
		yaw = next_yaw
	else:
		speed = 0.0
		slew = 0.0

func _navigation_block(point: Vector3, heading: float) -> String:
	var basis := Basis(Vector3.UP, heading)
	var anchors := [Vector2.ZERO]
	anchors.append_array(HULL_SECTION)
	var waterline: float = reef.waterline()
	var shallowest := -INF
	var in_slip := absf(point.z - berth.z) < 0.35 and absf(wrapf(heading - berth_yaw, -PI, PI)) < 0.22 and point.x < berth.x + 5.0
	# The historical berth sits in a narrow tidal slip. Its stern may float over
	# the shallow launch shelf only inside the approach lane.
	for offset in anchors:
		var probe: Vector3 = point + basis * Vector3(offset.x, 0.0, offset.y)
		if not reef.contains(probe) or probe.x > 439.0 or absf(probe.z) > 419.0:
			return "已到航行水域边界"
		if not reef.g20_stream.ready_at_world(probe):
			reef.g20_stream.prioritize_passage(probe)
			return "海床尚未就绪 · 可沿已航行方向返回"
		var draft := MIN_DRAFT
		var launch_lane := in_slip and absf(probe.z - berth.z) < 1.15 and probe.x >= berth.x - 2.32 and probe.x < berth.x + 2.6
		if launch_lane:
			draft = 0.04
		var bed: float = worlds.sample_bed_height(probe.x, probe.z)
		shallowest = maxf(bed, shallowest)
		if bed > waterline - draft:
			return "水太浅 · 请倒车或转舵"
	_hull_query.exclude = []
	if in_slip and town.port_group != null and point.x < berth.x + 1.28:
		var gangway := town.port_group.get_node_or_null("east_wharf_nav_collision") as StaticBody3D
		if gangway != null:
			_hull_query.exclude = [gangway.get_rid()]
	var probe_height := waterline - 0.065
	if in_slip:
		probe_height = maxf(probe_height, shallowest + 0.205)
	var space := get_world_3d().direct_space_state
	var target := Vector3(point.x, probe_height, point.z)
	_hull_query.transform = Transform3D(basis, target)
	_hull_query.motion = Vector3.ZERO
	if not space.intersect_shape(_hull_query, 1).is_empty():
		return "前方有障碍 · 请倒车或转舵"
	var travel := Vector3(point.x - anchor.x, 0.0, point.z - anchor.z)
	if travel.length_squared() > 0.000001:
		_hull_query.transform.origin = target - travel
		_hull_query.motion = travel
		var sweep := space.cast_motion(_hull_query)
		if not sweep.is_empty() and sweep[0] < 0.999:
			return "前方有障碍 · 请倒车或转舵"
	return ""

func _wave(at: Vector3, wind: Vector2, swell: float) -> float:
	if worlds != null and worlds.ocean_s2b != null and is_instance_valid(worlds.ocean_s2b) and worlds.ocean_s2b.contract != null:
		return worlds.ocean_s2b.contract.sample_base_wave(at.x, at.z)
	var along := (wind + Vector2(0.0001, 0.0)).normalized()
	var across := Vector2(-along.y, along.x)
	var dirs := WAVE_DIRECTIONS + [(along + 0.41 * across).normalized(), (along - 0.63 * across).normalized()]
	var height := 0.0
	for i in 5:
		var gust := 0.69 + 2.0 * wind.length() if i > 2 else 1.0
		var phase: float = WAVE_NUMBER[i] * dirs[i].dot(Vector2(at.x, at.z)) - _surface_clock * sqrt(9.81 * WAVE_NUMBER[i]) * gust + float(i) * 1.87
		height += WAVE_HEIGHT[i] * sin(phase)
	return height * swell

func _update_hull() -> void:
	var wind: Vector2 = ocean.get_shader_parameter("wind")
	var swell: float = ocean.get_shader_parameter("swell")
	var surface: float = reef.waterline() + WATERLINE_OFFSET + _wave(anchor, wind, swell)
	# Keep the overlapping gangway and the old stern above the shallows at low wave.
	var berth_weight := 1.0 - smoothstep(0.75, 3.4, _xz_distance(anchor, berth))
	heave = lerpf(surface, maxf(surface, berth.y - 0.035), berth_weight)
	var pitch := atan2(_wave(local_anchor(Vector3(0, 0, 1.6)), wind, swell) - _wave(local_anchor(Vector3(0, 0, -1.6)), wind, swell), 3.2)
	var roll := atan2(_wave(local_anchor(Vector3(0.7, 0, 0)), wind, swell) - _wave(local_anchor(Vector3(-0.7, 0, 0)), wind, swell), 1.4)
	pitch = clampf(-pitch, -0.095, 0.095) * (1.0 - 0.65 * berth_weight)
	roll = clampf(roll - slew * speed * 0.016, -0.12, 0.12)
	var frame := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(pitch, 0, roll))
	hull.global_transform = Transform3D(frame, Vector3(anchor.x, heave, anchor.z))
	ocean.set_shader_parameter("dry_hull", Vector4(anchor.x, anchor.z, yaw, 1.0))
	ocean.set_shader_parameter("boat_hull_y", heave)
	ocean.set_shader_parameter("boat_hull_inverse", frame.transposed())

func can_board(player: PlayerController) -> bool:
	if hull == null or player.is_seated:
		return false
	var feet := player.global_position
	# Close to the actual gunwale or at the original gangway. Deep divers have to surface first.
	if player.water_mode == PlayerController.WaterMode.LAND:
		if _xz_distance(feet, dock_hint) > 0.93 or not near_dock():
			return false
	else:
		if player.water_mode != PlayerController.WaterMode.SURFACE_SWIM or feet.y < reef.waterline() - 0.80:
			return false
	var local := Basis(Vector3.UP, -yaw) * (feet - anchor)
	var dx := maxf(absf(local.x) - 0.74, 0.0)
	var dz := maxf(absf(local.z) - 1.73, 0.0)
	if Vector2(dx, dz).length() > 1.05:
		return false
	var eye := player.camera.global_position
	var target := Vector3(anchor.x, heave + 0.54, anchor.z)
	if -player.camera.global_basis.z.dot((target - eye).normalized()) < 0.22:
		return false
	var ray := PhysicsRayQueryParameters3D.create(eye, target, 1, [player.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func near_dock() -> bool:
	if town.port_group == null or _xz_distance(anchor, berth) >= MAX_DOCK_DISTANCE:
		return false
	var stern := local_anchor(Vector3(0.0, 0.0, -2.1))
	var bow := local_anchor(Vector3(0.0, 0.0, 2.1))
	return minf(_xz_distance(stern, dock_hint), _xz_distance(bow, dock_hint)) <= 1.8

func board(player: PlayerController, align: bool = true) -> void:
	stop()
	_camera_height = heave
	player.enter_boat(Vector3(anchor.x, heave, anchor.z), yaw + PI if align else player.rotation.y)

func _landing_clear(player: PlayerController, feet: Vector3) -> bool:
	var collider := player.body_shape
	_landing_query.shape = collider.shape
	_landing_query.transform = Transform3D(Basis.IDENTITY, feet + collider.position)
	_landing_query.exclude = [player.get_rid()]
	_landing_query.collision_mask = 1 | HULL_LAYER
	return get_world_3d().direct_space_state.intersect_shape(_landing_query, 1).is_empty()

func disembark(player: PlayerController) -> String:
	if absf(speed) > 0.40 or absf(slew) > 0.27:
		return "请先停船"
	if near_dock():
		var space := get_world_3d().direct_space_state
		for offset in [Vector3(-0.23, 0.0, 0.60), Vector3(-0.23, 0.0, -0.60), Vector3.ZERO]:
			var end: Vector3 = dock_hint + offset
			var ray := PhysicsRayQueryParameters3D.create(end + Vector3.UP * 1.4, end - Vector3.UP * 0.15, 1)
			var floor_hit := space.intersect_ray(ray)
			if not floor_hit.is_empty():
				var landing: Vector3 = floor_hit.position + Vector3.UP * 0.06
				if _landing_clear(player, landing):
					stop()
					player.leave_boat(landing, false)
					return "已上栈桥"
		return "再靠近栈桥后下船"
	for side in [1.0, -1.0]:
		var landing := local_anchor(Vector3(side * 1.26, 0.0, 0.05))
		landing.y = reef.waterline() - 0.43
		if reef.contains(landing) and reef.g20_stream.ready_at_world(landing) and worlds.sample_bed_height(landing.x, landing.z) < landing.y - 0.28 and _landing_clear(player, landing):
			stop()
			player.leave_boat(landing, true)
			return "已入水 · 上浮并面向船体可返回"
	return "两侧无法安全入水 · 请先移至更深处"

func prompt(player: PlayerController) -> String:
	if player.boat_riding:
		var action := "停船后可离开" if absf(speed) > 0.40 else ("[E] 靠岸下船" if near_dock() else "[E] 沿船舷入水")
		var progress := "航速 %.1f m/s" % absf(speed)
		return "%s · W/S 航行 · A/D 转舵 · [I] 货仓 · %s" % [action, progress if notice.is_empty() else notice]
	return "[E] 登上小艇" if can_board(player) else ""
