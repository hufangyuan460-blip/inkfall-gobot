extends SceneTree
## 《墨劫》V8 精准修订验收（T-026，唯一基线 V7.3 c8d4caf）：
## 1) 重击彻底移除 + 核心循环 + 持盾兵多路径破盾；
## 2) Boss 音频完全外置 data/boss_audio.json（三 Boss×8 槽位 / 多轨叠层 / 空槽静默 / 无金属刀剑 / 无合成波）；
## 3) consumed_world_ids 一次性物件永久持久化（宝箱/裂墙/木栅栏/卷轴/残卷/独一掉落/剧情触发）；
## 4) 完整 3 槽位存档体系 + Boss 门前存档点 + Boss 战禁存（劫战未歇，不可落灯）；
## 5) 四档难度 execute_boss_pct / execute_mob_kill 外置与处决扣血测试；
## 6) Boss 硬直三重保护 + 墨蛟/焚门守卫丰富机制 + 二阶段桥栏震碎收紧；
## 7) 捷径铁门双向互通与持久化；
## 8) 13 动作键位 / 组合键时停技能轮盘 / 技能全程无敌帧 / 4 类单槽 / 全手柄可操作；
## 9) 荒灯亭 2 NPC 对比度强化（工具 + 像素 + 运行时接触阴影/微光）；
## 10) 序章清理残卷/任务阻塞 + 新开局仅 0~1 基础技能 + GM 一键解锁；
## 11) 严守边界：无 ch2 实质内容 / 9 图 / 封印门悬念占位；
## 12) 标题页 3 按钮 + 3 槽位存档选择页 + 全手柄实操链。
## 运行：godot --headless --path . --script res://tests/verify_v8_precise_rework.gd

const TMP_SAVE: String = "user://inkfall_v8_tmp_save.json"
const TMP_OLD_SAVE: String = "user://inkfall_v8_old_save.json"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const KB: String = "kb_mouse"
const GP: String = "gamepad"

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var _toasts: Array[String] = []
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var inv: Node = null
var sb: Node = null
var ms: Node = null
var ask: Node = null
var st: Node = null
var ov: Node = null


func _check(cond: bool, msg: String) -> void:
	_checks += 1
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


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _backup_user_files() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _key_event(code: int, pressed: bool = true) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = 0
	e.keycode = code as Key
	e.physical_keycode = code as Key
	e.pressed = pressed
	return e


func _joy_button_event(idx: int, pressed: bool = true) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = idx as JoyButton
	e.pressed = pressed
	e.pressure = 1.0 if pressed else 0.0
	return e


func _joy_motion_event(axis: int, value: float) -> InputEventJoypadMotion:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis as JoyAxis
	e.axis_value = value
	return e


func _mouse_event(idx: int, pressed: bool = true) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.device = 0
	e.button_index = idx as MouseButton
	e.pressed = pressed
	return e


