extends CanvasLayer
class_name LorePanel
## 残碑 · 残卷回看面板（8 块收集，暗黑水墨 70/20/10 配色；打开时暂停游戏）。

signal panel_opened()
signal panel_closed()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.74)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.97)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)

var _backdrop: ColorRect
var _progress_label: Label
var _list_vbox: VBoxContainer
var _rows: Array[PanelContainer] = []
var _btn_close: Button = null


func _ready() -> void:
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	GameState.lore_collected.connect(_on_lore_changed)


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if GameState.lore_collected.is_connected(_on_lore_changed):
		GameState.lore_collected.disconnect(_on_lore_changed)


func _on_lore_changed(_lore_id: String) -> void:
	if is_open():
		refresh()


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_panel() -> void:
	if is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("lore_panel_open")
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()
	panel_opened.emit()
	_focus_lore_default.call_deferred()


func _focus_lore_default() -> void:
	if not is_open():
		return
	if _btn_close != null:
		_btn_close.grab_focus()


func close_panel() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("lore_panel_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	panel_closed.emit()


func _style(bg: Color, border: Color, pad: float = 5.0) -> StyleBoxFlat:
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
	_backdrop.name = "LoreBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "LoreFrame"
	frame.position = Vector2(26.0, 18.0)
	frame.size = Vector2(428.0, 234.0)
	frame.add_theme_stylebox_override("panel", _style(COLOR_INK_BASE, COLOR_BORDER_COOL, 6.0))
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	frame.add_child(root_v)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "残 碑 · 残 卷"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(title)

	_progress_label = Label.new()
	_progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_label.add_theme_font_size_override("font_size", 8)
	_progress_label.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	header.add_child(_progress_label)

	var btn_close: Button = Button.new()
	btn_close.name = "LoreCloseButton"
	btn_close.text = "关闭 [Esc]"
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	btn_close.add_theme_font_size_override("font_size", 7)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_panel)
	header.add_child(btn_close)
	_btn_close = btn_close

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	root_v.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 4)
	scroll.add_child(_list_vbox)


func refresh() -> void:
	if _list_vbox == null:
		return
	for c in _list_vbox.get_children():
		c.queue_free()
	_rows.clear()
	var entries: Array[Dictionary] = DataLoader.get_lore_entries()
	_progress_label.text = "已收集 %d / %d" % [GameState.get_collected_lore_count(), entries.size()]
	for entry in entries:
		var lid: String = str(entry.get("id", ""))
		var got: bool = GameState.is_lore_collected(lid)
		var row: PanelContainer = PanelContainer.new()
		row.name = "LoreRow_%s" % lid
		row.custom_minimum_size = Vector2(0.0, 34.0)
		row.focus_mode = Control.FOCUS_ALL
		row.mouse_filter = Control.MOUSE_FILTER_STOP
		var border: Color = COLOR_AMBER if got else Color(0.28, 0.35, 0.38, 0.70)
		row.add_theme_stylebox_override("panel", _style(COLOR_INK_CARD if got else Color(0.055, 0.068, 0.082, 0.86), border, 3.0))
		row.focus_entered.connect(func() -> void:
			row.add_theme_stylebox_override("panel", _style(Color(0.15, 0.18, 0.20, 0.98), Color(0.96, 0.84, 0.52, 1.0), 3.0))
		)
		row.focus_exited.connect(func() -> void:
			row.add_theme_stylebox_override("panel", _style(COLOR_INK_CARD if got else Color(0.055, 0.068, 0.082, 0.86), border, 3.0))
		)
		var hb: HBoxContainer = HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(22.0, 22.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = IconLibrary.get_scroll_icon() if str(entry.get("kind", "stele")) == "scroll" else IconLibrary.get_stele_icon()
		icon.modulate = Color(1.0, 1.0, 1.0, 0.95) if got else Color(0.35, 0.40, 0.43, 0.60)
		hb.add_child(icon)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)
		var tl: Label = Label.new()
		tl.text = ("%d. %s" % [int(entry.get("order", 0)), str(entry.get("title", lid))]) if got else ("%d. ？？？ · 尚未寻得" % int(entry.get("order", 0)))
		tl.add_theme_font_size_override("font_size", 8)
		tl.add_theme_color_override("font_color", COLOR_AMBER if got else Color(0.58, 0.66, 0.70, 0.85))
		vb.add_child(tl)
		var dl: Label = Label.new()
		dl.text = str(entry.get("text", "")) if got else "残碑隐于山门雾中，探索旧观可寻回此段旧事。"
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.add_theme_font_size_override("font_size", 7)
		dl.add_theme_color_override("font_color", COLOR_PAPER_WHITE if got else Color(0.48, 0.56, 0.60, 0.78))
		vb.add_child(dl)
		_list_vbox.add_child(row)
		_rows.append(row)
