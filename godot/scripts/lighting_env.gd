extends Node3D
class_name LightingEnvironment

# Self-Contained Godot 4.7.2 Forward+ Lighting, Weather, Exposure & Native Quality-Tier Controller.
# - Loads 100% from res://assets/ (ZERO repo_root dependency!).
# - Unified intensity mapping across ALL worlds (Cottage, Cafe, Grocery, Lab, Coexist):
#   ZERO per-building GI, exposure, or hidden-fill hacks!
# - Supports High / Medium / Low native quality tiers (render scaling + SSIL/SSAO/SDFGI),
#   plus optional local VoxelGI control mode (mutually exclusive with SDFGI).

var env_presets: Dictionary = {}
var world_env: WorldEnvironment
var env_res: Environment
var cam_attrs: CameraAttributesPractical
var sun_light: DirectionalLight3D
var sky_mats: Dictionary = {}
var ocean_mat: StandardMaterial3D = null

var current_weather: String = "day"
var gi_mode: String = "sdfgi" # "sdfgi", "voxelgi"
var quality_tier: String = "high" # "high", "medium", "low"
var lock_exposure: bool = false
var fixed_lights: Array = [] # [{light: Light3D, baseEnergy: float, buildingId: String}]
var fixture_emissive_mats: Array = [] # [{mat: StandardMaterial3D, nightEnergy: float}]
var refl_probes: Array = []  # [ReflectionProbe]
var voxel_gis: Array = []    # [VoxelGI]
var fixtures_enabled: bool = true
var _probe_refresh_frames: int = 0

# Documented single global intensity mapping contract (zero per-room overrides!)
const FIXED_SPOT_ENERGY_SCALE := 0.24
const FIXED_OMNI_ENERGY_SCALE := 0.22
const FIXED_SPOT_INDIRECT_ENERGY := 1.25
const SUN_ENERGY_SCALE := 0.90
const SUN_INDIRECT_ENERGY := 1.0

func setup() -> void:
	var presets_txt = FileAccess.get_file_as_string("res://assets/data/environment-presets.json")
	env_presets = JSON.parse_string(presets_txt)
	assert(env_presets is Dictionary and env_presets.has("modes"), "Invalid res://assets/data/environment-presets.json")

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.0
	env_res.tonemap_white = 6.0

	# Calibrated SDFGI (accepted dynamic-occlusion boundary per TE-G02 §4/§6)
	env_res.sdfgi_enabled = true
	env_res.sdfgi_use_occlusion = true
	env_res.sdfgi_bounce_feedback = 0.38
	env_res.sdfgi_cascades = 4
	env_res.sdfgi_min_cell_size = 0.14
	env_res.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env_res.sdfgi_energy = 1.0
	env_res.sdfgi_normal_bias = 1.45
	env_res.sdfgi_probe_bias = 1.35

	env_res.ssil_enabled = true
	env_res.ssil_radius = 2.8
	env_res.ssil_intensity = 0.72

	env_res.ssao_enabled = true
	env_res.ssao_radius = 0.75
	env_res.ssao_intensity = 0.85

	env_res.fog_enabled = true
	env_res.fog_mode = Environment.FOG_MODE_EXPONENTIAL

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
		var sky_mat = PanoramaSkyMaterial.new()
		sky_mat.panorama = tex
		var sky = Sky.new()
		sky.sky_material = sky_mat
		sky_mats[mode_id] = sky

	world_env.environment = env_res

	cam_attrs = CameraAttributesPractical.new()
	cam_attrs.auto_exposure_enabled = true
	cam_attrs.auto_exposure_scale = 0.24
	cam_attrs.auto_exposure_speed = 3.0
	cam_attrs.auto_exposure_min_sensitivity = 80.0
	cam_attrs.auto_exposure_max_sensitivity = 320.0
	world_env.camera_attributes = cam_attrs
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "WorldSun"
	var sdir = env_presets["sunDirection"]
	var vdir = Vector3(float(sdir[0]), float(sdir[1]), float(sdir[2])).normalized()
	sun_light.position = vdir * 25.0
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_max_distance = 62.0
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 0.65
	sun_light.light_angular_distance = 0.53
	sun_light.light_indirect_energy = SUN_INDIRECT_ENERGY
	add_child(sun_light)
	sun_light.look_at(Vector3.ZERO, Vector3.UP)

func register_ocean_material(mat: StandardMaterial3D) -> void:
	ocean_mat = mat

func clear_scene_bindings() -> void:
	fixed_lights.clear()
	fixture_emissive_mats.clear()
	refl_probes.clear()
	voxel_gis.clear()
	ocean_mat = null

func register_fixed_light(light: Light3D, base_energy: float, building_id: String) -> void:
	fixed_lights.append({"light": light, "baseEnergy": base_energy, "buildingId": building_id})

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

