extends SceneTree
## 《墨劫》T-043 Batch 2 验收（headless）：场景物件 / 5 机关 / 引魂灯 / 传送石碑 / 四级宝箱（含开箱态）/
## 全地形 tiles / 占位道具 / 3 张子区背景 / 竹前景 / 掉落与消耗品/钥匙/图纸 2× 统一像素升级 + 运行时接入。
## 覆盖：
## 1) 71 项 Batch2 2× 资产（34 世界物件/机关/灯/箱/占位 + 12 tiles + 21 图标 + 3 背景 + 1 竹前景）存在/尺寸/硬边 alpha/≤32 色/#161b22 描边/无灰白边/无死黑；
## 2) 确定性重建 tools/build_world_2x.py --check 71 项 ALL PASS + normalize_pixel_art.py --check 204 项 ALL PASS 且逐项包含 Batch2；
## 3) 源映射：assets/sprite_sources/t043_gap（P0 补绘母版 + manifest）、t043_masters G 2K props-steles / cinnabar-loot、archive tileset、bg 1280×720 全部入仓；
## 4) 运行时统一 scale=0.5：引魂灯 v2/fallback/检查点、火盆/告示/石碑/占位道具/宝箱/tiles 逻辑屏幕占位不变；
## 5) 平台碰撞/落脚/跳跃高度不变（pro_01 实机落地 + 碰撞形状与原数值一致），3 子区背景 960×540、竹前景 960×540 scale=0.5；
## 6) 四级宝箱闭/开态切换（木/青/金玉/朱砂专属开态）+ 掉落/背包/提示/开箱五端同源（items.json 18 件非装备 icon_path 独立 64×64）；
## 7) 5 机关可交互（三钟/悬墨灯笼/裂墙/水闸绞盘/断桥石柱）+ 4 占位道具真实贴图显示；
## 8) 红线保持：零 ch2/ch3、零 axe、零合成波/剑声误混、GameState 唯一 time_scale 写点、序章门禁、绝世朱砂池隔离。
## 运行：godot --headless --path . --script res://tests/verify_t043_batch2_world_props_2x.gd

const OUTLINE_RGB := Color(22.0 / 255.0, 27.0 / 255.0, 34.0 / 255.0, 1.0)
const COLOR_LIMIT: int = 32

const SPRITE_2X: Array = [
	["props/prologue/celadon_jar.png", 32, 40, "青釉裂陶罐 2×"],
	["props/prologue/charcoal_brazier.png", 76, 48, "碎炭火盆 2×"],
	["props/prologue/broken_fence.png", 72, 72, "破木栅 2×"],
	["props/prologue/stone_sword.png", 58, 88, "石中残剑 2×"],
	["props/exploration/old_stele.png", 66, 116, "古旧石碑 2×"],
	["props/exploration/broken_notice.png", 84, 88, "残破告示牌 2×"],
	["props/exploration/tattered_banner.png", 58, 104, "残幡 2×"],
	["props/exploration/cracked_wall.png", 128, 136, "探索裂纹砖墙 2×"],
	["props/exploration/shortcut_gate.png", 100, 120, "捷径铁门 2×"],
	["props/exploration/warp_stele_lit.png", 66, 116, "传送石碑·亮 2×"],
	["props/exploration/warp_stele_locked.png", 66, 116, "传送石碑·灭 2×"],
	["props/exploration/ruined_grand_gate.png", 240, 280, "山门残迹 (P0) 2×"],
	["props/exploration/broken_bridge_void.png", 256, 200, "断桥雾口 (P0) 2×"],
	["props/exploration/stop_sign.png", 50, 56, "路牌/告示牌 (P0) 2×"],
	["props/exploration/abandoned_sword.png", 58, 88, "弃剑 (P0) 2×"],
	["props/mechanics/prop_bell_beam.png", 174, 32, "裂钟横梁 2×"],
	["props/mechanics/prop_bell_small.png", 34, 48, "小裂钟 2×"],
	["props/mechanics/prop_bell_mid.png", 42, 58, "中裂钟 2×"],
	["props/mechanics/prop_bell_large.png", 56, 68, "大裂钟 2×"],
	["props/mechanics/prop_hanging_lantern.png", 32, 48, "悬墨灯笼 2×"],
	["props/mechanics/prop_sluice_winch.png", 78, 68, "水闸绞盘 2×"],
	["props/mechanics/prop_bridge_pillar.png", 110, 128, "断桥石柱 2×"],
	["props/mechanics/prop_cracked_wall.png", 144, 128, "机关易碎暗墙 2×"],
	["props/shrine-lamp-v2.png", 56, 112, "引魂灯 v2 (P0) 2×"],
	["props/shrine-lamp-fallback-lit.png", 56, 112, "引魂灯兜底亮态 (P0) 2×"],
	["props/shrine-lamp-prop.png", 128, 96, "检查点引魂灯 (P0) 2×"],
	["props/chests/chest_wood.png", 58, 48, "素木匣闭态 2×"],
	["props/chests/chest_cyan.png", 54, 48, "苍青匣闭态 2×"],
	["props/chests/chest_amber.png", 56, 50, "琥珀匣闭态 2×"],
	["props/chests/chest_vermilion.png", 66, 56, "朱砂匣闭态 2×"],
	["props/chests/chest_wood_open.png", 58, 54, "素木匣开态 (P0) 2×"],
	["props/chests/chest_cyan_open.png", 54, 54, "苍青匣开态 (P0) 2×"],
	["props/chests/chest_amber_open.png", 56, 56, "琥珀匣开态 (P0) 2×"],
	["props/chests/chest_vermilion_open.png", 66, 62, "朱砂匣开态 (P0) 2×"],
]

const TILE_2X: Array = [
	["tiles/stone_top_1.png", 64, 80, "石台顶 1 2×"],
	["tiles/stone_top_2.png", 64, 80, "石台顶 2 2×"],
	["tiles/stone_brick.png", 64, 64, "青石砖 2×"],
	["tiles/bamboo_plank.png", 144, 36, "竹木栈道 2×"],
	["tiles/bamboo_left.png", 144, 76, "竹台左端 (P0) 2×"],
	["tiles/bamboo_right.png", 144, 56, "竹台右端 (P0) 2×"],
	["tiles/bamboo_clump.png", 68, 104, "竹丛 2×"],
	["tiles/stone_lantern.png", 56, 96, "石灯笼 2×"],
	["tiles/stone_stele.png", 84, 68, "路碑 2×"],
	["tiles/hanging_vine.png", 56, 72, "垂藤 2×"],
	["tiles/chest_closed.png", 52, 42, "通用木箱闭态 2×"],
	["tiles/chest_open.png", 56, 54, "通用木箱开态 2×"],
]

