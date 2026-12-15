extends "../life_art_01/native.gd"
## TE-LIFE-ART-02 Independent L2 QA Formal 30s Performance, Deeper Near-Reef Avoidance Route,
## Native Controls (N/Y/Ctrl/Space/W/Mouse/F/J/Esc/E), Isolated F5/F9, and Departure/Return.

const QA_REEF_START := Vector3(44.0, -1.85, 11.2)
const QA_REEF_WP1 := Vector3(50.1, -1.85, 9.1)
const QA_REEF_WP2 := Vector3(43.8, -1.85, 11.1)
const QA_REEF_WP3 := Vector3(49.8, -1.85, 9.3)


func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var args := OS.get_cmdline_user_args()
	manifest["lifeArt02FlagOff"] = args.has("--no-life-art-02")
	manifest["lifeArt01FlagOff"] = args.has("--no-life-art-01")
	manifest["lifeArt02Enabled"] = bool(app.get("life_art_02_enabled"))
	var expect_la02: bool = bool(manifest.get("g34cEnabled", false)) and not args.has("--no-life-art-02")
	if manifest["lifeArt02Enabled"] != expect_la02:
		errors.append("LIFE_ART_02_FLAG_MISMATCH")
	var g28_on: bool = bool(app.worlds.wreck_interior.get("life_art_02_enabled")) if app.worlds.wreck_interior != null else false
	var g25_on: bool = bool(app.worlds.sea_life.get("life_art_02_enabled")) if app.worlds.sea_life != null else false
	var g26_on: bool = bool(app.worlds.reef_habitat.get("life_art_02_enabled")) if app.worlds.reef_habitat != null else false
	var g34b_on: bool = bool(app.worlds.g34b_marine.get("life_art_02_enabled")) if app.worlds.g34b_marine != null else false
	manifest["lifeArt02Modules"] = {
		"main": manifest["lifeArt02Enabled"],
		"g28": g28_on,
		"g25": g25_on,
		"g26": g26_on,
		"g34b": g34b_on,
	}
	if g28_on != expect_la02 or g25_on != expect_la02 or g26_on != expect_la02 or g34b_on != expect_la02:
		errors.append("LIFE_ART_02_MODULE_PROPAGATION_MISMATCH")
	manifest["qaIndependentHarness"] = "qa_perf.gd"
	return errors


func _nominal(sample: Dictionary) -> bool:
	var pm: String = str(sample.get("powerMode", ""))
	_data["powerMeta"] = {
		"thermalState": sample.get("thermalState", ""),
		"powerMode": pm,
		"acFullAtEntry": (sample.get("thermalState") == "nominal" and pm == "AC_FULL"),
		"externalConnected": bool(sample.get("externalConnected", false)),
		"batteryCapacityPct": sample.get("batteryCapacityPct", -1),
	}
	return sample.get("thermalState") == "nominal" and (pm == "AC_FULL" or (pm == "AC_CHARGING" and bool(sample.get("externalConnected", false))))


func _la02_module_snapshot() -> Dictionary:
	return {
		"g28": hold.get_status() if hold != null else {},
		"g25": app.worlds.sea_life.get_status() if app.worlds.sea_life != null else {},
		"g26": app.worlds.reef_habitat.get_status() if app.worlds.reef_habitat != null else {},
		"g34b": marine.status() if marine != null else {},
	}


func _los_visible(space: PhysicsDirectSpaceState3D, target: Vector3) -> bool:
	if not cam.is_position_in_frustum(target):
		return false
	var origin := cam.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin, target, 1 | 2 | 4)
	ray.collide_with_areas = false
	var hit := space.intersect_ray(ray)
	if hit.is_empty():
		return true
	var d_hit := origin.distance_to(hit["position"])
	var d_tgt := origin.distance_to(target)
	return d_hit >= d_tgt - 0.35


