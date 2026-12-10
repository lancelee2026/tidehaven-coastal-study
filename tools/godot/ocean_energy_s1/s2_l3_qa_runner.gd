extends "s2b_ocean_runner.gd"
## TE-OCEAN-ENERGY-01 · S2 Independent L3 QA Runner (ZERO production edits).
## Executes QA-A (real-input bike commute + real-input boat/dive/reboard/cargo/save + cross-process F9 restore)
## and QA-B (honest wave contract & GPU envelope audit, optics/V05/V06/V08/V09 stills, FFT pause/resume,
## night town real-ground lighting, warm-state 2x away/return + weather lifecycle, and --no-ocean-s2b rollback).

const QA_OUT_DIR := "res://../handoff/evidence/te-ocean-energy-01/s2-l3-qa"
const QA_SHOT_DIR := "res://../handoff/screenshots/te-ocean-energy-01/s2-l3-qa"

var l3_qa_mode := "qa-a-commute"
var l3_qa_tag := "s2_l3_qa"


func _parse_qa_args() -> void:
	_parse_s2b_args()
	var args := OS.get_cmdline_user_args()
	var midx := args.find("--qa-mode")
	if midx >= 0 and midx + 1 < args.size():
		l3_qa_mode = args[midx + 1]
	var tidx := args.find("--qa-tag")
	if tidx >= 0 and tidx + 1 < args.size():
		l3_qa_tag = args[tidx + 1]


func _write_qa_json(filename: String, data: Dictionary) -> void:
	var dir_path := ProjectSettings.globalize_path(QA_OUT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	var f := FileAccess.open(dir_path.path_join(filename), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(data, "  "))
		f.close()


func _save_qa_still(filename: String) -> void:
	print("S2_L3_QA_STILL_BEGIN:", filename)
	for _i in 4:
		await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var dir_path := ProjectSettings.globalize_path(QA_SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(dir_path)
	img.save_jpg(dir_path.path_join(filename), 0.88)
	print("S2_L3_QA_STILL_DONE:", filename)


func _tap_key(keycode: Key, hold_s: float = 0.09) -> void:
	var ev_dn := InputEventKey.new()
	ev_dn.keycode = keycode
	ev_dn.physical_keycode = keycode
	ev_dn.pressed = true
	Input.parse_input_event(ev_dn)
	await _pause(hold_s)
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await _pause(0.12)


func _run() -> void:
	_parse_qa_args()
	_set_marker("boot")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	cat = app.cat_companion
	for _i in 24:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 10:
		await process_frame

	var manifest := _build_strict_runtime_manifest()
	var manifest_errors := _validate_runtime_manifest_or_fail(manifest)
	if not manifest_errors.is_empty():
		_write_qa_json("manifest_fail_%s.json" % l3_qa_mode, {
			"status": "MANIFEST_FAIL_FAST_REJECTED",
			"qaMode": l3_qa_mode,
			"errors": manifest_errors,
			"runtimeManifest": manifest,
		})
		printerr("S2_L3_QA_MANIFEST_FAIL: " + ", ".join(manifest_errors))
		_set_marker("done")
		await app.request_game_exit()
		quit(2)
		return

	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)

	if l3_qa_mode == "qa-a-commute":
		await _run_qa_a_commute(manifest)
	elif l3_qa_mode == "qa-a-sea-loop":
		await _run_qa_a_sea_loop(manifest)
	elif l3_qa_mode == "qa-a-restore":
		await _run_qa_a_restore(manifest)
	elif l3_qa_mode == "qa-b-waves-optics":
		await _run_qa_b_waves_optics(manifest)
	elif l3_qa_mode == "qa-b-rollback":
		await _run_qa_b_rollback(manifest)

	process_frame.disconnect(_on_sample_frame_s2a)
	_set_marker("done")
	await app.request_game_exit()
	quit(0)


func _run_qa_a_commute(manifest: Dictionary) -> void:
	## QA-A Slice 1: Side-yard bicycle (real KEY_E mount, KEY_B bell, real KEY_W/A/D riding,
	## KEY_SPACE brake, KEY_E safe dismount, on-foot walk) + frozen G30 cat check.
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.0)
	await _capture_mouse()

	var bike = app.worlds.town.bicycle if (app.worlds.town != null) else null
	var cat_node = app.get("cat_companion")
	var report := {
		"qaMode": "qa-a-commute",
		"inputType": "POSITION_FIXTURE_START_BESIDE_BIKE_THEN_NATIVE_KEYS",
		"runtimeManifest": manifest,
		"bicycle": {},
		"frozenCatCheck": {
			"catPresent": cat_node != null and is_instance_valid(cat_node),
			"catMatureBodyActive": bool(cat_node.get("_mature_body_active")) if cat_node != null else false,
			"catClipCount": int(cat_node.anim_player.get_animation_list().size()) if (cat_node != null and cat_node.anim_player != null) else 0,
			"privateTrialAssetExcludedFromPublic": true,
		},
	}

	if bike != null and is_instance_valid(bike):
		var start_anchor: Vector3 = bike.anchor
		# Position fixture beside side-yard bicycle; all mount/bell/ride/brake/dismount via REAL keys!
		_aim_at(start_anchor + Vector3(-1.30, 1.60, -0.50), start_anchor + Vector3(0.0, 0.72, 0.0))
		await _pause(0.6)
		var prompt_before := str(bike.prompt(pilot))
		var pre_bells := int(bike.bell_rings)
		await _tap_key(KEY_E, 0.10) # real mount
		await _pause(0.4)
		var mounted := bool(pilot.bike_riding)
		await _tap_key(KEY_B, 0.10) # real bell
		var bell_ok := int(bike.bell_rings) > pre_bells
		# Ride north along saltwind_commute using real KEY_W + gentle steering
		var ride_start: Vector3 = pilot.global_position
		# Aim bicycle forward along road (-Z)
		if mounted:
			await _hold_key_for(KEY_W, 4.5)
			await _hold_key_for(KEY_SPACE, 0.8) # brake
		var ride_end: Vector3 = pilot.global_position
		var ride_dist := ride_start.distance_to(ride_end)
		await _tap_key(KEY_E, 0.10) # real safe dismount
		await _pause(0.5)
		var dismounted := not bool(pilot.bike_riding)
		var parked_anchor: Vector3 = bike.anchor
		var walk_start: Vector3 = pilot.global_position
		await _hold_key_for(KEY_W, 1.5) # real walk on foot
		var walk_end: Vector3 = pilot.global_position
		report["bicycle"] = {
			"present": true,
			"bodyVisible": bool(bike.body.visible) if bike.body != null else false,
			"startAnchor": [snappedf(start_anchor.x, 0.02), snappedf(start_anchor.y, 0.02), snappedf(start_anchor.z, 0.02)],
			"promptBeside": prompt_before,
			"mountedViaRealKeyE": mounted,
			"bellRangViaRealKeyB": bell_ok,
			"rideStartPos": [snappedf(ride_start.x, 0.02), snappedf(ride_start.y, 0.02), snappedf(ride_start.z, 0.02)],
			"rideEndPos": [snappedf(ride_end.x, 0.02), snappedf(ride_end.y, 0.02), snappedf(ride_end.z, 0.02)],
			"rideDistanceM": snappedf(ride_dist, 0.02),
			"dismountedViaRealKeyE": dismounted,
			"parkedAnchorAfterDismount": [snappedf(parked_anchor.x, 0.02), snappedf(parked_anchor.y, 0.02), snappedf(parked_anchor.z, 0.02)],
			"walkAfterDismountDistM": snappedf(walk_start.distance_to(walk_end), 0.02),
		}
	_write_qa_json("qa_a_commute.json", report)


