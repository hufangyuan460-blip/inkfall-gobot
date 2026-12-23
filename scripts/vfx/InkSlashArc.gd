extends Node2D
class_name InkSlashArc
## 水墨飞白弧形刀光（笔锋拖尾 + 黑墨飞溅 + 朱砂暴击印记）：
## - 主体：浓墨湿笔弧面 + 破墨灰韵 + 宣纸飞白枯笔断续条纹（非细白弧线）；
## - 笔锋：刀锋末端甩出 3 道飞白拖尾，带速度流线；
## - 暴击：朱砂方印「暴」纹落款 + 朱砂锋线 + 朱砂墨点（严控 ≤10% 比例）；
## - V9 数据驱动：支持 vfx_arc_tag 几何/配色参数（sword_arc / spear_thrust / spear_sweep / greatsword_arc / axe_arc / dart_glint），
##   并支持品质拖尾强度与绝世朱砂裂痕/余烬粒子（rarity_fx 表驱动，不按武器名硬编码）。

var facing: int = 1
var arc_style: String = "slash_down"
var is_crit: bool = false
var is_heavy: bool = false

# V9 数据驱动刀光参数
var arc_def: Dictionary = {}
var rarity: String = "common"
var trail_mult: float = 1.0
var crimson_cracks: bool = false
var has_ember_fx: bool = false
var shape_kind: String = "arc"
var ember_particles: CPUParticles2D = null

# V9.3 帧表刀光（Pixelfx 导出统一水墨色板；无帧表 tag / 第 6 自定义模板保持程序化回退）
var vfx_tag: String = ""
var vfx_sheet_def: Dictionary = {}
var sheet_texture: Texture2D = null
var sheet_frame_count: int = 0
var sheet_frame_index: int = 0
var sheet_fps: float = 0.0
var sheet_windup: float = 0.0
var sheet_freeze: float = 0.0
var sheet_recovery: float = 0.0
var sheet_pivot: Vector2 = Vector2.ZERO
var sheet_frame_size: Vector2 = Vector2.ZERO
var sheet_columns: int = 1
var using_sheet: bool = false
var _sheet_tag_ranges: Dictionary = {}

var _ink_col: Color = Color(0.045, 0.055, 0.068, 0.93)
var _edge_col: Color = Color(0.45, 0.66, 0.72, 1.0)
var _dry_col: Color = Color(0.94, 0.91, 0.85, 1.0)
var _aura_col: Color = Color(0.0, 0.0, 0.0, 0.0)
var _radius_x: float = 38.0
var _radius_y: float = 24.0
var _base_thickness: float = 12.5
var _start_deg: float = -108.0
var _end_deg: float = 66.0
var _thrust_len: float = 62.0
var _thrust_width: float = 8.0
var _thrust_angle: float = -4.0

var _elapsed: float = 0.0
var _duration: float = 0.17
var _droplets: Array[Dictionary] = []
var _streaks: Array[Dictionary] = []
var _seal_pos: Vector2 = Vector2.ZERO


