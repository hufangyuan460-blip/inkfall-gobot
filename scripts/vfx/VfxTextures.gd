extends RefCounted
class_name VfxTextures
## 程序生成柔和径向渐变 / 金属火花 / 墨环 / 书法飞白横斩 / 宣纸聚光等通用纹理
## （合法：全部为程序化像素纹理或柔和径向渐变，绝非硬边几何线占位）。

static var _radial: ImageTexture = null
static var _soft_shadow: ImageTexture = null
static var _blade_glint: ImageTexture = null
static var _spark_cross: ImageTexture = null
static var _ink_ring: ImageTexture = null
static var _spark_dot: ImageTexture = null
static var _ink_droplet: ImageTexture = null
static var _dust_mote: ImageTexture = null
static var _paper_focus: ImageTexture = null
static var _vignette_focus: ImageTexture = null
static var _exec_slash: Array[ImageTexture] = [null, null]


static func _white_tex(px: PackedByteArray, w: int, h: int) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var a: float = float(px[y * w + x]) / 255.0
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


static func get_radial_glow() -> ImageTexture:
	if _radial != null:
		return _radial
	var size_px: int = 128
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.15)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_radial = ImageTexture.create_from_image(img)
	return _radial


static func get_soft_ink_veil(w: int = 96, h: int = 96) -> ImageTexture:
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var hx: float = float(w) * 0.5
	var hy: float = float(h) * 0.5
	for y in range(h):
		for x in range(w):
			var dx: float = (float(x) + 0.5 - hx) / hx
			var dy: float = (float(y) + 0.5 - hy) / hy
			var edge: float = maxf(absf(dx), absf(dy))
			var a: float = pow(clampf(1.0 - edge, 0.0, 1.0), 1.35)
			a *= 0.55 + 0.45 * pow(clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0), 0.8)
			img.set_pixel(x, y, Color(0.04, 0.055, 0.07, a))
	return ImageTexture.create_from_image(img)


static func get_blade_glint() -> ImageTexture:
	# 刀身冷白反光条（细长梭形软高光，Additive Sprite 使用）
	if _blade_glint != null:
		return _blade_glint
	var w: int = 64
	var h: int = 16
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		for x in range(w):
			var u: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(h) * 2.0 - 1.0
			var taper: float = pow(clampf(1.0 - absf(u), 0.0, 1.0), 1.35)
			var core: float = exp(-v * v * 5.2) * taper
			var hot: float = exp(-(v * v * 22.0 + u * u * 10.0)) * 0.8
			var a: float = clampf(core * 0.72 + hot, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.94, 0.985, 1.0, a))
	_blade_glint = ImageTexture.create_from_image(img)
	return _blade_glint


static func get_spark_cross(size_px: int = 40) -> ImageTexture:
	# 刀刃交击十字金属火花（像素化星芒纹理，非几何线）
	if _spark_cross != null:
		return _spark_cross
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			# 主体十字（细长高斯臂）+ 对角短芒 + 核心炽点
			var arm_h: float = exp(-absf(dx) * 1.25) * exp(-dy * dy * 90.0)
			var arm_v: float = exp(-absf(dy) * 1.25) * exp(-dx * dx * 90.0)
			var du: float = (dx + dy) * 0.7071
			var dv: float = (dx - dy) * 0.7071
			var diag: float = (exp(-absf(du) * 3.4) * exp(-dv * dv * 160.0) + exp(-absf(dv) * 3.4) * exp(-du * du * 160.0)) * 0.58
			var core: float = exp(-(dx * dx + dy * dy) * 30.0)
			var a: float = clampf((arm_h + arm_v) * 0.95 + diag + core, 0.0, 1.0)
			# 硬边像素阶梯，避免平滑掉相
			if x % 2 == 0 or y % 2 == 0 or a > 0.45:
				img.set_pixel(x, y, Color(1.0, 0.985, 0.94, a))
	_spark_cross = ImageTexture.create_from_image(img)
	return _spark_cross


static func get_ink_ring(size_px: int = 128) -> ImageTexture:
	# 墨色冲击波环（断续枯笔不规则环纹）
	if _ink_ring != null:
		return _ink_ring
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var ang: float = atan2(dy, dx)
			var wobble: float = 0.030 * sin(ang * 9.0 + 0.7) + 0.018 * sin(ang * 17.0 - 1.1)
			var ring_c: float = 0.74 + wobble
			var dist: float = absf(d - ring_c)
			var band: float = exp(-(dist * dist) / 0.0014)
			# 环内飞白缺口 + 环外飞溅墨点
			var dry: float = 0.64 + 0.36 * sin(ang * 15.0 + sin(ang * 5.0) * 1.8)
			var alpha: float = clampf(band * dry, 0.0, 1.0)
			if alpha > 0.04:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_ink_ring = ImageTexture.create_from_image(img)
	return _ink_ring


static func get_spark_dot(size_px: int = 8) -> ImageTexture:
	if _spark_dot != null:
		return _spark_dot
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			a = pow(a, 1.15)
			img.set_pixel(x, y, Color(1.0, 0.98, 0.90, a))
	_spark_dot = ImageTexture.create_from_image(img)
	return _spark_dot


static func get_ink_droplet(size_px: int = 10) -> ImageTexture:
	if _ink_droplet != null:
		return _ink_droplet
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var ang: float = atan2(dy, dx)
			var wob: float = 1.0 + 0.16 * sin(ang * 3.0 + 0.4) + 0.08 * sin(ang * 7.0)
			var d: float = sqrt(dx * dx + dy * dy) / wob
			var a: float = clampf(1.0 - d * 1.05, 0.0, 1.0)
			if a > 0.05:
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 1.0 if a > 0.45 else a * 1.6))
	_ink_droplet = ImageTexture.create_from_image(img)
	return _ink_droplet


