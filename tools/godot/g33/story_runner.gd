extends "../g32/life_runner.gd"
## Bounded developer verification under the canonical strict supervisor.
## Player staging is explicit. Dialogue actions enter through actual key and pointer events.

const StoryData := "res://assets/data/g33_town_story.json"
var overlay: Dictionary = {}
var conversation: Array = []

func _runtime_errors(manifest: Dictionary) -> Array[String]:
	var errors := super._runtime_errors(manifest)
	manifest["townStory"] = app.town_story_enabled
	if app.town_story_enabled != (_mode != "g33_off") or not app.residents.available:
		errors.append("TOWN_STORY_CANDIDATE_MISMATCH")
	return errors

func _before_check() -> void:
	overlay = _fixture_json(StoryData)
	if _mode == "g33_play":
		_set_marker("g33_introduction")
		await _pause(0.5)
		var intro := _dialogue()
		var text: Dictionary = overlay.story.introduction
		_data["intro"] = intro
		checks.introduction = intro.title == text.title and intro.text == text.text and intro.labels == [text.read, text.skip]
		var clicked := await _click_story(text.read)
		checks.introductionRead = clicked and app.residents.story.intro == "read"
	await super._before_check()

func _extra_check() -> void:
	_data["dialogueEvents"] = conversation
	_data["fixtureRelocations"] = travel_fixtures
	match _mode:
		"g33_play":
			await _play_slice()
			if checks.get("threeDone", false) and checks.get("f5Completed", false):
				await _reef_reward_slice()
		"g33_replay":
			await _replay_slice()
		"g33_off":
			await _off_slice()
		"g33_perf":
			_set_marker("g33_live_town")
			await _perf_town()
			checks.townWalkDistance = sim_distance >= 12.0
		_:
			await super._extra_check()

func _dialogue() -> Dictionary:
	var ui = app.life_ui
	var labels: Array = []
	for button in ui.dialogue_choices.get_children():
		if button is Button and button.is_visible_in_tree():
			labels.append(button.text)
	return {"title": ui.dialogue_name.text, "text": ui.dialogue_text.text, "labels": labels,
		"context": ui.dialogue_context.text if ui.dialogue_context.is_visible_in_tree() else "",
		"visible": ui.dialogue_panel.visible, "id": app.residents.active_id, "node": app.residents.active_node}

func _click_story(label: String) -> bool:
	await process_frame
	for child in app.life_ui.dialogue_choices.get_children():
		var button := child as Button
		if button == null or not button.is_visible_in_tree() or button.disabled or button.text != label:
			continue
		# Move the native pointer before clicking, particularly after exiting the shop.
		var point := button.get_global_rect().get_center()
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.global_position = point
		Input.parse_input_event(motion)
		await process_frame
		var hovered := root.gui_get_hovered_control()
		var hit: String = String(hovered.name) if hovered != null else ""
		var hit_target := hovered == button
		var previous := _dialogue()
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			event.position = point
			event.global_position = point
			Input.parse_input_event(event)
			await process_frame
		await _pause(0.22)
		var method := "pointer"
		if _dialogue() == previous and is_instance_valid(button) and button.is_visible_in_tree():
			# Use keyboard navigation where the pointer target is not delivered.
			for step in app.life_ui.dialogue_choices.get_child_count():
				if button.has_focus():
					break
				await _tap(KEY_DOWN)
			if button.has_focus():
				await _tap(KEY_ENTER)
				await _pause(.25)
				method = "keyboard_after_pointer"
		conversation.append({"click": label, "input": method, "pointer": str(point), "hoveredControl": hit,
			"pointerHitTarget": hit_target, "result": _dialogue()})
		return true
	conversation.append({"missingChoice": label, "state": _dialogue()})
	return false

func _say(label: String, node: String) -> bool:
	return await _click_story(label) and app.residents.active_node == node

