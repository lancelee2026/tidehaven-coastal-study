extends "verify_g13_quality.gd"

class Route extends "res://scripts/g08_validation.gd":
	signal done(data: Dictionary)

	func _run() -> void:
		route_clock = Time.get_ticks_usec()
		await _await_scene()
		var cat = host.cat_companion
		if await _depart():
			await _follow([Vector3(-6.52,0,2.6),Vector3(-6.51,0,.70),Vector3(-6.48,0,-1.25)])
		_mark("entered_home",host.worlds.town.building_at(host.player.global_position)=="cottage")
		await _aim_player_via_mouse_motion(Vector3(-6.48,3.7,0),5)
		if host.worlds.is_front_door_open():
			await _tap_key(KEY_E)
		var link: NavigationLink3D = host.worlds.door_nav_links.get("cottage_front_door")
		evidence["closed_door"] = {"closed":not host.worlds.is_front_door_open(),
			"link_disabled":is_instance_valid(link) and not link.enabled}
		var porch := Vector3(-5.45,2.68,1.85)
		evidence.closed_door["porch_reachable"] = cat.can_reach_position(porch)
		# Use the normal window-side walking lane around the chair/coffee-table grouping.
		await _follow([Vector3(-5.7,0,-1.24),Vector3(-5.0,0,-1.37),Vector3(-3.25,0,-1.58)])
		await _tap_key(KEY_C)
		var seated: bool = host.player.is_seated
		_mark("seated",seated)
		var initial: Vector3 = cat.global_position
		for i in 7:
			await _aim_player_via_mouse_motion(cat.pet_focus(),3)
			if i == 1 or i == 4:
				await _shot("companion-%d" % i)
			await get_tree().create_timer(.65).timeout
		evidence["companion"] = {"cat_start":str(initial),"cat_end":str(cat.global_position),
			"state":cat.state,"animation":cat.current_anim,"visited":cat.stats.visitedStates.duplicate()}
		await _aim_player_via_mouse_motion(cat.pet_focus(),6)
		var before: int = cat.stats.petAccepted
		await _tap_key(KEY_E)
		if cat.stats.petAccepted == before:
			if host.player.is_seated:
				await _tap_key(KEY_C)
			var here: Vector3 = host.player.global_position
			var toward := here.direction_to(cat.global_position)
			await _walk(cat.global_position - toward * .95, .48,4.0)
			await _aim_player_via_mouse_motion(cat.pet_focus(),6)
			await _tap_key(KEY_E)
		evidence["petted"] = cat.stats.petAccepted > before
		evidence["cat_end"] = cat.get_debug_dict()
		if host.player.is_seated:
			await _tap_key(KEY_C)
		await _tap_key(KEY_F5)
		done.emit(evidence)


func _smoke() -> void:
	var opts := OS.get_cmdline_user_args()
	var cat = game.cat_companion
	evidence["pid"] = OS.get_process_id()
	if opts.has("--g14-restart"):
		var slot: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.session_path))
		await _tap(KEY_F9)
		evidence["saved_cat"] = slot.cat
		evidence["restored_cat"] = cat.serialize()
		evidence["restored_lamp"] = _owned_lamp()
		return
	if opts.has("--g14-motion"):
		await _tap(KEY_F9)
		await _record("render")
		evidence["owned_lamp"] = _owned_lamp()
		await _tap(KEY_C)
		var asked_at: int = cat.stats.pathRequests
		var visits: int = int(cat.stats.visitedStates.get("approach",0))
		await _settle(12)
		evidence["seated_interest"] = {"seated":game.player.is_seated,"requested":cat.stats.pathRequests-asked_at,
			"approach":int(cat.stats.visitedStates.get("approach",0))-visits,"state":cat.state}
		if game.player.is_seated:
			await _tap(KEY_C)
		evidence["night_request"] = cat.command_walk_to_anchor("hearth_mat")
		await _moving_view(cat,"night-cat",4.0)
		game.lighting.set_weather("day")
		await _settle(1.2)
		evidence["day_request"] = cat.command_walk_to_anchor("sea_window_floor")
		await _moving_view(cat,"day-cat",4.0)
		return
	if opts.has("--g14-sleep-preview"):
		await _preview(cat)
		return
	await _tap(KEY_F9)
	await _record("render")
	evidence["owned_lamp"] = _owned_lamp()
	_pose(COTTAGE_EYE,COTTAGE_LOOK)
	await _settle(4)
	var states := {}
	var watch := func():
		var label: String = cat.state + "/" + cat.current_anim
		states[label] = states.get(label,0) + 1
	var distance_before: float = cat.stats.distanceWalkedM
	process_frame.connect(watch)
	await _sample("lit_cottage",30)
	process_frame.disconnect(watch)
	evidence["cat_live_during_sample"] = {"state_frame_counts":states,
		"walked_m":float(cat.stats.distanceWalkedM)-distance_before}
	await _snapshot("lit-cottage")
	game.player.set_physics_process(true)
	await _tap(KEY_F9)
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g14",game)
	evidence["input_route"] = await route.done
	route.queue_free()
	# Diagnostic moving-camera view after the normal player route. Cat remains autonomous.
	await _moving_view(cat,"night-cat",7.0)
	game.lighting.set_weather("day")
	await _settle(1.2)
	await _moving_view(cat,"day-cat",12.0)


