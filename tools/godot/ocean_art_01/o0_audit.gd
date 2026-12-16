extends "../life_art_01/marine.gd"
## TE-OCEAN-ART-01 O0/O2 real-player-camera SEA-V01..V09 optics audit, co-cause diagnosis,
## fixed-vantage resource attribution, and toggle/flag-isolation verification.

var _rec_active := false
var _rec_label := ""
var _rec_count := 0
var _rec_last_ms := 0
var _rec_interval_ms := 83 # ~12 fps


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	if args.has("--oa01-allow-native-diag"):
		# O0 single-variable FSR2 0.77 vs native 1.0 diagnostic ablation ONLY (never used on formal runs!)
		var kept: Array[String] = []
		for e: String in errors:
			if e == "DISPLAY_OR_SLOT_MISMATCH" or e.begins_with("INVALID_UPSAMPLING"):
				continue
			kept.append(e)
		errors = kept
		manifest["o0SingleVariableNativeDiag"] = true
	if _arg("--oa01-only", "all") == "flags":
		# Flag-isolation matrix intentionally turns off S2-B / LA01 / LA02 / LA03 / G34C to prove clean decoupling
		var kept_f: Array[String] = []
		for e: String in errors:
			if e in ["PROTECTED_ENV_OR_OCEAN_RUNTIME_MISMATCH", "LIFE_ART_SCOPE_OR_REQUIRED_BINDING_MISMATCH", "G34C_RUNTIME_MISMATCH", "LIFE_ART_01_FLAG_MISMATCH"]:
				continue
			kept_f.append(e)
		errors = kept_f
	manifest["oceanArt01FlagOff"] = args.has("--no-ocean-art-01")
	manifest["oceanS2bFlagOff"] = args.has("--no-ocean-s2b")
	manifest["lifeArt03FlagOff"] = args.has("--no-life-art-03")
	manifest["lifeArt02FlagOff"] = args.has("--no-life-art-02")
	manifest["lifeArt01FlagOff"] = args.has("--no-life-art-01")
	manifest["oceanS2bEnabled"] = (app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b))
	manifest["oceanArt01Enabled"] = (app.get("ocean_art_01_enabled") == true)
	manifest["lifeArt03Enabled"] = (app.get("life_art_03_enabled") == true)
	manifest["lifeArt02Enabled"] = (app.get("life_art_02_enabled") == true)
	var expect_oa01: bool = bool(manifest.get("g34cEnabled", false)) and bool(manifest["oceanS2bEnabled"]) and app.worlds.sea_art_a03_enabled and not args.has("--no-ocean-art-01")
	if bool(manifest["oceanArt01Enabled"]) != expect_oa01:
		errors.append("OCEAN_ART_01_FLAG_MISMATCH")
	var sm_chk: ShaderMaterial = app.worlds.cottage_ocean_material
	var oa_w: float = float(sm_chk.get_shader_parameter("oa01_optics_weight")) if sm_chk != null else -1.0
	var expect_w: float = 1.0 if expect_oa01 else 0.0
	if absf(oa_w - expect_w) > 0.001:
		errors.append("OCEAN_ART_01_UNIFORM_MISMATCH")
	var vp := app.get_viewport()
	if vp != null:
		manifest["viewportScaling3dMode"] = vp.scaling_3d_mode
		manifest["viewportScaling3dScale"] = snappedf(vp.scaling_3d_scale, 0.001)
		manifest["outputResolution"] = [int(vp.size.x), int(vp.size.y)]
		manifest["internalRenderResolution"] = [
			int(round(float(vp.size.x) * vp.scaling_3d_scale)),
			int(round(float(vp.size.y) * vp.scaling_3d_scale)),
		]
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration if app.worlds.sea_art_a03 != null else null
	marine = app.worlds.g34b_marine
	var tag: String = _arg("--oa01-tag", "o0")
	var only: String = _arg("--oa01-only", "all")
	var skip_clips: bool = OS.get_cmdline_user_args().has("--oa01-no-clips")
	_data["tag"] = tag
	_data["cameraClassification"] = "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE"

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _survey_move(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.6)

	_data["oceanAudit"] = _audit_ocean_and_dependencies()
	if only == "flags":
		_write_report()
		return

	var views_out: Dictionary = {}
	var v_list: Array = [
		{"id": "V01_surface_day", "weather": "day", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0), "clip": "v01_day", "clipSecs": 12.0},
		{"id": "V02_shallow_day", "weather": "day", "eye": Vector3(5.5, 4.2, 8.5), "look": Vector3(16.5, -0.4, 2.0), "clip": "v02_day", "clipSecs": 12.0},
		{"id": "V03_seabed_level_day", "weather": "day", "eye": Vector3(38.0, -1.65, 9.2), "look": Vector3(45.0, -2.05, 8.2), "clip": "", "clipSecs": 0.0},
		{"id": "V04_seabed_down_day", "weather": "day", "eye": Vector3(38.5, -1.60, 8.8), "look": Vector3(40.5, -3.20, 7.2), "clip": "", "clipSecs": 0.0},
		{"id": "V05_seabed_up_day", "weather": "day", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5), "clip": "v05_day", "clipSecs": 12.0},
		{"id": "V06_waterline_day", "weather": "day", "eye": Vector3(22.0, 0.04, 4.0), "look": Vector3(44.0, 0.02, -4.0), "clip": "", "clipSecs": 0.0},
		{"id": "V07_shore_rocks_day", "weather": "day", "eye": Vector3(6.2, 2.2, 3.8), "look": Vector3(11.8, 0.25, -4.2), "clip": "v07_day", "clipSecs": 10.0},
		{"id": "V08_boat_waterline_day", "weather": "day", "eye": Vector3.ZERO, "look": Vector3.ZERO, "clip": "", "clipSecs": 0.0, "boat": true},
		{"id": "V09_cottage_window_day", "weather": "day", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5), "clip": "", "clipSecs": 0.0},
		{"id": "V09_cottage_window_night", "weather": "night", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5), "clip": "", "clipSecs": 0.0},
		{"id": "V01_surface_night", "weather": "night", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0), "clip": "", "clipSecs": 0.0},
		{"id": "V05_seabed_up_night", "weather": "night", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5), "clip": "v05_night", "clipSecs": 10.0},
	]
	if only == "core":
		v_list = v_list.filter(func(x): return x["id"] in ["V01_surface_day", "V02_shallow_day", "V05_seabed_up_day", "V05_seabed_up_night"])

	var cur_weather := "day"
	for v: Dictionary in v_list:
		var vid: String = str(v["id"])
		var w: String = str(v["weather"])
		if w != cur_weather:
			app.lighting.set_weather(w)
			app.worlds.set_hearth_enabled(w == "night")
			cur_weather = w
			await _pause(1.2)
		var eye: Vector3 = v["eye"]
		var look: Vector3 = v["look"]
		if bool(v.get("boat", false)):
			if app.worlds.town != null and app.worlds.town.boat != null:
				var bp: Vector3 = app.worlds.town.boat.anchor
				eye = bp + Vector3(-2.6, 1.6, 2.6)
				look = bp + Vector3(0.4, 0.1, 0.0)
			else:
				continue
		_set_marker("oa01_%s_%s" % [tag, vid])
		await _survey_move(eye, look)
		await _pause(0.85)
		var meta: Dictionary = _camera_meta(vid)
		meta["weather"] = w
		meta["renderCounters"] = _counters()
		meta["oceanUniformsSnapshot"] = _ocean_uniforms()
		if vid == "V03_seabed_level_day":
			_data["v03UnderwaterEnv"] = _audit_underwater_env()
		var photo_name := "%s_%s" % [vid, tag]
		var photo_ok: bool = await _photo(photo_name)
		meta["photo"] = photo_name + ".jpg"
		meta["photoSaved"] = photo_ok
		var clip_name: String = str(v["clip"])
		var clip_secs: float = float(v["clipSecs"])
		if not skip_clips and not clip_name.is_empty() and clip_secs > 0.0:
			var full_clip := "clip_%s_%s" % [clip_name, tag]
			_start_clip(full_clip, 83)
			await _pause(clip_secs)
			var frames: int = _stop_clip()
			meta["clipLabel"] = full_clip
			meta["clipFrames"] = frames
			meta["clipSecs"] = clip_secs
		views_out[vid] = meta

	# Restore day weather before exit
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	_data["vantages"] = views_out
	_write_report()


