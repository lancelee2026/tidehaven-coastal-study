extends "../env_art_01/private_bay.gd"
## Developer measurement. Production meshes and actual collision remain separately inspectable.

const ROADS := ["coast_walk", "saltwind_commute"]
const LEFT := 2.4
const RIGHT := 4.9
const SOUTH := -8.35
const NORTH := -6.5

const OLD_FOOT := Vector2(3.30, -8.10)
const MAIN_JOIN := Vector3(3.55, 0.0, -6.50)
const COMMUTE_JOIN := Vector3(4.85, 0.0, -8.35)
const CUT_LAND := Vector3(3.02, 0.0, -8.12)
const CUT_SHOULDER := Vector3(3.28, 0.0, -8.12)
const CUT_DECK := Vector3(3.91, 0.0, -8.12)
var route_timing := false
var route_finished := false
var motion_trace: Array = []


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var app_world: Dictionary = manifest.worldIdentity
	var expected: bool = manifest.productionSourceSha != "611cbb38bb7bfb71a2e2b22bf135d42ab2636d2b" \
		and not OS.get_cmdline_user_args().has("--no-env-art-01") \
		and not OS.get_cmdline_user_args().has("--no-env-art-01-r01")
	var active: bool = bool(app.worlds.sea_art_a02.get("private_bay_shoulder_r01_applied")) if manifest.productionSourceSha != "611cbb38bb7bfb71a2e2b22bf135d42ab2636d2b" else false
	manifest["shoulderR01Expected"] = expected
	manifest["shoulderR01Applied"] = active
	if expected != active or app_world.appCurrentWorld != "town":
		errors.append("R01_GEOMETRY_OR_RUNTIME_WORLD_MISMATCH")
	return errors


func _extra_check() -> void:
	if OS.get_cmdline_user_args().has("--env-art-01-manual"):
		await super._extra_check()
		return
	bay_town = app.worlds.town
	bay_a02 = app.worlds.sea_art_a02
	shore_line = _centerline(bay_town.data, "coast_walk")
	visual_rock = bay_a02.coast_root.get_node_or_null("A02CoastRock_" + ROCK_ID)
	_data.merge({"views":{}, "loop":[], "protection":{}})
	_capture_protected_contracts()
	match _arg("--env-art-01-r01-case", "geometry"):
		"seed":
			await _seed_legacy_foot()
			await _formal_walk()
			return
		"exercise":
			await _exercise()
			return
		"rollback":
			await _native_load("candidateOnOldGeometry")
			checks.rollbackTraversal = await _walk_route([MAIN_JOIN, COMMUTE_JOIN], .22, false)
			return
		"bicycle":
			await _ride_private_bay()
			return
	_set_marker("r01_profile")
	_sample_geometry()
	_write_report()
	await _fixed_player_view("a-shoulder", V01, V01_TARGET)
	await _fixed_player_view("a-low-reverse",Vector3(5.10,3.94,-10.7),Vector3(3.3,2.73,-6.95))
	await _fixed_player_view("b-porch", PORCH, PORCH_TARGET)
	await _fixed_player_view("b-window", WINDOW, WINDOW_TARGET)
	var rock_center: Vector3 = visual_rock.to_global(visual_rock.mesh.get_aabb().get_center())
	await _fixed_player_view("c-near-rock", Vector3(4.28, float(_ground_hit(4.28,13.68).at[1])+0.83,13.68), rock_center)
	await _fixed_player_view("c-side-rock", Vector3(5.80, float(_ground_hit(5.80,15.88).at[1])+1.18,15.88), rock_center)
	await _fixed_player_view("c-far-rock", Vector3(0.4,2.25,9.8), rock_center)
	app.lighting.set_weather("night")
	await _pause(.75)
	await _fixed_player_view("a-rain", V01, V01_TARGET)
	await _fixed_player_view("b-window-rain", WINDOW, WINDOW_TARGET)
	app.lighting.set_weather("day")
	await _pause(.35)
	if OS.get_cmdline_user_args().has("--no-env-art-01"):
		await _native_home_and_shoulder()
		checks.a0Traversal = await _seam_traverse(false)
	_write_report()

func _fixed_player_view(id: String, eye: Vector3, look: Vector3) -> void:
	# The real player camera stays active. Ignore host pointer motion only while the diagnostic pose is fixed.
	var previous: bool = pilot.is_processing_unhandled_input()
	pilot.set_process_unhandled_input(false)
	await super._fixed_player_view(id, eye, look)
	pilot.set_process_unhandled_input(previous)


