extends Node3D
## Finite survey. Only PackedScene decoding runs off-thread. Never cache freed sectors.
signal sector_mounted(id: String, node: Node3D)
signal sector_removing(id: String)

const SCANNED_SHADER = preload("res://shaders/reef_scanned_surface.gdshader")
const ROOT := "res://assets/reef/coast/"
const LOAD_M := 46.0
const KEEP_M := 56.0
var bounds: Rect2
var apron_west := 0.0
var _solar := 1.0
var _sun := Vector3(0.49,0.59,0.63)
var _waterline := 0.034
var cells: Dictionary = {}
var active: Dictionary = {}
var pending := ""
var failed: Dictionary = {}
var loads := 0
var releases := 0
var waits := 0
var _materials: Dictionary
var _shore: Dictionary = {}
var _plants: Dictionary = {}
var _last := Vector2.INF
var _queue: Array[String] = []

func setup(materials: Dictionary, ecology: Node3D, line: float) -> void:
	_materials = materials
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/reef/coast.json"))
	_waterline = line
	apron_west = float(data.apronWest)
	var b: Array = data.swim
	bounds = Rect2(b[0],b[1],b[2]-b[0],b[3]-b[1])
	for cell in data.chunks:
		var r: Array = cell.rect
		cell.rect = Rect2(r[0],r[1],r[2],r[3])
		cells[cell.id] = cell
		# The visible coastline outlives the local physics/plant sectors.
		# Retain only a reference to the imported bed mesh, never a second draw.
		if cell.get("shoreline",false):
			var pack := load(ROOT+str(cell.id)+".glb") as PackedScene
			if pack == null:
				continue
			var survey := pack.instantiate()
			var bed := survey.find_child("Bed",true,false) as MeshInstance3D
			if bed != null:
				var coast_mesh := MeshInstance3D.new()
				coast_mesh.mesh = bed.mesh
				coast_mesh.material_override = materials["ReefSand"]
				coast_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				coast_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				get_parent().add_child(coast_mesh)
				_shore[cell.id] = coast_mesh
			survey.free()
	for node in ecology.get_children():
		if node is MeshInstance3D and node.material_override != null:
			_plants[node.mesh.surface_get_material(0).resource_name] = node

func _distance(id: String, p: Vector2) -> float:
	var rect: Rect2 = cells[id].rect
	return p.distance_to(p.clamp(rect.position,rect.end))

func follow(pos: Vector3) -> void:
	var p := Vector2(pos.x,pos.z)
	# Neither the cottage nor a distant building needs submerged detail.
	var near_water := p.x > 19.0 and p.y > -20.0
	if _last.distance_squared_to(p) >= 1.0:
		_last = p
		_queue.clear()
		for id in active.keys():
			if p.x < 14.0 or _distance(id,p)>KEEP_M:
				sector_removing.emit(id)
				active[id].node.queue_free()
				active.erase(id)
				releases += 1
		if near_water:
			for id in cells:
				if not active.has(id) and not failed.has(id) and id!=pending and _distance(id,p)<=LOAD_M:
					_queue.append(id)
			_queue.sort_custom(func(a,b): return _distance(a,p)<_distance(b,p))
	if pending != "":
		var path := ROOT+pending+".glb"
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		var pack := ResourceLoader.load_threaded_get(path) as PackedScene
		if pack == null:
			failed[pending] = true
		elif p.x>=14.0 and _distance(pending,p)<=KEEP_M:
			_mount(pending,pack)
		pending = ""
	if not _queue.is_empty():
		pending = _queue.pop_front()
		if ResourceLoader.load_threaded_request(ROOT+pending+".glb","PackedScene")!=OK:
			failed[pending] = true
			pending = ""