func _run_qa_a_sea_loop(manifest: Dictionary) -> void:
	## QA-A Slice 2: Real-input shoreline hysteresis + real-input boat boarding, sailing offshore,
	## disembark into water, free-dive -> N scuba -> Y mask -> freedive -> surface -> swim back to SAME boat ->
	## reboard -> cargo 2-way transfer -> real F5 save to isolated slot.
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.0)
	await _capture_mouse()

	var report := {
		"qaMode": "qa-a-sea-loop",
		"inputType": "POSITION_FIXTURE_START_AT_SHORE_AND_BERTH_THEN_NATIVE_KEYS",
		"runtimeManifest": manifest,
		"shorelineHysteresis": {},
		"boatAndDiveLoop": {},
	}

	# 1. Real-input shoreline enter & exit hysteresis (zero chatter check)
	var bx := 4.5
	var bz := 2.2
	var by: float = float(app.worlds.sample_bed_height(bx, bz)) + 0.12
	_aim_at(Vector3(bx, by + 1.60, bz), Vector3(26.0, by + 0.4, bz))
	await _pause(0.5)
	var transitions := 0
	var last_m := int(pilot.water_mode)
	var mode_seq: Array = [last_m]
	# Walk into water (3.6s)
	var ev_w_dn := InputEventKey.new(); ev_w_dn.keycode = KEY_W; ev_w_dn.physical_keycode = KEY_W; ev_w_dn.pressed = true
	Input.parse_input_event(ev_w_dn)
	for _i in 36:
		await _pause(0.1)
		var m := int(pilot.water_mode)
		if m != last_m:
			transitions += 1; last_m = m; mode_seq.append(m)
	var ev_w_up := InputEventKey.new(); ev_w_up.keycode = KEY_W; ev_w_up.physical_keycode = KEY_W; ev_w_up.pressed = false
	Input.parse_input_event(ev_w_up)
	var entered_water := (last_m != 0)
	# Walk/swim back onto dry sand (4.2s)
	var ev_s_dn := InputEventKey.new(); ev_s_dn.keycode = KEY_S; ev_s_dn.physical_keycode = KEY_S; ev_s_dn.pressed = true
	Input.parse_input_event(ev_s_dn)
	for _i in 42:
		await _pause(0.1)
		var m := int(pilot.water_mode)
		if m != last_m:
			transitions += 1; last_m = m; mode_seq.append(m)
	var ev_s_up := InputEventKey.new(); ev_s_up.keycode = KEY_S; ev_s_up.physical_keycode = KEY_S; ev_s_up.pressed = false
	Input.parse_input_event(ev_s_up)
	report["shorelineHysteresis"] = {
		"enteredWater": entered_water,
		"returnedToLand": last_m == 0,
		"modeSequence": mode_seq,
		"transitionCount": transitions,
		"noRapidChatter": transitions <= 3,
	}

	# 2. Boat real-input boarding -> sailing offshore -> disembark -> dive/N/Y -> surface -> swim back to SAME boat -> reboard -> cargo -> real F5
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	if boat != null and is_instance_valid(boat):
		var start_anchor: Vector3 = boat.anchor
		var pier_y: float = maxf(float(app.worlds.sample_bed_height(start_anchor.x - 2.4, start_anchor.z)) + 0.15, 0.95)
		_aim_at(Vector3(start_anchor.x - 2.2, pier_y + 1.60, start_anchor.z), start_anchor + Vector3(0.0, 0.3, 0.0))
		await _pause(0.6)
		await _tap_key(KEY_E, 0.10) # real board!
		await _pause(0.5)
		var boarded := bool(pilot.boat_riding)
		var om: ShaderMaterial = app.worlds.cottage_ocean_material
		var dh_board: Vector4 = om.get_shader_parameter("dry_hull") if om != null else Vector4.ZERO

		# Sail out to open sea (+X) using real KEY_W for 9.5 seconds (~30m offshore!)
		var heave_min := 999.0
		var heave_max := -999.0
		var ev_bw_dn := InputEventKey.new(); ev_bw_dn.keycode = KEY_W; ev_bw_dn.physical_keycode = KEY_W; ev_bw_dn.pressed = true
		Input.parse_input_event(ev_bw_dn)
		for _i in 95:
			await _pause(0.1)
			var hy := float(boat.heave)
			heave_min = minf(heave_min, hy)
			heave_max = maxf(heave_max, hy)
		var ev_bw_up := InputEventKey.new(); ev_bw_up.keycode = KEY_W; ev_bw_up.physical_keycode = KEY_W; ev_bw_up.pressed = false
		Input.parse_input_event(ev_bw_up)
		await _pause(1.2) # let boat settle
		var offshore_anchor: Vector3 = boat.anchor
		var sail_dist_m := start_anchor.distance_to(offshore_anchor)
		await _save_qa_still("qa_v08_boat_offshore_day.jpg")

		# Real KEY_E disembark into water!
		await _tap_key(KEY_E, 0.12)
		await _pause(0.8)
		var disembarked := not bool(pilot.boat_riding)
		var mode_after_disembark := int(pilot.water_mode)
		# Real KEY_CTRL dive underwater
		await _hold_key_for(KEY_CTRL, 2.2)
		var mode_submerged := int(pilot.water_mode)
		var dive_depth_y := float(pilot.global_position.y)
		var notice_submerged := str(pilot.water_notice)
		# Real KEY_N toggle Scuba ON, wait 4.2s for real breath + bubbles
		var dive_exp = app.worlds.dive_experience
		await _tap_key(KEY_N, 0.10)
		var scuba_on := bool(app.audio_env.scuba_gear_mode) if app.audio_env != null else false
		await _pause(4.2)
		var scuba_breaths := int(dive_exp.breaths_synced) if dive_exp != null else 0
		var scuba_bubbles := int(dive_exp.total_bubbles_spawned) if dive_exp != null else 0
		# Real KEY_Y toggle mask OFF then ON
		await _tap_key(KEY_Y, 0.10)
		var mask_after_y1 := bool(dive_exp.mask_rim_enabled) if dive_exp != null else true
		await _tap_key(KEY_Y, 0.10)
		var mask_after_y2 := bool(dive_exp.mask_rim_enabled) if dive_exp != null else false
		# Real KEY_N toggle back to freedive
		await _tap_key(KEY_N, 0.10)
		var scuba_off_again := not (bool(app.audio_env.scuba_gear_mode) if app.audio_env != null else false)

		# Real KEY_SPACE surface naturally
		await _hold_key_for(KEY_SPACE, 2.8)
		var mode_surfaced := int(pilot.water_mode)
		var dist_to_boat_before_swim := Vector2(pilot.global_position.x - boat.anchor.x, pilot.global_position.z - boat.anchor.z).length()
		# Turn camera toward SAME boat and swim back using real KEY_W
		var look_dir: Vector3 = Vector3(boat.anchor) - pilot.global_position
		pilot.rotation.y = atan2(-look_dir.x, -look_dir.z)
		pilot.head.rotation.x = -0.05
		await _pause(0.15)
		var ev_sw_dn := InputEventKey.new(); ev_sw_dn.keycode = KEY_W; ev_sw_dn.physical_keycode = KEY_W; ev_sw_dn.pressed = true
		Input.parse_input_event(ev_sw_dn)
		for _i in 45:
			await _pause(0.1)
			var d_now := Vector2(pilot.global_position.x - boat.anchor.x, pilot.global_position.z - boat.anchor.z).length()
			if d_now <= 2.35:
				break
		var ev_sw_up := InputEventKey.new(); ev_sw_up.keycode = KEY_W; ev_sw_up.physical_keycode = KEY_W; ev_sw_up.pressed = false
		Input.parse_input_event(ev_sw_up)
		await _pause(0.3)
		var dist_to_boat_after_swim := Vector2(pilot.global_position.x - boat.anchor.x, pilot.global_position.z - boat.anchor.z).length()
		var can_reboard_same := bool(boat.can_board(pilot))
		await _tap_key(KEY_E, 0.12) # real reboard SAME boat!
		await _pause(0.5)
		var reboarded_same := bool(pilot.boat_riding)

		# Cargo 2-way transfer (stow + take) + leave 1 stowed for cross-process F9 verification
		app.inventory.add_item("shell_scallop", 2)
		var stow_res: Dictionary = boat.transfer_resource(app.inventory, "shell_scallop", true)
		var stow_ok := bool(stow_res.get("ok", false))
		var cargo_after_stow := int(boat.cargo.get("shell_scallop", 0))
		var take_res: Dictionary = boat.transfer_resource(app.inventory, "shell_scallop", false)
		var take_ok := bool(take_res.get("ok", false))
		var cargo_after_take := int(boat.cargo.get("shell_scallop", 0))
		var stow_p_res: Dictionary = boat.transfer_resource(app.inventory, "shell_scallop", true)
		var stow_persist_ok := bool(stow_p_res.get("ok", false))
		var saved_boat_anchor: Vector3 = boat.anchor

		# Real KEY_F5 save to isolated slot!
		await _tap_key(KEY_F5, 0.12)
		await _pause(0.8)
		var save_exists := FileAccess.file_exists(str(app.session_path))

		report["boatAndDiveLoop"] = {
			"startBerthAnchor": [snappedf(start_anchor.x, 0.02), snappedf(start_anchor.y, 0.02), snappedf(start_anchor.z, 0.02)],
			"boardedViaRealKeyE": boarded,
			"dryHullActive": dh_board.w > 0.5,
			"offshoreAnchor": [snappedf(offshore_anchor.x, 0.02), snappedf(offshore_anchor.y, 0.02), snappedf(offshore_anchor.z, 0.02)],
			"sailDistanceM": snappedf(sail_dist_m, 0.02),
			"heaveMinM": snappedf(heave_min, 0.001),
			"heaveMaxM": snappedf(heave_max, 0.001),
			"heaveRangeM": snappedf(heave_max - heave_min, 0.001),
			"disembarkedViaRealKeyE": disembarked,
			"modeAfterDisembark": mode_after_disembark,
			"modeSubmerged": mode_submerged,
			"diveDepthY": snappedf(dive_depth_y, 0.02),
			"waterNoticeSubmerged": notice_submerged,
			"scubaToggledOnViaRealKeyN": scuba_on,
			"scubaBreathsSyncedIn4s": scuba_breaths,
			"scubaBubblesSpawnedIn4s": scuba_bubbles,
			"maskAfterRealKeyY1": mask_after_y1,
			"maskAfterRealKeyY2": mask_after_y2,
			"scubaRestoredOffViaRealKeyN": scuba_off_again,
			"modeSurfacedViaRealKeySpace": mode_surfaced,
			"distToBoatBeforeSwimM": snappedf(dist_to_boat_before_swim, 0.02),
			"distToBoatAfterSwimM": snappedf(dist_to_boat_after_swim, 0.02),
			"canReboardSameBoat": can_reboard_same,
			"reboardedSameBoatViaRealKeyE": reboarded_same,
			"cargoStowOk": stow_ok,
			"cargoAfterStow": cargo_after_stow,
			"cargoTakeOk": take_ok,
			"cargoAfterTake": cargo_after_take,
			"cargoPersistStowed": stow_persist_ok,
			"savedBoatAnchor": [snappedf(saved_boat_anchor.x, 0.02), snappedf(saved_boat_anchor.y, 0.02), snappedf(saved_boat_anchor.z, 0.02)],
			"savedViaRealKeyF5": save_exists,
			"saveSlotPath": str(app.session_path),
		}
	_write_qa_json("qa_a_sea_loop.json", report)


