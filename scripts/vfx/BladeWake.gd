extends Node2D
## Fixed-length history, sampled once per rendered pose after sprite animation.
var tips := PackedVector2Array()
var roots := PackedVector2Array()
var heavy := false
var thrust := false
var age := 0.0
var ground_age := 1.0
var ground_center := Vector2.ZERO
var ground_radius := 0.0

func reset() -> void:
	tips.clear()
	roots.clear()
	queue_redraw()

func sample(grip: Vector2, tip: Vector2, pose: String) -> void:
	heavy = pose in ["heavy_cleave","heavy_sweep","hammer_slam","hammer_swing"]
	thrust = pose == "thrust"
	if not tips.is_empty():
		var gap := tips[-1].distance_to(tip)
		if gap < 0.75:
			return
		if gap > 72.0:
			reset()
	tips.append(tip)
	roots.append(grip.lerp(tip,0.64 if thrust else 0.39))
	if tips.size() > (6 if heavy else 4):
		tips.remove_at(0)
		roots.remove_at(0)
	age = 0.0
	queue_redraw()

func slam(center: Vector2, radius: float) -> void:
	ground_center = center
	ground_radius = clampf(radius * 0.56, 32.0, 76.0)
	ground_age = 0.0

func _process(delta: float) -> void:
	if not tips.is_empty():
		age += delta
		if age > 0.075:
			reset()
		queue_redraw()
	if ground_age < 0.29:
		ground_age += delta
		queue_redraw()

func _draw() -> void:
	for i in range(1,tips.size()):
		var k := float(i) / float(tips.size() - 1) * maxf(0,1.0 - age / 0.075)
		var a := to_local(tips[i-1])
		var b := to_local(tips[i])
		var h := to_local(roots[i-1])
		var j := to_local(roots[i])
		# Thin dry-brush filaments along the actual leading edge, including axial thrusts.
		draw_line(a, b, Color(0.04,0.08,0.11,0.55*k), 5 if heavy else 3)
		draw_line(a, b, Color(0.93,0.94,0.82,0.94*k), 2 if heavy else 1)
		for q in [0.16,0.24,0.45,0.79]:
			draw_line(a.lerp(h,q), b.lerp(j,q), Color(0.57,0.78,0.79,(1.0-q)*k*0.55), 2)
		draw_line(j,b,Color(0.87,0.90,0.81,0.32*k),1)
	if ground_age >= 0.29:
		return
	var t := ground_age / 0.29
	var center := to_local(ground_center)
	for side in [-1,1]:
		var r := ground_radius * (1.0 - (1.0-t)*(1.0-t))
		var point := center + Vector2(r * side,0)
		draw_line(point,point - Vector2(side * r * 0.67, 1),Color(0.87,0.82,0.66,0.94*(1-t)),2)
		for i in 11:
			var fly := Vector2(side*r*(0.29+0.07*i), -4*t*(1-t)*(4+(i*13)%21))
			var dust := Color(0.87,0.80,0.64,0.87*(1-t)) if i%3==0 else Color(0.08,0.11,0.12,1-t)
			draw_rect(Rect2((center+fly).round(),Vector2(2+i%3,1+i%2)),dust)
