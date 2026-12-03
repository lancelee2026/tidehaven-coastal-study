extends "res://scripts/g07_validation.gd"
## Exercises the normal World/Player/LifeLoop input paths from the house spawn.

const STREET := [Vector3(-0.6,0,3.65), Vector3(2.55,0,1.45), Vector3(3.45,0,-5.7)]
const RAMP := [Vector3(5.15,0,-23.8),Vector3(6.1,0,-23.8),Vector3(8.3,0,-23.8)]

func _run() -> void:
	await _wait_frames(25)
	await _await_scene()
	if check_mode == "g08_reload":
		await _reload()
		_mark("town_and_building_local_pose",host.current_world=="town" and host.worlds.town.building_at(host.player.global_position)=="cottage" and host.luminaires.serialize()["items"].any(
			func(item): return item.get("ownedByPlayer") and item.get("buildingInstanceId") == "cottage" and item.has("localAt")
		))
	else:
		_recording_start()
		route_clock = Time.get_ticks_usec()
		match check_mode:
			"g08_street_perf": await _street_performance()
			"g08_reef_compare": await _reef_compare()
			"g08_stress": await _stress()
			_: await _town_life()
	_finish_g07()

func _follow(points: Array, radius: float = 0.42) -> bool:
	for point in points:
		if not await _walk(point,radius,15.0):
			print("G08 blocked before ", point, " at ",host.player.global_position)
			return false
	return true

func _entry(role: String) -> Dictionary:
	for point in host.worlds.town.data["semanticPoints"]:
		if point["role"] == "door" and str(point["building"]).begins_with(role):
			return point
	return {}

func _visit(role: String, go_inside: bool = true) -> bool:
	var door := _entry(role)
	if door.is_empty():
		return false
	var id: String = door["building"]
	var local_x := float(door["local"][0])
	var town = host.worlds.town
	var street: Vector3 = town.local_to_world(id,Vector3(local_x,0,3.55))
	var inside: Vector3 = town.local_to_world(id,Vector3(local_x,0,1.26))
	if go_inside and not await _follow([Vector3(5.18,0,-8.6 if role == "cafe" else -17.7),Vector3(5.18,0,street.z)]):
		return false
	if not await _walk(street,.32,17.0):
		return false
	if not go_inside:
		return town.building_at(host.player.global_position) != id
	if not await _walk(inside,.30,5.0):
		var target: Vector3 = town.local_to_world(id,Vector3(local_x,1.0,2.40))
		await _aim_player_via_mouse_motion(target,6)
		await _tap_key(KEY_E)
		await _walk(inside,.32,6.0)
	return town.building_at(host.player.global_position) == id

func _town_before_dive() -> bool:
	return true

func _town_after_reef() -> bool:
	return true

func _inventory_placement_button(item_id: String) -> Button:
	var item_name: String = host.inventory.get_def(item_id).get("name", item_id)
	for row in host.life_ui.inv_items_box.get_children():
		if row is HBoxContainer and row.get_child(0) is Label and row.get_child(0).text.begins_with(item_name + " ×"):
			return _button(row,"选择摆放")
	return null

