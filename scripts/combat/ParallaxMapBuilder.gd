extends RefCounted
class_name ParallaxMapBuilder
## 《墨劫》真 4 层视差立体大地图 + 模块化青石/竹木高低平台 + PointLight2D 暖灯构建器（100% 数据驱动）。
##
## 4 层视差结构：
##   1. Far Layer   (scroll 0.15~0.30)：阴暮远山背景图镜像无缝拼接循环，绝无硬接缝；
##   2. Mid Layer   (scroll 0.40~0.45)：错落的冷青墨竹林与残檐山影剪影；
##   3. Main Layer  (scroll 1.00)：真实可踩的青石高台、竹木栈道（支撑落地无悬空砖块）、垂苔、石碑、PointLight2D 暖灯笼；
##   4. Front Layer (scroll 1.25)：bamboo-fg-silhouette.png 稀疏暗影竹枝前景纵深。

const TEX_STONE_TOP_1: String = "res://assets/sprites/tiles/stone_top_1.png"
const TEX_STONE_TOP_2: String = "res://assets/sprites/tiles/stone_top_2.png"
const TEX_STONE_BRICK: String = "res://assets/sprites/tiles/stone_brick.png"
const TEX_BAMBOO_PLANK: String = "res://assets/sprites/tiles/bamboo_plank.png"
const TEX_BAMBOO_LEFT: String = "res://assets/sprites/tiles/bamboo_left.png"
const TEX_BAMBOO_RIGHT: String = "res://assets/sprites/tiles/bamboo_right.png"
const TEX_STONE_LANTERN: String = "res://assets/sprites/tiles/stone_lantern.png"
const TEX_STONE_STELE: String = "res://assets/sprites/tiles/stone_stele.png"
const TEX_HANGING_VINE: String = "res://assets/sprites/tiles/hanging_vine.png"
const TEX_BAMBOO_CLUMP: String = "res://assets/sprites/tiles/bamboo_clump.png"
const TEX_BAMBOO_FG: String = "res://assets/sprites/props/bamboo-fg-silhouette.png"
## T-043 Batch2：全部 2× 地形/竹前景/道具统一 scale=0.5；碰撞体/平台位置/高度保持 1× 逻辑数值
const ART_2X_SCALE: float = 0.5


static func build_room_environment(host: Node2D, room_data: Dictionary) -> void:
	var room_width: float = float(room_data.get("width", 480.0))
	var ground_y: float = float(room_data.get("ground_y", 230.0))
	var bg_path: String = str(room_data.get("bg_path", "res://assets/bg/camp-temple-bg.jpg"))
	var is_large: bool = room_width > 520.0
	var parallax_cfg: Dictionary = room_data.get("parallax", {}) as Dictionary
	var gaps: Array = room_data.get("floor_gaps", []) as Array
	var air := preload("res://scripts/vfx/MountainAir.gd").new()
	air.setup(str(room_data.get("id", "")), ground_y)
	host.add_child(air)

	var bridge_cliff_x: float = float(room_data.get("bridge_cliff_x", 0.0))
	if is_large:
		_build_four_layer_parallax(host, bg_path, room_width, ground_y, parallax_cfg, gaps, bridge_cliff_x)
		_build_main_ground_tiles(host, room_width, ground_y, bridge_cliff_x, gaps)
	else:
		_build_single_screen_backdrop(host, bg_path, bool(room_data.get("has_bamboo_fg", false)))

	# 夜雨地面/水面微光（低透明度横向流动波光）
	if bool(room_data.get("water_shimmer", true)) and bridge_cliff_x <= 0.0:
		_build_water_shimmer(host, room_width, ground_y)

	# 构建模块化高低石台与竹木栈道（真实碰撞 + 视觉渲染 + 落地支撑 + 垂苔）
	var platforms: Array = room_data.get("platforms", [])
	if not platforms.is_empty():
		var plat_root: Node2D = Node2D.new()
		plat_root.name = "ModularPlatforms"
		plat_root.z_index = 2
		host.add_child(plat_root)
		for entry in platforms:
			if typeof(entry) == TYPE_DICTIONARY:
				_build_platform(plat_root, entry as Dictionary, ground_y)

	# 构建场景装饰（竹丛/石碑/碎炭火盆/残门）
	var props: Array = room_data.get("props", [])
	if not props.is_empty():
		var prop_root: Node2D = Node2D.new()
		prop_root.name = "ScenicProps"
		prop_root.z_index = 1
		host.add_child(prop_root)
		for entry in props:
			if typeof(entry) == TYPE_DICTIONARY:
				_build_prop(prop_root, entry as Dictionary, ground_y)

	# 构建微弱暖灯笼局部光源（PointLight2D + 柔和辉光 + 呼吸闪烁）
	var lanterns: Array = room_data.get("lanterns", [])
	if not lanterns.is_empty():
		var light_root: Node2D = Node2D.new()
		light_root.name = "WarmLanternLights"
		light_root.z_index = 3
		host.add_child(light_root)
		for entry in lanterns:
			if typeof(entry) == TYPE_DICTIONARY:
				_build_point_light_lantern(light_root, entry as Dictionary, ground_y)


