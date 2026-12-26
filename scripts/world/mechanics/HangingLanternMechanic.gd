extends RoomMechanicBase
class_name HangingLanternMechanic
## 《墨劫》T-040 阶段 2 环境机关：可斩落悬墨灯笼（纯 JSON 驱动，零房间 ID 硬编码）。
## - 使用 2K 切片 prop_hanging_lantern.png（scale=0.375, TEXTURE_FILTER_NEAREST）与暖光呼吸灯影；
## - 玩家跳斩或远程暗器斩断灯绳后灯笼自由坠落，触敌或触地炸开墨火：
##   对范围内敌人造成真实扣血 + 高额削韧 + 强制硬直；绝不伤害玩家；进房/坐火自动重置。

signal lantern_severed(mechanic_id: String)
signal lantern_detonated(mechanic_id: String, hit_enemy_count: int)

const TEX_LANTERN: String = "res://assets/sprites/props/mechanics/prop_hanging_lantern.png"
## T-043：2× 机关贴图统一 scale=0.5 → 逻辑屏幕占位/碰撞范围与 1× 完全一致
const PIXEL_SCALE: float = 0.5
const GRAVITY: float = 720.0

enum LanternState { HANGING, FALLING, EXPLODED }

class LanternHitArea:
	extends Area2D
	var owner_lantern: HangingLanternMechanic = null

	func hit_by_player(hit_dir: int = 1, _is_heavy: bool = false) -> bool:
		if owner_lantern != null and is_instance_valid(owner_lantern):
			return owner_lantern.sever(hit_dir)
		return false


var state: LanternState = LanternState.HANGING
var drop_ground_y: float = 230.0
var blast_radius: float = 72.0
var damage: int = 175
var poise_damage: float = 105.0
var stagger_duration: float = 1.35
var last_hit_enemies: Array[String] = []
var hit_enemy_count: int = 0
var player_hurt_by_blast: bool = false

var _anchor_pos: Vector2 = Vector2.ZERO
var _fall_vy: float = 0.0
var _fall_vx: float = 0.0
var _sway_time: float = 0.0
var _body_node: Node2D = null
var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _light: WarmPointLight = null
var _hit_area: LanternHitArea = null
var _blast_alpha: float = 0.0
var _blast_radius_vis: float = 0.0
var _blast_pos_local: Vector2 = Vector2.ZERO


func configure(cfg: Dictionary, p_room_id: String) -> void:
	super.configure(cfg, p_room_id)
	_anchor_pos = position
	drop_ground_y = float(cfg.get("drop_ground_y", 230.0))
	blast_radius = float(cfg.get("blast_radius", 72.0))
	damage = int(cfg.get("damage", 175))
	poise_damage = float(cfg.get("poise_damage", 105.0))
	stagger_duration = float(cfg.get("stagger_duration", 1.35))


func _ready() -> void:
	add_to_group("room_mechanics")
	add_to_group("hanging_lanterns")
	z_index = 7
	_build_visuals()


func _build_visuals() -> void:
	_body_node = Node2D.new()
	_body_node.name = "LanternBody"
	add_child(_body_node)

	_glow = SoftGlowFlicker.new()
	_glow.name = "LanternGlow"
	_glow.position = Vector2(0.0, 14.0)
	_glow.configure_glow(0.42, VfxTextures.get_radial_glow(), Vector2(0.95, 1.05), Color(1.0, 0.78, 0.40, 1.0), 2.3, 0.16)
	_body_node.add_child(_glow)

	_light = WarmPointLight.new()
	_light.name = "LanternLight"
	_light.position = Vector2(0.0, 14.0)
	_light.configure_light(0.60, VfxTextures.get_radial_glow(), 1.28, Color(1.0, 0.78, 0.40, 1.0), 2.2, 0.14)
	_body_node.add_child(_light)

	_sprite = Sprite2D.new()
	_sprite.name = "LanternSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	if ResourceLoader.exists(TEX_LANTERN):
		var tex: Texture2D = load(TEX_LANTERN) as Texture2D
		_sprite.texture = tex
		if tex != null:
			_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.46)
	_body_node.add_child(_sprite)

	_hit_area = LanternHitArea.new()
	_hit_area.name = "LanternHitArea"
	_hit_area.owner_lantern = self
	_hit_area.add_to_group("destructibles")
	_hit_area.collision_layer = 4 | 8
	_hit_area.collision_mask = 0
	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(44.0, 56.0)
	col.shape = rect
	col.position = Vector2(0.0, 22.0)
	_hit_area.add_child(col)
	_body_node.add_child(_hit_area)


