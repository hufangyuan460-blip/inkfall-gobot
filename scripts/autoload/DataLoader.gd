extends Node
## 《墨劫》统一 JSON 数据加载器（rooms / items / skills / skins / story / skill_board / chests_keys / loot_tables / passives）。
## 所有数据均外置 JSON 并支持 chapter_id 按章节扩展，代码内零硬编码。

var _rooms_by_id: Dictionary = {}
var _room_order: Array[String] = []
var _default_hub_id: String = "camp_temple"

var _items_by_id: Dictionary = {}
var _item_order: Array[String] = []

var _attacks_by_id: Dictionary = {}
var _active_skills_by_id: Dictionary = {}
var _active_skill_order: Array[String] = []
var _skins_by_id: Dictionary = {}
var _active_hero_skin_id: String = "hero_default"

var _story: Dictionary = {}
var _chapters_by_id: Dictionary = {}
var _chapter_order: Array[String] = []
var _room_to_chapter: Dictionary = {}
var _story_texts_by_key: Dictionary = {}

var _skill_board: Dictionary = {}
var _skill_branches_by_id: Dictionary = {}
var _skill_branch_order: Array[String] = []
var _skill_nodes_by_id: Dictionary = {}
var _skill_node_order: Array[String] = []

var _chests_by_id: Dictionary = {}
var _chest_order: Array[String] = []
var _keys_by_id: Dictionary = {}
var _key_order: Array[String] = []
var _key_recipes: Array[Dictionary] = []

var _loot_tables: Dictionary = {}

var _passives_by_id: Dictionary = {}
var _passive_order: Array[String] = []
var _default_mind_capacity: int = 6
var _passive_preset_count: int = 2

var _recipes_doc: Dictionary = {}
var _forge_recipes_by_id: Dictionary = {}
var _forge_recipe_order: Array[String] = []
var _affix_pool: Array[Dictionary] = []

var _room_aliases: Dictionary = {}
# V9.1 配对双向便捷传送点（顶层 paired_warp_points）：按对 + 按房间索引
var _paired_warp_points: Array[Dictionary] = []
var _warp_pairs_by_id: Dictionary = {}
var _warp_points_by_room: Dictionary = {}
var _difficulty: Dictionary = {}
var _difficulties_by_id: Dictionary = {}
var _difficulty_order: Array[String] = []
var _default_difficulty: String = "normal"
var _lore_doc: Dictionary = {}
var _lore_by_id: Dictionary = {}
var _lore_order: Array[String] = []
var _npcs_doc: Dictionary = {}
var _npcs_by_id: Dictionary = {}
var _npc_order: Array[String] = []

# ---- V9 两层武器模板（第一层：武器种类模板 / 投射物 / 刀光 / 品质特效） ----
var _weapon_template_doc: Dictionary = {}
var _weapon_templates_by_id: Dictionary = {}
var _weapon_template_order: Array[String] = []
var _weapon_projectiles_by_id: Dictionary = {}
var _weapon_vfx_arcs_by_id: Dictionary = {}
var _weapon_vfx_sheets_by_type: Dictionary = {}
var _weapon_vfx_sheets_by_tag: Dictionary = {}
var _weapon_rarity_fx: Dictionary = {}
var _weapon_template_revision: int = 0

# ---- T-040 阶段 3 外置玩法与内容池数据 ----
var _enemies_doc: Dictionary = {}
var _enemies_by_id: Dictionary = {}
var _enemy_order: Array[String] = []
var _affixes_ch1_doc: Dictionary = {}
var _affixes_ch1_list: Array[Dictionary] = []
var _corruption_doc: Dictionary = {}
var _corruption_tiers: Array[Dictionary] = []
var _bounties_doc: Dictionary = {}
var _bounties_list: Array[Dictionary] = []
var _bounties_by_id: Dictionary = {}
var _ferry_trial_doc: Dictionary = {}
var _skill_runes_doc: Dictionary = {}
var _skill_runes_list: Array[Dictionary] = []
var _skill_runes_by_id: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_load_rooms()
	_load_items()
	_load_weapon_templates()
	_load_skills()
	_load_skins()
	_load_story()
	_load_skill_board()
	_load_chests_keys()
	_load_loot_tables()
	_load_passives()
	_load_recipes()
	_load_difficulty()
	_load_lore()
	_load_npcs()
	_load_enemies()
	_load_affixes_ch1()
	_load_corruption_tiers()
	_load_bounties_ch1()
	_load_ferry_trial()
	_load_skill_runes()


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing JSON file: %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: invalid JSON root dictionary in %s" % path)
		return {}
	return parsed as Dictionary


func _load_rooms() -> void:
	_rooms_by_id.clear()
	_room_order.clear()
	_room_aliases.clear()
	var doc: Dictionary = _read_json("res://data/rooms.json")
	_default_hub_id = str(doc.get("default_hub_id", "camp_temple"))
	var aliases: Variant = doc.get("aliases", {})
	if typeof(aliases) == TYPE_DICTIONARY:
		for ak in (aliases as Dictionary).keys():
			_room_aliases[str(ak)] = str((aliases as Dictionary)[ak])
	var rooms: Array = doc.get("rooms", [])
	for entry in rooms:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var room: Dictionary = entry as Dictionary
		var rid: String = str(room.get("id", ""))
		if rid.is_empty():
			continue
		_rooms_by_id[rid] = room
		_room_order.append(rid)
	_load_paired_warp_points(doc)


## V9.1 读取顶层 paired_warp_points（两端实体传送点：point_a 前侧锁闭端 / point_b 后侧解锁端）
func _load_paired_warp_points(doc: Dictionary) -> void:
	_paired_warp_points.clear()
	_warp_pairs_by_id.clear()
	_warp_points_by_room.clear()
	var pairs_v: Variant = doc.get("paired_warp_points", [])
	if typeof(pairs_v) != TYPE_ARRAY:
		return
	for pv in (pairs_v as Array):
		if typeof(pv) != TYPE_DICTIONARY:
			continue
		var pair: Dictionary = (pv as Dictionary).duplicate(true)
		if not validate_warp_pair(pair):
			push_warning("DataLoader: skipped invalid paired_warp_points entry: %s" % str(pair.get("pair_id", "?")))
			continue
		var pid: String = str(pair.get("pair_id", ""))
		if _warp_pairs_by_id.has(pid):
			continue
		_paired_warp_points.append(pair)
		_warp_pairs_by_id[pid] = pair
		for end_key in ["a", "b"]:
			var ep: Dictionary = (pair.get("point_a" if end_key == "a" else "point_b", {}) as Dictionary)
			var rid_ep: String = resolve_room_id(str(ep.get("room_id", "")))
			if not _warp_points_by_room.has(rid_ep):
				_warp_points_by_room[rid_ep] = []
			(_warp_points_by_room[rid_ep] as Array).append({
				"pair_id": pid,
				"end": end_key,
				"room_id": rid_ep,
				"x": float(ep.get("x", 0.0)),
				"y": float(ep.get("y", 230.0)),
				"label": str(ep.get("label", pair.get("label", "传送点"))),
				"landing_offset_x": float(ep.get("landing_offset_x", 0.0)),
			} )


