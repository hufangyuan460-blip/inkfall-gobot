extends SceneTree
## 《墨劫》V8.1 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/ 下：
## v8_1-ui-title.png / v8_1-ui-save-slots.png / v8_1-delete-confirm-gamepad.png /
## v8_1-pause-full.png / v8_1-pause-full-small.png / v8_1-pause-save-disabled.png /
## v8_1-camp-lamp-glow.png / v8_1-ui-inventory.png / v8_1-ui-skillboard.png /
## v8_1-ui-shrine.png / v8_1-ui-smith.png / v8_1-teleport-locked.png /
## v8_1-boss-whiteflash-cleared.png / v8_1-prologue-hint.png
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v8_1.gd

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
var ov: Node
var ics: Node
var am: Node
var ask: Node
var inv: Node
var _backups: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _push_joy_tap(button_index: int) -> void:
	root.push_input(_joy_button_event(button_index, true))
	await _wait_frames(1)
	root.push_input(_joy_button_event(button_index, false))
	await _wait_frames(2)


func _joy_button_event(idx: int, pressed: bool = true) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = idx as JoyButton
	e.pressed = pressed
	e.pressure = 1.0 if pressed else 0.0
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


func _save_shot(filename: String, settle_frames: int = 3) -> void:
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


func _open_room(room_id: String, spawn_key: String = "default", reset_state: bool = true) -> Node:
	if reset_state:
		_fresh(room_id)
	else:
		gs.call("set_current_room", room_id)
		gs.set("pending_spawn_key", spawn_key)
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


func _find_button_by_text(node: Node, text: String) -> Button:
	if node is Button and (node as Button).text == text:
		return node as Button
	for c in node.get_children():
		var r: Button = _find_button_by_text(c, text)
		if r != null:
			return r
	return null


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await _wait_frames(4)
	_backup_user_files()
	_clean_user_saves()
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	ics = root.get_node("InputConfigSystem")
	am = root.get_node("AudioManager")
	ask = root.get_node("ActiveSkillSystem")
	inv = root.get_node("InventorySystem")
	ics.load_bindings()
	ics.reset_defaults()
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)

	await _shot_title_and_slots()
	await _shot_pause_and_save_disabled()
	await _shot_camp_lamp_glow()
	await _shot_camp_ui_panels()
	await _shot_teleport_locked()
	await _shot_boss_whiteflash_cleared()
	await _shot_prologue_hint()

	_clean_user_saves()
	_restore_user_files()
	root.size = Vector2i(1440, 810)
	Engine.time_scale = 1.0
	print("[CAPTURE_V8_1] DONE")
	quit(0)


func _shot_title_and_slots() -> void:
	gs.call("start_new_save_in_slot", 1)
	gs.call("set_current_room", "ch1_04")
	gs.set("level", 5)
	gs.call("set_difficulty", "hard", "title")
	gs.set("playtime_seconds", 631.0)
	gs.call("save_to_slot", 1)
	gs.call("start_new_save_in_slot", 2)
	gs.call("set_current_room", "pro_03")
	gs.set("level", 2)
	gs.call("set_difficulty", "story", "title")
	gs.set("playtime_seconds", 184.0)
	gs.call("save_to_slot", 2)
	gs.call("delete_save_slot", 3)
	gs.set("active_save_slot", 1)
	st.call("dismiss_all")
	await _wait_frames(2)
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	title.set("auto_navigate_on_slot_press", false)
	root.add_child(title)
	await _wait_frames(8)
	st.call("dismiss_all")
	(title.get_node("CenterMenu/VBox/BtnStart") as Button).grab_focus()
	await _wait_frames(4)
	await _save_shot("v8_1-ui-title.png", 3)
	title.call("open_save_slots")
	await _wait_real(0.35)
	title.call("focus_slot_card", 1)
	await _wait_frames(4)
	await _save_shot("v8_1-ui-save-slots.png", 3)
	# 手柄删档二次确认焦点态
	ics.simulate_device_input("gamepad")
	await _wait_frames(2)
	title.call("request_delete_slot", 2)
	await _wait_frames(3)
	await _push_joy_tap(JOY_BUTTON_DPAD_RIGHT)
	await _wait_frames(3)
	await _save_shot("v8_1-delete-confirm-gamepad.png", 3)
	await _push_joy_tap(JOY_BUTTON_B)
	await _wait_frames(2)
	title.queue_free()
	await _wait_frames(3)
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)


func _shot_pause_and_save_disabled() -> void:
	# 正常暂停面板（完整底边）：在营地打开并聚焦最低端按钮
	ics.simulate_device_input("kb_mouse")
	var camp: Node = await _open_room("camp_temple", "default", true)
	var hud: Node = camp.get("hud") as Node
	hud.call("toggle_pause")
	await _wait_frames(4)
	var panel: Control = hud.call("get_pause_panel") as Control
	var btn_title: Button = _find_button_by_text(panel, "返回标题")
	if btn_title != null:
		btn_title.grab_focus()
		await _wait_frames(4)
	st.call("dismiss_all")
	await _save_shot("v8_1-pause-full.png", 3)
	hud.call("toggle_pause")
	await _wait_frames(2)
	await _close_room(camp)

	# 小窗口 1024×576 暂停面板完整底边
	root.size = Vector2i(1024, 576)
	await _wait_frames(3)
	camp = await _open_room("camp_temple", "default", true)
	hud = camp.get("hud") as Node
	hud.call("toggle_pause")
	await _wait_frames(4)
	panel = hud.call("get_pause_panel") as Control
	btn_title = _find_button_by_text(panel, "返回标题")
	if btn_title != null:
		btn_title.grab_focus()
		await _wait_frames(4)
	st.call("dismiss_all")
	await _save_shot("v8_1-pause-full-small.png", 3)
	hud.call("toggle_pause")
	await _wait_frames(2)
	await _close_room(camp)
	root.size = Vector2i(1440, 810)
	await _wait_frames(3)

	# Boss 战中暂停：存档按钮置灰 + 「劫战未歇，不可落灯」
	var room_b: Node = await _open_room("pro_04", "default", true)
	room_b.call("engage_boss")
	await _wait_frames(4)
	hud = room_b.get("hud") as Node
	hud.call("toggle_pause")
	await _wait_frames(4)
	panel = hud.call("get_pause_panel") as Control
	var quick_btn: Button = hud.get("_btn_pause_quick_save") as Button
	if quick_btn != null:
		quick_btn.grab_focus()
		await _wait_frames(4)
	st.call("dismiss_all")
	await _save_shot("v8_1-pause-save-disabled.png", 3)
	hud.call("toggle_pause")
	await _wait_frames(2)
	await _close_room(room_b)


