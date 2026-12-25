extends SceneTree
## 《墨劫》V8.4 体验精修验收（T-030，基线 V8.3.1 main @ ecfaac5）：
## 1) 技能轮盘真·全时停：SceneTree.paused + 多源暂停栈（modal / skill_wheel），time_scale 保持 1.0 无 0.04 残留；
##    世界敌人/弹道/受击白闪/硬直计时器 100% 静止，轮盘内真实扣次喝葫芦/用丹药，四槽映射/输入消费/单键零触发/干净恢复；
## 2) 灯油葫芦回血按难度外置 difficulty.json gourd_heal_ratio（1.0/1.0/0.68/0.52）+ HUD/轮盘/描述文案；
## 3) 已点亮引魂灯永久双向互传（A↔B，出发/目的登记、当前房禁用自传、未点亮严格拒传、持久化）；
## 4) 铸匠强化手柄焦点原地保持（成功/材料不足不跳离开，可连按 A；分页/返回焦点链）；
## 5) 一笔绝墨斩杀严格挂钩实际面板攻击：mob 斩杀 >= 单次平 A 且可斩杀必杀；Boss 随面板成长且高难不秒杀；
## 6) F1 GM「刷新 Boss」Debug 门控：满血/phase1/回韧/白闪0/AI 恢复/门禁正确，不污染正式存档与永久击杀标记；
## 7) Boss 战前自动存档 + 门前附近复活（自动写当前槽、死亡就近复活、战中手动存档仍禁、读档位置还原）；
## 8) 开宝箱战利品展示精简为右上角紧凑 Toast（<=120x90 安全区、1.8s 自动淡出、新开即跳无排队叠层）；
## 9) 保留约束：零 ch2、无多武器攻击模板、13 动作、旧 19 套 + V8.4 = 20 套回归。
## 运行：godot --headless --path . --script res://tests/verify_v8_4_timestop_feel.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const KB: String = "kb_mouse"
const GP: String = "gamepad"
const RARITY_HEX: Dictionary = {
	"common": "8a8f96", "spirit": "38c97a", "rare": "4a9eff", "mystic": "f2b63d", "unique": "ef4b3f",
}

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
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
var lc: Node = null
var _toasts: Array[String] = []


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


