extends SceneTree

## SEA-ART-A01 · Bounded L2 Independent Verification Tool (PF2.0 Section 3).
## 1. Fixed-pose real player.camera capture + exact underwater_env / lighting / shader param dump:
##    - 02_shore_water_foam (day)
##    - 03_shallow_reef_closeup (day)
##    - 05_rain_night_cottage_protect (night)
##    - 06_deep_wreck_26m_day (day, ~25.4m depth at Point Reyes Wreck, flashlight OFF)
##    - 07_deep_wreck_26m_flashlight (same ~25.4m depth pose, native KEY_F flashlight ON)
##    - Also records underwater_env params at 26m depth under day / overcast / night.
## 2. When --l2-walk=1 (A01 ON), runs real native KEY_W nearshore-to-private-berth traversal smoke
##    (benchmark_override = false) and checks every A01 coastal rock for collision/pass-through or blocking.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _save_shot(main_scn: Node3D, path: String) -> bool:
	var was_hud := false
	if main_scn.hud_layer != null:
		was_hud = main_scn.hud_layer.visible
		main_scn.hud_layer.visible = false
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = false
	for _i in 5:
		await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if main_scn.hud_layer != null:
		main_scn.hud_layer.visible = was_hud
	if main_scn.life_ui != null:
		main_scn.life_ui.visible = true
	if img == null:
		return false
	return img.save_jpg(path, 0.90) == OK

func _set_pose(main_scn: Node3D, eye_pos: Vector3, look_target: Vector3, submerged: bool) -> void:
	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
	p.water_mode = p.WaterMode.SUBMERGED if submerged else p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	p.velocity = Vector3.ZERO
	var head_h: float = 0.66 if submerged else float(p.DEFAULT_EYE_HEIGHT)
	p.head.position = Vector3(0.0, head_h, 0.0)
	p.global_position = Vector3(eye_pos.x, eye_pos.y - head_h, eye_pos.z)
	var d: Vector3 = (look_target - eye_pos).normalized()
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch_rad = clampf(asin(clampf(d.y, -0.98, 0.98)), -1.35, 1.35)
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	p.camera.position = Vector3.ZERO
	p.camera.rotation = Vector3.ZERO
	for _i in 40:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break
	for _i in 32:
		await process_frame

func _mat_f(mat: ShaderMaterial, key: String) -> float:
	if mat == null:
		return -1.0
	var v = mat.get_shader_parameter(key)
	return 0.0 if v == null else float(v)

func _env_snapshot(main_scn: Node3D) -> Dictionary:
	var env: Environment = main_scn.player.camera.environment
	var ocean_m: ShaderMaterial = main_scn.worlds.cottage_ocean_material
	var sky_m: ShaderMaterial = null
	if main_scn.lighting.sky_mats.has(main_scn.lighting.current_weather):
		sky_m = main_scn.lighting.sky_mats[main_scn.lighting.current_weather].sky_material as ShaderMaterial
	var cs = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
	var d := {
		"weather": main_scn.lighting.current_weather,
		"cameraY": snappedf(main_scn.player.camera.global_position.y, 0.01),
		"waterBlend": snappedf(float(main_scn.worlds.reef_water.water_blend), 0.001) if main_scn.worlds.reef_water != null else 0.0,
		"oceanA01Weight": _mat_f(ocean_m, "a01_art_weight"),
		"skyA01Weight": _mat_f(sky_m, "a01_art_weight"),
		"surfaceA01Weight": _mat_f(cs.surface_mat, "a01_art_weight") if cs != null else -1.0,
		"stoneA01Weight": _mat_f(cs.stone_mat, "a01_art_weight") if cs != null else -1.0,
		"worldFogDensity": snappedf(main_scn.lighting.env_res.fog_density, 0.0001),
		"worldFogColor": [snappedf(main_scn.lighting.env_res.fog_light_color.r, 0.001), snappedf(main_scn.lighting.env_res.fog_light_color.g, 0.001), snappedf(main_scn.lighting.env_res.fog_light_color.b, 0.001)],
		"hasUnderwaterEnv": env != null,
	}
	if env != null:
		d["uwFogDensity"] = snappedf(env.fog_density, 0.0001)
		d["uwFogEnergy"] = snappedf(env.fog_light_energy, 0.001)
		d["uwFogColor"] = [snappedf(env.fog_light_color.r, 0.001), snappedf(env.fog_light_color.g, 0.001), snappedf(env.fog_light_color.b, 0.001)]
		d["uwAmbientSource"] = env.ambient_light_source
		d["uwAmbientEnergy"] = snappedf(env.ambient_light_energy, 0.001)
		d["uwAmbientSkyContrib"] = snappedf(env.ambient_light_sky_contribution, 0.001)
		d["uwAmbientColor"] = [snappedf(env.ambient_light_color.r, 0.001), snappedf(env.ambient_light_color.g, 0.001), snappedf(env.ambient_light_color.b, 0.001)]
	return d

