extends "../ocean_art_01/native.gd"
## TE-OCEAN-ART-01-R02 HOLD Independent QA-C (ON):
## 1) Tight-phase visual pair verification (R02 ON vs R01 ON, NO interleaved 8s clip):
##    - V01_surface_day & V05_seabed_up_day (primary representative pairs)
##    - Boundary checks: V06_waterline_meniscus, V01_overcast_transition, V07_shore_foam, V08_hull_collar
## 2) Fixed-fixture (3.0, 9.5) shore-loop ON verification (-1.35m, 0.65m, 14.0s, 8.5s walk-in, zero mid-route teleport)
## 3) Native reef gameplay (abalone, conch, butterfly, journal) + non-empty isolated F5/F9 save ON
##    (leaving slot.json populated for cross-variant OFF load verification in qa_c_off.gd).

const EXPECTED_R01_SHA256 := "4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35"
const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

const ALL_PARAMS := [
	"heights", "ripples", "survey", "outside_bed_y", "reef_seam_x",
	"boat_wave_clock_enabled", "boat_wave_clock", "boat_hull_y", "boat_hull_inverse", "dry_hull",
	"waterline_y", "swell", "storm", "sunlight", "sea_roughness", "fog_extinction",
	"wind", "sun_direction", "sky_zenith", "sky_horizon", "sun_color", "fog_color",
	"g24_surf_enabled", "g24_cove_bounds", "a01_art_weight", "a03_surf_weight",
	"a03_cove_rocks", "a03_cove_rock_count", "s2b_optics_weight", "s2b_fft_weight",
	"s2b_fft_cascades", "s2b_fft_map_scales", "s2b_fft_displacements", "s2b_fft_normals",
]

var _qa_prod_shader: Shader = null
var _qa_ref_shader: Shader = null
var _qa_ref_sha := ""

