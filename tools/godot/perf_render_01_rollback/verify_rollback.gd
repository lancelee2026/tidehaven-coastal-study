extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01-ROLLBACK Targeted Self-Verification Runner (L2 Dev)
## Single supervised production-default process (NO --no-perf-render-01* flags,
## NO formal 45s/30s perf windows, NO SDFGI disable, NO L3 sampling):
##   - RB-A: Offshore town, NorthHeadlandUpland, olive trees, road continuity + z=-22 crossing + S2-A indoor check
##   - RB-B: Shallow water (39.5, 0.35, 11.0) crabs, G21Life, Near outcrop shadows + waterline height matrix
##   - RB-C: Real indoor day (100 settle frames) & rain-night (130 settle frames) hearth/dining lighting + full cottage & OutdoorsA8 GI mode audit
##   - RB-D: R02 (3.0, 9.5) native shore-loop fixture (0.65m tolerance), isolated C-slot F5/F9, R02 default ON & shader/FFT/quality verification

const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

var _rb_last_thermal := 0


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
	# Verify removed VIS/GI candidate symbols are genuinely absent from production objects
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
		errors.append("ROLLBACK_RESIDUAL_CANDIDATE_SYMBOLS")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("RB_RUNTIME_MISMATCH")
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader":
		errors.append("RB_SHADER_MISMATCH")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("RB_DISPLAY_MISMATCH")
	return errors


func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _rb_last_thermal + 1000:
		_rb_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "RB_HOST_THERMAL"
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


