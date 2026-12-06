extends "town_v3_route.gd"
## Targeted native input reproduction. A collision query is diagnostic only.

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	await _pause(1.0)
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	if app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	if not await _path([Vector2(-6.49, -1.15)], "inside_cottage"):
		await _complete(false)
		return
	if not app.worlds.is_front_door_open():
		await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 24)
		await _tap(KEY_E)
	if qa_mode == "reverse-seam-fixed":
		var lane: Dictionary = town.production.roads[0]
		var points: Array = lane.points.map(func(at): return Vector2(at[0], at[2]))
		var branch := points.slice(1, points.find(Vector2(-10.9, -11.1)) + 1)
		var outbound := await _path(HOME_APPROACH + branch, "outbound_regraded")
		branch.reverse()
		var inbound := outbound and await _path(branch.slice(1) + [HOME_APPROACH.back()], "reverse_regraded")
		await _aim_player_toward(pilot, cam, Vector3(-2.95, 3.5, -7.52), 24)
		await _snap("qa-reverse-seam")
		await _complete(inbound)
		return
	var approach := HOME_APPROACH + [Vector2(1.0, -8.55), Vector2(-3.5, -9.35),
		Vector2(-7.5, -10.2), Vector2(-10.9, -11.1)]
	if not await _path(approach, "outbound"):
		await _complete(false)
		return
	var goal := Vector2(1.0, -8.55)
	var passed := await _path([Vector2(-7.5, -10.2), Vector2(-3.5, -9.35), goal], "reverse_original")
	if not passed:
		await _aim_player_toward(pilot, cam, Vector3(goal.x, cam.global_position.y, goal.y), 28)
		var start: Vector3 = pilot.global_position
		var hit := KinematicCollision3D.new()
		var toward := (Vector3(goal.x, start.y, goal.y) - start).normalized()
		var obstructed: bool = pilot.test_move(pilot.global_transform, toward * 0.55, hit)
		var diagnostic := {"stage": "fixed_heading_reverse", "start": str(start),
			"forward": str(-pilot.global_basis.z), "obstructed": obstructed}
		if obstructed:
			diagnostic["collider"] = str(hit.get_collider().get_path())
			diagnostic["normal"] = str(hit.get_normal())
			diagnostic["point"] = str(hit.get_position())
		await _hold(KEY_W, minf(1.4, start.distance_to(Vector3(goal.x, start.y, goal.y)) / 2.7))
		var finish: Vector3 = pilot.global_position
		passed = Vector2(finish.x, finish.z).distance_to(goal) < 0.55
		diagnostic.merge({"end": str(finish), "movementM": start.distance_to(finish), "ok": passed})
		steps.append(diagnostic)
	await _snap("qa-reverse-seam")
	await _complete(passed)
