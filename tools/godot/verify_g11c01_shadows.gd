extends SceneTree
## Controlled native camera fixture. Gameplay traversal is verified separately.

const CAFE_EYE := Vector3(1.04, 4.88, -14.84)
const CAFE_LOOK := Vector3(-1.86, 5.04, -11.58)
const COTTAGE_EYE := Vector3(-3.49,4.27,-1.52)
const COTTAGE_LOOK := Vector3(-6.25,3.80,-5.50)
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
	var actors: Dictionary = {}
	for actor in game.residents.actors.values():
		actors[str(actor.name)] = [str(actor.global_position),str(actor.animation.current_animation)]
	if is_instance_valid(game.cat_companion):
		var cat = game.cat_companion
		actors["cat"] = [str(cat.global_position),str(cat.current_anim)]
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
		"p50":sorted[floori((sorted.size()-1)*0.50)],
		"p95":sorted[floori((sorted.size()-1)*0.95)], "p99":sorted[floori((sorted.size()-1)*0.99)],
		"max":sorted.back(), "frame_ms":raw, "metrics":counters,
		"rendered_frames":Engine.get_frames_drawn() - first_draw,
		"actor_state_at_start":actors,
		"gpu_ms":gpu if not gpu.is_empty() else "NOT_AVAILABLE",
		"cpu_render_ms":cpu if not cpu.is_empty() else "NOT_AVAILABLE"}
	print("C01_METRIC ",label," ",evidence[label].fps," ",evidence[label].p95)

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	output = opts[opts.find("--c01-dir") + 1]
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	game = current_scene
	viewport_rid = root.get_viewport_rid()
	await _settle(1.5)
	game._dismiss_intro("skipped")
	game.life_ui.close_all_panels()
	evidence["config"] = {"renderer":RenderingServer.get_current_rendering_method(),
		"engine":Engine.get_version_info().string,"adapter":RenderingServer.get_video_adapter_name(),
		"build":game.G07_BUILD,"resolution":str(root.size),"scale":root.scaling_3d_scale,
		"vsync":DisplayServer.window_get_vsync_mode(),"quality":game.lighting.quality_tier,
		"cat":is_instance_valid(game.cat_companion),"actors":game.residents.actors.keys(),
		"weather":game.lighting.current_weather,"gi_mode":game.lighting.gi_mode,"sdfgi":game.lighting.env_res.sdfgi_enabled,"fixtures":_fixture_report()}
	var mode := opts[opts.find("--c01-mode") + 1]
	await _scene_samples("cafe", mode)
	await _scene_samples("cottage", mode)
	if mode == "final":
		await _reef_sample()
	var file := FileAccess.open(output.path_join("performance.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(evidence))
	file.close()
	game.request_game_exit()

func _fixture_report() -> Array:
	var rows: Array = []
	var lights: Array = game.lighting.fixed_lights.duplicate()
	if is_instance_valid(game.worlds.hearth_light):
		lights.append({"light":game.worlds.hearth_light,"buildingId":"cottage_a87_phase1"})
	for rec in lights:
		var light: Light3D = rec.light
		rows.append({"stable_id":str(light.get_meta("fixture_id",light.name)),
			"space":rec.buildingId,"class":light.get_class(),"origin":str(light.global_position),
			"direction":str(-light.global_basis.z),"enabled":light.visible, "energy":light.light_energy,
			"range":light.spot_range if light is SpotLight3D else light.omni_range,
			"half_angle":light.spot_angle if light is SpotLight3D else null,
			"shadow":light.shadow_enabled,"omni_mode":light.omni_shadow_mode if light is OmniLight3D else null,
			"shadow_mask":light.shadow_caster_mask,"distance_fade":light.distance_fade_enabled,
			"shadow_fade_start":light.distance_fade_shadow,"shadow_fade_span":light.distance_fade_length,"player_owned":false})
	for entry in game.luminaires.entries:
		rows.append({"stable_id":entry.id,"space":entry.get("buildingInstanceId",""),"player_owned":entry.get("ownedByPlayer",false),
			"enabled":entry.get("enabled",false),"asset":entry.get("assetId","")})
	return rows

func _scene_samples(label: String, mode: String) -> void:
	var cafe := label == "cafe"
	var keeper = game.residents.actors.get("cafe_keeper")
	if keeper != null:
		keeper.talking = cafe
		if cafe:
			keeper.rotation.y = atan2(CAFE_EYE.x - keeper.position.x, CAFE_EYE.z - keeper.position.z)
	_pose(CAFE_EYE if cafe else COTTAGE_EYE, CAFE_LOOK if cafe else COTTAGE_LOOK)
	evidence[label + "_camera"] = str(game.player.camera.global_transform)
	evidence[label + "_directional_shadow_distance_m"] = game.lighting.sun_light.directional_shadow_max_distance
	await _settle(7.0)
	await _sample(label + "_1",30.0 if mode == "final" else 12.0)
	if mode == "base":
		var local_key := "cafe_wharf" if cafe else "cottage_a87_phase1"
		var local_omni: Array = []
		var other: Array = []
		for rec in game.lighting.fixed_lights:
			var light: Light3D = rec.light
			if not light.shadow_enabled or not light.visible:
				continue
			if rec.buildingId == local_key:
				if light is OmniLight3D: local_omni.append(light)
			else:
				other.append(light)
		if not cafe and is_instance_valid(game.worlds.hearth_light) and game.worlds.hearth_light.visible:
			local_omni.append(game.worlds.hearth_light)
		evidence[label + "_scope"] = {"local_omni":local_omni.map(func(l): return str(l.name)),
			"other_lights":other.map(func(l): return str(l.name))}
		for light in local_omni: light.shadow_enabled = false
		await _sample(label + "_local_omni_shadows_off",8.0)
		for light in local_omni: light.shadow_enabled = true
		var animated: Dictionary = {}
		var actors: Array = game.residents.actors.values()
		if is_instance_valid(game.cat_companion): actors.append(game.cat_companion)
		for actor in actors:
			for mesh: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
				if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
				animated[mesh] = mesh.cast_shadow
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await _sample(label + "_actor_shadows_off",8.0)
		for mesh in animated: mesh.cast_shadow = animated[mesh]
		for light in other: light.shadow_enabled = false
		await _sample(label + "_other_spaces_shadows_off",8.0)
		for light in other: light.shadow_enabled = true
		if not cafe:
			game.lighting.sun_light.shadow_enabled = false
			await _sample(label + "_exterior_directional_shadow_off",8.0)
			game.lighting.sun_light.shadow_enabled = true
		await _sample(label + "_restored",12.0)
	elif mode == "compare":
		var fades: Array[Light3D] = []
		var sun: DirectionalLight3D = game.lighting.sun_light
		var next_distance := sun.directional_shadow_max_distance
		for rec in game.lighting.fixed_lights:
			if rec.light.distance_fade_enabled:
				fades.append(rec.light)
				rec.light.distance_fade_enabled = false
		sun.directional_shadow_max_distance = 62.0
		await _sample(label + "_original",12.0)
		sun.directional_shadow_max_distance = next_distance
		for light in fades: light.distance_fade_enabled = true
		await _sample(label + "_restored_budget",12.0)
	elif mode == "final":
		await _sample(label + "_2",30.0)
		if OS.get_cmdline_user_args().has("--g12-gi-diagnostic"):
			var env: Environment = game.lighting.env_res
			if env.sdfgi_enabled:
				env.sdfgi_enabled = false
				await _sample(label + "_sdfgi_off",8.0)
				env.sdfgi_enabled = true
				await _settle(7.0)
	await _snapshot(label)
	if cafe and mode != "base":
		_pose(Vector3(1.69,4.88,-15.28), Vector3(-0.12,4.99,-13.70))
		await _settle(1.0)
		await _snapshot("cafe-face")

func _reef_sample() -> void:
	game.lighting.set_weather("day")
	_pose(Vector3(38.32,game.player.eye_height - 0.40,10.44),Vector3(56.0,-3.6,10.1))
	game.player.set_physics_process(true)
	await physics_frame
	_send_key(KEY_CTRL,true)
	await _settle(0.72)
	_send_key(KEY_CTRL,false)
	await physics_frame
	game.player.set_physics_process(false)
	var direction: Vector3 = (Vector3(56.0,-3.6,10.1)-game.player.camera.global_position).normalized()
	game.player.pitch_rad = asin(direction.y)
	game.player.head.rotation.x = game.player.pitch_rad
	evidence["reef_water_mode"] = int(game.player.water_mode)
	evidence["reef_submerged"] = game.player.water_mode == game.player.WaterMode.SUBMERGED
	evidence["reef_camera"] = str(game.player.camera.global_transform)
	await _settle(5.0)
	await _sample("shallow",30.0)
	await _snapshot("shallow")
	game.lighting.set_weather("night")
	var direction_at_depth: Vector3 = (Vector3(40.3,-2.94,8.3) - game.player.camera.global_position).normalized()
	game.player.rotation.y = atan2(-direction_at_depth.x,-direction_at_depth.z)
	game.player.pitch_rad = asin(direction_at_depth.y)
	game.player.head.rotation.x = game.player.pitch_rad
	_send_key(KEY_F,true)
	await process_frame
	_send_key(KEY_F,false)
	await _settle(1.3)
	evidence["reef_night_torch_on"] = game.player.held_torch.visible
	await _snapshot("reef-torch")

func _send_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
