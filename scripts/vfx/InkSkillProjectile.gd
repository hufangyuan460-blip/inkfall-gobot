extends Area2D
class_name InkSkillProjectile
## 《墨劫》穿透型水墨剑气弹道（驱动苍青·青岚剑气及后续章节全部 projectile_wave 技能）。

var _dir: int = 1
var _speed: float = 285.0
var _vel: Vector2 = Vector2(285.0, 0.0)
var _visual_style: String = "wave"
var _lifetime: float = 0.92
var _elapsed: float = 0.0
var _damage: int = 44
var _poise_damage: float = 28.0
var _crit_chance: float = 0.45
var _crit_mult: float = 1.75
var _knockback: Vector2 = Vector2(145.0, -42.0)
var _hitstop_ms: int = 50
var _shake_px: float = 3.6
var _color_outer: Color = Color(0.36, 0.66, 0.63, 0.95)
var _color_core: Color = Color(0.62, 0.94, 0.90, 1.0)
var _hit_targets: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(skill_def: Dictionary, facing: int, origin: Vector2, damage: int, crit_chance: float, crit_mult: float) -> void:
	_rng.randomize()
	_dir = 1 if facing >= 0 else -1
	_speed = float(skill_def.get("projectile_speed", 285.0))
	_vel = Vector2(float(_dir) * _speed, 0.0)
	_visual_style = "wave"
	_lifetime = float(skill_def.get("projectile_lifetime", 0.92))
	_damage = maxi(1, damage)
	_poise_damage = float(skill_def.get("poise_damage", 28.0))
	_crit_chance = clampf(crit_chance, 0.0, 0.95)
	_crit_mult = maxf(1.2, crit_mult)
	_knockback = Vector2(float(skill_def.get("knockback_x", 145.0)) * _dir, float(skill_def.get("knockback_y", -42.0)))
	_hitstop_ms = int(skill_def.get("hitstop_ms", 50))
	_shake_px = float(skill_def.get("shake_px", 3.6))
	_color_outer = Color.from_string(str(skill_def.get("color_hex", "#5ba8a0")), Color(0.36, 0.66, 0.63))
	_color_core = Color.from_string(str(skill_def.get("accent_hex", "#9ef0e6")), Color(0.62, 0.94, 0.90))

	global_position = origin
	z_index = 16
	collision_layer = 8
	collision_mask = 4
	monitoring = true
	monitorable = false

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(26.0, 44.0)
	col.shape = rect
	add_child(col)
	queue_redraw()


func setup_angled(skill_def: Dictionary, facing: int, origin: Vector2, angle_deg: float, speed_override: float, damage: int, crit_chance: float, crit_mult: float, visual_style: String = "needle") -> void:
	setup(skill_def, facing, origin, damage, crit_chance, crit_mult)
	_visual_style = visual_style
	if speed_override > 0.0:
		_speed = speed_override
	var rad: float = deg_to_rad(angle_deg)
	_vel = Vector2(cos(rad) * float(_dir), sin(rad)) * _speed
	rotation = _vel.angle() if _dir > 0 else (_vel.angle() - PI)
	if _visual_style == "needle":
		_lifetime = 0.68
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	global_position += _vel * delta
	_check_hits()
	queue_redraw()
	if _elapsed >= _lifetime:
		queue_free()


