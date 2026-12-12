extends "readability_runner.gd"
## Independent L2 checks on the existing state-checked input path.

func _surfaces(cargo_fixture: bool) -> void:
	await super._surfaces(cargo_fixture)
	await _tap(KEY_ESCAPE)
	await _pause(.25)
	var mute: CheckBox = app.life_ui.settings_mute_chk
	var previous := mute.button_pressed
	var info := {"fontSize": mute.get_theme_font_size("font_size"),
		"roleTagged": mute.has_meta("life_text_role"), "rect": _rect(mute.get_global_rect()),
		"minimum": _vec2(mute.get_combined_minimum_size()), "before": previous}
	if mute.is_visible_in_tree():
		await _pointer(mute)
		info["afterClick"] = mute.button_pressed
		await _pointer(mute)
		info["afterRestore"] = mute.button_pressed
		info["mutedAfterRestore"] = AudioServer.is_bus_mute(0)
	notes[label_prefix + "_mute"] = info
	checks[label_prefix + "_mutePointerRestore"] = (
		info.get("afterClick", previous) != previous
		and info.get("afterRestore", not previous) == previous)
	if app.life_ui.menu_panel.visible:
		await _tap(KEY_ESCAPE)

func _measure(name: String, panel: Control) -> void:
	super._measure(name, panel)
	if name in ["menu_help", "menu_help_scrolled", "journal_nonempty"] and panel.visible:
		var details: Array = []
		for child in panel.find_children("*", "ScrollContainer", true, false):
			var scroll := child as ScrollContainer
			var bar := scroll.get_v_scroll_bar()
			details.append({"value": bar.value, "max": bar.max_value, "page": bar.page})
		notes[label_prefix + "_" + name + "_scroll"] = details

func _brief_walk() -> void:
	label_prefix = "1080_return"
	_record_mapping()
	checks.return1080 = root.size == Vector2i(1920, 1080) and root.get_visible_rect().size == Vector2(1920, 1080)
	if checks.return1080 and await _open_story("grocery_keeper"):
		_measure("choices", app.life_ui.dialogue_panel)
		checks.returnDialogueEsc = await _end_with_escape()
		checks.returnWorldPointer = await _world_capture()
