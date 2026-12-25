extends CharacterBody2D
class_name BossGatekeeper
## 序章终幕 Boss「焚门守卫」（V8 精准修订）：
## - 外置音频槽位 data/boss_audio.json（零硬编码音效路径）；
## - 硬直保护状态机：硬直上限 ≤2.2s + 受击次数/伤害阈值霸体震退 + 脱离回满韧性 1.5s 免疫窗；
## - 机制：二阶段转场吼叫震退、红光可弹反扑击、横扫 + 炽墨弹幕；
## - 残血/破韧跪地亮朱砂「一笔绝墨」处决印；处决按 difficulty.execute_boss_pct 扣最大生命百分比。

signal phase_changed(new_phase: int)
signal boss_defeated(boss_id: String, drop_pos: Vector2)
signal hp_updated(current_hp: int, max_hp: int, phase: int)

const GRAVITY: float = 820.0
const STAGGER_MAX_DURATION: float = 2.2
const STAGGER_HIT_BREAK_THRESHOLD: int = 3
const STAGGER_DAMAGE_BREAK_RATIO: float = 0.12
const STAGGER_IMMUNE_DURATION: float = 1.5

enum State { STALK, RED_WINDUP, CLEAVE, RECOVER, KNEEL_EXECUTABLE, DEAD, PHASE_ROAR, SWEEP_WAVE, PARRY_STAGGER }
const STATE_KNEEL_EXECUTABLE: int = 4
const STATE_PARRY_STAGGER: int = 8
const PARRY_CHAIN_BONUS_PCT: float = 0.06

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
var debug_test_reset: bool = false
var awake: bool = true

var _sprite: AnimatedSprite2D
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var flash_amount: float = 0.0
var _attack_area: Area2D
var _state: State = State.STALK
var _state_timer: float = 0.70
var _facing: int = -1
var _attack_dealt: bool = false
var _anim_clock: float = 0.0
var _spd_mult: float = 1.0
var _embers: CPUParticles2D = null
var _attack_counter: int = 0

# V8 硬直保护 / 机制计数（可测）
var stagger_max_duration: float = STAGGER_MAX_DURATION
var stagger_hit_break_threshold: int = STAGGER_HIT_BREAK_THRESHOLD
var stagger_immune_duration: float = STAGGER_IMMUNE_DURATION
var _poise_immune_timer: float = 0.0
var _stagger_hits: int = 0
var _stagger_damage_taken: float = 0.0
var _stagger_forced_breaks: int = 0
var _stagger_forced_reason: String = ""
# V8.2 独立弹反硬直 + 韧性回复冷却 / 血量阶梯 / 连锁
var posture_regen_delay: float = 0.0
var posture_regen_delay_max: float = 4.5
var parry_stagger_sec: float = 1.1
var parry_stagger_max_duration: float = 1.4
var _parry_chain: int = 0
var parry_chain_best: int = 0
var on_perfect_parry_count: int = 0
var _last_parry_result: Dictionary = {}
var last_poise_regen_amount: float = 0.0
var parry_stagger_exit_count: int = 0
var kneel_exit_count: int = 0
var last_execute_damage: int = 0
var phase_roar_count: int = 0
var _phase_invuln_timer: float = 0.0
var phase2_transition_count: int = 0
var skipped_phase_prevented_count: int = 0
var sweep_wave_count: int = 0
var red_parry_lunge_count: int = 0
var roar_knockback_count: int = 0
var _last_boss_audio_slot: String = ""

# V7.3 受击顿帧微振（Per-Target Hit-Jitter）
var hit_jitter: HitJitterState = HitJitterState.new()
var hit_jitter_offset: Vector2 = Vector2.ZERO
var hit_jitter_timer: float = 0.0
var hit_jitter_total: float = 0.0
var hit_jitter_phase: int = 0


