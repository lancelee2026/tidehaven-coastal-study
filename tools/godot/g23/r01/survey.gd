extends SceneTree
## Read-only survey and optional fixed cameras on the frozen G23 candidate.

const VIEWS := {
	"01-doorstep": [[-6.51, 4.32, 0.75], [26.0, 2.6, 4.0]],
	"02-window": [[-1.28, 4.16, -2.62], [1.8, 3.82, -2.42]],
	"03-terrace": [[-3.60, 4.45, 7.60], [9.5, 0.55, -14.0]],
	"04-return-approach": [[29.0, 1.64, -20.0], [-2.5, 3.3, -13.2]],
}

const TOWN_VIEWS := {
	"05-town-overlook": [[-60.5, 38.0, -223.0], [-28.8, 6.5, -186.0]],
	"06-saltwind-main": [[-30.0, 9.8, -173.0], [-29.6, 8.85, -188.5]],
	"07-north-terrace": [[-39.8, 8.1, -215.0], [-28.7, 8.3, -219.0]],
	"08-shore-and-reading-room": [[-16.5, 9.32, -201.0], [-22.4, 8.9, -205.4]],
}

func _initialize() -> void:
	call_deferred("_survey")

func _arg(name: String) -> String:
	var args := OS.get_cmdline_user_args()
	return args[args.find(name) + 1] if args.has(name) else ""

func _xyz(p: Vector3) -> Array:
	return [p.x, p.y, p.z]

func _bounds(points: Array) -> Array:
	var low: Vector3 = points[0]
	var high := low
	for point: Vector3 in points:
		low = low.min(point)
		high = high.max(point)
	return [_xyz(low), _xyz(high)]

func _collect(node: Node, building: Node3D, shapes: Array, road_fixtures := false) -> void:
	if node is CollisionShape3D and not node.disabled and node.shape != null:
		var carrier := node.get_parent()
		var surface := str(carrier.get_meta("surface_type", ""))
		if node.shape is BoxShape3D and not road_fixtures and surface != "terrain":
			var corners := []
			var half: Vector3 = node.shape.size * 0.5
			for x in [-1, 1]:
				for y in [-1, 1]:
					for z in [-1, 1]:
						corners.append(building.to_local(node.to_global(half * Vector3(x, y, z))))
			shapes.append({"node": str(carrier.name), "surface": surface, "local_bounds_m": _bounds(corners)})
	elif node is StaticBody3D and str(node.get_meta("surface_type", "")) in ["terrain", "shore"]:
		return
	for child in node.get_children():
		_collect(child, building, shapes, road_fixtures or child is RigidBody3D)

func _survey() -> void:
	var out := _arg("--out-dir")
	if not out.begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var town: Node3D = app.worlds.town
	if town == null or town.production_buildings.size() != 23 or town.records.size() != 5:
		quit(3)
		return
	await physics_frame
	await physics_frame
	var rows := {}
	var records: Dictionary = town.production_buildings.duplicate()
	records.merge(town.records)
	for id: String in records:
		var item: Dictionary = records[id]
		var building: Node3D = item.node
		var shapes := []
		_collect(building, building, shapes)
		var data := {"origin": _xyz(building.global_position), "yaw": building.global_rotation.y,
			"region": item.get("def", {}).get("region", app.worlds.load_world_def("cottage_a87_phase1").region), "enabled_box_shapes": shapes}
		if building.has_meta("ground_range_m"):
			var ground: Vector2 = building.get_meta("ground_range_m")
			data["footing_ground_y"] = [ground.x, ground.y]
			data["footing_bottom_y"] = building.get_meta("foundation_bottom_m")
		rows[id] = data
	var heights := []
	for z in range(-246, 49):
		var strip := []
		for x in range(-74, 73):
			strip.append(snappedf(town.supported_height(x, z), 0.001))
		heights.append(strip)
	var views := VIEWS.duplicate()
	if app.worlds.g23_r01_enabled:
		views.merge(TOWN_VIEWS)
		for seat in app.worlds.seating_spots:
			if seat.id == "cafe_wharf.sea_bench":
				views["09-cafe-sea-seat"] = [seat.sitEye, seat.lookAt]
				break
	var output := {
		"axis": "X east, Y elevation, -Z north, metres",
		"grid": {"x_min": -74, "z_min": -246, "step_m": 1, "values_z_then_x": heights},
		"buildings": rows, "semantic_points": town.data.semanticPoints, "foundations": town.data.foundations,
		"transit": town.data.transit, "waterline_y": town.data.waterline, "roads": town.data.roads,
		"views": views, "actual_doors": app.worlds.get_doors_state_dict(),
		"resident_ids":app.residents.actors.keys(), "engine": Engine.get_version_info().string, "fov_vertical_deg": 75,
	}
	var handle := FileAccess.open(out + "/survey.json", FileAccess.WRITE)
	handle.store_string(JSON.stringify(output))
	handle.close()
	if DisplayServer.get_name() == "headless":
		quit()
		return
	app._dismiss_intro("skipped")
	var camera: Camera3D = app.player.camera
	for child in app.get_children():
		if child is CanvasLayer:
			child.hide()
	camera.fov = 75
	for id: String in views:
		var pose: Array = views[id]
		camera.global_position = Vector3(pose[0][0], pose[0][1], pose[0][2])
		camera.look_at(Vector3(pose[1][0], pose[1][1], pose[1][2]))
		app.player.set_physics_process(false)
		await create_timer(2.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out + "/" + id + ".jpg", 0.88)
	await app.audio_env.stop_for_exit()
	quit()