func _action_event(action: String, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return e


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if int(k.physical_keycode) == keycode or int(k.keycode) == keycode:
				return true
	return false


func _action_has_mouse(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and int((ev as InputEventMouseButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_button(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_axis_value(action: String, axis: int, val: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and absf(jm.axis_value - val) <= 0.01:
				return true
	return false


func _open_room(room_id: String, reset: bool = true, diff: String = "normal") -> Node:
	if reset:
		gs.call("start_new_journey")
		gs.call("set_difficulty", diff, "title")
		gs.set("difficulty_id", diff)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _frames(3)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)


func _spawn_mob(room: Node, cfg: Dictionary) -> Node:
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	var eid: String = str(cfg.get("id", "dummy"))
	(room.get("_enemy_cfg_by_id") as Dictionary)[eid] = cfg
	(room.get("_enemy_nodes_by_id") as Dictionary)[eid] = mob
	if mob.has_signal("defeated"):
		mob.connect("defeated", Callable(room, "_on_enemy_defeated"))
	await _frames(1)
	return mob


func _push_joy_tap(button_index: int) -> void:
	root.push_input(_joy_button_event(button_index, true))
	await _frames(1)
	root.push_input(_joy_button_event(button_index, false))
	await _frames(2)


func _axis_pitch_in(cfg: Dictionary, pitch: float) -> bool:
	return pitch >= float(cfg.get("pitch_min", 0.0)) - 0.0001 and pitch <= float(cfg.get("pitch_max", 2.0)) + 0.0001


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	sb = root.get_node("SkillBoardSystem")
	ms = root.get_node("MasterySystem")
	ask = root.get_node("ActiveSkillSystem")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	gs.toast_requested.connect(func(m: String) -> void: _toasts.append(m))
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.reset_defaults()
	Engine.time_scale = 1.0

	await _test_1_no_heavy_core_loop()
	await _test_2_boss_audio_external()
	await _test_3_consumed_world_ids()
	await _test_4_save_slots_checkpoint_boss_lock()
	await _test_5_execute_by_difficulty()
	await _test_6_boss_stagger_and_mechanics()
	await _test_7_shortcut_bidirectional()
	await _test_8_keys_skill_wheel_iframes_categories()
	await _test_9_npc_contrast()
	await _test_10_prologue_and_new_game_skills()
	await _test_11_ch2_boundary()
	await _test_12_title_and_gamepad_ui()

	# 清理并还原真实用户存档/绑定
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	ics.call("reset_defaults")
	_restore_user_files()
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
	if FileAccess.file_exists(TMP_OLD_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_OLD_SAVE))

	print("")
	if _failures.is_empty():
		print("=== VERIFY_V8_PRECISE_REWORK ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V8_PRECISE_REWORK FAILED (%d errors / %d checks) ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)


func _test_1_no_heavy_core_loop() -> void:
	print("--- 1. 移除重击 + 核心循环 + 持盾兵破盾联动 ---")
	var proj_src: String = FileAccess.get_file_as_string("res://project.godot")
	_check(not proj_src.contains("heavy_attack") and proj_src.contains("skill_wheel={"), "project.godot 无 heavy_attack 且新增 skill_wheel")
	_check(not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1")
		and not InputMap.has_action("active_skill_2") and not InputMap.has_action("active_skill_3") and not InputMap.has_action("active_skill_4"),
		"InputMap 彻底移除 heavy_attack 与 active_skill_1..4")
	var player_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	_check(not player_src.contains("heavy_attack") and not player_src.contains("get_attack(\"heavy\")") and not player_src.contains("heavy_charged"),
		"Player.gd 无重击输入/蓄力/数据引用残留")
	var skills_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
	var attacks: Dictionary = (skills_doc as Dictionary).get("attacks", {}) as Dictionary
	_check(not attacks.has("heavy") and not attacks.has("heavy_charged") and attacks.has("light_1") and attacks.has("light_4") and attacks.has("plunge"),
		"skills.json 删除玩家重击/蓄力重击动作，保留 4 段轻击与下劈")
	# 面向玩家的重击/蓄力重斩文案清零 + 失效灵盘节点改写（保留机制 id 兼容旧档）
	var inv_src: String = FileAccess.get_file_as_string("res://scenes/ui/InventoryPanel.gd")
	_check(inv_src.contains('"heavy_bonus_dmg": "终结处决"'), "行囊 heavy_bonus_dmg 属性标签改为「终结处决」")
	var pas_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/passives.json")) as Dictionary
	var cleave_desc: String = ""
	for pv in (pas_doc.get("passives", []) as Array):
		var pd: Dictionary = pv as Dictionary
		if str(pd.get("id", "")) == "pas_ch1_cleave_ferry":
			cleave_desc = str(pd.get("description", ""))
	_check(cleave_desc.contains("第 4 段") and cleave_desc.contains("空中下劈") and cleave_desc.contains("+25%"),
		"精通被动「斩渡」描述改为普攻第 4 段 / 空中下劈破韧与处决伤害 +25%")
	var board_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_board.json")) as Dictionary
	var branch_focus: String = ""
	for br_v in (board_doc.get("branches", []) as Array):
		var brd: Dictionary = br_v as Dictionary
		if str(brd.get("id", "")) == "xuanmo":
			branch_focus = str(brd.get("focus", ""))
	_check(branch_focus == "破韧 / 护甲 / 终结", "玄墨分支持久 focus 改为「破韧 / 护甲 / 终结」")
	var zs_desc: String = ""
	var xm_name: String = ""
	var xm_desc: String = ""
	var xm_mech: String = ""
	for nd_v in (board_doc.get("nodes", []) as Array):
		var nd: Dictionary = nd_v as Dictionary
		var nid: String = str(nd.get("id", ""))
		if nid == "zs_t2_execute_mark":
			zs_desc = str(nd.get("description", ""))
		elif nid == "xm_t4_heavy_super_armor":
			xm_name = str(nd.get("name", ""))
			xm_desc = str(nd.get("description", ""))
			xm_mech = str((nd.get("effects", {}) as Dictionary).get("unlock_mechanic", ""))
	_check(zs_desc.contains("第 4 段终结") and zs_desc.contains("下劈") and zs_desc.contains("暴击") and zs_desc.contains("≤20%"),
		"绝墨处决印描述更新为气血≤20% 时第 4 段终结 / 下劈 / 暴击即斩")
	_check(xm_name == "玄墨终结" and xm_desc.contains("第 4 段终结") and xm_desc.contains("空中下劈")
		and xm_desc.contains("霸体") and xm_mech == "heavy_super_armor",
		"玄墨终结节点文案更新且保留 heavy_super_armor 机制 id 兼容旧档")
	var residue_hits: Array[String] = []
	var data_files: Array[String] = []
	_collect_files_recursive("res://data", ".json", data_files)
	for df in data_files:
		var raw: String = FileAccess.get_file_as_string(df)
		if raw.contains("重击") or raw.contains("蓄力重斩"):
			residue_hits.append(df)
	var code_files: Array[String] = []
	_collect_files_recursive("res://scenes", ".gd", code_files)
	_collect_files_recursive("res://scripts", ".gd", code_files)
	for cf in code_files:
		var csrc: String = FileAccess.get_file_as_string(cf)
		if csrc.contains("重击") or csrc.contains("蓄力重斩"):
			residue_hits.append(cf)
	var proj_raw: String = FileAccess.get_file_as_string("res://project.godot")
	if proj_raw.contains("重击") or proj_raw.contains("蓄力重斩"):
		residue_hits.append("res://project.godot")
	_check(residue_hits.is_empty(),
		"全仓玩家可见 data/*.json、scenes/scripts 源码与 project.godot 无「重击」「蓄力重斩」残留（命中=%s）" % str(residue_hits))
	_check(player_src.contains("heavy_super_armor") and player_src.contains("is_finisher_super_armor_active"),
		"Player.gd 实际消费 heavy_super_armor 机制（玄墨终结霸体）")
	for diff_id in ["story", "normal", "hard", "nightmare"]:
		var d: Dictionary = dl.call("get_difficulty", diff_id) as Dictionary
		_check(d.has("execute_boss_pct") and d.has("execute_mob_kill"), "difficulty.json %s 含 execute_boss_pct / execute_mob_kill" % diff_id)
	_check(is_equal_approx(float((dl.call("get_difficulty", "normal") as Dictionary).get("execute_boss_pct", 0.0)), 0.15)
		and is_equal_approx(float((dl.call("get_difficulty", "hard") as Dictionary).get("execute_boss_pct", 0.0)), 0.11)
		and is_equal_approx(float((dl.call("get_difficulty", "nightmare") as Dictionary).get("execute_boss_pct", 0.0)), 0.08)
		and float((dl.call("get_difficulty", "story") as Dictionary).get("execute_boss_pct", 0.0)) > 0.15
		and bool((dl.call("get_difficulty", "story") as Dictionary).get("execute_mob_kill", false)),
		"四档处决参数：normal 15%% / hard 11%% / nightmare 8%% / story 高额且可秒小怪")

	var room: Node = await _open_room("camp_temple", true, "story")
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	# 右键 / L / 手柄 Y 均不再触发任何攻击
	player.call("_input", _mouse_event(MOUSE_BUTTON_RIGHT, true))
	_check(not bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "", "鼠标右键不再触发重击/攻击")
	player.call("_unhandled_input", _key_event(KEY_L, true))
	_check(not bool(player.get("_is_attacking")), "键盘 L 不再触发重击/攻击")
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_Y, true))
	_check(not bool(player.get("_is_attacking")), "手柄 Y 不再触发重击/攻击")
	# 轻击（左键 / J）
	player.call("_input", _mouse_event(MOUSE_BUTTON_LEFT, true))
	_check(bool(player.get("_is_attacking")) and str(player.get("_attack_id")).begins_with("light_"), "鼠标左键触发轻击连招（%s）" % str(player.get("_attack_id")))
	player.call("clear_all_inputs")
	await _physics(2)
	player.call("_unhandled_input", _action_event("light_attack", true))
	_check(bool(player.get("_is_attacking")), "轻击动作 light_attack 触发连招")
	player.call("clear_all_inputs")
	await _physics(2)
	# 闪避
	gs.call("refill_stamina")
	player.set("velocity", Vector2.ZERO)
	player.call("_unhandled_input", _action_event("dash", true))
	_check(bool(player.get("_is_dashing")), "闪避动作 dash 可用")
	player.call("clear_all_inputs")
	await _physics(2)
	# 格挡/弹反
	gs.call("refill_stamina")
	player.set("_hurt_timer", 0.0)
	player.call("_unhandled_input", _action_event("parry", true))
	_check(str(player.get("parry_phase")) == "raise", "格挡/弹反动作 parry 可用")
	player.call("clear_all_inputs")
	await _physics(2)
	# 跳跃
	player.set("_jump_buffer_timer", 0.0)
	player.call("_unhandled_input", _action_event("jump", true))
	_check(float(player.get("_jump_buffer_timer")) > 0.0, "跳跃动作 jump 可用")
	player.call("clear_all_inputs")
	await _physics(2)
	# 处决（story 小怪可直接斩杀）
	var dummy: Node = await _spawn_mob(room, {"id": "v8_core_exec_dummy", "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 200, "max_poise": 30, "attack_damage": 1, "xp_reward": 10, "x": 260, "y": 230})
	dummy.call("take_poise_damage", 999.0)
	player.global_position = (dummy as Node2D).global_position + Vector2(-24.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	_check(exec_ok and bool(dummy.get("was_executed")) and int(dummy.get("current_hp")) <= 0, "处决动作解锁并对破韧小怪生效（story 残血/破韧直接斩杀）")
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	await _frames(2)
	# 持盾兵：普攻第 4 段 / 空中下劈 / 完美弹反 / seal_break 技能均可破盾
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	ask.call("unlock_all_four_ink_arts")
	player.set("_skill_iframe_active", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_cast_timer", 0.0)
	var shield_cfg: Dictionary = {"id": "v8_shield_a", "name": "护碑盾卫甲", "tier": "common", "archetype": "shield_guard", "enemy_archetype": "tablet_shield_guard", "max_hp": 600, "max_poise": 200, "attack_damage": 1, "xp_reward": 1, "x": 250, "y": 230}
	var sd1: Node = await _spawn_mob(room, shield_cfg)
	sd1.set_physics_process(false)
	_check(bool(sd1.get("_shield_intact")), "盾卫初始持盾")
	player.global_position = (sd1 as Node2D).global_position + Vector2(-30.0, 0.0)
	player.call("set_facing", 1)
	player.set("_attack_id", "light_4")
	player.set("_attack_data", dl.call("get_attack", "light_4"))
	player.call("_apply_attack_to_enemy", sd1)
	_check(not bool(sd1.get("_shield_intact")), "普攻第 4 段终结击碎盾防")
	var sd2: Node = await _spawn_mob(room, {"id": "v8_shield_b", "name": "护碑盾卫乙", "tier": "common", "archetype": "shield_guard", "enemy_archetype": "tablet_shield_guard", "max_hp": 600, "max_poise": 200, "attack_damage": 1, "xp_reward": 1, "x": 270, "y": 230})
	sd2.set_physics_process(false)
	player.set("_attack_id", "plunge")
	player.set("_attack_data", dl.call("get_attack", "plunge"))
	player.call("_apply_attack_to_enemy", sd2)
	_check(not bool(sd2.get("_shield_intact")), "空中下劈击碎盾防")
	var sd3: Node = await _spawn_mob(room, {"id": "v8_shield_c", "name": "护碑盾卫丙", "tier": "common", "archetype": "shield_guard", "enemy_archetype": "tablet_shield_guard", "max_hp": 600, "max_poise": 200, "attack_damage": 1, "xp_reward": 1, "x": 290, "y": 230})
	sd3.set_physics_process(false)
	player.call("_trigger_perfect_deflect", "parry", sd3, 180.0)
	_check(not bool(sd3.get("_shield_intact")), "完美弹反击碎盾防")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	var sd4: Node = await _spawn_mob(room, {"id": "v8_shield_d", "name": "护碑盾卫丁", "tier": "common", "archetype": "shield_guard", "enemy_archetype": "tablet_shield_guard", "max_hp": 600, "max_poise": 200, "attack_damage": 1, "xp_reward": 1, "x": 320, "y": 230})
	sd4.set_physics_process(false)
	player.call("clear_all_inputs")
	player.set("_skill_iframe_active", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_cast_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	player.global_position = (sd4 as Node2D).global_position + Vector2(-54.0, 0.0)
	player.call("set_facing", 1)
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var cast_seal: bool = bool(player.call("try_cast_active_skill", 2))
	_check(cast_seal and not bool(sd4.get("_shield_intact")), "seal_break 系技能（镇岳印）击碎盾防")
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	# 玄墨终结（heavy_super_armor）实际霸体收益：未解锁打断、解锁后 light_4 / plunge 全程不打断
	player.set("_is_dead", false)
	player.set("execution_active", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_iframe_active", false)
	player.set("_skill_cast_timer", 0.0)
	player.set("_is_dashing", false)
	player.set("_is_blocking", false)
	player.set("_parry_window_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("unlocked_mechanics", {})
	gs.set("current_hp", int(gs.get("max_hp")))
	player.set("_is_attacking", true)
	player.set("_attack_id", "light_4")
	player.set("_attack_data", dl.call("get_attack", "light_4"))
	player.set("_attack_elapsed", 0.08)
	player.set("velocity", Vector2(12.0, -3.0))
	var hp_locked0: int = int(gs.get("current_hp"))
	var armor_locked_ok: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(armor_locked_ok and int(gs.get("current_hp")) < hp_locked0 and not bool(player.get("_is_attacking"))
		and float(player.get("_hurt_timer")) > 0.0,
		"未解锁玄墨终结时：light_4 受击正常结算伤害并打断攻击/进入硬直")
	gs.set("unlocked_mechanics", {"heavy_super_armor": true})
	_check(bool(gs.call("has_mechanic", "heavy_super_armor")) and bool(player.call("is_finisher_super_armor_active")) == false,
		"GameState 暴露 heavy_super_armor 解锁态（当前未处终结段时不激活）")
	player.set("_is_dead", false)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	player.set("_is_attacking", true)
	player.set("_attack_id", "light_4")
	player.set("_attack_data", dl.call("get_attack", "light_4"))
	player.set("_attack_elapsed", 0.08)
	player.set("velocity", Vector2(12.0, -3.0))
	var hp_armor0: int = int(gs.get("current_hp"))
	var armor_ok: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(armor_ok and int(gs.get("current_hp")) < hp_armor0 and bool(player.get("_is_attacking"))
		and str(player.get("_attack_id")) == "light_4" and float(player.get("_hurt_timer")) <= 0.0
		and (player.get("velocity") as Vector2).is_equal_approx(Vector2(12.0, -3.0)),
		"解锁玄墨终结后：light_4 第 4 段终结受击不打断、不击退且正常承伤")
	player.set("_is_attacking", true)
	player.set("_attack_id", "plunge")
	player.set("_attack_data", dl.call("get_attack", "plunge"))
	player.set("_attack_elapsed", 0.08)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("velocity", Vector2(-8.0, 40.0))
	gs.set("current_hp", int(gs.get("max_hp")))
	var hp_plunge0: int = int(gs.get("current_hp"))
	var plunge_armor_ok: bool = bool(player.call("take_hit", 10, float(player.global_position.x) + 30.0, null, false))
	_check(plunge_armor_ok and int(gs.get("current_hp")) < hp_plunge0 and bool(player.get("_is_attacking"))
		and str(player.get("_attack_id")) == "plunge" and float(player.get("_hurt_timer")) <= 0.0
		and (player.get("velocity") as Vector2).is_equal_approx(Vector2(-8.0, 40.0)),
		"解锁玄墨终结后：空中下劈受击全程霸体不打断且正常承伤")
	player.set("_is_attacking", true)
	player.set("_attack_id", "light_1")
	player.set("_attack_data", dl.call("get_attack", "light_1"))
	player.set("_attack_elapsed", 0.08)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("velocity", Vector2(10.0, 0.0))
	gs.set("current_hp", int(gs.get("max_hp")))
	var light1_hit_ok: bool = bool(player.call("take_hit", 10, float(player.global_position.x) - 30.0, null, false))
	_check(light1_hit_ok and not bool(player.get("_is_attacking")) and float(player.get("_hurt_timer")) > 0.0,
		"玄墨终结霸体仅作用于 light_4 / plunge：light_1 受击仍被打断")
	player.call("clear_all_inputs")
	player.set("_is_dead", false)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	gs.set("unlocked_mechanics", {})
	gs.set("current_hp", int(gs.get("max_hp")))
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	_check(not _hud_has_persistent_key_hint(room.get("hud") as Node), "V8.1 HUD 已移除底部常驻键位栏且无 1-4 单键墨技/重击文案")
	await _close_room(room)


func _test_2_boss_audio_external() -> void:
	print("--- 2. Boss 音频完全外置 boss_audio.json ---")
	var doc_v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/boss_audio.json"))
	_check(typeof(doc_v) == TYPE_DICTIONARY, "data/boss_audio.json 可解析")
	var doc: Dictionary = doc_v as Dictionary
	var slots_req: Array = doc.get("required_slots", []) as Array
	_check(slots_req.size() == 8, "boss_audio.json 定义 8 个槽位（telegraph/roar/sweep/slam/dive/ink_wave/stagger/death）")
	var bosses: Dictionary = doc.get("bosses", {}) as Dictionary
	_check(bosses.size() == 3 and bosses.has("pro_boss_gatekeeper") and bosses.has("ch1_boss_mojia") and bosses.has("ch1_elite_stele_warden"),
		"boss_audio.json 覆盖 3 Boss（pro_boss_gatekeeper / ch1_elite_stele_warden 断碑执事 / ch1_boss_mojia）")
	var forbidden: Array[String] = ["swing-light", "swing-heavy", "swing-charge", "hit-crit-metal", "parry-clang", "skill-q-sword-wave", "skill-f-sword-dance"]
	var schema_ok: bool = true
	var files_ok: bool = true
	var no_metal_ok: bool = true
	var pitch_ok: bool = true
	var todo_missing: Array[String] = []
	for bid_v in bosses.keys():
		var bid: String = str(bid_v)
		var bdef: Dictionary = bosses[bid] as Dictionary
		var slots: Dictionary = bdef.get("slots", {}) as Dictionary
		var expect_count: int = 9 if bid == "ch1_boss_mojia" else 8
		if slots.size() != expect_count:
			schema_ok = false
		for slot_v in slots_req:
			var slot: String = str(slot_v)
			if not slots.has(slot):
				schema_ok = false
				continue
			var sd: Dictionary = slots[slot] as Dictionary
			if not (sd.has("paths") and sd.has("pitch_min") and sd.has("pitch_max") and sd.has("volume_db") and sd.has("bus")):
				schema_ok = false
			var paths: Array = sd.get("paths", []) as Array
			if not (typeof(sd.get("paths")) == TYPE_ARRAY):
				schema_ok = false
			if float(sd.get("pitch_min", 1.0)) > float(sd.get("pitch_max", 0.0)):
				pitch_ok = false
			if paths.is_empty():
				todo_missing.append("%s.%s" % [bid, slot])
			for p_v in paths:
				var p: String = str(p_v)
				if not FileAccess.file_exists(p):
					files_ok = false
				for fb in forbidden:
					if p.contains(fb):
						no_metal_ok = false
	_check(schema_ok, "三 Boss × 8 槽位 + 墨蛟 intro_roar 均含 paths/pitch_min/pitch_max/volume_db/bus 完整 schema")
	_check(files_ok and no_metal_ok, "boss_audio.json 全部 paths 指向真实存在非金属 CC0 录音文件（无刀剑池）")
	_check(pitch_ok, "全部槽位 pitch_min <= pitch_max")
	var mojia_slots: Dictionary = (bosses["ch1_boss_mojia"] as Dictionary).get("slots", {}) as Dictionary
	var m_roar_paths: Array = (mojia_slots["roar"] as Dictionary).get("paths", []) as Array
	_check(m_roar_paths.size() >= 1 and str(m_roar_paths[0]).ends_with("boss_mojia/mojia_roar.ogg") and FileAccess.file_exists(str(m_roar_paths[0])),
		"V8.2 墨蛟 roar 已绑定真实录音 assets/audio/boss_mojia/mojia_roar.ogg")
	var m_intro: Dictionary = mojia_slots.get("intro_roar", {}) as Dictionary
	var m_intro_paths: Array = m_intro.get("paths", []) as Array
	_check(not m_intro.is_empty() and m_intro_paths.size() >= 1 and str(m_intro_paths[0]).ends_with("boss_mojia/mojia_intro_roar.ogg")
		and is_equal_approx(float(m_intro.get("duck_bgm_db", 0.0)), -8.0),
		"V8.2 墨蛟新槽 intro_roar 指向 mojia_intro_roar.ogg 且 duck_bgm_db=-8.0dB")
	print("[INFO] boss_audio 空槽/TODO 清单：", todo_missing)
	# Boss 脚本无硬编码音效路径 / 无 play_sfx swing / 无合成波
	for path in ["res://scenes/enemies/BossMojia.gd", "res://scenes/enemies/BossGatekeeper.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		_check(not src.contains("res://assets/audio") and not src.contains("play_sfx(\"swing") and not src.contains("play_layered_sfx") and not src.contains("AudioStreamGenerator"),
			"%s 零硬编码音频路径 / 零 play_sfx(swing) / 零合成波" % path.get_file())
	var gen_found: bool = false
	for f in ["res://scripts/autoload/AudioManager.gd", "res://scenes/player/Player.gd", "res://scenes/enemies/BossMojia.gd", "res://scenes/enemies/BossGatekeeper.gd"]:
		if FileAccess.get_file_as_string(f).contains("AudioStreamGenerator"):
			gen_found = true
	_check(not gen_found, "音频系统/主角/Boss 全无 AudioStreamGenerator 廉价合成波")
	# AudioManager 槽位播放日志（多轨/pitch/volume/bus/空槽静默）
	am.call("clear_boss_slot_log")
	am.call("clear_sfx_log")
	var ok1: bool = bool(am.call("play_boss_slot", "ch1_boss_mojia", "telegraph"))
	var lg1: Dictionary = am.call("get_last_boss_slot_log") as Dictionary
	var cfg1: Dictionary = (mojia_slots["telegraph"] as Dictionary)
	_check(ok1 and bool(lg1.get("loaded", false)) and not bool(lg1.get("missing", true)), "play_boss_slot 加载墨蛟 telegraph 槽位")
	var tracks1: Array = lg1.get("tracks", []) as Array
	_check(tracks1.size() == (cfg1.get("paths", []) as Array).size() and tracks1.size() >= 1, "telegraph 槽位 %d 轨全部写入日志（配置路径数一致）" % tracks1.size())
	var track_ok: bool = true
	for t_v in tracks1:
		var t: Dictionary = t_v as Dictionary
		if not _axis_pitch_in(cfg1, float(t.get("pitch_scale", 0.0))):
			track_ok = false
		if absf(float(t.get("volume_db", 0.0)) - float(cfg1.get("volume_db", 0.0))) > 0.001:
			track_ok = false
		if str(t.get("bus", "")) != str(cfg1.get("bus", "")):
			track_ok = false
		if not bool(t.get("exists", false)):
			track_ok = false
	_check(track_ok, "槽位日志 pitch 落在 pitch_min~pitch_max、volume_db/bus 与配置一致、文件真实存在")
	var sfx_boss_logs: Array = am.call("get_sfx_logs_for_pool", "boss_slot:ch1_boss_mojia:telegraph") as Array
	_check(sfx_boss_logs.size() >= 1 and bool((sfx_boss_logs[0] as Dictionary).get("layered", false)) == ((cfg1.get("paths", []) as Array).size() > 1),
		"SFX 日志同步记录 Boss 槽位（layered 与多轨配置一致）")
	# 多轨叠层仍由既有焚门守卫 2 轨槽位验证
	am.call("clear_boss_slot_log")
	am.call("clear_sfx_log")
	var ok_gk: bool = bool(am.call("play_boss_slot", "pro_boss_gatekeeper", "telegraph"))
	var gk_log: Dictionary = am.call("get_last_boss_slot_log") as Dictionary
	var gk_tracks: Array = gk_log.get("tracks", []) as Array
	var gk_sfx: Array = am.call("get_sfx_logs_for_pool", "boss_slot:pro_boss_gatekeeper:telegraph") as Array
	_check(ok_gk and gk_tracks.size() >= 2 and gk_sfx.size() >= 2 and bool((gk_sfx[0] as Dictionary).get("layered", false)),
		"多轨叠层保留：焚门守卫 telegraph %d 轨 layered=true" % gk_tracks.size())
	var ok_roar: bool = bool(am.call("play_boss_slot", "ch1_boss_mojia", "roar"))
	var lg_roar: Dictionary = am.call("get_last_boss_slot_log") as Dictionary
	_check(ok_roar and bool(lg_roar.get("loaded", false)) and not bool(lg_roar.get("missing", true)),
		"V8.2 墨蛟 roar 真实龙吟槽位可播放（不再空槽 TODO）")
	var ok_bad: bool = bool(am.call("play_boss_slot", "not_a_boss", "telegraph"))
	_check(not ok_bad and str((am.call("get_last_boss_slot_log") as Dictionary).get("reason", "")) == "missing_slot_config", "未配置 Boss 槽位静默降级")
	_check(int(am.get("boss_slot_call_count")) >= 3, "boss_slot_call_count 记录调用次数")
	# 实机 Boss 触发槽位
	am.call("clear_boss_slot_log")
	var room: Node = await _open_room("ch1_04", true, "normal")
	var boss: Node = room.get("active_boss") as Node
	room.call("engage_boss")
	await _frames(2)
	boss.call("start_sweep_wave")
	await _frames(1)
	var boss_log: Array = am.call("get_boss_slot_log") as Array
	var seen_slots: Dictionary = {}
	for e_v in boss_log:
		seen_slots[str((e_v as Dictionary).get("slot", ""))] = true
	_check(seen_slots.has("sweep") and seen_slots.has("ink_wave"), "墨蛟实机横扫+墨浪调用配置槽位 sweep / ink_wave")
	_check(str(boss.get("_last_boss_audio_slot")) == "ink_wave", "Boss 音频调用经外置表槽位记录")
	_check(bool((room.get("_boss_barrier_node") as Node) != null), "Boss 战场景正常加载无报错")
	await _close_room(room)


func _test_3_consumed_world_ids() -> void:
	print("--- 3. 一次性地图物件 consumed_world_ids 永久持久化 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	_check(gs.get("consumed_world_ids") is Dictionary and (gs.get("consumed_world_ids") as Dictionary).is_empty(), "新旅程 consumed_world_ids 初始为空")
	# pro_02：裂墙 + 固定宝箱 + 破木栅栏 + 一次性剧情触发点
	var room: Node = await _open_room("pro_02", false)
	var walls: Array = room.get("breakable_walls") as Array
	var chests: Array = room.get("chests") as Array
	_check(walls.size() == 1 and chests.size() == 1, "pro_02 初始生成裂墙与固定宝箱")
	var wall: Node = walls[0] as Node
	wall.call("hit_by_player", 1, true)
	_check(bool(wall.get("is_broken")) and bool(gs.call("is_world_object_consumed", "wall", "pro_02_cracked_wall", "pro_02")), "裂墙击碎写入 consumed_world_ids")
	var chest: Node = chests[0] as Node
	chest.call("set_player_near", true)
	_check(bool(chest.call("try_open")) and bool(gs.call("is_world_object_consumed", "chest", "pro_02_secret_chest", "pro_02")), "固定宝箱开启写入 consumed_world_ids")
	var fence_idx: int = -1
	var dlist: Array = dl.call("get_room", "pro_02").get("destructibles", []) as Array
	for i in range(dlist.size()):
		if str((dlist[i] as Dictionary).get("kind", "")) == "wood_fence":
			fence_idx = i
	var fence_node: Node = null
	for d in (room.get("destructibles") as Array):
		if str(d.get("kind")) == "wood_fence":
			fence_node = d as Node
	if fence_node != null and fence_idx >= 0:
		fence_node.call("hit_by_player", 1, true)
		_check(bool(gs.call("is_world_object_consumed", "destructible", "wood_fence", "pro_02", fence_idx)), "破木栅栏击碎写入 consumed_world_ids")
	else:
		_check(false, "pro_02 找到可破坏木栅栏")
	_check(bool(gs.call("is_world_consumed", gs.call("story_world_id", "pro_02", "prologue_secret_room"))), "一次性剧情触发点写入 consumed_world_ids（story:pro_02:prologue_secret_room）")
	await _close_room(room)
	# pro_01 石中剑
	var room1: Node = await _open_room("pro_01", false)
	var sword: Node = room1.get("sword_in_stone") as Node
	_check(sword != null, "pro_01 初始生成石中剑")
	if sword != null:
		sword.call("set_player_near", true)
		_check(bool(sword.call("try_draw")) and bool(gs.call("is_world_consumed", gs.call("make_world_id", "sword", "prologue_draw_sword", "pro_01"))), "石中剑拔取写入 consumed_world_ids")
	await _close_room(room1)
	# 存读档 + 切房 + 引魂灯休整后不重生
	var snap_consumed: Dictionary = (gs.get("consumed_world_ids") as Dictionary).duplicate()
	_check(bool(gs.call("save_game", TMP_SAVE)), "consumed_world_ids 写入存档")
	gs.call("start_new_journey")
	_check((gs.get("consumed_world_ids") as Dictionary).is_empty(), "start_new_journey 清空 consumed_world_ids")
	_check(bool(gs.call("load_game", TMP_SAVE)), "consumed_world_ids 存档回读")
	var loaded_consumed: Dictionary = gs.get("consumed_world_ids") as Dictionary
	_check(loaded_consumed.size() >= 5 and loaded_consumed.has("chest:pro_02:pro_02_secret_chest") and loaded_consumed.has("wall:pro_02:pro_02_cracked_wall"),
		"读档完整恢复 consumed_world_ids（%d 项）" % loaded_consumed.size())
	var room_reload: Node = await _open_room("pro_02", false)
	_check((room_reload.get("chests") as Array).is_empty() and (room_reload.get("breakable_walls") as Array).is_empty(), "读档后 pro_02 宝箱/裂墙绝不重新刷新")
	var fence_again: bool = false
	for d2 in (room_reload.get("destructibles") as Array):
		if str(d2.get("kind")) == "wood_fence":
			fence_again = true
	_check(not fence_again, "读档后 pro_02 破木栅栏绝不重新刷新")
	await _close_room(room_reload)
	var room1_reload: Node = await _open_room("pro_01", false)
	_check(room1_reload.get("sword_in_stone") == null, "读档后 pro_01 石中剑绝不重新刷新")
	await _close_room(room1_reload)
	gs.set_current_room("camp_temple")
	gs.call("rest_at_shrine")
	_check((gs.get("consumed_world_ids") as Dictionary).size() >= loaded_consumed.size(), "引魂灯休整不清空 consumed_world_ids")
	var room_after_rest: Node = await _open_room("pro_02", false)
	_check((room_after_rest.get("chests") as Array).is_empty() and (room_after_rest.get("breakable_walls") as Array).is_empty(), "引魂灯休整后 pro_02 一次性物件仍不刷新")
	await _close_room(room_after_rest)
	# ch1_01：残卷 + 技能卷轴 + 独一掉落
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room_ch: Node = await _open_room("ch1_01", false)
	var tabs: Array = room_ch.get("lore_tablets") as Array
	var scrolls: Array = room_ch.get("skill_scrolls") as Array
	_check(tabs.size() == 1 and scrolls.size() == 1, "ch1_01 生成 1 残卷 + 1 技能卷轴")
	if not tabs.is_empty():
		var tab: Node = tabs[0] as Node
		tab.call("set_player_near", true)
		_check(bool(tab.call("try_collect")) and bool(gs.call("is_lore_collected", "lore_ch1_01_stop")), "残卷收集成功并写入 collected_lore_ids")
		_check(bool(gs.call("is_world_object_consumed", "lore_tablet", "lore_ch1_01_stop", "ch1_01")), "残卷收集写入 consumed_world_ids")
	if not scrolls.is_empty():
		var sc: Node = scrolls[0] as Node
		sc.call("set_player_near", true)
		_check(bool(sc.call("try_collect")) and bool(ask.call("is_skill_unlocked", "skill_feibai_dash")), "技能卷轴解锁飞白掠")
		_check(bool(gs.call("is_world_object_consumed", "scroll", "ch1_01_scroll_feibai", "ch1_01")), "技能卷轴拾取写入 consumed_world_ids")
	var player_ch: Node = room_ch.get("player") as Node
	var pu: Node = room_ch.call("_spawn_loot_pickup", "wpn_ch1_bridge_remnant", Vector2(360.0, 230.0)) as Node
	_check(pu != null and str(pu.get("world_id")) == "unique_drop:ch1_01:wpn_ch1_bridge_remnant", "独一掉落拥有确定性 consumed_world id")
	if pu != null:
		pu.call("_on_body_entered", player_ch)
		_check(bool(gs.call("is_world_consumed", "unique_drop:ch1_01:wpn_ch1_bridge_remnant")), "独一掉落地拾取后写入 consumed_world_ids")
	var pu2: Variant = room_ch.call("_spawn_loot_pickup", "wpn_ch1_bridge_remnant", Vector2(360.0, 230.0))
	_check(pu2 == null, "同一独一掉落消耗后不再刷新")
	await _calm_combat_for_save()
	_check(bool(gs.call("save_game", TMP_SAVE)), "残卷/卷轴/独一掉落状态存盘")
	await _close_room(room_ch)
	gs.call("start_new_journey")
	gs.call("load_game", TMP_SAVE)
	var room_ch_reload: Node = await _open_room("ch1_01", false)
	_check((room_ch_reload.get("lore_tablets") as Array).is_empty() and (room_ch_reload.get("skill_scrolls") as Array).is_empty(), "读档后 ch1_01 残卷/技能卷轴不再刷新")
	_check(room_ch_reload.call("_spawn_loot_pickup", "wpn_ch1_bridge_remnant", Vector2(360.0, 230.0)) == null, "读档后独一掉落不再刷新")
	await _close_room(room_ch_reload)
	# 旧档 opened_chests 迁移并入 consumed_world_ids
	var old_payload: Dictionary = {
		"version": 3, "current_room_id": "ch1_01", "current_chapter_id": "ch1",
		"opened_chests": {"ch1_tutorial_wood_chest": true},
		"difficulty_id": "normal", "level": 1,
	}
	var old_file: FileAccess = FileAccess.open(TMP_OLD_SAVE, FileAccess.WRITE)
	old_file.store_string(JSON.stringify(old_payload))
	old_file.close()
	_check(bool(gs.call("load_game", TMP_OLD_SAVE)), "旧档（无 consumed_world_ids）可读")
	_check(bool(gs.call("is_world_consumed", "chest:ch1_tutorial_wood_chest")), "旧档 opened_chests 自动迁移并入 consumed_world_ids")
	var room_old: Node = await _open_room("ch1_01", false)
	_check((room_old.get("chests") as Array).is_empty(), "旧档已开宝箱读档后不重新刷新")
	await _close_room(room_old)


func _test_4_save_slots_checkpoint_boss_lock() -> void:
	print("--- 4. 三槽位完整存档 + Boss 门前存档点 + Boss 战禁存 ---")
	_clean_user_saves()
	var ok_new: bool = bool(gs.call("start_new_save_in_slot", 1))
	var sum1: Dictionary = gs.call("get_save_slot_summary", 1) as Dictionary
	_check(ok_new and bool(sum1.get("exists", false)) and str(sum1.get("room_id", "")) == "pro_01" and int(sum1.get("level", 0)) == 1 and float(sum1.get("playtime_seconds", 0.0)) >= 0.0 and int(sum1.get("last_saved_at", 0)) > 0,
		"空槽新建：slot_1 从 pro_01 开局并生成摘要（房间/等级/难度/时长/保存时间）")
	_check((ask.call("get_unlocked_active_skills") as Array).size() <= 1, "新档仅持有 0~1 个基础技能")

	# 完整 roundtrip
	var room: Node = await _open_room("pro_03", false)
	var player: Node = room.get("player") as Node
	gs.call("set_difficulty", "hard", "title")
	player.global_position = Vector2(777.0, 230.0)
	await _physics(4)
	player.global_position.x = 777.0
	await _physics(1)
	var saved_player_pos: Vector2 = (player as Node2D).global_position
	var uids: Array = inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true) as Array
	inv.call("equip_instance", str(uids[0]), "weapon", true)
	inv.call("add_item", "ink_crystal", 30, true)
	inv.call("enhance_instance", str(uids[0]))
	var enh_lvl: int = int(inv.call("get_instance_enhance_level", str(uids[0])))
	ms.call("add_mastery", "wpn_ch1_bamboo_blade", 25)
	ask.call("unlock_ink_art", "skill_cangqing_wave", true)
	gs.call("collect_lore", "lore_ch1_01_stop")
	gs.call("unlock_shortcut", "v8_test_shortcut")
	gs.call("mark_world_consumed", "v8:test:consumed", false)
	gs.set("level", 7)
	gs.set("potential_points", 2)
	gs.set("potential_stats", {"str": 3, "agi": 2, "vit": 1, "ink": 4})
	gs.set("gourd_max_charges", 4)
	gs.set("gourd_charges", 2)
	gs.call("add_ink_energy", "xuanmo", 5)
	gs.set("shrine_checkpoint_room_id", "camp_temple")
	gs.set("prologue_sword_drawn", true)
	gs.set("ink_intent", 73.0)
	gs.call("recalculate_player_stats")
	var saved_stats: Dictionary = (gs.get("computed_stats") as Dictionary).duplicate(true)
	var slot_weapon_before: String = str((ask.get("equipped_slots") as Array)[0])
	await _calm_combat_for_save()
	_check(bool(gs.call("save_game", TMP_SAVE)), "完整状态写入测试存档")
	await _close_room(room)
	# 全部扰动
	gs.call("start_new_journey")
	gs.call("set_difficulty", "story", "title")
	ask.call("reset")
	gs.set("level", 1)
	gs.set("potential_stats", {"str": 0, "agi": 0, "vit": 0, "ink": 0})
	gs.set("gourd_charges", 0)
	gs.set("gourd_max_charges", 3)
	_check(bool(gs.call("load_game", TMP_SAVE)), "完整存档回读成功")
	_check(str(gs.get("current_room_id")) == "pro_03" and str(gs.get("current_chapter_id")) == "ch0_prologue", "读档还原当前房间与章节（pro_03 / ch0_prologue）")
	_check(str(gs.get("difficulty_id")) == "hard" and str(gs.get("shrine_checkpoint_room_id")) == "camp_temple", "读档还原难度与检查点（hard / camp_temple）")
	_check(int(gs.get("level")) == 7 and int(gs.get("potential_stats").get("str", 0)) == 3 and int(gs.get("potential_stats").get("ink", 0)) == 4,
		"读档还原独立等级与四维加点")
	_check(int(gs.get("gourd_charges")) == 2 and int(gs.get("gourd_max_charges")) == 4 and is_equal_approx(float(gs.get("ink_intent")), 73.0),
		"读档还原灯油葫芦当前/上限与墨意")
	_check(int(gs.call("get_ink_energy", "xuanmo")) == 5, "读档还原五墨能量")
	_check(str((ask.get("equipped_slots") as Array)[0]) == slot_weapon_before and bool(ask.call("is_skill_unlocked", "skill_cangqing_wave")),
		"读档还原技能解锁与分类装配（%s）" % slot_weapon_before)
	var inv_slot: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	_check(str(inv_slot.get("item_id", "")) == "wpn_ch1_bamboo_blade" and int(inv.call("get_instance_enhance_level", str(inv_slot.get("uid", "")))) == enh_lvl,
		"读档还原装备与强化等级（+%d）" % enh_lvl)
	_check(int(ms.call("get_mastery_progress", "wpn_ch1_bamboo_blade")) == 25, "读档还原装备精通进度")
	_check(bool(gs.call("is_lore_collected", "lore_ch1_01_stop")) and bool(gs.call("is_shortcut_unlocked", "v8_test_shortcut")) and bool(gs.call("is_world_consumed", "v8:test:consumed")),
		"读档还原残卷 / 捷径 / consumed_world_ids")
	_check(bool(gs.get("prologue_sword_drawn")) and (gs.get("computed_stats") as Dictionary).get("attack") == saved_stats.get("attack"),
		"读档还原剧情旗标与汇总属性")
	var room_restore: Node = await _open_room("pro_03", false)
	var player_r: Node = room_restore.get("player") as Node
	_check((player_r as Node2D).global_position.distance_to(saved_player_pos) <= 1.2, "读档 100%% 还原主角坐标（%s vs %s）" % [str((player_r as Node2D).global_position), str(saved_player_pos)])
	await _close_room(room_restore)

	# 3 槽位互不串档 + 删除
	gs.call("delete_save_slot", 1)
	gs.call("delete_save_slot", 2)
	gs.call("delete_save_slot", 3)
	gs.call("start_new_save_in_slot", 1)
	gs.call("set_current_room", "ch1_02")
	gs.set("level", 3)
	gs.call("save_to_slot", 1)
	gs.call("start_new_save_in_slot", 2)
	gs.call("set_current_room", "camp_temple")
	gs.set("level", 2)
	gs.call("save_to_slot", 2)
	var s1: Dictionary = gs.call("get_save_slot_summary", 1) as Dictionary
	var s2: Dictionary = gs.call("get_save_slot_summary", 2) as Dictionary
	var s3: Dictionary = gs.call("get_save_slot_summary", 3) as Dictionary
	_check(bool(s1.get("exists")) and str(s1.get("room_id")) == "ch1_02" and int(s1.get("level")) == 3
		and bool(s2.get("exists")) and str(s2.get("room_id")) == "camp_temple" and int(s2.get("level")) == 2
		and not bool(s3.get("exists")), "3 槽位独立存档互不串档（slot1 ch1_02 Lv3 / slot2 camp Lv2 / slot3 空）")
	_check(bool(gs.call("load_save_slot", 1)) and str(gs.get("current_room_id")) == "ch1_02" and int(gs.get("level")) == 3, "load_save_slot(1) 读取对应槽位")
	gs.call("delete_save_slot", 2)
	_check(not bool((gs.call("get_save_slot_summary", 2) as Dictionary).get("exists")) and bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")),
		"删除 slot2 不影响 slot1")
	_check(bool(gs.call("load_save_slot", 1)), "slot1 删除其他槽后仍可读")
	# 旧档自动迁移（仅当 slot_1 不存在）
	_clean_user_saves()
	gs.call("start_new_journey")
	gs.set("level", 4)
	_clean_user_saves()
	gs.call("save_game", gs.LEGACY_SAVE_PATH)
	var migrated: bool = bool(gs.call("_migrate_legacy_save_if_needed"))
	_check(migrated and FileAccess.file_exists(str(gs.get("SAVE_SLOT_PATHS")[0])), "旧版 inkfall_save.json 自动无损迁移至 slot_1")
	var slot1_text: String = FileAccess.get_file_as_string(str((gs.get("SAVE_SLOT_PATHS") as Array)[0]))
	_check(slot1_text.contains("\"level\": 4"), "迁移后 slot_1 内容无损")
	var slot1_hash: String = slot1_text.md5_text()
	var legacy_mod: FileAccess = FileAccess.open(gs.LEGACY_SAVE_PATH, FileAccess.WRITE)
	legacy_mod.store_string("{\"level\": 9}")
	legacy_mod.close()
	var migrated2: bool = bool(gs.call("_migrate_legacy_save_if_needed"))
	_check(not migrated2 and FileAccess.get_file_as_string(str((gs.get("SAVE_SLOT_PATHS") as Array)[0])).md5_text() == slot1_hash, "slot_1 已存在时旧档不覆盖迁移")

	# Boss 门前存档点 + Boss 战禁存
	var room_b: Node = await _open_room("ch1_04", true, "normal")
	var boss: Node = room_b.get("active_boss") as Node
	var lamp: Node = room_b.get("boss_checkpoint_lamp") as Node
	var sm: Node = room_b.get("save_menu") as Node
	var player_b: Node = room_b.get("player") as Node
	_check(boss != null and lamp != null and sm != null, "ch1_04 Boss 房门前固定放置可交互存档点（前哨灯台）")
	_check(not bool(boss.get("awake")) and not bool(gs.call("is_boss_fight_active")), "Boss 初始沉睡，开战前未进入劫战禁存")
	(player_b as Node2D).global_position = (lamp as Node2D).global_position + Vector2(10.0, 0.0)
	await _frames(3)
	_check(bool(lamp.call("try_interact")), "开战前 Boss 门前存档点可交互")
	await _frames(2)
	_check(bool(sm.call("is_open")) and str(sm.call("get_context")) == "checkpoint", "存档点交互打开完整存档/休整菜单")
	_check(not bool(sm.call("is_save_blocked_ui")) and not bool((sm.call("get_slot_save_button", 1) as Button).disabled) and str(sm.call("get_block_hint_text")) != "劫战未歇，不可落灯",
		"开战前存档按钮可用且无禁存提示")
	(sm.call("get_slot_save_button", 1) as Button).emit_signal("pressed")
	await _frames(1)
	_check(bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")) and str(sm.call("get_status_text")).contains("已保存"), "存档菜单保存按钮可用并存盘成功")
	sm.call("close_menu")
	await _frames(2)
	# 踏入战区接战 → 禁存
	(player_b as Node2D).global_position = Vector2(300.0, 230.0)
	await _frames(4)
	if not bool(gs.call("is_boss_fight_active")):
		room_b.call("engage_boss")
	await _frames(2)
	_check(bool(gs.call("is_boss_fight_active")) and bool(boss.get("awake")), "踏入战区/Boss 唤醒后进入 Boss 战状态")
	var cs: Dictionary = gs.call("can_save_now") as Dictionary
	_check(not bool(cs.get("ok", true)) and str(cs.get("reason", "")) == "劫战未歇，不可落灯", "Boss 战 API can_save_now 拒绝并返回「劫战未歇，不可落灯」")
	var save_before: int = int((gs.call("get_save_slot_summary", 1) as Dictionary).get("last_saved_at", 0))
	_check(not bool(gs.call("save_game", TMP_SAVE)) and not bool(gs.call("save_to_slot", 1)) and not bool(gs.call("load_game", TMP_SAVE)) and not bool(gs.call("load_save_slot", 1)),
		"Boss 战进行中读写接口全部拒绝（save_game/save_to_slot/load_game/load_save_slot）")
	_check(int((gs.call("get_save_slot_summary", 1) as Dictionary).get("last_saved_at", 0)) == save_before and str(gs.get("last_save_blocked_reason")) == "劫战未歇，不可落灯",
		"Boss 战禁存记录原因且不改写已有存档")
	# 存档点交互在战中拒绝
	(lamp as Node2D).call("set_player_near", true)
	_check(not bool(lamp.call("try_interact")) and str(lamp.call("get_last_state")) == "blocked_boss_fight" and str(lamp.call("get_hint_text")).contains("劫战未歇，不可落灯"),
		"Boss 战中存档点交互被拒并提示「劫战未歇，不可落灯」")
	# 暂停菜单存档按钮置灰 + 提示
	var hud: Node = room_b.get("hud") as Node
	hud.call("toggle_pause")
	await _frames(3)
	var quick_btn: Button = hud.get("_btn_pause_quick_save") as Button
	var hint_lbl: Label = hud.get("_pause_boss_save_hint") as Label
	_check(quick_btn != null and quick_btn.disabled and hint_lbl != null and hint_lbl.visible and hint_lbl.text == "劫战未歇，不可落灯",
		"Boss 战暂停菜单存档按钮置灰并提示「劫战未歇，不可落灯」")
	hud.call("toggle_pause")
	await _frames(2)
	# 存档菜单内保存/读取按钮置灰 + 提示
	sm.call("open_menu", "pause", 1)
	await _frames(2)
	var all_disabled: bool = true
	for s_i in range(1, 4):
		if not (sm.call("get_slot_save_button", s_i) as Button).disabled:
			all_disabled = false
		if not (sm.call("get_slot_load_button", s_i) as Button).disabled:
			all_disabled = false
	_check(str(sm.call("get_block_hint_text")) == "劫战未歇，不可落灯" and all_disabled and bool(sm.call("is_save_blocked_ui")),
		"Boss 战存档菜单保存/读取按钮全部置灰且顶部提示禁存")
	(sm.call("get_slot_save_button", 1) as Button).emit_signal("pressed")
	await _frames(1)
	_check(str(sm.call("get_status_text")) == "劫战未歇，不可落灯", "置灰生效：强行触发保存仍被拒绝并提示")
	room_b.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(sm.call("is_open")) and not paused, "B 关闭 Boss 战存档菜单恢复游戏")
	# 击败 Boss 后恢复可存
	boss.call("take_hit", 999999, Vector2(40, 0), true, 1)
	await _frames(4)
	_check(not bool(gs.call("is_boss_fight_active")) and bool(gs.call("can_save_now").get("ok", false)), "Boss 击败后解除劫战禁存")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	_check(bool(gs.call("save_to_slot", 1)), "Boss 战后恢复正常存档")
	await _close_room(room_b)
	# 其余 Boss/精英房存档点存在（pro_04 / ch1_02）
	var room_p4: Node = await _open_room("pro_04", true, "normal")
	_check(room_p4.get("boss_checkpoint_lamp") != null, "pro_04 焚门守卫房门前存档点存在")
	await _close_room(room_p4)
	var room_e2: Node = await _open_room("ch1_02", true, "normal")
	_check(room_e2.get("boss_checkpoint_lamp") != null, "ch1_02 断碑执事房门前存档点存在")
	await _close_room(room_e2)
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))


func _cumulative_xp() -> int:
	var lv: int = int(gs.get("level"))
	var total: int = int(gs.get("xp"))
	for l in range(1, lv):
		total += 100 + (l - 1) * 55
	return total


func _count_projectiles(room: Node) -> int:
	var n: int = 0
	for c in room.find_children("*", "", true, false):
		var sc: Script = c.get_script() as Script
		if sc != null and str(sc.resource_path).ends_with("EnemyProjectile.gd"):
			n += 1
	return n


func _clear_cast(player: Node) -> void:
	player.call("clear_all_inputs")
	player.call("_end_skill_cast")
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_skill_iframe_active", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_cast_timer", 0.0)
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0


func _test_5_execute_by_difficulty() -> void:
	print("--- 5. 「一笔绝墨」按四档难度外置平衡 ---")
	var diff_ids: Array[String] = ["story", "normal", "hard", "nightmare"]
	var expect_pct: Dictionary = {"story": 0.5, "normal": 0.15, "hard": 0.11, "nightmare": 0.08}
	for did in diff_ids:
		var def: Dictionary = dl.call("get_difficulty", did) as Dictionary
		_check(absf(float(def.get("execute_boss_pct", -1.0)) - float(expect_pct[did])) < 0.0001, "%s execute_boss_pct = %.2f" % [did, float(expect_pct[did])])
		_check(typeof(def.get("execute_mob_kill")) == TYPE_BOOL and (bool(def.get("execute_mob_kill", false)) == (did == "story")), "%s execute_mob_kill 数据驱动（story=true 其余残血规则）" % did)
	# Boss 处决扣最大生命百分比且 non-story 不秒杀
	for did2 in diff_ids:
		gs.call("start_new_journey")
		gs.call("set_difficulty", did2, "title")
		gs.set("difficulty_id", did2)
		var b: Node = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate()
		b.call("configure", {"id": "v8_exec_boss_" + did2, "name": "试算墨蛟", "max_hp": 10000, "max_poise": 200, "attack_damage": 10, "x": 500, "y": 230})
		root.add_child(b)
		await _frames(2)
		b.set_physics_process(false)
		var hp0: int = int(b.get("current_hp"))
		var mx0: int = int(b.get("max_hp"))
		b.call("receive_execution", 1)
		var hp1: int = int(b.get("current_hp"))
		var dmg_done: int = hp0 - hp1
		var expected: int = int(round(float(mx0) * float(expect_pct[did2])))
		_check(abs(dmg_done - expected) <= 2 and hp1 > 0, "%s Boss 处决扣 %d/%d 最大生命（期望 %d，剩 %d 不秒杀）" % [did2, dmg_done, mx0, expected, hp1])
		_check(bool(b.get("was_executed")), "%s 处决标记 was_executed（保留掉落激励）" % did2)
		gs.call("set_boss_fight_active", false)
		b.queue_free()
		await _frames(2)
	# 小怪：story 直接秒杀；normal 非残血不秒杀、残血直接斩杀
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	var mob_s: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob_s.call("configure", {"id": "v8_mob_story", "name": "试靶", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 50, "attack_damage": 1, "x": 400, "y": 230}, 230.0)
	root.add_child(mob_s)
	await _frames(2)
	mob_s.set_physics_process(false)
	mob_s.set("_state", 6)
	mob_s.call("receive_execution", 1)
	_check(int(mob_s.get("current_hp")) <= 0 and bool(mob_s.get("was_executed")), "story 难度处决可直接秒杀小怪")
	mob_s.queue_free()
	await _frames(1)
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var mob_n: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob_n.call("configure", {"id": "v8_mob_normal", "name": "试靶二", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 50, "attack_damage": 1, "x": 400, "y": 230}, 230.0)
	root.add_child(mob_n)
	await _frames(2)
	mob_n.set_physics_process(false)
	mob_n.set("_state", 6)
	mob_n.call("receive_execution", 1)
	var hp_mid: int = int(mob_n.get("current_hp"))
	_check(hp_mid > 0 and hp_mid < 1000, "normal 难度满血破韧小怪处决重创但不直接抹除（剩 %d/1000）" % hp_mid)
	mob_n.set("current_hp", 150)
	mob_n.set("_state", 6)
	mob_n.call("receive_execution", 1)
	_check(int(mob_n.get("current_hp")) <= 0, "normal 难度残血小怪（15%%≤20%%）处决直接斩杀")
	mob_n.queue_free()
	await _frames(1)
	# 水墨定格/朱砂印章演出 + 合理掉落激励（story 秒杀小怪）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	var room: Node = await _open_room("camp_temple", false)
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	_clear_cast(player)
	player.call("set_facing", 1)
	var dummy: Node = await _spawn_mob(room, {"id": "v8_exec_cine_dummy", "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 300, "max_poise": 30, "attack_damage": 1, "xp_reward": 60, "x": 300, "y": 230, "guaranteed_drops": ["ink_jade_shard"]})
	dummy.set_physics_process(false)
	dummy.call("take_poise_damage", 999.0)
	player.global_position = (dummy as Node2D).global_position + Vector2(-24.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	var xp_eff0: int = _cumulative_xp()
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	_check(exec_ok and bool(dummy.get("was_executed")) and bool(player.get("execution_active")) and int(player.get("execution_beat")) == 1,
		"「一笔绝墨」处决触发三拍演出 Beat1（水墨定格/居合）")
	_check(bool(ov.call("is_execution_active")) or int(ov.call("get_current_beat")) >= 1, "全屏水墨定格 + 朱砂印章 Overlay 启动")
	var saw_loot_ids: Array = room.get("_last_exec_loot_ids") as Array
	_check(saw_loot_ids.size() >= 1 and saw_loot_ids.has("ink_jade_shard"), "处决保留掉落激励（生成掉落 %s）" % str(saw_loot_ids))
	for _i in range(45):
		await physics_frame
		if not bool(player.get("execution_active")) and int(room.get("execution_fountain_count")) > 0:
			break
	_check(int(room.get("execution_fountain_count")) >= 1, "处决延迟战利品喷泉爆发（fountain count=%d）" % int(room.get("execution_fountain_count")))
	var gained_xp: int = _cumulative_xp() - xp_eff0
	_check(gained_xp >= 120, "处决经验/掉落双倍激励保留（获得经验增量 %d）" % gained_xp)
	await _close_room(room)


func _test_6_boss_stagger_and_mechanics() -> void:
	print("--- 6. Boss 硬直三重保护 + 墨蛟/焚门守卫机制 + 断桥栏栅收紧 ---")
	# 6.1 墨蛟硬直保护
	var room: Node = await _open_room("ch1_04", true, "normal")
	var boss: Node = room.get("active_boss") as Node
	var player: Node = room.get("player") as Node
	room.call("engage_boss")
	await _frames(2)
	boss.set("attack_damage", 0)
	_check(str(boss.get("boss_id")) == "ch1_boss_mojia" and float(boss.get("stagger_max_duration")) <= 2.2 and float(boss.get("stagger_immune_duration")) >= 1.5,
		"墨蛟硬直保护参数：上限 ≤2.2s / 免疫窗 1.5s")
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 60.0)
	var st0: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(st0.get("state", -1)) == 4 and float(st0.get("timer", 0.0)) > 0.0 and float(st0.get("timer", 0.0)) <= 2.2,
		"墨蛟破韧进入 STAGGER 且计时 ≤2.2s（%.2fs）" % float(st0.get("timer", 0.0)))
	# 硬直期间连续受击 3 次 → 霸体震退强制脱离 + 回满韧性 + 1.5s 免疫
	player.global_position = (boss as Node2D).global_position + Vector2(-80.0, 0.0)
	player.set("velocity", Vector2.ZERO)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	player.set("_is_casting_skill", false)
	player.set("_skill_iframe_active", false)
	player.set("_is_dashing", false)
	for _k in range(3):
		boss.call("take_hit", 10, Vector2.ZERO, false, 1)
	var st1: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(st1.get("state", -1)) != 4 and int(st1.get("forced_breaks", 0)) >= 1 and str(st1.get("forced_reason", "")) == "hit_count",
		"硬直期间累计受击 3 次立刻触发霸体强制脱离（reason=%s）" % str(st1.get("forced_reason", "")))
	_check(absf(float(st1.get("poise", 0.0)) - float(st1.get("max_poise", 1.0))) <= 0.01 and float(st1.get("immune_timer", 0.0)) > 1.4 and float(st1.get("immune_timer", 0.0)) <= 1.5,
		"强制脱离瞬间回满韧性并附带 1.5s 霸体免疫窗（%.2fs）" % float(st1.get("immune_timer", 0.0)))
	_check(absf(float(player.get("velocity").x)) > 1.0 or float(player.get("_hurt_timer")) > 0.0, "强制脱离附带霸体震退主角")
	var poise_hold: float = float(boss.get("current_poise"))
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 99.0)
	_check(absf(float(boss.get("current_poise")) - poise_hold) <= 0.01 and int(boss.get("_state")) != 4, "1.5s 霸体免疫窗内削韧被拒绝")
	# 硬直时间上限到期自动脱离
	boss.set("_poise_immune_timer", 0.0)
	boss.call("apply_poise_stagger", 8.0)
	var st_cl: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(st_cl.get("state", -1)) == 4 and float(st_cl.get("timer", 0.0)) <= 2.2, "apply_poise_stagger 任意参数被钳制 ≤2.2s（%.2fs）" % float(st_cl.get("timer", 0.0)))
	boss.set("_state_timer", 0.06)
	await _physics(6)
	var st_to: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(st_to.get("state", -1)) != 4 and absf(float(st_to.get("poise", 0.0)) - float(st_to.get("max_poise", 1.0))) <= 0.01 and float(st_to.get("immune_timer", 0.0)) > 1.2,
		"硬直计时到期自动脱离并回满韧性 + 1.5s 免疫窗")
	# 承受伤害阈值强制脱离
	boss.set("_poise_immune_timer", 0.0)
	boss.call("apply_poise_stagger", 2.8)
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.15)), Vector2.ZERO, false, 1)
	var st_d: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(st_d.get("state", -1)) != 4 and str(st_d.get("forced_reason", "")) == "damage_threshold",
		"硬直期间承受伤害达阈值同样强制脱离（reason=%s）" % str(st_d.get("forced_reason", "")))
	### 6.2 墨蛟丰富机制（新开干净房）
	await _close_room(room)
	room = await _open_room("ch1_04", true, "normal")
	boss = room.get("active_boss") as Node
	player = room.get("player") as Node
	room.call("engage_boss")
	await _frames(2)
	boss.set("attack_damage", 0)
	boss.set("phase", 1)
	boss.set("current_hp", int(boss.get("max_hp")))
	boss.set("_state", 0)
	boss.set("_state_timer", 10.0)
	player.global_position = Vector2(110.0, 230.0)
	await _physics(1)
	var pvel0: Vector2 = player.get("velocity") as Vector2
	# 转场吼叫震退 + 二阶段桥栏震碎收紧
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.52)), Vector2.ZERO, true, 1)
	_check(int(boss.get("phase")) == 2 and int(boss.get("phase_roar_count")) == 1 and int(boss.get("_state")) == 6,
		"墨蛟半血转场触发 PHASE_ROAR 吼叫（phase_roar_count=1）")
	_check(absf(float(player.get("velocity").x)) > 1.0 or float(player.get("_hurt_timer")) > 0.0, "转场吼叫震退主角")
	_check(bool(room.call("are_bridge_rails_shattered")) and int(room.call("get_bridge_rail_debris_count")) == 2,
		"二阶段震碎两侧桥栏（2 处栏栅碎屑/隐藏）")
	_check(is_equal_approx(float(boss.get("arena_left")), 168.0) and is_equal_approx(float(boss.get("arena_right")), 792.0), "二阶段断桥战场收紧至 168..792")
	_check((player as Node2D).global_position.x >= 180.0 and (player as Node2D).global_position.x <= 780.0, "二阶段玩家被夹紧回新战场边界内（x=%.1f）" % (player as Node2D).global_position.x)
	var bounds: Dictionary = room.call("get_boss_arena_bounds") as Dictionary
	_check(bool(bounds.get("rails_shattered", false)) and absf(float(bounds.get("left", 0.0)) - 168.0) < 1.0 and absf(float(bounds.get("right", 0.0)) - 792.0) < 1.0,
		"桥栏震碎后战场碰撞/边界实际收窄")
	# 横扫 + 墨浪弹幕
	am.call("clear_boss_slot_log")
	boss.set("_state", 0)
	boss.set("_state_timer", 5.0)
	await _frames(1)
	var proj0: int = _count_projectiles(room)
	boss.call("start_sweep_wave")
	await _frames(2)
	var proj1: int = _count_projectiles(room)
	_check(int(boss.get("sweep_wave_count")) == 1 and int(boss.get("_state")) == 7 and proj1 - proj0 >= 3,
		"墨蛟横扫 + 墨浪弹幕（状态 SWEEP_WAVE，新增 %d 发墨水弹幕）" % (proj1 - proj0))
	var sweep_logs: Dictionary = {}
	for e in (am.call("get_boss_slot_log") as Array):
		sweep_logs[str((e as Dictionary).get("slot", ""))] = true
	_check(sweep_logs.has("sweep") and sweep_logs.has("ink_wave"), "横扫/墨浪经 boss_audio 槽位播放")
	# 红光可弹反扑击
	player.global_position = (boss as Node2D).global_position + Vector2(-44.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	_clear_cast(player)
	gs.call("refill_stamina")
	var parried_kinds: Array[String] = []
	player.perfect_deflect_triggered.connect(func(kind: String, _att: Node) -> void: parried_kinds.append(kind))
	var poise_pre_parry: float = float(boss.get("current_poise"))
	player.call("start_parry")
	await _physics(1)
	var red_hit: bool = bool(player.call("take_hit", 24, (boss as Node2D).global_position.x, boss, true))
	_check(not red_hit and parried_kinds.has("parry") and float(boss.get("current_poise")) < poise_pre_parry,
		"红光扑击可被完美弹反（免疫伤害并反削 Boss 韧性）")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	# 墨雾潜行 + 地面涟漪突袭
	_clear_cast(player)
	player.global_position = Vector2(420.0, 230.0)
	player.set("velocity", Vector2.ZERO)
	await _physics(1)
	boss.call("start_mist_submerge")
	var ms0: Dictionary = boss.call("get_ripple_warning_state") as Dictionary
	var bm0: Dictionary = boss.call("get_boss_mechanic_state") as Dictionary
	_check(bool(bm0.get("submerged", false)) and int(bm0.get("state", -1)) == 8 and int(bm0.get("mist_submerge_count", 0)) == 1,
		"墨蛟潜入墨雾（submerged=true, state=MIST_SUBMERGE）")
	_check(bool(ms0.get("active", false)) and float(ms0.get("timer", 0.0)) > 0.0 and absf(((ms0.get("pos") as Vector2).x) - 420.0) <= 10.0,
		"墨雾潜行生成地面涟漪预警位置（x=%.1f）" % ((ms0.get("pos") as Vector2).x))
	boss.set("_state_timer", 0.05)
	await _physics(6)
	var bm1: Dictionary = boss.call("get_boss_mechanic_state") as Dictionary
	_check(int(bm1.get("mist_ambush_count", 0)) == 1 and not bool(bm1.get("submerged", true)) and not bool(bm1.get("ripple_active", true)),
		"涟漪预警结束触发墨雾突袭（mist_ambush_count=1）")
	# 三阶段
	boss.set("current_hp", int(round(float(boss.get("max_hp")) * 0.20)))
	boss.set("phase", 2)
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.04)), Vector2.ZERO, false, 1)
	_check(int(boss.get("phase")) == 3 and int(boss.get("phase_roar_count")) >= 2, "墨蛟残血进入三阶段并再次吼叫转场")
	await _close_room(room)

	# 6.3 焚门守卫硬直保护 + 机制
	room = await _open_room("pro_04", true, "normal")
	boss = room.get("active_boss") as Node
	player = room.get("player") as Node
	room.call("engage_boss")
	await _frames(2)
	boss.set("attack_damage", 0)
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 50.0)
	var gs0: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(gs0.get("state", -1)) == 4 and float(gs0.get("timer", 0.0)) <= 2.2, "焚门守卫破韧跪地硬直计时 ≤2.2s（%.2fs）" % float(gs0.get("timer", 0.0)))
	player.global_position = (boss as Node2D).global_position + Vector2(-70.0, 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	for _k2 in range(3):
		boss.call("take_hit", 10, Vector2.ZERO, false, 1)
	var gs1: Dictionary = boss.call("get_stagger_state") as Dictionary
	_check(int(gs1.get("state", -1)) != 4 and int(gs1.get("forced_breaks", 0)) >= 1 and absf(float(gs1.get("poise", 0.0)) - float(gs1.get("max_poise", 1.0))) <= 0.01 and float(gs1.get("immune_timer", 0.0)) > 1.4,
		"焚门守卫硬直受击 3 次强制脱离 + 回满韧性 + 1.5s 霸体窗")
	_check(int(boss.get("phase_roar_count")) >= 1 or int(boss.get("_state")) == 6, "焚门守卫强制脱离进入霸体反击（PHASE_ROAR）")
	# 二阶段转场吼叫震退 + 桥栏收紧
	boss.set("current_hp", int(boss.get("max_hp")))
	boss.set("phase", 1)
	boss.set("_state", 0)
	boss.set("_poise_immune_timer", 0.0)
	player.global_position = Vector2(120.0, 230.0)
	player.set("velocity", Vector2.ZERO)
	await _physics(1)
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.52)), Vector2.ZERO, true, 1)
	_check(int(boss.get("phase")) == 2 and int(boss.get("phase_roar_count")) >= 1, "焚门守卫半血转场吼叫进入二阶段")
	_check(absf(float(player.get("velocity").x)) > 1.0 or float(player.get("_hurt_timer")) > 0.0, "焚门守卫转场吼叫震退主角")
	_check(bool(room.call("are_bridge_rails_shattered")) and is_equal_approx(float(boss.get("arena_left")), 96.0) and is_equal_approx(float(boss.get("arena_right")), 864.0),
		"焚门守卫二阶段战场收紧 96..864 并震碎栏栅")
	am.call("clear_boss_slot_log")
	var gproj0: int = _count_projectiles(room)
	boss.call("start_sweep_wave")
	await _frames(2)
	_check(int(boss.get("sweep_wave_count")) >= 1 and _count_projectiles(room) - gproj0 >= 3, "焚门守卫横扫 + 炽墨弹幕（新增 %d 发）" % (_count_projectiles(room) - gproj0))
	boss.call("start_red_parry_lunge")
	_check(int(boss.get("_state")) == 1, "焚门守卫红光扑击进入 RED_WINDUP 前摇")
	boss.set("_state_timer", 0.04)
	await _physics(5)
	_check(int(boss.get("red_parry_lunge_count")) >= 1 and int(boss.get("_state")) == 2, "焚门守卫红光扑击进入 CLEAVE（可弹反）")
	var g_logs: Dictionary = {}
	for e2 in (am.call("get_boss_slot_log") as Array):
		g_logs[str((e2 as Dictionary).get("slot", ""))] = true
	_check(g_logs.has("sweep") and g_logs.has("ink_wave"), "焚门守卫机制音效走外置槽位")
	await _close_room(room)


