extends CharacterBody3D
class_name CatCompanion

# TE-G04 Reusable Public Animal Companion Component (Data-Driven, Zero Building Hardcoding).
# - Works identically in Seaside Cottage, Coastal Cafe, Coastal Grocery, or any future building!
# - Uses Godot native NavigationAgent3D + AnimationPlayer + CharacterBody3D + AudioStreamPlayer3D.
# - 7 autonomous states: idle / roam / approach / sit / rest / sleep / pet_reaction (+ stand_up transition).
# - Independent living rhythm (dwell timers, cooldowns, optional companion rest when player sits/fireside).
# - Drive locomotion phase with measured ground speed. Character collisions and navigation stay authoritative.

const ARCHETYPE_DEFAULT_PATH := "res://assets/data/cat_archetype.json"

var cat_id: String = "tidehaven_cat_01"
var world_scope: String = "cottage"
var archetype: Dictionary = {}

var model_root: Node3D
var glb_instance: Node3D = null
var anim_player: AnimationPlayer = null
var nav_agent: NavigationAgent3D
var purr_audio: AudioStreamPlayer3D
var chirp_audio: AudioStreamPlayer3D

# External scene references (injected by host/world_loader; zero hardcoded cottage coordinates!)
var world_loader_ref = null
var player_ref = null
var anchors: Array = []          # [{id, pos:[x,y,z], yaw, tags:[...], zone}]
var hazard_zones: Array = []     # [{center:Vector3, radius:float}]

# Finite State Machine
var state: String = "idle"       # idle, roam, approach, sit, rest, sleep, pet_reaction, lie_down, stand_up
var state_timer: float = 0.0
var state_duration: float = 5.0
var pending_next_state: String = ""
var _pending_duration := -1.0
var _lying_available := false
var _audio_paused := false
var g30_enabled := false
var g30_sleep_asset_status: String = "DISABLED"
var _g30_turning_in_place := false
var _g30_move_speed := 0.0
var _player_was_outside := false
var _homecoming_cooldown := 0.0
const LYING_SIZE := Vector3(.30, .14, .62)
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _standing_shape: Shape3D = _body_shape.shape
@onready var _standing_offset: Vector3 = _body_shape.position
var _lying_shape := BoxShape3D.new()
var current_anim: String = ""
var target_anchor: Dictionary = {}
var last_anchor_id: String = ""

# Cooldowns & telemetry
var roam_cooldown: float = 0.0
var pet_cooldown: float = 0.0
var chirp_cooldown: float = 0.0
var companion_check_timer: float = 0.0
var stuck_timer: float = 0.0
var _last_progress_pos: Vector3 = Vector3.ZERO
var _decision_accum: float = 0.0

var rng := RandomNumberGenerator.new()

# Telemetry for C2/C3 soak & QA audits
var stats := {
	"stateTransitions": 0,
	"pathRequests": 0,
	"blockedPathReplans": 0,
	"stuckRecoveries": 0,
	"petAttempts": 0,
	"petAccepted": 0,
	"petRejected": 0,
	"chirpsPlayed": 0,
	"homecomingsTriggered": 0,
	"turnsInPlace": 0,
	"distanceWalkedM": 0.0,
	"visitedStates": {},
	"visitedAnchors": {},
}

func _ready() -> void:
	rng.seed = 20260404
	_lying_shape.size = LYING_SIZE
	collision_layer = 8
	collision_mask = 1 # Floors, terrain, walls, closed doors (does not hard-block player capsule)
	floor_max_angle = deg_to_rad(42.0)
	floor_snap_length = 0.22
	up_direction = Vector3.UP

	nav_agent = get_node_or_null("NavigationAgent3D")
	if nav_agent == null:
		nav_agent = NavigationAgent3D.new()
		nav_agent.name = "NavigationAgent3D"
		add_child(nav_agent)
	nav_agent.path_desired_distance = 0.20
	nav_agent.target_desired_distance = 0.24
	nav_agent.path_max_distance = 1.2
	nav_agent.radius = 0.14
	nav_agent.height = 0.28

	model_root = get_node_or_null("ModelRoot")
	if model_root == null:
		model_root = Node3D.new()
		model_root.name = "ModelRoot"
		add_child(model_root)

	purr_audio = get_node_or_null("PurrAudio3D")
	if purr_audio == null:
		purr_audio = AudioStreamPlayer3D.new()
		purr_audio.name = "PurrAudio3D"
		add_child(purr_audio)
	chirp_audio = get_node_or_null("ChirpAudio3D")
	if chirp_audio == null:
		chirp_audio = AudioStreamPlayer3D.new()
		chirp_audio.name = "ChirpAudio3D"
		add_child(chirp_audio)

