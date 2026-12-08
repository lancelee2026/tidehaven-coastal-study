extends Node3D
class_name DiveExperienceG27

## TE-G27-DIVE-EXPERIENCE-PRODUCTION: Optional opt-in (--g27-dive-experience) scuba dive immersion.
## - Shares the existing G21 N / --scuba-audio breathing system (audio_environment.gd);
##   zero duplicate audio systems, zero oxygen timer, zero survival penalties, zero save changes.
## - Ports bluetime@72c124f6 DiverBubbles (surface-bubbles.ts): breath-synchronized regulator
##   exhalation bubble surges using a fixed-capacity MultiMeshInstance3D pool (1 draw call,
##   zero unbounded node creation), Snell's-law total internal reflection & oblate bubble wobble.
## - Optional, toggleable (KEY_Y) ultra-low-occlusion first-person dive mask perimeter frame
##   that leaves >92% of the center viewport untouched and hides automatically in freedive or air.

const BUBBLE_SHADER_PATH := "res://shaders/reef_bubble_g27.gdshader"
const MASK_SHADER_PATH := "res://shaders/dive_mask_rim_g27.gdshader"
const WATERLINE_Y := 0.034

# Exact bluetime@72c124f6 DiverBubbles exhalation surge packet counts (148 base bubbles/breath)
const PACKETS := [16, 26, 30, 26, 21, 15, 9, 5]
const MAX_BUBBLES := 420

var world_loader = null
var coast_stream = null
var audio_env = null

var enabled := true
var mask_rim_enabled := true
var paused := false
var _stopping := false
var _sim_time := 0.0
var _solar := 1.0
var _sun := Vector3(0.49, 0.59, 0.63)

var _bubble_mmi: MultiMeshInstance3D = null
var _bubble_mat: ShaderMaterial = null
var _pool_cursor := 0
var _pool_births := PackedFloat32Array()
var _pool_lifetimes := PackedFloat32Array()
var _queued: Array = [] # [{at, radius, seed, side}]
var _queued_idx := 0

var _mask_layer: CanvasLayer = null
var _mask_rect: ColorRect = null
var _mask_mat: ShaderMaterial = null
var _mask_alpha := 0.0
var _breath_pulse := 0.0

var _rng := RandomNumberGenerator.new()
var _last_submerged := false
var _last_scuba := false

# Telemetry counters (read-only)
var breaths_synced := 0
var total_bubbles_spawned := 0
var last_active_bubbles := 0
var last_breath_at := -1.0


func setup(p_world_loader, p_audio_env) -> void:
	world_loader = p_world_loader
	audio_env = p_audio_env
	coast_stream = p_world_loader.reef_water.g20_stream if (p_world_loader != null and p_world_loader.reef_water != null) else null
	_rng.seed = 27082026

	_pool_births.resize(MAX_BUBBLES)
	_pool_births.fill(-40.0)
	_pool_lifetimes.resize(MAX_BUBBLES)
	_pool_lifetimes.fill(3.5)

	_build_bubble_pool()
	_build_mask_overlay()

	if audio_env != null and audio_env.has_signal("scuba_breath_started"):
		if not audio_env.scuba_breath_started.is_connected(_on_scuba_breath_started):
			audio_env.scuba_breath_started.connect(_on_scuba_breath_started)


func _build_bubble_pool() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_BUBBLES
	for i in MAX_BUBBLES:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(-40.0, 0.01, 0.5, 0.0))
		mm.set_instance_color(i, Color(0.0, 0.0, 0.0, 1.0))

	var shader := load(BUBBLE_SHADER_PATH) as Shader
	if shader != null:
		_bubble_mat = ShaderMaterial.new()
		_bubble_mat.shader = shader
		_bubble_mat.set_shader_parameter("waterline", WATERLINE_Y)
		_bubble_mat.set_shader_parameter("solar_weight", _solar)
		_bubble_mat.set_shader_parameter("sun_direction", _sun)

	_bubble_mmi = MultiMeshInstance3D.new()
	_bubble_mmi.name = "ScubaBreathBubbles"
	_bubble_mmi.multimesh = mm
	_bubble_mmi.material_override = _bubble_mat
	_bubble_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_bubble_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Wide bounds so moving diver plumes never frustum-cull prematurely
	_bubble_mmi.custom_aabb = AABB(Vector3(-400.0, -60.0, -400.0), Vector3(800.0, 80.0, 800.0))
	_bubble_mmi.visible = false
	add_child(_bubble_mmi)


