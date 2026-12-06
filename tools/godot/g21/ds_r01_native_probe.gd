extends SceneTree
## TE-G21-DS-R01 native scene probe (real Godot Forward+/Metal).
## Runs the production G20-coast world, streams tile (0,1), then measures - without
## touching production code - how close mud crabs get to forage props and whether a
## crab footprint ever sits inside geometry that stands above the seabed.
## The same file is run against the pre-fix baseline and the fixed branch so the
## numbers are directly comparable.
##
## Usage:
##   Godot --path godot --resolution 1920x1080 --script <this> -- \
##     --world town --g20-coast --g12-space --quality medium --upsampling fsr2-77 \
##     --out-dir /tmp/ds_r01/a --tag a

const CRAB_FOOT_R: float = 0.24
const PROBE_R: float = 0.06
const PROBE_LIFT: float = 0.16
const OBSTACLE_MASK: int = 1 | 16  # terrain (layer 3, bit 0) + forage props (16)

var out_dir := "/tmp/ds_r01/run"
var tag := "run"
var report := {
	"stage": "TE-G21-DS-R01",
	"tag": "",
	"screenshots": [],
	"notes": [],
}

var _m: Node
var _stream: Node
var _crabs: Array = []
var _props: Array = []
var _scallop_pos := Vector3.ZERO
var _frames := 0
var _frame_ms_total := 0.0
var _fps_min := 999.0
var _obs_frames := 0
var _obs_violation_frames := 0
var _inside_prop_frames := 0
var _min_prop_d := 999.0
var _min_scallop_d := 999.0
var _min_crab_y_delta := 0.0
var _timeline: Array = []
var _escapes0 := 0
var _probe: PhysicsShapeQueryParameters3D
var _space: PhysicsDirectSpaceState3D
var _last_timeline_ms := -1000.0
var _violations: Array = []
var _phase_viol := {}
var _shot_close := false
var _shot_flee := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out-dir" and i + 1 < args.size():
			out_dir = args[i + 1]
		elif args[i] == "--tag" and i + 1 < args.size():
			tag = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	report["tag"] = tag
	call_deferred("_run")

func _ok() -> bool:
	return _m != null and is_instance_valid(_m) and _stream != null and is_instance_valid(_stream)

func _place_eye(eye: Vector3, look: Vector3) -> void:
	var p = _m.player
	var d := look - eye
	var yaw := atan2(-d.x, -d.z)
	var pitch := clampf(atan2(d.y, maxf(0.001, Vector2(d.x, d.z).length())), -1.35, 1.35)
	p.global_position = eye - Vector3(0.0, 1.48, 0.0)
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.pitch_rad = pitch
	if p.head != null:
		p.head.rotation.x = pitch
	var wl: float = _m.worlds.reef_water.waterline()
	if eye.y < wl - 0.10:
		p.water_mode = p.WaterMode.SUBMERGED
	elif eye.y < wl + 0.35:
		p.water_mode = p.WaterMode.SURFACE
	else:
		p.water_mode = p.WaterMode.LAND

func _shot(mid: Vector3, side: Vector3, name: String, dist: float, lift: float) -> void:
	var prev := get_root().get_camera_3d()
	var cam := Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.02
	_m.add_child(cam)
	var eye := mid + side.normalized() * dist + Vector3(0, lift, 0)
	cam.global_position = eye
	cam.look_at(mid, Vector3.UP)
	cam.current = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img != null:
		img.save_jpg("%s/%s.jpg" % [out_dir, name], 0.86)
		report["screenshots"].append(name + ".jpg")
	cam.queue_free()
	await process_frame
	if prev != null and is_instance_valid(prev):
		prev.current = true

func _probe_free(x: float, z: float, bed: float) -> bool:
	if _space == null:
		return true
	_probe.transform = Transform3D(Basis.IDENTITY, Vector3(x, bed + PROBE_LIFT + PROBE_R, z))
	if not _space.intersect_shape(_probe, 1).is_empty():
		return false
	var ray := PhysicsRayQueryParameters3D.create(
		Vector3(x, bed + 2.6, z), Vector3(x, bed - 0.15, z), OBSTACLE_MASK)
	ray.collide_with_areas = false
	ray.hit_back_faces = true
	var hit := _space.intersect_ray(ray)
	return hit.is_empty() or float(hit["position"].y) <= bed + PROBE_LIFT

## Each footprint point uses its OWN seabed height, exactly like production.
func _footprint_clear(p: Vector3) -> bool:
	if not _probe_free(p.x, p.z, float(_stream.sample_world_height(p.x, p.z))):
		return false
	for k in 8:
		var a := TAU * float(k) / 8.0
		var fx := p.x + cos(a) * CRAB_FOOT_R
		var fz := p.z + sin(a) * CRAB_FOOT_R
		if not _probe_free(fx, fz, float(_stream.sample_world_height(fx, fz))):
			return false
	return true

