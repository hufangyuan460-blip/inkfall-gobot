extends SceneTree
## 《墨劫》V8.3.1 小热修验收：手柄默认处决（一笔绝墨）键 RB → Y
## 1) 默认映射：execute = 键鼠 V / 手柄 Y（13 动作其余不变），glyph `[Y]` / `[V]`、HUD 提示 `Y绝墨` 无 `RB绝墨`、按键设置双列显示 V / Y；
## 2) 旧键位存档迁移（BINDINGS_VERSION 2→3）：旧默认 execute=RB 自动迁 Y；自定义 execute（非 RB）保留；其它自定义/按键冲突/旧动作忽略/损坏回退/恢复默认正常；
## 3) 上下文消费：未按 RT 时 RB 不再处决、Y 触发处决；按住 RT 时 Y 仅释放上槽墨技（不处决/不误触其他动作），轮盘空/冷却失败不吞 Y，松开 RT 后 Y 恢复处决。
## 运行：godot --headless --path . --script res://tests/verify_v8_3_1_execute_y.gd

const BINDINGS_PATH: String = "user://inkfall_input_bindings.json"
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
var dl: Node = null
var gs: Node = null
var ics: Node = null
var ask: Node = null
var st: Node = null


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


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if int(k.physical_keycode) == keycode or int(k.keycode) == keycode:
				return true
	return false


