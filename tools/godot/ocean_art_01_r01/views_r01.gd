extends "../ocean_art_01/o0_audit.gd"
## TE-OCEAN-ART-01-R01 minimal visual & binding diagnostic across V01/V02/V05/V07/V09
## (day + applicable rain-night) and S2-B OFF / G34-C OFF flag-cascade checks.

var _hist_diag: Dictionary = {}

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var hist_path := _arg("--r01-hist-shader", "")
	if not hist_path.is_empty():
		_hist_diag = preload("hist_bind.gd").apply(app, hist_path)
	var flags_only := (_arg("--oa01-only", "all") == "flags")
	preload("guard_r01.gd").validate(m, app, root, errors, flags_only, _hist_diag)
	return errors

func _camera_meta(mode: String) -> Dictionary:
	var meta := super._camera_meta(mode)
	var s2b = app.worlds.ocean_s2b
	meta["clock"] = s2b.get_diagnostics().contract.surfaceClock if (s2b != null and is_instance_valid(s2b)) else null
	meta["hearth"] = app.worlds.hearth_enabled
	meta["catState"] = cat.state if cat != null else null
	meta["fixtures"] = app.lighting.fixtures_enabled
	meta["camEnvNonNull"] = (cam.environment != null)
	meta["underwaterEnvNonNull"] = (reef.underwater_env != null)
	meta["underwaterEnvStrict"] = (cam.environment != null and reef.underwater_env != null and cam.environment == reef.underwater_env)
	return meta

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration if app.worlds.sea_art_a03 != null else null
	marine = app.worlds.g34b_marine
	var tag: String = _arg("--oa01-tag", "r01")
	var only: String = _arg("--oa01-only", "r01_views")
	_data["tag"] = tag
	_data["cameraClassification"] = "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE"
	if not _hist_diag.is_empty():
		_data["histShaderDiagnostic"] = _hist_diag

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _survey_move(Vector3(24.0, 0.55, 4.0), Vector3(58.0, 0.2, -6.0))
	await _pause(1.6)

	_data["oceanAudit"] = _audit_ocean_and_dependencies()
	if only == "flags":
		_write_report()
		return

	var v_list: Array = [
		{"id": "V01_surface_day", "weather": "day", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0)},
		{"id": "V02_shallow_day", "weather": "day", "eye": Vector3(5.5, 4.2, 8.5), "look": Vector3(16.5, -0.4, 2.0)},
		{"id": "V05_seabed_up_day", "weather": "day", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5)},
		{"id": "V07_shore_rocks_day", "weather": "day", "eye": Vector3(6.2, 2.2, 3.8), "look": Vector3(11.8, 0.25, -4.2)},
		{"id": "V09_cottage_window_day", "weather": "day", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5)},
		{"id": "V09_cottage_window_night", "weather": "night", "eye": Vector3(-1.45, 4.25, -2.85), "look": Vector3(18.0, 1.2, -2.5)},
		{"id": "V01_surface_night", "weather": "night", "eye": Vector3(24.0, 0.55, 4.0), "look": Vector3(58.0, 0.2, -6.0)},
		{"id": "V05_seabed_up_night", "weather": "night", "eye": Vector3(34.0, -2.35, 7.5), "look": Vector3(42.0, 3.80, 3.5)},
	]

	var views_out: Dictionary = {}
	var cur_weather := "day"
	for v: Dictionary in v_list:
		var vid: String = str(v["id"])
		var w: String = str(v["weather"])
		if w != cur_weather:
			app.lighting.set_weather(w)
			app.worlds.set_hearth_enabled(w == "night")
			cur_weather = w
			await _pause(1.2)
		_set_marker("r01_%s_%s" % [tag, vid])
		await _survey_move(v["eye"], v["look"])
		await _pause(0.85)
		var meta: Dictionary = _camera_meta(vid)
		meta["weather"] = w
		meta["renderCounters"] = _counters()
		meta["oceanUniformsSnapshot"] = _ocean_uniforms()
		var photo_name := "%s_%s" % [vid, tag]
		var photo_ok: bool = await _photo(photo_name)
		meta["photo"] = photo_name + ".jpg"
		meta["photoSaved"] = photo_ok
		views_out[vid] = meta

	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	_data["vantages"] = views_out
	_write_report()
