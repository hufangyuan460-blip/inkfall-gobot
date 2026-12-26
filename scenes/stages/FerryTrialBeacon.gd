extends Node2D
class_name FerryTrialBeacon
## 「渡口试炼」可交互演武铜鼓/渡口试炼碑（挂接于 ch1_03 与 ch1_11_ghost_ferry_shoal）：
## - 玩家靠近按 [E] 即可开启可重复 3 波试炼，试炼中显示当前波次与剩余敌数，失败安全复位。

signal trial_requested()

const INTERACT_RADIUS: float = 42.0

var trial_id: String = "ch1_ferry_trial"
var _player_near: bool = false
var _trial_active: bool = false
var _hint: PanelContainer = null
var _hint_label: Label = null
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	trial_id = str(cfg.get("trial_id", "ch1_ferry_trial"))
	global_position = Vector2(float(cfg.get("x", 860.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var spr: Sprite2D = Sprite2D.new()
	spr.name = "TrialBeaconSprite"
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lamp_tex: Texture2D = UiThemeFactory.get_lamp_texture()
	if lamp_tex != null:
		spr.texture = lamp_tex
		spr.scale = Vector2(0.5, 0.5)
		spr.position = Vector2(0.0, -float(lamp_tex.get_height()) * 0.25)
		spr.modulate = Color(1.0, 0.72, 0.46, 1.0)
	add_child(spr)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = WorldHintClamp.HINT_Z_INDEX
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_hint, "hint")
	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_color_override("font_color", Color(0.98, 0.88, 0.68, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)
	_refresh_hint()


func set_trial_active(active: bool) -> void:
	_trial_active = active
	_refresh_hint()


func _refresh_hint() -> void:
	if _hint_label == null:
		return
	if _trial_active:
		_hint_label.text = "渡口试炼进行中"
	else:
		_hint_label.text = "%s 开启渡口试炼（3波·产墨晶与赤印钥碎片）" % InputConfigSystem.get_action_glyph("interact")


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_refresh_hint()
			var sz: Vector2 = WorldHintClamp.measure(_hint)
			WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -62.0))


func try_interact() -> bool:
	if not _player_near or _trial_active:
		return false
	trial_requested.emit()
	return true


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var pulse: float = 0.72 + 0.28 * sin(_time * 4.0)
	var col: Color = Color(0.95, 0.36, 0.22, 0.26 * pulse) if _trial_active else Color(0.92, 0.72, 0.36, 0.22 * pulse)
	draw_circle(Vector2(0.0, -34.0), 22.0 * pulse, col)
	draw_arc(Vector2(0.0, -34.0), 16.0, 0.0, TAU, 24, Color(0.92, 0.56, 0.30, 0.65), 1.5)
