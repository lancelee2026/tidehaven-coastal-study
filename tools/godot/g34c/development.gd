extends "../g34b/boat_approach.gd"
## Development verification through production UI, controls and isolated saves.

const C := preload("res://scripts/dive_journal_g34c.gd")
const ITEM := "reef_abalone"

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var active: bool = app.g34c_enabled
	manifest["g34cEnabled"] = active
	manifest["g34cGear"] = is_instance_valid(app.dive_gear)
	manifest["g34cCatalog"] = app.inventory.items_def.has(ITEM)
	if active == (_arg("--g34c-case","gear") in ["off","outer-off"]) or active != manifest.g34cGear or active != manifest.g34cCatalog:
		errors.append("G34C_CANDIDATE_MISMATCH")
	var expected := Vector2i(1280,720) if _arg("--g34c-case","")=="gear720" else Vector2i(1920,1080)
	if root.size != expected:
		errors.append("C_OUTPUT_MISMATCH")
	if expected.x == 1280:
		errors.erase("DISPLAY_OR_SLOT_MISMATCH")
		errors.erase("INVALID_RESOLUTION:expected_1920x1080_got_[1280, 720]")
		if not manifest.sessionIsIsolated or manifest.cap != 60 or absf(float(manifest.scale)-.77)>.01 or manifest.vsync!=1:
			errors.append("C_720_RUNTIME_MISMATCH")
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	marine = app.worlds.g34b_marine
	var staged_backup := _arg("--g34c-backup-fixture","")
	if not staged_backup.is_empty():
		checks.isolatedBackupStaged = app.session_path==_thermal_dir+"/slot.json" \
			and DirAccess.copy_absolute(staged_backup,app.session_path+".bak")==OK
		if not checks.isolatedBackupStaged:
			return
	match _arg("--g34c-case","gear"):
		"gear", "gear720": await _gear_and_journal()
		"save", "replay", "off": await _save_contract()
		"reef", "outer", "outer-off": await _ecology_and_performance()
		"voyage": await _voyage()
		"sea-loop": await _sea_segment()
		"renewal": await _renewal()
		"crab": await _crab_recovery()
		"coldrenewal": await _cold_renewal()
		"market": await _market()
		"home-leg": await _market_to_home()
		"shellview", "after-sale-view": await _shell_view()


func _gear_and_journal() -> void:
	_set_marker("g34c_gear_native_interaction")
	var gear: Node3D = app.dive_gear
	checks.realGearMeshes = gear._kit != null and gear._tank != null and gear._mask_body != null and gear._mask_lens != null
	if not checks.realGearMeshes:
		return
	var ground := Vector3(-5.60,2.68,2.68)
	pilot.place_at_look(ground+Vector3.UP*pilot.eye_height, gear.to_global(gear.GRIP + Vector3(0,0,.22)),pilot.eye_height)
	_data["fixture"] = {"porchInitialFeet":_bare(ground)}
	await _capture_mouse()
	await _pause(.3)
	await _aim(gear.to_global(gear.GRIP + Vector3(0,0,.22)))
	await _photo("01-porch-gear")
	var aim_ray: Dictionary = pilot.get_aim_ray()
	var world_space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	checks.porchSupported = pilot.is_on_floor() and absf(pilot.global_position.y-2.68)<.12
	checks.gearAim = gear.target(aim_ray,app.foraging,world_space)
	await _tap(KEY_E)
	await _pause(.35)
	checks.nativeEquip = app.audio_env.scuba_gear_mode and not gear._tank.visible and gear._collision.disabled
	await _tap(KEY_N)
	await _pause(.35)
	checks.nativeNOff = not app.audio_env.scuba_gear_mode and gear._tank.visible and not gear._collision.disabled
	_data["gearBounds"] = _bare(gear._tank.get_aabb().size)
	_set_marker("g34c_journal_pages")
	await _tap(KEY_J)
	await _pause(.35)
	var panel: PanelContainer = app.life_ui.journal_panel
	if not is_instance_valid(panel):
		checks.journalOpened = false
		return
	var tabs := {}
	for button in panel.find_children("*", "Button",true,false):
		tabs[button.text] = button
	_data["journalTabs"] = tabs.keys()
	checks.journalOpened = tabs.has("渔获记录") and tabs.has("海洋图鉴") and tabs.has("探索足迹") and pilot.ui_input_blocked
	if not checks.journalOpened:
		return
	await _pointer_click(tabs["海洋图鉴"].get_global_rect().get_center())
	await _pause(.3)
	checks.mouseIndex = tabs["海洋图鉴"].button_pressed
	var sc: ScrollContainer = panel.find_children("*","ScrollContainer",true,false).front()
	for i in 20:
		_pointer_button(MOUSE_BUTTON_WHEEL_DOWN,true,sc.get_global_rect().get_center())
		_pointer_button(MOUSE_BUTTON_WHEEL_DOWN,false,sc.get_global_rect().get_center())
		await _pause(.025)
	await _pause(.2)
	_data["scroll"] = {"position":sc.scroll_vertical,"max":sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page}
	checks.reachedScrollEnd = sc.scroll_vertical >= sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page - 2
	await _photo("02-journal-index")
	await _tap(KEY_RIGHT)
	await _tap(KEY_ENTER)
	await _pause(.2)
	checks.keyboardTrail = tabs["探索足迹"].button_pressed
	await _tap(KEY_ESCAPE)
	await _pause(.35)
	checks.restoredMouse = not pilot.ui_input_blocked and pilot.mouse_captured and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	var before: Vector3 = pilot.global_position
	_key(KEY_W,true)
	await _pause(.3)
	_key(KEY_W,false)
	checks.worldControlRestored = pilot.global_position.distance_to(before)>.25
	_data["overlay"] = app.worlds.dive_experience.get_status()


