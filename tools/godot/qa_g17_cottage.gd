extends "qa_g15_cottage.gd"

func _sample(label: String, seconds: float) -> void:
	var counts := {"menu_frames":0}
	var observe := func():
		counts.menu_frames += int(game.life_ui.any_panel_open())
	process_frame.connect(observe)
	await super._sample(label,seconds)
	process_frame.disconnect(observe)
	evidence["panel_frames"] = counts.menu_frames
