extends Node
## 《墨劫》行囊与装备系统（Autoload）：
## - 4 个分类页签（equipment 装备 / chest_key 匣钥·消耗 / material 素材·墨晶 / blueprint 图纸·遗物），6×5 网格；
## - 装备按独立实例管理，支持穿脱、右键装备或开箱、拖拽进槽位、悬停红绿属性对比、锁定防误分解、一键分解凡品、排序；
## - 初始配装完全从当前章节 JSON 数据表查找最低品质凡品，代码零硬编码装备 ID。

signal inventory_updated()
signal equipment_changed(slot_key: String, instance_uid: String)
signal item_added(item_id: String, count: int, uid_or_id: String)

const TAB_EQUIPMENT: String = "equipment"
const TAB_CHEST_KEY: String = "chest_key"
const TAB_MATERIAL: String = "material"
const TAB_BLUEPRINT: String = "blueprint"

const GRID_COLS: int = 6
const GRID_ROWS: int = 5
const GRID_SIZE: int = GRID_COLS * GRID_ROWS

const RARITY_ORDER: Array[String] = ["common", "spirit", "rare", "mystic", "unique"]
const RARITY_RANK: Dictionary = {
	"common": 1,
	"spirit": 2,
	"rare": 3,
	"mystic": 4,
	"unique": 5,
	"epic": 4,
}

const RARITY_LABELS: Dictionary = {
	"common": "凡品 · 素灰",
	"spirit": "良品 · 青玉",
	"rare": "稀有 · 靛青",
	"mystic": "极品 · 琥珀",
	"unique": "绝世 · 朱砂",
}

## V8.3 五阶稀有度精确色值（与 UiThemeFactory.RARITY_COLORS 保持一致）
const RARITY_COLORS: Dictionary = {
	"common": Color(0.541176, 0.560784, 0.588235, 1.0), # #8a8f96 素灰
	"spirit": Color(0.219608, 0.788235, 0.478431, 1.0), # #38c97a 青玉亮绿
	"rare": Color(0.290196, 0.619608, 1.0, 1.0),        # #4a9eff 靛青亮蓝
	"mystic": Color(0.949020, 0.713725, 0.239216, 1.0), # #f2b63d 琥珀亮金
	"unique": Color(0.937255, 0.294118, 0.247059, 1.0), # #ef4b3f 朱砂赤红
}

## 分解产物中文名兜底（即使某素材暂未入 items 表也绝不输出英文 key）
const MATERIAL_CN_FALLBACK: Dictionary = {
	"ink_crystal": "残墨晶",
	"ink_jade_shard": "残墨玉片",
	"abyss_ink_core": "渊墨玄丹",
	"crimson_ink_seal": "朱砂剑印",
}

var _next_uid: int = 1
var equipment_instances: Dictionary = {} # uid -> { uid, item_id, locked, obtained_chapter }
var bag_equipment_order: Array[String] = [] # unequipped equipment UIDs in bag display order
var stacks: Dictionary = {} # item_id -> int (for chest_key / material / blueprint)
var stack_order: Dictionary = {
	TAB_CHEST_KEY: [],
	TAB_MATERIAL: [],
	TAB_BLUEPRINT: [],
}

var equipped: Dictionary = {
	"weapon": "",
	"armor": "",
	"boots": "",
	"head": "",
	"cloak": "",
	"trinket_0": "",
	"trinket_1": "",
	"trinket_2": "",
	"trinket_3": "",
	"trinket_4": "",
	"trinket_5": "",
}
const VISUAL_EQUIP_SLOTS: Array[String] = ["weapon", "armor", "boots", "head", "cloak"]

func normalize_item_id(item_id: String) -> String:
	return DataLoader.normalize_item_id(item_id)


func get_legacy_item_id_aliases() -> Dictionary:
	return DataLoader.get_legacy_item_id_aliases()


