extends "verify_g14_acceptance.gd"

func _smoke() -> void:
	await _tap(KEY_F9)
	await _record("render")
	evidence["owned_lamp"] = _owned_lamp()
	_pose(COTTAGE_EYE, COTTAGE_LOOK)
	await _settle(4.0)
	var cat = game.cat_companion
	var states := {}
	var record_state := func():
		var state: String = cat.state + "/" + cat.current_anim
		states[state] = states.get(state, 0) + 1
	var before: float = cat.stats.distanceWalkedM
	process_frame.connect(record_state)
	await _sample("lit_cottage", 30.0)
	process_frame.disconnect(record_state)
	evidence["activity"] = {"frames":states,"distance_m":float(cat.stats.distanceWalkedM)-before}
	await _snapshot("lit-cottage")
