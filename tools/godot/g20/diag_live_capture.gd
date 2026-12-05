extends SceneTree
## Interactive P0 Alternating-Frame Live Capture Wrapper (Press F8 during jitter!)
## Runs the REAL interactive game (loading_gate.tscn -> main.tscn) with ZERO gameplay modification.
## When the user sees alternating perspective jitter on screen, press F8:
## - Captures 24 consecutive real-time zero-stall GPU frames (root.get_texture via RD texture_copy)
## - Records EVERY raw InputEventMouseMotion.relative event during the burst
## - Records per-render-frame active Camera3D ID, global_transform, player pos/rot/water_mode, drawn/phys frame, dt_ms
## - Saves report.json + consecutive f08..f13.jpg to /tmp/p0_live_capture/ and prints Layer-1/2/3 diagnosis.

const OUT_DIR := "/tmp/p0_live_capture"
const CAPTURE_MAX := 24

var ring_rids: Array[RID] = []
var ring_fmt: RDTextureFormat = null
var ring_w := 0
var ring_h := 0
var ring_ready := false
var capturing := false
var burst_idx := 0
var raw_mouse_events: Array = []
var hook_node: Node = null

class InputTap extends Node:
	var owner_tree: SceneTree
	func _input(event: InputEvent) -> void:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F8:
			owner_tree.call_deferred("_trigger_capture")
		elif owner_tree.capturing and event is InputEventMouseMotion:
			owner_tree.raw_mouse_events.append({
				"t_usec": Time.get_ticks_usec(),
				"drawn": Engine.get_frames_drawn(),
				"rel": [snappedf(event.relative.x, 0.01), snappedf(event.relative.y, 0.01)],
				"pos": [snappedf(event.position.x, 0.1), snappedf(event.position.y, 0.1)],
				"vel": [snappedf(event.velocity.x, 0.1), snappedf(event.velocity.y, 0.1)],
			})

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_start")

func _start() -> void:
	hook_node = InputTap.new()
	hook_node.name = "P0LiveCaptureTap"
	hook_node.owner_tree = self
	root.add_child(hook_node)

	var args := OS.get_cmdline_user_args()
	var target_scene := "res://scenes/loading_gate.tscn"
	if args.has("--slice"):
		target_scene = "res://experiments/g20/coast_slice.tscn"
	change_scene_to_file(target_scene)
	print("[P0_DIAG] Ready! Play normally; when jitter appears, press F8 to capture 24 consecutive real-time frames to %s" % OUT_DIR)
	if args.has("--self-test"):
		var wait_t0 := Time.get_ticks_msec()
		while (current_scene == null or current_scene.scene_file_path != "res://scenes/main.tscn") and Time.get_ticks_msec() - wait_t0 < 20000:
			await process_frame
		for _i in 10:
			await process_frame
		await _trigger_capture()
		RenderingServer.call_on_render_thread(_free_ring_on_render_thread)
		await RenderingServer.frame_post_draw
		quit()

func _free_ring_on_render_thread() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	for r in ring_rids:
		if r.is_valid():
			rd.free_rid(r)
	ring_rids.clear()
	ring_ready = false

func _ensure_ring_on_render_thread() -> void:
	var rd := RenderingServer.get_rendering_device()
	var src_rd := RenderingServer.texture_get_rd_texture(root.get_texture().get_rid())
	var src_fmt := rd.texture_get_format(src_rd)
	if ring_ready and src_fmt.width == ring_w and src_fmt.height == ring_h and src_fmt.format == ring_fmt.format:
		return
	_free_ring_on_render_thread()
	ring_w = src_fmt.width
	ring_h = src_fmt.height
	ring_fmt = RDTextureFormat.new()
	ring_fmt.width = ring_w
	ring_fmt.height = ring_h
	ring_fmt.format = src_fmt.format
	ring_fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for _k in CAPTURE_MAX:
		ring_rids.append(rd.texture_create(ring_fmt, RDTextureView.new()))
	ring_ready = true

