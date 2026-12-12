extends CharacterBody3D
## Locomotion follows surveyed floor corridors, with physical walls and doors authoritative.
## G32: every walking step, door lookup and restored pose reads the same resolved waypoint record.

const BODY_LAYER := 32
const PLAYERS_AND_WORLD := 1 | 4 | BODY_LAYER
const WEATHER_HOLD := 2.0
const RESTORE_SUPPORT_REACH_M := 0.10
const RESTORE_RECOVERY_REACH_M := 1.20
var specification: Dictionary
var route: Array[Vector3] = []
var records: Array[Dictionary] = []
var stops: Array[Dictionary] = []
var schedule := false
var phase := 0
var world: Node3D
var player: Node3D
var animation: AnimationPlayer
var body_collider: CollisionShape3D
var visual: Node3D
var target := 0
var direction := 1
var dwell := 0.0
var blocked := 0.0
var recovery := 0.0
var talking := false
var state := "activity"
var arrivals := 0
var meters := 0.0
var shelter_point := Vector3.INF
var shelter_index := -1
var sheltering := false
# R01: reaching a shelter is a fact about the body, not about the waypoint index.
var shelter_arrived := false
var shelter_legs := 0
var resume_travelling := false
var activity_seconds := 0.0
var weather_hold := 0.0
var resume_phase := 0
var walk_goal := -1

func setup(spec: Dictionary, resolved: Array[Dictionary], loader: Node3D, observer: Node3D, asset: PackedScene) -> bool:
	specification = spec
	records = resolved
	route = []
	for record in resolved:
		route.append(record.world)
	world = loader
	player = observer
	name = str(spec["id"])
	body_collider = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.21
	capsule.height = 1.62
	body_collider.shape = capsule
	body_collider.position.y = capsule.height * 0.5
	add_child(body_collider)
	collision_layer = BODY_LAYER
	collision_mask = PLAYERS_AND_WORLD
	floor_snap_length = 0.38
	floor_max_angle = deg_to_rad(49.0)
	visual = asset.instantiate() as Node3D
	add_child(visual)
	for geometry: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		# Skinned meshes move through the shared field and cannot be baked as geometry.
		geometry.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
	var players := visual.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		animation = players.front() as AnimationPlayer
	if animation == null or not animation.has_animation("Walk") or not animation.has_animation("Idle") or not animation.has_animation("Talk"):
		return false
	for clip in animation.get_animation_list():
		animation.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	_index_stops()
	position = route[0] + Vector3.UP * 0.06
	rotation.y = float(spec["lookYaw"][0])
	dwell = float(spec["stopsSeconds"][0])
	if schedule:
		phase = 0
		target = int(stops[0].index)
		walk_goal = target
		dwell = float(stops[0].dwell)
		rotation.y = float(stops[0].lookYaw)
	else:
		_play(&"Idle")
	return true

## Only real dwell records become life stops; transit waypoints are never claimed as activity.
func _index_stops() -> void:
	stops.clear()
	for record in records:
		if float(record.get("dwell", 0.0)) > 0.0 and str(record.get("activity", "")) in ["work", "rest", "observe", "shelter"]:
			stops.append(record)
	schedule = stops.size() >= 3
	if not schedule:
		stops.clear()

func _play(clip: StringName) -> void:
	if animation != null and animation.current_animation != clip:
		animation.play(clip, 0.19)

func _face(delta: float, along: Vector3) -> void:
	if along.length_squared() > 0.0001:
		rotation.y = lerp_angle(rotation.y, atan2(along.x, along.z), minf(delta * 7.0, 1.0))

