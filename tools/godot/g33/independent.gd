extends "story_runner.gd"
## State-checked pointer events, with no keyboard fallback.

func _before_check() -> void:
	overlay = _fixture_json(StoryData)
	if app.life_ui.is_dialogue_open() and is_instance_valid(app.life_ui.dialogue_choices):
		var intro := _dialogue()
		if intro.title == overlay.story.introduction.title:
			checks.introductionText = intro.text == overlay.story.introduction.text
			checks.introductionRead = await _click_story(overlay.story.introduction.read) and app.residents.story.intro == "read"
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()


func _pointer(button: Button) -> void:
	var point := button.get_global_rect().get_center()
	var before := _ui_state()
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	Input.parse_input_event(move)
	await process_frame
	var hit := root.gui_get_hovered_control()
	var hover := str(hit.name) if hit != null else ""
	var same := hit == button
	var bounds := button.get_global_rect()
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.position = point
		event.global_position = point
		Input.parse_input_event(event)
		await process_frame
	await _pause(.23)
	conversation.append({"type":"POINTER_ONLY","before":before,"after":_ui_state(),
		"pressRelease":[true,false],"pointer":[point.x,point.y],"hover":hover,"hoverMatches":same,
		"buttonInsideViewport":root.get_visible_rect().encloses(bounds),"ticksMs":Time.get_ticks_msec()})


func _ui_state() -> Dictionary:
	var focus := root.gui_get_focus_owner()
	return {"dialogue":_dialogue(),"tags":app.residents.relationships.duplicate(true),
		"shop":app.life_ui.shop_panel.visible,"focused":root.has_focus(),
		"focusControl":str(focus.name) if focus != null else "",
		"mouseMode":Input.mouse_mode,"frame":Engine.get_process_frames(),
		"wallet":app.inventory.get_total_shell_value(),"cups":app.inventory.get_count("decor_stoneware_cup")}


func _change_state(button: Button) -> bool:
	var before := _ui_state()
	await _pointer(button)
	var after := _ui_state()
	return before.dialogue != after.dialogue or before.shop != after.shop or before.tags != after.tags \
		or before.wallet != after.wallet or before.cups != after.cups


func _click_story(label: String) -> bool:
	await process_frame
	for child in app.life_ui.dialogue_choices.get_children():
		var button := child as Button
		if button != null and button.is_visible_in_tree() and not button.disabled and button.text == label:
			return await _change_state(button)
	conversation.append({"missingChoice":label,"state":_ui_state()})
	return false


func _pick_node(node: String) -> bool:
	for line in overlay.nodes:
		if line.id == app.residents.active_node:
			for choice in line.choices:
				if choice.get("next") == node:
					return await _say(choice.label, node)
	return false