func _reef_visibility_probe() -> Dictionary:
	var space: PhysicsDirectSpaceState3D = app.get_world_3d().direct_space_state
	var sea: Node = app.worlds.sea_life
	var hab: Node = app.worlds.reef_habitat
	var turtles_los := 0
	var turtles_frustum := 0
	for rec in sea._turtles:
		var n: Node3D = rec["node"]
		if n.visible:
			if cam.is_position_in_frustum(n.global_position):
				turtles_frustum += 1
			if _los_visible(space, n.global_position):
				turtles_los += 1
	var fish_los := 0
	var fish_frustum := 0
	if hab._tang_mmi != null and hab._tang_mmi.multimesh != null:
		var mm: MultiMesh = hab._tang_mmi.multimesh
		var base_xf: Transform3D = hab._tang_mmi.global_transform
		for i in mm.instance_count:
			var p := (base_xf * mm.get_instance_transform(i)).origin
			if cam.is_position_in_frustum(p):
				fish_frustum += 1
			if _los_visible(space, p):
				fish_los += 1
	if hab._clown_mmi != null and hab._clown_mmi.multimesh != null:
		var cmm: MultiMesh = hab._clown_mmi.multimesh
		var c_xf: Transform3D = hab._clown_mmi.global_transform
		for i in cmm.instance_count:
			var p := (c_xf * cmm.get_instance_transform(i)).origin
			if cam.is_position_in_frustum(p):
				fish_frustum += 1
			if _los_visible(space, p):
				fish_los += 1
	for mi in hab._herring_nodes:
		var p: Vector3 = mi.global_position
		if cam.is_position_in_frustum(p):
			fish_frustum += 1
		if _los_visible(space, p):
			fish_los += 1
	for id in marine.actors:
		var a: Dictionary = marine.actors[id]
		if a.kind == "butterfly":
			var p: Vector3 = a.node.global_position
			if cam.is_position_in_frustum(p):
				fish_frustum += 1
			if _los_visible(space, p):
				fish_los += 1
	return {
		"turtlesFrustum": turtles_frustum,
		"turtlesLos": turtles_los,
		"fishFrustum": fish_frustum,
		"fishLos": fish_los,
		"camDepthM": snappedf(reef.waterline() - cam.global_position.y, 0.001),
	}


func _wreck() -> void:
	_set_marker("qa_perf_wreck_entry")
	await _surface_fixture(74.8, 58.2)
	checks.nativeDive = await _descend(-25.10)
	await _equip()
	if not checks.nativeDive:
		return
	for goal: Vector3 in WRECK_ROUTE.slice(0, 2):
		var leg: Dictionary = await _swim_leg(goal, .28, 9.0)
		if not leg.arrived:
			_data["entryStopped"] = leg
			checks.originalWreckEntry = false
			return
	checks.originalWreckEntry = hold.active_visuals and stream.ready_at_world(pilot.global_position)
	var target: Vector3 = hold._fish_agents[0].node.global_position
	await _aim(target)
	if not pilot.held_torch_on:
		await _tap(KEY_F)
	checks.torchOn = pilot.held_torch_on
	_data["headlampView"] = {
		"eye": _bare(cam.global_position),
		"look": _bare(-cam.global_basis.z),
		"depth": reef.waterline() - cam.global_position.y,
		"lamp": pilot.held_torch_on,
		"cameraKind": "REAL_PLAYER_CAMERA_NATIVE_WRECK",
		"photo": await _photo("qa-wreck-native-headlamp"),
	}
	var before_snap := _la02_module_snapshot()
	await _window_native("wreck", WRECK_ROUTE.slice(2), WRECK_ROUTE.slice(1, 5))
	var after_snap := _la02_module_snapshot()
	_data["la02WindowCounters"] = {"before": before_snap, "after": after_snap}
	if not OS.get_cmdline_user_args().has("--no-life-art-02"):
		await _legacy_harvest()
	_write_report()


