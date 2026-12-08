extends Node3D
class_name AudioEnvironment

# TE-G03 Coastal & Hearth Spatial Ambient Audio Controller.
# - Loads 100% CC0 original seamless WAV loops from res://assets/audio/ (detached-safe).
# - Real Godot AudioServer bus architecture:
#     * Master -> AmbienceOutdoor (with live AudioEffectLowPassFilter driven by indoor/outdoor + door/window open state!)
#     * Master -> AmbienceIndoor  (hearth crackle + rain on window glass)
# - Weather-coupled crossfades (day / overcast / night rainstorm), M mute toggle, volume control, save/restore.

var muted: bool = false
var master_volume: float = 0.85
var outdoor_bus_idx: int = -1
var indoor_bus_idx: int = -1
var lowpass_fx: AudioEffectLowPassFilter = null

var ocean_player: AudioStreamPlayer3D
var wind_player: AudioStreamPlayer
var rain_ext_player: AudioStreamPlayer
var rain_glass_player: AudioStreamPlayer3D
var hearth_player: AudioStreamPlayer3D
var reef_ambience: AudioStreamPlayer

# TE-G21 Optional Scuba Audio Mode (OFF by default — zero oxygen timer, zero survival penalty).
# Uses 4 CC0 edited regulator breath clips from bluetime@72c124f (timsc / Freesound 274491).
const SCUBA_CLIP_PATHS := [
	"res://assets/audio/scuba_breath_01.mp3",
	"res://assets/audio/scuba_breath_02.mp3",
	"res://assets/audio/scuba_breath_03.mp3",
	"res://assets/audio/scuba_breath_04.mp3",
]
signal scuba_breath_started(breath_index: int, clip_duration: float, dominant_side: float)
var scuba_gear_mode: bool = false
var scuba_player: AudioStreamPlayer = null
var _scuba_clips: Array[AudioStream] = []
var _scuba_order: Array[int] = []
var _scuba_next_at: float = 0.0
var _scuba_sim_time: float = 0.0
var _scuba_gain: float = 0.0
var _scuba_was_submerged: bool = false
var scuba_breaths_played: int = 0

var current_cutoff_hz: float = 18000.0
var current_outdoor_db: float = 0.0
var loaded_streams: Dictionary = {}
var last_state: Dictionary = {}
var _stopping := false
# SEA-ART-A03 opt-in spatial mix polish (strictly OFF by default -> zero legacy impact!)
var sea_art_a03_enabled: bool = false
var _a03_swell_t: float = 0.0
var _a03_cove_duck: float = 0.0

func set_sea_art_a03_enabled(enabled: bool) -> void:
	sea_art_a03_enabled = enabled
	if not enabled and ocean_player != null:
		ocean_player.pitch_scale = 1.0

func set_a03_cove_duck(duck_weight: float) -> void:
	_a03_cove_duck = clampf(duck_weight, 0.0, 1.0)

func setup() -> void:
	_ensure_buses()
	_build_players()
	_apply_master_bus()

