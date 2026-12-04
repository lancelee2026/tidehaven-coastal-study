extends CharacterBody3D
## Locomotion follows surveyed floor corridors, with physical walls and doors authoritative.

const BODY_LAYER := 32
const PLAYERS_AND_WORLD := 1 | 4 | BODY_LAYER
var specification: Dictionary
var route: Array[Vector3] = []
var world: Node3D
var player: Node3D
var animation: AnimationPlayer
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
var sheltering := false
var activity_seconds := 0.0

func setup(spec: Dictionary, points: Array[Vector3], loader: Node3D, observer: Node3D, asset: PackedScene) -> bool:
	specification = spec
	route = points
	world = loader
	player = observer
	name = str(spec["id"])
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.21
	capsule.height = 1.62
	body.shape = capsule
	body.position.y = capsule.height * 0.5
	add_child(body)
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
	position = points[0] + Vector3.UP * 0.06
	rotation.y = float(spec["lookYaw"][0])
	dwell = float(spec["stopsSeconds"][0])
	_play(&"Idle")
	return true

func _play(clip: StringName) -> void:
	if animation.current_animation != clip:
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
	elif _seek_shelter(delta):
		pass
	elif recovery > 0.0:
		recovery -= delta
		state = "blocked"
		_play(&"Idle")
	elif dwell > 0.0:
		dwell -= delta
		state = "activity"
		var end := int(target != 0)
		rotation.y = lerp_angle(rotation.y, float(specification["lookYaw"][end]), minf(delta * 7.0, 1.0))
		_play_activity(end, delta)
		if dwell <= 0.0:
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
			direction *= -1
			target = clampi(target + direction, 0, route.size() - 1)

func _seek_shelter(delta: float) -> bool:
	var rain: bool = specification.get("shelterAtStart", false) and world.lighting.current_weather != "day"
	if not rain:
		if sheltering:
			sheltering = false
			target = 0
			dwell = 0.0
		return false
	if target == route.size()-1:
		dwell = 0.0
		direction = -1
		target = route.size()-2
		return false
	if target != 0 or (dwell <= 0.0 and not sheltering):
		return false
	sheltering = true
	state = "shelter"
	if shelter_point.is_finite():
		var to_shelter := shelter_point - global_position
		to_shelter.y = 0.0
		if to_shelter.length() > 0.25:
			var step := to_shelter.normalized() * float(specification.speed)
			if not test_move(global_transform, step * 0.18):
				velocity.x = step.x
				velocity.z = step.z
				_face(delta,step)
				_play(&"Walk")
				return true
	_play_activity(0, delta)
	return true


func _play_activity(stop: int, delta: float) -> void:
	var clip := StringName(specification["clips"][stop])
	var interval := float(specification.get("activityIntervalSeconds", 0.0))
	if interval > 0.0 and clip != &"Idle" and animation.has_animation(clip):
		activity_seconds += delta
		if fposmod(activity_seconds, interval) > animation.get_animation(clip).length:
			clip = &"Idle"
	_play(clip if animation.has_animation(clip) else &"Idle")

func _move_toward_route(delta: float) -> void:
	state = "travel"
	var along := route[target] - global_position
	along.y = 0.0
	if along.length() < 0.18:
		if target == 0 or target == route.size() - 1:
			arrivals += 1
			direction = 1 if target == 0 else -1
			dwell = float(specification["stopsSeconds"][int(target != 0)])
		else:
			target += direction
		return
	var door := str(specification["route"][target].get("door", ""))
	var before := clampi(target - direction, 0, route.size() - 1)
	if door.is_empty():
		door = str(specification["route"][before].get("door", ""))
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

func snapshot() -> Dictionary:
	return {"at": [position.x,position.y,position.z], "yaw":rotation.y,"target":target,"direction":direction,"dwell":maxf(dwell, 0.0)}

func restore(saved: Dictionary) -> void:
	var feet := Vector3(float(saved.at[0]),float(saved.at[1]),float(saved.at[2]))
	if world.town != null:
		feet = world.town.restore_ground_pose(feet)
	position = feet
	rotation.y = float(saved.yaw)
	target = int(saved.target)
	direction = int(saved.direction)
	dwell = float(saved.dwell)
	talking = false
	blocked = 0.0
	recovery = 0.0
	sheltering = false
