extends Area2D
class_name EnemyProjectile
## 远程墨弓手/符师发射的暗红墨箭（支持被主角完美弹反 F/C 或完美闪避 Shift 反制）。

var _dir: int = -1
var _speed: float = 195.0
var _damage: int = 14
var _lifetime: float = 2.4
var _elapsed: float = 0.0
var _owner_enemy: Node = null


func setup(origin: Vector2, dir: int, damage: int, owner_enemy: Node = null) -> void:
	global_position = origin
	_dir = 1 if dir >= 0 else -1
	_damage = maxi(4, damage)
	_owner_enemy = owner_enemy
	z_index = 14
	collision_layer = 8
	collision_mask = 2
	monitoring = true
	monitorable = false

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(14.0, 8.0)
	col.shape = rect
	add_child(col)
	body_entered.connect(_on_body_entered)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	global_position.x += float(_dir) * _speed * delta
	queue_redraw()
	if _elapsed >= _lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("take_hit"):
		body.call("take_hit", _damage, global_position.x, _owner_enemy, false)
		queue_free()


func _draw() -> void:
	var d: float = float(_dir)
	draw_line(Vector2(-10.0 * d, 0.0), Vector2(6.0 * d, 0.0), Color(0.08, 0.06, 0.08, 0.92), 3.0)
	draw_line(Vector2(-8.0 * d, 0.0), Vector2(7.0 * d, 0.0), Color(0.88, 0.28, 0.22, 0.96), 1.6)
	draw_circle(Vector2(6.0 * d, 0.0), 2.2, Color(0.98, 0.86, 0.72, 0.96))
