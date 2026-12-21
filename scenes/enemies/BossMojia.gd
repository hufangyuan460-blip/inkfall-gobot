extends CharacterBody2D
class_name BossMojia
## 第一章关底 Boss「守桥人 · 墨蛟」（V7 完整 2.5 阶段）：
## - 复用 assets/sprites/boss/boss-mojia-sheet.png 4 帧透明 RGBA 贴图 + 程序化呼吸/蓄力/俯冲拉伸；
## - 一阶段（100%→50%）：盘踞逼近 → 红雷蓄力 → 俯冲墨浪横扫 → 俯伏破绽；
## - 二阶段（≤50%）：触发 phase_changed(2)；断桥两侧栏栅向内收紧，追加墨浪弹幕；
## - 三阶段（≤18% 残血狂潮）：触发 phase_changed(3)；速度/出招频率骤增、连环墨浪；
## - 击败后永久记录 + 首通必掉朱砂匣 + 赤印钥 + 半张旧封条；开启第二章封印门与章末悬念字幕。

signal phase_changed(new_phase: int)
signal boss_defeated(boss_id: String, drop_pos: Vector2)
signal hp_updated(current_hp: int, max_hp: int, phase: int)

const SHEET_PATH: String = "res://assets/sprites/boss/boss-mojia-pixel.png"
const FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
const GRAVITY: float = 820.0

enum State { IDLE_COIL, ROAR_TELEGRAPH, LUNGE_SWEEP, RECOVER, STAGGER, DEAD }

var boss_id: String = "ch1_boss_mojia"
var display_name: String = "守桥人 · 墨蛟"
var max_hp: int = 6000
var current_hp: int = 6000
var max_poise: float = 300.0
var current_poise: float = 300.0
var attack_damage: int = 38
var phase: int = 1
var arena_left: float = 30.0
var arena_right: float = 930.0
var was_executed: bool = false
var phase3_threshold: float = 0.18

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
var _spd_mult: float = 1.0
var _wave_cd: float = 1.8
var _poise_immune_timer: float = 0.0

# V7.3 受击顿帧微振（Per-Target Hit-Jitter）
var hit_jitter: HitJitterState = HitJitterState.new()
var hit_jitter_offset: Vector2 = Vector2.ZERO
var hit_jitter_timer: float = 0.0
var hit_jitter_total: float = 0.0
var hit_jitter_phase: int = 0


func configure(cfg: Dictionary) -> void:
	boss_id = str(cfg.get("id", "ch1_boss_mojia"))
	display_name = str(cfg.get("name", "守桥人 · 墨蛟"))
	var hp_mult: float = GameState.get_difficulty_mult("enemy_hp_mult", 1.0)
	var atk_mult: float = GameState.get_difficulty_mult("enemy_attack_mult", 1.0)
	var poise_mult: float = GameState.get_difficulty_mult("poise_mult", 1.0)
	_spd_mult = clampf(GameState.get_difficulty_mult("attack_speed_mult", 1.0), 0.55, 1.5)
	max_hp = maxi(120, int(round(float(cfg.get("max_hp", 6000)) * hp_mult)))
	current_hp = max_hp
	max_poise = maxf(60.0, float(cfg.get("max_poise", 300.0)) * poise_mult)
	current_poise = max_poise
	attack_damage = maxi(6, int(round(float(cfg.get("attack_damage", 38)) * atk_mult)))
	arena_left = float(cfg.get("arena_left", 30.0))
	arena_right = float(cfg.get("arena_right", 930.0))
	phase3_threshold = clampf(float(cfg.get("phase3_threshold", 0.18)), 0.05, 0.35)
	_poise_immune_timer = 0.0
	global_position = Vector2(float(cfg.get("x", 580.0)), float(cfg.get("y", 230.0)))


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
	rect.size = Vector2(78.0, 90.0)
	_body_col.shape = rect
	_body_col.position = Vector2(0.0, -45.0)
	add_child(_body_col)

	_sprite = Sprite2D.new()
	_sprite.name = "BossSprite"
	if ResourceLoader.exists(SHEET_PATH):
		_sprite.texture = load(SHEET_PATH)
	_sprite.hframes = 4
	_sprite.frame = 0
	_sprite.scale = Vector2(1.0, 1.0)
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
	a_rect.size = Vector2(96.0, 84.0)
	a_col.shape = a_rect
	_attack_area.add_child(a_col)
	_attack_area.position = Vector2(-28.0, -42.0)
	add_child(_attack_area)

	_ink_trail = CPUParticles2D.new()
	_ink_trail.position = Vector2(0.0, -48.0)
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
	if _sprite != null:
		_sprite.flip_h = (_facing > 0)
	if _attack_area != null:
		_attack_area.position = Vector2(float(_facing) * 30.0, -38.0)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	return (nodes[0] as Node2D) if not nodes.is_empty() else null


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func is_executable() -> bool:
	return _state != State.DEAD and (current_poise <= 0.0 or get_hp_ratio() <= 0.14)


