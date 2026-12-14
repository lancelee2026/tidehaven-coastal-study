extends "../g34c/r01_route.gd"
## Fixed fixtures for image comparison only. Traversal uses the existing G22/G23 input driver.

const ROCK_ID := "south_cove_side"
const V01 := Vector3(3.549, 4.639, -6.464)
const V01_TARGET := Vector3(6.3, 2.65, -13.0)
const PORCH := Vector3(-6.523, 4.32, 2.361)
const PORCH_TARGET := Vector3(2.0, 2.45, -2.8)
const WINDOW := Vector3(-4.85, 4.25, -0.65)
const WINDOW_TARGET := Vector3(16.0, 1.65, 2.0)
var bay_a02: Node
var bay_town: Node
var shore_line: Array
var visual_rock: MeshInstance3D
var bay_motion_done := false
var bay_record_clip := false
var bay_clip_frames := 0
var bay_last_clip_ms := 0

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var a02 = app.worlds.sea_art_a02
	var expected := not OS.get_cmdline_user_args().has("--no-env-art-01")
	var material: ShaderMaterial = app.worlds.town.get_node("coast_walk").material_override
	var applied := material.shader.resource_path.ends_with("private_bay_junction.gdshader")
	manifest["privateBayArtExpected"] = expected
	manifest["privateBayArtApplied"] = applied
	manifest["privateBayArtEnabled"] = a02.get("private_bay_art_enabled")
	if expected != applied or a02.get("private_bay_art_enabled") != expected:
		errors.append("ENV_ART_01_VARIANT_MISMATCH")
	return errors

func _extra_check() -> void:
	if OS.get_cmdline_user_args().has("--env-art-01-manual"):
		_set_marker("env_art_01_manual_play")
		checks.manualEntryReady = root.get_camera_3d() == pilot.camera
		_write_report()
		await _pause(120.0)
		return
	_set_marker("env_art_01_setup")
	bay_town = app.worlds.town
	bay_a02 = app.worlds.sea_art_a02
	shore_line = _centerline(bay_town.data,"coast_walk")
	visual_rock = bay_a02.coast_root.get_node_or_null("A02CoastRock_" + ROCK_ID)
	_data.merge({"views":{},"loop":[],"sceneBudget":{},"protection":{},
		"scope":"Fixed player.camera comparison fixtures. Native inputs for continuous local routes, sit/rise, mounted controls and isolated F5/F9."})
	checks.baselineObjects = is_instance_valid(visual_rock) and shore_line.size() >= 8
	if not checks.baselineObjects:
		return
	_capture_protected_contracts()
	if OS.get_cmdline_user_args().has("--env-art-01-protection"):
		await _porch_protection()
		_write_report()
		return
	await _baseline_views()
	if _stop.is_empty():
		await _native_home_and_shoulder()
	if _stop.is_empty():
		await _sample_native_window()
	if _stop.is_empty():
		await _rain_short_pass()
	if _stop.is_empty():
		await _rock_and_dock_route()
	if _stop.is_empty():
		await _isolated_save()
	if _stop.is_empty():
		await _shoreline_input()
	_write_report()

func _capture_protected_contracts() -> void:
	for road in ["coast_walk", "saltwind_commute"]:
		var body: StaticBody3D = bay_town.get_node(road + "_collision")
		var nav: NavigationRegion3D = bay_town.get_node(road + "_navigation")
		var verge: MeshInstance3D = bay_town.get_node(road + "/GradedVerge")
		var verge_shape: CollisionShape3D = verge.find_children("*","CollisionShape3D",true,false).front()
		_data.protection[road] = {"collision":_sha_variant(body.get_child(0).shape.get_faces()),
			"navigation":_sha_variant(nav.navigation_mesh.vertices),"shoulderCollision":_sha_variant(verge_shape.shape.get_faces()),
			"shoulderVisualGeometry":_sha_variant(verge.mesh.get_faces()),"triangles":verge.mesh.get_faces().size()/3}
	var collided: StaticBody3D = bay_a02.coast_root.get_node_or_null("A02RockCollider_" + ROCK_ID)
	var shapes := []
	if is_instance_valid(collided):
		for s: CollisionShape3D in collided.get_children():
			shapes.append({"transform":str(s.transform),"size":str((s.shape as BoxShape3D).size)})
	_data.protection.rock = {"geometry":_sha_variant(visual_rock.mesh.get_faces()),"transform":str(visual_rock.transform),
		"colliderTransform":str(collided.transform) if is_instance_valid(collided) else null,"collider":shapes,
		"aabb":str(visual_rock.mesh.get_aabb()),"materialClass":visual_rock.material_override.get_class()}
	_data.protection.boat = {"id":boat.ID,"berth":_bare(boat.berth),"dock":_bare(boat.dock_hint)}
	_data.protection.sampleLines = _ground_profile()
	var batches := {}
	for item in bay_a02.coast_root.get_children():
		if item is MultiMeshInstance3D:
			batches[item.name] = {"instances":item.multimesh.instance_count,
				"sampleNearPorch":_flora_proximity(item.multimesh)}
	_data.protection.flora = batches