func _physics_process(delta: float) -> void:
	velocity.x = 0.0
	velocity.z = 0.0
	velocity.y = 0.0 if is_on_floor() else velocity.y - 13.0 * delta
	if talking:
		state = "conversation"
		_face(delta, player.global_position - global_position)
		_play(&"Talk")
	elif schedule and _seek_shelter(delta):
		pass
	elif recovery > 0.0:
		recovery -= delta
		state = "blocked"
		_play(&"Idle")
	elif dwell > 0.0:
		dwell -= delta
		state = str(_stop().get("activity", "activity")) if schedule else "activity"
		var end := int(target != 0)
		var look: float = float(_stop().get("lookYaw", specification["lookYaw"][end])) if schedule \
			else float(specification["lookYaw"][end])
		rotation.y = lerp_angle(rotation.y, look, minf(delta * 7.0, 1.0))
		_play_activity(end, delta)
		if dwell <= 0.0:
			if schedule:
				_advance_stop()
			else:
				target += direction
	else:
		_move_toward_route(delta)
	var before := global_position
	move_and_slide()
	var distance := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	meters += distance
	if state == "travel":
		blocked = blocked + delta if distance < delta * 0.18 else maxf(0.0, blocked - delta * 2.0)
		_play(&"Idle" if blocked > 0.18 else &"Walk")
		if blocked > 1.2:
			blocked = 0.0
			recovery = 3.0
			if schedule:
				# Blocked recovery keeps the original G32 escape: it may step past an
				# unreached waypoint. Ordinary turns below never do.
				_begin_walk(walk_goal, true)
			else:
				direction *= -1
				target = clampi(target + direction, 0, route.size() - 1)

func _stop() -> Dictionary:
	if stops.is_empty():
		return {}
	return stops[posmod(phase, stops.size())]

func _record_at(index: int) -> Dictionary:
	return records[clampi(index, 0, records.size() - 1)]

func _advance_stop() -> void:
	phase = posmod(phase + 1, stops.size())
	_begin_walk(int(stops[phase].index))
	dwell = 0.0
	activity_seconds = 0.0

func _resume_stop() -> void:
	phase = posmod(resume_phase, stops.size())
	_begin_walk(int(stops[phase].index))
	dwell = 0.0
	activity_seconds = 0.0

## One corridor step at a time: never a straight line to a distant target.
## The next waypoint is only re-aimed from a waypoint the body has really reached, so a
## turn in the middle of a leg cannot cut a corner off the surveyed corridor. The one
## exception is turning back towards the side the body came from, which stays on the leg.
## `skip_unreached` is reserved for blocked recovery.
func _begin_walk(goal: int, skip_unreached := false) -> void:
	var previous_goal := walk_goal
	walk_goal = clampi(goal, 0, route.size() - 1)
	if skip_unreached or _at_route_point(target):
		if target != walk_goal:
			target = target + (1 if walk_goal > target else -1)
	elif target != previous_goal and (previous_goal < target) == (walk_goal < target):
		target = target + (1 if walk_goal > target else -1)
	target = clampi(target, 0, route.size() - 1)

func _reach() -> float:
	# A semantic stop is satisfied by standing at its anchor; counters and sills keep
	# the capsule ~0.25 m away, so the schedule needs a slightly wider arrival radius.
	return 0.32 if schedule else 0.18

func _at_route_point(index: int) -> bool:
	var along := route[clampi(index, 0, route.size() - 1)] - global_position
	along.y = 0.0
	return along.length() < _reach()

## G32 shelter walks the resolved corridor and never steps straight at a shelter point.
## R01: "sheltered" means the body stands grounded inside the arrival radius of the
## shelter anchor, with every leg of the corridor really walked. The target index
## alone is not an arrival: a resident whose next waypoint already is the shelter
## keeps walking the last leg instead of freezing where it is.
func _seek_shelter(delta: float) -> bool:
	if shelter_index < 0:
		return false
	var wet: bool = world.lighting.current_weather != "day"
	weather_hold = clampf(weather_hold + delta * (1.0 if wet else -1.0), -WEATHER_HOLD, WEATHER_HOLD)
	if weather_hold < WEATHER_HOLD:
		if sheltering:
			sheltering = false
			shelter_arrived = false
			_resume_stop()
		return false
	if not sheltering:
		sheltering = true
		shelter_arrived = false
		shelter_legs = 0
		# Remember the stop that was interrupted; it is resumed when the rain ends.
		resume_phase = phase
		shelter_point = route[shelter_index]
		_begin_walk(shelter_index)
	if _at_route_point(shelter_index):
		# Inside the arrival radius: only a grounded body counts as sheltered.
		shelter_arrived = is_on_floor()
		dwell = 0.0
		state = "shelter"
		rotation.y = lerp_angle(rotation.y, float(_record_at(shelter_index).get("lookYaw", rotation.y)), minf(delta * 7.0, 1.0))
		_play(&"Idle")
		return true
	# A blocked recovery still runs in the rain; the shelter request simply outlives it.
	if recovery > 0.0:
		return false
	dwell = 0.0
	_move_toward_route(delta)
	return true

