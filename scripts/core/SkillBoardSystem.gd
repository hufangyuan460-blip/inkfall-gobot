extends Node
## 《墨劫》五墨灵盘系统（Autoload）：
## - 校验前置节点与对应分支墨能、点亮节点；
## - 支持 3:1 跨色墨能兑换（任意 3 点其他墨能兑换 1 点目标墨能）；
## - 实时汇总属性加成、核心机制（二段跳/空中冲刺/拾取磁吸/饰品槽+1/处决阈值）、技能与图纸到 GameState。

signal node_unlocked(node_id: String)
signal energy_exchanged(spent_map: Dictionary, to_branch: String, gained: int)
signal board_changed()

var unlocked_nodes: Dictionary = {}


func reset() -> void:
	unlocked_nodes.clear()
	board_changed.emit()


func is_node_unlocked(node_id: String) -> bool:
	return bool(unlocked_nodes.get(node_id, false))


func get_unlocked_node_ids() -> Array[String]:
	var out: Array[String] = []
	for k in unlocked_nodes.keys():
		if bool(unlocked_nodes[k]):
			out.append(str(k))
	return out


func can_unlock_node(node_id: String) -> Dictionary:
	var nd: Dictionary = DataLoader.get_skill_node(node_id)
	if nd.is_empty():
		return {"ok": false, "reason": "节点不存在"}
	if is_node_unlocked(node_id):
		return {"ok": false, "reason": "已点亮"}

	var requires: Array = nd.get("requires", []) as Array
	for req in requires:
		var req_id: String = str(req)
		if not is_node_unlocked(req_id):
			var req_def: Dictionary = DataLoader.get_skill_node(req_id)
			var req_name: String = str(req_def.get("name", req_id))
			return {"ok": false, "reason": "需先点亮「%s」" % req_name}

	var branch: String = str(nd.get("branch", ""))
	var cost: int = maxi(0, int(nd.get("cost_energy", 1)))
	var owned: int = GameState.get_ink_energy(branch)
	if owned < cost:
		var br_def: Dictionary = DataLoader.get_skill_branch(branch)
		var br_name: String = str(br_def.get("short_name", branch))
		return {"ok": false, "reason": "%s墨能不足（需 %d，现有 %d）" % [br_name, cost, owned]}

	return {"ok": true, "reason": "可点亮"}


func unlock_node(node_id: String) -> bool:
	var check: Dictionary = can_unlock_node(node_id)
	if not bool(check.get("ok", false)):
		return false

	var nd: Dictionary = DataLoader.get_skill_node(node_id)
	var branch: String = str(nd.get("branch", ""))
	var cost: int = maxi(0, int(nd.get("cost_energy", 1)))
	if not GameState.spend_ink_energy(branch, cost):
		return false

	unlocked_nodes[node_id] = true

	var effects: Dictionary = nd.get("effects", {}) as Dictionary
	var bp_id: String = str(effects.get("unlock_blueprint", ""))
	if not bp_id.is_empty():
		var inv: Node = get_node_or_null("/root/InventorySystem")
		if inv != null:
			inv.call("add_item", bp_id, 1, true)

	GameState.recalculate_player_stats()
	GameState.save_game()
	node_unlocked.emit(node_id)
	board_changed.emit()

	var st: Node = get_node_or_null("/root/StoryToast")
	if st != null:
		st.call("show_notice", "灵盘点亮「%s」· %s" % [str(nd.get("name", node_id)), str(nd.get("description", ""))])
	return true


func get_available_other_energy(to_branch: String) -> int:
	var total: int = 0
	for br in GameState.INK_BRANCH_IDS:
		if br == to_branch:
			continue
		total += GameState.get_ink_energy(br)
	return total


func can_exchange_energy(to_branch: String, from_sources: Dictionary = {}) -> Dictionary:
	if not GameState.INK_BRANCH_IDS.has(to_branch):
		return {"ok": false, "reason": "无效目标墨能"}
	var rule: Dictionary = DataLoader.get_skill_exchange_rule()
	var cost_need: int = maxi(1, int(rule.get("cost_other_energy", 3)))

	if from_sources.is_empty():
		var avail: int = get_available_other_energy(to_branch)
		if avail < cost_need:
			return {"ok": false, "reason": "其余墨能不足 %d 点（当前 %d）" % [cost_need, avail]}
		return {"ok": true, "reason": "可兑换"}

	var sum: int = 0
	for k in from_sources.keys():
		var br: String = str(k)
		var amt: int = int(from_sources[k])
		if amt <= 0:
			continue
		if br == to_branch or not GameState.INK_BRANCH_IDS.has(br):
			return {"ok": false, "reason": "只能消耗其他分支墨能"}
		if GameState.get_ink_energy(br) < amt:
			return {"ok": false, "reason": "墨能余额不足"}
		sum += amt
	if sum != cost_need:
		return {"ok": false, "reason": "需恰好投入 %d 点其他墨能" % cost_need}
	return {"ok": true, "reason": "可兑换"}


