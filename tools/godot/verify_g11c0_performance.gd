extends SceneTree
## Controlled native camera fixture. Gameplay traversal is verified separately.

const CAFE_EYE := Vector3(1.04, 4.88, -14.84)
const CAFE_LOOK := Vector3(-1.86, 5.04, -11.58)
var game
var viewport_rid: RID
var output: String
var evidence: Dictionary = {}

func _initialize() -> void:
	call_deferred("_run")

func _settle(seconds: float) -> void:
	await create_timer(seconds).timeout

func _pose(eye: Vector3, target: Vector3) -> void:
	game.player.place_at_look(eye, target, game.player.eye_height)
	game.player.velocity = Vector3.ZERO
	game.player.set_physics_process(false)

func _metrics() -> Dictionary:
	return {
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"video_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
		"texture_bytes": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
		"buffer_bytes": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED),
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"visible_draws": RenderingServer.viewport_get_render_info(viewport_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"shadow_draws": RenderingServer.viewport_get_render_info(viewport_rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
	}

func _snapshot(label: String) -> void:
	await process_frame
	await process_frame
	root.get_texture().get_image().save_jpg(output.path_join(label + ".jpg"), 0.91)

func _sample(label: String, seconds: float) -> void:
	await _settle(2.0)
	var first_draw := Engine.get_frames_drawn()
	var start := Time.get_ticks_usec()
	var last := start
	var raw: Array[float] = []
	var counters: Array[Dictionary] = []
	var gpu: Array[float] = []
	var cpu: Array[float] = []
	while last - start < int(seconds * 1e6):
		await process_frame
		var now := Time.get_ticks_usec()
		raw.append((now - last) / 1000.0)
		last = now
		if raw.size() % 30 == 0:
			counters.append(_metrics())
			var gpu_ms := RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid)
			var cpu_ms := RenderingServer.viewport_get_measured_render_time_cpu(viewport_rid)
			if gpu_ms > 0.0: gpu.append(gpu_ms)
			if cpu_ms > 0.0: cpu.append(cpu_ms)
	var sorted := raw.duplicate()
	sorted.sort()
	evidence[label] = {"seconds":(last - start) / 1e6, "fps":raw.size() * 1e6 / (last - start),
		"p95":sorted[floori((sorted.size()-1)*0.95)], "p99":sorted[floori((sorted.size()-1)*0.99)],
		"max":sorted.back(), "frame_ms":raw, "metrics":counters,
		"rendered_frames":Engine.get_frames_drawn() - first_draw,
		"gpu_ms":gpu if not gpu.is_empty() else "NOT_AVAILABLE",
		"cpu_render_ms":cpu if not cpu.is_empty() else "NOT_AVAILABLE"}
	print("C0_METRIC ",label," ",evidence[label].fps," ",evidence[label].p95)

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	var at := opts.find("--c0-dir")
	output = opts[at + 1]
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	game = current_scene
	viewport_rid = root.get_viewport_rid()
	await _settle(1.5)
	game._dismiss_intro("skipped")
	game.life_ui.close_all_panels()
	if opts.has("--c0-reef-only"):
		await _reef_controls()
		_finish()
		return
	_pose(CAFE_EYE, CAFE_LOOK)
	var keeper = game.residents.actors.get("cafe_keeper")
	if keeper != null:
		keeper.talking = true
		keeper.rotation.y = atan2(CAFE_EYE.x - keeper.position.x, CAFE_EYE.z - keeper.position.z)
	evidence["config"] = {"renderer":RenderingServer.get_current_rendering_method(),
		"gpu":RenderingServer.get_video_adapter_name(),"build":game.G07_BUILD,
		"resolution":str(root.size),"scale":root.scaling_3d_scale,"vsync":DisplayServer.window_get_vsync_mode(),
		"quality":game.lighting.quality_tier,"weather":game.lighting.current_weather,
		"camera":str(game.player.camera.global_transform), "actor_count":game.residents.actors.size(),
		"cat":is_instance_valid(game.cat_companion),"launch_to_fixture_ms":Time.get_ticks_msec(),
		"mount_ms":game.latest_world_mount_ms,"thermal":"NOT_MEASURED",
		"fixed_lights":game.lighting.get_state_dict()}
	await _settle(7.0)
	var base := opts.has("--c0-ablate")
	await _sample("cafe_1",10.0 if base else 30.0)
	if base:
		await _ablate()
		await _snapshot("cafe")
	else:
		await _sample("cafe_2",30.0)
		await _snapshot("cafe")
		_pose(Vector3(1.69,4.88,-15.28), Vector3(-0.12,4.99,-13.70))
		await _settle(1.0)
		await _snapshot("cafe-face")
		if keeper != null: keeper.talking = false
		_pose(Vector3(-3.49,4.27,-1.52), Vector3(-6.25,3.80,-5.50))
		await _sample("cottage",20.0)
		await _snapshot("cottage")
		game.lighting.set_weather("day")
		_pose(Vector3(38.32,-0.28,10.44),Vector3(56.0,-3.6,10.1))
		await _sample("shallow",20.0)
		await _snapshot("shallow")
	_finish()

func _finish() -> void:
	var file := FileAccess.open(output.path_join("performance.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(evidence))
	file.close()
	if game.has_method("request_game_exit"):
		game.request_game_exit()
	else:
		quit()

func _reef_controls() -> void:
	_pose(Vector3(38.32,-1.26,10.44),Vector3(56.0,-3.6,10.1))
	evidence["config"] = {"build":game.G07_BUILD,"camera":str(game.player.camera.global_transform),
		"resolution":str(root.size),"scale":root.scaling_3d_scale,"quality":game.lighting.quality_tier,
		"vsync":DisplayServer.window_get_vsync_mode(),"thermal":"NOT_MEASURED",
		"device":RenderingServer.get_video_adapter_name()}
	await _sample("shallow",20.0)
	await _snapshot("shallow")
	game.lighting.set_weather("night")
	_pose(Vector3(38.10,-1.49,10.44),Vector3(40.3,-2.94,8.3))
	await _settle(2.0)
	await _snapshot("reef-torch-off")
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	key.pressed = false
	Input.parse_input_event(key)
	await _settle(1.5)
	evidence["torch_on"] = game.player.held_torch.visible
	await _snapshot("reef-torch-on")

func _ablate() -> void:
	var shadowed: Array[Light3D] = []
	for rec in game.lighting.fixed_lights:
		var light: Light3D = rec.light
		if light is OmniLight3D and light.shadow_enabled and CAFE_EYE.distance_to(light.global_position) < light.omni_range:
			shadowed.append(light)
			light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	evidence["omni_toggled"] = shadowed.map(func(light): return [str(light.name),str(light.global_position)])
	await _sample("two_pass_omni",9.0)
	for light in shadowed:
		light.omni_shadow_mode = OmniLight3D.SHADOW_CUBE
		light.shadow_enabled = false
	await _sample("omni_shadow_off",9.0)
	for light in shadowed: light.shadow_enabled = true

	var materials: Array = game.lighting.rain_window_mats
	var wet: Array = []
	for mat in materials:
		wet.append(mat.get_shader_parameter("rain_amount"))
		mat.set_shader_parameter("rain_amount",0.0)
	await _sample("window_animation_off",9.0)
	for i in materials.size(): materials[i].set_shader_parameter("rain_amount",wet[i])

	game.lighting.env_res.sdfgi_enabled = false
	await _sample("sdfgi_off",9.0)
	game.lighting.env_res.sdfgi_enabled = true
	await _sample("restored",9.0)
