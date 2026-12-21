extends Node2D
class_name SkillScrollProp
## 序章第 3 幕暗室残简：交互后立刻解锁第一个主动墨技「墨波」（Q / 1），补满墨意并给出极简按键提示。
## 使用新切出的主动墨技图标作为残简视觉核心，彻底删除占位矩形绘制。

signal scroll_collected(skill_id: String)

const INTERACT_RADIUS: float = 36.0
const ICON_SIZE: float = 26.0

var scroll_id: String = "pro_act3_ink_wave_scroll"
var world_id: String = ""
var skill_id: String = "skill_ink_wave"
var label_text: String = "残简 · 墨波"
var is_collected: bool = false
var _hint: PanelContainer
var _player_near: bool = false
var _time: float = 0.0
var _icon: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _hint_label: Label = null


func configure(cfg: Dictionary) -> void:
	scroll_id = str(cfg.get("id", "pro_act3_ink_wave_scroll"))
	skill_id = str(cfg.get("skill_id", "skill_ink_wave"))
	label_text = str(cfg.get("label", "残简 · 墨波"))
	global_position = Vector2(float(cfg.get("x", 518.0)), float(cfg.get("y", 230.0)))
	world_id = GameState.make_world_id("scroll", scroll_id, GameState.current_room_id)
	is_collected = ActiveSkillSystem.is_skill_unlocked(skill_id) or GameState.is_world_consumed(world_id)


func _ready() -> void:
	_build_visuals()
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 22
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-46.0, -52.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.088, 0.90)
	sb.border_color = Color(0.36, 0.72, 0.68, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_hint.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.62, 0.94, 0.90, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()
	if is_collected:
		if _hint != null:
			_hint.visible = false
		if _icon != null:
			_icon.visible = false
		if _glow != null:
			_glow.visible = false
	queue_redraw()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s 研读 %s" % [InputConfigSystem.get_action_glyph("interact"), label_text]


func _build_visuals() -> void:
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -14.0)
	_glow.configure_glow(0.32, VfxTextures.get_radial_glow(), Vector2(0.52, 0.52), Color(0.40, 0.80, 0.78, 1.0), 4.2, 0.20)
	add_child(_glow)

	var tex: Texture2D = IconLibrary.get_skill_icon(skill_id)
	if tex == null:
		return
	_icon = Sprite2D.new()
	_icon.name = "SkillIconSprite"
	_icon.texture = tex
	var sc: float = ICON_SIZE / float(maxi(1, tex.get_width()))
	_icon.scale = Vector2(sc, sc)
	_icon.position = Vector2(0.0, -14.0)
	add_child(_icon)


func get_visual_sprite() -> Sprite2D:
	return _icon


func set_player_near(near: bool) -> void:
	_player_near = near and not is_collected
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -52.0 + sin(_time * 3.4) * 1.2))


func try_collect() -> bool:
	if is_collected or not _player_near:
		return false
	is_collected = true
	GameState.mark_world_consumed(world_id if not world_id.is_empty() else GameState.make_world_id("scroll", scroll_id, GameState.current_room_id))
	if _hint != null:
		_hint.visible = false
	if _icon != null:
		_icon.visible = false
	if _glow != null:
		_glow.visible = false
	ActiveSkillSystem.unlock_ink_art(skill_id, true)
	GameState.add_ink_intent(100.0)
	AudioManager.play_sfx("ui_equip", 0.04, 1.0)
	var sk: Dictionary = DataLoader.get_active_skill(skill_id)
	StoryToast.show_lamp_tip("习得主动墨技「%s」· 按住 %s 组合键施展" % [str(sk.get("name", skill_id)), InputConfigSystem.get_action_glyph("skill_wheel")])
	scroll_collected.emit(skill_id)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	if not is_collected and _icon != null:
		_icon.position.y = -14.0 + sin(_time * 3.2) * 2.0
	if _hint != null and _hint.visible:
		_clamp_hint()


func _draw() -> void:
	if is_collected:
		return
	# 极简宣纸卷轴底衬（非道具占位，仅托住新技能图标）
	draw_rect(Rect2(-16.0, -26.0, 32.0, 24.0), Color(0.88, 0.85, 0.76, 0.16), true)
	draw_rect(Rect2(-16.0, -26.0, 32.0, 24.0), Color(0.72, 0.80, 0.78, 0.45), false, 1.0)
