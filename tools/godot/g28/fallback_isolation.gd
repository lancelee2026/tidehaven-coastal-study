extends SceneTree

## TE-G28-WRECK-INTERIOR-PRODUCTION · L1 Fallback, Isolation, Capsule Clearance & Zero-Save-Pollution Contract.
## Modes (--g28-mode=<mode>):
##   g28-save     : --g28-wreck-interior active, verify cottage suspend, wreck activate, capsule clearance
##                  through BOTH breaches & observation point, non-persistent clue, save with zero G28 keys.
##   g27-fallback : remove --g28-wreck-interior, verify clean fallback to G27 & loads G28 save cleanly.
##   g18-default  : no opt-in flags, verify G18 default world completely isolated.

func _init() -> void:
	call_deferred("_run")

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _run() -> void:
	var mode := _arg_val("--g28-mode=", "g28-save")
	var main_scn: Node3D = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main_scn)
	for _i in 15:
		await process_frame
		await physics_frame

	var worlds = main_scn.worlds
	var player = main_scn.player
	var out: Dictionary = {"mode": mode, "ok": false}

	if mode == "g28-save":
		var wi = worlds.wreck_interior
		var stream = worlds.reef_water.g20_stream if (worlds.reef_water != null) else null
		if wi == null or stream == null:
			out["error"] = "wreck_interior or g20_stream missing"
			print("G28_CONTRACT_JSON=" + JSON.stringify(out))
			quit(1)
			return

		# 1. At cottage spawn, visuals MUST be suspended
		var st_cottage: Dictionary = wi.get_status()
		out["cottageSuspended"] = not bool(st_cottage.get("activeVisuals", true))
		out["barnacleCount"] = int(st_cottage.get("barnacleCount", 0))
		out["propCount"] = int(st_cottage.get("propCount", 0))
		out["marineCount"] = int(st_cottage.get("marineCount", 0))

		# 2. Stream seabed around wreck & test exact player capsule (r=0.24, h=1.66) along BOTH swim paths!
		var wreck_pos := Vector3(67.75, -26.2, 60.06)
		player.global_position = wreck_pos
		player.water_mode = player.WaterMode.SUBMERGED
		for _i in 45:
			stream.follow(wreck_pos)
			await physics_frame
			await process_frame
			if stream.ready_at_world(wreck_pos):
				break
		for _i in 8:
			await physics_frame
			await process_frame

		var st_near: Dictionary = wi.get_status()
		out["wreckActivated"] = bool(st_near.get("activeVisuals", false))

		var space: PhysicsDirectSpaceState3D = main_scn.get_world_3d().direct_space_state
		var cap := CapsuleShape3D.new()
		cap.radius = 0.24
		cap.height = 1.66
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = cap
		sq.collision_mask = 1

		# Check continuous waypoints along Stern Entry -> Center -> Observation Point -> Starboard Breach Exit
		var local_waypoints := [
			Vector3(3.10, 0.65, 0.0),   # outside stern
			Vector3(2.20, 0.65, 0.0),   # stern breach threshold
			Vector3(1.20, 0.65, 0.0),   # aft hold center-east
			Vector3(0.20, 0.65, 0.0),   # hold center
			Vector3(-0.65, 0.65, 0.05), # primary observation point
			Vector3(-1.10, 0.65, 0.10), # close to chart chest
			Vector3(0.65, 0.65, -0.75), # turning toward starboard breach
			Vector3(0.85, 0.65, -1.55), # starboard breach threshold
			Vector3(0.85, 0.65, -2.50), # outside starboard open water
		]
		var clear_count := 0
		var blocked_pts: Array = []
		for lp in local_waypoints:
			var wp: Vector3 = wi.hold_to_world(lp)
			sq.transform = Transform3D(Basis.IDENTITY, wp + Vector3(0.0, 0.83, 0.0))
			var hits: Array = space.intersect_shape(sq, 2)
			if hits.is_empty():
				clear_count += 1
			else:
				var names: Array = []
				for h in hits:
					names.append(str(h["collider"].name))
				blocked_pts.append({"local": [lp.x, lp.y, lp.z], "hits": names})
		out["capsuleWaypointsClear"] = clear_count
		out["capsuleWaypointsTotal"] = local_waypoints.size()
		out["capsuleBlocked"] = blocked_pts

		# 3. Verify non-persistent clue trigger & journal inclusion without save pollution
		var clue_world: Vector3 = wi.hold_to_world(wi.CLUE_LOCAL)
		player.global_position = clue_world + Vector3(0.4, -0.46, 0.0)
		for _i in 4:
			await process_frame
		var toast_msg: String = str(main_scn.life_ui.toast_label.text) if (main_scn.life_ui != null and main_scn.life_ui.toast_label != null) else ""
		out["clueObserved"] = bool(wi.clue_observed)
		out["clueToastNonEmpty"] = toast_msg.contains("沉船残舱") or toast_msg.contains("雾季前")
		var jdata: Dictionary = main_scn.dive_journal()
		out["journalHasClue"] = (jdata.get("sites", []) as Array).has(wi.JOURNAL_NOTE)

		# 4. Save session & verify ZERO G28 keys written to save JSON
		var sr: Dictionary = main_scn.save_session_state()
		out["saved"] = bool(sr.get("saved", false))
		var raw := FileAccess.get_file_as_string(main_scn.session_path)
		var parsed = JSON.parse_string(raw)
		out["townLayout"] = str(parsed.get("townLayout", "")) if parsed is Dictionary else ""
		out["noG28SavePollution"] = (not raw.contains("g28")) and (not raw.contains("wreck_interior")) and (not raw.contains("clue_observed")) and (not raw.contains("雾季前"))

		out["ok"] = (
			out["cottageSuspended"]
			and out["wreckActivated"]
			and out["barnacleCount"] >= 100
			and out["capsuleWaypointsClear"] == out["capsuleWaypointsTotal"]
			and out["clueObserved"]
			and out["clueToastNonEmpty"]
			and out["journalHasClue"]
			and out["saved"]
			and out["townLayout"] == "g23-r01-v1"
			and out["noG28SavePollution"]
		)

	elif mode == "g27-fallback":
		out["g28Enabled"] = bool(worlds.g28_wreck_interior_enabled)
		out["wreckInteriorNull"] = (worlds.wreck_interior == null)
		out["diveExperiencePresent"] = (worlds.dive_experience != null)
		var lr: Dictionary = main_scn.load_session_state()
		out["loadedG28SaveCleanly"] = bool(lr.get("loaded", false))
		out["ok"] = (not out["g28Enabled"]) and out["wreckInteriorNull"] and out["diveExperiencePresent"] and out["loadedG28SaveCleanly"]

	elif mode == "g18-default":
		out["g28Enabled"] = bool(worlds.g28_wreck_interior_enabled)
		out["g27Enabled"] = bool(worlds.g27_dive_experience_enabled)
		out["g20Coast"] = bool(worlds.g20_coast_enabled)
		out["wreckInteriorNull"] = (worlds.wreck_interior == null)
		out["ok"] = (not out["g28Enabled"]) and (not out["g27Enabled"]) and (not out["g20Coast"]) and out["wreckInteriorNull"]

	print("G28_CONTRACT_JSON=" + JSON.stringify(out))
	quit(0 if out["ok"] else 1)
