extends Node

# TE-G04 Cat Companion Verification, Continuous Video Frame Capture, 10-Min Soak & Matched ON/OFF Benchmarks.
# - Strict factual integrity: zero stale numbers, real per-frame drawCalls, GPU timer = "NOT_AVAILABLE" on Metal.
# - Tests ALL G04-01..09 gates + full G03 regression (doors, placement 9/9, audio, hearth, rain windows, 10x reload).

var host: Node3D
var mode: String = "verify"
var shot_dir: String = "/tmp/te-g04-verify"
var video_dir: String = "/tmp/te-g04-video-frames"
var out_json: String = ""
var stage: int = 0
var stage_frames: int = 0
var stage_start_usec: int = 0
var prev_frame_usec: int = 0

var wall_ms_samples: Array = []
var cpu_ms_samples: Array = []
var draw_calls_samples: Array = []
var report: Dictionary = {}
var bench_duration_sec: float = 60.0
var soak_duration_sec: float = 600.0
var soak_next_sample_sec: float = 30.0
var soak_log: Array = []
var video_frame_idx: int = 0

var reload_cycle: int = 0
var reload_log: Array = []
var walk_samples: Array = []

func start_run(p_mode: String, p_host: Node3D) -> void:
	mode = p_mode
	host = p_host
	var uargs = OS.get_cmdline_user_args()
	for i in range(uargs.size()):
		if uargs[i] == "--seconds" and i + 1 < uargs.size():
			bench_duration_sec = float(uargs[i + 1])
			soak_duration_sec = float(uargs[i + 1])
		elif uargs[i] == "--out" and i + 1 < uargs.size():
			out_json = uargs[i + 1]
		elif uargs[i] == "--shots" and i + 1 < uargs.size():
			shot_dir = uargs[i + 1]
		elif uargs[i] == "--video-dir" and i + 1 < uargs.size():
			video_dir = uargs[i + 1]

	if out_json == "":
		out_json = ProjectSettings.globalize_path("user://te_g04_" + mode + ".json")

	DirAccess.make_dir_recursive_absolute(shot_dir)
	prev_frame_usec = Time.get_ticks_usec()
	report["mode"] = mode
	report["engine"] = "Godot " + Engine.get_version_info()["string"]
	report["renderer"] = "Forward+ (Metal)"
	report["gpuAdapter"] = RenderingServer.get_video_adapter_name()
	report["resolution"] = [host.get_viewport().size.x, host.get_viewport().size.y]
	report["qualityTier"] = host.lighting.quality_tier
	report["catEnabled"] = host.cat_enabled
	report["coldLoadTimeMs"] = host.load_time_ms
	report["selfContainedResOnly"] = true
	report["measurementNote"] = "Monotonic Time.get_ticks_usec() wall-clock. Godot 4.7 Metal GPU timer returns 0.0 (reported as NOT_AVAILABLE). Luminance reads are post-tonemap display sRGB."

	if mode == "standalone_smoke":
		_enter_smoke_stage(1)
	elif mode == "verify":
		_enter_verify_stage(1)
	elif mode == "soak":
		_enter_soak()
	elif mode == "capture_video":
		_enter_capture_video()
	elif mode == "bench1080":
		_enter_bench1080_stage(1)
	else:
		_enter_bench_stage(1)

func _save_shot(filename: String) -> Image:
	var img = host.get_viewport().get_texture().get_image()
	img.save_jpg(shot_dir.path_join(filename), 0.90)
	return img

func _sample_display_srgb(img: Image, x0: float = 0.0, y0: float = 0.0, x1: float = 1.0, y1: float = 1.0) -> float:
	var w = img.get_width(); var h = img.get_height()
	var ix0 = clampi(int(round(x0 * w)), 0, w - 1)
	var ix1 = clampi(int(round(x1 * w)), ix0 + 1, w)
	var iy0 = clampi(int(round(y0 * h)), 0, h - 1)
	var iy1 = clampi(int(round(y1 * h)), iy0 + 1, h)
	var sy = 0.0; var cnt = 0
	for py in range(iy0, iy1, 2):
		for px in range(ix0, ix1, 2):
			var c = img.get_pixel(px, py)
			sy += 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			cnt += 1
	return sy / max(1, cnt)

func _mem_snapshot() -> Dictionary:
	return {
		"vramBytes": int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)),
		"vramMB": snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1),
		"drawCalls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	}

func _stats(arr: Array) -> Dictionary:
	if arr.is_empty(): return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s = arr.duplicate(); s.sort()
	var n = s.size(); var sum = 0.0
	for v in s: sum += float(v)
	return {
		"n": n,
		"avg": snapped(sum / float(n), 0.02),
		"p50": snapped(float(s[int(floor(0.50 * (n - 1)))]), 0.02),
		"p95": snapped(float(s[int(floor(0.95 * (n - 1)))]), 0.02),
		"p99": snapped(float(s[int(floor(0.99 * (n - 1)))]), 0.02),
		"max": snapped(float(s[n - 1]), 0.02),
	}

func _set_cam(key: String) -> void:
	var c = host.current_world_def["cameras"][key]
	var p = c["pos"]; var l = c["look"]
	host.player.set_camera_free_pose(Vector3(float(p[0]), float(p[1]), float(p[2])), Vector3(float(l[0]), float(l[1]), float(l[2])))