func configure(cfg: Dictionary) -> void:
	boss_id = str(cfg.get("id", "pro_boss_gatekeeper"))
	display_name = str(cfg.get("name", "焚门守卫"))
	var hp_mult: float = GameState.get_difficulty_mult("enemy_hp_mult", 1.0) * GameState.get_corruption_enemy_hp_mult()
	var atk_mult: float = GameState.get_difficulty_mult("enemy_attack_mult", 1.0) * GameState.get_corruption_enemy_atk_mult()
	var poise_mult: float = GameState.get_difficulty_mult("poise_mult", 1.0)
	_spd_mult = clampf(GameState.get_difficulty_mult("attack_speed_mult", 1.0), 0.55, 1.5)
	max_hp = maxi(120, int(round(float(cfg.get("max_hp", 4200)) * hp_mult)))
	current_hp = max_hp
	max_poise = maxf(60.0, float(cfg.get("max_poise", 260.0)) * poise_mult)
	current_poise = max_poise
	attack_damage = maxi(6, int(round(float(cfg.get("attack_damage", 26)) * atk_mult)))
	arena_left = float(cfg.get("arena_left", 36.0))
	arena_right = float(cfg.get("arena_right", 924.0))
	phase = 1
	was_executed = false
	debug_test_reset = false
	_poise_immune_timer = 0.0
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_breaks = 0
	_stagger_forced_reason = ""
	posture_regen_delay_max = GameState.get_posture_regen_delay()
	posture_regen_delay = posture_regen_delay_max
	parry_stagger_sec = GameState.get_parry_stagger_sec()
	parry_stagger_max_duration = parry_stagger_sec
	_parry_chain = 0
	parry_chain_best = 0
	on_perfect_parry_count = 0
	_last_parry_result = {}
	last_poise_regen_amount = 0.0
	parry_stagger_exit_count = 0
	kneel_exit_count = 0
	last_execute_damage = 0
	phase_roar_count = 0
	_phase_invuln_timer = 0.0
	phase2_transition_count = 0
	skipped_phase_prevented_count = 0
	sweep_wave_count = 0
	red_parry_lunge_count = 0
	roar_knockback_count = 0
	_attack_counter = 0
	awake = true
	global_position = Vector2(float(cfg.get("x", 610.0)), float(cfg.get("y", 230.0)))


func set_arena_bounds(left_x: float, right_x: float) -> void:
	arena_left = left_x
	arena_right = right_x


func set_awake(v: bool) -> void:
	awake = v
	if not v:
		velocity = Vector2.ZERO
		GameState.set_boss_fight_active(false)


func set_debug_test_reset(v: bool = true) -> void:
	debug_test_reset = v


func wake_up() -> void:
	if awake:
		return
	awake = true
	GameState.set_boss_fight_active(true)


func _play_slot(slot: String) -> void:
	_last_boss_audio_slot = slot
	AudioManager.play_boss_slot(boss_id, slot)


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


func is_dead_state() -> bool:
	return _state == State.DEAD


func is_in_active_combat() -> bool:
	return _state != State.DEAD and awake


