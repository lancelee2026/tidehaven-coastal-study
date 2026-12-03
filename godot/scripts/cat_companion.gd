extends CharacterBody3D
class_name CatCompanion

# TE-G04 Reusable Public Animal Companion Component (Data-Driven, Zero Building Hardcoding).
# - Works identically in Seaside Cottage, Coastal Cafe, Coastal Grocery, or any future building!
# - Uses Godot native NavigationAgent3D + AnimationPlayer + CharacterBody3D + AudioStreamPlayer3D.
# - 7 autonomous states: idle / roam / approach / sit / rest / sleep / pet_reaction (+ stand_up transition).
# - Independent living rhythm (dwell timers, cooldowns, optional companion rest when player sits/fireside).
# - Zero foot slip (walk anim speed synced to real ground velocity / stride), zero wall/closed-door/fire/water intrusion.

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
var state: String = "idle"       # idle, roam, approach, sit, rest, sleep, pet_reaction, stand_up
var state_timer: float = 0.0
var state_duration: float = 5.0
var pending_next_state: String = ""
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
var _pet_target_yaw: float = 0.0
var _pet_turning: bool = false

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
	"distanceWalkedM": 0.0,
	"visitedStates": {},
	"visitedAnchors": {},
}

func _ready() -> void:
	rng.seed = 20260404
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
	var glb_path = str(archetype.get("glbResPath", "res://assets/glb/cat_domestic_tabby.glb"))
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
	var loops = ["idle", "walk", "turn_left", "turn_right", "sit", "rest", "sleep"]
	for lname in loops:
		var an = _resolve_anim_name(lname)
		if an != "" and anim_player.has_animation(an):
			anim_player.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	for oneshot in ["stand_up", "pet_reaction"]:
		var an = _resolve_anim_name(oneshot)
		if an != "" and anim_player.has_animation(an):
			anim_player.get_animation(an).loop_mode = Animation.LOOP_NONE

	# Load CC0 cat audio loops
	var aud: Dictionary = archetype.get("audio", {})
	var s_purr = _load_wav(str(aud.get("purrResPath", "")), true)
	var s_chirp = _load_wav(str(aud.get("chirpResPath", "")), false)
	purr_audio.stream = s_purr
	purr_audio.bus = "AmbienceIndoor" if AudioServer.get_bus_index("AmbienceIndoor") >= 0 else "Master"
	purr_audio.unit_size = 1.6
	purr_audio.max_distance = float(aud.get("purrMaxDistM", 4.8))
	purr_audio.volume_db = -80.0
	if s_purr:
		purr_audio.play()

	chirp_audio.stream = s_chirp
	chirp_audio.bus = purr_audio.bus
	chirp_audio.unit_size = 2.6
	chirp_audio.max_distance = float(aud.get("chirpMaxDistM", 9.0))
	chirp_audio.volume_db = -10.0

func _load_wav(res_path: String, loop: bool) -> AudioStreamWAV:
	if res_path == "":
		return null
	if ResourceLoader.exists(res_path):
		var res = ResourceLoader.load(res_path)
		if res is AudioStreamWAV:
			var dup: AudioStreamWAV = res.duplicate()
			dup.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
			if loop:
				dup.loop_begin = 0
				dup.loop_end = int(dup.data.size() / 2)
			return dup
	if not FileAccess.file_exists(res_path):
		return null
	var bytes = FileAccess.get_file_as_bytes(res_path)
	if bytes.size() < 44:
		return null
	var sr = bytes.decode_u32(24)
	var ch = bytes.decode_u16(22)
	var off = 12; var data_off = 44; var data_sz = bytes.size() - 44
	while off + 8 <= bytes.size():
		var tag = bytes.slice(off, off + 4).get_string_from_ascii()
		var sz = bytes.decode_u32(off + 4)
		if tag == "data":
			data_off = off + 8; data_sz = min(sz, bytes.size() - data_off); break
		off += 8 + sz
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = (ch == 2)
	wav.data = bytes.slice(data_off, data_off + data_sz)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	if loop:
		wav.loop_begin = 0
		wav.loop_end = int(data_sz / max(1, 2 * ch))
	return wav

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
		anim_player.play(an, blend, speed_scale)
		current_anim = an
	else:
		anim_player.speed_scale = speed_scale