func configure(p_world_scope: String, p_anchors: Array, p_hazards: Array, p_world_loader, p_player, archetype_path: String = ARCHETYPE_DEFAULT_PATH) -> void:
	world_scope = p_world_scope
	anchors = p_anchors.duplicate(true)
	hazard_zones = p_hazards.duplicate(true)
	world_loader_ref = p_world_loader
	player_ref = p_player

	if archetype.is_empty():
		var txt = FileAccess.get_file_as_string(archetype_path)
		var parsed = JSON.parse_string(txt)
		assert(parsed is Dictionary, "Invalid cat_archetype.json: " + archetype_path)
		archetype = parsed
		_load_visual_and_audio()

	# Place at initial safe anchor
	var start_a = _find_anchor_by_tag("spawn")
	if start_a.is_empty() and not anchors.is_empty():
		start_a = anchors[0]
	if not start_a.is_empty():
		var p = start_a["pos"]
		global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
		rotation.y = float(start_a.get("yaw", 0.0))
		last_anchor_id = str(start_a.get("id", ""))
		stats["visitedAnchors"][last_anchor_id] = 1
	_last_progress_pos = global_position
	_enter_state("idle", 3.5)

func _load_visual_and_audio() -> void:
	var glb_path := str(archetype.get("glbResPath", "res://assets/glb/cat_domestic_tabby.glb"))
	if g30_enabled:
		var g30_sleep_path := str(archetype.get("g30SleepGlbResPath", ""))
		if not g30_sleep_path.is_empty() and (ResourceLoader.exists(g30_sleep_path) or FileAccess.file_exists(g30_sleep_path)):
			glb_path = g30_sleep_path
			g30_sleep_asset_status = "LOADED"
		else:
			g30_sleep_asset_status = "MISSING_FALLBACK_SAFE_SIT"
			push_warning("TE-G30: Mature true-sleep cat GLB not found (%s); safely falling back to verified tabby sit/walk without fake sleep." % g30_sleep_path)
	else:
		g30_sleep_asset_status = "DISABLED"
		var sleep_model := str(archetype.get("sleepGlbResPath", ""))
		var preview_requested := OS.is_debug_build() and "--g14-sleep-preview" in OS.get_cmdline_user_args()
		if preview_requested and not sleep_model.is_empty() and (ResourceLoader.exists(sleep_model) or FileAccess.file_exists(sleep_model)):
			glb_path = sleep_model
	if ResourceLoader.exists(glb_path):
		var packed = ResourceLoader.load(glb_path)
		if packed is PackedScene:
			glb_instance = packed.instantiate()
	if glb_instance == null and FileAccess.file_exists(glb_path):
		var doc = GLTFDocument.new()
		var st = GLTFState.new()
		var bytes = FileAccess.get_file_as_bytes(glb_path)
		var err = doc.append_from_buffer(bytes, "", st)
		if err == OK:
			glb_instance = doc.generate_scene(st)
	assert(glb_instance != null, "Failed to load rigged cat GLB: " + glb_path)

	model_root.rotation.y = float(archetype.get("modelYawOffsetRad", PI))
	model_root.add_child(glb_instance)
	_sanitize_cat_materials(glb_instance)
	anim_player = _find_animation_player(glb_instance)
	assert(anim_player != null, "Cat GLB missing AnimationPlayer!")

	# Set seamless loop mode on cyclic animations
	_lying_available = not _resolve_anim_name("lie_down").is_empty() and not _resolve_anim_name("side_sleep").is_empty() and not _resolve_anim_name("rise").is_empty()
	var loops = ["idle", "walk", "turn_left", "turn_right", "sit", "rest", "sleep", "side_sleep"]
	for lname in loops:
		var an = _resolve_anim_name(lname)
		if an != "" and anim_player.has_animation(an):
			anim_player.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	for oneshot in ["stand_up", "pet_reaction", "lie_down", "rise"]:
		var an = _resolve_anim_name(oneshot)
		if an != "" and anim_player.has_animation(an):
			anim_player.get_animation(an).loop_mode = Animation.LOOP_NONE

	# Play the natural recording once per accepted interaction; its ends are faded in the source.
	var aud: Dictionary = archetype.get("audio", {})
	var cat_bus := &"CatVoice"
	if AudioServer.get_bus_index(cat_bus) < 0:
		AudioServer.add_bus()
		var bus := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus, cat_bus)
		AudioServer.set_bus_send(bus, &"Master")
	purr_audio.stream = _load_voice(str(aud.get("purrResPath", "")))
	purr_audio.bus = cat_bus
	purr_audio.unit_size = 2.2
	purr_audio.max_distance = float(aud.get("purrMaxDistM", 4.8))
	chirp_audio.stream = _load_voice(str(aud.get("chirpResPath", "")))
	chirp_audio.bus = cat_bus
	chirp_audio.unit_size = 2.6
	chirp_audio.max_distance = float(aud.get("chirpMaxDistM", 9.0))
	chirp_audio.volume_db = -5.0

