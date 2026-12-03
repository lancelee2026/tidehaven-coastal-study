extends "res://scripts/g06_verify_runner.gd"
## QA host uses the real input handlers and collision. No pose setter is used by the loop.

var district := "/tmp/tidehaven-g07"
var evidence: Dictionary = {}
var last_wall_usec := 0
var check_mode := ""
var capture_video := false
var route_clock := 0
var wall_samples: Array = []
var draw_samples: Array = []
var gpu_samples: Array = []
var memory_peaks := Vector3.ZERO
var frame_times: Array = []
var frame_accumulator := 0.0
var video_on := false
var recorder: AudioEffectCapture
var audio_file: FileAccess
var count_frames := 0
var perf_start_weather := ""

func start_g07(request: String, p_host) -> void:
	check_mode = request
	perf_start_weather = p_host.lighting.current_weather
	host = p_host
	var opts := OS.get_cmdline_user_args()
	var index := opts.find("--g07-evidence")
	if index >= 0 and index + 1 < opts.size():
		district = opts[index + 1]
	capture_video = opts.has("--g07-video") and check_mode in ["g07_input","g08_input","g10_route"]
	DirAccess.make_dir_recursive_absolute(district)
	call_deferred("_run")


func _process(delta: float) -> void:
	if route_clock == 0:
		return
	var now := Time.get_ticks_usec()
	if last_wall_usec > 0:
		wall_samples.append((now - last_wall_usec) / 1000.0)
	last_wall_usec = now
	if wall_samples.size() % 20 == 0:
		draw_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
		if is_finite(gpu) and gpu > 0.0:
			gpu_samples.append(gpu)
		memory_peaks.x = maxf(memory_peaks.x, Performance.get_monitor(Performance.MEMORY_STATIC))
		memory_peaks.y = maxf(memory_peaks.y, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		memory_peaks.z = maxf(memory_peaks.z, Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	if recorder != null and audio_file != null:
		var available := recorder.get_frames_available()
		if available > 0:
			for sample in recorder.get_buffer(available):
				audio_file.store_16(int(clampf(sample.x,-1.0,1.0) * 32767.0) & 65535)
				audio_file.store_16(int(clampf(sample.y,-1.0,1.0) * 32767.0) & 65535)
	if video_on:
		frame_accumulator += delta
		if frame_accumulator >= 0.10:
			frame_accumulator = fmod(frame_accumulator, 0.10)
			var image := get_viewport().get_texture().get_image()
			image.resize(960, 540, Image.INTERPOLATE_LANCZOS)
			image.save_jpg(district.path_join("frames/%06d.jpg" % count_frames), 0.87)
			frame_times.append(Time.get_ticks_usec() - route_clock)
			count_frames += 1


func _shot(file: String) -> void:
	await _wait_frames(3)
	var image := get_viewport().get_texture().get_image()
	if not image.is_empty():
		image.save_jpg(district.path_join(file + ".jpg"), 0.94)


func _mark(name_now: String, passed: bool) -> bool:
	var pos: Vector3 = host.player.global_position
	evidence[name_now] = {
		"pass": passed, "pos": [pos.x,pos.y,pos.z], "world":host.current_world, "water":int(host.player.water_mode),
		"elapsed_ms": float(Time.get_ticks_usec()-route_clock)/1000.0, "mount_ms":host.latest_world_mount_ms,
	}
	print("G07_STEP ", name_now, " ", evidence[name_now])
	return passed


func _click(control: Control) -> void:
	if control == null or not control.is_visible_in_tree():
		return
	var point := control.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for state in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.position = point
		ev.global_position = point
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = state
		Input.parse_input_event(ev)
		await _wait_frames(3)


func _button(root: Node, text: String) -> Button:
	for child in root.get_children():
		if child is Button and text in child.text and not child.disabled:
			return child
		var b := _button(child,text)
		if b != null:
			return b
	return null


func _walk(point: Vector3, radius: float = 0.35, seconds: float = 12.0) -> bool:
	return await _walk_toward_via_wasd(point, radius, seconds)


func _move_in_column(target: Vector3, timeout: float = 12.0, radius: float = 1.0) -> bool:
	var start := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - start) < timeout * 1000.0:
		var eye: Vector3 = host.player.camera.global_position
		if target.distance_to(eye) < radius:
			_send_key(KEY_W,false)
			return true
		await _aim_player_via_mouse_motion(target,4)
		_send_key(KEY_W,true)
		await _wait_frames(8)
	_send_key(KEY_W,false)
	return false


func _recording_start() -> void:
	if not capture_video:
		return
	DirAccess.make_dir_recursive_absolute(district.path_join("frames"))
	recorder = AudioEffectCapture.new()
	recorder.buffer_length = 1.0
	AudioServer.add_bus_effect(0,recorder)
	audio_file = FileAccess.open(district.path_join("route-stereo.pcm"),FileAccess.WRITE)
	video_on = true


func _run() -> void:
	await _wait_frames(22)
	await _await_scene()
	if check_mode == "g07_reload":
		await _reload()
	else:
		_recording_start()
		route_clock = Time.get_ticks_usec()
		if check_mode == "g07_water_perf":
			await _performance_route()
		else:
			await _life_loop()
	_finish_g07()


func _await_scene() -> void:
	await _wait_phys(6)
	if not host.player.mouse_captured and not host.life_ui.any_panel_open():
		await _aim_player_via_mouse_motion(host.player.camera.global_position - host.player.camera.global_basis.z * 3.0,2)


func _depart() -> bool:
	if host.worlds.reef_water == null:
		return _mark("reef_loaded",false)
	_mark("reef_loaded",true)
	await _walk(Vector3(-6.49,0,-1.15),0.25,7.0)
	if not host.worlds.is_front_door_open():
		await _aim_player_via_mouse_motion(Vector3(-6.48,3.68,-0.02),6)
		await _tap_key(KEY_E)
	_mark("front_door_used",host.worlds.is_front_door_open())
	await _walk(Vector3(-6.52,0,2.6),0.22,8.0)
	await _walk(Vector3(-6.61,0,4.05),0.24,7.0)
	return _mark("left_default_house",host.player.global_position.z > 3.45)


func _enter_water() -> bool:
	await _walk(Vector3(-4.0,0,6.5),0.40)
	await _walk(Vector3(2.7,0,10.1),0.48)
	await _walk(Vector3(13.3,0,10.0),0.44)
	return _mark("surface_swim",host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)


func _life_loop() -> void:
	if not await _depart() or not await _enter_water():
		await _shot("failure")
		return
	await _aim_player_via_mouse_motion(Vector3(40,-0.5,10),8)
	await _shot("02-surface")
	await _walk(Vector3(37.9,0,10.45),0.45,19.0)
	await _hold_key_sec(KEY_CTRL,.55)
	_mark("dived",host.player.water_mode == host.player.WaterMode.SUBMERGED)
	var picked: Array = []
	for id_now in ["reef_canyon_conch_01","reef_canyon_cucumber_01"]:
		for node in host.foraging.forage_nodes:
			if node["id"] != id_now:
				continue
			var p: Vector3 = node["pos"]
			await _move_in_column(p+Vector3(-0.62,0.65,0.2),12.0,0.93)
			await _aim_player_via_mouse_motion(p+Vector3(0,.12,0),7)
			await _wait_phys(4)
			await _shot("capture-" + id_now)
			await _tap_key(KEY_E)
			if host.inventory.collected_forage.has(id_now):
				picked.append(id_now)
			var total: int = host.inventory.get_total_shell_value()
			await _tap_key(KEY_E)
			_mark("duplicate_" + id_now,host.inventory.get_total_shell_value() == total)
			break
	_mark("two_historical_catches",picked.size()==2 and host.inventory.get_total_shell_value()==5)
	await _aim_player_via_mouse_motion(Vector3(63,-5,10),8)
	await _shot("03-reef")
	await _move_in_column(Vector3(61.0,-4.9,9.4),13.0,1.45)
	_mark("deep_canyon_observed",host.player.global_position.x > 54.0 and host.player.camera.global_position.y < -3.4)
	await _aim_player_via_mouse_motion(Vector3(70,-16.0,11.0),8)
	await _shot("03-deep-canyon")
	await _aim_player_via_mouse_motion(Vector3(58,0.3,15),7)
	await _shot("03-looking-up")
	await _hold_key_sec(KEY_SPACE,3.7)
	_mark("resurfaced",host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)
	await _walk(Vector3(9.5,0,10.1),0.42,22.0)
	await _walk(Vector3(3.0,0,10.2),0.48,8.0)
	if not _mark("returned_to_land",host.player.water_mode == host.player.WaterMode.LAND):
		return
	await _aim_player_via_mouse_motion(Vector3(-5.0,2.3,0.0),6)
	await _shot("02-returned-to-shore")

	await _walk(Vector3(-1.2,0,8.05),0.42)
	await _walk(Vector3(-2.6,0,5.6),0.82)
	var sign: Vector3 = host.foraging.interact_zones[0]["pos"]
	await _aim_player_via_mouse_motion(sign,8)
	await _tap_key(KEY_E)
	await _wait_phys(15)
	if not _mark("reached_grocery_sign",host.current_world == "grocery"):
		await _shot("failure")
		return
	await _walk(Vector3(-2.35,0,3.3),0.22)
	if not host.worlds.is_front_door_open():
		await _aim_player_via_mouse_motion(Vector3(-2.35,1.1,2.4),5)
		await _tap_key(KEY_E)
	await _walk(Vector3(-2.35,0,1.35),0.25)
	await _walk(Vector3(-1.25,0,.35),0.25)
	await _aim_player_via_mouse_motion(Vector3(-.35,1.25,-.42),8)
	await _tap_key(KEY_E)
	await _wait_frames(12)
	if not _mark("counter_opened_by_e",host.life_ui.shop_panel.visible):
		await _shot("failure")
		return
	await _shot("04-counter")
	await _click(_button(host.life_ui.shop_offers_box,"兑换 (5值)"))
	_mark("exact_trade",host.inventory.get_total_shell_value()==0 and host.inventory.get_count("lamp_table_ceramic")==1)
	await _tap_key(KEY_ESCAPE)
	await _walk(Vector3(-2.35,0,1.55),.30)
	await _walk(Vector3(-2.35,0,3.95),.35)
	await _walk(Vector3(.60,0,4.20),.72)
	await _aim_player_via_mouse_motion(Vector3(1.85,.95,4.45),8)
	await _tap_key(KEY_E)
	await _wait_phys(15)
	if not _mark("returned_home_via_sign",host.current_world=="cottage"):
		return
	await _walk(Vector3(-4.85,0,-.55),.6)
	await _tap_key(KEY_I)
	await _wait_frames(10)
	await _click(_button(host.life_ui.inv_items_box,"选择摆放"))
	await _tap_key(KEY_Q)
	await _aim_player_via_mouse_motion(Vector3(-4.35,2.68,-1.45),8)
	await _tap_key(KEY_E)
	var placed := _owned_lamps()
	_mark("placed_owned_lamp",placed.size()==1 and host.inventory.get_count("lamp_table_ceramic")==0)
	if placed.size()==1:
		var where: Vector3 = placed[0]["root"].global_position + Vector3(0,.38,0)
		await _aim_player_via_mouse_motion(where,8)
		var was_on := bool(placed[0].get("enabled",false))
		await _tap_key(KEY_E)
		if bool(placed[0].get("enabled",false)) == was_on:
			await _aim_player_via_mouse_motion(placed[0]["root"].global_position + Vector3(0,0.16,0),6)
			await _tap_key(KEY_E)
		_mark("lamp_interacted",bool(placed[0].get("enabled",false)) != was_on)
	await _tap_key(KEY_R)
	await _tap_key(KEY_R)
	await _tap_key(KEY_H)
	await _tap_key(KEY_F5)
	await _shot("05-home-saved")
	_mark("save_written",FileAccess.file_exists(host.session_path))


func _owned_lamps() -> Array:
	return host.luminaires.entries.filter(func(entry): return bool(entry.get("ownedByPlayer",false)) and entry.get("assetId")=="shared_coastal_table_lamp")


func _reload() -> void:
	route_clock = Time.get_ticks_usec()
	# F9 is the same public input path as the player's ordinary restore shortcut.
	# It avoids coupling process-restart verification to first-frame mouse focus.
	await _tap_key(KEY_F9)
	await _wait_frames(22)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(host.session_path))
	var lamps := _owned_lamps()
	_mark("restart_unique_lamp",lamps.size()==1 and host.inventory.get_count("lamp_table_ceramic")==0)
	_mark("restart_catches_not_refunded",host.inventory.get_total_shell_value()==0 and host.inventory.collected_forage.has("reef_canyon_conch_01") and host.inventory.collected_forage.has("reef_canyon_cucumber_01"))
	var cat_position_matches := false
	var lamp_switch_matches := false
	if saved is Dictionary:
		var cat_pos: Array = saved.get("cat", {}).get("pos", [])
		if is_instance_valid(host.cat_companion) and cat_pos.size() == 3:
			var old_pos := Vector3(float(cat_pos[0]), float(cat_pos[1]), float(cat_pos[2]))
			cat_position_matches = host.cat_companion.global_position.distance_to(old_pos) < 0.35
		if lamps.size() == 1:
			for old_lamp in saved.get("placedByWorld", {}).get(str(saved.get("world", "cottage")), []):
				if old_lamp.get("instanceId") == lamps[0].get("id"):
					lamp_switch_matches = old_lamp.get("enabled") == lamps[0].get("enabled")
					break
	_mark("restart_lamp_switch_preserved", lamp_switch_matches)
	_mark("restart_room_state",saved is Dictionary and host.worlds.hearth_enabled == bool(saved.get("hearthEnabled",false))
		and host.worlds.get_doors_state_dict() == saved.get("doors",{}) and cat_position_matches)
	await _shot("restart")


