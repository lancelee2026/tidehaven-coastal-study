extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01 bounded same-process A/B/A diagnostic ablation runner (DIAGNOSTIC_ONLY).
## - 3 short segments per launch: C1 (baseline) -> TEST (single ablation class) -> C2 (baseline restored)
## - Each segment has 3.0s isolated warmup + 12.2s timed full 4-leg surface lap starting right before
##   the Leg-4->5 NW turn corner, so C1 / TEST / C2 all capture the exact NW turn event AND all 4 legs.
## - Splits wallMs into exact GDScript _process() time (gdProcMs) vs RenderingServer/GPU/VSync wait (drawWaitMs)
##   with zero edits to production code.

var _ab_frames: Array = []
var _ab_recording := false
var _ab_t0_ms := 0
var _ab_prev_pf_us := 0
var _ab_cur_pf_us := 0
var _ab_last_gd_ms := 0.0
var _ab_prev_yaw := 0.0
var _ab_has_prev_yaw := false
var _ab_last_thermal := 0
var _ab_case := ""
var _ab_saved_state: Dictionary = {}

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	m["ablationCase"] = _arg("--ablation-case", "vis_budget")
	m["diagnosticOnly"] = (_arg("--ablation-case", "vis_budget") != "candidate_aba")
	m["perfRender01Vis"] = app.worlds.perf_render_01_vis_enabled
	m["perfRender01Gi"] = app.worlds.perf_render_01_gi_enabled
	m["perfGiDemotedMeshes"] = app.library._perf_gi_demoted_meshes.size()
	if m.currentWorld != "town" or m.internalRenderResolution != [1478, 832]:
		errors.append("AB_RUNTIME_MISMATCH")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _ab_last_thermal + 1000:
		_ab_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "AB_HOST_THERMAL"
	super._check_abort()

func _after_gd_process(pf_us: int) -> void:
	if pf_us == _ab_cur_pf_us:
		_ab_last_gd_ms = float(Time.get_ticks_usec() - pf_us) * 0.001

func _on_ab_frame() -> void:
	var now_us := Time.get_ticks_usec()
	if not _ab_recording:
		_ab_prev_pf_us = now_us
		_ab_cur_pf_us = now_us
		return
	var wall_ms := float(now_us - _ab_prev_pf_us) * 0.001 if _ab_prev_pf_us > 0 else 0.0
	var prev_gd := _ab_last_gd_ms
	_ab_prev_pf_us = now_us
	_ab_cur_pf_us = now_us
	_ab_last_gd_ms = 0.0
	_after_gd_process.call_deferred(now_us)
	if wall_ms <= 0.0:
		return
	var vp_rid := root.get_viewport_rid()
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var dyaw := 0.0
	if _ab_has_prev_yaw:
		dyaw = wrapf(yaw_deg - _ab_prev_yaw, -180.0, 180.0)
	_ab_prev_yaw = yaw_deg
	_ab_has_prev_yaw = true
	_ab_frames.append({
		"ms": Time.get_ticks_msec() - _ab_t0_ms,
		"leg": _oa01_turns.size(),
		"wallMs": snappedf(wall_ms, 0.001),
		"gdProcMs": snappedf(prev_gd, 0.001),
		"drawWaitMs": snappedf(maxf(0.0, wall_ms - prev_gd), 0.001),
		"physMs": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.001),
		"rCpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), 0.001),
		"dc": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"feet": [snappedf(pilot.global_position.x, 0.01), snappedf(pilot.global_position.y, 0.01), snappedf(pilot.global_position.z, 0.01)],
		"act": stream.active.size(),
		"vis": stream.visible_tiles_count,
	})

