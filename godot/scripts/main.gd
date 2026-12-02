extends Node3D

# TE-G01 · Godot 4.7.2 Forward+ Native Production Pilot Main Entry.
# Clean checkout runnable: /Applications/Godot.app/Contents/MacOS/Godot --path godot
# Interactive controls:
#   Click screen = mouse look (ESC unlock) | WASD = walk | Shift = sprint | E = open/close door
#   R = cycle weather | L = fixed fixtures | V = cycle GI (SDFGI/VoxelGI/Low) | O = lock 0 EV
#   F = held flashlight | K = toggle foliage wind sway
#   1-4 = pick lamp type | P = place | G = move selected | Q = rotate +45 deg | T = toggle | X = remove | F5 = save | F9 = reload

const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const LightingEnvironmentScript = preload("res://scripts/lighting_env.gd")
const WorldLoaderScript = preload("res://scripts/world_loader.gd")
const LuminaireSystemScript = preload("res://scripts/luminaire_system.gd")
const PlayerControllerScript = preload("res://scripts/player_controller.gd")
const BenchmarkRunnerScript = preload("res://scripts/benchmark_runner.gd")

var repo_root: String = ""
var library
var lighting
var worlds
var luminaires
var player
var bench_runner: Node = null

var current_world: String = "cafe"
var selected_type_idx: int = 0
var selected_lum_id: String = ""
var hud_layer: CanvasLayer
var hud_status: Label
var hud_perf: Label
var hud_active_opt: OptionButton
var hud_type_opt: OptionButton
var hud_world_opt: OptionButton
var load_time_ms: int = 0
var _last_usec: int = 0

func _ready() -> void:
	var t0 = Time.get_ticks_msec()
	# Clean relative repo root from res:// (ZERO absolute developer machine paths!)
	repo_root = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()

	# Enable native GPU & CPU render time measurement on main viewport!
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	library = AssetLibraryScript.new()
	library.initialize(repo_root)
	assert(library.import_errors.is_empty(), "AssetLibrary import errors: " + str(library.import_errors))

	lighting = LightingEnvironmentScript.new()
	lighting.name = "LightingEnvironment"
	add_child(lighting)
	lighting.setup(repo_root)

	worlds = WorldLoaderScript.new()
	worlds.name = "WorldLoader"
	add_child(worlds)
	worlds.setup(repo_root, library, lighting)

	luminaires = LuminaireSystemScript.new()
	luminaires.name = "LuminaireSystem"
	add_child(luminaires)
	luminaires.setup(repo_root, library, lighting)

	player = PlayerControllerScript.new()
	add_child(player)
	player.camera.current = true

	var args = OS.get_cmdline_user_args()
	var run_mode = "interactive"
	var start_world = "cafe"
	for i in range(args.size()):
		if args[i] == "--verify": run_mode = "verify"
		elif args[i] == "--benchmark": run_mode = "benchmark"
		elif args[i] == "--bench1080": run_mode = "bench1080"
		elif args[i] == "--world" and i + 1 < args.size(): start_world = args[i + 1]

	load_world(start_world, true)
	load_time_ms = Time.get_ticks_msec() - t0
	_last_usec = Time.get_ticks_usec()
	print("TE_G01_READY mode=%s world=%s load_ms=%d gpu=%s" % [run_mode, current_world, load_time_ms, RenderingServer.get_video_adapter_name()])

	if run_mode != "interactive":
		player.benchmark_override = true
		bench_runner = BenchmarkRunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_run(run_mode, self)
	else:
		_build_hud()
		_refresh_hud_lists()

func _exit_tree() -> void:
	if library != null:
		library.dispose()

