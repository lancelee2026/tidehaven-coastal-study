extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01-ROLLBACK Independent L2 Targeted QA Runner
## Single supervised production-default process (NO --no-perf-render-01* flags,
## NO formal 45s/30s perf windows, NO SDFGI disable, NO L3 sampling, NO full shore-loop repeat):
##   - QA-A: Offshore/boundary town & NorthHeadlandUpland visibility + z=-22 round-trip + screen projection + S2-A indoor budget
##   - QA-B: Shallow water (39.5, 0.35/0.44, 11.0) G21Life, live crabs (tree + screen frustum), Near shadows + vertical dive/rise & wl+1.80 budget
##   - QA-C: Independent node-identity & load-time material semantics GI audit (433 cottage_glb_root + 4 reparented cottage_front_door_Hinge = 437/437 + 12 OutdoorsA8 MultiMeshes) + true indoor day/rain-night lighting
##   - QA-D: Isolated /tmp C-slot real F5 -> native player state mutation (movement + yaw) -> real F9 restoration verification + live pre/post F9 GI sampling + R02 default ON contract

var _qa_last_thermal := 0
var _gi_ref: Dictionary = {}


func _load_gi_reference() -> Dictionary:
	var ref_path := ProjectSettings.globalize_path("res://").path_join("../handoff/evidence/perf-render-01-rollback-qa/qa0-static-and-gi-reference.json").simplify_path()
	if not FileAccess.file_exists(ref_path):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(ref_path))
	if parsed is Dictionary:
		return parsed.get("independentGiReference", {})
	return {}


func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = float(sm.get_shader_parameter("s2b_optics_weight")) if sm != null else -1.0
	m["waveWeight"] = float(sm.get_shader_parameter("s2b_fft_weight")) if sm != null else -1.0
	m["oaWeight"] = float(sm.get_shader_parameter("oa01_optics_weight")) if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["energyOptEnabled"] = app.worlds.energy_opt_enabled
	m["removedSymbolsAbsent"] = {
		"worldsPerfVisPropAbsent": app.worlds.get("perf_render_01_vis_enabled") == null,
		"worldsPerfGiPropAbsent": app.worlds.get("perf_render_01_gi_enabled") == null,
		"worldsOffshoreCullPropAbsent": app.worlds.get("_perf_offshore_town_cull") == null,
		"worldsRuntimeToggleMethodAbsent": not app.worlds.has_method("set_perf_render_01_runtime"),
		"libraryPerfGiPropAbsent": app.library.get("perf_render_01_gi_enabled") == null,
		"libraryDemotedArrayAbsent": app.library.get("_perf_gi_demoted_meshes") == null,
		"libraryRuntimeToggleMethodAbsent": not app.library.has_method("set_perf_render_01_gi_runtime"),
		"reefPerfVisPropAbsent": (app.worlds.reef_water.get("perf_render_01_vis_enabled") == null) if app.worlds.reef_water != null else false,
		"streamPerfVisPropAbsent": (app.worlds.reef_water.g20_stream.get("perf_render_01_vis_enabled") == null) if (app.worlds.reef_water != null and app.worlds.reef_water.g20_stream != null) else false,
	}
	var all_absent: bool = not m["removedSymbolsAbsent"].values().has(false)
	if not all_absent:
		errors.append("QA_ROLLBACK_RESIDUAL_CANDIDATE_SYMBOLS")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("QA_RB_RUNTIME_MISMATCH")
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader":
		errors.append("QA_RB_SHADER_MISMATCH")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("QA_RB_DISPLAY_MISMATCH")
	return errors


func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _qa_last_thermal + 1000:
		_qa_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "QA_RB_HOST_THERMAL"
	super._check_abort()


func _align_clean_logger_exit() -> void:
	if not _expected_telemetry:
		return
	var deadline := Time.get_ticks_msec() + 5500
	while Time.get_ticks_msec() < deadline:
		var h: Dictionary = _host_now()
		var age := Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
		if age >= 3.7 and age <= 4.6:
			break
		await _pause(0.15)


func _gi_mode_str(gm: int) -> String:
	if gm == GeometryInstance3D.GI_MODE_STATIC:
		return "STATIC"
	if gm == GeometryInstance3D.GI_MODE_DYNAMIC:
		return "DYNAMIC"
	return "DISABLED"