func _sha_variant(value: Variant) -> String:
	var digest := HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(var_to_bytes(value))
	return digest.finish().hex_encode()

func _flora_proximity(mm: MultiMesh) -> Array:
	var rows := []
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		if t.origin.x >= -5.8 and t.origin.x <= -1.1 and t.origin.z >= 1.3 and t.origin.z <= 6.0:
			rows.append({"at":_bare(t.origin),"scale":_bare(t.basis.get_scale())})
	return rows

func _ground_hit(x: float, z: float, exclude: Array[RID] = []) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x,5.2,z),Vector3(x,-1.5,z),2,exclude)
	var hit: Dictionary = pilot.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return {}
	return {"at":_bare(hit.position),"normal":_bare(hit.normal),"body":str(hit.collider.get_path()),"rid":hit.rid}

func _ground_profile() -> Array:
	var rows := []
	for z in [-5.9,-6.5,-7.05,-7.65,-8.2,-8.75,-9.25,-9.85,-10.4]:
		for x in [1.8,2.4,3.0,3.6,4.2,4.8,5.4]:
			var hit := _ground_hit(x,z)
			if hit.is_empty():
				continue
			var excluding: Array[RID] = [hit.rid]
			var underneath := _ground_hit(x,z,excluding)
			hit.erase("rid")
			underneath.erase("rid")
			rows.append({"x":x,"z":z,"top":hit,"nextLayer":underneath})
	return rows

func _baseline_views() -> void:
	_set_marker("env_art_01_fixed_player_camera")
	var rock_mid: Vector3 = visual_rock.to_global(visual_rock.mesh.get_aabb().get_center())
	var shore_near := _ground_hit(4.28,13.68)
	var shore_side := _ground_hit(5.80,15.88)
	var adjacent := Vector3(4.28, float(shore_near.get("at",[0,.6,0])[1]) + .83,13.68)
	var side := Vector3(5.80, float(shore_side.get("at",[0,.6,0])[1]) + 1.18,15.88)
	await _fixed_player_view("b-porch",PORCH,PORCH_TARGET)
	await _fixed_player_view("b-window",WINDOW,WINDOW_TARGET)
	await _fixed_player_view("a-shoulder",V01,V01_TARGET)
	await _fixed_player_view("a-low-reverse",Vector3(5.10,3.94,-10.7),Vector3(3.3,2.73,-6.95))
	await _fixed_player_view("c-near-rock",adjacent,rock_mid)
	await _fixed_player_view("c-side-rock",side,rock_mid)
	await _fixed_player_view("c-far-rock",Vector3(0.4,2.25,9.8),rock_mid)
	app.lighting.set_weather("night")
	await _pause(.75)
	await _fixed_player_view("a-rain",V01,V01_TARGET)
	await _fixed_player_view("b-window-rain",WINDOW,WINDOW_TARGET)
	app.lighting.set_weather("day")
	_write_report()

func _fixed_player_view(id: String, eye: Vector3, look: Vector3) -> void:
	if not _stop.is_empty():
		return
	pilot.set_physics_process(false)
	pilot.place_at_look(eye,look,pilot.DEFAULT_EYE_HEIGHT)
	await _pause(.4)
	var budget: Array = []
	for i in 24:
		await RenderingServer.frame_post_draw
		budget.append(_counters())
	checks[id] = await _photo(id)
	var environment: Environment = cam.environment if cam.environment != null else app.lighting.env_res
	_data.views[id] = {"eye":_bare(cam.global_position),"forward":_bare(-cam.global_basis.z),"fov":cam.fov,
		"weather":app.lighting.current_weather,"isPlayerCamera":root.get_camera_3d()==pilot.camera,
		"exposure":environment.tonemap_exposure,"activeEnvironment":environment.resource_path,
		"sdfgi":environment.sdfgi_enabled,"counters":budget}

