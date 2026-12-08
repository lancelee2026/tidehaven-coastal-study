extends SceneTree

## SEA-ART-A03 · PF2.0 Minimal L1 Native Self-Test, Real Continuous Short Perf & Fallback/Isolation Verifier.
## Runs in 3 modes via --a03-mode=<a03_full|a02_fallback|g18_default>:
##   - a03_full     : Verifies surf/spray, 4-state spatial audio contrast, wreck breach swim-in/out & 26 m optics,
##                    dinghy waterline/bow/dry_hull contract, plus 2 real continuous short perf slices (13s cove walk +
##                    12s wreck swim, benchmark_override=false) saving FULL raw per-frame ms arrays for independent P95 audit.
##   - a02_fallback : Verifies --sea-art-a03 OFF cleanly restores exact A02 defaults (all A03 shader/audio flags == 0/false)
##                    and leaves zero save schema pollution.
##   - g18_default  : Verifies default G18 startup stays 100% isolated from A01/A02/A03.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _percentile(sorted_arr: Array, pct: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	var idx := clampi(int(ceil(pct * float(sorted_arr.size()))) - 1, 0, sorted_arr.size() - 1)
	return float(sorted_arr[idx])

func _summarize_frames(frames_ms: Array, cpu_ms: Array, draw_calls: Array, wall_sec: float) -> Dictionary:
	var s := frames_ms.duplicate()
	s.sort()
	var sum_ms := 0.0
	for v in frames_ms:
		sum_ms += float(v)
	var avg_ms := sum_ms / float(maxi(1, frames_ms.size()))
	var fps := float(frames_ms.size()) / maxf(wall_sec, 0.001)
	var sc := cpu_ms.duplicate()
	sc.sort()
	var avg_dc := 0.0
	for d in draw_calls:
		avg_dc += float(d)
	avg_dc /= float(maxi(1, draw_calls.size()))
	return {
		"samples": frames_ms.size(),
		"durationSec": snappedf(wall_sec, 0.02),
		"fps": snappedf(fps, 0.2),
		"avgMs": snappedf(avg_ms, 0.02),
		"p50Ms": snappedf(_percentile(s, 0.50), 0.02),
		"p95Ms": snappedf(_percentile(s, 0.95), 0.02),
		"p99Ms": snappedf(_percentile(s, 0.99), 0.02),
		"maxMs": snappedf(float(s[s.size() - 1]) if not s.is_empty() else 0.0, 0.02),
		"cpuP95Ms": snappedf(_percentile(sc, 0.95), 0.02),
		"avgDrawCalls": int(round(avg_dc)),
		"rawFrameMs": frames_ms,
	}

func _settle_stream(main_scn: Node3D, pos: Vector3, max_iters: int = 50) -> void:
	var stream = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
	for _i in max_iters:
		if stream != null:
			stream.follow(pos)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(pos) and stream.pending.is_empty()):
			break

func _capture_audio_state(main_scn: Node3D) -> Dictionary:
	var out: Dictionary = {}
	if main_scn.audio_env != null:
		out["outdoorLowpassHz"] = snappedf(main_scn.audio_env.current_cutoff_hz, 1.0)
		out["outdoorBusDb"] = snappedf(main_scn.audio_env.current_outdoor_db, 0.1)
		out["oceanSurfDb"] = snappedf(main_scn.audio_env.ocean_player.volume_db, 0.1) if main_scn.audio_env.ocean_player != null else -80.0
		out["windDb"] = snappedf(main_scn.audio_env.wind_player.volume_db, 0.1) if main_scn.audio_env.wind_player != null else -80.0
		out["rainExtDb"] = snappedf(main_scn.audio_env.rain_ext_player.volume_db, 0.1) if main_scn.audio_env.rain_ext_player != null else -80.0
		out["rainGlassDb"] = snappedf(main_scn.audio_env.rain_glass_player.volume_db, 0.1) if main_scn.audio_env.rain_glass_player != null else -80.0
		out["hearthDb"] = snappedf(main_scn.audio_env.hearth_player.volume_db, 0.1) if main_scn.audio_env.hearth_player != null else -80.0
		out["isIndoors"] = bool(main_scn.audio_env.last_state.get("isIndoors", false))
	if main_scn.worlds.coast_life != null:
		var cs: Dictionary = main_scn.worlds.coast_life.get_status()
		out["coastSwellDb"] = cs.get("swellVolumeDb", -80.0)
		out["coastSwellPlaying"] = cs.get("swellAudioPlaying", false)
	return out

