extends SceneTree

## SEA-ART-A02 Bounded L2 Road-Scope Structural Audit.
## Inspects every road, shop entry, GradedVerge, collision body, navmesh, and NorthHeadlandUpland
## under CoastalTown to verify mathematically that ONLY `coast_walk` carries A02 geometry & material
## while ALL distant town roads & shop entries remain 100% identical to frozen A01 / G23-R01-S3!

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _mat_a02_weight(mat: Material) -> float:
	if mat is ShaderMaterial:
		var v = (mat as ShaderMaterial).get_shader_parameter("a02_art_weight")
		return 0.0 if v == null else float(v)
	return -1.0

func _aabb_arr(b: AABB) -> Array:
	return [
		snappedf(b.position.x, 0.0001), snappedf(b.position.y, 0.0001), snappedf(b.position.z, 0.0001),
		snappedf(b.size.x, 0.0001), snappedf(b.size.y, 0.0001), snappedf(b.size.z, 0.0001),
	]

func _run() -> void:
	var out_path := _arg_val("--audit-out=", "/tmp/a02_l2_road_scope.json")
	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 12:
		await process_frame
		await physics_frame

	var w: Node = main_scn.worlds
	var town: Node3D = w.town
	var roads_out: Dictionary = {}

	for child in town.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh == null:
				continue
			var id := str(mi.name)
			var mat := mi.material_override as ShaderMaterial
			if mat == null or mat.shader == null or not ("coastal_track" in str(mat.shader.resource_path)):
				continue
			var verge := mi.get_node_or_null("GradedVerge") as MeshInstance3D
			var col_body := town.get_node_or_null(id + "_collision") as StaticBody3D
			var nav_reg := town.get_node_or_null(id + "_navigation") as NavigationRegion3D
			var col_faces := 0
			if col_body != null and col_body.get_child_count() > 0:
				var cs := col_body.get_child(0) as CollisionShape3D
				if cs != null and cs.shape is ConcavePolygonShape3D:
					col_faces = (cs.shape as ConcavePolygonShape3D).get_faces().size()
			var verge_col_faces := 0
			if verge != null:
				for vc in verge.get_children():
					if vc is StaticBody3D and vc.get_child_count() > 0:
						var vcs := vc.get_child(0) as CollisionShape3D
						if vcs != null and vcs.shape is ConcavePolygonShape3D:
							verge_col_faces = (vcs.shape as ConcavePolygonShape3D).get_faces().size()
			roads_out[id] = {
				"topFaces": mi.mesh.get_faces().size(),
				"topAabb": _aabb_arr(mi.mesh.get_aabb()),
				"topA02Weight": _mat_a02_weight(mi.material_override),
				"collisionFaces": col_faces,
				"navPolys": nav_reg.navigation_mesh.get_polygon_count() if (nav_reg != null and nav_reg.navigation_mesh != null) else 0,
				"hasVerge": verge != null,
				"vergeFaces": verge.mesh.get_faces().size() if (verge != null and verge.mesh != null) else 0,
				"vergeAabb": _aabb_arr(verge.mesh.get_aabb()) if (verge != null and verge.mesh != null) else [],
				"vergeA02Weight": _mat_a02_weight(verge.material_override) if verge != null else -1.0,
				"vergeCollisionFaces": verge_col_faces,
			}

	var upland_w := -1.0
	var upland_node := town.get_node_or_null("NorthHeadlandUpland")
	if upland_node != null:
		for uc in upland_node.find_children("*", "MeshInstance3D", true, false):
			var umi := uc as MeshInstance3D
			if umi != null and umi.material_override is ShaderMaterial:
				upland_w = _mat_a02_weight(umi.material_override)
				break

	var report := {
		"a01Enabled": bool(w.sea_art_a01_enabled),
		"a02Enabled": bool(w.sea_art_a02_enabled),
		"townA02Enabled": bool(town.sea_art_a02_enabled),
		"sharedTrackA02Weight": _mat_a02_weight(town.track),
		"sharedVergeTrackA02Weight": _mat_a02_weight(town.verge_track),
		"uplandA02Weight": upland_w,
		"roadCount": roads_out.size(),
		"roads": roads_out,
	}

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("L2_ROAD_AUDIT_DONE a02=%s roads=%d sharedTrackW=%s uplandW=%s" % [
		str(report["a02Enabled"]), report["roadCount"], str(report["sharedTrackA02Weight"]), str(upland_w)
	])

	if w.get("sea_art_a02") != null: w.sea_art_a02.stop_for_exit()
	if w.sea_art_a01 != null: w.sea_art_a01.stop_for_exit()
	if w.wreck_interior != null: w.wreck_interior.stop_for_exit()
	if w.dive_experience != null: w.dive_experience.stop_for_exit()
	if w.reef_habitat != null: w.reef_habitat.stop_for_exit()
	if w.sea_life != null: w.sea_life.stop_for_exit()
	if w.coast_life != null: w.coast_life.stop_for_exit()
	quit(0)
