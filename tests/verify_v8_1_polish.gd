extends SceneTree
## 《墨劫》V8.1 验收（T-027）：UI 精修 + 暂停防裁切 + 移底栏常驻键位 + 序章微引导 +
## 根治多次斩杀变白罚站 + 手柄删档确认 + 存档规则 / 发光引魂灯 / 传送解锁制。
## 运行：godot --headless --path . --script res://tests/verify_v8_1_polish.gd

const TMP_SAVE: String = "user://inkfall_v81_tmp_save.json"
const TMP_OLD_SAVE: String = "user://inkfall_v81_old_save.json"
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


func _action_event(action: String, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return e


func _push_joy_tap(button_index: int) -> void:
	root.push_input(_joy_button_event(button_index, true))
	await _frames(1)
	root.push_input(_joy_button_event(button_index, false))
	await _frames(2)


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


func _find_button_by_text(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for c in node.get_children():
		var r: Button = _find_button_by_text(c, text)
		if r != null:
			return r
	return null


func _fresh(room_id: String, diff: String = "normal") -> void:
	gs.call("start_new_journey")
	gs.call("set_difficulty", diff, "title")
	gs.set("difficulty_id", diff)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")


func _open_room(room_id: String, reset_state: bool = true, diff: String = "normal") -> Node:
	if reset_state:
		_fresh(room_id, diff)
	else:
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


func _room_enemy_nodes(room: Node) -> Array:
	var out: Array = []
	var by_id: Variant = room.get("_enemy_nodes_by_id")
	if by_id is Dictionary:
		for k in (by_id as Dictionary).keys():
			var n: Variant = (by_id as Dictionary)[k]
			if n != null and is_instance_valid(n):
				out.append(n)
	if out.is_empty():
		for n2 in get_nodes_in_group("enemies"):
			if n2 is Node and room.is_ancestor_of(n2 as Node):
				out.append(n2)
	return out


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


func _run_all() -> void:
	await process_frame
	root.size = Vector2i(1440, 810)
	await _frames(3)
	_backup_user_files()
	_clean_user_saves()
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
	if not gs.toast_requested.is_connected(_on_toast):
		gs.toast_requested.connect(_on_toast)
	ics.load_bindings()
	ics.reset_defaults()
	ics.simulate_device_input(KB)
	Engine.time_scale = 1.0
	await _frames(2)

	await _test_1_execution_no_white_stuck()
	await _test_2_pro04_lantern_grounded()
	await _test_3_pause_scroll_and_theme()
	await _test_4_bottom_hint_removed_and_prologue_guide()
	await _test_5_gamepad_delete_confirm()
	await _test_6_save_rules()
	await _test_7_teleport_unlock_and_lamp()
	await _test_8_retention_constraints()

	_clean_user_saves()
	_restore_user_files()
	Engine.time_scale = 1.0
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	await _frames(2)
	print("TOTAL CHECKS: %d" % _checks)
	print("FAILURES: %d" % _failures.size())
	if _failures.is_empty():
		print("=== VERIFY_V8_1_POLISH ALL CHECKS PASSED ===")
		quit(0)
	else:
		for f in _failures:
			printerr("  - ", f)
		print("=== VERIFY_V8_1_POLISH FAILED (%d errors) ===" % _failures.size())
		quit(1)


func _on_toast(msg: String) -> void:
	_toasts.append(msg)


func _test_1_execution_no_white_stuck() -> void:
	print("--- 1. 多次斩杀不变白罚站：Boss/小怪受击白闪复位 + 硬直/处决防死锁 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "nightmare", "title")
	gs.set("difficulty_id", "nightmare")

	# 1.1 焚门守卫 nightmare 连续 5 次非致死 receive_execution
	var boss: Node = (load("res://scenes/enemies/BossGatekeeper.tscn") as PackedScene).instantiate()
	boss.call("configure", {"id": "v81_exec_gatekeeper", "name": "试炼焚门守卫", "x": 480, "y": 230, "max_hp": 14000, "max_poise": 340, "attack_damage": 1})
	root.add_child(boss)
	await _frames(2)
	boss.set("current_hp", int(boss.get("max_hp")))
	boss.set("phase", 1)
	boss.call("set_awake", true)
	gs.call("set_boss_fight_active", true)
	for i in range(5):
		boss.call("receive_execution", 1)
		var hp_after: int = int(boss.get("current_hp"))
		_check(hp_after > 0, "nightmare 焚门守卫第 %d 次非致死处决后仍存活（HP %d）" % [i + 1, hp_after])
		_check(float(boss.call("get_flash_amount")) == 0.0 and float(boss.call("get_flash_shader_amount")) <= 0.001,
			"第 %d 次处决结束白闪强制复位（flash_amount=0 / shader=0）" % (i + 1))
		var bspr: AnimatedSprite2D = boss.get("_sprite") as AnimatedSprite2D
		_check(bspr != null and bspr.modulate == Color.WHITE and bspr.self_modulate == Color.WHITE, "第 %d 次处决后 Boss 恢复正常颜色 modulate=Color.WHITE" % (i + 1))
		_check(int(boss.get("_state")) != 4 and int(boss.get("_state")) != 5, "第 %d 次处决后退出 KNEEL_EXECUTABLE/DEAD 锁" % (i + 1))
		_check(float(boss.get("_poise_immune_timer")) > 1.35 and float(boss.get("_poise_immune_timer")) <= 1.55, "第 %d 次处决后存在 1.5s 霸体保护窗（%.2fs）" % [i + 1, float(boss.get("_poise_immune_timer"))])
		_check(boss.is_physics_processing(), "第 %d 次处决后 Boss 物理帧/AI 已恢复运行" % (i + 1))
		_check(not bool(boss.call("is_executable")), "第 %d 次处决后霸体窗内不可重复处决" % (i + 1))
	# 等待 1.5s 霸体窗到期后仍可再次破韧/处决
	await _physics(100)
	_check(float(boss.get("_poise_immune_timer")) <= 0.02, "焚门守卫 1.5s 霸体窗自然到期")
	boss.set("_state_timer", 0.05)
	await _physics(4)
	boss.call("take_poise_damage", float(boss.get("max_poise")) + 50.0)
	_check(int(boss.get("_state")) == 4 and bool(boss.call("is_executable")), "第 5 次处决后仍能再次打破韧进入可处决态（不罚站）")
	# 硬直极限超时自动脱离
	boss.set("_state_timer", 0.05)
	await _physics(8)
	_check(int(boss.get("_state")) != 4 and absf(float(boss.get("current_poise")) - float(boss.get("max_poise"))) <= 0.01 and float(boss.get("_poise_immune_timer")) > 1.2,
		"焚门守卫硬直极限超时自动脱离并回满韧性 + 1.5s 霸体")
	gs.call("set_boss_fight_active", false)
	boss.queue_free()
	await _frames(2)

	# 1.2 小怪 nightmare 连续 5 次非致死 receive_execution
	gs.call("start_new_journey")
	gs.call("set_difficulty", "nightmare", "title")
	gs.set("difficulty_id", "nightmare")
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", {"id": "v81_exec_mob", "name": "试炼墨影", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 50, "attack_damage": 1, "x": 420, "y": 230}, 230.0)
	root.add_child(mob)
	await _frames(2)
	for i in range(5):
		# 每次重置到高血量（>残血处决阈值）确保每次 receive_execution 均为非致死，验证状态机连续恢复
		mob.set("current_hp", int(mob.get("max_hp")))
		mob.set("_state", 6)  # POISE_BROKEN
		mob.call("receive_execution", 1)
		var hp_m: int = int(mob.get("current_hp"))
		_check(hp_m > 0, "nightmare 小怪第 %d 次非致死处决后仍存活（HP %d）" % [i + 1, hp_m])
		_check(float(mob.call("get_flash_amount")) == 0.0 and float(mob.call("get_flash_shader_amount")) <= 0.001, "小怪第 %d 次处决后白闪复位为 0" % (i + 1))
		_check(int(mob.get("_state")) != 6 and int(mob.get("_state")) != 7, "小怪第 %d 次处决后退出 POISE_BROKEN/DEAD 锁" % (i + 1))
		_check(absf(float(mob.get("current_poise")) - float(mob.get("max_poise"))) <= 0.01, "小怪第 %d 次处决后韧性回满" % (i + 1))
		_check(float(mob.get("_poise_immune_timer")) > 1.35, "小怪第 %d 次处决后存在 1.5s 霸体窗" % (i + 1))
		_check(mob.is_physics_processing(), "小怪第 %d 次处决后物理帧/AI 恢复" % (i + 1))
		_check(not bool(mob.call("is_executable")), "小怪第 %d 次处决后免疫窗内不可重复处决" % (i + 1))
	await _physics(100)
	_check(float(mob.get("_poise_immune_timer")) <= 0.02, "小怪 1.5s 霸体窗自然到期")
	# 到期后 HURT 状态已回到 AI 循环
	_check(int(mob.get("_state")) != 5 and int(mob.get("_state")) != 6, "小怪处决后恢复 CHASE/PATROL 正常 AI（state=%d）" % int(mob.get("_state")))
	mob.call("take_poise_damage", float(mob.get("max_poise")) + 10.0)
	_check(int(mob.get("_state")) == 6 and bool(mob.call("is_executable")), "小怪第 5 次处决后仍能再次破韧进入可处决态（不罚站）")
	mob.set("_state_timer", 0.05)
	await _physics(8)
	_check(int(mob.get("_state")) != 6 and absf(float(mob.get("current_poise")) - float(mob.get("max_poise"))) <= 0.01, "小怪破韧硬超时自动脱离并回满韧性")
	mob.queue_free()
	await _frames(2)

	# 1.3 真实玩家 try_execute_nearby 链路：不再冻结目标物理帧导致永久白闪
	gs.call("start_new_journey")
	gs.call("set_difficulty", "nightmare", "title")
	gs.set("difficulty_id", "nightmare")
	var room: Node = await _open_room("camp_temple", true)
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	var dummy: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	dummy.call("configure", {"id": "v81_real_exec_dummy", "name": "实链试靶", "tier": "common", "archetype": "melee", "max_hp": 1000, "max_poise": 40, "attack_damage": 1, "x": 300, "y": 230}, 230.0)
	root.add_child(dummy)
	(dummy as Node2D).global_position = Vector2(300.0, 230.0)
	await _frames(2)
	dummy.call("take_poise_damage", 999.0)
	(player as Node2D).global_position = Vector2(276.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	_check(exec_ok and dummy.is_physics_processing(), "真实一笔绝墨起手不冻结目标物理帧（白闪计时与 AI 可继续运行）")
	for _i in range(90):
		await physics_frame
		if not bool(player.get("execution_active")):
			break
	_check(not bool(gs.get("execution_active")), "真实处决三拍结束 execution_active 复位")
	_check(float(dummy.call("get_flash_amount")) == 0.0 and int(dummy.get("_state")) != 6 and int(dummy.get("_state")) != 7,
		"真实处决后小怪无白闪滞留、退出破韧锁（state=%d）" % int(dummy.get("_state")))
	_check(dummy.is_physics_processing(), "真实处决后小怪物理帧保持启用（不罚站）")
	dummy.queue_free()
	await _frames(2)
	await _close_room(room)

	# 1.4 GameState.execution_active 硬保底超时
	gs.call("start_new_journey")
	var reset_reasons: Array[String] = []
	var cb: Callable = func(reason: String) -> void: reset_reasons.append(reason)
	gs.execution_force_reset.connect(cb)
	gs.set("execution_active", true)
	await _wait_real(3.25)
	_check(not bool(gs.get("execution_active")) and reset_reasons.has("timeout"), "GameState.execution_active 3s 保底超时强制复位并发出 execution_force_reset(timeout)")
	gs.execution_force_reset.disconnect(cb)


func _test_2_pro04_lantern_grounded() -> void:
	print("--- 2. pro_04 门洞悬空石灯落地校准 ---")
	var r: Dictionary = dl.call("get_room", "pro_04") as Dictionary
	var gy: float = float(r.get("ground_y", 230.0))
	var platforms: Array = r.get("platforms", []) as Array
	var lanterns: Array = r.get("lanterns", []) as Array
	var all_supported: bool = true
	var gate_lantern_y: float = -1.0
	for l in lanterns:
		var d: Dictionary = l as Dictionary
		var lx: float = float(d.get("x", 0.0))
		var ly: float = float(d.get("y", 0.0))
		if absf(lx - 480.0) <= 0.01:
			gate_lantern_y = ly
		var supported: bool = absf(ly - gy) <= 0.01
		if not supported:
			for p in platforms:
				var pd: Dictionary = p as Dictionary
				var px: float = float(pd.get("x", 0.0))
				var pw: float = float(pd.get("w", 0.0))
				var py: float = float(pd.get("y", 0.0))
				if lx >= px and lx <= px + pw and absf(ly - py) <= 0.01:
					supported = true
					break
		if not supported:
			all_supported = false
	_check(lanterns.size() == 3 and all_supported, "pro_04 全部石灯均落在 ground_y 或实体平台顶面（无半空悬空）")
	_check(absf(gate_lantern_y - gy) <= 0.01, "pro_04 门洞 480 处石灯 Y 已由 124 修正为地面 %.0f" % gy)
	var room: Node = await _open_room("pro_04", true)
	var node480: Node = room.find_child("StoneLantern_480", true, false)
	_check(node480 != null and absf((node480 as Node2D).global_position.y - gy) <= 0.01, "实景 StoneLantern_480 节点落于地面 y=%.0f" % gy)
	await _close_room(room)


func _test_3_pause_scroll_and_theme() -> void:
	print("--- 3. 暂停面板 ScrollContainer 防裁切 + 统一暗墨古铜 NinePatch 主题 ---")
	_check(UiThemeFactory.get_skin_id() == "dark_ink_bronze", "UiThemeFactory 统一皮肤标识 dark_ink_bronze")
	var psb: StyleBox = UiThemeFactory.panel_style("panel")
	_check(psb is StyleBoxTexture and (psb as StyleBoxTexture).texture != null and (psb as StyleBoxTexture).texture_margin_left > 0.0,
		"统一面板样式为九宫格 StyleBoxTexture（暗墨古铜角花纹理，非默认灰框/纯色块）")
	var bsb: StyleBox = UiThemeFactory.button_style("focus", "normal")
	_check(bsb is StyleBoxTexture and (bsb as StyleBoxTexture).texture != null and (bsb as StyleBoxTexture).texture_margin_left > 0.0,
		"统一按钮焦点样式为琥珀微光 NinePatch StyleBoxTexture")
	var div: TextureRect = UiThemeFactory.make_divider()
	_check(div.texture != null and div.name.contains("Diamond"), "菱形古铜分割线纹理生成成功")
	div.free()

	var hud: Node = (load("res://scenes/ui/GameHud.gd") as GDScript).new()
	hud.name = "V81PauseHud"
	root.add_child(hud)
	await _frames(3)
	hud.set_room_info("荒灯亭", true)
	var resolutions: Array[Vector2i] = [Vector2i(1440, 810), Vector2i(1024, 576), Vector2i(960, 540), Vector2i(480, 270)]
	for res in resolutions:
		root.size = res
		await _frames(2)
		if not hud.is_pause_open():
			hud.toggle_pause()
		await _frames(3)
		var scroll: ScrollContainer = hud.get_pause_scroll()
		var panel: PanelContainer = hud.get_pause_panel()
		_check(scroll != null and scroll.name == "PauseScroll" and scroll.follow_focus and scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO
			and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
			"%s 暂停面板含自适应垂直 ScrollContainer（follow_focus=true，可手柄滚动）" % str(res))
		var panel_sb: StyleBox = panel.get_theme_stylebox("panel") if panel != null else null
		_check(panel_sb is StyleBoxTexture and (panel_sb as StyleBoxTexture).texture != null and panel.has_meta("ink_ui_skin"),
			"%s 暂停面板应用统一暗墨古铜 NinePatch 样式" % str(res))
		var btn_hub: Button = _find_button_by_text(panel, "归返栖云观")
		var btn_title: Button = _find_button_by_text(panel, "返回标题")
		_check(btn_hub != null and btn_title != null, "%s 最低端按钮「归返栖云观 / 返回标题」均存在" % str(res))
		if btn_title != null:
			btn_title.grab_focus()
			await _frames(4)
			var vp_rect: Rect2 = hud.get_viewport().get_visible_rect()
			var scroll_rect: Rect2 = scroll.get_global_rect()
			var title_rect: Rect2 = btn_title.get_global_rect()
			_check(title_rect.position.y >= scroll_rect.position.y - 1.0 and title_rect.end.y <= scroll_rect.end.y + 1.0,
				"%s 聚焦「返回标题」后 follow_focus 自动滚动至完整可见（rect=%s scroll=%s）" % [str(res), str(title_rect), str(scroll_rect)])
			_check(title_rect.position.y >= vp_rect.position.y and title_rect.end.y <= vp_rect.end.y + 0.5 and title_rect.position.x >= vp_rect.position.x and title_rect.end.x <= vp_rect.end.x,
				"%s 最低端按钮全局 rect 完整位于视口内无裁切（rect=%s vp=%s）" % [str(res), str(title_rect), str(vp_rect)])
		# 手柄向下滚动可达并聚焦触发：从首个可聚焦控件连续按 D-Pad Down 到「返回标题」
		hud.call("_focus_pause_default")
		await _frames(2)
		var reached_title: bool = false
		for _step in range(18):
			var cur: Control = root.gui_get_focus_owner()
			if cur == btn_title:
				reached_title = true
				break
			await _push_joy_tap(JOY_BUTTON_DPAD_DOWN)
		if root.gui_get_focus_owner() == btn_title:
			reached_title = true
		_check(reached_title, "%s 手柄 D-Pad Down 可滚动并聚焦最低端「返回标题」" % str(res))
		# 聚焦「归返栖云观」按 A 触发（hub 内不切图，仅关闭暂停）
		if btn_hub != null:
			btn_hub.grab_focus()
			await _frames(2)
			await _push_joy_tap(JOY_BUTTON_A)
			await _frames(3)
			_check(not hud.is_pause_open(), "%s 手柄 A 在「归返栖云观」上真实触发并关闭暂停（可操作）" % str(res))
		if hud.is_pause_open():
			hud.toggle_pause()
			await _frames(2)
	root.size = Vector2i(1440, 810)
	await _frames(2)
	hud.queue_free()
	await _frames(3)

	# 标题页 / 3 槽位页 / 确认弹窗统一主题
	gs.call("start_new_journey")
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	title.set("auto_navigate_on_slot_press", false)
	root.add_child(title)
	await _frames(4)
	var title_panel: Control = title.get_node_or_null("SettingsBackdrop/Center/Panel") as Control
	var tpsb: StyleBox = title_panel.get_theme_stylebox("panel") if title_panel != null else null
	_check(tpsb is StyleBoxTexture and (tpsb as StyleBoxTexture).texture != null and title_panel.has_meta("ink_ui_skin"),
		"标题页设置面板使用统一暗墨古铜 NinePatch 面板样式")
	var btn_start: Button = title.get_node("CenterMenu/VBox/BtnStart") as Button
	var start_sb: StyleBox = btn_start.get_theme_stylebox("normal")
	_check(start_sb is StyleBoxTexture and (start_sb as StyleBoxTexture).texture != null and btn_start.has_meta("ink_ui_skin"),
		"标题主按钮使用统一暗墨古铜 NinePatch 按钮样式")
	title.call("open_save_slots")
	await _frames(4)
	var card1: Button = title.call("get_slot_card", 1) as Button
	var card_sb: StyleBox = card1.get_theme_stylebox("normal") if card1 != null else null
	_check(card_sb is StyleBoxTexture and (card_sb as StyleBoxTexture).texture != null and card1.has_meta("ink_ui_skin"),
		"3 槽位存档卡片使用统一暗墨古铜九宫格样式")
	title.queue_free()
	await _frames(3)

	# 背包 / 五墨灵盘 / 引魂灯 / 铸匠 / 存档菜单 主面板统一主题
	var camp: Node = await _open_room("camp_temple", true)
	var frames_to_check: Array = [
		["InventoryFrame", "背包"],
		["SkillBoardFrame", "五墨灵盘"],
		["ShrineFrame", "引魂灯"],
		["SmithFrame", "铸匠"],
		["SaveMenuFrame", "存档菜单"],
	]
	for pair in frames_to_check:
		var fnode: Control = camp.find_child(str(pair[0]), true, false) as Control
		var fsb: StyleBox = fnode.get_theme_stylebox("panel") if fnode != null else null
		_check(fnode != null and fsb is StyleBoxTexture and (fsb as StyleBoxTexture).texture != null and (fsb as StyleBoxTexture).texture_margin_left > 0.0 and fnode.has_meta("ink_ui_skin"),
			"%s 主面板切换为统一暗墨古铜 NinePatch 样式" % str(pair[1]))
	var inv_panel: Control = camp.find_child("InventoryFrame", true, false) as Control
	var inv_btn: Button = _find_button_by_text(inv_panel, "整理") if inv_panel != null else null
	_check(inv_btn != null and inv_btn.get_theme_stylebox("normal") is StyleBoxTexture and inv_btn.has_meta("ink_ui_skin"),
		"背包按钮同步应用统一 NinePatch 按钮样式")
	await _close_room(camp)


func _test_4_bottom_hint_removed_and_prologue_guide() -> void:
	print("--- 4. 底栏常驻键位移除 + 序章事件微引导 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("pro_01", true)
	var hud: Node = room.get("hud") as Node
	_check(hud != null and not _hud_has_persistent_key_hint(hud), "序章房间 HUD 无底部常驻键位文字（无 A/D移 / Space跳 / Q+方向 常驻行）")
	_check(hud.find_child("DeviceKeysHint", true, false) == null and hud.get("_keys_hint_label") == null, "HUD 底栏 DeviceKeysHint 节点与字段彻底移除")
	var skill_badges: Array = hud.get("_skill_badges") as Array
	_check(skill_badges.size() == 4, "底部技能槽 HUD 仍保留（仅删常驻键位文字）")
	ics.simulate_device_input(GP)
	await _frames(2)
	_check(not _hud_has_persistent_key_hint(hud), "切换手柄后仍不常驻铺满底部键位行")
	ics.simulate_device_input(KB)
	await _frames(2)
	var guide_ok: bool = bool(gs.call("request_prologue_guide", "attack", "遇敌！{gc:light_attack} 挥剑斩击 · 破敌势", 0.35))
	await _frames(2)
	_check(guide_ok and bool(hud.call("is_prologue_guide_visible")) and str(hud.call("get_prologue_guide_text")).contains("挥剑斩击"),
		"序章首次遇敌事件浮现微引导（含动态按键字形）")
	var guide_panel: Control = hud.get("_prologue_guide_panel") as Control
	_check(guide_panel != null and guide_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE and guide_panel.position.y >= 190.0,
		"序章微引导非阻塞（MOUSE_FILTER_IGNORE）且不遮挡顶部血条/底部技能栏")
	await _wait_real(0.8)
	_check(not bool(hud.call("is_prologue_guide_visible")) and float(hud.call("get_prologue_guide_alpha")) <= 0.05,
		"序章微引导自动淡出隐藏")
	_check(not bool(gs.call("request_prologue_guide", "attack", "重复", 0.2)), "同一序章引导键仅首次触发")
	await _close_room(room)

	# 序章实际事件：首遇敌 / 首红光 / 首破韧
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room2: Node = await _open_room("pro_02", true)
	var hud2: Node = room2.get("hud") as Node
	var player2: Node = room2.get("player") as Node
	var enemies: Array = _room_enemy_nodes(room2)
	var red_mob: Node = null
	for e in enemies:
		if str((e as Node).get("enemy_id")) == "pro_act2_red_blade":
			red_mob = e as Node
	# 玩家靠近墨影触发首次遇敌（PATROL → CHASE）
	for e in enemies:
		if e is Node2D:
			(e as Node2D).set_physics_process(true)
	var m0: Node = enemies[0] as Node if not enemies.is_empty() else null
	if m0 != null:
		(player2 as Node2D).global_position = (m0 as Node2D).global_position + Vector2(-80.0, 0.0)
		await _physics(6)
		_check(bool(gs.call("has_seen_prologue_guide", "attack")) and bool(hud2.call("is_prologue_guide_visible")),
			"序章首次遇敌事件自动弹出攻击微引导")
		hud2.call("_hide_prologue_guide")
	if red_mob != null:
		red_mob.call("state_force_windup", 0.0)
		await _frames(2)
		_check(bool(gs.call("has_seen_prologue_guide", "parry")) and str(hud2.call("get_prologue_guide_text")).contains("弹反"),
			"序章首次红光预警自动弹出格挡弹反微引导")
		hud2.call("_hide_prologue_guide")
		red_mob.call("take_poise_damage", float(red_mob.get("max_poise")) + 40.0)
		await _frames(2)
		_check(bool(gs.call("has_seen_prologue_guide", "execute")) and str(hud2.call("get_prologue_guide_text")).contains("处决"),
			"序章首次破韧自动弹出处决微引导")
		hud2.call("_hide_prologue_guide")
	await _close_room(room2)

	# 非序章房间永不显示
	var camp: Node = await _open_room("camp_temple", true)
	var hud3: Node = camp.get("hud") as Node
	_check(not bool(gs.call("request_prologue_guide", "attack", "不应出现", 0.3)), "离开序章后 GameState 拒绝序章微引导")
	_check(not bool(hud3.call("show_prologue_guide", "attack", "不应出现", 0.3)) and not bool(hud3.call("is_prologue_guide_visible")),
		"离开序章后 GameHud 不再显示序章微引导")
	_check(not _hud_has_persistent_key_hint(hud3), "非序章房间同样无底部常驻键位栏")
	await _close_room(camp)


func _test_5_gamepad_delete_confirm() -> void:
	print("--- 5. 手柄 A/B 删档二次确认与焦点回退 ---")
	# 准备槽 1 / 槽 2 有档，槽 3 空
	_clean_user_saves()
	gs.call("start_new_save_in_slot", 1)
	gs.set("level", 3)
	gs.call("set_current_room", "ch1_02")
	gs.call("save_to_slot", 1)
	gs.call("start_new_save_in_slot", 2)
	gs.set("level", 2)
	gs.call("set_current_room", "pro_03")
	gs.call("save_to_slot", 2)
	gs.call("delete_save_slot", 3)
	gs.set("active_save_slot", 1)
	ics.simulate_device_input(GP)
	await _frames(2)
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	title.set("auto_navigate_on_slot_press", false)
	root.add_child(title)
	await _frames(4)
	title.call("open_save_slots")
	await _frames(4)
	title.call("focus_slot_card", 2)
	await _frames(2)
	var card2: Button = title.call("get_slot_card", 2) as Button
	var card3: Button = title.call("get_slot_card", 3) as Button
	var req_ok: bool = bool(title.call("request_delete_slot", 2))
	await _frames(2)
	var cbtns: Dictionary = title.call("get_confirm_buttons") as Dictionary
	var btn_no: Button = cbtns.get("no", null) as Button
	var btn_yes: Button = cbtns.get("yes", null) as Button
	var lbl: Label = cbtns.get("label", null) as Label
	_check(req_ok and bool(title.call("is_delete_confirm_open")) and btn_no != null and btn_yes != null,
		"X/Y 触发删除二次确认弹窗弹出")
	var focus_owner: Control = root.gui_get_focus_owner()
	_check(focus_owner == btn_no or focus_owner == btn_yes, "删档弹窗打开焦点自动落到「取消/确认删除」按钮")
	_check(card2.focus_mode == Control.FOCUS_NONE and card3.focus_mode == Control.FOCUS_NONE, "弹窗打开时父级槽位卡片输入被阻断（不可聚焦吞 A）")
	_check(lbl != null and lbl.text.contains("存档 2"), "确认框文案明确显示删除目标槽位（%s）" % (lbl.text if lbl != null else ""))
	# B 取消：保留存档并回焦槽位卡片
	await _push_joy_tap(JOY_BUTTON_B)
	await _frames(3)
	_check(not bool(title.call("is_delete_confirm_open")) and bool((gs.call("get_save_slot_summary", 2) as Dictionary).get("exists")),
		"手柄 B 取消删档：弹窗关闭且存档 2 完整保留")
	_check(root.gui_get_focus_owner() == card2 and card2.focus_mode == Control.FOCUS_ALL, "取消删档后焦点退回槽位列表（存档 2 卡片）")
	# X/Y 再次打开 → D-Pad Right 移到确认删除 → Joypad A 真正删除
	title.call("request_delete_slot", 2)
	await _frames(2)
	await _push_joy_tap(JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	_check(root.gui_get_focus_owner() == btn_yes, "方向右可切换焦点至「确认删除」")
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(not bool((gs.call("get_save_slot_summary", 2) as Dictionary).get("exists")), "手柄 A 确认删除真正调用 delete_save_slot(2)，槽位文件已删除")
	_check(not bool(title.call("is_delete_confirm_open")) and str(title.call("get_slot_card_text", 2)).contains("空"),
		"删档后弹窗关闭且槽位卡片即时刷新为空灯")
	_check(root.gui_get_focus_owner() == card2 and card2.focus_mode == Control.FOCUS_ALL, "删档后焦点退回槽位列表原槽位")
	# B 取消关闭弹窗（焦点在确认按钮上按 B 也必须取消）
	title.call("focus_slot_card", 1)
	await _frames(2)
	title.call("request_delete_slot", 1)
	await _frames(2)
	await _push_joy_tap(JOY_BUTTON_DPAD_RIGHT)
	await _frames(2)
	await _push_joy_tap(JOY_BUTTON_B)
	await _frames(3)
	_check(not bool(title.call("is_delete_confirm_open")) and bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")),
		"焦点在「确认删除」时按手柄 B 仍正确取消并保留存档 1")
	# Joypad Y 打开确认，A 在默认取消上应取消（不误删）
	title.call("focus_slot_card", 1)
	await _frames(2)
	await _push_joy_tap(JOY_BUTTON_Y)
	await _frames(3)
	_check(bool(title.call("is_delete_confirm_open")), "手柄 Y 触发槽 1 删档二次确认")
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	_check(not bool(title.call("is_delete_confirm_open")) and bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")),
		"弹窗默认焦点在「取消」，手柄 A 不会误删存档 1")
	# B 返回标题主菜单
	await _push_joy_tap(JOY_BUTTON_B)
	await _frames(10)
	_check(not bool(title.call("is_save_slots_open")), "手柄 B 从 3 槽位页返回标题")
	title.queue_free()
	await _frames(3)
	# SaveMenuPanel 删档按钮复核（A 可删）
	var camp: Node = await _open_room("camp_temple", true)
	var sm: Node = camp.get("save_menu") as Node
	gs.call("start_new_save_in_slot", 1)
	gs.call("save_to_slot", 1)
	sm.call("open_menu", "pause", 1)
	await _frames(3)
	var del_btn: Button = sm.call("get_slot_delete_button", 1) as Button
	var del_ok: bool = await _press_button_with_gamepad(del_btn)
	await _frames(2)
	_check(del_ok and not bool((gs.call("get_save_slot_summary", 1) as Dictionary).get("exists")), "SaveMenuPanel 删档按钮手柄 A 可正常删除并刷新")
	sm.call("close_menu")
	await _frames(2)
	await _close_room(camp)
	ics.simulate_device_input(KB)
	await _frames(2)


func _test_6_save_rules() -> void:
	print("--- 6. 存档规则：非战斗随时可存 / 战斗与 Boss 战禁存提示 ---")
	_clean_user_saves()
	gs.call("start_new_save_in_slot", 1)
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("pro_02", false)
	var hud: Node = room.get("hud") as Node
	var enemies: Array = _room_enemy_nodes(room)
	for e in enemies:
		if e != null and is_instance_valid(e):
			e.set("_alerted", false)
			e.set("_state", 0)
	await _frames(3)
	_check(not bool(gs.call("is_in_active_combat")) and bool(gs.call("can_save_now").get("ok", false)),
		"pro_02 敌怪未警觉（非战斗）时 is_in_active_combat=false 且 can_save_now=true")
	# 非战斗暂停菜单存档按钮可用并成功存盘
	hud.call("toggle_pause")
	await _frames(3)
	var quick_btn: Button = hud.get("_btn_pause_quick_save") as Button
	var hint_lbl: Label = hud.get("_pause_boss_save_hint") as Label
	_check(quick_btn != null and not quick_btn.disabled and hint_lbl != null and not hint_lbl.visible,
		"非战斗暂停菜单存档按钮可用且无禁存提示")
	var ts_before: int = int((gs.call("get_save_slot_summary", 1) as Dictionary).get("last_saved_at", 0))
	quick_btn.emit_signal("pressed")
	await _frames(3)
	var sum1: Dictionary = gs.call("get_save_slot_summary", 1) as Dictionary
	_check(bool(sum1.get("exists", false)) and int(sum1.get("last_saved_at", 0)) >= ts_before,
		"暂停菜单存档按钮保存到当前槽位并刷新摘要/时间")
	hud.call("toggle_pause")
	await _frames(2)

	# 进入战斗：激活追击敌怪 → 禁存提示「激战正酣，不可落灯」
	_check(not enemies.is_empty(), "pro_02 存在可测试敌怪")
	var mob: Node = enemies[0] as Node
	mob.set("_alerted", true)
	mob.set("_state", 1) # CHASE
	await _frames(2)
	_check(bool(gs.call("is_in_active_combat")), "敌怪进入警觉/追击态 → is_in_active_combat=true")
	var cs: Dictionary = gs.call("can_save_now") as Dictionary
	_check(not bool(cs.get("ok", true)) and str(cs.get("reason", "")) == "激战正酣，不可落灯", "战斗中 can_save_now 返回「激战正酣，不可落灯」")
	var save_before: int = int((gs.call("get_save_slot_summary", 1) as Dictionary).get("last_saved_at", 0))
	_check(not bool(gs.call("save_game", TMP_SAVE)) and not bool(gs.call("save_to_slot", 1)) and str(gs.get("last_save_blocked_reason")) == "激战正酣，不可落灯",
		"战斗中 save_game/save_to_slot 拒绝并记录原因")
	_check(int((gs.call("get_save_slot_summary", 1) as Dictionary).get("last_saved_at", 0)) == save_before, "战斗中拒绝存档不改写既有存档时间")
	hud.call("toggle_pause")
	await _frames(3)
	_check(quick_btn.disabled and hint_lbl.visible and hint_lbl.text == "激战正酣，不可落灯",
		"战斗暂停菜单存档按钮置灰并提示「激战正酣，不可落灯」")
	hud.call("toggle_pause")
	await _frames(2)
	# 脱战恢复可存
	mob.set("_alerted", false)
	mob.set("_state", 0)
	await _frames(3)
	_check(bool(gs.call("can_save_now").get("ok", false)) and bool(gs.call("save_to_slot", 1)), "脱战/敌怪回巡逻后恢复可存")
	await _close_room(room)

	# Boss 战禁存：劫战未歇，不可落灯
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room_b: Node = await _open_room("pro_04", true)
	var hud_b: Node = room_b.get("hud") as Node
	var boss: Node = room_b.get("active_boss") as Node
	var lamp: Node = room_b.get("boss_checkpoint_lamp") as Node
	_check(boss != null and lamp != null, "pro_04 Boss 房门前存档灯与焚门守卫就绪")
	# 开战前存档灯可开 3 槽位菜单
	var player_b: Node = room_b.get("player") as Node
	(player_b as Node2D).global_position = (lamp as Node2D).global_position + Vector2(10.0, 0.0)
	await _frames(3)
	var lamp_ok: bool = bool(lamp.call("try_interact"))
	await _frames(3)
	var sm: Node = room_b.get("save_menu") as Node
	_check(lamp_ok and bool(sm.call("is_open")) and str(sm.call("get_context")) == "checkpoint", "Boss 门前存档灯开战前可打开 3 槽位存档/休整菜单")
	sm.call("close_menu")
	await _frames(2)
	room_b.call("engage_boss")
	await _frames(3)
	_check(bool(gs.call("is_boss_fight_active")), "踏入 Boss 战区后进入 Boss 战状态")
	var csb: Dictionary = gs.call("can_save_now") as Dictionary
	_check(not bool(csb.get("ok", true)) and str(csb.get("reason", "")) == "劫战未歇，不可落灯", "Boss 战 can_save_now 返回「劫战未歇，不可落灯」")
	_check(not bool(gs.call("save_game", TMP_SAVE)) and not bool(gs.call("save_to_slot", 1)), "Boss 战中 save_game/save_to_slot 全部拒绝")
	hud_b.call("toggle_pause")
	await _frames(3)
	var qb: Button = hud_b.get("_btn_pause_quick_save") as Button
	var hb: Label = hud_b.get("_pause_boss_save_hint") as Label
	_check(qb != null and qb.disabled and hb != null and hb.visible and hb.text == "劫战未歇，不可落灯",
		"Boss 战暂停菜单存档按钮置灰并提示「劫战未歇，不可落灯」")
	hud_b.call("toggle_pause")
	await _frames(2)
	# 击败 Boss 后恢复可存（屏蔽序章通关标题演出定时器，避免干扰后续用例）
	var bcfg: Dictionary = room_b.get("_boss_cfg") as Dictionary
	if bcfg != null:
		bcfg["cinematic_title_into"] = ""
	boss.set("current_hp", 1)
	boss.call("receive_execution", 1)
	await _frames(6)
	_check(not bool(gs.call("is_boss_fight_active")) and bool(gs.call("can_save_now").get("ok", false)) and bool(gs.call("save_to_slot", 1)),
		"Boss 击败后解除劫战禁存并恢复存档")
	await _close_room(room_b)
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))


func _test_7_teleport_unlock_and_lamp() -> void:
	print("--- 7. 传送解锁制 / 引魂灯发光视觉 / 像素工具与热替换 ---")
	_clean_user_saves()
	gs.call("start_new_save_in_slot", 1)
	await _frames(2)
	_check(str(gs.get("current_room_id")) == "pro_01" and (gs.call("get_unlocked_teleport_ids") as Array).is_empty(),
		"新档自 pro_01 开始，unlocked_teleport_ids 为空（不预列第一章一～四）")
	for rid in ["ch1_01", "ch1_02", "ch1_03", "ch1_04"]:
		_check(not bool(gs.call("is_teleport_unlocked", rid)), "新档未解锁 %s" % rid)
	# 未解锁节点不出现在传送列表
	var menu0: Node = (load("res://scenes/ui/ShrineLampMenu.gd") as GDScript).new()
	root.add_child(menu0)
	await _frames(3)
	menu0.call("open_menu", "teleport")
	await _frames(3)
	var grid0: GridContainer = menu0.get("_room_grid") as GridContainer
	var has_locked_room_btn: bool = false
	for c in grid0.get_children():
		if c is Button and (c as Button).get_meta("teleport_room_id", "") in ["ch1_01", "ch1_02", "ch1_03", "ch1_04"]:
			has_locked_room_btn = true
	_check(not has_locked_room_btn and grid0.find_child("TeleportNoUnlockedHint", true, false) != null,
		"新档传送页不列出 ch1_01..04，仅显示尚未点亮任何引魂灯提示")
	menu0.call("close_menu")
	await _frames(2)
	menu0.queue_free()
	await _frames(2)
	# 未解锁传送 API 拒绝 + 提示（V9.7 门禁：此处验证序章通关后的既有引魂灯规则）
	gs.set("prologue_cleared", true)
	_toasts.clear()
	var req0: bool = bool(gs.call("request_teleport", "ch1_01"))
	_check(not req0 and str(gs.get("last_teleport_blocked_reason")) == "灯未点亮" and _toasts.has("灯未点亮 · 尚不可传送"),
		"未解锁传送 API 拒绝并提示「灯未点亮」")
	# 到达营地引魂灯房间：仅解锁 camp_temple
	var camp: Node = await _open_room("camp_temple", true)
	_check(bool(gs.call("is_teleport_unlocked", "camp_temple")), "实际到达并点亮荒灯亭引魂灯后解锁 camp_temple")
	_check(not bool(gs.call("is_teleport_unlocked", "ch1_01")) and not bool(gs.call("is_teleport_unlocked", "ch1_04")), "未到达的第一章节点仍保持未解锁")
	var smenu: Node = camp.get("shrine_menu") as Node
	smenu.call("open_menu", "teleport")
	await _frames(4)
	var grid: GridContainer = smenu.get("_room_grid") as GridContainer
	var found_ids: Array[String] = []
	for c in grid.get_children():
		if c is Button and (c as Button).has_meta("teleport_room_id"):
			found_ids.append(str((c as Button).get_meta("teleport_room_id")))
	_check(found_ids.has("camp_temple") and not found_ids.has("ch1_01") and not found_ids.has("ch1_02") and not found_ids.has("ch1_03") and not found_ids.has("ch1_04"),
		"引魂灯传送页仅显示已点亮节点（当前 %s）" % str(found_ids))
	smenu.call("close_menu")
	await _frames(2)
	# 解锁 ch1_02 → 可传送 → 存档读档保持解锁集合（V9.7 序章 Boss 已通关门禁）
	gs.set("prologue_cleared", true)
	_check(bool(gs.call("unlock_teleport", "ch1_02")) and bool(gs.call("is_teleport_unlocked", "ch1_02")), "点亮/解锁 ch1_02 后 is_teleport_unlocked=true")
	_check(not bool(gs.call("unlock_teleport", "ch1_02")), "重复解锁同一灯幂等返回 false")
	_check(bool(gs.call("request_teleport", "ch1_02")) and str(gs.get("current_room_id")) == "ch1_02", "已解锁节点 request_teleport 成功到达目标灯")
	gs.call("set_current_room", "camp_temple")
	_check(bool(gs.call("save_to_slot", 1)), "解锁集合写入当前槽位存档")
	gs.set("unlocked_teleport_ids", {})
	_check(bool(gs.call("load_save_slot", 1)) and bool(gs.call("is_teleport_unlocked", "camp_temple")) and bool(gs.call("is_teleport_unlocked", "ch1_02")) and not bool(gs.call("is_teleport_unlocked", "ch1_01")),
		"读档后 unlocked_teleport_ids 保持解锁集合且不出现未去地点")
	# 旧档兼容：仅迁移 visited_rooms 中带灯房间，绝不凭空列出第一章一～四
	var old_payload: Dictionary = {
		"version": 5, "difficulty_id": "normal", "current_room_id": "camp_temple",
		"current_chapter_id": "ch1", "shrine_checkpoint_room_id": "camp_temple",
		"visited_rooms": {"camp_temple": true, "ch1_02": true},
		"level": 1, "current_hp": 120, "max_hp": 120,
	}
	var f: FileAccess = FileAccess.open(TMP_OLD_SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(old_payload))
	f.close()
	_check(bool(gs.call("load_game", TMP_OLD_SAVE)) and bool(gs.call("is_teleport_unlocked", "camp_temple")) and bool(gs.call("is_teleport_unlocked", "ch1_02"))
		and not bool(gs.call("is_teleport_unlocked", "ch1_01")) and not bool(gs.call("is_teleport_unlocked", "ch1_03")) and not bool(gs.call("is_teleport_unlocked", "ch1_04")),
		"旧档兼容：仅迁移已到达且有引魂灯/前哨灯台的房间（不出现未去地点）")
	if FileAccess.file_exists(TMP_OLD_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_OLD_SAVE))

	# 荒灯亭发光引魂灯：PointLight2D 呼吸 + 上升余烬 + 56px 贴图/兜底提亮
	var lamp: Node = camp.get("shrine_lamp") as Node
	_check(lamp != null, "荒灯亭生成引魂灯节点")
	var pt: Variant = lamp.call("get_point_light")
	var embers: Variant = lamp.call("get_ember_particles")
	var lamp_h: float = float(lamp.call("get_lamp_sprite_effective_height"))
	_check(pt is PointLight2D and (pt as PointLight2D).visible and float((pt as PointLight2D).energy) > 0.5,
		"引魂灯叠加可见暖琥珀 PointLight2D（energy=%.2f）" % (float((pt as PointLight2D).energy) if pt is PointLight2D else 0.0))
	_check(embers is CPUParticles2D and bool((embers as CPUParticles2D).emitting) and int((embers as CPUParticles2D).amount) >= 12,
		"引魂灯上升余烬 CPUParticles2D 实际启用可见（amount=%d）" % (int((embers as CPUParticles2D).amount) if embers is CPUParticles2D else 0))
	_check(lamp_h >= 52.0 and lamp_h <= 58.0, "引魂灯贴图有效身高 %.0fpx 位于 52~58px（与 56px 主角同款像素密度）" % lamp_h)
	var lamp_path: String = UiThemeFactory.get_lamp_texture_path()
	_check(lamp_path == UiThemeFactory.LAMP_V2_PATH or lamp_path == UiThemeFactory.LAMP_FALLBACK_PATH,
		"引魂灯走 v2 热替换路径或暖琥珀兜底贴图（当前 %s）" % lamp_path.get_file())
	var lspr: Sprite2D = lamp.call("get_lamp_sprite")
	_check(lspr != null and lspr.texture != null and (lspr.modulate.r >= 1.0 and lspr.modulate.g >= 0.94), "引魂灯贴图提亮暖琥珀高对比（modulate=%s）" % str(lspr.modulate))
	var e0: float = float((pt as PointLight2D).energy) if pt is PointLight2D else 0.0
	var e1: float = e0
	for _breath_i in range(40):
		await _physics(2)
		e1 = float((pt as PointLight2D).energy) if pt is PointLight2D else 0.0
		if absf(e1 - e0) > 0.0005:
			break
	_check(absf(e1 - e0) > 0.0005, "PointLight2D 呼吸能量随时间变化（%.3f → %.3f）" % [e0, e1])
	await _close_room(camp)

	# 前哨灯台同样使用发光引魂灯视觉
	var room4: Node = await _open_room("pro_04", true)
	var cp_lamp: Node = room4.get("boss_checkpoint_lamp") as Node
	_check(cp_lamp != null and cp_lamp.call("get_point_light") is PointLight2D and cp_lamp.call("get_ember_particles") is CPUParticles2D,
		"Boss 前哨灯台同样叠加 PointLight2D + 余烬粒子")
	var cp_h: float = float(cp_lamp.call("get_lamp_sprite_effective_height")) if cp_lamp != null else 0.0
	_check(cp_h >= 52.0 and cp_h <= 58.0, "前哨灯台引魂灯身高 %.0fpx 位于 52~58px" % cp_h)
	await _close_room(room4)

	# normalize_pixel_art.py --check（含 V8.1 新增引魂灯项，幂等）
	var tool_abs: String = ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py")
	var out_arr: Array = []
	var rc: int = OS.execute("python", [tool_abs, "--check"], out_arr, true)
	if rc != 0:
		var out2: Array = []
		rc = OS.execute("python3", [tool_abs, "--check"], out2, true)
		out_arr = out2
	var out_txt: String = ""
	for s_v in out_arr:
		out_txt += str(s_v)
	_check(rc == 0 and out_txt.contains("SUMMARY: 204 items, ALL PASS") and out_txt.contains("shrine-lamp-fallback-lit.png") and out_txt.contains("shrine-lamp-v2.png") and out_txt.contains("warp_stele_locked.png") and out_txt.contains("warp_stele_lit.png"),
		"normalize_pixel_art.py --check 204 项 ALL PASS（含 V8.1 引魂灯 + V9.2 双态传送石碑配置）")
	var imp_src: String = FileAccess.get_file_as_string("res://tools/import_v81_ui_assets.py")
	_check(imp_src.contains("ui-indie-kit-sheet.png") and imp_src.contains("shrine-lamp-v2.png") and imp_src.contains("--source-dir") and imp_src.contains("--project-root"),
		"tools/import_v81_ui_assets.py 提供云盘素材检测、--source-dir 与 --project-root 热替换导入")
	# 临时模拟源图跑通切图 / 像素化 / NinePatch manifest 流程，不污染真实工程
	var mock_src: String = ProjectSettings.globalize_path("user://inkfall_v81_mock_src")
	var mock_root: String = ProjectSettings.globalize_path("user://inkfall_v81_mock_root")
	DirAccess.make_dir_recursive_absolute(mock_src)
	DirAccess.make_dir_recursive_absolute(mock_root)
	var sheet_img: Image = Image.create(192, 128, false, Image.FORMAT_RGBA8)
	sheet_img.fill(Color(0.18, 0.22, 0.26, 1.0))
	for yy in range(0, 128, 8):
		for xx in range(0, 192, 8):
			sheet_img.set_pixel(xx, yy, Color(0.78, 0.60, 0.34, 1.0))
	sheet_img.save_png(mock_src.path_join("ui-indie-kit-sheet.png"))
	var lamp_img: Image = Image.create(64, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(64):
			var dx: float = (float(x) - 32.0) / 20.0
			var dy: float = (float(y) - 64.0) / 40.0
			if dx * dx + dy * dy < 1.0:
				lamp_img.set_pixel(x, y, Color(0.95, 0.72, 0.34, 1.0))
	lamp_img.save_png(mock_src.path_join("shrine-lamp-v2.png"))
	var mock_tool: String = ProjectSettings.globalize_path("res://tools/import_v81_ui_assets.py")
	var mock_out: Array = []
	var mock_rc: int = OS.execute("python", [mock_tool, "--source-dir", mock_src, "--project-root", mock_root], mock_out, true)
	var mock_txt: String = ""
	for s_m in mock_out:
		mock_txt += str(s_m)
	var mock_manifest_path: String = mock_root.path_join("assets/sprites/ui/v8_1/kit_manifest.json")
	var mock_lamp_path: String = mock_root.path_join("assets/sprites/props/shrine-lamp-v2.png")
	var mock_lamp_h: int = 0
	if FileAccess.file_exists(mock_lamp_path):
		var mimg: Image = Image.load_from_file(mock_lamp_path)
		if mimg != null:
			mock_lamp_h = mimg.get_used_rect().size.y
	var mock_lamp_img: Image = Image.load_from_file(mock_lamp_path) if FileAccess.file_exists(mock_lamp_path) else null
	_check(mock_rc == 0 and FileAccess.file_exists(mock_manifest_path) and FileAccess.file_exists(mock_lamp_path) and mock_lamp_img != null and mock_lamp_img.get_size() == Vector2i(56, 112) and mock_lamp_h >= 104 and mock_lamp_h <= 110,
		"临时模拟源图热替换导入成功：九宫格 manifest 生成 + 引魂灯 2× 像素化 56×112（内容高 %dpx，2× 满高 104~110）" % mock_lamp_h)
	_check(mock_txt.contains("hot-replace import done"), "热替换脚本输出导入完成日志（真实云盘缺失时保持 fallback 激活）")
	DirAccess.remove_absolute(mock_src.path_join("ui-indie-kit-sheet.png"))
	DirAccess.remove_absolute(mock_src.path_join("shrine-lamp-v2.png"))
	DirAccess.remove_absolute(mock_manifest_path)
	DirAccess.remove_absolute(mock_lamp_path)


func _test_8_retention_constraints() -> void:
	print("--- 8. 保留约束：boss_audio.json / 零 ch2 实质内容 / 13 动作 ---")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boss_audio.json")) as Dictionary
	var req_slots: Array = doc.get("required_slots", []) as Array
	var bosses: Dictionary = doc.get("bosses", {}) as Dictionary
	var total_slots: int = 0
	var nonempty_paths: int = 0
	var empty_slots: Array[String] = []
	var audio_files_ok: bool = true
	for bid in bosses.keys():
		var bdef: Dictionary = bosses[bid] as Dictionary
		var slots: Dictionary = bdef.get("slots", {}) as Dictionary
		for sid in req_slots:
			total_slots += 1
			var entry: Variant = slots.get(str(sid), [])
			var paths: Array = []
			if typeof(entry) == TYPE_ARRAY:
				paths = entry as Array
			elif typeof(entry) == TYPE_DICTIONARY:
				paths = (entry as Dictionary).get("paths", []) as Array
			if paths.is_empty():
				empty_slots.append("%s.%s" % [str(bid), str(sid)])
			else:
				nonempty_paths += 1
				for pv in paths:
					var pp: String = str(pv)
					if not ResourceLoader.exists(pp) and not FileAccess.file_exists(pp):
						audio_files_ok = false
	# V8.2 墨蛟新增 intro_roar 槽（真实录音 + -8dB duck）
	var mojia_slots: Dictionary = (bosses["ch1_boss_mojia"] as Dictionary).get("slots", {}) as Dictionary
	var intro_entry: Dictionary = mojia_slots.get("intro_roar", {}) as Dictionary
	if not intro_entry.is_empty():
		total_slots += 1
		var intro_paths: Array = intro_entry.get("paths", []) as Array
		if intro_paths.is_empty():
			empty_slots.append("ch1_boss_mojia.intro_roar")
		else:
			nonempty_paths += 1
			for pv2 in intro_paths:
				var pp2: String = str(pv2)
				if not ResourceLoader.exists(pp2) and not FileAccess.file_exists(pp2):
					audio_files_ok = false
	_check(req_slots.size() == 8 and bosses.size() == 3 and total_slots == 25, "boss_audio.json 3 Boss × 8 槽位 + 墨蛟 intro_roar = 25 槽位表完整")
	_check(empty_slots.is_empty(), "全部 25 个 Boss 槽位均有真实录音路径（无空槽 TODO）")
	_check(nonempty_paths == 25 and audio_files_ok, "25 个非空槽位全部指向真实存在的音频文件")
	_check(not intro_entry.is_empty() and is_equal_approx(float(intro_entry.get("duck_bgm_db", 0.0)), -8.0)
		and str((intro_entry.get("paths", []) as Array)[0]).ends_with("boss_mojia/mojia_intro_roar.ogg"),
		"墨蛟 intro_roar 真实录音 + BGM duck -8.0dB 外置配置")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	_check(not am_src.contains("AudioStreamGenerator") and not am_src.contains("sine_wave") and not am_src.contains("TOURMALINE"), "AudioManager 零合成波实现")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r in rooms:
		if str((r as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	_check(rooms.size() == 18 and ch2_rooms == 0, "rooms.json 为 18 图（序章 4 + 第一章 14）且零 ch2 地图（仅保留 ch1_04 封印门占位）")
	_check(ics.get_action_ids().size() == 13 and not InputMap.has_action("heavy_attack"), "13 动作与移除重击约束保持")
	var v8_tests: int = 0
	var da: DirAccess = DirAccess.open("res://tests")
	if da != null:
		for f in da.get_files():
			if f.begins_with("verify_") and f.ends_with(".gd"):
				v8_tests += 1
	_check(v8_tests >= 16 and FileAccess.file_exists("res://tests/verify_v8_1_polish.gd"), "新增 verify_v8_1_polish.gd 后测试套 >=16 套（实际 %d）" % v8_tests)
