extends CanvasLayer
class_name SaveMenuPanel
## 《墨劫》V8 完整 3 槽位存档菜单（可手柄/键鼠操作）：
## - 从暂停菜单 / Boss 门前存档点（前哨灯台）打开；
## - 列出 3 个独立槽位：章节·房间、等级、难度角标、游玩时长、最后保存时间；
## - 保存/覆盖、读取、删除；Boss 战进行中保存/读取按钮全部置灰并提示「劫战未歇，不可落灯」；
## - 存档点上下文额外提供「休整并存盘」（回满气血/葫芦 + 记住检查点 + 保存）。

signal menu_opened(context: String)
signal menu_closed()
signal game_loaded(slot: int)
signal slot_saved(slot: int)

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.74)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.97)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

var _backdrop: ColorRect
var _frame: PanelContainer
var _title_label: Label
var _hint_label: Label
var _status_label: Label
var _context: String = "pause"
var _selected_slot: int = 1
var _slot_info_buttons: Dictionary = {}
var _slot_save_buttons: Dictionary = {}
var _slot_load_buttons: Dictionary = {}
var _slot_delete_buttons: Dictionary = {}
var _slot_labels: Dictionary = {}
var _btn_close: Button
var _btn_rest: Button
var _last_status: String = ""


func _ready() -> void:
	layer = 63
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	if not GameState.save_slots_changed.is_connected(_on_slots_changed):
		GameState.save_slots_changed.connect(_on_slots_changed)


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if GameState.save_slots_changed.is_connected(_on_slots_changed):
		GameState.save_slots_changed.disconnect(_on_slots_changed)


func _on_slots_changed() -> void:
	if is_open():
		refresh()


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func get_context() -> String:
	return _context


func get_selected_slot() -> int:
	return _selected_slot


func get_block_hint_text() -> String:
	return _hint_label.text if _hint_label != null else ""


func is_save_blocked_ui() -> bool:
	return not bool(GameState.can_save_now().get("ok", true))


func _style(bg: Color, border: Color, pad: float = 4.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "SaveMenuBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_frame = PanelContainer.new()
	_frame.name = "SaveMenuFrame"
	_frame.position = Vector2(20.0, 10.0)
	_frame.size = Vector2(440.0, 250.0)
	UiThemeFactory.apply_panel(_frame, "panel")
	_backdrop.add_child(_frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	_frame.add_child(root_v)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)
	_title_label = Label.new()
	_title_label.name = "SaveMenuTitle"
	_title_label.text = "存 档 · 落 灯"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 10)
	_title_label.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(_title_label)
	_btn_close = Button.new()
	_btn_close.name = "SaveMenuCloseButton"
	_btn_close.text = "关闭 [B/Esc]"
	_btn_close.custom_minimum_size = Vector2(68.0, 16.0)
	_btn_close.add_theme_font_size_override("font_size", 7)
	_btn_close.focus_mode = Control.FOCUS_ALL
	_btn_close.pressed.connect(close_menu)
	header.add_child(_btn_close)

	_hint_label = Label.new()
	_hint_label.name = "SaveMenuBlockHint"
	_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint_label.add_theme_font_size_override("font_size", 7)
	_hint_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.84, 0.94))
	root_v.add_child(_hint_label)

	for slot in range(1, GameState.SAVE_SLOT_COUNT + 1):
		var card: PanelContainer = PanelContainer.new()
		card.name = "SaveSlotCard_%d" % slot
		card.custom_minimum_size = Vector2(0.0, 36.0)
		UiThemeFactory.apply_panel(card, "inset")
		root_v.add_child(card)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		card.add_child(row)

		var info_btn: Button = Button.new()
		info_btn.name = "SaveSlotInfo_%d" % slot
		info_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_btn.custom_minimum_size = Vector2(250.0, 28.0)
		info_btn.clip_text = true
		info_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		info_btn.add_theme_font_size_override("font_size", 7)
		info_btn.focus_mode = Control.FOCUS_ALL
		var cap_slot: int = slot
		info_btn.pressed.connect(func() -> void: select_slot(cap_slot))
		row.add_child(info_btn)
		_slot_info_buttons[slot] = info_btn

		var save_btn: Button = Button.new()
		save_btn.name = "SaveSlotSave_%d" % slot
		save_btn.text = "保存"
		save_btn.custom_minimum_size = Vector2(42.0, 28.0)
		save_btn.add_theme_font_size_override("font_size", 7)
		save_btn.focus_mode = Control.FOCUS_ALL
		save_btn.pressed.connect(func() -> void: _on_save_pressed(cap_slot))
		row.add_child(save_btn)
		_slot_save_buttons[slot] = save_btn

		var load_btn: Button = Button.new()
		load_btn.name = "SaveSlotLoad_%d" % slot
		load_btn.text = "读取"
		load_btn.custom_minimum_size = Vector2(40.0, 28.0)
		load_btn.add_theme_font_size_override("font_size", 7)
		load_btn.focus_mode = Control.FOCUS_ALL
		load_btn.pressed.connect(func() -> void: _on_load_pressed(cap_slot))
		row.add_child(load_btn)
		_slot_load_buttons[slot] = load_btn

		var del_btn: Button = Button.new()
		del_btn.name = "SaveSlotDelete_%d" % slot
		del_btn.text = "删除"
		del_btn.custom_minimum_size = Vector2(40.0, 28.0)
		del_btn.add_theme_font_size_override("font_size", 7)
		del_btn.focus_mode = Control.FOCUS_ALL
		del_btn.pressed.connect(func() -> void: _on_delete_pressed(cap_slot))
		row.add_child(del_btn)
		_slot_delete_buttons[slot] = del_btn

		var lbl: Label = Label.new()
		lbl.name = "SaveSlotLabelMeta_%d" % slot
		lbl.visible = false
		card.add_child(lbl)
		_slot_labels[slot] = lbl

	_btn_rest = Button.new()
	_btn_rest.name = "SaveMenuRestButton"
	_btn_rest.text = "拨亮灯台 · 休整并存盘（回满气血/葫芦）"
	_btn_rest.custom_minimum_size = Vector2(0.0, 20.0)
	_btn_rest.add_theme_font_size_override("font_size", 8)
	_btn_rest.focus_mode = Control.FOCUS_ALL
	_btn_rest.pressed.connect(_on_rest_pressed)
	root_v.add_child(_btn_rest)

	_status_label = Label.new()
	_status_label.name = "SaveMenuStatus"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.58, 0.96))
	root_v.add_child(_status_label)

	var footer: Label = Label.new()
	footer.text = "手柄：方向键/摇杆选槽 · A 确认 · B 返回 · 3 独立槽位互不串档"
	footer.add_theme_font_size_override("font_size", 6)
	footer.add_theme_color_override("font_color", Color(0.66, 0.74, 0.77, 0.92))
	root_v.add_child(footer)
	UiThemeFactory.apply_buttons_recursive(_frame, "tab")


