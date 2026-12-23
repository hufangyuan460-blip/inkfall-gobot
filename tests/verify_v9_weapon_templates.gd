extends SceneTree
## 《墨劫》V9 多武器攻击模板两层可扩展架构验收（「招式归种类、强度归品质」）：
## 1) weapon_templates.json 5 类模板 + 投射物/刀光/品质特效表；DataLoader get/register 接口；items.json 全部武器绑定 weapon_type 且每类≥2 品质；
## 2) 5 类装备后 Player 模板/段数/时序/判定框/位移/倍率/削韧/顿帧/霸体/破盾/投射物严格读表（长剑 3 / 长枪 3 / 大剑 2 / 斧头 3 / 暗器 3）；
## 3) 同模板不同品质共享 combo_steps，但实际命中伤害随武器面板/品质正确缩放；unique 拖尾/朱砂裂痕/余烬独立于招式；
## 4) 动态注册第 6 种 weapon_type（test_katana）+ 动态武器实例，不改 Player.gd 即可解析并命中；测后清理；
## 5) 远程暗器真实发弹道/扣墨意/命中伤害/回收；墨意不足安全轻提示不报错不扣负；
## 6) 背包切换不同 weapon_type 即时热切换模板/判定框/刀光/投射物，不重载场景；出招中切换安全复位；
## 7) 源码静态守卫：Player.gd 零 weapon_type 分支/零五种武器名硬编码；DataLoader 模板驱动接口；
## 8) 兼容与红线：通用玄墨终结霸体（末段/下劈）、heavy_super_armor 机制、13 动作/execute=V/Y/skill_wheel=Q/RT、skills 7 基础接口、零 ch2、9 图、真实音效池复用；
## 9) UI/GM：行囊武器详情含武器种类/连击段数/攻速/范围/5 阶品质亮色，操作子菜单可读；GM「发放 5 类武器测试包」Debug 门控、一键发齐每类≥2 品质 + 墨意回满、重复发放不叠加。
## 运行：godot --headless --path . --script res://tests/verify_v9_weapon_templates.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const KB: String = "kb_mouse"
const GP: String = "gamepad"
const RARITY_HEX: Dictionary = {
	"common": "8a8f96", "spirit": "38c97a", "rare": "4a9eff", "mystic": "f2b63d", "unique": "ef4b3f",
}
const TYPE_ITEMS: Dictionary = {
	"sword": "wpn_ch1_nameless_sword",
	"spear": "wpn_ch1_patrol_spear",
	"greatsword": "wpn_ch1_xuanmo_greatsword",
	"axe": "wpn_v9_iron_axe",
	"hammer": "wpn_ch1_warhammer",
	"ranged_dart": "wpn_v9_bamboo_dart",
}
const REQUIRED_TEMPLATE_FIELDS: Array[String] = [
	"type_id", "display_name", "category", "speed_tag", "range_tag", "resource_type", "resource_cost", "combo_reset_time", "combo_steps", "air_attack_step",
]
const REQUIRED_STEP_FIELDS: Array[String] = [
	"step_id", "windup", "active", "recovery", "cancel_window", "lunge_vx", "hitbox_size", "hitbox_offset", "dmg_mult", "posture_mult",
	"hitstop_ms", "shake", "knockback", "hyper_armor", "breaks_shield", "projectile_id", "animation", "pose_style", "sfx_tag", "vfx_arc_tag",
]

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var inv: Node = null
var ask: Node = null
var lc: Node = null
var room: Node = null
var player: Node = null
var panel: Node = null
var dbg: Node = null
var _spawned_dummies: Array[Node] = []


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


func _backup_user_files() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _cancel_stop() -> void:
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0


func _fresh_room(room_id: String = "camp_temple") -> Node:
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	_cancel_stop()
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(2)
	room = inst
	player = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	dbg = room.get("debug_panel") as Node
	# 清空原生敌人，使用受控试靶
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _frames(2)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	player.global_position = Vector2(180.0, 230.0)
	player.set("velocity", Vector2.ZERO)
	await _physics(4)
	return inst


func _close_room() -> void:
	for d in _spawned_dummies:
		if is_instance_valid(d):
			d.queue_free()
	_spawned_dummies.clear()
	for n in get_nodes_in_group("weapon_projectiles"):
		if is_instance_valid(n):
			n.queue_free()
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	player = null
	panel = null
	dbg = null
	await _frames(3)
	_cancel_stop()
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")


func _add_weapon(item_id: String, clear_affixes: bool = true) -> String:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return ""
	var uid: String = str(created[0])
	if clear_affixes:
		inv.call("set_instance_affixes", uid, [])
	return uid


func _equip_weapon(item_id: String, clear_affixes: bool = true) -> String:
	var uid: String = _add_weapon(item_id, clear_affixes)
	if uid.is_empty():
		return ""
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")
	return uid


