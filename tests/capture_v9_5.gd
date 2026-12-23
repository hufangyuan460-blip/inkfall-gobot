extends SceneTree
## 《墨劫》V9.5 / T-036 实机 3.5× 特写验收截图脚本（1440×810 → artifacts/screenshots/）：
## 1. v9_5-zoom-sword-idle-vs-bag.png ：主角 3.5× 特写手持无名旧铁剑 vs 背包同源图标同屏对比
## 2. v9_5-zoom-hammer-idle.png       ：主角 3.5× 特写手持镇阶重锤待机
## 3. v9_5-zoom-spear-idle.png        ：主角 3.5× 特写手持巡山铁枪待机
## 4. v9_5-zoom-hammer-swing.png      ：主角 3.5× 特写重锤第 2 段过顶砸地挥舞中段
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_5.gd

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


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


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


func _open_room(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(6)
	gs.call("reset_all_time_scale_and_pause", "capture_v9_5_open")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)
	return inst


func _close_room(room: Node) -> void:
	if _zoom_cam != null and is_instance_valid(_zoom_cam):
		_zoom_cam.queue_free()
		_zoom_cam = null
	if room != null and is_instance_valid(room):
		room.queue_free()
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
	current_scene = null
	await _wait_frames(3)
	gs.call("reset_all_time_scale_and_pause", "capture_v9_5_close")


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
	await _wait_frames(10)
	return player_node


func _setup_zoom_camera(room: Node, center: Vector2, zoom_val: float = 3.5) -> void:
	var old_cam: Node = room.get_node_or_null("MainCamera")
	if old_cam is Camera2D:
		(old_cam as Camera2D).enabled = false
	if _zoom_cam == null or not is_instance_valid(_zoom_cam):
		_zoom_cam = Camera2D.new()
		_zoom_cam.name = "V95ZoomCamera"
		_zoom_cam.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
		_zoom_cam.position_smoothing_enabled = false
		_zoom_cam.limit_left = -100000
		_zoom_cam.limit_right = 100000
		_zoom_cam.limit_top = -100000
		_zoom_cam.limit_bottom = 100000
		room.add_child(_zoom_cam)
	_zoom_cam.global_position = center
	_zoom_cam.zoom = Vector2(zoom_val, zoom_val)
	_zoom_cam.enabled = true
	_zoom_cam.make_current()


func _set_hud_visible(room: Node, vis: bool) -> void:
	for child in room.get_children():
		if child is CanvasLayer and child.name != "V95CompareOverlay":
			(child as CanvasLayer).visible = vis