func _collect_cottage_gi_subtree(node: Node, out_stats: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var nm: String = mi.name.to_lower()
		var is_glass := ("window glass" in nm or "glass" in nm)
		var is_emissive := false
		var is_curtain := false
		var is_door_or_prop := ("door" in nm or "pocket" in nm or "chair" in nm or "cup" in nm or "book" in nm or "kettle" in nm or "aspidistra" in nm)
		var toks: PackedStringArray = nm.replace("|", " ").replace("_", " ").strip_edges().split(" ", false)
		var cat_tok: String = toks[0] if toks.size() > 0 else ""
		var would_have_been_demoted := (
			cat_tok in ["furniture", "collected", "botanical", "a3", "a5", "a6", "a87"]
			or (cat_tok == "a85" and not ("shutter" in nm or "masonry" in nm or "chimney" in nm or "wall" in nm or "mantel" in nm))
		)
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var sm: StandardMaterial3D = mat
					if sm.emission_enabled and sm.emission_energy_multiplier > 0.25:
						is_emissive = true
					if sm.cull_mode == BaseMaterial3D.CULL_DISABLED and ("curtain" in nm or "linen" in nm or "sheer" in nm):
						is_curtain = true
		out_stats["totalMeshes"] = int(out_stats["totalMeshes"]) + 1
		match mi.gi_mode:
			GeometryInstance3D.GI_MODE_STATIC:
				out_stats["giStatic"] = int(out_stats["giStatic"]) + 1
			GeometryInstance3D.GI_MODE_DYNAMIC:
				out_stats["giDynamic"] = int(out_stats["giDynamic"]) + 1
			_:
				out_stats["giDisabled"] = int(out_stats["giDisabled"]) + 1

		var expected_bucket := ""
		if is_glass:
			expected_bucket = "GLASS_DISABLED"
		elif is_emissive or is_curtain:
			expected_bucket = "EMISSIVE_OR_CURTAIN_DYNAMIC"
		elif is_door_or_prop:
			expected_bucket = "LEGACY_DOOR_OR_PROP_DYNAMIC"
		elif would_have_been_demoted:
			expected_bucket = "FORMERLY_DEMOTED_NOW_STATIC"
		else:
			expected_bucket = "CORE_STRUCTURAL_STATIC"

		var buckets: Dictionary = out_stats["buckets"]
		if not buckets.has(expected_bucket):
			buckets[expected_bucket] = {"total": 0, "static": 0, "dynamic": 0, "disabled": 0}
		var b: Dictionary = buckets[expected_bucket]
		b["total"] = int(b["total"]) + 1
		if mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC:
			b["static"] = int(b["static"]) + 1
		elif mi.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC:
			b["dynamic"] = int(b["dynamic"]) + 1
		else:
			b["disabled"] = int(b["disabled"]) + 1

		# Spot-check critical formerly misclassified occluders: sashes, hearth/firebox, pendant shades, worktops
		var is_spot := (
			("sash" in nm and "a85" in nm)
			or "firebrick" in nm
			or "hearth" in nm
			or "fireplace dressing" in nm
			or "charcoal cavity" in nm
			or "pendant" in nm
			or "worktop" in nm
		)
		if is_spot:
			var spots: Array = out_stats["criticalOccluderSpotChecks"]
			spots.append({
				"name": mi.name,
				"giMode": "STATIC" if mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC else ("DYNAMIC" if mi.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC else "DISABLED"),
				"castShadow": mi.cast_shadow,
			})
	for ch in node.get_children():
		_collect_cottage_gi_subtree(ch, out_stats)


func _gi_full_audit() -> Dictionary:
	var cottage_stats := {
		"totalMeshes": 0,
		"giStatic": 0,
		"giDynamic": 0,
		"giDisabled": 0,
		"buckets": {},
		"criticalOccluderSpotChecks": [],
	}
	if app.worlds.cottage_glb_root != null and is_instance_valid(app.worlds.cottage_glb_root):
		_collect_cottage_gi_subtree(app.worlds.cottage_glb_root, cottage_stats)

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
				var gm := "STATIC" if mmi.gi_mode == GeometryInstance3D.GI_MODE_STATIC else ("DYNAMIC" if mmi.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC else "DISABLED")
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
	var vgi_info: Array = []
	for v in app.lighting.voxel_gis:
		if is_instance_valid(v):
			vgi_info.append({"name": v.name, "visible": v.visible, "hasData": v.data != null})
	var rp_info: Array = []
	for p in app.lighting.refl_probes:
		if is_instance_valid(p):
			rp_info.append({"name": p.name, "visible": p.visible, "updateMode": p.update_mode, "ambientMode": p.ambient_mode, "interior": p.interior})
	return {
		"cottageGlbAudit": cottage_stats,
		"outdoorsMultiMeshCount": mm_list.size(),
		"outdoorsTotalInstances": mm_total_inst,
		"outdoorsStaticCount": mm_static,
		"outdoorsDynamicCount": mm_dynamic,
		"outdoorsRockStepStaticInstances": rock_step_static,
		"outdoorsMultiMeshes": mm_list,
		"lightingGiScope": {
			"giMode": app.lighting.gi_mode,
			"sdfgiEnabled": env.sdfgi_enabled,
			"sdfgiCascades": env.sdfgi_cascades,
			"sdfgiMinCellSize": snappedf(env.sdfgi_min_cell_size, 0.001),
			"sdfgiBounceFeedback": snappedf(env.sdfgi_bounce_feedback, 0.001),
			"sdfgiEnergy": snappedf(env.sdfgi_energy, 0.001),
			"sdfgiUseOcclusion": env.sdfgi_use_occlusion,
			"sdfgiReadSkyLight": env.sdfgi_read_sky_light,
			"ssilEnabled": env.ssil_enabled,
			"ssaoEnabled": env.ssao_enabled,
			"tonemapMode": env.tonemap_mode,
			"tonemapExposure": snappedf(env.tonemap_exposure, 0.001),
			"voxelGiCount": vgi_info.size(),
			"voxelGis": vgi_info,
			"reflectionProbeCount": rp_info.size(),
			"reflectionProbes": rp_info,
		},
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
				for cr in crabs_arr:
					if cr is Node3D and is_instance_valid(cr) and cr.is_visible_in_tree():
						crabs_vis += 1
				shallow_tile_01 = {
					"tileId": "0:1",
					"tileVisible": tnode.visible,
					"tileMaxY": snappedf(max_y, 0.001),
					"g21NodeExists": g21_exists,
					"g21NodeVisible": g21_vis,
					"crabsCount": crabs_arr.size(),
					"crabsVisibleInTree": crabs_vis,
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
		"readyTilesCount": stream.ready_tiles.size(),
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
		"counters": _counters(),
	}


func _place_and_settle_shot(filename: String, eye: Vector3, look_target: Vector3, eye_h: float, wmode: int, settle_frames: int) -> Dictionary:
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
	var img: Image = root.get_texture().get_image()
	var full_path: String = out_dir.path_join(filename)
	var err: Error = img.save_jpg(full_path, 0.92)
	var cat_pos: Vector3 = cat.global_position if (cat != null and is_instance_valid(cat)) else Vector3(999, 999, 999)
	var cat_in_frustum: bool = (cat != null and is_instance_valid(cat) and cat.visible and cam.is_position_in_frustum(cat_pos))
	var active_lights := 0
	var shadow_lights := 0
	for rec in app.lighting.fixed_lights:
		var lt = rec.get("light", null)
		if lt != null and is_instance_valid(lt) and lt.visible and lt.is_visible_in_tree():
			active_lights += 1
			if lt.shadow_enabled:
				shadow_lights += 1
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
		"hearthLightVisible": app.worlds.hearth_light != null and is_instance_valid(app.worlds.hearth_light) and app.worlds.hearth_light.visible,
		"activeRegisteredLights": active_lights,
		"shadowRegisteredLights": shadow_lights,
		"sdfgiEnabled": env.sdfgi_enabled,
		"tonemapExposure": snappedf(env.tonemap_exposure, 0.001),
		"settleFrames": settle_frames,
		"surfaceClock": snappedf(float(app.worlds.ocean_s2b.get_diagnostics().get("contract", {}).get("surfaceClock", -1.0)), 0.001) if app.worlds.ocean_s2b != null else -1.0,
		"catPosLocalOnly": _bare(cat_pos),
		"catStateLocalOnly": str(cat.state) if (cat != null and is_instance_valid(cat)) else "",
		"catInFrustum": cat_in_frustum,
		"visSnapshot": _vis_state_snapshot(filename),
	}


func _run_rb_a_town_far_view() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	# 1. Exact QA offshore vantage (55, 1.85, -14) looking toward Saltwind Town & NorthHeadlandUpland
	var shot_offshore := await _place_and_settle_shot(
		"rb_offshore_to_town.jpg",
		Vector3(55.0, 1.85, -14.0), Vector3(-25.0, 5.0, -185.0), 0.66, pilot.WaterMode.SURFACE_SWIM, 24
	)
	# 2. Exact QA near-boundary vantage (28, 1.85, -15.5) looking toward NorthHeadlandUpland & olive groves
	var shot_z_boundary := await _place_and_settle_shot(
		"rb_z_boundary_town.jpg",
		Vector3(28.0, 1.85, -15.5), Vector3(-20.0, 6.0, -190.0), 0.66, pilot.WaterMode.SURFACE_SWIM, 20
	)
	# 3. Traverse former z=-22 & x=11.5 boundaries + shore return: confirm zero town/upland pop-in or disappearance
	var z_crossing_seq: Array = []
	for pt in [
		["z_-14.0_offshore", Vector3(55.0, 1.85, -14.0), pilot.WaterMode.SURFACE_SWIM],
		["z_-15.5_former_inside", Vector3(28.0, 1.85, -15.5), pilot.WaterMode.SURFACE_SWIM],
		["z_-18.0_former_hyst", Vector3(15.0, 0.35, -18.0), pilot.WaterMode.SURFACE_SWIM],
		["z_-22.5_former_outside", Vector3(15.0, 0.35, -22.5), pilot.WaterMode.SURFACE_SWIM],
		["z_-15.5_return_south", Vector3(15.0, 0.35, -15.5), pilot.WaterMode.SURFACE_SWIM],
		["shore_return_x_6.0", Vector3(6.0, 2.20, 4.0), pilot.WaterMode.LAND],
	]:
		pilot.place_at_look(pt[1], Vector3(-20.0, 6.0, -190.0), 0.66)
		pilot.water_mode = pt[2]
		for _i in 6:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		z_crossing_seq.append(_vis_state_snapshot(pt[0]))

	# 4. Verify S2-A original indoor cottage far-town budget is still preserved (not broken by rollback)
	pilot.place_at_look(Vector3(-1.45, 4.25, -2.85), Vector3(25.0, 0.2, -2.5), 1.62)
	pilot.water_mode = pilot.WaterMode.LAND
	for _i in 8:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
	var cottage_window_s2a := _vis_state_snapshot("cottage_window_s2a_preserved")

	var all_offshore_intact := true
	for snap in [shot_offshore.visSnapshot, shot_z_boundary.visSnapshot] + z_crossing_seq:
		if bool(snap.farTownCull) or (not bool(snap.townUplandVisible)) or int(snap.townProdBuildingsVisible) != 23 or (not snap.mountedBuildingsHiddenIds.is_empty()) or (not snap.spaceBudgetCulledAreas.is_empty()):
			all_offshore_intact = false

	return {
		"offshoreToTownShot": shot_offshore,
		"zBoundaryTownShot": shot_z_boundary,
		"boundaryCrossingSeq": z_crossing_seq,
		"cottageWindowS2aPreserved": cottage_window_s2a,
		"allOffshoreTownIntact": all_offshore_intact,
		"s2aIndoorBudgetPreserved": bool(cottage_window_s2a.indoors) and bool(cottage_window_s2a.farTownCull),
	}


func _run_rb_b_shallow_water() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	# Ensure Near streaming window is centered and tile (0,1) is fully mounted before taking the shallow-water shot
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(Vector3(39.5, 0.35, 11.0), Vector3(40.6, -1.2, 11.6), 0.66)
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for _w in 120:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
		if stream.ready_at_world(pilot.global_position) and stream.g21_tile_life.has(Vector2i(0, 1)) and stream.active.size() >= 289:
			break

	# 1. Exact QA shallow-water refraction vantage (39.5, 0.35, 11.0) in SURFACE_SWIM
	var shot_shallow := await _place_and_settle_shot(
		"rb_shallow_refract.jpg",
		Vector3(39.5, 0.35, 11.0), Vector3(40.6, -1.2, 11.6), 0.66, pilot.WaterMode.SURFACE_SWIM, 36
	)

	# 2. Vertical waterline matrix verifying shallow float / dive / rise & high-above-water G20.1 budget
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
		for _i in 30:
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
		"shallowRefractShot": shot_shallow,
		"waterlineMatrix": y_seq,
		"shallowRestored": shallow_restored,
		"highAboveWaterBudgetPreserved": high_budget_preserved,
		"swimDiveRiseConsistent": swim_dive_rise_ok,
	}


