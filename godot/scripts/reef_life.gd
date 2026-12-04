extends Node3D
## Local marine life, with all movement within surveyed physical water.

const CONFIG := "res://assets/reef/reef-life.json"

class Bivalve extends Node3D:
	var valve: Node3D
	var perception_m := 1.35
	var update_distance_m := 7.5
	var _closed_until := 0.0
	var _time := 0.0

	func _physics_process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		var camera := get_viewport().get_camera_3d()
		if camera == null:
			return
		var distance := camera.global_position.distance_to(global_position)
		if distance > update_distance_m:
			return
		_time += delta
		if distance < perception_m:
			_closed_until = _time + 2.8
		var closing := _time < _closed_until
		var gape := 0.018 if closing else (0.24 + sin(_time * 1.8) * 0.035)
		valve.rotation.x = lerpf(valve.rotation.x, -gape, 1.0 - exp(-delta * (17.0 if closing else 2.1)))


var reef: Node3D
var types: Dictionary = {}
var schools: Array[Dictionary] = []


func setup(water: Node3D) -> bool:
	reef = water
	var data = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	if not data is Dictionary or data.get("version") != 1:
		return false
	types = data["species"]
	for spec: Dictionary in data["schools"]:
		var profile: Dictionary = types[spec.species]
		var model := load(profile.model) as PackedScene
		if model == null:
			continue
		var school := Node3D.new()
		school.name = spec.id
		school.hide()
		add_child(school)
		var fish: Array[MeshInstance3D] = []
		for i in mini(int(spec.count), 16):
			var instance := model.instantiate() as Node3D
			school.add_child(instance)
			var mesh := instance.find_child("PacificHerring", true, false) as MeshInstance3D
			if mesh == null and instance is MeshInstance3D:
				mesh = instance
			if mesh == null or mesh.get_blend_shape_count() != 2:
				instance.queue_free()
				continue
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			mesh.extra_cull_margin = 0.14
			fish.append(mesh)
		schools.append({"spec":spec,"profile":profile,"node":school,"fish":fish,
			"route":PackedVector3Array(),"checked":false,"phase":0.34,"clock":0.0,"decision":0.0,"pace":1.0,"desired_pace":1.0})
	return not schools.is_empty()


func rig_bivalve(root: Node3D, upper: MeshInstance3D, kind: String) -> void:
	var profile: Dictionary = types.get(kind, {})
	if profile.get("behavior") != "bivalve":
		return
	# The historical lower valve is a shallower mirror of the upper valve.
	# The G07 scan was flipped so the narrow hinge is now on local negative Z.
	var animal := Bivalve.new()
	root.add_child(animal)
	animal.rotation.y = upper.rotation.y
	animal.scale = upper.scale
	animal.perception_m = profile.perception_m
	animal.update_distance_m = profile.update_distance_m
	var pivot := Node3D.new()
	pivot.position = Vector3(0.0, 0.09, -0.212)
	animal.add_child(pivot)
	var lower := upper.duplicate() as MeshInstance3D
	animal.add_child(lower)
	lower.rotation = Vector3.ZERO
	lower.scale = Vector3(1.0, -0.62, 1.0)
	lower.position.y = 0.09
	root.remove_child(upper)
	pivot.add_child(upper)
	upper.scale = Vector3.ONE
	upper.rotation = Vector3.ZERO
	upper.position = Vector3(0, 0, 0.212)
	animal.valve = pivot


