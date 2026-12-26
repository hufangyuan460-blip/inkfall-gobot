extends Node2D
class_name PairedWarpPoint
## 《墨劫》V9.1 配对双向便捷传送点（数据驱动 paired_warp_points 双端实体，T-032）：
## - 两端（point_a 前侧端 / point_b 后侧解锁端）均为场景内真实可见的像素石碑交互物：
##   warp_stele_locked.png（暗淡锁闭态）↔ warp_stele_lit.png（暖琥珀点亮态）+ 加法径向呼吸辉光
##   + 真实 PointLight2D + 飘升暖金余烬粒子 + 靠近交互提示，绝非隐形空气墙或单侧实体；
## - 未开启 point_b 前：point_a 呈暗淡锁闭态，靠近仅提示「需先激活后方石碑」，交互拒绝传送；
## - 玩家到达后侧 point_b 并按交互键开启：pair_id 永久写入 GameState.unlocked_warp_pairs
##   （同步登记 consumed_world_ids "warp:<pair_id>" 兼容持久，切房/坐火/读档均保持）；
## - 开启后：两端均点亮暖琥珀呼吸光，任意一端按交互键（E / 手柄交互）经 SceneRouter 墨水淡入淡出
##   精准传至另一端安全落点，落地自带 ~0.45s 短无敌防落点受击；
## - 严禁跨越序章（ch0_prologue）与第一章边界：数据与 GameState 门禁双重拦截。

signal warp_activated(pair_id: String)
signal warp_used(pair_id: String, from_end: String, to_room: String)

const INTERACT_RADIUS: float = 42.0
const LOCKED_TEX_PATH: String = "res://assets/sprites/props/exploration/warp_stele_locked.png"
const LIT_TEX_PATH: String = "res://assets/sprites/props/exploration/warp_stele_lit.png"
const LOCKED_HINT_TEXT: String = "需先激活后方石碑"
const DEFAULT_STELE_HEIGHT: float = 58.0

static var _tex_cache: Dictionary = {}

var pair_id: String = ""
var warp_end: String = "a" # "a" 前侧锁闭端（先通后开） / "b" 后侧解锁端（到达并交互开启）
var room_id: String = ""
var label: String = "传送石碑"
var chapter_id: String = ""
var target_room: String = ""
var target_label: String = ""
var target_landing_x: float = 0.0
var landing_offset_x: float = 0.0
var unlocked: bool = false
var last_interact_message: String = ""

var _player_near: bool = false
var _time: float = 0.0
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _point_light: WarmPointLight = null
var _embers: CPUParticles2D = null
var _hint: PanelContainer = null
var _hint_label: Label = null
var _seal: WarpDiamondSeal = null


## V9.2 顶部悬浮菱形印（仅已激活/点亮态显示；暖琥珀呼吸微光 + 上下轻浮）
class WarpDiamondSeal:
	extends Node2D
	var base_y: float = -68.0
	var _time: float = 0.0
	var pulse: float = 0.0

	func _ready() -> void:
		z_index = 3
		set_process(true)

	func _process(delta: float) -> void:
		_time += delta
		pulse = 0.5 + 0.5 * sin(_time * 2.4)
		position.y = base_y + sin(_time * 2.0) * 1.4
		queue_redraw()

	func _draw() -> void:
		var halo: Color = Color(1.0, 0.74, 0.36, 0.14 + 0.12 * pulse)
		draw_circle(Vector2.ZERO, 8.5 + 1.2 * pulse, halo)
		var outer: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -6.2), Vector2(4.4, 0.0), Vector2(0.0, 6.2), Vector2(-4.4, 0.0),
		])
		draw_colored_polygon(outer, Color(0.20, 0.14, 0.07, 0.96))
		draw_polyline(PackedVector2Array([outer[0], outer[1], outer[2], outer[3], outer[0]]), Color(1.0, 0.82, 0.46, 1.0), 1.2)
		var inner_r: float = 2.1 + 0.5 * pulse
		var inner: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, -inner_r), Vector2(inner_r * 0.72, 0.0), Vector2(0.0, inner_r), Vector2(-inner_r * 0.72, 0.0),
		])
		draw_colored_polygon(inner, Color(1.0, 0.92, 0.66, 0.80 + 0.20 * pulse))