func exchange_energy(to_branch: String, from_sources: Dictionary = {}) -> bool:
	var check: Dictionary = can_exchange_energy(to_branch, from_sources)
	if not bool(check.get("ok", false)):
		return false

	var rule: Dictionary = DataLoader.get_skill_exchange_rule()
	var cost_need: int = maxi(1, int(rule.get("cost_other_energy", 3)))
	var gain_amt: int = maxi(1, int(rule.get("gain_target_energy", 1)))

	var spent_map: Dictionary = {}
	if from_sources.is_empty():
		# 自动从余额最多的其他分支各扣除，凑齐 cost_need 点
		var remaining: int = cost_need
		var candidates: Array[String] = []
		for br in GameState.INK_BRANCH_IDS:
			if br != to_branch and GameState.get_ink_energy(br) > 0:
				candidates.append(br)
		candidates.sort_custom(func(a: String, b: String) -> bool:
			return GameState.get_ink_energy(a) > GameState.get_ink_energy(b)
		)
		while remaining > 0 and not candidates.is_empty():
			var progressed: bool = false
			for br in candidates:
				if remaining <= 0:
					break
				if GameState.get_ink_energy(br) > int(spent_map.get(br, 0)):
					spent_map[br] = int(spent_map.get(br, 0)) + 1
					remaining -= 1
					progressed = true
			if not progressed:
				break
		if remaining > 0:
			return false
	else:
		spent_map = from_sources.duplicate()

	for br in spent_map.keys():
		var amt: int = int(spent_map[br])
		if amt > 0:
			GameState.spend_ink_energy(str(br), amt)

	GameState.add_ink_energy(to_branch, gain_amt)
	GameState.save_game()
	energy_exchanged.emit(spent_map, to_branch, gain_amt)
	board_changed.emit()
	return true


func get_yin_yang_state() -> Dictionary:
	var yin: int = 0
	var yang: int = 0
	for nid in unlocked_nodes.keys():
		if not bool(unlocked_nodes[nid]):
			continue
		var nd: Dictionary = DataLoader.get_skill_node(str(nid))
		if nd.is_empty():
			continue
		var pol: Dictionary = DataLoader.get_branch_polarity(str(nd.get("branch", "")))
		yin += int(pol.get("yin", 0))
		yang += int(pol.get("yang", 0))
	for r_id_v in GameState.equipped_skill_runes.values():
		var rdef: Dictionary = DataLoader.get_skill_rune(str(r_id_v))
		if rdef.is_empty():
			continue
		var p_val: int = maxi(1, int(rdef.get("polarity_value", 2)))
		var p_kind: String = str(rdef.get("polarity", ""))
		if p_kind == "yin":
			yin += p_val
		elif p_kind == "yang":
			yang += p_val
	var active_resonances: Array[Dictionary] = []
	var res_stats: Dictionary = {
		"max_hp": 0, "max_hp_pct": 0.0, "attack": 0, "attack_pct": 0.0,
		"defense": 0, "crit_chance": 0.0, "crit_damage": 0.0,
		"cooldown_reduction": 0.0, "parry_poise_bonus": 0.0,
		"execute_dmg_bonus": 0.0, "skill_dmg_bonus": 0.0,
	}
	for res_def in DataLoader.get_yin_yang_resonances():
		var cond: String = str(res_def.get("condition", ""))
		var matched: bool = false
		if cond == "yin_dominant":
			matched = yin >= int(res_def.get("min_yin", 4)) and (yin - yang) >= int(res_def.get("min_diff", 2))
		elif cond == "yang_dominant":
			matched = yang >= int(res_def.get("min_yang", 4)) and (yang - yin) >= int(res_def.get("min_diff", 2))
		elif cond == "balanced":
			matched = yin >= int(res_def.get("min_yin", 3)) and yang >= int(res_def.get("min_yang", 3)) and absi(yin - yang) <= int(res_def.get("max_diff", 2))
		if matched:
			active_resonances.append(res_def)
			var eff: Dictionary = res_def.get("effects", {}) as Dictionary
			for k in eff.keys():
				if k in ["max_hp", "attack", "defense"]:
					res_stats[k] = int(res_stats.get(k, 0)) + int(eff[k])
				else:
					res_stats[k] = float(res_stats.get(k, 0.0)) + float(eff[k])
	return {
		"yin": yin,
		"yang": yang,
		"active_resonances": active_resonances,
		"resonance_stats": res_stats,
	}


