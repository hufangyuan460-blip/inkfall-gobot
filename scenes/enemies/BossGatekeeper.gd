extends CharacterBody2D
class_name BossGatekeeper
## 序章终幕 Boss「焚门守卫」（V7 新切图 + 2 阶段 + 残火坠星）：
## - 使用 assets/sprites/bosses_npcs/pro_boss_gatekeeper.png 真实透明立绘，程序化呼吸/蓄力拉伸/受击白闪；
## - 一阶段：横斩 · 红光蓄力；二阶段（≤50%）：炽墨狂袭提速 + 琥珀残火坠火星；
## - 残血/破韧后跪地亮起巨型朱砂「一笔绝墨」处决印，必须由主角处决收尾 → 山门洞开 + 《墨劫》标题 + 切入营地。

signal phase_changed(new_phase: int)
signal boss_defeated(boss_id: String, drop_pos: Vector2)
signal hp_updated(current_hp: int, max_hp: int, phase: int)

const GRAVITY: float = 820.0

enum State { STALK, RED_WINDUP, CLEAVE, RECOVER, KNEEL_EXECUTABLE, DEAD }

var boss_id: String = "pro_boss_gatekeeper"
var display_name: String = "焚门守卫"
var max_hp: int = 4200
var current_hp: int = 4200
var max_poise: float = 260.0
var current_poise: float = 260.0
var attack_damage: int = 26
var phase: int = 1
var arena_left: float = 36.0
var arena_right: float = 924.0
var was_executed: bool = false

var _sprite: AnimatedSprite2D
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var _attack_area: Area2D
var _state: State = State.STALK
var _state_timer: float = 0.70
var _facing: int = -1
var _attack_dealt: bool = false
var _anim_clock: float = 0.0
var _spd_mult: float = 1.0
var _embers: CPUParticles2D = null

# V7.3 受击顿帧微振（Per-Target Hit-Jitter）
var hit_jitter: HitJitterState = HitJitterState.new()
var hit_jitter_offset: Vector2 = Vector2.ZERO
var hit_jitter_timer: float = 0.0
var hit_jitter_total: float = 0.0
var hit_jitter_phase: int = 0


func configure(cfg: Dictionary) -> void:
	boss_id = str(cfg.get("id", "pro_boss_gatekeeper"))
	display_name = str(cfg.get("name", "焚门守卫"))
	var hp_mult: float = GameState.get_difficulty_mult("enemy_hp_mult", 1.0)
	var atk_mult: float = GameState.get_difficulty_mult("enemy_attack_mult", 1.0)
	var poise_mult: float = GameState.get_difficulty_mult("poise_mult", 1.0)
	_spd_mult = clampf(GameState.get_difficulty_mult("attack_speed_mult", 1.0), 0.55, 1.5)
	max_hp = maxi(120, int(round(float(cfg.get("max_hp", 4200)) * hp_mult)))
	current_hp = max_hp
	max_poise = maxf(60.0, float(cfg.get("max_poise", 260.0)) * poise_mult)
	current_poise = max_poise
	attack_damage = maxi(6, int(round(float(cfg.get("attack_damage", 26)) * atk_mult)))
	arena_left = float(cfg.get("arena_left", 36.0))
	arena_right = float(cfg.get("arena_right", 924.0))
	global_position = Vector2(float(cfg.get("x", 610.0)), float(cfg.get("y", 230.0)))


