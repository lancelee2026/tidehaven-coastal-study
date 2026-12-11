extends CanvasLayer
class_name LifeLoopUI

# TE-G06 Formal Product UI:
# - Clean coastal visual theme using embedded legal SIL OFL NotoSansSC font (zero missing CJK glyphs).
# - Formal Pause/Main Menu (继续海边生活 / 开始新体验 / 保存进度 / 画质与音量设置 / 操作指引 / 退出).
# - Non-intrusive toggleable gentle onboarding hint card (NO chore checklists, NO timers/penalties!).
# - Inventory & Placement picker (I / Tab) + Seaside Grocery Exchange Counter UI (exact equivalence rules shown clearly).
# - Clean minimal top-right status pill & centered dot crosshair + contextual [E] prompt.
# - ZERO QA toggles or engine debug numbers in production!

signal cargo_transfer_requested(item_id: String, stow: bool)
signal place_item_requested(item_id: String)
signal home_item_use_requested(item_id: String)
signal trade_offer_requested(offer_id: String)
signal save_game_requested()
signal load_game_requested()
signal new_game_requested()
signal quit_game_requested()
signal quality_changed(tier: String)
signal upsampling_changed(enabled: bool)
signal dialogue_closed()
signal volume_changed(vol: float, muted: bool)
signal panel_visibility_changed(any_open: bool)

const CJK_FONT_PATH := "res://assets/fonts/NotoSansSC-Regular.otf"

var inventory: InventorySystem
var inv_items_scroll: ScrollContainer = null
var cjk_font: Font = null

var crosshair_dot: ColorRect
var prompt_panel: PanelContainer
var prompt_label: Label
var toast_panel: PanelContainer
var toast_label: Label
var toast_timer: float = 0.0

var top_bar_panel: PanelContainer
var top_bar_label: Label

signal journal_requested
var journal_panel: PanelContainer
var inv_panel: PanelContainer
var inv_res_label: Label
var inv_items_box: VBoxContainer
var inv_place_title: Label
var cargo_box: VBoxContainer
var cargo_title: Label
var cargo_pick: OptionButton
var cargo_put: Button
var cargo_take: Button
var _cargo_contents: Dictionary = {}
var _cargo_capacity := 0
var _cargo_count := 0

var shop_panel: PanelContainer
var shop_res_label: Label
var shop_offers_box: VBoxContainer

var menu_panel: PanelContainer
var menu_status_label: Label
var menu_continue_btn: Button
var quality_buttons: Dictionary[String, Button] = {}
var upsampling_setting: CheckButton
var dialogue_panel: PanelContainer
var dialogue_name: Label
var dialogue_text: Label
var dialogue_context: Label
var dialogue_choices: VBoxContainer
var settings_vol_slider: HSlider
var settings_mute_chk: CheckBox
var help_text: Label

var _has_save: bool = false

func _make_panel_style(bg: Color, border: Color, radius: int = 10, pad_h: int = 16, pad_v: int = 12) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb

func _style_label(lbl: Label, sz: int = 15, col: Color = Color(0.95, 0.94, 0.91)) -> void:
	if cjk_font != null:
		lbl.add_theme_font_override("font", cjk_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)

func _style_btn(btn: Button, sz: int = 15) -> void:
	if cjk_font != null:
		btn.add_theme_font_override("font", cjk_font)
	btn.add_theme_font_size_override("font_size", sz)

