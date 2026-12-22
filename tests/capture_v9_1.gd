extends SceneTree
## 《墨劫》V9.1 / T-032 实机渲染截图脚本（非 headless，1440×810 → artifacts/screenshots/）：
## - v9_1-point-a-locked.png：ch1_01 point_a 未连通暗淡锁闭态 + 靠近提示「需先在另一端开启」
## - v9_1-point-b-lit.png：ch1_03 按 E 开启 point_b 后暖琥珀点亮态 + 余烬/呼吸光
## - v9_1-warp-a-to-b.png：A→B 传送落地 ch1_03（落点=point_b.x+landing_offset_x）
## - v9_1-warp-b-to-a.png：B→A 传送落地 ch1_01（落点=point_a.x+landing_offset_x）
## - v9_1-minimap-ch1-locked.png：ch1 小地图（已探索 camp_temple/ch1_01、当前房高亮、引魂灯亮/暗、双端配对锁定标）
## - v9_1-minimap-ch1-connected.png：ch1 小地图（已连通两端暖琥珀亮标 + 配对虚线 + 多个已点亮引魂灯）
## - v9_1-minimap-prologue.png：序章 4 房节点小地图（pro_04 前哨灯未到达暗灰锁闭标）
## - v9_1-minimap-hidden-inventory.png：打开行囊全屏 UI → 小地图自动隐藏
## - v9_1-minimap-hidden-pause.png：打开暂停/设置 → 小地图自动隐藏
## - v9_1-minimap-no-overlap-chest-toast.png：开箱战利品 Toast 与小地图同屏且坐标不重叠
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_1.gd

const OUT_REL: String = "res://artifacts/screenshots/"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const PAIR_ID: String = "ch1_yidao_dukou_pair"

var dl: Node
var gs: Node
var st: Node
var router: Node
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


func _open_room(room_id: String, reset_journey: bool = true) -> Node:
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
	await _wait_frames(5)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(3)
	st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room) and not room.is_queued_for_deletion():
		room.queue_free()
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


func _place_player(room: Node, x: float, y: float = 230.0, facing: int = 1) -> Node:
	var player: Node = room.get("player") as Node
	player.set("controls_enabled", false)
	player.call("clear_all_inputs")
	(player as Node2D).global_position = Vector2(x, y)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", facing)
	await _wait_frames(4)
	return player


func _interact_key() -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = 0
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = true
	return e


