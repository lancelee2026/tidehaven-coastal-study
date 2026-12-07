extends "../town_v3_route.gd"
## R01 development minimum. All traversal and interaction use the shared input driver.

var checks_s2: Dictionary = {}

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	town = app.worlds.town
	pilot = app.player
	cam = pilot.camera
	boat = town.boat
	for i in 20:
		await process_frame
	app._dismiss_intro("skipped")
	await _capture_mouse()
	if not app.worlds.g23_r01_enabled:
		await _report(false)
		return
	if qa_mode == "r01-boat":
		await _boat_smoke()
		return
	_measure_roads()
	var home_start := [Vector2(-6.49,-1.15), Vector2(-6.52,0.8)]
	if not await _cottage_door(home_start[0]):
		await _report(false)
		return
	var home := [home_start[1]] + HOME_APPROACH
	var route: Array = town.production.roads.filter(func(r): return r.id == "saltwind_commute").front().points
	var commute: Array = route.map(func(at): return Vector2(at[0],at[2]))
	var tide := commute.find(Vector2(-30,-187))
	var initial: Vector3 = pilot.global_position
	prev = initial
	physics_frame.connect(_walk_distance)
	var outward := await _walk(home + commute.slice(1, tide + 1), "home_to_tide_court")
	physics_frame.disconnect(_walk_distance)
	checks_s2.home_town = {"ok":outward, "distanceM":travel_m, "straightM":initial.distance_to(pilot.global_position)}
	if not outward:
		await _report(false)
		return
	await _tap(KEY_F5)
	if qa_mode == "r01-doors":
		await _report(await _town_visits())
		return
	var visits := await _town_visits()
	if not visits:
		await _report(false)
		return
	var approach_to_tide := await _walk([Vector2(-30,-208),Vector2(-29.45,-203),Vector2(-30,-198),
		Vector2(-30.6,-193),Vector2(-30,-187)], "north_to_tide")
	var backwards: Array = commute.slice(0, tide)
	backwards.reverse()
	var porch := HOME_APPROACH.duplicate()
	porch.reverse()
	var arrived := approach_to_tide and await _walk(backwards + porch.slice(1) + [Vector2(-6.52,0.8)], "return_via_corrected_seam")
	if arrived:
		arrived = await _cottage_door(Vector2(-6.52,0.8), true)
	checks_s2.return_home = arrived and town.building_at(pilot.global_position) == "cottage"
	await _report(visits and checks_s2.return_home)

func _walk(points: Array, label: String, tolerance := 0.37) -> bool:
	for at: Vector2 in points:
		var target := Vector3(at.x, cam.global_position.y, at.y)
		if Vector2(pilot.global_position.x, pilot.global_position.z).distance_to(at) > tolerance:
			await _aim_player_toward(pilot, cam, target, 16)
		if not await _path([at],label,tolerance):
			var collision := KinematicCollision3D.new()
			var direction: Vector3 = (target - cam.global_position).normalized()
			var blocked: bool = pilot.test_move(pilot.global_transform, direction * 0.55, collision)
			var detail := {"stage":label+"_controller_probe","target":str(at),"position":str(pilot.global_position),
				"testMoveHit":blocked,"windowFocused":root.has_focus()}
			if blocked:
				detail.merge({"collider":str(collision.get_collider().get_path()), "point":str(collision.get_position()),"normal":str(collision.get_normal())})
			steps.append(detail)
			await _snap("stopped")
			return false
	return true

func _cottage_door(align: Vector2, entering := false) -> bool:
	if not await _walk([align], "cottage_door_alignment", 0.25):
		return false
	await _aim_player_toward(pilot, cam, Vector3(-6.50, 3.68, -0.02), 25)
	if not app.worlds.is_front_door_open():
		await _tap(KEY_E)
	var point := Vector2(-6.50,-1.15) if entering else Vector2(-6.52,0.8)
	return await _walk([point], "cottage_door_pass", 0.27)

