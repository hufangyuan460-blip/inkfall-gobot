extends CharacterBody2D
class_name TestMob
## 《墨劫》测试小怪（赤面墨浪人，LuizMelo CC0 Martial Hero 2）：
## 巡逻 -> 警戒追击 -> 起手预警挥砍 -> 受击纯白闪帧(2~3帧)+击退硬直 -> 死亡掉落测试物品 -> 坐引魂灯重置。

signal defeated(enemy_id: String, drop_item_id: String, drop_pos: Vector2)

const GRAVITY: float = 820.0
const PATROL_SPEED: float = 42.0
const CHASE_SPEED: float = 76.0
const DETECT_RANGE: float = 152.0
const ATTACK_RANGE: float = 42.0
const HIT_FLASH_SHADER: String = "res://shaders/hit_flash.gdshader"

const SHEET_SPECS: Dictionary = {
	"idle": {"path": "res://assets/sprites/enemies/Idle.png", "frames": 4, "fps": 8.0, "loop": true},
	"run": {"path": "res://assets/sprites/enemies/Run.png", "frames": 8, "fps": 11.0, "loop": true},
	"attack1": {"path": "res://assets/sprites/enemies/Attack1.png", "frames": 4, "fps": 12.0, "loop": false},
	"hurt": {"path": "res://assets/sprites/enemies/TakeHit.png", "frames": 3, "fps": 12.0, "loop": false},
	"death": {"path": "res://assets/sprites/enemies/Death.png", "frames": 7, "fps": 10.0, "loop": false},
}

enum AiState { PATROL, CHASE, WINDUP, ATTACK, RECOVER, HURT, DEAD }

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var attack_area: Area2D = $AttackArea

var enemy_id: String = "test_mob"
var display_name: String = "赤面墨浪人"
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


func configure(cfg: Dictionary, ground_y: float) -> void:
	enemy_id = str(cfg.get("id", "test_mob"))
	display_name = str(cfg.get("name", "赤面墨浪人"))
	max_hp = maxi(30, int(cfg.get("max_hp", 110)))
	current_hp = max_hp
	attack_damage = maxi(5, int(cfg.get("attack_damage", 16)))
	patrol_range = float(cfg.get("patrol_range", 70.0))
	drop_item_id = str(cfg.get("drop_item_id", "ink_jade_shard"))
	_spawn_x = float(cfg.get("x", 320.0))
	global_position = Vector2(_spawn_x, ground_y)


func _ready() -> void:
	add_to_group("enemies")
	_build_sprite_frames()
	_setup_flash_material()
	_set_facing(-1)
	_play_anim("idle")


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
	# kenji 200×200 帧内脚底为 y=128，居中偏移 -(128 - 100) = -28，精确贴地
	sprite.centered = true
	sprite.offset = Vector2(0.0, -28.0)


func _setup_flash_material() -> void:
	if ResourceLoader.exists(HIT_FLASH_SHADER):
		_flash_mat = ShaderMaterial.new()
		_flash_mat.shader = load(HIT_FLASH_SHADER)
		sprite.material = _flash_mat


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
	var dir_to_player: int = _facing
	if player != null:
		dist_x = absf(player.global_position.x - global_position.x)
		dir_to_player = 1 if player.global_position.x >= global_position.x else -1

	match _state:
		AiState.PATROL:
			velocity.x = float(_facing) * PATROL_SPEED
			if global_position.x <= _spawn_x - patrol_range:
				_set_facing(1)
			elif global_position.x >= _spawn_x + patrol_range:
				_set_facing(-1)
			_play_anim("run")
			if dist_x <= DETECT_RANGE:
				_alerted = true
				_state = AiState.CHASE

		AiState.CHASE:
			_set_facing(dir_to_player)
			if dist_x <= ATTACK_RANGE:
				_state = AiState.WINDUP
				_state_timer = 0.28
				velocity.x = 0.0
				_play_anim("idle")
				queue_redraw()
			elif dist_x > DETECT_RANGE * 1.45:
				_state = AiState.PATROL
			else:
				velocity.x = float(_facing) * CHASE_SPEED
				_play_anim("run")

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
	# 起手预警微弱朱砂闪点（清晰可读，不破坏水墨基调）
	if _state == AiState.WINDUP:
		draw_circle(Vector2(_facing * 6.0, -40.0), 3.0, Color(0.86, 0.24, 0.20, 0.90))
		draw_circle(Vector2(_facing * 6.0, -40.0), 1.4, Color(0.98, 0.93, 0.85, 0.95))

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