static func _build_single_screen_backdrop(host: Node2D, bg_path: String, has_bamboo_fg: bool) -> void:
	var bg_sprite: Sprite2D = Sprite2D.new()
	bg_sprite.name = "RoomBackground"
	bg_sprite.centered = false
	bg_sprite.z_index = -20
	if ResourceLoader.exists(bg_path):
		var tex: Texture2D = load(bg_path)
		bg_sprite.texture = tex
		if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
			bg_sprite.scale = Vector2(480.0 / float(tex.get_width()), 270.0 / float(tex.get_height()))
	host.add_child(bg_sprite)

	if has_bamboo_fg and ResourceLoader.exists(TEX_BAMBOO_FG):
		var fg: Sprite2D = Sprite2D.new()
		fg.name = "BambooForeground"
		fg.centered = false
		fg.z_index = 25
		fg.texture = load(TEX_BAMBOO_FG)
		# 2× 竹前景 960×540 画布按 scale=0.5 映射回原 480×270 视差占位
		fg.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		fg.modulate = Color(1.0, 1.0, 1.0, 0.84)
		host.add_child(fg)


static func _build_four_layer_parallax(
	host: Node2D,
	bg_path: String,
	room_width: float,
	ground_y: float,
	cfg: Dictionary,
	gaps: Array = [],
	bridge_cliff_x: float = 0.0,
) -> void:
	var far_scale: float = float(cfg.get("far_scale", 0.15))
	var mid_scale: float = float(cfg.get("mid_scale", 0.45))
	var fg_scale: float = float(cfg.get("fg_scale", 1.25))

	# --- 1. 远景与中景 ParallaxBackground（位于交互主层背后） ---
	var pbg: ParallaxBackground = ParallaxBackground.new()
	pbg.name = "FourLayerParallaxBg"
	pbg.layer = -10
	host.add_child(pbg)

	# 远景层：镜像无缝衔接背景，等比缩放不拉伸
	var far_layer: ParallaxLayer = ParallaxLayer.new()
	far_layer.name = "FarMountainLayer"
	far_layer.motion_scale = Vector2(far_scale, 0.08)
	far_layer.motion_mirroring = Vector2(480.0, 0.0)
	pbg.add_child(far_layer)

	if ResourceLoader.exists(bg_path):
		var tex: Texture2D = load(bg_path)
		if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
			var sx: float = 482.0 / float(tex.get_width())
			for idx in range(2):
				var sp: Sprite2D = Sprite2D.new()
				sp.texture = tex
				sp.centered = false
				sp.position = Vector2(float(idx) * 480.0, -3.0)
				sp.scale = Vector2(sx, sx)
				sp.flip_h = (idx % 2 == 1)
				sp.modulate = Color(0.94, 0.98, 1.0, 1.0)
				far_layer.add_child(sp)

	# 中景层：错落的远竹林与古檐山影剪影
	var mid_layer: ParallaxLayer = ParallaxLayer.new()
	mid_layer.name = "MidSilhouetteLayer"
	mid_layer.motion_scale = Vector2(mid_scale, 0.16)
	mid_layer.motion_mirroring = Vector2(640.0, 0.0)
	pbg.add_child(mid_layer)

	var mid_sil: Node2D = _create_midground_silhouette_strip(640.0, ground_y)
	mid_layer.add_child(mid_sil)

	# 轻薄中景山岚横向雾带（纯 Node2D 不拦截鼠标）
	var mist_tex: Texture2D = VfxTextures.get_radial_glow()
	var mist_band: Sprite2D = Sprite2D.new()
	mist_band.texture = mist_tex
	mist_band.centered = false
	mist_band.position = Vector2(-40.0, ground_y - 92.0)
	mist_band.scale = Vector2(6.0, 0.72)
	var mist_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mist_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	mist_band.material = mist_mat
	mist_band.modulate = Color(0.45, 0.58, 0.62, 0.10)
	mid_layer.add_child(mist_band)

	# --- 4. 前景层（scroll 1.25，位于角色与平台之上制造强纵深） ---
	var pfg: ParallaxBackground = ParallaxBackground.new()
	pfg.name = "ForegroundParallax"
	pfg.layer = 18
	host.add_child(pfg)

	var fg_layer: ParallaxLayer = ParallaxLayer.new()
	fg_layer.name = "BambooFgLayer"
	fg_layer.motion_scale = Vector2(fg_scale, 0.0)
	fg_layer.motion_mirroring = Vector2(760.0, 0.0)
	pfg.add_child(fg_layer)

	if ResourceLoader.exists(TEX_BAMBOO_FG):
		var fg_sp: Sprite2D = Sprite2D.new()
		fg_sp.texture = load(TEX_BAMBOO_FG)
		fg_sp.centered = false
		fg_sp.position = Vector2(0.0, 0.0)
		fg_sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		fg_sp.modulate = Color(0.85, 0.90, 0.92, 0.46)
		fg_layer.add_child(fg_sp)

	if room_width < 0.0:
		push_warning("Invalid room width")


