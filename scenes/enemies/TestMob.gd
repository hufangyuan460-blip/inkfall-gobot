extends CharacterBody2D
class_name TestMob
## 《墨劫》通用多原型敌人（支持 melee / red_glint_blade / shield_guard / ranged）：
## - 完整细韧性条（poise）+ 破韧「一笔绝墨」朱砂处决印（is_executable / receive_execution，处决双倍掉落+双倍经验）；
## - 红光蓄力刀兵（red_glint_blade）带极具辨识度的朱砂十字红光前摇 + 提示音；
## - 持盾墨卫（shield_guard）正面举盾减伤，重击/镇岳印/飞白掠/弹反可瞬间破盾；
## - 断崖墨弓手（ranged）远程发射可被弹反的暗红墨箭。

signal defeated(enemy_id: String, drop_item_id: String, drop_pos: Vector2)

const GRAVITY: float = 820.0
const PATROL_SPEED: float = 44.0
const CHASE_SPEED: float = 84.0
const JUMP_VELOCITY: float = -300.0
const DETECT_RANGE: float = 195.0
const ATTACK_RANGE: float = 46.0
const RANGED_DETECT_RANGE: float = 290.0
const ATTACK_VERTICAL_TOLERANCE: float = 42.0

enum AiState { PATROL, CHASE, WINDUP, ATTACK, RECOVER, HURT, POISE_BROKEN, DEAD }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_area: Area2D = $AttackArea

var enemy_id: String = "test_mob"
var enemy_tier: String = "common"
var archetype: String = "melee" # "melee" | "red_glint_blade" | "shield_guard" | "ranged"
var is_permanent: bool = false
var mob_scale: float = 1.0
var guaranteed_drops: Array = []
var first_clear_drops: Array = []
var display_name: String = "墨瘴游魂"
var skin_id: String = "enemy_ink_demon"
var max_hp: int = 110
var current_hp: int = 110
var max_poise: float = 65.0
var current_poise: float = 65.0
var attack_damage: int = 16
var xp_reward: int = 40
var patrol_range: float = 70.0
var drop_item_id: String = "ink_jade_shard"
var was_executed: bool = false

var _shield_intact: bool = false
var _spawn_x: float = 320.0
var _facing: int = -1
var _state: AiState = AiState.PATROL
var _state_timer: float = 0.0
var _attack_dealt: bool = false
var _is_red_glint_windup: bool = false
var _alerted: bool = false
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var _ink_trail: CPUParticles2D = null
var _anim_clock: float = 0.0
var _jump_cd: float = 0.0
var _drop_cd: float = 0.0
var _stuck_timer: float = 0.0
var _last_x: float = 0.0
var _poise_regen_delay: float = 0.0


func configure(cfg: Dictionary, ground_y: float) -> void:
	enemy_id = str(cfg.get("id", "test_mob"))
	enemy_tier = str(cfg.get("tier", "common"))
	archetype = str(cfg.get("archetype", "melee"))
	is_permanent = bool(cfg.get("permanent", false))
	mob_scale = clampf(float(cfg.get("scale", 1.0)), 0.8, 1.8)
	guaranteed_drops = (cfg.get("guaranteed_drops", []) as Array).duplicate()
	first_clear_drops = (cfg.get("first_clear_drops", []) as Array).duplicate()
	display_name = str(cfg.get("name", "墨瘴游魂"))
	skin_id = str(cfg.get("skin_id", "enemy_ink_demon"))
	max_hp = maxi(30, int(cfg.get("max_hp", 110)))
	current_hp = max_hp
	max_poise = maxf(30.0, float(cfg.get("max_poise", 100.0 if enemy_tier == "elite" else 65.0)))
	current_poise = max_poise
	attack_damage = maxi(5, int(cfg.get("attack_damage", 16)))
	xp_reward = maxi(10, int(cfg.get("xp_reward", 120 if enemy_tier == "elite" else 42)))
	patrol_range = float(cfg.get("patrol_range", 70.0))
	drop_item_id = str(cfg.get("drop_item_id", "ink_jade_shard"))
	_shield_intact = (archetype == "shield_guard")
	_spawn_x = float(cfg.get("x", 320.0))
	var spawn_y: float = float(cfg.get("y", ground_y))
	global_position = Vector2(_spawn_x, spawn_y)


