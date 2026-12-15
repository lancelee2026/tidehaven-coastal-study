extends "native.gd"

const CONCH_ID := "reef_canyon_conch_01"
const CUCUMBER_ID := "reef_canyon_cucumber_01"
const REEF_ROUTE := [
	Vector3(39.29,-2.61,11.61),Vector3(40.78,-2.55,9.05),Vector3(42.25,-2.38,10.1)
]

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	var mode := _arg("--iqa-mode","reef")
	if mode == "bindings":
		await _binding_views()
		return
	_mount_counts = marine.mounts.duplicate()
	_mount_prev = Time.get_ticks_usec()
	process_frame.connect(_observe_mount)
	if mode in ["cold","cold-off","cold-data"]:
		await _cold(mode == "cold")
	else:
		await _surface_fixture(42,10)
		checks.nativeDive = await _descend(-1.30)
		await _equip()
		if mode == "catch":
			await _controls_and_save()
		else:
			await _deep_reef()
	_data["mountFrames"] = _mount_frames
	_data["nativeWaypoints"] = _route_trace
	process_frame.disconnect(_observe_mount)
	_write_report()

func _binding_views() -> void:
	extension = app.worlds.sea_art_a03.wreck_exploration
	_data["audit"] = observations
	_data["materials"] = material_defs
	_data["meshes"] = mesh_defs
	_set_marker("iqa_reef_materials")
	await _figure(Vector3(38.93,-2.63,11.28),Vector3(38.5,-2.90,10.7),"conch")
	await _figure(Vector3(40.78,-2.67,8.88),Vector3(40.3,-2.93,8.3),"cucumber")
	_collect_phase("reef-close")
	_write_report()
	_set_marker("iqa_wreck_materials")
	await _figure(Vector3(69.0,-25.97,60.55),HOLD_CENTER,"herring-near")
	_collect_phase("wreck")
	_data["wreckAgents"] = hold._fish_agents.map(func(row):return {"anchor":_bare(row.base_local),
		"phase":row.phase,"speed":row.speed,"radiusX":row.radius_x,"radiusZ":row.radius_z,
		"scale":_bare(row.node.scale),"name":str(row.node.name)})
	checks.sixHerring = hold._fish_agents.size() == 6
	await _figure(Vector3(70.25,-25.80,60.55),HOLD_CENTER,"herring-mid")
	await _clip("herring",3.5)
	await _figure(Vector3(68.97,-26.55,60.48),Vector3(68.188,-27.02,59.695),"wreck-star")
	_write_report()

func _deep_reef() -> void:
	_set_marker("iqa_reef_affected_specimen_depth")
	var upper := await _swim_leg(Vector3(39.29,-1.50,11.61),.44,9)
	var deep := await _swim_leg(REEF_ROUTE[0],.35,7)
	_data["entry"] = {"upper":upper,"deep":deep}
	checks.enteredSpecimenArea = upper.arrived and deep.arrived
	if not checks.enteredSpecimenArea:
		return
	await _window_native("reef",REEF_ROUTE.slice(1),REEF_ROUTE.slice(0,2))
	if _data.get("windows",[]).is_empty():
		return
	var specimens := {}
	var depths := []
	for row in swam:
		depths.append(row.depth)
		for id in row.seen:
			specimens[id] = specimens.get(id,0)+1
	_data["visibility"] = {"counters":specimens,"minDepth":depths.min(),"maxDepth":depths.max()}
	checks.affectedVisible = specimens.get(CONCH_ID,0) > 0 and specimens.get(CUCUMBER_ID,0) > 0
	checks.controlSpeciesVisible = specimens.get("butterfly",0) > 0 or specimens.get("abalone",0) > 0 or specimens.get("blue_tang",0)>0