func _town_visits() -> bool:
	var hall := await _walk([Vector2(-27.1,-187),Vector2(-26.6,-187),Vector2(-24.8,-187)],
		"tide_station_public_core", 0.29)
	if not hall:
		return false
	var fisher: Node3D = app.residents.actors.get("bay_fisher")
	await _aim_player_toward(pilot,cam,fisher.global_position+Vector3.UP*1.40,24)
	await _tap(KEY_E)
	checks_s2.fisher_dialogue = app.residents.active_id == "bay_fisher"
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
	if not await _walk([Vector2(-26.9,-187),Vector2(-30,-187)],"tide_station_exit",0.28):
		return false
	await _aim_player_toward(pilot,cam,Vector3(-28.4,10,-204),20)
	await _pause(.5)
	prev_frame_us = 0
	process_frame.connect(_observe_frame)
	var shore := await _walk([Vector2(-30.6,-193),Vector2(-30,-198),Vector2(-23,-198),
		Vector2(-14,-202),Vector2(-18,-208),Vector2(-23.1,-208)],"public_to_shore")
	process_frame.disconnect(_observe_frame)
	if not shore:
		return false
	var read := await _reading_room()
	if not read:
		return false
	if not await _walk([Vector2(-18,-208),Vector2(-16.7,-209.35),Vector2(-17.9,-211.25),Vector2(-21.5,-212.35),
		Vector2(-25.7,-212.1),Vector2(-26.85,-212.45)],"eastern_north_court"):
		return false
	var grocery := await _shop("grocery_harbor", -2.4)
	if not grocery:
		return false
	if not await _walk([Vector2(-25.7,-212.1),Vector2(-30,-213.45),Vector2(-30.6,-213.6)],"north_court_shops"):
		return false
	var cafe := await _shop("cafe_wharf", 2.4)
	if not cafe:
		return false
	return await _walk([Vector2(-34.7,-214.7), Vector2(-38.8,-215.3),Vector2(-43.1,-213.9),
		Vector2(-46.05,-208.6),Vector2(-47.4,-203),Vector2(-42,-210),Vector2(-36,-210),Vector2(-30,-208)],
		"north_terrace_and_residential_loop")

func _local_xz(id: String, x: float, z: float) -> Vector2:
	var at: Vector3 = town.local_to_world(id, Vector3(x,0,z))
	return Vector2(at.x,at.z)

func _reading_room() -> bool:
	var id := "harbor_reading_room"
	var tie := Vector2(-23.1,-208)
	var apron := _local_xz(id,0,2.44)
	var inside := await _walk([apron,_local_xz(id,0,1.4),_local_xz(id,0,0.08),_local_xz(id,-1.38,0.08)],"reading_room_entry",0.25)
	if inside:
		await _tap(KEY_C)
		checks_s2.reading_rest = pilot.is_seated and pilot.active_seat.id == id+".bench"
		await _tap(KEY_C)
	checks_s2.reading_in_out = inside and await _walk([_local_xz(id,0,0.08),apron,tie],"reading_room_exit",0.29)
	return checks_s2.reading_in_out and checks_s2.get("reading_rest", false)