func _ocean_uniforms() -> Dictionary:
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	if sm == null:
		return {}
	var keys := [
		"s2b_optics_weight", "s2b_fft_weight", "s2b_fft_cascades",
		"oa01_optics_weight", "a01_art_weight", "a03_surf_weight",
		"g24_surf_enabled", "a03_cove_rock_count",
		"waterline_y", "swell", "storm", "sunlight", "sea_roughness", "fog_extinction",
		"boat_wave_clock_enabled", "boat_wave_clock",
	]
	var out := {"shaderPath": sm.shader.resource_path if sm.shader != null else ""}
	for k: String in keys:
		var val = sm.get_shader_parameter(k)
		if val is float:
			out[k] = snappedf(val, 0.0001)
		else:
			out[k] = val
	var scales = sm.get_shader_parameter("s2b_fft_map_scales")
	if scales is Array or scales is PackedVector4Array:
		var arr := []
		for sc in scales:
			if sc is Vector4:
				arr.append([snappedf(sc.x, 0.0001), snappedf(sc.y, 0.0001), snappedf(sc.z, 0.0001), snappedf(sc.w, 0.0001)])
		out["s2b_fft_map_scales"] = arr
	return out


func _audit_underwater_env() -> Dictionary:
	var env: Environment = reef.underwater_env if reef != null else null
	if env == null:
		return {"present": false}
	return {
		"present": true,
		"waterBlend": snappedf(float(reef.water_blend), 0.001),
		"fogEnabled": env.fog_enabled,
		"fogDensity": snappedf(env.fog_density, 0.0001),
		"fogLightEnergy": snappedf(env.fog_light_energy, 0.001),
		"fogLightColor": [snappedf(env.fog_light_color.r, 0.001), snappedf(env.fog_light_color.g, 0.001), snappedf(env.fog_light_color.b, 0.001)],
		"ambientSource": env.ambient_light_source,
		"ambientEnergy": snappedf(env.ambient_light_energy, 0.001),
		"ambientSkyContrib": snappedf(env.ambient_light_sky_contribution, 0.001),
		"ambientColor": [snappedf(env.ambient_light_color.r, 0.001), snappedf(env.ambient_light_color.g, 0.001), snappedf(env.ambient_light_color.b, 0.001)],
		"tonemapExposure": snappedf(env.tonemap_exposure, 0.001),
		"tonemapMode": env.tonemap_mode,
	}


