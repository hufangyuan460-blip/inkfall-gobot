extends RefCounted
class_name ParallaxMapBuilder
## 《墨劫》真 4 层视差立体大地图 + 模块化青石/竹木高低平台 + PointLight2D 暖灯构建器（100% 数据驱动）。
##
## 4 层视差结构：
##   1. Far Layer   (scroll 0.15)：阴暮远山背景图镜像无缝拼接循环，绝无硬接缝；
##   2. Mid Layer   (scroll 0.45)：错落的冷青墨竹林与残檐山影剪影；
##   3. Main Layer  (scroll 1.00)：真实可踩的青石高台、竹木栈道（支持单向穿跳与 S+跳下落）、垂苔、石碑、PointLight2D 暖灯笼；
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

static var _cached_light_tex: ImageTexture = null


static func build_room_environment(host: Node2D, room_data: Dictionary) -> void:
	var room_width: float = float(room_data.get("width", 480.0))
	var ground_y: float = float(room_data.get("ground_y", 230.0))
	var bg_path: String = str(room_data.get("bg_path", "res://assets/bg/camp-temple-bg.jpg"))
	var is_large: bool = room_width > 520.0
	var parallax_cfg: Dictionary = room_data.get("parallax", {}) as Dictionary

	var bridge_cliff_x: float = float(room_data.get("bridge_cliff_x", 0.0))
	if is_large:
		_build_four_layer_parallax(host, bg_path, room_width, ground_y, parallax_cfg)
		_build_main_ground_tiles(host, room_width, ground_y, bridge_cliff_x)
	else:
		_build_single_screen_backdrop(host, bg_path, bool(room_data.get("has_bamboo_fg", false)))

	# 构建模块化高低石台与竹木栈道（真实碰撞 + 视觉渲染 + 垂苔）
	var platforms: Array = room_data.get("platforms", [])
	if not platforms.is_empty():
		var plat_root: Node2D = Node2D.new()
		plat_root.name = "ModularPlatforms"
		plat_root.z_index = 2
		host.add_child(plat_root)
		for entry in platforms:
			if typeof(entry) == TYPE_DICTIONARY:
				_build_platform(plat_root, entry as Dictionary, ground_y)

	# 构建场景装饰（竹丛/石碑）
	var props: Array = room_data.get("props", [])
	if not props.is_empty():
		var prop_root: Node2D = Node2D.new()
		prop_root.name = "ScenicProps"
		prop_root.z_index = 1
		host.add_child(prop_root)
		for entry in props:
			if typeof(entry) == TYPE_DICTIONARY:
				_build_prop(prop_root, entry as Dictionary, ground_y)

	# 构建微弱暖灯笼局部光源（PointLight2D + 柔和辉光）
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
		fg.modulate = Color(1.0, 1.0, 1.0, 0.84)
		host.add_child(fg)


