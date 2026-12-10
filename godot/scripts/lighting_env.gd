extends Node3D
class_name LightingEnvironment

# TE-G03 Calibrated Godot 4.7.2 Forward+ Lighting, Weather, Exposure & Quality-Tier Controller.
# - Loads 100% from res://assets/ (ZERO repo_root dependency).
# - Single global lighting/tone/SDFGI contract across ALL worlds (Cottage, Cafe, Grocery, Coexist):
#   ZERO per-room hidden fills or cottage-only GI hacks!
# - Recalibrated from TE-G02 external review:
#     1. Bedroom daytime readability lifted via natural SDFGI bounce (0.54) + sky bounce + softer SSAO (0.52).
#     2. Living room direct sun blowout tamed (SUN_ENERGY_SCALE 0.72, tonemap_white 7.5).
#     3. Table/bedside lamp hotspots softened (FIXED_SPOT/OMNI_ENERGY_SCALE 0.17/0.16, indirect 1.65).
#     4. Night dark-tone readability preserved without horizon blue-grey washout.
# - Drives unified day / overcast / night weather coupling onto ocean, terrain, rain windows, 3D rain, and hearth!

var env_presets: Dictionary = {}
var world_env: WorldEnvironment
var env_res: Environment
var cam_attrs: CameraAttributesPractical
var sun_light: DirectionalLight3D
var sky_mats: Dictionary = {}

# Bound environment shader materials (cleared on world reload)
var ocean_mat: Material = null
var terrain_mats: Array[ShaderMaterial] = []
var rain_window_mats: Array = []
var rain_drops_mat: ShaderMaterial = null
var rain_drops_node: Node3D = null
var hearth_fire_mat: ShaderMaterial = null

var current_weather: String = "day"
var gi_mode: String = "sdfgi" # "sdfgi", "voxelgi", "compatibility", "lightmap"
var is_compatibility_renderer: bool = false
var web_lightmap_enabled: bool = false
var lightmap_gi_node: LightmapGI = null
var lightmap_data_by_weather: Dictionary = {}
const UPSAMPLING_QUALITY := 0.77
const UPSAMPLING_FALLBACK := 0.67

var upsampling_enabled := false
var upsampling_scale := UPSAMPLING_QUALITY
var _fsr2_active := false
var _previous_scaling_mode: Viewport.Scaling3DMode
var _previous_taa := false

var quality_tier: String = "medium" # TE-G04/G05 recommended default: 1080p Medium / 720p High
var lock_exposure: bool = false
var sdfgi_flush_on_weather: bool = false # C0 ablated: toggling SDFGI off/on caused 50ms spikes; keep false unless night-residual requires flush!
var fixed_lights: Array = [] # [{light: Light3D, baseEnergy: float, buildingId: String, baseShadow: bool, visActive: bool, shadowActive: bool}]
var fixture_emissive_mats: Array = [] # [{mat: StandardMaterial3D, nightEnergy: float}]
var refl_probes: Array = []  # [ReflectionProbe]
var voxel_gis: Array = []    # [VoxelGI]
var fixtures_enabled: bool = true
var sea_art_a01_enabled: bool = false
var energy_opt_enabled: bool = true
var _probe_refresh_frames: int = 0
var _base_sun_dir: Vector3 = Vector3(0.49, 0.59, 0.63).normalized()
var _energy_submerged: bool = false
var _energy_last_cam: Vector3 = Vector3(INF, INF, INF)
var _energy_tick: int = 0

const FIXED_LIGHT_SHOW_DIST_M := 38.0
const FIXED_LIGHT_HIDE_DIST_M := 46.0
const FIXED_SHADOW_ON_DIST_M := 20.0
const FIXED_SHADOW_OFF_DIST_M := 26.0

# Documented single global intensity mapping contract (TE-G06 calibrated: tames floor highlight blowout & wall-base leak while preserving bedroom day >= 0.34!)
const FIXED_SPOT_ENERGY_SCALE := 0.165
const FIXED_OMNI_ENERGY_SCALE := 0.155
const FIXED_SPOT_INDIRECT_ENERGY := 1.65
const SUN_ENERGY_SCALE := 0.58
const SUN_INDIRECT_ENERGY := 1.62
const COASTAL_SKY_SHADER := preload("res://shaders/coastal_sky.gdshader")