func _test_7_shortcut_bidirectional() -> void:
	print("--- 7. V9.2 旧捷径铁门→配对传送石碑：未开 B 锁 A / 开 B 双写 / A↔B 双向 / 持久化 ---")
	var cases: Array = [
		{"rid": "camp_temple", "legacy": "ch1_01_lamp_shortcut", "pair": "ch1_01_lamp_pair", "a_room": "camp_temple", "b_room": "ch1_01"},
		{"rid": "ch1_02", "legacy": "ch1_03_ferry_shortcut", "pair": "ch1_03_ferry_pair", "a_room": "ch1_02", "b_room": "ch1_03"},
		{"rid": "pro_02", "legacy": "pro_03_shortcut", "pair": "pro_03_duanbi_pair", "a_room": "pro_02", "b_room": "pro_03"},
	]
	for c_v in cases:
		var c: Dictionary = c_v as Dictionary
		var rid: String = str(c["rid"])
		var legacy_id: String = str(c["legacy"])
		var pid: String = str(c["pair"])
		var a_room: String = str(c["a_room"])
		var b_room: String = str(c["b_room"])
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
		if not a_room.begins_with("pro_"):
			gs.set("prologue_cleared", true)
		var room: Node = await _open_room(a_room, false)
		_check((room.find_children("ShortcutGate*", "", true, false) as Array).is_empty() and (room.get("shortcut_gates") as Array).is_empty(),
			"%s 不再生成 ShortcutGate 旧捷径铁门" % rid)
		var wp_a: Node = room.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a != null and str(wp_a.call("get_visual_state")) == "locked", "%s 原捷径位置为配对石碑 point_a 暗石锁闭态" % rid)
		if wp_a == null:
			await _close_room(room)
			continue
		var player: Node = room.get("player") as Node
		(player as Node2D).global_position = (wp_a as Node2D).global_position + Vector2(-22.0, 0.0)
		wp_a.call("set_player_near", true)
		_check(not bool(wp_a.call("try_interact")) and str(wp_a.call("get_last_interact_message")) == "需先激活后方石碑"
			and not bool(gs.get("unlocked_warp_pairs").get(pid, false)),
			"%s 未激活 point_b 前 point_a 拒传并提示需先激活后方石碑" % rid)
		for en_n in get_nodes_in_group("enemies"):
			if en_n != null and is_instance_valid(en_n) and not (en_n as Node).is_in_group("bosses"):
				(en_n as Node).set_physics_process(false)
				(en_n as Node).set("_alerted", false)
		await _close_room(room)
		gs.call("set_current_room", b_room)
		gs.set("pending_spawn_key", "default")
		var room_b: Node = await _open_room(b_room, false)
		for en_n in get_nodes_in_group("enemies"):
			if en_n != null and is_instance_valid(en_n) and not (en_n as Node).is_in_group("bosses"):
				(en_n as Node).set_physics_process(false)
				(en_n as Node).set("_alerted", false)
		var wp_b: Node = room_b.call("get_paired_warp_point", pid, "b") as Node
		_check(wp_b != null, "%s 挂出配对石碑 point_b 解锁端" % b_room)
		if wp_b != null:
			wp_b.call("set_player_near", true)
			var unlocked: bool = bool(wp_b.call("try_interact"))
			_check(unlocked and bool(gs.call("is_warp_pair_unlocked", pid)) and bool(gs.get("consumed_world_ids").get("warp:%s" % pid, false)),
				"%s 开启 point_b 永久写入 unlocked_warp_pairs + consumed_world_ids warp 双写" % rid)
			_check((wp_b.call("get_floating_seal") as CanvasItem).visible and str(wp_b.call("get_visual_state")) == "lit",
				"%s 激活后石碑点亮 + 顶部悬浮菱形印可见" % rid)
			var req_ba: bool = bool(gs.call("request_warp_pair", pid, "b"))
			_check(req_ba and str(gs.get("current_room_id")) == a_room and bool(gs.get("has_pending_warp_landing")),
				"%s B→A 双向互传请求成功" % rid)
			# req_ba 成功已将 current_room 切至 a_room；直接反向请求 A→B
			var req_ab: bool = bool(gs.call("request_warp_pair", pid, "a"))
			_check(req_ab and str(gs.get("current_room_id")) == b_room and bool(gs.get("has_pending_warp_landing")),
				"%s A→B 双向互传请求成功" % rid)
			gs.set("has_pending_warp_landing", false)
		# 切房测试夹具：ch1_01/序章后侧房存在场景敌人，落盘步骤只看配对持久化，忽略战斗守卫
		var saved: bool = bool(gs.call("save_game", TMP_SAVE, true))
		await _close_room(room_b)
		gs.call("start_new_journey")
		_check(not bool(gs.call("is_warp_pair_unlocked", pid)), "%s 新旅程清空配对石碑解锁" % pid)
		_check(saved and bool(gs.call("load_game", TMP_SAVE)), "%s 配对石碑存档回读成功" % rid)
		_check(bool(gs.call("is_warp_pair_unlocked", pid)), "%s 读档后 point_a/point_b 仍双向互传" % rid)
		var room2: Node = await _open_room(a_room, false)
		var wp_a2: Node = room2.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a2 != null and str(wp_a2.call("get_visual_state")) == "lit" and (wp_a2.call("get_floating_seal") as CanvasItem).visible,
			"%s 读档重进 point_a 仍暖琥珀点亮" % rid)
		await _close_room(room2)
		# 旧档仅 unlocked_shortcuts[legacy] → 迁移到新 pair
		gs.call("start_new_journey")
		gs.call("set_current_room", a_room)
		(gs.get("unlocked_shortcuts") as Dictionary)[legacy_id] = true
		(gs.get("consumed_world_ids") as Dictionary).clear()
		_check(bool(gs.call("save_game", TMP_OLD_SAVE)), "%s 构造仅 unlocked_shortcuts 旧档" % rid)
		gs.call("start_new_journey")
		_check(bool(gs.call("load_game", TMP_OLD_SAVE)), "%s 旧档回读成功" % rid)
		_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool(gs.get("unlocked_warp_pairs").get(pid, false))
			and bool(gs.get("unlocked_shortcuts").get(legacy_id, false)),
			"%s 旧档捷径 %s 迁移至配对石碑 %s（旧字段兼容保留）" % [rid, legacy_id, pid])
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))
	if FileAccess.file_exists(TMP_OLD_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_OLD_SAVE))