func _ready() -> void:
	add_to_group("enemies")
	scale = Vector2.ONE * mob_scale
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, skin_id)
	_build_ink_demon_trail()
	_set_facing(-1)
	_play_anim("idle")


func _build_ink_demon_trail() -> void:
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
	sprite.flip_h = (_facing > 0)
	attack_area.position = Vector2(_facing * 24.0, -22.0)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node2D


func is_executable() -> bool:
	return _state == AiState.POISE_BROKEN and current_hp > 0


func break_shield() -> void:
	if _shield_intact:
		_shield_intact = false
		AudioManager.play_sfx("hit_poise_break", 0.05)
		take_poise_damage(35.0)
		queue_redraw()


func take_poise_damage(amount: float) -> void:
	if _state == AiState.DEAD or amount <= 0.0:
		return
	current_poise = maxf(0.0, current_poise - amount)
	_poise_regen_delay = 2.6
	if current_poise <= 0.0 and _state != AiState.POISE_BROKEN:
		_state = AiState.POISE_BROKEN
		_state_timer = 3.2
		_is_red_glint_windup = false
		AudioManager.play_sfx("hit_poise_break", 0.04, 1.0)
		_play_anim("hurt", true)
	queue_redraw()


func receive_execution(exec_dir: int) -> void:
	if _state == AiState.DEAD:
		return
	was_executed = true
	current_hp = 0
	velocity = Vector2(float(exec_dir) * 210.0, -75.0)
	_die()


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
	if _poise_regen_delay > 0.0:
		_poise_regen_delay = maxf(0.0, _poise_regen_delay - delta)
	elif _state != AiState.POISE_BROKEN and _state != AiState.DEAD and current_poise < max_poise:
		current_poise = minf(max_poise, current_poise + 14.0 * delta)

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
			velocity.x = float(_facing) * (PATROL_SPEED * 0.65 if archetype == "ranged" else PATROL_SPEED)
			if is_on_wall():
				_set_facing(-_facing)
			elif global_position.x <= _spawn_x - patrol_range:
				_set_facing(1)
			elif global_position.x >= _spawn_x + patrol_range:
				_set_facing(-1)
			_play_anim("run")
			var det: float = RANGED_DETECT_RANGE if archetype == "ranged" else DETECT_RANGE
			if dist_x <= det and absf(dy) <= 135.0:
				_alerted = true
				_state = AiState.CHASE

		AiState.CHASE:
			_set_facing(dir_to_player)
			if archetype == "ranged":
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				if dist_x <= RANGED_DETECT_RANGE and absf(dy) <= 84.0:
					_state = AiState.WINDUP
					_state_timer = 0.52
					_is_red_glint_windup = false
					_play_anim("idle")
				elif dist_x > RANGED_DETECT_RANGE * 1.4:
					_state = AiState.PATROL
			elif dist_x <= ATTACK_RANGE and absf(dy) <= ATTACK_VERTICAL_TOLERANCE:
				_state = AiState.WINDUP
				_is_red_glint_windup = (archetype == "red_glint_blade")
				_state_timer = 0.46 if _is_red_glint_windup else 0.28
				velocity.x = 0.0
				_play_anim("idle")
				if _is_red_glint_windup:
					AudioManager.play_sfx("swing_charge", 0.05, 0.5)
					if player != null and player.has_method("show_micro_hint") and not GameState.seen_micro_hints.has("red_glint"):
						GameState.seen_micro_hints["red_glint"] = true
						player.call("show_micro_hint", "红光预警！[F]弹反 / [Shift]闪避", 2.0)
				queue_redraw()
			elif dist_x > DETECT_RANGE * 1.55 and absf(dy) > 150.0:
				_state = AiState.PATROL
			else:
				var spd: float = CHASE_SPEED * (0.76 if archetype == "shield_guard" else 1.0)
				velocity.x = float(_facing) * spd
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
				_state_timer = 0.36
				_attack_dealt = false
				if archetype == "ranged":
					_fire_ranged_bolt()
					_attack_dealt = true
					_play_anim("attack1", true)
				else:
					velocity.x = float(_facing) * (128.0 if _is_red_glint_windup else 68.0)
					AudioManager.play_sfx("swing_heavy" if _is_red_glint_windup else "swing_light", 0.08, -1.5)
					_play_anim("attack1", true)

		AiState.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer <= 0.26 and _state_timer >= 0.08:
				for body in attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						var dmg: int = int(round(float(attack_damage) * (1.35 if _is_red_glint_windup else 1.0)))
						body.call("take_hit", dmg, global_position.x, self, _is_red_glint_windup)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_is_red_glint_windup = false
				_state = AiState.RECOVER
				_state_timer = 0.72 if archetype == "ranged" else 0.48
				_play_anim("idle")

		AiState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE if dist_x <= (RANGED_DETECT_RANGE if archetype == "ranged" else DETECT_RANGE * 1.25) else AiState.PATROL

		AiState.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE

		AiState.POISE_BROKEN:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				current_poise = max_poise * 0.55
				_state = AiState.CHASE

	velocity.y += GRAVITY * delta
	move_and_slide()
	queue_redraw()