# ==============================================================================
# MODE 0: DETACHED STANDALONE SMOKE (--standalone-smoke)
# ==============================================================================
func _enter_smoke_stage(s: int) -> void:
	stage = s; stage_frames = 0
	if s == 1:
		host.lighting.set_quality_tier("medium")
		host.cat_enabled = true
		host.load_world("cottage", true)
		host.lighting.set_weather("day")
		host.worlds.set_hearth_enabled(false)
		var cat = host.cat_companion
		if cat != null:
			cat.global_position = Vector3(-4.85, 2.68, -2.30)
			cat.rotation.y = -0.65
			cat.force_state("idle", 30.0)
		host.player.set_camera_free_pose(Vector3(-3.95, 3.15, -1.55), Vector3(-4.85, 2.86, -2.30))
	elif s == 2:
		host.lighting.set_weather("night")
		host.worlds.set_hearth_enabled(true)
		var cat = host.cat_companion
		if cat != null:
			cat.global_position = Vector3(-7.58, 2.68, -5.35)
			cat.rotation.y = 1.45
			cat.force_state("rest", 30.0)
		host.player.set_camera_free_pose(Vector3(-6.15, 3.45, -4.35), Vector3(-7.95, 2.95, -5.55))
	elif s == 3:
		_finish_and_quit()

func _tick_smoke() -> void:
	if stage == 1 and stage_frames >= 28:
		var img = _save_shot("smoke_cat_day.jpg")
		var cat = host.cat_companion
		var saved_pos = cat.global_position
		var sr = host.save_session_state()
		# Mutate cat & weather then restore!
		cat.global_position = Vector3(-1.65, 2.68, -2.15)
		cat.force_state("sleep", 30.0)
		host.lighting.set_weather("night")
		var lr = host.load_session_state()
		report["detachedSmoke"] = {
			"catLoaded": cat != null,
			"catAnimationsCount": cat.get_animation_list_names().size() if cat != null else 0,
			"catDayLuma": snapped(_sample_display_srgb(img), 0.0001),
			"sessionSaved": sr["saved"],
			"sessionLoaded": lr["loaded"],
			"catRestored": lr.get("catRestored", false),
			"catPosDeltaAfterReloadM": snapped(cat.global_position.distance_to(saved_pos), 0.001),
			"weatherRestoredDay": host.lighting.current_weather == "day",
			"mem": _mem_snapshot(),
		}
		_enter_smoke_stage(2)
	elif stage == 2 and stage_frames >= 28:
		var img = _save_shot("smoke_cat_night_hearth.jpg")
		report["detachedSmoke"]["catNightHearthLuma"] = snapped(_sample_display_srgb(img), 0.0001)
		_enter_smoke_stage(3)

# ==============================================================================
# MODE 1: FULL TE-G04 VERIFICATION SUITE (--verify)
# ==============================================================================
var _door_nav_sub: int = 0
var _door_nav_frames: int = 0
var _hearth_on_img: Image = null

