extends CharacterBody2D
class_name TestMob
## 《墨劫》V7 通用多原型敌人（数据驱动 + 新切图换皮 + 程序化骨架微动）：
## - 原型：sweep_servant / red_blade_soldier / talisman_archer / tablet_shield_guard / eave_ink_shadow /
##         miasma_lantern_wraith / heavy_ink_guard / duanbei_zhishi（精英）/ 兼容旧 melee/red_glint_blade/shield_guard/ranged；
## - 呼吸起伏、攻击前冲拉伸、受击白闪、红光蓄力、拖尾残影、浮空漂移、追踪墨火；
## - 细韧性条 + 破韧「一笔绝墨」朱砂处决印（is_executable / receive_execution）；难度倍率在 configure() 统一结算。

signal defeated(enemy_id: String, drop_item_id: String, drop_pos: Vector2)

const GRAVITY: float = 820.0
const DETECT_RANGE: float = 195.0
const RANGED_DETECT_RANGE: float = 300.0
const ATTACK_VERTICAL_TOLERANCE: float = 44.0

enum AiState { PATROL, CHASE, WINDUP, ATTACK, RECOVER, HURT, POISE_BROKEN, DEAD, PARRY_STAGGER }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_area: Area2D = $AttackArea

var enemy_id: String = "test_mob"
var enemy_tier: String = "common"
var archetype: String = "melee"
var enemy_archetype: String = "sweep_servant"
var _behavior: String = "melee"
var is_permanent: bool = false
var is_first_clear_kill: bool = false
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
var flash_amount: float = 0.0
var _ink_trail: CPUParticles2D = null
var _anim_clock: float = 0.0
var _jump_cd: float = 0.0
var _drop_cd: float = 0.0
var _weapon_cd: float = 0.0
var _stuck_timer: float = 0.0
var _last_x: float = 0.0
var _poise_regen_delay: float = 0.0
var _attack_speed_mult: float = 1.0
var _move_speed_cur: float = 0.0
var _sprite_base_scale: Vector2 = Vector2.ONE
var _afterimage_cd: float = 0.0
var _is_floating: bool = false
var _visual_height: float = 55.0

# V8 断碑执事（Boss 级精英）硬直保护状态机
const ELITE_STAGGER_MAX: float = 2.2
const ELITE_STAGGER_HIT_BREAK: int = 3
const ELITE_POISE_IMMUNE_SEC: float = 1.5
var _poise_immune_timer: float = 0.0
var _stagger_hits: int = 0
var _stagger_damage_taken: float = 0.0
var _stagger_forced_breaks: int = 0
var _stagger_forced_reason: String = ""
var _last_boss_audio_slot: String = ""
# V8.2 精英统一弹反硬直 / 韧性冷却 / 血量阶梯
var posture_regen_delay: float = 0.0
var posture_regen_delay_max: float = 4.5
var parry_stagger_sec: float = 1.1
var _parry_chain: int = 0
var on_perfect_parry_count: int = 0
var _last_parry_result: Dictionary = {}
var parry_stagger_exit_count: int = 0

# V7.3 受击顿帧微振（Per-Target Hit-Jitter）
var hit_jitter: HitJitterState = HitJitterState.new()
var hit_jitter_offset: Vector2 = Vector2.ZERO
var hit_jitter_timer: float = 0.0
var hit_jitter_total: float = 0.0
var hit_jitter_phase: int = 0


static func resolve_behavior(arch: String, enemy_arch: String) -> String:
	var ea: String = enemy_arch if not enemy_arch.is_empty() else arch
	match ea:
		"sweep_servant", "melee", "sweeper":
			return "melee"
		"red_blade_soldier", "red_glint_blade":
			return "red_glint_blade"
		"talisman_archer", "ranged", "archer":
			return "ranged"
		"tablet_shield_guard", "shield_guard":
			return "shield_guard"
		"eave_ink_shadow", "eave_shadow":
			return "eave_shadow"
		"miasma_lantern_wraith", "wraith":
			return "wraith"
		"heavy_ink_guard", "heavy_guard":
			return "heavy_guard"
		"duanbei_zhishi", "elite_duanbei":
			return "elite_duanbei"
	return arch


func default_skin_for_archetype(ea: String) -> String:
	match ea:
		"sweep_servant": return "enemy_sweep_servant"
		"red_blade_soldier": return "enemy_red_blade_soldier"
		"talisman_archer": return "enemy_talisman_archer"
		"tablet_shield_guard": return "enemy_tablet_shield_guard"
		"eave_ink_shadow": return "enemy_eave_ink_shadow"
		"miasma_lantern_wraith": return "enemy_miasma_lantern_wraith"
		"heavy_ink_guard": return "enemy_tablet_shield_guard"
		"duanbei_zhishi": return "elite_duanbei_zhishi"
	return "enemy_ink_demon"


