extends RefCounted
## Authored coastal building kit. Each material is batched into one surface per building.

var town: Node3D
var palette: Dictionary
var batches: Dictionary
var detail_batches: Dictionary

func _init(district: Node3D) -> void:
	town = district
	palette = {
		"cream": _finish(Color("#e9dbc2"), "plaster"),
		"sand": _finish(Color("#c9ad8e"), "plaster"),
		"blue": _finish(Color("#749495"), "plaster"),
		"rust": _finish(Color("#c0876e"), "plaster"),
		"trim": _finish(Color("#dfd1ad"), ""),
		"green": _finish(Color("#335852"), "floor"),
		"wood": _finish(Color("#be946e"), "floor"),
		"roof": _finish(Color("#794e40"), ""),
		"slate": _finish(Color("#454e57"), ""),
		"glass": _finish(Color("#52727a"), ""),
		"awning": _finish(Color("#994b3d"), ""),
		"paper": _finish(Color("#ede1bf"), ""),
		"book": _finish(Color("#687f83"), ""),
		"stone": town.stone,
	}
	palette.glass.roughness = 0.33

func _finish(color: Color, finish: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.79
	if not finish.is_empty():
		mat.albedo_texture = load("res://assets/town/" + finish + "-c.webp")
		mat.normal_texture = load("res://assets/town/" + finish + "-n.webp")
		mat.normal_enabled = true
		mat.normal_scale = 0.32
	return mat

func mount(spec: Dictionary) -> Dictionary:
	batches = {}
	detail_batches = {}
	var shell := Node3D.new()
	shell.name = spec.id
	shell.transform = town.frame(spec)
	town.add_child(shell)
	var width := float(spec.size[0])
	var depth := float(spec.size[1])
	var height := float(spec.wallHeight)
	var rise := float(spec.rise)
	var open: bool = spec.get("interior", false)
	var low := INF
	var high := -INF
	for i in 7:
		for j in 7:
			var point := shell.to_global(Vector3(lerpf(-width/2, width/2, i/6.0), 0, lerpf(-depth/2, depth/2, j/6.0)))
			var bed: float = town.sample_terrain.call(point.x, point.z)
			low = minf(low, bed)
			high = maxf(high, bed)
	shell.position.y = high + 0.10
	var footing := shell.position.y - low + 0.20
	var plinth := Vector3(width + 0.08, footing, depth + 0.08)
	_block("stone", Vector3.DOWN * footing * 0.5, plinth)
	town._box_collision(shell, Vector3.DOWN * footing * 0.5, plinth, "floor")
	var furnishings: MeshInstance3D
	if open:
		furnishings = _room(shell, width, depth, height, spec)
		for fixture: Dictionary in spec.get("fixtures", []):
			var at: Vector3 = town.vector(fixture.at)
			_block("green", at + Vector3.UP * 0.09, Vector3(0.53, 0.14, 0.53))
			_block("paper", at + Vector3.UP * 0.017, Vector3(0.43, 0.025, 0.43))
	else:
		_block(spec.palette, Vector3.UP * height * 0.5, Vector3(width, height, depth))
		town._box_collision(shell, Vector3.UP * height * 0.5, Vector3(width, height, depth), "wall")
	_facade(spec, width, depth, height, open)
	_roof(spec.form, width, depth, height, rise, spec.palette)
	var views := _commit_views(shell, batches)
	_commit_views(shell, detail_batches, true)
	shell.set_meta("footprint_m", Vector2(width, depth))
	shell.set_meta("ground_range_m", Vector2(low, high))
	shell.set_meta("foundation_bottom_m", shell.position.y - footing)
	shell.set_meta("form", spec.form)
	var region := {"min": [-width/2, -0.05, -depth/2], "max": [width/2, height, depth/2], "sampleMin": [-width/2 + 0.25, 0.4, -depth/2 + 0.25], "sampleMax": [width/2 - 0.25, height - 0.3, depth/2 - 0.25], "rainRoofHeight": height + rise, "rainRoofEaves": 0.26}
	var record := {"node":shell, "def":{"region":region}, "static_shell":views, "spec":spec}
	if furnishings != null:
		record["furnishings"] = furnishings
		record["furnishingsMesh"] = furnishings.mesh
		furnishings.mesh = null
	return record

func _batch(key: String, detail: bool) -> SurfaceTool:
	var target := detail_batches if detail else batches
	if not target.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_material(palette[key.get_slice(":", 0)])
		target[key] = tool
	return target[key]

func _block(key: String, at: Vector3, size: Vector3, detail := false, basis := Basis.IDENTITY) -> void:
	var box := BoxMesh.new()
	box.size = size
	_batch(key, detail).append_from(box, 0, Transform3D(basis, at))

func _plate(key: String, points: Array[Vector3], outward: Vector3) -> void:
	# BoxMesh contributes an index buffer; keep authored unindexed faces separate.
	var tool := _batch(key + ":faces", false)
	var a := points[0]
	for i in range(1, points.size() - 1):
		var b := points[i]
		var c := points[i+1]
		var normal := (c-a).cross(b-a).normalized()
		if normal.dot(outward) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		for point in [a,b,c]:
			tool.set_normal(normal)
			tool.set_uv(Vector2(point.x + point.z * 0.6, point.y + point.z * 0.4))
			tool.add_vertex(point)

func _commit_views(parent: Node3D, sources: Dictionary, detail := false) -> Array:
	var combined := ArrayMesh.new()
	for key in sources:
		sources[key].commit(combined)
	var instance := MeshInstance3D.new()
	instance.name = "Joinery" if detail else "BuildingShell"
	instance.mesh = combined
	if detail:
		instance.visibility_range_end = 29.0
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return [instance]

func _roof(form: String, width: float, depth: float, eaves: float, rise: float, wall: String) -> void:
	var w := width/2 + 0.27
	var d := depth/2 + 0.29
	var roof := "slate" if form in ["hip","shed"] else "roof"
	var fl := Vector3(-w,eaves,d)
	var fr := Vector3(w,eaves,d)
	var bl := Vector3(-w,eaves,-d)
	var br := Vector3(w,eaves,-d)
	if form == "saltbox":
		var ridge_left := Vector3(-w,eaves+rise,-d*0.45)
		var ridge_right := Vector3(w,eaves+rise,-d*0.45)
		_plate(roof,[fl,fr,ridge_right,ridge_left],Vector3.UP)
		_plate(roof,[br,bl,ridge_left,ridge_right],Vector3.UP)
		_plate(wall,[bl,fl,ridge_left],Vector3.LEFT)
		_plate(wall,[fr,br,ridge_right],Vector3.RIGHT)
		_block(roof,Vector3(0,eaves-0.035,d),Vector3(2*w,0.085,0.075))
		return
	if form == "shed":
		bl.y += rise
		br.y += rise
		_plate(roof,[fl,fr,br,bl],Vector3.UP)
		_plate(wall,[bl,br,Vector3(w,eaves,-d),Vector3(-w,eaves,-d)],Vector3.FORWARD)
		_plate(wall,[fl,bl,Vector3(-w,eaves,-d)],Vector3.LEFT)
		_plate(wall,[fr,br,Vector3(w,eaves,-d)],Vector3.RIGHT)
		return
	var inset := w * 0.53 if form == "hip" else w
	var left := Vector3(-inset,eaves+rise,0)
	var right := Vector3(inset,eaves+rise,0)
	_plate(roof,[fl,fr,right,left],Vector3.UP)
	_plate(roof,[br,bl,left,right],Vector3.UP)
	var edge_material := roof if form == "hip" else wall
	_plate(edge_material,[bl,fl,left],Vector3.LEFT)
	_plate(edge_material,[fr,br,right],Vector3.RIGHT)
	_block(roof,Vector3(0,eaves-0.035,d),Vector3(2*w,0.085,0.075))
	_block(roof,Vector3(0,eaves-0.035,-d),Vector3(2*w,0.085,0.075))
	if form == "cross_gable":
		var cross_w := width*0.29
		var at := d + 0.25
		var crown := eaves + rise*0.87
		var ridge := Vector3(0,crown,at)
		_plate(roof,[Vector3(-cross_w,eaves,at),ridge,Vector3(0,crown,-0.24),Vector3(-cross_w,eaves,0.20)],Vector3.UP)
		_plate(roof,[ridge,Vector3(cross_w,eaves,at),Vector3(cross_w,eaves,0.20),Vector3(0,crown,-0.24)],Vector3.UP)
		_plate(wall,[Vector3(-cross_w,eaves,at),Vector3(cross_w,eaves,at),ridge],Vector3.BACK)
	elif form == "gable":
		_block("stone",Vector3(width*0.29,eaves+rise*0.68,-0.5),Vector3(0.42,0.9,0.49))
		_block("roof",Vector3(width*0.29,eaves+rise*0.68+0.50,-0.5),Vector3(0.49,0.11,0.56))

func _window(x: float, y: float, z: float, width: float, height: float, yaw := 0.0) -> void:
	var frame := Basis(Vector3.UP,yaw)
	_block("trim",frame*Vector3(x,y,z),Vector3(width+0.16,height+0.16,0.10),true,frame)
	_block("glass",frame*Vector3(x,y,z+0.065),Vector3(width,height,0.035),true,frame)
	_block("trim",frame*Vector3(x,y,z+0.10),Vector3(0.05,height,0.04),true,frame)
	_block("trim",frame*Vector3(x,y,z+0.10),Vector3(width,0.05,0.04),true,frame)
	_block("wood",frame*Vector3(x,y-height/2-0.10,z+0.08),Vector3(width+0.26,0.10,0.23),true,frame)

func _facade(spec: Dictionary, w: float, d: float, h: float, open: bool) -> void:
	var front := d/2
	var shop: bool = spec.district in ["market", "town_market"]
	var signed: bool = shop or open or spec.district == "town_public"
	var doorway := 1.60 if spec.form == "shed" else 1.04
	if not open:
		_block("trim",Vector3(0,1.04,front+0.03),Vector3(doorway+0.15,2.1,0.12),true)
		_block("green",Vector3(0,0.99,front+0.12),Vector3(doorway,1.98,0.11),true)
		for i in 5:
			_block("wood",Vector3((i-2)*doorway/5,0.99,front+0.176),Vector3(0.027,1.88,0.017),true)
		_block("trim",Vector3(doorway*0.33,0.94,front+0.20),Vector3(0.15,0.036,0.06),true)
	for side in [-1,1]:
		var x: float = w*0.32*side
		_window(x,1.37,front+0.035,1.22 if shop else 0.82,0.97)
		_block("trim",Vector3(side*(w/2-0.06),h/2,front+0.035),Vector3(0.15,h,0.095),true)
	for side in [-1,1]:
		_window(-d*0.23,1.46,w/2+0.035,0.72,0.83,float(side)*PI/2)
		if not open:
			_window(d*0.23,1.46,w/2+0.035,0.72,0.83,float(side)*PI/2)
			_window(w*0.25*side,1.42,front+0.035,0.76,0.86,PI)
	if spec.form == "cross_gable":
		_window(0,h+0.38,front+0.55,0.58,0.49)
	if spec.form == "shed" and (not open or not spec.has("shopFurnishings")):
		for i in 5:
			_block("trim",Vector3(0,0.35+i*0.28,front+0.187),Vector3(1.49,0.038,0.034),true)
	if not open:
		var node: Node3D = town.get_node(spec.id)
		var below: Vector3 = node.to_global(Vector3(0,0,front+0.44))
		var footing: float = maxf(0.25,node.global_position.y-float(town.sample_terrain.call(below.x,below.z))+0.14)
		var step := Vector3(0,-footing/2,front+0.20)
		var size := Vector3(1.42,footing,0.44)
		_block("stone",step,size)
		town._box_collision(node,step,size,"floor")
	if signed:
		var width := w*0.86
		_block("green",Vector3(0,2.44,front+0.115),Vector3(width,0.29,0.14),true)
		if spec.form == "shop":
			_block("awning",Vector3(0,2.25,front+0.47),Vector3(width,0.075,0.89),false,Basis(Vector3.RIGHT,0.21))
			for i in 5:
				_block("paper",Vector3((i-2)*width/5,2.15,front+0.907),Vector3(width/11,0.15,0.042),true)
		var sign := Label3D.new()
		sign.text = spec.label
		sign.font = town.CJK
		sign.font_size = 54
		sign.pixel_size = 0.0037
		sign.position = Vector3(0,2.44,front+0.192)
		sign.visibility_range_end = 22.0
		town.get_node(spec.id).add_child(sign)

func _room(shell: Node3D, width: float, depth: float, height: float, spec: Dictionary) -> MeshInstance3D:
	var paint: String = spec.palette
	var jamb := 1.52
	var side_width := (width-jamb)/2
	_wall(shell,paint,Vector3(0,height/2,-depth/2),Vector3(width,height,0.23))
	for side in [-1,1]:
		_wall(shell,paint,Vector3(side*width/2,height/2,0),Vector3(0.23,height,depth))
		_wall(shell,paint,Vector3(side*(jamb+side_width)/2,height/2,depth/2),Vector3(side_width,height,0.23))
		_block("trim",Vector3(side*jamb/2,1.12,depth/2+0.07),Vector3(0.11,2.24,0.29))
	_wall(shell,paint,Vector3(0,(height+2.24)/2,depth/2),Vector3(jamb,height-2.24,0.23))
	_block(spec.get("shopFloor", "wood"),Vector3(0,0.018,0),Vector3(width-0.16,0.038,depth-0.16))
	_block("trim",Vector3(0,height-0.08,0),Vector3(width,0.12,depth))
	var walls := batches
	batches = {}
	if spec.has("shopFurnishings"):
		_shop_furnishings(shell, spec.shopFurnishings)
	else:
		for side in [-1,1]:
			_block("green",Vector3(side*(width/2-0.43),0.42,0.08),Vector3(0.55,0.12,1.98))
			for z in [-0.72,0.86]:
				_block("wood",Vector3(side*(width/2-0.43),0.21,z),Vector3(0.42,0.42,0.20))
			town._box_collision(shell,Vector3(side*(width/2-0.43),0.24,0.08),Vector3(0.55,0.48,1.98),"wall")
		var shelf_z := -depth/2 + 0.30
		for level in 3:
			var y := 0.34 + level * 0.42
			_block("wood",Vector3(-0.65,y,shelf_z),Vector3(2.38,0.065,0.32))
			for book in 12:
				_block("book" if book%3 else "paper",Vector3(-1.69+book*0.155,y+0.14,shelf_z),Vector3(0.105,0.18+0.02*(book%4),0.19))
		_block("wood",Vector3(1.78,0.62,shelf_z),Vector3(0.74,1.18,0.39))
		_block("paper",Vector3(0,1.76,-depth/2+0.14),Vector3(2.0,0.42,0.036),true)
		var notice := Label3D.new()
		notice.font = town.CJK
		notice.text = spec.label + "　·　潮汐与航路"
		notice.visibility_range_end = 29.0
		notice.font_size = 42
		notice.pixel_size = 0.00185
		notice.position = Vector3(0,1.76,-depth/2+0.17)
		notice.modulate = Color("#443425")
		shell.add_child(notice)
	var view: MeshInstance3D = _commit_views(shell, batches)[0]
	view.name = "InteriorFurnishings"
	batches = walls
	return view

func _shop_furnishings(shell: Node3D, furnishings: Array) -> void:
	for item: Dictionary in furnishings:
		var at: Vector3 = town.vector(item.at)
		var size: Vector3 = town.vector(item.size)
		var material: String = item.material
		match item.get("shape", ""):
			"crates":
				var half := size.y / 2
				for layer in [-1.0, 1.0]:
					var center: Vector3 = at + Vector3.UP * float(layer) * half / 2
					_block(material, center - Vector3.UP * (half / 2 - .025), Vector3(size.x, .05, size.z))
					for side in [-1.0, 1.0]:
						var lengthwise: Vector3 = center + Vector3.RIGHT * float(side) * (size.x / 2 - .027)
						var across: Vector3 = center + Vector3.BACK * float(side) * (size.z / 2 - .027)
						_block(material, lengthwise, Vector3(.055, half, size.z))
						_block(material, across, Vector3(size.x - .11, half, .055))
						_block("trim", across + Vector3.UP * (half / 2 - .025), Vector3(size.x - .11, .05, .055))
			"frame":
				var rim := 0.045
				for edge in [-1.0, 1.0]:
					_block(material, at + Vector3(edge * (size.x - rim) / 2, 0, 0), Vector3(rim, size.y, size.z))
					_block(material, at + Vector3(0, edge * (size.y - rim) / 2, 0), Vector3(size.x - 2 * rim, rim, size.z))
			"rope":
				for segment in 12:
					var angle := TAU * float(segment) / 12.0
					var center := at + Vector3(cos(angle) * size.x, sin(angle) * size.y, 0) * 0.42
					_block(material, center, Vector3(0.14, 0.055, size.z), false, Basis(Vector3.BACK, angle + PI / 2))
			_:
				_block(material, at, size)
		if item.get("collision", false):
			town._box_collision(shell, at, size, "wall")

func _wall(shell: Node3D, material: String, center: Vector3, size: Vector3) -> void:
	_block(material,center,size)
	town._box_collision(shell,center,size,"wall")
