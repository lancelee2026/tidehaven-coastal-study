extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)
	const SCALLOP := "reef_canyon_scallop_sand_pocket_01"

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		if not await _depart() or not await _enter_water():
			finished.emit(evidence)
			return
		await _walk(Vector3(36.0, 0, 10.1), 0.45, 19.0)
		await _hold_key_sec(KEY_CTRL, .53)
		_mark("dived", host.player.water_mode == host.player.WaterMode.SUBMERGED)
		var reef = host.worlds.reef_water
		var school: Dictionary = reef.marine_life.schools[0]
		var fish: MeshInstance3D = school.fish[0]
		await _move_in_column(Vector3(37.9,-1.28,9.5),8.0,0.53)
		var first := fish.global_position
		var stroke_before := fish.get_blend_shape_value(0)
		for i in 3:
			await _aim_player_via_mouse_motion(fish.global_position, 7)
			await get_tree().create_timer(.25).timeout
		await _shot("shoal")
		evidence["shoal"] = {"visible":school.node.is_visible_in_tree(),"fish":school.fish.size(),
			"route_points":school.route.size(),"distance_m":first.distance_to(fish.global_position),
			"before_morph":stroke_before,"after_morph":fish.get_blend_shape_value(0)}
		var specimen: Dictionary = {}
		for rec: Dictionary in host.foraging.forage_nodes:
			if rec.id == SCALLOP:
				specimen = rec
				break
		if specimen.is_empty():
			finished.emit(evidence)
			return
		var animal: Node3D = specimen.node.get_child(0)
		var target: Vector3 = specimen.pos
		await _move_in_column(target + Vector3(-.62, .58, .14), 8.0, .35)
		await _aim_player_via_mouse_motion(target + Vector3.UP * float(specimen.aim_height), 7)
		await get_tree().create_timer(.45).timeout
		await _shot("bivalve")
		evidence["bivalve"] = {"before_collection_present":specimen.node.visible,
			"distance":host.player.camera.global_position.distance_to(target), "closed_angle_rad":animal.valve.rotation.x}
		await _tap_key(KEY_E)
		var value: int = host.inventory.get_total_shell_value()
		_mark("new_stable_resource_collected", host.inventory.get_count("reef_scallop") == 1 and host.inventory.collected_forage.has(SCALLOP))
		evidence["renewable_record"] = host.inventory.renewable.get(SCALLOP, {}).duplicate()
		await _tap_key(KEY_E)
		_mark("duplicate_rejected", host.inventory.get_total_shell_value() == value)
		await _hold_key_sec(KEY_SPACE, 2.6)
		_mark("resurfaced", host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)
		await _walk(Vector3(9.5,0,10.1),0.42,22.0)
		await _walk(Vector3(3.0,0,10.2),0.48,8.0)
		_mark("returned_to_land", host.player.water_mode == host.player.WaterMode.LAND)
		await _aim_player_via_mouse_motion(Vector3(-5.0,2.3,0.0),6)
		await _shot("returned-to-land")
		await _tap_key(KEY_F5)
		_mark("saved",FileAccess.file_exists(host.session_path))
		finished.emit(evidence)


func _smoke() -> void:
	await _record("render")
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g15_reef", game)
	evidence["input_route"] = await route.finished
	route.queue_free()