func setup(p_facing: int, p_style: String, p_heavy: bool = false, p_crit: bool = false, p_def: Dictionary = {}, p_rarity: String = "common", p_tag: String = "", p_sheet: Dictionary = {}) -> void:
	z_index = 14
	facing = 1 if p_facing >= 0 else -1
	arc_style = p_style
	vfx_tag = p_tag if not p_tag.is_empty() else p_style
	if vfx_tag.is_empty() and not p_def.is_empty():
		vfx_tag = str(p_def.get("vfx_arc_tag", ""))
	is_heavy = p_heavy
	is_crit = p_crit
	rarity = p_rarity if not p_rarity.is_empty() else "common"
	arc_def = p_def.duplicate(true) if not p_def.is_empty() else {}
	_duration = 0.24 if is_heavy else 0.18
	shape_kind = "arc"
	_radius_x = 48.0 if is_heavy else 38.0
	_radius_y = 30.0 if is_heavy else 24.0
	_base_thickness = 17.5 if is_heavy else 12.5
	_start_deg = -108.0
	_end_deg = 66.0
	if not arc_def.is_empty():
		shape_kind = str(arc_def.get("shape", "arc"))
		_radius_x = float(arc_def.get("radius_x", _radius_x))
		_radius_y = float(arc_def.get("radius_y", _radius_y))
		_base_thickness = float(arc_def.get("thickness", _base_thickness))
		_start_deg = float(arc_def.get("start_deg", _start_deg))
		_end_deg = float(arc_def.get("end_deg", _end_deg))
		_thrust_len = float(arc_def.get("length", 62.0))
		_thrust_width = float(arc_def.get("width", 8.0))
		_thrust_angle = float(arc_def.get("angle_deg", -4.0))
		_duration = float(arc_def.get("duration", _duration))
		if arc_def.has("heavy"):
			is_heavy = is_heavy or bool(arc_def.get("heavy", false))
		_ink_col = Color.from_string(str(arc_def.get("ink_hex", "#0b0e11")), Color(0.045, 0.055, 0.068))
		_edge_col = Color.from_string(str(arc_def.get("edge_hex", "#73a8b8")), Color(0.45, 0.66, 0.72))
		_dry_col = Color.from_string(str(arc_def.get("dry_hex", "#f0e8d6")), Color(0.94, 0.91, 0.85))
		if arc_def.has("aura_hex"):
			_aura_col = Color.from_string(str(arc_def.get("aura_hex", "#d9a441")), Color(0.85, 0.64, 0.25))
	# 品质只加强拖尾/光效强度，不改招式；unique 叠加朱砂裂痕与余烬
	var fx: Dictionary = {"trail_mult": 1.0, "crimson_cracks": false, "embers": false}
	var dl_node: Node = Engine.get_main_loop().root.get_node_or_null("DataLoader") if Engine.get_main_loop() != null else null
	if dl_node != null and dl_node.has_method("get_rarity_fx"):
		fx = dl_node.call("get_rarity_fx", rarity) as Dictionary
	trail_mult = float(fx.get("trail_mult", 1.0))
	crimson_cracks = bool(fx.get("crimson_cracks", false))
	has_ember_fx = bool(fx.get("embers", false))
	_radius_x *= trail_mult
	_radius_y *= trail_mult
	_base_thickness *= (0.92 + 0.08 * trail_mult)
	_thrust_len *= trail_mult
	_thrust_width *= trail_mult
	_seed_droplets()
	_seed_streaks()
	_spawn_ember_particles()
	# V9.3：按 vfx_arc_tag（或显式传入）解析帧表配置；缺失时 using_sheet=false 走原程序化绘制
	var sdef: Dictionary = p_sheet.duplicate(true) if not p_sheet.is_empty() else {}
	if sdef.is_empty() and not vfx_tag.is_empty():
		if dl_node != null and dl_node.has_method("get_vfx_sheet_for_tag"):
			var looked: Variant = dl_node.call("get_vfx_sheet_for_tag", vfx_tag)
			if typeof(looked) == TYPE_DICTIONARY:
				sdef = looked as Dictionary
	_setup_vfx_sheet(sdef)
	queue_redraw()


func _spawn_ember_particles() -> void:
	if not has_ember_fx:
		return
	ember_particles = CPUParticles2D.new()
	ember_particles.name = "UniqueCrimsonEmbers"
	ember_particles.texture = VfxTextures.get_spark_dot()
	ember_particles.amount = 14
	ember_particles.lifetime = 0.42
	ember_particles.one_shot = true
	ember_particles.explosiveness = 0.82
	ember_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	ember_particles.emission_sphere_radius = 18.0 * trail_mult
	ember_particles.direction = Vector2(float(facing), -0.55)
	ember_particles.spread = 58.0
	ember_particles.gravity = Vector2(0.0, -22.0)
	ember_particles.initial_velocity_min = 12.0
	ember_particles.initial_velocity_max = 42.0
	ember_particles.scale_amount_min = 0.35
	ember_particles.scale_amount_max = 0.95
	ember_particles.color = Color(0.94, 0.36, 0.24, 0.88)
	ember_particles.z_index = 1
	add_child(ember_particles)
	ember_particles.emitting = true


