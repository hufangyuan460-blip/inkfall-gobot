extends CharacterBody2D
class_name Player
## 《墨劫》A+B 融合动作主角控制器：
## - 爽快基础连招：4 段地面普攻 + 2 段空中连击 + 空中下劈（S+攻），普攻零体力消耗（V8 仅保留轻击连段与下劈）；
## - 博弈机制：体力条 + 格挡/完美弹反（F/LT）+ 完美闪避（Shift）→ 瞬间回满体力 + 0.15s 慢动作 + 猛涨墨意 + 高额破韧；
## - 「一笔绝墨」处决（V/Y）：破韧亮朱砂印后触发全屏宣纸书法横斩 + 双倍掉落与爆量经验；
## - V8.4 组合键真·全时停技能轮盘（按住 Q / RT + 1-4/IJKL 或 Y/B/A/X，SceneTree.paused + 暂停源栈）+ 技能全程无敌帧；
## - 4 大分类单槽位主动墨技（blade_wave / dash_step / seal_break / lantern_ward）。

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
const PARRY_RAISE_TIME: float = 0.08
const PARRY_STANCE_TIME: float = 0.34
const PARRY_RECOVER_TIME: float = 0.20
const PARRY_HITSTOP_MS: int = 120
## V8.2 弹反即时奖励（墨意/耐力）防刷屏最小间隔；资源本身仍受上限钳制
const PARRY_REWARD_MIN_INTERVAL_MS: int = 40
const PARRY_FLASH_TIME: float = 0.06
const EXEC_DASH_TIME: float = 0.14
const EXEC_IAIDO_HOLD: float = 0.18
const EXEC_BURST_DELAY: float = 0.20
const EXEC_RECOVER_TIME: float = 0.28
const EXEC_TOTAL_TIME: float = EXEC_DASH_TIME + EXEC_IAIDO_HOLD + EXEC_RECOVER_TIME
const EXEC_AFTERIMAGE_COUNT: int = 3
const EXEC_STANDOFF_DIST: float = 30.0
const COYOTE_TIME: float = 0.11
const JUMP_BUFFER_TIME: float = 0.12
const ATTACK_BUFFER_TIME: float = 0.16
const COMBO_RESET_TIME: float = 0.58
const HURT_STAGGER_TIME: float = 0.24
const INVULN_DURATION: float = 0.72
const EXECUTE_RANGE: float = 68.0
## V7.3 普攻 1→4 段音高递增（在 ±jitter 基础上叠加）与分级顿帧
const COMBO_PITCH_STEPS: Dictionary = {
	"light_1": 0.94, "light_2": 1.00, "light_3": 1.07, "light_4": 1.16,
	"air_1": 0.96, "air_2": 1.08, "plunge": 1.12,
}
const HITSTOP_LIGHT_MIN: int = 40
const HITSTOP_LIGHT_MAX: int = 50
const HITSTOP_HEAVY_MIN: int = 60
const HITSTOP_HEAVY_MAX: int = 70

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
# V7.1 格挡/弹反三段状态机（外部测试可读）
var parry_phase: String = "none" # none / raise / hold / recover
var _parry_raise_timer: float = 0.0
var _parry_bounce_timer: float = 0.0
var _parry_flash_count: int = 0
var _parry_hitstop_ms: int = 0
# V8.2 完美弹反即时奖励记录（可测）
var last_parry_ink_gain: float = 0.0
var last_parry_stamina_gain: float = 0.0
var parry_reward_count: int = 0
var _last_parry_reward_ms: int = -100000
var last_parry_feedback_ok: bool = false
var _parry_blade_glint: Sprite2D = null
var _parry_flash_layer: CanvasLayer = null
var _parry_flash_rect: ColorRect = null
var _parry_screen_flash_timer: float = 0.0
var _parry_screen_flash_peak: float = 0.36
var _sprite_base_scale: Vector2 = Vector2.ONE
# V7.1 「一笔绝墨」三拍演出协调（外部测试可读）
var execution_active: bool = false
var execution_beat: int = 0 # 0 idle / 1 dash / 2 iaido / 3 slash
var execution_timer: float = 0.0
var _execution_wall_timer: float = 0.0
var execution_afterimages_spawned: int = 0
var execution_target_pos: Vector2 = Vector2.ZERO
var execution_start_pos: Vector2 = Vector2.ZERO
var execution_goal_pos: Vector2 = Vector2.ZERO
var execution_burst_fired: bool = false
var execution_facing: int = 1
var _exec_next_ghost: int = 0
var _exec_target: Node2D = null
var _exec_pose_anim: String = ""
var _exec_pose_frame: int = -1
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
var _micro_hint_raw: String = ""
var last_combo_pitch: float = 1.0
var last_hit_sfx_layers: Array = []
var last_hitstop_ms: int = 0

# ---- V8 技能轮盘 / 技能全程无敌帧 / 施法状态 ----
var _skill_wheel_open: bool = false
var _wheel_trigger_held: bool = false
var _wheel_suppress_until_release: bool = false
var _wheel_consumed_keys: Dictionary = {}
var _wheel_consumed_buttons: Dictionary = {}
var _wheel_feedback_text: String = ""
var _wheel_feedback_until_ms: int = 0
var _last_wheel_trigger_ms: int = 0
var last_time_stop_gourd_use: Dictionary = {}
var last_time_stop_item_use: Dictionary = {}
var _is_casting_skill: bool = false
var _skill_iframe_active: bool = false
var _skill_cast_timer: float = 0.0
var _skill_cast_total: float = 0.0
var _skill_cast_id: String = ""
var _skill_cast_behavior: String = ""
var skill_cast_count: int = 0
var last_cast_skill_id: String = ""
var last_cast_slot: int = -1
var _skill_iframe_aura: Sprite2D = null
var _skill_iframe_ring: Sprite2D = null
var _skill_iframe_tag: Label = null
var _skill_iframe_tag_panel: PanelContainer = null


func _ready() -> void:
	# V8.4 真时停：Player 需在 SceneTree.paused 下继续接收轮盘输入；物理帧中对暂停自行收口
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("player")
	_rng.randomize()
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, DataLoader.get_active_hero_skin_id())
	_sprite_base_pos = sprite.position
	_sprite_base_scale = sprite.scale
	_build_lantern_light()
	_build_parry_fx()
	_build_skill_iframe_fx()
	attack_hitbox.monitoring = false
	attack_hitbox.monitorable = false
	GameState.input_reset_requested.connect(_on_input_reset_requested)
	GameState.leveled_up.connect(_on_leveled_up)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	if not GameState.skill_wheel_changed.is_connected(_on_global_skill_wheel_changed):
		GameState.skill_wheel_changed.connect(_on_global_skill_wheel_changed)
	_build_micro_hint()
	_play_anim("idle")


func _exit_tree() -> void:
	if _skill_wheel_open or GameState.skill_wheel_active:
		_skill_wheel_open = false
		GameState.set_skill_wheel_active(false)
	_skill_iframe_active = false
	_is_casting_skill = false
	if execution_active or GameState.execution_active:
		GameState.execution_active = false
	if GameState.input_reset_requested.is_connected(_on_input_reset_requested):
		GameState.input_reset_requested.disconnect(_on_input_reset_requested)
	if GameState.leveled_up.is_connected(_on_leveled_up):
		GameState.leveled_up.disconnect(_on_leveled_up)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)
	if GameState.skill_wheel_changed.is_connected(_on_global_skill_wheel_changed):
		GameState.skill_wheel_changed.disconnect(_on_global_skill_wheel_changed)


func _on_global_skill_wheel_changed(active: bool) -> void:
	if not active and _skill_wheel_open:
		# GameState 因死亡/处决/异常强制清除时停暂停源时同步复位主角轮盘状态
		_skill_wheel_open = false
		if _wheel_trigger_held:
			_wheel_suppress_until_release = true


func _build_parry_fx() -> void:
	# 完美弹反：极短冷白闪屏（CanvasLayer 全屏 ColorRect，0.06s 快闪，非刺眼纯白）
	_parry_flash_layer = CanvasLayer.new()
	_parry_flash_layer.name = "ParryColdFlashLayer"
	_parry_flash_layer.layer = 56
	add_child(_parry_flash_layer)
	_parry_flash_rect = ColorRect.new()
	_parry_flash_rect.name = "ParryColdFlashRect"
	_parry_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_parry_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parry_flash_rect.color = Color(0.80, 0.92, 1.0, 0.0)
	_parry_flash_rect.visible = false
	_parry_flash_layer.add_child(_parry_flash_rect)

	# 刀身斜横反光：真实柔和高光纹理 Sprite（非几何线）
	_parry_blade_glint = Sprite2D.new()
	_parry_blade_glint.name = "ParryBladeGlint"
	_parry_blade_glint.texture = VfxTextures.get_blade_glint()
	_parry_blade_glint.z_index = 3
	var glint_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	glint_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_parry_blade_glint.material = glint_mat
	_parry_blade_glint.modulate = Color(0.86, 0.95, 1.0, 0.0)
	_parry_blade_glint.visible = false
	add_child(_parry_blade_glint)


