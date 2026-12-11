extends CharacterBody3D
class_name PlayerController

# First-Person CharacterBody3D Controller for TE-G03 Complete Coastal Cottage Experience.
# - Real mouse look + WASD + Shift sprint + smooth slope/stair stepping.
# - Held flashlight 100% bound to res://assets/data/items_contract.json (shared_coastal_flashlight).
# - Live placement preview indicator (green = valid support, red = rejected).
# - Safe seating & stand-up (C key) on window bench, living sofa, and porch chair.
# - Deep-water shoreline safety clamp with gentle player feedback (never falls into ocean void).
# - Supports BOTH real physics-driven walking (drive_physics_walk) AND scripted benchmark poses.

const LuminaireSysScript = preload("res://scripts/luminaire_system.gd")
const WALK_SPEED := 2.9
const SPRINT_SPEED := 4.9
const MOUSE_SENS := 0.0022
const DEFAULT_EYE_HEIGHT := 1.60

var head: Node3D
var camera: Camera3D
var held_torch: SpotLight3D
var held_torch_on: bool = false
var held_torch_contract_bound: Dictionary = {}
var mouse_captured: bool = false
var pitch_rad: float = 0.0
var eye_height: float = DEFAULT_EYE_HEIGHT
var benchmark_override: bool = false
var ui_input_blocked: bool = false

# Seating state (E3 living experience)
var is_seated: bool = false
var active_seat: Dictionary = {}
var _pre_seat_pos: Vector3 = Vector3.ZERO
var _last_safe_ground_pos: Vector3 = Vector3(-5.03, 2.68, -0.92)
enum WaterMode { LAND, SURFACE_SWIM, SUBMERGED }
var boat_riding := false
var bike_riding := false
var body_shape: CollisionShape3D
var water_mode: WaterMode = WaterMode.LAND
var water_notice := ""
var water_recovery_notice := ""
var shoreline_notice_timer: float = 0.0
var shoreline_notice_text: String = ""

# Optional callback reference to WorldLoader for safe water depth check
var world_loader_ref = null

# Real physics-driven automated walk inputs (distinct from scripted camera teleport!)
var auto_walk_active: bool = false
var auto_walk_input: Vector2 = Vector2.ZERO
var auto_walk_yaw_rate: float = 0.0

# Optional live placement preview ghost
var preview_mesh: MeshInstance3D
var preview_home_footprint := false
var preview_mat_ok: StandardMaterial3D
var preview_mat_bad: StandardMaterial3D

func _init() -> void:
	name = "Player"
	collision_layer = 4
	collision_mask = 1 # Walls, terrain heightfield, floors, doors (open & closed panels!)
	floor_max_angle = deg_to_rad(44.0)
	floor_snap_length = 0.28
	up_direction = Vector3.UP

	body_shape = CollisionShape3D.new()
	var cs := body_shape
	var cap = CapsuleShape3D.new()
	cap.radius = 0.24
	cap.height = 1.66
	cs.shape = cap
	cs.position = Vector3(0.0, 0.83, 0.0)
	add_child(cs)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, eye_height, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = 59.0
	camera.near = 0.055
	camera.far = 480.0
	head.add_child(camera)

	held_torch = SpotLight3D.new()
	held_torch.name = "HeldFlashlight"
	held_torch.visible = false
	camera.add_child(held_torch)

func bind_held_flashlight_contract(luminaires_sys) -> void:
	var item_spec: Dictionary = luminaires_sys.get_item_spec("shared_coastal_flashlight")
	var lspec: Dictionary = item_spec["luminaire"]
	var beam: Dictionary = lspec["beam"]
	var off = item_spec.get("heldOffsetLocal", [0.18, -0.14, -0.25])
	held_torch.position = Vector3(float(off[0]), float(off[1]), float(off[2]))
	held_torch.light_color = Color.html(lspec["color"])
	held_torch.light_energy = float(lspec["intensity"]) * LuminaireSysScript.SPOT_ENERGY_SCALE
	held_torch.light_indirect_energy = LuminaireSysScript.PRIMARY_INDIRECT_ENERGY
	held_torch.spot_range = float(beam["distance"])
	held_torch.spot_angle = rad_to_deg(float(beam["angle"]))
	held_torch.spot_angle_attenuation = float(beam["penumbra"])
	held_torch.spot_attenuation = 2.0
	held_torch.light_size = float(lspec["physicalRadiusM"])
	held_torch.shadow_enabled = bool(lspec.get("shadowPolicy", {}).get("castShadow", true))
	held_torch.shadow_bias = 0.03
	held_torch.shadow_normal_bias = 1.1
	held_torch_contract_bound = {
		"assetId": "shared_coastal_flashlight",
		"color": lspec["color"],
		"intensity": float(lspec["intensity"]),
		"lightEnergy": snapped(held_torch.light_energy, 0.001),
		"spotRange": held_torch.spot_range,
		"spotAngleDeg": snapped(held_torch.spot_angle, 0.01),
		"physicalRadiusM": held_torch.light_size,
	}

