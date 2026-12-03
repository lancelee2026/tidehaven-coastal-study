extends SceneTree

var host
var result: Dictionary = {}
var target := "/tmp/tidehaven-g07-water-safety.json"

func _initialize() -> void:
	call_deferred("run")

func count_mem() -> Dictionary:
	return {"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"objects":Performance.get_monitor(Performance.OBJECT_COUNT),
		"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
		"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var output_index := args.find("--output")
	var soak_index := args.find("--soak-seconds")
	var soak_target := float(args[soak_index+1]) if soak_index >= 0 and soak_index+1 < args.size() else 0.0
	if output_index >= 0 and output_index+1 < args.size():
		target = args[output_index+1]
	host = load("res://scenes/main.tscn").instantiate()
	root.add_child(host)
	for i in range(8):
		await physics_frame
	var runner = load("res://scripts/g07_validation.gd").new()
	host.add_child(runner)
	runner.host = host
	runner.district = target.get_base_dir()
	var inv = host.inventory
	var world = host.worlds
	var player = host.player
	var day: String = host.lighting.current_weather
	result["renderer"] = RenderingServer.get_current_rendering_method()
	result["adapter"] = RenderingServer.get_video_adapter_name()
	result["build"] = host.G07_BUILD
	result["checks"] = {}
	var checks: Dictionary = result["checks"]
	# Isolated API-level checks. No production save slot is written.
	var snap: Dictionary = inv.snapshot_state()
	var id := "reef_canyon_conch_01"
	var ts := Time.get_unix_time_from_system()
	var n: int = int(inv.get_def("reef_conch")["stackMax"])
	inv.add_item("reef_conch",n)
	var full: Dictionary = inv.record_forage_pickup(id,"reef_conch",ts,true)
	checks["full_stack_no_loss"] = not full.get("ok",false) and not inv.collected_forage.has(id) and inv.get_count("reef_conch")==n
	inv.restore_snapshot(snap)
	var got: Dictionary = inv.record_forage_pickup(id,"reef_conch",ts,true)
	var twice: Dictionary = inv.record_forage_pickup(id,"reef_conch",ts+86400,true)
	checks["no_duplicate_or_ttl"] = got.get("ok",false) and not twice.get("ok",false) and inv.get_count("reef_conch")==1
	var invalid: Dictionary = inv.record_forage_pickup("reef_canyon_invalid","unknown-no-item",ts,true)
	checks["invalid_input_no_state"] = not invalid.get("ok",false) and not inv.collected_forage.has("reef_canyon_invalid")
	inv.restore_snapshot(snap)
	# Physics acquisition through the same player-facing query. An isolated wall
	# temporarily intercepts the ray and is released before the real route.
	var found: Dictionary = {}
	for item in host.foraging.forage_nodes:
		if item["id"] == id:
			found = item
			break
	if not found.is_empty():
		var spot: Vector3 = found["pos"] + Vector3(0,0.12,0)
		var eye := spot + Vector3(-1.10,0.52,0.05)
		var direction := eye.direction_to(spot)
		var space: PhysicsDirectSpaceState3D = host.get_world_3d().direct_space_state
		checks["capture_clear"] = host.foraging.find_forage_target(eye,direction,2.6,space,true).get("id") == id
		checks["capture_back_rejected"] = host.foraging.find_forage_target(eye,-direction,2.6,space,true).is_empty()
		checks["capture_out_of_water_rejected"] = host.foraging.find_forage_target(eye,direction,2.6,space,false).is_empty()
		checks["capture_distance_rejected"] = host.foraging.find_forage_target(eye,direction,0.35,space,true).is_empty()
		var wall := StaticBody3D.new()
		wall.position = (eye+spot)*0.5
		wall.collision_layer = 1
		wall.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.15,1.2,1.2)
		shape.shape = box
		wall.add_child(shape)
		host.add_child(wall)
		for i in range(3):
			await physics_frame
		checks["capture_wall_rejected"] = host.foraging.find_forage_target(eye,direction,2.6,space,true).is_empty()
		wall.queue_free()
	else:
		checks["capture_clear"] = false
	var original_pose: Dictionary = player.get_pose_dict()
	# Invalid underwater save comes back to a legal coast point. A valid column resumes at the surface.
	var payload: Dictionary = original_pose.duplicate()
	payload["pos"]=[41,-5,10]
	player.apply_pose_dict(payload,Vector3(-5.03,2.68,-.92))
	checks["valid_water_restore"] = player.water_mode==player.WaterMode.SURFACE_SWIM and player.global_position.x==41.0
	payload["pos"]=[1000,-120,10]
	player.apply_pose_dict(payload,Vector3(-5.03,2.68,-.92))
	checks["bad_water_returns_shore"] = player.water_mode==player.WaterMode.LAND and player.global_position.distance_to(Vector3(3.2,.2,10.4))<1.0
	player.apply_pose_dict(original_pose,Vector3(-5.03,2.68,-.92))
	await runner._await_scene()
	var depart: bool = await runner._depart()
	checks["input_departure"] = depart
	checks["rain_stops_at_waterline"] = is_equal_approx(
		world.rain_drops_mat.get_shader_parameter("min_precipitation_y"), world.reef_water.waterline()
	)
	var rows: Array = []
	var t_start := Time.get_ticks_usec()
	if depart:
		await runner._walk(Vector3(2.7,0,10.1),.48)
		for row in range(10):
			var mark := Time.get_ticks_usec()
			if row==2:
				Engine.max_fps=20
			if row==4:
				Engine.max_fps=0
			var outer_x := 38.0 if row in [2,6] else 18.0
			await runner._walk(Vector3(outer_x,0,10.1),.45,17.0)
			var entered: bool = player.water_mode==player.WaterMode.SURFACE_SWIM
			await runner._hold_key_sec(KEY_CTRL,.42)
			var dove: bool = player.water_mode==player.WaterMode.SUBMERGED
			if row in [2,6]:
				await runner._aim_player_via_mouse_motion(Vector3(24,-2.6,9.9),5)
				await runner._shot("water-" + str(host.lighting.current_weather) + "-submerged")
				if row==6:
					await runner._tap_key(KEY_F)
					await runner._aim_player_via_mouse_motion(Vector3(40.0,-3.0,9.2),5)
					await runner._shot("water-night-flashlight")
					await runner._tap_key(KEY_F)
			if row==3:
				await runner._tap_key(KEY_ESCAPE)
				var paused: Vector3 = player.global_position
				await create_timer(.8).timeout
				checks["pause_underwater_input"] = player.global_position.distance_to(paused)<0.02
				var reef_audio: AudioStreamPlayer = host.audio_env.reef_ambience
				var audio_paused := reef_audio != null and reef_audio.stream_paused
				# The external SceneTree input test leaves selection to the menu.
				# Exercise the same handler here without entering a native popup,
				# which can terminate the externally hosted test on macOS.
				var quality_option: OptionButton = host.life_ui.settings_quality_opt
				quality_option.item_selected.emit(2)
				var quality_changed: bool = host.lighting.quality_tier == "low"
				quality_option.item_selected.emit(1)
				checks["underwater_quality_handler_roundtrip"] = quality_changed and host.lighting.quality_tier=="medium"
				if host.life_ui.is_pause_menu_open():
					await runner._tap_key(KEY_ESCAPE)
				await runner._await_scene()
				checks["pause_underwater_audio"] = audio_paused and not reef_audio.stream_paused
			await runner._hold_key_sec(KEY_SPACE,1.1)
			var surfaced: bool = player.water_mode==player.WaterMode.SURFACE_SWIM
			if row==6:
				await runner._shot("water-night-surface")
			await runner._walk(Vector3(3.3,0,10.1),.48,17.0)
			var ashore: bool = player.water_mode==player.WaterMode.LAND
			rows.append({"cycle":row+1,"entered":entered,"dove":dove,"surfaced":surfaced,"ashore":ashore,
				"duration_ms":float(Time.get_ticks_usec()-mark)/1000.0,"memory":count_mem()})
			print("G07_SAFETY ",rows.back())
			if row in [1,5,8]:
				await runner._tap_key(KEY_R)
	Engine.max_fps=0
	checks["water_loops"] = rows.size()==10 and rows.all(func(item): return item["entered"] and item["dove"] and item["surfaced"] and item["ashore"])
	if depart:
		await runner._walk(Vector3(18.0,0.0,10.1),0.5)
		await runner._walk(Vector3(18.0,0.0,30.9),0.45,12.0)
		var before_current: Vector3 = player.global_position
		await runner._aim_player_via_mouse_motion(Vector3(18.0,player.camera.global_position.y,48.0),6)
		await runner._hold_key_sec(KEY_W,3.0)
		var in_current: Vector3 = player.global_position
		checks["lateral_current_on_shallow_side"] = (before_current.z > 29.0 and in_current.z < 33.05
			and world.reef_water.contains(in_current) and player.water_mode==player.WaterMode.SURFACE_SWIM)
		await runner._walk(Vector3(18.0,0.0,10.1),0.7,12.0)
		await runner._walk(Vector3(3.3,0.0,10.1),0.48,12.0)
		checks["lateral_boundary_returned_to_land"] = player.water_mode==player.WaterMode.LAND
		result["lateral_current_positions"] = [[before_current.x,before_current.y,before_current.z],
			[in_current.x,in_current.y,in_current.z]]
	var legacy_index := args.find("--legacy")
	if legacy_index >= 0 and legacy_index+1 < args.size():
		var old_path := args[legacy_index+1]
		var digest := FileAccess.get_sha256(old_path)
		var migration: Dictionary = host.load_session_state(old_path)
		checks["g06_save_read_without_rewrite"] = migration.get("loaded",false) and FileAccess.get_sha256(old_path)==digest
	var reload_rows: Array = []
	for i in range(10):
		var transit := Time.get_ticks_usec()
		host.travel_to_world("grocery")
		for n_frame in range(12):
			await process_frame
		var grocery_mem := count_mem()
		host.travel_to_world("cottage")
		for n_frame in range(12):
			await process_frame
		reload_rows.append({"cycle":i+1,"elapsed_ms":(Time.get_ticks_usec()-transit)/1000.0,
			"grocery":grocery_mem,"cottage":count_mem()})
		print("G07_RELOAD_CYCLE ",reload_rows.back())
	result["world_reload_cycles"] = reload_rows
	var soak_rows: Array[Dictionary] = []
	while float(Time.get_ticks_usec()-t_start)/1000000.0 < soak_target:
		if host.current_world != "cottage":
			host.travel_to_world("cottage")
		var entered := false
		var submerged := false
		var surfaced := false
		var ashore := false
		if await runner._depart():
			entered = await runner._enter_water()
			if entered:
				await runner._walk(Vector3(27,0,10),0.9,8.0)
				await runner._hold_key_sec(KEY_CTRL,.62)
				submerged = player.water_mode == player.WaterMode.SUBMERGED
				await runner._hold_key_sec(KEY_SPACE,1.35)
				surfaced = player.water_mode == player.WaterMode.SURFACE_SWIM
				await runner._walk(Vector3(3.3,0,10),.48,12.0)
				ashore = player.water_mode == player.WaterMode.LAND
		if host.current_world=="cottage":
			host.travel_to_world("grocery")
			await runner._wait_frames(12)
			host.travel_to_world("cottage")
			await runner._wait_frames(24)
		soak_rows.append({
			"elapsed_sec": (Time.get_ticks_usec() - t_start) / 1000000.0,
			"entered": entered, "submerged": submerged, "surfaced": surfaced, "ashore": ashore,
			"memory": count_mem(),
		})
		print("G07_SOAK ", soak_rows.back())
	result["soak_requested_seconds"] = soak_target
	result["extra_soak_routes"] = soak_rows
	result["initial_weather"] = day
	result["elapsed_sec"] = (Time.get_ticks_usec()-t_start)/1000000.0
	result["cycles"] = rows
	result["mode"] = "Editor runtime safety, normal input after isolated independent save/transaction cases"
	var f := FileAccess.open(target,FileAccess.WRITE)
	f.store_string(JSON.stringify(result,"  "))
	f.close()
	quit()
