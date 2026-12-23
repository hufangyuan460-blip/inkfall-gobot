extends SceneTree
## 《墨劫》V9.2 / T-033 实机渲染截图脚本（非 headless，1440×810 → artifacts/screenshots/）：
## - v9_2-hud-compact.png：暗墨古铜五区紧凑 HUD（左上状态坞/右上贴边小地图+资源条/左下葫芦方槽/右下四技能方槽）
## - v9_2-hud-interact-prompt.png：交互提示浮于主角头顶上方安全位置不遮角色身体
## - v9_2-stele-locked.png / v9_2-stele-lit.png：camp_temple 同一机位传送石碑双态（暗石冷灰符文 vs 暖琥珀发光符文 + 顶部悬浮菱形印 + 呼吸光 + 余烬）
## - v9_2-prologue-stele-pair.png：序章 pro_03 原旧捷径铁门位置替换为序章内部配对石碑（已激活亮态）
## - v9_2-shortcut-steles-ch1.png：ch1_01 原回荒灯亭铁门位置替换为配对石碑（ch1_01_lamp_pair 点亮 + 邻近 V9.1 石碑锁闭对比）
## - v9_2-shortcut-stele-ch1_03.png：ch1_03 原古渡短捷径铁门位置替换为配对石碑（ch1_03_ferry_pair 点亮）
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_2.gd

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
var router: Node
var ask: Node
var ics: Node
var _backups: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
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


func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemies"):
		if e != null and is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)


func _open_room(room_id: String, reset_journey: bool = true, start_room: String = "") -> Node:
	if reset_journey:
		gs.call("start_new_journey", start_room)
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(5)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _clear_enemies()
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room_node: Node) -> void:
	if room_node != null and is_instance_valid(room_node) and not room_node.is_queued_for_deletion():
		room_node.queue_free()
	if current_scene != null and is_instance_valid(current_scene) and not current_scene.is_queued_for_deletion():
		current_scene.queue_free()
	current_scene = null
	await _wait_frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
	await _wait_real(0.1)


func _place_player(room_node: Node, x: float, y: float = 230.0, facing: int = 1) -> Node:
	var player_node: Node = room_node.get("player") as Node
	player_node.set("controls_enabled", false)
	player_node.call("clear_all_inputs")
	(player_node as Node2D).global_position = Vector2(x, y)
	(player_node as Node2D).set("velocity", Vector2.ZERO)
	player_node.call("set_facing", facing)
	await _wait_frames(4)
	return player_node


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	router = root.get_node("SceneRouter")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")
	Engine.time_scale = 1.0

	# ---------- 1. 满配测试号：紧凑五区 HUD（Lv.15 / 6 残卷 / 行囊数量 / 4 墨技 / 葫芦 5） ----------
	gs.call("start_new_journey")
	var camp_seed: Node = await _open_room("camp_temple", false)
	var dbg: Node = camp_seed.get("debug_panel") as Node
	if dbg != null:
		dbg.call("load_preset_maxed")
		await _wait_frames(3)
	gs.call("set_player_hp", 96)
	gs.call("add_ink_intent", 0.0)
	gs.call("refill_stamina")
	await _wait_frames(3)
	await _close_room(camp_seed)
	gs.call("set_current_room", "ch1_01")
	var room_hud: Node = await _open_room("ch1_01", false)
	await _place_player(room_hud, 520.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.75)
	await _save_shot("v9_2-hud-compact.png")

	# ---------- 2. 交互提示浮于主角头顶上方安全位置（ch1_01 石碑） ----------
	var wp_hint: Node = room_hud.call("get_paired_warp_point", "ch1_01_lamp_pair", "a") as Node
	await _place_player(room_hud, (wp_hint as Node2D).global_position.x - 28.0, 230.0, 1)
	wp_hint.call("set_player_near", true)
	st.call("dismiss_all")
	await _wait_real(0.6)
	await _save_shot("v9_2-hud-interact-prompt.png")
	await _close_room(room_hud)

	# ---------- 3/4. 双态传送石碑（camp_temple 同一机位：锁闭暗石 → 激活暖琥珀 + 悬浮菱形印 + 呼吸光 + 余烬） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_camp: Node = await _open_room("camp_temple", false)
	var wp_b: Node = room_camp.call("get_paired_warp_point", "ch1_01_lamp_pair", "b") as Node
	var px_b: float = (wp_b as Node2D).global_position.x - 30.0
	await _place_player(room_camp, px_b, 230.0, 1)
	wp_b.call("set_player_near", true)
	st.call("dismiss_all")
	await _wait_real(0.55)
	await _save_shot("v9_2-stele-locked.png")
	wp_b.call("try_interact")
	await _wait_frames(4)
	st.call("dismiss_all")
	wp_b.call("set_player_near", true)
	await _wait_real(1.0)
	await _save_shot("v9_2-stele-lit.png")
	await _close_room(room_camp)

	# ---------- 5. 序章 pro_03 原旧捷径铁门位置 → 序章内部配对石碑（点亮态） ----------
	gs.call("start_new_journey", "pro_01")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("unlock_warp_pair", "pro_03_duanbi_pair", false)
	var room_pro: Node = await _open_room("pro_03", false)
	var wp_pro: Node = room_pro.call("get_paired_warp_point", "pro_03_duanbi_pair", "a") as Node
	await _place_player(room_pro, (wp_pro as Node2D).global_position.x - 30.0, 230.0, 1)
	wp_pro.call("set_player_near", true)
	st.call("dismiss_all")
	await _wait_real(0.8)
	await _save_shot("v9_2-prologue-stele-pair.png")
	await _close_room(room_pro)

	# ---------- 6. ch1_01 原回荒灯亭铁门位置 → 配对石碑（新 lamp pair 点亮 + 邻侧 V9.1 石碑锁闭对比） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("unlock_warp_pair", "ch1_01_lamp_pair", false)
	var room_ch1: Node = await _open_room("ch1_01", false)
	var wp_lamp: Node = room_ch1.call("get_paired_warp_point", "ch1_01_lamp_pair", "a") as Node
	await _place_player(room_ch1, (wp_lamp as Node2D).global_position.x - 34.0, 230.0, 1)
	wp_lamp.call("set_player_near", true)
	st.call("dismiss_all")
	await _wait_real(0.8)
	await _save_shot("v9_2-shortcut-steles-ch1.png")
	await _close_room(room_ch1)

	# ---------- 7. ch1_03 原古渡短捷径铁门位置 → 配对石碑（ch1_03_ferry_pair 点亮） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("unlock_warp_pair", "ch1_03_ferry_pair", false)
	var room_ch1_03: Node = await _open_room("ch1_03", false)
	var wp_ferry: Node = room_ch1_03.call("get_paired_warp_point", "ch1_03_ferry_pair", "a") as Node
	await _place_player(room_ch1_03, (wp_ferry as Node2D).global_position.x - 34.0, 230.0, 1)
	wp_ferry.call("set_player_near", true)
	st.call("dismiss_all")
	await _wait_real(0.8)
	await _save_shot("v9_2-shortcut-stele-ch1_03.png")
	await _close_room(room_ch1_03)

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
	gs.call("start_new_journey")
	_restore_user_files()
	print("=== CAPTURE_V9_2 DONE ===")
	quit(0)
