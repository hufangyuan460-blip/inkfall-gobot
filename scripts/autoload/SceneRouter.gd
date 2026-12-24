extends Node
## 《墨劫》场景路由器（V9.8 后台预载 + 暗墨加载过渡版）：
## - 全局动态「阴暮薄雾 + 微雨」环境粒子层（CanvasLayer 85），确保全部场景同处同一场雨夜；
## - 全局水墨调色后处理层（CanvasLayer 90，ink_wash_grade.gdshader）；
## - V9.8 暗墨水墨加载过渡页（CanvasLayer 120，LoadingTransition.tscn）：任何可能卡顿的入口点击当帧立即显示，
##   真实时钟驱动动画、全屏拦截输入，先出首帧再开始重活；后台线程预载房间场景脚本/资源（不阻塞主线程）；
## - 房间构建分帧（RoomSceneBase 在路由进入时走 staged build）避免单帧长阻塞；
## - 统一管理 Title / Camp / Stage 10 房切换，并在切场景时强制清零输入防粘滞。

const TITLE_SCENE: String = "res://scenes/title/TitleScene.tscn"
const CAMP_SCENE: String = "res://scenes/camp/CampScene.tscn"
const STAGE_SCENE: String = "res://scenes/stages/StageScene.tscn"
const LOADING_SCENE: String = "res://scenes/ui/LoadingTransition.tscn"
const INK_SHADER_PATH: String = "res://shaders/ink_wash_grade.gdshader"
const INK_TRANSITION_SHADER_PATH: String = "res://shaders/ink_transition.gdshader"
const LOAD_TIMEOUT_MS: int = 12000
const ROOM_READY_TIMEOUT_MS: int = 8000
const OVERLAY_FADE_OUT_MS: int = 180
## 新存档首屏（序章 pro_01）用到的图片资源：随场景脚本一起在后台线程预载/解码一次并缓存
const PREWARM_ASSETS: Array[String] = [
	"res://assets/bg/broken-archway-bg.jpg",
	"res://assets/sprites/player/Idle.png",
	"res://assets/sprites/player/Run.png",
	"res://assets/sprites/player/Jump.png",
	"res://assets/sprites/player/Fall.png",
	"res://assets/sprites/player/Attack1.png",
	"res://assets/sprites/player/Attack2.png",
	"res://assets/sprites/player/TakeHit.png",
	"res://assets/sprites/player/Death.png",
	"res://assets/sprites/paperdoll/base_body.png",
	"res://assets/sprites/paperdoll/arm_ch1_grey_shirt.png",
	"res://assets/sprites/weapons_pixel/wpn_ch1_nameless_sword_pixel.png",
	"res://assets/sprites/tiles/stone_top_1.png",
	"res://assets/sprites/tiles/stone_top_2.png",
	"res://assets/sprites/tiles/stone_brick.png",
	"res://assets/sprites/tiles/bamboo_plank.png",
	"res://assets/sprites/tiles/stone_lantern.png",
	"res://assets/sprites/tiles/hanging_vine.png",
	"res://assets/sprites/tiles/bamboo_clump.png",
	"res://assets/sprites/props/bamboo-fg-silhouette.png",
	"res://assets/sprites/props/prologue/stone_sword.png",
	"res://assets/sprites/props/prologue/charcoal_brazier.png",
	"res://assets/sprites/props/exploration/tattered_banner.png",
]

signal transition_finished()

var is_transitioning: bool = false

# ---- V9.8 加载过渡 / 后台预载 / 分帧构建握手 ----
var _loading_overlay: LoadingTransition = null
var _preload_status: Dictionary = {} # path -> "loading" | "ready" | "failed"
var _preloaded: Dictionary = {}      # path -> PackedScene
var _scene_threads: Dictionary[String, Thread] = {}
var _prewarm_requested: bool = false
var _prewarm_include_camp: bool = true
var _camp_prewarm_requested: bool = false
var _asset_prewarm_requested: bool = false
var _staged_room_build_next: bool = false
var _room_ready_received: bool = false
var _room_build_progress: float = 0.0
var _transition_token: int = 0
var _entry_click_ticks_msec: int = 0
var _entry_shown_ticks_msec: int = 0
var _entry_source: String = ""
var _last_loading_stats: Dictionary = {}
## 测试可通过置 true 强制同步加载路径（默认 headless 自动走同步以保证旧套件确定性；真实窗口走向线程预载）
var force_sync_scene_load: bool = false

