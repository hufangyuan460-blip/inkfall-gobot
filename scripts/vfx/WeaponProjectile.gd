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
var _angle_deg: float = 0.0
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

# V9.3 暗器帧表尾迹（Pixelfx 导出 dart_glint；无表时保持原程序化绘制）
var vfx_tag: String = ""
var vfx_sheet_def: Dictionary = {}
var sheet_texture: Texture2D = null
var sheet_frame_count: int = 0
var sheet_frame_index: int = 0
var sheet_columns: int = 1
var sheet_frame_size: Vector2 = Vector2.ZERO
var sheet_pivot: Vector2 = Vector2.ZERO
var sheet_tip_x: float = 0.0
var using_sheet: bool = false
var _sheet_tag_ranges: Dictionary = {}


func setup(def: Dictionary, step: Dictionary, facing: int, origin: Vector2, damage: int, crit_chance: float, crit_mult: float, p_id: String = "", angle_deg: float = 0.0, pierce_override: int = -1) -> void:
	_rng.randomize()
	projectile_id = p_id if not p_id.is_empty() else str(def.get("display_name", "ink_dart"))
	_dir = 1 if facing >= 0 else -1
	_speed = maxf(40.0, float(def.get("speed", 430.0)))
	_lifetime = maxf(0.08, float(def.get("lifetime", 0.62)))
	_gravity = float(def.get("gravity", 0.0))
	_angle_deg = clampf(angle_deg, -75.0, 75.0)
	if pierce_override >= 0:
		_pierce = maxi(0, pierce_override)
	else:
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
	set_meta("pierce_count", _pierce)
	set_meta("max_hits", _max_hits)
	set_meta("angle_deg", _angle_deg)
	set_meta("damage", _damage)
	set_meta("color_hex", str(def.get("color_hex", "#c9d6dc")))
	set_meta("hit_sfx_tag", _hit_sfx_tag)
	set_meta("hit_sfx_slot", _hit_sfx_slot)
	set_meta("size_cfg", [float(def.get("size", [12.0, 5.0])[0]), float(def.get("size", [12.0, 5.0])[1])])
	_setup_vfx_sheet_from_data(def, step)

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
		"pierce_count": _pierce,
		"max_hits": _max_hits,
		"angle_deg": _angle_deg,
		"damage": _damage,
		"hits": hits_count,
		"elapsed": _elapsed,
		"expired": _expired,
		"color_hex": _color.to_html(false),
		"hit_sfx_tag": _hit_sfx_tag,
		"hit_sfx_slot": _hit_sfx_slot,
		"using_sheet": using_sheet,
		"vfx_tag": vfx_tag,
		"sheet_frame_index": sheet_frame_index,
	}


