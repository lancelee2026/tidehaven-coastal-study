extends "../life_art_01/marine.gd"
## TE-LIFE-ART-02 Independent L2 QA Deep Behavioral, Kinematics, Clearance, Waterline,
## Cache Boundary/Lifecycle, Outer-Sea Non-Pollution, and Rollback Verification Suite.

const QA_HERRING_EYE := Vector3(69.15, -25.92, 60.45)
const QA_TURTLE_EYE := Vector3(42.5, -1.85, 13.4)
const QA_REEF_EYE := Vector3(44.8, -1.65, 10.2)
const QA_REEF_LOOK := Vector3(50.6, -2.15, 11.8)

var _rec_active := false
var _rec_label := ""
var _rec_count := 0
var _rec_last_ms := 0
var _rec_interval_ms := 83


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["lifeArt02FlagOff"] = args.has("--no-life-art-02")
	manifest["lifeArt01FlagOff"] = args.has("--no-life-art-01")
	manifest["lifeArt02Enabled"] = bool(app.get("life_art_02_enabled"))
	var expect_la02: bool = bool(manifest.get("g34cEnabled", false)) and not args.has("--no-life-art-02")
	if manifest["lifeArt02Enabled"] != expect_la02:
		errors.append("LIFE_ART_02_FLAG_MISMATCH")
	var g28_on: bool = bool(app.worlds.wreck_interior.get("life_art_02_enabled")) if app.worlds.wreck_interior != null else false
	var g25_on: bool = bool(app.worlds.sea_life.get("life_art_02_enabled")) if app.worlds.sea_life != null else false
	var g26_on: bool = bool(app.worlds.reef_habitat.get("life_art_02_enabled")) if app.worlds.reef_habitat != null else false
	var g34b_on: bool = bool(app.worlds.g34b_marine.get("life_art_02_enabled")) if app.worlds.g34b_marine != null else false
	manifest["lifeArt02Modules"] = {
		"main": manifest["lifeArt02Enabled"],
		"g28": g28_on,
		"g25": g25_on,
		"g26": g26_on,
		"g34b": g34b_on,
	}
	if g28_on != expect_la02 or g25_on != expect_la02 or g26_on != expect_la02 or g34b_on != expect_la02:
		errors.append("LIFE_ART_02_MODULE_PROPAGATION_MISMATCH")
	manifest["qaIndependentHarness"] = "qa_suite.gd"
	return errors


func _start_clip(label: String, interval_ms := 83) -> void:
	_rec_label = label
	_rec_count = 0
	_rec_last_ms = 0
	_rec_interval_ms = interval_ms
	_rec_active = true
	RenderingServer.frame_post_draw.connect(_on_clip_frame)


func _stop_clip() -> int:
	_rec_active = false
	if RenderingServer.frame_post_draw.is_connected(_on_clip_frame):
		RenderingServer.frame_post_draw.disconnect(_on_clip_frame)
	return _rec_count


func _on_clip_frame() -> void:
	var now := Time.get_ticks_msec()
	if not _rec_active or now - _rec_last_ms < _rec_interval_ms:
		return
	_rec_last_ms = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("%s-%04d.jpg" % [_rec_label, _rec_count]), 0.82) == OK:
		_rec_count += 1


func _find_herring_mesh(node: Node3D) -> MeshInstance3D:
	if node == null:
		return null
	if node is MeshInstance3D:
		return node as MeshInstance3D
	var mi := node.find_child("PacificHerring", true, false) as MeshInstance3D
	if mi != null:
		return mi
	for child in node.get_children():
		if child is MeshInstance3D:
			return child as MeshInstance3D
		if child is Node3D:
			var sub := _find_herring_mesh(child as Node3D)
			if sub != null:
				return sub
	return null


func _los_visible(space: PhysicsDirectSpaceState3D, target: Vector3) -> bool:
	if not cam.is_position_in_frustum(target):
		return false
	var origin := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin, target, 1 | 2 | 4)
	ray.collide_with_areas = false
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return true
	var d_hit := origin.distance_to(hit["position"])
	var d_tgt := origin.distance_to(target)
	return d_hit >= d_tgt - 0.35