func _build_skill_iframe_fx() -> void:
	# 技能全程无敌帧：冷白 / 飞白柔光描边光晕（真实径向柔光纹理，非几何占位线）
	_skill_iframe_aura = Sprite2D.new()
	_skill_iframe_aura.name = "SkillIframeAura"
	_skill_iframe_aura.texture = VfxTextures.get_radial_glow()
	_skill_iframe_aura.position = Vector2(0.0, -22.0)
	_skill_iframe_aura.scale = Vector2(0.86, 1.02)
	_skill_iframe_aura.z_index = 4
	var aura_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	aura_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_skill_iframe_aura.material = aura_mat
	_skill_iframe_aura.modulate = Color(0.80, 0.94, 1.0, 0.78)
	_skill_iframe_aura.visible = false
	add_child(_skill_iframe_aura)

	_skill_iframe_ring = Sprite2D.new()
	_skill_iframe_ring.name = "SkillIframeFeibaiRing"
	_skill_iframe_ring.texture = VfxTextures.get_soft_ink_veil()
	_skill_iframe_ring.position = Vector2(0.0, -20.0)
	_skill_iframe_ring.scale = Vector2(0.62, 0.72)
	_skill_iframe_ring.z_index = 3
	_skill_iframe_ring.modulate = Color(0.86, 0.96, 1.0, 0.78)
	_skill_iframe_ring.visible = false
	add_child(_skill_iframe_ring)

	_skill_iframe_tag_panel = PanelContainer.new()
	_skill_iframe_tag_panel.name = "SkillIframeTag"
	_skill_iframe_tag_panel.visible = false
	_skill_iframe_tag_panel.z_index = 26
	_skill_iframe_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_iframe_tag_panel.position = Vector2(-28.0, -78.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.62, 0.78, 0.86, 0.32)
	sb.border_color = Color(0.92, 0.98, 1.0, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	_skill_iframe_tag_panel.add_theme_stylebox_override("panel", sb)
	_skill_iframe_tag = Label.new()
	_skill_iframe_tag.name = "SkillIframeTagLabel"
	_skill_iframe_tag.text = "无敌中"
	_skill_iframe_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_iframe_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_iframe_tag.add_theme_font_size_override("font_size", 7)
	_skill_iframe_tag.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	_skill_iframe_tag_panel.add_child(_skill_iframe_tag)
	add_child(_skill_iframe_tag_panel)


func _real_delta(delta: float) -> float:
	return delta / maxf(0.04, Engine.time_scale)


func _process(delta: float) -> void:
	if get_tree() != null and get_tree().paused:
		return
	var rdt: float = _real_delta(delta)
	if _parry_screen_flash_timer > 0.0:
		_parry_screen_flash_timer = maxf(0.0, _parry_screen_flash_timer - rdt)
		if _parry_flash_rect != null:
			var k: float = clampf(_parry_screen_flash_timer / PARRY_FLASH_TIME, 0.0, 1.0)
			_parry_flash_rect.color = Color(0.80, 0.92, 1.0, _parry_screen_flash_peak * k)
			_parry_flash_rect.visible = _parry_screen_flash_timer > 0.0
	if _micro_hint_panel != null and _micro_hint_panel.visible:
		WorldHintClamp.apply(_micro_hint_panel, self, Vector2(-46.0, -76.0))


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


func _on_input_device_changed(_device: String) -> void:
	# 设备切换时，若角色旁微提示仍可见则即时重绘按键字形
	if _micro_hint_panel != null and _micro_hint_panel.visible and not _micro_hint_raw.is_empty():
		_micro_hint_label.text = InputConfigSystem.glyphize(_micro_hint_raw)
		if _micro_hint_panel.has_method("reset_size"):
			_micro_hint_panel.reset_size()


func show_micro_hint(text: String, hold_sec: float = 2.0) -> void:
	if _micro_hint_panel == null or text.is_empty():
		return
	_micro_hint_raw = text
	_micro_hint_label.text = InputConfigSystem.glyphize(text)
	_micro_hint_panel.visible = true
	_micro_hint_panel.modulate.a = 1.0
	WorldHintClamp.apply(_micro_hint_panel, self, Vector2(-46.0, -76.0))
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
	# V7.3 升级钟震：真实钟/锣录音分层 + 破韧尾音
	AudioManager.play_layered_sfx([
		{"pool": "level_up_gong", "delay_ms": 0, "volume_db": 1.0},
		{"pool": "hit_poise_break", "delay_ms": 22, "volume_db": -6.0},
	])
	GameState.trigger_screen_shake(4.5, Vector2(0.0, -1.0))
	GameState.trigger_micro_zoom(1.05)
	InputConfigSystem.vibrate(0.3, 0.5, 0.16, "level_up", 80)
	show_micro_hint("境破 Lv.%d · 潜能 +2" % new_level, 2.2)
	queue_redraw()


func apply_skin_by_id(skin_id: String) -> void:
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, skin_id)
	_play_anim("idle", true)


func _on_input_reset_requested(_reason: String) -> void:
	clear_all_inputs()


func clear_all_inputs() -> void:
	if _skill_wheel_open or GameState.skill_wheel_active:
		_skill_wheel_open = false
		GameState.set_skill_wheel_active(false)
	_wheel_trigger_held = false
	_wheel_suppress_until_release = false
	_wheel_consumed_keys.clear()
	_wheel_consumed_buttons.clear()
	_wheel_feedback_text = ""
	_wheel_feedback_until_ms = 0
	if _is_casting_skill or _skill_iframe_active:
		_end_skill_cast()
	_move_stack.clear()
	_jump_buffer_timer = 0.0
	_buffered_attack = ""
	_buffered_attack_timer = 0.0
	_buffered_mouse_facing = 0
	_is_blocking = false
	_parry_window_timer = 0.0
	_parry_stance_timer = 0.0
	_parry_recover_timer = 0.0
	_parry_raise_timer = 0.0
	_parry_bounce_timer = 0.0
	parry_phase = "none"
	_parry_screen_flash_timer = 0.0
	if _parry_flash_rect != null:
		_parry_flash_rect.visible = false
		_parry_flash_rect.color.a = 0.0
	if _parry_blade_glint != null:
		_parry_blade_glint.visible = false
		_parry_blade_glint.modulate.a = 0.0
	if execution_active:
		_end_execution()
	_is_plunging = false
	if sprite != null:
		sprite.position = _sprite_base_pos
		sprite.rotation = 0.0
		sprite.scale = _sprite_base_scale
	if _is_attacking:
		_finish_attack()
	if _is_dashing:
		_is_dashing = false
		_dash_timer = 0.0
	velocity.x = 0.0


func _set_sprite_frame_hold(anim_name: String, frame_idx: int) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if not sprite.sprite_frames.has_animation(anim_name):
		return
	var max_frames: int = sprite.sprite_frames.get_frame_count(anim_name)
	var f: int = clampi(frame_idx, 0, maxi(0, max_frames - 1))
	if sprite.animation != anim_name:
		sprite.animation = anim_name
	sprite.stop()
	sprite.frame = f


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
	if _skill_wheel_open or GameState.skill_wheel_active:
		return
	if InputConfigSystem.is_listening():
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


func _unhandled_input(event: InputEvent) -> void:
	if _is_dead or not controls_enabled or SceneRouter.is_transitioning:
		return
	if InputConfigSystem.is_listening():
		return
	# 模态暂停期间不响应世界操作；技能轮盘真时停期间仍由 Player 统一消费轮盘输入
	if get_tree() != null and get_tree().paused and not GameState.skill_wheel_active:
		return
	# V8.3 RT/Q 时停轮盘 + 轮盘内 Y/X/B/A、1-4/I/J/K/L、LB/↑葫芦、←/→丹药 全部在此消费
	if _handle_wheel_input(event):
		return
	if _is_casting_skill:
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


func start_parry() -> bool:
	if _is_dead or not combat_enabled or _hurt_timer > 0.0 or execution_active:
		return false
	if not GameState.consume_stamina(PARRY_STAMINA_COST):
		show_micro_hint("体力不足 · 无法架刀", 1.0)
		return false
	if _is_attacking:
		_finish_attack()
	_parry_window_timer = PARRY_WINDOW * GameState.get_difficulty_mult("parry_window_mult", 1.0)
	_is_blocking = true
	_parry_flash_timer = 0.20
	_parry_raise_timer = PARRY_RAISE_TIME
	_parry_stance_timer = PARRY_STANCE_TIME
	_parry_recover_timer = 0.0
	_parry_bounce_timer = 0.0
	parry_phase = "raise"
	# 举刀起手：真实主角帧 + 残影/脚底微尘
	_set_sprite_frame_hold("attack1", 0)
	_sprite_base_scale = Vector2.ONE
	_spawn_parry_ghost(Vector2(-float(facing) * 4.0, 1.0), 0.32)
	_spawn_parry_ghost(Vector2(-float(facing) * 8.0, 2.0), 0.20)
	_spawn_parry_foot_dust()
	AudioManager.play_sfx("swing_light", 0.05, -3.0)
	_update_parry_pose()
	queue_redraw()
	return true


func _enter_parry_recover() -> void:
	parry_phase = "recover"
	_parry_recover_timer = PARRY_RECOVER_TIME
	_parry_raise_timer = 0.0
	_parry_stance_timer = 0.0


