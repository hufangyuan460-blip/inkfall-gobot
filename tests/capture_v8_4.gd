extends SceneTree
## 《墨劫》V8.4 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/：
## - v8_4-wheel-freeze.png：真·全时停技能轮盘（SceneTree.paused）+ 时停喝葫芦反馈；
## - v8_4-gourd-ratio.png：nightmare 难度灯油葫芦 52% 回复比例（HUD/轮盘/反馈）；
## - v8_4-smith-focus.png：铸匠强化成功后焦点仍在原强化按钮；
## - v8_4-chest-toast-compact.png：右上角紧凑战利品 Toast（连续第二箱替换）；
## - v8_4-boss-autosave.png：Boss 门前自动存档提示 + 门前灯台/附近复活点。
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v8_4.gd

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
	gs.call("clear_pause_sources")
	await _wait_real(0.12)
	Engine.time_scale = 1.0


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
	if DisplayServer.get_name() == "headless":
		printerr("[SHOT] capture_v8_4 需要真机窗口（勿用 --headless）")
		quit(1)
		return
	_backup_user_files()
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	root.size = Vector2i(1440, 810)

	# ---------------- 1) 真·全时停技能轮盘 + 时停喝葫芦 ----------------
	_fresh("camp_temple", "normal")
	var room: Node = await _open_room("camp_temple", false, "normal")
	ics.call("simulate_device_input", "gamepad")
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	inv.call("add_item", "med_blood_pill", 2, true)
	gs.set("quick_consumable_index", 0)
	gs.call("refill_gourd")
	var player: Node = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	await _wait_frames(2)
	gs.call("set_player_hp", int(gs.get("max_hp")) - 62)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _wait_frames(3)
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _wait_real(0.12)
	await _save_shot("v8_4-wheel-freeze.png", 3)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 2) nightmare 难度葫芦 52% 比例（HUD + 轮盘提示 + 时停饮葫芦反馈） ----------------
	_fresh("camp_temple", "nightmare")
	room = await _open_room("camp_temple", false, "nightmare")
	ics.call("simulate_device_input", "gamepad")
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)
	gs.call("refill_gourd")
	player = room.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	await _wait_frames(2)
	gs.call("set_player_hp", int(gs.get("max_hp")) - 90)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	await _wait_frames(3)
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _wait_real(0.12)
	await _save_shot("v8_4-gourd-ratio.png", 3)
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 3) 铸匠强化后焦点仍在原强化按钮 ----------------
	_fresh("camp_temple", "normal")
	inv.call("add_item", "ink_crystal", 30, true)
	inv.call("add_item", "ink_jade_shard", 20, true)
	room = await _open_room("camp_temple", false, "normal")
	ics.call("simulate_device_input", "gamepad")
	var smith: Node = room.get("smith_menu") as Node
	smith.call("open_menu")
	await _wait_frames(5)
	var uid: String = str((inv.call("get_all_equipment_uids") as Array)[0])
	var btn: Button = smith.find_child("EnhanceBtn_%s" % uid, true, false) as Button
	if btn != null:
		btn.grab_focus()
		await _wait_frames(2)
		smith.call("enhance_uid", uid)
		await _wait_frames(4)
		smith.call("enhance_uid", uid)
		await _wait_frames(5)
	await _save_shot("v8_4-smith-focus.png", 4)
	smith.call("close_menu")
	await _wait_frames(2)
	await _close_room(room)

	# ---------------- 4) 右上角紧凑战利品 Toast（连续第二箱替换） ----------------
	_fresh("camp_temple", "normal")
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 1, true)
	inv.call("add_item", "chest_vermilion", 1, true)
	inv.call("add_item", "key_seal", 1, true)
	room = await _open_room("camp_temple", false, "normal")
	lc.call("open_chest", "chest_wood", "ch1")
	await _wait_real(0.12)
	lc.call("open_chest", "chest_vermilion", "ch1")
	await _wait_frames(4)
	await _save_shot("v8_4-chest-toast-compact.png", 4)
	var popup: Node = room.get("chest_reward_popup") as Node
	if popup != null:
		popup.call("dismiss")
	await _close_room(room)

	# ---------------- 5) Boss 门前自动存档提示 + 附近复活灯台 ----------------
	_fresh("ch1_04", "normal")
	room = await _open_room("ch1_04", false, "normal")
	var lamp: Node = room.get("boss_checkpoint_lamp") as Node
	var safe_pos: Vector2 = Vector2((lamp as Node2D).global_position.x + 18.0, 230.0)
	gs.call("auto_save_pre_boss", "ch1_04", safe_pos, "ch1_boss_mojia")
	await _wait_frames(3)
	await _save_shot("v8_4-boss-autosave.png", 3)
	await _close_room(room)

	_restore_user_files()
	ics.call("reset_defaults")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
	await _wait_frames(2)
	print("=== CAPTURE_V8_4 DONE ===")
	quit(0)