func _sample_geometry() -> void:
	var nodes := {}
	for road in ROADS:
		var deck: MeshInstance3D = bay_town.get_node(road)
		var shoulder: MeshInstance3D = deck.get_node("GradedVerge")
		for view in [deck, shoulder]:
			var mesh: Mesh = view.mesh
			var arrays := mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var indices = arrays[Mesh.ARRAY_INDEX]
			if indices == null or indices.is_empty():
				indices = range(vertices.size())
			var triangles := []
			for i in range(0, indices.size(), 3):
				var points := []
				for j in range(i,i+3):
					points.append(view.to_global(vertices[indices[j]]))
				if points.all(func(p:Vector3): return p.x < 1.6) or points.all(func(p:Vector3): return p.x > 5.6) 					or points.all(func(p:Vector3): return p.z < -10.6) or points.all(func(p:Vector3): return p.z > -5.7):
					continue
				var tri := []
				for j in range(3):
					var index: int = indices[i+j]
					tri.append([_xyz(points[j]),_xyz(normals[index]),[uvs[index].x,uvs[index].y]])
				triangles.append([i/3,tri])
			var shape: CollisionShape3D
			if view == deck:
				shape = bay_town.get_node(road+"_collision").get_child(0)
			else:
				shape = view.get_child(0).get_child(0)
			var material: ShaderMaterial = view.material_override
			var navigation: NavigationMesh = bay_town.get_node(road+"_navigation").navigation_mesh
			var polygons := []
			for polygon_i in navigation.get_polygon_count():
				polygons.append(navigation.get_polygon(polygon_i))
			nodes[str(bay_town.get_path_to(view))] = {"material":material.shader.resource_path,
				"faces":mesh.get_faces().size()/3, "renderHash":_sha_variant(mesh.get_faces()),
				"collisionHash":_sha_variant(shape.shape.get_faces()), "localTriangles":triangles,
				"navigationPolygonsHash":_sha_variant(polygons)}
	var grid := []
	for z:float in [-5.9,-6.5,-7.05,-7.65,-8.2,-8.75,-9.25,-9.85,-10.4]:
		for x:float in [1.8,2.4,3.0,3.6,4.2,4.8,5.4]:
			grid.append([x,z,_layers(x,z)])
	var dense := []
	# Exact rectangle edges and spacing <= 0.125 m.
	for j in 16:
		for i in 21:
			var x := lerpf(LEFT,RIGHT,i/20.0)
			var z := lerpf(SOUTH,NORTH,j/15.0)
			dense.append([x,z,_layers(x,z)])
	_data["geometry"] = {"meshes":nodes,"grid63":grid,"dense336":dense}
	checks.meshSource = nodes.values().all(func(n): return n.renderHash==n.collisionHash)

func _layers(x:float, z:float) -> Array:
	var excluded: Array[RID] = []
	var hits := []
	for _i in 8:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(x,5.2,z),Vector3(x,-1.5,z),2,excluded)
		var hit: Dictionary = pilot.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty():
			break
		excluded.append(hit.rid)
		hits.append({"body":str(hit.collider.get_path()),"at":_xyz(hit.position),"normal":_xyz(hit.normal),"face":hit.face_index})
	return hits

func _xyz(at:Vector3) -> Array:
	return [at.x,at.y,at.z]

func _observe_support() -> Dictionary:
	var feet: Vector3 = pilot.global_position
	var support := _layers(feet.x, feet.z)
	return {"feet":_xyz(feet), "grounded":pilot.is_on_floor(), "support":support.front() if not support.is_empty() else {},
		"waterMode":pilot.water_mode, "mounted":pilot.bike_riding or pilot.boat_riding}


func _native_load(label: String) -> void:
	_set_marker("r01_native_load_" + label)
	var slot: String = app.session_path
	var state := _fixture_json(slot)
	if state.get("diveJournal") != "g34c" or not state.has("player"):
		checks[label] = false
		_write_report()
		return
	var desired: Vector3 = _point(state.player.pos)
	var sha := FileAccess.get_sha256(slot)
	await _tap(KEY_F9)
	await _pause(.55)
	await _capture_mouse()
	var current := _observe_support()
	var feet: Vector3 = _point(current.feet)
	var slot_matches: bool = FileAccess.get_sha256(slot)==sha and state.get("schemaVersion")=="2.1.0" 		and state.get("townStory")=="g33b" and int(state.residentLife.version)==3 		and _same_counts(app.inventory.stacks,state.inventory.stacks) and app.marine_journal.observed==state.diveObservationsV1
	checks[label] = slot_matches and current.grounded and not current.mounted and current.waterMode == 0 		and not current.support.is_empty() and _xz_gap(feet,desired) < .065 and absf(feet.y - desired.y) < .21
	var artifacts := {}
	for suffix in ["", ".bak", ".tmp", ".bak.tmp", ".g34c-previous", ".g34c-previous.tmp", ".g34c-transaction"]:
		artifacts["primary" if suffix.is_empty() else suffix] = {"exists":FileAccess.file_exists(slot+suffix) or DirAccess.dir_exists_absolute(slot+suffix),
			"sha256":FileAccess.get_sha256(slot+suffix) if FileAccess.file_exists(slot+suffix) else null}
	_data[label] = {"savedFeet":_xyz(desired),"loaded":current,"slotSha":sha,"keyFieldsMatch":slot_matches,
		"schema":state.schemaVersion,"residentLifeVersion":state.residentLife.version,"story":state.townStory,
		"inventoryTypes":state.inventory.stacks.size(),"observations":state.diveObservationsV1.size(),
		"artifactsAfterLoad":artifacts}
	_write_report()