func _apply_ablation(case_name: String, enabled: bool) -> void:
	if case_name == "vis_budget":
		if enabled:
			_ab_saved_state["energy_opt"] = app.worlds.energy_opt_enabled
			app.worlds.energy_opt_enabled = false
			if app.worlds.town != null and is_instance_valid(app.worlds.town):
				app.worlds.town.set_far_district_culled(true, false)
			for b in app.worlds.mounted_buildings:
				var bid := str(b.get("id", ""))
				if bid == "cottage_a87_phase1" or bid == "cottage":
					continue
				var bnode: Node3D = b.get("node", null)
				if bnode != null and is_instance_valid(bnode):
					bnode.visible = false
			if app.worlds.space_budget != null and is_instance_valid(app.worlds.space_budget):
				for area_id: String in app.worlds.space_budget.areas.keys():
					if area_id != "cottage" and area_id != "cottage_a87_phase1":
						app.worlds.space_budget.set_area_culled(area_id, true)
			# Hide deep seabed tiles (max_y <= -4.5m) & turn off above-water g20 outcrop shadows
			stream.visible_tiles_count = 0
			for id: Vector2i in stream.active.keys():
				var node: MeshInstance3D = stream.active[id]
				var max_y: float = float(stream.tile_max_y.get(id, 0.0))
				var hide_deep := max_y <= -4.5
				node.visible = not hide_deep
				if node.visible:
					stream.visible_tiles_count += 1
				var detail := node.get_node_or_null("Near")
				if detail != null:
					for ch in detail.get_children():
						if ch is MeshInstance3D:
							ch.visible = not hide_deep
							ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						elif ch is MultiMeshInstance3D:
							ch.visible = not hide_deep
						elif ch.name == "G21Life":
							ch.visible = false
		else:
			app.worlds.energy_opt_enabled = bool(_ab_saved_state.get("energy_opt", true))
			if app.worlds.town != null and is_instance_valid(app.worlds.town):
				app.worlds.town.set_far_district_culled(false, false)
			for b in app.worlds.mounted_buildings:
				var bnode: Node3D = b.get("node", null)
				if bnode != null and is_instance_valid(bnode):
					bnode.visible = true
			if app.worlds.space_budget != null and is_instance_valid(app.worlds.space_budget):
				for area_id: String in app.worlds.space_budget.areas.keys():
					app.worlds.space_budget.set_area_culled(area_id, false)
			stream._refresh_all_tile_visibility()
	elif case_name == "sdfgi_off_diag":
		if enabled:
			_ab_saved_state["sdfgi"] = app.lighting.env_res.sdfgi_enabled
			app.lighting.env_res.sdfgi_enabled = false
		else:
			app.lighting.env_res.sdfgi_enabled = bool(_ab_saved_state.get("sdfgi", true))
	elif case_name == "sun_shadow_2split_diag":
		if enabled:
			_ab_saved_state["sun_mode"] = app.lighting.sun_light.directional_shadow_mode
			_ab_saved_state["sun_dist"] = app.lighting.sun_light.directional_shadow_max_distance
			app.lighting.sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		else:
			app.lighting.sun_light.directional_shadow_mode = int(_ab_saved_state.get("sun_mode", DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS))
			app.lighting.sun_light.directional_shadow_max_distance = float(_ab_saved_state.get("sun_dist", 62.0))
	elif case_name == "candidate_aba":
		app.worlds.set_perf_render_01_runtime(enabled, enabled)
		# Trigger immediate visibility/budget refresh on current position
		app.worlds.update_energy_visibility(cam.global_position, reef.water_blend, app.worlds.is_player_indoors(cam.global_position))
		reef.update_view(0.016, cam, app.lighting)
	elif case_name == "occlusion_off_diag":
		if enabled:
			_ab_saved_state["occ"] = root.use_occlusion_culling
			root.use_occlusion_culling = false
		else:
			root.use_occlusion_culling = bool(_ab_saved_state.get("occ", true))

func _run_ab_segment(seg_label: String, apply_test: bool) -> Dictionary:
	_apply_ablation(_ab_case, apply_test)
	# Position right before Leg-4->5 NW turn so every 12.2s lap captures the exact NW turn + full 4-leg loop
	await _surface_fixture(22.2, 7.8)
	await _aim(Vector3(12.0, 0.0, 6.8))
	await _pause(3.0)

	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_ab_frames.clear()
	_oa01_surface_moving = false
	_oa01_surface_timing = true
	_ab_t0_ms = Time.get_ticks_msec()
	_ab_prev_pf_us = Time.get_ticks_usec()
	_ab_cur_pf_us = _ab_prev_pf_us
	_ab_last_gd_ms = 0.0
	_ab_has_prev_yaw = false
	_ab_recording = true

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_ab_frame)
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred([
		Vector2(18.5, 7.2),
		Vector2(27.5, 3.8),
		Vector2(34.0, -2.2),
		Vector2(27.5, 9.6),
		Vector2(18.5, 7.2),
	])
	await _window(seg_label, 12.20)
	_ab_recording = false
	_oa01_surface_timing = false
	process_frame.disconnect(_on_ab_frame)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame

	return {
		"label": seg_label,
		"testEnabled": apply_test,
		"frames": _ab_frames.duplicate(true),
		"turns": _oa01_turns.duplicate(true),
		"legs": _oa01_surface_legs.duplicate(true),
	}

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

