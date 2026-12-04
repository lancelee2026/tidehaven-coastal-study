extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal finished(result: Dictionary)
	var runner: SceneTree
	const SCALLOP := "reef_canyon_scallop_sand_pocket_01"

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		var catch_only := "--g15-catch-only" in OS.get_cmdline_user_args()
		if catch_only:
			host.player.place_at_look(Vector3(36.0, .38, 10.1), Vector3(38.0, -.40, 10.0), host.player.eye_height)
			await _wait_phys(10)
		else:
			await _observe_cat()
			while host.lighting.current_weather != "day":
				await _tap_key(KEY_R)
			if not await _depart() or not await _enter_water():
				finished.emit(evidence)
				return
			await _walk(Vector3(36.0, 0, 10.1), 0.45, 19.0)
		await _hold_key_sec(KEY_CTRL, .53)
		if host.life_ui.any_panel_open():
			await _tap_key(KEY_ESCAPE)
		_mark("dived", host.player.water_mode == host.player.WaterMode.SUBMERGED)
		var reef = host.worlds.reef_water
		if not catch_only:
			var school: Dictionary = reef.marine_life.schools[0]
			var fish: MeshInstance3D = school.fish[0]
			await _move_in_column(Vector3(37.9,-1.28,9.5),8.0,0.53)
			var first := fish.global_position
			var stroke_before := fish.get_blend_shape_value(0)
			for i in 3:
				await _aim_player_via_mouse_motion(fish.global_position, 7)
				await get_tree().create_timer(.25).timeout
			await _shot("shoal")
			await _observe_school(reef, school)
			await runner.sample_reef()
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
		await _move_in_column(target + Vector3(-1.75, .56, .15), 6.0, .22)
		await _aim_player_via_mouse_motion(target + Vector3.UP * float(specimen.aim_height), 7)
		await get_tree().create_timer(3.2).timeout
		var open_angle: float = animal.valve.rotation.x
		await _move_in_column(target + Vector3(-1.10, .65, .14), 8.0, .45)
		await _aim_player_via_mouse_motion(target + Vector3.UP * float(specimen.aim_height), 7)
		await get_tree().create_timer(.45).timeout
		if host.life_ui.any_panel_open():
			await _tap_key(KEY_ESCAPE)
			await _aim_player_via_mouse_motion(target + Vector3.UP * float(specimen.aim_height), 7)
		await _shot("bivalve")
		evidence["bivalve"] = {"before_collection_present":specimen.node.visible,
			"distance":host.player.camera.global_position.distance_to(target), "open_angle_rad":open_angle,"closed_angle_rad":animal.valve.rotation.x, "base_clearance_m":target.y - reef.sample_bottom(target,host.get_world_3d().direct_space_state)}
		await _collect_at(target + Vector3.UP * float(specimen.aim_height), SCALLOP)
		var value: int = host.inventory.get_total_shell_value()
		_mark("new_stable_resource_collected", host.inventory.get_count("reef_scallop") == 1 and host.inventory.collected_forage.has(SCALLOP))
		evidence["renewable_record"] = host.inventory.renewable.get(SCALLOP, {}).duplicate()
		await _tap_key(KEY_E)
		_mark("duplicate_rejected", host.inventory.get_total_shell_value() == value)
		var old_conch: Vector3 = Vector3(38.5,-2.9747,10.7)
		await _move_in_column(old_conch + Vector3(-.62,.65,.20),8.0,.55)
		await _collect_at(old_conch + Vector3.UP * .12, "reef_canyon_conch_01")
		_mark("mixed_catch_value",host.inventory.get_total_shell_value() == 3)
		await _hold_key_sec(KEY_SPACE, 2.6)
		_mark("resurfaced", host.player.water_mode == host.player.WaterMode.SURFACE_SWIM)
		await _walk(Vector3(9.5,0,10.1),0.42,22.0)
		await _walk(Vector3(3.0,0,10.2),0.48,8.0)
		_mark("returned_to_land", host.player.water_mode == host.player.WaterMode.LAND)
		await _aim_player_via_mouse_motion(Vector3(-5.0,2.3,0.0),6)
		await _shot("returned-to-land")
		if await _follow([Vector3(-4.0,0,6.5),Vector3(-6.61,0,4.08),STREET[0],STREET[1],STREET[2]]) and _mark("grocery_entered",await _visit("grocery")):
			var counter: Vector3 = host.foraging.interact_zones[0]["pos"]
			await _walk(host.worlds.town.local_to_world("grocery_harbor",Vector3(-1.1,0,.50)),.30,5.0)
			await _aim_player_via_mouse_motion(counter,7)
			await _tap_key(KEY_E)
			await _wait_frames(12)
			if _mark("counter_opened",host.life_ui.shop_panel.visible):
				var before: int = host.inventory.get_total_shell_value()
				await _click(_button(host.life_ui.shop_offers_box,"兑换 (3值)"))
				_mark("exact_exchange",before == 3 and host.inventory.get_total_shell_value() == 0
					and host.inventory.get_count("decor_coastal_plant") == 1)
				await _shot("trade")
				await _tap_key(KEY_ESCAPE)
		await _tap_key(KEY_F5)
		_mark("saved",FileAccess.file_exists(host.session_path))
		evidence["saved_resource"] = host.inventory.renewable.get(SCALLOP,{}).duplicate()
		finished.emit(evidence)

	func _collect_at(target: Vector3, expected: String) -> void:
		for i in 4:
			await _aim_player_via_mouse_motion(target, 6)
			await _wait_frames(3)
			var ray: Dictionary = host.player.get_aim_ray()
			var hit: Dictionary = host.foraging.find_forage_target(ray.origin, ray.dir, 2.6, host.get_world_3d().direct_space_state, true)
			if hit.get("id") == expected:
				await _tap_key(KEY_E)
				return
		evidence["aim_failure_" + expected] = str(host.player.get_aim_ray())

	func _observe_cat() -> void:
		var cat = host.cat_companion
		var capture := AudioEffectCapture.new()
		capture.buffer_length = 17.0
		AudioServer.add_bus_effect(0,capture)
		var before: int = cat.stats.petAccepted
		var calls: int = cat.stats.chirpsPlayed
		var start := Time.get_ticks_msec()
		var frames := []
		while Time.get_ticks_msec() - start < 11500:
			await _aim_player_via_mouse_motion(cat.pet_focus(),4)
			var eye: Vector3 = host.player.camera.global_position
			var distance: float = eye.distance_to(cat.pet_focus())
			if cat.stats.petAccepted == before and distance < 2.02:
				await _tap_key(KEY_E)
			frames.append([Time.get_ticks_msec()-start,str(cat.global_position),cat.rotation.y,cat.current_anim,cat.state])
			await get_tree().create_timer(.19).timeout
		var pcm := capture.get_buffer(capture.get_frames_available())
		AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
		_wav("cat-route-master",pcm)
		evidence.cat = {"accepted":cat.stats.petAccepted-before,"meows":cat.stats.chirpsPlayed-calls,"frames":frames}
		await _shot("cat-route")

	func _wav(name: String, frames: PackedVector2Array) -> void:
		var pcm := PackedByteArray()
		pcm.resize(frames.size()*4)
		for i in frames.size():
			pcm.encode_s16(i*4, int(clampf(frames[i].x,-1.0,1.0)*32767))
			pcm.encode_s16(i*4+2, int(clampf(frames[i].y,-1.0,1.0)*32767))
		var sample := AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.stereo = true
		sample.mix_rate = int(AudioServer.get_mix_rate())
		sample.data = pcm
		sample.save_to_wav(district.path_join(name+".wav"))

	func _observe_school(reef, school: Dictionary) -> void:
		var least_surface := INF
		var least_bed := INF
		var rows := []
		var watch := Time.get_ticks_usec()
		var clip_dir := district.path_join("reef-frames")
		DirAccess.make_dir_recursive_absolute(clip_dir)
		for i in 90:
			await get_tree().create_timer(.067).timeout
			var frame := get_viewport().get_texture().get_image()
			frame.resize(854,480,Image.INTERPOLATE_BILINEAR)
			frame.save_jpg(clip_dir.path_join("%04d.jpg" % i),.85)
			rows.append(float(Time.get_ticks_usec()-watch)/1e6)
			if i % 6 == 0:
				var space = host.get_world_3d().direct_space_state
				for fish: MeshInstance3D in school.fish:
					var p := fish.global_position
					least_surface = minf(least_surface,reef.waterline() - p.y)
					least_bed = minf(least_bed,p.y - reef.sample_bottom(p,space))
		evidence["fish_clearance"] = {"min_center_to_bed_m":least_bed,"min_center_to_surface_m":least_surface, "image_seconds":rows,"frames":rows.size()}