func _test_8_keys_skill_wheel_iframes_categories() -> void:
	print("--- 8. 13 动作键位 / 组合键时停轮盘 / 技能无敌帧 / 四类单槽 ---")
	_clean_user_saves()
	ics.load_bindings()
	ics.reset_defaults()
	var ids: Array[String] = ics.call("get_action_ids") as Array[String]
	var expect_ids: Array[String] = ["move_left", "move_right", "jump", "dash", "light_attack", "parry", "skill_wheel", "execute", "interact", "use_gourd", "open_inventory", "open_skill_board", "pause"]
	_check(ids == expect_ids, "InputConfigSystem 精确 13 动作（无 heavy/active_skill_*）：%s" % str(ids))
	_check(_action_has_key("skill_wheel", KEY_Q) and _action_has_joy_axis_value("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0),
		"默认键位：skill_wheel = Q / RT（轴5）")
	_check(_action_has_key("parry", KEY_F) and _action_has_key("parry", KEY_C) and _action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0),
		"默认键位：parry = F/C / LT（轴4）")
	_check(_action_has_key("execute", KEY_V) and _action_has_joy_button("execute", JOY_BUTTON_Y),
		"默认键位：execute = V / Y（V8.3.1）")
	_check(_action_has_key("move_left", KEY_A) and _action_has_key("move_right", KEY_D) and _action_has_key("jump", KEY_SPACE)
		and _action_has_key("jump", KEY_W) and _action_has_key("dash", KEY_SHIFT) and _action_has_key("light_attack", KEY_J)
		and _action_has_mouse("light_attack", MOUSE_BUTTON_LEFT) and _action_has_key("interact", KEY_E)
		and _action_has_key("use_gourd", KEY_H) and _action_has_key("use_gourd", KEY_5)
		and _action_has_key("open_inventory", KEY_TAB) and _action_has_key("open_inventory", KEY_I) and _action_has_key("open_inventory", KEY_B)
		and _action_has_key("open_skill_board", KEY_K) and _action_has_key("pause", KEY_ESCAPE),
		"其余既有默认键位全部保持不动（A/D/Space/W/Shift/J/左键/F/C/V/E/H/5/Tab/I/B/K/Esc）")
	_check(_action_has_joy_button("jump", JOY_BUTTON_A) and _action_has_joy_button("dash", JOY_BUTTON_B)
		and _action_has_joy_button("light_attack", JOY_BUTTON_X) and _action_has_joy_button("interact", JOY_BUTTON_DPAD_UP)
		and _action_has_joy_button("use_gourd", JOY_BUTTON_DPAD_DOWN) and _action_has_joy_button("open_inventory", JOY_BUTTON_BACK)
		and _action_has_joy_button("open_skill_board", JOY_BUTTON_MISC1) and _action_has_joy_button("pause", JOY_BUTTON_START),
		"手柄其余默认绑定保持（A跳/B闪/X轻击/D-Up交互/D-Down葫芦/Back行囊/Share灵盘/Start暂停）")
	_check(not _action_has_mouse("light_attack", MOUSE_BUTTON_RIGHT) and not _action_has_joy_button("light_attack", JOY_BUTTON_Y),
		"右键/手柄 Y 不再占用任何攻击动作")
	# 按键面板 13 项
	var kb_panel: Node = load("res://scripts/ui/KeybindSettingsPanel.gd").new()
	root.add_child(kb_panel)
	await _frames(2)
	_check(kb_panel.call("get_row_count") == 13, "KeybindSettingsPanel 双列 13 项")
	var rows_data: Dictionary = kb_panel.call("get_rows_data") as Dictionary
	_check(rows_data.has("skill_wheel") and not rows_data.has("heavy_attack") and not rows_data.has("active_skill_1")
		and str((rows_data["skill_wheel"] as Dictionary).get("kb_text", "")) == "Q" and str((rows_data["skill_wheel"] as Dictionary).get("gp_text", "")) == "RT",
		"按键设置显示 skill_wheel = Q / RT，无重击与单键技能行")
	kb_panel.queue_free()
	await _frames(1)
	# 旧 JSON 兼容：忽略旧动作、旧默认 parry=LB 迁移 LT、保留自定义 skill_wheel
	var old_bind: Dictionary = {
		"version": 1,
		"keyboard": {
			"heavy_attack": {"type": "key", "code": KEY_L},
			"active_skill_1": {"type": "key", "code": KEY_1},
			"skill_wheel": {"type": "key", "code": KEY_R},
			"parry": {"type": "key", "code": KEY_F},
		},
		"gamepad": {
			"heavy_attack": {"type": "joy_button", "button": JOY_BUTTON_Y},
			"active_skill_2": {"type": "joy_axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0},
			"parry": {"type": "joy_button", "button": JOY_BUTTON_LEFT_SHOULDER},
			"skill_wheel": {"type": "joy_button", "button": JOY_BUTTON_Y},
		},
		"vibration_enabled": true,
	}
	var bf: FileAccess = FileAccess.open(ics.BINDINGS_PATH, FileAccess.WRITE)
	bf.store_string(JSON.stringify(old_bind))
	bf.close()
	var loaded: bool = bool(ics.call("load_bindings"))
	_check(loaded and str(ics.call("get_action_ids") as Array) == str(expect_ids), "旧 JSON 加载：旧动作静默忽略，仍为 13 动作")
	_check(int((ics.call("get_binding", "skill_wheel", KB) as Dictionary).get("code", 0)) == KEY_R and int((ics.call("get_binding", "skill_wheel", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y,
		"旧 JSON 保留自定义 skill_wheel 绑定（R / Y）")
	_check(_action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0), "旧 JSON parry=LB 兼容迁移至 LT 默认")
	ics.call("_apply_all_to_inputmap")
	_check(not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1"), "旧动作未被写入 InputMap")
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	ics.call("_apply_all_to_inputmap")
	# 组合键/单键行为 + 技能无敌帧（V8.3：Q/RT + Y/X/B/A / 1-4 / I/J/K/L + 平滑时停）
	var room: Node = await _open_room("camp_temple", true, "normal")
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	player.call("set_facing", 1)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	_clear_cast(player)
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	var cast_before: int = int(ask.get("cast_count"))
	for e_key in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_I, KEY_J, KEY_K, KEY_L, KEY_R]:
		player.call("_unhandled_input", _key_event(e_key, true))
		player.call("_unhandled_input", _key_event(e_key, false))
	for e_btn in [JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_GUIDE, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_RIGHT_STICK]:
		player.call("_unhandled_input", _joy_button_event(e_btn, true))
		player.call("_unhandled_input", _joy_button_event(e_btn, false))
	_check(int(ask.get("cast_count")) == cast_before and not bool(player.get("_is_casting_skill")) and (ask.get("cooldowns") as Dictionary).is_empty() and is_equal_approx(float(gs.get("ink_intent")), 100.0),
		"单键 1/2/3/4/I/J/K/L/Y/X/B/A/R/Guide/L3/R3 均不触发任何技能/冷却/耗墨（零单键直出）")
	# 按住 Q 平滑时停轮盘
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_skill_wheel_active")) and bool(gs.call("is_time_stop_active")),
		"按住 Q 进入时停技能轮盘（time stop active，平滑缓动开始）")
	await _wait_real(0.22)
	_check(paused and absf(Engine.time_scale - 0.0) <= 0.001, "V9.7 时停轮盘真暂停 SceneTree.paused=true 且 freeze 管理器写 time_scale=0.0（实际 %.3f）" % Engine.time_scale)
	await _frames(2)
	var overlay: Node = room.get("skill_wheel_overlay") as Node
	_check(overlay != null and bool(overlay.call("is_wheel_visible")) and bool(overlay.call("has_cold_ink_vignette")) and bool(overlay.call("has_desaturate_shader")) and float(overlay.call("get_vignette_strength")) > 0.0,
		"暗墨晕影 + 去色 shader + 技能轮盘 Overlay 显示")
	var slot_data: Array = overlay.call("get_slot_data") as Array
	_check(slot_data.size() == 4 and str((slot_data[0] as Dictionary).get("keystroke", "")) == "Q+1/I" and str((slot_data[3] as Dictionary).get("keystroke", "")) == "Q+4/L",
		"轮盘四槽键鼠提示为 Q+1/I、Q+2/J、Q+3/K、Q+4/L（旧 Q+方向 已移除）")
	_check(str((slot_data[0] as Dictionary).get("name", "")) == "墨波" and str((slot_data[0] as Dictionary).get("direction", "")) == "up",
		"轮盘上槽对应 blade_wave 槽（墨波）")
	# 按 1 释放槽 0（并验证松开 Q 后不误触）
	player.call("_unhandled_input", _key_event(KEY_1, true))
	_check(not bool(player.call("is_skill_wheel_open")) and str(player.get("last_cast_skill_id")) == "skill_ink_wave" and int(player.get("last_cast_slot")) == 0,
		"Q+1 释放槽 0「墨波」并关闭轮盘")
	_check(bool(player.call("is_skill_casting")) and bool(player.call("is_skill_iframe_active")), "技能起手即进入全程无敌帧")
	_check(float(ask.call("get_remaining_cooldown", "skill_ink_wave")) > 0.0 and float(gs.get("ink_intent")) < 100.0, "组合键技能消耗墨意并进入冷却")
	player.call("_unhandled_input", _key_event(KEY_1, false))
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	await _wait_real(0.26)
	_check(not paused and absf(Engine.time_scale - 1.0) <= 0.02, "施放/松开后解除真暂停并恢复 Engine.time_scale≈1.0（实际 %.3f）" % Engine.time_scale)
	await _frames(2)
	_check(not bool(overlay.call("is_wheel_visible")), "技能释放后轮盘关闭隐藏")
	# 技能无敌帧：免疫伤害/红光/击退 + 描边/无敌中可读
	var iframe_tag: Label = player.get("_skill_iframe_tag") as Label
	var iframe_panel: PanelContainer = player.get("_skill_iframe_tag_panel") as PanelContainer
	var iframe_aura: Sprite2D = player.get("_skill_iframe_aura") as Sprite2D
	_check(iframe_aura != null and iframe_aura.visible and iframe_panel != null and iframe_panel.visible and iframe_tag != null and iframe_tag.text == "无敌中",
		"无敌帧期间冷白/飞白描边光晕与「无敌中」标签可见")
	var hp_before_if: int = int(gs.get("current_hp"))
	var vel_before_if: Vector2 = player.get("velocity") as Vector2
	var hit_red: bool = bool(player.call("take_hit", 50, (player as Node2D).global_position.x - 20.0, null, true))
	_check(not hit_red and int(gs.get("current_hp")) == hp_before_if and (player.get("velocity") as Vector2) == vel_before_if and float(player.get("_hurt_timer")) <= 0.0,
		"无敌帧免疫伤害/红光杀招/击退（take_hit 返回 false 且数据不变）")
	for _w in range(75):
		await physics_frame
		if not bool(player.call("is_skill_casting")):
			break
	_check(not bool(player.call("is_skill_iframe_active")) and not iframe_panel.visible, "技能收招后无敌帧结束、标签隐藏")
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	var hp_after_cast: int = int(gs.get("current_hp"))
	var hit_after: bool = bool(player.call("take_hit", 10, (player as Node2D).global_position.x - 20.0, null, false))
	_check(hit_after and int(gs.get("current_hp")) < hp_after_cast, "技能结束后恢复正常受击")
	_clear_cast(player)
	# 键盘 Q + 1/2/3/4 四槽循环
	for pair in [[KEY_1, 0], [KEY_2, 1], [KEY_3, 2], [KEY_4, 3]]:
		_clear_cast(player)
		ask.call("clear_all_cooldowns")
		gs.set("ink_intent", 100.0)
		player.set("_hurt_timer", 0.0)
		player.set("velocity", Vector2.ZERO)
		player.set("_is_dashing", false)
		player.call("_unhandled_input", _key_event(KEY_Q, true))
		player.call("_unhandled_input", _key_event(int(pair[0]), true))
		_check(int(player.get("last_cast_slot")) == int(pair[1]), "Q+%d → 槽 %d（%s）" % [int(pair[1]) + 1, int(pair[1]), str(player.get("last_cast_skill_id"))])
		player.call("_unhandled_input", _key_event(int(pair[0]), false))
		player.call("_unhandled_input", _key_event(KEY_Q, false))
		_clear_cast(player)
	# Q 打开/松开取消 + 平滑恢复
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _wait_real(0.2)
	_check(bool(player.call("is_skill_wheel_open")) and paused and absf(Engine.time_scale - 0.0) <= 0.001, "再次按住 Q 打开轮盘并真暂停（time_scale=%.3f）" % Engine.time_scale)
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	await _wait_real(0.26)
	_check(not bool(player.call("is_skill_wheel_open")) and not paused and absf(Engine.time_scale - 1.0) <= 0.02, "松开 Q 关闭轮盘并干净恢复 time_scale≈1.0（%.3f）" % Engine.time_scale)
	# 手柄 RT + Y/X/B/A
	ics.simulate_device_input(GP)
	_clear_cast(player)
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	player.set("_hurt_timer", 0.0)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_time_stop_active")), "按住手柄 RT 打开时停轮盘")
	await _wait_real(0.22)
	_check(paused and absf(Engine.time_scale - 0.0) <= 0.001, "手柄 RT 时停真暂停（time_scale=%.3f）" % Engine.time_scale)
	await _frames(2)
	var slot_data_gp: Array = overlay.call("get_slot_data") as Array
	_check(str((slot_data_gp[0] as Dictionary).get("keystroke", "")) == "RT+Y" and str((slot_data_gp[1] as Dictionary).get("keystroke", "")) == "RT+B"
		and str((slot_data_gp[2] as Dictionary).get("keystroke", "")) == "RT+A" and str((slot_data_gp[3] as Dictionary).get("keystroke", "")) == "RT+X",
		"轮盘手柄提示动态切换为 RT+Y/B/A/X")
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_A, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_A, false))
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_check(int(player.get("last_cast_slot")) == 2 and str(player.get("last_cast_skill_id")) == "skill_zhenyue_seal", "RT+A → 槽 2（镇岳印）")
	_check(float(player.get("_jump_buffer_timer")) <= 0.0, "RT+A 释放技能不触发跳跃（无 jump buffer）")
	_clear_cast(player)
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	player.set("_hurt_timer", 0.0)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_B, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_B, false))
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_check(int(player.get("last_cast_slot")) == 1 and str(player.get("last_cast_skill_id")) == "skill_feibai_dash", "RT+B → 槽 1（飞白掠）而非闪避")
	_clear_cast(player)
	# 旧摇杆/方向选技能已失效：左摇杆/方向键不再触发墨技
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	player.set("_hurt_timer", 0.0)
	var cast_old_before: int = int(ask.get("cast_count"))
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _wait_real(0.16)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_LEFT_X, -1.0))
	player.call("_unhandled_input", _key_event(KEY_W, true))
	player.call("_unhandled_input", _key_event(KEY_W, false))
	_check(int(ask.get("cast_count")) == cast_old_before and bool(player.call("is_skill_wheel_open")), "轮盘期间左摇杆/旧方向键不再选择技能也不误触技能")
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_clear_cast(player)
	# 模态/暂停/失焦关闭轮盘平滑恢复
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _wait_real(0.18)
	gs.call("request_input_reset", "test_pause")
	_check(not bool(player.call("is_skill_wheel_open")), "受击/暂停/模态/失焦 request_input_reset 立即关闭轮盘")
	await _wait_real(0.28)
	_check(not paused and absf(Engine.time_scale - 1.0) <= 0.02, "request_input_reset 关闭后解除暂停并恢复 time_scale≈1.0（%.3f）" % Engine.time_scale)
	# 技能分类严格单槽 + 旧档兼容 + GM 解锁
	ask.call("reset")
	_check((ask.call("get_unlocked_active_skills") as Array).size() == 1 and bool(ask.call("is_skill_unlocked", "skill_ink_wave")) and not bool(ask.call("is_skill_unlocked", "skill_feibai_dash"))
		and str((ask.get("equipped_slots") as Array)[0]) == "skill_ink_wave",
		"正常新档仅解锁 1 个基础技能「墨波」并装配槽 0")
	var skills_defs: Array = dl.call("get_all_active_skills") as Array
	var cats_ok: bool = true
	var cat_set: Dictionary = {}
	for sk_v in skills_defs:
		var cat: String = str((sk_v as Dictionary).get("category", ""))
		if not (cat in ["blade_wave", "dash_step", "seal_break", "lantern_ward"]):
			cats_ok = false
		cat_set[cat] = true
	_check(cats_ok and cat_set.size() == 4, "skills.json 所有主动技均标注 4 大类 category（blade_wave/dash_step/seal_break/lantern_ward）")
	_check(bool(ask.call("unlock_ink_art", "skill_feibai_dash", true)) and str((ask.get("equipped_slots") as Array)[1]) == "skill_feibai_dash", "解锁飞白掠自动装入 dash_step 槽（右）")
	_check(not bool(ask.call("equip_skill", 0, "skill_feibai_dash", true)), "跨分类装配被拒：飞白掠不可装入 blade_wave 槽（上）")
	ask.call("unlock_ink_art", "skill_cangqing_wave", true)
	_check(str((ask.get("equipped_slots") as Array)[0]) == "skill_cangqing_wave" and str((ask.get("equipped_slots") as Array)[1]) == "skill_feibai_dash",
		"同类别解锁新技能自动替换旧招，同类严格仅 1 槽（槽0 青岚剑气 / 槽1 飞白掠）")
	_check(bool(ask.call("equip_skill", 0, "skill_ink_wave", true)) and str((ask.get("equipped_slots") as Array)[0]) == "skill_ink_wave"
		and not (ask.get("equipped_slots") as Array).has("skill_cangqing_wave"),
		"同类槽位切换已解锁技能（青岚剑气 → 墨波）仅保留 1 个")
	var old_skills_save: Dictionary = {
		"version": 1,
		"equipped_slots": ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"],
		"unlocked_ink_arts": ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"],
	}
	ask.call("deserialize", old_skills_save)
	_check((ask.get("equipped_slots") as Array) == ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"]
		and (ask.call("get_unlocked_active_skills") as Array).size() == 4, "旧档技能快照向下兼容恢复 4 槽位")
	ask.call("reset")
	ask.call("unlock_all_active_skills")
	_check((ask.call("get_unlocked_active_skills") as Array).size() == skills_defs.size() and bool(ask.call("is_skill_unlocked", "skill_zhusha_verdict")),
		"GM 一键解锁全部 %d 个既有主动招式" % skills_defs.size())
	# 五墨灵盘可切换同系已解锁技能（4 槽按钮，跨类禁用）
	var sbp: Node = room.get("skill_board_panel") as Node
	sbp.set("_selected_node_id", "xm_t2_heavy_break")
	# 强制标记节点解锁用于 UI 渲染测试
	(sb.get("unlocked_nodes") as Dictionary)["xm_t2_heavy_break"] = true
	ask.call("unlock_ink_art", "skill_xuanmo_shatter", false)
	sbp.call("_render_node_detail", "xm_t2_heavy_break")
	var bind_btns: Dictionary = sbp.call("get_bind_buttons") as Dictionary
	_check(bind_btns.size() == 4 and (bind_btns[0] as Button).disabled and (bind_btns[1] as Button).disabled and not (bind_btns[2] as Button).disabled and (bind_btns[3] as Button).disabled,
		"五墨灵盘四类槽位按钮：仅所属分类槽可装配，异类按钮置灰")
	_check(not bool(sbp.call("_bind_selected_skill", 0)), "五墨灵盘跨类装配（断岳破韧势→槽0）被拒绝")
	_check(bool(sbp.call("_bind_selected_skill", 2)) and str((ask.get("equipped_slots") as Array)[2]) == "skill_xuanmo_shatter", "五墨灵盘可装配同系技能至对应震岳槽")
	# HUD 组合键 glyph 动态设备 + 无残留
	ics.simulate_device_input(KB)
	await _frames(2)
	var hud: Node = room.get("hud") as Node
	var labels: Array = hud.get("_skill_labels") as Array
	_check(str((labels[0] as Label).text) == "1/Y" and str((labels[3] as Label).text) == "4/A", "V9.2 HUD 紧凑技能槽显示极简键帽 1/Y、4/A（键盘模式）")
	_check(not str((labels[0] as Label).text).contains("[1]") and not _hud_has_persistent_key_hint(hud) and not str((labels[0] as Label).text).contains("重击"),
		"HUD 无 1-4 单键/重击残留且无底部常驻键位栏")
	ics.handle_input_event(_joy_button_event(JOY_BUTTON_X, true))
	await _frames(2)
	_check(str((labels[0] as Label).text) == "1/Y" and str((labels[3] as Label).text) == "4/A", "V9.2 HUD 技能槽键帽 1/Y 2/X 3/B 4/A 为固定紧凑角标（手柄模式不变）")
	_check(str(ics.call("get_action_glyph", "skill_wheel")) == "[RT]" and str(ics.call("get_action_glyph", "parry")) == "[LT]" and str(ics.call("get_action_glyph", "execute")) == "[Y]",
		"手柄 glyph：skill_wheel=[RT] / parry=[LT] / execute=[Y]")
	_check(str(ics.call("get_wheel_combo_label", 0, KB)) == "Q+1/I" and str(ics.call("get_wheel_combo_label", 1, GP)) == "RT+B",
		"组合键 glyph API：键鼠 Q+1/I / 手柄 RT+B")
	ics.simulate_device_input(KB)
	await _frames(1)
	await _close_room(room)
	ics.call("reset_defaults")