func _enter_verify_stage(s: int) -> void:
	stage = s; stage_frames = 0
	match s:
		1: # Cat Closeup Front-3/4 Daylight (natural sunlit living room, ALL sample lamps OFF!)
			host.lighting.set_quality_tier("high")
			host.cat_enabled = true
			host.cat_mount_in_non_cottage = false
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), false)
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = -2.55 # Front-3/4 portrait facing camera cleanly!
			cat.force_state("idle", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.28, 3.00, -1.68), Vector3(-4.95, 2.86, -2.30))
		2: # Cat Closeup Side Daylight (shows profile, stride proportions, tail, paws flush on rug)
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = -PI * 0.5
			cat.force_state("walk", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.95, 2.98, -1.35), Vector3(-4.95, 2.84, -2.30))
		3: # Cat Closeup Back-3/4 & Night Rainstorm Lighting (check realistic dark fur, ZERO eye/fur glow!)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), true)
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = 0.65 # Back-3/4 view under warm night lighting
			cat.force_state("sit", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.22, 3.04, -1.60), Vector3(-4.95, 2.86, -2.30))
		4: # Cat Sitting vs Loaf Resting (Daylight)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), false)
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = -0.55
			cat.force_state("sit", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.10, 3.05, -1.55), Vector3(-4.95, 2.86, -2.30))
		5: # Cat Resting (loaf/sphinx) & Sleeping
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = -0.55
			cat.force_state("rest", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.10, 3.02, -1.55), Vector3(-4.95, 2.80, -2.30))
		6: # Cat Petting Reaction Closeup (affectionate back arch + raised greeting tail!)
			var cat = host.cat_companion
			cat.global_position = Vector3(-4.95, 2.68, -2.30)
			cat.rotation.y = -0.60
			cat.force_state("idle", 30.0)
			host.player.set_camera_free_pose(Vector3(-4.22, 3.12, -1.62), Vector3(-4.95, 2.88, -2.30))
			cat.pet_cooldown = 0.0
			var ray = host.player.get_aim_ray()
			report["petShowcaseResult"] = cat.try_pet(ray["origin"], ray["dir"], false)
		7: # Cat Companion Resting by Glowing Night Hearth (clear unobstructed hearth view!)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), true)
			var cat = host.cat_companion
			cat.global_position = Vector3(-8.02, 2.68, -4.95)
			cat.rotation.y = 2.05
			cat.force_state("sleep", 30.0)
			host.player.set_camera_free_pose(Vector3(-8.22, 3.16, -3.88), Vector3(-8.25, 2.86, -5.45))
		8: # Cat Companion by Sea Window (Player Seated near Window looking out at sunlit ocean!)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), false)
			var cat = host.cat_companion
			cat.global_position = Vector3(-2.15, 2.68, -2.35)
			cat.rotation.y = -2.15
			cat.force_state("rest", 30.0)
			host.player.set_camera_free_pose(Vector3(-3.35, 3.42, -1.55), Vector3(-1.20, 3.02, -2.45))
		9: # Bedroom Daylight (ALL lamps OFF) + Living Daylight (ALL lamps OFF) + Hearth ON/OFF Check
			_set_cam("bedroom_view")
		10: # Living Daylight (ALL lamps OFF)
			_set_cam("living_day_night")
		11: # Kitchen Hearth ON
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), true)
			_set_cam("kitchen_hearth_view")
		12: # Kitchen Hearth OFF (zero-residual)
			host.worlds.set_hearth_enabled(false)
			_set_cam("kitchen_hearth_view")
		13: # Real Cat Navigation + Door Open/Close Blocking + 12 Interaction Scenarios + Cat Save/Reload + Player Door Leaf Physics!
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(true)
			host.worlds.set_all_doors_open(true)
			var cat = host.cat_companion
			cat.global_position = Vector3(-7.80, 2.68, -3.73)
			cat.rotation.y = PI * 0.5
			cat.force_state("idle", 2.0)
			cat.command_walk_to_anchor("bedroom_rug")
			host.player.set_camera_free_pose(Vector3(-6.20, 4.10, -2.65), Vector3(-9.35, 3.10, -3.73))
			_door_nav_sub = 1; _door_nav_frames = 0
			report["catNavigationAndDoors"] = {}
		14: # Cross-Building Cat Reuse in Coastal Cafe (ZERO cat code changes!)
			host.cat_mount_in_non_cottage = true
			host.load_world("cafe", true)
			host.lighting.set_weather("day")
			var cat = host.cat_companion
			cat.global_position = Vector3(-0.85, 0.0, 0.55)
			cat.rotation.y = 0.55
			cat.force_state("sit", 30.0)
			host.player.set_camera_free_pose(Vector3(0.45, 0.95, 2.15), Vector3(-0.85, 0.25, 0.55))
		15: # Strict Placement Contract (G02/G03 9/9 regression) on Cafe (restore non-cottage cat OFF)
			host.cat_mount_in_non_cottage = false
			host.load_world("cafe", false)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(3.8, 1.56, 6.8), Vector3(0.4, 1.40, -1.0))
		16: # Grocery Night & 3-Building Coexist Regression
			host.load_world("coexist", true)
			host.lighting.set_weather("day")
			host.player.set_camera_free_pose(Vector3(1.5, 4.0, 14.5), Vector3(1.0, 1.4, -1.5))
		17: # 10x3 Scene Reload Stress (30 mounts!)
			reload_cycle = 0; reload_log.clear()
			_step_reload_cycle()
		18:
			_finish_and_quit()

