extends CharacterBody2D
class_name Player
## 《墨劫》主角控制器（CharacterBody2D + AnimatedSprite2D + AttackHitbox）：
## - 脚底基线对齐（offset.y = -22，200×200 帧脚底 y=122 严格落于原点 y=0，切换零闪烁/零浮空）；
## - 移动（SOCD 后按优先）、跳跃（土狼时间+跳跃缓冲+可变跳高）、冲刺（无敌+墨青残影）、三段轻击+重击；
## - 鼠标触发攻击严格使用 get_global_mouse_position().x >= global_position.x 同步翻转朝向/动画/Hitbox；
## - 防输入粘滞：失焦/暂停/切房强制清空按键栈、缓冲与攻击队列。

signal attacked(attack_id: String, facing: int)

const GRAVITY: float = 820.0
const MOVE_SPEED: float = 128.0
const JUMP_VELOCITY: float = -275.0
const DASH_SPEED: float = 295.0
const DASH_DURATION: float = 0.15
const DASH_COOLDOWN: float = 0.42
const COYOTE_TIME: float = 0.11
const JUMP_BUFFER_TIME: float = 0.12
const ATTACK_BUFFER_TIME: float = 0.16
const COMBO_RESET_TIME: float = 0.55
const HURT_STAGGER_TIME: float = 0.24
const INVULN_DURATION: float = 0.78

const HIT_FLASH_SHADER: String = "res://shaders/hit_flash.gdshader"

const SHEET_SPECS: Dictionary = {
	"idle": {"path": "res://assets/sprites/player/Idle.png", "frames": 8, "fps": 9.0, "loop": true},
	"run": {"path": "res://assets/sprites/player/Run.png", "frames": 8, "fps": 13.0, "loop": true},
	"jump": {"path": "res://assets/sprites/player/Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	"fall": {"path": "res://assets/sprites/player/Fall.png", "frames": 2, "fps": 10.0, "loop": true},
	"attack1": {"path": "res://assets/sprites/player/Attack1.png", "frames": 6, "fps": 19.0, "loop": false},
	"attack2": {"path": "res://assets/sprites/player/Attack2.png", "frames": 6, "fps": 19.0, "loop": false},
	"hurt": {"path": "res://assets/sprites/player/TakeHit.png", "frames": 4, "fps": 14.0, "loop": false},
	"death": {"path": "res://assets/sprites/player/Death.png", "frames": 6, "fps": 10.0, "loop": false},
}

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D

var facing: int = 1
var controls_enabled: bool = true
var combat_enabled: bool = true

var _move_stack: Array[int] = []
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _was_on_floor: bool = true
var _step_timer: float = 0.0

var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_ghost_timer: float = 0.0

var _is_attacking: bool = false
var _attack_id: String = ""
var _attack_data: Dictionary = {}
var _attack_elapsed: float = 0.0
var _attack_duration: float = 0.30
var _attack_hit_active: bool = false
var _attack_vfx_spawned: bool = false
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


func _ready() -> void:
	add_to_group("player")
	_rng.randomize()
	_build_sprite_frames()
	_setup_flash_material()
	attack_hitbox.monitoring = false
	attack_hitbox.monitorable = false
	GameState.input_reset_requested.connect(_on_input_reset_requested)
	_play_anim("idle")


func _exit_tree() -> void:
	if GameState.input_reset_requested.is_connected(_on_input_reset_requested):
		GameState.input_reset_requested.disconnect(_on_input_reset_requested)


func _build_sprite_frames() -> void:
	var sf: SpriteFrames = SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	for anim_name in SHEET_SPECS.keys():
		var spec: Dictionary = SHEET_SPECS[anim_name] as Dictionary
		var tex_path: String = str(spec["path"])
		if not ResourceLoader.exists(tex_path):
			continue
		var tex: Texture2D = load(tex_path)
		if tex == null:
			continue
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, float(spec["fps"]))
		sf.set_animation_loop(anim_name, bool(spec["loop"]))
		var count: int = int(spec["frames"])
		var frame_w: int = int(tex.get_width() / max(1, count))
		var frame_h: int = tex.get_height()
		for i in range(count):
			var atlas: AtlasTexture = AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * frame_w, 0, frame_w, frame_h)
			sf.add_frame(anim_name, atlas)
	sprite.sprite_frames = sf
	# 脚底基线对齐：200×200 帧内脚底为 y=122，居中偏移 -(122 - 100) = -22，精确落于 CharacterBody2D y=0
	sprite.centered = true
	sprite.offset = Vector2(0.0, -22.0)


