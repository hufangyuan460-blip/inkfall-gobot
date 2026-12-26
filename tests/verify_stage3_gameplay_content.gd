extends SceneTree
## 《墨劫》T-040 阶段 3 专项全量验收：
## 1) 2K 切片（10 新机制怪 / 4 隐藏精英 / 5 绝世朱砂武器含实心握柄 / 5 朱砂防具饰品 / 4 级宝箱与赤印钥 / 4 套 2K 纸娃娃）与宝箱 UI/世界接入；
## 2) 纯 JSON 内容池（10 新机制怪、4 隐藏精英持久化、>=36 第一章装备覆盖 5 模板×5 稀有度+遗言留白、>=14 第一章残碑、零 ch2_* / 零 axe / 零 mimics）；
## 3) 掉落池绝对隔离（绝世朱砂池 100% 仅由 T4 朱砂宝箱+赤印钥产出，Boss/精英/T1~T3 箱/悬赏零越界）；
## 4) 6 套可玩循环实机闭环：
##    ① 残页摹写（锁 1 条词条重洗 + 重洗后焦点原地停留绝不跳去离开）
##    ② 劫墨蚀度（0~3 档敌强/掉率/遗言池/葫芦联动 + HUD 角标零重叠 + 存读档）
##    ③ 断琴盲女 6 项微悬赏（实时追踪 + 领赏唯一饰品与符文 + 存读档）
##    ④ 渡口试炼（ch1_03 & ch1_11 可重复 3 波竞技场 + 碎片 3→1 合炼赤印钥）
##    ⑤ 环境交互闭环（三声叩钟联动悬赏、暗室朱砂宝箱与残碑）
##    ⑥ 阴阳墨盘双极共鸣阈值 + 6 个真正改变释放形态的墨技符文变体；
## 5) 静态红线守卫（唯一时间缩放写者 / 零武器硬编码 / 零剑声误混 / 零合成正弦波 / 高清纯中文 UI）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_stage3_gameplay_content.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

const EXPECTED_ENEMY_IDS: Array[String] = [
	"enemy_fire_puppet",
	"enemy_chain_ferryman",
	"enemy_kite_child",
	"enemy_bamboo_spear_corpse",
	"enemy_lantern_mimic",
	"enemy_cinnabar_beetle",
	"enemy_weeping_scroll",
	"enemy_bronze_drummer",
	"enemy_drowned_oarsman",
	"enemy_forbidden_page_wraith",
]

const EXPECTED_ELITE_IDS: Array[String] = [
	"elite_faceless_bellringer",
	"elite_well_warden",
	"elite_marsh_helmsman",
	"elite_stele_deacon_ex",
]

const EXPECTED_CINNABAR_WEAPONS: Array[String] = [
	"res://assets/sprites/weapons_pixel/cinnabar_sword_pixel.png",
	"res://assets/sprites/weapons_pixel/cinnabar_spear_pixel.png",
	"res://assets/sprites/weapons_pixel/cinnabar_greatsword_pixel.png",
	"res://assets/sprites/weapons_pixel/cinnabar_hammer_pixel.png",
	"res://assets/sprites/weapons_pixel/cinnabar_dart_pixel.png",
]

const EXPECTED_LOOT_AND_CHESTS: Array[String] = [
	"res://assets/sprites/ui/icons/gear/icon_cinnabar_cloud_cloak.png",
	"res://assets/sprites/ui/icons/gear/icon_cinnabar_dragon_jade.png",
	"res://assets/sprites/ui/icons/gear/icon_cinnabar_iron_greaves.png",
	"res://assets/sprites/ui/icons/gear/icon_cinnabar_jade_crown.png",
	"res://assets/sprites/ui/icons/gear/icon_cinnabar_wraps.png",
	"res://assets/sprites/props/chests/chest_wood.png",
	"res://assets/sprites/props/chests/chest_cyan.png",
	"res://assets/sprites/props/chests/chest_amber.png",
	"res://assets/sprites/props/chests/chest_vermilion.png",
	"res://assets/sprites/ui/icons/key_cinnabar_seal_pixel.png",
]

var _checks: int = 0
var _failures: Array[String] = []
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var inv: Node = null
var lcs: Node = null
var cs: Node = null
var sbs: Node = null
var ask: Node = null
var room: Node = null


func _initialize() -> void:
	call_deferred("_run_all")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		printerr("[FAIL] ", label)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _reset_ch1_state() -> void:
	gs.call("start_new_journey", "camp_temple")
	gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
	gs.set("prologue_cleared", true)
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_ink_corruption_level", 0, false)
	gs.call("set_player_hp", int(gs.get("max_hp")))
	gs.call("refill_stamina")
	gs.call("refill_ink_intent")


func _open_room(room_id: String) -> Node:
	await _close_room()
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var rdoc: Dictionary = dl.call("get_room", room_id) as Dictionary
	var is_hub: bool = bool(rdoc.get("is_hub", false))
	var packed: PackedScene = load("res://scenes/camp/CampScene.tscn" if is_hub else "res://scenes/stages/StageScene.tscn") as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(6)
	return room


func _close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null


