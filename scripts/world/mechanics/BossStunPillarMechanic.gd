extends RoomMechanicBase
class_name BossStunPillarMechanic
## 《墨劫》T-040 阶段 2 环境机关：断桥 Boss 二阶段可引撞晕石柱（纯 JSON 驱动，零房间 ID 硬编码）。
## - 使用 2K 切片 prop_bridge_pillar.png（scale=0.375, TEXTURE_FILTER_NEAREST），立于二阶段收紧战区内；
## - 当 Boss 进入二阶段（>= phase_required）并在冲撞/扑击/横扫态撞击石柱时：
##   石柱轰然崩塌 + 飞石粒子 + 顿帧（统一经 GameState.trigger_hitstop）+ Boss 立即眩晕破韧窗口（~2.5s）；
## - 每次 Boss 重开 / 调试刷新自动复原为完好石柱。

signal pillar_collapsed(mechanic_id: String, boss: Node)

const TEX_PILLAR: String = "res://assets/sprites/props/mechanics/prop_bridge_pillar.png"
## T-043：2× 机关贴图统一 scale=0.5 → 逻辑屏幕占位/碰撞范围与 1× 完全一致
const PIXEL_SCALE: float = 0.5

var is_collapsed: bool = false
var stun_duration: float = 2.5
var poise_damage: float = 260.0
var phase_required: int = 2
var hit_radius: float = 44.0
var collapse_count: int = 0

var _sprite: Sprite2D = null
var _rubble_node: Node2D = null
var _rubble_stump: Sprite2D = null
var _rubble_fallen: Sprite2D = null
var _warn_glow: SoftGlowFlicker = null
var _callout: PanelContainer = null
var _callout_label: Label = null
var _collapse_fx_timer: float = 0.0
var _callout_timer: float = 0.0


func configure(cfg: Dictionary, p_room_id: String) -> void:
	super.configure(cfg, p_room_id)
	stun_duration = maxf(1.2, float(cfg.get("stun_duration", 2.5)))
	poise_damage = maxf(80.0, float(cfg.get("poise_damage", 260.0)))
	phase_required = maxi(1, int(cfg.get("phase_required", 2)))
	hit_radius = maxf(24.0, float(cfg.get("hit_radius", 44.0)))
	is_collapsed = false


func _ready() -> void:
	add_to_group("room_mechanics")
	add_to_group("boss_stun_pillars")
	z_index = 6
	_build_visuals()
	_sync_visual()


func _build_visuals() -> void:
	var tex: Texture2D = load(TEX_PILLAR) as Texture2D if ResourceLoader.exists(TEX_PILLAR) else null

	_warn_glow = SoftGlowFlicker.new()
	_warn_glow.name = "PillarPhase2Glow"
	_warn_glow.position = Vector2(0.0, -36.0)
	_warn_glow.configure_glow(0.28, VfxTextures.get_radial_glow(), Vector2(0.95, 1.25), Color(0.96, 0.72, 0.36, 1.0), 2.4, 0.16)
	_warn_glow.visible = false
	add_child(_warn_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "BridgePillarSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = tex
	_sprite.centered = true
	_sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	if tex != null:
		_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	add_child(_sprite)

	_rubble_node = Node2D.new()
	_rubble_node.name = "CollapsedRubble"
	_rubble_node.visible = false
	_rubble_node.draw.connect(_draw_rubble)
	add_child(_rubble_node)

	if tex != null:
		var tw: float = float(tex.get_width())
		var th: float = float(tex.get_height())
		# 2K 真实碎裂石墩底座（取原石柱底部 36% 切块）
		_rubble_stump = Sprite2D.new()
		_rubble_stump.name = "RubbleStumpSprite"
		_rubble_stump.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_rubble_stump.texture = tex
		_rubble_stump.region_enabled = true
		_rubble_stump.region_rect = Rect2(0.0, th * 0.64, tw, th * 0.36)
		_rubble_stump.centered = true
		_rubble_stump.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
		_rubble_stump.position = Vector2(2.0, -th * 0.18 * PIXEL_SCALE)
		_rubble_node.add_child(_rubble_stump)

		# 2K 倾倒断柱残段（取原石柱上部 54% 切块，斜塌于桥面）
		_rubble_fallen = Sprite2D.new()
		_rubble_fallen.name = "RubbleFallenShaft"
		_rubble_fallen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_rubble_fallen.texture = tex
		_rubble_fallen.region_enabled = true
		_rubble_fallen.region_rect = Rect2(0.0, th * 0.04, tw, th * 0.54)
		_rubble_fallen.centered = true
		_rubble_fallen.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
		_rubble_fallen.rotation = deg_to_rad(-74.0)
		_rubble_fallen.position = Vector2(-18.0, -14.0)
		_rubble_fallen.modulate = Color(0.88, 0.90, 0.90, 1.0)
		_rubble_node.add_child(_rubble_fallen)

	_callout = PanelContainer.new()
	_callout.name = "CollapseCallout"
	_callout.visible = false
	_callout.z_index = WorldHintClamp.HINT_Z_INDEX
	_callout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_callout, "hint")
	_callout_label = Label.new()
	_callout_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_callout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_callout_label.text = "石柱崩塌 · 墨蛟破韧眩晕"
	_callout_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48, 1.0))
	_callout.add_child(_callout_label)
	add_child(_callout)


