extends Node2D
class_name InkSlashArc
## 水墨枯笔挥砍刀光（70% 浓墨黑 + 20% 宣纸飞白与冷青，朱砂红仅用于暴击点睛，杜绝廉价全红）。

var facing: int = 1
var arc_style: String = "slash_down"
var is_crit: bool = false
var is_heavy: bool = false

var _elapsed: float = 0.0
var _duration: float = 0.17
var _droplets: Array[Dictionary] = []


func setup(p_facing: int, p_style: String, p_heavy: bool = false, p_crit: bool = false) -> void:
	z_index = 14
	facing = 1 if p_facing >= 0 else -1
	arc_style = p_style
	is_heavy = p_heavy
	is_crit = p_crit
	_duration = 0.21 if p_heavy else 0.16
	_seed_droplets()
	queue_redraw()


func _seed_droplets() -> void:
	_droplets.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var count: int = 11 if is_heavy else 7
	for i in range(count):
		var angle: float = rng.randf_range(-1.15, 1.05)
		var radius: float = rng.randf_range(18.0, 42.0 if is_heavy else 34.0)
		var speed: float = rng.randf_range(28.0, 76.0)
		_droplets.append({
			"pos": Vector2(cos(angle) * radius * facing, sin(angle) * radius * 0.72),
			"vel": Vector2(cos(angle) * speed * facing, sin(angle) * speed - rng.randf_range(8.0, 26.0)),
			"size": rng.randf_range(1.2, 2.8 if is_heavy else 2.2),
			"is_white": i % 4 == 0,
			"is_red": is_crit and i == 0,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	for d in _droplets:
		var vel: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel * delta
		d["vel"] = vel * 0.92 + Vector2(0.0, 95.0 * delta)
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	var radius_x: float = (44.0 if is_heavy else 35.0) * (0.88 + 0.16 * t)
	var radius_y: float = (28.0 if is_heavy else 22.0) * (0.90 + 0.12 * t)
	var thickness: float = (15.5 if is_heavy else 11.0) * (1.0 - t * 0.55)

	var start_deg: float = -105.0
	var end_deg: float = 68.0
	if arc_style == "slash_up":
		start_deg = 85.0
		end_deg = -98.0
	elif arc_style == "slash_cleave" or arc_style == "slash_heavy":
		start_deg = -125.0
		end_deg = 92.0

	var segments: int = 16
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	var mid_pts: PackedVector2Array = PackedVector2Array()
	var core_pts: PackedVector2Array = PackedVector2Array()

	for i in range(segments + 1):
		var u: float = float(i) / float(segments)
		var deg: float = lerpf(start_deg, end_deg, u)
		var rad: float = deg_to_rad(deg)
		var taper: float = sin(u * PI)
		var local_w: float = maxf(0.8, thickness * taper)
		var dir: Vector2 = Vector2(cos(rad) * facing, sin(rad))
		var base: Vector2 = Vector2(dir.x * radius_x, dir.y * radius_y)
		var normal: Vector2 = dir.normalized()
		outer_pts.append(base + normal * (local_w * 0.58))
		inner_pts.append(base - normal * (local_w * 0.42))
		mid_pts.append(base + normal * (local_w * 0.14))
		core_pts.append(base + normal * (local_w * 0.30))

	# 1. 外层 70% 浓墨黑主体弧面
	var poly: PackedVector2Array = PackedVector2Array()
	for pt in outer_pts:
		poly.append(pt)
	for i in range(inner_pts.size() - 1, -1, -1):
		poly.append(inner_pts[i])
	draw_colored_polygon(poly, Color(0.055, 0.067, 0.082, 0.90 * alpha))

	# 2. 中层冷青墨气（重击或三段斩更明显，占比 ~20%）
	var cyan_color: Color = Color(0.45, 0.66, 0.72, (0.72 if is_heavy else 0.45) * alpha)
	draw_polyline(mid_pts, cyan_color, maxf(1.2, thickness * 0.28), false)

	# 3. 内刃宣纸飞白枯笔断线
	var white_color: Color = Color(0.92, 0.89, 0.84, 0.92 * alpha)
	draw_polyline(core_pts, white_color, maxf(1.0, thickness * 0.16), false)

	# 4. 暴击点睛朱砂细锋（仅暴击出现，严控 ≤10%）
	if is_crit:
		var crit_pts: PackedVector2Array = core_pts.slice(4, segments - 2)
		draw_polyline(crit_pts, Color(0.82, 0.22, 0.20, 0.95 * alpha), 1.6, false)

	# 5. 飞溅墨点与零星飞白
	for d in _droplets:
		var pos: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.55)
		var col: Color = Color(0.05, 0.06, 0.08, 0.92 * alpha)
		if bool(d["is_red"]):
			col = Color(0.84, 0.23, 0.20, 0.95 * alpha)
		elif bool(d["is_white"]):
			col = Color(0.92, 0.89, 0.84, 0.82 * alpha)
		draw_circle(pos, maxf(0.8, sz), col)
