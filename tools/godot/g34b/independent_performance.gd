extends "develop.gd"
## Independent formal windows. Existing inputs and frame collector; no scene writes after entry.

const OUTER_IDS := ["dolphin_01", "dolphin_02", "whale_01"]
const REEF_IDS := ["butterfly_01", "butterfly_02", "butterfly_03", "butterfly_04"]
var _mount_frames: Array = []
var _mount_prev := 0
var _mount_counts := {}
var _route: Array = []
var _full_samples: Array = []
var _measure_active := false


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	marine = app.worlds.g34b_marine
	var zone := _arg("--qa-zone", "outer")
	var outer := zone == "outer"
	var on := is_instance_valid(marine)
	var ids := OUTER_IDS if outer else REEF_IDS
	var a := Vector3(105,-8.50,27) if outer else Vector3(50.1,-1.31,9.1)
	var b := Vector3(82,-7.45,21) if outer else Vector3(43.6,-1.33,10.9)
	_data["fixtures"] = travel_fixtures
	_data["zone"] = zone
	_data["candidateOn"] = on
	if on:
		_mount_counts = marine.mounts.duplicate()
		_mount_prev = Time.get_ticks_usec()
		process_frame.connect(_observe_mount)
		_data["startupEcology"] = marine.status()
	_set_marker("independent_" + zone + "_dive_entry")
	await _surface_fixture(81,27) if outer else await _surface_fixture(42,10)
	checks.nativeDive = await _descend(-6.1 if outer else -1.25)
	var initial := Vector3(90,-8.15,24) if outer else Vector3(45.2,-1.45,10.9)
	_data["entry"] = await _swim_leg(initial,.55,13.0)
	var ready: bool = stream.ready_at_world(pilot.global_position)
	if on:
		var active: Dictionary = marine.status()
		ready = ready and ids.all(func(id): return active.actors.has(id))
		if not outer:
			_data["initialAttachment"] = active.attached
	_data["entryFeet"] = _bare(pilot.global_position)
	_data["mountFrames"] = _mount_frames
	checks.entryReady = ready and checks.nativeDive and _data.entry.arrived
	if not checks.entryReady:
		return
	await _formal(zone, a, b)
	_data["route"] = _route
	_data["ecologyDuring"] = _full_samples
	var all_mounted := true
	var all_water := true
	var all_ready := true
	var sightings := {}
	var position_distance := 0.0
	var previous := Vector3.ZERO
	for k in _full_samples.size():
		var row: Dictionary = _full_samples[k]
		var position := _point(row.player)
		if k > 0:
			position_distance += previous.distance_to(position)
		previous = position
		all_water = all_water and row.waterMode == pilot.WaterMode.SUBMERGED and not row.menu
		all_ready = all_ready and row.ready
		for id in ids:
			if on:
				all_mounted = all_mounted and row.actorState.actors.has(id)
				sightings[id] = int(sightings.get(id,0))+int(id in row.cameraSpecies)
	checks.validWindow = _data.windows.size() == 1 and _data.windows[0].secs >= 30.0 and all_water and all_ready and all_mounted and position_distance > 16.0
	_data["windowValidation"] = {"allUnderwater":all_water,"allTerrainReady":all_ready,"allTargetMounted":all_mounted,
		"distanceM":position_distance,"targetInCameraSamples":sightings}
	if not _data.windows.is_empty():
		var window: Dictionary = _data.windows[0]
		checks.formalBudget = checks.validWindow and window.fps >= 45 and window.frameMs.p95 <= 23.012
	if on:
		process_frame.disconnect(_observe_mount)
	_write_report()


func _observe_mount() -> void:
	var now := Time.get_ticks_usec()
	if marine.mounts != _mount_counts:
		_mount_frames.append({"atUsec":now,"previousFrameMs":(now-_mount_prev)*.001,
			"mounts":marine.mounts.duplicate(),"mountUsec":marine.mount_usec.duplicate(),"feet":_bare(pilot.global_position),
			"counters":_counters()})
		_mount_counts = marine.mounts.duplicate()
	_mount_prev = now


func _formal(zone: String, a: Vector3, b: Vector3) -> void:
	var timer := Timer.new()
	root.add_child(timer)
	timer.wait_time = .25
	timer.timeout.connect(_observe_scene)
	_observe_scene()
	timer.start()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	process_frame.connect(_on_sample_frame_s2a)
	_measure_active = true
	_travel(a,b)
	await _window("g34b_independent_formal_" + zone,30.65)
	_measure_active = false
	timer.stop()
	timer.queue_free()
	process_frame.disconnect(_on_sample_frame_s2a)
	while _pending and _stop.is_empty():
		await process_frame


var _pending := false

func _travel(a: Vector3,b: Vector3) -> void:
	_pending = true
	var goal := a
	while _measure_active and _stop.is_empty():
		_route.append(await _swim_leg(goal,.46,7))
		goal = b if goal == a else a
	_pending = false


func _observe_scene() -> void:
	var data: Dictionary = marine.status() if is_instance_valid(marine) else {"actors":{}}
	var in_view: Array = []
	for id in data.actors:
		var state: Dictionary = data.actors[id]
		var at := _point(state.xyz)
		if state.visible and not cam.is_position_behind(at) and Rect2(Vector2.ZERO,root.size).has_point(cam.unproject_position(at)):
			in_view.append(id)
	_full_samples.append({"atMs":Time.get_ticks_msec(),"player":_bare(pilot.global_position),
		"waterMode":pilot.water_mode,"ready":stream.ready_at_world(pilot.global_position),
		"menu":app.life_ui.any_panel_open(),"actorState":data,"cameraSpecies":in_view,"counters":_counters()})
