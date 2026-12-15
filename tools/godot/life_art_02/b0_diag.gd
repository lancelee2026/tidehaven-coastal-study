extends "../life_art_01/marine.gd"
## TE-LIFE-ART-02 B0/B2 real-player-camera behavior & 3D envelope collision diagnostic.

const TURTLE_VANTAGE_EYE := Vector3(41.2, -1.65, 13.8)
const HERRING_NEAR_EYE := Vector3(69.05, -25.95, 60.52)
const HERRING_MID_EYE := Vector3(70.18, -25.78, 60.58)
const REEF_CLIP_EYE := Vector3(44.2, -1.35, 9.6)
const REEF_CLIP_LOOK := Vector3(50.8, -2.10, 11.4)

var _rec_active := false
var _rec_label := ""
var _rec_count := 0
var _rec_last_ms := 0
var _rec_interval_ms := 83 # ~12 fps at 1280x720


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
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	_data["audit"] = observations
	_data["materials"] = material_defs
	_data["meshes"] = mesh_defs
	var tag := _arg("--la02-tag", "before")
	_data["tag"] = tag

	var only := _arg("--la02-only", "all")
	if only == "flags":
		await _survey_move(HERRING_NEAR_EYE, HOLD_CENTER)
		await _pause(1.2)
		var g28_s: Dictionary = hold.get_status()
		var h0: Node3D = hold._fish_agents[0].node if not hold._fish_agents.is_empty() else null
		var m0 := _find_herring_mesh(h0) if h0 != null else null
		var bs := [m0.get_blend_shape_value(0), m0.get_blend_shape_value(1)] if (m0 != null and m0.get_blend_shape_count() >= 2) else []
		await _survey_move(TURTLE_VANTAGE_EYE, Vector3(45.5, -2.5, 11.5))
		await _pause(1.2)
		var la01_b: Dictionary = app.worlds.sea_art_a03.get("life_art_01_bound") if app.worlds.sea_art_a03 != null else {}
		_data["flagCheck"] = {
			"g34cEnabled": app.g34c_enabled,
			"lifeArt01Bound": la01_b,
			"lifeArt02Enabled": app.life_art_02_enabled,
			"g28": g28_s,
			"herring0Blend": bs,
			"g25": app.worlds.sea_life.get_status(),
			"g26": app.worlds.reef_habitat.get_status(),
			"g34b": marine.status() if marine != null else {},
		}
		_write_report()
		return
	if only == "all" or only == "wreck":
		await _diag_wreck_herring(tag)
	if only == "all" or only == "reef":
		await _diag_reef_turtles_and_fish(tag)
	_data["moduleStatusEnd"] = {
		"g28": hold.get_status(),
		"g25": app.worlds.sea_life.get_status(),
		"g26": app.worlds.reef_habitat.get_status(),
		"g34b": marine.status() if marine != null else {},
	}
	_write_report()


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


func _camera_meta(mode: String) -> Dictionary:
	var env: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	return {
		"mode": mode,
		"actualPlayerCamera": root.get_camera_3d() == pilot.camera,
		"underwaterEnv": cam.environment == reef.underwater_env,
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"fov": cam.fov,
		"weather": app.lighting.current_weather,
		"exposure": env.tonemap_exposure,
		"solar": stream._solar,
		"depth": maxf(0.0, reef.waterline() - cam.global_position.y),
		"torch": pilot.held_torch_on,
	}


func _find_herring_mesh(root_n: Node) -> MeshInstance3D:
	if root_n is MeshInstance3D:
		return root_n as MeshInstance3D
	var found := root_n.find_child("PacificHerring", true, false) as MeshInstance3D
	if found != null:
		return found
	for ch in root_n.find_children("*", "MeshInstance3D", true, false):
		return ch as MeshInstance3D
	return null