func sever(hit_dir: int = 1) -> bool:
	if state != LanternState.HANGING:
		return false
	state = LanternState.FALLING
	_fall_vy = 28.0
	_fall_vx = float(1 if hit_dir >= 0 else -1) * 18.0
	if _hit_area != null:
		_hit_area.set_deferred("monitoring", false)
		_hit_area.set_deferred("monitorable", false)
	AudioManager.play_sfx("dash_whoosh", 0.05, 0.0, 1.32)
	lantern_severed.emit(mechanic_id)
	return true


func _physics_process(delta: float) -> void:
	if state == LanternState.HANGING:
		_sway_time += delta
		if _body_node != null:
			_body_node.rotation = sin(_sway_time * 1.9) * 0.045
		return
	if state == LanternState.FALLING and _body_node != null:
		_fall_vy += GRAVITY * delta
		_body_node.position.x += _fall_vx * delta
		_body_node.position.y += _fall_vy * delta
		_body_node.rotation += delta * 2.8 * (1.0 if _fall_vx >= 0.0 else -1.0)
		var world_cur: Vector2 = global_position + _body_node.position + Vector2(0.0, 32.0)
		# 触敌直接引爆
		for e_node in get_tree().get_nodes_in_group("enemies"):
			if not (e_node is Node2D) or not is_instance_valid(e_node):
				continue
			if e_node.has_method("is_dead_state") and bool(e_node.call("is_dead_state")):
				continue
			var ep: Vector2 = (e_node as Node2D).global_position + Vector2(0.0, -24.0)
			if world_cur.distance_to(ep) <= 34.0:
				detonate_at(world_cur)
				return
		# 触地引爆
		if world_cur.y >= drop_ground_y:
			detonate_at(Vector2(world_cur.x, drop_ground_y))


func detonate_at(impact_world_pos: Vector2) -> int:
	if state == LanternState.EXPLODED:
		return hit_enemy_count
	state = LanternState.EXPLODED
	last_hit_enemies.clear()
	hit_enemy_count = 0
	player_hurt_by_blast = false
	_blast_pos_local = impact_world_pos - global_position
	_blast_alpha = 1.0
	_blast_radius_vis = 14.0

	if _body_node != null:
		_body_node.visible = false

	# 对爆炸半径内全部敌人造成伤害 + 破韧 + 强制硬直（绝不伤害玩家！）
	for e_node in get_tree().get_nodes_in_group("enemies"):
		if not (e_node is Node2D) or not is_instance_valid(e_node):
			continue
		if e_node.is_in_group("player"):
			continue
		if e_node.has_method("is_dead_state") and bool(e_node.call("is_dead_state")):
			continue
		var en: Node2D = e_node as Node2D
		var dist: float = en.global_position.distance_to(impact_world_pos)
		if dist > blast_radius:
			continue
		var dir: int = 1 if en.global_position.x >= impact_world_pos.x else -1
		if en.has_method("take_hit"):
			en.call("take_hit", damage, Vector2(float(dir) * 95.0, -70.0), true, dir)
		if en.has_method("take_poise_damage"):
			en.call("take_poise_damage", poise_damage)
		if en.has_method("apply_short_stagger"):
			en.call("apply_short_stagger", stagger_duration)
		hit_enemy_count += 1
		last_hit_enemies.append(str(en.get("enemy_id") if en.get("enemy_id") != null else en.name))

	AudioManager.play_sfx("hit_poise_break", 0.05, 1.5, 0.92)
	GameState.trigger_hitstop(45)
	GameState.trigger_screen_shake(5.6, Vector2(0.0, 1.0))
	_spawn_explosion_particles(_blast_pos_local)
	if hit_enemy_count > 0:
		StoryToast.show_notice("悬墨灯笼坠落爆燃！重创 %d 名敌寇" % hit_enemy_count, Color(1.0, 0.80, 0.44, 1.0))
	lantern_detonated.emit(mechanic_id, hit_enemy_count)
	mechanic_triggered.emit(mechanic_id, mechanic_type)
	return hit_enemy_count


