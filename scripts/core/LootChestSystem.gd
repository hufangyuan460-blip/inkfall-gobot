extends Node
## 《墨劫》掉落、四阶宝箱开启与钥匙合炼系统（Autoload）：
## - 按 chapter_id 与 enemy_tier（common / elite / boss）读取 loot_tables.json 掉落五墨能、宝箱、钥匙与装备；
## - 开箱严格校验并消耗对应钥匙（素木匣←铁钥 / 苍青匣←青铜钥 / 琥珀匣←玄金钥 / 朱砂匣←赤印钥）；
## - 朱砂匣必出当前章节独一无二传说装备（优先未拥有）；
## - 提供 3:1 低阶钥匙合成高阶钥匙接口（数据驱动 chests_keys.json）。

signal enemy_loot_rolled(chapter_id: String, enemy_tier: String, bundle: Dictionary)
signal chest_opened(chest_id: String, reward: Dictionary)
signal chest_reward_show_requested(payload: Dictionary)
signal key_crafted(from_key_id: String, to_key_id: String)

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func _pick_weighted(weights: Dictionary) -> String:
	var total: float = 0.0
	for k in weights.keys():
		total += maxf(0.0, float(weights[k]))
	if total <= 0.0:
		return ""
	var roll: float = _rng.randf() * total
	var acc: float = 0.0
	for k in weights.keys():
		acc += maxf(0.0, float(weights[k]))
		if roll <= acc:
			return str(k)
	return str(weights.keys()[0])


func roll_enemy_loot(chapter_id: String, enemy_tier: String = "common", drop_rate_bonus: float = 0.0, guarantee_chest_and_key: bool = false) -> Dictionary:
	var ch: String = chapter_id if not chapter_id.is_empty() else GameState.current_chapter_id
	var table: Dictionary = DataLoader.get_loot_table(ch, enemy_tier)
	var energies: Dictionary = {}
	var chests: Array[String] = []
	var keys: Array[String] = []
	var items: Array[String] = []

	if not table.is_empty():
		var e_min: int = maxi(1, int(table.get("energy_count_min", 2)))
		var e_max: int = maxi(e_min, int(table.get("energy_count_max", 4)))
		var e_total: int = _rng.randi_range(e_min, e_max)
		var br_weights: Dictionary = table.get("energy_branch_weights", {}) as Dictionary
		for _i in range(e_total):
			var br: String = _pick_weighted(br_weights)
			if not br.is_empty():
				energies[br] = int(energies.get(br, 0)) + 1

		var debug_mode: String = GameState.debug_loot_mode if OS.is_debug_build() else "1x"
		var rate_mult: float = 5.0 if debug_mode == "5x" else 1.0
		var force_chest: bool = guarantee_chest_and_key or (debug_mode == "100_chest")
		var diff_drop_mult: float = GameState.get_difficulty_mult("drop_rate_mult", 1.0)
		var corr_bonus: float = GameState.get_corruption_drop_rate_bonus()
		var high_tier_mult: float = GameState.get_corruption_high_tier_weight_mult()

		var chest_chance: float = clampf((float(table.get("chest_drop_chance", 0.35)) + drop_rate_bonus + corr_bonus) * rate_mult * diff_drop_mult, 0.0, 1.0)
		if force_chest or _rng.randf() < chest_chance:
			var cw: Dictionary = (table.get("chest_weights", {}) as Dictionary).duplicate()
			if high_tier_mult > 1.0:
				for k_c in ["chest_cyan", "chest_amber"]:
					if cw.has(k_c):
						cw[k_c] = float(cw[k_c]) * high_tier_mult
			var cid: String = _pick_weighted(cw)
			if not cid.is_empty():
				chests.append(cid)

		var key_chance: float = clampf((float(table.get("key_drop_chance", 0.40)) + drop_rate_bonus + corr_bonus) * rate_mult * diff_drop_mult, 0.0, 1.0)
		if force_chest or _rng.randf() < key_chance:
			var kw: Dictionary = (table.get("key_weights", {}) as Dictionary).duplicate()
			if high_tier_mult > 1.0:
				for k_k in ["key_bronze", "key_gold"]:
					if kw.has(k_k):
						kw[k_k] = float(kw[k_k]) * high_tier_mult
			var kid: String = _pick_weighted(kw)
			if not kid.is_empty():
				keys.append(kid)

		var item_chance: float = clampf((float(table.get("item_drop_chance", 0.30)) + drop_rate_bonus + corr_bonus) * rate_mult * diff_drop_mult, 0.0, 1.0)
		if _rng.randf() < item_chance:
			var iw_clean: Dictionary = {}
			var raw_iw: Dictionary = table.get("item_weights", {}) as Dictionary
			for iid_k in raw_iw.keys():
				if not DataLoader.is_cinnabar_vault_only(str(iid_k)):
					iw_clean[iid_k] = raw_iw[iid_k]
			var iid: String = _pick_weighted(iw_clean)
			if not iid.is_empty():
				items.append(iid)

	var bundle: Dictionary = {
		"chapter_id": ch,
		"enemy_tier": enemy_tier,
		"energies": energies,
		"chests": chests,
		"keys": keys,
		"items": items,
	}
	enemy_loot_rolled.emit(ch, enemy_tier, bundle)
	return bundle