func set_arena_bounds(left_x: float, right_x: float) -> void:
	arena_left = left_x
	arena_right = right_x


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")
	collision_layer = 4
	collision_mask = 1

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(36.0, 84.0)
	col.shape = rect
	col.position = Vector2(0.0, -42.0)
	add_child(col)

	_sprite = AnimatedSprite2D.new()
	add_child(_sprite)
	_flash_mat = CharacterSkinLoader.apply_skin(_sprite, "boss_gatekeeper")

	_attack_area = Area2D.new()
	_attack_area.collision_layer = 8
	_attack_area.collision_mask = 2
	var acol: CollisionShape2D = CollisionShape2D.new()
	var arect: RectangleShape2D = RectangleShape2D.new()
	arect.size = Vector2(66.0, 76.0)
	acol.shape = arect
	_attack_area.add_child(acol)
	_attack_area.position = Vector2(-36.0, -40.0)
	add_child(_attack_area)

	_embers = CPUParticles2D.new()
	_embers.name = "Phase2EmberSparks"
	_embers.position = Vector2(0.0, -60.0)
	_embers.emitting = false
	_embers.amount = 22
	_embers.lifetime = 1.05
	_embers.preprocess = 0.4
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(28.0, 56.0)
	_embers.direction = Vector2(0.0, -1.0)
	_embers.spread = 48.0
	_embers.gravity = Vector2(0.0, -34.0)
	_embers.initial_velocity_min = 12.0
	_embers.initial_velocity_max = 38.0
	_embers.scale_amount_min = 1.6
	_embers.scale_amount_max = 3.4
	_embers.color = Color(1.0, 0.62, 0.26, 0.88)
	add_child(_embers)

	_set_facing(-1)
	_play_anim("idle")
	hp_updated.emit(current_hp, max_hp, phase)


func _set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _sprite != null:
		_sprite.flip_h = (_facing < 0)
	if _attack_area != null:
		_attack_area.position = Vector2(float(_facing) * 36.0, -34.0)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	return (nodes[0] as Node2D) if not nodes.is_empty() else null


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func is_executable() -> bool:
	return _state == State.KNEEL_EXECUTABLE or (_state != State.DEAD and (current_poise <= 0.0 or get_hp_ratio() <= 0.18))


func take_poise_damage(amount: float) -> void:
	if _state == State.DEAD or amount <= 0.0:
		return
	current_poise = maxf(0.0, current_poise - amount)
	if current_poise <= 0.0 and _state != State.KNEEL_EXECUTABLE:
		_enter_kneel_executable()
	queue_redraw()


func _enter_kneel_executable() -> void:
	_state = State.KNEEL_EXECUTABLE
	_state_timer = 4.4
	start_hit_jitter(0.0, 2.5)
	_play_anim("hurt", true)
	# V7.3 破韧分层错峰 + BGM duck + 微推镜 + 双马达震动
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
	var p: Node2D = _find_player()
	if p != null and p.has_method("show_micro_hint"):
		p.call("show_micro_hint", InputConfigSystem.glyphize("破韧！按 {gc:execute} 施展一笔绝墨处决！"), 2.4)


func apply_poise_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.KNEEL_EXECUTABLE:
		return
	_state = State.RECOVER
	_state_timer = maxf(_state_timer, duration)
	_play_anim("hurt", true)


func receive_execution(_exec_dir: int) -> void:
	if _state == State.DEAD:
		return
	was_executed = true
	if get_hp_ratio() <= 0.38 or _state == State.KNEEL_EXECUTABLE:
		current_hp = 0
		_die()
	else:
		current_poise = max_poise
		_state = State.KNEEL_EXECUTABLE
		_state_timer = 3.0


func _physics_process(delta: float) -> void:
	_tick_hit_jitter(delta)
	_anim_clock += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 0.0)

	if _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 280.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	if GameState.execution_active:
		velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	var player: Node2D = _find_player()
	var dist_x: float = 999.0
	var dir_to_p: int = _facing
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dir_to_p = 1 if player.global_position.x >= global_position.x else -1

	match _state:
		State.STALK:
			_set_facing(dir_to_p)
			var spd: float = 104.0 if phase >= 2 else 76.0
			velocity.x = float(_facing) * spd if dist_x > 58.0 else 0.0
			_play_anim("run" if absf(velocity.x) > 8.0 else "idle")
			_state_timer -= delta * _spd_mult
			if dist_x <= 82.0 or _state_timer <= 0.0:
				_state = State.RED_WINDUP
				_state_timer = (0.44 if phase >= 2 else 0.56) / _spd_mult
				velocity.x = 0.0
				_play_anim("idle")
				AudioManager.play_layered_sfx([
					{"pool": "red_glint_warn", "delay_ms": 0, "volume_db": 0.6},
					{"pool": "swing_charge", "delay_ms": 12, "volume_db": -1.0},
				])

		State.RED_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.CLEAVE
				_state_timer = 0.38 / _spd_mult
				_attack_dealt = false
				velocity.x = float(_facing) * (205.0 if phase >= 2 else 155.0)
				AudioManager.play_sfx("swing_heavy", 0.06, 0.8)
				_play_anim("attack1", true)

		State.CLEAVE:
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.08:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						var dmg: int = attack_damage + (int(round(float(attack_damage) * 0.22)) if phase >= 2 else 0)
						body.call("take_hit", dmg, global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = (0.48 if phase >= 2 else 0.68) / _spd_mult
				_play_anim("idle")

		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 380.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.STALK
				_state_timer = 0.55

		State.KNEEL_EXECUTABLE:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0 and get_hp_ratio() > 0.18:
				current_poise = max_poise * 0.60
				_state = State.STALK
				_state_timer = 0.55

	velocity.y += GRAVITY * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left + 22.0, arena_right - 22.0)
	_update_pose(delta)
	queue_redraw()