func _open_story(id: String) -> bool:
	var actor := _actor(id)
	if actor == null:
		return false
	await _capture_mouse()
	var at := actor.global_position
	var front := -actor.global_basis.z
	front.y = 0.0
	front = front.normalized()
	var offsets := [front * 1.55, Vector3(1.1, 0, 1.0), Vector3(0, 0, 1.7), -front * 1.45, Vector3(-1.3, 0, -0.8)]
	for offset in offsets:
		var stand: Vector3 = at + offset + Vector3.UP * .025
		var eye: Vector3 = stand + Vector3.UP * pilot.eye_height
		travel_fixtures.append({"label": "stage player by the current " + id + " position", "position": _vec(stand)})
		pilot.place_at_look(eye, actor.global_position + Vector3.UP * 1.25, pilot.eye_height)
		await _pause(.28)
		await _aim(actor.global_position + Vector3.UP * 1.25)
		var target: String = app.residents.find_resident(cam.global_position, -cam.global_basis.z, pilot.get_world_3d().direct_space_state)
		if target != id:
			conversation.append({"stageRay": target, "target": id, "position": _vec(pilot.global_position)})
			continue
		await _tap(KEY_E)
		await _pause(.24)
		conversation.append({"key": "E", "target": id, "result": _dialogue()})
		if app.residents.active_id == id:
			return true
	return false

func _end_with_escape() -> bool:
	await _tap(KEY_ESCAPE)
	await _pause(.30)
	conversation.append({"key": "Escape", "result": _dialogue()})
	return app.residents.active_id.is_empty() and not app.life_ui.is_dialogue_open()

func _photo(label: String) -> bool:
	await RenderingServer.frame_post_draw
	if root.get_camera_3d() != pilot.camera or app.current_world != "town":
		return false
	return root.get_texture().get_image().save_jpg(_thermal_dir.path_join(label + ".jpg"), .88) == OK

func _play_slice() -> void:
	if app.life_ui.is_dialogue_open():
		return
	var c := checks
	_set_marker("g33_lan_dialogue")
	c.lanRealE = await _open_story("cafe_keeper")
	if not c.lanRealE:
		return
	c.lanContextOnce = not _dialogue().context.is_empty()
	c.photoEntry = await _photo("01-lan-entry")
	c.lanFirst = await _say("这间咖啡馆开了多久？", "g33_lan_opening")
	c.lanContextOnce = c.lanContextOnce and _dialogue().context.is_empty()
	c.lanChoose = await _say("杯子送到哪儿去了？", "g33_lan_delivery_reply")
	c.lanEscape = await _end_with_escape()
	c.lanPending = app.residents.relationships.cafe_keeper == ["met", "g33_lan_delivery"]
	# Save the explicit first choice while the story is still pending.
	await _tap(KEY_F5)
	await _pause(.32)
	var saved := _fixture_json(app.session_path)
	c.f5Pending = saved.get("townStory") == "g33" and saved.get("residentLife", {}).get("relationships", {}).get("cafe_keeper") == ["met", "g33_lan_delivery"]
	_data["f5PendingToast"] = app.life_ui.toast_label.text
	if c.f5Pending:
		_serialize_case(_thermal_dir.path_join("pending.json"), FileAccess.get_file_as_string(app.session_path))
	c.lanRealReturn = await _open_story("cafe_keeper")
	c.lanResume = await _say("接着聊聊送错的货", "g33_lan_delivery_reply")
	c.lanEnd = await _say("后来怎么拿回来的？", "g33_lan_opening_end")
	c.lanComplete = await _say("原来你们是这么认识的。回头见。", "")
	c.lanRevisit = await _open_story("cafe_keeper")
	c.lanEcho = await _say("聊聊你开店第一周的事", "g33_lan_opening_echo")
	c.lanKnownGate = not _dialogue().labels.has("周砚也会来你的店里吗？")
	await _end_with_escape()
	_write_report()
	_set_marker("g33_zhou_dialogue")
	c.zhouRealE = await _open_story("grocery_keeper")
	if c.zhouRealE:
		c.oldShopChoice = await _click_story("看看兑换清单")
		c.oldShopOpen = app.life_ui.shop_panel != null and app.life_ui.shop_panel.visible
		await _tap(KEY_ESCAPE)
		await _pause(.25)
		var opened := await _open_story("grocery_keeper")
		if opened:
			await _photo("04-zhou-entry")
		c.zhouFirst = opened and await _say("在镇上做生意有什么不方便的？", "g33_zhou_delivery")
		c.zhouChoose = await _say("你和林岚是那时候认识的吗？", "g33_zhou_coffee_reply")
		c.zhouEnd = await _say("后来还有什么来往吗？", "g33_zhou_delivery_end")
		c.zhouComplete = await _say("哈哈，原来是这样。回头见。", "")
		c.zhouRevisit = await _open_story("grocery_keeper")
		c.zhouEcho = await _say("聊聊上次说的那箱杯子", "g33_zhou_delivery_echo")
		c.zhouCross = await _say("你常去林岚那里吗？", "g33_zhou_lan_echo")
		c.photoCross = await _photo("02-zhou-cross-echo") if c.zhouCross else false
		await _end_with_escape()
	_write_report()
	_set_marker("g33_chen_dialogue")
	c.chenRealE = await _open_story("bay_fisher")
	if c.chenRealE:
		c.oldReefOffer = await _say("聊聊浅礁", "fisher_offer")
		c.oldReefReject = await _say("我先随便逛逛", "")
		c.chenReopen = await _open_story("bay_fisher")
		c.chenFirst = await _say("你在潮讯站都记些什么？", "g33_chen_log")
		c.chenChoose = await _say("没出海的日子也要记吗？", "g33_chen_record_reply")
		c.chenEnd = await _say("那你是怎么写的？", "g33_chen_log_end")
		c.chenComplete = await _say("明白了，难怪你连没出海的日子也记。回头见。", "")
		c.chenRevisit = await _open_story("bay_fisher")
		c.chenEcho = await _say("再聊聊你的海况记录", "g33_chen_log_echo")
		c.chenNoFakeReef = not _dialogue().labels.has("我之前采到过浅礁的东西。")
		c.chenCross = _dialogue().labels.has("镇上的店主也会来问海况吗？")
		c.photoEcho = await _photo("03-chen-resident-echo") if c.chenEcho else false
		await _end_with_escape()
	_data["savedRelationships"] = app.residents.relationships.duplicate(true)
	c.threeDone = CURATED.all(func(id): return overlay.relationshipStories[id].done in app.residents.relationships.get(id, []))
	c.noNewQuestProgress = app.residents.progress.is_empty()
	await _tap(KEY_F5)
	await _pause(.28)
	var final := _fixture_json(app.session_path)
	c.f5Completed = final.get("townStory") == "g33" and final.get("residentLife", {}).get("relationships", {}) == _data.savedRelationships
	_data["f5CompleteToast"] = app.life_ui.toast_label.text

