extends "verify_g13_quality.gd"

# Input smoke using a copy of the G17 offshore second-generation save.
func _smoke() -> void:
	await _tap(KEY_F9)
	await _settle(2.0)
	var coast = game.worlds.reef_water.coast
	evidence["shore_meshes"] = coast._shore.size()
	evidence["mounted"] = coast.active.keys()
	evidence["journal"] = game.dive_journal()
	await _tap(KEY_J)
	await _settle(.4)
	evidence["opened"] = is_instance_valid(game.life_ui.journal_panel)
	root.get_texture().get_image().save_jpg(output.path_join("journal.jpg"),.85)
	await _tap(KEY_ESCAPE)
	evidence["closed"] = not game.life_ui.any_panel_open()
