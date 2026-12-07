extends "../g20/qa.gd"
## TE-G24-COAST-LIFE Independent QA:
## 1. Two same-process real leave-coast-and-return trips along the real R01 saltwind_commute road,
##    verifying 106m suspend & 92m resume boundaries, mounted/visible birds, audio stop/restart,
##    and node/object/resource/tile/VRAM stability (explicitly distinguishing hide-suspend vs unload).
## 2. Full underwater audio verification (water_mix >= 0.95 -> gull audio stopped & G24 swell faded/stopped).

func _run() -> void:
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
	var ae = app.audio_env
	var stream = wl.reef_water.g20_stream
	var town = wl.town

	app._dismiss_intro("skipped")
	await _wait_frames(20)
	pilot.set_mouse_capture(true)
	await _wait_frames(6)

	# Build real R01 saltwind_commute road waypoints from production town data
	var road_pts: Array = town.production.roads.filter(func(r): return r.id == "saltwind_commute").front().points
	var outbound: Array[Vector3] = []
	for p in road_pts:
		var v := Vector3(float(p[0]), float(p[1]), float(p[2]))
		outbound.append(v)
		if Vector2(v.x - cl.anchor_xz.x, v.z - cl.anchor_xz.y).length() > 118.0:
			break
	var inbound: Array[Vector3] = outbound.duplicate()
	inbound.reverse()

	# Walk out of cottage onto the start of saltwind_commute
	if not wl.is_front_door_open():
		await _walk_pts(pilot, cam, [Vector3(-6.51, 2.68, -1.15)], 0.45)
		await _aim_player_toward(pilot, cam, Vector3(-6.51, 3.85, 0.0), 16)
		await _tap(KEY_E)
		await _wait_frames(8)

	await _walk_pts(pilot, cam, [
		Vector3(-6.51, 2.68, 1.55),
		Vector3(-6.55, 2.42, 4.15),
		Vector3(-4.9, 2.52, 4.1),
		Vector3(-0.5, 2.57, 3.6),
		Vector3(1.9, 2.54, 1.6),
		Vector3(3.05, 2.65, -2.5),
		Vector3(3.55, 2.95, -6.5),
		Vector3(4.85, 3.25, -8.35),
		Vector3(5.18, 3.25, -16.5),
		Vector3(5.0, 3.02, -23.8),
	], 0.70)

	var report := {
		"stage": "TE-G24-COAST-LIFE",
		"role": "independentQA",
		"budgetSemantics": "hide_and_audio_stop_suspend (G24Seabirds keeps 5 nodes mounted; birds_root.visible toggles false >106m and true <92m; audio stops >58m/106m; true chunk unload happens in CoastWorldStream)",
		"outboundWaypointCount": outbound.size(),
		"trips": [],
		"underwaterAudio": {},
	}

	var baseline := _sample_resources("baseline_near_coast", cl, stream, pilot)
	report["baseline"] = baseline
	print("QA_LIFE baseline dist=", baseline.distanceFromCoastM, " nodes=", baseline.nodeCount, " tiles=", baseline.activeStreamTiles, " vramMiB=", baseline.vramMiB)

	var all_trips_ok := true
	for trip_idx in [1, 2]:
		var trip_data := {"trip": trip_idx, "samples": [], "crossed106Suspend": false, "crossed92Resume": false}
		var saw_suspend := false
		for pt: Vector3 in outbound:
			await _walk_pts(pilot, cam, [pt], 1.2)
			var d: float = cl.get_status().get("distanceFromCoastM", 0.0)
			if not saw_suspend and d > 106.0:
				await _pause(2.2) # allow swell fade-out & stop
				var s := _sample_resources("trip%d_suspended_gt106m" % trip_idx, cl, stream, pilot)
				trip_data.samples.append(s)
				saw_suspend = not s.budgetActive and s.seabirdsVisible == 0 and not s.swellAudioPlaying
				trip_data["crossed106Suspend"] = saw_suspend
				print("QA_LIFE trip=", trip_idx, " suspended=", saw_suspend, " dist=", s.distanceFromCoastM, " birdsVis=", s.seabirdsVisible, " swell=", s.swellAudioPlaying)
		var saw_resume := false
		for pt: Vector3 in inbound:
			await _walk_pts(pilot, cam, [pt], 1.2)
			var d: float = cl.get_status().get("distanceFromCoastM", 0.0)
			if not saw_resume and d < 92.0:
				await _pause(0.8)
				var s := _sample_resources("trip%d_resumed_lt92m" % trip_idx, cl, stream, pilot)
				trip_data.samples.append(s)
				saw_resume = s.budgetActive and s.seabirdsVisible == 5
				trip_data["crossed92Resume"] = saw_resume
				print("QA_LIFE trip=", trip_idx, " resumed=", saw_resume, " dist=", s.distanceFromCoastM, " birdsVis=", s.seabirdsVisible)
		await _pause(1.0)
		var ret := _sample_resources("trip%d_returned_coast" % trip_idx, cl, stream, pilot)
		trip_data["returned"] = ret
		trip_data["ok"] = saw_suspend and saw_resume and ret.seabirdsMounted == 5 and ret.seabirdsVisible == 5 and ret.swellAudioPlaying
		all_trips_ok = all_trips_ok and trip_data["ok"]
		report.trips.append(trip_data)
		print("QA_LIFE trip=", trip_idx, " done ok=", trip_data["ok"], " dist=", ret.distanceFromCoastM, " nodes=", ret.nodeCount, " tiles=", ret.activeStreamTiles, " vramMiB=", ret.vramMiB)

	# --- Full underwater audio test off the east wharf (walk down ramp into water x=20, z=-23.8) ---
	await _walk_pts(pilot, cam, [
		Vector3(5.0, 3.02, -23.8),
		Vector3(6.54, 3.026, -23.8),
		Vector3(13.9, 0.226, -23.8),
		Vector3(15.75, 0.226, -23.8),
		Vector3(19.5, -0.4, -20.5),
	], 1.2)
	_key(KEY_CTRL, true)
	var t0 := Time.get_ticks_msec()
	var peak_wm := 0.0
	while Time.get_ticks_msec() - t0 < 5000:
		await physics_frame
		peak_wm = maxf(peak_wm, float(cl._last_water_mix))
		if peak_wm >= 0.96 and Time.get_ticks_msec() - t0 > 2400:
			break
	await _pause(2.5) # allow swell fade-out to <= -72dB and stop
	var uw := {
		"peakWaterMix": snappedf(peak_wm, 0.01),
		"waterMix": snappedf(float(cl._last_water_mix), 0.01),
		"outdoorLowpassHz": ae.last_state.get("outdoorLowpassHz", 0.0),
		"outdoorBusDb": ae.last_state.get("outdoorBusDb", 0.0),
		"g24GullAudioPlaying": cl.get_status().get("gullAudioPlaying", true),
		"g24SwellPlaying": cl.get_status().get("swellAudioPlaying", true),
		"g24SwellDb": cl.get_status().get("swellVolumeDb", 0.0),
		"legacyOceanSurfDb": snappedf(ae.ocean_player.volume_db, 0.1) if ae.ocean_player != null else null,
	}
	uw["ok"] = peak_wm >= 0.90 and not uw.g24GullAudioPlaying and not uw.g24SwellPlaying and uw.outdoorLowpassHz <= 520.0
	report["underwaterAudio"] = uw
	_key(KEY_CTRL, false)
	print("QA_LIFE underwater ok=", uw.ok, " wm=", peak_wm, " lp=", uw.outdoorLowpassHz, " swell=", uw.g24SwellPlaying, " db=", uw.g24SwellDb)

	var t1_ret: Dictionary = report.trips[0].returned
	var t2_ret: Dictionary = report.trips[1].returned
	var no_dup_birds: bool = (t1_ret.seabirdsMounted == 5 and t2_ret.seabirdsMounted == 5 and t1_ret.birdsRootChildren == 5 and t2_ret.birdsRootChildren == 5)
	report["trip1ToTrip2Delta"] = {
		"nodeCountDelta": t2_ret.nodeCount - t1_ret.nodeCount,
		"objectCountDelta": t2_ret.objectCount - t1_ret.objectCount,
		"resourceCountDelta": t2_ret.resourceCount - t1_ret.resourceCount,
		"vramMiBDelta": snappedf(t2_ret.vramMiB - t1_ret.vramMiB, 0.01),
		"activeTilesDelta": t2_ret.activeStreamTiles - t1_ret.activeStreamTiles,
		"noDuplicateBirds": no_dup_birds,
	}
	report["ok"] = all_trips_ok and no_dup_birds and uw.ok

	var f := FileAccess.open(out_dir.path_join("qa-lifecycle-underwater.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()

	wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_QA_LIFE_DONE ok=", report["ok"])
	quit(0 if report["ok"] else 1)


func _sample_resources(label: String, cl, stream, pilot) -> Dictionary:
	var st: Dictionary = cl.get_status()
	var tiles_cnt := 0
	if stream != null and "active" in stream:
		tiles_cnt = stream.active.size()
	return {
		"label": label,
		"playerXZ": [snappedf(pilot.global_position.x, 0.1), snappedf(pilot.global_position.z, 0.1)],
		"distanceFromCoastM": st.get("distanceFromCoastM", 0.0),
		"budgetActive": st.get("budgetActive", false),
		"birdsRootVisible": cl.birds_root.visible if cl.birds_root != null else false,
		"birdsRootChildren": cl.birds_root.get_child_count() if cl.birds_root != null else 0,
		"seabirdsMounted": st.get("seabirdsMounted", 0),
		"seabirdsVisible": st.get("seabirdsVisible", 0),
		"gullAudioPlaying": st.get("gullAudioPlaying", false),
		"swellAudioPlaying": st.get("swellAudioPlaying", false),
		"swellVolumeDb": st.get("swellVolumeDb", -80.0),
		"nodeCount": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objectCount": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resourceCount": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"vramMiB": snappedf(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.01),
		"activeStreamTiles": tiles_cnt,
	}


func _walk_pts(pilot, cam: Camera3D, pts: Array, tol: float) -> bool:
	var all_ok := true
	for pt: Vector3 in pts:
		await _aim_player_toward(pilot, cam, Vector3(pt.x, maxf(cam.global_position.y, pt.y + 1.5), pt.z), 12)
		var t_leg := Time.get_ticks_msec()
		var ok := false
		_key(KEY_SHIFT, true)
		_key(KEY_W, true)
		while Time.get_ticks_msec() - t_leg < 8000:
			var p: Vector3 = pilot.global_position
			if Vector2(pt.x - p.x, pt.z - p.z).length() <= tol:
				ok = true
				break
			await _aim_player_toward(pilot, cam, Vector3(pt.x, maxf(cam.global_position.y, pt.y + 1.5), pt.z), 2)
			await physics_frame
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
		await physics_frame
		if not ok:
			all_ok = false
	return all_ok


func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame


func _pause(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	var ms := int(seconds * 1000.0)
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
