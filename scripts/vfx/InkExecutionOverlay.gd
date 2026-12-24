extends CanvasLayer
## 《墨劫》V7.1 电影级全屏水墨演出层（Autoload，layer 88）：
## 1. play_execution_cinematic(facing, focus)：「一笔绝墨」三拍演出
##    Beat1 瞬步突进（0.14s）：骤暗聚焦暗角 + 宣纸聚光；
##    Beat2 反手居合蓄势定格（0.18s）：宣纸高对比 + 冷白寒光；
##    Beat3 巨型斜向书法飞白横斩贯屏 + 朱砂落款印章「一笔绝墨」重重盖下；
##    0.2s 延迟后血墨飞溅（与 Player/RoomSceneBase 世界层延迟爆裂同步）；
##    全纹理 Sprite/程序化笔触纹理演出，无硬边几何线。
## 2. play_prologue_title_reveal()：序章终幕山门洞开 → 镜头拉远 → 巨型水墨标题 → 淡入荒灯亭。

signal execution_started()
signal execution_finished()
signal title_reveal_finished()

const EXEC_DASH_TIME: float = 0.14
const EXEC_IAIDO_HOLD: float = 0.18
const EXEC_BURST_DELAY: float = 0.20
const EXEC_SLASH_TIME: float = 0.20
const EXEC_TOTAL_TIME: float = 1.12


