extends "../life_art_02/native.gd"
## TE-LIFE-ART-03 formal 30 s paired native performance (shallow meadow + drop-off kelp),
## native gameplay/controls, isolated F5/F9, and two-type departure/return lifecycle verification.

const MEADOW_START := Vector3(39.2, -1.45, 9.2)
const DROPOFF_START := Vector3(55.4, -3.35, 14.4)


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["lifeArt03FlagOff"] = args.has("--no-life-art-03")
	manifest["seaArtA02FlagOff"] = args.has("--no-sea-art-a02")
	manifest["lifeArt03Enabled"] = (app.get("life_art_03_enabled") == true)
	var a02 = app.worlds.sea_art_a02
	var a02_mounted: bool = a02 != null and is_instance_valid(a02)
	var expect_la03: bool = bool(manifest.get("g34cEnabled", false)) and a02_mounted and not args.has("--no-life-art-03")
	if manifest["lifeArt03Enabled"] != expect_la03:
		errors.append("LIFE_ART_03_FLAG_MISMATCH")
	var a02_la03: bool = (a02.get("life_art_03_enabled") == true) if a02_mounted else false
	manifest["lifeArt03Modules"] = {
		"main": manifest["lifeArt03Enabled"],
		"seaArtA02Mounted": a02_mounted,
		"seaArtA02La03": a02_la03,
	}
	if a02_la03 != expect_la03:
		errors.append("LIFE_ART_03_MODULE_PROPAGATION_MISMATCH")
	return errors


func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	_data["views"] = {}
	_mount_counts = marine.mounts.duplicate()
	_mount_prev = Time.get_ticks_usec()
	process_frame.connect(_observe_mount)
	var zone := _arg("--life-art-case", "meadow")
	_data["la03Case"] = zone
	match zone:
		"dropoff": await _dropoff_pass()
		_: await _meadow_pass()
	_data["mountFrames"] = _mount_frames
	_data["nativeWaypoints"] = _route_trace
	process_frame.disconnect(_observe_mount)
	_write_report()


func _la03_counts_snapshot() -> Dictionary:
	var a02 = app.worlds.sea_art_a02
	var g26 = app.worlds.reef_habitat
	var out := {
		"a02Mounted": a02 != null and is_instance_valid(a02),
		"reefRootVisible": false,
		"seagrassCore": 0,
		"seagrassMid": 0,
		"seagrassEdge": 0,
		"brainBoulders": 0,
		"plateShelves": 0,
		"branchingCorals": 0,
		"massiveCorals": 0,
		"dropoffKelp": 0,
		"la03ReefGrounded": false,
		"la03GroundingQueries": 0,
		"streamedTilesUpgraded": 0,
		"multiMeshNodeCount": 0,
	}
	if a02 != null and is_instance_valid(a02):
		var rr: Node3D = a02.get("reef_root")
		out["reefRootVisible"] = rr != null and is_instance_valid(rr) and rr.visible
		if rr != null and is_instance_valid(rr):
			for ch in rr.get_children():
				if ch is MultiMeshInstance3D and ch.multimesh != null:
					out["multiMeshNodeCount"] = int(out["multiMeshNodeCount"]) + 1
					match str(ch.name):
						"A02SeagrassCore": out["seagrassCore"] = ch.multimesh.instance_count
						"A02SeagrassMid": out["seagrassMid"] = ch.multimesh.instance_count
						"A02SeagrassEdge": out["seagrassEdge"] = ch.multimesh.instance_count
						"A02BrainCoralBoulders": out["brainBoulders"] = ch.multimesh.instance_count
						"A02PlateCoralShelves": out["plateShelves"] = ch.multimesh.instance_count
		var s: Dictionary = a02.get("summary") if a02.get("summary") is Dictionary else {}
		out["la03ReefGrounded"] = bool(s.get("la03ReefGrounded", false))
		out["la03GroundingQueries"] = int(s.get("la03GroundingQueries", 0))
		out["streamedTilesUpgraded"] = int(s.get("streamedTilesUpgraded", 0))
	if g26 != null and is_instance_valid(g26):
		var bc: MultiMeshInstance3D = g26.get_node_or_null("G26Corals/BranchingCorals")
		var mc: MultiMeshInstance3D = g26.get_node_or_null("G26Corals/MassiveCorals")
		var dk: MultiMeshInstance3D = g26.get_node_or_null("G26Flora/DropoffKelp")
		if bc != null and bc.multimesh != null:
			out["branchingCorals"] = bc.multimesh.instance_count
		if mc != null and mc.multimesh != null:
			out["massiveCorals"] = mc.multimesh.instance_count
		if dk != null and dk.multimesh != null:
			out["dropoffKelp"] = dk.multimesh.instance_count
	out["seagrassTotal"] = int(out["seagrassCore"]) + int(out["seagrassMid"]) + int(out["seagrassEdge"])
	return out


