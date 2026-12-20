extends CharacterBody2D
class_name Player
## 《墨劫》A+B 融合动作主角控制器：
## - 爽快基础连招：4 段地面普攻 + 2 段空中连击 + 空中下劈（S+攻）+ 蓄力重击，普攻零体力消耗；
## - 博弈机制：体力条 + 格挡/完美弹反（F/C）+ 完美闪避（Shift）→ 瞬间回满体力 + 0.15s 慢动作 + 猛涨墨意 + 高额破韧；
## - 「一笔绝墨」处决（V / E）：破韧亮朱砂印后触发全屏宣纸书法横斩 + 双倍掉落与爆量经验；
## - 4 个武器无关主动墨技（1/Q 墨波、2/R 飞白掠、3 镇岳印、4 引魂障）+ 升级水墨爆光 + 角色旁 2 秒微提示。

signal attacked(attack_id: String, facing: int)
signal active_skill_used(skill_id: String, behavior_type: String)
signal perfect_deflect_triggered(kind: String, attacker: Node)
signal executed_target(target: Node)

const GRAVITY: float = 820.0
const MOVE_SPEED: float = 128.0
const JUMP_VELOCITY: float = -275.0
const DASH_SPEED: float = 295.0
const DASH_DURATION: float = 0.15
const DASH_COOLDOWN: float = 0.36
const DASH_STAMINA_COST: float = 20.0
const PARRY_STAMINA_COST: float = 12.0
const PARRY_WINDOW: float = 0.22
const PARRY_STANCE_TIME: float = 0.34
const PARRY_RECOVER_TIME: float = 0.20
const COYOTE_TIME: float = 0.11
const JUMP_BUFFER_TIME: float = 0.12
const ATTACK_BUFFER_TIME: float = 0.16
const COMBO_RESET_TIME: float = 0.58
const HURT_STAGGER_TIME: float = 0.24
const INVULN_DURATION: float = 0.72
const EXECUTE_RANGE: float = 68.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D

var facing: int = 1
var controls_enabled: bool = true
var combat_enabled: bool = true
var lantern_aura_enabled: bool = false:
	set(v):
		lantern_aura_enabled = v
		_sync_lantern_light()

var _move_stack: Array[int] = []
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _step_timer: float = 0.0
var _air_jumps_left: int = 0
var _air_dash_used: bool = false
var _air_combo_step: int = 0
var _is_plunging: bool = false

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_ghost_timer: float = 0.0
var _dash_crit_timer: float = 0.0
var _perfect_dodge_used_this_dash: bool = false

var _parry_window_timer: float = 0.0
var _is_blocking: bool = false
var _parry_flash_timer: float = 0.0
var _parry_stance_timer: float = 0.0
var _parry_recover_timer: float = 0.0
var _levelup_burst_timer: float = 0.0
var _gourd_flash_timer: float = 0.0
var _sprite_base_pos: Vector2 = Vector2.ZERO
var _lantern_light: WarmPointLight = null
var _lantern_halo: SoftGlowFlicker = null

var _is_attacking: bool = false
var _attack_id: String = ""
var _attack_data: Dictionary = {}
var _attack_elapsed: float = 0.0
var _attack_duration: float = 0.30
var _attack_hit_active: bool = false
var _attack_vfx_spawned: bool = false
var _heavy_upgraded_charge: bool = false
var _combo_step: int = 0
var _combo_window_timer: float = 0.0
var _buffered_attack: String = ""
var _buffered_attack_timer: float = 0.0
var _buffered_mouse_facing: int = 0
var _hit_targets: Dictionary = {}

var _hurt_timer: float = 0.0
var _invuln_timer: float = 0.0
var _is_dead: bool = false
var _flash_mat: ShaderMaterial = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _micro_hint_panel: PanelContainer = null
var _micro_hint_label: Label = null
var _micro_hint_tween: Tween = null


func _ready() -> void:
	add_to_group("player")
	_rng.randomize()
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, DataLoader.get_active_hero_skin_id())
	_sprite_base_pos = sprite.position
	_build_lantern_light()
	attack_hitbox.monitoring = false
	attack_hitbox.monitorable = false
	GameState.input_reset_requested.connect(_on_input_reset_requested)
	GameState.leveled_up.connect(_on_leveled_up)
	_build_micro_hint()
	_play_anim("idle")


func _exit_tree() -> void:
	if GameState.input_reset_requested.is_connected(_on_input_reset_requested):
		GameState.input_reset_requested.disconnect(_on_input_reset_requested)
	if GameState.leveled_up.is_connected(_on_leveled_up):
		GameState.leveled_up.disconnect(_on_leveled_up)


func _build_micro_hint() -> void:
	_micro_hint_panel = PanelContainer.new()
	_micro_hint_panel.name = "MicroHint"
	_micro_hint_panel.visible = false
	_micro_hint_panel.z_index = 25
	_micro_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_micro_hint_panel.position = Vector2(-46.0, -76.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.090, 0.88)
	sb.border_color = Color(0.84, 0.63, 0.30, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	_micro_hint_panel.add_theme_stylebox_override("panel", sb)

	_micro_hint_label = Label.new()
	_micro_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_micro_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_micro_hint_label.add_theme_font_size_override("font_size", 7)
	_micro_hint_label.add_theme_color_override("font_color", Color(0.96, 0.91, 0.80, 1.0))
	_micro_hint_panel.add_child(_micro_hint_label)
	add_child(_micro_hint_panel)


func _build_lantern_light() -> void:
	# 腰间引魂灯：柔和径向暖琥珀 PointLight2D（带呼吸闪烁）+ 径向软辉光，替代旧版硬边光圈
	_lantern_light = WarmPointLight.new()
	_lantern_light.name = "WaistLanternLight"
	_lantern_light.position = Vector2(6.0, -22.0)
	_lantern_light.configure_light(0.86, VfxTextures.get_radial_glow(), 1.02, Color(1.0, 0.76, 0.42, 1.0), 2.6, 0.15)
	_lantern_light.visible = false
	add_child(_lantern_light)

	_lantern_halo = SoftGlowFlicker.new()
	_lantern_halo.name = "WaistLanternHalo"
	_lantern_halo.position = Vector2(6.0, -22.0)
	_lantern_halo.configure_glow(0.46, VfxTextures.get_radial_glow(), Vector2(0.82, 0.82), Color(1.0, 0.80, 0.46, 1.0), 2.6, 0.15)
	_lantern_halo.visible = false
	add_child(_lantern_halo)


func _sync_lantern_light() -> void:
	if _lantern_light != null and is_instance_valid(_lantern_light):
		_lantern_light.visible = lantern_aura_enabled
	if _lantern_halo != null and is_instance_valid(_lantern_halo):
		_lantern_halo.visible = lantern_aura_enabled


func show_micro_hint(text: String, hold_sec: float = 2.0) -> void:
	if _micro_hint_panel == null or text.is_empty():
		return
	_micro_hint_label.text = text
	_micro_hint_panel.visible = true
	_micro_hint_panel.modulate.a = 1.0
	if _micro_hint_tween != null and _micro_hint_tween.is_valid():
		_micro_hint_tween.kill()
	_micro_hint_tween = create_tween()
	_micro_hint_tween.tween_interval(hold_sec)
	_micro_hint_tween.tween_property(_micro_hint_panel, "modulate:a", 0.0, 0.25)
	_micro_hint_tween.tween_callback(func() -> void:
		_micro_hint_panel.visible = false
	)


func _on_leveled_up(new_level: int, _pts: int) -> void:
	_levelup_burst_timer = 0.65
	AudioManager.play_sfx("hit_poise_break", 0.04, 0.5)
	GameState.trigger_screen_shake(4.5, Vector2(0.0, -1.0))
	show_micro_hint("境破 Lv.%d · 潜能 +2" % new_level, 2.2)
	queue_redraw()


func apply_skin_by_id(skin_id: String) -> void:
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, skin_id)
	_play_anim("idle", true)


