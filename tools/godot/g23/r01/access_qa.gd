extends "access_development.gd"
## F9 seeds the start of each case. Traversal, dialogue, weather and saves use Godot inputs.

var trace := []
var trace_label := ""

func _run() -> void:
	if qa_mode not in ["qa-cafe-rest","qa-cafe-reload","qa-cafe-counter","qa-hall","qa-north"]:
		await super._run()
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	if not app.worlds.g23_r01_enabled or not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	app._dismiss_intro("skipped")
	await _pause(0.65)
	await _capture_mouse()
	match qa_mode:
		"qa-cafe-rest":
			await _report(await _cafe_access())
		"qa-cafe-reload":
			await _report(await _patrol_and_weather())
		"qa-cafe-counter":
			await _report(await _counter_service())
		"qa-hall":
			await _report(await _hall_access())
		"qa-north":
			await _report(await _north_smoke())

func _north_smoke() -> bool:
	if not await _load("north",GROCERY_TIE):
		return false
	await _pause(1.0)
	var start := Time.get_ticks_msec()
	var initial: Vector3 = pilot.global_position
	var draw_start := Engine.get_frames_drawn()
	prev_frame_us = 0
	process_frame.connect(_observe_frame)
	var walked := await _walk([Vector2(-30,-213.45),Vector2(-34.7,-214.7),Vector2(-38.8,-215.3),
		Vector2(-43.1,-213.9),Vector2(-46.05,-208.6),Vector2(-47.4,-203),Vector2(-42,-210),
		Vector2(-36,-210),Vector2(-30,-208)],"north_court_repeat",0.36)
	process_frame.disconnect(_observe_frame)
	var elapsed := (Time.get_ticks_msec() - start) / 1000.0
	var drawn := Engine.get_frames_drawn() - draw_start
	checks_s2.north = {"ok":walked,"seconds":elapsed,"drawn":drawn,"fps":drawn / elapsed,
		"displacementM":initial.distance_to(pilot.global_position),"purpose":"limited observation, not a formal window"}
	return walked

func _counter_service() -> bool:
	var apron := _local_xz(CAFE,2.4,4.64)
	if not await _load("counter",apron):
		return false
	var keeper: Node3D = app.residents.actors[CAFE_KEEPER]
	checks_s2.counter_before = _keeper_observation(keeper)
	var apron_inner := _local_xz(CAFE,2.4,3.55)
	var inside := _local_xz(CAFE,2.4,1.43)
	var door := "cafe_wharf.door.2.40.2.40"
	if not await _walk([apron_inner],"counter_apron",0.22):
		return false
	if not app.worlds.get_doors_state_dict().get(door,false):
		await _aim_player_toward(pilot,cam,town.local_to_world(CAFE,Vector3(2.4,1.17,2.4)),24)
		await _tap(KEY_E)
	if not await _walk([inside],"counter_in",0.22) or town.building_at(pilot.global_position) != CAFE:
		return false
	await _aim_player_toward(pilot,cam,keeper.global_position + Vector3.UP * 1.32,24)
	await _tap(KEY_E)
	checks_s2.counter_dialogue = app.residents.active_id == CAFE_KEEPER
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
	var visited := await _walk([_local_xz(CAFE,2.9,0.95),_local_xz(CAFE,2.9,0),_local_xz(CAFE,2.85,-0.77)],"counter_to_seat",0.23)
	if visited:
		await _tap(KEY_C)
	checks_s2.sat = pilot.is_seated and pilot.active_seat.id == CAFE + ".sea_bench"
	if checks_s2.sat:
		await _snap("04-cafe-seated")
		await _tap(KEY_C)
	checks_s2.stood = checks_s2.sat and not pilot.is_seated
	var left := await _walk([_local_xz(CAFE,2.92,0.2),_local_xz(CAFE,2.9,0.95),inside,apron_inner,apron],
		"counter_out",0.23)
	checks_s2.counter_after = _keeper_observation(keeper)
	checks_s2.counter_both_directions = (left and town.building_at(pilot.global_position) != CAFE 
		and checks_s2.counter_before.target == 0 and checks_s2.counter_after.target == 0 and checks_s2.counter_after.dwell > 0.0)
	return checks_s2.counter_both_directions and checks_s2.counter_dialogue and checks_s2.stood

