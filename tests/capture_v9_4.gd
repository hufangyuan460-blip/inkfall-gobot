extends SceneTree
## 《墨劫》V9.4 / T-035 实机渲染截图脚本（1440×810 → artifacts/screenshots/）：
## - v9_4-hammer-mount.png：主角手持镇阶重锤（WeaponMount + WeaponSprite NEAREST + 品质微光）
## - v9_4-spear-mount.png：主角手持长枪实机对比（明显更长比例）
## - v9_4-sword-mount / greatsword / axe / dart-mount.png：其余 4 类武器手持外观（5 类对比）
## - v9_4-hammer-swing.png：重锤第 2 段过顶砸地挥舞/墨弧/震荡命中瞬间
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_4.gd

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
var inv: Node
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
	var end_ms: int = Time.get_ticks_msec() + maxi(1, int(round(sec * 1000.0)))
	while Time.get_ticks_msec() < end_ms:
		await process_frame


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


func _open_room(room_id: String, reset_journey: bool = false) -> Node:
	if reset_journey:
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(6)
	gs.call("reset_all_time_scale_and_pause", "capture_open")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
	current_scene = null
	await _wait_frames(3)
	gs.call("reset_all_time_scale_and_pause", "capture_close")


func _equip(item_id: String) -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")


func _place_player(room_node: Node, x: float, y: float = 230.0, facing: int = 1) -> Node:
	var player_node: Node = room_node.get("player") as Node
	player_node.set("controls_enabled", false)
	player_node.set("combat_enabled", true)
	player_node.call("clear_all_inputs")
	(player_node as Node2D).global_position = Vector2(x, y)
	(player_node as Node2D).set("velocity", Vector2.ZERO)
	player_node.call("set_facing", facing)
	await _wait_frames(18)
	return player_node


func _spawn_dummy(room: Node, x: float, y: float = 230.0) -> Node:
	var cfg: Dictionary = {
		"id": "v94_cap_dummy", "name": "试招墨影", "tier": "common", "archetype": "melee",
		"max_hp": 99999, "max_poise": 99999.0, "attack_damage": 1, "xp_reward": 10, "x": x, "y": y,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = Vector2(x, y)
	mob.set_physics_process(false)
	mob.set("current_hp", 99999)
	mob.set("current_poise", 99999.0)
	await _wait_frames(2)
	return mob


func _capture_mount(room: Node, item_id: String, filename: String) -> void:
	_equip(item_id)
	var player: Node = await _place_player(room, 520.0, 230.0, 1)
	gs.call("reset_all_time_scale_and_pause", "capture_pose")
	await _wait_physics(3)
	await _wait_frames(4)
	await _save_shot(filename, 2)
	var info: Dictionary = player.call("get_mount_runtime_state") as Dictionary
	print("[MOUNT] %s type=%s sprite=%s scale=%.2f quality=%d" % [filename, str(info.get("template_type_id", "")), str(info.get("sprite_path", "")), float(info.get("mount_scale", 0.0)), int(info.get("quality_level", 0))])


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	inv = root.get_node("InventorySystem")
	ics = root.get_node("InputConfigSystem")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_player_hp", int(gs.get("max_hp")))
	gs.call("refill_stamina")
	gs.call("refill_ink_intent")

	var room: Node = await _open_room("ch1_01", false)
	await _place_player(room, 520.0, 230.0, 1)
	if st != null:
		st.call("dismiss_all")

	# 6 类手持外观实机截图（重锤 vs 长枪为核心对比）
	await _capture_mount(room, "wpn_ch1_warhammer", "v9_4-hammer-mount.png")
	await _capture_mount(room, "wpn_v9_crimson_spear", "v9_4-spear-mount.png")
	await _capture_mount(room, "wpn_v9_crimson_sword", "v9_4-sword-mount.png")
	await _capture_mount(room, "wpn_ch1_xuanmo_greatsword", "v9_4-greatsword-mount.png")
	await _capture_mount(room, "wpn_v9_crimson_hammer", "v9_4-hammer_hammer-mount.png")
	await _capture_mount(room, "wpn_v9_crimson_dart", "v9_4-dart-mount.png")

	# 重锤第 2 段过顶砸地挥舞/震荡命中瞬间
	_equip("wpn_ch1_warhammer")
	var player: Node = await _place_player(room, 520.0, 230.0, 1)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	player.set("_combo_step", 1)
	gs.set("ink_intent", 100.0)
	await _wait_physics(3)
	var dummy: Node = await _spawn_dummy(room, 520.0 + 190.0, 230.0)
	await _wait_physics(2)
	if st != null:
		st.call("dismiss_all")
	player.call("_queue_attack", "light", 0)
	var captured: bool = false
	for _f in range(60):
		await physics_frame
		if str(player.call("get_attack_phase")) == "active":
			captured = true
			break
	# 目标置于近战框外：保留干净 exhortation-free 的挥舞/墨弧画面，不让暴击文字遮住锤面
	for _af in range(4):
		await physics_frame
		gs.call("cancel_hitstop")
		if str(player.call("get_attack_phase")) != "active":
			break
	await _save_shot("v9_4-hammer-swing.png", 1)
	print("[SWING] captured=%s (swing frame, far dummy so no hit text overlays hammer head)" % str(captured))
	player.call("_finish_attack")
	if dummy != null and is_instance_valid(dummy):
		dummy.queue_free()
	await _wait_frames(2)
	await _close_room(room)
	gs.call("start_new_journey")
	_restore_user_files()
	ics.call("reset_defaults")
	print("=== CAPTURE_V9_4 DONE ===")
	quit(0)