static func _create_midground_silhouette_strip(span_w: float, ground_y: float) -> Node2D:
	var holder: Node2D = Node2D.new()
	holder.name = "MidSilhouettes"

	if ResourceLoader.exists(TEX_BAMBOO_CLUMP):
		var clump_tex: Texture2D = load(TEX_BAMBOO_CLUMP)
		var placements: Array[Array] = [
			[34.0, 1.35, 0.52],
			[128.0, 1.65, 0.46],
			[256.0, 1.45, 0.50],
			[372.0, 1.75, 0.44],
			[496.0, 1.38, 0.52],
			[588.0, 1.60, 0.46],
		]
		for item in placements:
			var sp: Sprite2D = Sprite2D.new()
			sp.texture = clump_tex
			sp.centered = true
			sp.position = Vector2(float(item[0]), ground_y - 26.0 * float(item[1]))
			sp.scale = Vector2(float(item[1]) * ART_2X_SCALE, float(item[1]) * ART_2X_SCALE)
			sp.modulate = Color(0.16, 0.23, 0.26, float(item[2]))
			holder.add_child(sp)

	# 古道远山剪影（柔和低饱和青墨山脊，多段折线避免硬三角）
	var ridge: Polygon2D = Polygon2D.new()
	ridge.polygon = PackedVector2Array([
		Vector2(0, ground_y + 10),
		Vector2(0, ground_y - 34),
		Vector2(56, ground_y - 44),
		Vector2(96, ground_y - 36),
		Vector2(146, ground_y - 52),
		Vector2(188, ground_y - 40),
		Vector2(228, ground_y - 64),
		Vector2(268, ground_y - 46),
		Vector2(318, ground_y - 52),
		Vector2(368, ground_y - 38),
		Vector2(420, ground_y - 56),
		Vector2(472, ground_y - 36),
		Vector2(528, ground_y - 60),
		Vector2(588, ground_y - 42),
		Vector2(span_w, ground_y - 34),
		Vector2(span_w, ground_y + 10),
	])
	ridge.color = Color(0.095, 0.135, 0.155, 0.44)
	holder.add_child(ridge)
	return holder


