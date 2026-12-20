extends CanvasLayer
## 《墨劫》电影级全屏水墨演出层（Autoload，layer 88）：
## 1. play_execution_cinematic()：「一笔绝墨」处决全屏宣纸黑墨定格 + 巨型书法横斩 + 满屏飞墨 + 朱砂落款印章；
## 2. play_prologue_title_reveal()：序章第 5 幕山门洞开 → 镜头拉远展现雾海栖云观 → 《墨劫》巨型水墨标题震撼亮相 → 无缝淡入荒灯亭。

signal execution_started()
signal execution_finished()
signal title_reveal_finished()

class ExecutionCanvas extends Control:
	var active: bool = false
	var t: float = 0.0
	var duration: float = 0.78
	var droplets: Array[Dictionary] = []

	func start_anim() -> void:
		active = true
		t = 0.0
		droplets.clear()
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		for _i in range(36):
			droplets.append({
				"x": rng.randf_range(20.0, 460.0),
				"y": rng.randf_range(70.0, 210.0),
				"vx": rng.randf_range(-90.0, 140.0),
				"vy": rng.randf_range(-85.0, 85.0),
				"r": rng.randf_range(1.6, 5.2),
				"crimson": rng.randf() < 0.28,
			})
		visible = true
		queue_redraw()

	func step(delta: float) -> bool:
		if not active:
			return false
		t += delta
		queue_redraw()
		if t >= duration:
			active = false
			visible = false
			return true
		return false

	func _draw() -> void:
		if not active:
			return
		var p: float = clampf(t / duration, 0.0, 1.0)
		var fade_out: float = clampf(1.0 - maxf(0.0, (p - 0.62) / 0.38), 0.0, 1.0)

		# 1. 宣纸高对比定格幕布（前 0.24s 宣纸白黑墨反转，随后转深墨晕散）
		var paper_alpha: float = 0.78 * clampf(1.0 - maxf(0.0, (p - 0.22) / 0.30), 0.0, 1.0)
		if paper_alpha > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.92, 0.89, 0.82, paper_alpha))
		var ink_edge_alpha: float = 0.62 * fade_out
		draw_rect(Rect2(0, 0, size.x, 34), Color(0.04, 0.05, 0.06, ink_edge_alpha))
		draw_rect(Rect2(0, size.y - 34, size.x, 34), Color(0.04, 0.05, 0.06, ink_edge_alpha))

		# 2. 巨型书法飞白横斩（起笔厚重、出锋收尖，斜贯全屏）
		var slash_p: float = maxf(0.03, clampf(p / 0.22, 0.0, 1.0))
		var start_pt: Vector2 = Vector2(-14.0, 186.0)
		var end_pt: Vector2 = start_pt.lerp(Vector2(506.0, 88.0), slash_p)
		var slash_dir: Vector2 = (Vector2(506.0, 88.0) - start_pt).normalized()
		var slash_nrm: Vector2 = Vector2(-slash_dir.y, slash_dir.x)
		var tail_scale: float = clampf(slash_p / 0.25, 0.35, 1.0)
		var head_half: float = 22.0
		var tail_half: float = 3.0 * tail_scale
		var slash_poly: PackedVector2Array = PackedVector2Array([
			start_pt + slash_nrm * head_half,
			start_pt - slash_nrm * head_half,
			end_pt - slash_nrm * tail_half,
			end_pt + slash_nrm * tail_half,
		])
		draw_colored_polygon(slash_poly, Color(0.04, 0.05, 0.06, 0.96 * fade_out))
		# 枯笔飞白条纹
		for bi in range(5):
			var off: float = (float(bi) - 2.0) / 2.0 * head_half * 0.76
			var a_pt: Vector2 = start_pt + slash_dir * (14.0 + float(bi) * 4.0) + slash_nrm * off * 0.72
			var b_pt: Vector2 = end_pt - slash_dir * (16.0 + float(bi) * 6.0) + slash_nrm * off * 0.12
			var line_col: Color = Color(0.92, 0.89, 0.82, 0.55 * fade_out) if bi % 2 == 0 else Color(0.10, 0.12, 0.14, 0.78 * fade_out)
			draw_line(a_pt, b_pt, line_col, 1.2 if bi % 2 == 0 else 2.4)
		# 朱砂锋线与墨痕甩笔
		draw_line(start_pt + slash_nrm * 3.0 + slash_dir * 12.0, end_pt + slash_nrm * 1.0, Color(0.86, 0.25, 0.19, 0.92 * fade_out), 3.6)
		draw_line(start_pt - slash_nrm * 4.0 + slash_dir * 8.0, end_pt + slash_dir * 12.0 + slash_nrm * 8.0, Color(0.04, 0.05, 0.06, 0.72 * fade_out), 2.2)
		draw_line(start_pt - slash_nrm * 10.0 + slash_dir * 18.0, end_pt + slash_dir * 26.0 - slash_nrm * 6.0, Color(0.05, 0.06, 0.08, 0.58 * fade_out), 1.6)

		# 3. 满屏飞溅黑墨与朱砂墨点
		for d in droplets:
			var dx: float = float(d["x"]) + float(d["vx"]) * t
			var dy: float = float(d["y"]) + float(d["vy"]) * t
			var r: float = float(d["r"]) * (1.0 - p * 0.35)
			var col: Color = Color(0.86, 0.26, 0.20, 0.92 * fade_out) if bool(d["crimson"]) else Color(0.05, 0.06, 0.08, 0.92 * fade_out)
			draw_circle(Vector2(dx, dy), maxf(0.8, r), col)

		# 4. 右下角朱砂篆印落款（「一笔绝墨」印框）
		if p >= 0.16:
			var stamp_p: float = clampf((p - 0.16) / 0.12, 0.0, 1.0)
			var sc: float = lerpf(1.65, 1.0, stamp_p)
			var center: Vector2 = Vector2(396.0, 188.0)
			var half: float = 20.0 * sc
			var box: Rect2 = Rect2(center - Vector2(half, half), Vector2(half * 2.0, half * 2.0))
			draw_rect(box, Color(0.82, 0.20, 0.16, 0.92 * fade_out), true)
			draw_rect(box.grow(2.0), Color(0.96, 0.88, 0.78, 0.78 * fade_out), false, 1.4)