func configure(cfg: Dictionary, ground_y: float) -> void:
	enemy_id = str(cfg.get("id", "test_mob"))
	enemy_tier = str(cfg.get("tier", "common"))
	archetype = str(cfg.get("archetype", "melee"))
	enemy_archetype = str(cfg.get("enemy_archetype", archetype))
	_behavior = resolve_behavior(archetype, enemy_archetype)
	is_permanent = bool(cfg.get("permanent", false))
	is_first_clear_kill = is_permanent and not GameState.is_permanent_enemy_defeated(enemy_id)
	mob_scale = clampf(float(cfg.get("scale", 1.0)), 0.8, 1.8)
	guaranteed_drops = (cfg.get("guaranteed_drops", []) as Array).duplicate()
	first_clear_drops = (cfg.get("first_clear_drops", []) as Array).duplicate()
	display_name = str(cfg.get("name", "墨瘴游魂"))
	skin_id = str(cfg.get("skin_id", ""))
	if skin_id.is_empty() or DataLoader.get_skin(skin_id).is_empty():
		skin_id = default_skin_for_archetype(enemy_archetype)

	# 难度四档统一结算（normal 全 1.0）
	var hp_mult: float = GameState.get_difficulty_mult("enemy_hp_mult", 1.0)
	var atk_mult: float = GameState.get_difficulty_mult("enemy_attack_mult", 1.0)
	var poise_mult: float = GameState.get_difficulty_mult("poise_mult", 1.0)
	_attack_speed_mult = clampf(GameState.get_difficulty_mult("attack_speed_mult", 1.0), 0.5, 1.6)
	max_hp = maxi(20, int(round(float(cfg.get("max_hp", 110)) * hp_mult)))
	current_hp = max_hp
	max_poise = maxf(20.0, float(cfg.get("max_poise", 100.0 if enemy_tier == "elite" else 65.0)) * poise_mult)
	current_poise = max_poise
	attack_damage = maxi(4, int(round(float(cfg.get("attack_damage", 16)) * atk_mult)))
	xp_reward = maxi(10, int(cfg.get("xp_reward", 120 if enemy_tier == "elite" else 42)))
	patrol_range = float(cfg.get("patrol_range", 70.0))
	drop_item_id = str(cfg.get("drop_item_id", "ink_jade_shard"))
	_shield_intact = (_behavior == "shield_guard")
	_spawn_x = float(cfg.get("x", 320.0))
	var spawn_y: float = float(cfg.get("y", ground_y))
	global_position = Vector2(_spawn_x, spawn_y)
	_is_floating = (_behavior == "wraith")
	posture_regen_delay_max = GameState.get_posture_regen_delay()
	posture_regen_delay = posture_regen_delay_max
	_poise_regen_delay = posture_regen_delay
	parry_stagger_sec = GameState.get_parry_stagger_sec()
	_parry_chain = 0
	on_perfect_parry_count = 0
	_last_parry_result = {}
	parry_stagger_exit_count = 0


func _ready() -> void:
	add_to_group("enemies")
	scale = Vector2.ONE * mob_scale
	if _is_floating:
		motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, skin_id)
	_sprite_base_scale = sprite.scale
	_measure_visual_height()
	_sync_body_shape()
	_build_ink_demon_trail()
	_set_facing(-1)
	_play_anim("idle")


func _measure_visual_height() -> void:
	_visual_height = 55.0
	if sprite == null or sprite.sprite_frames == null:
		return
	var anims: PackedStringArray = sprite.sprite_frames.get_animation_names()
	if anims.is_empty():
		return
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(anims[0], 0)
	if tex != null:
		_visual_height = maxf(24.0, float(tex.get_height()) * absf(_sprite_base_scale.y))


func _sync_body_shape() -> void:
	var col: CollisionShape2D = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col != null:
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(clampf(_visual_height * 0.36, 14.0, 40.0), _visual_height * 0.78)
		col.shape = rect
		col.position = Vector2(0.0, -_visual_height * 0.39)
	if attack_area != null:
		var acol: CollisionShape2D = attack_area.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if acol != null:
			var arect: RectangleShape2D = RectangleShape2D.new()
			arect.size = Vector2(clampf(_visual_height * 0.78, 40.0, 84.0), clampf(_visual_height * 0.74, 40.0, 84.0))
			acol.shape = arect
		attack_area.position = Vector2(-float(_facing) * clampf(_visual_height * 0.42, 16.0, 38.0), -_visual_height * 0.40)


func _build_ink_demon_trail() -> void:
	_ink_trail = CPUParticles2D.new()
	_ink_trail.name = "InkDemonMistTrail"
	_ink_trail.position = Vector2(0.0, -_visual_height * 0.42)
	_ink_trail.z_index = -1
	_ink_trail.amount = 16
	_ink_trail.lifetime = 0.72
	_ink_trail.preprocess = 0.5
	_ink_trail.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_ink_trail.emission_rect_extents = Vector2(7.0, _visual_height * 0.28)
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
	if attack_area != null:
		attack_area.position = Vector2(float(_facing) * clampf(_visual_height * 0.40, 18.0, 38.0), -_visual_height * 0.40)


