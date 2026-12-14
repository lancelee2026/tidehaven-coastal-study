extends "develop.gd"
## Independent collision and lifecycle observations outside the formal performance window.

func _extra_check() -> void:
	reef = app.worlds.reef_water
	stream = reef.g20_stream
	hold = app.worlds.wreck_interior
	extension = app.worlds.sea_art_a03.wreck_exploration
	marine = app.worlds.g34b_marine
	_data["fixtures"] = travel_fixtures
	match _arg("--g34b-case","habitat"):
		"habitat": await _habitat()
		"crab":
			await _crab_case()
			if checks.get("oldPickupIfReached",false):
				await _crab_after_harvest()
		"save","rollback","replay":
			await _compatibility()
			_data["fixtureScope"] = "isolated authorized developer B-slot copy, cross-process bytes reused"


func _habitat() -> void:
	_set_marker("independent_reef_near_and_collision")
	_data["startup"] = marine.status()
	await _surface_fixture(40,9)
	checks.nativeDive = await _descend(-1.25)
	_data["entry"] = await _swim_leg(Vector3(45.2,-1.45,10.9),.45,9.0)
	var before: Dictionary = marine.status()
	_data["firstReefMount"] = before
	checks.threeRealAttachments = before.attached.size()==3
	var attachment := await _attachment_contacts()
	_data["independentRockContact"] = attachment
	checks.rockContact = attachment.size()==3 and attachment.all(func(row): return row.sameRock and row.residualM<.035 and row.normalAlignment>.98)
	if not before.actors.has("butterfly_01"):
		return
	var trajectory: Array = []
	var until := Time.get_ticks_msec()+21500
	while Time.get_ticks_msec()<until and _stop.is_empty():
		await physics_frame
		trajectory.append(_reef_sample())
		await _pause(.115)
	_data["actualRockCollisionTrack"] = trajectory
	var ids := {}
	for moment in trajectory:
		for id in moment.fish:
			var row: Dictionary = moment.fish[id]
			if not ids.has(id):
				ids[id] = {"tested":0,"rockHits":0,"previous":[],"maxStepM":0.0,"travelM":0.0}
			var summary: Dictionary = ids[id]
			summary.tested += 1
			summary.rockHits += int(not row.rockCollision.is_empty())
			if not summary.previous.is_empty():
				var step := _point(row.xyz).distance_to(_point(summary.previous))
				summary.maxStepM = maxf(summary.maxStepM,step)
				summary.travelM += step
			summary.previous = row.xyz
	_data["collisionSummary"] = ids
	checks.rockLane = ids.size()==4 and ids.values().all(func(row): return row.tested>65 and row.rockHits==0 and row.travelM>10)
	_data["reefView"] = await _view("butterfly_01","qa_reef_copperband",2.1)
	if marine.shells.size()>=2:
		var shell: Dictionary = marine.shells[1]
		var edge: Vector3 = shell.contact
		await _swim_leg(edge+Vector3(-1.25,.17,-.34),.28,9.0)
		await _aim(edge+shell.normal*.025)
		_data["shellPhoto"] = await _photo("qa_reef_abalone")
		_data["shellPickup"] = app.foraging.try_collect_forage_node(shell.id).get("reason")
	_set_marker("independent_reef_remount")
	await _rise()
	var x: float = pilot.global_position.x
	var z: float = pilot.global_position.z
	var left := await _walk_player(x,52,.85,25)
	var away: Dictionary = marine.status()
	var returned := await _walk_player(x,z,.85,25)
	var again: Dictionary = marine.status()
	checks.remountAnchors = left and returned and away.releases.reef>before.releases.reef and again.mounts.reef>before.mounts.reef and again.attached==before.attached
	var cottage := Vector3(-6.4,4.4,-.9)
	pilot.place_at_look(cottage,cottage+Vector3.FORWARD,pilot.eye_height)
	travel_fixtures.append({"scope":"single cottage fixture after real reef leave and return","position":_bare(cottage)})
	await _pause(.6)
	var indoor: Dictionary = marine.status()
	var indoor_counters := _counters()
	await _pause(2.0)
	var later: Dictionary = marine.status()
	_data["lifecycle"] = {"away":away,"back":again,"indoors":indoor,"indoorsLater":later,
		"indoorCounters":indoor_counters,"indoorCountersLater":_counters()}
	checks.noIndoorUpdates = app.worlds.is_player_indoors(cam.global_position) and indoor.liveGroups==0 and later.liveGroups==0 and indoor.updates==later.updates
	checks.reuseBounded = again.cachedMeshes<=4 and later.cachedMeshes==again.cachedMeshes


func _attachment_contacts() -> Array:
	await physics_frame
	var rows: Array = []
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	for shell in marine.shells:
		var normal: Vector3 = shell.normal
		var contact: Vector3 = shell.contact
		var ray := PhysicsRayQueryParameters3D.create(contact+normal*.08,contact-normal*.08,1|16,[pilot.get_rid()])
		var hit := space.intersect_ray(ray)
		rows.append({"id":shell.id,"sameRock":not hit.is_empty() and String(hit.collider.name)==shell.rock,
			"residualM":contact.distance_to(hit.position) if not hit.is_empty() else -1,
			"normalAlignment":normal.dot(hit.normal) if not hit.is_empty() else -1})
	return rows