class ExecutionCanvas extends Control:
	const DASH_TIME: float = 0.14
	const IAIDO_HOLD: float = 0.18
	const BURST_DELAY: float = 0.20
	const TOTAL_TIME: float = 1.12
	var active: bool = false
	var t: float = 0.0
	var duration: float = 1.12
	var facing: int = 1
	var focus: Vector2 = Vector2(240.0, 135.0)
	var current_beat: int = 0
	var burst_fired: bool = false
	var droplets: Array[Dictionary] = []

	func start_anim(p_facing: int = 1, p_focus: Vector2 = Vector2(240.0, 135.0)) -> void:
		active = true
		t = 0.0
		duration = TOTAL_TIME
		facing = 1 if p_facing >= 0 else -1
		focus = p_focus
		current_beat = 1
		burst_fired = false
		droplets.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7712026
		for _i in range(44):
			var ang: float = rng.randf_range(-PI, 0.4)
			var spd: float = rng.randf_range(55.0, 210.0)
			droplets.append({
				"x": focus.x + rng.randf_range(-42.0, 42.0),
				"y": focus.y + rng.randf_range(-38.0, 38.0),
				"vx": cos(ang) * spd * float(facing) + rng.randf_range(-24.0, 24.0),
				"vy": sin(ang) * spd - 40.0,
				"r": rng.randf_range(1.4, 4.6),
				"crimson": rng.randf() < 0.30,
			})
		visible = true
		queue_redraw()

	func step(delta: float) -> bool:
		if not active:
			return false
		t += delta
		_update_beat()
		queue_redraw()
		if t >= duration:
			active = false
			visible = false
			current_beat = 0
			return true
		return false

	func _update_beat() -> void:
		var slash_start: float = DASH_TIME + IAIDO_HOLD
		if t < DASH_TIME:
			current_beat = 1
		elif t < slash_start:
			current_beat = 2
		else:
			current_beat = 3
		if not burst_fired and t >= slash_start + BURST_DELAY:
			burst_fired = true

	func _draw() -> void:
		if not active:
			return
		var slash_start: float = DASH_TIME + IAIDO_HOLD
		var fade_out: float = clampf(1.0 - (t - (slash_start + 0.24)) / 0.44, 0.0, 1.0)
		var dim_a: float = clampf(t / DASH_TIME, 0.0, 1.0) * 0.72
		if t > slash_start + 0.05:
			dim_a = lerpf(0.72, 0.28, clampf((t - slash_start - 0.05) / 0.30, 0.0, 1.0))
		dim_a *= clampf(fade_out + 0.06, 0.0, 1.0)

		# 1. 骤暗聚焦暗角 + 宣纸高对比聚光（中心留给主角与敌人）
		var vig: Texture2D = VfxTextures.get_vignette_focus()
		draw_texture_rect(vig, Rect2(Vector2.ZERO, size), false, Color(1.0, 1.0, 1.0, clampf(dim_a / 0.72, 0.0, 1.0)))
		var focus_strength: float = 0.0
		if t < DASH_TIME:
			focus_strength = 0.34 * clampf(t / DASH_TIME, 0.0, 1.0)
		elif t < slash_start:
			focus_strength = 0.58 + 0.10 * sin(t * 34.0)
		else:
			focus_strength = 0.42 * clampf(1.0 - (t - slash_start) / 0.28, 0.0, 1.0)
		if focus_strength > 0.01:
			var paper: Texture2D = VfxTextures.get_paper_focus()
			var psize: Vector2 = Vector2(286.0, 224.0)
			draw_texture_rect(paper, Rect2(focus - psize * 0.5, psize), false, Color(1.0, 1.0, 1.0, focus_strength * 0.72))

		# 2. Beat2 反手居合定格：冷白寒光横斜一闪（纹理高光，非线条）
		if t >= DASH_TIME and t < slash_start + 0.04:
			var hold_p: float = clampf((t - DASH_TIME) / IAIDO_HOLD, 0.0, 1.0)
			var glint_a: float = sin(hold_p * PI) * 0.72 + 0.18
			var glint: Texture2D = VfxTextures.get_blade_glint()
			draw_set_transform(focus + Vector2(float(facing) * 10.0, -8.0), deg_to_rad(-38.0 * float(facing)), Vector2(2.3, 1.2))
			draw_texture_rect(glint, Rect2(-32.0, -8.0, 64.0, 16.0), false, Color(0.86, 0.95, 1.0, clampf(glint_a, 0.0, 0.95)))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 3. Beat3 巨型斜向书法飞白横斩贯屏（程序化笔触纹理）
		if t >= slash_start:
			var slash_t: float = t - slash_start
			var slash_p: float = clampf(slash_t / 0.10, 0.0, 1.0)
			var slash_fade: float = clampf(1.0 - (slash_t - 0.26) / 0.36, 0.0, 1.0)
			if slash_fade > 0.01:
				var slash_tex: Texture2D = VfxTextures.get_execution_slash(facing < 0)
				var sc: float = lerpf(0.90, 1.03, slash_p)
				draw_set_transform(Vector2(240.0, 135.0), deg_to_rad(-2.2 * float(facing) * (1.0 - slash_p)), Vector2(sc, sc))
				draw_texture_rect(slash_tex, Rect2(-240.0, -135.0, 480.0, 270.0), false, Color(1.0, 1.0, 1.0, clampf(slash_p * 1.25, 0.0, 1.0) * slash_fade))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 4. 0.2s 延迟后满屏飞溅黑墨 + 朱砂血墨点（纹理粒子）
		if burst_fired:
			var bt: float = clampf(t - (slash_start + BURST_DELAY), 0.0, 1.0)
			var bfade: float = clampf(1.0 - bt / 0.52, 0.0, 1.0)
			var drop_tex: Texture2D = VfxTextures.get_ink_droplet()
			for d in droplets:
				var pos: Vector2 = Vector2(float(d["x"]) + float(d["vx"]) * bt * 0.9, float(d["y"]) + float(d["vy"]) * bt * 0.9 + 190.0 * bt * bt)
				var sz: float = float(d["r"]) * (2.8 + bt * 1.2)
				var col: Color = Color(0.76, 0.20, 0.14, 0.92 * bfade) if bool(d["crimson"]) else Color(0.045, 0.055, 0.070, 0.94 * bfade)
				draw_texture_rect(drop_tex, Rect2(pos - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, col)


var _exec_canvas: ExecutionCanvas
var _seal_panel: PanelContainer
var _seal_label: Label
var _title_root: Control
var _title_bg: TextureRect
var _title_main: Label
var _title_sub: Label
var _title_seal: PanelContainer
var _is_playing_title: bool = false
var current_beat: int = 0
var burst_fired: bool = false
var facing: int = 1
var focus_screen: Vector2 = Vector2(240.0, 135.0)


func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_execution_ui()
	_build_title_reveal_ui()
	# 预生成书法飞白斩击纹理（避免首次处决窗口期内生成纹理造成帧口吃）
	VfxTextures.get_execution_slash(false)
	VfxTextures.get_execution_slash(true)


func _build_execution_ui() -> void:
	_exec_canvas = ExecutionCanvas.new()
	_exec_canvas.name = "ExecutionCanvas"
	_exec_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exec_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exec_canvas.visible = false
	add_child(_exec_canvas)

	_seal_panel = PanelContainer.new()
	_seal_panel.name = "ExecutionSealPanel"
	_seal_panel.visible = false
	_seal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_panel.custom_minimum_size = Vector2(62.0, 54.0)
	_seal_panel.size = Vector2(62.0, 54.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.19, 0.14, 0.95)
	sb.border_color = Color(0.96, 0.89, 0.79, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(1)
	sb.shadow_color = Color(0.03, 0.035, 0.04, 0.72)
	sb.shadow_size = 3
	_seal_panel.add_theme_stylebox_override("panel", sb)
	add_child(_seal_panel)

	_seal_label = Label.new()
	_seal_label.name = "ExecutionSealLabel"
	_seal_label.text = "一笔\n绝墨"
	_seal_label.visible = false
	_seal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_label.position = Vector2(4.0, 2.0)
	_seal_label.size = Vector2(54.0, 50.0)
	_seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seal_label.add_theme_font_size_override("font_size", 15)
	_seal_label.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88, 1.0))
	_seal_label.add_theme_color_override("font_outline_color", Color(0.42, 0.08, 0.06, 0.85))
	_seal_label.add_theme_constant_override("outline_size", 2)
	_seal_panel.add_child(_seal_label)


