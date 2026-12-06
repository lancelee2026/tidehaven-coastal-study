extends SceneTree
## Headless contract fixtures. Observers/seeded inventory here are not keyboard route evidence.

var app: Node
var args := OS.get_cmdline_user_args()
var checks := {}
var mode := ""

func _initialize() -> void:
	call_deferred("_run")

func _arg(key: String) -> String:
	var i := args.find(key)
	return args[i + 1] if i >= 0 and i + 1 < args.size() else ""

func _run() -> void:
	var slot := _arg("--g10-qa-slot")
	if not slot.begins_with("/tmp/"):
		push_error("G22 fixture requires its own isolated slot")
		quit(2)
		return
	mode = _arg("--boat-fixture")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	var boat: Node = app.worlds.town.boat
	if mode == "default":
		var candidate: Variant = JSON.parse_string(FileAccess.get_file_as_string(_arg("--boat-source")))
		_mark("default_g18", boat == null and not app.worlds.g20_coast_enabled)
		_mark("cannot_apply_g22_to_default", candidate is Dictionary and not app.validate_save_payload(candidate).valid)
		var saved: Dictionary = app.save_session_state()
		_mark("default_payload_stays_old", saved.saved and not saved.payload.worldStates.town.has("coastalBoat") and not saved.payload.player.has("aboard"))
	elif boat != null and mode == "legacy":
		var prior: Variant = JSON.parse_string(FileAccess.get_file_as_string(_arg("--boat-source")))
		if prior is Dictionary:
			prior["schemaVersion"] = "2.0.0"
			prior.worldStates.town.erase("coastalBoat")
			prior["player"] = app.player.get_pose_dict()
			var f := FileAccess.open(slot, FileAccess.WRITE)
			f.store_string(JSON.stringify(prior))
			f.close()
			var result: Dictionary = app.load_session_state()
			_mark("legacy_default_berth", result.loaded and boat.anchor == boat.berth and is_equal_approx(boat.yaw, boat.berth_yaw) and boat.cargo.is_empty() and not app.player.boat_riding)
			_mark("legacy_keeps_inventory_and_history", app.inventory.serialize().stacks == prior.inventory.stacks and app.inventory.collected_forage == prior.inventory.collectedForage)
		else:
			_mark("legacy_fixture_parse", false)
	elif boat != null and mode == "restart":
		await _restart_and_contracts(boat, slot)
	elif boat != null and mode == "obstacle":
		var loaded: Dictionary = app.load_session_state()
		_mark("reloaded", loaded.loaded)
		if loaded.loaded:
			await _physical_obstacle(boat)
	else:
		_mark("invalid_fixture_mode_or_candidate", false)
	var passed := not checks.values().has(false)
	var payload := {"pass": passed, "mode": mode, "checks": checks, "scope": "headless contracts, fixture movement and inventory seeding"}
	print("G22_CONTRACTS ", JSON.stringify(payload))
	await app.audio_env.stop_for_exit()
	quit(0 if passed else 1)

