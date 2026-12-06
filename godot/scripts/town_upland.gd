extends Node3D
## G23-only land north of the cottage survey. One sampled surface supplies
## terrain queries, the rendered triangles and the static ground collision.

const SPACING := 2.0
var origin: Vector2
var grid: Vector2i
var elevations := PackedFloat32Array()

func build(spec: Dictionary, old_ground: Callable, finish: Material) -> void:
	origin = Vector2(spec.bounds[0], spec.bounds[1])
	grid = Vector2i((spec.bounds[2] - spec.bounds[0]) / SPACING, (spec.bounds[3] - spec.bounds[1]) / SPACING)
	elevations.resize((grid.x + 1) * (grid.y + 1))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	for zi in range(grid.y + 1):
		for xi in range(grid.x + 1):
			var point := origin + Vector2(xi, zi) * SPACING
			var old: float = old_ground.call(point.x, point.y)
			elevations[_index(xi, zi)] = _elevation(point, old, spec.sections)
	for zi in grid.y:
		for xi in grid.x:
			var a := _vertex(xi, zi)
			var b := _vertex(xi + 1, zi)
			var c := _vertex(xi, zi + 1)
			var d := _vertex(xi + 1, zi + 1)
			# Godot fronts are clockwise. The two faces match height_at().
			for vertex: Vector3 in [a, b, c, b, d, c]:
				surface.set_uv(Vector2(0.98 + vertex.x * 0.0001, vertex.z))
				surface.add_vertex(vertex)
	surface.generate_normals()
	surface.generate_tangents()
	var view := MeshInstance3D.new()
	view.mesh = surface.commit()
	add_child(view)
	var body := StaticBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 0
	body.set_meta("surface_type", "terrain")
	var shape := CollisionShape3D.new()
	shape.shape = view.mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)

func covers(x: float, z: float) -> bool:
	var at := (Vector2(x, z) - origin) / SPACING
	return at.x >= 0.0 and at.x < grid.x and at.y >= 0.0 and at.y < grid.y

func height_at(x: float, z: float) -> float:
	var at := (Vector2(x, z) - origin) / SPACING
	var cell := Vector2i(floori(at.x), floori(at.y))
	var u := at.x - cell.x
	var v := at.y - cell.y
	var b := elevations[_index(cell.x + 1, cell.y)]
	var c := elevations[_index(cell.x, cell.y + 1)]
	if u + v <= 1.0:
		return elevations[_index(cell.x, cell.y)] * (1.0 - u - v) + b * u + c * v
	return elevations[_index(cell.x + 1, cell.y + 1)] * (u + v - 1.0) + b * (1.0 - v) + c * (1.0 - u)

func _elevation(point: Vector2, old: float, sections: Array) -> float:
	var section: Array = sections[0]
	for i in range(1, sections.size()):
		var first: Array = sections[i - 1]
		var last: Array = sections[i]
		if point.y > last[0]:
			continue
		var t := clampf(inverse_lerp(first[0], last[0], point.y), 0.0, 1.0)
		section = [point.y, lerpf(first[1], last[1], t), lerpf(first[2], last[2], t), lerpf(first[3], last[3], t)]
		break
	var lateral := point.x - float(section[1])
	var rim := smoothstep(float(section[3]) * 0.64, float(section[3]), absf(lateral))
	var terrain := float(section[2]) + 0.37 * sin(point.y * 0.122) + 0.32 * sin(point.x * 0.192 + point.y * 0.055)
	var coast := lerpf(terrain, -2.8, rim)
	var feather := smoothstep(0.0, 13.0, origin.y + grid.y * SPACING - point.y)
	var raised := lerpf(old - 0.018, maxf(old - 0.018, coast), feather)
	return minf(raised, old - 0.018) if rim >= 1.0 else lerpf(raised, old - 0.018, smoothstep(0.82, 1.0, rim))

func _vertex(x: int, z: int) -> Vector3:
	return Vector3(origin.x + x * SPACING, elevations[_index(x, z)], origin.y + z * SPACING)

func _index(x: int, z: int) -> int:
	return z * (grid.x + 1) + x
