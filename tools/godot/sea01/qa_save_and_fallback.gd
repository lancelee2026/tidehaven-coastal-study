extends SceneTree

## SEA-01-D · Real Cross-Process F5/F9 Save Recovery & Representative Fallback Boundaries.
## Modes (--sea01-mode=<mode>):
##   f9-reload-g28 : Fresh OS process native F9 reload of the real SEA-01-A voyage F5 save under full G28 stack.
##   g24-compat    : Fresh OS process loading an isolated copy under G24 (G25-G28 disabled).
##   g18-isolation : Fresh OS process under default G18 (no candidate flags); checks G18 isolation & incompatible save rejection.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _tap_key(kc: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	Input.parse_input_event(ev)
	await process_frame
	await physics_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	for _i in 10:
		await process_frame

func _run() -> void:
	var mode := _arg_val("--sea01-mode=", "f9-reload-g28")
	var main_scn: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 20:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")

	var w = main_scn.worlds
	var out := {"mode": mode, "ok": false}

	if mode == "f5-save-g28":
		# Real native harvest/discovery/wreck-clue session followed by native KEY_F5 save!
		var wi = w.wreck_interior
		var stream = w.reef_water.g20_stream
		# 1. Discover wreck & observe non-persistent G28 clue at wreck aft hold
		var p: CharacterBody3D = main_scn.player
		p.water_mode = p.WaterMode.SUBMERGED
		p.global_position = wi.hold_to_world(wi.CLUE_LOCAL) + Vector3(0.4, -0.45, 0.0)
		for _i in 35:
			stream.follow(p.global_position)
			await physics_frame
			await process_frame
			if stream.ready_at_world(p.global_position):
				break
		for _i in 16:
			await process_frame
		# 2. Record real renewable conch & scallop catches via public InventorySystem contract
		main_scn.inventory.collect_renewable("reef_canyon_conch_01", "reef_conch", 55.0)
		main_scn.inventory.collect_renewable("reef_coast_s2_0_wreck_scallop", "reef_scallop", 55.0)
		# Return player to dry cottage dock before native F5 save
		p.water_mode = p.WaterMode.LAND
		p.global_position = Vector3(15.75, 1.05, -23.8)
		for _i in 8:
			await process_frame
		await _tap_key(KEY_F5)
		var saved_ok := FileAccess.file_exists(main_scn.session_path)
		out.merge({
			"saved": saved_ok,
			"conch": int(main_scn.inventory.get_count("reef_conch")),
			"scallop": int(main_scn.inventory.get_count("reef_scallop")),
			"discoveryRecorded": main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes"),
			"clueObservedBeforeSave": bool(wi.clue_observed),
			"ok": saved_ok and int(main_scn.inventory.get_count("reef_conch")) == 1 and int(main_scn.inventory.get_count("reef_scallop")) == 1 and main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes") and bool(wi.clue_observed),
		}, true)

	elif mode == "f9-reload-g28":
		var raw_before := FileAccess.get_file_as_string(main_scn.session_path)
		await _tap_key(KEY_F9)
		var boat = w.town.boat if w.town != null else null
		var wi = w.wreck_interior
		var conch := int(main_scn.inventory.get_count("reef_conch"))
		var scallop := int(main_scn.inventory.get_count("reef_scallop"))
		var disc_ok: bool = main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes")
		var boat_id: String = str(boat.ID) if boat != null else ""
		var boat_xz := [snappedf(boat.anchor.x, 0.01), snappedf(boat.anchor.z, 0.01)] if boat != null else []
		var boat_cargo: Dictionary = boat.cargo.duplicate() if boat != null else {}
		var clue_non_persistent: bool = (wi != null) and (not wi.clue_observed)
		var no_candidate_pollution: bool = (
			not raw_before.contains("g25") and not raw_before.contains("g26")
			and not raw_before.contains("g27") and not raw_before.contains("g28")
			and not raw_before.contains("wreck_interior") and not raw_before.contains("fog")
			and not raw_before.contains("雾季前")
		)
		out.merge({
			"conch": conch, "scallop": scallop, "discoveryPreserved": disc_ok,
			"boatId": boat_id, "boatAnchorXZ": boat_xz, "boatCargo": boat_cargo,
			"g28ClueNonPersistentByDesign": clue_non_persistent,
			"noG25ToG28SavePollution": no_candidate_pollution,
			"ok": (conch == 1 and scallop == 1 and disc_ok and boat_id == "east_wharf_dinghy" and clue_non_persistent and no_candidate_pollution),
		}, true)

	elif mode == "g24-compat":
		var lr: Dictionary = main_scn.load_session_state()
		var conch := int(main_scn.inventory.get_count("reef_conch"))
		var scallop := int(main_scn.inventory.get_count("reef_scallop"))
		var disc_ok: bool = main_scn.residents.story.facts.has("arrive:coast_wreck_point_reyes")
		var all_g25_g28_off: bool = (
			not w.g25_sea_life_enabled and not w.g26_reef_habitat_enabled
			and not w.g27_dive_experience_enabled and not w.g28_wreck_interior_enabled
			and w.sea_life == null and w.reef_habitat == null
			and w.dive_experience == null and w.wreck_interior == null
		)
		out.merge({
			"g24Enabled": bool(w.g24_coast_life_enabled),
			"allG25ToG28Off": all_g25_g28_off,
			"loaded": bool(lr.get("loaded", false)),
			"loadMessage": str(lr.get("message", "")),
			"conch": conch, "scallop": scallop, "discoveryPreserved": disc_ok,
			"ok": bool(w.g24_coast_life_enabled) and all_g25_g28_off and bool(lr.get("loaded", false)) and conch == 1 and scallop == 1 and disc_ok,
		}, true)

	elif mode == "g18-isolation":
		var all_candidates_off: bool = (
			not w.g20_coast_enabled and not w.g22_boating_enabled and not w.g23_town_enabled
			and not w.g23_r01_enabled and not w.g24_coast_life_enabled
			and not w.g25_sea_life_enabled and not w.g26_reef_habitat_enabled
			and not w.g27_dive_experience_enabled and not w.g28_wreck_interior_enabled
			and w.coast_life == null and w.sea_life == null and w.reef_habitat == null
			and w.dive_experience == null and w.wreck_interior == null
		)
		var lr: Dictionary = main_scn.load_session_state()
		out.merge({
			"allCandidatesOff": all_candidates_off,
			"incompatibleSaveLoaded": bool(lr.get("loaded", false)),
			"incompatibleSaveMessage": str(lr.get("message", "")),
			"rejectedIncompatibleLayout": not bool(lr.get("loaded", false)),
			"ok": all_candidates_off and (not bool(lr.get("loaded", false))),
		}, true)

	print("SEA01_SAVE_FALLBACK_JSON=" + JSON.stringify(out))
	if w.wreck_interior != null: w.wreck_interior.stop_for_exit()
	if w.dive_experience != null: w.dive_experience.stop_for_exit()
	if w.reef_habitat != null: w.reef_habitat.stop_for_exit()
	if w.sea_life != null: w.sea_life.stop_for_exit()
	if w.coast_life != null: w.coast_life.stop_for_exit()
	quit(0 if out["ok"] else 1)
