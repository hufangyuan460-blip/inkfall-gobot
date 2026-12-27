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

@onready var paper_doll_node: Node2D = $PaperDoll
@onready var sprite: AnimatedSprite2D = $PaperDoll/BaseBodyLayer
@onready var boots_layer: AnimatedSprite2D = $PaperDoll/BootsLayer
@onready var armor_layer: AnimatedSprite2D = $PaperDoll/ArmorLayer
@onready var head_acc_layer: AnimatedSprite2D = $PaperDoll/HeadAccLayer
@onready var cloak_sprite: AnimatedSprite2D = $PaperDoll/CapeLayer
@onready var weapon_hand_layer: Node2D = $PaperDoll/WeaponHandLayer
@onready var attack_hitbox: Area2D = $AttackHitbox
@onready var attack_shape: CollisionShape2D = $AttackHitbox/CollisionShape2D
@onready var weapon_mount: Node2D = $PaperDoll/WeaponHandLayer/HandSocket
@onready var weapon_sprite: Sprite2D = $PaperDoll/WeaponHandLayer/HandSocket/WeaponSprite
@onready var hand_grip_overlay: Sprite2D = $PaperDoll/WeaponHandLayer/HandSocket/HandGripOverlay
@onready var weapon_quality_fx: Node2D = $PaperDoll/WeaponHandLayer/HandSocket/WeaponQualityFx
@onready var back_equip_layer: Node2D = $PaperDoll/BackEquipLayer
@onready var back_socket: Node2D = $PaperDoll/BackEquipLayer/BackSocket
@onready var back_weapon_sprite: Sprite2D = $PaperDoll/BackEquipLayer/BackSocket/BackWeaponSprite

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
var _wake := preload("res://scripts/vfx/BladeWake.gd").new()
var _turn_lag := 0.0
var _landing := 0.0
var _airtime := 0.0
var _kick := 0.0
var _hurt_side := 0
var _stow_sound := false
var _slam_drawn := false
var _thrust_arc: InkSlashArc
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
# T-041：阴阳墨盘符文变体形态实机追踪（纯 JSON 驱动，零硬编码武器种类）
var last_skill_rune_morphology: Dictionary = {}
var rune_echo_slash_count: int = 0
var rune_aftershock_count: int = 0
var rune_shadow_detonate_count: int = 0
var rune_frost_ring_count: int = 0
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
var _cloth_light := Vector2(1.0, 0.0)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _micro_hint_panel: PanelContainer = null
var _micro_hint_label: Label = null
var _micro_hint_tween: Tween = null
var _micro_hint_raw: String = ""
var last_combo_pitch: float = 1.0
var last_hit_sfx_layers: Array = []
var last_hitstop_ms: int = 0

# ---- V9 两层武器攻击模板（招式归种类、强度归品质）状态 ----
# 通用程序化发力姿态档案：按模板数据的 pose_style 标签查表（不按武器种类分支）。
const POSE_PROFILES: Dictionary = {
	"slash": {"lean_windup": -2.0, "lean_active": 3.0, "rot_windup": -5.0, "rot_active": 7.0, "sx_windup": 0.96, "sx_active": 1.08, "sy_active": 0.94, "crouch": 0.0},
	"thrust": {"lean_windup": -4.0, "lean_active": 6.0, "rot_windup": -8.0, "rot_active": 4.0, "sx_windup": 0.94, "sx_active": 1.16, "sy_active": 0.90, "crouch": 0.6},
	"heavy_cleave": {"lean_windup": -5.0, "lean_active": 5.0, "rot_windup": -14.0, "rot_active": 11.0, "sx_windup": 0.90, "sx_active": 1.16, "sy_active": 0.90, "crouch": 2.0},
	"throw": {"lean_windup": -3.0, "lean_active": 2.0, "rot_windup": -6.0, "rot_active": 4.0, "sx_windup": 0.97, "sx_active": 1.06, "sy_active": 0.96, "crouch": 0.0},
	"slash_up": {"lean_windup": 2.0, "lean_active": -2.0, "rot_windup": 9.0, "rot_active": -8.0, "sx_windup": 0.98, "sx_active": 1.05, "sy_active": 1.04, "crouch": 1.0},
	"slash_lunge": {"lean_windup": -5.0, "lean_active": 8.0, "rot_windup": -12.0, "rot_active": 12.0, "sx_windup": 0.93, "sx_active": 1.16, "sy_active": 0.90, "crouch": 1.2},
	"spear_sweep_pose": {"lean_windup": -4.0, "lean_active": 4.0, "rot_windup": -10.0, "rot_active": 9.0, "sx_windup": 0.95, "sx_active": 1.10, "sy_active": 0.94, "crouch": 1.5},
	"heavy_sweep": {"lean_windup": -6.0, "lean_active": 6.0, "rot_windup": -15.0, "rot_active": 13.0, "sx_windup": 0.90, "sx_active": 1.18, "sy_active": 0.88, "crouch": 2.2},
	"hammer_swing": {"lean_windup": -6.0, "lean_active": 6.0, "rot_windup": -14.0, "rot_active": 12.0, "sx_windup": 0.91, "sx_active": 1.17, "sy_active": 0.89, "crouch": 2.0},
	"hammer_slam": {"lean_windup": -8.0, "lean_active": 9.0, "rot_windup": -18.0, "rot_active": 16.0, "sx_windup": 0.88, "sx_active": 1.20, "sy_active": 0.86, "crouch": 3.2},
}
const ATTACK_PHASE_NONE: String = "none"
const ATTACK_PHASE_WINDUP: String = "windup"
const ATTACK_PHASE_ACTIVE: String = "active"
const ATTACK_PHASE_RECOVERY: String = "recovery"

var _weapon_template: Dictionary = {}
var _template_type_id: String = ""
var _template_revision: int = -1
var _weapon_rarity: String = "common"
var _weapon_fx_profile: Dictionary = {}
var _attack_step_index: int = -1
var _attack_is_air: bool = false
var _attack_phase: String = ATTACK_PHASE_NONE
var _attack_windup: float = 0.0
var _attack_active: float = 0.0
var _attack_recovery: float = 0.0
var _attack_cancel_window: float = 0.0
var _attack_time_mult: float = 1.0
var last_projectile_fired: Dictionary = {}
var projectile_fire_count: int = 0
var last_attack_denied_reason: String = ""
var _unique_ember_fx: CPUParticles2D = null
# ---- V9.4 手持武器实时可视化挂载状态 ----
var _mount_config: Dictionary = {}
var _mount_glow: Sprite2D = null
var _mount_glow_shader: ShaderMaterial = null
var _mount_ember_motes: Array[Sprite2D] = []
var _mount_ember_count: int = 0
var _mount_glow_strength: float = 0.0
var _mount_glow_metric: float = 0.0
var _mount_glow_color: Color = Color.BLACK
var _mount_texture: Texture2D = null
var _mount_sprite_path: String = ""
var _mount_quality_level: int = 0
var _mount_current_angle_deg: float = 0.0
var _mount_current_offset: Vector2 = Vector2.ZERO
var _mount_current_thrust_px: float = 0.0
var _mount_attack_angle_deg: float = 0.0
var _mount_attack_offset: Vector2 = Vector2.ZERO
var _mount_used_rect: Rect2 = Rect2()
var _mount_grip_pivot_px: Vector2 = Vector2.ZERO
var _mount_grip_pivot_local_px: Vector2 = Vector2.ZERO
var _mount_base_orient_deg: float = 0.0
var _mount_native_length_px: float = 256.0
var _mount_effective_scale: float = 1.0
var _skin_hand_sockets: Dictionary = {}
var _skin_back_sockets: Dictionary = {}
var _skin_weapon_hand_z: Dictionary = {}
var _skin_def: Dictionary = {}
var _skin_frame_w: int = 128
var _skin_frame_h: int = 128
## ---- V9.7 纸娃娃分层驱动 + 双挂点（收背 Tween 0.16~0.24s，无滞留） ----
const WEAPON_SOCKET_HAND: String = "hand"
const WEAPON_SOCKET_BACK: String = "back"
const STOW_TWEEN_DURATION: float = 0.18
const STOW_TWEEN_MIN_DURATION: float = 0.15
const STOW_TWEEN_MAX_DURATION: float = 0.20
var paper_doll_rig: PaperDollRig = null
var _weapon_socket_mode: String = WEAPON_SOCKET_BACK
var _debug_hand_hold_until_ms: int = 0
var _stow_tween: Tween = null
var _stow_tween_active: bool = false
var _stow_tween_elapsed: float = 0.0
var _stow_tween_duration: float = STOW_TWEEN_DURATION
var _stow_progress: float = 0.0
var _stow_from_pos: Vector2 = Vector2.ZERO
var _stow_from_rot: float = 0.0
var _stow_to_pos: Vector2 = Vector2.ZERO
var _stow_to_rot: float = 0.0
var _stow_facing: int = 1
var _back_socket_local_current: Vector2 = Vector2.ZERO
var _back_sprite_visible: bool = false
var _mount_pixel_pivot_px: Vector2 = Vector2.ZERO
var _mount_sprite_size_px: Vector2 = Vector2.ZERO
var _mount_edge_normal_local: Vector2 = Vector2(0.0, 1.0)
var _mount_back_angle_deg: float = 50.0
var _mount_back_anchor_offset: Vector2 = Vector2.ZERO
var _mount_stow_mode: String = "back"
var _hand_edge_normal_world: Vector2 = Vector2(0.0, 1.0)
var _back_edge_normal_world: Vector2 = Vector2(0.0, 1.0)
var last_mount_attack_state: Dictionary = {}
var mount_refresh_count: int = 0
var _attack_shock_fired: bool = false
var last_shock_radius: float = 0.0
var last_shock_hits: Array = []
var shock_trigger_count: int = 0
var last_projectile_volley: Array = []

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
	_wake.name = "BladeWake"
	_wake.z_index = 3
	add_child(_wake)
	_rng.randomize()
	var active_skin_id: String = DataLoader.get_active_hero_skin_id()
	_flash_mat = CharacterSkinLoader.apply_skin(sprite, active_skin_id)
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("cloth_light", _cloth_light)
	_load_skin_hand_sockets(active_skin_id)
	_setup_paper_doll_rig()
	_sprite_base_pos = sprite.position
	_sprite_base_scale = sprite.scale
	_build_lantern_light()
	_build_parry_fx()
	_build_skill_iframe_fx()
	_build_weapon_mount_fx()
	refresh_paperdoll_layers()
	attack_hitbox.monitoring = false
	attack_hitbox.monitorable = false
	GameState.input_reset_requested.connect(_on_input_reset_requested)
	GameState.leveled_up.connect(_on_leveled_up)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	if not GameState.skill_wheel_changed.is_connected(_on_global_skill_wheel_changed):
		GameState.skill_wheel_changed.connect(_on_global_skill_wheel_changed)
	_build_micro_hint()
	if not InventorySystem.equipment_changed.is_connected(_on_equipment_changed):
		InventorySystem.equipment_changed.connect(_on_equipment_changed)
	_refresh_weapon_template(true)
	_play_anim("idle")


func _exit_tree() -> void:
	_cancel_stow_tween()
	GameState.reset_all_time_scale_and_pause("player_exit")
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
	if InventorySystem.equipment_changed.is_connected(_on_equipment_changed):
		InventorySystem.equipment_changed.disconnect(_on_equipment_changed)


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
	sb.bg_color = Color(0.035, 0.085, 0.12, 0.97)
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
	if _skill_iframe_tag_panel != null and _skill_iframe_tag_panel.visible:
		# Reserve the band between the 56 px body and the micro hint above it.
		var xf := get_global_transform_with_canvas()
		var tag_size := WorldHintClamp.measure(_skill_iframe_tag_panel)
		var pos := WorldHintClamp.clamp_top_left(xf.origin - Vector2(tag_size.x * 0.5, 74), tag_size)
		_skill_iframe_tag_panel.scale = Vector2.ONE / xf.get_scale()
		_skill_iframe_tag_panel.position = xf.affine_inverse() * pos.round()
	if _micro_hint_panel != null and _micro_hint_panel.visible:
		WorldHintClamp.apply(_micro_hint_panel, self, Vector2(-46.0, -76.0))
	if weapon_mount != null:
		if _is_attacking:
			# V9.7：process_priority=10 晚于 AnimatedSprite2D 帧推进后重算当前帧手锚点，实机出招全程握点误差 0.00px
			_update_weapon_pose(_attack_elapsed)
			if _attack_phase == ATTACK_PHASE_ACTIVE and weapon_sprite.visible and _mount_texture != null:
				if is_instance_valid(_thrust_arc):
					_thrust_arc.global_position = weapon_mount.global_position.round()
				var pose := str(_attack_data.get("pose_style", ""))
				if str(_attack_data.get("projectile_id", "")).is_empty():
					var tip := weapon_sprite.to_global(Vector2(_mount_sprite_size_px.x - _mount_pixel_pivot_px.x - 1.0, 0.0))
					_wake.sample(weapon_mount.global_position, tip, pose)
		else:
			_update_weapon_mount_passive()
	_update_weapon_layer_z()
	if paper_doll_rig != null:
		paper_doll_rig.sync_to_base()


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
	if _flash_mat != null:
		_flash_mat.set_shader_parameter("cloth_light", _cloth_light)
	_sprite_base_scale = sprite.scale
	_load_skin_hand_sockets(skin_id)
	_play_anim("idle", true)
	if weapon_mount != null and not _is_attacking:
		_update_weapon_mount_passive()


func _on_input_reset_requested(_reason: String) -> void:
	clear_all_inputs()


func clear_all_inputs() -> void:
	_turn_lag = 0.0
	_landing = 0.0
	_kick = 0.0
	_wake.reset()
	_wake.ground_age = 1.0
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
	if dir * facing < 0:
		_wake.reset()
	facing = 1 if dir >= 0 else -1
	sprite.flip_h = (facing < 0)
	_sync_hitbox_transform()
	if _stow_tween_active and facing != _stow_facing:
		_stow_facing = facing
		_stow_from_pos.x *= -1.0
		_stow_from_rot *= -1.0
		_stow_to_rot *= -1.0
		_apply_stow_progress(_stow_progress)
	if weapon_mount != null:
		if _is_attacking:
			# 朝向翻转瞬间同步左右镜像手/背挂点（误差 0.00px）
			_apply_mount_transform(_mount_current_angle_deg, _mount_current_thrust_px, _mount_current_offset)
			_apply_back_mount_transform()
		else:
			_update_weapon_mount_passive()
	if paper_doll_rig != null:
		paper_doll_rig.sync_to_base()


func _sync_hitbox_transform() -> void:
	var offset_x: float = float(_attack_data.get("hitbox_offset_x", 26.0))
	var offset_y: float = float(_attack_data.get("hitbox_offset_y", -18.0))
	attack_hitbox.position = Vector2(offset_x * facing, offset_y)
	var size_arr: Array = _attack_data.get("hitbox_size", [42.0, 42.0])
	if attack_shape.shape is RectangleShape2D and size_arr.size() >= 2:
		# 零近战框（远程暗器）用极小占位尺寸避免物理引擎报 0 面积，但实际近战判定被 projectile_id 短路
		(attack_shape.shape as RectangleShape2D).size = Vector2(maxf(0.5, float(size_arr[0])), maxf(0.5, float(size_arr[1])))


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
	# 举刀起手：优先使用专属 parry 帧，无则回退 attack1[0]
	var parry_anim: String = "parry" if (sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation("parry")) else "attack1"
	_set_sprite_frame_hold(parry_anim, 0)
	_spawn_parry_ghost(Vector2(-float(facing) * 4.0, 1.0), 0.32)
	_spawn_parry_ghost(Vector2(-float(facing) * 8.0, 2.0), 0.20)
	_spawn_parry_foot_dust()
	# V9.7 弹反/格挡瞬间打断收背 Tween 并切回 HandSocket；起手音按当前武器模板数据槽
	_ensure_hand_for_action()
	var guard_slot: String = str(_weapon_template.get("sfx_guard_tag", _weapon_template.get("sfx_swing_tag", "")))
	if not guard_slot.is_empty() and _has_weapon_sfx_slot(guard_slot):
		AudioManager.play_sfx_slot(guard_slot, {"pitch_mult": 1.0})
	else:
		var guard_fb: String = str(_weapon_template.get("sfx_fallback_pool", ""))
		if not guard_fb.is_empty() and AudioManager.SFX_POOLS.has(guard_fb):
			AudioManager.play_sfx(guard_fb, 0.05, -3.0)
	_update_parry_pose()
	_update_weapon_mount_passive()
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
	_ensure_hand_for_action()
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
	_update_weapon_mount_passive()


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

	_ensure_weapon_template_current()
	var steps: Array = _weapon_template.get("combo_steps", []) as Array
	if steps.is_empty():
		# 模板数据异常（无任何连击段）时安全退回旧基础攻击，绝不崩溃/卡死
		var fallback_data: Dictionary = DataLoader.get_attack("light_1")
		if fallback_data.is_empty():
			return
		_begin_attack_from_step(fallback_data, 0, false, false, false)
		return

	var want_plunge: bool = false
	var want_air: bool = false
	var candidate_step: int = 0
	# V8 仅接受轻击：任何非 light 输入均回落到普通轻击连段（保持既有行为）
	if not is_on_floor():
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			want_plunge = true
		else:
			want_air = true
			var air_steps: Array = _get_air_steps()
			candidate_step = _air_combo_step % maxi(1, air_steps.size())
	else:
		candidate_step = _combo_step % steps.size()

	var step_dict: Dictionary = {}
	var is_finisher: bool = false
	if want_plunge:
		step_dict = _get_plunge_step()
		is_finisher = true
	elif want_air:
		var air_steps2: Array = _get_air_steps()
		step_dict = air_steps2[candidate_step] as Dictionary
	else:
		step_dict = steps[candidate_step] as Dictionary
		is_finisher = (candidate_step >= steps.size() - 1)

	# 资源消耗（远程暗器按段 ink_cost 或模板 resource_cost 扣墨意）：在起手时统一扣除；不足则安全轻提示不生成不扣负
	var res_type: String = str(_weapon_template.get("resource_type", "none"))
	var res_cost: float = float(step_dict.get("ink_cost", _weapon_template.get("resource_cost", 0.0)))
	if res_cost > 0.0 and res_type == "ink_intent":
		if not GameState.consume_ink_intent(res_cost):
			_deny_weapon_attack("ink_intent", "墨意不足 · 无法催动暗器")
			return

	if want_air:
		_air_combo_step = candidate_step + 1
	elif not want_plunge:
		_combo_step = candidate_step + 1

	_begin_attack_from_step(step_dict, candidate_step, want_air, want_plunge, is_finisher)


