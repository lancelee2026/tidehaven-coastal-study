extends "life_runner.gd"
## Scoped R01-E F9 driver. No actor position, target, or collision is injected.

func _restore_slice() -> void:
	var slot: String = app.session_path
	var input := _fixture_json(slot)
	var input_sha := FileAccess.get_sha256(slot)
	var backup_sha := FileAccess.get_sha256(slot + ".bak") if FileAccess.file_exists(slot + ".bak") else ""
	var poses: Dictionary = input.get("residentLife", {}).get("poses", {})
	checks.correctInput = not input_sha.is_empty() and input_sha == _arg("--pose-input-sha", "") and input.get("residentSchedule") == "g32" and input.get("townLayout") == "g23-r01-v1" and int(input.get("residentLife", {}).get("version", 0)) == 3 and CURATED.all(func(id): return poses.has(id))
	if not checks.correctInput:
		return
	var traces: Array = []
	var rows := {}
	set_meta("r01_pose_observer", func(event: Dictionary): traces.append(event))
	_set_marker("r01e_f9")
	for id in CURATED:
		var actor := _actor(id)
		var original: Dictionary = poses[id]
		var feet := _point(original.at)
		var fallback: Vector3 = app.worlds.town.restore_ground_pose(feet)
		rows[id] = {"disk": original, "schedule": input.residentLife.schedules.get(id, {}),
			"legacyCorrection": _exact(fallback), "legacyCorrectionDelta": _exact(fallback - feet),
			"legacyLot": _lot_at(feet), "savedGeometry": _geometry_at(actor, feet)}
	var before_frame := Engine.get_physics_frames()
	var before_us := Time.get_ticks_usec()
	_key(KEY_F9, true)
	Input.flush_buffered_events()
	var returned_us := Time.get_ticks_usec()
	checks.trueF9Synchronous = app.life_ui.toast_label.text.contains("已恢复") and Engine.get_physics_frames() == before_frame
	for id in CURATED:
		var actor := _actor(id)
		var original: Dictionary = poses[id]
		var geometry := _geometry_at(actor, actor.global_position)
		var row: Dictionary = rows[id]
		row["p0"] = _actor_sample(actor)
		row["p0Geometry"] = geometry
		row["p0HorizontalErrorM"] = _xz_distance(actor.global_position, _point(original.at))
		row["p0SavedHeightErrorM"] = absf(actor.global_position.y - float(original.at[1]))
		row["p0SupportGapM"] = absf(actor.global_position.y - float(geometry.supportAt[1])) if geometry.supported else null
		row["p0YawErrorRad"] = absf(wrapf(actor.rotation.y - float(original.yaw), -PI, PI))
		row["p0PhysicsFrame"] = Engine.get_physics_frames()
		checks["p0_" + id] = checks.trueF9Synchronous and row.p0HorizontalErrorM <= .10 and row.p0YawErrorRad <= .26 and row.p0SavedHeightErrorM <= .10 and geometry.supported and geometry.unoccupied
		checks["state_" + id] = int(actor.phase) == int(original.phase) and int(actor.target) == int(original.target) and actor._stop().id == original.point and absf(actor.dwell - float(original.dwell)) <= .001
		row["postPhysics"] = []
	_key(KEY_F9, false)
	Input.flush_buffered_events()
	for i in 4:
		await physics_frame
		var tick := Engine.get_physics_frames()
		for id in CURATED:
			var actor := _actor(id)
			var row: Dictionary = rows[id]
			if tick <= int(row.p0PhysicsFrame):
				continue
			var samples: Array = row.postPhysics
			var previous: Dictionary = row.p0 if samples.is_empty() else samples.back()
			var frame := _actor_sample(actor)
			frame["floor"] = actor.is_on_floor()
			frame["previousPhysicsFrame"] = previous.physicsFrame
			frame["stepXZ"] = _xz_distance(_point(previous.at), actor.global_position)
			frame["slide"] = _slide_hits(actor)
			samples.append(frame)
	remove_meta("r01_pose_observer")
	_data["restoreEvidence"] = {"inputSha256": input_sha, "syncF9Usec": returned_us - before_us,
		"physicsFrameAtInput": before_frame, "physicsTPS": Engine.physics_ticks_per_second,
		"restoreCallAndSolverTrace": traces, "actors": rows}
	_write_report()
	var fisher := _actor("bay_fisher")
	var expected_goal: Vector3 = fisher.route[5]
	var previous: Vector3 = fisher.global_position
	var previous_ms := Time.get_ticks_msec()
	var start_gap := _xz_distance(previous, expected_goal)
	var samples: Array = []
	var enable_new_f5: bool = OS.get_cmdline_user_args().has("--pose-save-copy")
	var fresh_saved := false
	var continuous := true
	var deadline := previous_ms + 14000
	while Time.get_ticks_msec() < deadline and _stop.is_empty():
		await _pause(.18)
		var now := Time.get_ticks_msec()
		var dt := (now - previous_ms) / 1000.0
		var step := _xz_distance(fisher.global_position, previous)
		var gap := _xz_distance(fisher.global_position, expected_goal)
		continuous = continuous and step <= 1.18 * dt + .08
		samples.append({"dt": dt, "stepM": step, "goalGapM": gap, "actor": _actor_sample(fisher), "grounded": fisher.is_on_floor()})
		previous = fisher.global_position
		previous_ms = now
		if enable_new_f5 and not fresh_saved and checks.p0_bay_fisher and gap >= .55 and start_gap - gap >= .15 and fisher.state == "travel":
			fresh_saved = _save_traveller_copy(slot, fisher)
		if gap <= .32 and fisher.is_on_floor() and fisher.state == "work":
			break
	if enable_new_f5:
		checks.freshF5WhileMoving = fresh_saved
	checks.fisherResumedOriginalLeg = int(poses.bay_fisher.target) == 5 and rows.bay_fisher.p0.goal == 5 and rows.bay_fisher.p0.state == "travel" and rows.bay_fisher.p0.dwell == 0.0 and start_gap - _xz_distance(fisher.global_position, expected_goal) > .12
	checks.fisherArrivedGrounded = _xz_distance(fisher.global_position, expected_goal) <= .32 and fisher.is_on_floor() and fisher.state == "work"
	checks.boundedFisherSteps = continuous and not samples.is_empty()
	checks.boundedFirstPhysics = CURATED.all(func(id): return _first_steps_bounded(rows[id]))
	checks.diskUnchanged = FileAccess.get_sha256(slot) == input_sha and (FileAccess.get_sha256(slot + ".bak") if FileAccess.file_exists(slot + ".bak") else "") == backup_sha and not FileAccess.file_exists(slot + ".corrupt")
	var stacks: Dictionary = input.inventory.stacks
	checks.inventory = stacks.size() == app.inventory.stacks.size() and stacks.keys().all(func(id): return int(stacks[id]) == app.inventory.get_count(id))
	var saved_items: Array = input.get("placedByWorld", {}).get("town", [])
	var mounted_items: Array = app.luminaires.serialize().get("items", [])
	checks.furniture = mounted_items.size() == saved_items.size() and saved_items.all(func(item):
		return mounted_items.any(func(placed): return _same_placed_item(placed, item)))
	checks.catBowls = app.cat_companion.bowl_portions == input.cat.bowlPortions
	checks.priorRelationships = app.residents.relationships == input.residentLife.relationships
	checks.priorFactsAndTasks = input.residentLife.story.facts.keys().all(func(id): return app.residents.story.facts.has(id)) and app.residents.progress == input.residentLife.quests
	var ship: Dictionary = input.worldStates.town.get("coastalBoat", {})
	var bike: Dictionary = input.worldStates.town.get("coastalBicycle", {})
	var current_boat: Dictionary = boat.snapshot()
	var current_bike: Dictionary = app.worlds.town.bicycle.snapshot()
	checks.transport = _slot_xz_delta(ship.xz, current_boat.xz) < .02 and _slot_xz_delta(bike.xz, current_bike.xz) < .02 and ship.cargo.keys().size() == current_boat.cargo.keys().size() and ship.cargo.keys().all(func(id): return int(ship.cargo[id]) == int(current_boat.cargo.get(id, -1)))
	if fisher.has_method("_supported_restore_feet"):
		var live: Vector3 = fisher.global_position
		var airborne := live + Vector3.UP * 4.0
		var unknown: Vector3 = fisher._recover_current_layout_feet(airborne)
		checks.airbornePosRefusesLocalRecovery = not unknown.is_finite() and fisher.global_position == live
		_data.restoreEvidence["unsupportedProbe"] = {"label": "read-only unsupported candidate, 4 m above actor", "at": _exact(airborne), "accepted": unknown.is_finite()}
	_data.restoreEvidence["fisherWalk"] = {"targetAt": _exact(expected_goal), "startGapM": start_gap, "samples": samples}
	_write_report()