func init_placement_preview(parent_node: Node3D) -> void:
	preview_mesh = MeshInstance3D.new()
	preview_mesh.name = "PlacementPreview"
	var cyl = CylinderMesh.new()
	cyl.top_radius = 0.14; cyl.bottom_radius = 0.14; cyl.height = 0.03
	preview_mesh.mesh = cyl
	if preview_home_footprint:
		var tile := BoxMesh.new()
		tile.size = Vector3(1, .014, 1)
		preview_mesh.mesh = tile
		var direction := MeshInstance3D.new()
		var marker := PrismMesh.new()
		marker.size = Vector3(.24, .29, .03)
		direction.mesh = marker
		direction.rotation.x = PI * .5
		direction.position = Vector3(0, .019, .30)
		direction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		direction.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("#faf1d8")
		direction.material_override = mat
		preview_mesh.add_child(direction)
	preview_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	preview_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	preview_mesh.visible = false
	preview_mat_ok = StandardMaterial3D.new()
	preview_mat_ok.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	preview_mat_ok.albedo_color = Color(0.22, 0.92, 0.45, 0.55)
	preview_mat_ok.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	preview_mat_bad = StandardMaterial3D.new()
	preview_mat_bad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	preview_mat_bad.albedo_color = Color(0.95, 0.25, 0.22, 0.55)
	preview_mat_bad.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	parent_node.add_child(preview_mesh)

func update_preview(val_result: Dictionary) -> void:
	if preview_mesh == null or not is_instance_valid(preview_mesh):
		return
	if val_result.has("at") and not is_seated:
		preview_mesh.visible = true
		preview_mesh.global_position = val_result["at"] + Vector3(0.0, 0.018, 0.0)
		if preview_home_footprint:
			var bounds: Vector3 = val_result.get("halfExtents", Vector3(.14, .14, .14))
			preview_mesh.scale = Vector3(bounds.x * 2.0, 1, bounds.z * 2.0)
			preview_mesh.rotation.y = float(val_result.get("yaw", 0.0))
		preview_mesh.material_override = preview_mat_ok if bool(val_result.get("valid", false)) else preview_mat_bad
	else:
		preview_mesh.visible = false

func place_at_look(eye_pos: Vector3, look_target: Vector3, p_eye_height: float = DEFAULT_EYE_HEIGHT) -> void:
	water_mode = WaterMode.LAND
	motion_mode = MOTION_MODE_GROUNDED
	water_notice = ""
	camera.environment = null
	velocity = Vector3.ZERO
	is_seated = false
	active_seat = {}
	eye_height = p_eye_height
	global_position = Vector3(eye_pos.x, eye_pos.y - eye_height, eye_pos.z)
	_last_safe_ground_pos = global_position
	velocity = Vector3.ZERO
	head.position = Vector3(0.0, eye_height, 0.0)
	var dir = (look_target - eye_pos).normalized()
	rotation.y = atan2(-dir.x, -dir.z)
	pitch_rad = clamp(asin(clamp(dir.y, -0.99, 0.99)), -1.42, 1.42)
	head.rotation = Vector3(pitch_rad, 0.0, 0.0)
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func sit_at(seat: Dictionary) -> void:
	if seat.is_empty():
		return
	_pre_seat_pos = global_position
	is_seated = true
	active_seat = seat
	velocity = Vector3.ZERO
	var se = seat["sitEye"]
	var lk = seat["lookAt"]
	var eye_v = Vector3(float(se[0]), float(se[1]), float(se[2]))
	var look_v = Vector3(float(lk[0]), float(lk[1]), float(lk[2]))
	global_position = Vector3(eye_v.x, eye_v.y - 1.15, eye_v.z)
	head.position = Vector3(0.0, 1.15, 0.0)
	var dir = (look_v - eye_v).normalized()
	rotation.y = atan2(-dir.x, -dir.z)
	pitch_rad = clamp(asin(clamp(dir.y, -0.99, 0.99)), -1.15, 1.15)
	head.rotation = Vector3(pitch_rad, 0.0, 0.0)
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func get_pre_seat_position() -> Vector3:
	return _pre_seat_pos

