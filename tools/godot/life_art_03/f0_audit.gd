extends "../life_art_01/marine.gd"
## TE-LIFE-ART-03 F0/F2 real-player-camera flora & coral mounting audit and visual/dynamic baseline.

const VANTAGES := [
	{"id": "v1_meadow_sightline", "eye": Vector3(37.2, -1.60, 8.9), "look": Vector3(39.4, -2.35, 6.4), "clip": "meadow", "clipSecs": 15.2},
	{"id": "v2_seagrass_roots", "eye": Vector3(38.1, -2.15, 7.35), "look": Vector3(38.75, -2.68, 6.20), "clip": "", "clipSecs": 0.0},
	{"id": "v3_dropoff_kelp", "eye": Vector3(52.0, -4.40, 15.8), "look": Vector3(53.7, -5.80, 10.6), "clip": "kelp", "clipSecs": 15.2},
	{"id": "v4_brain_coral_close", "eye": Vector3(37.75, -2.12, 5.15), "look": Vector3(37.55, -2.62, 3.85), "clip": "", "clipSecs": 0.0},
	{"id": "v5_coral_colony_mid", "eye": Vector3(47.8, -1.42, 13.5), "look": Vector3(50.2, -1.98, 11.2), "clip": "", "clipSecs": 0.0},
	{"id": "v6_foraging_clearing", "eye": Vector3(38.2, -1.50, 12.2), "look": Vector3(40.4, -2.55, 10.2), "clip": "", "clipSecs": 0.0},
]

var _rec_active := false
var _rec_label := ""
var _rec_count := 0
var _rec_last_ms := 0
var _rec_interval_ms := 83 # ~12 fps


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["lifeArt03FlagOff"] = args.has("--no-life-art-03")
	manifest["lifeArt02FlagOff"] = args.has("--no-life-art-02")
	manifest["lifeArt01FlagOff"] = args.has("--no-life-art-01")
	manifest["seaArtA02FlagOff"] = args.has("--no-sea-art-a02")
	manifest["lifeArt03Enabled"] = (app.get("life_art_03_enabled") == true)
	manifest["lifeArt02Enabled"] = (app.get("life_art_02_enabled") == true)
	manifest["seaArtA02Enabled"] = (app.worlds.sea_art_a02 != null and is_instance_valid(app.worlds.sea_art_a02))
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	var tag: String = _arg("--la03-tag", "before")
	var only: String = _arg("--la03-only", "all")
	_data["tag"] = tag
	_data["cameraClassification"] = "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE"

	# Move player to shallow reef so all reef/stream/G26/A02 tiles are fully mounted and grounded
	await _survey_move(Vector3(41.5, -1.6, 10.5), Vector3(45.5, -2.2, 10.0))
	await _pause(1.8)

	# Full runtime mounting audit
	_data["floraCoralAudit"] = _audit_all_flora_and_corals()
	_data["la01La02Protection"] = _audit_la01_la02_state()

	if only == "flags":
		_write_report()
		return

	var views_out: Dictionary = {}
	var skip_clips: bool = OS.get_cmdline_user_args().has("--la03-no-clips")
	for v: Dictionary in VANTAGES:
		var vid: String = str(v["id"])
		var eye: Vector3 = v["eye"]
		var look: Vector3 = v["look"]
		_set_marker("la03_%s_%s" % [tag, vid])
		await _survey_move(eye, look)
		await _pause(0.55)
		var meta: Dictionary = _camera_meta(vid)
		var photo_name := "%s_%s" % [vid, tag]
		var photo_ok: bool = await _photo(photo_name)
		meta["photo"] = photo_name + ".jpg"
		meta["photoSaved"] = photo_ok
		meta["renderCounters"] = _counters()
		var clip_name: String = str(v["clip"])
		var clip_secs: float = float(v["clipSecs"])
		if not skip_clips and not clip_name.is_empty() and clip_secs > 0.0:
			var full_clip := "clip_%s_%s" % [clip_name, tag]
			_start_clip(full_clip, 83)
			await _pause(clip_secs)
			var frames: int = _stop_clip()
			meta["clipLabel"] = full_clip
			meta["clipFrames"] = frames
			meta["clipSecs"] = clip_secs
		views_out[vid] = meta
		_write_report()

	_data["vantages"] = views_out
	_write_report()


func _start_clip(label: String, interval_ms := 83) -> void:
	_rec_label = label
	_rec_count = 0
	_rec_last_ms = 0
	_rec_interval_ms = interval_ms
	_rec_active = true
	RenderingServer.frame_post_draw.connect(_on_clip_frame)