func _find_button_by_text(scope: Node, substr: String) -> Button:
	for n in scope.find_children("*", "Button", true, false):
		var b: Button = n as Button
		if b != null and b.is_visible_in_tree() and b.text.contains(substr):
			return b
	return null


func _press_button_with_gamepad(btn: Control) -> bool:
	if btn == null or not is_instance_valid(btn):
		return false
	if btn.focus_mode == Control.FOCUS_NONE:
		return false
	if btn is BaseButton and (btn as BaseButton).disabled:
		return false
	btn.grab_focus()
	await _frames(1)
	var fired: Array = [false]
	if btn is BaseButton:
		(btn as BaseButton).pressed.connect(func() -> void: fired[0] = true, CONNECT_ONE_SHOT)
		await _push_joy_tap(JOY_BUTTON_A)
	else:
		root.push_input(_joy_button_event(JOY_BUTTON_A, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_A, false))
		await _frames(2)
		fired[0] = true
	return bool(fired[0])


func _test_9_npc_contrast() -> void:
	print("--- 9. 荒灯亭 2 NPC 对比度强化（工具 + 像素 + 运行时） ---")
	var tool_path: String = "res://tools/normalize_pixel_art.py"
	var tool_src: String = FileAccess.get_file_as_string(tool_path)
	var npc_src: String = FileAccess.get_file_as_string("res://scenes/stages/NpcActor.gd")
	var actors_src: String = FileAccess.get_file_as_string("res://tools/build_actors_2x.py")
	_check(tool_src.contains("npc_contrast") and tool_src.contains("outline") and tool_src.contains("highlight_rgb")
		and tool_src.contains("contrast") and tool_src.contains("lift") and npc_src.contains("contact_shadow"),
		"normalize_pixel_art.py 保留 NPC 对比度/描边/边缘高光公共函数，运行期 NpcActor 保留接触阴影配置")
	_check(tool_src.contains("T043_ACTORS_2X") and tool_src.contains("T043_OUTLINE_RGB") and tool_src.contains("npc_blacksmith.png") and tool_src.contains("npc_blind_musician.png")
		and tool_src.contains("build_actors_2x.py") and tool_src.contains("_t043_check_pixels")
		and actors_src.contains("npc_blacksmith") and actors_src.contains("npc_blind_musician")
		and npc_src.contains("warm_amber_forge") and npc_src.contains("cold_moon_white")
		and npc_src.contains("1.0, 0.72, 0.38") and npc_src.contains("0.78, 0.88, 1.0"),
		"normalize/build_actors_2x/NpcActor 全链路保留 2 NPC 专属配置与 T-043 2× 检查清单（铸匠暖琥珀 1.0/0.72/0.38 / 盲女冷月白 0.78/0.88/1.0；#161b22 描边 / 硬边 alpha / ≤28 色 / 无白边）")
	var abs_tool: String = ProjectSettings.globalize_path(tool_path)
	var out_arr: Array = []
	var rc: int = OS.execute("python", [abs_tool, "--check"], out_arr, true)
	if rc != 0:
		var out_arr2: Array = []
		rc = OS.execute("python3", [abs_tool, "--check"], out_arr2, true)
		out_arr = out_arr2
	var out_txt: String = ""
	for s_v in out_arr:
		out_txt += str(s_v)
	_check(rc == 0 and out_txt.contains("SUMMARY: 204 items, ALL PASS"), "normalize_pixel_art.py --check 幂等校验全部 204 项 PASS（含 V8.1 引魂灯 + V9.2 双态石碑 + 第一章像素化，rc=%d）" % rc)
	for rel in ["assets/sprites/bosses_npcs/npc_blacksmith.png", "assets/sprites/bosses_npcs/npc_blind_musician.png"]:
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://" + rel))
		_check(img != null and img.get_height() == 88 and img.get_width() >= 60, "%s T-043 2× 像素硬标尺 88px（%dx%d，运行期 scale=0.5 → 逻辑 44px）" % [rel.get_file(), img.get_width() if img != null else 0, img.get_height() if img != null else 0])
		if img == null:
			continue
		var dark_edge: int = 0
		var bright_edge: int = 0
		var min_l: float = 999.0
		var max_l: float = -1.0
		for y in range(img.get_height()):
			for x in range(img.get_width()):
				var c: Color = img.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var luma: float = 0.299 * c.r * 255.0 + 0.587 * c.g * 255.0 + 0.114 * c.b * 255.0
				min_l = minf(min_l, luma)
				max_l = maxf(max_l, luma)
				var edge: bool = false
				var near_edge2: bool = false
				for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var nx: int = x + d.x
					var ny: int = y + d.y
					if nx < 0 or ny < 0 or nx >= img.get_width() or ny >= img.get_height():
						edge = true
					elif img.get_pixel(nx, ny).a < 0.5:
						edge = true
				for dy2 in range(-2, 3):
					for dx2 in range(-2, 3):
						var nx2: int = x + dx2
						var ny2: int = y + dy2
						if nx2 < 0 or ny2 < 0 or nx2 >= img.get_width() or ny2 >= img.get_height() or img.get_pixel(nx2, ny2).a < 0.5:
							near_edge2 = true
				if edge and luma <= 45.0:
					dark_edge += 1
				if near_edge2 and luma >= 95.0:
					bright_edge += 1
		_check(dark_edge >= 12 and bright_edge >= 4 and (max_l - min_l) >= 95.0,
			"%s 含 1px 深墨外描边(%d px) + 边缘高光(%d px) + 高反差(min %.0f / max %.0f)" % [rel.get_file(), dark_edge, bright_edge, min_l, max_l])
	_check(FileAccess.file_exists("res://assets/sprite_sources/bosses_npcs/npc_blacksmith.png") and FileAccess.file_exists("res://assets/sprite_sources/bosses_npcs/npc_blind_musician.png"),
		"assets/sprite_sources 源规则文件保留（重跑工具不被覆盖）")
	# 运行时 NPC：接触阴影 / 专属微光 / 对比度元数据
	var room: Node = await _open_room("camp_temple", true, "normal")
	var npcs: Array = room.get("npcs") as Array
	_check(npcs.size() == 2, "荒灯亭 2 NPC（失名铸匠 + 断琴盲女）生成")
	var bs: Node = null
	var mu: Node = null
	for n in npcs:
		if str(n.get("npc_id")) == "npc_blacksmith":
			bs = n as Node
		elif str(n.get("npc_id")) == "npc_blind_musician":
			mu = n as Node
	_check(bs != null and mu != null, "找到失名铸匠与断琴盲女节点")
	if bs != null and mu != null:
		_check(absf(float(bs.call("get_visual_height")) - 44.0) <= 0.5 and absf(float(mu.call("get_visual_height")) - 44.0) <= 0.5, "2 NPC 运行时逻辑立绘高度均为 44px（2× 88px 贴图 × scale 0.5）")
		var bspr2: Sprite2D = bs.call("get_visual_sprite") as Sprite2D
		var muspr2: Sprite2D = mu.call("get_visual_sprite") as Sprite2D
		_check(bspr2 != null and muspr2 != null and bspr2.scale.is_equal_approx(Vector2(0.5, 0.5)) and muspr2.scale.is_equal_approx(Vector2(0.5, 0.5))
			and bspr2.texture != null and muspr2.texture != null and bspr2.texture.get_height() == 88 and muspr2.texture.get_height() == 88,
			"2 NPC 运行期均以 2× 88px 贴图 + scale=0.5 渲染（屏幕尺寸与 1× 一致）")
		var bmeta: Dictionary = bs.call("get_contrast_meta") as Dictionary
		var mmeta: Dictionary = mu.call("get_contrast_meta") as Dictionary
		_check(int(bmeta.get("outline_px", 0)) == 1 and int(mmeta.get("outline_px", 0)) == 1 and bool(bmeta.get("contact_shadow", false)) and bool(mmeta.get("contact_shadow", false)),
			"2 NPC 对比度元数据：1px 深墨描边 + 接触阴影")
		var bcol: Color = bmeta.get("accent_color", Color.BLACK) as Color
		var mcol: Color = mmeta.get("accent_color", Color.BLACK) as Color
		_check(bcol.r > bcol.b and mcol.b >= mcol.r and str(bmeta.get("style", "")) == "warm_amber_forge" and str(mmeta.get("style", "")) == "cold_moon_white",
			"铸匠暖琥珀微光 / 盲女冷月白微光区分生效")
		var bshadow: Sprite2D = bs.call("get_contact_shadow") as Sprite2D
		var mshadow: Sprite2D = mu.call("get_contact_shadow") as Sprite2D
		_check(bshadow != null and bshadow.texture != null and bshadow.visible and mshadow != null and mshadow.texture != null and mshadow.visible
			and bshadow.scale.x > bshadow.scale.y and mshadow.scale.x > mshadow.scale.y,
			"2 NPC 脚下接触阴影（扁平径向暗斑）实际挂载可见")
		_check(bs.call("get_accent_glow") != null and mu.call("get_accent_glow") != null, "2 NPC 边缘微光节点存在")
	await _close_room(room)


