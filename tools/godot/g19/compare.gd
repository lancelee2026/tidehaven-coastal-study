extends SceneTree
const S=preload("res://experiments/g19/survey.gd")
var error:=0.0
var failed:=0
func compare(a,b)->void:
	if a is Array and b is Array and a.size()==b.size():
		for i in a.size():compare(a[i],b[i])
	elif a is Dictionary and b is Dictionary and a.size()==b.size():
		for k in a:compare(a[k],b.get(k))
	elif typeof(a) in [TYPE_INT,TYPE_FLOAT] and typeof(b) in [TYPE_INT,TYPE_FLOAT]:
		error=maxf(error,absf(a-b))
	elif a!=b:failed+=1

func _initialize()->void:
	var s=S.new()
	var ref=JSON.parse_string(FileAccess.get_file_as_string("res://experiments/g19/reference.json"))
	for p in ref.points:
		if S.hash32(int(p[0]),int(p[1]))!=int(p[2]):failed+=1
		compare([S.field(p[0],p[1]),S.bed_vertex(p[0],p[1]),s.height(p[0],p[1])],p.slice(3))
	for t in ref.tiles:
		compare(S.oasis(t.x,t.z),t.oasis)
		compare(S.plants(t.x,t.z),t.plants)
		var a=s.arrays_at(Vector2i(t.x,t.z))
		for v in t.vertices:
			var p:Vector3=a[0][int(v[0])]
			var n:Vector3=a[1][int(v[0])]
			var uv:Vector2=a[Mesh.ARRAY_TEX_UV][int(v[0])]
			compare([p.x,p.y,p.z,n.x,n.y,n.z,uv.x,uv.y],v.slice(1))
	var left=s.arrays_at(Vector2i(-1,-1))
	var right=s.arrays_at(Vector2i(0,-1))
	for row in 33:
		for attribute in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV]:
			if left[attribute][row*33+32]!=right[attribute][row*33]:failed+=1
	s.coast_grid=FileAccess.get_file_as_bytes("res://experiments/g19/t01-ground.bin").to_float32_array()
	compare(s.height(0,72),15.)
	for k in 181:
		for edge in [Vector2i(k-90,-20),Vector2i(k-90,160),Vector2i(-90,k-20),Vector2i(90,k-20)]:
			compare(s.vertex(edge.x,edge.y),S.bed_vertex(edge.x,edge.y))
	print(JSON.stringify({"points":ref.points.size(),"tiles":ref.tiles.size(),"max_error":error,"mismatch":failed}))
	quit(int(failed>0 or error>0.0001))
