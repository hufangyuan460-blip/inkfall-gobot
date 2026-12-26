extends Node2D
class_name TreasureChest
## 隐秘高台/暗室宝箱：
## - 按所装宝匣类型直接使用 icons-chests-keys-sheet.png 切出的 4 级宝箱真实图标（素木/苍青/琥珀/朱砂）；
## - [E] 开启交互 + 永久开启状态记忆 + 柔和暖金光晕呼吸。

const INTERACT_RADIUS: float = 34.0
const TARGET_WIDTH: float = 38.0
## T-043：世界宝箱 2× 贴图统一 scale=0.5，逻辑占位与撞击/交互半径不变
const ART_2X_SCALE: float = 0.5

var chest_id: String = ""
var item_id: String = "chest_wood"
var bonus_items: Array = []
var is_opened: bool = false
var requires_consumed_id: String = ""

var _sprite: Sprite2D
var _hint: PanelContainer
var _hint_label: Label
var _glow: SoftGlowFlicker
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	chest_id = str(cfg.get("id", "chest_1"))
	item_id = str(cfg.get("item_id", "chest_wood"))
	bonus_items = (cfg.get("bonus_items", []) as Array).duplicate()
	requires_consumed_id = str(cfg.get("requires_consumed_id", ""))
	global_position = Vector2(float(cfg.get("x", 600.0)), float(cfg.get("y", 150.0)))
	is_opened = GameState.is_chest_opened(chest_id, GameState.current_room_id) or GameState.is_world_object_consumed("chest", chest_id, GameState.current_room_id)


func is_unlocked() -> bool:
	if requires_consumed_id.is_empty():
		return true
	return GameState.is_world_consumed(requires_consumed_id)


func _ready() -> void:
	_build_visuals()
	if not GameState.world_object_consumed.is_connected(_on_world_object_consumed):
		GameState.world_object_consumed.connect(_on_world_object_consumed)
	_sync_opened_visual()


func _exit_tree() -> void:
	if GameState.world_object_consumed.is_connected(_on_world_object_consumed):
		GameState.world_object_consumed.disconnect(_on_world_object_consumed)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)


func _on_world_object_consumed(wid: String) -> void:
	if not requires_consumed_id.is_empty() and wid == requires_consumed_id:
		_sync_opened_visual()


func _build_visuals() -> void:
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -15.0)
	var glow_col: Color = Color(0.96, 0.34, 0.24, 1.0) if item_id == "chest_vermilion" else (Color(0.98, 0.80, 0.36, 1.0) if item_id == "chest_amber" else Color(1.0, 0.82, 0.48, 1.0))
	var glow_alpha: float = 0.46 if item_id == "chest_vermilion" else 0.34
	_glow.configure_glow(glow_alpha, VfxTextures.get_radial_glow(), Vector2(0.70, 0.54) if item_id == "chest_vermilion" else Vector2(0.62, 0.50), glow_col, 3.0, 0.18)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "ChestSprite"
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-38.0, -42.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.088, 0.90)
	sb.border_color = Color(0.84, 0.63, 0.30, 0.90)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_hint.add_theme_stylebox_override("panel", sb)
	_hint_label = Label.new()
	_hint_label.text = "[E] 开启宝匣"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		var cdef: Dictionary = DataLoader.get_chest_def(item_id)
		_hint_label.text = "%s 开启%s" % [InputConfigSystem.get_action_glyph("interact"), str(cdef.get("name", "宝匣"))]


func _sync_opened_visual() -> void:
	# 开箱态切换对应等级专属开态贴图（木/青/金玉/朱砂），不再只有通用 chest_open + 压暗
	var tex: Texture2D = null
	if is_opened:
		tex = IconLibrary.get_chest_open_icon(item_id)
	if tex == null:
		tex = IconLibrary.get_chest_icon(item_id)
	if tex == null and ResourceLoader.exists("res://assets/sprites/tiles/chest_closed.png"):
		tex = load("res://assets/sprites/tiles/chest_closed.png") as Texture2D
	if _sprite != null and tex != null:
		_sprite.texture = tex
		_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
		var logical_h: float = float(tex.get_height()) * ART_2X_SCALE
		_sprite.position = Vector2(-logical_w * 0.5, -logical_h)
	var unlocked_now: bool = is_unlocked()
	visible = unlocked_now
	if _glow != null:
		_glow.visible = unlocked_now and not is_opened
	if _sprite != null:
		_sprite.modulate = Color(1.0, 0.97, 0.92, 1.0) if is_opened else Color(1.0, 1.0, 1.0, 1.0)
	_refresh_hint_text()
	if is_opened and _hint != null:
		_hint.visible = false


func get_visual_sprite() -> Sprite2D:
	return _sprite


func set_player_near(near: bool) -> void:
	_player_near = near and not is_opened and is_unlocked()
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -42.0 + sin(_time * 3.6) * 1.3))


func try_open() -> bool:
	if is_opened or not _player_near or not is_unlocked():
		return false
	is_opened = true
	GameState.mark_chest_opened(chest_id, GameState.current_room_id)
	AudioManager.play_sfx("ui_equip", 0.05)
	GameState.add_item(item_id, 1)
	for b in bonus_items:
		GameState.add_item(str(b), 1)
	_sync_opened_visual()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
