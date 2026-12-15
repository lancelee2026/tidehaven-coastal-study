extends "marine.gd"
## Paired developer performance and actual input on the existing G34 routes.

const WRECK_ROUTE := [
	Vector3(71.80,-26.40,60.00), Vector3(68.50,-26.46,60.00), Vector3(67.25,-26.42,60.18),
	Vector3(68.58,-26.40,58.68), Vector3(68.48,-26.22,56.58), Vector3(65.60,-26.10,56.03),
]
var timing := false
var swimming := false
var swim_result: Array = []
var swam: Array = []


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	_mount_counts = marine.mounts.duplicate()
	_mount_prev = Time.get_ticks_usec()
	process_frame.connect(_observe_mount)
	var zone := _arg("--life-art-case","reef")
	match zone:
		"wreck": await _wreck()
		"reef-recovery": await _restore_controls()
		_: await _reef_pass()
	_data["mountFrames"] = _mount_frames
	_data["nativeWaypoints"] = _route_trace
	process_frame.disconnect(_observe_mount)
	_write_report()


func _wreck() -> void:
	_set_marker("life_art_01_native_wreck_entry")
	await _surface_fixture(74.8,58.2)
	checks.nativeDive = await _descend(-25.10)
	await _equip()
	if not checks.nativeDive:
		return
	for goal: Vector3 in WRECK_ROUTE.slice(0,2):
		var leg: Dictionary = await _swim_leg(goal,.28,9.0)
		if not leg.arrived:
			_data["entryStopped"] = leg
			checks.originalWreckEntry = false
			return
	checks.originalWreckEntry = hold.active_visuals and stream.ready_at_world(pilot.global_position)
	var target: Vector3 = hold._fish_agents[0].node.global_position
	await _aim(target)
	if not pilot.held_torch_on:
		await _tap(KEY_F)
	checks.torchOn = pilot.held_torch_on
	_data["headlampView"] = {"eye":_bare(cam.global_position),"look":_bare(-cam.global_basis.z),
		"depth":reef.waterline()-cam.global_position.y, "lamp":pilot.held_torch_on,"photo":await _photo("wreck-native-headlamp")}
	await _window_native("wreck",WRECK_ROUTE.slice(2),WRECK_ROUTE.slice(1,5))
	var fish: Array = []
	for row in hold._fish_agents:
		fish.append({"origin":_bare(row.base_local),"pos":_bare(row.node.global_position),"basis":_bare(row.node.global_basis.z),
			"rate":row.speed,"phase":row.phase,"radiusX":row.radius_x,"radiusZ":row.radius_z})
	_data["shelteringActors"] = fish
	if not OS.get_cmdline_user_args().has("--no-life-art-01"):
		await _legacy_harvest()


func _reef_pass() -> void:
	_set_marker("life_art_01_native_reef_entry")
	await _surface_fixture(42,10)
	checks.nativeDive = await _descend(-1.25)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(SHALLOW,.55,13)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	await _window_native("reef",[Vector3(50.1,-1.31,9.1)],[Vector3(43.6,-1.33,10.9)])
	if not OS.get_cmdline_user_args().has("--no-life-art-01"):
		await _controls_and_save()
		await _diagnostic_motion()
		await _natural_return()


func _equip() -> void:
	if not app.audio_env.scuba_gear_mode:
		await _tap(KEY_N)
	checks.nativeN = app.audio_env.scuba_gear_mode
	if app.worlds.dive_experience.mask_rim_enabled:
		await _tap(KEY_Y)
	checks.nativeY = app.audio_env.scuba_gear_mode and not app.worlds.dive_experience.mask_rim_enabled


func _window_native(zone: String, outward: Array, inward: Array) -> void:
	if not _stop.is_empty():
		return
	var before := _host_now()
	_data["hostBeforeWindow"] = before
	checks.nominalAtEntry = _nominal(before)
	if not checks.nominalAtEntry:
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	swimming = false
	timing = true
	var start := Time.get_ticks_msec()
	process_frame.connect(_on_sample_frame_s2a)
	_native_samples(zone)
	_follow_native.call_deferred(outward,inward)
	await _window("life_art_01_" + zone + "_native_30s",30.60)
	timing = false
	process_frame.disconnect(_on_sample_frame_s2a)
	while swimming and _stop.is_empty():
		await physics_frame
	var total := 0.0
	var valid := true
	for i in swam.size():
		var row: Dictionary = swam[i]
		valid = valid and row.submerged and row.ready and row.focused and not row.menu and row.targetLoaded
		if i > 0:
			total += _point(row.feet).distance_to(_point(swam[i-1].feet))
	_data["motion"] = {"zone":zone,"distanceM":total,"initialAtMs":start,
		"samples":swam,"legs":swim_result,"allSamplesValid":valid}
	_data["hostAfterWindow"] = _host_now()
	var w: Dictionary = _data.windows.back()
	checks.activeRoute = valid and w.secs >= 30.0 and total >= 18.0 \
		and swim_result.size() >= 4 and swim_result.all(func(leg): return leg.arrived)
	checks.frameBudget = checks.activeRoute and w.fps >= 45 and w.frameMs.p95 <= 23.012
	_write_report()