func _load_voice(res_path: String) -> AudioStreamWAV:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		return ResourceLoader.load(res_path) as AudioStreamWAV
	if FileAccess.file_exists(res_path):
		return AudioStreamWAV.load_from_file(res_path)
	return null

func set_audio_paused(paused: bool) -> void:
	_audio_paused = paused
	purr_audio.stream_paused = paused
	chirp_audio.stream_paused = paused


func _sanitize_cat_materials(node: Node) -> void:
	if node is MeshInstance3D and node.mesh != null:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		for si in range(node.mesh.get_surface_count()):
			var smat = node.get_active_material(si)
			if smat is StandardMaterial3D:
				var dup: StandardMaterial3D = smat.duplicate()
				dup.emission_enabled = false
				dup.emission_energy_multiplier = 0.0
				dup.vertex_color_use_as_albedo = false
				if "eye" in node.name.to_lower() or "eye" in dup.resource_name.to_lower():
					dup.roughness = 0.08
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.90
					dup.clearcoat_roughness = 0.06
					dup.metallic_specular = 0.65
				else:
					dup.roughness = 0.80
					dup.metallic = 0.0
					# Soft physical fur sheen (rim lighting only; zero emission!) so backlit hearth silhouette stays readable
					dup.rim_enabled = true
					dup.rim = 0.30
					dup.rim_tint = 0.55
					dup.albedo_color = Color(1.06, 1.04, 1.01)
				node.set_surface_override_material(si, dup)
	for c in node.get_children():
		_sanitize_cat_materials(c)

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for c in node.get_children():
		var r = _find_animation_player(c)
		if r != null:
			return r
	return null

func _resolve_anim_name(logical_key: String) -> String:
	var amap: Dictionary = archetype.get("animations", {})
	var target = str(amap.get(logical_key, logical_key))
	if anim_player == null:
		return ""
	if anim_player.has_animation(target):
		return target
	for an in anim_player.get_animation_list():
		if an.to_lower() == target.to_lower() or an.to_lower().ends_with("/" + target.to_lower()):
			return an
	return ""

func _play_anim(logical_key: String, speed_scale: float = 1.0, blend: float = 0.26) -> void:
	if anim_player == null:
		return
	var an = _resolve_anim_name(logical_key)
	if an == "":
		return
	if current_anim != an or not anim_player.is_playing():
		anim_player.speed_scale = speed_scale
		anim_player.play(an, blend)
		current_anim = an
	else:
		anim_player.speed_scale = speed_scale

func get_animation_list_names() -> Array:
	if anim_player == null:
		return []
	return Array(anim_player.get_animation_list())

func _is_lying() -> bool:
	return state in ["rest", "sleep"]


func _start_posture_transition(transition: String, clip: String, next: String, duration_override: float) -> void:
	pending_next_state = next
	_pending_duration = duration_override
	_set_state(transition)
	if clip == "lie_down" or clip == "rise":
		_set_lying_collider(true)
	state_duration = anim_player.get_animation(_resolve_anim_name(clip)).length
	_play_anim(clip, 1.0, 0.14)


func _set_state(next: String) -> void:
	state = next
	state_timer = 0.0
	stuck_timer = 0.0
	_g30_move_speed = 0.0
	_g30_turning_in_place = false
	_last_progress_pos = global_position
	stats["stateTransitions"] += 1
	stats["visitedStates"][next] = int(stats["visitedStates"].get(next, 0)) + 1


func _enter_state(next: String, duration_override: float = -1.0, restoring: bool = false) -> void:
	if next in ["rest", "sleep"] and (not _lying_available or (not _is_lying() and not _has_lying_space())):
		next = "sit"
	if not restoring:
		if state in ["lie_down", "stand_up"]:
			# Finish the active movement before starting a different one.
			pending_next_state = next
			_pending_duration = duration_override
			return
		if next in ["rest", "sleep"] and not _is_lying():
			_start_posture_transition("lie_down", "lie_down", next, duration_override)
			return
		if _is_lying() and next not in ["rest", "sleep"]:
			_start_posture_transition("stand_up", "rise", next, duration_override)
			return
		if state == "sit" and next in ["roam", "approach"] and not _resolve_anim_name("stand_up").is_empty():
			_start_posture_transition("stand_up", "stand_up", next, duration_override)
			return

	pending_next_state = ""
	_set_state(next)
	_set_lying_collider(_is_lying())
	var range_key := next + "DurationRangeSec"
	var limits: Array = archetype.get("behavior", {}).get(range_key, [4.0, 9.0])
	state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(limits[0]), float(limits[1]))
	match next:
		"idle", "sit":
			_play_anim(next)
		"rest", "sleep":
			_play_anim("side_sleep")
		"pet_reaction":
			state_duration = duration_override if duration_override > 0.0 else 2.4
			_play_anim("pet_reaction", 1.0, 0.18)
		"roam", "approach":
			state_duration = 28.0


