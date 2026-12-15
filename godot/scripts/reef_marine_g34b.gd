extends Node3D
## Bounded W01/W02 ecology built from the archived BlueTime runtime meshes.

const ROOT := "res://assets/reef/g34b/"
const OPTICS := preload("res://shaders/reef_marine_g34b.gdshader")
const FOCUS := preload("res://assets/reef/wave-focus.webp")
const OUTER := Vector2(94, 26)
const REEF := Vector2(47, 11)
# Fixed contacts surveyed against the original G34-B rock collision. The live
# ray still verifies each attachment before a model or capture shape can mount.
const ABALONE_ROCKS := [Vector3(49,-2.4453707,10), Vector3(50,-1.8135763,12), Vector3(51,-1.8243445,11)]
const SWIM_BEAT := 4.35
const SWIM_PACE := .145
const SWIM_THRUST := .34

var mounts := {"outer": 0, "reef": 0}
var releases := {"outer": 0, "reef": 0}
var updates := {"outer": 0, "reef": 0}
var mount_usec := {"outer": 0, "reef": 0}
var life_art_02_enabled := false
var la02_rock_queries := 0
var actors: Dictionary = {}
var shells: Array[Dictionary] = []
var _groups: Dictionary = {}
var _meshes: Dictionary = {}
var _materials: Dictionary = {}
var _requested: Dictionary = {}
var _loaded: Dictionary = {}
var _world
var _foraging: ShoreForaging
var _anchor_retry_at := 0.0
var _reef
var _stream
var _time := 0.0
var _next_rock_probe := 0.0
var _solar := -1.0
var _sun := Vector3.ZERO


func setup(world, foraging: ShoreForaging = null) -> void:
	_world = world
	_foraging = foraging
	_reef = world.reef_water
	_stream = _reef.g20_stream
	for kind in ["dolphin","whale","butterfly","abalone"]:
		_request(kind+".glb")
		_request(kind+"-color.webp")
		if kind in ["dolphin","butterfly"]:
			_request(kind+"-normal.webp")


func _request(file: String) -> void:
	var path := ROOT+file
	if ResourceLoader.load_threaded_request(path) == OK:
		_requested[path] = true


func _resource(file: String) -> Resource:
	var path := ROOT+file
	if _requested.has(path):
		_requested.erase(path)
		_loaded[path] = ResourceLoader.load_threaded_get(path)
	return _loaded[path] if _loaded.has(path) else load(path)


func _ready_assets(zone: String) -> bool:
	var kinds := ["dolphin","whale"] if zone == "outer" else ["butterfly","abalone"]
	for path: String in _requested:
		if kinds.any(func(kind): return path.get_file().begins_with(kind)):
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return false
	return true


func _asset(kind: String) -> Mesh:
	if not _meshes.has(kind):
		var packed := _resource(kind+".glb") as PackedScene
		if packed == null:
			return null
		var source := packed.instantiate()
		var unit := source.find_children("*", "MeshInstance3D", true, false).front() as MeshInstance3D
		_meshes[kind] = unit.mesh
		source.free()
	return _meshes[kind]


func _material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var mat := ShaderMaterial.new()
		mat.shader = OPTICS
		mat.set_shader_parameter("body_color", _resource(kind+"-color.webp"))
		mat.set_shader_parameter("focus_atlas", FOCUS)
		mat.set_shader_parameter("waterline", _reef.waterline())
		mat.set_shader_parameter("solar_weight", _solar)
		mat.set_shader_parameter("sun_direction", _sun)
		mat.set_shader_parameter("a01_art_weight", 0.0 if kind=="whale" else 1.0)
		if kind in ["dolphin", "butterfly"]:
			mat.set_shader_parameter("normal_tex", _resource(kind+"-normal.webp"))
			mat.set_shader_parameter("use_normal_tex", true)
		_materials[kind] = mat
	return (_materials[kind] as ShaderMaterial).duplicate()


