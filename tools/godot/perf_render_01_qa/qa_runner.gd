extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01 HOLD Independent Targeted QA (L2) Runner
## Strictly bounded to 3 independent processes (3 x 12.2s short timed windows):
##   - p1_gi_off_1: --no-perf-render-01-gi (VIS=ON, GI=OFF) + post-window GI=OFF indoor/outdoor visuals
##   - p2_gi_on:    default flags (VIS=ON, GI=ON) + post-window GI=ON indoor/outdoor visuals,
##                  VIS hysteresis/G21Life/tile/shadow state matrix, R02 (3.0, 9.5) shore-loop,
##                  and isolated F5/F9 save-reload GI reference boundedness check
##   - p3_gi_off_2: --no-perf-render-01-gi (VIS=ON, GI=OFF) + post-window tight-phase VIS ON vs OFF
##                  5-vantage visual & scene-tree audit + runtime rollback restoration check
## Zero edits to production code, assets, scenes, shaders, saves, or historical evidence.

const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

var _qa_route: Array = []
var _qa_next := 0
var _qa_last_thermal := 0
var _qa_prev_yaw := 0.0
var _qa_has_prev_yaw := false

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["energyOptEnabled"] = app.worlds.energy_opt_enabled
	m["perfRender01Vis"] = app.worlds.perf_render_01_vis_enabled
	m["perfRender01Gi"] = app.worlds.perf_render_01_gi_enabled
	m["libraryPerfGiEnabled"] = app.library.perf_render_01_gi_enabled
	m["reefPerfVisEnabled"] = app.worlds.reef_water.perf_render_01_vis_enabled if app.worlds.reef_water != null else null
	m["streamPerfVisEnabled"] = app.worlds.reef_water.g20_stream.perf_render_01_vis_enabled if (app.worlds.reef_water != null and app.worlds.reef_water.g20_stream != null) else null
	m["perfGiDemotedTotal"] = app.library._perf_gi_demoted_meshes.size()
	m["qaPhase"] = _arg("--qa-phase", "")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("QA_RUNTIME_MISMATCH")
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader":
		errors.append("QA_SHADER_MISMATCH")
	if m.outputResolution != [1920, 1080] or m.internalRenderResolution != [1478, 832] or m.vsync != 1 or m.cap != 60:
		errors.append("QA_DISPLAY_MISMATCH")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _qa_last_thermal + 1000:
		_qa_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "QA_HOST_THERMAL"
	super._check_abort()

func _on_sample_frame_s2a() -> void:
	if not _sampling:
		return
	super._on_sample_frame_s2a()
	var ms := Time.get_ticks_msec()
	var last_wall: float = float(_frame_ms_buf.back()) if not _frame_ms_buf.is_empty() else 0.0
	if ms < _qa_next and last_wall < 33.333:
		return
	_qa_next = ms + 200
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var dyaw := wrapf(yaw_deg - _qa_prev_yaw, -180.0, 180.0) if _qa_has_prev_yaw else 0.0
	_qa_prev_yaw = yaw_deg
	_qa_has_prev_yaw = true
	_qa_route.append({
		"ms": ms - _window_t0_ms,
		"frameEnd": _frame_ms_buf.size() - 1,
		"wallMs": snappedf(last_wall, 0.001),
		"leg": _oa01_turns.size(),
		"feet": _bare(pilot.global_position),
		"eye": _bare(cam.global_position),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"mode": pilot.water_mode,
		"focused": root.has_focus(),
		"menu": app.life_ui.any_panel_open(),
		"aboveFar": stream._above_water_far,
		"outcropShadows": stream._daylight_outcrop_shadows,
		"offshoreTownCull": app.worlds._perf_offshore_town_cull,
		"farTownCull": app.worlds._energy_far_town_cull,
		"loaded": stream.loads,
		"released": stream.releases,
		"active": stream.active.size(),
		"visible": stream.visible_tiles_count,
		"counters": _counters(),
	})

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