func _physics_process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree():
		return
	var eye := to_local(camera.global_position)
	var space := get_world_3d().direct_space_state
	for rec in schools:
		var profile: Dictionary = rec.profile
		var center := Vector2(float(rec.spec.center_xz[0]), float(rec.spec.center_xz[1]))
		var distance := Vector2(eye.x, eye.z).distance_to(center)
		var active := distance < float(profile.update_distance_m)
		if active and not rec.checked:
			rec.route = _survey_route(center, rec.spec.radius_xz, profile, space)
			rec.checked = true
			if rec.route.is_empty():
				push_warning("ReefLife: no clear swim lane for " + str(rec.spec.id))
		rec.node.visible = active and not rec.route.is_empty()
		if not rec.node.visible:
			continue
		rec.decision -= delta
		if rec.decision <= 0.0:
			rec.decision = float(profile.decision_interval_s)
			var lead := _lane_at(rec.route, rec.phase)
			rec.desired_pace = 1.46 if eye.distance_to(lead) < float(profile.perception_m) else 1.0
		rec.pace = lerpf(rec.pace, rec.desired_pace, 1.0 - exp(-delta * 2.0))
		rec.phase = fposmod(rec.phase + delta * float(profile.speed_mps) * float(rec.pace) / 1.9, TAU)
		rec.clock += delta
		_swim(rec)


func _survey_route(center: Vector2, radii: Array, profile: Dictionary, space: PhysicsDirectSpaceState3D) -> PackedVector3Array:
	for lane_scale in [1.0, 0.78, 0.58]:
		var route := PackedVector3Array()
		for i in 60:
			var angle := TAU * i / 60.0
			var at := Vector3(center.x + cos(angle) * float(radii[0]) * lane_scale,
				0, center.y + sin(angle) * float(radii[1]) * lane_scale)
			# Five rays cover the shoal envelope. Use visible reef surface hits,
			# avoiding overlap false positives from the legacy shelf heightmap.
			var bed := -44.0
			for offset in [Vector3.ZERO, Vector3.LEFT * 0.58, Vector3.RIGHT * 0.58,
					Vector3.FORWARD * 0.58, Vector3.BACK * 0.58]:
				bed = maxf(bed, reef.sample_bottom(to_global(at + offset), space) - global_position.y)
			var line: float = reef.waterline() - global_position.y
			var low := maxf(bed + 0.75, line - float(profile.max_depth_m))
			var high := line - float(profile.min_depth_m) - 0.30
			if bed < -40.0 or low > high or not reef.contains(to_global(at)):
				break
			at.y = lerpf(low, high, 0.44) + 0.11 * sin(angle * 2.0)
			route.append(at)
		if route.size() == 60:
			return route
	return PackedVector3Array()


func _lane_at(route: PackedVector3Array, angle: float) -> Vector3:
	var sample := fposmod(angle, TAU) * route.size() / TAU
	var index := floori(sample)
	return route[index].lerp(route[(index + 1) % route.size()], sample - index)


func _swim(rec: Dictionary) -> void:
	var route: PackedVector3Array = rec.route
	for i in rec.fish.size():
		var mesh: MeshInstance3D = rec.fish[i]
		var angle: float = float(rec.phase) - i * 0.100 - 0.02 * sin(i * 7.71)
		var center := _lane_at(route, angle)
		var tangent := (_lane_at(route, angle + 0.04) - _lane_at(route, angle - 0.04)).normalized()
		var outward := tangent.cross(Vector3.UP).normalized()
		var spread := (float(i % 3) - 1.0) * 0.23 + 0.06 * sin(i * 5.1 + rec.clock * 1.4)
		var rise := (float((i * 7) % 5) - 2.0) * 0.068 + 0.035 * sin(rec.clock * 2.2 + i * 1.33)
		var size := float(rec.profile.length_m) / 1.066 * (0.8 + fposmod(i * 0.39, 0.38))
		var stroke: float = float(rec.clock) * (16.0 + fposmod(i * 0.57, 2.1)) + i * 1.83
		var facing := Basis.looking_at(tangent, Vector3.UP) * Basis(Vector3.UP, PI * 0.5)
		facing = facing * Basis(Vector3.RIGHT, 0.06 * sin(stroke))
		mesh.transform = Transform3D(facing.scaled(Vector3.ONE * size), center + outward * spread + Vector3.UP * rise)
		mesh.set_blend_shape_value(0, cos(stroke))
		mesh.set_blend_shape_value(1, sin(stroke))