func _play_activity(stop: int, delta: float) -> void:
	var clip_name := str(_stop().get("clip", "Idle")) if schedule else str(specification["clips"][stop])
	var clip := StringName(clip_name)
	var interval := float(specification.get("activityIntervalSeconds", 0.0))
	if interval > 0.0 and clip != &"Idle" and animation.has_animation(clip):
		activity_seconds += delta
		if fposmod(activity_seconds, interval) > animation.get_animation(clip).length:
			clip = &"Idle"
	_play(clip if animation.has_animation(clip) else &"Idle")

func _move_toward_route(delta: float) -> void:
	state = "travel"
	var dest := clampi(target, 0, route.size() - 1)
	var along := route[dest] - global_position
	along.y = 0.0
	# A semantic stop is satisfied by standing at its anchor (see _reach()).
	var reach := _reach()
	if along.length() < reach:
		if schedule:
			if sheltering:
				shelter_legs += 1
			if dest == walk_goal:
				if sheltering:
					dwell = 0.0
					return
				arrivals += 1
				dwell = float(stops[phase].dwell)
				activity_seconds = 0.0
			else:
				target = dest + (1 if walk_goal > dest else -1)
				target = clampi(target, 0, route.size() - 1)
			return
		if target == 0 or target == route.size() - 1:
			arrivals += 1
			direction = 1 if target == 0 else -1
			dwell = float(specification["stopsSeconds"][int(target != 0)])
		else:
			target += direction
		return
	var step := (1 if walk_goal > dest else -1) if schedule else direction
	var door := str(_record_at(dest).get("door", ""))
	if door.is_empty():
		door = str(_record_at(clampi(dest - step, 0, route.size() - 1)).get("door", ""))
	if not door.is_empty() and along.length() < 1.2 and not world.get_doors_state_dict().get(door, true):
		world.set_door_open_by_id(door, true)
	var heading := along.normalized()
	var stride := heading * float(specification["speed"])
	if test_move(global_transform, stride * 0.21):
		for side in [0.56, -0.56]:
			var detour := heading.rotated(Vector3.UP, side) * float(specification["speed"])
			if not test_move(global_transform, detour * 0.21):
				stride = detour
				break
	velocity.x = stride.x
	velocity.z = stride.z
	_face(delta, stride)

## Read-only semantic context for the dialogue seam. G33 consumes it; it never changes story state.
func context() -> Dictionary:
	var stop := _stop() if schedule else {}
	return {"point": str(stop.get("id", "")), "activity": str(stop.get("activity", state)),
		"indoor": bool(stop.get("indoor", false)), "shelter": bool(stop.get("shelter", false)),
		"wet": world.lighting.current_weather != "day" if world != null else false}

## The dialogue seam calls this instead of setting `talking` directly.
func begin_talk() -> void:
	# A leg in progress must survive the conversation; it is not a finished stop.
	resume_travelling = schedule and dwell <= 0.0
	talking = true

func resume_activity() -> void:
	talking = false
	blocked = 0.0
	recovery = 0.0
	if schedule:
		if resume_travelling:
			# Still walking (or sheltering): keep the leg, never count the stop as reached.
			dwell = 0.0
		else:
			dwell = maxf(dwell, 0.6)
		state = str(_stop().get("activity", "activity")) if dwell > 0.0 else "travel"
		resume_travelling = false