func _native_samples(_zone: String) -> void:
	while timing and _stop.is_empty():
		var feet: Vector3 = pilot.global_position
		var seen := []
		var mounted := {}
		for record in app.foraging.forage_nodes:
			var id: String = record.get("id","")
			if id not in [CONCH_ID,CUCUMBER_ID] and not id.begins_with("abalone_"):
				continue
			var node: Node3D = record.node
			if not is_instance_valid(node):
				continue
			var point: Vector3 = record.pos + Vector3.UP*.14
			var visible: bool = node.is_visible_in_tree() and _visible_line(point)
			mounted[id] = {"position":_bare(point),"visibleInCamera":visible}
			if visible:
				seen.append("abalone" if id.begins_with("abalone_") else id)
		for id in marine.actors:
			if str(id).begins_with("butterfly"):
				var n: Node3D = marine.actors[id].node
				if n.is_visible_in_tree() and _visible_line(n.global_position):
					seen.append("butterfly")
		var habitat: Node = app.worlds.reef_habitat
		var tang: MultiMeshInstance3D = habitat._tang_mmi
		if is_instance_valid(tang) and tang.is_visible_in_tree():
			for i in mini(tang.multimesh.instance_count,32):
				if _visible_line(tang.to_global(tang.multimesh.get_instance_transform(i).origin)):
					seen.append("blue_tang")
					break
		swam.append({"atMs":Time.get_ticks_msec(),"feet":_bare(feet),"camera":_bare(cam.global_position),
			"depth":reef.waterline()-cam.global_position.y,"look":_bare(-cam.global_basis.z),
			"submerged":pilot.water_mode==pilot.WaterMode.SUBMERGED,"focused":root.has_focus(),"menu":app.life_ui.any_panel_open(),
			"targetLoaded":mounted.has(CONCH_ID) and mounted.has(CUCUMBER_ID),"seen":seen,"mounted":mounted,
			"ready":stream.ready_at_world(feet),"torch":pilot.held_torch_on,"counters":_counters()})
		await _pause(.21)

func _visible_line(point: Vector3) -> bool:
	if not cam.is_position_in_frustum(point):
		return false
	var ray := PhysicsRayQueryParameters3D.create(cam.global_position,point,1,[pilot.get_rid()])
	var hit: Dictionary = pilot.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.is_empty() or hit.position.distance_to(point)<.23

func _view(id: String, label: String, distance: float) -> Dictionary:
	var base := await super._view(id,label,distance)
	if not OS.get_cmdline_user_args().has("--iqa-observation-trace") or id != "butterfly_01":
		return base
	_set_marker("iqa_butterfly_native_tracking")
	var samples: Array = []
	var target: Node3D = marine.actors[id].node
	var until := Time.get_ticks_msec() + 8500
	while not "butterfly" in app.marine_journal.observed and Time.get_ticks_msec() < until and _stop.is_empty():
		var eye: Vector3 = cam.global_position
		var point: Vector3 = target.global_position
		var range_m := eye.distance_to(point)
		var sight: bool = app.foraging._has_clear_line_of_sight(cam.get_world_3d().direct_space_state,eye,point,.045)
		await _aim_player_toward(pilot,cam,point,4)
		var center: Vector2 = cam.unproject_position(point)
		samples.append({"atMs":Time.get_ticks_msec(),"eye":_bare(eye),"actor":_bare(point),"screen":[center.x,center.y],
			"distance":range_m,"lineOfSight":sight,"focused":root.has_focus(),"captured":pilot.mouse_captured,
			"dwell":app.marine_journal._dwell})
		if not sight or range_m > 4.8:
			await _hold(KEY_W,.18)
		await _pause(.10)
	_data["nativeButterflyTracking"] = samples
	_write_report()
	return base

func _pair(file: String) -> Dictionary:
	var paths := {}
	for suffix: String in ["",".bak",".tmp",".bak.tmp",".g34c-previous",".g34c-previous.tmp",
			".g34c-transaction",".g34c-transaction/intent",".g34c-transaction/backup"]:
		var path: String = file+suffix
		paths["main" if suffix=="" else suffix] = {"file":FileAccess.file_exists(path),
			"dir":DirAccess.dir_exists_absolute(path),"sha256":FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null}
	return paths

