extends Node
## 《墨劫》图谱锻造与词条洗练系统（Autoload，100% 数据驱动 recipes.json）：
## - 依据章节 affix_pool 与稀有度规则为灵品/玄品/绝品装备随机生成不重复副词条；
## - 支持在引魂灯「器炉锻造」消耗图谱 + 残墨晶/章节素材锻造高阶装备；
## - 支持消耗残墨晶对已有装备进行词条洗练，打通「刷怪→分解凡品→残墨晶→锻造/洗练」完整刷子闭环。

signal item_forged(recipe_id: String, uid: String, item_id: String)
signal item_reforged(uid: String, new_affixes: Array)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func roll_affixes_for_item(item_id: String, chapter_id: String = "") -> Array:
	var def: Dictionary = DataLoader.get_item(item_id)
	if def.is_empty() or str(def.get("category", "")) != "equipment":
		return []
	var rarity: String = str(def.get("rarity", "common"))
	var rules: Dictionary = DataLoader.get_affix_rules()
	var counts: Dictionary = rules.get("count_by_rarity", {}) as Dictionary
	var need: int = maxi(0, int(counts.get(rarity, 0)))
	if need <= 0:
		return []

	var ch: String = chapter_id if not chapter_id.is_empty() else str(def.get("chapter_id", GameState.current_chapter_id))
	var pool: Array[Dictionary] = DataLoader.get_affix_pool(ch)
	if pool.is_empty():
		pool = DataLoader.get_affix_pool("ch1")
	if pool.is_empty():
		return []

	var remaining: Array[Dictionary] = pool.duplicate()
	var rolled: Array = []
	for _i in range(mini(need, remaining.size())):
		var total_w: float = 0.0
		for a in remaining:
			total_w += maxf(1.0, float(a.get("weight", 10.0)))
		var pick: float = _rng.randf() * total_w
		var acc: float = 0.0
		var chosen_idx: int = 0
		for idx in range(remaining.size()):
			acc += maxf(1.0, float(remaining[idx].get("weight", 10.0)))
			if pick <= acc:
				chosen_idx = idx
				break
		var chosen: Dictionary = remaining[chosen_idx]
		remaining.remove_at(chosen_idx)
		rolled.append({
			"id": str(chosen.get("id", "")),
			"name": str(chosen.get("name", "")),
			"stats": (chosen.get("stats", {}) as Dictionary).duplicate(true),
		})
	return rolled


func has_blueprint_unlocked(blueprint_id: String) -> bool:
	if blueprint_id.is_empty():
		return true
	if GameState.unlocked_blueprints.has(blueprint_id):
		return true
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null and int(inv.call("get_stack_count", blueprint_id)) > 0:
		return true
	return false


func can_forge(recipe_id: String) -> Dictionary:
	var rec: Dictionary = DataLoader.get_forge_recipe(recipe_id)
	if rec.is_empty():
		return {"ok": false, "reason": "配方不存在"}
	var bp_id: String = str(rec.get("requires_blueprint", ""))
	if not has_blueprint_unlocked(bp_id):
		var bp_def: Dictionary = DataLoader.get_item(bp_id)
		return {"ok": false, "reason": "需先在五墨灵盘解锁「%s」" % str(bp_def.get("name", bp_id))}

	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return {"ok": false, "reason": "行囊未就绪"}
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	for mid in mats.keys():
		var need: int = maxi(1, int(mats[mid]))
		var owned: int = int(inv.call("get_stack_count", str(mid)))
		if owned < need:
			var mdef: Dictionary = DataLoader.get_item(str(mid))
			return {"ok": false, "reason": "%s不足（需 %d，现有 %d）" % [str(mdef.get("name", mid)), need, owned]}
	return {"ok": true, "reason": "可锻造", "recipe": rec}