func _pointer_click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await process_frame
	_pointer_button(MOUSE_BUTTON_LEFT,true,at)
	await process_frame
	_pointer_button(MOUSE_BUTTON_LEFT,false,at)


func _pointer_button(button: MouseButton, pressed: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = at
	event.global_position = at
	event.pressed = pressed
	Input.parse_input_event(event)


func _save_contract() -> void:
	_set_marker("g34c_l3_save_contract")
	var mode := _arg("--g34c-case","save")
	var path: String = app.session_path
	if mode == "off":
		var h := FileAccess.get_sha256(path)
		var bak_exists := FileAccess.file_exists(path+".bak")
		var bak_hash := FileAccess.get_sha256(path+".bak") if bak_exists else ""
		var loaded: Dictionary = app.load_session_state()
		var saved: Dictionary = app.save_session_state()
		checks.offProtected = loaded.reason=="INCOMPATIBLE_G34C" and saved.reason=="INCOMPATIBLE_G34C" and FileAccess.get_sha256(path)==h
		checks.offBackupProtected = FileAccess.file_exists(path+".bak")==bak_exists \
			and (not bak_exists or FileAccess.get_sha256(path+".bak")==bak_hash)
		return
	if mode == "replay":
		var base := _fixture_json(path)
		await _tap(KEY_F9)
		await _pause(.55)
		checks.crossProcess = app.marine_journal.observed==base.diveObservationsV1 and C.ABALONE_IDS.any(
			func(id): return app.inventory.collected_forage.has(id)) and app.inventory.get_count(ITEM)==0
		_data["restored"] = {"observed":app.marine_journal.observed,"journal":app.dive_journal(),"feet":_bare(pilot.global_position)}
		return
	var b_path: String = app.g34c_import_path
	var seed := _arg("--g34c-seed","")
	checks.richBFixture = not seed.is_empty() and not b_path.is_empty() and DirAccess.copy_absolute(seed,b_path)==OK
	if not checks.richBFixture:
		return
	var b_hash := FileAccess.get_sha256(b_path)
	var b := _fixture_json(b_path)
	await _tap(KEY_F9)
	await _pause(.55)
	checks.importedBReadOnly = app._g34c_imported and not FileAccess.file_exists(path) and FileAccess.get_sha256(b_path)==b_hash
	checks.oldState = _snapshot_save(b).values().all(func(v): return v)
	# L3 data fixture only: exercise an after-exchange C state without simulating gameplay.
	app.inventory.collected_forage["abalone_01"] = 1
	app.inventory.renewable["abalone_01"] = {"generation":2,"available":false,"nextAt":app.inventory.simulated_seconds+90.0}
	app.marine_journal.observed = ["dolphin"]
	_data["fixtureScope"] = "Storage matrix only: after-exchange history and whitelisted observed ID, no inventory grant."
	await _tap(KEY_F5)
	await _pause(.35)
	var good := _fixture_json(path)
	checks.nativeF5 = good.get("diveJournal")=="g34c" and good.diveObservationsV1==["dolphin"] and not good.inventory.stacks.has(ITEM)
	if not checks.nativeF5:
		return
	var original := FileAccess.get_file_as_string(path)
	var missing := good.duplicate(true)
	missing.erase("diveJournal")
	var unknown := good.duplicate(true)
	unknown.diveObservationsV1 = ["not_a_species"]
	var repeated := good.duplicate(true)
	repeated.diveObservationsV1 = ["dolphin","dolphin"]
	checks.strictFields = [missing,unknown,repeated].all(func(row): return app.validate_save_payload(row).reason=="INVALID_G34C_STATE")
	var failed: Dictionary = app.save_session_state("",{"simulateRenameFail":true})
	checks.renameFailureProtects = not failed.saved and original==FileAccess.get_file_as_string(path) and not FileAccess.file_exists(path+".bak")
	_write_fixture(path+".bak",JSON.stringify(b))
	var mixed: Dictionary = app.load_session_state()
	var refused: Dictionary = app.save_session_state()
	checks.mixedPairPreserved = not mixed.loaded and not refused.saved and _fixture_json(path+".bak")==b and original==FileAccess.get_file_as_string(path)
	_write_fixture(path+".bak",original)
	_write_fixture(path,"{corrupt")
	var recovered: Dictionary = app.load_session_state()
	checks.corruptBackupReadOnly = recovered.loaded and recovered.recoveredFromBackup and FileAccess.get_file_as_string(path)=="{corrupt"
	checks.repairAfterRecovery = app.save_session_state().saved and _fixture_json(path).diveObservationsV1==["dolphin"]
	checks.bNeverOverwritten = FileAccess.get_sha256(b_path)==b_hash
	_data["fixtureOutput"] = _fixture_json(path).get("diveJournal")


func _write_fixture(path: String, text: String) -> void:
	assert(path.begins_with(_thermal_dir+"/"))
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _ecology_and_performance() -> void:
	var outer := _arg("--g34c-case","reef") in ["outer","outer-off"]
	_data["fixtures"] = travel_fixtures
	if outer:
		await _surface_fixture(81,27)
		checks.dived = await _descend(-6.2)
		checks.outerMounted = marine.actors.has("whale_01") and marine.actors.has("dolphin_02")
		if not checks.outerMounted:
			return
		_data["whalePlayerCamera"] = await _view("whale_01","03-outer-gear-whale",13.0)
	else:
		await _surface_fixture(42,10)
		checks.dived = await _descend(-1.3)
		checks.anchors = marine.shells.size()==3
		if not checks.anchors:
			return
		_data["reefPlayerCamera"] = await _view("butterfly_01","03-reef-gear",2.2)
		await _track_observation("butterfly_01")
		var shell: Dictionary = marine.shells[1]
		await _reach_shell(shell)
		# Native E rolls a full-stack rejection; isolated fixture is released before the actual catch.
		app.inventory.stacks[ITEM] = 99
		await _tap(KEY_E)
		await _pause(.2)
		checks.nativeFullStackReject = app.inventory.get_count(ITEM)==99 and not app.inventory.renewable.has(shell.id)
		app.inventory.stacks.erase(ITEM)
		await _photo("04-abalone-before")
		checks.nativeAbalone = await _collect_shell(shell)
		assert(shell.id in C.ABALONE_IDS)
		_data["collectedActual"] = {"id":shell.id,"count":app.inventory.get_count(ITEM),"journal":app.dive_journal()}
		await _tap(KEY_F5)
		checks.actualObservationSaved = "butterfly" in _fixture_json(_thermal_dir+"/slot.json").get("diveObservationsV1", [])
	await _tap(KEY_N)
	await _pause(.25)
	checks.scubaOn = app.audio_env.scuba_gear_mode
	await _tap(KEY_Y)
	await _pause(.35)
	checks.yIndependent = app.audio_env.scuba_gear_mode and not app.worlds.dive_experience.mask_rim_enabled
	var breath_start: int = app.worlds.dive_experience.breaths_synced
	await _swim_leg(Vector3(90,-8.15,24) if outer else Vector3(45.2,-1.45,10.9),.55,15)
	await _measure("c_"+_arg("--g34c-case","reef"),
		Vector3(104,-8.2,27) if outer else Vector3(50.1,-1.31,9.1),
		Vector3(83,-7.5,21) if outer else Vector3(43.6,-1.32,10.9))
	_data["scuba"] = app.worlds.dive_experience.get_status()
	checks.actualBreaths = app.worlds.dive_experience.breaths_synced - breath_start >= 2
	await _rise()
	await _pause(.50)
	checks.surfaceCleared = app.worlds.dive_experience.last_active_bubbles==0


func _track_observation(id: String) -> void:
	var target: Node3D = marine.actors[id].node
	var deadline := Time.get_ticks_msec() + 2700
	while Time.get_ticks_msec() < deadline and not "butterfly" in app.marine_journal.observed and _stop.is_empty():
		await _aim_player_toward(pilot, cam, target.global_position, 2)
		await physics_frame
	checks.observedInActualView = "butterfly" in app.marine_journal.observed
	_data["observation"] = {"id":id,"distanceM":cam.global_position.distance_to(target.global_position),
		"inCamera":cam.is_position_in_frustum(target.global_position),"observed":app.marine_journal.observed.duplicate()}


func _shell_view() -> void:
	_set_marker("g34c_stationary_real_observation")
	_data["fixtures"] = travel_fixtures
	if _arg("--g34c-case","") == "after-sale-view":
		await _tap(KEY_F9)
		await _pause(.55)
		checks.loadedActualExchangeHistory = app.inventory.get_count(ITEM)==0 and int(app.dive_journal().counts.get(ITEM,0))==1
		if not checks.loadedActualExchangeHistory:
			return
	await _surface_fixture(42,10)
	await _descend(-1.25)
	checks.anchorsForObservation = marine.shells.size()==3
	if not checks.anchorsForObservation:
		return
	var shell: Dictionary = marine.shells[1]
	var target: Vector3 = shell.contact + shell.normal*.04
	await _reach_shell(shell)
	await _aim(cam.global_position + (cam.global_position-target)*3)
	await _pause(1.4)
	checks.behindCameraDidNotUnlock = not ITEM in app.marine_journal.observed
	await _aim(target)
	await _pause(2.1)
	var eye := cam.global_position
	_data["observation"] = {"screen":[cam.unproject_position(target).x,cam.unproject_position(target).y],
		"distanceM":eye.distance_to(target),"current":cam.is_current(),"focus":root.has_focus(),
		"mode":pilot.water_mode,"mouse":pilot.mouse_captured,"menu":app.life_ui.any_panel_open(),
		"directLOS":app.foraging._has_clear_line_of_sight(pilot.get_world_3d().direct_space_state,eye,target,.045),
		"dwellS":app.marine_journal._dwell,"observed":app.marine_journal.observed.duplicate()}
	checks.shellActualViewUnlock = ITEM in app.marine_journal.observed
	await _tap(KEY_F5)
	await _pause(.35)
	var saved := _fixture_json(_thermal_dir+"/slot.json")
	checks.shellObservationSaved = ITEM in saved.get("diveObservationsV1", [])
	if _arg("--g34c-case","") == "after-sale-view":
		checks.savedRealObservationWithSaleHistory = checks.shellObservationSaved and not saved.inventory.stacks.has(ITEM) \
			and C.ABALONE_IDS.any(func(id): return saved.inventory.collectedForage.has(id))


func _reach_shell(shell: Dictionary) -> Dictionary:
	var site: Vector3 = shell.contact
	var leg := await _swim_leg(site + Vector3(-1.25,.17,-.34),.28,11)
	await _aim(site + shell.normal * .04)
	await _pause(.18)
	return leg


func _collect_shell(shell: Dictionary) -> bool:
	var before: int = app.inventory.get_count(ITEM)
	var aim: Dictionary = pilot.get_aim_ray()
	var target: Dictionary = app.foraging.find_forage_target(aim.origin,aim.dir,2.6,pilot.get_world_3d().direct_space_state,true)
	_data["lastTarget"] = {"expected":shell.id,"actual":target.get("id", ""),"feet":_bare(pilot.global_position)}
	await _tap(KEY_E)
	await _pause(.27)
	return target.get("id")==shell.id and app.inventory.get_count(ITEM)==before+1


func _voyage() -> void:
	_set_marker("g34c_home_to_berth")
	_data["loop"] = []
	await _capture_mouse()
	var porch_exit := [Vector3(-6.48,0,-1.12),Vector3(-6.52,0,2.60)]
	var dock_route := [Vector3(-6.61,0,4.05),Vector3(-4.2,0,6.4),Vector3(-1.2,0,8.8),Vector3(2.55,0,5.8),
		Vector3(2.55,0,1.45),Vector3(3.45,0,-5.7),Vector3(5.18,0,-8.6),
		Vector3(5.18,0,-17.7),Vector3(5.15,0,-23.8),Vector3(8.3,0,-23.8),
		Vector3(13.9,0,-23.8),Vector3(15.75,0,-23.8)]
	if not await _walk_route(porch_exit,.33,false):
		checks.homeExit = false
		return
	checks.homeExit = true
	await _walk_player(-5.60,2.68,.38,5.0)
	await _aim(app.dive_gear.to_global(Vector3(0,.36,.22)))
	await _tap(KEY_E)
	checks.actualHomeGear = app.audio_env.scuba_gear_mode
	await _tap(KEY_N)
	await _walk_player(-6.48,2.6,.36,5.0)
	if not await _walk_route(dock_route,.4,true):
		checks.walkedOriginalBerth = false
		return
	await _boat_to_habitats(dock_route)


func _sea_segment() -> void:
	_set_marker("g34c_original_berth_segment")
	var dock: Vector3 = boat.dock_hint
	pilot.place_at_look(dock+Vector3.UP*pilot.eye_height,boat.anchor+Vector3.UP*.42,pilot.eye_height)
	_data["fixtureScope"] = "Only the player's starting position at the original dock; the unchanged boat starts at its original berth."
	_data["originalDock"] = {"player":_bare(dock),"boat":_bare(boat.anchor),"berth":_bare(boat.berth)}
	await _capture_mouse()
	await _pause(.45)
	await _boat_to_habitats([])


func _boat_to_habitats(dock_route: Array) -> void:
	await _aim(boat.anchor+Vector3.UP*.42)
	var hull: int = boat.hull.get_instance_id()
	await _tap(KEY_E)
	await _pause(.35)
	checks.walkedOriginalBerth = pilot.boat_riding
	if not pilot.boat_riding:
		return
	var trace: Array = []
	_set_marker("g34c_native_boat_observation")
	for target in [Vector3(47,0,boat.berth.z),Vector3(77,0,12),Vector3(90,0,25)]:
		if not await _sail_habitat(target,trace):
			_data["sailing"] = trace
			checks.outerBoating = false
			return
	checks.outerBoating = true
	await _pause(.85)
	await _tap(KEY_E)
	await _pause(.38)
	checks.nativeFreeDive = await _descend(-6.05) and not app.audio_env.scuba_gear_mode
	await _tap(KEY_N)
	checks.nativeWaterGear = app.audio_env.scuba_gear_mode
	var views: Array = []
	for id in ["whale_01","dolphin_01","dolphin_02"]:
		if not marine.actors.has(id):
			continue
		var target: Node3D = marine.actors[id].node
		await _aim(target.global_position)
		await _pause(.65)
		views.append({"id":id,"feet":_bare(target.global_position),"inCamera":cam.is_position_in_frustum(target.global_position)})
	_data["boatViews"] = views
	checks.observedRealWhaleAndDolphins = views.size()==3 and views.all(func(row): return row.inCamera)
	checks.sameOuterHull = await _reboard(hull)
	if not checks.sameOuterHull:
		return
	_set_marker("g34c_native_reef_harvest")
	if not await _sail_habitat(Vector3(52,0,10.5),trace):
		checks.sailedToReef = false
		return
	checks.sailedToReef = true
	await _pause(.85)
	await _tap(KEY_E)
	await _pause(.35)
	await _descend(-1.34)
	if marine.shells.size()!=3:
		checks.loopAnchors = false
		return
	var shell: Dictionary = marine.shells[1]
	await _reach_shell(shell)
	checks.loopHarvest = await _collect_shell(shell)
	if not checks.loopHarvest:
		return
	await _tap(KEY_J)
	await _pause(.2)
	checks.loopJournal = is_instance_valid(app.life_ui.journal_panel) and int(app.dive_journal().counts.get(ITEM,0))==1
	await _tap(KEY_ESCAPE)
	await _pause(.23)
	checks.sameReefHull = await _reboard(hull)
	if not checks.sameReefHull:
		return
	await _cargo_checks()
	_set_marker("g34c_real_port_return")
	_data["sailing"] = trace
	if not await _sail_habitat(Vector3(29,0,boat.berth.z),trace) or not await _turn_boat(boat.berth_yaw):
		checks.dockedAtBerth = false
		return
	var time_limit := Time.get_ticks_msec()+14000
	_key(KEY_S,true)
	while boat.anchor.x > boat.berth.x+.68 and Time.get_ticks_msec()<time_limit and _stop.is_empty():
		await physics_frame
	_key(KEY_S,false)
	await _pause(.7)
	await _tap(KEY_E)
	await _pause(.3)
	checks.dockedAtBerth = not pilot.boat_riding and pilot.water_mode==pilot.WaterMode.LAND
	_data["portExit"] = {"feet":_bare(pilot.global_position),"boat":_bare(boat.anchor),"hull":hull}
	_write_report()
	if not checks.dockedAtBerth or dock_route.is_empty():
		return
	var port_walk := dock_route.slice(6)
	port_walk.reverse()
	if not await _walk_route(port_walk,.58,true):
		checks.portToCommute = false
		return
	checks.portToCommute = true
	await _town_and_return()


func _walk_route(points: Array, tolerance: float, sprint: bool) -> bool:
	for point: Vector3 in points:
		if not _stop.is_empty():
			return false
		var arrived := await _move_toward_xz(pilot,cam,point,tolerance,10.0,sprint)
		_data["loop"].append({"atMs":Time.get_ticks_msec(),"goal":_bare(point),"foot":_bare(pilot.global_position),"arrived":arrived})
		if not arrived:
			return false
	return true


func _reboard(hull: int) -> bool:
	await _rise()
	var edge: Vector3 = boat.local_anchor(Vector3(1.46,0,0))
	await _walk_player(edge.x,edge.z,.5,14)
	await _aim(boat.anchor+Vector3.UP*.44)
	await _tap(KEY_E)
	await _pause(.35)
	return pilot.boat_riding and boat.hull.get_instance_id()==hull


func _turn_boat(heading: float) -> bool:
	var deadline := Time.get_ticks_msec()+9500
	while Time.get_ticks_msec()<deadline and _stop.is_empty():
		var error := wrapf(heading-float(boat.yaw),-PI,PI)
		_key(KEY_A,error>.075)
		_key(KEY_D,error<-.075)
		if absf(error)<.08:
			break
		await physics_frame
	_key(KEY_A,false)
	_key(KEY_D,false)
	return absf(wrapf(heading-float(boat.yaw),-PI,PI))<.13


func _cargo_checks() -> void:
	var saved_cargo: Dictionary = boat.cargo.duplicate()
	var initial: int = app.inventory.get_count(ITEM)
	var original_sha := FileAccess.get_sha256(app.session_path)
	boat.cargo = {"shell_scallop":32}
	var full: Dictionary = app.transfer_boat_resource(ITEM,true)
	boat.cargo = saved_cargo.duplicate()
	checks.fullCargoReject = full.reason=="CARGO_FULL" and app.inventory.get_count(ITEM)==initial
	var failed: Dictionary = app.transfer_boat_resource(ITEM,true,{"simulateWriteFail":true})
	checks.cargoWriteRollback = not failed.ok and app.inventory.get_count(ITEM)==initial and boat.cargo==saved_cargo and FileAccess.get_sha256(app.session_path)==original_sha
	await _tap(KEY_I)
	await _pause(.35)
	var pick: OptionButton = app.life_ui.cargo_pick
	var cargo_choice := -1
	for i in pick.item_count:
		if pick.get_item_metadata(i)==ITEM:
			cargo_choice = i
			break
	if cargo_choice<0:
		checks.cargoUI = false
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
		return
	pick.select(cargo_choice)
	app.life_ui._refresh_cargo_buttons()
	var put: Button = app.life_ui.cargo_put
	var take: Button = app.life_ui.cargo_take
	for control in [put,take]:
		var scroll: ScrollContainer = _scroll_ancestor(control)
		if scroll != null:
			scroll.ensure_control_visible(control)
			await process_frame
		await _pointer_click(control.get_global_rect().get_center())
		await _pause(.32)
		if control == put:
			checks.stowActual = app.inventory.get_count(ITEM)==initial-1 and boat.cargo.get(ITEM,0)==1
	checks.cargoUI = app.inventory.get_count(ITEM)==initial and not boat.cargo.has(ITEM)
	await _tap(KEY_ESCAPE)
	await _capture_mouse()


func _scroll_ancestor(node: Node) -> ScrollContainer:
	var at := node.get_parent()
	while at != null and not at is ScrollContainer:
		at = at.get_parent()
	return at as ScrollContainer


func _town_and_return() -> void:
	_set_marker("g34c_town_existing_shop")
	var town: Node3D = app.worlds.town
	var road: Array = []
	for row in town.correction.roads:
		if row.id=="saltwind_commute":
			for at in row.points:
				road.append(Vector3(at[0],0,at[2]))
			break
	if road.is_empty():
		checks.roadFound = false
		return
	checks.fullCommute = await _walk_route(road,.75,true)
	if not checks.fullCommute:
		return
	var shop := "grocery_harbor"
	var front: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,4.65))
	var porch: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,3.55))
	var inside: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,1.43))
	var tie := Vector3(-26.85,0,-212.45)
	if not await _walk_route([tie,front,porch],.29,false):
		checks.shopArrival = false
		return
	if not app.worlds.get_doors_state_dict().get("grocery_harbor.door.-2.40.2.40",false):
		await _aim(town.local_to_world(shop,Vector3(-2.4,1.17,2.4)))
		await _tap(KEY_E)
	checks.shopArrival = await _walk_route([inside],.28,false) and town.building_at(pilot.global_position)==shop
	if not checks.shopArrival:
		return
	await _exchange_here()
	await _return_home([porch,front,tie], road)