func _fire_ranged_bolt() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	AudioManager.play_sfx("swing_light", 0.09, -2.0)
	var bolt: EnemyProjectile = EnemyProjectile.new()
	bolt.setup(global_position + Vector2(float(_facing) * 16.0, -24.0), _facing, attack_damage, self)
	parent_node.add_child(bolt)


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func apply_poise_stagger(duration: float) -> void:
	if _state == AiState.DEAD or _state == AiState.POISE_BROKEN:
		return
	_state = AiState.HURT
	_state_timer = maxf(_state_timer, duration)
	_play_anim("hurt", true)
	queue_redraw()


func take_hit(damage: int, knockback: Vector2, is_crit: bool, hit_dir: int) -> bool:
	if _state == AiState.DEAD:
		return false
	# 持盾墨卫正面迎击减伤 55%（绕后或重击/技能破盾不受减伤）
	var effective_dmg: int = damage
	var hit_from_front: bool = (hit_dir == -_facing)
	if _shield_intact and hit_from_front and not is_crit:
		effective_dmg = maxi(2, int(round(float(damage) * 0.45)))
		AudioManager.play_sfx("hit_crit_metal", 0.08, -3.5)

	current_hp = maxi(0, current_hp - effective_dmg)
	_alerted = true
	_set_facing(-hit_dir)
	velocity = knockback * (0.45 if _shield_intact else 1.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	_flash_timer = 0.068 if is_crit else 0.052

	if current_hp <= 0:
		_die()
		return true

	if _state != AiState.POISE_BROKEN:
		_state = AiState.HURT
		_state_timer = 0.30 if is_crit else 0.22
		_play_anim("hurt", true)
	queue_redraw()
	return true


func _die() -> void:
	_state = AiState.DEAD
	_is_red_glint_windup = false
	collision_layer = 0
	attack_area.monitoring = false
	if _ink_trail != null:
		_ink_trail.emitting = false
	AudioManager.play_sfx("hit_poise_break", 0.06, -1.5)
	_play_anim("death", true)
	if is_permanent:
		GameState.mark_permanent_enemy_defeated(enemy_id)
	else:
		GameState.mark_enemy_defeated(enemy_id)
	# 击杀增长独立等级经验（一笔绝墨处决享双倍爆量经验！）
	GameState.add_xp(xp_reward * (2 if was_executed else 1))
	GameState.add_ink_intent(14.0)
	defeated.emit(enemy_id, drop_item_id, global_position + Vector2(0.0, -18.0))
	queue_redraw()

	var tw: Tween = create_tween()
	tw.tween_interval(0.75)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.35)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if _state == AiState.DEAD:
		return
	var eye_pulse: float = 0.65 + 0.35 * sin(_anim_clock * 5.2)
	var eye_pos: Vector2 = Vector2(_facing * 3.5, -40.5)
	draw_circle(eye_pos, 3.0, Color(0.88, 0.22, 0.18, 0.28 * eye_pulse))
	draw_circle(eye_pos, 1.1, Color(0.98, 0.36, 0.28, 0.90 * eye_pulse))

	# 持盾墨卫正面暗铁墨盾视觉
	if _shield_intact:
		var sx: float = float(_facing) * 11.0
		draw_rect(Rect2(sx - 3.0, -34.0, 6.0, 24.0), Color(0.14, 0.19, 0.22, 0.92))
		draw_rect(Rect2(sx - 3.0, -34.0, 6.0, 24.0), Color(0.62, 0.74, 0.78, 0.88), false, 1.2)

	# 极其清晰的红光博弈前摇（朱砂十字星芒 + 暗红蓄力气场，引导玩家踩出完美弹反/闪避）
	if _state == AiState.WINDUP:
		var gp: Vector2 = Vector2(_facing * 8.0, -40.0)
		if _is_red_glint_windup:
			var sp: float = 12.0 + 4.5 * sin(_anim_clock * 22.0)
			draw_circle(gp, sp * 1.35, Color(0.92, 0.16, 0.12, 0.13))
			draw_arc(gp, sp * 1.18, 0.0, TAU, 20, Color(0.98, 0.26, 0.18, 0.58), 1.4)
			draw_circle(gp, sp * 0.72, Color(0.92, 0.18, 0.14, 0.42))
			draw_line(gp + Vector2(-sp * 1.35, 0), gp + Vector2(sp * 1.35, 0), Color(0.98, 0.24, 0.18, 0.98), 2.6)
			draw_line(gp + Vector2(0, -sp * 1.35), gp + Vector2(0, sp * 1.35), Color(0.98, 0.24, 0.18, 0.98), 2.6)
			draw_line(gp + Vector2(-sp * 0.62, -sp * 0.62), gp + Vector2(sp * 0.62, sp * 0.62), Color(0.98, 0.34, 0.24, 0.72), 1.2)
			draw_circle(gp, 3.2, Color(1.0, 0.96, 0.88, 1.0))
		else:
			draw_circle(gp, 4.2, Color(0.88, 0.24, 0.20, 0.92))
			draw_circle(gp, 1.8, Color(0.98, 0.93, 0.85, 0.96))

	# 破韧可处决：头顶高对比朱砂「绝」印记脉冲
	if _state == AiState.POISE_BROKEN:
		var ep: float = 0.72 + 0.28 * sin(_anim_clock * 12.0)
		var sc_pos: Vector2 = Vector2(0.0, -72.0)
		draw_circle(sc_pos, 9.0 * ep, Color(0.88, 0.20, 0.16, 0.88))
		draw_arc(sc_pos, 11.5 * ep, 0.0, TAU, 20, Color(0.98, 0.90, 0.76, 0.95), 1.4)

	# 血条 + 细韧性条
	if current_hp < max_hp or current_poise < max_poise or _alerted or enemy_tier == "elite":
		var bar_w: float = 42.0 if enemy_tier == "elite" else 30.0
		var bar_h: float = 4.0 if enemy_tier == "elite" else 3.0
		var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
		var pos: Vector2 = Vector2(-bar_w * 0.5, -58.0)
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 5)), Color(0.05, 0.06, 0.08, 0.88))
		var bar_col: Color = Color(0.88, 0.42, 0.22, 0.96) if enemy_tier == "elite" else Color(0.78, 0.23, 0.21, 0.95)
		draw_rect(Rect2(pos, Vector2(bar_w * ratio, bar_h)), bar_col)
		# 紧贴血条下方的细琥珀韧性条
		var p_ratio: float = clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0)
		var p_col: Color = Color(0.92, 0.26, 0.20, 0.98) if _state == AiState.POISE_BROKEN else Color(0.88, 0.72, 0.36, 0.94)
		draw_rect(Rect2(pos + Vector2(0, bar_h + 1), Vector2(bar_w * p_ratio, 2.0)), p_col)


func _play_anim(anim_name: String, restart: bool = false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	if restart or sprite.animation != anim_name:
		sprite.play(anim_name)
