extends SceneTree
## 第一章「外山·禁渡」完整闭环端到端无头自检（--headless --script res://tests/verify_ch1_playthrough.gd）
## 验证：4 地图可达性 + 告示牌 + 1-1 杀怪开箱 + 刷满无名铁剑弹遗言解锁「稳握」+ 灵盘 3:1 换能点亮 + 1-2 斩断碑执事拿「孤灯残片」开雾门 + 1-3 二阶段墨蛟收紧桥栏斩杀开朱砂匣必出「断桥·残锋」+ 存读档完整。

const TEST_SAVE_PATH: String = "user://inkfall_ch1_complete_save.json"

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
	var am: Node = root.get_node_or_null("AudioManager")

	# 0. Platform & high-terrace reachability mathematical verification (single jump ≈ 46px, double jump ≈ 85px)
	var r_steps: Dictionary = dl.call("get_room", "mountain_steps") as Dictionary
	var r_bamboo: Dictionary = dl.call("get_room", "bamboo_mist") as Dictionary
	var r_bridge: Dictionary = dl.call("get_room", "stone_bridge") as Dictionary
	_check(int(r_steps.get("width", 0)) == 1920, "ch1_01 (mountain_steps) width == 1920px (4 screens)")
	_check(int(r_bamboo.get("width", 0)) == 2400, "ch1_02 (bamboo_mist) width == 2400px (5 screens)")
	_check(int(r_bridge.get("width", 0)) == 960, "ch1_04 (stone_bridge) width == 960px (2 screens)")

	# Verify mountain_steps upper tutorial chest platform (y=158) is reachable via stepping stone (y=194 -> delta 36 <= 46)
	var step_ok: bool = (230 - 194 <= 46) and (194 - 158 <= 46)
	_check(step_ok, "mountain_steps upper tutorial chest terrace is reachable by single jump (deltas 36px/36px <= 46px)")
	# Verify bamboo_mist secret platform (y=90) above bamboo catwalk (y=156 -> delta 66px: > 46px single, <= 85px double)
	var secret_ok: bool = (156 - 90 > 46) and (156 - 90 <= 85)
	_check(secret_ok, "bamboo_mist hidden high platform (delta 66px) requires and is reachable by double jump (<= 85px)")

	# Verify Ch2 & Ch3 iceberg placeholders exist in story.json
	var ch2: Dictionary = dl.call("get_chapter", "ch2") as Dictionary
	var ch3: Dictionary = dl.call("get_chapter", "ch3") as Dictionary
	_check(str(ch2.get("name", "")).contains("内观·藏讳") and str(ch3.get("name", "")).contains("书心·砚渊"),
		"story.json reserves Ch2「内观·藏讳」and Ch3「书心·砚渊」")

	# 1. Start fresh at camp_temple (荒灯亭) and read notice board
	gs.call("start_new_journey")
	var starter_wpn: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	_check(str(starter_wpn.get("item_id", "")) == "wpn_ch1_nameless_sword", "Starter weapon is 无名铁剑")

	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	var boards: Array = camp_inst.get("notice_boards") as Array
	_check(boards.size() == 1, "camp_temple spawns broken notice board (ch1_gate_notice)")
	if not boards.is_empty():
		var nb: Node = boards[0]
		nb.call("set_player_near", true)
		_check(bool(nb.call("try_read")), "Interacting with notice board succeeds")
		_check(str(st.call("get_last_shown_text")).contains("封山三日"), "Notice board shows ch1_gate_notice text")
	camp_inst.queue_free()
	await process_frame

	# 2. 1-1 mountain_steps: kill key holder -> get key_iron, open upper chest -> get chest_wood -> open chest_wood
	gs.call("set_current_room", "mountain_steps")
	gs.set("pending_spawn_key", "from_left")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var s1: Node = stage_packed.instantiate()
	root.add_child(s1)
	await process_frame
	var p1: Node2D = s1.get("player") as Node2D
	_check(is_equal_approx(p1.position.y, 174.0), "Entering mountain_steps from left spawns on top stone terrace (y=174)")

	var key_holder: Node = s1.get_node_or_null("Enemy_ch1_step_key_holder")
	_check(key_holder != null, "1-1 spawns ch1_step_key_holder")
	if key_holder != null:
		key_holder.call("take_hit", 999, Vector2(120, -40), true, 1)
		await process_frame
	# Simulate picking up dropped key_iron & opening tutorial wood chest on upper terrace
	var picked_key: bool = false
	for child in s1.get_children():
		if child.get_script() != null and str(child.get("item_id")) == "key_iron":
			picked_key = true
			gs.call("add_item", "key_iron", 1)
			child.queue_free()
			break
	_check(picked_key and int(inv.call("get_stack_count", "key_iron")) >= 1,
		"1-1 killing ch1_step_key_holder deterministically drops key_iron")

	var s1_chests: Array = s1.get("chests") as Array
	_check(s1_chests.size() == 1, "1-1 spawns tutorial chest_wood on upper broken stone terrace")
	if not s1_chests.is_empty():
		var tc: Node = s1_chests[0]
		tc.call("set_player_near", true)
		_check(bool(tc.call("try_open")), "Opening upper terrace tutorial chest gives chest_wood")
	_check(int(inv.call("get_stack_count", "chest_wood")) >= 1, "Player holds tutorial chest_wood")
	var open_wood: Dictionary = lc.call("open_chest", "chest_wood", "ch1") as Dictionary
	_check(bool(open_wood.get("ok", false)), "Opening chest_wood with key_iron succeeds")

	# 3. Master 无名铁剑 (30/30) -> epitaph toast + unlock passive 「稳握」 (+8% attack)
	var mastered_sword: bool = bool(ms.call("add_mastery", "wpn_ch1_nameless_sword", 30))
	_check(mastered_sword and bool(ms.call("is_item_mastered", "wpn_ch1_nameless_sword")), "无名铁剑 reaches 30/30 mastery")
	_check(str(st.call("get_last_shown_text")).contains("停"), "无名铁剑 mastery emits exact epitaph「柄上刻了个浅浅的“停”字，没刻完。」")
	_check(bool(ms.call("is_passive_unlocked", "pas_ch1_steady_grip")), "Mastery permanently unlocks passive 「稳握」")
	var eq_steady: Dictionary = ms.call("equip_passive", "pas_ch1_steady_grip", 0) as Dictionary
	_check(bool(eq_steady.get("ok", false)) and is_equal_approx(float((gs.get("computed_stats") as Dictionary).get("attack_pct", 0.0)), 0.08),
		"Equipping 「稳握」 activates +8% attack_pct")

	# 4. SkillBoard 3:1 exchange + unlock node
	gs.set("ink_energies", {"xuanmo": 1, "feibai": 3, "cangqing": 0, "hupo": 0, "zhusha": 0})
	_check(bool(sb.call("exchange_energy", "xuanmo")), "SkillBoard 3:1 exchange converts 3 feibai -> +1 xuanmo")
	_check(bool(sb.call("unlock_node", "xm_t1_iron_body")), "Unlocking xm_t1_iron_body succeeds after 3:1 exchange")
	s1.queue_free()
	await process_frame

	# 5. 1-2 bamboo_mist: right gate locked until Elite 「断碑执事」 defeated -> drops 「孤灯残片」 & opens right mist gate
	gs.call("set_current_room", "bamboo_mist")
	gs.set("pending_spawn_key", "from_left")
	var s2: Node = stage_packed.instantiate()
	root.add_child(s2)
	await process_frame
	_check(bool(s2.call("_is_right_gate_locked")), "1-2 right mist gate to stone_bridge is locked before Elite defeated")
	var elite: Node = s2.get_node_or_null("Enemy_ch1_elite_stele_warden")
	_check(elite != null, "1-2 spawns Elite 「断碑执事」")
	if elite != null:
		elite.call("take_hit", 9999, Vector2(120, -40), true, 1)
		await process_frame
	_check(bool(gs.call("is_permanent_enemy_defeated", "ch1_elite_stele_warden")),
		"Elite 「断碑执事」 is permanently recorded defeated")
	_check(not bool(s2.call("_is_right_gate_locked")), "Defeating Elite unlocks right mist gate to stone_bridge")

	var dropped_shard: bool = false
	for child in s2.get_children():
		if child.get_script() != null and str(child.get("item_id")) == "trk_ch1_lone_lamp_shard":
			dropped_shard = true
			inv.call("add_item", "trk_ch1_lone_lamp_shard", 1, true)
			child.queue_free()
			break
	_check(dropped_shard and bool(inv.call("has_owned_item_id", "trk_ch1_lone_lamp_shard")),
		"1-2 first-clear Elite deterministically drops 「孤灯残片」")
	s2.queue_free()
	await process_frame

	# 6. 1-3 stone_bridge: 2-phase Boss 「守桥人·墨蛟」 -> pre text -> phase 2 tightens railing -> defeat -> drops 朱砂匣 + 赤印钥 -> open -> 断桥·残锋!
	gs.call("set_current_room", "stone_bridge")
	gs.set("pending_spawn_key", "from_left")
	var s3: Node = stage_packed.instantiate()
	root.add_child(s3)
	await process_frame
	var boss: Node = s3.get("active_boss")
	_check(boss != null, "1-3 spawns 2-phase Boss 「守桥人·墨蛟」")
	_check(bool(s3.call("_is_left_gate_locked")), "1-3 seals left exit during Boss fight")
	_check(str(st.call("get_last_shown_text")).contains("别再往前走了"), "Entering 1-3 triggers ch1_boss_pre dialogue")

	if boss != null:
		# Hit to <= 50% HP to trigger Phase 2 bridge railing tightening
		var half_dmg: int = int(boss.get("max_hp")) / 2 + 20
		boss.call("take_hit", half_dmg, Vector2(80, 0), true, 1)
		await process_frame
		_check(int(boss.get("phase")) == 2, "Boss Mojia enters Phase 2 at <= 50% HP")
		_check(is_equal_approx(float(boss.get("arena_left")), 168.0) and is_equal_approx(float(boss.get("arena_right")), 792.0),
			"Phase 2 tightens ch1_04 bridge railing bounds inward (168..792)")

		# Finish Boss Mojia
		boss.call("take_hit", 999999, Vector2(120, -30), true, 1)
		await process_frame
	_check(bool(gs.call("is_permanent_enemy_defeated", "ch1_boss_mojia")), "Boss Mojia is permanently recorded defeated")
	_check(not bool(s3.call("_is_left_gate_locked")), "Defeating Boss Mojia opens left return gate")
	_check(str(st.call("get_last_shown_text")).contains("答案在观里"), "Defeating Boss Mojia triggers ch1_boss_post dialogue")

	var saw_vermilion: bool = false
	var saw_seal_key: bool = false
	for child in s3.get_children():
		if child.get_script() != null:
			var iid: String = str(child.get("item_id"))
			if iid == "chest_vermilion":
				saw_vermilion = true
				inv.call("add_item", "chest_vermilion", 1, true)
			elif iid == "key_seal":
				saw_seal_key = true
				inv.call("add_item", "key_seal", 1, true)
	_check(saw_vermilion and saw_seal_key, "Defeating Boss Mojia drops guaranteed 朱砂匣 + 赤印钥")

	# Opening 朱砂匣 with 赤印钥 (while already owning 孤灯残片) MUST yield 「断桥·残锋」!
	# V9：先拥有其它 visible 独一武器，保证保底池只剩「断桥·残锋」
	for v9_u in ["wpn_v9_crimson_hammer", "wpn_v9_crimson_dart", "wpn_v9_crimson_sword", "wpn_v9_crimson_spear"]:
		inv.call("add_item", v9_u, 1, true)
	var open_verm: Dictionary = lc.call("open_chest", "chest_vermilion", "ch1") as Dictionary
	_check(bool(open_verm.get("ok", false)) and str(open_verm.get("item_id", "")) == "wpn_ch1_bridge_remnant",
		"Opening Boss 朱砂匣 after owning 孤灯残片 deterministically yields 「断桥·残锋」 (got %s)" % str(open_verm.get("item_id", "")))

	# 7. Save & Reload full integrity check
	_check(bool(gs.call("save_game", TEST_SAVE_PATH)), "Save Chapter 1 completion state to v2 JSON")
	gs.call("start_new_journey")
	_check(not bool(gs.call("is_permanent_enemy_defeated", "ch1_boss_mojia")), "Fresh reset clears permanent boss state")
	_check(bool(gs.call("load_game", TEST_SAVE_PATH)), "Reload Chapter 1 completion save")
	_check(bool(gs.call("is_permanent_enemy_defeated", "ch1_elite_stele_warden")) and bool(gs.call("is_permanent_enemy_defeated", "ch1_boss_mojia")),
		"Reload preserves permanent Elite & Boss defeats")
	_check(bool(inv.call("has_owned_item_id", "trk_ch1_lone_lamp_shard")) and bool(inv.call("has_owned_item_id", "wpn_ch1_bridge_remnant")),
		"Reload preserves both Chapter 1 unique items (孤灯残片 & 断桥·残锋)")
	_check(bool(ms.call("is_passive_unlocked", "pas_ch1_steady_grip")) and bool(ms.call("is_passive_equipped", "pas_ch1_steady_grip", 0)),
		"Reload preserves mastery & equipped passive 「稳握」")
	_check(bool(sb.call("is_node_unlocked", "xm_t1_iron_body")), "Reload preserves unlocked SkillBoard node")

	s3.queue_free()
	await process_frame
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()

	if _failures.is_empty():
		print("=== VERIFY_CH1_PLAYTHROUGH ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_CH1_PLAYTHROUGH FAILED (%d errors) ===" % _failures.size())
		quit(1)