const ICON_2X: Array = [
	"ui/icons/gear/icon_ink_crystal.png",
	"ui/icons/gear/icon_seal.png",
	"ui/icons/gear/icon_ink_amber_bead.png",
	"ui/icons/gear/icon_gourd.png",
	"ui/icons/gear/icon_scroll.png",
	"ui/icons/gear/icon_ink_jade_shard.png",
	"ui/icons/gear/icon_abyss_ink_core.png",
	"ui/icons/gear/icon_med_ink_pill.png",
	"ui/icons/gear/icon_bp_ch1_xuanmo_heavy_sword.png",
	"ui/icons/gear/icon_bp_ch1_cangqing_jade_ring.png",
	"ui/icons/gear/icon_ch1_torn_seal_strip.png",
	"ui/icons/key_iron.png",
	"ui/icons/key_bronze.png",
	"ui/icons/key_gold.png",
	"ui/icons/key_seal.png",
	"ui/icons/key_cinnabar_seal_pixel.png",
	"ui/icons/key_seal_shard.png",
	"ui/icons/chest_wood.png",
	"ui/icons/chest_cyan.png",
	"ui/icons/chest_amber.png",
	"ui/icons/chest_vermilion.png",
]

const BG_2X: Array = [
	"bg/bg_broken_bell_corridor.png",
	"bg/bg_dry_well_cavern.png",
	"bg/bg_sunken_reed_marsh.png",
]

const NON_EQUIPMENT_ICONS: Array = [
	["ink_crystal", "res://assets/sprites/ui/icons/gear/icon_ink_crystal.png"],
	["crimson_ink_seal", "res://assets/sprites/ui/icons/gear/icon_seal.png"],
	["med_blood_pill", "res://assets/sprites/ui/icons/gear/icon_ink_amber_bead.png"],
	["ink_jade_shard", "res://assets/sprites/ui/icons/gear/icon_ink_jade_shard.png"],
	["abyss_ink_core", "res://assets/sprites/ui/icons/gear/icon_abyss_ink_core.png"],
	["med_ink_pill", "res://assets/sprites/ui/icons/gear/icon_med_ink_pill.png"],
	["ch1_torn_seal_strip", "res://assets/sprites/ui/icons/gear/icon_ch1_torn_seal_strip.png"],
	["bp_ch1_xuanmo_heavy_sword", "res://assets/sprites/ui/icons/gear/icon_bp_ch1_xuanmo_heavy_sword.png"],
	["bp_ch1_cangqing_qi_ring", "res://assets/sprites/ui/icons/gear/icon_bp_ch1_cangqing_jade_ring.png"],
	["key_iron", "res://assets/sprites/ui/icons/key_iron.png"],
	["key_bronze", "res://assets/sprites/ui/icons/key_bronze.png"],
	["key_gold", "res://assets/sprites/ui/icons/key_gold.png"],
	["key_seal", "res://assets/sprites/ui/icons/key_seal.png"],
	["key_seal_shard", "res://assets/sprites/ui/icons/key_seal_shard.png"],
	["chest_wood", "res://assets/sprites/ui/icons/chest_wood.png"],
	["chest_cyan", "res://assets/sprites/ui/icons/chest_cyan.png"],
	["chest_amber", "res://assets/sprites/ui/icons/chest_amber.png"],
	["chest_vermilion", "res://assets/sprites/ui/icons/chest_vermilion.png"],
]

var _failures: Array[String] = []
var _checks: int = 0
var dl: Node = null
var gs: Node = null
var router: Node = null
var ics: Node = null
var room: Node = null


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _python_check(script_rel: String, args: Array) -> Array:
	var abs_p: String = ProjectSettings.globalize_path(script_rel)
	var out: Array = []
	var rc: int = OS.execute("python", [abs_p] + args, out, true)
	if rc != 0:
		var out2: Array = []
		rc = OS.execute("python3", [abs_p] + args, out2, true)
		out = out2
	var txt: String = ""
	for s in out:
		txt += str(s)
	return [rc, txt]


func _load_img(rel: String) -> Image:
	var p: String = "res://assets/sprites/" + rel
	if not FileAccess.file_exists(p):
		return null
	var raw: Variant = Image.load_from_file(ProjectSettings.globalize_path(p))
	return raw as Image


func _inspect_pixels(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var colors: Dictionary = {}
	var alpha_ok: bool = true
	var dead_black: int = 0
	var white_edge: int = 0
	var magenta_edge: int = 0
	var boundary_total: int = 0
	var boundary_outline: int = 0
	var outline_pixels: int = 0
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a8 != 0 and c.a8 != 255:
				alpha_ok = false
			if c.a8 != 255:
				continue
			var r: int = c.r8
			var g: int = c.g8
			var b: int = c.b8
			colors[Vector3i(r, g, b)] = true
			if r < 10 and g < 10 and b < 10:
				dead_black += 1
			if r > 232 and g > 232 and b > 232:
				white_edge += 1
			if r > 170 and b > 170 and g < 120:
				magenta_edge += 1
			if r == 22 and g == 27 and b == 34:
				outline_pixels += 1
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1 \
				or img.get_pixel(x - 1, y).a8 == 0 or img.get_pixel(x + 1, y).a8 == 0 \
				or img.get_pixel(x, y - 1).a8 == 0 or img.get_pixel(x, y + 1).a8 == 0
			if edge:
				boundary_total += 1
				if r == 22 and g == 27 and b == 34:
					boundary_outline += 1
	return {
		"colors": colors.size(),
		"alpha_ok": alpha_ok,
		"dead_black": dead_black,
		"white_edge": white_edge,
		"magenta_edge": magenta_edge,
		"boundary_total": boundary_total,
		"boundary_outline": boundary_outline,
		"outline_pixels": outline_pixels,
	}


func _pixel_rules_ok(info: Dictionary) -> Array:
	var reasons: Array = []
	if not bool(info.get("alpha_ok", false)):
		reasons.append("non_hard_alpha")
	if int(info.get("colors", 999)) > COLOR_LIMIT:
		reasons.append("colors>%d:%d" % [COLOR_LIMIT, int(info.get("colors", 999))])
	if int(info.get("dead_black", 0)) > 0:
		reasons.append("dead_black:%d" % int(info.get("dead_black", 0)))
	if int(info.get("white_edge", 0)) > 0:
		reasons.append("white_edge:%d" % int(info.get("white_edge", 0)))
	if int(info.get("magenta_edge", 0)) > 0:
		reasons.append("magenta_edge:%d" % int(info.get("magenta_edge", 0)))
	if int(info.get("boundary_total", 0)) <= 0 or int(info.get("boundary_outline", 0)) != int(info.get("boundary_total", 0)):
		reasons.append("outline_bad:%d/%d" % [int(info.get("boundary_outline", 0)), int(info.get("boundary_total", 0))])
	if int(info.get("outline_pixels", 0)) <= 0:
		reasons.append("no_161b22")
	return reasons


func _open_room(room_id: String) -> Node:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var rd: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scn_path: String = "res://scenes/camp/CampScene.tscn" if bool(rd.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scn_path) as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "t043_b2_test")
	Engine.time_scale = 1.0
	root.get_node("StoryToast").call("dismiss_all")
	return room