func _reef_sample() -> Dictionary:
	var rows := {}
	var space: PhysicsDirectSpaceState3D = pilot.get_world_3d().direct_space_state
	for id in marine.actors:
		var actor: Dictionary = marine.actors[id]
		if actor.kind!="butterfly":
			continue
		var fish: MeshInstance3D = actor.node
		var bounds := fish.mesh.get_aabb()
		var box := BoxShape3D.new()
		var scale := fish.global_basis.get_scale().abs()
		box.size = bounds.size*scale
		# Use an envelope of the actual body for conservative collision with registered rock/terrain bodies.
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = box
		query.transform = Transform3D(fish.global_basis.orthonormalized(),fish.global_transform*bounds.get_center())
		query.collision_mask = 1|16
		query.exclude = [pilot.get_rid()]
		var hits := space.intersect_shape(query,12)
		var names := []
		for hit in hits:
			names.append(String(hit.collider.name))
		rows[id] = {"xyz":_bare(fish.global_position),"heading":_bare(fish.global_basis.x.normalized()),
			"sizeM":_bare(box.size),"visible":fish.visible,"cycle":actor.cycle,"rockCollision":names}
	return {"ms":Time.get_ticks_msec(),"fish":rows}


func _find_crab(id: String):
	for actor in stream.get_active_g21_crabs():
		if is_instance_valid(actor) and actor.stable_id==id:
			return actor
	return null


func _crab_after_harvest() -> void:
	_set_marker("independent_crab_resource_recovery")
	var id: String = _data.crabId
	var actor = _find_crab(id)
	if actor==null:
		return
	var origin: Vector3 = actor.origin_w
	var instance: int = actor.get_instance_id()
	var n: int = app.inventory.get_count("reef_crab")
	var uses: Dictionary = app.inventory.renewable[id].duplicate()
	await _tap(KEY_E)
	await _pause(.35)
	var early: Dictionary = app.foraging.try_collect_forage_node(id)
	checks.noImmediateDuplicate = n==app.inventory.get_count("reef_crab") and not early.ok
	await _rise()
	var away := await _walk_player(148,origin.z,1.5,52)
	var absent := _find_crab(id)==null
	var outward_feet: Vector3 = pilot.global_position
	var disabled_out: bool = not app.inventory.renewable_available(id)
	var back := await _walk_player(origin.x-1.8,origin.z,1.2,52)
	var returned = _find_crab(id)
	var returned_instance := 0 if returned==null else int(returned.get_instance_id())
	var collect_after_reload: Dictionary = app.foraging.try_collect_forage_node(id)
	_data["postHarvestChunkCycle"] = {"destination":_bare(outward_feet),"left":away,"absent":absent,
		"remainedUnavailable":disabled_out,"returned":back,"id":id,"instanceBefore":instance,
		"instanceAfter":returned_instance,"repeatAttempt":collect_after_reload,
		"countStable":app.inventory.get_count("reef_crab")==n}
	checks.remountDoesNotDuplicate = away and absent and disabled_out and back and returned_instance!=0 and returned_instance!=instance and not collect_after_reload.ok and app.inventory.get_count("reef_crab")==n
	_write_report()
	var ok := await _walk_player(7,origin.z,1.0,24.0)
	var timer := Time.get_ticks_msec()+66000
	var at_land: Array = []
	while Time.get_ticks_msec()<timer and _stop.is_empty() and not app.inventory.renewable_available(id):
		at_land.append({"feet":_bare(pilot.global_position),"mode":pilot.water_mode,"sim":app.inventory.simulated_seconds,
			"distanceM":origin.distance_to(pilot.global_position),"active":_find_crab(id)!=null,"available":app.inventory.renewable_available(id)})
		await _pause(1.0)
	_data["harvestRecovery"] = {"initialInstance":instance,"heldCount":n,"renewableBefore":uses,
		"duplicateAttempt":early,"landArrival":ok,"waiting":at_land,"renewableAfter":app.inventory.renewable[id].duplicate(),
		"unchangedCount":n==app.inventory.get_count("reef_crab")}
	checks.existingRecovery = ok and app.inventory.renewable_available(id) and app.inventory.simulated_seconds>=float(uses.nextAt) and n==app.inventory.get_count("reef_crab")


func _snapshot_save(saved: Dictionary) -> Dictionary:
	var restored := super._snapshot_save(saved)
	restored["version"] = saved.get("schemaVersion")=="2.1.0" and saved.get("townStory")=="g33b" and int(saved.residentLife.version)==3
	restored["sixActors"] = app.residents.actors.size()==6
	restored["knownCollectedIds"] = app.inventory.collected_forage.keys()==saved.inventory.collectedForage.keys()
	restored["renewableRecords"] = app.inventory.renewable==saved.inventory.renewable
	var desired := _point(saved.player.pos)
	var actual: Vector3 = pilot.global_position
	restored["sameWaterColumn"] = _xz_error(desired,actual)<.22
	restored["safeUnderwaterSave"] = desired.y>=reef.waterline()-2.0 or (actual.y>reef.waterline()-1.0 and pilot.water_mode!=pilot.WaterMode.SUBMERGED)
	_data["column"] = {"from":_bare(desired),"restored":_bare(actual),"mode":pilot.water_mode,"waterline":reef.waterline()}
	return restored
