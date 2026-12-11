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
var core_life_enabled := false
var bowl_portions := {"food": false, "water": false}
var _feeding_kind := ""
var _core_social_timer := 0.0
var _company_cooldown := 0.0
var _company_mode := ""
var _company_anchor: Dictionary = {}
var _company_arrived := false
var _company_waiting := false
var _company_starts := 0
var _company_visits := 0
var _company_exits := 0
var _bowl_uses := {"food": 0, "water": 0}
var g30_sleep_asset_status: String = "DISABLED"
var _mature_body_active := false
var _belly_lying_available := false
var _lie_style: String = "side"
var _transition_queue: Array[String] = []
var _transition_origin_state: String = ""
var _posture_pet_playing := false
var _groom_playing := false
var _groom_cooldown := 14.0
var _eat_drink_cooldown := 20.0
var _scratch_cooldown := 25.0
var _living_action: String = "" # "", "eat_start", "eat_loop", "eat_end", "scratch", "stretch"
var _living_loop_timer := 0.0
var _living_loop_duration := 0.0
var _pending_post_wake_stretch := false
var _missing_required_clips: Array[String] = []
var _resolved_anim_cache: Dictionary = {}
var test_mature_body_scene_override: Node3D = null
var _g30_turning_in_place := false
var _g30_move_speed := 0.0
var _turn_phase: String = "" # "", "braking", "turning"
var _turn_dir: float = 0.0
var _turn_target_yaw: float = 0.0
var _turn_clip_key: String = ""
var _turn_clip_len: float = 0.40
var _turn_elapsed: float = 0.0
var _turn_total_planned_rad: float = 0.0
var _turn_applied_rad: float = 0.0
var _turn_curve: Array = []
var _pending_anchor_action: String = "" # "", "bowl", "scratch", "bed", "arrive_post"
var _walk_arc_mode: String = "walk" # "walk", "walk_left", "walk_right"
var _walk_blend_timer := 0.0
var _avoid_detour_active := false
var _avoid_detour_pos: Vector3 = Vector3.ZERO
var _avoid_detour_count := 0
var _avoid_block_timer := 0.0
var _avoid_replan_count := 0
var _player_was_outside := false
var _homecoming_cooldown := 0.0
const LYING_SIZE := Vector3(.30, .14, .62)
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _standing_shape: Shape3D = _body_shape.shape
@onready var _standing_offset: Vector3 = _body_shape.position
var _lying_shape := BoxShape3D.new()
var current_anim: String = ""
var target_anchor: Dictionary = {}
var _home_toy_request := ""
var _home_toy_until := 0
var _home_scratch_visited: Dictionary = {}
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
	"turnMidClipSwitches": 0,
	"anchorYawSnaps": 0,
	"avoidanceTriggers": 0,
	"lateralSlideRejects": 0,
	"groomsPlayed": 0,
	"stretchesPlayed": 0,
	"eatDrinksPlayed": 0,
	"scratchesPlayed": 0,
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

func _instantiate_cat_glb(res_path: String) -> Node3D:
	if res_path.is_empty():
		return null
	if ResourceLoader.exists(res_path):
		var packed = ResourceLoader.load(res_path)
		if packed is PackedScene:
			return packed.instantiate()
	if FileAccess.file_exists(res_path):
		var doc = GLTFDocument.new()
		var st = GLTFState.new()
		var bytes = FileAccess.get_file_as_bytes(res_path)
		var err = doc.append_from_buffer(bytes, "", st)
		if err == OK:
			return doc.generate_scene(st)
	return null

func _get_active_anim_map() -> Dictionary:
	if _mature_body_active:
		var mb_anims = archetype.get("matureBody", {}).get("animations", {})
		if mb_anims is Dictionary and not mb_anims.is_empty():
			return mb_anims
	return archetype.get("animations", {})

func _resolve_anim_candidates_on(player_node: AnimationPlayer, anim_map: Dictionary, logical_key: String) -> Array[String]:
	var found: Array[String] = []
	if player_node == null:
		return found
	var raw = anim_map.get(logical_key, logical_key)
	var targets: Array = raw if raw is Array else [raw]
	var all_names := player_node.get_animation_list()
	for t in targets:
		var target := str(t)
		if target.is_empty():
			continue
		if player_node.has_animation(target):
			var anim_res := player_node.get_animation(target)
			if anim_res != null and anim_res.length > 0.01 and not (target in found):
				found.append(target)
			continue
		var target_lc := target.to_lower()
		for an in all_names:
			var an_lc := an.to_lower()
			if an_lc == target_lc or an_lc.ends_with("/" + target_lc):
				var anim_res := player_node.get_animation(an)
				if anim_res != null and anim_res.length > 0.01 and not (an in found):
					found.append(an)
				break
	return found

func _rebuild_anim_cache() -> void:
	_resolved_anim_cache.clear()
	if anim_player == null:
		return
	var amap := _get_active_anim_map()
	for key in amap.keys():
		var k := str(key)
		var cands := _resolve_anim_candidates_on(anim_player, amap, k)
		if not cands.is_empty():
			_resolved_anim_cache[k] = cands

func _validate_mature_body_candidate(candidate: Node3D, mb_cfg: Dictionary) -> Dictionary:
	var ap := _find_animation_player(candidate)
	if ap == null:
		return {"ok": false, "reason": "NO_ANIMATION_PLAYER", "missing": ["AnimationPlayer"]}
	var mb_anims: Dictionary = mb_cfg.get("animations", {})
	var req: Array = mb_cfg.get("requiredClips", [])
	var missing: Array[String] = []
	for key in req:
		var k := str(key)
		if _resolve_anim_candidates_on(ap, mb_anims, k).is_empty():
			missing.append(k)
	if not missing.is_empty():
		return {"ok": false, "reason": "INCOMPLETE_CLIPS", "missing": missing}
	return {"ok": true, "animPlayer": ap, "missing": []}