func _probe_hits(x: float, z: float, bed: float) -> PackedStringArray:
	var out := PackedStringArray()
	if _space == null:
		return out
	_probe.transform = Transform3D(Basis.IDENTITY, Vector3(x, bed + PROBE_LIFT + PROBE_R, z))
	for h in _space.intersect_shape(_probe, 4):
		var col = h.get("collider")
		out.append(str(col.name) if col is Node else str(col))
	return out

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while (current_scene == null or not current_scene.has_method("dive_journal")) and Time.get_ticks_msec() - t0 < 25000:
		await process_frame
	_m = current_scene
	if _m == null:
		report["notes"].append("main scene failed")
		_write()
		return
	for i in 30:
		await process_frame
	_m.player.benchmark_override = true
	if _m.life_ui != null:
		_m.life_ui.close_all_panels()
	_m.hud_hidden = true
	_m.lighting.set_weather("day")
	_stream = _m.worlds.reef_water.g20_stream
	if _stream == null or not _m.worlds.reef_water.g20_coast_mode:
		report["notes"].append("g20 stream not active")
		_write()
		return

	# Stream the shallow reef tile (0,1).
	var shelf := Vector3(41.0, -1.5, 10.0)
	for i in 150:
		_place_eye(shelf, shelf + Vector3(1.0, -0.3, 0.0))
		await process_frame
		if i > 25 and _stream.ready_at_world(shelf) and _stream.get_active_g21_crabs().size() > 0:
			break
	for i in 20:
		await process_frame
	_space = _m.get_world_3d().direct_space_state
	_probe = PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = PROBE_R
	_probe.shape = sph
	_probe.collision_mask = OBSTACLE_MASK
	_probe.collide_with_areas = false

	_crabs = []
	for c in _stream.get_active_g21_crabs():
		if is_instance_valid(c) and str(c.tile_id) == "0:1":
			_crabs.append(c)
	_props = []
	for rec in _m.foraging.forage_nodes:
		if rec.has("water_id") and is_instance_valid(rec.get("node")):
			_props.append({"id": str(rec["id"]), "pos": rec["pos"]})
			if str(rec["id"]) == "reef_canyon_scallop_01":
				_scallop_pos = rec["pos"]
	report["props"] = _props
	report["crabIds"] = _crabs.map(func(c): return str(c.stable_id))
	_crabs.sort_custom(func(a, b): return str(a.stable_id) < str(b.stable_id))

	var crab0 = null
	for c in _crabs:
		if str(c.stable_id) == "g21_crab:0:1:0":
			crab0 = c
	if crab0 == null:
		report["notes"].append("iconic crab missing; using first crab")
		crab0 = _crabs[0] if _crabs.size() > 0 else null
	report["iconicCrab"] = str(crab0.stable_id) if crab0 != null else ""
	if crab0 != null:
		_escapes0 = int(crab0.escapes)

	# --- idle close-up (player parked far enough not to startle) ------------
	if crab0 != null:
		_place_eye(Vector3(40.6, -0.6, 8.2), Vector3(40.6, -2.6, 11.6))
		for i in 30:
			await process_frame
		var mid: Vector3 = crab0.global_position + Vector3(0, 0.12, 0)
		mid = mid.lerp(_scallop_pos, 0.45)
		await _shot(mid, Vector3(-0.35, 0.55, -0.75), "01_idle_crab_scallop", 1.35, 0.35)
		_shot_close = true

	# --- 1. undisturbed wander -------------------------------------------------
	await _observe(Vector3(40.2, -0.8, 6.0), 30.0, "wander")

	# --- 2. startle drives the crab away from the diver ------------------------
	# The diver is placed on the far side of the crab from the scallop, so "away"
	# points straight at the scallop prop - the exact reported overlap scenario.
	for cycle in 5:
		if crab0 != null and is_instance_valid(crab0):
			var cpos: Vector3 = crab0.global_position
			var to_prop := Vector2(_scallop_pos.x - cpos.x, _scallop_pos.z - cpos.z)
			if to_prop.length() < 0.05:
				to_prop = Vector2(1.0, 0.0)
			to_prop = to_prop.normalized()
			var near_eye := Vector3(cpos.x - to_prop.x * 1.30, cpos.y + 0.10, cpos.z - to_prop.y * 1.30)
			await _observe(near_eye, 1.1, "startle")
			await _observe(near_eye - Vector3(to_prop.x * 3.0, 0.0, to_prop.y * 3.0), 1.3, "retreat")

	report["lifeStats"] = _stream.get_g21_life_stats()
	report["observationFrames"] = _frames
	report["observationFramesViolating"] = _obs_violation_frames
	report["insidePropFrames"] = _inside_prop_frames
	report["minPropDistance"] = snappedf(_min_prop_d, 0.001)
	report["minScallopDistance"] = snappedf(_min_scallop_d, 0.001)
	report["crab0Escapes"] = int(crab0.escapes) - _escapes0 if crab0 != null else 0
	report["avgFps"] = snappedf(float(_frames) / maxf(0.001, float(_frame_ms_total) / 1000.0), 0.01)
	report["minFpsWindow"] = snappedf(_fps_min, 0.01)
	report["violationsByPhase"] = _phase_viol
	report["violationSamples"] = _violations
	report["timeline"] = _timeline
	_write()

