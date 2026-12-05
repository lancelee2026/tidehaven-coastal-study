extends "../g20/qa.gd"

class EventProbe extends Node:
	var events:Array=[]
	var yaw_trace:Array=[]
	var subject:Node3D
	var tracing:=false
	func _process(_delta:float)->void:
		if tracing and is_instance_valid(subject):
			yaw_trace.append(subject.rotation.y)
	func _input(event:InputEvent)->void:
		if event is InputEventMouseMotion:
			events.append({"stage":"input","relative":[event.relative.x,event.relative.y],"screen":[event.screen_relative.x,event.screen_relative.y],"time":Time.get_ticks_usec()})
	func _unhandled_input(event:InputEvent)->void:
		if event is InputEventMouseMotion:
			events.append({"stage":"unhandled","relative":[event.relative.x,event.relative.y],"screen":[event.screen_relative.x,event.screen_relative.y],"time":Time.get_ticks_usec()})

func _run()->void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app=current_scene
	app._dismiss_intro("skipped")
	app.life_ui.close_all_panels()
	app.player.set_mouse_capture(true)
	var probe:=EventProbe.new()
	root.add_child(probe)
	await create_timer(2).timeout
	probe.events.clear()
	var before:float=app.player.rotation.y
	var requested:=Vector2(80,20)
	_mouse_rel(requested.x,requested.y)
	for i in 5:await process_frame
	var result={"requested":[requested.x,requested.y],"events":probe.events,"yaw_delta":app.player.rotation.y-before,
		"player_sensitivity":app.player.MOUSE_SENS,"viewport_size":str(root.size),"window_size":str(DisplayServer.window_get_size()),
		"content_scale_size":str(root.content_scale_size),"content_scale_mode":int(root.content_scale_mode),
		"stretch_transform":str(root.get_stretch_transform()),"screen_scale":DisplayServer.screen_get_scale()}
	probe.events=[]
	probe.subject=app.player
	probe.tracing=true
	var target:Vector3=app.player.global_position+Vector3(8,0,-8)
	await _aim_player_toward(app.player,app.player.camera,target,28)
	probe.tracing=false
	result["aim_target"]=str(target)
	result["aim_yaw_trace"]=probe.yaw_trace
	result["aim_events"]=probe.events
	_write_json("input-probe.json",result)
	print("QA_INPUT_PROBE ",JSON.stringify(result))
	app.request_game_exit()
