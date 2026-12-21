extends Node2D
class_name ParryDeflectVfx
## 完美弹反/完美闪避爆发特效（全纹理 Sprite + 粒子，无几何占位线）：
## - 刀刃交击十字金属火花（程序纹理十字星芒 Sprite + 金属火星粒子喷射）；
## - 墨色冲击波环（程序纹理枯笔墨环 Sprite 扩散）；
## - 墨滴飞溅粒子 + 0.15s 慢动作由 GameState 触发，本节点仅负责视觉表现。

var _kind: String = "parry"
var _facing: int = 1
var _elapsed: float = 0.0
var _duration: float = 0.46
var _cross: Sprite2D = null
var _ring: Sprite2D = null
var _ring2: Sprite2D = null
var spark_particles: CPUParticles2D = null
var ink_particles: CPUParticles2D = null


func setup(kind: String, facing: int) -> void:
	_kind = kind
	_facing = 1 if facing >= 0 else -1
	z_index = 20
	add_to_group("parry_vfx")
	var is_parry: bool = (_kind == "parry")

	# 1. 墨色冲击波环（双层枯笔墨环 Sprite）
	_ring = Sprite2D.new()
	_ring.name = "InkShockRing"
	_ring.texture = VfxTextures.get_ink_ring()
	_ring.modulate = Color(0.055, 0.075, 0.095, 0.94) if is_parry else Color(0.32, 0.50, 0.54, 0.88)
	_ring.scale = Vector2(0.40, 0.40)
	_ring.z_index = 18
	add_child(_ring)

	_ring2 = Sprite2D.new()
	_ring2.name = "InkShockRingEcho"
	_ring2.texture = VfxTextures.get_ink_ring()
	_ring2.modulate = Color(0.84, 0.76, 0.58, 0.50) if is_parry else Color(0.70, 0.86, 0.88, 0.45)
	_ring2.scale = Vector2(0.24, 0.24)
	_ring2.rotation = 0.5
	_ring2.z_index = 17
	add_child(_ring2)

	# 2. 刀刃交击十字金属火花（程序纹理星芒，非几何线）
	_cross = Sprite2D.new()
	_cross.name = "MetalSparkCross"
	_cross.texture = VfxTextures.get_spark_cross()
	var add_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_cross.material = add_mat
	_cross.modulate = Color(1.0, 0.90, 0.62, 0.98) if is_parry else Color(0.76, 0.94, 0.96, 0.94)
	_cross.scale = Vector2(0.85, 0.85)
	_cross.rotation = deg_to_rad(8.0 * float(_facing))
	_cross.z_index = 22
	add_child(_cross)

	# 3. 金属火星粒子（细碎暖白/琥珀喷射）
	spark_particles = CPUParticles2D.new()
	spark_particles.name = "SparkParticles"
	spark_particles.position = Vector2(float(_facing) * 12.0, -24.0)
	spark_particles.z_index = 21
	spark_particles.texture = VfxTextures.get_spark_dot()
	spark_particles.amount = 28 if is_parry else 16
	spark_particles.lifetime = 0.36
	spark_particles.one_shot = true
	spark_particles.explosiveness = 0.96
	spark_particles.spread = 180.0
	spark_particles.direction = Vector2(float(_facing), -0.15)
	spark_particles.gravity = Vector2(0.0, 190.0)
	spark_particles.initial_velocity_min = 85.0
	spark_particles.initial_velocity_max = 235.0 if is_parry else 170.0
	spark_particles.scale_amount_min = 1.2
	spark_particles.scale_amount_max = 3.0
	spark_particles.color = Color(1.0, 0.88, 0.58, 0.98) if is_parry else Color(0.76, 0.94, 0.96, 0.92)
	add_child(spark_particles)
	spark_particles.emitting = true
	spark_particles.add_to_group("parry_spark_particles")

	# 4. 墨滴/朱砂点飞溅粒子
	ink_particles = CPUParticles2D.new()
	ink_particles.name = "InkDropletParticles"
	ink_particles.position = Vector2(float(_facing) * 10.0, -22.0)
	ink_particles.z_index = 19
	ink_particles.texture = VfxTextures.get_ink_droplet()
	ink_particles.amount = 18 if is_parry else 12
	ink_particles.lifetime = 0.44
	ink_particles.one_shot = true
	ink_particles.explosiveness = 0.92
	ink_particles.spread = 180.0
	ink_particles.direction = Vector2(float(_facing), -0.35)
	ink_particles.gravity = Vector2(0.0, 230.0)
	ink_particles.initial_velocity_min = 48.0
	ink_particles.initial_velocity_max = 165.0
	ink_particles.scale_amount_min = 1.0
	ink_particles.scale_amount_max = 2.8
	ink_particles.color = Color(0.055, 0.072, 0.090, 0.94) if is_parry else Color(0.30, 0.48, 0.52, 0.86)
	add_child(ink_particles)
	ink_particles.emitting = true
	ink_particles.add_to_group("parry_ink_particles")

	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _duration:
		queue_free()
		return
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var fade: float = 1.0 - pow(t, 1.25)
	var ease_out: float = 1.0 - pow(1.0 - t, 2.4)

	if _ring != null:
		var rs: float = lerpf(0.40, 1.24, ease_out)
		_ring.scale = Vector2(rs, rs)
		_ring.rotation += delta * (0.9 if _kind == "parry" else 1.6)
		_ring.modulate.a = fade * 0.94
	if _ring2 != null:
		var rs2: float = lerpf(0.24, 0.92, ease_out)
		_ring2.scale = Vector2(rs2, rs2)
		_ring2.rotation -= delta * 1.1
		_ring2.modulate.a = fade * 0.48
	if _cross != null:
		# 火花星芒先炸开再收束
		var pop: float = clampf(_elapsed / 0.055, 0.0, 1.0)
		var cs: float = lerpf(0.75, 1.35 if _kind == "parry" else 1.0, pop) * (1.0 - t * 0.35)
		_cross.scale = Vector2(cs, cs)
		_cross.rotation = deg_to_rad(8.0 * float(_facing)) + sin(_elapsed * 40.0) * 0.04 * fade
		_cross.modulate.a = fade


func _draw() -> void:
	# 纯纹理/粒子演出：不绘制任何占位几何线
	pass
