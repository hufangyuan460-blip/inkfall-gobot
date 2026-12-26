extends Node2D
class_name ChapterGate
## 第一章断桥末端的「第二章 · 内观·藏讳」封印门：
## - 击败守桥人·墨蛟后封印开启（GameState.chapter2_seal_opened）；
## - 交互显示第二章预留提示并存盘，不崩；未开启时显示封印提示。

signal seal_gate_interacted(opened: bool)

const INTERACT_RADIUS: float = 42.0
const ART_2X_SCALE: float = 0.5

var gate_id: String = "ch2_seal_gate"
var label: String = "第二章 · 内观·藏讳（封印门）"
var trigger_key: String = "chapter2_seal"
var _player_near: bool = false
var _hint: PanelContainer = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	gate_id = str(cfg.get("id", "ch2_seal_gate"))
	label = str(cfg.get("label", "第二章 · 内观·藏讳（封印门）"))
	trigger_key = str(cfg.get("unlock_trigger", "chapter2_seal"))
	global_position = Vector2(float(cfg.get("x", 920.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("chapter_gates")
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -38.0)
	_glow.configure_glow(0.30, VfxTextures.get_radial_glow(), Vector2(0.86, 1.0), Color(0.96, 0.84, 0.60, 1.0), 2.6, 0.16)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "ChapterGateSprite"
	_sprite.centered = false
	var tex: Texture2D = IconLibrary.get_prop_texture("old_stele")
	if tex != null:
		_sprite.texture = tex
		_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
		var logical_h: float = float(tex.get_height()) * ART_2X_SCALE
		_sprite.position = Vector2(-logical_w * 0.5, -logical_h)
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-92.0, -86.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.94)
	sb.border_color = Color(0.88, 0.56, 0.32, 0.94)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_hint.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_sync_visual()


func _on_input_device_changed(_device: String) -> void:
	_sync_visual()


func _sync_visual() -> void:
	var opened: bool = GameState.is_chapter2_seal_opened()
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.96, 0.88, 1.0) if opened else Color(0.70, 0.74, 0.78, 0.92)
	if _glow != null:
		_glow.visible = opened
	if _hint != null:
		var lbl: Label = _hint.get_node_or_null("HintLabel") as Label
		if lbl != null:
			var glyph: String = InputConfigSystem.get_action_glyph("interact")
			lbl.text = ("%s 进入 · %s" % [glyph, label]) if opened else ("%s（封印未解）" % label)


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
	var off: Vector2 = Vector2(-sz.x * 0.5, -78.0 + sin(_time * 3.2) * 1.3)
	WorldHintClamp.apply(_hint, self, off)


func try_interact() -> bool:
	if not _player_near:
		return false
	var opened: bool = GameState.is_chapter2_seal_opened()
	if opened:
		AudioManager.play_sfx("ui_equip", 0.05)
		StoryToast.show_room_poem(GameState.current_room_id, "ch2_seal_open")
		StoryToast.show_notice("第二章「内观·藏讳」已解锁 · 后续章节内容待续，封印门后白纸微光渐亮。", Color(0.92, 0.84, 0.64, 1.0))
		GameState.toast_requested.emit("第二章「内观·藏讳」入口已开启（预留）")
	else:
		AudioManager.play_sfx("ui_click", 0.05)
		StoryToast.show_room_poem(GameState.current_room_id, "ch2_seal_locked")
		StoryToast.show_notice("封印门纹丝不动：先击败守桥人·墨蛟，取回赤印与旧封条。", Color(0.86, 0.44, 0.30, 1.0))
	seal_gate_interacted.emit(opened)
	_sync_visual()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
