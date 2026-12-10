extends Node
class_name OceanS2BController
## TE-OCEAN-ENERGY-01 · S2-B Unified Ocean Controller.
## Owns the single authoritative OceanWaveContract + bounded MIT GPU FFT wave generator
## (default: 128x128 / 2 cascades / 30 Hz; zero CPU readback; pauses compute when ocean hidden).

const WaveContractScript := preload("res://scripts/ocean_wave_contract.gd")
const WaveGenScript := preload("res://scripts/ocean_fft/wave_generator.gd")
const CascadeParamsScript := preload("res://scripts/ocean_fft/wave_cascade_parameters.gd")

var contract: OceanWaveContract
var wave_generator: OceanWaveGenerator = null
var ocean_mat: ShaderMaterial = null
var ocean_mesh: MeshInstance3D = null

var parameters: Array[OceanWaveCascadeParameters] = []
var displacement_maps := Texture2DArrayRD.new()
var normal_maps := Texture2DArrayRD.new()

var map_size: int = 128
var num_cascades: int = 2
var updates_per_second: float = 30.0
var fft_enabled: bool = false
var _weather: String = "day"
var _time: float = 0.0
var _next_update_time: float = 0.0
var _paused_by_visibility: bool = false


func setup(p_ocean_mat: ShaderMaterial, p_ocean_mesh: MeshInstance3D, p_waterline_y: float = 0.034, p_map_size: int = 128, p_cascades: int = 2, p_hz: float = 30.0) -> bool:
	ocean_mat = p_ocean_mat
	ocean_mesh = p_ocean_mesh
	map_size = p_map_size
	num_cascades = clampi(p_cascades, 2, 3)
	updates_per_second = p_hz

	contract = WaveContractScript.new()
	contract.waterline_y = p_waterline_y
	if ocean_mat != null:
		contract.sync_from_ocean_material(ocean_mat)
		contract.apply_clock_to_ocean_material(ocean_mat)
		ocean_mat.set_shader_parameter("s2b_optics_weight", 1.0)

	# Build bounded JONSWAP cascades (open-sea primary swell + near/mid crisp chop)
	parameters.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261210

	var c0 := CascadeParamsScript.new()
	c0.tile_length = Vector2(88.0, 88.0)
	c0.displacement_scale = 0.24
	c0.normal_scale = 0.86
	c0.wind_speed = 11.2
	c0.wind_direction = 192.0 # shoreward (-X) with subtle natural cross-swell angle
	c0.fetch_length = 240.0
	c0.swell = 0.72
	c0.spread = 0.30
	c0.detail = 0.94
	c0.whitecap = 0.36
	c0.foam_amount = 3.8
	c0.spectrum_seed = Vector2i(rng.randi_range(-10000, 10000), rng.randi_range(-10000, 10000))
	c0.time = 120.0
	parameters.append(c0)

	var c1 := CascadeParamsScript.new()
	c1.tile_length = Vector2(22.0, 22.0)
	c1.displacement_scale = 0.10
	c1.normal_scale = 0.72
	c1.wind_speed = 11.2
	c1.wind_direction = 178.0
	c1.fetch_length = 110.0
	c1.swell = 0.38
	c1.spread = 0.42
	c1.detail = 1.0
	c1.whitecap = 0.42
	c1.foam_amount = 3.2
	c1.spectrum_seed = Vector2i(rng.randi_range(-10000, 10000), rng.randi_range(-10000, 10000))
	c1.time = 120.0 + PI
	parameters.append(c1)

	if num_cascades >= 3:
		var c2 := CascadeParamsScript.new()
		c2.tile_length = Vector2(7.0, 7.0)
		c2.displacement_scale = 0.04
		c2.normal_scale = 0.50
		c2.wind_speed = 11.2
		c2.wind_direction = 166.0
		c2.fetch_length = 65.0
		c2.swell = 0.20
		c2.spread = 0.52
		c2.detail = 1.0
		c2.whitecap = 0.50
		c2.foam_amount = 2.4
		c2.spectrum_seed = Vector2i(rng.randi_range(-10000, 10000), rng.randi_range(-10000, 10000))
		c2.time = 120.0 + PI * 2.0
		parameters.append(c2)

	wave_generator = WaveGenScript.new()
	wave_generator.name = "OceanFFTGenerator"
	wave_generator.map_size = map_size
	add_child(wave_generator)

	if wave_generator.init_gpu(parameters.size()):
		displacement_maps.texture_rd_rid = wave_generator.descriptors[&"displacement_map"].rid
		normal_maps.texture_rd_rid = wave_generator.descriptors[&"normal_map"].rid
		fft_enabled = true
		contract.fft_active = true
		contract.fft_map_size = map_size
		contract.fft_cascades = parameters.size()
		contract.fft_update_hz = updates_per_second
		_push_fft_uniforms()
		# Warm up both cascades immediately so frame 1 already has live 3D waves (zero flat startup flash)
		wave_generator.schedule_update(1.0 / updates_per_second, parameters, true)
	else:
		fft_enabled = false
		contract.fft_active = false
		if ocean_mat != null:
			ocean_mat.set_shader_parameter("s2b_fft_weight", 0.0)
			ocean_mat.set_shader_parameter("s2b_fft_cascades", 0)

	return fft_enabled


