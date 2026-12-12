extends "../g33/independent.gd"
## Development verification. Uses the same native state-checked pointer route as G33 QA.

var panels: Dictionary = {}
var measurements: Dictionary = {}
var notes: Dictionary = {}
var label_prefix := "1080"

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	var identity: Dictionary = manifest.worldIdentity
	for flag in ["g12SpaceEnabled", "g20Coast", "g22Boating", "g23Town", "g23R01", "g24CoastLife",
			"g25SeaLife", "g26ReefHabitat", "g27Dive", "g28Wreck", "seaArtA01", "seaArtA02", "seaArtA03", "g29Bicycle", "g30Cat"]:
		if manifest.get(flag) != true:
			errors.append("STACK_FLAG_" + flag)
	if identity.get("appCurrentWorld") != "town" or not identity.get("reefWaterNodePresent") or not identity.get("oceanS2bPresent"):
		errors.append("WORLD_IDENTITY")
	if _arg("--ui-layout-only", "") == "720" and manifest.window == [1280, 720] and manifest.vsync == DisplayServer.VSYNC_ENABLED 			and manifest.scalingMode == Viewport.SCALING_3D_MODE_FSR2 and absf(float(manifest.scale) - .77) < .01 			and manifest.cap == 60 and manifest.quality == "medium" and manifest.sessionIsIsolated:
		errors.erase("DISPLAY_OR_SLOT_MISMATCH")
	return errors

func _before_check() -> void:
	overlay = _fixture_json(StoryData)
	label_prefix = "720" if _arg("--ui-layout-only", "") == "720" else "1080"
	_data["uiGeometry"] = panels
	_data["displayMapping"] = measurements
	_data["notes"] = notes
	_data["inputEvents"] = conversation
	_data["playerStaging"] = travel_fixtures
	_set_marker("ui_" + label_prefix + "_introduction")
	await _pause(.35)
	_record_mapping()
	if app.life_ui.is_dialogue_open():
		_measure("intro", app.life_ui.dialogue_panel)
		var text: Dictionary = overlay.story.introduction
		checks[label_prefix + "_introExact"] = _dialogue().text == text.text and _dialogue().labels == [text.read, text.skip]
		await _photo(label_prefix + "-intro")
		checks[label_prefix + "_introPointer"] = await _click_story(text.read) and app.residents.story.intro == "read"
	if app.life_ui.is_dialogue_open():
		await _tap(KEY_ESCAPE)
	await _capture_mouse()

func _extra_check() -> void:
	notes["fixture"] = "Place only the player near mounted residents. Inventory catalog API stages three 1-value units and a long furniture list. Cargo is a display fixture of 32 items. Journal adds one legitimate named record via inventory API."
	if label_prefix == "720":
		checks["720_actualWindowAndViewport"] = root.size == Vector2i(1280, 720) and root.get_visible_rect().size == Vector2(1280, 720)
		await _water_prompt()
		return
	await _residents_readability()
	if app.inventory.get_total_shell_value() == 0:
		app.inventory.add_item("reef_scallop", 3)
	await _shop()
	await _save_and_hud()
	await _stage_inventory()
	await _surfaces(true)
	_write_report()
	if _arg("--ui-layout-only", "") == "1080":
		await _brief_walk()
		return
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await _pause(1.0)
	label_prefix = "720"
	_record_mapping()
	checks["720_actualWindowAndViewport"] = root.size == Vector2i(1280, 720) and root.get_visible_rect().size == Vector2(1280, 720)
	if checks["720_actualWindowAndViewport"]:
		await _residents_readability()
		await _surfaces(true)
		await _shop()
	_write_report()
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	await _pause(1.0)
	await _brief_walk()

func _record_mapping() -> void:
	var visible := root.get_visible_rect().size
	var output := root.get_texture().get_size()
	var stretch := root.get_stretch_transform().get_scale()
	var screen := root.get_screen_transform().get_scale()
	measurements[label_prefix] = {
		"window": _vec2(DisplayServer.window_get_size()), "root": _vec2(root.size),
		"viewport": _vec2(visible), "viewportTexture": _vec2(output),
		"texturePixelsPerUiUnit": _vec2(output / visible),
		"viewportToScreen": _vec2(screen), "stretch": _vec2(stretch),
		"contentScaleMode": root.content_scale_mode, "displayScale": DisplayServer.screen_get_scale(),
		"displayDpiReported": DisplayServer.screen_get_dpi(), "fsr2Mode": root.scaling_3d_mode,
		"fsr2Scale": root.scaling_3d_scale, "maxFps": Engine.max_fps, "vsync": DisplayServer.window_get_vsync_mode()}