func reset_for_new_journey(chapter_id: String = "ch1") -> void:
	_next_uid = 1
	equipment_instances.clear()
	bag_equipment_order.clear()
	stacks.clear()
	stack_order = {
		TAB_CHEST_KEY: [],
		TAB_MATERIAL: [],
		TAB_BLUEPRINT: [],
	}
	for k in equipped.keys():
		equipped[k] = ""

	# 数据驱动初始装：自动从当前章节表挑取最低品质凡品武器 + 防具（零硬编码 ID）
	var starter_weapons: Array[Dictionary] = DataLoader.get_equipment_items(chapter_id, "common", "weapon")
	if not starter_weapons.is_empty():
		var uids: Array[String] = add_item(str(starter_weapons[0].get("id", "")), 1, true)
		if not uids.is_empty():
			equip_instance(uids[0], "weapon", true)

	var starter_armors: Array[Dictionary] = DataLoader.get_equipment_items(chapter_id, "common", "armor")
	if not starter_armors.is_empty():
		var uids2: Array[String] = add_item(str(starter_armors[0].get("id", "")), 1, true)
		if not uids2.is_empty():
			equip_instance(uids2[0], "armor", true)

	_sync_to_game_state()
	inventory_updated.emit()


func get_trinket_slot_count() -> int:
	return clampi(int(GameState.computed_stats.get("trinket_slots", 2)), 2, 6)


func get_equipment_count() -> int:
	return equipment_instances.size()


func get_total_item_count() -> int:
	var total: int = bag_equipment_order.size()
	for k in stacks.keys():
		total += int(stacks[k])
	return total


func get_item_category(item_id: String) -> String:
	var def: Dictionary = DataLoader.get_item(item_id)
	var cat: String = str(def.get("category", ""))
	if cat == "consumable" or cat == "medicine" or cat == "pill":
		return TAB_CHEST_KEY
	if not cat.is_empty():
		return cat
	if not str(def.get("slot", "")).is_empty():
		return TAB_EQUIPMENT
	if not DataLoader.get_chest_def(item_id).is_empty() or not DataLoader.get_key_def(item_id).is_empty():
		return TAB_CHEST_KEY
	return TAB_MATERIAL


func add_item(item_id: String, count: int = 1, silent: bool = false) -> Array[String]:
	var created: Array[String] = []
	item_id = normalize_item_id(item_id)
	if item_id.is_empty() or count <= 0:
		return created
	var def: Dictionary = DataLoader.get_item(item_id)
	var cat: String = get_item_category(item_id)

	if cat == TAB_EQUIPMENT:
		var craft_sys: Node = get_node_or_null("/root/CraftingSystem")
		var eq_ch: String = str(def.get("chapter_id", GameState.current_chapter_id))
		for _i in range(count):
			var uid: String = "eq_%d" % _next_uid
			_next_uid += 1
			var rolled_affixes: Array = []
			if craft_sys != null:
				rolled_affixes = craft_sys.call("roll_affixes_for_item", item_id, eq_ch) as Array
			equipment_instances[uid] = {
				"uid": uid,
				"item_id": item_id,
				"locked": bool(def.get("is_unique", false)),
				"obtained_chapter": eq_ch,
				"enhance_level": 0,
				"affixes": rolled_affixes,
			}
			bag_equipment_order.append(uid)
			created.append(uid)
			item_added.emit(item_id, 1, uid)
	else:
		stacks[item_id] = int(stacks.get(item_id, 0)) + count
		if not stack_order.has(cat):
			stack_order[cat] = []
		var arr: Array = stack_order[cat] as Array
		if not arr.has(item_id):
			arr.append(item_id)
		created.append(item_id)
		item_added.emit(item_id, count, item_id)

	_sync_to_game_state()
	inventory_updated.emit()
	if not silent:
		GameState.save_game()
	return created


func remove_stack_item(item_id: String, count: int = 1, silent: bool = false) -> bool:
	if count <= 0:
		return false
	item_id = normalize_item_id(item_id)
	var cur: int = int(stacks.get(item_id, 0))
	if cur < count:
		return false
	var next_val: int = cur - count
	if next_val <= 0:
		stacks.erase(item_id)
		for cat in stack_order.keys():
			(stack_order[cat] as Array).erase(item_id)
	else:
		stacks[item_id] = next_val
	_sync_to_game_state()
	inventory_updated.emit()
	if not silent:
		GameState.save_game()
	return true


