extends "../g20/qa.gd"

const TownRoute := preload("res://scripts/g08_validation.gd")
const ORIGIN := Vector2i(0,1)
var data:Dictionary={}
var life_samples:Array=[]
var last_life_ms:=0
var crab_id:=""
var nframes_menu:=0
var last_duration:=0.0
var last_sample_load:=0
var last_breaths:=0
var audio_events:Array=[]
var motion_i:=0
var motion_end:=0
var last_motion_ms:=0

func _start_game()->void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app=current_scene
	# Setup only. Movement, interaction and persistence use normal input.
	app._dismiss_intro("skipped")
	app.life_ui.close_all_panels()
	app.player.set_mouse_capture(true)
	for i in 8:await process_frame

func _run()->void:
	_run_start_us=Time.get_ticks_usec()
	await _start_game()
	data={"pid":OS.get_process_id(),"args":OS.get_cmdline_user_args(),"build":app.G07_BUILD}
	var stream:Node=app.worlds.reef_water.g20_stream
	if qa_mode=="default":
		data["default"]={"no_stream":stream==null,"scuba_off":not app.audio_env.scuba_gear_mode,"slot":app.session_path}
	elif qa_mode=="reload":
		await _tap(KEY_F9)
		for i in 24:await process_frame
		data["reload"]=ledger()
		data["reload"]["stacks"]=app.inventory.stacks.duplicate(true)
	elif qa_mode=="shop":
		await shop()
	elif stream!=null:
		await route(stream)
	_write_json("qa.json",data)
	print("G21_QA_DONE ",qa_mode)
	app.request_game_exit()

func ledger()->Dictionary:
	return {"crabs":app.inventory.get_count("reef_crab"),"cup":app.inventory.get_count("decor_stoneware_cup"),
		"journal":app.dive_journal(),"renewable":app.inventory.renewable.duplicate(true),
		"pos":str(app.player.global_position),"water_mode":int(app.player.water_mode)}

func checkpoint(s:Node)->Dictionary:
	var r:=_prod_snapshot(s,ORIGIN)
	r["life"]=s.get_g21_life_stats()
	r["audio_players"]=app.audio_env.find_children("*","AudioStreamPlayer",true,false).size()
	r["static_bodies"]=s.find_children("*","StaticBody3D",true,false).size()
	var ids:Array=[]
	var instances:Array=[]
	var life:Dictionary=s.g21_tile_life.get(ORIGIN,{})
	for c in life.get("crabs",[]):
		ids.append([c.stable_id,str(c.origin_w)])
		instances.append(c.get_instance_id())
	for j in life.get("jellies",[]):
		ids.append(j.stable_id)
		instances.append(j.get_instance_id())
	r["origin_ids"]=ids
	r["origin_instances"]=instances
	r["origin_crab_state"]=ledger()
	return r

func observe()->void:
	var now:=Time.get_ticks_msec()
	var was_sampling:=_sampling_active
	_observe_prod()
	var a=app.audio_env
	if a.scuba_breaths_played!=last_breaths:
		audio_events.append({"ms":now,"breaths":a.scuba_breaths_played,"water_mode":int(app.player.water_mode),
			"water_mix":app.worlds.reef_water.water_blend})
		last_breaths=a.scuba_breaths_played
	if _sampling_active:
		nframes_menu+=int(app.life_ui.any_panel_open())
	if _sampling_active and now-last_life_ms>=1000:
		last_life_ms=now
		var s:Node=app.worlds.reef_water.g20_stream
		life_samples.append({"ms":now,"loads":s.loads,"active":s.active.size(),"visible":s.visible_tiles_count,
			"life":s.get_g21_life_stats(),"water":int(app.player.water_mode),"pos":str(app.player.global_position)})
	if was_sampling and not _sampling_active:
		last_sample_load=app.worlds.reef_water.g20_stream.loads
		
func motion_start(secs:float)->void:
	motion_end=Time.get_ticks_msec()+int(secs*1000)
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("frames"))
	while Time.get_ticks_msec()<motion_end:
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_msec()
		if now-last_motion_ms<110:continue
		last_motion_ms=now
		var img:=root.get_texture().get_image()
		img.resize(960,540,Image.INTERPOLATE_LANCZOS)
		img.save_jpg(out_dir.path_join("frames/%04d.jpg"%motion_i),.72)
		motion_i+=1