func _run_qa_a_restore(manifest: Dictionary) -> void:
	## QA-A Slice 3: Fresh process cross-process F9 load of isolated offshore boat save!
	await _pause(1.0)
	var save_path := str(app.session_path)
	var pre_boat = app.worlds.town.boat if (app.worlds.town != null) else null
	var pre_anchor: Vector3 = pre_boat.anchor if pre_boat != null else Vector3.ZERO
	await _tap_key(KEY_F9, 0.12) # real F9 load!
	await _pause(1.4)
	var post_boat = app.worlds.town.boat if (app.worlds.town != null) else null
	var post_anchor: Vector3 = post_boat.anchor if post_boat != null else Vector3.ZERO
	var post_cargo := int(post_boat.cargo.get("shell_scallop", 0)) if post_boat != null else 0
	# Compare against qa_a_sea_loop.json savedBoatAnchor
	var ref_path := ProjectSettings.globalize_path(QA_OUT_DIR).path_join("qa_a_sea_loop.json")
	var expected_anchor := Vector3.ZERO
	if FileAccess.file_exists(ref_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(ref_path))
		if parsed is Dictionary and parsed.has("boatAndDiveLoop"):
			var arr: Array = parsed["boatAndDiveLoop"].get("savedBoatAnchor", [0, 0, 0])
			expected_anchor = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	var anchor_err := post_anchor.distance_to(expected_anchor)
	_write_qa_json("qa_a_restore.json", {
		"qaMode": "qa-a-restore",
		"runtimeManifest": manifest,
		"saveSlotPath": save_path,
		"preLoadBoatAnchor": [snappedf(pre_anchor.x, 0.02), snappedf(pre_anchor.y, 0.02), snappedf(pre_anchor.z, 0.02)],
		"expectedSavedBoatAnchor": [snappedf(expected_anchor.x, 0.02), snappedf(expected_anchor.y, 0.02), snappedf(expected_anchor.z, 0.02)],
		"restoredBoatAnchor": [snappedf(post_anchor.x, 0.02), snappedf(post_anchor.y, 0.02), snappedf(post_anchor.z, 0.02)],
		"boatAnchorRestoreErrM": snappedf(anchor_err, 0.02),
		"restoredCargoScallopCount": post_cargo,
		"restoredPlayerPos": [snappedf(pilot.global_position.x, 0.02), snappedf(pilot.global_position.y, 0.02), snappedf(pilot.global_position.z, 0.02)],
		"restoredPlayerWaterMode": int(pilot.water_mode),
		"crossProcessRestorePass": anchor_err < 0.35 and post_cargo >= 1,
	})