func setup(p_inventory: InventorySystem, initial_quality: String = "medium", initial_vol: float = 0.85, initial_muted: bool = false, has_save: bool = false) -> void:
	inventory = p_inventory
	_has_save = has_save
	layer = 20
	if ResourceLoader.exists(CJK_FONT_PATH):
		var f = ResourceLoader.load(CJK_FONT_PATH)
		if f is Font:
			cjk_font = f

	var dark_card = _make_panel_style(Color(0.08, 0.11, 0.14, 0.90), Color(0.72, 0.78, 0.78, 0.28), 12, 18, 14)
	var soft_pill = _make_panel_style(Color(0.07, 0.10, 0.13, 0.76), Color(0.84, 0.86, 0.84, 0.22), 18, 14, 7)

	# 1. Subtle centered crosshair dot
	crosshair_dot = ColorRect.new()
	crosshair_dot.color = Color(1.0, 0.99, 0.95, 0.78)
	crosshair_dot.size = Vector2(4, 4)
	crosshair_dot.set_anchors_preset(Control.PRESET_CENTER)
	crosshair_dot.offset_left = -2; crosshair_dot.offset_top = -2
	crosshair_dot.offset_right = 2; crosshair_dot.offset_bottom = 2
	crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crosshair_dot)

	# 2. Clean Top-Right Coastal Status Pill (ZERO engine debug metrics!)
	top_bar_panel = PanelContainer.new()
	top_bar_panel.add_theme_stylebox_override("panel", soft_pill)
	top_bar_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_bar_panel.offset_left = -270; top_bar_panel.offset_right = -16
	top_bar_panel.offset_top = 14; top_bar_panel.offset_bottom = 52
	top_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar_label = Label.new()
	top_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_label(top_bar_label, 14, Color(0.95, 0.94, 0.90))
	top_bar_label.text = "海边小屋 · 晴   [Esc] 菜单"
	top_bar_panel.add_child(top_bar_label)
	add_child(top_bar_panel)

	# 4. Contextual Interaction Prompt (below center crosshair)
	prompt_panel = PanelContainer.new()
	prompt_panel.add_theme_stylebox_override("panel", soft_pill)
	prompt_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_panel.offset_left = -300; prompt_panel.offset_right = 300
	prompt_panel.offset_top = -72; prompt_panel.offset_bottom = -30
	prompt_panel.visible = false
	prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_label = Label.new()
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(prompt_label, 16, Color(0.99, 0.97, 0.91))
	prompt_panel.add_child(prompt_label)
	add_child(prompt_panel)

	# 5. Soft Toast Banner (top-center)
	toast_panel = PanelContainer.new()
	toast_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.11, 0.22, 0.24, 0.92), Color(0.65, 0.85, 0.82, 0.45), 14, 18, 9))
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -310; toast_panel.offset_right = 310
	toast_panel.offset_top = 24; toast_panel.offset_bottom = 66
	toast_panel.visible = false
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_label = Label.new()
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(toast_label, 15, Color(0.96, 0.99, 0.96))
	toast_panel.add_child(toast_label)
	add_child(toast_panel)

	# 6. Inventory & Owned Placement Panel (I / Tab)
	inv_panel = PanelContainer.new()
	inv_panel.add_theme_stylebox_override("panel", dark_card)
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.offset_left = -280; inv_panel.offset_right = 280
	inv_panel.offset_top = -235; inv_panel.offset_bottom = 235
	inv_panel.visible = false
	var ivb = VBoxContainer.new(); ivb.add_theme_constant_override("separation", 10)
	inv_panel.add_child(ivb)

	var ihdr = HBoxContainer.new()
	var ititle = Label.new(); ititle.text = "海边随身背包"; ititle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(ititle, 19, Color(0.98, 0.95, 0.86))
	ihdr.add_child(ititle)
	var journal := Button.new()
	journal.text = "潜海手记 [J]"
	_style_btn(journal, 14)
	journal.pressed.connect(func(): journal_requested.emit())
	ihdr.add_child(journal)
	var iclose = Button.new(); iclose.text = "关闭 [Esc]"; _style_btn(iclose, 14)
	iclose.pressed.connect(close_all_panels)
	ihdr.add_child(iclose)
	ivb.add_child(ihdr)

	inv_res_label = Label.new(); inv_res_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(inv_res_label, 14, Color(0.86, 0.93, 0.92))
	ivb.add_child(inv_res_label)
	ivb.add_child(HSeparator.new())

	inv_place_title = Label.new()
	inv_place_title.text = "已拥有的家居物品（选择后对准地面/桌面按 E 摆放 · Q 旋转 · Z 收回）："
	_style_label(inv_place_title, 14, Color(0.92, 0.90, 0.84))
	ivb.add_child(inv_place_title)

	inv_items_box = VBoxContainer.new(); inv_items_box.add_theme_constant_override("separation", 8)
	inv_items_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if inventory.items_def.has("g31_oak_chair"):
		inv_items_scroll = _scroll_list(ivb, inv_items_box, 214)
	else:
		ivb.add_child(inv_items_box)
	_build_boat_cargo(ivb)

	var iact = HBoxContainer.new(); iact.add_theme_constant_override("separation", 10)
	var b_save = Button.new(); b_save.text = "保存进度 [F5]"; _style_btn(b_save, 14)
	b_save.pressed.connect(func(): save_game_requested.emit())
	var b_load = Button.new(); b_load.text = "读取上次存档 [F9]"; _style_btn(b_load, 14)
	b_load.pressed.connect(func(): load_game_requested.emit())
	iact.add_child(b_save); iact.add_child(b_load)
	ivb.add_child(iact)
	add_child(inv_panel)

	# 7. Seaside Grocery Exchange Counter Panel
	shop_panel = PanelContainer.new()
	shop_panel.add_theme_stylebox_override("panel", dark_card)
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.offset_left = -310; shop_panel.offset_right = 310
	shop_panel.offset_top = -245; shop_panel.offset_bottom = 245
	shop_panel.visible = false
	var svb = VBoxContainer.new(); svb.add_theme_constant_override("separation", 10)
	shop_panel.add_child(svb)

	var shdr = HBoxContainer.new()
	var stitle = Label.new(); stitle.text = "海边杂货铺 · 拾物等价兑换柜台"; stitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(stitle, 19, Color(0.98, 0.95, 0.86))
	shdr.add_child(stitle)
	var sclose = Button.new(); sclose.text = "离开柜台 [Esc]"; _style_btn(sclose, 14)
	sclose.pressed.connect(close_all_panels)
	shdr.add_child(sclose)
	svb.add_child(shdr)

	shop_res_label = Label.new(); shop_res_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(shop_res_label, 14, Color(0.84, 0.94, 0.92))
	svb.add_child(shop_res_label)
	var srule = Label.new()
	srule.text = "兑换规则：等价精确凑齐对应贝壳值即可兑换（扇贝/海玻璃=1，海螺=2），面额凑不齐绝不多扣。"
	srule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(srule, 13, Color(0.80, 0.84, 0.82))
	svb.add_child(srule)
	svb.add_child(HSeparator.new())

	shop_offers_box = VBoxContainer.new(); shop_offers_box.add_theme_constant_override("separation", 8)
	shop_offers_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if inventory.items_def.has("g31_oak_chair"):
		_scroll_list(svb, shop_offers_box, 352)
	else:
		svb.add_child(shop_offers_box)
	add_child(shop_panel)

	# 8. Formal Product Pause / Main Menu Panel (Esc)
	menu_panel = PanelContainer.new()
	menu_panel.add_theme_stylebox_override("panel", dark_card)
	menu_panel.set_anchors_preset(Control.PRESET_CENTER)
	menu_panel.offset_left = -285; menu_panel.offset_right = 285
	menu_panel.offset_top = -270; menu_panel.offset_bottom = 270
	menu_panel.visible = false
	var mvb = VBoxContainer.new(); mvb.add_theme_constant_override("separation", 10)
	menu_panel.add_child(mvb)

	var mtitle = Label.new(); mtitle.text = "海下拾光 · 海边小屋"; mtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(mtitle, 22, Color(0.99, 0.96, 0.88))
	mvb.add_child(mtitle)

	var msub = Label.new(); msub.text = "没有任务打卡，按自己的节奏看海、赶海、布置小屋、陪猫听雨。"
	msub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(msub, 13, Color(0.80, 0.86, 0.86))
	mvb.add_child(msub)
	mvb.add_child(HSeparator.new())

	var btn_resume = Button.new(); btn_resume.text = "继续海边生活 [Esc]"; _style_btn(btn_resume, 15)
	btn_resume.pressed.connect(close_all_panels)
	mvb.add_child(btn_resume)

	var row_save = HBoxContainer.new(); row_save.add_theme_constant_override("separation", 8)
	var btn_msave = Button.new(); btn_msave.text = "保存进度"; btn_msave.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _style_btn(btn_msave, 14)
	btn_msave.pressed.connect(func(): save_game_requested.emit())
	menu_continue_btn = Button.new(); menu_continue_btn.text = "读取存档"; menu_continue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _style_btn(menu_continue_btn, 14)
	menu_continue_btn.disabled = not _has_save
	menu_continue_btn.pressed.connect(func(): load_game_requested.emit())
	var btn_new = Button.new(); btn_new.text = "开始新体验"; btn_new.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _style_btn(btn_new, 14)
	btn_new.pressed.connect(func(): new_game_requested.emit())
	row_save.add_child(btn_msave); row_save.add_child(menu_continue_btn); row_save.add_child(btn_new)
	mvb.add_child(row_save)

	mvb.add_child(HSeparator.new())

	# Settings: Quality, Volume, Mute, Onboarding Guide Toggle
	var row_q = HBoxContainer.new(); row_q.add_theme_constant_override("separation", 10)
	var qlbl = Label.new(); qlbl.text = "画面档位："; _style_label(qlbl, 14)
	var quality_group := ButtonGroup.new()
	row_q.add_child(qlbl)
	var tier_labels := {"low":"省电", "medium":"平衡", "high":"高画质"}
	for tier: String in tier_labels:
		var button := Button.new()
		button.text = tier_labels[tier]
		button.toggle_mode = true
		button.button_group = quality_group
		_style_btn(button, 14)
		button.pressed.connect(func(): quality_changed.emit(tier))
		quality_buttons[tier] = button
		row_q.add_child(button)
	mvb.add_child(row_q)
	upsampling_setting = CheckButton.new()
	upsampling_setting.hide()
	_style_btn(upsampling_setting, 14)
	upsampling_setting.toggled.connect(func(enabled: bool): upsampling_changed.emit(enabled))
	mvb.add_child(upsampling_setting)
	set_quality_display(initial_quality)

	var row_v = HBoxContainer.new(); row_v.add_theme_constant_override("separation", 10)
	var vlbl = Label.new(); vlbl.text = "环境音量："; _style_label(vlbl, 14)
	settings_vol_slider = HSlider.new(); settings_vol_slider.min_value = 0.0; settings_vol_slider.max_value = 1.0; settings_vol_slider.step = 0.05
	settings_vol_slider.value = initial_vol; settings_vol_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_vol_slider.value_changed.connect(func(val: float): volume_changed.emit(val, settings_mute_chk.button_pressed))
	settings_mute_chk = CheckBox.new(); settings_mute_chk.text = "静音"; settings_mute_chk.button_pressed = initial_muted
	settings_mute_chk.toggled.connect(func(m: bool): volume_changed.emit(settings_vol_slider.value, m))
	row_v.add_child(vlbl); row_v.add_child(settings_vol_slider); row_v.add_child(settings_mute_chk)
	mvb.add_child(row_v)

	var help_button := Button.new()
	help_button.text = "操作指引"
	_style_btn(help_button, 14)
	mvb.add_child(help_button)
	help_text = Label.new()
	help_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_label(help_text, 14, Color(0.85, 0.90, 0.89))
	help_text.text = ("WASD 行走或游泳 · Shift 慢跑 · 鼠标环视\n"
		+ "Ctrl 下潜 · 空格上浮 · N 切换水肺 · Y 面镜边\n"
		+ "E 互动/拾取/骑车(院侧) · B 车铃 · I 背包 · J 手记\n"
		+ "G 移动家居 · Q 旋转 · Z 收回 · F5 保存 · F9 读取\n"
		+ "R 天气 · H 壁炉 · C 落座 · F 手电 · Esc 菜单")
	help_text.hide()
	help_button.pressed.connect(func(): help_text.visible = not help_text.visible)
	mvb.add_child(help_text)

	menu_status_label = Label.new(); menu_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(menu_status_label, 13, Color(0.75, 0.90, 0.85))
	mvb.add_child(menu_status_label)

	var btn_quit = Button.new(); btn_quit.text = "退出游戏"; _style_btn(btn_quit, 14)
	btn_quit.pressed.connect(func(): quit_game_requested.emit())
	mvb.add_child(btn_quit)
	add_child(menu_panel)

