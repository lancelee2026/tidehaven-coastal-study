extends Node3D

# TE-G06 W1: Formal Cottage Living Room with real Godot-baked LightmapGI vs No-GI Compatibility vs Native Forward+.
# - Strictly isolates QA command bridge behind OS.has_feature("w1_qa") or "--qa-bridge" (ZERO QA bridge in production Web!).
# - Uses real formal assetId "shared_coastal_table_lamp" (GI_MODE_DYNAMIC) and dynamic cat (GI_MODE_DYNAMIC).
# - Supports real keyboard/mouse input (WASD + Mouse Look + L toggle lamp + G move lamp + 1/2/3 condition switch).

@onready var sun: DirectionalLight3D = $SunLight
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var lm_day: LightmapGI = $LightmapGIDay
@onready var lm_night: LightmapGI = $LightmapGINight
@onready var camera: Camera3D = $PlayerCamera
@onready var dynamic_lamp_root: Node3D = $DynamicTableLamp
@onready var dynamic_lamp_light: OmniLight3D = $DynamicTableLamp/LampOmni
@onready var cat_root: Node3D = $DynamicCat
@onready var night_fixtures: Node3D = $NightFixtures
@onready var hud_label: Label = $HUD/InfoLabel

var condition_mode: String = "C_LIGHTMAP_GI" # "B_NO_GI" or "C_LIGHTMAP_GI"
var current_weather: String = "day" # "day" or "night"
var fixed_exposure_0ev: bool = false
var lamp_on: bool = false
var lamp_spot_idx: int = 0
var lamp_spots: Array = [
	{"name": "coffee_table", "pos": Vector3(-5.15, 3.13, -1.75)},
	{"name": "sea_window_sill", "pos": Vector3(-5.30, 3.55, -4.45)},
	{"name": "side_desk", "pos": Vector3(-2.65, 3.43, -1.85)},
]

var yaw: float = 0.0
var pitch: float = 0.0
var move_speed: float = 2.4
var mouse_dragging: bool = false
var qa_bridge_enabled: bool = false
var _last_usec: int = 0
var _wall_samples: Array = []
var _draw_samples: Array = []
var _recording: bool = false
var _scripted_tour: bool = false
var _tour_t: float = 0.0
var _load_ms: int = 0
var _ready_t0: int = 0
var _js_cb: Variant = null

var _saved_lm_day: LightmapGIData = null
var _saved_lm_night: LightmapGIData = null

func _enter_tree() -> void:
	_ready_t0 = Time.get_ticks_msec()

func _ready() -> void:
	var args = OS.get_cmdline_user_args()
	qa_bridge_enabled = OS.has_feature("w1_qa") or ("--qa-bridge" in args)
	_last_usec = Time.get_ticks_usec()
	if lm_day != null: _saved_lm_day = lm_day.light_data
	if lm_night != null: _saved_lm_night = lm_night.light_data

	# Start cat animation if present
	if cat_root != null:
		for c in cat_root.find_children("*", "AnimationPlayer", true, false):
			if c.has_animation("idle"):
				c.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
				c.play("idle")
			elif c.get_animation_list().size() > 0:
				c.play(c.get_animation_list()[0])

	_set_camera_pose(Vector3(-3.35, 4.18, -0.35), Vector3(-5.80, 3.45, -3.90))
	set_lamp_spot(0)
	set_lamp_enabled(false)
	apply_condition("C_LIGHTMAP_GI", "day", false)

	_load_ms = Time.get_ticks_msec() - _ready_t0
	if qa_bridge_enabled and OS.has_feature("web"):
		JavaScriptBridge.eval("window.__W1_QA_CMD_PENDING = ''; window.__W1_QA_RES = ''; window.__W1_QA_SEQ = 0;", true)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__W1_READY = true; window.__W1_LOAD_MS = %d; window.__W1_QA_ENABLED = %s;" % [_load_ms, "true" if qa_bridge_enabled else "false"], true)
	print("W1_ROOM_READY load_ms=%d qa=%s lm_day=%s lm_night=%s renderer=%s" % [
		_load_ms, str(qa_bridge_enabled), str(_saved_lm_day != null),
		str(_saved_lm_night != null),
		RenderingServer.get_current_rendering_method()
	])

	# Native headless/desktop comparison capture mode (--capture-native <dir>)
	for i in range(args.size()):
		if args[i] == "--capture-native" and i + 1 < args.size():
			_run_native_capture(args[i + 1])
			return