var _rain: CPUParticles2D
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
	_build_loading_overlay()
	GameState.hurt_vignette_requested.connect(_on_hurt_vignette_requested)
	set_process(true)
	# 注意：预载需在 TitleScene 脚本编译完成后由标题页调用；若在 autoload 就绪时提前启动，
	# GDScript 全局编译锁会让标题页等待后台编译，反而延迟标题出现。


func _exit_tree() -> void:
	# Join script-compiling threads before clearing any shared resources.
	for path in _scene_threads:
		_scene_threads[path].wait_to_finish()
		_preload_status.erase(path)
	_scene_threads.clear()
	# Balance each outstanding threaded request before the loader shuts down.
	for path in _preload_status:
		if _preload_status[path] == "loading" and ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			ResourceLoader.load_threaded_get(path)
	_preloaded.clear()
	_preload_status.clear()


func _process(_delta: float) -> void:
	_poll_preloads()
	if _rain != null:
		var rainy := GameState.current_room_id not in ["pro_03","pro_04","ch1_02","ch1_04"]
		if _rain.visible != rainy:
			_rain.visible = rainy
			_rain.emitting = rainy


func _build_loading_overlay() -> void:
	if _loading_overlay != null and is_instance_valid(_loading_overlay):
		return
	if not ResourceLoader.exists(LOADING_SCENE):
		push_warning("SceneRouter: loading transition scene missing: %s" % LOADING_SCENE)
		return
	var packed: PackedScene = load(LOADING_SCENE) as PackedScene
	if packed == null:
		return
	_loading_overlay = packed.instantiate() as LoadingTransition
	if _loading_overlay == null:
		return
	_loading_overlay.name = "LoadingTransition"
	_loading_overlay.layer = 120
	_loading_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_loading_overlay)
	_loading_overlay.timeout_requested.connect(_on_loading_timeout)


func get_loading_overlay() -> LoadingTransition:
	return _loading_overlay


func is_loading_active() -> bool:
	return _loading_overlay != null and _loading_overlay.active


func is_loading_visible() -> bool:
	return _loading_overlay != null and _loading_overlay.visible


func get_last_loading_stats() -> Dictionary:
	return _last_loading_stats


# ==================== 后台预载（脚本编译/场景资源移出主线程） ====================

## 在标题页就绪后调用：后台线程预载 StageScene（含 RoomSceneBase 全依赖脚本编译）与 CampScene；
## 用户从标题走到存档槽点击期间预载即可完成，点击开局变成立即切换，不再同步卡 4~5 秒。
func prewarm_gameplay_scenes(force_headless: bool = false, include_camp: bool = true) -> void:
	if not force_headless and DisplayServer.get_name() == "headless":
		# headless 自动化测试默认不做后台预载（旧套件保持同步确定性）；可用 force_headless=true 显式验证预载路径
		return
	if _prewarm_requested:
		return
	_prewarm_requested = true
	_prewarm_include_camp = include_camp
	_request_preload(STAGE_SCENE)
	_maybe_request_camp_prewarm()


func _request_preload(path: String) -> void:
	if _preloaded.has(path):
		return
	var st: String = str(_preload_status.get(path, ""))
	if st == "loading" or st == "ready":
		return
	if ResourceLoader.has_cached(path):
		var cached: Resource = load(path)
		if cached != null:
			_preloaded[path] = cached
			_preload_status[path] = "ready"
			return
	# Godot 4.8 leaves zero-ref objects behind when pool workers compile
	# the stage scripts. Own the lifetime of that thread. Textures stay pooled.
	if path.ends_with(".tscn"):
		var worker := Thread.new()
		if worker.start(_load_scene.bind(path)) == OK:
			_scene_threads[path] = worker
			_preload_status[path] = "loading"
		else:
			_preload_status[path] = "failed"
		return
	var err: int = ResourceLoader.load_threaded_request(path, "", true)
	if err == OK:
		_preload_status[path] = "loading"
	else:
		_preload_status[path] = "failed"