func _begin_attack_from_step(step_dict: Dictionary, step_index: int, is_air: bool, is_plunge: bool, is_finisher: bool) -> void:
	var is_template_step: bool = step_dict.has("dmg_mult")
	var runtime: Dictionary = _build_step_runtime(step_dict, step_index, is_finisher or is_plunge) if is_template_step else step_dict.duplicate(true)
	last_attack_denied_reason = ""
	# V9.7 按下攻击瞬间打断收背 Tween 并切回 HandSocket（零延迟）
	_ensure_hand_for_action()
	_wake.reset()
	_thrust_arc = null
	_is_attacking = true
	_attack_step_index = step_index
	_attack_is_air = is_air
	_attack_data = runtime
	_attack_id = str(runtime.get("step_id", runtime.get("id", "light_1")))
	_attack_elapsed = 0.0
	_is_plunging = is_plunge
	_attack_phase = ATTACK_PHASE_WINDUP
	_attack_hit_active = false
	_attack_vfx_spawned = false
	_attack_shock_fired = false
	_slam_drawn = false
	last_shock_radius = 0.0
	last_shock_hits.clear()
	last_projectile_volley.clear()
	_hit_targets.clear()

	if is_template_step:
		_attack_windup = maxf(0.01, float(runtime.get("windup", 0.07)))
		_attack_active = maxf(0.01, float(runtime.get("active", 0.10)))
		_attack_recovery = maxf(0.0, float(runtime.get("recovery", 0.12)))
		_attack_cancel_window = maxf(0.0, float(runtime.get("cancel_window", 0.035)))
		var atk_spd: float = maxf(0.5, float(GameState.computed_stats.get("attack_speed", 1.0)))
		_attack_time_mult = clampf(1.0 / atk_spd, 0.72, 1.15)
		_attack_duration = (_attack_windup + _attack_active + _attack_recovery) * _attack_time_mult
		_combo_window_timer = float(_weapon_template.get("combo_reset_time", COMBO_RESET_TIME))
	else:
		# 旧 skills.json 动作数据兼容路径（旧存档/旧测零破坏）
		_attack_windup = 0.055
		_attack_active = 0.115
		_attack_recovery = 0.08
		_attack_cancel_window = 0.035
		_attack_time_mult = 1.0
		var base_dur: float = 0.31 if _attack_id == "light_4" else (0.28 if _attack_id == "light_3" else 0.25)
		var atk_spd2: float = maxf(0.5, float(GameState.computed_stats.get("attack_speed", 1.0)))
		_attack_time_mult = clampf(1.0 / atk_spd2, 0.72, 1.15)
		_attack_duration = base_dur * _attack_time_mult
		_combo_window_timer = COMBO_RESET_TIME

	_sync_hitbox_transform()

	var lunge: float = float(runtime.get("lunge_speed", runtime.get("lunge_vx", 75.0)))
	if is_plunge:
		velocity.y = 335.0
	else:
		if is_air:
			velocity.y = minf(velocity.y, -75.0)
		velocity.x = facing * lunge
	last_combo_pitch = float(COMBO_PITCH_STEPS.get(_attack_id, 1.0 + 0.04 * float(step_index)))
	if is_template_step:
		# V9.2/V9.6 每类武器独立配置槽（模板 sfx_swing_tag / 段级覆盖）；缺槽仅按模板 sfx_fallback_pool 数据回退，零硬编码剑声默认
		var swing_slot: String = _resolve_weapon_swing_slot(runtime)
		if not swing_slot.is_empty():
			AudioManager.play_sfx_slot(swing_slot, {"pitch_mult": last_combo_pitch})
		else:
			var fb_pool: String = str(_weapon_template.get("sfx_fallback_pool", ""))
			if not fb_pool.is_empty() and AudioManager.SFX_POOLS.has(fb_pool):
				AudioManager.play_sfx(fb_pool, 0.07, 0.0, last_combo_pitch * float(runtime.get("sfx_pitch", 1.0)))
	else:
		# 旧 skills.json 兼容路径：只播数据自带 sfx_tag，无默认剑声兜底
		var legacy_pool: String = str(runtime.get("sfx_pool", runtime.get("sfx_tag", "")))
		if not legacy_pool.is_empty() and AudioManager.SFX_POOLS.has(legacy_pool):
			AudioManager.play_sfx(legacy_pool, 0.07, 0.0, last_combo_pitch * float(runtime.get("sfx_pitch", 1.0)))
	_play_anim(str(runtime.get("animation", "attack1")), true)
	_update_weapon_pose(0.0)
	if _weapon_rarity == "unique" and not is_air:
		_spawn_unique_embers()
	attacked.emit(_attack_id, facing)


## V9.2 数据驱动音效槽解析（严禁按武器种类写死映射；全部读取模板字段/段级覆盖）
func _has_weapon_sfx_slot(slot: String) -> bool:
	if slot.is_empty():
		return false
	return not AudioManager.get_sfx_slot_def(slot).is_empty()


func _resolve_weapon_swing_slot(runtime: Dictionary) -> String:
	var step_direct: String = str(runtime.get("sfx_swing_tag", ""))
	if not step_direct.is_empty() and _has_weapon_sfx_slot(step_direct):
		return step_direct
	var step_slot: String = str(runtime.get("sfx_slot", ""))
	if not step_slot.is_empty() and _has_weapon_sfx_slot(step_slot):
		return step_slot
	var step_tag: String = str(runtime.get("sfx_tag", ""))
	if step_tag.contains(".") and _has_weapon_sfx_slot(step_tag):
		return step_tag
	var tpl_slot: String = str(_weapon_template.get("sfx_swing_tag", ""))
	if _has_weapon_sfx_slot(tpl_slot):
		return tpl_slot
	return ""


func _resolve_weapon_hit_slot() -> String:
	var step_hit: String = str(_attack_data.get("sfx_hit_slot", _attack_data.get("sfx_hit_tag", "")))
	if step_hit.contains(".") and _has_weapon_sfx_slot(step_hit):
		return step_hit
	var tpl_slot: String = str(_weapon_template.get("sfx_hit_tag", ""))
	if _has_weapon_sfx_slot(tpl_slot):
		return tpl_slot
	return ""


func _deny_weapon_attack(reason: String, hint: String) -> void:
	last_attack_denied_reason = reason
	show_micro_hint(hint, 1.2)
	AudioManager.play_sfx("ui_click", 0.05, -6.0, 0.86)


func _build_step_runtime(step_dict: Dictionary, step_index: int, is_finisher: bool) -> Dictionary:
	var out: Dictionary = step_dict.duplicate(true)
	out["step_index"] = step_index
	out["is_finisher"] = is_finisher
	out["template_step"] = true
	out["lunge_speed"] = float(step_dict.get("lunge_vx", 0.0))
	var hb_v: Variant = step_dict.get("hitbox_size", [0.0, 0.0])
	var hb: Array = hb_v as Array if typeof(hb_v) == TYPE_ARRAY else []
	out["hitbox_size"] = [float(hb[0]) if hb.size() >= 1 else 0.0, float(hb[1]) if hb.size() >= 2 else 0.0]
	var ho_v: Variant = step_dict.get("hitbox_offset", [0.0, 0.0])
	var ho: Array = ho_v as Array if typeof(ho_v) == TYPE_ARRAY else []
	out["hitbox_offset_x"] = float(ho[0]) if ho.size() >= 1 else 0.0
	out["hitbox_offset_y"] = float(ho[1]) if ho.size() >= 2 else 0.0
	out["poise_damage"] = 20.0 * float(step_dict.get("posture_mult", 1.0))
	var kb_v: Variant = step_dict.get("knockback", [100.0, -30.0])
	var kb: Array = kb_v as Array if typeof(kb_v) == TYPE_ARRAY else []
	out["knockback_x"] = float(kb[0]) if kb.size() >= 1 else 100.0
	out["knockback_y"] = float(kb[1]) if kb.size() >= 2 else -30.0
	out["shake_px"] = float(step_dict.get("shake", 2.6))
	out["crit_chance"] = float(step_dict.get("crit_chance", 0.20))
	out["crit_mult"] = float(step_dict.get("crit_mult", 1.65))
	out["sfx_pool"] = str(step_dict.get("sfx_tag", ""))
	out["arc_style"] = str(step_dict.get("vfx_arc_tag", "slash_down"))
	out["damage"] = float(step_dict.get("flat_damage", 0.0))
	return out


func _get_air_steps() -> Array:
	var ac_v: Variant = _weapon_template.get("air_combo_steps", null)
	if typeof(ac_v) == TYPE_ARRAY and not (ac_v as Array).is_empty():
		return ac_v as Array
	var single_v: Variant = _weapon_template.get("air_attack_step", null)
	if typeof(single_v) == TYPE_DICTIONARY and not (single_v as Dictionary).is_empty():
		return [single_v]
	return []


func _get_plunge_step() -> Dictionary:
	var pv: Variant = _weapon_template.get("plunge_step", null)
	if typeof(pv) == TYPE_DICTIONARY and not (pv as Dictionary).is_empty():
		return (pv as Dictionary).duplicate(true)
	var air_steps: Array = _get_air_steps()
	if not air_steps.is_empty():
		var d: Dictionary = (air_steps[0] as Dictionary).duplicate(true)
		d["step_id"] = "plunge"
		return d
	return {"step_id": "plunge", "windup": 0.07, "active": 0.12, "recovery": 0.14, "cancel_window": 0.04, "lunge_vx": 0.0, "hitbox_size": [64.0, 54.0], "hitbox_offset": [12.0, -6.0], "dmg_mult": 1.0, "flat_damage": 46.0, "posture_mult": 2.0, "hitstop_ms": 68, "shake": 5.4, "knockback": [150.0, -90.0], "hyper_armor": false, "breaks_shield": true, "projectile_id": "", "animation": "attack2", "pose_style": "heavy_cleave", "sfx_tag": "swing_heavy", "vfx_arc_tag": "slash_down"}


func _on_equipment_changed(slot_key: String, _instance_uid: String) -> void:
	if slot_key == "weapon":
		# 背包/兵刃槽热切换：立即刷新模板/判定框/刀光/投射物/纸娃娃武器层，无需重载场景
		_refresh_weapon_template(true)
		return
	# 护甲/靴子/头饰/披风：只替换对应纸娃娃层贴图（同网格同帧，不重载不移动角色）
	if slot_key in ["armor", "boots", "head", "cloak"]:
		refresh_paperdoll_layer(slot_key)


func _refresh_weapon_template(force: bool = false) -> void:
	var type_id: String = GameState.get_equipped_template_id()
	var rev: int = DataLoader.get_weapon_template_revision()
	if not force and type_id == _template_type_id and rev == _template_revision and not _weapon_template.is_empty():
		return
	_template_type_id = type_id
	_template_revision = rev
	_weapon_template = DataLoader.get_weapon_template(type_id)
	_weapon_rarity = GameState.get_equipped_weapon_rarity()
	_weapon_fx_profile = _build_weapon_fx_profile(_weapon_rarity)
	_mount_config = _mount_dict_from_template(_weapon_template)
	_combo_step = 0
	_air_combo_step = 0
	_combo_window_timer = 0.0
	_is_plunging = false
	if _is_attacking:
		_finish_attack()
	_attack_step_index = -1
	_attack_is_air = false
	_attack_id = ""
	var steps: Array = _weapon_template.get("combo_steps", []) as Array
	if not steps.is_empty():
		var first_step: Dictionary = steps[0] as Dictionary
		_attack_data = _build_step_runtime(first_step, 0, steps.size() == 1)
		_attack_step_index = 0
	else:
		_attack_data = {}
	_attack_shock_fired = false
	last_shock_radius = 0.0
	last_shock_hits.clear()
	_refresh_weapon_mount_sprite()
	_sync_hitbox_transform()
	queue_redraw()


func _ensure_weapon_template_current() -> void:
	if _weapon_template.is_empty():
		_refresh_weapon_template(true)
		return
	var type_id: String = GameState.get_equipped_template_id()
	var rev: int = DataLoader.get_weapon_template_revision()
	if type_id != _template_type_id or rev != _template_revision:
		_refresh_weapon_template(true)


func _build_weapon_fx_profile(rarity: String) -> Dictionary:
	var fx: Dictionary = DataLoader.get_rarity_fx(rarity)
	return {
		"rarity": rarity,
		"trail_mult": float(fx.get("trail_mult", 1.0)),
		"glow": float(fx.get("glow", 0.0)),
		"crimson_cracks": bool(fx.get("crimson_cracks", false)),
		"embers": bool(fx.get("embers", false)),
	}


func _spawn_unique_embers() -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	_unique_ember_fx = CPUParticles2D.new()
	_unique_ember_fx.name = "WeaponUniqueEmbers"
	_unique_ember_fx.global_position = global_position + Vector2(0.0, -22.0)
	_unique_ember_fx.z_index = 15
	_unique_ember_fx.texture = VfxTextures.get_spark_dot()
	_unique_ember_fx.amount = 12
	_unique_ember_fx.lifetime = 0.38
	_unique_ember_fx.one_shot = true
	_unique_ember_fx.explosiveness = 0.85
	_unique_ember_fx.direction = Vector2(float(facing), -0.5)
	_unique_ember_fx.spread = 52.0
	_unique_ember_fx.gravity = Vector2(0.0, -26.0)
	_unique_ember_fx.initial_velocity_min = 14.0
	_unique_ember_fx.initial_velocity_max = 44.0
	_unique_ember_fx.scale_amount_min = 0.4
	_unique_ember_fx.scale_amount_max = 1.0
	_unique_ember_fx.color = Color(0.95, 0.36, 0.24, 0.86)
	_unique_ember_fx.add_to_group("weapon_unique_embers")
	parent_node.add_child(_unique_ember_fx)
	_unique_ember_fx.emitting = true
	var tm: SceneTreeTimer = get_tree().create_timer(0.8, false)
	tm.timeout.connect(Callable(_unique_ember_fx, "queue_free"), CONNECT_ONE_SHOT)


## ---- V9 只读接口（测试/GM/UI 读取当前模板状态，无任何武器种类分支） ----
func get_weapon_template() -> Dictionary:
	_ensure_weapon_template_current()
	return _weapon_template.duplicate(true)


func get_weapon_template_type_id() -> String:
	_ensure_weapon_template_current()
	return _template_type_id


func get_combo_step_count() -> int:
	_ensure_weapon_template_current()
	return (_weapon_template.get("combo_steps", []) as Array).size()


func get_weapon_rarity() -> String:
	return _weapon_rarity


func get_weapon_fx_profile() -> Dictionary:
	return _weapon_fx_profile.duplicate(true)


func get_current_step_data() -> Dictionary:
	return _attack_data.duplicate(true)