func _tick_parry_phase(delta: float) -> void:
	match parry_phase:
		"raise":
			_parry_raise_timer = maxf(0.0, _parry_raise_timer - delta)
			if _parry_raise_timer <= 0.0:
				if _parry_stance_timer > 0.0:
					parry_phase = "hold"
					# 维持架势：再抽 1 层衣摆残影 + 刀身反光
					_spawn_parry_ghost(Vector2(-float(facing) * 6.0, 2.2), 0.22)
					_spawn_parry_foot_dust()
				else:
					_enter_parry_recover()
		"hold":
			_parry_stance_timer = maxf(0.0, _parry_stance_timer - delta)
			if _parry_stance_timer <= 0.0:
				_enter_parry_recover()
		"recover":
			_parry_recover_timer = maxf(0.0, _parry_recover_timer - delta)
			if _parry_recover_timer <= 0.0:
				parry_phase = "none"
		_:
			if _parry_recover_timer > 0.0:
				_parry_recover_timer = maxf(0.0, _parry_recover_timer - delta)
	if _parry_bounce_timer > 0.0:
		_parry_bounce_timer = maxf(0.0, _parry_bounce_timer - delta)


func _spawn_parry_foot_dust() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var dust: CPUParticles2D = CPUParticles2D.new()
	dust.name = "ParryFootDust"
	dust.global_position = global_position + Vector2(-float(facing) * 6.0, -2.0)
	dust.z_index = 6
	dust.texture = VfxTextures.get_dust_mote()
	dust.amount = 10
	dust.lifetime = 0.38
	dust.one_shot = true
	dust.explosiveness = 0.86
	dust.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	dust.emission_rect_extents = Vector2(7.0, 1.5)
	dust.direction = Vector2(-float(facing), -0.32)
	dust.spread = 26.0
	dust.gravity = Vector2(-float(facing) * 18.0, 42.0)
	dust.initial_velocity_min = 14.0
	dust.initial_velocity_max = 42.0
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.8
	dust.color = Color(0.66, 0.72, 0.75, 0.58)
	parent_node.add_child(dust)
	dust.add_to_group("parry_dust")
	dust.emitting = true
	var tm: SceneTreeTimer = get_tree().create_timer(0.7, false)
	tm.timeout.connect(Callable(dust, "queue_free"), CONNECT_ONE_SHOT)


func try_use_gourd() -> int:
	if _is_dead or not controls_enabled:
		return 0
	if GameState.gourd_charges <= 0:
		if not _skill_wheel_open:
			show_micro_hint("灯油葫芦已空 · 回引魂灯休整补充", 1.4)
		return 0
	if GameState.current_hp >= GameState.max_hp:
		if not _skill_wheel_open:
			show_micro_hint("气血已满 · 无需饮用灯油", 1.1)
		return 0
	var healed: int = GameState.use_gourd()
	if healed <= 0:
		if not _skill_wheel_open:
			show_micro_hint("气血已满 · 无需饮用灯油", 1.1)
		return 0
	_gourd_flash_timer = 0.42
	_play_anim("attack2", true)
	# V7.3 饮灯油葫芦：真实吞咽/饮液录音 + 玉葫芦轻响尾音
	AudioManager.play_layered_sfx([
		{"pool": "gourd_drink", "delay_ms": 0, "volume_db": 1.2},
		{"pool": "swing_charge", "delay_ms": 130, "volume_db": -8.0},
		{"pool": "ui_equip", "delay_ms": 170, "volume_db": -6.0},
	])
	if not _skill_wheel_open:
		show_micro_hint("饮灯油葫芦 · 气血 +%d（%s · 余 %d/%d）" % [healed, GameState.get_gourd_heal_short(), GameState.gourd_charges, GameState.gourd_max_charges], 1.5)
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
	ghost.name = "ParryRobeGhost"
	ghost.texture = tex
	ghost.global_position = sprite.global_position + offset
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.rotation = sprite.rotation + deg_to_rad(6.0 * float(facing) * (alpha / 0.32))
	ghost.modulate = Color(0.62, 0.84, 0.90, alpha)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	ghost.material = mat
	ghost.add_to_group("parry_ghosts")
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
	if _is_dead or not combat_enabled or execution_active:
		return false
	var target: Node2D = find_executable_enemy()
	if target == null:
		return false
	if _is_attacking:
		_finish_attack()
	set_facing(1 if target.global_position.x >= global_position.x else -1)
	execution_facing = facing
	execution_start_pos = global_position
	execution_target_pos = target.global_position
	# Beat1 瞬步突进贴脸：目标身前 EXEC_STANDOFF_DIST 像素且不越过目标
	var standoff: float = EXEC_STANDOFF_DIST
	var dist_x: float = absf(target.global_position.x - execution_start_pos.x)
	if dist_x < standoff + 4.0:
		standoff = clampf(dist_x * 0.5, 10.0, EXEC_STANDOFF_DIST)
	var goal: Vector2 = Vector2(target.global_position.x - float(facing) * standoff, target.global_position.y)
	if (goal.x - execution_start_pos.x) * float(facing) < 0.0:
		goal.x = execution_start_pos.x
	execution_goal_pos = goal
	execution_timer = 0.0
	execution_beat = 1
	_execution_wall_timer = 0.0
	execution_afterimages_spawned = 0
	execution_burst_fired = false
	_exec_next_ghost = 0
	_exec_target = target
	execution_active = true
	GameState.execution_active = true
	velocity = Vector2.ZERO
	# V7.3 一笔绝墨起手：BGM 瞬时压低 + 分层起势音 + 微推镜 + 长重震
	AudioManager.duck_bgm(-6.0, 0.22)
	AudioManager.play_layered_sfx([
		{"pool": "execute_ink", "delay_ms": 0, "volume_db": 1.5},
		{"pool": "hit_heavy_thud", "delay_ms": 10, "volume_db": -4.0},
	])
	GameState.trigger_micro_zoom(1.065)
	InputConfigSystem.vibrate(0.35, 1.0, 0.35, "execute", 0)
	# V8.1 根治白闪罚站：不再冻结目标物理帧（否则受击白闪倒计时与 AI 永远停摆）
	if target.has_method("set_physics_process"):
		target.set_physics_process(true)
	_spawn_execution_dash_dust()

	# 数据层立即结算（保持 V7 旧测试同步断言）：敌人就死、双倍掉落/经验立即入账
	GameState.refill_stamina()
	GameState.add_ink_intent(35.0)
	if target.has_method("receive_execution"):
		target.call("receive_execution", facing)
	elif target.has_method("take_hit"):
		target.call("take_hit", 99999, Vector2(facing * 260.0, -80.0), true, facing)
	# 非致死处决：若目标仍存活，立刻解除冻结/复位白闪/恢复可行动 AI
	if target != null and is_instance_valid(target):
		var still_alive: bool = true
		if target.has_method("is_dead_state"):
			still_alive = not bool(target.call("is_dead_state"))
		else:
			still_alive = target.get("current_hp") != null and int(target.get("current_hp")) > 0
		if still_alive:
			if target.has_method("force_recover_after_execution"):
				target.call("force_recover_after_execution")
			if target.has_method("set_physics_process"):
				target.set_physics_process(true)
	MasterySystem.add_mastery_to_equipped(4)
	executed_target.emit(target)

	# 三拍全屏演出层：骤暗聚焦 → 居合定格 → 书法横斩/朱砂印章 → 延迟血墨
	var focus_screen: Vector2 = target.global_position + Vector2(0.0, -30.0)
	var vp: Viewport = get_viewport()
	if vp != null:
		focus_screen = vp.get_canvas_transform() * focus_screen
	focus_screen.x = clampf(focus_screen.x, 40.0, 440.0)
	focus_screen.y = clampf(focus_screen.y, 40.0, 230.0)
	var overlay: Node = get_node_or_null("/root/InkExecutionOverlay")
	if overlay != null:
		overlay.call("play_execution_cinematic", facing, focus_screen)
	_update_execution_pose()
	return true


func _spawn_execution_dash_dust() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var dust: CPUParticles2D = CPUParticles2D.new()
	dust.name = "ExecutionDashDust"
	dust.global_position = global_position + Vector2(0.0, -2.0)
	dust.z_index = 6
	dust.texture = VfxTextures.get_dust_mote()
	dust.amount = 16
	dust.lifetime = 0.42
	dust.one_shot = true
	dust.explosiveness = 0.9
	dust.spread = 34.0
	dust.direction = Vector2(-float(facing), -0.3)
	dust.gravity = Vector2(0.0, 46.0)
	dust.initial_velocity_min = 18.0
	dust.initial_velocity_max = 58.0
	dust.scale_amount_min = 0.8
	dust.scale_amount_max = 2.2
	dust.color = Color(0.58, 0.64, 0.68, 0.55)
	parent_node.add_child(dust)
	dust.emitting = true
	var tm: SceneTreeTimer = get_tree().create_timer(0.8, false)
	tm.timeout.connect(Callable(dust, "queue_free"), CONNECT_ONE_SHOT)


func _spawn_execution_afterimage(alpha: float = 0.60) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null or sprite == null or sprite.sprite_frames == null:
		return
	var tex: Texture2D = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if tex == null:
		return
	var ghost: Sprite2D = Sprite2D.new()
	ghost.name = "ExecutionInkAfterimage"
	ghost.texture = tex
	ghost.global_position = sprite.global_position
	ghost.offset = sprite.offset
	ghost.flip_h = sprite.flip_h
	ghost.rotation = sprite.rotation
	ghost.scale = sprite.scale
	ghost.modulate = Color(0.040, 0.050, 0.062, alpha)
	ghost.z_index = 9
	ghost.add_to_group("execution_afterimages")
	parent_node.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.30)
	tw.tween_callback(ghost.queue_free)


