extends Control
## 《墨劫》V8 极简水墨标题页 + 3 槽位存档选择页（100% 手柄/键鼠操作）：
## - 主菜单仅保留 3 个克制水墨按钮：开始 / 设置 / 退出（移除独立「继续」）；
## - 宣纸微黄「墨 劫」+ 淡墨晕 + 朱砂小方印；按钮为半透明水墨笔刷横条 + 选中飞白金边/暖琥珀微光 + 轻柔缩放；
## - 背景叠加呼吸暗角、斜落细雨与灯笼微光晃动；
## - 点击「开始」淡入 3 槽位存档选择页：有档显示章节·房间/等级/难度/时长/保存时间（A 进入，X/Y 二次确认删档）；
##   空槽显示淡雅虚框「空灯 · 点击启程」（A 新建存档自 pro_01 开局）；B/Esc 平滑返回主菜单并恢复焦点至开始。

@onready var btn_start: Button = $CenterMenu/VBox/BtnStart
@onready var btn_settings: Button = $CenterMenu/VBox/BtnSettings
@onready var btn_quit: Button = $CenterMenu/VBox/BtnQuit
@onready var settings_backdrop: ColorRect = $SettingsBackdrop
@onready var master_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowMaster/SliderMaster
@onready var bgm_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowBgm/SliderBgm
@onready var sfx_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowSfx/SliderSfx
@onready var btn_close_settings: Button = $SettingsBackdrop/Center/Panel/VBox/BtnClose
@onready var center_menu: CenterContainer = $CenterMenu
@onready var title_block: VBoxContainer = $TitleBlock
@onready var title_label: Label = $TitleBlock/TitleLabel
@onready var sub_label: Label = $TitleBlock/SubLabel

var _difficulty_btns: Dictionary = {}
var _difficulty_desc: Label = null
var _settings_vbox: VBoxContainer = null
var _settings_tab: String = "basic"
var _settings_tab_buttons: Dictionary = {}
var _basic_controls: Array[Control] = []
var _keybind_panel: KeybindSettingsPanel = null
var _settings_panel_node: Control = null

# 3 槽位存档选择页
var _slots_page: Control = null
var _slot_cards: Array[Button] = []
var _slot_titles: Dictionary = {}
var _slot_bodies: Dictionary = {}
var _slot_hints: Dictionary = {}
var _slot_page_open: bool = false
var _slots_status: Label = null
var _confirm_overlay: Control = null
var _confirm_label: Label = null
var _btn_confirm_yes: Button = null
var _btn_confirm_no: Button = null
var _pending_delete_slot: int = 0
var _focused_slot: int = 1
var _anim_time: float = 0.0
var auto_navigate_on_slot_press: bool = true
# V9.8 开局入口锁 + 即时加载过渡（点击当帧即显示，防连点重复启动）
var _startup_in_progress: bool = false
var _startup_click_ticks_msec: int = 0
var _startup_entry_count: int = 0


class TitleAtmosphere extends Control:
	var t: float = 0.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_process(true)

	func _process(delta: float) -> void:
		t += delta
		queue_redraw()

	func _draw() -> void:
		var w: float = maxf(480.0, size.x if size.x > 1.0 else 480.0)
		var h: float = maxf(270.0, size.y if size.y > 1.0 else 270.0)
		var breath: float = 0.5 + 0.5 * sin(t * 1.15)
		# 1. 柔和呼吸暗角
		for i in range(12):
			var k: float = float(i) / 11.0
			var inset: float = k * 44.0
			var a: float = (1.0 - k) * (0.035 + 0.020 * breath)
			draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0), Color(0.015, 0.020, 0.028, a), false, 2.0)
		# 2. 斜落细雨丝
		for i in range(30):
			var seed_x: float = fmod(float(i) * 67.31, w + 40.0) - 20.0
			var speed: float = 120.0 + float((i * 13) % 70)
			var y: float = fmod(float(i) * 41.7 + t * speed, h + 36.0) - 18.0
			var x: float = seed_x - y * 0.22
			if x < -12.0:
				x += w + 40.0
			var alpha: float = 0.08 + 0.05 * absf(sin(t * 1.7 + float(i)))
			draw_line(Vector2(x, y), Vector2(x - 7.0, y + 22.0), Color(0.72, 0.82, 0.86, alpha), 1.0)
		# 3. 荒灯亭灯笼微光晃动
		for lp in [Vector2(72.0, 196.0), Vector2(410.0, 176.0)]:
			var flick: float = 0.76 + 0.24 * sin(t * 2.3 + lp.x * 0.05)
			draw_circle(lp, 34.0 * flick, Color(0.96, 0.72, 0.38, 0.045))
			draw_circle(lp, 22.0 * flick, Color(1.0, 0.78, 0.44, 0.075))
			draw_circle(lp, 10.0 * flick, Color(1.0, 0.84, 0.52, 0.15))
			draw_circle(lp, 4.0, Color(1.0, 0.90, 0.64, 0.62))
		# 4. 标题淡墨晕 + 「劫」旁朱砂小方印（位于标题右侧，压住韵脚）
		draw_circle(Vector2(w * 0.5, 66.0), 62.0, Color(0.020, 0.028, 0.036, 0.10))
		draw_circle(Vector2(w * 0.5, 66.0), 42.0, Color(0.020, 0.028, 0.036, 0.09))
		var seal_rect: Rect2 = Rect2(w * 0.5 + 55.0, 62.0, 13.0, 13.0)
		draw_rect(seal_rect, Color(0.68, 0.15, 0.12, 0.95), true)
		draw_rect(seal_rect.grow(-1.0), Color(0.94, 0.82, 0.64, 0.50), false, 1.0)
		var f: Font = ThemeDB.fallback_font
		if f != null:
			draw_string(f, seal_rect.position + Vector2(2.0, 10.0), "劫", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.97, 0.88, 0.72, 0.96))