func _probe_box_hits(space: PhysicsDirectSpaceState3D, xf: Transform3D, bounds: AABB, margin: Vector3, mask := 1 | 2 | 16) -> Array:
	var box := BoxShape3D.new()
	var sc := xf.basis.get_scale().abs()
	box.size = bounds.size * sc + margin * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(xf.basis.orthonormalized(), xf * bounds.get_center())
	q.collision_mask = mask
	q.collide_with_areas = false
	q.exclude = [pilot.get_rid()]
	var hits := space.intersect_shape(q, 8)
	var out := []
	for h in hits:
		var col: Object = h.collider
		var cname := String(col.name) if col != null else "unknown"
		var clayer := int(col.collision_layer) if (col is CollisionObject3D) else -1
		out.append({"name": cname, "layer": clayer})
	return out


func _diag_wreck_herring(tag: String) -> void:
	_set_marker("la02_b0_wreck_herring_" + tag)
	await _survey_move(HERRING_MID_EYE, HOLD_CENTER)
	await _pause(0.4)
	_collect_phase("wreck-" + tag)

	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var samples := []
	var prev_pos := {}
	var prev_ms := 0
	var fish_meshes := []
	var fish_bounds := []
	for i in hold._fish_agents.size():
		var mi := _find_herring_mesh(hold._fish_agents[i].node)
		fish_meshes.append(mi)
		fish_bounds.append(mi.mesh.get_aabb() if (mi != null and mi.mesh != null) else AABB(Vector3(-0.5, -0.1, -0.06), Vector3(1.0, 0.2, 0.12)))

	var cam_mid := _camera_meta("REAL_PLAYER_CAMERA_DIAGNOSTIC_FIXED_VANTAGE_WRECK_MID")
	_start_clip("wreck_herring_" + tag, 83)
	var start_ms := Time.get_ticks_msec()
	var dur_s := 13.0
	while float(Time.get_ticks_msec() - start_ms) < dur_s * 1000.0 and _stop.is_empty():
		var now_ms := Time.get_ticks_msec()
		var dt := float(now_ms - prev_ms) / 1000.0 if prev_ms > 0 else 0.0
		var row_fish := []
		for i in hold._fish_agents.size():
			var rec: Dictionary = hold._fish_agents[i]
			var n: Node3D = rec.node
			var mi: MeshInstance3D = fish_meshes[i]
			var gp: Vector3 = n.global_position
			var vel := Vector3.ZERO
			if prev_pos.has(i) and dt > 0.001:
				vel = (gp - (prev_pos[i] as Vector3)) / dt
			prev_pos[i] = gp
			var spd := vel.length()
			# pacific-herring.glb head is local +X
			var fwd := n.global_basis.x.normalized()
			var up_v := n.global_basis.y.normalized()
			var right_v := n.global_basis.z.normalized()
			var align_deg := -1.0
			if spd > 0.02:
				align_deg = rad_to_deg(acos(clampf(fwd.dot(vel.normalized()), -1.0, 1.0)))
			var bs := [0.0, 0.0]
			if mi != null and mi.get_blend_shape_count() >= 2:
				bs = [snappedf(mi.get_blend_shape_value(0), 0.001), snappedf(mi.get_blend_shape_value(1), 0.001)]
			var hits := _probe_box_hits(space, mi.global_transform if mi != null else n.global_transform, fish_bounds[i], Vector3(0.01, 0.01, 0.04))
			row_fish.append({
				"i": i,
				"wpos": _bare(gp),
				"lpos": _bare(n.position),
				"vel": _bare(vel),
				"speedMps": snappedf(spd, 0.001),
				"fwdX": _bare(fwd),
				"alignDeg": snappedf(align_deg, 0.1),
				"pitchDeg": snappedf(rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0))), 0.2),
				"rollDeg": snappedf(rad_to_deg(asin(clampf(right_v.y, -1.0, 1.0))), 0.2),
				"lrot": _bare(n.rotation),
				"blend": bs,
				"visible": n.is_visible_in_tree(),
				"inFrustum": cam.is_position_in_frustum(gp),
				"hits": hits,
			})
		samples.append({"tS": snappedf(float(now_ms - start_ms) / 1000.0, 0.001), "fish": row_fish})
		prev_ms = now_ms
		await _pause(0.09)

	var frames := _stop_clip()
	# Also take a crisp near still
	await _survey_move(HERRING_NEAR_EYE, HOLD_CENTER)
	var still_near := await _photo("wreck_herring_near_" + tag)
	_data["wreckHerring"] = {
		"cameraMid": cam_mid,
		"cameraNear": _camera_meta("REAL_PLAYER_CAMERA_DIAGNOSTIC_FIXED_VANTAGE_WRECK_NEAR"),
		"clipFrames": frames,
		"stillNear": still_near,
		"agentCount": hold._fish_agents.size(),
		"samples": samples,
	}
	_write_report()