func setup() -> void:
	is_compatibility_renderer = (RenderingServer.get_current_rendering_method() == "gl_compatibility")
	if is_compatibility_renderer:
		gi_mode = "compatibility"
	var presets_txt = FileAccess.get_file_as_string("res://assets/data/environment-presets.json")
	env_presets = JSON.parse_string(presets_txt)
	assert(env_presets is Dictionary and env_presets.has("modes"), "Invalid res://assets/data/environment-presets.json")

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.0
	env_res.tonemap_white = 8.5

	# Calibrated SDFGI: strong physical sky/sun indirect bounce with tightened bias to eliminate wall-base bright leak lines!
	env_res.sdfgi_enabled = true
	env_res.sdfgi_use_occlusion = true
	env_res.sdfgi_bounce_feedback = 0.66
	env_res.sdfgi_cascades = 4
	env_res.sdfgi_min_cell_size = 0.14
	env_res.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env_res.sdfgi_energy = 1.48
	env_res.sdfgi_normal_bias = 1.15
	env_res.sdfgi_probe_bias = 1.05

	env_res.ssil_enabled = true
	env_res.ssil_radius = 3.4
	env_res.ssil_intensity = 0.90

	# Clean contact SSAO at cabinet/wall bases without crushing corners
	env_res.ssao_enabled = true
	env_res.ssao_radius = 0.55
	env_res.ssao_intensity = 0.52

	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL

	var sdir0 = env_presets["sunDirection"]
	var sun_v0 = Vector3(float(sdir0[0]), float(sdir0[1]), float(sdir0[2])).normalized()
	var cloud_cfg = {
		"day":      {"cov": 0.53, "dens": 0.91, "lit": Color(1.28, 1.23, 1.16), "shd": Color(0.52, 0.61, 0.73), "haze": Color(0.75, 0.83, 0.89), "hstr": 0.30, "e": 1.0},
		"overcast": {"cov": 0.84, "dens": 0.88, "lit": Color(0.68, 0.72, 0.76), "shd": Color(0.36, 0.41, 0.47), "haze": Color(0.58, 0.64, 0.69), "hstr": 0.48, "e": 1.0},
		"night":    {"cov": 0.68, "dens": 0.76, "lit": Color(0.11, 0.15, 0.22), "shd": Color(0.03, 0.05, 0.09), "haze": Color(0.05, 0.08, 0.13), "hstr": 0.36, "e": 1.0},
	}

	for mode_id in ["day", "overcast", "night"]:
		var res_exr = "res://assets/sky/physical-" + mode_id + ".exr"
		var tex: Texture2D = null
		if ResourceLoader.exists(res_exr):
			var loaded = ResourceLoader.load(res_exr)
			if loaded is Texture2D:
				tex = loaded
		if tex == null:
			var img = Image.new()
			var bytes = FileAccess.get_file_as_bytes(res_exr)
			var err = img.load_exr_from_buffer(bytes)
			assert(err == OK, "Failed to load EXR buffer: " + res_exr)
			tex = ImageTexture.create_from_image(img)
		var sky_mat = ShaderMaterial.new()
		sky_mat.shader = COASTAL_SKY_SHADER
		sky_mat.set_shader_parameter("base_panorama", tex)
		sky_mat.set_shader_parameter("sun_direction", sun_v0)
		var cc: Dictionary = cloud_cfg[mode_id]
		sky_mat.set_shader_parameter("cloud_coverage", float(cc["cov"]))
		sky_mat.set_shader_parameter("cloud_density", float(cc["dens"]))
		sky_mat.set_shader_parameter("cloud_lit_color", cc["lit"])
		sky_mat.set_shader_parameter("cloud_shadow_color", cc["shd"])
		sky_mat.set_shader_parameter("horizon_haze_color", cc["haze"])
		sky_mat.set_shader_parameter("horizon_haze_strength", float(cc["hstr"]))
		sky_mat.set_shader_parameter("sky_energy", float(cc["e"]))
		var sky = Sky.new()
		sky.sky_material = sky_mat
		sky_mats[mode_id] = sky

	world_env.environment = env_res

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.auto_exposure_enabled = not is_compatibility_renderer
	cam_attrs.auto_exposure_scale = 0.31
	cam_attrs.auto_exposure_speed = 3.2
	cam_attrs.auto_exposure_min_sensitivity = 110.0
	cam_attrs.auto_exposure_max_sensitivity = 325.0
	world_env.camera_attributes = cam_attrs
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "WorldSun"
	var sdir = env_presets["sunDirection"]
	_base_sun_dir = Vector3(float(sdir[0]), float(sdir[1]), float(sdir[2])).normalized()
	sun_light.position = _base_sun_dir * 25.0
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 62.0
	sun_light.shadow_bias = 0.012
	sun_light.shadow_normal_bias = 0.85
	sun_light.shadow_blur = 1.35
	sun_light.light_angular_distance = 0.65
	sun_light.light_indirect_energy = SUN_INDIRECT_ENERGY
	add_child(sun_light)
	sun_light.look_at(Vector3.ZERO, Vector3.UP)