func get_animation_list_names() -> Array:
	if anim_player == null:
		return []
	return Array(anim_player.get_animation_list())

func _enter_state(new_state: String, duration_override: float = -1.0) -> void:
	# If getting up from sit/rest/sleep into movement, play stand_up transition first!
	if new_state in ["roam", "approach"] and state in ["sit", "rest", "sleep"] and pending_next_state == "":
		pending_next_state = new_state
		state = "stand_up"
		state_timer = 0.0
		state_duration = 0.72
		_play_anim("stand_up", 1.0, 0.22)
		stats["stateTransitions"] += 1
		stats["visitedStates"]["stand_up"] = int(stats["visitedStates"].get("stand_up", 0)) + 1
		return

	pending_next_state = ""
	state = new_state
	state_timer = 0.0
	stuck_timer = 0.0
	_last_progress_pos = global_position
	stats["stateTransitions"] += 1
	stats["visitedStates"][new_state] = int(stats["visitedStates"].get(new_state, 0)) + 1

	var beh: Dictionary = archetype.get("behavior", {})
	match new_state:
		"idle":
			var r = beh.get("idleDurationRangeSec", [4.0, 9.0])
			state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(r[0]), float(r[1]))
			_play_anim("idle", 1.0)
		"sit":
			var r = beh.get("sitDurationRangeSec", [8.0, 18.0])
			state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(r[0]), float(r[1]))
			_play_anim("sit", 1.0)
		"rest":
			var r = beh.get("restDurationRangeSec", [14.0, 32.0])
			state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(r[0]), float(r[1]))
			# TE-G06 G06-04: Use verified natural grounded "sit" clip at calm slowed tempo as temporary resting posture
			# (eliminates awkward crouched-pounce pose; true curled-sleep remains honestly OPEN in QUALITY_BACKLOG!)
			_play_anim("sit", 0.55, 0.35)
		"sleep":
			var r = beh.get("sleepDurationRangeSec", [24.0, 55.0])
			state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(r[0]), float(r[1]))
			_play_anim("sit", 0.35, 0.40)
		"pet_reaction":
			state_duration = duration_override if duration_override > 0.0 else 2.4
			_play_anim("pet_reaction", 1.0, 0.18)
		"roam", "approach":
			state_duration = 28.0
			_play_anim("walk", 1.0, 0.22)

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
	_enter_state(target_state, duration)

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

func _pick_next_anchor(prefer_tag: String = "") -> Dictionary:
	var candidates: Array = []
	var weather = world_loader_ref.lighting.current_weather if (world_loader_ref != null and world_loader_ref.lighting != null) else "day"
	for a in anchors:
		var aid = str(a.get("id", ""))
		if aid == last_anchor_id and anchors.size() > 1:
			continue
		var tags: Array = a.get("tags", [])
		# Avoid outdoor courtyard anchors during heavy night rainstorm (cat stays cozy indoors!)
		if weather == "night" and ("outdoor" in tags):
			continue
		var p = a["pos"]
		var tp = Vector3(float(p[0]), float(p[1]), float(p[2]))
		if not can_reach_position(tp):
			continue
		if prefer_tag != "" and not (prefer_tag in tags):
			continue
		candidates.append(a)
	if candidates.is_empty() and prefer_tag != "":
		return _pick_next_anchor("")
	if candidates.is_empty():
		return {}
	return candidates[rng.randi_range(0, candidates.size() - 1)]

