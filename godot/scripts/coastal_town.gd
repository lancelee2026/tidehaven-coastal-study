extends Node3D
## Data-backed starter district. G07 terrain and water remain the primary world.

const LAYOUT := "res://assets/data/worlds/coastal_town_01.json"
const CJK := preload("res://assets/fonts/NotoSansSC-Regular.otf")

var data: Dictionary
var production: Dictionary = {}
var production_buildings: Dictionary = {}
const PRODUCTION_LAYOUT := "res://assets/data/worlds/coastal_town_g23.json"
const ProductionBuilding = preload("res://scripts/town_building.gd")
var records: Dictionary[String, Dictionary] = {}
var sector_resource: PackedScene
var stone: StandardMaterial3D
var track: ShaderMaterial
var verge_track: ShaderMaterial
var sample_terrain: Callable
var transit_materials: Dictionary = {}
var light_system: Node
var ocean: ShaderMaterial
var boat: Node3D
var port_group: Node3D
var port_mounts := 0
var port_releases := 0
var port_mount_ms := 0.0

static func definition() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(LAYOUT))

static func production_definition() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(PRODUCTION_LAYOUT))

static func vector(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

static func frame(spec: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(spec.get("yaw", 0.0))), vector(spec["at"]))

func setup(cottage: Dictionary, lighting: Node, terrain_height: Callable = Callable(), expanded := false) -> void:
	light_system = lighting
	sample_terrain = terrain_height
	data = definition()
	records["cottage"] = cottage
	stone = _surface("res://assets/town/coast_land_rocks_01.jpg", "res://assets/town/coast_land_rocks_01-n.jpg", 0.91)
	track = ShaderMaterial.new()
	track.shader = preload("res://shaders/coastal_track.gdshader")
	track.set_shader_parameter("gravel_map", preload("res://assets/town/rocky_trail.jpg"))
	track.set_shader_parameter("gravel_normal", preload("res://assets/town/rocky_trail-n.jpg"))
	track.set_shader_parameter("verge_map", preload("res://assets/textures/grass.jpg"))
	light_system.register_terrain_material(track)
	verge_track = track.duplicate()
	verge_track.set_shader_parameter("shoulder", true)
	light_system.register_terrain_material(verge_track)
	ResourceLoader.load_threaded_request(data["coastPack"], "PackedScene")
	for road in data["roads"]:
		_build_road(road)
	for base in data["foundations"]:
		_build_foundation(base)
	if expanded:
		production = production_definition()
		for route in production["roads"]:
			var road: Dictionary = route.duplicate()
			road["raiseRestoredGroundPose"] = true
			_build_road(road)
			data["roads"].append(road)

func mount_production_buildings() -> void:
	if production.is_empty():
		return
	var kit := ProductionBuilding.new(self)
	for spec in production["buildings"]:
		var record := kit.mount(spec)
		production_buildings[spec.id] = record
		if spec.get("interior", false):
			records[spec.id] = record
			data["buildings"].append({"instanceId":spec.id, "role":"public"})
			var entry := vector(spec.entry)
			var landing: Vector3 = record.node.to_global(Vector3(0, 0.018, float(spec.size[1])/2 - 0.14))
			var front: Vector3 = record.node.to_global(Vector3(0, 0.018, float(spec.size[1])/2 + 0.39))
			_build_road({"id":spec.id + "_entry", "halfWidth":0.70, "terrainShoulders":true,
				"points":[[entry.x, entry.y, entry.z], [front.x, front.y, front.z], [landing.x, landing.y, landing.z]]})

