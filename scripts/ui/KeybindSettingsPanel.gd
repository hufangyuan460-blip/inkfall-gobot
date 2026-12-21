extends VBoxContainer
class_name KeybindSettingsPanel
## 《墨劫》V7.3 设置 · 按键设置页签（标题页设置与游戏内暂停设置共用同一组件）：
## - 左右双栏对照布局：每栏 7 / 6 项核心操作（V8 共 13 项），逐行「中文动作名 | 键鼠当前绑定 | 手柄当前绑定」，
##   480×270 基准下 13×2 全部可见不裁切、无需滚动；
## - 点击栏位或手柄 A 进入监听态：显示「请按新键…（Esc/B 取消）」，Esc/B 取消不误绑；
## - 同设备冲突自动互换并提示「已与「XX」互换按键」；跨设备同键名不冲突；
## - 底部「恢复默认按键」「手柄震动」开关与返回提示；全部控件 focus_mode=ALL 可摇杆/D-Pad 焦点导航。

signal closed_requested()
signal status_changed(message: String)

var _rows: Dictionary = {}
var _kb_buttons: Dictionary = {}
var _gp_buttons: Dictionary = {}
var _name_labels: Dictionary = {}
var _prompt_label: Label = null
var _status_label: Label = null
var _btn_reset: Button = null
var _btn_vibrate: Button = null
var _btn_close: Button = null
var _hint_label: Label = null
var _built: bool = false
var _last_status: String = ""
var _listening_cell: Control = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_theme_constant_override("separation", 2)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build()
	if not InputConfigSystem.bindings_changed.is_connected(_refresh_all):
		InputConfigSystem.bindings_changed.connect(_refresh_all)
	if not InputConfigSystem.listen_started.is_connected(_on_listen_started):
		InputConfigSystem.listen_started.connect(_on_listen_started)
	if not InputConfigSystem.listen_ended.is_connected(_on_listen_ended):
		InputConfigSystem.listen_ended.connect(_on_listen_ended)
	if not InputConfigSystem.vibration_changed.is_connected(_on_vibration_changed):
		InputConfigSystem.vibration_changed.connect(_on_vibration_changed)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_all()


func _exit_tree() -> void:
	if InputConfigSystem.bindings_changed.is_connected(_refresh_all):
		InputConfigSystem.bindings_changed.disconnect(_refresh_all)
	if InputConfigSystem.listen_started.is_connected(_on_listen_started):
		InputConfigSystem.listen_started.disconnect(_on_listen_started)
	if InputConfigSystem.listen_ended.is_connected(_on_listen_ended):
		InputConfigSystem.listen_ended.disconnect(_on_listen_ended)
	if InputConfigSystem.vibration_changed.is_connected(_on_vibration_changed):
		InputConfigSystem.vibration_changed.disconnect(_on_vibration_changed)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)


