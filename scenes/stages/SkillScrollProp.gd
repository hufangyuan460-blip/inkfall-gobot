extends Node2D
class_name SkillScrollProp
## 序章第 3 幕暗室残简：交互后立刻解锁第一个主动墨技「墨波」（Q / 1），补满墨意并给出极简按键提示。

signal scroll_collected(skill_id: String)

const INTERACT_RADIUS: float = 36.0

var scroll_id: String = "pro_act3_ink_wave_scroll"
var skill_id: String = "skill_ink_wave"
var label_text: String = "残简 · 墨波"
var is_collected: bool = false
var _hint: PanelContainer
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	scroll_id = str(cfg.get("id", "pro_act3_ink_wave_scroll"))
	skill_id = str(cfg.get("skill_id", "skill_ink_wave"))
	label_text = str(cfg.get("label", "残简 · 墨波"))
	global_position = Vector2(float(cfg.get("x", 518.0)), float(cfg.get("y", 230.0)))
	is_collected = ActiveSkillSystem.is_skill_unlocked(skill_id)


func _ready() -> void:
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 22
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-38.0, -48.0)
	var lbl: Label = Label.new()
	lbl.text = "[E] 研读 %s" % label_text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.62, 0.94, 0.90, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	queue_redraw()


func set_player_near(near: bool) -> void:
	_player_near = near and not is_collected
	if _hint != null:
		_hint.visible = _player_near


func try_collect() -> bool:
	if is_collected or not _player_near:
		return false
	is_collected = true
	if _hint != null:
		_hint.visible = false
	ActiveSkillSystem.unlock_ink_art(skill_id, true)
	GameState.add_ink_intent(100.0)
	AudioManager.play_sfx("ui_equip", 0.04, 1.0)
	var sk: Dictionary = DataLoader.get_active_skill(skill_id)
	StoryToast.show_lamp_tip("习得主动墨技「%s」· 按 [Q / 1] 远程挥出墨波" % str(sk.get("name", skill_id)))
	scroll_collected.emit(skill_id)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	if not is_collected:
		queue_redraw()
	if _hint != null and _hint.visible:
		_hint.position.y = -48.0 + sin(_time * 3.4) * 1.2


func _draw() -> void:
	if is_collected:
		return
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.5)
	var y_off: float = -12.0 + sin(_time * 3.2) * 2.0
	draw_circle(Vector2(0, y_off), 12.0 * pulse, Color(0.36, 0.72, 0.68, 0.28))
	draw_rect(Rect2(-8, y_off - 4, 16, 8), Color(0.90, 0.86, 0.76, 0.96))
	draw_rect(Rect2(-10, y_off - 5, 3, 10), Color(0.36, 0.72, 0.68, 1.0))
	draw_rect(Rect2(7, y_off - 5, 3, 10), Color(0.36, 0.72, 0.68, 1.0))