func _walk_native_waypoints(main_scn: Node3D, pts: Array, tol: float, rocks: Array) -> Dictionary:
	var p: CharacterBody3D = main_scn.player
	p.benchmark_override = false
	p.water_mode = p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	p.velocity = Vector3.ZERO
	p.head.position = Vector3(0.0, float(p.DEFAULT_EYE_HEIGHT), 0.0)
	p.pitch_rad = -0.10
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	p.global_position = pts[0]
	for _i in 15:
		await physics_frame
		await process_frame

	var reached_count := 1
	var total_dist := 0.0
	var last_pos: Vector3 = p.global_position
	var min_rock_clearance := 999.0
	var rock_overlaps: Array = []
	var on_floor_frames := 0
	var total_frames := 0
	var failed_wp := -1

	_send_key(KEY_W, true)
	for wi in range(1, pts.size()):
		var target: Vector3 = pts[wi]
		var steps := 0
		var wp_ok := false
		while steps < 360:
			var to_t := Vector2(target.x - p.global_position.x, target.z - p.global_position.z)
			if to_t.length() <= tol:
				wp_ok = true
				break
			var want_yaw := atan2(-to_t.x, -to_t.y)
			p.rotation.y = lerp_angle(p.rotation.y, want_yaw, 0.35)
			await physics_frame
			steps += 1
			total_frames += 1
			if p.is_on_floor():
				on_floor_frames += 1
			total_dist += Vector2(p.global_position.x - last_pos.x, p.global_position.z - last_pos.z).length()
			last_pos = p.global_position
			for rk in rocks:
				var rpos: Vector3 = rk["pos"]
				var rrad: float = float(rk["radius"])
				var d2 := Vector2(p.global_position.x - rpos.x, p.global_position.z - rpos.z).length()
				var clear := d2 - rrad - 0.32
				if clear < min_rock_clearance:
					min_rock_clearance = clear
				if clear < 0.0:
					rock_overlaps.append({"rock": rk["name"], "pos": [snappedf(rpos.x, 0.01), snappedf(rpos.z, 0.01)], "playerXZ": [snappedf(p.global_position.x, 0.01), snappedf(p.global_position.z, 0.01)], "penetrationM": snappedf(-clear, 0.02)})
		if wp_ok:
			reached_count += 1
		else:
			failed_wp = wi
			break
	_send_key(KEY_W, false)
	for _i in 6:
		await physics_frame

	return {
		"waypointsTotal": pts.size(),
		"waypointsReached": reached_count,
		"failedWaypointIdx": failed_wp,
		"pass": reached_count == pts.size(),
		"distanceWalkedM": snappedf(total_dist, 0.02),
		"onFloorFrames": on_floor_frames,
		"totalPhysicsFrames": total_frames,
		"finalPos": [snappedf(p.global_position.x, 0.02), snappedf(p.global_position.y, 0.02), snappedf(p.global_position.z, 0.02)],
		"minClearanceToA01RocksM": snappedf(min_rock_clearance, 0.02),
		"a01RockPassThroughHits": rock_overlaps.size(),
		"sampleOverlaps": rock_overlaps.slice(0, 5),
	}

