extends "verify_g11c01_shadows.gd"
## Native smoke and optional QA short comparison. All reads occur outside timed sections.

class BufferProbe extends CompositorEffect:
	var _lock := Mutex.new()
	var _last := {}

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT

	func _render_callback(_type: int, data: RenderData) -> void:
		var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
		if buffers == null:
			return
		var snapshot := {
			"internal": str(buffers.get_internal_size()),
			"output": str(buffers.get_target_size()),
			"mode": buffers.get_scaling_3d_mode(),
			"taa": buffers.get_use_taa(),
			"screen_aa": buffers.get_screen_space_aa(),
			"msaa": buffers.get_msaa_3d()
		}
		_lock.lock()
		_last = snapshot
		_lock.unlock()

	func read() -> Dictionary:
		_lock.lock()
		var snapshot := _last
		_lock.unlock()
		return snapshot


var _probe: BufferProbe
var _compositor: Compositor

func _run() -> void:
	var opts := OS.get_cmdline_user_args()
	if not opts.has("--g13-dir") or not opts.has("--g10-qa-slot"):
		printerr("Required: --g13-dir /tmp/... --g10-qa-slot /tmp/.../slot.json")
		quit(2)
		return
	output = opts[opts.find("--g13-dir")+1]
	change_scene_to_file("res://scenes/loading_gate.tscn")
	while not is_instance_valid(current_scene) or current_scene.name != "Main":
		await process_frame
	game = current_scene
	viewport_rid = root.get_viewport_rid()
	if not game.lighting.supports_upsampling():
		printerr("No Forward+ rendering device")
		quit(2)
		return
	await _settle(1.5)
	game._dismiss_intro("skipped")
	game.life_ui.close_all_panels()
	_probe = BufferProbe.new()
	_compositor = Compositor.new()
	_compositor.compositor_effects = [_probe]
	evidence["config"] = {
		"build": game.G07_BUILD, "engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"vsync": DisplayServer.window_get_vsync_mode(),
		"space_a": is_instance_valid(game.worlds.space_budget) and game.worlds.space_budget.active,
		"cat": is_instance_valid(game.cat_companion), "residents": game.residents.actors.size()
	}
	if opts.has("--g13-compare"):
		await _compare()
	else:
		await _smoke()
	var f := FileAccess.open(output.path_join("quality.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(evidence,"  "))
	f.close()
	game.player.camera.compositor = null
	game.request_game_exit()


func _record(label: String) -> void:
	game.player.camera.compositor = _compositor
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var viewport_texture := root.get_texture()
	game.player.camera.compositor = null
	evidence[label] = {
		"backend_buffers": _probe.read(), "viewport": str(root.size),
		"output_texture": str(viewport_texture.get_size()), "scale": root.scaling_3d_scale,
		"viewport_mode": root.scaling_3d_mode, "viewport_taa": root.use_taa,
		"mip_bias": root.texture_mipmap_bias, "sharpness": root.fsr_sharpness,
		"quality": game.lighting.quality_tier, "weather": game.lighting.current_weather,
		"sdfgi": game.lighting.env_res.sdfgi_enabled, "ssao": game.lighting.env_res.ssao_enabled,
		"directional_shadow": game.lighting.sun_light.shadow_enabled,
		"fixtures": _fixture_report()
	}


func _tap(key: Key) -> void:
	_send_key(key,true)
	await process_frame
	_send_key(key,false)
	await process_frame


func _click(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


func _smoke() -> void:
	await _record("startup")
	await _tap(KEY_ESCAPE)
	await _click(game.life_ui.upsampling_setting)
	await _record("first_click")
	if not game.lighting.upsampling_enabled:
		await _click(game.life_ui.upsampling_setting)
	await _record("fsr2")
	await _click(game.life_ui.quality_buttons["high"])
	await _record("high")
	await _click(game.life_ui.quality_buttons["medium"])
	await _record("medium_resumed")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_F5)
	await _tap(KEY_R)
	evidence["weather_before_read"] = game.lighting.current_weather
	await _tap(KEY_F9)
	await _record("after_read")
	if game.life_ui.menu_panel.visible:
		game.life_ui.close_all_panels()
	await _tap(KEY_ESCAPE)
	await _click(game.life_ui.upsampling_setting)
	await _record("native_restored")
	evidence["save_exists"] = FileAccess.file_exists(game.session_path)


func _compare() -> void:
	var keeper = game.residents.actors.get("cafe_keeper")
	if keeper != null:
		keeper.talking = true
		keeper.rotation.y = atan2(CAFE_EYE.x - keeper.position.x, CAFE_EYE.z - keeper.position.z)
	_pose(CAFE_EYE,CAFE_LOOK)
	for phase in ["native_before","fsr2","native_after"]:
		game.lighting.set_upsampling_enabled(phase == "fsr2")
		await _settle(5.0)
		await _record(phase+"_config")
		await _sample(phase,12.0)
		await _snapshot(phase)
