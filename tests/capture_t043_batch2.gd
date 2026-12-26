extends SceneTree
## T-043 Batch 2 实机验收截图（1440×810 原生窗口，canvas_items + fractional + NEAREST）：
##   1) artifacts/screenshots/t043-b2-camp-props.png   — 2×2 实机复合（每格 1440×810）：
##        营地引魂灯 v2/告示牌/传送石碑/残幡 + pro_04 山门残迹/火盆/古旧石碑 + ch1_04 检查点灯/古碑 + ch1_02 路牌/弃剑
##   2) artifacts/screenshots/t043-b2-chests-drops.png — 2×2 实机复合：
##        四级宝箱闭态 / 四级宝箱专属开态 / 地面掉落物+战利品浮层同源图标 / 行囊素材页图标
##   3) artifacts/screenshots/t043-b2-mechanisms.png   — 2×2 实机复合：
##        三声叩钟（横梁+三钟）/ 易碎暗墙 / 水闸绞盘 / 断桥石柱
## 运行：
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t043_batch2.gd

const DEST := "res://artifacts/screenshots/"
const CELL_W := 1440
const CELL_H := 810

var gs: Node
var dl: Node
var inv: Node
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
	gs.call("reset_all_time_scale_and_pause", "t043_b2_capture")
	hero = room.get("player") as Node
	root.get_node("StoryToast").call("dismiss_all")
	for n in get_nodes_in_group("enemies"):
		n.queue_free()
	gs.set("boss_fight_active", false)
	await _frames(3)
	return room


func _place_hero(x: float, dir: int = 1) -> void:
	if hero == null:
		return
	hero.global_position = Vector2(x, 230.0)
	hero.set("velocity", Vector2.ZERO)
	hero.call("set_facing", dir)
	hero.set("controls_enabled", false)
	hero.set("combat_enabled", false)
	await _frames(3)
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	await _frames(3)


func _hide_hud() -> void:
	var hud: Node = room.get("hud") as Node
	if hud != null:
		hud.set("visible", false)
	var bhl: Variant = room.get("_boss_hud_layer")
	if bhl != null and bhl is CanvasLayer:
		(bhl as CanvasLayer).visible = false
	var st: Node = root.get_node_or_null("StoryToast")
	if st != null:
		st.set("visible", false)


