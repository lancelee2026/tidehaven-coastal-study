extends "../ocean_art_01/native.gd"
## TE-OCEAN-ART-01-R02 R1 fixed-vantage V01 short attribution:
##   Process 1 (r1-ho) : H (historical 8848c1f2) -> O (R02 candidate OFF: res://shaders/coastal_ocean.gdshader)
##   Process 2 (r1-cnc): C1 (R01 26b08b63 ON) -> N (R02 candidate ON: res://shaders/coastal_ocean_oa01.gdshader) -> C2 (R01 26b08b63 ON)
## Each segment isolates 3.0s warmup outside the 12.2s steady-state window.

const EXPECTED_HIST_SHA256 := "13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f"
const EXPECTED_R01_SHA256 := "4f4a35b4630d2b5df46cc2fc76a5f59b8bf958de62c0a75deec84f7a848beb35"

const ALL_PARAMS := [
	"heights", "ripples", "survey", "outside_bed_y", "reef_seam_x",
	"boat_wave_clock_enabled", "boat_wave_clock", "boat_hull_y", "boat_hull_inverse", "dry_hull",
	"waterline_y", "swell", "storm", "sunlight", "sea_roughness", "fog_extinction",
	"wind", "sun_direction", "sky_zenith", "sky_horizon", "sun_color", "fog_color",
	"g24_surf_enabled", "g24_cove_bounds", "a01_art_weight", "a03_surf_weight",
	"a03_cove_rocks", "a03_cove_rock_count", "s2b_optics_weight", "s2b_fft_weight",
	"s2b_fft_cascades", "s2b_fft_map_scales", "s2b_fft_displacements", "s2b_fft_normals",
]

var _prod_shader: Shader = null
var _ref_shader: Shader = null
var _ref_sha := ""
var _prod_path := ""
var _qa_last_thermal := 0
var _warmup_buf: Array[float] = []
var _warmup_prev_us := 0
var _warmup_active := false