func get_attack_phase() -> String:
	return _attack_phase


func get_attack_timing() -> Dictionary:
	return {
		"windup": _attack_windup,
		"active": _attack_active,
		"recovery": _attack_recovery,
		"cancel_window": _attack_cancel_window,
		"time_mult": _attack_time_mult,
		"elapsed": _attack_elapsed,
		"total": _attack_duration,
		"phase": _attack_phase,
		"step_index": _attack_step_index,
		"is_air": _attack_is_air,
		"is_plunging": _is_plunging,
		"is_finisher": _is_finisher_attack(),
	}


func get_weapon_vfx_tag() -> String:
	_ensure_weapon_template_current()
	var tag: String = str(_attack_data.get("vfx_arc_tag", ""))
	if not tag.is_empty():
		return tag
	var steps: Array = _weapon_template.get("combo_steps", []) as Array
	if not steps.is_empty():
		return str((steps[0] as Dictionary).get("vfx_arc_tag", ""))
	return ""


func get_weapon_projectile_id() -> String:
	_ensure_weapon_template_current()
	var pid: String = str(_attack_data.get("projectile_id", ""))
	if not pid.is_empty():
		return pid
	var steps: Array = _weapon_template.get("combo_steps", []) as Array
	if not steps.is_empty():
		return str((steps[0] as Dictionary).get("projectile_id", ""))
	return ""


func get_weapon_hitbox_preview() -> Dictionary:
	var hb: Array = _attack_data.get("hitbox_size", [0.0, 0.0]) as Array
	return {
		"size": [float(hb[0]) if hb.size() >= 1 else 0.0, float(hb[1]) if hb.size() >= 2 else 0.0],
		"offset": [float(_attack_data.get("hitbox_offset_x", 0.0)), float(_attack_data.get("hitbox_offset_y", 0.0))],
		"node_position": attack_hitbox.position,
		"shape_size": (attack_shape.shape as RectangleShape2D).size if attack_shape.shape is RectangleShape2D else Vector2.ZERO,
	}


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
	ghost.modulate = Color(0.48, 0.64, 0.66, 0.42)
	ghost.z_index = z_index - 1
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent_node.add_child(ghost)
	var tw: Tween = ghost.create_tween()
	tw.tween_property(ghost, "modulate:a", 0.0, 0.16)
	tw.parallel().tween_property(ghost, "position:x", ghost.position.x - 5.0 * facing, 0.16)
	tw.tween_callback(ghost.queue_free)


func _physics_process(delta: float) -> void:
	# V8.4 真时停：暂停期间世界物理彻底静止（模态）或仅保留轮盘输入（技能轮盘）
	if get_tree() != null and get_tree().paused and not (_skill_wheel_open and GameState.skill_wheel_active):
		velocity = Vector2.ZERO
		return
	_turn_lag = move_toward(_turn_lag,0.0,delta * 9.0)
	_landing = move_toward(_landing,0.0,delta * 7.5)
	_kick = move_toward(_kick,0.0,delta * 9.0)
	_tick_weapon_socket_auto()
	if not _is_attacking:
		_update_weapon_mount_passive()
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
	if not _is_attacking and weapon_mount != null:
		_update_weapon_mount_passive()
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
		sprite.modulate.a = 0.72 if (int(_invuln_timer * 22.0) % 2 == 0) else 1.0
	else:
		sprite.modulate.a = 1.0

	if is_on_floor():
		if not _was_on_floor:
			if _airtime >= 0.075:
				_landing = 1.0
				AudioManager.play_sfx("land_stone", 0.06, -5.0)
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
	_airtime = 0.0 if _was_on_floor else _airtime + delta

	if _hurt_timer > 0.0:
		var recoil := clampf(_hurt_timer / HURT_STAGGER_TIME, 0.0, 1.0)
		sprite.position.x = _sprite_base_pos.x + _hurt_side * roundf(3.0 * recoil * cos((1.0-recoil)*TAU*1.6))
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
		if axis != facing:
			_turn_lag = 1.0
		set_facing(axis)
		velocity.x = move_toward(velocity.x, float(axis) * effective_move_speed, 1100.0 * delta)
		if is_on_floor():
			_step_timer -= delta
			if _step_timer <= 0.0:
				_step_timer = 0.27
				AudioManager.play_sfx("step_stone", 0.06, -8.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
		_step_timer = 0.06

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			position.y += 2.5
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
		else:
			_kick = 1.0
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
	if parry_phase == "none" and _parry_bounce_timer <= 0.0:
		# Compress about the feet on landing and stretch on takeoff. The rig
		# copies this pose, while the collision shape stays at native size.
		var spring := sin(_landing * PI) * 0.065 - _kick * 0.036
		sprite.scale = _sprite_base_scale * Vector2(1.0 + spring * 0.6 - _turn_lag * 0.040, 1.0 - spring)
		sprite.position = _sprite_base_pos + Vector2(-facing * _turn_lag * 1.7, 0)
		sprite.rotation = deg_to_rad(-facing * (_turn_lag * 3.0 + _kick * 1.6))
	if not _is_attacking and weapon_mount != null:
		_update_weapon_mount_passive()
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
	var has_parry_anim: bool = sprite.sprite_frames != null and sprite.sprite_frames.has_animation("parry")
	match parry_phase:
		"raise":
			# 举刀架挡 0.08s：起手轻微拉伸 → 下沉挤压
			var p: float = 1.0 - clampf(_parry_raise_timer / PARRY_RAISE_TIME, 0.0, 1.0)
			_set_sprite_frame_hold("parry" if has_parry_anim else "attack1", 0)
			var stretch: float = sin(p * PI)
			sx = _sprite_base_scale.x * (1.0 - 0.035 * stretch + 0.12 * p)
			sy = _sprite_base_scale.y * (1.0 + 0.065 * stretch - 0.12 * p)
			pos = _sprite_base_pos + Vector2(-float(facing) * 2.2 * p, 1.5 * p)
			rot = deg_to_rad(-5.0 * float(facing) * p)
			_set_blade_glint(0.25 + 0.38 * p, Vector2(float(facing) * 8.0, -24.0), -30.0 * float(facing))
		"hold":
			# 维持微沉架势：身体后倾下沉 + 刀身斜横胸前反光 + 呼吸微颤
			_set_sprite_frame_hold("parry" if has_parry_anim else "attack1", 0 if has_parry_anim else 2)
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
			_set_sprite_frame_hold("parry" if has_parry_anim else "attack1", 0)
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
	var skill_id_str: String = str(skill_def.get("id", ""))
	var st: Dictionary = GameState.computed_stats
	var yy_state: Dictionary = SkillBoardSystem.get_yin_yang_state()
	var yy_stats: Dictionary = yy_state.get("resonance_stats", {}) as Dictionary
	var skill_dmg_mult: float = 1.0 + float(yy_stats.get("skill_dmg_bonus", 0.0))
	var atk_bonus: int = int(st.get("attack", 0))
	var base_dmg: int = int(round((float(skill_def.get("flat_damage", 40)) + float(atk_bonus) * float(skill_def.get("attack_scaling", 1.0))) * skill_dmg_mult))
	var crit_ch: float = clampf(0.20 + float(st.get("crit_chance", 0.0)) + float(skill_def.get("crit_bonus", 0.0)), 0.0, 0.95)
	var crit_m: float = 1.65 + float(st.get("crit_damage", 0.0))
	var rune_def: Dictionary = GameState.get_equipped_rune_def_for_skill(skill_id_str)
	var morph_key: String = str(rune_def.get("morphology_key", ""))
	var rune_params: Dictionary = rune_def.get("params", {}) as Dictionary
	last_skill_rune_morphology = {
		"skill_id": skill_id_str,
		"rune_id": str(rune_def.get("id", "")),
		"morphology_key": morph_key,
		"spawned_count": 0,
	}
	var anim_name: String = str(skill_def.get("animation", "attack2"))
	if anim_name != "idle":
		_play_anim(anim_name, true)
	var skill_cat: String = str(skill_def.get("category", ""))
	var cat_slot_ok: bool = AudioManager.play_sfx_slot_for_category(skill_cat)
	if not cat_slot_ok:
		var sk_pool: String = str(skill_def.get("sfx_pool", ""))
		if not sk_pool.is_empty() and AudioManager.SFX_POOLS.has(sk_pool):
			AudioManager.play_sfx(sk_pool, 0.06)

	var parent_node: Node = get_parent()
	match behavior:
		"projectile_wave":
			if parent_node != null:
				if morph_key == "split_wave":
					var fwd_cnt: int = maxi(1, int(rune_params.get("forward_waves", 2)))
					var bwd_cnt: int = maxi(0, int(rune_params.get("backward_waves", 1)))
					var w_dmg: int = maxi(4, int(round(float(base_dmg) * float(rune_params.get("wave_dmg_mult", 0.72)))))
					var step_off: float = float(rune_params.get("offset_x", 18.0))
					var total_spawned: int = 0
					for i_f in range(fwd_cnt):
						var p_f: InkSkillProjectile = InkSkillProjectile.new()
						p_f.setup(skill_def, facing, global_position + Vector2(float(facing) * (18.0 + float(i_f) * step_off), -24.0 + float(i_f) * 3.0), w_dmg, crit_ch, crit_m)
						parent_node.add_child(p_f)
						total_spawned += 1
					for i_b in range(bwd_cnt):
						var p_b: InkSkillProjectile = InkSkillProjectile.new()
						p_b.setup(skill_def, -facing, global_position + Vector2(float(-facing) * (18.0 + float(i_b) * step_off), -24.0), w_dmg, crit_ch, crit_m)
						parent_node.add_child(p_b)
						total_spawned += 1
					last_skill_rune_morphology["spawned_count"] = total_spawned
				elif morph_key == "fan_needles":
					var angles: Array = rune_params.get("fan_angles_deg", [-18.0, -9.0, 0.0, 9.0, 18.0]) as Array
					var n_spd: float = float(rune_params.get("needle_speed", 385.0))
					var n_dmg: int = maxi(4, int(round(float(base_dmg) * float(rune_params.get("needle_dmg_mult", 0.55)))))
					for ang_v in angles:
						var p_n: InkSkillProjectile = InkSkillProjectile.new()
						p_n.setup_angled(skill_def, facing, global_position + Vector2(float(facing) * 16.0, -24.0), float(ang_v), n_spd, n_dmg, crit_ch, crit_m, "needle")
						parent_node.add_child(p_n)
					last_skill_rune_morphology["spawned_count"] = angles.size()
				else:
					var proj: InkSkillProjectile = InkSkillProjectile.new()
					proj.setup(skill_def, facing, global_position + Vector2(facing * 18.0, -24.0), base_dmg, crit_ch, crit_m)
					parent_node.add_child(proj)
					last_skill_rune_morphology["spawned_count"] = 1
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
			if morph_key == "frost_slow_ring":
				var f_rad: float = float(rune_params.get("frost_radius", 152.0))
				var f_slow: float = float(rune_params.get("slow_factor", 0.55))
				var f_dur: float = float(rune_params.get("slow_duration", 3.2))
				var f_poise: float = counter_poise * float(rune_params.get("poise_mult", 1.85))
				var f_dmg: int = maxi(8, int(round(float(base_dmg) * float(rune_params.get("frost_dmg_mult", 0.7)))))
				var frosted: int = _trigger_rune_frost_ring(global_position, f_rad, f_dmg, f_poise, f_slow, f_dur)
				rune_frost_ring_count += 1
				last_skill_rune_morphology["spawned_count"] = 1
				last_skill_rune_morphology["affected_enemies"] = frosted
				GameState.toast_requested.emit("寒渊凝霜 · 霜环扩散并滞缓敌势")
			else:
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
			if morph_key == "shadow_return":
				var det_pos: Vector2 = global_position
				var det_delay: float = maxf(0.08, float(rune_params.get("detonate_delay", 0.28)))
				var det_rad: float = float(rune_params.get("detonate_radius", 78.0))
				var det_dmg: int = maxi(8, int(round(float(base_dmg) * float(rune_params.get("detonate_dmg_mult", 0.85)))))
				var det_poise: float = float(rune_params.get("poise_bonus", 22.0))
				_skill_dash_translate(float(-facing) * dash_dist * 0.45)
				_schedule_rune_shadow_detonation(det_pos, det_delay, det_rad, det_dmg, det_poise)
				last_skill_rune_morphology["spawned_count"] = 1
				last_skill_rune_morphology["detonate_pos"] = det_pos

		"shockwave_slam":
			_spawn_skill_vfx(behavior, skill_def, global_position)
			var range_x2: float = float(skill_def.get("range_x", 108.0))
			var range_y2: float = float(skill_def.get("range_y", 64.0))
			_apply_skill_aoe_damage(global_position, range_x2, range_y2, base_dmg, crit_ch, crit_m, skill_def, float(skill_def.get("stagger_sec", 0.75)))
			GameState.trigger_screen_shake(float(skill_def.get("shake_px", 6.5)), Vector2(facing, 0.4))
			if morph_key == "aftershock_ring":
				var as_delay: float = maxf(0.08, float(rune_params.get("aftershock_delay", 0.26)))
				var as_rad: float = float(rune_params.get("aftershock_radius", 138.0))
				var as_dmg: int = maxi(10, int(round(float(base_dmg) * float(rune_params.get("aftershock_dmg_mult", 0.75)))))
				var as_poise: float = float(rune_params.get("aftershock_poise", 36.0))
				_schedule_rune_aftershock(global_position, as_delay, as_rad, as_dmg, as_poise)
				last_skill_rune_morphology["spawned_count"] = 1
				last_skill_rune_morphology["aftershock_radius"] = as_rad

		"execute_verdict":
			_spawn_skill_vfx(behavior, skill_def, global_position)
			var range_x3: float = float(skill_def.get("range_x", 96.0))
			var range_y3: float = float(skill_def.get("range_y", 64.0))
			_apply_skill_aoe_damage(global_position, range_x3, range_y3, base_dmg, crit_ch, crit_m, skill_def, 0.35)
			GameState.trigger_screen_shake(float(skill_def.get("shake_px", 6.8)), Vector2(facing, -0.3))

	_maybe_trigger_echo_verdict(base_dmg)
	active_skill_used.emit(skill_id_str, behavior)
	return true


func _trigger_rune_frost_ring(center: Vector2, radius: float, dmg: int, poise_dmg: float, slow_factor: float, slow_dur: float) -> int:
	var parent_node: Node = get_parent()
	if parent_node != null:
		var vfx: InkSkillVfx = InkSkillVfx.new()
		vfx.global_position = center
		vfx.setup("shockwave_slam", facing, "#5ba8a0", "#b8f6ff")
		parent_node.add_child(vfx)
	var hit_cnt: int = 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node2D) or not is_instance_valid(node):
			continue
		var en: Node2D = node as Node2D
		if en.global_position.distance_to(center) > radius:
			continue
		if en.has_method("take_hit"):
			en.call("take_hit", dmg, Vector2(signf(en.global_position.x - center.x) * 85.0, -35.0), false, facing)
		if en.has_method("take_poise_damage"):
			en.call("take_poise_damage", poise_dmg)
		if en.has_method("apply_frost_slow"):
			en.call("apply_frost_slow", slow_factor, slow_dur)
		hit_cnt += 1
	return hit_cnt


func _schedule_rune_shadow_detonation(pos: Vector2, delay_sec: float, radius: float, dmg: int, poise_dmg: float) -> void:
	var tm: SceneTreeTimer = get_tree().create_timer(delay_sec, false)
	tm.timeout.connect(func() -> void:
		if not is_instance_valid(self) or get_parent() == null:
			return
		rune_shadow_detonate_count += 1
		var vfx: InkSkillVfx = InkSkillVfx.new()
		vfx.global_position = pos
		vfx.setup("execute_verdict", facing, "#d84e3c", "#ffd6a0")
		get_parent().add_child(vfx)
		AudioManager.play_sfx("hit_heavy_thud", 0.08, -1.5)
		GameState.trigger_screen_shake(4.5, Vector2(float(facing), -0.2))
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			var en: Node2D = node as Node2D
			if en.global_position.distance_to(pos) <= radius:
				if en.has_method("take_hit"):
					en.call("take_hit", dmg, Vector2(float(facing) * 110.0, -45.0), true, facing)
				if en.has_method("take_poise_damage"):
					en.call("take_poise_damage", poise_dmg)
	, CONNECT_ONE_SHOT)