func register_ocean_material(mat: Material) -> void:
	ocean_mat = mat

func register_terrain_material(mat: ShaderMaterial) -> void:
	terrain_mats.append(mat)

func register_rain_window_material(mat: ShaderMaterial) -> void:
	if not rain_window_mats.has(mat):
		rain_window_mats.append(mat)

func register_rain_system(node: Node3D, mat: ShaderMaterial) -> void:
	rain_drops_node = node
	rain_drops_mat = mat

func register_hearth_material(mat: ShaderMaterial) -> void:
	hearth_fire_mat = mat

func clear_scene_bindings() -> void:
	fixed_lights.clear()
	fixture_emissive_mats.clear()
	refl_probes.clear()
	voxel_gis.clear()
	lightmap_gi_node = null
	lightmap_data_by_weather.clear()
	ocean_mat = null
	terrain_mats.clear()
	rain_window_mats.clear()
	rain_drops_mat = null
	rain_drops_node = null
	hearth_fire_mat = null

func register_fixed_light(light: Light3D, base_energy: float, building_id: String) -> void:
	fixed_lights.append({
		"light": light,
		"baseEnergy": base_energy,
		"buildingId": building_id,
		"baseShadow": light.shadow_enabled,
		"visActive": true,
		"shadowActive": light.shadow_enabled,
	})

func configure_fixed_shadow_fade(light: Light3D, range_m: float, budget: Dictionary, world_scale: float) -> void:
	if is_compatibility_renderer:
		return
	# Keep the full shadow inside the working light volume and near the
	# opening. Beyond that, the native renderer fades its opacity before
	# releasing the shadow pass. Direct light fades much farther away.
	light.distance_fade_enabled = true
	light.distance_fade_shadow = range_m + float(budget["marginM"]) * world_scale
	light.distance_fade_length = float(budget["fadeM"]) * world_scale
	light.distance_fade_begin = maxf(64.0, light.distance_fade_shadow + light.distance_fade_length)

func register_fixture_emissives(entries: Array) -> void:
	for e in entries:
		fixture_emissive_mats.append(e)

func register_reflection_probe(probe: ReflectionProbe) -> void:
	refl_probes.append(probe)

func register_voxel_gi(vgi: VoxelGI) -> void:
	voxel_gis.append(vgi)

func set_gi_mode(mode: String) -> void:
	gi_mode = mode
	_apply_quality_and_gi()

func set_quality_tier(tier: String) -> void:
	quality_tier = tier
	_apply_quality_and_gi()

func supports_upsampling() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus" and RenderingServer.get_rendering_device() != null


func set_upsampling_enabled(enabled: bool) -> void:
	upsampling_enabled = enabled and supports_upsampling()
	_apply_render_resolution()


