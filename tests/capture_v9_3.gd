extends SceneTree
## 《墨劫》V9.3 / T-034 实机渲染截图脚本（1440×810 → artifacts/screenshots/）：
## - v9_3-hud.png：紧凑五区 HUD（含 ch1 场景/资源条/小地图）
## - v9_3-weapon-{sword,spear,greatsword,axe,dart}.png：5 类武器实机攻击帧（Pixelfx 导出水墨帧表真实出现在战斗画面）
## - v9_3-vfx-sheet.png：5 类刀光帧表关键帧对比 + 统一 19 色水墨色板 + windup/freeze/recovery 时间轴参考
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v9_3.gd
## （另有 tests/capture_acceptance.gd 按 engine-guide 的 --write-movie --fixed-fps 配方产出 v9_3-acceptance.png）

const OUT_REL: String = "res://artifacts/screenshots/"
const WEAPON_DIR: String = "res://assets/vfx/weapons/"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const SHOWCASE_SHEETS: Array[Dictionary] = [
	{"key": "sword", "label": "长剑 sword 10F f5", "json": "sword_arc.json", "frame": 5, "pos": Vector2(8, 32)},
	{"key": "spear", "label": "长枪 spear 10F f4", "json": "spear_thrust.json", "frame": 4, "pos": Vector2(8, 120)},
	{"key": "greatsword", "label": "大剑 greatsword 12F f7", "json": "greatsword_arc.json", "frame": 7, "pos": Vector2(132, 32)},
	{"key": "axe", "label": "斧头 axe 10F f5", "json": "axe_arc.json", "frame": 5, "pos": Vector2(288, 32)},
	{"key": "dart", "label": "暗器 ranged_dart 8F f3", "json": "dart_glint.json", "frame": 3, "pos": Vector2(288, 132)},
]
const TIMELINE_LINES: Array[String] = [
	"时间轴参考 windup / freeze / recovery",
	"长剑 0.080 / 0.048 / 0.133",
	"长枪 0.070 / 0.045 / 0.113",
	"大剑 0.180 / 0.073 / 0.240",
	"斧头 0.130 / 0.065 / 0.210",
	"暗器 0.057 / 0.031 / 0.097",
]

var dl: Node
var gs: Node
var st: Node
var inv: Node
var ics: Node
var _backups: Dictionary = {}