func _market_to_home() -> void:
	_set_marker("g34c_shop_to_house")
	await _tap(KEY_F9)
	await _pause(.5)
	await _capture_mouse()
	var town: Node3D = app.worlds.town
	var shop := "grocery_harbor"
	checks.postSaleNativeStart = town.building_at(pilot.global_position)==shop \
		and int(app.dive_journal().counts.get(ITEM,0))==1 and app.inventory.get_count(ITEM)==0
	if not checks.postSaleNativeStart:
		return
	_data["loop"] = []
	var road: Array = []
	for row in town.correction.roads:
		if row.id == "saltwind_commute":
			for at in row.points:
				road.append(Vector3(at[0],0,at[2]))
			break
	var apron: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,3.55))
	var front: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,4.65))
	_data["fixtureScope"] = "Natural F9 from the saved real shop deal, no player relocation; native walk back over the existing town road."
	await _return_home([apron,front,Vector3(-26.65,0,-213.83),Vector3(-26.85,0,-212.45)], road)


func _return_home(shop_exit: Array, road: Array) -> void:
	_set_marker("g34c_native_return_home")
	if road.is_empty() or not await _walk_route(shop_exit,.43,false):
		checks.returnHome = false
		return
	road.reverse()
	checks.returnedOverTownRoad = await _walk_route(road,.75,true)
	if not checks.returnedOverTownRoad:
		checks.returnHome = false
		return
	checks.returnHome = await _walk_route([Vector3(3.45,0,-5.7),Vector3(2.55,0,1.45),
		Vector3(-.6,0,3.65),Vector3(-6.61,0,4.05),Vector3(-6.48,0,2.6),Vector3(-6.48,0,-.9)],.42,false)
	if checks.returnHome:
		await _tap(KEY_F5)
		await _photo("05-home-return")