func _load_visual_and_audio() -> void:
	var fallback_path := str(archetype.get("glbResPath", "res://assets/glb/cat_domestic_tabby.glb"))
	var glb_path := fallback_path
	_mature_body_active = false
	_belly_lying_available = false
	_missing_required_clips.clear()
	var mb_cfg: Dictionary = archetype.get("matureBody", {})

	if g30_enabled:
		var g30_sleep_path := str(mb_cfg.get("glbResPath", archetype.get("g30SleepGlbResPath", "")))
		var candidate: Node3D = null
		if test_mature_body_scene_override != null:
			candidate = test_mature_body_scene_override
		elif not g30_sleep_path.is_empty() and (ResourceLoader.exists(g30_sleep_path) or FileAccess.file_exists(g30_sleep_path)):
			candidate = _instantiate_cat_glb(g30_sleep_path)
			if candidate == null:
				g30_sleep_asset_status = "LOAD_ERROR_FALLBACK_SAFE_SIT"
				push_warning("TE-G30: Mature cat GLB failed to load (%s); safely falling back to verified tabby." % g30_sleep_path)
		else:
			g30_sleep_asset_status = "MISSING_FALLBACK_SAFE_SIT"
			push_warning("TE-G30: Mature true-sleep cat GLB not found (%s); safely falling back to verified tabby sit/walk without fake sleep." % g30_sleep_path)

		if candidate != null:
			var check := _validate_mature_body_candidate(candidate, mb_cfg)
			if check.get("ok", false):
				glb_instance = candidate
				_mature_body_active = true
				g30_sleep_asset_status = "MATURE_BODY_FIXTURE_LOADED" if test_mature_body_scene_override != null else "MATURE_BODY_LOADED"
			else:
				_missing_required_clips = check.get("missing", [])
				g30_sleep_asset_status = "INCOMPLETE_CLIPS_FALLBACK_SAFE_SIT"
				push_warning("TE-G30: Mature cat asset rejected (%s, missing=%s); safely falling back to verified tabby." % [str(check.get("reason", "INVALID")), str(_missing_required_clips)])
				if candidate != test_mature_body_scene_override:
					candidate.queue_free()
	else:
		g30_sleep_asset_status = "DISABLED"
		var sleep_model := str(archetype.get("sleepGlbResPath", ""))
		var preview_requested := OS.is_debug_build() and "--g14-sleep-preview" in OS.get_cmdline_user_args()
		if preview_requested and not sleep_model.is_empty() and (ResourceLoader.exists(sleep_model) or FileAccess.file_exists(sleep_model)):
			glb_path = sleep_model

	if glb_instance == null:
		glb_instance = _instantiate_cat_glb(glb_path)
	assert(glb_instance != null, "Failed to load rigged cat GLB: " + glb_path)

	if _mature_body_active:
		var xform: Dictionary = mb_cfg.get("transform", {})
		model_root.rotation.y = float(xform.get("yawOffsetRad", archetype.get("modelYawOffsetRad", PI)))
		var sc := float(xform.get("scale", 1.0))
		model_root.scale = Vector3.ONE * sc
		model_root.position = Vector3(0.0, float(xform.get("groundOffsetM", 0.0)), 0.0)
	else:
		model_root.rotation.y = float(archetype.get("modelYawOffsetRad", PI))
		model_root.scale = Vector3.ONE
		model_root.position = Vector3.ZERO
	model_root.add_child(glb_instance)
	_sanitize_cat_materials(glb_instance)
	anim_player = _find_animation_player(glb_instance)
	assert(anim_player != null, "Cat GLB missing AnimationPlayer!")
	if _mature_body_active:
		anim_player.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_rebuild_anim_cache()

	# Set seamless loop mode on cyclic animations & verify real lying capability
	if _mature_body_active:
		_lying_available = true
		_belly_lying_available = (
			not _resolve_anim_name("lie_belly_start").is_empty()
			and not _resolve_anim_name("lie_belly_loop").is_empty()
			and not _resolve_anim_name("lie_belly_sleep_start").is_empty()
			and not _resolve_anim_name("lie_belly_sleep").is_empty()
			and not _resolve_anim_name("lie_belly_sleep_end").is_empty()
			and not _resolve_anim_name("lie_belly_end").is_empty()
		)
	else:
		_lying_available = not _resolve_anim_name("lie_down").is_empty() and not _resolve_anim_name("side_sleep").is_empty() and not _resolve_anim_name("rise").is_empty()
	var loops = ["idle", "walk", "walk_left", "walk_right", "trot", "sit", "rest", "sleep", "side_sleep", "lie_side_loop", "lie_side_sleep", "lie_belly_loop", "lie_belly_sleep", "eat", "drink"]
	if not _mature_body_active:
		loops.append("turn_left")
		loops.append("turn_right")
	for lname in loops:
		for an in _resolved_anim_cache.get(lname, []):
			if anim_player.has_animation(an):
				anim_player.get_animation(an).loop_mode = Animation.LOOP_LINEAR
	var oneshots = ["stand_up", "pet_reaction", "pet_idle", "pet_sit", "pet_lie", "lie_down", "rise", "sit_start", "sit_end", "turn_180_left", "turn_180_right", "lie_side_start", "lie_side_sleep_start", "lie_side_sleep_end", "lie_side_end", "lie_belly_start", "lie_belly_sleep_start", "lie_belly_sleep_end", "lie_belly_end", "trans_sit_lie_side", "trans_lie_side_sit", "trans_sit_lie_belly", "trans_lie_belly_sit", "groom", "stretch", "wash", "eat_start", "eat_end", "scratch_vert", "scratch_horiz"]
	if _mature_body_active:
		oneshots.append("turn_left")
		oneshots.append("turn_right")
	for oneshot in oneshots:
		for an in _resolved_anim_cache.get(oneshot, []):
			if anim_player.has_animation(an):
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
	var mat_cfg: Dictionary = archetype.get("matureBody", {}).get("materials", {}) if _mature_body_active else {}
	var eye_hints: Array = mat_cfg.get("eyeNameHints", ["eye"])
	var fur_rough := float(mat_cfg.get("furRoughness", 1.0 if _mature_body_active else 0.80))
	var fur_spec := float(mat_cfg.get("furMetallicSpecular", 0.18))
	var fur_rim := float(mat_cfg.get("furRim", 0.0 if _mature_body_active else 0.30))
	var tint_arr: Array = mat_cfg.get("albedoTint", [1.0, 1.0, 1.0])
	var mature_tint := Color(
		clampf(float(tint_arr[0]) if tint_arr.size() > 0 else 1.0, 0.0, 1.0),
		clampf(float(tint_arr[1]) if tint_arr.size() > 1 else 1.0, 0.0, 1.0),
		clampf(float(tint_arr[2]) if tint_arr.size() > 2 else 1.0, 0.0, 1.0),
		1.0
	)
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
				var is_eye := false
				var n_lc := node.name.to_lower()
				var m_lc := dup.resource_name.to_lower()
				for h in eye_hints:
					var h_lc := str(h).to_lower()
					if h_lc in n_lc or h_lc in m_lc:
						is_eye = true
						break
				if _mature_body_active:
					# CAT-LIGHT-01: Mature single-atlas PBR must stay strictly opaque (never alphaMode: BLEND,
					# which bypasses opaque SDFGI/SSAO occlusion in Forward+), with zero artificial rim,
					# zero >1 albedo boost, zero clearcoat bleed onto fur, and ORM roughness intact
					# (ORM green channel already encodes ~0.93 matte fur and ~0.06 glossy eyes).
					dup.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
					dup.cull_mode = BaseMaterial3D.CULL_BACK
					dup.roughness = fur_rough
					dup.metallic = 0.0
					dup.metallic_specular = fur_spec
					dup.clearcoat_enabled = false
					dup.clearcoat = 0.0
					dup.rim_enabled = fur_rim > 0.001
					dup.rim = maxf(0.0, fur_rim)
					dup.albedo_color = mature_tint
				elif is_eye:
					dup.roughness = 0.08
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.90
					dup.clearcoat_roughness = 0.06
					dup.metallic_specular = 0.65
				else:
					dup.roughness = fur_rough
					dup.metallic = 0.0
					dup.rim_enabled = true
					dup.rim = fur_rim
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

func _resolve_anim_name(logical_key: String, pick_variant: bool = false) -> String:
	if anim_player == null:
		return ""
	if _resolved_anim_cache.has(logical_key):
		var cands: Array = _resolved_anim_cache[logical_key]
		if not cands.is_empty():
			if pick_variant and cands.size() > 1:
				return str(cands[rng.randi_range(0, cands.size() - 1)])
			return str(cands[0])
	var fallback := _resolve_anim_candidates_on(anim_player, _get_active_anim_map(), logical_key)
	if fallback.is_empty():
		return ""
	_resolved_anim_cache[logical_key] = fallback
	return fallback[0]

func _advance_manual_anim(dt: float) -> void:
	if _mature_body_active and anim_player != null and anim_player.callback_mode_process == AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
		if dt > 0.0:
			anim_player.advance(dt)

func _play_anim(logical_key: String, speed_scale: float = 1.0, blend: float = 0.26, pick_variant: bool = false, force_restart: bool = false) -> void:
	if anim_player == null:
		return
	var an = _resolve_anim_name(logical_key, pick_variant)
	if an == "":
		return
	var eff_speed := 1.0 if (_mature_body_active and anim_player.callback_mode_process == AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL) else speed_scale
	if force_restart or current_anim != an or not anim_player.is_playing():
		anim_player.speed_scale = eff_speed
		anim_player.play(an, blend)
		current_anim = an
		if _mature_body_active and anim_player.callback_mode_process == AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			anim_player.advance(0.0)
	else:
		anim_player.speed_scale = eff_speed

func get_animation_list_names() -> Array:
	if anim_player == null:
		return []
	return Array(anim_player.get_animation_list())

func _is_lying() -> bool:
	return state in ["rest", "sleep"]

func _lie_key(suffix: String) -> String:
	var style := _lie_style if (_belly_lying_available and _lie_style == "belly") else "side"
	return "lie_" + style + "_" + suffix