func _meadow_pass() -> void:
	_set_marker("life_art_03_native_meadow_entry")
	await _surface_fixture(42.0, 10.0)
	checks.nativeDive = await _descend(-1.35)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(MEADOW_START, 0.55, 13.0)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	await _aim(Vector3(41.5, -2.35, 6.2))
	await _pause(0.35)
	_data["nativeRouteView"] = {
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"depth": snappedf(reef.waterline() - cam.global_position.y, 0.001),
		"photo": await _photo("la03-native-meadow"),
	}
	var before_la02 := _la02_module_snapshot()
	var before_la03 := _la03_counts_snapshot()
	await _window_native(
		"meadow",
		[Vector3(45.8, -1.42, 8.2), Vector3(44.2, -1.48, 11.4)],
		[Vector3(38.8, -1.48, 9.6)]
	)
	var after_la02 := _la02_module_snapshot()
	var after_la03 := _la03_counts_snapshot()
	var per_frame_phys_delta: int = int(after_la03.la03GroundingQueries) - int(before_la03.la03GroundingQueries)
	checks.zeroPerFrameFloraPhysics = (per_frame_phys_delta == 0)
	_data["la02WindowCounters"] = {"before": before_la02, "after": after_la02}
	_data["la03WindowCounters"] = {
		"before": before_la03,
		"after": after_la03,
		"groundingQueryDeltaDuringWindow": per_frame_phys_delta,
	}
	if not OS.get_cmdline_user_args().has("--no-life-art-03"):
		await _controls_and_save()
		await _la03_two_type_lifecycle()
	_write_report()


func _dropoff_pass() -> void:
	_set_marker("life_art_03_native_dropoff_entry")
	await _surface_fixture(55.6, 12.2)
	checks.nativeDive = await _descend(-3.25)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(DROPOFF_START, 0.65, 14.0)
	checks.dropoffReady = checks.nativeDive and stream.ready_at_world(pilot.global_position)
	if not checks.dropoffReady or not _data.initialNativeLeg.arrived:
		return
	await _aim(Vector3(53.4, -4.6, 10.4))
	await _pause(0.35)
	_data["nativeRouteView"] = {
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"depth": snappedf(reef.waterline() - cam.global_position.y, 0.001),
		"photo": await _photo("la03-native-dropoff"),
	}
	var before_la02 := _la02_module_snapshot()
	var before_la03 := _la03_counts_snapshot()
	await _window_native(
		"dropoff",
		[Vector3(55.4, -3.20, 7.8)],
		[Vector3(55.4, -3.45, 15.2)]
	)
	var after_la02 := _la02_module_snapshot()
	var after_la03 := _la03_counts_snapshot()
	var per_frame_phys_delta: int = int(after_la03.la03GroundingQueries) - int(before_la03.la03GroundingQueries)
	checks.zeroPerFrameFloraPhysics = (per_frame_phys_delta == 0)
	_data["la02WindowCounters"] = {"before": before_la02, "after": after_la02}
	_data["la03WindowCounters"] = {
		"before": before_la03,
		"after": after_la03,
		"groundingQueryDeltaDuringWindow": per_frame_phys_delta,
	}
	_write_report()


