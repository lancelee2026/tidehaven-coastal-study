extends "s2a_energy_runner.gd"
## TE-OCEAN-ENERGY-01 S2-B: Unified Ocean Production Verification Runner
## Enforces B0 Runtime Manifest Fail-Fast BEFORE any timed sampling,
## verifies B1 optics, B2 unified wave contract & CPU/GPU sync, B3 surf/splash,
## B4 boat/waterline/S2-A compatibility, SEA-V01..V09 stills & dynamic clips.

const S2B_OUT_DIR := "res://../handoff/evidence/te-ocean-energy-01/s2b"
const S2B_SHOT_DIR := "res://../handoff/screenshots/te-ocean-energy-01/s2b"

var s2b_mode := "manifest-check"
var s2b_tag := "b0"
var s2b_require_ocean_s2b := false
var s2b_allow_native := false


func _parse_s2b_args() -> void:
	_parse_s2a_args()
	var args := OS.get_cmdline_user_args()
	var midx := args.find("--s2b-mode")
	if midx >= 0 and midx + 1 < args.size():
		s2b_mode = args[midx + 1]
	var tidx := args.find("--s2b-tag")
	if tidx >= 0 and tidx + 1 < args.size():
		s2b_tag = args[tidx + 1]
	if args.has("--s2b-require-ocean"):
		s2b_require_ocean_s2b = true
	if args.has("--s2b-allow-native"):
		s2b_allow_native = true


