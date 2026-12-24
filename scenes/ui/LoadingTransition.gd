extends CanvasLayer
class_name LoadingTransition
## 《墨劫》V9.8 暗墨水墨加载过渡页（480×270 逻辑像素 / NEAREST / 即时反馈 / 真实时钟驱动）。
## - 点击「开始 / 继续 / 读取 / 切房」当帧立即置可见并全屏拦截输入，主线程在首帧即绘制暗墨宣纸底；
## - 视觉：冷灰宣纸暗墨底 + 墨渍晕染 + 一笔枯笔横锋 + 提灯余烬 + 朱砂小印 + 细古铜进度线 + 短句小贴士；
## - process_mode = ALWAYS，动画全部用 Time.get_ticks_msec() 真实单调时钟，不受时间缩放为 0 / paused 影响；
## - 生命周期：show_loading(ctx) 立刻显示；fade_out(ms) 以真实时钟淡出后隐藏并 emit hidden；force_hide() 失败/取消保底；
##   超时 emit timeout_requested；重复 show 不叠加节点；隐藏后不拦截任何输入、不残留 Tween/回调。

signal hidden
signal timeout_requested

const VIEW_W: float = 480.0
const VIEW_H: float = 270.0
const FADE_OUT_DEFAULT_MS: int = 180
const TIMEOUT_DEFAULT_MS: int = 20000
const TIP_ROTATE_MS: int = 2600
const TIPS_ZH: Array[String] = [
	"提灯照夜 · 石中残剑待启",
	"普攻 J / 鼠标左键 · 弹反 F / C · 处决 V / Y",
	"墨能未满时留一分退路 · 葫芦 H / 5 可回气",
	"山门未开之前 · 莫向浓雾深处回头",
]
const INK_DEEP: Color = Color(0.031, 0.040, 0.050, 1.0)
const INK_MID: Color = Color(0.052, 0.066, 0.080, 1.0)
const INK_WASH: Color = Color(0.085, 0.105, 0.122, 1.0)
const PAPER_WARM: Color = Color(0.918, 0.875, 0.737, 1.0)
const PAPER_GREY: Color = Color(0.706, 0.765, 0.745, 0.92)
const PAPER_MUTED: Color = Color(0.596, 0.675, 0.675, 0.84)
const BRONZE_LINE: Color = Color(0.400, 0.310, 0.200, 0.62)
const BRONZE_FILL: Color = Color(0.878, 0.706, 0.412, 0.96)
const AMBER_GLOW: Color = Color(1.0, 0.800, 0.450, 1.0)
const CINNABAR: Color = Color(0.690, 0.165, 0.130, 0.95)


class InkCanvas extends Control:
	var host: LoadingTransition = null

	func _draw() -> void:
		if host != null:
			host._draw_scene(self)


var _canvas: InkCanvas = null

var active: bool = false # 正在承接加载（可见并拦截输入）
var _fade_out_active: bool = false
var _fade_start_ms: int = 0
var _fade_duration_ms: int = FADE_OUT_DEFAULT_MS
var _shown_ticks_msec: int = 0
var _shown_ticks_usec: int = 0
var _first_draw_ticks_msec: int = -1
var _hidden_ticks_msec: int = 0
var _anim_start_ms: int = 0
var _last_tick_ms: int = 0
var _frame_count: int = 0
var _anim_seconds: float = 0.0
var _progress: float = 0.0
var _progress_target: float = 0.0
var _progress_explicit: bool = false
var _title_text: String = "墨 迹 渐 干"
var _subtitle_text: String = "提 灯 入 夜"
var _tip_text: String = ""
var _tip_override: String = ""
var _tip_index: int = 0
var _last_tip_switch_ms: int = 0
var _timeout_ms: int = TIMEOUT_DEFAULT_MS
var _timeout_emitted: bool = false
var _show_count: int = 0
var _hide_count: int = 0
var _grain_points: Array[Vector3] = []
var _fiber_lines: Array[Vector4] = []
var _ember_seeds: Array[Vector4] = []
var _drop_offsets: Array[Vector2] = []
var _first_draw_hooked: bool = false


