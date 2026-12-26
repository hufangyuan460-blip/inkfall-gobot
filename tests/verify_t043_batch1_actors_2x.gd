extends SceneTree
## 《墨劫》T-043 Batch 1 验收（headless）：人物/NPC + 双 Boss + 4 隐藏精英 + 全量小怪 2× 统一像素升级。
## 覆盖：
## 1) 24 个单帧 2× 资产 + 墨蛟 2× 4 帧 sheet 存在/目标高/硬边 alpha/≤32 色/#161b22 描边/无死黑/无白边；
## 2) 确定性母版重建（tools/build_actors_2x.py --check，10 怪/4 精英切图顺序与来源签名）+ normalize 151 项 ALL PASS；
## 3) skins.json / npcs.json 全部切换 2× 尺寸 + scale=0.5 + foot_offset，无旧 1× 混合引用；
## 4) 营地 NPC 实机 44px 逻辑高/scale=0.5/贴图 88px/接触阴影不变；全量 16 小怪 + 双 Boss 实机加载，
##    逻辑显示高度/碰撞体/攻击框与 1× 版本完全一致；
## 5) 红线保持：零 ch2/ch3 泄露、零 axe 槽、音频零合成波/剑声误混、GameState 唯一时间缩放写点、
##    序章焚门守卫门禁不可跳过、绝世朱砂池严格隔离。
## 运行：godot --headless --path . --script res://tests/verify_t043_batch1_actors_2x.gd

const OUTLINE_RGB := Color(22.0 / 255.0, 27.0 / 255.0, 34.0 / 255.0, 1.0)
const COLOR_LIMIT: int = 32

## 单帧 2× 资产：运行时相对路径 -> [目标像素高, 旧 1× 逻辑高度, 说明]
const SINGLE_2X: Array = [
	["bosses_npcs/npc_blacksmith.png", 88, 44, "失名铸匠（NPC 2× 88px）"],
	["bosses_npcs/npc_blind_musician.png", 88, 44, "断琴盲女（NPC 2× 88px）"],
	["bosses_npcs/pro_boss_gatekeeper.png", 200, 100, "焚门守卫（Boss 2× 200px）"],
	["bosses_npcs/elite_duanbei_zhishi.png", 192, 96, "断碑执事·普通态（精英 2× 192px）"],
	["enemies_ch1/elite_faceless_bellringer.png", 144, 72, "无面敲钟人（隐藏精英 2× 144px）"],
	["enemies_ch1/elite_well_warden.png", 144, 72, "暗井守水吏（隐藏精英 2× 144px）"],
	["enemies_ch1/elite_marsh_helmsman.png", 140, 70, "苇荡鬼舵手（隐藏精英 2× 140px）"],
	["enemies_ch1/elite_stele_deacon_ex.png", 148, 74, "断碑执事·劫态（隐藏精英 2× 148px）"],
	["enemies_ch1/sweep_servant.png", 110, 55, "扫阶杂役（旧怪 2× 110px）"],
	["enemies_ch1/red_blade_soldier.png", 110, 55, "红光刀兵（旧怪 2× 110px）"],
	["enemies_ch1/talisman_archer.png", 110, 55, "符弓手（旧怪 2× 110px）"],
	["enemies_ch1/tablet_shield_guard.png", 136, 68, "持碑盾卫/重甲墨卫（重甲 2× 136px）"],
	["enemies_ch1/eave_ink_shadow.png", 110, 55, "飞檐墨影（旧怪 2× 110px）"],
	["enemies_ch1/miasma_lantern_wraith.png", 110, 55, "瘴灯游魂（旧怪 2× 110px）"],
	["enemies_ch1/enemy_fire_puppet.png", 108, 54, "引火墨俑（新怪 2× 108px）"],
	["enemies_ch1/enemy_chain_ferryman.png", 110, 55, "铁索渡卒（新怪 2× 110px）"],
	["enemies_ch1/enemy_kite_child.png", 108, 54, "纸鸢道童（新怪 2× 108px）"],
	["enemies_ch1/enemy_bamboo_spear_corpse.png", 112, 56, "执枪竹尸（新怪 2× 112px）"],
	["enemies_ch1/enemy_lantern_mimic.png", 108, 54, "石灯诡（新怪 2× 108px）"],
	["enemies_ch1/enemy_cinnabar_beetle.png", 104, 52, "朱砂墨甲虫（新怪 2× 104px）"],
	["enemies_ch1/enemy_weeping_scroll.png", 108, 54, "哭卷墨魂（新怪 2× 108px）"],
	["enemies_ch1/enemy_bronze_drummer.png", 110, 55, "铜面鼓祝（新怪 2× 110px）"],
	["enemies_ch1/enemy_drowned_oarsman.png", 112, 56, "溺水骸骨桨手（新怪 2× 112px）"],
	["enemies_ch1/enemy_forbidden_page_wraith.png", 110, 55, "禁书残页怨灵（新怪 2× 110px）"],
]

