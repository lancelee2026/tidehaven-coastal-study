extends Node3D
class_name CoastalBicycle
## TE-G29 · One player-owned coastal cruiser bicycle for voluntary natural commuting
## between the private cottage, Windchime Slope road, and Saltwind Street town.
## Single persistent state source ("cottage_coastal_bicycle"), zero survival pressure,
## solid physics collision, safe multi-candidate dismount, and zero camera bob/roll.

const ID := "cottage_coastal_bicycle"
const GLB_PATH := "res://assets/town/coastal_bicycle_g29_cc0.glb"
const BIKE_LAYER := 64
const MOUNT_RADIUS := 42.0
const RELEASE_RADIUS := 54.0
const MOUNT_DISTANCE := 2.60
const WHEEL_RADIUS := 0.33

# Default cottage side-yard park spot: flat sunlit yard shoulder beside cottage drive,
# immediately visible outside the front door without blocking the walking path or bluff edge.
const HOME_PARK_XZ := Vector2(-3.20, 4.25)
const HOME_PARK_YAW := 1.65

# Suggested Saltwind Street public plaza west pocket (player can park anywhere safe).
const TOWN_PARK_SUGGESTED_XZ := Vector2(-32.45, -188.20)
const TOWN_PARK_SUGGESTED_YAW := -0.18

# Comfortable, cozy coastal cruising dynamics (no arcade snapping, no nausea).
const CRUISE_SPEED := 4.55
const BRISK_SPEED := 5.35
const REVERSE_SPEED := 1.45
const ACCEL_RATE := 3.60
const COAST_DECEL := 2.35
const BRAKE_DECEL := 10.50
const MAX_STEER_ANGLE := 0.46
const LOW_SPEED_TURN_RATE := 1.65
const HIGH_SPEED_TURN_RATE := 1.18
const STANDSTILL_TURN_RATE := 0.55

# Seat & first-person riding eye alignment (rider sits at saddle Z=-0.30; head at Y=1.38 -> clean view over bars, bell & basket).
const RIDER_SEAT_LOCAL := Vector3(0.0, 0.0, -0.30)
const WATER_DRY_MARGIN := 0.36
const DISMOUNT_WATER_MARGIN := 0.28

var town
var worlds
var reef
var anchor: Vector3 = Vector3.ZERO
var yaw: float = HOME_PARK_YAW
var speed: float = 0.0
var steer_angle: float = 0.0
var wheel_spin: float = 0.0
var crank_spin: float = 0.0
var visual_pitch: float = 0.0
var kickstand_fold: float = 0.0
var notice: String = ""
var notice_timer: float = 0.0
var mounts: int = 0
var releases: int = 0
var bell_rings: int = 0
var total_distance_ridden: float = 0.0
var _last_safe_stand_pos: Vector3 = Vector3(-4.05, 2.68, 4.25)

var body: CharacterBody3D = null
var _visual_root: Node3D = null
var _fork_node: Node3D = null
var _front_wheel: Node3D = null
var _rear_wheel: Node3D = null
var _crank_node: Node3D = null
var _kickstand_node: Node3D = null

var _paused: bool = false
var _must_release_controls: bool = true
var _dismount_shape: CapsuleShape3D = null
var _dismount_query: PhysicsShapeQueryParameters3D = null
var _bell_player: AudioStreamPlayer3D = null
var _roll_player: AudioStreamPlayer3D = null
var _bell_stream: AudioStreamWAV = null
var _roll_stream: AudioStreamWAV = null


func setup(port, loader) -> void:
	town = port
	worlds = loader
	reef = worlds.reef_water if worlds != null else null
	_dismount_shape = CapsuleShape3D.new()
	_dismount_shape.radius = 0.34
	_dismount_shape.height = 1.72
	_dismount_query = PhysicsShapeQueryParameters3D.new()
	_dismount_query.shape = _dismount_shape
	_dismount_query.collision_mask = 1 | 32 | BIKE_LAYER
	_bell_stream = _build_bell_stream()
	_roll_stream = _build_roll_stream()
	reset_pose()