func _update_pose(delta: float) -> void:
	if _sprite == null:
		return
	var bob: float = sin(_anim_clock * 3.0) * 0.02
	var sx: float = 1.0 + bob * 0.5
	var sy: float = 1.0 + bob
	var off_x: float = 0.0
	var rot: float = 0.0
	match _state:
		State.RED_WINDUP:
			sx = 0.95 + 0.03 * sin(_anim_clock * 28.0)
			sy = 1.06
			off_x = sin(_anim_clock * 40.0) * 1.0
		State.CLEAVE:
			sx = 1.14
			sy = 0.90
			off_x = float(_facing) * 3.0
		State.RECOVER:
			sy = 0.96
		State.KNEEL_EXECUTABLE:
			sy = 0.80
			sx = 1.08
			rot = deg_to_rad(7.0 * float(_facing))
	if _embers != null:
		_embers.emitting = phase >= 2 and _state != State.DEAD
		_embers.position.x = off_x
	_sprite.scale.x = absf(_sprite.scale.x) * 0.0 + _base_scale().x * sx
	_sprite.scale.y = _base_scale().y * sy
	_sprite.position = Vector2(off_x, 0.0) + hit_jitter_offset
	_sprite.rotation = rot


var _skin_base_scale_cache: Vector2 = Vector2.ZERO


func _base_scale() -> Vector2:
	if _skin_base_scale_cache == Vector2.ZERO:
		var sk: Dictionary = DataLoader.get_skin("boss_gatekeeper")
		var sc: float = float(sk.get("sprite_scale", 1.0))
		_skin_base_scale_cache = Vector2(sc, sc)
	return _skin_base_scale_cache




func start_hit_jitter(duration_ms: float = 0.0, max_px: float = 2.5) -> void:
	var ms: float = duration_ms
	if ms <= 0.0:
		ms = float(maxi(56, GameState.last_hitstop_duration_ms if GameState.last_hitstop_duration_ms > 0 else 60))
	hit_jitter.start(ms, max_px, (get_instance_id() & 0xFFFF) + 11)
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
	var next_hp: int = current_hp - damage
	if next_hp <= 0 and _state != State.KNEEL_EXECUTABLE and not (OS.is_debug_build() and GameState.debug_one_hit_kill):
		current_hp = maxi(1, int(round(float(max_hp) * 0.10)))
		current_poise = 0.0
		start_hit_jitter(0.0, 2.5)
		_enter_kneel_executable()
		hp_updated.emit(current_hp, max_hp, phase)
		return true

	current_hp = maxi(0, next_hp)
	velocity.x += knockback.x * 0.35
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", 1.0)
	_flash_timer = 0.070 if is_crit else 0.050
	start_hit_jitter(0.0, 2.5)
	hp_updated.emit(current_hp, max_hp, phase)

	if current_hp <= 0:
		_die()
		return true

	if phase == 1 and get_hp_ratio() <= 0.50:
		phase = 2
		if _embers != null:
			_embers.emitting = true
		_state = State.RED_WINDUP
		_state_timer = 0.52 / _spd_mult
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.0)
		GameState.trigger_screen_shake(7.0, Vector2(0.0, 1.0))
		GameState.trigger_micro_zoom(1.06)
		phase_changed.emit(2)
		hp_updated.emit(current_hp, max_hp, phase)
	return true