func _run() -> void:
	var tag := _arg_val("--l2-tag=", "off")
	var out_dir := _arg_val("--l2-out=", "/tmp/a01_l2")
	var do_walk := _arg_val("--l2-walk=", "0") == "1"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")
	main_scn.player.benchmark_override = true

	var shots := [
		{"id": "02_shore_water_foam", "weather": "day", "submerged": false, "flash": false, "eye": Vector3(0.4, 2.25, 9.8), "look": Vector3(21.0, -0.15, -1.8)},
		{"id": "03_shallow_reef_closeup", "weather": "day", "submerged": true, "flash": false, "eye": Vector3(36.4, -2.55, 8.2), "look": Vector3(41.8, -3.55, 6.6)},
		{"id": "05_rain_night_cottage_protect", "weather": "night", "submerged": false, "flash": false, "eye": Vector3(-5.05, 4.25, -0.85), "look": Vector3(6.5, 3.45, 2.2)},
		{"id": "06_deep_wreck_26m_day", "weather": "day", "submerged": true, "flash": false, "eye": Vector3(73.2, -25.4, 57.4), "look": Vector3(65.5, -26.5, 60.1)},
		{"id": "07_deep_wreck_26m_flashlight", "weather": "day", "submerged": true, "flash": true, "eye": Vector3(73.2, -25.4, 57.4), "look": Vector3(65.5, -26.5, 60.1)},
	]

	var report := {
		"tag": tag,
		"a01Enabled": bool(main_scn.worlds.sea_art_a01_enabled),
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"fov": main_scn.player.camera.fov,
		"shots": [],
		"deepWreckWeatherEnv": {},
	}

	var flash_on := false
	for s in shots:
		if main_scn.lighting.current_weather != str(s["weather"]):
			main_scn.lighting.set_weather(str(s["weather"]))
			for _i in 15:
				await process_frame
		await _set_pose(main_scn, s["eye"], s["look"], bool(s["submerged"]))
		var want_flash := bool(s["flash"])
		if want_flash != flash_on:
			_send_key(KEY_F, true)
			await process_frame
			_send_key(KEY_F, false)
			flash_on = want_flash
			for _i in 10:
				await process_frame
		var fname := "%s_%s.jpg" % [tag, s["id"]]
		var ok := await _save_shot(main_scn, out_dir.path_join(fname))
		report["shots"].append({
			"id": s["id"],
			"file": fname,
			"ok": ok,
			"flashlightOn": flash_on,
			"env": _env_snapshot(main_scn),
		})

	if flash_on:
		_send_key(KEY_F, true)
		await process_frame
		_send_key(KEY_F, false)
		flash_on = false

	# Record exact 26m underwater_env across day / overcast / night
	for w in ["day", "overcast", "night"]:
		main_scn.lighting.set_weather(w)
		for _i in 12:
			await process_frame
		report["deepWreckWeatherEnv"][w] = _env_snapshot(main_scn)

	# Switch back to day and run real native nearshore-to-private-berth traversal smoke if requested
	if do_walk:
		main_scn.lighting.set_weather("day")
		for _i in 15:
			await process_frame
		var a01_rocks: Array = []
		var a01 = main_scn.worlds.sea_art_a01
		if a01 != null and a01.coast_dressing_root != null:
			for child in a01.coast_dressing_root.get_children():
				if child is MultiMeshInstance3D and ("Boulder" in child.name or "Ledge" in child.name):
					var mm: MultiMesh = child.multimesh
					var aabb: AABB = mm.mesh.get_aabb()
					var base_r := maxf(aabb.size.x, aabb.size.z) * 0.5
					for idx in mm.instance_count:
						var xf: Transform3D = mm.get_instance_transform(idx)
						var sx := xf.basis.x.length()
						var sz := xf.basis.z.length()
						var rad := base_r * maxf(sx, sz)
						var has_collider: bool = child.find_children("*", "StaticBody3D", true, false).size() > 0
						a01_rocks.append({"name": "%s_%d" % [child.name, idx], "pos": xf.origin, "radius": rad, "hasCollider": has_collider})

		# Leg 1: Proven G24/SEA-01 cove -> coast_walk -> private wharf berth dock (exact real native walk!)
		var berth_walk := await _walk_native_waypoints(main_scn, [
			Vector3(-1.4, 1.44, 8.5),
			Vector3(-4.2, 2.37, 6.4),
			Vector3(-5.95, 2.42, 4.12),
			Vector3(-4.9, 2.52, 4.1),
			Vector3(-0.5, 2.57, 3.6),
			Vector3(1.9, 2.54, 1.6),
			Vector3(3.05, 2.65, -2.5),
			Vector3(3.55, 2.95, -6.5),
			Vector3(4.85, 3.25, -8.35),
			Vector3(5.18, 3.25, -10.3),
			Vector3(5.18, 3.25, -16.5),
			Vector3(5.18, 3.01, -19.35),
			Vector3(5.0, 3.02, -23.8),
			Vector3(6.54, 3.026, -23.8),
			Vector3(13.9, 0.226, -23.8),
			Vector3(15.75, 0.226, -23.8),
		], 0.55, a01_rocks)

		var boat = main_scn.worlds.town.boat if (main_scn.worlds.town != null) else null
		var dist_to_boat: float = main_scn.player.global_position.distance_to(boat.anchor) if boat != null else -1.0
		berth_walk["distanceToDinghyM"] = snappedf(dist_to_boat, 0.02)

		# Leg 2: Direct nearshore beach walk along cove water edge checking visual-only rocks for pass-through!
		var beach_walk := await _walk_native_waypoints(main_scn, [
			Vector3(1.5, 1.20, 8.5),
			Vector3(4.2, 0.65, 6.0),
			Vector3(6.8, 0.35, 2.5),
			Vector3(8.5, 0.25, -1.2),
			Vector3(10.8, 0.20, -3.5),
		], 0.65, a01_rocks)

		report["a01RockInventory"] = {
			"count": a01_rocks.size(),
			"withColliderCount": a01_rocks.filter(func(r): return bool(r["hasCollider"])).size(),
		}
		report["berthNativeTraversal"] = berth_walk
		report["nearshoreRockCheckWalk"] = beach_walk

	var f := FileAccess.open(out_dir.path_join("l2_" + tag + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("L2_VERIFY_DONE tag=%s a01=%s shots=%d" % [tag, str(report["a01Enabled"]), report["shots"].size()])

	if main_scn.worlds.sea_art_a01 != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