func _play_slice() -> void:
	_set_marker("independent_g33_pointer")
	await _tap(KEY_F9)
	await _pause(.6)
	checks.authenticWallet = app.inventory.get_total_shell_value() == 3
	checks.zhouGreeting = await _open_story("grocery_keeper")
	if not checks.zhouGreeting:
		return
	await _end_with_escape()
	checks.greetingHasNoStoryTags = app.residents.relationships.get("grocery_keeper", []) == ["met"]
	checks.zhouReopen = await _open_story("grocery_keeper")
	checks.pointerOpensExchange = await _click_story("看看兑换清单") and app.life_ui.shop_panel.visible
	if not checks.pointerOpensExchange:
		return
	var wallet: int = app.inventory.get_total_shell_value()
	var before: int = app.inventory.get_count("g31_lemon_tea")
	for child in app.life_ui.shop_offers_box.find_children("*", "Button", true, false):
		var button := child as Button
		if button.get_meta("offer_id", "") != "offer_g31_lemon_tea":
			continue
		var scroll := app.life_ui.shop_offers_box.get_parent() as ScrollContainer
		scroll.ensure_control_visible(button)
		await process_frame
		checks.realTrade = await _change_state(button) and app.inventory.get_total_shell_value() == wallet - 1 \
			and app.inventory.get_count("g31_lemon_tea") == before + 1
		break
	if not checks.has("realTrade"):
		checks.realTrade = false
	await _tap(KEY_ESCAPE)
	checks.shopEsc = not app.life_ui.shop_panel.visible and not pilot.ui_input_blocked
	var before_capture := Input.mouse_mode
	if not pilot.mouse_captured:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.position = root.get_visible_rect().get_center()
		press.global_position = press.position
		Input.parse_input_event(press)
		await process_frame
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.position = press.position
		release.global_position = press.position
		Input.parse_input_event(release)
		await process_frame
	checks.worldClickRecaptures = pilot.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	_data["shopEscInputModes"] = {"afterEsc":before_capture, "afterWorldClick":Input.mouse_mode}
	checks.nativeEAfterShopEsc = await _open_story("grocery_keeper")
	if not checks.nativeEAfterShopEsc:
		return
	checks.storyPointerAfterShop = await _say("在镇上做生意有什么不方便的？", "g33_zhou_delivery")
	if not checks.storyPointerAfterShop:
		return
	checks.otherSide = await _pick_node("g33_zhou_box_reply")
	checks.pendingEscape = await _end_with_escape() and app.residents.relationships.get("grocery_keeper", []) == ["met","g33_zhou_box"]
	await _tap(KEY_F5)
	await _pause(.3)
	var saved := _fixture_json(app.session_path)
	checks.nativePendingF5 = saved.get("townStory") == "g33" and saved.get("residentLife", {}).get("relationships", {}).get("grocery_keeper", []) == ["met","g33_zhou_box"]
	_data["pendingF5"] = {"sha256":FileAccess.get_sha256(app.session_path),"toast":app.life_ui.toast_label.text}
	_write_report()
	await _finish_zhou()
	await _resident_samples()


func _finish_zhou() -> void:
	checks.pendingE = await _open_story("grocery_keeper")
	if not checks.pendingE:
		return
	for label in _dialogue().labels:
		if str(label).begins_with("接着"):
			checks.correctResume = await _say(label, "g33_zhou_box_reply")
			break
	checks.pointerFinishPage = await _pick_node("g33_zhou_delivery_end")
	if not checks.pointerFinishPage:
		return
	checks.explicitDone = await _say("哈哈，原来是这样。回头见。", "") \
		and app.residents.relationships.get("grocery_keeper", []).has("g33_zhou_done")
	checks.echoE = await _open_story("grocery_keeper")
	checks.echoPointer = await _say("聊聊上次说的那箱杯子", "g33_zhou_delivery_echo")
	checks.boxEchoText = _dialogue().text == "那箱杯子以后，送到我这里的货，我都会先看一眼店名。自己那份弄丢了也麻烦。"
	await _photo("qa-zhou-echo")
	await _end_with_escape()


func _resident_samples() -> void:
	checks.lanE = await _open_story("cafe_keeper")
	if checks.lanE:
		checks.lanFirst = await _say("这间咖啡馆开了多久？", "g33_lan_opening")
		checks.lanOpposite = await _pick_node("g33_lan_shop_reply")
		await _photo("qa-lan-shop")
		await _end_with_escape()
	if await _open_story("grocery_keeper"):
		if await _say("聊聊上次说的那箱杯子", "g33_zhou_delivery_echo"):
			checks.crossEcho = await _pick_node("g33_zhou_lan_echo")
		await _end_with_escape()
	checks.chenE = await _open_story("bay_fisher")
	if checks.chenE:
		checks.chenFirst = await _say("你在潮讯站都记些什么？", "g33_chen_log")
		checks.chenOpposite = await _pick_node("g33_chen_cause_reply")
		if await _pick_node("g33_chen_log_end"):
			var choices: Array = _dialogue().labels
			for line in overlay.nodes:
				if line.id == "g33_chen_log_end":
					for choice in line.choices:
						if choice.get("setTag") == "g33_chen_done" and choice.label in choices:
							checks.chenDone = await _say(choice.label, "")
			if await _open_story("bay_fisher") and await _say("再聊聊你的海况记录", "g33_chen_log_echo"):
				var reef_before: int = app.inventory.get_count("reef_scallop")
				_data["authenticReefEvidence"] = {"scallop":reef_before, "choices":_dialogue().labels.duplicate()}
				checks.noUnsupportedReefClaim = reef_before > 0 and not _dialogue().labels.has("我之前采到过浅礁的东西。") \
					and app.inventory.get_count("reef_scallop") == reef_before
		await _end_with_escape()
	_data["endState"] = _ui_state()


