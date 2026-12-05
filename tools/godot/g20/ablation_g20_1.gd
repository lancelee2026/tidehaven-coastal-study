extends SceneTree
## TE-G20.1 Causal Performance Ablation (Same-Process A/B/A)
## Runs 5s windows per condition in both:
##   --ablation cottage-rain : Rain-night cottage with cat + owned lit lamp (exact qa_g17_cottage pose)
##   --ablation cross-sea    : Daylight cross-zone swimming across G20 tiles
## Never modifies permanent assets or default configs; strictly diagnostic!

const Coords := preload("res://scripts/coast_coords.gd")
const BufferProbe := preload("../verify_g13_quality.gd").BufferProbe

const COTTAGE_EYE := Vector3(-1.18, 4.18, -5.65)
const COTTAGE_LOOK := Vector3(-6.45, 3.62, -2.55)

var out_dir := "/tmp/g20_1-ablation"
var mode := "cottage-rain"
var app: Node = null
var open_sea_mat: ShaderMaterial = null
var tile_max_y: Dictionary = {}
var tile_is_coast: Dictionary = {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var idx := args.find("--out-dir")
	if idx >= 0 and idx + 1 < args.size():
		out_dir = args[idx + 1]
	var midx := args.find("--ablation")
	if midx >= 0 and midx + 1 < args.size():
		mode = args[midx + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("_run")

func _tap(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	await physics_frame
	await physics_frame
	ev.pressed = false
	Input.parse_input_event(ev)
	await physics_frame

func _percentile(sorted_arr: Array[float], q: float) -> float:
	if sorted_arr.is_empty():
		return 0.0
	return sorted_arr[mini(sorted_arr.size() - 1, maxi(0, int(ceil(q * float(sorted_arr.size()))) - 1))]

func _classify_tiles(stream: Node) -> void:
	tile_max_y.clear()
	tile_is_coast.clear()
	for id: Vector2i in stream.active.keys():
		var rx0 := id.x * 32
		var rx1 := rx0 + 32
		var rz0 := id.y * 32
		var rz1 := rz0 + 32
		# Check overlap with edited coast grid [rx_min..rx_max, rz_min..rz_max]
		var overlaps_grid: bool = (rx1 >= stream.rx_min and rx0 <= stream.rx_max and rz1 >= stream.rz_min and rz0 <= stream.rz_max)
		var max_y := -999.0
		var node: MeshInstance3D = stream.active[id]
		if node.mesh != null:
			var aabb := node.mesh.get_aabb()
			max_y = aabb.position.y + aabb.size.y
		tile_max_y[id] = max_y
		tile_is_coast[id] = overlaps_grid and max_y > -4.0

func _build_open_sea_mat(stream: Node) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/reef_substrate.gdshader")
	m.set_shader_parameter("substrate", preload("res://assets/reef/reef-sand-color.webp"))
	m.set_shader_parameter("relief", preload("res://assets/reef/reef-sand-relief.webp"))
	m.set_shader_parameter("focus_atlas", load("res://assets/reef/wave-focus.webp"))
	m.set_shader_parameter("waterline", Coords.PRODUCTION_WATERLINE)
	m.set_shader_parameter("stone", false)
	m.set_shader_parameter("recovered_optics", true)
	m.set_shader_parameter("material_tint", Vector3(1.0, 0.99, 0.98))
	m.set_shader_parameter("solar_weight", stream._solar)
	m.set_shader_parameter("sun_direction", stream._sun)
	return m

func _apply_config(stream: Node, use_open_sea_mat: bool, cull_deep_vis: bool, disable_outcrop_shadows: bool, hide_all_stream: bool = false) -> void:
	stream.visible = not hide_all_stream
	for id: Vector2i in stream.active.keys():
		var node: MeshInstance3D = stream.active[id]
		var is_coast: bool = bool(tile_is_coast.get(id, true))
		var max_y: float = float(tile_max_y.get(id, 0.0))
		if node.mesh != null:
			node.material_override = stream.surface_mat if (not use_open_sea_mat or is_coast) else open_sea_mat
		var deep_hidden := cull_deep_vis and max_y <= -3.5
		node.visible = not deep_hidden
		var near := node.get_node_or_null("Near")
		if near != null:
			for ch in near.get_children():
				if ch is MeshInstance3D or ch is MultiMeshInstance3D:
					ch.visible = not deep_hidden
					if ch is MeshInstance3D:
						ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if disable_outcrop_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _sample_window(label: String, stream: Node, seconds: float = 5.0) -> Dictionary:
	# Settle 1.5s first
	var t_settle := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t_settle < 1500000:
		await process_frame
	var samples: Array[float] = []
	var dc_sum := 0.0
	var obj_sum := 0.0
	var prim_sum := 0.0
	var t0 := Time.get_ticks_usec()
	var prev := t0
	while Time.get_ticks_usec() - t0 < int(seconds * 1000000.0):
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - prev) / 1000.0)
		prev = now
		dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		obj_sum += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		prim_sum += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	var sorted := samples.duplicate()
	sorted.sort()
	var total_s := 0.0
	for ms in samples:
		total_s += ms / 1000.0
	var vis_tiles := 0
	var coast_tiles := 0
	for id: Vector2i in stream.active.keys():
		if stream.active[id].visible:
			vis_tiles += 1
		if bool(tile_is_coast.get(id, false)):
			coast_tiles += 1
	var n := maxf(1.0, float(samples.size()))
	var res := {
		"label": label,
		"seconds": snappedf(total_s, 0.003),
		"samples": samples.size(),
		"fps": snappedf(float(samples.size()) / maxf(total_s, 0.001), 0.02),
		"p95_ms": snappedf(_percentile(sorted, 0.95), 0.003),
		"p99_ms": snappedf(_percentile(sorted, 0.99), 0.003),
		"max_ms": snappedf(sorted[sorted.size() - 1] if not sorted.is_empty() else 0.0, 0.003),
		"avg_draw_calls": snappedf(dc_sum / n, 0.1),
		"avg_objects": snappedf(obj_sum / n, 0.1),
		"avg_primitives": snappedf(prim_sum / n, 0.1),
		"active_tiles": stream.active.size(),
		"visible_tiles": vis_tiles if stream.visible else 0,
		"coastal_tiles": coast_tiles,
		"open_sea_tiles": stream.active.size() - coast_tiles,
		"near_tiles": stream.ready_tiles.size(),
		"pending": stream.pending.size()
	}
	print("ABLATION %s | fps=%.2f p95=%.2fms dc=%.0f obj=%.0f prim=%.0f vis=%d/%d" % [
		label, res["fps"], res["p95_ms"], res["avg_draw_calls"], res["avg_objects"], res["avg_primitives"], res["visible_tiles"], res["active_tiles"]
	])
	return res

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 15:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 6:
			await process_frame

	var rw: Node3D = app.worlds.reef_water
	var stream: Node = rw.g20_stream
	var player: CharacterBody3D = app.player
	var cam: Camera3D = player.camera

	if mode == "cottage-rain":
		await _tap(KEY_F9)
		for _i in 15:
			await process_frame
		player.benchmark_override = true
		player.global_position = COTTAGE_EYE - Vector3(0.0, player.head.position.y, 0.0)
		var dir := (COTTAGE_LOOK - COTTAGE_EYE).normalized()
		player.rotation.y = atan2(-dir.x, -dir.z)
		player.head.rotation.x = asin(clampf(dir.y, -0.92, 0.92))
	else:
		# Daylight cross-zone sea view looking out over open sea + coast
		player.benchmark_override = true
		player.water_mode = player.WaterMode.SURFACE_SWIM
		player.global_position = Vector3(88.0, -0.396, 10.0)
		var look_dir := Vector3(0.65, -0.22, 0.72).normalized()
		player.rotation.y = atan2(-look_dir.x, -look_dir.z)
		player.head.rotation.x = asin(clampf(look_dir.y, -0.92, 0.92))

	# Wait for streaming window to fill completely
	var t_wait := Time.get_ticks_msec()
	while (stream._job >= 0 or not stream.pending.is_empty()) and Time.get_ticks_msec() - t_wait < 12000:
		await process_frame
	for _i in 8:
		await process_frame

	_classify_tiles(stream)
	open_sea_mat = _build_open_sea_mat(stream)

	# Probe actual render buffers
	var rp := BufferProbe.new()
	var comp := Compositor.new()
	comp.compositor_effects = [rp]
	cam.compositor = comp
	for _i in 3:
		await RenderingServer.frame_post_draw
	var render_bufs: Dictionary = rp.read()
	cam.compositor = null

	var results: Array = []
	# A0: Baseline G20
	_apply_config(stream, false, false, false, false)
	results.append(await _sample_window("A0_baseline", stream, 4.0))

	# B1: Lightweight reef_substrate on pure open-sea tiles
	_apply_config(stream, true, false, false, false)
	results.append(await _sample_window("B1_open_sea_mat", stream, 4.0))

	# B2: Spatial visibility budget (hide pure deep tiles <= -3.5m & underwater ecology while above water)
	_apply_config(stream, false, true, false, false)
	results.append(await _sample_window("B2_spatial_vis", stream, 4.0))

	# B3: Disable underwater outcrop shadows only
	_apply_config(stream, false, false, true, false)
	results.append(await _sample_window("B3_outcrop_shadow_off", stream, 4.0))

	# B123: Combined candidate (lightweight open-sea mat + spatial vis + outcrop shadow budget)
	_apply_config(stream, true, true, true, false)
	results.append(await _sample_window("B123_combined", stream, 4.0))

	# A1: Return to exact baseline (A/B/A check against thermal drift)
	_apply_config(stream, false, false, false, false)
	results.append(await _sample_window("A1_baseline_return", stream, 4.0))

	var rep := {
		"mode": mode,
		"render_buffers": render_bufs,
		"gpu_timer": "NOT_AVAILABLE (Godot 4.7 Metal)",
		"weather": app.lighting.current_weather,
		"results": results
	}
	var f := FileAccess.open(out_dir.path_join("ablation_%s.json" % mode), FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "\t"))
	f.close()
	print("TE_G20_1_ABLATION_DONE " + mode)
	quit()