func grant_loot_bundle(bundle: Dictionary, grant_energies: bool = true, grant_items: bool = true) -> void:
	if grant_energies:
		var energies: Dictionary = bundle.get("energies", {}) as Dictionary
		for br in energies.keys():
			GameState.add_ink_energy(str(br), int(energies[br]))
	if grant_items:
		var inv: Node = get_node_or_null("/root/InventorySystem")
		if inv != null:
			for cid in (bundle.get("chests", []) as Array):
				inv.call("add_item", str(cid), 1, true)
			for kid in (bundle.get("keys", []) as Array):
				inv.call("add_item", str(kid), 1, true)
			for iid in (bundle.get("items", []) as Array):
				inv.call("add_item", str(iid), 1, true)
			GameState.save_game()


func can_open_chest(chest_id: String) -> Dictionary:
	var chest_def: Dictionary = DataLoader.get_chest_def(chest_id)
	if chest_def.is_empty():
		return {"ok": false, "reason": "无效宝箱类型", "required_key": ""}
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return {"ok": false, "reason": "行囊系统未就绪", "required_key": ""}
	var chest_cnt: int = int(inv.call("get_stack_count", chest_id))
	var req_key: String = str(chest_def.get("required_key", ""))
	if chest_cnt <= 0:
		return {"ok": false, "reason": "行囊中无此宝箱", "required_key": req_key}
	var key_cnt: int = int(inv.call("get_stack_count", req_key))
	if key_cnt <= 0:
		var key_def: Dictionary = DataLoader.get_key_def(req_key)
		var key_name: String = str(key_def.get("name", req_key))
		return {"ok": false, "reason": "缺少【%s】" % key_name, "required_key": req_key}
	return {"ok": true, "reason": "可开启", "required_key": req_key}


