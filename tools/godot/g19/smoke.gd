extends SceneTree
var lab
var output:String
var report:Dictionary={}
func _initialize()->void:call_deferred("run")
func key(code:Key,on:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=on
	Input.parse_input_event(e)
func hold(code:Key,seconds:float)->void:
	key(code,true)
	await create_timer(seconds).timeout
	key(code,false)
	await physics_frame
func probe()->Dictionary:
	var p:Vector3=lab.player.position
	var hit:=lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP*.6,p-Vector3.UP*45,1,[lab.player.get_rid()])) as Dictionary
	return {"p":str(p),"id":str(lab.tiles.center),"loads":lab.tiles.loads,"released":lab.tiles.releases,"queue":lab.tiles.pending.size(),"hit_y":hit.position.y if hit else null,"surface_y":lab.tiles.survey.height(p.x,p.z),"floor":lab.player.is_on_floor()}
func shot(name_now:String)->void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(output.path_join(name_now+".jpg"),.82)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	output=args[args.find("--output")+1]
	change_scene_to_file("res://experiments/g19/world.tscn")
	await scene_changed
	lab=current_scene
	var start:=Time.get_ticks_msec()
	while lab.tiles.loads<285 and Time.get_ticks_msec()-start<24000:await process_frame
	report["initial_ms"]=Time.get_ticks_msec()-start
	var motion:=InputEventMouseMotion.new()
	motion.relative=Vector2(50,65)
	Input.parse_input_event(motion)
	await create_timer(.4).timeout
	report["start"]=probe()
	if args.has("--g19-fail-west"):
		await hold(KEY_A,1.6)
		report["blocked"]=probe()
		await hold(KEY_D,1.6)
		report["retreated"]=probe()
	elif lab.coast:
		await shot("platform")
		await hold(KEY_W,4.5)
		report["shore"]=probe()
		await shot("shore")
		key(KEY_SHIFT,true)
		await hold(KEY_W,7)
		key(KEY_SHIFT,false)
		await hold(KEY_CTRL,3)
		motion=InputEventMouseMotion.new()
		motion.relative=Vector2(1460,-40)
		Input.parse_input_event(motion)
		await create_timer(.4).timeout
		report["toward_coast"]=probe()
		await shot("toward-coast")
	else:
		await hold(KEY_CTRL,1)
		report["contact"]=probe()
		await hold(KEY_SPACE,.4)
		key(KEY_SHIFT,true)
		await hold(KEY_A,5.1)
		report["west"]=probe()
		await shot("offshore")
		await hold(KEY_D,5.1)
		report["return"]=probe()
		await hold(KEY_W,7.8)
		report["north"]=probe()
		await shot("north")
		key(KEY_SHIFT,false)
	var file:=FileAccess.open(output.path_join("smoke.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	print(report)
	quit()
