extends "develop.gd"
## Developer smoke from P01 to the outer habitat. Only the dock player's initial pose is staged.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	marine = app.worlds.g34b_marine
	var dock: Vector3 = boat.dock_hint
	var berth: Vector3 = boat.berth
	pilot.place_at_look(dock+Vector3.UP*pilot.eye_height,boat.anchor+Vector3.UP*.42,pilot.eye_height)
	_data["fixture"] = {"playerDock":_bare(dock),"boatAtUnmodifiedBerth":_bare(boat.anchor)}
	await _capture_mouse()
	await _pause(.4)
	await _aim(boat.anchor+Vector3.UP*.42)
	var hull_id: int = boat.hull.get_instance_id()
	await _tap(KEY_E)
	await _pause(.35)
	checks.originalBerthNativeE = pilot.boat_riding and _xz_error(boat.anchor,berth)<.08
	if not checks.originalBerthNativeE:
		return
	_set_marker("g34b_boat_from_original_berth")
	var trace: Array = []
	var ok := true
	for target in [Vector3(47,0,berth.z),Vector3(77,0,12),Vector3(90,0,25)]:
		ok = await _sail_habitat(target,trace)
		if not ok:
			break
	_data["sail"] = trace
	var arrived: Vector3 = boat.anchor
	checks.naturalBoatArrival = ok and _xz_error(berth,arrived)>80
	if not checks.naturalBoatArrival:
		return
	await _pause(.8)
	await _tap(KEY_E)
	await _pause(.40)
	checks.nativeExitBoat = not pilot.boat_riding and pilot.water_mode==pilot.WaterMode.SURFACE_SWIM
	checks.nativeDiveAtOuterPass = await _descend(-6.2)
	var active: Dictionary = marine.status()
	checks.naturalWildlifeAtBoat = active.actors.has("dolphin_01") and active.actors.has("dolphin_02") and active.actors.has("whale_01")
	await _rise()
	var gunwale: Vector3 = boat.local_anchor(Vector3(1.46,0,0))
	var reached := await _walk_player(gunwale.x,gunwale.z,.55,10)
	await _aim(boat.anchor+Vector3.UP*.44)
	await _tap(KEY_E)
	await _pause(.32)
	checks.originalHullReboard = reached and pilot.boat_riding and boat.hull.get_instance_id()==hull_id
	_data["arrival"] = {"boat":_bare(boat.anchor),"distanceFromBerthM":_xz_error(boat.anchor,berth),"animals":active}


func _sail_habitat(target: Vector3, trace: Array) -> bool:
	var deadline := Time.get_ticks_msec()+38000
	var tick := 0
	while _xz_error(boat.anchor,target)>1.45 and Time.get_ticks_msec()<deadline and _stop.is_empty():
		var to: Vector3 = target-boat.anchor
		var error := wrapf(atan2(to.x,to.z)-float(boat.yaw),-PI,PI)
		_key(KEY_W,absf(error)<.61)
		_key(KEY_A,error>.075)
		_key(KEY_D,error<-.075)
		if tick%6==0:
			trace.append({"atMs":Time.get_ticks_msec(),"boat":_bare(boat.anchor),"target":_bare(target),"speed":boat.speed})
		await _pause(.09)
		tick+=1
	for key in [KEY_W,KEY_A,KEY_D]:
		_key(key,false)
	return _xz_error(boat.anchor,target)<=1.45