func _collect_meshes_by_identity(node: Node, mount_bucket: String, expected_by_name: Dictionary, expected_reason: Dictionary, out: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var actual_gi := _gi_mode_str(mi.gi_mode)
		var bucket: Dictionary = out[mount_bucket]
		bucket["total"] = int(bucket["total"]) + 1
		bucket[actual_gi] = int(bucket[actual_gi]) + 1

		var seen: Dictionary = out["seenNames"]
		seen[mi.name] = {"giMode": actual_gi, "mountParent": mount_bucket, "castShadow": mi.cast_shadow, "visible": mi.visible}

		if expected_by_name.has(mi.name):
			var exp_gi: String = str(expected_by_name[mi.name])
			var reason: String = str(expected_reason.get(mi.name, "unknown"))
			var by_reason: Dictionary = out["bySemanticReason"]
			if not by_reason.has(reason):
				by_reason[reason] = {"total": 0, "matched": 0, "STATIC": 0, "DYNAMIC": 0, "DISABLED": 0}
			var r: Dictionary = by_reason[reason]
			r["total"] = int(r["total"]) + 1
			r[actual_gi] = int(r[actual_gi]) + 1
			if actual_gi == exp_gi:
				r["matched"] = int(r["matched"]) + 1
				out["matchedByIdentityCount"] = int(out["matchedByIdentityCount"]) + 1
			else:
				(out["mismatches"] as Array).append({
					"name": mi.name,
					"mountParent": mount_bucket,
					"expected": exp_gi,
					"actual": actual_gi,
					"semanticReason": reason,
				})
		else:
			(out["unrecognizedNodes"] as Array).append({
				"name": mi.name,
				"mountParent": mount_bucket,
				"actual": actual_gi,
			})
	for ch in node.get_children():
		_collect_meshes_by_identity(ch, mount_bucket, expected_by_name, expected_reason, out)


func _independent_gi_audit() -> Dictionary:
	var expected_by_name: Dictionary = _gi_ref.get("expectedByNodeName", {})
	var expected_reason: Dictionary = _gi_ref.get("expectedReasonByNodeName", {})
	var critical_ref: Array = _gi_ref.get("criticalOccluders", [])

	var out := {
		"referenceLoaded": not expected_by_name.is_empty(),
		"referenceTotalMeshes": expected_by_name.size(),
		"cottage_glb_root": {"total": 0, "STATIC": 0, "DYNAMIC": 0, "DISABLED": 0},
		"cottage_front_door_Hinge": {"total": 0, "STATIC": 0, "DYNAMIC": 0, "DISABLED": 0},
		"bySemanticReason": {},
		"matchedByIdentityCount": 0,
		"mismatches": [],
		"unrecognizedNodes": [],
		"seenNames": {},
	}

	if app.worlds.cottage_glb_root != null and is_instance_valid(app.worlds.cottage_glb_root):
		_collect_meshes_by_identity(app.worlds.cottage_glb_root, "cottage_glb_root", expected_by_name, expected_reason, out)
		var bld_root: Node = app.worlds.cottage_glb_root.get_parent()
		if bld_root != null and is_instance_valid(bld_root):
			var hinge: Node = bld_root.get_node_or_null("cottage_front_door_Hinge")
			if hinge != null and is_instance_valid(hinge):
				_collect_meshes_by_identity(hinge, "cottage_front_door_Hinge", expected_by_name, expected_reason, out)

	var seen: Dictionary = out["seenNames"]
	var missing_from_live: Array = []
	for exp_name in expected_by_name.keys():
		if not seen.has(exp_name):
			missing_from_live.append(exp_name)

	var critical_results: Array = []
	var critical_all_static := true
	for cref in critical_ref:
		var cname: String = str(cref.get("name", ""))
		var found: bool = seen.has(cname)
		var actual_gi: String = str(seen[cname].get("giMode", "MISSING")) if found else "MISSING"
		var actual_parent: String = str(seen[cname].get("mountParent", "MISSING")) if found else "MISSING"
		var ok: bool = found and actual_gi == "STATIC"
		if not ok:
			critical_all_static = false
		critical_results.append({
			"name": cname,
			"expectedParent": str(cref.get("mountParent", "")),
			"actualParent": actual_parent,
			"expectedGiMode": "STATIC",
			"actualGiMode": actual_gi,
			"castShadow": int(seen[cname].get("castShadow", -1)) if found else -1,
			"matched": ok,
		})

	var mm_list: Array = []
	var mm_total_inst := 0
	var mm_static := 0
	var mm_dynamic := 0
	var rock_step_static := 0
	if app.worlds.cottage_outdoors_node != null and is_instance_valid(app.worlds.cottage_outdoors_node):
		for ch in app.worlds.cottage_outdoors_node.get_children():
			if ch is MultiMeshInstance3D:
				var mmi: MultiMeshInstance3D = ch
				var cnt: int = mmi.multimesh.instance_count if mmi.multimesh != null else 0
				mm_total_inst += cnt
				var gm := _gi_mode_str(mmi.gi_mode)
				if mmi.gi_mode == GeometryInstance3D.GI_MODE_STATIC:
					mm_static += 1
					if mmi.name in ["A8_MM_steps", "A8_MM_ledge", "A8_MM_weathered"]:
						rock_step_static += cnt
				elif mmi.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC:
					mm_dynamic += 1
				mm_list.append({
					"name": mmi.name,
					"instances": cnt,
					"giMode": gm,
					"castShadow": mmi.cast_shadow,
					"visible": mmi.visible,
				})

	var env: Environment = app.lighting.env_res
	var combined_total := int(out["cottage_glb_root"]["total"]) + int(out["cottage_front_door_Hinge"]["total"])
	var combined_static := int(out["cottage_glb_root"]["STATIC"]) + int(out["cottage_front_door_Hinge"]["STATIC"])
	var combined_dynamic := int(out["cottage_glb_root"]["DYNAMIC"]) + int(out["cottage_front_door_Hinge"]["DYNAMIC"])
	var combined_disabled := int(out["cottage_glb_root"]["DISABLED"]) + int(out["cottage_front_door_Hinge"]["DISABLED"])

	var identity_exact: bool = (
		bool(out["referenceLoaded"])
		and combined_total == int(out["referenceTotalMeshes"])
		and int(out["matchedByIdentityCount"]) == int(out["referenceTotalMeshes"])
		and (out["mismatches"] as Array).is_empty()
		and missing_from_live.is_empty()
		and critical_all_static
		and critical_results.size() == 21
		and mm_list.size() == 12
		and mm_static == 12
		and mm_dynamic == 0
		and mm_total_inst == 1587
		and rock_step_static == 153
		and env.sdfgi_enabled
		and env.sdfgi_use_occlusion
		and env.sdfgi_cascades == 3
		and absf(env.sdfgi_min_cell_size - 0.14) < 0.002
	)

	return {
		"referenceLoaded": out["referenceLoaded"],
		"referenceTotalMeshes": out["referenceTotalMeshes"],
		"cottageGlbRootCounts": out["cottage_glb_root"],
		"frontDoorHingeCounts": out["cottage_front_door_Hinge"],
		"combinedCottageCounts": {
			"total": combined_total,
			"STATIC": combined_static,
			"DYNAMIC": combined_dynamic,
			"DISABLED": combined_disabled,
		},
		"bySemanticReason": out["bySemanticReason"],
		"matchedByIdentityCount": out["matchedByIdentityCount"],
		"mismatches": out["mismatches"],
		"missingFromLive": missing_from_live,
		"unrecognizedNodesCount": (out["unrecognizedNodes"] as Array).size(),
		"unrecognizedNodesSample": (out["unrecognizedNodes"] as Array).slice(0, 10),
		"criticalOccludersCount": critical_results.size(),
		"criticalOccludersAllStatic": critical_all_static,
		"criticalOccluders": critical_results,
		"outdoorsMultiMeshCount": mm_list.size(),
		"outdoorsTotalInstances": mm_total_inst,
		"outdoorsStaticCount": mm_static,
		"outdoorsDynamicCount": mm_dynamic,
		"outdoorsRockStepStaticInstances": rock_step_static,
		"outdoorsMultiMeshes": mm_list,
		"sdfgiContract": {
			"giMode": app.lighting.gi_mode,
			"sdfgiEnabled": env.sdfgi_enabled,
			"sdfgiCascades": env.sdfgi_cascades,
			"sdfgiMinCellSize": snappedf(env.sdfgi_min_cell_size, 0.001),
			"sdfgiBounceFeedback": snappedf(env.sdfgi_bounce_feedback, 0.001),
			"sdfgiEnergy": snappedf(env.sdfgi_energy, 0.001),
			"sdfgiUseOcclusion": env.sdfgi_use_occlusion,
			"sdfgiReadSkyLight": env.sdfgi_read_sky_light,
		},
		"identityExactPass": identity_exact,
	}


func _vis_state_snapshot(tag: String) -> Dictionary:
	var bld_vis := {}
	var bld_hidden_ids: Array = []
	for b in app.worlds.mounted_buildings:
		var bid := str(b.get("id", ""))
		var bnode: Node3D = b.get("node", null)
		var v := bnode != null and is_instance_valid(bnode) and bnode.visible
		bld_vis[bid] = v
		if not v:
			bld_hidden_ids.append(bid)

	var sb_culled: Array = []
	var sb_visible: Array = []
	if app.worlds.space_budget != null and is_instance_valid(app.worlds.space_budget):
		for aid: String in app.worlds.space_budget.areas.keys():
			var fr: Node3D = app.worlds.space_budget.areas[aid].get("frame", null)
			if fr != null and is_instance_valid(fr) and fr.visible:
				sb_visible.append(aid)
			else:
				sb_culled.append(aid)

	var town_prod_vis := 0
	var town_prod_hid := 0
	var town_prod_in_frustum := 0
	var upland_vis := false
	var upland_children_vis := 0
	var upland_children_total := 0
	var town_root_vis := false
	if app.worlds.town != null and is_instance_valid(app.worlds.town):
		town_root_vis = app.worlds.town.visible
		if app.worlds.town.upland != null and is_instance_valid(app.worlds.town.upland):
			upland_vis = app.worlds.town.upland.visible and app.worlds.town.upland.is_visible_in_tree()
			for uch in app.worlds.town.upland.get_children():
				if uch is Node3D:
					upland_children_total += 1
					if uch.visible and uch.is_visible_in_tree():
						upland_children_vis += 1
		for pid in app.worlds.town.production_buildings.keys():
			var pn: Node3D = app.worlds.town.production_buildings[pid].get("node", null)
			if pn != null and is_instance_valid(pn) and pn.visible and pn.is_visible_in_tree():
				town_prod_vis += 1
				if cam.is_position_in_frustum(pn.global_position):
					town_prod_in_frustum += 1
			else:
				town_prod_hid += 1

	var near_tiles_count := 0
	var near_mesh_shadow_on := 0
	var near_mesh_shadow_off := 0
	var near_g21_vis := 0
	var near_g21_hid := 0
	var shallow_tile_01 := {}
	var deep_hidden_count := 0
	var shallow_visible_count := 0
	for id: Vector2i in stream.active.keys():
		var tnode: MeshInstance3D = stream.active[id]
		var max_y: float = float(stream.tile_max_y.get(id, 0.0))
		if not tnode.visible:
			deep_hidden_count += 1
		else:
			shallow_visible_count += 1
		var detail := tnode.get_node_or_null("Near")
		if detail != null:
			near_tiles_count += 1
			var tile_sh_on := 0
			var tile_sh_off := 0
			var g21_vis := false
			var g21_exists := false
			for ch in detail.get_children():
				if ch is MeshInstance3D:
					if ch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						near_mesh_shadow_on += 1
						tile_sh_on += 1
					else:
						near_mesh_shadow_off += 1
						tile_sh_off += 1
				elif ch.name == "G21Life":
					g21_exists = true
					g21_vis = ch.visible and ch.is_visible_in_tree()
					if g21_vis:
						near_g21_vis += 1
					else:
						near_g21_hid += 1
			if id == Vector2i(0, 1):
				var entry: Dictionary = stream.g21_tile_life.get(id, {})
				var sg = entry.get("seagrass", null)
				var crabs_arr: Array = entry.get("crabs", [])
				var crabs_vis := 0
				var crabs_frustum := 0
				for cr in crabs_arr:
					if cr is Node3D and is_instance_valid(cr) and cr.is_visible_in_tree():
						crabs_vis += 1
						if cam.is_position_in_frustum(cr.global_position):
							crabs_frustum += 1
				shallow_tile_01 = {
					"tileId": "0:1",
					"tileVisible": tnode.visible,
					"tileMaxY": snappedf(max_y, 0.001),
					"g21NodeExists": g21_exists,
					"g21NodeVisible": g21_vis,
					"crabsCount": crabs_arr.size(),
					"crabsVisibleInTree": crabs_vis,
					"crabsInCameraFrustum": crabs_frustum,
					"jelliesCount": entry.get("jellies", []).size(),
					"seagrassPresent": sg != null and is_instance_valid(sg),
					"seagrassVisibleInTree": sg != null and is_instance_valid(sg) and sg.is_visible_in_tree(),
					"nearMeshShadowOn": tile_sh_on,
					"nearMeshShadowOff": tile_sh_off,
				}

	return {
		"tag": tag,
		"eye": _bare(cam.global_position),
		"feet": _bare(pilot.global_position),
		"waterMode": pilot.water_mode,
		"indoors": app.worlds.is_player_indoors(cam.global_position),
		"waterBlend": snappedf(reef.water_blend, 0.001),
		"waterline": snappedf(reef.waterline(), 0.001),
		"farTownCull": app.worlds._energy_far_town_cull,
		"submergedCull": app.worlds._energy_submerged_cull,
		"aboveWaterFar": stream._above_water_far,
		"dryInland": stream._dry_inland,
		"daylightOutcropShadows": stream._daylight_outcrop_shadows,
		"activeTiles": stream.active.size(),
		"visibleTiles": stream.visible_tiles_count,
		"deepHiddenTiles": deep_hidden_count,
		"shallowVisibleTiles": shallow_visible_count,
		"readyAtFeet": stream.ready_at_world(pilot.global_position),
		"nearTilesCount": near_tiles_count,
		"nearMeshShadowOn": near_mesh_shadow_on,
		"nearMeshShadowOff": near_mesh_shadow_off,
		"nearG21Visible": near_g21_vis,
		"nearG21Hidden": near_g21_hid,
		"shallowTile01": shallow_tile_01,
		"g21LifeStats": stream.get_g21_life_stats(),
		"mountedBuildingsVisible": bld_vis,
		"mountedBuildingsHiddenIds": bld_hidden_ids,
		"spaceBudgetVisibleAreas": sb_visible,
		"spaceBudgetCulledAreas": sb_culled,
		"townRootVisible": town_root_vis,
		"townUplandVisible": upland_vis,
		"townUplandChildrenVisible": upland_children_vis,
		"townUplandChildrenTotal": upland_children_total,
		"townProdBuildingsVisible": town_prod_vis,
		"townProdBuildingsHidden": town_prod_hid,
		"townProdBuildingsInFrustum": town_prod_in_frustum,
	}


func _place_and_settle_shot(filename: String, eye: Vector3, look_target: Vector3, eye_h: float, wmode: int, settle_frames: int, wait_clean_surface: bool = false) -> Dictionary:
	var out_dir := OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
	if out_dir.is_empty():
		out_dir = "/tmp"
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(eye, look_target, eye_h)
	pilot.water_mode = wmode
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED if wmode == pilot.WaterMode.LAND else CharacterBody3D.MOTION_MODE_FLOATING
	for _i in settle_frames:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
	if wait_clean_surface:
		for _w in 60:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			if reef.water_blend <= 0.01:
				break
			await process_frame
	var img: Image = root.get_texture().get_image()
	var full_path: String = out_dir.path_join(filename)
	var err: Error = img.save_jpg(full_path, 0.92)
	var cat_pos: Vector3 = cat.global_position if (cat != null and is_instance_valid(cat)) else Vector3(999, 999, 999)
	var cat_in_frustum: bool = (cat != null and is_instance_valid(cat) and cat.visible and cam.is_position_in_frustum(cat_pos))
	var env: Environment = app.lighting.env_res
	return {
		"file": filename,
		"saved": err == OK,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"isPlayerIndoors": app.worlds.is_player_indoors(cam.global_position),
		"weather": app.lighting.current_weather,
		"hearthEnabled": app.worlds.hearth_enabled,
		"sdfgiEnabled": env.sdfgi_enabled,
		"tonemapExposure": snappedf(env.tonemap_exposure, 0.001),
		"settleFrames": settle_frames,
		"surfaceClock": snappedf(float(app.worlds.ocean_s2b.get_diagnostics().get("contract", {}).get("surfaceClock", -1.0)), 0.001) if app.worlds.ocean_s2b != null else -1.0,
		"catInFrustum": cat_in_frustum,
		"visSnapshot": _vis_state_snapshot(filename),
	}


func _run_qa_a_town_far_view() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	var shot_offshore := await _place_and_settle_shot(
		"qa_rb_offshore_town.jpg",
		Vector3(55.0, 1.85, -14.0), Vector3(-25.0, 5.0, -185.0), 0.66, pilot.WaterMode.SURFACE_SWIM, 24
	)

	var z_crossing_seq: Array = []
	for pt in [
		["z_-14.0_offshore", Vector3(55.0, 1.85, -14.0), pilot.WaterMode.SURFACE_SWIM],
		["z_-15.5_near_boundary", Vector3(28.0, 1.85, -15.5), pilot.WaterMode.SURFACE_SWIM],
		["z_-18.0_former_hyst", Vector3(15.0, 0.35, -18.0), pilot.WaterMode.SURFACE_SWIM],
		["z_-22.5_former_outside", Vector3(15.0, 0.35, -22.5), pilot.WaterMode.SURFACE_SWIM],
		["z_-15.5_return_south", Vector3(15.0, 0.35, -15.5), pilot.WaterMode.SURFACE_SWIM],
	]:
		pilot.place_at_look(pt[1], Vector3(-20.0, 6.0, -190.0), 0.66)
		pilot.water_mode = pt[2]
		for _i in 6:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		z_crossing_seq.append(_vis_state_snapshot(pt[0]))

	# Verify S2-A original indoor cottage far-town budget still active
	pilot.place_at_look(Vector3(-1.45, 4.25, -2.85), Vector3(25.0, 0.2, -2.5), 1.62)
	pilot.water_mode = pilot.WaterMode.LAND
	for _i in 8:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
	var cottage_window_s2a := _vis_state_snapshot("cottage_window_s2a_preserved")

	var all_offshore_intact := true
	for snap in [shot_offshore.visSnapshot] + z_crossing_seq:
		if bool(snap.farTownCull) or (not bool(snap.townUplandVisible)) or int(snap.townProdBuildingsVisible) != 23 or (not snap.mountedBuildingsHiddenIds.is_empty()) or (not snap.spaceBudgetCulledAreas.is_empty()):
			all_offshore_intact = false
	var offshore_in_frustum_ok: bool = int(shot_offshore.visSnapshot.townProdBuildingsInFrustum) > 0

	return {
		"offshoreToTownShot": shot_offshore,
		"boundaryCrossingSeq": z_crossing_seq,
		"cottageWindowS2aPreserved": cottage_window_s2a,
		"allOffshoreTownIntact": all_offshore_intact,
		"offshoreBuildingsInFrustum": offshore_in_frustum_ok,
		"s2aIndoorBudgetPreserved": bool(cottage_window_s2a.indoors) and bool(cottage_window_s2a.farTownCull),
	}


func _run_qa_b_shallow_water() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(Vector3(39.5, 0.44, 11.0), Vector3(40.6, -1.2, 11.6), 0.66)
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for _w in 120:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
		if stream.ready_at_world(pilot.global_position) and stream.g21_tile_life.has(Vector2i(0, 1)) and stream.active.size() >= 250:
			break

	# Clean floating surface vantage (y=0.44 waiting for water_blend<=0.01) to avoid waterline lens split
	var shot_shallow := await _place_and_settle_shot(
		"qa_rb_shallow_g21.jpg",
		Vector3(39.5, 0.44, 11.0), Vector3(40.6, -1.2, 11.6), 0.66, pilot.WaterMode.SURFACE_SWIM, 32, true
	)

	var wl: float = float(reef.waterline())
	var y_seq: Array = []
	for pt in [
		["y_high_1.80_above_budget", Vector3(39.5, wl + 1.80, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_surface_0.35_shallow_swim", Vector3(39.5, wl + 0.35, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_crest_0.14_shallow_swim", Vector3(39.5, wl + 0.14, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_submerged_-0.35_dive", Vector3(39.5, wl - 0.35, 11.0), pilot.WaterMode.SUBMERGED],
		["y_rise_0.35_surface_stable", Vector3(39.5, wl + 0.35, 11.0), pilot.WaterMode.SURFACE_SWIM],
	]:
		pilot.place_at_look(pt[1], Vector3(40.6, -1.2, 11.6), 0.66)
		pilot.water_mode = pt[2]
		for _i in 24:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		y_seq.append(_vis_state_snapshot(pt[0]))

	var sh_vis: Dictionary = shot_shallow.visSnapshot
	var tile01: Dictionary = sh_vis.get("shallowTile01", {})
	var shallow_restored: bool = (
		not bool(sh_vis.aboveWaterFar)
		and bool(sh_vis.daylightOutcropShadows)
		and int(sh_vis.nearMeshShadowOn) > 0
		and int(sh_vis.nearG21Visible) > 0
		and int(sh_vis.nearG21Hidden) == 0
		and bool(tile01.get("g21NodeVisible", false))
		and int(tile01.get("crabsVisibleInTree", 0)) > 0
		and int(tile01.get("crabsInCameraFrustum", 0)) > 0
		and int(sh_vis.visibleTiles) == int(sh_vis.activeTiles)
	)
	var high_budget_preserved: bool = bool(y_seq[0].aboveWaterFar) and int(y_seq[0].deepHiddenTiles) > 0
	var swim_dive_rise_ok: bool = (
		not bool(y_seq[1].aboveWaterFar) and int(y_seq[1].nearG21Visible) > 0 and int(y_seq[1].nearMeshShadowOn) > 0
		and not bool(y_seq[2].aboveWaterFar) and int(y_seq[2].nearG21Visible) > 0 and int(y_seq[2].nearMeshShadowOn) > 0
		and not bool(y_seq[3].aboveWaterFar) and int(y_seq[3].nearG21Visible) > 0 and int(y_seq[3].nearMeshShadowOn) > 0
		and not bool(y_seq[4].aboveWaterFar) and int(y_seq[4].nearG21Visible) > 0 and int(y_seq[4].nearMeshShadowOn) > 0
	)
	return {
		"shallowShot": shot_shallow,
		"waterlineMatrix": y_seq,
		"shallowRestored": shallow_restored,
		"highAboveWaterBudgetPreserved": high_budget_preserved,
		"swimDiveRiseConsistent": swim_dive_rise_ok,
	}


func _run_qa_c_gi_lighting() -> Dictionary:
	var gi_audit := _independent_gi_audit()

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	var shot_day := await _place_and_settle_shot(
		"qa_rb_indoor_hearth_day.jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 100
	)

	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	var shot_night := await _place_and_settle_shot(
		"qa_rb_indoor_hearth_rain_night.jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 130
	)

	return {
		"giAudit": gi_audit,
		"indoorHearthDayShot": shot_day,
		"indoorHearthRainNightShot": shot_night,
		"giIdentityPass": bool(gi_audit.identityExactPass),
	}


func _pose_pos(pose: Dictionary) -> Vector3:
	var a = pose.get("pos", [0.0, 0.0, 0.0])
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


func _angle_diff_deg(a_rad: float, b_rad: float) -> float:
	return rad_to_deg(absf(wrapf(a_rad - b_rad, -PI, PI)))


func _run_qa_d_f5_f9_and_contracts() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	# Place player on open flat beach sand (3.0, 9.5) facing north (3.0, 2.0) on LAND
	pilot.set_physics_process(true)
	pilot.set_process_unhandled_input(true)
	var bed_y: float = app.worlds.sample_bed_height(3.0, 9.5)
	var y0: float = bed_y + 0.12
	pilot.place_at_look(Vector3(3.0, y0 + 1.62, 9.5), Vector3(3.0, y0 + 1.4, 2.0), 1.62)
	pilot.water_mode = pilot.WaterMode.LAND
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	await _capture_mouse()
	await _pause(0.5)

	var slot_path: String = app.session_path
	var gi_pre_f5 := _independent_gi_audit()
	var pre_f5_pose: Dictionary = pilot.get_pose_dict()
	var pre_f5_pos := _pose_pos(pre_f5_pose)
	var pre_f5_yaw := float(pre_f5_pose.get("yaw", 0.0))

	# 1. Real native F5 save
	await _tap(KEY_F5)
	await _pause(0.6)
	var f5_toast: String = str(app.life_ui.toast_label.text) if (app.life_ui != null and app.life_ui.toast_label != null) else ""
	var f5_exists := FileAccess.file_exists(slot_path)
	var f5_sha := FileAccess.get_sha256(slot_path) if f5_exists else ""
	var f5_meta := {}
	if f5_exists:
		var txt := FileAccess.get_file_as_string(slot_path)
		var parsed = JSON.parse_string(txt)
		if parsed is Dictionary:
			f5_meta = {
				"schemaVersion": parsed.get("schemaVersion", ""),
				"townStory": parsed.get("townStory", ""),
				"world": parsed.get("world", ""),
				"bytes": txt.length(),
				"savedPlayerPos": parsed.get("player", {}).get("pos", []),
				"savedPlayerYaw": snappedf(float(parsed.get("player", {}).get("yaw", 0.0)), 0.0001),
			}

	# 2. Actively mutate legal player state via native inputs (walk + strafe + mouse yaw turn, NO F5!)
	await _hold(KEY_W, 1.3)
	await _hold(KEY_D, 0.5)
	# Native relative mouse turn (~40 deg)
	for _m in 10:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(28.0, 0.0)
		Input.parse_input_event(ev)
		await process_frame
	await _pause(0.35)

	var mutated_pose: Dictionary = pilot.get_pose_dict()
	var mutated_pos := _pose_pos(mutated_pose)
	var mutated_yaw := float(mutated_pose.get("yaw", 0.0))
	var mutate_delta_pos_m := pre_f5_pos.distance_to(mutated_pos)
	var mutate_delta_yaw_deg := _angle_diff_deg(pre_f5_yaw, mutated_yaw)

	# 3. Real native F9 reload
	await _tap(KEY_F9)
	await _pause(1.0)
	var f9_toast: String = str(app.life_ui.toast_label.text) if (app.life_ui != null and app.life_ui.toast_label != null) else ""
	var f9_sha := FileAccess.get_sha256(slot_path) if FileAccess.file_exists(slot_path) else ""
	var post_f9_pose: Dictionary = pilot.get_pose_dict()
	var post_f9_pos := _pose_pos(post_f9_pose)
	var post_f9_yaw := float(post_f9_pose.get("yaw", 0.0))
	var recovery_err_pos_m := pre_f5_pos.distance_to(post_f9_pos)
	var recovery_err_yaw_deg := _angle_diff_deg(pre_f5_yaw, post_f9_yaw)

	# 4. Real live GI sampling immediately AFTER F9 (not hardcoded constants!)
	var gi_post_f9 := _independent_gi_audit()

	var f5_f9_pass: bool = (
		slot_path.begins_with("/tmp/")
		and f5_exists
		and int(f5_meta.get("bytes", 0)) > 100
		and str(f5_meta.get("schemaVersion", "")) == "2.1.0"
		and str(f5_meta.get("townStory", "")) == "g33b"
		and str(f5_meta.get("world", "")) == "town"
		and f9_sha == f5_sha
		and mutate_delta_pos_m >= 0.8
		and recovery_err_pos_m <= 0.15
		and recovery_err_yaw_deg <= 2.0
		and not f9_toast.is_empty()
		and bool(gi_pre_f5.identityExactPass)
		and bool(gi_post_f9.identityExactPass)
	)

	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var s2b_diag: Dictionary = app.worlds.ocean_s2b.get_diagnostics() if (app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b)) else {}
	var r02_ocean_contract := {
		"shaderResourcePath": sm.shader.resource_path if (sm != null and sm.shader != null) else "",
		"oa01OpticsWeight": snappedf(float(sm.get_shader_parameter("oa01_optics_weight")), 0.001) if sm != null else -1.0,
		"s2bOpticsWeight": snappedf(float(sm.get_shader_parameter("s2b_optics_weight")), 0.001) if sm != null else -1.0,
		"s2bFftWeight": snappedf(float(sm.get_shader_parameter("s2b_fft_weight")), 0.001) if sm != null else -1.0,
		"oceanArt01Enabled": app.get("ocean_art_01_enabled") == true,
		"oceanS2bActive": app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b),
		"s2bDiagnostics": s2b_diag,
		"energyOptEnabled": app.worlds.energy_opt_enabled,
		"quality": app.lighting.current_quality if app.lighting.get("current_quality") != null else "medium",
		"sdfgiEnabled": app.lighting.env_res.sdfgi_enabled,
	}

	return {
		"isolatedSaveF5F9": {
			"slotPathRedacted": "<ISOLATED_TMP_SLOT>",
			"slotInTmp": slot_path.begins_with("/tmp/"),
			"f5Exists": f5_exists,
			"f5Toast": f5_toast,
			"f5Sha256": f5_sha,
			"f5Meta": f5_meta,
			"preF5State": {"pos": _bare(pre_f5_pos), "yawRad": snappedf(pre_f5_yaw, 0.0001)},
			"mutatedState": {
				"pos": _bare(mutated_pos),
				"yawRad": snappedf(mutated_yaw, 0.0001),
				"deltaPosFromSavedM": snappedf(mutate_delta_pos_m, 0.0001),
				"deltaYawFromSavedDeg": snappedf(mutate_delta_yaw_deg, 0.01),
			},
			"f9Toast": f9_toast,
			"f9Sha256Stable": f5_exists and (f9_sha == f5_sha),
			"postF9State": {
				"pos": _bare(post_f9_pos),
				"yawRad": snappedf(post_f9_yaw, 0.0001),
				"recoveryErrorPosM": snappedf(recovery_err_pos_m, 0.0001),
				"recoveryErrorYawDeg": snappedf(recovery_err_yaw_deg, 0.01),
			},
			"giSampleBeforeF5": {
				"cottageGlbRootCounts": gi_pre_f5.cottageGlbRootCounts,
				"frontDoorHingeCounts": gi_pre_f5.frontDoorHingeCounts,
				"combinedCottageCounts": gi_pre_f5.combinedCottageCounts,
				"matchedByIdentityCount": gi_pre_f5.matchedByIdentityCount,
				"criticalOccludersAllStatic": gi_pre_f5.criticalOccludersAllStatic,
				"outdoorsStaticCount": gi_pre_f5.outdoorsStaticCount,
				"outdoorsTotalInstances": gi_pre_f5.outdoorsTotalInstances,
				"identityExactPass": gi_pre_f5.identityExactPass,
			},
			"giSampleAfterF9": {
				"cottageGlbRootCounts": gi_post_f9.cottageGlbRootCounts,
				"frontDoorHingeCounts": gi_post_f9.frontDoorHingeCounts,
				"combinedCottageCounts": gi_post_f9.combinedCottageCounts,
				"matchedByIdentityCount": gi_post_f9.matchedByIdentityCount,
				"criticalOccludersAllStatic": gi_post_f9.criticalOccludersAllStatic,
				"outdoorsStaticCount": gi_post_f9.outdoorsStaticCount,
				"outdoorsTotalInstances": gi_post_f9.outdoorsTotalInstances,
				"identityExactPass": gi_post_f9.identityExactPass,
			},
			"passed": f5_f9_pass,
		},
		"r02OceanContract": r02_ocean_contract,
	}


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_gi_ref = _load_gi_reference()

	_data["stage"] = "TE-PERF-RENDER-01-ROLLBACK"
	_data["role"] = "independent_l2_qa"
	_data["formalPerfWindowsExecuted"] = 0
	_data["entryHost"] = _host_now()
	var h: Dictionary = _data.entryHost
	var age: float = Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
	checks["nominalEntry"] = _awaited_good_host() and _nominal(h) and age >= 0.0 and age < 6.0 and h.get("pmsetThermWarn") == false
	checks["entryCamera"] = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_write_report()
	if not _stop.is_empty():
		return

	_set_marker("qa_a_town_far_view")
	_data["qaA"] = await _run_qa_a_town_far_view()
	checks["qaATownIntact"] = bool(_data.qaA.allOffshoreTownIntact) and bool(_data.qaA.offshoreBuildingsInFrustum) and bool(_data.qaA.s2aIndoorBudgetPreserved)
	_write_report()

	_set_marker("qa_b_shallow_water")
	_data["qaB"] = await _run_qa_b_shallow_water()
	checks["qaBShallowRestored"] = bool(_data.qaB.shallowRestored) and bool(_data.qaB.highAboveWaterBudgetPreserved) and bool(_data.qaB.swimDiveRiseConsistent)
	_write_report()

	_set_marker("qa_c_gi_lighting")
	_data["qaC"] = await _run_qa_c_gi_lighting()
	checks["qaCGiIdentityAndLightingPass"] = bool(_data.qaC.giIdentityPass) and bool(_data.qaC.indoorHearthDayShot.isPlayerIndoors) and bool(_data.qaC.indoorHearthRainNightShot.isPlayerIndoors)
	_write_report()

	_set_marker("qa_d_f5_f9_protection")
	_data["qaD"] = await _run_qa_d_f5_f9_and_contracts()
	checks["qaDF5F9StateRecoveryPass"] = bool(_data.qaD.isolatedSaveF5F9.passed)
	checks["qaDR02ContractIntact"] = (
		str(_data.qaD.r02OceanContract.shaderResourcePath) == "res://shaders/coastal_ocean_oa01.gdshader"
		and bool(_data.qaD.r02OceanContract.oceanArt01Enabled)
		and bool(_data.qaD.r02OceanContract.oceanS2bActive)
		and bool(_data.qaD.r02OceanContract.sdfgiEnabled)
	)
	_write_report()

	await _pause(1.2)
	await _align_clean_logger_exit()