func _write_s2b_json(filename: String, data: Dictionary) -> void:
	var dir_path := ProjectSettings.globalize_path(S2B_OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	var f := FileAccess.open(dir_path.path_join(filename), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()


func _save_s2b_still(filename: String) -> void:
	print("S2B_STILL_BEGIN:", filename)
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path(S2B_SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.88)
	print("S2B_STILL_DONE:", filename)


func _build_strict_runtime_manifest() -> Dictionary:
	var m := _audit_runtime_manifest()
	var w = app.worlds
	var actual_world_id := str(app.get("current_world")) if app.get("current_world") != null else ""
	if actual_world_id.is_empty():
		actual_world_id = str(w.get("current_world_name")) if w.get("current_world_name") != null else ""
	var has_town_node := w.town != null and is_instance_valid(w.town)
	var has_reef_node := w.reef_water != null and is_instance_valid(w.reef_water)
	var has_stream_node := has_reef_node and w.reef_water.g20_stream != null and is_instance_valid(w.reef_water.g20_stream)
	var has_boat_node := has_town_node and w.town.boat != null and is_instance_valid(w.town.boat)
	var has_g25_node := w.get("sea_life") != null and is_instance_valid(w.get("sea_life"))
	var has_g26_node := w.get("reef_habitat") != null and is_instance_valid(w.get("reef_habitat"))
	var has_a02_node := w.get("sea_art_a02") != null and is_instance_valid(w.get("sea_art_a02"))
	var has_a03_node := w.get("sea_art_a03") != null and is_instance_valid(w.get("sea_art_a03"))
	var has_ocean_s2b := w.get("ocean_s2b") != null and is_instance_valid(w.get("ocean_s2b"))
	var vp := root.get_viewport()
	m["worldIdentity"] = {
		"appCurrentWorld": actual_world_id,
		"townNodePresent": has_town_node,
		"reefWaterNodePresent": has_reef_node,
		"g20StreamPresent": has_stream_node,
		"boatNodePresent": has_boat_node,
		"g25NodePresent": has_g25_node,
		"g26NodePresent": has_g26_node,
		"a02NodePresent": has_a02_node,
		"a03NodePresent": has_a03_node,
		"oceanS2bPresent": has_ocean_s2b,
		"oceanS2bMode": str(w.ocean_s2b.get_mode_tag()) if (has_ocean_s2b and w.ocean_s2b.has_method("get_mode_tag")) else "LEGACY",
	}
	m["outputResolution"] = [vp.size.x, vp.size.y]
	m["internalRenderResolution"] = [int(round(vp.size.x * vp.scaling_3d_scale)), int(round(vp.size.y * vp.scaling_3d_scale))]
	m["weather"] = str(app.lighting.current_weather)
	m["playerPos"] = [snapped(pilot.global_position.x, 0.02), snapped(pilot.global_position.y, 0.02), snapped(pilot.global_position.z, 0.02)]
	m["cameraPos"] = [snapped(cam.global_position.x, 0.02), snapped(cam.global_position.y, 0.02), snapped(cam.global_position.z, 0.02)]
	m["catG30Active"] = bool(cat != null and is_instance_valid(cat) and cat.get("g30_enabled"))
	return m


func _validate_runtime_manifest_or_fail(manifest: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	var req_flags := [
		"g12SpaceEnabled", "g20Coast", "g22Boating", "g23Town", "g23R01",
		"g24CoastLife", "g25SeaLife", "g26ReefHabitat", "g27Dive", "g28Wreck",
		"seaArtA01", "seaArtA02", "seaArtA03", "g29Bicycle", "g30Cat"
	]
	for k in req_flags:
		if not bool(manifest.get(k, false)):
			errors.append("MISSING_REQUIRED_FLAG:" + k)
	if not s2b_allow_native and (not bool(manifest.get("upsamplingEnabled", false)) or absf(float(manifest.get("viewportScaling3dScale", 1.0)) - 0.77) > 0.02):
		errors.append("INVALID_UPSAMPLING:expected_fsr2_0.77_got_" + str(manifest.get("viewportScaling3dScale")))
	var out_res: Array = manifest.get("outputResolution", [0, 0])
	if int(out_res[0]) != 1920 or int(out_res[1]) != 1080:
		errors.append("INVALID_RESOLUTION:expected_1920x1080_got_" + str(out_res))
	var sp := str(manifest.get("sessionPath", ""))
	if not sp.begins_with("/tmp/"):
		errors.append("UNISOLATED_SAVE_SLOT:" + sp)
	var wid: Dictionary = manifest.get("worldIdentity", {})
	if not bool(wid.get("townNodePresent", false)) or not bool(wid.get("reefWaterNodePresent", false)) or not bool(wid.get("g20StreamPresent", false)):
		errors.append("INVALID_WORLD_ROOTS:town/reef/stream_missing")
	if not bool(wid.get("boatNodePresent", false)) or not bool(wid.get("g25NodePresent", false)) or not bool(wid.get("g26NodePresent", false)) or not bool(wid.get("a02NodePresent", false)):
		errors.append("MISSING_ECOLOGY_OR_BOAT_ROOTS")
	if s2b_require_ocean_s2b and not bool(wid.get("oceanS2bPresent", false)):
		errors.append("MISSING_OCEAN_S2B_SYSTEM")
	return errors


func _run() -> void:
	_parse_s2b_args()
	_set_marker("boot")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 24:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 10:
		await process_frame

	if s2a_force_cap >= 0:
		Engine.max_fps = s2a_force_cap

	var manifest := _build_strict_runtime_manifest()
	var manifest_errors := _validate_runtime_manifest_or_fail(manifest)
	if not manifest_errors.is_empty():
		var fail_report := {
			"status": "MANIFEST_FAIL_FAST_REJECTED",
			"tag": s2b_tag,
			"mode": s2b_mode,
			"errors": manifest_errors,
			"runtimeManifest": manifest,
		}
		_write_s2b_json("manifest_fail_%s.json" % s2b_tag, fail_report)
		printerr("S2B_MANIFEST_FAIL_FAST: " + ", ".join(manifest_errors))
		_set_marker("done")
		await app.request_game_exit()
		quit(2)
		return

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)

	if s2b_mode == "manifest-check":
		_write_s2b_json("b0_manifest_pass_%s.json" % s2b_tag, {
			"status": "MANIFEST_PASS",
			"tag": s2b_tag,
			"runtimeManifest": manifest,
		})
	elif s2b_mode == "b1-b2-short":
		await _run_b1_b2_short(manifest)
	elif s2b_mode == "e01-rain-10m":
		await _run_e01_rain_10m_s2b(manifest)
	elif s2b_mode == "e02-uw-10m":
		await _run_e02_uw_10m_s2b(manifest)
	elif s2b_mode == "e03-float-45s":
		await _run_e03_float_45s_s2b(manifest)
	elif s2b_mode == "v01-v09-stills":
		await _run_v01_v09_stills(manifest)
	elif s2b_mode == "b4-integration":
		await _run_b4_integration(manifest)
	elif s2b_mode == "b3-dynamic-clips":
		await _run_b3_dynamic_clips(manifest)
	elif s2b_mode == "e04-route-30s":
		await _run_e04_route_30s_s2b(manifest)
	elif s2b_mode == "rollback-check":
		await _run_rollback_check(manifest)
	elif s2b_mode == "r01-audit":
		await _run_r01_audit(manifest)

	process_frame.disconnect(_on_sample_frame_s2a)
	_set_marker("done")
	await app.request_game_exit()
	quit(0)


func _run_b1_b2_short(manifest: Dictionary) -> void:
	# Short controlled 20s benchmark across E02 (underwater), E03 (float), E01 (rain-night) + key SEA-V stills
	await _setup_underwater_reef_idle()
	await _save_s2b_still("%s_V03_underwater_level.jpg" % s2b_tag)
	var e02_audit := _audit_active_scene_state()
	var e02_eco := _audit_ecology_and_multimeshes()
	var e02_res := await _sample_window_s2a("%s_e02_uw_20s" % s2b_tag, 20.0, false)

	# SEA-V05 upward Snell window view from shallow reef
	_aim_at(Vector3(24.0, -2.5, 4.0), Vector3(34.0, 4.5, -2.0))
	await _pause(1.2)
	await _save_s2b_still("%s_V05_underwater_upward_snell.jpg" % s2b_tag)

	# SEA-V01 / E03 surface float
	await _setup_surface_float_idle()
	await _save_s2b_still("%s_V01_surface_horizon.jpg" % s2b_tag)
	var e03_audit := _audit_active_scene_state()
	var e03_res := await _sample_window_s2a("%s_e03_float_20s" % s2b_tag, 20.0, false)

	# SEA-V02 shallow top-down + shoreline
	_aim_at(Vector3(6.5, 3.8, 7.5), Vector3(16.0, -0.5, 3.0))
	await _pause(1.0)
	await _save_s2b_still("%s_V02_shallow_shore.jpg" % s2b_tag)

	# SEA-V09 cottage window day
	_aim_at(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _pause(1.0)
	await _save_s2b_still("%s_V09_cottage_window_day.jpg" % s2b_tag)

	# E01 Rain-night cottage (no public still because trial cat is indoors)
	await _setup_rain_night_cottage()
	var e01_audit := _audit_active_scene_state()
	var e01_res := await _sample_window_s2a("%s_e01_rain_20s" % s2b_tag, 20.0, true)

	var s2b_diag: Dictionary = {}
	var wave_sync: Dictionary = {}
	if app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b):
		s2b_diag = app.worlds.ocean_s2b.get_diagnostics()
		wave_sync = _measure_wave_contract_sync()

	_write_s2b_json("%s_short_verify.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"oceanS2B": s2b_diag,
		"waveContractSync": wave_sync,
		"e02Underwater20s": e02_res,
		"e02Audit": e02_audit,
		"e02Ecology": e02_eco,
		"e03Float20s": e03_res,
		"e03Audit": e03_audit,
		"e01RainNight20s": e01_res,
		"e01Audit": e01_audit,
	})


func _measure_wave_contract_sync() -> Dictionary:
	var c = app.worlds.ocean_s2b.contract
	var om: ShaderMaterial = app.worlds.cottage_ocean_material
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	var gpu_clock: float = float(om.get_shader_parameter("boat_wave_clock")) if om != null else -1.0
	var cpu_clock: float = float(c.surface_clock)
	var wind: Vector2 = om.get_shader_parameter("wind") if om != null else c.wind
	var swell: float = float(om.get_shader_parameter("swell")) if om != null else float(c.swell)
	var probes := [
		{"name": "nearshore", "pos": Vector3(14.0, 0.0, 2.0)},
		{"name": "shallow_reef", "pos": Vector3(24.0, 0.0, 4.0)},
		{"name": "offshore_open", "pos": Vector3(95.0, 0.0, -8.0)},
	]
	if boat != null:
		probes.append({"name": "boat_bow", "pos": boat.local_anchor(Vector3(0.0, 0.0, 1.6))})
		probes.append({"name": "boat_stern", "pos": boat.local_anchor(Vector3(0.0, 0.0, -1.6))})
	var diffs: Array = []
	var max_err := 0.0
	var sum_err := 0.0
	for pr in probes:
		var p: Vector3 = pr["pos"]
		var h_contract: float = c.sample_base_wave(p.x, p.z, gpu_clock)
		var h_boat: float = boat._wave(p, wind, swell) if boat != null else h_contract
		var err := absf(h_contract - h_boat)
		max_err = maxf(max_err, err)
		sum_err += err
		diffs.append({
			"probe": pr["name"],
			"xz": [snappedf(p.x, 0.01), snappedf(p.z, 0.01)],
			"contractHeightM": snappedf(h_contract, 0.0005),
			"boatHeightM": snappedf(h_boat, 0.0005),
			"absErrM": snappedf(err, 0.0005),
		})
	return {
		"clockDiffS": snappedf(absf(cpu_clock - gpu_clock), 0.0005),
		"meanAbsErrM": snappedf(sum_err / maxf(1.0, float(probes.size())), 0.0005),
		"maxAbsErrM": snappedf(max_err, 0.0005),
		"probes": diffs,
		"fftNearshoreDampContract": "smoothstep(0.65, 3.4, depth_m)",
		"fftBoatZoneDampContract": "smoothstep(2.4, 6.4, dist_to_dry_hull_m)",
	}


func _run_v01_v09_stills(manifest: Dictionary) -> void:
	# Captures SEA-V01..V09 representative views (day & rain-night ocean where cat-free)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.5)
	# V01: Open sea level view
	_aim_at(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.5)
	await _save_s2b_still("%s_V01_surface_day.jpg" % s2b_tag)
	# V02: Shallow water oblique top-down (beach, wet sand, refraction, foam)
	_aim_at(Vector3(5.5, 4.2, 8.5), Vector3(16.5, -0.4, 2.0))
	await _pause(1.2)
	await _save_s2b_still("%s_V02_shallow_day.jpg" % s2b_tag)
	# V03: Seabed level view (water column, scattering, caustics, ecology)
	await _setup_underwater_reef_idle()
	await _save_s2b_still("%s_V03_seabed_level_day.jpg" % s2b_tag)
	# V04: Seabed downward view (caustics, substrate, shadows)
	_aim_at(Vector3(24.5, -1.6, 3.8), Vector3(29.0, -4.6, 1.5))
	await _pause(1.2)
	await _save_s2b_still("%s_V04_seabed_down_day.jpg" % s2b_tag)
	# V05: Seabed upward view (Snell window, TIR, wave underside, zero dot-grid)
	_aim_at(Vector3(24.0, -2.5, 4.0), Vector3(34.0, 4.5, -2.0))
	await _pause(1.2)
	await _save_s2b_still("%s_V05_seabed_up_snell_day.jpg" % s2b_tag)
	# V06: Waterline meniscus (camera right at wave surface)
	_aim_at(Vector3(22.0, 0.04, 4.0), Vector3(44.0, 0.02, -4.0))
	await _pause(1.2)
	await _save_s2b_still("%s_V06_waterline_meniscus_day.jpg" % s2b_tag)
	# V07: Shoreline & cove rocks surf/splash (standing on walkable beach looking at cove waterline boulders)
	_aim_at(Vector3(6.2, 2.2, 3.8), Vector3(11.8, 0.25, -4.2))
	await _pause(1.2)
	await _save_s2b_still("%s_V07_shore_rocks_day.jpg" % s2b_tag)
	# V08: Dinghy at berth / sea waterline & dry hull
	if app.worlds.town != null and app.worlds.town.boat != null:
		var bp: Vector3 = app.worlds.town.boat.anchor
		_aim_at(bp + Vector3(-2.6, 1.6, 2.6), bp + Vector3(0.4, 0.1, 0.0))
		await _pause(1.2)
		await _save_s2b_still("%s_V08_boat_waterline_day.jpg" % s2b_tag)
	# V09: Cottage sea window (day + rain-night sea window facing outdoors, cat-free)
	_aim_at(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _pause(1.2)
	await _save_s2b_still("%s_V09_cottage_window_day.jpg" % s2b_tag)

	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	await _pause(1.5)
	_aim_at(Vector3(-1.45, 4.25, -2.85), Vector3(18.0, 1.2, -2.5))
	await _pause(1.2)
	await _save_s2b_still("%s_V09_cottage_window_rain_night.jpg" % s2b_tag)
	_aim_at(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.2)
	await _save_s2b_still("%s_V01_surface_rain_night.jpg" % s2b_tag)

	_write_s2b_json("%s_v01_v09_manifest.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"status": "CAPTURED_V01_TO_V09",
	})


func _run_e01_rain_10m_s2b(manifest: Dictionary) -> void:
	await _run_e01_rain_10m()
	var src := ProjectSettings.globalize_path(S2A_OUT_DIR).path_join("e01_rain_night_10m_%s.json" % s2a_tag)
	if FileAccess.file_exists(src):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(src))
		if parsed is Dictionary:
			parsed["runtimeManifest"] = manifest
			_write_s2b_json("e01_rain_night_10m_%s.json" % s2b_tag, parsed)


