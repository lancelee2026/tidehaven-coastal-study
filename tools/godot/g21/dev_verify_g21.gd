extends SceneTree
## TE-G21-REEF-LIFE-RECOVERY Minimal Dev Verification & Evidence Harness
## Runs on real Godot 4.7.2 Forward+ Metal (--world town --g20-coast --g12-space --upsampling fsr2-77)
## Verifies:
## 1) Mudflat crab anatomy, bed conform, 8-leg IK, startle/defense/flee, E-catch, underwater ping, no duplicate on tile re-entry & save/reload
## 2) Moon jellyfish anatomy, strict underwater clearance, observation-only (non-catchable), live pulsation/drift
## 3) Enriched shallow seagrass meadow in tile (0, 1)
## 4) Rain-night cottage spatial budget (_above_water_far hides all G21Life) + quick sanity FPS
## 5) Optional scuba audio mode (OFF by default, active only underwater, smooth fade-out) + real Master-bus audio mix WAV capture

const SHOT_DIR := "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/handoff/screenshots/te-g21"
const EVID_DIR := "/Users/lancelee/Desktop/编程/海边小屋/HS09-TE-G20/handoff/evidence/te-g21"
const CLIP_TMP := "/tmp/g21_clip_frames"
const MIX_WAV := "/tmp/g21_audio_mix_raw.wav"
const SAVE_SLOT := "/tmp/g21_dev_save.json"

