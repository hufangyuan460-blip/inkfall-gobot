extends Area2D
class_name WeaponProjectile
## V9 数据驱动武器投射物（远程暗器）：从 weapon_templates.json 的 projectiles 表读取速度/寿命/尺寸/穿透/水墨配色/命中音效。
## 水墨暗器语言：冷灰寒铁镖身 + 飞白拖尾 + 墨气残影；撞墙/命中/过期回收，绝不使用廉价霓虹与合成音。

var projectile_id: String = ""
var hits_count: int = 0

var _dir: int = 1
var _speed: float = 430.0
var _lifetime: float = 0.62
var _elapsed: float = 0.0
var _gravity: float = 0.0
var _vy: float = 0.0
var _pierce: int = 0
var _max_hits: int = 1
var _damage: int = 8
var _poise_damage: float = 1.0
var _crit_chance: float = 0.2
var _crit_mult: float = 1.5
var _knockback: Vector2 = Vector2(30.0, -10.0)
var _hitstop_ms: int = 30
var _shake_px: float = 1.2
var _size: Vector2 = Vector2(12.0, 5.0)
var _color: Color = Color(0.79, 0.84, 0.86, 0.95)
var _accent: Color = Color(0.50, 0.56, 0.59, 0.92)
var _trail: Color = Color(0.17, 0.21, 0.22, 0.72)
var _hit_sfx_tag: String = "hit_flesh"
var _hit_sfx_slot: String = ""
var _hit_targets: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _expired: bool = false


func setup(def: Dictionary, step: Dictionary, facing: int, origin: Vector2, damage: int, crit_chance: float, crit_mult: float, p_id: String = "") -> void:
	_rng.randomize()
	projectile_id = p_id if not p_id.is_empty() else str(def.get("display_name", "ink_dart"))
	_dir = 1 if facing >= 0 else -1
	_speed = maxf(40.0, float(def.get("speed", 430.0)))
	_lifetime = maxf(0.08, float(def.get("lifetime", 0.62)))
	_gravity = float(def.get("gravity", 0.0))
	_pierce = maxi(0, int(def.get("pierce", 0)))
	_max_hits = 1 + _pierce
	_damage = maxi(1, damage)
	_poise_damage = float(step.get("poise_damage", 1.0))
	_crit_chance = clampf(crit_chance, 0.0, 0.95)
	_crit_mult = maxf(1.05, crit_mult)
	_knockback = Vector2(float(step.get("knockback_x", 30.0)) * _dir, float(step.get("knockback_y", -10.0)))
	_hitstop_ms = int(def.get("hitstop_ms", step.get("hitstop_ms", 30)))
	_shake_px = float(def.get("shake_px", step.get("shake_px", 1.2)))
	_size = Vector2(float(def.get("size", [12.0, 5.0])[0]), float(def.get("size", [12.0, 5.0])[1]))
	_color = Color.from_string(str(def.get("color_hex", "#c9d6dc")), Color(0.79, 0.84, 0.86, 0.95))
	_accent = Color.from_string(str(def.get("accent_hex", "#7f8f96")), Color(0.50, 0.56, 0.59, 0.92))
	_trail = Color.from_string(str(def.get("trail_hex", "#2b3539")), Color(0.17, 0.21, 0.22, 0.72))
	_hit_sfx_tag = str(def.get("hit_sfx_tag", "hit_flesh"))

	global_position = origin
	z_index = 16
	collision_layer = 8
	collision_mask = 5 # 1=world 撞墙回收 + 4=enemy 命中判定
	monitoring = true
	monitorable = false
	add_to_group("weapon_projectiles")
	set_meta("projectile_id", projectile_id)
	set_meta("speed", _speed)
	set_meta("lifetime", _lifetime)
	set_meta("size", _size)
	set_meta("pierce", _pierce)
	set_meta("damage", _damage)
	set_meta("color_hex", str(def.get("color_hex", "#c9d6dc")))
	set_meta("hit_sfx_tag", _hit_sfx_tag)
	set_meta("hit_sfx_slot", _hit_sfx_slot)
	set_meta("size_cfg", [float(def.get("size", [12.0, 5.0])[0]), float(def.get("size", [12.0, 5.0])[1])])

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(maxf(6.0, _size.x), maxf(4.0, _size.y))
	col.shape = rect
	add_child(col)
	queue_redraw()


