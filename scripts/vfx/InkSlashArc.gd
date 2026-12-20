extends Node2D
class_name InkSlashArc
## 水墨飞白弧形刀光（笔锋拖尾 + 黑墨飞溅 + 朱砂暴击印记）：
## - 主体：浓墨湿笔弧面 + 破墨灰韵 + 宣纸飞白枯笔断续条纹（非细白弧线）；
## - 笔锋：刀锋末端甩出 3 道飞白拖尾，带速度流线；
## - 暴击：朱砂方印「暴」纹落款 + 朱砂锋线 + 朱砂墨点（严控 ≤10% 比例）。

var facing: int = 1
var arc_style: String = "slash_down"
var is_crit: bool = false
var is_heavy: bool = false

var _elapsed: float = 0.0
var _duration: float = 0.17
var _droplets: Array[Dictionary] = []
var _streaks: Array[Dictionary] = []
var _seal_pos: Vector2 = Vector2.ZERO


func setup(p_facing: int, p_style: String, p_heavy: bool = false, p_crit: bool = false) -> void:
	z_index = 14
	facing = 1 if p_facing >= 0 else -1
	arc_style = p_style
	is_heavy = p_heavy
	is_crit = p_crit
	_duration = 0.24 if p_heavy else 0.18
	_seed_droplets()
	_seed_streaks()
	queue_redraw()


func _arc_angles() -> Vector2:
	var start_deg: float = -108.0
	var end_deg: float = 66.0
	if arc_style == "slash_up":
		start_deg = 86.0
		end_deg = -100.0
	elif arc_style == "slash_cleave" or arc_style == "slash_heavy":
		start_deg = -128.0
		end_deg = 94.0
	elif arc_style == "plunge":
		start_deg = -80.0
		end_deg = 80.0
	return Vector2(start_deg, end_deg)


func _seed_streaks() -> void:
	_streaks.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var ang_pair: Vector2 = _arc_angles()
	var end_rad: float = deg_to_rad(ang_pair.y)
	var dir: Vector2 = Vector2(cos(end_rad) * float(facing), sin(end_rad))
	var normal: Vector2 = Vector2(-dir.y, dir.x) * float(facing)
	for i in range(4):
		var off: float = rng.randf_range(-6.0, 7.0) * (1.5 if is_heavy else 1.0)
		var start_r: float = rng.randf_range(26.0, 36.0)
		var len_r: float = rng.randf_range(18.0, 34.0) * (1.25 if is_heavy else 1.0)
		_streaks.append({
			"a": dir * start_r + normal * off,
			"b": dir * (start_r + len_r) + normal * (off + rng.randf_range(-4.0, 4.0)),
			"w": rng.randf_range(0.8, 2.2),
			"white": i >= 2,
		})
	_seal_pos = dir * 34.0 + normal * 8.0