func _exchange_here() -> void:
	var keeper: Node3D = app.residents.actors.grocery_keeper
	await _aim(keeper.global_position+Vector3.UP*1.38)
	await _tap(KEY_E)
	await _pause(.3)
	for button in app.life_ui.dialogue_panel.find_children("*","Button",true,false):
		if button.is_visible_in_tree() and "兑换清单" in button.text:
			await _pointer_click(button.get_global_rect().get_center())
			break
	await _pause(.22)
	checks.shopNative = app.life_ui.shop_panel.visible
	var before := [app.inventory.get_count(ITEM), app.inventory.get_total_shell_value(), app.inventory.get_count("decor_stoneware_cup")]
	if checks.shopNative:
		var reject: Dictionary = app.inventory.try_trade_offer("offer_stoneware_cup", true)
		checks.exchangeGrantRollback = not reject.ok and before == [app.inventory.get_count(ITEM),
			app.inventory.get_total_shell_value(), app.inventory.get_count("decor_stoneware_cup")]
		for button in app.life_ui.shop_offers_box.find_children("*","Button",true,false):
			if button.get_meta("offer_id","")=="offer_stoneware_cup" and not button.disabled:
				_scroll_ancestor(button).ensure_control_visible(button)
				await process_frame
				await _pointer_click(button.get_global_rect().get_center())
				await _pause(.30)
				break
	var after := [app.inventory.get_count(ITEM), app.inventory.get_total_shell_value(), app.inventory.get_count("decor_stoneware_cup")]
	_data["exchange"] = {"before":before,"after":after,"journal":app.dive_journal()}
	checks.exactAbaloneExchange = after==[before[0]-1,before[1]-2,before[2]+1] and app.dive_journal().counts.get(ITEM)==1
	if checks.exactAbaloneExchange:
		await _photo("05-actual-exchange")
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
		await _capture_mouse()
	_write_report()