func _replay_slice() -> void:
	_set_marker("g33_f9_pending")
	var slot: String = app.session_path
	var staged := _fixture_json(slot)
	var before := _fingerprints(slot)
	await _tap(KEY_F9)
	await _pause(0.9)
	var residents = app.residents
	var tags: Dictionary = residents.relationships
	checks.f9Pending = staged.get("townStory") == "g33" and tags == staged.residentLife.relationships and tags.get("cafe_keeper") == ["met", "g33_lan_delivery"]
	checks.f9NoWrite = before == _fingerprints(slot)
	var live_inventory: Dictionary = app.inventory.serialize()
	checks.f9KeepsItems = live_inventory.stacks == staged.inventory.stacks and live_inventory.storedInstanceMeta == staged.inventory.storedInstanceMeta
	checks.f9KeepsOldFacts = residents.story.facts == staged.residentLife.story.facts and residents.progress == staged.residentLife.quests
	checks.f9KeepsFurniture = app.placed_items_by_world == staged.placedByWorld
	var positions := {}
	for id in CURATED:
		var actor := _actor(id)
		var saved_pose: Dictionary = staged.residentLife.poses.get(id, {})
		if actor != null and saved_pose.has("at"):
			var target := _point(saved_pose.at)
			positions[id] = Vector2(target.x, target.z).distance_to(Vector2(actor.global_position.x, actor.global_position.z))
	checks.f9ActorPositionWithinMeter = positions.size() == CURATED.size() and positions.values().all(func(distance): return distance < 1.0)
	_data["crossProcess"] = {"fixtureSha256": before[0], "toast": app.life_ui.toast_label.text, "tags": tags.duplicate(true), "distanceAfterPointNineSeconds": positions}
	checks.f9ActorsMounted = positions.size() == CURATED.size()
	checks.f9RealE = await _open_story("cafe_keeper")
	checks.f9RealResume = await _say("接着聊聊送错的货", "g33_lan_delivery_reply")
	await _end_with_escape()
	_write_report()
	await _prior_candidate_and_endings(staged)
	_definition_negatives(staged)