func load_world(world_name: String, with_samples: bool = true, layout_variant: String = "default") -> void:
	current_world = world_name
	luminaires.clear_all()
	luminaires.storage_scope = world_name + "_" + layout_variant
	worlds.clear_all()

	if world_name == "cafe":
		worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		worlds.add_ocean_plane()
		player.place_at_look(Vector3(4.2, 1.56, 7.6), Vector3(0.4, 1.45, 0.0))
	elif world_name == "grocery":
		worlds.mount_world("coastal_grocery_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		worlds.add_ocean_plane()
		player.place_at_look(Vector3(-2.0, 1.56, 6.2), Vector3(0.0, 1.40, 0.0))
	elif world_name == "coexist":
		worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, "default")
		worlds.mount_world("coastal_grocery_01", Vector3(11.5, 0.0, -1.0), 0.0, 1.0, true, "default")
		worlds.mount_world("rendering_lab_01", Vector3(-10.0, 0.0, -2.0), 0.0, 1.0, true, "default")
		worlds.add_ocean_plane()
		player.place_at_look(Vector3(1.5, 1.56, 11.2), Vector3(1.0, 1.40, -1.0))
	else:
		worlds.mount_world("rendering_lab_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		worlds.add_ocean_plane()
		player.place_at_look(Vector3(0.0, 1.56, 5.2), Vector3(0.0, 1.35, 0.0))

	if with_samples:
		luminaires.spawn_sample_set(world_name)
	if luminaires.entries.size() > 0:
		selected_lum_id = luminaires.entries[0]["id"]
	else:
		selected_lum_id = ""
	lighting.set_weather(lighting.current_weather)
	if hud_layer != null:
		_refresh_hud_lists()

func _process(delta: float) -> void:
	worlds.update_wind(delta)
	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - _last_usec) / 1000.0
	_last_usec = now_usec
	if hud_perf != null and Engine.get_process_frames() % 10 == 0:
		var rid = get_viewport().get_viewport_rid()
		var gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(rid)
		var cpu_ms = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var fps = Engine.get_frames_per_second()
		var calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		hud_perf.text = "TE-G01 Godot 4.7 Forward+ | %s | 天气:%s | GI:%s | 曝光:%s | %d FPS | Wall:%.1fms GPU:%.2fms CPU:%.2fms | Calls:%d" % [
			current_world, lighting.current_weather, lighting.gi_mode,
			"锁0EV" if lighting.lock_exposure else "自动",
			fps, wall_ms, gpu_ms, cpu_ms, int(calls)
		]

func _unhandled_input(event: InputEvent) -> void:
	if bench_runner != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				var order = ["day", "overcast", "night"]
				lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
				_set_status("切换天气 -> " + lighting.current_weather)
			KEY_L:
				lighting.set_fixtures_enabled(not lighting.fixtures_enabled)
				_set_status("固定吊灯: " + ("开" if lighting.fixtures_enabled else "关"))
			KEY_V:
				var order_gi = ["sdfgi", "voxelgi", "low"]
				var nxt = order_gi[(order_gi.find(lighting.gi_mode) + 1) % order_gi.size()]
				if nxt == "voxelgi":
					var bms = worlds.bake_all_voxel_gi()
					_set_status("切换 VoxelGI (局部体素烘焙 %.0f ms)" % bms)
				else:
					_set_status("切换 GI -> " + nxt)
				lighting.set_gi_mode(nxt)
			KEY_O:
				lighting.set_lock_exposure(not lighting.lock_exposure)
				_set_status("曝光模式: " + ("锁定 0 EV" if lighting.lock_exposure else "产品自动曝光"))
			KEY_E:
				_set_status(worlds.toggle_nearest_door(player.global_position))
			KEY_F:
				var on = player.toggle_held_flashlight()
				_set_status("手持手电: " + ("开" if on else "关"))
			KEY_K:
				worlds.wind_enabled = not worlds.wind_enabled
				_set_status("植物风动: " + ("开" if worlds.wind_enabled else "冻结"))
			KEY_1, KEY_2, KEY_3, KEY_4:
				selected_type_idx = event.keycode - KEY_1
				if hud_type_opt: hud_type_opt.selected = selected_type_idx
				_set_status("已选灯具类型: " + luminaires.get_label(luminaires.get_placeable_types()[selected_type_idx]))
			KEY_P: _action_place_luminaire()
			KEY_G: _action_move_luminaire()
			KEY_Q: _action_rotate_luminaire()
			KEY_T: _action_toggle_luminaire()
			KEY_X: _action_remove_luminaire()
			KEY_F5: _action_save_luminaires()
			KEY_F9: _action_load_luminaires()

func _action_place_luminaire() -> void:
	var aid = luminaires.get_placeable_types()[selected_type_idx]
	var tgt = player.get_placement_target(aid)
	var rec = luminaires.spawn(aid, tgt["at"], tgt["yaw"])
	selected_lum_id = rec["id"]
	_refresh_hud_lists()
	_set_status("已摆放: " + selected_lum_id)

func _action_move_luminaire() -> void:
	if selected_lum_id == "" or not luminaires.by_id.has(selected_lum_id): return
	var aid = luminaires.by_id[selected_lum_id]["assetId"]
	var tgt = player.get_placement_target(aid)
	luminaires.move_luminaire(selected_lum_id, tgt["at"], tgt["yaw"])
	_set_status("已移动至准星处: " + selected_lum_id)

func _action_rotate_luminaire() -> void:
	if selected_lum_id == "": return
	luminaires.rotate_by(selected_lum_id, PI * 0.25)
	_set_status("旋转 +45°: " + selected_lum_id)

func _action_toggle_luminaire() -> void:
	if selected_lum_id == "": return
	var on = luminaires.toggle_enabled(selected_lum_id)
	_refresh_hud_lists()
	_set_status(selected_lum_id + (" 开启" if on else " 关闭"))