func _set_camera_pose(pos: Vector3, target: Vector3) -> void:
	camera.global_position = pos
	camera.look_at(target, Vector3.UP)
	var e = camera.rotation
	pitch = e.x
	yaw = e.y

func apply_condition(cond: String, weather: String, lock_0ev: bool = false) -> void:
	condition_mode = cond
	current_weather = weather
	fixed_exposure_0ev = lock_0ev

	var is_day = (weather == "day")
	var use_lm = (cond == "C_LIGHTMAP_GI")
	var is_forward_plus = (RenderingServer.get_current_rendering_method() == "forward_plus")

	# Truly bind/unbind LightmapGIData so Condition B has ZERO baked GI and Condition C uses real baked LightmapGI!
	if lm_day != null:
		lm_day.light_data = _saved_lm_day if (use_lm and is_day) else null
		lm_day.visible = (use_lm and is_day and _saved_lm_day != null)
	if lm_night != null:
		lm_night.light_data = _saved_lm_night if (use_lm and not is_day) else null
		lm_night.visible = (use_lm and (not is_day) and _saved_lm_night != null)

	if sun != null:
		sun.visible = is_day
		sun.light_energy = 2.40 if is_day else 0.0
		sun.shadow_enabled = true

	if night_fixtures != null:
		night_fixtures.visible = (not is_day)

	var env = world_env.environment
	if env != null:
		env.sdfgi_enabled = (is_forward_plus and cond == "A_NATIVE_FORWARD_PLUS")
		env.ssil_enabled = false
		env.ssao_enabled = is_forward_plus
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		# Avoid double-counting unoccluded global ambient on top of baked LightmapGI sky bounce!
		if is_day:
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_energy = 0.0 if use_lm else 0.35
			env.background_energy_multiplier = 1.0
			env.tonemap_exposure = 1.0 if lock_0ev else (0.72 if use_lm else 1.10)
		else:
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.08, 0.11, 0.17)
			env.ambient_light_energy = 0.04 if use_lm else 0.20
			env.background_energy_multiplier = 0.18
			env.tonemap_exposure = 1.0 if lock_0ev else (0.78 if use_lm else 1.15)
	_update_hud()

func set_lamp_enabled(on: bool) -> void:
	lamp_on = on
	if dynamic_lamp_light != null:
		dynamic_lamp_light.visible = on
	_update_hud()

func set_lamp_spot(idx: int) -> void:
	lamp_spot_idx = idx % lamp_spots.size()
	if dynamic_lamp_root != null:
		dynamic_lamp_root.global_position = lamp_spots[lamp_spot_idx]["pos"]
	_update_hud()

func _update_hud() -> void:
	if hud_label == null: return
	hud_label.text = "W1 Cottage Living | %s | %s | Exposure: %s | Table Lamp (%s): %s | WASD Move, Drag Look, L Lamp, G Move Lamp" % [
		condition_mode, current_weather.to_upper(),
		"0 EV Fixed" if fixed_exposure_0ev else "User",
		lamp_spots[lamp_spot_idx]["name"], "ON" if lamp_on else "OFF"
	]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		mouse_dragging = event.pressed
	elif event is InputEventMouseMotion and mouse_dragging:
		yaw -= event.relative.x * 0.004
		pitch = clamp(pitch - event.relative.y * 0.004, -1.2, 1.2)
		camera.rotation = Vector3(pitch, yaw, 0.0)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_L: set_lamp_enabled(not lamp_on)
			KEY_G: set_lamp_spot(lamp_spot_idx + 1)
			KEY_1: apply_condition("C_LIGHTMAP_GI", "day", fixed_exposure_0ev)
			KEY_2: apply_condition("B_NO_GI", "day", fixed_exposure_0ev)
			KEY_3: apply_condition("C_LIGHTMAP_GI", "night", fixed_exposure_0ev)
			KEY_4: apply_condition("B_NO_GI", "night", fixed_exposure_0ev)