static func _build_four_layer_parallax(
	host: Node2D,
	bg_path: String,
	room_width: float,
	ground_y: float,
	cfg: Dictionary,
) -> void:
	var far_scale: float = float(cfg.get("far_scale", 0.15))
	var mid_scale: float = float(cfg.get("mid_scale", 0.45))
	var fg_scale: float = float(cfg.get("fg_scale", 1.25))

	# --- 1. 远景与中景 ParallaxBackground（位于交互主层背后） ---
	var pbg: ParallaxBackground = ParallaxBackground.new()
	pbg.name = "FourLayerParallaxBg"
	pbg.layer = -10
	host.add_child(pbg)

	# 远景层（scroll 0.15）：镜像无缝衔接背景，避免任何接缝硬边
	var far_layer: ParallaxLayer = ParallaxLayer.new()
	far_layer.name = "FarMountainLayer"
	far_layer.motion_scale = Vector2(far_scale, 0.08)
	far_layer.motion_mirroring = Vector2(960.0, 0.0)
	pbg.add_child(far_layer)

	if ResourceLoader.exists(bg_path):
		var tex: Texture2D = load(bg_path)
		if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
			var sx: float = 480.0 / float(tex.get_width())
			var sy: float = 340.0 / float(tex.get_height())
			for idx in range(2):
				var sp: Sprite2D = Sprite2D.new()
				sp.texture = tex
				sp.centered = false
				sp.position = Vector2(float(idx) * 480.0, -70.0)
				sp.scale = Vector2(sx, sy)
				sp.flip_h = (idx % 2 == 1)
				far_layer.add_child(sp)

	# 中景层（scroll 0.45）：错落的远竹林与古檐山影剪影（强烈层次分离）
	var mid_layer: ParallaxLayer = ParallaxLayer.new()
	mid_layer.name = "MidSilhouetteLayer"
	mid_layer.motion_scale = Vector2(mid_scale, 0.16)
	mid_layer.motion_mirroring = Vector2(640.0, 0.0)
	pbg.add_child(mid_layer)

	var mid_sil: Node2D = _create_midground_silhouette_strip(640.0, ground_y)
	mid_layer.add_child(mid_sil)

	# 轻薄中景山岚横向雾带（使用 Polygon2D 纯 Node2D，绝不拦截任何鼠标点击！）
	var mist_band: Polygon2D = Polygon2D.new()
	mist_band.polygon = PackedVector2Array([
		Vector2(0.0, ground_y - 72.0),
		Vector2(640.0, ground_y - 72.0),
		Vector2(640.0, ground_y),
		Vector2(0.0, ground_y),
	])
	mist_band.color = Color(0.32, 0.42, 0.45, 0.14)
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
		fg_sp.modulate = Color(0.85, 0.90, 0.92, 0.46)
		fg_layer.add_child(fg_sp)

	# 避免未使用 room_width 告警
	if room_width < 0.0:
		push_warning("Invalid room width")


static func _create_midground_silhouette_strip(span_w: float, ground_y: float) -> Node2D:
	var holder: Node2D = Node2D.new()
	holder.name = "MidSilhouettes"

	# 错落竹林丛（复用真实提取的 bamboo_clump.png 压暗入青墨中景）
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
			sp.scale = Vector2(float(item[1]), float(item[1]))
			sp.modulate = Color(0.16, 0.23, 0.26, float(item[2]))
			holder.add_child(sp)

	# 古道石碑与远亭飞檐剪影（Polygon2D 极克制中景剪影，不抢主层焦点）
	var ridge: Polygon2D = Polygon2D.new()
	ridge.polygon = PackedVector2Array([
		Vector2(0, ground_y + 10),
		Vector2(0, ground_y - 34),
		Vector2(76, ground_y - 52),
		Vector2(154, ground_y - 38),
		Vector2(228, ground_y - 68),
		Vector2(292, ground_y - 44),
		Vector2(388, ground_y - 56),
		Vector2(472, ground_y - 36),
		Vector2(560, ground_y - 62),
		Vector2(span_w, ground_y - 34),
		Vector2(span_w, ground_y + 10),
	])
	ridge.color = Color(0.095, 0.135, 0.155, 0.44)
	holder.add_child(ridge)
	return holder


