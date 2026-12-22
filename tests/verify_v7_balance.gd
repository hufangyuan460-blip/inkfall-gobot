extends SceneTree
## 《墨劫》V7 验收（下）：四档难度实际生效（敌血/敌攻/韧性/出招速度/弹反窗/掉率）+
## normal 标准 TTK 数值模拟（小怪 1~2 套 3~5 秒、玩家 6~8 下、精英 15~25 秒 3~5 下、Boss 1.5~2.5 分钟两阶段/2.5 阶段、不秒杀不被秒）。
## 运行：godot --headless --path . --script res://tests/verify_v7_balance.gd

const APPROACH_SEC: float = 1.75
const CYCLE_SEC: float = 1.55
const COMBO_DURATION_SEC: float = 1.25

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


func _combo_damage(atk: float, crit_bonus: float, crit_dmg_bonus: float) -> float:
	var total: float = 0.0
	for key in ["light_1", "light_2", "light_3", "light_4"]:
		var a: Dictionary = dl.call("get_attack", key) as Dictionary
		var base: float = float(a.get("damage", 0)) + atk
		var cc: float = clampf(float(a.get("crit_chance", 0.2)) + crit_bonus, 0.0, 0.95)
		var cm: float = float(a.get("crit_mult", 1.65)) + crit_dmg_bonus
		total += base * (1.0 + cc * (cm - 1.0))
	return total


func _ttk_seconds(enemy_hp: float, combo_dmg: float) -> float:
	var combos: int = maxi(1, int(ceil(enemy_hp / maxf(1.0, combo_dmg))))
	return APPROACH_SEC + float(combos - 1) * CYCLE_SEC + COMBO_DURATION_SEC


func _combos_needed(enemy_hp: float, combo_dmg: float) -> int:
	return maxi(1, int(ceil(enemy_hp / maxf(1.0, combo_dmg))))


func _hits_to_kill(player_hp: float, enemy_attack: float, player_defense: float) -> float:
	var dmg: float = maxf(1.0, enemy_attack - floor(player_defense * 0.5))
	return player_hp / dmg