func _probe_box_separated(space: PhysicsDirectSpaceState3D, xf: Transform3D, aabb: AABB, pad: Vector3) -> Dictionary:
	var scale_vec := Vector3(xf.basis.x.length(), xf.basis.y.length(), xf.basis.z.length())
	var half: Vector3 = (aabb.size * 0.5) * scale_vec + pad
	half = Vector3(maxf(half.x, 0.03), maxf(half.y, 0.03), maxf(half.z, 0.03))
	var box := BoxShape3D.new()
	box.size = half * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var ortho := Basis(
		xf.basis.x.normalized() if scale_vec.x > 1e-5 else Vector3.RIGHT,
		xf.basis.y.normalized() if scale_vec.y > 1e-5 else Vector3.UP,
		xf.basis.z.normalized() if scale_vec.z > 1e-5 else Vector3.BACK
	)
	var center_w: Vector3 = xf * aabb.get_center()
	q.transform = Transform3D(ortho, center_w)
	q.collision_mask = 1 | 2 | 4 | 16
	q.collide_with_areas = false
	var res := space.intersect_shape(q, 8)
	var rock_hits: Array = []
	var non_rock_hits: Array = []
	for item in res:
		var col: Object = item.get("collider")
		if col == null:
			continue
		var cname: String = str(col.name) if col is Node else str(col)
		var layer: int = int(col.collision_layer) if (col is CollisionObject3D) else 0
		var entry := {"name": cname, "layer": layer}
		if cname.contains("Capture") or cname.contains("Area") or (layer == 16):
			non_rock_hits.append(entry)
		else:
			rock_hits.append(entry)
	return {"rock": rock_hits, "nonRock": non_rock_hits}


func _fresh_rock_ray(space: PhysicsDirectSpaceState3D, wx: float, wz: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, reef.waterline() + 0.05, wz), Vector3(wx, -25.0, wz), 1 | 2 | 4)
	ray.collide_with_areas = false
	ray.hit_back_faces = true
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return -25.0
	return float(hit["position"].y)


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	var tag := _arg("--la02-tag", "qa_on")
	_data["tag"] = tag
	var only := _arg("--la02-only", "all")

	if only == "flags":
		await _run_flag_check()
		return
	if only == "all" or only == "herring":
		await _qa_herring(tag)
	if only == "all" or only == "turtles":
		await _qa_turtles(tag)
	if only == "all" or only == "reef":
		await _qa_reef_fish_and_cache(tag)

	_data["outerSeaCheck"] = _check_outer_sea()
	_data["moduleStatusEnd"] = {
		"g28": hold.get_status(),
		"g25": app.worlds.sea_life.get_status(),
		"g26": app.worlds.reef_habitat.get_status(),
		"g34b": marine.status(),
	}
	_write_report()


func _run_flag_check() -> void:
	await _survey_move(QA_HERRING_EYE, HOLD_CENTER)
	await _pause(1.2)
	var g28_s: Dictionary = hold.get_status()
	var h0: Node3D = hold._fish_agents[0].node if not hold._fish_agents.is_empty() else null
	var m0 := _find_herring_mesh(h0) if h0 != null else null
	var bs: Array = []
	var bs_names: Array = []
	if m0 != null and m0.mesh != null:
		for bi in m0.get_blend_shape_count():
			bs.append(snappedf(m0.get_blend_shape_value(bi), 0.001))
			bs_names.append(str(m0.mesh.get_blend_shape_name(bi)))
	await _survey_move(QA_TURTLE_EYE, Vector3(45.5, -2.5, 11.5))
	await _pause(1.2)
	var la01_b: Dictionary = app.worlds.sea_art_a03.get("life_art_01_bound") if app.worlds.sea_art_a03 != null else {}
	_data["flagCheck"] = {
		"g34cEnabled": app.g34c_enabled,
		"lifeArt01Bound": la01_b,
		"lifeArt02Enabled": app.life_art_02_enabled,
		"g28": g28_s,
		"herring0Blend": bs,
		"herring0BlendNames": bs_names,
		"g25": app.worlds.sea_life.get_status(),
		"g26": app.worlds.reef_habitat.get_status(),
		"g34b": marine.status(),
	}
	_write_report()