func open_menu(context: String = "pause", initial_slot: int = -1) -> void:
	if is_open():
		return
	_context = context
	if initial_slot >= 1 and initial_slot <= GameState.SAVE_SLOT_COUNT:
		_selected_slot = initial_slot
	elif GameState.active_save_slot >= 1:
		_selected_slot = clampi(GameState.active_save_slot, 1, GameState.SAVE_SLOT_COUNT)
	_last_status = ""
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("save_menu_open")
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()
	menu_opened.emit(_context)
	_focus_save_default.call_deferred()


func _focus_save_default() -> void:
	if not is_open():
		return
	var target: Control = null
	if GameState.is_boss_fight_active():
		target = _btn_close
	else:
		target = _slot_save_buttons.get(_selected_slot, null) as Control
		if target == null or (target is BaseButton and (target as BaseButton).disabled):
			target = _slot_load_buttons.get(_selected_slot, null) as Control
		if target == null or (target is BaseButton and (target as BaseButton).disabled):
			target = _btn_close
	if target != null:
		target.grab_focus()


func close_menu() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("save_menu_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	menu_closed.emit()


func select_slot(slot: int) -> void:
	if slot < 1 or slot > GameState.SAVE_SLOT_COUNT:
		return
	_selected_slot = slot
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()


func _format_playtime(sec: float) -> String:
	var total: int = maxi(0, int(floor(sec)))
	var mins: int = total / 60
	var secs: int = total % 60
	return "%02d:%02d" % [mins, secs]


func refresh() -> void:
	if _backdrop == null:
		return
	var save_check: Dictionary = GameState.can_save_now()
	var blocked: bool = not bool(save_check.get("ok", true))
	var block_reason: String = str(save_check.get("reason", ""))
	if _title_label != null:
		_title_label.text = "存 档 · 落 灯（前哨灯台）" if _context == "checkpoint" else "存 档 · 落 灯"
	if _btn_rest != null:
		_btn_rest.visible = (_context == "checkpoint")
		_btn_rest.disabled = blocked
	if _hint_label != null:
		if blocked:
			_hint_label.text = block_reason
			_hint_label.add_theme_color_override("font_color", Color(0.92, 0.34, 0.24, 0.98))
		else:
			_hint_label.text = "落灯存盘 · 3 个独立槽位随时可存/可读（当前槽位 %d）" % GameState.active_save_slot
			_hint_label.add_theme_color_override("font_color", Color(0.74, 0.82, 0.84, 0.94))
	for slot in range(1, GameState.SAVE_SLOT_COUNT + 1):
		var info: Dictionary = GameState.get_save_slot_summary(slot)
		var exists: bool = bool(info.get("exists", false))
		var info_btn: Button = _slot_info_buttons.get(slot, null) as Button
		var save_btn: Button = _slot_save_buttons.get(slot, null) as Button
		var load_btn: Button = _slot_load_buttons.get(slot, null) as Button
		var del_btn: Button = _slot_delete_buttons.get(slot, null) as Button
		if info_btn == null or save_btn == null or load_btn == null or del_btn == null:
			continue
		var slot_name: String = ["存档一", "存档二", "存档三"][slot - 1]
		if exists:
			var room_short: String = str(info.get("room_name", "")).split(" · ")[0]
			var ch_short: String = str(info.get("chapter_name", "")).split(" · ")[0]
			var play_txt: String = _format_playtime(float(info.get("playtime_seconds", 0.0)))
			var saved_txt: String = str(info.get("last_saved_text", ""))
			if saved_txt.length() > 16:
				saved_txt = saved_txt.substr(0, 16)
			info_btn.text = "%s · %s·%s · Lv.%d · %s · 时长 %s · %s" % [
				slot_name,
				ch_short,
				room_short,
				int(info.get("level", 1)),
				str(info.get("difficulty_badge", info.get("difficulty_name", ""))),
				play_txt,
				saved_txt,
			]
		else:
			info_btn.text = "%s · 空灯（尚无存档）" % slot_name
		info_btn.add_theme_color_override("font_color", COLOR_AMBER if slot == _selected_slot else COLOR_PAPER_WHITE)
		info_btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.6, 1.0))
		save_btn.text = "覆盖" if exists else "保存"
		save_btn.disabled = blocked
		load_btn.disabled = (not exists) or blocked
		del_btn.disabled = (not exists) or blocked
		save_btn.add_theme_color_override("font_color", Color(0.6, 0.66, 0.68, 0.6) if blocked else COLOR_PAPER_WHITE)
		if _status_label != null and not blocked and _last_status.is_empty():
			if slot == _selected_slot:
				_status_label.text = "已选择 %s · %s" % [slot_name, ("有存档" if exists else "空灯")]
			# keep last explicit message otherwise


