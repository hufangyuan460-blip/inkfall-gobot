extends Node2D
class_name WaterShimmer
## 夜雨地面/水面微光：沿地面分布的低透明度横向流动波光（无硬边，跟随镜头坐标固定在世界空间）。

var span_width: float = 480.0
var ground_y: float = 228.0
var glint_count: int = 14
var tint: Color = Color(0.62, 0.76, 0.80, 0.20)

var _t: float = 0.0
var _seeds: Array[Dictionary] = []


func configure(p_span: float, p_ground_y: float) -> void:
	span_width = maxf(120.0, p_span)
	ground_y = p_ground_y
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x51A7 + int(p_span)
	var n: int = maxi(6, int(ceil(span_width / 110.0)) * 2)
	glint_count = n
	_seeds.clear()
	for i in range(n):
		_seeds.append({
			"x": rng.randf_range(8.0, span_width - 8.0),
			"len": rng.randf_range(9.0, 26.0),
			"y": ground_y - rng.randf_range(1.0, 5.0),
			"spd": rng.randf_range(0.55, 1.25),
			"ph": rng.randf_range(0.0, TAU),
			"a": rng.randf_range(0.45, 1.0),
		})
	z_index = 3
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	for s in _seeds:
		var pulse: float = 0.5 + 0.5 * sin(_t * float(s["spd"]) * 2.4 + float(s["ph"]))
		var a: float = tint.a * float(s["a"]) * pulse
		if a <= 0.005:
			continue
		var x: float = float(s["x"]) + sin(_t * float(s["spd"]) + float(s["ph"])) * 4.0
		var y: float = float(s["y"])
		var l: float = float(s["len"]) * (0.65 + 0.35 * pulse)
		draw_line(Vector2(x - l * 0.5, y), Vector2(x + l * 0.5, y), Color(tint.r, tint.g, tint.b, a), 1.0)
		draw_line(Vector2(x - l * 0.28, y + 1.2), Vector2(x + l * 0.34, y + 1.2), Color(0.92, 0.90, 0.84, a * 0.35), 0.8)