func configure(entry: Dictionary) -> void:
	pair_id = str(entry.get("pair_id", ""))
	warp_end = "b" if str(entry.get("end", "a")) == "b" else "a"
	room_id = str(entry.get("room_id", ""))
	label = str(entry.get("label", "传送石碑"))
	chapter_id = str(entry.get("chapter_id", ""))
	landing_offset_x = float(entry.get("landing_offset_x", 0.0))
	target_room = str(entry.get("target_room", ""))
	target_label = str(entry.get("target_label", ""))
	target_landing_x = float(entry.get("target_x", 0.0)) + float(entry.get("target_landing_offset_x", 0.0))
	position = Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 230.0)))
	unlocked = GameState.is_warp_pair_unlocked(pair_id)


func _ready() -> void:
	add_to_group("paired_warp_points")
	_build_visuals()
	if not GameState.warp_pair_unlocked.is_connected(_on_warp_pair_unlocked):
		GameState.warp_pair_unlocked.connect(_on_warp_pair_unlocked)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_sync_visual()


func _exit_tree() -> void:
	if GameState.warp_pair_unlocked.is_connected(_on_warp_pair_unlocked):
		GameState.warp_pair_unlocked.disconnect(_on_warp_pair_unlocked)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)


func _load_warp_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache.get(path) as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_tex_cache[path] = tex
	return tex


func _build_visuals() -> void:
	var tex_any: Texture2D = _load_warp_tex(LIT_TEX_PATH)
	if tex_any == null:
		tex_any = _load_warp_tex(LOCKED_TEX_PATH)
	# T-043：2× 石碑贴图（66×116）统一 scale=0.5 → 逻辑高 58px（与原 1× 完全一致）
	var tex_h: float = float(tex_any.get_height()) if tex_any != null else DEFAULT_STELE_HEIGHT * 2.0
	var stele_h: float = tex_h * 0.5
	var stele_w: float = float(tex_any.get_width()) * 0.5 if tex_any != null else 33.0

	# 1. 柔和水墨径向辉光（加法混合，随解锁态切换冷灰/暖琥珀）
	_glow = SoftGlowFlicker.new()
	_glow.name = "WarpBreathGlow"
	_glow.configure_glow(0.36, VfxTextures.get_radial_glow(), Vector2(1.20, 1.36), Color(1.0, 0.74, 0.36, 1.0), 2.4, 0.16)
	_glow.position = Vector2(0.0, -stele_h * 0.5)
	add_child(_glow)

	# 2. 真实 PointLight2D 暖琥珀呼吸光（仅已连通点亮态开启）
	_point_light = WarmPointLight.new()
	_point_light.name = "WarpPointLight"
	_point_light.configure_light(0.55, VfxTextures.get_radial_glow(), 1.33, Color(1.0, 0.74, 0.36, 1.0), 2.4, 0.16)
	_point_light.position = Vector2(0.0, -stele_h * 0.5)
	_point_light.visible = false
	add_child(_point_light)
	_point_light.add_floor_reflection(82.0)

	# 3. 像素石碑实体（脚底精确落于 y=0；真实切图派生，非占位色块）
	_sprite = Sprite2D.new()
	_sprite.name = "WarpSteleSprite"
	_sprite.centered = true
	_sprite.scale = Vector2(0.5, 0.5)
	# offset 为贴图像素坐标（被 scale 缩放）：-tex_h*0.5 → 世界 -stele_h*0.5，脚底落于 y=0
	_sprite.offset = Vector2(0.0, -tex_h * 0.5)
	_sprite.texture = tex_any
	_sprite.set_meta("warp_visual_height", stele_h)
	_sprite.set_meta("warp_visual_width", stele_w)
	add_child(_sprite)

	# 3.5 V9.2 顶部悬浮菱形印（已激活点亮态显示）
	_seal = WarpDiamondSeal.new()
	_seal.name = "WarpDiamondSeal"
	_seal.base_y = -stele_h - 10.0
	_seal.position = Vector2(0.0, _seal.base_y)
	_seal.visible = false
	add_child(_seal)

	# 4. 已点亮态飘升暖金余烬粒子
	_embers = CPUParticles2D.new()
	_embers.name = "WarpWarmEmbers"
	_embers.texture = VfxTextures.get_spark_dot()
	_embers.position = Vector2(0.0, -stele_h * 0.55)
	_embers.amount = 16
	_embers.lifetime = 1.9
	_embers.preprocess = 1.0
	_embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_embers.emission_rect_extents = Vector2(8.0, 5.0)
	_embers.direction = Vector2(0.0, -1.0)
	_embers.spread = 24.0
	_embers.gravity = Vector2(0.0, -13.0)
	_embers.initial_velocity_min = 8.0
	_embers.initial_velocity_max = 20.0
	_embers.scale_amount_min = 1.3
	_embers.scale_amount_max = 2.4
	_embers.color = Color(1.0, 0.76, 0.34, 0.92)
	_embers.emitting = false
	_embers.visible = false
	add_child(_embers)

	# 5. 靠近提示（MOUSE_FILTER_IGNORE 不阻挡鼠标操作）
	_hint = PanelContainer.new()
	_hint.name = "InteractHint"
	_hint.visible = false
	_hint.z_index = WorldHintClamp.HINT_Z_INDEX
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-44.0, -72.0)
	UiThemeFactory.apply_panel(_hint, "hint")
	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _on_warp_pair_unlocked(pid: String) -> void:
	if pid == pair_id:
		_sync_visual()


