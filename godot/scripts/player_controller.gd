extends CharacterBody3D
class_name PlayerController

# First-Person CharacterBody3D Controller for TE-G01 Godot Pilot.
# - Real mouse look (click viewport to capture mouse, ESC to release for HUD).
# - WASD walking + Shift sprint + real wall/counter/door collision + gravity.
# - Raycast placement target helper (hits tables/counters/floors on layer 2).
# - Held flashlight toggle (F key) reusing shared_coastal_flashlight contract parameters.

const LuminaireSysScript = preload("res://scripts/luminaire_system.gd")
const WALK_SPEED := 3.1
const SPRINT_SPEED := 5.2
const MOUSE_SENS := 0.0022
const EYE_HEIGHT := 1.56

var head: Node3D
var camera: Camera3D
var held_torch: SpotLight3D
var held_torch_on: bool = false
var mouse_captured: bool = false
var pitch_rad: float = 0.0
var benchmark_override: bool = false

func _init() -> void:
	name = "Player"
	collision_layer = 4
	collision_mask = 1 # Collide with walls, floors, and closed doors

	var cs = CollisionShape3D.new()
	var cap = CapsuleShape3D.new()
	cap.radius = 0.27
	cap.height = 1.66
	cs.shape = cap
	cs.position = Vector3(0.0, 0.83, 0.0)
	add_child(cs)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, EYE_HEIGHT, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "FirstPersonCamera"
	camera.fov = 58.0
	camera.near = 0.055
	camera.far = 380.0
	head.add_child(camera)

	# Held flashlight attached to player camera (matches shared_coastal_flashlight contract)
	held_torch = SpotLight3D.new()
	held_torch.name = "HeldFlashlight"
	held_torch.position = Vector3(0.18, -0.14, -0.25)
	held_torch.light_color = Color.html("#fff4e0")
	held_torch.light_energy = 22.0 * LuminaireSysScript.SPOT_ENERGY_SCALE
	held_torch.light_indirect_energy = LuminaireSysScript.PRIMARY_INDIRECT_ENERGY
	held_torch.spot_range = 11.5
	held_torch.spot_angle = rad_to_deg(0.36)
	held_torch.spot_angle_attenuation = 0.44
	held_torch.spot_attenuation = 2.0
	held_torch.light_size = 0.026
	held_torch.shadow_enabled = true
	held_torch.shadow_bias = 0.03
	held_torch.visible = false
	camera.add_child(held_torch)

func place_at_look(eye_pos: Vector3, look_target: Vector3) -> void:
	global_position = Vector3(eye_pos.x, max(0.0, eye_pos.y - EYE_HEIGHT), eye_pos.z)
	head.position.y = eye_pos.y - global_position.y
	var dir = (look_target - eye_pos).normalized()
	rotation.y = atan2(-dir.x, -dir.z)
	pitch_rad = clamp(asin(clamp(dir.y, -0.99, 0.99)), -1.4, 1.4)
	head.rotation.x = pitch_rad
	camera.position = Vector3.ZERO
	camera.rotation = Vector3.ZERO

func set_camera_free_pose(pos: Vector3, look_target: Vector3) -> void:
	# Used by deterministic pre-registered benchmark cameras (bypasses body height clamping)
	global_position = pos
	head.position = Vector3.ZERO
	rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	camera.position = Vector3.ZERO
	camera.look_at(look_target, Vector3.UP)

func set_mouse_capture(captured: bool) -> void:
	mouse_captured = captured
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE)

func toggle_held_flashlight() -> bool:
	held_torch_on = not held_torch_on
	held_torch.visible = held_torch_on
	return held_torch_on

func get_placement_target(asset_id: String, max_dist: float = 4.2) -> Dictionary:
	# Raycast forward from camera center against layer 2 (tables/counters/floors)
	var space = get_world_3d().direct_space_state
	var origin = camera.global_position
	var fwd = -camera.global_transform.basis.z
	var query = PhysicsRayQueryParameters3D.create(origin, origin + fwd * max_dist, 2)
	var hit = space.intersect_ray(query)
	var yaw = atan2(fwd.x, fwd.z)
	if not hit.is_empty():
		var pos: Vector3 = hit["position"]
		# Floor lamp always stands on floor y=0 if ray hits near wall/floor
		if asset_id == "shared_coastal_floor_lamp" and pos.y < 0.25:
			pos.y = 0.0
		return {"at": pos, "yaw": yaw, "hit": true}
	var fallback = origin + Vector3(fwd.x, 0.0, fwd.z).normalized() * 1.55
	fallback.y = 0.0 if asset_id == "shared_coastal_floor_lamp" else 0.76
	return {"at": fallback, "yaw": yaw, "hit": false}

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
	if benchmark_override:
		return
	var input_vec = Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_vec.y -= 1.0
	if Input.is_key_pressed(KEY_S): input_vec.y += 1.0
	if Input.is_key_pressed(KEY_A): input_vec.x -= 1.0
	if Input.is_key_pressed(KEY_D): input_vec.x += 1.0
	if input_vec.length_squared() > 0.001:
		input_vec = input_vec.normalized()

	var spd = SPRINT_SPEED if Input.is_key_pressed(KEY_SHIFT) else WALK_SPEED
	var move_dir = (global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y))
	move_dir.y = 0.0
	velocity.x = move_dir.x * spd
	velocity.z = move_dir.z * spd
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