func _setup_flash_material() -> void:
	if ResourceLoader.exists(HIT_FLASH_SHADER):
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = load(HIT_FLASH_SHADER)
		sprite.material = _flash_mat


func _on_input_reset_requested(_reason: String) -> void:
	clear_all_inputs()


func clear_all_inputs() -> void:
	_move_stack.clear()
	_jump_buffer_timer = 0.0
	_buffered_attack = ""
	_buffered_attack_timer = 0.0
	_buffered_mouse_facing = 0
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
	attack_hitbox.position = Vector2(offset_x * facing, -22.0)
	var size_arr: Array = _attack_data.get("hitbox_size", [38.0, 28.0])
	if attack_shape.shape is RectangleShape2D and size_arr.size() >= 2:
		(attack_shape.shape as RectangleShape2D).size = Vector2(float(size_arr[0]), float(size_arr[1]))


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

	if combat_enabled:
		if event.is_action_pressed("light_attack") and not event.is_echo():
			var mouse_dir: int = _resolve_mouse_facing_if_pointer(event)
			_queue_attack("light", mouse_dir)
		elif event.is_action_pressed("heavy_attack") and not event.is_echo():
			var mouse_dir2: int = _resolve_mouse_facing_if_pointer(event)
			_queue_attack("heavy", mouse_dir2)


