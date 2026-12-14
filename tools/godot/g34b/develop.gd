extends "../g34a/develop.gd"
## Strictly supervised G34-B development. State is observed from production actors.

var marine
var _movement: Array = []
var _samples: Array = []
var _sweeping := false


func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var on: bool = app.worlds.g34b_marine_ecology_enabled
	var present := is_instance_valid(app.worlds.g34b_marine)
	m["g34bEnabled"] = on
	m["g34bNodePresent"] = present
	if on != (_arg("--g34b-case","outer") != "rollback") or on != present:
		errors.append("G34B_FLAG_MISMATCH")
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	match _arg("--g34b-case","outer"):
		"outer": await _outer()
		"reef": await _reef_case()
		"crab": await _crab_case()
		"save", "rollback", "replay": await _compatibility()


func _surface_fixture(x: float,z: float) -> void:
	var p := Vector3(x,reef.waterline()-.43,z)
	travel_fixtures.append({"scope":"one water-column surface start for native swim", "feet":_bare(p)})
	pilot.global_position = p
	pilot.water_mode = pilot.WaterMode.SURFACE_SWIM
	pilot.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	pilot.velocity = Vector3.ZERO
	await _capture_mouse()
	await _pause(1.25)


func _descend(y: float) -> bool:
	_key(KEY_CTRL,true)
	var end := Time.get_ticks_msec()+14000
	while _stop.is_empty() and Time.get_ticks_msec() < end and pilot.global_position.y > y:
		await physics_frame
	_key(KEY_CTRL,false)
	await _pause(.18)
	return pilot.water_mode == pilot.WaterMode.SUBMERGED and pilot.global_position.y <= y+.08


func _view(id: String, label: String, distance: float) -> Dictionary:
	var target: MeshInstance3D = marine.actors[id].node
	var side := target.basis.z.normalized()
	var at := target.global_position + side*distance + Vector3.DOWN*.65
	var leg := await _swim_leg(at,.57,7.0)
	var arrive_deadline := Time.get_ticks_msec()+7600
	while cam.global_position.distance_to(target.global_position) > distance+2.1 and Time.get_ticks_msec() < arrive_deadline and _stop.is_empty():
		var local := target.global_position + target.basis.z.normalized()*distance + Vector3.DOWN*.45
		leg = await _swim_leg(local,.60,2.4)
	# Keep the actual actor within the lens using the regular mouse input helper.
	for i in 3:
		await _aim(target.global_position)
		await _pause(.12)
	var p: Vector3 = target.global_position
	var water_dist: float = cam.global_position.distance_to(p)
	var screen: Vector2 = cam.unproject_position(p)
	var saved := await _photo(label)
	return {"id":id,"distance":water_dist,"feet":_bare(pilot.global_position),"actor":_bare(p),
		"visible":target.visible and not cam.is_position_behind(p) and Rect2(Vector2.ZERO,root.size).has_point(screen),
		"camera": "player.camera","captured":saved,"approach":leg,"screen":[screen.x,screen.y]}


func _ecology_frame() -> Dictionary:
	return {"atMs":Time.get_ticks_msec(),"actorState":marine.status(),"player":_bare(pilot.global_position),
		"waterMode":pilot.water_mode, "menu":app.life_ui.any_panel_open(),"counters":_counters()}


func _outer() -> void:
	_set_marker("g34b_outer_approach")
	await _surface_fixture(81,27)
	checks.nativeDive = await _descend(-6.1)
	var status: Dictionary = marine.status()
	checks.threeOuter = status.actors.has("whale_01") and status.actors.has("dolphin_01") and status.actors.has("dolphin_02")
	if not checks.threeOuter:
		_data["missingOuter"] = status
		return
	var dolphin := await _view("dolphin_01","02_dolphin_swim",6.0)
	var whale := await _view("whale_01","01_whale_pass",12.5)
	_data["views"] = {"dolphin":dolphin,"whale":whale}
	checks.dolphinVisible = dolphin.visible and dolphin.distance < 25
	checks.whaleVisible = whale.visible and whale.distance < 28
	var sample_entry := await _swim_leg(Vector3(90,-8.15,24),.55,18.0)
	_data["outerSampleNativeEntry"] = sample_entry
	await _measure("outer",Vector3(105,-8.50,27),Vector3(82,-7.45,21))
	var observed := {}
	for id in ["dolphin_01","dolphin_02","whale_01"]:
		observed[id] = _audit_track(id)
	_data["wildlifeAudit"] = observed
	checks.continuousOuterSwim = observed.values().all(func(row): return row.movedM > 8 and row.tailPositive and row.tailNegative and row.minimumClearanceM > 1.0 and row.maxHeadingStep < .5)
	checks.onlyObservational = marine.actors.values().all(func(row): return row.node.find_children("*","CollisionObject3D",true,false).is_empty())
	await _rise()
	var from: Vector3 = pilot.global_position
	var x := from.x
	var z := from.z
	await _walk_player(x,91,.85,25)
	var far: Dictionary = marine.status()
	await _walk_player(x,z,.85,27)
	var back: Dictionary = marine.status()
	var near: Dictionary = status
	var cabin := Vector3(-6.4,4.4,-.9)
	pilot.place_at_look(cabin,cabin+Vector3.FORWARD,pilot.eye_height)
	await _pause(.65)
	var indoor: Dictionary = marine.status()
	_data["lifecycle"] = {"away":far,"return":back,"cottageFixture":indoor,"nearBefore":near,
		"indoorDetection":app.worlds.is_player_indoors(cam.global_position)}
	checks.outerReleaseReattach = far.actors.is_empty() and back.actors.has("whale_01") and back.mounts.outer > far.mounts.outer and back.cachedMeshes == far.cachedMeshes
	checks.cottageNoWildlife = indoor.actors.is_empty() and indoor.liveGroups == 0