func _maybe_request_camp_prewarm() -> void:
	if not _prewarm_requested:
		return
	if not _is_prewarm_ready(STAGE_SCENE):
		return
	# 首屏资源与营地场景排在关卡脚本编译完成之后，避免与主目标抢线程
	if not _asset_prewarm_requested:
		_asset_prewarm_requested = true
		for asset_path in PREWARM_ASSETS:
			_request_preload(asset_path)
	if _prewarm_include_camp and not _camp_prewarm_requested:
		_camp_prewarm_requested = true
		_request_preload(CAMP_SCENE)


static func _load_scene(path: String) -> Resource:
	return ResourceLoader.load(path)


func _poll_scene(path: String) -> void:
	var worker: Thread = _scene_threads.get(path)
	if worker == null or worker.is_alive():
		return
	var scene := worker.wait_to_finish() as PackedScene
	_scene_threads.erase(path)
	if scene != null:
		_preloaded[path] = scene
		_preload_status[path] = "ready"
	else:
		_preload_status[path] = "failed"


func _poll_preloads() -> void:
	if _preload_status.is_empty():
		return
	for path_v in _preload_status.keys():
		var path: String = str(path_v)
		if str(_preload_status.get(path, "")) != "loading":
			continue
		if _scene_threads.has(path):
			_poll_scene(path)
			continue
		var st: int = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if res != null:
				_preloaded[path] = res
				_preload_status[path] = "ready"
			else:
				_preload_status[path] = "failed"
		elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if st == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path)
			_preload_status[path] = "failed"
	if _preload_status.get(STAGE_SCENE, "") == "ready":
		_maybe_request_camp_prewarm()


func _is_prewarm_ready(path: String) -> bool:
	if _preloaded.has(path):
		return true
	if str(_preload_status.get(path, "")) == "loading":
		if _scene_threads.has(path):
			_poll_scene(path)
			return _preloaded.has(path)
		var st: int = ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_LOADED:
			var res: Resource = ResourceLoader.load_threaded_get(path)
			if res != null:
				_preloaded[path] = res
				_preload_status[path] = "ready"
				return true
		return false
	if str(_preload_status.get(path, "")) == "ready":
		return true
	return ResourceLoader.has_cached(path)


func is_prewarm_ready(path: String = STAGE_SCENE) -> bool:
	return _is_prewarm_ready(path)


func get_prewarm_state(path: String = STAGE_SCENE) -> String:
	if _preloaded.has(path):
		return "ready"
	var st: String = str(_preload_status.get(path, ""))
	if st.is_empty():
		return "idle"
	return st


# ==================== 加载过渡页控制 ====================

## 点击开局/读档等入口时立刻调用（当帧显示，先于一切重活）；返回 false 表示已有加载在进行。
func begin_loading_entry(ctx: Dictionary = {}, click_ticks_msec: int = -1) -> bool:
	if _loading_overlay == null:
		return false
	if _loading_overlay.active and not _loading_overlay.is_fading_out():
		return false
	_entry_click_ticks_msec = click_ticks_msec if click_ticks_msec >= 0 else Time.get_ticks_msec()
	_entry_source = str(ctx.get("source", ""))
	_loading_overlay.show_loading(ctx)
	_entry_shown_ticks_msec = _loading_overlay.get_shown_ticks_msec()
	return true


func show_loading_overlay(ctx: Dictionary = {}, click_ticks_msec: int = -1) -> bool:
	return begin_loading_entry(ctx, click_ticks_msec)


func hide_loading_overlay_immediate() -> void:
	if _loading_overlay != null:
		_loading_overlay.force_hide()


func cancel_loading_transition(reason: String = "cancel") -> void:
	if not is_transitioning and (_loading_overlay == null or not _loading_overlay.active):
		return
	_transition_token += 1
	_staged_room_build_next = false
	if _loading_overlay != null:
		_loading_overlay.force_hide()
	is_transitioning = false
	GameState.reset_all_time_scale_and_pause("loading_cancel:" + reason)
	transition_finished.emit()


