extends CharacterBody2D
class_name BossMojia
## 第一章关底 Boss「守桥人 · 墨蛟」（V8 精准修订）：
## - 外置音频槽位 data/boss_audio.json（零硬编码音效路径；缺真实龙吟槽位留空 TODO 静默降级）；
## - 硬直三重保护：上限 ≤2.2s / 硬直累计受击 3 次或承受阈值伤害强制霸体震退反击 / 脱离回满韧性 + 1.5s 免疫窗；
## - 丰富机制：转场吼叫震退、红光可弹反扑击、横扫+墨浪弹幕、潜入墨雾看地面涟漪突袭、二阶段断桥栏栅收紧；
## - 「一笔绝墨」处决伤害按难度 execute_boss_pct 扣最大生命百分比（normal/hard/nightmare 不秒杀）。

signal phase_changed(new_phase: int)
signal boss_defeated(boss_id: String, drop_pos: Vector2)
signal hp_updated(current_hp: int, max_hp: int, phase: int)

const SHEET_PATH: String = "res://assets/sprites/boss/boss-mojia-pixel.png"
const FLASH_SHADER_PATH: String = "res://shaders/hit_flash.gdshader"
## T-043 2× 像素 sheet：4 帧横向 384×320/格（可见角色高 200px，脚底基线 y=304）
## 运行期统一 scale=0.5 → 逻辑显示高度 100px（与 1× 版本等大）；offset 为纹理像素预缩放坐标
const SPRITE_SCALE: float = 0.5
const CELL_H: float = 320.0
const FOOT_BASELINE_Y: float = 304.0
const FOOT_OFFSET_Y: float = -(FOOT_BASELINE_Y - CELL_H * 0.5)  # -144.0
const GRAVITY: float = 820.0
const STAGGER_MAX_DURATION: float = 2.2
const STAGGER_HIT_BREAK_THRESHOLD: int = 3
const STAGGER_DAMAGE_BREAK_RATIO: float = 0.12
const STAGGER_IMMUNE_DURATION: float = 1.5

enum State { IDLE_COIL, ROAR_TELEGRAPH, LUNGE_SWEEP, RECOVER, STAGGER, DEAD, PHASE_ROAR, SWEEP_WAVE, MIST_SUBMERGE, MIST_AMBUSH, PARRY_STAGGER }
const STATE_POISE_STAGGER: int = 4
const STATE_PARRY_STAGGER: int = 10
const PARRY_CHAIN_BONUS_PCT: float = 0.06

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
var debug_test_reset: bool = false
var phase3_threshold: float = 0.18
var awake: bool = true

var _sprite: Sprite2D
var _body_col: CollisionShape2D
var _attack_area: Area2D
var _flash_mat: ShaderMaterial = null
var _flash_timer: float = 0.0
var flash_amount: float = 0.0
var _state: State = State.IDLE_COIL
var _state_timer: float = 0.75
var _facing: int = -1
var _attack_dealt: bool = false
var _ink_trail: CPUParticles2D
var _anim_clock: float = 0.0
var _spd_mult: float = 1.0
var _wave_cd: float = 1.8
var _poise_immune_timer: float = 0.0
var _attack_counter: int = 0
var _submerged: bool = false

# V8 硬直保护 & 机制状态（公开可测）
var stagger_max_duration: float = STAGGER_MAX_DURATION
var stagger_hit_break_threshold: int = STAGGER_HIT_BREAK_THRESHOLD
var stagger_immune_duration: float = STAGGER_IMMUNE_DURATION
var _stagger_hits: int = 0
var _stagger_damage_taken: float = 0.0
var _stagger_forced_breaks: int = 0
var _stagger_forced_reason: String = ""
# V8.2 独立双状态 + 韧性回复冷却 / 血量阶梯 / 弹反连锁
var posture_regen_delay: float = 0.0
var posture_regen_delay_max: float = 4.5
var parry_stagger_sec: float = 1.1
var parry_stagger_max_duration: float = 1.4
var _parry_chain: int = 0
var parry_chain_best: int = 0
var on_perfect_parry_count: int = 0
var _last_parry_result: Dictionary = {}
var last_poise_regen_amount: float = 0.0
var intro_roar_count: int = 0
var parry_stagger_exit_count: int = 0
var poise_stagger_exit_count: int = 0
var last_execute_damage: int = 0
var phase_roar_count: int = 0
var sweep_wave_count: int = 0
var mist_submerge_count: int = 0
var mist_ambush_count: int = 0
var red_parry_lunge_count: int = 0
var roar_knockback_count: int = 0
var pillar_stun_count: int = 0
var _pillar_stun_active: bool = false
var _ripple_warning_active: bool = false
var _ripple_timer: float = 0.0
var _mist_ripple_pos: Vector2 = Vector2.ZERO
var _last_boss_audio_slot: String = ""
var _sprite_alpha_target: float = 1.0