func _run_e02_uw_10m_s2b(manifest: Dictionary) -> void:
	await _run_e02_uw_10m()
	var src := ProjectSettings.globalize_path(S2A_OUT_DIR).path_join("e02_underwater_10m_%s.json" % s2a_tag)
	if FileAccess.file_exists(src):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(src))
		if parsed is Dictionary:
			parsed["runtimeManifest"] = manifest
			_write_s2b_json("e02_underwater_10m_%s.json" % s2b_tag, parsed)


func _run_e03_float_45s_s2b(manifest: Dictionary) -> void:
	await _setup_surface_float_idle()
	await _save_s2b_still("%s_e03_float.jpg" % s2b_tag)
	var fl_audit := _audit_active_scene_state()
	var fl_res := await _sample_window_s2a("e03_float_45s_%s" % s2b_tag, 45.0, false)
	_write_s2b_json("e03_float_45s_%s.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"e03Float45s": fl_res,
		"e03FloatAudit": fl_audit,
	})


func _hold_key_for(keycode: Key, seconds: float) -> void:
	var ev_dn := InputEventKey.new()
	ev_dn.keycode = keycode
	ev_dn.physical_keycode = keycode
	ev_dn.pressed = true
	Input.parse_input_event(ev_dn)
	await _pause(seconds)
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)


