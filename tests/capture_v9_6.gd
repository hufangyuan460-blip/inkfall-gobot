extends SceneTree
## 《墨劫》V9.6 / T-037 实机 3×~4× 放大特写验收截图脚本（1440×810 实机渲染，落盘 artifacts/screenshots/）：
## - v9_6-zoom-back-sword.png        ：待机背负长剑（真实等待 >=1.5s 自动收刀，贴背、像素统一）
## - v9_6-zoom-back-greatsword.png   ：待机背负大剑（贴背不浮空、像素密度一致、柄端露右肩上方）
## - v9_6-zoom-greatsword-swing.png  ：手持大剑真实 active 中段（0.27s+ 物理推进：前冲/刀光墨弧同拍、亮刃朝右外、握柄锁死掌心）
## - v9_6-zoom-hammer-hammer.png     ：2×2 实机复合图（重锤/山户铁锤 手持待机 + 挥动帧，2880×1620 无损）
## 附加：v9_6-zoom-hammer-idle/swing.png、v9_6-zoom-mountain_hammer-idle/swing.png、v9_6-zoom-back-spear/hammer/mountain_hammer/dart.png、v9_6-zoom-sword-back-left.png
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_6.gd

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


func _wait_real_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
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


func _open_room(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(6)
	gs.call("reset_all_time_scale_and_pause", "capture_v96_open")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)
	return inst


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
	await _wait_frames(8)
	return player_node


func _setup_zoom_camera(room_node: Node, center: Vector2, zoom_val: float = 3.6) -> void:
	var old_cam: Node = room_node.get_node_or_null("MainCamera")
	if old_cam is Camera2D:
		(old_cam as Camera2D).enabled = false
	if _zoom_cam == null or not is_instance_valid(_zoom_cam):
		_zoom_cam = Camera2D.new()
		_zoom_cam.name = "V96ZoomCamera"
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