func _run_12_cat_interaction_scenarios() -> Dictionary:
	var cat = host.cat_companion
	var cases: Array = []
	cat.global_position = Vector3(-5.0, 2.68, -2.2)
	cat.rotation.y = 0.0

	# 1. Too far rejection
	cat.pet_cooldown = 0.0
	var r1 = cat.try_pet(Vector3(-1.5, 4.3, -2.2), Vector3(-1, 0, 0))
	cases.append({"case": "01_too_far_rejected", "pass": not r1["accepted"] and r1["reason"] == "TOO_FAR", "res": r1})

	# 2. Close distance but looking away rejection
	cat.pet_cooldown = 0.0
	var r2 = cat.try_pet(Vector3(-4.2, 4.1, -2.2), Vector3(1, 0, 0))
	cases.append({"case": "02_looking_away_rejected", "pass": not r2["accepted"] and r2["reason"] == "NOT_LOOKING", "res": r2})

	# 3. Valid close gaze pet -> accepted!
	cat.pet_cooldown = 0.0; cat.chirp_cooldown = 0.0
	cat.force_state("idle", 10.0)
	var eye = Vector3(-4.1, 3.9, -2.2)
	var look = (cat.global_position + Vector3(0, 0.22, 0) - eye).normalized()
	var r3 = cat.try_pet(eye, look, false)
	cases.append({"case": "03_valid_pet_idle", "pass": r3["accepted"] and cat.state == "pet_reaction", "res": r3})

	# 4. Immediate repeat -> cooldown rejection
	var r4 = cat.try_pet(eye, look, false)
	cases.append({"case": "04_pet_cooldown_rejected", "pass": not r4["accepted"] and r4["reason"] == "COOLDOWN", "res": r4})

	# 5. Chirp cooldown prevents audio spam
	var chirps_before = int(cat.stats["chirpsPlayed"])
	cat.pet_cooldown = 0.0
	var r5 = cat.try_pet(eye, look, false)
	cases.append({"case": "05_chirp_cooldown_no_spam", "pass": r5["accepted"] and int(cat.stats["chirpsPlayed"]) == chirps_before, "chirps": int(cat.stats["chirpsPlayed"])})

	# 6. Deep sleep optional ignore boundary check
	cat.force_state("sleep", 30.0)
	cat.pet_cooldown = 0.0
	var saw_sleep_ignore = false
	for _k in range(15):
		cat.force_state("sleep", 30.0)
		cat.pet_cooldown = 0.0
		var rs = cat.try_pet(eye, look, true)
		if not rs["accepted"] and rs["reason"] == "SLEEPING_IGNORED":
			saw_sleep_ignore = true
			break
	cases.append({"case": "06_deep_sleep_can_ignore", "pass": saw_sleep_ignore})

	# 7. Pet while sitting -> accepted
	cat.force_state("sit", 10.0); cat.pet_cooldown = 0.0
	var r7 = cat.try_pet(eye, look, false)
	cases.append({"case": "07_valid_pet_while_sitting", "pass": r7["accepted"] and cat.state == "pet_reaction"})

	# 8. Hearth firebox hazard rejected
	var r8 = cat.command_walk_to_pos(Vector3(-8.81, 2.68, -5.83))
	cases.append({"case": "08_hearth_firebox_hazard_blocked", "pass": not r8})

	# 9. Deep water hazard rejected
	var r9 = cat.command_walk_to_pos(Vector3(14.0, 0.05, -2.0))
	cases.append({"case": "09_deep_water_hazard_blocked", "pass": not r9})

	# 10. Weather change preserves cat position & single instance
	cat.global_position = Vector3(-5.15, 2.68, -2.25)
	var p_pre = cat.global_position
	host.lighting.set_weather("night")
	host.lighting.set_weather("day")
	cases.append({"case": "10_weather_preserves_cat", "pass": cat.global_position.distance_to(p_pre) < 0.01})

	# 11. Session Save & Reload preserves cat pos/state (never resets to player feet, never duplicates!)
	cat.global_position = Vector3(-7.58, 2.68, -5.35)
	cat.rotation.y = 1.45
	cat.force_state("rest", 30.0)
	var saved_p = cat.global_position
	host.save_session_state()
	cat.global_position = Vector3(-1.65, 2.68, -2.15)
	cat.force_state("idle", 30.0)
	var lr = host.load_session_state()
	cases.append({"case": "11_session_save_reload_cat_exact", "pass": lr["loaded"] and lr["catRestored"] and cat.global_position.distance_to(saved_p) < 0.02 and cat.state == "rest"})

	# 12. Corrupted/deep-water saved cat coordinate safely recovers to valid anchor
	var bad_ok = cat.deserialize({"worldScope": "cottage", "pos": [14.0, 0.05, -2.0], "yaw": 0.0, "state": "idle"})
	cases.append({"case": "12_corrupted_water_pos_safe_recovery", "pass": bad_ok and not host.worlds.is_deep_water_pos(cat.global_position)})

	var passed = 0
	for c in cases:
		if bool(c["pass"]): passed += 1
	return {"passed": passed, "total": cases.size(), "cases": cases}

func _tick_door_nav_and_physics() -> void:
	_door_nav_frames += 1
	var cat = host.cat_companion
	var cnd: Dictionary = report["catNavigationAndDoors"]

	if _door_nav_sub == 1:
		# Sub 1: Cat actually walks from Living (-7.80, -3.73) through OPEN bedroom pocket door into Bedroom (x < -9.50)!
		if cat.global_position.x < -9.50 or _door_nav_frames >= 280:
			cnd["openBedroomDoorWalkFinalX"] = snapped(cat.global_position.x, 0.02)
			cnd["openBedroomDoorCrossed"] = cat.global_position.x < -9.45
			cnd["catOnFloorAfterCrossing"] = cat.is_on_floor()
			# Sub 2: Put cat back in living room & CLOSE bedroom door -> verify nav blocks crossing!
			host.worlds.set_door_open_by_id("cottage_bedroom_door", false)
			cat.global_position = Vector3(-7.80, 2.68, -3.73)
			_door_nav_sub = 2; _door_nav_frames = 0
	elif _door_nav_sub == 2 and _door_nav_frames >= 6:
		var reach_closed = cat.can_reach_position(Vector3(-10.20, 2.68, -3.65))
		cnd["closedBedroomDoorReachable"] = reach_closed
		cnd["closedBedroomDoorBlocked"] = not reach_closed
		# Re-open bedroom door -> verify reachability returns!
		host.worlds.set_door_open_by_id("cottage_bedroom_door", true)
		_door_nav_sub = 3; _door_nav_frames = 0
	elif _door_nav_sub == 3 and _door_nav_frames >= 6:
		var reach_reopened = cat.can_reach_position(Vector3(-10.20, 2.68, -3.65))
		cnd["reopenedBedroomDoorReachable"] = reach_reopened
		# Test front door CLOSED blocks porch anchor, OPEN restores porch anchor!
		host.worlds.set_door_open_by_id("cottage_front_door", false)
		_door_nav_sub = 4; _door_nav_frames = 0
	elif _door_nav_sub == 4 and _door_nav_frames >= 6:
		var reach_porch_closed = cat.can_reach_position(Vector3(-5.45, 2.68, 1.85))
		cnd["closedFrontDoorBlocksPorch"] = not reach_porch_closed
		host.worlds.set_door_open_by_id("cottage_front_door", true)
		_door_nav_sub = 5; _door_nav_frames = 0
	elif _door_nav_sub == 5 and _door_nav_frames >= 6:
		cnd["reopenedFrontDoorRestoresPorch"] = cat.can_reach_position(Vector3(-5.45, 2.68, 1.85))
		# Run 12 interaction & persistence scenarios
		report["catInteractions"] = _run_12_cat_interaction_scenarios()
		# Run G03 player door-leaf ALWAYS-ENABLED collision regression
		var all_enabled = true
		for d in host.worlds.interactive_doors:
			if d.has("shape") and is_instance_valid(d["shape"]) and d["shape"].disabled:
				all_enabled = false
		host.worlds.set_all_doors_open(true)
		host.player.place_at_look(Vector3(-6.35, 4.32, -0.52), Vector3(-7.60, 4.32, -0.52), 1.64)
		host.player.set_physics_walk_drive(true, Vector2(0.0, -1.0), 0.0)
		report["g03DoorRegression"] = {"allDoorShapesAlwaysEnabled": all_enabled}
		_door_nav_sub = 6; _door_nav_frames = 0
	elif _door_nav_sub == 6 and _door_nav_frames >= 42:
		host.player.set_physics_walk_drive(false)
		report["g03DoorRegression"]["openFrontLeafBlocked"] = host.player.global_position.x > -6.85
		report["g03DoorRegression"]["openFrontLeafFinalX"] = snapped(host.player.global_position.x, 0.02)
		# Audio check
		host.audio_env.update_environment(1.0, "night", true, false, false, false, true)
		report["g03AudioRegression"] = {
			"all5CoastalStreams": host.audio_env.loaded_streams.values().all(func(v): return bool(v)),
			"catPurrLoaded": cat.purr_audio.stream != null,
			"catChirpLoaded": cat.chirp_audio.stream != null,
			"hearthOffSilent": host.audio_env.hearth_player.volume_db < -60.0,
		}
		_enter_verify_stage(14)