func _check_hits() -> void:
	for body in get_overlapping_bodies():
		if not body.is_in_group("enemies"):
			continue
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		_hit_targets[bid] = true
		if not body.has_method("take_hit"):
			continue
		var is_crit: bool = _rng.randf() < _crit_chance
		var dmg: int = int(round(float(_damage) * _crit_mult)) if is_crit else _damage
		var exec_thresh: float = float(GameState.computed_stats.get("execute_threshold", 0.0))
		var triggered_exec: bool = false
		if OS.is_debug_build() and GameState.debug_one_hit_kill:
			dmg = maxi(dmg, int(body.get("current_hp")) + 999)
			triggered_exec = true
		elif exec_thresh > 0.0 and is_crit and body.has_method("get_hp_ratio"):
			var ratio: float = float(body.call("get_hp_ratio"))
			if ratio > 0.0 and ratio <= exec_thresh:
				dmg = maxi(dmg, int(body.get("current_hp")) + 99)
				triggered_exec = true
		var accepted: bool = bool(body.call("take_hit", dmg, _knockback, is_crit or triggered_exec, _dir))
		if not accepted:
			continue
		if body.has_method("take_poise_damage"):
			body.call("take_poise_damage", _poise_damage)
		GameState.add_ink_intent(5.0)
		MasterySystem.add_mastery_to_equipped(1)
		AudioManager.play_sfx("execute_ink" if triggered_exec else ("hit_crit_metal" if is_crit else "hit_flesh"), 0.06)
		GameState.trigger_hitstop(_hitstop_ms)
		GameState.trigger_screen_shake(_shake_px, Vector2(_dir, -0.15))
		var parent_node: Node = get_parent()
		if parent_node != null:
			var burst: InkSplatterBurst = InkSplatterBurst.new()
			burst.global_position = body.global_position + Vector2(0.0, -24.0)
			burst.setup(dmg, is_crit or triggered_exec, _dir)
			parent_node.add_child(burst)


func _draw() -> void:
	var fade: float = clampf(1.0 - maxf(0.0, (_elapsed - _lifetime * 0.7) / (_lifetime * 0.3)), 0.0, 1.0)
	var d: float = float(_dir)
	if _visual_style == "needle":
		draw_line(Vector2(-14.0 * d, 0.0), Vector2(10.0 * d, 0.0), Color(0.08, 0.12, 0.14, 0.90 * fade), 3.2)
		draw_line(Vector2(-10.0 * d, 0.0), Vector2(12.0 * d, 0.0), Color(_color_core.r, _color_core.g, _color_core.b, 0.96 * fade), 1.8)
		draw_circle(Vector2(12.0 * d, 0.0), 2.2, Color(0.96, 0.36, 0.26, 0.95 * fade))
		return
	# 外层深墨剑气月弧
	var outer_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0 * d, -22.0),
		Vector2(5.0 * d, -14.0),
		Vector2(14.0 * d, 0.0),
		Vector2(5.0 * d, 14.0),
		Vector2(-12.0 * d, 22.0),
		Vector2(-2.0 * d, 9.0),
		Vector2(2.0 * d, 0.0),
		Vector2(-2.0 * d, -9.0),
	])
	draw_colored_polygon(outer_pts, Color(0.06, 0.12, 0.14, 0.72 * fade))

	# 中层苍青剑气光刃
	var mid_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-8.0 * d, -19.0),
		Vector2(6.0 * d, -11.0),
		Vector2(12.0 * d, 0.0),
		Vector2(6.0 * d, 11.0),
		Vector2(-8.0 * d, 19.0),
		Vector2(0.0 * d, 7.0),
		Vector2(4.0 * d, 0.0),
		Vector2(0.0 * d, -7.0),
	])
	draw_colored_polygon(mid_pts, Color(_color_outer.r, _color_outer.g, _color_outer.b, 0.92 * fade))

	# 内芯亮青白锋芒
	var core_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-2.0 * d, -13.0),
		Vector2(7.0 * d, -6.0),
		Vector2(10.0 * d, 0.0),
		Vector2(7.0 * d, 6.0),
		Vector2(-2.0 * d, 13.0),
		Vector2(4.0 * d, 0.0),
	])
	draw_colored_polygon(core_pts, Color(_color_core.r, _color_core.g, _color_core.b, 0.95 * fade))

	# 拖尾气浪细线
	draw_line(Vector2(-24.0 * d, -8.0), Vector2(-4.0 * d, -8.0), Color(_color_outer.r, _color_outer.g, _color_outer.b, 0.45 * fade), 1.5)
	draw_line(Vector2(-30.0 * d, 0.0), Vector2(-2.0 * d, 0.0), Color(_color_core.r, _color_core.g, _color_core.b, 0.55 * fade), 2.0)
	draw_line(Vector2(-22.0 * d, 8.0), Vector2(-4.0 * d, 8.0), Color(_color_outer.r, _color_outer.g, _color_outer.b, 0.45 * fade), 1.5)
