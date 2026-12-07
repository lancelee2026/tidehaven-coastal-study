extends SceneTree
## Measures the live R01 entrance meshes and static clearance without moving a player.

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args.find("--out-dir")
	if out < 0 or out + 1 >= args.size() or not args[out+1].begins_with("/tmp/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var app := current_scene
	var town: Node3D = app.worlds.town
	if not app.worlds.g23_r01_enabled:
		quit(2)
		return
	await physics_frame
	await physics_frame
	var space := app.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var player_shape: CapsuleShape3D
	var keeper_shape: CapsuleShape3D
	for node in app.player.get_children():
		if node is CollisionShape3D and node.shape is CapsuleShape3D:
			player_shape = node.shape
			break
	for node in app.residents.actors.cafe_keeper.get_children():
		if node is CollisionShape3D and node.shape is CapsuleShape3D:
			keeper_shape = node.shape
			break
	var shop: Dictionary = town.correction.moves.grocery_harbor
	var tie: Vector3 = town.vector(shop.approach.at)
	var front: Vector3 = town.local_to_world("grocery_harbor", Vector3(-2.4, 0, 4.65))
	var span := (front - tie)
	var side := Vector3(-span.z,0,span.x).normalized()
	var grade := []
	for step in 13:
		var at := tie.lerp(front, step / 12.0)
		for offset in [-0.52, 0.0, 0.52]:
			var point: Vector3 = at + side * offset
			var audit := _layers(space, point, 8.1, 6.3)
			grade.append({"step":step, "offset":offset, "xz":[point.x,point.z], "layers":audit})
	var cafe := []
	for z in [2.38, 2.78, 3.16, 3.56, 3.85, 4.04]:
		for x in [0.96, 1.12, 1.22, 1.42, 1.62, 1.82, 2.02, 2.4, 2.65, 2.98, 3.18]:
			var point: Vector3 = town.local_to_world("cafe_wharf", Vector3(x,0,z))
			var ground := _layers(space, point, point.y+0.20, point.y-0.30)
			var overlaps := []
			if not ground.is_empty():
				var probe := PhysicsShapeQueryParameters3D.new()
				probe.collision_mask = 1
				probe.shape = keeper_shape
				probe.transform.origin = Vector3(point.x,ground[0].y+keeper_shape.height*0.5+0.035,point.z)
				for hit in space.intersect_shape(probe):
					overlaps.append(str(hit.collider.get_path()))
			cafe.append({"local_xz":[x,z],"support":ground,"navigable":not ground.is_empty() and overlaps.is_empty(),"overlaps":overlaps})
	var result := {"playerCapsule":{"radius":player_shape.radius,"height":player_shape.height},
		"keeperCapsule":{"radius":keeper_shape.radius,"height":keeper_shape.height},
		"grocery":grade,"cafe":cafe, "method":"vertical collision rays per body and static wall capsule overlap"}
	var file := FileAccess.open(args[out+1].path_join("access-survey.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "	"))
	file.close()
	await app.audio_env.stop_for_exit()
	quit()

func _layers(space: PhysicsDirectSpaceState3D, at: Vector3, high: float, low: float) -> Array:
	var results := []
	var exclude: Array[RID] = []
	for i in 5:
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x,high,at.z),Vector3(at.x,low,at.z),1,exclude)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		results.append({"body":str(hit.collider.get_path()),"y":hit.position.y,"normalY":hit.normal.y})
		exclude.append(hit.rid)
	return results
