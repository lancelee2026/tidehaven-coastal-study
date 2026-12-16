extends RefCounted

const LOCKED_PROD_SHA := "26b08b63a9db1f0c3e27241d77d334912c94aa9d"

static func validate(m: Dictionary, app, root, errors: Array[String], flags_only := false, hist_diag: Dictionary = {}) -> void:
	m["worldLoaderField"] = m.currentWorld
	m.currentWorld = app.current_world
	m["actualCamera"] = root.get_camera_3d() == app.player.camera
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	m["s2bWeight"] = sm.get_shader_parameter("s2b_optics_weight") if sm != null else -1.0
	m["waveWeight"] = sm.get_shader_parameter("s2b_fft_weight") if sm != null else -1.0
	m["oaWeight"] = sm.get_shader_parameter("oa01_optics_weight") if sm != null else -1.0
	m["shaderResourcePath"] = sm.shader.resource_path if (sm != null and sm.shader != null) else ""
	if not hist_diag.is_empty():
		m["histShaderDiagnostic"] = hist_diag
	if flags_only:
		if m.currentWorld != "town" or m.productionSourceSha != LOCKED_PROD_SHA:
			errors.append("R01_FLAGS_RUNTIME")
		return
	for key in ["g12SpaceEnabled","g20Coast","g22Boating","g23Town","g23R01","g24CoastLife","g25SeaLife","g26ReefHabitat","g27Dive","g28Wreck","seaArtA01","seaArtA02","seaArtA03","g29Bicycle","g30Cat","catG30Active","energyOptEnabled","lightingEnergyOptEnabled","upsamplingEnabled","g34cEnabled","lifeArt02Enabled","lifeArt03Enabled","actualCamera"]:
		if m.get(key) != true:
			errors.append("R01_STACK_" + key)
	for key in m.worldIdentity:
		if str(key).ends_with("Present") and m.worldIdentity[key] != true:
			errors.append("R01_ROOT_" + key)
	if m.currentWorld != "town" or m.internalRenderResolution != [1478,832] or m.productionSourceSha != LOCKED_PROD_SHA:
		errors.append("R01_RUNTIME")
	if not hist_diag.is_empty():
		if not bool(hist_diag.get("uniformsVerified", false)) or not bool(m.get("oceanArt01FlagOff", false)):
			errors.append("R01_HIST_SHADER_BIND")
	else:
		if m.s2bWeight != 1.0 or m.waveWeight != 1.0 or m.oaWeight != (0.0 if m.oceanArt01FlagOff else 1.0):
			errors.append("R01_MATERIAL")
		if m.shaderResourcePath != "res://shaders/coastal_ocean.gdshader":
			errors.append("R01_SHADER_PATH")