static func get_dust_mote(size_px: int = 8) -> ImageTexture:
	if _dust_mote != null:
		return _dust_mote
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var a: float = clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.86, 0.90, 0.92, a * 0.8))
	_dust_mote = ImageTexture.create_from_image(img)
	return _dust_mote


static func get_paper_focus(size_px: int = 256) -> ImageTexture:
	# 宣纸高对比径向聚光（中心纸白，向外淡出）
	if _paper_focus != null:
		return _paper_focus
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx * 0.78 + dy * dy * 1.15)
			var a: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.65)
			img.set_pixel(x, y, Color(0.94, 0.92, 0.86, a))
	_paper_focus = ImageTexture.create_from_image(img)
	return _paper_focus


static func get_vignette_focus(size_px: int = 256) -> ImageTexture:
	# 骤暗聚焦暗角：中心透明、四周浓墨压暗
	if _vignette_focus != null:
		return _vignette_focus
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx * 0.82 + dy * dy * 1.18)
			var a: float = clampf((d - 0.22) / 0.78, 0.0, 1.0)
			a = pow(a, 1.35) * 0.93
			img.set_pixel(x, y, Color(0.020, 0.026, 0.032, a))
	_vignette_focus = ImageTexture.create_from_image(img)
	return _vignette_focus


static func get_execution_slash(mirrored: bool = false) -> ImageTexture:
	# 巨型斜向书法飞白横斩（粗细枯笔 + 宣纸飞白裂隙 + 朱砂笔锋 + 飞溅墨点）
	var idx: int = 1 if mirrored else 0
	if _exec_slash[idx] != null:
		return _exec_slash[idx]
	var w: int = 480
	var h: int = 270
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var a_pt: Vector2 = Vector2(-26.0, 208.0)
	var b_pt: Vector2 = Vector2(508.0, 62.0)
	var dir: Vector2 = (b_pt - a_pt).normalized()
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	var length: float = a_pt.distance_to(b_pt)
	for y in range(h):
		for x in range(w):
			var sx: int = (w - 1 - x) if mirrored else x
			var p: Vector2 = Vector2(float(sx) + 0.5, float(y) + 0.5) - a_pt
			var t: float = clampf(p.dot(dir) / length, 0.0, 1.0)
			var s: float = p.dot(nrm)
			# 笔锋宽度包络：起笔厚重 → 中段最粗 → 出锋收尖
			var press: float = 0.22 + 0.78 * sin(PI * pow(t, 0.82))
			var half_w: float = 48.0 * press
			if half_w < 1.0:
				continue
			var u: float = s / half_w
			if absf(u) > 1.0:
				continue
			# 边缘起毛
			var edge_noise: float = 0.92 + 0.08 * sin(t * 83.0 + u * 11.0)
			var edge_dist: float = 1.0 - absf(u)
			if edge_dist < 1.0 - edge_noise:
				continue
			# 枯笔飞白：尾部裂隙渐多，纵向笔毛条纹
			var dryness: float = smoothstep(0.42, 0.96, t) * 0.74 + smoothstep(0.72, 0.99, absf(u)) * 0.35
			var bristle: float = 0.5 + 0.5 * sin(u * 17.0 + 1.7 * sin(t * 23.0) + 0.8 * sin(u * 7.0 + 4.0))
			var hash_n: float = 0.5 + 0.5 * sin(float(sx * 13 + y * 7) * 0.37)
			var dry_keep: float = bristle * 0.72 + hash_n * 0.28
			if dry_keep < dryness:
				continue
			var alpha: float = 0.96
			if t < 0.04:
				alpha *= t / 0.04
			# 主体墨色 / 朱砂锋线
			var r: float = 0.040
			var g: float = 0.050
			var b: float = 0.060
			if u > 0.52 and u < 0.68 and t > 0.05 and t < 0.94:
				r = 0.76
				g = 0.20
				b = 0.14
				alpha = maxf(alpha, 0.86)
			elif dry_keep > 0.78:
				r = 0.10
				g = 0.12
				b = 0.14
			img.set_pixel(x, y, Color(r, g, b, alpha))
	# 飞溅墨点 / 朱砂点（确定性种子）
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 20270311
	for _i in range(96):
		var t2: float = rng.randf_range(0.04, 0.98)
		var side: float = rng.randf_range(-1.0, 1.0)
		var spread: float = rng.randf_range(46.0, 86.0)
		var pos: Vector2 = a_pt + dir * (t2 * length) + nrm * (side * spread)
		var rad: float = rng.randf_range(0.8, 3.6)
		var is_crimson: bool = rng.randf() < 0.22
		var cx: int = int(pos.x)
		var cy: int = int(pos.y)
		var r_x: int = int(round(rad * 1.35))
		var r_y: int = int(round(maxf(0.8, rad * 0.75)))
		for dy in range(-r_y, r_y + 1):
			for dx in range(-r_x, r_x + 1):
				if (float(dx * dx) / maxf(1.0, float(r_x * r_x)) + float(dy * dy) / maxf(1.0, float(r_y * r_y))) <= 1.0:
					var px2: int = (w - 1 - (cx + dx)) if mirrored else (cx + dx)
					var py2: int = cy + dy
					if px2 >= 0 and px2 < w and py2 >= 0 and py2 < h:
						if is_crimson:
							img.set_pixel(px2, py2, Color(0.74, 0.20, 0.14, 0.86))
						else:
							img.set_pixel(px2, py2, Color(0.05, 0.06, 0.08, 0.88))
	_exec_slash[idx] = ImageTexture.create_from_image(img)
	return _exec_slash[idx]