func _draw_rubble() -> void:
	if _rubble_node == null:
		return
	# 碎石裂纹与崩塌瞬间金白烟尘冲击波（衬托 2K 断柱残墩）
	var base_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-32.0, 0.0), Vector2(-24.0, -7.0), Vector2(-8.0, -5.0),
		Vector2(10.0, -8.0), Vector2(24.0, -5.0), Vector2(30.0, 0.0),
	])
	_rubble_node.draw_colored_polygon(base_pts, Color(0.24, 0.28, 0.30, 0.86))
	_rubble_node.draw_polyline(base_pts, Color(0.08, 0.10, 0.12, 0.90), 1.2)
	if _collapse_fx_timer > 0.0:
		var prog: float = 1.0 - clampf(_collapse_fx_timer / 0.72, 0.0, 1.0)
		var alpha: float = clampf(1.0 - prog, 0.0, 1.0)
		var center: Vector2 = Vector2(-6.0, -24.0)
		_rubble_node.draw_arc(center, 18.0 + 38.0 * prog, 0.0, TAU, 32, Color(0.98, 0.84, 0.46, 0.76 * alpha), 2.0)
		_rubble_node.draw_arc(center, 12.0 + 24.0 * prog, 0.0, TAU, 28, Color(0.92, 0.94, 0.90, 0.54 * alpha), 1.4)


func _process(delta: float) -> void:
	if _collapse_fx_timer > 0.0:
		_collapse_fx_timer = maxf(0.0, _collapse_fx_timer - delta)
		if _rubble_node != null:
			_rubble_node.queue_redraw()
	if _callout != null and _callout.visible:
		_callout_timer = maxf(0.0, _callout_timer - delta)
		if _callout_timer <= 0.0:
			_callout.visible = false
		else:
			_callout.modulate.a = clampf(_callout_timer / 0.55, 0.0, 1.0) if _callout_timer < 0.55 else 1.0
			var sz: Vector2 = WorldHintClamp.measure(_callout)
			WorldHintClamp.apply(_callout, self, Vector2(-sz.x * 0.5, -58.0))


func _physics_process(_delta: float) -> void:
	if is_collapsed:
		return
	var p2_active: bool = false
	for b_node in get_tree().get_nodes_in_group("bosses"):
		if not (b_node is Node2D) or not is_instance_valid(b_node):
			continue
		if b_node.has_method("is_dead_state") and bool(b_node.call("is_dead_state")):
			continue
		var b_phase: int = int(b_node.get("phase")) if b_node.get("phase") != null else 1
		if b_phase >= phase_required:
			p2_active = true
			var charging: bool = b_node.has_method("is_charging_pillar_attack") and bool(b_node.call("is_charging_pillar_attack"))
			if charging and absf((b_node as Node2D).global_position.x - global_position.x) <= hit_radius:
				trigger_boss_impact(b_node)
				return
	if _warn_glow != null and _warn_glow.visible != p2_active:
		_warn_glow.visible = p2_active