func _copy_frame_on_render_thread(slot: int) -> void:
	var rd := RenderingServer.get_rendering_device()
	var src_rd := RenderingServer.texture_get_rd_texture(root.get_texture().get_rid())
	rd.texture_copy(src_rd, ring_rids[slot], Vector3.ZERO, Vector3.ZERO, Vector3(ring_w, ring_h, 1), 0, 0, 0, 0)

func _img_from_rd(slot: int) -> Image:
	var rd := RenderingServer.get_rendering_device()
	var raw := rd.texture_get_data(ring_rids[slot], 0)
	var fmt_img := Image.FORMAT_RGBA8
	if ring_fmt.format == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:
		fmt_img = Image.FORMAT_RGBAH
	elif ring_fmt.format == RenderingDevice.DATA_FORMAT_B8G8R8A8_UNORM or ring_fmt.format == RenderingDevice.DATA_FORMAT_B8G8R8A8_SRGB:
		for k in range(0, raw.size(), 4):
			var tmp := raw[k]
			raw[k] = raw[k + 2]
			raw[k + 2] = tmp
	var img := Image.create_from_data(ring_w, ring_h, false, fmt_img, raw)
	if fmt_img != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	return img

func _l1_diff(a: Image, b: Image) -> float:
	var ba := a.get_data()
	var bb := b.get_data()
	var n := mini(ba.size(), bb.size())
	var s := 0
	var cnt := 0
	var k := 0
	while k + 2 < n:
		s += absi(int(ba[k]) - int(bb[k])) + absi(int(ba[k + 1]) - int(bb[k + 1])) + absi(int(ba[k + 2]) - int(bb[k + 2]))
		cnt += 3
		k += 12
	return float(s) / maxf(1.0, float(cnt))