func _on_input_reset_requested(_reason: String) -> void:
	clear_all_inputs()


func clear_all_inputs() -> void:
	_move_stack.clear()
	_jump_buffer_timer = 0.0
	_buffered_attack = ""
	_buffered_attack_timer = 0.0
	_buffered_mouse_facing = 0
	_is_blocking = false
	_parry_window_timer = 0.0
	_parry_stance_timer = 0.0
	_parry_recover_timer = 0.0
	_is_plunging = false
	if sprite != null:
		sprite.position = _sprite_base_pos
		sprite.rotation = 0.0
	if _is_attacking:
		_finish_attack()
	if _is_dashing:
		_is_dashing = false
		_dash_timer = 0.0
	velocity.x = 0.0


func set_facing(dir: int) -> void:
	facing = 1 if dir >= 0 else -1
	sprite.flip_h = (facing < 0)
	_sync_hitbox_transform()


func _sync_hitbox_transform() -> void:
	var offset_x: float = float(_attack_data.get("hitbox_offset_x", 26.0))
	var offset_y: float = float(_attack_data.get("hitbox_offset_y", -18.0))
	attack_hitbox.position = Vector2(offset_x * facing, offset_y)
	var size_arr: Array = _attack_data.get("hitbox_size", [42.0, 42.0])
	if attack_shape.shape is RectangleShape2D and size_arr.size() >= 2:
		(attack_shape.shape as RectangleShape2D).size = Vector2(float(size_arr[0]), float(size_arr[1]))


func _input(event: InputEvent) -> void:
	if _is_dead or not controls_enabled or not combat_enabled or SceneRouter.is_transitioning or get_tree().paused:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if not mb.pressed:
			return
		var hovered: Control = get_viewport().gui_get_hovered_control()
		if hovered != null and (hovered is BaseButton or hovered is HSlider or hovered is LineEdit):
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var mouse_dir: int = 1 if get_global_mouse_position().x >= global_position.x else -1
			_queue_attack("light", mouse_dir)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			var mouse_dir2: int = 1 if get_global_mouse_position().x >= global_position.x else -1
			_queue_attack("heavy", mouse_dir2)


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or not controls_enabled or SceneRouter.is_transitioning:
		return

	if event.is_action_pressed("move_left") and not event.is_echo():
		_push_move(-1)
	elif event.is_action_released("move_left"):
		_erase_move(-1)

	if event.is_action_pressed("move_right") and not event.is_echo():
		_push_move(1)
	elif event.is_action_released("move_right"):
		_erase_move(1)

	if event.is_action_pressed("jump") and not event.is_echo():
		_jump_buffer_timer = JUMP_BUFFER_TIME
	elif event.is_action_released("jump"):
		if velocity.y < -95.0:
			velocity.y *= 0.52

	if event.is_action_pressed("dash") and not event.is_echo():
		_try_start_dash()

	if combat_enabled and event.is_action_pressed("parry") and not event.is_echo():
		start_parry()
	elif event.is_action_released("parry"):
		_is_blocking = false

	if combat_enabled and event.is_action_pressed("execute") and not event.is_echo():
		try_execute_nearby()

	if event.is_action_pressed("use_gourd") and not event.is_echo():
		try_use_gourd()

	if combat_enabled and not (event is InputEventMouseButton):
		if event.is_action_pressed("light_attack") and not event.is_echo():
			_queue_attack("light", 0)
		elif event.is_action_pressed("heavy_attack") and not event.is_echo():
			_queue_attack("heavy", 0)
		elif event.is_action_pressed("active_skill_1") and not event.is_echo():
			try_cast_active_skill(0)
		elif event.is_action_pressed("active_skill_2") and not event.is_echo():
			try_cast_active_skill(1)
		elif event.is_action_pressed("active_skill_3") and not event.is_echo():
			try_cast_active_skill(2)
		elif event.is_action_pressed("active_skill_4") and not event.is_echo():
			try_cast_active_skill(3)


func start_parry() -> bool:
	if _is_dead or not combat_enabled or _hurt_timer > 0.0:
		return false
	if not GameState.consume_stamina(PARRY_STAMINA_COST):
		show_micro_hint("体力不足 · 无法架刀", 1.0)
		return false
	if _is_attacking:
		_finish_attack()
	_parry_window_timer = PARRY_WINDOW * GameState.get_difficulty_mult("parry_window_mult", 1.0)
	_is_blocking = true
	_parry_flash_timer = 0.20
	_parry_stance_timer = PARRY_STANCE_TIME
	_parry_recover_timer = 0.0
	# 架刀残影：身体微沉后倾 + 刀身横架张力（不是原地站桩）
	_spawn_parry_ghost(Vector2(-facing * 5.0, 1.0), 0.32)
	_spawn_parry_ghost(Vector2(-facing * 10.0, 2.2), 0.20)
	AudioManager.play_sfx("swing_light", 0.05, -3.0)
	queue_redraw()
	return true