func _set_flash_amount(v: float) -> void:
	flash_amount = clampf(v, 0.0, 1.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", flash_amount)


func _reset_flash_state() -> void:
	_flash_timer = 0.0
	_set_flash_amount(0.0)
	if _sprite != null:
		_sprite.modulate = Color.WHITE
		_sprite.self_modulate = Color.WHITE


func get_flash_amount() -> float:
	return flash_amount


func get_flash_shader_amount() -> float:
	if _flash_mat != null:
		return float(_flash_mat.get_shader_parameter("flash_amount"))
	return 0.0


func _reset_posture_regen_delay() -> void:
	posture_regen_delay = maxf(posture_regen_delay_max, GameState.get_posture_regen_delay())


func is_parry_stagger() -> bool:
	return _state == State.PARRY_STAGGER


func is_poise_stagger() -> bool:
	return _state == State.KNEEL_EXECUTABLE


func get_poise_regen_rate() -> float:
	return GameState.get_poise_regen_rate_for(max_poise, get_hp_ratio())


func get_current_poise_regen_rate() -> float:
	if posture_regen_delay > 0.0 or _state == State.DEAD or _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or GameState.execution_active:
		return 0.0
	if current_poise >= max_poise or current_poise <= 0.0:
		return 0.0
	return get_poise_regen_rate()


func get_poise_state() -> Dictionary:
	return {
		"state": int(_state),
		"state_kind": "parry_stagger" if _state == State.PARRY_STAGGER else ("poise_stagger" if _state == State.KNEEL_EXECUTABLE else ("dead" if _state == State.DEAD else "normal")),
		"poise": current_poise,
		"max_poise": max_poise,
		"poise_ratio": clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0),
		"posture_regen_delay": posture_regen_delay,
		"posture_regen_delay_max": posture_regen_delay_max,
		"parry_stagger_sec": parry_stagger_sec,
		"parry_chain": _parry_chain,
		"immune_timer": _poise_immune_timer,
		"executable": is_executable(),
		"hp_ratio": get_hp_ratio(),
		"hp_regen_mult": GameState.get_poise_regen_mult_for_hp(get_hp_ratio()),
		"poise_regen_rate": get_current_poise_regen_rate(),
		"on_perfect_parry_count": on_perfect_parry_count,
		"parry_stagger_exit_count": parry_stagger_exit_count,
	}


func tick_posture_regen(delta: float) -> float:
	last_poise_regen_amount = 0.0
	if _state == State.DEAD:
		return 0.0
	if _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or GameState.execution_active:
		_reset_posture_regen_delay()
		return 0.0
	if posture_regen_delay > 0.0:
		posture_regen_delay = maxf(0.0, posture_regen_delay - delta)
		return 0.0
	if current_poise >= max_poise or current_poise <= 0.0:
		return 0.0
	var rate: float = get_poise_regen_rate()
	if rate <= 0.0:
		return 0.0
	var before: float = current_poise
	current_poise = minf(max_poise, current_poise + rate * delta)
	last_poise_regen_amount = current_poise - before
	return last_poise_regen_amount


func on_perfect_parry(_legacy_poise: float = 0.0) -> Dictionary:
	if _state == State.DEAD or _state == State.KNEEL_EXECUTABLE:
		_last_parry_result = {"ok": false, "reason": "dead_or_poise_broken", "state": int(_state)}
		return _last_parry_result
	wake_up()
	_reset_flash_state()
	_play_slot("stagger")
	GameState.trigger_micro_zoom(1.05)
	var pct: float = GameState.get_parry_boss_poise_pct()
	var chain_idx: int = _parry_chain
	var chain_bonus: float = PARRY_CHAIN_BONUS_PCT * float(chain_idx)
	var poise_dmg: float = (pct + chain_bonus) * max_poise
	var before: float = current_poise
	current_poise = maxf(0.0, current_poise - poise_dmg)
	var actual_dmg: float = before - current_poise
	on_perfect_parry_count += 1
	_parry_chain += 1
	parry_chain_best = maxi(parry_chain_best, _parry_chain)
	_reset_posture_regen_delay()
	_poise_immune_timer = 0.0
	var broke: bool = current_poise <= 0.0
	if broke:
		_enter_kneel_executable()
	else:
		_enter_parry_stagger()
	_last_parry_result = {
		"ok": true,
		"broke_poise": broke,
		"poise_before": before,
		"poise_after": current_poise,
		"poise_damage": actual_dmg,
		"configured_poise_damage": poise_dmg,
		"base_poise_damage": pct * max_poise,
		"parry_pct": pct,
		"chain_index": chain_idx,
		"chain_bonus_pct": chain_bonus,
		"state": int(_state),
		"state_kind": "poise_stagger" if broke else "parry_stagger",
		"executable": is_executable(),
		"stagger_sec": parry_stagger_sec,
	}
	return _last_parry_result


func get_last_parry_result() -> Dictionary:
	return _last_parry_result.duplicate(true)


func _enter_parry_stagger() -> void:
	_reset_flash_state()
	_state = State.PARRY_STAGGER
	_state_timer = parry_stagger_sec
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	velocity.x = 0.0
	_attack_dealt = false
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	_play_anim("hurt", true)