func _town_life() -> void:
	var town = host.worlds.town
	if not _mark("district_loaded",town != null and town.records.has("east_wharf_dinghy")):
		return
	if not await _depart() or not _mark("walked_along_street",await _follow(STREET)):
		return
	await _aim_player_via_mouse_motion(Vector3(1.65,4.35,-16),7)
	await _shot("01-town-street")
	if not _mark("cafe_entered",await _visit("cafe")):
		await _shot("cafe-failure")
		return
	await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(-0.7,1.1,0.0)),6)
	await _shot("02-cafe")
	if not _mark("cafe_left",await _visit("cafe",false) and await _walk(Vector3(5.18,0,-15.1),.38,6.0)):
		return
	if not _mark("headed_to_lighthouse",await _follow([Vector3(5.18,0,-23.8),Vector3(5.18,0,-26.8),Vector3(4.8,0,-31.0)])):
		return
	await _aim_player_via_mouse_motion(Vector3(4.7,9.1,-33.7),6)
	await _shot("03-lighthouse")
	if not await _follow([Vector3(5.18,0,-27),Vector3(5.18,0,-23.8)]) or not await _town_before_dive() or not _mark("dock_reached",await _follow(RAMP)):
		await _shot("ramp-failure")
		return
	if not _mark("dock_traversed",await _walk(Vector3(15.2,0,-23.8),.42,10.0)):
		await _shot("dock-failure")
		return
	await _aim_player_via_mouse_motion(Vector3(18.4,.12,-23.8),7)
	await _shot("03-dock")
	var embarked := await _walk(Vector3(17.0,0,-23.8),.32,5.0)
	_mark("walked_onto_open_boat",embarked and host.player.water_mode == host.player.WaterMode.LAND)
	await _shot("03-dinghy")
	# Leave to the north of the hull. Stay in the same world to reach Reef Canyon.
	await _walk(Vector3(20.30,0,-23.8),.38,7.0)
	if not _mark("entered_water_from_harbor",host.player.water_mode == host.player.WaterMode.SURFACE_SWIM):
		await _shot("harbor-water-failure")
		return
	if not await _follow([Vector3(23.5,0,-16),Vector3(32.7,0,1.0),Vector3(37.9,0,10.45)]):
		return
	await _hold_key_sec(KEY_CTRL,.55)
	if not _mark("dived",host.player.water_mode == host.player.WaterMode.SUBMERGED):
		return
	for id_now in ["reef_canyon_conch_01","reef_canyon_cucumber_01"]:
		for node in host.foraging.forage_nodes:
			if node["id"] != id_now:
				continue
			var at: Vector3 = node["pos"]
			await _move_in_column(at + Vector3(-.62,.65,.2),12.0,.93)
			await _aim_player_via_mouse_motion(at + Vector3(0,.12,0),7)
			await _wait_phys(4)
			await _shot("capture-" + id_now)
			await _tap_key(KEY_E)
			var value: int = host.inventory.get_total_shell_value()
			await _tap_key(KEY_E)
			_mark("once_" + id_now,host.inventory.collected_forage.has(id_now) and host.inventory.get_total_shell_value() == value)
			break
	if not _mark("catch_value",host.inventory.get_total_shell_value() == 5):
		return
	await _aim_player_via_mouse_motion(Vector3(63,-5,10),8)
	await _shot("04-reef")
	await _hold_key_sec(KEY_SPACE,3.7)
	await _follow([Vector3(12,0,10.1), Vector3(3.2,0,10.2)])
	if not _mark("returned_ashore",host.player.water_mode == host.player.WaterMode.LAND):
		return
	if not await _follow([Vector3(-4.0,0,6.5),Vector3(-6.61,0,4.08),STREET[0],STREET[1],STREET[2]]) or not await _town_after_reef() or not _mark("grocery_entered",await _visit("grocery")):
		return
	var trade_aim: Vector3 = host.foraging.interact_zones[0]["pos"]
	await _walk(town.local_to_world("grocery_harbor",Vector3(-1.1,0,.50)),.30,5.0)
	await _aim_player_via_mouse_motion(trade_aim,7)
	await _tap_key(KEY_E)
	await _wait_frames(12)
	if not _mark("counter_opened",host.life_ui.shop_panel.visible):
		await _shot("grocery-failure")
		return
	await _shot("02-grocery")
	await _click(_button(host.life_ui.shop_offers_box,"兑换 (5值)"))
	if not _mark("exact_exchange",host.inventory.get_count("lamp_table_ceramic")==1 and host.inventory.get_total_shell_value()==0):
		return
	await _tap_key(KEY_ESCAPE)
	if not await _follow([town.local_to_world("grocery_harbor",Vector3(-2.4,0,1.25))]) or not await _visit("grocery",false):
		return
	await _tap_key(KEY_R)
	await _tap_key(KEY_R)
	await _walk(Vector3(5.18,0,-20.9),.32,5)
	await _aim_player_via_mouse_motion(Vector3(1.4,4.1,-22.9),6)
	await _shot("05-night-street")
	if not await _follow([Vector3(5.18,0,-20.9),Vector3(5.18,0,-9.0),STREET[2],STREET[1],STREET[0],Vector3(-6.59,0,4.03),Vector3(-6.51,0,1.26),Vector3(-6.51,0,-1.22)]):
		return
	if not _mark("home_without_transition",town.building_at(host.player.global_position)=="cottage" and host.current_world == "town"):
		return
	await _walk(Vector3(-5.10,0,-0.92),.42,5)
	await _tap_key(KEY_I)
	await _wait_frames(10)
	await _click(_inventory_placement_button("lamp_table_ceramic"))
	await _aim_player_via_mouse_motion(Vector3(-4.35,2.68,-1.45),8)
	await _tap_key(KEY_E)
	var lamps := _owned_lamps()
	if not _mark("placed_owned_lamp",lamps.size()==1 and host.inventory.get_count("lamp_table_ceramic")==0):
		return
	var root_node: Node3D = lamps[0]["root"]
	var was_on := bool(lamps[0]["enabled"])
	await _aim_player_via_mouse_motion(root_node.global_position+Vector3(0,.20,0),8)
	await _tap_key(KEY_E)
	_mark("lamp_switch",bool(lamps[0]["enabled"]) != was_on)
	await _tap_key(KEY_F5)
	_mark("town_save_written",FileAccess.file_exists(host.session_path))
	await _shot("05-home-saved")

