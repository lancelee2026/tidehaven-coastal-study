extends SceneTree

# TE-G30 Track A Original Control-Contract Fixture Test (Headless).
# Strictly verifies CatCompanion mature-body adapter contract, clip validation,
# multi-stage transition queues, mid-transition interrupts, posture-aware petting,
# zero save-schema drift, and safe fallback / G29-OFF isolation.
# IMPORTANT: CONTROL_CONTRACT_FIXTURE_ONLY — uses programmatic dummy Animation clips
# with ZERO third-party models; does NOT prove real cat visuals, eyelids, or true sleep.

const CatScript = preload("res://scripts/cat_companion.gd")
const G30_ARCHETYPE_PATH := "res://assets/data/cat_archetype_g30.json"
const LEGACY_ARCHETYPE_PATH := "res://assets/data/cat_archetype.json"

var _report := {
	"testType": "CONTROL_CONTRACT_FIXTURE_ONLY",
	"provesTrueSleepVisualOrEyelids": false,
	"checks": {},
	"details": {},
	"pass": false,
}

func _build_fixture_scene(clip_names: Array[String], clip_len: float = 0.25) -> Node3D:
	var root := Node3D.new()
	root.name = "OriginalTrackAFixtureCat"
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "DummyBody"
	mesh_inst.mesh = BoxMesh.new()
	root.add_child(mesh_inst)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	var lib := AnimationLibrary.new()
	for cname in clip_names:
		var anim := Animation.new()
		anim.length = clip_len
		var t_idx := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(t_idx, NodePath("DummyBody"))
		anim.position_track_insert_key(t_idx, 0.0, Vector3.ZERO)
		anim.position_track_insert_key(t_idx, clip_len, Vector3.ZERO)
		lib.add_animation(cname, anim)
	ap.add_animation_library("", lib)
	root.add_child(ap)
	return root

func _spawn_test_cat(host: Node3D, g30_on: bool, archetype_path: String, fixture: Node3D = null) -> CatCompanion:
	var cat: CatCompanion = CatScript.new()
	cat.g30_enabled = g30_on
	cat.test_mature_body_scene_override = fixture
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.14
	cap.height = 0.28
	col.shape = cap
	col.position = Vector3(0.0, 0.14, 0.0)
	cat.add_child(col)
	host.add_child(cat)
	var anchors := [
		{"id": "living_rug_center", "pos": [0.0, 0.0, 0.0], "yaw": 0.0, "tags": ["spawn", "indoor"]}
	]
	cat.configure("cottage", anchors, [], null, null, archetype_path)
	return cat

func _step_cat(cat: CatCompanion, sec: float, dt: float = 0.05) -> Array[String]:
	var seen: Array[String] = []
	var steps := int(ceil(sec / dt))
	for _i in range(steps):
		if cat.anim_player != null and cat.anim_player.is_playing():
			cat.anim_player.advance(dt)
		cat._physics_process(dt)
		var cur := str(cat.current_anim)
		if not cur.is_empty() and (seen.is_empty() or seen[-1] != cur):
			seen.append(cur)
	return seen

