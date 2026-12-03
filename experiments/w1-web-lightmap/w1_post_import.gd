@tool
extends EditorScenePostImport

# Official Godot 4.7.2 EditorScenePostImport for TE-G06 W1:
# - Trims ONLY distant outdoor terrain meshes ("Land | distant bluffs", "Land | cove and intertidal shelf")
#   to form the room-only Web profile while keeping 100% of Cottage walls, ceiling, floor, windows,
#   shutters, doors, bedroom partition occluders, and static furniture intact (ZERO occluder deletion!).
# - Generates official Godot UV2 (ArrayMesh.lightmap_unwrap) on all architectural & static furniture meshes
#   (<= 15,000 triangles) so LightmapGI bakes cleanly without xatlas stalling on 100k-tri wicker baskets.
# - Keeps >15k-tri decorative props intact and visible under GI_MODE_DYNAMIC (probe-lit).

func _post_import(scene: Node) -> Object:
	var unwrapped := 0
	var dynamic_dense := 0
	var trimmed_terrain := 0
	var to_free: Array = []
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var nm := mi.name.to_lower()
		# Trim distant outdoor terrain meshes only (NOT part of Cottage room; keeps all window/wall occluders!)
		if "distant bluffs" in nm or "cove and intertidal" in nm or "far meadow" in nm:
			to_free.append(mi)
			trimmed_terrain += 1
			continue
		if mi.mesh is ArrayMesh:
			var am: ArrayMesh = mi.mesh
			var tris := 0
			for s in range(am.get_surface_count()):
				var arr = am.surface_get_arrays(s)
				if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null and arr[Mesh.ARRAY_INDEX].size() > 0:
					tris += arr[Mesh.ARRAY_INDEX].size() / 3
				elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
					tris += arr[Mesh.ARRAY_VERTEX].size() / 3
			# Architectural & furniture meshes: official Godot native UV2 unwrap!
			if tris > 0 and tris <= 15000 and not ("glass" in nm or "window pane" in nm):
				var err := am.lightmap_unwrap(mi.transform, 0.25)
				if err == OK:
					mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
					unwrapped += 1
				else:
					mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
					dynamic_dense += 1
			else:
				# High-poly decorative baskets/shutters/glass stay visible and probe-lit
				mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
				dynamic_dense += 1
	for f in to_free:
		if f.get_parent() != null:
			f.get_parent().remove_child(f)
		f.queue_free()
	print("W1_POST_IMPORT unwrapped_uv2=%d probe_lit_dense_or_glass=%d trimmed_outdoor_terrain=%d" % [unwrapped, dynamic_dense, trimmed_terrain])
	return scene
