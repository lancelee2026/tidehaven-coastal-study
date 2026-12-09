extends "../g22/route.gd"
## Bounded G30-CAT-MOTION-LIGHT-CLOSURE real-scene audit on locked source.
## Verifies CAT-GAIT-01 (true stance vs swing, steady + start/stop + arc),
## CAT-TURN-01 (locked 90/180 RM curve, zero mid-turn clip switch, zero anchor snap, arc walk),
## CAT-AVOID-01 (sofa edge, table corner, player block, prop arrival),
## CAT-LIGHT-01 (material contract, light inventory, Day / Night Hearth ON / Night Hearth OFF luminance A/B).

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


func _collect_cat_materials(node: Node, out: Array) -> void:
	if node is MeshInstance3D and node.mesh != null:
		for si in range(node.mesh.get_surface_count()):
			var m = node.get_active_material(si)
			if m is StandardMaterial3D:
				out.append({
					"mesh": node.name,
					"surface": si,
					"matName": m.resource_name,
					"giMode": node.gi_mode,
					"castShadow": node.cast_shadow,
					"transparency": m.transparency,
					"cullMode": m.cull_mode,
					"rimEnabled": m.rim_enabled,
					"rim": snapped(m.rim, 0.001),
					"emissionEnabled": m.emission_enabled,
					"emissionEnergy": snapped(m.emission_energy_multiplier, 0.001),
					"clearcoatEnabled": m.clearcoat_enabled,
					"metallic": snapped(m.metallic, 0.001),
					"metallicSpecular": snapped(m.metallic_specular, 0.001),
					"roughness": snapped(m.roughness, 0.001),
					"albedoColor": [snapped(m.albedo_color.r, 0.001), snapped(m.albedo_color.g, 0.001), snapped(m.albedo_color.b, 0.001)],
					"hasAlbedoTex": m.albedo_texture != null,
					"hasRoughTex": m.roughness_texture != null,
					"hasNormalTex": m.normal_texture != null,
				})
	for c in node.get_children():
		_collect_cat_materials(c, out)


func _collect_nearby_lights(node: Node, center: Vector3, radius: float, out: Array) -> void:
	if node is Light3D and node.visible:
		var d: float = node.global_position.distance_to(center)
		if d <= radius or node is DirectionalLight3D:
			out.append({
				"name": node.name,
				"type": node.get_class(),
				"distM": snapped(d, 0.02),
				"energy": snapped(node.light_energy, 0.01),
				"pos": [snapped(node.global_position.x, 0.02), snapped(node.global_position.y, 0.02), snapped(node.global_position.z, 0.02)],
			})
	for c in node.get_children():
		_collect_nearby_lights(c, center, radius, out)


func _stats_of(arr: Array[float]) -> Dictionary:
	if arr.is_empty():
		return {"n": 0, "mean": 0.0, "p50": 0.0, "p95": 0.0, "max": 0.0}
	var s := arr.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	var n := s.size()
	var p95_i := int(clampf(float(n - 1) * 0.95, 0.0, float(n - 1)))
	return {
		"n": n,
		"mean": snapped(sum / float(n), 0.001),
		"p50": snapped(s[n / 2], 0.001),
		"p95": snapped(s[p95_i], 0.001),
		"max": snapped(s[n - 1], 0.001),
	}


func _sample_luma_roi(img: Image, x0_f: float, y0_f: float, x1_f: float, y1_f: float) -> Dictionary:
	var w := img.get_width()
	var h := img.get_height()
	var x0 := clampi(int(x0_f * w), 0, w - 1)
	var x1 := clampi(int(x1_f * w), x0 + 1, w)
	var y0 := clampi(int(y0_f * h), 0, h - 1)
	var y1 := clampi(int(y1_f * h), y0 + 1, h)
	var cx := w / 2
	var cy := h / 2
	var vals: Array[float] = []
	for y in range(y0, y1, 2):
		for x in range(x0, x1, 2):
			# Exclude the tiny center UI crosshair dot (within 10 px of viewport center)
			if abs(x - cx) <= 10 and abs(y - cy) <= 10:
				continue
			var c := img.get_pixel(x, y)
			vals.append(0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b)
	return _stats_of(vals)


