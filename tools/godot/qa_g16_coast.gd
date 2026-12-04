extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)
	var coast: Node3D
	var frame_ms: Array[float] = []
	var boundaries: Array = []
	var lifecycle: Array = []
	var started := 0
	var last := 0
	var draw_start := 0
	var menu_frames := 0
	var previous_z := 0.0
	var active_instances := {}
	var reloads := []
	var seen_instances := {}
	var watched_loads := 0
	var watched_releases := 0

	func _measure() -> void:
		var now := Time.get_ticks_usec()
		var z: float = host.player.global_position.z
		for border in [38.0,70.0,102.0]:
			if (z>=border)!=(previous_z>=border):
				boundaries.append([border, z>=border, (now-started)/1e6, frame_ms.size()])
		previous_z = z
		if last-started < 30000000:
			frame_ms.append((now-last)/1000.0)
			if host.life_ui.any_panel_open():
				menu_frames += 1
			evidence["drawn"] = Engine.get_frames_drawn()-draw_start
		last = now
		if watched_loads != coast.loads or watched_releases != coast.releases:
			watched_loads = coast.loads
			watched_releases = coast.releases
			active_instances.clear()
			for id in coast.active:
				var instance: int = coast.active[id].node.get_instance_id()
				active_instances[id] = instance
				if seen_instances.has(id) and seen_instances[id]!=instance:
					reloads.append([id, seen_instances[id],instance])
				seen_instances[id] = instance
		if lifecycle.is_empty() or now-int(lifecycle.back().us)>=1000000:
			lifecycle.append({"us":now,"xyz":str(host.player.global_position),"active":active_instances.keys(),
				"loads":coast.loads,"releases":coast.releases,"waits":coast.waits,
				"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
				"static_bytes":Performance.get_monitor(Performance.MEMORY_STATIC),
				"video_bytes":Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)})

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		if "--g16-renewal" in OS.get_cmdline_user_args():
			await _tap_key(KEY_F9)
			await get_tree().create_timer(1.5).timeout
			var id := "reef_canyon_conch_01"
			evidence["ready_on_land"] = host.inventory.renewable.get(id,{}).duplicate()
			await _walk(Vector3(13.3,0,10.0),.44,10.0)
			await _walk(Vector3(37.9,0,10.1),.42,19.0)
			await _hold_key_sec(KEY_CTRL,.68)
			await _aim_player_via_mouse_motion(Vector3(38.5,-2.8547,10.7),8)
			await _tap_key(KEY_E)
			var record: Dictionary = host.inventory.renewable.get(id,{}).duplicate()
			_mark("generation_two",host.inventory.get_count("reef_conch")==2 and int(record.get("generation",0))==2)
			evidence["after_catch"] = record
			finished.emit(evidence)
			return
		if not await _depart() or not await _enter_water():
			finished.emit(evidence)
			return
		await _walk(Vector3(37.9,0,10.1),.42,19.0)
		await _hold_key_sec(KEY_CTRL,.62)
		_mark("dived",host.player.water_mode==host.player.WaterMode.SUBMERGED)
		var reef = host.worlds.reef_water
		coast = reef.coast
		var school: Dictionary = reef.marine_life.schools[0]
		await _aim_player_via_mouse_motion(school.fish[0].global_position,7)
		await _shot("shoal")
		evidence["shoal"] = [school.fish.size(),school.node.is_visible_in_tree()]
		await _aim_player_via_mouse_motion(Vector3(38.5,-2.8547,10.7),8)
		await _shot("conch")
		await _tap_key(KEY_E)
		await _tap_key(KEY_E)
		_mark("catch_once",host.inventory.get_count("reef_conch")==1 and host.foraging.pickup_sfx.stream==host.foraging.water_sound)
		var first_gen := int(host.inventory.renewable.get("reef_canyon_conch_01",{}).get("generation",0))
		previous_z = host.player.global_position.z
		started = Time.get_ticks_usec()
		last = started
		draw_start = Engine.get_frames_drawn()
		get_tree().process_frame.connect(_measure)
		for trip in 3:
			for point in [Vector3(40,-1.4,32),Vector3(54,-17,56),Vector3(56,-17,102.8),Vector3(48,-9,42),Vector3(38,-1.35,18)]:
				var ok := await _move_in_column(point,25,0.68)
				var key := str(trip)+"_"+str(int(point.z))
				_mark(key,ok)
				evidence[key]["bottom"] = reef.sample_bottom(host.player.global_position,host.get_world_3d().direct_space_state)
				if not ok:
					break
				if trip==0 and int(point.z)==102:
					await _tap_key(KEY_F5)
					if FileAccess.file_exists(host.session_path):
						DirAccess.copy_absolute(host.session_path,district.path_join("offshore.json"))
					await _shot("offshore")
		get_tree().process_frame.disconnect(_measure)
		evidence["frame_ms"] = frame_ms
		evidence["boundary_events"] = boundaries
		evidence["panel_frames"] = menu_frames
		evidence["lifecycle"] = lifecycle
		evidence["reloads"] = reloads
		evidence["failed_sectors"] = coast.failed.duplicate()
		evidence["first_generation"] = first_gen
		await _move_in_column(Vector3(38,-1.40,10.1),8,.60)
		await _aim_player_via_mouse_motion(Vector3(38.5,-2.8547,10.7),8)
		await _tap_key(KEY_E)
		evidence["renewed"] = host.inventory.renewable.get("reef_canyon_conch_01",{}).duplicate()
		_mark("second_catch",host.inventory.get_count("reef_conch")==2)
		await _hold_key_sec(KEY_SPACE,7.0)
		await _walk(Vector3(9.5,0,10.1),.42,22.0)
		await _walk(Vector3(3.0,0,10.2),.48,8.0)
		_mark("returned_to_land",host.player.water_mode==host.player.WaterMode.LAND)
		await _aim_player_via_mouse_motion(Vector3(-5,2.3,0),7)
		await _shot("shore")
		await _tap_key(KEY_F5)
		finished.emit(evidence)

