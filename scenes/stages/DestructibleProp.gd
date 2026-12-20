extends Area2D
class_name DestructibleProp
## 序章可劈碎场景物件（烂木栅栏 wood_fence / 残旧陶罐 clay_jar）：
## 一剑劈碎即爆出木屑/陶片与微光墨点 + 35ms 轻顿帧 + 涨 8 点墨意，20 秒内让玩家爽到首次挥剑破坏反馈。

signal shattered(kind: String, pos: Vector2)

var kind: String = "clay_jar"
var is_broken: bool = false
var _col: CollisionShape2D


func configure(cfg: Dictionary) -> void:
	kind = str(cfg.get("kind", "clay_jar"))
	global_position = Vector2(float(cfg.get("x", 360.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(22.0, 34.0) if kind == "wood_fence" else Vector2(18.0, 20.0)
	_col.shape = rect
	_col.position = Vector2(0.0, -rect.size.y * 0.5)
	add_child(_col)
	queue_redraw()


func hit_by_player(hit_dir: int = 1, _is_heavy: bool = false) -> bool:
	if is_broken:
		return false
	is_broken = true
	set_deferred("monitorable", false)
	AudioManager.play_sfx("hit_poise_break" if kind == "wood_fence" else "hit_flesh", 0.08, -1.5)
	GameState.trigger_hitstop(35)
	GameState.trigger_screen_shake(2.6, Vector2(hit_dir, -0.3))
	GameState.add_ink_intent(8.0)

	var parent_node: Node = get_parent()
	if parent_node != null:
		var particles: CPUParticles2D = CPUParticles2D.new()
		particles.global_position = global_position + Vector2(0.0, -14.0)
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.amount = 16
		particles.lifetime = 0.52
		particles.direction = Vector2(float(hit_dir), -0.8).normalized()
		particles.spread = 52.0
		particles.gravity = Vector2(0.0, 420.0)
		particles.initial_velocity_min = 65.0
		particles.initial_velocity_max = 145.0
		particles.scale_amount_min = 2.0
		particles.scale_amount_max = 4.2
		particles.color = Color(0.84, 0.72, 0.44, 0.95) if kind == "clay_jar" else Color(0.45, 0.34, 0.24, 0.95)
		parent_node.add_child(particles)
		particles.emitting = true
		var t: SceneTreeTimer = get_tree().create_timer(0.7, false)
		t.timeout.connect(particles.queue_free)

	shattered.emit(kind, global_position)
	queue_free()
	return true


func _draw() -> void:
	if is_broken:
		return
	if kind == "wood_fence":
		# 腐朽歪斜木栅栏
		draw_rect(Rect2(-9, -30, 4, 30), Color(0.24, 0.19, 0.14, 1.0))
		draw_rect(Rect2(-2, -33, 4, 33), Color(0.20, 0.16, 0.12, 1.0))
		draw_rect(Rect2(5, -28, 4, 28), Color(0.25, 0.20, 0.15, 1.0))
		draw_rect(Rect2(-12, -22, 24, 4), Color(0.30, 0.24, 0.18, 1.0))
		draw_rect(Rect2(-11, -10, 22, 4), Color(0.28, 0.22, 0.16, 1.0))
		draw_line(Vector2(-10, -22), Vector2(10, -22), Color(0.56, 0.50, 0.40, 0.55), 1.0)
	else:
		# 裂纹旧陶罐 + 微弱墨金光泽
		var pot: PackedVector2Array = PackedVector2Array([
			Vector2(-6, 0), Vector2(6, 0), Vector2(8, -9),
			Vector2(5, -16), Vector2(-5, -16), Vector2(-8, -9),
		])
		draw_colored_polygon(pot, Color(0.28, 0.23, 0.19, 1.0))
		draw_polyline(pot, Color(0.54, 0.48, 0.40, 0.85), 1.0)
		draw_rect(Rect2(-5, -18, 10, 3), Color(0.36, 0.30, 0.24, 1.0))
		draw_line(Vector2(-2, -13), Vector2(3, -5), Color(0.86, 0.68, 0.36, 0.72), 1.0)