func _follow_native(outward: Array, inward: Array) -> void:
	swimming = true
	var back := inward.duplicate()
	back.reverse()
	while timing and _stop.is_empty():
		for goal: Vector3 in outward + back:
			if not timing or not _stop.is_empty():
				break
			var leg := await _swim_leg(goal,.27 if _arg("--life-art-case","reef") == "wreck" else .48,9.0)
			swim_result.append(leg)
			if not leg.arrived:
				swimming = false
				return
	swimming = false


func _native_samples(zone: String) -> void:
	while timing and _stop.is_empty():
		var target_loaded: bool = (hold.active_visuals and hold._fish_agents.size()==6) if zone=="wreck" else marine.actors.has("butterfly_01")
		var actors: Array = hold._fish_agents.map(func(x):return x.node) if zone=="wreck" else marine.actors.values().map(func(x):return x.node)
		var in_frame := 0
		for node: Node3D in actors:
			if node.visible and cam.is_position_in_frustum(node.global_position):
				in_frame += 1
		var feet: Vector3 = pilot.global_position
		swam.append({"atMs":Time.get_ticks_msec(),"feet":_bare(feet),"depth":reef.waterline()-cam.global_position.y,
			"look":_bare(-cam.global_basis.z),"submerged":pilot.water_mode==pilot.WaterMode.SUBMERGED,
			"focused":root.has_focus(),"menu":app.life_ui.any_panel_open(),"targetLoaded":target_loaded,"inFrustum":in_frame,
			"ready":stream.ready_at_world(feet),"torch":pilot.held_torch_on,"counters":_counters()})
		await _pause(.21)


func _controls_and_save() -> void:
	_set_marker("life_art_01_native_observation_and_catches")
	var view := await _view("butterfly_01","reef-native-butterfly",2.2)
	_data["nativeButterflyCamera"] = view
	var butterfly: Node3D = marine.actors["butterfly_01"].node
	var until := Time.get_ticks_msec() + 3200
	while not "butterfly" in app.marine_journal.observed and Time.get_ticks_msec() < until and _stop.is_empty():
		await _aim_player_toward(pilot,cam,butterfly.global_position,2)
		await physics_frame
	checks.observedButterfly = "butterfly" in app.marine_journal.observed
	var shell: Dictionary = marine.shells[1]
	var site: Vector3 = shell.contact
	_data["toAbalone"] = await _swim_leg(site + Vector3(-1.25,.17,-.34),.28,11)
	checks.nativeAbalone = await _harvest_at(shell.id,"reef_abalone",site + shell.normal * .04)
	var conch := Vector3(38.5,-2.9747,10.7)
	_data["toConch"] = await _swim_leg(Vector3(39.29,-2.61,11.61),.27,11.5)
	checks.nativeConch = await _harvest_at("reef_canyon_conch_01","reef_conch",conch+Vector3.UP*.12)
	var counts: Dictionary = app.inventory.stacks.duplicate()
	var journal: Array = app.marine_journal.observed.duplicate()
	await _tap(KEY_J)
	await _pause(.26)
	checks.nativeJournal = is_instance_valid(app.life_ui.journal_panel)
	if checks.nativeJournal:
		await _photo("reef-native-journal")
		await _tap(KEY_ESCAPE)
	await _capture_mouse()
	await _save_replay(counts,journal)


func _restore_controls() -> void:
	_set_marker("life_art_01_existing_c_slot_response")
	var state := _fixture_json(app.session_path)
	if state.get("diveJournal")!="g34c":
		checks.stagedOriginalCSlot = false
		return
	var original := _point(state.player.pos)
	await _tap(KEY_F9)
	await _pause(.50)
	await _capture_mouse()
	var surface: Vector3 = pilot.global_position
	checks.stagedOriginalCSlot = state.get("diveJournal")=="g34c" and _surface_pose_matches(original, surface) \
		and app.inventory.get_count("reef_abalone")==1 and app.inventory.get_count("reef_conch")==1 \
		and "butterfly" in app.marine_journal.observed
	if not checks.stagedOriginalCSlot:
		return
	await _save_replay(app.inventory.stacks.duplicate(), app.marine_journal.observed.duplicate())
	await _natural_return()