func stand_up(verified_exit: Vector3 = Vector3.INF) -> void:
	if not is_seated:
		return
	var target_pos = _pre_seat_pos
	if active_seat.has("standPos"):
		var sp = active_seat["standPos"]
		target_pos = Vector3(float(sp[0]), float(sp[1]), float(sp[2]))
	if verified_exit.is_finite():
		target_pos = verified_exit
	is_seated = false
	active_seat = {}
	global_position = target_pos
	_last_safe_ground_pos = target_pos
	velocity = Vector3.ZERO
	head.position = Vector3(0.0, eye_height, 0.0)

func set_camera_free_pose(pos: Vector3, look_target: Vector3) -> void:
	is_seated = false
	auto_walk_active = false
	global_position = pos
	velocity = Vector3.ZERO
	head.position = Vector3.ZERO
	rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.look_at(look_target, Vector3.UP)

func set_physics_walk_drive(active: bool, move_vec: Vector2 = Vector2.ZERO, yaw_rate: float = 0.0) -> void:
	if active and is_seated:
		stand_up()
	auto_walk_active = active
	auto_walk_input = move_vec
	auto_walk_yaw_rate = yaw_rate

func set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)

func toggle_held_flashlight() -> bool:
	held_torch_on = not held_torch_on
	held_torch.visible = held_torch_on
	return held_torch_on

func get_aim_ray() -> Dictionary:
	return {
		"origin": camera.global_position,
		"dir": -camera.global_transform.basis.z,
	}

func enter_boat(feet: Vector3, heading: float) -> void:
	boat_riding = true
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	water_mode = WaterMode.LAND
	water_notice = ""
	global_position = feet
	rotation.y = wrapf(heading, -PI, PI)
	head.position.y = 1.35

func leave_boat(feet: Vector3, swimming: bool) -> void:
	clear_boat_mode()
	global_position = feet
	velocity = Vector3.ZERO
	water_mode = WaterMode.SURFACE_SWIM if swimming else WaterMode.LAND
	motion_mode = MOTION_MODE_FLOATING if swimming else MOTION_MODE_GROUNDED
	head.position.y = 0.66 if swimming else eye_height

func clear_boat_mode() -> void:
	if boat_riding:
		collision_layer = 4
		collision_mask = 1
		boat_riding = false

func enter_bike(seat_feet: Vector3, heading: float) -> void:
	bike_riding = true
	is_seated = false
	active_seat = {}
	collision_layer = 0
	collision_mask = 0
	velocity = Vector3.ZERO
	water_mode = WaterMode.LAND
	motion_mode = MOTION_MODE_GROUNDED
	water_notice = ""
	global_position = seat_feet
	rotation.y = wrapf(heading, -PI, PI)
	pitch_rad = clampf(pitch_rad, -0.14, 0.20)
	head.rotation.x = pitch_rad
	head.position.y = 1.38
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func leave_bike(feet: Vector3) -> void:
	clear_bike_mode()
	global_position = feet
	_last_safe_ground_pos = feet
	velocity = Vector3.ZERO
	water_mode = WaterMode.LAND
	motion_mode = MOTION_MODE_GROUNDED
	head.position.y = eye_height
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func clear_bike_mode() -> void:
	if bike_riding:
		collision_layer = 4
		collision_mask = 1
		bike_riding = false

func get_pose_dict() -> Dictionary:
	return {
		"pos": [snapped(global_position.x, 0.001), snapped(global_position.y, 0.001), snapped(global_position.z, 0.001)],
		"yaw": snapped(rotation.y, 0.001),
		"pitch": snapped(pitch_rad, 0.001),
		"isSeated": is_seated,
		"seatId": str(active_seat.get("id", "")),
	}