func _action_event(action: String, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return e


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
	gs.call("clear_pause_sources")
	await _wait_real(0.12)
	Engine.time_scale = 1.0


func _reset_player_for_wheel(player: Node) -> void:
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_is_attacking", false)
	player.set("_is_dashing", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_iframe_active", false)
	player.set("_jump_buffer_timer", 0.0)
	player.set("_buffered_attack", "")
	player.set("_buffered_attack_timer", 0.0)
	player.set("velocity", Vector2.ZERO)
	player.set("_is_dead", false)
	player.global_position = Vector2(240.0, 230.0)
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	gs.set("current_hp", int(gs.get("max_hp")))
	gs.call("set_boss_fight_active", false)
	gs.call("clear_pause_sources")


func _press_button_with_gamepad(btn: Control) -> bool:
	if btn == null or not is_instance_valid(btn):
		return false
	if btn is BaseButton and (btn as BaseButton).disabled:
		return false
	btn.grab_focus()
	await _frames(1)
	var fired: Array = [false]
	if btn is BaseButton:
		(btn as BaseButton).pressed.connect(func() -> void: fired[0] = true, CONNECT_ONE_SHOT)
		root.push_input(_joy_button_event(JOY_BUTTON_A, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_A, false))
		await _frames(2)
	return bool(fired[0])


func _queued_chain(n: Node) -> bool:
	var cur: Node = n
	while cur != null:
		if cur.is_queued_for_deletion():
			return true
		cur = cur.get_parent()
	return false


func _find_enhance_button(parent: Node, uid: String) -> Button:
	var arr: Array = parent.find_children("EnhanceBtn_%s" % uid, "Button", true, false)
	for c in arr:
		if c is Button and not _queued_chain(c) and c.is_inside_tree():
			return c as Button
	return null


func _spawn_test_mob(parent: Node, cfg: Dictionary) -> Node:
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, float(cfg.get("ground_y", 230.0)))
	parent.add_child(mob)
	if mob is Node2D:
		(mob as Node2D).global_position = Vector2(float(cfg.get("x", 300.0)), float(cfg.get("y", 230.0)))
	await _frames(2)
	return mob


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
	lc = root.get_node("LootChestSystem")
	gs.toast_requested.connect(func(msg: String) -> void: _toasts.append(msg))
	_backup_user_files()
	await _test_1_time_stop()
	await _test_2_gourd_difficulty()
	await _test_3_bidirectional_teleport()
	await _test_4_smith_focus()
	await _test_5_execute_panel()
	await _test_6_debug_refresh_boss()
	await _test_7_boss_autosave_revive()
	await _test_8_chest_toast_compact()
	await _test_9_retention()
	_restore_user_files()
	Engine.time_scale = 1.0
	gs.call("clear_pause_sources")
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	print("TOTAL CHECKS: %d" % _checks)
	if _failures.is_empty():
		print("=== VERIFY_V8_4_TIMESTOP_FEEL ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("FAILURES: %d" % _failures.size())
		for f in _failures:
			printerr("  - ", f)
		quit(1)


# ==================== 1. 技能轮盘真·全时停 ====================
func _test_1_time_stop() -> void:
	print("--- 1. 技能轮盘真·全时停（SceneTree.paused 多源暂停栈 + 世界完全冻结 + 道具 + 干净恢复） ---")
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	ics.call("_apply_all_to_inputmap")
	var room: Node = await _open_room("camp_temple", true, "normal")
	var player: Node = room.get("player") as Node
	var overlay: Node = room.get("skill_wheel_overlay") as Node
	var hud: Node = room.get("hud") as Node
	ask.call("unlock_all_four_ink_arts")
	await _frames(2)

	# 静止世界样本：敌人 + 弹道 + 白闪/硬直计时器
	var mob: Node = await _spawn_test_mob(room, {"id": "v84_freeze_mob", "name": "冻结试靶", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 80, "attack_damage": 1, "x": 360.0, "y": 230.0})
	(mob as Node).set("_alerted", true)
	(mob as Node).set("_flash_timer", 0.45)
	(mob as Node).set("_state_timer", 1.25)
	(mob as Node).set("_poise_immune_timer", 0.8)
	(mob as Node).set("_anim_clock", 2.0)
	var proj: EnemyProjectile = EnemyProjectile.new()
	proj.setup(Vector2(300.0, 200.0), 1, 4, null)
	room.add_child(proj)
	await _frames(1)

	# 单键零直出
	_reset_player_for_wheel(player)
	var cast0: int = int(ask.get("cast_count"))
	for code in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_I, KEY_J, KEY_K, KEY_L]:
		player.call("_unhandled_input", _key_event(code, true))
		player.call("_unhandled_input", _key_event(code, false))
	for btn in [JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A]:
		player.call("_unhandled_input", _joy_button_event(btn, true))
		player.call("_unhandled_input", _joy_button_event(btn, false))
	_check(int(ask.get("cast_count")) == cast0 and not bool(player.call("is_skill_wheel_open")), "V8.4 单键 1-4/IJKL/YXBA 仍零触发技能")

	# 按住 Q 进入真暂停
	_reset_player_for_wheel(player)
	(mob as Node).set("_flash_timer", 0.45)
	(mob as Node).set("_state_timer", 1.25)
	(mob as Node).set("_poise_immune_timer", 0.8)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_time_stop_active")) and bool(gs.call("has_pause_source", "skill_wheel")),
		"按住 Q 进入轮盘时停并压入 skill_wheel 暂停源")
	_check(paused and absf(Engine.time_scale - 0.0) <= 0.001 and bool(gs.call("is_time_frozen")),
		"V9.7 轮盘时停：SceneTree.paused=true 且经唯一 TimeScale 管理器 freeze 写 Engine.time_scale=0.0（%.3f）" % Engine.time_scale)
	_check(not (mob as Node).can_process() and not proj.can_process() and player.can_process(),
		"暂停期间敌人/弹道不可处理（can_process=false），主角/轮盘输入层可处理（ALWAYS）")
	_check(bool(overlay.call("is_wheel_visible")) and bool(overlay.call("has_cold_ink_vignette")) and bool(overlay.call("has_desaturate_shader")),
		"轮盘暗墨晕影 + 去色 shader 保留")
	var mob_pos0: Vector2 = (mob as Node2D).global_position
	var mob_flash0: float = float((mob as Node).get("_flash_timer"))
	var mob_state_t0: float = float((mob as Node).get("_state_timer"))
	var mob_immune0: float = float((mob as Node).get("_poise_immune_timer"))
	var mob_anim0: float = float((mob as Node).get("_anim_clock"))
	var proj_pos0: Vector2 = proj.global_position
	var proj_elapsed0: float = float(proj.get("_elapsed"))
	var player_pos0: Vector2 = (player as Node2D).global_position
	# 等待若干真实帧（process_frame 仍触发）
	await _wait_real(0.28)
	await _frames(3)
	_check((mob as Node2D).global_position.is_equal_approx(mob_pos0) and proj.global_position.is_equal_approx(proj_pos0),
		"时停期间敌人位置与弹道位置完全静止（敌 %s / 弹 %s）" % [str((mob as Node2D).global_position), str(proj.global_position)])
	_check(is_equal_approx(float((mob as Node).get("_flash_timer")), mob_flash0)
		and is_equal_approx(float((mob as Node).get("_state_timer")), mob_state_t0)
		and is_equal_approx(float((mob as Node).get("_poise_immune_timer")), mob_immune0)
		and is_equal_approx(float((mob as Node).get("_anim_clock")), mob_anim0)
		and is_equal_approx(float(proj.get("_elapsed")), proj_elapsed0),
		"受击白闪/硬直/霸体/弹道计时器在轮盘期间 100% 静止")
	_check((player as Node2D).global_position.is_equal_approx(player_pos0) and paused and absf(Engine.time_scale - 0.0) <= 0.001,
		"主角位置静止且暂停/时停状态（paused=true / time_scale=0.0）持续稳定")

	# 时停期间喝葫芦（真实扣次 + 回血 + UI 反馈；normal 难度回满）
	_reset_gourd_state_for_test()
	gs.call("set_player_hp", int(gs.get("max_hp")) - 60)
	var hp_before: int = int(gs.get("current_hp"))
	var charges_before: int = int(gs.get("gourd_charges"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _frames(2)
	_check(int(gs.get("current_hp")) == int(gs.get("max_hp")) and int(gs.get("gourd_charges")) == charges_before - 1 and hp_before < int(gs.get("max_hp")),
		"时停按 LB 饮灯油葫芦：真实扣 1 次且回满气血（%d→%d）" % [hp_before, int(gs.get("current_hp"))])
	_check(bool(player.call("is_skill_wheel_open")) and paused and str(overlay.call("get_feedback_text")).contains("灯油葫芦") and bool(overlay.call("is_feedback_visible")),
		"时停喝葫芦后轮盘/暂停保持且反馈条显示（%s）" % str(overlay.call("get_feedback_text")))
	# 时停期间用快捷丹药（真实扣背包 + 回血）
	inv.call("add_item", "med_blood_pill", 2, true)
	gs.set("quick_consumable_index", 0)
	gs.call("set_player_hp", int(gs.get("max_hp")) - 44)
	var item_hp0: int = int(gs.get("current_hp"))
	var item_cnt0: int = int(inv.call("get_stack_count", "med_blood_pill"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	_check(int(inv.call("get_stack_count", "med_blood_pill")) == item_cnt0 - 1 and int(gs.get("current_hp")) > item_hp0 and bool(player.call("is_skill_wheel_open")) and paused,
		"时停按十字键右服凝血丹：真实扣背包 1 枚并回血（%d→%d）" % [item_hp0, int(gs.get("current_hp"))])

	# 松开 Q 干净恢复：世界继续推进
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	_check(not bool(player.call("is_skill_wheel_open")) and not bool(gs.call("is_time_stop_active")) and not gs.call("has_pause_source", "skill_wheel"),
		"松开 Q 立即清除 skill_wheel 暂停源并关闭轮盘")
	_check(not paused and absf(Engine.time_scale - 1.0) <= 0.02, "退出时停后 SceneTree.paused=false 且 time_scale=1.0（%.3f）" % Engine.time_scale)
	_check((mob as Node).can_process() and proj.can_process(), "退出时停后敌人/弹道恢复可处理（can_process=true）")
	var proj_x1: float = proj.global_position.x
	var flash1: float = float((mob as Node).get("_flash_timer"))
	await _physics(8)
	_check(proj.global_position.x > proj_x1 + 1.0 and float((mob as Node).get("_flash_timer")) < flash1 - 0.01,
		"恢复后弹道继续飞行（%.1f→%.1f）且受击白闪计时恢复推进（%.2f→%.2f）" % [proj_x1, proj.global_position.x, flash1, float((mob as Node).get("_flash_timer"))])
	if is_instance_valid(proj):
		proj.queue_free()
	if is_instance_valid(mob):
		mob.queue_free()
	await _frames(1)

	# 四槽映射 + 输入消费：Q+1/I、2/J、3/K、4/L 与 RT+Y/B/A/X
	var kb_expect: Dictionary = {
		KEY_1: [0, "skill_ink_wave"], KEY_I: [0, "skill_ink_wave"],
		KEY_2: [1, "skill_feibai_dash"], KEY_J: [1, "skill_feibai_dash"],
		KEY_3: [2, "skill_zhenyue_seal"], KEY_K: [2, "skill_zhenyue_seal"],
		KEY_4: [3, "skill_soul_ward"], KEY_L: [3, "skill_soul_ward"],
	}
	for code in kb_expect.keys():
		_reset_player_for_wheel(player)
		player.call("_unhandled_input", _key_event(KEY_Q, true))
		_check(paused and bool(player.call("is_skill_wheel_open")), "Q 打开真暂停轮盘（待测键 %s）" % OS.get_keycode_string(int(code) as Key))
		player.call("_unhandled_input", _key_event(int(code), true))
		var exp: Array = kb_expect[code] as Array
		_check(int(player.get("last_cast_slot")) == int(exp[0]) and str(player.get("last_cast_skill_id")) == str(exp[1]) and not paused,
			"键盘 Q+%s → 槽 %d（%s）并恢复时间" % [OS.get_keycode_string(int(code) as Key), int(exp[0]), str(exp[1])])
		player.call("_unhandled_input", _key_event(int(code), false))
		player.call("_unhandled_input", _key_event(KEY_Q, false))
		_check(float(player.get("_jump_buffer_timer")) <= 0.0 and str(player.get("_buffered_attack")) == "" and not bool(player.get("_is_dashing")),
			"Q+%s 输入被消费不误触跳跃/平A/闪避" % OS.get_keycode_string(int(code) as Key))
		player.call("clear_all_inputs")
	var gp_expect: Dictionary = {
		JOY_BUTTON_Y: [0, "skill_ink_wave"], JOY_BUTTON_B: [1, "skill_feibai_dash"],
		JOY_BUTTON_A: [2, "skill_zhenyue_seal"], JOY_BUTTON_X: [3, "skill_soul_ward"],
	}
	for btn in gp_expect.keys():
		_reset_player_for_wheel(player)
		player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
		_check(paused and bool(player.call("is_skill_wheel_open")), "手柄 RT 打开真暂停轮盘")
		player.call("_unhandled_input", _joy_button_event(int(btn), true))
		player.call("_unhandled_input", _joy_button_event(int(btn), false))
		var expg: Array = gp_expect[btn] as Array
		_check(int(player.get("last_cast_slot")) == int(expg[0]) and str(player.get("last_cast_skill_id")) == str(expg[1]) and not paused,
			"手柄 RT+%s → 槽 %d（%s）并恢复时间" % [str(btn), int(expg[0]), str(expg[1])])
		player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
		_check(float(player.get("_jump_buffer_timer")) <= 0.0 and str(player.get("_buffered_attack")) == "" and not bool(player.get("_is_dashing")),
			"RT+%s 输入被消费不误触跳跃/平A/闪避" % str(btn))
		player.call("clear_all_inputs")
	# 真实 root 输入路由（暂停下仍可路由轮盘）
	_reset_player_for_wheel(player)
	root.push_input(_key_event(KEY_Q, true))
	await _frames(1)
	_check(paused and bool(player.call("is_skill_wheel_open")), "真实输入路由按住 Q 进入 SceneTree.paused 真时停")
	root.push_input(_key_event(KEY_1, true))
	await _frames(1)
	root.push_input(_key_event(KEY_1, false))
	root.push_input(_key_event(KEY_Q, false))
	await _frames(2)
	_check(int(player.get("last_cast_slot")) == 0 and not paused, "真实输入路由 Q+1 释放槽 0 并干净解除暂停")
	player.call("clear_all_inputs")

	# 多源暂停栈：modal 与 skill_wheel 互不覆盖
	_reset_player_for_wheel(player)
	hud.call("toggle_pause")
	_check(paused and bool(gs.call("is_modal_paused")) and bool(hud.call("is_pause_open")), "模态暂停（暂停菜单）压入 modal 源")
	_check(not bool(player.call("open_skill_wheel")), "模态暂停期间拒绝打开技能轮盘")
	hud.call("toggle_pause")
	_check(not paused and not bool(gs.call("is_modal_paused")), "关闭模态恢复游戏树")
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	_check(paused and bool(gs.call("has_pause_source", "skill_wheel")), "轮盘时停压入 skill_wheel 源")
	hud.call("toggle_pause")
	await _frames(2)
	_check(bool(hud.call("is_pause_open")) and bool(gs.call("is_modal_paused")) and not bool(gs.call("has_pause_source", "skill_wheel")) and not bool(player.call("is_skill_wheel_open")) and paused,
		"轮盘中打开暂停菜单：skill_wheel 源被清、modal 源接管且树保持暂停")
	hud.call("toggle_pause")
	await _frames(2)
	_check(not paused and not bool(gs.call("is_modal_paused")) and absf(Engine.time_scale - 1.0) <= 0.02,
		"关闭 modal 后仅当无其它暂停源才恢复游戏树")
	player.call("clear_all_inputs")

	# 受击 / 死亡 / 失焦 / 攻击后摇可开
	_reset_player_for_wheel(player)
	player.set("_is_attacking", true)
	player.set("_hurt_timer", 0.2)
	_check(bool(player.call("open_skill_wheel")) and paused, "攻击后摇/受击硬直中仍可切入真时停轮盘")
	player.call("clear_all_inputs")
	_check(not paused, "clear_all_inputs 关闭轮盘并解除暂停")
	_reset_player_for_wheel(player)
	player.set("_is_blocking", false)
	player.set("_is_dashing", false)
	player.set("_parry_window_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_skill_iframe_active", false)
	player.set("_is_casting_skill", false)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	_check(paused and bool(player.call("is_skill_wheel_open")), "再次进入轮盘时停（待测受击退出）")
	player.call("take_hit", 6, (player as Node2D).global_position.x - 10.0, null, false)
	_check(not bool(player.call("is_skill_wheel_open")) and not paused and not bool(gs.call("is_time_stop_active")),
		"受击立即退出轮盘时停并解除暂停")
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	player.call("clear_all_inputs")
	_reset_player_for_wheel(player)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	gs.call("request_input_reset", "focus_out")
	_check(not bool(player.call("is_skill_wheel_open")) and not paused, "失焦/request_input_reset 干净退出轮盘时停")
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	player.call("clear_all_inputs")
	_reset_player_for_wheel(player)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	gs.call("set_player_hp", 0)
	await _frames(3)
	_check(not bool(player.call("is_skill_wheel_open")) and not paused, "生命归零/死亡触发 GameState 自动清除轮盘暂停源")
	gs.call("set_player_hp", int(gs.get("max_hp")))
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	player.call("clear_all_inputs")
	await _close_room(room)


func _reset_gourd_state_for_test() -> void:
	gs.set("gourd_max_charges", 3)
	gs.call("refill_gourd")


# ==================== 2. 灯油葫芦按难度外置 ====================
func _test_2_gourd_difficulty() -> void:
	print("--- 2. 灯油葫芦回血按难度外置（1.0 / 1.0 / 0.68 / 0.52）+ HUD/轮盘/描述文本 ---")
	_clean_user_saves()
	var expect: Dictionary = {"story": 1.0, "normal": 1.0, "hard": 0.68, "nightmare": 0.52}
	var cfg_ok: bool = true
	for did in expect.keys():
		var def: Dictionary = dl.call("get_difficulty", str(did)) as Dictionary
		if not def.has("gourd_heal_ratio") or not is_equal_approx(float(def.get("gourd_heal_ratio", -1.0)), float(expect[did])):
			cfg_ok = false
	_check(cfg_ok, "difficulty.json 四档 gourd_heal_ratio 外置存在且为 1.0/1.0/0.68/0.52")
	var room: Node = await _open_room("camp_temple", true, "normal")
	var player: Node = room.get("player") as Node
	var overlay: Node = room.get("skill_wheel_overlay") as Node
	var hud: Node = room.get("hud") as Node
	gs.set("gourd_max_charges", 3)
	for did in ["story", "normal", "hard", "nightmare"]:
		gs.call("set_difficulty", did, "title")
		gs.set("difficulty_id", did)
		await _frames(1)
		var ratio: float = float(gs.call("get_gourd_heal_ratio"))
		_check(is_equal_approx(ratio, float(expect[did])) and int(gs.call("get_gourd_heal_percent")) == int(round(float(expect[did]) * 100.0)),
			"%s 难度 get_gourd_heal_ratio=%.2f（%d%%）" % [did, ratio, int(gs.call("get_gourd_heal_percent"))])
		gs.call("refill_gourd")
		gs.call("set_player_hp", 1)
		var mx: int = int(gs.get("max_hp"))
		var charges0: int = int(gs.get("gourd_charges"))
		var healed: int = int(gs.call("use_gourd"))
		var hp_after: int = int(gs.get("current_hp"))
		_check(int(gs.get("gourd_charges")) == charges0 - 1, "%s use_gourd 扣减 1 次葫芦" % did)
		if did == "story" or did == "normal":
			_check(hp_after == mx and healed == mx - 1, "%s 喝葫芦直接回满气血（%d/%d）" % [did, hp_after, mx])
		elif did == "hard":
			var expect_heal: int = int(round(float(mx) * 0.68))
			_check(hp_after == mini(mx, 1 + expect_heal) and healed >= int(round(float(mx) * 0.65)) and healed <= int(round(float(mx) * 0.70)) and hp_after < mx,
				"hard 喝葫芦回复 65%%~70%% 最大气血（+%d / %d）" % [healed, mx])
		else:
			var expect_heal_n: int = int(round(float(mx) * 0.52))
			_check(hp_after == mini(mx, 1 + expect_heal_n) and healed >= int(round(float(mx) * 0.50)) and healed <= int(round(float(mx) * 0.55)) and hp_after < mx,
				"nightmare 喝葫芦回复 50%%~55%% 最大气血（+%d / %d）" % [healed, mx])
		var desc: String = str(gs.call("get_gourd_description"))
		var pct_txt: String = "%d%%" % int(round(float(expect[did]) * 100.0))
		_check(desc.contains("灯油葫芦") and desc.contains(pct_txt), "%s 葫芦道具描述按难度显示比例（%s）" % [did, desc])
		var glabel: Label = hud.get("_gourd_label") as Label
		var gt: String = str(hud.call("get_gourd_tooltip_text"))
		_check(glabel != null and glabel.text == str(int(gs.get("gourd_charges"))) and gt.contains(pct_txt) and gt.contains("葫芦"),
			"%s V9.2 紧凑葫芦方槽显示余量数字 + tooltip 同步难度比例（%s / %s）" % [did, glabel.text if glabel != null else "", gt])
		_reset_player_for_wheel(player)
		player.call("_unhandled_input", _key_event(KEY_Q, true))
		await _frames(1)
		var hint: Dictionary = overlay.call("get_item_hint_texts") as Dictionary
		_check(str(hint.get("gourd", "")).contains("灯油葫芦") and str(hint.get("gourd", "")).contains(pct_txt),
			"%s 轮盘葫芦提示显示当前难度比例（%s）" % [did, str(hint.get("gourd", ""))])
		player.call("_unhandled_input", _key_event(KEY_Q, false))
		player.call("clear_all_inputs")
	# 引魂灯休整文案也同步显示当前难度比例
	gs.call("set_difficulty", "nightmare", "title")
	gs.set("difficulty_id", "nightmare")
	var shrine: Node = room.get("shrine_menu") as Node
	shrine.call("open_menu", "rest")
	await _frames(2)
	var rest_lbl: Label = shrine.get("_rest_info_label") as Label
	_check(rest_lbl != null and rest_lbl.text.contains("灯油葫芦") and rest_lbl.text.contains("52%"),
		"引魂灯休整页葫芦文案随难度显示 52%%")
	shrine.call("close_menu")
	await _frames(1)
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	await _close_room(room)


# ==================== 3. 引魂灯双向互传 ====================
func _test_3_bidirectional_teleport() -> void:
	print("--- 3. 已点亮引魂灯 A↔B 双向互传 + 当前房禁用自传 + 未点亮拒传 + 持久化 ---")
	_clean_user_saves()
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", "camp_temple")
	_check(bool(gs.call("is_teleport_unlocked", "camp_temple")) and not bool(gs.call("is_teleport_unlocked", "ch1_02")),
		"新旅程营地引魂灯已点亮，未到达 ch1_02 保持未解锁")
	_check(bool(gs.call("unlock_teleport", "ch1_02")) and bool(gs.call("is_teleport_unlocked", "ch1_02")),
		"点亮/激活 ch1_02 引魂灯并登记 unlocked_teleport_ids")
	_check(bool(gs.call("request_teleport", "ch1_02")) and str(gs.get("current_room_id")) == "ch1_02",
		"已点亮 A→B：camp_temple → ch1_02 成功")
	var status_b: Dictionary = gs.call("get_teleport_status", "ch1_02") as Dictionary
	_check(not bool(status_b.get("ok")) and bool(status_b.get("is_current")) and str(status_b.get("reason")) == "已在当前灯位",
		"当前所在灯位禁用自传（get_teleport_status 返回 is_current/已在当前灯位）")
	_check(bool(gs.call("request_teleport", "camp_temple")) and str(gs.get("current_room_id")) == "camp_temple",
		"已点亮 B→A：ch1_02 → camp_temple 成功（双向互传）")
	_check(bool(gs.call("is_teleport_unlocked", "camp_temple")) and bool(gs.call("is_teleport_unlocked", "ch1_02")),
		"往返传送后出发/目的两盏灯仍在 unlocked_teleport_ids 中")
	_check(not bool(gs.call("request_teleport", "ch1_01")) and str(gs.get("last_teleport_blocked_reason")) == "灯未点亮"
		and not bool(gs.call("is_teleport_unlocked", "ch1_01")),
		"未点亮/未到达节点严格拒传并提示灯未点亮")
	# 传送 UI：两灯全列、当前房标当前所在并禁用、刚离开节点仍可用
	var menu: Node = (load("res://scenes/ui/ShrineLampMenu.gd") as GDScript).new()
	root.add_child(menu)
	await _frames(2)
	menu.call("open_menu", "teleport")
	await _frames(3)
	var grid: GridContainer = menu.get("_room_grid") as GridContainer
	var btn_camp: Button = null
	var btn_b: Button = null
	var unlit_listed: bool = false
	for c in grid.get_children():
		if c is Button and (c as Button).has_meta("teleport_room_id"):
			var rid: String = str((c as Button).get_meta("teleport_room_id"))
			if rid == "camp_temple":
				btn_camp = c as Button
			elif rid == "ch1_02":
				btn_b = c as Button
			elif rid == "ch1_01" or rid == "ch1_04":
				unlit_listed = true
	_check(btn_camp != null and btn_b != null and not unlit_listed, "传送列表仅列出已点亮节点（不含未点亮灯）")
	_check(btn_camp != null and btn_camp.disabled and btn_camp.text.contains("当前所在"), "当前所在引魂灯标记「当前所在」并禁用自传")
	_check(btn_b != null and not btn_b.disabled and not btn_b.text.contains("当前所在"), "已点亮的另一盏灯（刚离开节点）保持可传送未被过滤或单向锁死")
	menu.call("close_menu")
	await _frames(2)
	menu.queue_free()
	await _frames(1)
	# 持久化：存档→清空→读档后仍可双向
	gs.call("set_current_room", "camp_temple")
	_check(bool(gs.call("save_to_slot", 1)), "双向解锁集合写入当前槽位存档")
	gs.set("unlocked_teleport_ids", {})
	_check(bool(gs.call("load_save_slot", 1)) and bool(gs.call("is_teleport_unlocked", "camp_temple")) and bool(gs.call("is_teleport_unlocked", "ch1_02"))
		and not bool(gs.call("is_teleport_unlocked", "ch1_01")),
		"读档后双向解锁集合完整保留且不凭空解锁未去灯")
	_check(bool(gs.call("request_teleport", "ch1_02")) and bool(gs.call("request_teleport", "camp_temple")),
		"读档后 A↔B 仍可双向互传")
	# 进入带前哨灯台/Boss 灯的房间即登记解锁
	gs.call("start_new_journey")
	gs.call("set_current_room", "pro_04")
	_check(bool(gs.call("is_teleport_unlocked", "pro_04")), "进入带 Boss 前哨灯台的房间即自动登记为已点亮节点")
	gs.set("unlocked_teleport_ids", {})
	gs.call("start_new_journey")


# ==================== 4. 铸匠强化焦点保持 ====================
func _test_4_smith_focus() -> void:
	print("--- 4. 铸匠强化手柄焦点原地保持（成功/材料不足不跳离开，可连按 A） ---")
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	ics.call("_apply_all_to_inputmap")
	ics.call("simulate_device_input", GP)
	var room: Node = await _open_room("camp_temple", true, "normal")
	var smith: Node = room.get("smith_menu") as Node
	inv.call("add_item", "ink_crystal", 40, true)
	inv.call("add_item", "ink_jade_shard", 20, true)
	inv.call("add_item", "abyss_ink_core", 20, true)
	inv.call("add_item", "key_iron", 3, true)
	var uids: Array = inv.call("get_all_equipment_uids") as Array
	var target_uid: String = str(uids[0])
	var enh_before: int = int(inv.call("get_instance_enhance_level", target_uid))
	var crystal_before: int = int(inv.call("get_stack_count", "ink_crystal"))
	smith.call("open_menu")
	await _frames(4)
	_check(bool(smith.call("is_open")) and paused and bool(gs.call("is_modal_paused")), "铸匠菜单打开并压入 modal 暂停源")
	var btn: Button = _find_enhance_button(smith, target_uid)
	_check(btn != null and btn.focus_mode == Control.FOCUS_ALL, "强化按钮 EnhanceBtn_<uid> 存在且可聚焦")
	# 连续按手柄 A 成功强化 2 次：每次焦点留在同一强化按钮
	for step in range(2):
		btn = _find_enhance_button(smith, target_uid)
		var cost: Dictionary = inv.call("get_enhance_cost", target_uid) as Dictionary
		var ok_press: bool = await _press_button_with_gamepad(btn)
		await _frames(2)
		var fo: Control = root.gui_get_focus_owner()
		_check(ok_press and int(inv.call("get_instance_enhance_level", target_uid)) == enh_before + step + 1,
			"手柄 A 强化第 %d 次成功（+%d）" % [step + 1, int(inv.call("get_instance_enhance_level", target_uid))])
		_check(fo == _find_enhance_button(smith, target_uid) and fo != null and str(fo.name) == "EnhanceBtn_%s" % target_uid
			and fo != smith.find_child("SmithCloseButton", true, false),
			"强化成功后焦点原地保持在原强化按钮（%s）未跳去离开" % (str(fo.name) if fo != null else "null"))
	# 材料不足：按 A 失败仍保持焦点在原强化按钮
	for mid in ["ink_crystal", "ink_jade_shard", "abyss_ink_core", "crimson_ink_seal"]:
		var cnt: int = int(inv.call("get_stack_count", mid))
		if cnt > 0:
			inv.call("remove_stack_item", mid, cnt, true)
	await _frames(2)
	btn = _find_enhance_button(smith, target_uid)
	var lvl_before_fail: int = int(inv.call("get_instance_enhance_level", target_uid))
	var fail_press: bool = await _press_button_with_gamepad(btn)
	await _frames(2)
	var fo_fail: Control = root.gui_get_focus_owner()
	_check(fail_press and int(inv.call("get_instance_enhance_level", target_uid)) == lvl_before_fail
		and str(smith.call("get_status_text")).contains("无法强化"),
		"材料不足按 A 强化失败并提示（%s）" % str(smith.call("get_status_text")))
	_check(fo_fail == _find_enhance_button(smith, target_uid) and fo_fail != smith.find_child("SmithCloseButton", true, false),
		"材料不足后焦点仍原地停留原强化按钮（%s）" % (str(fo_fail.name) if fo_fail != null else "null"))
	# 上下方向切换顺滑 + 焦点链
	if uids.size() >= 2:
		var btn2: Button = _find_enhance_button(smith, str(uids[1]))
		var btn1: Button = _find_enhance_button(smith, target_uid)
		btn1.grab_focus()
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_DOWN, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_DOWN, false))
		await _frames(1)
		var fo_down: Control = root.gui_get_focus_owner()
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_UP, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_DPAD_UP, false))
		await _frames(1)
		var fo_up: Control = root.gui_get_focus_owner()
		_check(fo_down == btn2 and fo_up == btn1, "铸匠强化列表方向下/上焦点链顺滑（%s ↔ %s）" % [str(fo_down.name) if fo_down != null else "null", str(fo_up.name) if fo_up != null else "null"])
	# 钥匙合炼按钮刷新后焦点保持在原合炼按钮
	var key_btn: Button = smith.find_child("SmithKeyCraft_key_iron", true, false) as Button
	if key_btn != null:
		var before_bronze: int = int(inv.call("get_stack_count", "key_bronze"))
		await _press_button_with_gamepad(key_btn)
		await _frames(2)
		var fo_key: Control = root.gui_get_focus_owner()
		_check(int(inv.call("get_stack_count", "key_bronze")) == before_bronze + 1,
			"钥匙 3 合 1 手柄 A 合炼成功")
		_check(fo_key == smith.find_child("SmithKeyCraft_key_iron", true, false) and fo_key != smith.find_child("SmithCloseButton", true, false),
			"钥匙合炼刷新后焦点留在原合炼按钮非离开")
	# B 逐层返回：关闭菜单并解除 modal 暂停/释放焦点
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(smith.call("is_open")) and not paused and not bool(gs.call("is_modal_paused")) and root.gui_get_focus_owner() == null,
		"手柄 B 关闭铸匠菜单并解除暂停/释放焦点")
	# 源码层门控与焦点键标识
	var smith_src: String = FileAccess.get_file_as_string("res://scenes/ui/SmithMenu.gd")
	_check(smith_src.contains("_restore_focus_key") and smith_src.contains("_apply_focus_key") and smith_src.contains("EnhanceBtn_"),
		"SmithMenu 强化前记录焦点键并在刷新后 call_deferred 回焦原强化按钮")
	await _close_room(room)
	ics.call("simulate_device_input", KB)