## V9.3：解析暗器尾迹帧表（按 step.vfx_arc_tag，默认 dart_glint；缺失则回退程序化）。
func _setup_vfx_sheet_from_data(def: Dictionary, step: Dictionary) -> void:
	using_sheet = false
	sheet_texture = null
	sheet_frame_count = 0
	sheet_frame_index = 0
	vfx_tag = str(step.get("vfx_arc_tag", def.get("vfx_arc_tag", "dart_glint")))
	var sdef: Dictionary = {}
	var dl_node: Node = Engine.get_main_loop().root.get_node_or_null("DataLoader") if Engine.get_main_loop() != null else null
	if dl_node != null and dl_node.has_method("get_vfx_sheet_for_tag") and not vfx_tag.is_empty():
		var looked: Variant = dl_node.call("get_vfx_sheet_for_tag", vfx_tag)
		if typeof(looked) == TYPE_DICTIONARY:
			sdef = looked as Dictionary
	vfx_sheet_def = sdef.duplicate(true)
	if vfx_sheet_def.is_empty():
		return
	var sp: String = str(vfx_sheet_def.get("sheet_path", ""))
	var mp: String = str(vfx_sheet_def.get("meta_path", ""))
	if sp.is_empty():
		return
	var mm: Dictionary = {}
	if not mp.is_empty() and FileAccess.file_exists(mp):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(mp))
		if typeof(parsed) == TYPE_DICTIONARY and typeof((parsed as Dictionary).get("meta", null)) == TYPE_DICTIONARY:
			mm = (parsed as Dictionary).get("meta", {}) as Dictionary
	var tex: Texture2D = null
	if ResourceLoader.exists(sp):
		tex = load(sp) as Texture2D
	if tex == null and FileAccess.file_exists(sp):
		var abs_path: String = ProjectSettings.globalize_path(sp) if sp.begins_with("res://") else sp
		var img: Image = Image.load_from_file(abs_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	if tex == null:
		return
	sheet_texture = tex
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sheet_frame_count = int(vfx_sheet_def.get("frame_count", int(mm.get("frame_count", 0))))
	sheet_columns = maxi(1, int(mm.get("columns", 1)))
	var fs_v: Variant = mm.get("frame_size", null)
	if typeof(fs_v) == TYPE_DICTIONARY:
		var fs: Dictionary = fs_v as Dictionary
		sheet_frame_size = Vector2(float(fs.get("w", 0.0)), float(fs.get("h", 0.0)))
	if sheet_frame_size.x <= 0.0 or sheet_frame_size.y <= 0.0:
		var rows: int = int(ceil(float(maxi(1, sheet_frame_count)) / float(sheet_columns)))
		sheet_frame_size = Vector2(float(tex.get_width()) / float(sheet_columns), float(tex.get_height()) / float(maxi(1, rows)))
	var piv_v: Variant = mm.get("pivot", null)
	if typeof(piv_v) == TYPE_ARRAY and (piv_v as Array).size() >= 2:
		sheet_pivot = Vector2(float((piv_v as Array)[0]), float((piv_v as Array)[1]))
	_sheet_tag_ranges.clear()
	var tags_v: Variant = mm.get("frameTags", [])
	if typeof(tags_v) == TYPE_ARRAY:
		for ft_v in (tags_v as Array):
			if typeof(ft_v) == TYPE_DICTIONARY:
				var ft: Dictionary = ft_v as Dictionary
				_sheet_tag_ranges[str(ft.get("name", ""))] = Vector2i(int(ft.get("from", 0)), int(ft.get("to", 0)))
	sheet_tip_x = float(mm.get("content_tip_x", sheet_frame_size.x - sheet_pivot.x - 13.0))
	using_sheet = sheet_frame_count > 0 and sheet_frame_size.x > 0.0 and sheet_frame_size.y > 0.0
	if using_sheet:
		set_meta("using_sheet", true)
		set_meta("vfx_sheet_path", sp)
		set_meta("vfx_tag", vfx_tag)


## V9.3：暗器飞行按帧表 active/freeze→recovery 阶段推进（跳过起手 glint 帧）。
func _compute_sheet_frame_index() -> int:
	if not using_sheet or sheet_frame_count <= 1:
		return 0
	var t: float = clampf(_elapsed / maxf(_lifetime, 0.001), 0.0, 1.0)
	var n: int = sheet_frame_count
	var lo: int = int(ceil(float(n) * 0.25))
	var hi: int = int(round(float(n) * 0.52))
	if _sheet_tag_ranges.has("active"):
		var ar_v: Variant = _sheet_tag_ranges["active"]
		if typeof(ar_v) == TYPE_VECTOR2I:
			lo = mini((ar_v as Vector2i).x, (ar_v as Vector2i).y)
			hi = maxi((ar_v as Vector2i).x, (ar_v as Vector2i).y)
	if _sheet_tag_ranges.has("freeze"):
		var fr_v: Variant = _sheet_tag_ranges["freeze"]
		if typeof(fr_v) == TYPE_VECTOR2I:
			hi = maxi(hi, maxi((fr_v as Vector2i).x, (fr_v as Vector2i).y))
	var r_lo: int = maxi(lo, hi + 1)
	var r_hi: int = n - 1
	if _sheet_tag_ranges.has("recovery"):
		var rr_v: Variant = _sheet_tag_ranges["recovery"]
		if typeof(rr_v) == TYPE_VECTOR2I:
			r_lo = mini((rr_v as Vector2i).x, (rr_v as Vector2i).y)
			r_hi = maxi((rr_v as Vector2i).x, (rr_v as Vector2i).y)
	lo = clampi(lo, 0, n - 1)
	hi = clampi(maxi(hi, lo), 0, n - 1)
	r_lo = clampi(r_lo, hi, n - 1)
	r_hi = clampi(maxi(r_hi, r_lo), r_lo, n - 1)
	if t <= 0.6:
		var u: float = t / 0.6
		return clampi(lo + int(floor(clampf(u, 0.0, 1.0) * float(hi - lo + 1))), lo, hi)
	var u2: float = (t - 0.6) / 0.4
	return clampi(r_lo + int(floor(clampf(u2, 0.0, 1.0) * float(r_hi - r_lo + 1))), r_lo, r_hi)


func _physics_process(delta: float) -> void:
	if _expired:
		return
	_elapsed += delta
	if using_sheet and sheet_frame_count > 1:
		sheet_frame_index = _compute_sheet_frame_index()
	# V9.4 散射角度：面向翻转时水平方向镜像，角度按 dir 映射为可见扇形
	var ang_rad: float = deg_to_rad(_angle_deg) * float(_dir)
	var vx: float = float(_dir) * cos(ang_rad) * _speed
	var vy: float = sin(ang_rad) * _speed
	rotation = atan2((vy + _vy) * _dir, absf(vx))
	global_position.x += vx * delta
	if not is_zero_approx(_gravity):
		_vy += _gravity * delta
	global_position.y += (vy + _vy) * delta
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
	# T-041：远程暗器同步可敲响三口裂钟与斩落悬墨灯笼（Area2D destructibles）
	if _expired or not monitoring:
		return
	for area in get_overlapping_areas():
		if _expired:
			return
		if area == null or not is_instance_valid(area):
			continue
		var aid: int = area.get_instance_id()
		if _hit_targets.has(aid):
			continue
		if area.is_in_group("destructibles") and area.has_method("hit_by_player"):
			_hit_targets[aid] = true
			area.call("hit_by_player", _dir, false)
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
		if triggered_exec:
			AudioManager.play_sfx("execute_ink",0.04,1.0)
		elif not _hit_sfx_slot.is_empty() and not AudioManager.get_sfx_slot_def(_hit_sfx_slot).is_empty():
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
	if using_sheet and sheet_texture != null:
		_draw_sheet_trail()
	var half_l: float = maxf(5.0, _size.x * 0.5)
	var half_w: float = clampf(_size.y * 0.33, 1.0, 2.0)
	# 1. 墨气拖尾（渐淡笔触，非霓虹光）
	for i in 5:
		var lag := float(i + 1) * 8.0
		var dot_pos := Vector2(-d * (half_l + lag), sin(i * 3.8 + _elapsed * 24.0) * (i + 1) * 0.55)
		draw_rect(Rect2(dot_pos.round(),Vector2(3 if i < 2 else 1,1)), Color(0.06,0.1,0.12,(0.9-i*0.14)*fade))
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


## V9.3：按 Nearest 绘制暗器帧表尾迹（针尖对齐投射物前端，尾迹拖在身后）。
func _draw_sheet_trail() -> void:
	if sheet_texture == null or sheet_frame_count <= 0:
		return
	var idx: int = clampi(sheet_frame_index, 0, sheet_frame_count - 1)
	var cols: int = maxi(1, sheet_columns)
	var src: Rect2 = Rect2(float(idx % cols) * sheet_frame_size.x, float(idx / cols) * sheet_frame_size.y, sheet_frame_size.x, sheet_frame_size.y)
	var half_l: float = maxf(5.0, _size.x * 0.5)
	var offset_x: float = float(_dir) * (half_l - sheet_tip_x)
	draw_set_transform(Vector2(offset_x, 0.0), 0.0, Vector2(float(_dir), 1.0))
	draw_texture_rect_region(sheet_texture, Rect2(-sheet_pivot, sheet_frame_size), src, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