func _apply_quality_and_gi() -> void:
	var vp = get_viewport()
	if quality_tier == "high":
		if vp:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 4
		env_res.ssil_enabled = (gi_mode == "sdfgi")
		env_res.ssao_enabled = true
	elif quality_tier == "medium":
		if vp:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 3
		env_res.ssil_enabled = false
		env_res.ssao_enabled = true
	else: # "low": native render scale 0.75 + MSAA OFF + SDFGI 2 cascades (keeps GI active, honest quality trade-off!)
		if vp:
			vp.scaling_3d_scale = 0.75
			vp.msaa_3d = Viewport.MSAA_DISABLED
		env_res.sdfgi_enabled = (gi_mode == "sdfgi")
		env_res.sdfgi_cascades = 2
		env_res.ssil_enabled = false
		env_res.ssao_enabled = false

	for v in voxel_gis:
		if is_instance_valid(v):
			v.visible = (gi_mode == "voxelgi")

func set_lock_exposure(locked: bool) -> void:
	lock_exposure = locked
	_apply_exposure_policy()

func _apply_exposure_policy() -> void:
	if lock_exposure or current_weather == "night":
		cam_attrs.auto_exposure_enabled = false
		env_res.tonemap_exposure = 1.0
	else:
		cam_attrs.auto_exposure_enabled = true
		env_res.tonemap_exposure = 1.0

func set_fixtures_enabled(enabled: bool) -> void:
	fixtures_enabled = enabled
	set_weather(current_weather)

func refresh_reflection_probes() -> void:
	_probe_refresh_frames = 3
	for p in refl_probes:
		if is_instance_valid(p):
			p.update_mode = ReflectionProbe.UPDATE_ALWAYS

func _process(_delta: float) -> void:
	if _probe_refresh_frames > 0:
		_probe_refresh_frames -= 1
		if _probe_refresh_frames == 0:
			for p in refl_probes:
				if is_instance_valid(p):
					p.update_mode = ReflectionProbe.UPDATE_ONCE

func set_weather(mode_id: String, flush_sdfgi: bool = true) -> void:
	assert(env_presets["modes"].has(mode_id), "Unknown weather mode: " + mode_id)
	var prev_weather = current_weather
	current_weather = mode_id
	var p = env_presets["modes"][mode_id]
	env_res.sky = sky_mats[mode_id]
	env_res.sdfgi_read_sky_light = (mode_id != "night")
	if flush_sdfgi and gi_mode == "sdfgi" and prev_weather != mode_id:
		# Flush stale daytime sky irradiance cached in SDFGI cascades when weather changes
		env_res.sdfgi_enabled = false
		env_res.sdfgi_enabled = true

	if mode_id == "night":
		env_res.fog_light_color = Color(0.012, 0.025, 0.045)
		env_res.fog_light_energy = 0.04
		env_res.fog_density = 0.0055
		env_res.fog_sky_affect = 0.35
	elif mode_id == "overcast":
		env_res.fog_light_color = Color.html(p["fogColor"])
		env_res.fog_light_energy = 0.55
		env_res.fog_density = float(p["fog"]) * 0.72
		env_res.fog_sky_affect = 0.65
	else:
		env_res.fog_light_color = Color.html(p["fogColor"])
		env_res.fog_light_energy = 0.85
		env_res.fog_density = float(p["fog"]) * 0.42
		env_res.fog_sky_affect = 0.35

	var sn = p["sunNormal"]
	var strength = max(float(sn[0]), max(float(sn[1]), float(sn[2])))
	if strength > 0.01:
		sun_light.visible = true
		sun_light.light_energy = strength * SUN_ENERGY_SCALE
		sun_light.light_color = Color(float(sn[0]) / strength, float(sn[1]) / strength, float(sn[2]) / strength)
	else:
		sun_light.visible = false
		sun_light.light_energy = 0.0

	var fix_lvl = float(p["fixture"]) if fixtures_enabled else 0.0
	for item in fixed_lights:
		if is_instance_valid(item["light"]):
			item["light"].visible = fix_lvl > 0.001
			item["light"].light_energy = item["baseEnergy"] * fix_lvl
	for fe in fixture_emissive_mats:
		if is_instance_valid(fe["mat"]):
			fe["mat"].emission_energy_multiplier = float(fe["nightEnergy"]) * fix_lvl

	if ocean_mat != null:
		if mode_id == "night":
			ocean_mat.albedo_color = Color(0.006, 0.014, 0.024)
			ocean_mat.roughness = 0.42
			ocean_mat.metallic = 0.05
		elif mode_id == "overcast":
			ocean_mat.albedo_color = Color(0.11, 0.24, 0.29)
			ocean_mat.roughness = 0.36
			ocean_mat.metallic = 0.22
		else:
			ocean_mat.albedo_color = Color.html("#246c79")
			ocean_mat.roughness = 0.26
			ocean_mat.metallic = 0.28

	_apply_exposure_policy()
	refresh_reflection_probes()

func _exit_tree() -> void:
	clear_scene_bindings()
	sky_mats.clear()
	if env_res != null:
		env_res.sky = null
	if world_env != null:
		world_env.environment = null
		world_env.camera_attributes = null