func _seed_legacy_foot() -> void:
	_set_marker("r01_authorized_legacy_foot_fixture")
	var floor_hit := _ground_hit(OLD_FOOT.x, OLD_FOOT.y)
	if floor_hit.is_empty():
		checks.legacyFootFixture = false
		return
	var support: Vector3 = _point(floor_hit.at)
	var eye: Vector3 = support + Vector3.UP * (pilot.DEFAULT_EYE_HEIGHT + .025)
	pilot.place_at_look(eye, eye + Vector3(1,0,1), pilot.DEFAULT_EYE_HEIGHT)
	await _pause(.30)
	_data["legacyFixture"] = {"placement":"Measured original support. Seed is an actual native F5, in a new isolated slot.",
		"supportBeforePlacement":_observe_support()}
	var settled: Dictionary = _data.legacyFixture.supportBeforePlacement
	checks.legacyFootFixture = settled.grounded and str(settled.support.get("body","")).contains("coast_walk/GradedVerge")
	if checks.legacyFootFixture:
		await _tap(KEY_F5)
		await _pause(.20)
		await _native_load("legacySlot")


func _exercise() -> void:
	await _native_load("oldSlotOnCandidate")
	if not checks.get("oldSlotOnCandidate", false):
		return
	await _tap(KEY_F5)
	await _pause(.25)
	checks.disconnectForReload = await _walk_route([MAIN_JOIN], .20, false)
	await _native_load("candidateSeamF5F9")
	await _formal_walk()
	_set_marker("r01_crossings_day")
	checks.dayShoulder = await _seam_traverse(false)
	_set_marker("r01_crossings_rain")
	app.lighting.set_weather("night")
	await _pause(.5)
	checks.rainShoulder = await _seam_traverse(false)
	app.lighting.set_weather("day")
	await _pause(.45)
	if checks.dayShoulder and checks.rainShoulder:
		_set_marker("r01_native_motion_clip")
		bay_record_clip = true
		RenderingServer.frame_post_draw.connect(_capture_bay_clip_frame)
		checks.dynamicPass = await _seam_traverse(true)
		bay_record_clip = false
		RenderingServer.frame_post_draw.disconnect(_capture_bay_clip_frame)
		_data["clipFrames"] = bay_clip_frames
		_write_report()
	_set_marker("r01_original_berth")
	checks.dockPass = await _walk_route(_berth_route().slice(6), .25, false)
	if checks.dockPass:
		await _aim(boat.anchor + Vector3.UP * .42)
		await _tap(KEY_E)
		checks.originalBoard = pilot.boat_riding
	_write_report()


func _seam_traverse(film: bool) -> bool:
	if not await _walk_route([MAIN_JOIN], .20, false):
		return false
	# Cross the original coast shoulder from the landward branch and traverse the same strip in reverse.
	var forward := [Vector3(2.73, 0.0, -7.87), CUT_LAND, CUT_SHOULDER, CUT_DECK, COMMUTE_JOIN]
	if not await _walk_route(forward, .14, false):
		return false
	if film:
		return bay_clip_frames >= 24
	forward.reverse()
	return await _walk_route(forward.slice(1), .14, false) and await _walk_route([MAIN_JOIN], .20, false)