static func _is_in_gap(tx: float, tile_w: float, gaps: Array) -> bool:
	for g in gaps:
		if typeof(g) == TYPE_ARRAY and (g as Array).size() >= 2:
			var x0: float = float((g as Array)[0])
			var x1: float = float((g as Array)[1])
			if tx + tile_w > x0 + 1.0 and tx < x1 - 1.0:
				return true
	return false


static func _build_main_ground_tiles(host: Node2D, room_width: float, ground_y: float, bridge_cliff_x: float = 0.0, gaps: Array = []) -> void:
	var ground_node: Node2D = Node2D.new()
	ground_node.name = "MainStoneRoad"
	ground_node.z_index = 1
	host.add_child(ground_node)

	var top1: Texture2D = load(TEX_STONE_TOP_1) if ResourceLoader.exists(TEX_STONE_TOP_1) else null
	var top2: Texture2D = load(TEX_STONE_TOP_2) if ResourceLoader.exists(TEX_STONE_TOP_2) else null
	var brick: Texture2D = load(TEX_STONE_BRICK) if ResourceLoader.exists(TEX_STONE_BRICK) else null

	var road_end: float = bridge_cliff_x if bridge_cliff_x > 0.0 else room_width + 24.0
	var step_x: float = 32.0
	var count: int = int(ceil(road_end / step_x))
	for i in range(count):
		var tx: float = float(i) * step_x
		if tx >= road_end - 8.0 and bridge_cliff_x > 0.0:
			break
		if _is_in_gap(tx, step_x, gaps):
			continue
		if top1 != null:
			var sp: Sprite2D = Sprite2D.new()
			sp.texture = top1 if (i % 2 == 0 or top2 == null) else top2
			sp.centered = false
			sp.position = Vector2(tx, ground_y - 4.0)
			sp.scale = Vector2(ART_2X_SCALE, 0.8 * ART_2X_SCALE)
			sp.modulate = Color(0.82, 0.88, 0.90, 1.0)
			ground_node.add_child(sp)
		if brick != null:
			var br: Sprite2D = Sprite2D.new()
			br.texture = brick
			br.centered = false
			br.position = Vector2(tx, ground_y + 26.0)
			br.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			br.modulate = Color(0.68, 0.75, 0.78, 1.0)
			ground_node.add_child(br)


static func _build_water_shimmer(host: Node2D, room_width: float, ground_y: float) -> void:
	var shimmer: WaterShimmer = WaterShimmer.new()
	shimmer.name = "GroundWaterShimmer"
	shimmer.configure(room_width + 16.0, ground_y - 1.0)
	host.add_child(shimmer)