func reset_pose() -> void:
	var gy := _sample_ground_y(HOME_PARK_XZ.x, HOME_PARK_XZ.y)
	anchor = Vector3(HOME_PARK_XZ.x, gy, HOME_PARK_XZ.y)
	yaw = HOME_PARK_YAW
	_last_safe_stand_pos = Vector3(HOME_PARK_XZ.x - 1.15, gy, HOME_PARK_XZ.y - 0.55)
	stop()
	if body != null and is_instance_valid(body):
		body.global_position = anchor
		body.rotation = Vector3(0.0, yaw, 0.0)


func stop() -> void:
	speed = 0.0
	steer_angle = 0.0
	_must_release_controls = true
	if _roll_player != null and is_instance_valid(_roll_player) and _roll_player.playing:
		_roll_player.stop()


func set_paused(paused: bool) -> void:
	_paused = paused
	if paused:
		stop()
		if _bell_player != null and is_instance_valid(_bell_player) and _bell_player.playing:
			_bell_player.stop()


func stop_for_exit() -> void:
	_paused = true
	stop()
	if _bell_player != null and is_instance_valid(_bell_player):
		_bell_player.stop()
	if _roll_player != null and is_instance_valid(_roll_player):
		_roll_player.stop()
	if body != null and is_instance_valid(body):
		_release()


func snapshot() -> Dictionary:
	return {
		"id": ID,
		"xz": [snapped(anchor.x, 0.001), snapped(anchor.z, 0.001)],
		"yaw": snapped(yaw, 0.0001),
	}


static func validate_snapshot(saved: Variant) -> bool:
	if not saved is Dictionary or saved.get("id") != ID:
		return false
	var xz: Variant = saved.get("xz")
	var heading: Variant = saved.get("yaw")
	if not xz is Array or xz.size() != 2:
		return false
	for component in [xz[0], xz[1], heading]:
		if typeof(component) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(component)):
			return false
	var sx := float(xz[0])
	var sz := float(xz[1])
	var syaw := float(heading)
	if sx < -160.0 or sx > 120.0 or sz < -320.0 or sz > 120.0 or absf(syaw) > PI + 0.001:
		return false
	return true


func restore(saved: Dictionary) -> void:
	reset_pose()
	if not saved.is_empty() and validate_snapshot(saved):
		var sx := float(saved["xz"][0])
		var sz := float(saved["xz"][1])
		var syaw := wrapf(float(saved["yaw"]), -PI, PI)
		var gy := _sample_ground_y(sx, sz)
		var cand := Vector3(sx, gy, sz)
		if gy > _waterline() + WATER_DRY_MARGIN * 0.7 and not _is_indoor_point(cand):
			anchor = cand
			yaw = syaw
			_last_safe_stand_pos = anchor + Basis(Vector3.UP, yaw) * Vector3(-1.0, 0.0, 0.0)
	if body != null and is_instance_valid(body):
		body.global_position = anchor
		body.rotation = Vector3(0.0, yaw, 0.0)
		_sync_articulation(0.0, false)


func _waterline() -> float:
	if reef != null and is_instance_valid(reef) and reef.has_method("waterline"):
		return float(reef.waterline())
	return 0.034


func _sample_ground_y(x: float, z: float) -> float:
	var best_y := -INF
	if town != null and is_instance_valid(town):
		if town.has_method("supported_height"):
			best_y = float(town.supported_height(x, z))
		elif town.sample_terrain.is_valid():
			best_y = float(town.sample_terrain.call(x, z))
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var rq := PhysicsRayQueryParameters3D.create(Vector3(x, maxf(best_y, 0.0) + 6.0, z), Vector3(x, -6.0, z))
			rq.collision_mask = 1
			var hit := space.intersect_ray(rq)
			if not hit.is_empty():
				var hy: float = float((hit["position"] as Vector3).y)
				if hy > -5.0 and (best_y == -INF or absf(hy - best_y) < 4.0 or hy > best_y):
					return hy
	return best_y if best_y > -50.0 else 2.68