func _apply_render_resolution() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var use_fsr2 := upsampling_enabled and quality_tier == "medium"
	# Reconfigure Godot's render buffers only on an actual mode transition.
	if use_fsr2 and not _fsr2_active:
		_previous_scaling_mode = vp.scaling_3d_mode
		_previous_taa = vp.use_taa
		vp.use_taa = false
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	elif _fsr2_active and not use_fsr2:
		vp.scaling_3d_mode = _previous_scaling_mode
		vp.use_taa = _previous_taa
	_fsr2_active = use_fsr2

	var low_scale := quality_tier == "low" if is_compatibility_renderer else quality_tier not in ["medium", "high"]
	vp.scaling_3d_scale = upsampling_scale if use_fsr2 else (0.75 if low_scale else 1.0)
	vp.msaa_3d = Viewport.MSAA_2X if quality_tier == "high" else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if use_fsr2 or quality_tier == "high" else Viewport.SCREEN_SPACE_AA_FXAA


func _apply_quality_and_gi() -> void:
	_apply_render_resolution()
	if is_compatibility_renderer:
		# WebGL2 / Compatibility explicit capability fallback: NO SDFGI, NO SSIL, NO SSAO, NO auto-exposure!
		env_res.sdfgi_enabled = false
		env_res.ssil_enabled = false
		env_res.ssao_enabled = false
		cam_attrs.auto_exposure_enabled = false
		if lock_exposure:
			env_res.tonemap_exposure = 1.0
		else:
			# Honest bounded fixed-curve exposure per weather (NO hidden room fills!)
			env_res.tonemap_exposure = 1.15 if current_weather == "day" else (1.10 if current_weather == "overcast" else 1.20)
		_sync_web_lightmap()
		for v in voxel_gis:
			if is_instance_valid(v):
				v.visible = false
		return

	if quality_tier == "high":
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 4
		env_res.ssil_enabled = (gi_mode == "sdfgi")
		env_res.ssao_enabled = true
	elif quality_tier == "medium":
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 3
		env_res.ssil_enabled = false
		env_res.ssao_enabled = true
	else: # "low": native render scale 0.75 + FXAA + SDFGI 2 cascades
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 2
		env_res.ssil_enabled = false
		env_res.ssao_enabled = false

	for v in voxel_gis:
		if is_instance_valid(v):
			v.visible = (gi_mode == "voxelgi")

func set_web_lightmap_enabled(enabled: bool) -> void:
	web_lightmap_enabled = enabled
	_sync_web_lightmap()

func register_lightmap_gi(lm: LightmapGI, data_map: Dictionary) -> void:
	lightmap_gi_node = lm
	lightmap_data_by_weather = data_map
	_sync_web_lightmap()

func _sync_web_lightmap() -> void:
	if lightmap_gi_node == null or not is_instance_valid(lightmap_gi_node):
		return
	if not web_lightmap_enabled:
		lightmap_gi_node.visible = false
		lightmap_gi_node.light_data = null
		return
	var target_key = "night" if current_weather == "night" else "day"
	var ldata = lightmap_data_by_weather.get(target_key, null)
	if ldata != null:
		lightmap_gi_node.light_data = ldata
		lightmap_gi_node.visible = true
	else:
		lightmap_gi_node.visible = false
		lightmap_gi_node.light_data = null

func set_lock_exposure(locked: bool) -> void:
	lock_exposure = locked
	cam_attrs.auto_exposure_enabled = (not locked) and (not is_compatibility_renderer)
	if locked:
		env_res.tonemap_exposure = 1.0
	elif is_compatibility_renderer:
		_apply_quality_and_gi()

func set_fixtures_enabled(enabled: bool) -> void:
	fixtures_enabled = enabled
	_sync_fixed_lights()

func _sync_fixed_lights() -> void:
	var m: Dictionary = env_presets["modes"][current_weather]
	var fix_scale = float(m.get("fixture", 0.0)) if fixtures_enabled else 0.0
	var lamps_on = fix_scale > 0.01
	for rec in fixed_lights:
		var l: Light3D = rec["light"]
		if is_instance_valid(l):
			var allow_vis: bool = (not energy_opt_enabled) or (not _energy_submerged and bool(rec.get("visActive", true)))
			var allow_shd: bool = bool(rec.get("baseShadow", false)) and ((not energy_opt_enabled) or (not _energy_submerged and bool(rec.get("shadowActive", true))))
			l.visible = lamps_on and allow_vis
			l.shadow_enabled = allow_shd
			l.light_energy = rec["baseEnergy"] * fix_scale if (lamps_on and allow_vis) else 0.0
	for em in fixture_emissive_mats:
		var mat: StandardMaterial3D = em["mat"]
		if is_instance_valid(mat):
			mat.emission_enabled = lamps_on
			mat.emission_energy_multiplier = float(em["nightEnergy"]) * fix_scale if lamps_on else 0.0

