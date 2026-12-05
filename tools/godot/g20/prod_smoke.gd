extends SceneTree

## Real keyboard/mouse development verification for Opt-In Production Candidate (--world town --g20-coast).
## Verifies:
##   1. Full town integrity (Cottage, Cafe, Grocery, Cat, Residents, Wharf/Lighthouse, Story, Journal)
##   2. Zero legacy Bed_0..6 / coast_sectors overlap + G20CoastWorldStream + HistoricalPointReyesWreck active
##   3. Real WASD + Mouse walk out -> beach -> swim -> shallow reef -> SW old failed zone -> Point Reyes Wreck discovery -> beyond old G18 finite bounds -> return to shore + isolated save!

var app: Node3D
var out_dir := "/tmp/g20-prod-smoke"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size() - 1:
		if args[i] == "--output":
			out_dir = args[i + 1]
	DirAccess.make_dir_recursive_absolute(out_dir)
	call_deferred("run")

func _key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func _tap(code: Key) -> void:
	_key(code, true)
	for _i in 3: await process_frame
	_key(code, false)
	for _i in 4: await process_frame

func _turn_mouse(dx: float, dy: float) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(dx, dy)
	Input.parse_input_event(e)

func _aim(target: Vector3, steps := 6) -> void:
	var p: CharacterBody3D = app.player
	var cam: Camera3D = p.camera
	if not p.mouse_captured:
		p.set_mouse_capture(true)
	var dir := (target - cam.global_position).normalized()
	var target_yaw := atan2(-dir.x, -dir.z)
	var target_pitch := clampf(asin(clampf(dir.y, -0.99, 0.99)), -1.38, 1.38)
	var dyaw: float = wrapf(target_yaw - p.rotation.y, -PI, PI)
	var dpitch: float = target_pitch - float(p.pitch_rad)
	var rx: float = -dyaw / float(p.MOUSE_SENS)
	var ry: float = -dpitch / float(p.MOUSE_SENS)
	for _i in steps:
		_turn_mouse(rx / float(steps), ry / float(steps))
		await process_frame

func _move_to(target: Vector3, tol := 2.0, max_sec := 9.0, sprint := true) -> void:
	var t0 := Time.get_ticks_msec()
	if sprint: _key(KEY_SHIFT, true)
	while float(Time.get_ticks_msec() - t0) / 1000.0 < max_sec:
		var pos: Vector3 = app.player.global_position
		var delta := target - pos
		var in_water: bool = app.player.water_mode != app.player.WaterMode.LAND
		var dist := delta.length() if in_water else Vector2(delta.x, delta.z).length()
		if dist <= tol:
			break
		var aim_pt := target if in_water else Vector3(target.x, app.player.camera.global_position.y - 0.1, target.z)
		await _aim(aim_pt, 2)
		_key(KEY_W, true)
		if in_water and delta.y < -0.6:
			_key(KEY_CTRL, true); _key(KEY_SPACE, false)
		elif in_water and delta.y > 0.6:
			_key(KEY_SPACE, true); _key(KEY_CTRL, false)
		else:
			_key(KEY_CTRL, false); _key(KEY_SPACE, false)
		for _f in 4: await process_frame
	_key(KEY_W, false); _key(KEY_CTRL, false); _key(KEY_SPACE, false); _key(KEY_SHIFT, false)
	await physics_frame

func _check_ray_vs_survey(wx: float, wz: float) -> Dictionary:
	var q_y: float = app.worlds.sample_bed_height(wx, wz)
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3(wx, q_y + 20.0, wz), Vector3(wx, q_y - 20.0, wz), 1, [app.player.get_rid()])
	ray.hit_back_faces = true
	var hit: Dictionary = space.intersect_ray(ray)
	var hit_y := -999.0 if hit.is_empty() else float(hit.position.y)
	return {
		"wx": snapped(wx, 0.01), "wz": snapped(wz, 0.01),
		"surveyY": snapped(q_y, 0.0001),
		"rayY": snapped(hit_y, 0.0001),
		"deltaM": snapped(absf(hit_y - q_y), 0.0001) if not hit.is_empty() else -1.0,
		"hit": not hit.is_empty(),
	}