func _find_player() -> Node2D:
	var nodes: Array[Node] = get_tree().get_nodes_in_group("player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node2D


func is_executable() -> bool:
	if _poise_immune_timer > 0.0:
		return false
	if current_hp <= 0:
		return false
	if _state == AiState.POISE_BROKEN:
		return true
	# V8：残血小怪也可被处决（难度 execute_mob_hp_pct 数据驱动）
	if get_hp_ratio() <= GameState.get_execute_mob_hp_pct():
		return true
	return false


func break_shield() -> void:
	if _shield_intact:
		_shield_intact = false
		AudioManager.play_sfx("hit_poise_break", 0.05)
		take_poise_damage(40.0)
		queue_redraw()


func _is_elite_boss() -> bool:
	return _behavior == "elite_duanbei"


func _play_mob_audio(kind: String) -> void:
	if _is_elite_boss():
		_last_boss_audio_slot = kind
		AudioManager.play_boss_slot("ch1_elite_stele_warden", kind)
		return
	match kind:
		"telegraph":
			AudioManager.play_layered_sfx([
				{"pool": "red_glint_warn", "delay_ms": 0, "volume_db": 0.5},
				{"pool": "swing_charge", "delay_ms": 12, "volume_db": -1.5},
			])
		"stagger":
			AudioManager.play_layered_sfx([
				{"pool": "hit_poise_break", "delay_ms": 0, "volume_db": 1.0},
				{"pool": "hit_heavy_thud", "delay_ms": 8, "volume_db": -3.0},
			])
		"death":
			AudioManager.play_sfx("hit_poise_break", 0.06, -1.5)
		"attack":
			if _is_red_glint_windup or _behavior == "heavy_guard":
				AudioManager.play_sfx("swing_heavy", 0.08, -1.5)
			else:
				AudioManager.play_sfx("swing_light", 0.08, -1.5)


func get_stagger_state() -> Dictionary:
	return {
		"state": int(_state),
		"timer": _state_timer,
		"hits": _stagger_hits,
		"immune_timer": _poise_immune_timer,
		"forced_breaks": _stagger_forced_breaks,
		"reason": _stagger_forced_reason,
		"poise": current_poise,
		"max_poise": max_poise,
		"is_parry_stagger": _state == AiState.PARRY_STAGGER,
		"posture_regen_delay": posture_regen_delay,
		"posture_regen_delay_max": posture_regen_delay_max,
		"parry_stagger_sec": parry_stagger_sec,
	}


func _elite_force_stagger_break(reason: String) -> void:
	if not _is_elite_boss() or _state != AiState.POISE_BROKEN:
		return
	_stagger_forced_breaks += 1
	_stagger_forced_reason = reason
	current_poise = max_poise
	_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
	_parry_chain = 0
	_reset_posture_regen_delay()
	_state = AiState.HURT
	_state_timer = 0.28
	_is_red_glint_windup = false
	_play_mob_audio("roar")
	GameState.trigger_screen_shake(5.5, Vector2(float(_facing), -0.2))
	var p: Node = _find_player()
	if p != null and p.has_method("apply_knockback"):
		p.call("apply_knockback", global_position.x, 150.0)


func _reset_posture_regen_delay() -> void:
	posture_regen_delay = maxf(posture_regen_delay_max, GameState.get_posture_regen_delay())
	_poise_regen_delay = posture_regen_delay


func _enter_poise_broken() -> void:
	_reset_flash_state()
	_state = AiState.POISE_BROKEN
	_state_timer = 2.0 if _is_elite_boss() else 2.6
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_is_red_glint_windup = false
	_alerted = true
	_parry_chain = 0
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	_play_mob_audio("stagger")
	AudioManager.duck_bgm()
	GameState.trigger_micro_zoom(1.05)
	var ic: Node = get_node_or_null("/root/InputConfigSystem")
	if ic != null:
		ic.call("vibrate", 0.5, 0.9, 0.18, "poise_break", 60)
	start_hit_jitter(0.0, 2.5)
	_play_anim("hurt", true)
	GameState.request_prologue_guide("execute", "破韧！按 {gc:execute} 施展一笔绝墨处决", 2.8)
	queue_redraw()


func take_poise_damage(amount: float) -> void:
	if _state == AiState.DEAD or amount <= 0.0:
		return
	_reset_posture_regen_delay()
	if _state == AiState.POISE_BROKEN or _state == AiState.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	current_poise = maxf(0.0, current_poise - amount)
	if current_poise <= 0.0 and _state != AiState.POISE_BROKEN:
		_enter_poise_broken()
	queue_redraw()


## V8.2 完美弹反统一入口：Boss 按难度 pct*max；普通/精英至少保留既有高额破韧下限
func on_perfect_parry(legacy_poise: float = 150.0) -> Dictionary:
	if _state == AiState.DEAD or _state == AiState.POISE_BROKEN:
		_last_parry_result = {"ok": false, "reason": "dead_or_poise_broken", "state": int(_state)}
		return _last_parry_result
	var pct: float = GameState.get_parry_boss_poise_pct()
	var chain_bonus: float = 0.06 * float(_parry_chain)
	var scaled_dmg: float = (pct + chain_bonus) * max_poise
	var poise_dmg: float = scaled_dmg if _is_elite_boss() else maxf(legacy_poise, scaled_dmg)
	var before: float = current_poise
	current_poise = maxf(0.0, current_poise - poise_dmg)
	on_perfect_parry_count += 1
	_parry_chain += 1
	_reset_posture_regen_delay()
	_poise_immune_timer = 0.0
	_alerted = true
	var broke: bool = current_poise <= 0.0
	if broke:
		_enter_poise_broken()
	else:
		_reset_flash_state()
		_state = AiState.PARRY_STAGGER
		_state_timer = parry_stagger_sec
		_stagger_hits = 0
		_stagger_damage_taken = 0.0
		_stagger_forced_reason = ""
		_is_red_glint_windup = false
		_play_anim("hurt", true)
	_last_parry_result = {
		"ok": true, "broke_poise": broke, "poise_before": before, "poise_after": current_poise,
		"poise_damage": before - current_poise, "base_poise_damage": pct * max_poise,
		"parry_pct": pct, "chain_index": _parry_chain - 1,
		"state": int(_state), "stagger_sec": parry_stagger_sec,
	}
	return _last_parry_result


func apply_short_stagger(duration: float) -> void:
	if _state == AiState.DEAD or _state == AiState.POISE_BROKEN or _state == AiState.PARRY_STAGGER or _poise_immune_timer > 0.0:
		return
	_reset_flash_state()
	_state = AiState.PARRY_STAGGER
	_state_timer = clampf(duration, 0.2, ELITE_STAGGER_MAX)
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_is_red_glint_windup = false
	_reset_posture_regen_delay()
	_play_anim("hurt", true)
	queue_redraw()


func receive_execution(exec_dir: int) -> void:
	if _state == AiState.DEAD:
		return
	was_executed = true
	if _behavior == "elite_duanbei":
		AudioManager.play_boss_slot("ch1_elite_stele_warden", "death")
	var mob_kill: bool = GameState.get_execute_mob_kill()
	var hp_pct: float = GameState.get_execute_mob_hp_pct()
	if mob_kill or get_hp_ratio() <= hp_pct:
		current_hp = 0
		velocity = Vector2(float(exec_dir) * 210.0, -75.0)
		_die()
		return
	# V8 非秒杀档：非残血/普通小怪处决按难度比例重创但不直接抹除（仍计双倍掉落激励）
	var dmg_pct: float = GameState.get_execute_mob_damage_pct()
	var dmg: int = maxi(1, int(round(float(max_hp) * dmg_pct)))
	var floor_hp: int = maxi(1, int(ceil(float(max_hp) * hp_pct * 0.5)))
	current_hp = maxi(floor_hp, current_hp - dmg)
	if current_hp <= 1:
		current_hp = maxi(1, floor_hp)
	velocity = Vector2(float(exec_dir) * 170.0, -65.0)
	# V8.1 非秒杀处决结束：强制退出破缩/白闪、回满韧性 + 1.5s 霸体，恢复正常 AI
	_reset_flash_state()
	current_poise = max_poise
	_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
	_stagger_hits = 0
	_stagger_damage_taken = 0.0
	_stagger_forced_reason = ""
	_parry_chain = 0
	_reset_posture_regen_delay()
	_is_red_glint_windup = false
	_alerted = true
	_state = AiState.HURT
	_state_timer = 0.30
	set_physics_process(true)
	start_hit_jitter(0.0, 2.5)
	queue_redraw()


func _scaled_time(t: float) -> float:
	return maxf(0.06, t / _attack_speed_mult)


func _spawn_afterimage(alpha: float = 0.42, tint: Color = Color(0.12, 0.18, 0.22, 1.0)) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null or sprite.sprite_frames == null:
		return
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.global_position = sprite.global_position
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.modulate = Color(tint.r, tint.g, tint.b, alpha)
	parent_node.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.20)
	tw.tween_callback(ghost.queue_free)