func _compact_style(kind: String, accent: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.set_corner_radius_all(2)
	match kind:
		"normal":
			sb.bg_color = Color(0.075, 0.094, 0.116, 0.94)
			sb.border_color = Color(0.84, 0.63, 0.30, 0.92) if accent else Color(0.36, 0.46, 0.50, 0.82)
			sb.set_border_width_all(1)
		"hover":
			sb.bg_color = Color(0.14, 0.18, 0.21, 0.96)
			sb.border_color = Color(0.92, 0.84, 0.66, 0.96)
			sb.set_border_width_all(1)
		"pressed":
			sb.bg_color = Color(0.055, 0.072, 0.088, 0.98)
			sb.border_color = Color(0.92, 0.72, 0.38, 0.98)
			sb.set_border_width_all(1)
		"focus":
			sb.bg_color = Color(0.16, 0.20, 0.23, 0.98)
			sb.border_color = Color(0.98, 0.86, 0.52, 1.0)
			sb.set_border_width_all(2)
		"disabled":
			sb.bg_color = Color(0.05, 0.06, 0.075, 0.72)
			sb.border_color = Color(0.24, 0.30, 0.34, 0.55)
			sb.set_border_width_all(1)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 0.0
	sb.content_margin_bottom = 0.0
	return sb


func _style_button(btn: Button, accent: bool = false) -> void:
	btn.add_theme_stylebox_override("normal", _compact_style("normal", accent))
	btn.add_theme_stylebox_override("hover", _compact_style("hover", accent))
	btn.add_theme_stylebox_override("pressed", _compact_style("pressed", accent))
	btn.add_theme_stylebox_override("focus", _compact_style("focus", accent))
	btn.add_theme_stylebox_override("disabled", _compact_style("disabled", accent))
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_color_override("font_color", Color(0.92, 0.89, 0.83, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.95, 0.80, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.84, 1.0))
	btn.focus_mode = Control.FOCUS_ALL
	btn.clip_text = true
	btn.custom_minimum_size = Vector2(38.0, 11.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.clip_text = true
	return lbl


func _build() -> void:
	if _built:
		return
	_built = true
	var ids: Array[String] = InputConfigSystem.get_action_ids()
	var split_at: int = int(ceil(float(ids.size()) / 2.0))
	var cols_row: HBoxContainer = HBoxContainer.new()
	cols_row.name = "KeybindColumns"
	cols_row.add_theme_constant_override("separation", 8)
	cols_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(cols_row)
	for col_idx in range(2):
		var col_v: VBoxContainer = VBoxContainer.new()
		col_v.name = "KeybindColumn_%d" % col_idx
		col_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_v.add_theme_constant_override("separation", 1)
		cols_row.add_child(col_v)
		# 列头
		var header: HBoxContainer = HBoxContainer.new()
		header.add_theme_constant_override("separation", 2)
		col_v.add_child(header)
		var h_name: Label = _make_label("动作", 6, Color(0.84, 0.63, 0.30, 0.95))
		h_name.custom_minimum_size = Vector2(54.0, 9.0)
		h_name.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		header.add_child(h_name)
		var h_kb: Label = _make_label("键鼠", 6, Color(0.84, 0.63, 0.30, 0.95))
		h_kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_kb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_child(h_kb)
		var h_gp: Label = _make_label("手柄", 6, Color(0.84, 0.63, 0.30, 0.95))
		h_gp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h_gp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_child(h_gp)
		var start_i: int = 0 if col_idx == 0 else split_at
		var end_i: int = split_at if col_idx == 0 else ids.size()
		for i in range(start_i, end_i):
			var aid: String = ids[i]
			var row: HBoxContainer = HBoxContainer.new()
			row.name = "KeybindRow_%s" % aid
			row.add_theme_constant_override("separation", 2)
			col_v.add_child(row)
			var name_lbl: Label = _make_label(InputConfigSystem.get_action_name(aid), 7, Color(0.90, 0.88, 0.82, 0.96))
			name_lbl.custom_minimum_size = Vector2(54.0, 10.0)
			name_lbl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			name_lbl.tooltip_text = InputConfigSystem.get_action_name(aid)
			row.add_child(name_lbl)
			_name_labels[aid] = name_lbl
			var kb_btn: Button = Button.new()
			kb_btn.name = "Kb_%s" % aid
			kb_btn.tooltip_text = "%s · 键鼠绑定" % InputConfigSystem.get_action_name(aid)
			_style_button(kb_btn)
			kb_btn.pressed.connect(func() -> void: _on_binding_pressed(aid, InputConfigSystem.DEVICE_KB))
			row.add_child(kb_btn)
			_kb_buttons[aid] = kb_btn
			var gp_btn: Button = Button.new()
			gp_btn.name = "Gp_%s" % aid
			gp_btn.tooltip_text = "%s · 手柄绑定" % InputConfigSystem.get_action_name(aid)
			_style_button(gp_btn)
			gp_btn.pressed.connect(func() -> void: _on_binding_pressed(aid, InputConfigSystem.DEVICE_GP))
			row.add_child(gp_btn)
			_gp_buttons[aid] = gp_btn
			_rows[aid] = {"name": name_lbl, "kb": kb_btn, "gp": gp_btn}
	# 提示 + 状态
	_prompt_label = _make_label("", 7, Color(0.86, 0.78, 0.60, 0.96))
	_prompt_label.name = "KeybindPrompt"
	_prompt_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_prompt_label.custom_minimum_size = Vector2(0.0, 11.0)
	add_child(_prompt_label)
	_status_label = _make_label("", 7, Color(0.98, 0.84, 0.46, 0.98))
	_status_label.name = "KeybindStatus"
	_status_label.custom_minimum_size = Vector2(0.0, 10.0)
	add_child(_status_label)
	# 底部操作条
	var footer: HBoxContainer = HBoxContainer.new()
	footer.name = "KeybindFooter"
	footer.add_theme_constant_override("separation", 5)
	add_child(footer)
	_btn_reset = Button.new()
	_btn_reset.name = "BtnResetKeys"
	_btn_reset.text = "恢复默认按键"
	_btn_reset.tooltip_text = "重置 13 项操作 × 键鼠/手柄 双列绑定为默认并立即生效"
	_style_button(_btn_reset)
	_btn_reset.custom_minimum_size = Vector2(78.0, 14.0)
	_btn_reset.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_btn_reset.pressed.connect(_on_reset_pressed)
	footer.add_child(_btn_reset)
	_btn_vibrate = Button.new()
	_btn_vibrate.name = "BtnVibrationToggle"
	_btn_vibrate.text = "手柄震动：开"
	_btn_vibrate.tooltip_text = "开关手柄双马达震动（持久化）"
	_style_button(_btn_vibrate)
	_btn_vibrate.custom_minimum_size = Vector2(74.0, 14.0)
	_btn_vibrate.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_btn_vibrate.pressed.connect(_on_vibration_pressed)
	footer.add_child(_btn_vibrate)
	_hint_label = _make_label("方向键/摇杆 移动焦点 · A 确认 · B 返回 · LB/RB 切页签", 6, Color(0.66, 0.74, 0.77, 0.92))
	_hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(_hint_label)
	_btn_close = Button.new()
	_btn_close.name = "BtnKeybindBack"
	_btn_close.text = "返回"
	_style_button(_btn_close)
	_btn_close.custom_minimum_size = Vector2(34.0, 14.0)
	_btn_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	_btn_close.pressed.connect(func() -> void:
		if InputConfigSystem.is_listening():
			InputConfigSystem.cancel_listen()
		AudioManager.play_sfx("ui_click", 0.04)
		closed_requested.emit()
	)
	footer.add_child(_btn_close)
	_update_prompt()


func _update_prompt() -> void:
	if _prompt_label == null:
		return
	if InputConfigSystem.is_listening():
		var act: String = InputConfigSystem.get_listening_action()
		var dev_name: String = "键鼠" if InputConfigSystem.get_listening_device() == InputConfigSystem.DEVICE_KB else "手柄"
		_prompt_label.text = "请按新键…（Esc/B 取消）  —  %s · %s" % [InputConfigSystem.get_action_name(act), dev_name]
		_prompt_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48, 1.0))
	else:
		_prompt_label.text = "点击栏位或按 A 开始重绑（Esc/B 取消 · 同设备冲突自动互换）"
		_prompt_label.add_theme_color_override("font_color", Color(0.80, 0.78, 0.66, 0.94))