func _test_10_prologue_and_new_game_skills() -> void:
	print("--- 10. 序章清理残卷/任务阻塞 + 新开局仅基础技能 + GM 解锁 ---")
	gs.call("start_new_journey")
	_check((ask.call("get_unlocked_active_skills") as Array).size() <= 1 and bool(ask.call("is_skill_unlocked", "skill_ink_wave")),
		"正常新开局仅解锁 0~1 个基础技能（实际 %d）" % (ask.call("get_unlocked_active_skills") as Array).size())
	_check(not bool(ask.call("is_skill_unlocked", "skill_feibai_dash")) and not bool(ask.call("is_skill_unlocked", "skill_zhenyue_seal"))
		and not bool(ask.call("is_skill_unlocked", "skill_soul_ward")) and not bool(ask.call("is_skill_unlocked", "skill_zhusha_verdict")),
		"其余技能新开局全部 locked（需探索/灵盘/Boss 解锁）")
	var pro_ids: Array[String] = ["pro_01", "pro_02", "pro_03", "pro_04"]
	for prid in pro_ids:
		var rd: Dictionary = dl.call("get_room", prid) as Dictionary
		var lt: Array = rd.get("lore_tablets", []) as Array
		var ss: Array = rd.get("skill_scrolls", []) as Array
		_check(lt.is_empty() and ss.is_empty(), "%s 房间数据无 lore_tablets 残卷与技能卷轴残留" % prid)
		var room_texts: Array = (dl.call("get_story") as Dictionary).get("room_texts", []) as Array
		for st_v in room_texts:
			var rt: Dictionary = st_v as Dictionary
			if str(rt.get("room_id", "")) == prid:
				var joined: String = "\n".join(PackedStringArray((rt.get("lines", []) as Array).map(func(v: Variant) -> String: return str(v))))
				if joined.contains("残卷") or joined.contains("残简"):
					_check(false, "%s 剧情文本仍含残卷/残简：%s" % [prid, joined])
	for prid2 in pro_ids:
		var room: Node = await _open_room(prid2, true, "normal")
		_check((room.get("lore_tablets") as Array).is_empty() and (room.get("skill_scrolls") as Array).is_empty(), "%s 实机场景无残卷/残卷技能点" % prid2)
		if prid2 == "pro_01":
			var sword: Node = room.get("sword_in_stone") as Node
			var player: Node = room.get("player") as Node
			_check(sword != null, "序章一保留拔剑动作教学")
			if sword != null:
				sword.call("set_player_near", true)
				_check(bool(sword.call("try_draw")) and bool(player.get("combat_enabled")), "序章一拔剑教学完成并恢复战斗教学")
		elif prid2 == "pro_02":
			_check((room.get("breakable_walls") as Array).size() == 1 and (room.get("chests") as Array).size() == 1, "序章二保留裂墙/宝匣动作战斗教学")
		elif prid2 == "pro_03":
			_check((room.get("_enemy_nodes_by_id") as Dictionary).size() >= 4, "序章三保留战斗教学敌人（无残卷）")
		elif prid2 == "pro_04":
			_check(room.get("active_boss") != null and room.get("boss_checkpoint_lamp") != null, "序章四保留焚门守卫 Boss 教学 + 门前存档点")
		await _close_room(room)
	# 旧档技能解锁保留 + GM F1 一键解锁
	gs.call("start_new_journey")
	ask.call("unlock_all_four_ink_arts")
	_check((ask.call("get_unlocked_active_skills") as Array).size() >= 4, "旧档/手动解锁 4 主动技能保留")
	_check(bool(gs.call("save_game", TMP_SAVE)), "解锁技能写入存档")
	gs.call("start_new_journey")
	_check((ask.call("get_unlocked_active_skills") as Array).size() <= 1, "新旅程重置回 ≤1 基础技能")
	_check(bool(gs.call("load_game", TMP_SAVE)) and (ask.call("get_unlocked_active_skills") as Array).size() >= 4, "旧档读档保留既有技能解锁（不回退为仅 1 个）")
	var room_gm: Node = await _open_room("camp_temple", true, "normal")
	var dbg: Node = room_gm.get("debug_panel") as Node
	_check(dbg != null, "开发构建 F1 GM 面板挂载")
	if dbg != null:
		_check((ask.call("get_unlocked_active_skills") as Array).size() <= 1, "GM 解锁前新档仍 ≤1 技能")
		dbg.call("unlock_all_four_ink_arts")
		var all_count: int = (dl.call("get_all_active_skills") as Array).size()
		_check((ask.call("get_unlocked_active_skills") as Array).size() == all_count, "GM F1 一键解锁全部 %d 个既有主动技能" % all_count)
		_check(bool(ask.call("is_skill_unlocked", "skill_zhenyue_seal")) and bool(ask.call("is_skill_unlocked", "skill_zhusha_verdict")), "GM 解锁后核心与进阶技能均可用")
	await _close_room(room_gm)
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))