func _market() -> void:
	_set_marker("g34c_native_cargo_and_market")
	await _tap(KEY_F9)
	await _pause(.5)
	checks.actualPriorCatchLoaded = app.inventory.get_count(ITEM)==1
	if not checks.actualPriorCatchLoaded:
		return
	_data["fixtureScope"] = "Original native E catch from the earlier supervised reef run, loaded via F9. Player-only travel fixtures at the original berth and grocery access."
	var dock: Vector3 = boat.dock_hint
	pilot.place_at_look(dock+Vector3.UP*pilot.eye_height,boat.anchor+Vector3.UP*.42,pilot.eye_height)
	await _capture_mouse()
	await _pause(.4)
	await _aim(boat.anchor+Vector3.UP*.42)
	await _tap(KEY_E)
	await _pause(.4)
	checks.cargoDockBoard = pilot.boat_riding
	if checks.cargoDockBoard:
		await _cargo_checks()
		await _tap(KEY_E)
		await _pause(.5)
	_data["loop"] = []
	var town: Node3D = app.worlds.town
	var shop := "grocery_harbor"
	var porch: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,3.55))
	var doorway: Vector3 = town.local_to_world(shop,Vector3(-2.4,1.17,2.4))
	var inside: Vector3 = town.local_to_world(shop,Vector3(-2.4,0,1.43))
	porch.y = town.records[shop].node.global_position.y + .12
	pilot.place_at_look(porch+Vector3.UP*pilot.eye_height,doorway,pilot.eye_height)
	await _capture_mouse()
	await _pause(.6)
	if not app.worlds.get_doors_state_dict().get("grocery_harbor.door.-2.40.2.40",false):
		await _aim(doorway)
		await _tap(KEY_E)
	checks.shopArrival = await _walk_route([inside],.28,false) and town.building_at(pilot.global_position)==shop
	if checks.shopArrival:
		await _exchange_here()
		await _tap(KEY_F5)
		await _pause(.4)
		var after := _fixture_json(_thermal_dir+"/slot.json")
		checks.actualHistoryOnlySaved = not after.get("inventory", {}).get("stacks", {}).has(ITEM) \
			and after.get("inventory", {}).get("collectedForage", {}).keys().any(func(key): return key in C.ABALONE_IDS)