func _patrol_and_weather() -> bool:
	await _tap(KEY_F9)
	await _pause(0.3)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var keeper: Node3D = app.residents.actors[CAFE_KEEPER]
	var expected: Dictionary = saved.residentLife.poses[CAFE_KEEPER]
	var resumed := _keeper_observation(keeper)
	checks_s2.saved_keeper = expected
	checks_s2.resumed_keeper = resumed
	checks_s2.resume_matches = (resumed.target == expected.target and resumed.direction == expected.direction 
		and absf(resumed.dwell - expected.dwell) < 0.75 and keeper.global_position.distance_to(town.vector(expected.at)) < 0.06)
	var apron := _local_xz(CAFE,2.4,4.64)
	var before := _local_xz(CAFE,2.4,3.53)
	var inside := _local_xz(CAFE,2.4,1.43)
	var staged := await _walk([before],"patrol_stage_at_porch",0.24)
	var moving_in := staged and await _await_keeper(keeper,2,-1,keeper.dwell + 8.0)
	if moving_in:
		checks_s2.patrol_inbound = await _yield_at_door(keeper,inside,apron)
	# Stay on the apron while the keeper completes a natural return and starts out again.
	var at_counter := await _await_keeper(keeper,0,1,14.0)
	checks_s2.after_inbound = _keeper_observation(keeper)
	var moving_out := at_counter and await _await_keeper(keeper,2,1,keeper.dwell + 10.0)
	if moving_out:
		checks_s2.patrol_outbound = await _yield_at_door(keeper,inside,apron)
	var natural_rest := await _await_keeper(keeper,4,-1,14.0)
	checks_s2.natural_rest = _keeper_observation(keeper)
	checks_s2.patrol_clear = (moving_in and at_counter and moving_out and natural_rest 
		and checks_s2.patrol_inbound.released and checks_s2.patrol_outbound.released 
		and checks_s2.natural_rest.dwell > 21.0 and checks_s2.natural_rest.floor)
	await _tap(KEY_R)
	await _tap(KEY_R)
	var rainy: bool = app.lighting.current_weather == "night"
	var shelter_deadline := Time.get_ticks_msec() + 15000
	while not keeper.sheltering and Time.get_ticks_msec() < shelter_deadline:
		await physics_frame
	checks_s2.shelter = {"weather":app.lighting.current_weather,"keeper":_keeper_observation(keeper),"active":keeper.sheltering}
	await _tap(KEY_R)
	await _pause(0.45)
	checks_s2.day_resumed = {"weather":app.lighting.current_weather,"keeper":_keeper_observation(keeper),"active":not keeper.sheltering}
	var resumed_activity := await _await_keeper(keeper,0,1,9.0)
	checks_s2.weather_ok = (rainy and checks_s2.shelter.active and checks_s2.day_resumed.weather == "day" 
		and checks_s2.day_resumed.active and resumed_activity and keeper.is_on_floor())
	return checks_s2.resume_matches and checks_s2.patrol_clear and checks_s2.weather_ok

func _await_keeper(keeper: Node3D, index: int, direction: int, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + ceili(seconds * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if keeper.target == index and keeper.direction == direction:
			return true
		await physics_frame
	return false

func _yield_at_door(keeper: Node3D, forward: Vector2, retreat: Vector2) -> Dictionary:
	var before := _keeper_observation(keeper)
	var start: Vector3 = pilot.global_position
	await _aim_player_toward(pilot,cam,Vector3(forward.x,cam.global_position.y,forward.y),14)
	await _hold(KEY_W,0.48)
	var pressed: Vector3 = pilot.global_position
	await _hold(KEY_S,0.45)
	var released: Vector3 = pilot.global_position
	var left := await _walk([retreat],"patrol_yield_to_apron",0.25)
	return {"keeperBefore":before,"keeperAfter":_keeper_observation(keeper),"pressedM":start.distance_to(pressed),
		"retreatM":released.distance_to(pressed),"released":left and released.distance_to(pressed) > 0.30}

func _grocery_shop_opened() -> void:
	var start: int = app.inventory.get_total_shell_value()
	var cups: int = app.inventory.get_count("decor_stoneware_cup")
	var cargo: Dictionary = boat.cargo.duplicate()
	await process_frame
	for row in app.life_ui.shop_offers_box.get_children():
		if not str(row.get_child(0).text).contains("陶杯"):
			continue
		var at: Vector2 = row.get_child(1).get_global_rect().get_center()
		for down in [true,false]:
			var click := InputEventMouseButton.new()
			click.position = at
			click.global_position = at
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			Input.parse_input_event(click)
			await process_frame
		break
	var finish: int = app.inventory.get_total_shell_value()
	var final_cups: int = app.inventory.get_count("decor_stoneware_cup")
	checks_s2.trade = {"ok":finish == start - 2 and final_cups == cups + 1 and cargo == boat.cargo,
		"balance":[start,finish],"cups":[cups,final_cups],"cargoUnchanged":cargo == boat.cargo}

func _walk(points: Array, label: String, tolerance := 0.37) -> bool:
	trace_label = label
	physics_frame.connect(_trace_position)
	var ok := await super._walk(points,label,tolerance)
	physics_frame.disconnect(_trace_position)
	return ok

func _trace_position() -> void:
	if not trace_label.begins_with("grocery"):
		return
	var p: Vector3 = pilot.global_position
	if Vector2(p.x,p.z).distance_to(HISTORICAL_STOP) > 1.45:
		return
	var contact := ""
	for i in pilot.get_slide_collision_count():
		var collision: KinematicCollision3D = pilot.get_slide_collision(i)
		if collision.get_normal().y > 0.4:
			contact = str(collision.get_collider().get_path())
			break
	trace.append({"leg":trace_label,"xyz":[p.x,p.y,p.z],"grounded":pilot.is_on_floor(),
		"floor":contact,"physicsFrame":Engine.get_physics_frames()})

func _report(ok: bool) -> void:
	if not trace.is_empty():
		_write_json("grocery-trace.json",{"samples":trace})
		ok = ok and checks_s2.get("trade",{}).get("ok",false)
	await super._report(ok)