func _build_bag_compare_overlay(room: Node, item_id: String, mount_info: Dictionary) -> CanvasLayer:
	var def: Dictionary = dl.call("get_item", item_id) as Dictionary
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "V95CompareOverlay"
	layer.layer = 40
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(288.0, 42.0)
	panel.custom_minimum_size = Vector2(174.0, 186.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.11, 0.92)
	style.border_color = Color(0.76, 0.72, 0.62, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "行囊同源图标（对比）"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", Color(0.92, 0.86, 0.70, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var icon_box: PanelContainer = PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(124.0, 104.0)
	var ib_style: StyleBoxFlat = StyleBoxFlat.new()
	ib_style.bg_color = Color(0.14, 0.16, 0.19, 1.0)
	ib_style.border_color = Color(0.54, 0.56, 0.59, 0.9)
	ib_style.set_border_width_all(1)
	ib_style.set_content_margin_all(6)
	icon_box.add_theme_stylebox_override("panel", ib_style)
	vbox.add_child(icon_box)

	var icon_rect: TextureRect = TextureRect.new()
	icon_rect.texture = load(str(def.get("icon_path", ""))) as Texture2D
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_box.add_child(icon_rect)

	var meta: Label = Label.new()
	var fname: String = str(def.get("icon_path", "")).get_file()
	meta.text = "%s\n同源: %s\n手掌对齐误差: %.2fpx" % [str(def.get("name", item_id)), fname, float(mount_info.get("grip_error_px", 0.0))]
	meta.add_theme_font_size_override("font_size", 8)
	meta.add_theme_color_override("font_color", Color(0.84, 0.88, 0.90, 1.0))
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(meta)

	room.add_child(layer)
	return layer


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

	var room: Node = await _open_room("ch1_01")
	if st != null:
		st.call("dismiss_all")
	_set_hud_visible(room, false)

	# 1. 手持铁剑待机 vs 背包同源图标对比（3.5× 特写）
	_equip("wpn_ch1_nameless_sword")
	var player: Node = await _place_player(room, 520.0, 230.0, 1)
	player.call("_finish_attack")
	gs.call("reset_all_time_scale_and_pause", "capture_v9_5_sword")
	await _wait_physics(3)
	var sw_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(30.0, -30.0), 3.6)
	var overlay: CanvasLayer = _build_bag_compare_overlay(room, "wpn_ch1_nameless_sword", sw_info)
	await _wait_frames(4)
	await _save_shot("v9_5-zoom-sword-idle-vs-bag.png", 2)
	print("[V9.5 SWORD] tex=%s err=%.3fpx" % [str(sw_info.get("texture_path", "")), float(sw_info.get("grip_error_px", -1.0))])
	overlay.queue_free()
	await _wait_frames(2)

	# 2. 手持重锤待机（3.6× 特写）
	_equip("wpn_ch1_warhammer")
	player = await _place_player(room, 520.0, 230.0, 1)
	player.call("_finish_attack")
	await _wait_physics(3)
	var hm_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(10.0, -32.0), 3.6)
	await _wait_frames(4)
	await _save_shot("v9_5-zoom-hammer-idle.png", 2)
	print("[V9.5 HAMMER] tex=%s err=%.3fpx" % [str(hm_info.get("texture_path", "")), float(hm_info.get("grip_error_px", -1.0))])

	# 3. 手持长枪待机（3.2× 特写，完整展示长枪首尾与握点）
	_equip("wpn_ch1_patrol_spear")
	player = await _place_player(room, 520.0, 230.0, 1)
	player.call("_finish_attack")
	await _wait_physics(3)
	var sp_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(14.0, -32.0), 3.2)
	await _wait_frames(4)
	await _save_shot("v9_5-zoom-spear-idle.png", 2)
	print("[V9.5 SPEAR] tex=%s err=%.3fpx" % [str(sp_info.get("texture_path", "")), float(sp_info.get("grip_error_px", -1.0))])

	# 4. 重锤第 2 段过顶砸地挥舞中段特写（3.4× 特写）
	_equip("wpn_ch1_warhammer")
	player = await _place_player(room, 520.0, 230.0, 1)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	player.set("_combo_step", 1)
	gs.set("ink_intent", 100.0)
	await _wait_physics(3)
	player.call("_queue_attack", "light", 0)
	for _f in range(60):
		await physics_frame
		if str(player.call("get_attack_phase")) == "active":
			break
	# 推进 4 个物理帧到挥舞中段（锤头前倾下砸 + 伸直手掌锁死最清晰）
	for _af in range(4):
		await physics_frame
		gs.call("cancel_hitstop")
		if str(player.call("get_attack_phase")) != "active":
			break
	var swg_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(22.0, -20.0), 3.1)
	await _save_shot("v9_5-zoom-hammer-swing.png", 1)
	print("[V9.5 HAMMER SWING] phase=%s rot=%.1f err=%.3fpx" % [str(player.call("get_attack_phase")), float(swg_info.get("rotation_deg", 0.0)), float(swg_info.get("grip_error_px", -1.0))])
	player.call("_finish_attack")

	await _close_room(room)
	gs.call("start_new_journey")
	_restore_user_files()
	ics.call("reset_defaults")
	print("=== CAPTURE_V9_5 DONE ===")
	quit(0)
