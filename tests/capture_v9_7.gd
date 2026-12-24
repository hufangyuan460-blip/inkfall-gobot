extends SceneTree
## 《墨劫》V9.7 / T-038 实机 3×~4× 放大验收截图（1440×810 无损；多格对比横向 2880×810）
## - v9_7-zoom-idle-back.png       ：主角待机背负大剑（近竖直 15°、贴背无浮空、柄端露肩）
## - v9_7-zoom-paperdoll-gear.png ：2×1 前后对比（换护甲+靴子+头饰+披风+武器：旧观灰衫/无名铁剑 vs 止步蓑衣+铁鳞护胫+遮雨斗笠+墨染玄氅+重岳大剑）
## - v9_7-zoom-iron-spear.png     ：2×1 对比（新版细长铁枪手持待机 / 普攻直刺 active 帧，枪杆 1~2px 实体直线、枪尖窄长）
## - v9_7-zoom-hammer-bag.png     ：2×1 对比（锤子挥动帧锤面朝外 / 背包装备栏真实 UI 显示武器种类「锤子」）
## 附加 v9_7-zoom-greatsword-swing.png：大剑 active 中段开刃朝外
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_7.gd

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
var _zoom_cam: Camera2D = null


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _save_shot(filename: String, settle_frames: int = 2) -> Image:
	for _i in range(settle_frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("[SHOT] null image for ", filename)
		return null
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var err: Error = img.save_png(ProjectSettings.globalize_path(OUT_REL + filename))
	print("[SHOT] %s (%dx%d err=%d)" % [filename, img.get_width(), img.get_height(), err])
	return img


func _hstack(left: Image, right: Image, out_name: String) -> void:
	if left == null or right == null:
		return
	var w: int = left.get_width() + right.get_width()
	var h: int = maxi(left.get_height(), right.get_height())
	var comp: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	left.convert(Image.FORMAT_RGBA8)
	right.convert(Image.FORMAT_RGBA8)
	comp.blit_rect(left, Rect2i(0, 0, left.get_width(), left.get_height()), Vector2i(0, 0))
	comp.blit_rect(right, Rect2i(0, 0, right.get_width(), right.get_height()), Vector2i(left.get_width(), 0))
	var err: Error = comp.save_png(ProjectSettings.globalize_path(OUT_REL + out_name))
	print("[SHOT] %s (%dx%d composite err=%d)" % [out_name, w, h, err])


func _open_room(room_id: String) -> Node:
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	gs.call("set_player_hp", int(gs.get("max_hp")))
	gs.call("refill_stamina")
	gs.call("refill_ink_intent")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "capture_v97_open")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _frames(2)
	if st != null:
		st.call("dismiss_all")
	return inst


func _equip(item_id: String, slot: String = "weapon") -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, slot, true)
	gs.call("recalculate_player_stats")


func _place_player(room_node: Node, x: float, y: float = 230.0, facing: int = 1) -> Node:
	var player_node: Node = room_node.get("player") as Node
	player_node.set("controls_enabled", false)
	player_node.set("combat_enabled", true)
	player_node.call("clear_all_inputs")
	(player_node as Node2D).global_position = Vector2(x, y)
	(player_node as Node2D).set("velocity", Vector2.ZERO)
	player_node.call("set_facing", facing)
	await _frames(8)
	return player_node


func _set_hud_visible(room_node: Node, vis: bool) -> void:
	for child in room_node.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = vis


func _setup_zoom_camera(room_node: Node, center: Vector2, zoom_val: float) -> void:
	var old_cam: Node = room_node.get_node_or_null("MainCamera")
	if old_cam is Camera2D:
		(old_cam as Camera2D).enabled = false
	if _zoom_cam == null or not is_instance_valid(_zoom_cam):
		_zoom_cam = Camera2D.new()
		_zoom_cam.name = "V97ZoomCamera"
		_zoom_cam.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
		_zoom_cam.position_smoothing_enabled = false
		_zoom_cam.limit_left = -100000
		_zoom_cam.limit_right = 100000
		_zoom_cam.limit_top = -100000
		_zoom_cam.limit_bottom = 100000
		room_node.add_child(_zoom_cam)
	_zoom_cam.global_position = center
	_zoom_cam.zoom = Vector2(zoom_val, zoom_val)
	_zoom_cam.enabled = true
	_zoom_cam.make_current()


