extends SceneTree
## TE-G26-REEF-HABITAT-PRODUCTION headless fallback, save non-pollution, and off-area budget contract.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "g26-save"
	var mi := args.find("--g26-contract")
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
		"g26Enabled": wl.g26_reef_habitat_enabled,
		"g25Enabled": wl.g25_sea_life_enabled,
		"g24Enabled": wl.g24_coast_life_enabled,
	}

	if mode == "g26-save":
		var rh = wl.reef_habitat
		rh.update(0.2, Vector3(38.0, -1.8, 10.0), Vector3(38.0, -1.6, 10.0), false, 1.0)
		var uw_st: Dictionary = rh.get_status()
		for _i in 8:
			rh.update(0.05, Vector3(-5.0, 2.7, -2.0), Vector3(-5.0, 4.1, -2.0), true, 0.0)
		var dry_st: Dictionary = rh.get_status()
		for _i in 8:
			rh.update(0.05, Vector3(-30.0, 8.2, -195.0), Vector3(-30.0, 9.8, -195.0), false, 0.0)
		var far_st: Dictionary = rh.get_status()
		rh.update(0.2, Vector3(38.0, -1.8, 10.0), Vector3(38.0, -1.6, 10.0), false, 1.0)
		var ret_st: Dictionary = rh.get_status()

		var saved: Dictionary = app.save_session_state(app.session_path)
		var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var no_g26_keys := (
			not payload.has("reefHabitat")
			and not payload.has("reef_habitat")
			and not payload.has("g26")
			and not payload.has("corals")
			and not payload.has("tropicalFish")
		)
		info["uwActive"] = bool(uw_st.get("budgetActive", false)) and bool(uw_st.get("visibleInTree", false))
		info["terraceRocks"] = uw_st.get("terraceRocks", 0)
		info["coralsMounted"] = uw_st.get("corals", {}).get("mounted", 0)
		info["coralsGrounded"] = uw_st.get("corals", {}).get("rayGrounded", 0)
		info["seagrassBorders"] = uw_st.get("seagrassBorders", 0)
		info["dropoffKelp"] = uw_st.get("dropoffKelp", 0)
		info["sandStars"] = uw_st.get("sandStars", 0)
		info["urchinsMounted"] = uw_st.get("pencilUrchins", {}).get("mounted", 0)
		info["urchinsGrounded"] = uw_st.get("pencilUrchins", {}).get("rayGrounded", 0)
		info["fishTotal"] = uw_st.get("fish", {}).get("total", 0)
		info["drySuspended"] = not bool(dry_st.get("budgetActive", true)) and not bool(dry_st.get("visibleInTree", true))
		info["farSuspended"] = not bool(far_st.get("budgetActive", true)) and not bool(far_st.get("visibleInTree", true))
		info["returnRestored"] = bool(ret_st.get("budgetActive", false)) and bool(ret_st.get("visibleInTree", false))
		info["saved"] = saved.get("saved", false)
		info["townLayout"] = payload.get("townLayout", "")
		info["noG26SavePollution"] = no_g26_keys
		ok = (
			wl.g26_reef_habitat_enabled
			and bool(info["uwActive"])
			and int(info["terraceRocks"]) == 12
			and int(info["coralsMounted"]) == 22
			and int(info["coralsGrounded"]) == 22
			and int(info["seagrassBorders"]) == 14
			and int(info["dropoffKelp"]) == 9
			and int(info["sandStars"]) == 4
			and int(info["urchinsMounted"]) == 8
			and int(info["urchinsGrounded"]) == 8
			and int(info["fishTotal"]) == 39
			and bool(info["drySuspended"])
			and bool(info["farSuspended"])
			and bool(info["returnRestored"])
			and bool(info["saved"])
			and str(info["townLayout"]) == "g23-r01-v1"
			and no_g26_keys
		)
	elif mode == "g25-fallback":
		var loaded: Dictionary = app.load_session_state()
		var polish = wl.sea_life._anemone_mat.get_shader_parameter("organic_polish") if (wl.sea_life != null and wl.sea_life._anemone_mat != null) else null
		info["reefHabitatNull"] = wl.reef_habitat == null
		info["seaLifePresent"] = wl.sea_life != null
		info["anemoneOrganicPolish"] = polish
		info["loadedG26SaveCleanly"] = loaded.get("loaded", false)
		ok = (not wl.g26_reef_habitat_enabled) and wl.g25_sea_life_enabled and wl.reef_habitat == null and wl.sea_life != null and (polish == null or float(polish) == 0.0) and bool(loaded.get("loaded", false))
	elif mode == "g18-default":
		info["reefHabitatNull"] = wl.reef_habitat == null
		info["seaLifeNull"] = wl.sea_life == null
		info["g20Coast"] = wl.g20_coast_enabled
		ok = (not wl.g26_reef_habitat_enabled) and (not wl.g25_sea_life_enabled) and (not wl.g20_coast_enabled) and wl.reef_habitat == null and wl.sea_life == null

	if wl.reef_habitat != null:
		wl.reef_habitat.stop_for_exit()
	if wl.sea_life != null:
		wl.sea_life.stop_for_exit()
	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G26_CONTRACT ", JSON.stringify({"ok": ok, "info": info}))
	quit(0 if ok else 1)