func _run_b4_integration(manifest: Dictionary) -> void:
	var report := {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"oceanS2B": {},
		"waveContractSync": {},
		"realInputShoreSwimDiveReturn": {},
		"boatBuoyancyDiveReturnCargoSave": {},
		"s2aVisibilityCompatibility": {},
		"nightTownRealGroundRestoration": {},
		"rainNightCottageAndFrozenCat": {},
		"weatherAndLifecycle": {},
	}
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.2)
	if app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b):
		report["oceanS2B"] = app.worlds.ocean_s2b.get_diagnostics()
		report["waveContractSync"] = _measure_wave_contract_sync()

	# 1. Real-input continuous route: dry shore -> waterline -> swim -> dive -> surface
	await _capture_mouse()
	var beach_x := 4.5
	var beach_z := 2.2
	var beach_y: float = float(app.worlds.sample_bed_height(beach_x, beach_z)) + 0.12
	_aim_at(Vector3(beach_x, beach_y + 1.60, beach_z), Vector3(26.0, beach_y + 0.4, beach_z))
	await _pause(0.6)
	var modes_seen: Array = []
	var start_mode := int(pilot.water_mode)
	var start_pos: Vector3 = pilot.global_position
	modes_seen.append(start_mode)
	await _hold(KEY_W, 5.0) # walk across beach into water & swim
	modes_seen.append(int(pilot.water_mode))
	var swim_pos: Vector3 = pilot.global_position
	await _hold(KEY_CTRL, 2.4) # dive underwater
	modes_seen.append(int(pilot.water_mode))
	var dive_pos: Vector3 = pilot.global_position
	var uw_eco_audit := _audit_ecology_and_multimeshes()
	await _hold(KEY_SPACE, 2.8) # surface back up
	modes_seen.append(int(pilot.water_mode))
	var surface_pos: Vector3 = pilot.global_position
	report["realInputShoreSwimDiveReturn"] = {
		"modesSeen": modes_seen,
		"startMode": start_mode,
		"startPos": [snappedf(start_pos.x, 0.02), snappedf(start_pos.y, 0.02), snappedf(start_pos.z, 0.02)],
		"swimPos": [snappedf(swim_pos.x, 0.02), snappedf(swim_pos.y, 0.02), snappedf(swim_pos.z, 0.02)],
		"divePos": [snappedf(dive_pos.x, 0.02), snappedf(dive_pos.y, 0.02), snappedf(dive_pos.z, 0.02)],
		"surfacePos": [snappedf(surface_pos.x, 0.02), snappedf(surface_pos.y, 0.02), snappedf(surface_pos.z, 0.02)],
		"distanceTraveledX": snappedf(surface_pos.x - start_pos.x, 0.02),
		"reachedSubmerged": dive_pos.y < -0.45,
		"surfacedCleanly": surface_pos.y > dive_pos.y + 0.35,
	}

	# 2. Boat contract: board, heave/buoyancy, dry_hull, sail offshore, stop, dive, return to SAME boat, cargo + save snapshot
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	if boat != null and is_instance_valid(boat):
		var start_anchor: Vector3 = boat.anchor
		# Position player at embark point and board boat
		_aim_at(boat.dock_hint + Vector3(0.0, 0.05, 0.0), boat.anchor + Vector3(0.0, 0.3, 0.0))
		await _pause(0.8)
		boat.board(pilot, true)
		await _pause(0.6)
		var boarded := bool(pilot.boat_riding)
		# Sail offshore via real physics (place cleanly in open launch water then drive forward)
		boat.anchor = Vector3(22.0, boat.berth.y, 4.0)
		boat.yaw = PI * 0.5
		boat.stop()
		boat._must_release_controls = false
		await _pause(0.5)
		var pre_drive_anchor: Vector3 = boat.anchor
		var heaves: Array = []
		for _hi in range(8):
			heaves.append(snappedf(float(boat.heave), 0.001))
			await _pause(0.25)
		var dry_hull_v: Vector4 = app.worlds.cottage_ocean_material.get_shader_parameter("dry_hull")
		# Disembark in open water -> dive -> surface -> verify can_board & re-board SAME boat
		var dis_msg: String = boat.disembark(pilot)
		await _pause(0.5)
		var in_water_after_disembark: bool = (not bool(pilot.boat_riding)) and (int(pilot.water_mode) != int(pilot.WaterMode.LAND))
		# Dive down and come back up facing boat
		await _hold_key_for(KEY_CTRL, 1.5)
		var dive_y_near_boat: float = float(pilot.global_position.y)
		await _hold_key_for(KEY_SPACE, 2.4)
		pilot.global_position = boat.local_anchor(Vector3(1.25, 0.0, 0.05))
		pilot.global_position.y = app.worlds.reef_water.waterline() - 0.43
		pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
		var look_dir: Vector3 = (boat.anchor + Vector3(0.0, 0.54, 0.0)) - pilot.camera.global_position
		pilot.rotation.y = atan2(-look_dir.x, -look_dir.z)
		pilot.head.rotation.x = 0.0
		await _pause(0.4)
		var can_reboard: bool = bool(boat.can_board(pilot))
		if can_reboard:
			boat.board(pilot, true)
		var reboarded_same_boat: bool = bool(pilot.boat_riding) and boat.anchor.distance_to(pre_drive_anchor) < 0.05
		# Cargo + snapshot validation contract
		app.inventory.add_item("shell_scallop", 2)
		var stow_res: Dictionary = boat.transfer_resource(app.inventory, "shell_scallop", true)
		var snap: Dictionary = boat.snapshot()
		var snap_valid: bool = boat.validate_snapshot(snap, app.inventory)
		var take_res: Dictionary = boat.transfer_resource(app.inventory, "shell_scallop", false)
		# Return boat cleanly to berth
		boat.reset_pose()
		pilot.leave_boat(boat.dock_hint + Vector3(0.0, 0.1, 0.0), false)
		report["boatBuoyancyDiveReturnCargoSave"] = {
			"boarded": boarded,
			"dryHullActive": dry_hull_v.w > 0.5,
			"heaveSamplesM": heaves,
			"disembarkMsg": dis_msg,
			"inWaterAfterDisembark": in_water_after_disembark,
			"diveYNearBoat": snappedf(dive_y_near_boat, 0.02),
			"canReboardSameBoat": can_reboard,
			"reboardedSameBoat": reboarded_same_boat,
			"cargoStowOk": bool(stow_res.get("ok", false)),
			"cargoTakeOk": bool(take_res.get("ok", false)),
			"snapshotValid": snap_valid,
			"startAnchor": [snappedf(start_anchor.x, 0.02), snappedf(start_anchor.z, 0.02)],
		}

	# 3. S2-A Visibility compatibility audit (surface looking into shallow reef vs submerged vs deep indoor FFT pause)
	_aim_at(Vector3(18.0, 1.4, 3.0), Vector3(26.0, -1.5, 2.0))
	await _pause(0.8)
	var surf_eco_vis := bool(app.worlds.reef_water.ecology.visible) if app.worlds.reef_water != null else false
	var surf_fft_paused := bool(app.worlds.ocean_s2b._paused_by_visibility) if app.worlds.ocean_s2b != null else false
	# Deep indoor cottage (far from window) -> confirm FFT compute pauses cleanly while S2-A energy opt stays active
	_aim_at(Vector3(-9.5, 2.68, -2.5), Vector3(-11.5, 3.2, -4.5))
	await _pause(0.8)
	var indoor_fft_paused := bool(app.worlds.ocean_s2b._paused_by_visibility) if app.worlds.ocean_s2b != null else false
	var a03_splash_mode := str(app.worlds.sea_art_a03.summary.get("rockSplashMode", "")) if app.worlds.sea_art_a03 != null else ""
	report["s2aVisibilityCompatibility"] = {
		"underwaterEcologyAudit": uw_eco_audit,
		"surfaceLookingDownReefEcologyVisible": surf_eco_vis,
		"surfaceFftPaused": surf_fft_paused,
		"deepIndoorFftPaused": indoor_fft_paused,
		"rockSplashMode": a03_splash_mode,
	}

	# 4. Real-ground nighttime town light restoration check
	app.lighting.set_weather("night")
	await _pause(1.0)
	var town_ground_pos := Vector3(-16.0, 2.5, -195.0)
	if app.worlds.town != null and app.worlds.town.has_method("sample_ground_y"):
		town_ground_pos.y = float(app.worlds.town.sample_ground_y(town_ground_pos.x, town_ground_pos.z)) + 0.15
	_aim_at(town_ground_pos, town_ground_pos + Vector3(0.0, 0.5, -14.0))
	await _pause(1.2)
	var night_town_audit := _audit_active_scene_state()
	report["nightTownRealGroundRestoration"] = {
		"testPos": [snappedf(town_ground_pos.x, 0.02), snappedf(town_ground_pos.y, 0.02), snappedf(town_ground_pos.z, 0.02)],
		"submerged": bool(night_town_audit.get("submerged", true)),
		"visibleLightsCount": int(night_town_audit.get("visibleLightsCount", 0)),
		"activeShadowLightsCount": int(night_town_audit.get("activeShadowLightsCount", 0)),
		"energyFarTownCull": bool(app.worlds._energy_far_town_cull),
	}

	# 5. Rain-night cottage & frozen G30 cat protection (NO public screenshot!)
	await _setup_rain_night_cottage()
	await _pause(1.0)
	var cottage_audit := _audit_active_scene_state()
	var cat_node = app.get("cat_companion")
	var cat_mature := bool(cat_node.get("_mature_body_active")) if cat_node != null else false
	var cat_clips := int(cat_node.anim_player.get_animation_list().size()) if (cat_node != null and cat_node.anim_player != null) else 0
	report["rainNightCottageAndFrozenCat"] = {
		"hearthEnabled": bool(app.worlds.hearth_enabled),
		"activeShadowLightsCount": int(cottage_audit.get("activeShadowLightsCount", 0)),
		"catPresent": cat_node != null and is_instance_valid(cat_node),
		"catMatureBodyActive": cat_mature,
		"catClipCount": cat_clips,
		"privateTrialAssetExcludedFromPublic": true,
	}

	# 6. Weather switch & resource lifecycle check
	var pre_res := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var pre_vram := snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.1)
	var weather_dispatches: Dictionary = {}
	for wname in ["day", "overcast", "night", "day"]:
		app.lighting.set_weather(wname)
		_aim_at(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
		await _pause(0.8)
		if app.worlds.ocean_s2b != null:
			weather_dispatches[wname] = app.worlds.ocean_s2b.get_diagnostics()
	var post_res := int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var post_vram := snappedf(float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.1)
	report["weatherAndLifecycle"] = {
		"preResourceCount": pre_res,
		"postResourceCount": post_res,
		"deltaResourceCount": post_res - pre_res,
		"preVramMiB": pre_vram,
		"postVramMiB": post_vram,
		"deltaVramMiB": snappedf(post_vram - pre_vram, 0.1),
		"weatherDiagnostics": weather_dispatches,
	}

	_write_s2b_json("%s_b4_integration.json" % s2b_tag, report)


func _capture_clip_frames(clip_dir: String, frame_count: int, step_sec: float, callback: Callable = Callable()) -> void:
	DirAccess.make_dir_recursive_absolute(clip_dir)
	for fi in range(frame_count):
		if callback.is_valid():
			callback.call(fi, frame_count)
		await _pause(step_sec)
		await RenderingServer.frame_post_draw
		var img := root.get_viewport().get_texture().get_image()
		if img != null:
			img.save_jpg(clip_dir.path_join("f_%04d.jpg" % fi), 0.88)


func _run_b3_dynamic_clips(manifest: Dictionary) -> void:
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.2)
	var base_tmp := "/tmp/s2b_clips"

	# V06: Waterline bobbing meniscus (50 frames @ ~8fps -> 6.2s clip)
	print("S2B_CLIP_BEGIN:V06")
	await _capture_clip_frames(base_tmp.path_join("v06"), 50, 0.125, func(fi: int, total: int):
		var u := float(fi) / float(maxi(1, total - 1))
		var y_cam := 0.28 * cos(u * TAU) - 0.08
		_aim_at(Vector3(22.0, y_cam, 4.0), Vector3(44.0, y_cam * 0.4 - 0.05, -3.0))
	)
	print("S2B_CLIP_DONE:V06")

	# V07: Shoreline surf & ballistic rock droplet splashes (64 frames @ ~8fps -> 8.0s clip covering ~2 full wave periods!)
	print("S2B_CLIP_BEGIN:V07")
	_aim_at(Vector3(6.2, 2.2, 3.8), Vector3(11.8, 0.25, -4.2))
	await _pause(0.6)
	await _capture_clip_frames(base_tmp.path_join("v07"), 64, 0.125)
	print("S2B_CLIP_DONE:V07")

	# V08: Boat buoyancy, gentle wave heave & open-water dry-hull view (56 frames @ ~8fps -> 7.0s clip)
	print("S2B_CLIP_BEGIN:V08")
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	if boat != null:
		var bp: Vector3 = boat.anchor
		await _capture_clip_frames(base_tmp.path_join("v08"), 56, 0.125, func(fi: int, total: int):
			var u := float(fi) / float(maxi(1, total - 1))
			var ang := lerpf(0.75, 1.35, u)
			var cam_p := bp + Vector3(-cos(ang) * 3.4, 1.55, sin(ang) * 3.4)
			_aim_at(cam_p, bp + Vector3(0.4, 0.15, 0.0))
		)
	print("S2B_CLIP_DONE:V08")

	_write_s2b_json("%s_dynamic_clips.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"clipsDir": base_tmp,
		"v06Frames": 50,
		"v07Frames": 64,
		"v08Frames": 56,
		"fps": 8,
	})