func try_use_gourd() -> int:
	if _is_dead or not controls_enabled:
		return 0
	if GameState.gourd_charges <= 0:
		show_micro_hint("灯油葫芦已空 · 回引魂灯休整补充", 1.4)
		return 0
	var healed: int = GameState.use_gourd()
	if healed <= 0:
		show_micro_hint("气血已满 · 无需饮用灯油", 1.1)
		return 0
	_gourd_flash_timer = 0.42
	_play_anim("attack2", true)
	AudioManager.play_sfx("ui_equip", 0.05, 0.7)
	AudioManager.play_sfx("swing_charge", 0.04, 0.3)
	show_micro_hint("饮灯油葫芦 · 气血 +%d（余 %d/%d）" % [healed, GameState.gourd_charges, GameState.gourd_max_charges], 1.5)
	var parent_node: Node = get_parent()
	if parent_node != null:
		var vfx: InkSkillVfx = InkSkillVfx.new()
		vfx.global_position = global_position + Vector2(0.0, -22.0)
		vfx.setup("ward_shield", facing, "#d49b4b", "#ffe1a6")
		parent_node.add_child(vfx)
	queue_redraw()
	return healed


func _spawn_parry_ghost(offset: Vector2, alpha: float) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null or sprite.sprite_frames == null:
		return
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.global_position = sprite.global_position + offset
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.rotation = sprite.rotation + deg_to_rad(6.0 * float(facing) * (alpha / 0.32))
	ghost.modulate = Color(0.92, 0.80, 0.52, alpha)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ghost.material = mat
	parent_node.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
	tw.tween_callback(ghost.queue_free)


func find_executable_enemy() -> Node2D:
	var best: Node2D = null
	var best_dist: float = EXECUTE_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D):
			continue
		if node.has_method("is_executable") and bool(node.call("is_executable")):
			var d: float = global_position.distance_to((node as Node2D).global_position)
			if d <= best_dist:
				best_dist = d
				best = node as Node2D
	return best


func try_execute_nearby() -> bool:
	if _is_dead or not combat_enabled:
		return false
	var target: Node2D = find_executable_enemy()
	if target == null:
		return false
	if _is_attacking:
		_finish_attack()
	set_facing(1 if target.global_position.x >= global_position.x else -1)
	global_position.x = lerpf(global_position.x, target.global_position.x - float(facing) * 24.0, 0.65)
	_play_anim("attack2", true)

	# 触发全屏宣纸黑墨定格 + 巨型书法横斩 + 朱砂落款印章「一笔绝墨」
	var overlay: Node = get_node_or_null("/root/InkExecutionOverlay")
	if overlay != null:
		overlay.call("play_execution_cinematic")
	GameState.refill_stamina()
	GameState.add_ink_intent(35.0)
	if target.has_method("receive_execution"):
		target.call("receive_execution", facing)
	elif target.has_method("take_hit"):
		target.call("take_hit", 99999, Vector2(facing * 260.0, -80.0), true, facing)
	MasterySystem.add_mastery_to_equipped(4)
	executed_target.emit(target)
	return true


func _push_move(dir: int) -> void:
	_move_stack.erase(dir)
	_move_stack.append(dir)


func _erase_move(dir: int) -> void:
	_move_stack.erase(dir)


func _get_move_axis() -> int:
	if not controls_enabled or SceneRouter.is_transitioning:
		return 0
	var left_held: bool = Input.is_action_pressed("move_left")
	var right_held: bool = Input.is_action_pressed("move_right")
	if not left_held:
		_move_stack.erase(-1)
	elif not _move_stack.has(-1):
		_move_stack.append(-1)
	if not right_held:
		_move_stack.erase(1)
	elif not _move_stack.has(1):
		_move_stack.append(1)

	if _move_stack.is_empty():
		return 0
	return _move_stack[_move_stack.size() - 1]


func _queue_attack(kind: String, mouse_facing: int) -> void:
	_buffered_attack = kind
	_buffered_attack_timer = ATTACK_BUFFER_TIME
	_buffered_mouse_facing = mouse_facing
	if not _is_attacking and _hurt_timer <= 0.0 and not _is_dashing:
		_consume_buffered_attack()


func _consume_buffered_attack() -> void:
	if _buffered_attack.is_empty():
		return
	var kind: String = _buffered_attack
	var mouse_dir: int = _buffered_mouse_facing
	_buffered_attack = ""
	_buffered_attack_timer = 0.0
	_buffered_mouse_facing = 0

	if mouse_dir != 0:
		set_facing(mouse_dir)
	else:
		var axis: int = _get_move_axis()
		if axis != 0:
			set_facing(axis)

	var attack_key: String = "heavy"
	if kind == "light":
		if not is_on_floor():
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				attack_key = "plunge"
				_is_plunging = true
				velocity.y = 335.0
			else:
				_air_combo_step = (_air_combo_step % 2) + 1
				attack_key = "air_%d" % _air_combo_step
				velocity.y = minf(velocity.y, -75.0)
		else:
			_combo_step = (_combo_step % 4) + 1
			attack_key = "light_%d" % _combo_step
	else:
		_combo_step = 0
		# 重击消耗少量体力（体力不足时自动降为无耗轻击维持流畅，不卡手）
		var heavy_def: Dictionary = DataLoader.get_attack("heavy")
		var stam_cost: float = float(heavy_def.get("stamina_cost", 22.0))
		if GameState.stamina >= stam_cost:
			GameState.consume_stamina(stam_cost)
			attack_key = "heavy"
		else:
			attack_key = "light_1"

	var data: Dictionary = DataLoader.get_attack(attack_key)
	if data.is_empty():
		return
	_is_attacking = true
	_attack_id = attack_key
	_attack_data = data
	_attack_elapsed = 0.0
	_heavy_upgraded_charge = false
	var base_dur: float = 0.34 if attack_key == "heavy" else (0.31 if attack_key == "light_4" else (0.28 if attack_key == "light_3" else 0.25))
	var atk_spd: float = maxf(0.5, float(GameState.computed_stats.get("attack_speed", 1.0)))
	_attack_duration = base_dur * clampf(1.0 / atk_spd, 0.72, 1.15)
	_attack_hit_active = false
	_attack_vfx_spawned = false
	_combo_window_timer = COMBO_RESET_TIME
	_hit_targets.clear()
	_sync_hitbox_transform()

	var lunge: float = float(data.get("lunge_speed", 75.0))
	if not _is_plunging:
		velocity.x = facing * lunge
	AudioManager.play_sfx(str(data.get("sfx_pool", "swing_light")), 0.07)
	_play_anim(str(data.get("animation", "attack1")), true)
	attacked.emit(_attack_id, facing)


