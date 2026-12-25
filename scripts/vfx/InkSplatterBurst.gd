extends Node2D
class_name InkSplatterBurst
## 命中溅墨粒子 + 墨环冲击 + 清晰中文跳字（暴击时带朱砂点睛，普通命中纯宣纸/墨黑）。

var _elapsed: float = 0.0
var _duration: float = 0.42
var _is_crit: bool = false
var _drops: Array[Dictionary] = []
var _label: Label = null
var _label_vel_y: float = -34.0
var _offset: Vector2


func setup(damage: int, is_crit: bool, hit_dir: int) -> void:
	z_index = 16
	_is_crit = is_crit
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var dir_sign: float = 1.0 if hit_dir >= 0 else -1.0
	var count: int = 20 if is_crit else 12
	for i in range(count):
		var spread: float = rng.randf_range(-0.95, 0.85)
		var spd: float = rng.randf_range(42.0, 145.0 if is_crit else 104.0)
		_drops.append({
			"pos": Vector2(rng.randf_range(-3.0, 3.0), rng.randf_range(-4.0, 4.0)),
			"vel": Vector2(cos(spread) * spd * dir_sign, sin(spread) * spd - rng.randf_range(12.0, 44.0)),
			"size": rng.randf_range(1.3, 3.6 if is_crit else 2.5),
			"kind": "red" if (is_crit and i < 4) else ("white" if i % 4 == 0 else "ink"),
		})

	_label = Label.new()
	_label.text = ("暴击 %d！" % damage) if is_crit else str(damage)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_offset = Vector2(-46 + rng.randi_range(-4, 4), -38)
	_label.position = _offset
	_label.size = Vector2(92, 18)
	_label.add_theme_constant_override("outline_size", 2)
	_label.add_theme_color_override("font_outline_color", Color("110e12"))
	_label.add_theme_color_override(
		"font_color",
		Color("ff9c78") if is_crit else Color(0.93, 0.90, 0.84, 1.0),
	)
	add_child(_label)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	for d in _drops:
		var vel: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel * delta
		d["vel"] = vel * 0.90 + Vector2(0.0, 165.0 * delta)
	if _label != null:
		_offset.y += _label_vel_y * delta
		var xf := get_global_transform_with_canvas()
		var pos := WorldHintClamp.clamp_top_left(xf.origin + _offset, _label.size)
		_label.scale = Vector2.ONE / xf.get_scale()
		_label.position = xf.affine_inverse() * pos.round()
		_label_vel_y *= 0.92
		var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
		_label.modulate.a = 1.0 - maxf(0.0, (t - 0.55) / 0.45)
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var burst_alpha: float = clampf(1.0 - t * 1.35, 0.0, 1.0)
	if burst_alpha > 0.01:
		var ring_r: float = lerpf(4.0, 22.0 if _is_crit else 15.0, minf(1.0, t * 2.2))
		draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 20, Color(0.06, 0.07, 0.09, 0.78 * burst_alpha), 2.0)
		draw_arc(
			Vector2.ZERO,
			ring_r * 0.72,
			0.0,
			TAU,
			16,
			Color(0.86, 0.25, 0.22, 0.85 * burst_alpha) if _is_crit else Color(0.92, 0.89, 0.83, 0.80 * burst_alpha),
			1.2,
		)
	var drop_alpha: float = 1.0 - t * 0.85
	if _is_crit and t < 0.7:
		var seal_a: float = clampf(1.0 - t / 0.7, 0.0, 1.0)
		var sc: float = lerpf(1.35, 1.0, clampf(t / 0.22, 0.0, 1.0))
		var c: Vector2 = Vector2(13.0, -20.0)
		var h: float = 6.5 * sc
		draw_rect(Rect2(c - Vector2(h, h), Vector2(h * 2.0, h * 2.0)), Color(0.82, 0.21, 0.17, 0.88 * seal_a), false, 1.4)
		draw_line(c + Vector2(-h * 0.45, 0.0), c + Vector2(h * 0.45, 0.0), Color(0.96, 0.88, 0.78, 0.92 * seal_a), 1.2)
		draw_line(c + Vector2(0.0, -h * 0.5), c + Vector2(0.0, h * 0.5), Color(0.96, 0.88, 0.78, 0.92 * seal_a), 1.2)
		draw_line(c + Vector2(-h * 0.3, h * 0.32), c + Vector2(h * 0.3, h * 0.32), Color(0.96, 0.88, 0.78, 0.86 * seal_a), 1.0)
	for d in _drops:
		var pos: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.5)
		var kind: String = str(d["kind"])
		var col: Color = Color(0.055, 0.067, 0.082, 0.95 * drop_alpha)
		if kind == "red":
			col = Color(0.85, 0.24, 0.21, 0.95 * drop_alpha)
		elif kind == "white":
			col = Color(0.93, 0.90, 0.84, 0.88 * drop_alpha)
		draw_circle(pos, maxf(0.8, sz), col)
