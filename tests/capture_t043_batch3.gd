extends SceneTree
## T-043 Batch 3 实机验收截图（1440×810 原生窗口，canvas_items + fractional + NEAREST）：
##   1) artifacts/screenshots/t043-b3-bag-wysiwyg.png — 2×2 实机复合（每格 1440×810）：
##        行囊全装备（右网格 64×64 图标 / 左 5 穿戴槽 + 6 饰品槽图标+名称 / 2× 人物预览）
##        × 两套换装 + 实机角色/地面掉落/ChestRewardPopup 同源对照
##   2) artifacts/screenshots/t043-b3-equipment-lineup.png — 2×3 实机复合：
##        6 套造型（含 6 件 P0 升级衣装代表）+ 背负长剑/长枪/战锤 + 手持大剑/暗器/长剑 对比
## 运行：
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t043_batch3.gd

const DEST := "res://artifacts/screenshots/"
const CELL_W := 1440
const CELL_H := 810

var gs: Node
var dl: Node
var inv: Node
var room: Node
var hero: Node
var panel: Node
var popup: Node


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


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
	gs.call("reset_all_time_scale_and_pause", "t043_b3_capture")
	hero = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	popup = room.get("chest_reward_popup") as Node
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


func _equip_item(item_id: String, slot: String = "") -> void:
	var uids: Array = inv.call("add_item", item_id, 1, true) as Array
	if uids.is_empty():
		return
	var target: String = slot
	if target.is_empty():
		var def: Dictionary = dl.call("get_item", item_id) as Dictionary
		target = "trinket_0" if str(def.get("slot", "")) == "trinket" else str(def.get("slot", ""))
	inv.call("equip_instance", str(uids[0]), target, true)


func _equip_set(weapon_id: String, armor_id: String, boots_id: String, head_id: String, cloak_id: String, trinkets: Array) -> void:
	inv.call("reset_for_new_journey")
	gs.computed_stats["trinket_slots"] = 6
	_equip_item(weapon_id, "weapon")
	_equip_item(armor_id, "armor")
	_equip_item(boots_id, "boots")
	_equip_item(head_id, "head")
	_equip_item(cloak_id, "cloak")
	for i in range(trinkets.size()):
		gs.computed_stats["trinket_slots"] = 6
		_equip_item(str(trinkets[i]), "trinket_%d" % i)
	gs.call("recalculate_player_stats")
	gs.computed_stats["trinket_slots"] = 6


func _fill_bag(ids: Array) -> void:
	for iid in ids:
		inv.call("add_item", str(iid), 1, true)


func _spawn_drop(item_id: String, x: float, y: float = 223.0) -> void:
	var pu: Node = room.call("_spawn_loot_pickup", item_id, Vector2(x, y)) as Node
	if pu != null:
		pu.set("_landed", true)
		pu.set("global_position", Vector2(x, y))
		pu.set("_base_y", y)
		pu.z_index = 9


