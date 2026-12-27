extends Node2D
## 断钟残廊入口。石券、远山和踏跺按半个逻辑像素绘制一次，动态光点由入口绘制。

const INK := Color("151f25")

func block(x: int, y: int, w: int, h: int, color: Color) -> void:
	draw_rect(Rect2(x, y, w, h), color)


func _draw() -> void:
	# 雾中远山，侧壁压暗到门洞内沿。
	for y in range(-105, -3):
		var half_width := 32 if y >= -74 else floori(sqrt(1024.0 - pow(y + 74, 2)))
		var mist := clampf(1.0 - absf(y + 48.0) / 49.0, 0, 1)
		block(-half_width, y, 2 * half_width, 1, Color("1a2832").lerp(Color("91b4b1"), mist * mist))
	for side in [-1, 1]:
		for i in range(31):
			var x: int = i * side
			var top := -40 - floori(i * 0.76 + sin(i * 0.33 + side) * 4)
			block(x, top, 1, -top - 4, Color("344851") if side == 1 else Color("43565d"))
		for i in range(10):
			var x: int = (23 + i) * side
			block(x, -93 + i * 2, 1, 89 - i * 2, Color(0.055, 0.10, 0.13, 0.14 + 0.07 * i))
	# 隔雾可见的钟楼。
	block(4, -74, 1, 10, Color("45565a"))
	for tier in range(2):
		var eave := -65 + tier * 8
		for i in range(5):
			var width := i * 2 + 1 + tier * 2
			block(4 - width, eave + i, width * 2 + 1, 1, Color("384950"))
		block(-6 - 2*tier, eave + 3, 3, 1, Color("384950"))
		block(12 + 2*tier, eave + 3, 3, 1, Color("384950"))
		block(-1 - tier, eave + 5, 11 + tier * 2, 4, Color("485e61"))
		for i in [1, 4, 7]:
			block(i, eave + 5, 1, 3, Color("c2b58f"))
	# 深处的台阶收窄、变浅。
	var y := -4
	for i in range(11):
		var width := 30 - i * 2
		var rise := 6 - i / 3
		var center := i / 2
		var stone := Color("223136").lerp(Color("748b8c"), i * 0.07)
		y -= rise
		block(center - width, y, width * 2, rise, stone)
		block(center - width, y, width * 2, 1, stone.lightened(0.26))
		block(center - width, y + rise - 1, width * 2, 1, stone.darkened(0.27))
		block(center + (3 if i % 2 else -6), y, 1, rise, stone.darkened(0.24))
	# 十五块楔形券石，每一圈都有向内的阴影和向上的受光面。
	for dy in range(-49, 0):
		for x in range(-49, 50):
			var radius := sqrt(x * x + dy * dy)
			if radius > 48 or radius < 29:
				continue
			var angle := atan2(dy, x) + PI
			var joint := fposmod(angle * 15.0 / PI, 1.0)
			var col := Color("445057").lightened(0.06 * sin(floor(angle * 15.0 / PI) * 14.7))
			if radius < 35:
				col = Color("172229") if x < 0 else Color("29333a")
			if radius > 46 or radius < 30 or joint < 0.075:
				col = INK
			elif radius > 44:
				col = Color("78817d")
			elif radius > 43:
				col = Color("333d40")
			elif radius < 36 and radius >= 35:
				col = Color("ad9060")
			elif joint > 0.90:
				col = col.lightened(0.13)
			block(x, dy - 74, 1, 1, col)
	for side in [-1, 1]:
		var center: int = side * 39
		block(center - 10, -74, 21, 74, INK)
		for i in range(5):
			var top := -70 + i * 13
			block(center - 8, top, 17, 12, Color("38444a"))
			block(center - 7, top, 11, 1, Color("657478"))
			block(center - 7, top + 1, 2, 10, Color("515b5a"))
			block(center + 5, top + 1, 4, 11, Color("243139"))
			block(center - 1, top, 1, 12, Color("76694e"))
			block(center + 1, top, 1, 12, Color("232d33"))
			block(center - 8 * side - 1, top, 3, 12, Color("1a272f"))
		for top in [-78, -12]:
			block(center - 13, top, 27, 12, INK)
			block(center - 12, top + 1, 25, 3, Color("6b736d"))
			block(center - 10, top + 5, 21, 5, Color("404b50"))
			block(center - 9, top + 5, 19, 1, Color("a28453"))
			block(center - 13, top, 18, 1, Color("7d8058"))
		# 护门铜铃与旧绳结。
		var peg: int = side * 27
		block(peg - 1, -85, 2, 19, Color("43392c"))
		block(peg - 3, -68, 6, 7, Color("69513a"))
		block(peg - 2, -67, 4, 5, Color("e2ad59"))
		block(peg - 1, -66, 2, 4, Color("ffe9ad"))
		block(peg - 4, -62, 8, 2, Color("96704c"))
		block(peg - 1, -60, 2, 7, Color("834336"))
		# 潮湿的苔沿石缝向下生长，左右错落。
		for root: Vector2i in [Vector2i(center - 11, -78), Vector2i(center + 4, -12), Vector2i(side * 29, -112)]:
			for i in range(15):
				var depth := roundi(2 + 2 * sin(i * 0.65 + root.y) + cos(i * 1.87 + side))
				var y0 := root.y + (roundi(float(i) * side * 0.72) if root.y < -80 else 0)
				var x0 := root.x + i - (7 if root.y < -80 else 0)
				if depth > 0:
					block(x0, y0 - 1, 1, depth + 1, Color("343f38"))
					block(x0, y0 - 1, 1, 1 + depth / 2, Color("596348"))
				if depth >= 4:
					block(x0, y0 - 2, 1, 1, Color("919066"))
		for i in range(5):
			var cx: int = center + side * 7
			var cy: int = -57 + 10 * i + side * 3
			block(cx - 2, cy, 3, 1, Color("222e33"))
			block(cx - 3, cy + 1, 2, 1, Color("49585a"))
	block(-30, -5, 60, 5, INK)
	block(-30, -5, 60, 2, Color("818078"))
	block(-6, -122, 13, 15, INK)
	block(-5, -121, 11, 12, Color("645942"))
	block(-4, -120, 9, 10, Color("303f42"))
	for i in range(4):
		block(-i, -118 + i, 2 * i + 1, 1, Color("cbaa66"))
	block(-1, -114, 3, 3, Color("a98549"))