var _exec_canvas: ExecutionCanvas
var _seal_label: Label
var _title_root: Control
var _title_bg: TextureRect
var _title_main: Label
var _title_sub: Label
var _title_seal: PanelContainer
var _is_playing_title: bool = false


func _ready() -> void:
	layer = 88
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_execution_ui()
	_build_title_reveal_ui()


func _build_execution_ui() -> void:
	_exec_canvas = ExecutionCanvas.new()
	_exec_canvas.name = "ExecutionCanvas"
	_exec_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_exec_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exec_canvas.visible = false
	add_child(_exec_canvas)

	_seal_label = Label.new()
	_seal_label.text = "一笔\n绝墨"
	_seal_label.visible = false
	_seal_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seal_label.position = Vector2(376.0, 170.0)
	_seal_label.size = Vector2(40.0, 36.0)
	_seal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_seal_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_seal_label.add_theme_font_size_override("font_size", 11)
	_seal_label.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88, 1.0))
	add_child(_seal_label)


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
		# 使用真实未缩放时间推进处决演出，保证顿帧期间依然行云流水
		var real_dt: float = delta / maxf(0.04, Engine.time_scale)
		var finished: bool = _exec_canvas.step(real_dt)
		var p: float = clampf(_exec_canvas.t / _exec_canvas.duration, 0.0, 1.0)
		_seal_label.visible = (p >= 0.16 and not finished)
		_seal_label.modulate.a = clampf(1.0 - maxf(0.0, (p - 0.62) / 0.38), 0.0, 1.0)
		if finished:
			_seal_label.visible = false
			execution_finished.emit()


func play_execution_cinematic() -> void:
	_exec_canvas.start_anim()
	AudioManager.play_sfx("execute_ink", 0.04, 1.5)
	GameState.trigger_hitstop(110)
	GameState.trigger_screen_shake(8.5, Vector2(1.0, -0.25))
	execution_started.emit()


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
