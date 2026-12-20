extends Node2D
class_name ParryDeflectVfx
## 完美弹反/完美闪避爆发特效：
## - 十字金属火花（高亮暖白/琥珀十字星芒 + 飞溅火星）；
## - 墨色涟漪（两圈扩散墨环 + 黑墨飞溅）；
## - 0.15s 慢动作由 GameState 触发，本节点仅负责视觉表现。

var _kind: String = "parry"
var _facing: int = 1
var _elapsed: float = 0.0
var _duration: float = 0.42
var _sparks: Array[Dictionary] = []
var _drops: Array[Dictionary] = []


func setup(kind: String, facing: int) -> void:
	_kind = kind
	_facing = 1 if facing >= 0 else -1
	z_index = 20
	add_to_group("parry_vfx")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var spark_n: int = 20 if kind == "parry" else 12
	for i in range(spark_n):
		var ang: float = rng.randf_range(0.0, TAU)
		var spd: float = rng.randf_range(70.0, 210.0 if kind == "parry" else 150.0)
		_sparks.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"len": rng.randf_range(4.0, 12.0),
			"life": rng.randf_range(0.6, 1.0),
		})
	for i in range(12):
		var ang2: float = rng.randf_range(0.0, TAU)
		var spd2: float = rng.randf_range(30.0, 120.0)
		_drops.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(cos(ang2), sin(ang2) * 0.72 - 0.25) * spd2,
			"size": rng.randf_range(1.6, 3.8),
		})
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	for s in _sparks:
		var vel: Vector2 = s["vel"] as Vector2
		s["pos"] = (s["pos"] as Vector2) + vel * delta
		s["vel"] = vel * 0.88 + Vector2(0.0, 110.0 * delta)
	for d in _drops:
		var vel2: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel2 * delta
		d["vel"] = vel2 * 0.90 + Vector2(0.0, 130.0 * delta)
	queue_redraw()


func _draw() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var fade: float = 1.0 - pow(t, 1.3)
	var burst: float = clampf(1.0 - t * 2.8, 0.0, 1.0)

	# 1. 墨色涟漪（双环扩散）
	var ring_r: float = lerpf(6.0, 46.0, pow(t, 0.55))
	draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 34, Color(0.05, 0.06, 0.08, 0.82 * fade), 3.2)
	draw_arc(Vector2.ZERO, ring_r * 0.72, 0.0, TAU, 28, Color(0.38, 0.56, 0.60, 0.62 * fade), 1.4)
	draw_arc(Vector2.ZERO, ring_r * 1.12, 0.0, TAU, 28, Color(0.92, 0.88, 0.80, 0.42 * fade), 1.0)

	# 2. 十字金属火花（弹反：巨型十字星芒；闪避：冷青斜十字）
	var cross_reach: float = lerpf(10.0, 42.0 if _kind == "parry" else 26.0, pow(minf(1.0, t * 3.2), 0.6)) * (1.0 - t * 0.55)
	var main_col: Color = Color(1.0, 0.94, 0.74, 0.98 * maxf(burst, fade * 0.35)) if _kind == "parry" else Color(0.80, 0.94, 0.94, 0.92 * maxf(burst, fade * 0.35))
	var core_col: Color = Color(1.0, 1.0, 0.94, 0.98 * fade)
	if _kind == "parry":
		draw_line(Vector2(-cross_reach, 0.0), Vector2(cross_reach, 0.0), main_col, 3.2)
		draw_line(Vector2(0.0, -cross_reach * 1.18), Vector2(0.0, cross_reach * 1.18), main_col, 3.2)
		draw_line(Vector2(-cross_reach * 0.55, -cross_reach * 0.55), Vector2(cross_reach * 0.55, cross_reach * 0.55), main_col, 1.4)
		draw_line(Vector2(-cross_reach * 0.45, cross_reach * 0.45), Vector2(cross_reach * 0.45, -cross_reach * 0.45), main_col, 1.4)
		draw_circle(Vector2.ZERO, 5.0 * maxf(0.4, fade), Color(1.0, 0.98, 0.90, 0.92 * fade))
	else:
		draw_line(Vector2(-cross_reach, -cross_reach * 0.6), Vector2(cross_reach, cross_reach * 0.6), main_col, 2.4)
		draw_line(Vector2(-cross_reach * 0.6, cross_reach), Vector2(cross_reach * 0.6, -cross_reach), main_col, 2.4)
		draw_circle(Vector2.ZERO, 4.0 * fade, Color(0.86, 0.96, 0.94, 0.88 * fade))
		draw_circle(Vector2.ZERO, 2.0 * fade, core_col)

	# 3. 飞溅金属火星
	for s in _sparks:
		var pos: Vector2 = s["pos"] as Vector2
		var sl: float = float(s["len"]) * fade
		var vel: Vector2 = s["vel"] as Vector2
		var tail: Vector2 = pos - vel.normalized() * sl
		var scol: Color = Color(1.0, 0.88, 0.56, 0.94 * fade) if _kind == "parry" else Color(0.74, 0.90, 0.92, 0.84 * fade)
		draw_line(tail, pos, scol, 1.6)
		draw_circle(pos, 1.2, Color(1.0, 0.98, 0.88, 0.95 * fade))

	# 4. 墨滴飞溅
	for d in _drops:
		var pos2: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.45)
		draw_circle(pos2, maxf(0.8, sz), Color(0.05, 0.06, 0.08, 0.88 * fade))
		if _kind == "parry":
			draw_circle(pos2 + Vector2(0.8, -0.8), maxf(0.5, sz * 0.35), Color(0.86, 0.30, 0.24, 0.70 * fade))