func _formal_walk() -> void:
	if not await _walk_route([MAIN_JOIN], .22, false):
		checks.formalEntry = false
		return
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_set_marker("r01_formal_walk_setup")
	route_timing = true
	route_finished = false
	motion_trace = []
	_sample_motion_trace()
	_timed_walk.call_deferred()
	await _window("r01_native_junction_walk_30s", 30.35)
	var direction_checks: int = _data.get("timedWaypoints", 0)
	route_timing = false
	while not route_finished and _stop.is_empty():
		await _pause(.10)
	process_frame.disconnect(_on_sample_frame_s2a)
	var travel := 0.0
	for i in range(1, motion_trace.size()):
		travel += _xz_gap(_point(motion_trace[i - 1].feet),_point(motion_trace[i].feet))
	_data["formalMotion"] = {"meters":travel,"waypointsInWindow":direction_checks,"samples":motion_trace}
	var window: Dictionary = _data.windows.back()
	checks.formalNativeMovement = window.secs >= 30.0 and travel >= 29.0 and direction_checks >= 5 and checks.get("timedRoute", false)
	checks.formalThresholds = checks.formalNativeMovement and window.fps >= 45.0 and window.frameMs.p95 <= 23.012
	_write_report()


func _sample_motion_trace() -> void:
	while route_timing and _stop.is_empty():
		motion_trace.append({"atMs":Time.get_ticks_msec(),"feet":_xyz(pilot.global_position),"grounded":pilot.is_on_floor()})
		await _pause(.10)


func _timed_walk() -> void:
	var to := [COMMUTE_JOIN,Vector3(5.18,0,-10.30),Vector3(5.18,0,-15.80)]
	var back := [Vector3(5.18,0,-10.30),COMMUTE_JOIN,MAIN_JOIN]
	_data["timedWaypoints"] = 0
	checks.timedRoute = true
	while route_timing and _stop.is_empty():
		for goal in to + back:
			if not route_timing:
				break
			if not await _walk_route([goal], .22, false):
				checks.timedRoute = false
				break
			_data.timedWaypoints += 1
		if not checks.timedRoute:
			break
	route_finished = true


func _xz_gap(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x,a.z - b.z).length()


func _ride_private_bay() -> void:
	_set_marker("r01_bicycle_from_normal_spawn")
	var bike: Node3D = bay_town.bicycle
	checks.bikeHomeApproach = await _walk_route(HOME_DOCK.slice(0,1), .29, false)
	if not checks.bikeHomeApproach:
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.bikeYardApproach = await _walk_route([HOME_DOCK[1],HOME_DOCK[2],Vector3(-4.73,0,3.63)],.30,false)
	if not checks.bikeYardApproach:
		return
	await _aim_player_toward(pilot,cam,bike.anchor + Vector3.UP*.72,26)
	await _tap(KEY_E)
	await _pause(.30)
	checks.bikeMounted = pilot.bike_riding
	if not checks.bikeMounted:
		return
	await _tap(KEY_B)
	_data["bikeMotion"] = []
	# G29 COTTAGE_DRIVE_OUT + first two original saltwind_commute keypoints.
	for goal: Vector2 in [Vector2(-.6,3.65),Vector2(2.55,1.45),Vector2(3.45,-5.7),Vector2(4.85,-8.35),Vector2(1.35,-8.63)]:
		if not await _ride_native(bike,goal):
			checks.bikeThroughJunction = false
			await _photo("bike-stop")
			_write_report()
			return
	checks.bikeThroughJunction = true
	await _hold(KEY_SPACE,1.0)
	checks.bikeParked = absf(bike.speed) < .07
	await _tap(KEY_E)
	await _pause(.35)
	_data["bikeDismount"] = _observe_support()
	checks.bikeDismountSafe = not pilot.bike_riding and pilot.is_on_floor() and pilot.water_mode==0
	_write_report()


func _ride_native(bike: Node3D, target: Vector2) -> bool:
	# Steering and throttle mirror the existing G29 native route driver.
	var start: Vector3 = bike.anchor
	var end := Time.get_ticks_msec() + 15000
	var achieved := false
	var samples := []
	var next_sample := 0
	while Time.get_ticks_msec() < end and _stop.is_empty() and pilot.bike_riding:
		var offset := target - Vector2(bike.anchor.x,bike.anchor.z)
		if offset.length() <= .66:
			achieved = true
			break
		var turn := wrapf(atan2(offset.x,offset.y) - float(bike.yaw),-PI,PI)
		_key(KEY_A, turn > .065)
		_key(KEY_D, turn < -.065)
		_key(KEY_W, absf(turn) < .97)
		if Time.get_ticks_msec() >= next_sample:
			next_sample = Time.get_ticks_msec() + 180
			samples.append({"atMs":Time.get_ticks_msec(),"anchor":_xyz(bike.anchor),"speed":bike.speed,
				"velocity":_xyz(bike.body.velocity),"grounded":bike.body.is_on_floor()})
		for _i in 2:
			await physics_frame
	for key in [KEY_W,KEY_A,KEY_D]:
		_key(key,false)
	_data.bikeMotion.append({"from":_xyz(start),"target":[target.x,target.y],"arrived":achieved,"to":_xyz(bike.anchor),"samples":samples})
	_write_report()
	return achieved
