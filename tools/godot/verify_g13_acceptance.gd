extends "verify_g13_quality.gd"
## Formal samples use the C.0.1 camera fixtures. The follow-up uses game input.

class VisualRoute extends "res://scripts/g08_validation.gd":
	signal completed(result: Dictionary)

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		var cat = host.cat_companion
		if is_instance_valid(cat):
			var start: Vector3 = cat.global_position
			await _aim_player_via_mouse_motion(start+Vector3.UP*.25,7)
			await _shot("cat-near")
			await _walk(Vector3(-6.4,0,-1.15),.25,6)
			var next: Vector3 = cat.global_position
			await _aim_player_via_mouse_motion(next+Vector3.UP*.25,7)
			await _shot("cat-second")
			evidence["cat_motion"] = {"distance_m":start.distance_to(next),"poses":[str(start),str(next)],
				"animation":cat.current_anim}
		if await _depart() and await _follow(STREET) and _mark("cafe_threshold",await _visit("cafe")):
			var town = host.worlds.town
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(-1.8,1.25,-2.4)),3)
			await _motion_check("rain-window",KEY_D)
			await _aim_player_via_mouse_motion(town.local_to_world("cafe_wharf",Vector3(2.4,1.5,2.4)),3)
			await _shot("cafe-back-turn")
			if await _visit("cafe",false):
				await _follow([Vector3(5.18,0,host.player.global_position.z),Vector3(5.18,0,-9),STREET[2],STREET[1],STREET[0],Vector3(-6.61,0,4.05)])
		if host.lighting.current_weather == "night":
			await _tap_key(KEY_R)
		if await _enter_water() and await _walk(Vector3(37.9,0,10.45),.42,18):
			await _hold_key_sec(KEY_CTRL,.67)
			_mark("reef_input_dive",host.player.water_mode == host.player.WaterMode.SUBMERGED)
			await _aim_player_via_mouse_motion(Vector3(55.0,-3.0,9.4),4)
			await _hold_key_sec(KEY_W,.4)
			await _motion_check("reef-swim",KEY_W)
			await _tap_key(KEY_R)
			await _tap_key(KEY_R)
			await _tap_key(KEY_F)
			_mark("rain_torch",host.player.held_torch.visible and host.lighting.current_weather == "night")
			await _shot("reef-torch-swim")
		completed.emit(evidence)

	func _motion_check(label: String, key: Key) -> void:
		_send_key(key,true)
		for index in 4:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(district.path_join("%s-%d.jpg" % [label,index]),.92)
		_send_key(key,false)

func _smoke() -> void:
	if OS.get_cmdline_user_args().has("--g13-visual-only"):
		await _tap(KEY_F9)
		await _settle(2)
		await _visual_route()
		return
	# The slot is a copy of G12's played and saved, already-lit player lamp.
	await _record("cafe_settings")
	await _scene_samples("cafe","final")
	await _record("cottage_settings")
	await _scene_samples("cottage","final")
	await _reef_sample()

	game.player.set_physics_process(true)
	# Reef perf leaves the test torch switched on. Return it to the normal off state.
	if game.player.held_torch.visible:
		await _tap(KEY_F)
	await _tap(KEY_F9)
	await _settle(2)
	var owned := {}
	for entry in game.luminaires.entries:
		if entry.get("ownedByPlayer",false) and entry.get("catalogItemId","") == "lamp_table_ceramic":
			owned = entry
			break
	if owned.is_empty():
		evidence["owned_lamp_gate"] = "NOT_RUN_missing_saved_lamp"
		return
	var light: Light3D = owned.primaryLight
	evidence["owned_lamp"] = {"on":owned.enabled,"visible":light.is_visible_in_tree(),
		"shadow_enabled":light.shadow_enabled,"asset":owned.assetId,
		"home":game.worlds.town.building_at(game.player.global_position)=="cottage"}
	if not (owned.enabled and light.is_visible_in_tree() and light.shadow_enabled and game.lighting.current_weather == "night"):
		return
	await _record("owned_lamp_settings")
	_pose(COTTAGE_EYE,COTTAGE_LOOK)
	await _settle(7)
	await _sample("cottage_owned_lamp",30)
	_pose(Vector3(-5.066,4.32,-.917),Vector3(-4.36,2.96,-1.45))
	await _settle(1)
	await _snapshot("owned-lamp")
	game.player.set_physics_process(true)
	await _tap(KEY_F9)
	await _settle(1.5)
	var lamp: Node3D = owned.root if is_instance_valid(owned.root) else null
	# F9 recreates the luminaires. Locate the current instance before using E.
	for entry in game.luminaires.entries:
		if entry.get("ownedByPlayer",false) and entry.get("catalogItemId","") == "lamp_table_ceramic":
			lamp = entry.root
			owned = entry
			break
	if lamp != null:
		var aim := VisualRoute.new()
		game.add_child(aim)
		aim.host = game
		await aim._aim_player_via_mouse_motion(lamp.global_position+Vector3.UP*.20,8)
		await _tap(KEY_E)
		var off: bool = not owned.enabled
		await _tap(KEY_E)
		evidence["key_lamp_toggle"] = off and owned.enabled
		aim.free()
	await super._smoke()
	await _click(game.life_ui.upsampling_setting)
	await _tap(KEY_ESCAPE)
	await _visual_route()

func _visual_route() -> void:
	await _record("visual_settings")
	if not game.lighting.upsampling_enabled or game.life_ui.any_panel_open():
		printerr("Visual check needs FSR2 enabled and no open panels")
		return
	var route := VisualRoute.new()
	game.add_child(route)
	route.start_g07("g13-visual",game)
	evidence["visual_input"] = await route.completed
