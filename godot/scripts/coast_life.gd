extends Node3D
class_name CoastLife

## TE-G24-COAST-LIFE: Modular, opt-in (--g24-coast-life) natural coastline life system.
## - S1: Local grounded natural shore rock/grass framing (strictly reusing Poly Haven CC0 scans & A8 foliage).
## - S2: Articulated CC0 coastal seabirds (soaring & boulder-perch flush) + bluetime@72c124f6 CC0 gull calls.
## - S3: Bounded nearshore surf/swash modulation on coastal_ocean.gdshader + bluetime@72c124f6 CC0 coastal swell 3D audio.
## Strictly non-persistent (zero save pollution) and distance/weather/pause/underwater budgeted.

const CONFIG_PATH := "res://assets/data/coast_life_g24.json"
const WATERLINE_Y := 0.034

var config: Dictionary = {}
var world_loader = null
var asset_library = null
var ocean_mat: ShaderMaterial = null

var shore_root: Node3D = null
var birds_root: Node3D = null
var rock_anchors: Dictionary = {} # rockId -> Vector3 (perch world pos)
var rock_count := 0
var grass_count := 0

var anchor_xz := Vector2(6.0, -4.0)
var active_radius_m := 92.0
var suspend_radius_m := 106.0
var surf_audio_max_m := 58.0

var budget_active := true
var paused := false
var _stopping := false
var _sim_time := 0.0
var _last_weather := "day"
var _last_dist_m := 0.0
var _last_water_mix := 0.0
var _last_indoors := false

# S2 Seabird runtime state (populated in S2)
var soaring_birds: Array = []
var perched_birds: Array = []
var gull_audio_player: AudioStreamPlayer3D = null
var _gull_stream: AudioStream = null
var _next_gull_call_at := 4.5
var gull_calls_played := 0
var _rng := RandomNumberGenerator.new()

# S3 Surf visual & audio runtime state (populated in S3)
var surf_shader_active := false
var swell_audio_player: AudioStreamPlayer3D = null
var _swell_stream: AudioStream = null
var _shore_spline: Array[Vector2] = []
var _last_swell_db := -80.0
var _last_surf_point := Vector3(5.0, 0.25, 10.0)
var sea_art_a03_enabled := false

func set_sea_art_a03_enabled(val: bool) -> void:
	sea_art_a03_enabled = val
	if not val and swell_audio_player != null and is_instance_valid(swell_audio_player):
		swell_audio_player.pitch_scale = 1.0


func setup(p_world_loader, p_library, p_ocean_mat: ShaderMaterial = null) -> void:
	world_loader = p_world_loader
	asset_library = p_library
	ocean_mat = p_ocean_mat
	_rng.seed = 20261208

	if not FileAccess.file_exists(CONFIG_PATH):
		push_error("G24 coast_life_g24.json missing")
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
	if not (parsed is Dictionary):
		push_error("G24 coast_life_g24.json invalid")
		return
	config = parsed

	var anc: Array = config.get("anchorXZ", [6.0, -4.0])
	anchor_xz = Vector2(float(anc[0]), float(anc[1]))
	var b: Dictionary = config.get("budget", {})
	active_radius_m = float(b.get("activeRadiusM", 92.0))
	suspend_radius_m = float(b.get("suspendRadiusM", 106.0))
	surf_audio_max_m = float(b.get("surfAudioMaxRadiusM", 58.0))

	_build_s1_shore_accents()
	_setup_s2_seabirds()
	_setup_s3_surf()


