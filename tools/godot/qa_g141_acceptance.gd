extends "verify_g14_acceptance.gd"

func _smoke() -> void:
	if "--g14-restart" in OS.get_cmdline_user_args():
		await super._smoke()
		return
	var cat = game.cat_companion
	evidence["pid"] = OS.get_process_id()
	await _tap(KEY_F9)
	await _record("render")
	evidence["owned_lamp"] = _owned_lamp()
	_pose(COTTAGE_EYE, COTTAGE_LOOK)
	await _settle(4.0)
	var states := {}
	var tick := func():
		var label: String = cat.state + "/" + cat.current_anim
		states[label] = states.get(label, 0) + 1
	var before: float = cat.stats.distanceWalkedM
	process_frame.connect(tick)
	await _sample("lit_cottage", 30.0)
	process_frame.disconnect(tick)
	evidence["activity"] = {"frames":states,"distance_m":float(cat.stats.distanceWalkedM) - before}
	await _snapshot("lit-cottage")
	game.player.set_physics_process(true)
	await _tap(KEY_F9)
	var route := Route.new()
	game.add_child(route)
	route.start_g07("g141", game)
	evidence["input_route"] = await route.done
	route.queue_free()