func _vec2(point: Vector2) -> Array:
	return [point.x, point.y]

func _rect(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func _measure(name: String, panel: Control) -> void:
	if not is_instance_valid(panel) or not panel.is_visible_in_tree():
		checks[label_prefix + "_" + name + "_shown"] = false
		return
	var rect := root.get_visible_rect()
	var box := panel.get_global_rect()
	var records: Array = []
	var texts_fit := true
	var suffix := label_prefix + "_" + name
	for child in [panel] + panel.find_children("*", "Control", true, false):
		var control := child as Control
		if not control.has_meta("life_text_role") or not control.is_visible_in_tree():
			continue
		var control_rect := control.get_global_rect()
		var ancestor: Node = control.get_parent()
		var clip := rect
		var scrolls: Array = []
		while ancestor != null:
			if ancestor is ScrollContainer:
				var viewport_rect: Rect2 = ancestor.get_global_rect()
				clip = clip.intersection(viewport_rect)
				scrolls.append({"rect": _rect(viewport_rect), "scrollY": ancestor.scroll_vertical,
					"followFocus": ancestor.follow_focus, "max": ancestor.get_v_scroll_bar().max_value})
			ancestor = ancestor.get_parent()
		var label: String = (control as Label).text if control is Label else (control as Button).text
		var font_size := control.get_theme_font_size("font_size")
		var minimum := control.get_combined_minimum_size()
		var fits := minimum.x <= control_rect.size.x + .5 and minimum.y <= control_rect.size.y + .5
		var inside_width := box.position.x <= control_rect.position.x + .5 and box.end.x >= control_rect.end.x - .5
		texts_fit = texts_fit and fits and inside_width and (clip.encloses(control_rect) or not scrolls.is_empty())
		records.append({"text":label, "rect":_rect(control_rect), "fontSize":font_size,
			"role":control.get_meta("life_text_role"), "minimum":_vec2(minimum),
			"focused": control.has_focus(), "visibleInClip":clip.encloses(control_rect),
			"scrollAncestors":scrolls, "fits":fits and inside_width, "kind":control.get_class()})
	panels[suffix] = {"panelRect":_rect(box), "viewportRect":_rect(rect), "controls":records}
	checks[suffix + "_geometry"] = rect.encloses(box) and texts_fit and not records.is_empty()

func _longest() -> Dictionary:
	var selected: Dictionary = {}
	var length := 0
	for row in overlay.nodes:
		var variants: Array = [row.text] + row.get("textByTag", {}).values()
		for value in variants:
			if String(value).length() > length:
				selected = {"id":row.id,"speaker":row.speaker,"text":value,"length":String(value).length()}
				length = selected.length
	return selected

func _residents_readability() -> void:
	_set_marker("ui_" + label_prefix + "_dialogue")
	var longest := _longest()
	notes["longestNewDialogue"] = longest
	var lan := await _open_story("cafe_keeper")
	checks[label_prefix + "_lanE"] = lan
	if lan:
		_measure("lan_greeting", app.life_ui.dialogue_panel)
		if label_prefix == "1080":
			await _photo("1080-lan-after")
		var start: Array = _dialogue().labels
		if start.has("接着聊聊你开店的事"):
			checks[label_prefix + "_pointerResume"] = await _say("接着聊聊你开店的事", longest.id)
		elif start.has("这间咖啡馆开了多久？"):
			if await _say("这间咖啡馆开了多久？", "g33_lan_opening"):
				var tag_changed := await _pick_node(longest.id)
				checks[label_prefix + "_pointerNodeAndTag"] = tag_changed and app.residents.relationships.cafe_keeper.has("g33_lan_shop")
		if app.residents.active_node != longest.id:
			# Same approved text via the normal panel when a prior fixture owns a different branch.
			app.life_ui.present_dialogue("林岚 · 咖啡馆经营者", longest.text, ["下回再聊。"], [app.life_ui.close_all_panels])
			notes[label_prefix + "_longestWasDisplayFixture"] = true
		await _pause(.25)
		checks[label_prefix + "_actualLongest"] = _dialogue().text == longest.text
		_measure("longest", app.life_ui.dialogue_panel)
		if label_prefix == "720":
			await _photo("720-longest")
		checks[label_prefix + "_dialogueEsc"] = await _end_with_escape() and not pilot.ui_input_blocked
	checks[label_prefix + "_worldClick"] = await _world_capture()
	var grocery := await _open_story("grocery_keeper")
	checks[label_prefix + "_zhouE"] = grocery
	if grocery:
		var labels: Array = _dialogue().labels
		checks[label_prefix + "_maxChoicesFour"] = labels.size() == 4
		_measure("most_choices", app.life_ui.dialogue_panel)
		var original := root.gui_get_focus_owner() as Button
		var original_label := original.text if original != null else ""
		await _tap(KEY_DOWN)
		await _pause(.12)
		var next := root.gui_get_focus_owner() as Button
		var next_label := next.text if next != null else ""
		await _tap(KEY_ENTER)
		await _pause(.22)
		checks[label_prefix + "_keyboardFocusAndEnter"] = original_label == "看看兑换清单" and next_label == "你和林岚认识很久了吗？" and app.residents.active_node == "grocery_neighbors"
		conversation.append({"type":"KEYBOARD_ONLY","keys":["Down","Enter"],"focusBefore":original_label,"focusAfterDown":next_label,"after":_dialogue()})
		if app.life_ui.is_dialogue_open():
			await _end_with_escape()

func _world_capture() -> bool:
	if pilot.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		return false
	var original := Input.mouse_mode
	var middle := root.get_visible_rect().get_center()
	for pressed in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = middle
		mouse.global_position = middle
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = pressed
		mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		Input.parse_input_event(mouse)
		await process_frame
	conversation.append({"type":"WORLD_POINTER_ONLY","before":original,"after":Input.mouse_mode})
	return pilot.mouse_captured and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func _stage_inventory() -> void:
	if app.inventory.get_total_shell_value() < 1:
		app.inventory.add_item("reef_scallop", 3)
	for id in app.inventory.items_def:
		var item: Dictionary = app.inventory.get_def(id)
		if bool(item.get("placeable", false)) or item.get("use") in ["read", "drink"]:
			if id != "g31_lemon_tea" and app.inventory.get_count(id) == 0:
				app.inventory.add_item(id, 1)
	await process_frame

func _button_named(panel: Control, label: String) -> Button:
	for child in panel.find_children("*", "Button", true, false):
		if child.text == label and child.is_visible_in_tree():
			return child as Button
	return null

func _wheel(scroll: ScrollContainer, count: int) -> void:
	var pos := scroll.get_global_rect().get_center()
	var start := scroll.scroll_vertical
	for index in count:
		var event := InputEventMouseButton.new()
		event.position = pos
		event.global_position = pos
		event.button_index = MOUSE_BUTTON_WHEEL_DOWN
		event.pressed = true
		event.factor = 1.0
		Input.parse_input_event(event)
		await process_frame
	await _pause(.22)
	conversation.append({"type":"NATIVE_WHEEL","beforeY":start,"afterY":scroll.scroll_vertical,"count":count})

func _shop() -> void:
	_set_marker("ui_" + label_prefix + "_shop")
	if not await _open_story("grocery_keeper"):
		checks[label_prefix + "_shopE"] = false
		return
	checks[label_prefix + "_shopPointer"] = await _click_story("看看兑换清单") and app.life_ui.shop_panel.visible
	if not checks[label_prefix + "_shopPointer"]:
		await _end_with_escape()
		return
	var scroll := app.life_ui.shop_offers_box.get_parent() as ScrollContainer
	await _pause(.30)
	_measure("shop_begin", app.life_ui.shop_panel)
	if label_prefix == "1080":
		var balance: int = app.inventory.get_total_shell_value()
		var teas: int = app.inventory.get_count("g31_lemon_tea")
		var bought := false
		for child in app.life_ui.shop_offers_box.find_children("*", "Button", true, false):
			if child.get_meta("offer_id", "") == "offer_g31_lemon_tea":
				var trade := child as Button
				scroll.ensure_control_visible(trade)
				await _pause(.33)
				var before_events: int = app.inventory.stats.get("tradesCompleted", 0)
				var geometry := trade.get_global_rect()
				await _pointer(trade)
				bought = app.inventory.get_total_shell_value() == balance - 1 and app.inventory.get_count("g31_lemon_tea") == teas + 1
				notes["tradeInput"] = {"button":_rect(geometry), "toast":app.life_ui.toast_label.text,
					"completedBefore":before_events,"completedAfter":app.inventory.stats.get("tradesCompleted", 0)}
				break
		checks.tradePointer = bought
		notes["nativeTrade"] = {"balanceBefore":balance,"balanceAfter":app.inventory.get_total_shell_value(),
			"teasBefore":teas,"teasAfter":app.inventory.get_count("g31_lemon_tea")}
	var scrollbar := scroll.get_v_scroll_bar()
	scroll.scroll_vertical = 0
	await _pause(.22)
	var before_scroll := scroll.scroll_vertical
	await _wheel(scroll, 18)
	checks[label_prefix + "_shopWheel"] = scroll.scroll_vertical > before_scroll and scrollbar.value >= scrollbar.max_value - scrollbar.page - 1.0
	_measure("shop_below_fold", app.life_ui.shop_panel)
	if label_prefix == "1080":
		await _photo("1080-shop-after")
	await _tap(KEY_ESCAPE)
	checks[label_prefix + "_shopEsc"] = not app.life_ui.any_panel_open() and not pilot.ui_input_blocked
	await _world_capture()

func _save_and_hud() -> void:
	_set_marker("ui_1080_save")
	await _tap(KEY_F5)
	await _pause(.33)
	var saved := _fixture_json(app.session_path)
	checks.isolatedF5 = saved.get("townStory") == "g33" and not saved.get("inventory", {}).is_empty()
	_measure("save_toast", app.life_ui.toast_panel)
	await _tap(KEY_F9)
	await _pause(.40)
	checks.isolatedF9 = app.life_ui.toast_label.text.contains("已恢复存档进度")
	_measure("restore_toast", app.life_ui.toast_panel)
	notes["isolatedSave"] = {"sha256":FileAccess.get_sha256(app.session_path),"F9":app.life_ui.toast_label.text}
	await _tap(KEY_F1)
	var hidden: bool = not app.life_ui.visible
	await _tap(KEY_F1)
	checks.hudHideRestore = hidden and app.life_ui.visible
	if await _open_story("cafe_keeper"):
		await _end_with_escape()
		await _world_capture()
	await _pause(.28)
	_measure("day_status", app.life_ui.top_bar_panel)
	if app.life_ui.prompt_panel.visible:
		_measure("day_prompt", app.life_ui.prompt_panel)
	await _tap(KEY_R)
	await _tap(KEY_R)
	await _pause(.70)
	checks.rainNightWeather = app.lighting.current_weather == "night"
	_measure("night_status", app.life_ui.top_bar_panel)
	if app.life_ui.prompt_panel.visible:
		_measure("night_prompt", app.life_ui.prompt_panel)
	await _photo("1080-rain-night")
	await _tap(KEY_R)
	await _pause(.26)

func _surfaces(cargo_fixture: bool) -> void:
	_set_marker("ui_" + label_prefix + "_panels")
	await _tap(KEY_I)
	await _pause(.3)
	_measure("inventory", app.life_ui.inv_panel)
	var list: ScrollContainer = app.life_ui.inv_items_scroll
	var before := list.scroll_vertical
	await _wheel(list, 12)
	checks[label_prefix + "_inventoryWheel"] = list.scroll_vertical > before
	_measure("inventory_below_fold", app.life_ui.inv_panel)
	if label_prefix == "1080":
		await _photo("1080-inventory")
	if cargo_fixture:
		app.life_ui.set_boat_cargo({"reef_scallop":32, "reef_cucumber":0}, 32, 32)
		app.life_ui.refresh_inventory_ui()
		await _pause(.30)
		_measure("cargo", app.life_ui.inv_panel)
		var pick: OptionButton = app.life_ui.cargo_pick
		await _pointer(pick)
		var popup: PopupMenu = pick.get_popup()
		var items: Array = []
		for i in popup.item_count:
			items.append(popup.get_item_text(i))
		panels[label_prefix + "_cargo_options"] = {"count":popup.item_count,"open":popup.visible,
			"fontSize":popup.get_theme_font_size("font_size"),"rect":_rect(Rect2(popup.position, popup.size)),
			"text":items, "capacityText":app.life_ui.cargo_title.text}
		checks[label_prefix + "_cargoPopup"] = popup.visible and not items.is_empty() and app.life_ui.cargo_title.text.contains("32 / 32")
		await _tap(KEY_ESCAPE)
		await _pause(.15)
		if app.life_ui.inv_panel.visible:
			await _tap(KEY_ESCAPE)
	else:
		await _tap(KEY_ESCAPE)
	await _tap(KEY_ESCAPE)
	await _pause(.25)
	var help := _button_named(app.life_ui.menu_panel, "操作指引")
	if help != null:
		var was_open: bool = app.life_ui.help_text.visible
		await _pointer(help)
		checks[label_prefix + "_menuHelpToggle"] = bool(app.life_ui.help_text.visible) != was_open
		if was_open and not app.life_ui.help_text.visible:
			await _pointer(help)
		await _pause(.2)
	checks[label_prefix + "_menuHelpPointer"] = app.life_ui.menu_panel.visible and app.life_ui.help_text.is_visible_in_tree()
	_measure("menu_help", app.life_ui.menu_panel)
	if app.life_ui.menu_panel.visible:
		var menu_scroll := app.life_ui.help_text.get_parent().get_parent() as ScrollContainer
		await _wheel(menu_scroll, 10)
		_measure("menu_help_scrolled", app.life_ui.menu_panel)
		if label_prefix == "720":
			await _photo("720-menu")
		await _tap(KEY_ESCAPE)
	await _tap(KEY_J)
	await _pause(.25)
	var existing: Dictionary = app.dive_journal()
	_measure("journal_initial", app.life_ui.journal_panel)
	await _tap(KEY_J)
	if int(existing.total) == 0:
		app.inventory.record_forage_pickup("reef_canyon_conch_01", "reef_conch", Time.get_unix_time_from_system())
	await _tap(KEY_J)
	await _pause(.25)
	checks[label_prefix + "_journalNonempty"] = int(app.dive_journal().total) > 0
	_measure("journal_nonempty", app.life_ui.journal_panel)
	await _tap(KEY_J)

func _brief_walk() -> void:
	_set_marker("ui_short_walk_setup")
	checks.walkActual1080 = root.size == Vector2i(1920, 1080) and root.get_visible_rect().size == Vector2(1920, 1080)
	if not checks.walkActual1080 or not _stop.is_empty():
		return
	await _fixture_at(-28.0, -205.0, "town plaza for short walk")
	await _capture_mouse()
	await _pause(.45)
	var here: Vector3 = pilot.global_position
	var ring := [here + Vector3(4,0,0), here + Vector3(4,0,3), here + Vector3(0,0,3), here]
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	process_frame.connect(_on_sample_frame_s2a)
	sim_until = Time.get_ticks_msec() + 18500
	_move_during_perf(ring)
	await _window("ui_town_walk", 18.5)
	notes["walk"] = {"distanceM":sim_distance,"waypoints":sim_points}
	checks.walkMoved = sim_distance >= 8.0

func _water_prompt() -> void:
	_set_marker("ui_720_underwater")
	await _capture_mouse()
	# Reuse the surveyed near-coast staging position, then enter with native Ctrl.
	travel_fixtures.append({"label":"near-coast water entry for the native prompt", "position":[24.0,-2.0,4.0]})
	_aim_at(Vector3(24.0, -2.0, 4.0), Vector3(38.0, -2.6, -2.0))
	await _hold(KEY_CTRL, .35)
	await _pause(.75)
	checks.underwaterState = pilot.water_mode == pilot.WaterMode.SUBMERGED
	var prompt: String = app.life_ui.prompt_label.text
	checks.underwaterHint = app.life_ui.prompt_panel.visible and prompt.contains("潜游") and prompt.contains("空格上浮")
	notes["waterHint"] = {"waterMode":pilot.water_mode, "text":prompt, "fixture":"surveyed near-coast entry with native Ctrl"}
	_measure("underwater_prompt", app.life_ui.prompt_panel)
	if checks.underwaterState and checks.underwaterHint:
		await _photo("720-underwater")
