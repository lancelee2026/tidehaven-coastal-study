extends Node3D
const Survey=preload("survey.gd")
const Ecology=preload("ecology.gd")
# 256 m minimum bed radius vs the historic underwater camera's 240 m far plane.
# All tile edges retain the one metre grid; no LOD seam or view-dependent masking.
const RADIUS:=8
var survey:=Survey.new()
var ecology:=Ecology.new()
var sand:Material
var active:Dictionary={}
var ready_tiles:Dictionary={}
var failed:Dictionary={}
var pending:Array[Vector2i]=[]
var center:=Vector2i(999999,999999)
var loads:=0
var releases:=0
var last_commit_us:=0
var last_generate_us:=0
var job:=-1
var building:Vector2i
var result:Array
var job_usec:=0

static func cell(p:Vector3)->Vector2i:return Vector2i(floori(p.x/32),floori(p.z/32))

func distance_to_center(id:Vector2i)->int:
	var d:Vector2i=(id-center).abs()
	return maxi(d.x,d.y)

func _schedule(id:Vector2i)->void:
	center=id
	for k:Vector2i in active.keys():
		var d:=distance_to_center(k)
		if d>RADIUS+1:
			active[k].queue_free()
			active.erase(k)
			ready_tiles.erase(k)
			releases+=1
		else:_detail(k)
	pending.clear()
	for z in range(-RADIUS,RADIUS+1):
		for x in range(-RADIUS,RADIUS+1):
			var k:=center+Vector2i(x,z)
			if not active.has(k) and not failed.has(k) and (job<0 or k!=building):pending.append(k)
	pending.sort_custom(func(a:Vector2i,b:Vector2i):return a.distance_squared_to(center)<b.distance_squared_to(center))

func _build(id:Vector2i)->void:
	var t:=Time.get_ticks_usec()
	result=survey.arrays_at(id)
	job_usec=Time.get_ticks_usec()-t

func follow(p:Vector3)->void:
	if cell(p)!=center:_schedule(cell(p))
	if job>=0:
		if not WorkerThreadPool.is_task_completed(job):return
		WorkerThreadPool.wait_for_task_completion(job)
		job=-1
		last_generate_us=job_usec
		if distance_to_center(building)<=RADIUS+1 and not failed.has(building):
			var t:=Time.get_ticks_usec()
			var mesh:=ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,result)
			var node:=MeshInstance3D.new()
			node.mesh=mesh
			node.material_override=sand
			node.name="bed_%d_%d"%[building.x,building.y]
			add_child(node)
			active[building]=node
			loads+=1
			_detail(building)
			last_commit_us=Time.get_ticks_usec()-t
		result=[]
	if not pending.is_empty():
		building=pending.pop_front()
		job=WorkerThreadPool.add_task(_build.bind(building))

func _detail(id:Vector2i)->void:
	var node:MeshInstance3D=active[id]
	var detail:=node.get_node_or_null("Near")
	if distance_to_center(id)<=2 and detail==null:
		detail=Node3D.new()
		detail.name="Near"
		node.add_child(detail)
		var body:=StaticBody3D.new()
		body.set_meta("tile",id)
		var shape:=CollisionShape3D.new()
		shape.shape=node.mesh.create_trimesh_shape()
		body.add_child(shape)
		detail.add_child(body)
		ecology.populate(id,detail,survey)
		ready_tiles[id]=Engine.get_physics_frames()+2
	elif distance_to_center(id)>3 and detail!=null:
		node.remove_child(detail)
		detail.queue_free()
		ready_tiles.erase(id)

func ready_at(p:Vector3)->bool:
	var k:=cell(p)
	return ready_tiles.has(k) and Engine.get_physics_frames()>=int(ready_tiles[k]) and not failed.has(k)

func _exit_tree()->void:
	if job>=0:WorkerThreadPool.wait_for_task_completion(job)