static func _build_main_ground_tiles(host: Node2D, room_width: float, ground_y: float, bridge_cliff_x: float = 0.0) -> void:
	var ground_node: Node2D = Node2D.new()
	ground_node.name = "MainStoneRoad"
	ground_node.z_index = 1
	host.add_child(ground_node)

	var top1: Texture2D = load(TEX_STONE_TOP_1) if ResourceLoader.exists(TEX_STONE_TOP_1) else null
	var top2: Texture2D = load(TEX_STONE_TOP_2) if ResourceLoader.exists(TEX_STONE_TOP_2) else null
	var brick: Texture2D = load(TEX_STONE_BRICK) if ResourceLoader.exists(TEX_STONE_BRICK) else null

	# 连续苔藓青石主路（若配置了断桥崖口 bridge_cliff_x，则在断口处戛然而止）
	var road_end: float = bridge_cliff_x if bridge_cliff_x > 0.0 else room_width
	var step_x: float = 30.0
	var count: int = int(ceil(road_end / step_x))
	for i in range(count):
		var tx: float = float(i) * step_x
		if tx >= road_end - 8.0 and bridge_cliff_x > 0.0:
			break
		if top1 != null:
			var sp: Sprite2D = Sprite2D.new()
			sp.texture = top1 if (i % 2 == 0 or top2 == null) else top2
			sp.centered = false
			sp.position = Vector2(tx, ground_y - 4.0)
			sp.modulate = Color(0.86, 0.90, 0.91, 1.0)
			ground_node.add_child(sp)
		if brick != null:
			var br: Sprite2D = Sprite2D.new()
			br.texture = brick
			br.centered = false
			br.position = Vector2(tx, ground_y + 28.0)
			br.modulate = Color(0.72, 0.78, 0.80, 1.0)
			ground_node.add_child(br)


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
		# 实心或高台青石露台（顶部苔藓石板 + 下方青石砖墩，立体厚重）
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
				sp.position = Vector2(lx, -5.0)
				sp.modulate = Color(0.88, 0.92, 0.92, 1.0)
				body.add_child(sp)
			# 若高台距地面较近或要求砌墩，补下方青石砖柱
			if not one_way and brick != null:
				var fill_y: float = 30.0
				while py + fill_y < ground_y + 4.0:
					var br: Sprite2D = Sprite2D.new()
					br.texture = brick
					br.centered = false
					br.position = Vector2(lx, fill_y)
					br.modulate = Color(0.70, 0.76, 0.79, 1.0)
					body.add_child(br)
					fill_y += 30.0
	else:
		# 竹木栈道：下方暗竹支柱（Polygon2D 纯 Node2D，绝不拦截鼠标点击）+ 真实竹排贴图
		var pillar_h: float = maxf(0.0, ground_y - py)
		if pillar_h > 8.0 and pillar_h < 145.0:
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
			var sp: Sprite2D = Sprite2D.new()
			sp.texture = plank
			sp.centered = false
			var lx: float = float(s) * seg_w
			var remain: float = pw - lx
			var scale_x: float = clampf(remain / float(plank.get_width()), 0.35, 1.0) if s == segs - 1 else (seg_w / float(plank.get_width()))
			sp.position = Vector2(lx, -3.0)
			sp.scale = Vector2(scale_x, 0.85)
			sp.modulate = Color(0.86, 0.90, 0.88, 1.0)
			body.add_child(sp)

	# 边缘垂苔装饰
	if has_moss and ResourceLoader.exists(TEX_HANGING_VINE):
		var vine_tex: Texture2D = load(TEX_HANGING_VINE)
		for vx in [10.0, pw - 34.0]:
			if vx < 0.0:
				continue
			var vine: Sprite2D = Sprite2D.new()
			vine.texture = vine_tex
			vine.centered = false
			vine.position = Vector2(vx, 7.0)
			vine.scale = Vector2(0.85, 0.85)
			vine.modulate = Color(0.82, 0.88, 0.84, 0.88)
			body.add_child(vine)