func _reef_pass() -> void:
	_set_marker("qa_perf_reef_entry")
	await _surface_fixture(42.0, 10.5)
	checks.nativeDive = await _descend(-2.05)
	await _equip()
	_data["initialNativeLeg"] = await _swim_leg(QA_REEF_START, .55, 13.0)
	checks.reefReady = checks.nativeDive and stream.ready_at_world(pilot.global_position) and marine.shells.size() == 3
	if not checks.reefReady or not _data.initialNativeLeg.arrived:
		return
	_data["reefPreWindowVis"] = _reef_visibility_probe()
	_data["reefPerfPhoto"] = await _photo("qa-reef-native-perf-view")
	var before_snap := _la02_module_snapshot()
	await _window_native("reef", [QA_REEF_WP1, QA_REEF_WP2, QA_REEF_WP3], [QA_REEF_WP1, QA_REEF_WP2, QA_REEF_WP3])
	var after_snap := _la02_module_snapshot()
	_data["reefPostWindowVis"] = _reef_visibility_probe()
	_data["la02WindowCounters"] = {"before": before_snap, "after": after_snap}
	if not OS.get_cmdline_user_args().has("--no-life-art-02"):
		await _controls_and_save()
		await _natural_return()
	_write_report()


func _pair(file: String) -> Dictionary:
	var paths := {}
	for suffix: String in ["", ".bak", ".tmp", ".bak.tmp", ".g34c-previous", ".g34c-previous.tmp",
			".g34c-transaction", ".g34c-transaction/intent", ".g34c-transaction/backup"]:
		var path: String = file + suffix
		paths["main" if suffix == "" else suffix] = {
			"file": FileAccess.file_exists(path),
			"dir": DirAccess.dir_exists_absolute(path),
			"sha256": FileAccess.get_sha256(path) if FileAccess.file_exists(path) else null,
		}
	return paths


func _save_replay(counts: Dictionary, journal: Array) -> void:
	_set_marker("qa_isolated_f5_f9")
	var file: String = app.session_path
	await _tap(KEY_F5)
	await _pause(.25)
	var first := _pair(file)
	var move_under := await _swim_leg(pilot.global_position + Vector3(0.55, 0.0, 0.35), .25, 4.5)
	await _tap(KEY_F5)
	await _pause(.25)
	var second := _pair(file)
	var state2 := _fixture_json(file)
	var saved := _point(state2.player.pos)
	var move_before_f9 := await _swim_leg(pilot.global_position + Vector3(-0.55, 0.0, -0.35), .25, 4.5)
	await _tap(KEY_F9)
	await _pause(.45)
	var recovered: Vector3 = pilot.global_position
	var notice: String = app.life_ui.toast_label.text
	var after_f9_files := _pair(file)
	await _capture_mouse()
	await _aim(cam.global_position + Vector3(4.0, 0.0, 0.25))
	var surf_origin: Vector3 = pilot.global_position
	await _hold(KEY_W, 1.15)
	var surf_end: Vector3 = pilot.global_position
	var surf_disp := Vector2(surf_end.x - surf_origin.x, surf_end.z - surf_origin.z).length()
	await _tap(KEY_F9)
	await _pause(.40)
	var restored2: Vector3 = pilot.global_position
	var after_f9_2_files := _pair(file)
	await _capture_mouse()

	var surface_ok: bool = _surface_pose_matches(saved, recovered) and notice.contains("上浮")
	var surface_move_ok: bool = surf_disp >= 1.0 and pilot.water_mode == pilot.WaterMode.SURFACE_SWIM
	var second_f9_ok: bool = _surface_pose_matches(saved, restored2)
	var rotation_ok: bool = first.main.file and second[".bak"] == first.main and second.main.sha256 != first.main.sha256
	var schema_ok: bool = state2.get("schemaVersion") == "2.1.0" and state2.get("diveJournal") == "g34c" \
		and state2.get("townStory") == "g33b" and state2.get("residentLife", {}).get("version") == 3
	var payload_ok: bool = not counts.is_empty() and not journal.is_empty() \
		and _same_counts(app.inventory.stacks, counts) and app.marine_journal.observed == journal \
		and _same_counts(state2.inventory.stacks, counts) and state2.diveObservationsV1 == journal
	var bytes_stable: bool = second == after_f9_files and second == after_f9_2_files
	checks.nativeIsolatedF5F9 = schema_ok and rotation_ok and payload_ok and surface_ok \
		and surface_move_ok and second_f9_ok and bytes_stable
	_data["isolated"] = {
		"first": first,
		"second": second,
		"afterF9": after_f9_files,
		"afterSecondF9": after_f9_2_files,
		"savedFeet": _bare(saved),
		"recoveredFeet": _bare(recovered),
		"toast": notice,
		"moveBetweenF5": move_under,
		"moveBeforeF9": move_before_f9,
		"surfaceOrigin": _bare(surf_origin),
		"surfaceEnd": _bare(surf_end),
		"surfaceMoveM": snappedf(surf_disp, 0.001),
		"secondF9Feet": _bare(restored2),
		"inventory": counts,
		"observed": journal,
		"schema": state2.get("schemaVersion"),
		"story": state2.get("townStory"),
		"checks": {
			"schemaOk": schema_ok,
			"rotationOk": rotation_ok,
			"payloadOk": payload_ok,
			"surfaceOk": surface_ok,
			"surfaceMoveOk": surface_move_ok,
			"secondF9Ok": second_f9_ok,
			"bytesStable": bytes_stable,
		},
	}
	_write_report()


