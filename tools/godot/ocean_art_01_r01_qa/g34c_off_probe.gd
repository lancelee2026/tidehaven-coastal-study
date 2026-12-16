extends "../ocean_art_01/o0_audit.gd"
## Independent L2 QA clean G34-C OFF short probe (no conflicting flags, clean teardown).

const LOCKED_PROD_SHA := "26b08b63a9db1f0c3e27241d77d334912c94aa9d"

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
	var args := OS.get_cmdline_user_args()
	m["hasConflictingG34cFlags"] = args.has("--g34c-dive-journal") and args.has("--no-g34c-dive-journal")
	m["g34cFlagOn"] = args.has("--g34c-dive-journal")
	m["g34cFlagOff"] = args.has("--no-g34c-dive-journal")
	if m.hasConflictingG34cFlags:
		errors.append("QA_CONFLICTING_G34C_FLAGS")
	if m.currentWorld != "town" or m.productionSourceSha != LOCKED_PROD_SHA:
		errors.append("QA_G34C_PROBE_RUNTIME")
	if m.get("g34cEnabled", true) != false or m.get("oceanArt01Enabled", true) != false:
		errors.append("QA_G34C_CASCADE_MISMATCH")
	if m.get("lifeArt02Enabled", true) != false or m.get("lifeArt03Enabled", true) != false:
		errors.append("QA_G34C_LA_CASCADE_MISMATCH")
	if absf(float(m.s2bWeight) - 1.0) > 0.001 or absf(float(m.oaWeight) - 0.0) > 0.001:
		errors.append("QA_G34C_UNIFORM_MISMATCH")
	return errors

func _align_clean_logger_exit() -> void:
	# Align exit so host_telemetry.py (5s sleep) wakes within 2s after Godot exits (no shared tool edit).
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
	extension = app.worlds.sea_art_a03.wreck_exploration if app.worlds.sea_art_a03 != null else null
	marine = app.worlds.g34b_marine
	_data["probe"] = "qa_clean_g34c_off"
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _survey_move(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.2)
	_data["oceanAudit"] = _audit_ocean_and_dependencies()
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	_data["liveBindings"] = {
		"g34cEnabled": app.g34c_enabled,
		"g34cGearPresent": is_instance_valid(app.dive_gear),
		"oceanS2bEnabled": (app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b)),
		"oceanArt01Enabled": app.get("ocean_art_01_enabled") == true,
		"lifeArt02Enabled": app.get("life_art_02_enabled") == true,
		"lifeArt03Enabled": app.get("life_art_03_enabled") == true,
		"s2bOpticsWeight": sm.get_shader_parameter("s2b_optics_weight") if sm != null else null,
		"s2bFftWeight": sm.get_shader_parameter("s2b_fft_weight") if sm != null else null,
		"oa01OpticsWeight": sm.get_shader_parameter("oa01_optics_weight") if sm != null else null,
		"shaderResourcePath": sm.shader.resource_path if (sm != null and sm.shader != null) else "",
	}
	checks.g34cOffCleanCascade = (
		_data.liveBindings.g34cEnabled == false
		and _data.liveBindings.g34cGearPresent == false
		and _data.liveBindings.oceanS2bEnabled == true
		and _data.liveBindings.oceanArt01Enabled == false
		and _data.liveBindings.lifeArt02Enabled == false
		and _data.liveBindings.lifeArt03Enabled == false
		and absf(float(_data.liveBindings.s2bOpticsWeight) - 1.0) < 0.001
		and absf(float(_data.liveBindings.oa01OpticsWeight) - 0.0) < 0.001
	)
	_write_report()
	await _align_clean_logger_exit()
