extends Node2D
class_name BossCheckpointLamp
## 《墨劫》V8 Boss 门前固定存档点（前哨灯台 / 引魂灯）：
## - 固定放置于每个 Boss / 精英 Boss 房入口前（rooms.json boss_checkpoint 数据驱动）；
## - 交互打开完整 3 槽位存档菜单（可休整并存盘）；Boss 战进行中交互被拒并提示「劫战未歇，不可落灯」。

signal lamp_interacted

const INTERACT_RADIUS: float = 46.0
const PROP_TEXTURE_PATH: String = "res://assets/sprites/props/shrine-lamp-prop.png"
## T-043：全部 2× 升级资产统一以 scale=0.5 渲染，逻辑屏幕高度与 1× 原尺寸一致
const ART_2X_SCALE: float = 0.5

var label: String = "前哨灯台"
var _player_near: bool = false
var _hint: PanelContainer = null
var _hint_label: Label = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _point_light: WarmPointLight = null
var _embers: CPUParticles2D = null
var _time: float = 0.0
var _last_state: String = "idle"


func configure(cfg: Dictionary) -> void:
	label = str(cfg.get("label", "前哨灯台"))
	global_position = Vector2(float(cfg.get("x", 66.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("boss_checkpoint")
	var lamp_tex: Texture2D = UiThemeFactory.get_lamp_texture()
	var tex_h: float = float(lamp_tex.get_height()) if lamp_tex != null else 112.0
	var lamp_h: float = tex_h * ART_2X_SCALE
	var use_v2: bool = UiThemeFactory.get_lamp_texture_path() == UiThemeFactory.LAMP_V2_PATH
	_glow = SoftGlowFlicker.new()
	_glow.name = "CheckpointGlow"
	_glow.position = Vector2(0.0, -lamp_h * 0.52)
	_glow.configure_glow(0.56, VfxTextures.get_radial_glow(), Vector2(1.25, 1.42), Color(1.0, 0.74, 0.34, 1.0), 2.5, 0.18)
	add_child(_glow)

	_point_light = WarmPointLight.new()
	_point_light.name = "CheckpointPointLight"
	_point_light.position = Vector2(0.0, -lamp_h * 0.52)
	_point_light.configure_light(1.15, VfxTextures.get_radial_glow(), 1.55, Color(1.0, 0.74, 0.36, 1.0), 2.4, 0.16)
	_point_light.visible = true
	add_child(_point_light)

	_sprite = Sprite2D.new()
	_sprite.name = "CheckpointLampSprite"
	if lamp_tex != null:
		_sprite.texture = lamp_tex
		_sprite.centered = true
		_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		_sprite.offset = Vector2(0.0, -tex_h * 0.5)
		_sprite.modulate = Color(1.0, 0.96, 0.88, 1.0) if use_v2 else Color(1.10, 1.02, 0.88, 1.0)
		_sprite.set_meta("lamp_visual_height", lamp_h)
		_sprite.set_meta("lamp_uses_v2", use_v2)
	else:
		_sprite.texture = VfxTextures.get_radial_glow()
		_sprite.scale = Vector2(0.5, 0.7)
		_sprite.centered = true
		_sprite.offset = Vector2(0.0, -24.0)
	add_child(_sprite)

	_embers = CPUParticles2D.new()
	_embers.name = "CheckpointEmbers"
	_embers.texture = VfxTextures.get_spark_dot()
	_embers.position = Vector2(0.0, -lamp_h * 0.55)
	_embers.amount = 16
	_embers.lifetime = 1.9
	_embers.preprocess = 1.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(7.0, 4.0)
	_embers.direction = Vector2(0.0, -1.0)
	_embers.spread = 24.0
	_embers.gravity = Vector2(0.0, -12.0)
	_embers.initial_velocity_min = 7.0
	_embers.initial_velocity_max = 18.0
	_embers.scale_amount_min = 1.3
	_embers.scale_amount_max = 2.4
	_embers.color = Color(1.0, 0.76, 0.34, 0.9)
	_embers.emitting = true
	add_child(_embers)

	_hint = PanelContainer.new()
	_hint.name = "CheckpointHint"
	_hint.visible = false
	_hint.z_index = 24
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-58.0, -76.0)
	UiThemeFactory.apply_panel(_hint, "hint")
	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	GameState.unlock_teleport(GameState.current_room_id)
	GameState.light_current_lamp()
	AudioManager.play_sfx("ui_click", 0.04)
	lamp_interacted.emit()
	return true


func get_last_state() -> String:
	return _last_state


func get_point_light() -> PointLight2D:
	return _point_light


func get_ember_particles() -> CPUParticles2D:
	return _embers


func get_lamp_sprite_effective_height() -> float:
	if _sprite == null or _sprite.texture == null:
		return 0.0
	return float(_sprite.texture.get_height()) * absf(_sprite.scale.y)


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