static func _qa_sha256_bytes(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	if sm != null and sm.shader != null:
		_qa_prod_shader = sm.shader
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	var ref_path := _arg("--qa-ref-shader", "")
	if ref_path.is_empty() or not FileAccess.file_exists(ref_path):
		errors.append("QA_C_REF_MISSING")
	else:
		var raw := FileAccess.get_file_as_bytes(ref_path)
		_qa_ref_sha = _qa_sha256_bytes(raw)
		if _qa_ref_sha != EXPECTED_R01_SHA256:
			errors.append("QA_C_REF_SHA_MISMATCH")
		else:
			_qa_ref_shader = Shader.new()
			_qa_ref_shader.code = raw.get_string_from_utf8()
	if m.shaderResourcePath != "res://shaders/coastal_ocean_oa01.gdshader" or m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("QA_C_ON_RUNTIME_MISMATCH")
	return errors

func _swap_qa_shader(use_ref: bool) -> void:
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var saved := {}
	for k: String in ALL_PARAMS:
		var v = sm.get_shader_parameter(k)
		if v != null:
			saved[k] = v
	sm.shader = _qa_ref_shader if use_ref else _qa_prod_shader
	sm.set_shader_parameter("oa01_optics_weight", 1.0)
	for k: String in saved.keys():
		sm.set_shader_parameter(k, saved[k])

func _place_vantage(eye: Vector3, look: Vector3) -> void:
	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	var wl: float = float(app.worlds.cottage_ocean_material.get_shader_parameter("waterline_y"))
	var eh: float = 0.66 if eye.y < wl + 1.2 else 1.6
	pilot.place_at_look(eye, look, eh)
	if eye.y < wl - 0.15:
		pilot.water_mode = pilot.WaterMode.SUBMERGED
		pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	elif eye.y < wl + 1.2:
		pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
		pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	else:
		pilot.water_mode = pilot.WaterMode.LAND
		pilot.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	for _i in 6:
		await process_frame

func _snap_vantage_side(vid: String, weather: String, side: String) -> Dictionary:
	var s2b = app.worlds.ocean_s2b
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var fname := "%s_%s" % [vid, side]
	var saved_ok: bool = await _photo(fname)
	var s2b_d: Dictionary = s2b.get_diagnostics() if (s2b != null and is_instance_valid(s2b)) else {}
	return {
		"side": side,
		"weather": weather,
		"clock": s2b_d.get("contract", {}).get("surfaceClock", null),
		"shaderPath": sm.shader.resource_path if (sm != null and sm.shader != null) else "",
		"oaWeight": sm.get_shader_parameter("oa01_optics_weight"),
		"s2bWeight": sm.get_shader_parameter("s2b_optics_weight"),
		"a01ArtWeight": sm.get_shader_parameter("a01_art_weight"),
		"storm": sm.get_shader_parameter("storm"),
		"sunlight": sm.get_shader_parameter("sunlight"),
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"waterBlend": snappedf(reef.water_blend, 0.001),
		"underwaterEnvStrict": (cam.environment != null and reef.underwater_env != null and cam.environment == reef.underwater_env),
		"counters": _counters(),
		"photo": fname + ".jpg",
		"photoSaved": saved_ok,
	}

func _precheck_shore(sx: float, sz: float) -> Dictionary:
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
	_data["qaPhase"] = "QA-C-ON"
	_data["refSha256"] = _qa_ref_sha
	_data["cameraClassification"] = "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE"

	# Part 1: Tight-phase visual pairs (R02 ON vs R01 ON, back-to-back ~0.06-0.12s, zero 8s clip gap)
	var boat_eye := Vector3(14.66, 1.65, -21.2)
	var boat_look := Vector3(17.66, 0.10, -23.8)
	if app.worlds.town != null and app.worlds.town.boat != null:
		var bp: Vector3 = app.worlds.town.boat.anchor
		boat_eye = bp + Vector3(-2.6, 1.6, 2.6)
		boat_look = bp + Vector3(0.4, 0.1, 0.0)

	var v_list: Array = [
		{"id": "V01_surface_day", "weather": "day", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0)},
		{"id": "V05_seabed_up_day", "weather": "day", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5)},
		{"id": "V06_waterline_meniscus", "weather": "day", "eye": Vector3(22.0, 0.04, 4.0), "look": Vector3(44.0, 0.02, -4.0)},
		{"id": "V07_shore_foam_day", "weather": "day", "eye": Vector3(6.2, 2.2, 3.8), "look": Vector3(11.8, 0.25, -4.2)},
		{"id": "V08_hull_collar_day", "weather": "day", "eye": boat_eye, "look": boat_look},
		{"id": "V01_overcast_transition", "weather": "overcast", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0)},
	]

	var cur_w := ""
	var visual_pairs := {}
	for v: Dictionary in v_list:
		var vid: String = str(v["id"])
		var w: String = str(v["weather"])
		if w != cur_w:
			app.lighting.set_weather(w)
			app.worlds.set_hearth_enabled(false)
			cur_w = w
			await _pause(0.6)
		_swap_qa_shader(false)
		await _place_vantage(v["eye"], v["look"])
		await _pause(0.45)
		var m_r02 := await _snap_vantage_side(vid, w, "r02_on")
		# Immediate in-place swap to R01 ON (wait just 3 frames for render pipeline settle)
		_swap_qa_shader(true)
		for _i in 3:
			await process_frame
		var m_r01 := await _snap_vantage_side(vid, w, "r01_on")
		visual_pairs[vid] = {"r02_on": m_r02, "r01_on": m_r01}

	_swap_qa_shader(false)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	pilot.set_physics_process(true)
	pilot.set_process_unhandled_input(true)
	_data["visualPairs"] = visual_pairs
	checks.allVisualPhotosSaved = visual_pairs.values().all(func(p): return bool(p.r02_on.photoSaved) and bool(p.r01_on.photoSaved))
	_write_report()

	# Part 2: Fixed-fixture (3.0, 9.5) shore-loop ON (strict original -1.35m / 0.65m / 14s / 8.5s / zero mid-route teleport)
	var pre := _precheck_shore(SHORE_START_XZ.x, SHORE_START_XZ.y)
	_data["shoreFixturePrecheck"] = pre
	checks.shoreFixturePrecheck = bool(pre.precheckOk)

	var y0: float = float(pre.bedStartY) + 0.12
	pilot.place_at_look(Vector3(SHORE_START_XZ.x, y0 + 1.6, SHORE_START_XZ.y), Vector3(SHORE_LOOK_X, y0 + 0.4, SHORE_START_XZ.y), 1.6)
	await _capture_mouse()
	await _pause(0.65)
	var settled: Vector3 = pilot.global_position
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

	_data["shoreLoopResult"] = {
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

	# Part 3: Native reef gameplay + non-empty isolated F5/F9 save under ON
	await _surface_fixture(42.0, 10.0)
	checks.nativeDiveReef = await _descend(-1.35)
	await _equip()
	_data["reefEntryLeg"] = await _swim_leg(OA01_REEF_START, 0.55, 13.0)
	checks.reefReady = _data.reefEntryLeg.arrived and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if checks.reefReady:
		var b_before: Dictionary = app.worlds.town.boat.snapshot()
		await _tap(KEY_F)
		var torch_on: bool = pilot.held_torch_on
		await _tap(KEY_F)
		checks.torch = torch_on and not pilot.held_torch_on
		await _controls_and_save()
		var b_after: Dictionary = app.worlds.town.boat.snapshot()
		checks.boatPreserved = (b_before == b_after)
		_data["boatBeforeAfter"] = [b_before, b_after]
		_data["onIsolatedSlotPath"] = app.session_path
		_data["onIsolatedSlotSha256"] = FileAccess.get_sha256(app.session_path)
	_write_report()
	await _align_clean_logger_exit()