func _native_home_and_shoulder() -> void:
	_set_marker("env_art_01_native_home")
	# Start at the normal home spawn after the fixed image fixtures.
	pilot.place_at_look(Vector3(-5.04,4.32,-.92),Vector3(-6.48,3.68,-.02),pilot.DEFAULT_EYE_HEIGHT)
	pilot.set_physics_process(true)
	await _capture_mouse()
	checks.homeInterior = await _walk_route(HOME_DOCK.slice(0,1),.29,false)
	if not checks.homeInterior:
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.porchAccess = await _walk_route(HOME_DOCK.slice(1,2),.29,false)
	if not checks.porchAccess:
		return
	if await _walk_route([Vector3(-5.60,0,2.68)],.36,false):
		await _aim(app.dive_gear.to_global(Vector3(0,.36,.22)))
		await _tap(KEY_E)
		checks.porchGear = app.audio_env.scuba_gear_mode
		await _tap(KEY_N)
	var access := [HOME_DOCK[1],HOME_DOCK[2]]
	access.append_array(shore_line.slice(0,6))
	checks.naturalApproach = await _walk_route(access,.24,false)

func _sample_native_window() -> void:
	if not checks.get("naturalApproach",false):
		return
	var start: Vector3 = pilot.global_position
	var first_index: int = _data.loop.size()
	_set_marker("env_art_01_native_short_window")
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	_sample_route.call_deferred()
	await _window("ordinary_shoulder_walk", 12.0)
	var dist: float = start.distance_to(pilot.global_position)
	# The route travels both ways. Final displacement need not be large.
	while not bay_motion_done and _stop.is_empty():
		await _pause(.20)
	process_frame.disconnect(_on_sample_frame_s2a)
	var traveled := 0.0
	for row in _data.loop.slice(first_index):
		traveled += _point(row.start).distance_to(_point(row.feet))
	_data["shortWindowMotion"] = {"from":_bare(start),"to":_bare(pilot.global_position),"netM":dist,"nativeWaypointTravelM":traveled}
	if not _data.windows.is_empty():
		var window: Dictionary = _data.windows.back()
		checks.validWorkload = window.secs >= 10.0 and window.secs <= 20.0 and traveled >= 12.0
		checks.shortBudget = checks.validWorkload and window.fps >= 45.0 and window.frameMs.p95 <= 23.012

func _sample_route() -> void:
	await _pause(.1)
	checks.nativeForward = await _walk_route(shore_line.slice(6,9),.24,false)
	var back := shore_line.slice(5,8)
	back.reverse()
	checks.nativeReverse = checks.nativeForward and await _walk_route(back,.26,false)
	bay_motion_done = true
	_write_report()

func _rain_short_pass() -> void:
	if not checks.get("nativeReverse",false):
		return
	_set_marker("env_art_01_rain_route")
	app.lighting.set_weather("night")
	await _pause(.35)
	checks.rainForward = await _walk_route(shore_line.slice(6,8),.25,false)
	var reverse := shore_line.slice(5,7)
	reverse.reverse()
	checks.rainReverse = checks.rainForward and await _walk_route(reverse,.25,false)
	app.lighting.set_weather("day")
	await _pause(.5)
	if checks.rainReverse and OS.get_cmdline_user_args().has("--env-art-01-clip"):
		_set_marker("env_art_01_native_clip")
		bay_record_clip = true
		RenderingServer.frame_post_draw.connect(_capture_bay_clip_frame)
		checks.clipNative = await _walk_route(shore_line.slice(6,9),.25,false)
		bay_record_clip = false
		RenderingServer.frame_post_draw.disconnect(_capture_bay_clip_frame)
		checks.clipFrames = bay_clip_frames >= 40
		_data["nativeClip"] = {"frames":bay_clip_frames,"targetCaptureFps":12,"mode":"Screenshot series during native movement, outside the timing window"}
		var return_points := shore_line.slice(5,8)
		return_points.reverse()
		checks.filmReturn = await _walk_route(return_points,.25,false)

func _capture_bay_clip_frame() -> void:
	var now := Time.get_ticks_msec()
	if not bay_record_clip or now - bay_last_clip_ms < 83 or root.get_camera_3d() != pilot.camera or bay_clip_frames >= 90:
		return
	bay_last_clip_ms = now
	var frame: Image = root.get_texture().get_image()
	frame.resize(960,540,Image.INTERPOLATE_BILINEAR)
	if frame.save_jpg(_thermal_dir.path_join("clip-%03d.jpg" % bay_clip_frames),.83) == OK:
		bay_clip_frames += 1

func _rock_and_dock_route() -> void:
	if not checks.get("nativeReverse",false):
		return
	_set_marker("env_art_01_native_berth")
	var berth_points := _berth_route().slice(6)
	checks.dockPass = await _walk_route(berth_points,.24,false)
	if not checks.dockPass:
		return
	await _aim(boat.anchor + Vector3.UP*.42)
	await _tap(KEY_E)
	checks.originalBoard = pilot.boat_riding