func _run_rb_c_gi_lighting() -> Dictionary:
	var gi_audit := _gi_full_audit()

	# 1. True indoor cottage day hearth/dining (exact QA camera/weather/hearth, 100 settle frames >= 95)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	var shot_day := await _place_and_settle_shot(
		"rb_indoor_hearth_day.jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 100
	)

	# 2. True indoor cottage rain-night hearth/dining (exact QA camera/weather/hearth, 130 settle frames)
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	var shot_night := await _place_and_settle_shot(
		"rb_indoor_hearth_rain_night.jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 130
	)

	var buckets: Dictionary = gi_audit.cottageGlbAudit.buckets
	var formerly_demoted: Dictionary = buckets.get("FORMERLY_DEMOTED_NOW_STATIC", {})
	var legacy_dyn: Dictionary = buckets.get("LEGACY_DOOR_OR_PROP_DYNAMIC", {})
	var emissive_dyn: Dictionary = buckets.get("EMISSIVE_OR_CURTAIN_DYNAMIC", {})
	var glass_dis: Dictionary = buckets.get("GLASS_DISABLED", {})
	var core_stat: Dictionary = buckets.get("CORE_STRUCTURAL_STATIC", {})

	var gi_modes_exact_r02: bool = (
		int(formerly_demoted.get("total", 0)) == 251
		and int(formerly_demoted.get("static", 0)) == 251
		and int(formerly_demoted.get("dynamic", 0)) == 0
		and int(legacy_dyn.get("total", 0)) == 89
		and int(legacy_dyn.get("dynamic", 0)) == 89
		and int(emissive_dyn.get("total", 0)) == 16
		and int(emissive_dyn.get("dynamic", 0)) == 16
		and int(glass_dis.get("total", 0)) == 4
		and int(glass_dis.get("disabled", 0)) == 4
		and int(core_stat.get("total", 0)) == 77
		and int(core_stat.get("static", 0)) == 77
		and int(gi_audit.outdoorsMultiMeshCount) == 12
		and int(gi_audit.outdoorsStaticCount) == 12
		and int(gi_audit.outdoorsDynamicCount) == 0
		and int(gi_audit.outdoorsTotalInstances) == 1587
		and int(gi_audit.outdoorsRockStepStaticInstances) == 153
		and bool(gi_audit.lightingGiScope.sdfgiEnabled)
		and bool(gi_audit.lightingGiScope.sdfgiUseOcclusion)
	)
	return {
		"giAudit": gi_audit,
		"indoorHearthDayShot": shot_day,
		"indoorHearthRainNightShot": shot_night,
		"giModesExactR02": gi_modes_exact_r02,
	}