func _xz_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _is_indoor_point(point: Vector3) -> bool:
	# 1. Private cottage interior footprint (keep bike strictly outside the cottage).
	if point.x >= -9.15 and point.x <= -1.65 and point.z >= -5.75 and point.z <= 0.35 and point.y < 6.5:
		return true
	# 2. Town buildings & shops (both legacy/canonical region bounds and R01 production buildings).
	if town != null and is_instance_valid(town):
		if town.has_method("building_at"):
			if not str(town.building_at(point + Vector3(0.0, 0.55, 0.0))).is_empty():
				return true
		if "production_buildings" in town and town.production_buildings is Dictionary:
			for record in town.production_buildings.values():
				var lot: Node3D = record.get("node")
				var spec: Dictionary = record.get("spec", {})
				if lot == null or not is_instance_valid(lot):
					continue
				var sz_arr: Array = spec.get("size", [0.0, 0.0])
				if sz_arr.size() < 2:
					continue
				var local := lot.to_local(point)
				var hw := float(sz_arr[0]) * 0.5 + 0.25
				var hd := float(sz_arr[1]) * 0.5 + 0.25
				var wh := float(spec.get("wallHeight", 4.5))
				if absf(local.x) <= hw and absf(local.z) <= hd and local.y >= -0.4 and local.y <= wh:
					return true
	return false


func _mount() -> void:
	if body != null and is_instance_valid(body):
		return
	var packed := load(GLB_PATH) as PackedScene
	if packed == null:
		push_error("G29 failed to load bicycle asset: " + GLB_PATH)
		return
	var visual := packed.instantiate() as Node3D
	if visual == null:
		return

	body = CharacterBody3D.new()
	body.name = ID
	body.collision_layer = BIKE_LAYER
	body.collision_mask = 1 | 32
	body.floor_max_angle = deg_to_rad(46.0)
	body.floor_constant_speed = true
	body.floor_snap_length = 0.32
	body.safe_margin = 0.02
	body.wall_min_slide_angle = deg_to_rad(15.0)

	var col := CollisionShape3D.new()
	col.name = "RiderCenterCol"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.30
	cap.height = 1.62
	col.shape = cap
	col.position = Vector3(0.0, 0.81, 0.0)
	body.add_child(col)

	var front_col := CollisionShape3D.new()
	front_col.name = "FrontBasketWheelCol"
	var fcap := CapsuleShape3D.new()
	fcap.radius = 0.28
	fcap.height = 0.96
	front_col.shape = fcap
	front_col.position = Vector3(0.0, 0.60, 0.48)
	body.add_child(front_col)

	var rear_col := CollisionShape3D.new()
	rear_col.name = "RearRackWheelCol"
	var rcap := CapsuleShape3D.new()
	rcap.radius = 0.24
	rcap.height = 0.88
	rear_col.shape = rcap
	rear_col.position = Vector3(0.0, 0.56, -0.46)
	body.add_child(rear_col)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	_visual_root.add_child(visual)
	body.add_child(_visual_root)

	_fork_node = visual.find_child("BikeForkSteering", true, false) as Node3D
	_front_wheel = visual.find_child("BikeFrontWheel", true, false) as Node3D
	_rear_wheel = visual.find_child("BikeRearWheel", true, false) as Node3D
	_crank_node = visual.find_child("BikeCrankset", true, false) as Node3D
	_kickstand_node = visual.find_child("BikeKickstand", true, false) as Node3D

	_bell_player = AudioStreamPlayer3D.new()
	_bell_player.name = "BellAudio"
	_bell_player.stream = _bell_stream
	_bell_player.volume_db = -10.5
	_bell_player.max_distance = 22.0
	_bell_player.position = Vector3(0.0, 1.0, 0.36)
	body.add_child(_bell_player)

	_roll_player = AudioStreamPlayer3D.new()
	_roll_player.name = "RollAudio"
	_roll_player.stream = _roll_stream
	_roll_player.volume_db = -26.0
	_roll_player.max_distance = 14.0
	_roll_player.position = Vector3(0.0, 0.34, 0.0)
	body.add_child(_roll_player)

	add_child(body)
	var gy := _sample_ground_y(anchor.x, anchor.z)
	anchor.y = gy
	body.global_position = anchor
	body.rotation = Vector3(0.0, yaw, 0.0)
	if town != null and is_instance_valid(town):
		town.records[ID] = {"node": body, "role": "bicycle"}
	mounts += 1
	_sync_articulation(0.0, false)