func _refresh_all() -> void:
	if not _built:
		return
	for aid_v in _rows.keys():
		var aid: String = str(aid_v)
		var kb_btn: Button = _kb_buttons.get(aid, null) as Button
		var gp_btn: Button = _gp_buttons.get(aid, null) as Button
		var listening_here: bool = InputConfigSystem.is_listening() and InputConfigSystem.get_listening_action() == aid
		if kb_btn != null:
			if listening_here and InputConfigSystem.get_listening_device() == InputConfigSystem.DEVICE_KB:
				kb_btn.text = "请按新键…"
				kb_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48, 1.0))
			else:
				kb_btn.text = InputConfigSystem.get_binding_display(aid, InputConfigSystem.DEVICE_KB)
				kb_btn.add_theme_color_override("font_color", Color(0.92, 0.89, 0.83, 1.0))
			kb_btn.add_theme_stylebox_override("normal", _compact_style("normal", listening_here and InputConfigSystem.get_listening_device() == InputConfigSystem.DEVICE_KB))
		if gp_btn != null:
			if listening_here and InputConfigSystem.get_listening_device() == InputConfigSystem.DEVICE_GP:
				gp_btn.text = "请按新键…"
				gp_btn.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48, 1.0))
			else:
				gp_btn.text = InputConfigSystem.get_binding_display(aid, InputConfigSystem.DEVICE_GP)
				gp_btn.add_theme_color_override("font_color", Color(0.92, 0.89, 0.83, 1.0))
			gp_btn.add_theme_stylebox_override("normal", _compact_style("normal", listening_here and InputConfigSystem.get_listening_device() == InputConfigSystem.DEVICE_GP))
	if _btn_vibrate != null:
		_btn_vibrate.text = "手柄震动：%s" % ("开" if InputConfigSystem.vibration_enabled else "关")
		_btn_vibrate.add_theme_color_override("font_color", Color(0.72, 0.90, 0.72, 1.0) if InputConfigSystem.vibration_enabled else Color(0.86, 0.62, 0.54, 0.95))
	if _status_label != null:
		_status_label.text = _last_status
	_update_prompt()


