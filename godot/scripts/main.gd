extends Node3D

# TE-G04 · 海边小屋猫咪陪伴正式生产与环境收口 · Godot 4.7.2 Forward+ Entry (res:// ONLY).
# Interactive Controls:
#   Left-Click = mouse look (ESC release) | WASD = walk | Shift = sprint
#   E = pet cat (when looking nearby) OR open/close door & sea window | B = pet cat directly
#   H = toggle hearth fireplace | C = sit / stand (cat may come rest nearby!)
#   R = cycle weather (day / overcast / night rainstorm) | L = fixed lights
#   U = quality tier (High / Medium / Low) | V = toggle SDFGI / VoxelGI | O = lock 0 EV
#   M = mute audio | - / = = audio volume | F = held flashlight (shared contract) | K = wind sway
#   1-4 = pick lamp | P = place (strict physics) | G = move | Q = rotate +45° | T = toggle | X = remove
#   F1 = hide/show HUD | F5 = full session save (incl. cat) | F9 = full session reload | F12 = save native PNG

const AssetLibraryScript = preload("res://scripts/asset_library.gd")
const LightingEnvironmentScript = preload("res://scripts/lighting_env.gd")
const WorldLoaderScript = preload("res://scripts/world_loader.gd")
const LuminaireSystemScript = preload("res://scripts/luminaire_system.gd")
const AudioEnvironmentScript = preload("res://scripts/audio_environment.gd")
const PlayerControllerScript = preload("res://scripts/player_controller.gd")
const BenchmarkRunnerScript = preload("res://scripts/benchmark_runner.gd")
const C0AblationScript = preload("res://scripts/c0_ablation.gd")
const CatCompanionScene = preload("res://scenes/CatCompanion.tscn")

var library
var lighting
var worlds
var luminaires
var audio_env
var player
var cat_companion = null
var cat_enabled: bool = true
var cat_mount_in_non_cottage: bool = false
var bench_runner: Node = null

var current_world: String = "cottage"
var current_world_def: Dictionary = {}
var selected_type_idx: int = 0
var selected_lum_id: String = ""
var hud_layer: CanvasLayer
var hud_status: Label
var hud_perf: Label
var hud_active_opt: OptionButton
var hud_type_opt: OptionButton
var hud_world_opt: OptionButton
var hud_hidden: bool = false
var load_time_ms: int = 0
var _last_usec: int = 0

func _ready() -> void:
	var t0 = Time.get_ticks_msec()
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)

	library = AssetLibraryScript.new()
	library.initialize()
	assert(library.import_errors.is_empty(), "AssetLibrary import errors: " + str(library.import_errors))

	lighting = LightingEnvironmentScript.new()
	lighting.name = "LightingEnvironment"
	add_child(lighting)
	lighting.setup()

	worlds = WorldLoaderScript.new()
	worlds.name = "WorldLoader"
	add_child(worlds)
	worlds.setup(library, lighting)

	luminaires = LuminaireSystemScript.new()
	luminaires.name = "LuminaireSystem"
	add_child(luminaires)
	luminaires.setup(library, lighting)

	audio_env = AudioEnvironmentScript.new()
	audio_env.name = "AudioEnvironment"
	add_child(audio_env)
	audio_env.setup()

	player = PlayerControllerScript.new()
	player.world_loader_ref = worlds
	add_child(player)
	player.bind_held_flashlight_contract(luminaires)
	player.init_placement_preview(self)
	player.camera.current = true

	var args = OS.get_cmdline_user_args()
	var run_mode = "interactive"
	var start_world = "cottage"
	var start_quality = "medium" # TE-G04 recommended default tier
	var start_weather = "day"
	for i in range(args.size()):
		if args[i] == "--verify": run_mode = "verify"
		elif args[i] == "--benchmark": run_mode = "benchmark"
		elif args[i] == "--bench1080": run_mode = "bench1080"
		elif args[i] == "--soak": run_mode = "soak"
		elif args[i] == "--capture-video": run_mode = "capture_video"
		elif args[i] == "--standalone-smoke": run_mode = "standalone_smoke"
		elif args[i] == "--c0-ablation": run_mode = "c0_ablation"
		elif args[i] == "--world" and i + 1 < args.size(): start_world = args[i + 1]
		elif args[i] == "--quality" and i + 1 < args.size(): start_quality = args[i + 1]
		elif args[i] == "--weather" and i + 1 < args.size(): start_weather = args[i + 1]
		elif args[i] == "--cat" and i + 1 < args.size(): cat_enabled = (args[i + 1].to_lower() != "off")

	lighting.set_quality_tier(start_quality)
	load_world(start_world, true)
	lighting.set_weather(start_weather)
	load_time_ms = Time.get_ticks_msec() - t0
	_last_usec = Time.get_ticks_usec()
	print("TE_G04_READY mode=%s world=%s quality=%s cat=%s load_ms=%d gpu=%s" % [
		run_mode, current_world, lighting.quality_tier, str(cat_companion != null), load_time_ms, RenderingServer.get_video_adapter_name()
	])

	if run_mode == "c0_ablation":
		player.benchmark_override = true
		bench_runner = C0AblationScript.new()
		add_child(bench_runner)
		bench_runner.start_run(self)
	elif run_mode != "interactive":
		player.benchmark_override = true
		bench_runner = BenchmarkRunnerScript.new()
		add_child(bench_runner)
		bench_runner.start_run(run_mode, self)
	else:
		_build_hud()
		_refresh_hud_lists()