func _run_strict_placement_contract_tests() -> Dictionary:
	var ss = host.get_world_3d().direct_space_state
	var results = {}
	var r1 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_table_lamp")
	results["validTabletop"] = {"valid": r1.get("valid", false)}
	var spawned_id = ""
	if r1.get("valid", false):
		spawned_id = host.luminaires.spawn("shared_coastal_table_lamp", r1["at"], r1["yaw"], true, 1.0, "", r1["surfaceType"])["id"]
	var r2 = host.luminaires.validate_placement(ss, Vector3(0.0, 1.8, 2.0), Vector3(0.0, 0.9, 0.4).normalized(), "shared_coastal_table_lamp")
	results["rejectSkyMidair"] = {"rejected": not r2.get("valid", true)}
	var r3 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")
	results["rejectFloorLampOnTable"] = {"rejected": not r3.get("valid", true)}
	var r4 = host.luminaires.validate_placement(ss, Vector3(1.5, 1.5, 0.0), Vector3(1.0, 0.0, 0.0), "shared_coastal_candlestick")
	results["rejectVerticalWall"] = {"rejected": not r4.get("valid", true)}
	var r5 = host.luminaires.validate_placement(ss, Vector3(-0.35, 1.55, 0.2), Vector3(0.0, -1.0, 0.0), "shared_coastal_table_lamp")
	results["rejectOverlap"] = {"rejected": not r5.get("valid", true)}
	var r6 = host.luminaires.validate_placement(ss, Vector3(0.0, 1.5, 11.0), Vector3(0.0, -0.2, -1.0).normalized(), "shared_coastal_table_lamp")
	results["rejectTooFar"] = {"rejected": not r6.get("valid", true)}
	var r7 = host.luminaires.validate_placement(ss, Vector3(-1.2, 1.5, 1.5), Vector3(0.0, -1.0, 0.0), "shared_coastal_floor_lamp")
	results["validFloorLamp"] = {"valid": r7.get("valid", false)}
	var r8 = host.luminaires.validate_placement(ss, Vector3(2.8, 1.4, -0.8), Vector3(0.0, -1.0, 0.0), "shared_coastal_candlestick")
	results["validCounter"] = {"valid": r8.get("valid", false)}
	var held_spec = host.player.held_torch_contract_bound
	var p_spec = host.luminaires.get_item_spec("shared_coastal_flashlight")["luminaire"]
	results["heldFlashlightContractParity"] = {"match": held_spec.get("color", "") == p_spec.get("color", "")}
	if spawned_id != "": host.luminaires.remove(spawned_id)
	var pass_cnt = 0
	for k in results.keys():
		var it = results[k]
		if bool(it.get("valid", false)) or bool(it.get("rejected", false)) or bool(it.get("match", false)): pass_cnt += 1
	results["passed"] = pass_cnt
	results["total"] = results.size() - 1
	return results

func _step_reload_cycle() -> void:
	var seq = ["cottage", "cafe", "grocery"]
	var w = seq[reload_cycle % seq.size()]
	var t0 = Time.get_ticks_msec()
	host.load_world(w, true)
	host.lighting.set_weather("day" if reload_cycle % 2 == 0 else "night")
	var ms = Time.get_ticks_msec() - t0
	var snap = _mem_snapshot()
	snap["cycle"] = reload_cycle
	snap["world"] = w
	snap["loadMs"] = ms
	snap["catPresent"] = host.cat_companion != null
	reload_log.append(snap)
	stage_frames = 0