func enable_upsampling_setting(enabled: bool, scale: float) -> void:
	upsampling_setting.text = "FSR 2 上采样（实验 · 3D %d%%）" % roundi(scale * 100.0)
	upsampling_setting.tooltip_text = "仅在平衡档生效，应用于本次运行。界面保持完整分辨率。"
	upsampling_setting.set_pressed_no_signal(enabled)
	upsampling_setting.show()

func set_quality_display(tier: String) -> void:
	upsampling_setting.disabled = tier != "medium"
	if quality_buttons.has(tier):
		quality_buttons[tier].set_pressed_no_signal(true)

func is_dialogue_open() -> bool:
	return dialogue_panel != null and dialogue_panel.visible

## G32 adds a read-only daily-context line. Existing four-argument callers are unchanged.
func present_dialogue(speaker: String, line: String, labels: Array[String], callbacks: Array[Callable], context: String = "") -> void:
	if dialogue_panel == null:
		dialogue_panel = PanelContainer.new()
		dialogue_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07,0.11,0.14,0.96), Color(0.54,0.65,0.66,0.65),12,22,15))
		add_child(dialogue_panel)
		dialogue_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		dialogue_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
		dialogue_panel.offset_left = -300
		dialogue_panel.offset_right = 300
		dialogue_panel.offset_bottom = -44
		var content := VBoxContainer.new()
		content.add_theme_constant_override("separation", 8)
		dialogue_panel.add_child(content)
		dialogue_name = Label.new()
		_style_label(dialogue_name, 19, Color(0.98,0.89,0.70))
		content.add_child(dialogue_name)
		dialogue_context = Label.new()
		_style_label(dialogue_context, 14, Color(0.72, 0.82, 0.82))
		dialogue_context.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(dialogue_context)
		dialogue_text = Label.new()
		_style_label(dialogue_text, 17)
		dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		content.add_child(dialogue_text)
		dialogue_choices = VBoxContainer.new()
		content.add_child(dialogue_choices)
	dialogue_name.text = speaker
	dialogue_context.text = context
	dialogue_context.visible = not context.is_empty()
	dialogue_text.text = line
	for existing in dialogue_choices.get_children():
		dialogue_choices.remove_child(existing)
		existing.queue_free()
	for index in labels.size():
		var option := Button.new()
		option.text = labels[index]
		option.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style_btn(option, 15)
		option.pressed.connect(callbacks[index])
		dialogue_choices.add_child(option)
	dialogue_panel.show()
	if dialogue_choices.get_child_count() > 0:
		dialogue_choices.get_child(0).grab_focus()
	panel_visibility_changed.emit(true)