func _qa_herring(tag: String) -> void:
	_set_marker("qa_a_herring")
	await _survey_move(QA_HERRING_EYE, HOLD_CENTER)
	if not pilot.held_torch_on:
		await _tap(KEY_F)
	await _pause(1.0)
	var dur_s := 20.0 if tag == "qa_on" else 12.0
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var agent_meta: Array = []
	for i in hold._fish_agents.size():
		var a: Dictionary = hold._fish_agents[i]
		var n: Node3D = a.node
		var mi := _find_herring_mesh(n)
		var bs_names: Array = []
		if mi != null and mi.mesh != null:
			for bi in mi.get_blend_shape_count():
				bs_names.append(str(mi.mesh.get_blend_shape_name(bi)))
		var mat_cls := ""
		if mi != null and mi.get_surface_override_material_count() > 0 and mi.get_surface_override_material(0) != null:
			mat_cls = mi.get_surface_override_material(0).get_class()
		agent_meta.append({
			"idx": i,
			"name": str(n.name),
			"baseLocal": _bare(a.base_local),
			"scaleVal": a.scale_val if a.has("scale_val") else n.scale.x,
			"blendCount": mi.get_blend_shape_count() if mi != null else 0,
			"blendNames": bs_names,
			"overrideMat": mat_cls,
		})

	var still_path := await _photo("qa-herring-%s-near" % tag)
	var record_clip := (tag == "qa_on")
	if record_clip:
		_start_clip("qa_herring_%s" % tag, 83)

	var samples: Array = []
	var prev_pos: Array = []
	var prev_vel: Array = []
	for i in hold._fish_agents.size():
		prev_pos.append(hold._fish_agents[i].node.global_position)
		prev_vel.append(Vector3.ZERO)

	var t0 := Time.get_ticks_msec()
	var prev_ms := t0
	var probe_usec := 0
	var ticks := int(dur_s / 0.12)
	for tk in ticks:
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(0.001, float(now_ms - prev_ms) / 1000.0)
		var elapsed := float(now_ms - t0) / 1000.0
		var fish_arr: Array = []
		for i in hold._fish_agents.size():
			var a: Dictionary = hold._fish_agents[i]
			var n: Node3D = a.node
			var mi := _find_herring_mesh(n)
			var wpos := n.global_position
			var vel: Vector3 = (wpos - prev_pos[i]) / dt
			var accel: float = ((vel - prev_vel[i]) / dt).length()
			var spd := vel.length()
			prev_pos[i] = wpos
			prev_vel[i] = vel
			var bx := n.global_basis.x
			var by := n.global_basis.y
			var bz := n.global_basis.z
			var sx := bx.length()
			var sy := by.length()
			var sz := bz.length()
			var fx := bx.normalized() if sx > 1e-5 else Vector3.RIGHT
			var fy := by.normalized() if sy > 1e-5 else Vector3.UP
			var fz := bz.normalized() if sz > 1e-5 else Vector3.BACK
			var det := Basis(fx, fy, fz).determinant()
			var max_dot := maxf(absf(fx.dot(fy)), maxf(absf(fx.dot(fz)), absf(fy.dot(fz))))
			var align_deg := rad_to_deg(acos(clampf(fx.dot(vel.normalized()), -1.0, 1.0))) if spd > 0.02 else -1.0
			var bs: Array = []
			if mi != null and mi.get_blend_shape_count() >= 2:
				bs = [snappedf(mi.get_blend_shape_value(0), 0.001), snappedf(mi.get_blend_shape_value(1), 0.001)]
			var p0 := Time.get_ticks_usec()
			var box_res := _probe_box_separated(space, n.global_transform, mi.mesh.get_aabb() if (mi != null and mi.mesh != null) else AABB(Vector3(-0.15,-0.04,-0.03), Vector3(0.3,0.08,0.06)), Vector3(0.01,0.01,0.01))
			var los := _los_visible(space, wpos)
			probe_usec += Time.get_ticks_usec() - p0
			fish_arr.append({
				"i": i,
				"wpos": _bare(wpos),
				"spd": snappedf(spd, 0.003),
				"accel": snappedf(accel, 0.003),
				"alignDeg": snappedf(align_deg, 0.1) if align_deg >= 0.0 else null,
				"blend": bs,
				"det": snappedf(det, 0.001),
				"maxDot": snappedf(max_dot, 0.0001),
				"scales": [snappedf(sx, 0.001), snappedf(sy, 0.001), snappedf(sz, 0.001)],
				"vis": n.is_visible_in_tree(),
				"inFrustum": cam.is_position_in_frustum(wpos),
				"los": los,
				"rockHits": box_res.rock,
				"nonRockHits": box_res.nonRock,
			})
		samples.append({"tS": snappedf(elapsed, 0.001), "dt": snappedf(dt, 0.001), "fish": fish_arr})
		prev_ms = now_ms
		await _pause(0.12)

	var clip_frames := _stop_clip() if record_clip else 0
	_data["qaHerring"] = {
		"cameraKind": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
		"cameraEye": _bare(QA_HERRING_EYE),
		"headlampOn": pilot.held_torch_on,
		"still": still_path,
		"clipFrames": clip_frames,
		"agentMeta": agent_meta,
		"diagProbeTotalUsec": probe_usec,
		"samples": samples,
	}
	_write_report()


