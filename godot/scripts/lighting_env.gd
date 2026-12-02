extends Node3D
class_name LightingEnvironment

# Calibrated Godot 4.7 Forward+ Lighting, Weather, Exposure & GI Mode Controller.
# - Fixes prior Plan B visual issues:
#   1. Calibrated SDFGI bounce_feedback (0.38) & energy (1.0) -> natural wood bounce, NO orange oversaturation.
#   2. Bounded CameraAttributesPractical auto-exposure (scale=0.24, min=80, max=320) -> airy interior without clipped exterior sky.
#   3. Locked 0 EV diagnostic mode (lock_exposure=true) for fair exposure-locked comparison.
#   4. Coastal fog matching environment-presets.json (eliminates bright blue-grey night horizon band).
#   5. Clean switch between SDFGI, VoxelGI (local interior control), and Low-Tier (no SDFGI/SSIL).

var env_presets: Dictionary = {}
var world_env: WorldEnvironment
var env_res: Environment
var cam_attrs: CameraAttributesPractical
var sun_light: DirectionalLight3D
var sky_mats: Dictionary = {}
var ocean_mat: StandardMaterial3D = null

var current_weather: String = "day"
var gi_mode: String = "sdfgi" # "sdfgi", "voxelgi", "low"
var lock_exposure: bool = false
var fixed_lights: Array = [] # [{light: SpotLight3D, baseEnergy: float, buildingId: String}]
var refl_probes: Array = []  # [ReflectionProbe]
var voxel_gis: Array = []    # [VoxelGI]
var fixtures_enabled: bool = true
var _probe_refresh_frames: int = 0

# Documented single intensity mapping contract (zero per-room overrides!)
const FIXED_SPOT_ENERGY_SCALE := 0.24
const FIXED_SPOT_INDIRECT_ENERGY := 1.25
const SUN_ENERGY_SCALE := 0.90
const SUN_INDIRECT_ENERGY := 1.0

func setup(repo_root: String) -> void:
	var presets_path = repo_root.path_join("web/engine/environment-presets.json")
	env_presets = JSON.parse_string(FileAccess.get_file_as_string(presets_path))

	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.0
	env_res.tonemap_white = 6.0

	# Calibrated SDFGI: avoids thin-wall seam leak & orange oversaturation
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
		var exr_path = repo_root.path_join("web/assets/te03/physical-" + mode_id + ".exr")
		var img = Image.new()
		var err = img.load(exr_path)
		assert(err == OK, "Failed to load physical sky EXR: " + exr_path)
		var sky_mat = PanoramaSkyMaterial.new()
		sky_mat.panorama = ImageTexture.create_from_image(img)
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
	sun_light.directional_shadow_max_distance = 55.0
	sun_light.shadow_bias = 0.025
	sun_light.shadow_normal_bias = 0.65
	sun_light.light_angular_distance = 0.53 # ~0.00918 rad
	sun_light.light_indirect_energy = SUN_INDIRECT_ENERGY
	add_child(sun_light)
	sun_light.look_at(Vector3.ZERO, Vector3.UP)

func register_ocean_material(mat: StandardMaterial3D) -> void:
	ocean_mat = mat

func clear_scene_bindings() -> void:
	fixed_lights.clear()
	refl_probes.clear()
	voxel_gis.clear()

func register_fixed_light(light: SpotLight3D, base_energy: float, building_id: String) -> void:
	fixed_lights.append({"light": light, "baseEnergy": base_energy, "buildingId": building_id})

func register_reflection_probe(probe: ReflectionProbe) -> void:
	refl_probes.append(probe)

func register_voxel_gi(vgi: VoxelGI) -> void:
	voxel_gis.append(vgi)

func set_gi_mode(mode: String) -> void:
	gi_mode = mode
	if mode == "sdfgi":
		env_res.sdfgi_enabled = true
		env_res.ssil_enabled = true
		env_res.ssao_enabled = true
		for v in voxel_gis:
			if is_instance_valid(v): v.visible = false
	elif mode == "voxelgi":
		env_res.sdfgi_enabled = false
		env_res.ssil_enabled = false
		env_res.ssao_enabled = true
		for v in voxel_gis:
			if is_instance_valid(v): v.visible = true
	elif mode == "low":
		env_res.sdfgi_enabled = false
		env_res.ssil_enabled = false
		env_res.ssao_enabled = false
		for v in voxel_gis:
			if is_instance_valid(v): v.visible = false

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

func set_weather(mode_id: String) -> void:
	assert(env_presets["modes"].has(mode_id), "Unknown weather mode: " + mode_id)
	current_weather = mode_id
	var p = env_presets["modes"][mode_id]
	env_res.sky = sky_mats[mode_id]
	env_res.sdfgi_read_sky_light = (mode_id != "night")
	if gi_mode == "sdfgi":
		# Flush stale sky irradiance cached in SDFGI cascades when weather changes (day <-> night)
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
	ocean_mat = null
	if env_res != null:
		env_res.sky = null
	if world_env != null:
		world_env.environment = null
		world_env.camera_attributes = null