func _load_sheet_json(meta_path: String) -> Dictionary:
	if meta_path.is_empty() or not FileAccess.file_exists(meta_path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed as Dictionary
	return {}


## V9.3 加载帧表（PNG + JSON 元数据），强制 Nearest 像素过滤。
func _setup_vfx_sheet(sdef: Dictionary) -> void:
	using_sheet = false
	sheet_texture = null
	sheet_frame_count = 0
	sheet_frame_index = 0
	vfx_sheet_def = sdef.duplicate(true) if not sdef.is_empty() else {}
	if vfx_sheet_def.is_empty():
		return
	var sp: String = str(vfx_sheet_def.get("sheet_path", ""))
	var mp: String = str(vfx_sheet_def.get("meta_path", ""))
	if sp.is_empty():
		return
	var meta_doc: Dictionary = _load_sheet_json(mp)
	var mm: Dictionary = {}
	if typeof(meta_doc.get("meta", null)) == TYPE_DICTIONARY:
		mm = meta_doc.get("meta", {}) as Dictionary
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
	sheet_fps = float(vfx_sheet_def.get("fps", float(mm.get("fps", 0.0))))
	sheet_windup = float(vfx_sheet_def.get("windup", float(mm.get("windup", 0.0))))
	sheet_freeze = float(vfx_sheet_def.get("freeze", float(mm.get("freeze", 0.0))))
	sheet_recovery = float(vfx_sheet_def.get("recovery", float(mm.get("recovery", 0.0))))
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
	using_sheet = sheet_frame_count > 0 and sheet_frame_size.x > 0.0 and sheet_frame_size.y > 0.0
	if using_sheet:
		set_meta("using_sheet", true)
		set_meta("vfx_sheet_path", sp)
		set_meta("vfx_tag", vfx_tag)
		sheet_frame_index = _compute_sheet_frame_index(_elapsed)


func _phase_range(tag: String, fallback_from: int, fallback_to: int) -> Vector2i:
	if _sheet_tag_ranges.has(tag):
		var r_v: Variant = _sheet_tag_ranges[tag]
		if typeof(r_v) == TYPE_VECTOR2I:
			return r_v as Vector2i
	return Vector2i(clampi(fallback_from, 0, maxi(0, sheet_frame_count - 1)), clampi(fallback_to, 0, maxi(0, sheet_frame_count - 1)))


func _lerp_frame_range(r: Vector2i, u: float) -> int:
	var lo: int = mini(r.x, r.y)
	var hi: int = maxi(r.x, r.y)
	var count: int = hi - lo + 1
	return clampi(lo + int(floor(clampf(u, 0.0, 1.0) * float(count))), lo, hi)


## 时间轴：Player 在 active 起始帧生成刀光，因此游戏内从 active/freeze 段起播，再按 recovery 段权重消散。
## （windup 段保留在帧表/JSON frameTags 与 Aseprite 预览中，供 windup→freeze→recovery 完整参考。）
func _compute_sheet_frame_index(elapsed: float) -> int:
	if sheet_frame_count <= 1:
		return 0
	var t: float = clampf(elapsed / maxf(_duration, 0.001), 0.0, 1.0)
	var n: int = sheet_frame_count
	var sr: Vector2i = Vector2i(0, 0)
	if _sheet_tag_ranges.has("active") or _sheet_tag_ranges.has("freeze"):
		var a_r: Vector2i = _phase_range("active", 0, 0)
		var f_r: Vector2i = _phase_range("freeze", 0, 0)
		var lo: int = 0
		var hi: int = 0
		if _sheet_tag_ranges.has("active"):
			lo = mini(a_r.x, a_r.y)
			hi = maxi(a_r.x, a_r.y)
		if _sheet_tag_ranges.has("freeze"):
			lo = mini(lo, mini(f_r.x, f_r.y))
			hi = maxi(hi, maxi(f_r.x, f_r.y))
		sr = Vector2i(lo, hi)
	else:
		sr = Vector2i(clampi(int(ceil(float(n) * 0.30)), 0, n - 1), clampi(int(round(float(n) * 0.60)) - 1, 0, n - 1))
	var rr: Vector2i = _phase_range("recovery", maxi(0, sr.y + 1), n - 1)
	# active/freeze 段占总时长比重来自时间轴参考参数（freeze 段按后面 recovery 前的占比）
	var strike_end: float = 0.40
	var total: float = maxf(0.001, sheet_freeze + sheet_recovery)
	if sheet_freeze > 0.0 and sheet_recovery > 0.0:
		strike_end = clampf(sheet_freeze / total, 0.18, 0.72)
	if t <= strike_end:
		return _lerp_frame_range(sr, t / maxf(strike_end, 0.001))
	return _lerp_frame_range(rr, (t - strike_end) / maxf(1.0 - strike_end, 0.001))


func _arc_angles() -> Vector2:
	if not arc_def.is_empty():
		return Vector2(_start_deg, _end_deg)
	if arc_style == "slash_up":
		return Vector2(86.0, -100.0)
	elif arc_style == "slash_cleave" or arc_style == "slash_heavy":
		return Vector2(-128.0, 94.0)
	elif arc_style == "plunge":
		return Vector2(-80.0, 80.0)
	return Vector2(-108.0, 66.0)


func _seed_streaks() -> void:
	_streaks.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var ang_pair: Vector2 = _arc_angles()
	var end_rad: float = deg_to_rad(ang_pair.y)
	var dir: Vector2 = Vector2(cos(end_rad) * float(facing), sin(end_rad))
	var normal: Vector2 = Vector2(-dir.y, dir.x) * float(facing)
	var reach: float = _radius_x * 0.72 if shape_kind != "thrust" else _thrust_len * 0.62
	for i in range(4):
		var off: float = rng.randf_range(-6.0, 7.0) * (1.5 if is_heavy else 1.0)
		var start_r: float = reach + rng.randf_range(-8.0, 4.0)
		var len_r: float = rng.randf_range(18.0, 34.0) * (1.25 if is_heavy else 1.0) * (0.85 + 0.15 * trail_mult)
		_streaks.append({
			"a": dir * start_r + normal * off,
			"b": dir * (start_r + len_r) + normal * (off + rng.randf_range(-4.0, 4.0)),
			"w": rng.randf_range(0.8, 2.2),
			"white": i >= 2,
		})
	_seal_pos = dir * (reach * 0.9) + normal * 8.0


func _seed_droplets() -> void:
	_droplets.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var count: int = (20 if is_heavy else 14) + int(round(maxf(0.0, trail_mult - 1.0) * 10.0))
	var radius_scale: float = trail_mult if shape_kind == "arc" else 0.55 + 0.45 * trail_mult
	for i in range(count):
		var angle: float = rng.randf_range(-1.15, 1.05)
		var radius: float = rng.randf_range(18.0, 46.0 if is_heavy else 37.0) * radius_scale
		var speed: float = rng.randf_range(32.0, 92.0)
		_droplets.append({
			"pos": Vector2(cos(angle) * radius * facing, sin(angle) * radius * 0.72),
			"vel": Vector2(cos(angle) * speed * facing, sin(angle) * speed - rng.randf_range(8.0, 30.0)),
			"size": rng.randf_range(1.3, 3.4 if is_heavy else 2.7),
			"is_white": i % 5 == 0,
			"is_red": is_crit and i < 3,
		})


func _process(delta: float) -> void:
	_elapsed += delta
	if using_sheet:
		sheet_frame_index = _compute_sheet_frame_index(_elapsed)
	if _elapsed >= _duration:
		queue_free()
		return
	for d in _droplets:
		var vel: Vector2 = d["vel"] as Vector2
		d["pos"] = (d["pos"] as Vector2) + vel * delta
		d["vel"] = vel * 0.92 + Vector2(0.0, 105.0 * delta)
	queue_redraw()


func _draw() -> void:
	if using_sheet:
		_draw_sheet_frame()
		_draw_sheet_overlays()
		return
	if shape_kind == "thrust":
		_draw_thrust()
		return
	if shape_kind == "glint":
		_draw_glint()
		return
	_draw_arc_shape()


## V9.3：绘制当前帧表帧（硬边 Nearest，朝向翻转，pivot 对齐 node 原点）。
func _draw_sheet_frame() -> void:
	if sheet_texture == null or sheet_frame_count <= 0:
		return
	sheet_frame_index = _compute_sheet_frame_index(_elapsed)
	var idx: int = clampi(sheet_frame_index, 0, sheet_frame_count - 1)
	var cols: int = maxi(1, sheet_columns)
	var src: Rect2 = Rect2(float(idx % cols) * sheet_frame_size.x, float(idx / cols) * sheet_frame_size.y, sheet_frame_size.x, sheet_frame_size.y)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(facing), 1.0))
	draw_texture_rect_region(sheet_texture, Rect2(-sheet_pivot, sheet_frame_size), src, Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 帧表之上的品质/暴击叠层：绝世朱砂裂痕 + 余烬光点 + 暴击方印 + 飞溅墨点（不替代帧表）。
func _draw_sheet_overlays() -> void:
	var t: float = clampf(_elapsed / maxf(_duration, 0.001), 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	if crimson_cracks:
		for i in range(6):
			var ang: float = lerpf(-2.15, 0.85, float(i) / 5.0)
			var p0: Vector2 = Vector2(cos(ang) * _radius_x * 0.55 * float(facing), sin(ang) * _radius_y * 0.55)
			var p1: Vector2 = Vector2(cos(ang + 0.2) * _radius_x * 0.72 * float(facing), sin(ang + 0.2) * _radius_y * 0.72)
			draw_line(p0, p1, Color(0.95, 0.34, 0.24, 0.82 * alpha), maxf(1.0, _base_thickness * 0.10))
		for ei in range(4):
			var ang_e: float = float(ei) * 1.57 + t * 2.4
			var ep: Vector2 = Vector2(cos(ang_e) * _radius_x * 0.72 * float(facing), sin(ang_e) * _radius_y * 0.72)
			draw_circle(ep, maxf(0.8, 2.0 * (1.0 - t * 0.5)), Color(0.98, 0.46, 0.28, 0.80 * alpha))
	if is_crit:
		var seal_t: float = clampf(t / 0.28, 0.0, 1.0)
		var seal_size: float = 6.5 * lerpf(1.35, 1.0, seal_t)
		var c: Vector2 = Vector2(_seal_pos.x * 0.9, _seal_pos.y * 0.75)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-seal_size, -seal_size), c + Vector2(seal_size, -seal_size), c + Vector2(seal_size, seal_size), c + Vector2(-seal_size, seal_size)]), Color(0.80, 0.20, 0.16, 0.90 * alpha))
		draw_line(c + Vector2(-seal_size * 0.5, -seal_size * 0.5), c + Vector2(seal_size * 0.5, seal_size * 0.5), Color(0.98, 0.92, 0.82, 0.90 * alpha), 1.2)
		draw_line(c + Vector2(seal_size * 0.5, -seal_size * 0.5), c + Vector2(-seal_size * 0.5, seal_size * 0.5), Color(0.98, 0.92, 0.82, 0.90 * alpha), 1.2)
	# 黑墨飞溅（沿用原水滴模拟，缩为点缀）
	for d in _droplets:
		var pos: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.55) * 0.72
		var col: Color = _ink_col
		col.a = 0.80 * alpha
		if bool(d["is_red"]):
			col = Color(0.86, 0.24, 0.20, 0.90 * alpha)
		elif bool(d["is_white"]):
			col = Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.75 * alpha)
		draw_circle(pos, maxf(0.7, sz), col)


