extends SceneTree
## TE-G24-COAST-LIFE Independent QA: Fallback isolation check for every candidate & default entry
## (G23-R01, G23-v3, G22, G21, G18). Verifies zero G24 seabirds, zero G24 audio players,
## g24_surf_enabled is false/null, and G23-R01 cleanly loads a G24 native save.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var mode := "r01"
	var mi := args.find("--fallback-mode")
	if mi >= 0 and mi + 1 < args.size():
		mode = args[mi + 1]

	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var wl = app.worlds
	app._dismiss_intro("skipped")
	await process_frame
	await process_frame

	var surf_param = wl.cottage_ocean_material.get_shader_parameter("g24_surf_enabled") if wl.cottage_ocean_material != null else null
	var has_g24_birds := app.find_child("G24Seabirds", true, false) != null
	var has_g24_gull_audio := app.find_child("SeabirdCalls3D", true, false) != null
	var has_g24_swell_audio := app.find_child("CoastNearshoreSwell3D", true, false) != null
	var has_g24_rocks := app.find_child("G24ShoreAccents", true, false) != null

	var loaded_save = null
	if mode == "r01":
		var res: Dictionary = app.load_session_state()
		loaded_save = res.get("loaded", false)

	var ok: bool = (
		not wl.g24_coast_life_enabled
		and wl.coast_life == null
		and (surf_param == false or surf_param == null)
		and not has_g24_birds
		and not has_g24_gull_audio
		and not has_g24_swell_audio
		and not has_g24_rocks
		and (mode != "r01" or loaded_save == true)
	)
	var info := {
		"mode": mode,
		"g24Enabled": wl.g24_coast_life_enabled,
		"r01Enabled": wl.g23_r01_enabled,
		"g23Town": wl.g23_town_enabled,
		"g22Boating": wl.g22_boating_enabled,
		"g20Coast": wl.g20_coast_enabled,
		"coastLifeNull": wl.coast_life == null,
		"surfShaderParam": surf_param,
		"hasG24Birds": has_g24_birds,
		"hasG24GullAudio": has_g24_gull_audio,
		"hasG24SwellAudio": has_g24_swell_audio,
		"hasG24Rocks": has_g24_rocks,
		"loadedG24Save": loaded_save,
		"ok": ok,
	}
	await app.audio_env.stop_for_exit()
	print("G24_FALLBACK_CHECK ", JSON.stringify(info))
	quit(0 if ok else 1)
