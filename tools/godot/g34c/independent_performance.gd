extends "../g34b/independent_performance.gd"

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var expected := _arg("--g34c-case","outer") != "outer-off"
	manifest["g34cEnabled"] = app.g34c_enabled
	manifest["g34cGear"] = is_instance_valid(app.dive_gear)
	manifest["g34cCatalog"] = app.inventory.items_def.has("reef_abalone")
	if manifest.g34cEnabled != expected or manifest.g34cGear != expected or manifest.g34cCatalog != expected:
		errors.append("G34C_CANDIDATE_MISMATCH")
	return errors

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	marine = app.worlds.g34b_marine
	var case_id := _arg("--g34c-case","outer")
	var zone := "reef" if case_id == "reef" else "outer"
	var outer := zone == "outer"
	var ids := OUTER_IDS if outer else REEF_IDS
	_data["zone"] = zone
	_data["g34cEnabled"] = app.g34c_enabled
	_data["fixtures"] = travel_fixtures
	_data["startupEcology"] = marine.status()
	_mount_counts = marine.mounts.duplicate()
	_mount_prev = Time.get_ticks_usec()
	process_frame.connect(_observe_mount)
	_set_marker("independent_entry_" + case_id)
	await _surface_fixture(81,27) if outer else await _surface_fixture(42,10)
	checks.nativeDive = await _descend(-6.1 if outer else -1.25)
	await _tap(KEY_N)
	await _tap(KEY_Y)
	checks.gearMode = app.audio_env.scuba_gear_mode and not app.worlds.dive_experience.mask_rim_enabled
	var initial := Vector3(90,-8.15,24) if outer else Vector3(45.2,-1.45,10.9)
	_data["entry"] = await _swim_leg(initial,.55,13)
	var active: Dictionary = marine.status()
	checks.entryReady = checks.nativeDive and checks.gearMode and _data.entry.arrived \
		and stream.ready_at_world(pilot.global_position) and ids.all(func(id): return active.actors.has(id))
	if not outer:
		_data["initialAttachment"] = active.attached
		checks.anchors = marine.shells.size() == 3
	_data["entryFeet"] = _bare(pilot.global_position)
	_data["mountFrames"] = _mount_frames
	if not checks.entryReady:
		return
	_set_marker("independent_nominal_preflight")
	var before: Dictionary = app.worlds.dive_experience.get_status()
	_data["gearBefore"] = before
	_data["hostBeforeWindow"] = _host_now()
	checks.nominalAcFullAtEntry = _nominal(_data.hostBeforeWindow)
	if not checks.nominalAcFullAtEntry:
		return
	var a := Vector3(105,-8.50,27) if outer else Vector3(50.1,-1.31,9.1)
	var b := Vector3(82,-7.45,21) if outer else Vector3(43.6,-1.33,10.9)
	await _formal(case_id,a,b)
	_data["route"] = _route
	_data["ecologyDuring"] = _full_samples
	_data["nativeWaypoints"] = _route_trace
	_data["gearAfter"] = app.worlds.dive_experience.get_status()
	process_frame.disconnect(_observe_mount)
	var travel := 0.0
	var water := true
	var fauna := true
	var ready := true
	var sights := {}
	for i in _full_samples.size():
		var row: Dictionary = _full_samples[i]
		water = water and row.waterMode == pilot.WaterMode.SUBMERGED and not row.menu and row.focused
		fauna = fauna and ids.all(func(id): return row.actorState.actors.has(id))
		ready = ready and row.ready
		for id in row.cameraSpecies:
			sights[id] = int(sights.get(id,0))+1
		if i > 0:
			travel += _point(row.player).distance_to(_point(_full_samples[i-1].player))
	_data["windowValidation"] = {"submergedAndFocused":water,"mounted":fauna,"distanceM":travel,"sightings":sights,"terrainReady":ready}
	if not _data.windows.is_empty():
		var window: Dictionary = _data.windows.front()
		checks.validWindow = window.secs >= 30 and travel > 16 and water and fauna and ready and window.stop == ""
		checks.formalBudget = checks.validWindow and window.fps >= 45 and window.frameMs.p95 <= 23.012
	_data["hostAfterWindow"] = _host_now()
	if outer and case_id == "outer":
		_data["whaleAfterWindow"] = await _view("whale_01","iqa-outer-whale",14.0)
	await _rise()
	await _pause(.5)
	checks.surfaceBubbleClear = app.worlds.dive_experience.last_active_bubbles == 0
	_write_report()

func _host_now() -> Dictionary:
	var host = JSON.parse_string(FileAccess.get_file_as_string(_thermal_dir.path_join("host.json")))
	return {} if not host is Dictionary or host.samples.is_empty() else host.samples.back()

func _nominal(sample: Dictionary) -> bool:
	return sample.get("thermalState") == "nominal" and sample.get("powerMode") == "AC_FULL"

func _observe_scene() -> void:
	super._observe_scene()
	var row: Dictionary = _full_samples.back()
	row["camera"] = _bare(cam.global_position)
	row["view"] = _bare(-cam.global_basis.z)
	row["focused"] = root.has_focus()
	row["scuba"] = app.audio_env.scuba_gear_mode
	row["bubbles"] = app.worlds.dive_experience.last_active_bubbles
	row["breaths"] = app.worlds.dive_experience.breaths_synced