func _sync_visual() -> void:
	unlocked = GameState.is_warp_pair_unlocked(pair_id)
	var tex_lit: Texture2D = _load_warp_tex(LIT_TEX_PATH)
	var tex_locked: Texture2D = _load_warp_tex(LOCKED_TEX_PATH)
	if _sprite != null:
		if unlocked:
			_sprite.texture = tex_lit if tex_lit != null else tex_locked
		else:
			_sprite.texture = tex_locked if tex_locked != null else tex_lit
		_sprite.modulate = Color(1.0, 0.97, 0.90, 1.0) if unlocked else Color(0.92, 0.95, 1.0, 1.0)
		_sprite.set_meta("warp_visual_state", "lit" if unlocked else "locked")
	if _glow != null:
		_glow.visible = true
		_glow.base_alpha = 0.22 if unlocked else 0.11
		var gc: Color = Color(1.0, 0.74, 0.36, 1.0) if unlocked else Color(0.56, 0.64, 0.72, 1.0)
		_glow.modulate = Color(gc.r, gc.g, gc.b, _glow.base_alpha)
		_glow.scale = Vector2(1.20, 1.36) if unlocked else Vector2(0.92, 1.16)
	if _point_light != null:
		_point_light.visible = unlocked
	if _seal != null:
		_seal.visible = unlocked
	if _embers != null:
		_embers.emitting = unlocked
		_embers.visible = unlocked
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label == null:
		return
	var glyph: String = InputConfigSystem.get_action_glyph("interact")
	if unlocked:
		var target_name: String = target_label if not target_label.is_empty() else "另一端"
		_hint_label.text = "%s 传送 · %s" % [glyph, target_name]
	elif warp_end == "b":
		_hint_label.text = "%s 激活石碑 · %s" % [glyph, label]
	else:
		_hint_label.text = LOCKED_HINT_TEXT


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_sync_visual()
			_clamp_hint()


func is_player_near() -> bool:
	return _player_near


func is_unlocked() -> bool:
	return GameState.is_warp_pair_unlocked(pair_id)