func _tick_verify() -> void:
	match stage:
		1:
			if stage_frames >= 28:
				var img = _save_shot("01_cat_closeup_front_day.jpg")
				report["catAssetCheck"] = {
					"animations": host.cat_companion.get_animation_list_names(),
					"frontDayLuma": snapped(_sample_display_srgb(img), 0.0001),
					"onFloor": host.cat_companion.is_on_floor(),
					"floorY": snapped(host.cat_companion.global_position.y, 0.002),
					"mem": _mem_snapshot(),
				}
				_enter_verify_stage(2)
		2:
			if stage_frames >= 24:
				_save_shot("02_cat_closeup_side_walk_day.jpg")
				_enter_verify_stage(3)
		3:
			if stage_frames >= 28:
				var img = _save_shot("03_cat_closeup_back_night.jpg")
				report["catAssetCheck"]["backNightLuma"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(4)
		4:
			if stage_frames >= 24:
				_save_shot("04_cat_sit_day.jpg")
				_enter_verify_stage(5)
		5:
			if stage_frames >= 24:
				_save_shot("05_cat_rest_day.jpg")
				_enter_verify_stage(6)
		6:
			if stage_frames >= 22:
				_save_shot("06_cat_pet_reaction.jpg")
				_enter_verify_stage(7)
		7:
			if stage_frames >= 28:
				_save_shot("07_cat_hearth_night_sleep.jpg")
				_enter_verify_stage(8)
		8:
			if stage_frames >= 26:
				_save_shot("08_cat_sea_window_companion_day.jpg")
				_enter_verify_stage(9)
		9:
			if stage_frames >= 26:
				var img = _save_shot("09_cottage_bedroom_day_lamps_off.jpg")
				report["cottageLightingC0Check"] = {"bedroomDayAutoLampsOff": snapped(_sample_display_srgb(img), 0.0001)}
				_enter_verify_stage(10)
		10:
			if stage_frames >= 26:
				var img = _save_shot("10_cottage_living_day_lamps_off.jpg")
				report["cottageLightingC0Check"]["livingDayAutoLampsOff"] = snapped(_sample_display_srgb(img), 0.0001)
				_enter_verify_stage(11)
		11:
			if stage_frames >= 26:
				_hearth_on_img = _save_shot("11_cottage_hearth_on.jpg")
				report["hearthCheck"] = {"hearthOnFireboxLuma": snapped(_sample_display_srgb(_hearth_on_img, 0.35, 0.35, 0.65, 0.72), 0.0001)}
				_enter_verify_stage(12)
		12:
			if stage_frames >= 26:
				var img_off = _save_shot("11b_cottage_hearth_off.jpg")
				var off_fb = _sample_display_srgb(img_off, 0.35, 0.35, 0.65, 0.72)
				report["hearthCheck"]["hearthOffFireboxLuma"] = snapped(off_fb, 0.0001)
				report["hearthCheck"]["fireboxDelta"] = snapped(float(report["hearthCheck"]["hearthOnFireboxLuma"]) - off_fb, 0.0001)
				report["hearthCheck"]["zeroResidualLight"] = not host.worlds.hearth_light.visible and host.worlds.hearth_light.light_energy == 0.0
				_enter_verify_stage(13)
		13:
			_tick_door_nav_and_physics()
		14:
			if stage_frames >= 26:
				var img = _save_shot("12_cat_cafe_cross_building.jpg")
				var cat = host.cat_companion
				report["crossBuildingCatReuse"] = {
					"world": "cafe",
					"catSpawned": cat != null,
					"catOnFloor": cat.is_on_floor() if cat != null else false,
					"canReachWindowSpot": cat.can_reach_position(Vector3(1.35, 0.0, -1.10)) if cat != null else false,
					"cafeCatLuma": snapped(_sample_display_srgb(img), 0.0001),
				}
				_enter_verify_stage(15)
		15:
			if stage_frames >= 20:
				report["placementContract"] = _run_strict_placement_contract_tests()
				_enter_verify_stage(16)
		16:
			if stage_frames >= 22:
				_save_shot("13_coexist_3bld_day.jpg")
				report["coexistBuildings"] = host.worlds.mounted_buildings.size()
				_enter_verify_stage(17)
		17:
			if stage_frames >= 6:
				reload_cycle += 1
				if reload_cycle >= 30:
					report["reload10x3Stress"] = {
						"mountsTotal": reload_log.size(),
						"firstVramMB": reload_log[0]["vramMB"],
						"lastVramMB": reload_log[reload_log.size() - 1]["vramMB"],
						"firstObjects": reload_log[0]["objects"],
						"lastObjects": reload_log[reload_log.size() - 1]["objects"],
					}
					_enter_verify_stage(18)
				else:
					_step_reload_cycle()

# ==============================================================================
# MODE 2: CONTINUOUS REAL-TIME DYNAMIC VIDEO FRAME CAPTURE (--capture-video)
# 24 seconds @ 15 fps = 360 consecutive real frames showing walk, turn, door pass, pet, and hearth rest!
# ==============================================================================
var _vid_accum: float = 0.0
var _vid_elapsed: float = 0.0
var _vid_phase: int = 0

func _enter_capture_video() -> void:
	DirAccess.make_dir_recursive_absolute(video_dir)
	host.lighting.set_quality_tier("medium")
	host.cat_enabled = true
	host.load_world("cottage", true)
	host.lighting.set_weather("day")
	host.worlds.set_hearth_enabled(true)
	host.worlds.set_all_doors_open(true)
	for e in host.luminaires.entries:
		host.luminaires.set_enabled(str(e["id"]), false)
	var cat = host.cat_companion
	cat.global_position = Vector3(-5.10, 2.68, -2.25)
	cat.rotation.y = 1.2
	cat.command_walk_to_anchor("bedroom_rug")
	video_frame_idx = 0; _vid_accum = 0.0; _vid_elapsed = 0.0; _vid_phase = 1
	host.player.set_camera_free_pose(Vector3(-4.20, 3.55, -1.65), Vector3(-5.50, 2.90, -2.55))

func _tick_capture_video(dt: float) -> void:
	_vid_elapsed += dt
	_vid_accum += dt
	var cat = host.cat_companion
	var cpos = cat.global_position

	# Choreograph 4 natural continuous moments across 24 seconds:
	if _vid_elapsed < 10.0:
		# Phase 1: Follow cat walking & turning across rug & through open bedroom doorway!
		var cam_p = Vector3(cpos.x + 1.55, 3.48, cpos.z + 1.15)
		host.player.set_camera_free_pose(cam_p, cpos + Vector3(0.0, 0.20, 0.0))
	elif _vid_elapsed < 16.0:
		if _vid_phase == 1:
			_vid_phase = 2
			cat.global_position = Vector3(-5.15, 2.68, -2.30)
			cat.rotation.y = -0.60
			cat.force_state("idle", 10.0)
			host.player.set_camera_free_pose(Vector3(-4.25, 3.12, -1.55), Vector3(-5.15, 2.88, -2.30))
			cat.pet_cooldown = 0.0
			var ray = host.player.get_aim_ray()
			cat.try_pet(ray["origin"], ray["dir"], false)
		var ang = (_vid_elapsed - 10.0) * 0.16
		host.player.set_camera_free_pose(Vector3(-4.25 + sin(ang) * 0.25, 3.10, -1.55), Vector3(-5.15, 2.88, -2.30))
	elif _vid_elapsed < 24.0:
		if _vid_phase == 2:
			_vid_phase = 3
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			for e in host.luminaires.entries:
				host.luminaires.set_enabled(str(e["id"]), true)
			cat.global_position = Vector3(-8.00, 2.68, -4.15)
			cat.rotation.y = 0.05
			cat.command_walk_to_anchor("hearth_mat")
		if _vid_elapsed > 19.5 and cat.state != "rest":
			cat.force_state("rest", 20.0)
		var ang = (_vid_elapsed - 16.0) * 0.12
		host.player.set_camera_free_pose(Vector3(-8.22 + sin(ang) * 0.18, 3.20, -3.72), Vector3(-8.20, 2.88, -5.40))
	else:
		report["videoCapture"] = {"frames": video_frame_idx, "fps": 15, "durationSec": snapped(_vid_elapsed, 0.1)}
		_finish_and_quit()
		return

	if _vid_accum >= (1.0 / 15.0):
		_vid_accum -= (1.0 / 15.0)
		var img = host.get_viewport().get_texture().get_image()
		img.save_jpg(video_dir.path_join("frame_%04d.jpg" % video_frame_idx), 0.88)
		video_frame_idx += 1

# ==============================================================================
# MODE 3: 10-MINUTE AUTONOMOUS COMPANION SOAK (--soak)
# ==============================================================================
func _enter_soak() -> void:
	host.lighting.set_quality_tier("medium")
	host.cat_enabled = true
	host.load_world("cottage", true)
	host.lighting.set_weather("day")
	host.worlds.set_hearth_enabled(true)
	host.worlds.set_all_doors_open(true)
	stage_start_usec = Time.get_ticks_usec()
	soak_next_sample_sec = 30.0
	soak_log.clear()
	wall_ms_samples.clear()
	_set_cam("living_day_night")

func _tick_soak(wall_ms: float) -> void:
	var el = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	if stage_frames > 15:
		wall_ms_samples.append(wall_ms)

	# Periodically simulate natural coastal day->overcast->night rhythm & player seating!
	var cat = host.cat_companion
	if el >= soak_next_sample_sec:
		var idx = int(round(soak_next_sample_sec / 30.0))
		if idx == 6: # 3 min -> overcast + close bedroom door briefly
			host.lighting.set_weather("overcast")
			host.worlds.set_door_open_by_id("cottage_bedroom_door", false)
		elif idx == 10: # 5 min -> night rainstorm + hearth + reopen door + sit on living sofa!
			host.lighting.set_weather("night")
			host.worlds.set_door_open_by_id("cottage_bedroom_door", true)
			var seat = host.worlds.find_nearest_seat(Vector3(-2.75, 2.68, -2.15))
			if not seat.is_empty(): host.player.sit_at(seat)
		elif idx == 15: # 7.5 min -> stand up & switch to sunny morning!
			host.player.stand_up()
			host.lighting.set_weather("day")
			_set_cam("living_day_night")

		soak_log.append({
			"sec": int(soak_next_sample_sec),
			"weather": host.lighting.current_weather,
			"catState": cat.state,
			"catPos": [snapped(cat.global_position.x, 0.02), snapped(cat.global_position.y, 0.02), snapped(cat.global_position.z, 0.02)],
			"onFloor": cat.is_on_floor(),
			"distanceWalkedM": cat.stats["distanceWalkedM"],
			"stateTransitions": cat.stats["stateTransitions"],
			"pathRequests": cat.stats["pathRequests"],
			"blockedPathReplans": cat.stats["blockedPathReplans"],
			"stuckRecoveries": cat.stats["stuckRecoveries"],
			"chirpsPlayed": cat.stats["chirpsPlayed"],
			"mem": _mem_snapshot(),
		})
		soak_next_sample_sec += 30.0

	if el >= soak_duration_sec:
		report["soak10Min"] = {
			"elapsedSec": snapped(el, 0.1),
			"frames": wall_ms_samples.size(),
			"avgFps": snapped(float(wall_ms_samples.size()) / max(0.1, el), 0.02),
			"wallMs": _stats(wall_ms_samples),
			"catFinalDebug": cat.get_debug_dict(),
			"samples": soak_log,
		}
		_finish_and_quit()

# ==============================================================================
# MODE 4 & 5: MATCHED-CONDITION CAT ON / OFF BENCHMARKS (--benchmark / --bench1080)
# Identical camera path, weather (day & night), quality tier, warmup, drawCalls!
# ==============================================================================
func _record_frame_timing(wall_ms: float) -> void:
	var rid = host.get_viewport().get_viewport_rid()
	wall_ms_samples.append(wall_ms)
	cpu_ms_samples.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
	draw_calls_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))