func _apply_sun_shadow_budget() -> void:
	if sun_light == null or not is_instance_valid(sun_light):
		return
	var m: Dictionary = env_presets["modes"].get(current_weather, {})
	var base_dist := float(m.get("directionalShadowDistanceM", 62.0))
	if not energy_opt_enabled:
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = base_dist
		return
	if current_weather == "night":
		# Night storm moonlight (energy=0.095) needs near-field cottage/coast shadows only; 1 orthogonal split cuts 4-split overhead by ~75% while preserving shadows.
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun_light.directional_shadow_max_distance = minf(base_dist, 26.0)
	elif _energy_submerged:
		# Underwater fog limits visibility to ~25-30m; 1 orthogonal split @ 28m keeps crisp reef/diver shadows without distant shadow passes.
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun_light.directional_shadow_max_distance = minf(base_dist, 28.0)
	else:
		sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun_light.directional_shadow_max_distance = base_dist

func update_energy_budget(camera_pos: Vector3, water_blend: float) -> void:
	if not energy_opt_enabled:
		return
	var next_sub := _energy_submerged
	if water_blend >= 0.85:
		next_sub = true
	elif water_blend <= 0.50:
		next_sub = false
	var sub_changed := (next_sub != _energy_submerged)
	_energy_tick += 1
	var cam_moved := _energy_last_cam.distance_squared_to(camera_pos) >= 1.0
	if not sub_changed and not cam_moved and (_energy_tick % 12 != 0):
		return
	_energy_submerged = next_sub
	_energy_last_cam = camera_pos
	if sub_changed:
		_apply_sun_shadow_budget()
	var m: Dictionary = env_presets["modes"].get(current_weather, {})
	var fix_scale = float(m.get("fixture", 0.0)) if fixtures_enabled else 0.0
	var lamps_on = fix_scale > 0.01
	for rec in fixed_lights:
		var l: Light3D = rec["light"]
		if not is_instance_valid(l):
			continue
		var dist := l.global_position.distance_to(camera_pos)
		var vis_a: bool = bool(rec.get("visActive", true))
		if vis_a and dist >= FIXED_LIGHT_HIDE_DIST_M:
			vis_a = false
		elif (not vis_a) and dist <= FIXED_LIGHT_SHOW_DIST_M:
			vis_a = true
		rec["visActive"] = vis_a
		var base_shd: bool = bool(rec.get("baseShadow", false))
		var shd_a: bool = bool(rec.get("shadowActive", base_shd))
		if base_shd:
			if shd_a and dist >= FIXED_SHADOW_OFF_DIST_M:
				shd_a = false
			elif (not shd_a) and dist <= FIXED_SHADOW_ON_DIST_M:
				shd_a = true
		else:
			shd_a = false
		rec["shadowActive"] = shd_a
		var final_vis := lamps_on and vis_a and (not _energy_submerged)
		var final_shd := base_shd and shd_a and (not _energy_submerged)
		if l.visible != final_vis:
			l.visible = final_vis
		if l.shadow_enabled != final_shd:
			l.shadow_enabled = final_shd
		l.light_energy = rec["baseEnergy"] * fix_scale if final_vis else 0.0

