class_name OceanWaveGenerator extends Node
## Adapted from GodotOceanWaves (Copyright (c) 2024 Ethan Truong, MIT License).
## Pinned commit: a171446f8174348895aaafc426576c26261058b9.
## Includes Godot 4.7.2 Metal RD compatibility fix: independent readonly descriptor set
## `spectrum_modulate_set` for spectrum_modulate.glsl.

const G := 9.81
const DEPTH := 20.0
const SHADER_DIR := "res://shaders/ocean_fft/"

var map_size: int = 128
var context: OceanRenderingContext
var pipelines: Dictionary = {}
var descriptors: Dictionary = {}
var ready_ok := false

var pass_parameters: Array[OceanWaveCascadeParameters] = []
var pass_num_cascades_remaining := 0
var dispatch_count := 0

func init_gpu(num_cascades: int) -> bool:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		push_warning("OceanWaveGenerator: RenderingDevice unavailable (headless or non-RD renderer).")
		ready_ok = false
		return false
	if context == null:
		context = OceanRenderingContext.create(rd)

	var spectrum_compute_shader := context.load_shader(SHADER_DIR + "spectrum_compute.glsl")
	var fft_butterfly_shader := context.load_shader(SHADER_DIR + "fft_butterfly.glsl")
	var spectrum_modulate_shader := context.load_shader(SHADER_DIR + "spectrum_modulate.glsl")
	var fft_compute_shader := context.load_shader(SHADER_DIR + "fft_compute.glsl")
	var transpose_shader := context.load_shader(SHADER_DIR + "transpose.glsl")
	var fft_unpack_shader := context.load_shader(SHADER_DIR + "fft_unpack.glsl")
	for rid in [spectrum_compute_shader, fft_butterfly_shader, spectrum_modulate_shader, fft_compute_shader, transpose_shader, fft_unpack_shader]:
		if not rid.is_valid():
			dispose()
			return false

	var dims := Vector2i(map_size, map_size)
	var num_fft_stages := int(round(log(float(map_size)) / log(2.0)))
	var layers := maxi(2, num_cascades)

	descriptors[&"spectrum"] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT, layers)
	descriptors[&"butterfly_factors"] = context.create_storage_buffer(num_fft_stages * map_size * 4 * 4)
	descriptors[&"fft_buffer"] = context.create_storage_buffer(layers * map_size * map_size * 4 * 2 * 2 * 4)
	descriptors[&"displacement_map"] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT, layers)
	descriptors[&"normal_map"] = context.create_texture(dims, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT, layers)

	var spectrum_set := context.create_descriptor_set([descriptors[&"spectrum"]], spectrum_compute_shader, 0)
	# Godot 4.7.2 Metal RD requires separate uniform set matching readonly image reflection in spectrum_modulate.glsl
	var spectrum_modulate_set := context.create_descriptor_set([descriptors[&"spectrum"]], spectrum_modulate_shader, 0)
	var fft_butterfly_set := context.create_descriptor_set([descriptors[&"butterfly_factors"]], fft_butterfly_shader, 0)
	var fft_compute_set := context.create_descriptor_set([descriptors[&"butterfly_factors"], descriptors[&"fft_buffer"]], fft_compute_shader, 0)
	var fft_buffer_set := context.create_descriptor_set([descriptors[&"fft_buffer"]], spectrum_modulate_shader, 1)
	var unpack_set := context.create_descriptor_set([descriptors[&"displacement_map"], descriptors[&"normal_map"]], fft_unpack_shader, 0)

	pipelines[&"spectrum_compute"] = context.create_pipeline([map_size / 16, map_size / 16, 1], [spectrum_set], spectrum_compute_shader)
	pipelines[&"spectrum_modulate"] = context.create_pipeline([map_size / 16, map_size / 16, 1], [spectrum_modulate_set, fft_buffer_set], spectrum_modulate_shader)
	pipelines[&"fft_butterfly"] = context.create_pipeline([maxi(1, map_size / 2 / 64), num_fft_stages, 1], [fft_butterfly_set], fft_butterfly_shader)
	pipelines[&"fft_compute"] = context.create_pipeline([1, map_size, 4], [fft_compute_set], fft_compute_shader)
	pipelines[&"transpose"] = context.create_pipeline([map_size / 32, map_size / 32, 4], [fft_compute_set], transpose_shader)
	pipelines[&"fft_unpack"] = context.create_pipeline([map_size / 16, map_size / 16, 1], [unpack_set, fft_buffer_set], fft_unpack_shader)

	var compute_list := context.compute_list_begin()
	pipelines[&"fft_butterfly"].call(context, compute_list)
	context.compute_list_end()
	ready_ok = true
	return true

