extends "../ocean_art_01/native.gd"
## Independent L2 QA shoreLoop failure triage (ON/OFF pair).
## Preserves EXACT original shoreLoop initial eye, inputs, target (4.5, 2.2), dive (-1.35),
## and 0.65 m radius without modifying production physics, collision, or terrain.
## Runs shoreLoop sub-route only (V06/V08/FFT inherited from R01).

const LOCKED_PROD_SHA := "26b08b63a9db1f0c3e27241d77d334912c94aa9d"

var _phase_tag := "init"
var _phase_collisions: Dictionary = {}
var _shore_trace: Array = []
var _trace_next_ms := 0
var _observing := false

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	if m.currentWorld != "town" or m.productionSourceSha != LOCKED_PROD_SHA:
		errors.append("QA_SHORE_RUNTIME")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - (0.0 if m.oceanArt01FlagOff else 1.0)) > 0.001:
		errors.append("QA_SHORE_MATERIAL")
	return errors

func _collider_info(col: KinematicCollision3D) -> Dictionary:
	var obj := col.get_collider()
	var n_name := ""
	var n_path := ""
	var n_class := ""
	if obj != null:
		n_class = obj.get_class()
		if obj is Node:
			n_name = obj.name
			n_path = str(obj.get_path())
	return {
		"name": n_name,
		"path": n_path,
		"class": n_class,
		"point": _bare(col.get_position()),
		"normal": _bare(col.get_normal()),
	}

func _on_phys_observe() -> void:
	if not _observing or pilot == null:
		return
	var cnt: int = pilot.get_slide_collision_count()
	if cnt > 0:
		if not _phase_collisions.has(_phase_tag):
			_phase_collisions[_phase_tag] = {}
		var bucket: Dictionary = _phase_collisions[_phase_tag]
		for i in range(cnt):
			var c: KinematicCollision3D = pilot.get_slide_collision(i)
			if c == null:
				continue
			var info := _collider_info(c)
			var key: String = info.path if not info.path.is_empty() else info.class
			if not bucket.has(key):
				bucket[key] = {"count": 0, "first": info, "last": info}
			bucket[key]["count"] = int(bucket[key]["count"]) + 1
			bucket[key]["last"] = info
	var now := Time.get_ticks_msec()
	if now >= _trace_next_ms:
		_trace_next_ms = now + 200
		var pos: Vector3 = pilot.global_position
		var bed: float = app.worlds.sample_bed_height(pos.x, pos.z)
		var wl: float = float(app.worlds.cottage_ocean_material.get_shader_parameter("waterline_y"))
		_shore_trace.append({
			"t": now,
			"phase": _phase_tag,
			"feet": _bare(pos),
			"eye": _bare(cam.global_position),
			"vel": _bare(pilot.velocity),
			"mode": pilot.water_mode,
			"onFloor": pilot.is_on_floor(),
			"onWall": pilot.is_on_wall(),
			"bedY": snappedf(bed, 0.001),
			"waterlineY": snappedf(wl, 0.001),
			"waterDepthAtXZ": snappedf(wl - bed, 0.001),
			"blend": snappedf(reef.water_blend, 0.001),
		})

func _ray_probe(from_p: Vector3, to_p: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from_p, to_p)
	q.exclude = [pilot.get_rid()]
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return {"hit": false}
	var obj = hit.get("collider")
	return {
		"hit": true,
		"position": _bare(hit.get("position", Vector3.ZERO)),
		"normal": _bare(hit.get("normal", Vector3.ZERO)),
		"colliderName": obj.name if (obj is Node) else str(obj),
		"colliderPath": str(obj.get_path()) if (obj is Node) else "",
		"colliderClass": obj.get_class() if obj != null else "",
	}