func get_stack_count(item_id: String) -> int:
	return int(stacks.get(normalize_item_id(item_id), 0))


func has_owned_item_id(item_id: String) -> bool:
	var canonical_id: String = normalize_item_id(item_id)
	if int(stacks.get(canonical_id, 0)) > 0:
		return true
	for uid in equipment_instances.keys():
		var inst: Dictionary = equipment_instances[uid] as Dictionary
		if normalize_item_id(str(inst.get("item_id", ""))) == canonical_id:
			return true
	return false


func get_equipment_instance(uid: String) -> Dictionary:
	if equipment_instances.has(uid):
		return equipment_instances[uid] as Dictionary
	return {}


func get_all_equipment_uids() -> Array[String]:
	var out: Array[String] = []
	for sk in equipped.keys():
		var uid: String = str(equipped[sk])
		if not uid.is_empty() and equipment_instances.has(uid) and not out.has(uid):
			out.append(uid)
	for uid in bag_equipment_order:
		if equipment_instances.has(uid) and not out.has(uid):
			out.append(uid)
	return out


func set_instance_affixes(uid: String, new_affixes: Array) -> bool:
	if not equipment_instances.has(uid):
		return false
	var inst: Dictionary = equipment_instances[uid] as Dictionary
	inst["affixes"] = new_affixes.duplicate(true)
	if is_instance_equipped(uid):
		GameState.recalculate_player_stats()
	inventory_updated.emit()
	return true


func get_instance_total_stats(uid: String) -> Dictionary:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return {}
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	var out: Dictionary = (def.get("stats", {}) as Dictionary).duplicate(true)
	var enh_lvl: int = maxi(0, int(inst.get("enhance_level", 0)))
	if enh_lvl > 0:
		var bonus_mult: float = 1.0 + float(enh_lvl) * DataLoader.get_enhance_bonus_pct()
		for sk in out.keys():
			out[sk] = float(out[sk]) * bonus_mult
	var affixes: Array = inst.get("affixes", []) as Array
	for af_v in affixes:
		if typeof(af_v) != TYPE_DICTIONARY:
			continue
		var st: Dictionary = (af_v as Dictionary).get("stats", {}) as Dictionary
		for sk in st.keys():
			out[str(sk)] = float(out.get(str(sk), 0.0)) + float(st[sk])
	return out


func is_instance_equipped(uid: String) -> bool:
	for sk in equipped.keys():
		if str(equipped[sk]) == uid:
			return true
	return false


func get_equipped_slot_of(uid: String) -> String:
	for sk in equipped.keys():
		if str(equipped[sk]) == uid:
			return str(sk)
	return ""


func get_equipped_instance(slot_key: String) -> Dictionary:
	var uid: String = str(equipped.get(slot_key, ""))
	if uid.is_empty():
		return {}
	return get_equipment_instance(uid)


func can_equip_to_slot(uid: String, slot_key: String) -> bool:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return false
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	var item_slot: String = str(def.get("slot", ""))
	if slot_key in VISUAL_EQUIP_SLOTS:
		return item_slot == slot_key
	if slot_key.begins_with("trinket_"):
		if item_slot != "trinket":
			return false
		var idx: int = int(slot_key.trim_prefix("trinket_"))
		return idx >= 0 and idx < get_trinket_slot_count()
	return false


func resolve_target_slot_for(uid: String, preferred_slot: String = "") -> String:
	if not preferred_slot.is_empty():
		return preferred_slot if can_equip_to_slot(uid, preferred_slot) else ""
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return ""
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	var item_slot: String = str(def.get("slot", ""))
	if item_slot in VISUAL_EQUIP_SLOTS:
		return item_slot
	if item_slot == "trinket":
		var max_trinkets: int = get_trinket_slot_count()
		for i in range(max_trinkets):
			var sk: String = "trinket_%d" % i
			if str(equipped.get(sk, "")).is_empty():
				return sk
		return "trinket_0"
	return ""