func _actor_sample(actor: CharacterBody3D) -> Dictionary:
	return {"at": _exact(actor.global_position), "local": _exact(actor.position), "yaw": actor.rotation.y,
		"target": actor.target, "goal": actor.walk_goal, "phase": actor.phase, "point": actor._stop().get("id", ""),
		"dwell": actor.dwell, "state": actor.state, "velocity": _exact(actor.velocity),
		"physicsFrame": Engine.get_physics_frames()}

func _geometry_at(actor: CharacterBody3D, feet: Vector3) -> Dictionary:
	var space := actor.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * .1, feet - Vector3.UP * .1, 1, [actor.get_rid()])
	var hit := space.intersect_ray(ray)
	var shape := actor.get_child(0) as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.transform = Transform3D(actor.global_basis, feet + actor.global_basis * shape.position + Vector3.UP * .01)
	query.collision_mask = actor.collision_mask
	query.exclude = [actor.get_rid()]
	var contacts: Array = []
	for result in space.intersect_shape(query, 8):
		contacts.append(str(result.collider.name))
	return {"supported": not hit.is_empty() and hit.normal.y >= cos(actor.floor_max_angle) and absf(feet.y - hit.position.y) <= .10,
		"supportAt": _exact(hit.position) if not hit.is_empty() else null, "supportNormal": _exact(hit.normal) if not hit.is_empty() else null,
		"supportBody": str(hit.collider.name) if not hit.is_empty() else "", "capsuleOverlaps": contacts, "unoccupied": contacts.is_empty()}

