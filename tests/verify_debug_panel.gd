extends SceneTree
## 《墨劫》GM 调试面板（DebugPanel.tscn + DebugConsole.gd）端到端无头单测
## 验证：OS.is_debug_build() 门控、F1 呼出/收起自动暂停、资源发放、进度直达、开局号/满配体验号、场景跳转、无敌/秒杀/掉率倍率。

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
	var lc: Node = root.get_node("LootChestSystem")
	var st: Node = root.get_node("StoryToast")

	_check(OS.is_debug_build(), "Headless test runs in debug build (OS.is_debug_build() == true)")

	gs.call("start_new_journey")
	gs.call("set_current_room", "mountain_steps")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var stage_inst: Node = stage_packed.instantiate()
	root.add_child(stage_inst)
	await process_frame

	var dbg: Node = stage_inst.get("debug_panel")
	_check(dbg != null, "RoomSceneBase mounts DebugPanel in debug build")

	# F1 hotkey toggles DebugPanel & pauses/resumes cleanly
	var ev_f1: InputEventKey = InputEventKey.new()
	ev_f1.keycode = KEY_F1
	ev_f1.pressed = true
	stage_inst.call("handle_modal_input", ev_f1)
	_check(bool(dbg.call("is_open")) and paused, "Pressing F1 opens DebugPanel and pauses the game")
	stage_inst.call("handle_modal_input", ev_f1)
	_check((not bool(dbg.call("is_open"))) and (not paused), "Pressing F1 again closes DebugPanel and resumes the game")

	# 1. 资源发放：五墨能 +50、四阶匣/钥 +5、神识补满测试值
	dbg.call("grant_all_energies", 50)
	var all_e50: bool = true
	for br in gs.INK_BRANCH_IDS:
		if int(gs.call("get_ink_energy", br)) < 50:
			all_e50 = false
	_check(all_e50, "GM grant_all_energies(50) grants +50 to all 5 ink energies")

	dbg.call("grant_all_chests_and_keys", 5)
	var all_ck5: bool = true
	for ch in dl.call("get_all_chest_defs"):
		if int(inv.call("get_stack_count", str((ch as Dictionary).get("id", "")))) < 5:
			all_ck5 = false
	for ky in dl.call("get_all_key_defs"):
		if int(inv.call("get_stack_count", str((ky as Dictionary).get("id", "")))) < 5:
			all_ck5 = false
	_check(all_ck5, "GM grant_all_chests_and_keys(5) grants +5 of all 4 chests & 4 keys")

	dbg.call("fill_mind_capacity_test", 20)
	_check(int(ms.call("get_mind_capacity")) >= 20, "GM fill_mind_capacity_test raises mind capacity to 20 via GameState")

	# 2. 进度直达：刷满穿戴装备熟练度（触发遗言与被动解锁）、解锁全部灵盘节点、重置存档
	var mastered_list: Array = dbg.call("max_equipped_mastery") as Array
	_check(mastered_list.size() >= 2, "GM max_equipped_mastery masters equipped weapon & armor (got %d)" % mastered_list.size())
	_check(str(st.call("get_last_shown_text")).contains("已精通"), "GM max_equipped_mastery triggers real StoryToast epitaph banner")
	_check((ms.call("get_unlocked_passive_ids") as Array).size() >= 2, "GM max_equipped_mastery permanently unlocks corresponding passives")

	dbg.call("unlock_all_skill_nodes")
	var total_nodes: int = (dl.call("get_all_skill_nodes") as Array).size()
	_check((sb.call("get_unlocked_node_ids") as Array).size() == total_nodes,
		"GM unlock_all_skill_nodes unlocks all %d nodes via SkillBoardSystem.unlock_node" % total_nodes)
	_check(int(inv.call("get_trinket_slot_count")) == 6, "All skill nodes unlocked expands trinket slots to 6")

	dbg.call("reset_save_to_fresh", false)
	_check((sb.call("get_unlocked_node_ids") as Array).is_empty() and int(gs.call("get_total_ink_energy")) == 0,
		"GM reset_save_to_fresh cleanly resets save state")

	# 3. 预设快照：「开局号」与「满配体验号」
	dbg.call("load_preset_maxed")
	_check((sb.call("get_unlocked_node_ids") as Array).size() == total_nodes, "Preset [满配体验号] unlocks full skill board")
	_check(int(inv.call("get_trinket_slot_count")) == 6, "Preset [满配体验号] has 6 trinket slots")
	_check((ms.call("get_active_passives") as Array).size() >= 3, "Preset [满配体验号] equips mastered passives")
	_check(int((gs.get("computed_stats") as Dictionary).get("attack", 0)) >= 50, "Preset [满配体验号] has full end-chapter attack stats")

	dbg.call("load_preset_starter", false)
	_check(int(inv.call("get_trinket_slot_count")) == 2 and (sb.call("get_unlocked_node_ids") as Array).is_empty(),
		"Preset [开局号] restores clean starter state")

	# 4. 场景跳转 Boss 房解析
	var boss_rid: String = str(dbg.call("get_boss_room_id", "ch1"))
	_check(boss_rid == "stone_bridge", "Boss room lookup for ch1 resolves to stone_bridge (got %s)" % boss_rid)

	# 5. 战斗开关：无敌 / 秒杀 / 掉率倍率（1x / 5x / 100% 掉箱）
	var player: Node = stage_inst.get("player")
	var mobs: Array[Node] = get_nodes_in_group("enemies")
	_check(player != null and not mobs.is_empty(), "StageScene has Player and Enemies for combat switches test")
	if player != null:
		dbg.call("set_god_mode", true)
		var hp_before: int = int(gs.get("current_hp"))
		var hit_accepted: bool = bool(player.call("take_hit", 50, 0.0))
		_check((not hit_accepted) and int(gs.get("current_hp")) == hp_before, "God mode blocks incoming damage cleanly")
		dbg.call("set_god_mode", false)

	if player != null and not mobs.is_empty():
		var mob: Node = mobs[0]
		mob.set("current_hp", 9999)
		dbg.call("set_one_hit_kill", true)
		player.set("_attack_id", "light_1")
		player.set("_attack_data", dl.call("get_attack", "light_1"))
		player.call("_apply_attack_to_enemy", mob)
		_check(int(mob.get("current_hp")) <= 0, "One-hit kill mode eliminates high-HP enemy in a single strike")
		dbg.call("set_one_hit_kill", false)

	dbg.call("set_loot_mode", "100_chest")
	var all_dropped_chest: bool = true
	for _i in range(10):
		var b: Dictionary = lc.call("roll_enemy_loot", "ch1", "common", 0.0, false) as Dictionary
		if (b.get("chests", []) as Array).is_empty() or (b.get("keys", []) as Array).is_empty():
			all_dropped_chest = false
			break
	_check(all_dropped_chest, "Loot mode 100_chest guarantees chest + key drop on 10/10 rolls")
	dbg.call("set_loot_mode", "5x")
	_check(str(gs.get("debug_loot_mode")) == "5x", "Loot mode switches to 5x")
	dbg.call("set_loot_mode", "1x")
	_check(str(gs.get("debug_loot_mode")) == "1x", "Loot mode restores to 1x")

	stage_inst.queue_free()
	await process_frame
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()

	if _failures.is_empty():
		print("=== VERIFY_DEBUG_PANEL ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_DEBUG_PANEL FAILED (%d errors) ===" % _failures.size())
		quit(1)