func is_lit() -> bool:
	return is_unlocked()


func is_locked() -> bool:
	return not is_unlocked()


func get_visual_state() -> String:
	return "lit" if is_unlocked() else "locked"


func get_hint_text() -> String:
	return _hint_label.text if _hint_label != null else ""


func get_last_interact_message() -> String:
	return last_interact_message


func get_sprite() -> Sprite2D:
	return _sprite


func get_point_light() -> PointLight2D:
	return _point_light


func get_ember_particles() -> CPUParticles2D:
	return _embers


func get_floating_seal() -> Node2D:
	return _seal


func get_hint_panel() -> PanelContainer:
	return _hint


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var off: Vector2 = Vector2(-sz.x * 0.5, -72.0 + sin(_time * 3.2) * 1.3)
	WorldHintClamp.apply(_hint, self, off)


## 交互入口（E / 手柄交互，由 RoomSceneBase 在玩家靠近后转发）：
## - 已连通：双向互传至另一端（淡入淡出 + 落点短无敌）；
## - 未连通 point_a：仅提示「需先激活后方石碑」，拒绝传送，返回 false；
## - 未连通 point_b：开启 pair_id 并永久持久化，返回 true。
func try_interact() -> bool:
	if not _player_near:
		return false
	_sync_visual()
	if unlocked:
		if not GameState.request_warp_pair(pair_id, warp_end):
			var reason: String = GameState.last_warp_blocked_reason
			if reason.is_empty():
				reason = GameState.WARP_GATE_BLOCKED_REASON
			last_interact_message = reason
			StoryToast.show_notice(reason, Color(0.88, 0.62, 0.36, 1.0))
			AudioManager.play_sfx("ui_click", 0.04, -4.0)
			return false
		last_interact_message = "传送至 · %s" % (target_label if not target_label.is_empty() else target_room)
		AudioManager.play_sfx("ui_equip", 0.05)
		warp_used.emit(pair_id, warp_end, target_room)
		SceneRouter.go_to_room(target_room, "default")
		return true
	if warp_end == "a":
		# 前侧 point_a 未连通：暗淡锁闭，仅提示，不可传送
		last_interact_message = LOCKED_HINT_TEXT
		StoryToast.show_notice("石碑未应 · %s「%s」" % [LOCKED_HINT_TEXT, label], Color(0.86, 0.72, 0.44, 1.0))
		AudioManager.play_sfx("ui_click", 0.04, -4.0)
		_sync_visual()
		return false
	# 后侧 point_b：到达并交互开启 → 永久写入 unlocked_warp_pairs（双写 consumed_world_ids）
	if not GameState.unlock_warp_pair(pair_id, false):
		last_interact_message = GameState.WARP_GATE_BLOCKED_REASON
		StoryToast.show_notice(last_interact_message, Color(0.88, 0.42, 0.28, 1.0))
		AudioManager.play_sfx("ui_click", 0.04, -4.0)
		return false
	if bool(GameState.can_save_now().get("ok", false)):
		GameState.save_game()
	unlocked = true
	last_interact_message = "传送点已连通"
	AudioManager.play_sfx("hit_poise_break", 0.05, 1.4)
	AudioManager.play_sfx("ui_equip", 0.05)
	GameState.trigger_screen_shake(3.0, Vector2(0.0, 1.0))
	StoryToast.show_lamp_tip("回碑已应 · %s（两端永久双向互传）" % label)
	_sync_visual()
	warp_activated.emit(pair_id)
	return true


func _process(delta: float) -> void:
	_time += delta
	if _hint != null and _hint.visible:
		_clamp_hint()
	if unlocked and _sprite != null:
		var breath: float = 0.5 + 0.5 * sin(_time * 2.4)
		_sprite.modulate = Color(1.0, 0.95 + 0.05 * breath, 0.86 + 0.14 * breath, 1.0)
	elif not unlocked and _sprite != null:
		_sprite.modulate = Color(0.92, 0.95, 1.0, 1.0)