static func _build_prop(parent: Node2D, cfg: Dictionary, ground_y: float) -> void:
	var kind: String = str(cfg.get("kind", "bamboo"))
	var px: float = float(cfg.get("x", 180.0))
	var py: float = float(cfg.get("y", ground_y))

	if kind == "mountain_gate":
		var gate: Node2D = Node2D.new()
		gate.position = Vector2(px, py)
		var pillar_l: Polygon2D = Polygon2D.new()
		pillar_l.polygon = PackedVector2Array([Vector2(-24, 0), Vector2(-16, 0), Vector2(-17, -76), Vector2(-23, -76)])
		pillar_l.color = Color(0.14, 0.16, 0.18, 0.92)
		gate.add_child(pillar_l)
		var pillar_r: Polygon2D = Polygon2D.new()
		pillar_r.polygon = PackedVector2Array([Vector2(16, 0), Vector2(24, 0), Vector2(23, -70), Vector2(17, -70)])
		pillar_r.color = Color(0.14, 0.16, 0.18, 0.92)
		gate.add_child(pillar_r)
		var beam: Polygon2D = Polygon2D.new()
		beam.polygon = PackedVector2Array([Vector2(-32, -74), Vector2(30, -68), Vector2(28, -60), Vector2(-30, -66)])
		beam.color = Color(0.11, 0.13, 0.15, 0.95)
		gate.add_child(beam)
		parent.add_child(gate)
		return

	if kind == "stop_sign":
		# 背面被斜斩折断的「止步」木牌
		var sign_node: Node2D = Node2D.new()
		sign_node.position = Vector2(px, py)
		var stump: Polygon2D = Polygon2D.new()
		stump.polygon = PackedVector2Array([Vector2(-2, 0), Vector2(2, 0), Vector2(3, -14), Vector2(-3, -10)])
		stump.color = Color(0.18, 0.15, 0.12, 0.95)
		sign_node.add_child(stump)
		var fallen: Polygon2D = Polygon2D.new()
		fallen.polygon = PackedVector2Array([Vector2(4, -2), Vector2(22, -6), Vector2(24, -14), Vector2(6, -10)])
		fallen.color = Color(0.24, 0.20, 0.16, 0.95)
		sign_node.add_child(fallen)
		var slash_mark: Polygon2D = Polygon2D.new()
		slash_mark.polygon = PackedVector2Array([Vector2(7, -8), Vector2(20, -10), Vector2(20, -9), Vector2(7, -7)])
		slash_mark.color = Color(0.74, 0.24, 0.20, 0.72)
		sign_node.add_child(slash_mark)
		parent.add_child(sign_node)
		return

	if kind == "abandoned_sword":
		# 斜插于泥径中的旧铁弃剑
		var sw: Node2D = Node2D.new()
		sw.position = Vector2(px, py)
		var blade: Polygon2D = Polygon2D.new()
		blade.polygon = PackedVector2Array([Vector2(-1, 0), Vector2(2, 0), Vector2(9, -22), Vector2(6, -22)])
		blade.color = Color(0.56, 0.64, 0.68, 0.88)
		sw.add_child(blade)
		var guard: Polygon2D = Polygon2D.new()
		guard.polygon = PackedVector2Array([Vector2(2, -19), Vector2(13, -17), Vector2(12, -15), Vector2(1, -17)])
		guard.color = Color(0.28, 0.24, 0.18, 0.96)
		sw.add_child(guard)
		parent.add_child(sw)
		return

	if kind == "ruined_grand_gate":
		# 序章第 5 幕宏伟残破山门（暗黑巨柱 + 焚毁飞檐 + 暖金残火微光）
		var gg: Node2D = Node2D.new()
		gg.name = "RuinedGrandGate"
		gg.position = Vector2(px, py)
		gg.z_index = 0
		for sx in [-86.0, 70.0]:
			var p: Polygon2D = Polygon2D.new()
			p.polygon = PackedVector2Array([Vector2(sx, 0), Vector2(sx + 16, 0), Vector2(sx + 14, -152), Vector2(sx + 2, -152)])
			p.color = Color(0.09, 0.11, 0.13, 0.94)
			gg.add_child(p)
		var roof: Polygon2D = Polygon2D.new()
		roof.polygon = PackedVector2Array([
			Vector2(-112, -148), Vector2(112, -148), Vector2(96, -168),
			Vector2(18, -164), Vector2(-24, -172), Vector2(-96, -164),
		])
		roof.color = Color(0.07, 0.09, 0.11, 0.96)
		gg.add_child(roof)
		var door_void: Polygon2D = Polygon2D.new()
		door_void.name = "GateDoorPanels"
		door_void.polygon = PackedVector2Array([Vector2(-70, 0), Vector2(70, 0), Vector2(70, -142), Vector2(-70, -142)])
		door_void.color = Color(0.045, 0.055, 0.068, 0.88)
		gg.add_child(door_void)
		var ember: Polygon2D = Polygon2D.new()
		ember.polygon = PackedVector2Array([Vector2(-3, -142), Vector2(3, -142), Vector2(4, 0), Vector2(-4, 0)])
		ember.color = Color(0.84, 0.42, 0.20, 0.42)
		gg.add_child(ember)
		parent.add_child(gg)
		return

	if kind == "broken_bridge_void":
		# 断桥右侧彻底断裂入白茫茫空墨雾的悬空断崖
		var cliff: Node2D = Node2D.new()
		cliff.position = Vector2(px, py)
		cliff.z_index = 4
		var void_fog: Polygon2D = Polygon2D.new()
		void_fog.polygon = PackedVector2Array([
			Vector2(-6, -230),
			Vector2(180, -230),
			Vector2(180, 60),
			Vector2(-6, 60),
		])
		void_fog.color = Color(0.68, 0.74, 0.76, 0.44)
		cliff.add_child(void_fog)
		var void_core: Polygon2D = Polygon2D.new()
		void_core.polygon = PackedVector2Array([
			Vector2(18, -230),
			Vector2(180, -230),
			Vector2(180, 60),
			Vector2(18, 60),
		])
		void_core.color = Color(0.80, 0.84, 0.85, 0.58)
		cliff.add_child(void_core)
		var jagged: Polygon2D = Polygon2D.new()
		jagged.polygon = PackedVector2Array([
			Vector2(-18, -4),
			Vector2(4, -2),
			Vector2(-2, 12),
			Vector2(6, 26),
			Vector2(-10, 48),
			Vector2(-18, 48),
		])
		jagged.color = Color(0.11, 0.14, 0.16, 0.96)
		cliff.add_child(jagged)
		parent.add_child(cliff)
		return

	var path: String = TEX_BAMBOO_CLUMP if kind == "bamboo" else TEX_STONE_STELE
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	var sp: Sprite2D = Sprite2D.new()
	sp.texture = tex
	sp.centered = true
	sp.position = Vector2(px, py)
	if tex != null:
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	sp.modulate = Color(0.82, 0.88, 0.88, 0.90)
	parent.add_child(sp)