func apply_short_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	_state = State.PARRY_STAGGER
	_state_timer = clampf(duration, 0.2, stagger_max_duration)
	_reset_flash_state()
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	velocity.x = 0.0
	_attack_dealt = false
	_reset_posture_regen_delay()
	_play_anim("hurt", true)


func force_recover_after_execution() -> void:
	if _state == State.DEAD:
		return
	set_physics_process(true)
	_reset_flash_state()
	if _state == State.KNEEL_EXECUTABLE or _state == State.RECOVER or _state == State.PARRY_STAGGER:
		current_poise = max_poise
		_poise_immune_timer = stagger_immune_duration
		_stagger_hits = 0
		_stagger_damage_taken = 0.0
		_stagger_forced_reason = ""
		_parry_chain = 0
		_reset_posture_regen_delay()
		_state = State.PHASE_ROAR
		_state_timer = 0.36 / _spd_mult
		_play_anim("idle")
	if _state_timer <= 0.0 or is_nan(_state_timer):
		_state_timer = 0.4


func is_executable() -> bool:
	if _poise_immune_timer > 0.0:
		return false
	return _state == State.KNEEL_EXECUTABLE or (_state != State.DEAD and (current_poise <= 0.0 or get_hp_ratio() <= 0.18))


func is_stagger_protected() -> bool:
	return _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0


func get_stagger_state() -> Dictionary:
	return {
		"state": int(_state),
		"timer": _state_timer,
		"max_duration": stagger_max_duration,
		"stagger_hits": _stagger_hits,
		"hit_threshold": stagger_hit_break_threshold,
		"damage_taken": _stagger_damage_taken,
		"forced_breaks": _stagger_forced_breaks,
		"forced_reason": _stagger_forced_reason,
		"immune_timer": _poise_immune_timer,
		"immune_duration": stagger_immune_duration,
		"poise": current_poise,
		"max_poise": max_poise,
		"is_parry_stagger": _state == State.PARRY_STAGGER,
		"is_poise_stagger": _state == State.KNEEL_EXECUTABLE,
		"parry_stagger_sec": parry_stagger_sec,
		"posture_regen_delay": posture_regen_delay,
		"posture_regen_delay_max": posture_regen_delay_max,
		"parry_chain": _parry_chain,
	}


func get_boss_mechanic_state() -> Dictionary:
	return {
		"boss_id": boss_id,
		"state": int(_state),
		"state_timer": _state_timer,
		"phase": phase,
		"phase_roar_count": phase_roar_count,
		"sweep_wave_count": sweep_wave_count,
		"red_parry_lunge_count": red_parry_lunge_count,
		"roar_knockback_count": roar_knockback_count,
		"awake": awake,
		"arena_left": arena_left,
		"arena_right": arena_right,
		"last_audio_slot": _last_boss_audio_slot,
	}


func take_poise_damage(amount: float) -> void:
	if _state == State.DEAD or amount <= 0.0:
		return
	_reset_posture_regen_delay()
	if _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	wake_up()
	current_poise = maxf(0.0, current_poise - amount)
	if current_poise <= 0.0:
		_enter_kneel_executable()
	queue_redraw()


func _enter_kneel_executable() -> void:
	_reset_flash_state()
	_state = State.KNEEL_EXECUTABLE
	_state_timer = 2.0  # ≤2.2s 硬直上限
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_parry_chain = 0
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	start_hit_jitter(0.0, 2.5)
	_play_anim("hurt", true)
	_play_slot("stagger")
	AudioManager.duck_bgm()
	GameState.trigger_micro_zoom(1.06)
	var ic: Node = get_node_or_null("/root/InputConfigSystem")
	if ic != null:
		ic.call("vibrate", 0.55, 0.95, 0.2, "poise_break", 60)
	var p: Node2D = _find_player()
	if p != null and p.has_method("show_micro_hint"):
		p.call("show_micro_hint", InputConfigSystem.glyphize("破韧！按 {gc:execute} 施展一笔绝墨处决！"), 2.4)
	GameState.request_prologue_guide("execute", "破韧！按 {gc:execute} 施展一笔绝墨处决！", 2.8)