func get_aggregated_bonuses() -> Dictionary:
	var stats: Dictionary = {
		"max_hp": 0,
		"max_hp_pct": 0.0,
		"attack": 0,
		"attack_pct": 0.0,
		"defense": 0,
		"crit_chance": 0.0,
		"crit_damage": 0.0,
		"attack_speed": 0.0,
		"move_speed": 0.0,
		"drop_rate": 0.0,
		"cooldown_reduction": 0.0,
		"execute_threshold": 0.0,
	}
	var mechanics: Array[String] = []
	var skills: Array[String] = []
	var blueprints: Array[String] = []
	var trinket_slots_bonus: int = 0
	var mind_capacity_bonus: int = 0
	var gourd_max_bonus: int = 0

	for nid in unlocked_nodes.keys():
		if not bool(unlocked_nodes[nid]):
			continue
		var nd: Dictionary = DataLoader.get_skill_node(str(nid))
		if nd.is_empty():
			continue
		var eff: Dictionary = nd.get("effects", {}) as Dictionary
		stats["max_hp"] = int(stats["max_hp"]) + int(eff.get("max_hp", 0))
		stats["attack"] = int(stats["attack"]) + int(eff.get("attack", 0))
		stats["defense"] = int(stats["defense"]) + int(eff.get("defense", 0))
		stats["crit_chance"] = float(stats["crit_chance"]) + float(eff.get("crit_chance", 0.0))
		stats["crit_damage"] = float(stats["crit_damage"]) + float(eff.get("crit_damage", 0.0))
		stats["attack_speed"] = float(stats["attack_speed"]) + float(eff.get("attack_speed", 0.0))
		stats["move_speed"] = float(stats["move_speed"]) + float(eff.get("move_speed", 0.0))
		stats["drop_rate"] = float(stats["drop_rate"]) + float(eff.get("drop_rate", 0.0))
		stats["execute_threshold"] = float(stats["execute_threshold"]) + float(eff.get("execute_threshold", 0.0))
		trinket_slots_bonus += int(eff.get("trinket_slots", 0))
		mind_capacity_bonus += int(eff.get("mind_capacity", 0))
		gourd_max_bonus += int(eff.get("gourd_max_charges", 0))

		var mech: String = str(eff.get("unlock_mechanic", ""))
		if not mech.is_empty() and not mechanics.has(mech):
			mechanics.append(mech)
		var sk: String = str(eff.get("unlock_skill", ""))
		if not sk.is_empty() and not skills.has(sk):
			skills.append(sk)
		var bp: String = str(eff.get("unlock_blueprint", ""))
		if not bp.is_empty() and not blueprints.has(bp):
			blueprints.append(bp)

	# T-040 阶段 3：阴阳墨盘双极共鸣实时加成
	var yy: Dictionary = get_yin_yang_state()
	var rstats: Dictionary = yy.get("resonance_stats", {}) as Dictionary
	stats["max_hp"] = int(stats["max_hp"]) + int(rstats.get("max_hp", 0))
	stats["max_hp_pct"] = float(stats["max_hp_pct"]) + float(rstats.get("max_hp_pct", 0.0))
	stats["attack"] = int(stats["attack"]) + int(rstats.get("attack", 0))
	stats["attack_pct"] = float(stats["attack_pct"]) + float(rstats.get("attack_pct", 0.0))
	stats["defense"] = int(stats["defense"]) + int(rstats.get("defense", 0))
	stats["crit_chance"] = float(stats["crit_chance"]) + float(rstats.get("crit_chance", 0.0))
	stats["crit_damage"] = float(stats["crit_damage"]) + float(rstats.get("crit_damage", 0.0))
	stats["cooldown_reduction"] = float(stats["cooldown_reduction"]) + float(rstats.get("cooldown_reduction", 0.0))

	return {
		"stats": stats,
		"mechanics": mechanics,
		"skills": skills,
		"blueprints": blueprints,
		"trinket_slots_bonus": trinket_slots_bonus,
		"mind_capacity_bonus": mind_capacity_bonus,
		"gourd_max_bonus": gourd_max_bonus,
		"yin_yang": yy,
	}


func serialize() -> Dictionary:
	return {
		"unlocked_nodes": get_unlocked_node_ids(),
	}


func deserialize(data: Dictionary) -> void:
	unlocked_nodes.clear()
	var arr: Array = data.get("unlocked_nodes", []) as Array
	for entry in arr:
		var nid: String = str(entry)
		if not DataLoader.get_skill_node(nid).is_empty():
			unlocked_nodes[nid] = true
	board_changed.emit()
