extends SceneTree

## SEA-01-C · Finite Resource Lifecycle Short Depart-and-Return Check.
## Compares equivalent stabilized endpoints at cottage shore BEFORE and AFTER activating the full
## shallow-reef (G25+G26+G27) and Wreck Bay (G28) radii, explicitly distinguishing hidden/suspended
## modules vs released streamed chunks. Short sample does NOT prove absence of long-term leaks.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _snap(main_scn: Node3D, label: String) -> Dictionary:
	var w = main_scn.worlds
	var stream = w.reef_water.g20_stream
	var sl = w.sea_life
	var rh = w.reef_habitat
	var dg = w.dive_experience
	var wi = w.wreck_interior
	return {
		"label": label,
		"nodeCount": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"objectCount": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resourceCount": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"staticMemMb": snappedf(float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0), 0.02),
		"vramMb": snappedf(float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / (1024.0 * 1024.0), 0.02),
		"streamMountedTiles": stream.active.size(),
		"streamLoads": int(stream.loads),
		"streamReleases": int(stream.releases),
		"g25Suspended": (not sl.budget_active) or (not sl.visible) if sl != null else true,
		"g26Suspended": (not rh.budget_active) or (not rh.visible) if rh != null else true,
		"g27ActiveBubbles": int(dg.last_active_bubbles) if dg != null else 0,
		"g28ActiveVisuals": bool(wi.active_visuals) if wi != null else false,
		"g28LifecycleMode": "hide_suspend_far_distance",
		"g25g26LifecycleMode": "hide_suspend_far_distance_and_above_water",
		"streamTilesLifecycleMode": "dynamic_mount_and_free_release",
	}

func _settle_at(main_scn: Node3D, pos: Vector3, submerged: bool) -> void:
	var p: CharacterBody3D = main_scn.player
	var stream = main_scn.worlds.reef_water.g20_stream
	p.global_position = pos
	p.velocity = Vector3.ZERO
	p.water_mode = p.WaterMode.SUBMERGED if submerged else p.WaterMode.LAND
	p.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING if submerged else CharacterBody3D.MOTION_MODE_GROUNDED
	for _i in 180:
		stream.follow(pos)
		await physics_frame
		await process_frame
		if stream.ready_at_world(pos) and stream.pending.is_empty():
			break
	for _i in 20:
		await process_frame

func _run() -> void:
	var out_dir := _arg_val("--out-dir=", "/tmp/sea01_lc")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var main_scn: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 25:
		await process_frame
		await physics_frame
	if main_scn.life_ui != null and main_scn.life_ui.any_panel_open():
		main_scn._dismiss_intro("skipped")

	var home_pos := Vector3(-5.03, 2.68, -0.92)
	var reef_pos := Vector3(41.5, -3.5, 10.5)
	var wreck_pos := Vector3(67.75, -26.2, 60.06)

	await _settle_at(main_scn, home_pos, false)
	var s_base := _snap(main_scn, "home_baseline")

	await _settle_at(main_scn, reef_pos, true)
	var s_reef := _snap(main_scn, "shallow_reef_active")

	await _settle_at(main_scn, wreck_pos, true)
	var s_wreck := _snap(main_scn, "wreck_bay_active")

	# Brief offshore tile-ring shift so streamed tiles genuinely release before returning home
	await _settle_at(main_scn, Vector3(135.0, -18.0, 95.0), true)

	await _settle_at(main_scn, home_pos, false)
	var s_ret := _snap(main_scn, "home_returned")

	var node_delta: int = int(s_ret["nodeCount"]) - int(s_base["nodeCount"])
	var res_delta: int = int(s_ret["resourceCount"]) - int(s_base["resourceCount"])
	var mem_delta_mb: float = snappedf(float(s_ret["staticMemMb"]) - float(s_base["staticMemMb"]), 0.02)
	var vram_delta_mb: float = snappedf(float(s_ret["vramMb"]) - float(s_base["vramMb"]), 0.02)

	var ok: bool = (
		bool(s_base["g28ActiveVisuals"]) == false
		and bool(s_wreck["g28ActiveVisuals"]) == true
		and bool(s_ret["g28ActiveVisuals"]) == false
		and bool(s_ret["g25Suspended"]) == true
		and bool(s_ret["g26Suspended"]) == true
		and int(s_ret["g27ActiveBubbles"]) == 0
		and int(s_ret["streamReleases"]) > int(s_base["streamReleases"])
		and absi(node_delta) <= 40
		and absf(mem_delta_mb) <= 18.0
	)
	var report := {
		"stage": "SEA-01",
		"gate": "SEA-01-C (Finite Resource Lifecycle Short Depart-and-Return)",
		"caveat": "Short single depart-and-return sample across nearshore & wreck radii; distinguishes hide/suspend vs tile release; does NOT prove absence of long-term memory leaks.",
		"pass": ok,
		"endpoints": {
			"homeBaseline": s_base,
			"shallowReefActive": s_reef,
			"wreckBayActive": s_wreck,
			"homeReturned": s_ret,
		},
		"deltasHomeReturnVsBaseline": {
			"nodeCount": node_delta,
			"resourceCount": res_delta,
			"staticMemMb": mem_delta_mb,
			"vramMb": vram_delta_mb,
			"streamTilesDelta": int(s_ret["streamMountedTiles"]) - int(s_base["streamMountedTiles"]),
			"streamReleasesTotal": int(s_ret["streamReleases"]) - int(s_base["streamReleases"]),
		},
	}
	var f := FileAccess.open(out_dir.path_join("sea01-lifecycle.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(report, "  "))
	f.close()
	print("SEA01_LIFECYCLE_JSON=" + JSON.stringify({"pass": ok, "deltas": report["deltasHomeReturnVsBaseline"], "wreckActivated": s_wreck["g28ActiveVisuals"], "wreckSuspendedOnReturn": not s_ret["g28ActiveVisuals"]}))
	if main_scn.worlds.wreck_interior != null: main_scn.worlds.wreck_interior.stop_for_exit()
	if main_scn.worlds.dive_experience != null: main_scn.worlds.dive_experience.stop_for_exit()
	if main_scn.worlds.reef_habitat != null: main_scn.worlds.reef_habitat.stop_for_exit()
	if main_scn.worlds.sea_life != null: main_scn.worlds.sea_life.stop_for_exit()
	if main_scn.worlds.coast_life != null: main_scn.worlds.coast_life.stop_for_exit()
	quit(0 if ok else 1)