func _tick_execution(delta: float) -> void:
	var rdt: float = _real_delta(delta)
	execution_timer += rdt
	var slash_start: float = EXEC_DASH_TIME + EXEC_IAIDO_HOLD
	var burst_time: float = slash_start + EXEC_BURST_DELAY
	if execution_timer < EXEC_DASH_TIME:
		execution_beat = 1
		var p: float = clampf(execution_timer / EXEC_DASH_TIME, 0.0, 1.0)
		var e: float = 1.0 - pow(1.0 - p, 2.2)
		global_position = execution_start_pos.lerp(execution_goal_pos, e)
		velocity = Vector2.ZERO
		# 3 帧黑墨残影（间隔出现，使用真实主角帧染黑半透明）
		var ghost_times: Array[float] = [0.022, 0.058, 0.094]
		while execution_afterimages_spawned < EXEC_AFTERIMAGE_COUNT and execution_timer >= ghost_times[execution_afterimages_spawned]:
			_spawn_execution_afterimage(0.62 - float(execution_afterimages_spawned) * 0.08)
			execution_afterimages_spawned += 1
		_update_execution_pose()
	elif execution_timer < slash_start:
		execution_beat = 2
		global_position = execution_goal_pos
		velocity = Vector2.ZERO
		while execution_afterimages_spawned < EXEC_AFTERIMAGE_COUNT:
			_spawn_execution_afterimage(0.42)
			execution_afterimages_spawned += 1
		_update_execution_pose()
	else:
		execution_beat = 3
		global_position = execution_goal_pos
		velocity = Vector2.ZERO
		while execution_afterimages_spawned < EXEC_AFTERIMAGE_COUNT and execution_timer < slash_start + 0.05:
			_spawn_execution_afterimage(0.38)
			execution_afterimages_spawned += 1
		if not execution_burst_fired and execution_timer >= burst_time:
			execution_burst_fired = true
			_spawn_execution_burst_and_loot()
		_update_execution_pose()
		if execution_timer >= EXEC_TOTAL_TIME:
			if not execution_burst_fired:
				execution_burst_fired = true
				_spawn_execution_burst_and_loot()
			_end_execution()


func _update_execution_pose() -> void:
	if sprite == null:
		return
	if execution_beat == 1:
		# 瞬步前倾：真实奔跑帧交替 + 拉长前倾
		_set_sprite_frame_hold("run", 1 + int(execution_timer * 24.0) % 2)
		sprite.flip_h = (facing < 0)
		sprite.position = _sprite_base_pos + Vector2(float(facing) * 2.0, -1.0)
		sprite.rotation = deg_to_rad(9.0 * float(facing))
		sprite.scale = Vector2(_sprite_base_scale.x * 1.10, _sprite_base_scale.y * 0.92)
		if _parry_blade_glint != null:
			_parry_blade_glint.visible = false
	elif execution_beat == 2:
		# 反手居合蓄势定格：Attack2 拔刀起手帧，压低重心后倾 + 冷白寒光
		_set_sprite_frame_hold("attack2", 0)
		sprite.flip_h = (facing < 0)
		var k: float = clampf((execution_timer - EXEC_DASH_TIME) / EXEC_IAIDO_HOLD, 0.0, 1.0)
		sprite.position = _sprite_base_pos + Vector2(-float(facing) * 2.0, 3.0)
		sprite.rotation = deg_to_rad(-12.0 * float(facing))
		sprite.scale = Vector2(_sprite_base_scale.x * (1.08 + 0.02 * sin(k * PI)), _sprite_base_scale.y * 0.86)
		if _parry_blade_glint != null:
			_parry_blade_glint.visible = true
			_parry_blade_glint.position = Vector2(float(facing) * 14.0, -34.0)
			_parry_blade_glint.rotation = deg_to_rad(-46.0 * float(facing))
			_parry_blade_glint.modulate = Color(0.86, 0.95, 1.0, 0.55 + 0.35 * sin(k * PI))
	else:
		# 巨型横斩收势：Attack1 横斩帧
		_set_sprite_frame_hold("attack1", 1)
		sprite.flip_h = (facing < 0)
		sprite.position = _sprite_base_pos + Vector2(float(facing) * 3.0, 1.0)
		sprite.rotation = deg_to_rad(8.0 * float(facing))
		sprite.scale = Vector2(_sprite_base_scale.x * 1.14, _sprite_base_scale.y * 0.88)
		if _parry_blade_glint != null:
			_parry_blade_glint.visible = true
			_parry_blade_glint.position = Vector2(float(facing) * 20.0, -26.0)
			_parry_blade_glint.rotation = deg_to_rad(-24.0 * float(facing))
			_parry_blade_glint.modulate = Color(0.92, 0.97, 1.0, 0.78)


func _spawn_execution_burst_and_loot() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var burst: ExecutionBurstVfx = ExecutionBurstVfx.new()
	burst.name = "ExecutionBurstVfx"
	burst.global_position = execution_target_pos + Vector2(0.0, -24.0)
	parent_node.add_child(burst)
	if parent_node.has_method("on_execution_burst"):
		parent_node.call("on_execution_burst", execution_target_pos, execution_facing, _exec_loot_ids_hint())


func _exec_loot_ids_hint() -> Array[String]:
	var out: Array[String] = []
	if _exec_target != null and is_instance_valid(_exec_target):
		for g in (as_array(_exec_target.get("guaranteed_drops"))):
			out.append(str(g))
	return out


func as_array(v: Variant) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v as Array
	return []


func _end_execution() -> void:
	if not execution_active:
		return
	execution_active = false
	execution_beat = 0
	# 目标善后：强制恢复物理帧与颜色/AI，绝不停在白闪罚站
	if _exec_target != null and is_instance_valid(_exec_target):
		if _exec_target.has_method("is_dead_state") and not bool(_exec_target.call("is_dead_state")):
			if _exec_target.has_method("force_recover_after_execution"):
				_exec_target.call("force_recover_after_execution")
		if _exec_target.has_method("set_physics_process"):
			_exec_target.set_physics_process(true)
	_exec_target = null
	GameState.execution_active = false
	if sprite != null:
		sprite.position = _sprite_base_pos
		sprite.rotation = 0.0
		sprite.scale = _sprite_base_scale
		sprite.flip_h = (facing < 0)
	if _parry_blade_glint != null:
		_parry_blade_glint.visible = false
		_parry_blade_glint.modulate.a = 0.0
	_play_anim("idle", false)
	_update_locomotion_animation()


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
	if _is_casting_skill or _skill_wheel_open or _is_dead or execution_active:
		return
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

	var attack_key: String = "light_1"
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
		# V8 仅接受轻击：任何非 light 输入均回落到普通轻击连段
		_combo_step = (_combo_step % 4) + 1
		attack_key = "light_%d" % _combo_step

	var data: Dictionary = DataLoader.get_attack(attack_key)
	if data.is_empty():
		return
	_is_attacking = true
	_attack_id = attack_key
	_attack_data = data
	_attack_elapsed = 0.0
	var base_dur: float = 0.31 if attack_key == "light_4" else (0.28 if attack_key == "light_3" else 0.25)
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
	last_combo_pitch = float(COMBO_PITCH_STEPS.get(attack_key, 1.0))
	AudioManager.play_sfx(str(data.get("sfx_pool", "swing_light")), 0.07, 0.0, last_combo_pitch)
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
	# V8.4 真时停：暂停期间世界物理彻底静止（模态）或仅保留轮盘输入（技能轮盘）
	if get_tree() != null and get_tree().paused and not (_skill_wheel_open and GameState.skill_wheel_active):
		velocity = Vector2.ZERO
		return
	if _is_dead:
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		return

	if execution_active:
		# V8.1 演出硬保底：异常情况下也必在硬超时内收尾
		_execution_wall_timer += _real_delta(delta)
		if _execution_wall_timer >= EXEC_TOTAL_TIME + 0.85:
			if not execution_burst_fired:
				execution_burst_fired = true
				_spawn_execution_burst_and_loot()
			_end_execution()
			queue_redraw()
			return
		_tick_execution(delta)
		queue_redraw()
		return

	if _skill_wheel_open:
		velocity = Vector2.ZERO
		queue_redraw()
		return

	if _is_casting_skill:
		_skill_cast_timer = maxf(0.0, _skill_cast_timer - delta)
		_update_skill_iframe_fx()
		if _skill_cast_timer <= 0.0:
			_end_skill_cast()
		velocity.x = move_toward(velocity.x, 0.0, 720.0 * delta)
		velocity.y += GRAVITY * delta
		move_and_slide()
		queue_redraw()
		return

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)
	if _dash_crit_timer > 0.0:
		_dash_crit_timer = maxf(0.0, _dash_crit_timer - delta)
	if _parry_window_timer > 0.0:
		_parry_window_timer = maxf(0.0, _parry_window_timer - delta)
	if _parry_flash_timer > 0.0:
		_parry_flash_timer = maxf(0.0, _parry_flash_timer - delta)
	_tick_parry_phase(delta)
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


