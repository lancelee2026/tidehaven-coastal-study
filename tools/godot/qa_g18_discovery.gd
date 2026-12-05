extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)
	const CATCH := "reef_coast_s2_0_wreck_conch"
	const FACT := "arrive:coast_wreck_point_reyes"

	var sampling_at := 0
	var last := 0
	var drawn := 0
	var samples: Array[float] = []
	var menu_frames := 0
	var mounted_frames := 0
	var submerged_frames := 0
	var lifecycle: Array = []
	var last_log := 0
	var reef: Node3D

	func _observe() -> void:
		var now := Time.get_ticks_usec()
		var p = host.player
		var coast = reef.coast
		if sampling_at>0 and last-sampling_at<30000000:
			samples.append(float(now-last)/1000.0)
			menu_frames += int(host.life_ui.any_panel_open())
			submerged_frames += int(p.water_mode==p.WaterMode.SUBMERGED)
			mounted_frames += int(coast.active.has("s2_0"))
			evidence["drawn"] = Engine.get_frames_drawn()-drawn
		last = now
		if now-last_log>=1000000:
			last_log = now
			lifecycle.append({"t":now,"pos":str(p.global_position),"blocks":coast.active.keys(),"load":coast.loads,
				"release":coast.releases,"forage":host.foraging.forage_nodes.size(),"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),"static":Performance.get_monitor(Performance.MEMORY_STATIC),
				"video":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})

	func _return_surface() -> void:
		await _move_in_column(Vector3(51,-15,45),12,1.3)
		await _hold_key_sec(KEY_SPACE,8.0)
		await _walk(Vector3(37,0,25),.75,14)
		await _walk(Vector3(13.0,0,10.1),.40,13)

	func _outbound() -> bool:
		await _walk(Vector3(37,0,10.1),.48,15)
		await _hold_key_sec(KEY_CTRL,.62)
		for point in [Vector3(38,-1.4,32),Vector3(36.5,-9,45),Vector3(54,-16,51),Vector3(62,-21.4,51)]:
			if sampling_at==0 and point.z==45:
				sampling_at = Time.get_ticks_usec()
				last = sampling_at
				drawn = Engine.get_frames_drawn()
			if not _mark("waypoint_"+str(point),await _move_in_column(point,18,1.0)):
				return false
		return true

	func _catch() -> void:
		var rec := _resource()
		if rec.is_empty():
			return
		var target: Vector3 = rec.pos
		await _move_in_column(target+Vector3(-.64,.66,-.45),9,.55)
		await _aim_player_via_mouse_motion(target+Vector3.UP*float(rec.aim_height),8)
		await _tap_key(KEY_E)
		await _tap_key(KEY_E)

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		if not await _depart() or not await _enter_water():
			finished.emit(evidence)
			return
		reef = host.worlds.reef_water
		get_tree().process_frame.connect(_observe)
		if not await _outbound():
			get_tree().process_frame.disconnect(_observe)
			finished.emit(evidence)
			return
		_mark("discovery",host.residents.story.facts.has(FACT))
		var first: Node3D = reef.coast.active["s2_0"].node
		var first_id := first.get_instance_id()
		var query := PhysicsRayQueryParameters3D.create(Vector3(64,-14,60),Vector3(64,-38,60),1)
		var hit: Dictionary = host.get_world_3d().direct_space_state.intersect_ray(query)
		evidence["hull_collision"] = str(hit.collider.get_parent().name) if not hit.is_empty() else ""
		evidence["before_catch"] = host.dive_journal()
		await _catch()
		evidence["after_first"] = host.dive_journal()
		_mark("first_catch_no_duplicate",host.inventory.get_count("reef_conch")==1)
		await _move_in_column(Vector3(58,-20,77.5),13,1.0)
		await _move_in_column(Vector3(64,-21.5,51),13,1.0)
		await _aim_player_via_mouse_motion(Vector3(64,-24,60),8)
		await _shot("wreck")
		await _aim_player_via_mouse_motion(Vector3(24,-16,78),8)
		await _shot("oblique")
		await _return_surface()
		await _walk(Vector3(11.9,0,10.1),.35,3)
		await get_tree().create_timer(.40).timeout
		_mark("first_unloaded",not is_instance_valid(first) and _resource().is_empty())
		_mark("still_at_sea",host.player.water_mode==host.player.WaterMode.SURFACE_SWIM)
		if await _outbound():
			evidence["reentry_instance"] = [first_id,reef.coast.active["s2_0"].node.get_instance_id()]
			evidence["depleted_before_return_to_land"] = not _resource().node.visible and _resource().shape.disabled
			await _catch()
			_mark("reentry_no_duplicate",host.inventory.get_count("reef_conch")==1)
			await _return_surface()
		await _walk(Vector3(3,0,10.2),.49,12)
		_mark("ashore",host.player.water_mode==host.player.WaterMode.LAND)
		await get_tree().create_timer(1.5).timeout
		evidence["ready_at_shore"] = host.inventory.renewable.get(CATCH,{}).duplicate()
		await _shot("shore")
		if await _outbound():
			await _catch()
			var rec: Dictionary = host.inventory.renewable.get(CATCH,{}).duplicate()
			evidence["second_generation"] = rec
			_mark("second_catch_no_duplicate",host.inventory.get_count("reef_conch")==2 and int(rec.get("generation",0))==2)
			evidence["after_second"] = host.dive_journal()
			var failed_trade: Dictionary = host.inventory.try_trade_offer("offer_stoneware_cup",true)
			evidence["failed_trade"] = {"result":failed_trade,"count":host.inventory.get_count("reef_conch"),"journal":host.dive_journal()}
			var trade: Dictionary = host.inventory.try_trade_offer("offer_stoneware_cup")
			evidence["trade"] = {"result":trade,"count":host.inventory.get_count("reef_conch"),"journal":host.dive_journal()}
			await _tap_key(KEY_J)
			evidence["opened"] = is_instance_valid(host.life_ui.journal_panel)
			await _shot("journal")
			await _tap_key(KEY_ESCAPE)
			evidence["closed"] = not host.life_ui.any_panel_open()
			await _tap_key(KEY_F5)
			await _return_surface()
			await _walk(Vector3(3,0,10.2),.49,12)
			await get_tree().create_timer(.5).timeout
			_mark("final_ashore_unloaded",host.player.water_mode==host.player.WaterMode.LAND and _resource().is_empty())
		get_tree().process_frame.disconnect(_observe)
		evidence["frame_ms"] = samples
		evidence["panel_frames"] = menu_frames
		evidence["submerged_frames"] = submerged_frames
		evidence["wreck_mounted_frames"] = mounted_frames
		evidence["lifecycle"] = lifecycle
		evidence["failed_blocks"] = reef.coast.failed.duplicate()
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
		evidence["journal"] = game.dive_journal()
		var inv: Dictionary = game.inventory.serialize()
		var reef = game.worlds.reef_water
		evidence["reload"] = {"feet":str(game.player.global_position),"mode":int(game.player.water_mode),
			"stacks":inv.stacks,"state":inv.renewable,"facts":game.residents.story.facts.duplicate(),
			"mounted":reef.coast.active.has("s2_0")}
		for rec in game.foraging.forage_nodes:
			if rec.id == Route.CATCH:
				evidence["reload"]["catch_node_visible"] = rec.node.visible
				evidence["reload"]["catch_shape_disabled"] = rec.shape.disabled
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
			p.rotation.y = PI*0.50
			await _settle(.5)
			root.get_texture().get_image().save_jpg(output.path_join("apron-west.jpg"),.86)
			_send_key(KEY_CTRL,true)
			await _settle(4.0)
			_send_key(KEY_CTRL,false)
			evidence["bottom_contact"] = {"feet_y":p.global_position.y,
				"bed_y":reef.sample_bottom(p.global_position,space),"contacts":p.get_slide_collision_count()}
			_send_key(KEY_SPACE,true)
			await _settle(9.0)
			_send_key(KEY_SPACE,false)
			evidence["surface"] = {"pos":str(p.global_position),"mode":int(p.water_mode)}
			root.get_texture().get_image().save_jpg(output.path_join("surface.jpg"),.86)
			# Fault injection after visual capture. Remove just the current tile.
			var coast = reef.coast
			var failed_id := "s2_2"
			if coast.active.has(failed_id):
				coast.sector_removing.emit(failed_id)
				coast.active[failed_id].node.queue_free()
				coast.active.erase(failed_id)
				coast.failed[failed_id] = true
				await _settle(.3)
				var start: Vector3 = p.global_position
				# Facing west, A swims south and D swims north.
				_send_key(KEY_A,true)
				await _settle(1.0)
				_send_key(KEY_A,false)
				var blocked: Vector3 = p.global_position
				_send_key(KEY_D,true)
				await _settle(2.2)
				_send_key(KEY_D,false)
				var retreated: Vector3 = p.global_position
				evidence["failure_injection"] = {"id":failed_id,"start":str(start),
					"blocked":str(blocked),"retreated":str(retreated),
					"inward_delta_z":blocked.z-start.z,"retreat_delta_z":retreated.z-blocked.z}
		return
	await _record("render")
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g18_route",game)
	evidence["route"] = await route.finished
	route.queue_free()
