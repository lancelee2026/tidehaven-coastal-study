extends "develop.gd"
## Fix the observation distance with the real player camera. Animals keep their natural clocks.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	marine = app.worlds.g34b_marine
	_set_marker("g34b_live_species_camera_fixture")
	await _stage(Vector3(91,-8.2,28))
	if not marine.actors.has("whale_01"):
		checks.outerMissing = false
		return
	_data["views"] = {}
	for id in ["whale_01","dolphin_01"]:
		var node: MeshInstance3D = marine.actors[id].node
		var distance := 15.5 if id=="whale_01" else 5.6
		var side := node.basis.z.normalized()
		var feet := node.global_position+side*distance+Vector3.DOWN*.45
		if feet.y < stream.sample_world_height(feet.x,feet.z)+.7:
			feet = node.global_position-side*distance+Vector3.DOWN*.35
		await _stage(feet)
		await _capture_mouse()
		await _aim(node.global_position)
		await _pause(.15)
		var actual: float = node.global_position.distance_to(cam.global_position)
		var framed := not cam.is_position_behind(node.global_position)
		var image_name := "whale-full-body" if id=="whale_01" else "dolphin-near"
		var got := await _photo(image_name)
		_data.views[id] = {"camera": "player.camera (staged observation distance, natural moving actor)",
			"distanceM":actual,"actor":_bare(node.global_position),"feet":_bare(pilot.global_position),"foto":got}
		checks[id] = framed and node.visible and got