static func _build_platform(parent: Node2D, cfg: Dictionary, ground_y: float) -> void:
	var px: float = float(cfg.get("x", 200.0))
	var py: float = float(cfg.get("y", 175.0))
	var pw: float = maxf(32.0, float(cfg.get("w", 96.0)))
	var ph: float = maxf(10.0, float(cfg.get("h", 14.0)))
	var style: String = str(cfg.get("style", "bamboo"))
	var one_way: bool = bool(cfg.get("one_way", true))
	var has_moss: bool = bool(cfg.get("moss", false))

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "Platform_%s_%d" % [style, int(px)]
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector2(px, py)
	parent.add_child(body)

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(pw, ph)
	col.shape = rect
	col.position = Vector2(pw * 0.5, ph * 0.5)
	col.one_way_collision = one_way
	col.one_way_collision_margin = 4.0
	body.add_child(col)

	if style == "stone":
		var top1: Texture2D = load(TEX_STONE_TOP_1) if ResourceLoader.exists(TEX_STONE_TOP_1) else null
		var top2: Texture2D = load(TEX_STONE_TOP_2) if ResourceLoader.exists(TEX_STONE_TOP_2) else null
		var brick: Texture2D = load(TEX_STONE_BRICK) if ResourceLoader.exists(TEX_STONE_BRICK) else null
		var tile_w: float = 32.0
		var cols: int = maxi(1, int(ceil(pw / tile_w)))
		for c in range(cols):
			var lx: float = minf(float(c) * tile_w, maxf(0.0, pw - tile_w))
			if top1 != null:
				var sp: Sprite2D = Sprite2D.new()
				sp.texture = top1 if (c % 2 == 0 or top2 == null) else top2
				sp.centered = false
				sp.position = Vector2(lx, -7.0)
				sp.scale = Vector2(ART_2X_SCALE, 0.82 * ART_2X_SCALE)
				sp.modulate = Color(0.84, 0.89, 0.90, 1.0)
				body.add_child(sp)

		# 落地青石墩/拱柱支撑（杜绝悬空砖块）
		var support_h: float = maxf(0.0, ground_y - (py + ph))
		if brick != null and support_h > 10.0:
			var piers: Array[float] = [10.0, maxf(10.0, pw - 26.0)]
			if pw > 96.0:
				piers.append(pw * 0.5 - 8.0)
			for pier_x in piers:
				var fill_y: float = 16.0
				var idx: int = 0
				while fill_y < support_h + 4.0:
					var br: Sprite2D = Sprite2D.new()
					br.texture = brick
					br.centered = false
					br.position = Vector2(pier_x, fill_y)
					br.scale = Vector2(0.62 * ART_2X_SCALE, 0.94 * ART_2X_SCALE)
					br.modulate = Color(0.58, 0.65, 0.68, 1.0) if idx % 2 == 0 else Color(0.52, 0.59, 0.62, 1.0)
					body.add_child(br)
					fill_y += 29.0
					idx += 1
			# 平台底部横梁（与墩柱连成一体）
			var beam: Sprite2D = Sprite2D.new()
			beam.texture = brick
			beam.centered = false
			beam.position = Vector2(4.0, 10.0)
			beam.scale = Vector2(maxf(1.0, (pw - 8.0) / 32.0) * ART_2X_SCALE, 0.32 * ART_2X_SCALE)
			beam.modulate = Color(0.44, 0.50, 0.53, 0.95)
			body.add_child(beam)
	else:
		# 竹木栈道：下方暗竹支柱 + 真实竹排贴图
		var pillar_h: float = maxf(0.0, ground_y - py)
		if pillar_h > 8.0 and pillar_h < 180.0:
			for post_x in [8.0, pw - 11.0]:
				var post: Polygon2D = Polygon2D.new()
				post.polygon = PackedVector2Array([
					Vector2(post_x, 8.0),
					Vector2(post_x + 3.0, 8.0),
					Vector2(post_x + 3.0, 2.0 + pillar_h),
					Vector2(post_x, 2.0 + pillar_h),
				])
				post.z_index = -1
				post.color = Color(0.14, 0.17, 0.16, 0.78)
				body.add_child(post)

		var plank: Texture2D = load(TEX_BAMBOO_PLANK) if ResourceLoader.exists(TEX_BAMBOO_PLANK) else null
		var seg_w: float = 64.0
		var segs: int = maxi(1, int(ceil(pw / seg_w)))
		for s in range(segs):
			if plank == null:
				continue
			var sp2: Sprite2D = Sprite2D.new()
			sp2.texture = plank
			sp2.centered = false
			var lx2: float = float(s) * seg_w
			var remain: float = pw - lx2
			var plank_logical_w: float = float(plank.get_width()) * ART_2X_SCALE
			var scale_x: float = clampf(remain / plank_logical_w, 0.35, 1.0) if s == segs - 1 else (seg_w / plank_logical_w)
			sp2.position = Vector2(lx2, -3.0)
			# 2× 竹排贴图（144×36）按 scale=0.5 → 逻辑 72×18
			sp2.scale = Vector2(scale_x * ART_2X_SCALE, 0.85 * ART_2X_SCALE)
			sp2.modulate = Color(0.84, 0.89, 0.87, 1.0)
			body.add_child(sp2)

	# 边缘垂苔装饰
	if has_moss and ResourceLoader.exists(TEX_HANGING_VINE):
		var vine_tex: Texture2D = load(TEX_HANGING_VINE)
		for vx in [10.0, maxf(10.0, pw - 34.0)]:
			var vine: Sprite2D = Sprite2D.new()
			vine.texture = vine_tex
			vine.centered = false
			vine.position = Vector2(vx, 7.0)
			vine.scale = Vector2(0.85 * ART_2X_SCALE, 0.85 * ART_2X_SCALE)
			vine.modulate = Color(0.80, 0.88, 0.83, 0.90)
			body.add_child(vine)