func set_has_save(has_s: bool) -> void:
	_has_save = has_s
	if menu_continue_btn != null:
		menu_continue_btn.disabled = not has_s

func update_top_status(world_name: String, weather: String) -> void:
	if top_bar_label == null:
		return
	var place: String = {"town": "海边街区", "cottage": "海边小屋", "grocery": "海边杂货铺", "cafe": "海边咖啡馆", "coexist": "海边街区"}.get(world_name, "海边")
	var conditions: String = {"day": "晴", "overcast": "阴雨", "night": "雨夜"}.get(weather, "")
	top_bar_label.text = "%s · %s   [Esc] 菜单" % [place, conditions]

func set_prompt(text: String) -> void:
	if prompt_panel == null: return
	if text == "" or any_panel_open():
		prompt_panel.visible = false
	else:
		prompt_label.text = text
		prompt_panel.visible = true

func show_toast(text: String, duration: float = 3.2) -> void:
	if toast_panel == null or text == "": return
	toast_label.text = text
	toast_panel.visible = not any_panel_open()
	toast_timer = duration
	if menu_status_label != null and menu_panel.visible:
		menu_status_label.text = text

func is_pause_menu_open() -> bool:
	return menu_panel != null and menu_panel.visible

func _clear_journal() -> void:
	if is_instance_valid(journal_panel):
		journal_panel.hide()
		journal_panel.queue_free()
		journal_panel = null