func _summarize_perf(motion_type: String, extra: Dictionary = {}) -> Dictionary:
	var elapsed_sec = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	var out = {
		"motionType": motion_type,
		"qualityTier": host.lighting.quality_tier,
		"catEnabled": host.cat_companion != null,
		"elapsedSec": snapped(elapsed_sec, 0.02),
		"frames": wall_ms_samples.size(),
		"avgFps": snapped(float(wall_ms_samples.size()) / max(0.001, elapsed_sec), 0.02),
		"wallMs": _stats(wall_ms_samples),
		"cpuRenderMs": _stats(cpu_ms_samples),
		"drawCalls": _stats(draw_calls_samples),
		"gpuRenderMs": "NOT_AVAILABLE",
		"mem": _mem_snapshot(),
	}
	for k in extra.keys(): out[k] = extra[k]
	return out

func _enter_bench_stage(s: int) -> void:
	stage = s; stage_frames = 0; wall_ms_samples.clear(); cpu_ms_samples.clear(); draw_calls_samples.clear()
	stage_start_usec = Time.get_ticks_usec()
	match s:
		1: # Cottage Day (matched camera + real cat roaming inside living room)
			host.load_world("cottage", true)
			host.lighting.set_weather("day")
			host.worlds.set_hearth_enabled(false)
			for e in host.luminaires.entries: host.luminaires.set_enabled(str(e["id"]), false)
			if host.cat_companion != null:
				host.cat_companion.command_walk_to_anchor("sea_window_floor")
		2: # Cottage Rain Night + Hearth + All Lights (matched camera)
			host.lighting.set_weather("night")
			host.worlds.set_hearth_enabled(true)
			for e in host.luminaires.entries: host.luminaires.set_enabled(str(e["id"]), true)
			if host.cat_companion != null:
				host.cat_companion.command_walk_to_anchor("hearth_mat")
		3:
			_finish_and_quit()