# ==================== 5. 一笔绝墨挂钩实际面板攻击 ====================
func _equip_enhance_3_for_panel_case() -> Dictionary:
	# 每轮从新旅程基线出发：给足墨晶/玉片并把已穿戴武器真实强化至 +3
	inv.call("add_item", "ink_crystal", 60, true)
	inv.call("add_item", "ink_jade_shard", 12, true)
	var uid: String = str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("uid", ""))
	if uid.is_empty():
		return {"ok": false, "level": 0, "uid": ""}
	var all_ok: bool = true
	for _i in range(3):
		var res: Dictionary = inv.call("enhance_instance", uid) as Dictionary
		if not bool(res.get("ok", false)):
			all_ok = false
	var lvl: int = int(inv.call("get_instance_enhance_level", uid))
	gs.call("recalculate_player_stats")
	return {"ok": all_ok and lvl == 3, "level": lvl, "uid": uid}


func _unlock_skill_board_attack_for_panel_case() -> bool:
	gs.call("add_ink_energy", "xuanmo", 20)
	var unlocked: bool = bool(sb.call("unlock_node", "xm_t1_iron_body"))
	gs.call("recalculate_player_stats")
	return unlocked


## 按 case 真正切换装备/强化/灵盘/潜能并重算面板，返回该轮实际配置与 panel_atk
func _setup_execute_panel_case(case_id: String) -> Dictionary:
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("recalculate_player_stats")
	var base_panel: float = float(gs.call("get_panel_attack"))
	var info: Dictionary = {
		"id": case_id, "base_panel": base_panel, "panel": base_panel, "ok": true,
		"enhance_level": 0, "unlocked_node": false,
	}
	match case_id:
		"low":
			# 初始低面板（仅初始凡品武器/防具，无强化无灵盘无潜能）
			pass
		"equip_enhance":
			var eq: Dictionary = _equip_enhance_3_for_panel_case()
			info["enhance_level"] = int(eq.get("level", 0))
			info["ok"] = bool(eq.get("ok", false))
		"skill_board":
			var unlocked: bool = _unlock_skill_board_attack_for_panel_case()
			info["unlocked_node"] = unlocked
			info["ok"] = unlocked
		"mid":
			# 中面板：装备强化 +3 + 灵盘攻击节点 + 少量等级/潜能
			var eq_mid: Dictionary = _equip_enhance_3_for_panel_case()
			var unlocked_mid: bool = _unlock_skill_board_attack_for_panel_case()
			gs.set("level", 6)
			gs.set("potential_stats", {"str": 3, "agi": 0, "vit": 0, "ink": 0})
			gs.call("recalculate_player_stats")
			info["enhance_level"] = int(eq_mid.get("level", 0))
			info["unlocked_node"] = unlocked_mid
			info["ok"] = bool(eq_mid.get("ok", false)) and unlocked_mid
		"high":
			# 高面板：高等级 + 高力量潜能
			gs.set("level", 12)
			gs.set("potential_stats", {"str": 70, "agi": 10, "vit": 10, "ink": 10})
			gs.call("recalculate_player_stats")
	var final_panel: float = float(gs.call("get_panel_attack"))
	info["panel"] = final_panel
	return info