func _load_difficulty() -> void:
	_difficulty = _read_json("res://data/difficulty.json")
	_difficulties_by_id.clear()
	_difficulty_order.clear()
	_default_difficulty = str(_difficulty.get("default_difficulty", "normal"))
	for entry in _difficulty.get("difficulties", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry as Dictionary
		var did: String = str(d.get("id", ""))
		if not did.is_empty():
			_difficulties_by_id[did] = d
			_difficulty_order.append(did)


func _load_lore() -> void:
	_lore_doc = _read_json("res://data/lore.json")
	_lore_by_id.clear()
	_lore_order.clear()
	for entry in _lore_doc.get("entries", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var l: Dictionary = entry as Dictionary
		var lid: String = str(l.get("id", ""))
		if not lid.is_empty():
			_lore_by_id[lid] = l
			_lore_order.append(lid)


func _load_npcs() -> void:
	_npcs_doc = _read_json("res://data/npcs.json")
	_npcs_by_id.clear()
	_npc_order.clear()
	for entry in _npcs_doc.get("npcs", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var n: Dictionary = entry as Dictionary
		var nid: String = str(n.get("id", ""))
		if not nid.is_empty():
			_npcs_by_id[nid] = n
			_npc_order.append(nid)


func _load_items() -> void:
	_items_by_id.clear()
	_item_order.clear()
	var doc: Dictionary = _read_json("res://data/items.json")
	var items: Array = doc.get("items", [])
	for entry in items:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry as Dictionary
		var iid: String = str(item.get("id", ""))
		if not iid.is_empty():
			_items_by_id[iid] = item
			_item_order.append(iid)


## V9 第一层：武器种类模板（weapon_templates.json）——数据驱动、可动态热注册第 6+ 种武器。
func _load_weapon_templates() -> void:
	_weapon_template_doc = _read_json("res://data/weapon_templates.json")
	_weapon_templates_by_id.clear()
	_weapon_template_order.clear()
	_weapon_projectiles_by_id.clear()
	_weapon_vfx_arcs_by_id.clear()
	_weapon_vfx_sheets_by_type.clear()
	_weapon_vfx_sheets_by_tag.clear()
	_weapon_rarity_fx.clear()
	for entry in _weapon_template_doc.get("templates", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var tpl: Dictionary = (entry as Dictionary).duplicate(true)
		var tid: String = str(tpl.get("type_id", ""))
		if tid.is_empty():
			continue
		_weapon_templates_by_id[tid] = tpl
		if not _weapon_template_order.has(tid):
			_weapon_template_order.append(tid)
		_register_vfx_sheet_from_template(tpl)
	var proj_v: Variant = _weapon_template_doc.get("projectiles", {})
	if typeof(proj_v) == TYPE_DICTIONARY:
		for pid in (proj_v as Dictionary).keys():
			var pd: Variant = (proj_v as Dictionary)[pid]
			if typeof(pd) == TYPE_DICTIONARY:
				_weapon_projectiles_by_id[str(pid)] = (pd as Dictionary).duplicate(true)
	var arcs_v: Variant = _weapon_template_doc.get("vfx_arcs", {})
	if typeof(arcs_v) == TYPE_DICTIONARY:
		for tag in (arcs_v as Dictionary).keys():
			var ad: Variant = (arcs_v as Dictionary)[tag]
			if typeof(ad) == TYPE_DICTIONARY:
				_weapon_vfx_arcs_by_id[str(tag)] = (ad as Dictionary).duplicate(true)
	var sheets_v: Variant = _weapon_template_doc.get("vfx_sheets", {})
	if typeof(sheets_v) == TYPE_DICTIONARY:
		for stag in (sheets_v as Dictionary).keys():
			var sd: Variant = (sheets_v as Dictionary)[stag]
			if typeof(sd) == TYPE_DICTIONARY:
				var entry: Dictionary = (sd as Dictionary).duplicate(true)
				if not entry.has("vfx_arc_tag"):
					entry["vfx_arc_tag"] = str(stag)
				_weapon_vfx_sheets_by_tag[str(stag)] = entry
	var rfx_v: Variant = _weapon_template_doc.get("rarity_fx", {})
	if typeof(rfx_v) == TYPE_DICTIONARY:
		for rar in (rfx_v as Dictionary).keys():
			var rd: Variant = (rfx_v as Dictionary)[rar]
			if typeof(rd) == TYPE_DICTIONARY:
				_weapon_rarity_fx[str(rar)] = (rd as Dictionary).duplicate(true)
	_weapon_template_revision += 1


## V9.3：从模板根字段生成帧表映射（含 sheet_path/meta_path/frame_count/fps/windup/freeze/recovery）。
## 缺失任何帧表字段的自定义第 6+ 模板不会被登记 → 保持程序化刀光回退。
func _register_vfx_sheet_from_template(tpl: Dictionary) -> void:
	var tid: String = str(tpl.get("type_id", ""))
	if tid.is_empty() or not tpl.has("sheet_path") or not tpl.has("meta_path"):
		return
	var base: Dictionary = {
		"weapon_type": tid,
		"vfx_arc_tag": str(tpl.get("vfx_arc_tag", "")),
		"sheet_path": str(tpl.get("sheet_path", "")),
		"meta_path": str(tpl.get("meta_path", "")),
		"frame_count": int(tpl.get("frame_count", 0)),
		"fps": float(tpl.get("fps", 0.0)),
		"windup": float(tpl.get("windup", 0.0)),
		"freeze": float(tpl.get("freeze", 0.0)),
		"recovery": float(tpl.get("recovery", 0.0)),
		"active": float(tpl.get("active", 0.0)),
		"tags": (tpl.get("vfx_arc_tags", []) as Array).duplicate(),
	}
	if base["sheet_path"] == "" or int(base["frame_count"]) <= 0:
		return
	_weapon_vfx_sheets_by_type[tid] = base
	# 仅当标签映射尚未由顶层 vfx_sheets 建立时，用模板主标签兜底
	var main_tag: String = str(base["vfx_arc_tag"])
	if not main_tag.is_empty() and not _weapon_vfx_sheets_by_tag.has(main_tag):
		_weapon_vfx_sheets_by_tag[main_tag] = base.duplicate(true)
	for tg_v in (base["tags"] as Array):
		var tg: String = str(tg_v)
		if not tg.is_empty() and not _weapon_vfx_sheets_by_tag.has(tg):
			var e: Dictionary = base.duplicate(true)
			e["vfx_arc_tag"] = tg
			_weapon_vfx_sheets_by_tag[tg] = e


func get_weapon_template_revision() -> int:
	return _weapon_template_revision


## 读取武器种类模板；未知/缺失 type_id 回退到默认 "sword" 模板（保证旧档/旧测零崩溃）。
func get_weapon_template(type_id: String) -> Dictionary:
	var tid: String = normalize_weapon_type_alias(type_id)
	if _weapon_templates_by_id.has(tid):
		return (_weapon_templates_by_id[tid] as Dictionary).duplicate(true)
	if _weapon_templates_by_id.has("sword"):
		return (_weapon_templates_by_id["sword"] as Dictionary).duplicate(true)
	return {}


## 返回全部已注册武器模板（type_id -> template 字典副本，保持注册顺序可通过 get_weapon_template_ids() 获取）。
func get_weapon_templates() -> Dictionary:
	var out: Dictionary = {}
	for tid in _weapon_template_order:
		out[tid] = (_weapon_templates_by_id[tid] as Dictionary).duplicate(true)
	return out


func get_weapon_template_ids() -> Array[String]:
	var out: Array[String] = []
	for tid in _weapon_template_order:
		out.append(tid)
	return out


func has_weapon_template(type_id: String) -> bool:
	return _weapon_templates_by_id.has(type_id)


## 校验模板结构（type_id / 必填字段 / combo_steps 每段必填字段）。
func validate_weapon_template(template: Dictionary) -> bool:
	var tid: String = str(template.get("type_id", "")).strip_edges()
	if tid.is_empty():
		return false
	for k in ["display_name", "category", "speed_tag", "range_tag", "resource_type", "resource_cost", "combo_reset_time", "air_attack_step"]:
		if not template.has(k):
			return false
	var cat: String = str(template.get("category", ""))
	if cat != "melee" and cat != "ranged":
		return false
	var steps_v: Variant = template.get("combo_steps", [])
	if typeof(steps_v) != TYPE_ARRAY or (steps_v as Array).is_empty():
		return false
	for st_v in (steps_v as Array):
		if typeof(st_v) != TYPE_DICTIONARY:
			return false
		var st: Dictionary = st_v as Dictionary
		for f in ["step_id", "windup", "active", "recovery", "cancel_window", "lunge_vx", "hitbox_size", "hitbox_offset", "dmg_mult", "posture_mult", "hitstop_ms", "shake", "knockback", "hyper_armor", "breaks_shield", "projectile_id", "animation", "pose_style", "sfx_tag", "vfx_arc_tag"]:
			if not st.has(f):
				return false
	var air_v: Variant = template.get("air_attack_step")
	if typeof(air_v) != TYPE_DICTIONARY:
		return false
	for f2 in ["step_id", "windup", "active", "recovery", "hitbox_size", "hitbox_offset", "dmg_mult", "posture_mult", "hitstop_ms", "knockback"]:
		if not (air_v as Dictionary).has(f2):
			return false
	return true


## 纯数据动态注册第 6+ 种武器（不改 Player 状态机）；可覆盖同名模板。返回是否成功。
func register_weapon_template(template: Dictionary) -> bool:
	if not validate_weapon_template(template):
		return false
	var tpl: Dictionary = template.duplicate(true)
	var tid: String = str(tpl.get("type_id", "")).strip_edges()
	tpl["type_id"] = tid
	_weapon_templates_by_id[tid] = tpl
	if not _weapon_template_order.has(tid):
		_weapon_template_order.append(tid)
	# 允许模板内联注册投射物（可选）
	var proj_v: Variant = tpl.get("projectiles", {})
	if typeof(proj_v) == TYPE_DICTIONARY:
		for pid in (proj_v as Dictionary).keys():
			var pd: Variant = (proj_v as Dictionary)[pid]
			if typeof(pd) == TYPE_DICTIONARY:
				_weapon_projectiles_by_id[str(pid)] = (pd as Dictionary).duplicate(true)
	var arcs_v: Variant = tpl.get("vfx_arcs", {})
	if typeof(arcs_v) == TYPE_DICTIONARY:
		for tag in (arcs_v as Dictionary).keys():
			var ad: Variant = (arcs_v as Dictionary)[tag]
			if typeof(ad) == TYPE_DICTIONARY:
				_weapon_vfx_arcs_by_id[str(tag)] = (ad as Dictionary).duplicate(true)
	_register_vfx_sheet_from_template(tpl)
	var sheets_v: Variant = tpl.get("vfx_sheets", {})
	if typeof(sheets_v) == TYPE_DICTIONARY:
		for stag in (sheets_v as Dictionary).keys():
			var sd: Variant = (sheets_v as Dictionary)[stag]
			if typeof(sd) == TYPE_DICTIONARY:
				var entry: Dictionary = (sd as Dictionary).duplicate(true)
				if not entry.has("vfx_arc_tag"):
					entry["vfx_arc_tag"] = str(stag)
				_weapon_vfx_sheets_by_tag[str(stag)] = entry
	_weapon_template_revision += 1
	return true


## 仅重载武器模板（清空动态注册，保留 items 等其它数据）。
func reload_weapon_templates() -> void:
	_load_weapon_templates()


func get_projectile_def(projectile_id: String) -> Dictionary:
	if _weapon_projectiles_by_id.has(projectile_id):
		return (_weapon_projectiles_by_id[projectile_id] as Dictionary).duplicate(true)
	return {}


func register_projectile_def(projectile_id: String, def: Dictionary) -> bool:
	if projectile_id.strip_edges().is_empty() or def.is_empty():
		return false
	var out: Dictionary = def.duplicate(true)
	_weapon_projectiles_by_id[projectile_id] = out
	_weapon_template_revision += 1
	return true


func get_vfx_arc_def(tag: String) -> Dictionary:
	if _weapon_vfx_arcs_by_id.has(tag):
		return (_weapon_vfx_arcs_by_id[tag] as Dictionary).duplicate(true)
	return {}


## V9.3：按武器类型取刀光/尾迹帧表配置；未注册/自定义第 6 类武器返回空字典（回退程序化）。
func get_weapon_vfx_sheet(type_id: String) -> Dictionary:
	if _weapon_vfx_sheets_by_type.has(type_id):
		return (_weapon_vfx_sheets_by_type[type_id] as Dictionary).duplicate(true)
	return {}


## V9.3：按 vfx_arc_tag 取帧表配置（sword_arc/spear_thrust/spear_sweep/greatsword_arc/dart_glint）。
func get_vfx_sheet_for_tag(tag: String) -> Dictionary:
	if _weapon_vfx_sheets_by_tag.has(tag):
		return (_weapon_vfx_sheets_by_tag[tag] as Dictionary).duplicate(true)
	return {}


func get_rarity_fx(rarity: String) -> Dictionary:
	if _weapon_rarity_fx.has(rarity):
		return (_weapon_rarity_fx[rarity] as Dictionary).duplicate(true)
	return {"trail_mult": 1.0, "glow": 0.0, "crimson_cracks": false, "embers": false}


## V9.7 旧存档/旧数据兼容：已并入 hammer 的旧类型/旧物品 ID 别名（只在解析入口映射，不再暴露旧 ID 物品/文件）。
const LEGACY_WEAPON_TYPE_ALIASES: Dictionary = {"axe": "hammer"}
const LEGACY_ITEM_ID_ALIASES: Dictionary = {
	"wpn_v9_iron_axe": "wpn_v9_mountain_hammer",
	"wpn_v9_breaker_axe": "wpn_v9_breaker_hammer",
	"wpn_v9_crimson_axe": "wpn_v9_crimson_hammer",
}

func normalize_item_id(item_id: String) -> String:
	var iid: String = item_id.strip_edges()
	if LEGACY_ITEM_ID_ALIASES.has(iid):
		return str(LEGACY_ITEM_ID_ALIASES[iid])
	return iid


func get_legacy_item_id_aliases() -> Dictionary:
	return LEGACY_ITEM_ID_ALIASES.duplicate(true)
const PAPERDOLL_SLOT_LAYERS: Dictionary = {"weapon": "weapon", "armor": "armor", "boots": "boots", "head": "head", "cloak": "cloak"}
const PALETTE_BY_RARITY: Dictionary = {"common": "common", "spirit": "fine", "fine": "fine", "rare": "rare", "mystic": "mystic", "unique": "unique"}

func normalize_weapon_type_alias(raw_type: String) -> String:
	var t: String = raw_type.strip_edges().to_lower()
	if LEGACY_WEAPON_TYPE_ALIASES.has(t):
		return str(LEGACY_WEAPON_TYPE_ALIASES[t])
	return t


## 物品武器种类解析：优先 items.json 的 weapon_type；旧重兵类型别名映射 hammer；缺失/非法回退 "sword"（旧档兼容）。
func get_item_weapon_type(item_id: String) -> String:
	var def: Dictionary = get_item(item_id)
	return resolve_weapon_type_id(str(def.get("weapon_type", "")), str(def.get("slot", "")))


func resolve_weapon_type_id(raw_type: String, slot: String = "weapon") -> String:
	var t: String = normalize_weapon_type_alias(raw_type)
	if not t.is_empty() and _weapon_templates_by_id.has(t):
		return t
	if slot == "weapon" or slot.is_empty():
		return "sword"
	return t


## V9.7 统一装备视觉解析契约：visual_layer / paperdoll_sheet / palette_id / weapon_type / grip_pivot_px。
## 新增任何装备只需在 items.json 填字段 + 同网格贴图，零改代码。
func get_equipment_visual(item_id: String) -> Dictionary:
	var canonical_id: String = normalize_item_id(item_id)
	var def: Dictionary = get_item(canonical_id)
	if def.is_empty():
		return {}
	var slot: String = str(def.get("slot", ""))
	var layer: String = str(def.get("visual_layer", ""))
	if layer.is_empty():
		layer = str(PAPERDOLL_SLOT_LAYERS.get(slot, ""))
	var sheet: String = str(def.get("paperdoll_sheet", ""))
	if sheet.is_empty() and slot == "weapon":
		sheet = str(def.get("pixel_sprite_path", def.get("mount_sprite_path", "")))
	var pal: String = str(def.get("palette_id", ""))
	if pal.is_empty():
		pal = str(PALETTE_BY_RARITY.get(str(def.get("rarity", "common")).to_lower(), "common"))
	if pal == "spirit":
		pal = "fine"
	var pivot_v: Variant = def.get("grip_pivot_px", [0, 0])
	if slot == "weapon" and def.has("pixel_grip_pivot_px"):
		pivot_v = def.get("pixel_grip_pivot_px")
	var pivot: Array = []
	if typeof(pivot_v) == TYPE_ARRAY and (pivot_v as Array).size() >= 2:
		pivot = [float((pivot_v as Array)[0]), float((pivot_v as Array)[1])]
	else:
		pivot = [0.0, 0.0]
	var wt: String = ""
	if slot == "weapon":
		wt = resolve_weapon_type_id(str(def.get("weapon_type", "")), slot)
	return {
		"item_id": canonical_id,
		"slot": slot,
		"visual_layer": layer,
		"paperdoll_sheet": sheet,
		"palette_id": pal,
		"weapon_type": wt,
		"grip_pivot_px": pivot,
		"rarity": str(def.get("rarity", "common")),
		"name": str(def.get("name", "")),
	}


## 动态注册具体武器/物品实例（供扩展与测试注入第 6 种武器实例；reload_all() 会恢复磁盘数据）。
func register_item(def: Dictionary) -> bool:
	var iid: String = str(def.get("id", "")).strip_edges()
	if iid.is_empty() or str(def.get("category", "")).is_empty():
		return false
	var item: Dictionary = def.duplicate(true)
	item["id"] = iid
	if not _items_by_id.has(iid):
		_item_order.append(iid)
	_items_by_id[iid] = item
	return true


func unregister_item(item_id: String) -> bool:
	if not _items_by_id.has(item_id):
		return false
	_items_by_id.erase(item_id)
	_item_order.erase(item_id)
	return true


## GM 测试包：按模板从 items.json 自动挑选每类武器（覆盖多品质，至少 2 品质/类）。
func get_weapon_test_pack_item_ids() -> Array[String]:
	var out: Array[String] = []
	var rank: Dictionary = {"common": 1, "spirit": 2, "rare": 3, "mystic": 4, "unique": 5}
	for tid in _weapon_template_order:
		var by_rarity: Dictionary = {}
		for iid in _item_order:
			var it: Dictionary = _items_by_id[iid] as Dictionary
			if str(it.get("slot", "")) != "weapon" or str(it.get("category", "")) != "equipment":
				continue
			if get_item_weapon_type(iid) != tid:
				continue
			var rar: String = str(it.get("rarity", "common"))
			if not by_rarity.has(rar):
				by_rarity[rar] = iid
		var rarities: Array = by_rarity.keys()
		rarities.sort_custom(func(a: Variant, b: Variant) -> bool: return int(rank.get(str(a), 0)) < int(rank.get(str(b), 0)))
		if rarities.is_empty():
			continue
		# 低/中/高三档各取一件（每类至少 2 件不同品质，最多 3 件）
		var picks: Array = []
		picks.append(by_rarity[rarities[0]])
		if rarities.size() >= 3:
			picks.append(by_rarity[rarities[rarities.size() / 2]])
		if rarities.size() >= 2 and not picks.has(by_rarity[rarities[rarities.size() - 1]]):
			picks.append(by_rarity[rarities[rarities.size() - 1]])
		for pid in picks:
			if not out.has(str(pid)):
				out.append(str(pid))
	return out


func _load_skills() -> void:
	_attacks_by_id.clear()
	_active_skills_by_id.clear()
	_active_skill_order.clear()
	var doc: Dictionary = _read_json("res://data/skills.json")
	var attacks: Variant = doc.get("attacks", {})
	if typeof(attacks) == TYPE_DICTIONARY:
		_attacks_by_id = (attacks as Dictionary).duplicate(true)
	var active: Variant = doc.get("active_skills", {})
	if typeof(active) == TYPE_DICTIONARY:
		for sid in (active as Dictionary).keys():
			var entry: Variant = (active as Dictionary)[sid]
			if typeof(entry) == TYPE_DICTIONARY:
				_active_skills_by_id[str(sid)] = (entry as Dictionary).duplicate(true)
				_active_skill_order.append(str(sid))


func _load_skins() -> void:
	_skins_by_id.clear()
	var doc: Dictionary = _read_json("res://data/skins.json")
	_active_hero_skin_id = str(doc.get("active_hero_skin", "hero_default"))
	var skins: Variant = doc.get("skins", {})
	if typeof(skins) == TYPE_DICTIONARY:
		_skins_by_id = (skins as Dictionary).duplicate(true)


func _load_story() -> void:
	_story = _read_json("res://data/story.json")
	_chapters_by_id.clear()
	_chapter_order.clear()
	_room_to_chapter.clear()
	_story_texts_by_key.clear()

	var chapters: Array = _story.get("chapters", [])
	for entry in chapters:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var ch: Dictionary = entry as Dictionary
		var cid: String = str(ch.get("id", ""))
		if cid.is_empty():
			continue
		_chapters_by_id[cid] = ch
		_chapter_order.append(cid)
		var ch_rooms: Array = ch.get("rooms", [])
		for r in ch_rooms:
			_room_to_chapter[str(r)] = cid

	var room_texts: Array = _story.get("room_texts", [])
	for entry in room_texts:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry as Dictionary
		var rid: String = str(item.get("room_id", ""))
		var trig: String = str(item.get("trigger", "on_enter"))
		if rid.is_empty():
			continue
		_story_texts_by_key["%s::%s" % [rid, trig]] = item


func _load_skill_board() -> void:
	_skill_board = _read_json("res://data/skill_board.json")
	_skill_branches_by_id.clear()
	_skill_branch_order.clear()
	_skill_nodes_by_id.clear()
	_skill_node_order.clear()

	var branches: Array = _skill_board.get("branches", [])
	for entry in branches:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var br: Dictionary = entry as Dictionary
		var bid: String = str(br.get("id", ""))
		if not bid.is_empty():
			_skill_branches_by_id[bid] = br
			_skill_branch_order.append(bid)

	var nodes: Array = _skill_board.get("nodes", [])
	for entry in nodes:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var nd: Dictionary = entry as Dictionary
		var nid: String = str(nd.get("id", ""))
		if not nid.is_empty():
			_skill_nodes_by_id[nid] = nd
			_skill_node_order.append(nid)


func _load_chests_keys() -> void:
	_chests_by_id.clear()
	_chest_order.clear()
	_keys_by_id.clear()
	_key_order.clear()
	_key_recipes.clear()

	var doc: Dictionary = _read_json("res://data/chests_keys.json")
	for entry in doc.get("chests", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var ch: Dictionary = entry as Dictionary
		var cid: String = str(ch.get("id", ""))
		if not cid.is_empty():
			_chests_by_id[cid] = ch
			_chest_order.append(cid)

	for entry in doc.get("keys", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var ky: Dictionary = entry as Dictionary
		var kid: String = str(ky.get("id", ""))
		if not kid.is_empty():
			_keys_by_id[kid] = ky
			_key_order.append(kid)

	for entry in doc.get("key_recipes", []):
		if typeof(entry) == TYPE_DICTIONARY:
			_key_recipes.append(entry as Dictionary)


func _load_loot_tables() -> void:
	_loot_tables = _read_json("res://data/loot_tables.json")


func _load_passives() -> void:
	_passives_by_id.clear()
	_passive_order.clear()
	var doc: Dictionary = _read_json("res://data/passives.json")
	_default_mind_capacity = maxi(1, int(doc.get("default_mind_capacity", 6)))
	_passive_preset_count = maxi(1, int(doc.get("preset_count", 2)))
	for entry in doc.get("passives", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var pas: Dictionary = entry as Dictionary
		var pid: String = str(pas.get("id", ""))
		if not pid.is_empty():
			_passives_by_id[pid] = pas
			_passive_order.append(pid)


func _load_recipes() -> void:
	_recipes_doc = _read_json("res://data/recipes.json")
	_forge_recipes_by_id.clear()
	_forge_recipe_order.clear()
	_affix_pool.clear()
	for entry in _recipes_doc.get("forge_recipes", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var rec: Dictionary = entry as Dictionary
		var rid: String = str(rec.get("id", ""))
		if not rid.is_empty():
			_forge_recipes_by_id[rid] = rec
			_forge_recipe_order.append(rid)
	for entry in _recipes_doc.get("affix_pool", []):
		if typeof(entry) == TYPE_DICTIONARY:
			_affix_pool.append(entry as Dictionary)


# ---- Rooms ----

func get_default_hub_id() -> String:
	return _default_hub_id


func get_room(room_id: String) -> Dictionary:
	var rid: String = resolve_room_id(room_id)
	if _rooms_by_id.has(rid):
		return _rooms_by_id[rid] as Dictionary
	if _rooms_by_id.has(room_id):
		return _rooms_by_id[room_id] as Dictionary
	return {}


func resolve_room_id(room_id: String) -> String:
	if _rooms_by_id.has(room_id):
		return room_id
	if _room_aliases.has(room_id):
		return str(_room_aliases[room_id])
	return room_id


func get_room_aliases() -> Dictionary:
	return _room_aliases


func get_prologue_start_id() -> String:
	return resolve_room_id("pro_01")


func get_all_rooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid in _room_order:
		out.append(_rooms_by_id[rid] as Dictionary)
	return out


func get_room_count() -> int:
	return _room_order.size()


func get_room_chapter_id(room_id: String) -> String:
	var rid: String = resolve_room_id(room_id)
	if _room_to_chapter.has(rid):
		return str(_room_to_chapter[rid])
	if _room_to_chapter.has(room_id):
		return str(_room_to_chapter[room_id])
	# 兼容旧别名/旧 ID 的房间定义自带 chapter_id 字段
	var room: Dictionary = get_room(rid)
	if not room.is_empty() and not str(room.get("chapter_id", "")).is_empty():
		return str(room.get("chapter_id", ""))
	return "ch1"


func get_chapter_room_ids(chapter_id: String) -> Array[String]:
	var out: Array[String] = []
	if _chapters_by_id.has(chapter_id):
		var rooms: Array = (_chapters_by_id[chapter_id] as Dictionary).get("rooms", []) as Array
		for r in rooms:
			out.append(resolve_room_id(str(r)))
	return out


func get_prologue_room_ids() -> Array[String]:
	return get_chapter_room_ids("ch0_prologue")


func is_prologue_room(room_id: String) -> bool:
	if room_id.is_empty():
		return false
	var rid: String = resolve_room_id(room_id)
	if get_room(rid).is_empty():
		return false
	return get_room_chapter_id(rid) == "ch0_prologue"


## T-040 阶段 2：数据驱动房间全部物理出口列表（左/右雾门 + rooms.json `exits` 分支入口），供小地图与连通性检查共用
func get_room_exits(room_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rid: String = resolve_room_id(room_id)
	var r: Dictionary = get_room(rid)
	if r.is_empty():
		return out
	var left_id: String = str(r.get("left_room", ""))
	if not left_id.is_empty():
		out.append({
			"id": "left_edge",
			"kind": "edge",
			"direction": "left",
			"target_room": resolve_room_id(left_id),
			"target_spawn": "from_right",
			"requires_consumed_id": "",
		})
	var right_id: String = str(r.get("right_room", ""))
	if not right_id.is_empty():
		out.append({
			"id": "right_edge",
			"kind": "edge",
			"direction": "right",
			"target_room": resolve_room_id(right_id),
			"target_spawn": "from_left",
			"requires_consumed_id": "",
		})
	var exits_v: Variant = r.get("exits", [])
	if typeof(exits_v) == TYPE_ARRAY:
		for ex_v in (exits_v as Array):
			if typeof(ex_v) != TYPE_DICTIONARY:
				continue
			var ex: Dictionary = ex_v as Dictionary
			var tr: String = resolve_room_id(str(ex.get("target_room", "")))
			if tr.is_empty():
				continue
			out.append({
				"id": str(ex.get("id", "portal")),
				"kind": "portal",
				"direction": str(ex.get("direction", "up")),
				"target_room": tr,
				"target_spawn": str(ex.get("target_spawn", "default")),
				"label": str(ex.get("label", "")),
				"x": float(ex.get("x", 0.0)),
				"y": float(ex.get("y", float(r.get("ground_y", 230.0)))),
				"requires_consumed_id": str(ex.get("requires_consumed_id", "")),
				"locked_hint": str(ex.get("locked_hint", "")),
			})
	return out


func get_chapter_subzones(chapter_id: String) -> Dictionary:
	var out: Dictionary = {}
	for rid in get_chapter_room_ids(chapter_id):
		var r: Dictionary = get_room(rid)
		var sz: String = str(r.get("subzone", "main"))
		if not out.has(sz):
			out[sz] = []
		(out[sz] as Array).append(rid)
	return out


# ---- V9.1 配对双向便捷传送点（rooms.json 顶层 paired_warp_points） ----

func _warp_room_chapter(room_id: String) -> String:
	var rid: String = resolve_room_id(room_id)
	var r: Dictionary = _rooms_by_id.get(rid, {}) as Dictionary
	if r.is_empty():
		return ""
	var ch: String = str(r.get("chapter_id", ""))
	if not ch.is_empty():
		return ch
	return get_room_chapter_id(rid)


## 校验单条配对传送点：schema 完整、两端房间存在且互异、同章（V9.2 起允许同章内序章配对，仍严禁跨章）
func validate_warp_pair(pair: Dictionary) -> bool:
	if pair.is_empty():
		return false
	if str(pair.get("pair_id", "")).is_empty():
		return false
	for end_key in ["point_a", "point_b"]:
		var ep_v: Variant = pair.get(end_key, null)
		if typeof(ep_v) != TYPE_DICTIONARY:
			return false
		var ep: Dictionary = ep_v as Dictionary
		if str(ep.get("room_id", "")).is_empty():
			return false
		if not ep.has("x") or not ep.has("label"):
			return false
	var ra: String = resolve_room_id(str((pair.get("point_a", {}) as Dictionary).get("room_id", "")))
	var rb: String = resolve_room_id(str((pair.get("point_b", {}) as Dictionary).get("room_id", "")))
	if ra == rb:
		return false
	var ca: String = _warp_room_chapter(ra)
	var cb: String = _warp_room_chapter(rb)
	if ca.is_empty() or cb.is_empty() or ca != cb:
		return false
	# V9.2：允许同章内部配对（含序章内部 pro_02↔pro_03），仍硬拒任何序章↔第一章跨章配对
	var pair_ch: String = str(pair.get("chapter_id", ca))
	if not pair_ch.is_empty() and pair_ch != ca:
		return false
	# T-040 阶段 2 红线：所有配对石碑统一遵守先到后方 B 端激活才双向连通（unlock_order == "point_b_first"）
	var uo: String = str(pair.get("unlock_order", "point_b_first"))
	if uo != "point_b_first":
		return false
	return true


func get_warp_pairs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in _paired_warp_points:
		out.append(p.duplicate(true))
	return out


func get_warp_pair(pair_id: String) -> Dictionary:
	if _warp_pairs_by_id.has(pair_id):
		return (_warp_pairs_by_id[pair_id] as Dictionary).duplicate(true)
	return {}


func get_warp_pair_ids() -> Array[String]:
	var out: Array[String] = []
	for p in _paired_warp_points:
		out.append(str(p.get("pair_id", "")))
	return out


## 指定房间内的全部配对传送点端点（含配对端信息，供实体生成/小地图/测试共用）
func get_warp_points_for_room(room_id: String) -> Array[Dictionary]:
	var rid: String = resolve_room_id(room_id)
	var out: Array[Dictionary] = []
	if not _warp_points_by_room.has(rid):
		return out
	for entry_v in (_warp_points_by_room[rid] as Array):
		var entry: Dictionary = (entry_v as Dictionary).duplicate(true)
		var pid: String = str(entry.get("pair_id", ""))
		var other_end: String = "b" if str(entry.get("end", "a")) == "a" else "a"
		var partner: Dictionary = get_warp_endpoint(pid, other_end)
		if partner.is_empty():
			continue
		entry["chapter_id"] = str((_warp_pairs_by_id.get(pid, {}) as Dictionary).get("chapter_id", ""))
		entry["pair_label"] = str((_warp_pairs_by_id.get(pid, {}) as Dictionary).get("label", ""))
		entry["target_room"] = str(partner.get("room_id", ""))
		entry["target_x"] = float(partner.get("x", 0.0))
		entry["target_y"] = float(partner.get("y", 230.0))
		entry["target_label"] = str(partner.get("label", ""))
		entry["target_landing_offset_x"] = float(partner.get("landing_offset_x", 0.0))
		out.append(entry)
	return out


## 取配对端点原始定义（end: "a" 前侧锁闭端 / "b" 后侧解锁端）
func get_warp_endpoint(pair_id: String, end: String) -> Dictionary:
	if not _warp_pairs_by_id.has(pair_id):
		return {}
	var pair: Dictionary = _warp_pairs_by_id[pair_id] as Dictionary
	var key: String = "point_a" if end == "a" else ("point_b" if end == "b" else "")
	if key.is_empty():
		return {}
	var ep: Dictionary = pair.get(key, {}) as Dictionary
	if ep.is_empty():
		return {}
	return {
		"pair_id": pair_id,
		"end": end,
		"chapter_id": str(pair.get("chapter_id", "")),
		"pair_label": str(pair.get("label", "")),
		"room_id": resolve_room_id(str(ep.get("room_id", ""))),
		"x": float(ep.get("x", 0.0)),
		"y": float(ep.get("y", 230.0)),
		"label": str(ep.get("label", pair.get("label", "传送点"))),
		"landing_offset_x": float(ep.get("landing_offset_x", 0.0)),
	}


# ---- Items ----

func get_item(item_id: String) -> Dictionary:
	var iid: String = normalize_item_id(item_id)
	if _items_by_id.has(iid):
		return _items_by_id[iid] as Dictionary
	return {}


func get_all_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _item_order:
		out.append(_items_by_id[iid] as Dictionary)
	return out


func get_equipment_items(chapter_id: String = "", rarity: String = "", slot: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _item_order:
		var item: Dictionary = _items_by_id[iid] as Dictionary
		if str(item.get("category", "")) != "equipment":
			continue
		if not chapter_id.is_empty() and str(item.get("chapter_id", "")) != chapter_id:
			continue
		if not rarity.is_empty() and str(item.get("rarity", "")) != rarity:
			continue
		if not slot.is_empty() and str(item.get("slot", "")) != slot:
			continue
		out.append(item)
	return out


func get_consumable_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _item_order:
		var item: Dictionary = _items_by_id[iid] as Dictionary
		var cat: String = str(item.get("category", ""))
		if cat == "consumable" or cat == "medicine" or cat == "pill":
			out.append(item)
	return out


func get_chapter_unique_items(chapter_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _item_order:
		var item: Dictionary = _items_by_id[iid] as Dictionary
		if str(item.get("category", "")) != "equipment":
			continue
		if str(item.get("chapter_id", "")) != chapter_id:
			continue
		if bool(item.get("is_unique", false)):
			out.append(item)
	return out


# ---- Skills & Skins ----

func get_attack(attack_id: String) -> Dictionary:
	if _attacks_by_id.has(attack_id):
		return _attacks_by_id[attack_id] as Dictionary
	return {}


func get_active_skill(skill_id: String) -> Dictionary:
	if _active_skills_by_id.has(skill_id):
		return _active_skills_by_id[skill_id] as Dictionary
	return {}


func get_all_active_skills(chapter_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sid in _active_skill_order:
		var sk: Dictionary = _active_skills_by_id[sid] as Dictionary
		if not chapter_id.is_empty() and str(sk.get("chapter_id", "")) != chapter_id:
			continue
		out.append(sk)
	return out


func get_skin(skin_id: String) -> Dictionary:
	if _skins_by_id.has(skin_id):
		return _skins_by_id[skin_id] as Dictionary
	return {}


func get_all_skins() -> Dictionary:
	return _skins_by_id


func get_skins_with_prefix(prefix: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in _skins_by_id.keys():
		if str(k).begins_with(prefix):
			out.append(_skins_by_id[k] as Dictionary)
	return out


func get_active_hero_skin_id() -> String:
	return _active_hero_skin_id


# ---- Story & Chapters ----

func get_story() -> Dictionary:
	return _story


func get_chapters() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in _chapter_order:
		out.append(_chapters_by_id[cid] as Dictionary)
	return out


func get_chapter(chapter_id: String) -> Dictionary:
	if _chapters_by_id.has(chapter_id):
		return _chapters_by_id[chapter_id] as Dictionary
	return {}


func get_story_text(room_id: String, trigger: String = "on_enter") -> Dictionary:
	var rid: String = resolve_room_id(room_id)
	var key: String = "%s::%s" % [rid, trigger]
	if _story_texts_by_key.has(key):
		return _story_texts_by_key[key] as Dictionary
	var key_old: String = "%s::%s" % [room_id, trigger]
	if _story_texts_by_key.has(key_old):
		return _story_texts_by_key[key_old] as Dictionary
	return {}


# ---- Skill Board ----

func get_skill_board() -> Dictionary:
	return _skill_board


func get_skill_exchange_rule() -> Dictionary:
	return _skill_board.get("exchange_rule", {"cost_other_energy": 3, "gain_target_energy": 1}) as Dictionary


func get_skill_branches() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for bid in _skill_branch_order:
		out.append(_skill_branches_by_id[bid] as Dictionary)
	return out


func get_skill_branch(branch_id: String) -> Dictionary:
	if _skill_branches_by_id.has(branch_id):
		return _skill_branches_by_id[branch_id] as Dictionary
	return {}


func get_skill_node(node_id: String) -> Dictionary:
	if _skill_nodes_by_id.has(node_id):
		return _skill_nodes_by_id[node_id] as Dictionary
	return {}


func get_all_skill_nodes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for nid in _skill_node_order:
		out.append(_skill_nodes_by_id[nid] as Dictionary)
	return out


# ---- Chests & Keys ----

func get_chest_def(chest_id: String) -> Dictionary:
	if _chests_by_id.has(chest_id):
		return _chests_by_id[chest_id] as Dictionary
	return {}


func get_all_chest_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cid in _chest_order:
		out.append(_chests_by_id[cid] as Dictionary)
	return out


func get_key_def(key_id: String) -> Dictionary:
	if _keys_by_id.has(key_id):
		return _keys_by_id[key_id] as Dictionary
	return {}


func get_all_key_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for kid in _key_order:
		out.append(_keys_by_id[kid] as Dictionary)
	return out


func get_key_recipes() -> Array[Dictionary]:
	return _key_recipes


func get_key_recipe_for(from_key_id: String) -> Dictionary:
	for rec in _key_recipes:
		if str(rec.get("from_key", "")) == from_key_id:
			return rec
	return {}


# ---- Loot Tables ----

func get_loot_table(chapter_id: String, enemy_tier: String = "common") -> Dictionary:
	var chapters: Dictionary = _loot_tables.get("chapters", {}) as Dictionary
	var ch_dict: Dictionary = chapters.get(chapter_id, {}) as Dictionary
	if ch_dict.is_empty() and chapters.has("ch1"):
		ch_dict = chapters["ch1"] as Dictionary
	var tiers: Dictionary = ch_dict.get("tiers", {}) as Dictionary
	if tiers.has(enemy_tier):
		return tiers[enemy_tier] as Dictionary
	return tiers.get("common", {}) as Dictionary


# ---- Passives ----

func get_passive(passive_id: String) -> Dictionary:
	if _passives_by_id.has(passive_id):
		return _passives_by_id[passive_id] as Dictionary
	return {}


func get_all_passives() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for pid in _passive_order:
		out.append(_passives_by_id[pid] as Dictionary)
	return out


func get_default_mind_capacity() -> int:
	return _default_mind_capacity


func get_passive_preset_count() -> int:
	return _passive_preset_count


# ---- Recipes & Affixes ----

func get_affix_rules() -> Dictionary:
	return _recipes_doc.get("affix_rules", {}) as Dictionary


func get_affix_pool(chapter_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in _affix_pool:
		if not chapter_id.is_empty() and str(a.get("chapter_id", "")) != chapter_id:
			continue
		out.append(a)
	return out


func get_forge_recipe(recipe_id: String) -> Dictionary:
	if _forge_recipes_by_id.has(recipe_id):
		return _forge_recipes_by_id[recipe_id] as Dictionary
	return {}


func get_forge_recipes(chapter_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid in _forge_recipe_order:
		var rec: Dictionary = _forge_recipes_by_id[rid] as Dictionary
		if not chapter_id.is_empty() and str(rec.get("chapter_id", "")) != chapter_id:
			continue
		out.append(rec)
	return out


# ---- Difficulty / Lore / NPCs / Enhance ----

func get_default_difficulty() -> String:
	return _default_difficulty


func get_difficulty_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for did in _difficulty_order:
		out.append(_difficulties_by_id[did] as Dictionary)
	return out


func get_difficulty(difficulty_id: String) -> Dictionary:
	if _difficulties_by_id.has(difficulty_id):
		return _difficulties_by_id[difficulty_id] as Dictionary
	if _difficulties_by_id.has(_default_difficulty):
		return _difficulties_by_id[_default_difficulty] as Dictionary
	return {}


func get_lore_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for lid in _lore_order:
		out.append(_lore_by_id[lid] as Dictionary)
	return out


func get_lore_entry(lore_id: String) -> Dictionary:
	if _lore_by_id.has(lore_id):
		return _lore_by_id[lore_id] as Dictionary
	return {}


func get_npc_def(npc_id: String) -> Dictionary:
	if _npcs_by_id.has(npc_id):
		return _npcs_by_id[npc_id] as Dictionary
	return {}


func get_all_npc_defs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for nid in _npc_order:
		out.append(_npcs_by_id[nid] as Dictionary)
	return out


func get_npcs_doc() -> Dictionary:
	return _npcs_doc


func get_enhance_costs() -> Array:
	return _recipes_doc.get("enhance_costs", []) as Array


func get_enhance_max_level() -> int:
	return maxi(1, int(_recipes_doc.get("enhance_max_level", 5)))


func get_enhance_bonus_pct() -> float:
	return float(_recipes_doc.get("enhance_stat_bonus_pct", 0.12))


func get_enhance_cost_for_level(current_level: int) -> Dictionary:
	if current_level >= get_enhance_max_level():
		return {}
	var costs: Array = get_enhance_costs()
	for c in costs:
		if typeof(c) == TYPE_DICTIONARY and int((c as Dictionary).get("level_to", -1)) == current_level + 1:
			return ((c as Dictionary).get("materials", {}) as Dictionary).duplicate()
	if current_level >= 0 and current_level < costs.size() and typeof(costs[current_level]) == TYPE_DICTIONARY:
		return ((costs[current_level] as Dictionary).get("materials", {}) as Dictionary).duplicate()
	return {}


# ---- T-040 Stage 3: Enemies, Cinnabar Vault Isolation, Affixes, Corruption, Bounties, Ferry Trial, Skill Runes ----

func _load_enemies() -> void:
	_enemies_doc = _read_json("res://data/enemies.json")
	_enemies_by_id.clear()
	_enemy_order.clear()
	for entry in _enemies_doc.get("enemies", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = entry as Dictionary
		var eid: String = str(d.get("id", ""))
		if not eid.is_empty():
			_enemies_by_id[eid] = d
			_enemy_order.append(eid)


func get_enemy_def(enemy_def_id: String) -> Dictionary:
	if _enemies_by_id.has(enemy_def_id):
		return (_enemies_by_id[enemy_def_id] as Dictionary).duplicate(true)
	return {}


func get_all_enemy_defs(chapter_id: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eid in _enemy_order:
		var d: Dictionary = _enemies_by_id[eid] as Dictionary
		if not chapter_id.is_empty() and str(d.get("chapter_id", "")) != chapter_id:
			continue
		out.append(d.duplicate(true))
	return out


func get_ch1_new_mob_ids() -> Array[String]:
	var out: Array[String] = []
	for eid in _enemy_order:
		var d: Dictionary = _enemies_by_id[eid] as Dictionary
		if str(d.get("chapter_id", "")) == "ch1" and not bool(d.get("is_elite", false)):
			out.append(eid)
	return out


func get_ch1_hidden_elite_ids() -> Array[String]:
	var out: Array[String] = []
	for eid in _enemy_order:
		var d: Dictionary = _enemies_by_id[eid] as Dictionary
		if str(d.get("chapter_id", "")) == "ch1" and bool(d.get("is_elite", false)):
			out.append(eid)
	return out


func get_cinnabar_vault_items(chapter_id: String = "ch1") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for iid in _item_order:
		var item: Dictionary = _items_by_id[iid] as Dictionary
		if str(item.get("category", "")) != "equipment":
			continue
		if not chapter_id.is_empty() and str(item.get("chapter_id", "")) != chapter_id:
			continue
		if bool(item.get("cinnabar_vault_only", false)):
			out.append(item)
	return out


func is_cinnabar_vault_only(item_id: String) -> bool:
	var item: Dictionary = get_item(item_id)
	return bool(item.get("cinnabar_vault_only", false))


func _load_affixes_ch1() -> void:
	_affixes_ch1_doc = _read_json("res://data/affixes_ch1.json")
	_affixes_ch1_list.clear()
	for entry in _affixes_ch1_doc.get("affixes", []):
		if typeof(entry) == TYPE_DICTIONARY:
			_affixes_ch1_list.append(entry as Dictionary)


func get_ch1_affix_pool(corruption_level: int = 0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var src: Array[Dictionary] = _affixes_ch1_list if not _affixes_ch1_list.is_empty() else _affix_pool
	for a in src:
		var req_lv: int = int(a.get("min_corruption_level", 0))
		if corruption_level >= req_lv:
			out.append(a.duplicate(true))
	return out


func get_epitaph_affix_pool(corruption_level: int = 2) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for a in _affixes_ch1_list:
		if bool(a.get("is_epitaph_affix", false)) and corruption_level >= int(a.get("min_corruption_level", 2)):
			out.append(a.duplicate(true))
	return out


func get_affix_lock_extra_cost() -> int:
	return maxi(1, int(_affixes_ch1_doc.get("lock_extra_cost", 2)))


func _load_corruption_tiers() -> void:
	_corruption_doc = _read_json("res://data/corruption_tiers.json")
	_corruption_tiers.clear()
	for entry in _corruption_doc.get("tiers", []):
		if typeof(entry) == TYPE_DICTIONARY:
			_corruption_tiers.append(entry as Dictionary)


func get_corruption_tiers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in _corruption_tiers:
		out.append(t.duplicate(true))
	return out


func get_corruption_tier(level: int) -> Dictionary:
	var lv: int = clampi(level, 0, maxi(0, _corruption_tiers.size() - 1))
	for t in _corruption_tiers:
		if int(t.get("level", -1)) == lv:
			return t.duplicate(true)
	if not _corruption_tiers.is_empty():
		return _corruption_tiers[0].duplicate(true)
	return {
		"level": 0, "name": "清明", "hud_badge": "", "enemy_hp_mult": 1.0,
		"enemy_atk_mult": 1.0, "drop_rate_bonus": 0.0, "high_tier_weight_mult": 1.0,
		"unlock_epitaph_affixes": false, "gourd_heal_mult": 1.0, "gourd_ink_restore": 0.0,
	}


func _load_bounties_ch1() -> void:
	_bounties_doc = _read_json("res://data/bounties_ch1.json")
	_bounties_list.clear()
	_bounties_by_id.clear()
	for entry in _bounties_doc.get("bounties", []):
		if typeof(entry) == TYPE_DICTIONARY:
			var d: Dictionary = entry as Dictionary
			var bid: String = str(d.get("id", ""))
			if not bid.is_empty():
				_bounties_list.append(d)
				_bounties_by_id[bid] = d


func get_ch1_bounties() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _bounties_list:
		out.append(b.duplicate(true))
	return out


func get_bounty_def(bounty_id: String) -> Dictionary:
	if _bounties_by_id.has(bounty_id):
		return (_bounties_by_id[bounty_id] as Dictionary).duplicate(true)
	return {}


func _load_ferry_trial() -> void:
	_ferry_trial_doc = _read_json("res://data/ferry_trial.json")


func get_ferry_trial_def() -> Dictionary:
	return _ferry_trial_doc.duplicate(true)


func get_key_shard_recipe() -> Dictionary:
	var rec: Variant = _ferry_trial_doc.get("shard_craft_recipe", {})
	if typeof(rec) == TYPE_DICTIONARY:
		return (rec as Dictionary).duplicate(true)
	return {"id": "craft_key_seal_from_shards", "from_item": "key_seal_shard", "from_count": 3, "to_item": "key_seal", "to_count": 1, "label": "3 赤印钥碎片 → 1 赤印钥"}


func _load_skill_runes() -> void:
	_skill_runes_doc = _read_json("res://data/skill_runes.json")
	_skill_runes_list.clear()
	_skill_runes_by_id.clear()
	for entry in _skill_runes_doc.get("runes", []):
		if typeof(entry) == TYPE_DICTIONARY:
			var d: Dictionary = entry as Dictionary
			var rid: String = str(d.get("id", ""))
			if not rid.is_empty():
				_skill_runes_list.append(d)
				_skill_runes_by_id[rid] = d


func get_skill_runes_doc() -> Dictionary:
	return _skill_runes_doc.duplicate(true)


func get_all_skill_runes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in _skill_runes_list:
		out.append(r.duplicate(true))
	return out


func get_skill_rune(rune_id: String) -> Dictionary:
	if _skill_runes_by_id.has(rune_id):
		return (_skill_runes_by_id[rune_id] as Dictionary).duplicate(true)
	return {}


func get_yin_yang_resonances() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in _skill_runes_doc.get("resonances", []):
		if typeof(r) == TYPE_DICTIONARY:
			out.append((r as Dictionary).duplicate(true))
	return out


func get_branch_polarity(branch_id: String) -> Dictionary:
	var bp: Dictionary = _skill_runes_doc.get("branch_polarity", {}) as Dictionary
	var entry: Variant = bp.get(branch_id, {"yin": 0, "yang": 0})
	if typeof(entry) == TYPE_DICTIONARY:
		return (entry as Dictionary).duplicate(true)
	return {"yin": 0, "yang": 0}
