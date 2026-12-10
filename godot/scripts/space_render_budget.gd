extends Node3D
## Candidate A. One owner per town; all geometry lives in its building-local frame.
## Source selection happens at assembly, before residents or purchased items are mounted.

const CELL_SIZE := 4.0
const MAX_SURFACE_VERTICES := 8192
const MIN_OCCLUDER_DOUBLE_AREA := 0.35

var areas: Dictionary = {}
var active := false
var previous_occlusion := false

func _ready() -> void:
	previous_occlusion = get_viewport().use_occlusion_culling

func install_space(id: String, building: Node3D, region: Dictionary, sources: Array) -> void:
	var frame := Node3D.new()
	frame.name = id
	add_child(frame)
	frame.global_transform = building.global_transform
	var origin: Array = region.min
	var grid_origin := Vector3(origin[0], origin[1], origin[2])
	var buckets := {}
	var blockers := PackedVector3Array()
	var originals: Array[MeshInstance3D] = []
	var batches: Array[MeshInstance3D] = []
	var source_surfaces := 0
	var merged_faces := 0
	for src: MeshInstance3D in sources:
		if not _eligible(src):
			continue
		var local := frame.global_transform.affine_inverse() * src.global_transform
		if local.basis.determinant() <= 0.0:
			continue
		var center := local * src.mesh.get_aabb().get_center()
		var cell := Vector3i(((center - grid_origin) / CELL_SIZE).floor())
		# One shadow pass per cluster with matching layer and face-culling state.
		var material := src.get_active_material(0) as BaseMaterial3D
		var key := "%s/%d/%d" % [cell, src.layers, material.cull_mode]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append([src, local])
	for entries: Array in buckets.values():
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var indices := PackedInt32Array()
		var surface_count := 0
		for entry: Array in entries:
			var src: MeshInstance3D = entry[0]
			var local: Transform3D = entry[1]
			var normal_basis := local.basis.inverse().transposed()
			for surface in src.mesh.get_surface_count():
				var arrays := src.mesh.surface_get_arrays(surface)
				var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var directions: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				var start := vertices.size()
				vertices.append_array(local * positions)
				for normal in directions:
					normals.append((normal_basis * normal).normalized())
				var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var corner_count := positions.size() if order.is_empty() else order.size()
				for j in range(0, corner_count, 3):
					var a := start + (j if order.is_empty() else order[j])
					var b := start + (j + 1 if order.is_empty() else order[j + 1])
					var c := start + (j + 2 if order.is_empty() else order[j + 2])
					indices.append(a)
					indices.append(b)
					indices.append(c)
					# A subset of real opaque faces, never an envelope across openings.
					if (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).length() >= MIN_OCCLUDER_DOUBLE_AREA:
						blockers.append(vertices[a])
						blockers.append(vertices[b])
						blockers.append(vertices[c])
				surface_count += 1
		if surface_count < 2:
			continue
		var buffers := []
		buffers.resize(Mesh.ARRAY_MAX)
		buffers[Mesh.ARRAY_VERTEX] = vertices
		buffers[Mesh.ARRAY_NORMAL] = normals
		buffers[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, buffers)
		var first: MeshInstance3D = entries[0][0]
		var shadow_material := StandardMaterial3D.new()
		shadow_material.cull_mode = first.get_active_material(0).cull_mode
		mesh.surface_set_material(0, shadow_material)
		var batch := MeshInstance3D.new()
		batch.mesh = mesh
		batch.layers = first.layers
		batch.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		batch.visible = false
		frame.add_child(batch)
		batches.append(batch)
		source_surfaces += surface_count
		merged_faces += indices.size() / 3
		for entry: Array in entries:
			originals.append(entry[0])
	if not blockers.is_empty():
		var occluder := ArrayOccluder3D.new()
		var order := PackedInt32Array()
		order.resize(blockers.size())
		for i in order.size():
			order[i] = i
		occluder.set_arrays(blockers, order)
		var walls := OccluderInstance3D.new()
		walls.occluder = occluder
		frame.add_child(walls)
	frame.visible = false
	areas[id] = {"frame":frame, "sources":originals, "batches":batches, "source_surfaces":source_surfaces,
		"shadow_triangles":merged_faces, "occluder_triangles":blockers.size() / 3}

func _eligible(src: MeshInstance3D) -> bool:
	if not src.is_visible_in_tree() or src.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return false
	if src.skin or src.visibility_range_begin > 0 or src.visibility_range_end > 0 or src.material_overlay or src.transparency > 0:
		return false
	var mesh := src.mesh
	if not mesh or src.get_blend_shape_count() > 0 or mesh.get_surface_count() == 0:
		return false
	var side := -1
	for s in mesh.get_surface_count():
		var mat := src.get_active_material(s) as BaseMaterial3D
		if not mat or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or mat.next_pass or mat.billboard_mode or mat.grow or mat.use_point_size:
			return false
		if side != -1 and mat.cull_mode != side:
			return false
		side = mat.cull_mode
		if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var arrays := mesh.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL] == null or arrays[Mesh.ARRAY_VERTEX].size() > MAX_SURFACE_VERTICES:
			return false
	return true

func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	for area: Dictionary in areas.values():
		area.frame.visible = value
		for src: MeshInstance3D in area.sources:
			src.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for proxy: MeshInstance3D in area.batches:
			proxy.visible = value
	get_viewport().use_occlusion_culling = value or previous_occlusion

func set_area_culled(id: String, culled: bool) -> void:
	if not active or not areas.has(id):
		return
	var area: Dictionary = areas[id]
	var frame: Node3D = area.get("frame", null)
	if frame != null and is_instance_valid(frame):
		frame.visible = not culled

func _exit_tree() -> void:
	if active:
		# The world loader removes the town and all original casters together.
		get_viewport().use_occlusion_culling = previous_occlusion
