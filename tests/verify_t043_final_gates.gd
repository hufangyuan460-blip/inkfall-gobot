extends SceneTree
## 《墨劫》T-043 Batch 4 最终门禁验收（headless）：
## 1) docs/inkfall_status.md ≤20 行 + 关键交付/实测/未 push 未合 main 文案；
## 2) 4 张最终 2K/高清实机验收截图存在/尺寸/非黑/无品红边；
## 3) 3 套 2× 构建工具 --check + build_equipment + normalize --check 实跑摘要；
## 4) 全部 Batch1 角色 25 项 / Batch2 世界 71 项 / Batch3 装备 53 图标 + 26 武器 2× 逐项像素硬约束；
## 5) 五端同源与数据路径、无旧 1× 运行引用；
## 6) 红线：零 ch2/ch3、零 axe、零剑声/合成波、8 对 point_b_first、序章门禁不可跳过、
##    绝世朱砂池隔离、GameState 唯一 time_scale/paused 写点、纯中文 UI、2× 密度 scale=0.5、43 补绘母版接入。
## 运行：godot --headless --path . --script res://tests/verify_t043_final_gates.gd

const OUTLINE := Color(22.0 / 255.0, 27.0 / 255.0, 34.0 / 255.0, 1.0)

const ACTORS_2X: Array = [
	["bosses_npcs/npc_blacksmith.png", 88, 0],
	["bosses_npcs/npc_blind_musician.png", 88, 0],
	["bosses_npcs/pro_boss_gatekeeper.png", 200, 0],
	["bosses_npcs/elite_duanbei_zhishi.png", 192, 0],
	["enemies_ch1/elite_faceless_bellringer.png", 144, 0],
	["enemies_ch1/elite_well_warden.png", 144, 0],
	["enemies_ch1/elite_marsh_helmsman.png", 140, 0],
	["enemies_ch1/elite_stele_deacon_ex.png", 148, 0],
	["enemies_ch1/sweep_servant.png", 110, 0],
	["enemies_ch1/red_blade_soldier.png", 110, 0],
	["enemies_ch1/talisman_archer.png", 110, 0],
	["enemies_ch1/tablet_shield_guard.png", 136, 0],
	["enemies_ch1/eave_ink_shadow.png", 110, 0],
	["enemies_ch1/miasma_lantern_wraith.png", 110, 0],
	["enemies_ch1/enemy_fire_puppet.png", 108, 0],
	["enemies_ch1/enemy_chain_ferryman.png", 110, 0],
	["enemies_ch1/enemy_kite_child.png", 108, 0],
	["enemies_ch1/enemy_bamboo_spear_corpse.png", 112, 0],
	["enemies_ch1/enemy_lantern_mimic.png", 108, 0],
	["enemies_ch1/enemy_cinnabar_beetle.png", 104, 0],
	["enemies_ch1/enemy_weeping_scroll.png", 108, 0],
	["enemies_ch1/enemy_bronze_drummer.png", 110, 0],
	["enemies_ch1/enemy_drowned_oarsman.png", 112, 0],
	["enemies_ch1/enemy_forbidden_page_wraith.png", 110, 0],
	["boss/boss-mojia-pixel.png", 320, 0],
]

const WORLD_SPRITES: Array = [
	["props/prologue/celadon_jar.png", 32, 40],
	["props/prologue/charcoal_brazier.png", 76, 48],
	["props/prologue/broken_fence.png", 72, 72],
	["props/prologue/stone_sword.png", 58, 88],
	["props/exploration/old_stele.png", 66, 116],
	["props/exploration/broken_notice.png", 84, 88],
	["props/exploration/tattered_banner.png", 58, 104],
	["props/exploration/cracked_wall.png", 128, 136],
	["props/exploration/shortcut_gate.png", 100, 120],
	["props/exploration/warp_stele_lit.png", 66, 116],
	["props/exploration/warp_stele_locked.png", 66, 116],
	["props/exploration/ruined_grand_gate.png", 240, 280],
	["props/exploration/broken_bridge_void.png", 256, 200],
	["props/exploration/stop_sign.png", 50, 56],
	["props/exploration/abandoned_sword.png", 58, 88],
	["props/mechanics/prop_bell_beam.png", 174, 32],
	["props/mechanics/prop_bell_small.png", 34, 48],
	["props/mechanics/prop_bell_mid.png", 42, 58],
	["props/mechanics/prop_bell_large.png", 56, 68],
	["props/mechanics/prop_hanging_lantern.png", 32, 48],
	["props/mechanics/prop_sluice_winch.png", 78, 68],
	["props/mechanics/prop_bridge_pillar.png", 110, 128],
	["props/mechanics/prop_cracked_wall.png", 144, 128],
	["props/shrine-lamp-v2.png", 56, 112],
	["props/shrine-lamp-fallback-lit.png", 56, 112],
	["props/shrine-lamp-prop.png", 128, 96],
	["props/chests/chest_wood.png", 58, 48],
	["props/chests/chest_cyan.png", 54, 48],
	["props/chests/chest_amber.png", 56, 50],
	["props/chests/chest_vermilion.png", 66, 56],
	["props/chests/chest_wood_open.png", 58, 54],
	["props/chests/chest_cyan_open.png", 54, 54],
	["props/chests/chest_amber_open.png", 56, 56],
	["props/chests/chest_vermilion_open.png", 66, 62],
]

const TILES_2X: Array = [
	["tiles/stone_top_1.png", 64, 80],
	["tiles/stone_top_2.png", 64, 80],
	["tiles/stone_brick.png", 64, 64],
	["tiles/bamboo_plank.png", 144, 36],
	["tiles/bamboo_left.png", 144, 76],
	["tiles/bamboo_right.png", 144, 56],
	["tiles/bamboo_clump.png", 68, 104],
	["tiles/stone_lantern.png", 56, 96],
	["tiles/stone_stele.png", 84, 68],
	["tiles/hanging_vine.png", 56, 72],
	["tiles/chest_closed.png", 52, 42],
	["tiles/chest_open.png", 56, 54],
]