func _wait_transition_done() -> void:
	for _i in range(400):
		if not bool(router.get("is_transitioning")):
			break
		await process_frame
	await _wait_frames(2)


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	router = root.get_node("SceneRouter")
	_backup_user_files()
	_clean_user_saves()
	Engine.time_scale = 1.0

	# ---------- 1. point_a 未连通暗淡锁闭态（ch1_01） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "camp_temple")
	gs.call("set_current_room", "ch1_01")
	var room_a: Node = await _open_room("ch1_01", false)
	var wp_a: Node = room_a.call("get_paired_warp_point", PAIR_ID, "a") as Node
	await _place_player(room_a, (wp_a as Node2D).global_position.x - 28.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.55)
	await _save_shot("v9_1-point-a-locked.png")
	await _close_room(room_a)

	# ---------- 2. point_a 点亮态（解锁后回看 ch1_01；先到 ch1_03 真实按 E 开启） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "camp_temple")
	gs.call("set_current_room", "ch1_01")
	gs.call("set_current_room", "ch1_02")
	gs.call("set_current_room", "ch1_03")
	var room_b: Node = await _open_room("ch1_03", false)
	var wp_b: Node = room_b.call("get_paired_warp_point", PAIR_ID, "b") as Node
	await _place_player(room_b, (wp_b as Node2D).global_position.x + 28.0, 230.0, -1)
	room_b.call("handle_modal_input", _interact_key())
	await _wait_frames(5)
	player_unlock_shot(room_b)
	await _wait_real(0.9)
	await _save_shot("v9_1-point-b-lit.png")

	# ---------- 3. 小地图已连通态（同房移步房中点，展示配对虚线 + 点亮引魂灯） ----------
	await _place_player(room_b, 900.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.35)
	await _save_shot("v9_1-minimap-ch1-connected.png")
	await _close_room(room_b)

	# ---------- 4. 解锁后 point_a 亮起（回到 ch1_01 实景） ----------
	var room_a2: Node = await _open_room("ch1_01", false)
	var wp_a2: Node = room_a2.call("get_paired_warp_point", PAIR_ID, "a") as Node
	await _place_player(room_a2, (wp_a2 as Node2D).global_position.x - 28.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.55)
	await _save_shot("v9_1-point-a-lit.png")

	# ---------- 5. A → B 传送（真实按 E，经 SceneRouter 淡入淡出落地） ----------
	room_a2.call("handle_modal_input", _interact_key())
	room_a2.queue_free()
	await _wait_transition_done()
	var room_land_b: Node = current_scene
	if room_land_b != null:
		await _wait_real(0.62)
		st.call("dismiss_all")
		await _wait_real(0.15)
		await _save_shot("v9_1-warp-a-to-b.png")
		# ---------- 6. B → A 传送 ----------
		var wp_b2: Node = room_land_b.call("get_paired_warp_point", PAIR_ID, "b") as Node
		await _place_player(room_land_b, (wp_b2 as Node2D).global_position.x + 28.0, 230.0, -1)
		room_land_b.call("handle_modal_input", _interact_key())
		await _wait_transition_done()
		var room_land_a: Node = current_scene
		if room_land_a != null:
			await _wait_real(0.62)
			st.call("dismiss_all")
			await _wait_real(0.15)
			await _save_shot("v9_1-warp-b-to-a.png")
		await _close_room(room_land_a)
	else:
		await _close_room(null)

	# ---------- 7. 小地图未连通态（已探索 camp_temple + ch1_01，当前房 ch1_01；两端暗灰锁闭标） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "camp_temple")
	gs.call("set_current_room", "ch1_01")
	var room_locked: Node = await _open_room("ch1_01", false)
	await _place_player(room_locked, 520.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.35)
	await _save_shot("v9_1-minimap-ch1-locked.png")
	await _close_room(room_locked)

	# ---------- 8. 序章小地图（4 房节点；pro_04 前哨灯未到达暗灰锁闭标） ----------
	gs.call("start_new_journey", "pro_01")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "pro_01")
	gs.call("set_current_room", "pro_02")
	var room_pro: Node = await _open_room("pro_02", false)
	await _place_player(room_pro, 700.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.35)
	await _save_shot("v9_1-minimap-prologue.png")
	await _close_room(room_pro)

	# ---------- 9. 全屏 UI 自动隐藏小地图（行囊 / 暂停） ----------
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "camp_temple")
	var room_camp: Node = await _open_room("camp_temple", false)
	var hud: Node = room_camp.get("hud") as Node
	await _place_player(room_camp, 200.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.35)
	var inv_panel: Node = room_camp.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _wait_frames(4)
	await _wait_real(0.2)
	await _save_shot("v9_1-minimap-hidden-inventory.png")
	inv_panel.call("close_panel", true)
	await _wait_frames(4)
	hud.call("toggle_pause")
	await _wait_frames(4)
	await _wait_real(0.2)
	await _save_shot("v9_1-minimap-hidden-pause.png")
	hud.call("toggle_pause")
	await _wait_frames(4)

	# ---------- 10. 开箱战利品 Toast 与小地图同屏不重叠 ----------
	var popup: Node = room_camp.get("chest_reward_popup") as Node
	var payload: Dictionary = {
		"title": "朱砂匣 · 战利品", "chest_rarity": "unique", "bonus_energy": 3, "bonus_branch_name": "朱砂",
		"items": [
			{"item_id": "wpn_ch1_nameless_sword", "name": "无名铁剑", "icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png", "rarity": "unique", "quantity": 1},
			{"item_id": "ink_crystal", "name": "残墨晶", "icon_path": "", "rarity": "mystic", "quantity": 8},
			{"item_id": "key_seal", "name": "赤印钥", "icon_path": "", "rarity": "rare", "quantity": 1},
		],
	}
	popup.call("set_auto_dismiss_seconds", 6.0)
	popup.call("show_rewards", payload)
	await _wait_frames(6)
	await _wait_real(0.25)
	await _save_shot("v9_1-minimap-no-overlap-chest-toast.png")
	popup.call("dismiss")
	await _close_room(room_camp)

	_cancel_all()
	gs.call("start_new_journey")
	_restore_user_files()
	_cancel_all()
	print("=== CAPTURE_V9_1 DONE ===")
	quit(0)


func player_unlock_shot(room: Node) -> void:
	# 开启瞬间：等待提示文案刷新（保留暖光/余烬）
	if room != null and is_instance_valid(room):
		st.call("dismiss_all")


func _cancel_all() -> void:
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