func _release() -> void:
	if body == null or not is_instance_valid(body):
		return
	if town != null and is_instance_valid(town):
		town.records.erase(ID)
	if _roll_player != null and is_instance_valid(_roll_player):
		_roll_player.stop()
	if _bell_player != null and is_instance_valid(_bell_player):
		_bell_player.stop()
	remove_child(body)
	body.queue_free()
	body = null
	_visual_root = null
	_fork_node = null
	_front_wheel = null
	_rear_wheel = null
	_crank_node = null
	_kickstand_node = null
	_bell_player = null
	_roll_player = null
	releases += 1


func forward() -> Vector3:
	return Basis(Vector3.UP, yaw).z


func seat_world_feet() -> Vector3:
	return anchor + Basis(Vector3.UP, yaw) * RIDER_SEAT_LOCAL


func can_mount(player: PlayerController) -> bool:
	if player == null or body == null or not is_instance_valid(body):
		return false
	if player.bike_riding or player.boat_riding or player.is_seated:
		return false
	if player.water_mode != player.WaterMode.LAND:
		return false
	var bike_center := anchor + Vector3(0.0, 0.72, 0.0)
	if _xz_distance(anchor, player.global_position) > MOUNT_DISTANCE:
		return false
	var ray: Dictionary = player.get_aim_ray()
	var origin: Vector3 = ray["origin"]
	var dir: Vector3 = ray["dir"]
	var to_bike := (bike_center - origin).normalized()
	if dir.dot(to_bike) < 0.74:
		return false
	var space := get_world_3d().direct_space_state
	if space != null:
		var rq := PhysicsRayQueryParameters3D.create(origin, bike_center)
		rq.collision_mask = 1
		var hit := space.intersect_ray(rq)
		if not hit.is_empty():
			var dist_hit: float = origin.distance_to(hit["position"])
			if dist_hit + 0.25 < origin.distance_to(bike_center):
				return false
	return true


func prompt(player: PlayerController) -> String:
	if player == null or body == null or not is_instance_valid(body):
		return ""
	if player.bike_riding:
		if not notice.is_empty():
			return notice
		return "按 E 停车下车 · WASD 骑行 · Shift 轻快 · Space 刹车 · B 车铃"
	if can_mount(player):
		return "按 E 骑上海岸自行车"
	return ""


func mount(player: PlayerController) -> bool:
	if not can_mount(player):
		return false
	_last_safe_stand_pos = player.global_position
	speed = 0.0
	steer_angle = 0.0
	notice = ""
	notice_timer = 0.0
	_must_release_controls = true
	# Player forward is -Z; bicycle forward is +Z -> player yaw = bike yaw + PI.
	player.enter_bike(seat_world_feet(), wrapf(yaw + PI, -PI, PI))
	return true