func _entry(parent: Control, caption: String, size_px: int, tint: Color) -> Label:
	var line := Label.new()
	line.text = caption
	_style_label(line, size_px, tint)
	parent.add_child(line)
	return line

func toggle_journal(data: Dictionary) -> void:
	if is_instance_valid(journal_panel):
		close_all_panels()
		return
	inv_panel.hide()
	menu_panel.hide()
	shop_panel.hide()
	journal_panel = PanelContainer.new()
	journal_panel.add_theme_stylebox_override("panel", _make_panel_style(Color("#12272df5"), Color("#739c9966"), 14, 28, 22))
	journal_panel.set_anchors_preset(Control.PRESET_CENTER)
	journal_panel.offset_left = -250
	journal_panel.offset_right = 250
	journal_panel.offset_top = -200
	journal_panel.offset_bottom = 200
	add_child(journal_panel)
	var ink := Color("#fff1ce")
	var sea := Color("#9edbd1")
	var quiet := Color("#bdcecd")
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	journal_panel.add_child(page)
	var header := HBoxContainer.new()
	page.add_child(header)
	_entry(header, "潜海手记", 23, ink).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var close := Button.new()
	close.text = "合上 [J / Esc]"
	_style_btn(close, 14)
	close.pressed.connect(close_all_panels)
	header.add_child(close)
	page.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation", 10)
	scroll.add_child(entries)
	_entry(entries, "沿途发现", 16, sea)
	if data.sites.is_empty():
		_entry(entries, "下次潜水时，看看礁石后面有什么。", 16, quiet)
	for site in data.sites:
		_entry(entries, site, 18, ink)
	entries.add_child(HSeparator.new())
	_entry(entries, "水下渔获    ·    累计 %d 件" % data.total, 16, sea)
	if data.counts.is_empty():
		_entry(entries, "还没有带回渔获。", 16, quiet)
	for item in data.counts:
		var row := HBoxContainer.new()
		entries.add_child(row)
		_entry(row, inventory.get_def(item).name, 18, ink).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_entry(row, "× %d" % data.counts[item], 17, quiet)
	_entry(page, "兑换后仍保留记录。旧存档只计入有记录的采获。", 14, quiet)
	panel_visibility_changed.emit(true)