func _process(delta: float) -> void:
	var now = Time.get_ticks_usec()
	var wall_ms = float(now - _last_usec) / 1000.0
	_last_usec = now
	if _recording:
		_wall_samples.append(wall_ms)
		_draw_samples.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	if qa_bridge_enabled and OS.has_feature("web"):
		var raw_cmd = JavaScriptBridge.eval("(function(){ var c = window.__W1_QA_CMD_PENDING || ''; window.__W1_QA_CMD_PENDING = ''; return c; })()", true)
		if typeof(raw_cmd) == TYPE_STRING and raw_cmd != "":
			var out_json = _on_qa_cmd([raw_cmd])
			JavaScriptBridge.eval("window.__W1_QA_RES = " + out_json + "; window.__W1_QA_SEQ = (window.__W1_QA_SEQ || 0) + 1;", true)

	if _scripted_tour:
		_tour_t += delta * 0.42
		_set_camera_pose(
			Vector3(-4.8 + sin(_tour_t) * 1.05, 4.15, -1.5 + cos(_tour_t) * 0.80),
			Vector3(-4.6 + cos(_tour_t * 0.7) * 1.8, 3.30, -4.3)
		)
	else:
		# Real keyboard movement inside living room bounds
		var fwd = -camera.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() > 0.001: fwd = fwd.normalized()
		var right = camera.global_transform.basis.x
		right.y = 0.0
		if right.length_squared() > 0.001: right = right.normalized()
		var v = Vector3.ZERO
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): v += fwd
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): v -= fwd
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): v += right
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): v -= right
		if Input.is_key_pressed(KEY_Q): yaw += delta * 1.1; camera.rotation = Vector3(pitch, yaw, 0.0)
		if Input.is_key_pressed(KEY_E): yaw -= delta * 1.1; camera.rotation = Vector3(pitch, yaw, 0.0)
		if v.length_squared() > 0.001:
			var np = camera.global_position + v.normalized() * move_speed * delta
			np.x = clamp(np.x, -7.8, -1.6)
			np.z = clamp(np.z, -4.2, 0.4)
			np.y = 4.18
			camera.global_position = np

func _install_qa_web_bridge() -> void:
	var win = JavaScriptBridge.get_interface("window")
	if win == null: return
	_js_cb = JavaScriptBridge.create_callback(_on_qa_cmd)
	win.__W1_QA_CMD = _js_cb

func _stats(arr: Array) -> Dictionary:
	if arr.is_empty(): return {"n": 0, "avg": 0.0, "p50": 0.0, "p95": 0.0, "p99": 0.0, "max": 0.0}
	var s = arr.duplicate(); s.sort()
	var tot = 0.0
	for v in s: tot += float(v)
	var n = s.size()
	return {
		"n": n,
		"avg": snapped(tot / n, 0.02),
		"p50": snapped(float(s[int((n - 1) * 0.50)]), 0.02),
		"p95": snapped(float(s[int((n - 1) * 0.95)]), 0.02),
		"p99": snapped(float(s[int((n - 1) * 0.99)]), 0.02),
		"max": snapped(float(s[n - 1]), 0.02),
	}

