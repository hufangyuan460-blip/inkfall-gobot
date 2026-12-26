extends Node2D
class_name NpcActor
## 营地 NPC 交互点（失名铸匠 / 断琴盲女）：T-043 2× 精绘 88px 坐姿立绘（scale=0.5）+ 柔和暖光 + [E] 交互提示。
## 逻辑像素高度严格 44px（明显矮于 56px 站立主角），提示框经 WorldHintClamp 限在 480×270 视口内不裁切。

signal npc_interacted(npc_id: String)

const INTERACT_RADIUS: float = 42.0
const HINT_MARGIN: float = 4.0
## T-043：全部 2× 升级资产统一以 scale=0.5 渲染，逻辑屏幕高度与 1× 原尺寸一致
const ART_2X_SCALE: float = 0.5

var npc_id: String = "npc_blacksmith"
var display_name: String = "失名铸匠"
var _player_near: bool = false
var _hint: PanelContainer = null
var _sprite: Sprite2D = null
var _time: float = 0.0
var _sprite_height: float = 44.0
var _hint_label: Label = null
var _contact_shadow: Sprite2D = null
var _accent_glow: SoftGlowFlicker = null
var _contrast_meta: Dictionary = {}


func configure(cfg: Dictionary) -> void:
	npc_id = str(cfg.get("id", "npc_blacksmith"))
	var def: Dictionary = DataLoader.get_npc_def(npc_id)
	display_name = str(def.get("name", "NPC"))
	global_position = Vector2(float(cfg.get("x", 140.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("npcs")
	var def: Dictionary = DataLoader.get_npc_def(npc_id)
	var tex: Texture2D = null
	var sp_path: String = str(def.get("sprite_path", ""))
	if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
		tex = load(sp_path) as Texture2D
	if tex == null:
		return
	# 运行期贴图由 tools/build_actors_2x.py 统一重建为 2× 精绘 88px（硬边/≤28 色/#161b22 描边）
	# 运行期 scale=0.5，逻辑显示高度仍为 44px，脚底锚定 node 原点
	var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
	_sprite_height = float(tex.get_height()) * ART_2X_SCALE
	_sprite = Sprite2D.new()
	_sprite.name = "NpcSprite"
	_sprite.texture = tex
	_sprite.centered = false
	_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
	_sprite.position = Vector2(-logical_w * 0.5, -_sprite_height)
	_sprite.modulate = Color(1.0, 0.99, 0.97, 1.0)
	_sprite.z_index = 1
	# 脚下接触阴影（柔和径向暗斑，不与背景融成一片；按逻辑尺寸计算，与 1× 版本等大）
	_contact_shadow = Sprite2D.new()
	_contact_shadow.name = "NpcContactShadow"
	_contact_shadow.texture = VfxTextures.get_radial_glow()
	_contact_shadow.position = Vector2(0.0, -1.5)
	var shadow_w: float = maxf(20.0, logical_w * 1.12)
	var shadow_h: float = maxf(5.0, _sprite_height * 0.22)
	_contact_shadow.scale = Vector2(shadow_w / 96.0, shadow_h / 96.0)
	_contact_shadow.modulate = Color(0.02, 0.026, 0.032, 0.86)
	_contact_shadow.z_index = -2
	add_child(_contact_shadow)
	add_child(_sprite)

	# 边缘微光：铸匠暖琥珀火光 / 盲女冷月白微光
	var is_musician: bool = npc_id.contains("blind_musician")
	var accent_col: Color = Color(0.78, 0.88, 1.0, 1.0) if is_musician else Color(1.0, 0.72, 0.38, 1.0)
	_accent_glow = SoftGlowFlicker.new()
	_accent_glow.name = "NpcEdgeAccentGlow"
	_accent_glow.position = Vector2(0.0, -_sprite_height * 0.62)
	_accent_glow.configure_glow(0.30 if is_musician else 0.34, VfxTextures.get_radial_glow(), Vector2(0.74, 0.88), accent_col, 2.8, 0.16)
	add_child(_accent_glow)
	_contrast_meta = {
		"outline_px": 1,
		"outline_color": Color(22.0 / 255.0, 27.0 / 255.0, 34.0 / 255.0, 1.0),
		"accent_color": accent_col,
		"edge_highlight_strength": 0.44 if is_musician else 0.46,
		"contrast": 1.20 if is_musician else 1.24,
		"contact_shadow": _contact_shadow != null,
		"shadow_size": Vector2(shadow_w, shadow_h),
		"style": "cold_moon_white" if is_musician else "warm_amber_forge",
		"art_scale": ART_2X_SCALE,
	}

	_hint = PanelContainer.new()
	_hint.name = "NpcHint"
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-52.0, -_sprite_height - 22.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.92)
	sb.border_color = Color(0.84, 0.63, 0.30, 0.90)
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
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()
	_clamp_hint()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s 对话 · %s" % [InputConfigSystem.get_action_glyph("interact"), display_name]


func get_visual_sprite() -> Sprite2D:
	return _sprite


func get_visual_height() -> float:
	return _sprite_height


func get_contrast_meta() -> Dictionary:
	return _contrast_meta.duplicate(true)


func get_contact_shadow() -> Sprite2D:
	return _contact_shadow


func get_accent_glow() -> SoftGlowFlicker:
	return _accent_glow


func get_hint_panel() -> PanelContainer:
	return _hint


func _hint_base_offset() -> Vector2:
	var w: float = 104.0
	if _hint != null:
		var sz: Vector2 = WorldHintClamp.measure(_hint)
		if sz.x > 1.0:
			w = sz.x
	return Vector2(-w * 0.5, -_sprite_height - 20.0)


func _clamp_hint() -> void:
	if _hint == null:
		return
	var off: Vector2 = _hint_base_offset()
	off.y += sin(_time * 3.2) * 1.3
	WorldHintClamp.apply(_hint, self, off, HINT_MARGIN)


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_clamp_hint()


func try_interact() -> bool:
	if not _player_near:
		return false
	AudioManager.play_sfx("ui_click", 0.05)
	npc_interacted.emit(npc_id)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
	if _sprite != null:
		_sprite.position.y = -_sprite_height + sin(_time * 1.8) * 0.8