func _set_lying_collider(lying: bool) -> void:
	_body_shape.shape = _lying_shape if lying else _standing_shape
	_body_shape.position = Vector3.UP * LYING_SIZE.y * .5 if lying else _standing_offset


func _has_lying_space() -> bool:
	if not is_inside_tree() or _is_hazard_pos(global_position):
		return false
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _lying_shape
	query.transform = Transform3D(global_basis, global_position + Vector3.UP * .10)
	# Support-surface AABBs are interaction targets. Floor props also have item collision.
	query.collision_mask = LuminaireSystem.LAYER_WALLS | LuminaireSystem.LAYER_ITEMS
	query.exclude = [get_rid()]
	if not space.intersect_shape(query, 1).is_empty():
		return false
	for local_z in [-.26, .26]:
		var point := global_transform * Vector3(0, 0, local_z)
		var floor_ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .055, point - Vector3.UP * .035, 1)
		floor_ray.exclude = [get_rid()]
		var hit := space.intersect_ray(floor_ray)
		if hit.is_empty() or hit.normal.y < .90 or _is_hazard_pos(point):
			return false
	return true

func command_walk_to_anchor(anchor_id: String) -> bool:
	for a in anchors:
		if str(a.get("id", "")) == anchor_id:
			return _begin_nav_to_anchor(a, "roam")
	return false

func command_walk_to_pos(target_pos: Vector3, mode_state: String = "roam") -> bool:
	if _is_hazard_pos(target_pos):
		return false
	target_anchor = {"id": "custom", "pos": [target_pos.x, target_pos.y, target_pos.z], "yaw": rotation.y}
	nav_agent.target_position = target_pos
	stats["pathRequests"] += 1
	_enter_state(mode_state)
	return true

func force_state(target_state: String, duration: float = 12.0) -> void:
	pending_next_state = ""
	state = "idle" # bypass stand_up when explicitly setting showcase pose
	_enter_state(target_state, duration, true)

func _begin_nav_to_anchor(anchor: Dictionary, mode_state: String) -> bool:
	var p = anchor["pos"]
	var tp = Vector3(float(p[0]), float(p[1]), float(p[2]))
	if _is_hazard_pos(tp):
		return false
	target_anchor = anchor
	nav_agent.target_position = tp
	stats["pathRequests"] += 1
	_enter_state(mode_state)
	return true

func can_reach_position(target_pos: Vector3) -> bool:
	var nav_map = nav_agent.get_navigation_map()
	if not nav_map.is_valid():
		return false
	var path = NavigationServer3D.map_get_path(nav_map, global_position, target_pos, true)
	if path.is_empty():
		return false
	var last_pt: Vector3 = path[path.size() - 1]
	return Vector2(last_pt.x - target_pos.x, last_pt.z - target_pos.z).length() < 0.75

func _is_hazard_pos(pos: Vector3) -> bool:
	if world_loader_ref != null and world_loader_ref.is_deep_water_pos(pos):
		return true
	for hz in hazard_zones:
		var c: Vector3 = hz["center"]
		var r: float = float(hz["radius"])
		if Vector2(pos.x - c.x, pos.z - c.z).length() < r:
			return true
	return false

func _find_anchor_by_tag(tag: String) -> Dictionary:
	for a in anchors:
		var tags: Array = a.get("tags", [])
		if tag in tags:
			return a
	return {}

func _pick_next_anchor(prefer_tag: String = "", near_player: bool = false) -> Dictionary:
	var candidates: Array = []
	var weather = world_loader_ref.lighting.current_weather if (world_loader_ref != null and world_loader_ref.lighting != null) else "day"
	for a in anchors:
		var aid = str(a.get("id", ""))
		if aid == last_anchor_id and anchors.size() > 1:
			continue
		var tags: Array = a.get("tags", [])
		# Avoid outdoor courtyard anchors during heavy night rainstorm (cat stays cozy indoors!)
		if weather != "day" and ("outdoor" in tags or "porch" in tags):
			continue
		var p = a["pos"]
		var tp = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if _is_hazard_pos(tp) or not can_reach_position(tp):
			continue
		if near_player and tp.distance_to(player_ref.global_position) > 2.4:
			continue
		if prefer_tag != "" and not (prefer_tag in tags):
			continue
		candidates.append(a)
	if candidates.is_empty() and prefer_tag != "":
		return _pick_next_anchor("", near_player)
	if candidates.is_empty():
		return {}
	return candidates[rng.randi_range(0, candidates.size() - 1)]

func pet_focus() -> Vector3:
	return global_position + Vector3.UP * (0.075 if _is_lying() else 0.22)