func _build_title_reveal_ui() -> void:
	_title_root = Control.new()
	_title_root.name = "PrologueTitleReveal"
	_title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.visible = false
	add_child(_title_root)

	var bg_col: ColorRect = ColorRect.new()
	bg_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_col.color = Color(0.035, 0.045, 0.056, 1.0)
	bg_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(bg_col)

	_title_bg = TextureRect.new()
	_title_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_title_bg.pivot_offset = Vector2(240.0, 135.0)
	_title_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/bg/camp-temple-bg.jpg"):
		_title_bg.texture = load("res://assets/bg/camp-temple-bg.jpg")
	_title_root.add_child(_title_bg)

	var veil: ColorRect = ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Color(0.04, 0.05, 0.06, 0.42)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(veil)

	_title_main = Label.new()
	_title_main.text = "墨   劫"
	_title_main.position = Vector2(0.0, 82.0)
	_title_main.size = Vector2(480.0, 56.0)
	_title_main.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_main.add_theme_font_size_override("font_size", 34)
	_title_main.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85, 1.0))
	_title_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(_title_main)

	_title_sub = Label.new()
	_title_sub.text = "卷 一 · 外 山 禁 渡"
	_title_sub.position = Vector2(0.0, 146.0)
	_title_sub.size = Vector2(480.0, 22.0)
	_title_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_sub.add_theme_font_size_override("font_size", 11)
	_title_sub.add_theme_color_override("font_color", Color(0.86, 0.72, 0.46, 0.96))
	_title_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_root.add_child(_title_sub)

	_title_seal = PanelContainer.new()
	_title_seal.position = Vector2(316.0, 96.0)
	_title_seal.custom_minimum_size = Vector2(22.0, 26.0)
	_title_seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.82, 0.22, 0.18, 0.95)
	sb.border_color = Color(0.96, 0.90, 0.82, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(1)
	_title_seal.add_theme_stylebox_override("panel", sb)
	var sl: Label = Label.new()
	sl.text = "执灯"
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sl.add_theme_font_size_override("font_size", 8)
	sl.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88, 1.0))
	_title_seal.add_child(sl)
	_title_root.add_child(_title_seal)


func _process(delta: float) -> void:
	if _exec_canvas != null and _exec_canvas.active:
		# 使用真实未缩放时间推进处决演出，保证顿帧/慢动作期间依然行云流水
		var real_dt: float = delta / maxf(0.04, Engine.time_scale)
		var finished: bool = _exec_canvas.step(real_dt)
		current_beat = _exec_canvas.current_beat
		burst_fired = _exec_canvas.burst_fired
		_update_seal_panel(finished)
		if finished:
			current_beat = 0
			_seal_panel.visible = false
			_seal_label.visible = false
			execution_finished.emit()