func _trigger_capture() -> void:
	if capturing:
		return
	capturing = true
	burst_idx += 1
	raw_mouse_events.clear()
	print("[P0_DIAG] Burst #%d started (24 real-time frames)..." % burst_idx)
	await RenderingServer.frame_post_draw
	RenderingServer.call_on_render_thread(_ensure_ring_on_render_thread)
	await RenderingServer.frame_post_draw

	var app := current_scene
	var player: Node3D = app.get("player") if app != null else null
	var frames: Array = []
	var t0 := Time.get_ticks_usec()
	for f in CAPTURE_MAX:
		await RenderingServer.frame_post_draw
		var cam := root.get_camera_3d()
		var xf := cam.global_transform if cam != null else Transform3D.IDENTITY
		var ppos := player.global_position if player != null else Vector3.ZERO
		var pyaw := player.rotation.y if player != null else 0.0
		var ppitch := float(player.get("pitch_rad")) if (player != null and player.get("pitch_rad") != null) else (cam.rotation.x if cam != null else 0.0)
		var wm := int(player.get("water_mode")) if (player != null and player.get("water_mode") != null) else -1
		frames.append({
			"f": f,
			"t_ms": snappedf(float(Time.get_ticks_usec() - t0) / 1000.0, 0.01),
			"drawn": Engine.get_frames_drawn(),
			"phys": Engine.get_physics_frames(),
			"cam_id": cam.get_instance_id() if cam != null else 0,
			"cam_env": cam != null and cam.environment != null,
			"cam_pos": [snappedf(xf.origin.x, 0.0001), snappedf(xf.origin.y, 0.0001), snappedf(xf.origin.z, 0.0001)],
			"cam_fwd": [snappedf(-xf.basis.z.x, 0.0001), snappedf(-xf.basis.z.y, 0.0001), snappedf(-xf.basis.z.z, 0.0001)],
			"player_pos": [snappedf(ppos.x, 0.0001), snappedf(ppos.y, 0.0001), snappedf(ppos.z, 0.0001)],
			"yaw": snappedf(pyaw, 0.0001),
			"pitch": snappedf(ppitch, 0.0001),
			"water_mode": wm,
		})
		RenderingServer.call_on_render_thread(_copy_frame_on_render_thread.bind(f))
	var burst_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

	var bdir := OUT_DIR.path_join("burst_%02d" % burst_idx)
	DirAccess.make_dir_recursive_absolute(bdir)
	var imgs: Array[Image] = []
	for f in CAPTURE_MAX:
		var img := _img_from_rd(f)
		if f >= 8 and f <= 13:
			img.save_jpg(bdir.path_join("f%02d.jpg" % f), 0.86)
		img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
		imgs.append(img)

	var d1s: Array[float] = []
	var d2s: Array[float] = []
	var yaw_flips := 0
	var pos_alt := 0
	var previous_turn := 0.0
	var event_turn_flips := 0
	var event_turns := 0
	for f in range(4, CAPTURE_MAX):
		var d1 := _l1_diff(imgs[f], imgs[f - 1])
		var d2 := _l1_diff(imgs[f], imgs[f - 2])
		frames[f]["diff1"] = snappedf(d1, 0.02)
		frames[f]["diff2"] = snappedf(d2, 0.02)
		d1s.append(d1)
		d2s.append(d2)
		var dy0 := float(frames[f - 1]["yaw"]) - float(frames[f - 2]["yaw"])
		var dy1 := float(frames[f]["yaw"]) - float(frames[f - 1]["yaw"])
		if dy0 * dy1 < -0.00001:
			yaw_flips += 1
		if absf(dy1) > 0.001:
			if previous_turn * dy1 < -0.000001:
				event_turn_flips += 1
			previous_turn = dy1
			event_turns += 1
		var p0: Array = frames[f - 2]["cam_pos"]
		var p1: Array = frames[f - 1]["cam_pos"]
		var p2: Array = frames[f]["cam_pos"]
		var dp1 := Vector3(p2[0] - p1[0], p2[1] - p1[1], p2[2] - p1[2]).length()
		var dp2 := Vector3(p2[0] - p0[0], p2[1] - p0[1], p2[2] - p0[2]).length()
		if dp1 > 0.02 and dp2 < dp1 * 0.5:
			pos_alt += 1

	var avg_d1 := 0.0; for v in d1s: avg_d1 += v
	avg_d1 /= maxf(1.0, float(d1s.size()))
	var avg_d2 := 0.0; for v in d2s: avg_d2 += v
	avg_d2 /= maxf(1.0, float(d2s.size()))
	var alt_ratio := avg_d2 / maxf(0.001, avg_d1)
	var real_fps := float(CAPTURE_MAX) / maxf(0.001, burst_ms / 1000.0)
	var rep := {
		"burst": burst_idx,
		"cmdline_user": OS.get_cmdline_user_args(),
		"scene": app.scene_file_path if app != null else "",
		"display": {
			"screen_size": [DisplayServer.screen_get_size().x, DisplayServer.screen_get_size().y],
			"refresh": DisplayServer.screen_get_refresh_rate(),
			"scale": DisplayServer.screen_get_scale(),
			"win_size": [root.size.x, root.size.y],
			"vsync": DisplayServer.window_get_vsync_mode(),
			"driver": RenderingServer.get_current_rendering_driver_name(),
			"scaling_mode": root.scaling_3d_mode,
			"scaling_scale": snappedf(root.scaling_3d_scale, 0.001),
		},
		"real_fps": snappedf(real_fps, 0.1),
		"avg_diff1": snappedf(avg_d1, 0.02),
		"avg_diff2": snappedf(avg_d2, 0.02),
		"alt_ratio": snappedf(alt_ratio, 0.003),
		"yaw_flips": yaw_flips,
		"nonzero_yaw_turns": event_turns,
		"nonzero_yaw_turn_flips": event_turn_flips,
		"pos_alt": pos_alt,
		"raw_mouse_events": raw_mouse_events.duplicate(true),
		"frames": frames,
	}
	var jf := FileAccess.open(bdir.path_join("report.json"), FileAccess.WRITE)
	jf.store_string(JSON.stringify(rep, "\t"))
	jf.close()
	print("[P0_DIAG] Burst #%d SAVED -> %s | fps=%.1f d1=%.2f d2=%.2f ratio=%.3f yaw_flips=%d pos_alt=%d mouse_ev=%d" % [
		burst_idx, bdir, real_fps, avg_d1, avg_d2, alt_ratio, yaw_flips, pos_alt, raw_mouse_events.size()
	])
	capturing = false