func set_sea_art_a01_enabled(enabled: bool) -> void:
	sea_art_a01_enabled = enabled
	if sky_mats.has("day"):
		var day_sky: Sky = sky_mats["day"]
		var sm: ShaderMaterial = day_sky.sky_material as ShaderMaterial
		if sm != null:
			if sea_art_a01_enabled:
				sm.set_shader_parameter("a01_art_weight", 1.0)
				sm.set_shader_parameter("cloud_coverage", 0.32)
				sm.set_shader_parameter("cloud_density", 0.82)
				sm.set_shader_parameter("cloud_lit_color", Color(1.38, 1.35, 1.28))
				sm.set_shader_parameter("cloud_shadow_color", Color(0.46, 0.68, 0.88))
				sm.set_shader_parameter("horizon_haze_color", Color(0.56, 0.82, 0.94))
				sm.set_shader_parameter("horizon_haze_strength", 0.15)
			else:
				sm.set_shader_parameter("a01_art_weight", 0.0)
				sm.set_shader_parameter("cloud_coverage", 0.53)
				sm.set_shader_parameter("cloud_density", 0.91)
				sm.set_shader_parameter("cloud_lit_color", Color(1.28, 1.23, 1.16))
				sm.set_shader_parameter("cloud_shadow_color", Color(0.52, 0.61, 0.73))
				sm.set_shader_parameter("horizon_haze_color", Color(0.75, 0.83, 0.89))
				sm.set_shader_parameter("horizon_haze_strength", 0.30)