# V7.3 受击顿帧微振（Per-Target Hit-Jitter）
var hit_jitter: HitJitterState = HitJitterState.new()
var hit_jitter_offset: Vector2 = Vector2.ZERO
var hit_jitter_timer: float = 0.0
var hit_jitter_total: float = 0.0
var hit_jitter_phase: int = 0


func configure(cfg: Dictionary) -> void:
	boss_id = str(cfg.get("id", "ch1_boss_mojia"))
	display_name = str(cfg.get("name", "守桥人 · 墨蛟"))
	var hp_mult: float = GameState.get_difficulty_mult("enemy_hp_mult", 1.0) * GameState.get_corruption_enemy_hp_mult()
	var atk_mult: float = GameState.get_difficulty_mult("enemy_attack_mult", 1.0) * GameState.get_corruption_enemy_atk_mult()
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
	intro_roar_count = 0
	parry_stagger_exit_count = 0
	poise_stagger_exit_count = 0
	last_execute_damage = 0
	phase_roar_count = 0
	sweep_wave_count = 0
	mist_submerge_count = 0
	mist_ambush_count = 0
	red_parry_lunge_count = 0
	roar_knockback_count = 0
	pillar_stun_count = 0
	_pillar_stun_active = false
	_ripple_warning_active = false
	_ripple_timer = 0.0
	_attack_counter = 0
	_submerged = false
	awake = true
	global_position = Vector2(float(cfg.get("x", 580.0)), float(cfg.get("y", 230.0)))


func set_arena_bounds(left_x: float, right_x: float) -> void:
	arena_left = left_x
	arena_right = right_x


func set_awake(v: bool) -> void:
	awake = v
	if not v:
		velocity = Vector2.ZERO
		_submerged = false
		_ripple_warning_active = false
		GameState.set_boss_fight_active(false)


func set_debug_test_reset(v: bool = true) -> void:
	debug_test_reset = v


func wake_up() -> void:
	if awake:
		return
	awake = true
	GameState.set_boss_fight_active(true)
	# V8.2 Boss 开场吼：墨蛟专属 intro_roar 真实录音 + BGM duck -8.0dB（由 boss_audio.json 槽位驱动）
	intro_roar_count += 1
	_play_slot("intro_roar")


func _play_slot(slot: String) -> void:
	_last_boss_audio_slot = slot
	AudioManager.play_boss_slot(boss_id, slot)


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
	_sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	_sprite.centered = true
	_sprite.offset = Vector2(0.0, FOOT_OFFSET_Y)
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


func force_recover_after_execution() -> void:
	if _state == State.DEAD:
		return
	set_physics_process(true)
	_reset_flash_state()
	if _state == State.STAGGER or _state == State.PARRY_STAGGER:
		_pillar_stun_active = false
		_submerged = false
		_ripple_warning_active = false
		current_poise = max_poise
		_poise_immune_timer = stagger_immune_duration
		_stagger_hits = 0
		_stagger_damage_taken = 0.0
		_stagger_forced_reason = ""
		_parry_chain = 0
		_reset_posture_regen_delay()
		_state = State.RECOVER
		_state_timer = 0.36 / _spd_mult
	if _state_timer <= 0.0 or is_nan(_state_timer):
		_state_timer = 0.4


func is_executable() -> bool:
	if _poise_immune_timer > 0.0:
		return false
	return _state != State.DEAD and (current_poise <= 0.0 or get_hp_ratio() <= 0.14)


func is_parry_stagger() -> bool:
	return _state == State.PARRY_STAGGER


func is_poise_stagger() -> bool:
	return _state == State.STAGGER