func _die() -> void:
	_state = State.DEAD
	collision_layer = 0
	_attack_area.monitoring = false
	if _embers != null:
		_embers.emitting = false
	_play_anim("death", true)
	AudioManager.play_sfx("execute_ink", 0.04, 1.2)
	GameState.mark_permanent_enemy_defeated(boss_id)
	GameState.add_xp(180 * (2 if was_executed else 1))
	hp_updated.emit(0, max_hp, phase)
	boss_defeated.emit(boss_id, global_position + Vector2(0.0, -24.0))

	var tw: Tween = create_tween()
	tw.tween_interval(0.90)
	tw.tween_property(_sprite, "modulate:a", 0.0, 0.55)
	tw.tween_callback(queue_free)


func _draw() -> void:
	if _state == State.DEAD:
		return
	if _state == State.RED_WINDUP:
		var gp: Vector2 = Vector2(float(_facing) * 16.0, -72.0)
		var sp: float = 17.0 + 5.5 * sin(_anim_clock * 22.0)
		draw_circle(gp, sp * 1.25, Color(0.92, 0.16, 0.12, 0.14))
		draw_arc(gp, sp * 1.08, 0.0, TAU, 24, Color(0.98, 0.26, 0.18, 0.58), 1.6)
		draw_circle(gp, sp * 0.74, Color(0.92, 0.18, 0.14, 0.44))
		draw_line(gp + Vector2(-sp * 1.35, 0), gp + Vector2(sp * 1.35, 0), Color(0.98, 0.24, 0.18, 0.98), 3.2)
		draw_line(gp + Vector2(0, -sp * 1.35), gp + Vector2(0, sp * 1.35), Color(0.98, 0.24, 0.18, 0.98), 3.2)
		draw_line(gp + Vector2(-sp * 0.66, -sp * 0.66), gp + Vector2(sp * 0.66, sp * 0.66), Color(0.98, 0.34, 0.24, 0.72), 1.5)
		draw_line(gp + Vector2(-sp * 0.56, sp * 0.56), gp + Vector2(sp * 0.56, -sp * 0.56), Color(0.98, 0.34, 0.24, 0.72), 1.5)
		draw_circle(gp, 3.6, Color(1.0, 0.96, 0.88, 1.0))

	# 二阶段琥珀残火上升
	if phase >= 2:
		var pulse: float = 0.65 + 0.35 * sin(_anim_clock * 7.0)
		draw_arc(Vector2(0.0, -54.0), 44.0, 0.0, TAU, 30, Color(1.0, 0.62, 0.28, 0.26 * pulse), 1.8)

	if is_executable():
		var ep: float = 0.75 + 0.25 * sin(_anim_clock * 11.0)
		var sc: Vector2 = Vector2(0.0, -114.0)
		draw_circle(sc, 11.0 * ep, Color(0.88, 0.20, 0.16, 0.92))
		draw_arc(sc, 14.0 * ep, 0.0, TAU, 24, Color(0.98, 0.90, 0.76, 0.96), 1.6)
		draw_line(sc + Vector2(-5, 0), sc + Vector2(5, 0), Color(1.0, 0.95, 0.88, 0.96), 1.8)
		draw_line(sc + Vector2(0, -5), sc + Vector2(0, 5), Color(1.0, 0.95, 0.88, 0.96), 1.8)

	var p_ratio: float = clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0)
	draw_rect(Rect2(-26, -112, 52, 4), Color(0.05, 0.06, 0.08, 0.90))
	draw_rect(Rect2(-25, -111, 50.0 * p_ratio, 2), Color(0.92, 0.74, 0.36, 0.96))


func _play_anim(anim_name: String, restart: bool = false) -> void:
	if _sprite == null or _sprite.sprite_frames == null or not _sprite.sprite_frames.has_animation(anim_name):
		return
	if restart or _sprite.animation != anim_name:
		_sprite.play(anim_name)
