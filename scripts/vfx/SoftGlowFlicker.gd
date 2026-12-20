extends Sprite2D
class_name SoftGlowFlicker
## 柔和径向辉光贴图呼吸（与 WarmPointLight 配套，避免任何直边光锥）。

var base_alpha: float = 0.36
var flicker_speed: float = 2.1
var flicker_amount: float = 0.14
var _t: float = 0.0


func configure_glow(p_alpha: float, p_texture: Texture2D, p_scale: Vector2, p_color: Color, p_speed: float = 2.1, p_flicker: float = 0.14) -> void:
	base_alpha = p_alpha
	flicker_speed = p_speed
	flicker_amount = p_flicker
	texture = p_texture
	scale = p_scale
	modulate = Color(p_color.r, p_color.g, p_color.b, p_alpha)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = mat


func _process(delta: float) -> void:
	_t += delta
	var pulse: float = 1.0 + sin(_t * flicker_speed) * flicker_amount
	modulate.a = clampf(base_alpha * pulse, 0.0, 1.0)