func apply_pose_dict(d: Dictionary, safe_fallback: Vector3) -> void:
	var p_arr = d.get("pos", null)
	if p_arr is Array and p_arr.size() == 3:
		var p = Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		var reef = world_loader_ref.reef_water if world_loader_ref != null else null
		water_mode = WaterMode.LAND
		motion_mode = MOTION_MODE_GROUNDED
		water_notice = ""
		water_recovery_notice = ""
		velocity = Vector3.ZERO
		if reef != null and reef.contains(p) and p.y < reef.waterline() - 0.24 and p.y > -36.0:
			# A save can load before Godot has synchronized the new world physics.
			# Start this pose safely at the surface in the same water column.
			water_mode = WaterMode.SURFACE_SWIM
			motion_mode = MOTION_MODE_FLOATING
			p.y = reef.waterline() - 0.43
			water_recovery_notice = "已在存档海域上浮。背包物品已保留。"
		elif world_loader_ref != null and (world_loader_ref.is_deep_water_pos(p) or p.y < -36.0):
			if reef != null:
				p = reef.safe_shore()
				p.y = world_loader_ref.sample_bed_height(p.x, p.z) + 0.06
				water_recovery_notice = "存档位置已超出安全水域，已回到岸边。背包物品已保留。"
			else:
				p = safe_fallback
		is_seated = false
		active_seat = {}
		global_position = p
		_last_safe_ground_pos = p
		head.position = Vector3(0.0, eye_height if water_mode == WaterMode.LAND else 0.66, 0.0)
		rotation.y = float(d.get("yaw", rotation.y))
		pitch_rad = clamp(float(d.get("pitch", 0.0)), -1.42, 1.42)
		head.rotation = Vector3(pitch_rad, 0.0, 0.0)
		camera.position = Vector3.ZERO
		camera.rotation = Vector3.ZERO

func _unhandled_input(event: InputEvent) -> void:
	if benchmark_override or ui_input_blocked:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not mouse_captured:
			set_mouse_capture(true)
	elif event is InputEventMouseMotion and mouse_captured:
		rotation.y -= event.relative.x * MOUSE_SENS
		pitch_rad = clamp(pitch_rad - event.relative.y * MOUSE_SENS, -1.42, 1.42)
		head.rotation.x = pitch_rad
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if mouse_captured:
			set_mouse_capture(false)