static func _build_prop(parent: Node2D, cfg: Dictionary, ground_y: float) -> void:
	var kind: String = str(cfg.get("kind", "bamboo"))
	var px: float = float(cfg.get("x", 180.0))
	var py: float = float(cfg.get("y", ground_y))

	if kind == "brazier":
		_build_brazier(parent, px, py)
		return

	if kind == "ruined_grand_gate":
		_build_ruined_grand_gate(parent, px, py)
		return

	if kind in ["old_stele", "broken_notice", "tattered_banner", "shortcut_gate", "cracked_wall"]:
		var ex_tex: Texture2D = IconLibrary.get_prop_texture(kind)
		if ex_tex != null:
			var ex_sp: Sprite2D = Sprite2D.new()
			ex_sp.name = "ExplorationProp_%s_%d" % [kind, int(px)]
			ex_sp.texture = ex_tex
			ex_sp.centered = false
			ex_sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			var ex_w: float = float(ex_tex.get_width()) * ART_2X_SCALE
			var ex_h: float = float(ex_tex.get_height()) * ART_2X_SCALE
			ex_sp.position = Vector2(px - ex_w * 0.5, py - ex_h)
			ex_sp.modulate = Color(0.86, 0.90, 0.89, 0.95)
			parent.add_child(ex_sp)
		return

	if kind == "broken_bridge_void":
		# T-043 断桥雾口：P0 补绘真实贴图（2× 按 scale=0.5）+ 柔和墨雾粒子
		var void_root: Node2D = Node2D.new()
		void_root.name = "BrokenBridgeVoid"
		void_root.position = Vector2(px, py)
		void_root.z_index = 4
		var mist_tex: Texture2D = VfxTextures.get_radial_glow()
		for i in range(2):
			var mist_sp: Sprite2D = Sprite2D.new()
			mist_sp.texture = mist_tex
			mist_sp.position = Vector2(72.0 + float(i) * 22.0, -66.0 + float(i) * 48.0)
			mist_sp.scale = Vector2(1.8, 2.0)
			mist_sp.modulate = Color(0.78, 0.84, 0.86, 0.24)
			void_root.add_child(mist_sp)
		var void_tex: Texture2D = IconLibrary.get_prop_texture("broken_bridge_void")
		if void_tex != null:
			var vsp: Sprite2D = Sprite2D.new()
			vsp.name = "BrokenBridgeVoidSprite"
			vsp.texture = void_tex
			vsp.centered = false
			vsp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			var vw: float = float(void_tex.get_width()) * ART_2X_SCALE
			var vh: float = float(void_tex.get_height()) * ART_2X_SCALE
			vsp.position = Vector2(-vw * 0.5, -vh)
			vsp.modulate = Color(0.94, 0.98, 1.0, 0.98)
			void_root.add_child(vsp)
		parent.add_child(void_root)
		return

	if kind == "stop_sign":
		# T-043 占位道具：P0 补绘路牌/告示牌（50×56 2× 画布 → scale=0.5 → 逻辑 25×28）
		var tex_stop: Texture2D = IconLibrary.get_prop_texture("stop_sign")
		if tex_stop == null and ResourceLoader.exists(TEX_STONE_STELE):
			tex_stop = load(TEX_STONE_STELE) as Texture2D
		if tex_stop != null:
			var sp_stop: Sprite2D = Sprite2D.new()
			sp_stop.name = "StopSignSprite"
			sp_stop.texture = tex_stop
			sp_stop.centered = false
			sp_stop.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			var sw: float = float(tex_stop.get_width()) * ART_2X_SCALE
			var sh: float = float(tex_stop.get_height()) * ART_2X_SCALE
			sp_stop.position = Vector2(px - sw * 0.5, py - sh)
			sp_stop.modulate = Color(0.88, 0.92, 0.91, 0.98)
			parent.add_child(sp_stop)
		return

	if kind == "abandoned_sword":
		# T-043 占位道具：P0 补绘弃剑（58×88 2× 画布 → scale=0.5 → 逻辑 29×44，区别于石中剑）
		var sword_tex: Texture2D = IconLibrary.get_prop_texture("abandoned_sword")
		if sword_tex == null:
			sword_tex = IconLibrary.get_prop_texture("stone_sword")
		if sword_tex != null:
			var sp_sw: Sprite2D = Sprite2D.new()
			sp_sw.name = "AbandonedSwordSprite"
			sp_sw.texture = sword_tex
			sp_sw.centered = false
			sp_sw.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
			var sw2: float = float(sword_tex.get_width()) * ART_2X_SCALE
			var sh2: float = float(sword_tex.get_height()) * ART_2X_SCALE
			sp_sw.position = Vector2(px - sw2 * 0.5, py - sh2)
			sp_sw.modulate = Color(0.82, 0.89, 0.93, 0.94)
			sp_sw.rotation = 0.18
			parent.add_child(sp_sw)
		return

	if kind == "mountain_gate":
		# 远山牌楼仅使用背景图，不再以几何多边形拼装
		return

	var path: String = TEX_BAMBOO_CLUMP if kind == "bamboo" else TEX_STONE_STELE
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = tex
	sp.centered = true
	sp.position = Vector2(px, py)
	sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
	if tex != null:
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	sp.modulate = Color(0.82, 0.88, 0.88, 0.90)
	parent.add_child(sp)


