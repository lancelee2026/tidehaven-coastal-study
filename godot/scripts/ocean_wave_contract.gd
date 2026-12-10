extends RefCounted
class_name OceanWaveContract
## TE-OCEAN-ENERGY-01 · S2-B Single Authoritative Ocean Wave, Clock & Waterline Contract.
## Shared 1:1 between CPU (boat buoyancy, player waterline, shoreline splash timing) and
## GPU (coastal_ocean.gdshader low-frequency base wave).

const WAVE_DIRECTIONS := [
	Vector2(-0.970, 0.243),
	Vector2(-0.854, -0.520),
	Vector2(-0.574, 0.819),
]
const WAVE_NUMBER := [0.366, 0.588, 0.924, 1.47, 2.66]
const WAVE_HEIGHT := [0.105, 0.059, 0.041, 0.020, 0.010]

var waterline_y: float = 0.034
var surface_clock: float = 0.0
var wind: Vector2 = Vector2(-0.18, 0.05)
var swell: float = 1.0
var storm: float = 0.0
var fft_active: bool = false
var fft_map_size: int = 0
var fft_cascades: int = 0
var fft_update_hz: float = 0.0


func advance_clock(delta: float) -> float:
	surface_clock = fmod(surface_clock + maxf(delta, 0.0), 3600.0)
	return surface_clock


func sync_from_ocean_material(ocean_mat: ShaderMaterial) -> void:
	if ocean_mat == null:
		return
	var w_val: Variant = ocean_mat.get_shader_parameter("wind")
	if w_val is Vector2:
		wind = w_val
	var s_val: Variant = ocean_mat.get_shader_parameter("swell")
	if typeof(s_val) in [TYPE_FLOAT, TYPE_INT]:
		swell = float(s_val)
	var st_val: Variant = ocean_mat.get_shader_parameter("storm")
	if typeof(st_val) in [TYPE_FLOAT, TYPE_INT]:
		storm = float(st_val)
	var wl_val: Variant = ocean_mat.get_shader_parameter("waterline_y")
	if typeof(wl_val) in [TYPE_FLOAT, TYPE_INT]:
		waterline_y = float(wl_val)


func apply_clock_to_ocean_material(ocean_mat: ShaderMaterial) -> void:
	if ocean_mat == null:
		return
	ocean_mat.set_shader_parameter("boat_wave_clock_enabled", true)
	ocean_mat.set_shader_parameter("boat_wave_clock", surface_clock)


func sample_base_wave(x: float, z: float, clock_override: float = -1.0) -> float:
	## Deterministic CPU evaluation matching coastal_ocean.gdshader sample_wave() 1:1.
	var t := surface_clock if clock_override < 0.0 else clock_override
	var along := (wind + Vector2(0.0001, 0.0)).normalized()
	var across := Vector2(-along.y, along.x)
	var dirs := [
		WAVE_DIRECTIONS[0],
		WAVE_DIRECTIONS[1],
		WAVE_DIRECTIONS[2],
		(along + 0.41 * across).normalized(),
		(along - 0.63 * across).normalized(),
	]
	var height := 0.0
	var p := Vector2(x, z)
	for i in range(5):
		var gust := (0.69 + 2.0 * wind.length()) if i > 2 else 1.0
		var phase: float = WAVE_NUMBER[i] * dirs[i].dot(p) - t * sqrt(9.81 * WAVE_NUMBER[i]) * gust + float(i) * 1.87
		height += WAVE_HEIGHT[i] * sin(phase)
	return height * swell


func sample_water_height(x: float, z: float, depth_m: float = 5.0) -> float:
	## Authoritative world Y of the low-frequency sea surface at (x, z).
	var calm_shore := clampf((depth_m - 0.04) / 0.86, 0.0, 1.0)
	calm_shore = calm_shore * calm_shore * (3.0 - 2.0 * calm_shore)
	return waterline_y + sample_base_wave(x, z) * calm_shore


func sample_base_normal(x: float, z: float) -> Vector3:
	var eps := 0.18
	var hx := (sample_base_wave(x + eps, z) - sample_base_wave(x - eps, z)) / (2.0 * eps)
	var hz := (sample_base_wave(x, z + eps) - sample_base_wave(x, z - eps)) / (2.0 * eps)
	return Vector3(-hx, 1.0, -hz).normalized()


func get_summary() -> Dictionary:
	return {
		"waterlineY": waterline_y,
		"surfaceClock": snappedf(surface_clock, 0.001),
		"wind": [snappedf(wind.x, 0.001), snappedf(wind.y, 0.001)],
		"swell": snappedf(swell, 0.001),
		"storm": snappedf(storm, 0.001),
		"fftActive": fft_active,
		"fftMapSize": fft_map_size,
		"fftCascades": fft_cascades,
		"fftUpdateHz": fft_update_hz,
	}