func take_poise_damage(amount: float) -> void:
	if _state == State.DEAD or amount <= 0.0:
		return
	# 硬直中/起身霸体免疫期不可再次触发破韧（防止持续攻击无限刷硬直）
	if _state == State.STAGGER or _poise_immune_timer > 0.0:
		return
	var had_poise: bool = current_poise > 0.0
	current_poise = maxf(0.0, current_poise - amount)
	if had_poise and current_poise <= 0.0:
		start_hit_jitter(0.0, 2.5)
		apply_poise_stagger(2.8)
		# V7.3 破韧：分层错峰 + BGM duck + 微推镜 + 双马达震动
		AudioManager.play_layered_sfx([
			{"pool": "hit_poise_break", "delay_ms": 0, "volume_db": 1.2},
			{"pool": "hit_heavy_thud", "delay_ms": 8, "volume_db": -3.0},
			{"pool": "hit_crit_metal", "delay_ms": 14, "volume_db": -4.0, "pitch_scale": 1.1},
		])
		AudioManager.duck_bgm()
		GameState.trigger_micro_zoom(1.06)
		var ic: Node = get_node_or_null("/root/InputConfigSystem")
		if ic != null:
			ic.call("vibrate", 0.55, 0.95, 0.2, "poise_break", 60)


func receive_execution(exec_dir: int) -> void:
	if _state == State.DEAD:
		return
	was_executed = true
	if get_hp_ratio() <= 0.28 or phase >= 3:
		current_hp = 0
		_die()
	else:
		current_poise = max_poise
		take_hit(int(round(float(max_hp) * 0.24)), Vector2(float(exec_dir) * 160.0, -40.0), true, exec_dir)


func apply_poise_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.STAGGER or _poise_immune_timer > 0.0:
		return
	_state = State.STAGGER
	_state_timer = maxf(0.4, duration * 0.75)
	velocity.x = 0.0
	_attack_dealt = false
	_sprite.frame = 3


func _fire_ink_wave(wide: bool = false) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var p: Node2D = _find_player()
	var dir: int = 1 if (p != null and p.global_position.x >= global_position.x) else -1
	AudioManager.play_sfx("swing_heavy", 0.06, -1.5)
	var count: int = 2 if (wide or phase >= 3) else 1
	for i in range(count):
		var bolt: EnemyProjectile = EnemyProjectile.new()
		var spawn_pos: Vector2 = global_position + Vector2(float(dir) * 26.0, -26.0 - float(i) * 16.0)
		bolt.setup_homing(spawn_pos, dir, int(round(float(attack_damage) * 0.72)), self, "ink_wave", 190.0 if phase >= 2 else 160.0)
		bolt.set("_homing", false)
		bolt.set("_elapsed", 0.0)
		bolt.set("_speed_vec", Vector2(float(dir) * (190.0 if phase >= 2 else 160.0), -float(i) * 14.0))
		parent_node.add_child(bolt)