func _renewal() -> void:
	_set_marker("g34c_renewal_real_simulation")
	_data["fixtures"] = travel_fixtures
	await _surface_fixture(42,10)
	await _descend(-1.25)
	if marine.shells.size()!=3:
		checks.renewalAnchors = false
		return
	var shell: Dictionary = marine.shells[1]
	var origin: Vector3 = shell.contact
	var id: String = shell.id
	await _reach_shell(shell)
	checks.firstGeneration = await _collect_shell(shell)
	if not checks.firstGeneration:
		return
	var record: Dictionary = app.inventory.renewable[id]
	var start_at: float = record.nextAt-90.0
	await _rise()
	await _walk_player(50,51,1.1,23.0)
	var away: Dictionary = marine.status()
	checks.releasedAndUnavailable = not away.actors.has("butterfly_01") and not app.inventory.renewable_available(id)
	await _walk_player(47,12,1.1,23.0)
	await _descend(-1.3)
	await _reach_shell(shell)
	await _tap(KEY_E)
	checks.remountNoDuplicate = app.inventory.get_count(ITEM)==1 and not app.inventory.renewable_available(id)
	_data["beforeTime"] = _renewal_row(id,origin,start_at)
	_write_report()
	while app.inventory.simulated_seconds < float(record.nextAt)+.15 and _stop.is_empty():
		await _pause(.25)
	_data["timeOnly"] = _renewal_row(id,origin,start_at)
	checks.timeOnlyCannotRenew = not app.inventory.renewable_available(id) and pilot.water_mode!=pilot.WaterMode.LAND
	await _rise()
	await _walk_player(8,12,1.2,22.0)
	await _pause(1.25)
	_data["afterLanding"] = _renewal_row(id,origin,start_at)
	checks.landedAndReactivated = pilot.water_mode==pilot.WaterMode.LAND and origin.distance_to(pilot.global_position)>22.0 and app.inventory.renewable_available(id)
	_write_report()
	if not checks.landedAndReactivated:
		return
	# The preceding segment proves actual travel, unload, remount and qualifying land.
	# For the separate second E assertion, return the player to the original water column.
	await _surface_fixture(42,10)
	await _descend(-1.3)
	shell = {}
	for mounted in marine.shells:
		if mounted.id == id:
			shell = mounted
			break
	if shell.is_empty():
		checks.secondGeneration = false
		return
	await _reach_shell(shell)
	checks.secondGeneration = await _collect_shell(shell)
	checks.actualCountAndGeneration = app.inventory.get_count(ITEM)==2 and int(app.inventory.renewable[id].generation)==2 and int(app.dive_journal().counts.get(ITEM,0))==2
	_data["secondCatch"] = _renewal_row(id,origin,start_at)


