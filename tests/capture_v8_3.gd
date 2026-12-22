extends SceneTree
## 《墨劫》V8.3 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/：
## - v8_3-wheel-yxba.png：按住 RT 时停轮盘（RT+Y/B/A/X、技能名/耗墨/冷却、LB/↑ 葫芦、←/→ 丹药、暗墨晕影去色）
## - v8_3-time-stop-item.png：时停态喝灯油葫芦 UI 反馈（回复特效/反馈条/轮盘保持开启）
## - v8_3-inventory-rarity.png：5 阶稀有度背包（亮边框/内侧微光/unique 呼吸赤光/小锁图标）
## - v8_3-inventory-equip-menu.png：手柄选中未穿戴武器 + 高对比琥珀框 + 操作菜单焦点「穿戴」+ 右侧对比
## - v8_3-chest-reward-popup.png：开宝箱战利品展示浮层（图标/亮色边框/中文名 ×数量/宝箱标题）
## - v8_3-smith-salvage-cn.png：铸匠纯中文分解提示（无英文/大括号/开发腔）
## - v8_3-pro-boss.png：焚门守卫寻常难度 9500 血量 / 二阶段转场
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v8_3.gd

const OUT_REL: String = "res://artifacts/screenshots/"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

var dl: Node
var gs: Node
var st: Node
var am: Node
var ask: Node
var ics: Node
var inv: Node
var lc: Node
var _backups: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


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


func _backup_user_files() -> void:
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


