extends Node3D
## Converts the recovered, static Reef Canyon sector into one coastal water zone.
## The historical shelf retains its own mesh, UVs and physical sea-floor triangles.

const ROOT := "res://assets/reef/"
const SURVEY := ROOT + "reef-canyon-waters.json"
const BED_SHADER = preload("res://shaders/reef_substrate.gdshader")
const FOLIAGE_SHADER = preload("res://shaders/reef_foliage.gdshader")
const FOCUS_ATLAS_PATH := ROOT + "wave-focus.webp"
const TISSUE_PATH := ROOT + "living-tissue-atlas.jpg"
const MarineLife := preload("res://scripts/reef_life.gd")

static var collision_meshes: Dictionary = {}
static var _packs: Array[PackedScene] = []

var coast = preload("res://scripts/coast_sectors.gd").new()
var survey: Dictionary = {}
var terrain: Node3D
var ecology: Node3D
var specimens: Node3D
var materials: Array[ShaderMaterial] = []
var shadow_casters: Array[MeshInstance3D] = []
var _casting_shadows := false
var marine_life: Node3D
var water_blend: float = 0.0
var underwater_env: Environment
var _weather := ""
var _fog_weather := ""

func setup() -> bool:
	add_child(coast)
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
	var focus_atlas := load(FOCUS_ATLAS_PATH) as Texture2D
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
			mat.set_shader_parameter("focus_atlas", focus_atlas)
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
		if key.begins_with("ReefBank_"):
			shadow_casters.append(mesh_node)

	var foliage_materials: Dictionary = {}
	for child in ecology.get_children():
		var mesh_node := child as MeshInstance3D
		if mesh_node == null:
			continue
		mesh_node.visibility_range_end = 42.0
		mesh_node.visibility_range_end_margin = 6.0
		mesh_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface := mesh_node.mesh.surface_get_material(0) as StandardMaterial3D
		var profile := str(surface.resource_name) if surface != null else ""
		if profile in ["kelp", "seagrass"]:
			if not foliage_materials.has(profile):
				var leaf := ShaderMaterial.new()
				leaf.shader = FOLIAGE_SHADER
				leaf.set_shader_parameter("focus_atlas", focus_atlas)
				leaf.set_shader_parameter("tissue", load(TISSUE_PATH))
				leaf.set_shader_parameter("waterline", waterline())
				leaf.set_shader_parameter("blade_height", mesh_node.get_aabb().size.y)
				leaf.set_shader_parameter("broad_frond", profile == "kelp")
				foliage_materials[profile] = leaf
				materials.append(leaf)
			mesh_node.material_override = foliage_materials[profile]
			# Historical placements preserve the surveyed bed height. Vary
			# each tuft from the root without creating unique materials.
			var seed_position := mesh_node.position
			var variation := fposmod(sin(seed_position.x * 13.17 + seed_position.z * 37.31) * 43758.54, 1.0)
			mesh_node.scale.y *= lerpf(0.68, 1.26, variation)
			mesh_node.rotation.y += variation * TAU
			mesh_node.position.y -= 0.025
			mesh_node.extra_cull_margin = 0.30
			mesh_node.visibility_range_end = 36.0 if profile == "kelp" else 25.0
		if mesh_node.name.begins_with("School_"):
			mesh_node.hide()
	coast.setup(material_by_name, ecology, waterline())
	_restore_conch()
	marine_life = MarineLife.new()
	ecology.add_child(marine_life)
	marine_life.setup(self)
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
	if coast.bounds.has_point(Vector2(pos.x,pos.z)):
		return true
	return pos.x >= float(b[0]) and pos.x <= float(b[2]) and pos.z >= float(b[1]) and pos.z <= float(b[3])

func recovery_current(pos: Vector3) -> Vector3:
	var b: Array = survey["swimBounds"]
	var nearest := Vector3(clampf(pos.x, float(b[0]) + 2.0, float(b[2]) - 2.0), pos.y,
		clampf(pos.z, float(b[1]) + 2.0, float(b[3]) - 2.0))
	var inset: Rect2 = coast.bounds.grow(-2.0)
	var alternate := Vector2(pos.x,pos.z).clamp(inset.position,inset.end)
	var extension := Vector3(alternate.x,pos.y,alternate.y)
	if extension.distance_squared_to(pos) < nearest.distance_squared_to(pos):
		nearest = extension
	return ((nearest - pos) * 2.0).limit_length(4.4)

func sample_bottom(pos: Vector3, space: PhysicsDirectSpaceState3D) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(pos.x, waterline() + 0.2, pos.z),
		Vector3(pos.x, -39.0, pos.z), 1)
	q.hit_back_faces = true
	var hit := space.intersect_ray(q)
	return -44.0 if hit.is_empty() else float(hit["position"].y)