func _ready() -> void:
	name = "LoadingTransition"
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_seed_visuals()
	_canvas = InkCanvas.new()
	_canvas.name = "InkCanvas"
	_canvas.host = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.visible = false
	add_child(_canvas)
	visible = false
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)


func _seed_visuals() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 98039
	# 宣纸纤维颗粒：确定性分布 1px 冷灰/暖灰细点（非整块平涂）
	_grain_points.clear()
	for _i in range(170):
		var gx: float = rng.randf_range(2.0, VIEW_W - 2.0)
		var gy: float = rng.randf_range(2.0, VIEW_H - 2.0)
		var ga: float = rng.randf_range(0.025, 0.105)
		_grain_points.append(Vector3(gx, gy, ga))
	# 横向宣纸纤维短线
	_fiber_lines.clear()
	for _i in range(34):
		var fx: float = rng.randf_range(6.0, VIEW_W - 60.0)
		var fy: float = rng.randf_range(8.0, VIEW_H - 8.0)
		var fl: float = rng.randf_range(10.0, 42.0)
		var fa: float = rng.randf_range(0.018, 0.055)
		_fiber_lines.append(Vector4(fx, fy, fl, fa))
	# 提灯余烬：起点/速度/相位/尺寸
	_ember_seeds.clear()
	for i in range(18):
		var ex: float = rng.randf_range(20.0, VIEW_W - 20.0)
		var ey: float = rng.randf_range(130.0, VIEW_H - 20.0)
		var speed: float = rng.randf_range(7.0, 16.0)
		var phase: float = rng.randf_range(0.0, TAU)
		var size: float = 1.0 if i % 5 != 0 else 2.0
		_ember_seeds.append(Vector4(ex, ey, speed, phase + size * 0.37))
	# 墨渍不规则轮廓（36 向抖动偏移）
	_drop_offsets.clear()
	for i in range(36):
		var ang: float = float(i) / 36.0 * TAU
		var wob: float = 1.0 + 0.14 * sin(ang * 3.0 + 0.6) + 0.08 * sin(ang * 7.0 - 1.2)
		_drop_offsets.append(Vector2(cos(ang), sin(ang)) * wob)


func _hook_first_draw() -> void:
	if _first_draw_hooked:
		return
	_first_draw_hooked = true
	if DisplayServer.get_name() != "headless":
		RenderingServer.frame_post_draw.connect(_on_frame_post_draw)


func _on_frame_post_draw() -> void:
	if active and _first_draw_ticks_msec < 0:
		_first_draw_ticks_msec = Time.get_ticks_msec()


# ==================== 生命周期 API ====================

func show_loading(ctx: Dictionary = {}) -> void:
	_show_count += 1
	_shown_ticks_msec = Time.get_ticks_msec()
	_shown_ticks_usec = Time.get_ticks_usec()
	_first_draw_ticks_msec = -1
	_anim_start_ms = _shown_ticks_msec
	_last_tick_ms = _shown_ticks_msec
	_last_tip_switch_ms = _shown_ticks_msec
	_frame_count = 0
	_anim_seconds = 0.0
	_progress = 0.0
	_progress_target = 0.0
	_progress_explicit = false
	_fade_out_active = false
	_timeout_emitted = false
	_tip_index = 0
	_active_flag(true)
	var ctx_title: String = str(ctx.get("title", "")).strip_edges()
	_title_text = ctx_title if not ctx_title.is_empty() else "墨 迹 渐 干"
	var ctx_sub: String = str(ctx.get("subtitle", "")).strip_edges()
	_subtitle_text = ctx_sub if not ctx_sub.is_empty() else "提 灯 入 夜"
	var ctx_tip: String = str(ctx.get("tip", "")).strip_edges()
	_tip_override = ctx_tip
	_tip_text = ctx_tip if not ctx_tip.is_empty() else TIPS_ZH[0]
	visible = true
	if _canvas != null:
		_canvas.visible = true
		_canvas.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
		_canvas.queue_redraw()
	set_process(true)
	set_process_input(true)
	set_process_unhandled_input(true)
	_hook_first_draw()


func _active_flag(v: bool) -> void:
	active = v


