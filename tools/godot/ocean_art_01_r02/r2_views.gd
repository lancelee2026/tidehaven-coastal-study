extends "../ocean_art_01/o0_audit.gd"
## TE-OCEAN-ART-01-R02 R2 same-process visual A/B verification across 7 required vantages:
##   views-off: O (res://shaders/coastal_ocean.gdshader) vs H (historical 8848c1f2)
##   views-on : N (res://shaders/coastal_ocean_oa01.gdshader) vs C (R01 26b08b63 ON) + 2 short clips (V01 day, V05 day)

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
var _r02_vmode := ""

static func _sha256_bytes(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var prod_sha := _arg("--g32-source", "")
	_r02_vmode = _arg("--r02-views-mode", "")
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	if sm != null and sm.shader != null:
		_prod_shader = sm.shader
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	var ref_path := _arg("--r02-ref-shader", "")
	if ref_path.is_empty() or not FileAccess.file_exists(ref_path):
		errors.append("R02_VIEWS_REF_MISSING")
	else:
		var raw := FileAccess.get_file_as_bytes(ref_path)
		_ref_sha = _sha256_bytes(raw)
		var exp_sha := EXPECTED_HIST_SHA256 if _r02_vmode == "off" else EXPECTED_R01_SHA256
		if _ref_sha != exp_sha:
			errors.append("R02_VIEWS_REF_SHA_MISMATCH")
		else:
			_ref_shader = Shader.new()
			_ref_shader.code = raw.get_string_from_utf8()
	var exp_path := "res://shaders/coastal_ocean.gdshader" if _r02_vmode == "off" else "res://shaders/coastal_ocean_oa01.gdshader"
	if m.shaderResourcePath != exp_path or m.currentWorld != "town" or m.productionSourceSha != prod_sha:
		errors.append("R02_VIEWS_RUNTIME")
	return errors

func _swap_shader(use_ref: bool) -> void:
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	var saved := {}
	for k: String in ALL_PARAMS:
		var v = sm.get_shader_parameter(k)
		if v != null:
			saved[k] = v
	sm.shader = _ref_shader if use_ref else _prod_shader
	if _r02_vmode == "off":
		sm.set_shader_parameter("oa01_optics_weight", null if use_ref else 0.0)
	else:
		sm.set_shader_parameter("oa01_optics_weight", 1.0)
	for k: String in saved.keys():
		sm.set_shader_parameter(k, saved[k])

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

func _snap_meta(vid: String, w: String, side: String) -> Dictionary:
	var meta: Dictionary = _camera_meta(vid)
	var s2b = app.worlds.ocean_s2b
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	meta["side"] = side
	meta["weather"] = w
	meta["clock"] = s2b.get_diagnostics().contract.surfaceClock if (s2b != null and is_instance_valid(s2b)) else null
	meta["shaderPath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	meta["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else null
	meta["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else null
	meta["renderCounters"] = _counters()
	meta["underwaterEnvStrict"] = (cam.environment != null and reef.underwater_env != null and cam.environment == reef.underwater_env)
	var photo_name := "%s_%s" % [vid, side]
	var photo_ok: bool = await _photo(photo_name)
	meta["photo"] = photo_name + ".jpg"
	meta["photoSaved"] = photo_ok
	return meta

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration if app.worlds.sea_art_a03 != null else null
	marine = app.worlds.g34b_marine
	_data["viewsMode"] = _r02_vmode
	_data["refSha256"] = _ref_sha
	_data["cameraClassification"] = "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE"

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _survey_move(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.2)
	_data["oceanAudit"] = _audit_ocean_and_dependencies()

	var v_list: Array = [
		{"id": "V01_surface_day", "weather": "day", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0), "clip": "v01_day_r02_on"},
		{"id": "V02_shallow_day", "weather": "day", "eye": Vector3(5.5, 4.2, 8.5), "look": Vector3(16.5, -0.4, 2.0), "clip": ""},
		{"id": "V05_seabed_up_day", "weather": "day", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5), "clip": "v05_day_r02_on"},
		{"id": "V07_shore_rocks_day", "weather": "day", "eye": Vector3(6.2, 2.2, 3.8), "look": Vector3(11.8, 0.25, -4.2), "clip": ""},
		{"id": "V09_cottage_window_day", "weather": "day", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5), "clip": ""},
		{"id": "V09_cottage_window_night", "weather": "night", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5), "clip": ""},
		{"id": "V05_seabed_up_night", "weather": "night", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5), "clip": ""},
	]

	var cand_tag := "r02_off" if _r02_vmode == "off" else "r02_on"
	var ref_tag := "hist_8848" if _r02_vmode == "off" else "r01_on"
	var views_out: Dictionary = {}
	var clips_out: Dictionary = {}
	var cur_weather := "day"

	for v: Dictionary in v_list:
		var vid: String = str(v["id"])
		var w: String = str(v["weather"])
		if w != cur_weather:
			app.lighting.set_weather(w)
			app.worlds.set_hearth_enabled(w == "night")
			cur_weather = w
			await _pause(1.1)
		_swap_shader(false)
		await _survey_move(v["eye"], v["look"])
		await _pause(0.6)
		var m_cand := await _snap_meta(vid, w, cand_tag)
		# Record 2 representative dynamic clips on R02 ON only (V01 day & V05 day, 8s @ 12fps)
		var clip_lbl: String = str(v["clip"])
		if _r02_vmode == "on" and not clip_lbl.is_empty():
			_start_clip(clip_lbl, 83)
			await _pause(8.2)
			var cnt: int = _stop_clip()
			clips_out[clip_lbl] = {"frames": cnt, "vantage": vid, "shaderPath": m_cand.shaderPath}
		# Immediate in-place swap to reference shader for close-phase visual pair
		_swap_shader(true)
		for _i in 6:
			await process_frame
		var m_ref := await _snap_meta(vid, w, ref_tag)
		views_out[vid] = {"cand": m_cand, "ref": m_ref}

	_swap_shader(false)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	_data["vantages"] = views_out
	_data["clips"] = clips_out
	checks.allPhotosSaved = views_out.values().all(func(p): return bool(p.cand.photoSaved) and bool(p.ref.photoSaved))
	_write_report()
	await _align_clean_logger_exit()