func _prior_candidate_and_endings(marked: Dictionary) -> void:
	_set_marker("g33_prior_candidate")
	var legacy_path := _arg("--g33-legacy-fixture", "")
	var legacy := _fixture_json(legacy_path)
	if legacy.get("residentSchedule") != "g32" or legacy.has("townStory"):
		checks.priorFixture = false
		return
	var prior := _thermal_dir.path_join("prior-g32.json")
	var target := _thermal_dir.path_join("imported-g33.json")
	var slot: String = app.session_path
	var original_source: String = app.r01_import_path
	if not _serialize_case(prior, FileAccess.get_file_as_string(legacy_path)):
		checks.priorFixture = false
		return
	var before := _fingerprints(prior)
	# Reuse the normal import dispatcher with both paths redirected into this run.
	app.session_path = target
	app.r01_import_path = prior
	await _tap(KEY_F9)
	await _pause(0.65)
	var read_toast: String = app.life_ui.toast_label.text
	var has_progress: bool = not app.residents.relationships.is_empty()
	checks.priorRead = read_toast.contains("已载入旧进度") and has_progress and not FileAccess.file_exists(target)
	checks.priorFacts = app.residents.story.facts == legacy.residentLife.story.facts
	await _tap(KEY_F5)
	await _pause(0.34)
	var after := _fixture_json(target)
	var stable := true
	for key in ["stacks", "storedInstanceMeta"]:
		stable = stable and after.get("inventory", {}).get(key) == legacy.inventory[key]
	checks.priorSave = after.get("townStory") == "g33" and before == _fingerprints(prior)
	checks.priorItemsAndTags = stable and after.get("residentLife", {}).get("relationships") == legacy.residentLife.relationships and after.get("residentLife", {}).get("quests") == legacy.residentLife.quests and after.get("placedByWorld") == legacy.placedByWorld
	_data["legacyImport"] = {"sourceSha256": before[0], "targetSha256": FileAccess.get_sha256(target), "sourceUnchanged": before == _fingerprints(prior), "readToast": read_toast, "writeToast": app.life_ui.toast_label.text}
	app.session_path = slot
	app.r01_import_path = original_source

	_set_marker("g33_ending_fixtures")
	var cards := {}
	for ending in ["supported", "fallback", "already_seen"]:
		var fixture := marked.duplicate(true)
		var record: Dictionary = fixture.residentLife.story
		record.chapter = 3
		record.endingSeen = ending == "already_seen"
		if ending != "fallback":
			for id in CURATED:
				record.facts["talk:" + id] = true
		var fixture_path := _thermal_dir.path_join("ending-" + ending + ".json")
		_serialize_case(fixture_path, JSON.stringify(fixture))
		var result: Dictionary = app.load_session_state(fixture_path)
		await _pause(1.25)
		var card := _dialogue()
		cards[ending] = {"loaded": result.get("loaded", false), "mode": app.story_modal,
			"visible": card.visible, "title": card.title, "text": card.text, "labels": card.labels}
		if ending == "already_seen":
			checks.noEndingReplay = result.get("loaded", false) and not card.visible and app.residents.story.ending_seen
		else:
			var expected: String = overlay.story.endingFallback if ending == "fallback" else overlay.story.ending.text
			checks["ending_" + ending] = result.get("loaded", false) and app.story_modal == "ending" and card.title == overlay.story.ending.title and card.text == expected and card.labels == [overlay.story.ending.close]
			var closed := await _click_story(overlay.story.ending.close)
			checks["endingClosed_" + ending] = closed and app.residents.story.ending_seen
	_data["endingFixtures"] = cards

func _definition_negatives(staged: Dictionary) -> void:
	_set_marker("g33_definition_negatives")
	var source = app.residents
	var results := {}
	for name in ["unmodified", "duplicate_id", "bad_speaker", "bad_next", "bad_condition", "no_exit", "bad_fact", "bad_tag", "duplicate_reward"]:
		var probe: Node = source.get_script().new()
		probe.host = app
		probe.story.setup()
		var graph: Dictionary = _fixture_json("res://assets/data/resident_dialogue.json")
		var actors: Dictionary = _fixture_json("res://assets/data/residents.json")
		var merged: bool = probe._apply_town_story(actors, graph, overlay.duplicate(true))
		match name:
			"duplicate_id":
				graph.nodes.append(graph.nodes.back().duplicate(true))
			"bad_speaker":
				graph.nodes.back().speaker = "undeclared_speaker"
			"bad_next":
				graph.nodes[0].choices[0].next = "undeclared_node"
			"bad_condition":
				graph.nodes[0].choices[0].when = "undeclared_condition"
			"no_exit":
				graph.nodes.back().choices[0].when = "knows_neighbor"
			"bad_fact":
				graph.quests[0].evidence = ["forage:undeclared"]
			"bad_tag":
				graph.nodes[-4].choices[0]["setTag"] = "g33_fake"
			"duplicate_reward":
				graph.quests.append(graph.quests[0].duplicate(true))
		var valid: bool = merged and probe.verify_definitions(actors, graph)
		results[name] = valid == (name == "unmodified")
		probe.free()
	var invalid := staged.duplicate(true)
	invalid.residentLife.relationships.cafe_keeper.append("g33_lan_shop")
	results.twoFirstTags = app.validate_save_payload(invalid).get("reason") == "INVALID_TOWN_STORY_STATE"
	invalid = staged.duplicate(true)
	invalid.residentLife.relationships.cafe_keeper = ["met", "g33_lan_done"]
	results.doneWithoutChoice = app.validate_save_payload(invalid).get("reason") == "INVALID_TOWN_STORY_STATE"
	invalid = staged.duplicate(true)
	invalid.residentLife.relationships.cafe_keeper.append("g33_zhou_done")
	results.wrongOwner = app.validate_save_payload(invalid).get("reason") == "INVALID_TOWN_STORY_STATE"
	invalid = staged.duplicate(true)
	invalid.erase("townStory")
	var primary := _thermal_dir.path_join("unmarked-g33-on.json")
	_serialize_case(primary, JSON.stringify(invalid))
	_serialize_case(primary + ".bak", JSON.stringify(staged))
	var backups := _fingerprints(primary)
	results.unmarkedOn = app.load_session_state(primary).get("reason") == "INVALID_TOWN_STORY_STATE" and app.save_session_state(primary).get("reason") == "INVALID_TOWN_STORY_STATE" and backups == _fingerprints(primary)
	checks.definitionAndSaveNegatives = not results.values().has(false)
	_data["definitionNegatives"] = results

func _off_slice() -> void:
	_set_marker("g33_off_guard")
	var slot: String = app.session_path
	var staged := _fixture_json(slot)
	var legacy_path := _arg("--g33-legacy-fixture", "")
	var legacy := _fixture_json(legacy_path)
	if not staged.has("townStory") or legacy.has("townStory") or not app.validate_save_payload(legacy).get("valid", false):
		checks.offFixtures = false
		return
	var before := _fingerprints(slot)
	await _tap(KEY_F9)
	var read_toast: String = app.life_ui.toast_label.text
	await _tap(KEY_F5)
	var write_toast: String = app.life_ui.toast_label.text
	checks.offNativePrimary = read_toast.contains("需要开启小镇故事") and write_toast.contains("需要开启小镇故事") and before == _fingerprints(slot)
	var proofs := {}
	for name in ["backup_only", "corrupt_primary", "unmarked_primary", "valid_old_primary_new_backup"]:
		var path := _thermal_dir.path_join("off-" + name + ".json")
		match name:
			"backup_only":
				_serialize_case(path + ".bak", JSON.stringify(staged))
			"corrupt_primary":
				_serialize_case(path, "{")
				_serialize_case(path + ".bak", JSON.stringify(staged))
			"unmarked_primary":
				var unmarked := staged.duplicate(true)
				unmarked.erase("townStory")
				_serialize_case(path, JSON.stringify(unmarked))
				_serialize_case(path + ".bak", JSON.stringify(legacy))
			"valid_old_primary_new_backup":
				_serialize_case(path, JSON.stringify(legacy))
				_serialize_case(path + ".bak", JSON.stringify(staged))
		var hashes := _fingerprints(path)
		var loaded: Dictionary = app.load_session_state(path)
		var saved: Dictionary = app.save_session_state(path)
		var correct_read: bool = loaded.get("loaded", false) if name == "valid_old_primary_new_backup" else loaded.get("reason") == "INCOMPATIBLE_TOWN_STORY"
		checks["off_" + name] = correct_read and saved.get("reason") == "INCOMPATIBLE_TOWN_STORY" and hashes == _fingerprints(path) and hashes[2] == null
		proofs[name] = {"before": hashes, "after": _fingerprints(path), "readReason": loaded.get("reason"), "oldPrimaryRead": loaded.get("loaded", false), "writeReason": saved.get("reason")}
		if name == "backup_only":
			app.session_path = path
			await _tap(KEY_F9)
			var backup_read: String = app.life_ui.toast_label.text
			await _tap(KEY_F5)
			var backup_write: String = app.life_ui.toast_label.text
			app.session_path = slot
			checks.offNativeBackup = backup_read.contains("备份需要开启小镇故事") and backup_write.contains("需要开启小镇故事") and hashes == _fingerprints(path)
			proofs[name]["nativeRead"] = backup_read
			proofs[name]["nativeWrite"] = backup_write
	var old_nodes := _fixture_json("res://assets/data/resident_dialogue.json")
	var same_text: bool = old_nodes.nodes.all(func(row): return row == app.residents.nodes[row.id])
	checks.offOriginalData = same_text and app.residents.nodes.size() == 9 and app.residents.story.data.introduction.title == "给自己放个假"
	_data["offGuard"] = {"primaryBefore": before, "primaryAfter": _fingerprints(slot), "nativeRead": read_toast, "nativeWrite": write_toast, "api": proofs}