func _on_save_pressed(slot: int) -> void:
	_selected_slot = slot
	var save_check: Dictionary = GameState.can_save_now()
	if not bool(save_check.get("ok", true)):
		_last_status = str(save_check.get("reason", GameState.SAVE_BLOCKED_BOSS_REASON))
		_status_label.text = _last_status
		refresh()
		return
	var ok: bool = GameState.save_to_slot(slot)
	if ok:
		_last_status = "已保存至存档 %d · 落灯为记" % slot
		AudioManager.play_sfx("ui_equip", 0.05)
		slot_saved.emit(slot)
	else:
		_last_status = "保存失败：%s" % (GameState.last_save_blocked_reason if not GameState.last_save_blocked_reason.is_empty() else "槽位不可写")
	if _status_label != null:
		_status_label.text = _last_status
	refresh()


func _on_load_pressed(slot: int) -> void:
	_selected_slot = slot
	if GameState.is_boss_fight_active():
		_last_status = GameState.SAVE_BLOCKED_BOSS_REASON
		if _status_label != null:
			_status_label.text = _last_status
		refresh()
		return
	var ok: bool = GameState.load_save_slot(slot)
	if ok:
		_last_status = "已读取存档 %d" % slot
		AudioManager.play_sfx("ui_equip", 0.05)
		close_menu()
		game_loaded.emit(slot)
	else:
		_last_status = "读取失败：存档不存在"
		if _status_label != null:
			_status_label.text = _last_status
		refresh()


func _on_delete_pressed(slot: int) -> void:
	_selected_slot = slot
	if GameState.is_boss_fight_active():
		_last_status = GameState.SAVE_BLOCKED_BOSS_REASON
		if _status_label != null:
			_status_label.text = _last_status
		refresh()
		return
	var ok: bool = GameState.delete_save_slot(slot)
	_last_status = ("已删除存档 %d" % slot) if ok else ("存档 %d 本不存在" % slot)
	AudioManager.play_sfx("ui_click", 0.04)
	if _status_label != null:
		_status_label.text = _last_status
	refresh()


func _on_rest_pressed() -> void:
	var save_check: Dictionary = GameState.can_save_now()
	if not bool(save_check.get("ok", true)):
		_last_status = str(save_check.get("reason", GameState.SAVE_BLOCKED_BOSS_REASON))
		if _status_label != null:
			_status_label.text = _last_status
		return
	GameState.rest_at_shrine()
	GameState.save_to_slot(_selected_slot)
	_last_status = "灯台已亮 · 气血/葫芦回满 · 已保存至存档 %d" % _selected_slot
	AudioManager.play_sfx("ui_equip", 0.05)
	slot_saved.emit(_selected_slot)
	if _status_label != null:
		_status_label.text = _last_status
	refresh()


# ---- 测试 / 调试访问器 ----
func get_slot_save_button(slot: int) -> Button:
	return _slot_save_buttons.get(slot, null) as Button


func get_slot_load_button(slot: int) -> Button:
	return _slot_load_buttons.get(slot, null) as Button


func get_slot_delete_button(slot: int) -> Button:
	return _slot_delete_buttons.get(slot, null) as Button


func get_slot_info_button(slot: int) -> Button:
	return _slot_info_buttons.get(slot, null) as Button


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func try_save_slot(slot: int) -> bool:
	_on_save_pressed(slot)
	return GameState.get_save_slot_summary(slot).get("exists", false) == true and bool(GameState.can_save_now().get("ok", false))


func try_load_slot(slot: int) -> bool:
	_on_load_pressed(slot)
	return not is_open()