func _physics_process(delta: float) -> void:
	_tick_hit_jitter(delta)
	_anim_clock += delta
	if _jump_cd > 0.0:
		_jump_cd = maxf(0.0, _jump_cd - delta)
	if _drop_cd > 0.0:
		_drop_cd = maxf(0.0, _drop_cd - delta)
	if _weapon_cd > 0.0:
		_weapon_cd = maxf(0.0, _weapon_cd - delta)
	if _afterimage_cd > 0.0:
		_afterimage_cd = maxf(0.0, _afterimage_cd - delta)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_set_flash_amount(0.0)
	if _poise_immune_timer > 0.0:
		_poise_immune_timer = maxf(0.0, _poise_immune_timer - delta)
	if _state == AiState.POISE_BROKEN or _state == AiState.PARRY_STAGGER:
		_reset_posture_regen_delay()
	elif posture_regen_delay > 0.0:
		posture_regen_delay = maxf(0.0, posture_regen_delay - delta)
		_poise_regen_delay = posture_regen_delay
	elif _state != AiState.DEAD and current_poise < max_poise:
		var hp_r: float = clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var regen_rate: float = GameState.get_poise_regen_rate_for(max_poise, hp_r)
		current_poise = minf(max_poise, current_poise + regen_rate * delta)
		_poise_regen_delay = 0.0
	posture_regen_delay = maxf(posture_regen_delay, _poise_regen_delay)

	if _state == AiState.DEAD:
		if not _is_floating:
			velocity.y += GRAVITY * delta
		velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
		move_and_slide()
		_update_procedural_pose(delta)
		return

	if GameState.execution_active:
		# 处决演出期间冻结其余普通敌人的行动
		velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
		if not _is_floating:
			velocity.y += GRAVITY * delta
			move_and_slide()
		_update_procedural_pose(delta)
		queue_redraw()
		return

	var player: Node2D = _find_player()
	var dist_x: float = 9999.0
	var dy: float = 0.0
	var dir_to_player: int = _facing
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dy = player.global_position.y - global_position.y
		dir_to_player = 1 if player.global_position.x >= global_position.x else -1

	var detect_range: float = RANGED_DETECT_RANGE if _behavior == "ranged" else (170.0 if _behavior == "heavy_guard" else DETECT_RANGE)
	var attack_range: float = 46.0
	if _behavior == "heavy_guard":
		attack_range = 62.0
	elif _behavior == "elite_duanbei":
		attack_range = 56.0
	var patrol_spd: float = 22.0 if _behavior == "heavy_guard" else (30.0 if _behavior == "wraith" else 44.0)
	var chase_spd: float = 56.0 if _behavior == "heavy_guard" else (74.0 if _behavior == "elite_duanbei" else (92.0 if _behavior == "eave_shadow" else (62.0 if _behavior == "wraith" else 84.0)))

	match _state:
		AiState.PATROL:
			_move_speed_cur = patrol_spd
			velocity.x = float(_facing) * patrol_spd * (0.65 if _behavior == "ranged" else 1.0)
			if _is_floating:
				velocity.y = 0.0
			if not _is_floating and is_on_wall():
				_set_facing(-_facing)
			elif global_position.x <= _spawn_x - patrol_range:
				_set_facing(1)
			elif global_position.x >= _spawn_x + patrol_range:
				_set_facing(-1)
			_play_anim("run")
			if dist_x <= detect_range and absf(dy) <= 145.0:
				_alerted = true
				_state = AiState.CHASE
				GameState.request_prologue_guide("attack", "遇敌！{gc:light_attack} 挥剑斩击 · 破敌势", 2.8)

		AiState.CHASE:
			_set_facing(dir_to_player)
			# 瘴灯游魂：浮空漂移 + 追踪墨火
			if _behavior == "wraith":
				_move_speed_cur = chase_spd
				velocity.x = float(_facing) * chase_spd if dist_x > 96.0 else move_toward(velocity.x, 0.0, 260.0 * delta)
				velocity.y = clampf(dy * 1.6, -24.0, 24.0)
				if _weapon_cd <= 0.0 and absf(dy) <= 140.0:
					_weapon_cd = _scaled_time(2.1)
					_fire_wraith_fire()
				_play_anim("run")
				if dist_x > detect_range * 1.6:
					_state = AiState.PATROL
			elif _behavior == "ranged":
				velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
				if dist_x <= RANGED_DETECT_RANGE and absf(dy) <= 88.0:
					_state = AiState.WINDUP
					_state_timer = _scaled_time(0.50)
					_is_red_glint_windup = false
					_play_anim("idle")
				elif dist_x > RANGED_DETECT_RANGE * 1.4:
					_state = AiState.PATROL
			elif _behavior == "eave_shadow" and is_on_floor() and _jump_cd <= 0.0 and dist_x > 56.0 and dist_x < 190.0 and absf(dy) <= 90.0:
				# 飞檐墨影：跃起扑击 + 残影
				velocity = Vector2(float(dir_to_player) * 168.0, -242.0)
				_jump_cd = _scaled_time(1.35)
				_spawn_afterimage(0.46, Color(0.10, 0.14, 0.18, 1.0))
				AudioManager.play_sfx("dash_whoosh", 0.07, -1.0)
				_play_anim("jump")
				if dist_x <= 90.0 and absf(dy) <= 60.0:
					state_force_windup(0.30)
			elif dist_x <= attack_range and absf(dy) <= ATTACK_VERTICAL_TOLERANCE:
				state_force_windup(0.0)
			elif absf(dy) <= 150.0:
				_move_speed_cur = chase_spd
				velocity.x = float(_facing) * chase_spd
				if not _is_floating and is_on_floor():
					if absf(global_position.x - _last_x) < 0.35:
						_stuck_timer += delta
					else:
						_stuck_timer = 0.0
					var need_climb: bool = (dy < -16.0 and dist_x < 175.0) or is_on_wall() or _stuck_timer > 0.28
					var need_drop: bool = (dy > 26.0 and global_position.y < 222.0 and dist_x < 140.0)
					if need_climb and _jump_cd <= 0.0:
						velocity.y = -300.0
						velocity.x = float(_facing) * (chase_spd * 1.25)
						_jump_cd = _scaled_time(0.65)
						_stuck_timer = 0.0
						AudioManager.play_sfx("jump_cloth", 0.08, -5.0)
						_play_anim("jump")
					elif need_drop and _drop_cd <= 0.0:
						position.y += 3.0
						_drop_cd = 0.55
					else:
						_play_anim("run")
						if _behavior == "eave_shadow" and _afterimage_cd <= 0.0:
							_afterimage_cd = 0.12
							_spawn_afterimage(0.24, Color(0.12, 0.16, 0.20, 1.0))
				elif not is_on_floor():
					_play_anim("jump" if velocity.y < 0.0 else "fall")
				else:
					_play_anim("run")
			else:
				_state = AiState.PATROL
			_last_x = global_position.x

		AiState.WINDUP:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _is_floating:
				velocity.y = move_toward(velocity.y, 0.0, 200.0 * delta)
			_state_timer -= delta
			if _behavior == "elite_duanbei" and _afterimage_cd <= 0.0:
				_afterimage_cd = 0.10
				_spawn_afterimage(0.30, Color(0.42, 0.10, 0.08, 1.0))
			if _state_timer <= 0.0:
				_state = AiState.ATTACK
				_state_timer = _scaled_time(0.30 if _behavior == "heavy_guard" else 0.34)
				_attack_dealt = false
				if _behavior == "ranged":
					_fire_ranged_bolt()
					_attack_dealt = true
					_play_anim("attack1", true)
				else:
					var lunge: float = 52.0
					if _behavior == "heavy_guard":
						lunge = 42.0
					elif _is_red_glint_windup:
						lunge = 136.0
					elif _behavior == "elite_duanbei":
						lunge = 168.0
					velocity.x = float(_facing) * lunge
					if _is_elite_boss():
						_last_boss_audio_slot = "sweep"
						AudioManager.play_boss_slot("ch1_elite_stele_warden", "sweep")
					else:
						AudioManager.play_sfx("swing_heavy" if (_is_red_glint_windup or _behavior == "heavy_guard") else "swing_light", 0.08, -1.5)
					if _behavior == "heavy_guard":
						GameState.trigger_screen_shake(3.4, Vector2(0.0, 1.0))
					_play_anim("attack1", true)
			queue_redraw()

		AiState.ATTACK:
			velocity.x = move_toward(velocity.x, 0.0, 360.0 * delta)
			if _is_floating:
				velocity.y = move_toward(velocity.y, 0.0, 200.0 * delta)
			_state_timer -= delta
			if not _attack_dealt and _state_timer <= 0.24 and _state_timer >= 0.06:
				for body in attack_area.get_overlapping_bodies():
					if body.is_in_group("player") and body.has_method("take_hit"):
						var dmg: int = int(round(float(attack_damage) * (1.35 if _is_red_glint_windup else 1.0)))
						if _behavior == "heavy_guard":
							dmg = int(round(float(dmg) * 1.15))
						if _behavior == "elite_duanbei":
							dmg = int(round(float(dmg) * 1.2))
						body.call("take_hit", dmg, global_position.x, self, _is_red_glint_windup or _behavior == "elite_duanbei")
						_attack_dealt = true
						break
			if _state_timer <= 0.0:
				_is_red_glint_windup = false
				_state = AiState.RECOVER
				_state_timer = _scaled_time(0.72 if _behavior == "ranged" else (0.62 if _behavior == "heavy_guard" else 0.48))
				_play_anim("idle")

		AiState.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _is_floating:
				velocity.y = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE if dist_x <= detect_range * 1.35 else AiState.PATROL

		AiState.PARRY_STAGGER:
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_stagger_hits = 0
				_stagger_damage_taken = 0.0
				_stagger_forced_reason = ""
				_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
				parry_stagger_exit_count += 1
				_reset_posture_regen_delay()
				_state = AiState.CHASE if _alerted else AiState.PATROL

		AiState.HURT:
			velocity.x = move_toward(velocity.x, 0.0, 460.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_state = AiState.CHASE

		AiState.POISE_BROKEN:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if _is_floating:
				velocity.y = 0.0
			_state_timer -= delta
			if _state_timer <= 0.0:
				if _is_elite_boss():
					current_poise = max_poise
					_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
					_state = AiState.HURT
					_state_timer = 0.24
					_play_mob_audio("roar")
				else:
					current_poise = max_poise
					_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
					_state = AiState.CHASE

	if not _is_floating:
		velocity.y += GRAVITY * delta
	else:
		global_position.y = clampf(global_position.y, 70.0, 230.0)
	move_and_slide()
	_update_procedural_pose(delta)
	queue_redraw()


func state_force_windup(extra_delay: float = 0.0) -> void:
	_set_facing(1 if (_find_player() != null and _find_player().global_position.x >= global_position.x) else -1)
	_state = AiState.WINDUP
	_is_red_glint_windup = _behavior in ["red_glint_blade", "elite_duanbei"]
	var windup: float = 0.46 if _is_red_glint_windup else 0.28
	if _behavior == "heavy_guard":
		windup = 0.64
	elif _behavior == "elite_duanbei":
		windup = 0.40
	elif _behavior == "eave_shadow":
		windup = 0.26
	_state_timer = _scaled_time(windup + extra_delay)
	velocity.x = 0.0
	_play_anim("idle")
	if _is_red_glint_windup:
		_play_mob_audio("telegraph")
		var p: Node2D = _find_player()
		if p != null and p.has_method("show_micro_hint") and not GameState.seen_micro_hints.has("red_glint"):
			GameState.seen_micro_hints["red_glint"] = true
			p.call("show_micro_hint", InputConfigSystem.glyphize("红光预警！{g:parry}弹反 / {g:dash}闪避"), 2.0)
		GameState.request_prologue_guide("parry", "红光预警！{g:parry} 格挡弹反 / {g:dash} 闪避", 2.8)


func _fire_ranged_bolt() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	AudioManager.play_sfx("swing_light", 0.09, -2.0)
	var bolt: EnemyProjectile = EnemyProjectile.new()
	bolt.setup(global_position + Vector2(float(_facing) * 16.0, -24.0), _facing, attack_damage, self)
	parent_node.add_child(bolt)


func _fire_wraith_fire() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var p: Node2D = _find_player()
	var dir: int = _facing
	if p != null:
		dir = 1 if p.global_position.x >= global_position.x else -1
	AudioManager.play_sfx("swing_charge", 0.07, -3.0)
	var bolt: EnemyProjectile = EnemyProjectile.new()
	bolt.setup_homing(global_position + Vector2(float(dir) * 12.0, -28.0), dir, attack_damage, self, "wraith_fire", 132.0)
	parent_node.add_child(bolt)


func _update_procedural_pose(delta: float) -> void:
	if sprite == null:
		return
	_anim_clock += delta * 0.0 # clock advanced in physics
	var bx: float = _sprite_base_scale.x
	var by: float = _sprite_base_scale.y
	if bx <= 0.0:
		bx = 1.0
	if by <= 0.0:
		by = 1.0
	var bob: float = sin(_anim_clock * 3.4) * 0.018
	var sx: float = 1.0 + bob * 0.4
	var sy: float = 1.0 + bob
	var sprite_offset_y: float = 0.0
	var sprite_offset_x: float = 0.0
	var rot: float = 0.0
	if _behavior == "wraith":
		sprite_offset_y = -7.0 + sin(_anim_clock * 2.6) * 4.0
		sy += sin(_anim_clock * 2.6) * 0.03
	elif _behavior == "eave_shadow" and absf(velocity.x) > 20.0:
		sprite_offset_y = -3.0 + absf(sin(_anim_clock * 9.0)) * -3.0
		rot = deg_to_rad(-5.0 * float(_facing))
	elif absf(velocity.x) > 12.0 and _state == AiState.PATROL or _state == AiState.CHASE:
		sprite_offset_y = absf(sin(_anim_clock * 8.0)) * -1.6
	match _state:
		AiState.WINDUP:
			if _is_red_glint_windup:
				sx = 1.0 + 0.055 * sin(_anim_clock * 30.0)
				sy = 0.94 - 0.04 * sin(_anim_clock * 24.0)
				sprite_offset_x = sin(_anim_clock * 44.0) * 1.1
			else:
				sx = 0.96
				sy = 1.05
		AiState.ATTACK:
			sx = 1.16
			sy = 0.88
			sprite_offset_x = float(_facing) * 2.4
		AiState.HURT:
			sx = 0.94
			sy = 1.06
			sprite_offset_x = sin(_anim_clock * 62.0) * 1.7
		AiState.POISE_BROKEN:
			sx = 0.90
			sy = 0.82
			rot = deg_to_rad(8.0 * float(_facing))
		AiState.DEAD:
			sy = maxf(0.55, sy - delta * 1.2)
	sprite.scale = Vector2(bx * sx, by * sy)
	sprite.position = Vector2(sprite_offset_x, sprite_offset_y) + hit_jitter_offset
	sprite.rotation = rot


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / float(maxi(1, max_hp)), 0.0, 1.0)