func _renewal_row(id: String, at: Vector3, start: float) -> Dictionary:
	var item := "reef_crab" if id.begins_with("g21_crab:") else ITEM
	return {"timeSinceCatch":app.inventory.simulated_seconds-start,"distance":pilot.global_position.distance_to(at),
		"mode":pilot.water_mode,"feet":_bare(pilot.global_position),"availability":app.inventory.renewable_available(id),
		"resource":app.inventory.renewable[id].duplicate(),"count":app.inventory.get_count(item)}

func _cold_renewal() -> void:
	_set_marker("g34c_cold_land_renewal")
	checks.coldNoLiveShells = marine.shells.is_empty()
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
	await _tap(KEY_F9)
	await _pause(.5)
	var id := ""
	for known_id in C.ABALONE_IDS:
		if app.inventory.renewable.has(known_id):
			id = known_id
			break
	checks.coldIsolatedLoaded = not id.is_empty()
	if not checks.coldIsolatedLoaded:
		return
	_data["fixtureScope"] = "Cross-process F9 of the actual earlier E catch. Only player pose and time edited in the isolated copy, to start at home just before natural renewal. No reef visit before the cold-ashore assertion."
	checks.coldInitiallyUnavailable = not app.inventory.renewable_available(id)
	var due := float(app.inventory.renewable[id].nextAt)
	if app.life_ui.any_panel_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	var deadline := Time.get_ticks_msec()+16000
	while app.inventory.simulated_seconds < due+2.0 and _stop.is_empty() and Time.get_ticks_msec() < deadline:
		await _pause(.4)
	checks.coldRenewedAshore = pilot.water_mode==pilot.WaterMode.LAND and marine.shells.is_empty() and app.inventory.renewable_available(id)
	_data["coldRenewal"] = {"resource":app.inventory.renewable[id],"time":app.inventory.simulated_seconds,
		"feet":_bare(pilot.global_position),"menu":app.life_ui.any_panel_open()}
	if not checks.coldRenewedAshore:
		return
	_data["travelFixtures"] = travel_fixtures
	await _surface_fixture(42,10)
	await _descend(-1.3)
	for shell in marine.shells:
		if shell.id == id:
			await _reach_shell(shell)
			checks.coldThenSecondE = await _collect_shell(shell)
			checks.coldSecondGenerationRecorded = int(app.inventory.renewable[id].generation) == 2 \
				and int(app.dive_journal().counts.get(ITEM, 0)) == 2
			break


