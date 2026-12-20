extends Node
## 《墨劫》装备精通与神识被动系统（Autoload）：
## - 战斗命中/击杀为当前穿戴的所有装备增加熟练度（0 → mastery_max）；
## - 满级后打上「已精通」朱砂印记、触发前任主人遗言 epitaph 弹窗，并永久解锁对应被动技能；
## - 支持在「神识容量」上限内自由装配/卸下被动，预留 2 套神识预设随时切换。

signal mastery_progressed(item_id: String, current: int, max_val: int)
signal item_mastered(item_id: String, passive_id: String, epitaph: String)
signal passives_changed()

var mastery_progress: Dictionary = {} # item_id -> int
var mastered_items: Dictionary = {} # item_id -> true
var unlocked_passives: Dictionary = {} # passive_id -> true
var active_preset_index: int = 0
var passive_presets: Array = [[], []]


func _ready() -> void:
	_ensure_presets()


func _ensure_presets() -> void:
	var count: int = maxi(2, DataLoader.get_passive_preset_count())
	while passive_presets.size() < count:
		passive_presets.append([])
	active_preset_index = clampi(active_preset_index, 0, passive_presets.size() - 1)


func reset() -> void:
	mastery_progress.clear()
	mastered_items.clear()
	unlocked_passives.clear()
	active_preset_index = 0
	passive_presets.clear()
	_ensure_presets()
	passives_changed.emit()


func get_mastery_max(item_id: String) -> int:
	var def: Dictionary = DataLoader.get_item(item_id)
	return maxi(1, int(def.get("mastery_max", 100)))


func get_mastery_progress(item_id: String) -> int:
	return int(mastery_progress.get(item_id, 0))


func get_mastery_ratio(item_id: String) -> float:
	if is_item_mastered(item_id):
		return 1.0
	return clampf(float(get_mastery_progress(item_id)) / float(get_mastery_max(item_id)), 0.0, 1.0)


func is_item_mastered(item_id: String) -> bool:
	return bool(mastered_items.get(item_id, false))


func add_mastery_to_equipped(amount: int) -> Array[String]:
	var newly_mastered: Array[String] = []
	if amount <= 0:
		return newly_mastered
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return newly_mastered
	var ids: Array = inv.call("get_equipped_item_ids") as Array
	for id_v in ids:
		var iid: String = str(id_v)
		if add_mastery(iid, amount):
			newly_mastered.append(iid)
	return newly_mastered


func add_mastery(item_id: String, amount: int) -> bool:
	if item_id.is_empty() or amount <= 0:
		return false
	var def: Dictionary = DataLoader.get_item(item_id)
	if def.is_empty() or str(def.get("category", "")) != "equipment":
		return false
	var mx: int = get_mastery_max(item_id)
	var already_mastered: bool = is_item_mastered(item_id)
	var cur: int = mini(mx, get_mastery_progress(item_id) + amount)
	mastery_progress[item_id] = cur
	mastery_progressed.emit(item_id, cur, mx)

	if not already_mastered and cur >= mx:
		mastered_items[item_id] = true
		var passive_id: String = str(def.get("mastery_passive_id", ""))
		var epitaph: String = str(def.get("epitaph", ""))
		if not passive_id.is_empty():
			unlocked_passives[passive_id] = true
		item_mastered.emit(item_id, passive_id, epitaph)
		passives_changed.emit()

		var st: Node = get_node_or_null("/root/StoryToast")
		if st != null:
			var pas_def: Dictionary = DataLoader.get_passive(passive_id)
			var pas_name: String = str(pas_def.get("name", passive_id))
			st.call("show_epitaph", str(def.get("name", item_id)), epitaph, pas_name)
		GameState.save_game()
		return true
	return false


func is_passive_unlocked(passive_id: String) -> bool:
	return bool(unlocked_passives.get(passive_id, false))


func get_unlocked_passive_ids() -> Array[String]:
	var out: Array[String] = []
	for pid in unlocked_passives.keys():
		if bool(unlocked_passives[pid]):
			out.append(str(pid))
	out.sort()
	return out


func get_mind_capacity() -> int:
	return maxi(1, int(GameState.computed_stats.get("mind_capacity", DataLoader.get_default_mind_capacity())))


func get_preset_passives(preset_idx: int = -1) -> Array[String]:
	_ensure_presets()
	var idx: int = active_preset_index if preset_idx < 0 else clampi(preset_idx, 0, passive_presets.size() - 1)
	var out: Array[String] = []
	for p in (passive_presets[idx] as Array):
		out.append(str(p))
	return out


func get_active_passives() -> Array[String]:
	return get_preset_passives(active_preset_index)


func get_used_mind_cost(preset_idx: int = -1) -> int:
	var used: int = 0
	for pid in get_preset_passives(preset_idx):
		var pas: Dictionary = DataLoader.get_passive(pid)
		used += maxi(0, int(pas.get("mind_cost", 1)))
	return used


func is_passive_equipped(passive_id: String, preset_idx: int = -1) -> bool:
	return get_preset_passives(preset_idx).has(passive_id)