func _build_s1_shore_accents() -> void:
	shore_root = Node3D.new()
	shore_root.name = "G24ShoreAccents"
	add_child(shore_root)

	var accents: Dictionary = config.get("shoreAccents", {})
	var rocks: Array = accents.get("rocks", [])
	var tufts: Array = accents.get("grassTufts", [])

	# 1. Grounded Poly Haven CC0 scanned boulders & ledges (same verified source as G11-A / G20)
	if not rocks.is_empty():
		var pack := ResourceLoader.load("res://assets/town/g11a-coast-scans.glb") as PackedScene
		if pack != null:
			var scan_mat := StandardMaterial3D.new()
			scan_mat.albedo_texture = preload("res://assets/town/coast_land_rocks_01.jpg")
			scan_mat.normal_enabled = true
			scan_mat.normal_texture = preload("res://assets/town/coast_land_rocks_01-n.jpg")
			scan_mat.normal_scale = 0.78
			scan_mat.roughness = 0.89
			scan_mat.uv1_triplanar = true
			scan_mat.uv1_world_triplanar = true
			scan_mat.uv1_scale = Vector3(0.32, 0.32, 0.32)

			var src := pack.instantiate()
			var protos: Dictionary = {}
			for nm in ["Boulder", "Ledge"]:
				var found := src.find_child(nm, true, false) as MeshInstance3D
				if found != null and found.mesh != null:
					protos[nm] = found.mesh

			for r in rocks:
				var mname := str(r.get("mesh", "Boulder"))
				if not protos.has(mname):
					continue
				var wx := float(r["x"])
				var wz := float(r["z"])
				var ground_y := _sample_ground(wx, wz)
				var embed := float(r.get("embed", 0.24))
				var wy := ground_y - embed
				var sc: Array = r.get("scale", [1.0, 1.0, 1.0])
				var yaw := float(r.get("yaw", 0.0))

				var mi := MeshInstance3D.new()
				mi.name = "G24Rock_" + str(r["id"])
				mi.mesh = protos[mname]
				mi.material_override = scan_mat
				mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				mi.transform = Transform3D(
					Basis(Vector3.UP, yaw).scaled_local(Vector3(float(sc[0]), float(sc[1]), float(sc[2]))),
					Vector3(wx, wy, wz)
				)
				shore_root.add_child(mi)

				# Matching real static collision on terrain layer (same contract as CoastWorldStream)
				var faces := mi.mesh.get_faces()
				for k in faces.size():
					faces[k] = mi.transform * faces[k]
				var shape := ConcavePolygonShape3D.new()
				shape.set_faces(faces)
				var body := StaticBody3D.new()
				body.name = "Col_" + str(r["id"])
				body.collision_layer = 3
				body.collision_mask = 0
				body.set_meta("surface_type", "terrain")
				var cs := CollisionShape3D.new()
				cs.shape = shape
				body.add_child(cs)
				shore_root.add_child(body)
				rock_count += 1

				if r.has("perchOffset"):
					var aabb: AABB = mi.mesh.get_aabb()
					var top_local := Vector3(aabb.get_center().x, aabb.position.y + aabb.size.y, aabb.get_center().z)
					var perch_w: Vector3 = mi.transform * top_local
					var po: Array = r["perchOffset"]
					perch_w += Vector3(float(po[0]), 0.055, float(po[2]))
					rock_anchors[str(r["id"])] = perch_w
			src.free()

	# 2. Grounded A8 coastal grass tufts along upper sand-to-grass transition (no collision, zero path blocking)
	if asset_library != null and not tufts.is_empty():
		for i in tufts.size():
			var t: Dictionary = tufts[i]
			var wx := float(t["x"])
			var wz := float(t["z"])
			var ground_y := _sample_ground(wx, wz)
			var node: Node3D = asset_library.instantiate("shared_cove_grass", false)
			if node == null:
				break
			node.name = "G24Grass_%02d" % i
			node.position = Vector3(wx, ground_y - 0.04, wz)
			node.rotation.y = float(t.get("yaw", 0.0))
			var s := float(t.get("scale", 1.0))
			node.scale = Vector3(s, s, s)
			shore_root.add_child(node)
			grass_count += 1


var _gull_call_end_at := -1.0
var _gull_base_db := -11.5
var _gull_scene_root: Node3D = null