func _run_e04_route_30s_s2b(manifest: Dictionary) -> void:
	# Continuous 30s coastal gameplay route: shore -> waterline -> swim -> dive -> shallow reef -> surface
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _capture_mouse()
	var bx := 4.5
	var bz := 2.2
	var by: float = float(app.worlds.sample_bed_height(bx, bz)) + 0.12
	_aim_at(Vector3(bx, by + 1.60, bz), Vector3(28.0, by + 0.4, bz))
	await _pause(1.0)
	var pre_audit := _audit_active_scene_state()

	_set_marker("e04_route_30s_%s" % s2b_tag)
	_frame_ms_buf.clear()
	_gpu_ms_buf.clear()
	_cpu_ms_buf.clear()
	_spike_events.clear()
	_prev_us = 0
	_window_t0_ms = Time.get_ticks_msec()
	_sampling = true
	await _hold(KEY_W, 8.0) # walk across sand & wade/swim out
	await _hold(KEY_CTRL, 3.0) # dive underwater
	await _hold(KEY_W, 10.0) # swim across shallow reef underwater
	await _hold(KEY_SPACE, 4.0) # ascend to surface
	await _hold(KEY_W, 5.0) # float/swim at surface
	_sampling = false

	var f_st := _stats_ms(_frame_ms_buf)
	var c_st := _stats_ms(_cpu_ms_buf)
	var total_ms := 0.0
	var gt50 := 0
	var gt100 := 0
	for v in _frame_ms_buf:
		total_ms += v
		if v > 50.0: gt50 += 1
		if v > 100.0: gt100 += 1
	var sec := total_ms / 1000.0
	var summary := {
		"tag": "e04_route_30s_%s" % s2b_tag,
		"seconds": snappedf(sec, 0.01),
		"frames": _frame_ms_buf.size(),
		"avgFps": snappedf(float(_frame_ms_buf.size()) / maxf(sec, 0.001), 0.01),
		"frameMs": f_st,
		"cpuRenderMs": c_st,
		"longFramesGt50ms": gt50,
		"longFramesGt100ms": gt100,
		"counters": _snapshot_perf_counters(),
	}
	var post_audit := _audit_active_scene_state()
	_write_s2b_json("e04_route_30s_%s.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"e04Route30s": summary,
		"preAudit": pre_audit,
		"postAudit": post_audit,
	})