func _seed_droplets() -> void:
	_droplets.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var count: int = 20 if is_heavy else 14
	for i in range(count):
		var angle: float = rng.randf_range(-1.15, 1.05)
		var radius: float = rng.randf_range(18.0, 46.0 if is_heavy else 37.0)
		var speed: float = rng.randf_range(32.0, 92.0)
		_droplets.append({
			"pos": Vector2(cos(angle) * radius * facing, sin(angle) * radius * 0.72),
			"vel": Vector2(cos(angle) * speed * facing, sin(angle) * speed - rng.randf_range(8.0, 30.0)),
			"size": rng.randf_range(1.3, 3.4 if is_heavy else 2.7),
			"is_white": i % 5 == 0,
			"is_red": is_crit and i < 3,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	for d in _droplets:
		var vel: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel * delta
		d["vel"] = vel * 0.92 + Vector2(0.0, 105.0 * delta)
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	var grow: float = 0.88 + 0.16 * t
	var radius_x: float = (48.0 if is_heavy else 38.0) * grow
	var radius_y: float = (30.0 if is_heavy else 24.0) * grow
	var thickness: float = (17.5 if is_heavy else 12.5) * (1.0 - t * 0.50)
	var ang_pair: Vector2 = _arc_angles()
	var start_deg: float = ang_pair.x
	var end_deg: float = ang_pair.y
	var segments: int = 20

	# 1. 外层湿墨弧面 + 破墨中层
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	var mid_outer: PackedVector2Array = PackedVector2Array()
	var mid_inner: PackedVector2Array = PackedVector2Array()
	var core_pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments + 1):
		var u: float = float(i) / float(segments)
		var deg: float = lerpf(start_deg, end_deg, u)
		var rad: float = deg_to_rad(deg)
		# 笔锋：起笔厚重、出锋收细
		var taper: float = pow(sin(clampf(u, 0.0, 1.0) * PI), 0.62) * (1.18 - 0.62 * u)
		var local_w: float = maxf(0.55, thickness * taper)
		var dir: Vector2 = Vector2(cos(rad) * float(facing), sin(rad))
		var base: Vector2 = Vector2(dir.x * radius_x, dir.y * radius_y)
		var normal: Vector2 = dir.normalized()
		outer_pts.append(base + normal * (local_w * 0.64))
		inner_pts.append(base - normal * (local_w * 0.40))
		mid_outer.append(base + normal * (local_w * 0.22))
		mid_inner.append(base - normal * (local_w * 0.12))
		core_pts.append(base + normal * (local_w * 0.10))

	var ink_poly: PackedVector2Array = PackedVector2Array()
	for pt in outer_pts:
		ink_poly.append(pt)
	for i in range(inner_pts.size() - 1, -1, -1):
		ink_poly.append(inner_pts[i])
	draw_colored_polygon(ink_poly, Color(0.045, 0.055, 0.068, 0.93 * alpha))

	var wash_poly: PackedVector2Array = PackedVector2Array()
	for pt in mid_outer:
		wash_poly.append(pt)
	for i in range(mid_inner.size() - 1, -1, -1):
		wash_poly.append(mid_inner[i])
	draw_colored_polygon(wash_poly, Color(0.16, 0.22, 0.25, 0.58 * alpha))
	draw_polyline(mid_outer, Color(0.45, 0.66, 0.72, (0.70 if is_heavy else 0.42) * alpha), maxf(1.0, thickness * 0.22), false)

	# 2. 宣纸飞白枯笔（断续条纹，不是连续细白线）
	for i in range(0, core_pts.size() - 1):
		if i % 3 == 2:
			continue
		var a: Vector2 = core_pts[i]
		var b: Vector2 = core_pts[i + 1]
		var seg_alpha: float = (0.96 if i % 3 == 0 else 0.62) * alpha
		var w: float = maxf(0.9, thickness * (0.11 + 0.05 * float(i % 3)))
		draw_line(a, b, Color(0.94, 0.91, 0.85, seg_alpha), w)
	# 第二层飞白细丝
	var dry_count: int = 5 if is_heavy else 3
	for d_i in range(dry_count):
		var offset: float = (float(d_i) + 0.5) / float(dry_count)
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(int(float(segments) * 0.18), int(float(segments) * 0.92)):
			if (i + d_i) % 4 == 0:
				continue
			var pt: Vector2 = outer_pts[i].lerp(inner_pts[i], offset * 0.85)
			pts.append(pt)
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.90, 0.87, 0.80, (0.42 if d_i % 2 == 0 else 0.26) * alpha), 1.0, false)

	# 3. 笔锋拖尾速度流线
	for s in _streaks:
		var a2: Vector2 = (s["a"] as Vector2) * (0.92 + 0.10 * t)
		var b2: Vector2 = (s["b"] as Vector2) * (0.92 + 0.10 * t)
		var col_s: Color = Color(0.92, 0.89, 0.82, 0.78 * alpha) if bool(s["white"]) else Color(0.06, 0.075, 0.09, 0.84 * alpha)
		draw_line(a2, b2, col_s, float(s["w"]) * (1.0 - t * 0.35))

	# 4. 朱砂暴击印记（方印 + 朱砂锋线 + 交叉印痕）
	if is_crit:
		var crit_pts: PackedVector2Array = core_pts.slice(4, segments - 2)
		draw_polyline(crit_pts, Color(0.84, 0.22, 0.19, 0.96 * alpha), 2.0, false)
		var seal_t: float = clampf(t / 0.28, 0.0, 1.0)
		var seal_size: float = 7.5 * lerpf(1.45, 1.0, seal_t)
		var c: Vector2 = _seal_pos
		var rot: float = 0.16 * float(facing)
		var axes: Array[Vector2] = [Vector2(cos(rot), sin(rot)), Vector2(-sin(rot), cos(rot))]
		var corners: PackedVector2Array = PackedVector2Array([
			c - axes[0] * seal_size - axes[1] * seal_size,
			c + axes[0] * seal_size - axes[1] * seal_size,
			c + axes[0] * seal_size + axes[1] * seal_size,
			c - axes[0] * seal_size + axes[1] * seal_size,
		])
		draw_colored_polygon(corners, Color(0.80, 0.20, 0.16, 0.92 * alpha))
		draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]]), Color(0.98, 0.90, 0.78, 0.86 * alpha), 1.1, false)
		# 印面「绝」意双横竖纹
		draw_line(c + axes[1] * -seal_size * 0.55, c + axes[1] * seal_size * 0.55, Color(0.98, 0.92, 0.82, 0.92 * alpha), 1.3)
		draw_line(c + axes[0] * -seal_size * 0.5, c + axes[0] * seal_size * 0.5, Color(0.98, 0.92, 0.82, 0.92 * alpha), 1.3)
		draw_line(c + axes[0] * -seal_size * 0.3 + axes[1] * seal_size * 0.5, c + axes[0] * seal_size * 0.3 + axes[1] * seal_size * 0.5, Color(0.98, 0.92, 0.82, 0.86 * alpha), 1.1)
		# 朱砂飞溅星点
		for ri in range(3):
			var ang_r: float = 0.7 + float(ri) * 0.9
			var rp: Vector2 = c + Vector2(cos(ang_r), sin(ang_r)) * (seal_size + 5.0 + 4.0 * seal_t)
			draw_circle(rp, maxf(0.8, 2.2 * (1.0 - seal_t * 0.5)), Color(0.86, 0.24, 0.20, 0.86 * alpha))

	# 5. 黑墨飞溅粒子
	for d in _droplets:
		var pos: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.55)
		var col: Color = Color(0.045, 0.055, 0.068, 0.94 * alpha)
		if bool(d["is_red"]):
			col = Color(0.86, 0.24, 0.20, 0.95 * alpha)
		elif bool(d["is_white"]):
			col = Color(0.93, 0.90, 0.84, 0.84 * alpha)
		draw_circle(pos, maxf(0.75, sz), col)
		if not bool(d["is_white"]) and sz > 1.8:
			draw_circle(pos + Vector2(-sz * 0.35, -sz * 0.3), maxf(0.4, sz * 0.28), Color(0.34, 0.42, 0.45, 0.55 * alpha))