func _physics_process(delta: float) -> void:
	if shoreline_notice_timer > 0.0:
		shoreline_notice_timer = max(0.0, shoreline_notice_timer - delta)
		if shoreline_notice_timer <= 0.0:
			shoreline_notice_text = ""

	var town = world_loader_ref.town if world_loader_ref != null else null
	var boat = town.boat if town != null else null
	var bicycle = town.bicycle if town != null else null
	if boat != null:
		if not boat_riding and not bike_riding:
			collision_mask = 1 | boat.HULL_LAYER | (bicycle.BIKE_LAYER if bicycle != null else 0)
		boat.physics_step(self, delta, ui_input_blocked or benchmark_override)
		if boat_riding:
			return
	if bicycle != null:
		if not boat_riding and not bike_riding:
			collision_mask = 1 | (boat.HULL_LAYER if boat != null else 0) | bicycle.BIKE_LAYER
		bicycle.physics_step(self, delta, ui_input_blocked or benchmark_override)
		if bike_riding:
			return

	if (benchmark_override and not auto_walk_active) or ui_input_blocked:
		velocity = Vector3.ZERO
		return
	if is_seated:
		velocity = Vector3.ZERO
		return

	var input_vec = Vector2.ZERO
	var spd = WALK_SPEED
	if auto_walk_active:
		input_vec = auto_walk_input
		rotation.y += auto_walk_yaw_rate * delta
	else:
		if Input.is_key_pressed(KEY_W): input_vec.y -= 1.0
		if Input.is_key_pressed(KEY_S): input_vec.y += 1.0
		if Input.is_key_pressed(KEY_A): input_vec.x -= 1.0
		if Input.is_key_pressed(KEY_D): input_vec.x += 1.0
		if Input.is_key_pressed(KEY_SHIFT): spd = SPRINT_SPEED

	if input_vec.length_squared() > 0.001:
		input_vec = input_vec.normalized()
	var reef = world_loader_ref.reef_water if world_loader_ref != null else null
	if reef != null and (water_mode != WaterMode.LAND or reef.contains(global_position)):
		if _move_in_water(reef, input_vec, delta):
			return

	water_notice = ""
	head.position.y = move_toward(head.position.y, eye_height, delta * 4.0)
	var move_dir = (transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	else:
		velocity.y = minf(velocity.y, 0.0)

	var prev_pos = global_position
	move_and_slide()
	if reef == null and world_loader_ref != null and world_loader_ref.is_deep_water_pos(global_position):
		global_position = prev_pos
		velocity = Vector3.ZERO
		shoreline_notice_text = "当前海岸仅开放浅滩"
		shoreline_notice_timer = 2.4
	elif is_on_floor():
		_last_safe_ground_pos = global_position


func _sample_player_waterline_y(reef, shore_bed: float) -> float:
	## Uses S2-B base-wave contract height for SURFACE_SWIM buoyancy when active;
	## shore entry/exit hysteresis intentionally stays on mean waterline() to prevent shore chatter.
	if reef != null and reef.has_method("sample_surface_y"):
		var depth_est: float = maxf(0.2, float(reef.waterline()) - shore_bed)
		return float(reef.sample_surface_y(global_position.x, global_position.z, depth_est))
	return float(reef.waterline())


func _move_in_water(reef, input_vec: Vector2, delta: float) -> bool:
	var line: float = reef.waterline()
	var shore_position: bool = global_position.x < float(reef.survey["seamX"])
	var shore_bed: float = world_loader_ref.sample_bed_height(global_position.x, global_position.z) if shore_position else -3.0
	var surface_line: float = _sample_player_waterline_y(reef, shore_bed)
	var dive := Input.is_physical_key_pressed(KEY_CTRL)
	var rise := Input.is_physical_key_pressed(KEY_SPACE)
	if water_mode == WaterMode.LAND:
		if global_position.y > line - 0.23 or shore_bed >= line - 0.32:
			return false
		water_mode = WaterMode.SURFACE_SWIM
		motion_mode = MOTION_MODE_FLOATING
	elif shore_position and shore_bed > line - 0.26 and global_position.y >= shore_bed - 0.10 and not dive:
		water_mode = WaterMode.LAND
		motion_mode = MOTION_MODE_GROUNDED
		velocity.y = 0.0
		return false

	if global_position.y < -37.0:
		global_position = reef.safe_shore()
		global_position.y = world_loader_ref.sample_bed_height(global_position.x, global_position.z) + 0.06
		water_mode = WaterMode.LAND
		motion_mode = MOTION_MODE_GROUNDED
		velocity = Vector3.ZERO
		water_recovery_notice = "已从海域边缘安全返岸。"
		return true

	if water_mode == WaterMode.SURFACE_SWIM and dive:
		water_mode = WaterMode.SUBMERGED
	elif water_mode == WaterMode.SUBMERGED and not dive and global_position.y >= surface_line - 0.65:
		water_mode = WaterMode.SURFACE_SWIM

	var submerged := water_mode == WaterMode.SUBMERGED
	var basis_now := head.global_basis if submerged else global_basis
	var target := basis_now * Vector3(input_vec.x, 0.0, input_vec.y) * (3.15 if submerged else 3.55)
	if submerged:
		target.y = -2.55 if dive else (2.65 if rise else target.y)
	else:
		target.y = clampf((surface_line - 0.43 - global_position.y) * 4.8, -1.8, 2.25)
	var recovery: Vector3 = reef.recovery_current(global_position)
	# The shore stays open along X. The lateral sector limits still apply
	# in shallower columns, where the player can also swim along Z.
	if shore_position:
		recovery.x = 0.0
	if recovery.length_squared() > 0.0225:
		target += recovery
		water_notice = "外海水流较强 · 朝小屋方向返航"
	else:
		var scuba_hint := world_loader_ref != null and bool(world_loader_ref.get("g27_dive_experience_enabled"))
		if scuba_hint:
			water_notice = "潜游 · 空格上浮 · Ctrl 下潜 · N 水肺 · Y 面镜" if submerged else "海面 · Ctrl 潜入 · N 水肺"
		else:
			water_notice = "潜游 · 空格上浮 · Ctrl 下潜" if submerged else "海面 · Ctrl 潜入"
	head.position.y = move_toward(head.position.y, 0.66, delta * 4.5)
	velocity = velocity.lerp(target, 1.0 - exp(-delta * 7.5))
	if not reef.passage_ready(global_position + velocity * delta, global_position):
		velocity = Vector3.UP * maxf(0.0, velocity.y)
		if velocity.y > 0.0:
			move_and_collide(velocity * delta)
		water_notice = "正在载入海床" if not reef.has_failed_tiles() else "海床加载失败 · 空格上浮，沿原路退回浅礁"
		return true
	move_and_slide()
	return true
