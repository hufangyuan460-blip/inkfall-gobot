extends CanvasLayer
class_name MusicianDialog
## 营地「断琴盲女」交互面板：依带回的独一装备 / 残碑残卷拨弦吐露往事碎片（数据驱动 npcs.json），可回看残卷。

signal dialog_opened()
signal dialog_closed()
signal lore_review_requested()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.74)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.97)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

var _backdrop: ColorRect
var _progress_label: Label
var _line_label: Label
var _owned_label: Label
var _fragments: Array[String] = []
var _fragment_cursor: int = 0
var _last_dialogue_text: String = ""
var _btn_lore: Button = null
var _btn_next: Button = null
var _btn_close: Button = null


func _ready() -> void:
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible

func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)


func open_dialog() -> void:
	if is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("musician_open")
	AudioManager.play_sfx("ui_click", 0.04)
	_build_fragments()
	_fragment_cursor = 0
	_apply_fragment(0)
	_refresh_progress()
	if _btn_lore != null:
		_btn_lore.text = "回看残卷 (%d/%d)" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	dialog_opened.emit()
	_focus_musician_default.call_deferred()


func _focus_musician_default() -> void:
	if not is_open():
		return
	if _btn_next != null:
		_btn_next.grab_focus()


## LB/RB：切上一段 / 下一段往事
func cycle_tab(dir: int) -> void:
	if not is_open() or _fragments.is_empty():
		return
	AudioManager.play_sfx("ui_click", 0.04)
	_apply_fragment(_fragment_cursor + (1 if dir >= 0 else -1))


func close_dialog() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("musician_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	dialog_closed.emit()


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
	_backdrop.name = "MusicianBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "MusicianFrame"
	frame.position = Vector2(36.0, 22.0)
	frame.size = Vector2(408.0, 226.0)
	frame.add_theme_stylebox_override("panel", _style(COLOR_INK_BASE, Color(0.62, 0.74, 0.78, 0.85), 6.0))
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 5)
	frame.add_child(root_v)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)
	var icon: TextureRect = TextureRect.new()
	icon.custom_minimum_size = Vector2(26.0, 26.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = load("res://assets/sprites/bosses_npcs/npc_blind_musician.png")
	header.add_child(icon)
	var title: Label = Label.new()
	title.text = "断 琴 盲 女 · 拨 弦 听 旧"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(title)
	var btn_close: Button = Button.new()
	btn_close.name = "MusicianCloseButton"
	btn_close.text = "离开 [Esc]"
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	btn_close.add_theme_font_size_override("font_size", 7)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_dialog)
	header.add_child(btn_close)
	_btn_close = btn_close

	_progress_label = Label.new()
	_progress_label.add_theme_font_size_override("font_size", 8)
	_progress_label.add_theme_color_override("font_color", Color(0.80, 0.84, 0.82, 0.95))
	root_v.add_child(_progress_label)

	var line_panel: PanelContainer = PanelContainer.new()
	line_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	line_panel.add_theme_stylebox_override("panel", _style(COLOR_INK_CARD, COLOR_BORDER_COOL, 6.0))
	root_v.add_child(line_panel)
	_line_label = Label.new()
	_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line_label.add_theme_font_size_override("font_size", 9)
	_line_label.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	line_panel.add_child(_line_label)

	_owned_label = Label.new()
	_owned_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_owned_label.add_theme_font_size_override("font_size", 7)
	_owned_label.add_theme_color_override("font_color", Color(0.68, 0.76, 0.78, 0.90))
	root_v.add_child(_owned_label)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	root_v.add_child(row)
	var btn_next: Button = Button.new()
	btn_next.name = "BtnNextFragment"
	btn_next.text = "拨弦 · 听下一段往事"
	btn_next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_next.add_theme_font_size_override("font_size", 8)
	btn_next.focus_mode = Control.FOCUS_ALL
	btn_next.pressed.connect(func() -> void: next_fragment())
	row.add_child(btn_next)
	_btn_next = btn_next
	var btn_lore: Button = Button.new()
	_btn_lore = btn_lore
	btn_lore.name = "BtnLoreReview"
	btn_lore.text = "回看残卷 (%d/%d)" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	btn_lore.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_lore.add_theme_font_size_override("font_size", 8)
	btn_lore.focus_mode = Control.FOCUS_ALL
	btn_lore.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		lore_review_requested.emit()
	)
	row.add_child(btn_lore)


func _build_fragments() -> void:
	_fragments.clear()
	var def: Dictionary = DataLoader.get_npc_def("npc_blind_musician")
	var lines: Dictionary = def.get("musician_lines", {}) as Dictionary
	var owned_uniques: Array[String] = []
	var all_eq: Array[Dictionary] = DataLoader.get_equipment_items("ch1")
	for eq in all_eq:
		if bool(eq.get("is_unique", false)):
			var iid: String = str(eq.get("id", ""))
			if InventorySystem.has_owned_item_id(iid):
				owned_uniques.append(iid)
	for iid in owned_uniques:
		var key: String = "unique_%s" % iid
		if lines.has(key):
			_fragments.append(str(lines[key]))
	for entry in DataLoader.get_lore_entries():
		var lid: String = str(entry.get("id", ""))
		if GameState.is_lore_collected(lid):
			var order_key: String = "lore_%d" % int(entry.get("order", 0))
			if lines.has(order_key):
				_fragments.append(str(lines[order_key]))
	if _fragments.is_empty():
		_fragments.append(str(lines.get("none", "「行囊里还没有旧物在响。」")))
	_owned_label.text = "已识得独一遗物 %d 件 · 已收录残碑残卷 %d / %d" % [
		owned_uniques.size(), GameState.get_collected_lore_count(), GameState.get_lore_total()
	]


func _refresh_progress() -> void:
	var def: Dictionary = DataLoader.get_npc_def("npc_blind_musician")
	var plines: Dictionary = def.get("progress_lines", {}) as Dictionary
	var lore_cnt0: int = GameState.get_collected_lore_count()
	var total0: int = GameState.get_lore_total()
	_progress_label.text = "残碑/残卷：%d / %d（还差 %d） · 往事碎片：%d 段" % [lore_cnt0, total0, maxi(0, total0 - lore_cnt0), _fragments.size()]


func _apply_fragment(idx: int) -> void:
	if _fragments.is_empty():
		return
	_fragment_cursor = posmod(idx, _fragments.size())
	_last_dialogue_text = _fragments[_fragment_cursor]
	_line_label.text = _last_dialogue_text


func next_fragment() -> String:
	if _fragments.is_empty():
		_build_fragments()
	AudioManager.play_sfx("ui_click", 0.05, 0.6)
	_apply_fragment(_fragment_cursor + 1)
	return _last_dialogue_text


func get_fragments() -> Array[String]:
	return _fragments.duplicate()


func get_last_dialogue_text() -> String:
	return _last_dialogue_text