func _ready() -> void:
	AudioManager.play_bgm("camp")
	settings_backdrop.visible = false
	_settings_vbox = settings_backdrop.get_node("Center/Panel/VBox") as VBoxContainer
	var hdr: Label = settings_backdrop.get_node_or_null("Center/Panel/VBox/Header") as Label
	if hdr != null:
		hdr.text = "设 置 · 难度 / 音 量 / 按 键"
	var panel_node: Control = settings_backdrop.get_node("Center/Panel") as Control
	if panel_node != null:
		panel_node.custom_minimum_size = Vector2(228.0, 186.0)
		UiThemeFactory.apply_panel(panel_node as Control, "panel")

	var atmo: TitleAtmosphere = TitleAtmosphere.new()
	atmo.name = "TitleAtmosphere"
	add_child(atmo)
	move_child(atmo, 1)
	_style_title()
	_style_ink_button(btn_start)
	_style_ink_button(btn_settings)
	_style_ink_button(btn_quit)

	btn_start.pressed.connect(_on_start_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_quit.pressed.connect(_on_quit_pressed)
	btn_close_settings.pressed.connect(_on_close_settings)

	master_slider.focus_mode = Control.FOCUS_ALL
	bgm_slider.focus_mode = Control.FOCUS_ALL
	sfx_slider.focus_mode = Control.FOCUS_ALL
	btn_close_settings.focus_mode = Control.FOCUS_ALL
	master_slider.value = AudioManager.master_volume
	bgm_slider.value = AudioManager.bgm_volume
	sfx_slider.value = AudioManager.sfx_volume
	master_slider.value_changed.connect(_on_volume_changed)
	bgm_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)

	_build_difficulty_selector()
	_build_settings_tabs()
	_build_save_slots_page()
	UiThemeFactory.apply_buttons_recursive(settings_backdrop, "tab")
	UiThemeFactory.apply_buttons_recursive(_slots_page, "normal")
	GameState.difficulty_changed.connect(_refresh_difficulty_selector)
	if not GameState.save_slots_changed.is_connected(_on_save_slots_changed):
		GameState.save_slots_changed.connect(_on_save_slots_changed)
	_refresh_difficulty_selector(GameState.difficulty_id)
	btn_start.grab_focus()
	set_process(true)
	# V9.8 标题页就绪即后台线程预载关卡场景与脚本（用户读标题/选槽位期间完成，点击开局零卡顿）
	SceneRouter.prewarm_gameplay_scenes()


func _style_title() -> void:
	UiThemeFactory.apply_title(title_label)
	if title_label != null:
		title_label.add_theme_color_override("font_color", Color(0.93, 0.87, 0.70, 1.0))
		title_label.add_theme_color_override("font_outline_color", Color(0.035, 0.045, 0.055, 0.32))
		title_label.add_theme_constant_override("outline_size", 1)
		title_label.add_theme_font_size_override("font_size", 34)
	if sub_label != null:
		sub_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.78, 0.88))


func _make_ink_brush_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 10.0
	sb.content_margin_right = 10.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb


func _style_ink_button(btn: Button) -> void:
	if btn == null:
		return
	UiThemeFactory.apply_button(btn, "title")
	btn.add_theme_font_size_override("font_size", 11)
	# 选中时两侧细小飞白金边 / 暖琥珀微光
	var left_edge: ColorRect = ColorRect.new()
	left_edge.name = "FocusEdgeLeft"
	left_edge.color = Color(0.98, 0.92, 0.74, 0.95)
	left_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_edge.anchor_left = 0.0
	left_edge.anchor_right = 0.0
	left_edge.anchor_top = 0.5
	left_edge.anchor_bottom = 0.5
	left_edge.offset_left = 2.0
	left_edge.offset_right = 4.0
	left_edge.offset_top = -7.0
	left_edge.offset_bottom = 7.0
	left_edge.visible = false
	btn.add_child(left_edge)
	var right_edge: ColorRect = ColorRect.new()
	right_edge.name = "FocusEdgeRight"
	right_edge.color = Color(0.92, 0.76, 0.50, 0.88)
	right_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_edge.anchor_left = 1.0
	right_edge.anchor_right = 1.0
	right_edge.anchor_top = 0.5
	right_edge.anchor_bottom = 0.5
	right_edge.offset_left = -4.0
	right_edge.offset_right = -2.0
	right_edge.offset_top = -7.0
	right_edge.offset_bottom = 7.0
	right_edge.visible = false
	btn.add_child(right_edge)
	btn.focus_entered.connect(func() -> void:
		left_edge.visible = true
		right_edge.visible = true
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween()
		tw.set_parallel(true)
		tw.tween_property(btn, "scale", Vector2(1.06, 1.06), 0.10).set_trans(Tween.TRANS_SINE)
		AudioManager.play_sfx("ui_click", 0.04, -8.0)
	)
	btn.focus_exited.connect(func() -> void:
		left_edge.visible = false
		right_edge.visible = false
		var tw2: Tween = btn.create_tween()
		tw2.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.10).set_trans(Tween.TRANS_SINE)
	)