func _resolve_mouse_facing_if_pointer(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return 1 if get_global_mouse_position().x >= global_position.x else -1
	return 0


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
		_combo_step = (_combo_step % 3) + 1
		attack_key = "light_%d" % _combo_step
	else:
		_combo_step = 0

	var data: Dictionary = DataLoader.get_attack(attack_key)
	if data.is_empty():
		return
	_is_attacking = true
	_attack_id = attack_key
	_attack_data = data
	_attack_elapsed = 0.0
	_attack_duration = 0.34 if attack_key == "heavy" else (0.32 if attack_key == "light_3" else 0.27)
	_attack_hit_active = false
	_attack_vfx_spawned = false
	_combo_window_timer = COMBO_RESET_TIME
	_hit_targets.clear()
	_sync_hitbox_transform()

	var lunge: float = float(data.get("lunge_speed", 75.0))
	velocity.x = facing * lunge
	AudioManager.play_sfx(str(data.get("sfx_pool", "swing_light")), 0.07)
	_play_anim(str(data.get("animation", "attack1")), true)
	attacked.emit(_attack_id, facing)


func _try_start_dash() -> void:
	if _is_dashing or _dash_cooldown_timer > 0.0 or _hurt_timer > 0.0:
		return
	if _is_attacking:
		_finish_attack()
	var axis: int = _get_move_axis()
	if axis != 0:
		set_facing(axis)
	_is_dashing = true
	_dash_timer = DASH_DURATION
	_dash_cooldown_timer = DASH_COOLDOWN
	_dash_ghost_timer = 0.0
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
		_coyote_timer = COYOTE_TIME
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_was_on_floor = is_on_floor()

	if _hurt_timer > 0.0:
		_hurt_timer = maxf(0.0, _hurt_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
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
		return

	if _is_attacking:
		_step_attack(delta)
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	# 常规移动 + 跳跃
	var axis: int = _get_move_axis()
	if axis != 0:
		set_facing(axis)
		velocity.x = move_toward(velocity.x, float(axis) * MOVE_SPEED, 1100.0 * delta)
		if is_on_floor():
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = 0.27
				AudioManager.play_sfx("step_stone", 0.08, -4.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		_step_timer = 0.06

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = JUMP_VELOCITY
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0
		AudioManager.play_sfx("jump_cloth", 0.06, -2.0)

	velocity.y += GRAVITY * delta
	move_and_slide()
	_update_locomotion_animation()

	if not _buffered_attack.is_empty() and combat_enabled:
		_consume_buffered_attack()


func _step_attack(delta: float) -> void:
	_attack_elapsed += delta
	var active_start: float = 0.085 if _attack_id == "heavy" else 0.06
	var active_end: float = 0.22 if _attack_id == "heavy" else 0.17

	if _attack_elapsed >= active_start and not _attack_vfx_spawned:
		_attack_vfx_spawned = true
		_spawn_slash_arc(false)

	if _attack_elapsed >= active_start and _attack_elapsed <= active_end:
		if not _attack_hit_active:
			_attack_hit_active = true
			attack_hitbox.monitoring = true
		_check_attack_hits()
	elif _attack_hit_active:
		_attack_hit_active = false
		attack_hitbox.monitoring = false

	# 后摇取消：已过 active 阶段且缓冲了下一段连招，顺滑衔接
	if _attack_elapsed >= active_end + 0.04 and not _buffered_attack.is_empty():
		_finish_attack()
		_consume_buffered_attack()
		return

	if _attack_elapsed >= _attack_duration:
		_finish_attack()


func _finish_attack() -> void:
	_is_attacking = false
	_attack_hit_active = false
	attack_hitbox.monitoring = false
	_hit_targets.clear()


func _spawn_slash_arc(is_crit: bool) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var arc: InkSlashArc = InkSlashArc.new()
	arc.global_position = global_position + Vector2(facing * 12.0, -24.0)
	var is_heavy_move: bool = (_attack_id == "heavy" or _attack_id == "light_3")
	arc.setup(facing, str(_attack_data.get("arc_style", "slash_down")), is_heavy_move, is_crit)
	parent_node.add_child(arc)


func _check_attack_hits() -> void:
	var bodies: Array[Node2D] = attack_hitbox.get_overlapping_bodies()
	for body in bodies:
		if not body.is_in_group("enemies"):
			continue
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		_hit_targets[bid] = true
		_apply_attack_to_enemy(body)


func _apply_attack_to_enemy(enemy: Node2D) -> void:
	if not enemy.has_method("take_hit"):
		return
	var base_damage: int = int(_attack_data.get("damage", 24))
	var crit_chance: float = float(_attack_data.get("crit_chance", 0.2))
	var crit_mult: float = float(_attack_data.get("crit_mult", 1.65))
	var is_crit: bool = _rng.randf() < crit_chance
	var final_damage: int = int(round(float(base_damage) * crit_mult)) if is_crit else base_damage
	var kb: Vector2 = Vector2(
		float(_attack_data.get("knockback_x", 120.0)) * facing,
		float(_attack_data.get("knockback_y", -40.0)),
	)
	var accepted: bool = bool(enemy.call("take_hit", final_damage, kb, is_crit, facing))
	if not accepted:
		return

	# 命中反馈：真实实录金属/斩肉音效 + 溅墨爆散 + 轻 40ms / 重与暴击 90ms 顿帧 + 方向微震屏
	var is_heavy_hit: bool = (_attack_id == "heavy" or _attack_id == "light_3" or is_crit)
	AudioManager.play_sfx("hit_crit_metal" if is_crit else "hit_flesh", 0.06)
	var hitstop_ms: int = 90 if is_heavy_hit else int(_attack_data.get("hitstop_ms", 40))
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


func take_hit(damage: int, from_x: float) -> bool:
	if _is_dead or _is_dashing or _invuln_timer > 0.0:
		return false
	if _is_attacking:
		_finish_attack()
	var knock_dir: int = 1 if global_position.x >= from_x else -1
	velocity = Vector2(knock_dir * 135.0, -85.0)
	_hurt_timer = HURT_STAGGER_TIME
	_invuln_timer = INVULN_DURATION
	AudioManager.play_sfx("player_hurt", 0.06)
	GameState.trigger_screen_shake(4.5, Vector2(knock_dir, 0.0))
	_trigger_white_flash(0.065)

	var remaining: int = GameState.damage_player(damage)
	if remaining <= 0:
		_die()
	else:
		_play_anim("hurt", true)
	return true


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