func _gi_audit_snapshot() -> Dictionary:
	var demoted_total: int = app.library._perf_gi_demoted_meshes.size()
	var demoted_valid := 0
	var demoted_invalid := 0
	var demoted_static := 0
	var demoted_dynamic := 0
	var demoted_disabled := 0
	for mi in app.library._perf_gi_demoted_meshes:
		if is_instance_valid(mi):
			demoted_valid += 1
			match mi.gi_mode:
				GeometryInstance3D.GI_MODE_STATIC:
					demoted_static += 1
				GeometryInstance3D.GI_MODE_DYNAMIC:
					demoted_dynamic += 1
				_:
					demoted_disabled += 1
		else:
			demoted_invalid += 1

	var mm_list: Array = []
	var mm_total_inst := 0
	var mm_static := 0
	var mm_dynamic := 0
	if app.worlds.cottage_outdoors_node != null and is_instance_valid(app.worlds.cottage_outdoors_node):
		for ch in app.worlds.cottage_outdoors_node.get_children():
			if ch is MultiMeshInstance3D:
				var cnt: int = ch.multimesh.instance_count if ch.multimesh != null else 0
				mm_total_inst += cnt
				var gm := "STATIC" if ch.gi_mode == GeometryInstance3D.GI_MODE_STATIC else ("DYNAMIC" if ch.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC else "DISABLED")
				if ch.gi_mode == GeometryInstance3D.GI_MODE_STATIC:
					mm_static += 1
				elif ch.gi_mode == GeometryInstance3D.GI_MODE_DYNAMIC:
					mm_dynamic += 1
				mm_list.append({
					"name": ch.name,
					"instances": cnt,
					"giMode": gm,
					"castShadow": ch.cast_shadow,
					"visible": ch.visible,
				})

	var env: Environment = app.lighting.env_res
	var vgi_info: Array = []
	for v in app.lighting.voxel_gis:
		if is_instance_valid(v):
			vgi_info.append({"name": v.name, "visible": v.visible, "hasData": v.data != null, "size": _bare(v.size)})
	var rp_info: Array = []
	for p in app.lighting.refl_probes:
		if is_instance_valid(p):
			rp_info.append({
				"name": p.name,
				"visible": p.visible,
				"updateMode": p.update_mode,
				"ambientMode": p.ambient_mode,
				"interior": p.interior,
				"size": _bare(p.size),
			})
	return {
		"perfRender01GiEnabled": app.worlds.perf_render_01_gi_enabled,
		"libraryPerfGiEnabled": app.library.perf_render_01_gi_enabled,
		"demotedArrayLen": demoted_total,
		"demotedValid": demoted_valid,
		"demotedInvalidFreed": demoted_invalid,
		"demotedStatic": demoted_static,
		"demotedDynamic": demoted_dynamic,
		"demotedDisabled": demoted_disabled,
		"outdoorsMultiMeshCount": mm_list.size(),
		"outdoorsTotalInstances": mm_total_inst,
		"outdoorsStaticCount": mm_static,
		"outdoorsDynamicCount": mm_dynamic,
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
	if app.worlds.town != null and is_instance_valid(app.worlds.town):
		upland_vis = app.worlds.town.upland != null and is_instance_valid(app.worlds.town.upland) and app.worlds.town.upland.visible
		for pid in app.worlds.town.production_buildings.keys():
			var pn: Node3D = app.worlds.town.production_buildings[pid].get("node", null)
			if pn != null and is_instance_valid(pn) and pn.visible:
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
					g21_vis = ch.visible
					if ch.visible:
						near_g21_vis += 1
					else:
						near_g21_hid += 1
			if id == Vector2i(0, 1):
				var entry: Dictionary = stream.g21_tile_life.get(id, {})
				var sg = entry.get("seagrass", null)
				shallow_tile_01 = {
					"tileId": "0:1",
					"tileVisible": tnode.visible,
					"tileMaxY": snappedf(max_y, 0.001),
					"g21NodeExists": g21_exists,
					"g21NodeVisible": g21_vis,
					"crabsCount": entry.get("crabs", []).size(),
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
		"indoors": app.worlds.is_player_indoors(cam.global_position),
		"waterBlend": snappedf(reef.water_blend, 0.001),
		"waterline": snappedf(reef.waterline(), 0.001),
		"perfVisEnabled": app.worlds.perf_render_01_vis_enabled,
		"offshoreTownCull": app.worlds._perf_offshore_town_cull,
		"farTownCull": app.worlds._energy_far_town_cull,
		"submergedCull": app.worlds._energy_submerged_cull,
		"aboveWaterFar": stream._above_water_far,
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
		"townUplandVisible": upland_vis,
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
	# Ensure visibility & reef budget update on exact placed camera
	for _i in settle_frames:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
	var img := root.get_texture().get_image()
	var full_path := out_dir.path_join(filename)
	var err := img.save_jpg(full_path, 0.92)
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
		"settleFrames": settle_frames,
		"surfaceClock": snappedf(float(app.worlds.ocean_s2b.get_diagnostics().get("contract", {}).get("surfaceClock", -1.0)), 0.001) if app.worlds.ocean_s2b != null else -1.0,
		"catPosLocalOnly": _bare(cat_pos),
		"catStateLocalOnly": str(cat.state) if (cat != null and is_instance_valid(cat)) else "",
		"catInFrustum": cat_in_frustum,
		"perfVisEnabled": app.worlds.perf_render_01_vis_enabled,
		"perfGiEnabled": app.worlds.perf_render_01_gi_enabled,
		"visSnapshot": _vis_state_snapshot(filename),
	}

func _capture_gi_visual_suite(sfx: String) -> Dictionary:
	var shots := {}
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	# True cottage indoor day views (cottage X in [-12.85, 0.0], Z in [-7.35, 0.0], floorY=2.68)
	shots["indoor_hearth_day"] = await _place_and_settle_shot(
		"qa_indoor_hearth_day_" + sfx + ".jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 95
	)
	shots["indoor_living_day"] = await _place_and_settle_shot(
		"qa_indoor_living_day_" + sfx + ".jpg",
		Vector3(-7.2, 4.30, -2.5), Vector3(-1.2, 3.55, -3.6), 1.62, pilot.WaterMode.LAND, 65
	)
	shots["indoor_bedroom_day"] = await _place_and_settle_shot(
		"qa_indoor_bedroom_day_" + sfx + ".jpg",
		Vector3(-9.4, 4.30, -2.6), Vector3(-11.4, 3.40, -5.6), 1.62, pilot.WaterMode.LAND, 65
	)
	# True cottage indoor rain-night views with hearth + lamps settled
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	shots["indoor_hearth_rain_night"] = await _place_and_settle_shot(
		"qa_indoor_hearth_rain_night_" + sfx + ".jpg",
		Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62, pilot.WaterMode.LAND, 130
	)
	shots["indoor_living_rain_night"] = await _place_and_settle_shot(
		"qa_indoor_living_rain_night_" + sfx + ".jpg",
		Vector3(-7.2, 4.30, -2.5), Vector3(-1.2, 3.55, -3.6), 1.62, pilot.WaterMode.LAND, 70
	)
	# Outdoor vegetation roots/back + coastal rocks in day
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	shots["outdoor_veg_rock_day"] = await _place_and_settle_shot(
		"qa_outdoor_veg_rock_day_" + sfx + ".jpg",
		Vector3(4.5, 2.35, 4.2), Vector3(-3.5, 2.85, 0.5), 1.62, pilot.WaterMode.LAND, 110
	)
	return shots

func _run_vis_hysteresis_matrix() -> Dictionary:
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	var x_seq: Array = []
	for pt in [
		["x_9.0_in", Vector3(9.0, 1.5, 2.0)],
		["x_10.5_hyst_keep_false", Vector3(10.5, 1.5, 2.0)],
		["x_11.6_enter_true", Vector3(11.6, 1.5, 2.0)],
		["x_10.5_hyst_keep_true", Vector3(10.5, 1.5, 2.0)],
		["x_9.4_exit_false", Vector3(9.4, 1.5, 2.0)],
	]:
		pilot.place_at_look(pt[1], pt[1] + Vector3(10, 0, 0), 1.62)
		pilot.water_mode = pilot.WaterMode.LAND
		for _i in 4:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		x_seq.append(_vis_state_snapshot(pt[0]))

	var z_seq: Array = []
	for pt in [
		["z_-15.5_enter_true", Vector3(15.0, 0.35, -15.5)],
		["z_-18.0_hyst_keep_true", Vector3(15.0, 0.35, -18.0)],
		["z_-22.5_exit_false", Vector3(15.0, 0.35, -22.5)],
		["z_-18.0_hyst_keep_false", Vector3(15.0, 0.35, -18.0)],
		["z_-15.5_reenter_true", Vector3(15.0, 0.35, -15.5)],
	]:
		pilot.place_at_look(pt[1], pt[1] + Vector3(-10, 0, -20), 0.66)
		pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
		for _i in 4:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		z_seq.append(_vis_state_snapshot(pt[0]))

	var wl: float = float(reef.waterline())
	var y_seq: Array = []
	for pt in [
		["y_boat_1.80", Vector3(39.5, wl + 1.80, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_surface_0.35", Vector3(39.5, wl + 0.35, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_just_above_0.14", Vector3(39.5, wl + 0.14, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_crest_0.06", Vector3(39.5, wl + 0.06, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_submerged_-0.35", Vector3(39.5, wl - 0.35, 11.0), pilot.WaterMode.SUBMERGED],
		["y_rise_0.09_hyst", Vector3(39.5, wl + 0.09, 11.0), pilot.WaterMode.SURFACE_SWIM],
		["y_rise_0.15_above", Vector3(39.5, wl + 0.15, 11.0), pilot.WaterMode.SURFACE_SWIM],
	]:
		pilot.place_at_look(pt[1], Vector3(40.6, -1.2, 11.6), 0.66)
		pilot.water_mode = pt[2]
		for _i in 30:
			app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
			reef.update_view(0.016, cam, app.lighting)
			await process_frame
		y_seq.append(_vis_state_snapshot(pt[0]))

	return {"xHysteresis": x_seq, "zHysteresis": z_seq, "waterlineHysteresis": y_seq}

func _run_shore_loop_r02_qa() -> Dictionary:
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
	return {
		"startXZ": [SHORE_START_XZ.x, SHORE_START_XZ.y],
		"startMode": start_mode,
		"seaMode": sea_mode,
		"downReached": down,
		"downMode": down_mode,
		"riseMode": rise_mode,
		"backReached": back,
		"finalMode": final_mode,
		"finalDistXZ": snappedf(final_dist, 0.0001),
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
			and down
			and down_mode == pilot.WaterMode.SUBMERGED
			and not bool(snap_down.aboveWaterFar)
			and int(snap_down.visibleTiles) == int(snap_down.activeTiles)
			and back
			and final_mode == pilot.WaterMode.LAND
			and not bool(snap_back.offshoreTownCull)
		),
	}

func _run_isolated_save_reload_gi_check() -> Dictionary:
	pilot.set_physics_process(true)
	pilot.set_process_unhandled_input(true)
	pilot.place_at_look(Vector3(-4.5, 4.30, -2.2), Vector3(-8.8, 3.55, -5.6), 1.62)
	pilot.water_mode = pilot.WaterMode.LAND
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	await _pause(0.4)
	var before_gi := _gi_audit_snapshot()
	var slot_path: String = app.session_path
	await _tap(KEY_F5)
	await _pause(0.45)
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
	var after_gi := _gi_audit_snapshot()
	var f9_sha := FileAccess.get_sha256(slot_path) if FileAccess.file_exists(slot_path) else ""
	return {
		"slotPathRedacted": "<ISOLATED_TMP_SLOT>",
		"f5Exists": f5_exists,
		"f5Sha256": f5_sha,
		"f9Sha256Stable": f5_exists and (f9_sha == f5_sha),
		"f5Meta": f5_meta,
		"giBeforeReload": {
			"demotedArrayLen": before_gi.demotedArrayLen,
			"demotedValid": before_gi.demotedValid,
			"demotedInvalidFreed": before_gi.demotedInvalidFreed,
			"demotedDynamic": before_gi.demotedDynamic,
			"outdoorsMultiMeshCount": before_gi.outdoorsMultiMeshCount,
			"outdoorsDynamicCount": before_gi.outdoorsDynamicCount,
		},
		"giAfterReload": {
			"demotedArrayLen": after_gi.demotedArrayLen,
			"demotedValid": after_gi.demotedValid,
			"demotedInvalidFreed": after_gi.demotedInvalidFreed,
			"demotedDynamic": after_gi.demotedDynamic,
			"outdoorsMultiMeshCount": after_gi.outdoorsMultiMeshCount,
			"outdoorsDynamicCount": after_gi.outdoorsDynamicCount,
		},
		"demotedArrayGrewOnReload": after_gi.demotedArrayLen > before_gi.demotedArrayLen,
		"freedDanglingRefsAccumulated": after_gi.demotedInvalidFreed > 0,
	}

func _run_tight_phase_vis_pairs() -> Dictionary:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	var vantages := [
		["vis_shallow_refract", Vector3(39.5, 0.35, 11.0), Vector3(40.6, -1.2, 11.6), 0.66, pilot.WaterMode.SURFACE_SWIM],
		["vis_offshore_to_town", Vector3(55.0, 1.85, -14.0), Vector3(-25.0, 5.0, -185.0), 0.66, pilot.WaterMode.SURFACE_SWIM],
		["vis_z_boundary_town", Vector3(28.0, 1.85, -15.5), Vector3(-20.0, 6.0, -190.0), 0.66, pilot.WaterMode.SURFACE_SWIM],
		["vis_boat_to_shore", Vector3(32.0, 1.85, 6.0), Vector3(-2.0, 3.0, -4.0), 0.66, pilot.WaterMode.SURFACE_SWIM],
		["vis_cottage_window", Vector3(-1.45, 4.25, -2.85), Vector3(25.0, 0.2, -2.5), 1.62, pilot.WaterMode.LAND],
	]
	var pairs := {}
	for v in vantages:
		var name: String = v[0]
		# First capture VIS=ON (GI stays OFF, matching process startup)
		app.worlds.set_perf_render_01_runtime(true, false)
		var shot_on := await _place_and_settle_shot("qa_" + name + "_vis_on.jpg", v[1], v[2], v[3], v[4], 14)
		# Immediately switch VIS=OFF (keep GI=OFF) for tight-phase <0.25s paired frame
		app.worlds.set_perf_render_01_runtime(false, false)
		var shot_off := await _place_and_settle_shot("qa_" + name + "_vis_off.jpg", v[1], v[2], v[3], v[4], 10)
		pairs[name] = {
			"visOn": shot_on,
			"visOff": shot_off,
			"surfaceClockDeltaS": snappedf(float(shot_off.surfaceClock) - float(shot_on.surfaceClock), 0.001),
		}
	# Verify full runtime rollback restoration at offshore pose
	app.worlds.set_perf_render_01_runtime(false, false)
	pilot.place_at_look(Vector3(39.5, 0.35, 11.0), Vector3(40.6, -1.2, 11.6), 0.66)
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	for _i in 6:
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
		await process_frame
	pairs["rollbackAllOffAudit"] = {
		"vis": _vis_state_snapshot("rollback_all_off"),
		"gi": _gi_audit_snapshot(),
	}
	return pairs

func _record_short_gi_window(phase: String) -> void:
	_qa_route.clear()
	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_oa01_surface_moving = false

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(22.2, 7.8)
	await _aim(Vector3(12.0, 0.0, 6.8))
	# Bounded GI & scene settle wait (4.5s, startup GI untouched — zero hot-switching!)
	await _pause(4.5)

	_data["route"] = _qa_route
	_data["entryTicksMs"] = Time.get_ticks_msec()
	_data["entryHost"] = _host_now()
	var h: Dictionary = _data.entryHost
	var age: float = Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and _nominal(h) and age >= 0.0 and age < 6.0 and h.pmsetThermWarn == false
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		return

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_oa01_surface_timing = true
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred([
		Vector2(18.5, 7.2),
		Vector2(27.5, 3.8),
		Vector2(34.0, -2.2),
		Vector2(27.5, 9.6),
		Vector2(18.5, 7.2),
	])
	await _window("qa_" + phase, 12.20)
	_oa01_surface_timing = false
	process_frame.disconnect(_on_sample_frame_s2a)
	_data["timerCpuMs"] = _cpu_ms_buf.duplicate()
	_data["timerGpuMs"] = _gpu_ms_buf.duplicate()
	_data["turns"] = _oa01_turns
	_data["windowTicksMs"] = _window_t0_ms
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame
	if _data.windows.is_empty():
		checks.recorded = false
		return
	var w: Dictionary = _data.windows[0]
	checks.recorded = float(w.secs) >= 12.0 and not w.rawFrameMs.is_empty()
	checks.focus = not _qa_route.is_empty() and _qa_route.all(func(r): return r.focused and not r.menu)
	var dist := 0.0
	for i in range(1, _oa01_surface_samples.size()):
		dist += _point(_oa01_surface_samples[i].feet).distance_to(_point(_oa01_surface_samples[i - 1].feet))
	_data["motion"] = {"distanceM": snappedf(dist, 0.01), "legs": _oa01_surface_legs}
	checks.validShortLap = dist > 30.0 and _oa01_surface_legs.size() >= 3 and _oa01_surface_samples.all(func(r): return r.waterMode == pilot.WaterMode.SURFACE_SWIM)
	_write_report()
	await _pause(5.3)

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	var phase := _arg("--qa-phase", "p1_gi_off_1")
	_data["qaPhase"] = phase
	_data["diagnosticOnly"] = true
	_data["startupGiAudit"] = _gi_audit_snapshot()
	_data["startupVisAudit"] = _vis_state_snapshot("startup")

	# 1. Always run the clean startup-level 12.2s independent GI segment FIRST
	await _record_short_gi_window(phase)

	# 2. Strictly outside the timed window, execute phase-specific independent QA checks
	if _stop.is_empty() and checks.get("recorded", false):
		if phase == "p1_gi_off_1":
			_data["giVisualSuite"] = await _capture_gi_visual_suite("gi_off")
		elif phase == "p2_gi_on":
			_data["giVisualSuite"] = await _capture_gi_visual_suite("gi_on")
			_data["visHysteresisMatrix"] = await _run_vis_hysteresis_matrix()
			_data["shoreLoopR02Qa"] = await _run_shore_loop_r02_qa()
			checks.shoreLoopR02QaPassed = bool(_data.shoreLoopR02Qa.passed)
			_data["isolatedSaveReloadGiCheck"] = await _run_isolated_save_reload_gi_check()
		elif phase == "p3_gi_off_2":
			_data["visTightPhasePairs"] = await _run_tight_phase_vis_pairs()

	_write_report()
	await _pause(1.5)
	await _align_clean_logger_exit()
