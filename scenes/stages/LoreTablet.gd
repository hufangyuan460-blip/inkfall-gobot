extends Node2D
class_name LoreTablet
## 8 块「残碑 / 残卷」世界收集点（E 交互永久记录至 GameState.collected_lore_ids）。

signal lore_tablet_collected(lore_id: String)

const INTERACT_RADIUS: float = 38.0
const ART_2X_SCALE: float = 0.5

var tablet_id: String = ""
var lore_id: String = ""
var title: String = "残碑"
var kind: String = "stele"
var is_collected: bool = false
var world_id: String = ""
var _player_near: bool = false
var _hint: PanelContainer = null
var _glow: SoftGlowFlicker = null
var _sprite: Sprite2D = null
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	tablet_id = str(cfg.get("id", "lore_tablet"))
	lore_id = tablet_id
	title = str(cfg.get("title", tablet_id))
	global_position = Vector2(float(cfg.get("x", 300.0)), float(cfg.get("y", 230.0)))
	world_id = GameState.make_world_id("lore_tablet", lore_id, GameState.current_room_id)
	var entry: Dictionary = DataLoader.get_lore_entry(lore_id)
	kind = str(entry.get("kind", cfg.get("kind", "stele")))
	is_collected = GameState.is_lore_collected(lore_id)


func _ready() -> void:
	add_to_group("lore_tablets")
	_build_visuals()
	_sync_visual()


func _build_visuals() -> void:
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -26.0)
	var col: Color = Color(0.94, 0.76, 0.42, 1.0) if kind == "stele" else Color(0.62, 0.84, 0.86, 1.0)
	_glow.configure_glow(0.28, VfxTextures.get_radial_glow(), Vector2(0.74, 0.86), col, 3.0, 0.16)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "LoreSprite"
	_sprite.centered = false
	var tex: Texture2D = IconLibrary.get_prop_texture("old_stele") if kind == "stele" else IconLibrary.get_scroll_icon()
	if tex != null:
		_sprite.texture = tex
		if kind == "stele":
			_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
			var logical_h: float = float(tex.get_height()) * ART_2X_SCALE
			_sprite.position = Vector2(-logical_w * 0.5, -logical_h)
		else:
			var target_h: float = 30.0
			var sc: float = target_h / float(maxi(1, tex.get_height()))
			_sprite.scale = Vector2(sc, sc)
			_sprite.position = Vector2(-float(tex.get_width()) * sc * 0.5, -target_h)
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-52.0, -66.0)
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
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)


func _on_input_device_changed(_device: String) -> void:
	_sync_visual()


func _sync_visual() -> void:
	is_collected = GameState.is_lore_collected(lore_id)
	if _hint != null:
		var lbl: Label = _hint.get_node_or_null("HintLabel") as Label
		if lbl != null:
			var glyph: String = InputConfigSystem.get_action_glyph("interact")
			lbl.text = ("%s 重读 · %s" % [glyph, title]) if is_collected else ("%s 读残碑/残卷 · %s" % [glyph, title])
	if _glow != null:
		_glow.visible = not is_collected
	if _sprite != null:
		_sprite.modulate = Color(0.62, 0.66, 0.64, 0.86) if is_collected else Color(1.0, 1.0, 1.0, 1.0)


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var off: Vector2 = Vector2(-sz.x * 0.5, -78.0 + sin(_time * 3.4) * 1.3)
	WorldHintClamp.apply(_hint, self, off)


func try_collect() -> bool:
	if not _player_near:
		return false
	var entry: Dictionary = DataLoader.get_lore_entry(lore_id)
	if entry.is_empty():
		return false
	var newly: bool = GameState.collect_lore(lore_id)
	GameState.mark_world_consumed(world_id if not world_id.is_empty() else GameState.make_world_id("lore_tablet", lore_id, GameState.current_room_id))
	AudioManager.play_sfx("ui_equip", 0.05, 0.8)
	StoryToast.show_notice("残碑/残卷 · %s\n%s" % [str(entry.get("title", title)), str(entry.get("text", ""))], Color(0.90, 0.82, 0.62, 1.0))
	GameState.toast_requested.emit("已收录残碑/残卷 %d / %d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()])
	_sync_visual()
	if newly:
		lore_tablet_collected.emit(lore_id)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
