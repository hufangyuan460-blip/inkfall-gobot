extends Area2D
class_name LootPickup
## 敌人死亡掉落的可拾取战利品（墨玉浮悬 + 光柱 + 宝箱/钥匙真实图标）。

var item_id: String = "ink_jade_shard"
var world_id: String = ""
var _time: float = 0.0
var _collected: bool = false
var _vel_y: float = -90.0
var _base_y: float = 230.0
var _landed: bool = false
var _icon_tex: Texture2D = null
var _delay_remaining: float = 0.0
var _delayed: bool = false
var _delay_origin: Vector2 = Vector2.ZERO


func setup(p_item_id: String, spawn_pos: Vector2, ground_y: float) -> void:
	item_id = p_item_id
	_icon_tex = IconLibrary.get_item_icon(item_id)
	global_position = spawn_pos
	_base_y = ground_y - 7.0
	collision_layer = 16
	collision_mask = 2
	monitoring = true
	monitorable = false

	var shape: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	add_child(shape)

	body_entered.connect(_on_body_entered)
	queue_redraw()


func arm_delayed_spawn(delay_sec: float, origin: Vector2) -> void:
	# 处决双倍战利品：立即创建（旧测试同步可见节点）但视觉/拾取延迟 0.2s 随血墨喷泉弹出
	_delayed = delay_sec > 0.0
	_delay_remaining = delay_sec
	_delay_origin = origin
	if _delayed:
		visible = false
		monitoring = false
		set_deferred("monitoring", false)
		_landed = false
		_vel_y = -165.0


func reveal_now() -> void:
	if not _delayed:
		return
	_delayed = false
	_delay_remaining = 0.0
	visible = true
	monitoring = true
	_landed = false
	_vel_y = -175.0
	global_position = _delay_origin + Vector2(0.0, -18.0)
	queue_redraw()


func _process(delta: float) -> void:
	if _delayed:
		_delay_remaining -= delta
		if _delay_remaining > 0.0:
			return
		reveal_now()
	_time += delta
	if not _landed:
		_vel_y += 380.0 * delta
		global_position.y += _vel_y * delta
		if global_position.y >= _base_y:
			global_position.y = _base_y
			_landed = true
	else:
		global_position.y = _base_y + sin(_time * 4.2) * 2.2
	# 五墨灵盘解锁「驭气纳物」拾取磁吸机制
	if not _collected and (GameState.has_mechanic("pickup_magnet") or GameState.has_mechanic("trinket_slot_plus_2_magnet")):
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			var p: Node2D = players[0] as Node2D
			var target_pos: Vector2 = p.global_position + Vector2(0.0, -18.0)
			var dist: float = global_position.distance_to(target_pos)
			if dist <= 96.0 and dist > 2.0:
				global_position = global_position.move_toward(target_pos, 180.0 * delta)
	queue_redraw()


func _draw() -> void:
	var item_def: Dictionary = DataLoader.get_item(item_id)
	var rarity: String = str(item_def.get("rarity", "common"))
	var core_col: Color = Color(0.84, 0.82, 0.77, 1.0)
	if rarity == "spirit" or rarity == "rare":
		core_col = Color(0.36, 0.69, 0.66, 1.0)
	elif rarity == "mystic" or rarity == "epic":
		core_col = Color(0.85, 0.62, 0.27, 1.0)
	elif rarity == "unique":
		core_col = Color(0.89, 0.31, 0.23, 1.0)

	var pulse: float = 0.7 + 0.3 * sin(_time * 5.0)
	# 掉落光柱（柔和渐隐）
	draw_line(Vector2(0, -24), Vector2(0, 4), Color(core_col.r, core_col.g, core_col.b, 0.28 * pulse), 7.0)
	draw_line(Vector2(0, -22), Vector2(0, 4), Color(core_col.r, core_col.g, core_col.b, 0.42 * pulse), 2.4)
	draw_circle(Vector2.ZERO, 10.0 * pulse, Color(core_col.r, core_col.g, core_col.b, 0.22))

	if _icon_tex != null:
		# 真实宝箱/钥匙/材料图标：T-043 Batch2 非装备 2× 图标（64×64）与背包/提示/开箱五端同源，按 scale=0.5 落地
		var bob: float = sin(_time * 3.6) * 1.6
		var icon_size: float = get_icon_draw_size()
		draw_texture_rect(_icon_tex, Rect2(Vector2(-icon_size * 0.5, -icon_size * 0.5 - 5.0 + bob), Vector2(icon_size, icon_size)), false, Color(1.0, 1.0, 1.0, 1.0))
		return

	var diamond: PackedVector2Array = PackedVector2Array([
		Vector2(0, -5),
		Vector2(4, 0),
		Vector2(0, 5),
		Vector2(-4, 0),
	])
	draw_colored_polygon(diamond, Color(0.06, 0.08, 0.10, 1.0))
	var inner: PackedVector2Array = PackedVector2Array([
		Vector2(0, -3.5),
		Vector2(2.8, 0),
		Vector2(0, 3.5),
		Vector2(-2.8, 0),
	])
	draw_colored_polygon(inner, core_col)


## 地面拾取物绘制逻辑边长：2× 图标（≥48px 宽）按 scale=0.5（64→32 逻辑）；
## 未升级的旧 1× 装备图标（32×32，Batch3 处理）保持原 21px 逻辑占位。
func get_icon_draw_size() -> float:
	if _icon_tex == null:
		return 21.0
	var w: float = float(_icon_tex.get_width())
	return w * 0.5 if w >= 48.0 else 21.0


func get_icon_scale() -> float:
	return 0.5 if _icon_tex != null and _icon_tex.get_width() >= 48 else 1.0


func _on_body_entered(body: Node) -> void:
	if _collected:
		return
	if body.is_in_group("player"):
		_collected = true
		AudioManager.play_sfx("ui_equip", 0.05)
		GameState.add_item(item_id, 1)
		if not world_id.is_empty():
			GameState.mark_world_consumed(world_id)
		queue_free()
