extends "../g20/qa.gd"
## TE-G24-COAST-LIFE minimal native development verification.
## Uses real Godot keyboard/mouse event injection (inheriting g20/qa.gd damped aim):
##   1. Indoor cottage check -> walk out front door -> porch -> sandy foraging cove -> east_wharf berth -> return to cottage door.
##   2. Live seabird motion, boulder perch + natural flush on approach, gull call playback, weather roost (R), pause (Esc).
##   3. Live nearshore surf/swash pixel-change proof across consecutive frames + short dynamic clip frames (optional --capture-clip).
##   4. Short coastal walking observation (~12s, clearly labeled NOT a formal 30s QA window).

var capture_clip := false
var _short_perf_frames: Array[float] = []
var _short_perf_prev_us := 0

func _on_dev_frame() -> void:
	var now_u := Time.get_ticks_usec()
	if _short_perf_prev_us > 0:
		_short_perf_frames.append(float(now_u - _short_perf_prev_us) / 1000.0)
	_short_perf_prev_us = now_u

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	capture_clip = args.has("--capture-clip")
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	if not app.worlds.g24_coast_life_enabled or app.worlds.coast_life == null:
		push_error("G24 coast_life not enabled")
		quit(2)
		return

	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var cl = wl.coast_life

	app._dismiss_intro("skipped")
	await _wait_frames(20)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	var report := {
		"stage": "TE-G24-COAST-LIFE",
		"role": "development",
		"input": "native Godot keyboard/mouse event injection (g20/qa.gd damped aim)",
		"renderer": RenderingServer.get_current_rendering_method(),
		"output": str(root.size),
		"quality": app.lighting.quality_tier,
		"scale": root.scaling_3d_scale,
		"checks": {},
		"routeSteps": [],
		"birdSamples": [],
	}

	# 1. Indoor audio occlusion & initial state inside cottage
	var indoor_audio: Dictionary = app.audio_env.last_state.duplicate()
	var indoor_coast: Dictionary = cl.get_status()
	report.checks["indoorInitial"] = {
		"indoors": indoor_audio.get("isIndoors", false),
		"outdoorLowpassHz": indoor_audio.get("outdoorLowpassHz", 0.0),
		"swellAudioPlaying": indoor_coast.get("swellAudioPlaying", false),
		"seabirdsMounted": indoor_coast.get("seabirdsMounted", 0),
		"seabirdsVisible": indoor_coast.get("seabirdsVisible", 0),
		"shoreRocksMounted": indoor_coast.get("shoreRocksMounted", 0),
		"shoreGrassMounted": indoor_coast.get("shoreGrassMounted", 0),
		"surfShaderActive": indoor_coast.get("surfShaderActive", false),
	}

	# Capture fixed cottage sea-window view (using temporary camera without moving player)
	await _snap_fixed(Vector3(-1.35, 4.18, -3.2), Vector3(14.0, 1.8, 1.0), "01-cottage-window-seabirds.jpg")
	report.birdSamples.append({"at": "t0_indoor", "status": cl.get_status()})

	# 2. Real native walk out of cottage front door -> porch -> sandy cove -> foraging beach -> wharf -> return
	var front_door_open: bool = wl.is_front_door_open()
	var walk_ok := true
	var legs := [
		{"name": "to_door_inside",  "pts": [Vector3(-6.51, 2.68, -1.15)], "tol": 0.35, "openDoor": not front_door_open},
		{"name": "out_to_porch",    "pts": [Vector3(-6.51, 2.68, 1.55)], "tol": 0.38, "snap": "porch"},
		{"name": "down_steps",      "pts": [Vector3(-6.55, 2.42, 4.15), Vector3(-4.2, 1.95, 6.4)], "tol": 0.48},
		{"name": "foraging_cove",   "pts": [Vector3(-1.2, 1.15, 8.8), Vector3(1.8, 0.55, 10.2)], "tol": 0.52, "snap": "cove"},
		{"name": "approach_perch",  "pts": [Vector3(3.6, 0.45, 12.8)], "tol": 0.55, "checkFlush": true},
		{"name": "up_from_cove",    "pts": [Vector3(1.5, 0.70, 9.8), Vector3(-1.4, 1.25, 8.5), Vector3(-4.2, 1.95, 6.4), Vector3(-5.95, 2.42, 4.12)], "tol": 0.55},
		{"name": "shore_to_wharf",  "pts": [Vector3(-4.9, 2.52, 4.1), Vector3(-0.5, 2.57, 3.6), Vector3(1.9, 2.54, 1.6), Vector3(3.05, 2.65, -2.5), Vector3(3.55, 2.95, -6.5), Vector3(4.85, 3.25, -8.35), Vector3(5.18, 3.25, -10.3), Vector3(5.18, 3.25, -16.5), Vector3(5.18, 3.01, -19.35), Vector3(5.0, 3.02, -23.8), Vector3(6.54, 3.026, -23.8), Vector3(14.55, 0.226, -23.8)], "tol": 0.55, "checkBerth": true},
		{"name": "return_to_home",  "pts": [Vector3(6.54, 3.026, -23.8), Vector3(5.0, 3.02, -23.8), Vector3(5.18, 3.01, -19.35), Vector3(5.18, 3.25, -16.5), Vector3(5.18, 3.25, -10.3), Vector3(4.85, 3.25, -8.35), Vector3(3.55, 2.95, -6.5), Vector3(3.05, 2.65, -2.5), Vector3(1.9, 2.54, 1.6), Vector3(-0.5, 2.57, 3.6), Vector3(-4.9, 2.52, 4.1), Vector3(-6.45, 2.42, 4.12), Vector3(-6.51, 2.68, 1.55), Vector3(-6.51, 2.68, -1.2)], "tol": 0.55},
	]

	var berth_ok := false
	var flushed_ok := false
	var cove_forage_count := 0
	var short_perf_start_us := 0
	var short_perf_drawn_start := 0
	var short_perf_active := false

	for leg in legs:
		if leg.get("openDoor", false):
			await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
			await _tap(KEY_E)
			await _wait_frames(8)

		if leg.name == "shore_to_wharf":
			# Start short native development performance observation (~12-16s coastal walk, NOT formal 30s QA)
			_short_perf_frames.clear()
			_short_perf_prev_us = 0
			short_perf_start_us = Time.get_ticks_usec()
			short_perf_drawn_start = Engine.get_frames_drawn()
			process_frame.connect(_on_dev_frame)
			short_perf_active = true

		for pt: Vector3 in leg.pts:
			await _aim_player_toward(pilot, cam, Vector3(pt.x, cam.global_position.y, pt.z), 16)
			var t_leg := Time.get_ticks_msec()
			var ok := false
			_key(KEY_SHIFT, true)
			_key(KEY_W, true)
			while Time.get_ticks_msec() - t_leg < 14000:
				var p: Vector3 = pilot.global_position
				if Vector2(pt.x - p.x, pt.z - p.z).length() <= float(leg.tol):
					ok = true
					break
				await _aim_player_toward(pilot, cam, Vector3(pt.x, cam.global_position.y, pt.z), 2)
				await physics_frame
			_key(KEY_W, false)
			_key(KEY_SHIFT, false)
			await physics_frame
			var end_p: Vector3 = pilot.global_position
			report.routeSteps.append({
				"leg": leg.name,
				"goal": [pt.x, pt.z],
				"pos": [snappedf(end_p.x, 0.01), snappedf(end_p.y, 0.01), snappedf(end_p.z, 0.01)],
				"grounded": pilot.is_on_floor(),
				"ok": ok,
			})
			if not ok:
				walk_ok = false

		if leg.name == "shore_to_wharf" and short_perf_active:
			short_perf_active = false
			process_frame.disconnect(_on_dev_frame)
			var elapsed_s := float(Time.get_ticks_usec() - short_perf_start_us) / 1000000.0
			var drawn := Engine.get_frames_drawn() - short_perf_drawn_start
			var sorted: Array[float] = _short_perf_frames.duplicate()
			sorted.sort()
			var p95: float = sorted[mini(sorted.size() - 1, int(ceil(sorted.size() * 0.95)) - 1)] if not sorted.is_empty() else 0.0
			report.checks["shortDevCoastObservation"] = {
				"purpose": "development short observation, not a formal 30s QA window",
				"seconds": snappedf(elapsed_s, 0.001),
				"drawnFrames": drawn,
				"fps": snappedf(float(drawn) / maxf(elapsed_s, 0.001), 0.01),
				"p95Ms": snappedf(p95, 0.001),
			}
			_write_gz_json("dev-coast-short-frames.json", {"framesMs": _short_perf_frames})

		if leg.get("snap", "") == "porch":
			await _snap_fixed(Vector3(-5.8, 4.10, 2.1), Vector3(6.5, 0.4, 14.5), "02-porch-to-cove.jpg")
			report.birdSamples.append({"at": "t1_porch", "status": cl.get_status()})

		if leg.get("snap", "") == "cove":
			# Count available shore foraging spots intact
			for rec in app.foraging.forage_nodes:
				if str(rec.get("id", "")).begins_with("cove_"):
					cove_forage_count += 1
			var cove_y: float = wl.sample_bed_height(0.8, 9.2)
			var cam_pos := Vector3(0.8, cove_y + 1.64, 9.2)
			var look_pt := Vector3(8.5, 1.0, 17.5)
			await _snap_fixed(cam_pos, look_pt, "03-cove-surf-and-gulls.jpg")

			# Live dynamic motion proof: compare 2 real frames separated by 2.2s (proves surf/foam & seabirds visibly change!)
			var sc := Camera3D.new()
			sc.fov = 64.0
			sc.near = 0.08
			sc.far = 450.0
			app.add_child(sc)
			sc.current = true
			sc.global_position = cam_pos
			sc.look_at(look_pt, Vector3.UP)
			await _wait_frames(8)
			var img_a := root.get_texture().get_image()
			var status_a: Dictionary = cl.get_status()

			if capture_clip:
				var clip_dir := out_dir.path_join("clip_frames")
				DirAccess.make_dir_recursive_absolute(clip_dir)
				# Capture ~8s @ ~10 fps (80 frames) of live sunny surf + soaring & perched gulls
				for fi in 80:
					await _wait_frames(5)
					var fr := root.get_texture().get_image()
					fr.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
					fr.save_jpg(clip_dir.path_join("frame_%03d.jpg" % fi), 0.84)
			else:
				var t_wait := Time.get_ticks_msec()
				while Time.get_ticks_msec() - t_wait < 3500:
					await process_frame

			var img_b := root.get_texture().get_image()
			var status_b: Dictionary = cl.get_status()
			var diff_val := _shore_image_diff(img_a, img_b)
			report.checks["liveDynamicSurfAndBirds"] = {
				"meanPixelDelta": snappedf(diff_val, 0.0001),
				"dynamicChanged": diff_val > 0.003,
				"gullCallsPlayed": status_b.get("gullCallsPlayed", 0),
				"swellAudioPlaying": status_b.get("swellAudioPlaying", false),
				"swellVolumeDb": status_b.get("swellVolumeDb", -80.0),
				"outdoorLowpassHz": app.audio_env.last_state.get("outdoorLowpassHz", 0.0),
			}
			report.birdSamples.append({"at": "t2_cove_a", "status": status_a})
			report.birdSamples.append({"at": "t3_cove_b", "status": status_b})
			sc.queue_free()

		if leg.get("checkFlush", false):
			# Walk right near south_cove_ledge_01 perched gull to verify natural flush takeoff
			var flush_target := Vector3(4.5, 0.25, 14.4)
			await _move_toward_xz(pilot, cam, flush_target, 0.6, 8.0, true)
			await _wait_frames(20)
			var st_flush: Dictionary = cl.get_status()
			for b in st_flush.get("seabirds", []):
				if b.id == "gull_perch_01" and b.mode == "fleeing":
					flushed_ok = true
			report.checks["perchedGullFlush"] = {"flushed": flushed_ok, "status": st_flush}

		if leg.get("checkBerth", false):
			var boat = wl.town.boat if wl.town != null else null
			var boat_pos: Vector3 = boat.hull.global_position if (boat != null and boat.hull != null) else Vector3(999, 0, 999)
			var berth_dist: float = pilot.global_position.distance_to(boat_pos)
			berth_ok = boat != null and berth_dist < 6.0
			report.checks["berthReached"] = {
				"ok": berth_ok,
				"boatMounted": boat != null,
				"boatPos": [snappedf(boat_pos.x, 0.01), snappedf(boat_pos.y, 0.01), snappedf(boat_pos.z, 0.01)],
				"distanceToBoatM": snappedf(berth_dist, 0.01),
				"surfAudioPoint": cl.get_status().get("surfAudioPoint", []),
			}

	# 3. Weather transition (native R key: day -> overcast -> night rainstorm -> day)
	await _tap(KEY_R) # overcast
	await _wait_frames(15)
	var st_overcast: Dictionary = cl.get_status()
	await _tap(KEY_R) # night rainstorm
	await _wait_frames(18)
	var st_night: Dictionary = cl.get_status()
	var cove_y2: float = wl.sample_bed_height(0.8, 9.2)
	await _snap_fixed(Vector3(0.8, cove_y2 + 1.64, 9.2), Vector3(8.5, 1.0, 17.5), "04-cove-rain-night.jpg")
	await _tap(KEY_R) # back to day
	await _wait_frames(15)
	var st_day_back: Dictionary = cl.get_status()

	report.checks["weatherBudget"] = {
		"overcastWeather": app.lighting.current_weather if false else st_overcast.get("weather"),
		"overcastBirdsVisible": st_overcast.get("seabirdsVisible", -1),
		"nightWeather": st_night.get("weather"),
		"nightBirdsVisible": st_night.get("seabirdsVisible", -1),
		"nightGullAudioPlaying": st_night.get("gullAudioPlaying", true),
		"dayResumedBirdsVisible": st_day_back.get("seabirdsVisible", -1),
		"ok": st_night.get("weather") == "night" and st_night.get("seabirdsVisible") == 0 and not st_night.get("gullAudioPlaying", true) and st_day_back.get("seabirdsVisible", 0) == 5,
	}

	# 4. Pause menu audio/sim pause check (native Esc key)
	await _tap(KEY_ESCAPE)
	await _wait_frames(8)
	var paused_state: Dictionary = cl.get_status()
	await _tap(KEY_ESCAPE)
	await _wait_frames(8)
	var unpaused_state: Dictionary = cl.get_status()
	report.checks["pauseBudget"] = {
		"paused": paused_state.get("paused", false),
		"resumed": not unpaused_state.get("paused", true),
		"ok": paused_state.get("paused", false) and not unpaused_state.get("paused", true),
	}

	# Compute total soaring displacement between t0 and t3
	var max_bird_move := 0.0
	if report.birdSamples.size() >= 4:
		var a_map := {}
		for b in report.birdSamples[0].status.get("seabirds", []):
			a_map[b.id] = Vector3(b.xyz[0], b.xyz[1], b.xyz[2])
		for b in report.birdSamples[3].status.get("seabirds", []):
			if a_map.has(b.id):
				max_bird_move = maxf(max_bird_move, a_map[b.id].distance_to(Vector3(b.xyz[0], b.xyz[1], b.xyz[2])))
	report.checks["soaringDisplacementM"] = snappedf(max_bird_move, 0.01)
	report.checks["coveForageSpotsIntact"] = cove_forage_count
	report.checks["routeWalkOk"] = walk_ok

	var overall_ok: bool = (
		walk_ok
		and berth_ok
		and flushed_ok
		and cove_forage_count == 12
		and max_bird_move > 4.0
		and report.checks["liveDynamicSurfAndBirds"].get("dynamicChanged", false)
		and report.checks["liveDynamicSurfAndBirds"].get("gullCallsPlayed", 0) >= 1
		and report.checks["weatherBudget"].get("ok", false)
		and report.checks["pauseBudget"].get("ok", false)
	)
	report["ok"] = overall_ok

	var f := FileAccess.open(out_dir.path_join("g24-dev-route.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()

	wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_DEV_ROUTE_DONE ok=", overall_ok, " out=", out_dir)
	quit(0 if overall_ok else 1)


func _snap_fixed(pos: Vector3, look_at_pt: Vector3, filename: String) -> void:
	var sc := Camera3D.new()
	sc.fov = 64.0
	sc.near = 0.08
	sc.far = 450.0
	app.add_child(sc)
	sc.current = true
	sc.global_position = pos
	sc.look_at(look_at_pt, Vector3.UP)
	await _wait_frames(10)
	var img := root.get_texture().get_image()
	img.save_jpg(out_dir.path_join(filename), 0.87)
	sc.queue_free()
	await _wait_frames(2)


func _shore_image_diff(a: Image, b: Image) -> float:
	# Sample lower-left / center shoreline region (where waves & foam break)
	var w := a.get_width()
	var h := a.get_height()
	var total := 0.0
	var count := 0
	for y in range(int(h * 0.45), int(h * 0.92), 12):
		for x in range(int(w * 0.05), int(w * 0.65), 12):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += (absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)) / 3.0
			count += 1
	return total / maxf(float(count), 1.0)


func _write_gz_json(filename: String, payload: Dictionary) -> void:
	var txt := JSON.stringify(payload)
	var f := FileAccess.open(out_dir.path_join(filename), FileAccess.WRITE)
	f.store_string(txt)
	f.close()


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame
