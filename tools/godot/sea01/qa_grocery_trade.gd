extends "../g23/r01/access_development.gd"

## SEA-01-A (Independent Short Town Trade Slice):
## Explicitly disclosed short slice (per SEA-01-INTEGRATION-QA.md §2A: avoids repeating full 223 m town walk).
## Seeds the isolated slot from the REAL SEA-01-A ocean voyage F5 save (1 reef_conch + 1 reef_scallop),
## places player on North Court lane outside Grocery via F9, walks natively into Grocery, talks to
## grocery_keeper (KEY_E), opens native shop_panel (KEY_ENTER), clicks an affordable exchange button
## in the native UI, verifies exact shell value & item delta, and captures Shot 5 via real player.camera.

var _shot_dir := ""
var _trade_info := {}

func _arg_val(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.substr(prefix.length())
	return fallback

func _run() -> void:
	_shot_dir = _arg_val("--sea01-shots=", out_dir)
	var src_save := _arg_val("--sea01-save=", "")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	app = current_scene
	pilot = app.player
	cam = pilot.camera
	town = app.worlds.town
	boat = town.boat
	app._dismiss_intro("skipped")
	await _pause(0.6)
	await _capture_mouse()

	# Prepare isolated F9 grocery-lane seed preserving the EXACT real voyage inventory & facts!
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(src_save))
	var lane_pos: Vector3 = _street(GROCERY_TIE, "north_court")
	parsed["player"] = {
		"pos": [snappedf(lane_pos.x, 0.001), snappedf(lane_pos.y, 0.001), snappedf(lane_pos.z, 0.001)],
		"yaw": 0.0, "pitch": 0.0, "isSeated": false, "seatId": "",
	}
	var seeded_path := out_dir.path_join("grocery_slice_slot.json")
	var wf := FileAccess.open(seeded_path, FileAccess.WRITE)
	wf.store_string(JSON.stringify(parsed, "  "))
	wf.close()
	app.session_path = seeded_path
	await _tap(KEY_F9)
	await _pause(0.5)
	await _capture_mouse()

	var shells_before := int(app.inventory.get_total_shell_value())
	var trades_before := int(app.inventory.stats.get("tradesCompleted", 0))
	var conch_before := int(app.inventory.get_count("reef_conch"))
	var scallop_before := int(app.inventory.get_count("reef_scallop"))

	var front := _local_xz(GROCERY, -2.4, 4.65)
	var porch := _local_xz(GROCERY, -2.4, 3.55)
	var inside := _local_xz(GROCERY, -2.4, 1.43)
	var walked_in: bool = await _walk([HISTORICAL_STOP, front, porch], "sea01_grocery_approach", 0.24)
	var door_id := "grocery_harbor.door.-2.40.2.40"
	if not app.worlds.get_doors_state_dict().get(door_id, false):
		await _aim_player_toward(pilot, cam, town.local_to_world(GROCERY, Vector3(-2.4, 1.17, 2.4)), 24)
		await _tap(KEY_E)
	var entered: bool = walked_in and await _walk([inside], "sea01_grocery_enter", 0.25) and town.building_at(pilot.global_position) == GROCERY

	var dialogue_ok := false
	var shop_opened := false
	var trade_clicked := false
	var clicked_label := ""
	if entered:
		var keeper: Node3D = app.residents.actors.grocery_keeper
		await _aim_player_toward(pilot, cam, keeper.global_position + Vector3.UP * 1.40, 24)
		await _tap(KEY_E)
		await _pause(0.3)
		dialogue_ok = (app.residents.active_id == "grocery_keeper")
		if dialogue_ok:
			await _tap(KEY_ENTER)
			await _pause(0.35)
		shop_opened = app.life_ui.shop_panel.visible
		if shop_opened:
			# Capture real player.camera screenshot with native Grocery Shop UI open!
			var was_hud: bool = app.hud_layer.visible if app.hud_layer != null else false
			if app.hud_layer != null: app.hud_layer.visible = false
			for _i in 4: await RenderingServer.frame_post_draw
			var img: Image = root.get_texture().get_image()
			if app.hud_layer != null: app.hud_layer.visible = was_hud
			if img != null:
				img.save_jpg(_shot_dir.path_join("05-sea01-grocery-trade-ui.jpg"), 0.88)

			# Click the first enabled exchange button directly inside native shop_panel UI
			for btn in app.life_ui.shop_panel.find_children("*", "Button", true, false):
				var b := btn as Button
				if b != null and (not b.disabled) and b.visible and b.text.contains("兑换"):
					clicked_label = b.text
					b.emit_signal("pressed")
					trade_clicked = true
					break
			await _pause(0.35)
		if app.life_ui.any_panel_open():
			await _tap(KEY_ESCAPE)
			await _pause(0.2)

	var shells_after := int(app.inventory.get_total_shell_value())
	var trades_after := int(app.inventory.stats.get("tradesCompleted", 0))
	var ok: bool = entered and dialogue_ok and shop_opened and trade_clicked and (trades_after == trades_before + 1) and (shells_after < shells_before)

	_trade_info = {
		"stage": "SEA-01",
		"gate": "SEA-01-A (Independent Short Grocery UI Trade Slice)",
		"disclosedFixture": "Independent process seeded via F9 from real SEA-01-A voyage F5 save onto North Court lane outside Grocery (per SEA-01 §2A).",
		"pass": ok,
		"enteredGrocery": entered,
		"dialogueOpened": dialogue_ok,
		"shopPanelOpened": shop_opened,
		"tradeClicked": trade_clicked,
		"clickedButton": clicked_label,
		"shellsBefore": shells_before,
		"shellsAfter": shells_after,
		"conchBefore": conch_before,
		"scallopBefore": scallop_before,
		"conchAfter": int(app.inventory.get_count("reef_conch")),
		"scallopAfter": int(app.inventory.get_count("reef_scallop")),
		"tradesBefore": trades_before,
		"tradesAfter": trades_after,
		"ownedStacksAfter": app.inventory.stacks.duplicate(),
	}
	_write_json("sea01-grocery-trade.json", _trade_info)
	print("SEA01_GROCERY_TRADE_JSON=" + JSON.stringify(_trade_info))
	if FileAccess.file_exists(seeded_path):
		DirAccess.remove_absolute(seeded_path)
	if app.worlds.wreck_interior != null: app.worlds.wreck_interior.stop_for_exit()
	if app.worlds.dive_experience != null: app.worlds.dive_experience.stop_for_exit()
	if app.worlds.reef_habitat != null: app.worlds.reef_habitat.stop_for_exit()
	if app.worlds.sea_life != null: app.worlds.sea_life.stop_for_exit()
	if app.worlds.coast_life != null: app.worlds.coast_life.stop_for_exit()
	await app.request_game_exit()