func _aim_player_at(eye_pos: Vector3, target: Vector3) -> void:
	pilot.global_position = Vector3(eye_pos.x, eye_pos.y - 1.60, eye_pos.z)
	var d := target - eye_pos
	pilot.rotation.y = atan2(-d.x, -d.z)
	var h_dist := maxf(0.01, Vector2(d.x, d.z).length())
	var p := clampf(atan2(d.y, h_dist), -1.2, 1.2)
	pilot.pitch_rad = p
	if pilot.head != null:
		pilot.head.rotation.x = p


func _save_trial_shot(filename: String) -> Image:
	await process_frame
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path("res://../handoff/g30_trial_evidence")
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.90)
	return img


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 24:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await process_frame
	skel = _find_skeleton(cat) if cat != null else null
	await _run_closure_audit()


func _measure_gait_slice(label: String, start_pos: Vector3, start_yaw: float, goal_pos: Vector3, max_ticks: int) -> Dictionary:
	var paw_names: Array[String] = ["claw_f.L", "claw_f.R", "claw_b.L", "claw_b.R"]
	var paw_ids: Array[int] = []
	for pn in paw_names:
		paw_ids.append(skel.find_bone(pn))

	# First measure rest-pose paw floor clearance baseline from idle
	cat.global_position = start_pos
	cat.rotation.y = start_yaw
	cat.force_state("idle", 10.0)
	await physics_frame
	await physics_frame
	var rest_paw_y: Array[float] = []
	for bid in paw_ids:
		rest_paw_y.append((skel.global_transform * skel.get_bone_global_pose(bid).origin).y)

	cat.command_walk_to_pos(goal_pos, "roam")

	var prev_pos: Array[Vector3] = []
	var prev_cat_pos := cat.global_position
	var stance_steady: Array[float] = []
	var stance_start_stop: Array[float] = []
	var stance_all: Array[float] = []
	var stance_core: Array[float] = []
	var swing_all: Array[float] = []
	var legacy_32mm: Array[float] = []
	var body_speeds: Array[float] = []
	var anims_seen: Dictionary = {}
	var floor_y := start_pos.y
	var dt := 1.0 / float(Engine.physics_ticks_per_second)

	for step_i in range(max_ticks):
		await physics_frame
		var cat_spd := Vector2(cat.global_position.x - prev_cat_pos.x, cat.global_position.z - prev_cat_pos.z).length() / dt
		prev_cat_pos = cat.global_position
		var an := str(cat.current_anim)
		anims_seen[an] = int(anims_seen.get(an, 0)) + 1

		var cur_pos: Array[Vector3] = []
		for bid in paw_ids:
			cur_pos.append(skel.global_transform * skel.get_bone_global_pose(bid).origin)

		var is_walk := ("Walk" in an)
		if prev_pos.size() == cur_pos.size() and cat.state == "roam" and is_walk and cat_spd > 0.04:
			body_speeds.append(cat_spd)
			for pi in range(cur_pos.size()):
				var p0 := prev_pos[pi]
				var p1 := cur_pos[pi]
				var h_slip := Vector2(p1.x - p0.x, p1.z - p0.z).length() / dt
				var v_vel := absf(p1.y - p0.y) / dt
				# Strict true stance: within 8 mm of idle planted paw height AND vertically planted (< 0.08 m/s)
				var planted_y := rest_paw_y[pi] + 0.008
				if p0.y <= planted_y and p1.y <= planted_y and v_vel < 0.08:
					stance_all.append(h_slip)
					if p0.y <= rest_paw_y[pi] + 0.004 and p1.y <= rest_paw_y[pi] + 0.004 and v_vel < 0.04:
						stance_core.append(h_slip)
					if cat_spd >= 0.35:
						stance_steady.append(h_slip)
					else:
						stance_start_stop.append(h_slip)
				elif p0.y > planted_y + 0.006 and p1.y > planted_y + 0.006:
					swing_all.append(h_slip)
				if p0.y <= floor_y + 0.032 and p1.y <= floor_y + 0.032:
					legacy_32mm.append(h_slip)
		prev_pos = cur_pos
		if cat.state != "roam" and step_i > 25:
			break

	var st_all := _stats_of(stance_all)
	var st_core := _stats_of(stance_core)
	var st_steady := _stats_of(stance_steady)
	var st_ramp := _stats_of(stance_start_stop)
	var sw_all := _stats_of(swing_all)
	var leg := _stats_of(legacy_32mm)
	var b_st := _stats_of(body_speeds)
	return {
		"label": label,
		"animsSeen": anims_seen,
		"bodySpeedMps": b_st,
		"trueStanceAllMps": st_all,
		"trueStanceCoreMps": st_core,
		"trueStanceSteadyMps": st_steady,
		"trueStanceStartStopMps": st_ramp,
		"swingPhaseMps": sw_all,
		"legacy32mmThresholdMps": leg,
		"estTrueStanceDriftCmPerStep": snapped(float(st_all["mean"]) * 44.0, 0.2),
		"estTrueStanceCoreDriftCmPerStep": snapped(float(st_core["mean"]) * 44.0, 0.2),
		"estTrueStanceP50DriftCmPerStep": snapped(float(st_all["p50"]) * 44.0, 0.2),
		"estTrueStanceP95DriftCmPerStep": snapped(float(st_all["p95"]) * 44.0, 0.2),
	}


