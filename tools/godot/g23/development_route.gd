extends "../g22/route.gd"
## G23 development route. Positions are observations; movement is via the inherited Godot input harness.

var town: Node3D
var steps: Array = []

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	for i in 20:
		await process_frame
	if app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	if qa_mode == "restore":
		await _tap(KEY_F9)
		await _pause(0.6)
		_write_json("restore.json", {"position":str(pilot.global_position), "residents":app.residents.actors.keys(),
			"cat":is_instance_valid(app.cat_companion), "cargo":boat.cargo, "boat":boat.snapshot(), "candidate":app.worlds.g23_town_enabled,
			"building":town.building_at(pilot.global_position), "relationships":app.residents.relationships})
		await app.request_game_exit()
		return
	await _capture_mouse()
	_inventory()
	if not await _path([Vector2(-6.49,-1.15)],"cottage_spawn"):
		await _complete(false)
		return
	if not app.worlds.is_front_door_open():
		await _aim_player_toward(pilot,cam,Vector3(-6.48,3.68,-0.02),22)
		await _tap(KEY_E)
	if not await _path([Vector2(-6.52,2.6),Vector2(-6.61,4.05),Vector2(-0.6,3.65),Vector2(2.55,1.45),Vector2(3.45,-5.7),Vector2(4.7,-8.4)],"cottage_to_main"):
		await _complete(false)
		return
	if qa_mode == "cafe":
		await _path([Vector2(5.18,-10.3),Vector2(5.18,-15.15)],"cafe_approach")
		var cafe_ok := await _visit_shop("cafe_wharf",2.4)
		await _complete(cafe_ok)
		return
	if qa_mode == "qa-doors":
		var cafe_reached := await _path([Vector2(5.18,-10.3),Vector2(5.18,-15.10)],"cafe_street")
		var cafe_ok := cafe_reached and await _visit_shop("cafe_wharf",2.4)
		var grocery_reached := await _path([Vector2(5.18,-15.10),Vector2(5.18,-20.90)],"grocery_street")
		var grocery_ok := grocery_reached and await _visit_shop("grocery_harbor",-2.4)
		steps.append({"stage":"qa_doors","ok":cafe_ok and grocery_ok,"cafe":cafe_ok,"grocery":grocery_ok})
		await _complete(cafe_ok and grocery_ok)
		return
	if qa_mode == "v3-harbor":
		var reached := await _path([Vector2(5.18,-10.3),Vector2(5.18,-17.7),Vector2(5.18,-23.8),Vector2(5.12,-26.0)],"harbor_shops")
		var grocery_ok := reached and await _visit_shop("grocery_harbor",-2.4)
		var dock_ok := grocery_ok and await _path([Vector2(5.18,-23.8),Vector2(6.2,-23.8),Vector2(8.3,-23.8),Vector2(13.9,-23.8),
			Vector2(15.75,-23.8)],"harbor_berth",0.27)
		if not dock_ok:
			await _complete(false)
			return
		await _aim_player_toward(pilot,cam,Vector3(boat.anchor.x,0.65,boat.anchor.z),24)
		await _tap(KEY_E)
		if not pilot.boat_riding:
			await _complete(false)
			return
		await _hold(KEY_W,2.5)
		await _pause(0.9)
		var advanced: bool = boat.anchor.x > boat.berth.x + 3.5
		await _reverse_to_berth()
		await _aim_player_toward(pilot,cam,Vector3(39,1.6,-32.0),28)
		await _snap("harbor-return")
		await _complete(advanced and checks.deck_exit.ok)
		return
	await _aim_player_toward(pilot,cam,Vector3(4.8,4.2,-23.0),24)
	await _snap("01-main-street")
	if qa_mode in ["room", "qa-near-home"]:
		if not await _path([Vector2(5.18,-10.3),Vector2(5.18,-17.7),Vector2(5.18,-23.8),Vector2(4.9,-29.3),Vector2(4.8,-31.1),Vector2(7.6,-33),Vector2(9.3,-32.36)],"main_to_reading_room"):
			await _complete(false)
			return
	else:
		process_frame.connect(_observe_frame)
		var loop := await _path([Vector2(1,-8.55),Vector2(-3.5,-9.35),Vector2(-7.5,-10.2),Vector2(-10.9,-11.1),Vector2(-10.9,-15.2),Vector2(-10.9,-19.5)],"terrace_lane")
		process_frame.disconnect(_observe_frame)
		if not loop:
			await _complete(false)
			return
		await _aim_player_toward(pilot,cam,Vector3(-11.1,5.4,-28),24)
		await _snap("02-terrace-lane")
		if not await _path([Vector2(-10.9,-24),Vector2(-10,-27.2),Vector2(-7,-28.8),Vector2(-3,-29.2),Vector2(0,-29.35),Vector2(4.9,-29.3),Vector2(4.8,-31.1),Vector2(7.6,-33),Vector2(9.3,-32.36)],"terrace_to_waterfront"):
			await _complete(false)
			return
	var resident: Node3D = app.residents.actors.get("bay_fisher")
	var talked := false
	if is_instance_valid(resident) and pilot.global_position.distance_to(resident.global_position)<3.0:
		await _aim_player_toward(pilot,cam,resident.global_position+Vector3.UP*1.05,24)
		await _tap(KEY_E)
		talked = app.residents.active_id == "bay_fisher"
		if app.life_ui.any_panel_open():
			await _tap(KEY_ESCAPE)
			await _capture_mouse()
	steps.append({"stage":"new_district_fisher_dialogue","ok":talked})
	if not await _path([Vector2(9.3,-33.5),Vector2(9.3,-35.45)],"reading_room_entry",0.27):
		await _complete(false)
		return
	var interior: bool = town.building_at(pilot.global_position) == "harbor_reading_room"
	steps.append({"stage":"reading_room_interior","ok":interior})
	await _aim_player_toward(pilot,cam,Vector3(8.85,6.2,-37.4),24)
	await _snap("03-reading-room")
	if qa_mode == "room":
		var left := await _path([Vector2(9.3,-32.36),Vector2(7.6,-33)],"reading_room_exit")
		await _aim_player_toward(pilot,cam,Vector3(8.9,6.1,-38),24)
		await _snap("05-waterfront")
		await _complete(left and interior)
		return
	if not await _path([Vector2(9.3,-32.36),Vector2(7.6,-33),Vector2(4.8,-31.1),Vector2(4.9,-29.3),Vector2(5.12,-26.0)],"waterfront_to_shops"):
		await _complete(false)
		return
	var grocery := await _visit_shop("grocery_harbor",-2.4)
	var reached_cafe := await _path([Vector2(5.18,-20),Vector2(5.18,-15.15)],"commercial_street")
	var cafe := reached_cafe and await _visit_shop("cafe_wharf",2.4)
	steps.append({"stage":"old_cafe_and_grocery","ok":grocery and cafe,"cafe":cafe,"grocery":grocery})
	if not await _path([Vector2(5.18,-18),Vector2(5.18,-23.8),Vector2(6.2,-23.8),Vector2(8.3,-23.8),Vector2(13.9,-23.8),Vector2(15.74,-23.8)],"main_street_to_berth",0.27):
		await _complete(false)
		return
	await _aim_player_toward(pilot,cam,Vector3(boat.anchor.x,0.65,boat.anchor.z),24)
	await _tap(KEY_E)
	if pilot.boat_riding:
		await _hold(KEY_W,2.5)
		await _pause(0.9)
		var advanced: bool = boat.anchor.x > boat.berth.x+3.5
		await _reverse_to_berth()
		steps.append({"stage":"short_boat_and_return","ok":advanced and checks.deck_exit.ok})
	else:
		steps.append({"stage":"short_boat_and_return","ok":false})
	await _aim_player_toward(pilot,cam,Vector3(39,1.6,-32.0),28)
	await _snap("04-harbor-return")
	await _tap(KEY_F5)
	var saved := FileAccess.file_exists(app.session_path)
	steps.append({"stage":"isolated_f5","ok":saved})
	var returned := await _path([Vector2(13.9,-23.8),Vector2(8.3,-23.8),Vector2(6.2,-23.8),Vector2(5.18,-23.8),Vector2(5.18,-16.5),Vector2(5.18,-10.3),Vector2(3.5,-6.3),Vector2(3.05,-2.3),Vector2(1.9,1.6),Vector2(-0.5,3.6),Vector2(-6.4,4.05),Vector2(-6.52,2.6),Vector2(-6.5,0.8),Vector2(-6.5,-1.15)],"return_to_cottage")
	var resident_checked := talked or qa_mode == "qa-near-home"
	await _complete(interior and resident_checked and grocery and cafe and saved and returned and checks.get("deck_exit",{}).get("ok",false))