func is_dead_state() -> bool:
	return _state == AiState.DEAD


func is_in_active_combat() -> bool:
	if _state == AiState.DEAD:
		return false
	if _alerted:
		return true
	return _state == AiState.CHASE or _state == AiState.WINDUP or _state == AiState.ATTACK or _state == AiState.RECOVER or _state == AiState.HURT or _state == AiState.POISE_BROKEN


func _set_flash_amount(v: float) -> void:
	flash_amount = clampf(v, 0.0, 1.0)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("flash_amount", flash_amount)


func _reset_flash_state() -> void:
	_flash_timer = 0.0
	_set_flash_amount(0.0)
	if sprite != null:
		sprite.modulate = Color.WHITE
		sprite.self_modulate = Color.WHITE


func get_flash_amount() -> float:
	return flash_amount


func get_flash_shader_amount() -> float:
	if _flash_mat != null:
		return float(_flash_mat.get_shader_parameter("flash_amount"))
	return 0.0


func force_recover_after_execution() -> void:
	if _state == AiState.DEAD:
		return
	set_physics_process(true)
	_reset_flash_state()
	if _state == AiState.POISE_BROKEN or _state == AiState.HURT or _state == AiState.PARRY_STAGGER:
		current_poise = max_poise
		_poise_immune_timer = ELITE_POISE_IMMUNE_SEC
		_stagger_hits = 0
		_parry_chain = 0
		_reset_posture_regen_delay()
		_is_red_glint_windup = false
		_state = AiState.CHASE
		_state_timer = 0.2
		_alerted = true
	if _state_timer <= 0.0 or is_nan(_state_timer):
		_state_timer = 0.24