func open_chest(chest_id: String, chapter_id: String = "") -> Dictionary:
	var check: Dictionary = can_open_chest(chest_id)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "无法开启"))}

	var inv: Node = get_node_or_null("/root/InventorySystem")
	var chest_def: Dictionary = DataLoader.get_chest_def(chest_id)
	var req_key: String = str(chest_def.get("required_key", ""))
	var ch: String = chapter_id if not chapter_id.is_empty() else GameState.current_chapter_id

	# 严格扣除 1 宝箱 + 1 对应钥匙
	if not bool(inv.call("remove_stack_item", chest_id, 1, true)):
		return {"ok": false, "reason": "宝箱扣除失败"}
	if not bool(inv.call("remove_stack_item", req_key, 1, true)):
		inv.call("add_item", chest_id, 1, true)
		return {"ok": false, "reason": "钥匙扣除失败"}

	var chosen_item_id: String = ""
	if bool(chest_def.get("guaranteed_chapter_unique", false)):
		# T4 朱砂匣（赤印钥开启）专属绝世朱砂顶级池：严格与 T1~T3 匣 / Boss / 精英 / 悬赏池隔离
		var vault_pool: Array[Dictionary] = DataLoader.get_cinnabar_vault_items(ch)
		if vault_pool.is_empty():
			vault_pool = DataLoader.get_cinnabar_vault_items("ch1")
		var unowned_weapons: Array[Dictionary] = []
		var unowned_gear: Array[Dictionary] = []
		for u in vault_pool:
			var uid_str: String = str(u.get("id", ""))
			if not bool(inv.call("has_owned_item_id", uid_str)):
				if str(u.get("slot", "")) == "weapon":
					unowned_weapons.append(u)
				else:
					unowned_gear.append(u)
		var pool: Array[Dictionary] = unowned_weapons if not unowned_weapons.is_empty() else (unowned_gear if not unowned_gear.is_empty() else vault_pool)
		if not pool.is_empty():
			var pick_idx: int = _rng.randi_range(0, pool.size() - 1)
			chosen_item_id = str(pool[pick_idx].get("id", ""))
	else:
		var rarity_weights: Dictionary = chest_def.get("equipment_rarity_weights", {"common": 100}) as Dictionary
		var target_rarity: String = _pick_weighted(rarity_weights)
		var raw_candidates: Array[Dictionary] = DataLoader.get_equipment_items(ch, target_rarity)
		if raw_candidates.is_empty():
			raw_candidates = DataLoader.get_equipment_items("ch1", target_rarity)
		var candidates: Array[Dictionary] = []
		for cand in raw_candidates:
			if bool(cand.get("cinnabar_vault_only", false)) or bool(cand.get("bounty_exclusive", false)) or bool(cand.get("is_unique", false)):
				continue
			candidates.append(cand)
		if candidates.is_empty():
			for cand2 in DataLoader.get_equipment_items("ch1"):
				if bool(cand2.get("cinnabar_vault_only", false)) or bool(cand2.get("bounty_exclusive", false)) or bool(cand2.get("is_unique", false)):
					continue
				candidates.append(cand2)
		if not candidates.is_empty():
			var pick_idx2: int = _rng.randi_range(0, candidates.size() - 1)
			chosen_item_id = str(candidates[pick_idx2].get("id", ""))

	var created_uids: Array[String] = []
	var display_items: Array[Dictionary] = []
	if not chosen_item_id.is_empty():
		var res: Array = inv.call("add_item", chosen_item_id, 1, true) as Array
		for r in res:
			created_uids.append(str(r))
		display_items.append(_make_display_item(chosen_item_id, 1))

	# V8.3 宝箱附带素材（数据驱动 bonus_items），同时进入战利品展示，确保多件物品也能清晰呈现
	var bonus_rewards: Array[Dictionary] = []
	for b_v in (chest_def.get("bonus_items", []) as Array):
		if typeof(b_v) != TYPE_DICTIONARY:
			continue
		var bd: Dictionary = b_v as Dictionary
		var bid: String = str(bd.get("item_id", ""))
		if bid.is_empty():
			continue
		var bmin: int = maxi(1, int(bd.get("min", 1)))
		var bmax: int = maxi(bmin, int(bd.get("max", bmin)))
		var bqty: int = _rng.randi_range(bmin, bmax)
		inv.call("add_item", bid, bqty, true)
		bonus_rewards.append({"item_id": bid, "quantity": bqty})
		display_items.append(_make_display_item(bid, bqty))

	# 附赠少量随机分支墨能
	var e_min: int = maxi(0, int(chest_def.get("bonus_energy_min", 1)))
	var e_max: int = maxi(e_min, int(chest_def.get("bonus_energy_max", 2)))
	var bonus_energy: int = _rng.randi_range(e_min, e_max)
	var bonus_branch: String = GameState.INK_BRANCH_IDS[_rng.randi_range(0, GameState.INK_BRANCH_IDS.size() - 1)]
	if bonus_energy > 0:
		GameState.add_ink_energy(bonus_branch, bonus_energy)

	GameState.save_game()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)

	var reward: Dictionary = {
		"ok": true,
		"chest_id": chest_id,
		"chest_name": str(chest_def.get("name", chest_id)),
		"key_consumed": req_key,
		"item_id": chosen_item_id,
		"equipment_uids": created_uids,
		"bonus_items": bonus_rewards,
		"display_items": display_items,
		"bonus_branch": bonus_branch,
		"bonus_energy": bonus_energy,
	}
	chest_opened.emit(chest_id, reward)

	# V8.3 结构化战利品展示信号：标题 + 每件物品（id/中文名/图标/稀有度/亮色/数量）
	var payload: Dictionary = {
		"chest_id": chest_id,
		"chest_name": str(chest_def.get("name", chest_id)),
		"title": "%s · 战利品" % str(chest_def.get("name", chest_id)),
		"chest_rarity": str(chest_def.get("rarity", "common")),
		"chest_color_hex": _rarity_hex(str(chest_def.get("rarity", "common"))),
		"items": display_items,
		"bonus_energy": bonus_energy,
		"bonus_branch": bonus_branch,
		"bonus_branch_name": _branch_cn_name(bonus_branch),
		"guaranteed_unique": bool(chest_def.get("guaranteed_chapter_unique", false)),
		"opened_at_ms": Time.get_ticks_msec(),
	}
	chest_reward_show_requested.emit(payload)

	return reward


func _rarity_hex(rarity: String) -> String:
	var inv_sys: Node = get_node_or_null("/root/InventorySystem")
	var col: Color = Color(0.541176, 0.560784, 0.588235, 1.0)
	if inv_sys != null:
		var map: Dictionary = inv_sys.get("RARITY_COLORS") as Dictionary
		if map.has(rarity):
			col = map[rarity] as Color
	return col.to_html(false)


func _branch_cn_name(branch_id: String) -> String:
	match branch_id:
		"xuanmo": return "玄墨"
		"feibai": return "飞白"
		"cangqing": return "苍青"
		"hupo": return "琥珀"
		"zhusha": return "朱砂"
	return "墨能"