func _crab_actor(id: String):
	for actor in stream.get_active_g21_crabs():
		if is_instance_valid(actor) and actor.stable_id==id:
			return actor
	return null


func _crab_recovery() -> void:
	_set_marker("g34c_crab_hidden_streaming")
	_data["fixtures"] = travel_fixtures
	var id := "g21_crab:0:1:3"
	await _surface_fixture(31.7,13.4)
	await _descend(-1.7)
	var crab = _crab_actor(id)
	if crab==null:
		checks.crabFound = false
		return
	var events: Array = []
	_data["crabEvents"] = events
	for i in 3:
		var origin: Vector3 = crab.position
		await _swim_leg(origin+Vector3(-4.25,1.22,.32),.39,8)
		var arm_deadline := Time.get_ticks_msec()+5600
		while (not crab.startle_armed or crab.state!="idle") and Time.get_ticks_msec()<arm_deadline and _stop.is_empty():
			await _pause(.14)
		var before: int = crab.scares
		if i==2:
			crab._burrow_rng.seed = 13
		origin = crab.position
		await _swim_leg(origin+Vector3(-1.12,.46,.08),.25,8)
		await _pause(.20)
		var states: Array = []
		var until := Time.get_ticks_msec()+5600
		while Time.get_ticks_msec()<until and _stop.is_empty():
			states.append({"state":crab.state,"visible":crab.visible,"sand":crab._sand!=null and crab._sand.emitting})
			if crab.state=="hidden":
				break
			await _pause(.12)
		events.append({"number":i+1,"before":before,"after":crab.scares,"roll":crab.last_burrow_roll,"seed":13 if i==2 else null,"states":states})
		if crab.state=="hidden":
			break
	checks.twoCrabStartles = events.size()>=2 and events[0].after==1 and events[1].after==2
	checks.hiddenBeforeRelease = crab.state=="hidden" and not crab.is_catchable()
	if not checks.hiddenBeforeRelease:
		return
	var hidden_probe: Dictionary = app.foraging.try_collect_forage_node(id)
	var instance: int = crab.get_instance_id()
	_data["crossChunkFixture"] = "Natural repeated startles and hidden state followed by labeled player-only travel fixture. The production stream releases and remounts the crab."
	await _surface_fixture(148,13.42)
	checks.actualCrabUnload = _crab_actor(id)==null
	await _surface_fixture(31.7,13.4)
	await _descend(-1.7)
	crab = _crab_actor(id)
	checks.remountSameId = crab!=null and crab.get_instance_id()!=instance and hidden_probe.get("reason")=="NOT_FOUND" and app.inventory.get_count("reef_crab")==0
	if not checks.remountSameId:
		return
	var origin: Vector3 = crab.origin_w
	checks.crabFirstCatch = await _collect_crab_native(crab,0)
	if not checks.crabFirstCatch:
		return
	var caught := float(app.inventory.renewable[id].nextAt)-55
	await _rise()
	await _walk_player(6,origin.z,.65,21.0)
	_data["crabEarlyLand"] = _renewal_row(id,origin,caught)
	checks.earlyLandCannotRenew = pilot.water_mode==pilot.WaterMode.LAND and origin.distance_to(pilot.global_position)>22 and app.inventory.simulated_seconds-caught<55 and not app.inventory.renewable_available(id)
	await _walk_player(origin.x-3.0,origin.z,1.0,20)
	while app.inventory.simulated_seconds < caught+55.5 and _stop.is_empty():
		await _pause(.3)
	_data["crabTimeOnly"] = _renewal_row(id,origin,caught)
	checks.crabTimeOnlyNoRenewal = not app.inventory.renewable_available(id)
	await _walk_player(8,origin.z,1.0,23)
	await _pause(1.2)
	_data["crabQualifiedLand"] = _renewal_row(id,origin,caught)
	checks.crabRenewed = app.inventory.renewable_available(id) and pilot.water_mode==pilot.WaterMode.LAND and origin.distance_to(pilot.global_position)>22
	_write_report()
	if not checks.crabRenewed:
		return
	await _walk_player(origin.x-2.8,origin.z,.8,22)
	await _descend(-1.7)
	crab = _crab_actor(id)
	if crab!=null:
		checks.crabSecondCatch = await _collect_crab_native(crab,1) and int(app.inventory.renewable[id].generation)==2
		_data["afterSecondCrab"] = _renewal_row(id,origin,caught)


func _collect_crab_native(crab, count: int) -> bool:
	var position: Vector3 = crab.position
	await _swim_leg(position+Vector3(-2.25,.37,0),.19,8.0)
	await _aim(crab.get_aim_point())
	await _tap(KEY_E)
	await _pause(.35)
	return app.inventory.get_count("reef_crab")==count+1
