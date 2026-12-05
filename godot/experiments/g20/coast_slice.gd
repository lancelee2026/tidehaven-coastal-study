extends Node3D

## TE-G20 Isolated Production Coast Slice
## Verifies the editable coastal terrain + triplanar rocks + multi-material coast shader +
## unified bathymetry + frozen G19 streaming ocean in isolation before opt-in production integration.

const Coords = preload("res://scripts/coast_coords.gd")
const CoastStream = preload("res://scripts/coast_world_stream.gd")

var stream := CoastStream.new()
var lighting := preload("res://scripts/lighting_env.gd").new()
var space_budget := preload("res://scripts/space_render_budget.gd").new()
var player := CharacterBody3D.new()
var camera := Camera3D.new()
var ocean := MeshInstance3D.new()
var label := Label.new()
var underwater: Environment
var water_weight := 0.0
var _ocean_mat: ShaderMaterial

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	add_child(lighting)
	lighting.setup()
	lighting.set_quality_tier("medium")
	lighting.set_upsampling_enabled(not args.has("--native"))
	lighting.set_weather("day")
	add_child(space_budget)
	space_budget.set_active(true)
	underwater = lighting.env_res.duplicate()

	add_child(stream)
	stream.setup(lighting, false)
	if OS.is_debug_build() and args.has("--g20-fail-east"):
		stream.failed[Coords.world_to_reef_tile(Vector3(76.0, -5.0, 10.0))] = true

	add_child(player)
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.55
	shape.shape = cap
	shape.position.y = 0.78
	player.add_child(shape)
	player.add_child(camera)
	camera.position.y = 1.50
	camera.far = 2000.0
	camera.current = true
	player.floor_max_angle = deg_to_rad(46.0)

	# Start at Cottage porch-to-shore anchor (-4.5, ground, 6.0), facing east toward sea & shallow reef!
	var start_x := -4.5
	var start_z := 6.0
	player.position = Vector3(start_x, stream.sample_world_height(start_x, start_z) + 0.15, start_z)
	player.rotation.y = -PI * 0.44
	camera.rotation.x = -0.14

	_make_ocean()
	add_child(label)
	label.position = Vector2(20, 18)
	label.add_theme_constant_override("outline_size", 5)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _make_ocean() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(2048, 2048)
	plane.subdivide_width = 255
	plane.subdivide_depth = 255
	ocean.mesh = plane
	_ocean_mat = ShaderMaterial.new()
	_ocean_mat.shader = preload("res://shaders/coastal_ocean.gdshader")
	_ocean_mat.set_shader_parameter("ripples", preload("res://assets/textures/wind-waves.png"))
	stream.apply_bathymetry_to_ocean(_ocean_mat)
	ocean.material_override = _ocean_mat
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(ocean)
	lighting.register_ocean_material(_ocean_mat)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-e.relative.x * 0.0022)
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * 0.0022, -1.48, 1.48)
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if e is InputEventMouseButton and e.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	stream.update_runtime_budget(camera.global_position, "day", water_weight > 0.05 or camera.global_position.y < Coords.PRODUCTION_WATERLINE + 0.65)
	stream.follow(player.position)
	ocean.position = Vector3(roundf(player.position.x / 8.0) * 8.0, Coords.PRODUCTION_WATERLINE, roundf(player.position.z / 8.0) * 8.0)
	var depth := Coords.PRODUCTION_WATERLINE - camera.global_position.y
	water_weight = lerpf(water_weight, smoothstep(0.02, 0.37, depth), 1.0 - exp(-9.0 * delta))
	camera.environment = underwater if water_weight >= 0.005 else null
	if camera.environment:
		var column := 1.0 - exp(-maxf(0.0, depth) * 0.082)
		underwater.fog_light_color = lighting.env_res.fog_light_color.lerp(Color(0.052, 0.23, 0.26).lerp(Color(0.026, 0.112, 0.145), column), water_weight)
		underwater.fog_light_energy = lerpf(lighting.env_res.fog_light_energy, 0.70, water_weight)
		underwater.fog_density = lerpf(lighting.env_res.fog_density, 0.033 + column * 0.012, water_weight)
		underwater.fog_sky_affect = 1.0
	label.text = "TE-G20 生产海岸切片   WASD 移动  鼠标环顾  空格上浮  Ctrl 下潜  Shift 加速\n世界 (%.1f, %.1f, %.1f)  水深 %.1fm  分块 %s  已生成 %d  已释放 %d" % [
		player.position.x, player.position.y, player.position.z, maxf(depth, 0.0), str(stream.center), stream.loads, stream.releases
	]

func _physics_process(dt: float) -> void:
	var p := player.position
	if not stream.ready_at_world(p):
		return
	var dx := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var dz := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	var swimming := p.y < Coords.PRODUCTION_WATERLINE - 0.18
	var aim := camera.global_basis if swimming else player.basis
	var spd := 9.0 if Input.is_physical_key_pressed(KEY_SHIFT) else 4.2
	var wish: Vector3 = (aim * Vector3(dx, 0.0, dz)).limit_length() * spd
	if swimming:
		camera.position.y = move_toward(camera.position.y, 0.65, dt * 4.0)
		wish.y += 3.2 * (int(Input.is_physical_key_pressed(KEY_SPACE)) - int(Input.is_physical_key_pressed(KEY_CTRL)))
		if p.y > Coords.PRODUCTION_WATERLINE - 0.15 and wish.y > 0.0:
			wish.y = 0.0
	else:
		camera.position.y = move_toward(camera.position.y, 1.50, dt * 4.0)
		wish.y = player.velocity.y - 14.0 * dt
	player.velocity = wish
	var next := p + wish * dt
	var lead := Vector3(wish.x, 0.0, wish.z).normalized() * 0.31
	if stream.passage_ready(next, p) and stream.passage_ready(next + lead, p):
		player.move_and_slide()
	else:
		player.velocity = Vector3.ZERO