func _schedule_rune_aftershock(pos: Vector2, delay_sec: float, radius: float, dmg: int, poise_dmg: float) -> void:
	var tm: SceneTreeTimer = get_tree().create_timer(delay_sec, false)
	tm.timeout.connect(func() -> void:
		if not is_instance_valid(self) or get_parent() == null:
			return
		rune_aftershock_count += 1
		var vfx: InkSkillVfx = InkSkillVfx.new()
		vfx.global_position = pos
		vfx.setup("shockwave_slam", facing, "#d49b4b", "#ffe2a2")
		get_parent().add_child(vfx)
		AudioManager.play_sfx("hit_poise_break", 0.08, -2.0)
		GameState.trigger_screen_shake(5.2, Vector2(0.0, 0.8))
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			var en: Node2D = node as Node2D
			if en.global_position.distance_to(pos) <= radius:
				if en.has_method("take_hit"):
					en.call("take_hit", dmg, Vector2(signf(en.global_position.x - pos.x) * 135.0, -55.0), false, facing)
				if en.has_method("take_poise_damage"):
					en.call("take_poise_damage", poise_dmg)
	, CONNECT_ONE_SHOT)


func _maybe_trigger_echo_verdict(ref_dmg: int) -> void:
	var echo_rune: Dictionary = GameState.get_equipped_rune_def_for_skill("combat_echo")
	if echo_rune.is_empty() or str(echo_rune.get("morphology_key", "")) != "delayed_echo_slash":
		return
	var ep: Dictionary = echo_rune.get("params", {}) as Dictionary
	var e_delay: float = maxf(0.08, float(ep.get("echo_delay", 0.22)))
	var e_range: float = float(ep.get("echo_range", 116.0))
	var e_dmg: int = maxi(8, int(round(float(ref_dmg) * float(ep.get("echo_dmg_mult", 0.68)))))
	var e_poise: float = float(ep.get("echo_poise", 20.0))
	var snap_pos: Vector2 = global_position
	var snap_facing: int = facing
	last_skill_rune_morphology["echo_scheduled"] = true
	var tm: SceneTreeTimer = get_tree().create_timer(e_delay, false)
	tm.timeout.connect(func() -> void:
		if not is_instance_valid(self) or get_parent() == null:
			return
		rune_echo_slash_count += 1
		var arc: InkSlashArc = InkSlashArc.new()
		arc.global_position = snap_pos + Vector2(float(snap_facing) * 20.0, -24.0)
		arc.setup(snap_facing, "slash_down", true, true)
		get_parent().add_child(arc)
		AudioManager.play_sfx("dash_whoosh", 0.08, -2.5)
		for node in get_tree().get_nodes_in_group("enemies"):
			if not (node is Node2D) or not is_instance_valid(node):
				continue
			var en: Node2D = node as Node2D
			var dx: float = (en.global_position.x - snap_pos.x) * float(snap_facing)
			if dx >= -18.0 and dx <= e_range and absf(en.global_position.y - snap_pos.y) <= 68.0:
				if en.has_method("take_hit"):
					en.call("take_hit", e_dmg, Vector2(float(snap_facing) * 90.0, -30.0), true, snap_facing)
				if en.has_method("take_poise_damage"):
					en.call("take_poise_damage", e_poise)
	, CONNECT_ONE_SHOT)


func _begin_skill_cast(skill_def: Dictionary, slot_index: int) -> void:
	var dur: float = clampf(float(skill_def.get("cast_duration", 0.42)), 0.24, 0.85)
	_ensure_hand_for_action()
	_is_casting_skill = true
	_update_weapon_layer_z()
	_update_weapon_mount_passive()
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
	var w: float = _attack_windup * _attack_time_mult
	var a: float = _attack_active * _attack_time_mult
	var r: float = _attack_recovery * _attack_time_mult
	var cw: float = _attack_cancel_window * _attack_time_mult
	var active_start: float = w
	var active_end: float = w + a
	var proj_id: String = str(_attack_data.get("projectile_id", ""))
	var has_melee: bool = proj_id.is_empty() and _has_melee_box()

	if _attack_elapsed >= active_start and not _attack_vfx_spawned:
		_attack_vfx_spawned = true
		_spawn_slash_arc(false)
		if not proj_id.is_empty():
			_fire_weapon_projectile(proj_id)

	if has_melee:
		if _attack_elapsed >= active_start and _attack_elapsed <= active_end:
			if not _attack_hit_active:
				_attack_hit_active = true
				attack_hitbox.monitoring = true
			_check_attack_hits()
			if not _attack_shock_fired and float(_attack_data.get("shock_radius", 0.0)) > 0.0:
				_trigger_step_shock()
		elif _attack_hit_active:
			_attack_hit_active = false
			attack_hitbox.monitoring = false
	elif _attack_hit_active:
		_attack_hit_active = false
		attack_hitbox.monitoring = false

	_update_weapon_pose(_attack_elapsed)
	if _attack_shock_fired and not _slam_drawn and is_on_floor() and _attack_elapsed >= w + a * 0.66:
		_slam_drawn = true
		var impact := weapon_sprite.to_global(Vector2(_mount_sprite_size_px.x - _mount_pixel_pivot_px.x - 10.0, 0))
		_wake.slam(Vector2(impact.x, global_position.y), last_shock_radius)

	if not _buffered_attack.is_empty() and _attack_elapsed >= active_end + minf(cw, r):
		_finish_attack(true)
		_consume_buffered_attack()
		# A rejected follow-up (e.g. insufficient ink) is still the end of the chain.
		if not _is_attacking and not _is_weapon_hand_required() and not _is_debug_hand_held():
			_start_stow_tween()
		return

	if _attack_elapsed >= w + a + r:
		_finish_attack()


func _finish_attack(chain: bool = false) -> void:
	var natural_end := _is_attacking and _attack_elapsed >= _attack_duration - 0.0001
	_is_attacking = false
	_attack_hit_active = false
	_is_plunging = false
	_attack_phase = ATTACK_PHASE_NONE
	attack_hitbox.monitoring = false
	_hit_targets.clear()
	if sprite != null and not execution_active and parry_phase == "none":
		sprite.position = _sprite_base_pos
		sprite.rotation = 0.0
		sprite.scale = _sprite_base_scale
	# V9.7 平 A/连招尾段结束且无续招缓存：立刻启动 0.16~0.24s 丝滑收背 Tween；有 buffered 则不收背直接续招
	if chain:
		return
	if _buffered_attack.is_empty() and not _is_weapon_hand_required() and not _is_debug_hand_held():
		_start_stow_tween()
		_stow_sound = natural_end and _stow_tween_active
	else:
		_update_weapon_mount_passive()


func _has_melee_box() -> bool:
	var hb: Variant = _attack_data.get("hitbox_size", [0.0, 0.0])
	if typeof(hb) != TYPE_ARRAY:
		return false
	var arr: Array = hb as Array
	if arr.size() < 2:
		return false
	return float(arr[0]) > 0.0 and float(arr[1]) > 0.0


func _is_finisher_attack() -> bool:
	# 旧 skills.json 4 段动作数据兼容（旧存档/旧测）：light_4 / plunge 视为终结
	if _is_plunging or _attack_id == "plunge" or _attack_id == "light_4":
		return true
	if not _is_attacking:
		return false
	if _attack_is_air:
		return false
	var steps: Array = _weapon_template.get("combo_steps", []) as Array
	if not steps.is_empty() and _attack_step_index >= steps.size() - 1 and _attack_step_index >= 0:
		return true
	return false


func _fire_weapon_projectile(proj_id: String) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var def: Dictionary = DataLoader.get_projectile_def(proj_id)
	if def.is_empty():
		return
	var dmg: int = GameState.compute_weapon_step_damage(_attack_data, false)
	var st: Dictionary = GameState.computed_stats
	var dash_crit: float = float(st.get("dash_crit_bonus", 0.0)) if _dash_crit_timer > 0.0 else 0.0
	var crit_ch: float = clampf(float(_attack_data.get("crit_chance", 0.20)) + float(st.get("crit_chance", 0.0)) + dash_crit, 0.0, 0.95)
	var crit_m: float = float(_attack_data.get("crit_mult", 1.65)) + float(st.get("crit_damage", 0.0))
	var proj_hit_slot: String = _resolve_weapon_hit_slot()
	var volley_count: int = clampi(int(_attack_data.get("projectile_count", 1)), 1, 5)
	var spread_deg: float = maxf(0.0, float(_attack_data.get("spread_deg", 0.0)))
	var spread_angles_v: Variant = _attack_data.get("spread_angles", null)
	var spread_angles: Array = spread_angles_v as Array if typeof(spread_angles_v) == TYPE_ARRAY else []
	if not spread_angles.is_empty():
		volley_count = clampi(maxi(volley_count, spread_angles.size()), 1, 5)
	var pierce_override: int = int(_attack_data.get("pierce_count", -1))
	if pierce_override < 0 and _attack_data.has("pierce"):
		pierce_override = 3 if bool(_attack_data.get("pierce", false)) else 0
	last_projectile_volley.clear()
	for i in range(volley_count):
		var angle_deg: float = 0.0
		if i < spread_angles.size():
			angle_deg = float(spread_angles[i])
		elif volley_count > 1:
			angle_deg = lerpf(-spread_deg * 0.5, spread_deg * 0.5, float(i) / float(volley_count - 1))
		var proj: WeaponProjectile = WeaponProjectile.new()
		proj.name = "WeaponProjectile_%s" % proj_id if volley_count == 1 else ("WeaponProjectile_%s_%d" % [proj_id, i])
		var muzzle_x: float = float(def.get("muzzle_x", 14.0))
		proj.setup(def, _attack_data, facing, global_position + Vector2(float(facing) * muzzle_x, -24.0), dmg, crit_ch, crit_m, proj_id, angle_deg, pierce_override)
		if not proj_hit_slot.is_empty():
			proj.set("_hit_sfx_slot", proj_hit_slot)
			proj.set_meta("hit_sfx_slot", proj_hit_slot)
		parent_node.add_child(proj)
		projectile_fire_count += 1
		var effective_pierce: int = int(proj.get("_pierce"))
		var info: Dictionary = {
			"projectile_id": proj_id,
			"damage": dmg,
			"speed": float(def.get("speed", 430.0)),
			"lifetime": float(def.get("lifetime", 0.62)),
			"pierce": effective_pierce,
			"pierce_count": effective_pierce,
			"size": def.get("size", [12.0, 5.0]),
			"color_hex": str(def.get("color_hex", "#c9d6dc")),
			"hit_sfx_tag": str(def.get("hit_sfx_tag", "hit_flesh")),
			"hit_sfx_slot": proj_hit_slot,
			"angle_deg": angle_deg,
			"volley_index": i,
			"volley_count": volley_count,
			"spread_deg": spread_deg,
			"node": proj,
		}
		last_projectile_volley.append(info)
		last_projectile_fired = info


func _update_weapon_pose(elapsed: float) -> void:
	if sprite == null:
		return
	var pose: String = str(_attack_data.get("pose_style", "slash"))
	var prof: Dictionary = POSE_PROFILES.get(pose, POSE_PROFILES["slash"]) as Dictionary
	var w: float = maxf(0.001, _attack_windup * _attack_time_mult)
	var a: float = maxf(0.001, _attack_active * _attack_time_mult)
	var r: float = maxf(0.001, _attack_recovery * _attack_time_mult)
	var lean: float = 0.0
	var rot: float = 0.0
	var sx: float = 1.0
	var sy: float = 1.0
	var crouch: float = 0.0
	if elapsed < w:
		var u: float = clampf(elapsed / w, 0.0, 1.0)
		var e: float = sin(u * PI * 0.5)
		lean = float(prof.get("lean_windup", -2.0)) * e
		rot = float(prof.get("rot_windup", -5.0)) * e
		sx = lerpf(1.0, float(prof.get("sx_windup", 0.96)), e)
		sy = lerpf(1.0, 1.0 - (1.0 - float(prof.get("sy_active", 0.94))) * 0.6, e)
		crouch = float(prof.get("crouch", 0.0)) * e
		_attack_phase = ATTACK_PHASE_WINDUP
	elif elapsed < w + a:
		var u2: float = clampf((elapsed - w) / a, 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - u2, 2.0)
		lean = lerpf(float(prof.get("lean_windup", -2.0)) * 0.35, float(prof.get("lean_active", 3.0)), e2)
		rot = lerpf(float(prof.get("rot_windup", -5.0)) * 0.3, float(prof.get("rot_active", 7.0)), e2)
		sx = lerpf(float(prof.get("sx_windup", 0.96)), float(prof.get("sx_active", 1.08)), e2)
		sy = float(prof.get("sy_active", 0.94))
		crouch = float(prof.get("crouch", 0.0)) * (1.0 - e2 * 0.5)
		_attack_phase = ATTACK_PHASE_ACTIVE
	else:
		var u3: float = clampf((elapsed - w - a) / r, 0.0, 1.0)
		var e3: float = 1.0 - pow(1.0 - u3, 2.0)
		lean = lerpf(float(prof.get("lean_active", 3.0)), 0.0, e3)
		rot = lerpf(float(prof.get("rot_active", 7.0)), 0.0, e3)
		sx = lerpf(float(prof.get("sx_active", 1.08)), 1.0, e3)
		sy = lerpf(float(prof.get("sy_active", 0.94)), 1.0, e3)
		_attack_phase = ATTACK_PHASE_RECOVERY
	sprite.position = _sprite_base_pos + Vector2(float(facing) * lean, crouch)
	sprite.rotation = deg_to_rad(rot * float(facing))
	sprite.scale = Vector2(_sprite_base_scale.x * sx, _sprite_base_scale.y * sy)
	_update_weapon_mount_attack(elapsed, w, a, r)