func _set_blade_glint(alpha: float, local_pos: Vector2, rot_deg: float, tint: Color = Color(0.86, 0.95, 1.0)) -> void:
	if _parry_blade_glint == null:
		return
	if alpha <= 0.01:
		_parry_blade_glint.visible = false
		return
	_parry_blade_glint.visible = true
	_parry_blade_glint.position = local_pos
	_parry_blade_glint.rotation = deg_to_rad(rot_deg)
	_parry_blade_glint.modulate = Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 1.0))
	_parry_blade_glint.scale = Vector2(0.95, 1.0)


func _update_parry_pose() -> void:
	if sprite == null:
		return
	if execution_active:
		return
	var pos: Vector2 = _sprite_base_pos
	var rot: float = 0.0
	var sx: float = _sprite_base_scale.x
	var sy: float = _sprite_base_scale.y
	var now: float = float(Time.get_ticks_msec()) * 0.001
	match parry_phase:
		"raise":
			# 举刀架挡 0.08s：起手轻微拉伸 → 下沉挤压
			var p: float = 1.0 - clampf(_parry_raise_timer / PARRY_RAISE_TIME, 0.0, 1.0)
			_set_sprite_frame_hold("attack1", 0)
			var stretch: float = sin(p * PI)
			sx = _sprite_base_scale.x * (1.0 - 0.035 * stretch + 0.12 * p)
			sy = _sprite_base_scale.y * (1.0 + 0.065 * stretch - 0.12 * p)
			pos = _sprite_base_pos + Vector2(-float(facing) * 2.2 * p, 1.5 * p)
			rot = deg_to_rad(-5.0 * float(facing) * p)
			_set_blade_glint(0.25 + 0.38 * p, Vector2(float(facing) * 8.0, -24.0), -30.0 * float(facing))
		"hold":
			# 维持微沉架势：身体后倾下沉 + 刀身斜横胸前反光 + 呼吸微颤
			_set_sprite_frame_hold("attack1", 2)
			var k: float = clampf(_parry_stance_timer / PARRY_STANCE_TIME, 0.0, 1.0)
			var pulse: float = sin(now * 11.0) * 0.012
			var entry: float = clampf((1.0 - k) / 0.22, 0.0, 1.0) if k > 0.78 else 1.0
			sx = _sprite_base_scale.x * (1.02 + 0.07 * entry + pulse)
			sy = _sprite_base_scale.y * (0.98 - 0.11 * entry + pulse * 0.5)
			pos = _sprite_base_pos + Vector2(-float(facing) * 2.8 * entry, 2.8 * entry + sin(now * 5.2) * 0.45)
			rot = deg_to_rad(-9.0 * float(facing) * entry)
			_set_blade_glint(0.55 + 0.34 * absf(sin(now * 9.0)), Vector2(float(facing) * 10.0, -26.0), -38.0 * float(facing))
		"recover":
			# 收刀回稳：先轻微过冲拉伸再回落站姿
			_set_sprite_frame_hold("attack1", 0)
			var r: float = clampf(_parry_recover_timer / PARRY_RECOVER_TIME, 0.0, 1.0)
			var beat: float = sin((1.0 - r) * PI)
			sx = _sprite_base_scale.x * (1.0 - 0.045 * beat)
			sy = _sprite_base_scale.y * (1.0 + 0.065 * beat)
			pos = _sprite_base_pos + Vector2(float(facing) * 2.0 * r, -1.2 * beat)
			rot = deg_to_rad(4.5 * float(facing) * r)
			_set_blade_glint(0.24 * r, Vector2(float(facing) * 8.0, -24.0), -28.0 * float(facing))
		_:
			# 站姿回稳（若处于普通格挡后摇或弹反反弹动画则叠加弹性）
			if _parry_recover_timer <= 0.0 and _parry_bounce_timer <= 0.0:
				sprite.position = _sprite_base_pos
				sprite.rotation = 0.0
				sprite.scale = _sprite_base_scale
				if _parry_blade_glint != null:
					_parry_blade_glint.visible = false
				return
			if _parry_blade_glint != null:
				_parry_blade_glint.visible = false
	if _parry_bounce_timer > 0.0:
		# 完美弹反成功：小幅振臂反弹
		var bt: float = clampf(_parry_bounce_timer / 0.18, 0.0, 1.0)
		var bounce: float = sin(bt * PI) * (0.45 + 0.55 * bt)
		pos += Vector2(-float(facing) * 5.0 * bounce, -2.5 * bounce)
		rot += deg_to_rad(-7.5 * float(facing) * bounce)
		sx *= 1.0 + 0.055 * bounce
		sy *= 1.0 - 0.035 * bounce
	sprite.position = pos
	sprite.rotation = rot
	sprite.scale = Vector2(sx, sy)


func _draw() -> void:
	# V8 技能无敌帧：冷白 / 飞白描边高光弧
	if _skill_iframe_active:
		var ip: float = 0.70 + 0.30 * sin(float(Time.get_ticks_msec()) * 0.018)
		draw_arc(Vector2(0.0, -24.0), 22.0, -PI * 0.86, PI * 0.86, 26, Color(0.90, 0.97, 1.0, 0.86 * ip), 2.0)
		draw_arc(Vector2(0.0, -24.0), 25.0, -PI * 0.62, PI * 0.62, 22, Color(0.98, 0.99, 1.0, 0.52 * ip), 1.2)
	# 琥珀·引魂障魂盾激活护环
	if GameState.shield_hp > 0:
		var pulse: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.006)
		draw_arc(Vector2(0.0, -24.0), 19.0, 0.0, TAU, 28, Color(0.94, 0.74, 0.38, 0.65 * pulse), 1.6)
		draw_circle(Vector2(0.0, -24.0), 18.0, Color(0.84, 0.63, 0.30, 0.11 * pulse))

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


func open_skill_wheel() -> bool:
	# V8.3：攻击后摇/受击硬直中允许快速切入时停；仅死亡/处决演出/暂停/模态/切房拒绝
	if _is_dead or not controls_enabled or not combat_enabled or execution_active:
		return false
	if GameState.has_other_pause_source("skill_wheel") or GameState.is_modal_paused():
		return false
	if SceneRouter.is_transitioning:
		return false
	if _skill_wheel_open:
		return true
	_skill_wheel_open = true
	GameState.set_skill_wheel_active(true)
	if not GameState.skill_wheel_active:
		_skill_wheel_open = false
		return false
	_last_wheel_trigger_ms = Time.get_ticks_msec()
	if _micro_hint_panel != null and is_instance_valid(_micro_hint_panel):
		_micro_hint_panel.visible = false
	return true


func close_skill_wheel() -> void:
	if not _skill_wheel_open and not GameState.skill_wheel_active:
		return
	var was_trigger_held: bool = _wheel_trigger_held
	_skill_wheel_open = false
	if was_trigger_held:
		_wheel_suppress_until_release = true
	if GameState.skill_wheel_active:
		GameState.set_skill_wheel_active(false)


func is_skill_wheel_open() -> bool:
	return _skill_wheel_open


func _wheel_set_feedback(text: String) -> void:
	_wheel_feedback_text = text
	_wheel_feedback_until_ms = Time.get_ticks_msec() + 1800
	if _micro_hint_panel != null and is_instance_valid(_micro_hint_panel):
		_micro_hint_panel.visible = false


func get_wheel_feedback_text() -> String:
	if Time.get_ticks_msec() <= _wheel_feedback_until_ms:
		return _wheel_feedback_text
	return ""


func _wheel_key_code(kev: InputEventKey) -> int:
	var code: int = int(kev.physical_keycode)
	if code == 0:
		code = int(kev.keycode)
	return code


func _wheel_slot_from_event(event: InputEvent) -> int:
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return -1
		return InputConfigSystem.get_wheel_slot_for_key_code(_wheel_key_code(kev))
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return -1
		return InputConfigSystem.get_wheel_slot_for_joy_button(int(jb.button_index))
	return -1


## 兼容旧名（测试/调试）：只识别 V8.3 新键位，旧方向/摇杆选技能已移除。
func _resolve_wheel_slot_from_event(event: InputEvent) -> int:
	return _wheel_slot_from_event(event)


func _is_wheel_slot_related_event(event: InputEvent) -> bool:
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		var b: int = int(jb.button_index)
		return b == JOY_BUTTON_Y or b == JOY_BUTTON_X or b == JOY_BUTTON_B or b == JOY_BUTTON_A \
			or b == JOY_BUTTON_LEFT_SHOULDER or b == JOY_BUTTON_DPAD_UP \
			or b == JOY_BUTTON_DPAD_LEFT or b == JOY_BUTTON_DPAD_RIGHT
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		var c: int = _wheel_key_code(kev)
		if InputConfigSystem.is_wheel_slot_key_code(c):
			return true
		return c == KEY_H or c == KEY_5 or c == KEY_Z or c == KEY_C or c == KEY_BRACKETLEFT or c == KEY_BRACKETRIGHT
	return false