func _set_front_door(main_scn: Node3D, open_state: bool) -> void:
	for d in main_scn.worlds.interactive_doors:
		var did := str(d.get("id", ""))
		if did == "cottage_front_door" or did.begins_with("entry_door_"):
			main_scn.worlds.set_door_open_by_id(did, open_state)

func _run() -> void:
	var mode := _arg_val("--a03-mode=", "a03_full")
	var out_path := _arg_val("--a03-out=", "/tmp/a03_verify.json")

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 30:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")

	var ocean_mat: ShaderMaterial = main_scn.worlds.town.ocean if (main_scn.worlds.town != null and main_scn.worlds.town.ocean != null) else null
	var raw_a03_w: Variant = ocean_mat.get_shader_parameter("a03_surf_weight") if ocean_mat != null else null
	var a03_w_val: float = float(raw_a03_w) if raw_a03_w != null else 0.0
	var report: Dictionary = {
		"mode": mode,
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"benchmarkOverride": bool(main_scn.player.benchmark_override),
		"a01Enabled": bool(main_scn.worlds.sea_art_a01_enabled),
		"a02Enabled": bool(main_scn.worlds.sea_art_a02_enabled),
		"a03Enabled": bool(main_scn.worlds.sea_art_a03_enabled),
		"a03SurfWeight": a03_w_val,
		"audioA03Enabled": bool(main_scn.audio_env.sea_art_a03_enabled) if main_scn.audio_env != null else false,
		"coastLifeA03Enabled": bool(main_scn.worlds.coast_life.sea_art_a03_enabled) if main_scn.worlds.coast_life != null else false,
		"checks": {},
	}

	if mode == "a02_fallback" or mode == "g18_default":
		var timber_a03 := 0.0
		if main_scn.worlds.wreck_interior != null and main_scn.worlds.wreck_interior._timber_mat != null:
			var raw_tw: Variant = main_scn.worlds.wreck_interior._timber_mat.get_shader_parameter("a03_art_weight")
			timber_a03 = float(raw_tw) if raw_tw != null else 0.0
		report["timberA03Weight"] = timber_a03
		report["seaArtA03NodeNull"] = (main_scn.worlds.sea_art_a03 == null)
		# Verify save snapshot has ZERO sea_art_a03 keys
		main_scn.save_session_state()
		var save_txt := FileAccess.get_file_as_string(main_scn.session_path) if FileAccess.file_exists(main_scn.session_path) else ""
		var has_a03_key := ("sea_art_a03" in save_txt) or ("a03_" in save_txt)
		report["saveHasA03Pollution"] = has_a03_key
		var pass_iso: bool = (
			main_scn.worlds.sea_art_a03 == null
			and not main_scn.worlds.sea_art_a03_enabled
			and absf(float(report["a03SurfWeight"])) < 0.001
			and not bool(report["audioA03Enabled"])
			and not bool(report["coastLifeA03Enabled"])
			and absf(timber_a03) < 0.001
			and not has_a03_key
		)
		if mode == "g18_default":
			pass_iso = pass_iso and (main_scn.worlds.sea_art_a01 == null) and (main_scn.worlds.sea_art_a02 == null)
		report["passed"] = pass_iso
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(report, "  "))
		f.close()
		print("A03_VERIFY_DONE mode=%s passed=%s" % [mode, str(pass_iso)])
		_clean_exit(main_scn)
		return

	# === FULL A03 L1 SELF-TEST ===
	var p: CharacterBody3D = main_scn.player
	p.benchmark_override = false # Strictly real player physics & controller!
	report["a03Summary"] = main_scn.worlds.sea_art_a03.summary.duplicate(true) if main_scn.worlds.sea_art_a03 != null else {}

	# 1. Spatial Coastal Audio 4-State Contrast Check (day cove, rain-night outdoor, rain-night indoor closed, submerged)
	var audio_checks: Dictionary = {}
	# 1a. Daytime cove outdoors
	main_scn.lighting.set_weather("day")
	p.water_mode = p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	p.global_position = Vector3(1.5, float(main_scn.worlds.sample_bed_height(1.5, 8.5)) + 0.05, 8.5)
	p.rotation.y = -1.1
	for _i in 45:
		await physics_frame
		await process_frame
	audio_checks["dayCoveOutdoor"] = _capture_audio_state(main_scn)

	# 1b. Rain-night cove outdoors
	main_scn.lighting.set_weather("night")
	for _i in 45:
		await physics_frame
		await process_frame
	audio_checks["rainNightOutdoor"] = _capture_audio_state(main_scn)

	# 1c. Rain-night cottage indoors (front door closed!)
	_set_front_door(main_scn, false)
	p.global_position = Vector3(-5.0, 2.65, -0.85)
	for _i in 55:
		await physics_frame
		await process_frame
	audio_checks["rainNightIndoorClosed"] = _capture_audio_state(main_scn)
	_set_front_door(main_scn, true)

	# 1d. Boat berth waterline check (daytime)
	main_scn.lighting.set_weather("day")
	p.global_position = Vector3(14.5, float(main_scn.worlds.sample_bed_height(14.5, -21.0)) + 0.05, -21.0)
	p.rotation.y = -2.3
	await _settle_stream(main_scn, p.global_position, 40)
	for _i in 35:
		await physics_frame
		await process_frame
	var boat_check: Dictionary = {}
	if main_scn.worlds.town != null and main_scn.worlds.town.boat != null:
		var b = main_scn.worlds.town.boat
		var dh: Vector4 = ocean_mat.get_shader_parameter("dry_hull") if ocean_mat != null else Vector4.ZERO
		boat_check = {
			"hullMounted": b.hull != null,
			"cargoCapacity": b.CARGO_CAPACITY,
			"cargoCount": b.cargo_count(),
			"dryHullActive": dh.w > 0.5,
			"waterlineUpgraded": bool(main_scn.worlds.sea_art_a03.summary.get("boatWaterlineUpgraded", false)),
			"bowTrimMounted": bool(main_scn.worlds.sea_art_a03.summary.get("boatBowTrimMounted", false)),
		}
	report["checks"]["boat"] = boat_check

	# 2. Real Continuous Short Perf Slice 1: 13s Private Cove Shoreline Walk (benchmark_override=false)
	p.water_mode = p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	p.global_position = Vector3(0.8, float(main_scn.worlds.sample_bed_height(0.8, 10.5)) + 0.08, 10.5)
	p.rotation.y = -1.05
	p.pitch_rad = -0.10
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	await _settle_stream(main_scn, p.global_position, 45)
	for _i in 25:
		await process_frame

	var cove_frames: Array = []
	var cove_cpu: Array = []
	var cove_dc: Array = []
	var rid := root.get_viewport_rid()
	var t0_usec := Time.get_ticks_usec()
	var prev_usec := t0_usec
	var waypoints := [Vector3(2.8, 0.0, 6.2), Vector3(5.6, 0.0, 2.2), Vector3(3.2, 0.0, 7.6), Vector3(0.9, 0.0, 10.2)]
	var wp_idx := 0
	while float(Time.get_ticks_usec() - t0_usec) / 1000000.0 < 13.0:
		var tgt: Vector3 = waypoints[wp_idx]
		var to_t := Vector2(tgt.x - p.global_position.x, tgt.z - p.global_position.z)
		if to_t.length() < 0.75:
			wp_idx = (wp_idx + 1) % waypoints.size()
			tgt = waypoints[wp_idx]
			to_t = Vector2(tgt.x - p.global_position.x, tgt.z - p.global_position.z)
		var dir2 := to_t.normalized()
		# Gently drive real CharacterBody3D move_and_slide along shoreline while looking out over the breaking surf
		p.velocity.x = dir2.x * 1.45
		p.velocity.z = dir2.y * 1.45
		p.move_and_slide()
		var look_surf: Vector3 = Vector3(13.5, 0.0, -2.0) - p.camera.global_position
		p.rotation.y = atan2(-look_surf.x, -look_surf.z)
		await process_frame
		var now_u := Time.get_ticks_usec()
		cove_frames.append(snappedf(float(now_u - prev_usec) / 1000.0, 0.02))
		cove_cpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid), 0.02))
		cove_dc.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		prev_usec = now_u
	var cove_wall := float(Time.get_ticks_usec() - t0_usec) / 1000000.0
	p.velocity = Vector3.ZERO
	report["perfCoveSurfWalk"] = _summarize_frames(cove_frames, cove_cpu, cove_dc, cove_wall)

	# 3. Point Reyes Wreck Curved Hold Real Swim Entry/Exit + 26 m Deep Optics + 12s Short Perf
	var wi = main_scn.worlds.wreck_interior
	var hold_xform: Transform3D = wi._hold_root.global_transform
	var p_entry: Vector3 = hold_xform * Vector3(2.85, 0.95, 0.0)
	var p_inside: Vector3 = hold_xform * Vector3(-0.65, 0.95, 0.05)
	var p_exit_stbd: Vector3 = hold_xform * Vector3(0.85, 1.05, -2.65)

	p.water_mode = p.WaterMode.SUBMERGED
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	p.global_position = p_entry
	await _settle_stream(main_scn, p_entry, 60)
	for _i in 30:
		await physics_frame
		await process_frame
	audio_checks["submergedWreck"] = _capture_audio_state(main_scn)
	report["checks"]["audio"] = audio_checks

	var entered_ok := false
	var exited_ok := false
	var clue_ok := false
	var wreck_frames: Array = []
	var wreck_cpu: Array = []
	var wreck_dc: Array = []
	var wt0 := Time.get_ticks_usec()
	var wprev := wt0
	var swim_path := [p_inside, hold_xform * Vector3(-0.25, 1.05, -0.35), p_exit_stbd, p_entry, p_inside]
	var sw_idx := 0
	while float(Time.get_ticks_usec() - wt0) / 1000000.0 < 12.0:
		var stgt: Vector3 = swim_path[sw_idx]
		var diff := stgt - p.global_position
		if diff.length() < 0.55:
			sw_idx = (sw_idx + 1) % swim_path.size()
			stgt = swim_path[sw_idx]
			diff = stgt - p.global_position
		p.velocity = diff.normalized() * 1.45
		p.move_and_slide()
		var look_hold: Vector3 = (hold_xform * Vector3(-1.35, 0.75, 0.45)) - p.camera.global_position
		if look_hold.length_squared() > 0.01:
			p.rotation.y = atan2(-look_hold.x, -look_hold.z)
		if wi.player_inside_hold:
			entered_ok = true
		if entered_ok and not wi.player_inside_hold and p.global_position.distance_to(p_exit_stbd) < 1.35:
			exited_ok = true
		if wi.clue_observed:
			clue_ok = true
		await process_frame
		var now_u := Time.get_ticks_usec()
		wreck_frames.append(snappedf(float(now_u - wprev) / 1000.0, 0.02))
		wreck_cpu.append(snappedf(RenderingServer.viewport_get_measured_render_time_cpu(rid), 0.02))
		wreck_dc.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		wprev = now_u
	var wreck_wall := float(Time.get_ticks_usec() - wt0) / 1000000.0
	p.velocity = Vector3.ZERO
	report["perfWreckHoldSwim"] = _summarize_frames(wreck_frames, wreck_cpu, wreck_dc, wreck_wall)
	report["checks"]["wreck"] = {
		"enteredHoldViaSternBreach": entered_ok,
		"exitedHoldViaStarboardBreach": exited_ok,
		"clueObserved": clue_ok,
		"depthM": snappedf(-p_inside.y, 0.2),
		"curvedRibs": int(main_scn.worlds.sea_art_a03.summary.get("wreckCurvedRibs", 0)),
		"brokenStrakes": int(main_scn.worlds.sea_art_a03.summary.get("wreckBrokenStrakes", 0)),
		"barnaclesOpticsUpgraded": bool(main_scn.worlds.sea_art_a03.summary.get("wreckBarnaclesOpticsUpgraded", false)),
		"propsOpticsUpgraded": int(main_scn.worlds.sea_art_a03.summary.get("wreckPropsOpticsUpgraded", 0)),
	}

	# Verify save schema cleanliness after A03 session
	main_scn.save_session_state()
	var save_txt_a03 := FileAccess.get_file_as_string(main_scn.session_path) if FileAccess.file_exists(main_scn.session_path) else ""
	report["saveHasA03Pollution"] = ("sea_art_a03" in save_txt_a03) or ("a03_" in save_txt_a03)

	# Compute overall L1 pass verdict
	var aud_ok := (
		absf(float(audio_checks["dayCoveOutdoor"]["outdoorBusDb"])) <= 0.2
		and float(audio_checks["dayCoveOutdoor"]["coastSwellDb"]) > float(audio_checks["dayCoveOutdoor"]["oceanSurfDb"])
		and float(audio_checks["rainNightOutdoor"]["windDb"]) > float(audio_checks["dayCoveOutdoor"]["windDb"]) + 8.0
		and float(audio_checks["rainNightIndoorClosed"]["outdoorLowpassHz"]) <= 600.0
		and float(audio_checks["rainNightIndoorClosed"]["outdoorBusDb"]) <= -12.0
		and float(audio_checks["rainNightIndoorClosed"]["hearthDb"]) >= -7.5
		and float(audio_checks["rainNightIndoorClosed"]["rainGlassDb"]) >= -9.0
		and float(audio_checks["submergedWreck"]["outdoorLowpassHz"]) <= 500.0
		and float(audio_checks["submergedWreck"]["outdoorBusDb"]) <= -22.0
	)
	var cove_perf_ok := float(report["perfCoveSurfWalk"]["fps"]) >= 45.0 and float(report["perfCoveSurfWalk"]["p95Ms"]) <= 23.012
	var wreck_perf_ok := float(report["perfWreckHoldSwim"]["fps"]) >= 45.0 and float(report["perfWreckHoldSwim"]["p95Ms"]) <= 23.012
	var boat_ok := bool(boat_check.get("hullMounted", false)) and bool(boat_check.get("dryHullActive", false)) and bool(boat_check.get("waterlineUpgraded", false)) and bool(boat_check.get("bowTrimMounted", false))
	var wreck_ok := entered_ok and exited_ok and bool(report["checks"]["wreck"]["barnaclesOpticsUpgraded"])
	report["verdict"] = {
		"audioContrastPass": aud_ok,
		"boatWaterlinePass": boat_ok,
		"wreckEntryExitOpticsPass": wreck_ok,
		"covePerfPass": cove_perf_ok,
		"wreckPerfPass": wreck_perf_ok,
		"saveCleanPass": not bool(report["saveHasA03Pollution"]),
		"overallPass": aud_ok and boat_ok and wreck_ok and cove_perf_ok and wreck_perf_ok and not bool(report["saveHasA03Pollution"]),
	}

	var f_out := FileAccess.open(out_path, FileAccess.WRITE)
	f_out.store_string(JSON.stringify(report, "  "))
	f_out.close()
	print("A03_VERIFY_DONE mode=a03_full overall=%s cove_fps=%.1f cove_p95=%.2f wreck_fps=%.1f wreck_p95=%.2f" % [
		str(report["verdict"]["overallPass"]),
		float(report["perfCoveSurfWalk"]["fps"]),
		float(report["perfCoveSurfWalk"]["p95Ms"]),
		float(report["perfWreckHoldSwim"]["fps"]),
		float(report["perfWreckHoldSwim"]["p95Ms"]),
	])
	_clean_exit(main_scn)

func _clean_exit(main_scn: Node3D) -> void:
	if main_scn.worlds.get("sea_art_a03") != null: main_scn.worlds.sea_art_a03.stop_for_exit()
	if main_scn.worlds.get("sea_art_a02") != null: main_scn.worlds.sea_art_a02.stop_for_exit()
	if main_scn.worlds.get("sea_art_a01") != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0)