func _restart_and_contracts(boat: Node, slot: String) -> void:
	var primary := FileAccess.get_file_as_string(slot)
	var loaded: Dictionary = app.load_session_state()
	_mark("reloaded", loaded.loaded)
	if not loaded.loaded:
		return
	var saved: Dictionary = loaded.state.worldStates.town.coastalBoat
	var pilot: PlayerController = app.player
	for i in 180:
		if boat.hull != null and app.worlds.reef_water.g20_stream.ready_at_world(boat.anchor):
			break
		await physics_frame
	var original: Dictionary = boat.snapshot()
	var same_cargo: bool = original.cargo.size() == saved.cargo.size()
	for item_id in saved.cargo:
		# Godot JSON loads whole numbers as floats. Runtime inventory stores ints.
		same_cargo = same_cargo and original.cargo.get(item_id, 0) == int(saved.cargo[item_id])
	_mark("same_id_pose_yaw_and_inventory", original.id == saved.id and is_equal_approx(original.xz[0], saved.xz[0]) and is_equal_approx(original.xz[1], saved.xz[1]) and is_equal_approx(original.yaw, saved.yaw) and same_cargo and app.inventory.get_count("reef_scallop") == 0)
	_mark("safe_neutral_riding_after_restart", pilot.boat_riding and pilot.collision_layer == 0 and pilot.collision_mask == 0 and is_zero_approx(boat.speed) and boat.hull != null and Vector2(boat.anchor.x, boat.anchor.z).distance_to(Vector2(pilot.position.x, pilot.position.z)) < 0.01)

	var invalid: Dictionary = loaded.state.duplicate(true)
	invalid.worldStates.town.coastalBoat.cargo["reef_scallop"] = 33
	_mark("reject_bad_cargo_payload", not app.validate_save_payload(invalid).valid)
	invalid = loaded.state.duplicate(true)
	invalid.player.aboard = "another_boat"
	_mark("reject_bad_rider_payload", not app.validate_save_payload(invalid).valid)

	var item := "reef_scallop"
	var cargo_before: Dictionary = boat.cargo.duplicate()
	app.inventory.add_item(item, 1)
	var inv_before: Dictionary = app.inventory.serialize()
	for options in [{"simulateWriteFail": true}, {"simulateRenameFail": true}]:
		var result: Dictionary = app.transfer_boat_resource(item, true, options)
		_mark(options.keys()[0], result.reason == "SAVE_FAILED" and boat.cargo == cargo_before and app.inventory.serialize() == inv_before and FileAccess.get_file_as_string(slot) == primary)

	boat.cargo = {item: 32}
	var full: Dictionary = app.transfer_boat_resource(item, true)
	_mark("full_cargo_preserves_bag_and_file", full.reason == "CARGO_FULL" and boat.cargo_count() == 32 and app.inventory.get_count(item) == 1 and FileAccess.get_file_as_string(slot) == primary)
	boat.cargo = saved.cargo.duplicate()
	app.inventory.add_item(item, 98)
	var bag_full: Dictionary = app.transfer_boat_resource(item, false)
	_mark("full_bag_preserves_cargo_and_file", bag_full.reason == "BAG_FULL" and app.inventory.get_count(item) == 99 and boat.cargo_count() == 1 and FileAccess.get_file_as_string(slot) == primary)
	app.inventory.deserialize(loaded.state.inventory)
	_mark("no_spend_from_cargo", app.inventory.get_total_shell_value() == 0 and not app.inventory.solve_exact_payment(1).ok)
	var taken: Dictionary = app.transfer_boat_resource(item, false)
	_mark("retrieved_item_counts_once", taken.ok and app.inventory.get_count(item) == 1 and boat.cargo_count() == 0 and app.inventory.get_total_shell_value() == int(app.inventory.get_def(item).shellValue))
	app.inventory.add_item("shell_scallop", 1)
	var exchange: Dictionary = app.execute_trade_offer("offer_stoneware_cup")
	_mark("exact_exchange_consumes_retrieved_item_once", exchange.ok and app.inventory.get_total_shell_value() == 0 and app.inventory.get_count("decor_stoneware_cup") == 1 and boat.cargo_count() == 0)

	var stream: Node = app.worlds.reef_water.g20_stream
	var test_tile: Vector2i = stream.Coords.world_to_reef_tile(boat.anchor)
	var had_failure: bool = stream.failed.has(test_tile)
	stream.failed[test_tile] = true
	var block: String = boat._navigation_block(boat.anchor + boat.forward() * 0.04, boat.yaw)
	if not had_failure:
		stream.failed.erase(test_tile)
	_mark("missing_tile_blocks_before_movement", block.begins_with("海床") and boat.anchor == Vector3(original.xz[0], boat.berth.y, original.xz[1]))
	await _physical_obstacle(boat)

	var live_id: int = boat.hull.get_instance_id()
	var before_release: Dictionary = boat.snapshot()
	pilot.leave_boat(boat.anchor + Vector3(0, 3, 48), false)
	for i in 4:
		await physics_frame
	_mark("unmounted_only_instance", boat.hull == null and boat.releases == 1 and not app.worlds.town.records.has(boat.ID))
	pilot.global_position = boat.anchor + Vector3(3, 0, 0)
	for i in 12:
		await physics_frame
	_mark("remount_same_state_one_instance", boat.hull != null and boat.hull.get_instance_id() != live_id and app.worlds.town.records[boat.ID].node == boat.hull and boat.mounts == 2 and boat.snapshot() == before_release)
	_mark("mask_tracks_reloaded_moved_hull", boat.ocean.get_shader_parameter("dry_hull").is_equal_approx(Vector4(boat.anchor.x, boat.anchor.z, boat.yaw, 1.0)))

func _physical_obstacle(boat: Node) -> void:
	var forward: Vector3 = boat.forward()
	var reef: Node = app.worlds.reef_water
	var candidate: Vector3 = boat.anchor + forward * 0.14
	var clear_reason := ""
	for i in 360:
		clear_reason = boat._navigation_block(candidate, boat.yaw)
		if not clear_reason.begins_with("海床"):
			break
		await physics_frame
	var at: Vector3 = boat.anchor + forward * 2.32
	at.y = reef.waterline()
	var obstacle := StaticBody3D.new()
	obstacle.collision_layer = 1
	obstacle.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.25, 0.55, 0.25)
	shape.shape = box
	obstacle.add_child(shape)
	app.add_child(obstacle)
	obstacle.global_position = at
	for i in 3:
		await physics_frame
	var query := PhysicsRayQueryParameters3D.create(at - forward * 0.5, at + forward * 0.5, 1)
	var hit: Dictionary = app.get_world_3d().direct_space_state.intersect_ray(query)
	var blocked: String = boat._navigation_block(candidate, boat.yaw)
	var ray_hits_obstacle: bool = hit.get("collider") == obstacle
	print("G22_OBSTACLE ", JSON.stringify({"clearReason": clear_reason, "blockReason": blocked, "rayHitsObstacle": ray_hits_obstacle, "body": str(obstacle.global_position)}))
	_mark("physical_bow_obstacle_rejected", clear_reason.is_empty() and ray_hits_obstacle and blocked.begins_with("前方有障碍"))
	obstacle.queue_free()

func _mark(label: String, result: bool) -> void:
	checks[label] = result
	print("G22_FIXTURE ", label, " ", result)