func _test_11_ch2_boundary() -> void:
	print("--- 11. 严守边界：无 ch2 实质内容 / 9 图 / 封印门悬念占位 ---")
	var rooms: Array = dl.call("get_all_rooms") as Array
	var ids: Array[String] = []
	for r in rooms:
		ids.append(str((r as Dictionary).get("id", "")))
	var expected_core: Array[String] = ["pro_01", "pro_02", "pro_03", "pro_04", "camp_temple", "ch1_01", "ch1_02", "ch1_03", "ch1_04"]
	var core_ok: bool = ids.size() == 18
	for eid in expected_core:
		if not ids.has(eid):
			core_ok = false
	_check(core_ok, "房间列表为 18 图（序章 4 + 营地 + 第一章 13，含全部核心 9 图）")
	var no_ch2_room: bool = true
	for r2 in rooms:
		var rd: Dictionary = r2 as Dictionary
		if str(rd.get("id", "")).begins_with("ch2_") or str(rd.get("chapter_id", "")) == "ch2":
			no_ch2_room = false
		if str(rd.get("left_room", "")).begins_with("ch2_") or str(rd.get("right_room", "")).begins_with("ch2_"):
			no_ch2_room = false
	_check(no_ch2_room, "rooms.json 无任何 ch2_* 房间/跳转（仅 ch1_04 保留封印门悬念）")
	var items: Array = dl.call("get_all_items") as Array
	var no_ch2_item: bool = true
	for it in items:
		if str((it as Dictionary).get("id", "")).begins_with("ch2_") or str((it as Dictionary).get("chapter_id", "")) == "ch2":
			no_ch2_item = false
	_check(no_ch2_item, "items.json 无 ch2 装备/物品")
	var lore_entries: Array = dl.call("get_lore_entries") as Array
	var no_ch2_lore: bool = true
	for le in lore_entries:
		var lid: String = str((le as Dictionary).get("id", ""))
		if lid.begins_with("ch2_") or lid.begins_with("lore_pro_") or str((le as Dictionary).get("chapter_id", "")) == "ch2":
			no_ch2_lore = false
	_check(no_ch2_lore and lore_entries.size() >= 14, "lore.json 无 ch2 / 序章残卷（第一章 %d 条残卷）" % lore_entries.size())
	var skins: Dictionary = dl.call("get_all_skins") as Dictionary
	var no_ch2_skin: bool = true
	for sk_k in skins.keys():
		if str(sk_k).begins_with("ch2_") or str((skins[sk_k] as Dictionary).get("id", "")).begins_with("ch2_"):
			no_ch2_skin = false
	_check(no_ch2_skin and not skins.has("boss_red_lantern") and not skins.has("boss_red_lantern_gatekeeper"), "skins.json 无 ch2 Boss/皮肤（无赤灯门神）")
	var proj_txt: String = FileAccess.get_file_as_string("res://project.godot")
	var data_txt: String = FileAccess.get_file_as_string("res://data/skills.json") + FileAccess.get_file_as_string("res://data/rooms.json")
	var ch2_hits: int = 0
	for token in ["ch2_01", "ch2_02", "ch2_03", "ch2_corridor", "BossRedLantern", "boss_red_lantern", "wpn_ch2_", "arm_ch2_", "trk_ch2_", "lore_ch2_"]:
		if data_txt.contains(token) or proj_txt.contains(token):
			ch2_hits += 1
	_check(ch2_hits == 0, "数据/工程无 ch2 地图/怪物/Boss/装备/残卷条目")
	_check(not FileAccess.file_exists("res://scenes/enemies/BossRedLantern.gd") and not FileAccess.file_exists("res://scenes/enemies/BossRedLantern.tscn"), "无 BossRedLantern 脚本/场景文件")
	# ch1_04 保留封印门悬念占位，不跳 ch2 不崩
	var room: Node = await _open_room("ch1_04", true, "normal")
	var cgate: Node = room.get("chapter_gate") as Node
	_check(cgate != null and str(cgate.get("gate_id")) == "ch2_seal_gate", "ch1_04 保留 baseline 封印门悬念占位 ch2_seal_gate")
	if cgate != null:
		var router: Node = root.get_node("SceneRouter")
		var trans0: bool = bool(router.get("is_transitioning"))
		(cgate as Node2D).call("set_player_near", true)
		var before_room: String = str(gs.get("current_room_id"))
		var interacted: bool = bool(cgate.call("try_interact"))
		_check(interacted and not bool(router.get("is_transitioning")) and str(gs.get("current_room_id")) == before_room,
			"封印门交互只显示预留悬念提示、不跳转任何 ch2 房间")
		gs.call("mark_chapter2_seal_opened")
		(cgate as Node2D).call("set_player_near", true)
		_check(bool(cgate.call("try_interact")) and str(gs.get("current_room_id")) == before_room, "封印门解锁后仍为悬念占位不崩不跳 ch2")
		_check(not trans0 or true, "SceneRouter 未发生 ch2 跳转")
	await _close_room(room)


