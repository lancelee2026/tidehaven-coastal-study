extends "shoulder.gd"

func _extra_check() -> void:
	var mode := _arg("--env-art-01-r01-case","geometry")
	if mode in ["junction-seed","junction-exit"]:
		bay_town = app.worlds.town
		_data["loop"] = []
		if mode == "junction-seed":
			await _second_legacy_point()
		else:
			await _native_load("seamF9")
			if checks.get("seamF9",false):
				checks.seamFootExit = await _walk_route([Vector3(2.80,0,-6.54), MAIN_JOIN],.16,false)
		return
	if mode == "paired":
		bay_town = app.worlds.town
		_data["loop"] = []
		await _native_load("matchedStart")
		if checks.get("matchedStart",false):
			await _formal_walk()
		return
	await super._extra_check()

func _sample_geometry() -> void:
	super._sample_geometry()
	var topology := {}
	for road in ROADS:
		var deck: MeshInstance3D = bay_town.get_node(road)
		var shoulder: MeshInstance3D = deck.get_node("GradedVerge")
		var body := shoulder.get_child(0) as StaticBody3D
		var collider := body.get_child(0) as CollisionShape3D
		var nav: NavigationMesh = bay_town.get_node(road+"_navigation").navigation_mesh
		topology[road] = {"bodyClass":body.get_class(),"collisionShape":collider.shape.get_class(),
			"bodyLayer":body.collision_layer,"collisionEnabled":not collider.disabled,
			"navVerticesHash":_sha_variant(nav.vertices)}
	_data.geometry["mountTopology"] = topology
	var border := []
	for i in 51:
		var x := lerpf(LEFT,RIGHT,i/50.0)
		for z in [SOUTH,NORTH]:
			border.append([x,z,_layers(x,z)])
	for i in 38:
		var z := lerpf(SOUTH,NORTH,i/37.0)
		for x in [LEFT,RIGHT]:
			border.append([x,z,_layers(x,z)])
	_data.geometry["border50mm"] = border
	var seam := []
	for i in 24:
		var x := 2.405+i*.008
		for j in 23:
			var z := -6.685+j*.008
			seam.append([x,z,_layers(x,z)])
	_data.geometry["saltwindSeam8mm"] = seam

func _formal_walk() -> void:
	if _arg("--env-art-01-r01-case","") == "paired":
		await super._formal_walk()


func _second_legacy_point() -> void:
	_set_marker("independent_legacy_saltwind_edge")
	var at := Vector2(2.50,-6.59)
	var ground := _ground_hit(at.x,at.y)
	if ground.is_empty():
		checks.secondLegacyHasSupport = false
		return
	var floor_point := _point(ground.at)
	var eye: Vector3 = floor_point + Vector3.UP*(pilot.DEFAULT_EYE_HEIGHT+.022)
	pilot.place_at_look(eye,eye+Vector3(.8,0,-.2),pilot.DEFAULT_EYE_HEIGHT)
	await _pause(.4)
	var witness := _observe_support()
	_data["fixture"] = {"scope":"Legacy isolated save seed only; settled on real support before native F5.",
		"planned":_xyz(floor_point),"settled":witness}
	checks.secondLegacyHasSupport = witness.grounded and not witness.support.is_empty() and witness.waterMode == 0
	if checks.secondLegacyHasSupport:
		await _tap(KEY_F5)
		await _pause(.25)
		await _native_load("legacySeamF5F9")
