extends RefCounted
## Controlled diagnostic binder for historical S2-B shader (8848c1f2 / 0296d6c2).
## Never modifies production files or creates worktrees; binds only in-memory Shader on
## app.worlds.cottage_ocean_material when --r01-hist-shader <path> is explicitly passed.

const EXPECTED_HIST_SHA256 := "13e3d80cc226f8df37a460fa23968620fe9533bb2b5fd4df9c59d347360b7e5f"

const HIST_PARAMS := [
	"heights", "ripples", "survey", "outside_bed_y", "reef_seam_x",
	"boat_wave_clock_enabled", "boat_wave_clock", "boat_hull_y", "boat_hull_inverse", "dry_hull",
	"waterline_y", "swell", "storm", "sunlight", "sea_roughness", "fog_extinction",
	"wind", "sun_direction", "sky_zenith", "sky_horizon", "sun_color", "fog_color",
	"g24_surf_enabled", "g24_cove_bounds", "a01_art_weight", "a03_surf_weight",
	"a03_cove_rocks", "a03_cove_rock_count", "s2b_optics_weight", "s2b_fft_weight",
	"s2b_fft_cascades", "s2b_fft_map_scales", "s2b_fft_displacements", "s2b_fft_normals",
]

static func _sha256_bytes(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()

static func apply(app, hist_path: String) -> Dictionary:
	var out := {
		"diagnosticMode": "HISTORICAL_SHADER_DIAGNOSTIC",
		"sourceRef": "8848c1f22a7bd1fa1d2f4b584a629fd587a4a5cf / 0296d6c20f1ddc6149a0e090f701776409ab3262",
		"fileExists": FileAccess.file_exists(hist_path),
		"bound": false,
		"uniformsVerified": false,
	}
	if not out.fileExists:
		out["error"] = "HIST_SHADER_FILE_MISSING"
		return out
	var raw := FileAccess.get_file_as_bytes(hist_path)
	var digest := _sha256_bytes(raw)
	out["shaderSha256"] = digest
	out["byteLength"] = raw.size()
	if digest != EXPECTED_HIST_SHA256:
		out["error"] = "HIST_SHADER_SHA256_MISMATCH"
		return out
	var sm: ShaderMaterial = app.worlds.cottage_ocean_material
	if sm == null:
		out["error"] = "OCEAN_MATERIAL_MISSING"
		return out
	var saved := {}
	for k: String in HIST_PARAMS:
		var v = sm.get_shader_parameter(k)
		if v != null:
			saved[k] = v
	var sh := Shader.new()
	sh.code = raw.get_string_from_utf8()
	sm.shader = sh
	sm.set_shader_parameter("oa01_optics_weight", null)
	for k: String in saved.keys():
		sm.set_shader_parameter(k, saved[k])
	var ulist := sh.get_shader_uniform_list()
	var unames := {}
	for u in ulist:
		if u is Dictionary and u.has("name"):
			unames[str(u["name"])] = true
	var has_oa01 := unames.has("oa01_optics_weight")
	var missing_uniforms: Array[String] = []
	for req in ["heights", "ripples", "s2b_optics_weight", "s2b_fft_weight", "s2b_fft_cascades",
			"s2b_fft_map_scales", "s2b_fft_displacements", "s2b_fft_normals", "g24_surf_enabled",
			"a01_art_weight", "a03_surf_weight", "survey", "waterline_y"]:
		if not unames.has(req):
			missing_uniforms.append(req)
	var tex_ok := (
		sm.get_shader_parameter("heights") != null
		and sm.get_shader_parameter("ripples") != null
		and sm.get_shader_parameter("s2b_fft_displacements") != null
		and sm.get_shader_parameter("s2b_fft_normals") != null
	)
	var s2b_w := float(sm.get_shader_parameter("s2b_optics_weight"))
	var fft_w := float(sm.get_shader_parameter("s2b_fft_weight"))
	var fft_c := int(sm.get_shader_parameter("s2b_fft_cascades"))
	out["shaderUniformCount"] = unames.size()
	out["hasOa01Uniform"] = has_oa01
	out["missingUniforms"] = missing_uniforms
	out["texturesBound"] = tex_ok
	out["reboundParamCount"] = saved.size()
	out["s2bOpticsWeight"] = s2b_w
	out["s2bFftWeight"] = fft_w
	out["s2bFftCascades"] = fft_c
	out["bound"] = (sm.shader == sh) and (not has_oa01)
	out["uniformsVerified"] = out["bound"] and missing_uniforms.is_empty() and tex_ok and absf(s2b_w - 1.0) < 0.001 and absf(fft_w - 1.0) < 0.001 and fft_c == 2
	return out
