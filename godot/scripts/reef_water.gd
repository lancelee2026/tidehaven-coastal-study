extends Node3D
## Converts the recovered, static Reef Canyon sector into one coastal water zone.
## The historical shelf retains its own mesh, UVs and physical sea-floor triangles.

const ROOT := "res://assets/reef/"
const SURVEY := ROOT + "reef-canyon-waters.json"
const BED_SHADER = preload("res://shaders/reef_substrate.gdshader")

static var collision_meshes: Dictionary = {}
static var _packs: Array[PackedScene] = []

var survey: Dictionary = {}
var terrain: Node3D
var ecology: Node3D
var specimens: Node3D
var materials: Array[ShaderMaterial] = []
var fish: Array[MeshInstance3D] = []
var fish_origins: Array[Vector3] = []
var water_blend: float = 0.0
var underwater_env: Environment
var _weather := ""
var _fog_weather := ""
var _time := 0.0

func setup() -> bool:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SURVEY))
	if not parsed is Dictionary or parsed.get("version") != 1:
		return false
	survey = parsed
	if _packs.is_empty():
		var candidates: Array[PackedScene] = []
		for filename in ["reef-canyon-terrain.glb", "reef-canyon-ecology.glb", "reef-canyon-specimens.glb"]:
			var scene := ResourceLoader.load(ROOT + filename) as PackedScene
			if scene == null:
				survey.clear()
				return false
			candidates.append(scene)
		_packs = candidates
	terrain = _packs[0].instantiate()
	ecology = _packs[1].instantiate()
	specimens = _packs[2].instantiate()
	add_child(terrain)
	add_child(ecology)
	var material_by_name: Dictionary = {}
	var legacy := OS.is_debug_build() and OS.get_cmdline_user_args().has("--reef-legacy-materials")
	var sand_relief := load(ROOT + "reef-sand-relief.webp") as Texture2D
	var stone_relief := load(ROOT + "reef-stone-relief.webp") as Texture2D
	var caustic := load(ROOT + "caustics.png") as Texture2D
	for child in terrain.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node == null or mesh_node.mesh == null:
			continue
		var base := mesh_node.mesh.surface_get_material(0) as StandardMaterial3D
		if not material_by_name.has(base.resource_name):
			var mat := ShaderMaterial.new()
			mat.shader = BED_SHADER
			mat.set_shader_parameter("substrate", base.albedo_texture)
			var is_stone := base.resource_name == "ReefStone"
			mat.set_shader_parameter("relief", stone_relief if is_stone else sand_relief)
			mat.set_shader_parameter("stone", is_stone)
			mat.set_shader_parameter("material_tint", Vector3(base.albedo_color.r,base.albedo_color.g,base.albedo_color.b))
			mat.set_shader_parameter("recovered_optics", not legacy)
			mat.set_shader_parameter("caustics", caustic)
			mat.set_shader_parameter("waterline", waterline())
			materials.append(mat)
			material_by_name[base.resource_name] = mat
		mesh_node.material_override = material_by_name[base.resource_name]
		mesh_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		var key := str(mesh_node.name)
		if not collision_meshes.has(key):
			collision_meshes[key] = mesh_node.mesh.create_trimesh_shape()
		var body := StaticBody3D.new()
		body.collision_layer = 3
		body.collision_mask = 0
		body.set_meta("surface_type", "terrain")
		var shape := CollisionShape3D.new()
		shape.shape = collision_meshes[key]
		body.add_child(shape)
		mesh_node.add_child(body)
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for child in ecology.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node == null:
			continue
		mesh_node.visibility_range_end = 42.0
		mesh_node.visibility_range_end_margin = 6.0
		mesh_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh_node.name.begins_with("School_"):
			fish.append(mesh_node)
			fish_origins.append(mesh_node.position)
	terrain.hide()
	ecology.hide()
	print("G07 Reef Canyon mounted: %s bank, bed and ecology nodes" % (terrain.get_child_count() + ecology.get_child_count()))
	return true

func _exit_tree() -> void:
	if is_instance_valid(specimens):
		specimens.free()