func _build_settings_tabs() -> void:
	if _settings_vbox == null:
		return
	_settings_panel_node = settings_backdrop.get_node_or_null("Center/Panel") as Control
	_basic_controls.clear()
	for c in _settings_vbox.get_children():
		if c is Control and str(c.name) != "Header" and str(c.name) != "SettingsTabs":
			_basic_controls.append(c as Control)
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "SettingsTabs"
	tab_row.add_theme_constant_override("separation", 5)
	_settings_vbox.add_child(tab_row)
	_settings_vbox.move_child(tab_row, 1)
	_settings_tab_buttons.clear()
	for pair in [["basic", "基础设置"], ["keybind", "按键设置"]]:
		var tid: String = str(pair[0])
		var tbtn: Button = Button.new()
		tbtn.name = "SettingsTab_%s" % tid
		tbtn.text = str(pair[1])
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0.0, 18.0)
		tbtn.add_theme_font_size_override("font_size", 8)
		tbtn.focus_mode = Control.FOCUS_ALL
		var captured: String = tid
		tbtn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", 0.04)
			set_settings_tab(captured)
		)
		tab_row.add_child(tbtn)
		_settings_tab_buttons[tid] = tbtn
	_keybind_panel = KeybindSettingsPanel.new()
	_keybind_panel.name = "TitleKeybindPanel"
	_keybind_panel.visible = false
	_keybind_panel.closed_requested.connect(func() -> void: set_settings_tab("basic"))
	_settings_vbox.add_child(_keybind_panel)
	_apply_settings_tab()


func get_settings_tab() -> String:
	return _settings_tab


func is_keybind_tab_active() -> bool:
	return _settings_tab == "keybind"


func get_keybind_panel() -> KeybindSettingsPanel:
	return _keybind_panel


func set_settings_tab(tab: String) -> void:
	if tab != "keybind":
		tab = "basic"
	if InputConfigSystem.is_listening() and tab != _settings_tab:
		InputConfigSystem.cancel_listen()
	_settings_tab = tab
	_apply_settings_tab()
	if not settings_backdrop.visible:
		return
	if tab == "keybind" and _keybind_panel != null:
		UiThemeFactory.apply_buttons_recursive(_keybind_panel, "tab")
		_keybind_panel.focus_first_binding.call_deferred()
	else:
		btn_close_settings.grab_focus.call_deferred()


func cycle_settings_tab(dir: int) -> void:
	if InputConfigSystem.is_listening():
		return
	AudioManager.play_sfx("ui_click", 0.04)
	set_settings_tab("keybind" if _settings_tab == "basic" else "basic")


func _apply_settings_tab() -> void:
	var show_basic: bool = (_settings_tab == "basic")
	for c in _basic_controls:
		if c != null and is_instance_valid(c):
			c.visible = show_basic
	if _keybind_panel != null and is_instance_valid(_keybind_panel):
		_keybind_panel.visible = not show_basic
	if _settings_panel_node != null:
		_settings_panel_node.custom_minimum_size = Vector2(228.0, 186.0) if show_basic else Vector2(466.0, 250.0)
	for tid in _settings_tab_buttons.keys():
		var btn: Button = _settings_tab_buttons[tid] as Button
		if btn == null:
			continue
		var active: bool = str(tid) == _settings_tab
		btn.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42, 1.0) if active else Color(0.74, 0.78, 0.80, 0.92))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.86, 0.88, 0.90, 0.90)


func _build_difficulty_selector() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DifficultySection"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.78)
	sb.border_color = Color(0.44, 0.37, 0.27, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 3.0
	panel.add_theme_stylebox_override("panel", sb)
	if _settings_vbox != null:
		_settings_vbox.add_child(panel)
		_settings_vbox.move_child(panel, 1)
	else:
		add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var lbl: Label = Label.new()
	lbl.text = "难度 · 四档（战斗中锁定，非战斗可切）"
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.63, 0.30, 1.0))
	vb.add_child(lbl)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "DifficultyRow"
	row.add_theme_constant_override("separation", 3)
	vb.add_child(row)
	for def in DataLoader.get_difficulty_defs():
		var did: String = str(def.get("id", ""))
		var btn: Button = Button.new()
		btn.name = "BtnDiff_%s" % did
		btn.text = str(def.get("name", did))
		btn.custom_minimum_size = Vector2(50.0, 18.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 8)
		btn.focus_mode = Control.FOCUS_ALL
		btn.tooltip_text = str(def.get("subtitle", ""))
		btn.pressed.connect(func() -> void:
			if GameState.set_difficulty(did, "title"):
				AudioManager.play_sfx("ui_equip", 0.05)
				_refresh_difficulty_selector(did)
			else:
				AudioManager.play_sfx("ui_click", 0.04)
		)
		row.add_child(btn)
		_difficulty_btns[did] = btn
	_difficulty_desc = Label.new()
	_difficulty_desc.name = "DifficultyDesc"
	_difficulty_desc.add_theme_font_size_override("font_size", 7)
	_difficulty_desc.add_theme_color_override("font_color", Color(0.78, 0.84, 0.84, 0.92))
	_difficulty_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_difficulty_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_difficulty_desc)


func _refresh_difficulty_selector(_id: String) -> void:
	var def: Dictionary = GameState.get_difficulty_def()
	for did in _difficulty_btns.keys():
		var btn: Button = _difficulty_btns[did] as Button
		var active: bool = str(did) == GameState.difficulty_id
		var d: Dictionary = DataLoader.get_difficulty(str(did))
		btn.add_theme_color_override("font_color", Color.from_string(str(d.get("title_color", "#e6d7b8")), Color(0.9, 0.9, 0.9)) if active else Color(0.66, 0.72, 0.74, 0.88))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.82, 0.86, 0.88, 0.86)
	if _difficulty_desc != null:
		_difficulty_desc.text = "%s · %s" % [str(def.get("title", def.get("name", ""))), str(def.get("subtitle", ""))]


