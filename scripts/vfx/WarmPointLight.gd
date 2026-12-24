extends PointLight2D
class_name WarmPointLight
## 柔和径向暖琥珀 PointLight2D（程序生成径向渐变纹理，绝非硬边几何光锥）：
## 带轻微呼吸闪烁，用于序章提灯、火盆与引魂灯。

var base_energy: float = 0.72
var flicker_speed: float = 2.1
var flicker_amount: float = 0.14
var phase_offset: float = 0.0

var _t: float = 0.0
var _pool: Sprite2D

func add_floor_reflection(width: float) -> void:
	_pool = Sprite2D.new()
	_pool.name = "AmberReflection"
	_pool.texture = VfxTextures.get_radial_glow()
	_pool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_pool.position = Vector2(0.0, -position.y + 1.0)
	_pool.scale = Vector2(width, 13.0) / _pool.texture.get_size()
	_pool.modulate = Color(1.0,0.55,0.19,0.46)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_pool.material = additive
	add_child(_pool)



func configure_light(p_energy: float, p_texture: Texture2D, p_scale: float, p_color: Color = Color(1.0, 0.78, 0.44, 1.0), p_speed: float = 2.1, p_flicker: float = 0.14) -> void:
	base_energy = p_energy
	flicker_speed = p_speed
	flicker_amount = p_flicker
	texture = p_texture
	texture_scale = p_scale
	color = p_color
	energy = p_energy
	phase_offset = fmod(float(get_instance_id() % 1000) * 0.0137, TAU)


func _process(delta: float) -> void:
	_t += delta
	var breathe: float = 1.0 + sin(_t * flicker_speed + phase_offset) * flicker_amount
	var tremor: float = 1.0 + sin(_t * flicker_speed * 2.7 + phase_offset * 1.7) * (flicker_amount * 0.35)
	energy = maxf(0.0, base_energy * breathe * tremor)
	if _pool != null:
		_pool.modulate.a = clampf(energy * 0.75, 0.22, 0.78)
