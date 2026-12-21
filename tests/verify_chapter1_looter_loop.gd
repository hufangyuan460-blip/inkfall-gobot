extends SceneTree
## 《墨劫》第一章主动招式（5 分支 Q/R 施放）+ 图谱锻造 + 装备副词条洗练端到端无头单测
## 运行：--headless --script res://tests/verify_chapter1_looter_loop.gd

const TEST_SAVE_PATH: String = "user://inkfall_looter_v4_save.json"

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await process_frame

	var dl: Node = root.get_node("DataLoader")
	var gs: Node = root.get_node("GameState")
	var sb: Node = root.get_node("SkillBoardSystem")
	var inv: Node = root.get_node("InventorySystem")
	var ms: Node = root.get_node("MasterySystem")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var cs: Node = root.get_node("CraftingSystem")
	var am: Node = root.get_node_or_null("AudioManager")

	_check(ask != null and cs != null, "ActiveSkillSystem and CraftingSystem Autoloads present")

	# 1. Data tables
	var ch1_skills: Array = dl.call("get_all_active_skills", "ch1")
	_check(ch1_skills.size() == 5, "skills.json defines all 5 ch1 active skills (got %d)" % ch1_skills.size())
	var ch1_recipes: Array = dl.call("get_forge_recipes", "ch1")
	_check(ch1_recipes.size() >= 2, "recipes.json defines ch1 blueprint forge recipes (got %d)" % ch1_recipes.size())
	var ch1_affixes: Array = dl.call("get_affix_pool", "ch1")
	_check(ch1_affixes.size() >= 5, "recipes.json defines ch1 affix pool (got %d)" % ch1_affixes.size())

	# 2. Fresh start + unlock first skill auto-equips into slot Q
	gs.call("start_new_journey")
	gs.call("add_ink_energy", "cangqing", 6)
	sb.call("unlock_node", "cq_t1_qi_edge")
	sb.call("unlock_node", "cq_t2_sword_wave")
	_check(str(ask.call("get_slot_skill", 0)) == "skill_cangqing_wave",
		"Unlocking first skill node auto-equips skill_cangqing_wave into Q slot")

	# 3. Blueprint forging + affix rolling + crystal reforging
	var fail_forge: Dictionary = cs.call("forge_recipe", "forge_ch1_xuanmo_greatsword") as Dictionary
	_check(not bool(fail_forge.get("ok", true)), "Forging without blueprint/materials is rejected")

	gs.call("add_ink_energy", "xuanmo", 12)
	sb.call("unlock_node", "xm_t1_iron_body")
	sb.call("unlock_node", "xm_t2_heavy_break")
	sb.call("unlock_node", "xm_t3_heavy_blueprint")
	inv.call("add_item", "ink_crystal", 12, true)
	inv.call("add_item", "crimson_ink_seal", 2, true)
	inv.call("add_item", "ink_jade_shard", 4, true)

	var ok_forge: Dictionary = cs.call("forge_recipe", "forge_ch1_xuanmo_greatsword") as Dictionary
	_check(bool(ok_forge.get("ok", false)), "Forging xuanmo greatsword succeeds once blueprint & materials owned")
	var forged_uid: String = str(ok_forge.get("uid", ""))
	var forged_inst: Dictionary = inv.call("get_equipment_instance", forged_uid) as Dictionary
	var forged_affixes: Array = forged_inst.get("affixes", []) as Array
	_check(forged_affixes.size() == 2, "Mystic forged weapon rolls 2 non-duplicate sub-affixes (got %d)" % forged_affixes.size())
	_check(str((forged_affixes[0] as Dictionary).get("id", "")) != str((forged_affixes[1] as Dictionary).get("id", "")),
		"Rolled sub-affixes on same gear are distinct")

	# Equip forged greatsword & test crystal reforging
	_check(bool(inv.call("equip_instance", forged_uid, "weapon")), "Equipping forged greatsword succeeds")
	var crystals_before: int = int(inv.call("get_stack_count", "ink_crystal"))
	var ref_res: Dictionary = cs.call("reforge_equipment", forged_uid) as Dictionary
	_check(bool(ref_res.get("ok", false)), "Reforging mystic equipment with ink_crystal succeeds")
	_check(int(inv.call("get_stack_count", "ink_crystal")) < crystals_before, "Reforging consumes ink_crystal")

	# Forge & equip cangqing jade ring to verify cooldown reduction affects active skill CD
	gs.call("add_ink_energy", "cangqing", 10)
	sb.call("unlock_node", "cq_t2_pickup_magnet")
	sb.call("unlock_node", "cq_t3_qi_blueprint")
	var cd_before_cdr: float = float(ask.call("get_effective_cooldown", "skill_cangqing_wave"))
	var ring_forge: Dictionary = cs.call("forge_recipe", "forge_ch1_cangqing_jade_ring") as Dictionary
	_check(bool(ring_forge.get("ok", false)), "Forging cangqing jade ring succeeds")
	inv.call("equip_instance", str(ring_forge.get("uid", "")))
	var cd_after_cdr: float = float(ask.call("get_effective_cooldown", "skill_cangqing_wave"))
	_check(cd_after_cdr < cd_before_cdr, "Cooldown reduction from gear lowers active skill cooldown (%.2fs -> %.2fs)" % [cd_before_cdr, cd_after_cdr])

	# 4. Unlock remaining 3 active skills and test casting ALL 5 behaviors in live StageScene
	gs.call("add_ink_energy", "feibai", 12)
	sb.call("unlock_node", "fb_t1_swift_step")
	sb.call("unlock_node", "fb_t2_double_jump")
	sb.call("unlock_node", "fb_t3_shadow_flurry")
	gs.call("add_ink_energy", "hupo", 6)
	sb.call("unlock_node", "hp_t1_soul_vitality")
	sb.call("unlock_node", "hp_t2_lamp_ward")
	gs.call("add_ink_energy", "zhusha", 12)
	sb.call("unlock_node", "zs_t1_crimson_edge")
	sb.call("unlock_node", "zs_t2_execute_mark")
	sb.call("unlock_node", "zs_t3_crimson_verdict")
	var unlocked_ch1: Array = ask.call("get_unlocked_active_skills") as Array
	_check(unlocked_ch1.size() >= 5 and unlocked_ch1.has("skill_cangqing_wave") and unlocked_ch1.has("skill_xuanmo_shatter")
		and unlocked_ch1.has("skill_feibai_flurry") and unlocked_ch1.has("skill_hupo_ward") and unlocked_ch1.has("skill_zhusha_verdict"),
		"All 5 chapter 1 active skills unlocked (plus initial basic skills; total %d)" % unlocked_ch1.size())

	gs.call("set_current_room", "mountain_steps")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var stage_inst: Node = stage_packed.instantiate()
	root.add_child(stage_inst)
	await process_frame

	var player: Node2D = stage_inst.get("player") as Node2D
	var mobs: Array[Node] = get_nodes_in_group("enemies")
	_check(player != null and not mobs.is_empty(), "StageScene ready for all 5 active skill casts")

	if player != null and not mobs.is_empty():
		var mob: Node2D = mobs[0] as Node2D
		mob.set("current_hp", 2000)
		mob.set("max_hp", 2000)
		mob.global_position = player.global_position + Vector2(56.0, 0.0)
		player.call("set_facing", 1)

		# Skill 1: ward_shield (引魂护心灯) grants shield & absorbs damage before HP
		gs.call("damage_player", 30)
		var hp_damaged: int = int(gs.get("current_hp"))
		ask.call("equip_skill", 3, "skill_hupo_ward", true)
		_check(bool(player.call("try_cast_active_skill", 3)), "Casting skill_hupo_ward (ward_shield, lantern_ward slot 3) succeeds")
		_check(int(gs.get("shield_hp")) > 0 and int(gs.get("current_hp")) > hp_damaged,
			"ward_shield grants Soul Shield (%d) and heals HP" % int(gs.get("shield_hp")))
		var hp_with_shield: int = int(gs.get("current_hp"))
		var shield_before_hit: int = int(gs.get("shield_hp"))
		gs.call("damage_player", 20)
		_check(int(gs.get("current_hp")) == hp_with_shield and int(gs.get("shield_hp")) == shield_before_hit - 20,
			"Soul Shield absorbs incoming damage before HP drops")

		# Skill 2: projectile_wave (青岚剑气) spawns piercing InkSkillProjectile
		ask.call("clear_all_cooldowns")
		ask.call("equip_skill", 0, "skill_cangqing_wave", true)
		var hp_mob_0: int = int(mob.get("current_hp"))
		_check(bool(player.call("try_cast_active_skill", 0)), "Casting skill_cangqing_wave (projectile_wave, blade_wave slot 0) succeeds")
		for _f in range(12):
			await physics_frame
		_check(int(mob.get("current_hp")) < hp_mob_0, "Piercing sword-qi projectile hits enemy across distance")

		# Skill 3: shockwave_slam (断岳破韧势) damages & applies poise stagger
		ask.call("clear_all_cooldowns")
		ask.call("equip_skill", 2, "skill_xuanmo_shatter", true)
		mob.global_position = player.global_position + Vector2(54.0, 0.0)
		var hp_mob_1: int = int(mob.get("current_hp"))
		_check(bool(player.call("try_cast_active_skill", 2)), "Casting skill_xuanmo_shatter (shockwave_slam, seal_break slot 2) succeeds")
		_check(int(mob.get("current_hp")) < hp_mob_1 and float(mob.get("_state_timer")) >= 0.70,
			"shockwave_slam deals AoE damage and applies poise stagger")

		# Skill 4: dash_flurry (逐影连斩势) dashes & multi-hits
		ask.call("clear_all_cooldowns")
		ask.call("equip_skill", 1, "skill_feibai_flurry", true)
		mob.global_position = player.global_position + Vector2(46.0, 0.0)
		var hp_mob_2: int = int(mob.get("current_hp"))
		_check(bool(player.call("try_cast_active_skill", 1)), "Casting skill_feibai_flurry (dash_flurry, dash_step slot 1) succeeds")
		_check(int(mob.get("current_hp")) < hp_mob_2, "dash_flurry deals rapid multi-hit damage")

		# Skill 5: execute_verdict (绝墨终裁) executes low-HP target
		ask.call("clear_all_cooldowns")
		ask.call("equip_skill", 0, "skill_zhusha_verdict", true)
		mob.global_position = player.global_position + Vector2(48.0, 0.0)
		mob.set("current_hp", 500) # 25% of 2000 <= 20%+10%=30% execute threshold!
		_check(bool(player.call("try_cast_active_skill", 0)), "Casting skill_zhusha_verdict (execute_verdict, blade_wave slot 0) succeeds")
		_check(int(mob.get("current_hp")) <= 0, "execute_verdict instantly executes enemy below enhanced execute threshold (hp=%d thr=%.2f)" % [int(mob.get("current_hp")), float(gs.get("computed_stats").get("execute_threshold", 0.0))])

	# 5. Save & Reload preserves active skill category slots and forged gear affixes
	ask.call("equip_skill", 0, "skill_cangqing_wave", true)
	ask.call("equip_skill", 1, "skill_feibai_flurry", true)
	var saved_affixes_json: String = JSON.stringify((inv.call("get_equipment_instance", forged_uid) as Dictionary).get("affixes", []))
	_check(bool(gs.call("save_game", TEST_SAVE_PATH)), "v2 save writes active skills & forged affixes")
	gs.call("start_new_journey")
	_check(str(ask.call("get_slot_skill", 0)) == "skill_ink_wave" and str(ask.call("get_slot_skill", 1)).is_empty(), "New journey resets to initial 1 basic skill before reload")
	_check(bool(gs.call("load_game", TEST_SAVE_PATH)), "Reload restores v2 save cleanly")
	_check(str(ask.call("get_slot_skill", 0)) == "skill_cangqing_wave" and str(ask.call("get_slot_skill", 1)) == "skill_feibai_flurry",
		"Reload preserves blade_wave slot0 & dash_step slot1 equipped active skills")
	var reloaded_affixes_json: String = JSON.stringify((inv.call("get_equipment_instance", forged_uid) as Dictionary).get("affixes", []))
	_check(reloaded_affixes_json == saved_affixes_json, "Reload preserves exact rolled equipment affixes")

	stage_inst.queue_free()
	await process_frame
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()

	if _failures.is_empty():
		print("=== VERIFY_CHAPTER1_LOOTER_LOOP ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_CHAPTER1_LOOTER_LOOP FAILED (%d errors) ===" % _failures.size())
		quit(1)