# ==================== 3 槽位存档选择页 ====================

func _build_save_slots_page() -> void:
	_slots_page = Control.new()
	_slots_page.name = "SaveSlotsPage"
	_slots_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slots_page.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots_page.visible = false
	add_child(_slots_page)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.020, 0.028, 0.036, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots_page.add_child(dim)

	var title_lbl: Label = Label.new()
	title_lbl.name = "SlotsTitle"
	title_lbl.text = "择 灯 · 落 档"
	title_lbl.position = Vector2(90.0, 14.0)
	title_lbl.size = Vector2(300.0, 20.0)
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 13)
	title_lbl.add_theme_color_override("font_color", Color(0.93, 0.87, 0.70, 1.0))
	title_lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05, 0.35))
	title_lbl.add_theme_constant_override("outline_size", 1)
	_slots_page.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "三盏孤灯 · 各存一段墨途  ·  A 进入 / X·Y 删档 / B 返回"
	sub_lbl.position = Vector2(40.0, 36.0)
	sub_lbl.size = Vector2(400.0, 12.0)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 7)
	sub_lbl.add_theme_color_override("font_color", Color(0.74, 0.80, 0.78, 0.92))
	_slots_page.add_child(sub_lbl)

	var row: HBoxContainer = HBoxContainer.new()
	row.name = "SlotCardsRow"
	row.position = Vector2(20.0, 56.0)
	row.size = Vector2(440.0, 174.0)
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_slots_page.add_child(row)
	_slot_cards.clear()
	_slot_titles.clear()
	_slot_bodies.clear()
	_slot_hints.clear()
	for slot in range(1, 4):
		var card: Button = Button.new()
		card.name = "SaveSlotCard_%d" % slot
		card.custom_minimum_size = Vector2(140.0, 168.0)
		card.focus_mode = Control.FOCUS_ALL
		card.clip_text = true
		card.text = ""
		var cap_slot: int = slot
		card.pressed.connect(func() -> void: _on_slot_card_pressed(cap_slot))
		card.focus_entered.connect(func() -> void: _on_slot_card_focused(cap_slot))
		row.add_child(card)
		_slot_cards.append(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		vb.offset_left = 7.0
		vb.offset_right = -7.0
		vb.offset_top = 6.0
		vb.offset_bottom = -6.0
		vb.add_theme_constant_override("separation", 3)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(vb)
		var tl: Label = Label.new()
		tl.name = "SlotTitle"
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 9)
		tl.add_theme_color_override("font_color", Color(0.92, 0.84, 0.62, 1.0))
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(tl)
		_slot_titles[slot] = tl
		var body: Label = Label.new()
		body.name = "SlotBody"
		body.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		body.add_theme_font_size_override("font_size", 7)
		body.add_theme_color_override("font_color", Color(0.90, 0.88, 0.82, 0.94))
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(body)
		_slot_bodies[slot] = body
		var hint: Label = Label.new()
		hint.name = "SlotHint"
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint.add_theme_font_size_override("font_size", 6)
		hint.add_theme_color_override("font_color", Color(0.86, 0.72, 0.44, 0.92))
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(hint)
		_slot_hints[slot] = hint

	_slots_status = Label.new()
	_slots_status.name = "SlotsStatus"
	_slots_status.position = Vector2(30.0, 234.0)
	_slots_status.size = Vector2(420.0, 12.0)
	_slots_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_slots_status.add_theme_font_size_override("font_size", 7)
	_slots_status.add_theme_color_override("font_color", Color(0.88, 0.82, 0.62, 0.96))
	_slots_page.add_child(_slots_status)

	var foot: Label = Label.new()
	foot.name = "SlotsFooter"
	foot.text = "方向键 / 左摇杆 选灯 · A 确认 · B/Esc 返回 · X/Y 二次确认删档"
	foot.position = Vector2(30.0, 249.0)
	foot.size = Vector2(420.0, 12.0)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 6)
	foot.add_theme_color_override("font_color", Color(0.64, 0.72, 0.74, 0.90))
	_slots_page.add_child(foot)

	# 删除二次确认弹窗
	_confirm_overlay = Control.new()
	_confirm_overlay.name = "DeleteConfirmOverlay"
	_confirm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.visible = false
	_slots_page.add_child(_confirm_overlay)
	var cdim: ColorRect = ColorRect.new()
	cdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	cdim.color = Color(0.015, 0.020, 0.028, 0.74)
	cdim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_overlay.add_child(cdim)
	var cc: CenterContainer = CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm_overlay.add_child(cc)
	var cp: PanelContainer = PanelContainer.new()
	cp.custom_minimum_size = Vector2(248.0, 96.0)
	UiThemeFactory.apply_panel(cp, "confirm")
	cc.add_child(cp)
	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cp.add_child(cv)
	_confirm_label = Label.new()
	_confirm_label.text = "确认删除此存档？"
	_confirm_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_label.add_theme_font_size_override("font_size", 8)
	_confirm_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.80, 1.0))
	cv.add_child(_confirm_label)
	var ch: HBoxContainer = HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(ch)
	_btn_confirm_no = Button.new()
	_btn_confirm_no.name = "BtnCancelDelete"
	_btn_confirm_no.text = "取消 (B)"
	_btn_confirm_no.custom_minimum_size = Vector2(86.0, 20.0)
	_btn_confirm_no.add_theme_font_size_override("font_size", 8)
	_btn_confirm_no.focus_mode = Control.FOCUS_ALL
	_btn_confirm_no.pressed.connect(_cancel_delete)
	ch.add_child(_btn_confirm_no)
	_btn_confirm_yes = Button.new()
	_btn_confirm_yes.name = "BtnConfirmDelete"
	_btn_confirm_yes.text = "确认删除 (A)"
	_btn_confirm_yes.custom_minimum_size = Vector2(86.0, 20.0)
	_btn_confirm_yes.add_theme_font_size_override("font_size", 8)
	_btn_confirm_yes.focus_mode = Control.FOCUS_ALL
	_btn_confirm_yes.pressed.connect(_execute_delete)
	ch.add_child(_btn_confirm_yes)
	UiThemeFactory.apply_button(_btn_confirm_no, "normal")
	UiThemeFactory.apply_button(_btn_confirm_yes, "normal")
	_confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_btn_confirm_no.focus_neighbor_left = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_no.focus_neighbor_right = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_no.focus_neighbor_top = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_no.focus_neighbor_bottom = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_no.focus_next = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_no.focus_previous = _btn_confirm_no.get_path_to(_btn_confirm_yes)
	_btn_confirm_yes.focus_neighbor_left = _btn_confirm_yes.get_path_to(_btn_confirm_no)
	_btn_confirm_yes.focus_neighbor_right = _btn_confirm_yes.get_path_to(_btn_confirm_no)
	_btn_confirm_yes.focus_neighbor_top = _btn_confirm_yes.get_path_to(_btn_confirm_no)
	_btn_confirm_yes.focus_neighbor_bottom = _btn_confirm_yes.get_path_to(_btn_confirm_no)
	_btn_confirm_yes.focus_next = _btn_confirm_yes.get_path_to(_btn_confirm_no)
	_btn_confirm_yes.focus_previous = _btn_confirm_yes.get_path_to(_btn_confirm_no)


