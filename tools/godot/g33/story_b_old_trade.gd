extends "story_b_runner.gd"
## One old resident plus one original trade under B. The supplied A fixture already has earned shells.

func _extra_check() -> void:
	await _tap(KEY_F9)
	await _pause(.45)
	_data["conversation"] = conversation
	checks.oldGreeting = await _open_story("grocery_keeper")
	if not checks.oldGreeting:
		return
	checks.oldExchange = await _click_story("看看兑换清单") and app.life_ui.shop_panel.visible
	if not checks.oldExchange:
		return
	var balance: int = app.inventory.get_total_shell_value()
	var quantity: int = app.inventory.get_count("g31_scratch_board")
	checks.validEarnedWallet = balance == 2
	checks.exactPayment = app.inventory.solve_exact_payment(2).get("ok", false)
	for node in app.life_ui.shop_offers_box.find_children("*", "Button", true, false):
		var button := node as Button
		if button.get_meta("offer_id", "") != "offer_g31_scratch_board" or button.disabled:
			continue
		var scroll := app.life_ui.shop_offers_box.get_parent() as ScrollContainer
		scroll.ensure_control_visible(button)
		await process_frame
		var at := button.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = at
		motion.global_position = at
		Input.parse_input_event(motion)
		await process_frame
		for down in [true, false]:
			var event := InputEventMouseButton.new()
			event.position = at
			event.global_position = at
			event.button_index = MOUSE_BUTTON_LEFT
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			event.pressed = down
			Input.parse_input_event(event)
			await process_frame
		await _pause(.28)
		break
	checks.nativeOldTrade = app.inventory.get_total_shell_value() == balance - 2 and app.inventory.get_count("g31_scratch_board") == quantity + 1
	_data["oldTrade"] = {"walletBefore":balance,"walletAfter":app.inventory.get_total_shell_value(),
		"itemBefore":quantity,"itemAfter":app.inventory.get_count("g31_scratch_board")}
	await _tap(KEY_ESCAPE)
	checks.shopClosed = not app.life_ui.shop_panel.visible