func find_safe_dismount_pos(player: PlayerController) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var waterline := _waterline()
	var basis := Basis(Vector3.UP, yaw)
	var seat_eye := seat_world_feet() + Vector3(0.0, 1.35, 0.0)
	var offsets := [
		Vector3(-0.98, 0.0, 0.0),
		Vector3(0.98, 0.0, 0.0),
		Vector3(-0.95, 0.0, -0.78),
		Vector3(0.95, 0.0, -0.78),
		Vector3(0.0, 0.0, -1.42),
		Vector3(-1.35, 0.0, 0.25),
		Vector3(1.35, 0.0, 0.25),
	]
	for off: Vector3 in offsets:
		var probe_xz := anchor + basis * off
		var rq := PhysicsRayQueryParameters3D.create(
			Vector3(probe_xz.x, anchor.y + 1.85, probe_xz.z),
			Vector3(probe_xz.x, anchor.y - 2.20, probe_xz.z)
		)
		rq.collision_mask = 1
		var hit := space.intersect_ray(rq)
		if hit.is_empty():
			continue
		var ground_pos: Vector3 = hit["position"]
		var ground_normal: Vector3 = hit["normal"]
		if ground_pos.y <= waterline + DISMOUNT_WATER_MARGIN:
			continue
		if absf(ground_pos.y - anchor.y) > 0.72:
			continue
		if ground_normal.y < 0.72:
			continue
		var cand := Vector3(probe_xz.x, ground_pos.y + 0.02, probe_xz.z)
		if _is_indoor_point(cand):
			continue
		# Ensure clear line-of-sight from seat to candidate chest (never dismount through a wall).
		var los := PhysicsRayQueryParameters3D.create(seat_eye, cand + Vector3(0.0, 1.15, 0.0))
		los.collision_mask = 1
		if not space.intersect_ray(los).is_empty():
			continue
		# Ensure full standing player capsule clearance against walls, rocks, NPCs, boat, AND bicycle!
		_dismount_query.transform = Transform3D(Basis.IDENTITY, cand + Vector3(0.0, 0.90, 0.0))
		_dismount_query.exclude = [player.get_rid()] if player != null else []
		var overlaps := space.intersect_shape(_dismount_query, 4)
		if overlaps.is_empty():
			return {"ok": true, "pos": cand}
	return {"ok": false, "pos": _last_safe_stand_pos}


func dismount(player: PlayerController) -> Dictionary:
	if player == null or not player.bike_riding:
		return {"ok": false, "reason": "NOT_RIDING", "message": ""}
	var check := find_safe_dismount_pos(player)
	if not bool(check.get("ok", false)):
		notice = "周边空间受阻，请稍微移动或倒车后再下车"
		notice_timer = 2.6
		return {"ok": false, "reason": "DISMOUNT_BLOCKED", "message": notice}
	var safe_pos: Vector3 = check["pos"]
	stop()
	notice = ""
	notice_timer = 0.0
	_last_safe_stand_pos = safe_pos
	player.leave_bike(safe_pos)
	_sync_articulation(0.0, false)
	return {"ok": true, "reason": "", "message": "已停稳自行车"}


func ring_bell() -> void:
	if _paused or _bell_player == null or not is_instance_valid(_bell_player):
		return
	bell_rings += 1
	_bell_player.pitch_scale = randf_range(0.985, 1.015)
	_bell_player.play()


func _set_notice(text: String, duration: float = 2.2) -> void:
	notice = text
	notice_timer = duration


func physics_step(player: PlayerController, delta: float, blocked: bool) -> void:
	if player == null:
		return
	var riding := player.bike_riding
	var distance := _xz_distance(anchor, player.global_position)
	if body == null and (riding or distance <= MOUNT_RADIUS):
		_mount()
	elif body != null and not riding and distance >= RELEASE_RADIUS:
		_release()

	if notice_timer > 0.0:
		notice_timer = maxf(0.0, notice_timer - delta)
		if notice_timer <= 0.0:
			notice = ""

	if body == null or not is_instance_valid(body):
		return

	if riding:
		var input_blocked := _paused or blocked or not player.mouse_captured or not get_window().has_focus()
		_drive(player, delta, input_blocked)
		_sync_articulation(delta, true)
		_update_roll_audio(true, input_blocked)
		# Keep rider anchored comfortably to saddle; ZERO camera bobbing, ZERO forced roll!
		player.global_position = seat_world_feet()
		player.velocity = Vector3.ZERO
	else:
		speed = 0.0
		steer_angle = lerpf(steer_angle, 0.0, 1.0 - exp(-6.0 * delta))
		_sync_articulation(delta, false)
		_update_roll_audio(false, true)