func apply_poise_stagger(duration: float) -> void:
	if _state == AiState.DEAD or _state == AiState.POISE_BROKEN or _state == AiState.PARRY_STAGGER:
		return
	_reset_flash_state()
	_poise_immune_timer = 0.0
	_reset_posture_regen_delay()
	_state = AiState.HURT
	_state_timer = maxf(_state_timer, duration)
	_play_anim("hurt", true)
	queue_redraw()


## V7.3 受击顿帧微振：命中瞬间启动，±2.5px 高频抖动，结束后严格归零（恢复原位并正常击退）
func start_hit_jitter(duration_ms: float = 0.0, max_px: float = 2.5) -> void:
	var ms: float = duration_ms
	if ms <= 0.0:
		ms = float(maxi(56, GameState.last_hitstop_duration_ms if GameState.last_hitstop_duration_ms > 0 else 60))
	hit_jitter.start(ms, max_px, (get_instance_id() & 0xFFFF) + 7)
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


func take_hit(damage: int, knockback: Vector2, is_crit: bool, hit_dir: int) -> bool:
	if _state == AiState.DEAD:
		return false
	var effective_dmg: int = damage
	var hit_from_front: bool = (hit_dir == -_facing)
	if _shield_intact and hit_from_front and not is_crit:
		effective_dmg = maxi(2, int(round(float(damage) * 0.45)))
		AudioManager.play_sfx("hit_crit_metal", 0.08, -3.5)
	current_hp = maxi(0, current_hp - effective_dmg)
	_alerted = true
	_reset_posture_regen_delay()
	_set_facing(-hit_dir)
	velocity = knockback * (0.45 if _shield_intact else 1.0)
	_set_flash_amount(1.0)
	_flash_timer = 0.068 if is_crit else 0.052
	start_hit_jitter(0.0, 2.5)

	if current_hp <= 0:
		_die()
		return true

	if _state == AiState.POISE_BROKEN and _is_elite_boss():
		_stagger_hits += 1
		if _stagger_hits >= ELITE_STAGGER_HIT_BREAK:
			_elite_force_stagger_break("hit_count")
	elif _state == AiState.PARRY_STAGGER:
		pass
	elif _state != AiState.POISE_BROKEN:
		_state = AiState.HURT
		_state_timer = 0.30 if is_crit else 0.22
		_play_anim("hurt", true)
	queue_redraw()
	return true