func _initialize() -> void:
	var host := Node3D.new()
	host.name = "TrackATestHost"
	# Add flat floor collider so _has_lying_space() passes honestly via real physics raycast!
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var floor_col := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(12.0, 0.2, 12.0)
	floor_col.shape = floor_box
	floor_col.position = Vector3(0.0, -0.1, 0.0)
	floor_body.add_child(floor_col)
	host.add_child(floor_body)
	root.add_child(host)

	# Defer 2 physics frames so StaticBody3D is active in direct_space_state
	await physics_frame
	await physics_frame

	# 1. Missing mature GLB -> safe fallback to verified tabby
	var cat_missing := _spawn_test_cat(host, true, G30_ARCHETYPE_PATH, null)
	var dbg1: Dictionary = cat_missing.get_debug_dict()
	cat_missing._enter_state("sleep", 8.0)
	var chk1: bool = (
		dbg1.get("g30SleepAssetStatus") == "MISSING_FALLBACK_SAFE_SIT"
		and not bool(dbg1.get("matureBodyActive", true))
		and not bool(dbg1.get("lyingAvailable", true))
		and cat_missing.state == "sit"
	)
	_report["checks"]["1_missingAssetSafeFallback"] = chk1
	_report["details"]["1_missing"] = {"status": dbg1.get("g30SleepAssetStatus"), "stateAfterSleepReq": cat_missing.state}
	cat_missing.queue_free()

	# 2. Incomplete clips fixture -> strict rejection & safe fallback
	var incomplete_clips: Array[String] = ["CatSimple_Idle_1", "CatSimple_Walk_F_IP", "CatSimple_Sit_loop_1"]
	var fix_bad := _build_fixture_scene(incomplete_clips)
	var cat_bad := _spawn_test_cat(host, true, G30_ARCHETYPE_PATH, fix_bad)
	var dbg2: Dictionary = cat_bad.get_debug_dict()
	var missing_arr: Array = dbg2.get("missingRequiredClips", [])
	var chk2: bool = (
		dbg2.get("g30SleepAssetStatus") == "INCOMPLETE_CLIPS_FALLBACK_SAFE_SIT"
		and not bool(dbg2.get("matureBodyActive", true))
		and not bool(dbg2.get("lyingAvailable", true))
		and ("lie_side_sleep" in missing_arr)
	)
	_report["checks"]["2_incompleteClipRejectionFallback"] = chk2
	_report["details"]["2_incomplete"] = {"status": dbg2.get("g30SleepAssetStatus"), "missingRequiredClips": missing_arr}
	fix_bad.queue_free()
	cat_bad.queue_free()

	# 3. Full original fixture -> validation & multi-stage posture/sleep chains
	var full_clips: Array[String] = [
		"CatSimple_Idle_1", "CatSimple_Idle_2",
		"CatSimple_Walk_F_IP", "CatSimple_Trot_F_IP",
		"CatSimple_Turn_L_IP", "CatSimple_Turn_R_IP", "CatSimple_Turn180_L_IP", "CatSimple_Turn180_R_IP",
		"CatSimple_Sit_start", "CatSimple_Sit_loop_1", "CatSimple_Sit_end",
		"CatSimple_Lie_side_start", "CatSimple_Lie_side_loop_1",
		"CatSimple_Lie_side_sleep_start", "CatSimple_Lie_side_sleep",
		"CatSimple_Lie_side_sleep_end", "CatSimple_Lie_side_end",
		"CatSimple_Lie_belly_start", "CatSimple_Lie_belly_loop_1",
		"CatSimple_Lie_belly_sleep_start", "CatSimple_Lie_belly_sleep",
		"CatSimple_Lie_belly_sleep_end", "CatSimple_Lie_belly_end",
		"CatSimple_Trans_Sit_LieSide", "CatSimple_Trans_LieSide_Sit",
		"CatSimple_Trans_Sit_LieBelly", "CatSimple_Trans_LieBelly_Sit",
		"CatSimple_Caress_idle", "CatSimple_Caress_sit", "CatSimple_Caress_lie",
	]
	var fix_full := _build_fixture_scene(full_clips, 0.20)
	var cat_full := _spawn_test_cat(host, true, G30_ARCHETYPE_PATH, fix_full)
	var dbg3: Dictionary = cat_full.get_debug_dict()

	# idle -> sit
	cat_full._enter_state("sit", 10.0)
	var seq_sit := _step_cat(cat_full, 0.70)
	var state_sit := cat_full.state

	# sit -> rest
	cat_full._enter_state("rest", 10.0)
	var seq_rest := _step_cat(cat_full, 0.70)
	var state_rest := cat_full.state

	# rest -> sleep
	cat_full._enter_state("sleep", 10.0)
	var seq_sleep := _step_cat(cat_full, 0.70)
	var state_sleep := cat_full.state

	# sleep -> idle (2-stage rise: sleep_end -> lie_end -> idle)
	cat_full._enter_state("idle", 10.0)
	var seq_rise := _step_cat(cat_full, 1.20)
	var state_idle := cat_full.state

	# Direct idle -> sleep (2-stage lower: lie_start -> sleep_start -> sleep)
	cat_full._enter_state("sleep", 10.0)
	var seq_direct_sleep := _step_cat(cat_full, 1.20)
	var state_direct_sleep := cat_full.state

	var chk3: bool = (
		dbg3.get("g30SleepAssetStatus") == "MATURE_BODY_FIXTURE_LOADED"
		and bool(dbg3.get("matureBodyActive", false))
		and bool(dbg3.get("lyingAvailable", false))
		and bool(dbg3.get("bellyLyingAvailable", false))
		and state_sit == "sit" and ("CatSimple_Sit_start" in seq_sit)
		and state_rest == "rest" and (seq_rest.any(func(s): return "Trans_Sit_Lie" in s))
		and state_sleep == "sleep" and (seq_sleep.any(func(s): return "_sleep_start" in s))
		and state_idle == "idle" and (seq_rise.any(func(s): return "_sleep_end" in s)) and (seq_rise.any(func(s): return "_end" in s and not ("_sleep_end" in s)))
		and state_direct_sleep == "sleep" and (seq_direct_sleep.any(func(s): return "_start" in s and not ("_sleep_start" in s))) and (seq_direct_sleep.any(func(s): return "_sleep_start" in s))
	)
	_report["checks"]["3_fullFixtureChains"] = chk3
	_report["details"]["3_chains"] = {
		"sit": seq_sit, "rest": seq_rest, "sleep": seq_sleep,
		"riseToIdle": seq_rise, "directIdleToSleep": seq_direct_sleep,
	}

	# 4. Mid-transition interrupt safety (interrupt lie_down -> idle, verify clean rise to idle)
	cat_full.force_state("idle", 10.0)
	cat_full._enter_state("sleep", 10.0)
	_step_cat(cat_full, 0.10)
	var mid_state := cat_full.state
	cat_full._enter_state("idle", 10.0) # interrupt while lowering!
	var seq_interrupt := _step_cat(cat_full, 1.50)
	var chk4: bool = (mid_state == "lie_down" and cat_full.state == "idle")
	_report["checks"]["4_midTransitionInterruptSafety"] = chk4
	_report["details"]["4_interrupt"] = {"midState": mid_state, "finalState": cat_full.state, "anims": seq_interrupt}

	# 5. Posture-aware Caress petting (idle / sit / rest / sleep)
	var eye := Vector3(0.0, 1.0, 1.2)
	var look_dir := (cat_full.pet_focus() - eye).normalized()
	cat_full.force_state("idle", 10.0)
	cat_full.pet_cooldown = 0.0
	var p_idle := cat_full.try_pet(eye, look_dir, false)
	var a_idle := cat_full.current_anim

	cat_full.force_state("sit", 10.0)
	cat_full.pet_cooldown = 0.0
	var p_sit := cat_full.try_pet(eye, look_dir, false)
	var a_sit := cat_full.current_anim
	_step_cat(cat_full, 0.40)
	var a_sit_resume := cat_full.current_anim

	cat_full.force_state("rest", 10.0)
	cat_full.pet_cooldown = 0.0
	var p_rest := cat_full.try_pet(eye, look_dir, false)
	var a_rest := cat_full.current_anim
	_step_cat(cat_full, 0.40)
	var a_rest_resume := cat_full.current_anim

	cat_full.force_state("sleep", 10.0)
	cat_full.pet_cooldown = 0.0
	var p_sleep := cat_full.try_pet(eye, look_dir, false)

	var chk5: bool = (
		bool(p_idle.get("accepted")) and a_idle == "CatSimple_Caress_idle"
		and bool(p_sit.get("accepted")) and cat_full.state == "sit" and a_sit == "CatSimple_Caress_sit" and a_sit_resume == "CatSimple_Sit_loop_1"
		and bool(p_rest.get("accepted")) and p_rest.get("reason") == "OK_REST_CARESS" and a_rest == "CatSimple_Caress_lie" and ("_loop_" in a_rest_resume)
		and bool(p_sleep.get("accepted")) and p_sleep.get("reason") == "OK_SLEEP_PURR" and cat_full.state == "sleep"
	)
	_report["checks"]["5_postureAwareCaressPetting"] = chk5
	_report["details"]["5_petting"] = {
		"idleAnim": a_idle, "sitAnim": a_sit, "sitResume": a_sit_resume,
		"restReason": p_rest.get("reason"), "restAnim": a_rest, "restResume": a_rest_resume,
		"sleepReason": p_sleep.get("reason"),
	}

	# 6. Zero save-schema drift + backward-compat restore into fallback & G29-OFF
	var saved: Dictionary = cat_full.serialize()
	var keys_sorted := saved.keys()
	keys_sorted.sort()
	var expected_keys := ["archetypeId", "catId", "lastAnchorId", "petAcceptedCount", "pos", "sideLying", "state", "worldScope", "yaw"]
	var cat_fb_restore := _spawn_test_cat(host, true, G30_ARCHETYPE_PATH, null)
	var ok_fb := cat_fb_restore.deserialize(saved)
	var cat_g29 := _spawn_test_cat(host, false, LEGACY_ARCHETYPE_PATH, null)
	var ok_g29 := cat_g29.deserialize(saved)
	var dbg_g29: Dictionary = cat_g29.get_debug_dict()
	var chk6: bool = (
		keys_sorted == expected_keys
		and saved.get("state") == "sleep" and bool(saved.get("sideLying"))
		and ok_fb and cat_fb_restore.state == "sit" and int(cat_fb_restore.stats["petAccepted"]) == int(saved["petAcceptedCount"])
		and ok_g29 and cat_g29.state == "sit" and int(cat_g29.stats["petAccepted"]) == int(saved["petAcceptedCount"])
	)
	_report["checks"]["6_saveSchemaAndBackwardCompat"] = chk6
	_report["details"]["6_save"] = {"keys": keys_sorted, "fbRestoredState": cat_fb_restore.state, "g29RestoredState": cat_g29.state}

	# 7. G29 OFF isolation
	var chk7: bool = (
		not bool(dbg_g29.get("g30Enabled", true))
		and dbg_g29.get("g30SleepAssetStatus") == "DISABLED"
		and not bool(dbg_g29.get("matureBodyActive", true))
		and str(dbg_g29.get("chirpStreamPath", "")) == "res://assets/audio/cat_chirp.wav"
	)
	_report["checks"]["7_g29OffIsolation"] = chk7
	_report["details"]["7_g29Off"] = {"status": dbg_g29.get("g30SleepAssetStatus"), "chirp": dbg_g29.get("chirpStreamPath")}

	var all_pass := true
	for k in _report["checks"].keys():
		if not bool(_report["checks"][k]):
			all_pass = false
	_report["pass"] = all_pass

	var out_path := ProjectSettings.globalize_path("res://../handoff/g30_dev_evidence/g30_track_a_adapter_contract.json")
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_report, "\t"))
		f.close()
	print("TRACK_A_CONTRACT_RESULT=" + JSON.stringify(_report["checks"]) + " PASS=" + str(all_pass))
	quit(0 if all_pass else 1)
