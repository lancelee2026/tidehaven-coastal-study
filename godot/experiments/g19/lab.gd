extends Node3D
const Stream=preload("stream.gd")
var tiles:=Stream.new()
var lighting:=preload("res://scripts/lighting_env.gd").new()
var space_budget:=preload("res://scripts/space_render_budget.gd").new()
var player:=CharacterBody3D.new()
var camera:=Camera3D.new()
var ocean:=MeshInstance3D.new()
var label:=Label.new()
var underwater:Environment
var coast:=false
var water_weight:=0.0

func _substrate(rock:bool)->ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/reef_substrate.gdshader")
	var prefix:="res://assets/reef/reef-"+("stone" if rock else "sand")
	mat.set_shader_parameter("substrate",load(prefix+"-color.webp"))
	mat.set_shader_parameter("relief",load(prefix+"-relief.webp"))
	mat.set_shader_parameter("focus_atlas",preload("res://assets/reef/wave-focus.webp"))
	mat.set_shader_parameter("waterline",9.)
	mat.set_shader_parameter("stone",rock)
	mat.set_shader_parameter("sun_direction",lighting.sun_light.global_basis.z)
	return mat

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	coast=args.has("--coast")
	add_child(lighting)
	lighting.setup()
	lighting.set_quality_tier("medium")
	lighting.set_upsampling_enabled(not args.has("--native"))
	lighting.set_weather("day")
	add_child(space_budget)
	space_budget.set_active(true)
	underwater=lighting.env_res.duplicate()
	add_child(tiles)
	# Isolated QA only. One real missing sector on the westward swim.
	if OS.is_debug_build() and args.has("--g19-fail-west"):
		tiles.failed[Vector2i(-1,1)]=true
	tiles.sand=_substrate(false)
	tiles.ecology.setup(_substrate(true),lighting.sun_light.global_basis.z)
	if coast:
		tiles.survey.coast_grid=FileAccess.get_file_as_bytes("res://experiments/g19/t01-ground.bin").to_float32_array()
	add_child(player)
	var shape:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.28
	capsule.height=1.45
	shape.shape=capsule
	player.add_child(shape)
	player.add_child(camera)
	camera.position.y=.55
	camera.current=true
	player.position=Vector3(0,16,72) if coast else Vector3(.8,7.1,38)
	if args.has("--offshore"):player.position=Vector3(-190,-12,-159)
	camera.rotation.x=-.18
	_make_water()
	add_child(label)
	label.position=Vector2(20,18)
	label.add_theme_constant_override("outline_size",5)
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _make_water()->void:
	var plane:=PlaneMesh.new()
	plane.size=Vector2(2048,2048)
	plane.subdivide_width=255
	plane.subdivide_depth=255
	ocean.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://shaders/coastal_ocean.gdshader")
	mat.set_shader_parameter("ripples",preload("res://assets/textures/wind-waves.png"))
	mat.set_shader_parameter("waterline_y",9.)
	# Local depth survey for the native coastal shader; bathymetry uses world X,-Z.
	var row:=PackedFloat32Array()
	for j in 89:
		for i in 89:row.append(tiles.survey.vertex(i-44,116-j))
	mat.set_shader_parameter("heights",ImageTexture.create_from_image(Image.create_from_data(89,89,false,Image.FORMAT_RF,row.to_byte_array())))
	mat.set_shader_parameter("survey",Vector4(-44,-116,44,-28))
	ocean.material_override=mat
	ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ocean)
	lighting.register_ocean_material(mat)

func _unhandled_input(e:InputEvent)->void:
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-e.relative.x*.002)
		camera.rotation.x=clampf(camera.rotation.x-e.relative.y*.002,-1.48,1.48)
	if e is InputEventKey and e.pressed and e.keycode==KEY_ESCAPE:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if e is InputEventMouseButton and e.pressed:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _process(delta:float)->void:
	tiles.follow(player.position)
	ocean.position=Vector3(roundf(player.position.x/8)*8,9,roundf(player.position.z/8)*8)
	var depth:=9-camera.global_position.y
	water_weight=lerpf(water_weight,smoothstep(.02,.37,depth),1-exp(-9*delta))
	camera.environment=underwater if water_weight>=.005 else null
	if camera.environment:
		var column:=1-exp(-maxf(0,depth)*.082)
		underwater.fog_light_color=lighting.env_res.fog_light_color.lerp(Color(.052,.23,.26).lerp(Color(.026,.112,.145),column),water_weight)
		underwater.fog_light_energy=lerpf(lighting.env_res.fog_light_energy,.70,water_weight)
		underwater.fog_density=lerpf(lighting.env_res.fog_density,.033+column*.012,water_weight)
		underwater.fog_sky_affect=1
	label.text="海岸踏查" if coast else "浅礁潜游"
	label.text+="    WASD 移动　鼠标环顾　空格上浮　Ctrl 下潜　Shift 加速\n水深 %.1f 米　分块 %s　已生成 %d　已释放 %d"%[maxf(depth,0),str(tiles.center),tiles.loads,tiles.releases]

func _physics_process(dt:float)->void:
	var p:=player.position
	if not tiles.ready_at(p):return
	var dx:=int(Input.is_physical_key_pressed(KEY_D))-int(Input.is_physical_key_pressed(KEY_A))
	var dz:=int(Input.is_physical_key_pressed(KEY_S))-int(Input.is_physical_key_pressed(KEY_W))
	var swimming:=p.y<9.25
	var aim:=camera.global_basis if swimming else player.basis
	var wish:Vector3=(aim*Vector3(dx,0,dz)).limit_length()* (10 if Input.is_physical_key_pressed(KEY_SHIFT) else 4)
	if swimming:
		wish.y+=3*(int(Input.is_physical_key_pressed(KEY_SPACE))-int(Input.is_physical_key_pressed(KEY_CTRL)))
		if p.y>8.9 and wish.y>0:wish.y=0
	else:wish.y=player.velocity.y-12*dt
	player.velocity=wish
	var next:=p+wish*dt
	var lead:=Vector3(wish.x,0,wish.z).normalized()*.31
	if tiles.ready_at(next) and tiles.ready_at(next+lead):
		player.move_and_slide()
	else:
		player.velocity=Vector3.ZERO