func _set_slot_cards_focus_enabled(enabled: bool) -> void:
	for c in _slot_cards:
		if c != null:
			c.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func _style_slot_card(card: Button, occupied: bool, focused: bool) -> void:
	if card == null:
		return
	var sb: StyleBox = UiThemeFactory.make_slot_style(focused, occupied)
	card.add_theme_stylebox_override("normal", sb)
	card.add_theme_stylebox_override("hover", sb)
	card.add_theme_stylebox_override("pressed", sb)
	card.add_theme_stylebox_override("focus", sb)
	card.add_theme_stylebox_override("disabled", UiThemeFactory.make_slot_style(false, occupied))
	card.set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
	card.modulate = Color(1.04, 1.03, 0.98, 1.0) if focused else Color(1.0, 1.0, 1.0, 1.0)


func _format_playtime(sec: float) -> String:
	var total: int = maxi(0, int(floor(sec)))
	var mins: int = total / 60
	var secs: int = total % 60
	return "%02d:%02d" % [mins, secs]


func _refresh_save_slots() -> void:
	for slot in range(1, 4):
		var info: Dictionary = GameState.get_save_slot_summary(slot)
		var exists: bool = bool(info.get("exists", false))
		var tl: Label = _slot_titles.get(slot, null) as Label
		var body: Label = _slot_bodies.get(slot, null) as Label
		var hint: Label = _slot_hints.get(slot, null) as Label
		var card: Button = _slot_cards[slot - 1] if slot - 1 < _slot_cards.size() else null
		var slot_name: String = ["存档一", "存档二", "存档三"][slot - 1]
		if exists:
			var ch_name: String = str(info.get("chapter_name", ""))
			var ch_short: String = ch_name.split(" · ")[-1] if not ch_name.is_empty() else str(info.get("chapter_id", ""))
			var room_name: String = str(info.get("room_name", ""))
			var room_short: String = room_name.split(" · ")[-1] if not room_name.is_empty() else str(info.get("room_id", ""))
			var saved_txt: String = str(info.get("last_saved_text", ""))
			if saved_txt.length() > 16:
				saved_txt = saved_txt.substr(0, 16)
			if saved_txt.is_empty():
				saved_txt = "—"
			if tl != null:
				tl.text = "%s · %s" % [slot_name, ch_short]
				tl.add_theme_color_override("font_color", Color(0.94, 0.82, 0.56, 1.0))
			if body != null:
				body.text = "%s\nLv.%d · %s\n时长 %s\n存档于 %s" % [
					room_name,
					int(info.get("level", 1)),
					str(info.get("difficulty_badge", info.get("difficulty_name", ""))),
					_format_playtime(float(info.get("playtime_seconds", 0.0))),
					saved_txt,
				]
				body.add_theme_color_override("font_color", Color(0.92, 0.89, 0.82, 0.95))
			if hint != null:
				hint.text = "A 进入 · X/Y 删档"
				hint.add_theme_color_override("font_color", Color(0.88, 0.72, 0.42, 0.94))
		else:
			if tl != null:
				tl.text = slot_name
				tl.add_theme_color_override("font_color", Color(0.74, 0.78, 0.76, 0.90))
			if body != null:
				body.text = "\n空 灯\n\n点击 / A 启程\n新档自序章 pro_01 开局"
				body.add_theme_color_override("font_color", Color(0.64, 0.72, 0.72, 0.86))
			if hint != null:
				hint.text = "A 新建"
				hint.add_theme_color_override("font_color", Color(0.64, 0.72, 0.74, 0.82))
		if card != null:
			_style_slot_card(card, exists, slot == _focused_slot)
	if _slots_status != null and _pending_delete_slot == 0:
		_slots_status.text = "当前激活槽位：存档 %d · 空槽进入将自序章 pro_01 新建" % GameState.active_save_slot


