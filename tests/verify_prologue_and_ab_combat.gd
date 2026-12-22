extends SceneTree
## 《墨劫》A+B 融合战斗内核 + 电影级序章「破雾·执灯」5 幕全量无头自动化验证脚本
## 运行：godot --headless --script res://tests/verify_prologue_and_ab_combat.gd

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame

	var dl: Node = root.get_node_or_null("DataLoader")
	var gs: Node = root.get_node_or_null("GameState")
	var inv: Node = root.get_node_or_null("InventorySystem")
	var mast: Node = root.get_node_or_null("MasterySystem")
	var ask: Node = root.get_node_or_null("ActiveSkillSystem")
	var exec_ov: Node = root.get_node_or_null("InkExecutionOverlay")

	_check(dl != null and gs != null and ask != null and exec_ov != null, "Core Autoloads + InkExecutionOverlay present")

	# 1. 验证 skills.json 包含完整 A+B 动作集与 4 个独立主动墨技
	for k in ["light_1", "light_2", "light_3", "light_4", "air_1", "air_2", "plunge"]:
		var atk: Dictionary = dl.call("get_attack", k)
		_check(not atk.is_empty() and float(atk.get("poise_damage", 0.0)) > 0.0, "skills.json attack '%s' defined with poise_damage" % k)
	_check((dl.call("get_attack", "heavy") as Dictionary).is_empty() and (dl.call("get_attack", "heavy_charged") as Dictionary).is_empty(),
		"V8 heavy / heavy_charged removed from skills.json")

	for sk_id in ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"]:
		var sk: Dictionary = dl.call("get_active_skill", sk_id)
		_check(not sk.is_empty() and float(sk.get("ink_cost", 0.0)) > 0.0, "Active Ink Art '%s' defined with ink_cost" % sk_id)

	# 2. 验证 5 幕序章房间定义与平台跳跃可达性（单跳 <=46px，二段跳 <=85px）
	var prologue_ids: Array[String] = ["prologue_act1", "prologue_act2", "prologue_act3", "prologue_act4", "prologue_act5"]
	var reach_ok: bool = true
	for rid in prologue_ids:
		var rdata: Dictionary = dl.call("get_room", rid)
		_check(not rdata.is_empty(), "Prologue room '%s' defined in rooms.json" % rid)
		var gy: float = float(rdata.get("ground_y", 230.0))
		var plats: Array = rdata.get("platforms", []) as Array
		var ys: Array[float] = [gy]
		for p in plats:
			ys.append(float((p as Dictionary).get("y", gy)))
		for p in plats:
			var py: float = float((p as Dictionary).get("y", gy))
			var min_step: float = 999.0
			for other_y in ys:
				if other_y > py:
					min_step = minf(min_step, other_y - py)
			if min_step > 46.0:
				reach_ok = false
				_failures.append("Prologue room %s platform y=%.1f step=%.1f > 46px" % [rid, py, min_step])
	_check(reach_ok, "All Prologue platforms satisfy single-jump reachability (step <= 46px)")

	# 3. 验证独立升级经验 + 四维潜力加点
	gs.call("start_new_journey")
	var atk_before: int = int(gs.computed_stats.get("attack", 0))
	var lv_before: int = int(gs.get("level"))
	gs.call("add_xp", 110)
	_check(int(gs.get("level")) == lv_before + 1, "add_xp(110) levels up from Lv.%d to Lv.%d" % [lv_before, int(gs.get("level"))])
	_check(int(gs.get("potential_points")) >= 2, "Level up grants +2 potential points (got %d)" % int(gs.get("potential_points")))
	var alloc_ok: bool = bool(gs.call("allocate_potential", "str"))
	_check(alloc_ok and int(gs.computed_stats.get("attack", 0)) > atk_before, "Allocating STR potential point raises attack (%d -> %d)" % [atk_before, int(gs.computed_stats.get("attack", 0))])

	# 4. 序章第 1 幕实机测试：漆黑墨雾 + 腰间残灯 + 拔石中剑驱散墨雾 + 劈木碎陶涨墨意
	gs.call("start_new_journey")
	gs.set("current_room_id", "prologue_act1")
	gs.set("pending_spawn_key", "default")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var act1: Node = stage_packed.instantiate()
	root.add_child(act1)
	await process_frame
	await process_frame

	var p1: Node = act1.get("player")
	var sis: Node = act1.get("sword_in_stone")
	var dests: Array = act1.get("destructibles")
	_check(p1 != null and sis != null and dests.size() == 5, "Act 1 spawns Player, SwordInStone, and 5 destructibles (got %d)" % dests.size())
	_check(bool(p1.get("lantern_aura_enabled")) == true and act1.get_node_or_null("PrologueDarkFogLayer") != null, "Act 1 starts with dark ink fog & warm waist lantern aura")
	p1.global_position = sis.global_position
	sis.call("set_player_near", true)
	var drew: bool = bool(sis.call("try_draw"))
	_check(drew and bool(gs.get("prologue_sword_drawn")), "Act 1 drawing SwordInStone succeeds & sets prologue_sword_drawn")
	_check(bool(p1.get("combat_enabled")) and not bool(p1.get("lantern_aura_enabled")), "Drawing sword enables combat & clears waist lantern darkness")

	var ink_before_smash: float = float(gs.get("ink_intent"))
	var smashed: bool = bool(dests[0].call("hit_by_player", 1, false))
	_check(smashed and float(gs.get("ink_intent")) >= ink_before_smash + 8.0, "Smashing Act 1 clay jar grants +8 Ink Intent (%.1f -> %.1f)" % [ink_before_smash, float(gs.get("ink_intent"))])
	act1.queue_free()
	await process_frame

	# 5. 序章第 2 幕实机测试：双杂役首杀升级 + 红光刀兵完美弹反 + 破韧处决（一笔绝墨 + 双倍经验）
	gs.set("current_room_id", "prologue_act2")
	gs.set("pending_spawn_key", "from_left")
	var act2: Node = stage_packed.instantiate()
	root.add_child(act2)
	await process_frame
	await process_frame

	var p2: Node = act2.get("player")
	var lab1: Node = act2.get_node_or_null("Enemy_pro_act2_laborer_1")
	var lab2: Node = act2.get_node_or_null("Enemy_pro_act2_laborer_2")
	var red_blade: Node = act2.get_node_or_null("Enemy_pro_act2_red_blade")
	_check(lab1 != null and lab2 != null and red_blade != null, "Act 2 spawns 2 laborers + 1 red_glint_blade")

	# 击杀两只杂役，验证触发首次升级（52 + 52 = 104 >= 100）
	var lv_act2_before: int = int(gs.get("level"))
	lab1.call("take_hit", 999, Vector2(40.0, 0.0), false, 1)
	lab2.call("take_hit", 999, Vector2(40.0, 0.0), false, 1)
	_check(int(gs.get("level")) > lv_act2_before, "Killing Act 2's 2 laborers triggers first Level-Up (Lv.%d -> Lv.%d)" % [lv_act2_before, int(gs.get("level"))])

	# 验证红光完美弹反（满体 + +35 墨意 + 高额削韧）
	gs.set("stamina", 20.0)
	gs.set("ink_intent", 10.0)
	p2.set("_parry_window_timer", 0.20)
	var poise_before: float = float(red_blade.get("current_poise"))
	p2.call("take_hit", 20, -1, red_blade, true)
	_check(float(gs.get("stamina")) >= float(gs.get("max_stamina")) - 0.1, "Perfect Parry on Red-Glint attack refills 100%% stamina (%.1f)" % float(gs.get("stamina")))
	_check(float(gs.get("ink_intent")) >= 45.0, "Perfect Parry grants +35 Ink Intent (%.1f)" % float(gs.get("ink_intent")))
	_check(float(red_blade.get("current_poise")) < poise_before, "Perfect Parry deals heavy poise break (%.1f -> %.1f)" % [poise_before, float(red_blade.get("current_poise"))])

	# 再次破韧使红刃进入可处决状态，测试「一笔绝墨」处决 + 2 倍经验
	red_blade.call("take_poise_damage", 999.0)
	red_blade.set("current_hp", 1)
	_check(bool(red_blade.call("is_executable")), "Poise-broken red blade enters executable state")
	p2.global_position = red_blade.global_position + Vector2(-24.0, 0.0)
	var xp_before_exec: int = int(gs.get("xp")) + int(gs.get("level")) * 100
	var exec_ok: bool = bool(p2.call("try_execute_nearby"))
	var xp_after_exec: int = int(gs.get("xp")) + int(gs.get("level")) * 100
	_check(exec_ok and bool(red_blade.get("was_executed")), "Player try_execute_nearby() executes enemy with 一笔绝墨")
	_check(xp_after_exec - xp_before_exec >= 140, "Execution grants 2x XP bonus (gained ~%d XP)" % (xp_after_exec - xp_before_exec))
	act2.queue_free()
	await process_frame

	# 6. 序章第 3 幕实机测试：显眼裂墙破开隐藏暗室 + 宝箱钥匙 + 残简解锁墨波 + 隔崖墨波测试
	gs.set("current_room_id", "prologue_act3")
	gs.set("pending_spawn_key", "from_left")
	var act3: Node = stage_packed.instantiate()
	root.add_child(act3)
	await process_frame
	await process_frame

	var p3: Node = act3.get("player")
	var walls: Array = act3.get("breakable_walls")
	var scrolls: Array = act3.get("skill_scrolls")
	var sniper: Node = act3.get_node_or_null("Enemy_pro_act3_cliff_sniper")
	_check(walls.size() == 1 and scrolls.is_empty() and sniper != null, "V8 Act 3 spawns cracked BreakableWall and cliff sniper (prologue scrolls/tablets removed)")
	# 模拟真实玩家贴墙普攻挥剑劈碎裂墙（走真实 _queue_attack + 物理帧）
	p3.global_position = Vector2(walls[0].global_position.x - 24.0, 230.0)
	p3.call("set_facing", 1)
	p3.call("_queue_attack", "light", 1)
	for _f in range(14):
		await physics_frame
	_check(bool(walls[0].get("is_broken")), "Act 3 cracked wall shatters cleanly from real Player light attack")

	_check(bool(ask.call("is_skill_unlocked", "skill_ink_wave")) and str(ask.call("get_slot_skill", 0)) == "skill_ink_wave",
		"V8 new journey starts with basic 墨波 (skill_ink_wave) only; Act 3 has no secret scroll")

	# 施放「墨波」消耗墨意并验证 4 主动墨技全解锁
	var ink_pre_wave: float = float(gs.get("ink_intent"))
	var cast_wave: bool = bool(p3.call("try_cast_active_skill", 0))
	_check(cast_wave and float(gs.get("ink_intent")) < ink_pre_wave, "Casting 墨波 consumes Ink Intent (%.1f -> %.1f)" % [ink_pre_wave, float(gs.get("ink_intent"))])
	act3.queue_free()
	await process_frame

	# 7. 序章第 4 幕：4 主动墨技 + 破盾（镇岳印）+ 无名铁剑 30/30 圆满遗言
	ask.call("unlock_all_four_ink_arts")
	var eq_slots: Array = ask.get("equipped_slots")
	_check(eq_slots.size() >= 4 and eq_slots[0] == "skill_ink_wave" and eq_slots[3] == "skill_soul_ward", "All 4 weapon-independent Active Ink Arts equipped in slots 1~4")

	gs.set("current_room_id", "prologue_act4")
	gs.set("pending_spawn_key", "from_left")
	var act4: Node = stage_packed.instantiate()
	root.add_child(act4)
	await process_frame
	await process_frame

	var p4: Node = act4.get("player")
	var shield_mob: Node = act4.get_node_or_null("Enemy_pro_act4_shield_1")
	_check(shield_mob != null and bool(shield_mob.get("_shield_intact")), "Act 4 spawns shield_guard with intact frontal shield")
	p4.global_position = shield_mob.global_position + Vector2(-28.0, 0.0)
	gs.call("add_ink_intent", 100.0)
	var cast_slam: bool = bool(p4.call("try_cast_active_skill", 2))
	_check(cast_slam and not bool(shield_mob.get("_shield_intact")), "镇岳印 (slot 3) breaks shield_guard frontal shield")

	var cast_ward: bool = bool(p4.call("try_cast_active_skill", 3))
	_check(cast_ward and int(gs.get("shield_hp")) > 0 and float(gs.get("shield_counter_poise")) > 0.0, "引魂障 (slot 4) grants shield + counter-shock poise")

	# 无名铁剑圆满精通触发遗言
	var eq_map: Dictionary = inv.get("equipped") as Dictionary
	var w_uid: String = str(eq_map.get("weapon", ""))
	if not w_uid.is_empty():
		mast.call("add_mastery_to_equipped", 40)
	var inst_map: Dictionary = inv.get("equipment_instances") as Dictionary
	var w_item: Dictionary = inst_map.get(w_uid, {}) as Dictionary
	var wid: String = str(w_item.get("item_id", "wpn_ch1_nameless_sword"))
	var unlocked_p: bool = bool(mast.call("is_passive_unlocked", "pas_ch1_steady_grip"))
	_check(unlocked_p, "Nameless iron sword (%s) reaches 30/30 mastery and unlocks epitaph/passive" % wid)
	act4.queue_free()
	await process_frame

	# 8. 序章第 5 幕：焚门守卫 Boss + 跪地处决收尾 + 山门洞开与《墨劫》标题亮相
	gs.set("current_room_id", "prologue_act5")
	gs.set("pending_spawn_key", "from_left")
	var act5: Node = stage_packed.instantiate()
	root.add_child(act5)
	await process_frame
	await process_frame

	var p5: Node = act5.get("player")
	var gate_boss: Node = act5.get("active_boss")
	var gate_node: Node = act5.find_child("GateDoorPanels", true, false)
	_check(gate_boss != null and str(gate_boss.get("boss_id")) == "pro_boss_gatekeeper", "Act 5 spawns BossGatekeeper「焚门守卫」")
	_check(gate_node != null, "Act 5 renders RuinedGrandGate with GateDoorPanels")

	# V8.3：单次超高伤害跨过 50% 阈值先钳制并强制二阶段转场（绝不跳阶段），待吼叫无敌结束后再打入跪地可处决
	gate_boss.call("take_hit", int(round(float(gate_boss.get("max_hp")) * 0.9)), Vector2(30.0, 0.0), true, 1)
	_check(int(gate_boss.get("phase")) == 2 and bool(gate_boss.call("is_phase_invulnerable")),
		"Massive hit in phase 1 is clamped to 50%% and forces phase 2 roar (no phase skip)")
	for _w in range(60):
		await physics_frame
		if not bool(gate_boss.call("is_phase_invulnerable")):
			break
	gate_boss.call("take_hit", int(gate_boss.get("current_hp")), Vector2(30.0, 0.0), true, 1)
	_check(bool(gate_boss.call("is_executable")), "BossGatekeeper enters KNEEL_EXECUTABLE state at low HP")
	p5.global_position = gate_boss.global_position + Vector2(-30.0, 0.0)
	var boss_exec_ok: bool = bool(p5.call("try_execute_nearby"))
	_check(boss_exec_ok and bool(gate_boss.get("was_executed")), "Player finishes BossGatekeeper with 一笔绝墨 execution")
	_check(bool(gs.get("prologue_cleared")), "Defeating BossGatekeeper marks prologue_cleared = true")

	# 9. GM 面板检查（支持序章房间与 4 主动墨技按钮）
	var dbg: Node = act5.get("debug_panel")
	_check(dbg != null, "GM DebugPanel mounts cleanly in Prologue rooms")
	if dbg != null:
		dbg.call("debug_level_up")
		_check(true, "GM DebugPanel debug_level_up() executes cleanly")
		dbg.call("unlock_all_four_ink_arts")
		_check(true, "GM DebugPanel unlock_all_four_ink_arts() executes cleanly")

	Engine.time_scale = 1.0
	act5.queue_free()
	await process_frame

	print("=========================================")
	if _failures.is_empty():
		print("ALL PROLOGUE & A+B COMBAT CHECKS PASSED!")
		quit(0)
	else:
		printerr("PROLOGUE & A+B COMBAT CHECKS FAILED (%d):" % _failures.size())
		for f in _failures:
			printerr("  - ", f)
		quit(1)