func get_projectile_info() -> Dictionary:
	return {
		"projectile_id": projectile_id,
		"speed": _speed,
		"lifetime": _lifetime,
		"size": _size,
		"pierce": _pierce,
		"damage": _damage,
		"hits": hits_count,
		"elapsed": _elapsed,
		"expired": _expired,
		"color_hex": _color.to_html(false),
		"hit_sfx_tag": _hit_sfx_tag,
		"hit_sfx_slot": _hit_sfx_slot,
	}


func _physics_process(delta: float) -> void:
	if _expired:
		return
	_elapsed += delta
	global_position.x += float(_dir) * _speed * delta
	if not is_zero_approx(_gravity):
		_vy += _gravity * delta
		global_position.y += _vy * delta
	_check_hits()
	queue_redraw()
	if _expired:
		return
	if _elapsed >= _lifetime:
		_expire()
		return
	# 越界回收（防止穿出房间后残留）
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.get("room_width") != null:
		var room_w: float = float(parent_node.get("room_width"))
		if global_position.x < -48.0 or global_position.x > room_w + 48.0:
			_expire()


func _expire() -> void:
	if _expired:
		return
	_expired = true
	monitoring = false
	queue_free()


func _check_hits() -> void:
	if _expired:
		return
	for body in get_overlapping_bodies():
		if _expired:
			return
		if body == null or not is_instance_valid(body):
			continue
		var bid: int = body.get_instance_id()
		if _hit_targets.has(bid):
			continue
		if body.is_in_group("enemies"):
			_hit_targets[bid] = true
			_hit_enemy(body)
			continue
		if body.is_in_group("destructibles") and body.has_method("hit_by_player"):
			_hit_targets[bid] = true
			body.call("hit_by_player", _dir, false)
			_expire()
			return
		if body is StaticBody2D:
			_expire()
			return


func _hit_enemy(body: Node) -> void:
	if not body.has_method("take_hit"):
		return
	var is_crit: bool = _rng.randf() < _crit_chance
	var dmg: int = int(round(float(_damage) * _crit_mult)) if is_crit else _damage
	var triggered_exec: bool = false
	var exec_thresh: float = float(GameState.computed_stats.get("execute_threshold", 0.0))
	if OS.is_debug_build() and GameState.debug_one_hit_kill:
		dmg = maxi(dmg, int(body.get("current_hp")) + 999)
		triggered_exec = true
	elif exec_thresh > 0.0 and is_crit and body.has_method("get_hp_ratio"):
		var ratio: float = float(body.call("get_hp_ratio"))
		if ratio > 0.0 and ratio <= exec_thresh:
			dmg = maxi(dmg, int(body.get("current_hp")) + 99)
			triggered_exec = true
	var accepted: bool = bool(body.call("take_hit", dmg, _knockback, is_crit or triggered_exec, _dir))
	hits_count += 1
	if accepted:
		if _poise_damage > 0.0 and body.has_method("take_poise_damage"):
			body.call("take_poise_damage", _poise_damage * (1.35 if is_crit else 1.0))
		MasterySystem.add_mastery_to_equipped(1)
		# V9.2 优先按模板/custom 投射物配置槽播放命中音（独立 sfx_hit_tag）；缺失槽再回退旧真实池
		if not _hit_sfx_slot.is_empty() and not AudioManager.get_sfx_slot_def(_hit_sfx_slot).is_empty():
			AudioManager.play_sfx_slot(_hit_sfx_slot, {"pitch_mult": 1.0})
		elif AudioManager.SFX_POOLS.has(_hit_sfx_tag):
			AudioManager.play_sfx(_hit_sfx_tag, 0.07, 0.0, 1.18)
		else:
			AudioManager.play_sfx("hit_flesh", 0.07, 0.0, 1.18)
		GameState.trigger_hitstop(_hitstop_ms)
		GameState.trigger_screen_shake(_shake_px * (1.35 if is_crit else 1.0), Vector2(float(_dir), -0.15))
		var parent_node: Node = get_parent()
		if parent_node != null:
			var burst: InkSplatterBurst = InkSplatterBurst.new()
			burst.global_position = (body as Node2D).global_position + Vector2(0.0, -24.0) if body is Node2D else global_position
			burst.setup(dmg, is_crit or triggered_exec, _dir)
			parent_node.add_child(burst)
	if hits_count >= _max_hits:
		_expire()