func fade_out(duration_ms: int = FADE_OUT_DEFAULT_MS) -> void:
	if not active:
		if visible:
			_finish_hide()
		return
	if _fade_out_active:
		return
	var now: int = Time.get_ticks_msec()
	_fade_out_active = true
	_fade_start_ms = now
	_fade_duration_ms = maxi(16, duration_ms)
	_progress = 1.0
	_progress_target = 1.0
	_progress_explicit = true
	_last_tick_ms = now
	set_process(true)


func force_hide() -> void:
	if not active and not visible:
		return
	_finish_hide()


func _finish_hide() -> void:
	active = false
	_fade_out_active = false
	_hidden_ticks_msec = Time.get_ticks_msec()
	_hide_count += 1
	visible = false
	if _canvas != null:
		_canvas.visible = false
		_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas.modulate = Color(1.0, 1.0, 1.0, 1.0)
	set_process(false)
	set_process_input(false)
	set_process_unhandled_input(false)
	hidden.emit()


func is_blocking() -> bool:
	return active and visible and not _fade_out_active


func is_active() -> bool:
	return active


func is_visible_now() -> bool:
	return visible


func is_fading_out() -> bool:
	return _fade_out_active


func set_progress(p: float) -> void:
	_progress_target = clampf(p, 0.0, 1.0)
	_progress_explicit = true


func set_subtitle(text: String) -> void:
	var t: String = text.strip_edges()
	if not t.is_empty():
		_subtitle_text = t


func get_progress() -> float:
	return _progress


func get_frame_count() -> int:
	return _frame_count


func get_anim_seconds() -> float:
	return _anim_seconds


func get_shown_ticks_msec() -> int:
	return _shown_ticks_msec


func get_shown_ticks_usec() -> int:
	return _shown_ticks_usec


func get_first_draw_ticks_msec() -> int:
	return _first_draw_ticks_msec


func get_show_count() -> int:
	return _show_count


func get_hide_count() -> int:
	return _hide_count


func get_title_text() -> String:
	return _title_text


func get_subtitle_text() -> String:
	return _subtitle_text


func get_tip_text() -> String:
	return _tip_text


func get_stats() -> Dictionary:
	return {
		"active": active,
		"visible": visible,
		"fading_out": _fade_out_active,
		"shown_ticks_msec": _shown_ticks_msec,
		"shown_ticks_usec": _shown_ticks_usec,
		"first_draw_ticks_msec": _first_draw_ticks_msec,
		"hidden_ticks_msec": _hidden_ticks_msec,
		"first_draw_latency_ms": (_first_draw_ticks_msec - _shown_ticks_msec) if _first_draw_ticks_msec >= 0 else -1,
		"frame_count": _frame_count,
		"anim_seconds": _anim_seconds,
		"progress": _progress,
		"show_count": _show_count,
		"hide_count": _hide_count,
		"title": _title_text,
		"subtitle": _subtitle_text,
		"tip": _tip_text,
	}


func _input(event: InputEvent) -> void:
	if active:
		# 加载中拦截全部输入（键鼠/手柄/滚轮），避免连点重复触发或误触底层菜单
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if active:
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not active and not visible:
		return
	var now: int = Time.get_ticks_msec()
	var real_dt: float = clampf(float(now - _last_tick_ms) / 1000.0, 0.0, 0.1)
	_last_tick_ms = now
	_anim_seconds = float(now - _anim_start_ms) / 1000.0
	_frame_count += 1
	# 淡出：真实单调时钟驱动（不受 time_scale=0 / paused 影响）
	if _fade_out_active:
		var elapsed: float = float(now - _fade_start_ms) / float(maxi(1, _fade_duration_ms))
		var k: float = clampf(elapsed, 0.0, 1.0)
		var eased: float = k * k * (3.0 - 2.0 * k)
		if _canvas != null:
			_canvas.modulate = Color(1.0, 1.0, 1.0, 1.0 - eased)
			_canvas.queue_redraw()
		if k >= 1.0:
			_finish_hide()
			return
	else:
		# 进度线：若路由尚未给出显式进度，则按真实时间平缓推进（墨滴渐干）
		if not _progress_explicit:
			_progress_target = minf(0.88, 0.12 + _anim_seconds * 0.42)
		var step: float = maxf(real_dt * 1.9, 0.004)
		_progress = move_toward(_progress, _progress_target, step)
		# 小贴士轮播（真实时钟，≥2.6s 换一句）
		if _tip_override.is_empty():
			var elapsed_tip: int = now - _last_tip_switch_ms
			if elapsed_tip >= TIP_ROTATE_MS:
				_last_tip_switch_ms = now
				_tip_index = (_tip_index + 1) % TIPS_ZH.size()
				_tip_text = TIPS_ZH[_tip_index]
		# 安全超时：绝不永久卡死在加载页
		if not _timeout_emitted and now - _shown_ticks_msec >= _timeout_ms:
			_timeout_emitted = true
			timeout_requested.emit()
	if _canvas != null:
		_canvas.queue_redraw()


