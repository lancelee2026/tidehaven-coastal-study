extends "story_b_runner.gd"
## This slice substitutes the approved 720p output profile only. All other runtime checks remain active.

func _runtime_errors(m: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(m)
	var slot_and_render_ok: bool = int(m.vsync) == DisplayServer.VSYNC_ENABLED 		and int(m.scalingMode) == Viewport.SCALING_3D_MODE_FSR2 and absf(float(m.scale) - .77) <= .01 		and int(m.cap) == 60 and m.quality == "medium" and m.sessionIsIsolated
	if m.window == [1280, 720] and m.outputResolution == [1280, 720] and slot_and_render_ok:
		errors = errors.filter(func(error): return error != "DISPLAY_OR_SLOT_MISMATCH" and not error.begins_with("INVALID_RESOLUTION:"))
	else:
		errors.append("G33B_720_EXPECTED_PROFILE_MISMATCH")
	return errors

func _pick_with_keyboard(label: String) -> bool:
	var controls: Array = app.life_ui.dialogue_choices.get_children()
	for i in controls.size() + 1:
		var focused := root.gui_get_focus_owner() as Button
		if focused != null and focused.text == label:
			await _tap(KEY_ENTER)
			await _pause(.25)
			return true
		await _tap(KEY_DOWN)
	return false

func _extra_check() -> void:
	var id := "craft_keeper"
	_data["fixtureRelocations"] = travel_fixtures
	_data["dialogueEvents"] = conversation
	checks.firstE = await _open_story(id)
	if not checks.firstE:
		return
	var entry: Dictionary = graph[app.residents.active_node]
	var initial: Dictionary = entry.choices[0]
	checks.keyboardEntry = await _pick_with_keyboard(initial.label) and app.residents.active_node == initial.next
	var second: Dictionary = graph[initial.next].choices[1]
	checks.keyboardSecondBranch = await _pick_with_keyboard(second.label) and app.residents.active_node == second.next
	var advance: Dictionary = graph[second.next].choices[0]
	checks.keyboardEnd = await _pick_with_keyboard(advance.label) and app.residents.active_node == advance.next
	var end: Dictionary = graph[advance.next]
	checks.exactVariant = _dialogue().text == end.textByTag[second.setTag]
	checks.keyboardDone = await _pick_with_keyboard(end.choices[0].label)
	checks.reopened = await _open_story(id)
	checks.keyboardEcho = await _pick_with_keyboard(entry.choices[3].label) and app.residents.active_node == entry.choices[3].next
	var echo: Dictionary = graph[entry.choices[3].next]
	checks.unmetNeighborHidden = echo.choices[1].label not in _dialogue().labels
	_data["echoUnmet"] = _dialogue()
	checks.escape = await _end_with_escape()
	checks.oldNeighborE = await _open_story("cafe_keeper")
	await _end_with_escape()
	checks.returnE = await _open_story(id)
	checks.keyboardEchoAgain = await _pick_with_keyboard(entry.choices[3].label)
	checks.metNeighborShown = echo.choices[1].label in _dialogue().labels
	_data["echoMet"] = _dialogue()
	checks.ui720Image = await _photo("g33b_720_craft_echo")
	checks.neighborExact = await _pick_with_keyboard(echo.choices[1].label) and _dialogue().text == graph[echo.choices[1].next].text
	checks.exitReleasesDialogue = await _end_with_escape()