func _save_replay(counts: Dictionary, journal: Array) -> void:
	var file: String = app.session_path
	await _tap(KEY_F5)
	await _pause(.25)
	var old_sha := FileAccess.get_sha256(file)
	var state := _fixture_json(file)
	var feet: Vector3 = pilot.global_position
	var movement := await _swim_leg(feet + Vector3(.68,-.50,.36),.23,4.0)
	await _tap(KEY_F9)
	await _pause(.48)
	await _capture_mouse()
	var restored: Vector3 = pilot.global_position
	var saved := _point(state.player.pos)
	var replay_position := _surface_pose_matches(saved, restored) or restored.distance_to(saved) < .18
	checks.nativeIsolatedF5F9 = state.get("schemaVersion")=="2.1.0" and state.get("diveJournal")=="g34c" \
		and state.get("townStory")=="g33b" and movement.arrived and _same_counts(app.inventory.stacks,counts) \
		and app.marine_journal.observed==journal and replay_position and FileAccess.get_sha256(file)==old_sha
	var artifacts := {}
	for suffix in ["",".bak",".tmp",".bak.tmp",".g34c-previous",".g34c-previous.tmp",".g34c-transaction"]:
		artifacts["primary" if suffix.is_empty() else suffix] = {"file":FileAccess.file_exists(file+suffix),
			"dir":DirAccess.dir_exists_absolute(file+suffix),
			"sha256":FileAccess.get_sha256(file+suffix) if FileAccess.file_exists(file+suffix) else null}
	_data["isolated"] = {"sha256":old_sha,"savedFeet":_bare(saved),"loadedFeet":_bare(restored),
		"inventory":counts,"observed":journal,"schema":state.get("schemaVersion"),"story":state.get("townStory"),
		"waterMode":pilot.water_mode,"surfaceRecovery":_surface_pose_matches(saved,restored),
		"movementBeforeF9":movement,"artifactsAfterF9":artifacts}
	_write_report()


func _surface_pose_matches(saved: Vector3, loaded: Vector3) -> bool:
	var horizontal := Vector2(saved.x,saved.z).distance_to(Vector2(loaded.x,loaded.z))
	return pilot.water_mode==pilot.WaterMode.SURFACE_SWIM and horizontal<.12 \
		and absf(loaded.y - (reef.waterline()-.43)) < .25


func _harvest_at(id: String, item: String, target: Vector3) -> bool:
	await _aim(target)
	await _pause(.16)
	var prior: int = app.inventory.get_count(item)
	var ray: Dictionary = pilot.get_aim_ray()
	var result: Dictionary = app.foraging.find_forage_target(ray.origin,ray.dir,2.6,pilot.get_world_3d().direct_space_state,true)
	await _tap(KEY_E)
	await _pause(.24)
	var actual: int = app.inventory.get_count(item)
	_data[item+"Native"] = {"id":id,"aimedId":result.get("id",""),"before":prior,"after":actual,"feet":_bare(pilot.global_position)}
	return result.get("id")==id and actual==prior+1


func _diagnostic_motion() -> void:
	_set_marker("life_art_01_motion_diagnosis")
	var observations_r: Array = []
	var sea: Node = app.worlds.sea_life
	var habitat: Node = app.worlds.reef_habitat
	for i in 14:
		var turtles := []
		for row in sea._turtles:
			var n: Node3D = row.node
			turtles.append({"id":row.id,"xyz":_bare(n.global_position),"rot":_bare(n.global_rotation),
				"visible":n.is_visible_in_tree(),"inFrame":cam.is_position_in_frustum(n.global_position),"cycle":row.last_cycle,
				"bedClearanceM":row.last_bed_clear})
		var center_samples := []
		for fish in habitat._herring_nodes:
			var pos: Vector3 = fish.global_position
			var bed: float = reef.sample_bottom(pos,pilot.get_world_3d().direct_space_state)
			center_samples.append({"xyz":_bare(pos),"heightAboveProbeM":pos.y-bed,
				"inFrame":cam.is_position_in_frustum(pos),"visible":fish.is_visible_in_tree()})
		observations_r.append({"atMs":Time.get_ticks_msec(),"turtles":turtles,"herringCenterProbe":center_samples,
			"g34b":marine.status(),"octopuses":sea.get_status().octopuses})
		await _pause(.19)
	_data["diagnosticOnlyMotion"] = observations_r
	_write_report()


func _natural_return() -> void:
	_set_marker("life_art_01_native_departure_return")
	var from: Dictionary = marine.status()
	var before: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")
	await _rise()
	var left: bool = await _walk_player(8.8,10,.32,33.0)
	await _pause(1.2)
	var away_feet: Vector3 = pilot.global_position
	var away: Dictionary = marine.status()
	var returned: bool = await _walk_player(42,10,.8,28.0)
	var dived: bool = await _descend(-1.32) if returned else false
	var after: Dictionary = marine.status()
	var recovered: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")
	checks.nativeDepartureReturn = left and returned and dived and away.releases.reef>from.releases.reef and after.mounts.reef>away.mounts.reef \
		and after.cachedMeshes==from.cachedMeshes and recovered==before and not recovered.is_empty()
	_data["nativeLifecycle"] = {"before":from,"away":away,"after":after,"conservedSpecimenBinding":recovered,
		"leftByInput":left,"awayFeet":_bare(away_feet),"returnedByInput":returned,"dived":dived}
	_write_report()


func _existing_specimen_binding(id: String) -> Dictionary:
	for record in app.foraging.forage_nodes:
		if record.id != id:
			continue
		var node: Node3D = record.node
		var mesh := node.get_node_or_null("cucumber") as MeshInstance3D
		var mat := mesh.get_active_material(0) as ShaderMaterial if mesh != null else null
		if mat == null:
			return {}
		var albedo: Texture2D = mat.get_shader_parameter("body_color")
		return {"id":id,"shader":mat.shader.resource_path,"albedo":albedo.resource_path}
	return {}
