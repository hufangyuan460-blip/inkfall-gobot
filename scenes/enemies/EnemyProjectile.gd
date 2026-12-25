extends Area2D
class_name EnemyProjectile
## 远程墨弓手/符师发射的暗红墨箭（支持被主角完美弹反 F/C 或完美闪避 Shift 反制）。

var _dir: int = -1
var _speed: float = 195.0
var _damage: int = 14
var _lifetime: float = 2.4
var _elapsed: float = 0.0
var _owner_enemy: Node = null
var _homing: bool = false
var _speed_vec: Vector2 = Vector2.ZERO
var _gravity: float = 0.0
var _kind: String = "bolt"


func setup(origin: Vector2, dir: int, damage: int, owner_enemy: Node = null) -> void:
	global_position = origin
	_dir = 1 if dir >= 0 else -1
	_damage = maxi(4, damage)
	_owner_enemy = owner_enemy
	_speed_vec = Vector2(float(_dir) * _speed, 0.0)
	_gravity = 0.0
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


func setup_angled(origin: Vector2, dir: int, angle_deg: float, speed: float, damage: int, owner_enemy: Node, kind: String = "dart") -> void:
	setup(origin, dir, damage, owner_enemy)
	_kind = kind
	_speed = maxf(60.0, speed)
	_lifetime = 2.6
	var rad: float = deg_to_rad(angle_deg)
	_speed_vec = Vector2(cos(rad) * float(_dir), sin(rad)) * _speed
	queue_redraw()


func setup_arc(origin: Vector2, vx: float, vy: float, gravity_val: float, damage: int, owner_enemy: Node, kind: String = "ember") -> void:
	setup(origin, 1 if vx >= 0.0 else -1, damage, owner_enemy)
	_kind = kind
	_speed_vec = Vector2(vx, vy)
	_gravity = gravity_val
	_lifetime = 2.2
	queue_redraw()


func setup_homing(origin: Vector2, dir: int, damage: int, owner_enemy: Node, kind: String = "wraith_fire", speed: float = 135.0) -> void:
	setup(origin, dir, damage, owner_enemy)
	_homing = true
	_kind = kind
	_speed = speed
	_lifetime = 3.4
	_speed_vec = Vector2(float(_dir) * _speed, 0.0)
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _homing:
		var players: Array[Node] = get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			var target: Node2D = players[0] as Node2D
			var to_t: Vector2 = (target.global_position + Vector2(0.0, -20.0) - global_position).normalized()
			_speed_vec = _speed_vec.move_toward(to_t * _speed, 230.0 * delta)
			_dir = 1 if _speed_vec.x >= 0.0 else -1
		global_position += _speed_vec * delta
	else:
		if _gravity != 0.0:
			_speed_vec.y += _gravity * delta
		global_position += _speed_vec * delta
	queue_redraw()
	if _elapsed >= _lifetime:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("take_hit"):
		body.call("take_hit", _damage, global_position.x, _owner_enemy, false)
		queue_free()


func _draw() -> void:
	var d: float = float(_dir)
	if _kind == "ink_wave":
		var d2: float = float(_dir)
		draw_circle(Vector2.ZERO, 10.0, Color(0.10, 0.14, 0.18, 0.34))
		draw_arc(Vector2.ZERO, 9.0, -PI * 0.5, PI * 0.5, 12, Color(0.16, 0.22, 0.28, 0.95), 4.0)
		draw_arc(Vector2.ZERO, 9.0, -PI * 0.42, PI * 0.42, 12, Color(0.84, 0.28, 0.20, 0.90), 1.8)
		draw_line(Vector2(-12.0 * d2, 0.0), Vector2(4.0 * d2, 0.0), Color(0.08, 0.11, 0.14, 0.72), 3.0)
		return
	if _kind == "ember":
		var ep: float = 0.8 + 0.2 * sin(_elapsed * 20.0)
		draw_circle(Vector2.ZERO, 6.2 * ep, Color(0.95, 0.42, 0.14, 0.34))
		draw_circle(Vector2.ZERO, 3.4 * ep, Color(1.0, 0.78, 0.30, 0.96))
		return
	if _kind == "ghost_orb":
		var gp: float = 0.8 + 0.2 * sin(_elapsed * 14.0)
		draw_circle(Vector2.ZERO, 6.8 * gp, Color(0.24, 0.78, 0.74, 0.30))
		draw_circle(Vector2.ZERO, 3.4 * gp, Color(0.68, 0.98, 0.94, 0.95))
		return
	if _kind == "page" or _kind == "talisman":
		var col_p: Color = Color(0.94, 0.84, 0.60, 0.95) if _kind == "page" else Color(0.92, 0.46, 0.24, 0.95)
		draw_rect(Rect2(Vector2(-6.0, -4.0), Vector2(12.0, 8.0)), col_p)
		draw_line(Vector2(-4.0, 0.0), Vector2(4.0, 0.0), Color(0.14, 0.12, 0.12, 0.88), 1.4)
		return
	if _kind == "wraith_fire":
		var pulse: float = 0.75 + 0.25 * sin(_elapsed * 16.0)
		draw_circle(Vector2.ZERO, 5.2 * pulse, Color(0.86, 0.36, 0.20, 0.28))
		draw_circle(Vector2.ZERO, 2.6 * pulse, Color(0.96, 0.62, 0.28, 0.92))
		draw_line(Vector2(-8.0 * d, 0.0), Vector2(2.0 * d, 0.0), Color(0.10, 0.08, 0.10, 0.72), 2.4)
		return
	draw_line(Vector2(-10.0 * d, 0.0), Vector2(6.0 * d, 0.0), Color(0.08, 0.06, 0.08, 0.92), 3.0)
	draw_line(Vector2(-8.0 * d, 0.0), Vector2(7.0 * d, 0.0), Color(0.88, 0.28, 0.22, 0.96), 1.6)
	draw_circle(Vector2(6.0 * d, 0.0), 2.2, Color(0.98, 0.86, 0.72, 0.96))