func _build_mature_transition_clips(from_state: String, to_state: String) -> Dictionary:
	# Returns { "state": "lie_down"|"stand_up", "clips": Array[String] } or empty if direct.
	var clips: Array[String] = []
	var trans_state := "stand_up"
	var from_lying := from_state in ["rest", "sleep"]
	var to_lying := to_state in ["rest", "sleep"]

	if not from_lying and to_lying:
		trans_state = "lie_down"
		if _belly_lying_available and rng.randf() < 0.42:
			_lie_style = "belly"
		else:
			_lie_style = "side"
		var trans_sit := "trans_sit_lie_" + _lie_style
		if from_state == "sit" and not _resolve_anim_name(trans_sit).is_empty():
			clips.append(trans_sit)
		else:
			if from_state == "sit" and not _resolve_anim_name("sit_end").is_empty():
				clips.append("sit_end")
			clips.append(_lie_key("start"))
		if to_state == "sleep":
			clips.append(_lie_key("sleep_start"))
	elif from_state == "rest" and to_state == "sleep":
		trans_state = "lie_down"
		clips.append(_lie_key("sleep_start"))
	elif from_state == "sleep" and to_state == "rest":
		trans_state = "stand_up"
		clips.append(_lie_key("sleep_end"))
	elif from_lying and not to_lying:
		trans_state = "stand_up"
		if from_state == "sleep":
			clips.append(_lie_key("sleep_end"))
		var trans_to_sit := "trans_lie_" + _lie_style + "_sit"
		if to_state == "sit" and not _resolve_anim_name(trans_to_sit).is_empty():
			clips.append(trans_to_sit)
		else:
			clips.append(_lie_key("end"))
			if to_state == "sit" and not _resolve_anim_name("sit_start").is_empty():
				clips.append("sit_start")
	elif from_state != "sit" and to_state == "sit":
		if not _resolve_anim_name("sit_start").is_empty():
			trans_state = "lie_down"
			clips.append("sit_start")
	elif from_state == "sit" and to_state in ["idle", "roam", "approach"]:
		if not _resolve_anim_name("sit_end").is_empty():
			trans_state = "stand_up"
			clips.append("sit_end")

	var valid: Array[String] = []
	for c in clips:
		if not _resolve_anim_name(c).is_empty():
			valid.append(c)
	if valid.is_empty():
		return {}
	return {"state": trans_state, "clips": valid}

func _advance_transition_queue() -> bool:
	if _transition_queue.is_empty():
		return false
	var clip: String = _transition_queue.pop_front()
	var an := _resolve_anim_name(clip)
	if an.is_empty():
		return _advance_transition_queue()
	var anim_res := anim_player.get_animation(an)
	state_timer = 0.0
	state_duration = anim_res.length if anim_res != null else 0.6
	if clip.begins_with("lie_") or clip in ["lie_down", "rise"] or clip.begins_with("trans_"):
		_set_lying_collider(true)
	else:
		_set_lying_collider(false)
	_play_anim(clip, 1.0, 0.14, false, true)
	return true

func _start_clip_chain(transition: String, clips: Array[String], next: String, duration_override: float, origin_state: String) -> void:
	pending_next_state = next
	_pending_duration = duration_override
	_transition_origin_state = origin_state
	_transition_queue = clips.duplicate()
	_posture_pet_playing = false
	_set_state(transition)
	if not _advance_transition_queue():
		_enter_state(next, duration_override, true)

func _start_posture_transition(transition: String, clip: String, next: String, duration_override: float) -> void:
	_start_clip_chain(transition, [clip], next, duration_override, state)


func _reset_motion_helpers() -> void:
	_g30_move_speed = 0.0
	_g30_turning_in_place = false
	_turn_phase = ""
	_turn_dir = 0.0
	_turn_clip_key = ""
	_turn_elapsed = 0.0
	_turn_total_planned_rad = 0.0
	_turn_applied_rad = 0.0
	_turn_curve = []
	_pending_anchor_action = ""
	_walk_arc_mode = "walk"
	_walk_blend_timer = 0.0
	_avoid_detour_active = false
	_avoid_detour_count = 0
	_avoid_block_timer = 0.0
	_avoid_replan_count = 0

func _set_state(next: String) -> void:
	state = next
	state_timer = 0.0
	stuck_timer = 0.0
	_reset_motion_helpers()
	_posture_pet_playing = false
	_groom_playing = false
	_living_action = ""
	_living_loop_timer = 0.0
	_living_loop_duration = 0.0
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
		if _mature_body_active:
			if state == "sleep" and next == "idle" and rng.randf() < float(archetype.get("behavior", {}).get("postWakeStretchProb", 0.65)):
				_pending_post_wake_stretch = true
			var plan := _build_mature_transition_clips(state, next)
			if not plan.is_empty():
				_start_clip_chain(str(plan["state"]), plan["clips"], next, duration_override, state)
				return
		else:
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
	_transition_queue.clear()
	_transition_origin_state = ""
	_set_state(next)
	_set_lying_collider(_is_lying())
	var range_key := next + "DurationRangeSec"
	var limits: Array = archetype.get("behavior", {}).get(range_key, [4.0, 9.0])
	state_duration = duration_override if duration_override > 0.0 else rng.randf_range(float(limits[0]), float(limits[1]))
	match next:
		"idle":
			if _mature_body_active and _pending_post_wake_stretch and not _resolve_anim_name("stretch").is_empty():
				_pending_post_wake_stretch = false
				_living_action = "stretch"
				stats["stretchesPlayed"] = int(stats.get("stretchesPlayed", 0)) + 1
				var st_anim := anim_player.get_animation(_resolve_anim_name("stretch")) if anim_player != null else null
				state_duration = maxf(state_duration, (st_anim.length if st_anim != null else 5.2) + 2.0)
				_play_anim("stretch", 1.0, 0.22, false, true)
			else:
				_pending_post_wake_stretch = false
				_play_anim("idle", 1.0, 0.26, _mature_body_active)
		"sit":
			_play_anim("sit", 1.0, 0.26, _mature_body_active)
			if _company_arrived and not _company_waiting:
				_company_waiting = true
				_company_visits += 1
				if _company_mode == "standing":
					_play_chirp_if_ready()
		"rest":
			if _mature_body_active:
				_play_anim(_lie_key("loop"), 1.0, 0.24, true)
			else:
				_play_anim("side_sleep")
		"sleep":
			if _mature_body_active:
				_play_anim(_lie_key("sleep"), 1.0, 0.24, false)
			else:
				_play_anim("side_sleep")
		"pet_reaction":
			var pet_key := "pet_idle" if (_mature_body_active and not _resolve_anim_name("pet_idle").is_empty()) else "pet_reaction"
			var pet_anim := anim_player.get_animation(_resolve_anim_name(pet_key)) if anim_player != null else null
			var default_pet_dur := pet_anim.length if pet_anim != null else 2.4
			state_duration = duration_override if duration_override > 0.0 else default_pet_dur
			_play_anim(pet_key, 1.0, 0.18, false, true)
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

func set_home_item_anchor(uid: String, anchor: Dictionary) -> void:
	for i in range(anchors.size() - 1, -1, -1):
		if anchors[i].get("homeItem") == uid:
			anchors.remove_at(i)
	if target_anchor.get("homeItem") == uid:
		if state == "roam" or home_item_in_use(uid):
			_reset_motion_helpers()
			_pending_anchor_action = ""
			_living_action = ""
			_enter_state("idle", 2.0)
			nav_agent.target_position = global_position
		target_anchor = {}
	if _home_toy_request == uid:
		_home_toy_request = ""
	_home_scratch_visited.erase(uid)
	if not anchor.is_empty():
		anchors.append(anchor)

func home_item_in_use(uid: String) -> bool:
	return target_anchor.get("homeItem") == uid and (_living_action == "scratch" or
		_pending_anchor_action in ["scratch", "home_toy"] or (state == "sit" and target_anchor.get("use") == "toy" and state_timer < 4.0))

func notice_home_toy(uid: String) -> bool:
	for anchor in anchors:
		if anchor.get("homeItem") == uid and anchor.get("use") == "toy" and can_reach_position(Vector3(
			anchor.pos[0], anchor.pos[1], anchor.pos[2])):
			_home_toy_request = uid
			_home_toy_until = Time.get_ticks_msec() + 45000
			return true
	return false

func _try_home_item_visit() -> bool:
	if not _mature_body_active or not core_life_enabled or roam_cooldown > 0.0:
		return false
	if Time.get_ticks_msec() > _home_toy_until:
		_home_toy_request = ""
	var rainy: bool = world_loader_ref.lighting.current_weather != "day"
	for anchor in anchors:
		var uid: String = str(anchor.get("homeItem", ""))
		if uid == "" or (rainy and "porch" in anchor.tags):
			continue
		var toy: bool = anchor.use == "toy" and uid == _home_toy_request
		var scratch: bool = anchor.use == "scratch" and _scratch_cooldown <= 0.0 and not _home_scratch_visited.has(uid)
		if not toy and not scratch:
			continue
		if can_reach_position(Vector3(anchor.pos[0], anchor.pos[1], anchor.pos[2])) and _begin_nav_to_anchor(anchor, "roam"):
			if toy:
				_home_toy_request = ""
			else:
				_home_scratch_visited[uid] = true
			return true
	return false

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
	nav_agent.target_desired_distance = 0.12 if anchor.has("bowlKind") or anchor.has("homeItem") else 0.24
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