func _test_5_execute_panel() -> void:
	print("--- 5. 一笔绝墨斩杀严格挂钩实际面板攻击（每轮按 case 真切换面板；mob >= 平A/可斩杀必杀；Boss 成长且高难不秒杀） ---")
	_clean_user_saves()
	var cases: Array[Dictionary] = [
		{"id": "low", "name": "低面板初始", "min": 5.0, "max": 20.0},
		{"id": "equip_enhance", "name": "装备强化+3", "min": 8.0, "max": 24.0},
		{"id": "skill_board", "name": "灵盘/词条加成", "min": 10.0, "max": 30.0},
		{"id": "mid", "name": "中面板(强化+灵盘+潜能)", "min": 25.0, "max": 90.0},
		{"id": "high", "name": "高潜能高面板", "min": 240.0, "max": 420.0},
	]
	var panel_by_case: Dictionary = {}
	for c in cases:
		# 每轮真正重设对应面板场景并强制重算，绝不复用上一轮残留状态
		var setup_res: Dictionary = _setup_execute_panel_case(str(c["id"]))
		var panel_atk: float = float(gs.call("get_panel_attack"))
		var base_panel: float = float(setup_res.get("base_panel", 0.0))
		panel_by_case[str(c["id"])] = panel_atk
		_check(bool(setup_res.get("ok", false)) and is_equal_approx(panel_atk, float(setup_res.get("panel", -1.0))),
			"%s 场景切换/重算成功（实际 panel_atk=%.1f，base=%.1f）" % [str(c["name"]), panel_atk, base_panel])
		_check(panel_atk >= float(c["min"]) and panel_atk <= float(c["max"]),
			"%s 真实面板落在预期量级 %.1f~%.1f（实际 %.1f）" % [str(c["name"]), float(c["min"]), float(c["max"]), panel_atk])
		match str(c["id"]):
			"low":
				_check(panel_atk < 20.0 and is_equal_approx(panel_atk, base_panel),
					"低面板确为初始基线（panel=%.1f < 20）" % panel_atk)
			"equip_enhance":
				_check(int(setup_res.get("enhance_level", 0)) == 3 and panel_atk > float(panel_by_case.get("low", 0.0))
					and panel_atk < float(panel_by_case.get("low", 0.0)) * 2.5,
					"装备强化+3 实际提攻且严格高于低面板（%.1f → %.1f，强化 +%d）" % [float(panel_by_case.get("low", 0.0)), panel_atk, int(setup_res.get("enhance_level", 0))])
			"skill_board":
				_check(bool(setup_res.get("unlocked_node", false)) and is_equal_approx(panel_atk, base_panel + 5.0)
					and panel_atk > float(panel_by_case.get("low", 0.0)),
					"灵盘/词条攻击节点 +5 实际生效（%.1f → %.1f）" % [base_panel, panel_atk])
			"mid":
				_check(int(setup_res.get("enhance_level", 0)) == 3 and bool(setup_res.get("unlocked_node", false))
					and panel_atk > float(panel_by_case.get("equip_enhance", 0.0)) + 10.0
					and panel_atk < float(c["max"]),
					"中面板由强化+灵盘+等级/潜能叠加而成（%.1f，> 装备强化 %.1f）" % [panel_atk, float(panel_by_case.get("equip_enhance", 0.0))])
			"high":
				_check(panel_atk > float(c["min"]) and panel_atk > float(panel_by_case.get("mid", 0.0)) * 3.0,
					"高面板显著高于中面板（%.1f vs %.1f，>3x）" % [panel_atk, float(panel_by_case.get("mid", 0.0))])
		var light1: int = int(gs.call("compute_light_attack_damage", "light_1", false))
		var light_ref: int = int(gs.call("get_light_attack_reference_damage"))
		var exec_mob: int = int(gs.call("compute_execute_damage", 1000, false, 1000))
		print("[V84-PANEL] %s id=%s panel_atk=%.1f base=%.1f light1=%d light_ref=%d mob_exec=%d" % [str(c["name"]), str(c["id"]), panel_atk, base_panel, light1, light_ref, exec_mob])
		_check(light1 > 0 and exec_mob >= light1 and exec_mob >= light_ref and exec_mob >= int(round(panel_atk * 2.5)),
			"%s：mob 斩杀 %d ≥ 单次平 A %d / 最强平 A 参考 %d / 2.5×panel(%.1f)" % [str(c["name"]), exec_mob, light1, light_ref, panel_atk])
		# 实际怪物非致死扣血 / 致死判定（xp_reward=10 防止处决击杀升级扰动面板）
		var mob: Node = await _spawn_test_mob(root, {"id": "v84_exec_mob_%s" % str(c["id"]), "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 50, "attack_damage": 1, "xp_reward": 10, "x": 400.0, "y": 230.0})
		(mob as Node).set_physics_process(false)
		(mob as Node).set("_state", 6)
		(mob as Node).set("current_hp", 1000)
		(mob as Node).call("receive_execution", 1)
		var hp_after: int = int((mob as Node).get("current_hp"))
		var dmg_done: int = 1000 - hp_after
		_check(dmg_done >= light_ref or hp_after <= 0, "%s：实际 mob 处决扣血 %d ≥ 平A 参考 %d（剩 %d）" % [str(c["name"]), dmg_done, light_ref, hp_after])
		_check(int((mob as Node).get("last_execute_damage")) >= light_ref and int((mob as Node).get("last_execute_damage")) >= light1,
			"%s：mob 记录 last_execute_damage ≥ 单次平 A" % str(c["name"]))
		# “平 A 能秒而斩杀必杀”
		var hp_light: int = maxi(1, light1)
		var mob2: Node = await _spawn_test_mob(root, {"id": "v84_exec_lightkill_%s" % str(c["id"]), "name": "平A可杀试靶", "tier": "common", "archetype": "melee", "max_hp": hp_light, "max_poise": 50, "attack_damage": 1, "xp_reward": 10, "x": 420.0, "y": 230.0})
		(mob2 as Node).set_physics_process(false)
		(mob2 as Node).set("_state", 6)
		var exec_light: int = int(gs.call("compute_execute_damage", hp_light, false, hp_light))
		(mob2 as Node).call("receive_execution", 1)
		_check(exec_light >= light1 and int((mob2 as Node).get("current_hp")) <= 0,
			"%s：平 A 可秒的小怪（HP=%d）斩杀必杀（exec=%d）" % [str(c["name"]), hp_light, exec_light])
		# 面板 >= 怪物血量时斩杀必 >= 面板并击杀
		var hp_panel: int = maxi(1, int(round(panel_atk)))
		var mob3: Node = await _spawn_test_mob(root, {"id": "v84_exec_panelkill_%s" % str(c["id"]), "name": "面板试靶", "tier": "common", "archetype": "melee", "max_hp": hp_panel, "max_poise": 50, "attack_damage": 1, "xp_reward": 10, "x": 440.0, "y": 230.0})
		(mob3 as Node).set_physics_process(false)
		(mob3 as Node).set("_state", 6)
		var exec_panel: int = int(gs.call("compute_execute_damage", hp_panel, false, hp_panel))
		(mob3 as Node).call("receive_execution", 1)
		_check(exec_panel >= int(panel_atk) and int((mob3 as Node).get("current_hp")) <= 0,
			"%s：panel_atk(%d) ≥ 敌血(%d) 时斩杀 >= panel 且必杀（exec=%d）" % [str(c["name"]), int(panel_atk), hp_panel, exec_panel])
		mob.queue_free()
		mob2.queue_free()
		mob3.queue_free()
		await _frames(1)
	# 防回归：五轮面板必须真正不同，不能全部空转在同一最高面板
	var unique_panels: Dictionary = {}
	for k in panel_by_case.keys():
		unique_panels[snappedf(float(panel_by_case[k]), 0.01)] = true
	var p_low: float = float(panel_by_case.get("low", 0.0))
	var p_mid: float = float(panel_by_case.get("mid", 0.0))
	var p_high: float = float(panel_by_case.get("high", 0.0))
	_check(panel_by_case.size() == 5 and unique_panels.size() == 5 and p_low < 20.0 and p_mid > p_low * 2.0 and p_high > p_mid * 3.0,
		"五轮面板场景真实切换且不空转（low=%.1f / equip=%.1f / skill=%.1f / mid=%.1f / high=%.1f）" % [p_low, float(panel_by_case.get("equip_enhance", 0.0)), float(panel_by_case.get("skill_board", 0.0)), p_mid, p_high])
	# Boss：低面板至少按难度保底百分比；高面板成长明显；四档均不秒杀满血 Boss
	var pct_expect: Dictionary = {"story": 0.5, "normal": 0.15, "hard": 0.11, "nightmare": 0.08}
	var cap_expect: Dictionary = {"story": 0.65, "normal": 0.35, "hard": 0.25, "nightmare": 0.20}
	# 先恢复低面板配置
	gs.call("start_new_journey")
	var low_panel: float = float(gs.call("get_panel_attack"))
	var low_boss_dmg: Dictionary = {}
	for did in ["story", "normal", "hard", "nightmare"]:
		gs.call("set_difficulty", did, "title")
		gs.set("difficulty_id", did)
		gs.call("recalculate_player_stats")
		var boss: Node = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate()
		boss.call("configure", {"id": "v84_exec_boss_low_%s" % did, "name": "试算墨蛟", "max_hp": 10000, "max_poise": 200, "attack_damage": 10, "x": 500, "y": 230})
		root.add_child(boss)
		await _frames(2)
		boss.set_physics_process(false)
		var mx: int = int(boss.get("max_hp"))
		var pct_dmg: int = int(round(float(mx) * float(pct_expect[did])))
		var hp0: int = int(boss.get("current_hp"))
		boss.call("receive_execution", 1)
		var dealt_low: int = hp0 - int(boss.get("current_hp"))
		low_boss_dmg[did] = dealt_low
		_check(abs(dealt_low - pct_dmg) <= 1 and int(boss.get("current_hp")) > 0 and bool(boss.get("was_executed")),
			"低面板 %s Boss 处决按难度保底 %d/%d（实际 %d，不秒杀）" % [did, dealt_low, mx, dealt_low])
		gs.call("set_boss_fight_active", false)
		boss.queue_free()
		await _frames(1)
	# 高面板（模拟高攻击成长）
	gs.call("start_new_journey")
	gs.set("potential_stats", {"str": 70, "agi": 10, "vit": 10, "ink": 10})
	gs.set("level", 12)
	gs.call("recalculate_player_stats")
	var high_panel: float = float(gs.call("get_panel_attack"))
	_check(high_panel > low_panel * 2.0 and high_panel > 115.0, "高面板 %.1f 显著高于低面板 %.1f 且足够触发 Boss 成长" % [high_panel, low_panel])
	for did in ["story", "normal", "hard", "nightmare"]:
		gs.call("set_difficulty", did, "title")
		gs.set("difficulty_id", did)
		gs.call("recalculate_player_stats")
		var boss2: Node = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate()
		boss2.call("configure", {"id": "v84_exec_boss_high_%s" % did, "name": "试算墨蛟", "max_hp": 10000, "max_poise": 200, "attack_damage": 10, "x": 500, "y": 230})
		root.add_child(boss2)
		await _frames(2)
		boss2.set_physics_process(false)
		var mx2: int = int(boss2.get("max_hp"))
		var hp0b: int = int(boss2.get("current_hp"))
		boss2.call("receive_execution", 1)
		var dealt_high: int = hp0b - int(boss2.get("current_hp"))
		var cap2: int = int(floor(float(mx2) * float(cap_expect[did])))
		_check(dealt_high > int(low_boss_dmg.get(did, 0)) and dealt_high <= cap2 + 1,
			"高面板 %s Boss 处决伤害成长（%d → %d，上限 %d）" % [did, int(low_boss_dmg.get(did, 0)), dealt_high, cap2])
		_check(int(boss2.get("current_hp")) > 0 and int(boss2.get("current_hp")) > int(round(float(mx2) * 0.25)),
			"高面板 %s Boss 处决不秒杀/不融化满血 Boss（剩 %d/%d）" % [did, int(boss2.get("current_hp")), mx2])
		gs.call("set_boss_fight_active", false)
		boss2.queue_free()
		await _frames(1)
	# 保留全屏水墨定格 + 朱砂印章 + 掉落激励（真实 Player try_execute_nearby）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	var room: Node = await _open_room("camp_temple", false, "normal")
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	var dummy_cfg: Dictionary = {"id": "v84_exec_cine", "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 300, "max_poise": 30, "attack_damage": 1, "xp_reward": 60, "x": 300.0, "y": 230.0, "guaranteed_drops": ["ink_jade_shard"]}
	var dummy: Node = await _spawn_test_mob(room, dummy_cfg)
	(room.get("_enemy_cfg_by_id") as Dictionary)[str(dummy_cfg["id"])] = dummy_cfg
	(room.get("_enemy_nodes_by_id") as Dictionary)[str(dummy_cfg["id"])] = dummy
	(dummy as Node).connect("defeated", Callable(room, "_on_enemy_defeated"))
	(dummy as Node).set_physics_process(false)
	(dummy as Node).call("take_poise_damage", 999.0)
	(player as Node2D).global_position = (dummy as Node2D).global_position + Vector2(-24.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	_check(exec_ok and bool(dummy.get("was_executed")) and bool(player.get("execution_active")) and int(player.get("execution_beat")) == 1,
		"「一笔绝墨」触发三拍处决演出 Beat1（挂钩面板后行为保留）")
	_check(bool(ov.call("is_execution_active")) or int(ov.call("get_current_beat")) >= 1, "全屏水墨定格 + 朱砂印章 Overlay 启动")
	var loot_ids: Array = room.get("_last_exec_loot_ids") as Array
	_check(loot_ids.has("ink_jade_shard"), "处决保留双倍掉落激励（掉落 %s）" % str(loot_ids))
	for _i in range(70):
		await physics_frame
		if not bool(player.get("execution_active")):
			break
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _close_room(room)


# ==================== 6. F1 GM 刷新 Boss ====================
func _test_6_debug_refresh_boss() -> void:
	print("--- 6. F1 GM「刷新 Boss」Debug 门控（满血/phase1/回韧/白闪0/AI/门禁，不污染正式存档） ---")
	_clean_user_saves()
	var room: Node = await _open_room("ch1_04", true, "normal")
	var room_id: String = "ch1_04"
	var bid: String = "ch1_boss_mojia"
	var debug_panel: Node = room.get("debug_panel") as Node
	_check(debug_panel != null and bool(debug_panel.call("is_open")) == false, "Debug 构建房间挂载 F1 GM 面板")
	_check(bool(debug_panel.call("is_refresh_boss_available")), "GM 面板 refresh Boss helper 在 Debug 构建可用")
	debug_panel.call("open_panel")
	await _frames(3)
	_check(bool(debug_panel.call("is_open")) and paused, "F1 GM 面板打开并进入 modal 暂停")
	var refresh_btn: Button = debug_panel.find_child("DebugRefreshBossButton", true, false) as Button
	_check(refresh_btn != null and refresh_btn.text.contains("刷新 Boss") and refresh_btn.focus_mode == Control.FOCUS_ALL
		and refresh_btn.is_visible_in_tree(),
		"GM 面板新增可见可聚焦「刷新 Boss（测试重置）」按钮")
	var dbg_src: String = FileAccess.get_file_as_string("res://scenes/ui/DebugConsole.gd")
	var room_src: String = FileAccess.get_file_as_string("res://scripts/combat/RoomSceneBase.gd")
	_check(dbg_src.contains("if not OS.is_debug_build():") and room_src.contains("func debug_refresh_boss") and room_src.contains("if not OS.is_debug_build():"),
		"刷新 Boss 受 OS.is_debug_build() 严格门控（发布构建不可用/隐藏）")
	# 污染 Boss 状态（残血/二阶段/空韧/白闪/冻结物理）
	var old_boss: Node = room.get("active_boss") as Node
	_check(old_boss != null and int(old_boss.get("current_hp")) == int(old_boss.get("max_hp")), "Boss 初始满血存活")
	var save_path: String = str(gs.call("get_active_save_path"))
	var save_md5_before: String = FileAccess.get_file_as_string(save_path).md5_text() if FileAccess.file_exists(save_path) else ""
	old_boss.set("current_hp", 37)
	old_boss.set("phase", 2)
	old_boss.set("current_poise", 0.0)
	old_boss.set("_flash_timer", 0.4)
	old_boss.call("_set_flash_amount", 1.0)
	old_boss.set("awake", false)
	old_boss.set_physics_process(false)
	old_boss.set("_state", 1)
	# 真实手柄 A 触发刷新按钮
	var pressed_ok: bool = await _press_button_with_gamepad(refresh_btn)
	await _frames(4)
	var new_boss: Node = room.get("active_boss") as Node
	_check(pressed_ok and new_boss != null and new_boss != old_boss, "手柄 A 点击 GM 刷新 Boss 重新生成活体 Boss 实例")
	_check(int(new_boss.get("current_hp")) == int(new_boss.get("max_hp")) and int(new_boss.get("max_hp")) > 37,
		"刷新后 Boss 满血（%d/%d）" % [int(new_boss.get("current_hp")), int(new_boss.get("max_hp"))])
	_check(int(new_boss.get("phase")) == 1 and int(new_boss.get("_state")) == 0, "刷新后 Boss 回到一阶段初始 AI 状态")
	_check(is_equal_approx(float(new_boss.get("current_poise")), float(new_boss.get("max_poise"))), "刷新后 Boss 韧性回满")
	_check(float(new_boss.call("get_flash_amount")) == 0.0 and float(new_boss.call("get_flash_shader_amount")) <= 0.001,
		"刷新后 Boss 受击白闪清零")
	_check(new_boss.is_physics_processing() and bool(new_boss.get("awake")) and not bool(new_boss.call("is_dead_state")),
		"刷新后 Boss 物理帧/AI 恢复且可直接再战")
	_check(bool(gs.call("is_boss_fight_active")) and bool(room.call("is_debug_boss_test_active"))
		and room.get("_boss_barrier_node") != null and bool(new_boss.get("debug_test_reset")),
		"刷新后劫战状态/门禁栏栅重建且标记为测试重置 Boss")
	_check(not bool(gs.call("is_permanent_enemy_defeated", bid)), "刷新测试不写入永久击杀标记")
	# 击倒测试 Boss：不污染正式存档与永久击杀标记
	new_boss.call("take_hit", 9999999, Vector2(10.0, 0.0), true, 1)
	await _frames(5)
	var save_md5_mid: String = FileAccess.get_file_as_string(save_path).md5_text() if FileAccess.file_exists(save_path) else ""
	_check(not bool(gs.call("is_permanent_enemy_defeated", bid)) and save_md5_mid == save_md5_before and not bool(gs.call("is_boss_fight_active")),
		"测试重置 Boss 被击倒后不写永久 boss_killed、不改写正式存档")
	# 关闭面板；模拟“此前已被击杀”（读档后永久击杀存在，不再自然生成）仍可刷新临时拉起
	debug_panel.call("close_panel")
	await _frames(2)
	_check(not paused, "关闭 GM 面板恢复游戏树")
	await _close_room(room)
	(gs.get("defeated_permanent_enemies") as Dictionary)[bid] = true
	gs.call("save_game", "", true)
	gs.set_current_room(room_id)
	var room2: Node = await _open_room(room_id, false, "normal")
	_check(room2.get("active_boss") == null, "永久击杀标记存在时进入 Boss 房不再自然生成 Boss")
	var save_md5_before2: String = FileAccess.get_file_as_string(save_path).md5_text() if FileAccess.file_exists(save_path) else ""
	var dbg2: Node = room2.get("debug_panel") as Node
	dbg2.call("open_panel")
	await _frames(3)
	var refresh_ok: bool = bool(dbg2.call("refresh_current_boss"))
	await _frames(4)
	var revived: Node = room2.get("active_boss") as Node
	_check(refresh_ok and revived != null and int(revived.get("current_hp")) == int(revived.get("max_hp")) and bool(revived.get("awake")),
		"此前已击杀 Boss 仍可被 GM 刷新临时拉起为满血活体")
	_check(bool(gs.call("is_permanent_enemy_defeated", bid)), "刷新已击杀 Boss 后永久击杀标记保持不被篡改")
	var save_md5_after2: String = FileAccess.get_file_as_string(save_path).md5_text() if FileAccess.file_exists(save_path) else ""
	_check(save_md5_after2 == save_md5_before2, "刷新操作本身不写正式存档")
	# 刷新后读档：永久击杀仍生效（无污染）
	dbg2.call("close_panel")
	await _frames(2)
	await _close_room(room2)
	_check(bool(gs.call("load_save_slot", gs.get("active_save_slot"))), "GM 测试后可正常读档")
	_check(bool(gs.call("is_permanent_enemy_defeated", bid)), "读档后 Boss 永久击杀状态合理保持")
	gs.set("defeated_permanent_enemies", {})
	gs.call("set_boss_fight_active", false)


# ==================== 7. Boss 战前自动存档与附近复活 ====================
func _test_7_boss_autosave_revive() -> void:
	print("--- 7. Boss 战前自动存档 + 门前附近复活（自动写当前槽/死亡就近/战中禁存/读档还原） ---")
	_clean_user_saves()
	_tobacks_clear()
	var room: Node = await _open_room("ch1_04", true, "normal")
	var lamp: Node = room.get("boss_checkpoint_lamp") as Node
	var boss: Node = room.get("active_boss") as Node
	var player: Node = room.get("player") as Node
	_check(lamp != null and boss != null, "ch1_04 Boss 房前哨灯台与 Boss 就绪")
	var info: Dictionary = gs.get("last_auto_save_info") as Dictionary
	var safe_pos: Vector2 = info.get("position", Vector2.ZERO) as Vector2
	var lamp_pos: Vector2 = (lamp as Node2D).global_position
	_check(bool(info.get("ok", false)) and str(info.get("room_id", "")) == "ch1_04" and str(info.get("boss_id", "")) == "ch1_boss_mojia",
		"进入 Boss 房自动触发 Boss 战前自动存档（记录当前房间/Boss id）")
	_check(str(gs.get("boss_checkpoint_room_id")) == "ch1_04" and safe_pos.distance_to(lamp_pos) <= 160.0,
		"自动存档记录 Boss 门前安全坐标且距存档灯台 <=160px（%.1fpx）" % safe_pos.distance_to(lamp_pos))
	var summary: Dictionary = gs.call("get_save_slot_summary", gs.get("active_save_slot")) as Dictionary
	_check(bool(summary.get("exists", false)) and str(summary.get("room_id", "")) == "ch1_04",
		"自动存档写入当前槽位摘要含当前 Boss 房间（%s）" % str(summary.get("room_id", "")))
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(gs.call("get_active_save_path")))) as Dictionary
	var saved_pos: Vector2 = Vector2(float(raw.get("player_pos_x", 0.0)), float(raw.get("player_pos_y", 0.0)))
	_check(str(raw.get("boss_checkpoint_room_id", "")) == "ch1_04"
		and Vector2(float(raw.get("boss_checkpoint_pos_x", 0.0)), float(raw.get("boss_checkpoint_pos_y", 0.0))).distance_to(lamp_pos) <= 160.0
		and saved_pos.distance_to(lamp_pos) <= 160.0
		and int(raw.get("current_hp", 0)) > 0 and int(raw.get("level", 0)) >= 1,
		"自动存档 payload 完整记录房间/门前复活坐标/玩家状态与坐标")
	# 触发 Boss 战 → 手动存档严格拒绝并提示
	room.call("engage_boss")
	await _frames(3)
	_check(bool(gs.call("is_boss_fight_active")) and bool(boss.get("awake")), "踏入战区/Boss 唤醒进入 Boss 战状态")
	var last_saved_before: int = int((gs.call("get_save_slot_summary", gs.get("active_save_slot")) as Dictionary).get("last_saved_at", 0))
	_tobacks_clear()
	var manual_ok: bool = bool(gs.call("save_game"))
	_check(not manual_ok and str(gs.get("last_save_blocked_reason")) == "劫战未歇，不可落灯" and _toasts.has("劫战未歇，不可落灯"),
		"Boss 战进行中手动 save_game 仍严格拒绝并提示「劫战未歇，不可落灯」")
	_check(not bool(gs.call("save_to_slot", gs.get("active_save_slot")))
		and int((gs.call("get_save_slot_summary", gs.get("active_save_slot")) as Dictionary).get("last_saved_at", 0)) == last_saved_before,
		"Boss 战中手动存档拒绝且不改写战前自动存档")
	# Boss 战阵亡 → 复位到同一 Boss 房门前安全点（非旧营地）
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "ch1_04" and str(gs.get("current_chapter_id")) == "ch1",
		"Boss 战阵亡后复活房保持当前 Boss 房 ch1_04（非旧引魂灯营地）")
	_check(bool(gs.get("has_pending_restore_pos")) and (gs.get("pending_restore_pos") as Vector2).distance_to(lamp_pos) <= 160.0,
		"Boss 战阵亡后复活坐标位于 Boss 门前安全点（距存档灯 <=160px）")
	_check(not bool(gs.call("is_boss_fight_active")) and int(gs.get("current_hp")) == int(gs.get("max_hp")),
		"阵亡后解除劫战状态并回满气血")
	var raw_after_death: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(gs.call("get_active_save_path")))) as Dictionary
	var death_saved_pos: Vector2 = Vector2(float(raw_after_death.get("player_pos_x", 0.0)), float(raw_after_death.get("player_pos_y", 0.0)))
	_check(death_saved_pos.distance_to(lamp_pos) <= 160.0, "阵亡复活存档写入门前安全坐标（%.1fpx）" % death_saved_pos.distance_to(lamp_pos))
	# 读档后位置/房间还原
	_check(bool(gs.call("load_save_slot", gs.get("active_save_slot"))) and str(gs.get("current_room_id")) == "ch1_04"
		and (gs.get("pending_restore_pos") as Vector2).distance_to(lamp_pos) <= 160.0,
		"读档还原 Boss 房门前安全坐标与房间")
	await _close_room(room)
	var room2: Node = await _open_room("ch1_04", false, "normal")
	var player2: Node = room2.get("player") as Node
	var lamp2: Node = room2.get("boss_checkpoint_lamp") as Node
	var dist2: float = (player2 as Node2D).global_position.distance_to((lamp2 as Node2D).global_position)
	_check(dist2 <= 160.0, "重新进入 Boss 房后主角就近复活于门前灯台（%.1fpx <= 160px）" % dist2)
	await _close_room(room2)
	# 序章 Boss 房阵亡就近复活（序章规则兼容，不回 camp_temple）
	var room_p4: Node = await _open_room("pro_04", true, "normal")
	var lamp_p4: Node = room_p4.get("boss_checkpoint_lamp") as Node
	var lamp_p4_pos: Vector2 = (lamp_p4 as Node2D).global_position
	room_p4.call("engage_boss")
	await _frames(2)
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "pro_04" and str(gs.get("current_chapter_id")) == "ch0_prologue"
		and (gs.get("pending_restore_pos") as Vector2).distance_to(lamp_p4_pos) <= 160.0,
		"序章 Boss 房阵亡同样就近复活于 pro_04 门前灯台（不回 camp_temple）")
	await _close_room(room_p4)