func _path(points: Array, label: String, tolerance := 0.36) -> bool:
	for at: Vector2 in points:
		var ok := await _move_toward_xz(pilot,cam,Vector3(at.x,pilot.global_position.y,at.y),tolerance,8.0,false)
		steps.append({"stage":label,"goal":str(at),"position":str(pilot.global_position),"ok":ok})
		print("G23 ", steps.back())
		if not ok:
			return false
	return true

func _visit_shop(id: String, local_x: float) -> bool:
	var in_front: Vector3 = town.local_to_world(id,Vector3(local_x,0,3.56))
	var threshold: Vector3 = town.local_to_world(id,Vector3(local_x,1.17,2.4))
	var inside: Vector3 = town.local_to_world(id,Vector3(local_x,0,1.43))
	if qa_mode == "qa-doors":
		await _aim_player_toward(pilot,cam,Vector3(in_front.x,cam.global_position.y,in_front.z),24)
	if not await _path([Vector2(in_front.x,in_front.z)],id+"_front",0.30):
		return false
	await _aim_player_toward(pilot,cam,threshold,24)
	var door := "%s.door.%.2f.2.40" % [id,local_x]
	if not app.worlds.get_doors_state_dict().get(door,false):
		await _tap(KEY_E)
		await _pause(0.5)
	var entered := await _path([Vector2(inside.x,inside.z)],id+"_inside",0.29)
	if not entered:
		var hit := KinematicCollision3D.new()
		var actor := pilot as CharacterBody3D
		var toward := inside - actor.global_position
		toward.y = 0.0
		if actor.test_move(actor.global_transform, toward.normalized()*0.55, hit):
			steps.append({"stage":id+"_diagnostic","collider":str(hit.get_collider()),"door":app.worlds.get_doors_state_dict().get(door)})
	entered = entered and town.building_at(pilot.global_position) == id
	if entered and qa_mode == "cafe":
		await _aim_player_toward(pilot,cam,town.local_to_world(id,Vector3(0,1.2,0)),24)
		await _snap("cafe-entry")
	if qa_mode == "qa-doors":
		await _aim_player_toward(pilot,cam,Vector3(in_front.x,cam.global_position.y,in_front.z),24)
	var exited := await _path([Vector2(in_front.x,in_front.z)],id+"_exit",0.34)
	return entered and exited and town.building_at(pilot.global_position) != id