func _vec2_from_variant(v: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if typeof(v) == TYPE_VECTOR2:
		return v as Vector2
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = v as Array
		if arr.size() >= 2:
			return Vector2(float(arr[0]), float(arr[1]))
	return fallback


func _load_skin_hand_sockets(skin_id: String) -> void:
	_skin_hand_sockets = {}
	_skin_frame_w = 128
	_skin_frame_h = 128
	var dl_node: Node = get_node_or_null("/root/DataLoader")
	if dl_node == null or not dl_node.has_method("get_skin"):
		return
	var skin: Dictionary = dl_node.call("get_skin", skin_id) as Dictionary
	if skin.is_empty():
		return
	_skin_def = skin.duplicate(true)
	_skin_weapon_hand_z = {}
	var whz_v: Variant = skin.get("weapon_hand_z", null)
	if typeof(whz_v) == TYPE_DICTIONARY:
		_skin_weapon_hand_z = (whz_v as Dictionary).duplicate(true)
	_skin_frame_w = maxi(1, int(skin.get("frame_width", 128)))
	_skin_frame_h = maxi(1, int(skin.get("frame_height", 128)))
	var hs_v: Variant = skin.get("hand_sockets", null)
	if typeof(hs_v) == TYPE_DICTIONARY:
		_skin_hand_sockets = (hs_v as Dictionary).duplicate(true)
	_skin_back_sockets = {}
	var bs_v: Variant = skin.get("back_sockets", null)
	if typeof(bs_v) == TYPE_DICTIONARY:
		_skin_back_sockets = (bs_v as Dictionary).duplicate(true)


func _build_hand_grip_overlay_texture() -> ImageTexture:
	var img: Image = Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var hi: Color = Color(0.961, 0.749, 0.573, 1.0)      # #f5bf92
	var mid: Color = Color(0.729, 0.576, 0.455, 1.0)     # #ba9374
	var sh: Color = Color(0.522, 0.369, 0.290, 1.0)      # #855e4a
	var rim: Color = Color(0.310, 0.220, 0.192, 0.92)    # soft wrist/knuckle shadow
	img.set_pixel(0, 0, mid)
	img.set_pixel(1, 0, hi)
	img.set_pixel(2, 0, mid)
	img.set_pixel(0, 1, hi)
	img.set_pixel(1, 1, hi)
	img.set_pixel(2, 1, sh)
	img.set_pixel(0, 2, sh)
	img.set_pixel(1, 2, sh)
	img.set_pixel(2, 2, rim)
	return ImageTexture.create_from_image(img)


func _mount_default_config() -> Dictionary:
	return {
		"grip_pivot": [0.25, 0.50],
		"hand_offset": [9.5, -26.5],
		"target_length_px": 36.0,
		"mount_scale": 1.0,
		"idle_angle": -38.0,
		"guard_angle": -78.0,
		"guard_offset": [0.0, 0.0],
		"fx_anchors": [[0.42, 0.0], [0.64, 0.0], [0.82, 0.0]],
		"back_angle": 50.0,
		"back_anchor_offset": [0.0, 0.0],
		"stow_mode": "back",
		"edge_normal_local": [0.0, 1.0],
	}


func _mount_dict_from_template(tpl: Dictionary) -> Dictionary:
	var out: Dictionary = _mount_default_config()
	var mv: Variant = tpl.get("mount", null)
	if typeof(mv) == TYPE_DICTIONARY:
		for k in (mv as Dictionary).keys():
			out[k] = (mv as Dictionary)[k]
	# V9.6 数据驱动朝向/背负元数据（模板 orientation 块；零按武器种类硬编码分支）
	var ov: Variant = tpl.get("orientation", null)
	if typeof(ov) == TYPE_DICTIONARY:
		var o: Dictionary = ov as Dictionary
		if o.has("back_angle"):
			out["back_angle"] = float(o.get("back_angle", 50.0))
		if o.has("back_anchor_offset"):
			out["back_anchor_offset"] = o.get("back_anchor_offset", [0.0, 0.0])
		if o.has("stow_mode"):
			out["stow_mode"] = str(o.get("stow_mode", "back"))
		if o.has("edge_normal_local"):
			out["edge_normal_local"] = o.get("edge_normal_local", [0.0, 1.0])
	return out


func _build_weapon_mount_fx() -> void:
	if weapon_mount == null or weapon_sprite == null:
		return
	_mount_config = _mount_default_config()
	weapon_mount.z_index = 0
	weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_sprite.centered = false
	weapon_sprite.region_enabled = false
	if back_socket != null:
		back_socket.z_index = 3
		back_socket.position = Vector2.ZERO
	if back_weapon_sprite != null:
		back_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		back_weapon_sprite.centered = false
		back_weapon_sprite.region_enabled = false
		back_weapon_sprite.z_as_relative = true
		back_weapon_sprite.z_index = -1
		back_weapon_sprite.visible = false
	if hand_grip_overlay != null:
		hand_grip_overlay.texture = _build_hand_grip_overlay_texture()
		hand_grip_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hand_grip_overlay.centered = true
		hand_grip_overlay.position = Vector2.ZERO
		hand_grip_overlay.z_index = 2
		hand_grip_overlay.visible = true
	if weapon_quality_fx == null:
		return
	if _mount_glow == null:
		_mount_glow = Sprite2D.new()
		_mount_glow.name = "WeaponQualityGlow"
		_mount_glow.centered = false
		_mount_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_mount_glow.z_index = -1
		_mount_glow.visible = false
		_mount_glow_shader = ShaderMaterial.new()
		var sp: String = "res://shaders/weapon_quality_outline.gdshader"
		if ResourceLoader.exists(sp):
			_mount_glow_shader.shader = load(sp) as Shader
		_mount_glow.material = _mount_glow_shader
		weapon_quality_fx.add_child(_mount_glow)
	if _mount_ember_motes.is_empty():
		for i in range(5):
			var mote: Sprite2D = Sprite2D.new()
			mote.name = "WeaponEmberMote_%d" % i
			mote.texture = VfxTextures.get_spark_dot()
			mote.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			mote.z_index = 1
			var mm: CanvasItemMaterial = CanvasItemMaterial.new()
			mm.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			mote.material = mm
			mote.scale = Vector2(0.44, 0.44)
			mote.visible = false
			weapon_quality_fx.add_child(mote)
			_mount_ember_motes.append(mote)


func _refresh_weapon_mount_sprite() -> void:
	if weapon_mount == null or weapon_sprite == null:
		return
	var iid: String = ""
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null and inv.has_method("get_equipped_instance"):
		var got: Variant = inv.call("get_equipped_instance", "weapon")
		if typeof(got) == TYPE_DICTIONARY:
			iid = str((got as Dictionary).get("item_id", ""))
	var def: Dictionary = {}
	if iid.is_empty():
		var gs: Node = get_node_or_null("/root/GameState")
		if gs != null and gs.has_method("get_equipped_weapon_def"):
			var got_def: Variant = gs.call("get_equipped_weapon_def")
			if typeof(got_def) == TYPE_DICTIONARY:
				def = got_def as Dictionary
				iid = str(def.get("id", ""))
	else:
		def = DataLoader.get_item(iid)
	# V9.6 唯一来源：items.json pixel_sprite_path（由 gear_patterns 与背包图标同源生成）
	# 严格禁止直接复用未像素化的高清背包图标 / 旧 mount_*.png 作为手持或背负贴图。
	var path: String = str(def.get("pixel_sprite_path", ""))
	if path.is_empty():
		path = str(def.get("mount_sprite_path", ""))
	if not path.contains("weapons_pixel/") or not path.ends_with("_pixel.png"):
		path = ""
	_mount_sprite_path = path
	_mount_texture = null
	if not path.is_empty() and ResourceLoader.exists(path):
		_mount_texture = load(path) as Texture2D
	weapon_sprite.texture = _mount_texture
	weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_sprite.centered = false
	weapon_sprite.region_enabled = false
	weapon_sprite.region_rect = Rect2()

	var tex_size: Vector2 = Vector2(1.0, 1.0)
	if _mount_texture != null:
		tex_size = Vector2(float(_mount_texture.get_width()), float(_mount_texture.get_height()))
	_mount_sprite_size_px = tex_size
	_mount_used_rect = Rect2(Vector2.ZERO, tex_size)
	var gp_px: Vector2 = Vector2(tex_size.x * 0.25, tex_size.y * 0.50)
	var gp_v: Variant = _mount_config.get("grip_pivot", def.get("pixel_grip_pivot_px"))
	if typeof(gp_v) == TYPE_ARRAY and (gp_v as Array).size() >= 2:
		gp_px = _vec2_from_variant(gp_v, gp_px)
	_mount_grip_pivot_px = gp_px
	_mount_grip_pivot_local_px = gp_px
	_mount_pixel_pivot_px = gp_px
	_mount_base_orient_deg = 0.0
	# T-043 Batch3：武器贴图升级为 2× 精修像素（scale=0.5 渲染 → 屏幕逻辑尺寸/握点与 T-042 100% 一致）
	_mount_native_length_px = maxf(1.0, maxf(tex_size.x, tex_size.y) * 0.5)
	_mount_effective_scale = 0.5
	weapon_sprite.position = Vector2.ZERO
	weapon_sprite.offset = -gp_px
	weapon_sprite.rotation = 0.0
	weapon_sprite.scale = Vector2(0.5, 0.5)
	if back_weapon_sprite != null:
		back_weapon_sprite.texture = _mount_texture
		back_weapon_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		back_weapon_sprite.centered = false
		back_weapon_sprite.region_enabled = false
		back_weapon_sprite.region_rect = Rect2()
		back_weapon_sprite.position = Vector2.ZERO
		back_weapon_sprite.offset = -gp_px
		back_weapon_sprite.rotation = 0.0
		back_weapon_sprite.scale = Vector2(0.5, 0.5) * float(_mount_config.get("back_scale", 1.0))
	_mount_back_angle_deg = float(_mount_config.get("back_angle_deg", 135.0))
	_mount_back_anchor_offset = _vec2_from_variant(_mount_config.get("back_pivot", [0.0, 0.0]), Vector2.ZERO)
	_mount_stow_mode = str(_mount_config.get("stow_mode", "back"))
	_mount_edge_normal_local = _vec2_from_variant(_mount_config.get("edge_normal_local", [0.0, 1.0]), Vector2(0.0, 1.0))
	if _mount_edge_normal_local.length() < 0.001:
		_mount_edge_normal_local = Vector2(0.0, 1.0)
	_mount_edge_normal_local = _mount_edge_normal_local.normalized()
	if _mount_glow != null:
		_mount_glow.texture = _mount_texture
		_mount_glow.region_enabled = false
		_mount_glow.region_rect = Rect2()
		_mount_glow.centered = false
		_mount_glow.position = weapon_sprite.position
		_mount_glow.offset = weapon_sprite.offset
		_mount_glow.rotation = 0.0
		_mount_glow.scale = Vector2(0.5, 0.5)
		_mount_glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# V9.7 品质色板 shader（同款不同品质只改色板/微光，不改贴图与动作）
	var item_palette: String = ""
	if not def.is_empty():
		item_palette = str(def.get("palette_id", ""))
	if item_palette.is_empty():
		item_palette = _weapon_rarity
	PaletteUtil.apply_to_canvas_item(weapon_sprite, item_palette)
	PaletteUtil.apply_to_canvas_item(back_weapon_sprite, item_palette)
	# One material and one physical size across both sockets. Only pose and grip change.
	if back_weapon_sprite != null:
		weapon_sprite.material = back_weapon_sprite.material
		weapon_sprite.scale = back_weapon_sprite.scale
	_refresh_weapon_quality_fx(_mount_native_length_px)
	mount_refresh_count += 1
	# V9.7 换装/读档若非出招/弹反/技能/处决瞬间，立即背挂（无手中滞留）
	if not _is_weapon_hand_required():
		_cancel_stow_tween()
		_debug_hand_hold_until_ms = 0
		_weapon_socket_mode = WEAPON_SOCKET_BACK
	_update_weapon_mount_passive()


func _refresh_weapon_quality_fx(target_len: float) -> void:
	var glow_amt: float = float(_weapon_fx_profile.get("glow", 0.0))
	_mount_quality_level = 0
	if glow_amt > 0.0:
		if glow_amt < 0.15:
			_mount_quality_level = 1
		elif glow_amt < 0.25:
			_mount_quality_level = 2
		elif glow_amt < 0.4:
			_mount_quality_level = 3
		else:
			_mount_quality_level = 4
	_mount_glow_strength = 0.0
	_mount_glow_metric = 0.0
	_mount_glow_color = Color(0.0, 0.0, 0.0, 0.0)
	_mount_ember_count = 0
	if _mount_quality_level == 1:
		_mount_glow_color = Color(0.58, 0.74, 0.84, 0.46)
		_mount_glow_strength = 0.28
	elif _mount_quality_level == 2:
		_mount_glow_color = Color(0.55, 0.78, 0.92, 0.52)
		_mount_glow_strength = 0.40
	elif _mount_quality_level == 3:
		_mount_glow_color = Color(0.96, 0.70, 0.34, 0.74)
		_mount_glow_strength = 0.58
		_mount_ember_count = 2
	elif _mount_quality_level == 4:
		_mount_glow_color = Color(0.96, 0.40, 0.28, 0.86)
		_mount_glow_strength = 0.78
		_mount_ember_count = 4
	_mount_glow_metric = _mount_glow_color.a * _mount_glow_strength
	if _mount_glow != null:
		_mount_glow.texture = _mount_texture
		_mount_glow.region_enabled = weapon_sprite.region_enabled if weapon_sprite != null else false
		_mount_glow.region_rect = weapon_sprite.region_rect if weapon_sprite != null else Rect2()
		_mount_glow.position = weapon_sprite.position if weapon_sprite != null else Vector2.ZERO
		_mount_glow.offset = weapon_sprite.offset if weapon_sprite != null else Vector2.ZERO
		_mount_glow.rotation = weapon_sprite.rotation if weapon_sprite != null else 0.0
		_mount_glow.scale = weapon_sprite.scale if weapon_sprite != null else Vector2.ONE
		_mount_glow.visible = _mount_quality_level > 0 and _mount_texture != null
		if _mount_glow_shader != null:
			_mount_glow_shader.set_shader_parameter("outline_color", _mount_glow_color)
			_mount_glow_shader.set_shader_parameter("outline_strength", _mount_glow_strength)
			_mount_glow_shader.set_shader_parameter("outline_radius", clampf(0.9 / maxf(0.05, _mount_effective_scale), 1.0, 7.0))
	var grip_frac: float = clampf(_mount_grip_pivot_local_px.x / maxf(1.0, _mount_used_rect.size.x), 0.1, 0.5)
	var anchors_v: Variant = _mount_config.get("fx_anchors", [])
	var anchors: Array = anchors_v as Array if typeof(anchors_v) == TYPE_ARRAY else []
	var active_motes: int = mini(mini(_mount_ember_count, _mount_ember_motes.size()), anchors.size())
	for i in range(_mount_ember_motes.size()):
		var mote: Sprite2D = _mount_ember_motes[i]
		if i >= active_motes or i >= anchors.size():
			mote.visible = false
			continue
		var uv_v: Variant = anchors[i]
		var uv: Array = uv_v as Array if typeof(uv_v) == TYPE_ARRAY else [0.6, 0.0]
		var u: float = float(uv[0]) if uv.size() >= 1 else 0.6
		var v: float = float(uv[1]) if uv.size() >= 2 else 0.0
		var base_pos: Vector2 = Vector2((u - grip_frac) * target_len, v * target_len * 0.35)
		mote.set_meta("base_pos", base_pos)
		mote.position = base_pos
		if _mount_quality_level == 3:
			mote.modulate = Color(0.98, 0.70, 0.34, 0.84)
			mote.scale = Vector2(0.38, 0.38)
		else:
			mote.modulate = Color(0.98, 0.40, 0.26, 0.90) if i % 2 == 0 else Color(1.0, 0.66, 0.32, 0.86)
			mote.scale = Vector2(0.44, 0.44)
		mote.visible = true
	_mount_ember_count = active_motes
	_update_quality_fx_anim()


func _update_quality_fx_anim() -> void:
	if _mount_ember_count <= 0:
		return
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for i in range(_mount_ember_count):
		if i >= _mount_ember_motes.size():
			break
		var mote: Sprite2D = _mount_ember_motes[i]
		if not mote.visible:
			continue
		var base_v: Variant = mote.get_meta("base_pos", mote.position)
		var base_pos: Vector2 = base_v as Vector2 if typeof(base_v) == TYPE_VECTOR2 else mote.position
		var ph: float = float(i) * 1.73
		mote.position = base_pos + Vector2(sin(t * 2.2 + ph) * 0.85, -absf(sin(t * 1.8 + ph)) * 1.25)
		var c: Color = mote.modulate
		var a: float = 0.62 + 0.30 * (0.5 + 0.5 * sin(t * 3.4 + ph))
		mote.modulate = Color(c.r, c.g, c.b, a)


## V9.5 逐动画帧手部像素锚点：严格跟随 AnimatedSprite2D 的当前动画帧/翻转/攻防形变，零悬浮误差。
func get_current_hand_socket_local() -> Vector2:
	var anim_name: String = str(sprite.animation) if sprite != null else "idle"
	var frame_idx: int = sprite.frame if sprite != null else 0
	var px: float = 73.5
	var py: float = 85.5
	var arr_v: Variant = _skin_hand_sockets.get(anim_name, _skin_hand_sockets.get("idle", null))
	if typeof(arr_v) == TYPE_ARRAY and not (arr_v as Array).is_empty():
		var arr: Array = arr_v as Array
		var idx: int = clampi(frame_idx, 0, arr.size() - 1)
		var pt: Vector2 = _vec2_from_variant(arr[idx], Vector2(px, py))
		px = pt.x
		py = pt.y
	var flip_sign: float = -1.0 if (sprite != null and sprite.flip_h) else 1.0
	var raw_x: float = (px - float(_skin_frame_w) * 0.5) * flip_sign
	var raw_y: float = (py - float(_skin_frame_h) * 0.5) + (sprite.offset.y if sprite != null else -48.0)
	if sprite != null:
		return sprite.transform * Vector2(raw_x, raw_y)
	return Vector2(raw_x, raw_y)


func get_hand_socket_global_pos() -> Vector2:
	return to_global(get_current_hand_socket_local())


func _effective_weapon_z(node: CanvasItem) -> int:
	# Equipment diagnostics are relative to the player, independent of room depth.
	if node == null or node == self:
		return 0
	if node.z_as_relative and node.get_parent() is CanvasItem:
		return _effective_weapon_z(node.get_parent() as CanvasItem) + node.z_index
	return int(node.z_index)


func _basis_normal(node: Node2D, local_n: Vector2) -> Vector2:
	if node == null:
		return local_n
	var v: Vector2 = node.transform.basis_xform(local_n)
	if v.length() < 0.0001:
		return local_n
	return v.normalized()


func get_current_back_socket_local() -> Vector2:
	return _back_anchor(false)


func idle_back_transform() -> Transform2D:
	return Transform2D(deg_to_rad(_mount_back_angle_deg), _back_anchor(true))


func _back_anchor(preview: bool) -> Vector2:
	var anim_name: String = str(sprite.animation) if sprite != null else "idle"
	var frame_idx: int = sprite.frame if sprite != null else 0
	if preview:
		anim_name = "idle"
		frame_idx = 0
	var px: float = 64.1
	var py: float = 67.0
	var arr_v: Variant = _skin_back_sockets.get(anim_name, _skin_back_sockets.get("idle", null))
	if typeof(arr_v) == TYPE_ARRAY and not (arr_v as Array).is_empty():
		var arr: Array = arr_v as Array
		var idx: int = clampi(frame_idx, 0, arr.size() - 1)
		var pt: Vector2 = _vec2_from_variant(arr[idx], Vector2(px, py))
		px = pt.x
		py = pt.y
	var flip_sign: float = -1.0 if (sprite != null and sprite.flip_h) else 1.0
	if preview:
		var ps: Vector2 = Vector2(absf(_sprite_base_scale.x), absf(_sprite_base_scale.y))
		return (Vector2(px, py) - Vector2(_skin_frame_w, _skin_frame_h) * 0.5 + sprite.offset) * ps + _mount_back_anchor_offset
	var raw_x: float = (px - float(_skin_frame_w) * 0.5) * flip_sign
	var raw_y: float = (py - float(_skin_frame_h) * 0.5) + (sprite.offset.y if sprite != null else -96.0)
	var base_pt: Vector2 = sprite.transform * Vector2(raw_x, raw_y) if sprite != null else Vector2(raw_x, raw_y)
	return base_pt + Vector2(_mount_back_anchor_offset.x * float(facing), _mount_back_anchor_offset.y)


func get_back_socket_global_pos() -> Vector2:
	return to_global(get_current_back_socket_local())


func get_back_weapon_grip_global_pos() -> Vector2:
	if back_weapon_sprite != null:
		return back_weapon_sprite.to_global(back_weapon_sprite.offset + _mount_pixel_pivot_px)
	if back_socket != null:
		return back_socket.global_position
	return global_position


func get_hand_hold_remaining_ms() -> int:
	return maxi(0, _debug_hand_hold_until_ms - Time.get_ticks_msec())


func get_weapon_socket_mode() -> String:
	return _weapon_socket_mode


func is_weapon_stowed() -> bool:
	return _weapon_socket_mode == WEAPON_SOCKET_BACK and _back_sprite_visible and not weapon_mount.visible


func _is_debug_hand_held() -> bool:
	return _debug_hand_hold_until_ms > Time.get_ticks_msec()


func _is_weapon_hand_required() -> bool:
	if _is_attacking:
		return true
	if parry_phase != "none" or _is_blocking or _parry_recover_timer > 0.0:
		return true
	if execution_active or GameState.execution_active:
		return true
	if _is_casting_skill or _skill_iframe_active:
		return true
	if _hurt_timer > 0.0:
		return true
	return false


func _weapon_hand_active() -> bool:
	return _is_weapon_hand_required() or _is_debug_hand_held() or _stow_tween_active


func _ensure_hand_for_action() -> void:
	_cancel_stow_tween()
	_update_weapon_layer_z()
	_weapon_socket_mode = WEAPON_SOCKET_HAND
	_stow_tween_active = false
	_stow_tween_elapsed = 0.0


func _start_stow_tween() -> void:
	if weapon_mount == null or _mount_texture == null:
		_weapon_socket_mode = WEAPON_SOCKET_BACK
		_refresh_weapon_socket_visibility(false)
		return
	_cancel_stow_tween()
	_stow_facing = facing
	_stow_from_pos = weapon_mount.position
	_stow_from_rot = deg_to_rad(_mount_current_angle_deg * float(facing))
	_stow_to_pos = get_current_back_socket_local()
	_stow_to_rot = deg_to_rad(_mount_back_angle_deg * float(facing))
	_stow_tween_duration = clampf(STOW_TWEEN_DURATION, STOW_TWEEN_MIN_DURATION, STOW_TWEEN_MAX_DURATION)
	_stow_tween_elapsed = 0.0
	_stow_progress = 0.0
	_stow_tween_active = true
	_weapon_socket_mode = WEAPON_SOCKET_HAND
	# 过渡期间同一 active 武器 sprite 从 HandSocket 平滑移动到 BackSocket 姿态（ease_out）
	weapon_mount.position = _stow_from_pos
	weapon_mount.rotation = _stow_from_rot
	weapon_mount.scale = Vector2(float(facing), 1.0)
	if weapon_sprite != null:
		weapon_sprite.position = Vector2.ZERO
		weapon_sprite.visible = true
	if hand_grip_overlay != null:
		hand_grip_overlay.visible = false
	if back_weapon_sprite != null:
		back_weapon_sprite.visible = false
	if weapon_mount != null:
		weapon_mount.visible = true
	if weapon_quality_fx != null:
		weapon_quality_fx.visible = false
	if _stow_tween != null and _stow_tween.is_valid():
		_stow_tween.kill()
	_stow_tween = create_tween()
	# Begin on the finishing physics tick. Keep progress linear so elapsed is real
	# animation time, and apply one ease to the pose, never two nested eases.
	_stow_tween.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	var lead := minf(get_physics_process_delta_time(), _stow_tween_duration * 0.1)
	var start := lead / _stow_tween_duration
	_apply_stow_progress(start)
	_stow_tween.tween_method(_apply_stow_progress, start, 1.0, _stow_tween_duration - lead)
	_stow_tween.tween_callback(_finish_stow_tween)


func _apply_stow_progress(v: float) -> void:
	_stow_progress = clampf(v, 0.0, 1.0)
	_stow_tween_elapsed = _stow_progress * _stow_tween_duration
	if not _stow_tween_active or weapon_mount == null:
		return
	_stow_to_pos = get_current_back_socket_local()
	var p := 1.0 - (1.0 - _stow_progress) * (1.0 - _stow_progress)
	var lift := sin(PI * p)
	weapon_mount.position = _stow_from_pos.lerp(_stow_to_pos, p) + Vector2(-2.0 * facing, -5.0) * lift
	weapon_mount.rotation = lerp_angle(_stow_from_rot, _stow_to_rot, p)
	# Once the hilt clears the shoulder, the blade passes behind the body.
	_update_weapon_layer_z()
	weapon_mount.scale = Vector2(float(_stow_facing), 1.0)
	if weapon_sprite != null:
		weapon_sprite.position = Vector2.ZERO
		weapon_sprite.visible = true
	if back_weapon_sprite != null:
		back_weapon_sprite.visible = false
	if weapon_mount != null:
		weapon_mount.visible = true
	if hand_grip_overlay != null:
		hand_grip_overlay.visible = false


func _finish_stow_tween() -> void:
	if _stow_sound and not _is_dead and not _is_weapon_hand_required():
		AudioManager.play_sfx("jump_cloth", 0.035, -11.5, 1.28)
	_stow_sound = false
	_stow_tween_active = false
	_stow_tween = null
	_stow_tween_elapsed = _stow_tween_duration
	_stow_progress = 1.0
	_update_weapon_layer_z()
	_weapon_socket_mode = WEAPON_SOCKET_BACK
	_update_weapon_mount_passive()


func _cancel_stow_tween() -> void:
	_stow_sound = false
	if _stow_tween != null and _stow_tween.is_valid():
		_stow_tween.kill()
	_stow_tween = null
	_stow_tween_active = false
	_stow_tween_elapsed = 0.0
	_stow_progress = 0.0


func _tick_weapon_socket_auto() -> void:
	if _debug_hand_hold_until_ms > 0 and not _is_debug_hand_held():
		_debug_hand_hold_until_ms = 0
	if _stow_tween_active:
		if _is_weapon_hand_required() or _is_debug_hand_held():
			_ensure_hand_for_action()
		return
	if _weapon_socket_mode == WEAPON_SOCKET_HAND and not _is_weapon_hand_required() and not _is_debug_hand_held():
		_start_stow_tween()


func debug_hold_weapon_in_hand_ms(duration_ms: int = 5000) -> void:
	_debug_hand_hold_until_ms = Time.get_ticks_msec() + maxi(0, duration_ms)
	_ensure_hand_for_action()
	_update_weapon_mount_passive()


func debug_expire_hand_hold() -> void:
	_debug_hand_hold_until_ms = 0
	_cancel_stow_tween()
	_weapon_socket_mode = WEAPON_SOCKET_BACK
	_update_weapon_mount_passive()


func get_stow_tween_info() -> Dictionary:
	return {
		"active": _stow_tween_active,
		"duration": _stow_tween_duration,
		"elapsed": _stow_tween_elapsed,
		"progress": _stow_progress,
	}


func is_stow_tween_active() -> bool:
	return _stow_tween_active


## ---- V9.7 纸娃娃分层驱动 ----
func set_lamp_exposure(side: float) -> void:
	var lighting := Vector2(1.0, snappedf(side, 0.025))
	if lighting == _cloth_light:
		return
	_cloth_light = lighting
	_set_body_shader_value("cloth_light", lighting)


func _set_body_shader_value(key: StringName, value: Variant) -> void:
	for part: AnimatedSprite2D in [sprite, boots_layer, armor_layer, head_acc_layer, cloak_sprite]:
		if part.material is ShaderMaterial:
			part.material.set_shader_parameter(key, value)


func _setup_paper_doll_rig() -> void:
	var layers: Dictionary = {
		"boots": boots_layer,
		"armor": armor_layer,
		"head": head_acc_layer,
		"cloak": cloak_sprite,
	}
	paper_doll_rig = PaperDollRig.new()
	paper_doll_rig.setup(sprite, layers, _skin_def)
	# 层序：BackEquip(-2) < Base(0) < Boots(1) < Armor(2) < Head(3) < WeaponHand(4)
	back_equip_layer.z_index = -4
	sprite.z_index = 0
	boots_layer.z_index = 1
	armor_layer.z_index = 2
	head_acc_layer.z_index = 3
	weapon_hand_layer.z_index = 4
	weapon_hand_layer.z_as_relative = true
	cloak_sprite.z_index = -3
	# The sling passes over the cloth but stays behind the body.
	back_weapon_sprite.z_index = -1
	back_socket.z_index = 3


func refresh_paperdoll_layers() -> void:
	if paper_doll_rig == null:
		return
	for slot_key in ["armor", "boots", "head", "cloak"]:
		refresh_paperdoll_layer(slot_key)


func refresh_paperdoll_layer(slot_key: String) -> void:
	if paper_doll_rig == null:
		return
	var vis: Dictionary = {}
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null and inv.has_method("get_slot_visual"):
		var v: Variant = inv.call("get_slot_visual", slot_key)
		if typeof(v) == TYPE_DICTIONARY:
			vis = v as Dictionary
	var sheet: String = str(vis.get("paperdoll_sheet", ""))
	var item_id: String = str(vis.get("item_id", ""))
	var ok: bool = paper_doll_rig.set_layer_for_slot(slot_key, item_id, sheet)
	if ok:
		var layer_key: String = str(PaperDollRig.LAYER_FOR_SLOT.get(slot_key, slot_key))
		var node: AnimatedSprite2D = paper_doll_rig.get_layer_node(layer_key)
		if node != null:
			var pal: String = str(vis.get("palette_id", "common"))
			if node.visible:
				PaletteUtil.apply_to_canvas_item(node, pal).set_shader_parameter("cloth_light", _cloth_light)
			elif node.material is ShaderMaterial:
				PaletteUtil.apply_to_canvas_item(node, "common")


func get_paper_doll_state() -> Dictionary:
	if paper_doll_rig == null:
		return {"rig_ready": false}
	var out: Dictionary = paper_doll_rig.get_sync_state()
	out["rig_ready"] = true
	var nodes: Dictionary = {
		"BackEquipLayer": back_equip_layer,
		"BaseBodyLayer": sprite,
		"BootsLayer": boots_layer,
		"ArmorLayer": armor_layer,
		"HeadAccLayer": head_acc_layer,
		"WeaponHandLayer": weapon_hand_layer,
		"CapeLayer": cloak_sprite,
	}
	var structure: Dictionary = {}
	for nm in nodes.keys():
		var n: CanvasItem = nodes[nm] as CanvasItem
		if n == null:
			continue
		var o: Dictionary = {
			"exists": true,
			"z_index": n.z_index,
			"texture_filter": int(n.texture_filter),
		}
		if n is AnimatedSprite2D:
			var asp: AnimatedSprite2D = n as AnimatedSprite2D
			o["is_animated"] = true
			o["offset"] = asp.offset
			o["position"] = asp.position
			o["scale"] = asp.scale
			o["flip_h"] = asp.flip_h
			o["visible"] = asp.visible
			if asp.sprite_frames != null and asp.sprite_frames.has_animation(asp.animation):
				var cnt: int = asp.sprite_frames.get_frame_count(asp.animation)
				o["frame_count"] = cnt
				if cnt > 0:
					o["canvas_size"] = asp.sprite_frames.get_frame_texture(asp.animation, 0).get_size()
		structure[nm] = o
	out["structure"] = structure
	out["frame"] = sprite.frame
	out["animation"] = str(sprite.animation)
	out["foot_baseline_y"] = paper_doll_rig.get_foot_baseline_local_y()
	out["layer_sheets"] = {
		"armor": paper_doll_rig.get_layer_sheet("armor"),
		"boots": paper_doll_rig.get_layer_sheet("boots"),
		"head": paper_doll_rig.get_layer_sheet("head"),
		"cloak": paper_doll_rig.get_layer_sheet("cloak"),
	}
	return out


func _update_weapon_layer_z() -> void:
	if weapon_hand_layer == null or sprite == null:
		return
	var z: int = 4
	var anim_name: String = str(sprite.animation)
	var arr_v: Variant = _skin_weapon_hand_z.get(anim_name, null)
	if typeof(arr_v) == TYPE_ARRAY and not (arr_v as Array).is_empty():
		var arr: Array = arr_v as Array
		z = int(arr[clampi(sprite.frame, 0, arr.size() - 1)])
	if parry_phase != "none" or _is_casting_skill:
		z = 4
	weapon_hand_layer.z_index = -1 if _stow_tween_active and _stow_progress >= 0.38 else z


func get_weapon_hand_z_schedule() -> Dictionary:
	return _skin_weapon_hand_z.duplicate(true)


func get_weapon_grip_global_pos() -> Vector2:
	if weapon_sprite != null and is_zero_approx(_mount_current_thrust_px):
		return weapon_sprite.to_global(Vector2.ZERO)
	if weapon_mount != null:
		return weapon_mount.global_position
	return global_position


func _apply_mount_transform(angle_deg: float, thrust_slide_px: float = 0.0, logical_offset: Vector2 = Vector2.ZERO) -> void:
	if weapon_mount == null:
		return
	_mount_current_angle_deg = angle_deg
	_mount_current_offset = logical_offset
	_mount_current_thrust_px = thrust_slide_px
	weapon_mount.position = get_current_hand_socket_local()
	weapon_mount.scale = Vector2(float(facing), 1.0)
	weapon_mount.rotation = deg_to_rad(angle_deg * float(facing))
	if weapon_sprite != null:
		weapon_sprite.position = Vector2(thrust_slide_px, 0.0)
	if _mount_glow != null and weapon_sprite != null:
		_mount_glow.position = weapon_sprite.position
	if hand_grip_overlay != null:
		hand_grip_overlay.rotation = deg_to_rad(-angle_deg)
	_hand_edge_normal_world = _basis_normal(weapon_mount, _mount_edge_normal_local)


func _apply_back_mount_transform() -> void:
	if back_socket == null:
		return
	var local_pos: Vector2 = get_current_back_socket_local()
	_back_socket_local_current = local_pos
	back_socket.visible = true
	back_socket.position = local_pos
	back_socket.scale = Vector2(float(facing), 1.0)
	back_socket.rotation = deg_to_rad(_mount_back_angle_deg * float(facing))
	_back_edge_normal_world = _basis_normal(back_socket, _mount_edge_normal_local)


func _refresh_weapon_socket_visibility(hand_active: bool) -> void:
	var hidden_all: bool = _is_dead or execution_active or GameState.execution_active
	var has_tex: bool = _mount_texture != null
	if _stow_tween_active:
		# 收背过渡：同一 active 武器 sprite 正在滑向背挂姿态（Hand 可见且 Back 隐藏）
		_weapon_socket_mode = WEAPON_SOCKET_HAND
		if weapon_mount != null:
			weapon_mount.visible = has_tex and not _is_dead
		if weapon_sprite != null:
			weapon_sprite.visible = has_tex and not _is_dead
		if hand_grip_overlay != null:
			hand_grip_overlay.visible = false
		if back_socket != null:
			back_socket.visible = true
		if back_weapon_sprite != null:
			back_weapon_sprite.visible = false
		if weapon_quality_fx != null:
			weapon_quality_fx.visible = false
		_back_sprite_visible = false
		return
	var hand_vis: bool = hand_active and not hidden_all and has_tex
	var back_vis: bool = (not hand_active) and not hidden_all and has_tex and _mount_stow_mode != "hidden"
	_weapon_socket_mode = WEAPON_SOCKET_HAND if hand_active else WEAPON_SOCKET_BACK
	if weapon_mount != null:
		weapon_mount.visible = hand_vis
	if weapon_sprite != null:
		weapon_sprite.visible = hand_vis
	if hand_grip_overlay != null:
		hand_grip_overlay.visible = hand_vis
	if back_socket != null:
		back_socket.visible = true
	if back_weapon_sprite != null:
		back_weapon_sprite.visible = back_vis
	if weapon_quality_fx != null:
		# Quality sparks are for inspection only. The swing already has its own trail.
		weapon_quality_fx.visible = hand_vis and not _is_attacking
	_back_sprite_visible = back_vis


func _update_weapon_mount_passive() -> void:
	if weapon_mount == null:
		return
	var hand_active: bool = _weapon_hand_active()
	_apply_back_mount_transform()
	if _stow_tween_active:
		_refresh_weapon_socket_visibility(true)
		last_mount_attack_state = {
			"step_id": "",
			"phase": "stow",
			"angle_deg": _mount_current_angle_deg,
			"offset": _mount_current_offset,
			"thrust_px": _mount_current_thrust_px,
			"mount_rotation": weapon_mount.rotation,
			"mount_position": weapon_mount.position,
			"keys": {},
			"socket": _weapon_socket_mode,
			"stowed": false,
		}
		return
	if execution_active or GameState.execution_active or _is_dead:
		_refresh_weapon_socket_visibility(hand_active)
		last_mount_attack_state = {
			"step_id": "",
			"phase": "hidden",
			"angle_deg": _mount_current_angle_deg,
			"offset": _mount_current_offset,
			"thrust_px": _mount_current_thrust_px,
			"mount_rotation": weapon_mount.rotation,
			"mount_position": weapon_mount.position,
			"keys": {},
			"socket": _weapon_socket_mode,
			"stowed": _weapon_socket_mode == WEAPON_SOCKET_BACK and _back_sprite_visible,
		}
		return
	var ang: float = float(_mount_config.get("idle_angle", -38.0))
	var off: Vector2 = Vector2.ZERO
	var phase: String = "idle"
	if parry_phase != "none" or _is_blocking or _parry_recover_timer > 0.0:
		ang = float(_mount_config.get("guard_angle", -78.0))
		off = _vec2_from_variant(_mount_config.get("guard_offset", [0.0, 0.0]))
		phase = "guard"
	_apply_mount_transform(ang, 0.0, off)
	_refresh_weapon_socket_visibility(hand_active)
	if hand_active:
		_update_quality_fx_anim()
	last_mount_attack_state = {
		"step_id": "",
		"phase": phase,
		"angle_deg": ang,
		"offset": off,
		"thrust_px": 0.0,
		"mount_rotation": weapon_mount.rotation,
		"mount_position": weapon_mount.position,
		"keys": {},
		"socket": _weapon_socket_mode,
		"stowed": _weapon_socket_mode == WEAPON_SOCKET_BACK and _back_sprite_visible,
	}


func _update_weapon_mount_attack(elapsed: float, w: float, a: float, r: float) -> void:
	if weapon_mount == null:
		return
	var keys_v: Variant = _attack_data.get("mount_keys", {})
	var keys: Dictionary = keys_v as Dictionary if typeof(keys_v) == TYPE_DICTIONARY else {}
	var idle_ang: float = float(_mount_config.get("idle_angle", -38.0))
	var swing_v: Variant = _attack_data.get("swing_deg", null)
	var w_ang: float = float(keys.get("windup_angle", idle_ang - 25.0))
	var a_ang: float = float(keys.get("active_angle", idle_ang + 45.0))
	if typeof(swing_v) == TYPE_ARRAY and (swing_v as Array).size() >= 2:
		var sw_arr: Array = swing_v as Array
		w_ang = float(sw_arr[0])
		a_ang = float(sw_arr[1])
	var r_ang: float = float(keys.get("recovery_angle", idle_ang))
	var thrust_v: Variant = _attack_data.get("thrust_px", null)
	var t_start: float = 0.0
	var t_end: float = 0.0
	if typeof(thrust_v) == TYPE_ARRAY and (thrust_v as Array).size() >= 2:
		var tp_arr: Array = thrust_v as Array
		t_start = float(tp_arr[0])
		t_end = float(tp_arr[1])
	var ang: float = idle_ang
	var raw_thrust: float = 0.0
	var ph: String = ATTACK_PHASE_WINDUP
	if elapsed < w:
		var u: float = clampf(elapsed / maxf(0.001, w), 0.0, 1.0)
		var e: float = sin(u * PI * 0.5)
		ang = lerpf(idle_ang, w_ang, e)
		raw_thrust = lerpf(0.0, t_start, e)
		ph = ATTACK_PHASE_WINDUP
	elif elapsed < w + a:
		var u2: float = clampf((elapsed - w) / maxf(0.001, a), 0.0, 1.0)
		var e2: float = 1.0 - pow(1.0 - u2, 2.0)
		ang = lerpf(w_ang, a_ang, e2)
		raw_thrust = lerpf(t_start, t_end, e2)
		ph = ATTACK_PHASE_ACTIVE
	else:
		var u3: float = clampf((elapsed - w - a) / maxf(0.001, r), 0.0, 1.0)
		var e3: float = u3 * (1.32 - 0.32 * u3)
		ang = lerpf(a_ang, r_ang, e3)
		raw_thrust = lerpf(t_end, 0.0, e3)
		ph = ATTACK_PHASE_RECOVERY
	# 长兵轴向突刺沿杆身在掌心内滑移，严禁滑出杆尾导致悬浮
	var max_forward_slide: float = maxf(0.0, _mount_grip_pivot_local_px.x * _mount_effective_scale - 2.5)
	var clamped_thrust: float = clampf(raw_thrust, -10.0, max_forward_slide) if not is_zero_approx(raw_thrust) else 0.0
	# Keep a grounded downswing above the floor plane while preserving the
	# exact hand socket, native texel size and the original hitbox/timing.
	if is_on_floor() and ang > 0 and ang < 130 and _mount_texture != null:
		var length := (_mount_sprite_size_px.x - _mount_pixel_pivot_px.x) * _mount_effective_scale + clamped_thrust
		var half_width := _mount_sprite_size_px.y * 0.5 * _mount_effective_scale
		var reach := Vector2(length, half_width)
		var clearance := -get_current_hand_socket_local().y + 1.0
		if reach.length() > clearance:
			var contact := asin(clampf(clearance/reach.length(),0.0,1.0)) - reach.angle()
			ang = minf(ang,rad_to_deg(maxf(0.0,contact)))
	var logical_off: Vector2 = Vector2(raw_thrust, 0.0)
	_mount_attack_angle_deg = ang
	_mount_attack_offset = logical_off
	_apply_mount_transform(ang, clamped_thrust, logical_off)
	_apply_back_mount_transform()
	_refresh_weapon_socket_visibility(true)
	_update_quality_fx_anim()
	last_mount_attack_state = {
		"step_id": _attack_id,
		"phase": ph,
		"angle_deg": ang,
		"offset": logical_off,
		"thrust_px": clamped_thrust,
		"raw_thrust_px": raw_thrust,
		"mount_rotation": weapon_mount.rotation,
		"mount_position": weapon_mount.position,
		"keys": keys.duplicate(true),
		"socket": WEAPON_SOCKET_HAND,
		"stowed": false,
	}


func get_hand_socket() -> Node2D:
	return weapon_mount


func get_back_socket() -> Node2D:
	return back_socket


func get_hand_weapon_sprite() -> Sprite2D:
	return weapon_sprite


func get_back_weapon_sprite() -> Sprite2D:
	return back_weapon_sprite


func get_hand_edge_normal_world() -> Vector2:
	return _basis_normal(weapon_mount, _mount_edge_normal_local)


func get_back_edge_normal_world() -> Vector2:
	return _basis_normal(back_socket, _mount_edge_normal_local)


func get_weapon_mount_state() -> Dictionary:
	var now_ms: int = Time.get_ticks_msec()
	var hand_active: bool = _weapon_hand_active()
	var hand_local: Vector2 = get_current_hand_socket_local()
	var hand_global: Vector2 = to_global(hand_local)
	var back_local: Vector2 = get_current_back_socket_local()
	var back_global: Vector2 = to_global(back_local)
	var hand_grip_global: Vector2 = get_weapon_grip_global_pos()
	var back_grip_global: Vector2 = get_back_weapon_grip_global_pos()
	var hand_edge: Vector2 = get_hand_edge_normal_world()
	var back_edge: Vector2 = get_back_edge_normal_world()
	var char_z: int = _effective_weapon_z(sprite)
	var hand_z: int = _effective_weapon_z(weapon_mount)
	var back_z: int = _effective_weapon_z(back_weapon_sprite)
	var ws_vis: bool = weapon_sprite != null and weapon_sprite.visible and weapon_mount != null and weapon_mount.visible
	var bs_vis: bool = back_weapon_sprite != null and back_weapon_sprite.visible and _back_sprite_visible
	var tilt_deg: float = absf(fposmod(_mount_back_angle_deg, 180.0) - 90.0)
	var layer_name: String = "BackEquipLayer" if _weapon_socket_mode == WEAPON_SOCKET_BACK else "WeaponHandLayer"
	# 几何探针：握柄近端/远端（尖端/锤面）世界坐标 + 身体中心，供朝向/开刃/露肩断言（不依赖视觉猜测）
	var mount_scale: float = _mount_effective_scale
	var hilt_local_pt: Vector2 = Vector2(-_mount_pixel_pivot_px.x * mount_scale, 0.0)
	var tip_local_pt: Vector2 = Vector2((_mount_sprite_size_px.x - 1.0 - _mount_pixel_pivot_px.x) * mount_scale, 0.0)
	var hand_tip_local_pt: Vector2 = Vector2(_mount_sprite_size_px.x - 1.0 - _mount_pixel_pivot_px.x, 0.0)
	var back_hilt_world: Vector2 = back_socket.to_global(hilt_local_pt) if back_socket != null else Vector2.ZERO
	var back_tip_world: Vector2 = back_socket.to_global(tip_local_pt) if back_socket != null else Vector2.ZERO
	var hand_tip_world: Vector2 = weapon_sprite.to_global(hand_tip_local_pt) if weapon_sprite != null else Vector2.ZERO
	var body_center_world: Vector2 = to_global(Vector2(0.0, -28.0))
	var hand_pal: String = str(weapon_sprite.get_meta("palette_id", "")) if weapon_sprite != null else ""
	var back_pal: String = str(back_weapon_sprite.get_meta("palette_id", "")) if back_weapon_sprite != null else ""
	var hand_mat: ShaderMaterial = weapon_sprite.material as ShaderMaterial if weapon_sprite != null else null
	var back_mat: ShaderMaterial = back_weapon_sprite.material as ShaderMaterial if back_weapon_sprite != null else null
	return {
		"socket": _weapon_socket_mode,
		"stowed": _weapon_socket_mode == WEAPON_SOCKET_BACK and bs_vis,
		"palette_id": hand_pal,
		"hand_palette_id": hand_pal,
		"back_palette_id": back_pal,
		"palette_shader_int": int(hand_mat.get_shader_parameter("palette_id")) if hand_mat != null else -1,
		"palette_glow": float(hand_mat.get_shader_parameter("glow_strength")) if hand_mat != null else 0.0,
		"back_palette_shader_int": int(back_mat.get_shader_parameter("palette_id")) if back_mat != null else -1,
		"weapon_sprite_visible": ws_vis,
		"back_sprite_visible": bs_vis,
		"hand_socket_visible": weapon_mount != null and weapon_mount.visible,
		"both_visible": ws_vis and bs_vis,
		"back_z": back_z,
		"hand_z": hand_z,
		"char_z": char_z,
		"back_socket_z": _effective_weapon_z(back_socket),
		"back_socket_pos": back_socket.position if back_socket != null else Vector2.ZERO,
		"back_socket_global_pos": back_socket.global_position if back_socket != null else Vector2.ZERO,
		"expected_back_socket_global_pos": back_global,
		"back_socket_anchor_error_px": (back_socket.global_position.distance_to(back_global) if back_socket != null else 99.0),
		"hand_socket_pos": weapon_mount.position if weapon_mount != null else Vector2.ZERO,
		"hand_socket_global_pos": hand_global,
		"hand_socket_node_global_pos": weapon_mount.global_position if weapon_mount != null else Vector2.ZERO,
		"grip_global_pos": hand_grip_global,
		"grip_error_px": hand_grip_global.distance_to(hand_global),
		"back_grip_global_pos": back_grip_global,
		"back_grip_error_px": back_grip_global.distance_to(back_global),
		"back_socket_rotation_rad": back_socket.rotation if back_socket != null else 0.0,
		"back_socket_scale": back_socket.scale if back_socket != null else Vector2.ONE,
		"back_angle_deg": _mount_back_angle_deg,
		"hand_rotation_deg": _mount_current_angle_deg,
		"hold_timer_ms": maxi(0, _debug_hand_hold_until_ms - now_ms),
		"hand_hold_until_ms": _debug_hand_hold_until_ms,
		"debug_hold_active": _is_debug_hand_held(),
		"stow_tween_active": _stow_tween_active,
		"stow_tween_duration": _stow_tween_duration,
		"stow_tween_elapsed": _stow_tween_elapsed,
		"stow_progress": _stow_progress,
		"back_tilt_deg": tilt_deg,
		"back_angle_from_vertical_deg": tilt_deg,
		"layer": layer_name,
		"animation": str(sprite.animation) if sprite != null else "",
		"frame": sprite.frame if sprite != null else -1,
		"canvas_size": Vector2(float(_skin_frame_w), float(_skin_frame_h)),
		"foot_baseline_y": (paper_doll_rig.get_foot_baseline_local_y() if paper_doll_rig != null else -1.0),
		"weapon_hand_layer_z": weapon_hand_layer.z_index if weapon_hand_layer != null else 0,
		"hand_active": hand_active,
		"facing": facing,
		"stow_mode": _mount_stow_mode,
		"back_anchor_offset": _mount_back_anchor_offset,
		"edge_normal_local": _mount_edge_normal_local,
		"edge_normal_world": hand_edge if hand_active else back_edge,
		"hand_edge_normal_world": hand_edge,
		"back_edge_normal_world": back_edge,
		"sprite_path": _mount_sprite_path,
		"texture_path": (weapon_sprite.texture.resource_path if weapon_sprite != null and weapon_sprite.texture != null else ""),
		"back_texture_path": (back_weapon_sprite.texture.resource_path if back_weapon_sprite != null and back_weapon_sprite.texture != null else ""),
		"texture_size": _mount_sprite_size_px,
		"pixel_grip_pivot_px": _mount_pixel_pivot_px,
		"texture_filter": int(weapon_sprite.texture_filter) if weapon_sprite != null else -1,
		"back_texture_filter": int(back_weapon_sprite.texture_filter) if back_weapon_sprite != null else -1,
		"weapon_sprite_scale": weapon_sprite.scale if weapon_sprite != null else Vector2.ZERO,
		"back_sprite_scale": back_weapon_sprite.scale if back_weapon_sprite != null else Vector2.ZERO,
		"back_sprite_rotation": back_weapon_sprite.rotation if back_weapon_sprite != null else 0.0,
		"template_type_id": _template_type_id,
		"rarity": _weapon_rarity,
		"refresh_count": mount_refresh_count,
		"back_hilt_world": back_hilt_world,
		"back_tip_world": back_tip_world,
		"hand_tip_world": hand_tip_world,
		"body_center_world": body_center_world,
	}


func _trigger_step_shock() -> void:
	var radius: float = float(_attack_data.get("shock_radius", 0.0))
	if radius <= 0.0 or _attack_shock_fired:
		return
	_attack_shock_fired = true
	shock_trigger_count += 1
	last_shock_radius = radius
	last_shock_hits.clear()
	var center: Vector2 = global_position + Vector2(float(facing) * 18.0, -8.0)
	var base_dmg_f: float = float(GameState.compute_weapon_step_damage(_attack_data, false))
	var shock_dmg: int = maxi(1, int(round(base_dmg_f * float(_attack_data.get("shock_dmg_mult", 0.5)))))
	var shock_poise: float = 20.0 * float(_attack_data.get("posture_mult", 1.0)) * float(_attack_data.get("shock_posture_mult", 0.5))
	var kb_mult: float = float(_attack_data.get("shock_knockback_mult", 0.4))
	var hb_size: Array = _attack_data.get("hitbox_size", [0.0, 0.0]) as Array
	var hb_w: float = float(hb_size[0]) if hb_size.size() >= 1 else 0.0
	var hb_h: float = float(hb_size[1]) if hb_size.size() >= 2 else 0.0
	var hb_off_x: float = float(_attack_data.get("hitbox_offset_x", 0.0))
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node in tree.get_nodes_in_group("enemies"):
		if node == null or not is_instance_valid(node) or not (node is Node2D):
			continue
		if node.has_method("is_dead_state") and bool(node.call("is_dead_state")):
			continue
		var e2d: Node2D = node as Node2D
		if e2d.global_position.distance_to(center) > radius:
			continue
		var bid: int = e2d.get_instance_id()
		if _hit_targets.has(bid):
			continue
		var dx: float = (e2d.global_position.x - global_position.x) * float(facing)
		var dy: float = e2d.global_position.y - global_position.y
		if hb_w > 0.0 and hb_h > 0.0 and dx >= hb_off_x - hb_w * 0.5 and dx <= hb_off_x + hb_w * 0.5 and absf(dy + hb_h * 0.25) <= hb_h * 0.75:
			continue
		if not e2d.has_method("take_hit"):
			continue
		var kb: Vector2 = Vector2(float(_attack_data.get("knockback_x", 120.0)) * float(facing) * kb_mult, float(_attack_data.get("knockback_y", -40.0)) * kb_mult)
		var accepted: bool = bool(e2d.call("take_hit", shock_dmg, kb, false, facing))
		if accepted:
			if e2d.has_method("take_poise_damage"):
				e2d.call("take_poise_damage", shock_poise)
			last_shock_hits.append({"instance_id": bid, "damage": shock_dmg, "poise": shock_poise})
			GameState.add_ink_intent(3.0)
	if not last_shock_hits.is_empty():
		GameState.trigger_screen_shake(float(_attack_data.get("shake", 5.0)) * 0.45, Vector2(float(facing), 0.35))


func _clear_weapon_mount_fx_and_sprite_state() -> void:
	for mote in _mount_ember_motes:
		if mote != null:
			mote.visible = false
	_mount_ember_count = 0
	if _mount_glow != null:
		_mount_glow.visible = false


func get_weapon_mount() -> Node2D:
	return weapon_mount


func get_weapon_sprite() -> Sprite2D:
	return weapon_sprite


func get_weapon_mount_info() -> Dictionary:
	var mscale: float = float(_mount_config.get("mount_scale", 1.0))
	var tex_path: String = (weapon_sprite.texture.resource_path if weapon_sprite != null and weapon_sprite.texture != null else "")
	var glow_visible: bool = _mount_glow != null and _mount_glow.visible
	var embers_on: bool = _mount_ember_count > 0 and not _mount_ember_motes.is_empty() and _mount_ember_motes[0].visible
	var ember_positions: Array = []
	for i in range(_mount_ember_count):
		if i < _mount_ember_motes.size() and _mount_ember_motes[i].visible:
			ember_positions.append(_mount_ember_motes[i].position)
	var hand_local: Vector2 = get_current_hand_socket_local()
	var hand_global: Vector2 = get_hand_socket_global_pos()
	var grip_global: Vector2 = get_weapon_grip_global_pos()
	var grip_pivot_global: Vector2 = weapon_sprite.to_global(Vector2.ZERO) if weapon_sprite != null else grip_global
	var out: Dictionary = get_weapon_mount_state()
	out.merge({
		"has_mount": weapon_mount != null,
		"has_sprite": weapon_sprite != null,
		"has_back_socket": back_socket != null,
		"has_back_sprite": back_weapon_sprite != null,
		"has_quality_fx": weapon_quality_fx != null,
		"has_hand_grip_overlay": hand_grip_overlay != null and hand_grip_overlay.texture != null,
		"texture_loaded": _mount_texture != null,
		"region_enabled": weapon_sprite.region_enabled if weapon_sprite != null else false,
		"region_rect": weapon_sprite.region_rect if weapon_sprite != null else Rect2(),
		"mount_scale": mscale,
		"effective_scale": _mount_effective_scale,
		"target_length_px": float(_mount_config.get("target_length_px", 36.0)),
		"grip_pivot": _mount_config.get("grip_pivot", [0.25, 0.50]),
		"grip_pivot_px": _mount_grip_pivot_px,
		"grip_pivot_local_px": _mount_grip_pivot_local_px,
		"base_orient_deg": _mount_base_orient_deg,
		"hand_offset": _mount_config.get("hand_offset", [9.5, -26.5]),
		"hand_socket_local": hand_local,
		"hand_socket_global_pos": hand_global,
		"grip_global_pos": grip_global,
		"grip_pivot_global_pos": grip_pivot_global,
		"grip_error_px": grip_global.distance_to(hand_global),
		"thrust_px": _mount_current_thrust_px,
		"idle_angle": float(_mount_config.get("idle_angle", -38.0)),
		"guard_angle": float(_mount_config.get("guard_angle", -78.0)),
		"guard_offset": _mount_config.get("guard_offset", [0.0, 0.0]),
		"rotation_deg": _mount_current_angle_deg,
		"rotation": weapon_mount.rotation if weapon_mount != null else 0.0,
		"mount_position": weapon_mount.position if weapon_mount != null else Vector2.ZERO,
		"mount_scale_transform": weapon_mount.scale if weapon_mount != null else Vector2.ONE,
		"quality_level": _mount_quality_level,
		"quality_fx_visible": glow_visible or embers_on,
		"glow_visible": glow_visible,
		"embers_emitting": embers_on,
		"ember_count": _mount_ember_count,
		"ember_positions": ember_positions,
		"visible": weapon_mount.visible if weapon_mount != null else false,
		"attack_state": last_mount_attack_state.duplicate(true),
		"glow_alpha": _mount_glow_metric,
		"glow_color": _mount_glow_color,
		"mount_z_index": weapon_mount.z_index if weapon_mount != null else 0,
		"fx_anchors": _mount_config.get("fx_anchors", []),
	})
	return out


func get_mount_runtime_state() -> Dictionary:
	return get_weapon_mount_info()


func _spawn_slash_arc(is_crit: bool) -> void:
	var parent_node: Node = get_parent()
	if parent_node == null:
		return
	var tag: String = str(_attack_data.get("vfx_arc_tag", _attack_data.get("arc_style", "slash_down")))
	var def: Dictionary = DataLoader.get_vfx_arc_def(tag)
	var origin_x: float = float(def.get("origin_x", 12.0))
	var is_finisher_arc: bool = _is_finisher_attack() or bool(def.get("heavy", false))
	var arc: InkSlashArc = InkSlashArc.new()
	arc.global_position = global_position + Vector2(float(facing) * origin_x, -24.0)
	if def.is_empty():
		arc.setup(facing, tag, is_finisher_arc, is_crit)
	else:
		arc.setup(facing, tag, is_finisher_arc, is_crit, def, _weapon_rarity)
	# Keep the authored sheet as a light underpainting behind the measured edge.
	var grounded_slam := is_on_floor() and float(_attack_data.get("shock_radius",0.0)) > 0.0
	arc.modulate.a = 0.41 if grounded_slam else (0.63 if not is_crit else 0.82)
	if str(_attack_data.get("pose_style","")) == "thrust":
		_thrust_arc = arc
		arc.modulate.a = 0.40
	elif is_on_floor() and is_finisher_arc:
		arc.position.y -= 8.0
		arc.scale = Vector2(0.83,0.70)
	arc.z_index = z_index + 2
	parent_node.add_child(arc)


func _is_heavy_structure_hit() -> bool:
	if bool(_attack_data.get("breaks_shield", false)):
		return true
	if float(_attack_data.get("posture_mult", 1.0)) >= 1.75:
		return true
	return _attack_id == "light_4" or _attack_id == "plunge"


func _check_attack_hits() -> void:
	var heavy_hit: bool = _is_heavy_structure_hit()
	var bodies: Array[Node2D] = attack_hitbox.get_overlapping_bodies()
	for body in bodies:
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		if body.is_in_group("destructibles") and body.has_method("hit_by_player"):
			_hit_targets[bid] = true
			body.call("hit_by_player", facing, heavy_hit)
			continue
		if not body.is_in_group("enemies"):
			continue
		_hit_targets[bid] = true
		_apply_attack_to_enemy(body)

	# 兜底检测 Area2D 类可破坏物（陶罐/栅栏/裂墙/三口裂钟/悬墨灯笼）
	if attack_hitbox != null and attack_hitbox.monitoring:
		for area in attack_hitbox.get_overlapping_areas():
			var aid: int = area.get_instance_id()
			if _hit_targets.has(aid):
				continue
			if area.is_in_group("destructibles") and area.has_method("hit_by_player"):
				_hit_targets[aid] = true
				area.call("hit_by_player", facing, heavy_hit)

	# 距离盒保底检测（避免贴墙静止时 Area2D 首帧未刷新导致漏判 StaticBody2D 裂墙）
	var hsz: Array = _attack_data.get("hitbox_size", [42.0, 42.0])
	var reach_x: float = float(_attack_data.get("hitbox_offset_x", 26.0)) + (float(hsz[0]) * 0.5 if hsz.size() >= 1 else 21.0) + 12.0
	var reach_y: float = (float(hsz[1]) if hsz.size() >= 2 else 42.0) + 18.0
	_check_destructibles_in_box(global_position, reach_x, reach_y)


func _check_destructibles_in_box(origin: Vector2, range_x: float, range_y: float) -> void:
	var heavy_hit: bool = _is_heavy_structure_hit()
	for node in get_tree().get_nodes_in_group("destructibles"):
		if not (node is Node2D):
			continue
		var nid: int = node.get_instance_id()
		if _hit_targets.has(nid):
			continue
		var n2d: Node2D = node as Node2D
		var dx: float = (n2d.global_position.x - origin.x) * float(facing)
		var dy: float = absf(n2d.global_position.y - origin.y)
		if dx >= -20.0 and dx <= range_x and dy <= range_y and n2d.has_method("hit_by_player"):
			_hit_targets[nid] = true
			n2d.call("hit_by_player", facing, heavy_hit)


func _apply_attack_to_enemy(enemy: Node2D) -> void:
	if not enemy.has_method("take_hit"):
		return
	var st: Dictionary = GameState.computed_stats
	var is_template_step: bool = bool(_attack_data.get("template_step", false)) and _attack_data.has("dmg_mult")
	var is_heavy_atk: bool = _is_finisher_attack()
	# V8.4 与 GameState.compute_execute_damage 共用同一面板口径；V9 模板招式 = (面板攻击 × dmg_mult + 固定底值) × (1+attack_pct)
	var base_damage: int = GameState.compute_weapon_step_damage(_attack_data, false) if is_template_step else GameState.compute_light_attack_damage(_attack_id, false)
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
	# V8 破盾联动：模板终结段 / breaks_shield 招式 / 处决可击碎盾防
	if (is_heavy_atk or bool(_attack_data.get("breaks_shield", false)) or triggered_execute) and enemy.has_method("break_shield"):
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

	var finisher: bool = (is_heavy_atk or triggered_execute)
	# 沉重招式（大剑/重锤等高削韧段）也走强震/低频闷响/微推镜，手感与招式重量一致
	var heavy_impact: bool = finisher or is_crit or float(_attack_data.get("posture_mult", 0.0)) >= 1.6
	var combo_pitch: float = float(COMBO_PITCH_STEPS.get(_attack_id, 1.0 + 0.04 * float(maxi(0, _attack_step_index))))
	# V7.3 连击音高递增 + 终结/暴击分层错峰（瞬态金属 + 低频躯体闷响 + 尾音）
	# V9.2 模板招式主命中走每类武器独立 sfx_hit_tag 配置槽（保留 combo_pitch 与终结/暴击额外打击层）
	var template_hit_slot: String = _resolve_weapon_hit_slot() if is_template_step else ""
	if not template_hit_slot.is_empty() and not triggered_execute:
		# V9.6 数据驱动命中叠层：模板 sfx_extra_hit_pool / sfx_crit_pool 为空即严禁任何额外金属/剑声层
		# （hammer 仅播放自身 hit 槽：低沉钝击/沉重劈砍，一次攻击只 1 swing + 1 hit，绝不叠剑声）
		var extra_pool: String = str(_weapon_template.get("sfx_extra_hit_pool", "hit_heavy_thud"))
		var crit_pool: String = str(_weapon_template.get("sfx_crit_pool", "hit_crit_metal"))
		var hit_slot_played: bool = AudioManager.play_sfx_slot(template_hit_slot, {"pitch_mult": combo_pitch})
		last_hit_sfx_layers = [{"slot": template_hit_slot, "pitch_mult": combo_pitch, "played": hit_slot_played}]
		if hit_slot_played and heavy_impact:
			if not extra_pool.is_empty() and AudioManager.SFX_POOLS.has(extra_pool):
				AudioManager.play_sfx(extra_pool, 0.06, -2.5 if finisher else -5.5)
			if is_crit and not crit_pool.is_empty() and AudioManager.SFX_POOLS.has(crit_pool):
				AudioManager.play_sfx(crit_pool, 0.06, 2.0, combo_pitch)
	else:
		if triggered_execute:
			last_hit_sfx_layers = [
				{"pool": "execute_ink", "delay_ms": 0, "volume_db": 1.0},
			]
		elif heavy_impact:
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
	# 分级顿帧：模板招式读表值（大剑 65~80ms / 锤子沉重）；旧 skills.json 数据沿用旧钳制
	var base_hs: int = int(_attack_data.get("hitstop_ms", 44))
	var hitstop_ms: int = base_hs
	if is_template_step:
		# V9.4 模板 hitstop 完整读表（重锤可达 88~102ms），不再把终结段压回 80ms 上限
		hitstop_ms = clampi(base_hs, 28, 120)
		if finisher:
			hitstop_ms = clampi(maxi(hitstop_ms, 67), 60, 120)
		elif is_crit:
			hitstop_ms = clampi(maxi(hitstop_ms, 60), 60, 120)
		if triggered_execute:
			hitstop_ms = maxi(hitstop_ms, HITSTOP_HEAVY_MAX)
	else:
		base_hs = clampi(base_hs, HITSTOP_LIGHT_MIN, HITSTOP_LIGHT_MAX)
		hitstop_ms = base_hs
		if finisher:
			hitstop_ms = clampi(67, HITSTOP_HEAVY_MIN, HITSTOP_HEAVY_MAX)
		elif is_crit:
			hitstop_ms = clampi(62, HITSTOP_HEAVY_MIN, HITSTOP_HEAVY_MAX)
		if triggered_execute:
			hitstop_ms = HITSTOP_HEAVY_MAX
	last_hitstop_ms = hitstop_ms
	GameState.trigger_hitstop(hitstop_ms)
	# 微推镜：终结 / 暴击 / 沉重招式 / 处决；普通轻击不推镜
	if triggered_execute or heavy_impact:
		GameState.trigger_micro_zoom(1.05 if is_crit else 1.04)
	# 双马达震动：轻击微震、终结/暴击/沉重招式强震（带冷却防刷屏）
	if heavy_impact:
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
	if finisher:
		_maybe_trigger_echo_verdict(final_damage)


## V9.1 配对传送落点短无敌：落地后 ~0.45s 免疫伤害与击退，防止落点受击（复用受击无敌计时）
func grant_landing_invulnerability(duration: float = 0.45) -> void:
	if _is_dead:
		return
	_invuln_timer = maxf(_invuln_timer, maxf(0.0, duration))


func is_invulnerable() -> bool:
	return _invuln_timer > 0.0


func get_invulnerability_remaining() -> float:
	return maxf(0.0, _invuln_timer)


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


## V8 玄墨终结（旧机制 id: heavy_super_armor）：按「当前模板最后一段终结技 或 空中下劈」通用判定，自动适配 2/3/N 段任意新武器。
func is_finisher_super_armor_active() -> bool:
	if not _is_attacking:
		return false
	if not _is_finisher_attack():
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

	var finisher_armor: bool = is_finisher_super_armor_active() or (_is_attacking and bool(_attack_data.get("hyper_armor", false)))
	if not finisher_armor:
		if _is_attacking:
			_finish_attack()
		var knock_dir: int = 1 if global_position.x >= from_x else -1
		velocity = Vector2(knock_dir * 135.0, -85.0)
		_hurt_side = knock_dir
		_hurt_timer = HURT_STAGGER_TIME
		_ensure_hand_for_action()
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
	_set_body_shader_value("flash_amount", 1.0)
	var tw: Tween = create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(func() -> void:
		if _flash_mat != null:
			_set_body_shader_value("flash_amount", 0.0)
	)


func _die() -> void:
	_is_dead = true
	controls_enabled = false
	GameState.reset_all_time_scale_and_pause("player_die")
	_cancel_stow_tween()
	_debug_hand_hold_until_ms = 0
	_weapon_socket_mode = WEAPON_SOCKET_BACK
	_clear_weapon_mount_fx_and_sprite_state()
	clear_all_inputs()
	if execution_active:
		_end_execution()
	_play_anim("death", true)
	var timer: SceneTreeTimer = get_tree().create_timer(0.85, false, false, true)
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
	if restart or sprite.animation != anim_name or (anim_name == "idle" and not sprite.is_playing()):
		if restart and sprite.animation == anim_name:
			sprite.set_frame_and_progress(0, 0.0)
		sprite.play(anim_name)