func _owned_lamp() -> Dictionary:
	for rec in game.luminaires.entries:
		if rec.get("ownedByPlayer",false) and rec.get("catalogItemId","") == "lamp_table_ceramic":
			var lamp: Light3D = rec.primaryLight
			return {"owned":true,"on":rec.enabled,"shadows":lamp.shadow_enabled,"visible":lamp.is_visible_in_tree()}
	return {}


func _moving_view(cat, label: String, seconds: float) -> void:
	var timer := Time.get_ticks_msec()
	while Time.get_ticks_msec()-timer < seconds*1000:
		if cat.current_anim == "walk":
			break
		await process_frame
	var start: Vector3 = cat.global_position
	var yaw: float = cat.rotation.y
	var frames: Array = []
	for i in 8:
		var spot: Vector3 = cat.global_position
		_pose(spot + cat.global_basis.x*.96 + cat.global_basis.z*.22 + Vector3.UP*.63,spot+Vector3.UP*.13)
		await process_frame
		await process_frame
		root.get_texture().get_image().save_jpg(output.path_join("%s-%02d.jpg" % [label,i]),.9)
		frames.append({"at":str(spot),"yaw":cat.rotation.y,"clip":cat.current_anim,"floor":cat.is_on_floor()})
		await _settle(.17)
	evidence[label] = {"motion_m":cat.global_position.distance_to(start),"yaw_delta":wrapf(cat.rotation.y-yaw,-PI,PI),"frames":frames}


func _preview(cat) -> void:
	await _record("render")
	cat.global_position = Vector3(-3.45,2.68,-1.45)
	cat.rotation.y = -.8
	cat.force_state("idle",25)
	await physics_frame
	var spot: Vector3 = cat.global_position
	_pose(spot - cat.global_basis.x*.77 - cat.global_basis.z*.38 + Vector3.UP*.56,spot+Vector3.UP*.12)
	if not cat._lying_available or not cat._has_lying_space():
		evidence["preview"] = "unavailable"
		return
	var sequence: Array = []
	cat._enter_state("sleep",20)
	var clock := Time.get_ticks_msec()
	var interrupted := false
	var rising := false
	for i in 100:
		var elapsed := Time.get_ticks_msec()-clock
		if elapsed >= 3200 and not interrupted:
			var yaw: float = cat.rotation.y
			await _tap(KEY_E)
			evidence["interrupt"] = {"yaw_before":yaw,"yaw_after":cat.rotation.y,"state":cat.state,
				"accepted":cat.stats.petAccepted,"rejected":cat.stats.petRejected,"chirps":cat.stats.chirpsPlayed}
			interrupted = true
		if elapsed >= 5800 and not rising:
			cat._enter_state("idle",20)
			rising = true
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.resize(960,540)
		img.save_jpg(output.path_join("motion-%03d.jpg" % i),.88)
		sequence.append({"ms":elapsed,"state":cat.state,"clip":cat.current_anim,"clip_s":cat.anim_player.current_animation_position})
		await _settle(.08)
	evidence["sequence"] = sequence