func _reef_case() -> void:
	_set_marker("g34b_reef_approach")
	await _surface_fixture(42,10)
	checks.nativeDive = await _descend(-1.25)
	var leg := await _swim_leg(Vector3(45.2,-1.45,10.9),.45,8.0)
	var state: Dictionary = marine.status()
	checks.reefMounted = leg.arrived and state.actors.has("butterfly_01") and state.attached.size() == 3
	if not checks.reefMounted:
		_data["reefMountMissing"] = state
		return
	var fish := await _view("butterfly_01","03_copperband_at_reef",2.1)
	var shell: Dictionary = marine.shells[1]
	var contact: Vector3 = shell.contact
	var close := await _swim_leg(contact+Vector3(-1.25,.17,-.34),.28,9.0)
	await _aim(contact+shell.normal*.025)
	await _pause(.2)
	_data["shellView"] = {"capture":await _photo("04_abalone_on_rock"),"camera":"player.camera",
		"closeApproach":close,"feet":_bare(pilot.global_position),"contact":_bare(contact),"distance":cam.global_position.distance_to(contact)}
	checks.attachedShells = state.attached.all(func(row):return row.collider.begins_with("dropoff_rim_center") and row.normal[1] > .28)
	checks.fishInView = fish.visible
	_data["reefSightings"] = fish
	_data["attachments"] = state.attached
	await _measure("reef",Vector3(50.1,-1.31,9.1),Vector3(43.6,-1.33,10.9))
	var observed := {}
	for id in ["butterfly_01","butterfly_02","butterfly_03","butterfly_04"]:
		observed[id] = _audit_track(id)
	_data["wildlifeAudit"] = observed
	checks.reefFishSwimming = observed.values().all(func(row):return row.movedM > 5 and row.tailPositive and row.tailNegative and row.minimumClearanceM > .08)


func _measure(label: String, a: Vector3,b: Vector3) -> void:
	_samples.clear()
	_samples.append(_ecology_frame())
	var timer := Timer.new()
	root.add_child(timer)
	timer.wait_time = .22
	timer.timeout.connect(func(): _samples.append(_ecology_frame()))
	timer.start()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	process_frame.connect(_on_sample_frame_s2a)
	_sweeping = true
	_move_loop(a,b)
	await _window("g34b_development_"+label,13.0)
	_sweeping = false
	timer.stop()
	timer.queue_free()
	process_frame.disconnect(_on_sample_frame_s2a)
	_data["samples"] = _samples.duplicate()
	_data["measuredRoute"] = _movement.duplicate()
	var w: Dictionary = _data.windows.back()
	checks.perfShortBudget = w.fps >= 45.0 and w.frameMs.p95 <= 23.012 and _samples.all(func(s):return not s.menu and s.waterMode == pilot.WaterMode.SUBMERGED)
	var exit_wait := Time.get_ticks_msec()+8000
	while _motion_pending and _stop.is_empty() and Time.get_ticks_msec() < exit_wait:
		await _pause(.1)


var _motion_pending := false

func _move_loop(a: Vector3,b: Vector3) -> void:
	var stop := a
	_motion_pending = true
	while _sweeping and _stop.is_empty():
		_movement.append(await _swim_leg(stop,.46,7))
		stop = b if stop == a else a
	_motion_pending = false