func _extra_check() -> void:
	_ab_case = _arg("--ablation-case", "vis_budget")
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["ablationCase"] = _ab_case
	_data["diagnosticOnly"] = true
	_data["segments"] = []

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(22.2, 7.8)
	await _aim(Vector3(12.0, 0.0, 6.8))
	await _pause(1.5)

	var h0: Dictionary = _host_now()
	var age0: float = Time.get_unix_time_from_system() - float(h0.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and _nominal(h0) and age0 >= 0.0 and age0 < 6.0 and h0.pmsetThermWarn == false
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_data["entryHost"] = h0
	if checks.values().has(false) or not _stop.is_empty():
		_write_report()
		await _align_clean_logger_exit()
		return

	var segs: Array = []
	segs.append(await _run_ab_segment("C1_baseline", false))
	segs.append(await _run_ab_segment("T_" + _ab_case, true))
	segs.append(await _run_ab_segment("C2_baseline", false))
	_data["segments"] = segs
	checks.abaComplete = segs.size() == 3 and _stop.is_empty()

	# If vis_budget or candidate_aba, capture paired diagnostic screenshots (strictly outside timed windows!)
	if (_ab_case == "vis_budget" or _ab_case == "candidate_aba") and _stop.is_empty():
		pilot.set_physics_process(false)
		pilot.set_process_unhandled_input(false)
		var out_dir := OS.get_environment("TIDEHAVEN_THERM_RUN_DIR")
		if out_dir.is_empty():
			out_dir = "/tmp"
		var eye := Vector3(18.93, 0.35, 7.16)
		var look_dir := Vector3(-0.692, -0.088, -0.716).normalized()
		pilot.place_at_look(eye, eye + look_dir * 20.0, 0.66)
		pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
		pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		_apply_ablation(_ab_case, false)
		for _i in 12:
			await process_frame
		var img_base := root.get_texture().get_image()
		img_base.save_jpg(out_dir.path_join("diag_poseA_off.jpg"), 0.90)
		_apply_ablation(_ab_case, true)
		for _i in 12:
			await process_frame
		var img_test := root.get_texture().get_image()
		img_test.save_jpg(out_dir.path_join("diag_poseA_on.jpg"), 0.90)
		# Also compare cottage indoor view (verify zero SDFGI visual degradation!)
		var in_eye := Vector3(-2.6, 4.15, 1.2)
		var in_look := Vector3(1.8, 3.85, -0.4)
		pilot.place_at_look(in_eye, in_look, 1.62)
		pilot.water_mode = pilot.WaterMode.LAND
		pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
		_apply_ablation(_ab_case, false)
		for _i in 16:
			await process_frame
		var in_off := root.get_texture().get_image()
		in_off.save_jpg(out_dir.path_join("diag_indoor_off.jpg"), 0.90)
		_apply_ablation(_ab_case, true)
		for _i in 16:
			await process_frame
		var in_on := root.get_texture().get_image()
		in_on.save_jpg(out_dir.path_join("diag_indoor_on.jpg"), 0.90)
		_apply_ablation(_ab_case, false)
		var w := in_off.get_width()
		var h := in_off.get_height()
		var sum_diff := 0.0
		var max_diff := 0.0
		var changed_px := 0
		for py in range(0, h, 2):
			for px in range(0, w, 2):
				var c1 := in_off.get_pixel(px, py)
				var c2 := in_on.get_pixel(px, py)
				var d := maxf(absf(c1.r - c2.r), maxf(absf(c1.g - c2.g), absf(c1.b - c2.b)))
				sum_diff += d
				if d > max_diff:
					max_diff = d
				if d > 0.02:
					changed_px += 1
		var sampled := (w / 2) * (h / 2)
		_data["indoorVisualDiff"] = {
			"sampledPixels": sampled,
			"meanAbsChannelDiff": snappedf(sum_diff / float(maxi(1, sampled)), 0.0001),
			"maxChannelDiff": snappedf(max_diff, 0.0001),
			"changedPctOver002": snappedf(100.0 * float(changed_px) / float(maxi(1, sampled)), 0.01),
		}

	_write_report()
	await _pause(2.5)
	await _align_clean_logger_exit()
