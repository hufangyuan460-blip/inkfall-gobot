extends RefCounted
class_name VfxTextures
## 程序生成柔和径向渐变等通用纹理（合法：光滑径向渐变，绝非硬边几何光锥）。

static var _radial: ImageTexture = null
static var _soft_shadow: ImageTexture = null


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