func _save_replay(counts: Dictionary, journal: Array) -> void:
	var file: String = app.session_path
	await _tap(KEY_F5)
	await _pause(.25)
	var first := _pair(file)
	await _tap(KEY_Y)
	await _tap(KEY_N)
	await _tap(KEY_F5)
	await _pause(.25)
	var second := _pair(file)
	var payload := _fixture_json(file)
	checks.liveSaveState = payload.get("schemaVersion")=="2.1.0" and payload.get("townStory")=="g33b" \
		and payload.get("residentLife",{}).get("version")==3 and payload.get("diveJournal")=="g34c" \
		and not counts.is_empty() and not journal.is_empty() and _same_counts(payload.inventory.stacks,counts) \
		and payload.diveObservationsV1==journal and payload.player.pos[1]<-1.5
	checks.liveRotation = first.main.file and second[".bak"]==first.main and second.main.sha256!=first.main.sha256
	_data["nativeSave"] = {"first":first,"second":second,"feet":payload.get("player",{}).get("pos"),
		"counts":counts,"observed":journal,"shellValue":app.inventory.get_total_shell_value(),
		"inputOrder":["F5","Y","N","F5"]}
	_write_report()

func _cold(continue_route: bool) -> void:
	_set_marker("iqa_cold_surface_before_movement")
	var file: String = app.session_path
	var before := _pair(file)
	var expected := _fixture_json(file)
	checks.isolatedSource = expected.get("diveJournal")=="g34c"
	if not checks.isolatedSource:
		return
	var feet := _point(expected.player.pos)
	await _tap(KEY_F9)
	await _pause(.38)
	var recovered: Vector3 = pilot.global_position
	var notice: String = app.life_ui.toast_label.text
	var captured: bool = pilot.mouse_captured
	checks.surfaceRecovery = _surface_pose_matches(feet,recovered) and notice.contains("上浮")
	checks.savePayload = expected.schemaVersion=="2.1.0" and expected.townStory=="g33b" and expected.residentLife.version==3 \
		and not expected.inventory.stacks.is_empty() and not expected.diveObservationsV1.is_empty() \
		and _same_counts(app.inventory.stacks,expected.inventory.stacks) \
		and app.marine_journal.observed==expected.diveObservationsV1
	var after_read := _pair(file)
	await _capture_mouse()
	await _tap(KEY_J)
	await _pause(.18)
	var opened: bool = is_instance_valid(app.life_ui.journal_panel)
	await _tap(KEY_ESCAPE)
	await _pause(.15)
	checks.journalFocus = opened and pilot.mouse_captured and not pilot.ui_input_blocked
	await _aim(cam.global_position+Vector3(4,0,.25))
	var origin: Vector3 = pilot.global_position
	await _hold(KEY_W,1.10)
	var end: Vector3 = pilot.global_position
	var displacement := Vector2(end.x-origin.x,end.z-origin.z).length()
	checks.surfaceInputMoved = displacement >= 1.0 and pilot.water_mode==pilot.WaterMode.SURFACE_SWIM
	await _tap(KEY_F9)
	await _pause(.4)
	checks.secondF9Restored = _surface_pose_matches(feet,pilot.global_position)
	checks.stableBytes = before==after_read and before==_pair(file)
	_data["recovery"] = {"before":before,"after":_pair(file),"savedFeet":_bare(feet),"recovered":_bare(recovered),
		"toast":notice,"origin":_bare(origin),"moveEnd":_bare(end),"movementM":displacement,"counts":app.inventory.stacks,
		"observed":app.marine_journal.observed,"capturedAfterF9":captured,
		"inputOrder":["F9","mouse capture click","J","Esc","relative mouse","W 1.10 s","F9"],
		"kind":"cross-process with unedited isolated slot"}
	_write_report()
	if not continue_route:
		return
	await _capture_mouse()
	checks.rediveInput = await _descend(-1.32)
	if checks.rediveInput:
		await _natural_return()
