extends "development.gd"

func _extra_check() -> void:
	var mode := _arg("--g34c-case","")
	if mode in ["gear","gear720"]:
		await super._extra_check()
		await _modal_edges()
		return
	if mode == "shellview":
		await super._extra_check()
		if checks.get("shellActualViewUnlock",false):
			await _photo("iqa-abalone-observation")
		return
	if mode in ["market","renewal","coldrenewal","crab"]:
		await super._extra_check()
		return
	if mode in ["wreck","observe","boundary","whale-view"]:
		reef = app.worlds.reef_water
		stream = reef.g20_stream
		hold = app.worlds.wreck_interior
		extension = app.worlds.sea_art_a03.wreck_exploration
		marine = app.worlds.g34b_marine
		_data["fixtures"] = travel_fixtures
		_data["loop"] = []
		if mode == "wreck":
			await _wreck_smoke()
		elif mode == "observe":
			await _observe_outer()
		elif mode == "boundary":
			await _near_reef_boundaries()
		else:
			await _whale_view()
		return
	checks.acceptedCase = false

func _modal_edges() -> void:
	pilot.set_mouse_capture(false)
	await _tap(KEY_J)
	await _tap(KEY_ESCAPE)
	await _pause(.25)
	checks.uncapturedEntryStaysUncaptured = not pilot.mouse_captured and not app.life_ui.any_panel_open()
	await _capture_mouse()
	await _tap(KEY_ESCAPE)
	checks.pauseOpened = app.life_ui.is_pause_menu_open()
	await _tap(KEY_J)
	_data["modalState"] = {"pause":app.life_ui.is_pause_menu_open(),"journal":is_instance_valid(app.life_ui.journal_panel),
		"focus":root.has_focus(),"mouseCaptured":pilot.mouse_captured}
	checks.pauseRetainsFocus = app.life_ui.is_pause_menu_open() and not is_instance_valid(app.life_ui.journal_panel)

func _wreck_smoke() -> void:
	_data["fixtureScope"] = "Existing W01 surface start only; native controls after entry."
	await _surface_fixture(74.80,58.20)
	checks.nativeDescent = await _descend(-25.12)
	for target in [Vector3(71.80,-26.40,60.00),Vector3(68.50,-26.46,60.00),Vector3(67.25,-26.42,60.18)]:
		var leg := await _swim_leg(target,.28,8)
		_data.loop.append(leg)
		if not leg.arrived:
			checks.wreckEntry = false
			return
	checks.wreckEntry = true
	await _legacy_hold()
	await _legacy_harvest()

func _observe_outer() -> void:
	_set_marker("iqa_camera_observation_and_release")
	await _surface_fixture(81,27)
	checks.nativeDive = await _descend(-6.15)
	var snapshots := {}
	_data["wildlife"] = snapshots
	for id in ["whale_01","dolphin_01"]:
		if not marine.actors.has(id):
			checks[id+"Mounted"] = false
			continue
		var row: Dictionary = marine.actors[id]
		var animal: Node3D = row.node
		var species: String = row.kind
		var start := Time.get_ticks_msec()
		var track: Array = []
		var next_sample := start
		while Time.get_ticks_msec()-start < 3000 and _stop.is_empty():
			await _aim_player_toward(pilot,cam,animal.global_position,2)
			await physics_frame
			if Time.get_ticks_msec()>=next_sample:
				var target: Vector3 = animal.global_position
				var pixel := cam.unproject_position(target)
				track.append({"tMs":Time.get_ticks_msec()-start,"id":id,"eye":_bare(cam.global_position),
					"target":_bare(target),"rangeM":target.distance_to(cam.global_position),
					"pixel":[pixel.x,pixel.y],"inCamera":cam.is_position_in_frustum(target),
					"visible":animal.is_visible_in_tree(),"dwell":app.marine_journal._dwell,
					"observed":app.marine_journal.observed.duplicate()})
				next_sample += 180
		snapshots[id] = track
		checks[id+"Discovered"] = species in app.marine_journal.observed
	snapshots["readOnlyCollectionTargets"] = [app.foraging.try_collect_forage_node("whale_01").get("reason",""),
		app.foraging.try_collect_forage_node("dolphin_01").get("reason","")]
	snapshots["beforeAway"] = marine.status()
	await _rise()
	await _walk_player(92,86,1.2,28.0)
	snapshots["away"] = marine.status()
	snapshots["awayFeet"] = _bare(pilot.global_position)
	await _walk_player(81,27,1.2,28.0)
	await _descend(-6.1)
	snapshots["returned"] = marine.status()
	snapshots["returnFeet"] = _bare(pilot.global_position)
	checks.realOuterUnloadAndReload = snapshots.away.releases.outer > snapshots.beforeAway.releases.outer \
		and snapshots.returned.mounts.outer > snapshots.away.mounts.outer