func _drive(player: PlayerController, delta: float, blocked: bool) -> void:
	if blocked:
		speed = move_toward(speed, 0.0, BRAKE_DECEL * delta)
		steer_angle = lerpf(steer_angle, 0.0, 1.0 - exp(-8.0 * delta))
		_must_release_controls = true
		return

	var w_down := Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)
	var s_down := Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)
	var a_down := Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)
	var d_down := Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)
	var brake_down := Input.is_key_pressed(KEY_SPACE)
	var brisk_down := Input.is_key_pressed(KEY_SHIFT)

	var throttle := float(w_down) - float(s_down)
	var steer_input := float(a_down) - float(d_down)

	if _must_release_controls:
		if throttle == 0.0 and steer_input == 0.0 and not brake_down:
			_must_release_controls = false
		return

	# Gentle slope grade effect (natural uphill/downhill feel without stalling on Windchime Slope).
	var fwd := forward()
	var slope_sin := 0.0
	if body.is_on_floor():
		var fn := body.get_floor_normal()
		slope_sin = clampf(-fn.dot(fwd), -0.35, 0.35)
	var slope_accel := clampf(-slope_sin * 2.2, -1.15, 0.75)

	# Speed integration with responsive braking & smooth coasting.
	if brake_down:
		speed = move_toward(speed, 0.0, BRAKE_DECEL * delta)
	elif throttle > 0.0:
		if speed < -0.1:
			speed = move_toward(speed, 0.0, BRAKE_DECEL * delta)
		else:
			var top_spd := BRISK_SPEED if brisk_down else CRUISE_SPEED
			var target_spd := clampf(top_spd + slope_accel * 0.45, 3.1, BRISK_SPEED + 0.35)
			speed = move_toward(speed, target_spd, ACCEL_RATE * delta)
	elif throttle < 0.0:
		if speed > 0.25:
			speed = move_toward(speed, 0.0, BRAKE_DECEL * delta)
		else:
			speed = move_toward(speed, -REVERSE_SPEED, ACCEL_RATE * 0.85 * delta)
	else:
		speed = move_toward(speed, 0.0, COAST_DECEL * delta)

	# Steering angle & smooth turning rate.
	var target_steer := steer_input * MAX_STEER_ANGLE
	steer_angle = lerpf(steer_angle, target_steer, 1.0 - exp(-7.5 * delta))

	var speed_abs := absf(speed)
	var yaw_rate := 0.0
	if speed_abs > 0.12:
		var spd_ratio := clampf(speed_abs / CRUISE_SPEED, 0.0, 1.0)
		var turn_gain := lerpf(LOW_SPEED_TURN_RATE, HIGH_SPEED_TURN_RATE, spd_ratio)
		var dir_sign := 1.0 if speed >= 0.0 else -1.0
		yaw_rate = (steer_angle / MAX_STEER_ANGLE) * turn_gain * dir_sign
	elif absf(steer_input) > 0.05:
		# Gentle standstill shimmy so rider never feels trapped near curbs/walls.
		yaw_rate = steer_input * STANDSTILL_TURN_RATE

	var delta_yaw := yaw_rate * delta
	yaw = wrapf(yaw + delta_yaw, -PI, PI)
	# Gently align rider's base yaw with steering turn; mouse look remains 100% free!
	player.rotation.y = wrapf(player.rotation.y + delta_yaw, -PI, PI)

	# Predictive safety checks BEFORE advancing into water or indoors.
	var next_fwd := forward()
	var lookahead_dist := clampf(absf(speed) * delta + 0.62, 0.55, 1.35)
	var move_sign := 1.0 if speed >= 0.0 else -1.0
	var probe_pos := anchor + next_fwd * (move_sign * lookahead_dist)
	var probe_y := _sample_ground_y(probe_pos.x, probe_pos.z)
	if absf(speed) > 0.04:
		if probe_y <= _waterline() + WATER_DRY_MARGIN and probe_y <= anchor.y + 0.02:
			speed = 0.0
			_set_notice("前方为水域，自行车只能在干地上骑行")
		elif _is_indoor_point(Vector3(probe_pos.x, probe_y, probe_pos.z)):
			speed = 0.0
			_set_notice("请先在室外停车下车再进入室内")

	# Execute grounded CharacterBody3D physics step (solid wall/rock/door/NPC/boat collision).
	var prev_pos := body.global_position
	var vy := body.velocity.y
	if not body.is_on_floor():
		vy = maxf(vy - 18.0 * delta, -16.0)
	else:
		vy = -0.35
	body.velocity = Vector3(next_fwd.x * speed, vy, next_fwd.z * speed)
	body.rotation = Vector3(0.0, yaw, 0.0)
	body.move_and_slide()

	# Smooth 26-inch wheel step-up over minor road-deck seams (<= 0.20 m only; walls/rocks/doors remain 100% solid).
	var post_pos := body.global_position
	var step_moved := Vector2(post_pos.x - prev_pos.x, post_pos.z - prev_pos.z).length()
	if absf(speed) > 0.35 and body.is_on_wall() and step_moved < absf(speed) * delta * 0.45:
		var step_dir := next_fwd * move_sign
		var ahead_xz := prev_pos + step_dir * 0.44
		var space := get_world_3d().direct_space_state
		if space != null:
			var rq := PhysicsRayQueryParameters3D.create(
				Vector3(ahead_xz.x, prev_pos.y + 0.34, ahead_xz.z),
				Vector3(ahead_xz.x, prev_pos.y - 0.10, ahead_xz.z)
			)
			rq.collision_mask = 1
			var hit := space.intersect_ray(rq)
			if not hit.is_empty():
				var hy: float = float((hit["position"] as Vector3).y)
				var hn: Vector3 = hit["normal"]
				var rise := hy - prev_pos.y
				if rise > 0.015 and rise <= 0.20 and hn.y >= 0.72 and hy > _waterline() + WATER_DRY_MARGIN and not _is_indoor_point(Vector3(ahead_xz.x, hy, ahead_xz.z)):
					var up_clear := PhysicsRayQueryParameters3D.create(
						prev_pos + Vector3(0.0, 0.65, 0.0),
						Vector3(ahead_xz.x, hy + 0.65, ahead_xz.z)
					)
					up_clear.collision_mask = 1 | 32
					if space.intersect_ray(up_clear).is_empty():
						body.global_position = Vector3(prev_pos.x, hy + 0.015, prev_pos.z)
						body.velocity = Vector3(next_fwd.x * speed, 0.0, next_fwd.z * speed)
						body.move_and_slide()
						post_pos = body.global_position

	# Post-slide hard invariant check: if pushed into water or indoor footprint, revert XZ safely.
	if post_pos.y <= _waterline() + WATER_DRY_MARGIN * 0.85 and post_pos.y <= prev_pos.y + 0.01:
		body.global_position = prev_pos
		speed = 0.0
		_set_notice("前方为水域，自行车只能在干地上骑行")
	elif _is_indoor_point(post_pos):
		body.global_position = prev_pos
		speed = 0.0
		_set_notice("请先在室外停车下车再进入室内")
	else:
		var step_horiz := Vector2(post_pos.x - prev_pos.x, post_pos.z - prev_pos.z)
		var moved_dist := step_horiz.length()
		total_distance_ridden += moved_dist
		# Damp speed smoothly if blocked head-on by wall/rock/NPC.
		if absf(speed) > 0.6 and delta > 0.0001 and moved_dist < absf(speed) * delta * 0.22:
			speed *= 0.45

	anchor = body.global_position
	var signed_travel := (anchor - prev_pos).dot(next_fwd)
	wheel_spin = fmod(wheel_spin + signed_travel / WHEEL_RADIUS, TAU)
	if throttle > 0.0 and speed > 0.15:
		crank_spin = fmod(crank_spin + delta * clampf(speed * 1.45, 1.2, 7.8), TAU)


