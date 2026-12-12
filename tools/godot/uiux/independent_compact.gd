extends "independent_readability.gd"
## Compact cold boot. Keep the story, menu and input path isolated.

func _extra_check() -> void:
	checks.compactBoot = root.size == Vector2i(1280, 720) and root.get_visible_rect().size == Vector2(1280, 720)
	await _residents_readability()
	await _stage_inventory()
	await _surfaces(true)
	await _live_dialogue_resize()

func _live_dialogue_resize() -> void:
	if not await _open_story("grocery_keeper"):
		checks.liveDialogueOpened = false
		return
	var panel: Control = app.life_ui.dialogue_panel
	var text_label: Label = app.life_ui.dialogue_text
	var last_label: String = _dialogue().labels.back()
	var sizes: Array = []
	for height in [720, 1080, 720]:
		var resolution := Vector2i(1920, 1080) if height == 1080 else Vector2i(1280, 720)
		DisplayServer.window_set_size(resolution)
		await _pause(1.0)
		var last := _button_named(panel, last_label)
		sizes.append({"viewport": _vec2(root.get_visible_rect().size),
			"font": text_label.get_theme_font_size("font_size"),
			"fontAction": last.get_theme_font_size("font_size") if last != null else 0,
			"panelWidth": panel.size.x, "sameBody": text_label == app.life_ui.dialogue_text,
			"lastChoiceInPanel": last != null and panel.get_global_rect().encloses(last.get_global_rect())})
	notes["liveDialogueResize"] = sizes
	checks.liveDialogueResize = sizes[0] == sizes[2] and sizes[1].font == 25 and sizes[0].font == 20 and sizes[0].lastChoiceInPanel and sizes[1].lastChoiceInPanel
	checks.compactLastChoicePointer = await _click_story(last_label)
	if app.life_ui.is_dialogue_open():
		await _end_with_escape()
