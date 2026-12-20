extends CharacterBody2D
class_name TestMob
## 《墨劫》测试小怪（赤面墨浪人，LuizMelo CC0 Martial Hero 2）：
## 巡逻 -> 警戒追击 -> 起手预警挥砍 -> 受击纯白闪帧(2~3帧)+击退硬直 -> 死亡掉落测试物品 -> 坐引魂灯重置。

signal defeated(enemy_id: String, drop_item_id: String, drop_pos: Vector2)

const GRAVITY: float = 820.0
const PATROL_SPEED: float = 44.0
const CHASE_SPEED: float = 84.0
const JUMP_VELOCITY: float = -300.0
const DETECT_RANGE: float = 185.0
const ATTACK_RANGE: float = 46.0
const ATTACK_VERTICAL_TOLERANCE: float = 42.0

enum AiState { PATROL, CHASE, WINDUP, ATTACK, RECOVER, HURT, DEAD }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_area: Area2D = $AttackArea

var enemy_id: String = "test_mob"
var display_name: String = "墨瘴游魂"
var skin_id: String = "enemy_ink_demon"
var max_hp: int = 110
var current_hp: int = 110
var attack_damage: int = 16
var patrol_range: float = 70.0
var drop_item_id: String = "ink_jade_shard"

var _spawn_x: float = 320.0
var _facing: int = -1
var _state: AiState = AiState.PATROL
var _state_timer: float = 0.0
var _attack_dealt: bool = false
var _alerted: bool = false
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var _ink_trail: CPUParticles2D = null
var _anim_clock: float = 0.0
var _jump_cd: float = 0.0
var _drop_cd: float = 0.0
var _stuck_timer: float = 0.0
var _last_x: float = 0.0


func configure(cfg: Dictionary, ground_y: float) -> void:
	enemy_id = str(cfg.get("id", "test_mob"))
	display_name = str(cfg.get("name", "墨瘴游魂"))
	skin_id = str(cfg.get("skin_id", "enemy_ink_demon"))
	max_hp = maxi(30, int(cfg.get("max_hp", 110)))
	current_hp = max_hp
	attack_damage = maxi(5, int(cfg.get("attack_damage", 16)))
	patrol_range = float(cfg.get("patrol_range", 70.0))
	drop_item_id = str(cfg.get("drop_item_id", "ink_jade_shard"))
	_spawn_x = float(cfg.get("x", 320.0))
	var spawn_y: float = float(cfg.get("y", ground_y))
	global_position = Vector2(_spawn_x, spawn_y)


func _ready() -> void:
	add_to_group("enemies")
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, skin_id)
	_build_ink_demon_trail()
	_set_facing(-1)
	_play_anim("idle")


func _build_ink_demon_trail() -> void:
	# 墨瘴游魂 / 墨傀周身溢散的浓墨烟雾尾迹
	_ink_trail = CPUParticles2D.new()
	_ink_trail.name = "InkDemonMistTrail"
	_ink_trail.position = Vector2(0.0, -24.0)
	_ink_trail.z_index = -1
	_ink_trail.amount = 16
	_ink_trail.lifetime = 0.72
	_ink_trail.preprocess = 0.5
	_ink_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ink_trail.emission_rect_extents = Vector2(7.0, 16.0)
	_ink_trail.direction = Vector2(0.0, -1.0)
	_ink_trail.spread = 38.0
	_ink_trail.gravity = Vector2(0.0, -18.0)
	_ink_trail.initial_velocity_min = 6.0
	_ink_trail.initial_velocity_max = 18.0
	_ink_trail.scale_amount_min = 2.0
	_ink_trail.scale_amount_max = 4.2
	_ink_trail.color = Color(0.055, 0.085, 0.105, 0.58)
	add_child(_ink_trail)


func _set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	# kenji 原图默认面朝左，因此朝右时 flip_h = true
	sprite.flip_h = (_facing > 0)
	attack_area.position = Vector2(_facing * 24.0, -22.0)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node2D