func nearest_crab(s:Node, require_id:="")->Node:
	var candidate:Node=null
	var distance:=INF
	for c in s.get_active_g21_crabs():
		if not c.is_catchable() or (require_id!="" and require_id!=c.stable_id):continue
		if require_id=="" and not c.stable_id.begins_with("g21_crab:0:1:"):continue
		var d:float=c.global_position.distance_to(app.player.camera.global_position)
		if d<distance:
			distance=d
			candidate=c
	return candidate

func hunt(s:Node, same_id:="")->Dictionary:
	var p:CharacterBody3D=app.player
	var cam:Camera3D=p.camera
	var c:=nearest_crab(s,same_id)
	if c==null:return {"found":false}
	crab_id=c.stable_id
	var before:=ledger()
	var end:=Time.get_ticks_msec()+10000
	var warning:float=0
	var movement:=0.0
	var states:Dictionary={}
	var previous:Vector3=c.global_position
	var attempted:=0
	var wrong_aim:=-1
	if same_id=="":
		await _aim_player_toward(p,cam,cam.global_position+(cam.global_position-c.get_aim_point()),20)
		await _tap(KEY_E)
		wrong_aim=app.inventory.get_count("reef_crab")
		motion_start(6)
	while Time.get_ticks_msec()<end and app.inventory.get_count("reef_crab")==before.crabs:
		var target:Vector3=c.get_aim_point()
		await _aim_player_toward(p,cam,target,4)
		var dist:=target.distance_to(cam.global_position)
		_key(KEY_W,dist>1.54)
		_key(KEY_CTRL,cam.global_position.y>target.y+.50)
		await physics_frame
		warning=maxf(warning,c.last_defense)
		movement+=previous.distance_to(c.global_position)
		previous=c.global_position
		states[c.state]=int(states.get(c.state,0))+1
		if dist<2.4 and c.escapes>0 and (c.last_defense<.15 or Time.get_ticks_msec()>end-2200):
			await _tap(KEY_E)
			attempted+=1
	_key(KEY_W,false)
	_key(KEY_CTRL,false)
	var first:=ledger()
	await _tap(KEY_E)
	return {"id":crab_id,"before":before,"after":first,"duplicate":ledger(),
		"wrong_aim_count":wrong_aim,"attempts":attempted,"escapes":c.escapes,"defense_peak":warning,
		"path_m":movement,"states":states,"ping":app.foraging.pickup_sfx.stream==app.foraging.water_sound}