func _street_performance() -> void:
	if not await _depart() or not await _follow(STREET):
		return
	route_clock = Time.get_ticks_usec()
	last_wall_usec = 0
	wall_samples.clear()
	draw_samples.clear()
	var count := 0
	while Time.get_ticks_usec() - route_clock < 60000000:
		if not await _follow([Vector3(4.90,0,-8.45),Vector3(5.18,0,-15.1),Vector3(5.18,0,-23.8),Vector3(5.18,0,-26.8),Vector3(5.18,0,-15.1),Vector3(4.90,0,-8.45),STREET[2]]):
			break
		count += 1
	_mark("continuous_street",count > 0 and Time.get_ticks_usec()-route_clock >= 60000000)


func _reef_compare() -> void:
	if not await _depart() or not await _enter_water():
		return
	await _walk(Vector3(37.9,0,10.45),.44,17)
	await _hold_key_sec(KEY_CTRL,.56)
	await _move_in_column(Vector3(39.6,-1.60,10.10),6,.7)
	await _aim_player_via_mouse_motion(Vector3(52.3,-5.3,10.4),7)
	var at: Vector3 = host.player.camera.global_position
	await _shot("reef-recovered")
	for mat in host.worlds.reef_water.materials:
		mat.set_shader_parameter("recovered_optics",false)
	await _shot("reef-g07-material")
	for mat in host.worlds.reef_water.materials:
		mat.set_shader_parameter("recovered_optics",true)
	_mark("same_reef_camera",at.distance_to(host.player.camera.global_position)<.09)
	await _tap_key(KEY_R)
	await _tap_key(KEY_R)
	await _wait_frames(28)
	await _shot("reef-rain-night")
	await _tap_key(KEY_F)
	await _shot("reef-rain-night-lamp")
	_mark("rain_night_light",host.lighting.current_weather=="night")

func _stress() -> void:
	if not await _depart() or not await _follow(STREET):
		return
	var start := Time.get_ticks_usec()
	var iterations := 0
	while Time.get_ticks_usec()-start < 600000000 or iterations < 10:
		if not await _visit("cafe") or not await _visit("cafe",false):
			break
		if not await _walk(Vector3(5.18,0,-15.1),.34,7):
			break
		if not await _visit("grocery") or not await _visit("grocery",false):
			break
		if not await _follow([Vector3(5.18,0,-20.90),Vector3(5.18,0,-15.1),Vector3(4.90,0,-8.45),STREET[2]]):
			break
		iterations += 1
		_mark("round_%02d" % iterations,true)
		evidence["counts_%02d" % iterations]={
			"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
			"render_bytes": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			"static_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		}
		if iterations % 5 == 0:
			await _tap_key(KEY_R)
	_mark("street_soak",iterations >= 10 and Time.get_ticks_usec()-start >= 600000000)