func _smoke() -> void:
	evidence["pid"] = OS.get_process_id()
	if "--g15-restart" in OS.get_cmdline_user_args():
		await _tap(KEY_F9)
		var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.session_path))
		var live: Dictionary = game.inventory.serialize()
		var expected_stacks := {}
		for id in saved.inventory.stacks:
			expected_stacks[id] = int(saved.inventory.stacks[id])
		evidence["restart"] = {"stacks_match":expected_stacks == live.stacks,
			"saved_stacks":expected_stacks,"restored_stacks":live.stacks,"history_match":saved.inventory.collectedForage == live.collectedForage,
			"resource_match":saved.inventory.renewable == live.renewable,"reward":game.inventory.get_count("decor_coastal_plant"),
			"position":str(game.player.global_position),"building":game.worlds.town.building_at(game.player.global_position)}
		if "--g15-stacks-only" in OS.get_cmdline_user_args():
			return
		var node_id := Route.SCALLOP
		var remaining := maxf(0.0,float(live.renewable.get(node_id,{}).get("nextAt",0.0))-game.inventory.simulated_seconds)
		await _settle(remaining+1.4)
		evidence["after_departure_timer"] = game.inventory.renewable.get(node_id,{}).duplicate()
		return
	if "--g15-perf-only" in OS.get_cmdline_user_args():
		game.player.place_at_look(Vector3(37.0,.38,9.9),Vector3(41,-1.65,9.3),game.player.eye_height)
		await _settle(.5)
		_send_key(KEY_CTRL,true)
		await _settle(.49)
		_send_key(KEY_CTRL,false)
		await _record("render")
		await sample_reef()
		await _snapshot("reef-measured")
		return
	if not "--g15-catch-only" in OS.get_cmdline_user_args():
		await _record("render")
	var route := Route.new()
	route.runner = self
	game.add_child(route)
	route.start_g07("g15_reef", game)
	evidence["input_route"] = await route.finished
	route.queue_free()

func sample_reef() -> void:
	var school: Dictionary = game.worlds.reef_water.marine_life.schools[0]
	var frames := {}
	var pauses := {"panel_frames":0}
	var observe := func():
		if game.life_ui.any_panel_open():
			pauses.panel_frames += 1
		var active: int = school.fish.size() if school.node.is_visible_in_tree() else 0
		frames[str(active)] = frames.get(str(active), 0) + 1
	evidence["reef_mode"] = int(game.player.water_mode)
	evidence["reef_camera"] = str(game.player.camera.global_transform)
	process_frame.connect(observe)
	await _sample("shallow", 30.0)
	process_frame.disconnect(observe)
	evidence["active_fish_frames"] = frames
	evidence["ui_during_sample"] = pauses
