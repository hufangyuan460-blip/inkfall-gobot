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


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_load_rooms()
	_load_items()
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


# ---- Items ----

func get_item(item_id: String) -> Dictionary:
	if _items_by_id.has(item_id):
		return _items_by_id[item_id] as Dictionary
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
