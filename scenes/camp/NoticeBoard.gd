extends Node2D
class_name NoticeBoard
## 荒灯亭山门残破告示牌：靠近显示 [E] 查看告示，交互触发 StoryToast 冰山叙事文本。

const INTERACT_RADIUS: float = 36.0
const ART_2X_SCALE: float = 0.5

var board_id: String = "ch1_gate_notice"
var trigger_key: String = "ch1_gate_notice"
var label_text: String = "残破告示"
var _hint: PanelContainer
var _hint_label: Label = null
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	board_id = str(cfg.get("id", "ch1_gate_notice"))
	trigger_key = str(cfg.get("trigger", board_id))
	label_text = str(cfg.get("label", "残破告示"))
	global_position = Vector2(float(cfg.get("x", 112.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 20
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-34.0, -60.0)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.95, 0.90, 0.78, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()
	_build_cutout()
	queue_redraw()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s %s" % [InputConfigSystem.get_action_glyph("interact"), label_text]


func _build_cutout() -> void:
	var tex: Texture2D = IconLibrary.get_prop_texture("broken_notice")
	if tex == null:
		return
	var sp: Sprite2D = Sprite2D.new()
	sp.name = "BrokenNoticeCutout"
	sp.texture = tex
	sp.centered = false
	var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
	var logical_h: float = float(tex.get_height()) * ART_2X_SCALE
	sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
	sp.position = Vector2(-logical_w * 0.5, -logical_h)
	sp.modulate = Color(0.88, 0.91, 0.90, 1.0)
	add_child(sp)


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var off: Vector2 = Vector2(-sz.x * 0.5, -62.0 + sin(_time * 3.2) * 1.2)
	WorldHintClamp.apply(_hint, self, off)


func try_read() -> bool:
	if not _player_near:
		return false
	AudioManager.play_sfx("ui_click", 0.05)
	StoryToast.show_room_poem(GameState.current_room_id, trigger_key)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()


func _draw() -> void:
	if get_node_or_null("BrokenNoticeCutout") != null:
		return
	# 破旧木桩 + 涂满浓墨的残破宣纸告示
	draw_rect(Rect2(-12, -32, 3, 32), Color(0.16, 0.14, 0.12, 1.0))
	draw_rect(Rect2(9, -32, 3, 32), Color(0.16, 0.14, 0.12, 1.0))
	draw_rect(Rect2(-14, -30, 28, 16), Color(0.20, 0.17, 0.14, 1.0))
	draw_rect(Rect2(-11, -28, 22, 12), Color(0.84, 0.80, 0.72, 0.92))
	# 模拟告示后半句被浓墨死死涂黑
	draw_line(Vector2(-8, -25), Vector2(6, -25), Color(0.18, 0.20, 0.22, 0.88), 1.4)
	draw_rect(Rect2(-8, -22, 17, 4), Color(0.05, 0.06, 0.08, 0.96))
	draw_circle(Vector2(2, -20), 3.0, Color(0.04, 0.05, 0.07, 0.96))
	# 檐顶微雪/青苔压边
	draw_line(Vector2(-15, -31), Vector2(15, -31), Color(0.42, 0.50, 0.52, 0.85), 2.0)
