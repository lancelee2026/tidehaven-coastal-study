extends "../life_art_01/marine.gd"
## TE-LIFE-ART-03 Independent L2 QA Suite:
## - Actual bindings (mesh, shader, uniforms, vertex colors, custom_aabb, shadow)
## - Full 8-corner transformed AABB waterline clearance & 5-point base support audit
## - 4 protected foraging clearings (root + outer sway envelope) & all-pairs coral AABB overlap
## - Fixed-camera ON/OFF draw-call / triangle / VRAM attribution (3 vantages)
## - Real streamed tile unload -> fresh remount verification
## - Rollback matrix actual binding verification

const CAM_MEADOW_EYE := Vector3(41.2, -1.65, 9.8)
const CAM_MEADOW_LOOK := Vector3(44.2, -2.15, 7.6)
const CAM_DROPOFF_EYE := Vector3(54.8, -3.20, 12.2)
const CAM_DROPOFF_LOOK := Vector3(51.2, -3.40, 10.6)
const CAM_LAMINARIA_EYE := Vector3(36.2, -1.45, 11.5)
const CAM_LAMINARIA_LOOK := Vector3(39.5, -2.05, 10.8)

var _rec_active := false
var _rec_label := ""
var _rec_count := 0
var _rec_last_ms := 0
var _rec_interval_ms := 83


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["lifeArt03FlagOff"] = args.has("--no-life-art-03")
	manifest["seaArtA02FlagOff"] = args.has("--no-sea-art-a02")
	manifest["la03FloraFlagOff"] = args.has("--no-la03-flora")
	manifest["la03CoralFlagOff"] = args.has("--no-la03-coral")
	manifest["lifeArt03Enabled"] = (app.get("life_art_03_enabled") == true)
	var a02: Node = app.worlds.sea_art_a02
	var a02_mounted: bool = a02 != null and is_instance_valid(a02)
	var expect_la03: bool = bool(manifest.get("g34cEnabled", false)) and a02_mounted and not args.has("--no-life-art-03")
	if manifest["lifeArt03Enabled"] != expect_la03:
		errors.append("LIFE_ART_03_FLAG_MISMATCH")
	manifest["qaIndependentHarness"] = "life_art_03/qa_suite.gd"
	return errors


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
	var now := Time.get_ticks_msec()
	if not _rec_active or now - _rec_last_ms < _rec_interval_ms:
		return
	_rec_last_ms = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("%s-%04d.jpg" % [_rec_label, _rec_count]), 0.82) == OK:
		_rec_count += 1


func _inspect_material(mat: Material) -> Dictionary:
	if mat == null:
		return {"class": "null", "shader": null}
	var out: Dictionary = {"class": mat.get_class(), "shader": null}
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		out["shader"] = sm.shader.resource_path if sm.shader != null else null
		for p: String in ["la03_flora_mode", "la03_coral_mode", "a02_meadow_mode", "broad_frond", "blade_height", "plate_mode"]:
			var v: Variant = sm.get_shader_parameter(p)
			if v != null:
				out[p] = v
	return out