func try_pet(player_eye: Vector3, player_look_dir: Vector3, allow_sleep_ignore: bool = true) -> Dictionary:
	stats["petAttempts"] += 1
	var beh: Dictionary = archetype.get("behavior", {})
	var max_dist = float(beh.get("petMaxDistM", 2.35))
	var min_dot = float(beh.get("petMinLookDot", 0.55))
	var cat_focus := pet_focus()
	var to_cat = cat_focus - player_eye
	var dist = to_cat.length()
	if dist > max_dist:
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "TOO_FAR", "distM": snapped(dist, 0.02), "message": "离猫咪太远了，走近一些再轻抚"}
	var dot_val = player_look_dir.normalized().dot(to_cat.normalized())
	if dot_val < min_dot:
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "NOT_LOOKING", "lookDot": snapped(dot_val, 0.02), "message": "需要面向猫咪再抚摸"}
	# G05-B: Real line-of-sight physics occlusion check (cannot pet through walls, closed doors, or solid furniture!)
	var space = get_world_3d().direct_space_state
	if space != null:
		var occ_q = PhysicsRayQueryParameters3D.create(player_eye, cat_focus, 1) # Layer 1 = walls, doors, structural furniture
		occ_q.exclude = [get_rid()]
		var occ_hit = space.intersect_ray(occ_q)
		if not occ_hit.is_empty():
			var hit_d = player_eye.distance_to(occ_hit["position"])
			if hit_d < dist - 0.14:
				stats["petRejected"] += 1
				return {"accepted": false, "reason": "OCCLUDED", "blocker": str(occ_hit["collider"].name), "message": "隔着墙壁或家具无法轻抚，绕到正面再试试"}
	if state in ["lie_down", "stand_up"]:
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "CHANGING_POSTURE", "message": "猫咪在换姿势，等它一下"}
	if pet_cooldown > 0.0:
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "COOLDOWN", "message": "猫咪刚享受完抚摸，正惬意地呼噜着"}
	if allow_sleep_ignore and state == "sleep" and rng.randf() < float(beh.get("ignoreWhenDeepSleepProb", 0.30)):
		pet_cooldown = 2.0
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "SLEEPING_IGNORED", "message": "猫咪还在安静地睡着"}

	# Accepted gentle petting reaction!
	stats["petAccepted"] += 1
	pet_cooldown = float(beh.get("petCooldownSec", 3.2))
	if not _audio_paused and purr_audio.stream != null and not purr_audio.playing:
		purr_audio.volume_db = -9.0 if _is_lying() else (-5.5 if g30_enabled else -4.0)
		purr_audio.play()
	if _is_lying():
		return {"accepted": true, "reason": "OK_SLEEP_PURR" if state == "sleep" else "OK_REST_PURR",
			"distM": snapped(dist, 0.02), "message": "猫咪轻轻呼噜，继续躺着"}
	# A seated cat can accept contact without changing its support or heading.
	if state == "sit":
		state_duration = maxf(state_duration, state_timer + 2.4)
	else:
		_enter_state("pet_reaction", 2.4)
	return {"accepted": true, "reason": "OK", "distM": snapped(dist, 0.02), "message": "猫咪轻轻呼噜着，蹭了蹭你的手"}

func _play_chirp_if_ready() -> void:
	if not _audio_paused and chirp_cooldown <= 0.0 and not purr_audio.playing and chirp_audio.stream != null:
		var wet: bool = world_loader_ref != null and world_loader_ref.lighting.current_weather in ["overcast", "night"]
		if g30_enabled:
			# Delicate, gentle soft mew (avoiding harsh/frequent chirps).
			chirp_audio.volume_db = -4.5 if wet else -6.8
			chirp_audio.pitch_scale = rng.randf_range(0.99, 1.07)
		else:
			chirp_audio.volume_db = -2.0 if wet else -5.0
			chirp_audio.pitch_scale = rng.randf_range(0.94, 1.07)
		chirp_audio.play()
		chirp_cooldown = float(archetype.get("behavior", {}).get("chirpCooldownSec", 18.0))
		stats["chirpsPlayed"] += 1