func any_panel_open() -> bool:
	return is_instance_valid(journal_panel) or (inv_panel != null and inv_panel.visible) or (shop_panel != null and shop_panel.visible) or (menu_panel != null and menu_panel.visible) or is_dialogue_open()

func close_all_panels() -> void:
	_clear_journal()
	if is_dialogue_open():
		dialogue_panel.hide()
		dialogue_closed.emit()
	if inv_panel: inv_panel.visible = false
	if shop_panel: shop_panel.visible = false
	if menu_panel: menu_panel.visible = false
	panel_visibility_changed.emit(false)

func toggle_menu() -> void:
	_clear_journal()
	if menu_panel.visible:
		close_all_panels()
	else:
		if inv_panel: inv_panel.visible = false
		if shop_panel: shop_panel.visible = false
		menu_panel.visible = true
		panel_visibility_changed.emit(true)

func open_menu(welcome_msg: String = "") -> void:
	_clear_journal()
	if inv_panel: inv_panel.visible = false
	if shop_panel: shop_panel.visible = false
	menu_panel.visible = true
	if welcome_msg != "" and menu_status_label != null:
		menu_status_label.text = welcome_msg
	panel_visibility_changed.emit(true)

func toggle_inventory() -> void:
	_clear_journal()
	if inv_panel.visible:
		close_all_panels()
	else:
		if shop_panel: shop_panel.visible = false
		if menu_panel: menu_panel.visible = false
		refresh_inventory_ui()
		inv_panel.visible = true
		panel_visibility_changed.emit(true)