func _try_start_dash() -> void:
	if _is_dashing or _hurt_timer > 0.0:
		return
	var bonus_air_dash: bool = (not is_on_floor()) and GameState.has_mechanic("air_dash") and (not _air_dash_used)
	if _dash_cooldown_timer > 0.0 and not bonus_air_dash:
		return
	if not GameState.consume_stamina(DASH_STAMINA_COST):
		return
	if bonus_air_dash and _dash_cooldown_timer > 0.0:
		_air_dash_used = true
	if _is_attacking:
		_finish_attack()
	var axis: int = _get_move_axis()
	if axis != 0:
		set_facing(axis)
	_is_dashing = true
	_perfect_dodge_used_this_dash = false
	_dash_timer = DASH_DURATION
	_dash_cooldown_timer = DASH_COOLDOWN
	_dash_ghost_timer = 0.0
	_dash_crit_timer = 2.0
	velocity = Vector2(facing * DASH_SPEED, 0.0)
	AudioManager.play_sfx("dash_whoosh", 0.06)
	_spawn_dash_ghost()


func _spawn_dash_ghost() -> void:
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
	ghost.modulate = Color(0.45, 0.68, 0.74, 0.58)
	parent_node.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.18)
	tw.tween_callback(ghost.queue_free)


func _physics_process(delta: float) -> void:
	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
	if _dash_crit_timer > 0.0:
		_dash_crit_timer = maxf(0.0, _dash_crit_timer - delta)
	if _parry_window_timer > 0.0:
		_parry_window_timer = maxf(0.0, _parry_window_timer - delta)
	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
	if _parry_stance_timer > 0.0:
		_parry_stance_timer = maxf(0.0, _parry_stance_timer - delta)
	if _parry_recover_timer > 0.0:
		_parry_recover_timer = maxf(0.0, _parry_recover_timer - delta)
	_update_parry_pose()
	if _levelup_burst_timer > 0.0:
		_levelup_burst_timer = maxf(0.0, _levelup_burst_timer - delta)
	if _gourd_flash_timer > 0.0:
		_gourd_flash_timer = maxf(0.0, _gourd_flash_timer - delta)
	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	if _buffered_attack_timer > 0.0:
		_buffered_attack_timer = maxf(0.0, _buffered_attack_timer - delta)
		if _buffered_attack_timer <= 0.0:
			_buffered_attack = ""
			_buffered_mouse_facing = 0
	if _combo_window_timer > 0.0 and not _is_attacking:
		_combo_window_timer = maxf(0.0, _combo_window_timer - delta)
		if _combo_window_timer <= 0.0:
			_combo_step = 0
	if _invuln_timer > 0.0:
		_invuln_timer = maxf(0.0, _invuln_timer - delta)
		sprite.modulate.a = 0.45 if (int(_invuln_timer * 22.0) % 2 == 0) else 1.0
	else:
		sprite.modulate.a = 1.0

	if is_on_floor():
		if not _was_on_floor:
			AudioManager.play_sfx("land_stone", 0.06, -2.5)
			if _is_plunging:
				_is_plunging = false
				_spawn_skill_vfx("shockwave_slam", {"color_hex": "#7f8f96", "accent_hex": "#e8c47a"}, global_position)
				GameState.trigger_screen_shake(4.8, Vector2(0.0, 1.0))
		_coyote_timer = COYOTE_TIME
		_air_jumps_left = 1 if GameState.has_mechanic("double_jump") else 0
		_air_dash_used = false
		_air_combo_step = 0
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_on_floor = is_on_floor()

	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		queue_redraw()
		return

	if _is_dashing:
		_dash_timer -= delta
		_dash_ghost_timer -= delta
		if _dash_ghost_timer <= 0.0:
			_dash_ghost_timer = 0.045
			_spawn_dash_ghost()
		velocity.y = 0.0
		move_and_slide()
		if _dash_timer <= 0.0:
			_is_dashing = false
			velocity.x *= 0.45
		queue_redraw()
		return

	if _is_attacking:
		_step_attack(delta)
		if _is_plunging:
			velocity.y = maxf(velocity.y, 335.0)
			velocity.x = move_toward(velocity.x, 0.0, 220.0 * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			velocity.y += GRAVITY * delta
		move_and_slide()
		queue_redraw()
		return

	# 常规移动 + 跳跃
	var axis: int = _get_move_axis()
	var effective_move_speed: float = MOVE_SPEED * clampf(float(GameState.computed_stats.get("move_speed", 1.0)), 0.75, 1.55)
	if _is_blocking:
		effective_move_speed *= 0.42
	elif _parry_stance_timer > 0.0:
		effective_move_speed *= 0.50
	elif _parry_recover_timer > 0.0:
		effective_move_speed *= 0.55
	if axis != 0:
		set_facing(axis)
		velocity.x = move_toward(velocity.x, float(axis) * effective_move_speed, 1100.0 * delta)
		if is_on_floor():
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = 0.27
				AudioManager.play_sfx("step_stone", 0.08, -4.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		_step_timer = 0.06

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			position.y += 2.5
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
		else:
			velocity.y = JUMP_VELOCITY
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
			AudioManager.play_sfx("jump_cloth", 0.06, -2.0)
	elif _jump_buffer_timer > 0.0 and not is_on_floor() and _air_jumps_left > 0:
		_air_jumps_left -= 1
		velocity.y = JUMP_VELOCITY * 0.92
		_jump_buffer_timer = 0.0
		AudioManager.play_sfx("jump_cloth", 0.08, -1.5)
		_spawn_dash_ghost()

	velocity.y += GRAVITY * delta
	move_and_slide()
	_update_locomotion_animation()
	queue_redraw()

	if not _buffered_attack.is_empty() and combat_enabled:
		_consume_buffered_attack()


func _update_parry_pose() -> void:
	if sprite == null:
		return
	if _parry_stance_timer > 0.0:
		var k: float = sin(clampf(_parry_stance_timer / PARRY_STANCE_TIME, 0.0, 1.0) * PI)
		# 身体微沉 + 后倾蓄张力 + 刀身横架反光
		sprite.position = _sprite_base_pos + Vector2(-float(facing) * 2.0 * k, 2.4 * k)
		sprite.rotation = deg_to_rad(-8.0 * k * float(facing))
	elif _parry_recover_timer > 0.0:
		var r: float = clampf(_parry_recover_timer / PARRY_RECOVER_TIME, 0.0, 1.0)
		sprite.position = _sprite_base_pos + Vector2(float(facing) * 1.5 * r, 1.2 * r)
		sprite.rotation = deg_to_rad(4.0 * r * float(facing))
	else:
		sprite.position = _sprite_base_pos
		sprite.rotation = 0.0


func _draw() -> void:
	# 琥珀·引魂障魂盾激活护环
	if GameState.shield_hp > 0:
		var pulse: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.006)
		draw_arc(Vector2(0.0, -24.0), 19.0, 0.0, TAU, 28, Color(0.94, 0.74, 0.38, 0.65 * pulse), 1.6)
		draw_circle(Vector2(0.0, -24.0), 18.0, Color(0.84, 0.63, 0.30, 0.11 * pulse))

	# 格挡 / 弹反：横向架刀刀身反光 + 张力弧盾 + 残影闪光
	if _parry_window_timer > 0.0 or _is_blocking or _parry_flash_timer > 0.0 or _parry_stance_timer > 0.0:
		var stance_k: float = clampf(_parry_stance_timer / PARRY_STANCE_TIME, 0.0, 1.0)
		if _parry_stance_timer > 0.0:
			stance_k = sin(stance_k * PI)
		var pcol: Color = Color(0.98, 0.86, 0.52, 0.90) if _parry_window_timer > 0.0 else Color(0.70, 0.82, 0.86, 0.78)
		var f: float = float(facing)
		var lift: float = 4.0 * stance_k
		var hilt: Vector2 = Vector2(f * 6.0, -20.0 - lift + 2.0 * stance_k)
		var tip: Vector2 = Vector2(f * 34.0, -30.0 - lift)
		# 横架刀身（冷钢亮面 + 宣纸高光刃线）
		draw_line(hilt, tip, Color(0.14, 0.17, 0.20, 0.96), 4.2)
		draw_line(hilt + Vector2(0.0, -1.0), tip + Vector2(0.0, -1.0), Color(0.90, 0.94, 0.95, 0.96), 1.8)
		draw_line(hilt.lerp(tip, 0.28), tip, Color(pcol.r, pcol.g, pcol.b, 0.95), 1.2)
		# 护手
		draw_line(Vector2(f * 7.0, -26.0 - lift), Vector2(f * 7.0, -15.0 - lift), Color(0.88, 0.68, 0.34, 0.96), 2.0)
		# 刀尖星芒反光
		if _parry_stance_timer > 0.0 or _parry_flash_timer > 0.0:
			var gs: float = 7.0 * (0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.03))
			draw_line(tip + Vector2(-gs, 0.0), tip + Vector2(gs, 0.0), Color(1.0, 0.95, 0.78, 0.96), 1.6)
			draw_line(tip + Vector2(0.0, -gs), tip + Vector2(0.0, gs), Color(1.0, 0.95, 0.78, 0.96), 1.6)
		draw_circle(tip, 3.4, Color(1.0, 0.92, 0.72, 0.55 * maxf(0.4, stance_k + _parry_flash_timer * 4.0)))

		var arc_center: Vector2 = Vector2(float(facing) * 14.0, -24.0)
		var start_a: float = -PI * 0.42 if facing > 0 else PI * 0.58
		var end_a: float = PI * 0.42 if facing > 0 else PI * 1.42
		draw_arc(arc_center, 18.0, start_a, end_a, 18, pcol, 2.4 if _parry_window_timer > 0.0 else 1.5)

	# 饮灯油葫芦：暖琥珀生命回复环
	if _gourd_flash_timer > 0.0:
		var gp: float = 1.0 - (_gourd_flash_timer / 0.42)
		var gr: float = lerpf(8.0, 34.0, gp)
		var ga: float = 1.0 - gp
		draw_arc(Vector2(0.0, -24.0), gr, 0.0, TAU, 28, Color(1.0, 0.80, 0.44, 0.85 * ga), 2.2)
		draw_arc(Vector2(0.0, -24.0), gr * 0.62, 0.0, TAU, 22, Color(0.72, 0.92, 0.62, 0.72 * ga), 1.6)

	# 升级水墨炸开光环
	if _levelup_burst_timer > 0.0:
		var p: float = 1.0 - (_levelup_burst_timer / 0.65)
		var r: float = lerpf(12.0, 68.0, pow(p, 0.55))
		var fade: float = 1.0 - p
		draw_arc(Vector2(0.0, -24.0), r, 0.0, TAU, 36, Color(0.96, 0.82, 0.48, 0.92 * fade), 2.8)
		draw_arc(Vector2(0.0, -24.0), r * 0.72, 0.0, TAU, 28, Color(0.08, 0.10, 0.12, 0.75 * fade), 4.0)
		draw_arc(Vector2(0.0, -24.0), r * 0.46, 0.0, TAU, 24, Color(0.86, 0.28, 0.22, 0.70 * fade), 2.2)


