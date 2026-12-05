extends "../qa_g17_cottage.gd"

func _sample(label: String, seconds: float) -> void:
	var context:Array=[]
	var last:=[0]
	var track:=func():
		var now:=Time.get_ticks_msec()
		if now-last[0]<1000:return
		last[0]=now
		var s=game.worlds.reef_water.g20_stream
		if s!=null:
			context.append({"ms":now,"loads":s.loads,"active":s.active.size(),"visible":s.visible_tiles_count,
				"pending":s.pending.size(),"life":s.get_g21_life_stats()})
	process_frame.connect(track)
	await super._sample(label,seconds)
	process_frame.disconnect(track)
	evidence["stream_and_life"]=context