func _first_steps_bounded(row: Dictionary) -> bool:
	var samples: Array = row.postPhysics
	return samples.size() >= 3 and samples.all(func(step):
		return step.stepXZ <= 1.18 * float(step.physicsFrame - step.previousPhysicsFrame) / Engine.physics_ticks_per_second + .08)

func _slide_hits(actor: CharacterBody3D) -> Array:
	var hits: Array = []
	for i in actor.get_slide_collision_count():
		var collision := actor.get_slide_collision(i)
		var collider := collision.get_collider()
		hits.append({"collider": str(collider.name) if collider is Node else "", "normal": _exact(collision.get_normal()),
			"depth": collision.get_depth()})
	return hits

func _lot_at(feet: Vector3) -> Dictionary:
	for id in app.worlds.town.production_buildings:
		var record: Dictionary = app.worlds.town.production_buildings[id]
		var local: Vector3 = record.node.to_local(feet)
		var w: float = float(record.spec.size[0]) * .5
		var d: float = float(record.spec.size[1]) * .5
		if absf(local.x) <= w + .22 and absf(local.z) <= d + .22 and local.y <= float(record.spec.wallHeight):
			return {"id": id, "local": _exact(local), "halfSizeXZ": [w, d], "insideInset": record.spec.get("interior", false) and absf(local.x) < w - .38 and absf(local.z) < d - .38}
	return {}

func _xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _exact(at: Vector3) -> Array:
	return [at.x, at.y, at.z]

func _slot_xz_delta(a: Array, b: Array) -> float:
	return Vector2(float(a[0]) - float(b[0]), float(a[1]) - float(b[1])).length()

func _same_placed_item(placed: Dictionary, item: Dictionary) -> bool:
	return (placed.instanceId == item.instanceId and placed.assetId == item.assetId
		and _point(placed.at).distance_to(_point(item.at)) < .002 and absf(float(placed.yaw) - float(item.yaw)) < .002)

func _save_traveller_copy(original_slot: String, fisher: CharacterBody3D) -> bool:
	var path := _thermal_dir.path_join("fresh_slot.json")
	if FileAccess.file_exists(path):
		return false
	var before := _actor_sample(fisher)
	app.session_path = path
	_key(KEY_F5, true)
	Input.flush_buffered_events()
	_key(KEY_F5, false)
	Input.flush_buffered_events()
	app.session_path = original_slot
	var written := _fixture_json(path)
	var resident: Dictionary = written.get("residentLife", {}).get("poses", {}).get("bay_fisher", {})
	var valid: bool = (written.get("residentSchedule") == "g32" and app.validate_save_payload(written).get("valid", false)
		and int(written.get("residentLife", {}).get("version", 0)) == 3
		and int(resident.get("target", -1)) == 5 and float(resident.get("dwell", -1.0)) == 0.0
		and _point(resident.at).distance_to(_point(before.at)) <= .001)
	_data.restoreEvidence["freshSave"] = {"sha256": FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "",
		"beforeF5": before, "savedFisher": resident, "validatedFile": valid,
		"input": "native F5 while walking after original F9; separate isolated output slot"}
	return valid