func try_cast_active_skill(slot_index: int) -> bool:
	if _is_dead or not controls_enabled or not combat_enabled or _hurt_timer > 0.0:
		return false
	var ask: Node = get_node_or_null("/root/ActiveSkillSystem")
	if ask == null:
		return false
	var skill_def: Dictionary = ask.call("consume_cooldown_for_slot", slot_index) as Dictionary
	if skill_def.is_empty():
		var check: Dictionary = ask.call("can_cast_slot", slot_index) as Dictionary
		if str(check.get("reason", "")).contains("墨意"):
			show_micro_hint(str(check.get("reason", "")), 1.2)
		return false
	if _is_attacking:
		_finish_attack()

	var axis: int = _get_move_axis()
	if axis != 0:
		set_facing(axis)

	var behavior: String = str(skill_def.get("behavior_type", "shockwave_slam"))
	var st: Dictionary = GameState.computed_stats
	var atk_bonus: int = int(st.get("attack", 0))
	var base_dmg: int = int(round(float(skill_def.get("flat_damage", 40)) + float(atk_bonus) * float(skill_def.get("attack_scaling", 1.0))))
	var crit_ch: float = clampf(0.20 + float(st.get("crit_chance", 0.0)) + float(skill_def.get("crit_bonus", 0.0)), 0.0, 0.95)
	var crit_m: float = 1.65 + float(st.get("crit_damage", 0.0))
	var anim_name: String = str(skill_def.get("animation", "attack2"))
	if anim_name != "idle":
		_play_anim(anim_name, true)
	AudioManager.play_sfx(str(skill_def.get("sfx_pool", "swing_heavy")), 0.06)

	var parent_node: Node = get_parent()
	match behavior:
		"projectile_wave":
			if parent_node != null:
				var proj: InkSkillProjectile = InkSkillProjectile.new()
				proj.setup(skill_def, facing, global_position + Vector2(facing * 18.0, -24.0), base_dmg, crit_ch, crit_m)
				parent_node.add_child(proj)
			GameState.trigger_screen_shake(float(skill_def.get("shake_px", 3.6)), Vector2(facing, 0.0))

		"ward_shield":
			var shield_amt: int = int(round(float(skill_def.get("shield_flat", 35)) + float(GameState.max_hp) * float(skill_def.get("shield_hp_ratio", 0.2))))
			var counter_poise: float = float(skill_def.get("counter_poise", 55.0))
			GameState.grant_shield(shield_amt, float(skill_def.get("shield_duration", 10.0)), counter_poise)
			var heal_amt: int = int(skill_def.get("heal_flat", 18))
			if heal_amt > 0:
				GameState.heal_player(heal_amt)
			_spawn_skill_vfx(behavior, skill_def, global_position)
			GameState.toast_requested.emit("%s · 魂盾 +%d · 受击反震破韧" % [str(skill_def.get("name", "引魂障")), shield_amt])

		"dash_flurry":
			var dash_dist: float = float(skill_def.get("dash_distance", 96.0))
			var start_pos: Vector2 = global_position
			_spawn_dash_ghost()
			velocity.x = float(facing) * (dash_dist * 3.2)
			move_and_slide()
			_spawn_dash_ghost()
			_spawn_skill_vfx(behavior, skill_def, start_pos)
			var hits: int = maxi(1, int(skill_def.get("hit_count", 3)))
			var range_x: float = float(skill_def.get("range_x", 108.0))
			var range_y: float = float(skill_def.get("range_y", 54.0))
			for _h in range(hits):
				_apply_skill_aoe_damage(start_pos, range_x, range_y, base_dmg, crit_ch, crit_m, skill_def, 0.0)

		"shockwave_slam":
			_spawn_skill_vfx(behavior, skill_def, global_position)
			var range_x2: float = float(skill_def.get("range_x", 108.0))
			var range_y2: float = float(skill_def.get("range_y", 64.0))
			_apply_skill_aoe_damage(global_position, range_x2, range_y2, base_dmg, crit_ch, crit_m, skill_def, float(skill_def.get("stagger_sec", 0.75)))
			GameState.trigger_screen_shake(float(skill_def.get("shake_px", 6.5)), Vector2(facing, 0.4))

		"execute_verdict":
			_spawn_skill_vfx(behavior, skill_def, global_position)
			var range_x3: float = float(skill_def.get("range_x", 96.0))
			var range_y3: float = float(skill_def.get("range_y", 64.0))
			_apply_skill_aoe_damage(global_position, range_x3, range_y3, base_dmg, crit_ch, crit_m, skill_def, 0.35)
			GameState.trigger_screen_shake(float(skill_def.get("shake_px", 6.8)), Vector2(facing, -0.3))

	active_skill_used.emit(str(skill_def.get("id", "")), behavior)
	return true