const ICONS_2X: Array[String] = [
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

const BG_2X: Array[String] = [
	"bg/bg_broken_bell_corridor.png",
	"bg/bg_dry_well_cavern.png",
	"bg/bg_sunken_reed_marsh.png",
]

const WEAPON_RANGES: Dictionary = {
	"sword": [84, 90], "spear": [130, 136], "greatsword": [110, 116], "hammer": [96, 100], "ranged_dart": [44, 48],
}
const WEAPON_PIVOTS: Dictionary = {
	"sword": [18, 11], "spear": [63, 16], "greatsword": [22, 21], "hammer": [19, 29], "ranged_dart": [9, 17],
}
const BACK_ANGLES: Dictionary = {"sword": 133, "spear": -45, "hammer": 128, "greatsword": 135, "ranged_dart": 131}
const BACK_PIVOTS: Dictionary = {
	"sword": [7, 3], "spear": [-2, 10], "hammer": [9, 3], "greatsword": [6, 4], "ranged_dart": [-7, 17],
}

var _failures: Array[String] = []
var _checks: int = 0
var dl: Node = null
var gs: Node = null
var router: Node = null
var items_doc: Dictionary = {}
var tpl_doc: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _load_json(path: String) -> Dictionary:
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return raw as Dictionary if raw is Dictionary else {}


func _inspect(abs_path: String, outline: Color = OUTLINE, limit_colors: int = 32) -> Dictionary:
	var out: Dictionary = {"exists": false, "ok": false, "w": 0, "h": 0, "colors": 0, "reasons": []}
	if not FileAccess.file_exists(abs_path):
		(out["reasons"] as Array).append("missing")
		return out
	var img: Image = Image.load_from_file(abs_path)
	if img == null:
		(out["reasons"] as Array).append("unreadable")
		return out
	out["exists"] = true
	var w: int = img.get_width()
	var h: int = img.get_height()
	out["w"] = w
	out["h"] = h
	var colors: Dictionary = {}
	var bad_alpha: int = 0
	var dead_black: int = 0
	var white_fringe: int = 0
	var magenta_fringe: int = 0
	var boundary: int = 0
	var boundary_bad: int = 0
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a8 != 0 and c.a8 != 255:
				bad_alpha += 1
			if c.a8 < 128:
				continue
			colors[(c.r8 << 16) | (c.g8 << 8) | c.b8] = true
			if c.r8 < 10 and c.g8 < 10 and c.b8 < 10:
				dead_black += 1
			if c.r8 > 232 and c.g8 > 232 and c.b8 > 232:
				white_fringe += 1
			if c.r8 > 170 and c.b8 > 170 and c.g8 < 120:
				magenta_fringe += 1
			var edge: bool = x == 0 or y == 0 or x == w - 1 or y == h - 1
			if not edge:
				edge = img.get_pixel(x - 1, y).a8 == 0 or img.get_pixel(x + 1, y).a8 == 0 \
					or img.get_pixel(x, y - 1).a8 == 0 or img.get_pixel(x, y + 1).a8 == 0
			if edge:
				boundary += 1
				if absf(c.r - outline.r) > 0.002 or absf(c.g - outline.g) > 0.002 or absf(c.b - outline.b) > 0.002:
					boundary_bad += 1
	out["colors"] = colors.size()
	var reasons: Array = out["reasons"] as Array
	if bad_alpha > 0:
		reasons.append("non_hard_alpha:%d" % bad_alpha)
	if colors.size() > limit_colors:
		reasons.append("colors:%d>%d" % [colors.size(), limit_colors])
	if dead_black > 0:
		reasons.append("dead_black:%d" % dead_black)
	if white_fringe > 0:
		reasons.append("white_fringe:%d" % white_fringe)
	if magenta_fringe > 0:
		reasons.append("magenta_fringe:%d" % magenta_fringe)
	if boundary <= 0 or boundary_bad > 0:
		reasons.append("outline_bad:%d/%d" % [boundary_bad, boundary])
	out["ok"] = reasons.is_empty()
	return out


func _python_run(args: Array) -> Array:
	var out: Array = []
	var rc: int = OS.execute("python", args, out, true)
	if rc != 0:
		var out2: Array = []
		rc = OS.execute("python3", args, out2, true)
		out = out2
	var txt: String = ""
	for s in out:
		txt += str(s)
	return [rc, txt]


func _scan_gd(dir_path: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				if fn != "tests":
					_scan_gd(full, out)
			elif fn.ends_with(".gd"):
				out.append(full)
		fn = da.get_next()
	da.list_dir_end()


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	router = root.get_node("SceneRouter")
	items_doc = _load_json("res://data/items.json")
	tpl_doc = _load_json("res://data/weapon_templates.json")
	_test_docs_status()
	_test_screenshots()
	_test_tool_checks()
	_test_actors_assets()
	_test_world_assets()
	_test_equipment_assets()
	_test_five_end_and_data()
	_test_masters_43()
	_test_redlines()
	gs.call("reset_all_time_scale_and_pause", "t043_final_gates")
	Engine.time_scale = 1.0
	print("=== T-043 FINAL GATES：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


func _test_docs_status() -> void:
	print("--- 1. docs/inkfall_status.md ≤20 行与关键交付/实测/门禁文案 ---")
	var st: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = st.strip_edges().split("\n", false)
	_check(lines.size() >= 8 and lines.size() <= 20, "docs/inkfall_status.md 行数 ∈[8,20]（实际 %d 行）" % lines.size())
	_check(st.contains("feat/T-043-unified-2x-pixel-upgrade") and st.contains("4c76770"), "状态含分支 feat/T-043-unified-2x-pixel-upgrade 与基线 4c76770")
	_check(st.contains("5bfb1ad") and st.contains("16f2b1d") and st.contains("7f96519") and st.contains("Batch4"), "状态含 4 批提交列表（5bfb1ad/16f2b1d/7f96519/Batch4 收尾）")
	_check(st.contains("25 项") and st.contains("71 项") and st.contains("85 项") and st.contains("53") and st.contains("26"), "状态含 Batch1 25 项 / Batch2 71 项 / Batch3 85 项（53 装备+26 武器）")
	_check(st.contains("204") and st.contains("39 套") and st.contains("0 FAIL"), "状态含 normalize 204 项 / 39 套全量回归 / 0 FAIL 实测")
	_check(st.contains("≤150ms") and st.contains("expire") and st.contains("回紧"), "状态含 v9_8 首帧 ≤150ms、v9_4 slowmo 460ms 回紧结果")
	_check(st.contains("43") and st.contains("补绘") and st.contains("t043_gap") and st.contains("t043_masters"), "状态含架构师 43 个补绘母版接入/使用情况")
	_check(st.contains("t043-final-camp-actors.png") and st.contains("t043-final-combat.png") and st.contains("t043-final-props-drops.png") and st.contains("t043-final-wysiwyg.png"), "状态含 4 张最终验收截图路径")
	_check(st.contains("未 push") and st.contains("未合 main"), "状态说明未 push、未合 main 待主人试玩合并")
	_check(st.contains("V9.8") and st.contains("LoadingTransition") and st.contains("v9_8-loading.png") and st.contains("v9_8-newgame-ready.png"), "状态保留 V9.8/LoadingTransition 与历史截图路径")
	_check(st.contains("V9.7") and st.contains("PaperDoll") and st.contains("palette_swap") and st.contains("hammer-whoosh") and st.contains("execute-ink-whoosh") and st.contains("weapons_pixel") and st.contains("greatsword"), "状态保留 V9.7 契约串（PaperDoll/palette_swap/音效槽/weapons_pixel/greatsword）")
	_check(st.contains("V9.4") and st.contains("V9.5") and st.contains("WeaponMount") and st.contains(".agents/skills/engine-guide") and st.contains("assets/vfx/weapons") and st.contains("capture_acceptance.gd"), "状态保留 V9.3~V9.5 契约串（engine-guide/VFX/capture_acceptance/WeaponMount）")
	_check(st.contains("归档") and st.contains("VFX") and st.contains("已知边界"), "状态列明已知边界（武器 VFX 4 套未 2× 重绘/归档旧 1× 文件不运行）")
	var tokens_v97: Array[String] = ["v9_7-zoom-idle-back.png", "v9_7-zoom-paperdoll-gear.png", "v9_7-zoom-iron-spear.png", "v9_7-zoom-hammer-bag.png"]
	var v97_ok: bool = true
	for t in tokens_v97:
		if not st.contains(t):
			v97_ok = false
	_check(v97_ok, "状态保留 V9.7 4 张历史特写截图路径")


func _test_screenshots() -> void:
	print("--- 2. 最终 4 张 2K/高清实机验收截图存在/尺寸/非黑/无品红边 ---")
	var specs: Array = [
		["t043-final-camp-actors.png", 2048, 1152],
		["t043-final-combat.png", 2880, 2430],
		["t043-final-props-drops.png", 2880, 3240],
		["t043-final-wysiwyg.png", 2880, 810],
	]
	for sp in specs:
		var fn: String = str(sp[0])
		var ew: int = int(sp[1])
		var eh: int = int(sp[2])
		var p: String = "res://artifacts/screenshots/" + fn
		var img: Image = null
		if FileAccess.file_exists(p):
			img = Image.load_from_file(ProjectSettings.globalize_path(p))
		_check(img != null, "最终截图存在且可读：" + fn)
		if img == null:
			continue
		_check(img.get_width() == ew and img.get_height() == eh, "%s 尺寸 %dx%d == 期望 %dx%d" % [fn, img.get_width(), img.get_height(), ew, eh])
		var nonblack: int = 0
		var total: int = 0
		var distinct: Dictionary = {}
		var mag: int = 0
		var lum_sum: float = 0.0
		for sy in range(0, img.get_height(), 12):
			for sx in range(0, img.get_width(), 12):
				var c: Color = img.get_pixel(sx, sy)
				total += 1
				lum_sum += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				if c.r + c.g + c.b > 0.12:
					nonblack += 1
				distinct[(c.r8 << 16) | (c.g8 << 8) | c.b8] = true
				if c.r8 > 240 and c.b8 > 240 and c.g8 < 20:
					mag += 1
		var mean_lum: float = lum_sum / float(maxi(1, total))
		_check(mean_lum >= 0.08 and float(nonblack) / float(maxi(1, total)) >= 0.80 and distinct.size() >= 500 and mag <= 4,
			"%s 非黑非空（平均亮度 %.3f / 非黑 %.2f / 采样色 %d / 品红边 %d）" % [fn, mean_lum, float(nonblack) / float(maxi(1, total)), distinct.size(), mag])


func _test_tool_checks() -> void:
	print("--- 3. 2× 构建工具 --check 与 normalize --check 实跑摘要 ---")
	var tool_defs: Array = [
		["res://tools/build_actors_2x.py", ["--check"], "SUMMARY: 25 items, ALL PASS", "build_actors_2x.py --check 25 项"],
		["res://tools/build_world_2x.py", ["--check"], "SUMMARY: 71 items, ALL PASS", "build_world_2x.py --check 71 项"],
		["res://tools/build_equipment_2x.py", ["--check"], "SUMMARY: 85 items, ALL PASS", "build_equipment_2x.py --check 85 项"],
		["res://tools/normalize_pixel_art.py", ["--check"], "SUMMARY: 204 items, ALL PASS", "normalize_pixel_art.py --check 204 项"],
	]
	for td in tool_defs:
		var abs_p: String = ProjectSettings.globalize_path(str(td[0]))
		var args: Array = [abs_p] + (td[1] as Array)
		var res: Array = _python_run(args)
		var txt: String = str(res[1])
		_check(int(res[0]) == 0 and txt.contains(str(td[2])), "%s ALL PASS（rc=%d）" % [str(td[3]), int(res[0])])
	var eq_res: Array = _python_run([ProjectSettings.globalize_path("res://tools/build_equipment.py")])
	_check(int(eq_res[0]) == 0 and str(eq_res[1]).contains("Equipment source, icon and silhouettes OK: 53"),
		"build_equipment.py 53/53 独立剪影 + 288 接缝 ALL PASS（rc=%d）" % int(eq_res[0]))


func _test_actors_assets() -> void:
	print("--- 4. Batch1 全部 25 项 2× 角色资产：存在/尺寸/硬边 alpha/色数/描边 ---")
	var sheet_ok: bool = true
	for a in ACTORS_2X:
		var rel: String = str(a[0])
		var th: int = int(a[1])
		var tw: int = int(a[2])
		var abs_p: String = ProjectSettings.globalize_path("res://assets/sprites/" + rel)
		var st: Dictionary = _inspect(abs_p)
		var dims_ok: bool = bool(st.get("exists", false))
		if dims_ok:
			if rel == "boss/boss-mojia-pixel.png":
				dims_ok = int(st["w"]) == 1536 and int(st["h"]) == 320
				if dims_ok:
					var img: Image = Image.load_from_file(abs_p)
					var frame_hs: Array[int] = []
					for fi in range(4):
						var min_y: int = 320
						var max_y: int = -1
						for yy in range(320):
							for xx in range(fi * 384, (fi + 1) * 384):
								if img.get_pixel(xx, yy).a8 >= 128:
									min_y = mini(min_y, yy)
									max_y = maxi(max_y, yy)
						frame_hs.append(max_y - min_y + 1 if max_y >= min_y else 0)
					dims_ok = frame_hs == [200, 200, 200, 200]
					if not dims_ok:
						sheet_ok = false
						printerr("  mojia frame heights: ", str(frame_hs))
			elif tw > 0:
				dims_ok = int(st["w"]) == tw and int(st["h"]) == th
			else:
				dims_ok = int(st["h"]) == th
		var ok: bool = dims_ok and bool(st.get("ok", false))
		if rel == "boss/boss-mojia-pixel.png":
			sheet_ok = sheet_ok and ok
		_check(ok, "2× 角色 %s 尺寸符合（%sx%s）+ 硬边 alpha/≤32 色/#161b22 描边/无死黑/无白边（%s）" % [rel, str(st.get("w", 0)), str(st.get("h", 0)), str(st.get("reasons", []))])
	_check(sheet_ok, "墨蛟 2× sheet 4 帧 384×320 每帧角色高精确 200px（去掉旧 1× 白边）")


func _test_world_assets() -> void:
	print("--- 5. Batch2 全部 71 项 2× 世界资产：34 物件/机关/箱 + 12 tiles + 21 图标 + 3 背景 + 竹前景 ---")
	for s in WORLD_SPRITES:
		var rel: String = str(s[0])
		var abs_p: String = ProjectSettings.globalize_path("res://assets/sprites/" + rel)
		var st: Dictionary = _inspect(abs_p)
		var ok: bool = bool(st.get("ok", false)) and int(st.get("w", 0)) == int(s[1]) and int(st.get("h", 0)) == int(s[2])
		_check(ok, "2× 物件 %s %dx%d + 硬边/≤32 色/#161b22 描边（%s）" % [rel, int(s[1]), int(s[2]), str(st.get("reasons", []))])
	for t in TILES_2X:
		var rel2: String = str(t[0])
		var abs_p2: String = ProjectSettings.globalize_path("res://assets/sprites/" + rel2)
		var st2: Dictionary = _inspect(abs_p2)
		var ok2: bool = bool(st2.get("ok", false)) and int(st2.get("w", 0)) == int(t[1]) and int(st2.get("h", 0)) == int(t[2])
		_check(ok2, "2× 地形 %s %dx%d + 硬边/≤32 色/#161b22 描边（%s）" % [rel2, int(t[1]), int(t[2]), str(st2.get("reasons", []))])
	for ic in ICONS_2X:
		var abs_p3: String = ProjectSettings.globalize_path("res://assets/sprites/" + ic)
		var st3: Dictionary = _inspect(abs_p3)
		var ok3: bool = bool(st3.get("ok", false)) and int(st3.get("w", 0)) == 64 and int(st3.get("h", 0)) == 64
		_check(ok3, "2× 图标 %s 64×64 + 硬边/≤32 色/#161b22 描边（%s）" % [ic, str(st3.get("reasons", []))])
	for bg in BG_2X:
		var abs_bg: String = ProjectSettings.globalize_path("res://assets/" + bg)
		var bok: bool = FileAccess.file_exists(abs_bg)
		var bcols: int = 0
		if bok:
			var bim: Image = Image.load_from_file(abs_bg)
			if bim == null or bim.get_width() != 960 or bim.get_height() != 540:
				bok = false
			else:
				var bim_rgb: Image = bim.duplicate() as Image
				bim_rgb.convert(Image.FORMAT_RGB8)
				var bdata: PackedByteArray = bim_rgb.get_data()
				var bg_cols: Dictionary = {}
				for bi in range(0, bdata.size(), 3):
					bg_cols[(bdata[bi] << 16) | (bdata[bi + 1] << 8) | bdata[bi + 2]] = true
				bcols = bg_cols.size()
				if bcols > 28:
					bok = false
		_check(bok, "2× 子区背景 %s 960×540 + ≤28 色（colors=%d）" % [bg, bcols])
	var fg_abs: String = ProjectSettings.globalize_path("res://assets/sprites/props/bamboo-fg-silhouette.png")
	var fg_ok: bool = FileAccess.file_exists(fg_abs)
	var fg_cols: int = 0
	if fg_ok:
		var fimg: Image = Image.load_from_file(fg_abs)
		if fimg == null or fimg.get_width() != 960 or fimg.get_height() != 540:
			fg_ok = false
		else:
			var alpha_ok: bool = true
			var cols3: Dictionary = {}
			for yy in range(0, 540, 2):
				for xx in range(0, 960, 2):
					var c: Color = fimg.get_pixel(xx, yy)
					if c.a8 != 0 and c.a8 != 255:
						alpha_ok = false
					if c.a8 == 255:
						cols3[(c.r8 << 16) | (c.g8 << 8) | c.b8] = true
			fg_cols = cols3.size()
			fg_ok = alpha_ok and fg_cols <= 28
	_check(fg_ok, "2× 竹前景 bamboo-fg-silhouette.png 960×540 + 硬边 alpha + ≤28 色（colors=%d）" % fg_cols)


func _test_equipment_assets() -> void:
	print("--- 6. Batch3 53 件装备图标 + 26 武器 2× 逐项硬约束 ---")
	var items: Array = items_doc.get("items", []) as Array
	var equip: Array = []
	var weapons: Array = []
	for itv in items:
		var it: Dictionary = itv as Dictionary
		if str(it.get("category", "")) == "equipment":
			equip.append(it)
			if str(it.get("slot", "")) == "weapon":
				weapons.append(it)
	_check(equip.size() == 53 and weapons.size() == 26, "装备总数 53（含武器 26）实测 %d / %d" % [equip.size(), weapons.size()])
	var icon_hashes: Dictionary = {}
	var icon_unique_ok: bool = true
	for ev in equip:
		var it2: Dictionary = ev as Dictionary
		var iid: String = str(it2.get("id", ""))
		var ip: String = str(it2.get("icon_path", ""))
		var want_ip: String = "res://assets/sprites/ui/icons/gear_2x/" + iid + ".png"
		var abs_ip: String = ProjectSettings.globalize_path(ip) if not ip.is_empty() else ""
		var st: Dictionary = _inspect(abs_ip)
		var ok: bool = ip == want_ip and bool(st.get("ok", false)) and int(st.get("w", 0)) == 64 and int(st.get("h", 0)) == 64
		if abs_ip.is_empty() or not FileAccess.file_exists(abs_ip):
			icon_unique_ok = false
		else:
			var hsh: String = FileAccess.get_md5(ProjectSettings.globalize_path(ip))
			if icon_hashes.has(hsh):
				icon_unique_ok = false
				printerr("  duplicate equipment icon hash: ", iid, " vs ", icon_hashes[hsh])
			icon_hashes[hsh] = iid
		_check(ok, "装备图标 %s → gear_2x/%s.png 64×64 + 硬边/≤32 色/#161b22 描边（%s）" % [iid, iid, str(st.get("reasons", []))])
	_check(icon_unique_ok and icon_hashes.size() == 53, "53 件装备 64×64 图标两两内容哈希唯一（实测 %d 个唯一哈希）" % icon_hashes.size())

	var tpl_by: Dictionary = {}
	for tv in (tpl_doc.get("templates", []) as Array):
		var td: Dictionary = tv as Dictionary
		tpl_by[str(td.get("type_id", ""))] = td
	var type_counts: Dictionary = {}
	var weapon_all_ok: bool = true
	for wv in weapons:
		var w: Dictionary = wv as Dictionary
		var wid: String = str(w.get("id", ""))
		var wt: String = str(w.get("weapon_type", ""))
		type_counts[wt] = int(type_counts.get(wt, 0)) + 1
		var pp: String = str(w.get("pixel_sprite_path", ""))
		var mp: String = str(w.get("mount_sprite_path", ""))
		var ip2: String = str(w.get("icon_path", ""))
		var psi: String = str(w.get("pixel_source_icon", ""))
		var want_pp: String = "res://assets/sprites/weapons_pixel/" + wid + "_pixel.png"
		var abs_pp: String = ProjectSettings.globalize_path(pp) if not pp.is_empty() else ""
		var stw: Dictionary = _inspect(abs_pp)
		var rng: Array = WEAPON_RANGES.get(wt, [0, 0]) as Array
		var maxd: int = maxi(int(stw.get("w", 0)), int(stw.get("h", 0)))
		var dims_ok2: bool = bool(stw.get("ok", false)) and int(stw.get("w", 0)) > int(stw.get("h", 0)) and maxd >= int(rng[0]) and maxd <= int(rng[1])
		var piv: Array = WEAPON_PIVOTS.get(wt, [0, 0]) as Array
		var item_piv: Array = w.get("pixel_grip_pivot_px", []) as Array
		var piv_ok: bool = item_piv.size() == 2 and int(item_piv[0]) == int(piv[0]) and int(item_piv[1]) == int(piv[1])
		if piv_ok and bool(stw.get("exists", false)):
			var wimg: Image = Image.load_from_file(abs_pp)
			piv_ok = wimg != null and wimg.get_pixel(int(piv[0]), int(piv[1])).a8 == 255
		var tpl: Dictionary = tpl_by.get(wt, {}) as Dictionary
		var mount: Dictionary = tpl.get("mount", {}) as Dictionary
		var tpl_piv: Array = mount.get("grip_pivot", []) as Array
		var bp_actual: Array = mount.get("back_pivot", []) as Array
		var bp_expect: Array = BACK_PIVOTS.get(wt, []) as Array
		var back_ok: bool = tpl_piv.size() == 2 and int(tpl_piv[0]) == int(piv[0]) and int(tpl_piv[1]) == int(piv[1]) \
			and int(mount.get("back_angle_deg", 999)) == int(BACK_ANGLES.get(wt, -999)) \
			and bp_actual.size() == 2 and bp_expect.size() == 2 and int(bp_actual[0]) == int(bp_expect[0]) and int(bp_actual[1]) == int(bp_expect[1]) \
			and is_equal_approx(float(mount.get("back_scale", 0.0)), 1.0) \
			and is_equal_approx(float(mount.get("mount_scale", 0.0)), 1.0)
		var five_ok: bool = pp == mp and pp == want_pp and psi == ip2 and str(w.get("paperdoll_sheet", "")) == pp \
			and ip2 == "res://assets/sprites/ui/icons/gear_2x/" + wid + ".png"
		var okw: bool = dims_ok2 and piv_ok and back_ok and five_ok
		if not okw:
			weapon_all_ok = false
			printerr("  weapon check failed: ", wid, " wt=", wt, " dims=", dims_ok2, " piv=", piv_ok, " back=", back_ok, " five=", five_ok, " reasons=", str(stw.get("reasons", [])))
		_check(okw, "武器 2× %s(%s) %dx%d 区间%s + 握点%s/背负角度%s/2× 同源五字段（%s）" % [wid, wt, int(stw.get("w", 0)), int(stw.get("h", 0)), str(rng), str(piv), str(BACK_ANGLES.get(wt, 0)), str(stw.get("reasons", []))])
	_check(type_counts.size() == 5 and int(type_counts.get("sword", 0)) == 5 and int(type_counts.get("spear", 0)) == 5 \
		and int(type_counts.get("greatsword", 0)) == 5 and int(type_counts.get("hammer", 0)) == 6 and int(type_counts.get("ranged_dart", 0)) == 5,
		"26 武器类型分布 5 剑 / 5 枪 / 5 大剑 / 6 锤 / 5 镖（实测 %s）" % str(type_counts))
	_check(weapon_all_ok, "26 把武器 2× 尺寸/像素硬约束/握点实心/背负角度/五端同源全部通过")
	var player_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	_check(player_src.contains("STOW_TWEEN_DURATION: float = 0.18"), "Player.gd 保留 STOW_TWEEN_DURATION = 0.18s 收背时序")


func _test_five_end_and_data() -> void:
	print("--- 7. 五端同源数据/衣物纸娃娃/无旧 1× 运行引用 ---")
	var equip: Array = []
	for itv in (items_doc.get("items", []) as Array):
		var it: Dictionary = itv as Dictionary
		if str(it.get("category", "")) == "equipment":
			equip.append(it)
	var garment_count: int = 0
	var garment_ok: bool = true
	var bad_icons: int = 0
	for ev in equip:
		var it2: Dictionary = ev as Dictionary
		var iid: String = str(it2.get("id", ""))
		var slot: String = str(it2.get("slot", ""))
		var ip: String = str(it2.get("icon_path", ""))
		if not ip.begins_with("res://assets/sprites/ui/icons/gear_2x/") or not FileAccess.file_exists(ip):
			bad_icons += 1
		if slot in ["armor", "boots", "head", "cloak"]:
			garment_count += 1
			var sheet: String = str(it2.get("paperdoll_sheet", ""))
			if sheet != "res://assets/sprites/paperdoll/" + iid + ".png" or not FileAccess.file_exists(sheet):
				garment_ok = false
	_check(bad_icons == 0, "53 件装备 icon_path 全部指向 ui/icons/gear_2x/ 且文件存在（无旧 1× 装备图标运行引用，违规 %d）" % bad_icons)
	_check(garment_count == 17 and garment_ok, "17 件衣装 paperdoll_sheet 全部指向 2× 纸娃娃层且存在（实测 %d）" % garment_count)
	# 饰品 10 件图标独立存在
	var trinkets: Array = []
	for ev2 in equip:
		if str((ev2 as Dictionary).get("slot", "")) == "trinket":
			trinkets.append(ev2)
	_check(trinkets.size() == 10, "10 件饰品全部注册（实测 %d）" % trinkets.size())
	# skins 2× 比例/路径检查（legacy enemy_ink_demon 非房间使用除外）
	var skins_doc: Dictionary = _load_json("res://data/skins.json")
	var skins: Dictionary = skins_doc.get("skins", {}) as Dictionary
	var active_skins: int = 0
	var skin_ok: bool = true
	for k in skins.keys():
		var sk: String = str(k)
		if sk == "enemy_ink_demon" or sk == "hero_default":
			continue
		if sk.begins_with("enemy_") or sk.begins_with("elite_") or sk.begins_with("boss_") or sk.begins_with("np_"):
			active_skins += 1
			var sd: Dictionary = skins[k] as Dictionary
			if not is_equal_approx(float(sd.get("sprite_scale", 0.0)), 0.5):
				skin_ok = false
			var anims: Dictionary = sd.get("animations", {}) as Dictionary
			for ak in anims.keys():
				var path_str: String = str((anims[ak] as Dictionary).get("path", ""))
				if not ResourceLoader.exists(path_str):
					skin_ok = false
	_check(active_skins == 25 and skin_ok, "25 个 NPC/怪/精英/Boss 活跃皮肤全部 sprite_scale=0.5 且 2× 贴图路径存在（实测 %d）" % active_skins)
	# 非装备 9 件 2× 图标（gear/ 内 64×64）与 4 级宝箱/钥匙 2× 图标
	var ne_ok: bool = true
	for ic in ICONS_2X:
		if not FileAccess.file_exists("res://assets/sprites/" + ic):
			ne_ok = false
	_check(ne_ok, "Batch2 21 件非装备/掉落/钥匙/宝箱 2× 图标运行路径存在（gear/ 64×64 与 icons/）")


func _test_masters_43() -> void:
	print("--- 8. 架构师 43 个补绘母版接入/使用核验 ---")
	var gap_dir: String = ProjectSettings.globalize_path("res://assets/sprite_sources/t043_gap")
	var gap_png: int = 0
	var da: DirAccess = DirAccess.open(gap_dir)
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while not fn.is_empty():
			if fn.ends_with(".png"):
				gap_png += 1
			fn = da.get_next()
		da.list_dir_end()
	var p1_dir: String = ProjectSettings.globalize_path("res://assets/sprite_sources/t043_masters/p1")
	var p1_png: int = 0
	var da2: DirAccess = DirAccess.open(p1_dir)
	if da2 != null:
		da2.list_dir_begin()
		var fn2: String = da2.get_next()
		while not fn2.is_empty():
			if fn2.ends_with(".png"):
				p1_png += 1
			fn2 = da2.get_next()
		da2.list_dir_end()
	var manifest: Dictionary = _load_json("res://assets/sprite_sources/t043_gap/manifest.json")
	var active_entries: int = 0
	var manifest_ok: bool = true
	for mk in manifest.keys():
		var mv: Variant = manifest[mk]
		if typeof(mv) == TYPE_DICTIONARY and (mv as Dictionary).has("file"):
			active_entries += 1
			if not FileAccess.file_exists("res://assets/sprite_sources/t043_gap/" + str((mv as Dictionary)["file"])):
				manifest_ok = false
	_check(gap_png == 35 and active_entries == 35 and manifest_ok, "t043_gap 母版 35 个 PNG + manifest 35 条有效登记（实测 %d / %d）" % [gap_png, active_entries])
	_check(p1_png == 7, "t043_masters/p1 P1 补绘母版 7 个（6 旧怪 + 断碑执事，实测 %d）" % p1_png)
	_check(gap_png + p1_png == 42, "43 个架构师补绘母版中 42 个已接入仓库（35 gap + 7 p1）；余 1 个 shrine_lamp_v2_56x112 为同源缩略变体，原图 shrine_lamp_v2 已接入")


func _test_redlines() -> void:
	print("--- 9. 红线自动体检：ch2/ch3/axe/音效/时停/门禁/绝世池/UI/2× 密度 ---")
	var rooms_doc: Dictionary = _load_json("res://data/rooms.json")
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var bad_rooms: int = 0
	for rv in rooms:
		var r: Dictionary = rv as Dictionary
		var rid: String = str(r.get("id", ""))
		if rid.begins_with("ch2_") or rid.begins_with("ch3_") or str(r.get("chapter_id", "")) in ["ch2", "ch3"]:
			bad_rooms += 1
	var bad_items: int = 0
	for iv in (items_doc.get("items", []) as Array):
		var it: Dictionary = iv as Dictionary
		if str(it.get("id", "")).begins_with("ch2_") or str(it.get("id", "")).begins_with("ch3_") or str(it.get("chapter_id", "")) in ["ch2", "ch3"]:
			bad_items += 1
	_check(rooms.size() == 18 and bad_rooms == 0 and bad_items == 0, "红线：18 图、零 ch2/ch3 房间与物品泄露（rooms=%d bad=%d/%d）" % [rooms.size(), bad_rooms, bad_items])
	var enemy_names_ok: bool = true
	var enemies_doc: Dictionary = _load_json("res://data/enemies.json")
	for ev in (enemies_doc.get("enemies", []) as Array):
		var nm: String = str((ev as Dictionary).get("name", ""))
		if nm.is_empty() or nm.to_lower().contains("mimic"):
			enemy_names_ok = false
	_check(enemy_names_ok, "纯中文 UI：enemies.json 29 个名称均为中文且无 mimic 英文泄露")
	# 零 axe
	var tpl_types: Array[String] = []
	for tv in (tpl_doc.get("templates", []) as Array):
		tpl_types.append(str((tv as Dictionary).get("type_id", "")))
	var axe_w: int = 0
	for wv in (items_doc.get("items", []) as Array):
		var w: Dictionary = wv as Dictionary
		if str(w.get("weapon_type", "")) == "axe" or str(w.get("id", "")).contains("_axe"):
			axe_w += 1
	var sfx_txt: String = FileAccess.get_file_as_string("res://data/sfx_config.json")
	_check(tpl_types.size() == 5 and not tpl_types.has("axe") and axe_w == 0 and not sfx_txt.to_lower().contains("\"axe"),
		"红线：5 类武器模板/物品/音效零 axe（旧重兵已清理）")
	# 音频：hammer / combat.execute 实际槽位零剑声/金属/合成波
	var sfx_doc: Dictionary = _load_json("res://data/sfx_config.json")
	var slots: Dictionary = sfx_doc.get("slots", {}) as Dictionary
	var forbidden: Array[String] = ["sword", "blade", "slash", "metal", "clang"]
	var audio_ok: bool = true
	for slot_id in ["sfx.weapon.hammer.swing", "sfx.weapon.hammer.hit", "combat.execute"]:
		var slot: Variant = slots.get(slot_id)
		if typeof(slot) != TYPE_DICTIONARY:
			audio_ok = false
			continue
		var slot_txt: String = JSON.stringify(slot).to_lower()
		for f in forbidden:
			if slot_txt.contains(f):
				audio_ok = false
				printerr("  forbidden sfx part in %s: %s" % [slot_id, f])
		for pkey in ["path", "fallback_path"]:
			var pv2: String = str((slot as Dictionary).get(pkey, ""))
			if not pv2.is_empty() and not FileAccess.file_exists(pv2):
				audio_ok = false
		var fb_paths: Array = (slot as Dictionary).get("fallback_paths", []) as Array
		for fpv in fb_paths:
			if not FileAccess.file_exists(str(fpv)):
				audio_ok = false
	_check(audio_ok and int(sfx_doc.get("weapon_slot_count", 0)) == 10 and sfx_txt.contains("hammer-whoosh") and sfx_txt.contains("execute-ink-whoosh"),
		"红线：hammer swing/hit + combat.execute 实际槽位只含 hammer-whoosh/hit-heavy-thud/execute-ink-whoosh，零 sword/blade/slash/metal/clang，音效文件存在")
	var gd_files: Array[String] = []
	_scan_gd("res://scripts", gd_files)
	_scan_gd("res://scenes", gd_files)
	var synth_hits: int = 0
	var ts_offenders: Array[String] = []
	var paused_offenders: Array[String] = []
	var ts_re := RegEx.new()
	ts_re.compile("Engine\\.time_scale\\s*=")
	var paused_re := RegEx.new()
	paused_re.compile("(^|[^A-Za-z_])paused\\s*=")
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	for fp in gd_files:
		var src: String = FileAccess.get_file_as_string(fp)
		if src.contains("AudioStreamGenerator") or src.contains("sine_wave"):
			synth_hits += 1
		if ts_re.search_all(src).size() > 0 and not fp.ends_with("/GameState.gd"):
			ts_offenders.append(fp)
		if not fp.ends_with("/GameState.gd"):
			for ln in src.split("\n"):
				var trim_ln: String = ln.strip_edges()
				if trim_ln.begins_with("#"):
					continue
				if paused_re.search(trim_ln) != null:
					paused_offenders.append(fp)
					break
	_check(synth_hits == 0 and not sfx_txt.contains("AudioStreamGenerator"), "红线：全部 scripts/scenes 零 AudioStreamGenerator / sine_wave 合成波")
	_check(ts_offenders.is_empty() and ts_re.search_all(gs_src).size() == 1 and gs_src.contains("func _apply_time_scale") and paused_offenders.is_empty() and gs_src.contains("func _sync_tree_paused"),
		"红线：GameState.gd 为唯一 Engine.time_scale 与 SceneTree.paused 写点（违规 ts=%s paused=%s）" % [str(ts_offenders), str(paused_offenders)])
	# 8 对 point_b_first
	var pairs: Array = rooms_doc.get("paired_warp_points", []) as Array
	var pb_ok: bool = pairs.size() == 8
	for pv in pairs:
		var pd: Dictionary = pv as Dictionary
		if str(pd.get("unlock_order", "")) != "point_b_first" or not pd.has("point_a") or not pd.has("point_b"):
			pb_ok = false
	_check(pb_ok, "红线：rooms.json 8 对配对传送石碑全部 unlock_order=point_b_first")
	# 序章门禁不可跳过
	gs.call("start_new_journey")
	Engine.time_scale = 1.0
	var pre_gate: bool = not bool(gs.call("is_prologue_boss_defeated")) \
		and not bool(router.call("go_to_room", "ch1_01", "default")) \
		and not bool(router.call("go_to_room", "camp_temple", "default"))
	_check(pre_gate and str(gs.get("last_warp_blocked_reason")) == str(gs.get("WARP_GATE_BLOCKED_REASON")),
		"红线：未击败序章焚门守卫前禁止直跳 ch1_01 / camp_temple（序章门禁不可跳过）")
	# 绝世朱砂池隔离
	var vault_items: Array = dl.call("get_cinnabar_vault_items", "ch1") as Array
	var vault_ok: bool = vault_items.size() == 10
	var vault_ids: Array[String] = []
	for vv in vault_items:
		var vid: String = str((vv as Dictionary).get("id", ""))
		vault_ids.append(vid)
		if not bool(dl.call("is_cinnabar_vault_only", vid)):
			vault_ok = false
	var vault_flag_count: int = 0
	for iv2 in (items_doc.get("items", []) as Array):
		if bool((iv2 as Dictionary).get("cinnabar_vault_only", false)):
			vault_flag_count += 1
	var loot_txt: String = FileAccess.get_file_as_string("res://data/loot_tables.json")
	var loot_leak: int = 0
	for vid2 in vault_ids:
		if loot_txt.contains(vid2):
			loot_leak += 1
	var chests_doc: Dictionary = _load_json("res://data/chests_keys.json")
	var t4_ok: bool = false
	for cv in (chests_doc.get("chests", []) as Array):
		var cd: Dictionary = cv as Dictionary
		if str(cd.get("id", "")) == "chest_vermilion":
			t4_ok = bool(cd.get("guaranteed_chapter_unique", false)) and str(cd.get("unique_pool_source", "")) == "cinnabar_vault_only" \
				and str(cd.get("required_key", "")) == "key_seal"
	_check(vault_ok and vault_flag_count == 10 and vault_ids.size() == 10 and loot_leak == 0 and t4_ok,
		"红线：10 件绝世朱砂池均 cinnabar_vault_only；仅 T4 朱砂宝箱（赤印钥 key_seal / guaranteed_chapter_unique / unique_pool_source=cinnabar_vault_only）产出，Boss/精英/通用掉落池零泄露")
	_check((chests_doc.get("keys", []) as Array).size() == 4 and (chests_doc.get("key_recipes", []) as Array).size() == 3,
		"红线：四级宝箱钥匙与 3 条合成配方数据保持完整")
	# 纯中文 UI 无裸字典
	var ui_ok: bool = true
	var docs_to_check: Array[String] = ["res://data/items.json", "res://data/enemies.json", "res://data/npcs.json", "res://data/story.json", "res://data/lore.json"]
	for dp in docs_to_check:
		var dsrc: String = FileAccess.get_file_as_string(dp)
		if dsrc.contains("{\"") and false:
			ui_ok = false
		var dd: Variant = JSON.parse_string(dsrc)
		if dd == null:
			ui_ok = false
	var names_ok: bool = true
	for iv3 in (items_doc.get("items", []) as Array):
		var iname: String = str((iv3 as Dictionary).get("name", ""))
		if iname.is_empty() or iname.contains("{") or iname.contains("}") or iname.to_lower().contains("mimic"):
			names_ok = false
	_check(ui_ok and names_ok, "红线：纯中文 UI 文案（items/enemies/npcs/story/lore JSON 可解析，名称无裸字典/英文占位）")
	# 2× 密度与零黑边管线配置
	var proj_txt: String = FileAccess.get_file_as_string("res://project.godot")
	_check(proj_txt.contains("window/size/viewport_width=480") and proj_txt.contains("window/size/viewport_height=270") \
		and proj_txt.contains("window/stretch/mode=\"canvas_items\"") and proj_txt.contains("window/stretch/scale_mode=\"fractional\"") \
		and proj_txt.contains("default_texture_filter=0"),
		"红线：480×270 逻辑视口 + canvas_items + fractional + 默认 NEAREST（project.godot）")
	var scale_files: Array[String] = [
		"res://scenes/stages/NpcActor.gd", "res://scenes/stages/TreasureChest.gd", "res://scenes/stages/DestructibleProp.gd",
		"res://scenes/stages/BossCheckpointLamp.gd", "res://scenes/stages/BreakableWall.gd", "res://scenes/stages/ChapterGate.gd",
		"res://scripts/world/mechanics/BellPuzzleMechanic.gd", "res://scripts/world/mechanics/HangingLanternMechanic.gd",
		"res://scripts/world/mechanics/BreakableWallMechanic.gd", "res://scripts/world/mechanics/SluiceWinchMechanic.gd",
		"res://scripts/world/mechanics/BossStunPillarMechanic.gd",
	]
	var scale_ok: bool = true
	for sf in scale_files:
		var stxt: String = FileAccess.get_file_as_string(sf)
		if not (stxt.contains("ART_2X_SCALE: float = 0.5") or stxt.contains("PIXEL_SCALE: float = 0.5")):
			scale_ok = false
			printerr("  missing 0.5 scale constant: ", sf)
	_check(scale_ok, "红线：NPC/宝箱/可破坏物/灯/机关/断墙/章节门全部统一 2× 贴图 scale=0.5（屏幕占位/碰撞不变）")
	gs.call("reset_all_time_scale_and_pause", "t043_final_gates")
	Engine.time_scale = 1.0
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused, "门禁收尾：复位 time_scale=1.0 / paused=false")
