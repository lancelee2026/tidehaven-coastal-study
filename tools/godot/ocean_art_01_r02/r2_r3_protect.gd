extends "../ocean_art_01/native.gd"
## TE-OCEAN-ART-01-R02 R2+R3 protection & fixed-fixture shore-loop verification:
## - Fixed R3 shore-loop at rock-free open sandy beach (3.0, 9.5), pre-checked with raycast +
##   capsule clearance + seabed depth at swim-out point, keeping exact -1.35 m dive target,
##   0.65 m return radius, 14.0 s return timeout, and zero mid-route teleport.
## - On protect-on: also runs V06 3/3 waterline crossings, V08 boat lifecycle + dry_hull,
##   FFT far-town pause/sea resume, and isolated non-empty save F5/F9 + boat/cat preservation.
## - On protect-off: runs paired R3 shore-loop + verifies real OFF variant & LA01/02/03 retention.

const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

var _qa_route: Array = []
var _qa_next := 0
var _qa_capturing := false

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	var exp_path := "res://shaders/coastal_ocean.gdshader" if bool(m.get("oceanArt01FlagOff", false)) else "res://shaders/coastal_ocean_oa01.gdshader"
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha or m.shaderResourcePath != exp_path:
		errors.append("R02_PROTECT_RUNTIME")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - (0.0 if m.oceanArt01FlagOff else 1.0)) > 0.001:
		errors.append("R02_PROTECT_MATERIAL")
	return errors

func _precheck_shore_fixture(sx: float, sz: float) -> Dictionary:
	var bed_start: float = app.worlds.sample_bed_height(sx, sz)
	var bed_sea31: float = app.worlds.sample_bed_height(31.0, sz)
	var wl: float = float(app.worlds.cottage_ocean_material.get_shader_parameter("waterline_y"))
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var q_down := PhysicsRayQueryParameters3D.create(Vector3(sx, bed_start + 5.0, sz), Vector3(sx, bed_start - 2.0, sz))
	q_down.exclude = [pilot.get_rid()]
	var hit_down: Dictionary = space.intersect_ray(q_down)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.68
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = cap
	sq.transform = Transform3D(Basis.IDENTITY, Vector3(sx, bed_start + 0.96, sz))
	sq.exclude = [pilot.get_rid()]
	var cap_hits: Array = space.intersect_shape(sq, 8)
	var hit_names: Array[String] = []
	for h in cap_hits:
		var obj = h.get("collider")
		hit_names.append(str(obj.get_path()) if (obj is Node) else str(obj))
	var down_col = hit_down.get("collider")
	var down_pos: Vector3 = hit_down.get("position", Vector3.ZERO)
	var down_clear := (not hit_down.is_empty()) and absf(down_pos.y - bed_start) < 0.25
	return {
		"startXZ": [sx, sz],
		"bedStartY": snappedf(bed_start, 0.001),
		"waterlineY": snappedf(wl, 0.001),
		"dryClearanceAboveWaterM": snappedf(bed_start - wl, 0.001),
		"bedAtX31Y": snappedf(bed_sea31, 0.001),
		"diveTargetY": DIVE_TARGET_Y,
		"seabedClearanceBelowDiveTargetAtX31M": snappedf(DIVE_TARGET_Y - bed_sea31, 0.001),
		"verticalRayHitY": snappedf(down_pos.y, 0.001) if not hit_down.is_empty() else null,
		"verticalRayCollider": str(down_col.get_path()) if (down_col is Node) else "",
		"capsuleOverlapCount": cap_hits.size(),
		"capsuleOverlapColliders": hit_names,
		"precheckOk": (bed_start > wl + 0.05) and down_clear and cap_hits.is_empty() and (bed_sea31 < DIVE_TARGET_Y - 0.15),
	}

func _crossing_frame() -> void:
	if not _qa_capturing:
		return
	var t := Time.get_ticks_msec()
	if t >= _qa_next:
		_qa_next = t + 110
		_qa_route.append({
			"t": t,
			"feet": _bare(pilot.global_position),
			"eye": _bare(cam.global_position),
			"blend": snappedf(reef.water_blend, 0.001),
			"underNonNull": (cam.environment != null and reef.underwater_env != null and cam.environment == reef.underwater_env),
			"mode": pilot.water_mode,
			"riding": pilot.boat_riding,
			"camera": root.get_camera_3d() == pilot.camera,
		})

