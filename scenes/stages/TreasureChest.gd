extends Node2D
class_name TreasureChest
## 隐藏高台宝箱（使用 tileset 真实木箱闭合/开启贴图 + [E] 开启交互 + 永久开启状态记忆）。

const CLOSED_TEX: String = "res://assets/sprites/tiles/chest_closed.png"
const OPEN_TEX: String = "res://assets/sprites/tiles/chest_open.png"
const INTERACT_RADIUS: float = 34.0

var chest_id: String = ""
var item_id: String = "crimson_ink_seal"
var bonus_items: Array = []
var is_opened: bool = false

var _sprite: Sprite2D
var _hint: PanelContainer
var _glow: Sprite2D
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	chest_id = str(cfg.get("id", "chest_1"))
	item_id = str(cfg.get("item_id", "crimson_ink_seal"))
	bonus_items = (cfg.get("bonus_items", []) as Array).duplicate()
	global_position = Vector2(float(cfg.get("x", 600.0)), float(cfg.get("y", 150.0)))
	is_opened = GameState.is_chest_opened(chest_id)


func _ready() -> void:
	_build_visuals()
	_sync_opened_visual()


func _build_visuals() -> void:
	_glow = Sprite2D.new()
	_glow.position = Vector2(0.0, -10.0)
	_glow.texture = _create_soft_glow(48)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.modulate = Color(0.96, 0.78, 0.42, 0.34)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.centered = true
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-34.0, -42.0)
	var lbl: Label = Label.new()
	lbl.text = "[E] 开启宝箱"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)


func _create_soft_glow(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.50, a))
	return ImageTexture.create_from_image(img)


func _sync_opened_visual() -> void:
	var path: String = OPEN_TEX if is_opened else CLOSED_TEX
	if ResourceLoader.exists(path):
		var tex: Texture2D = load(path)
		_sprite.texture = tex
		if tex != null:
			_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	_glow.visible = not is_opened
	if is_opened:
		_hint.visible = false


func set_player_near(near: bool) -> void:
	_player_near = near and not is_opened
	if _hint != null:
		_hint.visible = _player_near


func try_open() -> bool:
	if is_opened or not _player_near:
		return false
	is_opened = true
	GameState.mark_chest_opened(chest_id)
	AudioManager.play_sfx("ui_equip", 0.05)
	GameState.add_item(item_id, 1)
	for b in bonus_items:
		GameState.add_item(str(b), 1)
	_sync_opened_visual()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _glow != null and _glow.visible:
		_glow.modulate.a = 0.24 + 0.14 * (0.5 + 0.5 * sin(_time * 3.0))
	if _hint != null and _hint.visible:
		_hint.position.y = -42.0 + sin(_time * 3.6) * 1.3