func _push_fft_uniforms() -> void:
	if ocean_mat == null or not fft_enabled:
		return
	var scales: PackedVector4Array = PackedVector4Array()
	scales.resize(4)
	for i in range(4):
		if i < parameters.size():
			var p := parameters[i]
			scales[i] = Vector4(1.0 / p.tile_length.x, 1.0 / p.tile_length.y, p.displacement_scale, p.normal_scale)
		else:
			scales[i] = Vector4.ZERO
	ocean_mat.set_shader_parameter("s2b_fft_displacements", displacement_maps)
	ocean_mat.set_shader_parameter("s2b_fft_normals", normal_maps)
	ocean_mat.set_shader_parameter("s2b_fft_map_scales", scales)
	ocean_mat.set_shader_parameter("s2b_fft_cascades", parameters.size())
	ocean_mat.set_shader_parameter("s2b_fft_weight", 1.0)


func set_weather(weather_name: String) -> void:
	if _weather == weather_name and not parameters.is_empty():
		return
	_weather = weather_name
	if parameters.is_empty():
		return
	var wind_spd := 11.2
	var disp_mul := 1.0
	var wc_base := 0.36
	var fm_base := 3.8
	if weather_name == "night":
		# Stormy rain-night: stronger open-sea energy & crisp whitecaps, still safe for boat/shore
		wind_spd = 17.5
		disp_mul = 1.38
		wc_base = 0.26
		fm_base = 5.8
	elif weather_name == "overcast":
		wind_spd = 14.0
		disp_mul = 1.15
		wc_base = 0.32
		fm_base = 4.6

	var base_disp := [0.24, 0.10, 0.04]
	for i in range(parameters.size()):
		var p := parameters[i]
		p.wind_speed = wind_spd
		p.displacement_scale = base_disp[mini(i, base_disp.size() - 1)] * disp_mul
		p.whitecap = wc_base + float(i) * 0.06
		p.foam_amount = maxf(1.5, fm_base - float(i) * 0.5)
	_push_fft_uniforms()
	if ocean_mat != null:
		contract.sync_from_ocean_material(ocean_mat)


func step_simulation(delta: float, ocean_visible: bool = true) -> void:
	if contract != null:
		contract.advance_clock(delta)
		if ocean_mat != null:
			contract.sync_from_ocean_material(ocean_mat)
			contract.apply_clock_to_ocean_material(ocean_mat)

	if not fft_enabled or wave_generator == null or not wave_generator.ready_ok:
		return

	# S2-A energy synergy: pause GPU FFT compute when ocean surface is completely hidden (e.g. deep indoor/far town)
	var mesh_vis := ocean_visible and (ocean_mesh == null or not is_instance_valid(ocean_mesh) or ocean_mesh.visible)
	_paused_by_visibility = not mesh_vis
	if _paused_by_visibility:
		return

	_time += delta
	if updates_per_second <= 0.0 or _time >= _next_update_time:
		var target_dt := 1.0 / maxf(updates_per_second, 1.0)
		var update_dt := delta if updates_per_second <= 0.0 else clampf(target_dt + (_time - _next_update_time), 0.008, 0.12)
		_next_update_time = _time + target_dt
		wave_generator.schedule_update(update_dt, parameters, false)
	# Spread one cascade dispatch per frame to keep frame pacing razor smooth
	wave_generator.step_one_cascade()


func get_mode_tag() -> String:
	if fft_enabled:
		return "MIT_FFT_%dx%d_%dC_%dHZ" % [map_size, map_size, parameters.size(), int(round(updates_per_second))]
	return "OPTICS_ONLY_FALLBACK"


func get_diagnostics() -> Dictionary:
	return {
		"fftEnabled": fft_enabled,
		"mapSize": map_size,
		"cascades": parameters.size(),
		"updateHz": updates_per_second,
		"pausedByVisibility": _paused_by_visibility,
		"dispatchCount": wave_generator.dispatch_count if wave_generator != null else 0,
		"weather": _weather,
		"contract": contract.get_summary() if contract != null else {},
	}


func shutdown() -> void:
	fft_enabled = false
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("s2b_fft_weight", 0.0)
		ocean_mat.set_shader_parameter("s2b_fft_cascades", 0)
		ocean_mat.set_shader_parameter("s2b_fft_displacements", null)
		ocean_mat.set_shader_parameter("s2b_fft_normals", null)
	displacement_maps.texture_rd_rid = RID()
	normal_maps.texture_rd_rid = RID()
	if wave_generator != null and is_instance_valid(wave_generator):
		wave_generator.dispose()
		wave_generator.free()
		wave_generator = null


func stop_for_exit() -> void:
	shutdown()


func _exit_tree() -> void:
	shutdown()