func _qa_turtles(tag: String) -> void:
	_set_marker("qa_a_turtles")
	await _survey_move(QA_TURTLE_EYE, Vector3(45.5, -2.5, 11.5))
	await _pause(1.2)
	var sea: Node = app.worlds.sea_life
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var dur_s := 28.0 if tag == "qa_on" else 16.0

	var turtle_meta: Array = []
	for rec in sea._turtles:
		var n: MeshInstance3D = rec["node"]
		turtle_meta.append({
			"id": str(rec["id"]),
			"scale": float(rec["scale"]),
			"center": [float(rec["center"].x), float(rec["center"].y)],
			"aabbSize": _bare(n.mesh.get_aabb().size) if n.mesh != null else [],
			"matClass": n.material_override.get_class() if n.material_override != null else "",
		})

	var still_path := await _photo("qa-turtle-%s-view" % tag)
	var record_clip := (tag == "qa_on")
	if record_clip:
		_start_clip("qa_turtle_%s" % tag, 83)

	var samples: Array = []
	var prev_pos: Dictionary = {}
	var prev_vel: Dictionary = {}
	for rec in sea._turtles:
		var tid := str(rec["id"])
		prev_pos[tid] = rec["node"].global_position
		prev_vel[tid] = Vector3.ZERO

	var t0 := Time.get_ticks_msec()
	var prev_ms := t0
	var probe_usec := 0
	var ticks := int(dur_s / 0.12)
	for tk in ticks:
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(0.001, float(now_ms - prev_ms) / 1000.0)
		var elapsed := float(now_ms - t0) / 1000.0
		var t_arr: Array = []
		for rec in sea._turtles:
			var tid := str(rec["id"])
			var n: MeshInstance3D = rec["node"]
			var sc := float(rec["scale"])
			var wpos := n.global_position
			var vel: Vector3 = (wpos - prev_pos[tid]) / dt
			var accel: float = ((vel - prev_vel[tid]) / dt).length()
			var spd := vel.length()
			prev_pos[tid] = wpos
			prev_vel[tid] = vel
			var fx := n.global_basis.x.normalized()
			var hvel := Vector3(vel.x, 0.0, vel.z)
			var hfx := Vector3(fx.x, 0.0, fx.z)
			var align_deg := rad_to_deg(acos(clampf(hfx.normalized().dot(hvel.normalized()), -1.0, 1.0))) if (hvel.length() > 0.05 and hfx.length() > 1e-4) else -1.0
			var yaw_deg := rad_to_deg(atan2(-fx.z, fx.x))
			var pitch_deg := rad_to_deg(asin(clampf(fx.y, -1.0, 1.0)))
			var fz := n.global_basis.z.normalized()
			var roll_deg := rad_to_deg(asin(clampf(-fz.y, -1.0, 1.0)))
			var surf_y: float = reef.sample_surface_y(wpos.x, wpos.z, 2.0)
			var p0 := Time.get_ticks_usec()
			var ray_bed := _fresh_rock_ray(space, wpos.x, wpos.z)
			var body_box := _probe_box_separated(space, n.global_transform, n.mesh.get_aabb(), Vector3(0.02, 0.02, 0.02))
			# Independent flipper wingtip clearance probes (+Z/-Z * 1.05 * scale)
			var wing_aabb := AABB(Vector3(-0.35, -0.14, -0.18), Vector3(0.70, 0.28, 0.36))
			var left_xf := Transform3D(n.global_basis, wpos + fz * (1.05 * sc))
			var right_xf := Transform3D(n.global_basis, wpos - fz * (1.05 * sc))
			var left_box := _probe_box_separated(space, left_xf, wing_aabb, Vector3.ZERO)
			var right_box := _probe_box_separated(space, right_xf, wing_aabb, Vector3.ZERO)
			var los := _los_visible(space, wpos)
			probe_usec += Time.get_ticks_usec() - p0
			t_arr.append({
				"id": tid,
				"pos": _bare(wpos),
				"spd": snappedf(spd, 0.003),
				"vy": snappedf(vel.y, 0.003),
				"accel": snappedf(accel, 0.003),
				"alignDeg": snappedf(align_deg, 0.1) if align_deg >= 0.0 else null,
				"yawDeg": snappedf(yaw_deg, 0.1),
				"pitchDeg": snappedf(pitch_deg, 0.1),
				"rollDeg": snappedf(roll_deg, 0.1),
				"cycle": snappedf(float(rec["last_cycle"]), 0.003),
				"surfY": snappedf(surf_y, 0.003),
				"surfClearM": snappedf(surf_y - wpos.y, 0.003),
				"rayBedY": snappedf(ray_bed, 0.003),
				"aboveRayM": snappedf(wpos.y - ray_bed, 0.003),
				"vis": n.is_visible_in_tree(),
				"inFrustum": cam.is_position_in_frustum(wpos),
				"los": los,
				"bodyRockHits": body_box.rock,
				"bodyNonRockHits": body_box.nonRock,
				"flipperLeftRockHits": left_box.rock,
				"flipperRightRockHits": right_box.rock,
			})
		samples.append({"tS": snappedf(elapsed, 0.001), "dt": snappedf(dt, 0.001), "turtles": t_arr})
		prev_ms = now_ms
		await _pause(0.12)

	var clip_frames := _stop_clip() if record_clip else 0

	# Test diver personal-space avoidance on turtle 0
	var t0_rec: Dictionary = sea._turtles[0]
	var t0_pos: Vector3 = t0_rec["node"].global_position
	var avoid_before: float = (t0_rec["avoid_offset"] as Vector3).length()
	await _survey_move(t0_pos + Vector3(-1.4, 0.0, 0.6), t0_pos)
	await _pause(1.2)
	var avoid_near: float = (t0_rec["avoid_offset"] as Vector3).length()
	await _survey_move(QA_TURTLE_EYE, Vector3(45.5, -2.5, 11.5))
	await _pause(0.5)

	_data["qaTurtles"] = {
		"cameraKind": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
		"cameraEye": _bare(QA_TURTLE_EYE),
		"still": still_path,
		"clipFrames": clip_frames,
		"turtleMeta": turtle_meta,
		"diverAvoidTest": {
			"beforeM": snappedf(avoid_before, 0.003),
			"nearM": snappedf(avoid_near, 0.003),
			"activated": avoid_near > 0.05,
		},
		"diagProbeTotalUsec": probe_usec,
		"samples": samples,
	}
	_write_report()