func step_one_cascade() -> void:
	if not ready_ok or pass_num_cascades_remaining <= 0 or context == null:
		return
	pass_num_cascades_remaining -= 1
	var compute_list := context.compute_list_begin()
	_update_cascade(compute_list, pass_num_cascades_remaining, pass_parameters)
	context.compute_list_end()

func _update_cascade(compute_list: int, cascade_index: int, parameters: Array[OceanWaveCascadeParameters]) -> void:
	var params := parameters[cascade_index]
	if params.should_generate_spectrum:
		var alpha := JONSWAP_alpha(params.wind_speed, params.fetch_length * 1e3)
		var omega := JONSWAP_peak_angular_frequency(params.wind_speed, params.fetch_length * 1e3)
		pipelines[&"spectrum_compute"].call(context, compute_list, OceanRenderingContext.create_push_constant([
			params.spectrum_seed.x, params.spectrum_seed.y,
			params.tile_length.x, params.tile_length.y,
			alpha, omega, params.wind_speed, deg_to_rad(params.wind_direction),
			DEPTH, params.swell, params.detail, params.spread, cascade_index
		]))
		params.should_generate_spectrum = false
	pipelines[&"spectrum_modulate"].call(context, compute_list, OceanRenderingContext.create_push_constant([
		params.tile_length.x, params.tile_length.y, DEPTH, params.time, cascade_index
	]))

	var fft_push_constant := OceanRenderingContext.create_push_constant([cascade_index])
	pipelines[&"fft_compute"].call(context, compute_list, fft_push_constant)
	pipelines[&"transpose"].call(context, compute_list, fft_push_constant)
	context.compute_list_add_barrier(compute_list)
	pipelines[&"fft_compute"].call(context, compute_list, fft_push_constant)

	pipelines[&"fft_unpack"].call(context, compute_list, OceanRenderingContext.create_push_constant([
		cascade_index, params.whitecap, params.foam_grow_rate, params.foam_decay_rate
	]))
	dispatch_count += 1

func schedule_update(delta: float, parameters: Array[OceanWaveCascadeParameters], flush_immediate: bool = false) -> void:
	if not ready_ok or parameters.is_empty() or context == null:
		return
	if pass_num_cascades_remaining > 0:
		var compute_list := context.compute_list_begin()
		for i in range(pass_num_cascades_remaining):
			_update_cascade(compute_list, i, pass_parameters)
		context.compute_list_end()
		pass_num_cascades_remaining = 0

	for i in range(parameters.size()):
		var params := parameters[i]
		params.time += delta
		params.foam_grow_rate = delta * params.foam_amount * 7.5
		params.foam_decay_rate = delta * maxf(0.5, 10.0 - params.foam_amount) * 1.15

	pass_parameters = parameters
	pass_num_cascades_remaining = parameters.size()
	if flush_immediate:
		var compute_list := context.compute_list_begin()
		while pass_num_cascades_remaining > 0:
			pass_num_cascades_remaining -= 1
			_update_cascade(compute_list, pass_num_cascades_remaining, pass_parameters)
		context.compute_list_end()

func dispose() -> void:
	ready_ok = false
	pass_num_cascades_remaining = 0
	pass_parameters.clear()
	pipelines.clear()
	descriptors.clear()
	if context != null:
		context.dispose()
		context.free()
		context = null

func _exit_tree() -> void:
	dispose()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		dispose()

static func JONSWAP_alpha(wind_speed: float = 20.0, fetch_length: float = 550e3) -> float:
	return 0.076 * pow(wind_speed * wind_speed / (fetch_length * G), 0.22)

static func JONSWAP_peak_angular_frequency(wind_speed: float = 20.0, fetch_length: float = 550e3) -> float:
	return 22.0 * pow(G * G / (wind_speed * fetch_length), 1.0 / 3.0)
