extends SceneTree
## 《墨劫》V8 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/ 下：
## v8-precise-title.png / v8-precise-save-slots.png / v8-precise-camp-npcs.png /
## v8-precise-skill-wheel.png / v8-precise-skill-iframe.png / v8-precise-keybind-13.png /
## v8-precise-boss-save-lamp.png / v8-precise-boss-mechanics.png / v8-precise-save-menu.png /
## v8-precise-prologue-clean.png
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v8_precise.gd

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
	if FileAccess.file_exists("user://inkfall_input_bindings.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://inkfall_input_bindings.json"))
	ics.load_bindings()
	ics.reset_defaults()
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)

	await _shot_title_and_slots()
	await _shot_camp_npcs()
	await _shot_skill_wheel_and_iframe()
	await _shot_keybind_13()
	await _shot_boss_lamp_and_mechanics()
	await _shot_save_menu()
	await _shot_prologue_clean()

	_clean_user_saves()
	_restore_user_files()
	Engine.time_scale = 1.0
	print("[CAPTURE_V8_PRECISE] DONE")
	quit(0)


func _shot_title_and_slots() -> void:
	# 预置一个真实有档槽位，另一槽留空，供标题/3 槽位选择页展示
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
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(8)
	st.call("dismiss_all")
	(title.get_node("CenterMenu/VBox/BtnStart") as Button).grab_focus()
	await _wait_frames(4)
	await _save_shot("v8-precise-title.png", 3)
	st.call("dismiss_all")
	title.call("open_save_slots")
	await _wait_real(0.35)
	title.call("focus_slot_card", 1)
	await _wait_frames(4)
	await _save_shot("v8-precise-save-slots.png", 3)
	title.queue_free()
	await _wait_frames(3)


func _shot_camp_npcs() -> void:
	ics.simulate_device_input("kb_mouse")
	var room: Node = await _open_room("camp_temple", "default", true)
	var player: Node = room.get("player") as Node
	(player as Node2D).global_position = Vector2(306.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("current_hp", gs.get("max_hp") as int)
	st.call("dismiss_all")
	await _wait_frames(6)
	await _save_shot("v8-precise-camp-npcs.png", 3)
	await _close_room(room)


func _shot_skill_wheel_and_iframe() -> void:
	var room: Node = await _open_room("camp_temple", "default", true)
	var player: Node = room.get("player") as Node
	(player as Node2D).global_position = Vector2(204.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	# 切换手柄设备 glyph 展示 RT+方向组合键
	ics.simulate_device_input("gamepad")
	await _wait_frames(4)
	st.call("dismiss_all")
	player.call("open_skill_wheel")
	await _wait_frames(5)
	await _save_shot("v8-precise-skill-wheel.png", 3)
	player.call("close_skill_wheel")
	await _wait_frames(3)
	player.call("clear_all_inputs")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	player.call("try_cast_active_skill", 0)
	await _wait_frames(2)
	await _save_shot("v8-precise-skill-iframe.png", 2)
	player.call("clear_all_inputs")
	await _wait_frames(2)
	await _close_room(room)
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)


func _shot_keybind_13() -> void:
	ics.simulate_device_input("kb_mouse")
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(6)
	title.call("open_settings")
	await _wait_frames(3)
	title.call("set_settings_tab", "keybind")
	await _wait_frames(6)
	await _save_shot("v8-precise-keybind-13.png", 3)
	title.call("close_settings")
	title.queue_free()
	await _wait_frames(3)


func _shot_boss_lamp_and_mechanics() -> void:
	gs.set("active_save_slot", 1)
	var room: Node = await _open_room("ch1_04", "default", true)
	var player: Node = room.get("player") as Node
	var lamp: Node = room.get("boss_checkpoint_lamp") as Node
	var boss: Node = room.get("active_boss") as Node
	# 预置存档槽 1 用于存档点菜单展示
	gs.set("playtime_seconds", 120.0)
	gs.call("save_to_slot", 1)
	(player as Node2D).global_position = (lamp as Node2D).global_position + Vector2(18.0, 0.0)
	player.call("set_facing", -1)
	player.call("clear_all_inputs")
	await _wait_frames(4)
	lamp.call("set_player_near", true)
	await _wait_frames(4)
	await _save_shot("v8-precise-boss-save-lamp.png", 3)
	# 存档点交互打开菜单（保存/读取三槽位）
	if bool(lamp.call("try_interact")):
		await _wait_frames(5)
		var sm: Node = room.get("save_menu") as Node
		if sm != null:
			await _save_shot("v8-precise-save-menu.png", 3)
			sm.call("close_menu")
			await _wait_frames(3)
	# 墨蛟机制实机：二阶段碎栏收窄 → 横扫墨浪弹幕 + 墨雾潜行地面涟漪预警
	(player as Node2D).global_position = Vector2(360.0, 230.0)
	(boss as Node2D).global_position = Vector2(392.0, 230.0)
	boss.call("set_facing", -1) if boss.has_method("set_facing") else boss.call("_set_facing", -1)
	await _wait_frames(3)
	room.call("engage_boss")
	await _wait_frames(2)
	boss.set("attack_damage", 0)
	boss.set("phase", 2)
	boss.set("arena_left", 168.0)
	boss.set("arena_right", 792.0)
	room.call("_shatter_bridge_rails")
	room.call("_rebuild_boss_barriers", 168.0, 792.0, true)
	boss.set("_state", 0)
	boss.set("_state_timer", 4.0)
	boss.call("start_sweep_wave")
	await _wait_frames(8)
	boss.call("start_mist_submerge")
	await _wait_frames(7)
	st.call("dismiss_all")
	await _save_shot("v8-precise-boss-mechanics.png", 2)
	await _close_room(room)


func _shot_save_menu() -> void:
	# 已在 Boss 存档点截图阶段生成 save-menu；此函数保留作为备用（若文件缺失则补拍）
	if FileAccess.file_exists(ProjectSettings.globalize_path(OUT_REL + "v8-precise-save-menu.png")):
		return
	var room: Node = await _open_room("camp_temple", "default", true)
	gs.call("save_to_slot", 1)
	var sm: Node = room.get("save_menu") as Node
	sm.call("open_menu", "pause", 1)
	await _wait_frames(5)
	await _save_shot("v8-precise-save-menu.png", 3)
	sm.call("close_menu")
	await _wait_frames(2)
	await _close_room(room)


func _shot_prologue_clean() -> void:
	ics.simulate_device_input("kb_mouse")
	var room: Node = await _open_room("pro_01", "default", true)
	var player: Node = room.get("player") as Node
	player.call("clear_all_inputs")
	await _wait_frames(5)
	st.call("dismiss_all")
	await _save_shot("v8-precise-prologue-clean.png", 3)
	await _close_room(room)