func find_bowl_target(eye: Vector3, direction: Vector3) -> String:
	if not core_life_enabled or player_ref.is_seated:
		return ""
	var best_kind := ""
	var best_dot := 0.97
	for kind in world_loader_ref.core_cat_bowls:
		var bowl: MeshInstance3D = world_loader_ref.core_cat_bowls[kind]
		var to_bowl := bowl.global_position - eye
		var facing := to_bowl.normalized().dot(direction)
		if to_bowl.length() <= 2.15 and facing > best_dot and _core_clear_view(eye, bowl.global_position):
			best_kind = kind
			best_dot = facing
	return best_kind


func bowl_prompt(kind: String) -> String:
	if bowl_portions[kind]:
		return "[E] 食碗（有粮）" if kind == "food" else "[E] 水碗（有水）"
	return "[E] 添猫粮（食碗空）" if kind == "food" else "[E] 倒清水（水碗空）"


func refill_bowl(kind: String) -> String:
	if bowl_portions[kind]:
		return "食碗里还有粮" if kind == "food" else "水碗里还有水"
	_set_bowl_portion(kind, true)
	_eat_drink_cooldown = minf(_eat_drink_cooldown, 3.0)
	return "给猫咪添好了粮" if kind == "food" else "给猫咪倒好了清水"


func _set_bowl_portion(kind: String, present: bool) -> void:
	bowl_portions[kind] = present
	var visual: MeshInstance3D = world_loader_ref.core_cat_bowls.get(kind)
	if is_instance_valid(visual):
		visual.visible = present


func pet_prompt() -> String:
	if _company_waiting:
		return "[E] 轻抚身边的猫咪" if _company_mode == "seat" else "[E] 回应猫咪的亲近"
	return "[E] 轻抚海边狸花猫"