func _draw_arc_shape() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	var grow: float = 0.88 + 0.16 * t
	var radius_x: float = _radius_x * grow
	var radius_y: float = _radius_y * grow
	var thickness: float = _base_thickness * (1.0 - t * 0.50)
	var ang_pair: Vector2 = _arc_angles()
	var start_deg: float = ang_pair.x
	var end_deg: float = ang_pair.y
	var segments: int = 20

	# 1. 外层湿墨弧面 + 破墨中层
	var outer_pts: PackedVector2Array = PackedVector2Array()
	var inner_pts: PackedVector2Array = PackedVector2Array()
	var mid_outer: PackedVector2Array = PackedVector2Array()
	var mid_inner: PackedVector2Array = PackedVector2Array()
	var core_pts: PackedVector2Array = PackedVector2Array()
	for i in range(segments + 1):
		var u: float = float(i) / float(segments)
		var deg: float = lerpf(start_deg, end_deg, u)
		var rad: float = deg_to_rad(deg)
		# 笔锋：起笔厚重、出锋收细
		var taper: float = pow(sin(clampf(u, 0.0, 1.0) * PI), 0.62) * (1.18 - 0.62 * u)
		var local_w: float = maxf(0.55, thickness * taper)
		var dir: Vector2 = Vector2(cos(rad) * float(facing), sin(rad))
		var base: Vector2 = Vector2(dir.x * radius_x, dir.y * radius_y)
		var normal: Vector2 = dir.normalized()
		outer_pts.append(base + normal * (local_w * 0.64))
		inner_pts.append(base - normal * (local_w * 0.40))
		mid_outer.append(base + normal * (local_w * 0.22))
		mid_inner.append(base - normal * (local_w * 0.12))
		core_pts.append(base + normal * (local_w * 0.10))

	# 大剑霸体金边：外圈淡金描弧
	if _aura_col.a > 0.01:
		var aura_pts: PackedVector2Array = PackedVector2Array()
		for pt in outer_pts:
			aura_pts.append(pt * 1.045)
		draw_polyline(aura_pts, Color(_aura_col.r, _aura_col.g, _aura_col.b, (0.72 + 0.20 * sin(float(Time.get_ticks_msec()) * 0.03)) * alpha), maxf(1.4, thickness * 0.16), false)

	var ink_poly: PackedVector2Array = PackedVector2Array()
	for pt in outer_pts:
		ink_poly.append(pt)
	for i in range(inner_pts.size() - 1, -1, -1):
		ink_poly.append(inner_pts[i])
	draw_colored_polygon(ink_poly, Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.93 * alpha))

	var wash_poly: PackedVector2Array = PackedVector2Array()
	for pt in mid_outer:
		wash_poly.append(pt)
	for i in range(mid_inner.size() - 1, -1, -1):
		wash_poly.append(mid_inner[i])
	draw_colored_polygon(wash_poly, Color(0.16, 0.22, 0.25, 0.58 * alpha))
	draw_polyline(mid_outer, Color(_edge_col.r, _edge_col.g, _edge_col.b, (0.70 if is_heavy else 0.42) * alpha), maxf(1.0, thickness * 0.22), false)

	# 2. 宣纸飞白枯笔（断续条纹，不是连续细白线）
	for i in range(0, core_pts.size() - 1):
		if i % 3 == 2:
			continue
		var a: Vector2 = core_pts[i]
		var b: Vector2 = core_pts[i + 1]
		var seg_alpha: float = (0.96 if i % 3 == 0 else 0.62) * alpha
		var w: float = maxf(0.9, thickness * (0.11 + 0.05 * float(i % 3)))
		draw_line(a, b, Color(_dry_col.r, _dry_col.g, _dry_col.b, seg_alpha), w)
	# 第二层飞白细丝
	var dry_count: int = 5 if is_heavy else 3
	for d_i in range(dry_count):
		var offset: float = (float(d_i) + 0.5) / float(dry_count)
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(int(float(segments) * 0.18), int(float(segments) * 0.92)):
			if (i + d_i) % 4 == 0:
				continue
			var pt: Vector2 = outer_pts[i].lerp(inner_pts[i], offset * 0.85)
			pts.append(pt)
		if pts.size() >= 2:
			draw_polyline(pts, Color(_dry_col.r, _dry_col.g, _dry_col.b, (0.42 if d_i % 2 == 0 else 0.26) * alpha), 1.0, false)

	# 3. 笔锋拖尾速度流线
	for s in _streaks:
		var a2: Vector2 = (s["a"] as Vector2) * (0.92 + 0.10 * t)
		var b2: Vector2 = (s["b"] as Vector2) * (0.92 + 0.10 * t)
		var col_s: Color = Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.78 * alpha) if bool(s["white"]) else Color(0.06, 0.075, 0.09, 0.84 * alpha)
		draw_line(a2, b2, col_s, float(s["w"]) * (1.0 - t * 0.35))

	# 4. 朱砂暴击印记（方印 + 朱砂锋线 + 交叉印痕）
	if is_crit:
		var crit_pts: PackedVector2Array = core_pts.slice(4, segments - 2)
		draw_polyline(crit_pts, Color(0.84, 0.22, 0.19, 0.96 * alpha), 2.0, false)
		var seal_t: float = clampf(t / 0.28, 0.0, 1.0)
		var seal_size: float = 7.5 * lerpf(1.45, 1.0, seal_t)
		var c: Vector2 = _seal_pos
		var rot: float = 0.16 * float(facing)
		var axes: Array[Vector2] = [Vector2(cos(rot), sin(rot)), Vector2(-sin(rot), cos(rot))]
		var corners: PackedVector2Array = PackedVector2Array([
			c - axes[0] * seal_size - axes[1] * seal_size,
			c + axes[0] * seal_size - axes[1] * seal_size,
			c + axes[0] * seal_size + axes[1] * seal_size,
			c - axes[0] * seal_size + axes[1] * seal_size,
		])
		draw_colored_polygon(corners, Color(0.80, 0.20, 0.16, 0.92 * alpha))
		draw_polyline(PackedVector2Array([corners[0], corners[1], corners[2], corners[3], corners[0]]), Color(0.98, 0.90, 0.78, 0.86 * alpha), 1.1, false)
		# 印面「绝」意双横竖纹
		draw_line(c + axes[1] * -seal_size * 0.55, c + axes[1] * seal_size * 0.55, Color(0.98, 0.92, 0.82, 0.92 * alpha), 1.3)
		draw_line(c + axes[0] * -seal_size * 0.5, c + axes[0] * seal_size * 0.5, Color(0.98, 0.92, 0.82, 0.92 * alpha), 1.3)
		draw_line(c + axes[0] * -seal_size * 0.3 + axes[1] * seal_size * 0.5, c + axes[0] * seal_size * 0.3 + axes[1] * seal_size * 0.5, Color(0.98, 0.92, 0.82, 0.86 * alpha), 1.1)
		# 朱砂飞溅星点
		for ri in range(3):
			var ang_r: float = 0.7 + float(ri) * 0.9
			var rp: Vector2 = c + Vector2(cos(ang_r), sin(ang_r)) * (seal_size + 5.0 + 4.0 * seal_t)
			draw_circle(rp, maxf(0.8, 2.2 * (1.0 - seal_t * 0.5)), Color(0.86, 0.24, 0.20, 0.86 * alpha))

	# 4.5 绝世朱砂裂痕：沿笔锋内缘游走的朱砂细裂 + 余烬光点
	if crimson_cracks:
		for i in range(2, core_pts.size() - 2, 3):
			var p0: Vector2 = core_pts[i]
			var p1: Vector2 = core_pts[i + 1]
			var jitter: Vector2 = Vector2(0.0, 2.4 * sin(float(i) * 1.7 + t * 6.0))
			draw_line(p0 + jitter, p1 - jitter * 0.6, Color(0.95, 0.34, 0.24, 0.82 * alpha), maxf(0.9, thickness * 0.10))
		for ei in range(4):
			var ang_e: float = float(ei) * 1.57 + t * 2.4
			var ep: Vector2 = Vector2(cos(ang_e) * radius_x * 0.72, sin(ang_e) * radius_y * 0.72) * Vector2(float(facing), 1.0)
			draw_circle(ep, maxf(0.7, 1.8 * (1.0 - t * 0.6)), Color(0.98, 0.46, 0.28, 0.78 * alpha))

	# 5. 黑墨飞溅粒子
	for d in _droplets:
		var pos: Vector2 = d["pos"] as Vector2
		var sz: float = float(d["size"]) * (1.0 - t * 0.55)
		var col: Color = Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.94 * alpha)
		if bool(d["is_red"]):
			col = Color(0.86, 0.24, 0.20, 0.95 * alpha)
		elif bool(d["is_white"]):
			col = Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.84 * alpha)
		draw_circle(pos, maxf(0.75, sz), col)
		if not bool(d["is_white"]) and sz > 1.8:
			draw_circle(pos + Vector2(-sz * 0.35, -sz * 0.3), maxf(0.4, sz * 0.28), Color(0.34, 0.42, 0.45, 0.55 * alpha))