static func _sha256_bytes(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var r1_mode := _arg("--r02-r1-mode", "")
	var prod_sha := _arg("--g32-source", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	if sm != null and sm.shader != null:
		_prod_shader = sm.shader
		_prod_path = sm.shader.resource_path
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = _prod_path
	m["r02R1Mode"] = r1_mode

	var ref_path := _arg("--r02-ref-shader", "")
	if ref_path.is_empty() or not FileAccess.file_exists(ref_path):
		errors.append("R02_REF_SHADER_MISSING")
	else:
		var raw := FileAccess.get_file_as_bytes(ref_path)
		_ref_sha = _sha256_bytes(raw)
		var expect_sha := EXPECTED_HIST_SHA256 if r1_mode == "ho" else EXPECTED_R01_SHA256
		if _ref_sha != expect_sha:
			errors.append("R02_REF_SHA_MISMATCH")
		else:
			_ref_shader = Shader.new()
			_ref_shader.code = raw.get_string_from_utf8()

	if r1_mode == "ho":
		if _prod_path != "res://shaders/coastal_ocean.gdshader" or not bool(m.get("oceanArt01FlagOff", false)):
			errors.append("R02_HO_VARIANT_MISMATCH")
	elif r1_mode == "cnc":
		if _prod_path != "res://shaders/coastal_ocean_oa01.gdshader" or bool(m.get("oceanArt01FlagOff", false)):
			errors.append("R02_CNC_VARIANT_MISMATCH")
	else:
		errors.append("R02_INVALID_R1_MODE")

	if m.currentWorld != "town" or m.internalRenderResolution != [1478, 832] or m.productionSourceSha != prod_sha:
		errors.append("R02_R1_RUNTIME")
	return errors

func _check_abort() -> void:
	if _expected_telemetry and Time.get_ticks_msec() >= _qa_last_thermal + 1000:
		_qa_last_thermal = Time.get_ticks_msec()
		var h: Dictionary = _host_now()
		if h.get("thermalState", "") not in ["nominal", "fair"] or h.get("pmsetThermWarn") != false:
			_stop = "R02_HOST_THERMAL"
	super._check_abort()

func _on_warmup_frame() -> void:
	if not _warmup_active:
		return
	var now_us := Time.get_ticks_usec()
	if _warmup_prev_us > 0:
		_warmup_buf.append(float(now_us - _warmup_prev_us) * 0.001)
	_warmup_prev_us = now_us

func _bind_variant(tag: String) -> Dictionary:
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var saved := {}
	for k: String in ALL_PARAMS:
		var v = sm.get_shader_parameter(k)
		if v != null:
			saved[k] = v
	var use_ref := tag in ["H", "C"]
	var target: Shader = _ref_shader if use_ref else _prod_shader
	var t0_us := Time.get_ticks_usec()
	sm.shader = target
	if tag == "H":
		sm.set_shader_parameter("oa01_optics_weight", null)
	elif tag == "O":
		sm.set_shader_parameter("oa01_optics_weight", 0.0)
	else:
		sm.set_shader_parameter("oa01_optics_weight", 1.0)
	for k: String in saved.keys():
		sm.set_shader_parameter(k, saved[k])
	var assign_us := Time.get_ticks_usec() - t0_us

	var ulist := target.get_shader_uniform_list()
	var unames := {}
	for u in ulist:
		if u is Dictionary and u.has("name"):
			unames[str(u["name"])] = true
	var has_oa01 := unames.has("oa01_optics_weight")
	var tex_ok := (
		sm.get_shader_parameter("heights") != null
		and sm.get_shader_parameter("ripples") != null
		and sm.get_shader_parameter("s2b_fft_displacements") != null
		and sm.get_shader_parameter("s2b_fft_normals") != null
	)
	var s2b_w := float(sm.get_shader_parameter("s2b_optics_weight"))
	var fft_w := float(sm.get_shader_parameter("s2b_fft_weight"))
	var fft_c := int(sm.get_shader_parameter("s2b_fft_cascades"))
	var oa_raw = sm.get_shader_parameter("oa01_optics_weight")
	var ok := (
		sm.shader == target
		and tex_ok
		and absf(s2b_w - 1.0) < 0.001
		and absf(fft_w - 1.0) < 0.001
		and fft_c == 2
		and (
			(tag == "H" and not has_oa01)
			or (tag == "O" and target.resource_path == "res://shaders/coastal_ocean.gdshader" and absf(float(oa_raw) - 0.0) < 0.001)
			or (tag == "C" and has_oa01 and absf(float(oa_raw) - 1.0) < 0.001)
			or (tag == "N" and target.resource_path == "res://shaders/coastal_ocean_oa01.gdshader" and absf(float(oa_raw) - 1.0) < 0.001)
		)
	)
	return {
		"tag": tag,
		"shaderResourcePath": target.resource_path,
		"refSha256": _ref_sha if use_ref else "",
		"assignUs": assign_us,
		"reboundParamCount": saved.size(),
		"shaderUniformCount": unames.size(),
		"hasOa01Uniform": has_oa01,
		"oa01OpticsWeight": oa_raw,
		"s2bOpticsWeight": s2b_w,
		"s2bFftWeight": fft_w,
		"s2bFftCascades": fft_c,
		"texturesBound": tex_ok,
		"verified": ok,
	}

func _snapshot_state() -> Dictionary:
	var s2b = app.worlds.ocean_s2b
	var s2b_diag: Dictionary = s2b.get_diagnostics() if (s2b != null and is_instance_valid(s2b)) else {}
	var c: Dictionary = _counters()
	return {
		"unixSec": Time.get_unix_time_from_system(),
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"weather": app.lighting.current_weather,
		"hearth": app.worlds.hearth_enabled,
		"focused": root.has_focus(),
		"menu": app.life_ui.any_panel_open(),
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"catState": cat.state if cat != null else "",
		"waterMode": pilot.water_mode,
		"chunkActive": stream.active.size(),
		"chunkVisible": stream.visible_tiles_count,
		"chunkLoads": stream.loads,
		"chunkReleases": stream.releases,
		"fftDispatch": int(s2b_diag.get("dispatchCount", 0)),
		"fftPaused": bool(s2b_diag.get("pausedByVisibility", false)),
		"surfaceClock": s2b_diag.get("contract", {}).get("surfaceClock", null),
		"counters": c,
		"host": _host_now(),
	}

func _run_segment(seg_label: String, tag: String, warmup_sec: float, measure_sec: float) -> Dictionary:
	var bind_info := _bind_variant(tag)
	_warmup_buf.clear()
	_warmup_prev_us = 0
	_warmup_active = true
	process_frame.connect(_on_warmup_frame)
	_set_marker("warmup_" + seg_label)
	await _pause(warmup_sec)
	_warmup_active = false
	process_frame.disconnect(_on_warmup_frame)
	var warmup_frames := _warmup_buf.duplicate()
	var warmup_max := 0.0
	for v in warmup_frames:
		if v > warmup_max:
			warmup_max = v

	var before_snap := _snapshot_state()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	await _window(seg_label, measure_sec)
	process_frame.disconnect(_on_sample_frame_s2a)
	var cpu_buf := _cpu_ms_buf.duplicate()
	var gpu_buf := _gpu_ms_buf.duplicate()
	var after_snap := _snapshot_state()

	return {
		"label": seg_label,
		"tag": tag,
		"binding": bind_info,
		"warmup": {
			"targetSec": warmup_sec,
			"frameCount": warmup_frames.size(),
			"maxMs": snappedf(warmup_max, 0.001),
			"first10FramesMs": warmup_frames.slice(0, mini(10, warmup_frames.size())),
		},
		"before": before_snap,
		"after": after_snap,
		"fftDelta": int(after_snap.fftDispatch) - int(before_snap.fftDispatch),
		"timerCpuMs": cpu_buf,
		"timerGpuMs": gpu_buf,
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
	var r1_mode := _arg("--r02-r1-mode", "")

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)

	pilot.set_physics_process(false)
	pilot.set_process_unhandled_input(false)
	pilot.place_at_look(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0), 0.66)
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	for _i in 30:
		await process_frame
	await _pause(2.5)

	var h0: Dictionary = _host_now()
	var age0: float = Time.get_unix_time_from_system() - float(h0.get("unixSec", 0.0))
	checks.nominalEntry = _awaited_good_host() and _nominal(h0) and age0 >= 0.0 and age0 < 6.0 and h0.pmsetThermWarn == false
	checks.entryCamera = root.has_focus() and root.get_camera_3d() == pilot.camera and not app.life_ui.any_panel_open()
	_data["entryHost"] = h0
	_data["r1Mode"] = r1_mode
	_data["vantage"] = {"id": "V01_surface_day", "eye": [24.0, 0.55, 4.0], "lookTarget": [58.0, 0.2, -6.0], "weather": "day"}
	_write_report()
	if checks.values().has(false) or not _stop.is_empty():
		await _align_clean_logger_exit()
		return

	var segs: Array = []
	if r1_mode == "ho":
		segs.append(await _run_segment("r1_H_hist", "H", 3.0, 12.2))
		segs.append(await _run_segment("r1_O_cand_off", "O", 3.0, 12.2))
	else:
		segs.append(await _run_segment("r1_C1_r01_on", "C", 3.0, 12.2))
		segs.append(await _run_segment("r1_N_cand_on", "N", 3.0, 12.2))
		segs.append(await _run_segment("r1_C2_r01_on", "C", 3.0, 12.2))

	_data["r1Segments"] = segs
	checks.allBindingsVerified = segs.all(func(s): return bool(s.binding.verified))
	checks.allWindowsRecorded = _data.windows.size() == segs.size() and _data.windows.all(func(w): return float(w.secs) >= 12.0 and not w.rawFrameMs.is_empty())
	checks.focusAndCameraStable = segs.all(func(s): return s.before.focused and s.after.focused and not s.before.menu and not s.after.menu and s.before.actualPlayerCamera and s.after.actualPlayerCamera)
	_write_report()
	await _pause(5.2)
	await _align_clean_logger_exit()