func route(s:Node)->void:
	var p:CharacterBody3D=app.player
	var c:Camera3D=p.camera
	var rp:=BufferProbe.new()
	var comp:=Compositor.new()
	comp.compositor_effects=[rp]
	c.compositor=comp
	for i in 3:await RenderingServer.frame_post_draw
	data["render"]={"buffers":rp.read(),"renderer":RenderingServer.get_current_rendering_method(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),
		"space_a":is_instance_valid(app.worlds.space_budget) and app.worlds.space_budget.active,"sdfgi":app.lighting.env_res.sdfgi_enabled,"sun_shadow":app.lighting.sun_light.shadow_enabled}
	c.compositor=null
	process_frame.connect(observe)
	data["depart"]=await _depart_cottage(p,c)
	await _move_toward_xz(p,c,Vector3(40,0,11),.8,19,true)
	await _hold(KEY_CTRL,1)
	await _settle_stream(s,3000)
	data["shelf_start"]=checkpoint(s)
	data["freedive_breaths"]=app.audio_env.scuba_breaths_played
	await _tap(KEY_N)
	data["first_catch"]=await hunt(s)
	await _snap("crab")
	var saved_id:=crab_id
	# Look at nearest jelly with normal mouse input, then reject capture.
	var best:Node=null
	var dist:=INF
	for j in s.get_active_g21_jellies():
		var d:float=c.global_position.distance_to(j.global_position)
		if j.visible and d<dist:
			best=j
			dist=d
	if best!=null:
		await _aim_player_toward(p,c,best.global_position,16)
		var j0:Vector3=best.global_position
		await _snap("jelly")
		motion_start(3)
		await _tap(KEY_E)
		await create_timer(3.1).timeout
		data["jelly"]={"id":best.stable_id,"distance":dist,"drift_m":j0.distance_to(best.global_position),"after_e":ledger()}
	# Clear the shallow rock shelf before beginning the same eastbound dive.
	# A correctly converged heading no longer accidentally zigzags around it.
	await _hold(KEY_SPACE,3)
	await _move_toward_xz(p,c,Vector3(54,0,10),1.8,12,true)
	await _hold(KEY_CTRL,1.5)
	var loads0:int=s.loads
	_first_drawn=Engine.get_frames_drawn()
	_last_drawn=_first_drawn
	_sample_start_us=Time.get_ticks_usec()
	_last_frame_us=_sample_start_us
	_sampling_active=true
	await _move_in_3d(p,c,Vector3(178,-6,10),2.4,44,true)
	_sampling_active=false
	var sorted:=_frame_samples_ms.duplicate()
	sorted.sort()
	var sec:=0.0
	for ms in sorted:sec+=ms/1000
	data["performance"]={"seconds":sec,"fps":(_last_drawn-_first_drawn)/maxf(.001,sec),"drawn":_last_drawn-_first_drawn,
		"p95":_percentile(sorted,.95),"p99":_percentile(sorted,.99),"max":sorted.back() if not sorted.is_empty() else 0,
		"loads":last_sample_load-loads0,"menu_frames":nframes_menu,"frame_ms":_frame_samples_ms,"life":life_samples}
	data["away1"]=checkpoint(s)
	await _snap("deep")
	if qa_mode=="performance":
		return
	await _hold(KEY_SPACE,4)
	await _move_toward_xz(p,c,Vector3(40,0,11),1.3,46,true)
	await _settle_stream(s,2500)
	data["return1"]=checkpoint(s)
	data["surface_audio"]={"breaths":app.audio_env.scuba_breaths_played,"playing":app.audio_env.scuba_player.playing,"mix":app.worlds.reef_water.water_blend}
	await _move_toward_xz(p,c,Vector3(3,0,10.1),.6,15,true)
	await _move_toward_xz(p,c,Vector3(1,0,10.1),.6,5,true)
	await create_timer(1.6).timeout
	data["ashore"]=ledger()
	data["trade_rollback"]=app.inventory.try_trade_offer("offer_stoneware_cup",true)
	data["after_rollback"]=ledger()
	data["trade"]=app.inventory.try_trade_offer("offer_stoneware_cup")
	data["after_trade"]=ledger()
	await _move_toward_xz(p,c,Vector3(40,0,11),.8,18,true)
	await _hold(KEY_CTRL,1)
	if saved_id!="":data["second_catch"]=await hunt(s,saved_id)
	await _hold(KEY_SPACE,4)
	await _move_toward_xz(p,c,Vector3(178,0,10),2.4,46,true)
	data["away2"]=checkpoint(s)
	await _move_toward_xz(p,c,Vector3(40,0,11),1.3,46,true)
	await _settle_stream(s,2500)
	data["return2"]=checkpoint(s)
	await _move_toward_xz(p,c,Vector3(3,0,10.1),.8,16,true)
	await _tap(KEY_J)
	data["journal_visible"]=app.life_ui.any_panel_open()
	await _snap("journal")
	await _tap(KEY_ESCAPE)
	await _tap(KEY_F5)
	data["written"]=FileAccess.file_exists(app.session_path)
	data["final"]=ledger()
	data["breath_events"]=audio_events
	data["stream_events"]=_stream_events
	process_frame.disconnect(observe)


func shop()->void:
	await _tap(KEY_F9)
	for i in 12:await process_frame
	app.player.set_mouse_capture(true)
	var runner:=TownRoute.new()
	app.add_child(runner)
	runner.host=app
	var before:=ledger()
	var reached:bool=await runner._follow([Vector3(-4.0,0,6.5),Vector3(-6.61,0,4.08),
		Vector3(-.6,0,3.65),Vector3(2.55,0,1.45),Vector3(3.45,0,-5.7)])
	var entered:bool=reached and await runner._visit("grocery")
	var opened:=false
	var clicked:=false
	if entered:
		var point:Vector3=app.worlds.town.local_to_world("grocery_harbor",Vector3(-1.1,0,.50))
		await runner._walk(point,.30,5.0)
		await runner._aim_player_via_mouse_motion(app.foraging.interact_zones[0].pos,7)
		await _tap(KEY_E)
		for i in 12:await process_frame
		opened=app.life_ui.shop_panel.visible
		if opened:
			var btn:Button=runner._button(app.life_ui.shop_offers_box,"兑换 (2值)")
			if btn!=null:
				await runner._click(btn)
				clicked=true
	data["shop"]={"before":before,"entered":entered,"opened":opened,"clicked":clicked,"after":ledger()}
	runner.queue_free()
