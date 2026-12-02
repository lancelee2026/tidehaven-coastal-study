extends CanvasLayer
class_name LifeLoopUI

# TE-G05 Clean Chinese UI for Unified Crosshair, Context Prompt, Inventory, Grocery Trade Counter & Save/Continue.
# - Blocks scene input cleanly whenever Inventory or Shop panel is open.
# - 100% data-driven from InventorySystem / items_catalog.json.

signal place_item_requested(item_id: String)
signal trade_offer_requested(offer_id: String)
signal save_game_requested()
signal load_game_requested()
signal travel_requested(target_world: String)
signal panel_visibility_changed(any_open: bool)

var inventory: InventorySystem = null
var crosshair_dot: ColorRect
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_label: Label
var toast_timer: float = 0.0

var modal_backdrop: ColorRect
var inv_panel: PanelContainer
var inv_res_box: VBoxContainer
var inv_items_box: VBoxContainer
var inv_header_label: Label

var shop_panel: PanelContainer
var shop_offers_box: VBoxContainer
var shop_header_label: Label

var is_inv_open: bool = false
var is_shop_open: bool = false

func setup(p_inventory: InventorySystem) -> void:
	inventory = p_inventory
	layer = 20
	_build_crosshair_and_prompt()
	_build_modals()

func any_panel_open() -> bool:
	return is_inv_open or is_shop_open

func _build_crosshair_and_prompt() -> void:
	# Subtle crisp center crosshair dot
	var center = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair_dot = ColorRect.new()
	crosshair_dot.custom_minimum_size = Vector2(5, 5)
	crosshair_dot.color = Color(0.98, 0.97, 0.92, 0.82)
	crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(crosshair_dot)
	add_child(center)

	# Bottom-center contextual prompt pill
	prompt_panel = PanelContainer.new()
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -260
	prompt_panel.offset_right = 260
	prompt_panel.offset_top = -92
	prompt_panel.offset_bottom = -52
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_panel.visible = false
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.14, 0.80)
	sb.corner_radius_top_left = 8; sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8; sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 14; sb.content_margin_right = 14
	sb.content_margin_top = 8; sb.content_margin_bottom = 8
	prompt_panel.add_theme_stylebox_override("panel", sb)
	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 15)
	prompt_label.add_theme_color_override("font_color", Color(0.97, 0.96, 0.90))
	prompt_panel.add_child(prompt_label)
	add_child(prompt_panel)

	# Toast banner
	toast_label = Label.new()
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_left = -300
	toast_label.offset_right = 300
	toast_label.offset_top = 24
	toast_label.offset_bottom = 60
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 16)
	toast_label.add_theme_color_override("font_color", Color(0.99, 0.94, 0.78))
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label.visible = false
	add_child(toast_label)

func _make_modal_style() -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.12, 0.15, 0.94)
	sb.border_width_left = 2; sb.border_width_right = 2
	sb.border_width_top = 2; sb.border_width_bottom = 2
	sb.border_color = Color(0.32, 0.50, 0.52, 0.85)
	sb.corner_radius_top_left = 10; sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10; sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	return sb

func _build_modals() -> void:
	modal_backdrop = ColorRect.new()
	modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal_backdrop.color = Color(0.02, 0.04, 0.06, 0.42)
	modal_backdrop.visible = false
	add_child(modal_backdrop)

	# 1. Inventory & Save/Continue Panel (I / Tab)
	inv_panel = PanelContainer.new()
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.offset_left = -280; inv_panel.offset_right = 280
	inv_panel.offset_top = -230; inv_panel.offset_bottom = 230
	inv_panel.add_theme_stylebox_override("panel", _make_modal_style())
	inv_panel.visible = false
	var ivb = VBoxContainer.new()
	ivb.add_theme_constant_override("separation", 10)
	inv_panel.add_child(ivb)

	inv_header_label = Label.new()
	inv_header_label.text = "海边生活背包 · 贝壳总值: 0"
	inv_header_label.add_theme_font_size_override("font_size", 18)
	ivb.add_child(inv_header_label)

	var r_title = Label.new(); r_title.text = "岸边拾获资源（赶海收集，可在杂货铺兑换）"
	r_title.add_theme_font_size_override("font_size", 13)
	r_title.add_theme_color_override("font_color", Color(0.75, 0.86, 0.88))
	ivb.add_child(r_title)
	inv_res_box = VBoxContainer.new(); ivb.add_child(inv_res_box)

	var p_title = Label.new(); p_title.text = "已拥有可摆放物品（点击进入摆放模式）"
	p_title.add_theme_font_size_override("font_size", 13)
	p_title.add_theme_color_override("font_color", Color(0.95, 0.86, 0.68))
	ivb.add_child(p_title)
	inv_items_box = VBoxContainer.new()
	inv_items_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ivb.add_child(inv_items_box)

	var foot = HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	var b_save = Button.new(); b_save.text = "保存进度"
	b_save.pressed.connect(func(): save_game_requested.emit())
	var b_load = Button.new(); b_load.text = "读取进度"
	b_load.pressed.connect(func(): load_game_requested.emit())
	var b_close = Button.new(); b_close.text = "关闭 (I / Esc)"
	b_close.pressed.connect(close_all_panels)
	foot.add_child(b_save); foot.add_child(b_load); foot.add_child(b_close)
	ivb.add_child(foot)
	add_child(inv_panel)

	# 2. Grocery Shop Trade Counter Panel
	shop_panel = PanelContainer.new()
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.offset_left = -310; shop_panel.offset_right = 310
	shop_panel.offset_top = -230; shop_panel.offset_bottom = 230
	shop_panel.add_theme_stylebox_override("panel", _make_modal_style())
	shop_panel.visible = false
	var svb = VBoxContainer.new()
	svb.add_theme_constant_override("separation", 10)
	shop_panel.add_child(svb)

	shop_header_label = Label.new()
	shop_header_label.text = "海边杂货铺兑换柜台 · 当前可用贝壳值: 0"
	shop_header_label.add_theme_font_size_override("font_size", 18)
	svb.add_child(shop_header_label)

	var s_hint = Label.new()
	s_hint.text = "用岸边拾取的扇贝、海螺与海玻璃兑换正式家居摆件与灯具（带回小屋按 I 摆放）"
	s_hint.add_theme_font_size_override("font_size", 13)
	s_hint.add_theme_color_override("font_color", Color(0.78, 0.88, 0.88))
	svb.add_child(s_hint)

	shop_offers_box = VBoxContainer.new()
	shop_offers_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_offers_box.add_theme_constant_override("separation", 6)
	svb.add_child(shop_offers_box)

	var s_foot = HBoxContainer.new()
	var b_home = Button.new(); b_home.text = "返回海边小屋"
	b_home.pressed.connect(func():
		close_all_panels()
		travel_requested.emit("cottage")
	)
	var b_sclose = Button.new(); b_sclose.text = "离开柜台 (Esc)"
	b_sclose.pressed.connect(close_all_panels)
	s_foot.add_child(b_home); s_foot.add_child(b_sclose)
	svb.add_child(s_foot)
	add_child(shop_panel)

