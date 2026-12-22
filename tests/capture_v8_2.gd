extends SceneTree
## 《墨劫》V8.2 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/：
## - v8_2-parry-poise.png：墨蛟被完美弹反后黄条明显扣除 / PARRY_STAGGER / 玩家墨意恢复
## - v8_2-shortcut-open.png：已解锁捷径门无阻挡双向通行（发光开启态 + 前往提示）
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v8_2.gd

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
	var inst: Node = (load("res://scenes/stages/StageScene.tscn") as PackedScene).instantiate()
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
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.reset_defaults()
	if DisplayServer.get_name() == "headless":
		printerr("[SHOT] capture_v8_2 需要真机窗口（勿用 --headless）")
		_restore_user_files()
		quit(1)
		return
	root.size = Vector2i(1440, 810)

	# 1) 完美弹反后黄条明显扣除 / PARRY_STAGGER + 玩家墨意回复
	_fresh("ch1_04", "normal")
	var room: Node = await _open_room("ch1_04", false)
	var player: Node = room.get("player") as Node
	var boss: Node = room.get("active_boss") as Node
	room.call("engage_boss")
	await _wait_frames(3)
	boss.set("attack_damage", 0)
	boss.set("_state", 0)
	boss.set("_state_timer", 5.0)
	(room.get("player") as Node2D).global_position = (boss as Node2D).global_position + Vector2(-118.0, 0.0)
	player.set("controls_enabled", false)
	player.set("combat_enabled", true)
	gs.set("stamina", 18.0)
	gs.set("ink_intent", 10.0)
	player.set("_last_parry_reward_ms", -100000)
	await _wait_frames(3)
	am.call("clear_boss_slot_log")
	player.call("_trigger_perfect_deflect", "parry", boss, 150.0)
	await _wait_frames(2)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _wait_real(0.08)
	Engine.time_scale = 1.0
	await _save_shot("v8_2-parry-poise.png", 2)
	await _close_room(room)

	# 2) 已解锁捷径门（发光 + 双向可通行 + 前往提示）
	_fresh("ch1_01", "normal")
	room = await _open_room("ch1_01", false)
	var gates: Array = room.get("shortcut_gates") as Array
	player = room.get("player") as Node
	if not gates.is_empty():
		var gate: Node = gates[0] as Node
		for en in get_nodes_in_group("enemies"):
			if en != null and is_instance_valid(en):
				(en as Node).set_physics_process(false)
				(en as Node).set("_alerted", false)
		(player as Node2D).global_position = (gate as Node2D).global_position + Vector2(-28.0, 0.0)
		gate.call("set_player_near", true, (player as Node2D).global_position.x)
		await _wait_physics(2)
		gate.call("try_interact_from_side", -1)
		await _wait_physics(2)
		gate.call("set_player_near", true, (player as Node2D).global_position.x)
		await _wait_frames(4)
		await _save_shot("v8_2-shortcut-open.png", 3)
	await _close_room(room)

	_restore_user_files()
	ics.call("reset_defaults")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	await _wait_frames(2)
	print("=== CAPTURE_V8_2 DONE ===")
	quit(0)
