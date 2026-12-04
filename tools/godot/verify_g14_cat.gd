extends "verify_g13_quality.gd"
## Development diagnostics. The first observation leaves the production cat in control.

func _smoke() -> void:
	var cat = game.cat_companion
	if not is_instance_valid(cat):
		evidence["cat"] = "NOT_AVAILABLE"
		return
	await _record("render")
	evidence["clips"] = cat.get_animation_list_names()
	var previous := Time.get_ticks_msec()
	while Time.get_ticks_msec() - previous < 6500:
		await process_frame
	evidence["autonomous"] = cat.get_debug_dict()
	# After the unforced walk, choose an existing safe floor anchor for the
	# repeatable near view of the entire transition.
	var clear := false
	for point: Vector2 in [Vector2(-3.45,-1.45),Vector2(-4.25,-1.55),Vector2(-2.55,-2.38),Vector2(-5.15,-2.25)]:
		cat.global_position = Vector3(point.x,2.68,point.y)
		cat.rotation.y = -0.8
		cat.force_state("idle",30)
		await physics_frame
		clear = cat._has_lying_space()
		if clear:
			break
	evidence["fixture_has_clearance"] = clear
	var spot: Vector3 = cat.global_position
	var forward: Vector3 = -cat.global_basis.z
	var right: Vector3 = cat.global_basis.x
	_pose(spot + -right * .72 + forward * .43 + Vector3.UP * .53, spot + Vector3.UP * .09)
	await _settle(.3)
	await _snapshot("awake")
	if not cat._lying_available or not clear:
		await _tap(KEY_E)
		evidence["awake_pet"] = {"count":cat.stats.petAccepted,"state":cat.state}
		await _tap(KEY_F5)
		var fallback_save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.session_path))
		evidence["saved"] = fallback_save.get("cat",{})
		await _tap(KEY_F9)
		evidence["reload"] = game.cat_companion.serialize()
		evidence["sleep"] = "sitting_fallback" if not cat._lying_available else "BLOCKED_no_clearance"
		return
	cat._enter_state("sleep",10.0)
	evidence["entry"] = cat.state
	await _settle(.85)
	await _snapshot("lying-down")
	await _settle(1.3)
	evidence["sleep"] = cat.get_debug_dict()
	await _snapshot("side-lying")
	await _settle(.50)
	await _snapshot("side-breath")
	var yaw: float = cat.rotation.y
	await _tap(KEY_E)
	var e_count: int = cat.stats.petAccepted
	if cat.stats.petAccepted == 0:
		# Check the receptive branch even if the cat ignored this natural E input.
		var ray: Dictionary = game.player.get_aim_ray()
		cat.pet_cooldown = 0.0
		evidence["pet_diagnostic"] = cat.try_pet(ray.origin,ray.dir,false)
	evidence["pet_e_accepted"] = e_count == 1
	evidence["pet"] = {"count":cat.stats.petAccepted,"ignored":cat.stats.petRejected,
		"state":cat.state,"yaw_delta":cat.rotation.y-yaw,"chirps":cat.stats.chirpsPlayed}
	await _tap(KEY_F5)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(game.session_path))
	evidence["saved"] = saved.get("cat", {})
	await _tap(KEY_F9)
	await _settle(.5)
	cat = game.cat_companion
	evidence["reload"] = cat.serialize()
	cat._enter_state("idle",6.0)
	evidence["rise"] = {"state":cat.state,"duration":cat.state_duration}
	await _settle(.8)
	await _snapshot("rising")
	await _settle(1.1)
	evidence["awake"] = cat.state
	await _snapshot("after-rise")
