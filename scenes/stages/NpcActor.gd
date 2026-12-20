extends Node2D
class_name NpcActor
## 营地 NPC 交互点（失名铸匠 / 断琴盲女）：真实切图立绘 + 柔和暖光 + [E] 交互提示。

signal npc_interacted(npc_id: String)

const INTERACT_RADIUS: float = 42.0

var npc_id: String = "npc_blacksmith"
var display_name: String = "失名铸匠"
var _player_near: bool = false
var _hint: PanelContainer = null
var _sprite: Sprite2D = null
var _time: float = 0.0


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
	_sprite = Sprite2D.new()
	_sprite.name = "NpcSprite"
	_sprite.texture = tex
	_sprite.centered = false
	var target_h: float = 72.0
	var sc: float = target_h / float(maxi(1, tex.get_height()))
	_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(-float(tex.get_width()) * sc * 0.5, -target_h)
	_sprite.modulate = Color(0.96, 0.94, 0.90, 1.0)
	add_child(_sprite)

	var glow: SoftGlowFlicker = SoftGlowFlicker.new()
	glow.position = Vector2(0.0, -30.0)
	glow.configure_glow(0.24, VfxTextures.get_radial_glow(), Vector2(0.76, 0.86), Color(1.0, 0.78, 0.44, 1.0), 2.6, 0.14)
	add_child(glow)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-52.0, -84.0)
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
	lbl.text = "[E] 对话 · %s" % display_name
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)


func get_visual_sprite() -> Sprite2D:
	return _sprite


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near


func try_interact() -> bool:
	if not _player_near:
		return false
	AudioManager.play_sfx("ui_click", 0.05)
	npc_interacted.emit(npc_id)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_hint.position.y = -84.0 + sin(_time * 3.2) * 1.3
	if _sprite != null:
		_sprite.position.y = -72.0 + sin(_time * 1.8) * 0.8