func _tobacks_clear() -> void:
	_toasts.clear()


# ==================== 8. 开宝箱战利品展示精简 ====================
func _test_8_chest_toast_compact() -> void:
	print("--- 8. 开宝箱战利品展示精简 Toast（角落安全区/1.8s/新开即跳/保留图标亮边/A/空格/点击） ---")
	_clean_user_saves()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", GP)
	var room: Node = await _open_room("camp_temple", true, "normal")
	var popup: Node = room.get("chest_reward_popup") as Node
	_check(popup != null, "RoomSceneBase 挂载精简后 ChestRewardPopup")
	var default_sec: float = float(popup.call("get_default_auto_dismiss_sec"))
	_check(default_sec >= 1.6 and default_sec <= 2.0 and is_equal_approx(float(popup.call("get_auto_dismiss_seconds")), default_sec),
		"自动淡出时长压短至 1.6~2.0s（默认 %.2fs）" % default_sec)
	var payload_a: Dictionary = {
		"title": "素木匣 · 战利品", "chest_rarity": "common", "bonus_energy": 1, "bonus_branch_name": "玄墨",
		"items": [
			{"item_id": "wpn_ch1_nameless_sword", "name": "无名铁剑", "icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png", "rarity": "common", "quantity": 1},
			{"item_id": "ink_crystal", "name": "残墨晶", "icon_path": "", "rarity": "spirit", "quantity": 2},
		],
	}
	popup.call("show_rewards", payload_a)
	await _frames(3)
	var rect: Rect2 = popup.call("get_panel_rect") as Rect2
	var center_safe: Rect2 = Rect2(140.0, 60.0, 200.0, 150.0)
	_check(bool(popup.call("is_popup_visible")) and str(popup.call("get_title_text")) == "素木匣 · 战利品",
		"精简战利品 Toast 显示且保留宝箱标题")
	var hud_r: Node = room.get("hud") as Node
	var mm_rect: Rect2 = Rect2()
	if hud_r != null and hud_r.call("get_minimap") != null:
		mm_rect = (hud_r.call("get_minimap") as Node).call("get_minimap_rect") as Rect2
	var dock_rect: Rect2 = hud_r.call("get_status_dock_rect") as Rect2 if hud_r != null else Rect2()
	_check(rect.size.x <= 240.0 and rect.size.y <= 140.0 and rect.position.x <= 140.0 and rect.position.y >= 50.0 and not rect.intersects(dock_rect) and not rect.intersects(mm_rect),
		"V9.2 Toast 尺寸紧凑（%.0f×%.0f）移至左上状态坞下方安全位且不压小地图（%s）" % [rect.size.x, rect.size.y, str(rect.position)])
	_check(not rect.intersects(center_safe) and Rect2(0.0, 0.0, 480.0, 270.0).encloses(rect),
		"Toast 不遮挡画面中央战斗区且完整位于 480×270 视口内")
	var cards: Array = popup.call("get_item_cards") as Array
	var texts: Array = popup.call("get_item_card_texts") as Array
	var cards_ok: bool = cards.size() == 2
	for i in range(cards.size()):
		var card: PanelContainer = cards[i] as PanelContainer
		var flat: StyleBoxFlat = card.get_theme_stylebox("panel") as StyleBoxFlat
		var it: Dictionary = (payload_a["items"] as Array)[i] as Dictionary
		var expect_col: Color = Color("#" + str(RARITY_HEX[str(it["rarity"])]))
		var icon: TextureRect = card.find_child("RewardIcon", true, false) as TextureRect
		if flat == null or flat.border_width_left < 2 or not flat.border_color.is_equal_approx(expect_col):
			cards_ok = false
		if icon == null or icon.texture == null:
			cards_ok = false
		if not str(texts[i]).contains(str(it["name"])) or not str(texts[i]).contains("×%d" % int(it["quantity"])):
			cards_ok = false
	_check(cards_ok, "Toast 保留物品图标 / 5 阶稀有度亮边 / 中文名 ×数量")
	_check((popup.get("_panel") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE and (popup.get("_root") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Toast 不阻塞鼠标/操作输入（mouse_filter=IGNORE）")
	# 连续开第二箱：立刻替换第一条，无排队/无叠层，旧 tween 取消，时间不累加
	popup.call("set_auto_dismiss_seconds", 0.8)
	popup.call("dismiss")
	popup.call("show_rewards", payload_a)
	await _frames(2)
	var sc0: int = int(popup.call("get_show_count"))
	var rp0: int = int(popup.call("get_replace_count"))
	var kill0: int = int(popup.call("get_tween_kill_count"))
	await _wait_real(0.35)
	var payload_b: Dictionary = {
		"title": "朱砂匣 · 战利品", "chest_rarity": "unique", "bonus_energy": 2, "bonus_branch_name": "朱砂",
		"items": [
			{"item_id": "wpn_ch1_bridge_remnant", "name": "断桥 · 残锋", "icon_path": "res://assets/sprites/ui/icons/gear/icon_bridge_remnant.png", "rarity": "unique", "quantity": 1},
			{"item_id": "ink_jade_shard", "name": "残墨玉片", "icon_path": "", "rarity": "rare", "quantity": 1},
		],
	}
	lc.emit_signal("chest_reward_show_requested", payload_b)
	await _frames(2)
	_check(int(popup.call("get_show_count")) == sc0 + 1 and int(popup.call("get_replace_count")) == rp0 + 1 and int(popup.call("get_tween_kill_count")) > kill0,
		"连续开箱第二次立即替换第一次展示（同一实例、旧 tween 被 kill、无排队）")
	_check(str(popup.call("get_title_text")) == "朱砂匣 · 战利品" and bool(popup.call("is_unique_breath_active")),
		"当前展示内容为第二箱（朱砂匣/unique 赤红呼吸光保留）")
	var texts_b: Array = popup.call("get_item_card_texts") as Array
	var cards_b: Array = popup.call("get_item_cards") as Array
	_check(cards_b.size() == 2 and str(texts_b[0]).contains("断桥 · 残锋") and not str(texts_b[0]).contains("无名铁剑"),
		"当前卡片列表为第二箱物品且不残留第一箱卡片/无第二实例")
	var cards_nodes: Array = popup.find_children("ChestRewardCard", "PanelContainer", true, false) as Array
	_check(cards_nodes.size() == 1, "全局仅单一展示槽/单实例（无叠层遮挡）")
	# 替换后重新计时：0.35s 后再次开箱，再过 0.6s 仍可见（若旧 tween 未取消会在 0.8s 时淡出）
	await _wait_real(0.6)
	_check(bool(popup.call("is_popup_visible")) and float(popup.call("get_visible_alpha")) > 0.5,
		"第二次展示重置计时不累加旧队列（0.95s 时仍显示在 0.8s+淡出窗口内未误关）")
	await _wait_real(0.5)
	_check(not bool(popup.call("is_popup_visible")), "重置后的展示 0.8s 后自动淡出关闭")
	# A / 空格 / 点击秒关
	popup.call("show_rewards", payload_a)
	await _frames(2)
	var dis0: int = int(popup.call("get_dismissed_by_input_count"))
	root.push_input(_joy_button_event(JOY_BUTTON_A, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_A, false))
	await _frames(2)
	_check(not bool(popup.call("is_popup_visible")) and int(popup.call("get_dismissed_by_input_count")) == dis0 + 1,
		"紧凑 Toast 保留手柄 A 秒关")
	popup.call("show_rewards", payload_a)
	await _frames(2)
	root.push_input(_key_event(KEY_SPACE, true))
	await _frames(1)
	root.push_input(_key_event(KEY_SPACE, false))
	await _frames(2)
	_check(not bool(popup.call("is_popup_visible")), "紧凑 Toast 保留空格秒关")
	popup.call("show_rewards", payload_a)
	await _frames(2)
	var mb: InputEventMouseButton = InputEventMouseButton.new()
	mb.device = 0
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = Vector2(240.0, 135.0)
	mb.global_position = Vector2(240.0, 135.0)
	root.push_input(mb)
	await _frames(2)
	_check(not bool(popup.call("is_popup_visible")), "紧凑 Toast 保留鼠标左键秒关")
	# 背包暂停打开时开箱：Toast 不阻塞背包（背包仍打开、不抢 A）
	var panel: Node = room.get("inventory_panel") as Node
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 1, true)
	panel.call("open_panel")
	await _frames(3)
	var inv_open_res: Dictionary = lc.call("open_chest", "chest_wood", "ch1") as Dictionary
	await _frames(2)
	_check(bool(panel.call("is_open")) and paused and bool(popup.call("is_popup_visible")) and bool(inv_open_res.get("ok", false)),
		"背包暂停中开箱：紧凑 Toast 正常展示且不阻塞/不关闭背包")
	panel.call("close_panel", true)
	await _frames(2)
	popup.call("dismiss")
	popup.call("set_auto_dismiss_seconds", default_sec)
	await _close_room(room)
	ics.call("simulate_device_input", KB)


# ==================== 9. 保留约束 ====================
func _test_9_retention() -> void:
	print("--- 9. 保留约束：零 ch2 / 无多武器攻击模板 / 13 动作 / 20 套回归 / 无 0.04 轮盘残留 ---")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r in rooms:
		if str((r as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	_check(rooms.size() == 18 and ch2_rooms == 0, "rooms.json 为 18 图且零 ch2 新内容（ch1_04 封印门占位保留）")
	var items: Array = dl.call("get_all_items") as Array
	var ch2_items: int = 0
	for it in items:
		if str((it as Dictionary).get("id", "")).begins_with("ch2_") or str((it as Dictionary).get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check(ch2_items == 0, "items.json 零 ch2 内容")
	var skills_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json")) as Dictionary
	var attacks: Dictionary = skills_doc.get("attacks", {}) as Dictionary
	var multi_weapon_tpl: bool = false
	for aid in attacks.keys():
		var sid: String = str(aid)
		if sid.contains("_sword") or sid.contains("_spear") or sid.contains("_blade_") or sid.begins_with("weapon_"):
			multi_weapon_tpl = true
	_check(attacks.size() == 7 and not multi_weapon_tpl and attacks.has("light_1") and attacks.has("plunge"),
		"skills.json 保持 7 个基础动作模板（无多武器攻击模板新增）")
	var ics_actions: Array = ics.call("get_action_ids") as Array
	_check(ics_actions.size() == 13 and not InputMap.has_action("heavy_attack")
		and str(ics.call("get_binding_display", "execute", GP)) == "Y" and str(ics.call("get_binding_display", "skill_wheel", KB)) == "Q",
		"13 动作无重击 + V8.3.1 execute=V/Y + skill_wheel=Q/RT 保留")
	var tests_dir: DirAccess = DirAccess.open("res://tests")
	var verify_count: int = 0
	if tests_dir != null:
		tests_dir.list_dir_begin()
		var fn: String = tests_dir.get_next()
		while not fn.is_empty():
			if fn.begins_with("verify") and fn.ends_with(".gd"):
				verify_count += 1
			fn = tests_dir.get_next()
		tests_dir.list_dir_end()
	_check(verify_count >= 20 and FileAccess.file_exists("res://tests/verify_v8_4_timestop_feel.gd"),
		"回归测试套件 >= 20 套（旧 19 套 + verify_v8_4_timestop_feel.gd，实际 %d）" % verify_count)
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(gs_src.contains("_pause_sources") and gs_src.contains("func push_pause_source") and gs_src.contains("func pop_pause_source")
		and gs_src.contains("func auto_save_pre_boss") and gs_src.contains("func compute_execute_damage")
		and gs_src.contains("gourd_heal_ratio") and not gs_src.contains("float(max_hp) * 0.38"),
		"GameState 暂停源栈 / auto_save_pre_boss / compute_execute_damage / gourd_heal_ratio 外置落地且旧 0.38 硬编码移除")