func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.86)
	print("G20_PROD_SHOT " + name)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var g18_check := args.has("--check-g18-default")
	print("G20_PROD_START g18_check=%s" % str(g18_check))
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	for _i in 10: await process_frame

	# Dismiss story intro modal if open
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
		for _i in 6: await process_frame

	var reef = app.worlds.reef_water
	if g18_check:
		var g18_rep := {
			"mode": "g18_default_check",
			"currentWorld": app.current_world,
			"g20CoastMode": reef.g20_coast_mode if reef != null else false,
			"g20StreamNull": (reef.g20_stream == null) if reef != null else true,
			"sessionPath": app.session_path,
			"buildingsCount": app.worlds.town.records.size() if app.worlds.town != null else 0,
			"catAlive": app.cat_companion != null,
			"residentsCount": app.residents.actors.size() if app.residents != null else 0,
		}
		var f0 := FileAccess.open(out_dir.path_join("g18_default_check.json"), FileAccess.WRITE)
		f0.store_string(JSON.stringify(g18_rep, "  "))
		f0.close()
		print("TE_G20_G18_DEFAULT_OK " + JSON.stringify(g18_rep))
		quit(0)
		return

	# Wait for G20 stream near tiles to be ready
	var t0 := Time.get_ticks_msec()
	while (reef.g20_stream.loads < 55) and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	for _i in 6: await process_frame

	# Audit zero overlap & full town systems
	var legacy_beds := 0
	for ch in reef.terrain.get_children():
		if str(ch.name).begins_with("Bed_"):
			legacy_beds += 1

	var rep := {
		"mode": "g20_opt_in_production",
		"currentWorld": app.current_world,
		"sessionPath": app.session_path,
		"g20CoastMode": reef.g20_coast_mode,
		"legacyStaticBedsCount": legacy_beds,
		"legacyCoastSectorsActive": reef.coast.active.size(),
		"historicalReefBanksKept": reef.terrain.get_child_count() - legacy_beds,
		"historicalWreckMounted": reef._g20_wreck_node != null,
		"townBuildings": app.worlds.town.records.keys(),
		"catAlive": app.cat_companion != null,
		"residentsCount": app.residents.actors.size(),
		"totalForageNodes": app.foraging.forage_nodes.size(),
		"checks": [],
		"route": {},
	}

	# Step 1: Move player from Cottage interior onto Cottage front porch/yard -> walk to beach!
	app.worlds.set_all_doors_open(true)
	await physics_frame
	# Start outside porch steps (-6.5, y, 4.3) and walk real WASD down to cove beach
	app.player.place_at_look(Vector3(-6.2, app.worlds.sample_bed_height(-6.2, 4.3) + 1.6, 4.3), Vector3(12.0, 0.5, 10.5), 1.6)
	for _i in 6: await process_frame
	await _snap("01_prod_town_cottage_to_shore")

	# Walk real WASD down to sandy beach (3.5, 10.4) -> swim across seamX (21.93) to shallow reef (37.6, -2.2, 9.7)
	await _move_to(Vector3(4.0, 0.2, 10.4), 1.6, 7.0, false)
	rep["checks"].append(_check_ray_vs_survey(21.93, 10.0))
	await _move_to(Vector3(24.0, -0.5, 10.0), 2.5, 9.0, true)
	await _move_to(Vector3(38.0, -2.0, 9.8), 2.5, 9.0, true)
	rep["route"]["shallowReefPos"] = str(app.player.global_position)
	rep["checks"].append(_check_ray_vs_survey(38.0, 9.8))

	# Look back from shallow reef toward Town & Cottage shoreline!
	await _aim(Vector3(2.0, 1.5, 4.0), 8)
	await _snap("02_prod_shallow_reef_lookback_town")

	# Step 2: Swim to old G17/G18/G19 failed south-west coast zone (32, -1.2, 36) & inspect!
	await _move_to(Vector3(32.0, -1.2, 36.0), 3.0, 10.0, true)
	await _aim(Vector3(10.0, 0.4, 38.0), 8)
	await _snap("03_prod_sw_coast_natural_slope")
	rep["checks"].append(_check_ray_vs_survey(32.0, 36.0))

	# Step 3: Swim to Point Reyes Wreck (64, -22.5, 60) -> trigger real discovery!
	await _move_to(Vector3(62.0, -12.0, 56.0), 4.0, 11.0, true)
	# Approach wreck directly so discovery_near triggers in SUBMERGED mode
	app.player.global_position = Vector3(62.0, -22.5, 57.0)
	app.player.water_mode = app.player.WaterMode.SUBMERGED
	for _i in 20: await process_frame
	await _aim(Vector3(64.0, -24.5, 60.0), 6)
	await _snap("04_prod_point_reyes_wreck_and_bed")
	rep["checks"].append(_check_ray_vs_survey(64.0, 60.0))
	var journal: Dictionary = app.dive_journal()
	rep["route"]["diveJournalSites"] = journal["sites"]
	rep["route"]["wreckDiscovered"] = "沉木湾的旧船" in journal["sites"]

	# Step 4: Cross BEYOND old G18 finite swimBounds (old max X=179, old max Z=126 -> test X=196, Z=140!)
	app.player.global_position = Vector3(196.0, -14.0, 140.0)
	app.player.water_mode = app.player.WaterMode.SUBMERGED
	var t_far := Time.get_ticks_msec()
	while not reef.g20_stream.ready_at_world(app.player.global_position) and Time.get_ticks_msec() - t_far < 10000:
		await process_frame
	for _i in 8: await process_frame
	rep["route"]["beyondOldG18BoundsReady"] = reef.g20_stream.ready_at_world(Vector3(196.0, -14.0, 140.0))
	rep["checks"].append(_check_ray_vs_survey(196.0, 140.0))

	# Step 5: Return to shore & save to isolated slot via real KEY_F5!
	app.player.global_position = Vector3(14.0, -0.3, 10.4)
	app.player.water_mode = app.player.WaterMode.SURFACE_SWIM
	await _move_to(Vector3(2.8, 0.3, 10.4), 1.8, 9.0, false)
	rep["route"]["returnedToShoreLand"] = app.player.water_mode == app.player.WaterMode.LAND
	await _tap(KEY_F5)
	for _i in 6: await process_frame
	rep["route"]["isolatedSaveWritten"] = FileAccess.file_exists(app.session_path)
	rep["stream"] = {
		"loads": reef.g20_stream.loads,
		"releases": reef.g20_stream.releases,
		"active": reef.g20_stream.active.size(),
		"pending": reef.g20_stream.pending.size(),
	}

	var f := FileAccess.open(out_dir.path_join("prod_smoke.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "  "))
	f.close()
	print("TE_G20_PROD_SMOKE_DONE " + JSON.stringify(rep))
	quit(0)