func _load_glb_node(res_path: String) -> Node3D:
	if ResourceLoader.exists(res_path):
		var ps = ResourceLoader.load(res_path)
		if ps is PackedScene:
			return ps.instantiate() as Node3D
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_buffer(bytes, "", state)
	if err != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _configure_bird_visuals(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_configure_bird_visuals(child)


func _bind_bird_rig(inst: Node3D) -> Dictionary:
	return {
		"head": inst.find_child("HeadPivot", true, false) as Node3D,
		"tail": inst.find_child("TailPivot", true, false) as Node3D,
		"l_in": inst.find_child("LeftInnerWing", true, false) as Node3D,
		"l_out": inst.find_child("LeftOuterWing", true, false) as Node3D,
		"r_in": inst.find_child("RightInnerWing", true, false) as Node3D,
		"r_out": inst.find_child("RightOuterWing", true, false) as Node3D,
	}


func _setup_s2_seabirds() -> void:
	birds_root = Node3D.new()
	birds_root.name = "G24Seabirds"
	add_child(birds_root)

	var sb: Dictionary = config.get("seabirds", {})
	var model_path := str(sb.get("modelPath", "res://assets/glb/seabird_gull.glb"))
	_gull_scene_root = _load_glb_node(model_path)
	if _gull_scene_root == null:
		push_warning("G24 seabird_gull.glb could not be loaded")
		return
	_configure_bird_visuals(_gull_scene_root)

	for loop in sb.get("soaringLoops", []):
		var inst := _gull_scene_root.duplicate() as Node3D
		inst.name = str(loop["id"])
		var s := float(loop.get("scale", 1.0))
		inst.scale = Vector3(s, s, s)
		birds_root.add_child(inst)
		var c: Array = loop["center"]
		soaring_birds.append({
			"id": str(loop["id"]),
			"node": inst,
			"rig": _bind_bird_rig(inst),
			"center": Vector3(float(c[0]), float(c[1]), float(c[2])),
			"rx": float(loop["rx"]),
			"rz": float(loop["rz"]),
			"speed": float(loop["speed"]),
			"phase": float(loop["phase"]),
			"bob_amp": float(loop.get("bobAmp", 1.0)),
			"figure8": bool(loop.get("figure8", false)),
			"flap_offset": _rng.randf_range(0.0, 9.0),
			"prev_pos": Vector3(float(c[0]), float(c[1]), float(c[2])),
			"prev_dir": Vector3(0.0, 0.0, -1.0),
			"bank": 0.0,
		})

	for pspec in sb.get("perched", []):
		var rock_id := str(pspec.get("rockId", ""))
		if not rock_anchors.has(rock_id):
			continue
		var inst := _gull_scene_root.duplicate() as Node3D
		inst.name = str(pspec["id"])
		var s := float(pspec.get("scale", 0.96))
		inst.scale = Vector3(s, s, s)
		var perch_pos: Vector3 = rock_anchors[rock_id]
		inst.position = perch_pos
		inst.rotation.y = float(pspec.get("yaw", 0.0))
		birds_root.add_child(inst)
		var ec: Array = pspec.get("escapeCenter", [18.0, 11.5, 14.0])
		perched_birds.append({
			"id": str(pspec["id"]),
			"node": inst,
			"rig": _bind_bird_rig(inst),
			"perch_pos": perch_pos,
			"perch_yaw": float(pspec.get("yaw", 0.0)),
			"escape_center": Vector3(float(ec[0]), float(ec[1]), float(ec[2])),
			"escape_radius": float(pspec.get("escapeRadius", 11.0)),
			"state": "perched", # perched | fleeing | returning
			"state_t": 0.0,
			"flight_phase": 0.0,
			"prev_pos": perch_pos,
		})

	# Real CC0 seagull field recording from bluetime@72c124f6 (AlienXXX, Freesound #798340)
	var call_path := str(sb.get("callAudioPath", "res://assets/audio/coast_gulls_cc0.mp3"))
	_gull_stream = _load_mp3_stream(call_path, false)
	if _gull_stream != null:
		gull_audio_player = AudioStreamPlayer3D.new()
		gull_audio_player.name = "SeabirdCalls3D"
		gull_audio_player.bus = "AmbienceOutdoor"
		gull_audio_player.stream = _gull_stream
		gull_audio_player.unit_size = 18.0
		gull_audio_player.max_distance = 88.0
		gull_audio_player.volume_db = -80.0
		add_child(gull_audio_player)
	_next_gull_call_at = 2.8


func _exit_tree() -> void:
	if _gull_scene_root != null and is_instance_valid(_gull_scene_root):
		_gull_scene_root.free()
		_gull_scene_root = null


func _setup_s3_surf() -> void:
	var sz: Dictionary = config.get("surfZone", {})
	if ocean_mat != null:
		var bounds: Array = sz.get("coveBounds", [-14.0, -32.0, 26.0, 28.0])
		ocean_mat.set_shader_parameter("g24_surf_enabled", true)
		ocean_mat.set_shader_parameter("g24_cove_bounds", Vector4(float(bounds[0]), float(bounds[1]), float(bounds[2]), float(bounds[3])))
		surf_shader_active = true

	_shore_spline.clear()
	for pt in sz.get("shorelineSpline", []):
		_shore_spline.append(Vector2(float(pt[0]), float(pt[1])))
	if _shore_spline.is_empty():
		_shore_spline.append(Vector2(5.0, 10.0))

	# Real CC0 coastal ocean swell field recording from bluetime@72c124f6 (SamsterBirdies, Freesound #578524)
	var swell_path := str(sz.get("swellAudioPath", "res://assets/audio/coast_swell_cc0.mp3"))
	_swell_stream = _load_mp3_stream(swell_path, true)
	if _swell_stream != null:
		swell_audio_player = AudioStreamPlayer3D.new()
		swell_audio_player.name = "CoastNearshoreSwell3D"
		swell_audio_player.bus = "AmbienceOutdoor"
		swell_audio_player.stream = _swell_stream
		swell_audio_player.unit_size = 11.0
		swell_audio_player.max_distance = surf_audio_max_m
		swell_audio_player.volume_db = -80.0
		swell_audio_player.position = Vector3(_shore_spline[0].x, WATERLINE_Y + 0.35, _shore_spline[0].y)
		add_child(swell_audio_player)
		swell_audio_player.play()


func _sample_ground(wx: float, wz: float) -> float:
	if world_loader != null and world_loader.has_method("sample_bed_height"):
		return float(world_loader.sample_bed_height(wx, wz))
	return 0.0


func _load_mp3_stream(res_path: String, loop_audio: bool) -> AudioStreamMP3:
	var bytes := FileAccess.get_file_as_bytes(res_path)
	if bytes.is_empty():
		return null
	var stream := AudioStreamMP3.new()
	stream.data = bytes
	stream.loop = loop_audio
	return stream


func set_paused(p: bool) -> void:
	paused = p
	if gull_audio_player != null and is_instance_valid(gull_audio_player):
		gull_audio_player.stream_paused = p
	if swell_audio_player != null and is_instance_valid(swell_audio_player):
		swell_audio_player.stream_paused = p


func stop_for_exit() -> void:
	_stopping = true
	for sp in [gull_audio_player, swell_audio_player]:
		if sp != null and is_instance_valid(sp):
			sp.stop()
			sp.stream = null
	if ocean_mat != null:
		ocean_mat.set_shader_parameter("g24_surf_enabled", false)


func update(delta: float, player_pos: Vector3, camera_pos: Vector3, weather: String, is_indoors: bool, water_mix: float) -> void:
	if _stopping or paused:
		return
	var dt := minf(delta, 0.05)
	_sim_time += dt
	_last_weather = weather
	_last_water_mix = water_mix
	_last_indoors = is_indoors

	var dist := Vector2(player_pos.x - anchor_xz.x, player_pos.z - anchor_xz.y).length()
	_last_dist_m = dist
	if budget_active and dist > suspend_radius_m:
		budget_active = false
		if birds_root != null:
			birds_root.visible = false
	elif not budget_active and dist < active_radius_m:
		budget_active = true
		if birds_root != null:
			birds_root.visible = true

	_update_s2_seabirds(dt, player_pos, camera_pos, weather, water_mix)
	_update_s3_surf(dt, player_pos, weather, water_mix)


func _eval_soaring_pos(b: Dictionary, t: float, weather_alt_boost: float) -> Vector3:
	var a := t * float(b.speed) + float(b.phase)
	var c: Vector3 = b.center
	var wx: float = c.x + cos(a) * float(b.rx)
	var wz: float = c.z + (sin(2.0 * a) * 0.55 if bool(b.figure8) else sin(a)) * float(b.rz)
	var wy: float = c.y + weather_alt_boost + sin(a * 1.7 + float(b.flap_offset)) * float(b.bob_amp)
	var min_clear := float(config.get("seabirds", {}).get("minGroundClearanceM", 4.2))
	var ground_y := maxf(WATERLINE_Y, _sample_ground(wx, wz))
	# Keep clear of cottage roof footprint
	if wx > -14.5 and wx < 2.0 and wz > -9.5 and wz < 3.0:
		ground_y = maxf(ground_y, 6.4)
	wy = maxf(wy, ground_y + min_clear)
	return Vector3(wx, wy, wz)


func _animate_flying_wings(rig: Dictionary, t: float, flap_offset: float, bank: float, force_flap := false) -> void:
	# Realistic coastal gull cadence: ~2.6s rhythmic flapping burst -> ~4.8s smooth M-arch glide
	var cycle_len := 8.6 if sea_art_a03_enabled else 7.4
	var flap_end := 2.45 if sea_art_a03_enabled else 3.0
	var flap_rate := 16.2 if sea_art_a03_enabled else 18.5
	var cycle := fmod(t + flap_offset, cycle_len)
	var flap_weight := 1.0 if force_flap else (1.0 - smoothstep(flap_end - 0.75, flap_end, cycle)) * smoothstep(0.0, 0.42, cycle)
	var stroke := sin((t + flap_offset) * flap_rate)
	var outer_lag := sin((t + flap_offset) * flap_rate - 0.92)
	var glide_breath := sin((t + flap_offset) * 1.45) * 0.055

	# Dihedral / M-arch in glide (inner slightly up, outer slightly drooped) + full flapping sweep
	var inner_roll := lerpf(0.16 + glide_breath, stroke * 0.58 + 0.05, flap_weight)
	var outer_roll := lerpf(-0.24 - glide_breath * 0.5, outer_lag * 0.48 - 0.14, flap_weight)

	if rig.l_in != null:
		rig.l_in.scale = Vector3.ONE
		rig.l_in.rotation = Vector3(0.0, 0.0, -inner_roll)
	if rig.l_out != null:
		rig.l_out.scale = Vector3.ONE
		rig.l_out.rotation = Vector3(0.0, 0.0, -outer_roll)
	if rig.r_in != null:
		rig.r_in.scale = Vector3.ONE
		rig.r_in.rotation = Vector3(0.0, 0.0, inner_roll)
	if rig.r_out != null:
		rig.r_out.scale = Vector3.ONE
		rig.r_out.rotation = Vector3(0.0, 0.0, outer_roll)
	if rig.tail != null:
		rig.tail.rotation = Vector3(-0.08 + 0.06 * absf(bank), 0.0, -bank * 0.25)
	if rig.head != null:
		rig.head.rotation = Vector3(0.0, sin((t + flap_offset) * 0.7) * 0.08, 0.0)


func _animate_perched_pose(rig: Dictionary, t: float) -> void:
	# Sleek folded wings swept smoothly back along the flanks (+Z in Godot space)
	if rig.l_in != null:
		rig.l_in.scale = Vector3(0.58, 0.85, 0.78)
		rig.l_in.rotation = Vector3(0.06, 1.46, 0.24)
	if rig.l_out != null:
		rig.l_out.scale = Vector3(0.62, 0.85, 0.78)
		rig.l_out.rotation = Vector3(0.0, 0.16, 0.08)
	if rig.r_in != null:
		rig.r_in.scale = Vector3(0.58, 0.85, 0.78)
		rig.r_in.rotation = Vector3(0.06, -1.46, -0.24)
	if rig.r_out != null:
		rig.r_out.scale = Vector3(0.62, 0.85, 0.78)
		rig.r_out.rotation = Vector3(0.0, -0.16, -0.08)
	if rig.tail != null:
		rig.tail.rotation = Vector3(-0.18, 0.0, 0.0)
	if rig.head != null:
		var look_yaw := sin(t * 0.55) * 0.38 + sin(t * 1.37) * 0.14
		var look_pitch := sin(t * 0.82) * 0.06
		rig.head.rotation = Vector3(look_pitch, look_yaw, 0.0)


func _update_s2_seabirds(dt: float, player_pos: Vector3, camera_pos: Vector3, weather: String, water_mix: float) -> void:
	if birds_root == null:
		return
	var storm_roost := (weather == "night")
	var show_birds := budget_active and not storm_roost
	birds_root.visible = show_birds
	if not show_birds:
		if gull_audio_player != null and gull_audio_player.playing:
			gull_audio_player.stop()
		return

	var weather_alt_boost := 1.8 if weather == "overcast" else 0.0
	var min_cam := float(config.get("seabirds", {}).get("minCameraAvoidM", 4.0))

	for b in soaring_birds:
		var node: Node3D = b.node
		if not is_instance_valid(node):
			continue
		var pos := _eval_soaring_pos(b, _sim_time, weather_alt_boost)
		var next_pos := _eval_soaring_pos(b, _sim_time + 0.15, weather_alt_boost)
		var cam_dist := pos.distance_to(camera_pos)
		if cam_dist < min_cam:
			pos.y += (min_cam - cam_dist) + 1.2
			next_pos.y += (min_cam - cam_dist) + 1.2
		var dir := (next_pos - pos).normalized()
		if dir.length_squared() < 0.001:
			dir = Vector3(0.0, 0.0, -1.0)
		var prev_dir: Vector3 = b.prev_dir
		var turn_rate := prev_dir.cross(dir).y / maxf(dt, 0.016)
		var target_bank := clampf(turn_rate * (1.05 if sea_art_a03_enabled else 0.9), -0.48, 0.48)
		b.bank = lerpf(float(b.bank), target_bank, clampf(dt * (2.6 if sea_art_a03_enabled else 4.0), 0.0, 1.0))

		node.position = pos
		node.look_at(pos + dir * 2.0, Vector3.UP)
		node.rotate_object_local(Vector3.FORWARD, float(b.bank))
		_animate_flying_wings(b.rig, _sim_time, float(b.flap_offset), float(b.bank), false)
		b.prev_pos = pos
		b.prev_dir = dir

	var flush_dist := float(config.get("seabirds", {}).get("flushDistanceM", 5.5))
	for pb in perched_birds:
		var node: Node3D = pb.node
		if not is_instance_valid(node):
			continue
		var dist_to_perch := player_pos.distance_to(pb.perch_pos)
		if pb.state == "perched":
			node.position = pb.perch_pos + Vector3(0.0, sin(_sim_time * 1.8) * 0.004, 0.0)
			node.rotation = Vector3(0.0, float(pb.perch_yaw), 0.0)
			_animate_perched_pose(pb.rig, _sim_time)
			if dist_to_perch < flush_dist:
				pb.state = "fleeing"
				pb.state_t = 0.0
				pb.flight_phase = 0.0
		elif pb.state == "fleeing":
			pb.state_t = float(pb.state_t) + dt
			pb.flight_phase = float(pb.flight_phase) + dt * 0.36
			var blend := clampf(float(pb.state_t) / 2.2, 0.0, 1.0)
			var ec: Vector3 = pb.escape_center
			var r := float(pb.escape_radius)
			var orbit_pos := Vector3(
				ec.x + cos(float(pb.flight_phase)) * r,
				ec.y + sin(float(pb.flight_phase) * 1.4) * 1.1,
				ec.z + sin(float(pb.flight_phase)) * r
			)
			var pos: Vector3 = pb.perch_pos.lerp(orbit_pos, smoothstep(0.0, 1.0, blend))
			var dir := (pos - Vector3(pb.prev_pos)).normalized()
			node.position = pos
			if dir.length_squared() > 0.001 and absf(dir.dot(Vector3.UP)) < 0.96:
				node.look_at(pos + dir * 2.0, Vector3.UP)
			_animate_flying_wings(pb.rig, _sim_time, 1.3, 0.22, blend < 0.85)
			pb.prev_pos = pos
			if float(pb.state_t) > 10.0 and dist_to_perch > 12.0:
				pb.state = "returning"
				pb.state_t = 0.0
				pb.return_from = pos
		elif pb.state == "returning":
			pb.state_t = float(pb.state_t) + dt
			var u := clampf(float(pb.state_t) / 3.2, 0.0, 1.0)
			var pos: Vector3 = Vector3(pb.return_from).lerp(pb.perch_pos, smoothstep(0.0, 1.0, u))
			pos.y += sin(u * PI) * 1.6
			var dir := (pos - Vector3(pb.prev_pos)).normalized()
			node.position = pos
			if dir.length_squared() > 0.001 and absf(dir.dot(Vector3.UP)) < 0.96:
				node.look_at(pos + dir * 2.0, Vector3.UP)
			_animate_flying_wings(pb.rig, _sim_time, 0.4, 0.0, u > 0.65)
			pb.prev_pos = pos
			if u >= 1.0:
				pb.state = "perched"

	# Spatialized low-frequency CC0 gull calls (never overpowering ocean surf or cat purr)
	if gull_audio_player != null and _gull_stream != null:
		if water_mix > 0.25:
			if gull_audio_player.playing:
				gull_audio_player.stop()
			return
		if gull_audio_player.playing:
			if _gull_call_end_at > 0.0 and _sim_time >= _gull_call_end_at:
				gull_audio_player.stop()
				_gull_call_end_at = -1.0
			else:
				# Gentle fade-out over the last 0.6s of the call phrase
				var rem := _gull_call_end_at - _sim_time
				var env := clampf(rem / 0.6, 0.02, 1.0)
				gull_audio_player.volume_db = _gull_base_db + linear_to_db(env)
		elif _sim_time >= _next_gull_call_at and not soaring_birds.is_empty():
			var idx := _rng.randi_range(0, soaring_birds.size() - 1)
			var caller: Node3D = soaring_birds[idx].node
			if is_instance_valid(caller) and caller.visible:
				gull_audio_player.global_position = caller.global_position
				gull_audio_player.pitch_scale = _rng.randf_range(0.95, 1.05)
				_gull_base_db = (-13.5 if weather == "day" else -16.5) if sea_art_a03_enabled else (-12.0 if weather == "day" else -15.0)
				gull_audio_player.volume_db = _gull_base_db
				# Start from varied offset inside the 10s CC0 clip and play a brief 3.2-4.6s phrase
				var start_sec := _rng.randf_range(0.0, 5.0)
				var dur_sec := _rng.randf_range(3.2, 4.6)
				gull_audio_player.play(start_sec)
				_gull_call_end_at = _sim_time + dur_sec
				gull_calls_played += 1
				var gap := (_rng.randf_range(15.0, 26.0) if weather == "day" else _rng.randf_range(24.0, 36.0)) if sea_art_a03_enabled else (_rng.randf_range(13.0, 23.0) if weather == "day" else _rng.randf_range(22.0, 34.0))
				_next_gull_call_at = _sim_time + dur_sec + gap


func _closest_shoreline_xz(px: float, pz: float) -> Vector2:
	var p := Vector2(px, pz)
	var best := _shore_spline[0]
	var best_d2 := p.distance_squared_to(best)
	for i in range(_shore_spline.size() - 1):
		var a := _shore_spline[i]
		var b := _shore_spline[i + 1]
		var ab := b - a
		var len2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / maxf(len2, 0.0001), 0.0, 1.0)
		var q := a + ab * t
		var d2 := p.distance_squared_to(q)
		if d2 < best_d2:
			best_d2 = d2
			best = q
	return best


