extends "development.gd"
## S3 development: named F9 fixtures isolate three entrances. All scored motion uses native input.

const GROCERY := "grocery_harbor"
const CAFE := "cafe_wharf"
const CAFE_KEEPER := "cafe_keeper"
const OLD_CAFE_STOP := Vector3(2.4, 0, 3.85)
const GROCERY_TIE := Vector2(-26.85,-212.45)
const HISTORICAL_STOP := Vector2(-26.64688,-213.8344)
const HALL_STREET := Vector2(-30,-187)

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	if not app.worlds.g23_r01_enabled or not app.session_path.begins_with("/tmp/") or not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	app._dismiss_intro("skipped")
	if qa_mode == "seed-access":
		_seed()
		return
	await _pause(0.7)
	await _capture_mouse()
	if qa_mode == "access-reload":
		await _reload()
		return
	if qa_mode == "access-grocery":
		await _report(await _grocery_access())
		return
	var grocery := await _grocery_access()
	var cafe := await _cafe_access()
	var hall := await _hall_access()
	await _report(grocery and cafe and hall)

func _seed() -> void:
	var fixtures := {
		"grocery": _street(GROCERY_TIE, "north_court"),
		"cafe": town.local_to_world(CAFE, Vector3(2.4,0.06,4.64)),
		"hall": _street(HALL_STREET, "saltwind_commute"),
	}
	var ok := true
	for id in fixtures:
		pilot.global_position = fixtures[id]
		if id == "cafe":
			var keeper: Node3D = app.residents.actors[CAFE_KEEPER]
			var old: Vector3 = town.local_to_world(CAFE, OLD_CAFE_STOP)
			keeper.restore({"at":[old.x,old.y,old.z],"target":4,"direction":-1,"dwell":24.0,"yaw":keeper.rotation.y})
			app.residents.relationships[CAFE_KEEPER] = ["met"]
		var saved: Dictionary = app.save_session_state(out_dir.path_join(id + ".json"))
		ok = saved.get("saved", false) and ok
	await app.audio_env.stop_for_exit()
	quit(0 if ok else 1)

func _street(at: Vector2, id: String) -> Vector3:
	return town.r01_street_point(Vector3(at.x,0,at.y),id)

func _load(id: String, expected: Vector2) -> bool:
	app.session_path = out_dir.path_join(id + ".json")
	await _tap(KEY_F9)
	await _pause(0.24)
	await _capture_mouse()
	var found := Vector2(pilot.global_position.x,pilot.global_position.z)
	return found.distance_to(expected) < 0.3

func _grocery_access() -> bool:
	if not await _load("grocery",GROCERY_TIE):
		return false
	var front := _local_xz(GROCERY,-2.4,4.65)
	var porch := _local_xz(GROCERY,-2.4,3.55)
	var inside := _local_xz(GROCERY,-2.4,1.43)
	if not await _walk([HISTORICAL_STOP,front,porch],"grocery_historical_outside_to_door",0.21):
		return false
	var door_id := "grocery_harbor.door.-2.40.2.40"
	if not app.worlds.get_doors_state_dict().get(door_id, false):
		await _aim_player_toward(pilot,cam,town.local_to_world(GROCERY,Vector3(-2.4,1.17,2.4)),24)
		await _tap(KEY_E)
	var entered: bool = await _walk([inside],"grocery_enter",0.24) and town.building_at(pilot.global_position) == GROCERY
	if entered:
		# Use the same resident service entry proven in the frozen QA trade route.
		var keeper: Node3D = app.residents.actors.grocery_keeper
		await _aim_player_toward(pilot,cam,keeper.global_position+Vector3.UP*1.40,25)
		await _tap(KEY_E)
		checks_s2.grocery_dialogue = app.residents.active_id == "grocery_keeper"
		if checks_s2.grocery_dialogue:
			await _tap(KEY_ENTER)
		checks_s2.grocery_shop_panel = app.life_ui.shop_panel.visible
		if checks_s2.grocery_shop_panel:
			await _grocery_shop_opened()
		if app.life_ui.any_panel_open():
			await _tap(KEY_ESCAPE)
			await _capture_mouse()
	checks_s2.grocery_door_and_historical_return = entered and await _walk([porch,front,HISTORICAL_STOP,GROCERY_TIE],
		"grocery_door_to_historical_lane",0.24)
	if not checks_s2.grocery_door_and_historical_return:
		return false
	var side := (front-GROCERY_TIE).normalized().orthogonal() * 0.29
	var crossed := await _walk([GROCERY_TIE+side,HISTORICAL_STOP+side,front+side],
		"grocery_oblique_inbound",0.17)
	checks_s2.grocery_oblique_both_directions = crossed and await _walk([HISTORICAL_STOP-side,GROCERY_TIE-side],
		"grocery_oblique_outbound",0.17)
	if checks_s2.grocery_oblique_both_directions:
		var door: Vector3 = town.local_to_world(GROCERY,Vector3(-2.4,1.05,2.40))
		await _aim_player_toward(pilot,cam,door,24)
		await _snap("01-grocery-north-court")
	return checks_s2.grocery_oblique_both_directions and checks_s2.get("grocery_shop_panel", false)