## 实机碰撞与自动化测试共用入口：仅在 Boss 达到 phase_required（二阶段）且石柱未塌时触发撞柱眩晕
func trigger_boss_impact(boss: Node) -> bool:
	if is_collapsed or boss == null or not is_instance_valid(boss):
		return false
	if boss.has_method("is_dead_state") and bool(boss.call("is_dead_state")):
		return false
	var b_phase: int = int(boss.get("phase")) if boss.get("phase") != null else 1
	if b_phase < phase_required:
		return false
	is_collapsed = true
	collapse_count += 1
	_collapse_fx_timer = 0.72
	_callout_timer = 2.4
	if _callout != null:
		_callout.visible = true
		_callout.modulate.a = 1.0
		var sz: Vector2 = WorldHintClamp.measure(_callout)
		WorldHintClamp.apply(_callout, self, Vector2(-sz.x * 0.5, -58.0))
	_sync_visual()
	_spawn_collapse_particles()
	AudioManager.play_sfx("hit_poise_break", 0.04, 2.0, 0.78)
	AudioManager.play_sfx("hit_heavy_thud", 0.04, 1.5, 0.72)
	GameState.trigger_hitstop(75)
	GameState.trigger_screen_shake(8.2, Vector2(0.0, 1.0))
	GameState.trigger_micro_zoom(1.07)
	if boss.has_method("on_pillar_crash_stun"):
		boss.call("on_pillar_crash_stun", stun_duration, poise_damage)
	elif boss.has_method("take_poise_damage"):
		boss.call("take_poise_damage", poise_damage)
	StoryToast.show_notice("断桥石柱轰然坍塌！守桥人·墨蛟撞柱眩晕破韧！", Color(1.0, 0.80, 0.42, 1.0))
	pillar_collapsed.emit(mechanic_id, boss)
	mechanic_triggered.emit(mechanic_id, mechanic_type)
	return true


func reset_for_boss_retry() -> void:
	is_collapsed = false
	_collapse_fx_timer = 0.0
	_callout_timer = 0.0
	if _callout != null:
		_callout.visible = false
	_sync_visual()


func _sync_visual() -> void:
	if _sprite != null:
		_sprite.visible = not is_collapsed
	if _rubble_node != null:
		_rubble_node.visible = is_collapsed
		if is_collapsed:
			_rubble_node.queue_redraw()
	if _warn_glow != null and is_collapsed:
		_warn_glow.visible = false


func _spawn_collapse_particles() -> void:
	var debris: CPUParticles2D = CPUParticles2D.new()
	debris.name = "PillarCollapseDebris"
	debris.position = Vector2(0.0, -34.0)
	debris.one_shot = true
	debris.explosiveness = 0.94
	debris.amount = 34
	debris.lifetime = 0.85
	debris.direction = Vector2(0.0, -1.0)
	debris.spread = 76.0
	debris.gravity = Vector2(0.0, 500.0)
	debris.initial_velocity_min = 75.0
	debris.initial_velocity_max = 210.0
	debris.scale_amount_min = 3.0
	debris.scale_amount_max = 6.2
	debris.color = Color(0.48, 0.52, 0.50, 0.96)
	add_child(debris)
	debris.emitting = true


func get_mechanic_state() -> Dictionary:
	var st: Dictionary = super.get_mechanic_state()
	st["is_collapsed"] = is_collapsed
	st["stun_duration"] = stun_duration
	st["poise_damage"] = poise_damage
	st["phase_required"] = phase_required
	st["collapse_count"] = collapse_count
	return st
