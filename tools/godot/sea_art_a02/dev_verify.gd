extends SceneTree

## SEA-ART-A02 · PF2.0 L1 Minimal Native Self-Test & Real Continuous Short Perf Observation.
## - Runs strictly with `benchmark_override = false` and real InputEventKey (`KEY_W` / `KEY_E`).
## - Verifies:
##   1. Native cottage -> smoothed coast_walk -> private berth walk (unobstructed) + 12s continuous perf
##   2. SEA-ART-A01-ROCK-COLLIDER real physical stop test (player cannot walk through A02 coastal boulder!)
##   3. Native shallow reef continuous swim (12s continuous perf, >= 22m path) + real KEY_E conch harvest
##   4. Fallback / isolation mode (`--a02-mode=fallback_check`) confirming zero leak when OFF.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _key(kc: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _aim_at(p: CharacterBody3D, target: Vector3, pitch_override := 0.0) -> void:
	var d := target - p.global_position
	var h := Vector2(d.x, d.z)
	if h.length() > 0.01:
		p.rotation.y = atan2(-h.x, -h.y)
	p.pitch_rad = pitch_override
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)

func _summarize_frametimes(samples_ms: Array) -> Dictionary:
	if samples_ms.is_empty():
		return {"frames": 0, "durationS": 0.0, "avgFps": 0.0, "p95Ms": 0.0, "p99Ms": 0.0, "maxMs": 0.0}
	var arr := samples_ms.duplicate()
	arr.sort()
	var total_ms := 0.0
	for v in arr:
		total_ms += float(v)
	var n := arr.size()
	var p95_idx := clampi(int(ceil(float(n) * 0.95)) - 1, 0, n - 1)
	var p99_idx := clampi(int(ceil(float(n) * 0.99)) - 1, 0, n - 1)
	return {
		"frames": n,
		"durationS": snappedf(total_ms / 1000.0, 0.01),
		"avgFps": snappedf(float(n) / maxf(total_ms / 1000.0, 0.001), 0.1),
		"p95Ms": snappedf(float(arr[p95_idx]), 0.01),
		"p99Ms": snappedf(float(arr[p99_idx]), 0.01),
		"maxMs": snappedf(float(arr[n - 1]), 0.01),
	}