func mount_verge(cottage: Node3D, ground_height: Callable) -> void:
	var prototype := cottage.find_child("A8_MM_grass-mat", true, false) as MultiMeshInstance3D
	if prototype == null:
		return
	var placement := RandomNumberGenerator.new()
	placement.seed = 91265
	var transforms: Array[Transform3D] = []
	for patch in data.get("vergePatches", []):
		var center := vector(patch["center"])
		for i in int(patch["count"]):
			var offset := Vector2.from_angle(placement.randf_range(0.0, TAU)) * sqrt(placement.randf())
			var x := center.x + offset.x * float(patch["spread"][0])
			var z := center.z + offset.y * float(patch["spread"][1])
			var height := float(ground_height.call(x,z))
			if height > 0.50:
				var scale := placement.randf_range(0.70, 1.65)
				var basis := Basis(Vector3.UP, placement.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
				transforms.append(Transform3D(basis, Vector3(x, height-0.018, z)))
	var grass := MultiMesh.new()
	grass.transform_format = MultiMesh.TRANSFORM_3D
	grass.mesh = prototype.multimesh.mesh
	grass.instance_count = transforms.size()
	for index in transforms.size():
		grass.set_instance_transform(index, transforms[index])
	var verge := MultiMeshInstance3D.new()
	verge.name = "CoastalVergeGrass"
	verge.multimesh = grass
	verge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	verge.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(verge)

func update_transit(camera_pos: Vector3) -> void:
	var sector: Dictionary = data["transitSector"]
	var relative := camera_pos - vector(sector["center"])
	var distance := Vector2(relative.x,relative.z).length()
	if port_group != null:
		if distance >= float(sector["releaseRadius"]):
			for transit in data["transit"]:
				if boat == null or transit["instanceId"] != boat.ID:
					records.erase(transit["instanceId"])
			remove_child(port_group)
			port_group.queue_free()
			port_group = null
			port_releases += 1
			if ocean != null and boat == null:
				ocean.set_shader_parameter("dry_hull", Vector4.ZERO)
		return
	if distance >= float(sector["activationRadius"]):
		return
	if transit_asset_ready():
		_mount_transit()

func transit_asset_ready() -> bool:
	if sector_resource == null:
		var path: String = data["coastPack"]
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			return false
		sector_resource = ResourceLoader.load_threaded_get(path) as PackedScene
	return sector_resource != null

func _mount_transit() -> void:
	var started := Time.get_ticks_usec()
	port_group = Node3D.new()
	port_group.name = "HarborSector"
	add_child(port_group)
	var pack: Node3D = sector_resource.instantiate()
	for transit in data["transit"]:
		if boat != null and transit["instanceId"] == boat.ID:
			continue
		var source := pack.find_child(transit["mesh"], true, false) as Node3D
		if source == null:
			push_error("Missing T01 transit mesh: " + str(transit["mesh"]))
			continue
		var asset := source.duplicate() as Node3D
		asset.name = transit["instanceId"]
		asset.transform = frame(transit)
		port_group.add_child(asset)
		_apply_transit_materials(asset)
		records[transit["instanceId"]] = {"node": asset, "role": transit["role"]}
		if transit.has("supportRadius"):
			_tower_base(asset, float(transit["supportRadius"]))
		elif transit.has("walkingDeck"):
			var deck: Array = transit["walkingDeck"]
			if ocean != null:
				var anchor: Vector3 = asset.global_position
				ocean.set_shader_parameter("dry_hull", Vector4(anchor.x,anchor.z,float(transit["yaw"]),1.0))
			_box_collision(asset, Vector3(deck[0], deck[1], deck[2]), Vector3(deck[3], deck[4], deck[5]), "floor")
			for lateral in [-0.82,0.82]:
				_box_collision(asset, Vector3(lateral,0.30,0),Vector3(0.16,0.58,3.45),"wall")
		elif transit.has("navigation"):
			_walkable_strip(transit["instanceId"] + "_nav", transit["navigation"], 0.89, false, port_group)
	pack.free()
	port_mounts += 1
	port_mount_ms = float(Time.get_ticks_usec()-started)/1000.0

func _apply_transit_materials(asset: Node3D) -> void:
	for mesh_node in asset.find_children("*","MeshInstance3D",true,false):
		for index in mesh_node.mesh.get_surface_count():
			var base := mesh_node.mesh.surface_get_material(index) as StandardMaterial3D
			if base == null:
				continue
			var id := base.resource_name
			if not transit_materials.has(id):
				var mat := base.duplicate() as StandardMaterial3D
				var path := "res://assets/town/"
				if id in ["limestone","redLime","darkLime"]:
					mat.albedo_texture = load(path+"plaster-c.webp")
					mat.normal_texture = load(path+"plaster-n.webp")
					mat.normal_enabled = true
					mat.normal_scale = 0.25
				elif id.begins_with("decking") or id in ["oak","sage","trim","piles","faded"]:
					mat.albedo_texture = load(path+"floor-c.webp")
					mat.normal_texture = load(path+"floor-n.webp")
					mat.normal_enabled = true
					mat.normal_scale = 0.25
					mat.uv1_scale = Vector3(0.75,0.75,1)
				elif id=="stone":
					mat.albedo_texture = load(path+"fieldstone.webp")
				elif id=="bulb":
					light_system.register_fixture_emissives([{"mat":mat,"nightEnergy":1.6}])
				transit_materials[id] = mat
			mesh_node.set_surface_override_material(index,transit_materials[id])
	light_system.set_fixtures_enabled(light_system.fixtures_enabled)

func restore_ground_pose(feet: Vector3) -> Vector3:
	# A G22 outdoor save can sit under a new foundation. Lift open-room saves
	# to the floor; relocate closed-building overlaps to an adjacent dry edge.
	if feet.y > float(data["waterline"]):
		for record in production_buildings.values():
			var lot: Node3D = record.node
			var local := lot.to_local(feet)
			var w := float(record.spec.size[0])/2
			var d := float(record.spec.size[1])/2
			if absf(local.x) > w+0.22 or absf(local.z) > d+0.22 or local.y > float(record.spec.wallHeight):
				continue
			if record.spec.get("interior", false) and absf(local.x) < w-0.38 and absf(local.z) < d-0.38:
				feet.y = maxf(feet.y,lot.global_position.y+0.065)
				break
			var candidates := [Vector3(local.x,0,d+0.60),Vector3(local.x,0,-d-0.60),Vector3(w+0.60,0,local.z),Vector3(-w-0.60,0,local.z)]
			candidates.sort_custom(func(a,b): return local.distance_squared_to(a)<local.distance_squared_to(b))
			for candidate in candidates:
				var edge := lot.to_global(candidate)
				var height: float = sample_terrain.call(edge.x,edge.z)
				if height > 0.14:
					return Vector3(edge.x,height+0.065,edge.z)
	# The remodeled road occupies space above some older dry land poses.
	# Recover only grounded saves underneath a flagged walking surface.
	if feet.y <= float(data.get("waterline", 0.034)):
		return feet
	var horizontal := Vector2(feet.x, feet.z)
	for road in data["roads"]:
		if not road.get("raiseRestoredGroundPose", false):
			continue
		var points: Array = road["points"]
		for i in range(1, points.size()):
			var first := vector(points[i-1])
			var last := vector(points[i])
			var start := Vector2(first.x, first.z)
			var along := Vector2(last.x, last.z) - start
			var fraction := (horizontal - start).dot(along) / along.length_squared()
			if fraction < 0.0 or fraction > 1.0:
				continue
			if horizontal.distance_to(start + along * fraction) > float(road["halfWidth"]):
				continue
			var height := lerpf(first.y, last.y, fraction)
			if height > feet.y + 0.025 and height - feet.y < 1.35:
				feet.y = height + 0.035
	return feet

func local_to_world(instance_id: String, point: Vector3) -> Vector3:
	return records[instance_id]["node"].to_global(point)

func world_to_local(instance_id: String, point: Vector3) -> Vector3:
	return records[instance_id]["node"].to_local(point)

func building_at(point: Vector3) -> String:
	for item in data["buildings"]:
		var instance_id: String = item["instanceId"]
		if not records.has(instance_id):
			continue
		var local := world_to_local(instance_id, point)
		var bounds: Dictionary = records[instance_id]["def"]["region"]
		var minimum := vector(bounds["min"])
		var maximum := vector(bounds["max"])
		if local.x >= minimum.x and local.x <= maximum.x and local.z >= minimum.z and local.z <= maximum.z and local.y >= minimum.y - 0.12 and local.y <= maximum.y:
			return instance_id
	return ""

func add_building_sign(instance_id: String, label: String, local: Vector3) -> void:
	var sign := Label3D.new()
	sign.name = "EntranceSign"
	sign.text = label
	sign.font = CJK
	sign.font_size = 64
	sign.pixel_size = 0.004
	sign.outline_size = 5
	sign.position = local
	records[instance_id]["node"].add_child(sign)

func _surface(color: String, normal: String, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(color)
	mat.normal_enabled = true
	mat.normal_texture = load(normal)
	mat.roughness = roughness
	return mat

func _build_foundation(spec: Dictionary) -> void:
	var at := vector(spec["at"])
	var size: Array = spec["size"]
	var height := at.y - float(spec["baseY"])
	var dims := Vector3(size[0], height, size[1])
	var center := at - Vector3.UP * height * 0.5
	var box := BoxMesh.new()
	box.size = dims
	var view := MeshInstance3D.new()
	view.mesh = box
	view.name = spec["id"]
	view.material_override = stone
	view.position = center
	add_child(view)
	_box_collision(view, Vector3.ZERO, dims, "floor")

func _tower_base(parent: Node3D, radius: float) -> void:
	var base := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius + 0.25
	mesh.height = 1.2
	base.mesh = mesh
	base.material_override = stone
	base.position.y = -0.60
	parent.add_child(base)
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 11.0
	collider.shape = shape
	collider.position.y = 4.5
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(collider)
	parent.add_child(body)

func _box_collision(parent: Node3D, at: Vector3, dims: Vector3, surface: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 3 if surface == "floor" else 1
	body.collision_mask = 0
	body.set_meta("surface_type", surface)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dims
	shape.shape = box
	body.position = at
	body.add_child(shape)
	parent.add_child(body)

func _build_road(road: Dictionary) -> void:
	_walkable_strip(road["id"], road["points"], float(road["halfWidth"]), true, null, float(road.get("retainingDepth", 1.4)), bool(road.get("terrainShoulders", false)))

func _walkable_strip(id: String, points: Array, half_width: float, render_surface: bool, parent: Node3D = null, retaining_depth := 1.4, earth_shoulders := false) -> void:
	if parent == null:
		parent = self
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cross_sections: Array = []
	for i in points.size():
		var at := vector(points[i])
		var before := vector(points[maxi(0,i-1)])
		var after := vector(points[mini(points.size()-1,i+1)])
		var direction := after - before
		var side := Vector3(-direction.z,0,direction.x).normalized() * half_width
		cross_sections.append([at-side,at+side])
	var length := 0.0
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size()):
		var a: Array = cross_sections[i-1]
		var b: Array = cross_sections[i]
		var end_length := length + vector(points[i]).distance_to(vector(points[i-1]))
		var uv := [Vector2(0,length),Vector2(0,end_length),Vector2(1,end_length),Vector2(1,length)]
		_strip_quad(top, [a[0],b[0],b[1],a[1]], uv)
		if render_surface and not earth_shoulders:
			var drop := Vector3.DOWN * retaining_depth
			_strip_quad(skirt, [a[0],a[0]+drop,b[0]+drop,b[0]], uv)
			_strip_quad(skirt, [b[1],b[1]+drop,a[1]+drop,a[1]], uv)
		length = end_length
	top.generate_normals()
	top.generate_tangents()
	var mesh := top.commit()
	if render_surface:
		var view := MeshInstance3D.new()
		view.mesh = mesh
		view.material_override = track
		view.name = id
		add_child(view)
		if earth_shoulders and sample_terrain.is_valid():
			_build_shoulders(view, cross_sections)
		elif not earth_shoulders:
			skirt.generate_normals()
			skirt.generate_tangents()
			var masonry := MeshInstance3D.new()
			masonry.mesh = skirt.commit()
			masonry.material_override = stone
			view.add_child(masonry)

	var body := StaticBody3D.new()
	body.name = id + "_collision"
	body.collision_layer = 3
	body.collision_mask = 0
	body.set_meta("surface_type", "floor")
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	parent.add_child(body)

	var nav := NavigationRegion3D.new()
	nav.name = id + "_navigation"
	var triangles := mesh.get_faces()
	var navmesh := NavigationMesh.new()
	navmesh.set_vertices(triangles)
	for i in range(0, triangles.size(), 3):
		navmesh.add_polygon(PackedInt32Array([i,i+1,i+2]))
	nav.navigation_mesh = navmesh
	parent.add_child(nav)

func _build_shoulders(parent: Node3D, sections: Array) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in range(2):
		for i in range(1, sections.size()):
			var first: Vector3 = sections[i-1][side]
			var last: Vector3 = sections[i][side]
			var side_start: Vector3 = (first - sections[i-1][1-side]).normalized()
			var side_end: Vector3 = (last - sections[i][1-side]).normalized()
			var steps := maxi(1, ceili(first.distance_to(last) / 0.72))
			for tick in steps:
				var blend_a := float(tick) / steps
				var blend_b := float(tick+1) / steps
				var inner_a := first.lerp(last, blend_a)
				var inner_b := first.lerp(last, blend_b)
				var outer_a := _shoulder_foot(inner_a, side_start.lerp(side_end, blend_a).normalized())
				var outer_b := _shoulder_foot(inner_b, side_start.lerp(side_end, blend_b).normalized())
				var uv := [Vector2(1,0),Vector2(1,1),Vector2(0,1),Vector2(0,0)]
				if side == 0:
					_strip_quad(surface, [outer_a,outer_b,inner_b,inner_a], uv)
				else:
					_strip_quad(surface, [inner_a,inner_b,outer_b,outer_a], [uv[3],uv[2],uv[1],uv[0]])
	surface.generate_normals()
	surface.generate_tangents()
	var mesh := surface.commit()
	var shoulder := MeshInstance3D.new()
	shoulder.name = "GradedVerge"
	shoulder.mesh = mesh
	shoulder.material_override = verge_track
	shoulder.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(shoulder)
	var support := StaticBody3D.new()
	support.collision_layer = 3
	support.collision_mask = 0
	support.set_meta("surface_type", "terrain")
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	support.add_child(shape)
	shoulder.add_child(support)

func _shoulder_foot(inner: Vector3, outward: Vector3) -> Vector3:
	var bed := float(sample_terrain.call(inner.x, inner.z))
	var extent := clampf(maxf(0.0, inner.y - bed) * 1.23, 0.35, 1.40)
	var toe := inner + outward * extent
	toe.y = float(sample_terrain.call(toe.x, toe.z)) - 0.028
	return toe

func _strip_quad(surface: SurfaceTool, corners: Array, uv: Array) -> void:
	for i in [0,1,2,0,2,3]:
		surface.set_uv(uv[i])
		surface.add_vertex(corners[i])