func _shot_camp_lamp_glow() -> void:
	ics.simulate_device_input("kb_mouse")
	var room: Node = await _open_room("camp_temple", "default", true)
	var player: Node = room.get("player") as Node
	var lamp: Node = room.get("shrine_lamp") as Node
	(player as Node2D).global_position = (lamp as Node2D).global_position + Vector2(78.0, 0.0)
	player.call("set_facing", -1)
	player.call("clear_all_inputs")
	gs.set("current_hp", gs.get("max_hp") as int)
	st.call("dismiss_all")
	await _wait_frames(12)
	st.call("dismiss_all")
	await _save_shot("v8_1-camp-lamp-glow.png", 3)
	await _close_room(room)


func _shot_camp_ui_panels() -> void:
	var camp: Node = await _open_room("camp_temple", "default", true)
	gs.call("add_item", "wpn_ch1_bamboo_blade", 1)
	gs.call("add_item", "arm_ch1_stop_raincoat", 1)
	gs.call("add_item", "ink_crystal", 12)
	await _wait_frames(3)
	var inv_panel: Node = camp.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v8_1-ui-inventory.png", 3)
	inv_panel.call("close_panel")
	await _wait_frames(3)

	var sb_panel: Node = camp.get("skill_board_panel") as Node
	sb_panel.call("open_panel")
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v8_1-ui-skillboard.png", 3)
	sb_panel.call("close_panel")
	await _wait_frames(3)

	var smenu: Node = camp.get("shrine_menu") as Node
	smenu.call("open_menu", "rest")
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v8_1-ui-shrine.png", 3)
	smenu.call("close_menu")
	await _wait_frames(3)

	var smith: Node = camp.get("smith_menu") as Node
	smith.call("open_menu")
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v8_1-ui-smith.png", 3)
	smith.call("close_menu")
	await _wait_frames(3)
	await _close_room(camp)


func _shot_teleport_locked() -> void:
	# 新档仅点亮营地引魂灯：传送页只列已点亮节点，绝不列出第一章一～四
	gs.call("start_new_save_in_slot", 3)
	gs.call("set_current_room", "camp_temple")
	var room: Node = await _open_room("camp_temple", "default", false)
	var smenu: Node = room.get("shrine_menu") as Node
	smenu.call("open_menu", "teleport")
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v8_1-teleport-locked.png", 3)
	smenu.call("close_menu")
	await _wait_frames(2)
	await _close_room(room)
	gs.call("delete_save_slot", 3)


func _shot_boss_whiteflash_cleared() -> void:
	# 最高难度焚门守卫连续 5 次非致死处决后恢复正常颜色/AI（不白闪罚站）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "nightmare", "title")
	gs.set("difficulty_id", "nightmare")
	gs.call("set_current_room", "pro_04")
	var room: Node = await _open_room("pro_04", "default", false)
	room.call("engage_boss")
	await _wait_frames(4)
	var boss: Node = room.get("active_boss") as Node
	var player: Node = room.get("player") as Node
	boss.set("current_hp", int(boss.get("max_hp")))
	boss.set("phase", 1)
	for _i in range(5):
		boss.call("receive_execution", 1)
	(player as Node2D).global_position = (boss as Node2D).global_position + Vector2(-96.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	await _wait_frames(24)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	st.call("dismiss_all")
	await _save_shot("v8_1-boss-whiteflash-cleared.png", 3)
	await _close_room(room)


func _shot_prologue_hint() -> void:
	ics.simulate_device_input("kb_mouse")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.call("set_current_room", "pro_02")
	var room: Node = await _open_room("pro_02", "default", false)
	var player: Node = room.get("player") as Node
	var enemies: Array = []
	var by_id: Variant = room.get("_enemy_nodes_by_id")
	if by_id is Dictionary:
		for k in (by_id as Dictionary).keys():
			var n: Variant = (by_id as Dictionary)[k]
			if n != null and is_instance_valid(n):
				enemies.append(n)
	if not enemies.is_empty():
		var m: Node2D = enemies[0] as Node2D
		(player as Node2D).global_position = m.global_position + Vector2(-92.0, 0.0)
		player.call("set_facing", 1)
		player.call("clear_all_inputs")
		await _physics_frames(6)
	gs.call("request_prologue_guide", "attack", "遇敌！{gc:light_attack} 挥剑斩击 · 破敌势", 8.0)
	await _wait_frames(4)
	st.call("dismiss_all")
	await _save_shot("v8_1-prologue-hint.png", 3)
	await _close_room(room)


func _physics_frames(n: int) -> void:
	for _i in range(n):
		await physics_frame