func _sync_articulation(delta: float, riding: bool) -> void:
	if _visual_root == null or not is_instance_valid(_visual_root):
		return
	# Gentle ground-following frame pitch (visual only; player camera remains 100% level).
	var target_pitch := 0.0
	if body != null and is_instance_valid(body) and body.is_on_floor():
		var fn := body.get_floor_normal()
		target_pitch = clampf(asin(clampf(fn.dot(forward()), -0.25, 0.25)), deg_to_rad(-11.0), deg_to_rad(11.0))
	var k := 1.0 - exp(-8.0 * maxf(delta, 0.016))
	visual_pitch = lerpf(visual_pitch, target_pitch, k)
	# Subtle parked lean (+4.5 deg onto the -X kickstand side) when parked; upright when riding!
	var target_lean := 0.0 if riding else deg_to_rad(4.5)
	_visual_root.rotation.x = visual_pitch
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, target_lean, k)

	if _fork_node != null and is_instance_valid(_fork_node):
		_fork_node.rotation.y = steer_angle * 0.85
	if _front_wheel != null and is_instance_valid(_front_wheel):
		_front_wheel.rotation.x = wheel_spin
	if _rear_wheel != null and is_instance_valid(_rear_wheel):
		_rear_wheel.rotation.x = wheel_spin
	if _crank_node != null and is_instance_valid(_crank_node):
		_crank_node.rotation.x = crank_spin
	if _kickstand_node != null and is_instance_valid(_kickstand_node):
		var target_ks := deg_to_rad(72.0) if riding else 0.0
		kickstand_fold = lerpf(kickstand_fold, target_ks, 1.0 - exp(-10.0 * maxf(delta, 0.016)))
		_kickstand_node.rotation.x = kickstand_fold