func _physics_process(delta: float) -> void:
	_tick_hit_jitter(delta)
	_anim_clock += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 0.0)
	if _poise_immune_timer > 0.0:
		_poise_immune_timer = maxf(0.0, _poise_immune_timer - delta)

	if _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	if GameState.execution_active:
		velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	if _wave_cd > 0.0:
		_wave_cd = maxf(0.0, _wave_cd - delta)
	if _wave_cd <= 0.0 and _state != State.STAGGER:
		_wave_cd = (1.35 if phase >= 3 else (2.1 if phase >= 2 else 3.1)) / _spd_mult
		_fire_ink_wave(phase >= 3)

	var player: Node2D = _find_player()
	var dir_to_p: int = _facing
	var dist_x: float = 999.0
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dir_to_p = 1 if player.global_position.x >= global_position.x else -1

	var p2_speed: float = 1.16 if phase >= 2 else 1.0
	if phase >= 3:
		p2_speed = 1.34
	p2_speed *= _spd_mult

	match _state:
		State.IDLE_COIL:
			_sprite.frame = 0
			_set_facing(dir_to_p)
			var stalk_speed: float = (86.0 if phase >= 2 else 58.0) * (1.15 if phase >= 3 else 1.0)
			velocity.x = float(_facing) * stalk_speed if dist_x > 68.0 else move_toward(velocity.x, 0.0, 320.0 * delta)
			_state_timer -= delta * p2_speed
			if _state_timer <= 0.0 or dist_x <= 124.0:
				_state = State.ROAR_TELEGRAPH
				_state_timer = (0.34 if phase >= 2 else 0.54) / p2_speed
				if phase >= 3:
					_state_timer *= 0.8
				velocity.x = 0.0
				_sprite.frame = 1
				AudioManager.play_layered_sfx([
					{"pool": "red_glint_warn", "delay_ms": 0, "volume_db": 0.6},
					{"pool": "swing_charge", "delay_ms": 12, "volume_db": -1.0},
				])

		State.ROAR_TELEGRAPH:
			_sprite.frame = 1
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.LUNGE_SWEEP
				_state_timer = (0.42 if phase >= 2 else 0.38) / p2_speed
				_attack_dealt = false
				_sprite.frame = 2
				var lunge_spd: float = (242.0 if phase >= 2 else 180.0) * (1.12 if phase >= 3 else 1.0)
				velocity.x = float(_facing) * lunge_spd
				AudioManager.play_sfx("swing_heavy", 0.06, 0.5)
				GameState.trigger_screen_shake(4.6 if phase >= 2 else 2.8, Vector2(_facing, 0.1))

		State.LUNGE_SWEEP:
			_sprite.frame = 2
			velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.08:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						var dmg: int = attack_damage + (int(round(float(attack_damage) * (0.35 if phase >= 3 else 0.20))) if phase >= 2 else 0)
						body.call("take_hit", dmg, global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = (0.46 if phase >= 2 else 0.72) / p2_speed
				_sprite.frame = 3
				if phase >= 2 and _wave_cd <= 0.4:
					_wave_cd = 0.0

		State.RECOVER:
			_sprite.frame = 3
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.IDLE_COIL
				_state_timer = (0.40 if phase >= 2 else 0.80) / p2_speed

		State.STAGGER:
			_sprite.frame = 3
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				# 起身：回满韧性 + 1.2s 起身霸体（免疫削韧），顺势进入反击起手
				current_poise = max_poise
				_poise_immune_timer = 1.2
				if player != null:
					_set_facing(dir_to_p)
				_wave_cd = maxf(_wave_cd, 0.5)
				_state = State.ROAR_TELEGRAPH
				_state_timer = 0.32 / p2_speed
				_sprite.frame = 1
				AudioManager.play_layered_sfx([
					{"pool": "red_glint_warn", "delay_ms": 0, "volume_db": 0.8},
					{"pool": "swing_charge", "delay_ms": 12, "volume_db": -0.5},
				])

	velocity.y += GRAVITY * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left + 34.0, arena_right - 34.0)
	_update_pose(delta)
	queue_redraw()


func _update_pose(_delta: float) -> void:
	if _sprite == null:
		return
	var bob: float = sin(_anim_clock * 3.4) * 0.022
	var sx: float = 1.0 * (1.0 + bob * 0.5)
	var sy: float = 1.0 * (1.0 + bob)
	var off_y: float = 0.0
	var rot: float = 0.0
	match _state:
		State.ROAR_TELEGRAPH:
			sx *= 0.95 + 0.05 * sin(_anim_clock * 26.0)
			sy *= 1.07
		State.LUNGE_SWEEP:
			sx *= 1.16
			sy *= 0.88
			off_y = -2.0
		State.STAGGER:
			sy *= 0.84
			sx *= 1.05
			rot = deg_to_rad(5.0 * float(_facing))
	if phase >= 3:
		off_y += sin(_anim_clock * 13.0) * 1.2
	_sprite.scale = Vector2(sx, sy)
	_sprite.offset = Vector2(0.0, -72.0 + off_y)
	_sprite.rotation = rot
	_sprite.position = hit_jitter_offset




func start_hit_jitter(duration_ms: float = 0.0, max_px: float = 2.5) -> void:
	var ms: float = duration_ms
	if ms <= 0.0:
		ms = float(maxi(56, GameState.last_hitstop_duration_ms if GameState.last_hitstop_duration_ms > 0 else 60))
	hit_jitter.start(ms, max_px, (get_instance_id() & 0xFFFF) + 13)
	hit_jitter_timer = hit_jitter.timer
	hit_jitter_total = hit_jitter.total
	hit_jitter_offset = hit_jitter.offset
	hit_jitter_phase = 0