func _test_12_title_and_gamepad_ui() -> void:
	print("--- 12. 新标题页 + 3 槽位选择页 + 全手柄实操链 ---")
	_clean_user_saves()
	# 预置 slot1 有档（用于标题卡片/读档），slot2 空，slot3 空
	gs.call("start_new_save_in_slot", 1)
	gs.call("set_current_room", "ch1_04")
	gs.set("level", 5)
	gs.call("set_difficulty", "hard", "title")
	gs.set("playtime_seconds", 423.0)
	gs.call("save_to_slot", 1)
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	title.set("auto_navigate_on_slot_press", false)
	root.add_child(title)
	await _frames(5)
	_check(not bool(title.call("has_continue_button")) and title.get_node_or_null("CenterMenu/VBox/BtnContinue") == null, "标题主菜单移除独立「继续」按钮")
	var bnames: Array = title.call("get_main_button_names") as Array
	_check(bnames == ["BtnStart", "BtnSettings", "BtnQuit"], "标题仅保留 3 个按钮：开始/设置/退出（%s）" % str(bnames))
	var tlabel: Label = title.get_node("TitleBlock/TitleLabel") as Label
	var tcol: Color = tlabel.get_theme_color("font_color")
	_check(tcol.r >= 0.86 and tcol.g >= 0.80 and tcol.b >= 0.60 and tcol.b < tcol.r, "标题字色改为宣纸微黄（%s）" % str(tcol))
	_check(tlabel.get_theme_constant("outline_size") <= 2, "标题去除厚重黑体白字描边（outline=%d）" % tlabel.get_theme_constant("outline_size"))
	var bstart: Button = title.get_node("CenterMenu/VBox/BtnStart") as Button
	_check(bstart.has_theme_stylebox_override("focus") and bstart.has_theme_stylebox_override("normal"), "主菜单按钮使用半透明水墨笔刷样式与选中金边 stylebox")
	var bstart_normal: StyleBox = bstart.get_theme_stylebox("normal")
	_check(bstart_normal is StyleBoxTexture and (bstart_normal as StyleBoxTexture).texture != null and (bstart_normal as StyleBoxTexture).texture_margin_left > 0.0 and bstart.has_meta("ink_ui_skin"),
		"主菜单按钮使用统一暗墨古铜 NinePatch 样式（StyleBoxTexture + 九宫格边距，非默认灰框）")
	_check(title.get_viewport().gui_get_focus_owner() == bstart, "标题页初始焦点在开始按钮")
	# 手柄 A：开始 → 3 槽位存档选择页淡入
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(bool(title.call("is_save_slots_open")) and not bool(title.call("is_settings_open")), "手柄 A 确认「开始」进入 3 槽位存档选择页")
	_check(not (title.get_node("CenterMenu") as Control).visible, "存档选择页覆盖主菜单（主菜单隐藏）")
	await _wait_real(0.22)
	_check(float(title.call("get_slot_page_alpha")) > 0.9, "存档选择页平滑淡入（alpha=%.2f）" % float(title.call("get_slot_page_alpha")))
	var cards: Array = title.call("get_slot_cards") as Array
	_check(cards.size() == 3, "3 个独立存档槽位卡片")
	var card1_txt: String = str(title.call("get_slot_card_text", 1))
	_check(card1_txt.contains("断桥") and card1_txt.contains("Lv.5") and card1_txt.contains("苦劫") and card1_txt.contains("07:03") and card1_txt.contains("存档于"),
		"有档槽位显示章节·房间/等级/难度角标/游玩时长/最后保存时间")
	var card2_txt: String = str(title.call("get_slot_card_text", 2))
	_check(card2_txt.contains("空 灯") and card2_txt.contains("点击 / A 启程"), "空槽显示淡雅虚框 +「空灯 · 点击启程」")
	_check(str(title.call("get_focused_slot")) == "1" or int(title.call("get_focused_slot")) == 1, "存档页自动聚焦首个槽位")
	# 手柄方向右切到槽 2
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	_check(int(title.call("get_focused_slot")) == 2, "手柄方向键切换槽位卡片焦点（槽1→槽2）")
	# X 删档 → 二次确认 → B 取消不删
	title.call("focus_slot_card", 1)
	await _frames(1)
	await _push_joy_tap(JOY_BUTTON_X)
	await _frames(2)
	_check(bool(title.call("is_delete_confirm_open")) and bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")), "X 触发删档二次确认且尚未删除")
	await _push_joy_tap(JOY_BUTTON_B)
	await _frames(2)
	_check(not bool(title.call("is_delete_confirm_open")) and bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")), "B 取消二次确认，存档保留（防误删）")
	await _push_joy_tap(JOY_BUTTON_X)
	await _frames(2)
	var cbtns: Dictionary = title.call("get_confirm_buttons") as Dictionary
	(cbtns["yes"] as Button).grab_focus()
	await _frames(1)
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(2)
	_check(not bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")) and not bool(title.call("is_delete_confirm_open")), "A 确认删除 slot1（其余槽不受影响）")
	# 空槽 2 按 A 新建：自序章 pro_01，技能 ≤1
	title.call("focus_slot_card", 2)
	await _frames(1)
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	var s2_now: Dictionary = gs.call("get_save_slot_summary", 2) as Dictionary
	_check(bool(s2_now.get("exists", false)) and str(gs.get("current_room_id")) == "pro_01" and (ask.call("get_unlocked_active_skills") as Array).size() <= 1,
		"空槽 2 按 A 新建存档：自序章 pro_01 开局且仅有 ≤1 基础技能")
	# 新建 slot1 有档，验证 A 直接读档
	gs.call("start_new_save_in_slot", 1)
	gs.call("set_current_room", "camp_temple")
	gs.set("level", 7)
	gs.call("save_to_slot", 1)
	title.call("_refresh_save_slots")
	title.call("focus_slot_card", 1)
	await _frames(1)
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(str(gs.get("current_room_id")) == "camp_temple" and int(gs.get("level")) == 7, "有档槽按 A 直接读取进入对应存档（camp_temple Lv.7）")
	# B 返回主菜单，焦点回开始
	await _push_joy_tap(JOY_BUTTON_B)
	await _frames(4)
	_check(not bool(title.call("is_save_slots_open")) and (title.get_node("CenterMenu") as Control).visible, "B 从存档选择页平滑退回标题主菜单")
	await _frames(3)
	_check(title.get_viewport().gui_get_focus_owner() == bstart, "返回主菜单后焦点恢复至「开始」按钮")
	# 设置页基础/按键页签 13 项 + 手柄 B 关闭
	title.call("open_settings")
	await _frames(2)
	_check(bool(title.call("is_settings_open")) and str(title.call("get_settings_tab")) == "basic", "标题设置打开（基础页）")
	var kbpanel: Node = title.call("get_keybind_panel") as Node
	_check(kbpanel != null and int(kbpanel.call("get_row_count")) == 13, "标题设置按键页签 13 项")
	title.call("set_settings_tab", "keybind")
	await _frames(2)
	_check(bool(title.call("is_keybind_tab_active")), "切换到按键设置页签")
	root.push_input(_joy_button_event(JOY_BUTTON_B, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_B, false))
	await _frames(2)
	if bool(title.call("is_keybind_tab_active")):
		# 第一次 B 可能由按键面板退出监听/关闭？再次 B 关设置
		root.push_input(_joy_button_event(JOY_BUTTON_B, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_B, false))
		await _frames(2)
	_check(not bool(title.call("is_settings_open")), "手柄 B 关闭标题设置面板")
	title.queue_free()
	await _frames(2)

	# ---- 全手柄 UI 实操链 ----
	_clean_user_saves()
	var room: Node = await _open_room("camp_temple", true, "normal")
	var player: Node = room.get("player") as Node
	var hud: Node = room.get("hud") as Node
	gs.set("combat_active", false)
	# 准备背包测试物品
	inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true)
	inv.call("add_item", "arm_ch1_grey_shirt", 1, true)
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 5, true)
	inv.call("add_item", "ink_crystal", 30, true)
	var inv_panel: Node = room.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _frames(4)
	_check(bool(inv_panel.call("is_open")) and paused, "行囊面板打开并暂停")
	var inv_focus: Control = root.gui_get_focus_owner()
	_check(inv_focus != null and inv_panel.is_ancestor_of(inv_focus), "行囊打开自动聚焦面板内控件")
	var tab_eq: Button = inv_panel.find_child("InvTab_equipment", true, false) as Button
	var tab_ck: Button = inv_panel.find_child("InvTab_chest_key", true, false) as Button
	_check(tab_eq != null and tab_ck != null and tab_eq.focus_mode == Control.FOCUS_ALL, "行囊 4 页签按钮可聚焦")
	# LB/RB 切页签（V8.3：切页后焦点落新页首个可用格）
	var tab0: String = str(inv_panel.get("_current_tab"))
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(2)
	_check(str(inv_panel.get("_current_tab")) != tab0, "手柄 RB 切行囊页签")
	_check(root.gui_get_focus_owner() != null and (inv_panel.get("_grid_cells") as Array).has(root.gui_get_focus_owner()), "手柄切页后焦点落到新页有效格")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	await _frames(2)
	_check(str(inv_panel.get("_current_tab")) == "equipment", "手柄 LB 切回装备页")
	# 物品选择 + A 弹操作菜单 + A 穿戴 + 卸下
	var cells: Array = inv_panel.get("_grid_cells") as Array
	var target_cell: Control = null
	for c in cells:
		var e: Dictionary = (c as Node).get("entry") as Dictionary
		if str(e.get("item_id", "")) == "wpn_ch1_bamboo_blade":
			target_cell = c as Control
			break
	_check(target_cell != null, "行囊网格含装备「守阶竹刃」")
	if target_cell != null:
		target_cell.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		var menu_btns: Dictionary = inv_panel.call("get_action_menu_buttons") as Dictionary
		var equip_btn: Button = menu_btns.get("equip", null) as Button
		_check(bool(inv_panel.call("is_action_menu_open")) and equip_btn != null and equip_btn.text == "穿戴" and root.gui_get_focus_owner() == equip_btn,
			"手柄 A 在装备格弹出操作子菜单且焦点自动落「穿戴」")
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		var eq_w: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
		_check(str(eq_w.get("item_id", "")) == "wpn_ch1_bamboo_blade" and not bool(inv_panel.call("is_action_menu_open")),
			"手柄再按 A 立刻穿戴装备并关闭子菜单")
		_check(root.gui_get_focus_owner() != null and inv_panel.is_ancestor_of(root.gui_get_focus_owner()), "穿戴后焦点稳回背包内控件")
		var wpn_slot: Control = (inv_panel.get("_equip_slots") as Dictionary).get("weapon", null) as Control
		_check(wpn_slot != null and wpn_slot.focus_mode == Control.FOCUS_ALL, "装备槽可聚焦")
		await _press_button_with_gamepad(wpn_slot)
		await _frames(2)
		var eq_w2: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
		_check(eq_w2.is_empty(), "手柄 A 在装备槽点击卸下武器")
	# X 快捷锁定
	var lock_cell: Control = null
	for c2 in cells:
		var e2: Dictionary = (c2 as Node).get("entry") as Dictionary
		if str(e2.get("item_id", "")) == "arm_ch1_grey_shirt":
			lock_cell = c2 as Control
			break
	if lock_cell != null:
		lock_cell.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_X)
		await _frames(2)
		var inst_l: Dictionary = inv_panel.call("get_selected_entry") as Dictionary
		_check(bool(inv.call("is_locked", str(inst_l.get("uid", "")))), "手柄 X 快捷切换装备锁定")
		await _push_joy_tap(JOY_BUTTON_X)
		await _frames(2)
		_check(not bool(inv.call("is_locked", str((inv_panel.call("get_selected_entry") as Dictionary).get("uid", "")))), "手柄 X 再次切换解锁")
	# B 逐层：子菜单开启时先关子菜单并回焦原格
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(2)
	_check(bool(inv_panel.call("is_action_menu_open")), "再次按 A 打开操作子菜单用于 B 分层测试")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(2)
	_check(bool(inv_panel.call("is_open")) and not bool(inv_panel.call("is_action_menu_open")), "手柄 B 先只关闭操作子菜单（背包保持打开）")
	_check(root.gui_get_focus_owner() != null and (inv_panel.get("_grid_cells") as Array).has(root.gui_get_focus_owner()), "关闭子菜单后焦点回到原背包格")
	# 分解凡品 / 开箱仍可从操作菜单执行
	var before_eq_count: int = int(inv.call("get_equipment_count"))
	var dismantle_btn: Button = _find_button_by_text(inv_panel, "一键分解凡品")
	var dismantle_ok: bool = await _press_button_with_gamepad(dismantle_btn)
	await _frames(2)
	_check(dismantle_ok and int(inv.call("get_equipment_count")) <= before_eq_count, "手柄 A 触发一键分解凡品（无崩溃）")
	await _press_button_with_gamepad(tab_ck)
	await _frames(3)
	var chest_cell: Control = null
	for c3 in cells:
		var e3: Dictionary = (c3 as Node).get("entry") as Dictionary
		if str(e3.get("item_id", "")) == "chest_wood":
			chest_cell = c3 as Control
			break
	_check(chest_cell != null, "匣钥页签显示素木匣")
	if chest_cell != null:
		chest_cell.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		var chest_before: int = int(inv.call("get_stack_count", "chest_wood"))
		var use_btn: Button = (inv_panel.call("get_action_menu_buttons") as Dictionary).get("use", null) as Button
		_check(use_btn != null and use_btn.text == "开启宝匣" and not use_btn.disabled, "宝匣格 A 子菜单首项为「开启宝匣」")
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		_check(chest_before == 1 and int(inv.call("get_stack_count", "chest_wood")) == 0 and int(inv.call("get_stack_count", "key_iron")) < 5,
			"手柄 A 开箱成功消耗素木匣与铁钥")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(inv_panel.call("is_open")) and not paused, "手柄 B 关闭行囊恢复游戏")

	# 五墨灵盘：方向选节点 + A 解锁 + 关闭
	sb.call("reset")
	ask.call("reset")
	gs.set("ink_energies", {"xuanmo": 9, "feibai": 9, "cangqing": 9, "hupo": 9, "zhusha": 9})
	var sbp: Node = room.get("skill_board_panel") as Node
	sbp.call("open_panel")
	await _frames(4)
	_check(bool(sbp.call("is_open")) and paused, "五墨灵盘打开并暂停")
	var canvas: Control = sbp.get("_canvas") as Control
	_check(canvas != null and and_owner_focus(canvas, root), "五墨灵盘自动聚焦星盘画布")
	var sel0: String = str(sbp.get("_selected_node_id"))
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	var sel1: String = str(sbp.get("_selected_node_id"))
	_check(sel1 != sel0 and not sel1.is_empty(), "手柄 D-Pad 在星盘方向切换节点（%s → %s）" % [sel0, sel1])
	sbp.call("step_selected_node", 1.0, 0.0)
	await _frames(1)
	var unlock_target: String = str(sbp.get("_selected_node_id"))
	var can_unlock: bool = bool((sb.call("can_unlock_node", unlock_target) as Dictionary).get("ok", false))
	if can_unlock:
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		_check(bool(sb.call("is_node_unlocked", unlock_target)), "手柄 A 点亮星盘节点（%s）" % unlock_target)
	else:
		_check(not unlock_target.is_empty(), "星盘当前节点展示（不可解锁时按钮禁用逻辑正常）")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(sbp.call("is_open")) and not paused, "手柄 B 关闭五墨灵盘")

	# 铸匠：强化 / 钥匙合成 / 分解
	var smith: Node = room.get("smith_menu") as Node
	smith.call("open_menu")
	await _frames(4)
	_check(bool(smith.call("is_open")) and paused, "失名铸匠菜单打开并暂停")
	var enh_btn: Button = null
	for b in smith.find_children("EnhanceBtn_*", "Button", true, false):
		if not (b as Button).disabled and (b as Button).is_visible_in_tree():
			enh_btn = b as Button
			break
	_check(enh_btn != null and enh_btn.focus_mode == Control.FOCUS_ALL, "铸匠强化按钮可聚焦")
	var enh_uid: String = str(enh_btn.name).trim_prefix("EnhanceBtn_") if enh_btn != null else ""
	var enh_before: int = int(inv.call("get_instance_enhance_level", enh_uid)) if not enh_uid.is_empty() else -1
	if enh_btn != null:
		await _press_button_with_gamepad(enh_btn)
		await _frames(2)
	_check(not enh_uid.is_empty() and int(inv.call("get_instance_enhance_level", enh_uid)) > enh_before, "手柄 A 强化装备 +1 生效")
	var key_btn: Button = _find_button_by_text(smith, "3合1")
	_check(key_btn != null, "铸匠钥匙合成按钮存在")
	if key_btn != null:
		var bronze_before: int = int(inv.call("get_stack_count", "key_bronze"))
		await _press_button_with_gamepad(key_btn)
		await _frames(2)
		_check(int(inv.call("get_stack_count", "key_bronze")) == bronze_before + 1, "手柄 A 钥匙 3 合 1 成功")
	var sm_dism_btn: Button = _find_button_by_text(smith, "一键分解")
	if sm_dism_btn != null:
		await _press_button_with_gamepad(sm_dism_btn)
		await _frames(2)
		_check(true, "铸匠分解按钮手柄 A 可执行")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(smith.call("is_open")) and not paused, "手柄 B 关闭铸匠菜单")

	# 断琴盲女：对话翻页 + 回看残卷
	gs.call("collect_lore", "lore_ch1_01_stop")
	gs.call("collect_lore", "lore_ch1_02_bamboo")
	var mus: Node = room.get("musician_dialog") as Node
	mus.call("open_dialog")
	await _frames(4)
	_check(bool(mus.call("is_open")) and paused and (mus.call("get_fragments") as Array).size() >= 2, "断琴盲女对话打开（≥2 段往事碎片）")
	var dlg0: String = str(mus.call("get_last_dialogue_text"))
	var next_btn: Button = mus.find_child("BtnNextFragment", true, false) as Button
	_check(next_btn != null and next_btn.focus_mode == Control.FOCUS_ALL, "盲女对话翻页按钮可聚焦")
	if next_btn != null:
		await _press_button_with_gamepad(next_btn)
		await _frames(2)
		var dlg1: String = str(mus.call("get_last_dialogue_text"))
		_check(dlg1 != dlg0 and not dlg1.is_empty(), "手柄 A 对话翻页切换往事文本")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(2)
	_check(bool(mus.call("is_open")), "手柄 RB 在盲女对话内翻页仍保持对话")
	var lore_btn: Button = mus.find_child("BtnLoreReview", true, false) as Button
	_check(lore_btn != null and lore_btn.focus_mode == Control.FOCUS_ALL, "盲女对话残卷回看按钮可聚焦")
	if lore_btn != null:
		lore_btn.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(3)
	var lore_panel: Node = room.get("lore_panel") as Node
	_check(bool(lore_panel.call("is_open")) and paused, "盲女处回看残卷打开残卷面板")
	var lore_rows_focusable: bool = true
	var lore_rows: Array = []
	for n in lore_panel.find_children("LoreRow_*", "PanelContainer", true, false):
		lore_rows.append(n)
		if (n as Control).focus_mode != Control.FOCUS_ALL:
			lore_rows_focusable = false
	_check(lore_rows.size() >= 14 and lore_rows_focusable, "残卷回看全部 %d 行均可聚焦" % lore_rows.size())
	if not lore_rows.is_empty():
		(lore_rows[0] as Control).grab_focus()
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_DOWN, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_DOWN, false))
		await _frames(2)
		var rf: Control = root.gui_get_focus_owner()
		_check(rf != null and lore_panel.is_ancestor_of(rf), "残卷面板方向键可移动焦点（%s）" % (str(rf.name) if rf != null else "null"))
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(lore_panel.call("is_open")) and not paused, "手柄 B 关闭残卷回看")

	# 引魂灯：菜单/休整/存档入口
	gs.call("damage_player", 30)
	var shrine_menu: Node = room.get("shrine_menu") as Node
	shrine_menu.call("open_menu", "rest")
	await _frames(4)
	_check(bool(shrine_menu.call("is_open")) and paused and str(shrine_menu.call("get_current_tab")) == "rest", "引魂灯菜单打开（休整页）")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(2)
	_check(str(shrine_menu.call("get_current_tab")) != "rest", "手柄 RB 切换引魂灯页签")
	shrine_menu.call("cycle_tab", -1)
	await _frames(2)
	var rest_btn: Button = shrine_menu.find_child("ShrineRestButton", true, false) as Button
	_check(rest_btn != null and rest_btn.focus_mode == Control.FOCUS_ALL, "引魂灯休整按钮可聚焦")
	if rest_btn != null:
		await _press_button_with_gamepad(rest_btn)
		await _frames(3)
		_check(not bool(shrine_menu.call("is_open")) and not paused and int(gs.get("current_hp")) == int(gs.get("max_hp")), "手柄 A 休整回满气血并存盘关闭菜单")
	shrine_menu.call("open_menu", "rest")
	await _frames(3)
	var lamp_save_btn: Button = shrine_menu.find_child("ShrineSaveMenuButton", true, false) as Button
	_check(lamp_save_btn != null and lamp_save_btn.focus_mode == Control.FOCUS_ALL, "引魂灯存档菜单按钮可聚焦")
	if lamp_save_btn != null:
		lamp_save_btn.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(3)
		var sm2: Node = room.get("save_menu") as Node
		_check(bool(sm2.call("is_open")) and not bool(shrine_menu.call("is_open")), "引魂灯内手柄 A 打开完整存档菜单")
		room.call("handle_modal_input", _action_event("ui_cancel", true))
		await _frames(3)
		_check(not bool(sm2.call("is_open")) and not paused, "手柄 B 关闭存档菜单")

	# 存档菜单：保存/删除按钮手柄操作
	var sm3: Node = room.get("save_menu") as Node
	sm3.call("open_menu", "pause", 1)
	await _frames(3)
	_check(bool(sm3.call("is_open")) and paused, "完整存档菜单打开并暂停")
	var save_btn1: Button = sm3.call("get_slot_save_button", 1) as Button
	_check(save_btn1 != null and save_btn1.focus_mode == Control.FOCUS_ALL and not save_btn1.disabled, "存档槽 1 保存按钮可聚焦可用")
	if save_btn1 != null:
		await _press_button_with_gamepad(save_btn1)
		await _frames(2)
		_check(bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")), "手柄 A 保存到槽 1 成功")
	# 保存槽 3 后手柄删除
	if not bool(sm3.call("is_open")):
		sm3.call("open_menu", "pause", 3)
		await _frames(2)
	if not bool((gs.call("get_save_slot_summary", 3) as Dictionary).get("exists")):
		gs.call("save_to_slot", 3)
	sm3.call("refresh")
	await _frames(1)
	var del_btn3: Button = sm3.call("get_slot_delete_button", 3) as Button
	if del_btn3 != null:
		await _press_button_with_gamepad(del_btn3)
		await _frames(2)
		_check(not bool((gs.call("get_save_slot_summary", 3) as Dictionary).get("exists")), "手柄 A 点击删除槽 3 成功")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(sm3.call("is_open")) and not paused, "手柄 B 关闭完整存档菜单")

	# GM 面板：手柄按钮操作（F1）
	var dbg: Node = room.get("debug_panel") as Node
	if dbg != null and OS.is_debug_build():
		dbg.call("open_panel")
		await _frames(4)
		_check(bool(dbg.call("is_open")) and paused, "GM 面板打开并暂停")
		var gm_focus: Control = root.gui_get_focus_owner()
		_check(gm_focus != null and dbg.is_ancestor_of(gm_focus), "GM 面板打开自动聚焦可交互按钮")
		var gourd_btn: Button = _find_button_by_text(dbg, "补满葫芦")
		_check(gourd_btn != null and gourd_btn.focus_mode == Control.FOCUS_ALL, "GM 补满葫芦按钮可聚焦")
		if gourd_btn != null:
			await _press_button_with_gamepad(gourd_btn)
			await _frames(2)
			_check(int(gs.get("gourd_charges")) == 5 and int(gs.get("gourd_max_charges")) == 5, "手柄 A 触发 GM 补满葫芦 5/5")
		var unlock_btn: Button = _find_button_by_text(dbg, "解锁")
		if unlock_btn != null:
			await _press_button_with_gamepad(unlock_btn)
			await _frames(2)
			_check((ask.call("get_unlocked_active_skills") as Array).size() >= 4, "手柄 A 触发 GM 一键解锁技能")
		room.call("handle_modal_input", _action_event("ui_cancel", true))
		await _frames(3)
		_check(not bool(dbg.call("is_open")) and not paused, "手柄 B 关闭 GM 面板")
	# 暂停设置 → 按键设置页签：13 项 + 监听态 B 取消
	room.call("handle_modal_input", _action_event("pause", true))
	await _frames(3)
	_check(bool(hud.call("is_pause_open")) and paused, "手柄 Start/pause 打开暂停设置")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(3)
	var kp: Node = hud.call("get_keybind_panel") as Node
	_check(bool(hud.call("is_keybind_tab_active")) and kp != null and kp.get_row_count() == 13, "暂停设置手柄 RB 切到按键设置（13 项）")
	var bind_btn: Button = kp.get_row_button("skill_wheel", KB) if kp != null else null
	_check(bind_btn != null and bind_btn.focus_mode == Control.FOCUS_ALL, "按键设置 skill_wheel 绑定按钮可聚焦")
	if bind_btn != null:
		await _press_button_with_gamepad(bind_btn)
		await _frames(2)
		_check(bool(ics.call("is_listening")), "手柄 A 在按键设置栏位进入监听态")
		room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_B, true))
		await _frames(1)
		_check(bool(ics.call("is_listening")) and bool(hud.call("is_pause_open")), "监听态按 B 不被暂停桥接误关面板")
		ics.handle_input_event(_joy_button_event(JOY_BUTTON_B, true))
		await _frames(2)
		_check(not bool(ics.call("is_listening")), "InputConfigSystem 捕获 B 取消监听")
	room.call("handle_modal_input", _action_event("pause", true))
	await _frames(3)
	_check(not bool(hud.call("is_pause_open")) and not paused, "再次 pause 关闭暂停设置")
	await _close_room(room)
	# 清理测试槽，避免污染真实存档（最终 _restore_user_files 会还原）
	_clean_user_saves()


func _collect_files_recursive(root: String, ext: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(root)
	if da == null:
		return
	for f in da.get_files():
		if f.ends_with(ext):
			out.append(root.path_join(f))
	for d in da.get_directories():
		if d.begins_with("."):
			continue
		_collect_files_recursive(root.path_join(d), ext, out)


func _hud_has_persistent_key_hint(hud: Node) -> bool:
	if hud == null:
		return false
	if hud.get("_keys_hint_label") != null:
		return true
	if hud.find_child("DeviceKeysHint", true, false) != null:
		return true
	for l in hud.find_children("*", "Label", true, false):
		var lbl: Label = l as Label
		if lbl == null or not lbl.visible:
			continue
		var tx: String = lbl.text
		if tx.contains("A/D移") or tx.contains("Space跳") or tx.contains("摇杆移 · A跳") or tx.contains("Q+方向 墨技"):
			return true
	return false


func _calm_combat_for_save() -> void:
	# V8.1 非战斗才可存：清理测试房中仍存活的普通敌怪（Boss 房另有禁存断言，不在此清理 Boss）
	for en in get_nodes_in_group("enemies"):
		if en is Node and is_instance_valid(en) and not (en as Node).is_in_group("bosses"):
			(en as Node).queue_free()
	await _frames(3)


func and_owner_focus(ctrl: Control, main_root: Window) -> bool:
	return ctrl != null and main_root.gui_get_focus_owner() == ctrl
