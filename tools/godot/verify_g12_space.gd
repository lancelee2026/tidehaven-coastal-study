extends "verify_g11c01_shadows.gd"
## Smoke by default. --g12-aba uses the inherited wall-clock sampler and exact C.0.1 poses.

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	if not opts.has("--g12-dir") or not opts.has("--g12-space") or not opts.has("--g10-qa-slot"):
		printerr("Required: --g12-dir /tmp/... --g12-space --g10-qa-slot /tmp/.../slot.json")
		quit(2)
		return
	output = opts[opts.find("--g12-dir") + 1]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(2)
		return
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	game = current_scene
	viewport_rid = root.get_viewport_rid()
	await _settle(1.5)
	game._dismiss_intro("skipped")
	game.life_ui.close_all_panels()
	var budget = game.worlds.space_budget
	if budget == null:
		printerr("Candidate unavailable in this world or renderer")
		game.request_game_exit()
		return
	var initial_frames := Engine.get_frames_drawn()
	var at_start: Vector3 = game.player.global_position
	_send_key(KEY_W,true)
	await _settle(0.35)
	_send_key(KEY_W,false)
	await physics_frame
	var movement: float = game.player.global_position.distance_to(at_start)
	for pressed: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = Vector2(root.size) * 0.5
		click.global_position = click.position
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = pressed
		Input.parse_input_event(click)
		await process_frame
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(24.0,0.0)
	motion.screen_relative = motion.relative
	var before_turn: float = game.player.rotation.y
	Input.parse_input_event(motion)
	await process_frame
	await process_frame
	evidence["smoke"] = {"moved_m":movement,"mouse_yaw_delta":game.player.rotation.y-before_turn,
		"drawn_frames":Engine.get_frames_drawn()-initial_frames,"cat":is_instance_valid(game.cat_companion),
		"residents":game.residents.actors.size(), "doors":game.worlds.get_doors_state_dict(),
		"build":game.G07_BUILD,"engine":Engine.get_version_info().string,"renderer":RenderingServer.get_current_rendering_method(),
		"device":RenderingServer.get_video_adapter_name(),"size":str(root.size),"scale":root.scaling_3d_scale,
		"vsync":DisplayServer.window_get_vsync_mode(),"weather":game.lighting.current_weather,"quality":game.lighting.quality_tier}
	evidence["areas"] = {}
	var populated: bool = budget.areas.size() == game.worlds.town.data.buildings.size()
	for id in budget.areas:
		var area: Dictionary = budget.areas[id]
		populated = populated and area.source_surfaces > area.batches.size() and area.batches.size() > 0 and area.occluder_triangles > 0
		evidence.areas[id] = {"merged_instances":area.sources.size(),"original_surfaces":area.source_surfaces,
			"shadow_batches":area.batches.size(),"shadow_triangles":area.shadow_triangles,"occluder_triangles":area.occluder_triangles}
	for flag: bool in [false,true]:
		budget.set_active(flag)
		await RenderingServer.frame_post_draw
		var matching: bool = root.use_occlusion_culling == (flag or budget.previous_occlusion)
		for area: Dictionary in budget.areas.values():
			for src: MeshInstance3D in area.sources:
				matching = matching and src.cast_shadow == (GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if flag else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
			for proxy: MeshInstance3D in area.batches:
				matching = matching and proxy.is_visible_in_tree() == flag
		evidence["toggle_" + str(flag)] = matching
	evidence["smoke_ok"] = populated and evidence.toggle_true and evidence.toggle_false and movement > 0.1 and absf(evidence.smoke.mouse_yaw_delta) > 0.001 and evidence.smoke.drawn_frames > 0
	if opts.has("--g12-aba") and evidence.smoke_ok:
		var rooms := ["cafe","cottage"]
		if opts.has("--home-first"):
			rooms.reverse()
		for room: String in rooms:
			var cafe := room == "cafe"
			var keeper = game.residents.actors.get("cafe_keeper")
			if keeper != null:
				keeper.talking = cafe
				if cafe:
					keeper.rotation.y = atan2(CAFE_EYE.x-keeper.position.x,CAFE_EYE.z-keeper.position.z)
			_pose(CAFE_EYE if cafe else COTTAGE_EYE,CAFE_LOOK if cafe else COTTAGE_LOOK)
			await _settle(7)
			for phase: String in ["on","off","restored"]:
				budget.set_active(phase != "off")
				evidence[room+"_"+phase+"_fixtures"] = _fixture_report()
				await _sample(room+"_"+phase,12)
	var file := FileAccess.open(output.path_join("space.json"), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(evidence,"  "))
		file.close()
	print("G12_SPACE ",JSON.stringify(evidence.smoke)," areas=",JSON.stringify(evidence.areas))
	game.request_game_exit()
