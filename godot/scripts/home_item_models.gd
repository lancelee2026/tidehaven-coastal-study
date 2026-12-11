extends RefCounted
## Original furnishings. Dimensions are in meters, with the base at local y=0.

static func build() -> Dictionary:
	var timber := _material("#a97755")
	var painted := _material("#497882")
	var sisal := _material("#bca07a")
	var linen := _material("#668080")
	var paper := _material("#e9ddc1")
	var ink := _material("#d9bd86")
	var wool := _material("#bb7958")
	var glaze := _material("#7f9588")
	var soil := _material("#433a2a")
	var herb := _material("#687b4f")

	var table := Node3D.new()
	_box(table, Vector3(.72, .035, .41), Vector3(0, .5325, 0), timber)
	_box(table, Vector3(.64, .024, .34), Vector3(0, .145, 0), timber)
	for x in [-.306, .306]:
		for z in [-.155, .155]:
			_box(table, Vector3(.045, .515, .045), Vector3(x, .2575, z), painted)
	_box(table, Vector3(.625, .085, .028), Vector3(0, .472, .157), painted)
	_box(table, Vector3(.085, .015, .016), Vector3(0, .475, .179), timber)

	var book := Node3D.new()
	for y in [.002, .025]:
		_box(book, Vector3(.182, .004, .242), Vector3(0, y, 0), linen)
	_box(book, Vector3(.172, .022, .232), Vector3(-.003, .014, 0), paper)
	_box(book, Vector3(.011, .028, .242), Vector3(.085, .014, 0), linen)
	for z in [-.038, -.015]:
		_box(book, Vector3(.102, .001, .005), Vector3(-.003, .0275, z), ink)

	var scratch := Node3D.new()
	_box(scratch, Vector3(.324, .034, .462), Vector3(0, .017, 0), timber)
	_box(scratch, Vector3(.275, .285, .058), Vector3(0, .157, -.094), timber, -.29)
	_box(scratch, Vector3(.29, .316, .035), Vector3(0, .187, .02), sisal, -.32)
	for i in range(7):
		var y := .065 + float(i) * .039
		_box(scratch, Vector3(.28, .006, .003), Vector3(0, y, .037 + (y - .187) * -.33), linen, -.32)

	var toy := Node3D.new()
	var ball := SphereMesh.new()
	ball.radius = .054
	ball.height = .108
	ball.radial_segments = 16
	ball.rings = 8
	_mesh(toy, ball, Vector3(0, .054, -.052), painted)
	for i in range(3):
		var strand := _box(toy, Vector3(.024, .014, .19), Vector3(.025 * (i - 1), .018, .076), wool)
		strand.rotation.y = .31 * (i - 1)

	var pot := Node3D.new()
	_cylinder(pot, .174, .122, .24, Vector3(0, .12, 0), glaze)
	_cylinder(pot, .181, .181, .034, Vector3(0, .236, 0), glaze)
	_cylinder(pot, .158, .158, .012, Vector3(0, .254, 0), soil)
	for i in range(7):
		var heading := float(i) * TAU / 7.0
		var stem := _box(pot, Vector3(.011, .19, .011), Vector3(0, .345, 0), herb)
		stem.rotation = Vector3(.38 * cos(heading), 0, .38 * sin(heading))
		stem.position += Vector3(-sin(heading), 0, cos(heading)) * .057
		for j in range(3):
			var leaf := _box(pot, Vector3(.105 - j * .017, .013, .023),
				stem.position + Vector3(0, j * .043 - .044, 0), herb)
			leaf.rotation.y = heading + j * .65
	return {
		"g31_side_table": table,
		"g31_tide_book": book,
		"g31_scratch_board": scratch,
		"g31_cat_toy": toy,
		"g31_porch_planter": pot,
	}

static func _material(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = .88
	return material

static func _mesh(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	mesh.material = material
	node.mesh = mesh
	node.position = at
	parent.add_child(node)
	return node

static func _box(parent: Node3D, size: Vector3, at: Vector3, material: StandardMaterial3D, tilt: float = 0.0) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := _mesh(parent, box, at, material)
	node.rotation.x = tilt
	return node

static func _cylinder(parent: Node3D, top: float, bottom: float, height: float, at: Vector3, material: StandardMaterial3D) -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = top
	tube.bottom_radius = bottom
	tube.height = height
	tube.radial_segments = 24
	tube.rings = 0
	_mesh(parent, tube, at, material)