func apply_poise_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.KNEEL_EXECUTABLE or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	_reset_flash_state()
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	_state = State.RECOVER
	_state_timer = clampf(maxf(_state_timer, duration), 0.2, stagger_max_duration)
	_play_anim("hurt", true)


func _force_stagger_break(reason: String) -> void:
	if _state != State.KNEEL_EXECUTABLE:
		return
	_reset_flash_state()
	_stagger_forced_breaks += 1
	_stagger_forced_reason = reason
	current_poise = max_poise
	_poise_immune_timer = stagger_immune_duration
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_parry_chain = 0
	_reset_posture_regen_delay()
	_state = State.PHASE_ROAR
	_state_timer = 0.44 / _spd_mult
	_attack_dealt = false
	velocity = Vector2.ZERO
	_play_slot("roar")
	GameState.trigger_screen_shake(6.2, Vector2(float(_facing), -0.2))
	roar_knockback_count += 1
	var p: Node2D = _find_player()
	if p != null and p.has_method("apply_knockback"):
		p.call("apply_knockback", global_position.x, 150.0)


func is_phase_invulnerable() -> bool:
	return _state == State.PHASE_ROAR and _phase_invuln_timer > 0.0


func get_phase2_threshold_hp() -> int:
	return int(floor(float(max_hp) * 0.5))


func _activate_phase2() -> void:
	if phase >= 2:
		return
	phase = 2
	phase2_transition_count += 1
	if _embers != null:
		_embers.emitting = true
	trigger_phase_roar()
	phase_changed.emit(2)
	hp_updated.emit(current_hp, max_hp, phase)


func receive_execution(_exec_dir: int) -> void:
	if _state == State.DEAD:
		return
	if is_phase_invulnerable():
		return
	wake_up()
	was_executed = true
	var dmg: int = GameState.compute_execute_damage(max_hp, true, current_hp)
	last_execute_damage = dmg
	var next_hp: int = current_hp - dmg
	var threshold_hp: int = get_phase2_threshold_hp()
	# 处决伤害跨过二阶段阈值时钳制在阈值线，绝不从一阶段直接击杀跳过二阶段演出
	if phase == 1 and current_hp > threshold_hp and next_hp <= threshold_hp:
		if not (OS.is_debug_build() and GameState.debug_one_hit_kill):
			next_hp = threshold_hp
			skipped_phase_prevented_count += 1
	current_hp = maxi(0, next_hp)
	_flash_timer = 0.08
	_set_flash_amount(1.0)
	start_hit_jitter(0.0, 3.0)
	velocity = Vector2(_facing * 120.0, -35.0)
	_play_slot("stagger")
	hp_updated.emit(current_hp, max_hp, phase)
	if current_hp <= 0:
		_die()
		return
	# 未秒杀：强制退出跪地/破韧态、复位白闪、回满韧性 + 1.5s 霸体窗 + 切回可行动 AI
	_reset_flash_state()
	current_poise = max_poise
	_poise_immune_timer = stagger_immune_duration
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_parry_chain = 0
	_reset_posture_regen_delay()
	_attack_dealt = false
	set_physics_process(true)
	if phase == 1 and get_hp_ratio() <= 0.5:
		_activate_phase2()
	else:
		_state = State.PHASE_ROAR
		_state_timer = 0.42 / _spd_mult
		_play_anim("idle")


func _fire_ember_wave(count: int = 3) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var p: Node2D = _find_player()
	var dir: int = 1 if (p != null and p.global_position.x >= global_position.x) else -1
	_play_slot("ink_wave")
	for i in range(count):
		var bolt: EnemyProjectile = EnemyProjectile.new()
		var spread_y: float = (float(i) - float(count - 1) * 0.5) * 14.0
		var spawn_pos: Vector2 = global_position + Vector2(float(dir) * 22.0, -34.0 + spread_y)
		bolt.setup_homing(spawn_pos, dir, int(round(float(attack_damage) * 0.70)), self, "ink_wave", 175.0)
		bolt.set("_homing", false)
		bolt.set("_elapsed", 0.0)
		bolt.set("_speed_vec", Vector2(float(dir) * 175.0, (float(i) - float(count - 1) * 0.5) * 24.0))
		parent_node.add_child(bolt)