func _update_s3_surf(dt: float, player_pos: Vector3, weather: String, water_mix: float) -> void:
	if swell_audio_player == null or not is_instance_valid(swell_audio_player):
		return
	var shore_xz := _closest_shoreline_xz(player_pos.x, player_pos.z)
	_last_surf_point = Vector3(shore_xz.x, WATERLINE_Y + 0.35, shore_xz.y)
	swell_audio_player.global_position = _last_surf_point

	var dist_to_shore := Vector2(player_pos.x - shore_xz.x, player_pos.z - shore_xz.y).length()
	var in_range := budget_active and dist_to_shore < surf_audio_max_m and water_mix < 0.88
	var target_db := -80.0
	if in_range:
		var base_db := -10.5
		if weather == "overcast":
			base_db = -8.5
		elif weather == "night":
			base_db = -6.8
		# Subtle gentle surge rhythm synced with coastal surf pace + smooth fade near outer range
		var edge_fade := 1.0 - smoothstep(surf_audio_max_m * 0.65, surf_audio_max_m, dist_to_shore)
		var surge_mod := 0.85 * sin(_sim_time * 0.46)
		if sea_art_a03_enabled:
			# SEA-ART-A03 (G24-COAST-LIFE-AV): Organic wave-set surf dynamics + clear day/storm/indoor contrast
			if weather == "day":
				base_db = -8.8
			elif weather == "overcast":
				base_db = -7.4
			elif weather == "night":
				base_db = -5.2
			var set_pulse := 0.5 + 0.5 * sin(_sim_time * 0.27)
			var wave_crest := sin(_sim_time * 0.72 + 0.4 * sin(_sim_time * 0.19))
			surge_mod = (1.65 if weather == "day" else 2.45) * wave_crest * (0.55 + 0.45 * set_pulse)
			if _last_indoors:
				base_db -= 3.2
			swell_audio_player.pitch_scale = (0.985 if weather == "day" else 0.945) + 0.022 * wave_crest
		target_db = lerpf(-38.0, base_db + surge_mod, edge_fade)
		if not swell_audio_player.playing:
			swell_audio_player.play()
	_last_swell_db = lerpf(_last_swell_db, target_db, clampf(dt * 4.5, 0.0, 1.0))
	swell_audio_player.volume_db = _last_swell_db
	if not in_range and _last_swell_db <= -72.0 and swell_audio_player.playing:
		swell_audio_player.stop()