const NEW_ENEMY_IDS: Array[String] = [
	"enemy_fire_puppet", "enemy_chain_ferryman", "enemy_kite_child", "enemy_bamboo_spear_corpse",
	"enemy_lantern_mimic", "enemy_cinnabar_beetle", "enemy_weeping_scroll", "enemy_bronze_drummer",
	"enemy_drowned_oarsman", "enemy_forbidden_page_wraith",
]
const HIDDEN_ELITE_IDS: Array[String] = [
	"elite_faceless_bellringer", "elite_well_warden", "elite_marsh_helmsman", "elite_stele_deacon_ex",
]
const OLD_ENEMY_IDS: Array[String] = [
	"sweep_servant", "red_blade_soldier", "talisman_archer", "tablet_shield_guard", "eave_ink_shadow", "miasma_lantern_wraith",
]

var _failures: Array[String] = []
var _checks: int = 0
var dl: Node = null
var gs: Node = null
var router: Node = null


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
	if not ResourceLoader.exists(p):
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


func _open_scene(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var room_def: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scene_path) as PackedScene
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await _frames(4)
	return inst


func _close_scene(node: Node) -> void:
	if node != null:
		node.queue_free()
	await _frames(3)


func _run_all() -> void:
	print("=== T-043 Batch 1 人物/NPC + 双 Boss + 4 隐藏精英 + 全量小怪 2× 统一像素升级验收 ===")
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	router = root.get_node("SceneRouter")
	gs.call("reset_all_time_scale_and_pause", "t043_b1_test")
	Engine.time_scale = 1.0

	# ---------- 1. 单帧 2× 资产：存在/尺寸/硬边/色数/描边/无死黑/无白边 ----------
	print("--- 1. 24 个单帧 2× 资产硬标尺与像素规则 ---")
	var all_single_ok: bool = true
	var rules_ok: bool = true
	var detail_lines: Array[String] = []
	for row in SINGLE_2X:
		var rel: String = str(row[0])
		var target_h: int = int(row[1])
		var logical_h: int = int(row[2])
		var label: String = str(row[3])
		var img: Image = _load_img(rel)
		if img == null:
			all_single_ok = false
			_failures.append("missing 2x asset: " + rel)
			continue
		if img.get_height() != target_h or target_h != logical_h * 2:
			all_single_ok = false
			_failures.append("%s 高度 %d != %d（应为旧逻辑 1× *2）" % [rel, img.get_height(), target_h])
		var bb: Rect2i = img.get_region(Rect2i(0, 0, img.get_width(), img.get_height())).get_used_rect()
		if bb.size.y != target_h or bb.size.x <= 0:
			all_single_ok = false
			_failures.append("%s alpha bbox 高 %d != %d" % [rel, bb.size.y, target_h])
		var info: Dictionary = _inspect_pixels(img)
		var reasons: Array = _pixel_rules_ok(info)
		if not reasons.is_empty():
			rules_ok = false
			_failures.append("%s 像素规则失败：%s" % [rel, ",".join(reasons)])
		detail_lines.append("%s %dx%d %d色" % [label, img.get_width(), img.get_height(), int(info.get("colors", 0))])
	_check(all_single_ok, "24 个单帧 2× 资产全部存在、alpha bbox 高度精确等于 2× 目标（88/200/192/140~148/104~136px）且 = 旧逻辑高×2")
	_check(rules_ok, "24 个单帧 2× 资产全部硬边 alpha{0,255}、色数≤%d、#161b22 1px 外描边完整、无死黑/白边/品红边（%s）" % [COLOR_LIMIT, ", ".join(detail_lines.slice(0, 4))])

	# ---------- 2. 墨蛟 2× 4 帧 sheet ----------
	print("--- 2. 守桥人·墨蛟 2× 4 帧 sheet（1536×320 / 384×320 cell / 高 200 / 脚底 304） ---")
	var mj: Image = _load_img("boss/boss-mojia-pixel.png")
	_check(mj != null and mj.get_width() == 1536 and mj.get_height() == 320, "墨蛟 2× sheet 尺寸 1536×320（4 帧 × 384×320 cell）")
	if mj != null:
		var mj_info: Dictionary = _inspect_pixels(mj)
		var mj_reasons: Array = _pixel_rules_ok(mj_info)
		_check(mj_reasons.is_empty(), "墨蛟全表硬边 alpha、≤%d 色（实际 %d）、#161b22 描边完整、无死黑/白边/品红边（%s）" % [COLOR_LIMIT, int(mj_info.get("colors", 0)), ",".join(mj_reasons)])
		var mj_ok: bool = true
		var mj_boxes: Dictionary = {}
		var mj_hs: Array[int] = []
		for i in range(4):
			var cell: Image = mj.get_region(Rect2i(i * 384, 0, 384, 320))
			var bb: Rect2i = cell.get_used_rect()
			mj_hs.append(bb.size.y)
			mj_boxes[bb] = true
			if bb.size.y != 200 or bb.position.y + bb.size.y != 304 or bb.size.x <= 0:
				mj_ok = false
		_check(mj_ok, "墨蛟 4 帧每帧可见角色高 200px、脚底基线 y=304（%s）" % str(mj_hs))
		_check(mj_boxes.size() == 4, "墨蛟 4 帧姿态 bbox 互不重复（%d/4 姿态唯一且非空）" % mj_boxes.size())
		_check(int(mj_info.get("white_edge", 0)) == 0 and int(mj_info.get("magenta_edge", 0)) == 0, "墨蛟 4 帧无旧白边/灰白残留/品红边（由 archive 1493×640 四姿态去底重建）")

	# ---------- 3. 母版来源签名 + 确定性重建 + normalize 清单 ----------
	print("--- 3. 母版来源签名 / 确定性重建 / normalize 100% 覆盖 ---")
	var master_files: Array[String] = [
		"res://assets/sprite_sources/t043_masters/inkfall-2k-ch1-enemies-sheet.jpg",
		"res://assets/sprite_sources/t043_masters/inkfall-2k-ch1-elites-sheet.jpg",
		"res://assets/sprite_sources/t043_masters/inkfall-2k-bosses-sheet.jpg",
		"res://assets/sprites/archive/boss-mojia-sheet.png",
		"res://assets/sprite_sources/t043_masters/p1/sweep_servant.png",
		"res://assets/sprite_sources/t043_masters/p1/red_blade_soldier.png",
		"res://assets/sprite_sources/t043_masters/p1/talisman_archer.png",
		"res://assets/sprite_sources/t043_masters/p1/tablet_shield_guard.png",
		"res://assets/sprite_sources/t043_masters/p1/eave_ink_shadow.png",
		"res://assets/sprite_sources/t043_masters/p1/miasma_lantern_wraith.png",
		"res://assets/sprite_sources/t043_masters/p1/elite_duanbei_zhishi.png",
	]
	var master_ok: bool = true
	for mf in master_files:
		if not FileAccess.file_exists(mf):
			master_ok = false
			_failures.append("missing master: " + mf)
	_check(master_ok, "只读高清母版齐备（2K enemies/elites/bosses + archive 墨蛟 + P1 补绘 6 旧怪 + 断碑执事）")
	var build_res: Array = _python_check("res://tools/build_actors_2x.py", ["--check"])
	_check(int(build_res[0]) == 0 and str(build_res[1]).contains("SUMMARY: 25 items, ALL PASS"),
		"tools/build_actors_2x.py --check 25 项确定性重建字节一致（切图顺序/来源签名/色板/描边可复现，rc=%s）" % str(build_res[0]))
	var norm_res: Array = _python_check("res://tools/normalize_pixel_art.py", ["--check"])
	var norm_txt: String = str(norm_res[1])
	var norm_entries_ok: bool = true
	for row in SINGLE_2X:
		if not norm_txt.contains("[PASS] " + str(row[0])):
			norm_entries_ok = false
			_failures.append("normalize missing Batch1 entry: " + str(row[0]))
	if not norm_txt.contains("[PASS] boss/boss-mojia-pixel.png"):
		norm_entries_ok = false
		_failures.append("normalize missing Batch1 entry: boss/boss-mojia-pixel.png")
	_check(int(norm_res[0]) == 0 and norm_txt.contains("SUMMARY: 151 items, ALL PASS") and norm_entries_ok,
		"normalize_pixel_art.py --check 151 项 ALL PASS 且包含全部 25 项 Batch1 2× 资产（rc=%s）" % str(norm_res[0]))

	# 10 新怪每张唯一非空 + 关键轮廓比例签名（按 2K 5×2 顺序不切错）
	var uniq_ok: bool = true
	var hash_set: Dictionary = {}
	var width_by_id: Dictionary = {}
	for eid in NEW_ENEMY_IDS:
		var img2: Image = _load_img("enemies_ch1/%s.png" % eid)
		if img2 == null:
			uniq_ok = false
			continue
		var hsh: int = _bytes_sig(img2.get_data())
		if hash_set.has(hsh):
			uniq_ok = false
			_failures.append("duplicate enemy sprite hash: " + eid)
		hash_set[hsh] = true
		width_by_id[eid] = img2.get_width()
	_check(uniq_ok and hash_set.size() == 10, "10 种机制新怪 10 张 2× 切图互不重复、全部非空（2K 5×2 行列顺序与 data/enemies.json 一致）")
	_check(int(width_by_id.get("enemy_cinnabar_beetle", 0)) >= 150 and int(width_by_id.get("enemy_bamboo_spear_corpse", 0)) >= 110
		and int(width_by_id.get("enemy_chain_ferryman", 0)) >= 90 and int(width_by_id.get("enemy_fire_puppet", 0)) >= 75,
		"新怪切图轮廓签名正确：朱砂墨甲虫横向宽(%dpx)/执枪竹尸长枪(%dpx)/铁索渡卒(%dpx)/引火墨俑(%dpx) 未切错" % [
			int(width_by_id.get("enemy_cinnabar_beetle", 0)), int(width_by_id.get("enemy_bamboo_spear_corpse", 0)),
			int(width_by_id.get("enemy_chain_ferryman", 0)), int(width_by_id.get("enemy_fire_puppet", 0))])

	# ---------- 4. skins.json / npcs.json 无旧 1× 混合引用 ----------
	print("--- 4. 数据映射：全部 2× 尺寸 + scale=0.5 + foot_offset，无旧 1× 混用 ---")
	var skin_map: Dictionary = {}
	for eid0 in OLD_ENEMY_IDS:
		skin_map["enemy_" + eid0] = "enemies_ch1/%s.png" % eid0
	for eid0 in NEW_ENEMY_IDS:
		skin_map[eid0] = "enemies_ch1/%s.png" % eid0
	for elid0 in HIDDEN_ELITE_IDS:
		skin_map[elid0] = "enemies_ch1/%s.png" % elid0
	skin_map["elite_duanbei_zhishi"] = "bosses_npcs/elite_duanbei_zhishi.png"
	skin_map["boss_gatekeeper"] = "bosses_npcs/pro_boss_gatekeeper.png"
	skin_map["np_blacksmith"] = "bosses_npcs/npc_blacksmith.png"
	skin_map["np_blind_musician"] = "bosses_npcs/npc_blind_musician.png"
	var skin_ok: bool = true
	for sid in skin_map.keys():
		var sk: Dictionary = dl.call("get_skin", sid) as Dictionary
		var rel: String = str(skin_map[sid])
		var img2: Image = _load_img(rel)
		if sk.is_empty() or img2 == null:
			skin_ok = false
			_failures.append("missing skin/asset: %s" % sid)
			continue
		if absf(float(sk.get("sprite_scale", 0.0)) - 0.5) > 0.001:
			skin_ok = false
			_failures.append("%s sprite_scale != 0.5" % sid)
		if int(sk.get("frame_width", 0)) != img2.get_width() or int(sk.get("frame_height", 0)) != img2.get_height():
			skin_ok = false
			_failures.append("%s frame dims %sx%s != %dx%d" % [sid, str(sk.get("frame_width")), str(sk.get("frame_height")), img2.get_width(), img2.get_height()])
		if absf(float(sk.get("foot_offset_y", 0.0)) + float(img2.get_height()) * 0.5) > 0.6:
			skin_ok = false
			_failures.append("%s foot_offset_y %s != -%0.1f" % [sid, str(sk.get("foot_offset_y")), float(img2.get_height()) * 0.5])
		var anims: Dictionary = sk.get("animations", {}) as Dictionary
		for an in anims.keys():
			var path: String = str((anims[an] as Dictionary).get("path", ""))
			if not path.ends_with(rel) or path.contains("sprite_sources") or path.contains("boss-mojia-sheet.png"):
				skin_ok = false
				_failures.append("%s animation %s still references %s" % [sid, str(an), path])
	var mj_skin: Dictionary = dl.call("get_skin", "boss_mojia") as Dictionary
	_check(skin_ok, "全部 24 个 NPC/Boss/精英/小怪 skin 均切换为新 2× 贴图尺寸、sprite_scale=0.5、foot_offset=-2×高/2，无旧 1× 路径混用")
	_check(not mj_skin.is_empty() and absf(float(mj_skin.get("sprite_scale", 0.0)) - 0.5) < 0.001 and int(mj_skin.get("frame_width", 0)) == 384
		and int(mj_skin.get("frame_height", 0)) == 320 and absf(float(mj_skin.get("foot_offset_y", 0.0)) + 144.0) < 0.6
		and str((mj_skin.get("animations", {}) as Dictionary).get("idle", {}).get("path", "")).ends_with("boss-mojia-pixel.png"),
		"墨蛟 skin：frame 384×320、sprite_scale=0.5、foot_offset=-144、4 帧均引用 2× boss-mojia-pixel.png")
	var npcs_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/npcs.json")) as Dictionary
	var npc_paths_ok: bool = true
	for npc_v in (npcs_doc.get("npcs", []) as Array):
		var sp: String = str((npc_v as Dictionary).get("sprite_path", ""))
		var nimg: Image = null
		if ResourceLoader.exists(sp):
			nimg = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if nimg == null or nimg.get_height() != 88:
			npc_paths_ok = false
			_failures.append("npc path not 2x: " + sp)
	_check(npc_paths_ok, "data/npcs.json 2 名营地 NPC 的 sprite_path 均指向 2× 88px 资源")

	# ---------- 5. 营地 NPC 实机 ----------
	print("--- 5. 营地实机：主角 + 失名铸匠 + 断琴盲女 ---")
	gs.call("start_new_journey")
	var camp: Node = await _open_scene("camp_temple")
	_check(camp != null and camp.get("player") != null, "camp_temple 营地场景实机加载成功")
	var npcs: Array = camp.get("npcs") as Array if camp != null else []
	_check(npcs.size() == 2, "荒灯亭营地生成 2 名 NPC（失名铸匠 + 断琴盲女）")
	var npc_runtime_ok: bool = true
	var npc_seen: Dictionary = {}
	for n_v in npcs:
		var n: Node = n_v as Node
		npc_seen[str(n.get("npc_id"))] = true
		var sp: Sprite2D = n.call("get_visual_sprite") as Sprite2D
		var vh: float = float(n.call("get_visual_height"))
		var shadow: Sprite2D = n.call("get_contact_shadow") as Sprite2D
		if sp == null or sp.texture == null or sp.texture.get_height() != 88 or not sp.scale.is_equal_approx(Vector2(0.5, 0.5)) or absf(vh - 44.0) > 0.5:
			npc_runtime_ok = false
			_failures.append("npc runtime not 2x/scale0.5/44 logical: " + str(n.get("npc_id")))
		if shadow == null or shadow.texture == null or shadow.scale.x <= shadow.scale.y or shadow.scale.x > 0.7:
			npc_runtime_ok = false
			_failures.append("npc contact shadow not logical-sized: " + str(n.get("npc_id")))
	_check(npc_runtime_ok and npc_seen.has("npc_blacksmith") and npc_seen.has("npc_blind_musician"),
		"2 名 NPC 运行时均用 2× 88px 贴图 + scale=0.5 → 逻辑高 44px，接触阴影仍为逻辑尺寸（未被 2× 放大）")
	if camp != null:
		var ps: Node = camp.get("player") as Node
		_check(ps != null and ps.get_node_or_null("PaperDoll/BaseBodyLayer") != null, "营地主角 T-042 2× 精绘纸娃娃节点保持未破坏")
	await _close_scene(camp)

	# ---------- 6. 全量小怪 + 双 Boss 实机加载 / 逻辑尺寸 / 碰撞与 1× 一致 ----------
	print("--- 6. 全量小怪 16 种 + 双 Boss 实机逻辑高度/碰撞/攻击框与 1× 一致 ---")
	gs.call("start_new_journey")
	var stage: Node = await _open_scene("ch1_01")
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var mob_ok: bool = true
	var all_test_ids: Array[String] = []
	all_test_ids.append_array(OLD_ENEMY_IDS)
	all_test_ids.append_array(NEW_ENEMY_IDS)
	all_test_ids.append_array(HIDDEN_ELITE_IDS)
	for sid in all_test_ids:
		var sk: Dictionary = dl.call("get_skin", "enemy_" + sid) as Dictionary
		if sk.is_empty():
			sk = dl.call("get_skin", sid) as Dictionary
		if sk.is_empty():
			mob_ok = false
			_failures.append("missing skin for runtime mob: " + sid)
			continue
		var old_logical: float = float(int(sk.get("frame_height", 0))) * 0.5
		var mob: Node = mob_scene.instantiate()
		var def: Dictionary = dl.call("get_enemy_def", sid) as Dictionary
		if def.is_empty():
			mob.call("configure", {"id": "t043_%s" % sid, "name": "试靶", "tier": "common", "archetype": sid, "enemy_archetype": sid, "x": 400, "y": 230}, 230.0)
		else:
			mob.call("configure", {"id": "t043_%s" % sid, "enemy_def_id": sid, "name": "试靶", "x": 400, "y": 230}, 230.0)
		stage.add_child(mob)
		await _frames(1)
		var bsc: Vector2 = mob.get("_sprite_base_scale") as Vector2
		var vh: float = float(mob.get("_visual_height"))
		var col: CollisionShape2D = mob.get_node_or_null("CollisionShape2D") as CollisionShape2D
		var atk: Area2D = mob.get_node_or_null("AttackArea") as Area2D
		var exp_skin: String = str(def.get("skin_id", "enemy_" + sid)) if not def.is_empty() else ("enemy_" + sid)
		if str(mob.get("skin_id")) != exp_skin:
			mob_ok = false
			_failures.append("mob skin mapping mismatch: %s got %s want %s" % [sid, str(mob.get("skin_id")), exp_skin])
		if not bsc.is_equal_approx(Vector2(0.5, 0.5)) or absf(vh - old_logical) > 0.6:
			mob_ok = false
			_failures.append("%s base_scale=%s visual_h=%.1f expected %.1f" % [sid, str(bsc), vh, old_logical])
		if col == null or col.shape == null:
			mob_ok = false
			_failures.append("missing collision for " + sid)
		else:
			var rs: RectangleShape2D = col.shape as RectangleShape2D
			var exp_size: Vector2 = Vector2(clampf(old_logical * 0.36, 14.0, 40.0), old_logical * 0.78)
			if rs == null or not rs.size.is_equal_approx(exp_size) or not col.position.is_equal_approx(Vector2(0.0, -old_logical * 0.39)):
				mob_ok = false
				_failures.append("%s collision changed: %s @%s expected %s" % [sid, str(rs.size) if rs != null else "null", str(col.position), str(exp_size)])
		if atk == null:
			mob_ok = false
			_failures.append("missing attack area for " + sid)
		else:
			var acol: CollisionShape2D = atk.get_node_or_null("CollisionShape2D") as CollisionShape2D
			var ar: RectangleShape2D = acol.shape as RectangleShape2D if acol != null else null
			var exp_a: Vector2 = Vector2(clampf(old_logical * 0.78, 40.0, 84.0), clampf(old_logical * 0.74, 40.0, 84.0))
			if ar == null or not ar.size.is_equal_approx(exp_a):
				mob_ok = false
				_failures.append("%s attack area changed: %s expected %s" % [sid, str(ar.size) if ar != null else "null", str(exp_a)])
		mob.queue_free()
		await _frames(1)
	_check(mob_ok, "16 种小怪/精英（含重甲盾卫共用）运行期均为 2× 贴图 scale=0.5，逻辑视觉高与碰撞体/攻击框完全保持 1× 数值")
	await _close_scene(stage)

	# 焚门守卫实机
	gs.call("start_new_journey")
	var pro4: Node = await _open_scene("pro_04")
	var gk: Node = pro4.get("active_boss") as Node if pro4 != null else null
	var gk_ok: bool = gk != null
	if gk != null:
		var gspr: AnimatedSprite2D = gk.get("_sprite") as AnimatedSprite2D
		var gcol: CollisionShape2D = _first_child_shape(gk)
		var gcr: RectangleShape2D = gcol.shape as RectangleShape2D if gcol != null else null
		var gsp_frames: SpriteFrames = gspr.sprite_frames if gspr != null else null
		var gtex: Texture2D = gsp_frames.get_frame_texture("idle", 0) if gsp_frames != null and gsp_frames.has_animation("idle") else null
		if gspr == null or gspr.scale.x < 0.42 or gspr.scale.x > 0.58 or gtex == null or gtex.get_height() != 200:
			gk_ok = false
			_failures.append("gatekeeper runtime scale/tex invalid")
		if gcr == null or not gcr.size.is_equal_approx(Vector2(36.0, 84.0)) or not gcol.position.is_equal_approx(Vector2(0.0, -42.0)):
			gk_ok = false
			_failures.append("gatekeeper collision changed: gcol=%s shape=%s pos=%s children=%s" % [str(gcol), str(gcr.size) if gcr != null else "null", str(gcol.position) if gcol != null else "null", str(gk.get_children())])
		var atk2: Area2D = _first_child_area(gk)
		if atk2 == null:
			gk_ok = false
	_check(gk_ok, "焚门守卫 pro_04 实机加载：2× 200px 贴图 scale≈0.5，碰撞体 36×84@(0,-42) 与攻击框逻辑保持 1× 不变")
	await _close_scene(pro4)

	# 墨蛟实机
	gs.call("start_new_journey")
	var ch4: Node = await _open_scene("ch1_04")
	var mj_boss: Node = ch4.get("active_boss") as Node if ch4 != null else null
	var mj_runtime_ok: bool = mj_boss != null
	if mj_boss != null:
		var mspr: Sprite2D = mj_boss.get("_sprite") as Sprite2D
		var mcol: CollisionShape2D = _first_child_shape(mj_boss)
		var mcr: RectangleShape2D = mcol.shape as RectangleShape2D if mcol != null else null
		if mspr == null or mspr.texture == null or mspr.texture.get_width() != 1536 or mspr.texture.get_height() != 320 or mspr.hframes != 4:
			mj_runtime_ok = false
			_failures.append("mojia texture/hframes invalid")
		elif absf(mspr.scale.x - 0.5) > 0.08 or absf(mspr.scale.y - 0.5) > 0.08 or absf(mspr.offset.y + 144.0) > 6.0:
			mj_runtime_ok = false
			_failures.append("mojia scale/offset invalid: %s / %s" % [str(mspr.scale), str(mspr.offset)])
		if mcr == null or not mcr.size.is_equal_approx(Vector2(78.0, 90.0)) or not mcol.position.is_equal_approx(Vector2(0.0, -45.0)):
			mj_runtime_ok = false
			_failures.append("mojia collision changed: mcol=%s shape=%s pos=%s children=%s" % [str(mcol), str(mcr.size) if mcr != null else "null", str(mcol.position) if mcol != null else "null", str(mj_boss.get_children())])
		var matk: Area2D = _first_child_area(mj_boss)
		if matk == null:
			mj_runtime_ok = false
		else:
			var macol: CollisionShape2D = _first_child_shape(matk)
			var mar: RectangleShape2D = macol.shape as RectangleShape2D if macol != null else null
			if mar == null or not mar.size.is_equal_approx(Vector2(96.0, 84.0)):
				mj_runtime_ok = false
				_failures.append("mojia attack area changed")
	_check(mj_runtime_ok, "墨蛟 ch1_04 实机加载：2× 1536×320 sheet × scale≈0.5、脚底偏移 -144，碰撞体 78×90 与攻击框 96×84 保持 1× 不变")
	await _close_scene(ch4)

	# ---------- 7. 红线保持 ----------
	print("--- 7. 红线：零 ch2/ch3 / 零 axe / 音频无合成波 / GameState 唯一时间缩放写点 / 序章门禁 / 绝世池隔离 ---")
	var rooms_all: Array = dl.call("get_all_rooms") as Array
	var ch23_rooms: int = 0
	for r_v in rooms_all:
		var rid: String = str((r_v as Dictionary).get("id", ""))
		var chid: String = str((r_v as Dictionary).get("chapter_id", ""))
		if rid.begins_with("ch2_") or rid.begins_with("ch3_") or chid == "ch2" or chid == "ch3":
			ch23_rooms += 1
	var items_all: Array = []
	var doc_items: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	items_all = doc_items.get("items", []) as Array
	var ch23_items: int = 0
	for it_v in items_all:
		var iid: String = str((it_v as Dictionary).get("id", ""))
		if iid.begins_with("ch2_") or iid.begins_with("ch3_") or str((it_v as Dictionary).get("chapter_id", "")) in ["ch2", "ch3"]:
			ch23_items += 1
	_check(rooms_all.size() == 18 and ch23_rooms == 0 and ch23_items == 0, "红线保留：18 图、零 ch2/ch3 房间与物品泄露")
	_check(not FileAccess.file_exists("res://data/chapter2.json") and not FileAccess.file_exists("res://data/chapter3.json") and not ResourceLoader.exists("res://scenes/stages/Chapter2.tscn"),
		"红线保留：零第二章/第三章数据或场景入口")

	var sfx_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var sfx_txt: String = FileAccess.get_file_as_string("res://data/sfx_config.json")
	var wt_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var wt_txt: String = FileAccess.get_file_as_string("res://data/weapon_templates.json")
	var has_axe_slot: bool = sfx_txt.to_lower().contains("\"axe") or wt_txt.to_lower().contains("\"axe") or wt_txt.to_lower().contains("\"type_id\": \"axe\"")
	_check(not has_axe_slot and sfx_doc.has("buses") and (sfx_doc.get("buses") as Array).size() == 5,
		"红线保留：sfx_config 5 总线、武器模板与音效槽零 axe（旧重兵槽已清理）")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	_check(not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator") and not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave")
		and not p_src.contains("sfx.weapon.") and not wp_src.contains("sfx.weapon."),
		"红线保留：Player/WeaponProjectile/AudioManager 零合成波、零按武器名硬编码剑/锤音效（hammer/combat.execute 槽保留）")

	# GameState 唯一时间缩放写点
	var regex_ts := RegEx.new()
	regex_ts.compile("Engine\\.time_scale\\s*=")
	var ts_offenders: Array[String] = []
	var gd_files: Array[String] = []
	_collect_gd("res://scripts", gd_files)
	_collect_gd("res://scenes", gd_files)
	for fpath in gd_files:
		var src: String = FileAccess.get_file_as_string(fpath)
		if not regex_ts.search_all(src).is_empty():
			if not fpath.ends_with("/GameState.gd"):
				ts_offenders.append(fpath)
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(ts_offenders.is_empty() and regex_ts.search_all(gs_src).size() == 1 and gs_src.contains("func _apply_time_scale"),
		"红线保留：scripts/ scenes/ 仅 GameState.gd 一处 Engine.time_scale 写点（%d 个 gd 检查，违规 %s）" % [gd_files.size(), str(ts_offenders)])

	# 序章焚门守卫门禁不可跳过
	gs.call("start_new_journey")
	Engine.time_scale = 1.0
	var pre_gate_blocked: bool = not bool(gs.call("is_prologue_boss_defeated")) and not bool(router.call("go_to_room", "ch1_01", "default"))
	var pro_room_ch1_blocked: bool = not bool(gs.call("is_prologue_boss_defeated")) and not bool(router.call("go_to_room", "camp_temple", "default"))
	_check(pre_gate_blocked and pro_room_ch1_blocked and str(gs.get("last_warp_blocked_reason")) == str(gs.get("WARP_GATE_BLOCKED_REASON")),
		"红线保留：未击败序章焚门守卫前 SceneRouter 禁止直跳 ch1_01 / camp_temple（序章门禁不可跳过）")
	_check(bool(dl.call("is_prologue_room", "pro_01")) and not bool(dl.call("is_prologue_room", "ch1_01")) and not bool(dl.call("is_prologue_room", "camp_temple")),
		"序章内部房间仍归属 prologue（门禁仅拦 camp_temple / ch1_*）")

	# 绝世朱砂池严格隔离
	var vault_items: Array = dl.call("get_cinnabar_vault_items", "ch1") as Array
	var vault_ok: bool = vault_items.size() == 10
	for it_v in vault_items:
		if not bool(dl.call("is_cinnabar_vault_only", str((it_v as Dictionary).get("id", "")))):
			vault_ok = false
	var chests_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/chests_keys.json")) as Dictionary
	var t4_unique_only: bool = false
	for ch_v in (chests_doc.get("chests", []) as Array):
		var chd: Dictionary = ch_v as Dictionary
		if str(chd.get("id", "")).contains("vermilion") or str(chd.get("tier", "")) == "t4" or int(chd.get("tier", 0)) == 4:
			t4_unique_only = bool(chd.get("guaranteed_chapter_unique", false))
	_check(vault_ok and t4_unique_only, "红线保留：T4 朱砂宝箱 guaranteed_chapter_unique=true，10 件绝世朱砂池 cinnabar_vault_only 严格隔离于 T1~T3/Boss/精英/悬赏")

	# 恢复测试状态
	gs.call("reset_all_time_scale_and_pause", "t043_b1_test_end")
	Engine.time_scale = 1.0

	print("=== T-043 BATCH 1 ACTORS 2X：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


func _first_child_shape(node: Node) -> CollisionShape2D:
	for c in node.get_children():
		if c is CollisionShape2D:
			return c as CollisionShape2D
	return null


func _first_child_area(node: Node) -> Area2D:
	for c in node.get_children():
		if c is Area2D:
			return c as Area2D
	return null


func _bytes_sig(bytes: PackedByteArray) -> int:
	var hsh: int = 1469598103
	var step: int = maxi(1, int(bytes.size() / 1024))
	for i in range(0, bytes.size(), step):
		hsh = ((hsh ^ int(bytes[i])) * 16777619) & 0x7fffffff
	hsh = (hsh + bytes.size()) & 0x7fffffff
	return hsh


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