class SheetShowcase:
	extends Node2D
	var font: Font = null
	var entries: Array = []
	var palette: Array = []
	var timeline: Array = []

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 480, 270), Color(0.07, 0.08, 0.09))
		draw_rect(Rect2(3, 3, 474, 264), Color(0.80, 0.80, 0.76))
		draw_rect(Rect2(3, 3, 474, 264), Color(0.14, 0.16, 0.17), false, 1.0)
		if font != null:
			draw_string(font, Vector2(8, 13), "V9.3 五类武器刀光帧表 · Pixelfx 统一水墨色板 · Nearest 1:1", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.08, 0.10, 0.11))
		for e in entries:
			var pos: Vector2 = e["pos"] as Vector2
			var fsz: Vector2 = e["size"] as Vector2
			if font != null:
				draw_string(font, Vector2(pos.x + 2, pos.y - 4), str(e["label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.10, 0.12, 0.13))
			draw_rect(Rect2(pos, fsz), Color(0.69, 0.71, 0.68))
			draw_rect(Rect2(pos, fsz), Color(0.32, 0.35, 0.35), false, 1.0)
			draw_texture_rect_region(e["tex"] as Texture2D, Rect2(pos, fsz), e["src"] as Rect2, Color.WHITE)
		if font != null:
			for i in range(timeline.size()):
				draw_string(font, Vector2(150, 138 + i * 9), str(timeline[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.12, 0.14, 0.15))
			draw_string(font, Vector2(8, 200), "统一 19 色硬边水墨色板：深墨灰 / 宣纸白 / 苍青 / 暖琥珀 / 朱砂（无霓虹、无抗锯齿）", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.10, 0.12, 0.13))
			draw_string(font, Vector2(8, 256), "来源：pixelfx (MIT) ink/* → sword_arc / spear_thrust / greatsword_arc / axe_arc / dart_glint", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.10, 0.12, 0.13))
		for i in range(palette.size()):
			var c: Color = palette[i] as Color
			var r: Rect2 = Rect2(8 + i * 24, 212, 21, 18)
			draw_rect(r, c)
			draw_rect(r, Color(0.12, 0.14, 0.15), false, 1.0)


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


func _ver(s: String) -> int:
	return int(s)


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
	await _wait_frames(2)
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
	current_scene = null
	await _wait_frames(3)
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


func _equip(item_id: String) -> void:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")


func _spawn_dummy(room: Node, x: float, y: float = 230.0) -> Node:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _wait_frames(2)
	var cfg: Dictionary = {
		"id": "v9_3_cap_dummy", "name": "试招墨影", "tier": "common", "archetype": "melee",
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
	var dummy: Node = await _spawn_dummy(room, 176.0 + dummy_dx, 230.0)
	await _wait_physics(2)
	player.call("_queue_attack", "light", 0)
	var guard: int = 0
	while str(player.call("get_attack_phase")) != "active" and guard < 40:
		await physics_frame
		guard += 1
	# 立即解除命中顿帧，让帧表按真实 60Hz 推进到预定 active 帧再定格（不会停在 windup/首帧）
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if projectile_shot:
		for _f in range(8):
			await physics_frame
	else:
		for _f in range(wait_active_frames):
			await physics_frame
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	for arc_v in room.get_children():
		if arc_v.get_script() != null and str((arc_v.get_script() as Script).resource_path).contains("InkSlashArc"):
			print("[CAP] %s arc sheet=%s idx=%d/%d elapsed=%.3f" % [filename, str(arc_v.get("using_sheet")), int(arc_v.get("sheet_frame_index")), int(arc_v.get("sheet_frame_count")), float(arc_v.get("_elapsed"))])
			break
	await _save_shot(filename, 1)
	player.call("_finish_attack")
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	if dummy != null and is_instance_valid(dummy):
		dummy.queue_free()
	await _wait_frames(2)


func _showcase_vfx_sheet() -> void:
	var theme_res: Theme = load("res://scenes/ui/inkfall_theme.tres") as Theme
	var font: Font = theme_res.default_font if theme_res != null else null
	if font == null:
		font = ThemeDB.fallback_font
	var node: SheetShowcase = SheetShowcase.new()
	node.name = "V93VfxShowcase"
	node.font = font
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	node.z_index = 200
	var palette_hex: Array = []
	for cfg in SHOWCASE_SHEETS:
		var mp: String = WEAPON_DIR + str(cfg["json"])
		var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mp)) as Dictionary
		var mm: Dictionary = doc.get("meta", {}) as Dictionary
		var fw: int = int((mm.get("frame_size", {}) as Dictionary).get("w", 0))
		var fh: int = int((mm.get("frame_size", {}) as Dictionary).get("h", 0))
		var cols: int = maxi(1, int(mm.get("columns", 1)))
		var idx: int = int(cfg["frame"])
		var tex: Texture2D = load(WEAPON_DIR + str(mm.get("image", ""))) as Texture2D
		if palette_hex.is_empty():
			palette_hex = (mm.get("palette", []) as Array).duplicate()
		node.entries.append({
			"label": str(cfg["label"]),
			"tex": tex,
			"src": Rect2(float(idx % cols * fw), float(idx / cols * fh), float(fw), float(fh)),
			"pos": cfg["pos"],
			"size": Vector2(float(fw), float(fh)),
		})
	for hx in palette_hex:
		node.palette.append(Color.from_string(str(hx), Color.MAGENTA))
	node.timeline = TIMELINE_LINES.duplicate()
	# HUD 位于高 z CanvasLayer：帧表对比图放入更高 CanvasLayer 以完全遮盖场景 HUD，避免文字重叠
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "V93ShowcaseLayer"
	layer.layer = 120
	root.add_child(layer)
	layer.add_child(node)
	await _wait_frames(4)
	await _save_shot("v9_3-vfx-sheet.png", 2)
	if is_instance_valid(layer):
		layer.queue_free()
	await _wait_frames(2)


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
	Engine.time_scale = 1.0

	# ---------- 1. HUD（满配测试号 + ch1_01） ----------
	gs.call("start_new_journey")
	var camp: Node = await _open_room("camp_temple", false)
	var dbg: Node = camp.get("debug_panel") as Node
	if dbg != null:
		dbg.call("load_preset_maxed")
		await _wait_frames(3)
	gs.call("set_player_hp", 96)
	gs.call("add_ink_intent", 0.0)
	gs.call("refill_stamina")
	await _wait_frames(3)
	await _close_room(camp)
	gs.call("set_current_room", "ch1_01")
	var room: Node = await _open_room("ch1_01", false)
	await _place_player(room, 520.0, 230.0, 1)
	st.call("dismiss_all")
	await _wait_real(0.7)
	await _save_shot("v9_3-hud.png")

	# ---------- 2. 5 类武器实机攻击（Pixelfx 水墨帧表真实出现在战斗画面） ----------
	await _capture_weapon_attack(room, "wpn_v9_crimson_sword", "v9_3-weapon-sword.png", 88.0, 2)
	await _capture_weapon_attack(room, "wpn_ch1_patrol_spear", "v9_3-weapon-spear.png", 78.0, 2)
	await _capture_weapon_attack(room, "wpn_ch1_xuanmo_greatsword", "v9_3-weapon-greatsword.png", 56.0, 3)
	await _capture_weapon_attack(room, "wpn_v9_breaker_axe", "v9_3-weapon-axe.png", 88.0, 2)
	await _capture_weapon_attack(room, "wpn_v9_crimson_dart", "v9_3-weapon-dart.png", 150.0, 2, true)

	# ---------- 3. 帧表对比图（5 套关键帧 + 统一色板 + 时间轴） ----------
	await _showcase_vfx_sheet()
	await _close_room(room)

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
	gs.call("start_new_journey")
	_restore_user_files()
	print("=== CAPTURE_V9_3 DONE ===")
	quit(0)