func _audit_ocean_and_dependencies() -> Dictionary:
	var s2b = app.worlds.ocean_s2b
	var a02 = app.worlds.sea_art_a02
	var a03 = app.worlds.sea_art_a03
	var g26 = app.worlds.reef_habitat
	var g25 = app.worlds.sea_life
	var ocean_mesh: MeshInstance3D = app.worlds.ocean_mesh
	var mesh_info := {}
	if ocean_mesh != null and ocean_mesh.mesh != null:
		var arrays := ocean_mesh.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idxs: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		mesh_info = {
			"name": ocean_mesh.name,
			"vertices": verts.size(),
			"triangles": idxs.size() / 3,
			"visible": ocean_mesh.visible,
			"renderPriority": app.worlds.cottage_ocean_material.render_priority if app.worlds.cottage_ocean_material != null else 0,
		}
	# Audit specimen/ecology shader coverage for V03/V04 co-cause diagnosis
	var reef_mat_summary := {}
	if reef != null and reef.ecology != null:
		for ch in reef.ecology.get_children():
			if ch is MeshInstance3D and ch.visible:
				var mat = ch.material_override if ch.material_override != null else (ch.mesh.surface_get_material(0) if ch.mesh != null and ch.mesh.get_surface_count() > 0 else null)
				var spath: String = "none"
				if mat is ShaderMaterial and mat.shader != null:
					spath = str(mat.shader.resource_path)
				elif mat != null:
					spath = str(mat.get_class())
				reef_mat_summary[spath] = int(reef_mat_summary.get(spath, 0)) + 1
	return {
		"oceanMesh": mesh_info,
		"oceanUniforms": _ocean_uniforms(),
		"oceanS2B": s2b.get_diagnostics() if (s2b != null and is_instance_valid(s2b)) else {"present": false},
		"seaArtA03": a03.summary.duplicate(true) if (a03 != null and is_instance_valid(a03) and a03.get("summary") is Dictionary) else {},
		"seaArtA02La03": {
			"mounted": a02 != null and is_instance_valid(a02),
			"la03Enabled": (a02.get("life_art_03_enabled") == true) if (a02 != null and is_instance_valid(a02)) else false,
			"la03ReefGrounded": bool(a02.summary.get("la03ReefGrounded", false)) if (a02 != null and is_instance_valid(a02)) else false,
			"seagrassMeadowTufts": int(a02.summary.get("seagrassMeadowTufts", 0)) if (a02 != null and is_instance_valid(a02)) else 0,
		},
		"la01Bound": a03.get("life_art_01_bound") if (a03 != null and is_instance_valid(a03) and a03.get("life_art_01_bound") != null) else {},
		"la02Status": {
			"enabled": (app.get("life_art_02_enabled") == true),
			"g26RockCachedCells": int(g26.get_status().get("la02RockCachedCells", 0)) if (g26 != null and is_instance_valid(g26)) else 0,
			"g25Turtles": g25.get_status().get("turtles", {}) if (g25 != null and is_instance_valid(g25)) else {},
		},
		"ecologyVisibleShaderCounts": reef_mat_summary,
	}