func _update_roll_audio(riding: bool, blocked: bool) -> void:
	if _roll_player == null or not is_instance_valid(_roll_player):
		return
	var spd := absf(speed)
	if not riding or blocked or spd < 0.35:
		if _roll_player.playing:
			_roll_player.stop()
		return
	if not _roll_player.playing:
		_roll_player.play()
	var ratio := clampf(spd / BRISK_SPEED, 0.0, 1.0)
	_roll_player.pitch_scale = lerpf(0.78, 1.24, ratio)
	_roll_player.volume_db = lerpf(-30.0, -19.5, ratio)


func _build_bell_stream() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.85
	var n := int(rate * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(rate)
		var env1 := exp(-t * 5.2)
		var env2 := exp(-t * 9.5)
		var click := exp(-t * 140.0) * sin(TAU * 4200.0 * t) * 0.25
		var tone := (sin(TAU * 1960.0 * t) * 0.58 * env1 + sin(TAU * 2945.0 * t) * 0.26 * env2 + sin(TAU * 5210.0 * t) * 0.12 * exp(-t * 14.0))
		var sample := clampf((tone + click) * 0.65, -1.0, 1.0)
		var v := int(round(sample * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


func _build_roll_stream() -> AudioStreamWAV:
	var rate := 22050
	var duration := 1.0
	var n := int(rate * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 29012026
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.86 + white * 0.14
		# Subtle soft road tire whisper + faint rhythmic freehub click texture.
		var hub := sin(TAU * 18.0 * t) * 0.08 + sin(TAU * 110.0 * t) * 0.06
		var sample := clampf((lp * 0.55 + hub) * 0.48, -1.0, 1.0)
		var v := int(round(sample * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = data
	return wav