func _spawn_skill_vfx(behavior: String, skill_def: Dictionary, pos: Vector2) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var vfx: InkSkillVfx = InkSkillVfx.new()
	vfx.global_position = pos
	vfx.setup(behavior, facing, str(skill_def.get("color_hex", "#d49b4b")), str(skill_def.get("accent_hex", "#ffdf99")))
	parent_node.add_child(vfx)


func _apply_skill_aoe_damage(origin: Vector2, range_x: float, range_y: float, base_dmg: int, crit_ch: float, crit_m: float, skill_def: Dictionary, stagger_sec: float) -> int:
	var hit_any: int = 0
	var exec_thresh: float = float(GameState.computed_stats.get("execute_threshold", 0.0)) + float(skill_def.get("execute_bonus", 0.0))
	var poise_dmg: float = float(skill_def.get("poise_damage", 35.0))
	var bypass_shield: bool = bool(skill_def.get("bypass_shield", false))
	var kb: Vector2 = Vector2(float(skill_def.get("knockback_x", 180.0)) * facing, float(skill_def.get("knockback_y", -60.0)))
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D):
			continue
		var enemy: Node2D = node as Node2D
		var dx: float = (enemy.global_position.x - origin.x) * float(facing)
		var dy: float = absf(enemy.global_position.y - origin.y)
		if dx < -22.0 or dx > range_x or dy > range_y:
			continue
		if not enemy.has_method("take_hit"):
			continue
		var is_crit: bool = _rng.randf() < crit_ch
		var dmg: int = int(round(float(base_dmg) * crit_m)) if is_crit else base_dmg
		var triggered_exec: bool = false
		if OS.is_debug_build() and GameState.debug_one_hit_kill:
			dmg = maxi(dmg, int(enemy.get("current_hp")) + 999)
			triggered_exec = true
		elif exec_thresh > 0.0 and enemy.has_method("get_hp_ratio"):
			var ratio: float = float(enemy.call("get_hp_ratio"))
			if ratio > 0.0 and ratio <= exec_thresh:
				dmg = maxi(dmg, int(enemy.get("current_hp")) + 99)
				triggered_exec = true
		if bypass_shield and enemy.has_method("break_shield"):
			enemy.call("break_shield")
		var accepted: bool = bool(enemy.call("take_hit", dmg, kb, is_crit or triggered_exec, facing))
		if not accepted:
			continue
		hit_any += 1
		if enemy.has_method("take_poise_damage"):
			enemy.call("take_poise_damage", poise_dmg)
		if stagger_sec > 0.0 and enemy.has_method("apply_poise_stagger"):
			enemy.call("apply_poise_stagger", stagger_sec)
		MasterySystem.add_mastery_to_equipped(1)
		var parent_node: Node = get_parent()
		if parent_node != null:
			var burst: InkSplatterBurst = InkSplatterBurst.new()
			burst.global_position = enemy.global_position + Vector2(0.0, -24.0)
			burst.setup(dmg, is_crit or triggered_exec, facing)
			parent_node.add_child(burst)
	# 技能也可顺手劈碎可破坏木栅栏/裂墙
	_check_destructibles_in_box(origin, range_x, range_y)
	if hit_any > 0:
		GameState.trigger_hitstop(int(skill_def.get("hitstop_ms", 65)))
	return hit_any


func _step_attack(delta: float) -> void:
	_attack_elapsed += delta
	# 长按重击键超过 0.10s 自动蓄力升级为 heavy_charged（裂岳蓄力重斩）
	if _attack_id == "heavy" and not _heavy_upgraded_charge and _attack_elapsed >= 0.075 and _attack_elapsed < 0.14 and Input.is_action_pressed("heavy_attack"):
		var chg: Dictionary = DataLoader.get_attack("heavy_charged")
		if not chg.is_empty():
			_heavy_upgraded_charge = true
			_attack_id = "heavy_charged"
			_attack_data = chg
			_attack_duration = 0.42
			_sync_hitbox_transform()
			AudioManager.play_sfx("swing_charge", 0.05)

	var active_start: float = 0.09 if (_attack_id == "heavy" or _attack_id == "heavy_charged") else 0.055
	var active_end: float = 0.24 if (_attack_id == "heavy" or _attack_id == "heavy_charged") else 0.17

	if _attack_elapsed >= active_start and not _attack_vfx_spawned:
		_attack_vfx_spawned = true
		_spawn_slash_arc(_attack_id == "heavy_charged")

	if _attack_elapsed >= active_start and _attack_elapsed <= active_end:
		if not _attack_hit_active:
			_attack_hit_active = true
			attack_hitbox.monitoring = true
		_check_attack_hits()
	elif _attack_hit_active:
		_attack_hit_active = false
		attack_hitbox.monitoring = false

	if _attack_elapsed >= active_end + 0.035 and not _buffered_attack.is_empty():
		_finish_attack()
		_consume_buffered_attack()
		return

	if _attack_elapsed >= _attack_duration:
		_finish_attack()


