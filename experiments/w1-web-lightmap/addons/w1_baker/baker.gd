@tool
extends EditorPlugin

var _ran: bool = false

func _enter_tree() -> void:
	if not ("--w1-bake" in OS.get_cmdline_user_args()):
		return
	call_deferred("_run_bake_sequence")

func _find_bake_button(node: Node, debug_list: Array) -> Button:
	if node is Button:
		var t = node.text.strip_edges()
		if t != "" and node.is_visible_in_tree():
			var tl = t.to_lower()
			if "bake" in tl or "lightmap" in tl or "烘焙" in t or "光照" in t:
				debug_list.append(t)
				return node
	for c in node.get_children():
		var found = _find_bake_button(c, debug_list)
		if found != null:
			return found
	return null

func _find_file_dialog(node: Node) -> EditorFileDialog:
	if node is EditorFileDialog and node.visible:
		return node
	for c in node.get_children():
		var found = _find_file_dialog(c)
		if found != null:
			return found
	return null

func _bake_one(scene_root: Node, lm_node: LightmapGI, out_path: String) -> Dictionary:
	var sel = EditorInterface.get_selection()
	sel.clear()
	sel.add_node(lm_node)
	EditorInterface.edit_node(lm_node)
	EditorInterface.set_main_screen_editor("3D")
	for _i in range(25):
		await get_tree().process_frame
	var dbg: Array = []
	var btn = _find_bake_button(EditorInterface.get_base_control(), dbg)
	if btn == null:
		# Dump visible toolbar buttons for diagnostics
		var vis_btns: Array = []
		_collect_vis_buttons(EditorInterface.get_base_control(), vis_btns)
		print("W1_BAKER_ERR: Bake button not found! Visible buttons sample: ", vis_btns.slice(0, 40))
		return {"ok": false, "error": "button_not_found"}
	print("W1_BAKER: Clicking official Editor button '%s' for %s -> %s" % [btn.text, lm_node.name, out_path])
	var t0 = Time.get_ticks_msec()
	btn.pressed.emit()
	# Wait up to 60 frames for EditorFileDialog to pop up (when light_data is null)
	for _i in range(60):
		await get_tree().process_frame
		var fd = _find_file_dialog(EditorInterface.get_base_control())
		if fd != null:
			print("W1_BAKER: EditorFileDialog opened, confirming path ", out_path)
			fd.current_path = out_path
			fd.file_selected.emit(out_path)
			fd.hide()
			break
	# Wait until light_data is populated and saved on disk (timeout 180s)
	var waited = 0
	while waited < 1800:
		await get_tree().create_timer(0.1).timeout
		waited += 1
		if lm_node.light_data != null and FileAccess.file_exists(out_path):
			await get_tree().create_timer(1.2).timeout
			break
	var elapsed_ms = Time.get_ticks_msec() - t0
	var sz = 0
	if FileAccess.file_exists(out_path):
		var f = FileAccess.open(out_path, FileAccess.READ)
		if f != null: sz = f.get_length(); f.close()
	print("W1_BAKER_DONE node=%s ok=%s elapsed_ms=%d bytes=%d" % [lm_node.name, str(lm_node.light_data != null), elapsed_ms, sz])
	return {"ok": lm_node.light_data != null and sz > 0, "elapsedMs": elapsed_ms, "bytes": sz, "path": out_path}

func _collect_vis_buttons(node: Node, out: Array) -> void:
	if node is Button and node.is_visible_in_tree() and node.text.strip_edges() != "":
		out.append(node.text.strip_edges())
	for c in node.get_children():
		_collect_vis_buttons(c, out)

func _run_bake_sequence() -> void:
	if _ran: return
	_ran = true
	await get_tree().create_timer(2.0).timeout
	EditorInterface.open_scene_from_path("res://W1Room.tscn")
	await get_tree().create_timer(1.5).timeout
	var root = EditorInterface.get_edited_scene_root()
	if root == null:
		print("W1_BAKER_ERR: edited_scene_root is null")
		get_tree().quit(2)
		return

	var sun: DirectionalLight3D = root.get_node("SunLight")
	var nf: Node3D = root.get_node("NightFixtures")
	var lm_day: LightmapGI = root.get_node("LightmapGIDay")
	var lm_night: LightmapGI = root.get_node("LightmapGINight")

	# Bake 1: Daylight
	sun.visible = true
	nf.visible = false
	lm_day.visible = true
	lm_night.visible = false
	var day_res = await _bake_one(root, lm_day, "res://lightmaps/w1_day.lmbake")

	# Bake 2: Night (with fixed indoor dining/hearth fixtures, sun OFF)
	sun.visible = false
	nf.visible = true
	lm_day.visible = false
	lm_night.visible = true
	var night_res = await _bake_one(root, lm_night, "res://lightmaps/w1_night.lmbake")

	# Restore Day defaults and save W1Room.tscn!
	sun.visible = true
	nf.visible = false
	lm_day.visible = true
	lm_night.visible = false
	EditorInterface.save_scene()
	await get_tree().create_timer(0.5).timeout

	var f = FileAccess.open("res://w1_bake_meta.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"day": day_res, "night": night_res}, "  ") + "\n")
		f.close()
	print("W1_BAKER_ALL_COMPLETE")
	get_tree().quit(0)
