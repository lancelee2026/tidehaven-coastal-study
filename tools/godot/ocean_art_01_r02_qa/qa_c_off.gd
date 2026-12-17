extends "../ocean_art_01/native.gd"
## TE-OCEAN-ART-01-R02 HOLD Independent QA-C (OFF):
## 1) Live startup binding audit under --no-ocean-art-01 (coastal_ocean.gdshader, s2b=1, oa=0, single ocean material)
## 2) Cross-variant non-empty isolated save compatibility:
##    Loads ON-written isolated slot.json via native KEY_F9 under OFF variant, verifies inventory/journal/boat/schema,
##    then runs native F5/F9 round-trip persistence under OFF.
## 3) Fixed-fixture (3.0, 9.5) shore-loop OFF verification (-1.35m, 0.65m, 14.0s, 8.5s walk-in, zero mid-route teleport).

const SHORE_START_XZ := Vector2(3.0, 9.5)
const SHORE_LOOK_X := 34.0
const WALK_IN_SEC := 8.5
const DIVE_TARGET_Y := -1.35
const RETURN_RADIUS_M := 0.65
const RETURN_TIMEOUT_SEC := 14.0

func _qa_count_ocean_scene_objects() -> Dictionary:
	var shader_meshes: Array[String] = []
	var plane_nodes: Array[String] = []
	var queue: Array[Node] = [app.worlds]
	while not queue.is_empty():
		var nd: Node = queue.pop_back()
		if nd is MeshInstance3D:
			var mi: MeshInstance3D = nd
			if mi.name == "CoastalOceanPlane":
				plane_nodes.append(str(mi.get_path()))
			var mat: Material = mi.material_override
			if mat is ShaderMaterial:
				var sm: ShaderMaterial = mat
				if sm.shader != null and sm.shader.resource_path.find("coastal_ocean") >= 0:
					shader_meshes.append("%s::%s" % [str(mi.get_path()), sm.shader.resource_path])
		for ch in nd.get_children():
			queue.append(ch)
	return {
		"coastalOceanMeshInstances": shader_meshes,
		"coastalOceanMeshCount": shader_meshes.size(),
		"coastalOceanPlaneNodes": plane_nodes,
		"coastalOceanPlaneCount": plane_nodes.size(),
		"lightingOceanMatIsSame": (app.lighting.ocean_mat == app.worlds.cottage_ocean_material),
	}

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
	if m.shaderResourcePath != "res://shaders/coastal_ocean.gdshader" or not bool(m.get("oceanArt01FlagOff", false)):
		errors.append("QA_C_OFF_VARIANT_MISMATCH")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - 0.0) > 0.001:
		errors.append("QA_C_OFF_WEIGHT_MISMATCH")
	if m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("QA_C_OFF_RUNTIME_MISMATCH")
	return errors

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
	_data["qaPhase"] = "QA-C-OFF"

	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	_data["liveStartupBindingOff"] = {
		"shaderResourcePath": sm.shader.resource_path if (sm != null and sm.shader != null) else "",
		"sceneMaterials": _qa_count_ocean_scene_objects(),
		"oceanS2bEnabled": bool(_data.manifest.get("oceanS2bEnabled", false)),
		"oceanArt01Enabled": bool(_data.manifest.get("oceanArt01Enabled", false)),
		"lifeArt02Enabled": app.get("life_art_02_enabled") == true,
		"lifeArt03Enabled": app.get("life_art_03_enabled") == true,
		"catG30Active": bool(_data.manifest.get("catG30Active", false)),
		"catClips": int(_data.manifest.get("catClips", 0)),
		"s2bWeight": _data.manifest.get("s2bWeight"),
		"oaWeight": _data.manifest.get("oaWeight"),
		"waveWeight": _data.manifest.get("waveWeight"),
	}
	checks.singleOceanMaterialOff = (_data.liveStartupBindingOff.sceneMaterials.coastalOceanMeshCount == 1 and _data.liveStartupBindingOff.sceneMaterials.coastalOceanPlaneCount == 0)

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	# Part 1: Cross-variant ON-saved -> OFF-loaded isolated save verification
	var slot_path: String = app.session_path
	var staged_exists := FileAccess.file_exists(slot_path)
	var staged_sha := FileAccess.get_sha256(slot_path) if staged_exists else ""
	var staged_state: Dictionary = _fixture_json(slot_path) if staged_exists else {}
	var boat_before: Dictionary = app.worlds.town.boat.snapshot()
	var cross_save := {
		"slotPath": slot_path,
		"stagedExists": staged_exists,
		"stagedSha256": staged_sha,
		"stagedSchema": str(staged_state.get("schema", "")),
		"stagedStory": str(staged_state.get("story", "")),
		"stagedDiveJournal": str(staged_state.get("diveJournal", "")),
	}
	if staged_exists:
		await _capture_mouse()
		await _tap(KEY_F9)
		await _pause(0.65)
		await _capture_mouse()
		var ab_cnt: int = app.inventory.get_count("reef_abalone")
		var co_cnt: int = app.inventory.get_count("reef_conch")
		var obs: Array = app.marine_journal.observed.duplicate()
		var boat_after_f9: Dictionary = app.worlds.town.boat.snapshot()
		var loaded_feet: Vector3 = pilot.global_position
		var loaded_mode: int = pilot.water_mode
		var after_f9_sha := FileAccess.get_sha256(slot_path)
		cross_save["afterF9Abalone"] = ab_cnt
		cross_save["afterF9Conch"] = co_cnt
		cross_save["afterF9Observed"] = obs
		cross_save["afterF9Feet"] = _bare(loaded_feet)
		cross_save["afterF9WaterMode"] = loaded_mode
		cross_save["afterF9SlotBytesUnchanged"] = (after_f9_sha == staged_sha)
		cross_save["afterF9BoatPreserved"] = (boat_before == boat_after_f9)
		cross_save["afterF9ShaderStillOff"] = (sm.shader.resource_path == "res://shaders/coastal_ocean.gdshader")
		checks.crossVariantOnSaveLoadedByOff = (
			ab_cnt >= 1
			and co_cnt >= 1
			and ("butterfly" in obs)
			and (after_f9_sha == staged_sha)
			and (boat_before == boat_after_f9)
			and str(staged_state.get("schema", "")) == "2.1.0"
			and str(staged_state.get("story", "")) == "g33b"
			and (sm.shader.resource_path == "res://shaders/coastal_ocean.gdshader")
		)
		# Round-trip F5 save + F9 reload under OFF
		await _tap(KEY_F5)
		await _pause(0.35)
		var after_off_f5_sha := FileAccess.get_sha256(slot_path)
		var off_f5_state: Dictionary = _fixture_json(slot_path)
		await _tap(KEY_F9)
		await _pause(0.55)
		var after_off_f9_sha := FileAccess.get_sha256(slot_path)
		cross_save["offRoundtripF5Sha256"] = after_off_f5_sha
		cross_save["offRoundtripF9BytesStable"] = (after_off_f9_sha == after_off_f5_sha)
		cross_save["offRoundtripSchema"] = str(off_f5_state.get("schema", ""))
		cross_save["offRoundtripAbalone"] = app.inventory.get_count("reef_abalone")
		cross_save["offRoundtripConch"] = app.inventory.get_count("reef_conch")
		cross_save["offRoundtripObserved"] = app.marine_journal.observed.duplicate()
		checks.offSaveReloadRoundtrip = (
			after_off_f9_sha == after_off_f5_sha
			and app.inventory.get_count("reef_abalone") == ab_cnt
			and app.inventory.get_count("reef_conch") == co_cnt
			and ("butterfly" in app.marine_journal.observed)
			and str(off_f5_state.get("schema", "")) == "2.1.0"
		)
	else:
		checks.crossVariantOnSaveLoadedByOff = false
		checks.offSaveReloadRoundtrip = false
	_data["crossVariantIsolatedSave"] = cross_save
	_write_report()

	# Part 2: Fixed-fixture (3.0, 9.5) shore-loop OFF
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
	await _align_clean_logger_exit()