func forge_recipe(recipe_id: String) -> Dictionary:
	var check: Dictionary = can_forge(recipe_id)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "无法锻造"))}
	var rec: Dictionary = check.get("recipe", {}) as Dictionary
	var inv: Node = get_node_or_null("/root/InventorySystem")
	var mats: Dictionary = rec.get("materials", {}) as Dictionary
	for mid in mats.keys():
		if not bool(inv.call("remove_stack_item", str(mid), int(mats[mid]), true)):
			return {"ok": false, "reason": "材料扣除失败"}

	var result_item_id: String = str(rec.get("result_item_id", ""))
	var created: Array = inv.call("add_item", result_item_id, 1, true) as Array
	var uid: String = str(created[0]) if not created.is_empty() else ""
	GameState.save_game()

	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	var st: Node = get_node_or_null("/root/StoryToast")
	if st != null:
		var idef: Dictionary = DataLoader.get_item(result_item_id)
		st.call("show_lamp_tip", "器炉成器：锻出「%s」" % str(idef.get("name", result_item_id)))
	item_forged.emit(recipe_id, uid, result_item_id)
	return {"ok": true, "recipe_id": recipe_id, "uid": uid, "item_id": result_item_id}


func get_reforge_cost(uid: String) -> Dictionary:
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return {}
	var inst: Dictionary = inv.call("get_equipment_instance", uid) as Dictionary
	if inst.is_empty():
		return {}
	var def: Dictionary = DataLoader.get_item(str(inst.get("item_id", "")))
	var rarity: String = str(def.get("rarity", "common"))
	var rules: Dictionary = DataLoader.get_affix_rules()
	var mat_id: String = str(rules.get("reforge_material_id", "ink_crystal"))
	var cost_map: Dictionary = rules.get("reforge_cost_by_rarity", {}) as Dictionary
	var cost: int = maxi(1, int(cost_map.get(rarity, 2)))
	var affix_cnt: int = int((rules.get("count_by_rarity", {}) as Dictionary).get(rarity, 0))
	return {
		"material_id": mat_id,
		"cost": cost,
		"affix_count": affix_cnt,
	}


func can_reforge(uid: String) -> Dictionary:
	var info: Dictionary = get_reforge_cost(uid)
	if info.is_empty():
		return {"ok": false, "reason": "装备不存在"}
	if int(info.get("affix_count", 0)) <= 0:
		return {"ok": false, "reason": "凡品装备无副词条可洗练"}
	var inv: Node = get_node_or_null("/root/InventorySystem")
	var mat_id: String = str(info.get("material_id", "ink_crystal"))
	var cost: int = int(info.get("cost", 2))
	var owned: int = int(inv.call("get_stack_count", mat_id))
	if owned < cost:
		var mdef: Dictionary = DataLoader.get_item(mat_id)
		return {"ok": false, "reason": "%s不足（需 %d，现有 %d）" % [str(mdef.get("name", mat_id)), cost, owned]}
	return {"ok": true, "reason": "可洗练", "cost_info": info}


func reforge_equipment(uid: String) -> Dictionary:
	var check: Dictionary = can_reforge(uid)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "无法洗练"))}
	var info: Dictionary = check.get("cost_info", {}) as Dictionary
	var inv: Node = get_node_or_null("/root/InventorySystem")
	var mat_id: String = str(info.get("material_id", "ink_crystal"))
	var cost: int = int(info.get("cost", 2))
	if not bool(inv.call("remove_stack_item", mat_id, cost, true)):
		return {"ok": false, "reason": "材料扣除失败"}

	var inst: Dictionary = inv.call("get_equipment_instance", uid) as Dictionary
	var iid: String = str(inst.get("item_id", ""))
	var ch: String = str(inst.get("obtained_chapter", GameState.current_chapter_id))
	var prev_affixes: Array = inst.get("affixes", []) as Array
	var new_affixes: Array = roll_affixes_for_item(iid, ch)
	# 尽量避免洗出完全相同的词条组合（最多重试 4 次）
	for _retry in range(4):
		if JSON.stringify(new_affixes) != JSON.stringify(prev_affixes):
			break
		new_affixes = roll_affixes_for_item(iid, ch)

	inv.call("set_instance_affixes", uid, new_affixes)
	GameState.save_game()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.06)
	item_reforged.emit(uid, new_affixes)
	return {"ok": true, "uid": uid, "affixes": new_affixes}
