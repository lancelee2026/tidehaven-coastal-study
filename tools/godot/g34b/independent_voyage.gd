extends "boat_approach.gd"
## Reuses helm input, independently audits hull identity, mesh bindings and animal motion.

var _tracks: Array = []
var _mount_events: Array = []
var _prior_frame := 0
var _prior_mounts := {}


func _extra_check() -> void:
	marine = app.worlds.g34b_marine
	_prior_mounts = marine.mounts.duplicate()
	_prior_frame = Time.get_ticks_usec()
	process_frame.connect(_first_mount_frame)
	await super._extra_check()
	_data["hullAfter"] = boat.hull.get_instance_id()
	_data["reboardFeet"] = _bare(pilot.global_position)
	_data["reboardBoat"] = _bare(boat.anchor)
	_data["fixtures"] = travel_fixtures
	_data["mountEvents"] = _mount_events
	if checks.get("originalHullReboard",false):
		_set_marker("qa_outer_real_release_return")
		var initial: Dictionary = marine.status()
		var origin: Vector3 = boat.anchor
		var trace: Array = []
		var left := await _sail_habitat(Vector3(93,0,90),trace)
		await _pause(.45)
		var away: Dictionary = marine.status()
		var back := await _sail_habitat(origin,trace)
		await _pause(.45)
		var returned: Dictionary = marine.status()
		_data["outerLifecycle"] = {"first":initial,"away":away,"back":returned,"route":trace}
		checks.realOuterReleaseAndReturn = left and back and away.releases.outer>initial.releases.outer and returned.mounts.outer>initial.mounts.outer and returned.cachedMeshes==away.cachedMeshes
	process_frame.disconnect(_first_mount_frame)


func _first_mount_frame() -> void:
	var now := Time.get_ticks_usec()
	if marine.mounts != _prior_mounts:
		_mount_events.append({"frameMs":(now-_prior_frame)*.001,"mounts":marine.mounts.duplicate(),
			"mountUsec":marine.mount_usec.duplicate(),"feet":_bare(pilot.global_position),"counters":_counters()})
		_prior_mounts = marine.mounts.duplicate()
	_prior_frame = now


func _descend(y: float) -> bool:
	_data["hullBeforeDive"] = boat.hull.get_instance_id()
	return await super._descend(y)


func _rise() -> void:
	if _arg("--qa-voyage-compact","no")=="yes":
		await super._rise()
		return
	_set_marker("qa_outer_motion_and_observation")
	var ids := ["dolphin_01","dolphin_02","whale_01"]
	var bindings := {}
	for id in ids:
		if marine.actors.has(id):
			bindings[id] = _binding(marine.actors[id].node)
	_data["outerMeshBindings"] = bindings
	checks.normalMeshOnly = bindings.size()==3 and bindings.values().all(func(b): return b.mesh and b.uv and b.color and b.noCollision)
	var observation: Array = []
	if checks.normalMeshOnly:
		var sampler := Timer.new()
		root.add_child(sampler)
		sampler.wait_time = .24
		sampler.timeout.connect(func(): _tracks.append(_ecology_frame()))
		sampler.start()
		observation.append(await _view("whale_01","qa_whale_pass",12.5))
		observation.append(await _view("dolphin_01","qa_dolphin_pass",6.0))
		observation.append(await _view("dolphin_02","qa_dolphin_companion",5.0))
		await _pause(8.20)
		sampler.stop()
		sampler.queue_free()
	_samples = _tracks
	var audit := {}
	var refusal := {}
	for id in bindings:
		audit[id] = _audit_track(id)
		refusal[id] = app.foraging.try_collect_forage_node(id).get("reason","")
	_data["outerTrack"] = _tracks
	_data["observation"] = observation
	_data["analysis"] = audit
	_data["collectAttempt"] = refusal
	checks.pureObservation = refusal.size()==3 and refusal.values().all(func(v): return v=="NOT_FOUND")
	checks.bodySize = checks.normalMeshOnly and absf(bindings.whale_01.lengthM-15.4)<.08 and absf(bindings.dolphin_01.lengthM-2.80)<.03 and absf(bindings.dolphin_02.lengthM-2.24)<.03
	checks.continuousCycles = audit.size()==3 and audit.values().all(func(r): return r.tailPositive and r.tailNegative and r.minimumClearanceM>0 and r.minimumSurfaceMarginM>0 and r.movedM>7)
	await super._rise()


func _binding(node: MeshInstance3D) -> Dictionary:
	var mesh: Mesh = node.mesh
	var channels: Array = mesh.surface_get_arrays(0)
	var material: ShaderMaterial = node.material_override
	return {"mesh":mesh!=null, "lengthM":mesh.get_aabb().size.x*node.global_basis.x.length(),
		"xyzM":_bare(mesh.get_aabb().size*node.global_basis.get_scale()),"uv":channels[Mesh.ARRAY_TEX_UV]!=null,
		"vertices":channels[Mesh.ARRAY_VERTEX].size(),"color":material.get_shader_parameter("body_color")!=null,
		"linearNormal":material.get_shader_parameter("normal_tex")!=null and material.get_shader_parameter("use_normal_tex")==true,
		"noCollision":node.find_children("*","CollisionObject3D",true,false).is_empty()}


func _walk_player(x: float,z: float,tolerance := 0.4,seconds := 9.0) -> bool:
	return await super._walk_player(x,z,tolerance,seconds+8.0)