func _audit_track(id: String) -> Dictionary:
	var moved := 0.0
	var min_clear := INF
	var min_wave := INF
	var max_turn := 0.0
	var prev := {}
	var pos_sign := false
	var neg_sign := false
	for sample in _samples:
		var a: Dictionary = sample.actorState.actors.get(id,{})
		if a.is_empty():
			continue
		var p := _point(a.xyz)
		var forward := _point(a.heading).normalized()
		var side := forward.cross(Vector3.UP).normalized()
		var kind: String = a.kind
		var half_length := 7.8 if kind=="whale" else (1.45 if kind=="dolphin" else .25)
		var half_width := 4.75 if kind=="whale" else (.50 if kind=="dolphin" else .16)
		var half_height := 2.8 if kind=="whale" else (.83 if kind=="dolphin" else .20)
		var floor_y: float = _stream_floor(p)
		var water_y: float = reef.sample_surface_y(p.x,p.z,6.0)
		for offset in [forward*half_length,-forward*half_length,side*half_width,-side*half_width]:
			var at: Vector3 = p+offset
			floor_y = maxf(floor_y,_stream_floor(at))
			water_y = minf(water_y,reef.sample_surface_y(at.x,at.z,6.0))
		if kind=="butterfly" and a.rockFloorLimit != null:
			floor_y = maxf(floor_y,float(a.rockFloorLimit)-.34)
		min_clear = minf(min_clear,p.y-half_height-floor_y)
		min_wave = minf(min_wave,water_y-p.y-half_height)
		pos_sign = pos_sign or a.flukeM > .007
		neg_sign = neg_sign or a.flukeM < -.007
		if not prev.is_empty():
			moved += p.distance_to(_point(prev.xyz))
			max_turn = maxf(max_turn,forward.angle_to(_point(prev.heading).normalized()))
		prev = a
	return {"movedM":moved,"minimumClearanceM":min_clear,"minimumSurfaceMarginM":min_wave,
		"maxHeadingStep":max_turn,"tailPositive":pos_sign,"tailNegative":neg_sign}


func _stream_floor(at: Vector3) -> float:
	return stream.sample_world_height(at.x,at.z)


func _crab_case() -> void:
	_set_marker("g34b_crab_startle")
	await _surface_fixture(31.7,13.4)
	await _descend(-1.7)
	var crab
	for actor in stream.get_active_g21_crabs():
		if actor.stable_id == "g21_crab:0:1:3":
			crab = actor
			break
	if crab == null:
		checks.existingCrabFound = false
		return
	checks.existingCrabFound = true
	_data["crabId"] = crab.stable_id
	_data["events"] = []
	for repeat in 3:
		var initial: Vector3 = crab.position
		var far:=Vector3(initial.x-4.25,maxf(-1.75,initial.y+.50),initial.z+.32)
		await _swim_leg(far,.39,8)
		var until := Time.get_ticks_msec()+5900
		while (not crab.startle_armed or crab.state != "idle") and Time.get_ticks_msec() < until and _stop.is_empty():
			await _pause(.18)
		var armed: bool = crab.startle_armed
		var before: int = crab.scares
		var armed_distance: float = pilot.global_position.distance_to(crab.position)
		if repeat==2 and crab.burrows==0:
			# Test branch only. Third approach still must re-arm and cross the natural proximity threshold.
			var seed_value := 1
			var test := RandomNumberGenerator.new()
			test.seed = seed_value
			while test.randf() >= .09:
				seed_value += 1
				test.seed = seed_value
			crab._burrow_rng.seed = seed_value
			_data["thirdAttemptRngSeedFixture"] = seed_value
		initial = crab.position
		await _swim_leg(initial+Vector3(-1.12,.46,.08),.25,8)
		await _pause(.26)
		var row := {"armedBefore":armed,"armDistanceM":armed_distance,"before":before,"after":crab.scares,
			"roll":crab.last_burrow_roll,"attempt":repeat+1,"defensePeak":crab.defense_peak,"states":[]}
		_data.events.append(row)
		var deadline := Time.get_ticks_msec()+5200
		while Time.get_ticks_msec()<deadline and _stop.is_empty():
			var state: String = crab.state
			var hidden := state=="hidden"
			row.states.append({"state":state,"xyz":_bare(crab.position),"visible":crab.visible,"catchable":crab.is_catchable(),
				"particles":crab._sand!=null and crab._sand.emitting})
			if hidden:
				break
			await _pause(.15)
		if crab.state=="hidden":
			row["collectWhileHidden"] = app.foraging.try_collect_forage_node(crab.stable_id)
			break
	checks.twoIndependentStartles = _data.events.size()>=2 and _data.events[0].after==1 and _data.events[0].roll < 0.0 and _data.events[1].armedBefore and _data.events[1].before==1 and _data.events[1].after==2
	var burrow_sample: Array = _data.events.back().states
	checks.buriedAndSand = burrow_sample.any(func(row):return row.state=="burrowing" and row.particles) and burrow_sample.any(func(row):return row.state=="hidden" and not row.visible and not row.catchable)
	checks.hiddenRejectsCollect = _data.events.back().get("collectWhileHidden",{}).get("reason")=="NOT_FOUND"
	if checks.buriedAndSand:
		var origin: Vector3 = crab.position
		await _swim_leg(origin+Vector3(-4.45,1.05,.12),.45,8)
		await _pause(3.1)
		checks.reappearedSameId = crab.reappearances >= 1 and crab.is_catchable() and crab.stable_id==_data.crabId
		_data["reappearance"] = {"state":crab.state,"position":_bare(crab.position),"count":crab.reappearances}
		if checks.reappearedSameId:
			var grab: Vector3 = crab.position
			await _swim_leg(grab+Vector3(-2.25,.37,0),.19,8.0)
			await _aim(crab.get_aim_point())
			await _photo("05_crab_returns")
			var n: int = app.inventory.get_count("reef_crab")
			await _tap(KEY_E)
			await _pause(.35)
			var after: int = app.inventory.get_count("reef_crab")
			_data["oldCrabPickup"] = {"before":n,"after":after,"inRenewable":app.inventory.renewable.has(crab.stable_id),
				"stillAvailable":app.inventory.renewable_available(crab.stable_id)}
			checks.oldPickupIfReached = after==n+1 and not app.inventory.renewable_available(crab.stable_id)