static func _build_brazier(parent: Node2D, px: float, py: float) -> void:
	var tex: Texture2D = IconLibrary.get_prop_texture("charcoal_brazier")
	var holder: Node2D = Node2D.new()
	holder.name = "CharcoalBrazier_%d" % int(px)
	holder.position = Vector2(px, py)
	holder.z_index = 2
	parent.add_child(holder)

	var target_h: float = 24.0
	if tex != null:
		# 2× 火盆（76×48）统一 scale=0.5 → 逻辑高 24px 与 1× 完全一致
		target_h = float(tex.get_height()) * ART_2X_SCALE
		var logical_w: float = float(tex.get_width()) * ART_2X_SCALE
		var sp: Sprite2D = Sprite2D.new()
		sp.name = "BrazierSprite"
		sp.texture = tex
		sp.centered = false
		sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		sp.position = Vector2(-logical_w * 0.5, -target_h)
		sp.modulate = Color(0.92, 0.92, 0.88, 1.0)
		holder.add_child(sp)

	var light: WarmPointLight = WarmPointLight.new()
	light.name = "BrazierWarmLight"
	light.position = Vector2(0.0, -target_h * 0.78)
	light.configure_light(0.78, VfxTextures.get_radial_glow(), 0.86, Color(1.0, 0.66, 0.32, 1.0), 3.6, 0.18)
	holder.add_child(light)

	var halo: SoftGlowFlicker = SoftGlowFlicker.new()
	halo.name = "BrazierHalo"
	halo.position = Vector2(0.0, -target_h * 0.72)
	halo.configure_glow(0.34, VfxTextures.get_radial_glow(), Vector2(0.50, 0.40), Color(1.0, 0.62, 0.28, 1.0), 3.6, 0.18)
	holder.add_child(halo)

	# 微火星上升
	var embers: CPUParticles2D = CPUParticles2D.new()
	embers.name = "BrazierEmbers"
	embers.position = Vector2(0.0, -target_h * 0.72)
	embers.amount = 8
	embers.lifetime = 1.1
	embers.preprocess = 0.8
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(6.0, 1.5)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 22.0
	embers.gravity = Vector2(0.0, -24.0)
	embers.initial_velocity_min = 8.0
	embers.initial_velocity_max = 22.0
	embers.scale_amount_min = 1.2
	embers.scale_amount_max = 2.2
	embers.color = Color(1.0, 0.62, 0.26, 0.85)
	holder.add_child(embers)