func _shop(id: String, x: float) -> bool:
	var tie: Array = town.correction.moves[id].approach.at
	var far_edge := _local_xz(id,x,4.65)
	var porch := _local_xz(id,x,3.55)
	if not await _walk([far_edge,porch],id+"_outside",0.25):
		return false
	var threshold: Vector3 = town.local_to_world(id,Vector3(x,1.17,2.40))
	await _aim_player_toward(pilot,cam,threshold,24)
	var door := "%s.door.%.2f.2.40" % [id,x]
	if not app.worlds.get_doors_state_dict().get(door,false):
		await _tap(KEY_E)
	var inside := _local_xz(id,x,1.40)
	if not await _walk([inside],id+"_enter",0.22) or town.building_at(pilot.global_position) != id:
		return false
	var interacted := false
	if id == "cafe_wharf":
		if await _walk([_local_xz(id,2.9,0.95),_local_xz(id,2.90,0.0),_local_xz(id,2.85,-0.77)],"cafe_to_window",0.24):
			await _tap(KEY_C)
			interacted = pilot.is_seated and pilot.active_seat.id == "cafe_wharf.sea_bench"
			if interacted:
				await _snap("cafe_sea_window_input")
				await _tap(KEY_C)
			await _walk([_local_xz(id,2.92,0.2),_local_xz(id,2.9,0.95),inside],"cafe_from_window",0.28)
	else:
		if await _walk([_local_xz(id,-2.4,1.2),_local_xz(id,-1.1,1.13)],"grocery_to_counter",0.26):
			await _aim_player_toward(pilot,cam,town.local_to_world(id,Vector3(-0.35,1.25,-0.42)),25)
			await _tap(KEY_E)
			interacted = app.life_ui.shop_panel.visible
			if app.life_ui.any_panel_open():
				await _tap(KEY_ESCAPE)
				await _capture_mouse()
			await _walk([inside],"grocery_from_counter",0.27)
	checks_s2[id+"_interaction"] = interacted
	checks_s2[id+"_exited"] = await _walk([porch,far_edge,Vector2(tie[0],tie[2])],id+"_exit",0.28) and town.building_at(pilot.global_position) != id
	return checks_s2[id+"_exited"] and interacted

func _boat_smoke() -> void:
	var door := await _cottage_door(Vector2(-6.49,-1.15))
	var old_block := Vector2(-2.4262,-9.1516)
	var coast_join := Vector2(4.85,-8.35)
	var out := door and await _walk(HOME_APPROACH + [Vector2(1,-8.55),old_block,Vector2(-4.6,-9.74)],"old_seam_outbound")
	var back := out and await _walk([old_block,Vector2(1,-8.55),coast_join],"old_seam_reverse",0.26)
	checks_s2.old_seam_two_directions = {"outbound":out,"reverse":back}
	var dock := back and await _walk([Vector2(5.18,-10.3),Vector2(5.18,-17.7),Vector2(5.15,-23.8),Vector2(6.1,-23.8),
		Vector2(8.3,-23.8),Vector2(13.9,-23.8),Vector2(15.75,-23.8)],"original_berth",0.24)
	if dock:
		await _aim_player_toward(pilot,cam,Vector3(boat.anchor.x,.65,boat.anchor.z),24)
		await _tap(KEY_E)
	_record("boarded",pilot.boat_riding)
	if pilot.boat_riding:
		await _hold(KEY_W,2.7)
		await _pause(.9)
		_record("short_sailing",boat.anchor.x > boat.berth.x + 4.0)
		await _reverse_to_berth()
		if checks.get("deck_exit",{}).get("ok",false):
			await _aim_player_toward(pilot,cam,Vector3(17.5,.9,-23.8),22)
			await _snap("original_berth_after_short_sail")
	await _report(dock and checks.get("short_sailing",{}).get("ok",false) and checks.get("deck_exit",{}).get("ok",false))

func _report(ok: bool) -> void:
	var result := {"ok":ok,"mode":qa_mode,"input":"native Godot keyboard/mouse event injection","checks":checks_s2,
		"boat":checks,"steps":steps,"renderer":RenderingServer.get_current_rendering_driver_name(),
		"quality":app.lighting.quality_tier,"scale":root.scaling_3d_scale,"output":str(root.size)}
	if not frame_ms.is_empty():
		var values := frame_ms.duplicate()
		values.sort()
		result["short_development_observation"] = {"frames":values.size(), "p95Ms":_percentile(values,.95),
			"seconds":frame_ms.reduce(func(total, value): return total + value,0.0)/1000.0}
		_write_json("frames.json",{"framesMs":frame_ms})
	_write_json("r01-development.json",result)
	await app.audio_env.stop_for_exit()
	quit(0 if ok else 1)