func open_shop() -> void:
	_clear_journal()
	if inv_panel: inv_panel.visible = false
	if menu_panel: menu_panel.visible = false
	refresh_shop_ui()
	shop_panel.visible = true
	panel_visibility_changed.emit(true)

func _format_resource_line() -> String:
	var parts: Array = []
	for r in inventory.get_resource_items():
		if int(r["count"]) == 0:
			continue
		var d: Dictionary = r["def"]
		parts.append("%s ×%d(值%d)" % [str(d.get("name", r["item_id"])), int(r["count"]), int(d.get("shellValue", 1))])
	if parts.is_empty():
		return "背包暂无可兑换资源"
	return "背包资源（总贝壳值 %d）：" % inventory.get_total_shell_value() + "  |  ".join(parts)

func _build_boat_cargo(parent: VBoxContainer) -> void:
	cargo_box = VBoxContainer.new()
	cargo_box.hide()
	cargo_box.add_theme_constant_override("separation", 8)
	parent.add_child(cargo_box)
	cargo_title = Label.new()
	_style_label(cargo_title)
	cargo_box.add_child(cargo_title)
	cargo_pick = OptionButton.new()
	_style_btn(cargo_pick)
	if cjk_font != null:
		cargo_pick.get_popup().add_theme_font_override("font", cjk_font)
	cargo_pick.item_selected.connect(func(_index: int): _refresh_cargo_buttons())
	cargo_box.add_child(cargo_pick)
	var actions := HBoxContainer.new()
	cargo_box.add_child(actions)
	cargo_put = Button.new()
	cargo_put.text = "存入 1 件"
	cargo_take = Button.new()
	cargo_take.text = "取回 1 件"
	for button in [cargo_put, cargo_take]:
		_style_btn(button)
		actions.add_child(button)
	cargo_put.pressed.connect(func(): cargo_transfer_requested.emit(_cargo_selection(), true))
	cargo_take.pressed.connect(func(): cargo_transfer_requested.emit(_cargo_selection(), false))

func set_boat_cargo(contents: Dictionary, count: int, capacity: int) -> void:
	_cargo_contents = contents.duplicate()
	_cargo_count = count
	_cargo_capacity = capacity

func _cargo_selection() -> String:
	return str(cargo_pick.get_selected_metadata()) if cargo_pick.selected >= 0 else ""

func _refresh_cargo_buttons() -> void:
	var selected := _cargo_selection()
	cargo_put.disabled = selected.is_empty() or _cargo_count >= _cargo_capacity or inventory.get_count(selected) == 0
	cargo_take.disabled = selected.is_empty() or int(_cargo_contents.get(selected, 0)) == 0

func _refresh_cargo_ui() -> void:
	var selected := _cargo_selection()
	cargo_title.text = "小艇货仓  %d / %d 件" % [_cargo_count, _cargo_capacity]
	cargo_pick.clear()
	var matching_index := 0
	for resource in inventory.get_resource_items():
		var item: String = resource.item_id
		var bag_count: int = resource.count
		var cargo_count := int(_cargo_contents.get(item, 0))
		if bag_count > 0 or cargo_count > 0:
			var index := cargo_pick.item_count
			cargo_pick.add_item("%s   背包 %d · 货仓 %d" % [str(resource.def.name), bag_count, cargo_count])
			cargo_pick.set_item_metadata(index, item)
			if item == selected:
				matching_index = index
	if cargo_pick.item_count == 0:
		cargo_pick.add_item("背包和货仓暂无可转移资源")
		cargo_pick.set_item_metadata(0, "")
	cargo_pick.select(matching_index)
	_refresh_cargo_buttons()