# ==================== 暗墨水墨绘制 ====================

func _draw_text_shadow(c: CanvasItem, font: Font, pos: Vector2, text: String, align: int, width: float, fs: int, col: Color) -> void:
	if font == null:
		return
	c.draw_string(font, pos + Vector2(1.0, 1.0), text, align, width, fs, Color(0.015, 0.020, 0.026, col.a * 0.72))
	c.draw_string(font, pos, text, align, width, fs, col)


func _ink_blob_polygon(center: Vector2, radius: float, wobble_seed: float, rot: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var n: int = _drop_offsets.size()
	for i in range(n):
		var off: Vector2 = _drop_offsets[i]
		var ang: float = float(i) / float(n) * TAU + rot
		var w: float = 1.0 + 0.08 * sin(ang * 2.0 + wobble_seed) + 0.05 * sin(ang * 5.0 - wobble_seed * 1.7)
		pts.append(center + Vector2(off.x * cos(rot) - off.y * sin(rot), off.x * sin(rot) + off.y * cos(rot)) * radius * w)
	return pts


func _draw_scene(c: CanvasItem) -> void:
	var w: float = VIEW_W
	var h: float = VIEW_H
	var now: int = Time.get_ticks_msec()
	var anim_ms: float = float(maxi(0, now - _anim_start_ms))
	var t: float = anim_ms / 1000.0
	var appear: float = clampf(anim_ms / 170.0, 0.0, 1.0)
	var breath: float = 0.5 + 0.5 * sin(t * 1.35)
	var font: Font = c.get_theme_default_font()
	if font == null:
		font = ThemeDB.fallback_font

	# 1. 暗墨冷灰宣纸底（多层墨色带 + 大块墨渍晕染，非纯色占位）
	c.draw_rect(Rect2(0.0, 0.0, w, h), INK_DEEP)
	var band_count: int = 15
	for i in range(band_count):
		var k: float = float(i) / float(band_count - 1)
		var band_y: float = k * h
		var band_a: float = 0.11 * (1.0 - absf(k - 0.46) * 1.7)
		if band_a > 0.0:
			c.draw_rect(Rect2(0.0, band_y, w, h / float(band_count) + 1.0), Color(INK_WASH.r, INK_WASH.g, INK_WASH.b, band_a + 0.05 * breath * 0.2))

	# 2. 四角浓墨晕染（不规则墨渍多边形叠加，边缘有浓淡层次）
	var corner_blobs: Array = [
		[Vector2(38.0, 246.0), 104.0, 0.6, 0.10],
		[Vector2(452.0, 26.0), 92.0, 2.1, 0.09],
		[Vector2(438.0, 252.0), 70.0, 4.0, 0.075],
		[Vector2(42.0, 32.0), 62.0, 5.2, 0.065],
	]
	for item in corner_blobs:
		var center: Vector2 = item[0] as Vector2
		var radius: float = float(item[1])
		var seed_f: float = float(item[2])
		var alpha: float = float(item[3])
		for ring in range(3):
			var rr: float = radius * (1.0 - float(ring) * 0.28)
			var aa: float = alpha * (0.55 + float(ring) * 0.45)
			c.draw_colored_polygon(_ink_blob_polygon(center, rr, seed_f + float(ring) * 1.3, seed_f * 0.5 + t * 0.015 * (1.0 if ring % 2 == 0 else -1.0)), Color(0.018, 0.024, 0.031, aa))

	# 3. 呼吸暗角（逐层收边，与标题页同语言）
	for i in range(12):
		var k2: float = float(i) / 11.0
		var inset: float = k2 * 46.0
		var va: float = (1.0 - k2) * (0.030 + 0.018 * breath)
		c.draw_rect(Rect2(inset, inset, w - inset * 2.0, h - inset * 2.0), Color(0.012, 0.017, 0.024, va), false, 2.0)

	# 4. 宣纸颗粒与纤维（1px 冷灰/暖灰细点 + 短横纤维）
	for gp in _grain_points:
		var warm: bool = int(gp.x) % 7 == 0
		var gc: Color = Color(0.82, 0.78, 0.66, gp.z) if warm else Color(0.62, 0.70, 0.73, gp.z)
		c.draw_rect(Rect2(gp.x, gp.y, 1.0, 1.0), gc)
	for fl in _fiber_lines:
		c.draw_line(Vector2(fl.x, fl.y), Vector2(fl.x + fl.z, fl.y), Color(0.72, 0.78, 0.76, fl.w), 1.0)

	# 5. 中央墨滴晕染扩散 + 两圈细墨涟漪（加载动画主视觉之一）
	var bloom_c: Vector2 = Vector2(w * 0.5, 104.0)
	var bloom_r: float = 15.0 + 17.0 * (1.0 - exp(-t * 1.8)) + 2.2 * sin(t * 1.6)
	for ring in range(4):
		var rr2: float = bloom_r * (1.0 + float(ring) * 0.42)
		var ra: float = (0.16 - float(ring) * 0.035) * appear
		if ra > 0.005:
			c.draw_colored_polygon(_ink_blob_polygon(bloom_c, rr2, 0.9 + float(ring) * 0.8, t * 0.22 * (1.0 if ring % 2 == 0 else -1.0)), Color(0.014, 0.020, 0.027, ra))
	# 扩散涟漪细环（枯笔断续感）
	for rip in range(2):
		var rip_phase: float = fmod(t * 0.55 + float(rip) * 0.5, 1.0)
		var rip_r: float = 16.0 + rip_phase * 44.0
		var rip_a: float = (1.0 - rip_phase) * 0.26 * appear
		if rip_a > 0.01:
			var rip_pts: PackedVector2Array = _ink_blob_polygon(bloom_c, rip_r, 1.7 + float(rip), 0.0)
			rip_pts.append(rip_pts[0])
			c.draw_polyline(rip_pts, Color(0.48, 0.56, 0.60, rip_a), 1.0)

	# 6. 提灯余烬上升（小暖点 ≤10% 暖色克制；真实时钟轨迹）
	for i in range(_ember_seeds.size()):
		var es: Vector4 = _ember_seeds[i]
		var drift: float = float(int(es.x) % 9) - 4.0
		var travel: float = fmod(t * es.z, 150.0)
		var ex: float = es.x + drift * travel * 0.16 + sin(t * 0.9 + es.w) * 5.0
		var ey: float = es.y - travel
		if ey < 108.0:
			ey = 108.0 + fmod(es.y - 108.0 + 150.0 - travel, 150.0) * 0.5
		var flick: float = 0.42 + 0.58 * absf(sin(t * 2.4 + es.w))
		var ea: float = flick * 0.72 * appear
		var e_size: float = 1.0 if i % 5 != 0 else 2.0
		c.draw_rect(Rect2(roundf(ex), roundf(ey), e_size, e_size), Color(1.0, 0.78, 0.44, ea))
		if i % 3 == 0:
			c.draw_circle(Vector2(ex + 0.5, ey + 0.5), 4.2, Color(1.0, 0.72, 0.38, 0.055 * flick * appear))
		# 极短余烬拖尾
		c.draw_rect(Rect2(roundf(ex), roundf(ey) + 1.0, 1.0, 2.0), Color(0.94, 0.62, 0.32, ea * 0.34))

	# 7. 一笔枯笔横锋（墨迹渐干的动态笔触；按真实时间从左向右显形，枯笔飞白边缘）
	var brush_reveal: float = clampf(anim_ms / 520.0, 0.0, 1.0)
	var bx0: float = 104.0
	var bx_len: float = 272.0 * brush_reveal
	var by: float = 116.0
	if bx_len > 1.0:
		var steps: int = int(bx_len / 2.0)
		for i in range(steps):
			var fx2: float = float(i) * 2.0
			var u: float = fx2 / 272.0
			var press: float = 0.22 + 0.78 * sin(PI * pow(clampf(u, 0.0, 1.0), 0.78))
			var thick: float = 3.0 + 11.0 * press
			var wob: float = sin(u * 21.0 + 0.8) * 1.2
			# 枯笔飞白：尾部出现断续空隙
			var dry: float = smoothstep(0.52, 0.98, u) * 0.66
			var gap_n: float = 0.5 + 0.5 * sin(float(i) * 2.7 + float(i / 7) * 1.9)
			if gap_n < dry:
				continue
			var col_a: float = (0.72 - 0.20 * u) * appear
			c.draw_rect(Rect2(roundf(bx0 + fx2), roundf(by - thick * 0.5 + wob), 2.0, roundf(thick)), Color(0.020, 0.028, 0.037, col_a))
		# 起笔浓墨团（不规则墨渍多边形，避免几何圆点感）与收笔飞白碎点
		c.draw_colored_polygon(_ink_blob_polygon(Vector2(bx0 - 1.0, by), 6.4, 1.35, 0.35), Color(0.016, 0.023, 0.031, 0.80 * appear))
		c.draw_colored_polygon(_ink_blob_polygon(Vector2(bx0 + 1.5, by + 0.6), 3.4, 2.4, -0.2), Color(0.014, 0.020, 0.027, 0.66 * appear))
		if brush_reveal > 0.86:
			for i in range(9):
				var sp: float = float(i) / 8.0
				var sx: float = bx0 + bx_len + 4.0 + sp * 22.0
				var sy: float = by - 4.0 + sin(sp * 5.7) * 4.6
				c.draw_rect(Rect2(roundf(sx), roundf(sy), 1.0 if i % 2 == 0 else 2.0, 1.0), Color(0.020, 0.028, 0.037, (0.55 - sp * 0.42) * appear))

	# 8. 标题「墨 迹 渐 干」+ 副标题 + 朱砂小印（淡入 0.17s，底已即时可见）
	var title_a: float = appear
	if title_a > 0.01:
		# 朱砂小方印（位于标题右侧）
		var seal_rect: Rect2 = Rect2(w * 0.5 + 74.0, 111.0, 13.0, 13.0)
		var seal_mat: Color = Color(CINNABAR.r, CINNABAR.g, CINNABAR.b, 0.94 * title_a)
		c.draw_rect(seal_rect, seal_mat, true)
		c.draw_rect(seal_rect.grow(-1.0), Color(0.94, 0.82, 0.64, 0.48 * title_a), false, 1.0)
		if font != null:
			c.draw_string(font, seal_rect.position + Vector2(2.0, 10.0), "墨", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.97, 0.88, 0.72, 0.96 * title_a))
		_draw_text_shadow(c, font, Vector2(0.0, 128.0), _title_text, HORIZONTAL_ALIGNMENT_CENTER, w, 18, Color(PAPER_WARM.r, PAPER_WARM.g, PAPER_WARM.b, 0.96 * title_a))
		# 标题下的细古铜云纹分隔
		var div_w: float = 64.0 * appear
		c.draw_rect(Rect2(w * 0.5 - div_w * 0.5, 138.0, div_w, 1.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.68 * title_a))
		var dia_x: float = w * 0.5
		c.draw_colored_polygon(PackedVector2Array([
			Vector2(dia_x, 136.4), Vector2(dia_x + 2.2, 138.5), Vector2(dia_x, 140.6), Vector2(dia_x - 2.2, 138.5),
		]), Color(BRONZE_FILL.r, BRONZE_FILL.g, BRONZE_FILL.b, 0.88 * title_a))
		var sub_a: float = clampf((anim_ms - 60.0) / 200.0, 0.0, 1.0)
		_draw_text_shadow(c, font, Vector2(0.0, 154.0), _subtitle_text, HORIZONTAL_ALIGNMENT_CENTER, w, 9, Color(PAPER_GREY.r, PAPER_GREY.g, PAPER_GREY.b, 0.90 * sub_a))

		# 9. 细古铜进度线 + 墨滴游标 + 三枚墨点呼吸
		var line_w: float = 148.0
		var line_x: float = w * 0.5 - line_w * 0.5
		var line_y: float = 190.0
		c.draw_rect(Rect2(line_x, line_y, line_w, 1.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.62 * sub_a))
		c.draw_rect(Rect2(line_x, line_y - 1.0, 1.0, 3.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.78 * sub_a))
		c.draw_rect(Rect2(line_x + line_w - 1.0, line_y - 1.0, 1.0, 3.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.78 * sub_a))
		var fill_w: float = line_w * clampf(_progress, 0.0, 1.0)
		if fill_w > 0.5:
			c.draw_rect(Rect2(line_x, line_y, fill_w, 1.0), Color(BRONZE_FILL.r, BRONZE_FILL.g, BRONZE_FILL.b, 0.92 * sub_a))
			c.draw_rect(Rect2(line_x + fill_w - 2.0, line_y, 2.0, 1.0), Color(AMBER_GLOW.r, AMBER_GLOW.g, AMBER_GLOW.b, 0.98 * sub_a))
			var bead_x: float = line_x + fill_w
			var pulse: float = 0.55 + 0.45 * sin(t * 5.2)
			c.draw_circle(Vector2(bead_x, line_y + 0.5), 3.6, Color(AMBER_GLOW.r, AMBER_GLOW.g, AMBER_GLOW.b, 0.10 + 0.07 * pulse))
			c.draw_rect(Rect2(roundf(bead_x - 1.0), roundf(line_y - 1.0), 2.0, 3.0), Color(1.0, 0.90, 0.64, 0.95 * sub_a))
		# 三个呼吸墨点（同步显示加载活动）
		for di in range(3):
			var dot_phase: float = fmod(t * 1.5 + float(di) * 0.22, 1.0)
			var dot_a: float = 0.28 + 0.68 * maxf(0.0, sin(dot_phase * PI))
			c.draw_rect(Rect2(w * 0.5 - 10.0 + float(di) * 8.0, line_y + 9.0, 2.0, 2.0), Color(BRONZE_FILL.r, BRONZE_FILL.g, BRONZE_FILL.b, dot_a * 0.86 * sub_a))

		# 10. 短句小贴士 + 底部山雨小字
		var tip_a: float = clampf((anim_ms - 120.0) / 240.0, 0.0, 1.0)
		_draw_text_shadow(c, font, Vector2(0.0, 228.0), _tip_text, HORIZONTAL_ALIGNMENT_CENTER, w, 8, Color(PAPER_MUTED.r, PAPER_MUTED.g, PAPER_MUTED.b, 0.86 * tip_a))
		_draw_text_shadow(c, font, Vector2(0.0, 256.0), "· 山 雨 将 至 · 请 稍 候 ·", HORIZONTAL_ALIGNMENT_CENTER, w, 7, Color(0.50, 0.56, 0.56, 0.58 * tip_a))

	# 11. 顶部与底部细墨线边饰（与游戏内 HUD 同系，收束画面）
	c.draw_rect(Rect2(16.0, 12.0, w - 32.0, 1.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.28 * appear))
	c.draw_rect(Rect2(16.0, h - 13.0, w - 32.0, 1.0), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.24 * appear))
	# 四角云纹小折线
	for corner in [Vector2(16.0, 12.0), Vector2(w - 16.0, 12.0), Vector2(16.0, h - 13.0), Vector2(w - 16.0, h - 13.0)]:
		var cx: float = float(corner.x)
		var cy: float = float(corner.y)
		var sx: float = 1.0 if cx < w * 0.5 else -1.0
		var sy: float = 1.0 if cy < h * 0.5 else -1.0
		c.draw_line(Vector2(cx, cy), Vector2(cx + 7.0 * sx, cy), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.42 * appear), 1.0)
		c.draw_line(Vector2(cx, cy), Vector2(cx, cy + 5.0 * sy), Color(BRONZE_LINE.r, BRONZE_LINE.g, BRONZE_LINE.b, 0.42 * appear), 1.0)