func _on_loading_timeout() -> void:
	push_warning("SceneRouter: loading overlay safety timeout triggered")
	_transition_token += 1
	_staged_room_build_next = false
	if _loading_overlay != null:
		_loading_overlay.force_hide()
	if is_transitioning:
		is_transitioning = false
		GameState.reset_all_time_scale_and_pause("loading_timeout")
		transition_finished.emit()


# ==================== 分帧房间构建握手（RoomSceneBase） ====================

func consume_staged_room_build() -> bool:
	var v: bool = _staged_room_build_next
	_staged_room_build_next = false
	return v


func set_room_build_progress(p: float) -> void:
	_room_build_progress = clampf(p, 0.0, 1.0)
	if _loading_overlay != null and _loading_overlay.active and not _loading_overlay.is_fading_out():
		_loading_overlay.set_progress(clampf(0.72 + _room_build_progress * 0.22, 0.0, 0.94))


func notify_room_ready() -> void:
	_room_ready_received = true
	_room_build_progress = 1.0
	if _loading_overlay != null and _loading_overlay.active and not _loading_overlay.is_fading_out():
		_loading_overlay.set_progress(0.96)


# ==================== 全局氛围 / 后处理（沿用 V2~V9.7） ====================

func _build_atmosphere_layer() -> void:
	# 全局动态「阴暮薄雾 + 微雨」环境粒子层（所有场景同处同一场夜雨薄雾）
	_atmosphere_layer = CanvasLayer.new()
	_atmosphere_layer.name = "DuskRainMistLayer"
	_atmosphere_layer.layer = 30
	add_child(_atmosphere_layer)

	# 1. 斜落微雨丝
	var rain: CPUParticles2D = CPUParticles2D.new()
	_rain = rain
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
	mist.position = Vector2(520.0, 237.0)
	mist.amount = 10
	mist.lifetime = 14.0
	mist.preprocess = 8.0
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(24.0, 7.0)
	mist.direction = Vector2(-1.0, 0.0)
	mist.spread = 0.7
	mist.gravity = Vector2.ZERO
	mist.initial_velocity_min = 24.0
	mist.initial_velocity_max = 42.0
	mist.texture = _create_soft_mist_texture(64, 24)
	mist.scale_amount_min = 1.0
	mist.scale_amount_max = 1.4
	mist.color = Color(0.68, 0.76, 0.78, 0.075)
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

	# 3. 水墨晕染过渡遮罩层（历史 API 保留：set_ink_transition_progress 仍可用）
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


# ==================== 路由入口 ====================

func go_to_title() -> void:
	var ctx: Dictionary = {"title": "墨 迹 渐 干", "subtitle": "返 回 标 题", "source": "title"}
	_transition_to_scene(TITLE_SCENE, ctx)


func go_to_hub(spawn_key: String = "default") -> bool:
	return go_to_room(DataLoader.get_default_hub_id(), spawn_key)


func go_to_room(room_id: String, spawn_key: String = "default") -> bool:
	if is_transitioning:
		return false
	# V9.7 门禁：未击败序章 Boss 前，序章内任何出口/切房不得直达 camp_temple / ch1_*（仅允许序章内部房间）
	var target_rid: String = DataLoader.resolve_room_id(room_id)
	if not GameState.is_prologue_boss_defeated() and not DataLoader.is_prologue_room(target_rid):
		GameState.last_warp_blocked_reason = GameState.WARP_GATE_BLOCKED_REASON
		GameState.toast_requested.emit("山门未开 · 需先击败序章焚门守卫")
		return false
	var room: Dictionary = DataLoader.get_room(room_id)
	if room.is_empty():
		room_id = DataLoader.get_default_hub_id()
		room = DataLoader.get_room(room_id)
	GameState.set_current_room(room_id)
	GameState.pending_spawn_key = spawn_key
	var is_hub: bool = bool(room.get("is_hub", false))
	var target_scene: String = CAMP_SCENE if is_hub else STAGE_SCENE
	var room_name: String = str(room.get("name", ""))
	var ctx: Dictionary = {
		"title": "墨 迹 渐 干",
		"subtitle": room_name if not room_name.is_empty() else "提 灯 入 夜",
		"source": "room",
	}
	_transition_to_scene(target_scene, ctx)
	return true


