extends Area2D
class_name DestructibleProp
## 序章可劈碎场景物件（破木栅栏 wood_fence / 青釉裂陶罐 clay_jar）：
## - 使用 prologue-props-sheet.png 切出的真实透明贴图（彻底删除旧几何占位绘制）；
## - 一剑劈碎即爆出木屑/陶片与微光墨点 + 35ms 轻顿帧 + 涨 8 点墨意。

signal shattered(kind: String, pos: Vector2)

var kind: String = "clay_jar"
var is_broken: bool = false
var _col: CollisionShape2D
var _sprite: Sprite2D = null


func configure(cfg: Dictionary) -> void:
	kind = str(cfg.get("kind", "clay_jar"))
	global_position = Vector2(float(cfg.get("x", 360.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	_build_sprite()

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	if kind == "wood_fence":
		rect.size = Vector2(30.0, 44.0)
	else:
		rect.size = Vector2(20.0, 26.0)
	_col.shape = rect
	_col.position = Vector2(0.0, -rect.size.y * 0.5)
	add_child(_col)
	queue_redraw()


func _build_sprite() -> void:
	var tex_name: String = "broken_fence" if kind == "wood_fence" else "celadon_jar"
	var tex: Texture2D = IconLibrary.get_prop_texture(tex_name)
	if tex == null:
		return
	_sprite = Sprite2D.new()
	_sprite.name = "PropSprite"
	_sprite.texture = tex
	_sprite.centered = false
	var target_h: float = 46.0 if kind == "wood_fence" else 27.0
	var sc: float = target_h / float(maxi(1, tex.get_height()))
	_sprite.scale = Vector2(sc, sc)
	_sprite.position = Vector2(-float(tex.get_width()) * sc * 0.5, -target_h)
	_sprite.modulate = Color(0.95, 0.95, 0.93, 1.0) if kind == "wood_fence" else Color(0.90, 0.96, 0.92, 1.0)
	add_child(_sprite)


func get_visual_sprite() -> Sprite2D:
	return _sprite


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
		particles.global_position = global_position + Vector2(0.0, -16.0)
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.amount = 18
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
