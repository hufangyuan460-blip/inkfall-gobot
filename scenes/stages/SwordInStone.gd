extends Node2D
class_name SwordInStone
## 序章第 1 幕「石中无名铁剑」：
## - 使用 prologue-props-sheet.png 切出的真实透明「石中残剑」独立贴图（彻底移除几何占位）；
## - 靠近浮现 2 秒极简 [E] 拔剑 提示；拔剑瞬间掀起墨风劈开前景黑雾，正式赋予并装备「无名铁剑」。

signal sword_drawn(item_id: String)

const INTERACT_RADIUS: float = 40.0
const TARGET_HEIGHT: float = 44.0

var item_id: String = "wpn_ch1_nameless_sword"
var trigger_key: String = "prologue_draw_sword"
var world_id: String = ""
var is_drawn: bool = false
var _hint: PanelContainer
var _player_near: bool = false
var _time: float = 0.0
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _visual_height: float = 44.0
var _hint_label: Label = null


func configure(cfg: Dictionary) -> void:
	item_id = str(cfg.get("item_id", "wpn_ch1_nameless_sword"))
	trigger_key = str(cfg.get("trigger", "prologue_draw_sword"))
	global_position = Vector2(float(cfg.get("x", 220.0)), float(cfg.get("y", 230.0)))
	if world_id.is_empty():
		world_id = GameState.make_world_id("sword", trigger_key, GameState.current_room_id)
	is_drawn = GameState.prologue_sword_drawn or GameState.is_world_consumed(world_id)


func _ready() -> void:
	_build_visuals()
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 22
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-28.0, -_visual_height - 20.0)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()
	if is_drawn and _sprite != null:
		_sprite.visible = false
		if _glow != null:
			_glow.visible = false


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s 拔剑" % InputConfigSystem.get_action_glyph("interact")


const ART_2X_SCALE: float = 0.5


func _build_visuals() -> void:
	var tex: Texture2D = IconLibrary.get_prop_texture("stone_sword")
	if tex != null:
		_visual_height = float(tex.get_height()) * ART_2X_SCALE
	_glow = SoftGlowFlicker.new()
	_glow.position = Vector2(0.0, -_visual_height * 0.62)
	_glow.configure_glow(0.30, VfxTextures.get_radial_glow(), Vector2(0.72, 0.82), Color(1.0, 0.80, 0.46, 1.0), 3.4, 0.20)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "StoneSwordSprite"
	_sprite.texture = tex
	_sprite.centered = false
	if tex != null and tex.get_height() > 0:
		_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		_sprite.position = Vector2(-float(tex.get_width()) * ART_2X_SCALE * 0.5, -_visual_height)
	_sprite.modulate = Color(0.90, 0.94, 0.94, 1.0)
	add_child(_sprite)


func get_visual_sprite() -> Sprite2D:
	return _sprite


func set_player_near(near: bool) -> void:
	_player_near = near and not is_drawn
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var off: Vector2 = Vector2(-sz.x * 0.5, -_visual_height - 18.0 + sin(_time * 3.4) * 1.4)
	WorldHintClamp.apply(_hint, self, off)


func try_draw() -> bool:
	if is_drawn or not _player_near:
		return false
	is_drawn = true
	GameState.prologue_sword_drawn = true
	if world_id.is_empty():
		world_id = GameState.make_world_id("sword", trigger_key, GameState.current_room_id)
	GameState.mark_world_consumed(world_id, false)
	if _hint != null:
		_hint.visible = false

	# 确保拥有并穿戴无名铁剑
	if not InventorySystem.has_owned_item_id(item_id):
		var uids: Array[String] = InventorySystem.add_item(item_id, 1, true)
		if not uids.is_empty():
			InventorySystem.equip_instance(uids[0], "weapon", true)
	GameState.save_game()

	AudioManager.play_sfx("swing_charge", 0.04, 1.0)
	GameState.trigger_hitstop(55)
	GameState.trigger_screen_shake(6.0, Vector2(1.0, -0.3))
	StoryToast.show_room_poem(GameState.current_room_id, trigger_key)

	var parent_node: Node = get_parent()
	if parent_node != null:
		var vfx: InkSkillVfx = InkSkillVfx.new()
		vfx.global_position = global_position
		vfx.setup("shockwave_slam", 1, "#5ba8a0", "#eae4d6")
		parent_node.add_child(vfx)
		# 一道墨风向前劈开浓雾
		var slash: InkSlashArc = InkSlashArc.new()
		slash.global_position = global_position + Vector2(18.0, -26.0)
		slash.setup(1, "slash_heavy", true, false)
		parent_node.add_child(slash)

	if _sprite != null:
		var tw: Tween = create_tween()
		tw.tween_property(_sprite, "modulate:a", 0.0, 0.32)
		tw.tween_callback(func() -> void:
			if _sprite != null and is_instance_valid(_sprite):
				_sprite.visible = false
		)
	if _glow != null:
		var gw: Tween = create_tween()
		gw.tween_property(_glow, "visible", false, 0.0).set_delay(0.25)

	sword_drawn.emit(item_id)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