func _la03_two_type_lifecycle() -> void:
	## Verifies BOTH lifecycle paths by real player input:
	## (1) Surface swim & dry-shore above-water hide/restore of A02ShallowReefHabitat
	##     (visible while looking down from surface swim, hidden on dry shore cam.y >= 1.2, restored on re-dive)
	## (2) Full shore departure (dry beach x=1.5, z=8.0) & reef return (x=42, z=10 -> dive) with
	##     g34b release/remount, zero duplicate mounts, conserved flora/coral/animals, and bounded G26 cache
	_set_marker("life_art_03_two_type_lifecycle")
	var counts_before := _la03_counts_snapshot()
	var snap_before := _la02_module_snapshot()
	var from: Dictionary = marine.status()
	var before_spec: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")

	# Lifecycle 1a: Rise to water surface & verify surface visibility + re-dive stability
	await _rise()
	await _pause(0.60)
	var surface_eye_y: float = cam.global_position.y
	var counts_surface := _la03_counts_snapshot()
	var redive_ok: bool = await _descend(-1.35)
	await _pause(0.50)
	var counts_mid := _la03_counts_snapshot()

	# Lifecycle 1b + 2: Rise & walk to dry beach (x=1.5, z=8.0 -> cam.y > 1.2, water_mix == 0)
	# Verifies both A02 reef_root above-water hiding AND g34b_marine reef release!
	await _rise()
	var left: bool = await _walk_player(1.5, 8.0, 0.45, 42.0)
	await _pause(1.2)
	var away_feet: Vector3 = pilot.global_position
	var away_eye_y: float = cam.global_position.y
	var away: Dictionary = marine.status()
	var snap_away := _la02_module_snapshot()
	var counts_away := _la03_counts_snapshot()
	var hidden_above_water: bool = not bool(counts_away.reefRootVisible)

	# Return to shallow reef by real input & dive back underwater
	var returned: bool = await _walk_player(42.0, 10.0, 0.85, 38.0)
	var dived: bool = await _descend(-1.32) if returned else false
	await _pause(1.0)
	var after: Dictionary = marine.status()
	var snap_after := _la02_module_snapshot()
	var counts_after := _la03_counts_snapshot()
	var restored_underwater: bool = dived and bool(counts_after.reefRootVisible)
	var recovered: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")

	var flora_coral_conserved: bool = (
		int(counts_after.seagrassTotal) == int(counts_before.seagrassTotal)
		and int(counts_after.brainBoulders) == int(counts_before.brainBoulders)
		and int(counts_after.plateShelves) == int(counts_before.plateShelves)
		and int(counts_after.branchingCorals) == int(counts_before.branchingCorals)
		and int(counts_after.massiveCorals) == int(counts_before.massiveCorals)
		and int(counts_after.dropoffKelp) == int(counts_before.dropoffKelp)
		and int(counts_after.multiMeshNodeCount) == int(counts_before.multiMeshNodeCount)
		and bool(counts_after.reefRootVisible)
		and bool(counts_after.la03ReefGrounded)
	)
	var animals_conserved: bool = (
		int(snap_after.g25.turtles.mounted) == int(snap_before.g25.turtles.mounted)
		and int(snap_after.g26.fish.blueTangs) == int(snap_before.g26.fish.blueTangs)
		and int(snap_after.g26.fish.clownfish) == int(snap_before.g26.fish.clownfish)
		and int(snap_after.g26.fish.herringRim) == int(snap_before.g26.fish.herringRim)
		and int(snap_after.g28.marineCount) == int(snap_before.g28.marineCount)
		and snap_after.g34b.actors.size() == snap_before.g34b.actors.size()
	)
	var cache_reset_ok: bool = int(snap_after.g26.la02RockCachedCells) > 0 and int(snap_after.g26.la02RockCachedCells) <= 3744
	checks.aboveWaterHideRestore = redive_ok and bool(counts_mid.reefRootVisible) and hidden_above_water and restored_underwater
	checks.nativeDepartureReturn = (
		checks.aboveWaterHideRestore and left and returned and dived
		and away.releases.reef > from.releases.reef and after.mounts.reef > away.mounts.reef
		and after.cachedMeshes == from.cachedMeshes and recovered == before_spec and not recovered.is_empty()
		and flora_coral_conserved and animals_conserved and cache_reset_ok
	)
	_data["nativeLifecycle"] = {
		"aboveWaterHideRestore": {
			"surfaceEyeY": snappedf(surface_eye_y, 0.001),
			"surfaceVisible": bool(counts_surface.reefRootVisible),
			"midRediveVisible": bool(counts_mid.reefRootVisible),
			"dryShoreEyeY": snappedf(away_eye_y, 0.001),
			"hiddenAboveWater": hidden_above_water,
			"restoredUnderwater": restored_underwater,
		},
		"before": from,
		"away": away,
		"after": after,
		"la03Before": counts_before,
		"la03Away": counts_away,
		"la03After": counts_after,
		"la02Before": snap_before,
		"la02Away": snap_away,
		"la02After": snap_after,
		"floraCoralConserved": flora_coral_conserved,
		"animalsConserved": animals_conserved,
		"cacheResetOk": cache_reset_ok,
		"conservedSpecimenBinding": recovered,
		"leftByInput": left,
		"awayFeet": _bare(away_feet),
		"returnedByInput": returned,
		"dived": dived,
	}
	_write_report()
