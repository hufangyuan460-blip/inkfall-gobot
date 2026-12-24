extends Node
## 《墨劫》场景路由器（V2 立体大地图升级版）：
## - 全局动态「阴暮薄雾 + 微雨」环境粒子层（CanvasLayer 85），确保全部场景同处同一场雨夜；
## - 全局水墨调色后处理层（CanvasLayer 90，ink_wash_grade.gdshader）；
## - 水墨晕染过渡遮罩层（CanvasLayer 100，ink_transition.gdshader），告别生硬纯黑瞬切；
## - 统一管理 Title / Camp / Stage 10 房切换，并在切场景时强制清零输入防粘滞。

const TITLE_SCENE: String = "res://scenes/title/TitleScene.tscn"
const CAMP_SCENE: String = "res://scenes/camp/CampScene.tscn"
const STAGE_SCENE: String = "res://scenes/stages/StageScene.tscn"
const INK_SHADER_PATH: String = "res://shaders/ink_wash_grade.gdshader"
const INK_TRANSITION_SHADER_PATH: String = "res://shaders/ink_transition.gdshader"

signal transition_finished()

var is_transitioning: bool = false

var _atmosphere_layer: CanvasLayer
var _grade_layer: CanvasLayer
var _grade_rect: ColorRect
var _hurt_rect: ColorRect
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_mat: ShaderMaterial = null
var _hurt_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_atmosphere_layer()
	_build_global_post_layers()
	GameState.hurt_vignette_requested.connect(_on_hurt_vignette_requested)


func _build_atmosphere_layer() -> void:
	# 全局动态「阴暮薄雾 + 微雨」环境粒子层（所有场景同处同一场夜雨薄雾）
	_atmosphere_layer = CanvasLayer.new()
	_atmosphere_layer.name = "DuskRainMistLayer"
	_atmosphere_layer.layer = 30
	add_child(_atmosphere_layer)

	# 1. 斜落微雨丝
	var rain: CPUParticles2D = CPUParticles2D.new()
	rain.name = "DuskRainParticles"
	rain.position = Vector2(260.0, -10.0)
	rain.amount = 42
	rain.lifetime = 1.35
	rain.preprocess = 1.5
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(280.0, 4.0)
	rain.direction = Vector2(-0.22, 1.0)
	rain.spread = 4.0
	rain.gravity = Vector2(-18.0, 140.0)
	rain.initial_velocity_min = 175.0
	rain.initial_velocity_max = 225.0
	rain.texture = _create_rain_streak_texture()
	rain.color = Color(0.76, 0.84, 0.86, 0.24)
	_atmosphere_layer.add_child(rain)

	# 2. 低空缓流薄雾团
	var mist: CPUParticles2D = CPUParticles2D.new()
	mist.name = "LowDuskMistParticles"
	mist.position = Vector2(520.0, 224.0)
	mist.amount = 10
	mist.lifetime = 14.0
	mist.preprocess = 8.0
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(24.0, 38.0)
	mist.direction = Vector2(-1.0, 0.0)
	mist.spread = 6.0
	mist.gravity = Vector2.ZERO
	mist.initial_velocity_min = 24.0
	mist.initial_velocity_max = 42.0
	mist.texture = _create_soft_mist_texture(64, 24)
	mist.scale_amount_min = 1.6
	mist.scale_amount_max = 2.6
	mist.color = Color(0.68, 0.76, 0.78, 0.13)
	_atmosphere_layer.add_child(mist)


func _create_rain_streak_texture() -> ImageTexture:
	var img: Image = Image.create(3, 12, false, Image.FORMAT_RGBA8)
	for y in range(12):
		var x: int = 2 - int(floor(float(y) / 4.5))
		var alpha: float = sin((float(y) + 0.5) / 12.0 * PI)
		img.set_pixel(clampi(x, 0, 2), y, Color(0.84, 0.90, 0.92, alpha))
	return ImageTexture.create_from_image(img)


func _create_soft_mist_texture(w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hx: float = float(w) * 0.5
	var hy: float = float(h) * 0.5
	for y in range(h):
		for x in range(w):
			var dx: float = (float(x) + 0.5 - hx) / hx
			var dy: float = (float(y) + 0.5 - hy) / hy
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.1)
			img.set_pixel(x, y, Color(0.74, 0.81, 0.83, a))
	return ImageTexture.create_from_image(img)