func _save_shot(filename: String, settle_frames: int = 4) -> void:
	for _i in range(settle_frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("[SHOT] null image for ", filename)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var abs_path: String = ProjectSettings.globalize_path(OUT_REL + filename)
	var err: Error = img.save_png(abs_path)
	print("[SHOT] %s (%dx%d, err=%d)" % [filename, img.get_width(), img.get_height(), err])


func _fresh(room_id: String, diff: String = "normal") -> void:
	gs.call("start_new_journey")
	gs.call("set_difficulty", diff, "title")
	gs.set("difficulty_id", diff)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")


func _open_room(room_id: String, reset_state: bool = true) -> Node:
	if reset_state:
		_fresh(room_id)
	else:
		gs.call("set_current_room", room_id)
		gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _wait_frames(3)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	am = root.get_node("AudioManager")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	lc = root.get_node("LootChestSystem")
	_backup_user_files()
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	if DisplayServer.get_name() == "headless":
		printerr("[SHOT] capture_v8_3 需要真机窗口（勿用 --headless）")
		_restore_user_files()
		quit(1)
		return
	root.size = Vector2i(1440, 810)

	# ---------------- 1) 时停技能轮盘 + 时停喝葫芦 ----------------
	_fresh("camp_temple", "normal")
	var room: Node = await _open_room("camp_temple", false)
	ics.call("simulate_device_input", "gamepad")
	ics.call("handle_input_event", _joy_button_event(JOY_BUTTON_X, true))
	await _wait_frames(2)
	var player: Node = room.get("player") as Node
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	inv.call("add_item", "med_blood_pill", 2, true)
	gs.set("quick_consumable_index", 0)
	gs.call("set_player_hp", int(gs.get("max_hp")) - 58)
	gs.call("refill_gourd")
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	await _wait_frames(2)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _wait_real(0.28)
	await _save_shot("v8_3-wheel-yxba.png", 3)
	# 时停态喝葫芦（LB）→ 反馈条 + 回复特效
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _wait_real(0.12)
	await _save_shot("v8_3-time-stop-item.png", 2)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _wait_real(0.28)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _close_room(room)

	# ---------------- 2) 5 阶稀有度背包 ----------------
	_fresh("camp_temple", "normal")
	ics.call("simulate_device_input", "gamepad")
	ics.call("handle_input_event", _joy_button_event(JOY_BUTTON_X, true))
	inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true)
	inv.call("add_item", "arm_ch1_grey_shirt", 1, true)
	inv.call("add_item", "wpn_ch1_patrol_spear", 1, true)
	inv.call("add_item", "wpn_ch1_xuanmo_greatsword", 1, true)
	inv.call("add_item", "wpn_ch1_bridge_remnant", 1, true)
	room = await _open_room("camp_temple", false)
	var panel: Node = room.get("inventory_panel") as Node
	panel.call("open_panel")
	await _wait_frames(5)
	var cells: Array = panel.get("_grid_cells") as Array
	var unique_cell: Control = null
	for c in cells:
		var e: Dictionary = (c as Node).get("entry") as Dictionary
		if str(e.get("item_id", "")) == "wpn_ch1_bridge_remnant":
			unique_cell = c as Control
			break
	if unique_cell != null:
		unique_cell.grab_focus()
	await _wait_frames(4)
	await _save_shot("v8_3-inventory-rarity.png", 4)
	panel.call("close_panel", true)
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 3) 手柄选中未穿戴武器 + 操作菜单优穿戴 + 右侧对比 ----------------
	_fresh("camp_temple", "normal")
	ics.call("simulate_device_input", "gamepad")
	ics.call("handle_input_event", _joy_button_event(JOY_BUTTON_X, true))
	inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true)
	inv.call("add_item", "wpn_ch1_patrol_spear", 1, true)
	room = await _open_room("camp_temple", false)
	panel = room.get("inventory_panel") as Node
	panel.call("open_panel")
	await _wait_frames(5)
	var target_entry: Dictionary = {}
	var target_cell: Control = null
	for c2 in (panel.get("_grid_cells") as Array):
		var e2: Dictionary = (c2 as Node).get("entry") as Dictionary
		if str(e2.get("item_id", "")) == "wpn_ch1_bamboo_blade":
			target_cell = c2 as Control
			target_entry = e2
			break
	if target_cell != null and not target_entry.is_empty():
		target_cell.grab_focus()
		await _wait_frames(2)
		panel.call("_on_cell_accept", target_entry)
	await _wait_frames(4)
	await _save_shot("v8_3-inventory-equip-menu.png", 4)
	if bool(panel.call("is_action_menu_open")):
		panel.call("close_action_menu", false)
	panel.call("close_panel", true)
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 4) 开宝箱战利品展示（朱砂匣） ----------------
	_fresh("camp_temple", "normal")
	inv.call("add_item", "trk_ch1_lone_lamp_shard", 1, true)
	inv.call("add_item", "chest_vermilion", 1, true)
	inv.call("add_item", "key_seal", 1, true)
	room = await _open_room("camp_temple", false)
	lc.call("open_chest", "chest_vermilion", "ch1")
	await _wait_real(0.18)
	await _save_shot("v8_3-chest-reward-popup.png", 4)
	var popup: Node = room.get("chest_reward_popup") as Node
	if popup != null:
		popup.call("dismiss")
	await _close_room(room)

	# ---------------- 5) 铸匠分解纯中文 ----------------
	_fresh("camp_temple", "normal")
	inv.call("add_item", "arm_ch1_grey_shirt", 4, true)
	inv.call("add_item", "wpn_ch1_nameless_sword", 3, true)
	room = await _open_room("camp_temple", false)
	var smith: Node = room.get("smith_menu") as Node
	smith.call("open_menu")
	await _wait_frames(4)
	smith.call("dismantle_commons")
	await _wait_frames(4)
	await _save_shot("v8_3-smith-salvage-cn.png", 4)
	smith.call("close_menu")
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 6) 序章 Boss 焚门守卫 9500 血 / 二阶段转场 ----------------
	_fresh("pro_04", "normal")
	room = await _open_room("pro_04", false)
	var boss: Node = room.get("active_boss") as Node
	var player2: Node = room.get("player") as Node
	if boss != null:
		room.call("engage_boss")
		boss.set("attack_damage", 0)
		player2.set("combat_enabled", true)
		player2.set("controls_enabled", true)
		player2.global_position = (boss as Node2D).global_position + Vector2(-80.0, 0.0)
		await _wait_frames(2)
		boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.52)), Vector2(20.0, 0.0), true, 1)
		await _wait_real(0.10)
		await _save_shot("v8_3-pro-boss.png", 3)
	await _close_room(room)

	# ---------------- 7) 按键设置：execute = V / Y（V8.3.1 热修；同步重拍 v8-precise-keybind-13） ----------------
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "gamepad")
	if st != null:
		st.call("dismiss_all")
	await _wait_frames(3)
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(6)
	title.call("open_settings")
	await _wait_frames(3)
	title.call("set_settings_tab", "keybind")
	await _wait_frames(6)
	var kb_panel: Node = title.call("get_keybind_panel") as Node
	if kb_panel != null:
		var ex_gp_btn: Button = kb_panel.call("get_row_button", "execute", "gamepad") as Button
		if ex_gp_btn != null:
			ex_gp_btn.grab_focus()
		await _wait_frames(4)
		await _save_shot("v8-execute-y-keybind.png", 4)
		var move_kb_btn: Button = kb_panel.call("get_row_button", "move_left", "kb_mouse") as Button
		if move_kb_btn != null:
			move_kb_btn.grab_focus()
		await _wait_frames(4)
		await _save_shot("v8-precise-keybind-13.png", 4)
	title.call("close_settings")
	title.queue_free()
	await _wait_frames(4)

	_restore_user_files()
	ics.call("reset_defaults")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	await _wait_frames(2)
	print("=== CAPTURE_V8_3 DONE ===")
	quit(0)
