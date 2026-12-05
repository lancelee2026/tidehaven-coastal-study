extends "smoke.gd"
const Probe = preload("../verify_g13_quality.gd").BufferProbe
var frames:Array=[]
var events:Array=[]
var checkpoints:Dictionary={}
var sample_started:=0
var drawn:=0
var watched_id:=Vector2i(0,1)
var last_loads:=-1
var last_center:=Vector2i.ZERO
var started:=0

func move_mouse(relative:Vector2)->void:
	var event:=InputEventMouseMotion.new()
	event.relative=relative
	Input.parse_input_event(event)

func snapshot()->Dictionary:
	var d:=probe()
	d["time_ms"]=Time.get_ticks_msec()-started
	d["active"]=lab.tiles.active.size()
	d["near"]=lab.tiles.ready_tiles.size()
	d["nodes"]=Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	d["resources"]=Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	d["static"]=Performance.get_monitor(Performance.MEMORY_STATIC)
	d["video"]=Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	d["unloaded_origin"]=not lab.tiles.active.has(watched_id)
	return d

func fingerprint()->Dictionary:
	if not lab.tiles.active.has(watched_id):return {}
	var base:MeshInstance3D=lab.tiles.active[watched_id]
	var items:Array=[]
	for node in base.get_node("Near").get_children():
		if node is MultiMeshInstance3D:
			for index in node.multimesh.instance_count:
				items.append(node.multimesh.get_instance_transform(index))
		elif node is MeshInstance3D:
			items.append(node.transform)
	return {"id":str(watched_id),"instance":base.get_instance_id(),"bed":hash(base.mesh.surface_get_arrays(0)),"ecology":hash(items),"ecology_count":items.size(),"slots":hash(lab.tiles.survey.plants(0,1))}

func travel(code:Key,axis:int,target:float,limit_seconds:float)->void:
	key(code,true)
	var t:=Time.get_ticks_msec()
	var sign_now:=signf(target-float(lab.player.position[axis]))
	while sign_now*(target-float(lab.player.position[axis]))>0 and Time.get_ticks_msec()-t<limit_seconds*1000:
		await physics_frame
	key(code,false)
	await physics_frame

func observe()->void:
	var t:=Time.get_ticks_usec()
	if lab.tiles.loads!=last_loads or lab.tiles.center!=last_center:
		events.append([t-started*1000,str(lab.tiles.center),lab.tiles.loads,lab.tiles.releases,lab.tiles.pending.size(),lab.tiles.last_generate_us,lab.tiles.last_commit_us])
		last_loads=lab.tiles.loads
		last_center=lab.tiles.center
	if sample_started>0 and t-sample_started<=30000000:
		frames.append(t-sample_started)
		drawn=Engine.get_frames_drawn()

func settle()->void:
	var deadline:=Time.get_ticks_msec()+4000
	while (lab.tiles.job>=0 or not lab.tiles.pending.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame

func run()->void:
	var args:=OS.get_cmdline_user_args()
	output=args[args.find("--output")+1]
	change_scene_to_file("res://experiments/g19/world.tscn")
	await scene_changed
	lab=current_scene
	started=Time.get_ticks_msec()
	process_frame.connect(observe)
	await settle()
	await settle()
	var rp:=Probe.new()
	var compositor:=Compositor.new()
	compositor.compositor_effects=[rp]
	lab.camera.compositor=compositor
	for i in 3:await RenderingServer.frame_post_draw
	report["render"]={"buffers":rp.read(),"scale":root.scaling_3d_scale,"sdfgi":lab.lighting.env_res.sdfgi_enabled,
		"sun_shadow":lab.lighting.sun_light.shadow_enabled,"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"camera_far":lab.camera.far,"occlusion_culling":root.use_occlusion_culling}
	lab.camera.compositor=null
	checkpoints["start"]=snapshot()
	if args.has("--coast"):
		await run_shore()
		return
	await hold(KEY_CTRL,1.0)
	checkpoints["contact"]=snapshot()
	await hold(KEY_SPACE,1.2)
	var signatures:=[fingerprint()]
	key(KEY_SHIFT,true)
	var first_draw:=Engine.get_frames_drawn()
	sample_started=Time.get_ticks_usec()
	report["sample_start_us"]=sample_started-started*1000
	await travel(KEY_A,0,-334.0,39)
	report["rendered_frames"]=drawn-first_draw
	checkpoints["west"]=snapshot()
	move_mouse(Vector2(-350,170))
	await process_frame
	await shot("west-surface")
	move_mouse(Vector2(350,-170))
	await travel(KEY_D,0,.7,39)
	await settle()
	checkpoints["first_return"]=snapshot()
	signatures.append(fingerprint())
	await travel(KEY_W,2,-294.0,39)
	checkpoints["north"]=snapshot()
	await hold(KEY_CTRL,10)
	move_mouse(Vector2(600,70))
	await process_frame
	checkpoints["north_contact"]=snapshot()
	await shot("north-depth")
	move_mouse(Vector2(-600,-70))
	await hold(KEY_SPACE,10)
	await travel(KEY_S,2,38.0,39)
	key(KEY_SHIFT,false)
	await settle()
	checkpoints["second_return"]=snapshot()
	signatures.append(fingerprint())
	report["checkpoints"]=checkpoints
	report["signatures"]=signatures
	report["frame_us"]=frames
	report["stream_events"]=events
	write_report()

func write_report()->void:
	var file:=FileAccess.open(output.path_join("qa.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report))
	file.close()
	process_frame.disconnect(observe)
	quit()


func run_shore()->void:
	await shot("anchor")
	await travel(KEY_W,2,46,14)
	checkpoints["nearshore"]=snapshot()
	await hold(KEY_SPACE,3)
	move_mouse(Vector2(1510,70))
	await process_frame
	checkpoints["surface"]=snapshot()
	await shot("shore-surface")
	await hold(KEY_CTRL,4)
	checkpoints["inlet_depth"]=snapshot()
	await shot("shore-under")
	move_mouse(Vector2(-680,-50))
	await hold(KEY_D,4)
	checkpoints["inlet_side"]=snapshot()
	await shot("shore-side")
	report["checkpoints"]=checkpoints
	write_report()