func _performance_route() -> void:
	if not await _depart():
		return
	if not await _enter_water():
		return
	var measured_start := Time.get_ticks_usec()
	route_clock = measured_start
	last_wall_usec = 0
	wall_samples.clear()
	draw_samples.clear()
	gpu_samples.clear()
	while Time.get_ticks_usec() - measured_start < 60000000:
		await _walk(Vector3(38,0,10),.42,14.0)
		_mark("perf_surface_out",host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)
		await _hold_key_sec(KEY_CTRL,.58)
		await _move_in_column(Vector3(43,-1.75,13),5.8,1.2)
		await _aim_player_via_mouse_motion(Vector3(54,-5,11),6)
		_mark("perf_submerged",host.player.water_mode == host.player.WaterMode.SUBMERGED)
		await _hold_key_sec(KEY_SPACE,1.6)
		await _walk(Vector3(12,0,10),.42,14.0)
	_mark("water_perf_elapsed",Time.get_ticks_usec()-measured_start >= 60000000)
	evidence["water_measure_usec"] = Time.get_ticks_usec()-measured_start


func _finish_g07() -> void:
	video_on = false
	if audio_file != null:
		audio_file.close()
		audio_file = null
	if recorder != null:
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
		recorder = null
	var elapsed := float(Time.get_ticks_usec()-route_clock)/1000000.0
	var frames := wall_samples.size()
	var f := FileAccess.open(district.path_join(check_mode + ".json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({
		"mode":check_mode,"weather":perf_start_weather,"pid":OS.get_process_id(),"build":host.G07_BUILD,
		"input":"Godot Input.parse_input_event keyboard/mouse; no player pose setters in route",
		"resolution":[get_viewport().size.x,get_viewport().size.y],"quality":host.lighting.quality_tier,
		"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),
		"elapsed_sec":elapsed,"frame_count":frames,"vsync":DisplayServer.window_get_vsync_mode(),"thermal":"NOT_MEASURED","fps":frames/elapsed,"wall_ms":_stats(wall_samples),
		"raw_frame_ms":wall_samples,"draw_calls":_stats(draw_samples),"gpu_timer": "NOT_AVAILABLE" if gpu_samples.is_empty() else _stats(gpu_samples),
		"peak_static_bytes":memory_peaks.x,"peak_video_bytes":memory_peaks.y,"peak_nodes":memory_peaks.z,
		"video_timestamps_us":frame_times,"audio_rate":AudioServer.get_mix_rate(),
		"steps":evidence,
	}, "  "))
	f.close()
	await _wait_frames(3)
	if check_mode == "g07_input" or check_mode == "g07_reload":
		await _tap_key(KEY_ESCAPE)
		await _wait_frames(8)
		await _click(_button(host.life_ui,"退出游戏"))
	get_tree().quit()