func _reef_reward_slice() -> void:
	_set_marker("g33_reward_compatibility")
	await _tap(KEY_F9)
	await _pause(.9)
	checks.completedSlotRead = CURATED.all(func(id): return overlay.relationshipStories[id].done in app.residents.relationships.get(id, []))
	checks.reefRealE = await _open_story("bay_fisher")
	checks.reefOffer = await _say("聊聊浅礁", "fisher_offer")
	checks.reefAccept = await _say("好，采到后再来告诉你", "fisher_return")
	checks.reefDefer = await _say("下次再聊", "")
	checks.reefActive = app.residents.progress.get("first_reef_visit", {}).get("phase") == "active"
	# Use the existing inventory API to stage a valid catch, without claiming a physical dive.
	var result: Dictionary = app.inventory.record_forage_pickup("reef_canyon_conch_01", "reef_conch", Time.get_unix_time_from_system())
	checks.reefEvidenceInjected = result.get("ok", false)
	await _open_story("bay_fisher")
	checks.reefEchoMenu = await _say("再聊聊你的海况记录", "g33_chen_log_echo")
	checks.reefEcho = await _say("我之前采到过浅礁的东西。", "g33_chen_reef_echo")
	checks.reefEchoExit = await _say("知道了，回头见。", "")
	checks.reefEchoNoReward = app.residents.progress.get("first_reef_visit", {}).get("phase") == "active"
	await _open_story("bay_fisher")
	checks.reefClaimMenu = await _say("说说浅礁的收获", "fisher_return")
	checks.reefClaim = await _say("我之前采到过，跟你说说", "fisher_reward")
	var toast: String = app.life_ui.toast_label.text
	var serial: Dictionary = app.inventory.serialize()
	var cup_items: Array = serial.get("storedInstanceMeta", {}).get("decor_stoneware_cup", [])
	var count := cup_items.filter(func(item): return item.get("instanceId") == "quest_reward_first_reef_visit").size()
	checks.reefRewardText = toast == overlay.questSuccess
	checks.reefExactlyOne = app.residents.progress.get("first_reef_visit", {}).get("phase") == "completed" and count == 1 and serial.stacks.get("reef_conch", 0) >= 1
	checks.reefCannotReclaim = not app.residents.commit_reward("first_reef_visit").ok
	checks.reefRewardClose = await _say("谢谢，回头见", "")
	_data["reward"] = {"toast": toast, "stableUidCount": count, "fishTask": app.residents.progress.get("first_reef_visit", {}), "retainedConch": serial.stacks.get("reef_conch", 0)}