func _on_slot_card_focused(slot: int) -> void:
	_focused_slot = slot
	var info: Dictionary = GameState.get_save_slot_summary(slot)
	for i in range(1, 4):
		var c: Button = _slot_cards[i - 1]
		_style_slot_card(c, bool(GameState.get_save_slot_summary(i).get("exists", false)), i == slot)
	if _slots_status != null and (_pending_delete_slot == 0):
		if bool(info.get("exists", false)):
			_slots_status.text = "存档 %d：A 读取进入 · X/Y 删除（需二次确认）" % slot
		else:
			_slots_status.text = "存档 %d 空灯：A 点击启程（自序章 pro_01 新建，仅 1 个基础技能）" % slot
	AudioManager.play_sfx("ui_click", 0.04, -6.0)


func is_startup_in_progress() -> bool:
	return _startup_in_progress


func get_startup_click_ticks_msec() -> int:
	return _startup_click_ticks_msec


func get_startup_entry_count() -> int:
	return _startup_entry_count


func _finish_startup_entry() -> void:
	_startup_in_progress = false


func _on_slot_card_pressed(slot: int) -> void:
	if _startup_in_progress or SceneRouter.is_transitioning or SceneRouter.is_loading_active():
		return
	if _confirm_overlay != null and _confirm_overlay.visible:
		return
	# 1) 点击当帧立刻显示暗墨加载过渡页（早于任何状态初始化/读盘/场景重活）
	_startup_in_progress = true
	_startup_entry_count += 1
	_startup_click_ticks_msec = Time.get_ticks_msec()
	var info: Dictionary = GameState.get_save_slot_summary(slot)
	var is_load: bool = bool(info.get("exists", false))
	var entry_ctx: Dictionary = {
		"title": "墨 迹 渐 干",
		"subtitle": ("续 灯 · 存 档 %d" % slot) if is_load else "序 章 · 荒 山 古 楼",
		"tip": "提灯照夜 · 灯录重燃" if is_load else "提灯照夜 · 石中残剑待启",
		"source": "title_slot_load" if is_load else "title_slot_new",
	}
	SceneRouter.begin_loading_entry(entry_ctx, _startup_click_ticks_msec)
	AudioManager.play_sfx("ui_equip", 0.04)

	# 2) 状态初始化（新档/读档）；一切状态就绪后才切场景，完整初始化完成前不开放输入
	var ok: bool = false
	if is_load:
		ok = GameState.load_save_slot(slot)
		if not ok and _slots_status != null:
			_slots_status.text = "读取存档 %d 失败" % slot
	else:
		ok = GameState.start_new_save_in_slot(slot)
		if not ok and _slots_status != null:
			_slots_status.text = "新建存档 %d 失败" % slot
	if not ok:
		SceneRouter.hide_loading_overlay_immediate()
		_finish_startup_entry()
		return
	if not auto_navigate_on_slot_press:
		SceneRouter.hide_loading_overlay_immediate()
		_finish_startup_entry()
		return
	# 3) 路由器接续同一张加载页：预载命中立即切房 -> 分帧构建 -> 淡出后才放开输入
	var started: bool = SceneRouter.go_to_room(GameState.current_room_id, "default")
	if not started:
		SceneRouter.hide_loading_overlay_immediate()
		_finish_startup_entry()
		if _slots_status != null:
			_slots_status.text = "无法进入目标区域"
		return
	# 4) 加载完成/取消后释放入口锁（重复开新档时标题页为全新实例；若被退回标题也可恢复）
	SceneRouter.transition_finished.connect(_finish_startup_entry, CONNECT_ONE_SHOT)


func open_save_slots() -> void:
	if _slots_page == null:
		return
	if settings_backdrop.visible:
		_on_close_settings()
	_slot_page_open = true
	_pending_delete_slot = 0
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	_slots_page.visible = true
	_slots_page.modulate.a = 0.0
	center_menu.visible = false
	if title_block != null:
		title_block.modulate = Color(1.0, 1.0, 1.0, 0.45)
	_focused_slot = clampi(GameState.active_save_slot, 1, 3)
	_refresh_save_slots()
	# 显式左右焦点链（三灯循环可导航）
	for i in range(_slot_cards.size()):
		var card: Button = _slot_cards[i]
		var prev_card: Button = _slot_cards[(i - 1 + _slot_cards.size()) % _slot_cards.size()]
		var next_card: Button = _slot_cards[(i + 1) % _slot_cards.size()]
		card.focus_neighbor_left = card.get_path_to(prev_card)
		card.focus_neighbor_right = card.get_path_to(next_card)
		card.focus_next = card.get_path_to(next_card)
		card.focus_previous = card.get_path_to(prev_card)
	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_slots_page, "modulate:a", 1.0, 0.18)
	var target: Button = _slot_cards[_focused_slot - 1] if _focused_slot - 1 < _slot_cards.size() else null
	if target != null:
		target.grab_focus.call_deferred()
	AudioManager.play_sfx("ui_click", 0.04)


func close_save_slots() -> void:
	if not _slot_page_open and (_slots_page == null or not _slots_page.visible):
		return
	if _confirm_overlay != null and _confirm_overlay.visible:
		_cancel_delete()
	_slot_page_open = false
	_pending_delete_slot = 0
	if _slots_page != null:
		var tw: Tween = create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(_slots_page, "modulate:a", 0.0, 0.14)
		tw.tween_callback(func() -> void:
			if _slots_page != null:
				_slots_page.visible = false
		)
	center_menu.visible = true
	if title_block != null:
		title_block.modulate = Color(1.0, 1.0, 1.0, 1.0)
	AudioManager.play_sfx("ui_click", 0.04)
	btn_start.grab_focus.call_deferred()


func is_save_slots_open() -> bool:
	return _slot_page_open