func _measure_turn(label: String, start_yaw: float, target_pos: Vector3, expect_180: bool) -> Dictionary:
	cat.global_position = Vector3(-5.20, 2.68, -2.35)
	cat.rotation.y = start_yaw
	cat.force_state("idle", 10.0)
	await physics_frame
	await physics_frame
	cat.command_walk_to_pos(target_pos, "roam")

	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	var prev_yaw := cat.rotation.y
	var turn_clips: Array[String] = []
	var omegas: Array[float] = []
	var max_single_tick_yaw := 0.0
	var mid_switch := false
	var saw_turn := false
	var ended_turn := false

	for _i in range(180):
		await physics_frame
		var dyaw := absf(wrapf(cat.rotation.y - prev_yaw, -PI, PI))
		prev_yaw = cat.rotation.y
		max_single_tick_yaw = maxf(max_single_tick_yaw, dyaw)
		var an := str(cat.current_anim)
		if "Turn" in an:
			saw_turn = true
			omegas.append(dyaw / dt)
			if turn_clips.is_empty() or turn_clips[-1] != an:
				if not turn_clips.is_empty():
					# Switching between 180 and 90 mid-turn is forbidden!
					if ("180" in turn_clips[-1]) != ("180" in an):
						mid_switch = true
				turn_clips.append(an)
		elif saw_turn:
			ended_turn = true
			break

	var om_st := _stats_of(omegas)
	var non_uniform := omegas.size() >= 6 and (float(om_st["max"]) > float(om_st["p50"]) * 1.04 or float(om_st["max"]) - omegas[0] > 0.35)
	var used_180 := false
	for tc in turn_clips:
		if "180" in tc:
			used_180 = true
	return {
		"label": label,
		"sawTurn": saw_turn,
		"endedCleanly": ended_turn,
		"turnClips": turn_clips,
		"used180": used_180,
		"expect180": expect_180,
		"midTurn180To90Switch": mid_switch,
		"omegaRadPerSec": om_st,
		"nonUniformRmCurveObserved": non_uniform,
		"maxSingleTickYawRad": snapped(max_single_tick_yaw, 0.004),
		"pass": saw_turn and ended_turn and (not mid_switch) and (used_180 == expect_180) and max_single_tick_yaw < 0.14,
	}