func _exit_tree() -> void:
	_despawn_cat()
	if worlds != null:
		worlds.clear_all()
	if luminaires != null:
		luminaires.clear_all()
	if library != null:
		library.dispose()

func _despawn_cat() -> void:
	if cat_companion != null and is_instance_valid(cat_companion):
		remove_child(cat_companion)
		cat_companion.free()
	cat_companion = null

func set_cat_enabled(enabled: bool) -> void:
	cat_enabled = enabled
	if not enabled:
		_despawn_cat()
	elif cat_companion == null and (current_world == "cottage" or cat_mount_in_non_cottage):
		mount_cat_for_current_world()

func mount_cat_for_current_world() -> void:
	_despawn_cat()
	if not cat_enabled or worlds.active_cat_anchors.is_empty():
		return
	var cat = CatCompanionScene.instantiate()
	cat.name = "CatCompanion_" + current_world
	add_child(cat)
	cat.configure(current_world, worlds.active_cat_anchors, worlds.active_cat_hazards, worlds, player)
	cat_companion = cat

func load_world(world_name: String, with_samples: bool = true, layout_variant: String = "default") -> void:
	current_world = world_name
	_despawn_cat()
	luminaires.clear_all()
	luminaires.storage_scope = world_name + "_" + layout_variant
	worlds.clear_all()
	current_world_def = {}

	if world_name == "cottage":
		var rec = worlds.mount_world("cottage_a87_phase1", Vector3.ZERO, 0.0, 1.0, false, "default")
		current_world_def = rec["def"]
		var sp = current_world_def["spawnPose"]
		var eye = sp["eye"]; var look = sp["look"]
		player.place_at_look(Vector3(float(eye[0]), float(eye[1]), float(eye[2])), Vector3(float(look[0]), float(look[1]), float(look[2])), float(current_world_def.get("eyeHeight", 1.64)))
	elif world_name == "cafe":
		var rec = worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(4.2, 1.56, 7.6), Vector3(0.4, 1.45, 0.0), 1.56)
	elif world_name == "grocery":
		var rec = worlds.mount_world("coastal_grocery_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(-2.0, 1.56, 6.2), Vector3(0.0, 1.40, 0.0), 1.56)
	elif world_name == "coexist":
		worlds.mount_world("coastal_cafe_01", Vector3.ZERO, 0.0, 1.0, false, "default")
		worlds.mount_world("coastal_grocery_01", Vector3(11.5, 0.0, -1.0), 0.0, 1.0, true, "default")
		worlds.mount_world("rendering_lab_01", Vector3(-10.0, 0.0, -2.0), 0.0, 1.0, true, "default")
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(1.5, 1.56, 11.2), Vector3(1.0, 1.40, -1.0), 1.56)
	else:
		var rec = worlds.mount_world("rendering_lab_01", Vector3.ZERO, 0.0, 1.0, false, layout_variant)
		current_world_def = rec["def"]
		worlds.add_ocean_plane(-0.28, -110.0)
		player.place_at_look(Vector3(0.0, 1.56, 5.2), Vector3(0.0, 1.35, 0.0), 1.56)

	if with_samples:
		luminaires.spawn_sample_set(world_name, current_world_def)
		var default_lamp_on = (lighting.current_weather != "day")
		for e in luminaires.entries:
			luminaires.set_enabled(str(e["id"]), default_lamp_on)
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	lighting.set_weather(lighting.current_weather)

	# Spawn reusable domestic cat companion in Cottage (or when cross-building verification is explicitly enabled)
	if cat_enabled and (world_name == "cottage" or cat_mount_in_non_cottage):
		mount_cat_for_current_world()

	if hud_layer != null:
		_refresh_hud_lists()