func equip_instance(uid: String, target_slot: String = "", silent: bool = false) -> bool:
	var slot_key: String = resolve_target_slot_for(uid, target_slot)
	if slot_key.is_empty():
		return false

	# 如果该装备已在另一槽位，先清空原槽位
	var old_slot: String = get_equipped_slot_of(uid)
	if old_slot == slot_key:
		return true
	if not old_slot.is_empty():
		equipped[old_slot] = ""
	else:
		bag_equipment_order.erase(uid)

	# 若目标槽已有装备，退回背包（若交换槽位则互换）
	var prev_uid: String = str(equipped.get(slot_key, ""))
	if not prev_uid.is_empty():
		if not old_slot.is_empty() and can_equip_to_slot(prev_uid, old_slot):
			equipped[old_slot] = prev_uid
		elif not bag_equipment_order.has(prev_uid):
			bag_equipment_order.append(prev_uid)

	equipped[slot_key] = uid
	GameState.recalculate_player_stats()
	_sync_to_game_state()
	equipment_changed.emit(slot_key, uid)
	inventory_updated.emit()
	if not silent:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "ui_equip", 0.05)
		GameState.save_game()
	return true


func unequip_slot(slot_key: String, silent: bool = false) -> bool:
	if not equipped.has(slot_key):
		return false
	var prev_uid: String = str(equipped[slot_key])
	if prev_uid.is_empty():
		return false
	equipped[slot_key] = ""
	if not bag_equipment_order.has(prev_uid):
		bag_equipment_order.append(prev_uid)
	GameState.recalculate_player_stats()
	_sync_to_game_state()
	equipment_changed.emit(slot_key, "")
	inventory_updated.emit()
	if not silent:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "ui_unequip", 0.05)
		GameState.save_game()
	return true


func toggle_lock(uid: String) -> bool:
	if not equipment_instances.has(uid):
		return false
	var inst: Dictionary = equipment_instances[uid] as Dictionary
	inst["locked"] = not bool(inst.get("locked", false))
	inventory_updated.emit()
	GameState.save_game()
	return bool(inst["locked"])


func is_locked(uid: String) -> bool:
	var inst: Dictionary = get_equipment_instance(uid)
	return bool(inst.get("locked", false))


func get_instance_enhance_level(uid: String) -> int:
	var inst: Dictionary = get_equipment_instance(uid)
	return maxi(0, int(inst.get("enhance_level", 0)))


func get_enhance_cost(uid: String) -> Dictionary:
	var lvl: int = get_instance_enhance_level(uid)
	if lvl >= DataLoader.get_enhance_max_level():
		return {}
	return DataLoader.get_enhance_cost_for_level(lvl)


func can_enhance_instance(uid: String) -> Dictionary:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return {"ok": false, "reason": "装备不存在", "cost": {}}
	var lvl: int = maxi(0, int(inst.get("enhance_level", 0)))
	var max_lvl: int = DataLoader.get_enhance_max_level()
	if lvl >= max_lvl:
		return {"ok": false, "reason": "已至 +%d 上限" % max_lvl, "cost": {}}
	var cost: Dictionary = get_enhance_cost(uid)
	if cost.is_empty():
		return {"ok": false, "reason": "无强化配方", "cost": {}}
	for mid in cost.keys():
		if int(stacks.get(str(mid), 0)) < int(cost[mid]):
			var mdef: Dictionary = DataLoader.get_item(str(mid))
			return {"ok": false, "reason": "%s不足（需 %d）" % [str(mdef.get("name", mid)), int(cost[mid])], "cost": cost}
	return {"ok": true, "reason": "可强化至 +%d" % (lvl + 1), "cost": cost, "level": lvl}


func enhance_instance(uid: String) -> Dictionary:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return {"ok": false, "reason": "装备不存在"}
	var check: Dictionary = can_enhance_instance(uid)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "无法强化"))}
	var cost: Dictionary = check.get("cost", {}) as Dictionary
	for mid in cost.keys():
		remove_stack_item(str(mid), int(cost[mid]), true)
	var new_lvl: int = get_instance_enhance_level(uid) + 1
	inst["enhance_level"] = new_lvl
	if is_instance_equipped(uid):
		GameState.recalculate_player_stats()
	_sync_to_game_state()
	inventory_updated.emit()
	GameState.save_game()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	return {"ok": true, "new_level": new_lvl, "item_id": str(inst.get("item_id", "")), "name": str(def.get("name", ""))}