func _start_clip(label: String, interval_ms := 83) -> void:
	_rec_label = label
	_rec_count = 0
	_rec_last_ms = 0
	_rec_interval_ms = interval_ms
	_rec_active = true
	RenderingServer.frame_post_draw.connect(_on_clip_frame)


func _stop_clip() -> int:
	_rec_active = false
	if RenderingServer.frame_post_draw.is_connected(_on_clip_frame):
		RenderingServer.frame_post_draw.disconnect(_on_clip_frame)
	return _rec_count


func _on_clip_frame() -> void:
	var now: int = Time.get_ticks_msec()
	if not _rec_active or now - _rec_last_ms < _rec_interval_ms:
		return
	_rec_last_ms = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("%s-%04d.jpg" % [_rec_label, _rec_count]), 0.82) == OK:
		_rec_count += 1


func _camera_meta(mode: String) -> Dictionary:
	var env: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.position = cam.global_position
	q.collision_mask = 1 | 2
	q.collide_with_areas = false
	q.exclude = [pilot.get_rid()]
	var inside_hits: Array = space.intersect_point(q, 4) if space != null else []
	return {
		"mode": mode,
		"classification": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"underwaterEnv": cam.environment == reef.underwater_env,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"fov": cam.fov,
		"weather": app.lighting.current_weather,
		"exposure": env.tonemap_exposure,
		"solar": stream._solar,
		"depth": snappedf(maxf(0.0, reef.waterline() - cam.global_position.y), 0.001),
		"cameraInsideCollider": not inside_hits.is_empty(),
	}