func _process(delta: float) -> void:
	worlds.update_environment_effects(delta, player.camera.global_position)
	if audio_env != null:
		var indoors = worlds.is_player_indoors(player.camera.global_position)
		audio_env.update_environment(
			delta,
			lighting.current_weather,
			indoors,
			worlds.is_front_door_open(),
			worlds.sea_window_open,
			worlds.hearth_enabled,
			worlds.is_cottage_active
		)

	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - _last_usec) / 1000.0
	_last_usec = now_usec

	if bench_runner == null and player != null:
		var ptypes = luminaires.get_placeable_types()
		if selected_type_idx < ptypes.size():
			var ray = player.get_aim_ray()
			var vr = luminaires.validate_placement(get_world_3d().direct_space_state, ray["origin"], ray["dir"], ptypes[selected_type_idx])
			player.update_preview(vr)
		if player.shoreline_notice_text != "":
			_set_status(player.shoreline_notice_text)

	if hud_perf != null and not hud_hidden and Engine.get_process_frames() % 10 == 0:
		var rid = get_viewport().get_viewport_rid()
		var cpu_ms = RenderingServer.viewport_get_measured_render_time_cpu(rid)
		var fps = Engine.get_frames_per_second()
		var calls = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		var hearth_txt = ("炉火:开" if worlds.hearth_enabled else "炉火:关") if worlds.is_cottage_active else ""
		var cat_txt = ("猫:%s" % cat_companion.state) if (cat_companion != null and is_instance_valid(cat_companion)) else "猫:关"
		var aud_txt = "静音" if audio_env.muted else ("音量:%d%%" % int(round(audio_env.master_volume * 100.0)))
		hud_perf.text = "TE-G04 Godot 4.7 Forward+ | %s | %s | %s | %s | %s %s | %d FPS | Wall:%.1fms CPU:%.2fms | Calls:%d" % [
			current_world, lighting.current_weather, lighting.quality_tier, cat_txt, hearth_txt, aud_txt,
			fps, wall_ms, cpu_ms, int(calls)
		]