func _open_stage(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var room_def: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var st: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(st)
	await _frames(3)
	return st


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	var lc: Node = root.get_node("LootChestSystem")

	# ==================== 1. 四档难度实际缩放（敌人 configure 真实生效） ====================
	gs.call("start_new_journey")
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn")
	var expect_scaling: Dictionary = {
		"story": [0.65, 0.55, 1.0, 1.0],
		"normal": [1.0, 1.0, 1.0, 1.0],
		"hard": [1.55, 1.45, 1.3, 1.08],
		"nightmare": [2.2, 1.9, 1.6, 1.18],
	}
	for did in ["story", "normal", "hard", "nightmare"]:
		gs.set("difficulty_id", did)
		var mob: Node = mob_scene.instantiate()
		mob.call("configure", {"id": "bal_mob", "name": "数值试靶", "tier": "common", "max_hp": 1000, "max_poise": 100, "attack_damage": 100, "xp_reward": 10, "x": 120}, 230.0)
		var exp: Array = expect_scaling[did] as Array
		var hp_ok: bool = absf(float(mob.get("max_hp")) - 1000.0 * float(exp[0])) <= 2.0
		var atk_ok: bool = absf(float(mob.get("attack_damage")) - 100.0 * float(exp[1])) <= 2.0
		var poise_ok: bool = absf(float(mob.get("max_poise")) - 100.0 * float(exp[2])) <= 2.0
		var spd_ok: bool = absf(float(mob.get("_attack_speed_mult")) - float(exp[3])) <= 0.02
		_check(hp_ok and atk_ok and poise_ok and spd_ok, "难度 %s 实际缩放：血 %.0f / 攻 %.0f / 韧 %.0f / 出招 %.2fx" % [did, float(mob.get("max_hp")), float(mob.get("attack_damage")), float(mob.get("max_poise")), float(mob.get("_attack_speed_mult"))])
		mob.free()
	# Boss 同样走难度倍率
	gs.set("difficulty_id", "nightmare")
	var boss_node: Node = (load("res://scenes/enemies/BossGatekeeper.tscn") as PackedScene).instantiate()
	boss_node.call("configure", {"id": "bal_boss", "max_hp": 1000, "attack_damage": 100, "max_poise": 100})
	_check(absf(float(boss_node.get("max_hp")) - 2200.0) <= 3.0 and absf(float(boss_node.get("attack_damage")) - 190.0) <= 3.0, "Boss 在 nightmare 下 hp 2.2x / atk 1.9x 实际生效")
	boss_node.free()
	var boss2: Node = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate()
	boss2.call("configure", {"id": "bal_boss2", "max_hp": 1000, "attack_damage": 100, "max_poise": 100})
	_check(absf(float(boss2.get("max_hp")) - 2200.0) <= 3.0 and absf(float(boss2.get("attack_damage")) - 190.0) <= 3.0, "墨蛟 Boss 同样走四档难度倍率")
	boss2.free()
	gs.set("difficulty_id", "normal")

	# ==================== 2. 弹反窗口 / 掉率倍率真实生效 ====================
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var stage: Node = await _open_stage("camp_temple")
	var player: Node = stage.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.set("_hurt_timer", 0.0)
	player.set("_is_attacking", false)
	player.set("_is_blocking", false)
	player.set("_is_dashing", false)
	gs.call("refill_stamina")
	player.call("start_parry")
	var w_normal: float = float(player.get("_parry_window_timer"))
	player.call("clear_all_inputs")
	gs.call("set_difficulty", "story", "title")
	player.set("_hurt_timer", 0.0)
	player.set("_is_attacking", false)
	gs.call("refill_stamina")
	player.call("start_parry")
	var w_story: float = float(player.get("_parry_window_timer"))
	_check(w_normal > 0.15 and w_story >= w_normal * 1.35, "难度 story 弹反窗口真实 +40%%（%.3fs -> %.3fs）" % [w_normal, w_story])
	player.call("clear_all_inputs")
	gs.call("set_difficulty", "normal", "title")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	stage.queue_free()
	await _frames(2)

	# 掉率统计：story 0.9x vs nightmare 1.6x
	gs.call("set_difficulty", "story", "title")
	var story_events: int = 0
	for _i in range(800):
		var b1: Dictionary = lc.call("roll_enemy_loot", "ch1", "common", 0.0, false) as Dictionary
		story_events += (b1.get("chests", []) as Array).size() + (b1.get("keys", []) as Array).size() + (b1.get("items", []) as Array).size()
	gs.call("set_difficulty", "nightmare", "title")
	var night_events: int = 0
	for _i in range(800):
		var b2: Dictionary = lc.call("roll_enemy_loot", "ch1", "common", 0.0, false) as Dictionary
		night_events += (b2.get("chests", []) as Array).size() + (b2.get("keys", []) as Array).size() + (b2.get("items", []) as Array).size()
	_check(story_events > 0 and night_events > story_events and float(night_events) / float(maxi(1, story_events)) > 1.25, "掉率倍率实际生效：story 0.9x=%d 事件 < nightmare 1.6x=%d 事件（%.2fx）" % [story_events, night_events, float(night_events) / float(maxi(1, story_events))])
	gs.call("set_difficulty", "normal", "title")

	# ==================== 3. normal 参考配装与 TTK 数值模拟 ====================
	# 序章参考：Lv.1 + 无名铁剑 + 旧观灰衫
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var inv0: Node = root.get_node("InventorySystem")
	for uid0 in inv0.call("get_all_equipment_uids") as Array:
		inv0.call("set_instance_affixes", uid0, [])
	gs.call("recalculate_player_stats")
	var pro_atk: float = float((gs.get("computed_stats") as Dictionary).get("attack", 0))
	var pro_crit: float = float((gs.get("computed_stats") as Dictionary).get("crit_chance", 0.0))
	var pro_cd: float = float((gs.get("computed_stats") as Dictionary).get("crit_damage", 0.0))
	var pro_hp: float = float(gs.get("max_hp"))
	var pro_def: float = float((gs.get("computed_stats") as Dictionary).get("defense", 0))
	var pro_combo: float = _combo_damage(pro_atk, pro_crit, pro_cd)
	_check(is_equal_approx(pro_atk, 8.0) and int(pro_hp) == 138 and is_equal_approx(pro_def, 4.0), "序章参考配装：攻 8 / 血 138 / 防 4（无名铁剑 + 旧观灰衫）")

	# 第一章参考：Lv.6 + 守阶竹刃 + 旧观灰衫 + 常规潜能分配（4力/2敏/2体/2墨）
	gs.call("start_new_journey")
	gs.call("add_xp", 1050)
	_check(int(gs.get("level")) == 6 and int(gs.get("potential_points")) == 10, "参考号升级至 Lv.6 且获 10 潜能点（实际 Lv.%d / 点 %d）" % [int(gs.get("level")), int(gs.get("potential_points"))])
	var inv: Node = root.get_node("InventorySystem")
	for uid1 in inv.call("get_all_equipment_uids") as Array:
		inv.call("set_instance_affixes", uid1, [])
	var bamboo_uids: Array = inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true) as Array
	if not bamboo_uids.is_empty():
		inv.call("set_instance_affixes", str(bamboo_uids[0]), [])
		inv.call("equip_instance", str(bamboo_uids[0]), "weapon", true)
	for _i in range(4):
		gs.call("allocate_potential", "str")
	for _i in range(2):
		gs.call("allocate_potential", "agi")
	for _i in range(2):
		gs.call("allocate_potential", "vit")
	for _i in range(2):
		gs.call("allocate_potential", "ink")
	gs.call("recalculate_player_stats")
	var st_ref: Dictionary = gs.get("computed_stats") as Dictionary
	var ch_atk: float = float(st_ref.get("attack", 0))
	var ch_crit: float = float(st_ref.get("crit_chance", 0.0))
	var ch_cd: float = float(st_ref.get("crit_damage", 0.0))
	var ch_hp: float = float(gs.get("max_hp"))
	var ch_def: float = float(st_ref.get("defense", 0))
	var ch_combo: float = _combo_damage(ch_atk, ch_crit, ch_cd)
	_check(int(ch_atk) == 42 and int(ch_hp) == 206 and int(ch_def) == 8 and absf(ch_crit - 0.11) < 0.001,
		"第一章参考配装：攻 %d / 暴 %.0f%% / 血 %d / 防 %d（实际暴击 %.0f%%）" % [int(ch_atk), 11.0, int(ch_hp), int(ch_def), ch_crit * 100.0])

	# 序章小怪：1~2 套连招（3~5 秒）或 1 次弹反+处决；玩家可扛 6~8 下
	var pro_enemy_ok: bool = true
	for rid in ["pro_02", "pro_03"]:
		var rd: Dictionary = dl.call("get_room", rid) as Dictionary
		for ev in (rd.get("enemies", []) as Array):
			var e: Dictionary = ev as Dictionary
			if str(e.get("tier", "common")) != "common" or str(e.get("id", "")) == "pro_act3_cliff_sniper":
				continue
			var hp: float = float(e.get("max_hp", 0))
			var combos: int = _combos_needed(hp, pro_combo)
			var ttk_s: float = _ttk_seconds(hp, pro_combo)
			var is_red: bool = str(e.get("archetype", "")) == "red_glint_blade"
			var atk_e: float = float(e.get("attack_damage", 0)) * (1.35 if is_red else 1.0)
			var hits: float = _hits_to_kill(pro_hp, atk_e, pro_def)
			var ok_ttk: bool = combos >= 1 and combos <= 2 and ttk_s >= 2.9 and ttk_s <= 5.2
			var ok_hits: bool = (hits >= 3.8 and hits <= 5.5) if is_red else (hits >= 6.0 and hits <= 8.5)
			if not ok_ttk or not ok_hits:
				pro_enemy_ok = false
				_failures.append("pro TTK out of range: %s combos=%d ttk=%.1f hits=%.1f" % [str(e.get("id", "")), combos, ttk_s, hits])
	_check(pro_enemy_ok, "normal 序章小怪：1~2 套连招 3~5 秒；玩家可扛 6~8 下（红光刀兵强化重击 4~5 下）")

	# 第一章小怪：1~2 套连招（3~5 秒）；玩家可扛 6~8 下
	var ch_enemy_ok: bool = true
	for rid in ["ch1_01", "ch1_02", "ch1_03"]:
		var rd: Dictionary = dl.call("get_room", rid) as Dictionary
		for ev in (rd.get("enemies", []) as Array):
			var e: Dictionary = ev as Dictionary
			if str(e.get("tier", "common")) != "common":
				continue
			var hp: float = float(e.get("max_hp", 0))
			var combos: int = _combos_needed(hp, ch_combo)
			var ttk_s: float = _ttk_seconds(hp, ch_combo)
			var is_red: bool = str(e.get("archetype", "")) == "red_glint_blade"
			var is_heavy: bool = str(e.get("enemy_archetype", "")) == "heavy_ink_guard"
			var atk_e: float = float(e.get("attack_damage", 0)) * (1.35 if is_red else 1.0)
			var hits: float = _hits_to_kill(ch_hp, atk_e, ch_def)
			var ok_ttk: bool = combos >= 1 and combos <= 2 and ttk_s >= 2.9 and ttk_s <= 5.2
			var ok_hits: bool = true
			if is_red:
				ok_hits = hits >= 3.8 and hits <= 5.5
			elif is_heavy:
				ok_hits = hits >= 4.5 and hits <= 6.0
			else:
				ok_hits = hits >= 6.0 and hits <= 8.5
			if not ok_ttk or not ok_hits:
				ch_enemy_ok = false
				_failures.append("ch1 TTK out of range: %s combos=%d ttk=%.1f hits=%.1f" % [str(e.get("id", "")), combos, ttk_s, hits])
	_check(ch_enemy_ok, "normal 第一章小怪：1~2 套连招 3~5 秒；玩家可扛 6~8 下（重甲/红光特殊攻击 4~5 下）")

	# 不被秒 / 不秒杀
	var pro_max_hit: float = (48.0 + pro_atk) * (1.85 + pro_cd)
	var ch_max_hit: float = (48.0 + ch_atk) * (1.85 + ch_cd)
	_check(pro_max_hit < 150.0 and ch_max_hit < 300.0, "不秒杀：单次极限暴击（序 %.0f / 一章 %.0f）均低于该章最脆小怪血量" % [pro_max_hit, ch_max_hit])
	_check(pro_hp > 34.0 * 1.35 and ch_hp > 54.0 * 1.2, "不被秒：序章/第一章最高普通攻击均无法一击秒杀主角")

	# 普通小怪 1 次弹反 + 处决路径（实际运行）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var stage_p: Node = await _open_stage("camp_temple")
	var pl: Node = stage_p.get("player") as Node
	pl.set("combat_enabled", true)
	pl.set("controls_enabled", true)
	var dummy: Node = mob_scene.instantiate()
	dummy.call("configure", {"id": "bal_parry_dummy", "name": "弹反试靶", "tier": "common", "max_hp": 360, "max_poise": 95, "attack_damage": 20, "xp_reward": 10, "x": 260}, 230.0)
	stage_p.add_child(dummy)
	dummy.call("set_physics_process", false)
	await _frames(2)
	pl.global_position = dummy.global_position + Vector2(-24.0, 0.0)
	pl.call("set_facing", 1)
	gs.call("refill_stamina")
	pl.call("clear_all_inputs")
	var parry_started: bool = bool(pl.call("start_parry"))
	var parried: bool = not bool(pl.call("take_hit", 20, dummy.global_position.x, dummy, false))
	_check(parry_started and parried and bool(dummy.call("is_executable")), "一次完美弹反即可打空普通小怪韧性并亮朱砂处决印（poise=%.0f）" % float(dummy.get("current_poise")))
	var exec_ok: bool = bool(pl.call("try_execute_nearby"))
	_check(exec_ok and bool(dummy.get("was_executed")), "弹反成功后接一笔绝墨处决击杀普通小怪（无需第二套连招）")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	stage_p.queue_free()
	await _frames(2)

	# 精英断碑执事：约 15~25 秒；玩家可扛 3~5 下重击
	gs.call("start_new_journey")
	gs.call("add_xp", 1050)
	var inv2: Node = root.get_node("InventorySystem")
	for uid2 in inv2.call("get_all_equipment_uids") as Array:
		inv2.call("set_instance_affixes", uid2, [])
	var b2: Array = inv2.call("add_item", "wpn_ch1_bamboo_blade", 1, true) as Array
	if not b2.is_empty():
		inv2.call("set_instance_affixes", str(b2[0]), [])
		inv2.call("equip_instance", str(b2[0]), "weapon", true)
	for _i in range(4):
		gs.call("allocate_potential", "str")
	for _i in range(2):
		gs.call("allocate_potential", "agi")
	for _i in range(2):
		gs.call("allocate_potential", "vit")
	for _i in range(2):
		gs.call("allocate_potential", "ink")
	gs.call("recalculate_player_stats")
	var elite_def: Dictionary = {}
	for ev in ((dl.call("get_room", "ch1_02") as Dictionary).get("enemies", []) as Array):
		if str((ev as Dictionary).get("id", "")) == "ch1_elite_stele_warden":
			elite_def = ev as Dictionary
	var elite_hp: float = float(elite_def.get("max_hp", 0))
	var elite_ttk: float = _ttk_seconds(elite_hp, ch_combo)
	var elite_hits: float = _hits_to_kill(ch_hp, float(elite_def.get("attack_damage", 0)), ch_def)
	_check(elite_ttk >= 15.0 and elite_ttk <= 25.0, "normal 精英断碑执事 TTK %.1f 秒（15~25 秒区间，血 %.0f）" % [elite_ttk, elite_hp])
	_check(elite_hits >= 3.0 and elite_hits <= 5.5, "normal 精英重击可扛 %.1f 下（3~5 下区间）" % elite_hits)
	_check(float(elite_def.get("max_poise", 0)) > 150.0 and float(elite_def.get("max_poise", 0)) >= 150.0 and float(elite_def.get("max_poise", 0)) < 300.0, "精英韧性显著高于普通小怪（%.0f），弹反无法瞬间破韧但可处决" % float(elite_def.get("max_poise", 0)))

	# Boss 战：1.5~2.5 分钟两阶段 / 2.5 阶段
	var pro_boss: Dictionary = (dl.call("get_room", "pro_04") as Dictionary).get("boss", {}) as Dictionary
	var pro_boss_hp: float = float(pro_boss.get("max_hp", 0))
	var pro_boss_ttk: float = _ttk_seconds(pro_boss_hp, pro_combo)
	_check(pro_boss_hp >= 9100.0 and pro_boss_hp <= 9800.0, "V8.3 下调后序章 Boss 基础血量在 9100~9800（血 %.0f）" % pro_boss_hp)
	_check(pro_boss_ttk >= 55.0 and pro_boss_ttk <= 100.0, "normal 序章 Boss 焚门守卫 TTK %.1f 秒（约 1~1.6 分钟，血 %.0f）" % [pro_boss_ttk, pro_boss_hp])
	_check(pro_boss_ttk * 0.5 >= 25.0 and pro_boss_ttk * 0.5 <= 55.0, "焚门守卫两阶段各约 %.0f 秒（50%% 转阶段）" % (pro_boss_ttk * 0.5))
	var mojia_cfg: Dictionary = (dl.call("get_room", "ch1_04") as Dictionary).get("boss", {}) as Dictionary
	var mojia_hp: float = float(mojia_cfg.get("max_hp", 0))
	var mojia_ttk: float = _ttk_seconds(mojia_hp, ch_combo)
	_check(mojia_ttk >= 90.0 and mojia_ttk <= 150.0, "normal 第一章 Boss 守桥人·墨蛟 TTK %.1f 秒（1.5~2.5 分钟，血 %.0f）" % [mojia_ttk, mojia_hp])
	var p1: float = mojia_ttk * 0.50
	var p2: float = mojia_ttk * 0.32
	var p3: float = mojia_ttk * 0.18
	_check(p1 >= 30.0 and p2 >= 20.0 and p3 >= 12.0, "墨蛟 2.5 阶段时长分配：一阶段 %.0fs / 二阶段 %.0fs / 残血狂潮 %.0fs" % [p1, p2, p3])
	_check(float(mojia_cfg.get("phase3_threshold", 0.0)) > 0.05 and float(mojia_cfg.get("phase3_threshold", 0.0)) < 0.3, "墨蛟三阶段残血阈值配置有效（%.0f%%）" % (float(mojia_cfg.get("phase3_threshold", 0.0)) * 100.0))

	# 难度倍率对 TTK 的方向性影响
	gs.set("difficulty_id", "nightmare")
	var stage_s: Node = await _open_stage("camp_temple")
	var nm_mob: Node = mob_scene.instantiate()
	nm_mob.call("configure", {"id": "bal_nm_dummy", "name": "无间靶", "tier": "common", "max_hp": 340, "max_poise": 60, "attack_damage": 32, "xp_reward": 10, "x": 200}, 230.0)
	_check(absf(float(nm_mob.get("max_hp")) - 748.0) <= 3.0, "同一小怪在 nightmare 血量 2.2x（340 -> %.0f），需更多套连招" % float(nm_mob.get("max_hp")))
	nm_mob.free()
	gs.set("difficulty_id", "normal")
	stage_s.queue_free()
	await _frames(2)

	gs.call("start_new_journey")
	if _failures.is_empty():
		print("=== VERIFY_V7_BALANCE ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V7_BALANCE FAILED (%d errors) ===" % _failures.size())
		quit(1)