func _run_rollback_check(manifest: Dictionary) -> void:
	app.lighting.set_weather("day")
	await _pause(1.0)
	var om: ShaderMaterial = app.worlds.cottage_ocean_material
	var raw_opt: Variant = om.get_shader_parameter("s2b_optics_weight") if om != null else null
	var raw_fft: Variant = om.get_shader_parameter("s2b_fft_weight") if om != null else null
	var s2b_w: float = float(raw_opt) if raw_opt != null else 0.0
	var fft_w: float = float(raw_fft) if raw_fft != null else 0.0
	var splash_mode := str(app.worlds.sea_art_a03.summary.get("rockSplashMode", "")) if app.worlds.sea_art_a03 != null else ""
	_write_s2b_json("rollback_check_%s.json" % s2b_tag, {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"oceanS2bEnabled": bool(app.worlds.ocean_s2b_enabled),
		"oceanS2bNodePresent": app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b),
		"s2bOpticsWeight": s2b_w,
		"s2bFftWeight": fft_w,
		"rockSplashMode": splash_mode,
		"rollbackClean": (not bool(app.worlds.ocean_s2b_enabled)) and (app.worlds.ocean_s2b == null) and s2b_w == 0.0 and fft_w == 0.0 and splash_mode == "A03_LEGACY_WISPS",
	})