func get_status() -> Dictionary:
	var active_birds := 0
	var bird_positions: Array = []
	for b in soaring_birds:
		if is_instance_valid(b.node) and b.node.is_visible_in_tree():
			active_birds += 1
			var p: Vector3 = b.node.global_position
			bird_positions.append({"id": b.id, "mode": "soaring", "xyz": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]})
	for pb in perched_birds:
		if is_instance_valid(pb.node) and pb.node.is_visible_in_tree():
			active_birds += 1
			var p: Vector3 = pb.node.global_position
			bird_positions.append({"id": pb.id, "mode": pb.state, "xyz": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]})
	return {
		"enabled": true,
		"budgetActive": budget_active,
		"paused": paused,
		"weather": _last_weather,
		"distanceFromCoastM": snappedf(_last_dist_m, 0.01),
		"shoreRocksMounted": rock_count,
		"shoreGrassMounted": grass_count,
		"seabirdsMounted": soaring_birds.size() + perched_birds.size(),
		"seabirdsVisible": active_birds,
		"seabirds": bird_positions,
		"gullCallsPlayed": gull_calls_played,
		"gullAudioPlaying": gull_audio_player != null and is_instance_valid(gull_audio_player) and gull_audio_player.playing,
		"surfShaderActive": surf_shader_active,
		"swellAudioPlaying": swell_audio_player != null and is_instance_valid(swell_audio_player) and swell_audio_player.playing,
		"swellVolumeDb": snappedf(_last_swell_db, 0.1),
		"surfAudioPoint": [snappedf(_last_surf_point.x, 0.01), snappedf(_last_surf_point.y, 0.01), snappedf(_last_surf_point.z, 0.01)],
	}
