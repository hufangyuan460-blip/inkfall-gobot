extends Node2D
class_name ExecutionBurstVfx
## 「一笔绝墨」延迟 0.2s 血墨炸裂：黑墨 + 朱砂 + 暗红墨雾 + 墨环冲击（全粒子/纹理，无几何线）。

var _elapsed: float = 0.0
var _duration: float = 0.62
var _ring: Sprite2D = null
var _ring2: Sprite2D = null
var blood_particles: CPUParticles2D = null
var crimson_particles: CPUParticles2D = null
var mist_particles: CPUParticles2D = null


func _ready() -> void:
	z_index = 19
	add_to_group("execution_burst_vfx")

	# 1. 墨色冲击环
	_ring = Sprite2D.new()
	_ring.name = "BurstInkRing"
	_ring.texture = VfxTextures.get_ink_ring()
	_ring.modulate = Color(0.05, 0.065, 0.08, 0.90)
	_ring.scale = Vector2(0.18, 0.18)
	_ring.z_index = 17
	add_child(_ring)

	_ring2 = Sprite2D.new()
	_ring2.name = "BurstCrimsonRing"
	_ring2.texture = VfxTextures.get_ink_ring()
	_ring2.modulate = Color(0.78, 0.20, 0.14, 0.72)
	_ring2.rotation = 0.8
	_ring2.scale = Vector2(0.12, 0.12)
	_ring2.z_index = 18
	add_child(_ring2)

	# 2. 黑墨血雨喷发
	blood_particles = CPUParticles2D.new()
	blood_particles.name = "BloodInkBurst"
	blood_particles.position = Vector2(0.0, -26.0)
	blood_particles.z_index = 20
	blood_particles.texture = VfxTextures.get_ink_droplet()
	blood_particles.amount = 48
	blood_particles.lifetime = 0.62
	blood_particles.one_shot = true
	blood_particles.explosiveness = 0.96
	blood_particles.spread = 180.0
	blood_particles.direction = Vector2(0.0, -1.0)
	blood_particles.gravity = Vector2(0.0, 460.0)
	blood_particles.initial_velocity_min = 105.0
	blood_particles.initial_velocity_max = 315.0
	blood_particles.scale_amount_min = 1.4
	blood_particles.scale_amount_max = 4.6
	blood_particles.angular_velocity_min = -160.0
	blood_particles.angular_velocity_max = 160.0
	blood_particles.color = Color(0.055, 0.066, 0.078, 0.96)
	add_child(blood_particles)
	blood_particles.emitting = true

	# 3. 朱砂血墨喷发
	crimson_particles = CPUParticles2D.new()
	crimson_particles.name = "CrimsonInkBurst"
	crimson_particles.position = Vector2(0.0, -27.0)
	crimson_particles.z_index = 21
	crimson_particles.texture = VfxTextures.get_ink_droplet()
	crimson_particles.amount = 30
	crimson_particles.lifetime = 0.56
	crimson_particles.one_shot = true
	crimson_particles.explosiveness = 0.95
	crimson_particles.spread = 180.0
	crimson_particles.direction = Vector2(0.0, -1.0)
	crimson_particles.gravity = Vector2(0.0, 380.0)
	crimson_particles.initial_velocity_min = 80.0
	crimson_particles.initial_velocity_max = 255.0
	crimson_particles.scale_amount_min = 1.2
	crimson_particles.scale_amount_max = 3.8
	crimson_particles.color = Color(0.74, 0.18, 0.12, 0.94)
	add_child(crimson_particles)
	crimson_particles.emitting = true

	# 4. 暗红墨雾
	mist_particles = CPUParticles2D.new()
	mist_particles.name = "InkMistWisps"
	mist_particles.position = Vector2(0.0, -30.0)
	mist_particles.z_index = 16
	mist_particles.texture = VfxTextures.get_radial_glow()
	mist_particles.amount = 12
	mist_particles.lifetime = 0.72
	mist_particles.one_shot = true
	mist_particles.explosiveness = 0.85
	mist_particles.spread = 180.0
	mist_particles.direction = Vector2(0.0, -1.0)
	mist_particles.gravity = Vector2(0.0, -26.0)
	mist_particles.initial_velocity_min = 26.0
	mist_particles.initial_velocity_max = 84.0
	mist_particles.scale_amount_min = 1.6
	mist_particles.scale_amount_max = 4.0
	mist_particles.color = Color(0.28, 0.09, 0.09, 0.42)
	add_child(mist_particles)
	mist_particles.emitting = true


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 2.4)
	var fade: float = 1.0 - pow(t, 1.2)
	if _ring != null:
		var s: float = lerpf(0.18, 1.12, ease_out)
		_ring.scale = Vector2(s, s)
		_ring.rotation += delta * 1.2
		_ring.modulate.a = fade * 0.88
	if _ring2 != null:
		var s2: float = lerpf(0.12, 0.82, ease_out)
		_ring2.scale = Vector2(s2, s2)
		_ring2.rotation -= delta * 1.8
		_ring2.modulate.a = fade * 0.72
	if _elapsed >= _duration:
		queue_free()