func is_stagger_protected() -> bool:
	return _state == State.STAGGER or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0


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
		"is_poise_stagger": _state == State.STAGGER,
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
		"mist_submerge_count": mist_submerge_count,
		"mist_ambush_count": mist_ambush_count,
		"red_parry_lunge_count": red_parry_lunge_count,
		"roar_knockback_count": roar_knockback_count,
		"pillar_stun_count": pillar_stun_count,
		"pillar_stun_active": _pillar_stun_active,
		"submerged": _submerged,
		"ripple_active": _ripple_warning_active,
		"ripple_pos": _mist_ripple_pos,
		"ripple_timer": _ripple_timer,
		"awake": awake,
		"arena_left": arena_left,
		"arena_right": arena_right,
		"last_audio_slot": _last_boss_audio_slot,
	}


func is_submerged() -> bool:
	return _submerged


func get_ripple_warning_state() -> Dictionary:
	return {
		"active": _ripple_warning_active,
		"pos": _mist_ripple_pos,
		"timer": _ripple_timer,
		"ambush_count": mist_ambush_count,
	}


func get_poise_state() -> Dictionary:
	return {
		"state": int(_state),
		"state_kind": "parry_stagger" if _state == State.PARRY_STAGGER else ("poise_stagger" if _state == State.STAGGER else ("dead" if _state == State.DEAD else "normal")),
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


func _reset_posture_regen_delay() -> void:
	posture_regen_delay = maxf(posture_regen_delay_max, GameState.get_posture_regen_delay())


func get_poise_regen_rate() -> float:
	return GameState.get_poise_regen_rate_for(max_poise, get_hp_ratio())


func get_current_poise_regen_rate() -> float:
	if posture_regen_delay > 0.0 or _state == State.DEAD or _state == State.STAGGER or _state == State.PARRY_STAGGER or GameState.execution_active:
		return 0.0
	if current_poise >= max_poise or current_poise <= 0.0:
		return 0.0
	return get_poise_regen_rate()


## V8.2 韧性回复冷却与血量阶梯（确定性可测入口；_physics_process 每帧调用）
func tick_posture_regen(delta: float) -> float:
	last_poise_regen_amount = 0.0
	if _state == State.DEAD:
		return 0.0
	# 处于任何硬直态或被处决：持续重置冷却，零回复
	if _state == State.STAGGER or _state == State.PARRY_STAGGER or GameState.execution_active:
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


## V8.2 完美弹反：立即按难度 pct*max + 连锁加成扣韧；进入独立 PARRY_STAGGER（不回满黄条）
func on_perfect_parry(_legacy_poise: float = 0.0) -> Dictionary:
	if _state == State.DEAD or _state == State.STAGGER:
		_last_parry_result = {"ok": false, "reason": "dead_or_poise_broken", "state": int(_state)}
		return _last_parry_result
	wake_up()
	_reset_flash_state()
	_on_parry_extra_feedback()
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
	# 完美弹反可穿透短暂受击霸体（但仍尊重破韧/死亡锁），防止 1.5s 窗吞掉弹反正反馈
	_poise_immune_timer = 0.0
	var broke: bool = current_poise <= 0.0
	if broke:
		_enter_poise_break()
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


func _on_parry_extra_feedback() -> void:
	_play_slot("stagger")
	GameState.trigger_micro_zoom(1.05)


func _enter_parry_stagger() -> void:
	_reset_flash_state()
	_state = State.PARRY_STAGGER
	_state_timer = parry_stagger_sec
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_submerged = false
	_ripple_warning_active = false
	velocity.x = 0.0
	_attack_dealt = false
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	if _sprite != null:
		_sprite.frame = 3


## 技能/闪避造成的短暂削韧硬直：走独立 PARRY_STAGGER 语义，退出不回满黄条（不冒充满韧硬直）
func apply_short_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.STAGGER or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	_state = State.PARRY_STAGGER
	_state_timer = clampf(duration, 0.2, stagger_max_duration)
	_reset_flash_state()
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_submerged = false
	_ripple_warning_active = false
	velocity.x = 0.0
	_attack_dealt = false
	_reset_posture_regen_delay()
	if _sprite != null:
		_sprite.frame = 3


func _enter_poise_break() -> void:
	_reset_flash_state()
	_state = State.STAGGER
	_state_timer = clampf(2.8 * 0.75, 0.4, stagger_max_duration)
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_submerged = false
	_ripple_warning_active = false
	velocity.x = 0.0
	_attack_dealt = false
	_parry_chain = 0
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	start_hit_jitter(0.0, 2.5)
	_play_slot("stagger")
	AudioManager.duck_bgm()
	GameState.trigger_micro_zoom(1.06)
	var ic: Node = get_node_or_null("/root/InputConfigSystem")
	if ic != null:
		ic.call("vibrate", 0.55, 0.95, 0.2, "poise_break", 60)
	if _sprite != null:
		_sprite.frame = 3


## T-041：判断墨蛟是否处于二阶段及以上冲撞/扑击/横扫攻击态（可撞塌断桥石柱）
func is_charging_pillar_attack() -> bool:
	if _state == State.DEAD or not awake or _submerged or phase < 2:
		return false
	return _state == State.LUNGE_SWEEP or _state == State.SWEEP_WAVE or _state == State.MIST_AMBUSH


## T-041：二阶段撞击断桥石柱触发眩晕破韧窗口（~2.5s 硬直 + 高额破韧）
func on_pillar_crash_stun(duration: float = 2.5, poise_dmg: float = 260.0) -> bool:
	if _state == State.DEAD or phase < 2:
		return false
	wake_up()
	_reset_flash_state()
	pillar_stun_count += 1
	_pillar_stun_active = true
	_submerged = false
	_ripple_warning_active = false
	_poise_immune_timer = 0.0
	current_poise = 0.0 if current_poise <= poise_dmg else maxf(0.0, current_poise - poise_dmg)
	current_poise = 0.0
	_state = State.STAGGER
	_state_timer = clampf(duration, 2.0, 2.8)
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_parry_chain = 0
	velocity.x = -float(_facing) * 36.0
	_attack_dealt = false
	_reset_posture_regen_delay()
	start_hit_jitter(0.0, 3.2)
	_play_slot("stagger")
	AudioManager.duck_bgm()
	if _sprite != null:
		_sprite.frame = 3
	return true


func take_poise_damage(amount: float) -> void:
	if _state == State.DEAD or amount <= 0.0:
		return
	_reset_posture_regen_delay()
	# 破韧硬直 / 弹反硬直 / 起身霸体免疫期不可再次削韧（防止持续攻击无限刷硬直）
	if _state == State.STAGGER or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	wake_up()
	var had_poise: bool = current_poise > 0.0
	current_poise = maxf(0.0, current_poise - amount)
	if had_poise and current_poise <= 0.0:
		_enter_poise_break()


func receive_execution(exec_dir: int) -> void:
	if _state == State.DEAD:
		return
	wake_up()
	was_executed = true
	var dmg: int = GameState.compute_execute_damage(max_hp, true, current_hp)
	last_execute_damage = dmg
	current_hp = maxi(0, current_hp - dmg)
	_flash_timer = 0.08
	_set_flash_amount(1.0)
	start_hit_jitter(0.0, 3.0)
	velocity = Vector2(float(exec_dir) * 150.0, -35.0)
	_play_slot("stagger")
	hp_updated.emit(current_hp, max_hp, phase)
	if current_hp <= 0:
		_die()
		return
	# 未秒杀：强制退出硬直、复位白闪、回满韧性 + 1.5s 霸体保护窗，随后恢复正常 AI
	_reset_flash_state()
	_pillar_stun_active = false
	_submerged = false
	_ripple_warning_active = false
	current_poise = max_poise
	_poise_immune_timer = stagger_immune_duration
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_parry_chain = 0
	_reset_posture_regen_delay()
	_state = State.RECOVER
	_state_timer = 0.36 / _spd_mult
	_attack_dealt = false
	set_physics_process(true)
	if _sprite != null:
		_sprite.frame = 3


## 兼容旧契约：破韧硬直入口（保持计时 <=2.2s 与起身回满韧性 + 1.5s 免疫）
func apply_poise_stagger(duration: float) -> void:
	if _state == State.DEAD or _state == State.STAGGER or _state == State.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	_reset_flash_state()
	_state = State.STAGGER
	_state_timer = clampf(duration * 0.75, 0.4, stagger_max_duration)
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_submerged = false
	_ripple_warning_active = false
	velocity.x = 0.0
	_attack_dealt = false
	_reset_posture_regen_delay()
	if _sprite != null:
		_sprite.frame = 3


func _force_stagger_break(reason: String) -> void:
	if _state != State.STAGGER:
		return
	_reset_flash_state()
	_stagger_forced_breaks += 1
	_stagger_forced_reason = reason
	# ① 强制脱离硬直 ② 回满韧性 ③ 1.5s 霸体免疫 ④ 震退主角并进入反击起手
	_state = State.PHASE_ROAR
	_state_timer = 0.46 / _spd_mult
	current_poise = max_poise
	_poise_immune_timer = stagger_immune_duration
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_parry_chain = 0
	_reset_posture_regen_delay()
	velocity.x = 0.0
	_play_slot("roar")
	GameState.trigger_screen_shake(6.4, Vector2(float(_facing), -0.2))
	roar_knockback_count += 1
	var p: Node2D = _find_player()
	if p != null and p.has_method("apply_knockback"):
		p.call("apply_knockback", global_position.x, 150.0)
	if _sprite != null:
		_sprite.frame = 1


func _fire_ink_wave(wide: bool = false, count_override: int = 0) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var p: Node2D = _find_player()
	var dir: int = 1 if (p != null and p.global_position.x >= global_position.x) else -1
	_play_slot("ink_wave")
	var count: int = count_override if count_override > 0 else (2 if (wide or phase >= 3) else 1)
	var spd: float = 190.0 if phase >= 2 else 160.0
	for i in range(count):
		var bolt: EnemyProjectile = EnemyProjectile.new()
		var spread_y: float = -float(i) * 16.0 if count <= 2 else (float(i) - float(count - 1) * 0.5) * 14.0
		var spawn_pos: Vector2 = global_position + Vector2(float(dir) * 26.0, -26.0 + spread_y)
		bolt.setup_homing(spawn_pos, dir, int(round(float(attack_damage) * 0.72)), self, "ink_wave", spd)
		bolt.set("_homing", false)
		bolt.set("_elapsed", 0.0)
		var vy: float = 0.0 if count <= 2 else (float(i) - float(count - 1) * 0.5) * 26.0
		bolt.set("_speed_vec", Vector2(float(dir) * spd, vy - float(i) * 14.0 if count <= 2 else vy))
		parent_node.add_child(bolt)


func _trigger_phase_roar(new_phase: int) -> void:
	_reset_flash_state()
	phase_roar_count += 1
	_state = State.PHASE_ROAR
	_state_timer = 0.62 / _spd_mult
	current_poise = max_poise
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_attack_dealt = false
	_parry_chain = 0
	_reset_posture_regen_delay()
	_submerged = false
	_ripple_warning_active = false
	velocity = Vector2.ZERO
	_play_slot("roar")
	GameState.trigger_screen_shake(7.5 if new_phase == 2 else 8.5, Vector2(0.0, -1.0))
	GameState.trigger_micro_zoom(1.06 if new_phase == 2 else 1.07)
	roar_knockback_count += 1
	var p: Node2D = _find_player()
	if p != null and p.has_method("apply_knockback"):
		p.call("apply_knockback", global_position.x, 160.0)
	if _sprite != null:
		_sprite.frame = 1


## 可测机制入口：横扫 + 墨浪弹幕
func start_sweep_wave() -> void:
	if _state == State.DEAD:
		return
	wake_up()
	sweep_wave_count += 1
	_state = State.SWEEP_WAVE
	_state_timer = 0.56 / _spd_mult
	_attack_dealt = false
	velocity.x = 0.0
	_play_slot("sweep")
	_fire_ink_wave(true, 3)
	GameState.trigger_screen_shake(4.8, Vector2(float(_facing), 0.1))
	if _sprite != null:
		_sprite.frame = 2


## 可测机制入口：潜入墨雾 → 地面涟漪预警 → 红光突袭（可弹反）
func start_mist_submerge() -> void:
	if _state == State.DEAD:
		return
	wake_up()
	mist_submerge_count += 1
	_state = State.MIST_SUBMERGE
	_state_timer = 0.62 / _spd_mult
	_submerged = true
	_attack_dealt = false
	_ripple_warning_active = true
	_ripple_timer = _state_timer
	var p: Node2D = _find_player()
	var target_x: float = global_position.x
	if p != null:
		target_x = clampf(p.global_position.x, arena_left + 38.0, arena_right - 38.0)
	_mist_ripple_pos = Vector2(target_x, global_position.y)
	velocity = Vector2.ZERO
	_play_slot("dive")
	GameState.trigger_screen_shake(2.4, Vector2(0.0, 1.0))
	if _sprite != null:
		_sprite.frame = 0


func _begin_mist_ambush() -> void:
	_submerged = false
	_ripple_warning_active = false
	_state = State.MIST_AMBUSH
	_state_timer = 0.30 / _spd_mult
	_attack_dealt = false
	mist_ambush_count += 1
	red_parry_lunge_count += 1
	velocity.x = 0.0
	if _spawn_node() != null:
		var p: Node2D = _find_player()
		if p != null:
			_set_facing(1 if p.global_position.x >= _mist_ripple_pos.x else -1)
		global_position.x = clampf(_mist_ripple_pos.x - float(_facing) * 26.0, arena_left + 34.0, arena_right - 34.0)
	_play_slot("sweep")
	GameState.trigger_screen_shake(5.2, Vector2(float(_facing), 0.1))
	if _sprite != null:
		_sprite.frame = 2


func _spawn_node() -> Node:
	return get_parent()


func _physics_process(delta: float) -> void:
	_tick_hit_jitter(delta)
	_anim_clock += delta
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_flash_amount(0.0)
	if _poise_immune_timer > 0.0:
		_poise_immune_timer = maxf(0.0, _poise_immune_timer - delta)
	if awake:
		tick_posture_regen(delta)

	if _state == State.DEAD:
		velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_update_pose(delta)
		return

	if not awake:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		_sprite.modulate.a = 1.0
		if _sprite != null:
			_sprite.frame = 0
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
	if _wave_cd <= 0.0 and _state != State.STAGGER and _state != State.PHASE_ROAR and _state != State.MIST_SUBMERGE and _state != State.MIST_AMBUSH:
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
				_attack_counter += 1
				if phase >= 2 and (mist_submerge_count < 3) and (_attack_counter % 4 == 2):
					start_mist_submerge()
				elif _attack_counter % 3 == 0 or (phase >= 2 and _attack_counter % 5 == 4):
					start_sweep_wave()
				else:
					_state = State.ROAR_TELEGRAPH
					_state_timer = (0.34 if phase >= 2 else 0.54) / p2_speed
					if phase >= 3:
						_state_timer *= 0.8
					velocity.x = 0.0
					_sprite.frame = 1
					_play_slot("telegraph")

		State.ROAR_TELEGRAPH:
			_sprite.frame = 1
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.LUNGE_SWEEP
				_state_timer = (0.42 if phase >= 2 else 0.38) / p2_speed
				_attack_dealt = false
				_sprite.frame = 2
				red_parry_lunge_count += 1
				var lunge_spd: float = (242.0 if phase >= 2 else 180.0) * (1.12 if phase >= 3 else 1.0)
				velocity.x = float(_facing) * lunge_spd
				_play_slot("sweep")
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

		State.SWEEP_WAVE:
			_sprite.frame = 2
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.12:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						body.call("take_hit", int(round(float(attack_damage) * 0.9)), global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = 0.48 / p2_speed
				_sprite.frame = 3

		State.MIST_SUBMERGE:
			_sprite.frame = 0
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer -= delta
			_ripple_timer = maxf(0.0, _state_timer)
			if player != null:
				global_position.x = move_toward(global_position.x, _mist_ripple_pos.x - float(_facing) * 26.0, 260.0 * delta)
			if _state_timer <= 0.0:
				_begin_mist_ambush()

		State.MIST_AMBUSH:
			_sprite.frame = 2
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer > 0.06:
				for body in _attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						body.call("take_hit", attack_damage, global_position.x, self, true)
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_state = State.RECOVER
				_state_timer = 0.50 / p2_speed
				_sprite.frame = 3

		State.PHASE_ROAR:
			_sprite.frame = 1
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = State.ROAR_TELEGRAPH
				_state_timer = 0.34 / p2_speed
				_sprite.frame = 1
				_play_slot("telegraph")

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
			var max_stagger_cap: float = 2.8 if _pillar_stun_active else stagger_max_duration
			_state_timer = minf(_state_timer - delta, max_stagger_cap)
			if _state_timer <= 0.0:
				# 破韧硬直（POISE_STAGGER）彻底结束：回满韧性 + 1.5s 起身霸体（免疫削韧），顺势进入反击起手
				_pillar_stun_active = false
				current_poise = max_poise
				_poise_immune_timer = stagger_immune_duration
				_stagger_hits = 0
				_stagger_damage_taken = 0.0
				_parry_chain = 0
				poise_stagger_exit_count += 1
				_reset_posture_regen_delay()
				if player != null:
					_set_facing(dir_to_p)
				_wave_cd = maxf(_wave_cd, 0.5)
				_state = State.ROAR_TELEGRAPH
				_state_timer = 0.32 / p2_speed
				_sprite.frame = 1
				_play_slot("telegraph")

		State.PARRY_STAGGER:
			# 单次完美弹反硬直：结束绝不回满黄条，只清锁 + 1.5s 短暂霸体，随后恢复普通 AI
			_sprite.frame = 3
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			_state_timer = minf(_state_timer - delta, maxf(parry_stagger_max_duration, stagger_max_duration))
			if _state_timer <= 0.0:
				_stagger_hits = 0
				_stagger_damage_taken = 0.0
				_stagger_forced_reason = ""
				_poise_immune_timer = stagger_immune_duration
				parry_stagger_exit_count += 1
				_reset_posture_regen_delay()
				if player != null:
					_set_facing(dir_to_p)
				_state = State.IDLE_COIL
				_state_timer = 0.34 / p2_speed
				_sprite.frame = 3

	velocity.y += GRAVITY * delta
	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left + 34.0, arena_right - 34.0)
	# 墨雾潜行视觉透明度
	_sprite_alpha_target = 0.24 if _submerged else 1.0
	if _sprite != null:
		_sprite.modulate.a = move_toward(_sprite.modulate.a, _sprite_alpha_target, 5.0 * delta)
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
		State.LUNGE_SWEEP, State.SWEEP_WAVE, State.MIST_AMBUSH:
			sx *= 1.16
			sy *= 0.88
			off_y = -2.0
		State.PHASE_ROAR:
			sx *= 1.08 + 0.04 * sin(_anim_clock * 22.0)
			sy *= 1.10
			off_y = -4.0
		State.STAGGER, State.PARRY_STAGGER:
			sy *= 0.84
			sx *= 1.05
			rot = deg_to_rad(5.0 * float(_facing))
	if phase >= 3:
		off_y += sin(_anim_clock * 13.0) * 1.2
	_sprite.scale = Vector2(SPRITE_SCALE * sx, SPRITE_SCALE * sy)
	# off_y 为逻辑像素，换算回纹理预缩放坐标（÷SPRITE_SCALE）保持与 1× 版本一致的脚底起伏
	_sprite.offset = Vector2(0.0, FOOT_OFFSET_Y + off_y / SPRITE_SCALE)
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
	wake_up()
	_reset_posture_regen_delay()
	current_hp = maxi(0, current_hp - damage)
	velocity.x += knockback.x * 0.28
	_set_flash_amount(1.0)
	_flash_timer = 0.072 if is_crit else 0.052
	start_hit_jitter(0.0, 2.5)
	hp_updated.emit(current_hp, max_hp, phase)

	if current_hp <= 0:
		_die()
		return true

	# 破韧硬直期间受击计数 / 累计伤害达阈值：霸体震退强制脱离（三重保护②）
	if _state == State.STAGGER:
		_stagger_hits += 1
		_stagger_damage_taken += float(damage)
		var dmg_threshold: float = float(max_hp) * STAGGER_DAMAGE_BREAK_RATIO
		if _stagger_hits >= stagger_hit_break_threshold:
			_force_stagger_break("hit_count")
		elif _stagger_damage_taken >= dmg_threshold:
			_force_stagger_break("damage_threshold")
		return true
	# 完美弹反硬直：稳定吃满 3 下平 A / 2 平A+墨技，不被击退打断、不提前破韧锁
	if _state == State.PARRY_STAGGER:
		return true

	if phase == 1 and get_hp_ratio() <= 0.50:
		phase = 2
		_wave_cd = 0.8
		_parry_chain = 0
		_reset_posture_regen_delay()
		_trigger_phase_roar(2)
		phase_changed.emit(2)
		hp_updated.emit(current_hp, max_hp, phase)
	elif phase == 2 and get_hp_ratio() <= phase3_threshold:
		phase = 3
		_wave_cd = 0.3
		_parry_chain = 0
		_reset_posture_regen_delay()
		_trigger_phase_roar(3)
		phase_changed.emit(3)
		hp_updated.emit(current_hp, max_hp, phase)
	return true


func _die() -> void:
	_reset_flash_state()
	_state = State.DEAD
	awake = false
	collision_layer = 0
	_attack_area.monitoring = false
	_submerged = false
	_ripple_warning_active = false
	if _sprite != null:
		_sprite.frame = 3
		_sprite.modulate.a = 1.0
	if _ink_trail != null:
		_ink_trail.emitting = false
	_play_slot("death")
	GameState.set_boss_fight_active(false)
	GameState.set_skill_wheel_active(false)
	if not debug_test_reset:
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
	if _state == State.ROAR_TELEGRAPH or _state == State.LUNGE_SWEEP or _state == State.MIST_AMBUSH:
		var p2: float = 0.65 + 0.35 * sin(_anim_clock * 16.0)
		var gp: Vector2 = Vector2(float(_facing) * 24.0, -68.0)
		draw_circle(gp, 14.0 * p2, Color(0.92, 0.25, 0.20, 0.32))
		draw_line(gp + Vector2(-22, 0), gp + Vector2(22, 0), Color(0.98, 0.32, 0.22, 0.85), 2.6)
		draw_line(gp + Vector2(0, -22), gp + Vector2(0, 22), Color(0.98, 0.32, 0.22, 0.85), 2.6)
	if _state == State.PHASE_ROAR:
		var rp: float = 0.6 + 0.4 * sin(_anim_clock * 18.0)
		for r_i in range(3):
			draw_arc(Vector2(0.0, -48.0), 26.0 + float(r_i) * 14.0 * rp, 0.0, TAU, 32, Color(0.98, 0.44, 0.28, 0.34), 1.6)
	# 墨雾潜行：地面涟漪预警
	if _ripple_warning_active:
		var rel: Vector2 = _mist_ripple_pos - global_position
		rel.y = -6.0
		var wp: float = 0.55 + 0.45 * sin(_anim_clock * 20.0)
		draw_arc(rel, 12.0 + 8.0 * wp, 0.0, TAU, 24, Color(0.96, 0.36, 0.24, 0.78), 1.8)
		draw_arc(rel, 22.0 + 10.0 * wp, 0.0, TAU, 28, Color(0.96, 0.62, 0.40, 0.44), 1.2)
		draw_line(rel + Vector2(-14, 0), rel + Vector2(14, 0), Color(0.98, 0.34, 0.24, 0.72), 1.4)
	if _submerged:
		draw_arc(Vector2(0.0, -12.0), 28.0 + 5.0 * sin(_anim_clock * 8.0), 0.0, TAU, 30, Color(0.36, 0.46, 0.52, 0.42), 1.6)
	if _state == State.STAGGER and _pillar_stun_active:
		var stun_center: Vector2 = Vector2(float(_facing) * 6.0, -96.0)
		var pulse_s: float = 0.78 + 0.22 * sin(_anim_clock * 14.0)
		draw_arc(stun_center, 22.0, 0.0, TAU, 32, Color(0.98, 0.80, 0.36, 0.52 * pulse_s), 1.6)
		draw_arc(stun_center + Vector2(0.0, 2.0), 15.0, 0.0, TAU, 28, Color(1.0, 0.92, 0.62, 0.72 * pulse_s), 1.2)
		for star_i in range(3):
			var ang: float = _anim_clock * 4.6 + float(star_i) * (TAU / 3.0)
			var sp: Vector2 = stun_center + Vector2(cos(ang) * 20.0, sin(ang) * 6.5)
			draw_circle(sp, 2.2, Color(1.0, 0.90, 0.56, 0.92))
	if is_executable():
		var ep: float = 0.75 + 0.25 * sin(_anim_clock * 12.0)
		var sc: Vector2 = Vector2(0.0, -124.0)
		draw_circle(sc, 12.0 * ep, Color(0.88, 0.20, 0.16, 0.92))
		draw_arc(sc, 15.0 * ep, 0.0, TAU, 24, Color(0.98, 0.90, 0.76, 0.96), 1.6)
	var p_ratio: float = clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0)
	draw_rect(Rect2(-30, -116, 60, 4), Color(0.05, 0.06, 0.08, 0.90))
	draw_rect(Rect2(-29, -115, 58.0 * p_ratio, 2), Color(0.92, 0.74, 0.36, 0.96))