## 长枪突刺：窄长水墨枪芒（弯刃笔锋，不是直边三角光锥）
func _draw_thrust() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	var d: float = float(facing)
	var reach: float = _thrust_len * (0.86 + 0.14 * (1.0 - pow(1.0 - t, 2.0)))
	var w: float = _thrust_width * (1.0 - t * 0.38)
	var ang: float = deg_to_rad(_thrust_angle) * d
	var dir: Vector2 = Vector2(cos(ang) * d, sin(ang))
	var nrm: Vector2 = Vector2(-dir.y, dir.x)
	# 外墨窄芒：起笔略宽、枪尖收细的弯刃
	var outer_top: PackedVector2Array = PackedVector2Array()
	var outer_bot: PackedVector2Array = PackedVector2Array()
	var core_line: PackedVector2Array = PackedVector2Array()
	var segs: int = 14
	for i in range(segs + 1):
		var u: float = float(i) / float(segs)
		var px: float = reach * u
		var curve: float = sin(u * PI) * 1.8 * d
		var half_w: float = w * (0.30 + 0.70 * sin(clampf(u * 1.15, 0.0, 1.0) * PI)) * (1.0 - 0.72 * u)
		var center: Vector2 = dir * px + nrm * curve
		outer_top.append(center + nrm * (half_w * 0.85))
		outer_bot.append(center - nrm * (half_w * 0.55))
		core_line.append(center + nrm * (half_w * 0.12))
	var poly: PackedVector2Array = PackedVector2Array()
	for p in outer_top:
		poly.append(p)
	for i in range(outer_bot.size() - 1, -1, -1):
		poly.append(outer_bot[i])
	draw_colored_polygon(poly, Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.94 * alpha))
	draw_polyline(outer_top, Color(_edge_col.r, _edge_col.g, _edge_col.b, 0.82 * alpha), maxf(1.2, w * 0.20), false)
	draw_polyline(outer_bot, Color(_edge_col.r, _edge_col.g, _edge_col.b, 0.52 * alpha), maxf(0.9, w * 0.12), false)
	# 飞白枯笔：断续冷白细线沿枪芒走向
	for i in range(0, core_line.size() - 1):
		if i % 3 == 2:
			continue
		draw_line(core_line[i], core_line[i + 1], Color(_dry_col.r, _dry_col.g, _dry_col.b, (0.95 if i % 3 == 0 else 0.6) * alpha), maxf(0.9, w * (0.12 + 0.05 * float(i % 3))))
	# 枪尖寒光点 + 枪缨飞白拖尾
	var tip: Vector2 = dir * reach + nrm * (sin(PI) * 1.8 * d)
	draw_circle(tip, maxf(1.4, 2.8 * (1.0 - t * 0.5)), Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.95 * alpha))
	draw_circle(tip, maxf(0.8, 1.4 * (1.0 - t * 0.5)), Color(_edge_col.r, _edge_col.g, _edge_col.b, 0.9 * alpha))
	for si in range(3):
		var off_y: float = (float(si) - 1.0) * w * 0.55
		var a0: Vector2 = dir * (reach * 0.18) + nrm * off_y
		var a1: Vector2 = dir * (reach * (0.55 + 0.12 * float(si))) + nrm * (off_y + 2.2 * sin(t * 6.0 + float(si)))
		draw_line(a0, a1, Color(_dry_col.r, _dry_col.g, _dry_col.b, (0.46 - 0.10 * float(si)) * alpha), 1.0)
	if crimson_cracks:
		for ci in range(2, core_line.size() - 1, 3):
			draw_line(core_line[ci] + nrm * 1.6, core_line[ci + 1] - nrm * 1.2, Color(0.95, 0.34, 0.24, 0.8 * alpha), 1.1)
	# 黑墨飞溅
	for dp in _droplets:
		var pos: Vector2 = (dp["pos"] as Vector2) * 0.72
		var sz: float = float(dp["size"]) * (1.0 - t * 0.55)
		var col: Color = Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.92 * alpha)
		if bool(dp["is_red"]):
			col = Color(0.86, 0.24, 0.20, 0.95 * alpha)
		elif bool(dp["is_white"]):
			col = Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.82 * alpha)
		draw_circle(pos, maxf(0.7, sz * 0.8), col)