func _on_qa_cmd(args: Array) -> String:
	if args.is_empty(): return "{}"
	var parsed = JSON.parse_string(str(args[0]))
	if not (parsed is Dictionary): return "{\"ok\":false}"
	var cmd = str(parsed.get("cmd", ""))
	var res = {"ok": true, "cmd": cmd}
	match cmd:
		"info":
			res["loadMs"] = _load_ms
			res["renderer"] = RenderingServer.get_current_rendering_method()
			res["hasLmDay"] = (_saved_lm_day != null)
			res["hasLmNight"] = (_saved_lm_night != null)
			res["condition"] = condition_mode
			res["weather"] = current_weather
			res["lampAssetId"] = "shared_coastal_table_lamp"
			res["lampSpot"] = lamp_spots[lamp_spot_idx]["name"]
			res["lampOn"] = lamp_on
		"set_condition":
			apply_condition(str(parsed.get("cond", "C_LIGHTMAP_GI")), str(parsed.get("weather", "day")), bool(parsed.get("lock0ev", false)))
		"set_cam":
			var p = parsed.get("pos", [-3.35, 4.18, -0.35])
			var t = parsed.get("target", [-5.80, 3.45, -3.90])
			_scripted_tour = false
			_set_camera_pose(Vector3(p[0], p[1], p[2]), Vector3(t[0], t[1], t[2]))
		"set_hud":
			if hud_label != null: hud_label.get_parent().visible = bool(parsed.get("visible", true))
		"move_lamp":
			set_lamp_spot(int(parsed.get("spotIdx", 0)))
			set_lamp_enabled(bool(parsed.get("on", true)))
			res["lampAssetId"] = "shared_coastal_table_lamp"
			res["lampSpot"] = lamp_spots[lamp_spot_idx]["name"]
			res["lampPos"] = [dynamic_lamp_root.global_position.x, dynamic_lamp_root.global_position.y, dynamic_lamp_root.global_position.z]
			res["lampOn"] = lamp_on
		"start_rec":
			_wall_samples.clear(); _draw_samples.clear()
			_scripted_tour = bool(parsed.get("scripted", false))
			_tour_t = 0.0
			_recording = true
		"stop_rec":
			_recording = false
			_scripted_tour = false
			res["wallMs"] = _stats(_wall_samples)
			res["drawCalls"] = _stats(_draw_samples)
			res["vramMB"] = snapped(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / (1024.0 * 1024.0), 0.1)
			res["camPos"] = [snapped(camera.global_position.x, 0.01), snapped(camera.global_position.y, 0.01), snapped(camera.global_position.z, 0.01)]
			res["camYaw"] = snapped(yaw, 0.01)
		"save_idb":
			var f = FileAccess.open("user://w1_room_state.json", FileAccess.WRITE)
			if f != null:
				f.store_string(JSON.stringify({"lampSpotIdx": lamp_spot_idx, "lampOn": lamp_on, "weather": current_weather}))
				f.close()
				res["saved"] = true
			else:
				res["saved"] = false
		"load_idb":
			if FileAccess.file_exists("user://w1_room_state.json"):
				var d = JSON.parse_string(FileAccess.get_file_as_string("user://w1_room_state.json"))
				if d is Dictionary:
					set_lamp_spot(int(d.get("lampSpotIdx", 0)))
					set_lamp_enabled(bool(d.get("lampOn", false)))
					apply_condition(condition_mode, str(d.get("weather", "day")), fixed_exposure_0ev)
					res["loaded"] = true
					res["data"] = d
			else:
				res["loaded"] = false
	return JSON.stringify(res)

func _run_native_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	if hud_label != null: hud_label.get_parent().visible = false
	var shots = [
		["a_native_living_day_0ev.jpg", "A_NATIVE_FORWARD_PLUS", "day", true, [-3.35, 4.18, -0.35], [-5.80, 3.45, -3.90], false, 0],
		["a_native_living_day_user.jpg", "A_NATIVE_FORWARD_PLUS", "day", false, [-3.35, 4.18, -0.35], [-5.80, 3.45, -3.90], false, 0],
		["a_native_living_night_user.jpg", "A_NATIVE_FORWARD_PLUS", "night", false, [-3.35, 4.18, -0.35], [-5.80, 3.45, -3.90], true, 0],
		["a_native_lamp_moved_night.jpg", "A_NATIVE_FORWARD_PLUS", "night", false, [-3.35, 4.18, -0.35], [-5.80, 3.45, -3.90], true, 1],
	]
	for sh in shots:
		apply_condition(sh[1], sh[2], sh[3])
		_set_camera_pose(Vector3(sh[4][0], sh[4][1], sh[4][2]), Vector3(sh[5][0], sh[5][1], sh[5][2]))
		set_lamp_spot(sh[7])
		set_lamp_enabled(sh[6])
		for _i in range(25):
			await get_tree().process_frame
		var img = get_viewport().get_texture().get_image()
		img.save_jpg(out_dir.path_join(sh[0]), 0.92)
	print("W1_NATIVE_CAPTURE_DONE dir=", out_dir)
	get_tree().quit(0)