static func _build_ruined_grand_gate(parent: Node2D, px: float, py: float) -> void:
	var gg: Node2D = Node2D.new()
	gg.name = "RuinedGrandGate"
	gg.position = Vector2(px, py)
	gg.z_index = 0
	parent.add_child(gg)

	# T-043：山门残迹改真实贴图（P0 240×280 2× 画布 → scale=0.5 → 逻辑 120×140），Boss 消散后淡出
	var door: Sprite2D = Sprite2D.new()
	door.name = "GateDoorPanels"
	var gate_tex: Texture2D = IconLibrary.get_prop_texture("ruined_grand_gate")
	if gate_tex != null:
		door.texture = gate_tex
		door.centered = false
		door.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		var gw: float = float(gate_tex.get_width()) * ART_2X_SCALE
		var gh: float = float(gate_tex.get_height()) * ART_2X_SCALE
		door.position = Vector2(-gw * 0.5, -gh)
		door.modulate = Color(0.94, 0.97, 0.98, 0.98)
	else:
		door.texture = VfxTextures.get_soft_ink_veil(96, 96)
		door.centered = false
		door.position = Vector2(-72.0, -156.0)
		door.scale = Vector2(1.5, 1.62)
		door.modulate = Color(0.82, 0.88, 0.92, 0.96)
	gg.add_child(door)

	# 门内残火微光
	var ember_light: WarmPointLight = WarmPointLight.new()
	ember_light.position = Vector2(0.0, -64.0)
	ember_light.configure_light(0.55, VfxTextures.get_radial_glow(), 1.15, Color(1.0, 0.58, 0.28, 1.0), 2.3, 0.16)
	gg.add_child(ember_light)


static func _build_point_light_lantern(parent: Node2D, cfg: Dictionary, ground_y: float) -> void:
	var lx: float = float(cfg.get("x", 360.0))
	var ly: float = float(cfg.get("y", ground_y))

	var holder: Node2D = Node2D.new()
	holder.name = "StoneLantern_%d" % int(lx)
	holder.position = Vector2(lx, ly)
	parent.add_child(holder)

	if ResourceLoader.exists(TEX_STONE_LANTERN):
		var stone_tex: Texture2D = load(TEX_STONE_LANTERN)
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = stone_tex
		sp.centered = true
		sp.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		# 2× 石灯笼（56×96）scale=0.5 → 逻辑 28×48，底端落于地面
		sp.offset = Vector2(0.0, -float(stone_tex.get_height()) * 0.5)
		sp.modulate = Color(0.90, 0.92, 0.90, 1.0)
		holder.add_child(sp)

	# 柔和径向暖琥珀 PointLight2D（带轻微呼吸闪烁）
	var pt_light: WarmPointLight = WarmPointLight.new()
	pt_light.position = Vector2(0.0, -34.0)
	pt_light.configure_light(0.72, VfxTextures.get_radial_glow(), 1.25, Color(1.0, 0.78, 0.44, 1.0), 2.0, 0.13)
	holder.add_child(pt_light)

	# 柔和灯芯辉光（Additive 混合，平滑无方框/无直边光锥）
	var halo: SoftGlowFlicker = SoftGlowFlicker.new()
	halo.position = Vector2(0.0, -34.0)
	halo.configure_glow(0.36, VfxTextures.get_radial_glow(), Vector2(0.58, 0.58), Color(1.0, 0.80, 0.46, 1.0), 2.0, 0.13)
	holder.add_child(halo)


static func get_light_texture() -> ImageTexture:
	return VfxTextures.get_radial_glow()
