extends CharacterBody2D
class_name BossMojia
## 第一章关底二阶段 Boss「守桥人 · 墨蛟」：
## - 复用清理后的 4 帧透明 RGBA 贴图 assets/sprites/boss/boss-mojia-sheet.png（盘踞 / 雷电咆哮 / 扑咬横扫 / 受创伏地）；
## - 一阶段（100%→50%）：盘踞逼近 → 红雷蓄力预警 → 扑咬墨浪横扫 → 俯伏破绽窗口；
## - 二阶段（≤50%）：触发 phase_changed(2) 收紧断桥两侧栏栅，节奏加快并追加浓墨冲击波；
## - 击败后永久记录 defeated_permanent_enemies，触发 ch1_boss_post + ch1_boss_drop 并必掉朱砂匣 + 赤印钥。

signal phase_changed(new_phase: int)
signal boss_defeated(boss_id: String, drop_pos: Vector2)
signal hp_updated(current_hp: int, max_hp: int, phase: int)

const SHEET_PATH: String = "res://assets/sprites/boss/boss-mojia-sheet.png"
const FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const GRAVITY: float = 820.0

enum State { IDLE_COIL, ROAR_TELEGRAPH, LUNGE_SWEEP, RECOVER, STAGGER, DEAD }

var boss_id: String = "ch1_boss_mojia"
var display_name: String = "守桥人 · 墨蛟"
var max_hp: int = 520
var current_hp: int = 520
var max_poise: float = 140.0
var current_poise: float = 140.0
var attack_damage: int = 22
var phase: int = 1
var arena_left: float = 24.0
var arena_right: float = 546.0
var was_executed: bool = false

var _sprite: Sprite2D
var _body_col: CollisionShape2D
var _attack_area: Area2D
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var _state: State = State.IDLE_COIL
var _state_timer: float = 0.75
var _facing: int = -1
var _attack_dealt: bool = false
var _ink_trail: CPUParticles2D
var _anim_clock: float = 0.0


func configure(cfg: Dictionary) -> void:
	boss_id = str(cfg.get("id", "ch1_boss_mojia"))
	display_name = str(cfg.get("name", "守桥人 · 墨蛟"))
	max_hp = maxi(120, int(cfg.get("max_hp", 520)))
	current_hp = max_hp
	max_poise = maxf(60.0, float(cfg.get("max_poise", 140.0)))
	current_poise = max_poise
	attack_damage = maxi(10, int(cfg.get("attack_damage", 22)))
	arena_left = float(cfg.get("arena_left", 24.0))
	arena_right = float(cfg.get("arena_right", 546.0))
	global_position = Vector2(float(cfg.get("x", 430.0)), float(cfg.get("y", 230.0)))


func set_arena_bounds(left_x: float, right_x: float) -> void:
	arena_left = left_x
	arena_right = right_x


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 4
	collision_mask = 1

	_body_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(72.0, 84.0)
	_body_col.shape = rect
	_body_col.position = Vector2(0.0, -44.0)
	add_child(_body_col)

	_sprite = Sprite2D.new()
	_sprite.name = "BossSprite"
	if ResourceLoader.exists(SHEET_PATH):
		_sprite.texture = load(SHEET_PATH)
	_sprite.hframes = 4
	_sprite.frame = 0
	_sprite.scale = Vector2(0.76, 0.76)
	_sprite.centered = true
	_sprite.offset = Vector2(0.0, -72.0)
	if ResourceLoader.exists(FLASH_SHADER_PATH):
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = load(FLASH_SHADER_PATH)
		_flash_mat.set_shader_parameter("flash_amount", 0.0)
		_sprite.material = _flash_mat
	add_child(_sprite)

	_attack_area = Area2D.new()
	_attack_area.collision_layer = 8
	_attack_area.collision_mask = 2
	var a_col: CollisionShape2D = CollisionShape2D.new()
	var a_rect: RectangleShape2D = RectangleShape2D.new()
	a_rect.size = Vector2(88.0, 74.0)
	a_col.shape = a_rect
	_attack_area.add_child(a_col)
	_attack_area.position = Vector2(-28.0, -38.0)
	add_child(_attack_area)

	_ink_trail = CPUParticles2D.new()
	_ink_trail.position = Vector2(0.0, -42.0)
	_ink_trail.z_index = -1
	_ink_trail.amount = 24
	_ink_trail.lifetime = 0.85
	_ink_trail.preprocess = 0.6
	_ink_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ink_trail.emission_rect_extents = Vector2(28.0, 26.0)
	_ink_trail.direction = Vector2(0.0, -1.0)
	_ink_trail.spread = 45.0
	_ink_trail.gravity = Vector2(0.0, -16.0)
	_ink_trail.initial_velocity_min = 8.0
	_ink_trail.initial_velocity_max = 22.0
	_ink_trail.scale_amount_min = 2.5
	_ink_trail.scale_amount_max = 5.0
	_ink_trail.color = Color(0.05, 0.08, 0.10, 0.62)
	add_child(_ink_trail)

	_set_facing(-1)
	hp_updated.emit(current_hp, max_hp, phase)


func _set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	# 原图墨蛟默认面朝左，朝右时 flip_h = true
	if _sprite != null:
		_sprite.flip_h = (_facing > 0)
	if _attack_area != null:
		_attack_area.position = Vector2(float(_facing) * 28.0, -38.0)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	return (nodes[0] as Node2D) if not nodes.is_empty() else null


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func is_executable() -> bool:
	return _state != State.DEAD and (current_poise <= 0.0 or get_hp_ratio() <= 0.16)