func _freeze_and_pose(player_node: Node, frac: float) -> void:
	player_node.set_physics_process(false)
	var spr: AnimatedSprite2D = player_node.get_node_or_null("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	if spr != null:
		spr.pause()
	var tm: Dictionary = player_node.call("get_attack_timing") as Dictionary
	var w: float = float(tm.get("windup", 0.1)) * float(tm.get("time_mult", 1.0))
	var a: float = float(tm.get("active", 0.1)) * float(tm.get("time_mult", 1.0))
	player_node.set("_attack_elapsed", w + a * frac)
	player_node.call("_update_weapon_pose", w + a * frac)


func _thaw(player_node: Node) -> void:
	player_node.set_physics_process(true)
	player_node.call("_finish_attack")
	gs.call("cancel_hitstop")


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	inv = root.get_node("InventorySystem")
	ics = root.get_node("InputConfigSystem")
	_backup_user()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")
	var room: Node = await _open_room("ch1_02")
	_set_hud_visible(room, false)

	# 1. 待机背负大剑（近竖直 15°、贴背、柄端露肩；3.7×）
	_equip("wpn_ch1_bridge_remnant", "weapon")
	var player: Node = await _place_player(room, 520.0, 230.0, 1)
	player.call("debug_expire_hand_hold")
	await _frames(4)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(0.0, -32.0), 3.7)
	await _frames(3)
	await _save_shot("v9_7-zoom-idle-back.png", 1)
	var st_b: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	print("[V97 IDLE-BACK] socket=%s tilt=%.1f° back_err=%.3f" % [str(st_b.get("socket", "")), float(st_b.get("back_tilt_deg", 0.0)), float(st_b.get("back_grip_error_px", -1.0))])

	# 2. 纸娃娃换装前后对比（before: 灰衫+无名铁剑；after: 蓑衣+护胫+斗笠+玄氅+重岳大剑）
	_equip("wpn_ch1_xuanmo_greatsword", "weapon")
	# 新开一局以取初始装备 only（旧观灰衫 + 无名铁剑）
	room.queue_free()
	await _frames(3)
	room = await _open_room("ch1_02")
	_set_hud_visible(room, false)
	_equip("wpn_ch1_nameless_sword", "weapon")
	player = await _place_player(room, 520.0, 230.0, 1)
	await _frames(6)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(0.0, -30.0), 3.7)
	await _frames(3)
	var before_img: Image = await _save_shot("_v97_part_gear_before.png", 1)
	_equip("arm_ch1_stop_raincoat", "armor")
	_equip("boot_ch1_iron_greaves", "boots")
	_equip("head_ch1_bamboo_hat", "head")
	_equip("clk_ch1_ink_cloak", "cloak")
	_equip("wpn_ch1_bridge_remnant", "weapon")
	player.call("debug_expire_hand_hold")
	await _frames(6)
	await _save_shot("_v97_part_gear_after.png", 1)
	var after_img: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_REL + "_v97_part_gear_after.png"))
	_hstack(before_img, after_img, "v9_7-zoom-paperdoll-gear.png")

	# 3. 新版细长铁枪：手持待机 + 直刺 active（2×1，2880×810）
	_equip("wpn_ch1_patrol_spear", "weapon")
	player.call("_finish_attack")
	player.call("debug_hold_weapon_in_hand_ms", 9000)
	await _frames(4)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(10.0, -30.0), 3.5)
	await _frames(2)
	var spear_idle_img: Image = await _save_shot("_v97_part_spear_idle.png", 1)
	player.call("clear_all_inputs")
	player.set("_combo_step", 0)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_freeze_and_pose(player, 0.55)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(26.0, -26.0), 3.1)
	await _frames(2)
	var spear_thrust_img: Image = await _save_shot("_v97_part_spear_thrust.png", 1)
	var st_sp: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	print("[V97 SPEAR] socket=%s thrust=%.1fpx" % [str(st_sp.get("socket", "")), float(st_sp.get("thrust_px", 0.0))])
	_hstack(spear_idle_img, spear_thrust_img, "v9_7-zoom-iron-spear.png")
	_thaw(player)
	await _physics(2)

	# 4a. 锤子挥动帧（锤面朝外，3.2×）+ 4b. 背包 UI（武器种类：锤子），拼接 2880×810
	_equip("wpn_ch1_warhammer", "weapon")
	player.call("_finish_attack")
	player.call("debug_hold_weapon_in_hand_ms", 9000)
	await _frames(4)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_freeze_and_pose(player, 0.16)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(18.0, -28.0), 3.2)
	await _frames(2)
	var hammer_swing_img: Image = await _save_shot("_v97_part_hammer_swing.png", 1)
	var st_hm: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var edge: Vector2 = st_hm.get("hand_edge_normal_world", Vector2.ZERO) as Vector2
	print("[V97 HAMMER-SWING] socket=%s rot=%.1f edge_dot=%.2f err=%.3f" % [str(st_hm.get("socket", "")), float(st_hm.get("hand_rotation_deg", 0.0)), edge.dot(Vector2(1.0, 0.0)), float(st_hm.get("grip_error_px", -1.0))])
	_thaw(player)
	await _physics(2)
	# 背包 UI：恢复标准相机 + 显示 HUD/面板
	_set_hud_visible(room, true)
	if _zoom_cam != null:
		_zoom_cam.enabled = false
	var old_cam2: Node = room.get_node_or_null("MainCamera")
	if old_cam2 is Camera2D:
		(old_cam2 as Camera2D).enabled = true
		(old_cam2 as Camera2D).make_current()
	# 放入一把未穿戴锤子供背包选中显示「武器种类：锤子」
	var bag_hammer: Array = inv.call("add_item", "wpn_v9_iron_hammer", 1, true) as Array
	if not bag_hammer.is_empty():
		inv.call("set_instance_affixes", str(bag_hammer[0]), [])
	var panel: Node = room.get("inventory_panel") as Node
	# 选中锤子条目（使右侧 inspector 显示武器种类：锤子）
	panel.call("open_panel")
	await _frames(4)
	var entries: Array = inv.call("get_tab_entries", "equipment") as Array
	var hammer_idx: int = -1
	for want_id in ["wpn_v9_iron_hammer", "wpn_v9_iron_axe", "wpn_ch1_warhammer"]:
		for i in range(entries.size()):
			var e: Dictionary = entries[i] as Dictionary
			if str(e.get("item_id", "")) == want_id:
				hammer_idx = i
				break
		if hammer_idx >= 0:
			break
	if hammer_idx < 0:
		for i in range(entries.size()):
			var e2: Dictionary = entries[i] as Dictionary
			if str(e2.get("item_id", "")).contains("hammer") or str(e2.get("item_id", "")).contains("axe"):
				hammer_idx = i
				break
	if hammer_idx >= 0:
		panel.call("_focus_cell_or_first", hammer_idx)
		await _frames(4)
	var bag_img: Image = await _save_shot("_v97_part_hammer_bag.png", 2)
	panel.call("close_panel")
	await _frames(2)
	_hstack(hammer_swing_img, bag_img, "v9_7-zoom-hammer-bag.png")

	# 附加：大剑 active 中段开刃朝外（3.1×）
	_set_hud_visible(room, false)
	_equip("wpn_ch1_xuanmo_greatsword", "weapon")
	player = await _place_player(room, 500.0, 230.0, 1)
	player.call("clear_all_inputs")
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.set("_combo_step", 0)
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	_freeze_and_pose(player, 0.18)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(22.0, -29.0), 3.1)
	await _frames(2)
	await _save_shot("v9_7-zoom-greatsword-swing.png", 1)
	_thaw(player)

	# 清临时分片
	for tmp in ["_v97_part_gear_before.png", "_v97_part_gear_after.png", "_v97_part_spear_idle.png", "_v97_part_spear_thrust.png", "_v97_part_hammer_swing.png", "_v97_part_hammer_bag.png"]:
		var tp: String = ProjectSettings.globalize_path(OUT_REL + tmp)
		if FileAccess.file_exists(tp):
			DirAccess.remove_absolute(tp)
	gs.call("reset_all_time_scale_and_pause", "capture_v97_done")
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _frames(3)
	_restore_user()
	ics.call("reset_defaults")
	print("=== CAPTURE_V9_7 DONE ===")
	quit(0)