func dismantle_instance(uid: String, ignore_lock: bool = false) -> Dictionary:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return {"ok": false, "reason": "装备不存在"}
	if bool(inst.get("locked", false)) and not ignore_lock:
		return {"ok": false, "reason": "已锁定，需先解锁"}
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	var yield_map: Dictionary = def.get("dismantle_yield", {"ink_crystal": 1}) as Dictionary
	var gained: Dictionary = {}
	for mat_id in yield_map.keys():
		var amt: int = maxi(1, int(yield_map[mat_id]))
		if int(inst.get("enhance_level", 0)) > 0:
			amt += int(inst.get("enhance_level", 0))
		gained[str(mat_id)] = int(gained.get(str(mat_id), 0)) + amt
	var old_slot: String = get_equipped_slot_of(uid)
	if not old_slot.is_empty():
		equipped[old_slot] = ""
	bag_equipment_order.erase(uid)
	equipment_instances.erase(uid)
	for mat_id in gained.keys():
		add_item(str(mat_id), int(gained[mat_id]), true)
	GameState.recalculate_player_stats()
	_sync_to_game_state()
	inventory_updated.emit()
	GameState.save_game()
	return {"ok": true, "gained": gained}


func dismantle_common_equipment() -> Dictionary:
	var to_remove: Array[String] = []
	for uid in bag_equipment_order:
		var inst: Dictionary = get_equipment_instance(uid)
		if inst.is_empty() or bool(inst.get("locked", false)):
			continue
		var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
		if str(def.get("rarity", "")) == "common" and not bool(def.get("is_unique", false)):
			to_remove.append(uid)

	var gained: Dictionary = {}
	for uid in to_remove:
		var inst: Dictionary = equipment_instances[uid] as Dictionary
		var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
		var yield_map: Dictionary = def.get("dismantle_yield", {"ink_crystal": 1}) as Dictionary
		for mat_id in yield_map.keys():
			var amt: int = maxi(1, int(yield_map[mat_id]))
			gained[str(mat_id)] = int(gained.get(str(mat_id), 0)) + amt
		bag_equipment_order.erase(uid)
		equipment_instances.erase(uid)

	for mat_id in gained.keys():
		add_item(str(mat_id), int(gained[mat_id]), true)

	if not to_remove.is_empty():
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "ui_unequip", 0.06)
		_sync_to_game_state()
		inventory_updated.emit()
		GameState.save_game()

	return {
		"dismantled_count": to_remove.size(),
		"gained": gained,
	}


func sort_tab(tab_id: String) -> void:
	if tab_id == TAB_EQUIPMENT:
		var ms: Node = get_node_or_null("/root/MasterySystem")
		bag_equipment_order.sort_custom(func(a: String, b: String) -> bool:
			var ia: Dictionary = get_equipment_instance(a)
			var ib: Dictionary = get_equipment_instance(b)
			var da: Dictionary = DataLoader.get_item(str(ia.get("item_id", "")))
			var db: Dictionary = DataLoader.get_item(str(ib.get("item_id", "")))
			var ra: int = int(RARITY_RANK.get(str(da.get("rarity", "common")), 0))
			var rb: int = int(RARITY_RANK.get(str(db.get("rarity", "common")), 0))
			if ra != rb:
				return ra > rb
			var ma: float = float(ms.call("get_mastery_ratio", str(ia.get("item_id", "")))) if ms != null else 0.0
			var mb: float = float(ms.call("get_mastery_ratio", str(ib.get("item_id", "")))) if ms != null else 0.0
			if not is_equal_approx(ma, mb):
				return ma > mb
			return str(da.get("name", "")) < str(db.get("name", ""))
		)
	elif stack_order.has(tab_id):
		var arr: Array = stack_order[tab_id] as Array
		arr.sort_custom(func(a: Variant, b: Variant) -> bool:
			var da: Dictionary = DataLoader.get_item(str(a))
			var db: Dictionary = DataLoader.get_item(str(b))
			var ra: int = int(RARITY_RANK.get(str(da.get("rarity", "common")), 0))
			var rb: int = int(RARITY_RANK.get(str(db.get("rarity", "common")), 0))
			if ra != rb:
				return ra > rb
			return str(da.get("name", str(a))) < str(db.get("name", str(b)))
		)
	inventory_updated.emit()