func _physics_process(delta: float) -> void:
	_anim_clock += delta
	if _jump_cd > 0.0:
		_jump_cd = maxf(0.0, _jump_cd - delta)
	if _drop_cd > 0.0:
		_drop_cd = maxf(0.0, _drop_cd - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 0.0)

	if _state == AiState.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	var player: Node2D = _find_player()
	var dist_x: float = 9999.0
	var dy: float = 0.0
	var dir_to_player: int = _facing
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dy = player.global_position.y - global_position.y
		dir_to_player = 1 if player.global_position.x >= global_position.x else -1

	match _state:
		AiState.PATROL:
			velocity.x = float(_facing) * PATROL_SPEED
			if is_on_wall():
				_set_facing(-_facing)
			elif global_position.x <= _spawn_x - patrol_range:
				_set_facing(1)
			elif global_position.x >= _spawn_x + patrol_range:
				_set_facing(-1)
			_play_anim("run")
			if dist_x <= DETECT_RANGE and absf(dy) <= 135.0:
				_alerted = true
				_state = AiState.CHASE

		AiState.CHASE:
			_set_facing(dir_to_player)
			if dist_x <= ATTACK_RANGE and absf(dy) <= ATTACK_VERTICAL_TOLERANCE:
				_state = AiState.WINDUP
				_state_timer = 0.26
				velocity.x = 0.0
				_play_anim("idle")
				queue_redraw()
			elif dist_x > DETECT_RANGE * 1.55 and absf(dy) > 150.0:
				_state = AiState.PATROL
			else:
				velocity.x = float(_facing) * CHASE_SPEED
				# 智能跨层追击：玩家在更高台阶/竹台上、或撞到石阶侧壁时，自动起跳攀登！
				if is_on_floor():
					if absf(global_position.x - _last_x) < 0.35:
						_stuck_timer += delta
					else:
						_stuck_timer = 0.0
					var need_climb: bool = (dy < -16.0 and dist_x < 175.0) or is_on_wall() or _stuck_timer > 0.28
					var need_drop: bool = (dy > 26.0 and global_position.y < 222.0 and dist_x < 140.0)
					if need_climb and _jump_cd <= 0.0:
						velocity.y = JUMP_VELOCITY
						velocity.x = float(_facing) * (CHASE_SPEED * 1.25)
						_jump_cd = 0.65
						_stuck_timer = 0.0
						AudioManager.play_sfx("jump_cloth", 0.08, -5.0)
						_play_anim("jump")
					elif need_drop and _drop_cd <= 0.0:
						# 玩家在下层地面：从单向竹木高台轻盈落下追击
						position.y += 3.0
						_drop_cd = 0.55
					else:
						_play_anim("run")
				else:
					_play_anim("jump" if velocity.y < 0.0 else "fall")
			_last_x = global_position.x

		AiState.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			queue_redraw()
			if _state_timer <= 0.0:
				_state = AiState.ATTACK
				_state_timer = 0.34
				_attack_dealt = false
				velocity.x = float(_facing) * 65.0
				AudioManager.play_sfx("swing_light", 0.09, -2.5)
				_play_anim("attack1", true)

		AiState.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer <= 0.22 and _state_timer >= 0.10:
				for body in attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						if bool(body.call("take_hit", attack_damage, global_position.x)):
							_attack_dealt = true
							break
			if _state_timer <= 0.0:
				_state = AiState.RECOVER
				_state_timer = 0.46
				_play_anim("idle")

		AiState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE if dist_x <= DETECT_RANGE * 1.25 else AiState.PATROL

		AiState.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE

	velocity.y += GRAVITY * delta
	move_and_slide()
	queue_redraw()


func take_hit(damage: int, knockback: Vector2, is_crit: bool, hit_dir: int) -> bool:
	if _state == AiState.DEAD:
		return false
	current_hp = maxi(0, current_hp - damage)
	_alerted = true
	_set_facing(-hit_dir)
	velocity = knockback
	# 受击纯白剪影闪帧（2~3 帧 ≈ 55ms）
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	_flash_timer = 0.068 if is_crit else 0.052

	if current_hp <= 0:
		_die()
		return true

	_state = AiState.HURT
	_state_timer = 0.30 if is_crit else 0.22
	_play_anim("hurt", true)
	queue_redraw()
	return true


func _die() -> void:
	_state = AiState.DEAD
	collision_layer = 0
	attack_area.monitoring = false
	if _ink_trail != null:
		_ink_trail.emitting = false
	AudioManager.play_sfx("hit_poise_break", 0.06, -1.5)
	_play_anim("death", true)
	GameState.mark_enemy_defeated(enemy_id)
	defeated.emit(enemy_id, drop_item_id, global_position + Vector2(0.0, -18.0))
	queue_redraw()

	var tw: Tween = create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if _state == AiState.DEAD:
		return
	# 墨妖幽暗朱砂眼眸微光（呼吸闪烁，强化东方墨傀辨识度）
	var eye_pulse: float = 0.65 + 0.35 * sin(_anim_clock * 5.2)
	var eye_pos: Vector2 = Vector2(_facing * 3.5, -40.5)
	draw_circle(eye_pos, 3.0, Color(0.88, 0.22, 0.18, 0.28 * eye_pulse))
	draw_circle(eye_pos, 1.1, Color(0.98, 0.36, 0.28, 0.90 * eye_pulse))

	# 起手预警强烈朱砂闪芒
	if _state == AiState.WINDUP:
		draw_circle(Vector2(_facing * 6.0, -40.0), 4.2, Color(0.88, 0.24, 0.20, 0.92))
		draw_circle(Vector2(_facing * 6.0, -40.0), 1.8, Color(0.98, 0.93, 0.85, 0.96))

	if current_hp < max_hp or _alerted:
		var bar_w: float = 30.0
		var bar_h: float = 3.0
		var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
		var pos: Vector2 = Vector2(-bar_w * 0.5, -56.0)
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 2)), Color(0.05, 0.06, 0.08, 0.88))
		draw_rect(Rect2(pos, Vector2(bar_w * ratio, bar_h)), Color(0.78, 0.23, 0.21, 0.95))


func _play_anim(anim_name: String, restart: bool = false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	if restart or sprite.animation != anim_name:
		sprite.play(anim_name)