func _build_mask_overlay() -> void:
	var shader := load(MASK_SHADER_PATH) as Shader
	if shader == null:
		return
	_mask_layer = CanvasLayer.new()
	_mask_layer.name = "G27DiveMaskLayer"
	_mask_layer.layer = 4
	add_child(_mask_layer)

	_mask_mat = ShaderMaterial.new()
	_mask_mat.shader = shader
	_mask_mat.set_shader_parameter("mask_alpha", 0.0)
	_mask_mat.set_shader_parameter("breath_pulse", 0.0)

	_mask_rect = ColorRect.new()
	_mask_rect.name = "DiveMaskRim"
	_mask_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mask_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mask_rect.material = _mask_mat
	_mask_rect.visible = false
	_mask_layer.add_child(_mask_rect)


func toggle_mask_rim() -> bool:
	mask_rim_enabled = not mask_rim_enabled
	return mask_rim_enabled


func set_paused(is_paused: bool) -> void:
	paused = is_paused


func stop_for_exit() -> void:
	_stopping = true
	_clear_bubbles()
	if _bubble_mmi != null:
		_bubble_mmi.visible = false
	if _mask_rect != null:
		_mask_rect.visible = false
	if audio_env != null and is_instance_valid(audio_env) and audio_env.has_signal("scuba_breath_started"):
		if audio_env.scuba_breath_started.is_connected(_on_scuba_breath_started):
			audio_env.scuba_breath_started.disconnect(_on_scuba_breath_started)


func _clear_bubbles() -> void:
	_queued.clear()
	_queued_idx = 0
	_pool_births.fill(-40.0)
	last_active_bubbles = 0
	if _bubble_mmi != null and _bubble_mmi.multimesh != null:
		var mm := _bubble_mmi.multimesh
		for i in MAX_BUBBLES:
			mm.set_instance_custom_data(i, Color(-40.0, 0.01, 0.5, 0.0))


func _on_scuba_breath_started(_breath_idx: int, _clip_duration: float, dominant_side: float) -> void:
	if _stopping or paused or not _last_submerged or not _last_scuba:
		return
	_queue_breath_plume(_sim_time, dominant_side)


func _queue_breath_plume(start_t: float, dominant_side: float) -> void:
	_queued.clear()
	_queued_idx = 0
	var vol := 0.85 + _rng.randf() * 0.22
	var delay := 0.06
	for count in PACKETS:
		var sz := int(round(float(count) * vol))
		for _i in sz:
			var seed_v := _rng.randf()
			var kind := _rng.randf()
			var radius := (0.0036 + 0.0082 * seed_v) if kind < 0.63 else ((0.012 + 0.014 * seed_v) if kind < 0.91 else (0.027 + 0.022 * seed_v))
			var side := dominant_side if _rng.randf() < 0.78 else -dominant_side
			_queued.append({
				"at": start_t + delay + _rng.randf() * 0.14,
				"radius": radius,
				"seed": seed_v,
				"side": side,
			})
		delay += 0.115 + _rng.randf() * 0.075
	_queued.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["at"]) < float(b["at"]))
	breaths_synced += 1
	last_breath_at = start_t
	_breath_pulse = 1.0