func _draw() -> void:
	var fade: float = clampf(1.0 - maxf(0.0, (_elapsed - _lifetime * 0.72) / (_lifetime * 0.28)), 0.0, 1.0)
	var d: float = float(_dir)
	var half_l: float = maxf(5.0, _size.x * 0.5)
	var half_w: float = maxf(1.6, _size.y * 0.5)
	# 1. 墨气拖尾（渐淡笔触，非霓虹光）
	for i in range(4):
		var back: float = 8.0 + float(i) * 11.0
		var tw: float = maxf(1.0, half_w * (1.05 - 0.20 * float(i)))
		draw_line(Vector2(-d * (half_l + back * 0.25), -tw * 0.45), Vector2(-d * (half_l + back), -tw * 0.15), Color(_trail.r, _trail.g, _trail.b, (0.82 - 0.17 * float(i)) * fade), maxf(0.9, tw))
	draw_line(Vector2(-d * half_l, 0.0), Vector2(-d * (half_l + 26.0), 0.0), Color(_color.r, _color.g, _color.b, 0.55 * fade), 1.2)
	# 2. 寒铁镖身：窄叶弯刃（上下弧线收尖）
	var body_poly: PackedVector2Array = PackedVector2Array([
		Vector2(half_l * d, 0.0),
		Vector2(half_l * 0.15 * d, -half_w),
		Vector2(-half_l * 0.75 * d, -half_w * 0.55),
		Vector2(-half_l * d, 0.0),
		Vector2(-half_l * 0.75 * d, half_w * 0.55),
		Vector2(half_l * 0.15 * d, half_w),
	])
	draw_colored_polygon(body_poly, Color(0.055, 0.070, 0.082, 0.94 * fade))
	# 3. 冷灰钢锋内芯
	var core_poly: PackedVector2Array = PackedVector2Array([
		Vector2(half_l * 0.86 * d, 0.0),
		Vector2(half_l * 0.05 * d, -half_w * 0.52),
		Vector2(-half_l * 0.58 * d, 0.0),
		Vector2(half_l * 0.05 * d, half_w * 0.52),
	])
	draw_colored_polygon(core_poly, Color(_color.r, _color.g, _color.b, 0.95 * fade))
	# 4. 飞白寒光细线与尾羽
	draw_line(Vector2(half_l * 0.78 * d, 0.0), Vector2(-half_l * 0.62 * d, 0.0), Color(0.99, 0.99, 0.97, 0.92 * fade), 1.2)
	draw_line(Vector2(half_l * 0.9 * d, -half_w * 0.32), Vector2(-half_l * 0.5 * d, -half_w * 0.62), Color(_color.r, _color.g, _color.b, 0.85 * fade), 1.0)
	draw_line(Vector2(half_l * 0.9 * d, half_w * 0.32), Vector2(-half_l * 0.5 * d, half_w * 0.62), Color(_color.r, _color.g, _color.b, 0.85 * fade), 1.0)
	for fi in range(2):
		var fy: float = (float(fi) - 0.5) * half_w * 0.9
		draw_line(Vector2(-half_l * 0.7 * d, fy * 0.4), Vector2(-(half_l + 7.0 + 3.0 * float(fi)) * d, fy * 1.7), Color(_accent.r, _accent.g, _accent.b, 0.82 * fade), 1.1)
	# 镖尖寒光点 + 镖身墨点（水墨余韵）
	draw_circle(Vector2(half_l * d, 0.0), maxf(1.0, half_w * 0.42), Color(0.99, 0.99, 0.96, 0.90 * fade))
	draw_circle(Vector2(half_l * 0.25 * d, -half_w * 0.25), maxf(0.7, half_w * 0.22), Color(0.90, 0.94, 0.95, 0.72 * fade))