func _tick_hit_jitter(delta: float) -> void:
	if not hit_jitter.active:
		if hit_jitter_offset != Vector2.ZERO or hit_jitter_timer > 0.0:
			hit_jitter.reset()
			hit_jitter_offset = Vector2.ZERO
			hit_jitter_timer = 0.0
			hit_jitter_phase = 0
		return
	var ts: float = Engine.time_scale
	var rdt: float = delta / maxf(0.05, ts) if ts < 0.95 else delta
	hit_jitter.tick(rdt)
	hit_jitter_timer = hit_jitter.timer
	hit_jitter_offset = hit_jitter.offset
	hit_jitter_phase = int(hit_jitter.elapsed / HitJitterState.PHASE_STEP)


func is_hit_jitter_active() -> bool:
	return hit_jitter.active


func get_hit_jitter_offset() -> Vector2:
	return hit_jitter_offset

func take_hit(damage: int, knockback: Vector2, is_crit: bool, _hit_dir: int) -> bool:
	if _state == State.DEAD:
		return false
	current_hp = maxi(0, current_hp - damage)
	velocity.x += knockback.x * 0.28
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	_flash_timer = 0.072 if is_crit else 0.052
	start_hit_jitter(0.0, 2.5)
	hp_updated.emit(current_hp, max_hp, phase)

	if current_hp <= 0:
		_die()
		return true

	if phase == 1 and get_hp_ratio() <= 0.50:
		phase = 2
		_state = State.ROAR_TELEGRAPH
		_state_timer = 0.55 / _spd_mult
		_sprite.frame = 1
		_wave_cd = 0.8
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.0)
		GameState.trigger_screen_shake(7.5, Vector2(0.0, 1.0))
		GameState.trigger_micro_zoom(1.06)
		phase_changed.emit(2)
		hp_updated.emit(current_hp, max_hp, phase)
	elif phase == 2 and get_hp_ratio() <= phase3_threshold:
		phase = 3
		_state = State.ROAR_TELEGRAPH
		_state_timer = 0.42 / _spd_mult
		_sprite.frame = 1
		_wave_cd = 0.3
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.3)
		GameState.trigger_screen_shake(8.5, Vector2(0.0, -1.0))
		GameState.trigger_micro_zoom(1.07)
		phase_changed.emit(3)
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
	if phase >= 2:
		var pulse: float = 0.55 + 0.45 * sin(_anim_clock * (9.0 if phase >= 3 else 6.0))
		var aura_col: Color = Color(0.96, 0.30, 0.20, 0.40 * pulse) if phase >= 3 else Color(0.86, 0.24, 0.20, 0.34 * pulse)
		draw_arc(Vector2(0.0, -48.0), 48.0, 0.0, TAU, 36, aura_col, 2.2)
		if phase >= 3:
			draw_arc(Vector2(0.0, -48.0), 58.0 + 4.0 * pulse, 0.0, TAU, 40, Color(0.98, 0.44, 0.28, 0.26 * pulse), 1.4)
	if _state == State.ROAR_TELEGRAPH:
		var p2: float = 0.65 + 0.35 * sin(_anim_clock * 16.0)
		var gp: Vector2 = Vector2(float(_facing) * 24.0, -68.0)
		draw_circle(gp, 14.0 * p2, Color(0.92, 0.25, 0.20, 0.32))
		draw_line(gp + Vector2(-22, 0), gp + Vector2(22, 0), Color(0.98, 0.32, 0.22, 0.85), 2.6)
		draw_line(gp + Vector2(0, -22), gp + Vector2(0, 22), Color(0.98, 0.32, 0.22, 0.85), 2.6)
	if is_executable():
		var ep: float = 0.75 + 0.25 * sin(_anim_clock * 12.0)
		var sc: Vector2 = Vector2(0.0, -124.0)
		draw_circle(sc, 12.0 * ep, Color(0.88, 0.20, 0.16, 0.92))
		draw_arc(sc, 15.0 * ep, 0.0, TAU, 24, Color(0.98, 0.90, 0.76, 0.96), 1.6)
	var p_ratio: float = clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0)
	draw_rect(Rect2(-30, -116, 60, 4), Color(0.05, 0.06, 0.08, 0.90))
	draw_rect(Rect2(-29, -115, 58.0 * p_ratio, 2), Color(0.92, 0.74, 0.36, 0.96))