## V8.3 轮盘/时停输入统一入口：返回 true 表示已消费。
func _handle_wheel_input(event: InputEvent) -> bool:
	# 1) 先吞掉轮盘期间按下按键/按钮的释放事件（时停结束后也不漏到跳跃/普攻/闪避）
	if event is InputEventKey:
		var kre: InputEventKey = event as InputEventKey
		if not kre.pressed:
			var rc: int = _wheel_key_code(kre)
			if _wheel_consumed_keys.has(rc):
				_wheel_consumed_keys.erase(rc)
				get_viewport().set_input_as_handled()
				return true
	if event is InputEventJoypadButton:
		var jbr: InputEventJoypadButton = event as InputEventJoypadButton
		if not jbr.pressed:
			var rb: int = int(jbr.button_index)
			if _wheel_consumed_buttons.has(rb):
				_wheel_consumed_buttons.erase(rb)
				get_viewport().set_input_as_handled()
				return true

	# 2) 触发键按下/松开
	if event.is_action_pressed("skill_wheel") and not event.is_echo():
		_wheel_trigger_held = true
		_wheel_suppress_until_release = false
		if combat_enabled and not execution_active and not _is_dead and open_skill_wheel():
			get_viewport().set_input_as_handled()
			return true
		return false
	if event.is_action_released("skill_wheel"):
		_wheel_trigger_held = false
		_wheel_suppress_until_release = false
		if _skill_wheel_open:
			close_skill_wheel()
			get_viewport().set_input_as_handled()
			return true
		return false

	# 3) 轮盘开启期间：严格消费全部相关输入
	if _skill_wheel_open:
		if event is InputEventJoypadButton:
			var jb: InputEventJoypadButton = event as InputEventJoypadButton
			var btn: int = int(jb.button_index)
			if jb.pressed:
				_wheel_consumed_buttons[btn] = true
				var slot: int = InputConfigSystem.get_wheel_slot_for_joy_button(btn)
				if slot >= 0:
					trigger_skill_wheel_slot(slot)
				elif btn == JOY_BUTTON_LEFT_SHOULDER or btn == JOY_BUTTON_DPAD_UP:
					time_stop_use_gourd()
				elif btn == JOY_BUTTON_DPAD_LEFT:
					time_stop_use_consumable(-1)
				elif btn == JOY_BUTTON_DPAD_RIGHT:
					time_stop_use_consumable(1)
			get_viewport().set_input_as_handled()
			return true
		if event is InputEventJoypadMotion:
			# 旧左摇杆方向选技能彻底移除：轮盘期间摇杆输入直接消费不选技能
			get_viewport().set_input_as_handled()
			return true
		if event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			var code: int = _wheel_key_code(kev)
			if kev.pressed and not kev.echo:
				_wheel_consumed_keys[code] = true
				var slot2: int = InputConfigSystem.get_wheel_slot_for_key_code(code)
				if slot2 >= 0:
					trigger_skill_wheel_slot(slot2)
				elif code == KEY_H or code == KEY_5:
					time_stop_use_gourd()
				elif code == KEY_Z or code == KEY_BRACKETLEFT:
					time_stop_use_consumable(-1)
				elif code == KEY_C or code == KEY_BRACKETRIGHT:
					time_stop_use_consumable(1)
			get_viewport().set_input_as_handled()
			return true
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			return true
		return false

	# 4) 施放/取消后仍按住 RT 的余键锁存：吞掉 Y/X/B/A 等，松开触发键后立即恢复正常动作
	if _wheel_trigger_held or _wheel_suppress_until_release:
		if _is_wheel_slot_related_event(event):
			if event is InputEventKey and (event as InputEventKey).pressed:
				_wheel_consumed_keys[_wheel_key_code(event as InputEventKey)] = true
			elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
				_wheel_consumed_buttons[int((event as InputEventJoypadButton).button_index)] = true
			get_viewport().set_input_as_handled()
			return true
	return false


## V8.3 时停态喝灯油葫芦：消耗真实次数 + 回血 + 独立 UI/音效/回复特效
func time_stop_use_gourd() -> int:
	last_time_stop_gourd_use = {"ok": false, "healed": 0, "remaining": GameState.gourd_charges}
	if GameState.gourd_charges <= 0:
		_wheel_set_feedback("灯油葫芦已空 · 回引魂灯休整补充")
		return 0
	if GameState.current_hp >= GameState.max_hp:
		_wheel_set_feedback("气血已满 · 无需饮用灯油")
		return 0
	var charges_before: int = GameState.gourd_charges
	var healed: int = int(try_use_gourd())
	if healed > 0:
		last_time_stop_gourd_use = {
			"ok": true,
			"healed": healed,
			"charges_before": charges_before,
			"remaining": GameState.gourd_charges,
			"hp_after": GameState.current_hp,
			"feedback": "饮灯油葫芦 · 气血 +%d（%s · 余 %d/%d）" % [healed, GameState.get_gourd_heal_short(), GameState.gourd_charges, GameState.gourd_max_charges],
		}
		_wheel_set_feedback(str(last_time_stop_gourd_use["feedback"]))
	else:
		last_time_stop_gourd_use = {"ok": false, "healed": 0, "remaining": GameState.gourd_charges}
	return healed


## V8.3 时停态切换并使用快捷栏消耗品（真实扣背包数量 + 回复特效 + 不退出时停）
func time_stop_use_consumable(dir: int) -> Dictionary:
	var res: Dictionary = GameState.use_quick_consumable(dir)
	last_time_stop_item_use = res
	if bool(res.get("ok", false)):
		var txt: String = "服%s · %s（余 %d）" % [str(res.get("name", "丹药")), str(res.get("effect_text", "")), int(res.get("remaining", 0))]
		_wheel_set_feedback(txt)
		AudioManager.play_layered_sfx([
			{"pool": "ui_equip", "delay_ms": 0, "volume_db": -3.0},
			{"pool": "gourd_drink", "delay_ms": 40, "volume_db": -8.0},
		])
		_spawn_time_stop_recovery_fx(str(res.get("item_id", "")))
		_gourd_flash_timer = 0.34
	else:
		_wheel_set_feedback("无可用丹药")
	return res


func _spawn_time_stop_recovery_fx(item_id: String) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var vfx: InkSkillVfx = InkSkillVfx.new()
	vfx.global_position = global_position + Vector2(0.0, -22.0)
	if item_id == "med_ink_pill":
		vfx.setup("ward_shield", facing, "#4a9eff", "#bfe4ff")
	else:
		vfx.setup("ward_shield", facing, "#38c97a", "#d8ffe8")
	parent_node.add_child(vfx)


## 轮盘槽位触发（组合键唯一入口）：不可施放时保持时停轮盘并提示；可施放时平滑关轮盘恢复流速再统一施法
func trigger_skill_wheel_slot(slot_index: int) -> bool:
	var ask_pre: Node = get_node_or_null("/root/ActiveSkillSystem")
	if ask_pre == null:
		return false
	var pre_check: Dictionary = ask_pre.call("can_cast_slot", slot_index) as Dictionary
	if not bool(pre_check.get("ok", false)):
		var reason_pre: String = str(pre_check.get("reason", "招式不可施放"))
		if not reason_pre.is_empty():
			show_micro_hint(reason_pre, 1.1)
			_wheel_set_feedback(reason_pre)
		return false
	if _skill_wheel_open:
		close_skill_wheel()
	var ok: bool = try_cast_active_skill(slot_index)
	if not ok:
		var check: Dictionary = ask_pre.call("can_cast_slot", slot_index) as Dictionary
		var reason: String = str(check.get("reason", "招式不可施放"))
		if not reason.is_empty():
			show_micro_hint(reason, 1.1)
			_wheel_set_feedback(reason)
	return ok


func try_cast_active_skill(slot_index: int) -> bool:
	if _is_dead or not controls_enabled or not combat_enabled or execution_active:
		return false
	if _skill_wheel_open:
		close_skill_wheel()
	var ask: Node = get_node_or_null("/root/ActiveSkillSystem")
	if ask == null:
		return false
	var skill_def: Dictionary = ask.call("consume_cooldown_for_slot", slot_index) as Dictionary
	if skill_def.is_empty():
		var check: Dictionary = ask.call("can_cast_slot", slot_index) as Dictionary
		var reason2: String = str(check.get("reason", ""))
		if not reason2.is_empty():
			show_micro_hint(reason2, 1.2)
		return false
	if _is_attacking:
		_finish_attack()
	if _is_dashing:
		_is_dashing = false
		_dash_timer = 0.0
	if _is_casting_skill:
		_end_skill_cast()
	# 技能起手即获得全程无敌帧（至收招前一直生效）
	_begin_skill_cast(skill_def, slot_index)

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
	var skill_cat: String = str(skill_def.get("category", ""))
	var cat_slot_ok: bool = AudioManager.play_sfx_slot_for_category(skill_cat)
	if not cat_slot_ok:
		AudioManager.play_sfx(str(skill_def.get("sfx_pool", "swing_light")), 0.06)

	var parent_node: Node = get_parent()
	match behavior:
		"projectile_wave":
			if parent_node != null:
				var proj: InkSkillProjectile = InkSkillProjectile.new()
				proj.setup(skill_def, facing, global_position + Vector2(facing * 18.0, -24.0), base_dmg, crit_ch, crit_m)
				parent_node.add_child(proj)
			_spawn_skill_vfx(behavior, skill_def, global_position)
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
			_skill_dash_translate(float(facing) * dash_dist)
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