func _qa_reef_fish_and_cache(tag: String) -> void:
	_set_marker("qa_b_reef_fish")
	await _survey_move(QA_REEF_EYE, QA_REEF_LOOK)
	await _pause(1.0)
	var hab: Node = app.worlds.reef_habitat
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var dur_s := 32.0 if tag == "qa_on" else 16.0

	var tang_aabb: AABB = hab._tang_mmi.multimesh.mesh.get_aabb() if (hab._tang_mmi != null and hab._tang_mmi.multimesh != null and hab._tang_mmi.multimesh.mesh != null) else AABB(Vector3(-0.14,-0.08,-0.03), Vector3(0.28,0.16,0.06))
	var clown_aabb: AABB = hab._clown_mmi.multimesh.mesh.get_aabb() if (hab._clown_mmi != null and hab._clown_mmi.multimesh != null and hab._clown_mmi.multimesh.mesh != null) else AABB(Vector3(-0.10,-0.05,-0.02), Vector3(0.20,0.10,0.04))
	var rh_aabb: AABB = hab._herring_nodes[0].mesh.get_aabb() if (not hab._herring_nodes.is_empty() and hab._herring_nodes[0].mesh != null) else AABB(Vector3(-0.15,-0.04,-0.02), Vector3(0.30,0.08,0.04))

	var still_path := await _photo("qa-reef-fish-%s-view" % tag)
	var record_clip := (tag == "qa_on")
	if record_clip:
		_start_clip("qa_reef_fish_%s" % tag, 83)

	var sim_time_start := float(hab._sim_time)
	var prev_y: Dictionary = {}
	var prev_vy: Dictionary = {}
	var prev_xz: Dictionary = {}
	var stats: Dictionary = {
		"blue_tang": _init_sp_stats(),
		"clownfish": _init_sp_stats(),
		"dropoff_herring": _init_sp_stats(),
		"butterfly": _init_sp_stats(),
	}
	var rock_events: Array = []
	var non_rock_events: Array = []
	var low_clear_events: Array = []
	var surface_breach_events: Array = []
	var jump_events: Array = []

	var t0 := Time.get_ticks_msec()
	var prev_ms := t0
	var probe_usec := 0
	var ticks := int(dur_s / 0.14)
	for tk in ticks:
		var now_ms := Time.get_ticks_msec()
		var dt := maxf(0.001, float(now_ms - prev_ms) / 1000.0)
		var elapsed := float(now_ms - t0) / 1000.0
		var p0 := Time.get_ticks_usec()

		# 1. Blue Tang (21)
		if hab._tang_mmi != null and hab._tang_mmi.multimesh != null:
			var mm: MultiMesh = hab._tang_mmi.multimesh
			var base_xf: Transform3D = hab._tang_mmi.global_transform
			for i in mm.instance_count:
				var xf := base_xf * mm.get_instance_transform(i)
				_record_fish_sample("blue_tang", "tang_%d" % i, xf, tang_aabb, 0.24, hab._tang_mmi.is_visible_in_tree(), elapsed, dt, space, prev_y, prev_vy, prev_xz, stats, rock_events, non_rock_events, low_clear_events, surface_breach_events, jump_events)

		# 2. Clownfish (6)
		if hab._clown_mmi != null and hab._clown_mmi.multimesh != null:
			var cmm: MultiMesh = hab._clown_mmi.multimesh
			var c_xf: Transform3D = hab._clown_mmi.global_transform
			for i in cmm.instance_count:
				var xf := c_xf * cmm.get_instance_transform(i)
				_record_fish_sample("clownfish", "clown_%d" % i, xf, clown_aabb, 0.24, hab._clown_mmi.is_visible_in_tree(), elapsed, dt, space, prev_y, prev_vy, prev_xz, stats, rock_events, non_rock_events, low_clear_events, surface_breach_events, jump_events)

		# 3. Dropoff Herring (12)
		for i in hab._herring_nodes.size():
			var mi: MeshInstance3D = hab._herring_nodes[i]
			_record_fish_sample("dropoff_herring", "dh_%d" % i, mi.global_transform, rh_aabb, 0.20, mi.is_visible_in_tree(), elapsed, dt, space, prev_y, prev_vy, prev_xz, stats, rock_events, non_rock_events, low_clear_events, surface_breach_events, jump_events)

		# 4. G34-B Butterflyfish (4)
		for id in marine.actors:
			var a: Dictionary = marine.actors[id]
			if a.kind != "butterfly":
				continue
			var mi: MeshInstance3D = a.node
			_record_fish_sample("butterfly", str(id), mi.global_transform, mi.mesh.get_aabb(), 0.11, mi.is_visible_in_tree(), elapsed, dt, space, prev_y, prev_vy, prev_xz, stats, rock_events, non_rock_events, low_clear_events, surface_breach_events, jump_events)

		probe_usec += Time.get_ticks_usec() - p0
		prev_ms = now_ms
		await _pause(0.14)

	var clip_frames := _stop_clip() if record_clip else 0
	var sim_time_end := float(hab._sim_time)

	# G26 Cache Boundary & Fresh-Ray Comparison Audit
	var cache_audit := _audit_g26_cache(hab, space)

	# Round-Trip 1: Above-water / indoor pause -> budget_active false -> return underwater -> cache reset
	var rt1_before_cells: int = int(hab._rock_roof_cached_cells)
	var rt1_before_active: bool = bool(hab.budget_active)
	await _survey_move(Vector3(42.0, 2.5, 10.0), Vector3(50.0, 0.0, 10.0))
	await _pause(0.8)
	var rt1_above_active: bool = bool(hab.budget_active)
	await _survey_move(QA_REEF_EYE, QA_REEF_LOOK)
	await _pause(1.0)
	var rt1_after_cells: int = int(hab._rock_roof_cached_cells)
	var rt1_after_active: bool = bool(hab.budget_active)

	# Round-Trip 2: Far shore departure -> G26 budget suspend + G34-B reef release -> return -> remount + cache reset
	var g34b_before: Dictionary = marine.status()
	await _survey_move(Vector3(8.5, 2.5, 10.0), Vector3(4.0, 2.5, 10.0))
	await _pause(1.2)
	var rt2_away_g26_active: bool = bool(hab.budget_active)
	var g34b_away: Dictionary = marine.status()
	await _survey_move(QA_REEF_EYE, QA_REEF_LOOK)
	await _pause(1.5)
	var rt2_back_g26_active: bool = bool(hab.budget_active)
	var rt2_back_cells: int = int(hab._rock_roof_cached_cells)
	var g34b_back: Dictionary = marine.status()
	var cache_audit_post_rt := _audit_g26_cache(hab, space)

	_data["qaReefFish"] = {
		"cameraKind": "REAL_PLAYER_CAMERA_DIAGNOSTIC_VANTAGE",
		"cameraEye": _bare(QA_REEF_EYE),
		"still": still_path,
		"clipFrames": clip_frames,
		"simTimeRangeS": [snappedf(sim_time_start, 0.01), snappedf(sim_time_end, 0.01)],
		"sampleTicks": ticks,
		"counts": {
			"blue_tang": hab._tang_fish.size(),
			"clownfish": hab._clown_fish.size(),
			"dropoff_herring": hab._herring_nodes.size(),
			"butterfly": 4,
		},
		"speciesStats": stats,
		"rockHitCount": rock_events.size(),
		"nonRockHitCount": non_rock_events.size(),
		"lowClearanceCount": low_clear_events.size(),
		"surfaceBreachCount": surface_breach_events.size(),
		"jumpSpikeCount": jump_events.size(),
		"rockEventsSample": rock_events.slice(0, 60),
		"nonRockEventsSample": non_rock_events.slice(0, 20),
		"lowClearanceSample": low_clear_events.slice(0, 60),
		"surfaceBreachSample": surface_breach_events.slice(0, 20),
		"jumpSpikeSample": jump_events.slice(0, 30),
		"diagProbeTotalUsec": probe_usec,
		"cacheAuditInitial": cache_audit,
		"cacheAuditPostRoundTrip": cache_audit_post_rt,
		"roundTrip1AboveWater": {
			"beforeCells": rt1_before_cells,
			"beforeActive": rt1_before_active,
			"aboveActive": rt1_above_active,
			"afterActive": rt1_after_active,
			"afterCells": rt1_after_cells,
		},
		"roundTrip2Shore": {
			"awayG26Active": rt2_away_g26_active,
			"backG26Active": rt2_back_g26_active,
			"backCells": rt2_back_cells,
			"g34bReleasesBefore": g34b_before.releases.reef,
			"g34bReleasesAway": g34b_away.releases.reef,
			"g34bMountsAway": g34b_away.mounts.reef,
			"g34bMountsBack": g34b_back.mounts.reef,
		},
	}
	_write_report()


