extends "../ocean_art_01/native.gd"
## TE-PERF-RENDER-01 P0 lightweight turn-event & sustained-budget diagnostic:
## - Runs the EXACT existing 45s surface route (same waypoints, speed, native input, camera, weather, FSR2 0.77)
## - Records a fixed-capacity in-memory per-frame ring/array (zero per-frame I/O or screenshots during timing):
##   wall frameMs, main TIME_PROCESS, main TIME_PHYSICS_PROCESS, render CPU/GPU timer, draw calls, primitives,
##   render objects, yaw/pitch/deltaYaw, legIndex, active/visible/loaded/released chunks, lastCommitUs/lastGenUs,
##   FFT dispatches, town interior mounts/releases, port status.
## - AFTER the 45s window finishes (outside timing), performs a read-only scene-tree audit of active lights,
##   shadow casters, visibility/culling state, and per-subsystem mesh/MultiMesh counts at 3 key poses.

var _p0_frames: Array = []
var _p0_recording := false
var _p0_t0_ms := 0
var _p0_prev_us := 0
var _p0_prev_yaw := 0.0
var _p0_has_prev_yaw := false
var _p0_cur_leg := 0
var _p0_last_thermal := 0
var _p0_chunk_events: Array = []

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["p0Phase"] = "P0_TURN_AND_BUDGET_DIAG"
	if m.currentWorld != "town" or m.internalRenderResolution != [1478, 832] or m.productionSourceSha != prod_sha:
		errors.append("P0_RUNTIME_MISMATCH")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _p0_last_thermal + 1000:
		_p0_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "P0_HOST_THERMAL"
	super._check_abort()

func _on_tile_mounted_p0(id: Vector2i, _node: Node) -> void:
	if not _p0_recording:
		return
	_p0_chunk_events.append({
		"type": "mount",
		"ms": Time.get_ticks_msec() - _p0_t0_ms,
		"frameIdx": _p0_frames.size(),
		"tile": [id.x, id.y],
		"genUs": stream.last_generate_us,
		"commitUs": stream.last_commit_us,
		"active": stream.active.size(),
	})

func _on_tile_removing_p0(id: Vector2i) -> void:
	if not _p0_recording:
		return
	_p0_chunk_events.append({
		"type": "remove",
		"ms": Time.get_ticks_msec() - _p0_t0_ms,
		"frameIdx": _p0_frames.size(),
		"tile": [id.x, id.y],
		"active": stream.active.size(),
	})

func _on_p0_frame() -> void:
	if not _p0_recording:
		return
	var now_us := Time.get_ticks_usec()
	var wall_ms := float(now_us - _p0_prev_us) * 0.001 if _p0_prev_us > 0 else 0.0
	_p0_prev_us = now_us
	if wall_ms <= 0.0:
		return
	var vp_rid := root.get_viewport_rid()
	var forward := -cam.global_basis.z
	var yaw_deg := rad_to_deg(atan2(forward.x, forward.z))
	var pitch_deg := rad_to_deg(asin(clampf(forward.y, -1.0, 1.0)))
	var dyaw := 0.0
	if _p0_has_prev_yaw:
		dyaw = wrapf(yaw_deg - _p0_prev_yaw, -180.0, 180.0)
	_p0_prev_yaw = yaw_deg
	_p0_has_prev_yaw = true

	var twn = app.worlds.town
	var s2b = app.worlds.ocean_s2b
	var fft_d := int(s2b._dispatch_count) if (s2b != null and is_instance_valid(s2b) and s2b.get("_dispatch_count") != null) else -1
	_p0_frames.append({
		"ms": Time.get_ticks_msec() - _p0_t0_ms,
		"leg": _oa01_turns.size(),
		"wallMs": snappedf(wall_ms, 0.001),
		"procMs": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.001),
		"physMs": snappedf(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.001),
		"navMs": snappedf(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0, 0.001),
		"rCpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), 0.001),
		"rGpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid), 0.001),
		"dc": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"vramMiB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"yaw": snappedf(yaw_deg, 0.01),
		"dyaw": snappedf(dyaw, 0.01),
		"pitch": snappedf(pitch_deg, 0.01),
		"feet": [snappedf(pilot.global_position.x, 0.01), snappedf(pilot.global_position.y, 0.01), snappedf(pilot.global_position.z, 0.01)],
		"act": stream.active.size(),
		"vis": stream.visible_tiles_count,
		"loads": stream.loads,
		"rels": stream.releases,
		"pend": stream.pending.size(),
		"commitUs": stream.last_commit_us,
		"genUs": stream.last_generate_us,
		"iMnt": int(twn.interior_mounts) if twn != null else 0,
		"iRel": int(twn.interior_releases) if twn != null else 0,
		"port": (twn.port_group != null) if twn != null else false,
		"fft": fft_d,
	})