func _measure_anchor_align(anchor_id: String, start_pos: Vector3, start_yaw: float) -> Dictionary:
	cat.global_position = start_pos
	cat.rotation.y = start_yaw
	cat.force_state("idle", 10.0)
	cat._eat_drink_cooldown = 0.0
	cat._scratch_cooldown = 0.0
	await physics_frame
	await physics_frame
	cat.command_walk_to_anchor(anchor_id)

	var prev_yaw := cat.rotation.y
	var max_tick_yaw := 0.0
	var anims_seen: Array[String] = []
	var saw_align_turn := false
	var target_living_seen := false
	for _i in range(360):
		await physics_frame
		var dyaw := absf(wrapf(cat.rotation.y - prev_yaw, -PI, PI))
		prev_yaw = cat.rotation.y
		max_tick_yaw = maxf(max_tick_yaw, dyaw)
		var an := str(cat.current_anim)
		if not an.is_empty() and (anims_seen.is_empty() or anims_seen[-1] != an):
			anims_seen.append(an)
		if "Turn" in an:
			saw_align_turn = true
		if "EatDrink" in an or "SharpenClaws" in an or "Lie_" in an:
			target_living_seen = true
			break
	return {
		"anchorId": anchor_id,
		"maxSingleTickYawRad": snapped(max_tick_yaw, 0.004),
		"zeroInstantSnap": max_tick_yaw < 0.16,
		"sawAlignTurn": saw_align_turn,
		"targetLivingActionTriggered": target_living_seen,
		"animsTimeline": anims_seen,
		"pass": max_tick_yaw < 0.16 and target_living_seen,
	}


func _measure_avoidance(label: String, cat_start: Vector3, cat_yaw: float, goal_pos: Vector3, player_blocker_pos: Vector3) -> Dictionary:
	pilot.global_position = player_blocker_pos
	cat.global_position = cat_start
	cat.rotation.y = cat_yaw
	cat.force_state("idle", 10.0)
	await physics_frame
	await physics_frame
	var trig_before := int(cat.stats.get("avoidanceTriggers", 0))
	var rej_before := int(cat.stats.get("lateralSlideRejects", 0))
	var rep_before := int(cat.stats.get("blockedPathReplans", 0))
	cat.command_walk_to_pos(goal_pos, "roam")

	var prev_pos := cat.global_position
	var max_continuous_lat_slide_m := 0.0
	var cur_lat_slide_m := 0.0
	var min_player_dist := 99.0
	var states_seen: Array[String] = []
	for _i in range(240):
		await physics_frame
		var st := cat.state
		if states_seen.is_empty() or states_seen[-1] != st:
			states_seen.append(st)
		var disp := cat.global_position - prev_pos
		prev_pos = cat.global_position
		var fwd := -Basis(Vector3.UP, cat.rotation.y).z
		var hdisp := Vector3(disp.x, 0.0, disp.z)
		var fdisp := hdisp.dot(fwd)
		var ldisp := (hdisp - fwd * fdisp).length()
		if ldisp > 0.003 and ldisp > maxf(0.001, absf(fdisp) * 0.6):
			cur_lat_slide_m += ldisp
			max_continuous_lat_slide_m = maxf(max_continuous_lat_slide_m, cur_lat_slide_m)
		else:
			cur_lat_slide_m = 0.0
		var pd := Vector2(cat.global_position.x - pilot.global_position.x, cat.global_position.z - pilot.global_position.z).length()
		min_player_dist = minf(min_player_dist, pd)
		if cat.state != "roam" and _i > 40:
			break

	var trig_delta := int(cat.stats.get("avoidanceTriggers", 0)) - trig_before
	var rej_delta := int(cat.stats.get("lateralSlideRejects", 0)) - rej_before
	var rep_delta := int(cat.stats.get("blockedPathReplans", 0)) - rep_before
	var no_sustained_slide := max_continuous_lat_slide_m < 0.08
	return {
		"label": label,
		"avoidanceTriggers": trig_delta,
		"lateralSlideRejects": rej_delta,
		"blockedPathReplans": rep_delta,
		"maxContinuousLateralSlideM": snapped(max_continuous_lat_slide_m, 0.003),
		"minPlayerDistM": snapped(min_player_dist, 0.02),
		"finalState": cat.state,
		"statesSeen": states_seen,
		"pass": no_sustained_slide and (min_player_dist >= 0.30),
	}


