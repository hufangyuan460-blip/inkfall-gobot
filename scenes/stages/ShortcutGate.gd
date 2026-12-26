extends Node2D
class_name ShortcutGate
## 回灯捷径铁门 / 古渡短捷径（真实 exploration/shortcut_gate.png 切图）：
## - 解锁前：仅设计允许一侧可交互解锁；另一侧提示「需从另一侧开启」并被实体碰撞阻挡；
## - 解锁时：同时写入 GameState.unlocked_shortcuts 与 consumed_world_ids（永久双通，旧档一源也迁移）；
## - 解锁后：彻底禁用门碰撞体与单向阻挡逻辑，正反两面均可自由穿过；再次 [E] 经 SceneRouter 前往目标房间。

signal gate_unlocked(gate_id: String)
signal gate_used(gate_id: String, target_room: String)

const INTERACT_RADIUS: float = 38.0
const ART_2X_SCALE: float = 0.5

var gate_id: String = "shortcut_gate"
var target_room: String = "camp_temple"
var spawn_key: String = "default"
var label: String = "回灯捷径铁门"
var requires_enemy: String = ""
var unlocked: bool = false
var bidirectional: bool = true
## 设计允许开启的一侧：-1 左 / +1 右（默认左侧；数据可用 unlock_side 覆盖）
var unlock_side: int = -1
var last_interact_message: String = ""
var _player_near: bool = false
var _last_approach_side: int = 0
var _last_use_side: int = 0
var _last_input_side: int = 0
var _hint: PanelContainer = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _blocker: StaticBody2D = null
var _blocker_shape: CollisionShape2D = null
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	gate_id = str(cfg.get("id", "shortcut_gate"))
	target_room = str(cfg.get("target_room", "camp_temple"))
	spawn_key = str(cfg.get("spawn_key", "default"))
	label = str(cfg.get("label", "回灯捷径铁门"))
	requires_enemy = str(cfg.get("requires_enemy", ""))
	var us: int = int(cfg.get("unlock_side", -1))
	unlock_side = 1 if us > 0 else -1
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
		_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
		var logical_h: float = float(tex.get_height()) * ART_2X_SCALE
		_sprite.position = Vector2(-logical_w * 0.5, -logical_h)
	add_child(_sprite)

	# V8.2 铁门实体阻挡（未解锁时阻断通行；解锁后彻底禁用碰撞层与形状）
	_blocker = StaticBody2D.new()
	_blocker.name = "ShortcutGateBlocker"
	_blocker.collision_layer = 1
	_blocker.collision_mask = 0
	_blocker_shape = CollisionShape2D.new()
	var bshape: RectangleShape2D = RectangleShape2D.new()
	bshape.size = Vector2(14.0, 120.0)
	_blocker_shape.shape = bshape
	_blocker_shape.position = Vector2(0.0, -60.0)
	_blocker.add_child(_blocker_shape)
	add_child(_blocker)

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
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_sync_visual()
	_sync_blocker()


func _on_input_device_changed(_device: String) -> void:
	_sync_visual()


func _sync_blocker() -> void:
	if _blocker == null:
		return
	var locked: bool = not unlocked
	_blocker.collision_layer = 1 if locked else 0
	_blocker.collision_mask = 0
	if _blocker_shape != null:
		_blocker_shape.set_deferred("disabled", not locked)


func is_blocker_active() -> bool:
	if _blocker == null or _blocker_shape == null:
		return false
	if unlocked or _blocker.collision_layer == 0:
		return false
	return not _blocker_shape.disabled


func _find_player_x() -> float:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player") if is_inside_tree() else []
	if nodes.is_empty():
		return INF
	var p: Node2D = nodes[0] as Node2D
	return p.global_position.x if p != null else INF


func _resolve_interact_side() -> int:
	if _last_input_side != 0:
		return _last_input_side
	if _last_approach_side != 0:
		return _last_approach_side
	var px: float = _find_player_x()
	if px != INF:
		return 1 if px >= global_position.x else -1
	return 0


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
			elif _last_approach_side != 0 and _last_approach_side != unlock_side:
				lbl.text = "需从另一侧开启 · %s" % label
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


func get_last_interact_message() -> String:
	return last_interact_message


func is_passable_from_side(side: int) -> bool:
	if not unlocked:
		return false
	if not bidirectional:
		return side == 0 or side == unlock_side
	return side <= 0 or side >= 0


## 从指定一侧通过（-1=左侧 / +1=右侧）：读取侧向触发并保证双向互通
func try_interact_from_side(side: int) -> bool:
	_last_input_side = 1 if side >= 0 else -1
	var ok: bool = try_interact()
	_last_input_side = 0
	return ok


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
	unlocked = unlocked or GameState.is_shortcut_unlocked(gate_id)
	if not unlocked:
		var side: int = _resolve_interact_side()
		if side != 0 and side != unlock_side:
			last_interact_message = "需从另一侧开启"
			StoryToast.show_notice("铁门自另一侧落闩 · 需从另一侧开启「%s」" % label, Color(0.92, 0.74, 0.40, 1.0))
			AudioManager.play_sfx("ui_click", 0.04, -4.0)
			_sync_visual()
			return false
		if not can_unlock_now():
			last_interact_message = "捷径铁门尚被守门敌人镇住，先击败它。"
			StoryToast.show_notice(last_interact_message, Color(0.88, 0.42, 0.28, 1.0))
			return false
		var wrote: bool = GameState.unlock_shortcut(gate_id, GameState.current_room_id, false)
		if not wrote and not GameState.is_shortcut_unlocked(gate_id):
			return false
		# 立即写入两处状态；仅非战斗/无禁区时顺手落盘，避免战中弹「不可落灯」误导（战后再存也在内存中保留）
		if bool(GameState.can_save_now().get("ok", false)):
			GameState.save_game()
		unlocked = true
		_sync_blocker()
		last_interact_message = "铁门已开"
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.4)
		AudioManager.play_sfx("ui_equip", 0.05)
		GameState.trigger_screen_shake(3.2, Vector2(0.0, 1.0))
		StoryToast.show_lamp_tip("铁门已开 · %s（永久双向通行）" % label)
		_sync_visual()
		gate_unlocked.emit(gate_id)
		return true
	AudioManager.play_sfx("ui_equip", 0.05)
	_last_use_side = _resolve_interact_side()
	last_interact_message = "经捷径前往 · %s" % label
	gate_used.emit(gate_id, target_room)
	SceneRouter.go_to_room(target_room, spawn_key)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