func _make_display_item(item_id: String, qty: int) -> Dictionary:
	var def: Dictionary = DataLoader.get_item(item_id)
	var rarity: String = str(def.get("rarity", "common"))
	return {
		"item_id": item_id,
		"name": str(def.get("name", item_id)),
		"icon_path": str(def.get("icon_path", "")),
		"rarity": rarity,
		"rarity_label": _rarity_label(rarity),
		"color_hex": _rarity_hex(rarity),
		"quantity": maxi(1, qty),
	}


func _rarity_label(rarity: String) -> String:
	match rarity:
		"spirit": return "良品"
		"rare": return "稀有"
		"mystic": return "极品"
		"unique": return "绝世"
	return "凡品"


func can_craft_key(from_key_id: String) -> Dictionary:
	var rec: Dictionary = DataLoader.get_key_recipe_for(from_key_id)
	if rec.is_empty():
		return {"ok": false, "reason": "无对应合炼配方"}
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return {"ok": false, "reason": "行囊系统未就绪"}
	var need: int = maxi(1, int(rec.get("from_count", 3)))
	var owned: int = int(inv.call("get_stack_count", from_key_id))
	if owned < need:
		var kdef: Dictionary = DataLoader.get_key_def(from_key_id)
		return {"ok": false, "reason": "%s不足（需 %d，现有 %d）" % [str(kdef.get("name", from_key_id)), need, owned]}
	return {"ok": true, "reason": "可合炼", "recipe": rec}


func craft_key(from_key_id: String) -> Dictionary:
	var check: Dictionary = can_craft_key(from_key_id)
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "无法合炼"))}
	var rec: Dictionary = check.get("recipe", {}) as Dictionary
	var need: int = maxi(1, int(rec.get("from_count", 3)))
	var to_key: String = str(rec.get("to_key", ""))
	var to_cnt: int = maxi(1, int(rec.get("to_count", 1)))
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if not bool(inv.call("remove_stack_item", from_key_id, need, true)):
		return {"ok": false, "reason": "扣除低阶钥匙失败"}
	inv.call("add_item", to_key, to_cnt, false)
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	key_crafted.emit(from_key_id, to_key)
	var st: Node = get_node_or_null("/root/StoryToast")
	if st != null:
		var to_def: Dictionary = DataLoader.get_key_def(to_key)
		st.call("show_lamp_tip", "合炼成钥：获得【%s】×%d" % [str(to_def.get("name", to_key)), to_cnt])
	return {
		"ok": true,
		"from_key": from_key_id,
		"to_key": to_key,
		"to_count": to_cnt,
	}


## T-040 阶段 3：3 枚赤印钥碎片合炼 1 把完整「赤印钥」（用于开启 T4 朱砂宝箱）
func can_craft_key_from_shards() -> Dictionary:
	var rec: Dictionary = DataLoader.get_key_shard_recipe()
	var from_id: String = str(rec.get("from_item", "key_seal_shard"))
	var need: int = maxi(1, int(rec.get("from_count", 3)))
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv == null:
		return {"ok": false, "reason": "行囊系统未就绪"}
	var owned: int = int(inv.call("get_stack_count", from_id))
	if owned < need:
		return {"ok": false, "reason": "赤印钥碎片不足（需 %d，现有 %d）" % [need, owned], "owned": owned, "need": need}
	return {"ok": true, "reason": "可合炼", "recipe": rec, "owned": owned, "need": need}


func craft_key_from_shards() -> Dictionary:
	var check: Dictionary = can_craft_key_from_shards()
	if not bool(check.get("ok", false)):
		return {"ok": false, "reason": str(check.get("reason", "赤印钥碎片不足"))}
	var rec: Dictionary = check.get("recipe", {}) as Dictionary
	var from_id: String = str(rec.get("from_item", "key_seal_shard"))
	var need: int = maxi(1, int(rec.get("from_count", 3)))
	var to_id: String = str(rec.get("to_item", "key_seal"))
	var to_cnt: int = maxi(1, int(rec.get("to_count", 1)))
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if not bool(inv.call("remove_stack_item", from_id, need, true)):
		return {"ok": false, "reason": "扣除碎片失败"}
	inv.call("add_item", to_id, to_cnt, false)
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	key_crafted.emit(from_id, to_id)
	var st: Node = get_node_or_null("/root/StoryToast")
	if st != null:
		st.call("show_lamp_tip", "碎齿合印：合炼获得【赤印钥】×%d" % to_cnt)
	return {"ok": true, "from_item": from_id, "to_item": to_id, "to_count": to_cnt}