func _make_grid(cells: Array, filename: String) -> void:
	if cells.size() != 4:
		push_error("expected 4 cells for " + filename)
		quit(5)
		return
	var sheet := Image.create(CELL_W * 2, CELL_H * 2, false, Image.FORMAT_RGBA8)
	for i in range(4):
		var cell: Image = cells[i] as Image
		sheet.blit_rect(cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i((i % 2) * CELL_W, (i / 2) * CELL_H))
	_save_png(sheet, filename)
	print("Saved ", filename, " ", sheet.get_size())


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t043_batch2.gd must run with display (not --headless)")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	seed(432)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	root.get_node("InputConfigSystem").call("simulate_device_input", "kb_mouse")
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)

	# ==================== 1) t043-b2-camp-props.png ====================
	var cells_camp: Array[Image] = []

	# 1.1 营地：引魂灯 v2 + 告示牌 + 传送石碑 + 残幡 + NPC
	await _open_room("camp_temple")
	_hide_hud()
	await _place_hero(205.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_camp: Image = await _grab()
	cells_camp.append(img_camp)

	# 1.2 pro_04：山门残迹 ruinated_grand_gate + 双火盆 + 古旧石碑 + 残幡
	await _open_room("pro_04")
	_hide_hud()
	await _place_hero(470.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_gate: Image = await _grab()
	cells_camp.append(img_gate)

	# 1.3 ch1_04：Boss 检查点灯 + 古旧石碑 + 残幡
	await _open_room("ch1_04")
	_hide_hud()
	await _place_hero(190.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_cp: Image = await _grab()
	cells_camp.append(img_cp)
	# 额外确保检查点灯亮态可见（grab 前已自动挂载）

	# 1.4 ch1_02：路牌 stop_sign ×2
	await _open_room("ch1_02")
	_hide_hud()
	await _place_hero(240.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_notice: Image = await _grab()
	cells_camp.append(img_notice)
	_make_grid(cells_camp, "t043-b2-camp-props.png")

	# ==================== 2) t043-b2-chests-drops.png ====================
	var cells_chest: Array[Image] = []
	# 2.1 四级宝箱闭态（真实 TreasureChest 节点，ch1_01 平地）
	await _open_room("ch1_01")
	_hide_hud()
	var tier_ids: Array[String] = ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion"]
	var chest_xs: Array[float] = [1150.0, 1216.0, 1282.0, 1352.0]
	var chest_nodes: Array = []
	var stamp: int = Time.get_ticks_usec()
	for i in range(4):
		var chest: Node = (load("res://scenes/stages/TreasureChest.gd") as GDScript).new()
		chest.call("configure", {"id": "b2cap_%d_%d" % [stamp, i], "item_id": tier_ids[i], "x": chest_xs[i], "y": 230.0})
		chest.z_index = 3
		room.add_child(chest)
		chest_nodes.append(chest)
	await _place_hero(1250.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_closed: Image = await _grab()
	cells_chest.append(img_closed)

	# 2.2 四级宝箱专属开态（逐个开启后切换对应 _open 贴图）
	for ch_n in chest_nodes:
		ch_n.call("set_player_near", true)
		ch_n.call("try_open")
	await _frames(6)
	var popup: Node = room.get("chest_reward_popup") as Node
	if popup != null:
		popup.call("dismiss")
	await _frames(6)
	var img_open: Image = await _grab()
	cells_chest.append(img_open)

	# 2.3 地面掉落物 + 战利品浮层同源图标（隐藏 HUD，展示 8 件地面掉落 + 3 图纸/钥匙浮层）
	var drop_ids: Array[String] = ["ink_jade_shard", "med_ink_pill", "abyss_ink_core", "key_seal_shard", "bp_ch1_xuanmo_heavy_sword", "bp_ch1_cangqing_jade_ring", "key_seal", "chest_amber"]
	for i in range(drop_ids.size()):
		var pu: Node = room.call("_spawn_loot_pickup", drop_ids[i], Vector2(1250.0 - 104.0 + float(i) * 28.0, 223.0)) as Node
		if pu != null:
			pu.set("_landed", true)
			pu.set("global_position", Vector2(1250.0 - 104.0 + float(i) * 28.0, 223.0))
			pu.set("_base_y", 223.0)
			pu.z_index = 9
	await _place_hero(1250.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	if popup != null:
		var pitems: Array = []
		for pid in ["bp_ch1_xuanmo_heavy_sword", "bp_ch1_cangqing_qi_ring", "ch1_torn_seal_strip", "key_seal_shard", "med_ink_pill"]:
			var d: Dictionary = dl.call("get_item", pid) as Dictionary
			pitems.append({"item_id": pid, "name": str(d.get("name", pid)), "icon_path": str(d.get("icon_path", "")), "rarity": str(d.get("rarity", "common")), "quantity": 1})
		popup.call("set_auto_dismiss_seconds", 60.0)
		popup.call("show_rewards", {"title": "Batch2 掉落图标同源", "chest_rarity": "mystic", "bonus_energy": 0, "items": pitems})
	await _frames(6)
	var img_drops: Image = await _grab()
	if popup != null:
		popup.call("dismiss")
	cells_chest.append(img_drops)

	# 2.4 行囊素材/消耗页图标（背包 UI 同源 64×64 图标）
	for it_id in ["ink_crystal", "ink_jade_shard", "abyss_ink_core", "med_ink_pill", "crimson_ink_seal", "key_seal_shard", "med_blood_pill", "key_seal"]:
		inv.call("add_item", it_id, 2, true)
	await _frames(2)
	var inv_panel: Node = room.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _frames(4)
	inv_panel.call("cycle_tab", 1)
	inv_panel.call("cycle_tab", 1)
	await _frames(6)
	var img_inv: Image = await _grab()
	cells_chest.append(img_inv)
	inv_panel.call("close_panel", true)
	await _frames(3)
	_make_grid(cells_chest, "t043-b2-chests-drops.png")

	# ==================== 3) t043-b2-mechanisms.png ====================
	var cells_mech: Array[Image] = []

	# 3.1 ch1_05：三声叩钟（横梁 + 小/中/大裂钟）
	await _open_room("ch1_05_broken_bell_corridor")
	_hide_hud()
	var bp_list: Array = room.call("get_room_mechanics", "bell_puzzle") as Array
	var bell_x: float = 420.0
	if not bp_list.is_empty():
		bell_x = (bp_list[0] as Node2D).global_position.x
	await _place_hero(bell_x, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_bells: Image = await _grab()
	cells_mech.append(img_bells)

	# 3.2 ch1_07：易碎裂缝暗墙 + 悬墨灯笼 + 弃剑 abandoned_sword + 古旧石碑
	await _open_room("ch1_07_sword_grave")
	_hide_hud()
	await _place_hero(900.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_wall: Image = await _grab()
	cells_mech.append(img_wall)

	# 3.3 ch1_08：水闸绞盘 + 墨障
	await _open_room("ch1_08_dry_well_cavern")
	_hide_hud()
	var winch_list: Array = room.call("get_room_mechanics", "sluice_winch") as Array
	var winch_x: float = 420.0
	if not winch_list.is_empty():
		winch_x = (winch_list[0] as Node2D).global_position.x
	await _place_hero(winch_x - 40.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_winch: Image = await _grab()
	cells_mech.append(img_winch)

	# 3.4 ch1_04：断桥石柱 + 断桥雾口
	await _open_room("ch1_04")
	_hide_hud()
	await _place_hero(720.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(8)
	var img_pillar: Image = await _grab()
	cells_mech.append(img_pillar)
	_make_grid(cells_mech, "t043-b2-mechanisms.png")

	if room != null:
		room.queue_free()
		await _frames(4)
	for ap in root.get_node("AudioManager").get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.stream = null
	await _frames(4)
	print("T043 B2 CAPTURE ALL DONE")
	quit(0)