func _natural_return() -> void:
	_set_marker("qa_native_departure_return")
	var from: Dictionary = marine.status()
	var snap_before := _la02_module_snapshot()
	var before_spec: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")
	await _rise()
	var left: bool = await _walk_player(8.8, 10, .32, 33.0)
	await _pause(1.2)
	var away_feet: Vector3 = pilot.global_position
	var away: Dictionary = marine.status()
	var snap_away := _la02_module_snapshot()
	var returned: bool = await _walk_player(42, 10, .8, 28.0)
	var dived: bool = await _descend(-1.80) if returned else false
	await _pause(1.0)
	var after: Dictionary = marine.status()
	var snap_after := _la02_module_snapshot()
	var recovered: Dictionary = _existing_specimen_binding("reef_canyon_cucumber_01")

	var animals_conserved: bool = int(snap_after.g25.turtles.mounted) == int(snap_before.g25.turtles.mounted) \
		and int(snap_after.g26.fish.blueTangs) == int(snap_before.g26.fish.blueTangs) \
		and int(snap_after.g26.fish.clownfish) == int(snap_before.g26.fish.clownfish) \
		and int(snap_after.g26.fish.herringRim) == int(snap_before.g26.fish.herringRim) \
		and int(snap_after.g28.marineCount) == int(snap_before.g28.marineCount) \
		and snap_after.g34b.actors.size() == snap_before.g34b.actors.size()
	var cache_reset_ok: bool = int(snap_after.g26.la02RockCachedCells) > 0 \
		and int(snap_after.g26.la02RockCachedCells) <= 3744
	checks.nativeDepartureReturn = left and returned and dived \
		and away.releases.reef > from.releases.reef and after.mounts.reef > away.mounts.reef \
		and after.cachedMeshes == from.cachedMeshes and recovered == before_spec and not recovered.is_empty() \
		and animals_conserved and cache_reset_ok
	_data["nativeLifecycle"] = {
		"before": from,
		"away": away,
		"after": after,
		"la02Before": snap_before,
		"la02Away": snap_away,
		"la02After": snap_after,
		"animalsConserved": animals_conserved,
		"cacheResetOk": cache_reset_ok,
		"conservedSpecimenBinding": recovered,
		"leftByInput": left,
		"awayFeet": _bare(away_feet),
		"returnedByInput": returned,
		"dived": dived,
	}
	_write_report()
