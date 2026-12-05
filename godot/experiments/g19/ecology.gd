extends RefCounted
const S=preload("survey.gd")
var profiles:Array[ArrayMesh]=[]
var grasses:Dictionary={}
var stone:Material

func setup(rock_material:Material,sun:Vector3)->void:
	stone=rock_material
	var f:=FileAccess.open("res://experiments/g19/reef-profiles.bin",FileAccess.READ)
	for _i in 4:
		var count:=f.get_32()
		var indices:=f.get_32()
		var a: Array=[]
		a.resize(Mesh.ARRAY_MAX)
		a[0]=f.get_buffer(count*12).to_vector3_array()
		a[1]=f.get_buffer(count*12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV]=f.get_buffer(count*8).to_vector2_array()
		var ix:=f.get_buffer(indices*4).to_int32_array()
		for i in range(0,indices,3):
			var tmp:=ix[i+1]
			ix[i+1]=ix[i+2]
			ix[i+2]=tmp
		a[Mesh.ARRAY_INDEX]=ix
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		mesh.surface_set_material(0,stone)
		profiles.append(mesh)
	var archived=load("res://assets/reef/reef-canyon-ecology.glb").instantiate()
	for child in archived.get_children():
		if not child is MeshInstance3D:continue
		var kind:String=child.mesh.surface_get_material(0).resource_name
		if kind not in ["kelp","seagrass"] or grasses.has(kind):continue
		var leaf:=ShaderMaterial.new()
		leaf.shader=preload("res://shaders/reef_foliage.gdshader")
		leaf.set_shader_parameter("focus_atlas",preload("res://assets/reef/wave-focus.webp"))
		leaf.set_shader_parameter("tissue",preload("res://assets/reef/living-tissue-atlas.jpg"))
		leaf.set_shader_parameter("blade_height",child.mesh.get_aabb().size.y)
		leaf.set_shader_parameter("broad_frond",kind=="kelp")
		leaf.set_shader_parameter("waterline",9.)
		leaf.set_shader_parameter("sun_direction",sun)
		grasses[kind]=[child.mesh,leaf]
	archived.free()

func populate(id:Vector2i,parent:Node3D,survey)->void:
	var site:=S.oasis(id.x,id.y)
	if not site.is_empty() and survey.height(site.x,site.z)<6:
		_outcrop(site,parent,survey)
	var transforms:Dictionary={}
	for p in S.plants(id.x,id.y):
		if not grasses.has(p.kind):continue
		var y:float=survey.height(p.x,p.z)
		if y>=7.5:continue
		var mesh:Mesh=grasses[p.kind][0]
		var scale:=Vector3(p.scale,minf(p.scale,(8.6-y)/maxf(mesh.get_aabb().size.y,.1)),p.scale)
		var tr:=Transform3D(Basis(Vector3.UP,p.turn).scaled_local(scale),Vector3(p.x,y-.04,p.z))
		if not transforms.has(p.kind):transforms[p.kind]=[]
		transforms[p.kind].append(tr)
	for kind in transforms:
		var multi:=MultiMesh.new()
		multi.transform_format=MultiMesh.TRANSFORM_3D
		multi.mesh=grasses[kind][0]
		multi.instance_count=transforms[kind].size()
		for i in multi.instance_count:multi.set_instance_transform(i,transforms[kind][i])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=multi
		node.material_override=grasses[kind][1]
		parent.add_child(node)

func _outcrop(site:Dictionary,parent:Node3D,survey)->void:
	var sample:=func(i:int,salt:int)->float:return S.noise(site.tx*89+i*19+salt,site.tz*47-i*31-salt)
	var count:=int({"outcrop":1,"split":4}.get(site.layout,3))+floori(sample.call(0,51)*3)
	var spread:float=2.9 if site.layout=="outcrop" else 4.1+sample.call(1,29)*2.4
	var bend:float=(sample.call(1,62)-.5)*3.2
	var seed:=floori(sample.call(0,241)*8192)
	for i in count:
		var t:=float(i)/maxi(count-1,1)
		var u:float=(t-.5)*2*spread+(sample.call(i,79)-.5)*1.15
		var v:float=bend*sin(t*PI)+(sample.call(i,39)-.5)*2.3
		if site.layout=="split":v=4.2 if i%2 else -4.2
		if site.layout=="spur":v=t*t*3.5
		var p:=Vector2(u,v).rotated(site.turn)+Vector2(site.x,site.z)
		var bulk:float=1 if i==0 or i==count/2 else .45+.45*sample.call(i,54)
		var size:=Vector3(2.5+1.7*sample.call(i,78),1.5+2.1*sample.call(i,88),1.65+1.25*sample.call(i,101))*bulk
		var rock:=MeshInstance3D.new()
		rock.mesh=profiles[(seed+i)%profiles.size()]
		rock.transform=Transform3D(Basis(Vector3.UP,(sample.call(i,16)-.5)*.8-site.turn).scaled_local(size),Vector3(p.x,survey.height(p.x,p.y)+size.y*.27,p.y))
		parent.add_child(rock)
		# Bake nonuniform scale into collision vertices, keeping the body unscaled.
		var faces:=rock.mesh.get_faces()
		for k in faces.size():faces[k]=rock.transform*faces[k]
		var shape:=ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		var body:=StaticBody3D.new()
		var cs:=CollisionShape3D.new()
		cs.shape=shape
		body.add_child(cs)
		parent.add_child(body)