func _audit_scene_at_pose(label: String, eye: Vector3, look_dir: Vector3) -> Dictionary:
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(eye, eye + look_dir * 20.0, 0.66)
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for _i in 10:
		await process_frame
	var vp := root
	var vp_rid := vp.get_viewport_rid()
	var lights_info: Array = []
	var subsys_counts: Dictionary = {}
	var queue: Array[Node] = [app]
	while not queue.is_empty():
		var nd: Node = queue.pop_back()
		if nd is Light3D:
			var l: Light3D = nd
			if l.is_visible_in_tree():
				var rec := {
					"path": str(l.get_path()),
					"type": l.get_class(),
					"energy": snappedf(l.light_energy, 0.001),
					"shadow": l.shadow_enabled,
					"distM": snappedf(l.global_position.distance_to(eye), 0.1),
					"fadeEnabled": l.distance_fade_enabled,
					"fadeShadow": snappedf(l.distance_fade_shadow, 0.1),
				}
				if l is DirectionalLight3D:
					rec["dirShadowMode"] = l.directional_shadow_mode
					rec["dirShadowMaxDist"] = snappedf(l.directional_shadow_max_distance, 0.1)
				elif l is OmniLight3D:
					rec["omniRange"] = snappedf(l.omni_range, 0.1)
					rec["omniShadowMode"] = l.omni_shadow_mode
				lights_info.append(rec)
		elif nd is GeometryInstance3D:
			var gi: GeometryInstance3D = nd
			if gi.is_visible_in_tree():
				var pstr := str(gi.get_path())
				var parts := pstr.split("/")
				var grp := parts[3] if parts.size() > 3 else pstr
				if grp == "WorldLoader" and parts.size() > 4:
					grp = "WL/" + parts[4]
				if not subsys_counts.has(grp):
					subsys_counts[grp] = {"meshes": 0, "multiMeshes": 0, "shadowOn": 0, "shadowOnly": 0, "surfaces": 0}
				var sc: Dictionary = subsys_counts[grp]
				if gi is MeshInstance3D:
					sc["meshes"] += 1
					var mi: MeshInstance3D = gi
					if mi.mesh != null:
						sc["surfaces"] += mi.mesh.get_surface_count()
				elif gi is MultiMeshInstance3D:
					sc["multiMeshes"] += 1
				if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
					sc["shadowOn"] += 1
				elif gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
					sc["shadowOnly"] += 1
		for ch in nd.get_children():
			queue.append(ch)
	# Also inspect SpaceBudget areas & viewport occlusion
	var sb_info := {}
	if app.worlds.space_budget != null and is_instance_valid(app.worlds.space_budget):
		sb_info["active"] = app.worlds.space_budget.active
		sb_info["areaCount"] = app.worlds.space_budget.areas.size()
		var vis_areas := 0
		for aid in app.worlds.space_budget.areas.keys():
			var fr = app.worlds.space_budget.areas[aid].get("frame")
			if fr != null and is_instance_valid(fr) and fr.visible:
				vis_areas += 1
		sb_info["visibleAreas"] = vis_areas
	return {
		"label": label,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"dc": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"objs": int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)),
		"rCpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_cpu(vp_rid), 0.001),
		"rGpuMs": snappedf(RenderingServer.viewport_get_measured_render_time_gpu(vp_rid), 0.001),
		"useOcclusionCulling": vp.use_occlusion_culling,
		"sdfgiEnabled": app.lighting.env_res.sdfgi_enabled,
		"sdfgiCascades": app.lighting.env_res.sdfgi_cascades,
		"ssaoEnabled": app.lighting.env_res.ssao_enabled,
		"ssilEnabled": app.lighting.env_res.ssil_enabled,
		"energyOptEnabled": app.worlds.energy_opt_enabled,
		"energyFarTownCull": app.worlds._energy_far_town_cull,
		"energySubmergedCull": app.worlds._energy_submerged_cull,
		"g20AboveWaterFar": stream._above_water_far,
		"g20OutcropShadows": stream._daylight_outcrop_shadows,
		"g20VisibleTiles": stream.visible_tiles_count,
		"g20ActiveTiles": stream.active.size(),
		"g20CoastalTiles": stream.coastal_tiles_count,
		"g20OpenSeaTiles": stream.open_sea_tiles_count,
		"reefTerrainVisible": reef.terrain.visible,
		"reefEcologyVisible": reef.ecology.visible,
		"reefCastingShadows": reef._casting_shadows,
		"spaceBudget": sb_info,
		"visibleLightsCount": lights_info.size(),
		"visibleLights": lights_info,
		"visibleSubsystems": subsys_counts,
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
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _surface_fixture(19.5, 6.2)
	await _aim(Vector3(36.0, 0.2, 1.5))
	await _pause(3.0)

	var h0: Dictionary = _host_now()
	var age0: float = Time.get_unix_time_from_system() - float(h0.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and _nominal(h0) and age0 >= 0.0 and age0 < 6.0 and h0.pmsetThermWarn == false
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_data["entryHost"] = h0
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		await _align_clean_logger_exit()
		return

	# Run exact 45.6s surface route with lightweight per-frame telemetry (zero per-frame I/O)
	_oa01_surface_samples.clear()
	_oa01_surface_legs.clear()
	_oa01_turns.clear()
	_p0_frames.clear()
	_p0_chunk_events.clear()
	_oa01_surface_moving = false
	_oa01_surface_timing = true
	_p0_t0_ms = Time.get_ticks_msec()
	_p0_prev_us = Time.get_ticks_usec()
	_p0_has_prev_yaw = false
	_p0_recording = true

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	stream.tile_mounted.connect(_on_tile_mounted_p0)
	stream.tile_removing.connect(_on_tile_removing_p0)
	process_frame.connect(_on_p0_frame)
	_oa01_surface_sampler()
	_oa01_follow_surface.call_deferred([
		Vector2(27.5, 3.8),
		Vector2(34.0, -2.2),
		Vector2(27.5, 9.6),
		Vector2(18.5, 7.2),
	])
	await _window("p0_surface_diag_45s", 45.60)
	_p0_recording = false
	_oa01_surface_timing = false
	process_frame.disconnect(_on_p0_frame)
	stream.tile_mounted.disconnect(_on_tile_mounted_p0)
	stream.tile_removing.disconnect(_on_tile_removing_p0)
	while _oa01_surface_moving and _stop.is_empty():
		await physics_frame

	_data["p0Frames"] = _p0_frames
	_data["p0ChunkEvents"] = _p0_chunk_events
	_data["turns"] = _oa01_turns
	_data["legs"] = _oa01_surface_legs
	_data["windowTicksMs"] = _p0_t0_ms
	checks.p0Recorded = _p0_frames.size() > 1000 and _oa01_turns.size() >= 12
	_write_report()

	# Post-window read-only scene-tree audit at 3 diagnostic poses (strictly outside timed window!)
	var poses: Array = []
	poses.append(await _audit_scene_at_pose("PoseA_Leg5_NW_Spike", Vector3(18.93, 0.35, 7.16), Vector3(-0.692, -0.088, -0.716).normalized()))
	poses.append(await _audit_scene_at_pose("PoseB_Leg2_NE_OpenSea", Vector3(30.5, 0.35, 0.8), Vector3(0.745, -0.008, -0.668).normalized()))
	poses.append(await _audit_scene_at_pose("PoseC_Leg3_SW_Fast", Vector3(30.5, 0.35, 4.0), Vector3(-0.569, -0.005, 0.822).normalized()))
	_data["postWindowSceneAudits"] = poses
	_write_report()
	await _pause(5.2)
	await _align_clean_logger_exit()