func _stop_clip() -> int:
	_rec_active = false
	if RenderingServer.frame_post_draw.is_connected(_on_clip_frame):
		RenderingServer.frame_post_draw.disconnect(_on_clip_frame)
	return _rec_count


func _on_clip_frame() -> void:
	var now: int = Time.get_ticks_msec()
	if not _rec_active or now - _rec_last_ms < _rec_interval_ms:
		return
	_rec_last_ms = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("%s-%04d.jpg" % [_rec_label, _rec_count]), 0.82) == OK:
		_rec_count += 1


func _camera_meta(mode: String) -> Dictionary:
	var env: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.position = cam.global_position
	q.collision_mask = 1 | 2
	q.collide_with_areas = false
	q.exclude = [pilot.get_rid()]
	var inside_hits: Array = space.intersect_point(q, 4) if space != null else []
	return {
		"mode": mode,
		"classification": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"underwaterEnv": cam.environment == reef.underwater_env,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"fov": cam.fov,
		"weather": app.lighting.current_weather,
		"exposure": env.tonemap_exposure,
		"solar": stream._solar,
		"depth": snappedf(maxf(0.0, reef.waterline() - cam.global_position.y), 0.001),
		"cameraInsideCollider": not inside_hits.is_empty(),
	}


func _audit_la01_la02_state() -> Dictionary:
	var la01_b: Variant = app.worlds.sea_art_a03.get("life_art_01_bound") if app.worlds.sea_art_a03 != null else {}
	var a02: Node = app.worlds.sea_art_a02
	return {
		"g34cEnabled": app.g34c_enabled,
		"lifeArt01Bound": la01_b,
		"lifeArt02Enabled": (app.get("life_art_02_enabled") == true),
		"lifeArt03Enabled": (app.get("life_art_03_enabled") == true),
		"a02Mounted": a02 != null and is_instance_valid(a02),
		"a02La03Applied": (a02.get("life_art_03_enabled") == true) if a02 != null else false,
		"a02Summary": a02.summary if (a02 != null and a02.get("summary") != null) else {},
		"g25": app.worlds.sea_life.get_status() if app.worlds.sea_life != null else {},
		"g26": app.worlds.reef_habitat.get_status() if app.worlds.reef_habitat != null else {},
		"g34b": marine.status() if marine != null else {},
	}


func _mesh_info(mesh: Mesh) -> Dictionary:
	if mesh == null:
		return {}
	var aabb: AABB = mesh.get_aabb()
	var verts := 0
	var tris := 0
	var has_col := false
	var has_uv := false
	var uv_min := Vector2(INF, INF)
	var uv_max := Vector2(-INF, -INF)
	for si in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(si)
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] if arr[Mesh.ARRAY_VERTEX] != null else PackedVector3Array()
		verts += pv.size()
		var idx: Variant = arr[Mesh.ARRAY_INDEX]
		if idx != null and idx.size() > 0:
			tris += int(idx.size() / 3)
		else:
			tris += int(pv.size() / 3)
		if arr[Mesh.ARRAY_COLOR] != null and arr[Mesh.ARRAY_COLOR].size() > 0:
			has_col = true
		var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
		if uv != null and uv.size() > 0:
			has_uv = true
			for u: Vector2 in uv:
				uv_min.x = minf(uv_min.x, u.x)
				uv_min.y = minf(uv_min.y, u.y)
				uv_max.x = maxf(uv_max.x, u.x)
				uv_max.y = maxf(uv_max.y, u.y)
	return {
		"resourcePath": mesh.resource_path,
		"resourceName": mesh.resource_name,
		"verts": verts,
		"tris": tris,
		"aabbPos": _bare(aabb.position),
		"aabbSize": _bare(aabb.size),
		"hasVertexColor": has_col,
		"hasUV": has_uv,
		"uvBounds": [snappedf(uv_min.x, 0.001), snappedf(uv_min.y, 0.001), snappedf(uv_max.x, 0.001), snappedf(uv_max.y, 0.001)] if has_uv else [],
	}


func _mat_info(mat: Material) -> Dictionary:
	if mat == null:
		return {}
	var out: Dictionary = {"class": mat.get_class(), "name": mat.resource_name, "path": mat.resource_path}
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		out["shader"] = sm.shader.resource_path if sm.shader != null else ""
		var params: Dictionary = {}
		if sm.shader != null:
			for u: Dictionary in sm.shader.get_shader_uniform_list():
				var un: String = str(u["name"])
				var val: Variant = sm.get_shader_parameter(un)
				if val is Texture2D:
					params[un] = (val as Texture2D).resource_path
				elif val is float or val is int or val is bool or val is String:
					params[un] = val
				elif val is Vector3 or val is Color:
					params[un] = str(val)
		out["params"] = params
	return out


