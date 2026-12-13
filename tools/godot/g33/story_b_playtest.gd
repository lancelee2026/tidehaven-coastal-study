extends "story_b_runner.gd"
## Bounded, strictly supervised manual playtest for both G33-B and its G33-A fallback.

func _before_check() -> void:
	pass

func _extra_check() -> void:
	_set_marker("manual_playtest")
	var until := Time.get_ticks_msec() + 175000
	while Time.get_ticks_msec() < until and _stop.is_empty() and not Input.is_physical_key_pressed(KEY_F10):
		await _pause(.15)