func set_weather(mode_id: String) -> void:
	assert(env_presets["modes"].has(mode_id), "Unknown weather: " + mode_id)
	current_weather = mode_id
	var m: Dictionary = env_presets["modes"][mode_id]
	var sn = m.get("sunNormal", [0.0, 0.0, 0.0])
	var sun_mag = (float(sn[0]) + float(sn[1]) + float(sn[2])) / 3.0
	sun_light.directional_shadow_max_distance = float(m.get("directionalShadowDistanceM", 62.0))

	env_res.sky = sky_mats[mode_id]
	cam_attrs.auto_exposure_max_sensitivity = 270.0 if mode_id == "day" else 325.0
	if mode_id == "day":
		env_res.background_energy_multiplier = 0.88 if sea_art_a01_enabled else 0.83
		env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env_res.ambient_light_sky_contribution = 0.88
		env_res.ambient_light_energy = 1.24
		env_res.sdfgi_read_sky_light = true
		env_res.sdfgi_energy = 1.65
		env_res.fog_density = 0.0014 if sea_art_a01_enabled else 0.0018
		env_res.fog_sky_affect = 0.12
		env_res.fog_light_color = Color(0.68, 0.84, 0.92) if sea_art_a01_enabled else Color(0.64, 0.75, 0.82)
		env_res.fog_light_energy = 0.82 if sea_art_a01_enabled else 0.75
		sun_light.light_energy = max(0.05, sun_mag * SUN_ENERGY_SCALE)
		sun_light.light_color = Color(1.0, 0.955, 0.865) if sea_art_a01_enabled else Color(1.0, 0.95, 0.88)
		sun_light.light_angular_distance = 0.65
		sun_light.shadow_enabled = true
	elif mode_id == "overcast":
		env_res.background_energy_multiplier = 0.64
		env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env_res.ambient_light_sky_contribution = 0.68
		env_res.ambient_light_energy = 0.62
		env_res.sdfgi_read_sky_light = true
		env_res.sdfgi_energy = 1.05
		env_res.fog_density = 0.0052
		env_res.fog_sky_affect = 0.42
		env_res.fog_light_color = Color(0.46, 0.53, 0.58)
		env_res.fog_light_energy = 0.48
		sun_light.light_energy = 0.42
		sun_light.light_color = Color(0.84, 0.89, 0.94)
		sun_light.light_angular_distance = 2.8
		sun_light.shadow_enabled = true
	else: # night rainstorm
		# Preserves crisp night dark separation without blue-grey horizon washout
		env_res.background_energy_multiplier = 0.22
		env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env_res.ambient_light_color = Color(0.08, 0.13, 0.21)
		env_res.ambient_light_sky_contribution = 0.14
		env_res.ambient_light_energy = 0.13
		env_res.sdfgi_read_sky_light = false
		env_res.sdfgi_energy = 1.15
		env_res.fog_density = 0.0085
		env_res.fog_sky_affect = 0.58
		env_res.fog_light_color = Color(0.035, 0.062, 0.105)
		env_res.fog_light_energy = 0.05
		sun_light.light_energy = 0.095
		sun_light.light_color = Color(0.42, 0.58, 0.82)
		sun_light.light_angular_distance = 1.4
		sun_light.shadow_enabled = true

	# C0 ablated SDFGI flush toggle (only flush cascades when explicitly requested for A/B testing)
	if gi_mode == "sdfgi" and sdfgi_flush_on_weather:
		env_res.sdfgi_enabled = false
		env_res.sdfgi_enabled = true

	_apply_quality_and_gi()

	# Couple ocean shader (or StandardMaterial3D fallback on non-cottage scenes)
	if ocean_mat != null and is_instance_valid(ocean_mat):
		if ocean_mat is ShaderMaterial:
			var sm: ShaderMaterial = ocean_mat
			sm.set_shader_parameter("sun_direction", _base_sun_dir)
			if mode_id == "day":
				sm.set_shader_parameter("swell", 0.92)
				sm.set_shader_parameter("storm", 0.0)
				sm.set_shader_parameter("sunlight", 1.0)
				sm.set_shader_parameter("sea_roughness", 0.070 if sea_art_a01_enabled else 0.075)
				sm.set_shader_parameter("wind", Vector2(-0.55, 0.22))
				sm.set_shader_parameter("sky_zenith", Vector3(0.045, 0.28, 0.72) if sea_art_a01_enabled else Vector3(0.18, 0.39, 0.64))
				sm.set_shader_parameter("sky_horizon", Vector3(0.46, 0.76, 0.90) if sea_art_a01_enabled else Vector3(0.64, 0.76, 0.82))
				sm.set_shader_parameter("sun_color", Vector3(1.0, 0.93, 0.78) if sea_art_a01_enabled else Vector3(1.0, 0.92, 0.78))
				sm.set_shader_parameter("fog_color", Vector3(0.42, 0.72, 0.86) if sea_art_a01_enabled else Vector3(0.58, 0.71, 0.78))
				sm.set_shader_parameter("fog_extinction", 0.0019 if sea_art_a01_enabled else 0.0038)
				sm.set_shader_parameter("a01_art_weight", 1.0 if sea_art_a01_enabled else 0.0)
			elif mode_id == "overcast":
				sm.set_shader_parameter("swell", 1.18)
				sm.set_shader_parameter("storm", 0.48)
				sm.set_shader_parameter("sunlight", 0.22)
				sm.set_shader_parameter("sea_roughness", 0.13)
				sm.set_shader_parameter("wind", Vector2(-0.85, 0.34))
				sm.set_shader_parameter("sky_zenith", Vector3(0.24, 0.30, 0.36))
				sm.set_shader_parameter("sky_horizon", Vector3(0.46, 0.53, 0.57))
				sm.set_shader_parameter("sun_color", Vector3(0.82, 0.88, 0.92))
				sm.set_shader_parameter("fog_color", Vector3(0.43, 0.50, 0.55))
				sm.set_shader_parameter("fog_extinction", 0.0072)
				sm.set_shader_parameter("a01_art_weight", 0.30 if sea_art_a01_enabled else 0.0)
			else:
				sm.set_shader_parameter("swell", 1.48)
				sm.set_shader_parameter("storm", 1.0)
				sm.set_shader_parameter("sunlight", 0.14)
				sm.set_shader_parameter("sea_roughness", 0.17)
				sm.set_shader_parameter("wind", Vector2(-1.25, 0.52))
				sm.set_shader_parameter("sky_zenith", Vector3(0.006, 0.013, 0.026))
				sm.set_shader_parameter("sky_horizon", Vector3(0.012, 0.022, 0.038))
				sm.set_shader_parameter("sun_color", Vector3(0.28, 0.42, 0.64))
				sm.set_shader_parameter("fog_color", Vector3(0.008, 0.016, 0.028))
				sm.set_shader_parameter("fog_extinction", 0.016)
				sm.set_shader_parameter("a01_art_weight", 0.0)
		elif ocean_mat is StandardMaterial3D:
			var std: StandardMaterial3D = ocean_mat
			if mode_id == "day":
				std.albedo_color = Color(0.09, 0.30, 0.38, 1.0)
			elif mode_id == "overcast":
				std.albedo_color = Color(0.07, 0.18, 0.24, 1.0)
			else:
				std.albedo_color = Color(0.015, 0.045, 0.08, 1.0)

	# Couple coastal terrain wetness
	var ground_wetness := 0.0 if mode_id == "day" else (0.42 if mode_id == "overcast" else 0.90)
	var a01_terrain_w := 1.0 if (sea_art_a01_enabled and mode_id != "night") else 0.0
	for material in terrain_mats:
		if is_instance_valid(material):
			material.set_shader_parameter("rain_wetness", ground_wetness)
			material.set_shader_parameter("a01_art_weight", a01_terrain_w)

	# Couple rain windows (ZERO streaks in day; subtle mist/drips in overcast; full storm beads+trails at night)
	var rw_rain = 0.0 if mode_id == "day" else (0.38 if mode_id == "overcast" else 1.0)
	var rw_mist = 0.0 if mode_id == "day" else (0.18 if mode_id == "overcast" else 0.42)
	var rw_glow = 0.0 if mode_id == "day" else (0.10 if mode_id == "overcast" else 0.62)
	for rmat in rain_window_mats:
		if is_instance_valid(rmat):
			rmat.set_shader_parameter("rain_amount", rw_rain)
			rmat.set_shader_parameter("mist_amount", rw_mist)
			rmat.set_shader_parameter("interior_glow_strength", rw_glow)

	# Couple GPU 3D rain streaks
	var drop_int = 0.0 if mode_id == "day" else (0.36 if mode_id == "overcast" else 0.95)
	if rain_drops_mat != null and is_instance_valid(rain_drops_mat):
		rain_drops_mat.set_shader_parameter("rain_intensity", drop_int)
		rain_drops_mat.set_shader_parameter("wind_slant", Vector2(-1.4, 0.5) if mode_id == "overcast" else Vector2(-2.6, 1.0))
	if rain_drops_node != null and is_instance_valid(rain_drops_node):
		rain_drops_node.visible = (drop_int > 0.01)

	# Couple hearth flame brightness boost at night
	if hearth_fire_mat != null and is_instance_valid(hearth_fire_mat):
		hearth_fire_mat.set_shader_parameter("night_boost", 0.35 if mode_id == "day" else (0.72 if mode_id == "overcast" else 1.0))

	_sync_fixed_lights()
	_apply_sun_shadow_budget()
	trigger_probe_refresh()