func _core_clear_view(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _core_update_company(delta: float) -> void:
	_core_social_timer += delta
	if _core_social_timer < 0.25:
		return
	_company_cooldown = maxf(0.0, _company_cooldown - _core_social_timer)
	_core_social_timer = 0.0
	if not is_instance_valid(player_ref):
		return
	var eye: Vector3 = player_ref.camera.global_position
	var seated: bool = player_ref.is_seated
	if not _company_mode.is_empty():
		var expected_seat := str(_company_anchor.get("seatId", ""))
		var at: Vector3 = Vector3(_company_anchor.pos[0], _company_anchor.pos[1], _company_anchor.pos[2])
		var still_available := (
			str(player_ref.active_seat.get("id", "")) == expected_seat
			and eye.distance_to(at) < 2.55
			and _core_clear_view(eye, at + Vector3.UP * 0.20)
		)
		var expected_states := ["lie_down", "sit"] if _company_arrived else ["stand_up", "approach"]
		if not still_available or state not in expected_states:
			if not _company_waiting and state in ["stand_up", "approach"]:
				_enter_state("idle", 3.0)
			_end_core_company()
		return
	if _company_cooldown > 0.0 or state not in ["idle", "sit"] or not _living_action.is_empty() or _posture_pet_playing:
		return
	if player_ref.water_mode != player_ref.WaterMode.LAND or player_ref.boat_riding or player_ref.bike_riding:
		return
	if eye.distance_to(pet_focus()) > (6.0 if seated else 4.6):
		return
	if not seated and not _core_clear_view(eye, pet_focus()):
		return
	var chosen: Dictionary = {}
	var nearest := 2.05
	for anchor in anchors:
		if seated:
			if str(anchor.get("seatId", "")) != str(player_ref.active_seat.get("id", "")):
				continue
		elif "indoor" not in anchor.tags or anchor.has("seatId") or anchor.has("bowlKind") or "bed" in anchor.tags:
			continue
		var goal := Vector3(anchor.pos[0], anchor.pos[1], anchor.pos[2])
		var goal_focus := goal + Vector3.UP * 0.22
		var distance := eye.distance_to(goal_focus)
		if distance < nearest and distance > 1.2 and _core_clear_view(eye, goal_focus) and can_reach_position(goal):
			chosen = anchor
			nearest = distance
	if chosen.is_empty():
		_company_cooldown = 4.0
		return
	var target := chosen.duplicate()
	target["tags"] = ["core_company"]
	target["yaw"] = atan2(float(target.pos[0]) - eye.x, float(target.pos[2]) - eye.z)
	if _begin_nav_to_anchor(target, "approach"):
		_company_mode = "seat" if seated else "standing"
		_company_anchor = target
		_company_cooldown = 32.0
		_company_starts += 1


func _end_core_company() -> void:
	if not _company_mode.is_empty():
		_company_exits += 1
	_company_mode = ""
	_company_anchor = {}
	_company_arrived = false
	_company_waiting = false


func _start_core_feeding() -> bool:
	if not _mature_body_active or _eat_drink_cooldown > 0.0:
		return false
	for anchor in anchors:
		var kind := str(anchor.get("bowlKind", ""))
		if not bowl_portions.get(kind, false):
			continue
		var at := Vector3(anchor.pos[0], anchor.pos[1], anchor.pos[2])
		if can_reach_position(at) and _begin_nav_to_anchor(anchor, "roam"):
			_eat_drink_cooldown = 10.0 # Bound retries if a path becomes blocked.
			return true
	return false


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
	if core_life_enabled and (_living_action.begins_with("eat_") or (state == "roam" and target_anchor.has("bowlKind"))):
		stats["petRejected"] += 1
		return {"accepted": false, "reason": "USING_BOWL", "message": "猫咪正去用碗，等它一下"}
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
	if _company_waiting:
		_end_core_company()
	stats["petAccepted"] += 1
	pet_cooldown = float(beh.get("petCooldownSec", 3.2))
	if not _audio_paused and purr_audio.stream != null and not purr_audio.playing:
		purr_audio.volume_db = -9.0 if _is_lying() else (-5.5 if g30_enabled else -4.0)
		purr_audio.play()
	if _is_lying():
		if _mature_body_active and state == "rest" and not _resolve_anim_name("pet_lie").is_empty():
			_posture_pet_playing = true
			state_duration = maxf(state_duration, state_timer + 2.8)
			_play_anim("pet_lie", 1.0, 0.18, false, true)
			return {"accepted": true, "reason": "OK_REST_CARESS",
				"distM": snapped(dist, 0.02), "message": "猫咪轻轻呼噜，享受着抚摸"}
		return {"accepted": true, "reason": "OK_SLEEP_PURR" if state == "sleep" else "OK_REST_PURR",
			"distM": snapped(dist, 0.02), "message": "猫咪轻轻呼噜，继续躺着"}
	# A seated cat can accept contact without changing its support or heading.
	if state == "sit":
		state_duration = maxf(state_duration, state_timer + 2.4)
		if _mature_body_active and not _resolve_anim_name("pet_sit").is_empty():
			_posture_pet_playing = true
			_play_anim("pet_sit", 1.0, 0.18, false, true)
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
	_groom_cooldown = max(0.0, _groom_cooldown - delta)
	_eat_drink_cooldown = max(0.0, _eat_drink_cooldown - delta)
	_scratch_cooldown = max(0.0, _scratch_cooldown - delta)
	state_timer += delta
	if core_life_enabled:
		_core_update_company(delta)

	# Distance LOD throttling for non-moving AI decisions
	var dist_to_player = 3.0
	if player_ref != null and is_instance_valid(player_ref):
		dist_to_player = global_position.distance_to(player_ref.global_position)
	var far_lod = dist_to_player > float(archetype.get("behavior", {}).get("lodFarDistanceM", 9.5))

	if state in ["lie_down", "stand_up"]:
		velocity.x = 0.0
		velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		_advance_manual_anim(delta)
		if not anim_player.is_playing() or state_timer >= state_duration + 0.35:
			if _advance_transition_queue():
				return
			var next := pending_next_state
			if state == "lie_down":
				if next not in ["rest", "sleep", "sit"]:
					# A cancelled lowering transition reaches a full posture before rising safely.
					state = "rest" if _body_shape.shape == _lying_shape else "sit"
					if _mature_body_active:
						var rise_plan := _build_mature_transition_clips(state, next)
						if not rise_plan.is_empty():
							_start_clip_chain(str(rise_plan["state"]), rise_plan["clips"], next, _pending_duration, state)
							return
					else:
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
	_advance_manual_anim(delta)
	# Contextual living action state progression (eat/drink at bowl, claw-sharpening at post, post-wake stretch)
	if not _living_action.is_empty():
		if _living_action == "eat_start":
			if anim_player == null or not anim_player.is_playing():
				_living_action = "eat_loop"
				_living_loop_timer = 0.0
				_living_loop_duration = rng.randf_range(5.0, 8.5)
				var eat_clip: String
				if core_life_enabled:
					eat_clip = "eat" if _feeding_kind == "food" else "drink"
					_set_bowl_portion(_feeding_kind, false)
					_bowl_uses[_feeding_kind] += 1
				else:
					eat_clip = "eat" if rng.randf() < 0.55 else "drink"
				_play_anim(eat_clip, 1.0, 0.18, false, true)
			return
		elif _living_action == "eat_loop":
			_living_loop_timer += delta
			if _living_loop_timer >= _living_loop_duration:
				_living_action = "eat_end"
				_play_anim("eat_end", 1.0, 0.18, false, true)
			return
		elif _living_action in ["eat_end", "scratch", "stretch"]:
			if anim_player == null or not anim_player.is_playing():
				_living_action = ""
				_play_anim("idle", 1.0, 0.24, _mature_body_active)
			return

	if (_posture_pet_playing or _groom_playing) and anim_player != null and not anim_player.is_playing():
		_posture_pet_playing = false
		_groom_playing = false
		if state == "sit":
			_play_anim("sit", 1.0, 0.22, _mature_body_active)
		elif state == "idle":
			_play_anim("idle", 1.0, 0.22, _mature_body_active)
		elif state == "rest" and _mature_body_active:
			_play_anim(_lie_key("loop"), 1.0, 0.22, true)
	# Restrained autonomous grooming (Lick / Scratching / seated face-wash) on mature body while seated or standing.
	if _mature_body_active and _living_action.is_empty() and not _posture_pet_playing and not _groom_playing and _groom_cooldown <= 0.0 and state in ["idle", "sit"] and state_timer > 1.8 and state_duration - state_timer > 4.0:
		var groom_key := "wash" if (state == "sit" and rng.randf() < 0.45 and not _resolve_anim_name("wash").is_empty()) else "groom"
		if not _resolve_anim_name(groom_key).is_empty() and rng.randf() < 0.35:
			_groom_playing = true
			_groom_cooldown = float(archetype.get("behavior", {}).get("groomCooldownSec", 28.0))
			stats["groomsPlayed"] = int(stats.get("groomsPlayed", 0)) + 1
			_play_anim(groom_key, 1.0, 0.22, true, true)
		else:
			_groom_cooldown = 10.0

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
	if not core_life_enabled and state in ["idle", "sit"] and roam_cooldown <= 0.0 and player_ref != null and is_instance_valid(player_ref) and player_ref.is_seated and dist_to_player < 5.0:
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

func _sample_normalized_curve(curve: Array, u: float) -> float:
	if curve.is_empty():
		return clampf(u, 0.0, 1.0)
	var uc := clampf(u, 0.0, 1.0)
	var n := curve.size() - 1
	if n <= 0:
		return uc
	var idx_f := uc * float(n)
	var i0 := int(floor(idx_f))
	var i1 := mini(i0 + 1, n)
	var frac := idx_f - float(i0)
	return lerpf(float(curve[i0]), float(curve[i1]), frac)

func _begin_mature_turn(target_yaw: float, pending_action: String = "") -> void:
	_turn_target_yaw = wrapf(target_yaw, -PI, PI)
	_pending_anchor_action = pending_action
	var yaw_diff := wrapf(_turn_target_yaw - rotation.y, -PI, PI)
	if absf(yaw_diff) < 0.14:
		_turn_phase = ""
		_g30_turning_in_place = false
		if not pending_action.is_empty():
			_complete_anchor_arrival(pending_action)
		return
	if _g30_move_speed > 0.05:
		_turn_phase = "braking"
		_g30_turning_in_place = true
		return
	_lock_mature_turn_clip()

func _lock_mature_turn_clip() -> void:
	var mb_loc: Dictionary = archetype.get("matureBody", {}).get("locomotion", {})
	var yaw_diff := wrapf(_turn_target_yaw - rotation.y, -PI, PI)
	var abs_diff := absf(yaw_diff)
	if abs_diff < 0.10:
		_turn_phase = ""
		_g30_turning_in_place = false
		var pact := _pending_anchor_action
		_pending_anchor_action = ""
		if not pact.is_empty():
			_complete_anchor_arrival(pact)
		return
	_turn_dir = 1.0 if yaw_diff >= 0.0 else -1.0
	var thresh_180 := float(mb_loc.get("turn180ThresholdRad", 2.20))
	var use_180 := abs_diff >= thresh_180
	_turn_clip_key = ("turn_180_left" if use_180 else "turn_left") if _turn_dir > 0.0 else ("turn_180_right" if use_180 else "turn_right")
	var an := _resolve_anim_name(_turn_clip_key)
	var anim_res := anim_player.get_animation(an) if (anim_player != null and not an.is_empty()) else null
	_turn_clip_len = anim_res.length if (anim_res != null and anim_res.length > 0.05) else (0.80 if use_180 else 0.40)
	_turn_curve = mb_loc.get("turn180YawCurve" if use_180 else "turn90YawCurve", [])
	# Keep planned yaw close to natural RM clip rotation so paws plant accurately (max 1.18x of natural clip)
	var natural_max := float(mb_loc.get("turn180TotalRad", PI)) if use_180 else float(mb_loc.get("turn90TotalRad", 1.5226)) * 1.15
	_turn_total_planned_rad = minf(abs_diff, natural_max)
	_turn_elapsed = 0.0
	_turn_applied_rad = 0.0
	_turn_phase = "turning"
	_g30_turning_in_place = true
	_g30_move_speed = 0.0
	stats["turnsInPlace"] = int(stats.get("turnsInPlace", 0)) + 1
	_play_anim(_turn_clip_key, 1.0, 0.10, false, true)

func _is_wall_ahead(dir_vec: Vector3, dist_m: float) -> bool:
	var h := Vector3(dir_vec.x, 0.0, dir_vec.z)
	if h.length_squared() < 0.0001:
		return false
	var probe_xform := global_transform.translated(Vector3.UP * 0.06)
	var col := KinematicCollision3D.new()
	if test_move(probe_xform, h.normalized() * dist_m, col):
		return absf(col.get_normal().y) < 0.55
	return false

func _tick_mature_turn(delta: float) -> void:
	var mb_loc: Dictionary = archetype.get("matureBody", {}).get("locomotion", {})
	var cycle_speed := float(mb_loc.get("walkCycleSpeedMps", 0.5893))
	if _turn_phase == "braking":
		# Decelerate cleanly to stop while keeping lockstep foot sync before pivoting!
		_g30_move_speed = move_toward(_g30_move_speed, 0.0, delta * 2.4)
		var forward := -Basis(Vector3.UP, rotation.y).z
		if _g30_move_speed > 0.04 and not _is_wall_ahead(forward, 0.14):
			velocity.x = forward.x * _g30_move_speed
			velocity.z = forward.z * _g30_move_speed
			var prev := global_position
			_apply_gravity_and_slide(delta)
			if _is_hazard_pos(global_position):
				global_position = prev
				velocity = Vector3.ZERO
				_g30_move_speed = 0.0
			else:
				var fdisp := maxf(0.0, (global_position - prev).dot(forward))
				if fdisp > 0.0004:
					_play_anim("walk", 1.0, 0.10)
					_advance_manual_anim(fdisp / cycle_speed)
				else:
					_g30_move_speed = 0.0
		else:
			_g30_move_speed = 0.0
			velocity.x = 0.0
			velocity.z = 0.0
			_apply_gravity_and_slide(delta)
		if _g30_move_speed <= 0.04:
			_g30_move_speed = 0.0
			_lock_mature_turn_clip()
		return

	# Locked turning lifecycle: never switches clip mid-turn, driven by RM angular curve!
	var playback_rate := float(mb_loc.get("turnPlaybackRate", 0.82))
	# Slight cadence scaling when turning less than the full RM angle so small turns feel natural
	var natural_ref := float(mb_loc.get("turn180TotalRad", PI)) if ("180" in _turn_clip_key) else float(mb_loc.get("turn90TotalRad", 1.5226))
	var angle_ratio := clampf(_turn_total_planned_rad / maxf(natural_ref, 0.1), 0.35, 1.0)
	var eff_clip_dur := _turn_clip_len * lerpf(0.65, 1.0, angle_ratio)
	var step_dt := delta * playback_rate
	_turn_elapsed += step_dt
	var u := clampf(_turn_elapsed / maxf(eff_clip_dur, 0.05), 0.0, 1.0)
	var target_applied := _turn_total_planned_rad * _sample_normalized_curve(_turn_curve, u)
	var dyaw := _turn_dir * (target_applied - _turn_applied_rad)
	var prev_pos := global_position
	rotation.y = wrapf(rotation.y + dyaw, -PI, PI)
	_turn_applied_rad = target_applied
	velocity.x = 0.0
	velocity.z = 0.0
	_apply_gravity_and_slide(delta)
	if _is_hazard_pos(global_position):
		global_position = prev_pos
	_advance_manual_anim(step_dt)

	if u >= 1.0 or (anim_player != null and not anim_player.is_playing()):
		var rem := absf(wrapf(_turn_target_yaw - rotation.y, -PI, PI))
		if rem > 0.32:
			# Needs one clean follow-up step (e.g., ~115 deg turned via 90 deg clip + small step)
			_lock_mature_turn_clip()
			return
		_turn_phase = ""
		_g30_turning_in_place = false
		_walk_arc_mode = "walk"
		var pact := _pending_anchor_action
		_pending_anchor_action = ""
		if not pact.is_empty():
			_complete_anchor_arrival(pact)

func _complete_anchor_arrival(action_kind: String) -> void:
	var bowl_kind := str(target_anchor.get("bowlKind", ""))
	if action_kind == "company" and not _company_mode.is_empty():
		_company_arrived = true
		_enter_state("sit", 9.0)
		return
	var core_bowl_ready: bool = action_kind == "core_bowl" and bowl_portions.get(bowl_kind, false)
	if (core_bowl_ready or (action_kind == "bowl" and not core_life_enabled and _eat_drink_cooldown <= 0.0)) and not _resolve_anim_name("eat_start").is_empty():
		_enter_state("idle", 14.0)
		_living_action = "eat_start"
		_feeding_kind = bowl_kind
		_eat_drink_cooldown = 11.0 if core_life_enabled else float(archetype.get("behavior", {}).get("eatDrinkCooldownSec", 55.0))
		stats["eatDrinksPlayed"] = int(stats.get("eatDrinksPlayed", 0)) + 1
		_play_anim("eat_start", 1.0, 0.20, false, true)
		return
	if action_kind == "scratch" and _scratch_cooldown <= 0.0 and not _resolve_anim_name("scratch_vert").is_empty():
		_enter_state("idle", 8.0)
		_living_action = "scratch"
		_scratch_cooldown = float(archetype.get("behavior", {}).get("scratchCooldownSec", 65.0))
		stats["scratchesPlayed"] = int(stats.get("scratchesPlayed", 0)) + 1
		_play_anim("scratch_vert", 1.0, 0.20, false, true)
		return
	if action_kind == "home_toy":
		stats["homeToyVisits"] = int(stats.get("homeToyVisits", 0)) + 1
		_enter_state("sit", 4.5)
		return
	if action_kind == "bed":
		_enter_state("sleep" if rng.randf() < 0.65 else "rest")
		return
	var post_roll := rng.randf()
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

func _try_mature_avoidance(blocked_dir: Vector3, player_blocking: bool) -> bool:
	stats["avoidanceTriggers"] = int(stats.get("avoidanceTriggers", 0)) + 1
	_g30_move_speed = 0.0
	var nav_map := nav_agent.get_navigation_map()
	if _avoid_detour_count < 2 and nav_map.is_valid():
		var base_yaw := atan2(-blocked_dir.x, -blocked_dir.z)
		var probe_angles: Array[float] = [0.85, -0.85, 1.35, -1.35, 1.95, -1.95]
		var goal_tp := nav_agent.target_position
		var best_pt := Vector3.ZERO
		var best_score := 9999.0
		var found := false
		for ang in probe_angles:
			var cand_dir := -Basis(Vector3.UP, base_yaw + ang).z
			var probe_dist := 0.78 if player_blocking else 0.68
			var cand := global_position + cand_dir * probe_dist
			var nav_pt := NavigationServer3D.map_get_closest_point(nav_map, cand)
			if Vector2(nav_pt.x - cand.x, nav_pt.z - cand.z).length() > 0.16 or absf(nav_pt.y - global_position.y) > 0.22:
				continue
			if _is_hazard_pos(nav_pt):
				continue
			if _is_wall_ahead(cand_dir, 0.26):
				continue
			if is_instance_valid(player_ref):
				var pdist := Vector2(nav_pt.x - player_ref.global_position.x, nav_pt.z - player_ref.global_position.z).length()
				if pdist < 0.62:
					continue
			if not can_reach_position(nav_pt):
				continue
			var sc := Vector2(nav_pt.x - goal_tp.x, nav_pt.z - goal_tp.z).length() + absf(ang) * 0.25
			if sc < best_score:
				best_score = sc
				best_pt = nav_pt
				found = true
		if found:
			_avoid_detour_active = true
			_avoid_detour_pos = best_pt
			_avoid_detour_count += 1
			_avoid_block_timer = 0.0
			var to_det := Vector3(best_pt.x - global_position.x, 0.0, best_pt.z - global_position.z)
			if to_det.length() > 0.05:
				var det_yaw := atan2(-to_det.x, -to_det.z)
				if absf(wrapf(det_yaw - rotation.y, -PI, PI)) >= 0.60:
					_begin_mature_turn(det_yaw)
			return true
	# Cannot safely detour: never push or slide sideways — replan once or sit peacefully!
	_avoid_detour_active = false
	stats["blockedPathReplans"] += 1
	if state == "roam" and _avoid_replan_count < 1:
		var alt := _pick_next_anchor("")
		if not alt.is_empty() and str(alt.get("id", "")) != str(target_anchor.get("id", "")):
			_avoid_replan_count += 1
			target_anchor = alt
			var ap = alt["pos"]
			nav_agent.target_position = Vector3(float(ap[0]), float(ap[1]), float(ap[2]))
			stats["pathRequests"] += 1
			_avoid_detour_count = 0
			_avoid_block_timer = 0.0
			var to_alt := nav_agent.target_position - global_position
			to_alt.y = 0.0
			if to_alt.length() > 0.1:
				_begin_mature_turn(atan2(-to_alt.x, -to_alt.z))
			return true
	roam_cooldown = 3.0
	_enter_state("sit", rng.randf_range(4.0, 8.0))
	return false

func _tick_mature_locomotion(delta: float) -> void:
	var loc_cfg: Dictionary = archetype.get("locomotion", {})
	var mb_loc: Dictionary = archetype.get("matureBody", {}).get("locomotion", {})
	var walk_spd := float(mb_loc.get("approachSpeedMps", 0.54) if state == "approach" else mb_loc.get("walkSpeedMps", 0.48))
	var cycle_speed := float(mb_loc.get("walkCycleSpeedMps", 0.5893))
	var arc_cycle_speed := float(mb_loc.get("walkArcCycleSpeedMps", 0.640))
	var arc_turn_rate := float(mb_loc.get("walkArcTurnRadPerSec", 1.9635))
	var arc_enter := float(mb_loc.get("arcWalkEnterRad", 0.24))
	var arc_exit := float(mb_loc.get("arcWalkExitRad", 0.12))
	var turn_enter := float(mb_loc.get("turnEnterRad", 1.05))
	var ramp_a := float(mb_loc.get("startRampAccelMps2", loc_cfg.get("startRampAccelMps2", 1.35)))
	var decel_d := float(mb_loc.get("arrivalDecelDistM", loc_cfg.get("arrivalDecelDistM", 0.62)))

	# 1. Locked turn-in-place or anchor alignment lifecycle takes exclusive control until finished
	if not _turn_phase.is_empty():
		_tick_mature_turn(delta)
		return

	# 2. Check navigation completion / arrival
	if not _avoid_detour_active and (nav_agent.is_navigation_finished() or not nav_agent.is_target_reachable()):
		var tp := nav_agent.target_position
		var dist_goal := Vector2(tp.x - global_position.x, tp.z - global_position.z).length()
		if dist_goal > 0.65:
			stats["blockedPathReplans"] += 1
			roam_cooldown = 2.5
			_enter_state("sit", rng.randf_range(4.0, 8.0))
			return
		var arrived_tags: Array = []
		if not target_anchor.is_empty():
			last_anchor_id = str(target_anchor.get("id", ""))
			arrived_tags = target_anchor.get("tags", [])
			stats["visitedAnchors"][last_anchor_id] = int(stats["visitedAnchors"].get(last_anchor_id, 0)) + 1
		roam_cooldown = float(archetype.get("behavior", {}).get("roamCooldownSec", 6.0))
		var action_kind := "arrive_post"
		if "core_bowl" in arrived_tags and dist_goal < 0.28:
			action_kind = "core_bowl"
		elif "core_company" in arrived_tags:
			action_kind = "company"
		elif not core_life_enabled and ("bowl" in arrived_tags) and _eat_drink_cooldown <= 0.0 and not _resolve_anim_name("eat_start").is_empty():
			action_kind = "bowl"
		elif ("scratch_post" in arrived_tags) and _scratch_cooldown <= 0.0 and not _resolve_anim_name("scratch_vert").is_empty():
			action_kind = "scratch"
		elif "home_toy" in arrived_tags:
			action_kind = "home_toy"
		elif "bed" in arrived_tags:
			action_kind = "bed"
		# Natural orientation alignment before prop interaction (ZERO direct rotation.y snap!)
		if action_kind in ["bowl", "core_bowl", "scratch", "bed", "company", "home_toy"] and target_anchor.has("yaw"):
			var desired_yaw := float(target_anchor.get("yaw", rotation.y))
			if absf(wrapf(desired_yaw - rotation.y, -PI, PI)) > 0.20:
				_begin_mature_turn(desired_yaw, action_kind)
				return
		_complete_anchor_arrival(action_kind)
		return

	# 3. Determine immediate steering target (temporary detour waypoint vs next navmesh corner)
	var steer_pt: Vector3 = _avoid_detour_pos if _avoid_detour_active else nav_agent.get_next_path_position()
	if _avoid_detour_active:
		if Vector2(steer_pt.x - global_position.x, steer_pt.z - global_position.z).length() < 0.24:
			_avoid_detour_active = false
			steer_pt = nav_agent.get_next_path_position()

	var diff := Vector3(steer_pt.x - global_position.x, 0.0, steer_pt.z - global_position.z)
	var dist := diff.length()
	if dist < 0.025:
		_g30_move_speed = 0.0
		velocity.x = 0.0; velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		_play_anim("idle", 1.0, 0.14)
		_advance_manual_anim(delta)
		return

	var dir := diff / dist
	var target_yaw := atan2(-dir.x, -dir.z)
	var yaw_diff := wrapf(target_yaw - rotation.y, -PI, PI)

	# 4. Large heading change -> brake to stop, then execute locked RM-curve turn-in-place!
	if absf(yaw_diff) >= turn_enter:
		_begin_mature_turn(target_yaw)
		_tick_mature_turn(delta)
		return

	# 5. Proactive obstacle & player clearance check (ALL angles, never limited to |yaw_diff| > 0.45!)
	var speed_mult := 1.0
	var front_blocked := false
	var player_blocking := false
	var cur_fwd := -Basis(Vector3.UP, rotation.y).z
	if is_instance_valid(player_ref):
		var to_p := Vector2(player_ref.global_position.x - global_position.x, player_ref.global_position.z - global_position.z)
		var p_dist := to_p.length()
		var p_dot := to_p.normalized().dot(Vector2(cur_fwd.x, cur_fwd.z)) if p_dist > 0.001 else 0.0
		if p_dist < 0.48 and p_dot > 0.05:
			front_blocked = true
			player_blocking = true
		elif p_dist < 0.78 and p_dot > 0.20:
			speed_mult = minf(speed_mult, lerpf(0.28, 1.0, clampf((p_dist - 0.48) / 0.30, 0.0, 1.0)))

	if not front_blocked:
		var lead := global_position + cur_fwd * 0.20
		var ground := NavigationServer3D.map_get_closest_point(nav_agent.get_navigation_map(), lead)
		var off_nav := Vector2(lead.x - ground.x, lead.z - ground.z).length() > 0.14 or absf(ground.y - lead.y) > 0.24
		if off_nav or _is_hazard_pos(lead) or _is_wall_ahead(cur_fwd, 0.18):
			front_blocked = true

	if front_blocked:
		_avoid_block_timer += delta
		_g30_move_speed = 0.0
		velocity.x = 0.0; velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		_play_anim("idle", 1.0, 0.14)
		_advance_manual_anim(delta)
		if _avoid_block_timer >= 0.14:
			_try_mature_avoidance(dir, player_blocking)
		return

	# 6. Select straight walk vs spine-curved arc walk with hysteresis
	var has_arc := not _resolve_anim_name("walk_left").is_empty() and not _resolve_anim_name("walk_right").is_empty()
	if has_arc:
		if _walk_arc_mode == "walk":
			if yaw_diff >= arc_enter:
				_walk_arc_mode = "walk_left"
			elif yaw_diff <= -arc_enter:
				_walk_arc_mode = "walk_right"
		elif _walk_arc_mode == "walk_left":
			if yaw_diff <= -arc_enter:
				_walk_arc_mode = "walk_right"
			elif yaw_diff < arc_exit:
				_walk_arc_mode = "walk"
		elif _walk_arc_mode == "walk_right":
			if yaw_diff >= arc_enter:
				_walk_arc_mode = "walk_left"
			elif yaw_diff > -arc_exit:
				_walk_arc_mode = "walk"
	else:
		_walk_arc_mode = "walk"

	# 7. Coordinate idle -> walk blend window before applying ground translation (eliminates blend-in foot sliding!)
	if not ("Walk" in current_anim) and _walk_blend_timer <= 0.0:
		_play_anim(_walk_arc_mode, 1.0, 0.05)
		_walk_blend_timer = 0.05
	if _walk_blend_timer > 0.0:
		_walk_blend_timer = maxf(0.0, _walk_blend_timer - delta)
		_g30_move_speed = 0.0
		velocity.x = 0.0; velocity.z = 0.0
		_apply_gravity_and_slide(delta)
		_advance_manual_anim(delta)
		return

	# Target ground speed with smooth start ramp & arrival deceleration (no skating floor!)
	var target_spd := walk_spd * speed_mult
	var goal_dist := Vector2(nav_agent.target_position.x - global_position.x, nav_agent.target_position.z - global_position.z).length()
	if not _avoid_detour_active and goal_dist < decel_d:
		target_spd *= lerpf(0.35, 1.0, clampf(goal_dist / decel_d, 0.0, 1.0))
	if _walk_arc_mode != "walk":
		target_spd = minf(target_spd, arc_cycle_speed * 0.85)
	_g30_move_speed = move_toward(_g30_move_speed, target_spd, delta * ramp_a)

	# Couple yaw step to curvature (arc walk uses RM radius; straight walk applies only gentle trim)
	var max_yaw_step := (arc_turn_rate * (_g30_move_speed / maxf(arc_cycle_speed, 0.1)) if _walk_arc_mode != "walk" else 1.25) * delta
	var step_angle := clampf(yaw_diff, -max_yaw_step, max_yaw_step)
	var move_fwd := -Basis(Vector3.UP, rotation.y + step_angle * 0.5).z
	velocity.x = move_fwd.x * _g30_move_speed
	velocity.z = move_fwd.z * _g30_move_speed

	var prev := global_position
	_apply_gravity_and_slide(delta)
	if _is_hazard_pos(global_position):
		global_position = prev
		velocity = Vector3.ZERO
		_g30_move_speed = 0.0
		stats["blockedPathReplans"] += 1
		_enter_state("idle", 3.0)
		return

	# 8. Post-slide wall collision & lateral-slide rejection (ZERO sideways skating against furniture!)
	var wall_hit := false
	for ci in range(get_slide_collision_count()):
		var col := get_slide_collision(ci)
		if col != null and absf(col.get_normal().y) < 0.55:
			wall_hit = true
			break
	var disp := global_position - prev
	var horiz_disp := Vector3(disp.x, 0.0, disp.z)
	var forward_disp := horiz_disp.dot(move_fwd)
	var lateral_disp := (horiz_disp - move_fwd * forward_disp).length()
	if wall_hit and (lateral_disp > 0.0022 or forward_disp < _g30_move_speed * delta * 0.35):
		# Reject sideways wall-push drift and actively steer/turn/replan instead!
		global_position.x = prev.x
		global_position.z = prev.z
		velocity.x = 0.0; velocity.z = 0.0
		_g30_move_speed = 0.0
		stats["lateralSlideRejects"] = int(stats.get("lateralSlideRejects", 0)) + 1
		_avoid_block_timer += delta
		_play_anim("idle", 1.0, 0.14)
		_advance_manual_anim(delta)
		if _avoid_block_timer >= 0.08:
			_try_mature_avoidance(dir, false)
		return

	_avoid_block_timer = maxf(0.0, _avoid_block_timer - delta * 2.0)

	# 9. Exact 1:1 manual animation lockstep advance (ZERO tick lag, ZERO min_walk_rate floor clamp!)
	if forward_disp > 0.00005:
		var applied_frac := clampf(forward_disp / maxf(_g30_move_speed * delta, 0.00005), 0.0, 1.0)
		var actual_yaw_step := step_angle * applied_frac
		rotation.y = wrapf(rotation.y + actual_yaw_step, -PI, PI)
		_play_anim(_walk_arc_mode, 1.0, 0.06)
		var anim_dt := 0.0
		if _walk_arc_mode != "walk":
			anim_dt = maxf(forward_disp / arc_cycle_speed, absf(actual_yaw_step) / maxf(arc_turn_rate, 0.1))
		else:
			anim_dt = forward_disp / cycle_speed
		_advance_manual_anim(anim_dt)
	elif _g30_move_speed > 0.05:
		_g30_move_speed = 0.0
		_play_anim("idle", 1.0, 0.14)
		_advance_manual_anim(delta)
	else:
		_play_anim("idle", 1.0, 0.14)
		_advance_manual_anim(delta)

	var moved := horiz_disp.length()
	stats["distanceWalkedM"] = snapped(float(stats["distanceWalkedM"]) + moved, 0.001)

	if global_position.distance_to(_last_progress_pos) > 0.12:
		_last_progress_pos = global_position
		stuck_timer = 0.0
	else:
		stuck_timer += delta
		if stuck_timer > 2.2:
			stats["stuckRecoveries"] += 1
			_avoid_detour_active = false
			roam_cooldown = 3.0
			_enter_state("sit", rng.randf_range(4.0, 7.0))

func _tick_locomotion(delta: float) -> void:
	if _mature_body_active:
		_tick_mature_locomotion(delta)
		return
	var loc_cfg: Dictionary = archetype.get("locomotion", {})
	var mb_loc: Dictionary = archetype.get("matureBody", {}).get("locomotion", {}) if _mature_body_active else {}
	var walk_spd = float(mb_loc.get("approachSpeedMps", loc_cfg.get("approachSpeedMps", 0.44)) if state == "approach" else mb_loc.get("walkSpeedMps", loc_cfg.get("walkSpeedMps", 0.36)))
	var turn_spd = float(loc_cfg.get("turnSpeedRadPerSec", 2.4))
	var cycle_speed := float(mb_loc.get("walkCycleSpeedMps", loc_cfg.get("walkCycleSpeedMps", 0.223)))
	var turn_cycle_rad_s := float(mb_loc.get("turnCycleRadPerSec", 1.65))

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
		var arrived_tags: Array = []
		if not target_anchor.is_empty():
			last_anchor_id = str(target_anchor.get("id", ""))
			arrived_tags = target_anchor.get("tags", [])
			stats["visitedAnchors"][last_anchor_id] = int(stats["visitedAnchors"].get(last_anchor_id, 0)) + 1
		roam_cooldown = float(archetype.get("behavior", {}).get("roamCooldownSec", 6.0))
		# Contextual living actions matched to cottage props (bowl / scratching post / cozy bed)
		if _mature_body_active and ("bowl" in arrived_tags) and _eat_drink_cooldown <= 0.0 and not _resolve_anim_name("eat_start").is_empty():
			rotation.y = float(target_anchor.get("yaw", rotation.y))
			_enter_state("idle", 14.0)
			_living_action = "eat_start"
			_eat_drink_cooldown = float(archetype.get("behavior", {}).get("eatDrinkCooldownSec", 55.0))
			stats["eatDrinksPlayed"] = int(stats.get("eatDrinksPlayed", 0)) + 1
			_play_anim("eat_start", 1.0, 0.20, false, true)
			return
		if _mature_body_active and ("scratch_post" in arrived_tags) and _scratch_cooldown <= 0.0 and not _resolve_anim_name("scratch_vert").is_empty():
			rotation.y = float(target_anchor.get("yaw", rotation.y))
			_enter_state("idle", 8.0)
			_living_action = "scratch"
			_scratch_cooldown = float(archetype.get("behavior", {}).get("scratchCooldownSec", 65.0))
			stats["scratchesPlayed"] = int(stats.get("scratchesPlayed", 0)) + 1
			_play_anim("scratch_vert", 1.0, 0.20, false, true)
			return
		if _mature_body_active and ("bed" in arrived_tags):
			rotation.y = float(target_anchor.get("yaw", rotation.y))
			_enter_state("sleep" if rng.randf() < 0.65 else "rest")
			return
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
			var turn_180_thresh := float(mb_loc.get("turn180ThresholdRad", 2.35))
			var use_180 := _mature_body_active and absf(yaw_diff) >= turn_180_thresh
			var turn_clip := ("turn_180_left" if use_180 else "turn_left") if yaw_diff > 0.0 else ("turn_180_right" if use_180 else "turn_right")
			var turn_rate := clampf(absf(rot_step) / maxf(delta * turn_cycle_rad_s, 0.001), 0.35 if _mature_body_active else 0.72, 1.35)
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
		var min_walk_rate := 0.22 if _mature_body_active else 0.0
		var max_walk_rate := 1.65 if _mature_body_active else 2.25
		_play_anim("walk", clampf(forward_speed / cycle_speed, min_walk_rate, max_walk_rate), 0.16)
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
	if core_life_enabled and _start_core_feeding():
		return
	if _try_home_item_visit():
		return
	if roam_cooldown <= 0.0 and roll < 0.58:
		var weather = world_loader_ref.lighting.current_weather if (world_loader_ref != null and world_loader_ref.lighting != null) else "day"
		var pref = ""
		if not core_life_enabled and _mature_body_active and _eat_drink_cooldown <= 0.0 and rng.randf() < 0.22:
			pref = "bowl"
		elif _mature_body_active and _scratch_cooldown <= 0.0 and rng.randf() < 0.18:
			pref = "scratch_post"
		elif _mature_body_active and rng.randf() < 0.22:
			pref = "bed"
		elif weather != "day" and rng.randf() < 0.45:
			pref = "hearth"
		elif weather == "day" and rng.randf() < 0.35:
			pref = "sunspot"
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
	var data := {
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
	if core_life_enabled:
		data["bowlPortions"] = bowl_portions.duplicate()
	return data

func deserialize(d: Dictionary) -> bool:
	if d.is_empty():
		return false
	if str(d.get("worldScope", "")) != world_scope:
		return false
	if core_life_enabled:
		var saved: Variant = d.get("bowlPortions", {})
		for kind in bowl_portions:
			var portion: Variant = saved.get(kind) if saved is Dictionary else null
			_set_bowl_portion(kind, portion is bool and portion)
		_end_core_company()
		_company_cooldown = 8.0
		_feeding_kind = ""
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
	_reset_motion_helpers()
	_transition_queue.clear()
	_transition_origin_state = ""
	_posture_pet_playing = false
	_groom_playing = false
	_living_action = ""
	_living_loop_timer = 0.0
	_living_loop_duration = 0.0
	_pending_post_wake_stretch = false
	_lie_style = "side"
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
		"matureBodyActive": _mature_body_active,
		"bellyLyingAvailable": _belly_lying_available,
		"lieStyle": _lie_style,
		"missingRequiredClips": _missing_required_clips.duplicate(),
		"resolvedClipCount": _resolved_anim_cache.size(),
		"transitionQueue": _transition_queue.duplicate(),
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