func set_prompt(text: String) -> void:
	if prompt_panel == null: return
	if text == "" or any_panel_open():
		prompt_panel.visible = false
	else:
		prompt_label.text = text
		prompt_panel.visible = true

func show_toast(text: String, duration: float = 2.8) -> void:
	if toast_label == null: return
	toast_label.text = text
	toast_label.visible = true
	toast_timer = duration

func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and toast_label != null:
			toast_label.visible = false

func open_inventory() -> void:
	is_shop_open = false; shop_panel.visible = false
	is_inv_open = true; inv_panel.visible = true
	modal_backdrop.visible = true
	refresh_inventory_ui()
	panel_visibility_changed.emit(true)

func open_shop() -> void:
	is_inv_open = false; inv_panel.visible = false
	is_shop_open = true; shop_panel.visible = true
	modal_backdrop.visible = true
	refresh_shop_ui()
	panel_visibility_changed.emit(true)

func close_all_panels() -> void:
	var was_open = any_panel_open()
	is_inv_open = false; is_shop_open = false
	inv_panel.visible = false; shop_panel.visible = false
	modal_backdrop.visible = false
	if was_open:
		panel_visibility_changed.emit(false)

func toggle_inventory() -> void:
	if is_inv_open: close_all_panels()
	else: open_inventory()

func refresh_inventory_ui() -> void:
	if inventory == null: return
	inv_header_label.text = "海边生活背包 · 贝壳总值: %d" % inventory.get_total_shell_value()
	for c in inv_res_box.get_children(): c.queue_free()
	for r in inventory.get_resource_items():
		var d = r["def"]
		var lbl = Label.new()
		lbl.text = "%s %s × %d（单价 %d 贝壳值）" % [str(d.get("icon", "")), str(d.get("name", r["item_id"])), int(r["count"]), int(d.get("shellValue", 1))]
		lbl.add_theme_font_size_override("font_size", 14)
		inv_res_box.add_child(lbl)

	for c in inv_items_box.get_children(): c.queue_free()
	var plist = inventory.get_placeable_inventory_items()
	if plist.is_empty():
		var empty_l = Label.new()
		empty_l.text = "暂无可摆放物品 — 请到海边浅滩拾取贝壳并前往杂货铺兑换"
		empty_l.add_theme_color_override("font_color", Color(0.70, 0.74, 0.78))
		inv_items_box.add_child(empty_l)
	else:
		for item in plist:
			var d = item["def"]
			var row = HBoxContainer.new()
			var lbl = Label.new()
			lbl.text = "%s %s × %d" % [str(d.get("icon", "")), str(d.get("name", item["item_id"])), int(item["count"])]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var btn = Button.new()
			btn.text = "选择摆放"
			var iid = str(item["item_id"])
			btn.pressed.connect(func():
				close_all_panels()
				place_item_requested.emit(iid)
			)
			row.add_child(lbl); row.add_child(btn)
			inv_items_box.add_child(row)

func refresh_shop_ui() -> void:
	if inventory == null: return
	var total_val = inventory.get_total_shell_value()
	shop_header_label.text = "海边杂货铺兑换柜台 · 当前可用贝壳值: %d" % total_val
	for c in shop_offers_box.get_children(): c.queue_free()
	for o in inventory.grocery_offers:
		var oid = str(o["offer_id"])
		var cost = int(o["cost_shell_value"])
		var rdef = inventory.get_def(str(o["reward_item_id"]))
		var row = HBoxContainer.new()
		var lbl = Label.new()
		lbl.text = "%s %s  —  需要 %d 贝壳值（已拥有 %d）" % [
			str(rdef.get("icon", "")), str(o["label"]), cost, inventory.get_count(str(o["reward_item_id"]))
		]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var btn = Button.new()
		btn.text = "兑换" if total_val >= cost else "贝壳不足"
		btn.disabled = total_val < cost
		btn.pressed.connect(func(): trade_offer_requested.emit(oid))
		row.add_child(lbl); row.add_child(btn)
		shop_offers_box.add_child(row)
