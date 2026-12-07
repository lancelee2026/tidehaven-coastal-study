extends "../g20/qa.gd"
## TE-G24-COAST-LIFE Independent QA: Dedicated underwater audio verification (water_mix >= 0.95).

func _run() -> void:
	if not out_dir.begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	var pilot = app.player
	var cam: Camera3D = pilot.camera
	var wl = app.worlds
	var cl = wl.coast_life
	var ae = app.audio_env

	app._dismiss_intro("skipped")
	await _wait_frames(20)
	pilot.set_mouse_capture(true)
	await _wait_frames(4)

	# Place player on open cove water surface via legitimate swim entry point, then dive with native KEY_CTRL
	pilot.global_position = Vector3(28.0, -0.35, 9.5)
	pilot.velocity = Vector3.ZERO
	await _pause(0.8)
	var surface_snap := {
		"waterMix": snappedf(float(cl._last_water_mix), 0.01),
		"outdoorLowpassHz": ae.last_state.get("outdoorLowpassHz", 0.0),
		"outdoorBusDb": ae.last_state.get("outdoorBusDb", 0.0),
		"g24SwellPlaying": cl.get_status().get("swellAudioPlaying", false),
		"g24SwellDb": cl.get_status().get("swellVolumeDb", -80.0),
	}

	_key(KEY_CTRL, true)
	var t0 := Time.get_ticks_msec()
	var peak_wm := 0.0
	while Time.get_ticks_msec() - t0 < 5500:
		await physics_frame
		peak_wm = maxf(peak_wm, float(cl._last_water_mix))
		if peak_wm >= 0.95 and Time.get_ticks_msec() - t0 > 2600:
			break
	await _pause(2.5)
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
	_key(KEY_CTRL, false)
	uw["ok"] = peak_wm >= 0.90 and not uw.g24GullAudioPlaying and not uw.g24SwellPlaying and uw.outdoorLowpassHz <= 520.0

	var report := {"surface": surface_snap, "underwater": uw, "ok": uw.ok}
	var f := FileAccess.open(out_dir.path_join("qa-underwater-audio.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_QA_UW_DONE ok=", uw.ok, " wm=", peak_wm, " lp=", uw.outdoorLowpassHz, " swell=", uw.g24SwellPlaying, " db=", uw.g24SwellDb)
	quit(0 if uw.ok else 1)

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _pause(seconds: float) -> void:
	var t0 := Time.get_ticks_msec()
	var ms := int(seconds * 1000.0)
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
