extends SceneTree
## TE-G25-SEA-LIFE-PRODUCTION headless fallback, save non-pollution, and off-area budget contract.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "g25-save"
	var mi := args.find("--g25-contract")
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
		"g25Enabled": wl.g25_sea_life_enabled,
		"g24Enabled": wl.g24_coast_life_enabled,
		"r01Enabled": wl.g23_r01_enabled,
	}

	if mode == "g25-save":
		var sl = wl.sea_life
		# 1. Active underwater in shallow reef
		sl.update(0.2, Vector3(36.0, -1.8, 10.0), Vector3(36.0, -1.6, 10.0), false, 1.0)
		var uw_st: Dictionary = sl.get_status()

		# 2. Dry indoors inside cottage -> above-water hide budget suspends G25
		for _i in 10:
			sl.update(0.05, Vector3(-5.0, 2.7, -2.0), Vector3(-5.0, 4.1, -2.0), true, 0.0)
		var dry_st: Dictionary = sl.get_status()

		# 3. Far inland in Saltwind Town (~225m away) -> distance budget suspends G25
		for _i in 10:
			sl.update(0.05, Vector3(-30.0, 8.2, -195.0), Vector3(-30.0, 9.8, -195.0), false, 0.0)
		var far_st: Dictionary = sl.get_status()

		# 4. Return underwater -> restores cleanly without duplicate nodes
		sl.update(0.2, Vector3(36.0, -1.8, 10.0), Vector3(36.0, -1.6, 10.0), false, 1.0)
		var ret_st: Dictionary = sl.get_status()

		var saved: Dictionary = app.save_session_state(app.session_path)
		var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var no_g25_keys := (
			not payload.has("seaLife")
			and not payload.has("sea_life")
			and not payload.has("g25")
			and not payload.has("turtles")
			and not payload.has("octopuses")
			and not payload.has("anemones")
			and not payload.has("gardenEels")
		)
		info["uwBudgetActive"] = uw_st.get("budgetActive")
		info["uwVisible"] = uw_st.get("visibleInTree")
		info["turtlesMounted"] = uw_st.get("turtles", {}).get("mounted", 0)
		info["octopusesMounted"] = uw_st.get("octopuses", {}).get("mounted", 0)
		info["anemonesMounted"] = uw_st.get("anemones", {}).get("mounted", 0)
		info["anemonesRayGrounded"] = uw_st.get("anemones", {}).get("rayGrounded", 0)
		info["eelsMounted"] = uw_st.get("gardenEels", {}).get("mounted", 0)
		info["drySuspended"] = not bool(dry_st.get("budgetActive", true)) and not bool(dry_st.get("visibleInTree", true))
		info["farSuspended"] = not bool(far_st.get("budgetActive", true)) and not bool(far_st.get("visibleInTree", true))
		info["returnRestored"] = bool(ret_st.get("budgetActive", false)) and bool(ret_st.get("visibleInTree", false))
		info["noDuplicateCounts"] = (
			int(ret_st.get("turtles", {}).get("mounted", 0)) == int(uw_st.get("turtles", {}).get("mounted", 0))
			and int(ret_st.get("octopuses", {}).get("mounted", 0)) == int(uw_st.get("octopuses", {}).get("mounted", 0))
			and int(ret_st.get("anemones", {}).get("mounted", 0)) == int(uw_st.get("anemones", {}).get("mounted", 0))
			and int(ret_st.get("gardenEels", {}).get("mounted", 0)) == int(uw_st.get("gardenEels", {}).get("mounted", 0))
		)
		info["saved"] = saved.get("saved", false)
		info["townLayout"] = payload.get("townLayout", "")
		info["noG25SavePollution"] = no_g25_keys
		ok = (
			wl.g25_sea_life_enabled
			and bool(info["uwBudgetActive"])
			and bool(info["uwVisible"])
			and int(info["turtlesMounted"]) == 2
			and int(info["octopusesMounted"]) == 2
			and int(info["anemonesMounted"]) == 14
			and int(info["anemonesRayGrounded"]) == 14
			and int(info["eelsMounted"]) == 28
			and bool(info["drySuspended"])
			and bool(info["farSuspended"])
			and bool(info["returnRestored"])
			and bool(info["noDuplicateCounts"])
			and bool(info["saved"])
			and str(info["townLayout"]) == "g23-r01-v1"
			and no_g25_keys
		)
	elif mode == "g24-fallback":
		var loaded: Dictionary = app.load_session_state()
		info["seaLifeNull"] = wl.sea_life == null
		info["coastLifePresent"] = wl.coast_life != null
		info["loadedG25SaveCleanly"] = loaded.get("loaded", false)
		ok = (not wl.g25_sea_life_enabled) and wl.g24_coast_life_enabled and wl.sea_life == null and wl.coast_life != null and bool(loaded.get("loaded", false))
	elif mode == "g18-default":
		info["seaLifeNull"] = wl.sea_life == null
		info["coastLifeNull"] = wl.coast_life == null
		info["g20Coast"] = wl.g20_coast_enabled
		ok = (not wl.g25_sea_life_enabled) and (not wl.g24_coast_life_enabled) and (not wl.g20_coast_enabled) and wl.sea_life == null and wl.coast_life == null

	if wl.sea_life != null:
		wl.sea_life.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G25_CONTRACT ", JSON.stringify({"ok": ok, "info": info}))
	quit(0 if ok else 1)
