extends "develop.gd"
## Exact staged A/B camera transform, with the real player camera/environment.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	var mode := _arg("--g34a-case", "active")
	_set_marker("g34a_fixed_player_camera")
	await _stage(OVERVIEW_FEET)
	var direction := (OVERVIEW_LOOK - (OVERVIEW_FEET + Vector3.UP * .66)).normalized()
	var yaw := atan2(-direction.x, -direction.z)
	var pitch := asin(direction.y)
	pilot.rotation.y = yaw
	pilot.pitch_rad = pitch
	pilot.head.rotation.x = pitch
	await _pause(.35)
	checks.captured = await _photo("fixed_" + mode)
	_data["camera"] = {"type": "player.camera", "exactBasisFixture": true, "cameraTranslation": _bare(cam.global_position),
		"rotation": [cam.global_rotation.x, cam.global_rotation.y, cam.global_rotation.z], "playerFeet": _bare(pilot.global_position),
		"env": cam.environment != null, "extensionMounted": extension != null and extension.get_status().mounted}
