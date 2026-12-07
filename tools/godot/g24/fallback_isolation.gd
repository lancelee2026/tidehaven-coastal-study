extends SceneTree
## TE-G24-COAST-LIFE headless fallback, save non-pollution, and off-coast distance budget contract.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "g24-save"
	var mi := args.find("--g24-contract")
	if mi >= 0 and mi + 1 < args.size():
		mode = args[mi + 1]

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var wl = app.worlds
	app._dismiss_intro("skipped")
	await process_frame
	await process_frame

	var ok := false
	var info := {"mode": mode, "g24Enabled": wl.g24_coast_life_enabled, "r01Enabled": wl.g23_r01_enabled}

	if mode == "g24-save":
		var cl = wl.coast_life
		# 1. Verify active near coast, then verify off-coast distance budget in Saltwind Town (~225m inland)
		cl.update(0.2, Vector3(2.0, 0.5, 10.0), Vector3(2.0, 2.1, 10.0), "day", false, 0.0)
		var near_st: Dictionary = cl.get_status()
		for _i in 80:
			cl.update(0.05, Vector3(-30.0, 8.2, -195.0), Vector3(-30.0, 9.8, -195.0), "day", false, 0.0)
		var far_st: Dictionary = cl.get_status()
		# Restore near coast before save
		cl.update(0.2, Vector3(2.0, 0.5, 10.0), Vector3(2.0, 2.1, 10.0), "day", false, 0.0)
		var saved: Dictionary = app.save_session_state(app.session_path)
		var payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(app.session_path))
		var no_g24_keys := not payload.has("coastLife") and not payload.has("seabirds") and not payload.has("g24")
		info["nearBudgetActive"] = near_st.get("budgetActive")
		info["nearBirdsVisible"] = near_st.get("seabirdsVisible")
		info["farBudgetActive"] = far_st.get("budgetActive")
		info["farBirdsVisible"] = far_st.get("seabirdsVisible")
		info["farSwellPlaying"] = far_st.get("swellAudioPlaying")
		info["saved"] = saved.get("saved", false)
		info["townLayout"] = payload.get("townLayout", "")
		info["noG24SavePollution"] = no_g24_keys
		ok = (
			wl.g24_coast_life_enabled
			and near_st.get("budgetActive", false)
			and near_st.get("seabirdsVisible", 0) == 5
			and not far_st.get("budgetActive", true)
			and far_st.get("seabirdsVisible", -1) == 0
			and not far_st.get("swellAudioPlaying", true)
			and saved.get("saved", false)
			and payload.get("townLayout", "") == "g23-r01-v1"
			and no_g24_keys
		)
	elif mode == "r01-fallback":
		var loaded: Dictionary = app.load_session_state()
		var surf_param = wl.cottage_ocean_material.get_shader_parameter("g24_surf_enabled") if wl.cottage_ocean_material != null else null
		info["coastLifeNull"] = wl.coast_life == null
		info["surfShaderParam"] = surf_param
		info["loadedG24SaveCleanly"] = loaded.get("loaded", false)
		ok = (not wl.g24_coast_life_enabled) and wl.g23_r01_enabled and wl.coast_life == null and (surf_param == false or surf_param == null) and loaded.get("loaded", false)
	elif mode == "g18-default":
		var surf_param = wl.cottage_ocean_material.get_shader_parameter("g24_surf_enabled") if wl.cottage_ocean_material != null else null
		info["coastLifeNull"] = wl.coast_life == null
		info["g20Coast"] = wl.g20_coast_enabled
		info["surfShaderParam"] = surf_param
		ok = (not wl.g24_coast_life_enabled) and (not wl.g20_coast_enabled) and wl.coast_life == null and (surf_param == false or surf_param == null)

	if wl.coast_life != null:
		wl.coast_life.stop_for_exit()
	await app.audio_env.stop_for_exit()
	print("G24_CONTRACT ", JSON.stringify({"ok": ok, "info": info}))
	quit(0 if ok else 1)