func _init_sp_stats() -> Dictionary:
	return {
		"samples": 0,
		"visibleCount": 0,
		"inFrustumCount": 0,
		"losCount": 0,
		"minY": 999.0,
		"maxY": -999.0,
		"minSurfClearM": 999.0,
		"minAboveRayM": 999.0,
		"maxAbsVy": 0.0,
		"maxAbsAy": 0.0,
		"maxHorizSpd": 0.0,
		"rockHits": 0,
		"nonRockHits": 0,
		"lowClear": 0,
		"ySamples": [],
	}


func _record_fish_sample(sp: String, fid: String, xf: Transform3D, aabb: AABB, pad_z_mult: float, vis: bool,
		elapsed: float, dt: float, space: PhysicsDirectSpaceState3D,
		prev_y: Dictionary, prev_vy: Dictionary, prev_xz: Dictionary,
		stats: Dictionary, rock_events: Array, non_rock_events: Array,
		low_clear_events: Array, surface_breach_events: Array, jump_events: Array) -> void:
	var st: Dictionary = stats[sp]
	var pos := xf.origin
	var sc_len := xf.basis.x.length()
	var box_res := _probe_box_separated(space, xf, aabb, Vector3(0.01, 0.01, pad_z_mult * sc_len * 0.5))
	var ray_bed := _fresh_rock_ray(space, pos.x, pos.z)
	var surf_y: float = reef.sample_surface_y(pos.x, pos.z, 2.0)
	var surf_clear := surf_y - pos.y
	var above_ray := pos.y - ray_bed
	var in_f := cam.is_position_in_frustum(pos)
	var los := _los_visible(space, pos)

	var vy := 0.0
	var ay := 0.0
	var hspd := 0.0
	if prev_y.has(fid):
		vy = (pos.y - float(prev_y[fid])) / dt
		ay = (vy - float(prev_vy[fid])) / dt
		var pxz: Vector2 = prev_xz[fid]
		hspd = Vector2(pos.x - pxz.x, pos.z - pxz.y).length() / dt
	prev_y[fid] = pos.y
	prev_vy[fid] = vy
	prev_xz[fid] = Vector2(pos.x, pos.z)

	st["samples"] = int(st["samples"]) + 1
	if vis: st["visibleCount"] = int(st["visibleCount"]) + 1
	if in_f: st["inFrustumCount"] = int(st["inFrustumCount"]) + 1
	if los: st["losCount"] = int(st["losCount"]) + 1
	st["minY"] = minf(float(st["minY"]), pos.y)
	st["maxY"] = maxf(float(st["maxY"]), pos.y)
	st["minSurfClearM"] = minf(float(st["minSurfClearM"]), surf_clear)
	st["minAboveRayM"] = minf(float(st["minAboveRayM"]), above_ray)
	st["maxAbsVy"] = maxf(float(st["maxAbsVy"]), absf(vy))
	st["maxAbsAy"] = maxf(float(st["maxAbsAy"]), absf(ay))
	st["maxHorizSpd"] = maxf(float(st["maxHorizSpd"]), hspd)
	if (st["ySamples"] as Array).size() < 600:
		(st["ySamples"] as Array).append(snappedf(pos.y, 0.005))

	if not (box_res.rock as Array).is_empty():
		st["rockHits"] = int(st["rockHits"]) + 1
		rock_events.append({"tS": snappedf(elapsed, 0.01), "sp": sp, "id": fid, "pos": _bare(pos), "aboveRayM": snappedf(above_ray, 0.003), "hits": box_res.rock, "los": los})
	if not (box_res.nonRock as Array).is_empty():
		st["nonRockHits"] = int(st["nonRockHits"]) + 1
		non_rock_events.append({"tS": snappedf(elapsed, 0.01), "sp": sp, "id": fid, "pos": _bare(pos), "hits": box_res.nonRock})
	if above_ray < 0.05:
		st["lowClear"] = int(st["lowClear"]) + 1
		low_clear_events.append({"tS": snappedf(elapsed, 0.01), "sp": sp, "id": fid, "pos": _bare(pos), "rayBedY": snappedf(ray_bed, 0.003), "aboveRayM": snappedf(above_ray, 0.003), "los": los})
	if surf_clear < 0.15:
		surface_breach_events.append({"tS": snappedf(elapsed, 0.01), "sp": sp, "id": fid, "pos": _bare(pos), "surfY": snappedf(surf_y, 0.003), "surfClearM": snappedf(surf_clear, 0.003)})
	if absf(vy) > 1.8:
		jump_events.append({"tS": snappedf(elapsed, 0.01), "sp": sp, "id": fid, "pos": _bare(pos), "vy": snappedf(vy, 0.01), "ay": snappedf(ay, 0.1)})


