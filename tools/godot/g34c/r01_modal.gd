extends "development.gd"

func _extra_check() -> void:
	_set_marker("r01_modal")
	var ui = app.life_ui
	await _tap(KEY_ESCAPE)
	await _pause(.25)
	var before := _modal_state()
	var feet: Vector3 = pilot.global_position
	var clock: float = app.inventory.simulated_seconds
	await _tap(KEY_J)
	_key(KEY_W,true)
	await _pause(.25)
	_key(KEY_W,false)
	var after := _modal_state()
	checks.pauseKeepsFocus = before == after and before.menu and not after.journal and after.inputBlocked \
		and after.audioPaused and after.divePaused and after.residentsDisabled and app.inventory.simulated_seconds == clock \
		and pilot.global_position.distance_to(feet) < .02
	_data["pause"] = {"before":before,"after":after,"simulationDelta":app.inventory.simulated_seconds-clock,
		"movementM":pilot.global_position.distance_to(feet)}
	checks.pauseImage = await _photo("01-pause-after-j")
	await _tap(KEY_ESCAPE)
	await _capture_mouse()
	await _tap(KEY_J)
	await _pause(.23)
	checks.gameplayJournal = is_instance_valid(ui.journal_panel) and pilot.ui_input_blocked and not pilot.mouse_captured
	if not checks.gameplayJournal:
		return
	var tabs := {}
	for button in ui.journal_panel.find_children("*","Button",true,false):
		tabs[button.text] = button
	checks.originalTabs = tabs.has_all(["渔获记录","海洋图鉴","探索足迹"])
	if not checks.originalTabs:
		return
	await _pointer_click(tabs["海洋图鉴"].get_global_rect().get_center())
	await _pause(.2)
	checks.mousePage = tabs["海洋图鉴"].button_pressed
	var scroll: ScrollContainer = ui.journal_panel.find_children("*","ScrollContainer",true,false).front()
	for index in 24:
		var pointer := scroll.get_global_rect().get_center()
		_pointer_button(MOUSE_BUTTON_WHEEL_DOWN,true,pointer)
		_pointer_button(MOUSE_BUTTON_WHEEL_DOWN,false,pointer)
		await _pause(.025)
	await _pause(.18)
	var end := scroll.get_v_scroll_bar().max_value - scroll.get_v_scroll_bar().page
	checks.scrollEnd = end > 0 and scroll.scroll_vertical >= end - 2
	_data["scroll"] = {"actual":scroll.scroll_vertical,"end":end}
	checks.journalImage = await _photo("02-journal-scrolled")
	await _tap(KEY_RIGHT)
	await _tap(KEY_ENTER)
	await _pause(.2)
	checks.keyboardPage = tabs["探索足迹"].button_pressed
	await _tap(KEY_I)
	await _tap(KEY_TAB)
	await _tap(KEY_E)
	checks.journalKeepsFocus = is_instance_valid(ui.journal_panel) and not ui.inv_panel.visible \
		and not ui.shop_panel.visible and not ui.is_dialogue_open()
	await _tap(KEY_J)
	await _pause(.15)
	checks.jClosesAndCaptures = not ui.any_panel_open() and pilot.mouse_captured
	await _tap(KEY_J)
	await _tap(KEY_ESCAPE)
	await _pause(.15)
	checks.escClosesAndCaptures = not ui.any_panel_open() and pilot.mouse_captured
	pilot.set_mouse_capture(false)
	await _tap(KEY_J)
	await _pause(.2)
	for button in ui.journal_panel.find_children("*","Button",true,false):
		if button.text == "合上 [J / Esc]":
			await _pointer_click(button.get_global_rect().get_center())
			break
	await _pause(.2)
	checks.buttonClosesWithoutCapture = not ui.any_panel_open() and not pilot.mouse_captured
	await _tap(KEY_I)
	await _check_other_modal("inventory")
	await _tap(KEY_I)
	checks.inventoryJournalButton = false
	for button in ui.inv_panel.find_children("*","Button",true,false):
		if button.text == "潜海手记 [J]" and button.is_visible_in_tree():
			await _pointer_click(button.get_global_rect().get_center())
			await _pause(.18)
			checks.inventoryJournalButton = is_instance_valid(ui.journal_panel) and not ui.inv_panel.visible
			break
	await _tap(KEY_ESCAPE)
	await _pause(.15)
	checks.inventoryJournalClose = not ui.any_panel_open() and not pilot.mouse_captured
	# Seed only the existing modal entry for shop/dialogue. The contested keys and closes are native.
	ui.open_shop()
	await _check_other_modal("shop")
	checks.dialogueKeepsFocus = false
	var labels: Array[String] = ["继续"]
	var callbacks: Array[Callable] = [func(): pass]
	ui.present_dialogue("", "", labels, callbacks)
	await _check_other_modal("dialogue")

func _check_other_modal(label: String) -> void:
	await _pause(.12)
	var before := _modal_state()
	await _tap(KEY_J)
	await _pause(.15)
	var after := _modal_state()
	checks[label + "KeepsFocus"] = before == after and bool(after[label]) and not after.journal
	await _tap(KEY_ESCAPE)
	await _pause(.15)
	checks[label + "CanClose"] = not app.life_ui.any_panel_open() and not pilot.mouse_captured
	_data[label] = {"before":before,"after":after,"closed":_modal_state()}

func _modal_state() -> Dictionary:
	var ui = app.life_ui
	return {"menu":ui.is_pause_menu_open(),"inventory":ui.inv_panel.visible,"shop":ui.shop_panel.visible,
		"dialogue":ui.is_dialogue_open(),"journal":is_instance_valid(ui.journal_panel),
		"audioPaused":app.audio_env.ocean_player.stream_paused,"divePaused":app.worlds.dive_experience.paused,
		"residentsDisabled":app.residents.process_mode == Node.PROCESS_MODE_DISABLED,
		"inputBlocked":pilot.ui_input_blocked,"capture":pilot.mouse_captured,"mouseMode":Input.mouse_mode}