# G07 inverted V, whereas the archived color and tangent normal both use flipY=false.
func _restore_conch() -> void:
	var scan := specimens.find_child("conch",true,false) as MeshInstance3D
	var mat := scan.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	mat.normal_enabled = true
	mat.normal_texture = preload("res://assets/reef/conch-normal.jpg")
	mat.normal_scale = 0.65
	mat.roughness = 0.72
	var arrays := scan.mesh.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in uv.size():
		uv[i].y = 1.0 - uv[i].y
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = null
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.generate_tangents()
	scan.mesh = tool.commit()
	scan.material_override = mat

# The streamed southern terrain replaces the apron east of a source grid
# column. Both meshes share that rim, including the original Z breakpoints.
func join_apron(node: MeshInstance3D) -> void:
	var result := ArrayMesh.new()
	var frame := global_transform.affine_inverse() * node.global_transform
	var inv := frame.affine_inverse()
	for si in node.mesh.get_surface_count():
		var arrays := node.mesh.surface_get_arrays(si)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var omit := PackedByteArray()
		omit.resize(vertices.size())
		for i in vertices.size():
			var v := frame * vertices[i]
			if v.z >= 38.0 - 0.001:
				omit[i] = 2 if v.x > coast.apron_west + 0.001 else (1 if v.x >= coast.apron_west - 0.001 else 0)
				continue
			# Keep the G16 northern taper outside the extension.
			var slope := smoothstep(float(survey.seamX)-3.0,34.0,v.x)
			if v.y < waterline() and slope>0.0:
				v.y = lerpf(v.y,-36.0,slope)
				vertices[i] = inv*v
		var kept := PackedInt32Array()
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var b := indices[i+1]
			var c := indices[i+2]
			if mini(omit[a],mini(omit[b],omit[c])) >= 1:
				continue
			kept.append(a)
			kept.append(b)
			kept.append(c)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_INDEX] = kept
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(si,node.get_active_material(si))
	node.mesh = result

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
	if spec.has("species"):
		marine_life.rig_bivalve(node, scan, spec.species)
	return node

func update_view(delta: float, camera: Camera3D, lighting) -> void:
	coast.follow(camera.global_position)
	coast.visible = contains(camera.global_position)
	var weather: String = lighting.current_weather
	var active: bool = contains(camera.global_position)
	terrain.visible = active and (camera.global_position.x > float(survey["seamX"]) - 5.0 or camera.global_position.y < waterline() - 0.15)
	ecology.visible = terrain.visible and camera.global_position.y < waterline() + 0.16
	var depth: float = waterline() - camera.global_position.y
	var desired := smoothstep(0.02, 0.37, depth) if active else 0.0
	water_blend = lerpf(water_blend, desired, 1.0 - exp(-delta * 9.0))
	var daylight_shadows := terrain.visible and water_blend > 0.4 and weather != "night"
	if _casting_shadows != daylight_shadows:
		_casting_shadows = daylight_shadows
		for bank in shadow_casters:
			bank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if daylight_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if water_blend < 0.005:
		if camera.environment == underwater_env:
			camera.environment = null
		water_blend = 0.0
	else:
		if underwater_env == null or _fog_weather != weather:
			underwater_env = lighting.env_res.duplicate() as Environment
			underwater_env.fog_enabled = true
			if weather == "night":
				underwater_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				underwater_env.ambient_light_color = Color(0.10, 0.20, 0.25)
				underwater_env.ambient_light_sky_contribution = 0.0
				underwater_env.ambient_light_energy = 0.28
			_fog_weather = weather
		if camera.environment != underwater_env:
			camera.environment = underwater_env
		var clear := weather == "day"
		var night := weather == "night"
		var column := 1.0 - exp(-maxf(depth, 0.0) * 0.082)
		var scatter := Color(0.052, 0.23, 0.26).lerp(Color(0.026, 0.112, 0.145), column)
		if night:
			scatter = Color(0.022, 0.060, 0.079)
		elif not clear:
			scatter = Color(0.036, 0.143, 0.176).lerp(scatter, column * 0.52)
		var density := (0.033 if clear else (0.058 if night else 0.047)) + column * 0.012
		underwater_env.fog_light_color = lighting.env_res.fog_light_color.lerp(scatter, water_blend)
		underwater_env.fog_light_energy = lerpf(lighting.env_res.fog_light_energy, 0.46 if night else 0.70, water_blend)
		underwater_env.fog_density = lerpf(lighting.env_res.fog_density, density, water_blend)
		underwater_env.fog_sky_affect = 1.0
	if _weather != weather:
		_weather = weather
		var solar := 1.0 if weather == "day" else (0.18 if weather == "overcast" else 0.0)
		var toward_sun: Vector3 = lighting.sun_light.global_basis.z
		coast.update_sun(solar,toward_sun)
		for mat in materials:
			mat.set_shader_parameter("solar_weight", solar)
			mat.set_shader_parameter("sun_direction", toward_sun)
