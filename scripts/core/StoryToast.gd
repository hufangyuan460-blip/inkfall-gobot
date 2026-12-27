extends CanvasLayer
## 《墨劫》轻量级叙事与提示层（Autoload）：
## - 房间进场诗句、装备精通遗言（epitaph）朱砂横幅、引魂灯微光提示；
## - 全程 MOUSE_FILTER_IGNORE，绝不阻塞任何操作、移动或鼠标挥砍。

signal message_shown(kind: String, text: String)

var _root: Control
var _poem_panel: PanelContainer
var _poem_label: Label
var _poem_tween: Tween = null

var _epitaph_panel: PanelContainer
var _epitaph_title: Label
var _epitaph_body: Label
var _epitaph_tween: Tween = null

var _last_shown_text: String = ""


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "StoryToastRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	# 1. 上方轻量诗句 / 灯火提示条
	_poem_panel = PanelContainer.new()
	_poem_panel.name = "RoomPoemPanel"
	_poem_panel.visible = false
	_poem_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poem_panel.position = Vector2(64, 57)
	_poem_panel.custom_minimum_size = Vector2(300, 22)
	var poem_sb: StyleBoxFlat = StyleBoxFlat.new()
	poem_sb.bg_color = Color(0.055, 0.072, 0.090, 0.82)
	poem_sb.border_color = Color(0.42, 0.52, 0.56, 0.65)
	poem_sb.set_border_width_all(1)
	poem_sb.set_corner_radius_all(2)
	poem_sb.content_margin_left = 10.0
	poem_sb.content_margin_right = 10.0
	poem_sb.content_margin_top = 4.0
	poem_sb.content_margin_bottom = 4.0
	_poem_panel.add_theme_stylebox_override("panel", poem_sb)

	_poem_label = Label.new()
	_poem_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_poem_label.custom_minimum_size.x = 280
	_poem_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_poem_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_poem_label.add_theme_color_override("font_color", Color(0.92, 0.89, 0.83, 1.0))
	_poem_panel.add_child(_poem_label)
	_root.add_child(_poem_panel)

	# 2. 装备精通遗言朱砂横幅
	_epitaph_panel = PanelContainer.new()
	_epitaph_panel.name = "EpitaphBanner"
	_epitaph_panel.visible = false
	_epitaph_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_epitaph_panel.scale = Vector2.ONE * 0.80
	_epitaph_panel.position = Vector2(144, 54)
	var epi_sb: StyleBoxFlat = StyleBoxFlat.new()
	epi_sb.bg_color = Color(0.075, 0.062, 0.072, 0.92)
	epi_sb.border_color = Color(0.65, 0.48, 0.28, 0.92)
	epi_sb.set_border_width_all(1)
	epi_sb.set_corner_radius_all(2)
	epi_sb.content_margin_left = 10.0
	epi_sb.content_margin_right = 10.0
	epi_sb.content_margin_top = 5.0
	epi_sb.content_margin_bottom = 5.0
	_epitaph_panel.add_theme_stylebox_override("panel", epi_sb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.custom_minimum_size.x = 210
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 2)
	_epitaph_panel.add_child(vbox)

	_epitaph_title = Label.new()
	_epitaph_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_epitaph_title.add_theme_font_size_override("font_size", 12)
	_epitaph_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_epitaph_title.add_theme_color_override("font_color", Color(0.92, 0.68, 0.42, 1.0))
	vbox.add_child(_epitaph_title)

	_epitaph_body = Label.new()
	_epitaph_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_epitaph_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_epitaph_body.add_theme_font_size_override("font_size", 12)
	_epitaph_body.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86, 1.0))
	vbox.add_child(_epitaph_body)

	_root.add_child(_epitaph_panel)


func get_last_shown_text() -> String:
	return _last_shown_text


func dismiss_all() -> void:
	if _poem_tween != null and _poem_tween.is_valid():
		_poem_tween.kill()
	if _epitaph_tween != null and _epitaph_tween.is_valid():
		_epitaph_tween.kill()
	if _poem_panel != null:
		_poem_panel.visible = false
		_poem_panel.modulate.a = 0.0
	if _epitaph_panel != null:
		_epitaph_panel.visible = false
		_epitaph_panel.modulate.a = 0.0