func update(delta: float, camera: Camera3D, indoors: bool, water_mix: float) -> void:
	if _stopping or paused or camera == null:
		return
	var dt := clampf(delta, 0.0, 0.05)

	var scuba_on: bool = audio_env != null and bool(audio_env.scuba_gear_mode)
	var submerged := (not indoors) and water_mix > 0.45 and camera.global_position.y < WATERLINE_Y - 0.10
	_last_submerged = submerged
	_last_scuba = scuba_on

	# Clear cleanly whenever surfaced, on land, or switching back to quiet freedive
	if not submerged or not scuba_on:
		if not _queued.is_empty():
			_queued.clear()
			_queued_idx = 0
		if not submerged and last_active_bubbles > 0:
			_clear_bubbles()

	# Smooth first-person low-occlusion mask perimeter fade (only underwater in scuba mode when enabled)
	var want_mask := 1.0 if (submerged and scuba_on and mask_rim_enabled) else 0.0
	_mask_alpha = lerpf(_mask_alpha, want_mask, 1.0 - exp(-dt * (5.0 if want_mask > 0.5 else 8.0)))
	_breath_pulse = maxf(0.0, _breath_pulse - dt * 0.85)
	if _mask_rect != null and _mask_mat != null:
		_mask_rect.visible = _mask_alpha > 0.005
		if _mask_rect.visible:
			_mask_mat.set_shader_parameter("mask_alpha", _mask_alpha)
			_mask_mat.set_shader_parameter("breath_pulse", _breath_pulse)

	# Sync solar lighting from CoastWorldStream
	if coast_stream != null and is_instance_valid(coast_stream):
		_solar = float(coast_stream._solar)
		_sun = coast_stream._sun

	# Advance simulation clock only when underwater or bubbles still rising
	if not submerged and last_active_bubbles == 0:
		if _bubble_mmi != null:
			_bubble_mmi.visible = false
		return

	_sim_time += dt

	# Emit queued bubbles synchronized to the active regulator exhalation surge
	if submerged and scuba_on and _queued_idx < _queued.size() and _bubble_mmi != null and _bubble_mmi.multimesh != null:
		var mm := _bubble_mmi.multimesh
		var cam_pos := camera.global_position
		var cam_basis := camera.global_basis
		var forward := -cam_basis.z
		var right := cam_basis.x
		var up := cam_basis.y
		while _queued_idx < _queued.size():
			var item: Dictionary = _queued[_queued_idx]
			if float(item["at"]) > _sim_time:
				break
			_queued_idx += 1
			var idx := _pool_cursor % MAX_BUBBLES
			_pool_cursor += 1
			var rad := float(item["radius"])
			var seed_v := float(item["seed"])
			var side := float(item["side"])
			# Release from side-below cheek regulator ports ahead of lens so bubbles rise cleanly past peripheral/forward view
			var ahead := 0.96 + (_rng.randf() - 0.5) * 0.24 + rad * 1.4
			var lateral := side * 0.24 + (_rng.randf() - 0.5) * 0.16
			var drop := -0.27 + (_rng.randf() - 0.5) * 0.11
			var spawn_pos := cam_pos + forward * ahead + right * lateral + up * drop
			spawn_pos.y = minf(spawn_pos.y, WATERLINE_Y - 0.16)

			var spread := side * (0.11 + 0.22 * _rng.randf()) + (_rng.randf() - 0.5) * 0.28
			var depth_drift := (_rng.randf() - 0.38) * 0.44
			var flow_vec := right * spread + forward * depth_drift

			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, spawn_pos))
			mm.set_instance_custom_data(idx, Color(float(item["at"]), rad, seed_v, flow_vec.x))
			mm.set_instance_color(idx, Color(flow_vec.z, 0.0, 0.0, 1.0))
			_pool_births[idx] = float(item["at"])
			_pool_lifetimes[idx] = 2.9 + seed_v * 2.1
			total_bubbles_spawned += 1

	# Count active live bubbles
	var active := 0
	for i in MAX_BUBBLES:
		var b := _pool_births[i]
		if b >= 0.0:
			var age := _sim_time - b
			if age >= 0.0 and age < _pool_lifetimes[i]:
				active += 1
	last_active_bubbles = active

	if _bubble_mmi != null and _bubble_mat != null:
		_bubble_mmi.visible = active > 0
		if _bubble_mmi.visible:
			_bubble_mat.set_shader_parameter("sim_time", _sim_time)
			_bubble_mat.set_shader_parameter("eye_pos", camera.global_position)
			_bubble_mat.set_shader_parameter("solar_weight", _solar)
			_bubble_mat.set_shader_parameter("sun_direction", _sun)


func get_status() -> Dictionary:
	return {
		"enabled": enabled,
		"scubaMode": _last_scuba,
		"submerged": _last_submerged,
		"paused": paused,
		"simTimeS": snappedf(_sim_time, 0.02),
		"breathsSynced": breaths_synced,
		"totalBubblesSpawned": total_bubbles_spawned,
		"activeBubbles": last_active_bubbles,
		"queuedBubbles": maxi(0, _queued.size() - _queued_idx),
		"poolCapacity": MAX_BUBBLES,
		"bubblesVisible": _bubble_mmi != null and _bubble_mmi.is_visible_in_tree(),
		"maskRimEnabled": mask_rim_enabled,
		"maskAlpha": snappedf(_mask_alpha, 0.02),
		"maskVisible": _mask_rect != null and _mask_rect.visible,
	}