func _align_clean_logger_exit() -> void:
	if not _expected_telemetry:
		return
	var deadline := Time.get_ticks_msec() + 5500
	while Time.get_ticks_msec() < deadline:
		var h: Dictionary = _host_now()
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
	_data["r02ProtectMode"] = tag
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	_data["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	_data["laProtection"] = {
		"lifeArt02Enabled": app.get("life_art_02_enabled") == true,
		"lifeArt03Enabled": app.get("life_art_03_enabled") == true,
		"catClips": int(_data.manifest.get("catClips", 0)),
		"catG30Active": bool(_data.manifest.get("catG30Active", false)),
	}
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	var precheck := _precheck_shore_fixture(SHORE_START_XZ.x, SHORE_START_XZ.y)
	_data["r3ShoreFixturePrecheck"] = precheck
	checks.shoreFixturePrecheck = bool(precheck.precheckOk)

	var y0: float = float(precheck.bedStartY) + 0.12
	pilot.place_at_look(Vector3(SHORE_START_XZ.x, y0 + 1.6, SHORE_START_XZ.y), Vector3(SHORE_LOOK_X, y0 + 0.4, SHORE_START_XZ.y), 1.6)
	await _capture_mouse()
	await _pause(0.65)
	var settled: Vector3 = pilot.global_position
	_data["shoreBoatFrames"] = _qa_route
	_qa_capturing = true
	RenderingServer.frame_post_draw.connect(_crossing_frame)

	checks.dryStart = pilot.water_mode == pilot.WaterMode.LAND
	await _hold(KEY_W, WALK_IN_SEC)
	var sea_pos: Vector3 = pilot.global_position
	checks.sea = pilot.water_mode == pilot.WaterMode.SURFACE_SWIM

	var down := await _descend(DIVE_TARGET_Y)
	var down_pos: Vector3 = pilot.global_position
	checks.shoreDiveDown = down

	await _rise()
	await _pause(0.8)
	var rise_pos: Vector3 = pilot.global_position

	var back := await _walk_player(SHORE_START_XZ.x, SHORE_START_XZ.y, RETURN_RADIUS_M, RETURN_TIMEOUT_SEC)
	var back_pos: Vector3 = pilot.global_position
	var final_dist := Vector2(back_pos.x, back_pos.z).distance_to(SHORE_START_XZ)
	checks.shoreReturnBack = back and pilot.water_mode == pilot.WaterMode.LAND
	checks.shoreLoopR02Fixture = down and back and pilot.water_mode == pilot.WaterMode.LAND

	_data["r3ShoreLoopResult"] = {
		"startXZ": [SHORE_START_XZ.x, SHORE_START_XZ.y],
		"walkInSec": WALK_IN_SEC,
		"diveTargetY": DIVE_TARGET_Y,
		"radiusM": RETURN_RADIUS_M,
		"returnTimeoutSec": RETURN_TIMEOUT_SEC,
		"settledFeet": _bare(settled),
		"settleDispXZ": snappedf(Vector2(settled.x, settled.z).distance_to(SHORE_START_XZ), 0.0001),
		"afterWalkInFeet": _bare(sea_pos),
		"afterWalkInBedY": snappedf(app.worlds.sample_bed_height(sea_pos.x, sea_pos.z), 0.001),
		"downReached": down,
		"afterDownFeet": _bare(down_pos),
		"afterDownMode": pilot.water_mode,
		"afterRiseFeet": _bare(rise_pos),
		"afterRiseMode": pilot.water_mode,
		"backReached": back,
		"finalFeet": _bare(back_pos),
		"finalDistXZ": snappedf(final_dist, 0.0001),
		"finalMode": pilot.water_mode,
	}
	_write_report()

	if tag == "on":
		await _oa01_v06_waterline_crossings()
		_write_report()
		await _oa01_v08_boat_lifecycle()
		_qa_capturing = false
		RenderingServer.frame_post_draw.disconnect(_crossing_frame)
		_write_report()
		await _oa01_fft_pause_resume_lifecycle()
		_write_report()
		# Isolated non-empty save F5/F9 + boat preservation
		var b_before: Dictionary = app.worlds.town.boat.snapshot()
		await _controls_and_save()
		var b_after: Dictionary = app.worlds.town.boat.snapshot()
		checks.boatPreservedAcrossSave = (b_before == b_after)
		_data["boatSaveCheck"] = {"before": b_before, "after": b_after}
		_write_report()
	else:
		_qa_capturing = false
		RenderingServer.frame_post_draw.disconnect(_crossing_frame)
		_write_report()

	await _align_clean_logger_exit()