func _ensure_buses() -> void:
	outdoor_bus_idx = AudioServer.get_bus_index("AmbienceOutdoor")
	if outdoor_bus_idx == -1:
		AudioServer.add_bus()
		outdoor_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(outdoor_bus_idx, "AmbienceOutdoor")
		AudioServer.set_bus_send(outdoor_bus_idx, "Master")
	# Ensure a single LowPassFilter effect on AmbienceOutdoor
	lowpass_fx = null
	for i in range(AudioServer.get_bus_effect_count(outdoor_bus_idx)):
		var fx = AudioServer.get_bus_effect(outdoor_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			lowpass_fx = fx
			break
	if lowpass_fx == null:
		lowpass_fx = AudioEffectLowPassFilter.new()
		lowpass_fx.cutoff_hz = 18000.0
		lowpass_fx.resonance = 0.45
		AudioServer.add_bus_effect(outdoor_bus_idx, lowpass_fx)

	indoor_bus_idx = AudioServer.get_bus_index("AmbienceIndoor")
	if indoor_bus_idx == -1:
		AudioServer.add_bus()
		indoor_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(indoor_bus_idx, "AmbienceIndoor")
		AudioServer.set_bus_send(indoor_bus_idx, "Master")

func _load_wav_loop(res_path: String) -> AudioStreamWAV:
	# Try ResourceLoader first; fall back to direct PCM16 WAV parser for detached PCK safety
	if ResourceLoader.exists(res_path):
		var res = ResourceLoader.load(res_path)
		if res is AudioStreamWAV:
			var dup: AudioStreamWAV = res.duplicate()
			dup.loop_mode = AudioStreamWAV.LOOP_FORWARD
			dup.loop_begin = 0
			# The import uses QOA. Loop markers count decoded PCM frames.
			dup.loop_end = roundi(dup.get_length() * dup.mix_rate)
			return dup
	var bytes = FileAccess.get_file_as_bytes(res_path)
	if bytes.size() < 44:
		return null
	var sr = bytes.decode_u32(24)
	var ch = bytes.decode_u16(22)
	# Locate "data" subchunk
	var offset = 12
	var data_offset = 44
	var data_size = bytes.size() - 44
	while offset + 8 <= bytes.size():
		var tag = bytes.slice(offset, offset + 4).get_string_from_ascii()
		var sz = bytes.decode_u32(offset + 4)
		if tag == "data":
			data_offset = offset + 8
			data_size = min(sz, bytes.size() - data_offset)
			break
		offset += 8 + sz
	var wav = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = (ch == 2)
	wav.data = bytes.slice(data_offset, data_offset + data_size)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(data_size / max(1, 2 * ch))
	return wav

func _build_players() -> void:
	var s_ocean = _load_wav_loop("res://assets/audio/ocean_surf.wav")
	var s_wind = _load_wav_loop("res://assets/audio/coastal_wind.wav")
	var s_rain_ext = _load_wav_loop("res://assets/audio/rain_exterior.wav")
	var s_rain_glass = _load_wav_loop("res://assets/audio/rain_on_glass.wav")
	var s_hearth = _load_wav_loop("res://assets/audio/hearth_crackle.wav")

	loaded_streams = {
		"ocean_surf": s_ocean != null,
		"coastal_wind": s_wind != null,
		"rain_exterior": s_rain_ext != null,
		"rain_on_glass": s_rain_glass != null,
		"hearth_crackle": s_hearth != null,
	}

	ocean_player = AudioStreamPlayer3D.new()
	ocean_player.name = "OceanSurf3D"
	ocean_player.bus = "AmbienceOutdoor"
	ocean_player.stream = s_ocean
	ocean_player.position = Vector3(11.0, 1.2, -2.5)
	ocean_player.unit_size = 16.0
	ocean_player.max_distance = 65.0
	ocean_player.volume_db = -8.0
	add_child(ocean_player)
	if s_ocean:
		ocean_player.play()

	wind_player = AudioStreamPlayer.new()
	wind_player.name = "CoastalWind"
	wind_player.bus = "AmbienceOutdoor"
	wind_player.stream = s_wind
	wind_player.volume_db = -18.0
	add_child(wind_player)
	if s_wind:
		wind_player.play()

	rain_ext_player = AudioStreamPlayer.new()
	rain_ext_player.name = "RainExterior"
	rain_ext_player.bus = "AmbienceOutdoor"
	rain_ext_player.stream = s_rain_ext
	rain_ext_player.volume_db = -80.0
	add_child(rain_ext_player)
	if s_rain_ext:
		rain_ext_player.play()

	rain_glass_player = AudioStreamPlayer3D.new()
	rain_glass_player.name = "RainOnGlass3D"
	rain_glass_player.bus = "AmbienceIndoor"
	rain_glass_player.stream = s_rain_glass
	rain_glass_player.position = Vector3(-0.35, 4.10, -2.52)
	rain_glass_player.unit_size = 7.5
	rain_glass_player.max_distance = 22.0
	rain_glass_player.volume_db = -80.0
	add_child(rain_glass_player)
	if s_rain_glass:
		rain_glass_player.play()

	hearth_player = AudioStreamPlayer3D.new()
	hearth_player.name = "HearthCrackle3D"
	hearth_player.bus = "AmbienceIndoor"
	hearth_player.stream = s_hearth
	hearth_player.position = Vector3(-8.73, 3.15, -5.82)
	hearth_player.unit_size = 4.2
	hearth_player.max_distance = 16.0
	hearth_player.volume_db = -80.0
	add_child(hearth_player)
	if s_hearth:
		hearth_player.play()

func set_paused(paused: bool) -> void:
	for stream_player in [ocean_player, wind_player, rain_ext_player, rain_glass_player, hearth_player, reef_ambience, scuba_player]:
		if stream_player != null:
			stream_player.stream_paused = paused

func stop_for_exit() -> void:
	_stopping = true
	for stream_player in [ocean_player, wind_player, rain_ext_player, rain_glass_player, hearth_player, reef_ambience, scuba_player]:
		if is_instance_valid(stream_player):
			stream_player.stop()
			stream_player.stream = null
	# The audio thread finishes the fade on a mix before the main thread
	# can reclaim a stopped playback. Keep both alive for a bounded drain.
	if not DisplayServer.get_name() == "headless":
		await get_tree().create_timer(clampf(AudioServer.get_output_latency() * 2.0 + 0.05, 0.10, 0.32)).timeout

func _ensure_scuba_ready() -> void:
	if scuba_player == null:
		scuba_player = AudioStreamPlayer.new()
		scuba_player.name = "ScubaRegulatorBreath"
		scuba_player.bus = "Master"
		scuba_player.volume_db = -80.0
		add_child(scuba_player)
	if _scuba_clips.is_empty():
		for p in SCUBA_CLIP_PATHS:
			if ResourceLoader.exists(p):
				var s = ResourceLoader.load(p)
				if s is AudioStream:
					_scuba_clips.append(s)
		loaded_streams["scuba_breaths"] = _scuba_clips.size()

func _next_scuba_clip() -> AudioStream:
	if _scuba_clips.is_empty():
		return null
	if _scuba_order.is_empty():
		for i in _scuba_clips.size():
			_scuba_order.append(i)
		_scuba_order.shuffle()
	var idx: int = _scuba_order.pop_back()
	return _scuba_clips[idx]

func set_scuba_mode(enabled: bool) -> void:
	scuba_gear_mode = enabled
	if scuba_gear_mode:
		_ensure_scuba_ready()
		_scuba_next_at = _scuba_sim_time + 0.45
	else:
		_scuba_was_submerged = false

func toggle_scuba_mode() -> bool:
	set_scuba_mode(not scuba_gear_mode)
	return scuba_gear_mode

func update_environment(delta: float, weather: String, is_indoors: bool, front_door_open: bool, sea_window_open: bool, hearth_on: bool, active_cottage: bool, water_mix: float = 0.0, swim_effort: float = 0.0) -> void:
	if _stopping:
		return
	# Indoor vs outdoor acoustic occlusion + door/window openness
	var openness = 1.0
	if is_indoors:
		openness = 0.0
		if front_door_open:
			openness += 0.34
		if sea_window_open:
			openness += 0.42
		openness = clamp(openness, 0.0, 0.85)

	var reef_gain := smoothstep(0.03, 0.92, water_mix) * db_to_linear(-16.0)
	const REEF_SILENCE := 0.0001
	if reef_gain > REEF_SILENCE and reef_ambience == null:
		var stream := _load_wav_loop("res://assets/audio/reef_water_recording.wav")
		if stream != null:
			reef_ambience = AudioStreamPlayer.new()
			reef_ambience.name = "ReefCanyonWater"
			reef_ambience.volume_db = -80.0
			reef_ambience.stream = stream
			add_child(reef_ambience)
	if reef_ambience != null:
		if reef_gain > REEF_SILENCE and not reef_ambience.playing:
			reef_ambience.play()
		if reef_ambience.playing:
			var amplitude := lerpf(db_to_linear(reef_ambience.volume_db), reef_gain, 1.0 - exp(-delta * 4.1))
			reef_ambience.volume_db = linear_to_db(maxf(amplitude, REEF_SILENCE))
			if reef_gain <= REEF_SILENCE and amplitude <= REEF_SILENCE:
				reef_ambience.stop()

	# Optional scuba regulator cadence (bluetime@72c124f dive-sound.ts: 6.0-8.0s swim-effort cadence,
	# strictly OFF by default, active only when submerged water_mix > 0.55, smooth fade-out on surfacing).
	_scuba_sim_time += minf(delta, 0.1)
	var scuba_submerged := scuba_gear_mode and water_mix > 0.55
	var target_scuba_gain := db_to_linear(-14.5) if scuba_submerged else 0.0
	if scuba_submerged:
		_ensure_scuba_ready()
		if not _scuba_was_submerged:
			_scuba_was_submerged = true
			_scuba_next_at = _scuba_sim_time + 0.55
		if scuba_player != null and not _scuba_clips.is_empty() and _scuba_sim_time >= _scuba_next_at and not scuba_player.playing:
			var clip := _next_scuba_clip()
			if clip != null:
				scuba_player.stream = clip
				scuba_player.pitch_scale = randf_range(0.97, 1.03)
				scuba_player.play()
				scuba_breaths_played += 1
				var clip_len := clip.get_length() if clip.has_method("get_length") else 3.9
				scuba_breath_started.emit(scuba_breaths_played, clip_len, -1.0 if (scuba_breaths_played % 2 == 0) else 1.0)
				var period := 8.0 - 2.0 * clampf(swim_effort, 0.0, 1.0)
				_scuba_next_at = _scuba_sim_time + period + randf_range(-0.35, 0.45)
	else:
		_scuba_was_submerged = false

	if scuba_player != null:
		var fade_rate := 5.5 if scuba_submerged else 8.5
		_scuba_gain = lerpf(_scuba_gain, target_scuba_gain, 1.0 - exp(-delta * fade_rate))
		scuba_player.volume_db = linear_to_db(maxf(_scuba_gain, REEF_SILENCE))
		if not scuba_submerged and _scuba_gain <= 0.0005 and scuba_player.playing:
			scuba_player.stop()

	var target_cutoff = lerpf(lerpf(640.0, 18000.0, openness * openness), 460.0, water_mix)
	var target_out_db = lerpf(lerpf(-11.5, 0.0, openness), -23.0, water_mix)
	if sea_art_a03_enabled:
		# SEA-ART-A03 (G24-COAST-LIFE-AV): Deeper cozy indoor acoustic shelter & richer storm contrast
		# Closed cottage: warm deep surf rumble (~480 Hz / -14.5 dB); front door open: ~1550 Hz / -9.2 dB
		var indoor_closed_hz := 480.0 if weather == "night" else 540.0
		var indoor_closed_db := -14.5 if weather == "night" else -13.0
		var a03_open_curve: float = pow(float(openness), 2.25)
		var out_gain_t: float = 1.0 if not is_indoors else float(openness) * 0.85
		target_cutoff = lerpf(lerpf(indoor_closed_hz, 18000.0, a03_open_curve), 460.0, water_mix)
		target_out_db = lerpf(lerpf(indoor_closed_db, 0.0, out_gain_t), -23.0, water_mix)
	var k = clamp(delta * 5.0, 0.0, 1.0)
	current_cutoff_hz = lerpf(current_cutoff_hz, target_cutoff, k)
	current_outdoor_db = lerpf(current_outdoor_db, target_out_db, k)

	if lowpass_fx != null:
		lowpass_fx.cutoff_hz = current_cutoff_hz
	if outdoor_bus_idx >= 0:
		AudioServer.set_bus_volume_db(outdoor_bus_idx, current_outdoor_db)

	# Weather-driven layer gains
	var ocean_db = -7.5
	var wind_db = -21.0
	var rain_ext_db = -80.0
	var rain_glass_db = -80.0
	if weather == "overcast":
		ocean_db = -6.0
		wind_db = -14.5
		rain_ext_db = -16.0
		rain_glass_db = -18.0 if is_indoors else -26.0
	elif weather == "night":
		ocean_db = -4.2
		wind_db = -10.5
		rain_ext_db = -9.0
		rain_glass_db = -11.0 if is_indoors else -22.0

	var hearth_db = -80.0
	if active_cottage and hearth_on:
		hearth_db = -8.5 if is_indoors else -22.0

	if sea_art_a03_enabled:
		_a03_swell_t += minf(delta, 0.05)
		# Duck distant open-sea OceanSurf3D smoothly when near the private cove so it acts as a
		# warm low-frequency sea-bed beneath CoastNearshoreSwell3D instead of muddy double-layering!
		var swell_breath := sin(_a03_swell_t * 0.34) * 1.15 + sin(_a03_swell_t * 0.19 + 1.1) * 0.65
		if weather == "day":
			ocean_db = lerpf(-9.2, -14.2, _a03_cove_duck) + swell_breath * 0.6
			wind_db = -23.5 + sin(_a03_swell_t * 0.23) * 1.2
		elif weather == "overcast":
			ocean_db = lerpf(-7.2, -11.8, _a03_cove_duck) + swell_breath * 0.8
			wind_db = -14.8 + sin(_a03_swell_t * 0.29) * 1.5
			rain_ext_db = -15.5
			rain_glass_db = -14.5 if is_indoors else -26.0
		elif weather == "night":
			# Powerful roaring storm surf & coastal wind outdoors; warm muffled storm + intimate rain-on-glass & hearth indoors
			ocean_db = lerpf(-4.6, -7.8, _a03_cove_duck) + swell_breath * 1.1
			wind_db = -9.2 + sin(_a03_swell_t * 0.37) * 1.8
			rain_ext_db = -8.4
			rain_glass_db = -8.2 if is_indoors else -23.5
		if active_cottage and hearth_on:
			hearth_db = (-6.6 if weather == "night" else -7.8) if is_indoors else -24.0
		if ocean_player != null:
			ocean_player.pitch_scale = 0.97 + 0.025 * sin(_a03_swell_t * 0.17)

	ocean_player.volume_db = lerpf(ocean_player.volume_db, ocean_db, k)
	wind_player.volume_db = lerpf(wind_player.volume_db, wind_db, k)
	rain_ext_player.volume_db = lerpf(rain_ext_player.volume_db, rain_ext_db, k)
	rain_glass_player.volume_db = lerpf(rain_glass_player.volume_db, rain_glass_db, k)
	hearth_player.volume_db = lerpf(hearth_player.volume_db, hearth_db, clamp(delta * 8.0, 0.0, 1.0))

	last_state = {
		"muted": muted,
		"masterVolume": snapped(master_volume, 0.01),
		"isIndoors": is_indoors,
		"frontDoorOpen": front_door_open,
		"seaWindowOpen": sea_window_open,
		"hearthOn": hearth_on,
		"outdoorLowpassHz": snapped(current_cutoff_hz, 1.0),
		"outdoorBusDb": snapped(current_outdoor_db, 0.1),
		"hearthDb": snapped(hearth_player.volume_db, 0.1),
		"rainGlassDb": snapped(rain_glass_player.volume_db, 0.1),
		"scubaGearMode": scuba_gear_mode,
		"scubaPlaying": scuba_player != null and scuba_player.playing,
		"scubaBreathsPlayed": scuba_breaths_played,
		"loadedStreams": loaded_streams,
	}

func toggle_mute() -> bool:
	muted = not muted
	_apply_master_bus()
	return muted

func set_master_volume(vol: float) -> void:
	master_volume = clamp(vol, 0.0, 1.0)
	_apply_master_bus()

func _apply_master_bus() -> void:
	var master_idx = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(max(master_volume, 0.0001)))

func get_state_dict() -> Dictionary:
	return {
		"muted": muted,
		"masterVolume": snapped(master_volume, 0.02),
		"scubaGearMode": scuba_gear_mode,
	}

func apply_state_dict(d: Dictionary) -> void:
	muted = bool(d.get("muted", false))
	master_volume = clamp(float(d.get("masterVolume", 0.85)), 0.0, 1.0)
	set_scuba_mode(bool(d.get("scubaGearMode", false)))
	_apply_master_bus()