func _audit_g26_cache(hab: Node, space: PhysicsDirectSpaceState3D) -> Dictionary:
	var cache: PackedFloat32Array = hab._rock_roof_cache
	var nx: int = int(hab.ROOF_NX)
	var nz: int = int(hab.ROOF_NZ)
	var step: float = float(hab.ROOF_STEP)
	var x0: float = float(hab.ROOF_X0)
	var z0: float = float(hab.ROOF_Z0)
	var valid_cells := 0
	var max_diff := 0.0
	var checked := 0
	var stale_gt_5cm := 0
	var sample_mismatches: Array = []
	for idx in cache.size():
		if cache[idx] > -900.0:
			valid_cells += 1
			if valid_cells % 17 == 1 and checked < 80:
				var gx := idx % nx
				var gz := idx / nx
				var cx := x0 + float(gx) * step
				var cz := z0 + float(gz) * step
				var fresh := maxf(float(hab._sample_bed(cx, cz)), _fresh_rock_ray(space, cx, cz))
				var diff := absf(float(cache[idx]) - fresh)
				checked += 1
				max_diff = maxf(max_diff, diff)
				if diff > 0.05:
					stale_gt_5cm += 1
					if sample_mismatches.size() < 10:
						sample_mismatches.append({"cx": cx, "cz": cz, "cached": snappedf(float(cache[idx]), 0.003), "fresh": snappedf(fresh, 0.003), "diff": snappedf(diff, 0.003)})
	return {
		"arraySize": cache.size(),
		"bytes": cache.size() * 4,
		"kib": snappedf(float(cache.size() * 4) / 1024.0, 0.001),
		"reportedCachedCells": int(hab._rock_roof_cached_cells),
		"actualValidCells": valid_cells,
		"gridBoundsX": [x0, x0 + float(nx - 1) * step],
		"gridBoundsZ": [z0, z0 + float(nz - 1) * step],
		"checkedCells": checked,
		"maxFreshVsCachedDiffM": snappedf(max_diff, 0.004),
		"staleCellsGt5cm": stale_gt_5cm,
		"mismatches": sample_mismatches,
	}


func _check_outer_sea() -> Dictionary:
	var st: Dictionary = marine.status()
	var outer_actors := {}
	for id in st.actors:
		var a: Dictionary = st.actors[id]
		if a.kind == "dolphin" or a.kind == "whale":
			outer_actors[id] = {
				"kind": a.kind,
				"scale": a.scale,
				"rockFloorLimit": a.rockFloorLimit,
				"cycle": a.cycle,
				"xyz": a.xyz,
			}
	return {
		"outerActorCount": outer_actors.size(),
		"outerActors": outer_actors,
		"outerUpdates": st.updates.outer,
	}