func _run_rb_d_protection() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	# 1. R02 (3.0, 9.5) native shore-loop fixture with original 0.65m tolerance & native actions
	pilot.set_physics_process(true)
	pilot.set_process_unhandled_input(true)
	var bed_start: float = app.worlds.sample_bed_height(SHORE_START_XZ.x, SHORE_START_XZ.y)
	var y0: float = bed_start + 0.12
	pilot.place_at_look(Vector3(SHORE_START_XZ.x, y0 + 1.6, SHORE_START_XZ.y), Vector3(SHORE_LOOK_X, y0 + 0.4, SHORE_START_XZ.y), 1.6)
	await _capture_mouse()
	await _pause(0.65)
	var snap_start := _vis_state_snapshot("shore_start")
	var start_mode: int = pilot.water_mode

	await _hold(KEY_W, WALK_IN_SEC)
	var snap_sea := _vis_state_snapshot("shore_surface_swim")
	var sea_mode: int = pilot.water_mode

	var down := await _descend(DIVE_TARGET_Y)
	var snap_down := _vis_state_snapshot("shore_submerged")
	var down_mode: int = pilot.water_mode

	await _rise()
	await _pause(0.8)
	var snap_rise := _vis_state_snapshot("shore_risen")
	var rise_mode: int = pilot.water_mode

	var back := await _walk_player(SHORE_START_XZ.x, SHORE_START_XZ.y, RETURN_RADIUS_M, RETURN_TIMEOUT_SEC)
	var snap_back := _vis_state_snapshot("shore_returned")
	var final_mode: int = pilot.water_mode
	var final_dist: float = Vector2(pilot.global_position.x, pilot.global_position.z).distance_to(SHORE_START_XZ)

	var shore_loop := {
		"startXZ": [SHORE_START_XZ.x, SHORE_START_XZ.y],
		"startMode": start_mode,
		"seaMode": sea_mode,
		"downReached": down,
		"downMode": down_mode,
		"riseMode": rise_mode,
		"backReached": back,
		"finalMode": final_mode,
		"finalDistXZ": snappedf(final_dist, 0.0001),
		"toleranceM": RETURN_RADIUS_M,
		"snapshots": {
			"start": snap_start,
			"surfaceSwim": snap_sea,
			"submerged": snap_down,
			"risen": snap_rise,
			"returned": snap_back,
		},
		"passed": (
			start_mode == pilot.WaterMode.LAND
			and sea_mode == pilot.WaterMode.SURFACE_SWIM
			and not bool(snap_sea.aboveWaterFar)
			and int(snap_sea.nearG21Visible) > 0
			and down
			and down_mode == pilot.WaterMode.SUBMERGED
			and not bool(snap_down.aboveWaterFar)
			and int(snap_down.visibleTiles) == int(snap_down.activeTiles)
			and back
			and final_mode == pilot.WaterMode.LAND
			and final_dist <= RETURN_RADIUS_M
			and not bool(snap_back.farTownCull)
		),
	}

	# 2. Isolated C-slot real F5/F9 save & reload verification
	pilot.place_at_look(Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62)
	pilot.water_mode = pilot.WaterMode.LAND
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	await _pause(0.4)
	var slot_path: String = app.session_path
	await _tap(KEY_F5)
	await _pause(0.5)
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
			}
	await _tap(KEY_F9)
	await _pause(0.85)
	var f9_sha := FileAccess.get_sha256(slot_path) if FileAccess.file_exists(slot_path) else ""
	var gi_post_f9 := _gi_full_audit()

	var isolated_save := {
		"slotPathRedacted": "<ISOLATED_TMP_SLOT>",
		"slotInTmp": slot_path.begins_with("/tmp/"),
		"f5Exists": f5_exists,
		"f5Sha256": f5_sha,
		"f9Sha256Stable": f5_exists and (f9_sha == f5_sha),
		"f5Meta": f5_meta,
		"postReloadCottageStatic": gi_post_f9.cottageGlbAudit.giStatic,
		"postReloadCottageDynamic": gi_post_f9.cottageGlbAudit.giDynamic,
		"postReloadOutdoorsStatic": gi_post_f9.outdoorsStaticCount,
		"passed": (
			slot_path.begins_with("/tmp/")
			and f5_exists
			and int(f5_meta.get("bytes", 0)) > 100
			and str(f5_meta.get("schemaVersion", "")) == "2.1.0"
			and str(f5_meta.get("townStory", "")) == "g33b"
			and str(f5_meta.get("world", "")) == "town"
			and f9_sha == f5_sha
			and int(gi_post_f9.cottageGlbAudit.giStatic) == 328
			and int(gi_post_f9.cottageGlbAudit.giDynamic) == 105
			and int(gi_post_f9.outdoorsStaticCount) == 12
		),
	}

	# 3. Ocean R02 / S2-B FFT / Quality & Shadow Contract snapshot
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
		"shoreLoopR02": shore_loop,
		"isolatedSaveF5F9": isolated_save,
		"r02OceanContract": r02_ocean_contract,
	}


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["stage"] = "TE-PERF-RENDER-01-ROLLBACK"
	_data["role"] = "dev_self_verification"
	_data["formalPerfWindowsExecuted"] = 0
	_data["entryHost"] = _host_now()
	var h: Dictionary = _data.entryHost
	var age: float = Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
	checks["nominalEntry"] = _awaited_good_host() and _nominal(h) and age >= 0.0 and age < 6.0 and h.get("pmsetThermWarn") == false
	checks["entryCamera"] = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_write_report()
	if not _stop.is_empty():
		return

	_set_marker("rb_a_town_far_view")
	_data["rbA"] = await _run_rb_a_town_far_view()
	checks["rbATownIntact"] = bool(_data.rbA.allOffshoreTownIntact) and bool(_data.rbA.s2aIndoorBudgetPreserved)
	_write_report()

	_set_marker("rb_b_shallow_water")
	_data["rbB"] = await _run_rb_b_shallow_water()
	checks["rbBShallowRestored"] = bool(_data.rbB.shallowRestored) and bool(_data.rbB.highAboveWaterBudgetPreserved) and bool(_data.rbB.swimDiveRiseConsistent)
	_write_report()

	_set_marker("rb_c_gi_lighting")
	_data["rbC"] = await _run_rb_c_gi_lighting()
	checks["rbCGiModesExactR02"] = bool(_data.rbC.giModesExactR02) and bool(_data.rbC.indoorHearthDayShot.isPlayerIndoors) and bool(_data.rbC.indoorHearthRainNightShot.isPlayerIndoors)
	_write_report()

	_set_marker("rb_d_protection")
	_data["rbD"] = await _run_rb_d_protection()
	checks["rbDShoreLoopPass"] = bool(_data.rbD.shoreLoopR02.passed)
	checks["rbDIsolatedSavePass"] = bool(_data.rbD.isolatedSaveF5F9.passed)
	_write_report()

	await _pause(1.2)
	await _align_clean_logger_exit()