func _run_all() -> void:
	print("=== T-040 阶段 3 玩法内容与 6 套核心循环全量验收开始 ===")
	_backup_user()
	_clean_user()
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	lcs = root.get_node("LootChestSystem")
	cs = root.get_node("CraftingSystem")
	sbs = root.get_node("SkillBoardSystem")
	ask = root.get_node("ActiveSkillSystem")

	await _test_1_2k_assets_and_chests()
	await _test_2_content_pool_and_loot_isolation()
	await _test_3_mobs_and_elites_runtime()
	await _test_4_loop1_affix_lock_reforge_focus()
	await _test_5_loop2_ink_corruption()
	await _test_6_loop3_musician_bounties()
	await _test_7_loop4_ferry_trial_and_shards()
	await _test_8_loop5_env_mechanics_closure()
	await _test_9_loop6_yinyang_and_6_runes()
	await _test_10_static_redlines_and_hd_ui()

	await _close_room()
	_restore_user()
	print("=== T-040 阶段 3 验收结束：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


# ==================== 1. 统一像素化资产（怪/精英/朱砂武器/四级宝箱）校验 ====================
func _test_1_2k_assets_and_chests() -> void:
	print("--- 1. 统一像素化资产（怪/精英/朱砂武器/四级宝箱）校验 ---")
	var all_enemy_png_ok: bool = true
	for eid in EXPECTED_ENEMY_IDS:
		var p: String = "res://assets/sprites/enemies_ch1/%s.png" % eid
		if not ResourceLoader.exists(p) or load(p) == null:
			all_enemy_png_ok = false
	for elid in EXPECTED_ELITE_IDS:
		var p2: String = "res://assets/sprites/enemies_ch1/%s.png" % elid
		if not ResourceLoader.exists(p2) or load(p2) == null:
			all_enemy_png_ok = false
	_check(all_enemy_png_ok, "10 种机制新怪 + 4 名隐藏精英全部 14 张统一像素 PNG 存在且可加载")

	var wpn_solid_ok: bool = true
	for wp in EXPECTED_CINNABAR_WEAPONS:
		var tex: Texture2D = load(wp) as Texture2D
		if tex == null or tex.get_width() < 16 or tex.get_height() < 8:
			wpn_solid_ok = false
	for w_id in ["wpn_v9_crimson_sword", "wpn_v9_crimson_spear", "wpn_ch1_bridge_remnant", "wpn_v9_crimson_hammer", "wpn_v9_crimson_dart"]:
		var wdef: Dictionary = dl.call("get_item", w_id) as Dictionary
		var pp: String = str(wdef.get("pixel_sprite_path", ""))
		var gp: Array = wdef.get("pixel_grip_pivot_px", []) as Array
		var ptex: Texture2D = load(pp) as Texture2D if ResourceLoader.exists(pp) else null
		if ptex == null or gp.size() < 2:
			wpn_solid_ok = false
		else:
			var img: Image = ptex.get_image()
			var gx: int = clampi(int(round(float(gp[0]))), 0, img.get_width() - 1)
			var gy: int = clampi(int(round(float(gp[1]))), 0, img.get_height() - 1)
			if img.get_pixel(gx, gy).a < 0.85:
				wpn_solid_ok = false
	_check(wpn_solid_ok, "5 类绝世朱砂武器统一像素贴图就绪且实心 pixel_grip_pivot_px 有效（alpha >= 0.85）")

	var loot_chest_ok: bool = true
	for lp in EXPECTED_LOOT_AND_CHESTS:
		if not ResourceLoader.exists(lp) or load(lp) == null:
			loot_chest_ok = false
	_check(loot_chest_ok, "5 件朱砂防具/饰品 + 四级宝箱 + 赤印钥统一像素贴图全部存在且可加载")

	var c1: Texture2D = IconLibrary.get_chest_icon("chest_wood")
	var c2: Texture2D = IconLibrary.get_chest_icon("chest_cyan")
	var c3: Texture2D = IconLibrary.get_chest_icon("chest_amber")
	var c4: Texture2D = IconLibrary.get_chest_icon("chest_vermilion")
	var ks: Texture2D = IconLibrary.get_key_icon("key_seal")
	_check(
		c1 != null and c1.resource_path.ends_with("props/chests/chest_wood.png")
		and c2 != null and c2.resource_path.ends_with("props/chests/chest_cyan.png")
		and c3 != null and c3.resource_path.ends_with("props/chests/chest_amber.png")
		and c4 != null and c4.resource_path.ends_with("props/chests/chest_vermilion.png")
		and ks != null and ks.resource_path.ends_with("key_cinnabar_seal_pixel.png"),
		"IconLibrary 已将四级宝箱与赤印钥全部接入统一像素化贴图"
	)

	var r09: Node = await _open_room("ch1_09_well_sluice_chamber")
	var chests09: Array = r09.get("chests") as Array
	var found_t4_world: bool = false
	for ch in chests09:
		if str((ch as Node).get("item_id")) == "chest_vermilion":
			var spr: Sprite2D = (ch as Node).call("get_visual_sprite") as Sprite2D
			if spr != null and spr.texture != null and spr.texture.resource_path.ends_with("props/chests/chest_vermilion.png") \
				and spr.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST:
				found_t4_world = true
	_check(found_t4_world, "ch1_09_well_sluice_chamber 实机 T4 朱砂宝箱接入统一像素 chest_vermilion.png 且为 NEAREST 过滤")
	await _close_room()


# ==================== 2. 内容池与掉落池绝对隔离 ====================
func _test_2_content_pool_and_loot_isolation() -> void:
	print("--- 2. 内容池（>=36 装备 / 5 模板全稀有度 / >=14 残碑）与绝世朱砂掉落绝对隔离 ---")
	var all_items: Array = dl.call("get_all_items") as Array
	var ch1_eq: Array = dl.call("get_equipment_items", "ch1") as Array
	_check(ch1_eq.size() >= 36, "第一章装备池总数 >= 36 件（实际 %d 件）" % ch1_eq.size())

	var no_axe: bool = true
	var no_ch2: bool = true
	var all_epitaph: bool = true
	var tpl_rarities: Dictionary = {}
	for it_v in all_items:
		var it: Dictionary = it_v as Dictionary
		var iid: String = str(it.get("id", ""))
		if iid.begins_with("ch2_") or str(it.get("chapter_id", "")) == "ch2":
			no_ch2 = false
		if str(it.get("weapon_type", "")) == "axe" or iid.contains("axe"):
			no_axe = false
	for eq_v in ch1_eq:
		var eq: Dictionary = eq_v as Dictionary
		if str(eq.get("epitaph", "")).strip_edges().is_empty():
			all_epitaph = false
		if str(eq.get("slot", "")) == "weapon":
			var wt: String = str(eq.get("weapon_type", ""))
			var rar: String = str(eq.get("rarity", ""))
			if not tpl_rarities.has(wt):
				tpl_rarities[wt] = {}
			(tpl_rarities[wt] as Dictionary)[rar] = true
	var five_tpl_all_rarities: bool = true
	for wt in ["sword", "spear", "greatsword", "hammer", "ranged_dart"]:
		var rset: Dictionary = tpl_rarities.get(wt, {}) as Dictionary
		for rar in ["common", "spirit", "rare", "mystic", "unique"]:
			if not rset.has(rar):
				five_tpl_all_rarities = false
				printerr("  missing rarity %s for template %s" % [rar, wt])
	_check(no_axe and no_ch2, "items.json 零 axe 武器模板、零 ch2_* 越界条目")
	_check(all_epitaph, "第一章全部 %d 件装备均含中文冰山留白 epitaph" % ch1_eq.size())
	_check(five_tpl_all_rarities, "5 大武器模板（剑/枪/重剑/战锤/暗器）全覆盖 5 档稀有度（凡/灵/珍/玄/绝）")

	var lore_list: Array = dl.call("get_lore_entries") as Array
	var lore_ch1_only: bool = lore_list.size() >= 14
	for le_v in lore_list:
		var le: Dictionary = le_v as Dictionary
		if str(le.get("chapter_id", "")) != "ch1" or str(le.get("id", "")).begins_with("ch2_"):
			lore_ch1_only = false
	_check(lore_ch1_only, "第一章残碑碎片总数 >= 14 条（实际 %d 条，零序章/零 ch2_*）" % lore_list.size())

	# 绝世朱砂掉落池绝对隔离校验
	var vault_items: Array = dl.call("get_cinnabar_vault_items") as Array
	var vault_ids: Dictionary = {}
	var vault_wpn_cnt: int = 0
	for vi_v in vault_items:
		var vi: Dictionary = vi_v as Dictionary
		var vid: String = str(vi.get("id", ""))
		vault_ids[vid] = true
		if str(vi.get("slot", "")) == "weapon":
			vault_wpn_cnt += 1
	_check(vault_items.size() == 10 and vault_wpn_cnt == 5,
		"绝世朱砂池含 5 类绝世朱砂武器 + 5 件顶级朱砂防具/饰品（共 %d 件）" % vault_items.size())

	# 校验 Boss / 4 隐藏精英 / 10 新机制怪 / 掉落表 / 悬赏 / 渡口试炼均 0 越界
	var leak_sources: Array[String] = []
	for edef_v in (dl.call("get_all_enemy_defs") as Array):
		var edef: Dictionary = edef_v as Dictionary
		for arr_k in ["guaranteed_drops", "first_clear_drops"]:
			for drop_id in (edef.get(arr_k, []) as Array):
				if vault_ids.has(str(drop_id)):
					leak_sources.append("enemy:%s:%s" % [str(edef.get("id", "")), str(drop_id)])
	for r_v in (dl.call("get_all_rooms") as Array):
		var rd: Dictionary = r_v as Dictionary
		var bdef: Dictionary = rd.get("boss", {}) as Dictionary
		for d_id in (bdef.get("guaranteed_drops", []) as Array):
			if vault_ids.has(str(d_id)):
				leak_sources.append("boss:%s:%s" % [str(bdef.get("id", "")), str(d_id)])
	for b_v in (dl.call("get_ch1_bounties") as Array):
		var bd: Dictionary = b_v as Dictionary
		if vault_ids.has(str(bd.get("reward_item_id", ""))):
			leak_sources.append("bounty:%s" % str(bd.get("id", "")))
	var lt_txt: String = FileAccess.get_file_as_string("res://data/loot_tables.json")
	var ft_txt: String = FileAccess.get_file_as_string("res://data/ferry_trial.json")
	for vid_k in vault_ids.keys():
		if lt_txt.contains(str(vid_k)) or ft_txt.contains(str(vid_k)):
			leak_sources.append("table:%s" % str(vid_k))
	_check(leak_sources.is_empty(),
		"静态掉落隔离：焚门守卫 / 墨蛟 / 4 隐藏精英 / 10 新怪 / 掉落表 / 悬赏 / 渡口试炼零越界产出绝世朱砂池")

	# 实机抽检 60 次 T1~T3 宝箱 -> 0 件绝世朱砂池；10 次 T4 朱砂宝箱 -> 100% 绝世朱砂池
	_reset_ch1_state()
	var t13_leaks: int = 0
	for pair in [["chest_wood", "key_iron"], ["chest_cyan", "key_bronze"], ["chest_amber", "key_jade"]]:
		inv.call("add_item", pair[0], 20, true)
		inv.call("add_item", pair[1], 20, true)
		for _i in range(20):
			var res: Dictionary = lcs.call("open_chest", pair[0]) as Dictionary
			var got_id: String = str(res.get("item_id", ""))
			if vault_ids.has(got_id):
				t13_leaks += 1
	_check(t13_leaks == 0, "实机连续开启 60 次 T1~T3 宝箱（木/青铜/琥珀）：绝世朱砂池越界产出 = %d（必须为 0）" % t13_leaks)

	_reset_ch1_state()
	inv.call("add_item", "chest_vermilion", 10, true)
	inv.call("add_item", "key_seal", 10, true)
	var t4_all_vault: bool = true
	var t4_got_set: Dictionary = {}
	for _j in range(10):
		var res4: Dictionary = lcs.call("open_chest", "chest_vermilion") as Dictionary
		var gid: String = str(res4.get("item_id", ""))
		if not bool(res4.get("ok", false)) or not vault_ids.has(gid):
			t4_all_vault = false
		else:
			t4_got_set[gid] = true
	_check(t4_all_vault and t4_got_set.size() == 10,
		"实机开启 10 次 T4 朱砂宝箱（赤印钥）：100%% 产出绝世朱砂池且不重样集齐 %d/10 件" % t4_got_set.size())


# ==================== 3. 10 种机制新怪 + 4 名隐藏精英实机与持久化 ====================
func _test_3_mobs_and_elites_runtime() -> void:
	print("--- 3. 10 种机制新怪与 4 名隐藏精英实机机制/纯中文/持久化 ---")
	var archetypes: Dictionary = {}
	var names_clean: bool = true
	var all_defs_ok: bool = true
	for eid in EXPECTED_ENEMY_IDS:
		var ed: Dictionary = dl.call("get_enemy_def", eid) as Dictionary
		var sk: Dictionary = dl.call("get_skin", eid) as Dictionary
		if ed.is_empty() or sk.is_empty() or absf(float(sk.get("sprite_scale", 0.0)) - 0.5) > 0.005:
			all_defs_ok = false
		var dn: String = str(ed.get("name", ed.get("display_name", "")))
		if dn.is_empty() or dn.to_lower().contains("mimic"):
			names_clean = false
		archetypes[str(ed.get("behavior_archetype", ""))] = true
	_check(all_defs_ok and archetypes.size() == 10,
		"10 种新怪全部注册于 enemies.json 与 skins.json（T-043 2× 贴图 scale=0.5），具 %d 种差异化机制原型" % archetypes.size())
	var mimic_def: Dictionary = dl.call("get_enemy_def", "enemy_lantern_mimic") as Dictionary
	_check(names_clean and str(mimic_def.get("name", mimic_def.get("display_name", ""))) == "石灯诡",
		"10 种新怪 UI 名称纯中文（石灯诡绝不露英文 mimics）")

	var elites_meta_ok: bool = true
	for elid in EXPECTED_ELITE_IDS:
		var eld: Dictionary = dl.call("get_enemy_def", elid) as Dictionary
		var elsk: Dictionary = dl.call("get_skin", elid) as Dictionary
		if eld.is_empty() or elsk.is_empty() or not bool(eld.get("is_elite", false)) or not bool(eld.get("persist_defeat", false)) \
			or (eld.get("moves", []) as Array).size() < 2 or absf(float(elsk.get("sprite_scale", 0.0)) - 0.5) > 0.005:
			elites_meta_ok = false
	_check(elites_meta_ok, "4 名隐藏精英均带 is_elite/persist_defeat/多招式 moves 与 T-043 2× 皮肤（sprite_scale=0.5）")

	# 检验 10 新怪与 4 精英全部投放到第一章 14 图
	var placed_defs: Dictionary = {}
	for r_v in (dl.call("get_all_rooms") as Array):
		var rd: Dictionary = r_v as Dictionary
		if str(rd.get("chapter_id", "")) != "ch1":
			continue
		for e_v in (rd.get("enemies", []) as Array):
			var ed2: Dictionary = e_v as Dictionary
			var d_id: String = str(ed2.get("enemy_def_id", ""))
			if not d_id.is_empty():
				placed_defs[d_id] = true
	var all_placed: bool = true
	for req_id in EXPECTED_ENEMY_IDS + EXPECTED_ELITE_IDS:
		if not placed_defs.has(req_id):
			all_placed = false
			printerr("  not placed in ch1 rooms: %s" % req_id)
	_check(all_placed, "全部 10 种新机制怪 + 4 名隐藏精英已完整投放至第一章 14 张地图")

	# 实机验证 4 名隐藏精英所在房间加载 + 精英血条联动 + 永久击败持久化（休整后不复活）
	_reset_ch1_state()
	var r05: Node = await _open_room("ch1_05_broken_bell_corridor")
	var el_bell: Node = r05.get_node_or_null("Enemy_elite_faceless_bellringer")
	_check(el_bell != null and bool(el_bell.get("is_stage3_elite")) and bool(el_bell.get("is_permanent"))
		and str(el_bell.get("display_name")) == "无面敲钟人",
		"ch1_05_broken_bell_corridor 实机生成隐藏精英「无面敲钟人」")
	if el_bell != null:
		el_bell.call("take_hit", 99999, Vector2.ZERO, false, 1)
		await _frames(4)
	_check(bool(gs.call("is_permanent_enemy_defeated", "elite_faceless_bellringer")),
		"击败「无面敲钟人」写入永久击败持久化记录")
	gs.call("rest_at_shrine")
	var r05_re: Node = await _open_room("ch1_05_broken_bell_corridor")
	_check(r05_re.get_node_or_null("Enemy_elite_faceless_bellringer") == null,
		"休整并重入断钟残廊后，已击败隐藏精英不再复活")

	# 验证其余 3 名隐藏精英可正常实机加载
	var other_elites_ok: bool = true
	for pair in [
		["ch1_09_well_sluice_chamber", "Enemy_elite_well_warden", "暗井守水吏"],
		["ch1_11_ghost_ferry_shoal", "Enemy_elite_marsh_helmsman", "苇荡鬼舵手"],
		["ch1_13_ink_vault_sanctum", "Enemy_elite_stele_deacon_ex", "断碑执事"],
	]:
		var rr: Node = await _open_room(pair[0])
		var en: Node = rr.get_node_or_null(pair[1])
		if en == null or not bool(en.get("is_stage3_elite")) or not str(en.get("display_name")).contains(pair[2]):
			other_elites_ok = false
			printerr("  missing elite %s in %s (got=%s)" % [pair[1], pair[0], str(en.get("display_name")) if en != null else "null"])
	_check(other_elites_ok, "其余 3 名隐藏精英（暗井守水吏 / 苇荡鬼舵手 / 断碑执事强化态）在 stage3_anchors 实机生成正常")
	await _close_room()


# ==================== 4. 循环 1：残页摹写（锁 1 条词条重洗 + 手柄焦点守卫） ====================
func _test_4_loop1_affix_lock_reforge_focus() -> void:
	print("--- 4. 循环 1：残页摹写（锁 1 条词条重洗 + 焦点严禁跳去离开） ---")
	_reset_ch1_state()
	inv.call("add_item", "ink_crystal", 40, true)
	var created: Array = inv.call("add_item", "wpn_ch1_patrol_spear", 1, true) as Array
	var uid: String = str(created[0]) if not created.is_empty() else ""
	# 确保有 2 条确定词条用于精准断言
	inv.call("set_instance_affixes", uid, [
		{"id": "affix_ch1_sharp", "name": "锋锐", "stats": {"attack": 5}},
		{"id": "affix_ch1_bulwark", "name": "沉岳", "stats": {"defense": 3, "max_hp": 18}},
	])
	var camp: Node = await _open_room("camp_temple")
	var sm: Node = camp.get("smith_menu") as Node
	sm.call("open_menu")
	await _frames(4)
	_check(bool(sm.call("select_reforge_uid", uid)), "失名铸匠「残页摹写」选中带词条装备")
	await _frames(3)
	var locked_idx: int = int(sm.call("toggle_lock_affix", 0))
	await _frames(3)
	_check(locked_idx == 0, "锁定第 0 条词条「锋锐」成功")

	var exec_btn: Button = sm.find_child("SmithReforgeExecuteBtn", true, false) as Button
	if exec_btn != null:
		exec_btn.grab_focus()
	await _frames(2)
	var before_crystal: int = int(inv.call("get_stack_count", "ink_crystal"))
	var res: Dictionary = sm.call("reforge_locked_current") as Dictionary
	await _frames(5)
	var after_crystal: int = int(inv.call("get_stack_count", "ink_crystal"))
	var inst_after: Dictionary = inv.call("get_equipment_instance", uid) as Dictionary
	var af_after: Array = inst_after.get("affixes", []) as Array
	var locked_preserved: bool = af_after.size() == 2 and str((af_after[0] as Dictionary).get("id", "")) == "affix_ch1_sharp"
	var other_changed: bool = af_after.size() == 2 and str((af_after[1] as Dictionary).get("id", "")) != "affix_ch1_bulwark"
	_check(bool(res.get("ok", false)) and locked_preserved and other_changed and after_crystal < before_crystal,
		"残页摹写锁定词条 0（锋锐）原样保留、其余词条成功重洗并消耗残墨晶")

	var focus_owner: Control = root.gui_get_focus_owner()
	var focus_name: String = str(focus_owner.name) if focus_owner != null else ""
	_check(focus_owner != null and focus_name == "SmithReforgeExecuteBtn" and focus_name != "SmithCloseButton",
		"重洗后手柄焦点原地停留于 SmithReforgeExecuteBtn，严禁跳去离开按钮（实际：%s）" % focus_name)
	sm.call("close_menu")
	await _close_room()


# ==================== 5. 循环 2：劫墨蚀度（0~3 档开关/敌强/掉率/遗言池/葫芦/HUD） ====================
func _test_5_loop2_ink_corruption() -> void:
	print("--- 5. 循环 2：劫墨蚀度 0~3 档联动与持久化 ---")
	_reset_ch1_state()
	# 先在 0 档测量 ch1_01 小怪基础血量与攻击
	var r01_lv0: Node = await _open_room("ch1_01")
	var mob_lv0: Node = r01_lv0.get_node_or_null("Enemy_ch1_step_sweeper")
	var hp_lv0: int = int(mob_lv0.get("max_hp")) if mob_lv0 != null else 0
	var atk_lv0: int = int(mob_lv0.get("attack_damage")) if mob_lv0 != null else 0
	await _close_room()

	# 在引魂灯 UI 切至 3 档「劫满」
	var camp: Node = await _open_room("camp_temple")
	var shrine: Node = camp.get("shrine_menu") as Node
	shrine.call("open_menu", "rest")
	await _frames(3)
	shrine.call("set_corruption_tier", 3)
	await _frames(3)
	var fo_shrine: Control = root.gui_get_focus_owner()
	_check(int(gs.get("ink_corruption_level")) == 3 and fo_shrine != null and str(fo_shrine.name) == "CorruptionTierBtn_3",
		"引魂灯切换「劫墨蚀度」至 3 档（劫满）生效且手柄焦点稳定停留")
	shrine.call("close_menu")
	await _frames(3)

	# 校验 HUD 蚀度角标显示且五区零重叠
	var hud: Node = camp.get("hud") as Node
	var badge: Label = hud.call("get_corruption_badge") as Label
	_check(badge != null and badge.visible and badge.text == "蚀度Ⅲ",
		"HUD 正确显示劫墨蚀度角标（蚀度Ⅲ）")
	var r_dock: Rect2 = hud.call("get_status_dock_rect") as Rect2
	var r_res: Rect2 = hud.call("get_resource_strip_rect") as Rect2
	var r_gourd: Rect2 = hud.call("get_gourd_slot_rect") as Rect2
	var r_skill: Rect2 = hud.call("get_skill_row_rect") as Rect2
	var mm: Node = hud.call("get_minimap") as Node
	var r_mm: Rect2 = Rect2((mm as Control).global_position, (mm as Control).size) if mm != null else Rect2()
	var hud_rects: Array[Rect2] = [r_dock, r_res, r_gourd, r_skill, r_mm]
	var no_hud_overlap: bool = true
	for i in range(hud_rects.size()):
		for j in range(i + 1, hud_rects.size()):
			if hud_rects[i].intersects(hud_rects[j]):
				no_hud_overlap = false
	_check(no_hud_overlap, "嵌入蚀度角标后 HUD 五区依然严格零重叠")

	# 3 档小怪强度显著高于 0 档
	var r01_lv3: Node = await _open_room("ch1_01")
	var mob_lv3: Node = r01_lv3.get_node_or_null("Enemy_ch1_step_sweeper")
	var hp_lv3: int = int(mob_lv3.get("max_hp")) if mob_lv3 != null else 0
	var atk_lv3: int = int(mob_lv3.get("attack_damage")) if mob_lv3 != null else 0
	_check(hp_lv0 > 0 and hp_lv3 >= int(round(float(hp_lv0) * 1.80)) and atk_lv3 > atk_lv0,
		"劫墨蚀度 3 档怪物实机强化（HP %d→%d，ATK %d→%d）" % [hp_lv0, hp_lv3, atk_lv0, atk_lv3])

	# 高蚀遗言词条池解锁校验 + 灯油葫芦联动（回血降、回墨增）
	var pool0: Array = dl.call("get_ch1_affix_pool", 0) as Array
	var pool3: Array = dl.call("get_ch1_affix_pool", 3) as Array
	var has_ep_lv0: bool = false
	var has_ep_lv3: bool = false
	for a0 in pool0:
		if bool((a0 as Dictionary).get("is_epitaph_affix", false)):
			has_ep_lv0 = true
	for a3 in pool3:
		if bool((a3 as Dictionary).get("is_epitaph_affix", false)):
			has_ep_lv3 = true
	_check(not has_ep_lv0 and has_ep_lv3 and bool(gs.call("is_epitaph_affix_unlocked")),
		"劫墨蚀度 0 档封锁遗言词条，3 档完整解锁【遗言词条】池")

	gs.call("set_player_hp", 10)
	gs.set("ink_intent", 0.0)
	gs.call("refill_gourd")
	var used_g: bool = bool(gs.call("use_gourd"))
	_check(used_g and float(gs.get("ink_intent")) >= 35.0,
		"劫墨蚀度 3 档饮灯油葫芦联动回复墨意（实际回墨 %.1f）" % float(gs.get("ink_intent")))

	# 存读档持久化
	var tmp_save: String = "user://inkfall_save_slot_3.json"
	gs.call("save_game", tmp_save, true)
	gs.call("set_ink_corruption_level", 0, false)
	gs.call("load_game", tmp_save)
	_check(int(gs.get("ink_corruption_level")) == 3, "劫墨蚀度档位存读档持久化正确")
	gs.call("set_ink_corruption_level", 0, false)
	await _close_room()


# ==================== 6. 循环 3：断琴盲女 6 项微悬赏 ====================
func _test_6_loop3_musician_bounties() -> void:
	print("--- 6. 循环 3：断琴盲女 6 项第一章微悬赏追踪与领赏 ---")
	_reset_ch1_state()
	var bounties: Array = dl.call("get_ch1_bounties") as Array
	_check(bounties.size() == 6, "bounties_ch1.json 定义恰好 6 项第一章微悬赏")

	# 模拟全部 6 项进度推进
	gs.call("report_bounty_event", "kill_ch1_new_mob", 6)
	gs.call("report_bounty_event", "bell_puzzle_solved", 1)
	gs.call("report_bounty_event", "kill_enemy:elite_faceless_bellringer", 1)
	gs.call("report_bounty_event", "kill_enemy:elite_well_warden", 1)
	gs.call("report_bounty_event", "kill_enemy:elite_marsh_helmsman", 1)
	var lores: Array = dl.call("get_lore_entries") as Array
	for i in range(mini(5, lores.size())):
		gs.call("collect_lore", str((lores[i] as Dictionary).get("id", "")))

	var all_done: bool = true
	for b_v in bounties:
		if not bool(gs.call("is_bounty_completed", str((b_v as Dictionary).get("id", "")))):
			all_done = false
	_check(all_done, "全部 6 项微悬赏进度实时追踪并达成")

	var camp: Node = await _open_room("camp_temple")
	var md: Node = camp.get("musician_dialog") as Node
	md.call("open_dialog")
	await _frames(4)
	_check(int(md.call("get_bounty_card_count")) == 6, "断琴盲女界面高清呈现全部 6 项微悬赏卡片")

	var all_claimed: bool = true
	for b_v in bounties:
		var bid: String = str((b_v as Dictionary).get("id", ""))
		var cres: Dictionary = md.call("claim_bounty_from_ui", bid) as Dictionary
		if not bool(cres.get("ok", false)):
			all_claimed = false
	_check(all_claimed, "断琴盲女界面成功领取全部 6 项微悬赏奖励")
	_check(
		bool(inv.call("has_owned_item_id", "trk_ch1_bell_echo_charm"))
		and bool(inv.call("has_owned_item_id", "trk_ch1_ferry_lantern_jade"))
		and bool(inv.call("has_owned_item_id", "trk_ch1_broken_string_pendant")),
		"微悬赏发放 3 件唯一饰品（断钟回声坠 / 鬼渡青灯佩 / 断弦听雾玦）"
	)
	var all_6_runes_unlocked: bool = true
	for r_v in (dl.call("get_all_skill_runes") as Array):
		if not bool(gs.call("is_skill_rune_unlocked", str((r_v as Dictionary).get("id", "")))):
			all_6_runes_unlocked = false
	_check(all_6_runes_unlocked, "6 项微悬赏完整解锁全部 6 枚墨技符文变体")
	md.call("close_dialog")

	# 存读档持久化
	var tmp_save: String = "user://inkfall_save_slot_3.json"
	gs.call("save_game", tmp_save, true)
	_reset_ch1_state()
	gs.call("load_game", tmp_save)
	_check(bool(gs.call("is_bounty_claimed", "bounty_ch1_bell_puzzle")) and bool(gs.call("is_skill_rune_unlocked", "rune_split_wave")),
		"微悬赏已领状态与解锁符文存读档持久化正确")
	await _close_room()


# ==================== 7. 循环 4：渡口试炼 + 赤印钥碎片 3→1 合炼 ====================
func _test_7_loop4_ferry_trial_and_shards() -> void:
	print("--- 7. 循环 4：渡口试炼（ch1_03 & ch1_11 可重复 3 波）+ 赤印钥碎片 3→1 合炼 ---")
	_reset_ch1_state()
	var r11: Node = await _open_room("ch1_11_ghost_ferry_shoal")
	var mgr11: Node = r11.get("ferry_trial_manager") as Node
	var bcn11: Node = r11.get("ferry_trial_beacon") as Node
	_check(mgr11 != null and bcn11 != null, "ch1_11_ghost_ferry_shoal 实机挂载渡口试炼灯桩与管理器")

	var crys_before: int = int(inv.call("get_stack_count", "ink_crystal"))
	var shard_before: int = int(inv.call("get_stack_count", "key_seal_shard"))
	var started: bool = bool(mgr11.call("start_trial"))
	await _frames(4)
	var st1: Dictionary = mgr11.call("get_status") as Dictionary
	_check(started and int(st1.get("current_wave", 0)) == 1 and int(st1.get("alive_count", 0)) >= 3,
		"启动渡口试炼刷出第 1 波墨怪（存活 %d）" % int(st1.get("alive_count", 0)))

	# 逐波清完 3 波验证奖励发放
	for w in range(1, 4):
		var wave_enemies: Array = (mgr11.call("get_active_wave_enemies") as Array).duplicate()
		for en in wave_enemies:
			if en != null and is_instance_valid(en):
				(en as Node).call("take_hit", 99999, Vector2.ZERO, false, 1)
		await _frames(6)
	await _frames(6)
	var crys_after: int = int(inv.call("get_stack_count", "ink_crystal"))
	var shard_after: int = int(inv.call("get_stack_count", "key_seal_shard"))
	_check(not bool(mgr11.get("is_active")) and int(gs.get("ferry_trial_clears")) >= 1
		and crys_after >= crys_before + 8 and shard_after >= shard_before + 2,
		"通关渡口试炼 3 波发放残墨晶（+%d）与赤印钥碎片（+%d）" % [crys_after - crys_before, shard_after - shard_before])

	# 验证可重复开启与中途 abort_trial 安全复位（零时间缩放污染）
	var restarted: bool = bool(mgr11.call("start_trial"))
	await _frames(3)
	mgr11.call("abort_trial")
	await _frames(3)
	_check(restarted and not bool(mgr11.get("is_active")) and absf(Engine.time_scale - 1.0) < 0.001 and not paused,
		"渡口试炼支持重复挑战且中止复位干净（time_scale=1.0, paused=false）")
	await _close_room()

	# 验证 ch1_03 也挂载了渡口试炼灯桩
	var r03: Node = await _open_room("ch1_03")
	_check(r03.get("ferry_trial_manager") != null and r03.get("ferry_trial_beacon") != null,
		"ch1_03（迷雾渡口）同样实机挂载渡口试炼灯桩与管理器")
	await _close_room()

	# 碎片 3→1 合炼赤印钥（失名铸匠 UI + 焦点守卫）
	inv.call("add_item", "key_seal_shard", 3, true)
	var seal_before: int = int(inv.call("get_stack_count", "key_seal"))
	var camp: Node = await _open_room("camp_temple")
	var sm: Node = camp.get("smith_menu") as Node
	sm.call("open_menu")
	await _frames(3)
	var craft_ok: bool = bool(sm.call("craft_key_from_shards"))
	await _frames(4)
	var seal_after: int = int(inv.call("get_stack_count", "key_seal"))
	var fo_shard: Control = root.gui_get_focus_owner()
	_check(craft_ok and seal_after == seal_before + 1 and fo_shard != null and str(fo_shard.name) == "SmithShardCraftBtn",
		"失名铸匠赤印钥碎片 3→1 合炼产出赤印钥且焦点原地停留")
	sm.call("close_menu")
	await _close_room()


# ==================== 8. 循环 5：环境交互与悬赏/暗室/残碑闭环 ====================
func _test_8_loop5_env_mechanics_closure() -> void:
	print("--- 8. 循环 5：环境机关联动悬赏 + 暗室朱砂宝箱 + 新残碑闭环 ---")
	_reset_ch1_state()
	var r05: Node = await _open_room("ch1_05_broken_bell_corridor")
	var bells: Array = r05.call("get_room_mechanics", "bell_puzzle") as Array
	_check(not bells.is_empty(), "ch1_05_broken_bell_corridor 挂载三声叩钟机关")
	if not bells.is_empty():
		var bp: Node = bells[0] as Node
		var seq: Array = bp.get("target_sequence") as Array
		for b_idx in seq:
			bp.call("strike_bell", int(b_idx), 1)
		await _frames(4)
	_check(bool(gs.call("is_bounty_completed", "bounty_ch1_bell_puzzle")),
		"解开三声叩钟自动完成断琴盲女「断廊听钟」微悬赏")

	var r13: Node = await _open_room("ch1_13_ink_vault_sanctum")
	var chests13: Array = r13.get("chests") as Array
	var tablets13: Array = r13.get("lore_tablets") as Array
	var has_vermilion_13: bool = false
	for ch in chests13:
		if str((ch as Node).get("item_id")) == "chest_vermilion":
			has_vermilion_13 = true
	_check(has_vermilion_13 and not tablets13.is_empty(),
		"ch1_13_ink_vault_sanctum 暗室闭环含 T4 朱砂宝箱与新残碑石碑")
	await _close_room()


# ==================== 9. 循环 6：阴阳墨盘双极共鸣 + 6 枚形态墨技符文变体 ====================
func _test_9_loop6_yinyang_and_6_runes() -> void:
	print("--- 9. 循环 6：阴阳墨盘双极共鸣阈值 + 6 个真正改变释放形态的符文变体 ---")
	_reset_ch1_state()
	# 解锁全部 6 枚符文
	for r_v in (dl.call("get_all_skill_runes") as Array):
		gs.call("unlock_skill_rune", str((r_v as Dictionary).get("id", "")), false)

	# 1) 阴极共鸣：嵌装 2 枚阴符文（阴=4, 阳=0 -> res_yin_surge）
	gs.call("equip_skill_rune", "rune_split_wave", false)
	gs.call("equip_skill_rune", "rune_aftershock_seal", false)
	var yy_yin: Dictionary = sbs.call("get_yin_yang_state") as Dictionary
	var has_yin_res: bool = false
	for rv in (yy_yin.get("active_resonances", []) as Array):
		if str((rv as Dictionary).get("id", "")) == "res_yin_surge":
			has_yin_res = true
	_check(int(yy_yin.get("yin", 0)) >= 4 and has_yin_res,
		"阴阳墨盘阴极阈值达成触发【阴极共鸣 · 沉渊止水】")

	# 2) 阳极共鸣：卸阴装 2 枚阳符文（阳=4, 阴=0 -> res_yang_surge）
	gs.call("unequip_skill_rune", "skill_ink_wave", false)
	gs.call("unequip_skill_rune", "skill_zhenyue_seal", false)
	gs.call("equip_skill_rune", "rune_scatter_needles", false)
	gs.call("equip_skill_rune", "rune_shadow_return", false)
	var yy_yang: Dictionary = sbs.call("get_yin_yang_state") as Dictionary
	var has_yang_res: bool = false
	for rv2 in (yy_yang.get("active_resonances", []) as Array):
		if str((rv2 as Dictionary).get("id", "")) == "res_yang_surge":
			has_yang_res = true
	_check(int(yy_yang.get("yang", 0)) >= 4 and has_yang_res,
		"阴阳墨盘阳极阈值达成触发【阳极共鸣 · 朱砂破墨】")

	# 3) 阴阳和鸣：2 阴 + 2 阳（阴=4, 阳=4 -> res_harmony）
	gs.call("equip_skill_rune", "rune_aftershock_seal", false)
	gs.call("equip_skill_rune", "rune_frost_ward", false)
	var yy_harm: Dictionary = sbs.call("get_yin_yang_state") as Dictionary
	var has_harm_res: bool = false
	for rv3 in (yy_harm.get("active_resonances", []) as Array):
		if str((rv3 as Dictionary).get("id", "")) == "res_harmony":
			has_harm_res = true
	_check(has_harm_res, "阴阳墨盘双极平衡触发【阴阳和鸣 · 墨轮周天】")

	# 验证 SkillBoardPanel 展示全部 6 枚符文按钮与共鸣摘要
	var camp: Node = await _open_room("camp_temple")
	var sbp: Node = camp.get("skill_board_panel") as Node
	sbp.call("open_panel")
	await _frames(4)
	_check(int(sbp.call("get_rune_button_count")) == 6 and str(sbp.call("get_yinyang_summary_text")).contains("阴阳和鸣"),
		"五墨灵盘界面展示 6 枚符文变体按钮并实时显示阴阳双极共鸣")
	sbp.call("close_panel")
	await _close_room()

	# 实机验证 6 枚符文变体真正改变墨技释放形态！
	ask.call("unlock_all_four_ink_arts")
	ask.call("equip_skill", 0, "skill_ink_wave", true)
	ask.call("equip_skill", 1, "skill_feibai_dash", true)
	ask.call("equip_skill", 2, "skill_zhenyue_seal", true)
	ask.call("equip_skill", 3, "skill_soul_ward", true)

	var r01: Node = await _open_room("ch1_01")
	var player: Node2D = r01.get("player") as Node2D
	var mob: Node2D = r01.get_node_or_null("Enemy_ch1_step_sweeper") as Node2D
	if player != null and mob != null:
		player.global_position = Vector2(mob.global_position.x - 42.0, 230.0)
		player.call("set_facing", 1)

	# 形态 1：rune_split_wave -> 墨波生成 3 道投射物（前 2 后 1）
	gs.call("unequip_skill_rune", "combat_echo", false)
	gs.call("equip_skill_rune", "rune_split_wave", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var before_proj1: int = _count_ink_projectiles(r01)
	player.call("try_cast_active_skill", 0)
	await _frames(3)
	var spawned_split: int = _count_ink_projectiles(r01) - before_proj1
	var mk1: String = str((player.get("last_skill_rune_morphology") as Dictionary).get("morphology_key", ""))
	_check(spawned_split >= 3 and mk1 == "split_wave",
		"符文「裂浪分波」实机将墨波改化为 3 道前后裂浪分波（生成 %d 道）" % spawned_split)

	# 形态 2：rune_scatter_needles -> 墨波生成 5 枚扇形散射墨针
	await _physics(24)
	gs.call("equip_skill_rune", "rune_scatter_needles", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var before_proj2: int = _count_ink_projectiles(r01)
	player.call("try_cast_active_skill", 0)
	await _frames(3)
	var spawned_needles: int = _count_ink_projectiles(r01) - before_proj2
	var mk2: String = str((player.get("last_skill_rune_morphology") as Dictionary).get("morphology_key", ""))
	_check(spawned_needles >= 5 and mk2 == "fan_needles",
		"符文「散羽千针」实机将墨波改化为 5 枚扇形墨针齐发（生成 %d 枚）" % spawned_needles)

	# 形态 3：rune_shadow_return -> 飞白掠末端留滞墨印并延时引爆
	await _physics(24)
	gs.call("equip_skill_rune", "rune_shadow_return", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var sd0: int = int(player.get("rune_shadow_detonate_count"))
	player.call("try_cast_active_skill", 1)
	await _physics(32)
	var mk3: String = str((player.get("last_skill_rune_morphology") as Dictionary).get("morphology_key", ""))
	_check(int(player.get("rune_shadow_detonate_count")) > sd0 and mk3 == "shadow_return",
		"符文「墨影折返」实机触发飞白掠滞留墨印延时折返引爆")

	# 形态 4：rune_aftershock_seal -> 镇岳印落地二次外扩余震圈
	await _physics(24)
	gs.call("equip_skill_rune", "rune_aftershock_seal", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var as0: int = int(player.get("rune_aftershock_count"))
	player.call("try_cast_active_skill", 2)
	await _physics(32)
	var mk4: String = str((player.get("last_skill_rune_morphology") as Dictionary).get("morphology_key", ""))
	_check(int(player.get("rune_aftershock_count")) > as0 and mk4 == "aftershock_ring",
		"符文「镇岳余震」实机触发二次外扩震荡圈")

	# 形态 5：rune_frost_ward -> 引魂障改化为大范围寒渊霜环并减速周遭怪物
	await _physics(24)
	var frost_target: Node2D = r01.get_node_or_null("Enemy_ch1_mountain_patrol_2") as Node2D
	if frost_target == null or not is_instance_valid(frost_target) or bool(frost_target.call("is_dead_state")):
		for cand in get_nodes_in_group("enemies"):
			if cand is Node2D and is_instance_valid(cand) and not bool(cand.call("is_dead_state")):
				frost_target = cand as Node2D
				break
	if player != null and frost_target != null and is_instance_valid(frost_target):
		frost_target.set("max_hp", 9999)
		frost_target.set("current_hp", 9999)
		frost_target.global_position = player.global_position + Vector2(56.0, 0.0)
	gs.call("equip_skill_rune", "rune_frost_ward", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var fr0: int = int(player.get("rune_frost_ring_count"))
	player.call("try_cast_active_skill", 3)
	await _frames(4)
	var mk5: String = str((player.get("last_skill_rune_morphology") as Dictionary).get("morphology_key", ""))
	var mob_frosted: bool = frost_target != null and is_instance_valid(frost_target) and float(frost_target.get("_frost_slow_timer")) > 0.5
	_check(int(player.get("rune_frost_ring_count")) > fr0 and mob_frosted and mk5 == "frost_slow_ring",
		"符文「寒渊凝霜」实机改化引魂障为霜环并对周遭怪物施加减速")

	# 形态 6：rune_echo_verdict -> 施放主动墨技后延时斩出追击回响墨弧
	await _physics(24)
	gs.call("equip_skill_rune", "rune_echo_verdict", false)
	gs.call("refill_ink_intent")
	ask.call("clear_all_cooldowns")
	var ec0: int = int(player.get("rune_echo_slash_count"))
	player.call("try_cast_active_skill", 0)
	await _physics(28)
	_check(int(player.get("rune_echo_slash_count")) > ec0,
		"符文「绝墨回响」实机延时斩出追击墨弧回响")
	await _close_room()


func _count_ink_projectiles(parent_room: Node) -> int:
	var n: int = 0
	for c in parent_room.get_children():
		if c != null and is_instance_valid(c) and c.get_script() != null:
			if str(c.get_script().resource_path).ends_with("InkSkillProjectile.gd"):
				n += 1
	return n


# ==================== 10. 静态红线与高清纯中文 UI 守卫 ====================
func _test_10_static_redlines_and_hd_ui() -> void:
	print("--- 10. 静态架构红线、音频契约与高清纯中文 UI 守卫 ---")
	# 1) 阶段 3 新增/修改脚本零越权时间缩放写入 & 零合成正弦波
	var stage3_scripts: Array[String] = [
		"res://scripts/world/FerryTrialManager.gd",
		"res://scenes/stages/FerryTrialBeacon.gd",
		"res://scenes/ui/SmithMenu.gd",
		"res://scenes/ui/ShrineLampMenu.gd",
		"res://scenes/ui/MusicianDialog.gd",
		"res://scenes/ui/SkillBoardPanel.gd",
		"res://scenes/ui/GameHud.gd",
		"res://scenes/enemies/TestMob.gd",
		"res://scenes/enemies/EnemyProjectile.gd",
	]
	var ts_clean: bool = true
	for sp in stage3_scripts:
		var src: String = FileAccess.get_file_as_string(sp)
		for bad in ["Engine.time_scale =", "tree.paused =", "AudioStreamGenerator"]:
			if src.contains(bad):
				ts_clean = false
				printerr("  forbidden '%s' in %s" % [bad, sp])
	_check(ts_clean, "阶段 3 全部脚本零越权时间缩放/暂停写入，零 AudioStreamGenerator 合成波")

	# 2) Player.gd 与 WeaponProjectile.gd 零武器类型字面量
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var no_wt: bool = true
	for tok in ["\"weapon_type\"", "\"sword\"", "\"spear\"", "\"greatsword\"", "\"hammer\"", "\"ranged_dart\"", "\"axe\""]:
		if p_src.contains(tok) or wp_src.contains(tok):
			no_wt = false
	_check(no_wt, "Player.gd 与 WeaponProjectile.gd 保持零武器类型字面量硬编码")

	# 3) sfx_config.json 保持 28 槽、combat.execute 与 hammer 零剑声
	var sfx_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json"))
	var slots: Dictionary = (sfx_doc as Dictionary).get("slots", {}) as Dictionary
	var exec_txt: String = JSON.stringify(slots.get("combat.execute", {}))
	var ham_txt: String = JSON.stringify(slots.get("weapon.hammer.swing", {})) + JSON.stringify(slots.get("weapon.hammer.hit", {}))
	_check(slots.size() == 28 and not exec_txt.contains("sword") and not ham_txt.contains("sword"),
		"sfx_config.json 维持 28 槽契约，combat.execute 与 hammer 零剑声混用")

	# 4) 全部 4 套新增/升级 UI 面板清晰 480×270 像素中文、零裸字典/英文 mimics
	_reset_ch1_state()
	var camp: Node = await _open_room("camp_temple")
	var ui_clean: bool = true
	for panel_key in ["smith_menu", "shrine_menu", "musician_dialog", "skill_board_panel"]:
		var pnl: Node = camp.get(panel_key) as Node
		if pnl == null:
			ui_clean = false
			continue
		for ctrl in pnl.find_children("*", "Control", true, false):
			var c: Control = ctrl as Control
			if c is Label or c is Button or c is RichTextLabel:
				var txt: String = ""
				if c is Label:
					txt = (c as Label).text
				elif c is Button:
					txt = (c as Button).text
				elif c is RichTextLabel:
					txt = (c as RichTextLabel).text
				if txt.contains("{\"") or txt.to_lower().contains("mimics") or txt.contains("Null"):
					ui_clean = false
					printerr("  dirty UI text on %s/%s: %s" % [panel_key, c.name, txt])
	_check(ui_clean, "铸匠 / 引魂灯 / 断琴盲女 / 五墨灵盘四大 UI 保持 main 原生 12px 像素中文、零裸字典")
	await _close_room()
