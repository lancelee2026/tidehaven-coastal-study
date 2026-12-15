extends RefCounted
## A02's two existing GradedVerge surfaces own the local R01 geometry and support.

const Patch = preload("res://scripts/private_bay_shoulder_r01_data.gd")


static func apply(town: Node3D) -> bool:
	if town == null:
		return false
	var coast := town.get_node_or_null("coast_walk/GradedVerge") as MeshInstance3D
	var commute := town.get_node_or_null("saltwind_commute/GradedVerge") as MeshInstance3D
	if not _matches(coast, Patch.COAST_HASH) or not _matches(commute, Patch.COMMUTE_HASH):
		push_warning("Private bay R01 skipped: original shoulder geometry does not match R0.")
		return false
	var coast_mesh := _replace_faces(coast.mesh, Patch.COAST)
	var commute_mesh := _replace_faces(commute.mesh, Patch.COMMUTE)
	_mount(coast, coast_mesh)
	_mount(commute, commute_mesh)
	return true


static func _matches(verge: MeshInstance3D, fingerprint: String) -> bool:
	if verge == null or verge.mesh == null or not verge.global_transform.is_equal_approx(Transform3D.IDENTITY):
		return false
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes(verge.mesh.get_faces()))
	return digest.finish().hex_encode() == fingerprint


static func _mount(verge: MeshInstance3D, mesh: ArrayMesh) -> void:
	var support := verge.get_child(0).get_child(0) as CollisionShape3D
	verge.mesh = mesh
	support.shape = mesh.create_trimesh_shape()


static func _replace_faces(source: Mesh, replacements: Dictionary) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var old_order := PackedInt32Array(range(positions.size())) if arrays[Mesh.ARRAY_INDEX] == null else arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
	var order := PackedInt32Array()
	for first in range(0, old_order.size(), 3):
		var a := old_order[first]
		var b := old_order[first + 1]
		var c := old_order[first + 2]
		var face: int = first / 3
		if not replacements.has(face):
			order.append_array(PackedInt32Array([a, b, c]))
			continue
		var edge_b := positions[b] - positions[a]
		var edge_c := positions[c] - positions[a]
		var original := edge_c.cross(edge_b).normalized()
		var corners: Array = replacements[face]
		for i in range(0, corners.size(), 3):
			var p0: Vector3 = corners[i]
			var p1: Vector3 = corners[i + 1]
			var p2: Vector3 = corners[i + 2]
			var new_normal := (p2 - p0).cross(p1 - p0).normalized()
			var turn := Quaternion(original, new_normal)
			for point: Vector3 in [p0, p1, p2]:
				var delta := point - positions[a]
				var area := edge_b.x * edge_c.z - edge_b.z * edge_c.x
				var wb := (delta.x * edge_c.z - delta.z * edge_c.x) / area
				var wc := (edge_b.x * delta.z - edge_b.z * delta.x) / area
				var wa := 1.0 - wb - wc
				var normal := (turn * (normals[a] * wa + normals[b] * wb + normals[c] * wc)).normalized()
				var tx := tangents[a * 4] * wa + tangents[b * 4] * wb + tangents[c * 4] * wc
				var ty := tangents[a * 4 + 1] * wa + tangents[b * 4 + 1] * wb + tangents[c * 4 + 1] * wc
				var tz := tangents[a * 4 + 2] * wa + tangents[b * 4 + 2] * wb + tangents[c * 4 + 2] * wc
				var tangent := turn * Vector3(tx, ty, tz)
				tangent = (tangent - normal * tangent.dot(normal)).normalized()
				order.append(positions.size())
				positions.append(point)
				normals.append(normal)
				tangents.append_array(PackedFloat32Array([tangent.x, tangent.y, tangent.z, tangents[a * 4 + 3]]))
				uv.append(uv[a] * wa + uv[b] * wb + uv[c] * wc)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = order
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