func _ray_surface_y(space: PhysicsDirectSpaceState3D, wx: float, wz: float, wl: float) -> Dictionary:
	var bed_h: float = float(stream.sample_world_height(wx, wz))
	var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, wl + 0.05, wz), Vector3(wx, -25.0, wz), 1 | 2)
	ray.collide_with_areas = false
	ray.exclude = [pilot.get_rid()]
	var hit: Dictionary = space.intersect_ray(ray) if space != null else {}
	var ray_y: float = float(hit["position"].y) if not hit.is_empty() else bed_h
	var col_name: String = str(hit["collider"].name) if (not hit.is_empty() and hit["collider"] != null) else ""
	return {"bedY": bed_h, "rayY": ray_y, "collider": col_name}


func _audit_mmi(owner_label: String, region: String, mmi: MultiMeshInstance3D, space: PhysicsDirectSpaceState3D, wl: float) -> Dictionary:
	var mm: MultiMesh = mmi.multimesh
	var mesh: Mesh = mm.mesh if mm != null else null
	var mat: Material = mmi.material_override
	if mat == null and mesh != null and mesh.get_surface_count() > 0:
		mat = mesh.surface_get_material(0)
	var cnt: int = mm.instance_count if mm != null else 0
	var mesh_h: float = mesh.get_aabb().end.y if mesh != null else 0.0
	var sc_min := INF
	var sc_max := -INF
	var y_min := INF
	var y_max := -INF
	var bed_delta_min := INF
	var bed_delta_max := -INF
	var ray_delta_min := INF
	var ray_delta_max := -INF
	var surf_clear_min := INF
	var buried_under_rock := 0
	var floating_above_ray := 0
	var sample_xfs: Array = []
	for i in cnt:
		var xf: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
		var sc: Vector3 = xf.basis.get_scale().abs()
		sc_min = minf(sc_min, sc.y)
		sc_max = maxf(sc_max, sc.y)
		var o: Vector3 = xf.origin
		y_min = minf(y_min, o.y)
		y_max = maxf(y_max, o.y)
		var top_y: float = o.y + mesh_h * sc.y
		surf_clear_min = minf(surf_clear_min, wl - top_y)
		var srf: Dictionary = _ray_surface_y(space, o.x, o.z, wl)
		var bd: float = o.y - float(srf["bedY"])
		var rd: float = o.y - float(srf["rayY"])
		bed_delta_min = minf(bed_delta_min, bd)
		bed_delta_max = maxf(bed_delta_max, bd)
		ray_delta_min = minf(ray_delta_min, rd)
		ray_delta_max = maxf(ray_delta_max, rd)
		if rd < -0.25:
			buried_under_rock += 1
		if rd > 0.12:
			floating_above_ray += 1
		if i < 6:
			sample_xfs.append({
				"idx": i,
				"pos": _bare(o),
				"scale": _bare(sc),
				"bedDeltaM": snappedf(bd, 0.003),
				"rayDeltaM": snappedf(rd, 0.003),
				"rayCollider": srf["collider"],
				"topToWaterM": snappedf(wl - top_y, 0.003),
			})
	return {
		"owner": owner_label,
		"region": region,
		"name": str(mmi.name),
		"path": str(mmi.get_path()),
		"type": "MultiMeshInstance3D",
		"visible": mmi.visible,
		"visibleInTree": mmi.is_visible_in_tree(),
		"instanceCount": cnt,
		"castShadow": mmi.cast_shadow,
		"customAabb": _bare(mmi.custom_aabb.size),
		"mesh": _mesh_info(mesh),
		"material": _mat_info(mat),
		"scaleYRange": [snappedf(sc_min, 0.003), snappedf(sc_max, 0.003)] if cnt > 0 else [],
		"originYRange": [snappedf(y_min, 0.003), snappedf(y_max, 0.003)] if cnt > 0 else [],
		"bedDeltaRangeM": [snappedf(bed_delta_min, 0.003), snappedf(bed_delta_max, 0.003)] if cnt > 0 else [],
		"rayDeltaRangeM": [snappedf(ray_delta_min, 0.003), snappedf(ray_delta_max, 0.003)] if cnt > 0 else [],
		"minTopToWaterlineM": snappedf(surf_clear_min, 0.003) if cnt > 0 else null,
		"buriedUnderRockCount": buried_under_rock,
		"floatingAboveRayCount": floating_above_ray,
		"samples": sample_xfs,
	}