func trigger_probe_refresh() -> void:
	for p in refl_probes:
		if is_instance_valid(p):
			p.update_mode = ReflectionProbe.UPDATE_ALWAYS
	_probe_refresh_frames = 1

func refresh_reflection_probes() -> void:
	trigger_probe_refresh()

func _process(_delta: float) -> void:
	if _probe_refresh_frames > 0:
		_probe_refresh_frames -= 1
		if _probe_refresh_frames == 0:
			for p in refl_probes:
				if is_instance_valid(p):
					p.update_mode = ReflectionProbe.UPDATE_ONCE

func get_state_dict() -> Dictionary:
	return {
		"weather": current_weather,
		"giMode": gi_mode,
		"qualityTier": quality_tier,
		"fixedLights": fixed_lights.size(),
		"fixturesEnabled": fixtures_enabled,
		"reflectionProbes": refl_probes.size(),
		"voxelGis": voxel_gis.size(),
		"lockExposure": lock_exposure,
		"sdfgiEnabled": env_res.sdfgi_enabled,
		"sdfgiCascades": env_res.sdfgi_cascades,
		"sdfgiBounceFeedback": env_res.sdfgi_bounce_feedback,
		"ssilEnabled": env_res.ssil_enabled,
		"ssaoEnabled": env_res.ssao_enabled,
		"sunEnergy": snapped(sun_light.light_energy, 0.001),
		"rainWindowCount": rain_window_mats.size(),
		"rainActive": rain_drops_node != null and is_instance_valid(rain_drops_node) and rain_drops_node.visible,
	}