func _physics_process(delta: float) -> void:
	if archetype.is_empty():
		return
	roam_cooldown = max(0.0, roam_cooldown - delta)
	pet_cooldown = max(0.0, pet_cooldown - delta)
	chirp_cooldown = max(0.0, chirp_cooldown - delta)
	_homecoming_cooldown = max(0.0, _homecoming_cooldown - delta)
	state_timer += delta

	# Distance LOD throttling for non-moving AI decisions
	var dist_to_player = 3.0
	if player_ref != null and is_instance_valid(player_ref):
		dist_to_player = global_position.distance_to(player_ref.global_position)
	var far_lod = dist_to_player > float(archetype.get("behavior", {}).get("lodFarDistanceM", 9.5))

	if state in ["lie_down", "stand_up"]:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		if not anim_player.is_playing():
			var next := pending_next_state
			if state == "lie_down":
				# A cancelled lie-down still reaches a full posture before rising.
				state = "rest"
				if next not in ["rest", "sleep"]:
					_start_posture_transition("stand_up", "rise", next, _pending_duration)
					return
			else:
				state = "idle"
			_enter_state(next, _pending_duration, true)
		return

	if state in ["roam", "approach"]:
		_tick_locomotion(delta)
		return

	# Stationary autonomous states: idle / sit / rest / sleep / pet_reaction
	velocity.x = 0.0; velocity.z = 0.0
	_apply_gravity_and_slide(delta)

	_decision_accum += delta
	if far_lod and _decision_accum < 0.25:
		return
	_decision_accum = 0.0

	# G30: Natural unforced homecoming welcome when player returns inside the cottage from outdoors.
	if g30_enabled and world_scope == "cottage" and player_ref != null and is_instance_valid(player_ref):
		var pp: Vector3 = player_ref.global_position
		var p_inside := pp.x >= -12.6 and pp.x <= -0.2 and pp.z >= -7.1 and pp.z <= -0.15 and pp.y >= 2.2
		if not p_inside:
			_player_was_outside = true
		elif _player_was_outside:
			_player_was_outside = false
			if _homecoming_cooldown <= 0.0 and state in ["idle", "sit"] and not _is_lying():
				var hprob := float(archetype.get("behavior", {}).get("homecomingInterestProb", 0.65))
				_homecoming_cooldown = float(archetype.get("behavior", {}).get("homecomingCooldownSec", 45.0))
				if rng.randf() < hprob:
					var ha := _pick_next_anchor("indoor", true)
					if ha.is_empty():
						ha = _pick_next_anchor("indoor", false)
					if not ha.is_empty():
						stats["homecomingsTriggered"] = int(stats.get("homecomingsTriggered", 0)) + 1
						_begin_nav_to_anchor(ha, "approach")
						return

	# Check if player sat down nearby -> match generic semantic seat tags (ZERO hardcoded furniture IDs!)
	if state in ["idle", "sit"] and roam_cooldown <= 0.0 and player_ref != null and is_instance_valid(player_ref) and player_ref.is_seated and dist_to_player < 5.0:
		companion_check_timer += delta
		if companion_check_timer > 3.5:
			companion_check_timer = 0.0
			var prob = float(archetype.get("behavior", {}).get("companionInterestProb", 0.65))
			if rng.randf() < prob:
				var seat_tags: Array = player_ref.active_seat.get("semanticTags", [])
				var pref = str(seat_tags[0]) if not seat_tags.is_empty() else "indoor"
				var ca = _pick_next_anchor(pref, true)
				if not ca.is_empty():
					_begin_nav_to_anchor(ca, "approach")
					return
			roam_cooldown = 15.0
	else:
		companion_check_timer = 0.0

	if state_timer >= state_duration:
		_choose_next_autonomous_state()