func _begin_skill_cast(skill_def: Dictionary, slot_index: int) -> void:
	var dur: float = clampf(float(skill_def.get("cast_duration", 0.42)), 0.24, 0.85)
	_is_casting_skill = true
	_skill_cast_timer = dur
	_skill_cast_total = dur
	_skill_cast_id = str(skill_def.get("id", ""))
	_skill_cast_behavior = str(skill_def.get("behavior_type", ""))
	_skill_iframe_active = true
	skill_cast_count += 1
	last_cast_skill_id = _skill_cast_id
	last_cast_slot = slot_index
	GameState.last_skill_cast_id = _skill_cast_id
	GameState.last_skill_cast_slot = slot_index
	GameState.skill_iframe_changed.emit(true)
	_update_skill_iframe_fx()


func _end_skill_cast() -> void:
	var was: bool = _is_casting_skill or _skill_iframe_active
	_is_casting_skill = false
	_skill_iframe_active = false
	_skill_cast_timer = 0.0
	_skill_cast_id = ""
	_skill_cast_behavior = ""
	_update_skill_iframe_fx()
	if was:
		GameState.skill_iframe_changed.emit(false)


func is_skill_iframe_active() -> bool:
	return _skill_iframe_active


func is_skill_casting() -> bool:
	return _is_casting_skill


func get_skill_cast_info() -> Dictionary:
	return {
		"active": _is_casting_skill,
		"iframe": _skill_iframe_active,
		"skill_id": _skill_cast_id,
		"behavior": _skill_cast_behavior,
		"remaining": _skill_cast_timer,
		"total": _skill_cast_total,
		"cast_count": skill_cast_count,
		"last_slot": last_cast_slot,
	}


func _update_skill_iframe_fx() -> void:
	if _skill_iframe_aura != null and is_instance_valid(_skill_iframe_aura):
		_skill_iframe_aura.visible = _skill_iframe_active
		if _skill_iframe_active:
			var pulse: float = 0.72 + 0.28 * sin(float(Time.get_ticks_msec()) * 0.02)
			_skill_iframe_aura.modulate = Color(0.80, 0.94, 1.0, 0.62 + 0.18 * pulse)
	if _skill_iframe_ring != null and is_instance_valid(_skill_iframe_ring):
		_skill_iframe_ring.visible = _skill_iframe_active
		if _skill_iframe_active:
			_skill_iframe_ring.modulate = Color(0.86, 0.96, 1.0, 0.62 + 0.20 * sin(float(Time.get_ticks_msec()) * 0.024))
	if _skill_iframe_tag_panel != null and is_instance_valid(_skill_iframe_tag_panel):
		_skill_iframe_tag_panel.visible = _skill_iframe_active
	if sprite != null and _skill_iframe_active:
		sprite.modulate = Color(0.92, 0.98, 1.0, 1.0)
	elif sprite != null and _invuln_timer <= 0.0:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)


func _skill_dash_translate(dist_x: float) -> void:
	var room_w: float = 1920.0
	var p: Node = get_parent()
	if p != null and p.get("room_width") != null:
		room_w = float(p.get("room_width"))
	global_position.x = clampf(global_position.x + dist_x, 24.0, room_w - 24.0)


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
		var bid_val: Variant = enemy.get("boss_id")
		var is_boss_target: bool = enemy.is_in_group("bosses") or (bid_val != null and not str(bid_val).is_empty())
		if OS.is_debug_build() and GameState.debug_one_hit_kill:
			dmg = maxi(dmg, int(enemy.get("current_hp")) + 999)
			triggered_exec = true
		elif exec_thresh > 0.0 and enemy.has_method("get_hp_ratio") and not is_boss_target:
			var ratio: float = float(enemy.call("get_hp_ratio"))
			if ratio > 0.0 and ratio <= exec_thresh:
				dmg = maxi(dmg, int(enemy.get("current_hp")) + 99)
				triggered_exec = true
		if (bypass_shield or str(skill_def.get("category", "")) == "seal_break") and enemy.has_method("break_shield"):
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
	var active_start: float = 0.055
	var active_end: float = 0.17

	if _attack_elapsed >= active_start and not _attack_vfx_spawned:
		_attack_vfx_spawned = true
		_spawn_slash_arc(_attack_id == "light_4" or _attack_id == "plunge")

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
	var is_finisher_arc: bool = (_attack_id == "light_4" or _attack_id == "plunge")
	arc.setup(facing, str(_attack_data.get("arc_style", "slash_down")), is_finisher_arc, is_crit)
	parent_node.add_child(arc)


func _check_attack_hits() -> void:
	var bodies: Array[Node2D] = attack_hitbox.get_overlapping_bodies()
	for body in bodies:
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		if body.is_in_group("destructibles") and body.has_method("hit_by_player"):
			_hit_targets[bid] = true
			body.call("hit_by_player", facing, _attack_id == "light_4" or _attack_id == "plunge")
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
			area.call("hit_by_player", facing, _attack_id == "light_4" or _attack_id == "plunge")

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
	var is_heavy_atk: bool = (_attack_id == "light_4" or _attack_id == "plunge")
	# V8.4 与 GameState.compute_execute_damage 共用同一面板/普攻口径
	var base_damage: int = GameState.compute_light_attack_damage(_attack_id, false)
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
	# V8 破盾联动：普攻第 4 段终结 / 空中下劈 / 处决可击碎盾防
	if (is_heavy_atk or _attack_id == "light_4" or _attack_id == "plunge" or triggered_execute) and enemy.has_method("break_shield"):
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

	var finisher: bool = (is_heavy_atk or _attack_id == "light_4" or triggered_execute)
	var is_heavy_hit: bool = (finisher or _attack_id == "light_3" or is_crit)
	var combo_pitch: float = float(COMBO_PITCH_STEPS.get(_attack_id, 1.0))
	# V7.3 连击音高递增 + 终结/暴击分层错峰（瞬态金属 + 低频躯体闷响 + 尾音）
	if triggered_execute:
		last_hit_sfx_layers = [
			{"pool": "execute_ink", "delay_ms": 0, "volume_db": 1.0},
			{"pool": "hit_heavy_thud", "delay_ms": 8, "volume_db": -3.0},
			{"pool": "hit_crit_metal", "delay_ms": 14, "volume_db": -4.0, "pitch_scale": 1.1},
		]
	elif finisher or is_crit:
		last_hit_sfx_layers = [
			{"pool": "hit_crit_metal" if is_crit else "hit_flesh", "delay_ms": 0, "volume_db": 0.6, "pitch_scale": combo_pitch},
			{"pool": "hit_heavy_thud", "delay_ms": 7, "volume_db": -2.5 if finisher else -5.5},
			{"pool": "hit_flesh" if is_crit else "hit_crit_metal", "delay_ms": 13, "volume_db": -6.0, "pitch_scale": combo_pitch * 1.05},
		]
	else:
		last_hit_sfx_layers = [
			{"pool": "hit_flesh", "delay_ms": 0, "volume_db": 0.0, "pitch_scale": combo_pitch},
		]
	if last_hit_sfx_layers.size() > 1:
		AudioManager.play_layered_sfx(last_hit_sfx_layers)
	else:
		AudioManager.play_sfx("hit_flesh", 0.06, 0.0, combo_pitch)
	# 分级顿帧：轻击 40~50ms；终结 / 暴击 60~70ms；处决 70ms
	var base_hs: int = clampi(int(_attack_data.get("hitstop_ms", 44)), HITSTOP_LIGHT_MIN, HITSTOP_LIGHT_MAX)
	var hitstop_ms: int = base_hs
	if finisher:
		hitstop_ms = clampi(67, HITSTOP_HEAVY_MIN, HITSTOP_HEAVY_MAX)
	elif is_crit:
		hitstop_ms = clampi(62, HITSTOP_HEAVY_MIN, HITSTOP_HEAVY_MAX)
	if triggered_execute:
		hitstop_ms = HITSTOP_HEAVY_MAX
	last_hitstop_ms = hitstop_ms
	GameState.trigger_hitstop(hitstop_ms)
	# 微推镜：终结 / 暴击 / 处决；普通轻击不推镜
	if triggered_execute or finisher or is_crit:
		GameState.trigger_micro_zoom(1.06 if is_crit else 1.05)
	# 双马达震动：轻击微震、终结/暴击强震（带冷却防刷屏）
	if finisher or is_crit:
		InputConfigSystem.vibrate(0.45, 0.9, 0.14, "hit_heavy", 55)
	else:
		InputConfigSystem.vibrate(0.3, 0.35, 0.07, "hit_light", 45)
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


## Boss 霸体震退 / 反击强制脱离：推退主角（技能无敌帧期间免疫击退）
func apply_knockback(from_x: float, force: float = 150.0) -> void:
	if _is_dead or execution_active or _skill_iframe_active or _is_casting_skill or _is_dashing:
		return
	if _invuln_timer > 0.0:
		return
	var dir: int = 1 if global_position.x >= from_x else -1
	velocity = Vector2(float(dir) * force * 1.65, -88.0)
	_hurt_timer = maxf(_hurt_timer, 0.16)
	AudioManager.play_sfx("player_hurt", 0.06, -3.0)
	GameState.trigger_screen_shake(3.6, Vector2(float(dir), 0.0))