func try_pet(player_eye: Vector3, player_look_dir: Vector3, allow_sleep_ignore: bool = true) -> Dictionary:
	stats["petAttempts"] += 1
	var beh: Dictionary = archetype.get("behavior", {})
	var max_dist = float(beh.get("petMaxDistM", 2.35))
	var min_dot = float(beh.get("petMinLookDot", 0.55))
	var cat_focus = global_position + Vector3(0.0, 0.22, 0.0)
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
	if pet_cooldown > 0.0:
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "COOLDOWN", "message": "猫咪刚享受完抚摸，正惬意地呼噜着"}
	if allow_sleep_ignore and state == "sleep" and rng.randf() < float(beh.get("ignoreWhenDeepSleepProb", 0.30)):
		pet_cooldown = 2.0
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "SLEEPING_IGNORED", "message": "猫咪睡得很沉，只是轻轻呼噜了一声没有醒来"}

	# Accepted gentle petting reaction!
	stats["petAccepted"] += 1
	pet_cooldown = float(beh.get("petCooldownSec", 3.2))
	# Smooth target yaw toward player (interpolated in _physics_process — NO unnatural instant snap-turn!)
	var flat_to_p = Vector2(player_eye.x - global_position.x, player_eye.z - global_position.z)
	if flat_to_p.length() > 0.05:
		_pet_target_yaw = atan2(-flat_to_p.x, -flat_to_p.y)
		_pet_turning = true
	pending_next_state = ""
	if state == "sleep":
		# Deep sleep: gentle calm purr acknowledgement without jarring jump-arch!
		state_timer = 0.0
		_play_chirp_if_ready()
		return {"accepted": true, "reason": "OK_SLEEP_PURR", "distM": snapped(dist, 0.02), "message": "轻抚了熟睡中的狸花猫，它满足地发出温暖呼噜声"}
	elif state == "rest":
		# Resting loaf: gentle lifted gaze & purr
		state = "pet_reaction"
		state_timer = 0.0
		state_duration = 2.2
		_play_anim("pet_reaction", 0.85, 0.32)
	else:
		_enter_state("pet_reaction", 2.4)
	_play_chirp_if_ready()
	return {"accepted": true, "reason": "OK", "distM": snapped(dist, 0.02), "message": "轻抚了海边狸花猫，它弓起背翘起尾巴呼噜着蹭了蹭"}

func _play_chirp_if_ready() -> void:
	if chirp_cooldown <= 0.0 and chirp_audio != null and chirp_audio.stream != null:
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
	state_timer += delta

	# Gentle purr audio envelope (audible during pet_reaction, rest, sleep, sit)
	if purr_audio != null and purr_audio.stream != null:
		var target_purr_db = -80.0
		if state == "pet_reaction": target_purr_db = -8.5
		elif state in ["rest", "sleep"]: target_purr_db = -17.0
		elif state == "sit": target_purr_db = -24.0
		purr_audio.volume_db = lerpf(purr_audio.volume_db, target_purr_db, clamp(delta * 4.0, 0.0, 1.0))

	# Distance LOD throttling for non-moving AI decisions
	var dist_to_player = 3.0
	if player_ref != null and is_instance_valid(player_ref):
		dist_to_player = global_position.distance_to(player_ref.global_position)
	var far_lod = dist_to_player > float(archetype.get("behavior", {}).get("lodFarDistanceM", 9.5))

	if state == "stand_up":
		velocity.x = 0.0; velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		if state_timer >= state_duration:
			var nxt = pending_next_state if pending_next_state != "" else "idle"
			pending_next_state = ""
			state = "idle"
			_enter_state(nxt)
		return

	if state in ["roam", "approach"]:
		_tick_locomotion(delta)
		return

	# Stationary autonomous states: idle / sit / rest / sleep / pet_reaction
	velocity.x = 0.0; velocity.z = 0.0
	if _pet_turning and state != "sleep":
		var yd = wrapf(_pet_target_yaw - rotation.y, -PI, PI)
		if abs(yd) < 0.04:
			rotation.y = _pet_target_yaw
			_pet_turning = false
		else:
			rotation.y += clamp(yd, -3.2 * delta, 3.2 * delta)
	_apply_gravity_and_slide(delta)

	_decision_accum += delta
	if far_lod and _decision_accum < 0.25:
		return
	_decision_accum = 0.0

	# Check if player sat down nearby -> match generic semantic seat tags (ZERO hardcoded furniture IDs!)
	if state in ["idle", "sit"] and roam_cooldown <= 0.0 and player_ref != null and is_instance_valid(player_ref) and player_ref.is_seated:
		companion_check_timer += delta
		if companion_check_timer > 3.5:
			companion_check_timer = 0.0
			var prob = float(archetype.get("behavior", {}).get("companionInterestProb", 0.65))
			if rng.randf() < prob:
				var seat_tags: Array = player_ref.active_seat.get("semanticTags", [])
				var pref = str(seat_tags[0]) if not seat_tags.is_empty() else "indoor"
				var ca = _pick_next_anchor(pref)
				if not ca.is_empty():
					_begin_nav_to_anchor(ca, "approach")
					return
	else:
		companion_check_timer = 0.0

	if state_timer >= state_duration:
		_choose_next_autonomous_state()