func _observe(eye: Vector3, seconds: float, phase: String) -> void:
	var start := Time.get_ticks_usec()
	var last := start
	var look := _scallop_pos + Vector3(-0.6, -0.1, 0.0)
	while float(Time.get_ticks_usec() - start) / 1000000.0 < seconds:
		_place_eye(eye, look)
		await process_frame
		if not _ok():
			return
		var now := Time.get_ticks_usec()
		var dt := float(now - last) / 1000000.0
		last = now
		_frames += 1
		_frame_ms_total += dt * 1000.0
		var fps := Engine.get_frames_per_second()
		if fps > 0.0:
			_fps_min = minf(_fps_min, fps)
		var want_shot := _sample(phase)
		if want_shot and not _shot_flee:
			_shot_flee = true
			var mid: Vector3 = _scallop_pos + Vector3(0, 0.1, 0)
			await _shot(mid, Vector3(-0.8, 0.45, -0.55), "02_flee_near_scallop", 1.6, 0.4)

func _sample(phase: String) -> bool:
	_obs_frames += 1
	var violation := false
	for c in _crabs:
		if not is_instance_valid(c) or not c.visible:
			continue
		var p: Vector3 = c.global_position
		var bed := float(_stream.sample_world_height(p.x, p.z))
		if absf(p.y - bed) > _min_crab_y_delta:
			_min_crab_y_delta = absf(p.y - bed)
		if not _footprint_clear(p):
			violation = true
			if _violations.size() < 24:
				var parts := PackedStringArray()
				parts.append_array(_probe_hits(p.x, p.z, bed))
				for k in 8:
					var a := TAU * float(k) / 8.0
					var fx := p.x + cos(a) * CRAB_FOOT_R
					var fz := p.z + sin(a) * CRAB_FOOT_R
					parts.append_array(_probe_hits(fx, fz, float(_stream.sample_world_height(fx, fz))))
				_violations.append({"phase": phase, "id": str(c.stable_id), "state": str(c.state),
					"pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)],
					"hits": Array(parts)})
		for pr in _props:
			var d := Vector2(p.x - pr.pos.x, p.z - pr.pos.z).length()
			_min_prop_d = minf(_min_prop_d, d)
			if pr.id == "reef_canyon_scallop_01":
				_min_scallop_d = minf(_min_scallop_d, d)
			if d < CRAB_FOOT_R:
				_inside_prop_frames += 1
	if violation:
		_obs_violation_frames += 1
		_phase_viol[phase] = int(_phase_viol.get(phase, 0)) + 1
	var now := float(Time.get_ticks_msec())
	if now - _last_timeline_ms >= 500.0:
		_last_timeline_ms = now
		var row := {"phase": phase, "crabs": []}
		for c in _crabs:
			if is_instance_valid(c):
				row["crabs"].append({
					"id": str(c.stable_id), "state": str(c.state),
					"pos": [snappedf(c.global_position.x, 0.01), snappedf(c.global_position.y, 0.01), snappedf(c.global_position.z, 0.01)],
					"dScallop": snappedf(Vector2(c.global_position.x - _scallop_pos.x, c.global_position.z - _scallop_pos.z).length(), 0.01),
				})
		_timeline.append(row)
	# Flee close-up while the crab passes near the scallop.
	return phase == "startle" and _min_scallop_d < 1.0

func _write() -> void:
	report["crabBedDeltaMax"] = snappedf(_min_crab_y_delta, 0.001)
	var f := FileAccess.open(out_dir + "/probe.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("DS_NATIVE_DONE ", out_dir, " minProp=", report.get("minPropDistance", -1.0),
		" minScallop=", report.get("minScallopDistance", -1.0),
		" violating=", report.get("observationFramesViolating", -1),
		" insideProp=", report.get("insidePropFrames", -1))
	quit()