## V8 玄墨终结（旧机制 id: heavy_super_armor）：普攻第 4 段终结 / 空中下劈全程霸体不被打断。
func is_finisher_super_armor_active() -> bool:
	if not _is_attacking:
		return false
	if _attack_id != "light_4" and _attack_id != "plunge":
		return false
	return GameState.has_mechanic("heavy_super_armor")


func take_hit(damage: int, from_x: float, attacker: Node = null, is_red_glint: bool = false) -> bool:
	if OS.is_debug_build() and GameState.debug_god_mode:
		return false
	if _is_dead:
		return false
	if execution_active:
		return false
	# V8 技能释放全程无敌帧：免疫碰撞 / Boss 红光 / 墨浪 / 弹道伤害与击退
	if _skill_iframe_active or _is_casting_skill:
		return false

	# 1. 完美弹反（F/C 弹反窗口内命中）：回满体力 + 0.12s 顿帧 + 0.15s 慢动作 + 冷白闪屏 + 金属火花/墨环 + 猛涨墨意 + 高额破韧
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
		_parry_raise_timer = 0.0
		_parry_stance_timer = 0.0
		parry_phase = "recover"
		# V7.3 普通格挡：沉闷碰撞 + 低量金属尾音
		AudioManager.play_layered_sfx([
			{"pool": "guard_block", "delay_ms": 0, "volume_db": 0.5},
			{"pool": "hit_crit_metal", "delay_ms": 7, "volume_db": -6.0, "pitch_scale": 0.92},
		])
		InputConfigSystem.vibrate(0.35, 0.55, 0.09, "guard_block", 40)
		GameState.trigger_screen_shake(2.6, Vector2(1 if global_position.x >= from_x else -1, 0.0))
		return true

	# 4. 「引魂障」瞬盾反震破韧
	if GameState.shield_hp > 0 and GameState.shield_counter_poise > 0.0 and attacker != null and attacker.has_method("take_poise_damage"):
		attacker.call("take_poise_damage", GameState.shield_counter_poise)
		AudioManager.play_sfx("hit_poise_break", 0.05)
		AudioManager.duck_bgm()
		GameState.trigger_micro_zoom(1.045)
		show_micro_hint("引魂障反震破韧！", 1.2)

	var finisher_armor: bool = is_finisher_super_armor_active()
	if not finisher_armor:
		if _is_attacking:
			_finish_attack()
		var knock_dir: int = 1 if global_position.x >= from_x else -1
		velocity = Vector2(knock_dir * 135.0, -85.0)
		_hurt_timer = HURT_STAGGER_TIME
		_invuln_timer = INVULN_DURATION
		AudioManager.play_sfx("player_hurt", 0.06)
		InputConfigSystem.vibrate(0.25, 0.6, 0.14, "player_hurt", 160)
		GameState.trigger_screen_shake(4.5, Vector2(knock_dir, 0.0))
		_trigger_white_flash(0.065)
	else:
		# 玄墨终结：仍正常承伤，但动作不中断、不击退、不进受击硬直与受击无敌帧
		AudioManager.play_sfx("player_hurt", 0.04, -2.0)
		GameState.trigger_screen_shake(1.8, Vector2(1 if global_position.x >= from_x else -1, 0.0))

	var defense: int = maxi(0, int(GameState.computed_stats.get("defense", 0)))
	var mitigated: int = maxi(1, damage - int(floor(float(defense) * 0.5)))
	if _skill_wheel_open:
		# V8.3 受击即平滑退出时停轮盘（不误判为暂停/模态关闭）
		close_skill_wheel()
	var remaining: int = GameState.damage_player(mitigated)
	if remaining <= 0:
		_die()
	elif not finisher_armor:
		_play_anim("hurt", true)
	return true


func _trigger_perfect_deflect(kind: String, attacker: Node, poise_damage: float) -> void:
	var now_ms: int = Time.get_ticks_msec()
	var reward_gate_ok: bool = (now_ms - _last_parry_reward_ms) >= PARRY_REWARD_MIN_INTERVAL_MS
	var stamina_before: float = GameState.stamina
	var ink_before: float = GameState.ink_intent
	var ink_gain: float = 70.0 if GameState.has_mechanic("parry_double_ink") else 35.0
	var stamina_gain: float = 0.0
	var ink_actual: float = 0.0
	if reward_gate_ok:
		GameState.refill_stamina()
		GameState.add_ink_intent(ink_gain)
		stamina_gain = maxf(0.0, GameState.stamina - stamina_before)
		ink_actual = maxf(0.0, GameState.ink_intent - ink_before)
		last_parry_stamina_gain = stamina_gain
		last_parry_ink_gain = ink_actual
		parry_reward_count += 1
		_last_parry_reward_ms = now_ms
	else:
		last_parry_stamina_gain = 0.0
		last_parry_ink_gain = 0.0
	last_parry_feedback_ok = false
	# 0.12s 顿帧后无缝接 0.15s 慢动作，随后恢复 1.0，互不干扰
	if kind == "parry":
		GameState.trigger_hitstop_then_slowmo(PARRY_HITSTOP_MS, 0.15, 0.24)
		_parry_hitstop_ms = PARRY_HITSTOP_MS
		_trigger_parry_cold_flash()
		last_parry_feedback_ok = true
	else:
		GameState.trigger_slowmo(0.15, 0.24)
		_parry_hitstop_ms = 0
	# V8.2 锁定真实弹反音（combat.parry_perfect）+ 既有 V7.3 分层金属/闷响兼容叠层；缺文件时自动走旧池
	var parry_slot_ok: bool = false
	if kind == "parry":
		parry_slot_ok = AudioManager.play_sfx_slot("combat.parry_perfect", {"volume_db": 0.0})
		var layer_trim: float = -4.0 if parry_slot_ok else 0.0
		AudioManager.play_layered_sfx([
			{"pool": "parry_clang", "delay_ms": 0, "volume_db": 2.0 + layer_trim},
			{"pool": "guard_block", "delay_ms": 7, "volume_db": -4.0 + layer_trim},
			{"pool": "hit_heavy_thud", "delay_ms": 10, "volume_db": -6.0 + layer_trim},
			{"pool": "hit_crit_metal", "delay_ms": 16, "volume_db": -3.0 + layer_trim, "pitch_scale": 1.12},
		])
		InputConfigSystem.vibrate(0.55, 0.9, 0.22, "parry", 0)
	else:
		AudioManager.play_sfx("hit_crit_metal", 0.03, 2.0)
		InputConfigSystem.vibrate(0.35, 0.6, 0.12, "dodge", 0)
	AudioManager.duck_bgm()
	GameState.trigger_micro_zoom(1.06)
	GameState.trigger_screen_shake(4.8, Vector2(facing, -0.2))
	_parry_flash_timer = 0.24
	_parry_raise_timer = 0.0
	_parry_stance_timer = maxf(_parry_stance_timer, 0.22)
	_parry_recover_timer = 0.0
	if parry_phase != "none":
		parry_phase = "hold"
	_parry_bounce_timer = 0.18
	_spawn_parry_deflect_vfx(kind)
	_spawn_parry_foot_dust()
	if attacker != null and kind == "parry" and attacker.has_method("break_shield"):
		attacker.call("break_shield")
	# V8.2 Boss 完美弹反：独立 PARRY_STAGGER（按难度扣 pct*max 韧 + 不回满黄条）；其它敌人兼容旧逻辑
	if attacker != null and kind == "parry":
		if attacker.has_method("on_perfect_parry"):
			attacker.call("on_perfect_parry", poise_damage)
		else:
			if attacker.has_method("take_poise_damage"):
				attacker.call("take_poise_damage", poise_damage)
			if attacker.has_method("apply_poise_stagger"):
				attacker.call("apply_poise_stagger", 0.45)
	elif attacker != null:
		if attacker.has_method("take_poise_damage"):
			attacker.call("take_poise_damage", poise_damage)
		if attacker.has_method("apply_short_stagger"):
			attacker.call("apply_short_stagger", 0.45)
		elif attacker.has_method("apply_poise_stagger"):
			attacker.call("apply_poise_stagger", 0.45)
	show_micro_hint(("完美弹反！+%d墨意 · 耐力回满" if kind == "parry" else "完美闪避！+%d墨意") % int(ink_gain if reward_gate_ok else 0.0), 1.3)
	perfect_deflect_triggered.emit(kind, attacker)


func _trigger_parry_cold_flash() -> void:
	_parry_flash_count += 1
	_parry_screen_flash_timer = PARRY_FLASH_TIME
	if _parry_flash_rect != null:
		_parry_flash_rect.visible = true
		_parry_flash_rect.color = Color(0.80, 0.92, 1.0, _parry_screen_flash_peak)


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
	if execution_active:
		_end_execution()
	_play_anim("death", true)
	var timer: SceneTreeTimer = get_tree().create_timer(0.85, false)
	timer.timeout.connect(func() -> void:
		GameState.handle_player_death()
		var target_room: String = GameState.current_room_id
		var spawn_key: String = GameState.pending_spawn_key if not GameState.pending_spawn_key.is_empty() else "default"
		if target_room.is_empty() or DataLoader.get_room(target_room).is_empty():
			SceneRouter.go_to_hub("default")
		else:
			SceneRouter.go_to_room(target_room, spawn_key)
	)


func _update_locomotion_animation() -> void:
	if parry_phase != "none" or execution_active:
		return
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