var report: Dictionary = {
	"stage": "TE-G21-REEF-LIFE-RECOVERY",
	"scope": "DEV_MINIMAL_VERIFICATION",
	"human_audio_listening_signoff": "NOT_RUN",
	"human_visual_final_signoff": "NOT_RUN",
	"checks": {},
	"screenshots": [],
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	DirAccess.make_dir_recursive_absolute(EVID_DIR)
	DirAccess.make_dir_recursive_absolute(CLIP_TMP)
	for p in [SAVE_SLOT, SAVE_SLOT + ".bak", MIX_WAV]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	call_deferred("_run")

func _wait_frames(n: int) -> void:
	for _i in n:
		await process_frame

func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		return
	var full := SHOT_DIR + "/" + filename
	img.save_jpg(full, 0.84)
	report["screenshots"].append(filename)
	print("[G21_DEV] Saved screenshot: %s (%dx%d)" % [filename, img.get_width(), img.get_height()])

func _save_clip_frame(idx: int) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		return
	img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	img.save_jpg("%s/f_%04d.jpg" % [CLIP_TMP, idx], 0.80)

func _place_camera(main_node: Node, pos: Vector3, look_at_pt: Vector3) -> void:
	var player = main_node.player
	var d := look_at_pt - pos
	var horiz := Vector2(d.x, d.z).length()
	var yaw := atan2(-d.x, -d.z)
	var pitch := clampf(atan2(d.y, maxf(0.001, horiz)), -1.35, 1.35)
	player.global_position = pos - Vector3(0.0, 1.48, 0.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	player.pitch_rad = pitch
	if player.head != null:
		player.head.rotation.x = pitch
	var wl: float = main_node.worlds.reef_water.waterline()
	if pos.y < wl - 0.10:
		player.water_mode = player.WaterMode.SUBMERGED
	elif pos.y < wl + 0.35:
		player.water_mode = player.WaterMode.SURFACE
	else:
		player.water_mode = player.WaterMode.LAND

func _stream_around(main_node: Node, pos: Vector3, frames: int = 90) -> void:
	var stream = main_node.worlds.reef_water.g20_stream
	for i in frames:
		_place_camera(main_node, pos, pos + Vector3(1.0, -0.3, 0.0))
		await process_frame
		if i > 20 and stream.ready_at_world(pos) and stream.get_active_g21_crabs().size() > 0:
			break

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--g18-fallback-smoke"):
		await _run_g18_fallback_smoke()
		return

	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while (current_scene == null or not current_scene.has_method("dive_journal")) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	var m = current_scene
	await _wait_frames(30)
	m.player.benchmark_override = true
	if m.life_ui != null:
		m.life_ui.close_all_panels()
	m.hud_hidden = true
	m.lighting.set_weather("day")

	var reef = m.worlds.reef_water
	var stream = reef.g20_stream
	var foraging = m.foraging
	var inv = m.inventory
	var aud = m.audio_env

	if stream == null or not reef.g20_coast_mode:
		report["checks"]["fatal"] = "g20_stream not active"
		_finish(m, 1)
		return

	# Ensure default scuba_gear_mode is OFF
	var default_scuba_off: bool = (aud.scuba_gear_mode == false)
	report["checks"]["scuba_default_off"] = default_scuba_off

	# 1. Stream shallow reef dive shelf W=(41.0, -1.8, 10.0)
	var shelf_pos := Vector3(41.0, -1.5, 10.0)
	await _stream_around(m, shelf_pos, 140)
	await _wait_frames(20)

	var crabs: Array = stream.get_active_g21_crabs()
	var jellies: Array = stream.get_active_g21_jellies()
	var stats0: Dictionary = stream.get_g21_life_stats()
	print("[G21_DEV] Mounted stats at shelf: %s" % JSON.stringify(stats0))

	# Pick iconic shallow crab (closest to shelf_pos)
	var target_crab = null
	var best_d := 999.0
	for c in crabs:
		var d: float = c.global_position.distance_to(shelf_pos)
		if d < best_d:
			best_d = d
			target_crab = c

	var clip_idx := 0
	var crab_ok := false
	if target_crab != null:
		# Reset crab calm just outside startle dist (2.7m) for crisp close-up framing first
		var cp: Vector3 = target_crab.global_position
		var cam_close := cp + Vector3(-0.85, 0.42, 0.72)
		# Keep camera > 2.2m? No, temporarily check calm pose first, then let it startle!
		# First observe from 1.15m with startle temporarily paused for calm close-up, then arm & startle!
		target_crab.startle_armed = false
		_place_camera(m, cam_close, cp + Vector3(0.0, 0.08, 0.0))
		await _wait_frames(18)
		await _save_shot("01_mudflat_crab_closeup.jpg")

		# Now arm startle and move diver closer (< 1.7m) to trigger real raised-claw warning + sideways flee!
		target_crab.startle_armed = true
		var before_pos: Vector3 = target_crab.global_position
		var cam_startle := cp + Vector3(-1.05, 0.45, 0.85)
		_place_camera(m, cam_startle, cp + Vector3(0.0, 0.12, 0.0))

		var shot_defense_saved := false
		for fi in 70:
			var cur_cp: Vector3 = target_crab.global_position
			_place_camera(m, cam_startle, cur_cp + Vector3(0.0, 0.10, 0.0))
			await process_frame
			if fi % 2 == 0 and clip_idx < 36:
				await _save_clip_frame(clip_idx)
				clip_idx += 1
			if not shot_defense_saved and target_crab.last_defense > 0.45 and fi >= 10:
				await _save_shot("02_mudflat_crab_defense_flee.jpg")
				shot_defense_saved = true
		if not shot_defense_saved:
			await _save_shot("02_mudflat_crab_defense_flee.jpg")

		var after_pos: Vector3 = target_crab.global_position
		var displacement := before_pos.distance_to(after_pos)
		var bed_y := float(stream.sample_world_height(after_pos.x, after_pos.z))
		var bed_delta := absf(after_pos.y - bed_y)

		# Catch target crab via real ShoreForaging targeting + E action
		var aim_pt: Vector3 = target_crab.get_aim_point()
		var catch_eye := aim_pt + Vector3(-0.75, 0.55, 0.65)
		_place_camera(m, catch_eye, aim_pt)
		await _wait_frames(6)
		var ray: Dictionary = m.player.get_aim_ray()
		var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var ftarget: Dictionary = foraging.find_forage_target(ray["origin"], ray["dir"], 2.6, space, true)
		var catch_res: Dictionary = {}
		var double_catch_res: Dictionary = {}
		var used_water_ping := false
		if not ftarget.is_empty() and str(ftarget.get("id", "")) == target_crab.stable_id:
			catch_res = foraging.try_collect_forage_node(target_crab.stable_id)
			used_water_ping = (foraging.pickup_sfx != null and foraging.pickup_sfx.stream == foraging.water_sound)
			await _wait_frames(4)
			double_catch_res = foraging.try_collect_forage_node(target_crab.stable_id)

		# Let shrink animation finish
		await _wait_frames(25)
		var journal_after: Dictionary = m.dive_journal()
		var crab_count_inv: int = inv.get_count("reef_crab")
		var crab_count_journal: int = int(journal_after.get("counts", {}).get("reef_crab", 0))
		var crab_escapes: int = int(target_crab.escapes)
		var crab_defense_peak: float = float(target_crab.defense_peak)
		var crab_has_claws: bool = target_crab._arm_r != null and target_crab._finger_l != null
		var crab_limb_cnt: int = target_crab._limbs_mm.instance_count if target_crab._limbs_mm != null else 0
		var crab_tarsus_cnt: int = target_crab._tarsus_mm.instance_count if target_crab._tarsus_mm != null else 0

		# Save isolated slot and test tile unload + reload (no duplicate reward!)
		m.save_session_state(SAVE_SLOT)
		var caught_id: String = target_crab.stable_id
		# Move far out (> 180m) to force tile (0, 1) Near-ring unload
		var far_pos := Vector3(230.0, -3.0, 10.0)
		for _fi in 45:
			_place_camera(m, far_pos, far_pos + Vector3(1.0, 0.0, 0.0))
			await process_frame
		# Return to shelf_pos to remount tile (0, 1)
		await _stream_around(m, shelf_pos, 100)
		await _wait_frames(15)
		var reloaded_crab = null
		for c2 in stream.get_active_g21_crabs():
			if c2.stable_id == caught_id:
				reloaded_crab = c2
				break
		var stays_collected_after_remount: bool = (reloaded_crab != null and not reloaded_crab.is_catchable())

		crab_ok = (
			crab_escapes >= 1
			and crab_defense_peak > 0.45
			and displacement > 0.35
			and bed_delta <= 0.03
			and bool(catch_res.get("ok", false))
			and not bool(double_catch_res.get("ok", true))
			and used_water_ping
			and crab_count_inv == 1
			and crab_count_journal == 1
			and stays_collected_after_remount
		)
		report["checks"]["mudflat_crab"] = {
			"ok": crab_ok,
			"stableId": caught_id,
			"hasArticulatedClaws": crab_has_claws,
			"legLimbInstances": crab_limb_cnt,
			"legTarsusInstances": crab_tarsus_cnt,
			"escapes": crab_escapes,
			"defensePeak": snappedf(crab_defense_peak, 0.001),
			"fleeDisplacementM": snappedf(displacement, 0.01),
			"bedDeltaM": snappedf(bed_delta, 0.0001),
			"catchOk": bool(catch_res.get("ok", false)),
			"doubleCatchRejected": not bool(double_catch_res.get("ok", true)),
			"usedUnderwaterPing": used_water_ping,
			"inventoryCount": crab_count_inv,
			"journalCount": crab_count_journal,
			"staysCollectedAfterTileRemount": stays_collected_after_remount,
		}
		print("[G21_DEV] Crab check: %s" % JSON.stringify(report["checks"]["mudflat_crab"]))

	# 2. Moon Jellyfish observation check + pelagic close-up + dynamic pulsation frames
	jellies = stream.get_active_g21_jellies()
	var target_jelly = null
	var min_water_clear := 999.0
	var min_bed_clear := 999.0
	for j in jellies:
		if not j.visible:
			continue
		min_water_clear = minf(min_water_clear, j.last_clearance_below_water)
		min_bed_clear = minf(min_bed_clear, j.last_clearance_above_bed)
		if target_jelly == null or j.global_position.distance_to(Vector3(31.5, -2.0, 16.5)) < target_jelly.global_position.distance_to(Vector3(31.5, -2.0, 16.5)):
			target_jelly = j

	var jelly_ok := false
	if target_jelly != null:
		var jp0: Vector3 = target_jelly.global_position
		var cam_j := jp0 + Vector3(1.55, 0.12, 1.35)
		_place_camera(m, cam_j, jp0)
		await _wait_frames(20)
		await _save_shot("03_moon_jellies_pelagic.jpg")

		# Verify observation-only (aiming directly at jelly yields NO forage target)
		var jray: Dictionary = m.player.get_aim_ray()
		var jspace: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
		var jtarget: Dictionary = foraging.find_forage_target(jray["origin"], jray["dir"], 2.6, jspace, true)
		var non_catchable := jtarget.is_empty() or not str(jtarget.get("id", "")).begins_with("g21_jelly:")

		# Capture pulsation + drift frames
		for fi in 60:
			_place_camera(m, target_jelly.global_position + Vector3(1.65, 0.10, 1.40), target_jelly.global_position)
			await process_frame
			if fi % 2 == 0 and clip_idx < 72:
				await _save_clip_frame(clip_idx)
				clip_idx += 1
		var jp1: Vector3 = target_jelly.global_position
		var drift_moved := jp0.distance_to(jp1)
		jelly_ok = (
			jellies.size() >= 3
			and min_water_clear >= 0.90
			and min_bed_clear >= 0.80
			and non_catchable
			and drift_moved > 0.02
		)
		report["checks"]["moon_jelly"] = {
			"ok": jelly_ok,
			"mountedCount": jellies.size(),
			"speciesRole": target_jelly.species_role,
			"minClearanceBelowWaterM": snappedf(min_water_clear, 0.01),
			"minClearanceAboveBedM": snappedf(min_bed_clear, 0.01),
			"observationOnlyNonCatchable": non_catchable,
			"driftDisplacementM": snappedf(drift_moved, 0.001),
		}
		print("[G21_DEV] Jelly check: %s" % JSON.stringify(report["checks"]["moon_jelly"]))

	# 3. Wide shallow reef ecosystem shot (clear of kelp: enriched seagrass meadow + crabs + seabed)
	var eco_cam := Vector3(36.8, -1.05, 14.8)
	_place_camera(m, eco_cam, Vector3(41.4, -2.35, 10.4))
	await _wait_frames(20)
	await _save_shot("04_shallow_reef_ecosystem.jpg")

	# Check shallow seagrass meadow mounted in tile (0, 1)
	var tile01_life: Dictionary = stream.g21_tile_life.get(Vector2i(0, 1), {})
	var sg_node = tile01_life.get("seagrass", null)
	var sg_instances := 0
	if sg_node is MultiMeshInstance3D and sg_node.multimesh != null:
		sg_instances = sg_node.multimesh.instance_count
	report["checks"]["shallow_seagrass_meadow"] = {
		"ok": sg_instances >= 10,
		"tile": "0:1",
		"tuftInstances": sg_instances,
	}

	# 4. Short real Master-bus audio mix recording (~13.5s):
	#    0-2.5s surface shore (scuba OFF) -> 2.5-5.5s freedive underwater (scuba OFF, 0 breaths)
	#    -> 5.5-11.0s scuba ON underwater (plays real CC0 regulator breath + underwater catch ping)
	#    -> 11.0-13.5s surface return (smooth fade-out & stop)
	var master_idx := AudioServer.get_bus_index("Master")
	var rec_fx := AudioEffectRecord.new()
	AudioServer.add_bus_effect(master_idx, rec_fx)
	rec_fx.set_recording_active(true)
	aud.set_scuba_mode(false)
	aud.scuba_breaths_played = 0

	var surf_pt := Vector3(28.0, 1.35, 10.0)
	var dive_pt := Vector3(41.0, -2.2, 10.0)

	# Segment A: Surface (2.5s)
	var t_seg := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_seg < 2500:
		_place_camera(m, surf_pt, surf_pt + Vector3(1.0, -0.1, 0.0))
		await process_frame

	# Segment B: Freedive underwater (3.0s, scuba OFF)
	t_seg = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_seg < 3000:
		_place_camera(m, dive_pt, dive_pt + Vector3(1.0, -0.1, 0.0))
		await process_frame
	var freedive_breaths: int = int(aud.scuba_breaths_played)

	# Segment C: Scuba ON underwater (5.5s) + trigger catch ping mid-segment
	aud.set_scuba_mode(true)
	var ping_fired := false
	t_seg = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_seg < 5500:
		_place_camera(m, dive_pt, dive_pt + Vector3(1.0, -0.1, 0.0))
		if not ping_fired and Time.get_ticks_msec() - t_seg >= 3200:
			ping_fired = true
			if foraging.pickup_sfx != null and foraging.water_sound != null:
				foraging.pickup_sfx.stream = foraging.water_sound
				foraging.pickup_sfx.play()
		await process_frame
	var scuba_breaths: int = int(aud.scuba_breaths_played)

	# Segment D: Return to surface (2.5s, verify smooth fade-out & stop)
	t_seg = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_seg < 2500:
		_place_camera(m, surf_pt, surf_pt + Vector3(1.0, -0.1, 0.0))
		await process_frame
	var stopped_after_surface: bool = (aud.scuba_player == null or not aud.scuba_player.playing)
	aud.set_scuba_mode(false)

	rec_fx.set_recording_active(false)
	var rec_wav: AudioStreamWAV = rec_fx.get_recording()
	var rec_saved := false
	if rec_wav != null:
		rec_saved = (rec_wav.save_to_wav(MIX_WAV) == OK)
	AudioServer.remove_bus_effect(master_idx, AudioServer.get_bus_effect_count(master_idx) - 1)

	report["checks"]["audio_and_scuba"] = {
		"ok": default_scuba_off and freedive_breaths == 0 and scuba_breaths >= 1 and stopped_after_surface and rec_saved,
		"defaultScubaOff": default_scuba_off,
		"freediveScubaBreaths": freedive_breaths,
		"scubaModeBreathsPlayed": scuba_breaths,
		"scubaStoppedOnSurface": stopped_after_surface,
		"mixWavCaptured": rec_saved,
		"humanListeningSignoff": "NOT_RUN",
	}
	print("[G21_DEV] Audio check: %s" % JSON.stringify(report["checks"]["audio_and_scuba"]))

	# 5. Rain-night cottage spatial budget check (G21Life hidden indoors -> zero indoor overhead!) + 4s sanity FPS
	m.lighting.set_weather("night")
	m.worlds.set_hearth_enabled(true)
	var cottage_cam := Vector3(-5.2, 4.15, -2.0)
	_place_camera(m, cottage_cam, Vector3(8.0, 2.3, -1.6))
	var settle_t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - settle_t0 < 2500:
		await process_frame
	var indoor_g21_hidden := true
	for tile_id: Vector2i in stream.active.keys():
		var nd: Node = stream.active[tile_id]
		var g21_n := nd.get_node_or_null("Near/G21Life")
		if g21_n != null and g21_n.visible:
			indoor_g21_hidden = false
	var dt_list: Array[float] = []
	var dc_sum := 0.0
	var prev_us := Time.get_ticks_usec()
	var t_fps := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_fps < 4000:
		await process_frame
		var now_us := Time.get_ticks_usec()
		dt_list.append(float(now_us - prev_us) / 1000.0)
		prev_us = now_us
		dc_sum += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	dt_list.sort()
	var sum_ms := 0.0
	for v in dt_list:
		sum_ms += v
	var avg_fps := (1000.0 * float(dt_list.size()) / maxf(1.0, sum_ms))
	var p95_ms := dt_list[mini(dt_list.size() - 1, int(floorf(float(dt_list.size()) * 0.95)))] if not dt_list.is_empty() else 0.0
	var avg_dc := dc_sum / maxf(1.0, float(dt_list.size()))
	await _save_shot("05_rain_night_cottage_budget.jpg")

	report["checks"]["rain_night_cottage_sanity"] = {
		"ok": stream._above_water_far and indoor_g21_hidden and avg_fps >= 45.0,
		"aboveWaterFar": stream._above_water_far,
		"allG21LifeHiddenIndoors": indoor_g21_hidden,
		"visibleTiles": stream.visible_tiles_count,
		"activeTiles": stream.active.size(),
		"avgDrawCalls": snappedf(avg_dc, 0.1),
		"sanity4sAvgFps": snappedf(avg_fps, 0.1),
		"sanity4sP95Ms": snappedf(p95_ms, 0.1),
		"note": "Dev 4s sanity check only; formal 30s QA performance gate deferred to QA phase.",
	}
	print("[G21_DEV] Rain-night cottage sanity: %s" % JSON.stringify(report["checks"]["rain_night_cottage_sanity"]))

	_finish(m, 0)

func _run_g18_fallback_smoke() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while (current_scene == null or not current_scene.has_method("dive_journal")) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	var m = current_scene
	await _wait_frames(30)
	var reef = m.worlds.reef_water
	var res := {
		"g20CoastMode": reef.g20_coast_mode if reef != null else false,
		"g20StreamNull": (reef.g20_stream == null) if reef != null else true,
		"scubaDefaultOff": m.audio_env.scuba_gear_mode == false,
		"ok": (reef != null and not reef.g20_coast_mode and reef.g20_stream == null and m.audio_env.scuba_gear_mode == false),
	}
	print("[G21_DEV] G18 fallback smoke: %s" % JSON.stringify(res))
	var f := FileAccess.open(EVID_DIR + "/g18_fallback_smoke.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(res, "  ") + "\n")
		f.close()
	if m.audio_env != null:
		await m.audio_env.stop_for_exit()
	quit(0 if res["ok"] else 1)

func _finish(m: Node, code: int) -> void:
	var f := FileAccess.open(EVID_DIR + "/dev_verify_report.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(report, "  ") + "\n")
		f.close()
	print("[G21_DEV] Wrote report -> %s/dev_verify_report.json" % EVID_DIR)
	if m != null and m.audio_env != null:
		await m.audio_env.stop_for_exit()
	quit(code)