func _build_global_post_layers() -> void:
	# 1. 全局水墨调色后处理层
	_grade_layer = CanvasLayer.new()
	_grade_layer.name = "InkWashPostLayer"
	_grade_layer.layer = 90
	add_child(_grade_layer)

	_grade_rect = ColorRect.new()
	_grade_rect.name = "InkWashGradeRect"
	_grade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	if ResourceLoader.exists(INK_SHADER_PATH):
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = load(INK_SHADER_PATH)
		_grade_rect.material = mat
	_grade_layer.add_child(_grade_rect)

	# 2. 主角受击暗红边缘暗角闪烁层
	_hurt_rect = ColorRect.new()
	_hurt_rect.name = "PlayerHurtVignette"
	_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_rect.color = Color(0.56, 0.08, 0.08, 0.0)
	_grade_layer.add_child(_hurt_rect)

	# 3. 水墨晕染过渡遮罩层（有机浓墨渗透过渡，告别生硬纯黑瞬切）
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "TransitionFadeLayer"
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "InkFadeCurtain"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	if ResourceLoader.exists(INK_TRANSITION_SHADER_PATH):
		_fade_mat = ShaderMaterial.new()
		_fade_mat.shader = load(INK_TRANSITION_SHADER_PATH)
		_fade_mat.set_shader_parameter("progress", 0.0)
		_fade_rect.material = _fade_mat
	else:
		_fade_rect.color = Color(0.055, 0.067, 0.082, 0.0)
	_fade_layer.add_child(_fade_rect)


func set_ink_transition_progress(p: float) -> void:
	var clamped: float = clampf(p, 0.0, 1.0)
	if _fade_mat != null:
		_fade_mat.set_shader_parameter("progress", clamped)
	else:
		_fade_rect.color.a = clamped


func _on_hurt_vignette_requested(strength: float) -> void:
	if _hurt_tween != null and _hurt_tween.is_valid():
		_hurt_tween.kill()
	_hurt_rect.color = Color(0.56, 0.07, 0.07, clampf(strength * 0.42, 0.14, 0.36))
	_hurt_tween = create_tween()
	_hurt_tween.tween_property(_hurt_rect, "color:a", 0.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func go_to_title() -> void:
	_transition_to_scene(TITLE_SCENE)


func go_to_hub(spawn_key: String = "default") -> void:
	go_to_room(DataLoader.get_default_hub_id(), spawn_key)


func go_to_room(room_id: String, spawn_key: String = "default") -> void:
	# V9.7 门禁：未击败序章 Boss 前，序章内任何出口/切房不得直达 camp_temple / ch1_*（仅允许序章内部房间）
	var target_rid: String = DataLoader.resolve_room_id(room_id)
	if not GameState.is_prologue_boss_defeated() and not DataLoader.is_prologue_room(target_rid):
		GameState.last_warp_blocked_reason = GameState.WARP_GATE_BLOCKED_REASON
		GameState.toast_requested.emit("山门未开 · 需先击败序章焚门守卫")
		return
	var room: Dictionary = DataLoader.get_room(room_id)
	if room.is_empty():
		room_id = DataLoader.get_default_hub_id()
		room = DataLoader.get_room(room_id)
	GameState.set_current_room(room_id)
	GameState.pending_spawn_key = spawn_key
	var is_hub: bool = bool(room.get("is_hub", false))
	var target_scene: String = CAMP_SCENE if is_hub else STAGE_SCENE
	_transition_to_scene(target_scene)


func _transition_to_scene(scene_path: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	# V9.4 切房开始强制保底复位：清空全部时间缩放请求与暂停源
	GameState.reset_all_time_scale_and_pause("scene_change")
	GameState.request_input_reset("scene_change")

	var tw_out: Tween = create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_method(set_ink_transition_progress, 0.0, 1.0, 0.28).set_trans(Tween.TRANS_SINE)
	await tw_out.finished

	GameState.reset_all_time_scale_and_pause("scene_swap")
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneRouter: failed to load %s (err=%d)" % [scene_path, err])
		is_transitioning = false
		set_ink_transition_progress(0.0)
		return

	await get_tree().process_frame
	GameState.reset_all_time_scale_and_pause("scene_entered")
	GameState.request_input_reset("scene_entered")

	var tw_in: Tween = create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_method(set_ink_transition_progress, 1.0, 0.0, 0.34).set_trans(Tween.TRANS_SINE)
	await tw_in.finished
	is_transitioning = false
	# V9.1 场景过渡全完成（淡入结束）：供配对传送落点在此刻续上 ~0.45s 短无敌
	transition_finished.emit()