func _audit_all_flora_and_corals() -> Dictionary:
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var wl: float = float(reef.waterline())
	var entries: Array = []

	# 1. SEA-ART-A02 shallow reef nodes
	var a02: Node = app.worlds.sea_art_a02
	if a02 != null and a02.reef_root != null:
		for ch in a02.reef_root.get_children():
			if ch is MultiMeshInstance3D:
				entries.append(_audit_mmi("sea_art_a02", "shallow_reef", ch as MultiMeshInstance3D, space, wl))

	# 2. G26 Reef Habitat corals & flora
	var hab: Node = app.worlds.reef_habitat
	if hab != null:
		if hab.corals_root != null:
			for ch in hab.corals_root.get_children():
				if ch is MultiMeshInstance3D:
					entries.append(_audit_mmi("reef_g26_habitat", "corals", ch as MultiMeshInstance3D, space, wl))
		if hab.flora_root != null:
			for ch in hab.flora_root.get_children():
				if ch is MultiMeshInstance3D:
					entries.append(_audit_mmi("reef_g26_habitat", "flora", ch as MultiMeshInstance3D, space, wl))

	# 3. SEA-ART-A01 reef dressing root (verify hidden / replaced)
	var a01: Node = app.worlds.sea_art_a01
	var a01_nodes: Array = []
	if a01 != null and a01.get("reef_dressing_root") != null:
		for ch in a01.reef_dressing_root.get_children():
			a01_nodes.append({"name": str(ch.name), "visible": (ch as Node3D).visible if ch is Node3D else false, "class": ch.get_class()})

	# 4. Legacy reef_water.ecology MeshInstance3D summary by profile
	var legacy_by_profile: Dictionary = {}
	if reef != null and reef.ecology != null:
		for ch in reef.ecology.get_children():
			if not (ch is MeshInstance3D):
				continue
			var mi := ch as MeshInstance3D
			var mat: Material = mi.material_override
			if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
				mat = mi.mesh.surface_get_material(0)
			var prof := str(mi.mesh.surface_get_material(0).resource_name) if (mi.mesh != null and mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_material(0) != null) else "unknown"
			var key := "%s|%s" % [prof, "vis" if mi.visible else "hidden"]
			if not legacy_by_profile.has(key):
				legacy_by_profile[key] = {
					"profile": prof,
					"visible": mi.visible,
					"count": 0,
					"mesh": _mesh_info(mi.mesh),
					"material": _mat_info(mat),
					"minTopToWaterlineM": INF,
				}
			var rec: Dictionary = legacy_by_profile[key]
			rec["count"] = int(rec["count"]) + 1
			if mi.mesh != null:
				var top_y: float = mi.global_position.y + mi.mesh.get_aabb().end.y * absf(mi.global_basis.y.length())
				rec["minTopToWaterlineM"] = minf(float(rec["minTopToWaterlineM"]), wl - top_y)

	# 5. CoastWorldStream active tiles flora + G21Life seagrass
	var streamed_summary: Array = []
	var g21_sg_vis := 0
	var g21_sg_hidden := 0
	if stream != null:
		for tid: Vector2i in stream.active.keys():
			var tnode: Node3D = stream.active[tid]
			if tnode == null or not is_instance_valid(tnode):
				continue
			var near := tnode.get_node_or_null("Near")
			if near == null:
				continue
			for ch in near.get_children():
				if ch is MultiMeshInstance3D:
					var mmi := ch as MultiMeshInstance3D
					var sm := mmi.material_override as ShaderMaterial
					if sm != null and sm.shader != null and "reef_foliage" in str(sm.shader.resource_path):
						streamed_summary.append({
							"tile": [tid.x, tid.y],
							"name": str(mmi.name),
							"visible": mmi.is_visible_in_tree(),
							"instances": mmi.multimesh.instance_count if mmi.multimesh != null else 0,
							"broadFrond": bool(sm.get_shader_parameter("broad_frond")),
							"a02MeadowMode": float(sm.get_shader_parameter("a02_meadow_mode")),
							"meshName": mmi.multimesh.mesh.resource_name if (mmi.multimesh != null and mmi.multimesh.mesh != null) else "",
							"meshTris": _mesh_info(mmi.multimesh.mesh).get("tris", 0) if mmi.multimesh != null else 0,
						})
			var g21 := near.get_node_or_null("G21Life")
			if g21 != null:
				for gch in g21.get_children():
					if "seagrass" in str(gch.name).to_lower() and gch is Node3D:
						if (gch as Node3D).visible:
							g21_sg_vis += 1
						else:
							g21_sg_hidden += 1

	return {
		"waterline": wl,
		"multiMeshes": entries,
		"seaArtA01ReefDressing": a01_nodes,
		"legacyReefWaterEcology": legacy_by_profile,
		"streamedTileFlora": streamed_summary,
		"g21SeagrassVisibility": {"visible": g21_sg_vis, "hidden": g21_sg_hidden},
	}