func _set_hud_visible(room_node: Node, vis: bool) -> void:
	for child in room_node.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = vis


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

	# 1. 待机背负长剑（真实 1.5s 自动收刀；3.7× 特写）
	_equip("wpn_ch1_nameless_sword")
	var player: Node = await _place_player(room, 520.0, 230.0, 1)
	await _wait_real_ms(1700)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(0.0, -32.0), 3.7)
	await _wait_frames(3)
	var st_sw: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	await _save_shot("v9_6-zoom-back-sword.png", 1)
	print("[V9.6 SWORD BACK] socket=%s stowed=%s back_vis=%s hand_vis=%s err=%.3f" % [
		str(st_sw.get("socket", "")), str(st_sw.get("stowed", false)),
		str(st_sw.get("back_sprite_visible", false)), str(st_sw.get("weapon_sprite_visible", false)),
		float(st_sw.get("back_grip_error_px", -1.0))])
	# 左朝向背剑附加图
	player.call("set_facing", -1)
	await _wait_frames(3)
	await _save_shot("v9_6-zoom-sword-back-left.png", 1)
	player.call("set_facing", 1)

	# 2. 待机背负大剑（真实 1.5s 自动收刀；3.7× 特写）
	_equip("wpn_ch1_xuanmo_greatsword")
	player = await _place_player(room, 520.0, 230.0, 1)
	await _wait_real_ms(1700)
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(0.0, -32.0), 3.7)
	await _wait_frames(3)
	var st_gs: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	await _save_shot("v9_6-zoom-back-greatsword.png", 1)
	print("[V9.6 GS BACK] socket=%s stowed=%s err=%.3f" % [str(st_gs.get("socket", "")), str(st_gs.get("stowed", false)), float(st_gs.get("back_grip_error_px", -1.0))])

	# 3. 手持大剑真实 active 中段挥砍帧（真实物理推进至 0.27s+：前冲位移/刀光墨弧同拍、开刃朝右外、握柄在手心；3.1× 特写）
	_equip("wpn_ch1_xuanmo_greatsword")
	player = await _place_player(room, 500.0, 230.0, 1)
	player.set("controls_enabled", false)
	player.call("debug_hold_weapon_in_hand_ms", 8000)
	player.call("_finish_attack")
	player.call("debug_hold_weapon_in_hand_ms", 8000)
	(player as Node2D).global_position = Vector2(500.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.set("_combo_step", 0)
	await _wait_physics(2)
	var start_x: float = (player as Node2D).global_position.x
	player.call("_queue_attack", "light", 0)
	var target_elapsed: float = 0.270
	var actual_elapsed: float = -1.0
	var shot_frames: int = 0
	while shot_frames < 120:
		await physics_frame
		gs.call("cancel_hitstop")
		shot_frames += 1
		var tm_gs: Dictionary = player.call("get_attack_timing") as Dictionary
		if str(tm_gs.get("phase", "")) == "active" and float(tm_gs.get("elapsed", 0.0)) >= target_elapsed:
			actual_elapsed = float(tm_gs.get("elapsed", 0.0))
			break
	player.set_physics_process(false)
	var spr_gs: AnimatedSprite2D = player.get_node_or_null("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	if spr_gs != null:
		spr_gs.pause()
	if actual_elapsed > 0.0:
		player.call("_update_weapon_pose", actual_elapsed)
	var lunge_dx: float = (player as Node2D).global_position.x - start_x
	_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(22.0, -31.0), 3.1)
	await _wait_frames(2)
	var st_gsw: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	await _save_shot("v9_6-zoom-greatsword-swing.png", 1)
	print("[V9.6 GS SWING] socket=%s elapsed=%.3fs rot=%.1f edge_meta=%s lunge=%.1fpx err=%.3f" % [
		str(st_gsw.get("socket", "")), actual_elapsed, float(st_gsw.get("hand_rotation_deg", 0.0)),
		str(st_gsw.get("hand_edge_normal_world", Vector2.ZERO)), lunge_dx, float(st_gsw.get("grip_error_px", -1.0))])
	_thaw(player)
	await _wait_physics(2)

	# 4. 重锤 / 山户铁锤 手持待机与挥动（各 1440×810）→ 2×2 无损复合 v9_6-zoom-hammer-hammer.png (2880×1620)
	var hammer_pair_files: Array[String] = []
	for entry in [["wpn_ch1_warhammer", "hammer"], ["wpn_v9_mountain_hammer", "mountain_hammer"]]:
		var wid: String = str(entry[0])
		var tag: String = str(entry[1])
		_equip(wid)
		player = await _place_player(room, 520.0, 230.0, 1)
		player.set("controls_enabled", true)
		player.call("debug_hold_weapon_in_hand_ms", 9000)
		await _wait_physics(2)
		_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(12.0, -34.0), 3.4)
		await _wait_frames(2)
		var st_hi: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		var fi: String = "v9_6-zoom-%s-idle.png" % tag
		await _save_shot(fi, 1)
		hammer_pair_files.append(fi)
		print("[V9.6 %s IDLE] socket=%s err=%.3f" % [tag.to_upper(), str(st_hi.get("socket", "")), float(st_hi.get("grip_error_px", -1.0))])
		player.call("_finish_attack")
		player.call("debug_hold_weapon_in_hand_ms", 9000)
		player.set("_combo_step", 0)
		await _wait_physics(2)
		player.call("_queue_attack", "light", 0)
		await _wait_physics(1)
		_freeze_and_pose(player, 0.38)
		_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(22.0, -26.0), 3.1)
		await _wait_frames(2)
		var st_hs: Dictionary = player.call("get_weapon_mount_state") as Dictionary
		var fs: String = "v9_6-zoom-%s-swing.png" % tag
		await _save_shot(fs, 1)
		hammer_pair_files.append(fs)
		print("[V9.6 %s SWING] socket=%s rot=%.1f edge_out=%.3f err=%.3f" % [
			tag.to_upper(), str(st_hs.get("socket", "")), float(st_hs.get("hand_rotation_deg", 0.0)),
			(st_hs.get("hand_edge_normal_world", Vector2.ZERO) as Vector2).dot(Vector2(1.0, 0.0)),
			float(st_hs.get("grip_error_px", -1.0))])
		_thaw(player)
		await _wait_physics(2)

	# 2×2 复合（hammer idle / hammer swing / mountain_hammer idle / mountain_hammer swing）无损拼接 2880×1620
	var comp: Image = Image.create(2880, 1620, false, Image.FORMAT_RGBA8)
	for idx in range(hammer_pair_files.size()):
		var part: Image = Image.load_from_file(ProjectSettings.globalize_path(OUT_REL + hammer_pair_files[idx]))
		if part == null:
			continue
		part.convert(Image.FORMAT_RGBA8)
		var dst: Vector2i = Vector2i((idx % 2) * 1440, (idx / 2) * 810)
		comp.blit_rect(part, Rect2i(0, 0, 1440, 810), dst)
	var err_c: Error = comp.save_png(ProjectSettings.globalize_path(OUT_REL + "v9_6-zoom-hammer-hammer.png"))
	print("[SHOT] v9_6-zoom-hammer-hammer.png (2880x1620 err=%d)" % err_c)

	# 附加：背挂长枪/锤/暗器 实机图（3.6×）
	for entry2 in [["wpn_ch1_patrol_spear", "spear"], ["wpn_ch1_warhammer", "hammer"], ["wpn_v9_mountain_hammer", "mountain_hammer"], ["wpn_v9_ink_dart", "dart"]]:
		_equip(str(entry2[0]))
		player = await _place_player(room, 520.0, 230.0, 1)
		await _wait_real_ms(1650)
		_setup_zoom_camera(room, (player as Node2D).global_position + Vector2(0.0, -32.0), 3.6)
		await _wait_frames(2)
		await _save_shot("v9_6-zoom-back-%s.png" % str(entry2[1]), 1)

	gs.call("reset_all_time_scale_and_pause", "capture_v96_done")
	_restore_user_files()
	ics.call("reset_defaults")
	print("=== CAPTURE_V9_6 DONE ===")
	quit(0)