## 可测机制：横扫 + 炽墨弹幕
func start_sweep_wave() -> void:
	if _state == State.DEAD:
		return
	_reset_flash_state()
	wake_up()
	sweep_wave_count += 1
	_state = State.SWEEP_WAVE
	_state_timer = 0.52 / _spd_mult
	_attack_dealt = false
	velocity.x = 0.0
	_play_slot("sweep")
	_fire_ember_wave(3)
	GameState.trigger_screen_shake(4.4, Vector2(float(_facing), 0.1))
	_play_anim("attack1", true)


## 阶段转场吼叫震退
func trigger_phase_roar() -> void:
	_reset_flash_state()
	phase_roar_count += 1
	_phase_invuln_timer = 0.35
	_state = State.PHASE_ROAR
	_state_timer = 0.58 / _spd_mult
	current_poise = max_poise
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_parry_chain = 0
	_reset_posture_regen_delay()
	velocity = Vector2.ZERO
	_play_slot("roar")
	GameState.trigger_screen_shake(7.0, Vector2(0.0, -1.0))
	GameState.trigger_micro_zoom(1.06)
	roar_knockback_count += 1
	var p: Node2D = _find_player()
	if p != null and p.has_method("apply_knockback"):
		p.call("apply_knockback", global_position.x, 160.0)


func start_red_parry_lunge() -> void:
	if _state == State.DEAD:
		return
	_reset_flash_state()
	wake_up()
	_state = State.RED_WINDUP
	_state_timer = 0.42 / _spd_mult
	_attack_dealt = false
	velocity.x = 0.0
	_play_slot("telegraph")


func _physics_process(delta: float) -> void:
	_tick_hit_jitter(delta)
	_anim_clock += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_flash_amount(0.0)
	if _phase_invuln_timer > 0.0:
		_phase_invuln_timer = maxf(0.0, _phase_invuln_timer - delta)
	if _poise_immune_timer > 0.0:
		_poise_immune_timer = maxf(0.0, _poise_immune_timer - delta)
	if awake:
		tick_posture_regen(delta)

	if _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 280.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	if not awake:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_play_anim("idle")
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
				_attack_counter += 1
				if phase >= 2 and _attack_counter % 3 == 0:
					start_sweep_wave()
				else:
					_state = State.RED_WINDUP
					_state_timer = (0.44 if phase >= 2 else 0.56) / _spd_mult
					velocity.x = 0.0
					_play_anim("idle")
					_play_slot("telegraph")

		State.RED_WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.CLEAVE
				_state_timer = 0.38 / _spd_mult
				_attack_dealt = false
				red_parry_lunge_count += 1
				velocity.x = float(_facing) * (205.0 if phase >= 2 else 155.0)
				_play_slot("sweep")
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

		State.SWEEP_WAVE:
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.10:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						body.call("take_hit", int(round(float(attack_damage) * 0.9)), global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = 0.46 / _spd_mult
				_play_anim("idle")

		State.PHASE_ROAR:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.STALK
				_state_timer = 0.45
				_play_anim("idle")

		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 380.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.STALK
				_state_timer = 0.55

		State.KNEEL_EXECUTABLE:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer = minf(_state_timer - delta, stagger_max_duration)
			if _state_timer <= 0.0:
				# 破韧硬直上限到期：回满韧性 + 1.5s 霸体免疫 + 起身反击
				current_poise = max_poise
				_poise_immune_timer = stagger_immune_duration
				_stagger_hits = 0
				_stagger_damage_taken = 0.0
				_parry_chain = 0
				kneel_exit_count += 1
				_reset_posture_regen_delay()
				_state = State.PHASE_ROAR
				_state_timer = 0.38 / _spd_mult
				_play_slot("roar")
				_play_anim("idle")

		State.PARRY_STAGGER:
			# 单次完美弹反硬直：结束绝不回满黄条，只清锁 + 1.5s 霸气护窗
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer = minf(_state_timer - delta, maxf(parry_stagger_max_duration, stagger_max_duration))
			if _state_timer <= 0.0:
				_stagger_hits = 0
				_stagger_damage_taken = 0.0
				_stagger_forced_reason = ""
				_poise_immune_timer = stagger_immune_duration
				parry_stagger_exit_count += 1
				_reset_posture_regen_delay()
				_state = State.STALK
				_state_timer = 0.35
				_play_anim("idle")

	velocity.y += GRAVITY * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left + 22.0, arena_right - 22.0)
	_update_pose(delta)
	queue_redraw()