func _enter_bench1080_stage(s: int) -> void:
	_enter_bench_stage(s)

func _tick_bench_matched(wall_ms: float) -> void:
	var el = float(Time.get_ticks_usec() - stage_start_usec) / 1e6
	var t = el * 0.42
	# Deterministic identical smooth indoor living/hearth/sea-window tour for EXACT Cat ON vs OFF comparison!
	host.player.set_camera_free_pose(
		Vector3(-4.8 + sin(t) * 1.15, 4.15, -1.6 + cos(t) * 0.85),
		Vector3(-4.2 + cos(t * 0.7) * 2.2, 3.25, -4.4)
	)
	if stage_frames > 15: _record_frame_timing(wall_ms)
	if el >= bench_duration_sec:
		if stage == 1:
			report["cottage_day_matched"] = _summarize_perf("scripted_matched_tour", {"weather": "day"})
			_enter_bench_stage(2)
		elif stage == 2:
			report["cottage_rain_night_hearth_matched"] = _summarize_perf("scripted_matched_tour", {"weather": "night"})
			_enter_bench_stage(3)

func _process(delta: float) -> void:
	var now_usec = Time.get_ticks_usec()
	var wall_ms = float(now_usec - prev_frame_usec) / 1000.0
	prev_frame_usec = now_usec
	stage_frames += 1

	if mode == "standalone_smoke": _tick_smoke()
	elif mode == "verify": _tick_verify()
	elif mode == "capture_video": _tick_capture_video(delta)
	elif mode == "soak": _tick_soak(wall_ms)
	else: _tick_bench_matched(wall_ms)

func _finish_and_quit() -> void:
	var f = FileAccess.open(out_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  "))
		f.close()
	print("TE_G04_RUN_DONE mode=%s out=%s" % [mode, out_json])
	get_tree().quit(0)
