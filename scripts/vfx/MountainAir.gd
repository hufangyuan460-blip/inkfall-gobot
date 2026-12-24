extends Node2D
## One room-owned veil and one batch of sparse motes. No per-particle nodes.
const AIR := preload("res://shaders/mountain_air.gdshader")
var wash := ShaderMaterial.new()
var mode: String
var elapsed := 0.0
var scroll := 0.0
var ground := 230.0

func setup(id: String, floor_y: float) -> void:
	name = "MountainAir"
	ground = floor_y
	mode = "leaves" if id == "ch1_02" else ("embers" if id in ["camp_temple","pro_03","pro_04","ch1_04"] else "rain")
	z_index = 4
	var sky := ColorRect.new()
	sky.name = "CloudBelt"
	sky.size = Vector2(480,270)
	sky.z_index = -12
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.shader = AIR
	wash.set_shader_parameter("shafts", 0.88 if mode == "leaves" else 0.36)
	sky.material = wash
	add_child(sky)

func _process(delta: float) -> void:
	elapsed += delta
	global_transform = get_canvas_transform().affine_inverse()
	scroll = global_position.x
	wash.set_shader_parameter("drift", elapsed)
	wash.set_shader_parameter("scroll", scroll)
	queue_redraw()

func _draw() -> void:
	var floor_y := clampf(to_local(Vector2(scroll, ground)).y, 0.0, 270.0)
	var haze := VfxTextures.get_radial_glow()
	for i in 6:
		var x := wrapf(i * 123.0 + elapsed * (4.0 + i) - scroll * 0.7, -125.0, 613.0)
		var y := floor_y - 12.0 - (i % 3) * 9.0 + sin(elapsed * 0.44 + i) * 4.0
		draw_texture_rect(haze, Rect2(roundf(x) - 128, roundf(y) - 15, 256, 30), false, Color(0.64,0.73,0.76,0.23))
	for i in (70 if mode == "rain" else 23):
		var depth := float(i % 5) * 0.2
		var t := elapsed * (0.6 + depth)
		var x := float(i * 173) - scroll * (0.22 + depth)
		var y := float(i * 97)
		match mode:
			"rain":
				var a := Vector2(wrapf(x - t * 45.0, 0, 485), wrapf(y + t * 216.0, -12, floor_y)).round()
				draw_line(a, a + Vector2(-1, 4 + int(depth * 9)), Color(0.79,0.87,0.91,0.10 + depth * 0.17))
			"leaves":
				var spin := sin(t * 2.4 + i)
				var a := Vector2(wrapf(x - t * 16 + spin * 11, -6, 486), wrapf(y + t * 16, -6, floor_y)).round()
				var b := a + Vector2(3 + roundf(depth * 4), roundf(3.0 * spin))
				var c := Color(0.64,0.70,0.53,0.63) if i % 4 == 0 else Color(0.05,0.12,0.13,0.76)
				draw_line(a, b, c)
				draw_line(a.lerp(b,0.2) + Vector2.DOWN, a.lerp(b,0.7) + Vector2.DOWN, c)
			"embers":
				var a := Vector2(wrapf(x + sin(t + i) * 7, 0, 480), wrapf(y - t * 15, 15, floor_y)).round()
				draw_rect(Rect2(a,Vector2(1,1 + int(depth * 1.5))), Color(1.0,0.66,0.32,0.44 + sin(t * 3.0 + i) * 0.32))