func _inventory() -> void:
	var results: Array = []
	var forms := {}
	for id in town.production_buildings:
		var rec: Dictionary = town.production_buildings[id]
		var node: Node3D = rec.node
		forms[rec.spec.form] = true
		results.append({"id":id,"district":rec.spec.district,"form":rec.spec.form,"interior":rec.spec.get("interior",false),
			"node":str(node.name),"position":str(node.global_position),"footprint":str(node.get_meta("footprint_m")),
			"bed_range":str(node.get_meta("ground_range_m")),"foundation_bottom":node.get_meta("foundation_bottom_m"),
			"bodies":node.find_children("*","StaticBody3D",true,false).size()})
	_write_json("buildings.json",{"original_accessible":["cottage","cafe_wharf","grocery_harbor"],"new_forms":forms.keys(),"new_buildings":results})

func _complete(ok: bool) -> void:
	var values := frame_ms.duplicate()
	values.sort()
	_write_json("development.json",{"ok":ok,"steps":steps,"boat":checks,
		"walk_frame_count":values.size(),"walk_p95_ms":_percentile(values,0.95) if not values.is_empty() else 0.0})
	if not frame_ms.is_empty():
		_write_json("walk-dev-frames.json",{"frame_ms":frame_ms})
	await app.request_game_exit()