func show_room_poem(room_id: String, trigger: String = "on_enter") -> void:
	# V8：一次性剧情触发点写入 consumed_world_ids，重复切图/读档/休整不再重放
	if not GameState.consume_story_trigger_once(room_id, trigger):
		return
	var entry: Dictionary = DataLoader.get_story_text(room_id, trigger)
	if entry.is_empty():
		return
	var lines: Array = entry.get("lines", []) as Array
	if lines.is_empty():
		return
	var joined: String = "\n".join(PackedStringArray(lines.map(func(v: Variant) -> String: return str(v))))
	_show_top_banner(joined, Color(0.88, 0.86, 0.80, 1.0), 2.2, "poem")


func show_lamp_tip(text: String) -> void:
	if text.is_empty():
		return
	_show_top_banner("◈ %s" % text, Color(0.94, 0.80, 0.54, 1.0), 2.6, "lamp")


func show_notice(text: String, tint: Color = Color(0.86, 0.90, 0.88, 1.0)) -> void:
	if text.is_empty():
		return
	_show_top_banner(text, tint, 2.4, "notice")


# Explicit wrapping avoids the transient one-glyph-wide minimum height on first show.
func _epitaph_lines(value: String, columns: int = 21) -> String:
	var lines := PackedStringArray()
	for part in value.split("\n"):
		while part.length() > columns:
			var cut := columns
			for i in range(columns - 1, columns / 2, -1):
				if part[i] in "，。？！、· ":
					cut = i + 1
					break
			lines.append(part.left(cut).strip_edges())
			part = part.substr(cut)
		lines.append(part.strip_edges())
	return "\n".join(lines)


func show_epitaph(item_name: String, epitaph: String, passive_name: String) -> void:
	if _epitaph_panel == null:
		return
	var title := "%s已精通  ·  解锁「%s」" % [item_name, passive_name]
	var line := epitaph if not epitaph.is_empty() else "器魂归心，招意永存。"
	_epitaph_title.text = _epitaph_lines(title)
	_epitaph_body.text = _epitaph_lines(line)
	_last_shown_text = "%s %s" % [title, line]
	_epitaph_panel.reset_size()
	_epitaph_panel.position.x = roundf(240.0 - _epitaph_panel.size.x * _epitaph_panel.scale.x * 0.5)
	_epitaph_panel.visible = true
	_epitaph_panel.modulate.a = 0.0
	if _epitaph_tween != null and _epitaph_tween.is_valid():
		_epitaph_tween.kill()
	_epitaph_tween = create_tween()
	_epitaph_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_epitaph_tween.tween_property(_epitaph_panel, "modulate:a", 1.0, 0.25)
	_epitaph_tween.tween_interval(3.4)
	_epitaph_tween.tween_property(_epitaph_panel, "modulate:a", 0.0, 0.45)
	_epitaph_tween.tween_callback(func() -> void:
		_epitaph_panel.visible = false
	)
	message_shown.emit("epitaph", _last_shown_text)


func _show_top_banner(text: String, color: Color, hold_sec: float, kind: String) -> void:
	if _poem_panel == null:
		return
	_last_shown_text = text
	_poem_label.text = text
	_poem_panel.reset_size.call_deferred()
	_poem_label.add_theme_color_override("font_color", color)
	_poem_panel.visible = true
	_poem_panel.modulate.a = 0.0
	if _poem_tween != null and _poem_tween.is_valid():
		_poem_tween.kill()
	_poem_tween = create_tween()
	_poem_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_poem_tween.tween_property(_poem_panel, "modulate:a", 1.0, 0.22)
	_poem_tween.tween_interval(hold_sec)
	_poem_tween.tween_property(_poem_panel, "modulate:a", 0.0, 0.42)
	_poem_tween.tween_callback(func() -> void:
		_poem_panel.visible = false
	)
	message_shown.emit(kind, text)