func _is_room_scene_path(scene_path: String) -> bool:
	return scene_path == STAGE_SCENE or scene_path == CAMP_SCENE


func _should_use_sync_load() -> bool:
	if force_sync_scene_load:
		return true
	return DisplayServer.get_name() == "headless"


func _acquire_scene_packed(scene_path: String) -> PackedScene:
	# 1) 后台预载已完成：直接命中缓存（零等待）
	if _preloaded.has(scene_path):
		var cached_v: Variant = _preloaded[scene_path]
		if cached_v is PackedScene:
			return cached_v as PackedScene
	if str(_preload_status.get(scene_path, "")) == "loading":
		return await _wait_threaded_scene(scene_path)
	if ResourceLoader.has_cached(scene_path):
		var r0: Resource = load(scene_path)
		if r0 is PackedScene:
			_preloaded[scene_path] = r0
			_preload_status[scene_path] = "ready"
			return r0 as PackedScene
	# 2) headless/测试：同步加载保持旧套件确定性；真实窗口：线程加载 + 加载页动画分帧等待
	if _should_use_sync_load():
		var r1: Resource = load(scene_path) if ResourceLoader.exists(scene_path) else null
		if r1 is PackedScene:
			_preloaded[scene_path] = r1
			return r1 as PackedScene
		return null
	if _loading_overlay != null and _loading_overlay.active:
		_loading_overlay.set_progress(maxf(_loading_overlay.get_progress(), 0.20))
	_request_preload(scene_path)
	if _preload_status.get(scene_path) == "failed":
		return ResourceLoader.load(scene_path) as PackedScene
	return await _wait_threaded_scene(scene_path)


func _wait_threaded_scene(scene_path: String) -> PackedScene:
	var t0 := Time.get_ticks_msec()
	while _preload_status.get(scene_path) == "loading":
		_poll_scene(scene_path)
		if _preload_status.get(scene_path) != "loading":
			break
		if Time.get_ticks_msec() - t0 > LOAD_TIMEOUT_MS:
			# Let _process reap the outstanding request even after the UI times out.
			push_warning("SceneRouter: threaded load timeout for %s" % scene_path)
			return null
		await get_tree().process_frame
	return _preloaded.get(scene_path) as PackedScene


