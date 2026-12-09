extends "../g22/route.gd"
## Focused physics-tick paw-slip A/B audit & CatBed post-wake stretch verification on locked 820bff12.
## Uses exact physics_delta (1/60s), zero video recording during measurement, and real Skeleton3D paw poses.

var cat: CatCompanion = null
var skel: Skeleton3D = null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 22:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await process_frame
	skel = _find_skeleton(cat) if cat != null else null
	await _run_audit()


func _measure_paw_slip(label: String) -> Dictionary:
	var paw_names: Array[String] = ["claw_f.L", "claw_f.R", "claw_b.L", "claw_b.R"]
	var paw_ids: Array[int] = []
	for pn in paw_names:
		paw_ids.append(skel.find_bone(pn))

	cat.global_position = Vector3(-6.80, 2.68, -2.25)
	cat.rotation.y = -PI * 0.5
	cat.force_state("idle", 8.0)
	await physics_frame
	await physics_frame
	cat.command_walk_to_pos(Vector3(-3.60, 2.68, -2.25), "roam")

	var prev_pos: Array[Vector3] = []
	var prev_cat_pos := cat.global_position
	var slip_samples: Array[float] = []
	var body_speeds: Array[float] = []
	var floor_y := 2.68
	var dt := 1.0 / float(Engine.physics_ticks_per_second)

	for step_i in range(240): # 4.0s physics
		await physics_frame
		var cat_spd := Vector2(cat.global_position.x - prev_cat_pos.x, cat.global_position.z - prev_cat_pos.z).length() / dt
		prev_cat_pos = cat.global_position

		var cur_pos: Array[Vector3] = []
		for bid in paw_ids:
			cur_pos.append(skel.global_transform * skel.get_bone_global_pose(bid).origin)

		if prev_pos.size() == cur_pos.size() and cat.state == "roam" and cat_spd > 0.25 and "Walk" in str(cat.current_anim):
			body_speeds.append(cat_spd)
			for pi in range(cur_pos.size()):
				var p0 := prev_pos[pi]
				var p1 := cur_pos[pi]
				if p0.y <= floor_y + 0.032 and p1.y <= floor_y + 0.032:
					var h_slip := Vector2(p1.x - p0.x, p1.z - p0.z).length() / dt
					slip_samples.append(h_slip)
		prev_pos = cur_pos
		if cat.state != "roam" and step_i > 30:
			break

	slip_samples.sort()
	var mean_slip := 0.0
	for v in slip_samples:
		mean_slip += v
	if not slip_samples.is_empty():
		mean_slip /= float(slip_samples.size())
	var p50_slip := slip_samples[slip_samples.size() / 2] if not slip_samples.is_empty() else 0.0
	var p95_slip := slip_samples[int(clampf(float(slip_samples.size() - 1) * 0.95, 0.0, float(max(0, slip_samples.size() - 1))))] if not slip_samples.is_empty() else 0.0
	var mean_body := 0.0
	for v in body_speeds:
		mean_body += v
	if not body_speeds.is_empty():
		mean_body /= float(body_speeds.size())

	return {
		"label": label,
		"stanceSamples": slip_samples.size(),
		"meanBodySpeedMps": snapped(mean_body, 0.001),
		"meanStancePawSlipMps": snapped(mean_slip, 0.001),
		"p50StancePawSlipMps": snapped(p50_slip, 0.001),
		"p95StancePawSlipMps": snapped(p95_slip, 0.001),
		"slipToBodyRatio": snapped(mean_slip / maxf(mean_body, 0.001), 0.001),
		"estDriftCmPerStep": snapped(mean_slip * 44.0, 0.1),
	}


func _run_audit() -> void:
	# 1. BEFORE: old 0.36 cycle speed + IDLE process callback
	var mb_loc: Dictionary = cat.archetype["matureBody"]["locomotion"]
	var saved_w = mb_loc["walkSpeedMps"]
	var saved_c = mb_loc["walkCycleSpeedMps"]
	var saved_t = mb_loc["turnCycleRadPerSec"]
	mb_loc["walkSpeedMps"] = 0.36
	mb_loc["walkCycleSpeedMps"] = 0.36
	mb_loc["turnCycleRadPerSec"] = 1.65
	cat.anim_player.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var before := await _measure_paw_slip("BEFORE_0.36_idle_cb")

	# 2. AFTER: locked 820bff12 production (0.44 walk / 0.52 RM-calibrated cycle / 3.81 turn / PHYSICS callback)
	mb_loc["walkSpeedMps"] = saved_w
	mb_loc["walkCycleSpeedMps"] = saved_c
	mb_loc["turnCycleRadPerSec"] = saved_t
	cat.anim_player.callback_mode_process = AnimationPlayer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	var after := await _measure_paw_slip("AFTER_0.52_physics_cb")

	# 3. CatBed clear sleep -> post-wake stretch verification
	cat.global_position = Vector3(-5.85, 2.68, -3.15)
	cat.rotation.y = -0.65
	cat.force_state("sleep", 15.0)
	await physics_frame
	await physics_frame
	var bed_sleep_state := cat.state
	cat.archetype["behavior"]["postWakeStretchProb"] = 1.0
	cat._enter_state("idle", 12.0)
	var wake_anims: Array[String] = []
	for _i in range(240): # 4.0s
		await physics_frame
		var an := str(cat.current_anim)
		if not an.is_empty() and (wake_anims.is_empty() or wake_anims[-1] != an):
			wake_anims.append(an)
		if "Idle_4" in wake_anims and cat.state == "idle":
			break

	var slip_ratio_before := float(before["slipToBodyRatio"])
	var slip_ratio_after := float(after["slipToBodyRatio"])
	var slip_improved := float(after["meanStancePawSlipMps"]) < float(before["meanStancePawSlipMps"]) * 0.75
	var bed_sleep_and_stretch := bed_sleep_state == "sleep" and int(cat.stats.get("stretchesPlayed", 0)) >= 1 and ("CatSimple_Idle_4" in wake_anims)
	var ok := slip_improved and bed_sleep_and_stretch

	_write_json("g30_polish_gait_audit.json", {
		"pass": ok,
		"gaitBefore": before,
		"gaitAfter": after,
		"meanSlipReductionPct": snapped((1.0 - float(after["meanStancePawSlipMps"]) / maxf(float(before["meanStancePawSlipMps"]), 0.001)) * 100.0, 0.1),
		"slipRatioBefore": slip_ratio_before,
		"slipRatioAfter": slip_ratio_after,
		"bedSleepState": bed_sleep_state,
		"wakeAnims": wake_anims,
		"stretchesPlayed": int(cat.stats.get("stretchesPlayed", 0)),
		"bedSleepAndPostWakeStretchPass": bed_sleep_and_stretch,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)