## 暗器出手寒光：冷白小弧 + 墨气爆点（泼墨笔触）
func _draw_glint() -> void:
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var alpha: float = sin((1.0 - t) * PI * 0.5)
	var d: float = float(facing)
	var r: float = _radius_x * (0.7 + 0.5 * t)
	# 寒光短弧（双层飞白）
	var pts_o: PackedVector2Array = PackedVector2Array()
	for i in range(9):
		var u: float = float(i) / 8.0
		var rad: float = deg_to_rad(lerpf(-62.0, 58.0, u))
		pts_o.append(Vector2(cos(rad) * r * d, sin(rad) * _radius_y * (0.7 + 0.5 * t)))
	draw_polyline(pts_o, Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.85 * alpha), maxf(2.0, _base_thickness * (1.0 - t * 0.4)), false)
	draw_polyline(pts_o, Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.9 * alpha), maxf(0.9, _base_thickness * 0.22), false)
	# 墨气爆点
	for i in range(6):
		var ang: float = float(i) * 1.05 + 0.4
		var rr: float = (6.0 + 14.0 * t) * trail_mult
		var pos: Vector2 = Vector2(cos(ang) * rr * d, sin(ang) * rr * 0.7)
		draw_circle(pos, maxf(0.7, (2.4 if i % 2 == 0 else 1.4) * (1.0 - t * 0.5)), Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.78 * alpha) if i % 2 == 0 else Color(_dry_col.r, _dry_col.g, _dry_col.b, 0.72 * alpha))
	if crimson_cracks:
		draw_line(Vector2(-r * 0.4 * d, -4.0), Vector2(r * 0.7 * d, 3.0), Color(0.95, 0.34, 0.24, 0.85 * alpha), 1.2)
	for dp in _droplets:
		var p2: Vector2 = (dp["pos"] as Vector2) * 0.5
		draw_circle(p2, maxf(0.6, float(dp["size"]) * 0.6 * (1.0 - t * 0.55)), Color(_ink_col.r, _ink_col.g, _ink_col.b, 0.85 * alpha))
