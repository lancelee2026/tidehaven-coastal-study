extends SceneTree
## TE-G20 Independent QA Harness (Sol Medium)
## Modes:
##   --qa-mode slice-coast    : Isolated G20 coast_slice.tscn real-input multi-angle coast & profile inspection
##   --qa-mode prod-qa        : Opt-in --g20-coast full loop, off-angle coast views, 30s streaming perf, 2-trip soak, trade/journal/save
##   --qa-mode prod-relaunch  : Cross-process F9 reload verification of prod_loop_save.json under --g20-coast
##   --qa-mode prod-fault     : --g20-fail-east missing-tile safety stop and retreat verification

const BufferProbe := preload("../verify_g13_quality.gd").BufferProbe

var out_dir := "/tmp/g20-qa"
var qa_mode := "prod-qa"
var app: Node = null
var _frame_samples_ms: Array[float] = []
var _stream_events: Array = []
var _sampling_active := false
var _sample_start_us := 0
var _last_frame_us := 0
var _first_drawn := 0
var _last_drawn := 0
var _last_loads := -1
var _last_center := Vector2i(9999, 9999)
var _run_start_us := 0
# Feedback below unity accommodates viewport input scaling and asynchronous dispatch.
const AIM_GAIN := 0.25
const AIM_DEADBAND_RAD := 0.015
var _max_gen_us := 0
var _max_commit_us := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--out-dir")
	if idx >= 0 and idx + 1 < args.size():
		out_dir = args[idx + 1]
	var midx := args.find("--qa-mode")
	if midx >= 0 and midx + 1 < args.size():
		qa_mode = args[midx + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _tap(code: Key) -> void:
	_key(code, true)
	await physics_frame
	await physics_frame
	_key(code, false)
	await physics_frame

func _hold(code: Key, secs: float) -> void:
	_key(code, true)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(secs * 1000.0):
		await physics_frame
	_key(code, false)
	await physics_frame

func _mouse_rel(dx: float, dy: float) -> void:
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(dx, dy)
	Input.parse_input_event(ev)

func _aim_player_toward(player: Node3D, cam: Camera3D, target: Vector3, steps: int = 12) -> void:
	for _i in steps:
		var eye := cam.global_position
		var dir := (target - eye).normalized()
		var desired_yaw := atan2(-dir.x, -dir.z)
		var desired_pitch := asin(clampf(dir.y, -0.92, 0.92))
		var cur_pitch := float(player.head.rotation.x) if ("head" in player and player.head != null) else float(cam.rotation.x)
		var dyaw := wrapf(desired_yaw - player.rotation.y, -PI, PI)
		var dpitch := desired_pitch - cur_pitch
		var sens := 0.0022
		if absf(dyaw) < AIM_DEADBAND_RAD and absf(dpitch) < AIM_DEADBAND_RAD:
			break
		_mouse_rel(clampf(-dyaw * AIM_GAIN / sens, -80.0, 80.0), clampf(-dpitch * AIM_GAIN / sens, -60.0, 60.0))
		await process_frame
		await process_frame

func _move_toward_xz(player: Node3D, cam: Camera3D, target: Vector3, tol: float, max_secs: float, sprint: bool = true) -> bool:
	var t0 := Time.get_ticks_msec()
	if sprint:
		_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var reached := false
	while Time.get_ticks_msec() - t0 < int(max_secs * 1000.0):
		var p := player.global_position
		var d2 := Vector2(target.x - p.x, target.z - p.z)
		if d2.length() <= tol:
			reached = true
			break
		await _aim_player_toward(player, cam, Vector3(target.x, cam.global_position.y, target.z), 2)
		await physics_frame
	_key(KEY_W, false)
	if sprint:
		_key(KEY_SHIFT, false)
	await physics_frame
	return reached

func _move_in_3d(player: Node3D, cam: Camera3D, target: Vector3, tol: float, max_secs: float, sprint: bool = true) -> bool:
	var t0 := Time.get_ticks_msec()
	if sprint:
		_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var reached := false
	while Time.get_ticks_msec() - t0 < int(max_secs * 1000.0):
		var p := player.global_position
		if p.distance_to(target) <= tol:
			reached = true
			break
		await _aim_player_toward(player, cam, target, 2)
		var dy := target.y - p.y
		_key(KEY_SPACE, dy > 0.7)
		_key(KEY_CTRL, dy < -0.7)
		await physics_frame
	_key(KEY_W, false)
	_key(KEY_SPACE, false)
	_key(KEY_CTRL, false)
	if sprint:
		_key(KEY_SHIFT, false)
	await physics_frame
	return reached

func _snap(name: String) -> void:
	for _i in 3:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("G20_QA_SHOT " + name)

func _ray_check(world3d: World3D, stream: Node, wx: float, wz: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = world3d.direct_space_state
	var survey_y: float = stream.sample_world_height(wx, wz)
	var start_y := 2.0 if survey_y < 0.0 else 40.0
	var mask := 1 if survey_y < 0.0 else 3
	var q := PhysicsRayQueryParameters3D.create(Vector3(wx, start_y, wz), Vector3(wx, -60.0, wz), mask)
	q.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(q)
	var ray_y := -999.0 if hit.is_empty() else float(hit["position"].y)
	var col_name := ""
	if not hit.is_empty() and hit.has("collider") and hit["collider"] != null:
		var par: Node = hit["collider"].get_parent()
		col_name = par.name if par != null else str(hit["collider"].name)
	return {
		"wx": wx,
		"wz": wz,
		"hit": not hit.is_empty(),
		"collider": col_name,
		"rayY": snappedf(ray_y, 0.0001),
		"surveyY": snappedf(survey_y, 0.0001),
		"deltaM": snappedf(absf(ray_y - survey_y), 0.0001) if not hit.is_empty() else -1.0
	}

func _depart_cottage(player: CharacterBody3D, cam: Camera3D) -> bool:
	await _move_toward_xz(player, cam, Vector3(-6.49, 2.68, -1.15), 0.35, 8.0, false)
	if not app.worlds.is_front_door_open():
		await _aim_player_toward(player, cam, Vector3(-6.48, 3.68, -0.02), 10)
		await _tap(KEY_E)
		for _i in 6:
			await physics_frame
	await _move_toward_xz(player, cam, Vector3(-6.52, 2.68, 2.6), 0.35, 8.0, false)
	await _move_toward_xz(player, cam, Vector3(-6.61, 2.40, 4.05), 0.45, 8.0, false)
	await _move_toward_xz(player, cam, Vector3(-4.0, 1.80, 6.5), 0.65, 8.0, false)
	await _move_toward_xz(player, cam, Vector3(2.7, 0.40, 10.1), 0.65, 8.0, false)
	return player.global_position.x > 1.5

func _settle_stream(stream: Node, max_ms: int = 8000) -> void:
	var t0 := Time.get_ticks_msec()
	while (stream._job >= 0 or not stream.pending.is_empty()) and Time.get_ticks_msec() - t0 < max_ms:
		await process_frame
	for _i in 4:
		await physics_frame

func _percentile(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx := mini(sorted_arr.size() - 1, maxi(0, int(ceil(q * float(sorted_arr.size()))) - 1))
	return sorted_arr[idx]

func _write_json(fname: String, data: Dictionary) -> void:
	var f := FileAccess.open(out_dir.path_join(fname), FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t"))
	f.close()

func _run() -> void:
	_run_start_us = Time.get_ticks_usec()
	print("G20_QA_START mode=%s out=%s" % [qa_mode, out_dir])
	if qa_mode == "slice-coast":
		await _run_slice_coast()
	elif qa_mode == "prod-qa":
		await _run_prod_qa()
	elif qa_mode == "prod-relaunch":
		await _run_prod_relaunch()
	elif qa_mode == "prod-fault":
		await _run_prod_fault()
	else:
		push_error("Unknown qa_mode: " + qa_mode)
	quit()

# ============================================================================
# MODE 1: Isolated Coast Slice Multi-Angle Natural Quality Verification
# ============================================================================
func _run_slice_coast() -> void:
	change_scene_to_file("res://experiments/g20/coast_slice.tscn")
	await scene_changed
	app = current_scene
	var stream: Node = app.stream
	var player: CharacterBody3D = app.player
	var cam: Camera3D = app.camera
	await _settle_stream(stream, 10000)

	# 1. Start on land shore looking along beach, waterline & south rocks
	await _aim_player_toward(player, cam, Vector3(26.0, 0.2, 26.0), 16)
	await _snap("slice_01_land_shore_rocks")

	# 2. Walk north along off-preset shore path (toward northern headland & lighthouse ridge)
	await _move_toward_xz(player, cam, Vector3(14.0, 2.0, -18.0), 2.5, 10.0, true)
	await _aim_player_toward(player, cam, Vector3(36.0, 0.0, -32.0), 16)
	await _snap("slice_02_north_offangle_coast")

	# 3. Walk into water across cove waterline & swim out on surface looking back at entire shore
	await _move_toward_xz(player, cam, Vector3(34.0, 0.0, 10.0), 2.5, 12.0, true)
	await _hold(KEY_SPACE, 1.5)
	await _aim_player_toward(player, cam, Vector3(6.0, 2.0, 10.0), 16)
	await _snap("slice_03_surface_lookback_cove")

	# 4. Swim south-west along non-preset coast angle (G19 failed angle) on surface & dive
	await _move_toward_xz(player, cam, Vector3(38.0, 0.0, 48.0), 2.5, 10.0, true)
	await _hold(KEY_CTRL, 2.6)
	await _aim_player_toward(player, cam, Vector3(10.0, 0.5, 36.0), 16)
	await _snap("slice_04_sw_failed_angle_underwater")

	# 5. Deep canyon & outer transition lookback (checking triplanar stone & no sudden seam wall)
	await _move_in_3d(player, cam, Vector3(58.0, -14.0, 32.0), 3.0, 12.0, true)
	await _aim_player_toward(player, cam, Vector3(26.0, -4.0, 18.0), 16)
	await _snap("slice_05_deep_lookback_triplanar")

	# 6. Return to shore above water
	await _hold(KEY_SPACE, 5.0)
	await _move_toward_xz(player, cam, Vector3(4.0, 1.5, 10.0), 3.0, 14.0, true)

	var checks := [
		_ray_check(player.get_world_3d(), stream, 4.0, 10.0),
		_ray_check(player.get_world_3d(), stream, 14.0, -18.0),
		_ray_check(player.get_world_3d(), stream, 21.93, 10.0),
		_ray_check(player.get_world_3d(), stream, 34.0, 10.0),
		_ray_check(player.get_world_3d(), stream, 38.0, 48.0),
		_ray_check(player.get_world_3d(), stream, 58.0, 32.0),
	]
	var report := {
		"mode": "isolated_slice_qa",
		"scene": "res://experiments/g20/coast_slice.tscn",
		"checks": checks,
		"endPos": str(player.global_position),
		"returnedAboveWater": player.global_position.y > 0.034,
		"stream": {
			"loads": stream.loads,
			"releases": stream.releases,
			"active": stream.active.size(),
			"near": stream.ready_tiles.size(),
			"pending": stream.pending.size()
		}
	}
	_write_json("qa_slice.json", report)
	print("TE_G20_QA_SLICE_DONE " + JSON.stringify(report))

# ============================================================================
# MODE 2: Opt-In Production Candidate (--world town --g20-coast) Full QA
# ============================================================================
func _observe_prod() -> void:
	var stream: Node = app.worlds.reef_water.g20_stream
	var now := Time.get_ticks_usec()
	if stream != null:
		if stream.loads != _last_loads or stream.center != _last_center:
			_max_gen_us = maxi(_max_gen_us, int(stream.last_generate_us))
			_max_commit_us = maxi(_max_commit_us, int(stream.last_commit_us))
			_stream_events.append([
				now - _run_start_us,
				str(stream.center),
				stream.loads,
				stream.releases,
				stream.pending.size(),
				stream.last_generate_us,
				stream.last_commit_us
			])
			_last_loads = stream.loads
			_last_center = stream.center
	if _sampling_active:
		if now - _sample_start_us <= 30000000:
			_frame_samples_ms.append(float(now - _last_frame_us) / 1000.0)
			_last_drawn = Engine.get_frames_drawn()
		else:
			_sampling_active = false
	_last_frame_us = now

func _prod_snapshot(stream: Node, watched_id: Vector2i) -> Dictionary:
	return {
		"time_ms": int((Time.get_ticks_usec() - _run_start_us) / 1000),
		"pos": str(app.player.global_position),
		"center": str(stream.center),
		"active": stream.active.size(),
		"near": stream.ready_tiles.size(),
		"pending": stream.pending.size(),
		"loads": stream.loads,
		"releases": stream.releases,
		"unloaded_watched": not stream.active.has(watched_id),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_mem_mib": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"video_mem_mib": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.01)
	}

func _tile_fingerprint(stream: Node, id: Vector2i) -> Dictionary:
	if not stream.active.has(id):
		return {"present": false}
	var base: MeshInstance3D = stream.active[id]
	var bed_hash := hash(base.mesh.surface_get_arrays(0)) if base.mesh != null and base.mesh.get_surface_count() > 0 else 0
	var eco_items: Array = []
	var near_node := base.get_node_or_null("Near")
	if near_node != null:
		for ch in near_node.get_children():
			if ch is MultiMeshInstance3D:
				for k in ch.multimesh.instance_count:
					eco_items.append(ch.multimesh.get_instance_transform(k))
			elif ch is MeshInstance3D:
				eco_items.append(ch.transform)
	return {
		"present": true,
		"id": str(id),
		"instance_id": base.get_instance_id(),
		"bed_hash": bed_hash,
		"eco_count": eco_items.size(),
		"eco_hash": hash(eco_items)
	}

func _find_forage(forage_id: String) -> Dictionary:
	for rec in app.foraging.forage_nodes:
		if str(rec.get("id", "")) == forage_id:
			return rec
	return {}

func _run_prod_qa() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 12:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 4:
			await process_frame

	var rw: Node3D = app.worlds.reef_water
	var stream: Node = rw.g20_stream
	var player: CharacterBody3D = app.player
	var cam: Camera3D = player.camera
	player.set_mouse_capture(true)
	await _settle_stream(stream, 10000)

	# Measure actual render buffers (FSR2 0.77 + 1920x1080)
	var rp := BufferProbe.new()
	var comp := Compositor.new()
	comp.compositor_effects = [rp]
	cam.compositor = comp
	for _i in 3:
		await RenderingServer.frame_post_draw
	var render_info := {
		"buffers": rp.read(),
		"viewport": str(root.size),
		"scale": root.scaling_3d_scale,
		"scaling_mode": root.scaling_3d_mode,
		"sdfgi": app.lighting.env_res.sdfgi_enabled,
		"sun_shadow": app.lighting.sun_light.shadow_enabled,
		"renderer": RenderingServer.get_current_rendering_method(),
		"driver": RenderingServer.get_current_rendering_driver_name(),
		"adapter": RenderingServer.get_video_adapter_name(),
		"space_a": app.worlds.space_a_enabled if "space_a_enabled" in app.worlds else true
	}
	cam.compositor = null

	process_frame.connect(_observe_prod)

	# --- PART A: Continuous Real-Input Land -> Shore -> Off-Angle Coast Inspection ---
	# Real walk out of Cottage front door, down porch steps, across stepping stones to beach
	var departed := await _depart_cottage(player, cam)
	await _aim_player_toward(player, cam, Vector3(24.0, 0.2, 24.0), 14)
	await _snap("qa_01_prod_shore_waterline")

	# Enter water & swim north along non-preset coast toward Lighthouse / northern headland
	await _move_toward_xz(player, cam, Vector3(13.5, 0.0, 10.0), 1.2, 8.0, true)
	await _move_toward_xz(player, cam, Vector3(32.0, 0.0, 8.0), 2.5, 10.0, true)
	await _move_toward_xz(player, cam, Vector3(36.0, 0.0, -24.0), 3.0, 14.0, true)
	await _aim_player_toward(player, cam, Vector3(12.0, 3.5, -36.0), 16)
	await _snap("qa_02_prod_north_coast_offangle")

	# Swim back to shallow reef & dive to inspect seam + lookback toward town
	await _move_toward_xz(player, cam, Vector3(36.0, 0.0, 10.0), 2.5, 14.0, true)
	await _hold(KEY_CTRL, 2.0)
	await _aim_player_toward(player, cam, Vector3(14.0, 0.5, 10.0), 16)
	await _snap("qa_03_prod_shallow_seam_lookback")

	# Swim to SW failed-angle underwater & inspect natural slope
	await _move_in_3d(player, cam, Vector3(36.0, -3.5, 42.0), 2.5, 14.0, true)
	await _aim_player_toward(player, cam, Vector3(14.0, 0.2, 34.0), 16)
	await _snap("qa_04_prod_sw_underwater_lookback")

	# --- PART B: 30s Cross-Zone Sustained Streaming Benchmark (1920x1080 FSR2 0.77) ---
	# Surface at shallow reef center, record origin & watched tile (0, 8), then swim continuously east past old G18 bounds
	await _hold(KEY_SPACE, 2.2)
	await _move_toward_xz(player, cam, Vector3(40.0, 0.0, 10.0), 3.0, 14.0, true)
	await _settle_stream(stream, 5000)
	var watched_id := Vector2i(0, 8)
	var trip_checkpoints := {}
	var trip_fingerprints := []
	trip_checkpoints["origin_start"] = _prod_snapshot(stream, watched_id)
	trip_fingerprints.append(_tile_fingerprint(stream, watched_id))

	var loads_before_30s: int = stream.loads
	_frame_samples_ms.clear()
	_first_drawn = Engine.get_frames_drawn()
	_last_drawn = _first_drawn
	_sample_start_us = Time.get_ticks_usec()
	_last_frame_us = _sample_start_us
	_sampling_active = true

	# Continuous 30+s cross-zone streaming traversal at surface (3.55 m/s -> ~107 m in 30 s, crossing into X > 185 to unload (0,8))
	await _move_toward_xz(player, cam, Vector3(186.0, 0.0, 10.0), 4.0, 46.0, true)
	_sampling_active = false
	var loads_during_30s: int = stream.loads - loads_before_30s
	trip_checkpoints["trip1_far_east"] = _prod_snapshot(stream, watched_id)

	var sorted_ms := _frame_samples_ms.duplicate()
	sorted_ms.sort()
	var total_sec := 0.0
	for ms in _frame_samples_ms:
		total_sec += ms / 1000.0
	var perf_30s := {
		"samples": _frame_samples_ms.size(),
		"drawn_frames": _last_drawn - _first_drawn,
		"seconds": snappedf(total_sec, 0.003),
		"fps": snappedf(float(_frame_samples_ms.size()) / maxf(total_sec, 0.001), 0.02),
		"p95_ms": snappedf(_percentile(sorted_ms, 0.95), 0.003),
		"p99_ms": snappedf(_percentile(sorted_ms, 0.99), 0.003),
		"max_ms": snappedf(sorted_ms[sorted_ms.size() - 1] if not sorted_ms.is_empty() else 0.0, 0.003),
		"loads_during_30s": loads_during_30s,
		"max_gen_us": _max_gen_us,
		"max_commit_us": _max_commit_us,
		"gate_pass": (float(_frame_samples_ms.size()) / maxf(total_sec, 0.001) >= 45.0) and (_percentile(sorted_ms, 0.95) <= 33.3)
	}

	# Return to watched_id origin (Trip 1 Return)
	await _move_toward_xz(player, cam, Vector3(40.0, 0.0, 10.0), 3.0, 46.0, true)
	await _settle_stream(stream, 6000)
	trip_checkpoints["trip1_return"] = _prod_snapshot(stream, watched_id)
	trip_fingerprints.append(_tile_fingerprint(stream, watched_id))

	# --- PART C: Trip 2 Outbound -> Point Reyes Wreck Discovery, Historical Catch, No-Duplicate Check -> Trip 2 Return ---
	# Swim SE past X=186 so (0,8) unloads a 2nd time, then swim to Wreck (64, -22, 60)
	await _move_toward_xz(player, cam, Vector3(186.0, 0.0, 48.0), 4.0, 48.0, true)
	trip_checkpoints["trip2_far_east"] = _prod_snapshot(stream, watched_id)
	await _move_toward_xz(player, cam, Vector3(62.0, 0.0, 52.0), 3.0, 42.0, true)
	await _hold(KEY_CTRL, 0.8)
	await _move_in_3d(player, cam, Vector3(62.0, -21.5, 52.0), 2.5, 16.0, true)
	await _aim_player_toward(player, cam, Vector3(64.0, -24.3, 60.0), 16)
	for _i in 6:
		await physics_frame
	await _snap("qa_05_prod_wreck_and_bed")

	var wreck_discovered_before_catch: bool = app.residents.story.facts.has("arrive:coast_wreck_point_reyes")
	var journal_before_catch: Dictionary = app.dive_journal().duplicate(true)
	var hull_check := _ray_check(player.get_world_3d(), stream, 64.0, 60.0)

	# Harvest stable historical ID reef_coast_s2_0_wreck_conch
	var catch_id := "reef_coast_s2_0_wreck_conch"
	var rec := _find_forage(catch_id)
	var catch_ok := false
	if not rec.is_empty():
		var cpos: Vector3 = rec["pos"]
		await _move_in_3d(player, cam, cpos + Vector3(-0.6, 0.65, -0.45), 0.65, 12.0, false)
		await _aim_player_toward(player, cam, cpos + Vector3.UP * float(rec.get("aim_height", 0.2)), 12)
		await _tap(KEY_E)
		await _tap(KEY_E) # duplicate press must NOT double-award!
		catch_ok = true
	var conch_after_first: int = app.inventory.get_count("reef_conch")
	var journal_after_first: Dictionary = app.dive_journal().duplicate(true)
	var renewable_after_first: Dictionary = app.inventory.renewable.get(catch_id, {}).duplicate(true)

	# Return to origin center (40, 0, 10) for Trip 2 Return checkpoint
	await _hold(KEY_SPACE, 9.0)
	await _move_toward_xz(player, cam, Vector3(40.0, 0.0, 10.0), 3.0, 20.0, true)
	await _settle_stream(stream, 6000)
	trip_checkpoints["trip2_return"] = _prod_snapshot(stream, watched_id)
	trip_fingerprints.append(_tile_fingerprint(stream, watched_id))

	# --- PART E: Return Ashore, Check Regeneration Readiness, Trade & Rollback, Journal UI, Save F5 ---
	await _move_toward_xz(player, cam, Vector3(3.0, 0.5, 10.1), 1.2, 16.0, false)
	for _i in 30:
		await physics_frame
	var ashore_land: bool = (player.water_mode == player.WaterMode.LAND)
	var renewable_at_shore: Dictionary = app.inventory.renewable.get(catch_id, {}).duplicate(true)

	# Also harvest 1 shore conch/item if needed, or test stoneware cup offer (requires 1 reef_conch or check recipe)
	# Test failed trade rollback first, then real trade
	var failed_trade: Dictionary = app.inventory.try_trade_offer("offer_stoneware_cup", true)
	var conch_after_failed_trade: int = app.inventory.get_count("reef_conch")
	var valid_trade: Dictionary = app.inventory.try_trade_offer("offer_stoneware_cup")
	var conch_after_valid_trade: int = app.inventory.get_count("reef_conch")
	var stoneware_count: int = app.inventory.get_count("stoneware_cup")

	# Open & close Dive Journal via real keys
	await _tap(KEY_J)
	for _i in 4:
		await process_frame
	var journal_opened: bool = is_instance_valid(app.life_ui.journal_panel) and app.life_ui.journal_panel.visible
	await _tap(KEY_ESCAPE)
	for _i in 4:
		await process_frame
	var journal_closed: bool = not app.life_ui.any_panel_open()

	# Save to isolated slot via F5
	await _tap(KEY_F5)
	for _i in 6:
		await process_frame

	# Walk back indoors into Cottage (返岸 -> 回屋) to verify return-home collision & visibility transition
	await _move_toward_xz(player, cam, Vector3(-4.0, 1.80, 6.5), 0.75, 10.0, false)
	await _move_toward_xz(player, cam, Vector3(-6.61, 2.40, 4.05), 0.55, 8.0, false)
	await _move_toward_xz(player, cam, Vector3(-6.52, 2.68, 2.6), 0.45, 8.0, false)
	await _move_toward_xz(player, cam, Vector3(-6.49, 2.68, -1.15), 0.45, 8.0, false)
	var returned_indoors_cottage: bool = (app.worlds.town.building_at(player.global_position) == "cottage")
	var stream_back_home := {
		"above_water_far": stream._above_water_far,
		"dry_inland": stream._dry_inland,
		"visible_tiles": stream.visible_tiles_count,
		"active_tiles": stream.active.size(),
		"coastal_tiles": stream.coastal_tiles_count,
		"open_sea_tiles": stream.open_sea_tiles_count
	}

	process_frame.disconnect(_observe_prod)

	var ray_checks := [
		_ray_check(player.get_world_3d(), stream, 21.93, 10.0),
		_ray_check(player.get_world_3d(), stream, 36.0, -24.0),
		_ray_check(player.get_world_3d(), stream, 36.0, 42.0),
		hull_check,
		_ray_check(player.get_world_3d(), stream, 210.0, 10.0)
	]

	var report := {
		"mode": "production_opt_in_qa",
		"g20CoastMode": rw.g20_coast_mode,
		"sessionPath": app.session_path,
		"render": render_info,
		"perf_30s_cross_zone": perf_30s,
		"ray_checks": ray_checks,
		"gameplay_contracts": {
			"wreck_discovered": wreck_discovered_before_catch,
			"catch_id": catch_id,
			"catch_attempted": catch_ok,
			"conch_after_first_double_e": conch_after_first,
			"no_duplicate_on_double_e": conch_after_first == 1,
			"renewable_after_first": renewable_after_first,
			"ashore_land": ashore_land,
			"renewable_at_shore": renewable_at_shore,
			"failed_trade": failed_trade,
			"conch_after_failed_trade": conch_after_failed_trade,
			"valid_trade": valid_trade,
			"conch_after_valid_trade": conch_after_valid_trade,
			"stoneware_cup_count": stoneware_count,
			"journal_opened": journal_opened,
			"journal_closed": journal_closed,
			"journal_before_catch": journal_before_catch,
			"journal_after_first": journal_after_first,
			"journal_after_trade": app.dive_journal().duplicate(true),
			"save_written": FileAccess.file_exists(app.session_path),
			"returned_indoors_cottage": returned_indoors_cottage,
			"stream_back_home": stream_back_home
		},
		"round_trip_soak": {
			"watched_tile": str(watched_id),
			"checkpoints": trip_checkpoints,
			"fingerprints": trip_fingerprints,
			"origin_bed_hash_identical": trip_fingerprints.size() == 3 and trip_fingerprints[0].get("bed_hash", -1) == trip_fingerprints[1].get("bed_hash", -2) and trip_fingerprints[1].get("bed_hash", -2) == trip_fingerprints[2].get("bed_hash", -3),
			"origin_eco_hash_identical": trip_fingerprints.size() == 3 and trip_fingerprints[0].get("eco_hash", -1) == trip_fingerprints[1].get("eco_hash", -2) and trip_fingerprints[1].get("eco_hash", -2) == trip_fingerprints[2].get("eco_hash", -3),
			"unloaded_both_trips": bool(trip_checkpoints["trip1_far_east"]["unloaded_watched"]) and bool(trip_checkpoints["trip2_far_east"]["unloaded_watched"])
		},
		"stream_events_count": _stream_events.size()
	}
	_write_json("qa_prod.json", report)
	print("TE_G20_QA_PROD_DONE " + JSON.stringify({"perf": perf_30s, "wreck": wreck_discovered_before_catch, "conch1": conch_after_first, "trade_ok": valid_trade.get("ok", false), "ashore": ashore_land, "unloaded_both": report["round_trip_soak"]["unloaded_both_trips"], "bed_identical": report["round_trip_soak"]["origin_bed_hash_identical"]}))

# ============================================================================
# MODE 3: Cross-Process Reload Verification under --g20-coast
# ============================================================================
func _run_prod_relaunch() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 12:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 4:
			await process_frame
	var rw: Node3D = app.worlds.reef_water
	await _settle_stream(rw.g20_stream, 8000)

	# Trigger F9 reload from the isolated save slot written by prod-qa
	await _tap(KEY_F9)
	for _i in 10:
		await process_frame

	var catch_id := "reef_coast_s2_0_wreck_conch"
	var fact_present: bool = app.residents.story.facts.has("arrive:coast_wreck_point_reyes")
	var j: Dictionary = app.dive_journal().duplicate(true)
	var report := {
		"mode": "production_opt_in_relaunch_qa",
		"pid": OS.get_process_id(),
		"g20CoastMode": rw.g20_coast_mode,
		"sessionPath": app.session_path,
		"wreckFactRestored": fact_present,
		"conchCountRestored": app.inventory.get_count("reef_conch"),
		"stonewareCupRestored": app.inventory.get_count("stoneware_cup"),
		"renewableRestored": app.inventory.renewable.get(catch_id, {}).duplicate(true),
		"journalRestored": j,
		"playerPosRestored": str(app.player.global_position),
		"catAlive": is_instance_valid(app.cat_companion),
		"residentsCount": app.residents.actors.size()
	}
	_write_json("qa_relaunch.json", report)
	print("TE_G20_QA_RELAUNCH_DONE " + JSON.stringify(report))

# ============================================================================
# MODE 4: Fault Injection (--g20-fail-east) Safe Stop & Retreat
# ============================================================================
func _run_prod_fault() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 12:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 4:
			await process_frame
	var rw: Node3D = app.worlds.reef_water
	var stream: Node = rw.g20_stream
	var player: CharacterBody3D = app.player
	var cam: Camera3D = player.camera
	player.set_mouse_capture(true)
	await _settle_stream(stream, 8000)

	# Exit cottage & enter water, then swim east toward failed tile at W=(96, -5, 10) -> tile covers W.x in [79, 111]
	await _depart_cottage(player, cam)
	await _move_toward_xz(player, cam, Vector3(13.5, 0.0, 10.0), 1.2, 8.0, true)
	await _move_toward_xz(player, cam, Vector3(64.0, 0.0, 10.0), 2.5, 20.0, true)
	var before_fail_x := player.global_position.x
	# Try pushing into the failed east tile (96, 10) for 6 seconds
	await _move_toward_xz(player, cam, Vector3(100.0, 0.0, 10.0), 2.0, 6.0, true)
	var stopped_pos := player.global_position
	var blocked_before_failed_tile := stopped_pos.x < 81.0

	# Retreat cleanly westward back to ready seabed (W.x = 58)
	await _move_toward_xz(player, cam, Vector3(58.0, 0.0, 10.0), 3.0, 8.0, true)
	var retreat_pos := player.global_position
	var bed_hit := _ray_check(player.get_world_3d(), stream, retreat_pos.x, retreat_pos.z)

	var report := {
		"mode": "production_opt_in_fault_qa",
		"failedTiles": stream.failed.keys().map(func(k): return str(k)),
		"beforeFailX": snappedf(before_fail_x, 0.01),
		"stoppedPos": str(stopped_pos),
		"blockedBeforeFailedTile": blocked_before_failed_tile,
		"retreatPos": str(retreat_pos),
		"retreatedCleanly": retreat_pos.x < 63.0 and bed_hit["hit"] and bed_hit["deltaM"] < 0.05,
		"retreatBedCheck": bed_hit
	}
	_write_json("qa_fault.json", report)
	print("TE_G20_QA_FAULT_DONE " + JSON.stringify(report))