func get_slot_cards() -> Array[Button]:
	return _slot_cards


func get_slot_card(slot: int) -> Button:
	if slot < 1 or slot > _slot_cards.size():
		return null
	return _slot_cards[slot - 1]


func get_slot_card_text(slot: int) -> String:
	var tl: Label = _slot_titles.get(slot, null) as Label
	var body: Label = _slot_bodies.get(slot, null) as Label
	return "%s\n%s" % [tl.text if tl != null else "", body.text if body != null else ""]


func get_slot_page_alpha() -> float:
	return _slots_page.modulate.a if _slots_page != null else 0.0


func get_focused_slot() -> int:
	return _focused_slot


func focus_slot_card(slot: int) -> void:
	if slot < 1 or slot > _slot_cards.size():
		return
	_slot_cards[slot - 1].grab_focus()


func is_delete_confirm_open() -> bool:
	return _confirm_overlay != null and _confirm_overlay.visible


func get_confirm_buttons() -> Dictionary:
	return {"yes": _btn_confirm_yes, "no": _btn_confirm_no, "label": _confirm_label}


func request_delete_slot(slot: int = -1) -> bool:
	if not _slot_page_open:
		return false
	if slot < 0:
		slot = _focused_slot
	if slot < 1 or slot > 3:
		return false
	var info: Dictionary = GameState.get_save_slot_summary(slot)
	if not bool(info.get("exists", false)):
		if _slots_status != null:
			_slots_status.text = "存档 %d 为空灯，无档可删" % slot
		AudioManager.play_sfx("ui_click", 0.04)
		return false
	_pending_delete_slot = slot
	if _confirm_label != null:
		var room_short: String = str(info.get("room_name", "")).split(" · ")[-1]
		_confirm_label.text = "确认删除「存档 %d · %s」？\n（此举不可复原：A 确认删除 / B 取消）" % [slot, room_short]
	_set_slot_cards_focus_enabled(false)
	if _confirm_overlay != null:
		_confirm_overlay.visible = true
	if _btn_confirm_no != null:
		_btn_confirm_no.grab_focus()
		_btn_confirm_no.grab_focus.call_deferred()
	AudioManager.play_sfx("ui_click", 0.04)
	return true


func _cancel_delete() -> void:
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	_pending_delete_slot = 0
	_set_slot_cards_focus_enabled(true)
	if _slots_status != null:
		_slots_status.text = "已取消删除"
	AudioManager.play_sfx("ui_click", 0.04)
	var card: Button = get_slot_card(_focused_slot)
	if card != null and _slot_page_open:
		card.grab_focus()
		card.grab_focus.call_deferred()


func _execute_delete() -> void:
	var slot: int = _pending_delete_slot
	if _confirm_overlay != null:
		_confirm_overlay.visible = false
	_pending_delete_slot = 0
	_set_slot_cards_focus_enabled(true)
	if slot < 1 or slot > 3:
		return
	var ok: bool = GameState.delete_save_slot(slot)
	if _slots_status != null:
		_slots_status.text = ("已删除存档 %d" % slot) if ok else ("删除存档 %d 失败" % slot)
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_save_slots()
	var card: Button = get_slot_card(_focused_slot)
	if card != null and _slot_page_open:
		card.grab_focus()
		card.grab_focus.call_deferred()


func _on_save_slots_changed() -> void:
	if _slot_page_open:
		_refresh_save_slots()


func get_main_button_names() -> Array[String]:
	var out: Array[String] = []
	for b in [btn_start, btn_settings, btn_quit]:
		if b != null:
			out.append(str(b.name))
	return out


func has_continue_button() -> bool:
	return find_child("BtnContinue", true, false) != null


# ==================== 输入处理 ====================

func _input(event: InputEvent) -> void:
	if InputConfigSystem.is_listening():
		return
	# V9.8 加载过渡/开局切换期间：消费全部输入，防连点重复启动或误触槽位删除/返回
	if _startup_in_progress or SceneRouter.is_transitioning or SceneRouter.is_loading_active():
		get_viewport().set_input_as_handled()
		return
	# 删除二次确认弹窗：手柄 A 确认 / B 取消，阻断父级槽位卡片吞输入
	if is_delete_confirm_open():
		var is_cancel: bool = event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and int((event as InputEventJoypadButton).button_index) == JOY_BUTTON_B)
		var is_accept: bool = (event.is_action_pressed("ui_accept") and not event.is_echo()) or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and int((event as InputEventJoypadButton).button_index) == JOY_BUTTON_A)
		if is_cancel:
			_cancel_delete()
			get_viewport().set_input_as_handled()
			return
		if is_accept:
			var f: Control = get_viewport().gui_get_focus_owner()
			if f == _btn_confirm_yes:
				_execute_delete()
			else:
				_cancel_delete()
			get_viewport().set_input_as_handled()
			return
		return
	if settings_backdrop.visible:
		if event is InputEventJoypadButton:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			if jb.pressed and (int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER or int(jb.button_index) == JOY_BUTTON_RIGHT_SHOULDER):
				cycle_settings_tab(-1 if int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER else 1)
				get_viewport().set_input_as_handled()
				return
		var settings_cancel: bool = event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and int((event as InputEventJoypadButton).button_index) == JOY_BUTTON_B)
		if settings_cancel and not event.is_echo():
			_on_close_settings()
			get_viewport().set_input_as_handled()
		return
	if _slot_page_open:
		var slot_cancel: bool = event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and int((event as InputEventJoypadButton).button_index) == JOY_BUTTON_B)
		if slot_cancel and not event.is_echo():
			close_save_slots()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton:
			var jb2: InputEventJoypadButton = event as InputEventJoypadButton
			if jb2.pressed and (int(jb2.button_index) == JOY_BUTTON_X or int(jb2.button_index) == JOY_BUTTON_Y):
				request_delete_slot(_focused_slot)
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			var code: int = int(kev.physical_keycode) if int(kev.physical_keycode) != 0 else int(kev.keycode)
			if kev.pressed and not kev.echo and (code == KEY_X or code == KEY_DELETE):
				request_delete_slot(_focused_slot)
				get_viewport().set_input_as_handled()
				return
		return


