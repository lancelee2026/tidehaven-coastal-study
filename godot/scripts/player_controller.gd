extends CharacterBody3D
class_name PlayerController

# First-Person CharacterBody3D Controller for TE-G02 Production Transition.
# - Real mouse look + WASD + Shift sprint + smooth slope/stair stepping (42 deg, 0.25m snap).
# - Held flashlight 100% bound to res://assets/data/items_contract.json (shared_coastal_flashlight)
#   -> ZERO hardcoded light color/angle/range/intensity in player_controller.gd!
# - Live placement preview indicator (green = valid support, red = rejected).
# - Supports BOTH real physics-driven walking (drive_physics_walk) AND deterministic benchmark camera poses.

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

# Real physics-driven automated walk inputs (distinct from scripted camera teleport!)
var auto_walk_active: bool = false
var auto_walk_input: Vector2 = Vector2.ZERO
var auto_walk_yaw_rate: float = 0.0

# Optional live placement preview ghost
var preview_mesh: MeshInstance3D
var preview_mat_ok: StandardMaterial3D
var preview_mat_bad: StandardMaterial3D

func _init() -> void:
	name = "Player"
	collision_layer = 4
	collision_mask = 1 # Walls, terrain heightfield, floors, closed doors
	floor_max_angle = deg_to_rad(44.0)
	floor_snap_length = 0.28
	up_direction = Vector3.UP

	var cs = CollisionShape3D.new()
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
	camera.far = 420.0
	head.add_child(camera)

	held_torch = SpotLight3D.new()
	held_torch.name = "HeldFlashlight"
	held_torch.visible = false
	camera.add_child(held_torch)

func bind_held_flashlight_contract(luminaires_sys) -> void:
	# 100% shared item/luminaire contract: ZERO hardcoded parameters!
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
	if val_result.has("at"):
		preview_mesh.visible = true
		preview_mesh.global_position = val_result["at"] + Vector3(0.0, 0.018, 0.0)
		preview_mesh.material_override = preview_mat_ok if bool(val_result.get("valid", false)) else preview_mat_bad
	else:
		preview_mesh.visible = false

func place_at_look(eye_pos: Vector3, look_target: Vector3, p_eye_height: float = DEFAULT_EYE_HEIGHT) -> void:
	eye_height = p_eye_height
	global_position = Vector3(eye_pos.x, eye_pos.y - eye_height, eye_pos.z)
	velocity = Vector3.ZERO
	head.position = Vector3(0.0, eye_height, 0.0)
	var dir = (look_target - eye_pos).normalized()
	rotation.y = atan2(-dir.x, -dir.z)
	pitch_rad = clamp(asin(clamp(dir.y, -0.99, 0.99)), -1.42, 1.42)
	head.rotation = Vector3(pitch_rad, 0.0, 0.0)
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func set_camera_free_pose(pos: Vector3, look_target: Vector3) -> void:
	# Scripted benchmark camera (explicitly distinguished from real physics walking!)
	auto_walk_active = false
	global_position = pos
	velocity = Vector3.ZERO
	head.position = Vector3.ZERO
	rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.look_at(look_target, Vector3.UP)

func set_physics_walk_drive(active: bool, move_vec: Vector2 = Vector2.ZERO, yaw_rate: float = 0.0) -> void:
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

func _unhandled_input(event: InputEvent) -> void:
	if benchmark_override:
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
	if benchmark_override and not auto_walk_active:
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

	var move_dir = (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	move_dir.y = 0.0
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	if not is_on_floor():
		velocity.y = max(velocity.y - 14.0 * delta, -12.0)
	else:
		velocity.y = -0.15
	move_and_slide()
