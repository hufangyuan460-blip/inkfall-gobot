extends StaticBody2D
class_name BreakableWall
## 序章第 3 幕显眼裂纹石墙：
## 靠近自动浮现「[左键/J] 劈碎裂墙」微提示，1 剑劈碎后打开隐藏暗室（暖光石龛与秘匣残简显露）。

signal wall_broken(wall_id: String)

const HINT_RADIUS: float = 72.0

var wall_id: String = "pro_act3_cracked_wall"
var trigger_key: String = "prologue_secret_room"
var chamber_x: float = 356.0
var chamber_w: float = 248.0
var hp: int = 1
var is_broken: bool = false

var _col: CollisionShape2D
var _secret_veil: Node2D
var _hint: PanelContainer
var _player_near: bool = false
var _time: float = 0.0


func configure(cfg: Dictionary) -> void:
	wall_id = str(cfg.get("id", "pro_act3_cracked_wall"))
	trigger_key = str(cfg.get("trigger", "prologue_secret_room"))
	chamber_x = float(cfg.get("chamber_x", 356.0))
	chamber_w = float(cfg.get("chamber_w", 248.0))
	global_position = Vector2(float(cfg.get("x", 348.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = 1 | 4
	collision_mask = 0

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(22.0, 96.0)
	_col.shape = rect
	_col.position = Vector2(0.0, -48.0)
	add_child(_col)

	# 暗室未破开前的石龛暗雾遮罩（顶部石檐 + 柔和暗墨渐隐，避免突兀纯黑方块）
	_secret_veil = Node2D.new()
	_secret_veil.z_index = 14
	var rel_x: float = chamber_x - global_position.x
	var mist_outer: Polygon2D = Polygon2D.new()
	mist_outer.polygon = PackedVector2Array([
		Vector2(rel_x, -92.0),
		Vector2(rel_x + chamber_w, -92.0),
		Vector2(rel_x + chamber_w, 4.0),
		Vector2(rel_x, 4.0),
	])
	mist_outer.color = Color(0.04, 0.055, 0.068, 0.62)
	_secret_veil.add_child(mist_outer)

	var lintel: Polygon2D = Polygon2D.new()
	lintel.polygon = PackedVector2Array([
		Vector2(rel_x - 10.0, -98.0),
		Vector2(rel_x + chamber_w + 8.0, -98.0),
		Vector2(rel_x + chamber_w + 4.0, -88.0),
		Vector2(rel_x - 8.0, -88.0),
	])
	lintel.color = Color(0.13, 0.16, 0.18, 0.92)
	_secret_veil.add_child(lintel)

	# 隐约透出暗室内的暖灯微光，吸引玩家一剑劈开
	var warm_hint: Polygon2D = Polygon2D.new()
	warm_hint.polygon = PackedVector2Array([
		Vector2(rel_x + 48.0, -44.0),
		Vector2(rel_x + 172.0, -44.0),
		Vector2(rel_x + 186.0, 0.0),
		Vector2(rel_x + 34.0, 0.0),
	])
	warm_hint.color = Color(0.88, 0.68, 0.36, 0.14)
	_secret_veil.add_child(warm_hint)
	add_child(_secret_veil)

	# 靠近浮现清晰交互提示
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 24
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-46.0, -116.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.088, 0.92)
	sb.border_color = Color(0.92, 0.72, 0.38, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_hint.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.text = "[左键/J] 劈碎裂墙"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.97, 0.90, 0.72, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	queue_redraw()


func set_player_near(near: bool) -> void:
	_player_near = near and not is_broken
	if _hint != null:
		_hint.visible = _player_near


func _process(delta: float) -> void:
	_time += delta
	if not is_broken:
		queue_redraw()
		if _hint != null and _hint.visible:
			_hint.position.y = -116.0 + sin(_time * 3.6) * 1.5


func hit_by_player(hit_dir: int = 1, _is_heavy: bool = false) -> bool:
	if is_broken:
		return false
	hp -= 1
	if hp > 0:
		AudioManager.play_sfx("hit_crit_metal", 0.06)
		GameState.trigger_screen_shake(3.0, Vector2(hit_dir, 0.0))
		return true

	is_broken = true
	collision_layer = 0
	if _col != null:
		_col.set_deferred("disabled", true)
	if _hint != null:
		_hint.visible = false
	AudioManager.play_sfx("hit_poise_break", 0.05, 1.5)
	GameState.trigger_hitstop(55)
	GameState.trigger_screen_shake(6.2, Vector2(hit_dir, -0.2))
	StoryToast.show_room_poem(GameState.current_room_id, trigger_key)

	# 碎石飞溅粒子
	var parent_node: Node = get_parent()
	if parent_node != null:
		var particles: CPUParticles2D = CPUParticles2D.new()
		particles.global_position = global_position + Vector2(0.0, -42.0)
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.amount = 24
		particles.lifetime = 0.62
		particles.direction = Vector2(float(hit_dir), -0.45).normalized()
		particles.spread = 58.0
		particles.gravity = Vector2(0.0, 440.0)
		particles.initial_velocity_min = 75.0
		particles.initial_velocity_max = 170.0
		particles.scale_amount_min = 2.5
		particles.scale_amount_max = 5.5
		particles.color = Color(0.32, 0.37, 0.40, 0.95)
		parent_node.add_child(particles)
		particles.emitting = true
		var pt: SceneTreeTimer = get_tree().create_timer(0.8, false)
		pt.timeout.connect(particles.queue_free)

	if _secret_veil != null:
		var tw: Tween = create_tween()
		tw.tween_property(_secret_veil, "modulate:a", 0.0, 0.55)
		tw.tween_callback(_secret_veil.queue_free)

	wall_broken.emit(wall_id)
	queue_redraw()
	return true


func _draw() -> void:
	if is_broken:
		# 破墙残垣碎石堆
		draw_rect(Rect2(-12, -7, 10, 7), Color(0.20, 0.24, 0.26, 0.92))
		draw_rect(Rect2(-1, -10, 11, 10), Color(0.16, 0.20, 0.22, 0.92))
		draw_rect(Rect2(8, -5, 7, 5), Color(0.24, 0.28, 0.30, 0.88))
		return

	# 砌筑青灰残石砖墙（错缝石块 + 青苔边缘，融入水墨画风）
	var pulse: float = 0.65 + 0.35 * sin(_time * 4.2)
	var rows: int = 6
	var row_h: float = 15.0
	for r in range(rows):
		var ry: float = -float(r + 1) * row_h
		var jitter_l: float = -11.0 + (2.0 if r % 2 == 0 else 0.0)
		var w: float = 22.0 - (2.0 if r % 2 == 1 else 0.0)
		var shade: float = 0.16 + float(r % 2) * 0.03
		draw_rect(Rect2(jitter_l, ry, w, row_h - 1.0), Color(shade, shade + 0.03, shade + 0.05, 0.98))
		draw_rect(Rect2(jitter_l, ry, w, row_h - 1.0), Color(0.08, 0.10, 0.12, 0.95), false, 1.0)
		# 石砖青苔高光
		if r == 0 or r == 3 or r == 5:
			draw_line(Vector2(jitter_l + 2.0, ry + 1.0), Vector2(jitter_l + w - 4.0, ry + 1.0), Color(0.32, 0.44, 0.38, 0.65), 1.5)

	# 顶部残缺石檐
	draw_rect(Rect2(-13, -96, 26, 6), Color(0.13, 0.16, 0.18, 0.98))

	# 醒目暖琥珀透光裂缝（随呼吸明暗闪烁，一眼看出可劈碎）
	var crack: PackedVector2Array = PackedVector2Array([
		Vector2(-2, -88), Vector2(4, -68), Vector2(-5, -50),
		Vector2(5, -32), Vector2(-3, -12),
	])
	draw_polyline(crack, Color(0.98, 0.78, 0.38, 0.32 * pulse), 5.0)
	draw_polyline(crack, Color(0.98, 0.84, 0.48, 0.92 * pulse), 2.0)
	draw_polyline(crack, Color(0.06, 0.07, 0.08, 0.90), 0.9)
	# 支裂纹
	draw_line(Vector2(4, -68), Vector2(10, -60), Color(0.96, 0.80, 0.44, 0.75 * pulse), 1.3)
	draw_line(Vector2(-5, -50), Vector2(-10, -42), Color(0.96, 0.80, 0.44, 0.75 * pulse), 1.3)