## V8.3 纯中文分解/获得文案：解析字典并通过 items 表 / 兜底中文名逐项拼接，绝不输出 raw Dictionary 或英文 key。
func get_material_display_name(mat_id: String) -> String:
	var idef: Dictionary = DataLoader.get_item(mat_id)
	var nm: String = str(idef.get("name", "")).strip_edges()
	if not nm.is_empty():
		return nm
	if MATERIAL_CN_FALLBACK.has(mat_id):
		return str(MATERIAL_CN_FALLBACK[mat_id])
	return "残材"

func format_gained_materials(gained: Dictionary, separator: String = "、") -> String:
	var parts: Array[String] = []
	for mat_id in gained.keys():
		var amt: int = int(gained[mat_id])
		if amt <= 0:
			continue
		parts.append("%s ×%d" % [get_material_display_name(str(mat_id)), amt])
	if parts.is_empty():
		return "无所得"
	return separator.join(parts)

func format_dismantle_result_message(res: Dictionary) -> String:
	var cnt: int = int(res.get("dismantled_count", 0))
	var gained: Dictionary = res.get("gained", {}) as Dictionary
	if cnt <= 0:
		return "无可分解的未锁定凡品装备"
	return "已分解凡品 %d 件，获得 %s" % [cnt, format_gained_materials(gained)]

func format_single_dismantle_message(gained: Dictionary) -> String:
	return "已分解此器，获得 %s" % format_gained_materials(gained)

