extends SceneTree
## 《墨劫》V9 多武器攻击模板实机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/：
## - v9-sword-slash.png：长剑·水墨剑弧
## - v9-spear-thrust.png：长枪·窄长枪芒突刺
## - v9-greatsword-armor.png：大剑·巨弧+霸体金边
## - v9-hammer-cleave.png：锤子·沉重锤弧
## - v9-ranged-dart-projectile.png：暗器·飞镖寒光与水墨弹道
## - v9-inventory-weapon-detail.png：行囊武器详情（武器种类/连击段数/攻速/范围/品质亮框）
## - v9-gm-test-pack.png：F1 GM「发放 5 类武器测试包」界面
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9.gd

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
var inv: Node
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


func _save_shot(filename: String, settle_frames: int = 2) -> void:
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


func _fresh(room_id: String) -> void:
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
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
	await _wait_frames(5)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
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


func _equip(item_id: String) -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")


func _spawn_dummy(room: Node, x: float, y: float = 230.0) -> Node:
	var cfg: Dictionary = {
		"id": "v9_cap_dummy", "name": "试招墨影", "tier": "common", "archetype": "melee",
		"max_hp": 99999, "max_poise": 99999.0, "attack_damage": 1, "xp_reward": 10, "x": x, "y": y,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = Vector2(x, y)
	mob.set_physics_process(false)
	mob.set("current_hp", 99999)
	return mob


func _capture_weapon_attack(room: Node, item_id: String, filename: String, dummy_dx: float, wait_active_frames: int, projectile_shot: bool = false) -> void:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)
	_equip(item_id)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("ink_intent", 100.0)
	var player: Node2D = room.get("player") as Node2D
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	player.global_position = Vector2(176.0, 230.0)
	player.velocity = Vector2.ZERO
	player.call("set_facing", 1)
	await _wait_physics(5)
	var dummy: Node = _spawn_dummy(room, 176.0 + dummy_dx, 230.0)
	await _wait_physics(2)
	player.call("_queue_attack", "light", 0)
	# 等待进入 active 阶段（VFX 已生成）再定格
	var guard: int = 0
	while str(player.call("get_attack_phase")) != "active" and guard < 40:
		await physics_frame
		guard += 1
	if projectile_shot:
		# 暗器：等弹道飞出约 8 帧，保证镖身/墨尾/出手寒光/试靶同框
		for _f in range(8):
			await physics_frame
	else:
		for _f in range(wait_active_frames):
			await physics_frame
	Engine.time_scale = 1.0
	await _save_shot(filename, 1)
	player.call("_finish_attack")
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	if dummy != null and is_instance_valid(dummy):
		dummy.queue_free()
	await _wait_frames(2)


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	_backup_user_files()
	_clean_user_saves()

	# ---- 1~5. 5 类武器实机招式/刀光/弹道截图 ----
	var room: Node = await _open_room("ch1_01")
	await _capture_weapon_attack(room, "wpn_v9_crimson_sword", "v9-sword-slash.png", 46.0, 2)
	await _capture_weapon_attack(room, "wpn_ch1_patrol_spear", "v9-spear-thrust.png", 74.0, 1)
	await _capture_weapon_attack(room, "wpn_ch1_xuanmo_greatsword", "v9-greatsword-armor.png", 54.0, 3)
	await _capture_weapon_attack(room, "wpn_ch1_warhammer", "v9-hammer-cleave.png", 48.0, 3)
	await _capture_weapon_attack(room, "wpn_v9_crimson_dart", "v9-ranged-dart-projectile.png", 118.0, 2, true)

	# ---- 6. 行囊武器详情（武器种类/连击段数/攻速/范围/品质亮框） ----
	var camp: Node = await _open_room("camp_temple")
	for wid in ["wpn_ch1_nameless_sword", "wpn_ch1_bamboo_blade", "wpn_ch1_patrol_spear", "wpn_ch1_xuanmo_greatsword", "wpn_v9_mountain_hammer", "wpn_v9_frost_dart", "wpn_v9_crimson_sword", "wpn_v9_crimson_spear", "wpn_v9_crimson_axe", "wpn_v9_crimson_dart"]:
		inv.call("add_item", wid, 1, true)
	var panel: Node = camp.get("inventory_panel") as Node
	panel.call("open_panel")
	await _wait_frames(4)
	var entries: Array = inv.call("get_tab_entries", "equipment") as Array
	var target_entry: Dictionary = {}
	var target_idx: int = 0
	for i in range(entries.size()):
		var e: Dictionary = entries[i] as Dictionary
		if str(e.get("item_id", "")) == "wpn_v9_crimson_dart":
			target_entry = e
			target_idx = i
			break
	if target_entry.is_empty() and not entries.is_empty():
		target_entry = entries[0] as Dictionary
	if not target_entry.is_empty():
		panel.call("_on_cell_left_clicked", target_entry)
		await _wait_frames(3)
	await _save_shot("v9-inventory-weapon-detail.png", 2)
	panel.call("close_panel", true)
	await _wait_frames(2)

	# ---- 7. F1 GM 面板「发放 5 类武器测试包」 ----
	var dbg: Node = camp.get("debug_panel") as Node
	if dbg != null:
		gs.set("ink_intent", 0.0)
		var res: Dictionary = dbg.call("grant_weapon_test_pack") as Dictionary
		print("[CAP] weapon test pack granted=%d ink=%.1f" % [(res.get("granted", []) as Array).size(), float(gs.get("ink_intent"))])
		dbg.call("open_panel")
		await _wait_frames(4)
		await _save_shot("v9-gm-test-pack.png", 2)
		dbg.call("close_panel")
		await _wait_frames(2)

	await _close_room(camp)
	await _close_room(room)
	_restore_user_files()
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	print("[CAP] V9 capture done")
	quit(0)