func _unhandled_input(event: InputEvent) -> void:
	if InputConfigSystem.is_listening():
		return
	if settings_backdrop.visible and event.is_action_pressed("pause"):
		_on_close_settings()


func is_settings_open() -> bool:
	return settings_backdrop != null and settings_backdrop.visible


func open_settings() -> void:
	_on_settings_pressed()


func close_settings() -> void:
	_on_close_settings()


func get_difficulty_buttons() -> Dictionary:
	return _difficulty_btns


func _on_start_pressed() -> void:
	if _startup_in_progress or SceneRouter.is_transitioning or SceneRouter.is_loading_active():
		return
	AudioManager.play_sfx("ui_equip", 0.04)
	open_save_slots()


func _on_quit_pressed() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	get_tree().quit()


func _on_settings_pressed() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	if settings_backdrop.visible:
		return
	if _slot_page_open:
		close_save_slots()
	master_slider.focus_mode = Control.FOCUS_ALL
	bgm_slider.focus_mode = Control.FOCUS_ALL
	sfx_slider.focus_mode = Control.FOCUS_ALL
	btn_close_settings.focus_mode = Control.FOCUS_ALL
	master_slider.value = AudioManager.master_volume
	bgm_slider.value = AudioManager.bgm_volume
	sfx_slider.value = AudioManager.sfx_volume
	_refresh_difficulty_selector(GameState.difficulty_id)
	_settings_tab = "basic"
	_apply_settings_tab()
	settings_backdrop.visible = true
	btn_close_settings.grab_focus()


func _on_close_settings() -> void:
	if InputConfigSystem.is_listening():
		InputConfigSystem.cancel_listen()
	AudioManager.play_sfx("ui_click", 0.04)
	settings_backdrop.visible = false
	InputConfigSystem.release_focus()
	btn_settings.grab_focus()


func _on_volume_changed(_val: float) -> void:
	AudioManager.set_volumes(master_slider.value, bgm_slider.value, sfx_slider.value)


# ==================== 标题水墨氛围绘制 ====================

func _process(delta: float) -> void:
	_anim_time += delta
	queue_redraw()


func _draw() -> void:
	var w: float = maxf(480.0, size.x if size.x > 1.0 else 480.0)
	var h: float = maxf(270.0, size.y if size.y > 1.0 else 270.0)
	var breath: float = 0.5 + 0.5 * sin(_anim_time * 1.15)
	# 1. 柔和呼吸暗角（多层细边墨晕）
	for i in range(12):
		var t: float = float(i) / 11.0
		var inset: float = t * 44.0
		var a: float = (1.0 - t) * (0.035 + 0.020 * breath)
		draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0), Color(0.015, 0.020, 0.028, a), false, 2.0)
	# 2. 斜落细雨丝（体素级细线，斜向飘落）
	for i in range(30):
		var seed_x: float = fmod(float(i) * 67.31, w + 40.0) - 20.0
		var speed: float = 120.0 + float((i * 13) % 70)
		var y: float = fmod(float(i) * 41.7 + _anim_time * speed, h + 36.0) - 18.0
		var x: float = seed_x - y * 0.22
		if x < -12.0:
			x += w + 40.0
		var alpha: float = 0.08 + 0.05 * absf(sin(_anim_time * 1.7 + float(i)))
		draw_line(Vector2(x, y), Vector2(x - 7.0, y + 22.0), Color(0.72, 0.82, 0.86, alpha), 1.0)
	# 3. 荒灯亭灯笼微光晃动（暖琥珀柔晕）
	for lp in [Vector2(72.0, 196.0), Vector2(410.0, 176.0)]:
		var flick: float = 0.76 + 0.24 * sin(_anim_time * 2.3 + lp.x * 0.05)
		draw_circle(lp, 34.0 * flick, Color(0.96, 0.72, 0.38, 0.045))
		draw_circle(lp, 22.0 * flick, Color(1.0, 0.78, 0.44, 0.075))
		draw_circle(lp, 10.0 * flick, Color(1.0, 0.84, 0.52, 0.15))
		draw_circle(lp, 4.0, Color(1.0, 0.90, 0.64, 0.62))
	# 4. 标题淡墨晕 + 「劫」旁朱砂小方印
	draw_circle(Vector2(w * 0.5, 66.0), 58.0, Color(0.020, 0.028, 0.036, 0.10))
	draw_circle(Vector2(w * 0.5, 66.0), 40.0, Color(0.020, 0.028, 0.036, 0.08))
	# 朱砂小印（微微内收，不遮挡文字）
	var seal_rect: Rect2 = Rect2(w * 0.5 + 52.0, 60.0, 12.0, 12.0)
	draw_rect(seal_rect, Color(0.68, 0.16, 0.13, 0.94), true)
	draw_rect(seal_rect, Color(0.94, 0.82, 0.64, 0.55), false, 1.0)
	var f: Font = ThemeDB.fallback_font
	if f != null:
		draw_string(f, seal_rect.position + Vector2(1.5, 9.5), "劫", HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.97, 0.88, 0.72, 0.95))
