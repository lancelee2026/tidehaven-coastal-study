extends SceneTree
## TE-G27-DIVE-EXPERIENCE-PRODUCTION headless fallback, save non-pollution, and lifecycle contract.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "g27-save"
	var mi := args.find("--g27-contract")
	if mi >= 0 and mi + 1 < args.size():
		mode = args[mi + 1]

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var wl = app.worlds
	app._dismiss_intro("skipped")
	for _i in 6:
		await physics_frame
		await process_frame

	var ok := false
	var info := {
		"mode": mode,
		"g27Enabled": wl.g27_dive_experience_enabled,
		"g26Enabled": wl.g26_reef_habitat_enabled,
	}

	if mode == "g27-save":
		var de = wl.dive_experience
		var cam: Camera3D = app.player.camera
		# 1. Dry indoor startup: zero bubbles, mask hidden
		var dry_st: Dictionary = de.get_status()
		# 2. Simulate underwater scuba breath event & verify pooled emission + surface cleanup
		cam.global_position = Vector3(38.0, -1.8, 10.0)
		app.audio_env.set_scuba_mode(true)
		de.update(0.05, cam, false, 1.0)
		app.audio_env.scuba_breath_started.emit(1, 3.8, 1.0)
		for _i in 35:
			de.update(0.05, cam, false, 1.0)
		var uw_st: Dictionary = de.get_status()
		# 3. Mask toggle off & on
		var m_off: bool = de.toggle_mask_rim()
		var m_on: bool = de.toggle_mask_rim()
		# 4. Surface cleanup
		cam.global_position = Vector3(3.0, 1.6, 10.0)
		de.update(0.05, cam, false, 0.0)
		var surf_st: Dictionary = de.get_status()

		app.audio_env.set_scuba_mode(false)
		var saved: Dictionary = app.save_session_state(app.session_path)
		var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var no_g27_keys := (
			not payload.has("diveExperience")
			and not payload.has("dive_experience")
			and not payload.has("g27")
			and not payload.has("maskRimEnabled")
			and not payload.has("scubaBubbles")
		)
		info["dryZeroBubbles"] = int(dry_st.get("activeBubbles", -1)) == 0 and not bool(dry_st.get("maskVisible", true))
		info["uwBreathsSynced"] = uw_st.get("breathsSynced", 0)
		info["uwBubblesSpawned"] = uw_st.get("totalBubblesSpawned", 0)
		info["uwActiveBubbles"] = uw_st.get("activeBubbles", 0)
		info["uwMaskVisible"] = uw_st.get("maskVisible", false)
		info["poolCapacity"] = uw_st.get("poolCapacity", 0)
		info["maskToggleWorked"] = (not m_off) and m_on
		info["surfacedCleared"] = int(surf_st.get("activeBubbles", -1)) == 0 and not bool(surf_st.get("bubblesVisible", true))
		info["saved"] = saved.get("saved", false)
		info["townLayout"] = payload.get("townLayout", "")
		info["noG27SavePollution"] = no_g27_keys
		ok = (
			wl.g27_dive_experience_enabled
			and bool(info["dryZeroBubbles"])
			and int(info["uwBreathsSynced"]) >= 1
			and int(info["uwBubblesSpawned"]) >= 50
			and int(info["uwActiveBubbles"]) > 0
			and int(info["uwActiveBubbles"]) <= int(info["poolCapacity"])
			and bool(info["uwMaskVisible"])
			and bool(info["maskToggleWorked"])
			and bool(info["surfacedCleared"])
			and bool(info["saved"])
			and str(info["townLayout"]) == "g23-r01-v1"
			and no_g27_keys
		)
	elif mode == "g26-fallback":
		var loaded: Dictionary = app.load_session_state()
		var legacy_on: bool = app.audio_env.toggle_scuba_mode()
		var legacy_off: bool = app.audio_env.toggle_scuba_mode()
		info["diveExperienceNull"] = wl.dive_experience == null
		info["reefHabitatPresent"] = wl.reef_habitat != null
		info["legacyScubaAudioToggleWorks"] = legacy_on and (not legacy_off)
		info["loadedG27SaveCleanly"] = loaded.get("loaded", false)
		ok = (not wl.g27_dive_experience_enabled) and wl.g26_reef_habitat_enabled and wl.dive_experience == null and wl.reef_habitat != null and bool(info["legacyScubaAudioToggleWorks"]) and bool(info["loadedG27SaveCleanly"])
	elif mode == "g18-default":
		info["diveExperienceNull"] = wl.dive_experience == null
		info["g20Coast"] = wl.g20_coast_enabled
		ok = (not wl.g27_dive_experience_enabled) and (not wl.g26_reef_habitat_enabled) and (not wl.g20_coast_enabled) and wl.dive_experience == null

	if wl.dive_experience != null:
		wl.dive_experience.stop_for_exit()
	if wl.reef_habitat != null:
		wl.reef_habitat.stop_for_exit()
	if wl.sea_life != null:
		wl.sea_life.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G27_CONTRACT ", JSON.stringify({"ok": ok, "info": info}))
	quit(0 if ok else 1)
