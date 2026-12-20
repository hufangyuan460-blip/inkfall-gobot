extends Node2D
class_name MistGate
## 房间衔接处的「迷雾门 / 石门渐变区」：
## 以柔和雾墙、石碑锚点与缓慢旋升水墨雾气标示出口，配合 SceneRouter 水墨晕染过渡实现无割裂衔接。

const STELE_TEX: String = "res://assets/sprites/tiles/stone_stele.png"

var side: String = "right"
var destination_label: String = ""
var _time: float = 0.0


func setup(p_side: String, p_label: String, pos: Vector2) -> void:
	side = p_side
	destination_label = p_label
	position = pos

	# 同色风化石碑地标锚点（左右房间边界视觉呼应）
	if ResourceLoader.exists(STELE_TEX):
		var stele: Sprite2D = Sprite2D.new()
		stele.texture = load(STELE_TEX)
		stele.centered = true
		stele.offset = Vector2(0.0, -17.0)
		stele.position = Vector2(-14.0 if side == "right" else 14.0, 0.0)
		stele.modulate = Color(0.84, 0.89, 0.90, 0.92)
		add_child(stele)

	# 雾门流动薄雾粒子
	var mist: CPUParticles2D = CPUParticles2D.new()
	mist.position = Vector2(0.0, -48.0)
	mist.amount = 14
	mist.lifetime = 2.6
	mist.preprocess = 1.2
	mist.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	mist.emission_rect_extents = Vector2(14.0, 44.0)
	mist.direction = Vector2(-1.0 if side == "right" else 1.0, -0.35)
	mist.spread = 24.0
	mist.gravity = Vector2(0.0, -6.0)
	mist.initial_velocity_min = 6.0
	mist.initial_velocity_max = 15.0
	mist.scale_amount_min = 4.0
	mist.scale_amount_max = 8.0
	mist.color = Color(0.72, 0.80, 0.82, 0.22)
	add_child(mist)

	# 克制指引牌
	var lbl: Label = Label.new()
	lbl.text = ("%s ▶" % destination_label) if side == "right" else ("◀ %s" % destination_label)
	lbl.position = Vector2(-78.0 if side == "right" else 8.0, -56.0)
	lbl.size = Vector2(72.0, 14.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if side == "right" else HORIZONTAL_ALIGNMENT_LEFT
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.87, 0.74, 0.92))
	add_child(lbl)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# 柔和渐变迷雾门帘（无硬边黑框）
	var pulse: float = 0.85 + 0.15 * sin(_time * 2.2)
	var steps: int = 8
	for i in range(steps):
		var frac: float = float(i) / float(steps)
		var strip_w: float = 34.0 * (1.0 - frac)
		var x0: float = -strip_w if side == "right" else 0.0
		var alpha: float = (0.04 + 0.05 * frac) * pulse
		draw_rect(Rect2(x0, -145.0, strip_w, 150.0), Color(0.66, 0.75, 0.77, alpha))