static func _build_point_light_lantern(parent: Node2D, cfg: Dictionary, ground_y: float) -> void:
	var lx: float = float(cfg.get("x", 360.0))
	var ly: float = float(cfg.get("y", ground_y))

	var holder: Node2D = Node2D.new()
	holder.name = "StoneLantern_%d" % int(lx)
	holder.position = Vector2(lx, ly)
	parent.add_child(holder)

	if ResourceLoader.exists(TEX_STONE_LANTERN):
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = load(TEX_STONE_LANTERN)
		sp.centered = true
		sp.offset = Vector2(0.0, -24.0)
		sp.modulate = Color(0.90, 0.92, 0.90, 1.0)
		holder.add_child(sp)

	# 真实 Godot PointLight2D 局部暖光源（照亮周围石砖、竹台与角色）
	var light_tex: ImageTexture = _get_light_texture()
	var pt_light: PointLight2D = PointLight2D.new()
	pt_light.position = Vector2(0.0, -34.0)
	pt_light.texture = light_tex
	pt_light.texture_scale = 1.25
	pt_light.color = Color(1.0, 0.78, 0.44, 1.0)
	pt_light.energy = 0.72
	holder.add_child(pt_light)

	# 柔和灯芯辉光（Additive 混合，平滑无方框）
	var halo: Sprite2D = Sprite2D.new()
	halo.position = Vector2(0.0, -34.0)
	halo.texture = light_tex
	halo.scale = Vector2(0.58, 0.58)
	var mat: CanvasItemMaterial = CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	halo.material = mat
	halo.modulate = Color(1.0, 0.80, 0.46, 0.36)
	holder.add_child(halo)


static func _get_light_texture() -> ImageTexture:
	if _cached_light_tex != null:
		return _cached_light_tex
	var size_px: int = 128
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var alpha: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.15)
			img.set_pixel(x, y, Color(1.0, 0.88, 0.65, alpha))
	_cached_light_tex = ImageTexture.create_from_image(img)
	return _cached_light_tex