func _isolated_save() -> void:
	if not checks.get("dockPass",false):
		return
	var source: String = app.session_path
	await _tap(KEY_F5)
	await _pause(.25)
	var state := _fixture_json(source)
	checks.isolatedSave = not state.is_empty() and state.get("diveJournal")=="g34c"
	if not checks.isolatedSave:
		return
	var sha := FileAccess.get_sha256(source)
	var f5_pos: Vector3 = pilot.global_position
	await _tap(KEY_N)
	await _tap(KEY_F9)
	await _pause(.28)
	checks.f9Protected = FileAccess.get_sha256(source)==sha and pilot.global_position.distance_to(f5_pos)<.25 \
		and state.audio.scubaGearMode==app.audio_env.scuba_gear_mode and _same_counts(app.inventory.stacks,state.inventory.stacks) \
		and state.get("schemaVersion")=="2.1.0" and state.get("townStory")=="g33b" and int(state.residentLife.version)==3 \
		and app.marine_journal.observed==state.diveObservationsV1
	_data["isolatedSave"]={"sha256":sha,"bytes":FileAccess.get_file_as_bytes(source).size(),"f5Feet":_bare(f5_pos),
		"f9Feet":_bare(pilot.global_position),"schema":state.schemaVersion,"story":state.townStory,"aboard":state.player.get("aboard"),
		"resources":state.inventory.stacks,"observations":state.diveObservationsV1}


func _shoreline_input() -> void:
	_set_marker("env_art_01_native_rock")
	var point := Vector2(4.15,13.70)
	var ground := _ground_hit(point.x,point.y)
	if ground.is_empty():
		checks.shoreFixtureSupport = false
		return
	checks.shoreFixtureSupport = not ground.body.contains("A02RockCollider")
	var origin: Vector3 = _point(ground.at)
	pilot.clear_boat_mode()
	pilot.place_at_look(origin + Vector3.UP * pilot.DEFAULT_EYE_HEIGHT, visual_rock.global_position,pilot.DEFAULT_EYE_HEIGHT)
	await _capture_mouse()
	var target: Vector3 = visual_rock.global_position
	var low_route := [Vector3(4.45,0,14.05),Vector3(4.73,0,14.2)]
	checks.nearShoreNativeApproach = await _walk_route(low_route,.44,false)
	var displacement: Vector3 = target - pilot.global_position
	displacement.y = 0.0
	var collision := KinematicCollision3D.new()
	var hit: bool = pilot.test_move(pilot.global_transform,displacement.limit_length(3.0),collision)
	var body: Node = collision.get_collider() if hit else null
	var collider_path: String = str(body.get_path()) if is_instance_valid(body) else ""
	_data["rockNative"] = {"fixtureOnlyAtStart":_bare(origin),"feet":_bare(pilot.global_position),
		"probeBody":collider_path,"approached":checks.nearShoreNativeApproach,"rock":_bare(target),
		"forwardCapsuleSweepM":minf(displacement.length(),3.0)}


func _porch_protection() -> void:
	_set_marker("env_art_01_porch_protection")
	var bike: Node3D = bay_town.bicycle
	var cat_before := _bare(cat.global_position)
	var home := HOME_DOCK.slice(0,1)
	checks.initialHome = await _walk_route(home,.30,false)
	if not checks.initialHome:
		return
	if not app.worlds.is_front_door_open():
		await _aim(Vector3(-6.48,3.68,-.02))
		await _tap(KEY_E)
	checks.doorAndDeck = await _walk_route(HOME_DOCK.slice(1,2),.29,false)
	if not checks.doorAndDeck:
		return
	var row: Dictionary
	for seat in app.worlds.seating_spots:
		if seat.id == "porch_chair":
			row = seat
			break
	if not row.is_empty() and await _walk_route([_point(row.standPos)],.23,false):
		await _aim(_point(row.anchor))
		await _tap(KEY_C)
		checks.woodChair = pilot.is_seated and pilot.active_seat.get("id") == "porch_chair"
		if pilot.is_seated:
			await _tap(KEY_C)
		checks.woodChairStand = not pilot.is_seated
	else:
		checks.woodChair = false
	checks.stepReturn = await _walk_route([HOME_DOCK[1],HOME_DOCK[2],Vector3(-4.73,0,3.63)],.32,false)
	if checks.stepReturn:
		await _aim_player_toward(pilot,cam,bike.anchor + Vector3.UP*.72,26)
		await _tap(KEY_E)
		checks.bikeAccess = pilot.bike_riding
		if pilot.bike_riding:
			await _tap(KEY_B)
			await _tap(KEY_E)
			checks.bikeDismount = not pilot.bike_riding
	_data["catProtection"] = {"initialFeet":cat_before,"finalFeet":_bare(cat.global_position),"state":cat.state,
		"visualOnlyVegetation":bay_a02.coast_root.get_node("A02CoastFescueTufts") is MultiMeshInstance3D,
		"scope":"Read-only cat observation. Does not claim a feline traversal across the specific planted points."}
