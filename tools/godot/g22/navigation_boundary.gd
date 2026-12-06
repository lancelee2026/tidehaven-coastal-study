extends "route.gd"
## Isolated native F9 fixture. The foam-height blocker and a failure flag are synthetic.
## The boat starts from the native route save and only moves through W/S input.

var video_start := 0
var video_frame := 0

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	boat = app.worlds.town.boat
	await _pause(1.5)
	app._dismiss_intro("skipped")
	await _capture_mouse()
	await _tap(KEY_F9)
	var stream: Node = app.worlds.reef_water.g20_stream
	var end := Time.get_ticks_msec() + 9000
	while Time.get_ticks_msec() < end and (boat.hull == null or not boat._navigation_block(boat.anchor + boat.forward() * 0.14, boat.yaw).is_empty()):
		await physics_frame
	if qa_mode == "boat-motion":
		await _record_motion()
		return
	var ahead: Vector3 = boat.forward()
	var original: Vector3 = boat.anchor
	_record("native_f9", pilot.boat_riding and boat.cargo.get("reef_scallop", 0) == 1
		and app.inventory.get_count("reef_scallop") == 0 and is_zero_approx(boat.speed))
	await _hold(KEY_W, 0.66)
	await _pause(0.84)
	_record("clear_water_moves", boat.anchor.distance_to(original) > 1.0 and boat.notice.is_empty())
	await _hold(KEY_S, 0.72)
	await _pause(0.82)

	var obstacle := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.32, 0.6, 0.32)
	shape.shape = box
	obstacle.add_child(shape)
	app.add_child(obstacle)
	var obstacle_at: Vector3 = boat.anchor + ahead * 2.38
	obstacle_at.y = app.worlds.reef_water.waterline()
	obstacle.global_position = obstacle_at
	for i in 4:
		await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(obstacle_at - ahead * 0.45, obstacle_at + ahead * 0.45, 1)
	var hit: Dictionary = app.get_world_3d().direct_space_state.intersect_ray(ray)
	var before: Vector3 = boat.anchor
	await _hold(KEY_W, 0.65)
	var advance: float = boat.anchor.distance_to(before)
	_record("physical_bow_blocks_w", hit.get("collider") == obstacle and advance < 0.12 and boat.notice.begins_with("前方有障碍"),
		{"obstaclePosition": str(obstacle_at), "independentRayHit": hit.get("collider") == obstacle, "advanceM": advance})
	obstacle.queue_free()
	for i in 4:
		await physics_frame

	var tile: Vector2i = stream.Coords.world_to_reef_tile(boat.anchor)
	var ready_before: bool = stream.ready_at_world(boat.anchor)
	stream.failed[tile] = true
	before = boat.anchor
	await _hold(KEY_W, 0.62)
	advance = boat.anchor.distance_to(before)
	_record("missing_tile_blocks_w", ready_before and advance < 0.01 and boat.notice.begins_with("海床"),
		{"tile": str(tile), "advanceM": advance})
	stream.failed.erase(tile)
	await _hold(KEY_W, 0.75)
	_record("drive_resumes", stream.ready_at_world(boat.anchor) and boat.anchor.distance_to(before) > 1.0 and boat.notice.is_empty(),
		{"advanceM": boat.anchor.distance_to(before)})
	var passed := true
	for check in checks.values():
		passed = passed and check.ok
	_write_json("native-navigation-fixture.json", {"pass": passed, "scope": "native input, isolated F9 save copy, synthetic obstacle and tile fault", "checks": checks})
	await app.request_game_exit()

func _record_motion() -> void:
	if boat.hull == null or not pilot.boat_riding:
		await app.request_game_exit()
		return
	video_start = Time.get_ticks_usec()
	RenderingServer.frame_post_draw.connect(_capture_video_frame)
	var original: Vector3 = boat.anchor
	await _hold(KEY_W, 2.6)
	await _pause(1.0)
	_record("clip_sailing", boat.anchor.distance_to(original) > 7.0)
	var side: Vector3 = boat.local_anchor(Vector3(2.6, 0, 1.35))
	await _aim_player_toward(pilot, cam, side, 20)
	await _pause(0.85)
	await _tap(KEY_E)
	_record("clip_surface_exit", not pilot.boat_riding and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM)
	await _pause(0.75)
	var target: Vector3 = boat.anchor + Vector3.UP * (boat.heave + 0.54)
	await _aim_player_toward(pilot, cam, target, 24)
	await _pause(1.45)
	await _tap(KEY_E)
	_record("clip_return", pilot.boat_riding)
	await _pause(1.5)
	RenderingServer.frame_post_draw.disconnect(_capture_video_frame)
	_write_json("motion-clip.json", {"scope": "separate native capture via injected input after F9, no performance sampling",
		"framesPerSecond": 12, "frames": video_frame, "checks": checks})
	await app.request_game_exit()

func _capture_video_frame() -> void:
	if (Time.get_ticks_usec() - video_start) * 12 < video_frame * 1000000:
		return
	var frame := root.get_texture().get_image()
	frame.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	frame.save_jpg(out_dir.path_join("frame-%04d.jpg" % video_frame), 0.8)
	video_frame += 1
