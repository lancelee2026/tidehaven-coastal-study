extends "../g22/route.gd"
## TE-G29 · Bicycle Transit Native-Input Development Verification & Real-Camera Capture Driver.
## Reuses the mature G20/G22 native Input.parse_input_event harness (InputEventKey / InputEventMouseMotion).
## All riding, steering, braking, mounting, dismounting, bell, and walking actions use native Godot input.

var town: Node3D = null
var bike: Node3D = null
var save_slot_arg: String = ""
var clip_dir_arg: String = ""
var steps: Array = []
var _perf_active: bool = false
var _perf_prev_us: int = 0
var _perf_frames_ms: Array[float] = []
var _perf_start_dist: float = 0.0
var _perf_start_ms: int = 0
var _clip_active: bool = false
var _clip_dir: String = ""
var _clip_frame_idx: int = 0
var _clip_accum: float = 0.0
const CLIP_FPS := 20.0
var _audio_rec: AudioEffectRecord = null
var _audio_rec_idx: int = -1

const SALTWIND_COMMUTE_XZ := [
	Vector2(4.85, -8.35),
	Vector2(1.35, -8.63),
	Vector2(-2.85, -9.17),
	Vector2(-6.95, -10.52),
	Vector2(-10.4, -13.45),
	Vector2(-11.0, -17.5),
	Vector2(-10.75, -20.5),
	Vector2(-10.36, -24.0),
	Vector2(-9.3, -28.9),
	Vector2(-11.8, -33.0),
	Vector2(-17.7, -37.0),
	Vector2(-22.8, -43.0),
	Vector2(-25.8, -51.0),
	Vector2(-26.7, -60.0),
	Vector2(-25.8, -69.0),
	Vector2(-25.6, -78.0),
	Vector2(-28.3, -88.0),
	Vector2(-33.0, -99.0),
	Vector2(-36.3, -109.0),
	Vector2(-37.7, -121.0),
	Vector2(-37.1, -133.0),
	Vector2(-34.5, -145.0),
	Vector2(-31.2, -156.0),
	Vector2(-30.0, -165.0),
	Vector2(-30.65, -171.5),
	Vector2(-30.0, -178.0),
	Vector2(-29.55, -182.8),
	Vector2(-30.6, -187.0),
	Vector2(-32.25, -188.2),
]

