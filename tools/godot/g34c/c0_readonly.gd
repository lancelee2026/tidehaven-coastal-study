extends "res://../tools/godot/g34b/develop.gd"
## Read-only Gate C0 measurements, outside the Godot production subtree.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	marine = app.worlds.g34b_marine
	_set_marker("g34c_c0_inherited_j_and_porch")
	var camera_before: int = cam.get_instance_id()
	var before: Dictionary = app.dive_journal()
	await _tap(KEY_J)
	await _pause(.35)
	var journal_open: bool = is_instance_valid(app.life_ui.journal_panel)
	var mouse_during := Input.mouse_mode
	var scroll_present: bool = journal_open and not app.life_ui.journal_panel.find_children("*","ScrollContainer",true,false).is_empty()
	await _tap(KEY_ESCAPE)
	await _pause(.35)
	checks.existingJournalOpenClose = journal_open and scroll_present and not is_instance_valid(app.life_ui.journal_panel) and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
	_data["journal"] = {"opened":journal_open,"hasScroll":scroll_present,"mouseDuring":mouse_during,
		"mouseAfter":Input.mouse_mode,"sameCamera":cam.get_instance_id()==camera_before,"before":before,"after":app.dive_journal()}
	var deck_rows: Array = []
	await physics_frame
	for point in [Vector3(-4.52,2.68,.60),Vector3(-7.60,2.68,1.37),Vector3(-4.44,2.68,2.25)]:
		deck_rows.append(_deck_probe(point))
	_data["porchCandidates"] = deck_rows
	checks.atLeastOneSupportedSpot = deck_rows.any(func(row): return row.clear and row.supports.size()==9 and row.supports.all(func(hit): return hit.has("height")))
	_data["candidateBaseline"] = {"actualCamera":_bare(cam.global_position),"gearState":app.worlds.dive_experience.get_status(),"writesAttempted":0}


func _deck_probe(p: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	var supports: Array = []
	for dx in [-.25,0.0,.25]:
		for dz in [-.20,0.0,.20]:
			var at := p+Vector3(dx,0,dz)
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.42,at-Vector3.UP*.58,1|16,[pilot.get_rid()])
			var hit := space.intersect_ray(ray)
			supports.append({"x":at.x,"z":at.z} if hit.is_empty() else {"x":at.x,"z":at.z,"height":hit.position.y,"normalY":hit.normal.y,"body":String(hit.collider.name)})
	var footprint := BoxShape3D.new()
	footprint.size = Vector3(.56,.81,.42)
	var volume := PhysicsShapeQueryParameters3D.new()
	volume.shape = footprint
	volume.transform = Transform3D(Basis.IDENTITY,p+Vector3.UP*.44)
	volume.collision_mask = 1|16
	volume.exclude = [pilot.get_rid()]
	var blockers: Array = []
	for item in space.intersect_shape(volume,12):
		blockers.append(String(item.collider.name))
	return {"feet":_bare(p),"dimensions":_bare(footprint.size),"supports":supports,"clear":blockers.is_empty(),"blockers":blockers}
