extends SceneTree
## Captures a real ~14s Master-bus audio mix audition sample for TE-G21:
##   0.0 - 2.5s : Shore surface ambience (scuba OFF)
##   2.5 - 5.5s : Freedive underwater (scuba OFF, 0 regulator breaths)
##   5.5 - 11.5s: Optional Scuba Audio ON underwater (CC0 regulator breath + underwater catch ping)
##   11.5 - 14.0s: Return to surface (smooth fade-out & stop)

const OUT_WAV := "/tmp/g21_audio_mix_raw.wav"

func _initialize() -> void:
	call_deferred("_run")

func _place_cam(m: Node, pos: Vector3) -> void:
	var p = m.player
	p.global_position = pos - Vector3(0.0, 1.48, 0.0)
	p.velocity = Vector3.ZERO
	var wl: float = m.worlds.reef_water.waterline()
	p.water_mode = p.WaterMode.SUBMERGED if pos.y < wl - 0.1 else p.WaterMode.LAND

func _write_wav(path: String, wav: AudioStreamWAV) -> int:
	var pcm: PackedByteArray = wav.data
	if pcm.is_empty():
		return 0
	var sr: int = wav.mix_rate
	var ch: int = 2 if wav.stereo else 1
	var bits: int = 16 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 8
	var byte_rate: int = sr * ch * (bits / 8)
	var block_align: int = ch * (bits / 8)
	var data_sz: int = pcm.size()
	var hdr := PackedByteArray()
	hdr.append_array("RIFF".to_ascii_buffer())
	hdr.resize(44)
	hdr.encode_u32(4, 36 + data_sz)
	var wave_fmt := "WAVEfmt ".to_ascii_buffer()
	for i in wave_fmt.size(): hdr[8 + i] = wave_fmt[i]
	hdr.encode_u32(16, 16)
	hdr.encode_u16(20, 1)
	hdr.encode_u16(22, ch)
	hdr.encode_u32(24, sr)
	hdr.encode_u32(28, byte_rate)
	hdr.encode_u16(32, block_align)
	hdr.encode_u16(34, bits)
	var data_tag := "data".to_ascii_buffer()
	for i in 4: hdr[36 + i] = data_tag[i]
	hdr.encode_u32(40, data_sz)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return -1
	f.store_buffer(hdr)
	f.store_buffer(pcm)
	f.close()
	return data_sz

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while (current_scene == null or not current_scene.has_method("dive_journal")) and Time.get_ticks_msec() - t0 < 20000:
		await process_frame
	var m = current_scene
	for _i in 25: await process_frame
	m.player.benchmark_override = true
	if m.life_ui != null: m.life_ui.close_all_panels()
	m.lighting.set_weather("day")

	var aud = m.audio_env
	var foraging = m.foraging
	aud.set_scuba_mode(false)
	aud.scuba_breaths_played = 0

	var master_idx := AudioServer.get_bus_index("Master")
	var rec_fx := AudioEffectRecord.new()
	AudioServer.add_bus_effect(master_idx, rec_fx)
	for _i in 5: await process_frame
	rec_fx.set_recording_active(true)

	var surf_pt := Vector3(26.0, 1.35, 10.0)
	var dive_pt := Vector3(41.0, -2.2, 10.0)

	# 0.0-2.5s: Surface (scuba OFF)
	var ts := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ts < 2500:
		_place_cam(m, surf_pt)
		await process_frame

	# 2.5-5.5s: Freedive underwater (scuba OFF)
	ts = Time.get_ticks_msec()
	while Time.get_ticks_msec() - ts < 3000:
		_place_cam(m, dive_pt)
		await process_frame
	var freedive_cnt: int = int(aud.scuba_breaths_played)

	# 5.5-11.5s: Scuba ON underwater + underwater catch ping at +3.6s
	aud.set_scuba_mode(true)
	var pinged := false
	ts = Time.get_ticks_msec()
	while Time.get_ticks_msec() - ts < 6000:
		_place_cam(m, dive_pt)
		if not pinged and Time.get_ticks_msec() - ts >= 3600:
			pinged = true
			if foraging.pickup_sfx != null and foraging.water_sound != null:
				foraging.pickup_sfx.stream = foraging.water_sound
				foraging.pickup_sfx.play()
		await process_frame
	var scuba_cnt: int = int(aud.scuba_breaths_played)

	# 11.5-14.0s: Return to surface (smooth fade-out & stop)
	ts = Time.get_ticks_msec()
	while Time.get_ticks_msec() - ts < 2500:
		_place_cam(m, surf_pt)
		await process_frame

	rec_fx.set_recording_active(false)
	for _i in 4: await process_frame
	var wav: AudioStreamWAV = rec_fx.get_recording()
	var bytes_written := 0
	if wav != null:
		bytes_written = _write_wav(OUT_WAV, wav)
		print("[G21_AUDIO] Captured wav bytes=%d sr=%d stereo=%s fmt=%d freedive_breaths=%d scuba_breaths=%d" % [
			bytes_written, wav.mix_rate, str(wav.stereo), wav.format, freedive_cnt, scuba_cnt
		])
	else:
		print("[G21_AUDIO] ERROR: get_recording() returned null")
	AudioServer.remove_bus_effect(master_idx, AudioServer.get_bus_effect_count(master_idx) - 1)
	if m.audio_env != null:
		await m.audio_env.stop_for_exit()
	quit(0 if bytes_written > 10000 else 1)
