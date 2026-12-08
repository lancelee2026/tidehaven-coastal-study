extends SceneTree

## SEA-ART-A01 L2 · Real Continuous Native Shallow-Reef Short Swim Observation (12 s).
## Authorized by Section 3 item 3 after bounded underwater rendering fix.
## - Runs with benchmark_override = false and real native KEY_W swimming along shallow reef.
## - Explicitly a short observation (NOT formal 30 s QA).

const WARMUP_S := 2.0
const SAMPLE_S := 12.0

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _percentile(sorted_vals: Array, pct: float) -> float:
	if sorted_vals.is_empty():
		return 0.0
	var idx := clampi(int(ceil(float(sorted_vals.size()) * pct)) - 1, 0, sorted_vals.size() - 1)
	return float(sorted_vals[idx])

func _run() -> void:
	var out_dir := _arg_val("--l2-out=", "/tmp/a01_l2")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var main_scn: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")

	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream if main_scn.worlds.reef_water != null else null
	# Position cleanly in shallow reef water, then release full native physics & KEY_W swimming!
	p.benchmark_override = false
	p.water_mode = p.WaterMode.SUBMERGED
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	p.velocity = Vector3.ZERO
	p.head.position = Vector3(0.0, 0.66, 0.0)
	p.global_position = Vector3(34.5, -2.6, 6.2)
	p.rotation.y = -1.25
	p.pitch_rad = -0.10
	p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
	for _i in 35:
		if stream != null:
			stream.follow(p.global_position)
		await physics_frame
		await process_frame
		if stream == null or (stream.ready_at_world(p.global_position) and stream.pending.is_empty()):
			break

	var wps := [
		Vector3(41.5, -2.5, 7.8),
		Vector3(46.0, -2.8, 12.2),
		Vector3(40.5, -2.5, 14.5),
		Vector3(35.0, -2.5, 9.8),
	]
	var wp_idx := 0
	_send_key(KEY_W, true)

	var t_warm := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - t_warm) * 1e-6 < WARMUP_S:
		var t: Vector3 = wps[wp_idx]
		var to_t := t - p.global_position
		if Vector2(to_t.x, to_t.z).length() < 1.8:
			wp_idx = (wp_idx + 1) % wps.size()
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-to_t.x, -to_t.z), 0.12)
		p.pitch_rad = clampf(lerpf(p.pitch_rad, clampf((t.y - p.global_position.y) * 0.35, -0.35, 0.25), 0.12), -0.45, 0.35)
		p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
		await process_frame

	var frame_ms: Array = []
	var draw_calls: Array = []
	var start_pos: Vector3 = p.global_position
	var last_pos: Vector3 = start_pos
	var path_len := 0.0
	var t_start := Time.get_ticks_usec()
	var t_prev := t_start
	while true:
		var t: Vector3 = wps[wp_idx]
		var to_t := t - p.global_position
		if Vector2(to_t.x, to_t.z).length() < 1.8:
			wp_idx = (wp_idx + 1) % wps.size()
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-to_t.x, -to_t.z), 0.12)
		p.pitch_rad = clampf(lerpf(p.pitch_rad, clampf((t.y - p.global_position.y) * 0.35, -0.35, 0.25), 0.12), -0.45, 0.35)
		p.head.rotation = Vector3(p.pitch_rad, 0.0, 0.0)
		await process_frame
		var t_now := Time.get_ticks_usec()
		var elapsed := float(t_now - t_start) * 1e-6
		frame_ms.append(snappedf(float(t_now - t_prev) * 1e-3, 0.001))
		t_prev = t_now
		draw_calls.append(int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)))
		path_len += p.global_position.distance_to(last_pos)
		last_pos = p.global_position
		if elapsed >= SAMPLE_S:
			break
	_send_key(KEY_W, false)

	var total_s := float(Time.get_ticks_usec() - t_start) * 1e-6
	var sorted_ms := frame_ms.duplicate()
	sorted_ms.sort()
	var fps := float(frame_ms.size()) / maxf(0.001, total_s)
	var p95 := _percentile(sorted_ms, 0.95)
	var p99 := _percentile(sorted_ms, 0.99)
	var max_ms := float(sorted_ms[sorted_ms.size() - 1]) if not sorted_ms.is_empty() else 0.0
	var dc_sum := 0
	for dc in draw_calls:
		dc_sum += int(dc)

	var summary := {
		"kind": "L2_REAL_CONTINUOUS_NATIVE_SWIM_SHORT_OBSERVATION_NOT_FORMAL_30S_QA",
		"benchmarkOverride": false,
		"inputMode": "REAL_NATIVE_KEY_W_CONTINUOUS_UNDERWATER_SWIM",
		"output": str(DisplayServer.window_get_size()),
		"quality": main_scn.lighting.quality_tier,
		"upsamplingScale": main_scn.lighting.upsampling_scale,
		"durationSec": snappedf(total_s, 0.01),
		"frames": frame_ms.size(),
		"fps": snappedf(fps, 0.01),
		"p95Ms": snappedf(p95, 0.001),
		"p99Ms": snappedf(p99, 0.001),
		"maxMs": snappedf(max_ms, 0.001),
		"avgDrawCalls": snappedf(float(dc_sum) / maxf(1.0, float(draw_calls.size())), 0.1),
		"swamPathLengthM": snappedf(path_len, 0.02),
		"netDisplacementM": snappedf(p.global_position.distance_to(start_pos), 0.02),
		"pass": fps >= 45.0 and p95 <= 23.012 and path_len >= 12.0,
	}
	var sf := FileAccess.open(out_dir.path_join("l2_swim_short_summary.json"), FileAccess.WRITE)
	sf.store_string(JSON.stringify(summary, "  "))
	sf.close()
	var gz := JSON.stringify({"summary": summary, "frameMs": frame_ms}).to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP)
	var gf := FileAccess.open(out_dir.path_join("l2_swim_short_frames.json.gz"), FileAccess.WRITE)
	gf.store_buffer(gz)
	gf.close()
	print("L2_SWIM_DONE pass=%s fps=%.2f p95=%.3f path_m=%.2f" % [str(summary["pass"]), fps, p95, path_len])

	if main_scn.worlds.sea_art_a01 != null: main_scn.worlds.sea_art_a01.stop_for_exit()
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0 if bool(summary["pass"]) else 1)
