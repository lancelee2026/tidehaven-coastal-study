class_name OceanWaveCascadeParameters extends Resource
## Adapted from GodotOceanWaves (Copyright (c) 2024 Ethan Truong, MIT License).
## Pinned commit: a171446f8174348895aaafc426576c26261058b9.

signal scale_changed

var tile_length := Vector2(64.0, 64.0):
	set(value):
		tile_length = value
		should_generate_spectrum = true
		scale_changed.emit()

var displacement_scale := 0.35:
	set(value):
		displacement_scale = value
		scale_changed.emit()

var normal_scale := 0.85:
	set(value):
		normal_scale = value
		scale_changed.emit()

var wind_speed := 12.0:
	set(value):
		wind_speed = maxf(0.0001, value)
		should_generate_spectrum = true

var wind_direction := 195.0:
	set(value):
		wind_direction = value
		should_generate_spectrum = true

var fetch_length := 260.0:
	set(value):
		fetch_length = maxf(0.0001, value)
		should_generate_spectrum = true

var swell := 0.72:
	set(value):
		swell = value
		should_generate_spectrum = true

var spread := 0.28:
	set(value):
		spread = value
		should_generate_spectrum = true

var detail := 0.92:
	set(value):
		detail = value
		should_generate_spectrum = true

var whitecap := 0.44:
	set(value):
		whitecap = value

var foam_amount := 3.2:
	set(value):
		foam_amount = value

var spectrum_seed := Vector2i.ZERO
var should_generate_spectrum := true

var time := 0.0
var foam_grow_rate := 0.0
var foam_decay_rate := 0.0