func _add_swimmer(parent: Node3D, id: String, kind: String, scale_m: float, phase: float, rate: float, bend: float) -> void:
	var mesh := _asset(kind)
	if mesh == null:
		return
	var mat := _material(kind)
	mat.set_shader_parameter("tail_amplitude", bend)
	if kind == "whale":
		mat.set_shader_parameter("whale_stroke", true)
	if kind == "butterfly":
		mat.set_shader_parameter("side_swim", 1.0)
		mat.set_shader_parameter("tail_start", .07)
		mat.set_shader_parameter("tail_extent", .47)
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = mesh
	node.material_override = mat
	node.extra_cull_margin = bend
	node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	actors[id] = {"node": node, "kind": kind, "phase": phase, "beat": rate, "scale": scale_m,
		"amplitude": bend, "cycle": 0.0, "tailM": 0.0, "velocity": Vector3.ZERO, "minY": INF, "smoothY": INF}


func _spawn_group(zone: String) -> void:
	var t0 := Time.get_ticks_usec()
	var group := Node3D.new()
	group.name = "OuterPass" if zone == "outer" else "ReefShoulder"
	add_child(group)
	_groups[zone] = group
	mounts[zone] += 1
	if zone == "outer":
		_add_swimmer(group, "dolphin_01", "dolphin", 1.0, 0.0, SWIM_BEAT, .33)
		_add_swimmer(group, "dolphin_02", "dolphin", .80, 1.87, SWIM_BEAT, .33)
		_add_swimmer(group, "whale_01", "whale", .70, .4, .83, 1.30)
	else:
		for i in 4:
			_add_swimmer(group, "butterfly_%02d" % (i+1), "butterfly", .40 + .019 * i, i * 2.39, 4.9 + i * .21, .11)
		if shells.is_empty() or is_instance_valid(_foraging):
			_anchor_shells()
		_mount_missing_shells(group)
	mount_usec[zone] = Time.get_ticks_usec() - t0


func _mount_missing_shells(group: Node3D) -> void:
	var shell_mesh := _asset("abalone")
	if shell_mesh == null:
		return
	for attachment in shells:
		if group.has_node(NodePath(attachment.id)):
			continue
		var shell := MeshInstance3D.new()
		shell.name = String(attachment.id)
		shell.mesh = shell_mesh
		shell.material_override = _material("abalone")
		shell.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(shell)
		shell.transform = attachment.transform
		if is_instance_valid(_foraging):
			_foraging.mount_abalone(attachment.id, shell, attachment.contact, attachment.normal)


func _anchor_shells() -> void:
	var space := get_world_3d().direct_space_state
	for i in ABALONE_ROCKS.size():
		var id := _abalone_id(i)
		if shells.any(func(attachment): return attachment.id == id):
			continue
		var p: Vector3 = ABALONE_ROCKS[i]
		var bed: float = _stream.sample_world_height(p.x,p.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(p.x,bed+2.8,p.z),Vector3(p.x,bed-.1,p.z),1|16))
		if hit.is_empty() or not String(hit.collider.name).begins_with("dropoff_rim_center_Body"):
			continue
		var up: Vector3 = hit.normal.normalized()
		var side := Vector3.FORWARD.cross(up).normalized()
		shells.append({"id":id,"rock":String(hit.collider.name),
			"contact":hit.position,"normal":up,
			"transform":Transform3D(Basis(side, up, side.cross(up).normalized()),hit.position-up*.009)})


func seed_abalone_renewal() -> void:
	for i in ABALONE_ROCKS.size():
		_foraging.track_abalone_renewal(_abalone_id(i), ABALONE_ROCKS[i])


func _abalone_id(index: int) -> String:
	return "abalone_%02d" % (index + 1)


func _release(zone: String) -> void:
	if zone == "reef" and is_instance_valid(_foraging):
		_foraging.unmount_abalone()
	var group: Node3D = _groups[zone]
	for id in actors.keys():
		if actors[id].node.get_parent() == group:
			actors.erase(id)
	remove_child(group)
	group.queue_free()
	_groups.erase(zone)
	releases[zone] += 1


func _budget(zone: String, anchor: Vector2, camera: Vector3, enabled: bool, radius: float) -> void:
	var active := _groups.has(zone)
	var horizontal := Vector2(camera.x,camera.z).distance_squared_to(anchor)
	if active and (not enabled or horizontal >= pow(radius + 8.0, 2)):
		_release(zone)
	elif not active and enabled and horizontal < radius * radius:
		var ready: bool = zone != "reef" or _stream.ready_at_world(Vector3(49,-3,11))
		if ready and _ready_assets(zone):
			_spawn_group(zone)