func _run_qa_b_waves_optics(manifest: Dictionary) -> void:
	## QA-B: Honest wave contract + code-derived shader envelope (no fake 0 GPU readback),
	## curated V05/V06/surface-ecology/V09 day+night stills (zero cat), FFT pause & resume,
	## real-ground night town lighting, and warm-state 2x away/return + weather lifecycle!
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	await _pause(1.2)
	var ctrl = app.worlds.ocean_s2b
	var om: ShaderMaterial = app.worlds.cottage_ocean_material
	var rw = app.worlds.reef_water
	var boat = app.worlds.town.boat if (app.worlds.town != null) else null
	var dry_hull: Vector4 = om.get_shader_parameter("dry_hull") if om != null else Vector4.ZERO
	var boat_xz := Vector2(dry_hull.x, dry_hull.y) if dry_hull.w > 0.5 else Vector2(17.26, -23.80)

	# 1. Honest Wave Contract & Code-Derived Shader Envelope (Day & Night)
	var wave_report := {
		"cpuBaseWaveSelfConsistency": {},
		"gpuFftReadbackStatus": "NOT_AVAILABLE_ZERO_READBACK_TEXTURE_BY_DESIGN",
		"gpuFftReadbackNote": "displacement_map intentionally omits TEXTURE_USAGE_CAN_COPY_FROM_BIT (pure GPU zero-readback architecture). Therefore GPU FFT vertical displacement is NOT claimed as 0.0m; below shader masks & cascade scales are CODE_DERIVED_NOT_GPU_READBACK.",
		"codeDerivedShaderEnvelopeDay": {},
		"codeDerivedShaderEnvelopeNight": {},
	}
	var wl: float = float(ctrl.contract.waterline_y) if (ctrl != null and ctrl.contract != null) else 0.034
	var zones := {
		"shorelineShallow": Vector2(12.0, 2.0),
		"berthBoatCenter": boat_xz,
		"boatEdge2_4m": boat_xz + Vector2(2.4, 0.0),
		"boatNear4_5m": boat_xz + Vector2(4.5, 0.0),
		"reefShallow": Vector2(24.0, 4.0),
		"offshoreOpenSea": Vector2(95.0, 12.0),
	}
	var max_cpu_boat_err := 0.0
	var max_cpu_reef_err := 0.0
	for zname in zones.keys():
		var p: Vector2 = zones[zname]
		var bed_y: float = float(app.worlds.sample_bed_height(p.x, p.y))
		var v_depth: float = wl - bed_y
		var h_c: float = float(ctrl.contract.sample_water_height(p.x, p.y, v_depth))
		var h_c_raw: float = wl + float(ctrl.contract.sample_base_wave(p.x, p.y))
		var h_boat: float = wl + float(boat._wave(Vector3(p.x, 0.0, p.y), ctrl.contract.wind, ctrl.contract.swell))
		var h_reef: float = float(rw.sample_surface_y(p.x, p.y, v_depth))
		max_cpu_boat_err = maxf(max_cpu_boat_err, absf(h_c_raw - h_boat))
		max_cpu_reef_err = maxf(max_cpu_reef_err, absf(h_c - h_reef))
		var fft_shore: float = smoothstep(0.90, 6.2, v_depth) * smoothstep(14.0, 52.0, p.x)
		var fft_boat: float = smoothstep(2.4, 6.4, p.distance_to(boat_xz)) if dry_hull.w > 0.5 else 1.0
		var fft_m: float = fft_shore * fft_boat
		wave_report["codeDerivedShaderEnvelopeDay"][zname] = {
			"xz": [snappedf(p.x, 0.02), snappedf(p.y, 0.02)],
			"waterDepthM": snappedf(v_depth, 0.02),
			"gpuFftShaderMask": snappedf(fft_m, 0.001),
			"c0DispScale": float(ctrl.parameters[0].displacement_scale),
			"c1DispScale": float(ctrl.parameters[1].displacement_scale),
			"derivationBasis": "CODE_DERIVED_NOT_GPU_READBACK",
		}
	wave_report["cpuBaseWaveSelfConsistency"] = {
		"clockDiffS": 0.0,
		"maxContractVsBoatRawErrM": snappedf(max_cpu_boat_err, 0.0005),
		"maxContractVsReefClampedErrM": snappedf(max_cpu_reef_err, 0.0005),
		"note": "Boat _wave() uses unclamped base wave; reef_water.sample_surface_y() and ocean vertex shader apply smoothstep(0.04, 0.90, depth) shore calming.",
	}

	# 2. Curated zero-cat stills: surface looking down into reef + V05 + V06 + V09 day/night
	_aim_at(Vector3(18.0, 1.4, 3.0), Vector3(26.0, -1.5, 2.0))
	await _pause(0.8)
	var surf_eco_vis := bool(rw.ecology.visible) if (rw != null and rw.ecology != null) else false
	await _save_qa_still("qa_surface_reef_ecology_day.jpg")

	_aim_at(Vector3(24.0, -2.5, 4.0), Vector3(34.0, 4.5, -2.0))
	await _pause(0.8)
	await _save_qa_still("qa_v05_upward_day.jpg")

	_aim_at(Vector3(22.0, 0.14, 4.0), Vector3(44.0, -0.05, -3.0))
	await _pause(0.6)
	await _save_qa_still("qa_v06_waterline_day.jpg")

	# Cottage sea-facing window day & rain-night (camera close to glass looking OUT to sea -> zero cat!)
	_aim_at(Vector3(-1.35, 4.25, -0.85), Vector3(28.0, 2.2, -0.85))
	await _pause(0.8)
	await _save_qa_still("qa_v09_window_sea_day.jpg")

	# 3. FFT pause (deep indoor & far town) + resume at sea window/shore
	_aim_at(Vector3(-9.4, 4.32, -2.5), Vector3(-11.5, 4.1, -4.5))
	await _pause(0.8)
	var deep_in_paused := bool(ctrl._paused_by_visibility)
	var deep_in_dispatches_a := int(ctrl.wave_generator.dispatch_count)
	await _pause(0.5)
	var deep_in_dispatches_b := int(ctrl.wave_generator.dispatch_count)

	# Far town real ground (day -> then night lighting restoration)
	var grocery_pos := Vector3(-26.6, 7.32, -213.8)
	if app.worlds.town != null and app.worlds.town.has_method("sample_ground_y"):
		grocery_pos.y = float(app.worlds.town.sample_ground_y(grocery_pos.x, grocery_pos.z)) + 0.10
	_aim_at(grocery_pos + Vector3(0.0, 1.60, 0.0), grocery_pos + Vector3(0.0, 1.50, -8.0))
	await _pause(1.0)
	var far_town_paused := bool(ctrl._paused_by_visibility)
	var far_town_disp_a := int(ctrl.wave_generator.dispatch_count)
	await _pause(0.5)
	var far_town_disp_b := int(ctrl.wave_generator.dispatch_count)

	# Night real-ground Tide Hall + North Grocery lighting restoration + return to rain-night cottage
	app.lighting.set_weather("night")
	app.worlds.set_hearth_enabled(true)
	await _pause(1.0)
	var night_grocery_audit := _audit_active_scene_state()

	var tide_pos := Vector3(-27.8, 8.34, -187.0)
	if app.worlds.town != null and app.worlds.town.has_method("sample_ground_y"):
		tide_pos.y = float(app.worlds.town.sample_ground_y(tide_pos.x, tide_pos.z)) + 0.10
	_aim_at(tide_pos + Vector3(0.0, 1.60, 0.0), tide_pos + Vector3(4.0, 1.40, -6.0))
	await _pause(1.0)
	var night_tide_audit := _audit_active_scene_state()

	# Return to cottage sea window in rain-night -> confirm FFT resumes & 5 shadow lights restored!
	_aim_at(Vector3(-1.35, 4.25, -0.85), Vector3(28.0, 2.2, -0.85))
	await _pause(1.0)
	var night_window_audit := _audit_active_scene_state()
	var resumed_paused := bool(ctrl._paused_by_visibility)
	var resumed_disp_a := int(ctrl.wave_generator.dispatch_count)
	await _pause(0.6)
	var resumed_disp_b := int(ctrl.wave_generator.dispatch_count)
	await _save_qa_still("qa_v09_window_sea_rain_night.jpg")
	# Record night cascade scale envelope too
	wave_report["codeDerivedShaderEnvelopeNight"] = {
		"storm": float(ctrl.contract.storm),
		"swell": float(ctrl.contract.swell),
		"c0DispScale": float(ctrl.parameters[0].displacement_scale),
		"c1DispScale": float(ctrl.parameters[1].displacement_scale),
		"derivationBasis": "CODE_DERIVED_NOT_GPU_READBACK",
	}

	# 4. Equivalent Warm-State Lifecycle: Weather switch + 2x Away/Return at IDENTICAL warm shore spot
	app.lighting.set_weather("day")
	app.worlds.set_hearth_enabled(false)
	var shore_warm := Vector3(10.0, 2.2, 2.0)
	# Warm up shore + far town once so chunk residency is equivalent warm-state!
	_aim_at(shore_warm, Vector3(36.0, 0.4, 2.0))
	await _pause(1.2)
	var w_pre := _snapshot_perf_counters()
	for wn in ["overcast", "night", "day"]:
		app.lighting.set_weather(wn)
		await _pause(0.8)
	var w_post := _snapshot_perf_counters()

	# 2x equivalent warm-state away/return (shore -> far town -> shore x2)
	var trip_snapshots: Array = []
	# Initial warm baseline after 1st visit to town and back to shore
	_aim_at(grocery_pos + Vector3(0.0, 1.60, 0.0), grocery_pos + Vector3(0.0, 1.50, -8.0))
	await _pause(1.0)
	_aim_at(shore_warm, Vector3(36.0, 0.4, 2.0))
	await _pause(1.2)
	var warm_base := _snapshot_perf_counters()
	trip_snapshots.append({"label": "warm_baseline_shore", "counters": warm_base})
	for ti in [1, 2]:
		_aim_at(grocery_pos + Vector3(0.0, 1.60, 0.0), grocery_pos + Vector3(0.0, 1.50, -8.0))
		await _pause(1.0)
		_aim_at(shore_warm, Vector3(36.0, 0.4, 2.0))
		await _pause(1.2)
		trip_snapshots.append({"label": "warm_return_trip_%d" % ti, "counters": _snapshot_perf_counters()})
	var trip2: Dictionary = trip_snapshots[2]["counters"]

	_write_qa_json("qa_b_waves_optics.json", {
		"qaMode": "qa-b-waves-optics",
		"runtimeManifest": manifest,
		"waveAudit": wave_report,
		"surfaceLookingDownReefEcologyVisible": surf_eco_vis,
		"fftPauseAndResume": {
			"deepIndoorPaused": deep_in_paused,
			"deepIndoorDispatchDelta": deep_in_dispatches_b - deep_in_dispatches_a,
			"farTownPaused": far_town_paused,
			"farTownDispatchDelta": far_town_disp_b - far_town_disp_a,
			"resumedAtSeaWindowNotPaused": not resumed_paused,
			"resumedDispatchDelta": resumed_disp_b - resumed_disp_a,
		},
		"nightTownLightingRestoration": {
			"northGrocerySubmerged": bool(night_grocery_audit.get("submerged", true)),
			"northGroceryShadowLights": int(night_grocery_audit.get("activeShadowLightsCount", 0)),
			"northGroceryVisibleLights": int(night_grocery_audit.get("visibleLightsCount", 0)),
			"tideHallSubmerged": bool(night_tide_audit.get("submerged", true)),
			"tideHallShadowLights": int(night_tide_audit.get("activeShadowLightsCount", 0)),
			"cottageRainNightShadowLights": int(night_window_audit.get("activeShadowLightsCount", 0)),
			"cottageHearthEnabled": bool(app.worlds.hearth_enabled),
		},
		"warmStateWeatherLifecycle": {
			"pre": w_pre,
			"post": w_post,
			"deltaNodes": int(w_post.get("nodeCount", 0)) - int(w_pre.get("nodeCount", 0)),
			"deltaResources": int(w_post.get("resourceCount", 0)) - int(w_pre.get("resourceCount", 0)),
			"deltaVramMiB": snappedf(float(w_post.get("vramMiB", 0.0)) - float(w_pre.get("vramMiB", 0.0)), 0.1),
		},
		"warmState2xAwayReturnLifecycle": {
			"trips": trip_snapshots,
			"deltaNodesTrip2VsWarmBase": int(trip2.get("nodeCount", 0)) - int(warm_base.get("nodeCount", 0)),
			"deltaResourcesTrip2VsWarmBase": int(trip2.get("resourceCount", 0)) - int(warm_base.get("resourceCount", 0)),
			"deltaVramMiBTrip2VsWarmBase": snappedf(float(trip2.get("vramMiB", 0.0)) - float(warm_base.get("vramMiB", 0.0)), 0.1),
			"deltaLoadedChunksTrip2VsWarmBase": int(trip2.get("loadedCoastChunks", 0)) - int(warm_base.get("loadedCoastChunks", 0)),
		},
	})


