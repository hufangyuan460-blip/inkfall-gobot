extends SceneTree
## 《墨劫》V9.8 / T-039 实机验收截图（1440×810 无损）：
## - v9_8-loading.png       ：新存档点击后即时出现的暗墨水墨加载过渡页（墨迹晕染 + 枯笔横锋 + 提灯余烬 + 进度线）
## - v9_8-newgame-ready.png ：加载淡出后进入序章 pro_01 起始房的正常游戏画面（主角可控 + HUD 可操作）
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_8.gd

const OUT_REL: String = "res://artifacts/screenshots/"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
var _backups: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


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


func _wait_until(cond: Callable, timeout_ms: int) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout_ms:
		if bool(cond.call()):
			return true
		await process_frame
	return false


func _run() -> void:
	await process_frame
	var sr: Node = root.get_node("SceneRouter")
	var gs: Node = root.get_node("GameState")
	var st: Node = root.get_node("StoryToast")
	_backup_user()
	_clean_user_saves()
	# 全新进程直接进标题（后台预载刚开始，点击后加载页需真实停留以便截图）
	change_scene_to_file("res://scenes/title/TitleScene.tscn")
	await _frames(4)
	var title: Node = current_scene
	title.call("open_save_slots")
	await _frames(3)
	var t_click: int = Time.get_ticks_msec()
	title.call("_on_slot_card_pressed", 1)
	# 等加载页动画展开约 0.75s（笔锋显形 + 余烬上升 + 进度推进），此时后台预载仍在进行
	var ov: Node = sr.call("get_loading_overlay")
	await _wait_until(func() -> bool:
		return ov != null and ov.call("is_visible_now") and int(ov.call("get_frame_count")) >= 28 and int(ov.call("get_frame_count")) >= 28 and Time.get_ticks_msec() - t_click >= 620
	, 5000)
	var shot1: Image = await _save_shot("v9_8-loading.png", 2)
	print("[CAP] loading shot at +%dms frames=%d progress=%.2f title=%s subtitle=%s" % [
		Time.get_ticks_msec() - t_click, int(ov.call("get_frame_count")), float(ov.call("get_progress")), str(ov.call("get_title_text")), str(ov.call("get_subtitle_text"))])
	# 等待真正进入序章起始房并完全淡出加载页
	var arrived: bool = await _wait_until(func() -> bool:
		return not bool(sr.get("is_transitioning")) and current_scene != null and str(current_scene.name) == "StageScene" \
			and current_scene.get("player") != null and bool(current_scene.call("is_room_build_complete")) \
			and not bool(ov.get("visible"))
	, 12000)
	var room: Node = current_scene
	var wait_settle: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - wait_settle < 450:
		await process_frame
	st.call("dismiss_all")
	await _frames(6)
	await _save_shot("v9_8-newgame-ready.png", 3)
	var stats: Dictionary = sr.call("get_last_loading_stats")
	print("[CAP] arrived=%s room=%s player=%s hp=%d level=%d time_scale=%.2f paused=%s" % [
		str(arrived), str(gs.get("current_room_id")), str(room != null and room.get("player") != null),
		int(gs.get("current_hp")), int(gs.get("level")), Engine.time_scale, str(paused)])
	print("[CAP] stats: shown_lat=%sms first_draw_lat=%sms first_frame_lat=%sms load_wait=%sms room_ready_wait=%sms fade=%sms total=%sms" % [
		str(stats.get("overlay_shown_latency_ms")), str(stats.get("overlay_first_draw_latency_ms")), str(stats.get("first_frame_latency_ms")),
		str(stats.get("load_wait_ms")), str(stats.get("room_ready_wait_ms")), str(stats.get("fade_out_ms")), str(stats.get("total_ms"))])
	if shot1 == null:
		printerr("[CAP] loading screenshot failed")
	_restore_user()
	quit(0)