func _tick_locomotion(delta: float) -> void:
	var loc_cfg: Dictionary = archetype.get("locomotion", {})
	var walk_spd = float(loc_cfg.get("approachSpeedMps", 0.44) if state == "approach" else loc_cfg.get("walkSpeedMps", 0.36))
	var turn_spd = float(loc_cfg.get("turnSpeedRadPerSec", 2.4))
	var cycle_speed := float(loc_cfg.get("walkCycleSpeedMps", 0.223))

	# Verify path is still reachable (if a door just closed, abort & replan immediately!)
	if nav_agent.is_navigation_finished() or not nav_agent.is_target_reachable():
		var tp = nav_agent.target_position
		var dist_goal = Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
		if dist_goal > 0.65:
			stats["blockedPathReplans"] += 1
			roam_cooldown = 2.0
			_enter_state("sit", rng.randf_range(4.0, 8.0))
			return
		# Arrived cleanly at anchor!
		if not target_anchor.is_empty():
			last_anchor_id = str(target_anchor.get("id", ""))
			stats["visitedAnchors"][last_anchor_id] = int(stats["visitedAnchors"].get(last_anchor_id, 0)) + 1
		roam_cooldown = float(archetype.get("behavior", {}).get("roamCooldownSec", 6.0))
		var post_roll = rng.randf()
		if state == "approach":
			if is_instance_valid(player_ref) and global_position.distance_to(player_ref.global_position) < 2.5 and rng.randf() < 0.55:
				_play_chirp_if_ready()
			_enter_state("rest" if post_roll < 0.65 else "sit")
		elif post_roll < 0.35:
			_enter_state("sit")
		elif post_roll < 0.72:
			_enter_state("rest")
		elif post_roll < 0.88:
			_enter_state("sleep")
		else:
			_enter_state("idle")
		return

	var next_pt = nav_agent.get_next_path_position()
	var diff = Vector3(next_pt.x - global_position.x, 0.0, next_pt.z - global_position.z)
	var dist = diff.length()
	if dist < 0.02:
		velocity.x = 0.0; velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		_play_anim("idle")
		return

	var dir = diff / dist
	var target_yaw := atan2(-dir.x, -dir.z)
	var yaw_diff := wrapf(target_yaw - rotation.y, -PI, PI)

	# Gentle player personal-space slowdown/avoidance so cat never clips through player's feet
	var speed_mult := 1.0
	if player_ref != null and is_instance_valid(player_ref):
		var to_p = Vector2(player_ref.global_position.x - global_position.x, player_ref.global_position.z - global_position.z)
		if to_p.length() < 0.58 and to_p.normalized().dot(Vector2(dir.x, dir.z)) > 0.3:
			speed_mult = 0.65

	# G30: Smooth turn-in-place on large heading changes (using existing turn_left/turn_right clips)
	# and gradual start/arrival speed ramp while preserving G14.1's straight-line foot sync.
	if g30_enabled:
		var turn_enter := float(loc_cfg.get("turnInPlaceThresholdRad", 0.62))
		var turn_exit := float(loc_cfg.get("turnInPlaceExitRad", 0.30))
		if absf(yaw_diff) > turn_enter:
			if not _g30_turning_in_place:
				_g30_turning_in_place = true
				stats["turnsInPlace"] = int(stats.get("turnsInPlace", 0)) + 1
		elif absf(yaw_diff) < turn_exit:
			_g30_turning_in_place = false

		if _g30_turning_in_place:
			_g30_move_speed = move_toward(_g30_move_speed, 0.0, delta * 1.8)
			var rot_step := clampf(yaw_diff, -turn_spd * delta, turn_spd * delta)
			rotation.y = wrapf(rotation.y + rot_step, -PI, PI)
			velocity.x = 0.0
			velocity.z = 0.0
			_apply_gravity_and_slide(delta)
			var turn_clip := "turn_left" if yaw_diff > 0.0 else "turn_right"
			var turn_rate := clampf(absf(rot_step) / maxf(delta * 1.65, 0.001), 0.72, 1.32)
			_play_anim(turn_clip, turn_rate, 0.22)
			return

	# Follow a short arc using the inherited walk stroke. If the nav surface
	# or a solid object blocks the arc, keep all four feet down and replan.
	var step_speed := float(walk_spd) * speed_mult * lerpf(1.0, 0.76, smoothstep(0.20, 1.70, absf(yaw_diff)))
	if g30_enabled:
		var goal_dist := Vector2(nav_agent.target_position.x - global_position.x, nav_agent.target_position.z - global_position.z).length()
		var decel_d := float(loc_cfg.get("arrivalDecelDistM", 0.65))
		if goal_dist < decel_d:
			step_speed *= lerpf(0.55, 1.0, clampf(goal_dist / decel_d, 0.0, 1.0))
		var ramp_a := float(loc_cfg.get("startRampAccelMps2", 1.15))
		_g30_move_speed = move_toward(_g30_move_speed, step_speed, delta * ramp_a)
		step_speed = maxf(_g30_move_speed, 0.06)
	var step_angle := clampf(yaw_diff, -turn_spd * delta, turn_spd * delta)
	var forward := -Basis(Vector3.UP, rotation.y + step_angle * 0.5).z
	var step := forward * step_speed * delta
	var blocked := false
	if absf(yaw_diff) > 0.45:
		var lead := global_position + forward * 0.13
		var ground := NavigationServer3D.map_get_closest_point(nav_agent.get_navigation_map(), lead)
		blocked = Vector2(lead.x - ground.x, lead.z - ground.z).length() > 0.11 or absf(ground.y - lead.y) > 0.24
		blocked = blocked or _is_hazard_pos(lead) or test_move(global_transform, forward * 0.06)
	if is_instance_valid(player_ref):
		var range_to_player: Vector3 = player_ref.global_position - global_position
		range_to_player.y = 0.0
		blocked = blocked or (range_to_player.length() < 0.37 and forward.dot(range_to_player.normalized()) > 0.35)
	if blocked:
		step = Vector3.ZERO
	velocity.x = step.x / delta
	velocity.z = step.z / delta

	var prev := global_position
	_apply_gravity_and_slide(delta)
	# Hazard safety clamp (never step into hearth fire or deep water)
	if _is_hazard_pos(global_position):
		global_position = prev
		velocity = Vector3.ZERO
		stats["blockedPathReplans"] += 1
		_enter_state("idle", 3.0)
		return

	var displacement := global_position - prev
	var forward_speed := displacement.dot(forward) / delta
	if forward_speed > 0.025:
		rotation.y += step_angle * clampf(forward_speed / step_speed, 0.0, 1.0)
		_play_anim("walk", clampf(forward_speed / cycle_speed, 0.0, 2.25), 0.16)
	else:
		_play_anim("idle", 1.0, 0.14)

	var moved := Vector2(displacement.x, displacement.z).length()
	stats["distanceWalkedM"] = snapped(float(stats["distanceWalkedM"]) + moved, 0.001)

	# Stuck recovery guard (never jitter indefinitely against a corner or closing door!)
	if global_position.distance_to(_last_progress_pos) > 0.12:
		_last_progress_pos = global_position
		stuck_timer = 0.0
	else:
		stuck_timer += delta
		if stuck_timer > float(loc_cfg.get("stuckTimeoutSec", 4.0)):
			stats["stuckRecoveries"] += 1
			roam_cooldown = 3.0
			_enter_state("sit", rng.randf_range(4.0, 7.0))