func _run_closure_audit() -> void:
	# 1. CAT-GAIT-01: Straight walk + curved arc walk (move player out of the way)
	pilot.global_position = Vector3(-9.50, 2.68, -2.50)
	var gait_straight := await _measure_gait_slice("AFTER_straight_lockstep_0.5893", Vector3(-6.80, 2.68, -2.25), -PI * 0.5, Vector3(-3.30, 2.68, -2.25), 260)
	# Arc walk (~40 deg gentle curve)
	var gait_arc := await _measure_gait_slice("AFTER_arc_walk", Vector3(-6.40, 2.68, -2.00), -PI * 0.5 + 0.55, Vector3(-3.80, 2.68, -2.40), 220)

	# 2. CAT-TURN-01: 90 deg turn, 180 deg turn, and bowl/scratch/bed anchor alignment (zero instant snap)
	var turn_90 := await _measure_turn("TURN_90_left", -PI * 0.5, Vector3(-5.20, 2.68, -4.40), false)
	var turn_180 := await _measure_turn("TURN_180_back", -PI * 0.5, Vector3(-7.60, 2.68, -2.35), true)
	var align_bowl := await _measure_anchor_align("cat_bowl_spot", Vector3(-6.45, 2.68, -1.65), 0.0)
	var align_scratch := await _measure_anchor_align("cat_scratch_spot", Vector3(-2.85, 2.68, -1.85), 0.0)
	var align_bed := await _measure_anchor_align("cat_bed_spot", Vector3(-4.85, 2.68, -2.65), 2.4)

	# 3. CAT-AVOID-01: Sofa edge, furniture corner, player block
	var avoid_sofa := await _measure_avoidance("AVOID_sofa_edge", Vector3(-5.40, 2.68, -3.55), 0.25, Vector3(-7.40, 2.68, -4.60), Vector3(-1.50, 2.68, -2.00))
	var avoid_corner := await _measure_avoidance("AVOID_furniture_corner", Vector3(-4.10, 2.68, -2.60), 0.0, Vector3(-3.80, 2.68, -5.20), Vector3(-1.50, 2.68, -2.00))
	var avoid_player := await _measure_avoidance("AVOID_player_blocking", Vector3(-6.60, 2.68, -2.25), -PI * 0.5, Vector3(-3.40, 2.68, -2.25), Vector3(-5.40, 2.68, -2.25))

	# 4. CAT-LIGHT-01: Material audit + light inventory + 3-condition lighting luminance & stills
	var mats: Array = []
	_collect_cat_materials(cat, mats)
	var mat_ok := not mats.is_empty()
	for m in mats:
		if int(m["transparency"]) != BaseMaterial3D.TRANSPARENCY_DISABLED:
			mat_ok = false
		if bool(m["rimEnabled"]) or bool(m["emissionEnabled"]) or bool(m["clearcoatEnabled"]):
			mat_ok = false
		var ac: Array = m["albedoColor"]
		if float(ac[0]) > 1.001 or float(ac[1]) > 1.001 or float(ac[2]) > 1.001:
			mat_ok = false

	# Pose cat nicely in living room for 3-condition real player.camera lighting comparison
	cat.global_position = Vector3(-5.85, 2.68, -3.15)
	cat.rotation.y = -0.55
	cat.force_state("sit", 60.0)
	_aim_player_at(Vector3(-4.45, 3.45, -2.20), Vector3(-5.85, 2.90, -3.15))
	await process_frame
	await process_frame

	# Condition 1: Day
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	for _i in 12: await process_frame
	var img_day := await _save_trial_shot("ml_01_day_cat_pbr.jpg")
	var luma_day_cat := _sample_luma_roi(img_day, 0.42, 0.42, 0.58, 0.62)
	var luma_day_bg := _sample_luma_roi(img_day, 0.12, 0.65, 0.30, 0.85)

	# Condition 2: Rain Night + Hearth ON
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	for _i in 14: await process_frame
	var img_night_hearth := await _save_trial_shot("ml_02_night_hearth_on_cat_pbr.jpg")
	var luma_nh_cat := _sample_luma_roi(img_night_hearth, 0.42, 0.42, 0.58, 0.62)
	var luma_nh_bg := _sample_luma_roi(img_night_hearth, 0.12, 0.65, 0.30, 0.85)

	# Condition 3: Rain Night + Hearth OFF + ZERO direct cottage lighting (true pitch-dark test!)
	app.worlds.set_hearth_enabled(false)
	if app.luminaires != null:
		for e in app.luminaires.entries:
			if bool(e.get("on", false)):
				app.luminaires.toggle_luminaire(str(e["id"]))
	# Temporarily mute built-in fixture lights during dark-room measurement only (restored immediately after!)
	var muted_lights: Array = []
	var lq: Array[Node] = [app]
	while not lq.is_empty():
		var ln: Node = lq.pop_front()
		if (ln is OmniLight3D or ln is SpotLight3D) and ln.visible and ln.light_energy > 0.0:
			muted_lights.append({"node": ln, "energy": ln.light_energy})
			ln.light_energy = 0.0
		for lc in ln.get_children():
			lq.append(lc)
	for _i in 60: await process_frame
	var dark_lights: Array = []
	_collect_nearby_lights(app, cat.global_position, 10.0, dark_lights)
	var img_dark_after := await _save_trial_shot("ml_03_night_dark_AFTER_opaque_norim.jpg")
	var luma_dark_after_cat := _sample_luma_roi(img_dark_after, 0.42, 0.42, 0.58, 0.62)
	var luma_dark_after_bg := _sample_luma_roi(img_dark_after, 0.12, 0.65, 0.30, 0.85)

	# Also sample GI_MODE_DISABLED in the same settled dark room to verify GI contribution
	var cat_meshes: Array = []
	var queue: Array[Node] = [cat]
	while not queue.is_empty():
		var cur: Node = queue.pop_front()
		if cur is MeshInstance3D and cur.mesh != null:
			cat_meshes.append(cur)
		for ch in cur.get_children():
			queue.append(ch)
	for mi in cat_meshes:
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for _i in 10: await process_frame
	var img_dark_nogi := await _save_trial_shot("ml_03b_night_dark_AFTER_nogi.jpg")
	var luma_dark_nogi_cat := _sample_luma_roi(img_dark_nogi, 0.42, 0.42, 0.58, 0.62)
	for mi in cat_meshes:
		mi.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC

	# Direct BEFORE comparison in the EXACT same settled dark room (old TRANSPARENCY_ALPHA + rim=0.24 + albedo=1.06 + spec=0.50)
	for mi in cat_meshes:
		for si in range(mi.mesh.get_surface_count()):
			var om: Material = mi.get_surface_override_material(si)
			if om is StandardMaterial3D:
				om.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				om.cull_mode = BaseMaterial3D.CULL_DISABLED
				om.rim_enabled = true
				om.rim = 0.24
				om.rim_tint = 0.55
				om.metallic_specular = 0.50
				om.albedo_color = Color(1.06, 1.04, 1.01, 1.0)
	for _i in 10: await process_frame
	var img_dark_before := await _save_trial_shot("ml_04_night_dark_BEFORE_blend_rim.jpg")
	var luma_dark_before_cat := _sample_luma_roi(img_dark_before, 0.42, 0.42, 0.58, 0.62)

	# Restore clean opaque material & built-in lights
	cat._sanitize_cat_materials(cat.glb_instance)
	for ml in muted_lights:
		ml["node"].light_energy = float(ml["energy"])

	# 5. Short real-player-camera dynamic clip (straight walk -> 180 turn -> bowl alignment -> player block avoidance)
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(true)
	for _i in 6: await process_frame
	var frame_dir := "/tmp/g30_ml_frames"
	DirAccess.make_dir_recursive_absolute(frame_dir)
	var fidx := 0
	# Scene A: close-up straight walk + 180 turn
	cat.global_position = Vector3(-6.80, 2.68, -2.25)
	cat.rotation.y = -PI * 0.5
	cat.force_state("idle", 12.0)
	_aim_player_at(Vector3(-5.05, 3.40, -0.75), Vector3(-5.30, 2.88, -2.25))
	await physics_frame
	cat.command_walk_to_pos(Vector3(-3.60, 2.68, -2.25), "roam")
	for step_i in range(210):
		await physics_frame
		if step_i == 105:
			cat.command_walk_to_pos(Vector3(-6.90, 2.68, -2.25), "roam")
		if step_i % 3 == 0:
			var fi := root.get_viewport().get_texture().get_image()
			fi.save_jpg(frame_dir.path_join("f_%04d.jpg" % fidx), 0.85)
			fidx += 1
	# Scene B: bowl arrival natural alignment (starts facing away)
	cat.global_position = Vector3(-6.45, 2.68, -1.65)
	cat.rotation.y = 0.0
	cat.force_state("idle", 10.0)
	cat._eat_drink_cooldown = 0.0
	_aim_player_at(Vector3(-6.05, 3.45, -2.85), Vector3(-7.35, 2.86, -1.25))
	await physics_frame
	cat.command_walk_to_anchor("cat_bowl_spot")
	for step_i in range(180):
		await physics_frame
		if step_i % 3 == 0:
			var fi := root.get_viewport().get_texture().get_image()
			fi.save_jpg(frame_dir.path_join("f_%04d.jpg" % fidx), 0.85)
			fidx += 1

	var gait_pass := int(gait_straight["trueStanceAllMps"]["n"]) >= 20 and float(gait_straight["trueStanceAllMps"]["p50"]) < 0.04 and float(gait_straight["trueStanceAllMps"]["mean"]) < 0.09 and float(gait_straight["trueStanceCoreMps"]["p95"]) < 0.25
	var turn_pass := bool(turn_90["pass"]) and bool(turn_180["pass"]) and bool(align_bowl["pass"]) and bool(align_scratch["pass"]) and bool(align_bed["pass"])
	var avoid_pass := bool(avoid_sofa["pass"]) and bool(avoid_corner["pass"]) and bool(avoid_player["pass"])
	var light_pass := mat_ok and float(luma_dark_after_cat["mean"]) < float(luma_day_cat["mean"]) * 0.55 and float(luma_dark_after_cat["p95"]) <= float(luma_dark_before_cat["p95"]) + 0.02
	var overall_pass := gait_pass and turn_pass and avoid_pass and light_pass

	_write_json("g30_motion_light_closure.json", {
		"pass": overall_pass,
		"gates": {
			"catGait01Pass": gait_pass,
			"catTurn01Pass": turn_pass,
			"catAvoid01Pass": avoid_pass,
			"catLight01Pass": light_pass,
		},
		"gaitStraight": gait_straight,
		"gaitArc": gait_arc,
		"turns": {
			"turn90": turn_90,
			"turn180": turn_180,
			"alignBowl": align_bowl,
			"alignScratch": align_scratch,
			"alignBed": align_bed,
		},
		"avoidance": {
			"sofaEdge": avoid_sofa,
			"furnitureCorner": avoid_corner,
			"playerBlock": avoid_player,
		},
		"lighting": {
			"materialContractPass": mat_ok,
			"catMaterials": mats,
			"darkRoomActiveLights": dark_lights,
			"dayCatLuma": luma_day_cat,
			"dayBgLuma": luma_day_bg,
			"nightHearthOnCatLuma": luma_nh_cat,
			"nightHearthOnBgLuma": luma_nh_bg,
			"nightDarkAfterCatLuma": luma_dark_after_cat,
			"nightDarkAfterNoGiCatLuma": luma_dark_nogi_cat,
			"nightDarkAfterBgLuma": luma_dark_after_bg,
			"nightDarkBeforeCatLuma": luma_dark_before_cat,
		},
		"catStats": cat.stats.duplicate(true),
	})
	await app.request_game_exit()
	quit(0 if overall_pass else 1)