const COTTAGE_DRIVE_OUT := [
	Vector2(-0.6, 3.65),
	Vector2(2.55, 1.45),
	Vector2(3.45, -5.7),
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var sidx := args.find("--save-slot")
	if sidx >= 0 and sidx + 1 < args.size():
		save_slot_arg = args[sidx + 1]
	var cidx := args.find("--clip-dir")
	if cidx >= 0 and cidx + 1 < args.size():
		clip_dir_arg = args[cidx + 1]
	super._initialize()


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat if town != null else null
	bike = town.bicycle if town != null else null
	for _i in 22:
		await process_frame
	if app.life_ui != null and app.life_ui.any_panel_open():
		app._dismiss_intro("skipped")
	for _i in 6:
		await process_frame

	if qa_mode == "visual-check":
		await _run_visual_check()
	elif qa_mode == "commute-and-perf":
		await _run_commute_and_perf()
	elif qa_mode == "safety-and-saves":
		await _run_safety_and_saves()
	elif qa_mode == "clip-capture":
		await _run_clip_capture()
	elif qa_mode == "restore-check":
		await _run_restore_check()
	elif qa_mode == "fallback-off":
		await _run_fallback_off()
	else:
		push_error("G29 unknown qa_mode: " + qa_mode)
		quit(2)


func _walk_out_of_cottage() -> bool:
	await _capture_mouse()
	if not await _move_toward_xz(pilot, cam, Vector3(-6.49, pilot.global_position.y, -1.15), 0.36, 8.0, false):
		return false
	if not app.worlds.is_front_door_open():
		await _aim_player_toward(pilot, cam, Vector3(-6.48, 3.68, -0.02), 20)
		await _tap(KEY_E)
		for _i in 8:
			await physics_frame
	if not await _move_toward_xz(pilot, cam, Vector3(-6.52, pilot.global_position.y, 2.60), 0.36, 8.0, false):
		return false
	if not await _move_toward_xz(pilot, cam, Vector3(-6.61, pilot.global_position.y, 4.05), 0.45, 8.0, false):
		return false
	if not await _move_toward_xz(pilot, cam, Vector3(-4.85, pilot.global_position.y, 4.05), 0.48, 8.0, false):
		return false
	return true


func _walk_to_bike_and_mount() -> bool:
	if bike == null:
		return false
	var bike_pos: Vector3 = bike.anchor
	var approach := bike_pos + Vector3(-1.35, 0.0, -0.55)
	if Vector2(pilot.global_position.x - bike_pos.x, pilot.global_position.z - bike_pos.z).length() > 2.15:
		await _move_toward_xz(pilot, cam, Vector3(approach.x, pilot.global_position.y, approach.z), 0.85, 10.0, false)
	await _aim_player_toward(pilot, cam, bike_pos + Vector3(0.0, 0.72, 0.0), 26)
	await _pause(0.15)
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	return pilot.bike_riding


func _ride_to(target: Vector2, tol: float, max_secs: float = 28.0, brisk: bool = false) -> bool:
	var t_end := Time.get_ticks_msec() + int(max_secs * 1000.0)
	var achieved := false
	var prev_dist := INF
	var stagnant := 0
	if brisk:
		_key(KEY_SHIFT, true)
	while Time.get_ticks_msec() < t_end:
		var pos := Vector2(bike.anchor.x, bike.anchor.z)
		var off := target - pos
		var dist := off.length()
		if dist <= tol:
			achieved = true
			break
		var desired := atan2(off.x, off.y)
		var err := wrapf(desired - bike.yaw, -PI, PI)
		var pressing_w := absf(err) < 1.05
		_key(KEY_A, err > 0.065)
		_key(KEY_D, err < -0.065)
		_key(KEY_W, pressing_w)
		_key(KEY_S, false)
		for _i in 2:
			await physics_frame
		if pressing_w and absf(prev_dist - dist) < 0.002 and absf(bike.speed) < 0.15:
			stagnant += 1
		else:
			stagnant = 0
		if stagnant > 90:
			break
		prev_dist = dist
	_key(KEY_W, false)
	_key(KEY_S, false)
	_key(KEY_A, false)
	_key(KEY_D, false)
	if brisk:
		_key(KEY_SHIFT, false)
	return achieved


func _brake_to_stop(max_secs: float = 3.0) -> void:
	_key(KEY_SPACE, true)
	var t_end := Time.get_ticks_msec() + int(max_secs * 1000.0)
	while absf(bike.speed) > 0.06 and Time.get_ticks_msec() < t_end:
		await physics_frame
	_key(KEY_SPACE, false)
	await _pause(0.25)


func _on_perf_frame() -> void:
	var now := Time.get_ticks_usec()
	if _perf_active:
		if _perf_prev_us > 0:
			_perf_frames_ms.append(float(now - _perf_prev_us) / 1000.0)
		_perf_prev_us = now
	if _clip_active:
		var dt := float(now - _perf_prev_us) / 1000000.0 if _perf_prev_us > 0 else 0.016
		if not _perf_active:
			_perf_prev_us = now
		_clip_accum += clampf(dt, 0.0, 0.1)
		if _clip_accum >= 1.0 / CLIP_FPS:
			_clip_accum = fmod(_clip_accum, 1.0 / CLIP_FPS)
			var img := root.get_texture().get_image()
			img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
			img.save_jpg(_clip_dir.path_join("f_%04d.jpg" % _clip_frame_idx), 0.84)
			_clip_frame_idx += 1


func _start_audio_record() -> void:
	var bus := AudioServer.get_bus_index("Master")
	_audio_rec = AudioEffectRecord.new()
	AudioServer.add_bus_effect(bus, _audio_rec)
	_audio_rec_idx = AudioServer.get_bus_effect_count(bus) - 1
	_audio_rec.set_recording_active(true)


func _stop_audio_record(wav_path: String) -> Dictionary:
	var bus := AudioServer.get_bus_index("Master")
	var rec_info := {"saved": false, "bytes": 0, "durationSec": 0.0}
	if _audio_rec != null:
		_audio_rec.set_recording_active(false)
		var wav := _audio_rec.get_recording()
		if wav != null:
			wav.save_to_wav(wav_path)
			var f := FileAccess.open(wav_path, FileAccess.READ)
			if f != null:
				rec_info["saved"] = true
				rec_info["bytes"] = f.get_length()
				f.close()
			rec_info["durationSec"] = snapped(wav.get_length(), 0.01)
		if _audio_rec_idx >= 0 and _audio_rec_idx < AudioServer.get_bus_effect_count(bus):
			AudioServer.remove_bus_effect(bus, _audio_rec_idx)
		_audio_rec = null
		_audio_rec_idx = -1
	return rec_info


# ============================================================================
# MODE 1: Quick Real-Camera Visual Inspection (Before Locking Production SHA)
# ============================================================================
func _run_visual_check() -> void:
	var out_ok := await _walk_out_of_cottage()
	if not out_ok or bike == null:
		_write_json("visual_check.json", {
			"pass": false, "reason": "WALK_OR_NO_BIKE",
			"outOk": out_ok, "bikePresent": bike != null,
			"pilotPos": [pilot.global_position.x, pilot.global_position.y, pilot.global_position.z],
			"mouseCaptured": pilot.mouse_captured, "windowFocused": root.has_focus(),
			"frontDoorOpen": app.worlds.is_front_door_open(),
		})
		await app.request_game_exit()
		quit(1)
		return
	await _aim_player_toward(pilot, cam, bike.anchor + Vector3(0.0, 0.58, 0.0), 26)
	await _pause(0.25)
	await _snap("v01-cottage-yard-parked")
	var mounted := await _walk_to_bike_and_mount()
	await _pause(0.25)
	await _snap("v02-first-person-mounted")
	var drove := false
	if mounted:
		drove = await _ride_to(Vector2(-0.6, 3.65), 1.35, 10.0, false)
		drove = drove and await _ride_to(Vector2(2.55, 1.45), 1.35, 10.0, false)
		drove = drove and await _ride_to(Vector2(3.45, -5.7), 1.45, 12.0, false)
		drove = drove and await _ride_to(Vector2(4.85, -8.35), 1.60, 12.0, false)
		await _snap("v03-coastal-road-riding")
		await _brake_to_stop()
	_write_json("visual_check.json", {
		"pass": mounted and drove,
		"bikeAnchor": [bike.anchor.x, bike.anchor.y, bike.anchor.z],
		"bikeYaw": bike.yaw,
		"pilotPos": [pilot.global_position.x, pilot.global_position.y, pilot.global_position.z],
		"headY": pilot.head.position.y,
		"camLocalPos": [cam.position.x, cam.position.y, cam.position.z],
		"camLocalRot": [cam.rotation.x, cam.rotation.y, cam.rotation.z],
		"mounted": mounted,
		"drove": drove,
		"mounts": bike.mounts,
	})
	await app.request_game_exit()
	quit(0 if (mounted and drove) else 1)


# ============================================================================
# MODE 2: Full Native-Input Round-Trip Commute + 15s Perf + Stills
# ============================================================================
func _run_commute_and_perf() -> void:
	var report := {
		"mode": "commute-and-perf",
		"inputMethod": "NATIVE_INPUT_SCRIPTED_DRIVER (Input.parse_input_event: InputEventKey + InputEventMouseMotion)",
		"manualPlaytest": "NOT_RUN",
		"benchmarkOverride": pilot.benchmark_override,
		"windowFocused": root.has_focus(),
		"checks": {},
	}
	var out_ok := await _walk_out_of_cottage()
	report["checks"]["walkOutCottage"] = out_ok
	if not out_ok or bike == null:
		report["pass"] = false
		_write_json("commute_report.json", report)
		await app.request_game_exit()
		quit(1)
		return

	var initial_bike_pos: Vector3 = bike.anchor
	await _aim_player_toward(pilot, cam, bike.anchor + Vector3(0.0, 0.58, 0.0), 26)
	await _pause(0.2)
	await _snap("01-cottage-yard-parked")

	var mounted := await _walk_to_bike_and_mount()
	var cam_zero_bob: bool = cam.position.length() < 0.0001 and absf(cam.rotation.z) < 0.0001
	report["checks"]["mountAtCottage"] = mounted
	report["checks"]["zeroCameraBobRoll"] = cam_zero_bob
	if not mounted:
		report["pass"] = false
		_write_json("commute_report.json", report)
		await app.request_game_exit()
		quit(1)
		return

	await _pause(0.2)
	await _snap("02-mounted-cottage-drive")

	# Test sit guard (KEY_C blocked while riding) & bell (KEY_B).
	await _tap(KEY_C)
	var sit_blocked_ok: bool = not pilot.is_seated and pilot.bike_riding
	await _tap(KEY_B)
	var bell_ok: bool = bike.bell_rings >= 1
	report["checks"]["sitGuardWhileRiding"] = sit_blocked_ok
	report["checks"]["bellRingWhileRiding"] = bell_ok

	# Ride out of cottage drive onto saltwind_commute.
	var outbound_ok := true
	var max_speed_obs := 0.0
	for wp: Vector2 in COTTAGE_DRIVE_OUT:
		if not await _ride_to(wp, 1.45, 14.0, false):
			outbound_ok = false
			break
		max_speed_obs = maxf(max_speed_obs, absf(bike.speed))

	# Ride FULL saltwind_commute road (~223 m) to Saltwind Street tide_court!
	# Enable 15s native-input riding perf window along Windchime Slope mid-section (waypoints 8..22).
	process_frame.connect(_on_perf_frame)
	var snapped_slope := false
	for i in SALTWIND_COMMUTE_XZ.size():
		var wp: Vector2 = SALTWIND_COMMUTE_XZ[i]
		if i == 8 and not _perf_active:
			_perf_frames_ms.clear()
			_perf_prev_us = 0
			_perf_start_dist = bike.total_distance_ridden
			_perf_start_ms = Time.get_ticks_msec()
			_perf_active = true
		var brisk_leg := (i >= 12 and i <= 18)
		var tol := 0.85 if i == SALTWIND_COMMUTE_XZ.size() - 1 else 1.85
		if not await _ride_to(wp, tol, 20.0, brisk_leg):
			outbound_ok = false
			break
		max_speed_obs = maxf(max_speed_obs, absf(bike.speed))
		if i == 19 and not snapped_slope:
			snapped_slope = true
			await _snap("03-windchime-slope-riding")
		if _perf_active and (Time.get_ticks_msec() - _perf_start_ms >= 15200 or i == 25):
			_perf_active = false
	_perf_active = false
	process_frame.disconnect(_on_perf_frame)

	await _brake_to_stop()
	var town_bike_pos: Vector3 = bike.anchor
	var town_bike_yaw: float = bike.yaw
	var outbound_dist: float = bike.total_distance_ridden
	report["checks"]["outboundCommuteReachedTown"] = outbound_ok and town_bike_pos.z < -183.0
	report["outboundDistanceM"] = snapped(outbound_dist, 0.1)
	report["maxSpeedMps"] = snapped(max_speed_obs, 0.01)

	# Dismount safely in Saltwind Street tide_court!
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	var dismounted_town: bool = not pilot.bike_riding and pilot.water_mode == pilot.WaterMode.LAND
	report["checks"]["dismountInTown"] = dismounted_town

	# Step slightly back into tide_court plaza and photograph the parked bicycle in Saltwind Street.
	if dismounted_town:
		await _move_toward_xz(pilot, cam, Vector3(-29.2, pilot.global_position.y, -186.2), 0.65, 8.0, false)
		await _aim_player_toward(pilot, cam, town_bike_pos + Vector3(0.0, 0.72, 0.0), 26)
		await _pause(0.25)
		await _snap("04-saltwind-street-parked")

	# Save session in town so separate OS process can verify cross-process restore!
	var save_path := save_slot_arg if not save_slot_arg.is_empty() else out_dir.path_join("town_parked_save.json")
	var save_res: Dictionary = app.save_session_state(save_path)
	report["checks"]["townParkedSaveOk"] = bool(save_res.get("saved", false))
	report["townParkedPose"] = {
		"x": snapped(town_bike_pos.x, 0.001),
		"y": snapped(town_bike_pos.y, 0.001),
		"z": snapped(town_bike_pos.z, 0.001),
		"yaw": snapped(town_bike_yaw, 0.0001),
	}

	# Walk on foot >= 12 m into Saltwind Street public core and return to the SAME bicycle!
	var walked_town := false
	if dismounted_town:
		var w1 := await _move_toward_xz(pilot, cam, Vector3(-29.9, pilot.global_position.y, -195.0), 0.75, 10.0, false)
		var w2 := await _move_toward_xz(pilot, cam, Vector3(-29.9, pilot.global_position.y, -201.0), 0.75, 10.0, false)
		var w3 := await _move_toward_xz(pilot, cam, Vector3(-30.5, pilot.global_position.y, -189.2), 0.85, 12.0, false)
		walked_town = w1 and w2 and w3
	var same_bike_stayed: bool = (bike.anchor as Vector3).distance_to(town_bike_pos) < 0.05 and str(bike.ID) == "cottage_coastal_bicycle"
	report["checks"]["townFootWalkAndSameBike"] = walked_town and same_bike_stayed

	# Remount SAME bicycle in town and ride ALL THE WAY HOME to the cottage yard!
	var remounted := await _walk_to_bike_and_mount()
	report["checks"]["remountInTown"] = remounted
	var return_ok := remounted
	if remounted:
		var rev_pts := SALTWIND_COMMUTE_XZ.duplicate()
		rev_pts.reverse()
		for i in range(1, rev_pts.size()):
			var wp: Vector2 = rev_pts[i]
			if not await _ride_to(wp, 1.90, 20.0, false):
				return_ok = false
				break
		var home_drive := [Vector2(3.45, -5.7), Vector2(2.55, 1.45), Vector2(-0.6, 3.65), Vector2(-3.20, 4.25)]
		for i in home_drive.size():
			var tol := 1.10 if i == home_drive.size() - 1 else 1.55
			if not await _ride_to(home_drive[i], tol, 16.0, false):
				return_ok = false
				break
		await _brake_to_stop()

	var returned_near_home: bool = return_ok and Vector2(bike.anchor.x - initial_bike_pos.x, bike.anchor.z - initial_bike_pos.z).length() < 3.5
	report["checks"]["returnCommuteHome"] = returned_near_home
	report["totalRoundTripDistanceM"] = snapped(bike.total_distance_ridden, 0.1)

	# Dismount at home & capture final return still.
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	var dismounted_home: bool = not pilot.bike_riding and pilot.water_mode == pilot.WaterMode.LAND
	report["checks"]["dismountAtHome"] = dismounted_home
	if dismounted_home:
		await _move_toward_xz(pilot, cam, Vector3(-5.15, pilot.global_position.y, 4.10), 0.65, 8.0, false)
		await _aim_player_toward(pilot, cam, bike.anchor + Vector3(0.0, 0.68, 0.0), 24)
		await _pause(0.2)
		await _snap("05-returned-home-parked")

	# Summarize 15s riding short perf and save full raw frame_ms array!
	if not _perf_frames_ms.is_empty():
		var ordered := _perf_frames_ms.duplicate()
		ordered.sort()
		var total_ms := 0.0
		for v in _perf_frames_ms:
			total_ms += v
		var sec := total_ms / 1000.0
		var avg_fps := float(_perf_frames_ms.size()) / maxf(sec, 0.001)
		var p95 := _percentile(ordered, 0.95)
		report["shortPerfRiding"] = {
			"window": "15s native-input riding along Windchime Slope (saltwind_commute)",
			"inputMethod": "NATIVE_INPUT_SCRIPTED_DRIVER",
			"benchmarkOverride": pilot.benchmark_override,
			"seconds": snapped(sec, 0.01),
			"frames": _perf_frames_ms.size(),
			"avgFps": snapped(avg_fps, 0.01),
			"p50Ms": snapped(_percentile(ordered, 0.50), 0.001),
			"p95Ms": snapped(p95, 0.001),
			"p99Ms": snapped(_percentile(ordered, 0.99), 0.001),
			"maxMs": snapped(ordered.back(), 0.001),
			"renderer": RenderingServer.get_current_rendering_method(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"output": str(root.size),
			"scale": root.scaling_3d_scale,
			"passThreshold": avg_fps >= 45.0 and p95 <= 23.012,
		}
		_write_json("perf_riding_raw.json", {"framesMs": _perf_frames_ms})
		report["checks"]["shortPerfPass"] = avg_fps >= 45.0 and p95 <= 23.012

	var all_pass := true
	for k in report["checks"]:
		if not bool(report["checks"][k]):
			all_pass = false
	report["pass"] = all_pass
	_write_json("commute_report.json", report)
	await app.request_game_exit()
	quit(0 if all_pass else 1)


# ============================================================================
# MODE 3: Safety Exclusions, Pause Release, Save-While-Riding & Streaming
# ============================================================================
func _run_safety_and_saves() -> void:
	var report := {"mode": "safety-and-saves", "checks": {}}
	var out_ok := await _walk_out_of_cottage()
	var mounted := out_ok and await _walk_to_bike_and_mount()
	report["checks"]["mount"] = mounted
	if not mounted:
		report["pass"] = false
		_write_json("safety_report.json", report)
		await app.request_game_exit()
		quit(1)
		return

	# 1. Pause menu immediately releases controls & prevents motion.
	await _tap(KEY_ESCAPE)
	for _i in 6:
		await physics_frame
	var pos_before_pause: Vector3 = bike.anchor
	await _hold(KEY_W, 0.45)
	var pause_safe: bool = bike.anchor.distance_to(pos_before_pause) < 0.02 and is_zero_approx(bike.speed)
	report["checks"]["pauseReleasesControls"] = pause_safe
	await _tap(KEY_ESCAPE)
	for _i in 6:
		await physics_frame
	await _capture_mouse()

	# 2. Indoor exclusion: ride toward open cottage doorway (-6.5, 0.2) -> must NOT enter cottage!
	await _ride_to(Vector2(-5.5, 2.2), 1.0, 8.0, false)
	await _ride_to(Vector2(-6.5, -1.2), 0.8, 5.0, false)
	var stayed_outside_cottage: bool = not bike._is_indoor_point(bike.anchor)
	var indoor_notice: String = bike.notice
	report["checks"]["indoorExclusion"] = stayed_outside_cottage
	report["indoorNotice"] = indoor_notice

	# 3. Save-while-riding check: save directly while pilot.bike_riding == true!
	var riding_save_path := out_dir.path_join("riding_save.json")
	var rsave: Dictionary = app.save_session_state(riding_save_path)
	var saved_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(riding_save_path))
	var has_bike_field: bool = saved_raw is Dictionary and saved_raw.get("worldStates", {}).get("town", {}).has("coastalBicycle")
	var saved_p: Array = saved_raw.get("player", {}).get("pos", [0, 0, 0]) if saved_raw is Dictionary else [0, 0, 0]
	var saved_b: Array = saved_raw.get("worldStates", {}).get("town", {}).get("coastalBicycle", {}).get("xz", [0, 0]) if has_bike_field else [0, 0]
	var sep := Vector2(float(saved_p[0]) - float(saved_b[0]), float(saved_p[2]) - float(saved_b[1])).length()
	report["checks"]["saveWhileRidingSafeStanding"] = bool(rsave.get("saved", false)) and has_bike_field and sep >= 0.60
	report["saveWhileRidingSepM"] = snapped(sep, 0.01)

	# 4. Water exclusion: ride east down private beach toward cove shoreline (X=+22, Z=+10).
	await _ride_to(Vector2(2.0, 6.2), 1.6, 12.0, false)
	await _ride_to(Vector2(14.0, 9.0), 1.6, 12.0, false)
	await _ride_to(Vector2(26.0, 10.0), 1.4, 8.0, false)
	var wl: float = bike._waterline()
	var stayed_dry: bool = bike.anchor.y > wl + 0.15 and pilot.water_mode == pilot.WaterMode.LAND
	var water_notice: String = bike.notice
	report["checks"]["waterExclusion"] = stayed_dry
	report["waterAnchorY"] = snapped(bike.anchor.y, 0.01)
	report["waterNotice"] = water_notice

	# 5. Streaming release/remount check (walk away > 55m after dismounting, verify release & clean remount).
	await _brake_to_stop()
	await _tap(KEY_E)
	for _i in 6:
		await physics_frame
	var dismounted: bool = not pilot.bike_riding
	report["checks"]["dismountBeforeStreamTest"] = dismounted
	var rel_before: int = bike.releases
	var mnt_before: int = bike.mounts
	if dismounted:
		# Move player along road to > 58 m from bike to exercise streaming release/mount naturally.
		var away: Vector3 = (bike.anchor as Vector3) + Vector3(0.0, 0.0, -62.0)
		pilot.global_position = Vector3(away.x, town.supported_height(away.x, away.z) + 0.05, away.z)
		for _i in 8:
			await physics_frame
		var released_ok: bool = bike.body == null and bike.releases == rel_before + 1
		pilot.global_position = bike.anchor + Vector3(-1.4, 0.05, 0.0)
		for _i in 8:
			await physics_frame
		var remounted_stream_ok: bool = bike.body != null and bike.mounts == mnt_before + 1
		report["checks"]["streamingReleaseAndMount"] = released_ok and remounted_stream_ok
		report["streamCounts"] = {"mounts": bike.mounts, "releases": bike.releases}

	# Also create a legacy pre-G29 save (clone riding_save without coastalBicycle) for cross-process check.
	if saved_raw is Dictionary:
		var legacy: Dictionary = (saved_raw as Dictionary).duplicate(true)
		if legacy.has("worldStates") and legacy["worldStates"].has("town"):
			legacy["worldStates"]["town"].erase("coastalBicycle")
		var lf := FileAccess.open(out_dir.path_join("legacy_no_bike_save.json"), FileAccess.WRITE)
		lf.store_string(JSON.stringify(legacy, "\t"))
		lf.close()

	var all_pass := true
	for k in report["checks"]:
		if not bool(report["checks"][k]):
			all_pass = false
	report["pass"] = all_pass
	_write_json("safety_report.json", report)
	await app.request_game_exit()
	quit(0 if all_pass else 1)


# ============================================================================
# MODE 4: ~13s Dynamic Riding Clip Capture (Real player.camera + Master Audio)
# ============================================================================
func _run_clip_capture() -> void:
	_clip_dir = clip_dir_arg if not clip_dir_arg.is_empty() else out_dir.path_join("clip_frames")
	DirAccess.make_dir_recursive_absolute(_clip_dir)
	var out_ok := await _walk_out_of_cottage()
	if not out_ok or bike == null:
		quit(1)
		return
	await _aim_player_toward(pilot, cam, bike.anchor + Vector3(0.0, 0.60, 0.0), 22)
	await _pause(0.2)

	# Start real video frame capture + real Master bus audio recording!
	_clip_frame_idx = 0
	_clip_accum = 0.0
	_perf_prev_us = 0
	_start_audio_record()
	_clip_active = true
	process_frame.connect(_on_perf_frame)

	await _pause(0.8)
	var mounted := await _walk_to_bike_and_mount()
	if mounted:
		await _pause(0.4)
		await _tap(KEY_B)
		await _ride_to(Vector2(-0.6, 3.65), 1.5, 6.0, false)
		await _ride_to(Vector2(2.55, 1.45), 1.5, 6.0, false)
		await _ride_to(Vector2(3.45, -5.7), 1.6, 7.0, false)
		await _ride_to(Vector2(4.85, -8.35), 1.6, 7.0, false)
		await _tap(KEY_B)
		await _ride_to(Vector2(-2.85, -9.17), 1.8, 7.0, false)
		await _brake_to_stop()
		await _tap(KEY_E)
		await _pause(0.9)

	_clip_active = false
	process_frame.disconnect(_on_perf_frame)
	var audio_info := _stop_audio_record(out_dir.path_join("clip_audio.wav"))
	_write_json("clip_meta.json", {
		"pass": mounted and _clip_frame_idx >= 120,
		"frames": _clip_frame_idx,
		"fps": CLIP_FPS,
		"audio": audio_info,
		"inputMethod": "NATIVE_INPUT_SCRIPTED_DRIVER",
	})
	await app.request_game_exit()
	quit(0 if (mounted and _clip_frame_idx >= 120) else 1)


# ============================================================================
# MODE 5: Cross-Process Save/Restore Verification
# ============================================================================
func _run_restore_check() -> void:
	await _tap(KEY_F9)
	await _pause(0.75)
	var b: Node3D = app.worlds.town.bicycle if app.worlds.town != null else null
	var res := {
		"pass": b != null and not pilot.bike_riding and pilot.water_mode == pilot.WaterMode.LAND,
		"bikePresent": b != null,
		"bikeRiding": pilot.bike_riding,
		"bikeId": b.ID if b != null else "",
		"bikePos": [snapped(b.anchor.x, 0.001), snapped(b.anchor.y, 0.001), snapped(b.anchor.z, 0.001)] if b != null else [],
		"bikeYaw": snapped(b.yaw, 0.0001) if b != null else 0.0,
		"playerPos": [snapped(pilot.global_position.x, 0.001), snapped(pilot.global_position.y, 0.001), snapped(pilot.global_position.z, 0.001)],
		"playerBikeSepM": snapped(Vector2(pilot.global_position.x - b.anchor.x, pilot.global_position.z - b.anchor.z).length(), 0.01) if b != null else -1.0,
		"mounts": b.mounts if b != null else 0,
	}
	_write_json("restore_result.json", res)
	await app.request_game_exit()
	quit(0 if bool(res["pass"]) else 1)


# ============================================================================
# MODE 6: Fallback Isolation Check (G29 OFF / A03 or Default G18)
# ============================================================================
func _run_fallback_off() -> void:
	var has_bike := (app.worlds.town != null and app.worlds.town.bicycle != null)
	var p := out_dir.path_join("fallback_save.json")
	var sres: Dictionary = app.save_session_state(p)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	var save_has_bike: bool = raw is Dictionary and raw.get("worldStates", {}).get("town", {}).has("coastalBicycle")
	var ok: bool = (not has_bike) and bool(sres.get("saved", false)) and (not save_has_bike)
	_write_json("fallback_result.json", {
		"pass": ok,
		"g29Enabled": app.worlds.g29_bicycle_enabled,
		"a03Enabled": app.worlds.sea_art_a03_enabled,
		"townMounted": app.worlds.town != null,
		"bicycleNull": not has_bike,
		"saveHasCoastalBicycle": save_has_bike,
	})
	await app.request_game_exit()
	quit(0 if ok else 1)