func _diag_reef_turtles_and_fish(tag: String) -> void:
	_set_marker("la02_b0_reef_turtle_and_fish_" + tag)
	var sea: Node = app.worlds.sea_life
	var habitat: Node = app.worlds.reef_habitat

	# Move near shallow turtle's current position so it is clearly visible in real player.camera
	var t0: Node3D = sea._turtles[0].node
	await _survey_move(Vector3(41.5, -1.65, 11.0), Vector3(46.0, -1.8, 10.5))
	await _pause(0.6)
	_collect_phase("reef-" + tag)

	# Position real player camera at a clean vantage ~4.2m from turtle_0 looking at it, then keep fixed for 10s, then re-frame for another 12s (total 22s continuous telemetry)
	var tp0: Vector3 = t0.global_position
	var cam_eye := Vector3(clampf(tp0.x - 3.6, 31.0, 48.0), clampf(tp0.y + 0.35, -3.2, -0.75), clampf(tp0.z + 2.6, 4.0, 18.0))
	await _survey_move(cam_eye, tp0)

	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var turtle_bounds: AABB = t0.mesh.get_aabb()
	var tang_mesh: Mesh = habitat._tang_mmi.multimesh.mesh if habitat._tang_mmi != null else null
	var tang_bounds: AABB = tang_mesh.get_aabb() if tang_mesh != null else AABB(Vector3(-0.5, -0.25, -0.08), Vector3(1.0, 0.5, 0.16))
	var clown_mesh: Mesh = habitat._clown_mmi.multimesh.mesh if habitat._clown_mmi != null else null
	var clown_bounds: AABB = clown_mesh.get_aabb() if clown_mesh != null else AABB(Vector3(-0.5, -0.25, -0.1), Vector3(1.0, 0.5, 0.2))
	var rh_bounds: AABB = habitat._herring_nodes[0].mesh.get_aabb() if not habitat._herring_nodes.is_empty() else AABB(Vector3(-0.5, -0.1, -0.06), Vector3(1.0, 0.2, 0.12))

	# Also inspect G15 reef_life.gd visibility
	var legacy_schools_vis := 0
	if reef.marine_life != null:
		for s in reef.marine_life.schools:
			if s.node.is_visible_in_tree():
				legacy_schools_vis += 1

	var turtle_samples := []
	var obstacle_samples := []
	var prev_tpos := {}
	var prev_ms := 0

	var cam_turtle_start := _camera_meta("REAL_PLAYER_CAMERA_DIAGNOSTIC_TRACKING_TURTLE")
	_start_clip("reef_turtle_" + tag, 83)
	var start_ms := Time.get_ticks_msec()
	var dur_s := 22.0
	var reef_clip_started := false

	while float(Time.get_ticks_msec() - start_ms) < dur_s * 1000.0 and _stop.is_empty():
		var now_ms := Time.get_ticks_msec()
		var elapsed := float(now_ms - start_ms) / 1000.0
		var dt := float(now_ms - prev_ms) / 1000.0 if prev_ms > 0 else 0.0

		# Gently aim player camera toward turtle_shallow_cruiser while keeping camera position stationary
		# so any turtle seesaw pitch/roll is visually unmistakable against static reef background!
		var tp: Vector3 = t0.global_position
		if elapsed < 16.0:
			var dist_t := cam.global_position.distance_to(tp)
			if dist_t > 8.5 or dist_t < 1.8:
				var new_eye := Vector3(clampf(tp.x - 3.6, 30.0, 50.0), clampf(tp.y + 0.30, -3.2, -0.75), clampf(tp.z + 2.6, 3.5, 19.0))
				pilot.place_at_look(new_eye, tp, 0.66)
			else:
				pilot.place_at_look(cam.global_position, tp, 0.66)
		elif not reef_clip_started:
			# Switch last 6s clip to dropoff reef rock/fish vantage for OP-16 visual evidence
			reef_clip_started = true
			var tframes := _stop_clip()
			_data["turtleClipFrames"] = tframes
			pilot.place_at_look(REEF_CLIP_EYE, REEF_CLIP_LOOK, 0.66)
			_data["reefFishClipCam"] = _camera_meta("REAL_PLAYER_CAMERA_DIAGNOSTIC_FIXED_VANTAGE_REEF_DROPOFF")
			_start_clip("reef_fish_" + tag, 83)

		# 1. Sample BOTH turtles
		var t_rows := []
		for ti in sea._turtles.size():
			var rec: Dictionary = sea._turtles[ti]
			var tn: MeshInstance3D = rec.node
			var gp := tn.global_position
			var vel := Vector3.ZERO
			if prev_tpos.has(ti) and dt > 0.001:
				vel = (gp - (prev_tpos[ti] as Vector3)) / dt
			prev_tpos[ti] = gp
			var spd := vel.length()
			var fwd := tn.global_basis.x.normalized()
			var right_v := tn.global_basis.z.normalized()
			var align_deg := rad_to_deg(acos(clampf(fwd.dot(vel.normalized()), -1.0, 1.0))) if spd > 0.02 else -1.0
			var thits := _probe_box_hits(space, tn.global_transform, turtle_bounds, Vector3(0.05, 0.14, 0.08))
			t_rows.append({
				"id": rec.id,
				"pos": _bare(gp),
				"vel": _bare(vel),
				"speedMps": snappedf(spd, 0.001),
				"fwdX": _bare(fwd),
				"alignDeg": snappedf(align_deg, 0.1),
				"pitchDeg": snappedf(rad_to_deg(asin(clampf(fwd.y, -1.0, 1.0))), 0.2),
				"rollDeg": snappedf(rad_to_deg(asin(clampf(right_v.y, -1.0, 1.0))), 0.2),
				"rot": _bare(tn.rotation),
				"cycle": snappedf(float(rec.last_cycle), 0.002),
				"bedClearM": snappedf(float(rec.last_bed_clear), 0.002),
				"surfClearM": snappedf(float(rec.last_surf_clear), 0.002),
				"visible": tn.is_visible_in_tree(),
				"inFrustum": cam.is_position_in_frustum(gp),
				"hits": thits,
			})
		turtle_samples.append({"tS": snappedf(elapsed, 0.001), "turtles": t_rows})

		# 2. Sample ALL near-reef fish 3D envelopes + center raycast probe
		var hit_events := []
		# 2a. Blue Tangs (MultiMesh, 21 fish)
		if habitat._tang_mmi != null and habitat._tang_mmi.multimesh != null:
			var tmm: MultiMesh = habitat._tang_mmi.multimesh
			var base_xf: Transform3D = habitat._tang_mmi.global_transform
			for i in tmm.instance_count:
				var xf := base_xf * tmm.get_instance_transform(i)
				var sc_len := xf.basis.x.length()
				var hits := _probe_box_hits(space, xf, tang_bounds, Vector3(0.01, 0.01, 0.21 * sc_len * 0.5))
				var ray_bed: float = reef.sample_bottom(xf.origin, space)
				if not hits.is_empty() or xf.origin.y < ray_bed + 0.05:
					hit_events.append({
						"species": "blue_tang",
						"school": habitat._tang_fish[i].school,
						"idx": i,
						"pos": _bare(xf.origin),
						"rayBedY": snappedf(ray_bed, 0.003),
						"aboveRayM": snappedf(xf.origin.y - ray_bed, 0.003),
						"hits": hits,
						"inFrustum": cam.is_position_in_frustum(xf.origin),
					})

		# 2b. Clownfish (MultiMesh, 6 fish)
		if habitat._clown_mmi != null and habitat._clown_mmi.multimesh != null:
			var cmm: MultiMesh = habitat._clown_mmi.multimesh
			var c_xf: Transform3D = habitat._clown_mmi.global_transform
			for i in cmm.instance_count:
				var xf := c_xf * cmm.get_instance_transform(i)
				var sc_len := xf.basis.x.length()
				var hits := _probe_box_hits(space, xf, clown_bounds, Vector3(0.01, 0.01, 0.24 * sc_len * 0.5))
				var ray_bed: float = reef.sample_bottom(xf.origin, space)
				if not hits.is_empty() or xf.origin.y < ray_bed + 0.05:
					hit_events.append({
						"species": "clownfish",
						"cluster": habitat._clown_fish[i].cluster,
						"idx": i,
						"pos": _bare(xf.origin),
						"rayBedY": snappedf(ray_bed, 0.003),
						"aboveRayM": snappedf(xf.origin.y - ray_bed, 0.003),
						"hits": hits,
						"inFrustum": cam.is_position_in_frustum(xf.origin),
					})

		# 2c. G26 Dropoff Herring (12 MeshInstance3D)
		for i in habitat._herring_nodes.size():
			var mi: MeshInstance3D = habitat._herring_nodes[i]
			var xf := mi.global_transform
			var sc_len := xf.basis.x.length()
			var hits := _probe_box_hits(space, xf, rh_bounds, Vector3(0.01, 0.01, 0.20 * sc_len * 0.5))
			var ray_bed: float = reef.sample_bottom(xf.origin, space)
			if not hits.is_empty() or xf.origin.y < ray_bed + 0.05:
				hit_events.append({
					"species": "dropoff_herring",
					"idx": i,
					"pos": _bare(xf.origin),
					"rayBedY": snappedf(ray_bed, 0.003),
					"aboveRayM": snappedf(xf.origin.y - ray_bed, 0.003),
					"hits": hits,
					"inFrustum": cam.is_position_in_frustum(xf.origin),
				})

		# 2d. G34-B Copperband Butterflyfish (4 MeshInstance3D)
		for id in marine.actors:
			var a: Dictionary = marine.actors[id]
			if a.kind != "butterfly":
				continue
			var mi: MeshInstance3D = a.node
			var b_aabb := mi.mesh.get_aabb()
			var sc_len := mi.global_basis.x.length()
			var hits := _probe_box_hits(space, mi.global_transform, b_aabb, Vector3(0.01, 0.01, 0.11 * sc_len * 0.5))
			var ray_bed: float = reef.sample_bottom(mi.global_position, space)
			if not hits.is_empty() or mi.global_position.y < ray_bed + 0.05:
				hit_events.append({
					"species": "butterfly",
					"id": id,
					"pos": _bare(mi.global_position),
					"rayBedY": snappedf(ray_bed, 0.003),
					"aboveRayM": snappedf(mi.global_position.y - ray_bed, 0.003),
					"rockFloorLimit": a.minY if a.minY != INF else null,
					"hits": hits,
					"inFrustum": cam.is_position_in_frustum(mi.global_position),
				})

		obstacle_samples.append({"tS": snappedf(elapsed, 0.001), "events": hit_events})
		prev_ms = now_ms
		await _pause(0.10)

	var rframes := _stop_clip()
	_data["reefFishClipFrames"] = rframes
	_data["reefTurtles"] = {
		"cameraStart": cam_turtle_start,
		"turtleCount": sea._turtles.size(),
		"samples": turtle_samples,
	}
	_data["reefObstacles"] = {
		"tangCount": habitat._tang_fish.size(),
		"clownCount": habitat._clown_fish.size(),
		"dropoffHerringCount": habitat._herring_nodes.size(),
		"butterflyCount": 4,
		"legacyG15SchoolsVisible": legacy_schools_vis,
		"sampleTicks": obstacle_samples.size(),
		"samples": obstacle_samples,
	}
	_write_report()
