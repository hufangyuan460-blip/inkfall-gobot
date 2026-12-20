extends Node2D
class_name SwordInStone
## 序章第 1 幕「石中无名铁剑」：
## 靠近浮现 2 秒极简 [E] 拔剑 提示；拔剑瞬间掀起墨风劈开前景黑雾，正式赋予并装备「无名铁剑」。

signal sword_drawn(item_id: String)

const INTERACT_RADIUS: float = 40.0

var item_id: String = "wpn_ch1_nameless_sword"
var trigger_key: String = "prologue_draw_sword"
var is_drawn: bool = false
var _hint: PanelContainer
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	item_id = str(cfg.get("item_id", "wpn_ch1_nameless_sword"))
	trigger_key = str(cfg.get("trigger", "prologue_draw_sword"))
	global_position = Vector2(float(cfg.get("x", 220.0)), float(cfg.get("y", 230.0)))
	is_drawn = GameState.prologue_sword_drawn


func _ready() -> void:
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 22
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-28.0, -58.0)
	var lbl: Label = Label.new()
	lbl.text = "[E] 拔剑"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	queue_redraw()


func set_player_near(near: bool) -> void:
	_player_near = near and not is_drawn
	if _hint != null:
		_hint.visible = _player_near


func try_draw() -> bool:
	if is_drawn or not _player_near:
		return false
	is_drawn = true
	GameState.prologue_sword_drawn = true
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

	sword_drawn.emit(item_id)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _hint != null and _hint.visible:
		_hint.position.y = -58.0 + sin(_time * 3.4) * 1.4


func _draw() -> void:
	# 苔藓残石底座
	var rock: PackedVector2Array = PackedVector2Array([
		Vector2(-18, 0), Vector2(18, 0), Vector2(14, -13), Vector2(0, -18), Vector2(-14, -12),
	])
	draw_colored_polygon(rock, Color(0.18, 0.22, 0.24, 1.0))
	draw_polyline(rock, Color(0.45, 0.54, 0.56, 0.80), 1.0)
	if is_drawn:
		return

	# 斜插石中的无名铁剑 + 呼吸暖金微光
	var pulse: float = 0.6 + 0.4 * sin(_time * 4.2)
	draw_circle(Vector2(2, -26), 16.0 * pulse, Color(0.92, 0.78, 0.46, 0.22))
	draw_line(Vector2(-2, -12), Vector2(10, -40), Color(0.76, 0.82, 0.84, 1.0), 3.0)
	draw_line(Vector2(3, -34), Vector2(15, -28), Color(0.84, 0.65, 0.34, 1.0), 2.4)
	draw_line(Vector2(9, -36), Vector2(14, -46), Color(0.28, 0.22, 0.18, 1.0), 2.5)
	draw_circle(Vector2(14, -46), 2.0, Color(0.86, 0.28, 0.22, 0.95))