func _transition_to_scene(scene_path: String, ctx: Dictionary = {}) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	_transition_token += 1
	var token: int = _transition_token
	var t_start: int = Time.get_ticks_msec()

	# 0) 加载页：若入口尚未显示，则本次切换当帧立刻显示（先出反馈）
	if _loading_overlay == null:
		_build_loading_overlay()
	if _loading_overlay != null and not _loading_overlay.active:
		var show_ctx: Dictionary = ctx if not ctx.is_empty() else {"title": "墨 迹 渐 干", "subtitle": "提 灯 入 夜", "source": "transition"}
		begin_loading_entry(show_ctx, t_start)
	elif _loading_overlay != null and _loading_overlay.is_fading_out():
		_loading_overlay.show_loading(ctx if not ctx.is_empty() else {"title": "墨 迹 渐 干", "subtitle": "提 灯 入 夜"})
	if _loading_overlay != null:
		_loading_overlay.set_progress(maxf(_loading_overlay.get_progress(), 0.10))

	# V9.4 切房开始强制保底复位：清空全部时间缩放请求与暂停源
	GameState.reset_all_time_scale_and_pause("scene_change")
	GameState.request_input_reset("scene_change")

	# 1) 先让加载页真正出一帧（绘制动画）再开始重活——绝不「先卡几秒才显示加载页」
	await get_tree().process_frame
	if token != _transition_token:
		return
	var t_first_frame: int = Time.get_ticks_msec()
	var overlay_frames_before_heavy: int = _loading_overlay.get_frame_count() if _loading_overlay != null else 0

	# 2) 获取目标场景：预载命中零等待；未命中线程加载 + 分帧等待（加载页持续动画）
	var packed: PackedScene = await _acquire_scene_packed(scene_path)
	if token != _transition_token:
		return
	if packed == null:
		var res_sync: Resource = load(scene_path) if ResourceLoader.exists(scene_path) else null
		if res_sync is PackedScene:
			packed = res_sync as PackedScene
	if packed == null:
		push_error("SceneRouter: failed to load %s" % scene_path)
		if _loading_overlay != null:
			_loading_overlay.force_hide()
		is_transitioning = false
		set_ink_transition_progress(0.0)
		transition_finished.emit()
		return
	var t_loaded: int = Time.get_ticks_msec()

	# 3) 切场景（房间走分帧构建，由 RoomSceneBase 全部完成后 notify_room_ready）
	GameState.reset_all_time_scale_and_pause("scene_swap")
	_room_build_progress = 0.0
	var is_room_scene: bool = _is_room_scene_path(scene_path)
	if is_room_scene:
		_staged_room_build_next = true
		_room_ready_received = false
	else:
		_staged_room_build_next = false
		_room_ready_received = true
	var err: Error = get_tree().change_scene_to_packed(packed)
	var t_swap: int = Time.get_ticks_msec()
	if err != OK:
		push_error("SceneRouter: failed to load %s (err=%d)" % [scene_path, err])
		_staged_room_build_next = false
		if _loading_overlay != null:
			_loading_overlay.force_hide()
		is_transitioning = false
		set_ink_transition_progress(0.0)
		transition_finished.emit()
		return

	await get_tree().process_frame
	if token != _transition_token:
		return
	GameState.reset_all_time_scale_and_pause("scene_entered")
	GameState.request_input_reset("scene_entered")

	# 4) 等待分帧房间构建全部完成（输入仍由覆盖全屏的加载页拦截）
	if is_room_scene:
		var wait_start: int = Time.get_ticks_msec()
		while not _room_ready_received:
			if Time.get_ticks_msec() - wait_start > ROOM_READY_TIMEOUT_MS:
				push_warning("SceneRouter: room staged build timeout for %s" % scene_path)
				break
			if get_tree().current_scene == null:
				break
			await get_tree().process_frame
			if token != _transition_token:
				return
		_staged_room_build_next = false
	var t_room_ready: int = Time.get_ticks_msec()

	# 5) 淡出加载页：真实时钟 180ms，完全隐藏并释放遮罩后才放开输入
	if _loading_overlay != null:
		_loading_overlay.set_progress(1.0)
		_loading_overlay.fade_out(OVERLAY_FADE_OUT_MS)
		await _loading_overlay.hidden
		if token != _transition_token:
			return
	var t_done: int = Time.get_ticks_msec()
	is_transitioning = false
	GameState.reset_all_time_scale_and_pause("scene_ready")
	var click_ticks: int = _entry_click_ticks_msec
	var shown_ticks: int = _entry_shown_ticks_msec
	var first_draw_ticks: int = _loading_overlay.get_first_draw_ticks_msec() if _loading_overlay != null else -1
	_last_loading_stats = {
		"scene_path": scene_path,
		"source": _entry_source,
		"is_room_scene": is_room_scene,
		"click_ticks_msec": click_ticks,
		"overlay_shown_ticks_msec": shown_ticks,
		"overlay_shown_latency_ms": shown_ticks - click_ticks if click_ticks > 0 else 0,
		"overlay_first_draw_ticks_msec": first_draw_ticks,
		"overlay_first_draw_latency_ms": (first_draw_ticks - click_ticks) if first_draw_ticks >= 0 and click_ticks > 0 else -1,
		"first_frame_latency_ms": t_first_frame - click_ticks if click_ticks > 0 else 0,
		"overlay_frames_before_heavy": overlay_frames_before_heavy,
		"load_wait_ms": t_loaded - t_first_frame,
		"scene_swap_ms": t_swap - t_loaded,
		"room_ready_wait_ms": t_room_ready - t_swap,
		"fade_out_ms": t_done - t_room_ready,
		"total_ms": t_done - t_start,
		"click_to_ready_ms": t_done - click_ticks if click_ticks > 0 else (t_done - t_start),
		"total_to_room_ready_ms": t_room_ready - t_start,
		"overlay_frames_total": _loading_overlay.get_frame_count() if _loading_overlay != null else 0,
	}
	transition_finished.emit()
