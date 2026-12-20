extends Node
## 《墨劫》场景路由器：
## - 持有全局水墨调色后处理 CanvasLayer（青灰暮雾色调 + 柔和暗角，同炉烤色）；
## - 持有受击暗红暗角闪烁层与墨幕平滑淡入淡出转场层；
## - 统一管理 Title / Camp / Stage 10 房切换，并在切场景时强制清零输入防粘滞。

const TITLE_SCENE: String = "res://scenes/title/TitleScene.tscn"
const CAMP_SCENE: String = "res://scenes/camp/CampScene.tscn"
const STAGE_SCENE: String = "res://scenes/stages/StageScene.tscn"
const INK_SHADER_PATH: String = "res://shaders/ink_wash_grade.gdshader"

var is_transitioning: bool = false

var _grade_layer: CanvasLayer
var _grade_rect: ColorRect
var _hurt_rect: ColorRect
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _hurt_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_global_post_layers()
	GameState.hurt_vignette_requested.connect(_on_hurt_vignette_requested)


func _build_global_post_layers() -> void:
	# 1. 全局水墨调色后处理层（位于世界与场景 UI 之上、转场墨幕之下）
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

	# 2. 主角受击暗红边缘暗角闪烁层（平时完全透明）
	_hurt_rect = ColorRect.new()
	_hurt_rect.name = "PlayerHurtVignette"
	_hurt_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_rect.color = Color(0.56, 0.08, 0.08, 0.0)
	_grade_layer.add_child(_hurt_rect)

	# 3. 墨幕淡入淡出转场层
	_fade_layer = CanvasLayer.new()
	_fade_layer.name = "TransitionFadeLayer"
	_fade_layer.layer = 100
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "InkFadeCurtain"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.055, 0.067, 0.082, 0.0)
	_fade_layer.add_child(_fade_rect)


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
	var room: Dictionary = DataLoader.get_room(room_id)
	if room.is_empty():
		room_id = DataLoader.get_default_hub_id()
		room = DataLoader.get_room(room_id)
	GameState.current_room_id = room_id
	GameState.pending_spawn_key = spawn_key
	GameState.visited_rooms[room_id] = true
	var is_hub: bool = bool(room.get("is_hub", false))
	var target_scene: String = CAMP_SCENE if is_hub else STAGE_SCENE
	_transition_to_scene(target_scene)


func _transition_to_scene(scene_path: String) -> void:
	if is_transitioning:
		return
	is_transitioning = true
	GameState.cancel_hitstop()
	GameState.request_input_reset("scene_change")

	var tw_out: Tween = create_tween()
	tw_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_out.tween_property(_fade_rect, "color:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE)
	await tw_out.finished

	get_tree().paused = false
	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("SceneRouter: failed to load %s (err=%d)" % [scene_path, err])
		is_transitioning = false
		_fade_rect.color.a = 0.0
		return

	await get_tree().process_frame
	GameState.request_input_reset("scene_entered")

	var tw_in: Tween = create_tween()
	tw_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw_in.tween_property(_fade_rect, "color:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE)
	await tw_in.finished
	is_transitioning = false