func _grocery_shop_opened() -> void:
	pass

func _keeper_observation(keeper: Node3D) -> Dictionary:
	var at: Vector3 = town.world_to_local(CAFE,keeper.global_position)
	return {"local":[at.x,at.y,at.z],"target":keeper.target,"direction":keeper.direction,
		"dwell":keeper.dwell,"state":keeper.state,"floor":keeper.is_on_floor(),"arrivals":keeper.arrivals}

func _cafe_access() -> bool:
	var apron := _local_xz(CAFE,2.4,4.64)
	if not await _load("cafe",apron):
		return false
	var historical: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var old: Dictionary = historical.residentLife.poses[CAFE_KEEPER]
	var former: Vector3 = town.world_to_local(CAFE,town.vector(old.at))
	var keeper: Node3D = app.residents.actors[CAFE_KEEPER]
	var migrated := _keeper_observation(keeper)
	checks_s2.cafe_before_walk = migrated
	checks_s2.cafe_old_dwell_migrated = former.distance_to(OLD_CAFE_STOP) < 0.02 and old.dwell == 24.0 		and migrated.target == 4 and migrated.direction == -1 and migrated.dwell > 22.0 		and absf(float(migrated.local[0])-3.18) < 0.08 and migrated.floor
	var door := _local_xz(CAFE,2.4,3.55)
	var inside := _local_xz(CAFE,2.4,1.43)
	if not await _walk([door],"cafe_porch_with_keeper",0.21):
		return false
	await _aim_player_toward(pilot,cam,keeper.global_position+Vector3.UP*1.25,24)
	await _tap(KEY_E)
	checks_s2.cafe_dialogue = app.residents.active_id == CAFE_KEEPER
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
	await _aim_player_toward(pilot,cam,town.local_to_world(CAFE,Vector3(2.4,1.06,2.4)),24)
	await _snap("02-cafe-porch")
	var entered: bool = await _walk([inside],"cafe_door_inbound",0.21) and town.building_at(pilot.global_position) == CAFE
	var exited: bool = entered and await _walk([door,apron],"cafe_door_outbound",0.22)
	checks_s2.cafe_after_walk = _keeper_observation(keeper)
	checks_s2.cafe_crossed_with_dwell = exited and keeper.target == 4 and keeper.dwell > 0.0
	checks_s2.cafe_relationship = app.residents.relationships.get(CAFE_KEEPER,[]) == ["met"]
	app.session_path = out_dir.path_join("s3-reload.json")
	await _tap(KEY_F5)
	checks_s2.cafe_native_f5 = FileAccess.file_exists(app.session_path)
	return checks_s2.cafe_old_dwell_migrated and checks_s2.cafe_dialogue and checks_s2.cafe_crossed_with_dwell 		and checks_s2.cafe_relationship and checks_s2.cafe_native_f5

func _hall_access() -> bool:
	if not await _load("hall",HALL_STREET):
		return false
	var entered: bool = await _walk([Vector2(-27.8,-187),Vector2(-26.85,-187),Vector2(-25.6,-187)],"tide_hall_apron_in",0.26) 		and town.building_at(pilot.global_position) == "saltwind_tide_hall"
	checks_s2.tide_hall_both_directions = entered and await _walk([Vector2(-26.9,-187),HALL_STREET],"tide_hall_apron_out",0.27)
	if checks_s2.tide_hall_both_directions:
		await _aim_player_toward(pilot,cam,Vector3(-24,8.7,-187),24)
		await _snap("03-tide-hall-unchanged-apron")
	return checks_s2.tide_hall_both_directions

func _reload() -> void:
	await _tap(KEY_F9)
	await _pause(0.25)
	var keeper: Node3D = app.residents.actors[CAFE_KEEPER]
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
	var old: Dictionary = saved.residentLife.poses[CAFE_KEEPER]
	var at := _keeper_observation(keeper)
	checks_s2.reloaded = at.target == old.target and at.direction == old.direction and absf(at.dwell - old.dwell) < 0.7 		and keeper.global_position.distance_to(town.vector(old.at)) < 0.04 and app.residents.relationships.get(CAFE_KEEPER,[]) == ["met"]
	checks_s2.reloaded_keeper = at
	var start: int = keeper.arrivals
	var deadline := Time.get_ticks_msec() + maxi(5000, ceili(keeper.dwell * 1000.0) + 9500)
	while keeper.arrivals == start and Time.get_ticks_msec() < deadline:
		await physics_frame
	checks_s2.returned_to_counter_naturally = keeper.arrivals > start and keeper.target == 0 and keeper.is_on_floor()
	checks_s2.after_patrol = _keeper_observation(keeper)
	await _report(checks_s2.reloaded and checks_s2.returned_to_counter_naturally)