func waterline() -> float:
	return float(survey.get("waterline", 0.034))

func safe_shore() -> Vector3:
	return vector(survey["safeShore"])

func vector(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func contains(pos: Vector3) -> bool:
	var b: Array = survey["swimBounds"]
	return pos.x >= float(b[0]) and pos.x <= float(b[2]) and pos.z >= float(b[1]) and pos.z <= float(b[3])

func recovery_current(pos: Vector3) -> Vector3:
	var b: Array = survey["swimBounds"]
	var nearest := Vector3(clampf(pos.x, float(b[0]) + 2.0, float(b[2]) - 2.0), pos.y,
		clampf(pos.z, float(b[1]) + 2.0, float(b[3]) - 2.0))
	return ((nearest - pos) * 2.0).limit_length(4.4)

func sample_bottom(pos: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, waterline() + 0.2, pos.z),
		Vector3(pos.x, -39.0, pos.z), 1)
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	return -44.0 if hit.is_empty() else float(hit["position"].y)

func spawn_mesh(spec: Dictionary) -> Node3D:
	var found := specimens.find_child(str(spec["mesh"]), true, false) as MeshInstance3D
	if found == null:
		return null
	var node := Node3D.new()
	var scan := found.duplicate() as MeshInstance3D
	scan.scale = Vector3.ONE * float(spec["scale"])
	scan.rotation.y = float(spec["yaw"])
	scan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(scan)
	return node

func update_view(delta: float, camera: Camera3D, lighting) -> void:
	var weather: String = lighting.current_weather
	var active: bool = contains(camera.global_position)
	terrain.visible = active and (camera.global_position.x > float(survey["seamX"]) - 5.0 or camera.global_position.y < waterline() - 0.15)
	ecology.visible = terrain.visible and camera.global_position.y < waterline() + 0.16
	var depth: float = waterline() - camera.global_position.y
	var desired := smoothstep(0.02, 0.37, depth) if active else 0.0
	water_blend = lerpf(water_blend, desired, 1.0 - exp(-delta * 9.0))
	if water_blend < 0.005:
		if camera.environment == underwater_env:
			camera.environment = null
		water_blend = 0.0
	else:
		if underwater_env == null or _fog_weather != weather:
			underwater_env = lighting.env_res.duplicate() as Environment
			underwater_env.fog_enabled = true
			_fog_weather = weather
		if camera.environment != underwater_env:
			camera.environment = underwater_env
		var clear := weather == "day"
		var night := weather == "night"
		var scatter := Color(0.065, 0.31, 0.38) if clear else (Color(0.012, 0.041, 0.065) if night else Color(0.064, 0.19, 0.24))
		underwater_env.fog_light_color = lighting.env_res.fog_light_color.lerp(scatter, water_blend)
		underwater_env.fog_light_energy = lerpf(lighting.env_res.fog_light_energy, 0.82, water_blend)
		underwater_env.fog_density = lerpf(lighting.env_res.fog_density,
			(0.075 if clear else 0.112) + clampf(depth, 0.0, 23.0) * 0.0018, water_blend)
		underwater_env.fog_sky_affect = 1.0
	if _weather != weather:
		_weather = weather
		var solar := 1.0 if weather == "day" else (0.18 if weather == "overcast" else 0.0)
		var toward_sun: Vector3 = lighting.sun_light.global_basis.z
		for mat in materials:
			mat.set_shader_parameter("solar_weight", solar)
			mat.set_shader_parameter("sun_direction", toward_sun)
	if active and camera.global_position.distance_squared_to(Vector3(40, 0, 10)) < 48.0 * 48.0:
		_time += delta
		for i in range(fish.size()):
			var phase := _time * 0.52 + i * 0.092
			fish[i].position = fish_origins[i] + Vector3(sin(phase) * 2.8, sin(phase * 1.6) * 0.22, cos(phase) * 1.7)
			fish[i].rotation.y = atan2(sin(phase) * 1.7, cos(phase) * 2.8) + PI * 0.5