func _scroll_list(parent: VBoxContainer, rows: VBoxContainer, height: int) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = height
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	scroll.add_child(rows)
	return scroll

func refresh_inventory_ui() -> void:
	if inventory == null or inv_res_label == null: return
	inv_res_label.text = _format_resource_line()
	cargo_box.visible = _cargo_capacity > 0
	inv_place_title.visible = not cargo_box.visible
	inv_items_box.visible = not cargo_box.visible
	if inv_items_scroll != null:
		inv_items_scroll.visible = not cargo_box.visible
	if cargo_box.visible:
		_refresh_cargo_ui()
		return
	for c in inv_items_box.get_children():
		inv_items_box.remove_child(c); c.queue_free()
	var placeables = inventory.get_placeable_inventory_items(true)
	if placeables.is_empty():
		var empty_lbl = Label.new()
		empty_lbl.text = "暂无已兑换的家居物品。可先到海滩拾贝或潜游捕捞，再沿路牌前往海边杂货铺兑换。"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(empty_lbl, 14, Color(0.76, 0.80, 0.80))
		inv_items_box.add_child(empty_lbl)
		return
	for p in placeables:
		var d: Dictionary = p["def"]
		var iid = str(p["item_id"])
		var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
		var lbl = Label.new()
		lbl.text = "%s ×%d  (%s)" % [str(d.get("name", iid)), int(p["count"]), str(d.get("description", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(lbl, 14, Color(0.95, 0.94, 0.90))
		row.add_child(lbl)
		if d.get("use") in ["read", "drink"]:
			var use_button := Button.new()
			use_button.text = "阅读" if d.use == "read" else "饮用"
			_style_btn(use_button, 14)
			use_button.pressed.connect(func():
				close_all_panels()
				home_item_use_requested.emit(iid)
			)
			row.add_child(use_button)
		if d.get("placeable", false):
			var place_button := Button.new()
			place_button.text = "选择摆放"
			_style_btn(place_button, 14)
			place_button.pressed.connect(func():
				close_all_panels()
				place_item_requested.emit(iid)
			)
			row.add_child(place_button)
		inv_items_box.add_child(row)

func refresh_shop_ui() -> void:
	if inventory == null or shop_res_label == null: return
	shop_res_label.text = _format_resource_line()
	for c in shop_offers_box.get_children():
		shop_offers_box.remove_child(c); c.queue_free()
	for o in inventory.grocery_offers:
		var oid = str(o["offer_id"])
		var cost = int(o["cost_shell_value"])
		var rid = str(o["reward_item_id"])
		var rdef = inventory.get_def(rid)
		var sol = inventory.solve_exact_payment(cost)
		var can_exact = bool(sol.get("ok", false))
		var row = HBoxContainer.new(); row.add_theme_constant_override("separation", 8)
		var lbl = Label.new()
		lbl.text = "%s — 需 %d 贝壳值\n%s" % [str(o.get("label", rid)), cost, str(rdef.get("description", ""))]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_style_label(lbl, 14, Color(0.95, 0.94, 0.90))
		row.add_child(lbl)
		var btn = Button.new()
		btn.set_meta("offer_id", oid)
		if can_exact:
			btn.text = "兑换 (%d值)" % cost
		elif inventory.get_total_shell_value() >= cost:
			btn.text = "需零钱凑%d" % cost
		else:
			btn.text = "拾物不足"
		_style_btn(btn, 14)
		btn.pressed.connect(func(): trade_offer_requested.emit(oid))
		row.add_child(btn)
		shop_offers_box.add_child(row)

func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
	if toast_panel != null:
		toast_panel.visible = toast_timer > 0.0 and not any_panel_open()
	if any_panel_open():
		prompt_panel.hide()
		crosshair_dot.hide()
	else:
		crosshair_dot.show()