func _tick_locomotion(delta: float) -> void:
	var loc_cfg: Dictionary = archetype.get("locomotion", {})
	var walk_spd = float(loc_cfg.get("approachSpeedMps", 0.44) if state == "approach" else loc_cfg.get("walkSpeedMps", 0.36))
	var turn_spd = float(loc_cfg.get("turnSpeedRadPerSec", 2.4))
	var stride = float(loc_cfg.get("walkStrideM", 0.34))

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
			if target_anchor.has("yaw"):
				rotation.y = float(target_anchor["yaw"])
		roam_cooldown = float(archetype.get("behavior", {}).get("roamCooldownSec", 6.0))
		var post_roll = rng.randf()
		if state == "approach":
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
		return

	var dir = diff / dist
	# Smooth yaw turn toward movement direction (use turn_left/turn_right anim when sharp turning!)
	var target_yaw = atan2(-dir.x, -dir.z)
	var yaw_diff = wrapf(target_yaw - rotation.y, -PI, PI)
	rotation.y += clamp(yaw_diff, -turn_spd * delta, turn_spd * delta)

	# Gentle player personal-space slowdown/avoidance so cat never clips through player's feet
	var speed_mult = 1.0
	if player_ref != null and is_instance_valid(player_ref):
		var to_p = Vector2(player_ref.global_position.x - global_position.x, player_ref.global_position.z - global_position.z)
		if to_p.length() < 0.58 and to_p.normalized().dot(Vector2(dir.x, dir.z)) > 0.3:
			# Sidestep softly around player or pause briefly
			var tangent = Vector3(-dir.z, 0.0, dir.x)
			dir = (dir * 0.35 + tangent * 0.65).normalized()
			speed_mult = 0.65

	if abs(yaw_diff) > 0.85:
		# Pivoting sharply in place -> play natural turning step clip (zero foot-skid spin!)
		velocity.x = dir.x * walk_spd * 0.25
		velocity.z = dir.z * walk_spd * 0.25
		_play_anim("turn_left" if yaw_diff > 0.0 else "turn_right", 1.0, 0.18)
	else:
		var fwd = -transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var v_spd = walk_spd * speed_mult * max(0.35, cos(yaw_diff))
		velocity.x = fwd.x * v_spd
		velocity.z = fwd.z * v_spd
		_play_anim("walk", clamp(v_spd / max(0.1, stride), 0.55, 1.45), 0.20)

	var prev = global_position
	_apply_gravity_and_slide(delta)
	# Hazard safety clamp (never step into hearth fire or deep water)
	if _is_hazard_pos(global_position):
		global_position = prev
		velocity = Vector3.ZERO
		stats["blockedPathReplans"] += 1
		_enter_state("idle", 3.0)
		return

	var moved = Vector2(global_position.x - prev.x, global_position.z - prev.z).length()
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
		var pref = "hearth" if (weather == "night" and rng.randf() < 0.45) else ("sunspot" if (weather == "day" and rng.randf() < 0.35) else "")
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
		"state": state if state != "stand_up" else "idle",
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
	if st in ["roam", "approach", "pet_reaction", "stand_up"]:
		st = "sit"
	force_state(st)
	return true

func get_debug_dict() -> Dictionary:
	return {
		"catId": cat_id,
		"worldScope": world_scope,
		"state": state,
		"currentAnim": current_anim,
		"pos": [snapped(global_position.x, 0.01), snapped(global_position.y, 0.01), snapped(global_position.z, 0.01)],
		"yaw": snapped(rotation.y, 0.02),
		"onFloor": is_on_floor(),
		"lastAnchorId": last_anchor_id,
		"animationsAvailable": get_animation_list_names(),
		"stats": stats.duplicate(true),
	}