func _replay_slice() -> void:
	var slot: String = app.session_path
	var staged := _fixture_json(slot)
	var before := _fingerprints(slot)
	checks.exactPriorF5 = before[0] == _arg("--qa-input-sha", "") and staged.get("townStory") == "g33"
	await _tap(KEY_F9)
	await _pause(.65)
	var live: Dictionary = app.inventory.serialize()
	checks.fileKept = before == _fingerprints(slot)
	checks.pendingTagsRead = app.residents.relationships == staged.residentLife.relationships
	var stocks: Dictionary = staged.inventory.stacks
	var counts_match: bool = live.stacks.size() == stocks.size() and stocks.keys().all(
		func(id): return int(stocks[id]) == int(live.stacks.get(id, -1)))
	var saved_facts: Dictionary = staged.residentLife.story.facts
	var actual_facts: Dictionary = app.residents.story.facts
	var missing := saved_facts.keys().filter(func(k): return saved_facts[k] != actual_facts.get(k))
	var added := actual_facts.keys().filter(func(k): return not saved_facts.has(k))
	checks.priorInventoryAndQuest = counts_match and live.storedInstanceMeta == staged.inventory.storedInstanceMeta \
		and app.residents.progress == staged.residentLife.quests
	checks.priorFactsRemain = missing.is_empty()
	_data["f9FieldAudit"] = {"savedInventory":stocks,"liveInventory":live.stacks,"missingFacts":missing,
		"addedFacts":added,"rawStacksEqual":live.stacks == stocks,"metadataEqual":live.storedInstanceMeta == staged.inventory.storedInstanceMeta,
		"questsEqual":app.residents.progress == staged.residentLife.quests}

	_data["newProcessF9"] = {"sha256":before[0],"toast":app.life_ui.toast_label.text}
	await _finish_zhou()
	await _resident_samples()
	await _keyboard_sample()
	await _prior_candidate_and_endings(staged)
	var invalid := staged.duplicate(true)
	invalid.residentLife.relationships.grocery_keeper.append("g33_zhou_coffee")
	checks.mutuallyExclusiveTags = app.validate_save_payload(invalid).get("reason") == "INVALID_TOWN_STORY_STATE"
	invalid = staged.duplicate(true)
	invalid.residentLife.relationships.grocery_keeper = ["met", "g33_zhou_done"]
	checks.finishNeedsChoice = app.validate_save_payload(invalid).get("reason") == "INVALID_TOWN_STORY_STATE"


func _keyboard_sample() -> void:
	if not await _open_story("grocery_keeper"):
		checks.keyboardSample = false
		return
	var before := _ui_state()
	# Focus on the offered exchange button through ordinary keyboard navigation.
	for i in app.life_ui.dialogue_choices.get_child_count():
		var focus := root.gui_get_focus_owner() as Button
		if focus != null and focus.text == "看看兑换清单":
			await _tap(KEY_ENTER)
			break
		await _tap(KEY_DOWN)
	checks.keyboardSample = app.life_ui.shop_panel.visible and not app.life_ui.is_dialogue_open()
	conversation.append({"type":"KEYBOARD_ONLY","before":before,"after":_ui_state()})
	await _tap(KEY_ESCAPE)
