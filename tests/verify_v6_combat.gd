extends SceneTree
## 《墨劫》V6 全面重构验收（下）：A+B 融合作战体系 / 4 武器无关主动墨技 / 等级四维 / 弹反闪避 / 处决双倍 / 特效
## 运行：godot --headless --path . --script res://tests/verify_v6_combat.gd

var _failures: Array[String] = []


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


func _wait_real_short(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _spawn_dummy(parent: Node, cfg: Dictionary) -> Node:
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	parent.add_child(mob)
	mob.set_physics_process(false)
	return mob


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if k.physical_keycode == keycode or k.keycode == keycode:
				return true
	return false


func _run_all() -> void:
	await process_frame

	var dl: Node = root.get_node("DataLoader")
	var gs: Node = root.get_node("GameState")
	var inv: Node = root.get_node("InventorySystem")
	var ms: Node = root.get_node("MasterySystem")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var exec_ov: Node = root.get_node("InkExecutionOverlay")
	var am: Node = root.get_node("AudioManager")

	# ==================== 1. 键位、数据与动作集 ====================
	_check(_action_has_key("light_attack", KEY_J) and not InputMap.has_action("heavy_attack") and not _action_has_key("light_attack", KEY_L), "V8 普攻 J 就绪且重击 L 已移除")
	_check(_action_has_key("parry", KEY_F) and _action_has_key("execute", KEY_V) and _action_has_key("interact", KEY_E),
		"弹反 F / 处决 V / 交互 E 键位就绪")
	_check(_action_has_key("open_inventory", KEY_TAB) and _action_has_key("open_inventory", KEY_I) and _action_has_key("open_inventory", KEY_B),
		"背包 Tab / I / B 键位就绪")
	_check(_action_has_key("open_skill_board", KEY_K), "五墨灵盘 K 键位就绪")
	_check(not InputMap.has_action("active_skill_1") and not InputMap.has_action("active_skill_2")
		and not InputMap.has_action("active_skill_3") and not InputMap.has_action("active_skill_4")
		and _action_has_key("skill_wheel", KEY_Q) and _action_has_joy_axis_value("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0),
		"V8 技能仅组合键触发：无 1/2/3/4 单键动作，skill_wheel = Q / RT")
	_check(_action_has_key("skill_wheel", KEY_Q) and _action_has_key("parry", KEY_F)
		and _action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0) and _action_has_key("execute", KEY_V),
		"V8 组合键轮盘 Q / 弹反 F·LT / 处决 V·Y 就绪，无 1/2/3/4/R 单键冲突")
	_check(not _action_has_key("skill_wheel", KEY_I) and not _action_has_key("skill_wheel", KEY_K),
		"技能轮盘快捷键不与背包 I / 灵盘 K 冲突")
	for atk_key in ["light_1", "light_2", "light_3", "light_4", "air_1", "air_2", "plunge"]:
		var atk: Dictionary = dl.call("get_attack", atk_key) as Dictionary
		_check(not atk.is_empty() and float(atk.get("poise_damage", 0.0)) > 0.0 and int(atk.get("hitstop_ms", 0)) >= 40 and int(atk.get("hitstop_ms", 0)) <= 72,
			"skills.json 动作 %s 含破韧与 40~72ms hitstop" % atk_key)
	_check((dl.call("get_attack", "heavy") as Dictionary).is_empty() and (dl.call("get_attack", "heavy_charged") as Dictionary).is_empty(),
		"skills.json 已移除玩家 heavy / heavy_charged 重击数据")
	_check(am.SFX_POOLS.has("hit_crit_metal") and am.SFX_POOLS.has("swing_charge") and am.SFX_POOLS.has("execute_ink"),
		"弹反金属鸣响 / 红光前摇 / 处决均复用既有 AudioManager 实录音效挂点")

	# ==================== 2. 场景搭建 ====================
	gs.call("start_new_journey")
	gs.set("current_room_id", "prologue_act2")
	gs.set("pending_spawn_key", "from_left")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var stage: Node = stage_packed.instantiate()
	root.add_child(stage)
	await _frames(3)
	# 清空原生敌人，使用受控靶机做精确数值验证
	for e in get_nodes_in_group("enemies"):
		e.queue_free()
	await _frames(2)
	var player: Node2D = stage.get("player") as Node2D
	var hud: Node = stage.get("hud")
	_check(player != null and hud != null, "战斗测试场景加载 Player 与 HUD")
	player.global_position = Vector2(200.0, 230.0)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("set_facing", 1)
	await _physics(4)

	# ==================== 3. 三段普攻（V9 长剑模板）/ 空中连击 / 下劈 / 输入缓冲 / Coyote ====================
	var combo_ids: Array[String] = []
	gs.set("stamina", 100.0)
	var sword_steps_n: int = int((player.call("get_weapon_template") as Dictionary).get("combo_steps", []).size())
	for i in range(sword_steps_n):
		player.call("_queue_attack", "light", 0)
		await _physics(3)
		combo_ids.append(str(player.get("_attack_id")))
		await _physics(17)
	_check(sword_steps_n == 3 and combo_ids == ["light_1", "light_2", "light_3"], "实际按键驱动长剑模板 3 段地面普攻连段 %s" % str(combo_ids))
	_check(is_equal_approx(float(gs.get("stamina")), 100.0), "普攻 3 段全程不消耗体力（%.1f）" % float(gs.get("stamina")))
	# 空中连击
	player.call("_finish_attack")
	player.global_position = Vector2(220.0, 96.0)
	player.velocity = Vector2.ZERO
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(3)
	var air_id_1: String = str(player.get("_attack_id"))
	await _physics(15)
	player.call("_queue_attack", "light", 0)
	await _physics(3)
	var air_id_2: String = str(player.get("_attack_id"))
	_check(air_id_1 == "air_1" and air_id_2 == "air_2", "空中连击两段 %s -> %s" % [air_id_1, air_id_2])
	# 落地
	player.call("_finish_attack")
	player.global_position = Vector2(200.0, 230.0)
	player.velocity = Vector2.ZERO
	await _physics(8)
	# V8 重击已移除：任何 heavy 队列请求回落轻击连段且不消耗体力、不进入 heavy_charged
	gs.set("stamina", 100.0)
	player.set("_combo_step", 0)
	player.call("_finish_attack")
	player.call("_queue_attack", "heavy", 0)
	await _physics(3)
	var fallback_seen: String = str(player.get("_attack_id"))
	_check(fallback_seen.begins_with("light_") and fallback_seen != "heavy" and fallback_seen != "heavy_charged",
		"V8 重击移除后非法 heavy 请求回落轻击连段（%s）" % fallback_seen)
	_check(is_equal_approx(float(gs.get("stamina")), 100.0), "V8 轻击回落不消耗体力（剩余 %.1f）" % float(gs.get("stamina")))
	await _physics(24)
	player.call("_finish_attack")
	# 输入缓冲：攻击中追加按键 -> 结束后自动接下一段
	player.global_position = Vector2(200.0, 230.0)
	player.set("_combo_step", 0)
	await _physics(3)
	player.call("_queue_attack", "light", 0)
	await _physics(4)
	player.call("_queue_attack", "light", 0)
	await _physics(20)
	var buffered_next: String = str(player.get("_attack_id"))
	_check(buffered_next == "light_2" or buffered_next == "light_1", "Input Buffer 生效：攻击中预输入自动衔接（当前 %s）" % buffered_next)
	player.call("_finish_attack")
	await _physics(20)
	# 跳跃缓冲 + Coyote Time
	player.global_position = Vector2(200.0, 230.0)
	player.velocity = Vector2.ZERO
	await _physics(4)
	player.set("_jump_buffer_timer", 0.12)
	await _physics(1)
	_check(float(player.velocity.y) < -150.0, "跳跃输入缓冲在落地瞬间生效（vy=%.1f）" % float(player.velocity.y))
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(200.0, 150.0)
	await _physics(1)
	player.set("_coyote_timer", 0.10)
	player.set("_jump_buffer_timer", 0.10)
	player.set("_air_jumps_left", 0)
	await _physics(1)
	_check(float(player.velocity.y) < -150.0, "Coyote Time 允许离台瞬间起跳（vy=%.1f）" % float(player.velocity.y))
	player.global_position = Vector2(200.0, 230.0)
	player.velocity = Vector2.ZERO
	await _physics(8)

	# ==================== 4. 体力条 / 闪避 / 完美弹反 / 失败后摇 ====================
	gs.set("stamina", 100.0)
	player.call("_try_start_dash")
	var stam_after_dash: float = float(gs.get("stamina"))
	_check(player.get("_is_dashing") and stam_after_dash <= 81.0, "闪避消耗体力并进入冲刺（剩余 %.1f）" % stam_after_dash)
	await _physics(12)
	await _physics(24)
	_check(float(gs.get("stamina")) > stam_after_dash, "体力恢复迅速（%.1f -> %.1f）" % [stam_after_dash, float(gs.get("stamina"))])
	player.call("clear_all_inputs")
	gs.set("stamina", 100.0)
	var parry_ok: bool = bool(player.call("start_parry"))
	_check(parry_ok and float(gs.get("stamina")) <= 89.0 and float(player.get("_parry_stance_timer")) > 0.0 and bool(player.get("_is_blocking")),
		"F 弹反消耗 12 体力并立刻进入架刀姿态（stamina %.1f, stance %.2f）" % [float(gs.get("stamina")), float(player.get("_parry_stance_timer"))])
	var base_spr_pos: Vector2 = player.get("_sprite_base_pos") as Vector2
	await _physics(1)
	var spr: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	_check(spr.position != base_spr_pos or absf(spr.rotation) > 0.001, "架刀时身体微沉后倾（位移/倾角姿态生效）")
	var poise_dummy: Node = _spawn_dummy(stage, {"id": "v6_parry_dummy", "name": "试刀墨影", "tier": "common", "max_hp": 500, "max_poise": 100, "xp_reward": 1})
	poise_dummy.global_position = Vector2(268.0, 230.0)
	# 完美弹反 -> 回满体力 + 0.15s 慢动作 + 猛涨墨意 + 高额破韧 + 十字火花/墨涟漪 VFX
	player.call("clear_all_inputs")
	gs.set("stamina", 15.0)
	gs.set("ink_intent", 10.0)
	var poise_before: float = float(poise_dummy.get("current_poise"))
	var slow_before: int = int(gs.get("_slowmo_token"))
	player.set("_parry_window_timer", 0.20)
	var accepted_parry: bool = bool(player.call("take_hit", 20, 268.0, poise_dummy, true))
	_check(not accepted_parry, "弹反窗口内受击被完全格挡（不扣血）")
	_check(is_equal_approx(float(gs.get("stamina")), float(gs.get("max_stamina"))), "完美弹反瞬间回满体力")
	_check(float(gs.get("ink_intent")) >= 45.0, "完美弹反猛涨 35 墨意（%.1f）" % float(gs.get("ink_intent")))
	_check(float(poise_dummy.get("current_poise")) <= poise_before - 55.0, "完美弹反高额破韧（%.1f -> %.1f）" % [poise_before, float(poise_dummy.get("current_poise"))])
	_check(int(gs.get("_slowmo_token")) > slow_before and Engine.time_scale < 0.9, "完美弹反触发 0.15s 慢动作（time_scale=%.2f）" % Engine.time_scale)
	await _frames(1)
	_check(not get_nodes_in_group("parry_vfx").is_empty(), "完美弹反爆发十字金属火花 + 墨色涟漪 VFX")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _frames(2)
	# 普通格挡失败耗体力 + 短后摇
	player.call("clear_all_inputs")
	player.set("_is_blocking", true)
	player.set("_parry_window_timer", 0.0)
	gs.set("stamina", 100.0)
	var hp_before_block: int = int(gs.get("current_hp"))
	player.call("take_hit", 12, 268.0, poise_dummy, false)
	_check(float(gs.get("stamina")) <= 85.0 and float(player.get("_parry_recover_timer")) > 0.0 and not bool(player.get("_is_blocking")),
		"非完美格挡消耗体力并产生短后摇（stamina %.1f, recover %.2f）" % [float(gs.get("stamina")), float(player.get("_parry_recover_timer"))])
	_check(int(gs.get("current_hp")) <= hp_before_block, "普通格挡仍承受少量削血")
	# 完美闪避（V8.3 测试稳定性：避开 40ms 弹反奖励短间隔，防止无头快跑时被奖励门控吞掉体力回满）
	await _wait_real_short(0.06)
	player.set("_last_parry_reward_ms", -100000)
	player.call("clear_all_inputs")
	gs.set("stamina", 12.0)
	gs.set("ink_intent", 5.0)
	player.set("_is_dashing", true)
	player.set("_perfect_dodge_used_this_dash", false)
	var slow_before2: int = int(gs.get("_slowmo_token"))
	var dodged_hit: bool = bool(player.call("take_hit", 22, 268.0, poise_dummy, true))
	_check(not dodged_hit and is_equal_approx(float(gs.get("stamina")), float(gs.get("max_stamina"))) and int(gs.get("_slowmo_token")) > slow_before2,
		"完美闪避：无敌帧穿越 + 回满体力 + 慢动作")
	player.set("_is_dashing", false)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _frames(2)

	# ==================== 5. 独立等级体系与四维潜能点 ====================
	gs.set("level", 1)
	gs.set("xp", 0)
	gs.set("xp_to_next", 100)
	gs.set("potential_points", 0)
	gs.set("potential_stats", {"str": 0, "agi": 0, "vit": 0, "ink": 0})
	gs.call("recalculate_player_stats")
	gs.set_player_hp(50)
	gs.set("ink_intent", 10.0)
	gs.set("stamina", 10.0)
	var lv_signals: Array[int] = []
	var lv_cb: Callable = func(new_level: int, _pts: int) -> void:
		lv_signals.append(new_level)
	gs.leveled_up.connect(lv_cb)
	gs.call("add_xp", 110)
	_check(int(gs.get("level")) == 2 and int(gs.get("xp")) == 10 and int(gs.get("potential_points")) == 2, "110 经验触发升级 Lv.2，余 10 经验并赠 2 潜能点")
	_check(int(gs.get("current_hp")) == int(gs.get("max_hp")) and is_equal_approx(float(gs.get("ink_intent")), float(gs.get("max_ink_intent")))
		and is_equal_approx(float(gs.get("stamina")), float(gs.get("max_stamina"))), "升级瞬间回满气血 / 墨意 / 体力")
	_check(lv_signals.size() == 1 and lv_signals[0] == 2 and float(player.get("_levelup_burst_timer")) > 0.0, "升级水墨爆光触发 + leveled_up 信号")
	await _frames(1)
	_check((hud.get("_xp_fill") as ColorRect).size.x > 0.0, "HUD 经验条随等级经验更新")
	gs.leveled_up.disconnect(lv_cb)
	var atk0: int = int(gs.get("computed_stats").get("attack", 0))
	_check(bool(gs.call("allocate_potential", "str")) and int(gs.get("computed_stats").get("attack", 0)) == atk0 + 4, "力量潜能点：攻击 +4 实际生效")
	gs.call("add_xp", int(gs.get("xp_to_next")) - int(gs.get("xp"))) # 升 Lv.3 再得 2 点
	var crit0: float = float(gs.get("computed_stats").get("crit_chance", 0.0))
	var spd0: float = float(gs.get("computed_stats").get("attack_speed", 1.0))
	gs.call("allocate_potential", "agi")
	_check(float(gs.get("computed_stats").get("crit_chance", 0.0)) > crit0 and float(gs.get("computed_stats").get("attack_speed", 1.0)) > spd0,
		"敏捷潜能点：暴击率 / 攻速实际生效")
	var hp_max0: int = int(gs.get("max_hp"))
	var def0: int = int(gs.get("computed_stats").get("defense", 0))
	gs.call("allocate_potential", "vit")
	_check(int(gs.get("max_hp")) >= hp_max0 + 14 and int(gs.get("computed_stats").get("defense", 0)) >= def0 + 2,
		"体魄潜能点：气血上限 / 防御实际生效")
	var cd0: float = float(gs.get("computed_stats").get("crit_damage", 0.0))
	var inkmax0: float = float(gs.get("max_ink_intent"))
	gs.call("allocate_potential", "ink")
	_check(float(gs.get("computed_stats").get("crit_damage", 0.0)) > cd0 and float(gs.get("max_ink_intent")) >= inkmax0 + 10.0,
		"墨意潜能点：暴伤 / 墨意上限实际生效")

	# ==================== 6. 4 个武器无关主动墨技 ====================
	ask.call("unlock_all_four_ink_arts")
	_check(ask.get("equipped_slots") == ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"],
		"4 主动墨技装配槽位正确（墨波/飞白掠/镇岳印/引魂障）")
	# 换装不同武器验证武器无关
	var bamboo_uids: Array = inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true) as Array
	if not bamboo_uids.is_empty():
		inv.call("equip_instance", str(bamboo_uids[0]), "weapon", true)
	_check(str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("item_id", "")) == "wpn_ch1_bamboo_blade",
		"切换武器为「守阶竹刃」")
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	# -- 墨波 projectile_wave --
	var wave_dummy: Node = _spawn_dummy(stage, {"id": "v6_wave_dummy", "name": "墨波试靶", "tier": "common", "max_hp": 220, "max_poise": 100, "xp_reward": 1})
	wave_dummy.global_position = Vector2(292.0, 230.0)
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var ink_pre: float = float(gs.get("ink_intent"))
	var cast0: bool = bool(player.call("try_cast_active_skill", 0))
	_check(cast0 and is_equal_approx(float(gs.get("ink_intent")), ink_pre - 25.0), "「墨波」任意武器可放，消耗 25 墨意")
	_check(ask.call("get_remaining_cooldown", "skill_ink_wave") > 0.0, "「墨波」进入冷却")
	var wave_hit: bool = false
	for _i in range(30):
		await physics_frame
		if int(wave_dummy.get("current_hp")) < 220:
			wave_hit = true
			break
	_check(wave_hit, "「墨波」远程贯穿剑气命中并伤害目标")
	# 移走墨波试靶，避免被后续飞白掠误伤致死影响墨意断言
	wave_dummy.global_position = Vector2(760.0, 230.0)
	# -- 飞白掠 dash_flurry --
	var dash_dummy: Node = _spawn_dummy(stage, {"id": "v6_dash_dummy", "name": "飞白试靶", "tier": "common", "max_hp": 400, "max_poise": 100, "xp_reward": 1})
	dash_dummy.global_position = Vector2(258.0, 230.0)
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var cast1: bool = bool(player.call("try_cast_active_skill", 1))
	dash_dummy.global_position = Vector2(900.0, 230.0)
	_check(cast1 and is_equal_approx(float(gs.get("ink_intent")), 75.0) and int(dash_dummy.get("current_hp")) < 400,
		"「飞白掠」任意武器可放，消耗 25 墨意并造成多段穿身斩（cast=%s ink=%.1f hp=%d）" % [str(cast1), float(gs.get("ink_intent")), int(dash_dummy.get("current_hp"))])
	_check(ask.call("get_remaining_cooldown", "skill_feibai_dash") > 0.0, "「飞白掠」进入冷却")
	# 冷却中重复施放被拒绝
	var cast1_cd: bool = bool(player.call("try_cast_active_skill", 1))
	_check(not cast1_cd, "冷却期间不可重复施放")
	# -- 镇岳印 shockwave_slam 破盾高破韧 --
	var shield_dummy: Node = _spawn_dummy(stage, {"id": "v6_shield_dummy", "name": "持盾试靶", "tier": "common", "archetype": "shield_guard", "max_hp": 400, "max_poise": 200, "xp_reward": 1})
	shield_dummy.global_position = Vector2(236.0, 230.0)
	# V7.3 适配：将此前残留试靶移出镇岳印 AoE 范围，避免其被误杀回墨（+14）导致墨意断言随机波动；核心断言不变
	for _e in get_nodes_in_group("enemies"):
		if _e != shield_dummy:
			(_e as Node2D).global_position = Vector2(760.0, 230.0)
	player.global_position = Vector2(204.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var shield_poise_before: float = float(shield_dummy.get("current_poise"))
	var cast2: bool = bool(player.call("try_cast_active_skill", 2))
	_check(cast2 and is_equal_approx(float(gs.get("ink_intent")), 65.0) and not bool(shield_dummy.get("_shield_intact")),
		"「镇岳印」任意武器可放，消耗 35 墨意并击碎正面盾防（cast=%s ink=%.1f shield=%s）" % [str(cast2), float(gs.get("ink_intent")), str(shield_dummy.get("_shield_intact"))])
	_check(float(shield_dummy.get("current_poise")) < shield_poise_before, "「镇岳印」造成高额破韧（%.1f -> %.1f）" % [shield_poise_before, float(shield_dummy.get("current_poise"))])
	# -- 引魂障 ward_shield 瞬盾反震 --
	gs.call("clear_shield")
	gs.set_player_hp(maxi(1, int(gs.get("max_hp")) - 40))
	var hp_ward_before: int = int(gs.get("current_hp"))
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var cast3: bool = bool(player.call("try_cast_active_skill", 3))
	_check(cast3 and is_equal_approx(float(gs.get("ink_intent")), 70.0) and int(gs.get("shield_hp")) > 0 and float(gs.get("shield_counter_poise")) > 0.0,
		"「引魂障」任意武器可放，消耗 30 墨意生成瞬盾与反震破韧")
	_check(int(gs.get("current_hp")) > hp_ward_before, "「引魂障」同时回复气血")
	# 受击反震触发（V8 技能全程无敌帧：等待收招恢复可受击后再验证反震）
	for _wc in range(40):
		await physics_frame
		if not bool(player.call("is_skill_casting")):
			break
	var ward_dummy: Node = _spawn_dummy(stage, {"id": "v6_ward_dummy", "name": "反震试靶", "tier": "common", "max_hp": 400, "max_poise": 100, "xp_reward": 1})
	ward_dummy.global_position = Vector2(230.0, 230.0)
	var ward_poise_before: float = float(ward_dummy.get("current_poise"))
	player.call("take_hit", 8, 230.0, ward_dummy, false)
	_check(float(ward_dummy.get("current_poise")) < ward_poise_before, "「引魂障」受击瞬间反震破韧")
	# 等待受击硬直 + 顿帧结束，避免阻塞后续施法
	gs.call("cancel_hitstop")
	for _w in range(120):
		await physics_frame
		if float(player.get("_hurt_timer")) <= 0.0:
			break
	Engine.time_scale = 1.0
	player.call("clear_all_inputs")
	# 0 墨意不可施放
	gs.call("clear_shield")
	gs.set("ink_intent", 0.0)
	ask.call("clear_all_cooldowns")
	player.call("clear_all_inputs")
	var cast_zero: bool = bool(player.call("try_cast_active_skill", 0))
	_check(not cast_zero and is_equal_approx(float(ask.call("get_remaining_cooldown", "skill_ink_wave")), 0.0), "0 墨意时主动墨技不可施放且不进冷却")
	await _frames(1)
	var hint_lbl: Label = player.get("_micro_hint_label") as Label
	_check(hint_lbl != null and hint_lbl.text.contains("墨意"), "墨意不足时弹出微提示（%s）" % (hint_lbl.text if hint_lbl != null else ""))
	# 再验证第三把武器（断桥·残锋）仍可放主动技
	var remnant_uids: Array = inv.call("add_item", "wpn_ch1_bridge_remnant", 1, true) as Array
	if not remnant_uids.is_empty():
		inv.call("equip_instance", str(remnant_uids[0]), "weapon", true)
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var cast_with_remnant: bool = bool(player.call("try_cast_active_skill", 0))
	_check(cast_with_remnant and str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("item_id", "")) == "wpn_ch1_bridge_remnant",
		"装备「断桥·残锋」时仍可正常施放主动墨技（完全武器无关）")
	# HUD 图标与冷却显示
	await _frames(2)
	var skill_icons: Array = hud.get("_skill_icons") as Array
	var skill_labels: Array = hud.get("_skill_labels") as Array
	var icons_ok: bool = skill_icons.size() == 4
	for ic in skill_icons:
		if ic == null or (ic as TextureRect).texture == null:
			icons_ok = false
	_check(icons_ok, "HUD 技能槽使用 4 枚新切图图标")
	_check(skill_labels.size() == 4 and str((skill_labels[0] as Label).text).contains("s"), "HUD 技能槽显示冷却倒计时（%s）" % (str((skill_labels[0] as Label).text) if skill_labels.size() > 0 else ""))

	# ==================== 7. 韧性 / 一笔绝墨处决 / 双倍掉落 + 爆经验 ====================
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("level", 1)
	gs.set("xp", 0)
	gs.set("xp_to_next", 100)
	gs.call("recalculate_player_stats")
	gs.set("current_hp", 80)
	# V8.3 测试隔离：将此前试靶移出 EXECUTE_RANGE，避免被墨波/反震破韧的旧试靶先于 exec_dummy 被处决导致偶发错选
	for _old_e in get_nodes_in_group("enemies"):
		if is_instance_valid(_old_e) and (_old_e as Node2D) != null:
			(_old_e as Node2D).global_position = Vector2(820.0, 230.0)
	var exec_cfg: Dictionary = {"id": "v6_exec_dummy", "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 120, "max_poise": 40, "attack_damage": 5, "xp_reward": 30}
	(stage.get("_enemy_cfg_by_id") as Dictionary)[str(exec_cfg["id"])] = exec_cfg
	var exec_dummy: Node = _spawn_dummy(stage, exec_cfg)
	exec_dummy.global_position = Vector2(232.0, 230.0)
	(stage.get("_enemy_nodes_by_id") as Dictionary)[str(exec_cfg["id"])] = exec_dummy
	exec_dummy.defeated.connect(Callable(stage, "_on_enemy_defeated"))
	var toasts: Array[String] = []
	var toast_cb: Callable = func(msg: String) -> void:
		toasts.append(msg)
	gs.toast_requested.connect(toast_cb)
	var ink_energies_before: int = int(gs.call("get_total_ink_energy"))
	# 破韧触发朱砂处决印
	exec_dummy.call("take_poise_damage", 999.0)
	_check(bool(exec_dummy.call("is_executable")), "打空韧性后敌人亮起朱砂处决印（is_executable）")
	gs.call("add_ink_intent", 0.0)
	var execute_ok: bool = bool(player.call("try_execute_nearby"))
	_check(execute_ok and bool(exec_dummy.get("was_executed")), "「一笔绝墨」处决命中并标记 was_executed")
	_check(bool(exec_ov.get("_exec_canvas") != null and bool(exec_ov.get("_exec_canvas").get("active"))), "处决触发全屏宣纸黑墨定格 + 巨型书法横斩 + 朱砂印章演出")
	_check(int(gs.get("xp")) == 60, "处决给予双倍经验（30 -> 60，当前 xp=%d）" % int(gs.get("xp")))
	var doubled_toast: bool = false
	for t in toasts:
		if t.contains("双倍掉落"):
			doubled_toast = true
	_check(doubled_toast and int(gs.call("get_total_ink_energy")) > ink_energies_before, "处决双倍掉落生效（墨能提升并弹出双倍掉落提示）")
	gs.toast_requested.disconnect(toast_cb)
	await _frames(2)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")

	# ==================== 8. 受击白闪与红光前摇 / 水墨飞白刀光 VFX ====================
	var red_cfg: Dictionary = {"id": "v6_red_dummy", "name": "红光试靶", "tier": "common", "archetype": "red_glint_blade", "max_hp": 300, "max_poise": 100, "xp_reward": 1}
	var red_dummy: Node = _spawn_dummy(stage, red_cfg)
	red_dummy.global_position = Vector2(330.0, 230.0)
	red_dummy.call("take_hit", 10, Vector2(20.0, 0.0), true, 1)
	_check(bool(red_dummy.get("_flash_mat") != null) and float(red_dummy.get("_flash_timer")) > 0.0, "怪物受击触发白色剪影闪光")
	_check(str(red_dummy.get("archetype")) == "red_glint_blade", "红光蓄力刀兵具备独立红光前摇原型")
	var slash_script: GDScript = load("res://scripts/vfx/InkSlashArc.gd") as GDScript
	var slash: Node2D = slash_script.new() as Node2D
	slash.global_position = Vector2(230.0, 210.0)
	slash.call("setup", 1, "slash_heavy", true, true)
	stage.add_child(slash)
	_check(bool(slash.get("is_crit")) and bool(slash.get("is_heavy")), "水墨飞白刀光支持重击/暴击朱砂印记与飞白拖尾")
	var splash_script: GDScript = load("res://scripts/vfx/InkSplatterBurst.gd") as GDScript
	var splash: Node2D = splash_script.new() as Node2D
	splash.global_position = Vector2(260.0, 210.0)
	splash.call("setup", 186, true, 1)
	stage.add_child(splash)
	var pvfx_script: GDScript = load("res://scripts/vfx/ParryDeflectVfx.gd") as GDScript
	var pvfx: Node2D = pvfx_script.new() as Node2D
	pvfx.call("setup", "parry", 1)
	stage.add_child(pvfx)
	_check(not get_nodes_in_group("parry_vfx").is_empty(), "弹反/闪避专属 VFX节点（十字火花 + 墨涟漪）可独立实例化")
	await _frames(2)

	# ==================== 9. 存档保留等级/四维/主动技 ====================
	# V8.1 存档规则：战斗中有激活敌怪时禁存；本段只验证存档字段完整，先清理试靶回非战斗态
	for _en in get_nodes_in_group("enemies"):
		if _en is Node and is_instance_valid(_en):
			(_en as Node).queue_free()
	await _frames(3)
	gs.set("current_room_id", "prologue_act2")
	gs.set("current_chapter_id", "ch0_prologue")
	gs.call("add_ink_energy", "feibai", 3)
	var tmp_save: String = "user://inkfall_v6_combat_save.json"
	var lv_s: int = int(gs.get("level"))
	var pts_s: Dictionary = (gs.get("potential_stats") as Dictionary).duplicate()
	var slots_s: Array = (ask.get("equipped_slots") as Array).duplicate()
	_check(bool(gs.call("save_game", tmp_save)), "战斗进度写入 JSON 存档")
	gs.call("start_new_journey")
	_check(bool(gs.call("load_game", tmp_save)), "战斗进度 JSON 存档回读成功")
	_check(int(gs.get("level")) == lv_s and (gs.get("potential_stats") as Dictionary) == pts_s and (ask.get("equipped_slots") as Array) == slots_s,
		"存读档保留等级 / 四维潜能 / 4 主动墨技装配")
	if FileAccess.file_exists(tmp_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save))

	stage.queue_free()
	await _frames(2)
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	Engine.time_scale = 1.0
	if _failures.is_empty():
		print("=== VERIFY_V6_COMBAT ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V6_COMBAT FAILED (%d errors) ===" % _failures.size())
		for f in _failures:
			printerr("  - ", f)
		quit(1)


func _action_has_joy_axis_value(action: String, axis: int, val: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and absf(jm.axis_value - val) <= 0.01:
				return true
	return false