func _make_grid(cells: Array, cols: int, rows: int, filename: String) -> void:
	if cells.size() != cols * rows:
		push_error("expected %d cells for %s" % [cols * rows, filename])
		quit(5)
		return
	var sheet := Image.create(CELL_W * cols, CELL_H * rows, false, Image.FORMAT_RGBA8)
	for i in range(cells.size()):
		var cell: Image = cells[i] as Image
		sheet.blit_rect(cell, Rect2i(0, 0, CELL_W, CELL_H), Vector2i((i % cols) * CELL_W, (i / cols) * CELL_H))
	_save_png(sheet, filename)
	print("Saved ", filename, " ", sheet.get_size())


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t043_batch3.gd must run with display (not --headless)")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	seed(433)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	root.get_node("InputConfigSystem").call("simulate_device_input", "kb_mouse")
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)

	var bag_a: Array = [
		"wpn_ch1_bamboo_blade", "wpn_ch1_frost_sword", "wpn_ch1_xuanmo_sword", "wpn_ch1_reed_spear", "wpn_ch1_ferry_spear",
		"wpn_ch1_halberd", "wpn_ch1_patrol_spear", "wpn_v9_iron_greatsword", "wpn_ch1_stone_greatsword", "wpn_ch1_bell_greatsword",
		"wpn_v9_mountain_hammer", "wpn_v9_iron_hammer", "wpn_v9_breaker_hammer", "wpn_ch1_bell_hammer", "wpn_v9_bamboo_dart",
		"wpn_v9_ink_dart", "wpn_v9_frost_dart", "arm_ch1_stop_raincoat", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
		"arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps", "boot_ch1_cloth_wraps", "boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves",
		"head_ch1_bamboo_hat", "head_ch1_ink_crown", "head_ch1_jade_crown", "clk_ch1_ink_cloak", "clk_ch1_cloud_cloak",
	]
	var bag_b: Array = [
		"wpn_v9_crimson_sword", "wpn_v9_crimson_spear", "wpn_v9_crimson_hammer", "wpn_v9_crimson_dart", "wpn_ch1_bridge_remnant",
		"wpn_ch1_nameless_sword", "wpn_ch1_xuanmo_greatsword", "wpn_ch1_warhammer", "wpn_ch1_shadow_dart", "wpn_v9_crimson_sword",
		"arm_ch1_grey_shirt", "arm_ch1_stop_raincoat", "arm_ch1_night_vest", "arm_ch1_old_guard_armor", "arm_ch1_ink_heavy_armor",
		"boot_ch1_cloth_wraps", "boot_ch1_ink_treads", "boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves", "head_ch1_cloth_band",
		"head_ch1_bamboo_hat", "head_ch1_ink_crown", "head_ch1_jade_crown", "clk_ch1_tattered_cloak", "clk_ch1_ink_cloak",
		"clk_ch1_cloud_cloak", "trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard", "trk_ch1_ink_jade_ring",
	]

	# ==================== 1) t043-b3-bag-wysiwyg.png ====================
	var cells_bag: Array[Image] = []
	await _open_room("camp_temple")
	_hide_hud()
	# 1.1 行囊：P0 升级衣装 + 6 饰品 + 30 件背包图标
	_equip_set("wpn_ch1_nameless_sword", "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak",
		["trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard", "trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm", "trk_ch1_bridge_bell"])
	_fill_bag(bag_a)
	await _place_hero(205.0, 1)
	panel.call("open_panel")
	await _frames(6)
	cells_bag.append(await _grab())
	panel.call("close_panel", true)
	await _frames(3)

	# 1.2 行囊：另一套造型（守山旧铠/裂翠玉冠/云纹残墨氅/玄铁朱砂胫甲 + 朱砂照夜剑 + 另 6 饰品）
	_equip_set("wpn_v9_crimson_sword", "arm_ch1_old_guard_armor", "boot_ch1_cinnabar_greaves", "head_ch1_jade_crown", "clk_ch1_cloud_cloak",
		["trk_ch1_bell_echo_charm", "trk_ch1_ferry_lantern_jade", "trk_ch1_broken_string_pendant", "trk_ch1_dragon_jade_pendant", "trk_ch1_blank_tag", "trk_ch1_bridge_bell"])
	_fill_bag(bag_b)
	await _place_hero(205.0, 1)
	panel.call("open_panel")
	await _frames(6)
	cells_bag.append(await _grab())
	panel.call("close_panel", true)
	await _frames(3)

	# 1.3 实机角色 + 地面掉落同源对照（第一套造型 + 8 件装备掉落）
	_equip_set("wpn_ch1_nameless_sword", "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak",
		["trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard", "trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm", "trk_ch1_bridge_bell"])
	await _place_hero(205.0, 1)
	var drops_a: Array = ["wpn_ch1_nameless_sword", "wpn_ch1_patrol_spear", "wpn_ch1_warhammer", "wpn_ch1_xuanmo_greatsword", "wpn_ch1_shadow_dart", "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "trk_ch1_blank_tag"]
	for i in range(drops_a.size()):
		_spawn_drop(str(drops_a[i]), 150.0 + float(i) * 16.0, 223.0)
	await _frames(6)
	cells_bag.append(await _grab())

	# 1.4 实机角色手持 + 地面掉落 + ChestRewardPopup 装备图标同源
	_equip_set("wpn_v9_crimson_sword", "arm_ch1_old_guard_armor", "boot_ch1_cinnabar_greaves", "head_ch1_jade_crown", "clk_ch1_cloud_cloak",
		["trk_ch1_bell_echo_charm", "trk_ch1_ferry_lantern_jade", "trk_ch1_broken_string_pendant", "trk_ch1_dragon_jade_pendant", "trk_ch1_blank_tag", "trk_ch1_bridge_bell"])
	await _place_hero(205.0, 1)
	hero.call("debug_hold_weapon_in_hand_ms", 60000)
	await _frames(3)
	for i in range(4):
		_spawn_drop(str(drops_a[i]), 150.0 + float(i) * 18.0, 223.0)
	if popup != null:
		var pitems: Array = []
		for pid in ["wpn_v9_crimson_sword", "arm_ch1_old_guard_armor", "head_ch1_jade_crown", "trk_ch1_dragon_jade_pendant"]:
			var d: Dictionary = dl.call("get_item", pid) as Dictionary
			pitems.append({"item_id": pid, "name": str(d.get("name", pid)), "icon_path": str(d.get("icon_path", "")), "rarity": str(d.get("rarity", "common")), "quantity": 1})
		popup.call("set_auto_dismiss_seconds", 60.0)
		popup.call("show_rewards", {"title": "Batch3 装备图标同源", "chest_rarity": "unique", "bonus_energy": 0, "items": pitems})
	await _frames(6)
	cells_bag.append(await _grab())
	if popup != null:
		popup.call("dismiss")
	hero.call("debug_expire_hand_hold")
	_make_grid(cells_bag, 2, 2, "t043-b3-bag-wysiwyg.png")

	# ==================== 2) t043-b3-equipment-lineup.png ====================
	var cells_line: Array[Image] = []
	# 2.1 旧观灰衫 + 素布头巾 + 残墨披风 + 踏墨云靴 + 背负无名铁剑
	await _open_room("camp_temple")
	_hide_hud()
	_equip_set("wpn_ch1_nameless_sword", "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak", [])
	await _place_hero(205.0, 1)
	await _frames(4)
	cells_line.append(await _grab())
	# 2.2 巡夜短褐 + 遮雨斗笠 + 墨染玄氅 + 巡山布靴 + 背负巡山铁枪
	_equip_set("wpn_ch1_patrol_spear", "arm_ch1_night_vest", "boot_ch1_cloth_wraps", "head_ch1_bamboo_hat", "clk_ch1_ink_cloak", [])
	await _place_hero(205.0, 1)
	await _frames(4)
	cells_line.append(await _grab())
	# 2.3 守山旧铠 + 玄墨束冠 + 云纹残墨氅 + 玄铁朱砂胫甲 + 背负镇阶重锤
	_equip_set("wpn_ch1_warhammer", "arm_ch1_old_guard_armor", "boot_ch1_cinnabar_greaves", "head_ch1_ink_crown", "clk_ch1_cloud_cloak", [])
	await _place_hero(205.0, 1)
	await _frames(4)
	cells_line.append(await _grab())
	# 2.4 止步蓑衣 + 裂翠玉冠 + 玄墨重铠 + 铁鳞护胫 + 手持重岳大剑
	_equip_set("wpn_ch1_xuanmo_greatsword", "arm_ch1_stop_raincoat", "boot_ch1_iron_greaves", "head_ch1_jade_crown", "clk_ch1_ink_cloak", [])
	await _place_hero(205.0, 1)
	hero.call("debug_hold_weapon_in_hand_ms", 60000)
	await _frames(4)
	cells_line.append(await _grab())
	hero.call("debug_expire_hand_hold")
	# 2.5 朱砂束腕衣 + 踏墨云靴 + 残墨披风 + 手持残页飞羽镖
	_equip_set("wpn_ch1_shadow_dart", "arm_ch1_cinnabar_wraps", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak", [])
	await _place_hero(205.0, 1)
	hero.call("debug_hold_weapon_in_hand_ms", 60000)
	await _frames(4)
	cells_line.append(await _grab())
	hero.call("debug_expire_hand_hold")
	# 2.6 旧观灰衫 + 玄墨束冠 + 墨染玄氅 + 踏墨云靴 + 手持朱砂照夜剑
	_equip_set("wpn_v9_crimson_sword", "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_ink_crown", "clk_ch1_ink_cloak", [])
	await _place_hero(205.0, 1)
	hero.call("debug_hold_weapon_in_hand_ms", 60000)
	await _frames(4)
	cells_line.append(await _grab())
	hero.call("debug_expire_hand_hold")
	_make_grid(cells_line, 2, 3, "t043-b3-equipment-lineup.png")

	if room != null:
		room.queue_free()
		await _frames(4)
	for ap in root.get_node("AudioManager").get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.stream = null
	await _frames(4)
	print("T043 B3 CAPTURE ALL DONE")
	quit(0)