func _near_reef_boundaries() -> void:
	_set_marker("iqa_reef_observation_and_inventory_boundaries")
	await _surface_fixture(42,10)
	checks.nativeDive = await _descend(-1.25)
	checks.anchors = marine.shells.size() == 3
	if not checks.anchors:
		return
	var shell: Dictionary = marine.shells[1]
	var point: Vector3 = shell.contact+shell.normal*.04
	await _aim(point)
	await _pause(1.5)
	var distance: float = point.distance_to(cam.global_position)
	checks.distantDoesNotUnlock = distance > 2.6 and not ITEM in app.marine_journal.observed
	await _reach_shell(shell)
	# Run the modal test only if approach has not already unlocked the species.
	var observations := {"distanceM":distance,"entryObserved":app.marine_journal.observed.duplicate()}
	if not ITEM in app.marine_journal.observed:
		await _tap(KEY_J)
		await _pause(1.6)
		observations["panelOpened"] = is_instance_valid(app.life_ui.journal_panel)
		observations["whileOpen"] = app.marine_journal.observed.duplicate()
		checks.openJournalBlocksDiscovery = observations.panelOpened and not ITEM in observations.whileOpen
		await _tap(KEY_ESCAPE)
	_data["observations"] = observations
	_data["stackFixture"] = "Set one isolated bag stack to its 99 limit immediately before native E. Remove fixture before normal harvest."
	var id: String = shell.id
	await _aim(point)
	var previous: Dictionary = app.inventory.renewable.get(id,{}).duplicate(true)
	app.inventory.stacks[ITEM] = 99
	await _tap(KEY_E)
	await _pause(.22)
	checks.fullStackNoGrant = app.inventory.get_count(ITEM) == 99 and app.inventory.renewable.get(id,{}) == previous
	app.inventory.stacks.erase(ITEM)
	checks.normalCatchAfterRemovingFixture = await _collect_shell(shell)
	if checks.normalCatchAfterRemovingFixture:
		await _tap(KEY_E)
		await _pause(.25)
		checks.sameGenerationNoSecondGrant = app.inventory.get_count(ITEM) == 1 and int(app.inventory.renewable[id].generation) == 1

func _whale_view() -> void:
	_set_marker("iqa_whale_within_journal_range")
	await _surface_fixture(81,27)
	checks.nativeDive = await _descend(-6.15)
	checks.mountedWhale = marine.actors.has("whale_01")
	if not checks.mountedWhale:
		return
	_data["approach"] = await _view("whale_01","iqa-whale-close",14.0)
	var target: Node3D = marine.actors.whale_01.node
	var track: Array = []
	_data["whaleTrack"] = track
	var end := Time.get_ticks_msec()+2800
	while Time.get_ticks_msec()<end and _stop.is_empty():
		await _aim_player_toward(pilot,cam,target.global_position,2)
		await _pause(.10)
		var at: Vector3 = target.global_position
		var pixel := cam.unproject_position(at)
		track.append({"atMs":Time.get_ticks_msec(),"id":"whale_01","rangeM":at.distance_to(cam.global_position),
			"visible":target.is_visible_in_tree(),"screen":[pixel.x,pixel.y],"dwell":app.marine_journal._dwell,
			"seen":app.marine_journal.observed.duplicate()})
	checks.whaleUnlocked = "whale" in app.marine_journal.observed
	await _tap(KEY_F5)
	await _pause(.25)
	checks.whalePersisted = "whale" in _fixture_json(app.session_path).get("diveObservationsV1",[])