func _write_text(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()


func _binding_uses_joy_button(device: String, button_index: int, exclude_action: String = "") -> String:
	for aid in ics.call("get_action_ids") as Array:
		var a: String = str(aid)
		if not exclude_action.is_empty() and a == exclude_action:
			continue
		var b: Dictionary = ics.call("get_binding", a, device) as Dictionary
		if str(b.get("type", "")) == "joy_button" and int(b.get("button", -1)) == button_index:
			return a
	return ""


func _spawn_dummy(room: Node, cfg: Dictionary) -> Node:
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.set_physics_process(false)
	mob.global_position = Vector2(float(cfg.get("x", 205.0)), 230.0)
	return mob


func _run_all() -> void:
	await process_frame
	_backup_user_files()
	_clean_user_saves()
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	ics = root.get_node("InputConfigSystem")
	ask = root.get_node("ActiveSkillSystem")
	st = root.get_node("StoryToast")
	ics.call("reset_defaults")
	await _test_1_defaults_and_ui()
	await _test_2_migration()
	await _test_3_context_input()
	ics.call("reset_defaults")
	_clean_user_saves()
	_restore_user_files()
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.call("set_skill_wheel_active", false)
	if _failures.is_empty():
		print("=== VERIFY_V8_3_1_EXECUTE_Y ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


# ==================== 1. 默认映射 / 文案 / 字形 / 按键面板 ====================
func _test_1_defaults_and_ui() -> void:
	print("--- 1. 默认映射：execute = V / Y，其余 12 动作不变；glyph [Y]；HUD/按键设置无 RB 处决残留 ---")
	ics.call("load_bindings")
	ics.call("reset_defaults")
	ics.call("_apply_all_to_inputmap")
	_check((ics.call("get_action_ids") as Array).size() == 13, "13 动作保持（默认映射更新不增删动作）")
	var expect_gp: Dictionary = {
		"move_left": {"type": "joy_axis", "axis": 0, "value": -1.0},
		"move_right": {"type": "joy_axis", "axis": 0, "value": 1.0},
		"jump": {"type": "joy_button", "button": JOY_BUTTON_A},
		"dash": {"type": "joy_button", "button": JOY_BUTTON_B},
		"light_attack": {"type": "joy_button", "button": JOY_BUTTON_X},
		"parry": {"type": "joy_axis", "axis": 4, "value": 1.0},
		"skill_wheel": {"type": "joy_axis", "axis": 5, "value": 1.0},
		"execute": {"type": "joy_button", "button": JOY_BUTTON_Y},
		"interact": {"type": "joy_button", "button": JOY_BUTTON_DPAD_UP},
		"use_gourd": {"type": "joy_button", "button": JOY_BUTTON_DPAD_DOWN},
		"open_inventory": {"type": "joy_button", "button": JOY_BUTTON_BACK},
		"open_skill_board": {"type": "joy_button", "button": JOY_BUTTON_MISC1},
		"pause": {"type": "joy_button", "button": JOY_BUTTON_START},
	}
	var gp_ok: bool = true
	for aid in expect_gp.keys():
		var got: Dictionary = ics.call("get_binding", str(aid), GP) as Dictionary
		var exp: Dictionary = expect_gp[aid] as Dictionary
		if str(got.get("type", "")) != str(exp.get("type", "")):
			gp_ok = false
			continue
		match str(exp.get("type", "")):
			"joy_button":
				if int(got.get("button", -1)) != int(exp.get("button", -2)):
					gp_ok = false
			"joy_axis":
				if int(got.get("axis", -1)) != int(exp.get("axis", -2)) or signf(float(got.get("value", 0.0))) != signf(float(exp.get("value", 1.0))):
					gp_ok = false
	_check(gp_ok, "手柄默认 13 项：execute=Y（其余 12 项 A/B/X/LT/RT/D-Up/D-Down/Back/Share/Start/左右摇杆全部不变）")
	_check(_action_has_key("execute", KEY_V) and _action_has_joy_button("execute", JOY_BUTTON_Y)
		and not _action_has_joy_button("execute", JOY_BUTTON_RIGHT_SHOULDER),
		"InputMap 默认 execute = 键鼠 V + 手柄 Y（不再绑定 RB）")
	_check(_action_has_joy_axis_value("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0)
		and _action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0)
		and _action_has_key("skill_wheel", KEY_Q) and _action_has_key("parry", KEY_F),
		"skill_wheel=Q/RT 与 parry=F/LT 默认保持不变")
	_check(_binding_uses_joy_button(GP, JOY_BUTTON_RIGHT_SHOULDER).is_empty(),
		"手柄 RB 默认不再占用任何动作（仅保留模态/页签 LB/RB 语义）")
	ics.call("simulate_device_input", GP)
	_check(str(ics.call("get_binding_display", "execute", GP)) == "Y"
		and str(ics.call("get_action_glyph", "execute")) == "[Y]"
		and str(ics.call("get_action_glyph_for_device", "execute", GP)) == "[Y]",
		"手柄字形：execute 显示 Y / glyph [Y]")
	var hint_gp: String = str(ics.call("get_hud_hint_line"))
	_check(hint_gp.contains("Y绝墨") and not hint_gp.contains("RB绝墨") and not hint_gp.contains("RB 绝墨"),
		"手柄 HUD 提示为 Y绝墨 且无 RB 处决残留（%s）" % hint_gp)
	_check(str(ics.call("glyphize", "破韧！按 {gc:execute} 施展一笔绝墨处决！")) == "破韧！按 [Y] 施展一笔绝墨处决！",
		"手柄 glyphize：{gc:execute} → [Y]（处决印/序章微引导即时显示 Y）")
	ics.call("simulate_device_input", KB)
	_check(str(ics.call("get_action_glyph", "execute")) == "[V]"
		and str(ics.call("glyphize", "破韧！按 {gc:execute} 施展一笔绝墨处决！")) == "破韧！按 [V] 施展一笔绝墨处决！",
		"键鼠字形：execute 保持 [V]（glyphize [V]）")
	_check(str(ics.call("get_hud_hint_line")).contains("V绝墨") and not str(ics.call("get_hud_hint_line")).contains("RB"),
		"键鼠 HUD 提示仍为 V绝墨")
	ics.call("simulate_device_input", GP)
	# 按键设置面板数据
	var kb_panel: Node = load("res://scripts/ui/KeybindSettingsPanel.gd").new()
	root.add_child(kb_panel)
	await _frames(2)
	var rows: Dictionary = kb_panel.call("get_rows_data") as Dictionary
	_check(kb_panel.call("get_row_count") == 13 and rows.has("execute"),
		"按键设置面板 13 项齐全")
	var ex_row: Dictionary = rows.get("execute", {}) as Dictionary
	_check(str(ex_row.get("kb_text", "")) == "V" and str(ex_row.get("gp_text", "")) == "Y",
		"按键设置 execute 双列显示：键鼠 V / 手柄 Y（实际 %s / %s）" % [str(ex_row.get("kb_text", "")), str(ex_row.get("gp_text", ""))])
	var sw_row: Dictionary = rows.get("skill_wheel", {}) as Dictionary
	var parry_row: Dictionary = rows.get("parry", {}) as Dictionary
	_check(str(sw_row.get("kb_text", "")) == "Q" and str(sw_row.get("gp_text", "")) == "RT"
		and str(parry_row.get("kb_text", "")) == "F" and str(parry_row.get("gp_text", "")) == "LT",
		"按键设置 skill_wheel=Q/RT、parry=F/LT 保持不变")
	var rb_host: String = _binding_uses_joy_button(GP, JOY_BUTTON_RIGHT_SHOULDER)
	_check(rb_host.is_empty(), "按键设置无任何动作占用 RB（处决 RB 残留为 0）")
	kb_panel.queue_free()
	await _frames(1)


# ==================== 2. 旧键位存档迁移 ====================
func _test_2_migration() -> void:
	print("--- 2. 旧版绑定存档迁移：旧默认 execute=RB → Y，自定义 execute 保留，冲突/损坏/恢复默认正常 ---")
	# A) version 2 旧默认 execute=RB（未自定义）自动迁 Y
	_write_text(BINDINGS_PATH, JSON.stringify({
		"version": 2,
		"keyboard": {"execute": {"type": "key", "code": KEY_V}},
		"gamepad": {"execute": {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER}},
		"vibration_enabled": true,
	}))
	var loaded_a: bool = bool(ics.call("load_bindings"))
	ics.call("_apply_all_to_inputmap")
	var ex_a: Dictionary = ics.call("get_binding", "execute", GP) as Dictionary
	_check(loaded_a and str(ics.last_load_status) == "loaded" and int(ex_a.get("button", -1)) == JOY_BUTTON_Y
		and not bool(ics.call("is_binding_customized", "execute", GP)),
		"旧版默认 execute=RB（未自定义）加载后自动迁移为 Y 且标记默认")
	_check(_action_has_joy_button("execute", JOY_BUTTON_Y) and not _action_has_joy_button("execute", JOY_BUTTON_RIGHT_SHOULDER),
		"迁移后 InputMap execute 为 Y、RB 已释放")
	_check((ics.call("get_action_ids") as Array).size() == 13 and _binding_uses_joy_button(GP, JOY_BUTTON_RIGHT_SHOULDER).is_empty(),
		"迁移后仍 13 动作且 RB 无占用")
	ics.call("save_bindings")
	var saved_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BINDINGS_PATH)) as Dictionary
	var saved_ex: Dictionary = ((saved_doc.get("gamepad", {}) as Dictionary).get("execute", {}) as Dictionary)
	_check(int(saved_doc.get("version", 0)) == 3 and int(saved_ex.get("button", -1)) == JOY_BUTTON_Y,
		"迁移后保存文件升级为 version 3 且 execute 手柄写入 Y")
	# B) version 2 用户自定义 execute=左摇杆按下（非 RB）保留
	var custom_btn: int = JOY_BUTTON_LEFT_STICK
	_write_text(BINDINGS_PATH, JSON.stringify({
		"version": 2,
		"keyboard": {"execute": {"type": "key", "code": KEY_V}},
		"gamepad": {"execute": {"type": "joy_button", "button": custom_btn}},
	}))
	var loaded_b: bool = bool(ics.call("load_bindings"))
	ics.call("_apply_all_to_inputmap")
	var ex_b: Dictionary = ics.call("get_binding", "execute", GP) as Dictionary
	_check(loaded_b and int(ex_b.get("button", -1)) == custom_btn and bool(ics.call("is_binding_customized", "execute", GP))
		and _action_has_joy_button("execute", custom_btn) and not _action_has_joy_button("execute", JOY_BUTTON_Y),
		"旧档自定义 execute（非 RB）保留自定义且不被迁移覆盖")
	ics.call("reset_defaults")
	_check(int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y
		and not bool(ics.call("is_binding_customized", "execute", GP)) and _action_has_joy_button("execute", JOY_BUTTON_Y),
		"恢复默认后 execute 回到 键鼠 V / 手柄 Y")
	# C) version 1 旧档：旧动作静默忽略 + parry LB→LT + execute RB→Y
	_write_text(BINDINGS_PATH, JSON.stringify({
		"version": 1,
		"keyboard": {"heavy_attack": {"type": "key", "code": KEY_L}, "skill_wheel": {"type": "key", "code": KEY_Q}},
		"gamepad": {
			"heavy_attack": {"type": "joy_button", "button": JOY_BUTTON_Y},
			"active_skill_2": {"type": "joy_axis", "axis": 5, "value": 1.0},
			"parry": {"type": "joy_button", "button": JOY_BUTTON_LEFT_SHOULDER},
			"skill_wheel": {"type": "joy_axis", "axis": 5, "value": 1.0},
			"execute": {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER},
		},
	}))
	var loaded_c: bool = bool(ics.call("load_bindings"))
	ics.call("_apply_all_to_inputmap")
	_check(loaded_c and (ics.call("get_action_ids") as Array).size() == 13
		and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_2"),
		"version 1 旧档旧动作 heavy_attack/active_skill_* 继续静默忽略")
	_check(int((ics.call("get_binding", "parry", GP) as Dictionary).get("axis", -1)) == JOY_AXIS_TRIGGER_LEFT
		and int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y,
		"version 1 旧档 parry=LB 迁移 LT 且旧默认 execute=RB 迁移 Y")
	# D) 旧档默认 execute=RB，但其它动作自定义占用了 Y：不覆盖用户自定义
	_write_text(BINDINGS_PATH, JSON.stringify({
		"version": 2,
		"gamepad": {
			"execute": {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER},
			"interact": {"type": "joy_button", "button": JOY_BUTTON_Y},
		},
	}))
	var loaded_d: bool = bool(ics.call("load_bindings"))
	ics.call("_apply_all_to_inputmap")
	_check(loaded_d and int((ics.call("get_binding", "interact", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y
		and int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_RIGHT_SHOULDER,
		"旧档其它动作自定义 Y 时不覆盖用户自定义（execute 暂留 RB 避免冲突）")
	ics.call("reset_defaults")
	_check(int((ics.call("get_binding", "interact", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_DPAD_UP
		and int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y,
		"该类旧档恢复默认后 execute=Y / interact=D-Up")
	# E) 损坏 JSON / 缺失：回退默认 Y
	_write_text(BINDINGS_PATH, "{{{ broken")
	var loaded_e: bool = bool(ics.call("load_bindings"))
	ics.call("_apply_all_to_inputmap")
	_check(not loaded_e and str(ics.last_load_status) == "corrupt_fallback"
		and int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y
		and _action_has_joy_button("execute", JOY_BUTTON_Y),
		"损坏绑定 JSON 静默回退默认（execute=Y）不崩")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BINDINGS_PATH))
	ics.call("load_bindings")
	ics.call("_apply_all_to_inputmap")
	_check(int((ics.call("get_binding", "execute", GP) as Dictionary).get("button", -1)) == JOY_BUTTON_Y,
		"绑定文件缺失回退默认 execute=Y")
	# 自定义与互换机制仍生效：把 interact 绑到 RB（空置），不与 execute=Y 冲突
	ics.call("reset_defaults")
	var rb_res: Dictionary = ics.call("rebind", "interact", GP, {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER}) as Dictionary
	_check(bool(rb_res.get("ok", false)) and str(rb_res.get("swapped_with", "x")) == ""
		and _action_has_joy_button("interact", JOY_BUTTON_RIGHT_SHOULDER) and _action_has_joy_button("execute", JOY_BUTTON_Y),
		"重绑 interact→RB 不冲突，execute=Y 保持")
	ics.call("reset_defaults")


# ==================== 3. 实机上下文输入：RB 不再处决 / Y 处决 / RT+Y 只放技能 ====================
func _test_3_context_input() -> void:
	print("--- 3. 实机输入：RB 不再处决、Y 触发处决、RT+Y 仅上槽墨技不处决、松开 RT 后 Y 恢复处决 ---")
	_clean_user_saves()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", GP)
	gs.call("start_new_journey")
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	gs.call("set_current_room", "camp_temple")
	gs.set("pending_spawn_key", "default")
	var room: Node = (load("res://scenes/camp/CampScene.tscn") as PackedScene).instantiate()
	root.add_child(room)
	await _frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if st != null:
		st.call("dismiss_all")
	var player: Node = room.get("player") as Node
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	# 3.1 未按 RT：RB 不再触发处决
	var d1: Node = _spawn_dummy(room, {"id": "v831_exec_rb", "name": "处决试靶·RB", "tier": "common", "max_hp": 200, "max_poise": 40, "attack_damage": 1, "xp_reward": 10, "x": 205.0})
	d1.call("take_poise_damage", 999.0)
	await _frames(2)
	_check(bool(d1.call("is_executable")) and not bool(d1.get("was_executed")), "试靶破韧进入可处决态")
	root.push_input(_joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, false))
	await _frames(2)
	_check(not bool(d1.get("was_executed")) and not bool(player.get("execution_active")),
		"未按 RT 时手柄 RB 不再触发「一笔绝墨」处决")
	# 同状态按 Y 正常处决
	root.push_input(_joy_button_event(JOY_BUTTON_Y, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_Y, false))
	await _frames(2)
	_check(bool(d1.get("was_executed")) and bool(player.get("execution_active")),
		"未按 RT 时手柄 Y 正常触发「一笔绝墨」处决")
	player.call("clear_all_inputs")
	await _frames(2)
	d1.queue_free()
	await _frames(2)
	# 3.2 RT+Y：只释放上槽墨技，不触发处决；轮盘冷却失败时仍不处决、不吞 Y
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	var d2: Node = _spawn_dummy(room, {"id": "v831_exec_rt_y", "name": "处决试靶·RTY", "tier": "common", "max_hp": 200, "max_poise": 40, "attack_damage": 1, "xp_reward": 10, "x": 180.0})
	d2.call("take_poise_damage", 999.0)
	await _frames(2)
	_check(bool(d2.call("is_executable")), "后置试靶处于可处决态（x=180 在墨波弹道后方）")
	ask.call("consume_cooldown_for_slot", 0)
	root.push_input(_joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _frames(2)
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_time_stop_active")),
		"按住 RT 打开时停轮盘")
	root.push_input(_joy_button_event(JOY_BUTTON_Y, true))
	await _frames(2)
	root.push_input(_joy_button_event(JOY_BUTTON_Y, false))
	await _frames(1)
	_check(bool(player.call("is_skill_wheel_open")) and not bool(d2.get("was_executed")) and not bool(player.get("execution_active")),
		"RT 轮盘期间按 Y：槽 0 冷却中不处决试靶且轮盘保持开启（Y 被轮盘消费）")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	root.push_input(_joy_button_event(JOY_BUTTON_Y, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_Y, false))
	await _frames(2)
	_check(int(player.get("last_cast_slot")) == 0 and str(player.get("last_cast_skill_id")) == "skill_ink_wave"
		and not bool(d2.get("was_executed")) and not bool(player.get("execution_active")),
		"RT + Y 仅释放上槽墨技「墨波」，不触发处决/其他动作")
	root.push_input(_joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _frames(2)
	_check(not bool(player.call("is_skill_wheel_open")) and not bool(d2.get("was_executed")) and not bool(player.get("execution_active")),
		"松开 RT 后不残留误触发处决/技能")
	await _wait_real(0.25)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	player.global_position = Vector2(200.0, 230.0)
	player.call("set_facing", 1)
	_check(bool(d2.call("is_executable")), "轮盘/松键后试靶仍保持可处决（未被墨波误杀）")
	# 轮盘关闭后 Y 恢复处决（无残留吞键）
	root.push_input(_joy_button_event(JOY_BUTTON_Y, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_Y, false))
	await _frames(2)
	_check(bool(d2.get("was_executed")) and bool(player.get("execution_active")),
		"轮盘关闭后 Y 恢复触发处决（无残留吞 Y）")
	player.call("clear_all_inputs")
	await _frames(2)
	d2.queue_free()
	await _frames(2)
	room.queue_free()
	await _frames(3)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_skill_wheel_active", false)