func _smoke() -> void:
	evidence["pid"] = OS.get_process_id()
	if "--g16-restart" in OS.get_cmdline_user_args():
		await _tap(KEY_F9)
		await _settle(2.0)
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.session_path))
		var live: Dictionary = game.inventory.serialize()
		var expected := {}
		for id in saved.inventory.stacks:
			expected[id] = int(saved.inventory.stacks[id])
		evidence["restore"] = {"position":str(game.player.global_position),"saved_pose":saved.get("player"),
			"water":int(game.player.water_mode),"stacks_match":expected==live.stacks,
			"history_match":saved.inventory.collectedForage==live.collectedForage,
			"renewable_match":saved.inventory.renewable==live.renewable,"active":game.worlds.reef_water.coast.active.keys()}
		if "--g16-apron-probe" in OS.get_cmdline_user_args():
			# Use the saved dive pose only for a matched diagnostic view.
			var p = game.player
			p.global_position.y = float(saved.player.pos[1])
			p.water_mode = p.WaterMode.SUBMERGED
			await _settle(.7)
			root.get_texture().get_image().save_jpg(output.path_join("apron.jpg"),.88)
			var apron: Array[Node] = game.find_children("*Far meadow*", "MeshInstance3D",true,false)
			for node in apron:
				node.hide()
			await _settle(.5)
			root.get_texture().get_image().save_jpg(output.path_join("apron-hidden-diagnostic.jpg"),.88)
			for node in apron:
				node.show()
			var reef = game.worlds.reef_water
			_send_key(KEY_CTRL,true)
			await _settle(5.0)
			_send_key(KEY_CTRL,false)
			evidence["bottom_contact"] = {"feet":p.global_position.y,
				"bed":reef.sample_bottom(p.global_position,p.get_world_3d().direct_space_state),
				"collision":p.get_slide_collision_count(),"apron_nodes":apron.size()}
		return
	if not "--g16-renewal" in OS.get_cmdline_user_args():
		await _record("render")
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g16_route",game)
	evidence["route"] = await route.finished
	route.queue_free()