func take_poise_damage(amount: float) -> void:
	if _state == State.DEAD or amount <= 0.0:
		return
	current_poise = maxf(0.0, current_poise - amount)
	if current_poise <= 0.0:
		apply_poise_stagger(2.8)
		AudioManager.play_sfx("hit_poise_break", 0.04, 1.2)


func receive_execution(exec_dir: int) -> void:
	if _state == State.DEAD:
		return
	was_executed = true
	if get_hp_ratio() <= 0.28:
		current_hp = 0
		_die()
	else:
		current_poise = max_poise
		take_hit(int(round(float(max_hp) * 0.24)), Vector2(float(exec_dir) * 160.0, -40.0), true, exec_dir)


func apply_poise_stagger(duration: float) -> void:
	if _state == State.DEAD:
		return
	_state = State.STAGGER
	_state_timer = maxf(_state_timer, duration * 0.75)
	_sprite.frame = 3


func _physics_process(delta: float) -> void:
	_anim_clock += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 0.0)

	if _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	var player: Node2D = _find_player()
	var dir_to_p: int = _facing
	var dist_x: float = 999.0
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dir_to_p = 1 if player.global_position.x >= global_position.x else -1

	match _state:
		State.IDLE_COIL:
			_sprite.frame = 0
			_set_facing(dir_to_p)
			var stalk_speed: float = 82.0 if phase >= 2 else 58.0
			velocity.x = float(_facing) * stalk_speed if dist_x > 64.0 else move_toward(velocity.x, 0.0, 320.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0 or dist_x <= 120.0:
				_state = State.ROAR_TELEGRAPH
				_state_timer = 0.38 if phase >= 2 else 0.54
				velocity.x = 0.0
				_sprite.frame = 1
				AudioManager.play_sfx("swing_charge", 0.08, -1.0)

		State.ROAR_TELEGRAPH:
			_sprite.frame = 1
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.LUNGE_SWEEP
				_state_timer = 0.44 if phase >= 2 else 0.38
				_attack_dealt = false
				_sprite.frame = 2
				var lunge_spd: float = 235.0 if phase >= 2 else 180.0
				velocity.x = float(_facing) * lunge_spd
				AudioManager.play_sfx("swing_heavy", 0.06, 0.5)
				GameState.trigger_screen_shake(4.2 if phase >= 2 else 2.8, Vector2(_facing, 0.1))

		State.LUNGE_SWEEP:
			_sprite.frame = 2
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.08:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						var dmg: int = attack_damage + (5 if phase >= 2 else 0)
						body.call("take_hit", dmg, global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = 0.52 if phase >= 2 else 0.72
				_sprite.frame = 3

		State.RECOVER:
			_sprite.frame = 3
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.IDLE_COIL
				_state_timer = 0.48 if phase >= 2 else 0.80

		State.STAGGER:
			_sprite.frame = 3
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.IDLE_COIL
				_state_timer = 0.42

	velocity.y += GRAVITY * delta
	move_and_slide()
	# 严格约束在断桥有效战场区间内（二阶段随栏栅收紧）
	global_position.x = clampf(global_position.x, arena_left + 32.0, arena_right - 32.0)
	queue_redraw()


func take_hit(damage: int, knockback: Vector2, is_crit: bool, _hit_dir: int) -> bool:
	if _state == State.DEAD:
		return false
	current_hp = maxi(0, current_hp - damage)
	velocity.x += knockback.x * 0.28
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	_flash_timer = 0.072 if is_crit else 0.052
	hp_updated.emit(current_hp, max_hp, phase)

	if current_hp <= 0:
		_die()
		return true

	# 50% 血量触发二阶段：断桥边缘栏栅收紧！
	if phase == 1 and get_hp_ratio() <= 0.50:
		phase = 2
		_state = State.ROAR_TELEGRAPH
		_state_timer = 0.55
		_sprite.frame = 1
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.0)
		GameState.trigger_screen_shake(7.5, Vector2(0.0, 1.0))
		phase_changed.emit(2)
		hp_updated.emit(current_hp, max_hp, phase)
	return true


func _die() -> void:
	_state = State.DEAD
	collision_layer = 0
	_attack_area.monitoring = false
	_sprite.frame = 3
	if _ink_trail != null:
		_ink_trail.emitting = false
	AudioManager.play_sfx("execute_ink", 0.05, 1.0)
	GameState.mark_permanent_enemy_defeated(boss_id)
	GameState.add_xp(240 * (2 if was_executed else 1))
	hp_updated.emit(0, max_hp, phase)
	boss_defeated.emit(boss_id, global_position + Vector2(0.0, -20.0))

	var tw: Tween = create_tween()
	tw.tween_interval(0.95)
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.55)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if _state == State.DEAD:
		return
	# 二阶段周身暗红劫气光晕
	if phase >= 2:
		var pulse: float = 0.55 + 0.45 * sin(_anim_clock * 6.0)
		draw_arc(Vector2(0.0, -48.0), 46.0, 0.0, TAU, 36, Color(0.86, 0.24, 0.20, 0.36 * pulse), 2.0)
	if _state == State.ROAR_TELEGRAPH:
		var p2: float = 0.65 + 0.35 * sin(_anim_clock * 14.0)
		draw_circle(Vector2(float(_facing) * 18.0, -68.0), 12.0 * p2, Color(0.92, 0.25, 0.20, 0.32))