func _mount(id: String, pack: PackedScene) -> void:
	var node := pack.instantiate() as Node3D
	var bodies := node.find_children("*","StaticBody3D",true,false)
	var meshes := node.find_children("*","MeshInstance3D",true,false)
	if bodies.is_empty() or bodies.size()!=meshes.size():
		failed[id] = true
		node.free()
		push_error("Missing sector collision: "+id)
		return
	for body in bodies:
		body.collision_layer = 3
		body.collision_mask = 0
		body.set_meta("surface_type","terrain")
		body.set_meta("sector",id)
	var scanned: ShaderMaterial
	for mesh in meshes:
		if _shore.has(id) and str(mesh.name) == "Bed":
			# Keep the imported -col body under the sector transform.
			mesh.mesh = null
			continue
		var stone: bool = str(mesh.name).begins_with("Bank")
		var hull: bool = mesh.mesh.surface_get_material(0).resource_name == "ReefTimber"
		if hull:
			scanned = _make_scan_material()
			mesh.material_override = scanned
		else:
			mesh.material_override = _materials["ReefStone" if stone else "ReefSand"]
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if stone or hull else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for plant in cells[id].plants:
		var source: MeshInstance3D = _plants.get(plant[0])
		if source == null:
			continue
		var leaf := MeshInstance3D.new()
		leaf.mesh = source.mesh
		leaf.material_override = source.material_override
		leaf.position = Vector3(plant[1],plant[2],plant[3])
		leaf.rotation.y = plant[4]
		leaf.scale = Vector3.ONE * float(plant[5])
		leaf.gi_mode = source.gi_mode
		leaf.cast_shadow = source.cast_shadow
		leaf.visibility_range_end = source.visibility_range_end
		leaf.extra_cull_margin = 0.30
		node.add_child(leaf)
	add_child(node)
	active[id] = {"node":node,"frame":Engine.get_physics_frames(),"ready":false,"scan":scanned}
	loads += 1
	sector_mounted.emit(id,node)

func discovery_near(pos: Vector3) -> Dictionary:
	for id in active:
		var site: Dictionary = cells[id].get("discovery",{})
		if not site.is_empty():
			var at: Array = site.at
			if pos.distance_to(Vector3(at[0],at[1],at[2])) <= float(site.radius):
				return site
	return {}

func update_sun(solar: float, direction: Vector3) -> void:
	_solar = solar
	_sun = direction
	for rec in active.values():
		if rec.scan != null:
			_set_scan_light(rec.scan)

func _set_scan_light(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("solar_weight",_solar)
	mat.set_shader_parameter("sun_direction",_sun)

func _make_scan_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SCANNED_SHADER
	var root := "res://assets/reef/"
	mat.set_shader_parameter("scan_color",load(root+"wreck-color.webp"))
	mat.set_shader_parameter("detail_color",load(root+"wreck-timber-color.webp"))
	mat.set_shader_parameter("detail_relief",load(root+"wreck-timber-relief.jpg"))
	mat.set_shader_parameter("focus_atlas",_materials["ReefSand"].get_shader_parameter("focus_atlas"))
	mat.set_shader_parameter("waterline",_waterline)
	_set_scan_light(mat)
	return mat

func passage_ready(pos: Vector3, origin := Vector3.INF) -> bool:
	# Require neighboring beds too, including any outcrop extending across a border.
	if pos.z < 26.0 or pos.x < 26.0:
		return true
	var p := Vector2(pos.x,pos.z)
	for id in cells:
		if _distance(id,p)>12.0:
			continue
		if not active.has(id):
			# A failed neighbor must not trap a restored swimmer in its buffer.
			# Move away outside it; inside a failed tile only escape north on
			# the surface. Other neighbors must still pass the normal checks.
			if failed.has(id) and origin.is_finite():
				var before := _distance(id,Vector2(origin.x,origin.z))
				if before > 0.0 and _distance(id,p) >= before:
					continue
				if before == 0.0 and pos.y >= _waterline-0.55 and pos.z < origin.z:
					continue
			waits += 1
			return false
		var rec: Dictionary = active[id]
		if rec.ready:
			continue
		if Engine.get_physics_frames() <= rec.frame:
			return false
		var center: Vector2 = cells[id].rect.get_center()
		var q := PhysicsRayQueryParameters3D.create(Vector3(center.x,10,center.y),Vector3(center.x,-39,center.y),1)
		q.hit_back_faces = true
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or hit.collider.get_meta("sector","") != id:
			waits += 1
			return false
		rec.ready = true
	return true

func _exit_tree() -> void:
	if pending != "":
		ResourceLoader.load_threaded_get(ROOT+pending+".glb")