func _compatibility() -> void:
	var mode := _arg("--g34b-case","save")
	var saved := _fixture_json(app.session_path)
	if saved.get("townStory")!="g33b":
		checks.inputFixtureValid = false
		return
	var before := FileAccess.get_sha256(app.session_path)
	await _tap(KEY_F9)
	await _pause(.75)
	var restored := _snapshot_save(saved)
	checks.legacyNonemptyState = restored.values().all(func(v):return v)
	checks.fileReadOnly = before==FileAccess.get_sha256(app.session_path)
	checks.wreckAndResidentsRetained = app.residents.actors.size()==6 and is_instance_valid(extension) and is_instance_valid(hold)
	_data["firstRestore"] = restored
	if mode=="save":
		await _tap(KEY_R)
		await _pause(.21)
		checks.inducedDeviation = app.lighting.current_weather != saved.weather
		await _tap(KEY_F9)
		await _pause(.55)
		_data["secondRestore"] = _snapshot_save(saved)
		checks.nativeF9Restores = _data.secondRestore.values().all(func(v):return v)
	if mode != "replay":
		await _tap(KEY_F5)
		await _pause(.32)
		var made := _fixture_json(app.session_path)
		checks.nativeF5Compatible = made.get("townStory")=="g33b" and made.get("schemaVersion")=="2.1.0" and made.inventory.stacks==saved.inventory.stacks and made.residentLife.quests==saved.residentLife.quests and made.worldStates.town.coastalBoat.cargo==saved.worldStates.town.coastalBoat.cargo
		_data["f5Fingerprint"] = FileAccess.get_sha256(app.session_path)
	if mode=="rollback":
		await _stage(Vector3(47,-1.4,11))
		var crabs: Array = stream.get_active_g21_crabs()
		checks.rollbackLeavesBaseline = marine==null and not crabs.is_empty() and crabs.all(func(crab):return not crab._burrow_enabled)


func _snapshot_save(saved: Dictionary) -> Dictionary:
	return {"inventory":not saved.inventory.stacks.is_empty() and _same_counts(app.inventory.stacks,saved.inventory.stacks),
		"cargo":not saved.worldStates.town.coastalBoat.cargo.is_empty() and _same_counts(boat.cargo,saved.worldStates.town.coastalBoat.cargo),
		"task":not saved.residentLife.quests.is_empty() and app.residents.progress == saved.residentLife.quests,
		"relationships":not saved.residentLife.relationships.is_empty() and app.residents.relationships==saved.residentLife.relationships,
		"story":app.residents.story.facts==saved.residentLife.story.facts,
		"journal":app.dive_journal().total>0 and app.dive_journal().sites.has("沉木湾的旧船"),
		"weather":app.lighting.current_weather==saved.weather}


func _same_counts(live: Dictionary, saved: Dictionary) -> bool:
	if live.size() != saved.size():
		return false
	for id in saved:
		if not live.has(id) or int(live[id]) != int(saved[id]):
			return false
	return true
