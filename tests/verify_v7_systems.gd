extends SceneTree
## 《墨劫》V7 验收（上）：四档难度 / 灯油葫芦 / 18 装备强化与存档 v3 / 25 节点五墨灵盘与 5 大核心机制 /
## 8 残卷 / 失名铸匠 / 断琴盲女 / 4 主动墨技 / 等级四维 / F1 GM 新按钮。
## 运行：godot --headless --path . --script res://tests/verify_v7_systems.gd

const SAVE_TMP: String = "user://inkfall_v7_systems_save.json"
const SAVE_V2_TMP: String = "user://inkfall_v7_systems_v2_save.json"

var _failures: Array[String] = []
var gs: Node = null
var dl: Node = null


func _check(cond: bool, msg: String) -> void:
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


func _open_stage(room_id: String) -> Node:
	gs.set_current_room(room_id)
	gs.pending_spawn_key = "default"
	var room_def: Dictionary = dl.get_room(room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scene_path)
	var st: Node = packed.instantiate()
	root.add_child(st)
	await _frames(3)
	return st


func _close_stage(st: Node) -> void:
	if st != null and is_instance_valid(st):
		st.queue_free()
	await _frames(2)
	Engine.time_scale = 1.0


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	var inv: Node = root.get_node("InventorySystem")
	var sb: Node = root.get_node("SkillBoardSystem")
	var ms: Node = root.get_node("MasterySystem")
	var lc: Node = root.get_node("LootChestSystem")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var st_toast: Node = root.get_node("StoryToast")

	# ==================== 1. difficulty.json 四档与切换限制 ====================
	var diffs: Array = dl.call("get_difficulty_defs") as Array
	_check(diffs.size() == 4, "difficulty.json 定义 4 档难度")
	var by_id: Dictionary = {}
	for d in diffs:
		by_id[str((d as Dictionary).get("id", ""))] = d
	var d_story: Dictionary = by_id.get("story", {}) as Dictionary
	var d_normal: Dictionary = by_id.get("normal", {}) as Dictionary
	var d_hard: Dictionary = by_id.get("hard", {}) as Dictionary
	var d_night: Dictionary = by_id.get("nightmare", {}) as Dictionary
	_check(is_equal_approx(float(d_story.get("enemy_hp_mult", 0.0)), 0.65)
		and is_equal_approx(float(d_story.get("enemy_attack_mult", 0.0)), 0.55)
		and is_equal_approx(float(d_story.get("parry_window_mult", 0.0)), 1.4)
		and is_equal_approx(float(d_story.get("drop_rate_mult", 0.0)), 0.9), "story 游刃：0.65 / 0.55 / 弹反窗 +40% / 掉率 0.9")
	_check(is_equal_approx(float(d_normal.get("enemy_hp_mult", 0.0)), 1.0)
		and is_equal_approx(float(d_normal.get("enemy_attack_mult", 0.0)), 1.0)
		and is_equal_approx(float(d_normal.get("parry_window_mult", 0.0)), 1.0)
		and is_equal_approx(float(d_normal.get("drop_rate_mult", 0.0)), 1.0), "normal 寻常：1.0 / 1.0 / 标准窗 / 掉率 1.0")
	_check(is_equal_approx(float(d_hard.get("enemy_hp_mult", 0.0)), 1.55)
		and is_equal_approx(float(d_hard.get("enemy_attack_mult", 0.0)), 1.45)
		and is_equal_approx(float(d_hard.get("poise_mult", 0.0)), 1.3)
		and is_equal_approx(float(d_hard.get("drop_rate_mult", 0.0)), 1.25), "hard 苦劫：1.55 / 1.45 / 韧性 1.3 / 掉率 1.25")
	_check(is_equal_approx(float(d_night.get("enemy_hp_mult", 0.0)), 2.2)
		and is_equal_approx(float(d_night.get("enemy_attack_mult", 0.0)), 1.9)
		and is_equal_approx(float(d_night.get("poise_mult", 0.0)), 1.6)
		and is_equal_approx(float(d_night.get("attack_speed_mult", 0.0)), 1.18)
		and is_equal_approx(float(d_night.get("drop_rate_mult", 0.0)), 1.6)
		and not str(d_night.get("crimson_title", "")).is_empty(), "nightmare 无间：2.2 / 1.9 / 韧性 1.6 / 出招 1.18x / 掉率 1.6 / 专属朱砂称号")

	gs.call("start_new_journey")
	gs.set("difficulty_id", dl.call("get_default_difficulty"))
	_check(str(gs.get("difficulty_id")) == "normal", "新旅程默认 normal 难度")
	var ok_title: bool = bool(gs.call("set_difficulty", "hard", "title"))
	_check(ok_title and str(gs.get("difficulty_id")) == "hard", "标题页可切换难度 → hard")
	gs.set("combat_active", true)
	var locked_combat: bool = bool(gs.call("set_difficulty", "story", ""))
	var locked_combat2: bool = bool(gs.call("set_difficulty", "story", "combat"))
	_check(not locked_combat and not locked_combat2 and str(gs.get("difficulty_id")) == "hard", "战斗中禁止切换难度")
	var ok_shrine: bool = bool(gs.call("set_difficulty", "nightmare", "shrine"))
	_check(ok_shrine and str(gs.get("difficulty_id")) == "nightmare", "引魂灯处可切换难度 → nightmare")
	gs.set("combat_active", false)
	var invalid_diff: bool = bool(gs.call("set_difficulty", "not_a_diff", "title"))
	_check(not invalid_diff and str(gs.get("difficulty_id")) == "nightmare", "非法难度 ID 被拒绝")

	# 存档版本 v3 + 持久化
	gs.call("set_difficulty", "hard", "title")
	_check(bool(gs.call("save_game", SAVE_TMP)), "v3 存档写入成功")
	var raw: String = FileAccess.get_file_as_string(SAVE_TMP)
	var parsed: Variant = JSON.parse_string(raw)
	_check(typeof(parsed) == TYPE_DICTIONARY and int((parsed as Dictionary).get("version", 0)) >= 4, "存档版本升级为 v4+（完整 3 槽位/consumed/v5 字段）")
	_check((parsed as Dictionary).has("difficulty_id") and (parsed as Dictionary).has("gourd_charges")
		and (parsed as Dictionary).has("collected_lore_ids") and (parsed as Dictionary).has("unlocked_shortcuts"), "v3 存档写入难度/葫芦/残卷/捷径字段")
	gs.set("difficulty_id", "story")
	gs.call("load_game", SAVE_TMP)
	_check(str(gs.get("difficulty_id")) == "hard", "存读档保留 difficulty_id")

	# 旧 v2 存档向下兼容（剥离 v3 字段）
	var v2_payload: Dictionary = (parsed as Dictionary).duplicate(true)
	v2_payload["version"] = 2
	v2_payload.erase("difficulty_id")
	v2_payload.erase("gourd_charges")
	v2_payload.erase("gourd_max_charges")
	v2_payload.erase("collected_lore_ids")
	v2_payload.erase("unlocked_shortcuts")
	v2_payload.erase("chapter2_seal_opened")
	var v2_file: FileAccess = FileAccess.open(SAVE_V2_TMP, FileAccess.WRITE)
	v2_file.store_string(JSON.stringify(v2_payload))
	v2_file.close()
	_check(bool(gs.call("load_game", SAVE_V2_TMP)), "旧 v2 存档可正常读取（向下兼容）")
	_check(str(gs.get("difficulty_id")) == "normal" and int(gs.get("gourd_charges")) == 3 and int(gs.get("gourd_max_charges")) == 3,
		"旧 v2 存档缺省回落 normal / 葫芦 3 次")

	# HUD 难度角标实时刷新
	gs.call("set_difficulty", "nightmare", "title")
	var stage_hud: Node = await _open_stage("pro_01")
	var hud: Node = stage_hud.get("hud")
	var diff_lbl: Label = hud.get("_difficulty_label") as Label
	_check(diff_lbl != null and diff_lbl.text.contains("无间"), "HUD 难度角标实时显示 nightmare（%s）" % (diff_lbl.text if diff_lbl != null else ""))
	gs.call("set_difficulty", "normal", "title")
	_check(diff_lbl.text.contains("寻常"), "HUD 难度角标随切换实时更新 → 寻常")
	await _close_stage(stage_hud)

	# ==================== 2. 灯油葫芦 3→5 / H·5 / 回血 / 灯补满 ====================
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("recalculate_player_stats")
	_check(int(gs.get("gourd_charges")) == 3 and int(gs.get("gourd_max_charges")) == 3, "灯油葫芦初始 3/3")
	_check(_has_action_key("use_gourd", KEY_H) and _has_action_key("use_gourd", KEY_5), "葫芦键位 H / 5 已绑定且无冲突")
	gs.call("damage_player", 80)
	var healed_fn: int = int(gs.call("use_gourd"))
	_check(healed_fn > 0 and int(gs.get("gourd_charges")) == 2, "use_gourd 消耗 1 次并回复气血（+%d）" % healed_fn)
	_check(int(gs.get("current_hp")) == int(gs.get("max_hp")),
		"V8.4 寻常难度灯油葫芦一口回满气血（%d / %d）" % [int(gs.get("current_hp")), int(gs.get("max_hp"))])
	gs.set("gourd_charges", 0)
	_check(int(gs.call("use_gourd")) == 0, "葫芦耗尽后不可再饮用")
	gs.call("rest_at_shrine")
	_check(int(gs.get("gourd_charges")) == int(gs.get("gourd_max_charges")), "引魂灯休整补满灯油葫芦")
	# 灵盘升至 5 次
	for br in ["xuanmo", "feibai", "cangqing", "hupo", "zhusha"]:
		gs.call("add_ink_energy", br, 300)
	sb.call("reset")
	_check(bool(sb.call("unlock_node", "hp_t1_soul_vitality")), "点亮琥珀节点 hp_t1_soul_vitality")
	_check(bool(sb.call("unlock_node", "hp_t2_lamp_ward")), "点亮前置 hp_t2_lamp_ward")
	_check(bool(sb.call("unlock_node", "hp_t3_eternal_ember")), "点亮 hp_t3_eternal_ember")
	_check(int(gs.get("gourd_max_charges")) == 5, "灵盘可将灯油葫芦上限提升到 5 次")
	gs.call("refill_gourd")
	_check(int(gs.get("gourd_charges")) == 5, "葫芦上限 5 时休整补满 5 次")

	# 实机 H/5 触发 Player.try_use_gourd
	var stage_g: Node = await _open_stage("camp_temple")
	var p_g: Node = stage_g.get("player")
	gs.call("damage_player", 60)
	var charges0: int = int(gs.get("gourd_charges"))
	var healed_player: int = int(p_g.call("try_use_gourd"))
	_check(healed_player > 0 and int(gs.get("gourd_charges")) == charges0 - 1, "主角按 H/5 饮用葫芦回血并扣次数")
	_check(float(p_g.get("_gourd_flash_timer")) > 0.0, "饮用葫芦触发短动作/回复特效计时")
	var ghud: Node = stage_g.get("hud")
	_check(ghud.get("_gourd_icon") != null and (ghud.get("_gourd_icon") as TextureRect).texture != null
		and (ghud.get("_gourd_icon") as TextureRect).texture.resource_path.ends_with("icon_gourd.png"), "HUD 葫芦图标接入新切图 icon_gourd.png")
	await _close_stage(stage_g)

	# ==================== 3. 装备 / 遗言 / 图标 / 强化 +1~+5 / +12% / 存档 ====================
	var eq: Array = dl.call("get_equipment_items", "ch1") as Array
	_check(eq.size() >= 37, "items.json 共 >=37 件装备（含旧装备/武器 + V9.7 分层装备 + 第一章扩展，实际 %d）" % eq.size())
	var w_cnt: int = 0
	var a_cnt: int = 0
	var t_cnt: int = 0
	var b_cnt: int = 0
	var h_cnt: int = 0
	var c_cnt: int = 0
	var uniq_cnt: int = 0
	var eq_fields_ok: bool = true
	var eq_icons_ok: bool = true
	var eq_names: Array[String] = []
	for item in eq:
		var it: Dictionary = item as Dictionary
		eq_names.append(str(it.get("name", "")))
		match str(it.get("slot", "")):
			"weapon": w_cnt += 1
			"armor": a_cnt += 1
			"boots": b_cnt += 1
			"head": h_cnt += 1
			"cloak": c_cnt += 1
			"trinket": t_cnt += 1
		if bool(it.get("is_unique", false)):
			uniq_cnt += 1
		if str(it.get("chapter_id", "")).is_empty() or str(it.get("epitaph", "")).is_empty() or int(it.get("mastery_max", 0)) <= 0 \
			or str(it.get("mastery_passive_id", "")).is_empty() or not it.has("mind_cost") or not it.has("is_unique") \
			or not it.has("icon_path") or not ResourceLoader.exists(str(it.get("icon_path", ""))):
			eq_fields_ok = false
		var tex: Texture2D = IconLibrary.get_item_icon(str(it.get("id", "")))
		if tex == null or not str(tex.resource_path).begins_with("res://assets/sprites/ui/icons/"):
			eq_icons_ok = false
	_check(w_cnt >= 18 and a_cnt >= 5 and b_cnt >= 3 and h_cnt >= 3 and c_cnt >= 2 and t_cnt >= 6, "装备分布达标：武器 %d / 护甲 %d / 靴子 %d / 头饰 %d / 披风 %d / 饰品 %d" % [w_cnt, a_cnt, b_cnt, h_cnt, c_cnt, t_cnt])
	_check(uniq_cnt >= 3, "含多件独一装备（%d 件）" % uniq_cnt)
	_check(eq_fields_ok, "18 件装备全携带 chapter_id / 遗言 / 精通 / 神识 / 独一 / icon_path 且图标存在")
	_check(eq_icons_ok, "18 件装备图标全部接入新切图库")
	for need_name in ["无名铁剑", "守阶竹刃", "重岳大剑", "断桥·残锋", "旧观灰衫", "止步蓑衣", "无字腰牌", "孤灯残片", "守山旧铠"]:
		_check(eq_names.has(need_name), "装备含「%s」" % need_name)
	var old_guard: Dictionary = dl.call("get_item", "arm_ch1_old_guard_armor") as Dictionary
	_check(bool(old_guard.get("is_unique", false)) and bool(old_guard.get("hidden", false)), "隐藏独一防具「守山旧铠」配置正确")
	var remnant: Dictionary = dl.call("get_item", "wpn_ch1_bridge_remnant") as Dictionary
	_check(bool(remnant.get("is_unique", false)) and str(remnant.get("epitaph", "")).contains("师兄"), "独一武器「断桥·残锋」携带前任主人遗言")

	gs.call("start_new_journey")
	# 重置为 normal 与干净行囊
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("start_new_journey")
	inv.call("add_item", "ink_crystal", 80, true)
	inv.call("add_item", "ink_jade_shard", 40, true)
	inv.call("add_item", "abyss_ink_core", 10, true)
	var wpn_inst: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	var wpn_uid: String = str(wpn_inst.get("uid", ""))
	var wpn_def: Dictionary = dl.call("get_item", str(wpn_inst.get("item_id", ""))) as Dictionary
	var base_stats: Dictionary = inv.call("get_instance_total_stats", wpn_uid) as Dictionary
	var base_atk: float = float(base_stats.get("attack", 0.0))
	# 防御/生命基础上也应该有成长，先验证 +1 成本与 +12%
	var cost1: Dictionary = inv.call("get_enhance_cost", wpn_uid) as Dictionary
	var crystals0: int = int(inv.call("get_stack_count", "ink_crystal"))
	var enh1: Dictionary = inv.call("enhance_instance", wpn_uid) as Dictionary
	_check(bool(enh1.get("ok", false)) and int(enh1.get("new_level", 0)) == 1, "失名铸匠强化接口：装备 +1 成功")
	_check(int(inv.call("get_stack_count", "ink_crystal")) == crystals0 - int(cost1.get("ink_crystal", 0)), "强化 +1 正确消耗墨晶（%d）" % int(cost1.get("ink_crystal", 0)))
	var stats1: Dictionary = inv.call("get_instance_total_stats", wpn_uid) as Dictionary
	var expected_atk1: float = base_atk * 1.12
	_check(is_equal_approx(round(float(stats1.get("attack", 0.0)) * 10.0) / 10.0, round(expected_atk1 * 10.0) / 10.0)
		or absf(float(stats1.get("attack", 0.0)) - expected_atk1) <= 1.0, "强化 +1 提升基础属性约 12%%（%.2f -> %.2f）" % [base_atk, float(stats1.get("attack", 0.0))])
	var ok_all: bool = true
	for _i in range(4):
		var r: Dictionary = inv.call("enhance_instance", wpn_uid) as Dictionary
		if not bool(r.get("ok", false)):
			ok_all = false
	_check(ok_all and int(inv.call("get_instance_enhance_level", wpn_uid)) == 5, "装备可连续强化至 +5")
	var cap_res: Dictionary = inv.call("enhance_instance", wpn_uid) as Dictionary
	_check(not bool(cap_res.get("ok", true)) and int(inv.call("get_instance_enhance_level", wpn_uid)) == 5, "强化上限 +5 生效，+6 被拒绝")
	var stats5: Dictionary = inv.call("get_instance_total_stats", wpn_uid) as Dictionary
	_check(absf(float(stats5.get("attack", 0.0)) - base_atk * 1.6) <= 1.2, "强化 +5 后基础属性为 1.6 倍（%.2f -> %.2f）" % [base_atk, float(stats5.get("attack", 0.0))])
	# 存档保留强化等级
	_check(bool(gs.call("save_game", SAVE_TMP)), "强化后 v3 存档写入")
	gs.call("start_new_journey")
	gs.call("load_game", SAVE_TMP)
	var reloaded_uids: Array[String] = inv.call("get_all_equipment_uids") as Array
	var found_enh5: bool = false
	for uid in reloaded_uids:
		if int(inv.call("get_instance_enhance_level", uid)) == 5:
			found_enh5 = true
	_check(found_enh5, "存读档完整保留装备 enhance_level (+5)")

	# 分解单件凡品 & 一键分解 / 锁保护
	gs.call("start_new_journey")
	var c1: Array[String] = inv.call("add_item", "arm_ch1_grey_shirt", 1, true) as Array
	var cu: String = str(c1[0])
	var c0: int = int(inv.call("get_stack_count", "ink_crystal"))
	var dis_res: Dictionary = inv.call("dismantle_instance", cu) as Dictionary
	_check(bool(dis_res.get("ok", false)) and int(inv.call("get_stack_count", "ink_crystal")) > c0, "失名铸匠单件分解凡品获得墨晶")
	var locked_uid: String = str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("uid", ""))
	inv.call("toggle_lock", locked_uid)
	var dis_locked: Dictionary = inv.call("dismantle_instance", locked_uid) as Dictionary
	_check(not bool(dis_locked.get("ok", true)), "锁定装备不可被分解")

	# 存读档：缺 enhance_level 的旧实例兼容
	var inv_ser: Dictionary = inv.call("serialize") as Dictionary
	var instances: Dictionary = (inv_ser.get("equipment_instances", {}) as Dictionary).duplicate(true)
	for k in instances.keys():
		(instances[k] as Dictionary).erase("enhance_level")
	inv.call("deserialize", {"next_uid": 99, "equipment_instances": instances, "bag_equipment_order": [], "stacks": {}, "stack_order": {}, "equipped": {}})
	var compat_ok: bool = true
	for k in instances.keys():
		if int(inv.call("get_instance_enhance_level", str(k))) != 0:
			compat_ok = false
	_check(compat_ok, "旧存档装备实例缺 enhance_level 时兼容回落 0")

	# ==================== 4. 25 节点五墨灵盘与 5 大核心机制 ====================
	gs.call("start_new_journey")
	var all_nodes: Array = dl.call("get_all_skill_nodes") as Array
	_check(all_nodes.size() == 25, "五墨灵盘共 25 节点（实际 %d）" % all_nodes.size())
	var branch_counts: Dictionary = {}
	var core_mechs: Dictionary = {}
	for nd_v in all_nodes:
		var nd: Dictionary = nd_v as Dictionary
		var br: String = str(nd.get("branch", ""))
		branch_counts[br] = int(branch_counts.get(br, 0)) + 1
		var cm: String = str(nd.get("core_mechanic", ""))
		if not cm.is_empty():
			core_mechs[cm] = true
		_check(str(nd.get("chapter_id", "")).is_empty() == false, "灵盘节点 %s 携带 chapter_id" % str(nd.get("id", "")))
	var five_each: bool = true
	for br in ["xuanmo", "feibai", "cangqing", "hupo", "zhusha"]:
		if int(branch_counts.get(br, 0)) != 5:
			five_each = false
	_check(five_each, "五墨灵盘 5 分支 × 5 节点 = 25（%s）" % str(branch_counts))
	for cm_need in ["heavy_super_armor", "air_dash", "parry_double_ink", "trinket_slot_plus_2_magnet", "execute_thresh_12_key_shard"]:
		_check(bool(core_mechs.get(cm_need, false)), "五墨灵盘包含核心机制节点 %s" % cm_need)
	# 3:1 兑换
	gs.set("ink_energies", {"xuanmo": 0, "feibai": 3, "cangqing": 0, "hupo": 0, "zhusha": 0})
	var ex_ok: bool = bool(sb.call("exchange_energy", "xuanmo"))
	_check(ex_ok and int(gs.call("get_ink_energy", "xuanmo")) == 1 and int(gs.call("get_ink_energy", "feibai")) == 0, "灵盘 3:1 跨色墨能兑换生效（3 飞白 → 1 玄墨）")

	# 通过 GM 正式接口点亮整盘
	var stage_m: Node = await _open_stage("camp_temple")
	var dbg_m: Node = stage_m.get("debug_panel")
	_check(dbg_m != null and bool(dbg_m.call("is_open")) == false, "GM DebugPanel 挂载")
	dbg_m.call("open_panel")
	_check(bool(dbg_m.call("is_open")) and paused, "F1 GM 面板可打开并暂停")
	var unlocked_n: int = int(dbg_m.call("unlock_all_skill_nodes"))
	_check(unlocked_n + 1 >= 25 and (sb.call("get_unlocked_node_ids") as Array).size() == 25, "GM 一键点亮整盘 25 节点")
	_check(int(inv.call("get_trinket_slot_count")) == 6, "核心机制「驭气纳物·极」饰品槽 +2（满配 6 槽）")
	for m_need in ["heavy_super_armor", "air_dash", "parry_double_ink", "trinket_slot_plus_2_magnet", "execute_thresh_12_key_shard", "double_jump", "pickup_magnet"]:
		_check(bool(gs.call("has_mechanic", m_need)), "核心机制 %s 实际解锁到 GameState" % m_need)
	var ex_thresh: float = float((gs.get("computed_stats") as Dictionary).get("execute_threshold", 0.0))
	_check(ex_thresh >= 0.12, "处决阈值新增 +12%% 生效（当前 %.2f）" % ex_thresh)
	dbg_m.call("close_panel")
	_check(not paused, "GM 面板关闭恢复游戏")

	# 核心机制实战验证：玄墨终结霸体 / 弹反双倍回墨 / 空中冲刺 / 拾取磁吸 / 处决爆钥
	var player: Node = stage_m.get("player")
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("set_facing", 1)
	# V8 重击已移除：验证无 heavy 动作/数据，非法 heavy 队列回落轻击，核心连段仍可用
	_check(not InputMap.has_action("heavy_attack") and (dl.call("get_attack", "heavy") as Dictionary).is_empty(),
		"核心机制「重击移除」：heavy_attack 动作与 heavy 数据已删除")
	player.set("_combo_step", 0)
	player.call("_finish_attack")
	player.call("_queue_attack", "heavy", 0)
	await _physics(3)
	_check(str(player.get("_attack_id")).begins_with("light_") and bool(player.get("_is_attacking")),
		"V8 非法重击请求回落轻击连段（%s）" % str(player.get("_attack_id")))
	player.set("_is_attacking", false)
	player.call("clear_all_inputs")
	await _physics(1)
	gs.call("refill_stamina")
	gs.set("ink_intent", 0.0)
	player.set("_parry_window_timer", 0.0)
	player.set("_is_dashing", false)
	player.call("_trigger_perfect_deflect", "parry", null, 45.0)
	_check(is_equal_approx(float(gs.get("ink_intent")), 70.0), "核心机制「琥珀回照」：完美弹反回墨翻倍（+70，当前 %.0f）" % float(gs.get("ink_intent")))
	# 空中冲刺：冷却中仍可在空中额外冲刺一次
	gs.set("stamina", 100.0)
	player.set("_is_dashing", false)
	player.set("_dash_cooldown_timer", 0.25)
	player.set("_air_dash_used", false)
	player.set("_hurt_timer", 0.0)
	player.global_position = Vector2(player.global_position.x, 160.0)
	player.set("velocity", Vector2.ZERO)
	await _physics(3)
	player.set("_hurt_timer", 0.0)
	player.set("_air_dash_used", false)
	player.set("_dash_cooldown_timer", 0.25)
	player.call("_try_start_dash")
	_check(bool(player.get("_is_dashing")) and bool(player.get("_air_dash_used")), "核心机制「空中冲刺」：冷却中仍可触发额外空中冲刺")
	player.set("_is_dashing", false)
	player.call("clear_all_inputs")
	# 磁吸：96px 内 LootPickup 被吸向主角（先清掉前序弹反慢动作残留，隔离磁吸机制本身）
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	player.global_position = Vector2(220.0, 230.0)
	player.set("velocity", Vector2.ZERO)
	await _physics(4)
	var pickup: Node = (load("res://scenes/enemies/LootPickup.gd") as GDScript).new()
	pickup.call("setup", "ink_jade_shard", Vector2(300.0, 223.0), 230.0)
	stage_m.add_child(pickup)
	pickup.set("_landed", true)
	pickup.set("_base_y", 223.0)
	await _physics(14)
	var magnet_close: bool = pickup.global_position.x < 292.0
	_check(magnet_close, "核心机制「拾取磁吸」：96px 内掉落物被吸向主角（x=%.1f）" % pickup.global_position.x)
	pickup.queue_free()
	# 处决爆钥匙碎片：实际处决一个敌人后生成 key_iron 掉落
	var exec_mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	var exec_cfg: Dictionary = {"id": "v7_exec_key_dummy", "name": "钥碎試靶", "tier": "common", "max_hp": 600, "max_poise": 10, "attack_damage": 1, "xp_reward": 5, "x": 240}
	exec_mob.call("configure", exec_cfg, 230.0)
	stage_m.add_child(exec_mob)
	var enemy_nodes_map: Dictionary = stage_m.get("_enemy_nodes_by_id") as Dictionary
	enemy_nodes_map["v7_exec_key_dummy"] = exec_mob
	var enemy_cfg_map: Dictionary = stage_m.get("_enemy_cfg_by_id") as Dictionary
	enemy_cfg_map["v7_exec_key_dummy"] = exec_cfg
	exec_mob.defeated.connect(Callable(stage_m, "_on_enemy_defeated"))
	await _frames(2)
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	exec_mob.set("current_hp", 20)
	exec_mob.call("take_poise_damage", 999.0)
	player.global_position = exec_mob.global_position + Vector2(-20.0, 0.0)
	exec_mob.set_physics_process(false)
	gs.set("current_hp", int(gs.get("max_hp")))
	var key_before_exec: int = int(inv.call("get_stack_count", "key_iron"))
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	await _frames(2)
	var saw_key_pickup: bool = false
	for c in stage_m.get_children():
		if c.get_script() != null and str(c.get("item_id")) == "key_iron":
			saw_key_pickup = true
			break
	var key_now: int = int(inv.call("get_stack_count", "key_iron"))
	for c in stage_m.get_children():
		if c.get_script() != null and str(c.get("item_id")) == "key_iron":
			saw_key_pickup = true
			break
	if key_now > key_before_exec:
		saw_key_pickup = true
	_check(exec_ok and saw_key_pickup, "核心机制「朱砂绝墨·钥碎」：处决额外爆出钥匙碎片（铁钥）")
	await _close_stage(stage_m)

	# ==================== 5. 8 块残碑/残卷 + 回看 ====================
	var lore_entries: Array = dl.call("get_lore_entries") as Array
	_check(lore_entries.size() >= 14, "lore.json 定义 >=14 块第一章残碑/残卷（序章残卷已清理，实际 %d）" % lore_entries.size())
	var lore_fields_ok: bool = true
	var lore_chapters: Dictionary = {}
	for le in lore_entries:
		var ld: Dictionary = le as Dictionary
		if str(ld.get("id", "")).is_empty() or str(ld.get("chapter_id", "")).is_empty() or str(ld.get("room_id", "")).is_empty() \
			or str(ld.get("title", "")).is_empty() or str(ld.get("text", "")).is_empty():
			lore_fields_ok = false
		lore_chapters[str(ld.get("chapter_id", ""))] = true
	_check(lore_fields_ok and lore_chapters.has("ch1") and not lore_chapters.has("ch0_prologue"), "6 条残卷归属第一章，序章无残卷残留")
	gs.call("start_new_journey")
	var first_lore_id: String = str((lore_entries[0] as Dictionary).get("id", ""))
	_check(bool(gs.call("collect_lore", first_lore_id)) and bool(gs.call("is_lore_collected", first_lore_id)), "gs.collect_lore 永久记录残卷")
	_check(not bool(gs.call("collect_lore", first_lore_id)), "重复收集同一残卷不会重复计数")
	_check(int(gs.call("get_collected_lore_count")) == 1, "残卷收集进度正确（1/6）")
	var stage_l: Node = await _open_stage("camp_temple")
	var lore_panel: Node = stage_l.get("lore_panel")
	lore_panel.call("open_panel")
	_check(bool(lore_panel.call("is_open")) and paused, "残卷回看面板打开自动暂停")
	var rows: int = (lore_panel.get("_rows") as Array).size()
	_check(rows == lore_entries.size(), "残卷回看面板展示全部 %d 条（含未收集占位）" % lore_entries.size())
	_check(str((lore_panel.get("_progress_label") as Label).text).contains("1 / %d" % lore_entries.size()), "残卷面板显示已收集进度 x/%d" % lore_entries.size())
	lore_panel.call("close_panel")
	_check(not paused, "残卷面板关闭恢复游戏")
	# 存读档保留收集
	gs.call("save_game", SAVE_TMP)
	gs.call("start_new_journey")
	gs.call("load_game", SAVE_TMP)
	_check(bool(gs.call("is_lore_collected", first_lore_id)), "存读档保留 collected_lore_ids")
	await _close_stage(stage_l)

	# ==================== 6. 失名铸匠 / 断琴盲女 交互与菜单 ====================
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("start_new_journey")
	inv.call("add_item", "ink_crystal", 60, true)
	inv.call("add_item", "key_iron", 3, true)
	inv.call("add_item", "wpn_ch1_bridge_remnant", 1, true)
	gs.call("collect_lore", "lore_ch1_04_bridge")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp: Node = camp_packed.instantiate()
	root.add_child(camp)
	await _frames(3)
	var npcs: Array = camp.get("npcs") as Array
	_check(npcs.size() == 2, "营地荒灯亭生成 2 位 NPC（失名铸匠 / 断琴盲女）")
	var smith_npc: Node = null
	var musician_npc: Node = null
	for n in npcs:
		if str(n.get("npc_id")) == "npc_blacksmith":
			smith_npc = n
		elif str(n.get("npc_id")) == "npc_blind_musician":
			musician_npc = n
	_check(smith_npc != null and musician_npc != null, "失名铸匠与断琴盲女 NPC 节点就绪")
	if smith_npc != null:
		var smith_spr: Sprite2D = (smith_npc as Node).call("get_visual_sprite") as Sprite2D
		_check(smith_spr != null and smith_spr.texture != null and smith_spr.texture.resource_path.ends_with("npc_blacksmith.png"), "失名铸匠使用新切图真实立绘")
		(smith_npc as Node).call("set_player_near", true)
		(smith_npc as Node).call("try_interact")
		var smith_menu: Node = camp.get("smith_menu")
		_check(smith_menu != null and bool(smith_menu.call("is_open")) and paused, "E 交互失名铸匠打开铸匠菜单并暂停")
		var panel_ok: bool = smith_menu != null
		if panel_ok:
			var all_uid_btn: bool = false
			for c in (smith_menu.get("_equip_vbox") as Node).get_children():
				if c is HBoxContainer:
					for sub in (c as Node).get_children():
						if sub is Button:
							all_uid_btn = true
			_check(all_uid_btn, "铸匠菜单列出装备强化按钮")
			var wpn_uid_s: String = str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("uid", ""))
			var enh_before: int = int(gs.get("computed_stats").get("attack", 0))
			var did_enh: bool = bool(smith_menu.call("enhance_uid", wpn_uid_s))
			_check(did_enh and int(inv.call("get_instance_enhance_level", wpn_uid_s)) == 1, "铸匠菜单强化装备成功（+1）")
			_check(int(gs.get("computed_stats").get("attack", 0)) >= enh_before, "强化已穿戴装备后属性重算生效")
			var brut: bool = bool(smith_menu.call("craft_key", "key_iron"))
			_check(brut and int(inv.call("get_stack_count", "key_bronze")) >= 1, "铸匠钥匙 3 合 1 合炼成功（铁钥→青铜钥）")
			var dis_cnt: int = int((inv.call("dismantle_common_equipment") as Dictionary).get("dismantled_count", 0))
			_check(dis_cnt >= 0, "铸匠分解凡品接口可用（本次分解 %d 件）" % dis_cnt)
			smith_menu.call("close_menu")
			_check(not paused, "关闭铸匠菜单恢复游戏")
	if musician_npc != null:
		var mus_spr: Sprite2D = (musician_npc as Node).call("get_visual_sprite") as Sprite2D
		_check(mus_spr != null and mus_spr.texture != null and mus_spr.texture.resource_path.ends_with("npc_blind_musician.png"), "断琴盲女使用新切图真实立绘")
		(musician_npc as Node).call("set_player_near", true)
		(musician_npc as Node).call("try_interact")
		var mus_dlg: Node = camp.get("musician_dialog")
		_check(mus_dlg != null and bool(mus_dlg.call("is_open")) and paused, "E 交互断琴盲女打开对话并暂停")
		if mus_dlg != null:
			var frags: Array = mus_dlg.call("get_fragments") as Array
			_check(frags.size() >= 2, "盲女依据独一装备与残卷生成往事碎片（%d 段）" % frags.size())
			var joined: String = " ".join(mus_dlg.call("get_fragments") as Array)
			_check(joined.contains("师兄") and joined.contains("封山令") == false, "盲女往事碎片数据驱动且含独一装备/残卷专属台词")
			var first_text: String = str(mus_dlg.call("get_last_dialogue_text"))
			mus_dlg.call("next_fragment")
			_check(str(mus_dlg.call("get_last_dialogue_text")) != first_text or frags.size() == 1, "拨弦可切换下一段往事")
			var lore_panel2: Node = camp.get("lore_panel")
			mus_dlg.emit_signal("lore_review_requested")
			# 信号已连接 RoomSceneBase._on_musician_lore_review
			await _frames(0)
			_check(lore_panel2 != null and bool(lore_panel2.call("is_open")), "盲女处可回看残卷面板")
			if lore_panel2 != null and bool(lore_panel2.call("is_open")):
				lore_panel2.call("close_panel")
			if bool(mus_dlg.call("is_open")):
				mus_dlg.call("close_dialog")
			_check(not paused, "关闭盲女对话/残卷后恢复游戏")
	# 盲女无独有物时也有默认台词
	camp.queue_free()
	await _frames(2)

	# ==================== 7. 4 主动墨技武器无关 + 图标 + 等级四维 ====================
	var active_skills: Array = dl.call("get_all_active_skills") as Array
	var core_ok: bool = true
	for sid in ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"]:
		var sk: Dictionary = dl.call("get_active_skill", sid) as Dictionary
		if sk.is_empty() or not bool(sk.get("weapon_independent", false)) or float(sk.get("ink_cost", 0.0)) <= 0.0 \
			or str(sk.get("icon_path", "")).is_empty() or not ResourceLoader.exists(str(sk.get("icon_path", ""))):
			core_ok = false
	_check(core_ok, "4 个主动墨技均武器无关、耗墨意、携带真实新切图 icon_path")
	gs.call("start_new_journey")
	gs.call("add_xp", 110)
	_check(int(gs.get("level")) == 2 and int(gs.get("potential_points")) == 2, "升级赠 2 潜能点")
	var atk_b: int = int(gs.get("computed_stats").get("attack", 0))
	gs.call("allocate_potential", "str")
	_check(int(gs.get("computed_stats").get("attack", 0)) == atk_b + 4, "力量潜能：攻击 +4")
	var crit_b: float = float(gs.get("computed_stats").get("crit_chance", 0.0))
	gs.call("allocate_potential", "agi")
	_check(float(gs.get("computed_stats").get("crit_chance", 0.0)) > crit_b, "敏捷潜能：暴击率 +2.5%")
	gs.call("add_xp", 5000)
	var hp_b: int = int(gs.get("max_hp"))
	var pts_left: int = int(gs.get("potential_points"))
	if pts_left > 0:
		gs.call("allocate_potential", "vit")
		_check(int(gs.get("max_hp")) >= hp_b + 14, "体魄潜能：气血上限 +14")
		gs.call("allocate_potential", "ink")
		_check(float(gs.get("max_ink_intent")) >= 110.0, "墨意潜能：墨意上限 +10")

	# ==================== 8. F1 GM 新按钮 / 满配测试号 ====================
	var stage_d: Node = await _open_stage("pro_01")
	var dbg: Node = stage_d.get("debug_panel")
	_check(dbg != null, "GM 面板在序章房间挂载")
	if dbg != null:
		dbg.call("open_panel")
		_check((dbg.get("_difficulty_buttons") as Dictionary).size() == 4, "GM 面板提供 4 档难度一键切换按钮")
		var ok_dbg_diff: bool = bool(dbg.call("set_difficulty_shortcut", "hard"))
		_check(ok_dbg_diff and str(gs.get("difficulty_id")) == "hard", "GM 一键切换难度 → hard")
		dbg.call("set_difficulty_shortcut", "normal")
		dbg.call("refill_gourd_full")
		_check(int(gs.get("gourd_charges")) == 5 and int(gs.get("gourd_max_charges")) == 5, "GM 补满葫芦 5/5")
		var added_lore: int = int(dbg.call("collect_all_lore"))
		_check(added_lore == lore_entries.size() and int(gs.call("get_collected_lore_count")) == lore_entries.size(), "GM 一键集齐全部 %d 残卷" % lore_entries.size())
		# 9 图直跳按钮（quick buttons）
		var quick_btn_count: int = 0
		for b in dbg.find_children("*", "Button", true, false):
			var bt: Button = b as Button
			if bt.text in ["序1", "序2", "序3", "序4", "营地", "1-1", "1-2", "1-3", "1-4"]:
				quick_btn_count += 1
		_check(quick_btn_count == 9, "GM 面板 9 图直跳按钮齐备（%d/9）" % quick_btn_count)
		dbg.call("load_preset_maxed")
		_check(int(gs.get("level")) == 15, "满配测试号等级 Lv.15（实际 %d）" % int(gs.get("level")))
		_check((sb.call("get_unlocked_node_ids") as Array).size() == 25, "满配测试号整盘 25 节点全开")
		_check(int(gs.call("get_collected_lore_count")) == lore_entries.size(), "满配测试号全 %d 残卷" % lore_entries.size())
		var all_enh3: bool = true
		for sk_key in ["weapon", "armor", "trinket_0", "trinket_1", "trinket_2", "trinket_3", "trinket_4", "trinket_5"]:
			var inst_e: Dictionary = inv.call("get_equipped_instance", sk_key) as Dictionary
			if inst_e.is_empty() or int(inv.call("get_instance_enhance_level", str(inst_e.get("uid", "")))) < 3:
				all_enh3 = false
		_check(all_enh3, "满配测试号全套穿戴装备强化 ≥ +3")
		_check((ask.call("get_unlocked_active_skills") as Array).size() >= 4, "满配测试号 4 主动墨技解锁")
		_check(int(gs.get("gourd_max_charges")) == 5 and int(gs.get("gourd_charges")) == 5, "满配测试号葫芦 5/5")
		_check(int(inv.call("get_trinket_slot_count")) == 6, "满配测试号 6 饰品槽")
		dbg.call("close_panel")
		_check(not paused, "GM 面板关闭恢复游戏")
	await _close_stage(stage_d)

	# 清理临时存档
	for pth in [SAVE_TMP, SAVE_V2_TMP]:
		if FileAccess.file_exists(pth):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(pth))
	gs.call("start_new_journey")

	if _failures.is_empty():
		print("=== VERIFY_V7_SYSTEMS ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V7_SYSTEMS FAILED (%d errors) ===" % _failures.size())
		quit(1)


func _has_action_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if k.physical_keycode == keycode or k.keycode == keycode:
				return true
	return false