func get_tab_entries(tab_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if tab_id == TAB_EQUIPMENT:
		for uid in bag_equipment_order:
			var inst: Dictionary = get_equipment_instance(uid)
			if inst.is_empty():
				continue
			var item_id: String = str(inst.get("item_id", ""))
			out.append({
				"kind": "equipment",
				"uid": uid,
				"item_id": item_id,
				"count": 1,
				"locked": bool(inst.get("locked", false)),
				"enhance_level": int(inst.get("enhance_level", 0)),
				"def": DataLoader.get_item(item_id),
			})
	elif stack_order.has(tab_id):
		for iid_v in (stack_order[tab_id] as Array):
			var iid: String = str(iid_v)
			var cnt: int = int(stacks.get(iid, 0))
			if cnt <= 0:
				continue
			out.append({
				"kind": "stack",
				"uid": "",
				"item_id": iid,
				"count": cnt,
				"locked": false,
				"def": DataLoader.get_item(iid),
			})
	return out


func compare_with_equipped(uid: String, preferred_slot: String = "") -> Dictionary:
	var inst: Dictionary = get_equipment_instance(uid)
	if inst.is_empty():
		return {}
	var cand_stats: Dictionary = get_instance_total_stats(uid)

	var target_slot: String = resolve_target_slot_for(uid, preferred_slot)
	var eq_stats: Dictionary = {}
	if not target_slot.is_empty():
		var eq_inst: Dictionary = get_equipped_instance(target_slot)
		if not eq_inst.is_empty() and str(eq_inst.get("uid", "")) != uid:
			eq_stats = get_instance_total_stats(str(eq_inst.get("uid", "")))

	var keys_set: Dictionary = {}
	for k in cand_stats.keys():
		keys_set[str(k)] = true
	for k in eq_stats.keys():
		keys_set[str(k)] = true

	var diff: Dictionary = {}
	for stat_key in keys_set.keys():
		var c_val: float = float(cand_stats.get(stat_key, 0.0))
		var e_val: float = float(eq_stats.get(stat_key, 0.0))
		diff[str(stat_key)] = {
			"candidate": c_val,
			"equipped": e_val,
			"delta": c_val - e_val,
		}
	return diff


func get_equipped_item_ids() -> Array[String]:
	var out: Array[String] = []
	for sk in equipped.keys():
		var uid: String = str(equipped[sk])
		if uid.is_empty():
			continue
		var inst: Dictionary = get_equipment_instance(uid)
		var iid: String = str(inst.get("item_id", ""))
		if not iid.is_empty() and not out.has(iid):
			out.append(iid)
	return out


func get_equipped_stats() -> Dictionary:
	var totals: Dictionary = {
		"max_hp": 0,
		"max_hp_pct": 0.0,
		"attack": 0,
		"attack_pct": 0.0,
		"defense": 0,
		"crit_chance": 0.0,
		"crit_damage": 0.0,
		"heavy_bonus_dmg": 0.0,
		"dash_crit_bonus": 0.0,
		"attack_speed": 0.0,
		"move_speed": 0.0,
		"drop_rate": 0.0,
		"cooldown_reduction": 0.0,
		"execute_threshold": 0.0,
	}
	for sk in equipped.keys():
		var uid: String = str(equipped[sk])
		if uid.is_empty():
			continue
		var st: Dictionary = get_instance_total_stats(uid)
		if st.is_empty():
			continue
		totals["max_hp"] = int(totals["max_hp"]) + int(round(float(st.get("max_hp", 0))))
		totals["max_hp_pct"] = float(totals["max_hp_pct"]) + float(st.get("max_hp_pct", 0.0))
		totals["attack"] = int(totals["attack"]) + int(round(float(st.get("attack", 0))))
		totals["attack_pct"] = float(totals["attack_pct"]) + float(st.get("attack_pct", 0.0))
		totals["defense"] = int(totals["defense"]) + int(round(float(st.get("defense", 0))))
		totals["crit_chance"] = float(totals["crit_chance"]) + float(st.get("crit_chance", 0.0))
		totals["crit_damage"] = float(totals["crit_damage"]) + float(st.get("crit_damage", 0.0))
		totals["heavy_bonus_dmg"] = float(totals["heavy_bonus_dmg"]) + float(st.get("heavy_bonus_dmg", 0.0))
		totals["dash_crit_bonus"] = float(totals["dash_crit_bonus"]) + float(st.get("dash_crit_bonus", 0.0))
		totals["attack_speed"] = float(totals["attack_speed"]) + float(st.get("attack_speed", 0.0))
		totals["move_speed"] = float(totals["move_speed"]) + float(st.get("move_speed", 0.0))
		totals["drop_rate"] = float(totals["drop_rate"]) + float(st.get("drop_rate", 0.0))
		totals["cooldown_reduction"] = float(totals["cooldown_reduction"]) + float(st.get("cooldown_reduction", 0.0))
		totals["execute_threshold"] = float(totals["execute_threshold"]) + float(st.get("execute_threshold", 0.0))
	return totals


func _sync_to_game_state() -> void:
	var summary: Dictionary = {}
	for k in stacks.keys():
		summary[str(k)] = int(stacks[k])
	for uid in bag_equipment_order:
		var inst: Dictionary = get_equipment_instance(uid)
		var iid: String = str(inst.get("item_id", ""))
		if not iid.is_empty():
			summary[iid] = int(summary.get(iid, 0)) + 1
	GameState.sync_legacy_inventory_snapshot(summary)


## V9.7 按槽位解析当前装备视觉契约（DataLoader.get_equipment_visual 统一入口）。
func get_slot_visual(slot_key: String) -> Dictionary:
	var inst: Dictionary = get_equipped_instance(slot_key)
	if inst.is_empty():
		return {"slot": slot_key, "item_id": "", "visual_layer": str(slot_key), "paperdoll_sheet": "", "palette_id": "common", "grip_pivot_px": [0.0, 0.0]}
	var iid: String = str(inst.get("item_id", ""))
	var vis: Dictionary = DataLoader.get_equipment_visual(iid)
	if vis.is_empty():
		return {"slot": slot_key, "item_id": iid, "visual_layer": "", "paperdoll_sheet": "", "palette_id": "common", "grip_pivot_px": [0.0, 0.0]}
	return vis


func get_paperdoll_visual_state() -> Dictionary:
	var out: Dictionary = {}
	for sk in VISUAL_EQUIP_SLOTS:
		out[sk] = get_slot_visual(sk)
	return out


func get_equipped_visual_layer_sheet(layer: String) -> Dictionary:
	var slot_key: String = layer
	if layer == "cloak":
		slot_key = "cloak"
	var vis: Dictionary = get_slot_visual(slot_key)
	if str(vis.get("visual_layer", "")) == layer:
		return vis
	return {}


func serialize() -> Dictionary:
	return {
		"next_uid": _next_uid,
		"equipment_instances": equipment_instances.duplicate(true),
		"bag_equipment_order": bag_equipment_order.duplicate(),
		"stacks": stacks.duplicate(true),
		"stack_order": stack_order.duplicate(true),
		"equipped": equipped.duplicate(true),
	}


func deserialize(data: Dictionary) -> void:
	_next_uid = maxi(1, int(data.get("next_uid", 1)))
	equipment_instances.clear()
	var saved_eq: Variant = data.get("equipment_instances", {})
	if typeof(saved_eq) == TYPE_DICTIONARY:
		for uid in (saved_eq as Dictionary).keys():
			var inst: Variant = (saved_eq as Dictionary)[uid]
			if typeof(inst) == TYPE_DICTIONARY:
				var inst_d: Dictionary = (inst as Dictionary).duplicate(true)
				if not inst_d.has("enhance_level"):
					inst_d["enhance_level"] = 0
				inst_d["item_id"] = normalize_item_id(str(inst_d.get("item_id", "")))
				equipment_instances[str(uid)] = inst_d

	bag_equipment_order.clear()
	for u in (data.get("bag_equipment_order", []) as Array):
		var su: String = str(u)
		if equipment_instances.has(su):
			bag_equipment_order.append(su)

	stacks.clear()
	var saved_stacks: Variant = data.get("stacks", {})
	if typeof(saved_stacks) == TYPE_DICTIONARY:
		for iid in (saved_stacks as Dictionary).keys():
			var cnt: int = int((saved_stacks as Dictionary)[iid])
			var canonical_iid: String = normalize_item_id(str(iid))
			if cnt > 0 and not canonical_iid.is_empty():
				stacks[canonical_iid] = int(stacks.get(canonical_iid, 0)) + cnt

	stack_order = {
		TAB_CHEST_KEY: [],
		TAB_MATERIAL: [],
		TAB_BLUEPRINT: [],
	}
	var saved_order: Variant = data.get("stack_order", {})
	if typeof(saved_order) == TYPE_DICTIONARY:
		for cat in stack_order.keys():
			var arr: Array = (saved_order as Dictionary).get(cat, []) as Array
			for iid_v in arr:
				var iid: String = normalize_item_id(str(iid_v))
				if int(stacks.get(iid, 0)) > 0 and not (stack_order[cat] as Array).has(iid):
					(stack_order[cat] as Array).append(iid)
	# 兜底确保 stacks 中所有物品都出现在对应页签顺序中
	for iid in stacks.keys():
		var cat: String = get_item_category(str(iid))
		if not stack_order.has(cat):
			stack_order[cat] = []
		if not (stack_order[cat] as Array).has(str(iid)):
			(stack_order[cat] as Array).append(str(iid))

	for sk in equipped.keys():
		equipped[sk] = ""
	var saved_equipped: Variant = data.get("equipped", {})
	if typeof(saved_equipped) == TYPE_DICTIONARY:
		for sk in equipped.keys():
			var uid: String = str((saved_equipped as Dictionary).get(sk, ""))
			if not uid.is_empty() and equipment_instances.has(uid):
				equipped[sk] = uid
				bag_equipment_order.erase(uid)

	_sync_to_game_state()
	inventory_updated.emit()