func update(delta: float, camera: Vector3, indoors: bool, submerged_mix: float) -> void:
	var dt := minf(delta, .05)
	_time += dt
	var solar: float = _stream._solar
	var sun: Vector3 = _stream._sun
	if not is_equal_approx(solar,_solar) or sun != _sun:
		_solar = solar
		_sun = sun
		_update_sun()
	_budget("outer",OUTER,camera,not indoors,48.0)
	_budget("reef",REEF,camera,not indoors,28.0)
	if is_instance_valid(_foraging) and _groups.has("reef") and shells.size() < ABALONE_ROCKS.size() and _time >= _anchor_retry_at:
		_anchor_retry_at = _time + 1.0
		_anchor_shells()
		_mount_missing_shells(_groups.reef)
	var probe := _time >= _next_rock_probe
	if probe:
		_next_rock_probe = _time + .09
	for id in actors:
		var row: Dictionary = actors[id]
		var kind: String = row.kind
		var phase: float = row.phase
		var cycle: float = _time*row.beat + phase
		var node: MeshInstance3D = row.node
		var planned := _position(kind,phase,cycle,_time)
		var pos := planned
		var show_range := 51.0 if kind=="whale" else (37.0 if kind=="dolphin" else 20.0)
		var under: bool = camera.y < _reef.waterline() + .9 or submerged_mix > .12
		var shown := camera.distance_squared_to(pos) < show_range*show_range and (under or kind=="dolphin")
		node.visible = shown
		if not shown:
			node.position = pos
			continue
		if kind != "butterfly":
			var surface: float = _reef.sample_surface_y(pos.x,pos.z,6.0)
			pos.y = minf(pos.y,surface-(2.9 if kind=="whale" else 1.0))
		var later := _position(kind,phase,cycle+row.beat*.05,_time+.05)
		var velocity := (later-planned)*20.0
		if kind == "butterfly":
			if not life_art_02_enabled:
				if probe or row.minY == INF:
					row.minY = _clear_fish_height(pos)
				pos.y = maxf(pos.y,row.minY)
			else:
				var hdir := Vector2(velocity.x, velocity.z)
				if probe or row.minY == INF:
					row.minY = _clear_fish_height_la02(pos, hdir)
				var target_y := clampf(maxf(pos.y, row.minY), row.minY, maxf(row.minY, _reef.waterline() - 0.36))
				var prev_y: float = target_y if row.smoothY == INF else float(row.smoothY)
				var rate := 12.0 if target_y > prev_y else 2.6
				var smooth_y := lerpf(prev_y, target_y, 1.0 - exp(-dt * rate)) if dt > 0.0 else target_y
				# Guarantee envelope safety floor while avoiding discrete upward snaps
				smooth_y = maxf(smooth_y, row.minY - 0.02)
				row.smoothY = smooth_y
				pos.y = smooth_y
				if dt > 0.001:
					var climb_v := clampf((smooth_y - prev_y) / dt, -0.65, 0.65)
					velocity.y = lerpf(velocity.y, climb_v, 0.55)
		var direction := velocity.normalized()
		var across := direction.cross(Vector3.UP).normalized()
		var up := across.cross(direction)
		var basis := Basis(direction,up,across).rotated(direction,.055*sin(cycle-.32)).scaled_local(Vector3.ONE*row.scale)
		node.transform = Transform3D(basis,pos)
		node.material_override.set_shader_parameter("tail_cycle",cycle)
		row.cycle = cycle
		row.tailM = (sin(cycle-3.85)*.95*pow(11.0/9.0,1.5) if kind=="whale" else sin(cycle-.86)*row.amplitude)*row.scale
		row.velocity = velocity
		if kind == "butterfly":
			updates.reef += 1
		else:
			updates.outer += 1