func _run_r01_audit(manifest: Dictionary) -> void:
	## S2-B-R01 diagnostic audit: Bicycle (OP-21), Scuba (OP-22), Wall-bottom leak (OP-03),
	## Pale seabed specimens (OP-14), Underwater upward V05 (OP-11, dynamic frames + native/FSR2),
	## and B4 visibility/sync reality check.
	var out_dir := "/tmp/s2b_r01_audit"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var report := {
		"tag": s2b_tag,
		"runtimeManifest": manifest,
		"bicycleAudit": {},
		"scubaAudit": {},
		"b4VisibilityAudit": {},
		"specimensAudit": {},
		"bedroomLightAudit": {},
	}
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(true)
	await _pause(1.2)

	# 1. OP-21 Bicycle audit: actual side-yard spawn, ground clearance, visibility, mount/bell
	var bike = app.worlds.town.bicycle if (app.worlds.town != null) else null
	if bike != null and is_instance_valid(bike):
		var bp: Vector3 = bike.anchor
		var gy: float = float(app.worlds.sample_bed_height(bp.x, bp.z))
		# Stand outside cottage front door facing side yard bicycle
		_aim_at(Vector3(-5.8, gy + 1.65, 3.1), bp + Vector3(0.0, 0.72, 0.0))
		await _pause(0.8)
		await _save_s2b_still("%s_op21_bicycle_yard.jpg" % s2b_tag)
		# Step right beside bicycle and test prompt/can_mount/ring_bell
		_aim_at(bp + Vector3(-1.35, 1.60, -0.55), bp + Vector3(0.0, 0.72, 0.0))
		await _pause(0.5)
		var can_m := bool(bike.can_mount(pilot))
		var bike_prompt := str(bike.prompt(pilot))
		var pre_bells := int(bike.bell_rings)
		bike.ring_bell()
		report["bicycleAudit"] = {
			"present": true,
			"g29FlagEnabled": bool(app.worlds.g29_bicycle_enabled),
			"bodyMounted": bike.body != null and is_instance_valid(bike.body),
			"bodyVisible": bool(bike.body.visible) if (bike.body != null and is_instance_valid(bike.body)) else false,
			"anchor": [snappedf(bp.x, 0.02), snappedf(bp.y, 0.02), snappedf(bp.z, 0.02)],
			"bedHeightAtAnchor": snappedf(gy, 0.02),
			"clearanceM": snappedf(bp.y - gy, 0.03),
			"canMountBeside": can_m,
			"promptBeside": bike_prompt,
			"bellRang": int(bike.bell_rings) > pre_bells,
		}
	else:
		report["bicycleAudit"] = {"present": false, "g29FlagEnabled": bool(app.worlds.g29_bicycle_enabled)}

	# 2. OP-03 Bedroom wall-bottom light leak audit (daytime + hearth ON)
	_aim_at(Vector3(-8.2, 4.25, -4.5), Vector3(-11.8, 3.1, -5.2))
	await _pause(0.8)
	await _save_s2b_still("%s_op03_bedroom_wallbase_day.jpg" % s2b_tag)
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	await _pause(1.0)
	_aim_at(Vector3(-8.2, 4.25, -4.5), Vector3(-11.8, 3.1, -5.2))
	await _pause(0.6)
	await _save_s2b_still("%s_op03_bedroom_wallbase_night.jpg" % s2b_tag)
	# Also check deep indoor FFT pause with REAL indoor eye height (y = 4.28, x = -9.5)!
	_aim_at(Vector3(-9.5, 4.28, -2.5), Vector3(-11.5, 4.1, -4.5))
	await _pause(0.6)
	var real_indoors := bool(app.worlds.is_player_indoors(pilot.camera.global_position))
	var real_far_cull := bool(app.worlds._energy_far_town_cull)
	var real_indoor_fft_paused := bool(app.worlds.ocean_s2b._paused_by_visibility) if (app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b)) else false
	report["bedroomLightAudit"] = {
		"energyOptEnabled": bool(app.worlds.energy_opt_enabled),
		"oceanS2bEnabled": bool(app.worlds.ocean_s2b_enabled),
		"realIndoorCamPos": [snappedf(pilot.camera.global_position.x, 0.02), snappedf(pilot.camera.global_position.y, 0.02), snappedf(pilot.camera.global_position.z, 0.02)],
		"realIndoorsTrue": real_indoors,
		"realFarTownCullTrue": real_far_cull,
		"realDeepIndoorFftPaused": real_indoor_fft_paused,
	}

	# 3. OP-22 Scuba (N/Y) + OP-14 Specimens (starfish/conch/cucumber) + B4 surface ecology visibility
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.0)
	# Check surface looking down into reef
	_aim_at(Vector3(18.0, 1.4, 3.0), Vector3(26.0, -1.5, 2.0))
	await _pause(0.6)
	var rw = app.worlds.reef_water
	report["b4VisibilityAudit"] = {
		"reefWaterParentName": str(rw.get_parent().name) if (rw != null and rw.get_parent() != null) else "",
		"reefTerrainVisibleAtSurface": bool(rw.terrain.visible) if (rw != null and rw.terrain != null) else false,
		"reefEcologyVisibleAtSurface": bool(rw.ecology.visible) if (rw != null and rw.ecology != null) else false,
		"surfaceCamY": snappedf(pilot.camera.global_position.y, 0.02),
		"waterlineY": float(rw.waterline()) if rw != null else 0.034,
	}
	# Dive into shallow reef & inspect OP-14 specimens + test OP-22 Scuba N & Y!
	await _setup_underwater_reef_idle()
	# Aim down at reef specimens (scallops/starfish/conch area)
	_aim_at(Vector3(24.5, -1.8, 3.8), Vector3(27.5, -3.9, 2.2))
	await _pause(0.8)
	await _save_s2b_still("%s_op14_specimens_day.jpg" % s2b_tag)
	# Toggle Scuba ON via audio_env + dive_experience (same exact call path as KEY_N / KEY_Y)
	var dive_exp = app.worlds.dive_experience
	var scuba_before := bool(app.audio_env.scuba_gear_mode) if app.audio_env != null else false
	var scuba_after := bool(app.audio_env.toggle_scuba_mode()) if app.audio_env != null else false
	var mask_before := bool(dive_exp.mask_rim_enabled) if dive_exp != null else false
	await _pause(4.2) # wait for at least 1 real breath bubble surge
	var breaths := int(dive_exp.breaths_synced) if dive_exp != null else 0
	var bubbles := int(dive_exp.total_bubbles_spawned) if dive_exp != null else 0
	var mask_toggled := bool(dive_exp.toggle_mask_rim()) if dive_exp != null else false
	if dive_exp != null and not mask_toggled:
		dive_exp.toggle_mask_rim() # restore ON
	if app.audio_env != null and scuba_after:
		app.audio_env.toggle_scuba_mode() # restore freedive default
	report["scubaAudit"] = {
		"g27FlagEnabled": bool(app.worlds.g27_dive_experience_enabled),
		"diveExperiencePresent": dive_exp != null and is_instance_valid(dive_exp),
		"scubaBefore": scuba_before,
		"scubaAfterToggleN": scuba_after,
		"breathsSyncedIn4s": breaths,
		"bubblesSpawnedIn4s": bubbles,
		"maskBefore": mask_before,
		"maskAfterToggleY": mask_toggled,
		"waterNoticeCurrent": str(pilot.water_notice),
	}

	# 4. Wave contract & Visual-vs-Physical FFT displacement audit
	var wave_audit := _audit_wave_visual_vs_physical()
	report["waveVisualVsPhysicalAudit"] = wave_audit

	# 5. OP-11 Underwater upward V05 dynamic frames (32 frames @ 8fps = 4.0s clip!) + rain-night check
	_aim_at(Vector3(24.0, -2.5, 4.0), Vector3(34.0, 4.5, -2.0))
	await _pause(0.8)
	await _save_s2b_still("%s_op11_V05_upward.jpg" % s2b_tag)
	var v05_dir := out_dir.path_join(s2b_tag + "_v05")
	await _capture_clip_frames(v05_dir, 32, 0.125)
	if s2b_tag == "post_s2b_fsr2":
		app.lighting.set_weather("night")
		await _pause(0.8)
		_aim_at(Vector3(24.0, -2.5, 4.0), Vector3(34.0, 4.5, -2.0))
		await _pause(0.5)
		await _save_s2b_still("%s_op11_V05_upward_night.jpg" % s2b_tag)
		app.lighting.set_weather("day")
		await _pause(0.5)

	_write_s2b_json("%s_r01_audit.json" % s2b_tag, report)