func save_session_state() -> Dictionary:
	var lum_res = luminaires.save_to_disk()
	var sess_path = "user://te_g04_session_" + current_world + ".json"
	var payload = {
		"schemaVersion": "1.1.0",
		"world": current_world,
		"weather": lighting.current_weather,
		"qualityTier": lighting.quality_tier,
		"fixturesEnabled": lighting.fixtures_enabled,
		"hearthEnabled": worlds.hearth_enabled,
		"seaWindowOpen": worlds.sea_window_open,
		"doors": worlds.get_doors_state_dict(),
		"player": player.get_pose_dict(),
		"audio": audio_env.get_state_dict(),
		"cat": cat_companion.serialize() if (cat_companion != null and is_instance_valid(cat_companion)) else {},
		"luminaireCount": lum_res["count"],
	}
	var f = FileAccess.open(sess_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()
	return {"saved": f != null, "path": sess_path, "luminaireCount": lum_res["count"], "payload": payload}

func load_session_state() -> Dictionary:
	var lum_res = luminaires.load_from_disk()
	var sess_path = "user://te_g04_session_" + current_world + ".json"
	if not FileAccess.file_exists(sess_path):
		return {"loaded": false, "luminaireCount": lum_res["count"]}
	var d = JSON.parse_string(FileAccess.get_file_as_string(sess_path))
	if not (d is Dictionary):
		return {"loaded": false, "luminaireCount": lum_res["count"]}
	if d.has("qualityTier"):
		lighting.set_quality_tier(str(d["qualityTier"]))
	if d.has("weather"):
		lighting.set_weather(str(d["weather"]))
	if d.has("fixturesEnabled"):
		lighting.set_fixtures_enabled(bool(d["fixturesEnabled"]))
	if d.has("hearthEnabled") and worlds.is_cottage_active:
		worlds.set_hearth_enabled(bool(d["hearthEnabled"]))
	if d.has("seaWindowOpen") and worlds.is_cottage_active:
		worlds.sea_window_open = bool(d["seaWindowOpen"])
	if d.has("doors") and d["doors"] is Dictionary:
		worlds.apply_doors_state_dict(d["doors"])
	if d.has("audio") and d["audio"] is Dictionary:
		audio_env.apply_state_dict(d["audio"])
	if d.has("player") and d["player"] is Dictionary:
		var safe_fb = Vector3(-5.03, 2.68, -0.92) if current_world == "cottage" else Vector3(0.0, 0.0, 4.0)
		player.apply_pose_dict(d["player"], safe_fb)
	var cat_restored = false
	if d.has("cat") and d["cat"] is Dictionary and not d["cat"].is_empty():
		if cat_companion != null and is_instance_valid(cat_companion):
			cat_restored = cat_companion.deserialize(d["cat"])
	selected_lum_id = luminaires.entries[0]["id"] if luminaires.entries.size() > 0 else ""
	_refresh_hud_lists()
	return {"loaded": true, "luminaireCount": lum_res["count"], "catRestored": cat_restored, "state": d}

func _action_pet_cat() -> void:
	if cat_companion == null or not is_instance_valid(cat_companion):
		_set_status("当前场景没有陪伴猫咪")
		return
	var ray = player.get_aim_ray()
	var res = cat_companion.try_pet(ray["origin"], ray["dir"])
	_set_status(str(res.get("message", "")))

func _action_take_screenshot() -> void:
	var was_hidden = hud_hidden
	if hud_layer != null:
		hud_layer.visible = false
	await get_tree().process_frame
	var dir_path = ProjectSettings.globalize_path("user://screenshots")
	DirAccess.make_dir_recursive_absolute(dir_path)
	var fname = "tidehaven_g04_%s_%s_%d.png" % [current_world, lighting.current_weather, Time.get_ticks_msec()]
	var full = dir_path.path_join(fname)
	var img = get_viewport().get_texture().get_image()
	img.save_png(full)
	if hud_layer != null:
		hud_layer.visible = not was_hidden
	_set_status("截图已保存: " + full)

func _unhandled_input(event: InputEvent) -> void:
	if bench_runner != null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R:
				var order = ["day", "overcast", "night"]
				lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
				_set_status("切换天气 -> " + lighting.current_weather + " (玩家、猫咪与物品保持不变)")
			KEY_H:
				if worlds.is_cottage_active:
					var hon = worlds.toggle_hearth()
					_set_status("壁炉炉火: " + ("已点燃" if hon else "已熄灭（零残留）"))
			KEY_C:
				if player.is_seated:
					player.stand_up()
					_set_status("已起身")
				else:
					var seat = worlds.find_nearest_seat(player.global_position)
					if seat.is_empty():
						_set_status("附近无座位（可靠近观海窗榻、客厅沙发或门廊木椅按 C）")
					else:
						player.sit_at(seat)
						_set_status("已坐下: " + str(seat["label"]) + "（再按 C 起身）")
			KEY_B:
				_action_pet_cat()
			KEY_E:
				# Universal interact key: pet cat if looking closely at cat, else interact with door/window
				var handled_cat = false
				if cat_companion != null and is_instance_valid(cat_companion):
					var ray = player.get_aim_ray()
					var to_c = (cat_companion.global_position + Vector3(0.0, 0.22, 0.0)) - ray["origin"]
					if to_c.length() <= 2.35 and ray["dir"].normalized().dot(to_c.normalized()) >= 0.58:
						var pres = cat_companion.try_pet(ray["origin"], ray["dir"])
						_set_status(str(pres.get("message", "")))
						handled_cat = true
				if not handled_cat:
					_set_status(worlds.toggle_nearest_door_or_window(player.global_position))
			KEY_M:
				var m_on = audio_env.toggle_mute()
				_set_status("音频: " + ("已静音" if m_on else "已恢复"))
			KEY_MINUS:
				audio_env.set_master_volume(audio_env.master_volume - 0.1)
				_set_status("主音量: %d%%" % int(round(audio_env.master_volume * 100.0)))
			KEY_EQUAL:
				audio_env.set_master_volume(audio_env.master_volume + 0.1)
				_set_status("主音量: %d%%" % int(round(audio_env.master_volume * 100.0)))
			KEY_L:
				lighting.set_fixtures_enabled(not lighting.fixtures_enabled)
				_set_status("固定灯具: " + ("开" if lighting.fixtures_enabled else "关"))
			KEY_V:
				var nxt = "voxelgi" if lighting.gi_mode == "sdfgi" else "sdfgi"
				if nxt == "voxelgi":
					var bms = worlds.bake_all_voxel_gi()
					_set_status("切换 VoxelGI (局部体素烘焙 %.0f ms)" % bms)
				else:
					_set_status("切换 GI -> SDFGI")
				lighting.set_gi_mode(nxt)
			KEY_U:
				var tiers = ["high", "medium", "low"]
				var nt = tiers[(tiers.find(lighting.quality_tier) + 1) % tiers.size()]
				lighting.set_quality_tier(nt)
				_set_status("切换画质档位 -> " + nt)
			KEY_O:
				lighting.set_lock_exposure(not lighting.lock_exposure)
				_set_status("曝光模式: " + ("锁定 0 EV" if lighting.lock_exposure else "产品自动曝光"))
			KEY_F:
				var on = player.toggle_held_flashlight()
				_set_status("手持手电(共享契约): " + ("开" if on else "关"))
			KEY_K:
				worlds.wind_enabled = not worlds.wind_enabled
				_set_status("植物风动: " + ("开" if worlds.wind_enabled else "冻结"))
			KEY_F1:
				hud_hidden = not hud_hidden
				if hud_layer != null:
					hud_layer.visible = not hud_hidden
			KEY_F12:
				_action_take_screenshot()
			KEY_1, KEY_2, KEY_3, KEY_4:
				selected_type_idx = event.keycode - KEY_1
				if hud_type_opt: hud_type_opt.selected = selected_type_idx
				_set_status("已选物品: " + luminaires.get_label(luminaires.get_placeable_types()[selected_type_idx]))
			KEY_P: _action_place_luminaire()
			KEY_G: _action_move_luminaire()
			KEY_Q: _action_rotate_luminaire()
			KEY_T: _action_toggle_luminaire()
			KEY_X: _action_remove_luminaire()
			KEY_F5:
				var sr = save_session_state()
				_set_status("已保存完整存档（%d件物品+猫咪+天气/壁炉/门窗/音频）" % sr["luminaireCount"])
			KEY_F9:
				var lr = load_session_state()
				_set_status(("已恢复完整存档（%d件物品, 猫恢复:%s）" % [lr["luminaireCount"], str(lr.get("catRestored", false))]) if lr["loaded"] else "当前场景无独立存档")

func _action_place_luminaire() -> void:
	var aid = luminaires.get_placeable_types()[selected_type_idx]
	var ray = player.get_aim_ray()
	var vr = luminaires.validate_placement(get_world_3d().direct_space_state, ray["origin"], ray["dir"], aid)
	if not bool(vr.get("valid", false)):
		_set_status("拒绝摆放(%s): %s" % [luminaires.get_label(aid), str(vr.get("reason", "INVALID"))])
		return
	var rec = luminaires.spawn(aid, vr["at"], vr["yaw"], true, 1.0, "", str(vr["surfaceType"]))
	selected_lum_id = rec["id"]
	_refresh_hud_lists()
	_set_status("已摆放[%s] -> %s" % [str(vr["surfaceType"]), selected_lum_id])

func _action_move_luminaire() -> void:
	if selected_lum_id == "" or not luminaires.by_id.has(selected_lum_id): return
	var aid = luminaires.by_id[selected_lum_id]["assetId"]
	var ray = player.get_aim_ray()
	var vr = luminaires.validate_placement(get_world_3d().direct_space_state, ray["origin"], ray["dir"], aid, selected_lum_id)
	if not bool(vr.get("valid", false)):
		_set_status("移动失败(保留原位): " + str(vr.get("reason", "INVALID")))
		return
	luminaires.move_luminaire(selected_lum_id, vr["at"], vr["yaw"], str(vr["surfaceType"]))
	_set_status("已移至[%s]: %s" % [str(vr["surfaceType"]), selected_lum_id])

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

func _set_status(msg: String) -> void:
	if hud_status != null:
		hud_status.text = msg

func _refresh_hud_lists() -> void:
	if hud_active_opt == null: return
	hud_active_opt.clear()
	if luminaires.entries.is_empty():
		hud_active_opt.add_item("无已摆放物品")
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

	var cross = ColorRect.new()
	cross.color = Color(1, 1, 1, 0.72)
	cross.size = Vector2(4, 4)
	cross.set_anchors_preset(Control.PRESET_CENTER)
	hud_layer.add_child(cross)

	var top_panel = PanelContainer.new()
	top_panel.position = Vector2(10, 10)
	var top_vb = VBoxContainer.new()
	top_panel.add_child(top_vb)
	hud_perf = Label.new()
	hud_perf.text = "TE-G04 Godot 4.7 Forward+"
	top_vb.add_child(hud_perf)
	hud_status = Label.new()
	hud_status.text = "左键环视(ESC) | WASD | E交互(抚摸猫/门窗) | B轻抚猫 | H壁炉 | C落座 | R天气 | M静音 | F1隐HUD | F5存/F9读 | F12截图"
	top_vb.add_child(hud_status)
	hud_layer.add_child(top_panel)

	var panel = PanelContainer.new()
	panel.position = Vector2(920, 68)
	panel.custom_minimum_size = Vector2(346, 0)
	var vb = VBoxContainer.new()
	panel.add_child(vb)

	var row0 = HBoxContainer.new()
	hud_world_opt = OptionButton.new()
	var world_keys = ["cottage", "cafe", "grocery", "coexist"]
	for w in world_keys:
		hud_world_opt.add_item("场景: " + w)
	hud_world_opt.selected = max(0, world_keys.find(current_world))
	hud_world_opt.item_selected.connect(func(idx):
		load_world(world_keys[idx], true)
		_set_status("切换场景 -> " + world_keys[idx])
	)
	row0.add_child(hud_world_opt)
	var btn_w = Button.new(); btn_w.text = "天气(R)"; btn_w.pressed.connect(func():
		var order = ["day", "overcast", "night"]
		lighting.set_weather(order[(order.find(lighting.current_weather) + 1) % order.size()])
	)
	row0.add_child(btn_w)
	var btn_u = Button.new(); btn_u.text = "画质(U)"; btn_u.pressed.connect(func():
		var tiers = ["high", "medium", "low"]
		lighting.set_quality_tier(tiers[(tiers.find(lighting.quality_tier) + 1) % tiers.size()])
	)
	row0.add_child(btn_u)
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
	for spec in [["移至准星(G)", _action_move_luminaire], ["转45°(Q)", _action_rotate_luminaire], ["开关(T)", _action_toggle_luminaire], ["移除(X)", _action_remove_luminaire]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row3.add_child(b)
	vb.add_child(row3)

	var row4 = HBoxContainer.new()
	for spec in [["抚摸猫(B)", _action_pet_cat], ["壁炉(H)", func():
		if worlds.is_cottage_active:
			_set_status("壁炉: " + ("开" if worlds.toggle_hearth() else "关"))
	], ["门窗(E)", func(): _set_status(worlds.toggle_nearest_door_or_window(player.global_position))], ["静音(M)", func():
		_set_status("音频: " + ("静音" if audio_env.toggle_mute() else "恢复"))
	]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row4.add_child(b)
	vb.add_child(row4)

	var row5 = HBoxContainer.new()
	for spec in [["保存(F5)", func():
		var sr = save_session_state()
		_set_status("已保存完整存档 (%d件+猫)" % sr["luminaireCount"])
	], ["恢复(F9)", func():
		var lr = load_session_state()
		_set_status("已恢复完整存档" if lr["loaded"] else "无存档")
	], ["截图(F12)", _action_take_screenshot]]:
		var b = Button.new(); b.text = spec[0]; b.pressed.connect(spec[1]); row5.add_child(b)
	vb.add_child(row5)

	hud_layer.add_child(panel)