func _finish_attack() -> void:
	_is_attacking = false
	_attack_hit_active = false
	_is_plunging = false
	attack_hitbox.monitoring = false
	_hit_targets.clear()


func _spawn_slash_arc(is_crit: bool) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var arc: InkSlashArc = InkSlashArc.new()
	arc.global_position = global_position + Vector2(facing * 12.0, -24.0)
	var is_heavy_move: bool = (_attack_id == "heavy" or _attack_id == "heavy_charged" or _attack_id == "light_4" or _attack_id == "plunge")
	arc.setup(facing, str(_attack_data.get("arc_style", "slash_down")), is_heavy_move, is_crit)
	parent_node.add_child(arc)


func _check_attack_hits() -> void:
	var bodies: Array[Node2D] = attack_hitbox.get_overlapping_bodies()
	for body in bodies:
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		if body.is_in_group("destructibles") and body.has_method("hit_by_player"):
			_hit_targets[bid] = true
			body.call("hit_by_player", facing, _attack_id == "heavy" or _attack_id == "heavy_charged")
			continue
		if not body.is_in_group("enemies"):
			continue
		_hit_targets[bid] = true
		_apply_attack_to_enemy(body)

	# 兜底检测 Area2D 类可破坏物（陶罐/栅栏/裂墙）
	for area in attack_hitbox.get_overlapping_areas():
		var aid: int = area.get_instance_id()
		if _hit_targets.has(aid):
			continue
		if area.is_in_group("destructibles") and area.has_method("hit_by_player"):
			_hit_targets[aid] = true
			area.call("hit_by_player", facing, _attack_id == "heavy" or _attack_id == "heavy_charged")

	# 距离盒保底检测（避免贴墙静止时 Area2D 首帧未刷新导致漏判 StaticBody2D 裂墙）
	var hsz: Array = _attack_data.get("hitbox_size", [42.0, 42.0])
	var reach_x: float = float(_attack_data.get("hitbox_offset_x", 26.0)) + (float(hsz[0]) * 0.5 if hsz.size() >= 1 else 21.0) + 12.0
	var reach_y: float = (float(hsz[1]) if hsz.size() >= 2 else 42.0) + 18.0
	_check_destructibles_in_box(global_position, reach_x, reach_y)


func _check_destructibles_in_box(origin: Vector2, range_x: float, range_y: float) -> void:
	for node in get_tree().get_nodes_in_group("destructibles"):
		if not (node is Node2D):
			continue
		var n2d: Node2D = node as Node2D
		var dx: float = (n2d.global_position.x - origin.x) * float(facing)
		var dy: float = absf(n2d.global_position.y - origin.y)
		if dx >= -20.0 and dx <= range_x and dy <= range_y and n2d.has_method("hit_by_player"):
			n2d.call("hit_by_player", facing, true)


func _apply_attack_to_enemy(enemy: Node2D) -> void:
	if not enemy.has_method("take_hit"):
		return
	var st: Dictionary = GameState.computed_stats
	var atk_pct_mult: float = 1.0 + maxf(0.0, float(st.get("attack_pct", 0.0)))
	var is_heavy_atk: bool = (_attack_id == "heavy" or _attack_id == "heavy_charged" or _attack_id == "plunge")
	var heavy_mult: float = (1.0 + maxf(0.0, float(st.get("heavy_bonus_dmg", 0.0)))) if is_heavy_atk else 1.0
	var base_damage: int = int(round(float(int(_attack_data.get("damage", 24)) + int(st.get("attack", 0))) * atk_pct_mult * heavy_mult))
	var dash_crit: float = float(st.get("dash_crit_bonus", 0.0)) if _dash_crit_timer > 0.0 else 0.0
	var crit_chance: float = clampf(float(_attack_data.get("crit_chance", 0.2)) + float(st.get("crit_chance", 0.0)) + dash_crit, 0.0, 0.95)
	var crit_mult: float = float(_attack_data.get("crit_mult", 1.65)) + float(st.get("crit_damage", 0.0))
	var is_crit: bool = _rng.randf() < crit_chance
	var final_damage: int = int(round(float(base_damage) * crit_mult)) if is_crit else base_damage
	var triggered_execute: bool = false
	var exec_thresh: float = float(st.get("execute_threshold", 0.0))
	if exec_thresh > 0.0 and (is_heavy_atk or is_crit) and enemy.has_method("get_hp_ratio"):
		var hp_ratio: float = float(enemy.call("get_hp_ratio"))
		if hp_ratio > 0.0 and hp_ratio <= exec_thresh:
			final_damage = maxi(final_damage, int(enemy.get("current_hp")) + 99)
			triggered_execute = true
	if OS.is_debug_build() and GameState.debug_one_hit_kill:
		final_damage = maxi(final_damage, int(enemy.get("current_hp")) + 999)
		triggered_execute = true
	if is_heavy_atk and enemy.has_method("break_shield"):
		enemy.call("break_shield")

	var kb: Vector2 = Vector2(
		float(_attack_data.get("knockback_x", 120.0)) * facing,
		float(_attack_data.get("knockback_y", -40.0)),
	)
	var accepted: bool = bool(enemy.call("take_hit", final_damage, kb, is_crit or triggered_execute, facing))
	if not accepted:
		return

	var poise_dmg: float = float(_attack_data.get("poise_damage", 20.0)) * (1.35 if is_crit else 1.0)
	if enemy.has_method("take_poise_damage"):
		enemy.call("take_poise_damage", poise_dmg)
	GameState.add_ink_intent(10.0 if is_heavy_atk else 7.0)
	MasterySystem.add_mastery_to_equipped(1)

	var is_heavy_hit: bool = (is_heavy_atk or _attack_id == "light_4" or _attack_id == "light_3" or is_crit or triggered_execute)
	if triggered_execute:
		AudioManager.play_sfx("execute_ink", 0.05)
	else:
		AudioManager.play_sfx("hit_crit_metal" if is_crit else "hit_flesh", 0.06)
	var hitstop_ms: int = clampi(int(_attack_data.get("hitstop_ms", 44)), 40, 72) if not is_heavy_hit else 68
	GameState.trigger_hitstop(hitstop_ms)
	var shake_px: float = float(_attack_data.get("shake_px", 2.6)) * (1.35 if is_crit else 1.0)
	GameState.trigger_screen_shake(shake_px, Vector2(facing, -0.25))

	var parent_node: Node = get_parent()
	if parent_node != null:
		var burst: InkSplatterBurst = InkSplatterBurst.new()
		burst.global_position = enemy.global_position + Vector2(0.0, -24.0)
		burst.setup(final_damage, is_crit, facing)
		parent_node.add_child(burst)
		if is_crit:
			_spawn_slash_arc(true)