func _spawn_explosion_particles(local_pos: Vector2) -> void:
	# 柔和径向墨火闪光（Additive + LINEAR，彻底替代硬边实心圆）
	var flash: Sprite2D = Sprite2D.new()
	flash.name = "LanternExplosionFlash"
	flash.texture = VfxTextures.get_radial_glow()
	flash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	flash.position = local_pos + Vector2(0.0, -14.0)
	var fmat: CanvasItemMaterial = CanvasItemMaterial.new()
	fmat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	flash.material = fmat
	flash.modulate = Color(1.0, 0.72, 0.28, 0.85)
	flash.scale = Vector2(1.6, 1.4)
	add_child(flash)
	var ftw: Tween = flash.create_tween()
	ftw.set_parallel(true)
	ftw.tween_property(flash, "scale", Vector2(2.6, 2.2), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	ftw.tween_property(flash, "modulate:a", 0.0, 0.42)
	ftw.chain().tween_callback(flash.queue_free)

	var burst: CPUParticles2D = CPUParticles2D.new()
	burst.name = "LanternExplosionVfx"
	burst.position = local_pos + Vector2(0.0, -10.0)
	burst.texture = VfxTextures.get_spark_dot()
	burst.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	burst.one_shot = true
	burst.explosiveness = 0.94
	burst.amount = 34
	burst.lifetime = 0.62
	burst.direction = Vector2(0.0, -1.0)
	burst.spread = 86.0
	burst.gravity = Vector2(0.0, 320.0)
	burst.initial_velocity_min = 60.0
	burst.initial_velocity_max = 185.0
	burst.scale_amount_min = 0.55
	burst.scale_amount_max = 1.35
	burst.color = Color(1.0, 0.76, 0.34, 0.96)
	add_child(burst)
	burst.emitting = true


func _process(delta: float) -> void:
	if _blast_alpha > 0.0:
		_blast_alpha = maxf(0.0, _blast_alpha - delta * 2.6)
		_blast_radius_vis = minf(blast_radius, _blast_radius_vis + delta * 220.0)
		queue_redraw()


func _draw() -> void:
	if _blast_alpha > 0.01:
		var cpos: Vector2 = _blast_pos_local + Vector2(0.0, -14.0)
		var rim_outer: Color = Color(1.0, 0.80, 0.42, 0.74 * _blast_alpha)
		var rim_inner: Color = Color(0.14, 0.18, 0.22, 0.52 * _blast_alpha)
		draw_arc(cpos, _blast_radius_vis, 0.0, TAU, 36, rim_outer, 2.0)
		draw_arc(cpos, _blast_radius_vis * 0.68, 0.0, TAU, 28, rim_inner, 1.5)


func get_mechanic_state() -> Dictionary:
	var st: Dictionary = super.get_mechanic_state()
	st["state"] = int(state)
	st["exploded"] = (state == LanternState.EXPLODED)
	st["hit_enemy_count"] = hit_enemy_count
	st["last_hit_enemies"] = last_hit_enemies.duplicate()
	st["player_hurt_by_blast"] = player_hurt_by_blast
	return st