func _apply_gravity_and_slide(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= 14.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()

func _choose_next_autonomous_state() -> void:
	var roll = rng.randf()
	if state == "pet_reaction":
		_enter_state("sit" if roll < 0.55 else "idle")
		return
	if state == "sleep":
		_enter_state("rest" if roll < 0.45 else "idle")
		return
	if roam_cooldown <= 0.0 and roll < 0.58:
		var weather = world_loader_ref.lighting.current_weather if (world_loader_ref != null and world_loader_ref.lighting != null) else "day"
		var pref = "hearth" if (weather != "day" and rng.randf() < 0.45) else ("sunspot" if (weather == "day" and rng.randf() < 0.35) else "")
		var nxt_a = _pick_next_anchor(pref)
		if not nxt_a.is_empty():
			_begin_nav_to_anchor(nxt_a, "roam")
			return
	if roll < 0.40:
		_enter_state("sit")
	elif roll < 0.72:
		_enter_state("rest")
	elif roll < 0.88:
		_enter_state("sleep")
	else:
		_enter_state("idle")

func serialize() -> Dictionary:
	return {
		"catId": cat_id,
		"archetypeId": str(archetype.get("archetypeId", "domestic_tabby_cat")),
		"worldScope": world_scope,
		"pos": [snapped(global_position.x, 0.001), snapped(global_position.y, 0.001), snapped(global_position.z, 0.001)],
		"yaw": snapped(rotation.y, 0.001),
		"state": "idle" if state in ["lie_down", "stand_up"] else ("sit" if state == "pet_reaction" else state),
		"sideLying": _is_lying(),
		"lastAnchorId": last_anchor_id,
		"petAcceptedCount": int(stats["petAccepted"]),
	}

func deserialize(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	if str(d.get("worldScope", "")) != world_scope:
		return false
	var p_arr = d.get("pos", null)
	if p_arr is Array and p_arr.size() == 3:
		var cand = Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		# Safe recovery: if saved pos is in deep water/hazard or far off navmesh, snap to nearest safe anchor
		if _is_hazard_pos(cand):
			var fb = _find_anchor_by_tag("spawn")
			if fb.is_empty() and not anchors.is_empty(): fb = anchors[0]
			if not fb.is_empty():
				var fp = fb["pos"]
				cand = Vector3(float(fp[0]), float(fp[1]), float(fp[2]))
		global_position = cand
	rotation.y = float(d.get("yaw", rotation.y))
	last_anchor_id = str(d.get("lastAnchorId", last_anchor_id))
	var st = str(d.get("state", "idle"))
	stats["petAccepted"] = maxi(0, int(d.get("petAcceptedCount", 0)))
	purr_audio.stop()
	chirp_audio.stop()
	velocity = Vector3.ZERO
	_g30_move_speed = 0.0
	_g30_turning_in_place = false
	pending_next_state = ""
	target_anchor = {}
	if nav_agent != null:
		nav_agent.target_position = global_position
	roam_cooldown = maxf(roam_cooldown, 3.0)
	if st not in ["idle", "sit", "rest", "sleep"] or (st in ["rest", "sleep"] and not d.get("sideLying", false)):
		st = "sit"
	force_state(st)
	return true

func get_debug_dict() -> Dictionary:
	return {
		"catId": cat_id,
		"worldScope": world_scope,
		"g30Enabled": g30_enabled,
		"g30SleepAssetStatus": g30_sleep_asset_status,
		"lyingAvailable": _lying_available,
		"chirpStreamPath": chirp_audio.stream.resource_path if (chirp_audio != null and chirp_audio.stream != null) else "",
		"state": state,
		"currentAnim": current_anim,
		"pos": [snapped(global_position.x, 0.01), snapped(global_position.y, 0.01), snapped(global_position.z, 0.01)],
		"yaw": snapped(rotation.y, 0.02),
		"onFloor": is_on_floor(),
		"lastAnchorId": last_anchor_id,
		"animationsAvailable": get_animation_list_names(),
		"stats": stats.duplicate(true),
	}
