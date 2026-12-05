extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)
	const CATCH := "reef_coast_s2_0_wreck_conch"
	const FACT := "arrive:coast_wreck_point_reyes"

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		if not await _depart() or not await _enter_water():
			finished.emit(evidence)
			return
		await _walk(Vector3(37,0,10.1),.48,15)
		await _hold_key_sec(KEY_CTRL,.62)
		for point in [Vector3(38,-1.4,32),Vector3(36.5,-9,45),Vector3(54,-16,51),Vector3(62,-21.4,51)]:
			if not _mark("waypoint_"+str(point),await _move_in_column(point,18,1.0)):
				finished.emit(evidence)
				return
		await _aim_player_via_mouse_motion(Vector3(64,-24.0,60),8)
		await _shot("wreck")
		_mark("initial_discovery",host.residents.story.facts.has(FACT))
		var reef = host.worlds.reef_water
		var sector: Node3D = reef.coast.active["s2_0"].node
		var instance := sector.get_instance_id()
		var q := PhysicsRayQueryParameters3D.create(Vector3(64,-14,60),Vector3(64,-38,60),1)
		var hull_hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(q)
		if not hull_hit.is_empty():
			evidence["hull_hit"] = {"body":str(hull_hit.collider.get_parent().name),"at":str(hull_hit.position)}
		var rec: Dictionary = _resource()
		var target: Vector3 = rec.pos
		await _move_in_column(target+Vector3(-.64,.66,-.45),7,.55)
		await _aim_player_via_mouse_motion(target+Vector3.UP*float(rec.aim_height),8)
		await _shot("conch")
		await _tap_key(KEY_E)
		await _tap_key(KEY_E)
		_mark("caught_once",host.inventory.get_count("reef_conch")==1)
		evidence["initial_resource"] = host.inventory.renewable.get(CATCH,{}).duplicate()
		await _tap_key(KEY_F5)
		if FileAccess.file_exists(host.session_path):
			DirAccess.copy_absolute(host.session_path,district.path_join("offshore.json"))
		await _move_in_column(Vector3(52,-16,46),10,1.2)
		await _hold_key_sec(KEY_SPACE,7.6)
		await _walk(Vector3(37,0,25),.9,12)
		await _walk(Vector3(9.5,0,10.1),.55,16)
		await _walk(Vector3(3,0,10.2),.49,8)
		_mark("shore",host.player.water_mode==host.player.WaterMode.LAND)
		_mark("unregistered",_resource().is_empty() and not reef.coast.active.has("s2_0"))
		await _shot("shore")
		evidence["sector_instance"] = instance
		evidence["state_at_shore"] = host.inventory.renewable.get(CATCH,{}).duplicate()
		finished.emit(evidence)

	func _resource() -> Dictionary:
		for rec in host.foraging.forage_nodes:
			if rec.id == CATCH:
				return rec
		return {}

func _smoke() -> void:
	evidence["pid"] = OS.get_process_id()
	if "--g17-restart" in OS.get_cmdline_user_args():
		await _tap(KEY_F9)
		await _settle(2.0)
		var inv: Dictionary = game.inventory.serialize()
		var reef = game.worlds.reef_water
		evidence["reload"] = {"feet":str(game.player.global_position),"mode":int(game.player.water_mode),
			"stacks":inv.stacks,"state":inv.renewable,"facts":game.residents.story.facts.duplicate(),
			"mounted":reef.coast.active.has("s2_0")}
		for rec in game.foraging.forage_nodes:
			if rec.id == Route.CATCH:
				evidence["reload"]["catch_node_visible"] = rec.node.visible
				evidence["reload"]["catch_shape_disabled"] = rec.shape.disabled
		if "--g17-renewal-contract" in OS.get_cmdline_user_args():
			# Isolated clock and pose fixture from the real offshore save.
			var id := Route.CATCH
			var next_at: float = game.inventory.renewable[id].nextAt
			var p = game.player
			game.inventory.simulated_seconds = next_at+1.0
			game.foraging.refresh_forage_visibility()
			var waiting_at_sea: bool = not game.inventory.renewable_available(id)
			game.inventory.simulated_seconds = next_at-3.0
			p.apply_pose_dict({"pos":[3.198,.172,10.187]},Vector3.ZERO)
			await _settle(.6)
			game.foraging.refresh_forage_visibility()
			var waiting_before_timer: bool = not game.inventory.renewable_available(id)
			var unloaded: bool = not reef.coast.active.has("s2_0")
			game.inventory.simulated_seconds = next_at+1.0
			game.foraging.refresh_forage_visibility()
			evidence["renewal_contract"] = {"waited_at_sea":waiting_at_sea,
				"waited_before_timer":waiting_before_timer,"unloaded":unloaded,
				"available_after_timer_on_land":game.inventory.renewable_available(id),
				"generation":game.inventory.renewable[id].generation}
		if "--g17-trade-contract" in OS.get_cmdline_user_args():
			var value: int = game.inventory.get_total_shell_value()
			var rejected: Dictionary = game.inventory.try_trade_offer("offer_stoneware_cup",true)
			var after_failure: int = game.inventory.get_total_shell_value()
			var accepted: Dictionary = game.inventory.try_trade_offer("offer_stoneware_cup")
			evidence["trade_contract"] = {"value_before":value,"failed":not rejected.ok,
				"value_after_failure":after_failure,"success":accepted.ok,
				"remaining":game.inventory.get_total_shell_value(),
				"cup":game.inventory.get_count("decor_stoneware_cup")}
		if "--g17-apron" in OS.get_cmdline_user_args():
			# Matched G16 camera fixture for the geometric comparison.
			var p = game.player
			p.global_position.y = -17.66
			p.water_mode = p.WaterMode.SUBMERGED
			await _settle(.6)
			root.get_texture().get_image().save_jpg(output.path_join("apron.jpg"),.86)
			var west := []
			var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
			for x in [32.0,34.5,35.0,36.0,40.0,55.989]:
				var at := Vector3(x,0,102.555)
				west.append([x,reef.sample_bottom(at,space)])
			evidence["west_bed_profile"] = west
		return
	await _record("render")
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g17_route",game)
	evidence["route"] = await route.finished
	route.queue_free()