func equip_passive(passive_id: String, preset_idx: int = -1) -> Dictionary:
	_ensure_presets()
	var idx: int = active_preset_index if preset_idx < 0 else clampi(preset_idx, 0, passive_presets.size() - 1)
	if not is_passive_unlocked(passive_id):
		return {"ok": false, "reason": "尚未精通解锁此被动"}
	var pas: Dictionary = DataLoader.get_passive(passive_id)
	if pas.is_empty():
		return {"ok": false, "reason": "被动配置不存在"}
	var arr: Array = passive_presets[idx] as Array
	if arr.has(passive_id):
		return {"ok": false, "reason": "已在当前预设中装配"}
	var cost: int = maxi(0, int(pas.get("mind_cost", 1)))
	var used: int = get_used_mind_cost(idx)
	var cap: int = get_mind_capacity()
	if used + cost > cap:
		return {"ok": false, "reason": "神识容量不足（需 %d，剩余 %d/%d）" % [cost, cap - used, cap]}

	arr.append(passive_id)
	GameState.recalculate_player_stats()
	GameState.save_game()
	passives_changed.emit()
	return {"ok": true, "reason": "已装配"}


func unequip_passive(passive_id: String, preset_idx: int = -1) -> bool:
	_ensure_presets()
	var idx: int = active_preset_index if preset_idx < 0 else clampi(preset_idx, 0, passive_presets.size() - 1)
	var arr: Array = passive_presets[idx] as Array
	if not arr.has(passive_id):
		return false
	arr.erase(passive_id)
	GameState.recalculate_player_stats()
	GameState.save_game()
	passives_changed.emit()
	return true


func switch_preset(preset_idx: int) -> bool:
	_ensure_presets()
	if preset_idx < 0 or preset_idx >= passive_presets.size():
		return false
	active_preset_index = preset_idx
	GameState.recalculate_player_stats()
	GameState.save_game()
	passives_changed.emit()
	return true


func get_aggregated_passive_stats() -> Dictionary:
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
	for pid in get_active_passives():
		var pas: Dictionary = DataLoader.get_passive(pid)
		if pas.is_empty():
			continue
		var eff: Dictionary = pas.get("effects", {}) as Dictionary
		totals["max_hp"] = int(totals["max_hp"]) + int(eff.get("max_hp", 0))
		totals["max_hp_pct"] = float(totals["max_hp_pct"]) + float(eff.get("max_hp_pct", 0.0))
		totals["attack"] = int(totals["attack"]) + int(eff.get("attack", 0))
		totals["attack_pct"] = float(totals["attack_pct"]) + float(eff.get("attack_pct", 0.0))
		totals["defense"] = int(totals["defense"]) + int(eff.get("defense", 0))
		totals["crit_chance"] = float(totals["crit_chance"]) + float(eff.get("crit_chance", 0.0))
		totals["crit_damage"] = float(totals["crit_damage"]) + float(eff.get("crit_damage", 0.0))
		totals["heavy_bonus_dmg"] = float(totals["heavy_bonus_dmg"]) + float(eff.get("heavy_bonus_dmg", 0.0))
		totals["dash_crit_bonus"] = float(totals["dash_crit_bonus"]) + float(eff.get("dash_crit_bonus", 0.0))
		totals["attack_speed"] = float(totals["attack_speed"]) + float(eff.get("attack_speed", 0.0))
		totals["move_speed"] = float(totals["move_speed"]) + float(eff.get("move_speed", 0.0))
		totals["drop_rate"] = float(totals["drop_rate"]) + float(eff.get("drop_rate", 0.0))
		totals["cooldown_reduction"] = float(totals["cooldown_reduction"]) + float(eff.get("cooldown_reduction", 0.0))
		totals["execute_threshold"] = float(totals["execute_threshold"]) + float(eff.get("execute_threshold", 0.0))
	return totals


func serialize() -> Dictionary:
	_ensure_presets()
	var serialized_presets: Array = []
	for p in passive_presets:
		serialized_presets.append((p as Array).duplicate())
	return {
		"mastery_progress": mastery_progress.duplicate(true),
		"mastered_items": mastered_items.duplicate(true),
		"unlocked_passives": unlocked_passives.duplicate(true),
		"active_preset_index": active_preset_index,
		"passive_presets": serialized_presets,
	}


func deserialize(data: Dictionary) -> void:
	mastery_progress.clear()
	mastered_items.clear()
	unlocked_passives.clear()

	var mp: Variant = data.get("mastery_progress", {})
	if typeof(mp) == TYPE_DICTIONARY:
		for k in (mp as Dictionary).keys():
			mastery_progress[str(k)] = maxi(0, int((mp as Dictionary)[k]))

	var mi: Variant = data.get("mastered_items", {})
	if typeof(mi) == TYPE_DICTIONARY:
		for k in (mi as Dictionary).keys():
			if bool((mi as Dictionary)[k]):
				mastered_items[str(k)] = true

	var up: Variant = data.get("unlocked_passives", {})
	if typeof(up) == TYPE_DICTIONARY:
		for k in (up as Dictionary).keys():
			if bool((up as Dictionary)[k]):
				unlocked_passives[str(k)] = true

	passive_presets.clear()
	var pp: Variant = data.get("passive_presets", [])
	if typeof(pp) == TYPE_ARRAY:
		for arr_v in (pp as Array):
			var clean: Array = []
			if typeof(arr_v) == TYPE_ARRAY:
				for pid_v in (arr_v as Array):
					var pid: String = str(pid_v)
					if unlocked_passives.has(pid) and not clean.has(pid):
						clean.append(pid)
			passive_presets.append(clean)
	_ensure_presets()
	active_preset_index = clampi(int(data.get("active_preset_index", 0)), 0, passive_presets.size() - 1)
	passives_changed.emit()