func _update_seal_panel(finished: bool) -> void:
	if _seal_panel == null or _exec_canvas == null:
		return
	var slash_start: float = EXEC_DASH_TIME + EXEC_IAIDO_HOLD
	var seal_start: float = slash_start + 0.055
	var t: float = _exec_canvas.t
	if finished or t < seal_start:
		_seal_panel.visible = false
		_seal_label.visible = false
		return
	var sp: float = clampf((t - seal_start) / 0.11, 0.0, 1.0)
	# 重压盖章：从 2.25 倍骤压到 0.93 回弹至 1.0
	var sc: float = lerpf(2.25, 1.0, pow(sp, 0.52))
	if sp >= 1.0:
		sc = 1.0 + 0.06 * maxf(0.0, 1.0 - (t - seal_start - 0.11) / 0.08)
	var fade_out: float = clampf(1.0 - (t - (slash_start + 0.72)) / 0.24, 0.0, 1.0)
	var panel_size: Vector2 = Vector2(62.0, 54.0)
	var base_pos: Vector2 = focus_screen + Vector2(74.0 * float(facing), -6.0) - panel_size * 0.5
	base_pos.x = clampf(base_pos.x, 8.0, 480.0 - panel_size.x - 8.0)
	base_pos.y = clampf(base_pos.y, 8.0, 270.0 - panel_size.y - 8.0)
	_seal_panel.visible = true
	_seal_label.visible = true
	_seal_panel.pivot_offset = panel_size * 0.5
	_seal_panel.position = base_pos
	_seal_panel.size = panel_size
	_seal_panel.scale = Vector2(sc, sc)
	_seal_panel.rotation = deg_to_rad(-5.5 * (1.0 - sp) * float(facing))
	_seal_panel.modulate.a = clampf(fade_out, 0.0, 1.0)


func play_execution_cinematic(p_facing: int = 1, p_focus_screen: Vector2 = Vector2(240.0, 135.0)) -> void:
	facing = 1 if p_facing >= 0 else -1
	focus_screen = p_focus_screen
	_exec_canvas.start_anim(facing, focus_screen)
	current_beat = 1
	burst_fired = false
	_seal_panel.visible = false
	_seal_label.visible = false
	# A live player execution already fired the layered ink cue.
	if not GameState.execution_active:
		AudioManager.play_sfx("execute_ink", 0.04, 1.5)
	GameState.trigger_screen_shake(8.5, Vector2(float(facing), -0.25))
	execution_started.emit()


func is_execution_active() -> bool:
	return _exec_canvas != null and _exec_canvas.active


func get_current_beat() -> int:
	return current_beat


func is_title_reveal_active() -> bool:
	return _is_playing_title


func play_prologue_title_reveal(target_room_id: String = "camp_temple") -> void:
	if _is_playing_title:
		return
	_is_playing_title = true
	GameState.prologue_cleared = true
	GameState.save_game()
	AudioManager.play_bgm("camp")
	AudioManager.play_sfx("execute_ink", 0.03, 0.5)

	if _exec_canvas != null:
		_exec_canvas.active = false
		_exec_canvas.visible = false
	if _seal_panel != null:
		_seal_panel.visible = false
	if _seal_label != null:
		_seal_label.visible = false

	_title_root.visible = true
	_title_root.modulate.a = 0.0
	_title_bg.scale = Vector2(1.24, 1.24)
	_title_main.modulate.a = 0.0
	_title_sub.modulate.a = 0.0
	_title_seal.modulate.a = 0.0

	var tw: Tween = create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# 1. 镜头缓缓拉远露出雾海尽头栖云观全貌，同时第 0.65s 《墨 劫》大标题与朱砂印章砸落
	tw.tween_property(_title_root, "modulate:a", 1.0, 0.48)
	tw.parallel().tween_property(_title_bg, "scale", Vector2(1.0, 1.0), 2.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_title_main, "modulate:a", 1.0, 0.28).set_delay(0.55)
	tw.parallel().tween_property(_title_seal, "modulate:a", 1.0, 0.22).set_delay(0.65)
	tw.parallel().tween_property(_title_sub, "modulate:a", 1.0, 0.35).set_delay(0.85)
	tw.tween_interval(1.25)
	tw.tween_callback(func() -> void:
		if not target_room_id.is_empty():
			SceneRouter.go_to_room(target_room_id, "default")
	)
	tw.tween_property(_title_root, "modulate:a", 0.0, 0.55)
	tw.tween_callback(func() -> void:
		_title_root.visible = false
		_is_playing_title = false
		title_reveal_finished.emit()
	)