func _inspect_mesh(mesh: Mesh) -> Dictionary:
	if mesh == null:
		return {"present": false}
	var surf_cnt := mesh.get_surface_count()
	var total_tris := 0
	var has_vcol := false
	for s in surf_cnt:
		var arrs := mesh.surface_get_arrays(s)
		if arrs.size() > Mesh.ARRAY_INDEX and arrs[Mesh.ARRAY_INDEX] != null:
			total_tris += (arrs[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		elif arrs.size() > Mesh.ARRAY_VERTEX and arrs[Mesh.ARRAY_VERTEX] != null:
			total_tris += (arrs[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		if arrs.size() > Mesh.ARRAY_COLOR and arrs[Mesh.ARRAY_COLOR] != null:
			if (arrs[Mesh.ARRAY_COLOR] as PackedColorArray).size() > 0:
				has_vcol = true
	var aabb := mesh.get_aabb()
	return {
		"present": true,
		"resourceName": mesh.resource_name,
		"surfaces": surf_cnt,
		"tris": total_tris,
		"hasVertexColors": has_vcol,
		"aabbPos": _bare(aabb.position),
		"aabbSize": _bare(aabb.size),
	}


func _inspect_mmi(mmi: MultiMeshInstance3D) -> Dictionary:
	if mmi == null or not is_instance_valid(mmi) or mmi.multimesh == null:
		return {"present": false}
	var mat: Material = mmi.material_override
	if mat == null and mmi.multimesh.mesh != null and mmi.multimesh.mesh.get_surface_count() > 0:
		mat = mmi.multimesh.mesh.surface_get_material(0)
	return {
		"present": true,
		"name": str(mmi.name),
		"visible": mmi.is_visible_in_tree(),
		"count": mmi.multimesh.instance_count,
		"castShadow": int(mmi.cast_shadow),
		"customAabbPos": _bare(mmi.custom_aabb.position),
		"customAabbSize": _bare(mmi.custom_aabb.size),
		"mesh": _inspect_mesh(mmi.multimesh.mesh),
		"material": _inspect_material(mat),
	}


func _transformed_aabb(xf: Transform3D, local_aabb: AABB) -> AABB:
	var p := local_aabb.position
	var s := local_aabb.size
	var corners: Array[Vector3] = [
		Vector3(p.x, p.y, p.z),
		Vector3(p.x + s.x, p.y, p.z),
		Vector3(p.x, p.y + s.y, p.z),
		Vector3(p.x, p.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z),
		Vector3(p.x + s.x, p.y, p.z + s.z),
		Vector3(p.x, p.y + s.y, p.z + s.z),
		Vector3(p.x + s.x, p.y + s.y, p.z + s.z),
	]
	var w0: Vector3 = xf * corners[0]
	var mn := w0
	var mx := w0
	for ci in range(1, corners.size()):
		var wc: Vector3 = xf * corners[ci]
		mn = Vector3(minf(mn.x, wc.x), minf(mn.y, wc.y), minf(mn.z, wc.z))
		mx = Vector3(maxf(mx.x, wc.x), maxf(mx.y, wc.y), maxf(mx.z, wc.z))
	return AABB(mn, mx - mn)


func _ray_surface_y(space: PhysicsDirectSpaceState3D, wx: float, wz: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, reef.waterline() + 0.05, wz), Vector3(wx, -25.0, wz), 1 | 2)
	ray.collide_with_areas = false
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return -25.0
	return float(hit["position"].y)


func _audit_mmi_geometry(mmi: MultiMeshInstance3D, space: PhysicsDirectSpaceState3D, base_r: float, sway_y_margin: float) -> Dictionary:
	if mmi == null or not is_instance_valid(mmi) or mmi.multimesh == null or mmi.multimesh.mesh == null:
		return {"present": false}
	var mm: MultiMesh = mmi.multimesh
	var local_aabb := mm.mesh.get_aabb()
	var base_xf := mmi.global_transform
	var center_buried := 0
	var center_floating := 0
	var edge_overhang := 0
	var min_wl_clear := 999.0
	var min_center_dz := 999.0
	var max_center_dz := -999.0
	var world_aabbs: Array = []
	var positions: Array = []

	for i in mm.instance_count:
		var xf := base_xf * mm.get_instance_transform(i)
		var wa := _transformed_aabb(xf, local_aabb)
		world_aabbs.append(wa)
		var o := xf.origin
		positions.append([snappedf(o.x, 0.005), snappedf(o.y, 0.005), snappedf(o.z, 0.005)])
		var surf_y: float = reef.sample_surface_y(o.x, o.z, 2.0)
		var wl_clear: float = surf_y - (wa.position.y + wa.size.y + sway_y_margin)
		min_wl_clear = minf(min_wl_clear, wl_clear)

		var c_ray := _ray_surface_y(space, o.x, o.z)
		var dz := o.y - c_ray
		min_center_dz = minf(min_center_dz, dz)
		max_center_dz = maxf(max_center_dz, dz)
		if dz < -0.25:
			center_buried += 1
		elif dz > 0.12:
			center_floating += 1

		# 4 perimeter base support probes
		var perim_diffs: Array[float] = []
		for off: Vector2 in [Vector2(base_r, 0), Vector2(-base_r, 0), Vector2(0, base_r), Vector2(0, -base_r)]:
			var pr := _ray_surface_y(space, o.x + off.x, o.z + off.y)
			perim_diffs.append(o.y - pr)
		var p_span := maxf(maxf(perim_diffs[0], perim_diffs[1]), maxf(perim_diffs[2], perim_diffs[3])) - minf(minf(perim_diffs[0], perim_diffs[1]), minf(perim_diffs[2], perim_diffs[3]))
		if p_span > 0.35:
			edge_overhang += 1

	return {
		"present": true,
		"count": mm.instance_count,
		"centerBuriedLtNeg025": center_buried,
		"centerFloatingGt012": center_floating,
		"perimeterSlopeOverhangGt035": edge_overhang,
		"centerDzRangeM": [snappedf(min_center_dz, 0.003), snappedf(max_center_dz, 0.003)],
		"minFullEnvelopeWaterlineClearM": snappedf(min_wl_clear, 0.003),
		"positions": positions,
		"worldAabbs": world_aabbs,
	}


func _capture_fixed_cam_metrics(label: String, eye: Vector3, look: Vector3, photo_name: String) -> Dictionary:
	await _survey_move(eye, look)
	await _pause(0.8)
	var dcs: Array[int] = []
	var tris: Array[int] = []
	var vrams: Array[float] = []
	var nodes_end := 0
	var res_end := 0
	for _k in 6:
		await process_frame
		dcs.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		tris.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		vrams.append(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0)
		nodes_end = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		res_end = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	dcs.sort()
	tris.sort()
	var photo_ok := false
	if photo_name != "":
		photo_ok = await _photo(photo_name)
	return {
		"label": label,
		"cameraKind": "REAL_PLAYER_CAMERA_FIXED_DIAGNOSTIC",
		"eye": _bare(eye),
		"look": _bare(look),
		"drawCallsMedian": dcs[dcs.size() / 2],
		"drawCallsMax": dcs[-1],
		"trianglesMedian": tris[tris.size() / 2],
		"trianglesMax": tris[-1],
		"vramMiB": snappedf(vrams[-1], 0.02),
		"nodeCount": nodes_end,
		"resourceCount": res_end,
		"photo": photo_name if photo_ok else "",
	}


func _inspect_stream_tiles() -> Dictionary:
	var tiles := {}
	if stream == null or not is_instance_valid(stream):
		return tiles
	for k in stream.active:
		var tnode: Node = stream.active[k]
		if tnode == null or not is_instance_valid(tnode):
			continue
		var flora_list: Array = []
		for ch in tnode.get_children():
			if ch is MultiMeshInstance3D:
				var mmi := ch as MultiMeshInstance3D
				var nm := str(mmi.name).to_lower()
				if nm.contains("grass") or nm.contains("kelp") or nm.contains("flora") or (mmi.multimesh != null and mmi.multimesh.mesh != null and str(mmi.multimesh.mesh.resource_name).to_lower().contains("la03")):
					flora_list.append(_inspect_mmi(mmi))
		if not flora_list.is_empty():
			tiles[str(k)] = {"tileNode": str(tnode.name), "flora": flora_list}
	return tiles


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration if app.worlds.sea_art_a03 != null else null
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	var tag := _arg("--la03-tag", "qa_on")
	_data["tag"] = tag
	var only := _arg("--la03-only", "all")

	await _survey_move(CAM_MEADOW_EYE, CAM_MEADOW_LOOK)
	await _pause(1.2)

	if only == "flags":
		_data["flagAudit"] = _collect_bindings_summary()
		_write_report()
		return

	# 1. Actual bindings & geometry/envelope audit
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	_data["bindings"] = _collect_bindings_summary()
	_data["geometryAudit"] = _run_geometry_audit(space)

	# 2. Fixed-camera ON/OFF resource attribution (3 vantages)
	var fixed_cams: Array = []
	fixed_cams.append(await _capture_fixed_cam_metrics("meadow_coral", CAM_MEADOW_EYE, CAM_MEADOW_LOOK, "la03-qa-%s-meadow" % tag))
	fixed_cams.append(await _capture_fixed_cam_metrics("laminaria_shallow", CAM_LAMINARIA_EYE, CAM_LAMINARIA_LOOK, "la03-qa-%s-laminaria" % tag))
	fixed_cams.append(await _capture_fixed_cam_metrics("dropoff_kelp", CAM_DROPOFF_EYE, CAM_DROPOFF_LOOK, "la03-qa-%s-dropoff" % tag))
	_data["fixedCameraAttribution"] = fixed_cams

	# 3. Dynamic clips (15s meadow seagrass & 15s dropoff kelp) on qa_on
	if tag == "qa_on":
		await _survey_move(CAM_MEADOW_EYE, CAM_MEADOW_LOOK)
		await _pause(0.5)
		_start_clip("qa_meadow_on", 83)
		await _pause(15.2)
		var m_frames := _stop_clip()

		await _survey_move(CAM_DROPOFF_EYE, CAM_DROPOFF_LOOK)
		await _pause(0.5)
		_start_clip("qa_dropoff_on", 83)
		await _pause(15.2)
		var k_frames := _stop_clip()
		_data["dynamicClips"] = {"meadowFrames": m_frames, "dropoffFrames": k_frames}

		# 4. Real streamed tile unload -> fresh remount verification
		_set_marker("la03_qa_stream_reload")
		await _survey_move(CAM_MEADOW_EYE, CAM_MEADOW_LOOK)
		await _pause(1.0)
		var tiles_before := _inspect_stream_tiles()
		var a02: Node = app.worlds.sea_art_a02
		var sum_before: Dictionary = a02.summary.duplicate(true) if (a02 != null and is_instance_valid(a02)) else {}
		# Move far to town so coast_stream genuinely unloads reef tiles
		await _survey_move(Vector3(-25.0, 8.0, -210.0), Vector3(-25.0, 8.0, -200.0))
		await _pause(2.5)
		var active_keys_away: Array = []
		for k in stream.active:
			active_keys_away.append(str(k))
		var unloaded_count := 0
		for k in tiles_before:
			if not active_keys_away.has(k):
				unloaded_count += 1
		# Return to reef and wait for fresh tile mount
		await _survey_move(CAM_MEADOW_EYE, CAM_MEADOW_LOOK)
		await _pause(2.5)
		var tiles_after := _inspect_stream_tiles()
		var sum_after: Dictionary = a02.summary.duplicate(true) if (a02 != null and is_instance_valid(a02)) else {}
		var remounted_upgraded := 0
		for k in tiles_before:
			if not active_keys_away.has(k) and tiles_after.has(k):
				remounted_upgraded += 1
		_data["streamTileReload"] = {
			"tilesBeforeCount": tiles_before.size(),
			"tilesUnloadedWhenInTown": unloaded_count,
			"tilesRemountedWithLa03": remounted_upgraded,
			"summaryStreamedUpgradedBefore": int(sum_before.get("streamedTilesUpgraded", 0)),
			"summaryStreamedUpgradedAfter": int(sum_after.get("streamedTilesUpgraded", 0)),
			"sampleTileBefore": tiles_before.values()[0] if not tiles_before.is_empty() else null,
			"sampleTileAfter": tiles_after.values()[0] if not tiles_after.is_empty() else null,
		}

	_write_report()


func _collect_bindings_summary() -> Dictionary:
	var a02: Node = app.worlds.sea_art_a02
	var g26: Node = app.worlds.reef_habitat
	var out: Dictionary = {
		"g34cEnabled": app.g34c_enabled,
		"seaArtA02Mounted": a02 != null and is_instance_valid(a02),
		"lifeArt01Bound": app.worlds.sea_art_a03.get("life_art_01_bound") if app.worlds.sea_art_a03 != null else {},
		"lifeArt02Enabled": app.life_art_02_enabled,
		"lifeArt03Enabled": app.life_art_03_enabled,
		"a02Summary": a02.summary.duplicate(true) if (a02 != null and is_instance_valid(a02)) else {},
		"a02MultiMeshes": {},
		"g26MultiMeshes": {},
		"legacyEcologyKelpCount": 0,
		"streamTilesWithFlora": _inspect_stream_tiles().size(),
	}
	if a02 != null and is_instance_valid(a02):
		var rr: Node3D = a02.get("reef_root")
		if rr != null and is_instance_valid(rr):
			for ch in rr.get_children():
				if ch is MultiMeshInstance3D:
					out["a02MultiMeshes"][str(ch.name)] = _inspect_mmi(ch as MultiMeshInstance3D)
	if g26 != null and is_instance_valid(g26):
		for rel: String in ["G26Flora/DropoffKelp", "G26Corals/BranchingCorals", "G26Corals/MassiveCorals"]:
			var n: Node = g26.get_node_or_null(rel)
			if n is MultiMeshInstance3D:
				out["g26MultiMeshes"][rel] = _inspect_mmi(n as MultiMeshInstance3D)
	if reef != null and reef.get("ecology_root") != null:
		var er: Node = reef.get("ecology_root")
		var k_cnt := 0
		for ch in er.get_children():
			if ch is MeshInstance3D and str(ch.name).to_lower().contains("kelp"):
				k_cnt += 1
		out["legacyEcologyKelpCount"] = k_cnt
	return out


func _run_geometry_audit(space: PhysicsDirectSpaceState3D) -> Dictionary:
	var a02: Node = app.worlds.sea_art_a02
	var g26: Node = app.worlds.reef_habitat
	var groups: Dictionary = {}
	var sg_positions: Array = []
	var brain_aabbs: Array = []
	var plate_aabbs: Array = []

	if a02 != null and is_instance_valid(a02):
		var rr: Node3D = a02.get("reef_root")
		if rr != null and is_instance_valid(rr):
			for nm: String in ["A02SeagrassCore", "A02SeagrassMid", "A02SeagrassEdge"]:
				var mmi := rr.find_child(nm, false, false) as MultiMeshInstance3D
				var res := _audit_mmi_geometry(mmi, space, 0.28, 0.08)
				for p in res.get("positions", []):
					sg_positions.append({"group": nm, "pos": p})
				res.erase("worldAabbs")
				groups[nm] = res
			var bm := rr.find_child("A02BrainCoralBoulders", false, false) as MultiMeshInstance3D
			var bres := _audit_mmi_geometry(bm, space, 0.45, 0.0)
			brain_aabbs = bres.get("worldAabbs", [])
			bres.erase("worldAabbs")
			groups["A02BrainCoralBoulders"] = bres
			var pm := rr.find_child("A02PlateCoralShelves", false, false) as MultiMeshInstance3D
			var pres := _audit_mmi_geometry(pm, space, 0.45, 0.0)
			plate_aabbs = pres.get("worldAabbs", [])
			pres.erase("worldAabbs")
			groups["A02PlateCoralShelves"] = pres
	if g26 != null and is_instance_valid(g26):
		var dk := g26.get_node_or_null("G26Flora/DropoffKelp") as MultiMeshInstance3D
		var dres := _audit_mmi_geometry(dk, space, 0.35, 0.15)
		dres.erase("worldAabbs")
		groups["DropoffKelp"] = dres

	# Check 4 protected foraging clearings against BOTH root center AND outer blade/sway radius (+0.35m)
	var clearings_out: Array = []
	if a02 != null and is_instance_valid(a02) and a02.get("_la03_protected_sand") != null:
		var ps_arr: Array = a02.get("_la03_protected_sand")
		for ci in ps_arr.size():
			var ps: Vector3 = ps_arr[ci]
			var center_inside := 0
			var outer_sway_inside := 0
			var min_dist := 999.0
			for item in sg_positions:
				var pos: Array = item["pos"]
				var d := Vector2(float(pos[0]) - ps.x, float(pos[2]) - ps.y).length()
				min_dist = minf(min_dist, d)
				if d < ps.z:
					center_inside += 1
				if d < ps.z + 0.35:
					outer_sway_inside += 1
			clearings_out.append({
				"idx": ci,
				"centerXZ": [ps.x, ps.y],
				"radiusM": ps.z,
				"minTuftDistM": snappedf(min_dist, 0.003),
				"rootCentersInside": center_inside,
				"outerSwayInsideRadiusPlus035m": outer_sway_inside,
			})

	# Check all-pairs coral AABB overlap (Brain vs Plate, Brain vs Brain, Plate vs Plate)
	var overlaps: Array = []
	for bi in brain_aabbs.size():
		var ba: AABB = brain_aabbs[bi]
		for pi in plate_aabbs.size():
			var pa: AABB = plate_aabbs[pi]
			if ba.intersects(pa):
				var inter := ba.intersection(pa)
				overlaps.append({"pair": "brain_%d_vs_plate_%d" % [bi, pi], "overlapSize": _bare(inter.size)})
	for i in brain_aabbs.size():
		for j in range(i + 1, brain_aabbs.size()):
			if (brain_aabbs[i] as AABB).intersects(brain_aabbs[j] as AABB):
				var inter := (brain_aabbs[i] as AABB).intersection(brain_aabbs[j] as AABB)
				overlaps.append({"pair": "brain_%d_vs_brain_%d" % [i, j], "overlapSize": _bare(inter.size)})
	for i in plate_aabbs.size():
		for j in range(i + 1, plate_aabbs.size()):
			if (plate_aabbs[i] as AABB).intersects(plate_aabbs[j] as AABB):
				var inter := (plate_aabbs[i] as AABB).intersection(plate_aabbs[j] as AABB)
				overlaps.append({"pair": "plate_%d_vs_plate_%d" % [i, j], "overlapSize": _bare(inter.size)})

	return {
		"groups": groups,
		"foragingClearings": clearings_out,
		"coralAabbOverlaps": overlaps,
	}