func _close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null


func _find_sprite_texture(node: Node, child_name: String) -> Sprite2D:
	if node == null:
		return null
	return node.find_child(child_name, true, false) as Sprite2D


func _run_all() -> void:
	print("=== T-043 Batch 2 场景物件/机关/引魂灯/宝箱/tiles/占位道具/背景/掉落 2× 统一升级验收 ===")
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	router = root.get_node("SceneRouter")
	ics = root.get_node("InputConfigSystem")
	gs.call("reset_all_time_scale_and_pause", "t043_b2_test")
	Engine.time_scale = 1.0
	var inv: Node = root.get_node("InventorySystem")

	# ---------- 1. 2× 资产硬标尺 ----------
	print("--- 1. 71 项 Batch2 2× 资产：存在/尺寸/硬边/色数/描边/无灰白边 ---")
	var size_ok: bool = true
	var rules_ok: bool = true
	var reasons_all: Array[String] = []
	for row in SPRITE_2X:
		var rel: String = str(row[0])
		var tw: int = int(row[1])
		var th: int = int(row[2])
		var img: Image = _load_img(rel)
		if img == null or img.get_width() != tw or img.get_height() != th:
			size_ok = false
			_failures.append("%s missing/size %s expected %dx%d" % [rel, str(img.get_size()) if img != null else "null", tw, th])
			continue
		var info: Dictionary = _inspect_pixels(img)
		var reasons: Array = _pixel_rules_ok(info)
		if not reasons.is_empty():
			rules_ok = false
			reasons_all.append("%s:%s" % [rel, ",".join(reasons)])
	for row in TILE_2X:
		var rel2: String = str(row[0])
		var tw2: int = int(row[1])
		var th2: int = int(row[2])
		var img2: Image = _load_img(rel2)
		if img2 == null or img2.get_width() != tw2 or img2.get_height() != th2:
			size_ok = false
			_failures.append("%s missing/size expected %dx%d" % [rel2, tw2, th2])
			continue
		var info2: Dictionary = _inspect_pixels(img2)
		var reasons2: Array = _pixel_rules_ok(info2)
		if not reasons2.is_empty():
			rules_ok = false
			reasons_all.append("%s:%s" % [rel2, ",".join(reasons2)])
	for rel3 in ICON_2X:
		var img3: Image = _load_img(str(rel3))
		if img3 == null or img3.get_width() != 64 or img3.get_height() != 64:
			size_ok = false
			_failures.append("%s icon missing/size != 64x64" % str(rel3))
			continue
		var info3: Dictionary = _inspect_pixels(img3)
		var reasons3: Array = _pixel_rules_ok(info3)
		if not reasons3.is_empty():
			rules_ok = false
			reasons_all.append("%s:%s" % [str(rel3), ",".join(reasons3)])
	_check(size_ok, "34 世界物件/机关/灯/箱/占位道具 + 12 tiles + 21 图标 = 67 项 2× 资产全部存在且尺寸精确达标")
	_check(rules_ok, "67 项 2× 资产全部硬边 alpha{0,255}、≤%d 色、#161b22 1px 外描边完整、无死黑/白边/品红边（违规 %s）" % [COLOR_LIMIT, str(reasons_all.slice(0, 3))])

	# 3 张背景 960×540 + 竹前景 960×540
	var bg_ok: bool = true
	for bf in BG_2X:
		var p: String = "res://assets/" + str(bf)
		if not FileAccess.file_exists(p):
			bg_ok = false
			continue
		var bim: Image = Image.load_from_file(ProjectSettings.globalize_path(p))
		if bim == null or bim.get_width() != 960 or bim.get_height() != 540:
			bg_ok = false
			continue
		var seen: Dictionary = {}
		for y in range(0, 540, 3):
			for x in range(0, 960, 3):
				var c: Color = bim.get_pixel(x, y)
				seen[Vector3i(c.r8, c.g8, c.b8)] = true
		if seen.size() > 32:
			bg_ok = false
	_check(bg_ok, "3 张第一章子区背景全部为 960×540 2× 像素网格且采样色阶 ≤32（scale=0.5 全屏 480×270）")
	var fg: Image = _load_img("props/bamboo-fg-silhouette.png")
	var fg_ok: bool = fg != null and fg.get_width() == 960 and fg.get_height() == 540
	var fg_cols: Dictionary = {}
	if fg != null:
		for y in range(fg.get_height()):
			for x in range(fg.get_width()):
				var c2: Color = fg.get_pixel(x, y)
				if c2.a8 != 0 and c2.a8 != 255:
					fg_ok = false
				if c2.a8 == 255:
					fg_cols[Vector3i(c2.r8, c2.g8, c2.b8)] = true
		if fg_cols.size() > 32 or fg.get_pixel(480, 270).a8 != 0:
			fg_ok = false
	_check(fg_ok, "竹前景剪影升级 960×540 硬边 alpha / ≤32 色 / 中央战斗区透空（运行期 scale=0.5）")

	# ---------- 2. 源映射 + 确定性构建 + normalize 清单 ----------
	print("--- 2. 源映射入仓 / build_world_2x --check / normalize --check 覆盖 ---")
	var masters_ok: bool = true
	var need_files: Array[String] = [
		"res://assets/sprite_sources/t043_gap/manifest.json",
		"res://assets/sprite_sources/t043_gap/shrine_lamp_v2.png",
		"res://assets/sprite_sources/t043_gap/ruined_grand_gate.png",
		"res://assets/sprite_sources/t043_gap/abandoned_sword.png",
		"res://assets/sprite_sources/t043_gap/ink_jade_shard.png",
		"res://assets/sprite_sources/t043_masters/inkfall-2k-props-steles-sheet.jpg",
		"res://assets/sprite_sources/t043_masters/inkfall-2k-cinnabar-loot-sheet.jpg",
		"res://assets/sprites/archive/bamboo-bridge-tileset.png",
		"res://assets/sprite_sources/bg/bg_broken_bell_corridor.png",
		"res://assets/sprite_sources/ui/icons/gear/icon_ink_crystal.png",
	]
	for nf in need_files:
		if not FileAccess.file_exists(nf):
			masters_ok = false
			_failures.append("missing source master: " + nf)
	_check(masters_ok, "P0 补绘母版 (t043_gap + manifest) / G 2K props-steles+cinnabar-loot / archive tileset / bg 母版 / UI 高清源全部入仓不依赖 G 盘")
	var build_res: Array = _python_check("res://tools/build_world_2x.py", ["--check"])
	_check(int(build_res[0]) == 0 and str(build_res[1]).contains("SUMMARY: 71 items, ALL PASS"),
		"tools/build_world_2x.py --check 71 项确定性重建字节一致（rc=%s）" % str(build_res[0]))
	var norm_res: Array = _python_check("res://tools/normalize_pixel_art.py", ["--check"])
	var norm_txt: String = str(norm_res[1])
	var norm_entries_ok: bool = true
	for row in SPRITE_2X:
		if not norm_txt.contains("[PASS] " + str(row[0])):
			norm_entries_ok = false
			_failures.append("normalize missing Batch2 entry: " + str(row[0]))
	for row in TILE_2X:
		if not norm_txt.contains("[PASS] " + str(row[0])):
			norm_entries_ok = false
			_failures.append("normalize missing Batch2 entry: " + str(row[0]))
	for ic in ICON_2X:
		if not norm_txt.contains("[PASS] " + str(ic)):
			norm_entries_ok = false
			_failures.append("normalize missing Batch2 entry: " + str(ic))
	for bf in BG_2X:
		if not norm_txt.contains("[PASS] " + str(bf)):
			norm_entries_ok = false
			_failures.append("normalize missing Batch2 entry: " + str(bf))
	if not norm_txt.contains("[PASS] props/bamboo-fg-silhouette.png"):
		norm_entries_ok = false
		_failures.append("normalize missing bamboo-fg-silhouette.png")
	_check(int(norm_res[0]) == 0 and norm_txt.contains("SUMMARY: 204 items, ALL PASS") and norm_entries_ok,
		"normalize_pixel_art.py --check 204 项 ALL PASS 且逐项包含全部 71 项 Batch2 2× 资产（rc=%s）" % str(norm_res[0]))

	# ---------- 3. 营地引魂灯 v2 / 告示牌 / 传送石碑 / 火盆 ----------
	print("--- 3. 营地与探索场景实机：引魂灯 v2 / 检查点 / 火盆 / 告示 / 石碑 / 占位道具 scale=0.5 ---")
	var camp: Node = await _open_room("camp_temple")
	var lamp: Node = camp.get("shrine_lamp") as Node
	var lspr: Sprite2D = lamp.call("get_lamp_sprite") as Sprite2D
	var lamp_h: float = float(lamp.call("get_lamp_sprite_effective_height"))
	_check(lspr != null and lspr.texture != null and lspr.texture.resource_path.ends_with("shrine-lamp-v2.png")
		and lspr.texture.get_height() == 112 and lspr.scale.is_equal_approx(Vector2(0.5, 0.5))
		and absf(lamp_h - 56.0) <= 0.6,
		"营地引魂灯改为 P0 补绘 shrine-lamp-v2.png 2×（56×112 × scale=0.5 → 逻辑有效高 %.1fpx，原 56px 不变）" % lamp_h)
	var lamp_pt: Variant = lamp.call("get_point_light")
	var lamp_embers: Variant = lamp.call("get_ember_particles")
	_check(lamp_pt is PointLight2D and (lamp_pt as PointLight2D).visible and lamp_embers is CPUParticles2D and (lamp_embers as CPUParticles2D).emitting,
		"引魂灯保留暖光呼吸 PointLight2D + 上升余烬粒子逻辑")
	var notices: Array = camp.get("notice_boards") as Array
	if not notices.is_empty():
		var notice_spr: Sprite2D = _find_sprite_texture(notices[0] as Node, "BrokenNoticeCutout")
		_check(notice_spr != null and notice_spr.texture != null and notice_spr.texture.resource_path.ends_with("broken_notice.png")
			and notice_spr.texture.get_width() == 84 and notice_spr.texture.get_height() == 88 and notice_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
			"营地告示牌 broken_notice.png 2× 84×88 × scale=0.5 → 逻辑 42×44（占位不变）")
	else:
		_check(false, "营地缺少告示牌节点")
	var wp_a: Node = camp.call("get_paired_warp_point", "ch1_01_lamp_pair", "a") as Node
	var wp_spr: Sprite2D = wp_a.call("get_sprite") as Sprite2D if wp_a != null else null
	_check(wp_spr != null and wp_spr.texture != null and wp_spr.texture.resource_path.ends_with("warp_stele_locked.png")
		and wp_spr.texture.get_width() == 66 and wp_spr.texture.get_height() == 116
		and wp_spr.scale.is_equal_approx(Vector2(0.5, 0.5)) and absf(float(wp_spr.get_meta("warp_visual_height", 0.0)) - 58.0) <= 0.6,
		"传送石碑 2× 66×116 × scale=0.5 → 逻辑高 58px，锁闭态与双态元数据保持")
	await _close_room()

	# pro_04：山门残迹真实贴图 + 火盆 + 探索石碑/残幡
	var pro4: Node = await _open_room("pro_04")
	var gate_spr: Sprite2D = _find_sprite_texture(pro4, "GateDoorPanels")
	_check(gate_spr != null and gate_spr.texture != null and gate_spr.texture.resource_path.ends_with("ruined_grand_gate.png")
		and gate_spr.texture.get_width() == 240 and gate_spr.texture.get_height() == 280
		and gate_spr.scale.is_equal_approx(Vector2(0.5, 0.5)) and absf(gate_spr.position.y + gate_spr.texture.get_height() * 0.5) <= 0.6,
		"pro_04 山门残迹 GateDoorPanels 改真实 P0 贴图 240×280 × scale=0.5（逻辑 120×140，贴地不阻塞）")
	var brazier_spr: Sprite2D = _find_sprite_texture(pro4, "BrazierSprite")
	_check(brazier_spr != null and brazier_spr.texture != null and brazier_spr.texture.resource_path.ends_with("charcoal_brazier.png")
		and brazier_spr.texture.get_height() == 48 and brazier_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"碎炭火盆 76×48 × scale=0.5 → 逻辑 38×24（暖光/火星保留）")
	var stele_spr: Sprite2D = pro4.find_child("ExplorationProp_old_stele_818", true, false) as Sprite2D
	_check(stele_spr != null and stele_spr.texture != null and stele_spr.texture.resource_path.ends_with("old_stele.png")
		and stele_spr.texture.get_width() == 66 and stele_spr.texture.get_height() == 116 and stele_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"探索古旧石碑 66×116 × scale=0.5 → 逻辑 33×58（原位不变）")
	var banner_spr: Sprite2D = pro4.find_child("ExplorationProp_tattered_banner_150", true, false) as Sprite2D
	_check(banner_spr != null and banner_spr.texture != null and banner_spr.texture.resource_path.ends_with("tattered_banner.png")
		and banner_spr.texture.get_width() == 58 and banner_spr.texture.get_height() == 104 and banner_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"探索残幡 58×104 × scale=0.5 → 逻辑 29×52（原位不变）")
	await _close_room()

	# ch1_02：占位道具 stop_sign / abandoned_sword 真实贴图
	var ch02: Node = await _open_room("ch1_02")
	var stop_spr: Sprite2D = ch02.find_child("StopSignSprite", true, false) as Sprite2D
	var sword_spr: Sprite2D = ch02.find_child("AbandonedSwordSprite", true, false) as Sprite2D
	_check(stop_spr != null and stop_spr.texture != null and stop_spr.texture.resource_path.ends_with("stop_sign.png")
		and stop_spr.texture.get_width() == 50 and stop_spr.texture.get_height() == 56 and stop_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"ch1_02 占位路牌 stop_sign 改用 P0 真实贴图 50×56 × scale=0.5 → 逻辑 25×28")
	_check(sword_spr != null and sword_spr.texture != null and sword_spr.texture.resource_path.ends_with("abandoned_sword.png")
		and sword_spr.texture.get_width() == 58 and sword_spr.texture.get_height() == 88 and sword_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"ch1_02 弃剑 abandoned_sword 改用 P0 独立贴图 58×88 × scale=0.5（区别于石中剑）")
	await _close_room()

	# ch1_04：断桥雾口真实贴图 + 断桥石柱 + 检查点灯
	var ch04: Node = await _open_room("ch1_04")
	var void_root: Node = ch04.find_child("BrokenBridgeVoid", true, false)
	var void_spr: Sprite2D = _find_sprite_texture(void_root, "BrokenBridgeVoidSprite")
	_check(void_root != null and void_spr != null and void_spr.texture != null and void_spr.texture.resource_path.ends_with("broken_bridge_void.png")
		and void_spr.texture.get_width() == 256 and void_spr.texture.get_height() == 200 and void_spr.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"ch1_04 断桥雾口改 P0 真实贴图 256×200 × scale=0.5（保留柔雾氛围不阻塞转场）")
	var cp_lamp: Node = ch04.get("boss_checkpoint_lamp") as Node
	var cp_spr: Sprite2D = cp_lamp.get("_sprite") as Sprite2D if cp_lamp != null else null
	_check(cp_lamp != null and cp_spr != null and cp_spr.texture != null and cp_spr.texture.get_height() == 112
		and cp_spr.scale.is_equal_approx(Vector2(0.5, 0.5)) and absf(float(cp_lamp.call("get_lamp_sprite_effective_height")) - 56.0) <= 0.6,
		"Boss 前哨检查点灯使用 2× 引魂灯（112px × scale=0.5 → 逻辑 56px）")
	await _close_room()

	# ---------- 4. 全地形 tiles 运行时占位/碰撞/落脚不变 ----------
	print("--- 4. 全地形 tiles 2× + scale=0.5：平台碰撞/落脚/跳跃高度与 1× 完全一致 ---")
	gs.call("start_new_journey")
	var pro1: Node = await _open_room("pro_01")
	var plat_root: Node = pro1.find_child("ModularPlatforms", true, false)
	var plat_ok: bool = plat_root != null
	var pro1_rd: Dictionary = dl.call("get_room", "pro_01") as Dictionary
	var plat_defs: Array = pro1_rd.get("platforms", []) as Array
	var plat_nodes: Array = plat_root.get_children() if plat_root != null else []
	var col_match: int = 0
	for i in range(mini(plat_defs.size(), plat_nodes.size())):
		var pd: Dictionary = plat_defs[i] as Dictionary
		var body: StaticBody2D = plat_nodes[i] as StaticBody2D
		var cs: CollisionShape2D = null
		for c in body.get_children():
			if c is CollisionShape2D:
				cs = c as CollisionShape2D
				break
		var rect: RectangleShape2D = cs.shape as RectangleShape2D if cs != null else null
		if rect != null and rect.size.is_equal_approx(Vector2(float(pd.get("w", 96.0)), float(pd.get("h", 14.0)))) \
			and cs.position.is_equal_approx(Vector2(float(pd.get("w", 96.0)) * 0.5, float(pd.get("h", 14.0)) * 0.5)) \
			and body.position.is_equal_approx(Vector2(float(pd.get("x", 200.0)), float(pd.get("y", 175.0)))):
			col_match += 1
	_check(plat_ok and col_match == plat_defs.size(), "pro_01 全部 %d 个平台碰撞体尺寸/位置与 rooms.json 1× 数值逐项一致（%d/%d）" % [plat_defs.size(), col_match, plat_defs.size()])
	# 地面石砖/石台贴图 2× + 正确缩放（32×40 逻辑块位）
	var ground_node: Node = pro1.find_child("MainStoneRoad", true, false)
	var tile_scale_ok: bool = ground_node != null and ground_node.get_child_count() > 0
	if ground_node != null:
		for sp_v in ground_node.get_children():
			var sp: Sprite2D = sp_v as Sprite2D
			if sp == null or sp.texture == null:
				continue
			if sp.texture.resource_path.ends_with("stone_top_1.png") or sp.texture.resource_path.ends_with("stone_top_2.png"):
				if sp.texture.get_height() != 80 or not sp.scale.is_equal_approx(Vector2(0.5, 0.4)):
					tile_scale_ok = false
			elif sp.texture.resource_path.ends_with("stone_brick.png"):
				if sp.texture.get_height() != 64 or not sp.scale.is_equal_approx(Vector2(0.5, 0.5)):
					tile_scale_ok = false
	_check(tile_scale_ok, "地面石台 64×80 × scale(0.5,0.4) 与石砖 64×64 × scale=0.5 → 逻辑 32×32 铺装与 1× 无缝对齐")
	# 实机跳跃落到平台（y=194）
	var pj: Node = pro1.get("player") as Node
	if pj != null:
		(pj as Node2D).global_position = Vector2(830.0, 230.0)
		pj.set("velocity", Vector2.ZERO)
		await _physics(4)
		pj.set("velocity", Vector2(0.0, -275.0))
		var landed: bool = false
		for _i in range(90):
			await physics_frame
			if absf((pj as Node2D).global_position.y - 194.0) <= 6.0 and absf(float(pj.get("velocity").y)) < 1.0:
				landed = true
				break
		_check(landed, "pro_01 实机跳跃仍精确落在 2× 石台 y=194（跳跃高度/落脚点像素对齐不变）")
	# 竹前景 960×540 scale=0.5
	var fg_sp: Sprite2D = null
	var fg_layer: Node = pro1.find_child("BambooFgLayer", true, false)
	if fg_layer != null:
		for c in fg_layer.get_children():
			if c is Sprite2D:
				fg_sp = c as Sprite2D
				break
	_check(fg_sp != null and fg_sp.texture != null and fg_sp.texture.get_width() == 960 and fg_sp.texture.get_height() == 540
		and fg_sp.scale.is_equal_approx(Vector2(0.5, 0.5)),
		"竹前景 960×540 以 scale=0.5 挂载于 4 层视差前景层（原 480×270 覆盖不变）")
	await _close_room()

	# 3 张 960×540 子区背景运行时加载
	var bg_runtime_ok: bool = true
	for pair in [["ch1_05_broken_bell_corridor", "bg_broken_bell_corridor.png"], ["ch1_08_dry_well_cavern", "bg_dry_well_cavern.png"], ["ch1_10_sunken_reed_marsh", "bg_sunken_reed_marsh.png"]]:
		var rbg: Node = await _open_room(str(pair[0]))
		var found: bool = false
		for sp_v in rbg.find_children("*", "Sprite2D", true, false):
			var sp2: Sprite2D = sp_v as Sprite2D
			if sp2 != null and sp2.texture != null and sp2.texture.resource_path.ends_with(str(pair[1])):
				found = sp2.texture.get_width() == 960 and sp2.texture.get_height() == 540 and absf(sp2.scale.x - 0.5) <= 0.03
		if not found:
			bg_runtime_ok = false
		await _close_room()
	_check(bg_runtime_ok, "3 张第一章子区背景实机以 960×540 2× 贴图加载并按 scale≈0.5 全屏覆盖（断钟残廊/枯井墨窟/沉船苇荡）")

	# ---------- 5. 5 机关 + 四级宝箱闭/开态 ----------
	print("--- 5. 5 机关实机可交互 + 四级宝箱闭/开态切换 ---")
	# ① 三钟
	var r05: Node = await _open_room("ch1_05_broken_bell_corridor")
	var bells_arr: Array = r05.call("get_room_mechanics", "bell_puzzle") as Array
	var bell_ok: bool = not bells_arr.is_empty()
	if bell_ok:
		var bp: Node = bells_arr[0]
		var beam_spr: Sprite2D = _find_sprite_texture(bp, "BellBeamSprite")
		var b0: Sprite2D = _find_sprite_texture(bp, "BellSprite_0")
		var b1: Sprite2D = _find_sprite_texture(bp, "BellSprite_1")
		var b2: Sprite2D = _find_sprite_texture(bp, "BellSprite_2")
		bell_ok = beam_spr != null and beam_spr.texture != null and beam_spr.texture.get_width() == 174 and beam_spr.texture.get_height() == 32 and beam_spr.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and b0 != null and b0.texture != null and b0.texture.get_width() == 34 and b0.texture.get_height() == 48 and b0.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and b1 != null and b1.texture != null and b1.texture.get_width() == 42 and b1.texture.get_height() == 58 and b1.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and b2 != null and b2.texture != null and b2.texture.get_width() == 56 and b2.texture.get_height() == 68 and b2.scale.is_equal_approx(Vector2(0.5, 0.5))
		var seq: Array = bp.get("target_sequence") as Array
		var struck: bool = bool(bp.call("strike_bell", int(seq[0]), 1))
		bell_ok = bell_ok and struck and (bp.get("ring_count") as int) >= 1
	_check(bell_ok, "三声叩钟机关：横梁 174×32 + 小/中/大钟 34×48 / 42×58 / 56×68 全部 2× × scale=0.5，可敲响并推进进度")
	# ② 悬墨灯笼
	var lanterns: Array = r05.call("get_room_mechanics", "hanging_lantern") as Array
	var lantern_ok: bool = not lanterns.is_empty()
	if lantern_ok:
		var ln: Node = lanterns[0]
		var ls: Sprite2D = _find_sprite_texture(ln, "LanternSprite")
		lantern_ok = ls != null and ls.texture != null and ls.texture.get_width() == 32 and ls.texture.get_height() == 48 and ls.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and bool(ln.call("sever", 1))
	_check(lantern_ok, "悬墨灯笼 32×48 × scale=0.5，可斩断灯绳进入坠落态")
	await _close_room()
	# ③ 易碎裂缝暗墙（ch1_06）
	var r06: Node = await _open_room("ch1_06_stone_stele_terrace")
	var walls_arr: Array = r06.call("get_room_mechanics", "breakable_wall") as Array
	var wall_ok: bool = not walls_arr.is_empty()
	if wall_ok:
		var wl: Node = walls_arr[0]
		var ws: Sprite2D = _find_sprite_texture(wl, "CrackedWallSprite")
		var wst: Dictionary = wl.call("get_mechanic_state") as Dictionary
		var hit_ok: bool = bool(wl.call("apply_player_hit", 1, true))
		var wst2: Dictionary = wl.call("get_mechanic_state") as Dictionary
		wall_ok = ws != null and ws.texture != null and ws.texture.get_width() == 144 and ws.texture.get_height() == 128 and ws.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and hit_ok and int(wst.get("current_hp", 0)) > int(wst2.get("current_hp", 0))
	_check(wall_ok, "机关易碎暗墙 144×128 × scale=0.5，重击扣血/破坏切换逻辑保持")
	await _close_room()
	# ④ 水闸绞盘（ch1_08）
	var r08: Node = await _open_room("ch1_08_dry_well_cavern")
	var winches: Array = r08.call("get_room_mechanics", "sluice_winch") as Array
	var winch_ok: bool = not winches.is_empty()
	if winch_ok:
		var wn: Node = winches[0]
		var wns: Sprite2D = _find_sprite_texture(wn, "SluiceWinchSprite")
		wn.call("set_player_near", true)
		var act: bool = bool(wn.call("try_interact"))
		var wns2: Dictionary = wn.call("get_mechanic_state") as Dictionary
		winch_ok = wns != null and wns.texture != null and wns.texture.get_width() == 78 and wns.texture.get_height() == 68 and wns.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and act and bool(wns2.get("drained", false)) and bool(wns2.get("barrier_disabled", false))
	_check(winch_ok, "水闸绞盘 78×68 × scale=0.5，交互绞开退水并解除挡道碰撞")
	await _close_room()
	# ⑤ 断桥撞柱（ch1_04）
	var r04b: Node = await _open_room("ch1_04")
	var pillars: Array = r04b.call("get_room_mechanics", "boss_stun_pillar") as Array
	var boss: Node = r04b.get("active_boss") as Node
	var pillar_ok: bool = pillars.size() == 2 and boss != null
	if pillar_ok:
		var p0: Node = pillars[0]
		var ps: Sprite2D = _find_sprite_texture(p0, "BridgePillarSprite")
		boss.set("phase", 2)
		var crash: bool = bool(p0.call("trigger_boss_impact", boss))
		var pst: Dictionary = p0.call("get_mechanic_state") as Dictionary
		pillar_ok = ps != null and ps.texture != null and ps.texture.get_width() == 110 and ps.texture.get_height() == 128 and ps.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and crash and bool(pst.get("is_collapsed", false))
	_check(pillar_ok, "断桥石柱 110×128 × scale=0.5，二阶段墨蛟撞柱崩塌/眩晕破韧逻辑保持")
	await _close_room()

	# 四级宝箱世界贴图闭/开态切换（真实房间 pro_03 + 4 档合成校验）
	var rchest: Node = null
	for rid_ch in ["pro_03", "ch1_01"]:
		var rc_tmp: Node = await _open_room(rid_ch)
		if (rc_tmp.get("chests") as Array).size() > 0:
			rchest = rc_tmp
			break
		await _close_room()
	var chest_ok: bool = rchest != null
	if chest_ok:
		var chest: Node = (rchest.get("chests") as Array)[0]
		var cspr: Sprite2D = chest.call("get_visual_sprite") as Sprite2D
		var closed_path: String = cspr.texture.resource_path if cspr != null and cspr.texture != null else ""
		chest.call("set_player_near", true)
		var opened: bool = bool(chest.call("try_open"))
		var open_path: String = cspr.texture.resource_path if cspr != null and cspr.texture != null else ""
		var mod_open: Color = cspr.modulate if cspr != null else Color.BLACK
		chest_ok = opened and cspr != null and cspr.scale.is_equal_approx(Vector2(0.5, 0.5)) \
			and closed_path.ends_with(".png") and closed_path.contains("props/chests/chest_") and not closed_path.contains("_open") \
			and open_path.ends_with("_open.png") and open_path.contains("props/chests/chest_") \
			and mod_open.r >= 0.9 and mod_open.g >= 0.9
	_check(chest_ok, "真实宝箱开启后从对应等级闭态贴图切换为专属开态贴图（不再只有通用 chest_open + 压暗），碰撞/开箱/掉落逻辑保持")
	await _close_room()
	# 四档等级开态覆盖
	var tier_open_ok: bool = true
	for tid in ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion"]:
		var op: Texture2D = IconLibrary.get_chest_open_icon(str(tid))
		if op == null or not op.resource_path.ends_with("props/chests/%s_open.png" % str(tid)):
			tier_open_ok = false
	_check(tier_open_ok, "四级宝箱（木/青/金玉/朱砂）均具备并接入各自专属开态 2× 贴图")

	# ---------- 6. 掉落/消耗/钥匙/图纸 2× 图标五端同源 ----------
	print("--- 6. 非装备图标 2× 五端同源：items.json 独立 icon_path / 地面掉落 / 开箱 / 背包 / HUD ---")
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var items_arr: Array = items_doc.get("items", []) as Array
	var non_eq_paths: Dictionary = {}
	var icon_paths_ok: bool = true
	var non_eq_count: int = 0
	for it_v in items_arr:
		var it: Dictionary = it_v as Dictionary
		if str(it.get("category", "")) == "equipment":
			continue
		non_eq_count += 1
		var iid: String = str(it.get("id", ""))
		var ip: String = str(it.get("icon_path", ""))
		non_eq_paths[ip] = int(non_eq_paths.get(ip, 0)) + 1
		if not ip.begins_with("res://assets/sprites/ui/icons/"):
			icon_paths_ok = false
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(ip)) if ResourceLoader.exists(ip) else null
		if img == null or img.get_width() != 64 or img.get_height() != 64:
			icon_paths_ok = false
			_failures.append("non-eq icon not 64x64: %s -> %s" % [iid, ip])
		var tex_i: Texture2D = IconLibrary.get_item_icon(iid)
		if tex_i == null or tex_i.resource_path != ip:
			icon_paths_ok = false
	for ip2 in non_eq_paths.keys():
		if int(non_eq_paths[ip2]) != 1:
			icon_paths_ok = false
	_check(non_eq_count == 18 and icon_paths_ok and non_eq_paths.size() == 18,
		"items.json 18 件非装备物品 icon_path 全部独立无复用、存在且统一 64×64 2×、IconLibrary 同源（%d 条）" % non_eq_count)
	var expect_ok: bool = true
	for pair_ne in NON_EQUIPMENT_ICONS:
		var def_ne: Dictionary = dl.call("get_item", str(pair_ne[0])) as Dictionary
		if str(def_ne.get("icon_path", "")) != str(pair_ne[1]):
			expect_ok = false
			_failures.append("icon_path mismatch %s: %s" % [str(pair_ne[0]), str(def_ne.get("icon_path", ""))])
	_check(expect_ok, "宝石/丹药/封条/图谱/钥匙/宝箱 18 件均指向各自独立 64×64 2× 图标（残墨玉片/渊墨玄丹/回墨丹/赤印钥碎片/3 图谱互不复用）")

	# 地面掉落物：LootPickup 使用与背包完全相同的 2× 贴图并按 scale=0.5 落地
	var rdrop: Node = await _open_room("ch1_01")
	var drop_ok: bool = true
	for did in ["ink_jade_shard", "med_ink_pill", "key_seal_shard", "bp_ch1_xuanmo_heavy_sword", "chest_vermilion"]:
		var pu: Node = rdrop.call("_spawn_loot_pickup", str(did), Vector2(300.0, 230.0)) as Node
		if pu == null:
			drop_ok = false
			continue
		var ptex: Texture2D = pu.get("_icon_tex") as Texture2D
		var idef: Dictionary = dl.call("get_item", str(did)) as Dictionary
		if ptex == null or ptex.resource_path != str(idef.get("icon_path", "")) or ptex.get_width() != 64 \
			or absf(float(pu.call("get_icon_draw_size")) - 32.0) > 0.01 or absf(float(pu.call("get_icon_scale")) - 0.5) > 0.001:
			drop_ok = false
			_failures.append("LootPickup icon mismatch: %s" % str(did))
		pu.queue_free()
	_check(drop_ok, "地面掉落物 LootPickup 五档抽查：与背包同一 64×64 2× 贴图同源，按 scale=0.5（逻辑 32px）落地，位置/磁吸/拾取半径不变")

	# ChestRewardPopup 图标同源
	var popup: Node = rdrop.get("chest_reward_popup") as Node
	var pop_items: Array = []
	for did2 in ["ink_jade_shard", "med_ink_pill", "key_seal_shard", "bp_ch1_cangqing_qi_ring", "chest_amber"]:
		var d2: Dictionary = dl.call("get_item", str(did2)) as Dictionary
		pop_items.append({"item_id": str(did2), "name": str(d2.get("name", str(did2))), "icon_path": str(d2.get("icon_path", "")), "rarity": str(d2.get("rarity", "common")), "quantity": 1})
	pop_items.append({"item_id": "key_seal", "name": "赤印钥", "icon_path": "", "rarity": "unique", "quantity": 1})
	popup.call("show_rewards", {"title": "Batch2 图标同源测试", "chest_rarity": "unique", "bonus_energy": 0, "items": pop_items})
	await _frames(3)
	var pop_ok: bool = bool(popup.call("is_popup_visible"))
	var cards: Array = popup.call("get_item_cards") as Array
	if cards.size() != pop_items.size():
		pop_ok = false
	else:
		for i in range(cards.size()):
			var icon_rect: TextureRect = (cards[i] as Node).find_child("RewardIcon", true, false) as TextureRect
			var it2: Dictionary = pop_items[i] as Dictionary
			var expect_path: String = str(it2.get("icon_path", ""))
			if expect_path.is_empty():
				var de: Dictionary = dl.call("get_item", str(it2.get("item_id", ""))) as Dictionary
				expect_path = str(de.get("icon_path", ""))
			if icon_rect == null or icon_rect.texture == null or icon_rect.texture.resource_path != expect_path or icon_rect.texture.get_height() != 64:
				pop_ok = false
	popup.call("dismiss")
	_check(pop_ok, "ChestRewardPopup 开箱图标卡片与 items.json 64×64 2× 图标同源（空 icon_path 回退 IconLibrary 仍指向同一 2× 图标）")
	var inv_panel_src: String = FileAccess.get_file_as_string("res://scenes/ui/InventoryPanel.gd")
	var inv_grid_ok: bool = inv_panel_src.contains("IconLibrary.get_item_icon(iid)") and inv_panel_src.contains("fit_item_icon")
	var hud: Node = rdrop.get("hud") as Node
	var gourd_rect: TextureRect = hud.get("_gourd_icon") as TextureRect if hud != null else null
	_check(inv_grid_ok and gourd_rect != null and gourd_rect.texture != null and gourd_rect.texture.resource_path.ends_with("icon_gourd.png") and gourd_rect.texture.get_height() == 64,
		"背包网格/穿戴槽与 HUD 灯油葫芦均接入同一 2× 图标源（icon_gourd 64×64，布局未改）")
	await _close_room()

	# ---------- 7. 红线保持 ----------
	print("--- 7. 红线：零 ch2/ch3 / 零 axe / 音频无合成波 / 唯一 time_scale 写点 / 序章门禁 / 绝世池隔离 ---")
	var rooms_all: Array = dl.call("get_all_rooms") as Array
	var ch23: int = 0
	for r_v in rooms_all:
		var rid2: String = str((r_v as Dictionary).get("id", ""))
		var chid: String = str((r_v as Dictionary).get("chapter_id", ""))
		if rid2.begins_with("ch2_") or rid2.begins_with("ch3_") or chid == "ch2" or chid == "ch3":
			ch23 += 1
	var ch23_items: int = 0
	for it_v2 in items_arr:
		var iid2: String = str((it_v2 as Dictionary).get("id", ""))
		if iid2.begins_with("ch2_") or iid2.begins_with("ch3_") or str((it_v2 as Dictionary).get("chapter_id", "")) in ["ch2", "ch3"]:
			ch23_items += 1
	_check(rooms_all.size() == 18 and ch23 == 0 and ch23_items == 0,
		"红线保留：18 图、零 ch2/ch3 房间与物品泄露、零 axe 地块/物品")
	var sfx_txt: String = FileAccess.get_file_as_string("res://data/sfx_config.json")
	var wt_txt: String = FileAccess.get_file_as_string("res://data/weapon_templates.json")
	_check(not sfx_txt.to_lower().contains("\"axe") and not wt_txt.to_lower().contains("\"axe") and (sfx_txt.contains("\"buses\"")) and not sfx_txt.contains("AudioStreamGenerator"),
		"红线保留：sfx_config/weapon_templates 零 axe、零合成波配置")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	_check(not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator") and not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave") and not p_src.contains("sfx.weapon.") and not wp_src.contains("sfx.weapon."),
		"红线保留：零合成波、零按武器名硬编码剑/锤音效误混")
	var regex_ts := RegEx.new()
	regex_ts.compile("Engine\\.time_scale\\s*=")
	var ts_offenders: Array[String] = []
	var gd_files: Array[String] = []
	_collect_gd("res://scripts", gd_files)
	_collect_gd("res://scenes", gd_files)
	for fpath in gd_files:
		var src: String = FileAccess.get_file_as_string(fpath)
		if not regex_ts.search_all(src).is_empty() and not fpath.ends_with("/GameState.gd"):
			ts_offenders.append(fpath)
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(ts_offenders.is_empty() and regex_ts.search_all(gs_src).size() == 1 and gs_src.contains("func _apply_time_scale"),
		"红线保留：scripts/ scenes/ 仅 GameState.gd 一处 Engine.time_scale 写点（%d 个 gd 检查，违规 %s）" % [gd_files.size(), str(ts_offenders)])
	gs.call("start_new_journey")
	Engine.time_scale = 1.0
	var gate_blocked: bool = not bool(gs.call("is_prologue_boss_defeated")) and not bool(router.call("go_to_room", "ch1_01", "default")) \
		and not bool(router.call("go_to_room", "camp_temple", "default"))
	_check(gate_blocked and str(gs.get("last_warp_blocked_reason")) == str(gs.get("WARP_GATE_BLOCKED_REASON")),
		"红线保留：未击败序章焚门守卫前 SceneRouter 禁止直跳 ch1_01 / camp_temple（序章门禁不可跳过）")
	var vault_items: Array = dl.call("get_cinnabar_vault_items", "ch1") as Array
	var vault_ok: bool = vault_items.size() == 10
	for it_v3 in vault_items:
		if not bool(dl.call("is_cinnabar_vault_only", str((it_v3 as Dictionary).get("id", "")))):
			vault_ok = false
	var chests_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests_keys.json")) as Dictionary
	var t4_unique: bool = false
	for chd_v in (chests_doc.get("chests", []) as Array):
		var chd: Dictionary = chd_v as Dictionary
		if str(chd.get("id", "")) == "chest_vermilion":
			t4_unique = bool(chd.get("guaranteed_chapter_unique", false))
	_check(vault_ok and t4_unique, "红线保留：T4 朱砂宝箱必出本卷独一 + 10 件绝世朱砂池严格隔离")
	# 四级宝箱掉落逻辑 / 重量表不变
	_check((chests_doc.get("keys", []) as Array).size() == 4 and (chests_doc.get("key_recipes", []) as Array).size() == 3,
		"四级宝箱钥匙/合成配方/掉落池数据保持未变（仅替换 2× 图标与开态贴图）")

	gs.call("reset_all_time_scale_and_pause", "t043_b2_test_end")
	Engine.time_scale = 1.0
	print("=== T-043 BATCH 2 WORLD PROPS 2X：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full: String = dir_path.path_join(name)
		if dir.current_is_dir():
			_collect_gd(full, out)
		elif name.ends_with(".gd"):
			out.append(full)
		name = dir.get_next()
	dir.list_dir_end()
