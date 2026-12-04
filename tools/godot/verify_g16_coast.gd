extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		var p = host.player
		var reef = host.worlds.reef_water
		var coast = reef.coast
		p.apply_pose_dict({"pos":[38,-1,10],"yaw":-PI/2},Vector3.ZERO)
		await _hold_key_sec(KEY_CTRL,0.66)
		await get_tree().create_timer(.45).timeout
		await _shot("shallow")
		await _aim_player_via_mouse_motion(Vector3(38.5,-2.85,10.7),6)
		await _shot("conch")
		await _tap_key(KEY_E)
		await _tap_key(KEY_E)
		_mark("catch_once",host.inventory.get_count("reef_conch")==1 and host.foraging.pickup_sfx.stream==host.foraging.water_sound)
		var first: Array = coast.active.keys()
		for point in [Vector3(40,-1.4,32),Vector3(54,-18,55),Vector3(56,-18,97),Vector3(48,-10,40),Vector3(38,-1.4,18)]:
			var ok := await _move_in_column(point,24,1.2)
			var key := str(int(point.z))
			_mark(key,ok)
			evidence[key].merge({"active":coast.active.keys(),"loads":coast.loads,"releases":coast.releases,
				"waits":coast.waits,"failed":coast.failed.duplicate(),"bed":reef.sample_bottom(p.global_position,p.get_world_3d().direct_space_state)})
			if point.z==55 or not ok:
				await _shot("crossing")
			if not ok:
				break
		evidence["initial"]=first
		evidence["inventory_after"]=host.inventory.get_count("reef_conch")
		finished.emit(evidence)

func _smoke() -> void:
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g16_coast",game)
	evidence["route"] = await route.finished
	route.queue_free()