func _position(kind: String, phase: float, cycle: float, t: float) -> Vector3:
	match kind:
		"dolphin":
			var theta := t*SWIM_PACE+phase*.20+.25-SWIM_PACE*SWIM_THRUST/SWIM_BEAT*sin(cycle-1.02)
			return Vector3(78.0+9.8*sin(theta)-phase*1.7,-5.5+.63*phase+.32*sin(theta*1.8)+.11*sin(cycle-1.30),
				22.0+13.0*cos(theta)-phase*2.05)
		"whale":
			var theta := .090*t+phase
			return Vector3(105.0+17.0*sin(theta),-11.4+.68*sin(t*.12),32.0+15.0*cos(theta))
	var theta := phase+t*(.31+.008*phase)
	return Vector3(47.2+3.2*cos(theta)+.48*sin(phase),-1.27+.19*sin(2*theta),11.2+3.1*sin(theta))


func _clear_fish_height(pos: Vector3) -> float:
	# Read rock tops for the swept swimming lane, ahead and below the body.
	var space := get_world_3d().direct_space_state
	var top := -8.0
	for off in [Vector2.ZERO,Vector2(.24,0),Vector2(-.24,0),Vector2(0,.24),Vector2(0,-.24)]:
		var point := Vector3(pos.x+off.x, _reef.waterline()-.23,pos.z+off.y)
		var query := PhysicsRayQueryParameters3D.create(point,point+Vector3.DOWN*6.0,1|16)
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			top = maxf(top,hit.position.y)
	return top+.34


func _clear_fish_height_la02(pos: Vector3, heading_xz: Vector2) -> float:
	# LIFE-ART-02 (OP-16): Directed footprint + forward lookahead probe covering body/tail envelope.
	var space := get_world_3d().direct_space_state
	var fwd := heading_xz.normalized() if heading_xz.length_squared() > 1e-6 else Vector2(1.0, 0.0)
	var side := Vector2(-fwd.y, fwd.x)
	var top := -8.0
	var offsets := [
		Vector2.ZERO,
		fwd * 0.42,
		fwd * 0.96,
		-fwd * 0.34,
		side * 0.38,
		-side * 0.38,
	]
	for off: Vector2 in offsets:
		var point := Vector3(pos.x + off.x, _reef.waterline() + 0.05, pos.z + off.y)
		var query := PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 6.5, 1 | 16)
		query.collide_with_areas = false
		query.hit_back_faces = true
		var hit := space.intersect_ray(query)
		la02_rock_queries += 1
		if not hit.is_empty():
			top = maxf(top, hit.position.y)
	return minf(top + 0.42, _reef.waterline() - 0.36)


func _update_sun() -> void:
	for material in _materials.values():
		material.set_shader_parameter("solar_weight",_solar)
		material.set_shader_parameter("sun_direction",_sun)
	for groups in _groups.values():
		for node in groups.get_children():
			node.material_override.set_shader_parameter("solar_weight",_solar)
			node.material_override.set_shader_parameter("sun_direction",_sun)


func status() -> Dictionary:
	var rows := {}
	for id in actors:
		var a: Dictionary = actors[id]
		var p: Vector3 = a.node.position
		rows[id] = {"kind":a.kind,"xyz":[p.x,p.y,p.z],"velocity":[a.velocity.x,a.velocity.y,a.velocity.z],
			"heading":[a.node.basis.x.x/a.scale,a.node.basis.x.y/a.scale,a.node.basis.x.z/a.scale],
			"cycle":a.cycle,"flukeM":a.tailM,"visible":a.node.visible,"scale":a.scale,"rockFloorLimit":a.minY if a.minY != INF else null}
	var attachments := []
	for s in shells:
		attachments.append({"id":s.id,"collider":s.rock,"contact":[s.contact.x,s.contact.y,s.contact.z],
			"normal":[s.normal.x,s.normal.y,s.normal.z],"mounted":_groups.has("reef")})
	return {"actors":rows,"attached":attachments,"mounts":mounts.duplicate(),"releases":releases.duplicate(),
		"updates":updates.duplicate(),"mountUsec":mount_usec.duplicate(),"cachedMeshes":_meshes.size(),"liveGroups":_groups.size(),
		"lifeArt02Enabled":life_art_02_enabled,"la02RockQueries":la02_rock_queries}