func _die() -> void:
	_reset_flash_state()
	_state = AiState.DEAD
	_is_red_glint_windup = false
	collision_layer = 0
	attack_area.monitoring = false
	if _ink_trail != null:
		_ink_trail.emitting = false
	_play_mob_audio("death")
	_play_anim("death", true)
	if is_permanent:
		GameState.mark_permanent_enemy_defeated(enemy_id)
	else:
		GameState.mark_enemy_defeated(enemy_id)
	GameState.add_xp(xp_reward * (2 if was_executed else 1))
	GameState.add_ink_intent(14.0 if not was_executed else 28.0)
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
	var eye_pos: Vector2 = Vector2(float(_facing) * _visual_height * 0.07, -_visual_height * 0.68)
	if _behavior == "wraith":
		eye_pos = Vector2(float(_facing) * 8.0, -_visual_height * 0.80 + sin(_anim_clock * 2.6) * 4.0)
		draw_circle(eye_pos, 6.5 * eye_pulse, Color(0.94, 0.46, 0.22, 0.22))
	draw_circle(eye_pos, 2.4, Color(0.88, 0.22, 0.18, 0.28 * eye_pulse))
	draw_circle(eye_pos, 1.0, Color(0.98, 0.36, 0.28, 0.90 * eye_pulse))

	# 极其清晰的红光博弈前摇（朱砂十字星芒 + 暗红蓄力气场）
	if _state == AiState.WINDUP:
		var gp: Vector2 = Vector2(float(_facing) * 8.0, -_visual_height * 0.72)
		if _is_red_glint_windup:
			var sp: float = 13.0 + 4.8 * sin(_anim_clock * 22.0)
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
		var sc_pos: Vector2 = Vector2(0.0, -_visual_height - 17.0)
		draw_circle(sc_pos, 9.0 * ep, Color(0.88, 0.20, 0.16, 0.88))
		draw_arc(sc_pos, 11.5 * ep, 0.0, TAU, 20, Color(0.98, 0.90, 0.76, 0.95), 1.4)
		draw_line(sc_pos + Vector2(-4.5, 0), sc_pos + Vector2(4.5, 0), Color(0.98, 0.94, 0.86, 0.96), 1.6)
		draw_line(sc_pos + Vector2(0, -4.5), sc_pos + Vector2(0, 4.5), Color(0.98, 0.94, 0.86, 0.96), 1.6)

	# 血条 + 细韧性条（按统一像素化后实际身高定位）
	if current_hp < max_hp or current_poise < max_poise or _alerted or enemy_tier == "elite":
		var bar_w: float = 42.0 if enemy_tier == "elite" else 30.0
		var bar_h: float = 4.0 if enemy_tier == "elite" else 3.0
		var ratio: float = clampf(float(current_hp) / float(max_hp), 0.0, 1.0)
		var pos: Vector2 = Vector2(-bar_w * 0.5, -_visual_height - 8.0)
		draw_rect(Rect2(pos - Vector2(1, 1), Vector2(bar_w + 2, bar_h + 5)), Color(0.05, 0.06, 0.08, 0.88))
		var bar_col: Color = Color(0.88, 0.42, 0.22, 0.96) if enemy_tier == "elite" else Color(0.78, 0.23, 0.21, 0.95)
		draw_rect(Rect2(pos, Vector2(bar_w * ratio, bar_h)), bar_col)
		var p_ratio: float = clampf(current_poise / maxf(1.0, max_poise), 0.0, 1.0)
		var p_col: Color = Color(0.92, 0.26, 0.20, 0.98) if _state == AiState.POISE_BROKEN else Color(0.88, 0.72, 0.36, 0.94)
		draw_rect(Rect2(pos + Vector2(0, bar_h + 1), Vector2(bar_w * p_ratio, 2.0)), p_col)


func _play_anim(anim_name: String, restart: bool = false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	if restart or sprite.animation != anim_name:
		sprite.play(anim_name)
