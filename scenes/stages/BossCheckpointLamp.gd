extends Node2D
class_name BossCheckpointLamp
## 《墨劫》V8 Boss 门前固定存档点（前哨灯台 / 引魂灯）：
## - 固定放置于每个 Boss / 精英 Boss 房入口前（rooms.json boss_checkpoint 数据驱动）；
## - 交互打开完整 3 槽位存档菜单（可休整并存盘）；Boss 战进行中交互被拒并提示「劫战未歇，不可落灯」。

signal lamp_interacted

const INTERACT_RADIUS: float = 46.0
const PROP_TEXTURE_PATH: String = "res://assets/sprites/props/shrine-lamp-prop.png"

var label: String = "前哨灯台"
var _player_near: bool = false
var _hint: PanelContainer = null
var _hint_label: Label = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _time: float = 0.0
var _last_state: String = "idle"


func configure(cfg: Dictionary) -> void:
	label = str(cfg.get("label", "前哨灯台"))
	global_position = Vector2(float(cfg.get("x", 66.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("boss_checkpoint")
	_glow = SoftGlowFlicker.new()
	_glow.name = "CheckpointGlow"
	_glow.position = Vector2(0.0, -26.0)
	_glow.configure_glow(0.38, VfxTextures.get_radial_glow(), Vector2(0.86, 1.0), Color(1.0, 0.78, 0.42, 1.0), 2.8, 0.18)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "CheckpointLampSprite"
	if ResourceLoader.exists(PROP_TEXTURE_PATH):
		_sprite.texture = load(PROP_TEXTURE_PATH)
		_sprite.region_enabled = true
		_sprite.region_rect = Rect2(0, 0, 32, 48)
	else:
		_sprite.texture = VfxTextures.get_radial_glow()
		_sprite.scale = Vector2(0.5, 0.7)
	_sprite.centered = true
	_sprite.offset = Vector2(0.0, -24.0)
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.name = "CheckpointHint"
	_hint.visible = false
	_hint.z_index = 24
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-58.0, -76.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.92)
	sb.border_color = Color(0.84, 0.63, 0.30, 0.92)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_hint.add_theme_stylebox_override("panel", sb)
	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_font_size_override("font_size", 8)
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()


func _exit_tree() -> void:
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label == null:
		return
	if GameState.is_boss_fight_active():
		_hint_label.text = GameState.SAVE_BLOCKED_BOSS_REASON
		_hint_label.add_theme_color_override("font_color", Color(0.92, 0.42, 0.30, 0.98))
	else:
		_hint_label.text = "%s 落灯存档 · %s" % [InputConfigSystem.get_action_glyph("interact"), label]
		_hint_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_refresh_hint_text()
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -78.0 + sin(_time * 3.2) * 1.3))


func is_player_near() -> bool:
	return _player_near


func get_hint_text() -> String:
	return _hint_label.text if _hint_label != null else ""


func try_interact() -> bool:
	if not _player_near:
		return false
	if GameState.is_boss_fight_active():
		_last_state = "blocked_boss_fight"
		AudioManager.play_sfx("ui_click", 0.04)
		GameState.toast_requested.emit(GameState.SAVE_BLOCKED_BOSS_REASON)
		StoryToast.show_notice(GameState.SAVE_BLOCKED_BOSS_REASON, Color(0.92, 0.42, 0.30, 1.0))
		return false
	_last_state = "interacted"
	AudioManager.play_sfx("ui_click", 0.04)
	lamp_interacted.emit()
	return true


func get_last_state() -> String:
	return _last_state


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