func _spawn_dummy(id_suffix: String, offset: Vector2 = Vector2(30.0, 0.0), max_hp: int = 99999) -> Node:
	var cfg: Dictionary = {
		"id": "v9_dummy_%s" % id_suffix,
		"name": "试招墨影",
		"tier": "common",
		"archetype": "melee",
		"max_hp": max_hp,
		"max_poise": 99999.0,
		"attack_damage": 1,
		"xp_reward": 10,
		"x": player.global_position.x + offset.x,
		"y": player.global_position.y + offset.y,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = player.global_position + offset
	mob.set_physics_process(false)
	mob.set("current_hp", max_hp)
	_spawned_dummies.append(mob)
	await _frames(1)
	return mob


func _find_equipment_entry(item_id: String) -> Dictionary:
	var entries: Array = inv.call("get_tab_entries", "equipment") as Array
	for e_v in entries:
		var e: Dictionary = e_v as Dictionary
		if str(e.get("item_id", "")) == item_id:
			return e
	return {}


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	ask = root.get_node("ActiveSkillSystem")
	lc = root.get_node("LootChestSystem")
	_backup_user_files()
	_clean_user_saves()

	await _test_1_data_layer()
	await _test_2_five_templates_strict()
	await _test_3_quality_scaling_same_steps()
	await _test_4_dynamic_sixth_type()
	await _test_5_ranged_dart_projectile_ink()
	await _test_6_hot_switch()
	await _test_7_static_guard()
	await _test_8_compat_and_redlines()
	await _test_9_ui_and_gm()

	await _close_room()
	_cancel_stop()
	gs.call("start_new_journey")
	_restore_user_files()
	_cancel_stop()
	if _failures.is_empty():
		print("=== VERIFY_V9_WEAPON_TEMPLATES ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


# ==================== 1. 数据层：模板/投射物/刀光/品质特效/物品绑定/掉落分层 ====================
func _test_1_data_layer() -> void:
	print("--- 1. 数据层：weapon_templates.json 5 类完整 schema + DataLoader 接口 + items 绑定 + 掉落分层 ---")
	_check(FileAccess.file_exists("res://data/weapon_templates.json"), "weapon_templates.json 存在")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var templates: Array = doc.get("templates", []) as Array
	_check(templates.size() == 6, "V9.4 首发 6 套武器种类模板（含独立 hammer 重锤，实际 %d）" % templates.size())
	var ids: Array[String] = []
	var schema_ok: bool = true
	var sfx_ok: bool = true
	var vfx_ok: bool = true
	var arcs: Dictionary = doc.get("vfx_arcs", {}) as Dictionary
	for t_v in templates:
		var t: Dictionary = t_v as Dictionary
		var tid: String = str(t.get("type_id", ""))
		ids.append(tid)
		for f in REQUIRED_TEMPLATE_FIELDS:
			if not t.has(f):
				schema_ok = false
				_failures.append("模板 %s 缺字段 %s" % [tid, f])
		var steps: Array = t.get("combo_steps", []) as Array
		if steps.is_empty():
			schema_ok = false
		for st_v in steps:
			var st: Dictionary = st_v as Dictionary
			for f2 in REQUIRED_STEP_FIELDS:
				if not st.has(f2):
					schema_ok = false
					_failures.append("模板 %s 段 %s 缺字段 %s" % [tid, str(st.get("step_id", "")), f2])
			if not am.SFX_POOLS.has(str(st.get("sfx_tag", ""))):
				sfx_ok = false
				_failures.append("模板 %s sfx_tag 非现有真实音效池: %s" % [tid, str(st.get("sfx_tag", ""))])
			if not arcs.has(str(st.get("vfx_arc_tag", ""))):
				vfx_ok = false
				_failures.append("模板 %s vfx_arc_tag 未注册刀光: %s" % [tid, str(st.get("vfx_arc_tag", ""))])
		var air: Dictionary = t.get("air_attack_step", {}) as Dictionary
		for f3 in ["step_id", "windup", "active", "recovery", "hitbox_size", "hitbox_offset", "dmg_mult", "posture_mult", "hitstop_ms", "knockback"]:
			if not air.has(f3):
				schema_ok = false
				_failures.append("模板 %s air_attack_step 缺字段 %s" % [tid, f3])
	_check(ids == ["sword", "spear", "greatsword", "axe", "ranged_dart", "hammer"], "6 类 type_id 齐全：sword/spear/greatsword/axe/ranged_dart/hammer（%s）" % str(ids))
	_check(schema_ok, "6 类模板顶层字段 + combo_steps 每段 20 字段 + air_attack_step 全部完整")
	_check(sfx_ok and vfx_ok, "模板 sfx_tag 全部复用现有真实音效池（零合成新音），vfx_arc_tag 全部在 vfx_arcs 注册")
	# 投射物注册表
	var proj_def: Dictionary = doc.get("projectiles", {}).get("ink_dart", {}) as Dictionary
	var proj_ok: bool = not proj_def.is_empty()
	for pf in ["speed", "lifetime", "size", "pierce", "color_hex", "accent_hex", "hit_sfx_tag"]:
		if not proj_def.has(pf):
			proj_ok = false
	_check(proj_ok and float(proj_def.get("speed", 0.0)) > 0.0 and float(proj_def.get("lifetime", 0.0)) > 0.0 and (proj_def.get("size", []) as Array).size() >= 2,
		"projectiles 注册表 ink_dart 含速度/寿命/尺寸/穿透/水墨配色/命中音效")
	_check(am.SFX_POOLS.has(str(proj_def.get("hit_sfx_tag", ""))), "投射物 hit_sfx_tag 复用现有真实音效池（%s）" % str(proj_def.get("hit_sfx_tag", "")))
	var rfx: Dictionary = doc.get("rarity_fx", {}) as Dictionary
	var rfx_ok: bool = rfx.size() == 5
	for rar in RARITY_HEX.keys():
		if not rfx.has(rar):
			rfx_ok = false
	if not bool((rfx.get("unique", {}) as Dictionary).get("crimson_cracks", false)) or not bool((rfx.get("unique", {}) as Dictionary).get("embers", false)):
		rfx_ok = false
	_check(rfx_ok and float((rfx.get("unique", {}) as Dictionary).get("trail_mult", 0.0)) > float((rfx.get("common", {}) as Dictionary).get("trail_mult", 9.0)),
		"rarity_fx 5 阶表驱动：unique 拖尾更强 + 朱砂裂痕 + 余烬粒子（不按武器名硬编码）")

	# DataLoader 接口
	var dl_ok: bool = true
	for tid in ids:
		var tpl: Dictionary = dl.call("get_weapon_template", tid) as Dictionary
		if tpl.is_empty() or str(tpl.get("type_id", "")) != tid:
			dl_ok = false
	_check(dl_ok and (dl.call("get_weapon_templates") as Dictionary).size() == 6, "DataLoader.get_weapon_template / get_weapon_templates 正常返回 6 类")
	_check(str((dl.call("get_weapon_template", "no_such_type") as Dictionary).get("type_id", "")) == "sword", "未知/缺失 weapon_type 回退默认 sword 模板")
	_check(not (dl.call("get_projectile_def", "ink_dart") as Dictionary).is_empty() and (dl.call("get_projectile_def", "missing") as Dictionary).is_empty(), "DataLoader.get_projectile_def 正常读取/缺失返回空")
	var bad_tpl: Dictionary = {"type_id": "bad_tpl", "display_name": "坏模板", "category": "melee", "speed_tag": "轻快", "range_tag": "均衡", "resource_type": "none", "resource_cost": 0.0, "combo_reset_time": 0.5, "combo_steps": [], "air_attack_step": {}}
	_check(not bool(dl.call("register_weapon_template", bad_tpl)) and not bool(dl.call("has_weapon_template", "bad_tpl")), "register_weapon_template 拒绝非法模板（缺 combo_steps/air_attack_step）")
	# 动态注册 + 重载还原
	var dyn_tpl: Dictionary = _make_test_katana_template()
	_check(bool(dl.call("register_weapon_template", dyn_tpl)) and bool(dl.call("has_weapon_template", "test_katana")) and (dl.call("get_weapon_templates") as Dictionary).size() == 7,
		"DataLoader.register_weapon_template 纯数据动态注册第 7 类 test_katana 成功")
	dl.call("reload_weapon_templates")
	_check(not bool(dl.call("has_weapon_template", "test_katana")) and (dl.call("get_weapon_templates") as Dictionary).size() == 6, "reload_weapon_templates 清除动态模板还原 6 类")

	# items.json 全部武器绑定合法 weapon_type，每类≥2 件不同品质
	var all_items: Array = dl.call("get_all_items") as Array
	var weapons: Array = []
	var type_rarities: Dictionary = {}
	var item_types_ok: bool = true
	for it_v in all_items:
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) != "weapon":
			continue
		weapons.append(it)
		var wt: String = str(it.get("weapon_type", ""))
		if not ids.has(wt):
			item_types_ok = false
			_failures.append("武器 %s weapon_type 非法: %s" % [str(it.get("id", "")), wt])
			continue
		var rar: String = str(it.get("rarity", "common"))
		if not type_rarities.has(wt):
			type_rarities[wt] = {}
		(type_rarities[wt] as Dictionary)[rar] = true
	_check(item_types_ok and weapons.size() == 18, "items.json 全部 %d 把武器均绑定合法 weapon_type（V9.4 新增第 18 把 hammer 武器）" % weapons.size())
	var every_type_two_tiers: bool = true
	for tid in ids:
		var rc: int = (type_rarities.get(tid, {}) as Dictionary).size()
		if rc < 2:
			every_type_two_tiers = false
			_failures.append("类型 %s 品质不足 2: %d" % [tid, rc])
	_check(every_type_two_tiers, "6 类武器每类≥2 件不同品质示例（含 hammer common+mystic，%s）" % str(type_rarities))
	# 旧档无 weapon_type 回补/回退 sword
	var legacy_def: Dictionary = {"id": "wpn_legacy_compat_test", "chapter_id": "ch1", "category": "equipment", "slot": "weapon", "rarity": "common", "name": "旧档无名剑", "stats": {"attack": 8}, "mastery_max": 30, "mastery_passive_id": "pas_ch1_steady_grip", "mind_cost": 1, "is_unique": false, "icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png"}
	dl.call("register_item", legacy_def)
	_check(str(dl.call("get_item_weapon_type", "wpn_legacy_compat_test")) == "sword" and str(dl.call("resolve_weapon_type_id", "ghost_type", "weapon")) == "sword",
		"旧档武器缺 weapon_type / 未知类型自动回退 sword")
	dl.call("unregister_item", "wpn_legacy_compat_test")
	# 掉落分层：unique 仅朱砂匣池；Boss 过渡武器保留；每类 unique 在章节独一池
	var loot_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tables.json")) as Dictionary
	var no_unique_in_loot: bool = true
	for ch_id in (loot_doc.get("chapters", {}) as Dictionary).keys():
		var tiers: Dictionary = ((loot_doc.get("chapters", {}) as Dictionary)[ch_id] as Dictionary).get("tiers", {}) as Dictionary
		for tier_name in tiers.keys():
			var iw: Dictionary = (tiers[tier_name] as Dictionary).get("item_weights", {}) as Dictionary
			for iid in iw.keys():
				var idef: Dictionary = dl.call("get_item", str(iid)) as Dictionary
				if bool(idef.get("is_unique", false)):
					no_unique_in_loot = false
					_failures.append("loot_tables %s/%s 出现 unique: %s" % [str(ch_id), str(tier_name), str(iid)])
	_check(no_unique_in_loot, "loot_tables.json 全部章节/层级零 unique 武器（绝世仅走朱砂匣池）")
	for rid in ["pro_04", "ch1_04"]:
		var gd: Array = ((dl.call("get_room", rid) as Dictionary).get("boss", {}) as Dictionary).get("guaranteed_drops", []) as Array
		var has_trans: bool = false
		var has_uniq_wpn: bool = false
		for gid in gd:
			var gdef: Dictionary = dl.call("get_item", str(gid)) as Dictionary
			if str(gdef.get("slot", "")) == "weapon" and not bool(gdef.get("is_unique", false)) and str(gdef.get("rarity", "")) in ["spirit", "rare"]:
				has_trans = true
			if str(gdef.get("slot", "")) == "weapon" and bool(gdef.get("is_unique", false)):
				has_uniq_wpn = true
		_check(has_trans and not has_uniq_wpn, "%s Boss 必掉池保留过渡好武器且零 unique 武器" % rid)
	var uniques: Array = dl.call("get_chapter_unique_items", "ch1") as Array
	var unique_types: Dictionary = {}
	for u_v in uniques:
		var u: Dictionary = u_v as Dictionary
		if str(u.get("slot", "")) == "weapon":
			unique_types[str(u.get("weapon_type", ""))] = true
	var all_types_have_unique: bool = true
	for tid in ids:
		if tid == "hammer":
			continue
		if not unique_types.has(tid):
			all_types_have_unique = false
	_check(all_types_have_unique and unique_types.size() == 5, "原 5 类模板各有绝世朱砂武器进入朱砂匣独一池（hammer 保持凡/极 2 档不新增 unique；%s）" % str(unique_types.keys()))
	var pack_ids: Array = dl.call("get_weapon_test_pack_item_ids") as Array
	var pack_type_rar: Dictionary = {}
	for pid in pack_ids:
		var pdef: Dictionary = dl.call("get_item", str(pid)) as Dictionary
		var pwt: String = str(pdef.get("weapon_type", ""))
		if not pack_type_rar.has(pwt):
			pack_type_rar[pwt] = {}
		(pack_type_rar[pwt] as Dictionary)[str(pdef.get("rarity", ""))] = true
	var pack_ok: bool = pack_ids.size() >= 10
	for tid in ids:
		if (pack_type_rar.get(tid, {}) as Dictionary).size() < 2:
			pack_ok = false
	_check(pack_ok, "GM 测试包自动选品覆盖 6 类×≥2 品质（共 %d 件）" % pack_ids.size())
	# 新示例武器实际进入掉落表（可刷到）
	var ch1_common_iw: Dictionary = (((loot_doc.get("chapters", {}) as Dictionary).get("ch1", {}) as Dictionary).get("tiers", {}) as Dictionary).get("common", {}).get("item_weights", {}) as Dictionary
	var ch1_elite_iw: Dictionary = (((loot_doc.get("chapters", {}) as Dictionary).get("ch1", {}) as Dictionary).get("tiers", {}) as Dictionary).get("elite", {}).get("item_weights", {}) as Dictionary
	_check(ch1_common_iw.has("wpn_v9_iron_axe") and ch1_common_iw.has("wpn_v9_bamboo_dart") and ch1_common_iw.has("wpn_v9_iron_greatsword")
		and ch1_common_iw.has("wpn_v9_iron_hammer") and ch1_elite_iw.has("wpn_v9_ink_dart") and ch1_elite_iw.has("wpn_v9_frost_dart") and ch1_elite_iw.has("wpn_v9_breaker_axe"),
		"V9/V9.4 新增多品质武器（含粗铁镇锤）接入 ch1 普通/精英掉落池（实际可刷）")
	# 零 ch2 / rooms 9 / skills 7 接口
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var ch2_rooms: int = 0
	for r_v in (rooms_doc.get("rooms", []) as Array):
		if str((r_v as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	var ch2_items: int = 0
	for it2_v in all_items:
		if str((it2_v as Dictionary).get("id", "")).begins_with("ch2_") or str((it2_v as Dictionary).get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check((rooms_doc.get("rooms", []) as Array).size() == 9 and ch2_rooms == 0 and ch2_items == 0, "红线保留：rooms 9 图 + 零 ch2 房间/物品（ch1_04 封印门占位）")
	var skills_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json")) as Dictionary
	var attacks: Dictionary = skills_doc.get("attacks", {}) as Dictionary
	_check(attacks.size() == 7 and attacks.has("light_1") and attacks.has("plunge") and not attacks.has("heavy"), "skills.json 保留 7 个基础动作兼容接口（light_1..4/air_1/2/plunge，无 heavy）")


func _make_test_katana_template() -> Dictionary:
	var step1: Dictionary = {
		"step_id": "katana_1", "windup": 0.05, "active": 0.08, "recovery": 0.10, "cancel_window": 0.03,
		"lunge_vx": 60.0, "hitbox_size": [50.0, 40.0], "hitbox_offset": [25.0, -18.0],
		"dmg_mult": 2.0, "flat_damage": 10.0, "posture_mult": 1.3, "hitstop_ms": 50, "shake": 3.0,
		"knockback": [120.0, -40.0], "hyper_armor": false, "breaks_shield": false, "projectile_id": "",
		"animation": "attack1", "pose_style": "slash", "sfx_tag": "swing_light", "vfx_arc_tag": "test_arc",
	}
	var step2: Dictionary = {
		"step_id": "katana_2", "windup": 0.06, "active": 0.09, "recovery": 0.12, "cancel_window": 0.04,
		"lunge_vx": 72.0, "hitbox_size": [56.0, 44.0], "hitbox_offset": [28.0, -18.0],
		"dmg_mult": 2.4, "flat_damage": 14.0, "posture_mult": 1.5, "hitstop_ms": 56, "shake": 3.4,
		"knockback": [150.0, -50.0], "hyper_armor": false, "breaks_shield": false, "projectile_id": "",
		"animation": "attack2", "pose_style": "slash", "sfx_tag": "swing_light", "vfx_arc_tag": "test_arc",
	}
	var air: Dictionary = step1.duplicate(true)
	air["step_id"] = "air_1"
	air["windup"] = 0.05
	var plunge: Dictionary = step2.duplicate(true)
	plunge["step_id"] = "plunge"
	plunge["lunge_vx"] = 0.0
	plunge["breaks_shield"] = true
	return {
		"type_id": "test_katana", "display_name": "试铸太刀", "category": "melee",
		"speed_tag": "轻快", "range_tag": "均衡",
		"resource_type": "none", "resource_cost": 0.0, "combo_reset_time": 0.52,
		"combo_steps": [step1, step2],
		"air_attack_step": air,
		"plunge_step": plunge,
		"vfx_arcs": {"test_arc": {"shape": "arc", "radius_x": 40.0, "radius_y": 25.0, "thickness": 12.0, "start_deg": -100.0, "end_deg": 70.0, "origin_x": 12.0, "heavy": false, "ink_hex": "#0b0e11", "edge_hex": "#73a8b8", "dry_hex": "#f0e8d6", "duration": 0.17}},
	}


# ==================== 2. 5 类模板严格读表 ====================
func _test_2_five_templates_strict() -> void:
	print("--- 2. 5 类模板装备后 Player 模板/段数/时序/判定框/位移/倍率/削韧/顿帧/霸体/破盾/投射物严格读表 ---")
	await _fresh_room()
	gs.set("ink_intent", 100.0)
	var tpls: Dictionary = {}
	for tid in ["sword", "spear", "greatsword", "axe", "ranged_dart", "hammer"]:
		tpls[tid] = dl.call("get_weapon_template", tid) as Dictionary
	var all_read_ok: bool = true
	var read_errors: Array[String] = []
	for tid in ["sword", "spear", "greatsword", "axe", "ranged_dart", "hammer"]:
		var item_id: String = str(TYPE_ITEMS[tid])
		_equip_weapon(item_id)
		_cancel_stop()
		gs.set("ink_intent", 100.0)
		player.call("set_facing", 1)
		player.call("clear_all_inputs")
		player.call("_finish_attack")
		player.set("_combo_step", 0)
		await _physics(1)
		var tpl: Dictionary = tpls[tid] as Dictionary
		var ptpl: Dictionary = player.call("get_weapon_template") as Dictionary
		if str(player.call("get_weapon_template_type_id")) != tid:
			all_read_ok = false
			read_errors.append("%s type_id 不符: %s" % [tid, str(player.call("get_weapon_template_type_id"))])
		if ptpl.get("combo_steps", []) != tpl.get("combo_steps", []):
			all_read_ok = false
			read_errors.append("%s Player 模板 combo_steps 与表不一致" % tid)
		if int(player.call("get_combo_step_count")) != (tpl.get("combo_steps", []) as Array).size():
			all_read_ok = false
			read_errors.append("%s 段数不符" % tid)
		if str(player.call("get_weapon_projectile_id")) != str((tpl.get("combo_steps", []) as Array)[0].get("projectile_id", "")):
			all_read_ok = false
			read_errors.append("%s 初始 projectile_id 不符" % tid)
		if str(player.call("get_weapon_vfx_tag")) != str((tpl.get("combo_steps", []) as Array)[0].get("vfx_arc_tag", "")):
			all_read_ok = false
			read_errors.append("%s 初始 vfx tag 不符" % tid)
		# 未出招时判定框预览已切换为新模板首段
		var prev: Dictionary = player.call("get_weapon_hitbox_preview") as Dictionary
		var s0: Dictionary = (tpl.get("combo_steps", []) as Array)[0] as Dictionary
		if not _arr_eq(prev.get("size", []), s0.get("hitbox_size", [])) or not _arr_eq(prev.get("offset", []), s0.get("hitbox_offset", [])):
			all_read_ok = false
			read_errors.append("%s 热切换后判定框预览不符: %s vs %s" % [tid, str(prev), str(s0.get("hitbox_size", []))])
		var steps: Array = tpl.get("combo_steps", []) as Array
		for i in range(steps.size()):
			var st: Dictionary = steps[i] as Dictionary
			player.call("_finish_attack")
			_cancel_stop()
			gs.set("ink_intent", 100.0)
			player.call("_queue_attack", "light", 0)
			await _physics(1)
			if str(player.get("_attack_id")) != str(st.get("step_id", "")):
				all_read_ok = false
				read_errors.append("%s 第 %d 段 _attack_id=%s != %s" % [tid, i + 1, str(player.get("_attack_id")), str(st.get("step_id", ""))])
			var sd: Dictionary = player.call("get_current_step_data") as Dictionary
			var timing: Dictionary = player.call("get_attack_timing") as Dictionary
			for f_pair in [["windup", "windup"], ["active", "active"], ["recovery", "recovery"], ["cancel_window", "cancel_window"], ["lunge_speed", "lunge_vx"], ["dmg_mult", "dmg_mult"], ["posture_mult", "posture_mult"], ["hitstop_ms", "hitstop_ms"], ["hyper_armor", "hyper_armor"], ["breaks_shield", "breaks_shield"], ["projectile_id", "projectile_id"], ["vfx_arc_tag", "vfx_arc_tag"], ["pose_style", "pose_style"], ["animation", "animation"]]:
				if not _val_eq(sd.get(str(f_pair[0])), st.get(str(f_pair[1]))):
					all_read_ok = false
					read_errors.append("%s 段%d 字段 %s 不符: %s vs %s" % [tid, i + 1, str(f_pair[0]), str(sd.get(str(f_pair[0]))), str(st.get(str(f_pair[1])))])
			if not _arr_eq(sd.get("hitbox_size", []), st.get("hitbox_size", [])):
				all_read_ok = false
				read_errors.append("%s 段%d hitbox_size 不符" % [tid, i + 1])
			var ho: Array = st.get("hitbox_offset", []) as Array
			if not is_equal_approx(float(sd.get("hitbox_offset_x", 0.0)), float(ho[0])) or not is_equal_approx(float(sd.get("hitbox_offset_y", 0.0)), float(ho[1])):
				all_read_ok = false
				read_errors.append("%s 段%d hitbox_offset 不符" % [tid, i + 1])
			if not is_equal_approx(float(timing.get("windup", -1.0)), float(st.get("windup", 0.0))) or not is_equal_approx(float(timing.get("active", -1.0)), float(st.get("active", 0.0))) or not is_equal_approx(float(timing.get("recovery", -1.0)), float(st.get("recovery", 0.0))):
				all_read_ok = false
				read_errors.append("%s 段%d timing raw 值不符" % [tid, i + 1])
			var expect_total: float = (float(st.get("windup", 0.0)) + float(st.get("active", 0.0)) + float(st.get("recovery", 0.0))) * float(timing.get("time_mult", 1.0))
			if not is_equal_approx(float(timing.get("total", 0.0)), expect_total):
				all_read_ok = false
				read_errors.append("%s 段%d total 不符 %.4f vs %.4f" % [tid, i + 1, float(timing.get("total", 0.0)), expect_total])
			# 判定框节点（近战段）与表值一致
			if str(st.get("projectile_id", "")).is_empty() and float((st.get("hitbox_size", [0.0, 0.0]) as Array)[0]) > 0.0:
				var prev2: Dictionary = player.call("get_weapon_hitbox_preview") as Dictionary
				if not _arr_eq(prev2.get("size", []), st.get("hitbox_size", [])):
					all_read_ok = false
					read_errors.append("%s 段%d 实际 AttackHitbox 尺寸不符" % [tid, i + 1])
				var node_pos: Vector2 = prev2.get("node_position", Vector2.ZERO) as Vector2
				if not node_pos.is_equal_approx(Vector2(float(ho[0]) * float(player.get("facing")), float(ho[1]))):
					all_read_ok = false
					read_errors.append("%s 段%d AttackHitbox 位置不符: %s" % [tid, i + 1, str(node_pos)])
			if str(st.get("projectile_id", "")) != "":
				if bool(player.get("_attack_hit_active")):
					all_read_ok = false
					read_errors.append("%s 段%d 远程招式误开近战判定" % [tid, i + 1])
			player.call("_finish_attack")
			await _physics(1)
	_check(all_read_ok, "6 类模板每段 windup/active/recovery/cancel_window/lunge_vx/hitbox_size/offset/dmg_mult/posture_mult/hitstop_ms/hyper_armor/breaks_shield/projectile_id/vfx/pose/animation 全部严格读表（%s）" % ("OK" if all_read_ok else str(read_errors.slice(0, 4))))
	# 差异化硬指标
	var sword_steps: Array = tpls["sword"].get("combo_steps", []) as Array
	var spear_steps: Array = tpls["spear"].get("combo_steps", []) as Array
	var gs_steps: Array = tpls["greatsword"].get("combo_steps", []) as Array
	var axe_steps: Array = tpls["axe"].get("combo_steps", []) as Array
	var dart_steps: Array = tpls["ranged_dart"].get("combo_steps", []) as Array
	var hammer_steps: Array = tpls["hammer"].get("combo_steps", []) as Array
	_check(sword_steps.size() == 3 and spear_steps.size() == 3 and gs_steps.size() == 3 and axe_steps.size() == 3 and dart_steps.size() == 3 and hammer_steps.size() == 3,
		"V9.4 首发 6 类段数：剑 3 / 枪 3 / 大剑 3 / 斧 3 / 暗器 3 / 重锤 3（全部 ≥3 段）")
	var sw_sz0: Array = (sword_steps[0] as Dictionary).get("hitbox_size", [0.0, 0.0]) as Array
	var sp_sz0: Array = (spear_steps[0] as Dictionary).get("hitbox_size", [0.0, 0.0]) as Array
	var sp_sz1: Array = (spear_steps[1] as Dictionary).get("hitbox_size", [0.0, 0.0]) as Array
	var sp_sz2: Array = (spear_steps[2] as Dictionary).get("hitbox_size", [0.0, 0.0]) as Array
	_check(float(sp_sz0[0]) >= float(sw_sz0[0]) * 1.6 - 0.01 and float(sp_sz0[1]) < float(sw_sz0[1])
		and float(sp_sz1[1]) > float(sp_sz0[1]) * 1.5 and float(sp_sz2[0]) > float(sp_sz0[0]) * 1.15,
		"长枪 3 段差异：直刺横向 ≥1.6×剑且窄（%s）/ 扫堂横拨宽横扫（%s）/ 远距穿心刺更长探（%s）" % [str(sp_sz0), str(sp_sz1), str(sp_sz2)])
	var gs_slow: bool = float((gs_steps[0] as Dictionary).get("windup", 0.0)) > float((sword_steps[0] as Dictionary).get("windup", 0.0)) * 1.5
	var gs_hs_ok: bool = true
	var gs_armor_ok: bool = true
	for gs_v in gs_steps:
		var gs_s: Dictionary = gs_v as Dictionary
		var hs: int = int(gs_s.get("hitstop_ms", 0))
		if hs < 65 or hs > 90:
			gs_hs_ok = false
		if not bool(gs_s.get("hyper_armor", false)):
			gs_armor_ok = false
	_check(gs_slow and gs_hs_ok and gs_armor_ok and gs_steps.size() == 3, "大剑 3 段重劈（重竖劈→回旋横斩→跳砸重劈）：前摇明显更慢（%.2fs vs %.2fs）、顿帧 65~90ms、全程 hyper_armor 霸体" % [float((gs_steps[0] as Dictionary).get("windup", 0.0)), float((sword_steps[0] as Dictionary).get("windup", 0.0))])
	var axe_breaks: bool = true
	var axe_posture: bool = true
	var axe_kb_heavy: bool = true
	for axe_v in axe_steps:
		var ax: Dictionary = axe_v as Dictionary
		if not bool(ax.get("breaks_shield", false)):
			axe_breaks = false
		if float(ax.get("posture_mult", 0.0)) <= float((sword_steps[0] as Dictionary).get("posture_mult", 1.0)):
			axe_posture = false
		if float((ax.get("knockback", [0.0, 0.0]) as Array)[0]) <= float(((sword_steps[0] as Dictionary).get("knockback", [0.0, 0.0]) as Array)[0]):
			axe_kb_heavy = false
	_check(axe_breaks and axe_posture and axe_kb_heavy, "斧头 3 段：全段破盾 breaks_shield、削韧倍率高于长剑、击退更沉重")
	# V9.4/V9.5 重锤 3 段：横抡→过顶砸地(震荡)→蓄力震波砸(更大震荡/更深顿帧)
	var hm_shock: bool = float((hammer_steps[1] as Dictionary).get("shock_radius", 0.0)) > 0.0 and float((hammer_steps[2] as Dictionary).get("shock_radius", 0.0)) > float((hammer_steps[1] as Dictionary).get("shock_radius", 0.0))
	var hm_hitstop: bool = int((hammer_steps[2] as Dictionary).get("hitstop_ms", 0)) > int((hammer_steps[0] as Dictionary).get("hitstop_ms", 0))
	_check(hm_shock and hm_hitstop and not bool((hammer_steps[0] as Dictionary).get("breaks_shield", true)) and bool((hammer_steps[2] as Dictionary).get("breaks_shield", false)),
		"重锤 3 段：横抡→过顶砸地（shock_radius=%.0f）→蓄力震波砸（shock_radius=%.0f、更深顿帧 %dms、破盾）" % [float((hammer_steps[1] as Dictionary).get("shock_radius", 0.0)), float((hammer_steps[2] as Dictionary).get("shock_radius", 0.0)), int((hammer_steps[2] as Dictionary).get("hitstop_ms", 0))])
	var dart_cfg_ok: bool = str(tpls["ranged_dart"].get("category", "")) == "ranged" and str(tpls["ranged_dart"].get("resource_type", "")) == "ink_intent" and float(tpls["ranged_dart"].get("resource_cost", 0.0)) > 0.0
	var dart_steps_ok: bool = true
	for d_idx in range(dart_steps.size()):
		var ds: Dictionary = dart_steps[d_idx] as Dictionary
		if float(ds.get("lunge_vx", 99.0)) > 0.0 or float(ds.get("posture_mult", 9.0)) > 0.6 or str(ds.get("projectile_id", "")) != "ink_dart":
			dart_steps_ok = false
		if not _arr_eq(ds.get("hitbox_size", [1.0, 1.0]), [0.0, 0.0]):
			dart_steps_ok = false
	_check(dart_cfg_ok and dart_steps_ok, "暗器：category=ranged、无前冲 lunge_vx<=0（末段后撤）、零近战框、posture_mult 明显低于近战、projectile_id=ink_dart、基础耗墨 %.1f/次" % float(tpls["ranged_dart"].get("resource_cost", 0.0)))
	# 攻速/手感排序：轻快武器（长剑/长枪）< 斧头 < 大剑（单段总时长）
	var sword_t: float = _step_total(sword_steps[0] as Dictionary)
	var spear_t: float = _step_total(spear_steps[0] as Dictionary)
	var axe_t: float = _step_total(axe_steps[0] as Dictionary)
	var gs_t: float = _step_total(gs_steps[0] as Dictionary)
	_check(sword_t < 0.40 and spear_t < 0.40 and maxf(sword_t, spear_t) < axe_t and axe_t < gs_t, "单段节奏差异：轻快（长剑 %.2fs / 长枪 %.2fs）< 斧头 %.2fs < 大剑 %.2fs" % [sword_t, spear_t, axe_t, gs_t])


func _step_total(st: Dictionary) -> float:
	return float(st.get("windup", 0.0)) + float(st.get("active", 0.0)) + float(st.get("recovery", 0.0))


func _arr_eq(a: Variant, b: Variant) -> bool:
	if typeof(a) != TYPE_ARRAY or typeof(b) != TYPE_ARRAY:
		return false
	var aa: Array = a as Array
	var bb: Array = b as Array
	if aa.size() != bb.size():
		return false
	for i in range(aa.size()):
		if not _val_eq(aa[i], bb[i]):
			return false
	return true


func _val_eq(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_INT or typeof(b) == TYPE_FLOAT or typeof(b) == TYPE_INT:
		return is_equal_approx(float(a), float(b))
	return str(a) == str(b)


# ==================== 3. 同模板不同品质：共享招式、伤害随面板缩放、unique 特效独立 ====================
func _test_3_quality_scaling_same_steps() -> void:
	print("--- 3. 同模板不同品质：共享 combo_steps，实际命中伤害随面板/品质缩放；unique 特效独立于招式 ---")
	await _fresh_room()
	_equip_weapon("wpn_ch1_nameless_sword")
	_cancel_stop()
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var orig_crit: float = float(stats.get("crit_chance", 0.0))
	stats["crit_chance"] = -10.0
	player.set("_dash_crit_timer", 0.0)
	var dummy: Node = await _spawn_dummy("quality", Vector2(30.0, 0.0))
	var items: Array = ["wpn_ch1_nameless_sword", "wpn_ch1_bamboo_blade", "wpn_v9_crimson_sword"]
	var damages: Array[int] = []
	var panels: Array[float] = []
	var step_mult: Array[float] = []
	var step_flat: Array[float] = []
	var step_hitbox: Array = []
	var step_posture: Array[float] = []
	var templates_same: bool = true
	var first_steps: Array = []
	for i in range(items.size()):
		_equip_weapon(str(items[i]))
		_cancel_stop()
		gs.call("recalculate_player_stats")
		var st2: Dictionary = gs.get("computed_stats") as Dictionary
		st2["crit_chance"] = -10.0
		player.set("_dash_crit_timer", 0.0)
		player.set("_combo_step", 0)
		player.call("_finish_attack")
		player.global_position = dummy.global_position + Vector2(-30.0, 0.0)
		player.call("set_facing", 1)
		await _physics(1)
		gs.set("ink_intent", 100.0)
		player.call("_queue_attack", "light", 0)
		await _physics(1)
		var sd: Dictionary = player.call("get_current_step_data") as Dictionary
		var expect_dmg: int = int(gs.call("compute_weapon_step_damage", sd, false))
		var hp_before: int = int(dummy.get("current_hp"))
		player.call("_apply_attack_to_enemy", dummy)
		var dealt: int = hp_before - int(dummy.get("current_hp"))
		_cancel_stop()
		damages.append(dealt)
		panels.append(float(gs.call("get_panel_attack")))
		step_mult.append(float(sd.get("dmg_mult", 0.0)))
		step_flat.append(float(sd.get("flat_damage", 0.0)))
		step_hitbox.append(sd.get("hitbox_size", []))
		step_posture.append(float(sd.get("posture_mult", 0.0)))
		var tpl: Dictionary = player.call("get_weapon_template") as Dictionary
		if first_steps.is_empty():
			first_steps = (tpl.get("combo_steps", []) as Array).duplicate(true)
		elif (tpl.get("combo_steps", []) as Array) != first_steps:
			templates_same = false
		_check(dealt == expect_dmg and dealt > 0, "「%s」实际命中伤害 %d == 面板公式值 %d（面板攻 %.1f）" % [str((dl.call("get_item", str(items[i])) as Dictionary).get("name", "")), dealt, expect_dmg, float(gs.call("get_panel_attack"))])
		player.call("_finish_attack")
		await _physics(1)
	_check(templates_same and step_mult[0] == step_mult[1] and step_mult[1] == step_mult[2] and step_flat[0] == step_flat[1] and step_flat[1] == step_flat[2]
		and step_posture[0] == step_posture[1] and step_posture[1] == step_posture[2] and _arr_eq(step_hitbox[0], step_hitbox[1]) and _arr_eq(step_hitbox[1], step_hitbox[2]),
		"同 sword 模板三品质武器共享完全一致的 combo_steps / dmg_mult %.2f / flat %.1f / posture %.2f / hitbox %s（品质不改招式）" % [step_mult[0], step_flat[0], step_posture[0], str(step_hitbox[0])])
	_check(panels[0] < panels[1] and panels[1] < panels[2] and damages[0] < damages[1] and damages[1] < damages[2],
		"品质→面板→实际伤害正确缩放：凡 %d / 良 %d / 绝 %d（面板 %.1f / %.1f / %.1f）" % [damages[0], damages[1], damages[2], panels[0], panels[1], panels[2]])
	# 同一品质下不同武器类型也共享模板（spear 两品质：巡山铁枪 rare vs 朱砂·断江枪 unique）
	_equip_weapon("wpn_ch1_patrol_spear")
	var spear_a: Dictionary = player.call("get_weapon_template") as Dictionary
	var spear_a_steps: Array = (spear_a.get("combo_steps", []) as Array).duplicate(true)
	_equip_weapon("wpn_v9_crimson_spear")
	var spear_b: Dictionary = player.call("get_weapon_template") as Dictionary
	_check(str(spear_a.get("type_id", "")) == "spear" and (spear_b.get("combo_steps", []) as Array) == spear_a_steps and (spear_b.get("combo_steps", []) as Array).size() == 3,
		"长枪稀有「巡山铁枪」与绝世「朱砂·断江枪」共享同一套 3 段 combo_steps 模板")
	# unique 光效/朱砂裂痕/余烬标记独立于 combo（由 rarity_fx 数据驱动）
	var unique_fx: Dictionary = player.call("get_weapon_fx_profile") as Dictionary
	_equip_weapon("wpn_ch1_nameless_sword")
	var common_fx: Dictionary = player.call("get_weapon_fx_profile") as Dictionary
	_check(bool(unique_fx.get("crimson_cracks", false)) and bool(unique_fx.get("embers", false)) and not bool(common_fx.get("crimson_cracks", true)) and not bool(common_fx.get("embers", true))
		and float(unique_fx.get("trail_mult", 0.0)) > float(common_fx.get("trail_mult", 9.0)),
		"绝世朱砂叠加朱砂裂痕+余烬粒子且拖尾强度 %.2f > 凡品 %.2f（数据驱动，不按武器名硬编码）" % [float(unique_fx.get("trail_mult", 0.0)), float(common_fx.get("trail_mult", 0.0))])
	# unique 出招实际生成余烬粒子 + 墨弧带朱砂裂痕标记
	_equip_weapon("wpn_v9_crimson_sword")
	_cancel_stop()
	gs.set("ink_intent", 100.0)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(not get_nodes_in_group("weapon_unique_embers").is_empty(), "绝世武器出招生成余烬粒子节点（weapon_unique_embers）")
	for arc_v in room.get_children():
		if arc_v.get_script() != null and str((arc_v.get_script() as Script).resource_path).contains("InkSlashArc"):
			_check(bool(arc_v.get("crimson_cracks")) and bool(arc_v.get("has_ember_fx")) and float(arc_v.get("trail_mult")) > 1.0, "绝世武器刀光携带朱砂裂痕 + 余烬 + 强化拖尾标记")
			break
	player.call("_finish_attack")
	_cancel_stop()
	stats = gs.get("computed_stats") as Dictionary
	stats["crit_chance"] = orig_crit
	_equip_weapon("wpn_ch1_nameless_sword")
	dummy.queue_free()
	await _frames(2)


# ==================== 4. 动态注册第 6 类 weapon_type（不改 Player.gd） ====================
func _test_4_dynamic_sixth_type() -> void:
	print("--- 4. 动态注册第 6 类 test_katana：零状态机改动可解析/可攻击/自定义段数时序判定倍率 ---")
	await _fresh_room()
	gs.set("ink_intent", 100.0)
	var tpl: Dictionary = _make_test_katana_template()
	_check(bool(dl.call("register_weapon_template", tpl)) and bool(dl.call("has_weapon_template", "test_katana")), "纯数据注册 test_katana 模板成功（含内联 vfx_arcs）")
	var item_def: Dictionary = {
		"id": "wpn_test_katana", "chapter_id": "ch1", "category": "equipment", "slot": "weapon",
		"weapon_type": "test_katana", "rarity": "rare", "name": "试铸太刀", "icon_glyph": "太刀",
		"description": "测试注入的第 6 类武器。", "stats": {"attack": 20}, "mastery_max": 60,
		"mastery_passive_id": "pas_ch1_steady_grip", "mind_cost": 2, "is_unique": false,
		"epitaph": "「第六种招式，只写进了配置表。」", "dismantle_yield": {"ink_crystal": 4},
		"icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png",
	}
	_check(bool(dl.call("register_item", item_def)), "动态注册第 6 类武器实例 wpn_test_katana 成功")
	var uid: String = _equip_weapon("wpn_test_katana")
	_cancel_stop()
	_check(not uid.is_empty() and str(player.call("get_weapon_template_type_id")) == "test_katana", "装备第 6 类武器后 Player 立即解析模板（无需修改状态机）")
	_check(int(player.call("get_combo_step_count")) == 2 and str(player.call("get_weapon_vfx_tag")) == "test_arc", "第 6 类自定义 2 段连击与内联刀光 tag 生效")
	# 试靶
	var dummy: Node = await _spawn_dummy("katana", Vector2(28.0, 0.0))
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var orig_crit: float = float(stats.get("crit_chance", 0.0))
	stats["crit_chance"] = -10.0
	player.set("_dash_crit_timer", 0.0)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	var damages: Array[int] = []
	for i in range(2):
		player.call("_finish_attack")
		_cancel_stop()
		player.call("_queue_attack", "light", 0)
		await _physics(1)
		var expect_id: String = "katana_%d" % (i + 1)
		var sd: Dictionary = player.call("get_current_step_data") as Dictionary
		var hp0: int = int(dummy.get("current_hp"))
		player.call("_apply_attack_to_enemy", dummy)
		var dealt: int = hp0 - int(dummy.get("current_hp"))
		damages.append(dealt)
		var expect_dmg: int = int(gs.call("compute_weapon_step_damage", sd, false))
		_check(str(player.get("_attack_id")) == expect_id and dealt == expect_dmg and dealt > 0,
			"第 6 类第 %d 段：_attack_id=%s 命中伤害 %d == 表驱动公式 %d" % [i + 1, str(player.get("_attack_id")), dealt, expect_dmg])
		_check(is_equal_approx(float(sd.get("hitbox_size", [0.0, 0.0])[0]), 50.0 if i == 0 else 56.0) and is_equal_approx(float(sd.get("windup", 0.0)), 0.05 if i == 0 else 0.06)
			and is_equal_approx(float(sd.get("dmg_mult", 0.0)), 2.0 if i == 0 else 2.4) and is_equal_approx(float(sd.get("posture_mult", 0.0)), 1.3 if i == 0 else 1.5),
			"第 6 类第 %d 段自定义时序/判定框/倍率/削韧严格读表" % (i + 1))
		_cancel_stop()
	# 第 6 类末段通用玄墨终结霸体（不依赖武器种类）
	gs.set("unlocked_mechanics", {"heavy_super_armor": true})
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(not bool(player.call("is_finisher_super_armor_active")), "第 6 类第 1 段不触发玄墨终结霸体")
	player.call("_finish_attack")
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "katana_2" and bool(player.call("is_finisher_super_armor_active")), "第 6 类自定义 2 段模板末段自动判定为玄墨终结（通用末段，零代码改动）")
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	var hp_armor: int = int(gs.get("current_hp"))
	var armor_ok: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(armor_ok and int(gs.get("current_hp")) < hp_armor and bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "katana_2" and float(player.get("_hurt_timer")) <= 0.0,
		"第 6 类末段解锁玄墨终结后受击不打断、不击退、正常承伤")
	gs.set("unlocked_mechanics", {})
	player.call("_finish_attack")
	_cancel_stop()
	stats = gs.get("computed_stats") as Dictionary
	stats["crit_chance"] = orig_crit
	# 清理：切回真武器 -> 分解测试实例 -> 注销动态物品/模板
	_equip_weapon("wpn_ch1_nameless_sword")
	inv.call("dismantle_instance", uid, true)
	dl.call("unregister_item", "wpn_test_katana")
	dl.call("reload_weapon_templates")
	player.call("_finish_attack")
	await _physics(1)
	_check(not bool(dl.call("has_weapon_template", "test_katana")) and (dl.call("get_weapon_templates") as Dictionary).size() == 6 and not bool(inv.call("has_owned_item_id", "wpn_test_katana")),
		"动态第 7 类测试后清理：注销动态物品/模板还原 6 类，不污染存档与后续测试")
	_check(str(player.call("get_weapon_template_type_id")) == "sword", "清理后 Player 回到长剑模板")
	dummy.queue_free()
	await _frames(2)


# ==================== 5. 远程暗器：真实投射物 + 扣墨意 + 命中/回收 + 墨意不足安全提示 ====================
func _test_5_ranged_dart_projectile_ink() -> void:
	print("--- 5. 远程暗器：生成数据驱动投射物 + 扣墨意 + 命中伤害 + 撞墙/过期回收 + 墨意不足安全提示 ---")
	await _fresh_room()
	_equip_weapon("wpn_v9_bamboo_dart")
	_cancel_stop()
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	player.global_position = Vector2(160.0, 230.0)
	player.call("set_facing", 1)
	await _physics(3)
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var orig_crit: float = float(stats.get("crit_chance", 0.0))
	stats["crit_chance"] = -10.0
	player.set("_dash_crit_timer", 0.0)
	var dummy: Node = await _spawn_dummy("dart", Vector2(62.0, 0.0))
	var proj_def: Dictionary = dl.call("get_projectile_def", "ink_dart") as Dictionary
	gs.set("ink_intent", 50.0)
	var ink0: float = float(gs.get("ink_intent"))
	var fire0: int = int(player.get("projectile_fire_count"))
	var poise0: float = float(dummy.get("current_poise"))
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "dart_1" and is_equal_approx(float(gs.get("ink_intent")), ink0 - float((dl.call("get_weapon_template", "ranged_dart") as Dictionary).get("resource_cost", 4.0))),
		"暗器起手扣除少量墨意 %.1f → %.1f（模板 resource_cost）" % [ink0, float(gs.get("ink_intent"))])
	_check(str((player.get("_attack_data") as Dictionary).get("projectile_id", "")) == "ink_dart" and not bool(player.get("_attack_hit_active")), "暗器招式走 projectile_id 不启用近战判定框")
	# 等待 active 起点发弹（windup 0.06s ≈ 4 帧）
	var proj_node: Node = null
	for _f in range(16):
		await physics_frame
		var fired: Dictionary = player.get("last_projectile_fired") as Dictionary
		if not fired.is_empty() and int(player.get("projectile_fire_count")) > fire0:
			proj_node = fired.get("node", null) as Node
			break
	_check(proj_node != null and is_instance_valid(proj_node) and int(player.get("projectile_fire_count")) == fire0 + 1, "暗器出手生成真实投射物实体（WeaponProjectile）")
	var fired_info: Dictionary = player.get("last_projectile_fired") as Dictionary
	var pnode_ok: bool = proj_node != null and is_instance_valid(proj_node)
	if pnode_ok:
		pnode_ok = proj_node.is_in_group("weapon_projectiles") and str(proj_node.get_meta("projectile_id", "")) == "ink_dart" \
			and is_equal_approx(float(proj_node.get_meta("speed", 0.0)), float(proj_def.get("speed", -1.0))) \
			and is_equal_approx(float(proj_node.get_meta("lifetime", 0.0)), float(proj_def.get("lifetime", -1.0))) \
			and _arr_eq(proj_node.get_meta("size_cfg", []), proj_def.get("size", [])) \
			and int(proj_node.get_meta("pierce", -1)) == int(proj_def.get("pierce", -2)) \
			and str(proj_node.get_meta("color_hex", "")) == str(proj_def.get("color_hex", "")) \
			and str(proj_node.get_meta("hit_sfx_tag", "")) == str(proj_def.get("hit_sfx_tag", ""))
	_check(pnode_ok, "投射物节点速度/寿命/尺寸/穿透/水墨配色/命中音效全部来自 projectiles.ink_dart 注册表")
	var expect_dmg: int = int(fired_info.get("damage", 0))
	var expect_formula: int = int(gs.call("compute_weapon_step_damage", player.get("_attack_data") as Dictionary, false))
	_check(expect_dmg == expect_formula and expect_dmg > 0, "投射物伤害按暗器面板 × 模板 dmg_mult + 底值结算（%d）" % expect_dmg)
	# 等待命中试靶
	var hit_ok: bool = false
	for _f in range(40):
		await physics_frame
		if int(dummy.get("current_hp")) < 99999:
			hit_ok = true
			break
	_cancel_stop()
	var dealt: int = 99999 - int(dummy.get("current_hp"))
	var poise_delta: float = poise0 - float(dummy.get("current_poise"))
	_check(hit_ok and dealt == expect_dmg, "暗器弹道命中试靶造成面板/模板伤害 %d（实际 %d）" % [expect_dmg, dealt])
	_check(poise_delta > 0.0 and poise_delta <= 6.0, "暗器轻削韧：单发削韧 %.2f（posture_mult 0.25，远低于近战）" % poise_delta)
	await _frames(2)
	_check(proj_node == null or not is_instance_valid(proj_node), "命中后投射物回收（pierce=0 单目标即销毁）")
	# 连发第二段扣墨 + 回收（无目标方向）
	gs.set("ink_intent", 50.0)
	player.call("_finish_attack")
	player.set("_combo_step", 1)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "dart_2" and is_equal_approx(float(gs.get("ink_intent")), 44.0), "暗器连发第 2 段（3 枚扇形散射）扣墨意 50 → 44（_attack_id=dart_2）")
	# 等待第 2 发过期回收（寿命 0.62s ≈ 38 帧）
	for _f in range(56):
		await physics_frame
		if get_nodes_in_group("weapon_projectiles").is_empty():
			break
	_check(get_nodes_in_group("weapon_projectiles").is_empty(), "暗器弹道飞行至寿命上限后自动回收（无残留节点）")
	# 墨意不足：安全轻提示、不生成、不扣负、不卡死
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	_cancel_stop()
	gs.set("ink_intent", 2.0)
	player.call("clear_all_inputs")
	await _physics(1)
	var fire_before_deny: int = int(player.get("projectile_fire_count"))
	player.call("_queue_attack", "light", 0)
	await _physics(3)
	_check(not bool(player.get("_is_attacking")) and str(player.get("last_attack_denied_reason")) == "ink_intent" and is_equal_approx(float(gs.get("ink_intent")), 2.0),
		"墨意不足（2.0 < 4）时拒绝起手：不进入攻击、不扣墨（仍 2.0，不扣成负数）")
	_check(str(player.get("_micro_hint_raw")).contains("墨意不足") and bool((player.get("_micro_hint_panel") as Control).visible), "墨意不足弹出安全轻提示「%s」" % str(player.get("_micro_hint_raw")))
	_check(int(player.get("projectile_fire_count")) == fire_before_deny and get_nodes_in_group("weapon_projectiles").is_empty(), "墨意不足不生成投射物实体")
	gs.set("ink_intent", 0.0)
	player.set("last_attack_denied_reason", "")
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	_check(not bool(player.get("_is_attacking")) and is_equal_approx(float(gs.get("ink_intent")), 0.0) and str(player.get("last_attack_denied_reason")) == "ink_intent", "墨意为 0 时同样安全拒绝且不扣负、不报错不卡死")
	# 墨意恢复后可正常出手；旧 ink_intent 资源接口保持
	gs.call("refill_ink_intent")
	_check(is_equal_approx(float(gs.get("ink_intent")), float(gs.get("max_ink_intent"))) and bool(gs.call("consume_ink_intent", 4.0)), "refill_ink_intent / consume_ink_intent 旧墨意接口保持正常")
	player.set("last_attack_denied_reason", "")
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	_check(bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "dart_1", "墨意回满后暗器恢复正常出手")
	player.call("_finish_attack")
	_cancel_stop()
	stats = gs.get("computed_stats") as Dictionary
	stats["crit_chance"] = orig_crit
	for n in get_nodes_in_group("weapon_projectiles"):
		if is_instance_valid(n):
			n.queue_free()
	dummy.queue_free()
	await _frames(2)


# ==================== 6. 背包热切换：不重载场景即时生效 + 出招中切换安全复位 ====================
func _test_6_hot_switch() -> void:
	print("--- 6. 背包热切换：equipment_changed 即时切换模板/判定框/刀光/投射物（不重载场景），出招中切换安全复位 ---")
	await _fresh_room()
	var player_id: int = player.get_instance_id()
	var room_id: int = room.get_instance_id()
	gs.set("ink_intent", 100.0)
	var seq: Array = [
		["wpn_ch1_nameless_sword", "sword", 3, "sword_arc", "", "light_1"],
		["wpn_ch1_patrol_spear", "spear", 3, "spear_thrust", "", "spear_1"],
		["wpn_ch1_xuanmo_greatsword", "greatsword", 3, "greatsword_arc", "", "greatsword_1"],
		["wpn_ch1_warhammer", "hammer", 3, "hammer_arc", "", "hammer_1"],
		["wpn_v9_bamboo_dart", "ranged_dart", 3, "dart_glint", "ink_dart", "dart_1"],
		["wpn_ch1_nameless_sword", "sword", 3, "sword_arc", "", "light_1"],
	]
	var all_ok: bool = true
	var details: Array[String] = []
	for entry_v in seq:
		var e: Array = entry_v as Array
		var item_id: String = str(e[0])
		var expect_type: String = str(e[1])
		var uid: String = _add_weapon(item_id)
		inv.call("equip_instance", uid, "weapon", true)
		# 不等待/不重载场景，立即检查热切换结果
		var tpl: Dictionary = dl.call("get_weapon_template", expect_type) as Dictionary
		var s0: Dictionary = (tpl.get("combo_steps", []) as Array)[0] as Dictionary
		var prev: Dictionary = player.call("get_weapon_hitbox_preview") as Dictionary
		if str(player.call("get_weapon_template_type_id")) != expect_type \
			or int(player.call("get_combo_step_count")) != int(e[2]) \
			or str(player.call("get_weapon_vfx_tag")) != str(e[3]) \
			or str(player.call("get_weapon_projectile_id")) != str(e[4]) \
			or not _arr_eq(prev.get("size", []), s0.get("hitbox_size", [])) \
			or not _arr_eq(prev.get("offset", []), s0.get("hitbox_offset", [])):
			all_ok = false
			details.append("%s: type=%s n=%d vfx=%s proj=%s prev=%s" % [item_id, str(player.call("get_weapon_template_type_id")), int(player.call("get_combo_step_count")), str(player.call("get_weapon_vfx_tag")), str(player.call("get_weapon_projectile_id")), str(prev)])
		player.call("_finish_attack")
		player.set("_combo_step", 0)
		_cancel_stop()
		gs.set("ink_intent", 100.0)
		player.global_position = Vector2(160.0, 230.0)
		await _physics(1)
		player.call("_queue_attack", "light", 0)
		await _physics(1)
		if str(player.get("_attack_id")) != str(e[5]):
			all_ok = false
			details.append("%s attack_id=%s expect=%s" % [item_id, str(player.get("_attack_id")), str(e[5])])
		player.call("_finish_attack")
		await _physics(1)
	_check(all_ok and player.get_instance_id() == player_id and room.get_instance_id() == room_id,
		"切换 剑→枪→大剑→重锤→暗器→剑 全部即时生效且场景/Player 实例未重载（%s）" % ("OK" if all_ok else str(details)))
	# 出招中切换：不残留旧判定/旧模板
	_equip_weapon("wpn_ch1_nameless_sword")
	_cancel_stop()
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(2)
	_check(bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "light_1", "长剑出招中（_is_attacking=true）")
	var gs_uid: String = _add_weapon("wpn_ch1_xuanmo_greatsword")
	inv.call("equip_instance", gs_uid, "weapon", true)
	_check(not bool(player.get("_is_attacking")) and str(player.get("_attack_phase")) == "none" and not bool(player.get("attack_hitbox").get("monitoring")) and (player.get("_hit_targets") as Dictionary).is_empty(),
		"出招中切换武器：安全结束旧招式、关闭旧 hitbox、清空命中记录（无旧判定残留）")
	var gs_prev: Dictionary = player.call("get_weapon_hitbox_preview") as Dictionary
	var gs_tpl: Dictionary = dl.call("get_weapon_template", "greatsword") as Dictionary
	_check(str(player.call("get_weapon_template_type_id")) == "greatsword" and _arr_eq(gs_prev.get("size", []), ((gs_tpl.get("combo_steps", []) as Array)[0] as Dictionary).get("hitbox_size", []))
		and str(player.call("get_weapon_vfx_tag")) == "greatsword_arc" and bool((player.get("_attack_data") as Dictionary).get("hyper_armor", false)),
		"切换后立即生效大剑模板：判定框/刀光/霸体标记全部刷新")
	# 切回剑恢复
	_equip_weapon("wpn_ch1_nameless_sword")
	_cancel_stop()
	_check(str(player.call("get_weapon_template_type_id")) == "sword" and int(player.call("get_combo_step_count")) == 3 and str(player.call("get_weapon_vfx_tag")) == "sword_arc" and str(player.call("get_weapon_projectile_id")) == "",
		"切回长剑恢复 3 段/剑弧/无投射物配置")


# ==================== 7. 静态守卫：Player.gd 零武器种类分支硬编码 ====================
func _test_7_static_guard() -> void:
	print("--- 7. 静态守卫：Player.gd 无 weapon_type 分支/五种武器名硬编码；DataLoader 模板驱动接口齐备 ---")
	var player_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var dl_src: String = FileAccess.get_file_as_string("res://scripts/autoload/DataLoader.gd")
	var no_type_token: bool = not player_src.contains("weapon_type")
	var re_match: RegEx = RegEx.new()
	re_match.compile("match\\s+[^\\n]*weapon_type")
	var re_branch: RegEx = RegEx.new()
	re_branch.compile("(if|elif|while)\\s+[^\\n]*weapon_type\\s*(==|!=|in\\b)")
	_check(no_type_token and re_match.search(player_src) == null and re_branch.search(player_src) == null, "Player.gd 零 weapon_type 分支/比较（静态正则 + 无 token）")
	var no_literals: bool = true
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"axe\"", "\"ranged_dart\""]:
		if player_src.contains(lit):
			no_literals = false
			_failures.append("Player.gd 出现武器种类字面量: %s" % lit)
	_check(no_literals, "Player.gd 攻击状态机零五种武器名硬编码字面量")
	var driven_tokens: Array[String] = ["get_weapon_template", "get_projectile_def", "combo_steps", "get_equipped_template_id", "get_equipped_weapon_rarity", "air_attack_step", "plunge_step", "_is_finisher_attack", "breaks_shield", "hyper_armor"]
	var missing: Array[String] = []
	for tk in driven_tokens:
		if not player_src.contains(tk):
			missing.append(tk)
	_check(missing.is_empty(), "Player.gd 完全由模板字段驱动（combo_steps/projectile_id/hyper_armor/breaks_shield/air/plunge/终结通用判定）")
	var dl_tokens: Array[String] = ["func get_weapon_template", "func get_weapon_templates", "func register_weapon_template", "func get_projectile_def", "func register_item", "func validate_weapon_template"]
	var dl_missing: Array[String] = []
	for tk2 in dl_tokens:
		if not dl_src.contains(tk2):
			dl_missing.append(tk2)
	_check(dl_missing.is_empty(), "DataLoader 提供 get/register 武器模板 + 投射物 + 动态物品接口")
	_check(not dl_src.contains("match weapon_type") and not dl_src.contains("if weapon_type =="), "DataLoader 本身也不含按 weapon_type 分支逻辑（纯数据查表）")


# ==================== 8. 兼容与红线：通用玄墨终结 / 13 动作 / skills 7 / 音频真实池 / V8.4 保留 ====================
func _test_8_compat_and_redlines() -> void:
	print("--- 8. 兼容与红线：通用玄墨终结霸体 / heavy_super_armor / 13 动作 / execute=V/Y / skill_wheel=Q/RT / 真实音频池 / V8.4 保留 ---")
	await _fresh_room()
	# 长剑第 3 段（末段）= 旧终结行为等价
	_equip_weapon("wpn_ch1_nameless_sword")
	gs.set("unlocked_mechanics", {"heavy_super_armor": true})
	_cancel_stop()
	player.call("_finish_attack")
	player.set("_combo_step", 1)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "light_2" and not bool(player.call("is_finisher_super_armor_active")), "长剑第 2 段非终结段：不激活玄墨终结霸体")
	player.call("_finish_attack")
	player.set("_combo_step", 2)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "light_3" and bool(player.call("is_finisher_super_armor_active")), "长剑第 3 段（末段）通用判定为玄墨终结（等价旧第 4 段终结）")
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	var hp0: int = int(gs.get("current_hp"))
	var ok_hit: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(ok_hit and int(gs.get("current_hp")) < hp0 and bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "light_3" and float(player.get("_hurt_timer")) <= 0.0,
		"长剑末段解锁 heavy_super_armor 后受击不打断、不击退、正常承伤（xm_t4 机制保持）")
	player.call("_finish_attack")
	_cancel_stop()
	# 大剑末段 / 首段
	_equip_weapon("wpn_ch1_xuanmo_greatsword")
	gs.set("unlocked_mechanics", {"heavy_super_armor": true})
	_cancel_stop()
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "greatsword_1" and not bool(player.call("is_finisher_super_armor_active")), "大剑第 1 段不激活玄墨终结霸体（仅有招式自带 hyper_armor）")
	player.call("_finish_attack")
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "greatsword_2" and not bool(player.call("is_finisher_super_armor_active")), "大剑第 2 段（回旋横扫）非终结段：不激活玄墨终结霸体")
	player.call("_finish_attack")
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_check(str(player.get("_attack_id")) == "greatsword_3" and bool(player.call("is_finisher_super_armor_active")), "大剑第 3 段（跳劈重砸）模板末段通用判定为玄墨终结")
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	var hp_g: int = int(gs.get("current_hp"))
	var ok_g: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(ok_g and int(gs.get("current_hp")) < hp_g and bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "greatsword_3", "大剑末段受击不打断（玄墨终结 + 招式霸体）")
	player.call("_finish_attack")
	_cancel_stop()
	# 大剑首段 hyper_armor（未解锁玄墨终结也应不被打断）
	gs.set("unlocked_mechanics", {})
	player.set("_is_dead", false)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var hp_g2: int = int(gs.get("current_hp"))
	var ok_g2: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(ok_g2 and int(gs.get("current_hp")) < hp_g2 and bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "greatsword_1" and float(player.get("_hurt_timer")) <= 0.0,
		"大剑出招期间 hyper_armor=true：即使未解锁玄墨终结，受击也不打断")
	player.call("_finish_attack")
	_cancel_stop()
	# 未解锁时剑第 2 段被打断（保留原约束）
	_equip_weapon("wpn_ch1_nameless_sword")
	_cancel_stop()
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	player.set("_is_dead", false)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var ok_break: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(ok_break and not bool(player.get("_is_attacking")) and float(player.get("_hurt_timer")) > 0.0, "未解锁/非终结段（长剑第 1 段）受击仍正常打断进入硬直")
	player.call("_finish_attack")
	_cancel_stop()
	# 空中下劈通用判定（旧 skills.json plunge 数据兼容路径）
	player.set("_is_attacking", true)
	player.set("_attack_id", "plunge")
	player.set("_attack_data", dl.call("get_attack", "plunge"))
	player.set("_is_plunging", true)
	player.set("_attack_is_air", false)
	gs.set("unlocked_mechanics", {"heavy_super_armor": true})
	_check(bool(player.call("is_finisher_super_armor_active")), "空中下劈（plunge）通用判定为玄墨终结（旧数据兼容）")
	player.set("_is_plunging", false)
	player.set("_is_attacking", true)
	player.set("_attack_id", "air_1")
	player.set("_attack_data", dl.call("get_attack", "air_1"))
	player.set("_attack_is_air", true)
	_check(not bool(player.call("is_finisher_super_armor_active")), "空中连击非下劈不触发玄墨终结霸体")
	player.set("_is_attacking", false)
	player.set("_attack_id", "")
	player.set("_attack_is_air", false)
	gs.set("unlocked_mechanics", {})
	# 动作/键位/数据接口红线
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1"), "13 动作无重击/无单键主动技保留")
	_check(_action_has_key("execute", KEY_V) and _action_has_joy_button("execute", JOY_BUTTON_Y) and _action_has_key("skill_wheel", KEY_Q) and _action_has_joy_axis("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0) and _action_has_key("parry", KEY_F) and _action_has_joy_axis("parry", JOY_AXIS_TRIGGER_LEFT, 1.0),
		"键位红线：execute=V/Y、skill_wheel=Q/RT、parry=F/LT 保持")
	var board: Dictionary = dl.call("get_skill_board") as Dictionary
	var xm_mech: String = ""
	for nd_v in (board.get("nodes", []) as Array):
		var nd: Dictionary = nd_v as Dictionary
		if str(nd.get("id", "")) == "xm_t4_heavy_super_armor":
			xm_mech = str((nd.get("effects", {}) as Dictionary).get("unlock_mechanic", ""))
	_check(xm_mech == "heavy_super_armor" and bool(gs.call("has_mechanic", "heavy_super_armor")) == false, "灵盘玄墨终结节点保留 heavy_super_armor 机制 id 兼容旧档")
	# skills.json 基础接口仍可被 GameState 使用
	var light1: int = int(gs.call("compute_light_attack_damage", "light_1", false))
	var ref_dmg: int = int(gs.call("get_light_attack_reference_damage"))
	var exec_mob: int = int(gs.call("compute_execute_damage", 1000, false, 1000))
	_check(light1 > 0 and ref_dmg >= light1 and exec_mob >= ref_dmg, "GameState 旧技能伤害/斩杀口径兼容接口正常（light1=%d ref=%d exec=%d）" % [light1, ref_dmg, exec_mob])
	# V8.4 保留：暂停源栈/战前存档/难度回血/斩杀
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(gs_src.contains("_pause_sources") and gs_src.contains("func push_pause_source") and gs_src.contains("func auto_save_pre_boss") and gs_src.contains("func compute_execute_damage") and gs_src.contains("gourd_heal_ratio"),
		"V8.4 真时停暂停源栈/战前自动存档/斩杀公式/难度葫芦回血保留")
	var player_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	_check(player_src.contains("heavy_super_armor") and player_src.contains("is_finisher_super_armor_active"), "Player.gd 仍消费 heavy_super_armor 机制（通用终结/下劈）")
	# 音频红线：模板标签全部命中现有真实音效池；无新合成/金属 Boss 音
	var tpls: Dictionary = dl.call("get_weapon_templates") as Dictionary
	var sfx_missing: int = 0
	for tid in tpls.keys():
		for st_v in ((tpls[tid] as Dictionary).get("combo_steps", []) as Array):
			var tag: String = str((st_v as Dictionary).get("sfx_tag", ""))
			if not am.SFX_POOLS.has(tag):
				sfx_missing += 1
	_check(sfx_missing == 0, "5 类模板所有 sfx_tag 均复用现有真实录音池（零新增合成/金属挥剑音）")


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if int(k.physical_keycode) == keycode or int(k.keycode) == keycode:
				return true
	return false


func _action_has_joy_button(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_axis(action: String, axis: int, val: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and absf(jm.axis_value - val) <= 0.01:
				return true
	return false


# ==================== 9. UI 详情与 GM 测试包 ====================
func _test_9_ui_and_gm() -> void:
	print("--- 9. UI/GM：行囊武器详情（种类/段数/攻速/范围/5 阶品质亮色）+ 子菜单可读 + GM「发放 5 类武器测试包」 ---")
	await _fresh_room()
	_check(panel != null and dbg != null, "营地房间挂载 InventoryPanel 与 DebugConsole")
	# 准备 5 类 × 多品质武器进入背包
	for wid in ["wpn_ch1_nameless_sword", "wpn_ch1_bamboo_blade", "wpn_v9_crimson_sword", "wpn_ch1_patrol_spear", "wpn_ch1_xuanmo_greatsword", "wpn_v9_iron_axe", "wpn_ch1_warhammer", "wpn_v9_ink_dart", "wpn_v9_crimson_dart"]:
		_add_weapon(wid)
	var colors_ok: bool = true
	var inv_colors: Dictionary = inv.get("RARITY_COLORS") as Dictionary
	for rar in RARITY_HEX.keys():
		var c: Color = inv_colors.get(rar, Color.BLACK) as Color
		if not c.is_equal_approx(Color("#" + str(RARITY_HEX[rar]))):
			colors_ok = false
	_check(colors_ok and inv_colors.size() == 5, "5 阶品质精确色保持：凡 #8a8f96 / 良 #38c97a / 稀 #4a9eff / 极 #f2b63d / 绝 #ef4b3f")
	var ui_cases: Array = [
		["wpn_ch1_nameless_sword", "长剑", "3 段", "轻快", "均衡", "common", "凡品"],
		["wpn_ch1_bamboo_blade", "长剑", "3 段", "轻快", "均衡", "spirit", "良品"],
		["wpn_ch1_patrol_spear", "长枪", "3 段", "迅捷", "窄长", "rare", "稀有"],
		["wpn_ch1_xuanmo_greatsword", "大剑", "3 段", "迟缓", "大弧", "mystic", "极品"],
		["wpn_ch1_warhammer", "重锤", "3 段", "迟缓", "近身重砸", "mystic", "极品"],
		["wpn_v9_iron_axe", "斧头", "3 段", "中慢", "近身", "common", "凡品"],
		["wpn_v9_ink_dart", "暗器", "3 段", "迅捷", "远程", "spirit", "良品"],
		["wpn_v9_crimson_dart", "暗器", "3 段", "迅捷", "远程", "unique", "绝世朱砂"],
	]
	var ui_ok: bool = true
	var ui_errs: Array[String] = []
	for uc_v in ui_cases:
		var uc: Array = uc_v as Array
		var entry: Dictionary = _find_equipment_entry(str(uc[0]))
		if entry.is_empty():
			ui_ok = false
			ui_errs.append("未找到装备条目 %s" % str(uc[0]))
			continue
		panel.call("_render_inspector", entry)
		var txt: String = (panel.get("_inspector_rtl") as RichTextLabel).text
		var need: Array[String] = ["武器种类：" + str(uc[1]), "连击段数：" + str(uc[2]), "攻速：" + str(uc[3]), "范围：" + str(uc[4]), str(RARITY_HEX[str(uc[5])]), str(uc[6])]
		for nd in need:
			if not txt.contains(nd):
				ui_ok = false
				ui_errs.append("%s 详情缺「%s」" % [str(uc[0]), nd])
		if not (txt.contains("【") and txt.contains("】")):
			ui_ok = false
			ui_errs.append("%s 缺品质亮框标记" % str(uc[0]))
	_check(ui_ok, "行囊武器详情明确展示 武器种类/连击段数/攻速/范围 + 品质亮框与 5 阶精确色（%s）" % ("OK" if ui_ok else str(ui_errs.slice(0, 5))))
	# 操作子菜单可读武器种类/段数/攻速/范围
	var menu_entry: Dictionary = _find_equipment_entry("wpn_ch1_patrol_spear")
	panel.call("_open_action_menu", menu_entry, 0)
	var info_lbl: Label = panel.find_child("InvActionWeaponInfo", true, false) as Label
	_check(info_lbl != null and info_lbl.text.contains("武器种类：长枪") and info_lbl.text.contains("连击段数：3 段") and info_lbl.text.contains("攻速：迅捷") and info_lbl.text.contains("范围：窄长"),
		"手柄操作子菜单顶部可读武器种类/连击段数/攻速/范围（%s）" % (info_lbl.text if info_lbl != null else "null"))
	panel.call("close_action_menu", false)
	# GM 测试包：Debug 门控 + 一键发齐 5 类×≥2 品质 + 墨意回满 + 重复发放不叠加
	gs.call("start_new_journey")
	gs.set("ink_intent", 0.0)
	_cancel_stop()
	await _frames(1)
	_check(bool(dbg.call("is_weapon_test_pack_available")) == OS.is_debug_build() and OS.is_debug_build(), "GM 测试包 helper 由 OS.is_debug_build() 门控")
	var pack_btn: Button = dbg.call("get_weapon_test_pack_button") as Button
	_check(pack_btn != null and pack_btn.text == "发放 5 类武器测试包" and pack_btn.visible == OS.is_debug_build(), "F1 GM 面板新增按钮「发放 5 类武器测试包」且 Debug 构建可见")
	var eq_count_before: int = int(inv.call("get_equipment_count"))
	var res: Dictionary = dbg.call("grant_weapon_test_pack") as Dictionary
	var eq_count_after: int = int(inv.call("get_equipment_count"))
	_check(bool(res.get("ok", false)) and (res.get("granted", []) as Array).size() >= 10 and eq_count_after >= eq_count_before + 10,
		"一键发放 5 类武器测试包：新发 %d 件（背包 %d → %d）" % [(res.get("granted", []) as Array).size(), eq_count_before, eq_count_after])
	_check(is_equal_approx(float(gs.get("ink_intent")), float(gs.get("max_ink_intent"))), "测试包同步回满墨意 %.1f/%.1f" % [float(gs.get("ink_intent")), float(gs.get("max_ink_intent"))])
	# 背包中每类 ≥2 品质可装备
	var owned_type_rar: Dictionary = {}
	for uid_v in inv.call("get_all_equipment_uids") as Array:
		var inst: Dictionary = inv.call("get_equipment_instance", str(uid_v)) as Dictionary
		var idef: Dictionary = dl.call("get_item", str(inst.get("item_id", ""))) as Dictionary
		if str(idef.get("slot", "")) != "weapon":
			continue
		var wt: String = str(idef.get("weapon_type", ""))
		if not owned_type_rar.has(wt):
			owned_type_rar[wt] = {}
		(owned_type_rar[wt] as Dictionary)[str(idef.get("rarity", ""))] = true
	var all_pack_types_ok: bool = true
	for tid in ["sword", "spear", "greatsword", "axe", "hammer", "ranged_dart"]:
		if (owned_type_rar.get(tid, {}) as Dictionary).size() < 2:
			all_pack_types_ok = false
			_failures.append("测试包后 %s 品质不足: %s" % [tid, str(owned_type_rar.get(tid, {}))])
	_check(all_pack_types_ok, "测试包后背包内 6 类武器每类≥2 品质可装备（%s）" % str(owned_type_rar))
	# 重复发放不炸背包
	var res2: Dictionary = dbg.call("grant_weapon_test_pack") as Dictionary
	_check(bool(res2.get("ok", false)) and (res2.get("granted", []) as Array).is_empty() and int(inv.call("get_equipment_count")) == eq_count_after,
		"重复点击测试包不重复叠加（跳过已有 %d 件，装备总数仍 %d）" % [(res2.get("skipped", []) as Array).size(), eq_count_after])
	# GM 发放后每类武器可实际装备并热切换 Player 模板
	var pack_switch_ok: bool = true
	for tid2 in ["sword", "spear", "greatsword", "axe", "hammer", "ranged_dart"]:
		var target_uid: String = ""
		for uid_v2 in inv.call("get_all_equipment_uids") as Array:
			var inst2: Dictionary = inv.call("get_equipment_instance", str(uid_v2)) as Dictionary
			var idef2: Dictionary = dl.call("get_item", str(inst2.get("item_id", ""))) as Dictionary
			if str(idef2.get("slot", "")) == "weapon" and str(idef2.get("weapon_type", "")) == tid2:
				target_uid = str(uid_v2)
				break
		if target_uid.is_empty() or not bool(inv.call("equip_instance", target_uid, "weapon", true)):
			pack_switch_ok = false
			continue
		if str(player.call("get_weapon_template_type_id")) != tid2:
			pack_switch_ok = false
	_check(pack_switch_ok, "GM 测试包发放的 6 类武器逐类穿戴后 Player 模板即时热切换（无需重载）")
	player.call("_finish_attack")
	_cancel_stop()
