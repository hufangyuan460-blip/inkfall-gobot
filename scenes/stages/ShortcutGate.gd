extends Node2D
class_name ShortcutGate
## 回灯捷径铁门 / 古渡短捷径（真实 exploration/shortcut_gate.png 切图）：
## - [E] 首次开启后永久记录到 GameState.unlocked_shortcuts；
## - 已开启后再次 [E] 直接经 SceneRouter 传送到目标房间（回荒灯亭 / 短捷径）。

signal gate_unlocked(gate_id: String)
signal gate_used(gate_id: String, target_room: String)

const INTERACT_RADIUS: float = 38.0

var gate_id: String = "shortcut_gate"
var target_room: String = "camp_temple"
var spawn_key: String = "default"
var label: String = "回灯捷径铁门"
var requires_enemy: String = ""
var unlocked: bool = false
var bidirectional: bool = true
var _player_near: bool = false
var _last_approach_side: int = 0
var _last_use_side: int = 0
var _last_input_side: int = 0
var _hint: PanelContainer = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	gate_id = str(cfg.get("id", "shortcut_gate"))
	target_room = str(cfg.get("target_room", "camp_temple"))
	spawn_key = str(cfg.get("spawn_key", "default"))
	label = str(cfg.get("label", "回灯捷径铁门"))
	requires_enemy = str(cfg.get("requires_enemy", ""))
	global_position = Vector2(float(cfg.get("x", 1400.0)), float(cfg.get("y", 230.0)))
	bidirectional = bool(cfg.get("bidirectional", true))
	unlocked = GameState.is_shortcut_unlocked(gate_id)


func _ready() -> void:
	add_to_group("shortcut_gates")
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -32.0)
	_glow.configure_glow(0.28, VfxTextures.get_radial_glow(), Vector2(0.82, 0.96), Color(1.0, 0.74, 0.40, 1.0), 2.8, 0.16)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "ShortcutGateSprite"
	_sprite.centered = false
	var tex: Texture2D = IconLibrary.get_prop_texture("shortcut_gate")
	if tex != null:
		_sprite.texture = tex
		_sprite.scale = Vector2.ONE
		_sprite.position = Vector2(-float(tex.get_width()) * 0.5, -float(tex.get_height()))
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-64.0, -74.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.92)
	sb.border_color = Color(0.92, 0.72, 0.38, 0.90)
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
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_sync_visual()


func _on_input_device_changed(_device: String) -> void:
	_sync_visual()


func _sync_visual() -> void:
	unlocked = GameState.is_shortcut_unlocked(gate_id)
	if _sprite != null:
		_sprite.modulate = Color(0.94, 1.0, 0.94, 1.0) if unlocked else Color(0.68, 0.72, 0.74, 0.90)
	if _glow != null:
		_glow.visible = unlocked
	if _hint != null:
		var lbl: Label = _hint.get_node_or_null("HintLabel") as Label
		if lbl != null:
			var glyph: String = InputConfigSystem.get_action_glyph("interact")
			if unlocked:
				lbl.text = "%s 经捷径前往 · %s" % [glyph, label]
			elif not requires_enemy.is_empty() and not GameState.is_enemy_defeated(requires_enemy) and not GameState.is_permanent_enemy_defeated(requires_enemy):
				lbl.text = "%s（需先击败守门敌人）" % label
			else:
				lbl.text = "%s 开启铁门 · %s" % [glyph, label]


func set_player_near(near: bool, approach_x: float = INF) -> void:
	_player_near = near
	if near and approach_x != INF:
		_last_approach_side = 1 if approach_x >= global_position.x else -1
	if _hint != null:
		_hint.visible = near
		if near:
			_sync_visual()
			_clamp_hint()


func get_last_approach_side() -> int:
	return _last_approach_side


func get_last_use_side() -> int:
	return _last_use_side


func is_passable_from_side(side: int) -> bool:
	if not bidirectional:
		return unlocked
	return unlocked and (side < 0 or side > 0)


## 从指定一侧通过（-1=左侧 / +1=右侧）：读取侧向触发并保证双向互通
func try_interact_from_side(side: int) -> bool:
	_last_input_side = 1 if side >= 0 else -1
	return try_interact()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var off: Vector2 = Vector2(-sz.x * 0.5, -76.0 + sin(_time * 3.2) * 1.3)
	WorldHintClamp.apply(_hint, self, off)


func can_unlock_now() -> bool:
	if unlocked:
		return true
	if requires_enemy.is_empty():
		return true
	return GameState.is_enemy_defeated(requires_enemy) or GameState.is_permanent_enemy_defeated(requires_enemy)


func try_interact() -> bool:
	if not _player_near:
		return false
	if not unlocked:
		if not can_unlock_now():
			StoryToast.show_notice("捷径铁门尚被守门敌人镇住，先击败它。", Color(0.88, 0.42, 0.28, 1.0))
			return false
		if GameState.unlock_shortcut(gate_id):
			unlocked = true
			AudioManager.play_sfx("hit_poise_break", 0.05, 1.4)
			AudioManager.play_sfx("ui_equip", 0.05)
			GameState.trigger_screen_shake(3.2, Vector2(0.0, 1.0))
			StoryToast.show_lamp_tip("铁门已开 · %s（永久记录）" % label)
			_sync_visual()
			gate_unlocked.emit(gate_id)
			return true
		return false
	AudioManager.play_sfx("ui_equip", 0.05)
	_last_use_side = _last_input_side if _last_input_side != 0 else _last_approach_side
	gate_used.emit(gate_id, target_room)
	SceneRouter.go_to_room(target_room, spawn_key)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