func _on_binding_pressed(action: String, device: String) -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	if InputConfigSystem.is_listening():
		var same: bool = InputConfigSystem.get_listening_action() == action and InputConfigSystem.get_listening_device() == device
		if same:
			InputConfigSystem.cancel_listen()
			return
		InputConfigSystem.cancel_listen()
	InputConfigSystem.begin_listen(action, device)
	_listening_cell = _kb_buttons.get(action, null) if device == InputConfigSystem.DEVICE_KB else _gp_buttons.get(action, null)
	if _status_label != null:
		_status_label.text = ""
	_last_status = ""
	_refresh_all()


func _on_listen_started(_action: String, _device: String) -> void:
	_last_status = ""
	_refresh_all()


func _on_listen_ended(action: String, device: String, result: Dictionary) -> void:
	var ok: bool = bool(result.get("ok", false))
	_last_status = str(result.get("message", ""))
	if _status_label != null:
		_status_label.text = _last_status
		_status_label.add_theme_color_override("font_color", Color(0.70, 0.92, 0.70, 1.0) if ok else Color(0.80, 0.74, 0.62, 0.92))
	if ok and not _last_status.is_empty():
		status_changed.emit(_last_status)
	_refresh_all()
	# 重绑结束后焦点回到原栏位，手柄/键盘可继续导航
	var cell: Button = _kb_buttons.get(action, null) if device == InputConfigSystem.DEVICE_KB else _gp_buttons.get(action, null)
	if cell != null and cell.is_visible_in_tree():
		cell.grab_focus.call_deferred()


func _on_vibration_changed(_enabled: bool) -> void:
	_refresh_all()


func _on_input_device_changed(_device: String) -> void:
	_update_prompt()


func _on_reset_pressed() -> void:
	if InputConfigSystem.is_listening():
		InputConfigSystem.cancel_listen()
	AudioManager.play_sfx("ui_equip", 0.04)
	var res: Dictionary = InputConfigSystem.reset_defaults()
	_last_status = str(res.get("message", "已恢复默认按键"))
	if _status_label != null:
		_status_label.text = _last_status
		_status_label.add_theme_color_override("font_color", Color(0.70, 0.92, 0.70, 1.0))
	status_changed.emit(_last_status)
	_refresh_all()


func _on_vibration_pressed() -> void:
	if InputConfigSystem.is_listening():
		return
	var enabled: bool = InputConfigSystem.toggle_vibration()
	AudioManager.play_sfx("ui_click", 0.04)
	_last_status = "手柄震动：%s" % ("开" if enabled else "关")
	if _status_label != null:
		_status_label.text = _last_status
	_refresh_all()


# ==================== Test / debug accessors ====================

func get_prompt_text() -> String:
	return _prompt_label.text if _prompt_label != null else ""


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func is_showing_listening_prompt() -> bool:
	return get_prompt_text().contains("请按新键")


func get_row_button(action: String, device: String) -> Button:
	if device == InputConfigSystem.DEVICE_KB:
		return _kb_buttons.get(action, null) as Button
	return _gp_buttons.get(action, null) as Button


func get_action_buttons(action: String) -> Dictionary:
	return {"kb": _kb_buttons.get(action, null), "gp": _gp_buttons.get(action, null)}


func get_row_count() -> int:
	return _rows.size()


func get_rows_data() -> Dictionary:
	var out: Dictionary = {}
	for aid in _rows.keys():
		var kb_btn: Button = _kb_buttons.get(aid, null) as Button
		var gp_btn: Button = _gp_buttons.get(aid, null) as Button
		var name_lbl: Label = _name_labels.get(aid, null) as Label
		out[str(aid)] = {
			"name": name_lbl.text if name_lbl != null else "",
			"kb_text": kb_btn.text if kb_btn != null else "",
			"gp_text": gp_btn.text if gp_btn != null else "",
			"kb_button": kb_btn,
			"gp_button": gp_btn,
		}
	return out


func get_reset_button() -> Button:
	return _btn_reset


func get_vibration_button() -> Button:
	return _btn_vibrate


func simulate_cell_click(action: String, device: String) -> void:
	_on_binding_pressed(action, device)


func focus_first_binding() -> void:
	if _kb_buttons.is_empty():
		return
	var ids: Array[String] = InputConfigSystem.get_action_ids()
	var first: Button = _kb_buttons.get(ids[0], null) as Button
	if first != null:
		first.grab_focus()
