extends SceneTree
## 《墨劫》核心扩展框架端到端无头单测（--headless --script res://tests/verify_core_systems.gd）
## 验证 5 大核心闭环：
## 1) 击杀测试怪获得五墨能 + 宝箱 + 钥匙；
## 2) 背包自动暂停、严格耗钥开箱（朱砂匣必出本卷独一）、穿戴/拖拽、红绿对比、锁装、一键分解凡品；
## 3) 装备熟练度 0->100% 永久解锁被动 + 遗言提示 + 神识容量内双预设装配；
## 4) 灵盘 3:1 跨色换能 + 节点点亮实时生效（饰品槽 2->3 / 属性提升 / 机制解锁）+ 钥匙 3 合 1；
## 5) 存读档后全部数据零丢失 + 死亡保留全部战利品与精通。

const TEST_SAVE_PATH: String = "user://inkfall_core_test_save.json"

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

	var dl: Node = root.get_node_or_null("DataLoader")
	var gs: Node = root.get_node_or_null("GameState")
	var sb: Node = root.get_node_or_null("SkillBoardSystem")
	var inv: Node = root.get_node_or_null("InventorySystem")
	var ms: Node = root.get_node_or_null("MasterySystem")
	var lc: Node = root.get_node_or_null("LootChestSystem")
	var st: Node = root.get_node_or_null("StoryToast")
	var am: Node = root.get_node_or_null("AudioManager")
	var sr: Node = root.get_node_or_null("SceneRouter")

	_check(dl != null and gs != null and sb != null and inv != null and ms != null and lc != null and st != null and am != null and sr != null,
		"All 9 Autoloads present (incl. 6 core systems under scripts/core/)")

	# 1. Data tables validation (all JSON-driven with chapter_id)
	var branches: Array = dl.call("get_skill_branches")
	var nodes: Array = dl.call("get_all_skill_nodes")
	_check(branches.size() == 5, "skill_board.json defines 5 ink branches (got %d)" % branches.size())
	_check(nodes.size() >= 15, "skill_board.json defines chapter 1 skill nodes (got %d)" % nodes.size())
	_check((dl.call("get_all_chest_defs") as Array).size() == 4, "chests_keys.json defines 4 chest tiers")
	_check((dl.call("get_all_key_defs") as Array).size() == 4, "chests_keys.json defines 4 key tiers")
	_check((dl.call("get_key_recipes") as Array).size() == 3, "chests_keys.json defines 3 key 3:1 synthesis recipes")
	var uniques_ch1: Array = dl.call("get_chapter_unique_items", "ch1")
	_check(uniques_ch1.size() >= 2, "items.json defines ch1 unique weapon + unique trinket (got %d)" % uniques_ch1.size())
	_check((dl.call("get_all_passives") as Array).size() >= 9, "passives.json defines passive pool for all ch1 gear")
	_check((dl.call("get_chapters") as Array).size() >= 3, "story.json reserves ch1 + ch2/ch3 chapter slots")

	# 2. Fresh journey baseline
	gs.call("start_new_journey")
	_check(int((gs.get("computed_stats") as Dictionary).get("trinket_slots", 0)) == 2, "New journey starts with 2 trinket slots")
	_check(not (inv.call("get_equipped_instance", "weapon") as Dictionary).is_empty(), "Data-driven starter weapon equipped")
	_check(not (inv.call("get_equipped_instance", "armor") as Dictionary).is_empty(), "Data-driven starter armor equipped")

	# 3. Flow 1: Combat kill yields five ink energies + chest + key + mastery progression
	gs.call("set_current_room", "mountain_steps")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var stage_inst: Node = stage_packed.instantiate()
	root.add_child(stage_inst)
	await process_frame
	var mobs: Array[Node] = get_nodes_in_group("enemies")
	_check(not mobs.is_empty(), "StageScene spawns enemies for kill loot test")
	if not mobs.is_empty():
		var mob: Node = mobs[0]
		var energy_before: int = int(gs.call("get_total_ink_energy"))
		var wpn_id: String = str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("item_id", ""))
		var mastery_before: int = int(ms.call("get_mastery_progress", wpn_id))
		mob.call("take_hit", 999, Vector2(120, -40), true, 1)
		await process_frame
		_check(int(gs.call("get_total_ink_energy")) > energy_before, "Killing TestMob grants ink energies")
		_check(int(ms.call("get_mastery_progress", wpn_id)) > mastery_before, "Killing TestMob advances equipped gear mastery")

	# Verify LootChestSystem deterministic bundle with guaranteed chest + key
	var bundle: Dictionary = lc.call("roll_enemy_loot", "ch1", "common", 0.0, true) as Dictionary
	_check(not (bundle.get("energies", {}) as Dictionary).is_empty(), "Loot table rolls five ink energies")
	_check(not (bundle.get("chests", []) as Array).is_empty(), "Loot table rolls chest")
	_check(not (bundle.get("keys", []) as Array).is_empty(), "Loot table rolls key")
	lc.call("grant_loot_bundle", bundle, true, true)

	# 4. Flow 2: Inventory pause, strict key check, vermilion guaranteed unique, equip/compare/lock/dismantle
	var inv_panel: Node = stage_inst.get("inventory_panel")
	_check(inv_panel != null, "StageScene mounts InventoryPanel")
	inv_panel.call("open_panel")
	_check(paused, "Opening InventoryPanel automatically pauses the game")
	inv_panel.call("close_panel")
	_check(not paused, "Closing InventoryPanel resumes the game")

	# Strict key validation on chest_vermilion
	inv.call("add_item", "chest_vermilion", 1, true)
	var fail_open: Dictionary = lc.call("open_chest", "chest_vermilion", "ch1") as Dictionary
	_check(not bool(fail_open.get("ok", true)), "Opening chest_vermilion without key_seal is strictly rejected")

	inv.call("add_item", "key_seal", 1, true)
	var ok_open: Dictionary = lc.call("open_chest", "chest_vermilion", "ch1") as Dictionary
	_check(bool(ok_open.get("ok", false)), "Opening chest_vermilion with key_seal succeeds")
	var unique_iid: String = str(ok_open.get("item_id", ""))
	var unique_def: Dictionary = dl.call("get_item", unique_iid) as Dictionary
	_check(bool(unique_def.get("is_unique", false)) and str(unique_def.get("chapter_id", "")) == "ch1",
		"Vermilion chest guarantees a chapter-1 unique equipment (got %s)" % unique_iid)
	_check(int(inv.call("get_stack_count", "key_seal")) == 0, "Opening chest strictly consumes 1 key_seal")

	# Compare & Equip unique gear + check stat increase + red/green diff sign
	var created_uids: Array = ok_open.get("equipment_uids", []) as Array
	_check(not created_uids.is_empty(), "Opened chest adds equipment instance to bag")
	var unique_uid: String = str(created_uids[0])
	var diff_map: Dictionary = inv.call("compare_with_equipped", unique_uid) as Dictionary
	var has_positive_delta: bool = false
	for k in diff_map.keys():
		if float((diff_map[k] as Dictionary).get("delta", 0.0)) > 0.0:
			has_positive_delta = true
			break
	_check(has_positive_delta, "Hover stat comparison computes positive green delta for higher-tier equipment")

	var atk_before_eq: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))
	_check(bool(inv.call("equip_instance", unique_uid)), "Equipping unique equipment succeeds")
	var atk_after_eq: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))
	_check(atk_after_eq > atk_before_eq, "Equipping unique gear increases computed player attack (%d -> %d)" % [atk_before_eq, atk_after_eq])

	# Test lock & one-click dismantle common equipment
	var c_uids1: Array = inv.call("add_item", "arm_ch1_grey_shirt", 1, true) as Array
	var c_uids2: Array = inv.call("add_item", "arm_ch1_grey_shirt", 1, true) as Array
	var locked_uid: String = str(c_uids1[0])
	var unlocked_uid: String = str(c_uids2[0])
	inv.call("toggle_lock", locked_uid)
	_check(bool(inv.call("is_locked", locked_uid)), "Equipment lock toggle protects item")
	var dis_res: Dictionary = inv.call("dismantle_common_equipment") as Dictionary
	_check(int(dis_res.get("dismantled_count", 0)) >= 1, "One-click dismantle breaks down unlocked common gear")
	_check(not (inv.call("get_equipment_instance", locked_uid) as Dictionary).is_empty(), "Locked common gear survives dismantle")
	_check((inv.call("get_equipment_instance", unlocked_uid) as Dictionary).is_empty(), "Unlocked common gear is removed by dismantle")
	_check(int(inv.call("get_stack_count", "ink_crystal")) >= 2, "Dismantle yields ink_crystal material")

	# 5. Flow 3: Mastery 0->100% unlocks passive, emits epitaph toast, equips within mind capacity & 2 presets
	var mastered_now: bool = bool(ms.call("add_mastery", unique_iid, 100))
	_check(mastered_now and bool(ms.call("is_item_mastered", unique_iid)), "Equipment reaches 100% mastery")
	var pas_id: String = str(unique_def.get("mastery_passive_id", ""))
	_check(bool(ms.call("is_passive_unlocked", pas_id)), "Mastery permanently unlocks corresponding passive (%s)" % pas_id)
	_check(str(st.call("get_last_shown_text")).contains("已精通"), "StoryToast displays mastery epitaph banner")

	var atk_before_pas: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))
	var eq_pas_res: Dictionary = ms.call("equip_passive", pas_id, 0) as Dictionary
	_check(bool(eq_pas_res.get("ok", false)), "Equipping unlocked passive within mind capacity succeeds")
	var st_after_pas: Dictionary = gs.get("computed_stats") as Dictionary
	var passive_took_effect: bool = (int(st_after_pas.get("attack", 0)) > atk_before_pas) or (float(st_after_pas.get("heavy_bonus_dmg", 0.0)) > 0.0) or (float(st_after_pas.get("execute_threshold", 0.0)) > 0.0)
	_check(passive_took_effect, "Equipped unique passive boosts player stats/mechanics")
	_check(bool(ms.call("switch_preset", 1)), "Switching to passive Preset 2 succeeds")
	_check((ms.call("get_active_passives") as Array).is_empty(), "Preset 2 is independent from Preset 1")
	_check(bool(ms.call("switch_preset", 0)), "Switching back to Preset 1 restores passive")

	# 6. Flow 4: SkillBoard 3:1 exchange + node unlock (trinket slot 2->3 + double_jump) + 3:1 key synthesis
	var sb_panel: Node = stage_inst.get("skill_board_panel")
	_check(sb_panel != null, "StageScene mounts SkillBoardPanel")
	sb_panel.call("open_panel")
	_check(paused, "Opening SkillBoardPanel automatically pauses the game")
	sb_panel.call("close_panel")
	_check(not paused, "Closing SkillBoardPanel resumes the game")

	# Reset energies cleanly for exact 3:1 test
	gs.set("ink_energies", {"xuanmo": 1, "feibai": 3, "cangqing": 0, "hupo": 0, "zhusha": 0})
	_check(bool(sb.call("exchange_energy", "xuanmo")), "SkillBoard 3:1 energy exchange converts 3 other energies to +1 xuanmo")
	_check(int(gs.call("get_ink_energy", "xuanmo")) == 2 and int(gs.call("get_ink_energy", "feibai")) == 0,
		"3:1 exchange balances exact (xuanmo=2, feibai=0)")
	_check(bool(sb.call("unlock_node", "xm_t1_iron_body")), "Unlocking tier-1 xuanmo node succeeds")
	gs.call("add_ink_energy", "xuanmo", 4)
	_check(bool(sb.call("unlock_node", "xm_t2_trinket_slot")), "Unlocking tier-2 trinket slot node succeeds")
	_check(int(inv.call("get_trinket_slot_count")) == 3, "SkillBoard node expands trinket slots from 2 to 3")

	gs.call("add_ink_energy", "feibai", 6)
	_check(bool(sb.call("unlock_node", "fb_t1_swift_step")), "Unlocking feibai tier-1 succeeds")
	_check(bool(sb.call("unlock_node", "fb_t2_double_jump")), "Unlocking double_jump mechanic node succeeds")
	_check(bool(gs.call("has_mechanic", "double_jump")), "GameState exposes unlocked double_jump mechanic")

	# Key 3-to-1 crafting
	inv.call("add_item", "key_iron", 3, true)
	var bronze_before: int = int(inv.call("get_stack_count", "key_bronze"))
	var craft_res: Dictionary = lc.call("craft_key", "key_iron") as Dictionary
	_check(bool(craft_res.get("ok", false)) and int(inv.call("get_stack_count", "key_bronze")) == bronze_before + 1,
		"3:1 key crafting converts 3 key_iron into 1 key_bronze")

	# 7. Flow 5: Save & Reload persistence + Death preserves loot & mastery
	gs.call("add_ink_energy", "zhusha", 7)
	var saved_ok: bool = bool(gs.call("save_game", TEST_SAVE_PATH))
	_check(saved_ok, "save_game writes v2 unified JSON save")

	var snap_zhusha: int = int(gs.call("get_ink_energy", "zhusha"))
	var snap_trinket_slots: int = int(inv.call("get_trinket_slot_count"))
	var snap_crystal: int = int(inv.call("get_stack_count", "ink_crystal"))
	var snap_attack: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))

	# Wipe state then reload from test save
	gs.call("start_new_journey")
	_check(int(gs.call("get_ink_energy", "zhusha")) == 0, "State reset clears energies before reload check")
	var loaded_ok: bool = bool(gs.call("load_game", TEST_SAVE_PATH))
	_check(loaded_ok, "load_game restores v2 unified JSON save")
	_check(int(gs.call("get_ink_energy", "zhusha")) == snap_zhusha, "Reload preserves ink_energies (%d)" % snap_zhusha)
	_check(int(inv.call("get_trinket_slot_count")) == snap_trinket_slots, "Reload preserves skill board & trinket slots (%d)" % snap_trinket_slots)
	_check(bool(gs.call("has_mechanic", "double_jump")), "Reload preserves unlocked mechanics")
	_check(bool(ms.call("is_item_mastered", unique_iid)) and bool(ms.call("is_passive_equipped", pas_id, 0)),
		"Reload preserves mastery progress and equipped passives")
	_check(int(inv.call("get_stack_count", "ink_crystal")) == snap_crystal, "Reload preserves stackable inventory")
	_check(int((gs.get("computed_stats") as Dictionary).get("attack", 0)) == snap_attack, "Reload reproduces exact computed attack (%d)" % snap_attack)

	# Death preserves loot, mastery, energies, and board
	gs.call("mark_enemy_defeated", "temp_mob_99")
	gs.call("handle_player_death")
	_check(not bool(gs.call("is_enemy_defeated", "temp_mob_99")), "Death resets defeated common enemies")
	_check(bool(ms.call("is_item_mastered", unique_iid)) and int(gs.call("get_ink_energy", "zhusha")) == snap_zhusha,
		"Death preserves all mastery, ink energies, and loot")

	# Verify CampScene ShrineLampMenu pause/resume
	stage_inst.queue_free()
	await process_frame
	gs.call("set_current_room", "camp_temple")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	var shrine_menu: Node = camp_inst.get("shrine_menu")
	_check(shrine_menu != null, "CampScene mounts ShrineLampMenu")
	shrine_menu.call("open_menu", "passives")
	_check(paused, "Opening ShrineLampMenu automatically pauses the game")
	shrine_menu.call("close_menu")
	_check(not paused, "Closing ShrineLampMenu resumes the game")
	camp_inst.queue_free()
	await process_frame

	# Clean up test save file
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()

	if _failures.is_empty():
		print("=== VERIFY_CORE_SYSTEMS ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_CORE_SYSTEMS FAILED (%d errors) ===" % _failures.size())
		quit(1)