func _align_clean_logger_exit() -> void:
	if not _expected_telemetry:
		return
	var deadline := Time.get_ticks_msec() + 5500
	while Time.get_ticks_msec() < deadline:
		var h := _host_now()
		var age := Time.get_unix_time_from_system() - float(h.get("unixSec", 0.0))
		if age >= 3.7 and age <= 4.6:
			break
		await _pause(0.15)

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	var tag := _arg("--oa01-tag", "on")
	_data["triageMode"] = tag
	_data["oa01Enabled"] = app.get("ocean_art_01_enabled") == true
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	var bed_start: float = app.worlds.sample_bed_height(4.5, 2.2)
	var y: float = bed_start + 0.12
	var wl0: float = float(app.worlds.cottage_ocean_material.get_shader_parameter("waterline_y"))
	var stages: Dictionary = {}

	_observing = true
	physics_frame.connect(_on_phys_observe)
	_phase_tag = "spawn_settle"
	pilot.place_at_look(Vector3(4.5, y + 1.6, 2.2), Vector3(26, y + 0.4, 2.2), 1.6)
	stages["placedImmediate"] = {
		"bedAt4_5_2_2": snappedf(bed_start, 0.001),
		"waterlineY": snappedf(wl0, 0.001),
		"placedFeet": _bare(pilot.global_position),
		"placedEye": _bare(cam.global_position),
	}
	await _capture_mouse()
	await _pause(0.65)
	var after_settle: Vector3 = pilot.global_position
	stages["afterSettle"] = {
		"feet": _bare(after_settle),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"displacementFromTargetXZ": snappedf(Vector2(after_settle.x - 4.5, after_settle.z - 2.2).length(), 0.0001),
		"bedAtSettledXZ": snappedf(app.worlds.sample_bed_height(after_settle.x, after_settle.z), 0.001),
	}
	checks.dryStart = pilot.water_mode == pilot.WaterMode.LAND

	_phase_tag = "walk_into_sea"
	await _hold(KEY_W, 5.0)
	var sea_pos: Vector3 = pilot.global_position
	var bed_sea: float = app.worlds.sample_bed_height(sea_pos.x, sea_pos.z)
	var wl_sea: float = float(app.worlds.cottage_ocean_material.get_shader_parameter("waterline_y"))
	stages["afterWalkIntoSea"] = {
		"feet": _bare(sea_pos),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"bedY": snappedf(bed_sea, 0.001),
		"waterlineY": snappedf(wl_sea, 0.001),
		"waterDepthM": snappedf(wl_sea - bed_sea, 0.001),
		"diveTargetY": -1.35,
		"diveTargetBelowBedM": snappedf(bed_sea - (-1.35), 0.001),
	}
	checks.sea = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM

	_phase_tag = "descend_to_neg1_35"
	var t_down0 := Time.get_ticks_msec()
	var down := await _descend(-1.35)
	var t_down_ms := Time.get_ticks_msec() - t_down0
	var down_pos: Vector3 = pilot.global_position
	var bed_down: float = app.worlds.sample_bed_height(down_pos.x, down_pos.z)
	stages["afterDescend"] = {
		"downReached": down,
		"elapsedMs": t_down_ms,
		"feet": _bare(down_pos),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"onFloor": pilot.is_on_floor(),
		"bedY": snappedf(bed_down, 0.001),
		"shortfallToTargetY": snappedf(down_pos.y - (-1.35), 0.001),
	}

	_phase_tag = "rise_to_surface"
	await _rise()
	await _pause(0.8)
	stages["afterRise"] = {
		"feet": _bare(pilot.global_position),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"blend": snappedf(reef.water_blend, 0.001),
	}

	_phase_tag = "return_to_shore"
	var t_back0 := Time.get_ticks_msec()
	var back := await _walk_player(4.5, 2.2, 0.65, 14.0)
	var t_back_ms := Time.get_ticks_msec() - t_back0
	var back_pos: Vector3 = pilot.global_position
	var final_xz := Vector2(back_pos.x, back_pos.z)
	var target_xz := Vector2(4.5, 2.2)

	# Read-only raycasts between stopped position and (4.5, 2.2) at knee & chest heights, plus vertical drop onto (4.5, 2.2)
	var ray_knee := _ray_probe(Vector3(back_pos.x, back_pos.y + 0.55, back_pos.z), Vector3(4.5, bed_start + 0.55, 2.2))
	var ray_chest := _ray_probe(Vector3(back_pos.x, back_pos.y + 1.05, back_pos.z), Vector3(4.5, bed_start + 1.05, 2.2))
	var ray_down_target := _ray_probe(Vector3(4.5, bed_start + 5.0, 2.2), Vector3(4.5, bed_start - 2.0, 2.2))
	var ray_down_dive := _ray_probe(Vector3(down_pos.x, down_pos.y + 0.5, down_pos.z), Vector3(down_pos.x, down_pos.y - 3.0, down_pos.z))

	stages["afterReturn"] = {
		"backReached": back,
		"elapsedMs": t_back_ms,
		"feet": _bare(back_pos),
		"eye": _bare(cam.global_position),
		"mode": pilot.water_mode,
		"onFloor": pilot.is_on_floor(),
		"onWall": pilot.is_on_wall(),
		"finalDistXZ": snappedf(final_xz.distance_to(target_xz), 0.0001),
		"radiusM": 0.65,
		"targetXZ": [4.5, 2.2],
	}

	_observing = false
	physics_frame.disconnect(_on_phys_observe)

	_data["shoreLoopDiag"] = {
		"targetXZ": [4.5, 2.2],
		"radiusM": 0.65,
		"downReached": down,
		"backReached": back,
		"finalFeet": _bare(back_pos),
		"finalDistXZ": snappedf(final_xz.distance_to(target_xz), 0.0001),
		"finalMode": pilot.water_mode,
	}
	_data["shoreTriage"] = {
		"stages": stages,
		"phaseCollisions": _phase_collisions,
		"rayProbes": {
			"returnKneeToTarget": ray_knee,
			"returnChestToTarget": ray_chest,
			"verticalAboveTarget4_5_2_2": ray_down_target,
			"verticalBelowDivePos": ray_down_dive,
		},
		"traceCount": _shore_trace.size(),
		"trace": _shore_trace,
	}
	checks.shoreLoop = down and back and pilot.water_mode == pilot.WaterMode.LAND
	_write_report()
	await _align_clean_logger_exit()
