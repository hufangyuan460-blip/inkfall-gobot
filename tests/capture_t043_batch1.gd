extends SceneTree
## T-043 Batch 1 实机验收截图（1440×810 原生窗口，canvas_items + fractional + NEAREST）：
##   1) artifacts/screenshots/t043-b1-camp-npc.png  — 营地主角 + 失名铸匠 + 断琴盲女 + 引魂灯同屏
##   2) artifacts/screenshots/t043-b1-bosses.png    — 2×2 实机复合（每格 1440×810）：
##        焚门守卫 pro_04 / 守桥人·墨蛟 ch1_04 / 断碑执事·劫态+禁书残页怨灵 / 暗井守水吏+持碑盾卫+朱砂墨甲虫
## 运行：
##   $env:APPDATA = "$env:TEMP\inkfall-review-t043"
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t043_batch1.gd

const DEST := "res://artifacts/screenshots/"
const CELL_W := 1440
const CELL_H := 810

var gs: Node
var dl: Node
var room: Node
var hero: Node


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _grab() -> Image:
	await _frames(3)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save_png(img: Image, filename: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(DEST + filename)
	if img.save_png(abs_p) != OK:
		push_error("Failed to save " + abs_p)
		quit(3)


func _open_room(room_id: String) -> Node:
	if room != null:
		room.queue_free()
		await _frames(4)
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var room_def: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scene_path) as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(8)
	gs.call("reset_all_time_scale_and_pause", "t043_capture")
	hero = room.get("player") as Node
	root.get_node("StoryToast").call("dismiss_all")
	return room


func _place_hero(x: float, dir: int = 1, freeze_enemies: bool = false) -> void:
	if hero == null:
		return
	hero.global_position = Vector2(x, 230.0)
	hero.set("velocity", Vector2.ZERO)
	hero.call("set_facing", dir)
	hero.set("controls_enabled", false)
	hero.set("combat_enabled", false)
	if freeze_enemies:
		for n in get_nodes_in_group("enemies"):
			n.set("velocity", Vector2.ZERO)
			n.set("_alerted", true)
			n.set_physics_process(false)
			if n.has_method("queue_redraw"):
				n.call("queue_redraw")
	await _frames(3)
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	await _frames(2)


func _hide_hud() -> void:
	var hud: Node = room.get("hud") as Node
	if hud != null and hud is CanvasItem:
		(hud as CanvasItem).visible = false
	for child in room.get_children():
		if child is CanvasLayer and child != hud:
			(child as CanvasLayer).visible = false


func _find_enemy_by_id(enemy_id: String) -> Node:
	for n in get_nodes_in_group("enemies"):
		if str(n.get("enemy_id")) == enemy_id or str(n.get("id")) == enemy_id:
			return n
	return null


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t043_batch1.gd must run with display (not --headless)")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	seed(430)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	root.get_node("InputConfigSystem").call("simulate_device_input", "kb_mouse")
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)

	# ---------- 1) Camp NPC 同屏（1440×810） ----------
	await _open_room("camp_temple")
	_hide_hud()
	await _place_hero(226.0, 1)
	for n in get_nodes_in_group("npcs"):
		n.call("set_player_near", false)
	await _frames(12)
	var camp_img: Image = await _grab()
	if camp_img.get_width() != CELL_W or camp_img.get_height() != CELL_H:
		push_error("camp screenshot size unexpected: %s" % str(camp_img.get_size()))
		quit(4)
		return
	_save_png(camp_img, "t043-b1-camp-npc.png")
	print("Saved t043-b1-camp-npc.png ", camp_img.get_size())

	# ---------- 2) 双 Boss + 精英/新怪 2×2 实机复合（每格 1440×810） ----------
	var cells: Array[Image] = []

	# 2.1 焚门守卫 pro_04
	await _open_room("pro_04")
	var gk: Node = room.get("active_boss") as Node
	await _place_hero(462.0, 1)
	room.set("active_boss", gk)
	if gk != null:
		gk.call("wake_up")
	await _physics(14)
	root.get_node("StoryToast").call("dismiss_all")
	var img_gk: Image = await _grab()
	print("gatekeeper cell ", img_gk.get_size())
	cells.append(img_gk)

	# 2.2 守桥人·墨蛟 ch1_04
	await _open_room("ch1_04")
	var mj: Node = room.get("active_boss") as Node
	await _place_hero(418.0, 1)
	room.set("active_boss", mj)
	if mj != null:
		mj.call("wake_up")
	await _physics(14)
	root.get_node("StoryToast").call("dismiss_all")
	var img_mj: Image = await _grab()
	print("mojia cell ", img_mj.get_size())
	cells.append(img_mj)

	# 2.3 断碑执事·劫态 + 禁书残页怨灵（ch1_13）
	await _open_room("ch1_13_ink_vault_sanctum")
	await _place_hero(580.0, 1, true)
	root.get_node("StoryToast").call("dismiss_all")
	var img_deacon: Image = await _grab()
	print("elite_deacon_ex cell ", img_deacon.get_size())
	cells.append(img_deacon)

	# 2.4 暗井守水吏 + 持碑盾卫 + 朱砂墨甲虫（ch1_09）
	await _open_room("ch1_09_well_sluice_chamber")
	await _place_hero(520.0, 1, true)
	root.get_node("StoryToast").call("dismiss_all")
	var img_well: Image = await _grab()
	print("elite_well_warden cell ", img_well.get_size())
	cells.append(img_well)

	if cells.size() == 4:
		var sheet := Image.create(CELL_W * 2, CELL_H * 2, false, Image.FORMAT_RGBA8)
		for i in range(4):
			var cx: int = (i % 2) * CELL_W
			var cy: int = (i / 2) * CELL_H
			sheet.blit_rect(cells[i], Rect2i(0, 0, CELL_W, CELL_H), Vector2i(cx, cy))
		_save_png(sheet, "t043-b1-bosses.png")
		print("Saved t043-b1-bosses.png ", sheet.get_size())

	if room != null:
		room.queue_free()
		await _frames(4)
	for ap in root.get_node("AudioManager").get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.stream = null
	await _frames(4)
	print("T043 B1 CAPTURE ALL DONE")
	quit(0)