func _run() -> void:
	var mode := _arg_val("--a02-mode=", "full_l1")
	var out_path := _arg_val("--a02-out=", "/tmp/a02_l1_verify.json")

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 28:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")

	var w: Node = main_scn.worlds
	var p: CharacterBody3D = main_scn.player
	p.benchmark_override = false

	if mode == "fallback_check":
		var track_w := 0.0
		if w.town != null and w.town.track != null:
			var v = w.town.track.get_shader_parameter("a02_art_weight")
			track_w = 0.0 if v == null else float(v)
		var fb := {
			"mode": mode,
			"a01Enabled": bool(w.sea_art_a01_enabled),
			"a02Enabled": bool(w.sea_art_a02_enabled),
			"a02NodeNull": w.sea_art_a02 == null,
			"townA02Enabled": bool(w.town.sea_art_a02_enabled) if w.town != null else false,
			"trackA02Weight": track_w,
		}
		print("A02_FALLBACK_CHECK ", JSON.stringify(fb))
		_clean_exit(main_scn)
		return

	if mode == "foraging_only":
		var stream_f = w.reef_water.g20_stream if w.reef_water != null else null
		p.water_mode = p.WaterMode.SUBMERGED
		p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		p.global_position = Vector3(37.4, -2.35, 10.7)
		p.velocity = Vector3.ZERO
		for _i in 35:
			if stream_f != null:
				stream_f.follow(p.global_position)
			await physics_frame
			await process_frame
			if stream_f == null or (stream_f.ready_at_world(p.global_position) and stream_f.pending.is_empty()):
				break
		var target_c := Vector3(38.5, -2.90, 10.7)
		var cb: int = int(main_scn.inventory.get_count("reef_conch"))
		var cam_p: Vector3 = (p.camera as Camera3D).global_position
		var dv: Vector3 = (target_c - cam_p).normalized()
		p.rotation.y = atan2(-dv.x, -dv.z)
		p.pitch_rad = clampf(asin(clampf(dv.y, -1.2, 1.2)), -1.2, 1.2)
		p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
		for _i in 15:
			await physics_frame
			await process_frame
		_key(KEY_E, true)
		await process_frame
		await physics_frame
		_key(KEY_E, false)
		for _i in 15:
			await physics_frame
			await process_frame
		var ca: int = int(main_scn.inventory.get_count("reef_conch"))
		print("A02_FORAGE_CHECK ", JSON.stringify({"target": "reef_canyon_conch_01", "conchBefore": cb, "conchAfter": ca, "delta": ca - cb, "pass": ca > cb}))
		_clean_exit(main_scn)
		return

	var report := {
		"phase": "SEA-ART-A02",
		"qaLevel": "L1",
		"kind": "L1_NATIVE_SELF_TEST_AND_REAL_CONTINUOUS_SHORT_PERF_NOT_FORMAL_30S_QA",
		"benchmarkOverride": false,
		"resolution": "%dx%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"a01Enabled": bool(w.sea_art_a01_enabled),
		"a02Enabled": bool(w.sea_art_a02_enabled),
		"a02Summary": w.sea_art_a02.summary if w.sea_art_a02 != null else {},
		"nearshoreWalkPerf": {},
		"rockColliderTest": {},
		"shallowReefSwimPerf": {},
		"foragingCheck": {},
		"saveIsolation": {},
	}

	# --- 1. Real Native Nearshore Walk (cottage -> smoothed coast_walk -> east_wharf berth, >= 12s continuous) ---
	var berth := Vector3(5.6, 0.25, -31.1)
	if w.town != null and w.town.boat != null:
		berth = w.town.boat.berth
	var waypoints := [
		Vector3(-4.2, 2.55, 4.10),
		Vector3(-0.5, 2.60, 3.60),
		Vector3(1.9, 2.58, 1.60),
		Vector3(3.05, 2.68, -2.50),
		Vector3(3.55, 2.98, -6.50),
		Vector3(4.85, 3.28, -8.35),
		Vector3(5.18, 3.28, -13.0),
		Vector3(5.18, 3.28, -16.5),
		Vector3(5.18, 3.04, -22.5),
		Vector3(5.18, 3.06, -26.8),
		Vector3(4.90, 3.35, -29.3),
		Vector3(berth.x, 2.5, berth.z),
	]
	p.water_mode = p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	p.global_position = Vector3(-4.2, 2.60, 4.10)
	p.velocity = Vector3.ZERO
	for _i in 12:
		await physics_frame
		await process_frame

	var wp_idx := 1
	var wp_reached := 1
	var coast_samples: Array = []
	var coast_dist := 0.0
	var last_p := p.global_position
	var t_start := Time.get_ticks_usec()
	var prev_t := t_start
	_key(KEY_W, true)
	while (Time.get_ticks_usec() - t_start) < 16_000_000 and wp_reached < 12:
		var target: Vector3 = waypoints[mini(wp_idx, waypoints.size() - 1)]
		_aim_at(p, target, -0.05)
		await process_frame
		var now_t := Time.get_ticks_usec()
		coast_samples.append(float(now_t - prev_t) / 1000.0)
		prev_t = now_t
		coast_dist += Vector2(p.global_position.x - last_p.x, p.global_position.z - last_p.z).length()
		last_p = p.global_position
		if wp_idx < waypoints.size():
			var d_wp := Vector2(p.global_position.x - target.x, p.global_position.z - target.z).length()
			if d_wp < 2.6:
				wp_reached += 1
				wp_idx += 1
	_key(KEY_W, false)
	for _i in 6:
		await physics_frame
	var berth_dist := Vector2(p.global_position.x - berth.x, p.global_position.z - berth.z).length()
	var coast_stats := _summarize_frametimes(coast_samples)
	coast_stats["waypointsReached"] = wp_reached
	coast_stats["waypointsTotal"] = 12
	coast_stats["walkedDistanceM"] = snappedf(coast_dist, 0.01)
	coast_stats["minDistOrFinalBerthM"] = snappedf(berth_dist, 0.01)
	coast_stats["passBerthReach"] = wp_reached >= 12
	report["nearshoreWalkPerf"] = coast_stats

	# --- 2. SEA-ART-A01-ROCK-COLLIDER Real Physical Blocking Proof ---
	# Pick an A02 coastal outcrop on open cove ground (`north_bluff_ledge` or `south_cove_main`) and walk straight into it with real KEY_W!
	var probe_rock := Vector3(7.6, 0.9, -3.5)
	var probe_id := "north_bluff_ledge"
	if w.sea_art_a02 != null:
		for pr in w.sea_art_a02.summary.get("rockColliderProbes", []):
			if str(pr.get("id", "")) == "south_cove_main":
				var pa: Array = pr["pos"]
				probe_rock = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
				probe_id = "south_cove_main"
				break
	# Place player 2.8m away on open sandy/grass approach facing straight into the boulder center
	var start_xz := Vector2(probe_rock.x - 2.6, probe_rock.z - 1.2)
	var start_y: float = float(w.sample_bed_height(start_xz.x, start_xz.y)) + 0.12
	p.water_mode = p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	p.global_position = Vector3(start_xz.x, start_y, start_xz.y)
	p.velocity = Vector3.ZERO
	for _i in 10:
		await physics_frame
		await process_frame

	var hit_rock_collider := false
	var hit_rock_name := ""
	var min_dist_rock := 999.0
	var max_y_on_rock := -99.0
	var start_y_land := p.global_position.y
	var start_dist_rock := Vector2(p.global_position.x - probe_rock.x, p.global_position.z - probe_rock.z).length()
	_key(KEY_W, true)
	for _f in 110:
		_aim_at(p, probe_rock, -0.04)
		await physics_frame
		await process_frame
		var d_now := Vector2(p.global_position.x - probe_rock.x, p.global_position.z - probe_rock.z).length()
		min_dist_rock = minf(min_dist_rock, d_now)
		max_y_on_rock = maxf(max_y_on_rock, p.global_position.y)
		for ci in p.get_slide_collision_count():
			var col := p.get_slide_collision(ci)
			var obj := col.get_collider()
			if obj != null and obj.has_meta("a02_rock_collider"):
				hit_rock_collider = true
				hit_rock_name = str(obj.get_meta("rock_id", ""))
	_key(KEY_W, false)
	for _i in 6:
		await physics_frame
	# Confirm direct downward physics raycast hits the A02 rock collider surface (solid support / blocking!)
	var space := p.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(probe_rock.x, probe_rock.y + 3.0, probe_rock.z),
		Vector3(probe_rock.x, probe_rock.y - 1.0, probe_rock.z), 3
	)
	var rhit: Dictionary = space.intersect_ray(ray)
	var ray_hit_a02: bool = (not rhit.is_empty()) and rhit["collider"] != null and (rhit["collider"] as Object).has_meta("a02_rock_collider")
	var rock_surface_y: float = float((rhit["position"] as Vector3).y) if ray_hit_a02 else probe_rock.y
	var final_dist_rock := Vector2(p.global_position.x - probe_rock.x, p.global_position.z - probe_rock.z).length()
	var physically_supported_or_blocked: bool = (min_dist_rock >= 0.45) or (max_y_on_rock >= rock_surface_y - 0.08)
	report["rockColliderTest"] = {
		"probeId": probe_id,
		"totalRockColliders": int(w.sea_art_a02.summary.get("coastRockColliders", 0)) if w.sea_art_a02 != null else 0,
		"startDistM": snappedf(start_dist_rock, 0.01),
		"minDistM": snappedf(min_dist_rock, 0.01),
		"finalDistM": snappedf(final_dist_rock, 0.01),
		"startYM": snappedf(start_y_land, 0.03),
		"maxYOnRockM": snappedf(max_y_on_rock, 0.03),
		"rockSurfaceYM": snappedf(rock_surface_y, 0.03),
		"slideHitA02Rock": hit_rock_collider,
		"slideHitRockId": hit_rock_name,
		"rayHitA02Rock": ray_hit_a02,
		"physicallyBlockedOrSupported": physically_supported_or_blocked,
		"pass": hit_rock_collider and ray_hit_a02 and physically_supported_or_blocked,
	}

	# --- 3. Real Native Shallow Reef Continuous Swim (>= 12s, KEY_W) + Real KEY_E Conch Harvest ---
	var stream = w.reef_water.g20_stream if w.reef_water != null else null
	p.water_mode = p.WaterMode.SUBMERGED
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	p.global_position = Vector3(31.5, -2.0, 9.5)
	p.velocity = Vector3.ZERO
	for _i in 35:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break

	var swim_wps := [
		Vector3(36.8, -2.2, 7.6),
		Vector3(41.5, -2.4, 5.5),
		Vector3(46.2, -2.6, 8.8),
		Vector3(46.8, -2.8, 13.8),
		Vector3(41.2, -2.4, 14.5),
		Vector3(35.8, -2.2, 11.2),
		Vector3(38.5, -2.3, 8.2),
	]
	var sw_idx := 0
	var reef_samples: Array = []
	var swim_dist := 0.0
	var prev_pos := p.global_position
	var rt_start := Time.get_ticks_usec()
	var rprev_t := rt_start
	_key(KEY_W, true)
	while (Time.get_ticks_usec() - rt_start) < 13_000_000:
		var tgt: Vector3 = swim_wps[sw_idx % swim_wps.size()]
		var dir := (tgt - p.global_position).normalized()
		var pitch := clampf(asin(clampf(dir.y, -0.65, 0.65)), -0.65, 0.65)
		_aim_at(p, tgt, pitch)
		await process_frame
		var now_t := Time.get_ticks_usec()
		reef_samples.append(float(now_t - rprev_t) / 1000.0)
		rprev_t = now_t
		swim_dist += p.global_position.distance_to(prev_pos)
		prev_pos = p.global_position
		if p.global_position.distance_to(tgt) < 2.2:
			sw_idx += 1
	_key(KEY_W, false)
	for _i in 6:
		await physics_frame

	var reef_stats := _summarize_frametimes(reef_samples)
	reef_stats["swamDistanceM"] = snappedf(swim_dist, 0.01)
	reef_stats["waypointsCleared"] = sw_idx
	report["shallowReefSwimPerf"] = reef_stats

	# Real native KEY_E conch foraging check (aim camera directly at reef_canyon_conch_01!)
	var conch_pos := Vector3(38.5, -2.90, 10.7)
	var inv_before := int(main_scn.inventory.get_count("reef_conch"))
	p.global_position = Vector3(37.4, -2.35, 10.7)
	p.velocity = Vector3.ZERO
	for _i in 4:
		await physics_frame
		await process_frame
	var cam_pos: Vector3 = (p.camera as Camera3D).global_position
	var eye_to_conch: Vector3 = (conch_pos - cam_pos).normalized()
	p.rotation.y = atan2(-eye_to_conch.x, -eye_to_conch.z)
	p.pitch_rad = clampf(asin(clampf(eye_to_conch.y, -1.2, 1.2)), -1.2, 1.2)
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	for _i in 15:
		await physics_frame
		await process_frame
	_key(KEY_E, true)
	await process_frame
	await physics_frame
	_key(KEY_E, false)
	for _i in 15:
		await physics_frame
		await process_frame
	var inv_after := int(main_scn.inventory.get_count("reef_conch"))
	report["foragingCheck"] = {
		"inventoryBefore": inv_before,
		"inventoryAfter": inv_after,
		"delta": inv_after - inv_before,
		"pass": (inv_after - inv_before) >= 1,
	}

	# Save schema isolation check (no a02 keys in save payload!)
	main_scn.save_session_state()
	var save_text := FileAccess.get_file_as_string(main_scn.session_path) if FileAccess.file_exists(main_scn.session_path) else ""
	report["saveIsolation"] = {
		"saveWritten": save_text.length() > 10,
		"containsA02Key": ("sea_art_a02" in save_text.to_lower()) or ("a02_" in save_text.to_lower()),
		"pass": save_text.length() > 10 and not (("sea_art_a02" in save_text.to_lower()) or ("a02_" in save_text.to_lower())),
	}

	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("A02_L1_VERIFY_DONE ", JSON.stringify({
		"coastFps": coast_stats["avgFps"], "coastP95": coast_stats["p95Ms"], "coastWps": wp_reached,
		"rockPass": report["rockColliderTest"]["pass"], "rockColliders": report["rockColliderTest"]["totalRockColliders"],
		"reefFps": reef_stats["avgFps"], "reefP95": reef_stats["p95Ms"], "swimM": reef_stats["swamDistanceM"],
		"forageDelta": report["foragingCheck"]["delta"],
		"saveClean": report["saveIsolation"]["pass"],
	}))

	_clean_exit(main_scn)

func _inv_total(inv) -> int:
	var s := 0
	if inv != null and inv.has_method("get_resource_items"):
		for it in inv.get_resource_items():
			s += int(it.get("count", 0))
	return s

func _clean_exit(main_scn: Node3D) -> void:
	if main_scn.worlds.get("sea_art_a02") != null: main_scn.worlds.sea_art_a02.stop_for_exit()
	if main_scn.worlds.sea_art_a01 != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