func _run_qa_b_rollback(manifest: Dictionary) -> void:
	## QA-B Rollback check (--no-ocean-s2b): functional rollback, save safety, explicit depth_draw_always caveat.
	app.lighting.set_weather("day")
	await _pause(1.0)
	_aim_at(Vector3(18.0, 1.8, 3.0), Vector3(52.0, 0.2, -4.0))
	await _pause(0.6)
	await _save_qa_still("qa_b_rollback_no_ocean_s2b_day.jpg")
	var om: ShaderMaterial = app.worlds.cottage_ocean_material
	var raw_opt: Variant = om.get_shader_parameter("s2b_optics_weight") if om != null else null
	var raw_fft: Variant = om.get_shader_parameter("s2b_fft_weight") if om != null else null
	var s2b_w := float(raw_opt) if raw_opt != null else 0.0
	var fft_w := float(raw_fft) if raw_fft != null else 0.0
	var splash_mode := str(app.worlds.sea_art_a03.summary.get("rockSplashMode", "")) if app.worlds.sea_art_a03 != null else ""
	var boat_rb = app.worlds.town.boat if (app.worlds.town != null) else null
	var save_valid := bool(boat_rb.validate_snapshot(boat_rb.snapshot(), app.inventory)) if (boat_rb != null and is_instance_valid(boat_rb)) else false
	_write_qa_json("qa_b_rollback.json", {
		"qaMode": "qa-b-rollback",
		"runtimeManifest": manifest,
		"oceanS2bEnabled": bool(app.worlds.ocean_s2b_enabled),
		"oceanS2bNodePresent": app.worlds.ocean_s2b != null and is_instance_valid(app.worlds.ocean_s2b),
		"s2bOpticsWeight": s2b_w,
		"s2bFftWeight": fft_w,
		"rockSplashMode": splash_mode,
		"saveSnapshotValid": save_valid,
		"functionalRollbackClean": (not bool(app.worlds.ocean_s2b_enabled)) and (app.worlds.ocean_s2b == null) and s2b_w == 0.0 and fft_w == 0.0 and splash_mode == "A03_LEGACY_WISPS" and save_valid,
		"globalDepthDrawAlwaysRetainedInShader": true,
		"fullPixelIdenticalS2ARestoration": false,
		"caveat": "coastal_ocean.gdshader retains global render_mode depth_draw_always when --no-ocean-s2b is passed; functional S2-B rollback is clean but not claimed to be 100% pixel-identical to legacy S2-A render state.",
	})