func take_hit(damage: int, from_x: float, attacker: Node = null, is_red_glint: bool = false) -> bool:
	if OS.is_debug_build() and GameState.debug_god_mode:
		return false
	if _is_dead:
		return false

	# 1. 完美弹反（F/C 弹反窗口内命中）：回满体力 + 0.15s 慢动作 + 金属鸣响 + 猛涨墨意 + 高额破韧
	if _parry_window_timer > 0.0:
		_trigger_perfect_deflect("parry", attacker, 180.0 if is_red_glint else 150.0)
		return false

	# 2. 完美闪避（冲刺无敌帧穿招）：回满体力 + 0.15s 慢动作 + 猛涨墨意 + 破韧
	if _is_dashing:
		if not _perfect_dodge_used_this_dash:
			_perfect_dodge_used_this_dash = true
			_trigger_perfect_deflect("dodge", attacker, 45.0 if is_red_glint else 32.0)
		return false

	if _invuln_timer > 0.0:
		return false

	# 3. 常规举剑格挡（红光重招不可普通格挡，必须弹反或闪避）
	if _is_blocking and not is_red_glint and GameState.consume_stamina(16.0):
		var chip: int = maxi(1, int(round(float(damage) * 0.25)))
		GameState.damage_player(chip)
		_is_blocking = false
		_parry_recover_timer = PARRY_RECOVER_TIME
		AudioManager.play_sfx("hit_crit_metal", 0.08, -2.5)
		GameState.trigger_screen_shake(2.6, Vector2(1 if global_position.x >= from_x else -1, 0.0))
		return true

	# 4. 「引魂障」瞬盾反震破韧
	if GameState.shield_hp > 0 and GameState.shield_counter_poise > 0.0 and attacker != null and attacker.has_method("take_poise_damage"):
		attacker.call("take_poise_damage", GameState.shield_counter_poise)
		AudioManager.play_sfx("hit_poise_break", 0.05)
		show_micro_hint("引魂障反震破韧！", 1.2)

	# 玄墨霸体：重击/蓄力重斩期间不被打断、不踉跄，但仍承受伤害
	if GameState.has_mechanic("heavy_super_armor") and _is_attacking and (_attack_id == "heavy" or _attack_id == "heavy_charged"):
		var armor_def: int = maxi(0, int(GameState.computed_stats.get("defense", 0)))
		var armor_dmg: int = maxi(1, damage - int(floor(float(armor_def) * 0.5)))
		GameState.damage_player(armor_dmg)
		if _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 1.0)
			_trigger_white_flash(0.06)
		AudioManager.play_sfx("hit_flesh", 0.07, -2.0)
		show_micro_hint("玄墨霸体 · 重击不被打断！", 0.9)
		queue_redraw()
		if GameState.current_hp <= 0:
			_die()
		return true

	if _is_attacking:
		_finish_attack()
	var knock_dir: int = 1 if global_position.x >= from_x else -1
	velocity = Vector2(knock_dir * 135.0, -85.0)
	_hurt_timer = HURT_STAGGER_TIME
	_invuln_timer = INVULN_DURATION
	AudioManager.play_sfx("player_hurt", 0.06)
	GameState.trigger_screen_shake(4.5, Vector2(knock_dir, 0.0))
	_trigger_white_flash(0.065)

	var defense: int = maxi(0, int(GameState.computed_stats.get("defense", 0)))
	var mitigated: int = maxi(1, damage - int(floor(float(defense) * 0.5)))
	var remaining: int = GameState.damage_player(mitigated)
	if remaining <= 0:
		_die()
	else:
		_play_anim("hurt", true)
	return true


func _trigger_perfect_deflect(kind: String, attacker: Node, poise_damage: float) -> void:
	GameState.refill_stamina()
	var ink_gain: float = 70.0 if GameState.has_mechanic("parry_double_ink") else 35.0
	GameState.add_ink_intent(ink_gain)
	GameState.trigger_slowmo(0.15, 0.24)
	AudioManager.play_sfx("hit_crit_metal", 0.03, 2.0)
	GameState.trigger_screen_shake(4.8, Vector2(facing, -0.2))
	_parry_flash_timer = 0.24
	_parry_stance_timer = maxf(_parry_stance_timer, 0.22)
	_parry_recover_timer = 0.0
	_spawn_parry_deflect_vfx(kind)
	if attacker != null and attacker.has_method("take_poise_damage"):
		attacker.call("take_poise_damage", poise_damage)
	if attacker != null and attacker.has_method("apply_poise_stagger"):
		attacker.call("apply_poise_stagger", 0.45)
	show_micro_hint(("完美弹反！+%d墨意" if kind == "parry" else "完美闪避！+%d墨意") % int(ink_gain), 1.3)
	perfect_deflect_triggered.emit(kind, attacker)


func _spawn_parry_deflect_vfx(kind: String) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var vfx: ParryDeflectVfx = ParryDeflectVfx.new()
	vfx.global_position = global_position + Vector2(float(facing) * 14.0, -24.0)
	vfx.setup(kind, facing)
	parent_node.add_child(vfx)


func _trigger_white_flash(duration: float) -> void:
	if _flash_mat == null:
		return
	_flash_mat.set_shader_parameter("flash_amount", 1.0)
	var tw: Tween = create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(func() -> void:
		if _flash_mat != null:
			_flash_mat.set_shader_parameter("flash_amount", 0.0)
	)


func _die() -> void:
	_is_dead = true
	controls_enabled = false
	clear_all_inputs()
	_play_anim("death", true)
	var timer: SceneTreeTimer = get_tree().create_timer(0.85, false)
	timer.timeout.connect(func() -> void:
		GameState.handle_player_death()
		SceneRouter.go_to_hub("default")
	)


func _update_locomotion_animation() -> void:
	if not is_on_floor():
		if velocity.y < 0.0:
			_play_anim("jump")
		else:
			_play_anim("fall")
	elif absf(velocity.x) > 12.0:
		_play_anim("run")
	else:
		_play_anim("idle")


func _play_anim(anim_name: String, restart: bool = false) -> void:
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation(anim_name):
		return
	if restart or sprite.animation != anim_name:
		sprite.play(anim_name)