func _update_pose(_delta: float) -> void:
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
		State.CLEAVE, State.SWEEP_WAVE:
			sx = 1.14
			sy = 0.90
			off_x = float(_facing) * 3.0
		State.PHASE_ROAR:
			sx = 1.08 + 0.04 * sin(_anim_clock * 24.0)
			sy = 1.10
		State.RECOVER:
			sy = 0.96
		State.KNEEL_EXECUTABLE, State.PARRY_STAGGER:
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
	# 转阶段短暂无敌：吼叫演出期间不接受伤害，避免跳过二阶段
	if is_phase_invulnerable():
		return false
	wake_up()
	_reset_posture_regen_delay()
	var threshold_hp: int = get_phase2_threshold_hp()
	if phase == 1 and current_hp <= threshold_hp:
		_activate_phase2()
		if is_phase_invulnerable():
			return false
	var next_hp: int = current_hp - damage
	# 单次高伤害跨过二阶段阈值：钳制在 50% 阈值线，强制进入二阶段转场而不是跳过/直杀
	if phase == 1 and current_hp > threshold_hp and next_hp <= threshold_hp:
		if not (OS.is_debug_build() and GameState.debug_one_hit_kill):
			next_hp = threshold_hp
			skipped_phase_prevented_count += 1
	if next_hp <= 0 and _state != State.KNEEL_EXECUTABLE and not (OS.is_debug_build() and GameState.debug_one_hit_kill):
		current_hp = maxi(1, int(round(float(max_hp) * 0.10)))
		current_poise = 0.0
		start_hit_jitter(0.0, 2.5)
		_enter_kneel_executable()
		hp_updated.emit(current_hp, max_hp, phase)
		return true

	current_hp = maxi(0, next_hp)
	velocity.x += knockback.x * 0.35
	_set_flash_amount(1.0)
	_flash_timer = 0.070 if is_crit else 0.050
	start_hit_jitter(0.0, 2.5)
	hp_updated.emit(current_hp, max_hp, phase)

	if current_hp <= 0:
		_die()
		return true

	if _state == State.KNEEL_EXECUTABLE:
		_stagger_hits += 1
		_stagger_damage_taken += float(damage)
		var dmg_threshold: float = float(max_hp) * STAGGER_DAMAGE_BREAK_RATIO
		if _stagger_hits >= stagger_hit_break_threshold:
			_force_stagger_break("hit_count")
		elif _stagger_damage_taken >= dmg_threshold:
			_force_stagger_break("damage_threshold")
		return true
	if _state == State.PARRY_STAGGER:
		return true

	if phase == 1 and get_hp_ratio() <= 0.50:
		_activate_phase2()
	return true


func _die() -> void:
	_reset_flash_state()
	_state = State.DEAD
	awake = false
	collision_layer = 0
	_attack_area.monitoring = false
	if _embers != null:
		_embers.emitting = false
	_play_anim("death", true)
	_play_slot("death")
	GameState.set_boss_fight_active(false)
	GameState.set_skill_wheel_active(false)
	if not debug_test_reset:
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
	if _state == State.RED_WINDUP or _state == State.PHASE_ROAR:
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