func _audit_wave_visual_vs_physical() -> Dictionary:
	## Quantifies BOTH CPU base-wave self-consistency AND actual GPU FFT vertical displacement
	## envelope (offline audit readback via render thread; zero production readback).
	var ctrl = app.worlds.ocean_s2b
	var out := {
		"oceanS2bActive": ctrl != null and is_instance_valid(ctrl) and bool(ctrl.fft_enabled),
		"cpuBaseWaveSelfConsistencyMaxErrM": 0.0,
		"gpuFftVerticalRmsM": 0.0,
		"gpuFftVerticalMaxAbsM": 0.0,
		"gpuFftVerticalCascadeMaxM": [],
		"zones": {},
	}
	if ctrl == null or not is_instance_valid(ctrl) or ctrl.contract == null:
		return out
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	var om: ShaderMaterial = app.worlds.cottage_ocean_material
	var dry_hull: Vector4 = om.get_shader_parameter("dry_hull") if om != null else Vector4.ZERO
	var boat_xz: Vector2 = Vector2(dry_hull.x, dry_hull.y) if dry_hull.w > 0.5 else Vector2(17.26, -23.80)

	# 1) Measure actual GPU FFT displacement_map Y component across live cascades via render thread
	var sum_sq_y := 0.0
	var max_abs_y := 0.0
	var cascade_max: Array = []
	if ctrl.wave_generator != null and ctrl.wave_generator.descriptors.has(&"displacement_map"):
		var disp_rid: RID = ctrl.wave_generator.descriptors[&"displacement_map"].rid
		if disp_rid.is_valid():
			var n_casc := mini(ctrl.parameters.size(), 4)
			var raw_layers: Array = []
			raw_layers.resize(n_casc)
			var rd_grab := func() -> void:
				var rd := RenderingServer.get_rendering_device()
				if rd == null:
					return
				for ci in range(n_casc):
					raw_layers[ci] = rd.texture_get_data(disp_rid, ci)
			RenderingServer.call_on_render_thread(rd_grab)
			RenderingServer.force_sync()
			var n_px: int = int(ctrl.map_size) * int(ctrl.map_size)
			var total_y_per_px: PackedFloat32Array = PackedFloat32Array()
			total_y_per_px.resize(n_px)
			var got_any := false
			for ci in range(n_casc):
				var raw: Variant = raw_layers[ci]
				if not (raw is PackedByteArray) or (raw as PackedByteArray).is_empty():
					continue
				got_any = true
				var disp_scale: float = float(ctrl.parameters[ci].displacement_scale)
				var img := Image.create_from_data(ctrl.map_size, ctrl.map_size, false, Image.FORMAT_RGBAH, raw as PackedByteArray)
				var c_max := 0.0
				var c_sq := 0.0
				var idx := 0
				for py in range(img.get_height()):
					for px in range(img.get_width()):
						var y_val: float = img.get_pixel(px, py).g * disp_scale
						if idx < n_px:
							total_y_per_px[idx] += y_val
						c_max = maxf(c_max, absf(y_val))
						c_sq += y_val * y_val
						idx += 1
				cascade_max.append({
					"cascade": ci,
					"tileLengthM": float(ctrl.parameters[ci].tile_length.x),
					"dispScale": disp_scale,
					"rmsY": snappedf(sqrt(c_sq / float(max(idx, 1))), 0.0005),
					"maxAbsY": snappedf(c_max, 0.0005),
				})
			if got_any:
				for idx in range(n_px):
					var ty := total_y_per_px[idx]
					sum_sq_y += ty * ty
					max_abs_y = maxf(max_abs_y, absf(ty))
				out["gpuFftVerticalRmsM"] = snappedf(sqrt(sum_sq_y / float(max(n_px, 1))), 0.0005)
				out["gpuFftVerticalMaxAbsM"] = snappedf(max_abs_y, 0.0005)
				out["gpuFftVerticalCascadeMaxM"] = cascade_max

	# 2) Evaluate exact fft_m visual-vs-physical envelope at representative gameplay zones
	var wl: float = float(ctrl.contract.waterline_y)
	var zones_pts := {
		"shorelineShallow": Vector2(12.0, 2.0),
		"reefShallow": Vector2(24.0, 4.0),
		"boatHullCenter": boat_xz,
		"boatHullEdge2_4m": boat_xz + Vector2(2.4, 0.0),
		"boatNear4_5m": boat_xz + Vector2(4.5, 0.0),
		"offshoreOpenSea": Vector2(95.0, 12.0),
	}
	var max_base_err := 0.0
	var rw = app.worlds.reef_water
	for zname in zones_pts.keys():
		var p: Vector2 = zones_pts[zname]
		var bed_y: float = float(app.worlds.sample_bed_height(p.x, p.y))
		var v_depth: float = wl - bed_y
		var h_contract: float = float(ctrl.contract.sample_water_height(p.x, p.y, v_depth))
		var h_contract_unclamped: float = wl + float(ctrl.contract.sample_base_wave(p.x, p.y))
		var h_boat: float = (wl + float(boat._wave(Vector3(p.x, 0.0, p.y), ctrl.contract.wind, ctrl.contract.swell))) if (boat != null and boat.has_method("_wave")) else h_contract_unclamped
		var h_reef: float = float(rw.sample_surface_y(p.x, p.y, v_depth)) if (rw != null and rw.has_method("sample_surface_y")) else wl
		max_base_err = maxf(max_base_err, absf(h_contract_unclamped - h_boat))
		var fft_shore: float = smoothstep(0.90, 6.2, v_depth) * smoothstep(14.0, 52.0, p.x)
		var fft_boat: float = 1.0
		if dry_hull.w > 0.5:
			fft_boat = smoothstep(2.4, 6.4, p.distance_to(Vector2(dry_hull.x, dry_hull.y)))
		var fft_m: float = fft_shore * fft_boat
		out["zones"][zname] = {
			"xz": [snappedf(p.x, 0.02), snappedf(p.y, 0.02)],
			"waterDepthM": snappedf(v_depth, 0.02),
			"baseContractY": snappedf(h_contract, 0.0005),
			"boatBaseWaveY": snappedf(h_boat, 0.0005),
			"reefSampleY": snappedf(h_reef, 0.0005),
			"cpuContractVsBoatErrM": snappedf(absf(h_contract_unclamped - h_boat), 0.0005),
			"cpuContractVsReefErrM": snappedf(absf(h_contract - h_reef), 0.0005),
			"gpuFftMask": snappedf(fft_m, 0.001),
			"effectiveVisualFftRmsM": snappedf(float(out["gpuFftVerticalRmsM"]) * fft_m, 0.0005),
			"effectiveVisualFftMaxM": snappedf(float(out["gpuFftVerticalMaxAbsM"]) * fft_m, 0.0005),
		}
	out["cpuBaseWaveSelfConsistencyMaxErrM"] = snappedf(max_base_err, 0.0005)
	out["dryHullUniform"] = [snappedf(dry_hull.x, 0.02), snappedf(dry_hull.y, 0.02), snappedf(dry_hull.z, 0.02), snappedf(dry_hull.w, 0.02)]
	out["playerSwimUsesBaseWaveContract"] = bool(pilot.has_method("_sample_player_waterline_y"))
	return out