func snapshot() -> Dictionary:
	var out := {"at": [position.x,position.y,position.z], "yaw":rotation.y,"target":target,"direction":direction,"dwell":maxf(dwell, 0.0)}
	if schedule:
		out["point"] = str(_stop().get("id", ""))
		out["phase"] = phase
		out["activity"] = str(_stop().get("activity", ""))
		out["sheltering"] = sheltering
	return out

func restore(saved: Dictionary, preserve_supported_pose := false) -> void:
	var feet := Vector3(float(saved.at[0]),float(saved.at[1]),float(saved.at[2]))
	if world.town != null:
		if preserve_supported_pose:
			feet = _recover_current_layout_feet(feet)
			if not feet.is_finite():
				# Keep the mounted actor and its current activity if no safe local
				# recovery exists. Do not send it across the district to an anchor.
				push_warning("RESIDENT_RESTORE_NO_LOCAL_SUPPORT:" + str(name))
				return
		else:
			feet = world.town.restore_ground_pose(feet)
	position = feet
	rotation.y = float(saved.yaw)
	target = clampi(int(saved.target), 0, route.size() - 1)
	direction = int(saved.direction)
	dwell = float(saved.dwell)
	talking = false
	blocked = 0.0
	recovery = 0.0
	sheltering = false
	shelter_arrived = false
	shelter_legs = 0
	resume_travelling = false
	weather_hold = 0.0
	if schedule:
		phase = _phase_for_point(str(saved.get("point", "")))
		if phase < 0:
			phase = _phase_for_index(target)
		if saved.has("phase") and int(saved.phase) >= 0 and int(saved.phase) < stops.size():
			phase = int(saved.phase)
		if dwell <= 0.0:
			# R01: a saved traveller resumes its leg towards the stop recorded in `phase`.
			# It is not placed at a stop, given a dwell or counted as arrived.
			walk_goal = clampi(int(stops[phase].index), 0, route.size() - 1)
			state = "travel"
		else:
			walk_goal = target
			state = str(_stop().get("activity", "activity"))
		_play(&"Idle")

func _recover_current_layout_feet(feet: Vector3) -> Vector3:
	var supported := _supported_restore_feet(feet)
	if supported.is_finite():
		return supported
	var nearby: Vector3 = world.town.restore_ground_pose(feet)
	if nearby.distance_to(feet) <= RESTORE_RECOVERY_REACH_M:
		return _supported_restore_feet(nearby)
	return Vector3.INF

func _supported_restore_feet(feet: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var vertical := Vector3.UP * RESTORE_SUPPORT_REACH_M
	var ray := PhysicsRayQueryParameters3D.create(feet + vertical, feet - vertical, 1, [get_rid()])
	var floor_hit := space.intersect_ray(ray)
	if floor_hit.is_empty() or floor_hit.normal.y < cos(floor_max_angle):
		return Vector3.INF
	# A tiny lift in the overlap query allows floor contact. Only structural
	# colliders inform save recovery; a passing player/resident is transient.
	var supported := Vector3(feet.x, maxf(feet.y, floor_hit.position.y), feet.z)
	var capsule := PhysicsShapeQueryParameters3D.new()
	capsule.shape = body_collider.shape
	capsule.transform = Transform3D(global_basis, supported + global_basis * body_collider.position + Vector3.UP * .01)
	capsule.collision_mask = 1
	capsule.exclude = [get_rid()]
	return supported if space.intersect_shape(capsule, 1).is_empty() else Vector3.INF

func _phase_for_point(point_id: String) -> int:
	if point_id.is_empty():
		return -1
	for index in stops.size():
		if str(stops[index].get("id", "")) == point_id:
			return index
	return -1

func _phase_for_index(index: int) -> int:
	var best := 0
	var best_distance := 1 << 30
	for slot in stops.size():
		var delta: int = absi(int(stops[slot].index) - index)
		if delta < best_distance:
			best_distance = delta
			best = slot
	return best