func _action_remove_luminaire() -> void:
	if selected_lum_id == "": return
	var old = selected_lum_id
	luminaires.remove(old)
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	_set_status("已移除: " + old)

func _action_save_luminaires() -> void:
	var r = luminaires.save_to_disk()
	_set_status("已保存 %d 盏灯具至存档" % r["count"])

func _action_load_luminaires() -> void:
	var r = luminaires.load_from_disk()
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	_set_status(("已恢复 %d 盏灯具" % r["count"]) if r["loaded"] else "无此场景灯具存档")

func _set_status(msg: String) -> void:
	if hud_status != null:
		hud_status.text = msg

func _refresh_hud_lists() -> void:
	if hud_active_opt == null: return
	hud_active_opt.clear()
	if luminaires.entries.is_empty():
		hud_active_opt.add_item("无动态灯")
		selected_lum_id = ""
		return
	var sel_idx = 0
	for i in range(luminaires.entries.size()):
		var e = luminaires.entries[i]
		hud_active_opt.add_item(e["id"] + (" · 开" if e["enabled"] else " · 关"))
		hud_active_opt.set_item_metadata(i, e["id"])
		if e["id"] == selected_lum_id:
			sel_idx = i
	hud_active_opt.selected = sel_idx
	selected_lum_id = str(hud_active_opt.get_item_metadata(sel_idx))

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	# Crosshair dot
	var cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.72)
	cross.size = Vector2(4, 4)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	hud_layer.add_child(cross)

	# Top telemetry bar
	var top_panel = PanelContainer.new()
	top_panel.position = Vector2(10, 10)
	var top_vb = VBoxContainer.new()
	top_panel.add_child(top_vb)
	hud_perf = Label.new()
	hud_perf.text = "TE-G01 Godot 4.7 Forward+"
	top_vb.add_child(hud_perf)
	hud_status = Label.new()
	hud_status.text = "左键点击画面环视(ESC释放) | WASD行走 | E开关门 | R切天气 | L吊灯 | V切GI | O锁曝光 | F手持手电 | P摆/G移/Q转/T关/X删/F5存/F9读"
	top_vb.add_child(hud_status)
	hud_layer.add_child(top_panel)

	# Right-side interactive control panel
	var panel = PanelContainer.new()
	panel.position = Vector2(930, 68)
	panel.custom_minimum_size = Vector2(336, 0)
	var vb = VBoxContainer.new()
	panel.add_child(vb)

	var row0 = HBoxContainer.new()
	hud_world_opt = OptionButton.new()
	for w in ["cafe", "grocery", "coexist"]:
		hud_world_opt.add_item("场景: " + w)
	hud_world_opt.item_selected.connect(func(idx):
		var ws = ["cafe", "grocery", "coexist"]
		load_world(ws[idx], true)
		_set_status("切换场景 -> " + ws[idx])
	)
	row0.add_child(hud_world_opt)
	var btn_w = Button.new(); btn_w.text = "天气(R)"; btn_w.pressed.connect(func():
		var order = ["day", "overcast", "night"]
		lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
	)
	row0.add_child(btn_w)
	var btn_f = Button.new(); btn_f.text = "吊灯(L)"; btn_f.pressed.connect(func(): lighting.set_fixtures_enabled(not lighting.fixtures_enabled))
	row0.add_child(btn_f)
	vb.add_child(row0)

	var row1 = HBoxContainer.new()
	hud_type_opt = OptionButton.new()
	for aid in luminaires.get_placeable_types():
		hud_type_opt.add_item(luminaires.get_label(aid))
	hud_type_opt.item_selected.connect(func(idx): selected_type_idx = idx)
	row1.add_child(hud_type_opt)
	var btn_p = Button.new(); btn_p.text = "摆放(P)"; btn_p.pressed.connect(_action_place_luminaire)
	row1.add_child(btn_p)
	vb.add_child(row1)

	var row2 = HBoxContainer.new()
	hud_active_opt = OptionButton.new()
	hud_active_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_active_opt.item_selected.connect(func(idx):
		var meta = hud_active_opt.get_item_metadata(idx)
		if meta != null: selected_lum_id = str(meta)
	)
	row2.add_child(hud_active_opt)
	vb.add_child(row2)

	var row3 = HBoxContainer.new()
	for spec in [["移至眼前(G)", _action_move_luminaire], ["转45°(Q)", _action_rotate_luminaire], ["开关(T)", _action_toggle_luminaire], ["移除(X)", _action_remove_luminaire]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row3.add_child(b)
	vb.add_child(row3)

	var row4 = HBoxContainer.new()
	for spec in [["保存(F5)", _action_save_luminaires], ["恢复(F9)", _action_load_luminaires], ["开关门(E)", func(): _set_status(worlds.toggle_nearest_door(player.global_position))]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row4.add_child(b)
	vb.add_child(row4)

	hud_layer.add_child(panel)
