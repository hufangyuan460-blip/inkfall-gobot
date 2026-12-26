extends SceneTree
## T-043 Batch 4 最终 2K/高清实机验收截图（纯实机画面，无调试标注浮层）：
##   1) artifacts/screenshots/t043-final-camp-actors.png   — 营地荒灯亭同屏（主角 112px 2× + 失名铸匠 + 断琴盲女 + 引魂灯 v2/告示牌/残幡 + HUD 中文）
##      单图在真实窗口以 2048×1152 渲染（主机屏幕上限 2048×1152，高于 1440×810 最低要求）。
##   2) artifacts/screenshots/t043-final-combat.png         — 2×3 实机复合（每格 1440×810）：
##        焚门守卫 / 墨蛟 / 4 隐藏精英 / 10 新怪分两组 / 旧怪代表，全部 2× 贴图 scale=0.5。
##   3) artifacts/screenshots/t043-final-props-drops.png    — 2×4 实机复合（每格 1440×810）：
##        四级宝箱闭/开态 / 地面掉落+宝匣奖励图标 / 三钟+悬灯 / 裂墙+弃剑 / 绞盘+悬灯+古碑 /
##        断桥石柱+断桥雾口+竹前景 / 营地引魂灯 v2+告示牌+残幡 / 沉船苇荡背景+竹前景+古碑。
##   4) artifacts/screenshots/t043-final-wysiwyg.png        — 2×1 实机复合（每格 1440×810）：
##        打开行囊（右网格 64×64 图标 / 左 5 穿戴槽+6 饰品槽图标+名称 / 2× 人物预览）+
##        同套装备实机角色 + 地面掉落 + 宝匣奖励同源图标。
## 运行：
##   $env:APPDATA = "$env:TEMP\inkfall-review-t043"
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t043_final.gd

const DEST := "res://artifacts/screenshots/"
const CELL_W := 1440
const CELL_H := 810
const CAMP_W := 2048
const CAMP_H := 1152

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


func _open_room(room_id: String, clear_enemies: bool = true) -> Node:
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
	gs.call("reset_all_time_scale_and_pause", "t043_final_capture")
	hero = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	popup = room.get("chest_reward_popup") as Node
	var st: Node = root.get_node_or_null("StoryToast")
	if st != null:
		st.call("dismiss_all")
	if clear_enemies:
		for n in get_nodes_in_group("enemies"):
			n.queue_free()
		if room.get("active_boss") != null and is_instance_valid(room.get("active_boss")):
			(room.get("active_boss") as Node).queue_free()
		room.set("active_boss", null)
		room.set("boss_fight_active", false)
		gs.set("boss_fight_active", false)
		var bhl: Variant = room.get("_boss_hud_layer")
		if bhl != null and is_instance_valid(bhl):
			(bhl as CanvasLayer).visible = false
	await _frames(3)
	return room


func _hide_hud_toast() -> void:
	if room == null:
		return
	var h: Node = room.get("hud") as Node
	if h != null:
		var tp: Variant = h.get("_toast_panel")
		if tp != null and tp is CanvasItem:
			(tp as CanvasItem).visible = false


func _hide_showcase_props() -> void:
	# 仅在需要纯展示的格子隐藏既有探索道具，避免与展品重叠（不影响真实房间结构/碰撞）
	for c in room.get_children():
		var nm: String = str(c.name)
		if nm.begins_with("ExplorationProp_") or nm.begins_with("LoreTablet_") or nm.begins_with("Notice") or nm.begins_with("Portal_") or nm.begins_with("RoomExitPortal"):
			if c is CanvasItem:
				(c as CanvasItem).visible = false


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


func _spawn_mob(enemy_def_id: String, cap_id: String, x: float, y: float = 230.0, skin_override: String = "", archetype: String = "") -> Node:
	var cfg: Dictionary = {"id": cap_id, "x": x, "y": y}
	if not enemy_def_id.is_empty():
		cfg["enemy_def_id"] = enemy_def_id
	if not skin_override.is_empty():
		cfg["skin_id"] = skin_override
	if not archetype.is_empty():
		cfg["archetype"] = archetype
		cfg["behavior_archetype"] = archetype
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	(mob as Node2D).global_position = Vector2(x, y)
	mob.set_physics_process(false)
	mob.set("_alerted", true)
	mob.z_index = 9
	await _frames(1)
	return mob


func _make_grid(cells: Array, cols: int, rows: int, filename: String, cell_w: int = CELL_W, cell_h: int = CELL_H) -> void:
	if cells.size() != cols * rows:
		push_error("expected %d cells for %s" % [cols * rows, filename])
		quit(5)
		return
	var sheet := Image.create(cell_w * cols, cell_h * rows, false, Image.FORMAT_RGBA8)
	for i in range(cells.size()):
		var cell: Image = cells[i] as Image
		if cell.get_width() != cell_w or cell.get_height() != cell_h:
			push_error("cell %d size %s != %dx%d in %s" % [i, str(cell.get_size()), cell_w, cell_h, filename])
			quit(6)
			return
		sheet.blit_rect(cell, Rect2i(0, 0, cell_w, cell_h), Vector2i((i % cols) * cell_w, (i / cols) * cell_h))
	_save_png(sheet, filename)
	print("Saved ", filename, " ", sheet.get_size())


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


func _make_chest(tier_id: String, cid: String, x: float, opened: bool) -> Node:
	var chest: Node = (load("res://scenes/stages/TreasureChest.gd") as GDScript).new()
	chest.call("configure", {"id": cid, "item_id": tier_id, "x": x, "y": 230.0})
	chest.z_index = 3
	room.add_child(chest)
	if opened:
		chest.call("set_player_near", true)
		chest.call("try_open")
		chest.call("set_player_near", false)
	return chest


func _make_lore_tablet(tid: String, x: float, title_text: String) -> void:
	var tab: Node = (load("res://scenes/stages/LoreTablet.gd") as GDScript).new()
	tab.set("z_index", 5)
	tab.call("configure", {"id": tid, "x": x, "y": 230.0, "title": title_text})
	room.add_child(tab)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t043_final.gd must run with display (not --headless)")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	seed(434)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	root.get_node("InputConfigSystem").call("simulate_device_input", "kb_mouse")
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)

	# ==================== 1) t043-final-camp-actors.png ====================
	# 营地荒灯亭：主角 112px + 失名铸匠 + 断琴盲女 + 引魂灯 v2 + 告示牌/残幡 + HUD 中文
	root.borderless = true
	root.size = Vector2i(CAMP_W, CAMP_H)
	await _frames(8)
	await _open_room("camp_temple")
	await _place_hero(198.0, 1)
	for n in get_nodes_in_group("npcs"):
		n.call("set_player_near", false)
	var lamp: Node = room.get("shrine_lamp") as Node
	if lamp != null and lamp.has_method("set_player_near"):
		lamp.call("set_player_near", false)
	for nb in room.get("notice_boards") as Array:
		if nb != null and nb.has_method("set_player_near"):
			(nb as Node).call("set_player_near", false)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(14)
	var camp_img: Image = await _grab()
	print("[CAMP] framebuffer ", camp_img.get_size())
	var camp_w: int = camp_img.get_width()
	var camp_h: int = camp_img.get_height()
	_save_png(camp_img, "t043-final-camp-actors.png")
	print("Saved t043-final-camp-actors.png ", camp_img.get_size())
	# 恢复 1440×810 用于复合格
	root.size = Vector2i(CELL_W, CELL_H)
	await _frames(8)

	# ==================== 2) t043-final-combat.png (2×3) ====================
	var cells_combat: Array = []

	# 2.1 焚门守卫（pro_04）
	await _open_room("pro_04", false)
	var gk: Node = room.get("active_boss") as Node
	await _place_hero(430.0, 1)
	room.set("active_boss", gk)
	if gk != null:
		gk.call("wake_up")
	await _physics(14)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(6)
	var img_gk: Image = await _grab()
	cells_combat.append(img_gk)
	print("[COMBAT] gatekeeper ", img_gk.get_size())

	# 2.2 守桥人·墨蛟（ch1_04）
	await _open_room("ch1_04", false)
	var mj: Node = room.get("active_boss") as Node
	await _place_hero(350.0, 1)
	room.set("active_boss", mj)
	if mj != null:
		mj.call("wake_up")
	await _physics(14)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(6)
	var img_mj: Image = await _grab()
	cells_combat.append(img_mj)
	print("[COMBAT] mojia ", img_mj.get_size())

	# 2.3 4 名隐藏精英同屏（ch1_13 空地，镜头锁定左侧 0..480）
	await _open_room("ch1_13_ink_vault_sanctum")
	_hide_showcase_props()
	await _place_hero(40.0, 1)
	var elites: Array = [
		["elite_faceless_bellringer", "cap_elite_bell", 118.0],
		["elite_well_warden", "cap_elite_well", 208.0],
		["elite_marsh_helmsman", "cap_elite_marsh", 298.0],
		["elite_stele_deacon_ex", "cap_elite_deacon", 392.0],
	]
	for e in elites:
		await _spawn_mob(str(e[0]), str(e[1]), float(e[2]))
	await _frames(8)
	root.get_node("StoryToast").call("dismiss_all")
	var img_elites: Image = await _grab()
	cells_combat.append(img_elites)
	print("[COMBAT] elites ", img_elites.get_size())

	# 2.4 10 新怪 A（5 窄体）
	await _open_room("ch1_13_ink_vault_sanctum")
	_hide_showcase_props()
	await _place_hero(40.0, 1)
	var new_a: Array = [
		["enemy_fire_puppet", "cap_new_fire", 118.0],
		["enemy_chain_ferryman", "cap_new_chain", 198.0],
		["enemy_kite_child", "cap_new_kite", 278.0],
		["enemy_weeping_scroll", "cap_new_scroll", 358.0],
		["enemy_bronze_drummer", "cap_new_drummer", 438.0],
	]
	for e in new_a:
		await _spawn_mob(str(e[0]), str(e[1]), float(e[2]))
	await _frames(8)
	root.get_node("StoryToast").call("dismiss_all")
	var img_new_a: Image = await _grab()
	cells_combat.append(img_new_a)
	print("[COMBAT] new_a ", img_new_a.get_size())

	# 2.5 10 新怪 B（5 宽体）
	await _open_room("ch1_13_ink_vault_sanctum")
	_hide_showcase_props()
	await _place_hero(40.0, 1)
	var new_b: Array = [
		["enemy_bamboo_spear_corpse", "cap_new_spear", 108.0],
		["enemy_lantern_mimic", "cap_new_mimic", 192.0],
		["enemy_cinnabar_beetle", "cap_new_beetle", 286.0],
		["enemy_drowned_oarsman", "cap_new_oarsman", 370.0],
		["enemy_forbidden_page_wraith", "cap_new_wraith", 448.0],
	]
	for e in new_b:
		await _spawn_mob(str(e[0]), str(e[1]), float(e[2]))
	await _frames(8)
	root.get_node("StoryToast").call("dismiss_all")
	var img_new_b: Image = await _grab()
	cells_combat.append(img_new_b)
	print("[COMBAT] new_b ", img_new_b.get_size())

	# 2.6 旧怪代表 6 种（序章/第一章既有）
	await _open_room("ch1_13_ink_vault_sanctum")
	_hide_showcase_props()
	await _place_hero(36.0, 1)
	var olds: Array = [
		["cap_old_sweep", 90.0, "enemy_sweep_servant", "sweep_servant"],
		["cap_old_red", 156.0, "enemy_red_blade_soldier", "red_blade_soldier"],
		["cap_old_archer", 220.0, "enemy_talisman_archer", "talisman_archer"],
		["cap_old_shield", 285.0, "enemy_tablet_shield_guard", "tablet_shield_guard"],
		["cap_old_shadow", 352.0, "enemy_eave_ink_shadow", "eave_ink_shadow"],
		["cap_old_wraith", 430.0, "enemy_miasma_lantern_wraith", "miasma_lantern_wraith"],
	]
	for o in olds:
		await _spawn_mob("", str(o[0]), float(o[1]), 230.0, str(o[2]), str(o[3]))
	await _frames(8)
	root.get_node("StoryToast").call("dismiss_all")
	var img_old: Image = await _grab()
	cells_combat.append(img_old)
	print("[COMBAT] old ", img_old.get_size())
	_make_grid(cells_combat, 2, 3, "t043-final-combat.png")

	# ==================== 3) t043-final-props-drops.png (2×4) ====================
	var cells_props: Array = []

	# 3.1 四级宝箱闭态 ×4 + 开态 ×4（ch1_01 空地，同级专属闭/开贴图）
	await _open_room("ch1_01")
	_hide_showcase_props()
	var tiers: Array[String] = ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion"]
	var cx0: Array[float] = [1210.0, 1244.0, 1278.0, 1312.0]
	var cx1: Array[float] = [1376.0, 1410.0, 1444.0, 1478.0]
	for i in range(4):
		_make_chest(tiers[i], "cap_closed_%d" % i, cx0[i], false)
		_make_chest(tiers[i], "cap_open_%d" % i, cx1[i], true)
	await _place_hero(1344.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	root.get_node("StoryToast").call("dismiss_all")
	_hide_hud_toast()
	await _frames(2)
	var img_chests: Image = await _grab()
	cells_props.append(img_chests)
	print("[PROPS] chests ", img_chests.get_size())

	# 3.2 地面掉落 + 宝匣奖励图标（同源 64×64 2× 图标）
	await _open_room("ch1_01")
	_hide_showcase_props()
	var drops: Array[String] = ["ink_jade_shard", "med_ink_pill", "key_seal_shard", "bp_ch1_xuanmo_heavy_sword", "wpn_ch1_patrol_spear", "arm_ch1_old_guard_armor"]
	for i in range(drops.size()):
		_spawn_drop(str(drops[i]), 1600.0 + float(i) * 42.0)
	await _place_hero(1860.0, -1)
	root.get_node("StoryToast").call("dismiss_all")
	if popup != null:
		var pitems: Array = []
		for pid in ["bp_ch1_xuanmo_heavy_sword", "bp_ch1_cangqing_qi_ring", "ch1_torn_seal_strip", "key_seal_shard", "med_ink_pill"]:
			var d: Dictionary = dl.call("get_item", pid) as Dictionary
			pitems.append({"item_id": pid, "name": str(d.get("name", pid)), "icon_path": str(d.get("icon_path", "")), "rarity": str(d.get("rarity", "common")), "quantity": 1})
		popup.call("set_auto_dismiss_seconds", 60.0)
		popup.call("show_rewards", {"title": "宝匣所得", "chest_rarity": "mystic", "bonus_energy": 0, "items": pitems})
	await _frames(10)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(2)
	var img_drops: Image = await _grab()
	cells_props.append(img_drops)
	print("[PROPS] drops ", img_drops.get_size())
	if popup != null:
		popup.call("dismiss")
	await _frames(3)

	# 3.3 三钟横梁 + 悬墨灯笼（ch1_05 断钟残廊 + 竹前景）
	await _open_room("ch1_05_broken_bell_corridor")
	await _place_hero(690.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_bells: Image = await _grab()
	cells_props.append(img_bells)
	print("[PROPS] bells ", img_bells.get_size())

	# 3.4 裂墙 + 悬墨灯笼 + 弃剑/古碑（ch1_07）
	await _open_room("ch1_07_sword_grave")
	await _place_hero(850.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_wall: Image = await _grab()
	cells_props.append(img_wall)
	print("[PROPS] wall ", img_wall.get_size())

	# 3.5 水闸绞盘 + 悬墨灯笼 + 火盆 + 古碑（ch1_08 枯井墨窟）
	await _open_room("ch1_08_dry_well_cavern")
	await _place_hero(760.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_winch: Image = await _grab()
	cells_props.append(img_winch)
	print("[PROPS] winch ", img_winch.get_size())

	# 3.6 断桥石柱 + 断桥雾口 + 悬墨灯笼 + 竹前景（ch1_04）
	await _open_room("ch1_04")
	await _place_hero(700.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_bridge: Image = await _grab()
	cells_props.append(img_bridge)
	print("[PROPS] bridge ", img_bridge.get_size())

	# 3.7 沉船苇荡背景 + 竹前景 + 古碑 + 残幡 + 裂墙（ch1_10）
	await _open_room("ch1_10_sunken_reed_marsh")
	await _place_hero(1020.0, -1)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_reed: Image = await _grab()
	cells_props.append(img_reed)
	print("[PROPS] reed ", img_reed.get_size())

	# 3.8 营地引魂灯 v2 + 告示牌 + 残幡 + 2 NPC（camp_temple）
	await _open_room("camp_temple")
	await _place_hero(198.0, 1)
	for n in get_nodes_in_group("npcs"):
		n.call("set_player_near", false)
	var lamp2: Node = room.get("shrine_lamp") as Node
	if lamp2 != null and lamp2.has_method("set_player_near"):
		lamp2.call("set_player_near", false)
	root.get_node("StoryToast").call("dismiss_all")
	await _frames(12)
	var img_camp2: Image = await _grab()
	cells_props.append(img_camp2)
	print("[PROPS] camp ", img_camp2.get_size())
	_make_grid(cells_props, 2, 4, "t043-final-props-drops.png")

	# ==================== 4) t043-final-wysiwyg.png (2×1) ====================
	var cells_wys: Array = []
	var bag_items: Array = [
		"wpn_ch1_bamboo_blade", "wpn_ch1_frost_sword", "wpn_ch1_xuanmo_sword", "wpn_ch1_reed_spear", "wpn_ch1_ferry_spear",
		"wpn_ch1_halberd", "wpn_ch1_patrol_spear", "wpn_v9_iron_greatsword", "wpn_ch1_stone_greatsword", "wpn_ch1_bell_greatsword",
		"wpn_v9_mountain_hammer", "wpn_v9_iron_hammer", "wpn_v9_breaker_hammer", "wpn_ch1_bell_hammer", "wpn_v9_bamboo_dart",
		"wpn_v9_ink_dart", "wpn_v9_frost_dart", "arm_ch1_stop_raincoat", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
		"arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps", "boot_ch1_cloth_wraps", "boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves",
		"head_ch1_bamboo_hat", "head_ch1_ink_crown", "head_ch1_jade_crown", "clk_ch1_ink_cloak", "clk_ch1_cloud_cloak",
		"trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard", "trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm",
	]
	var equipped_weapon: String = "wpn_ch1_nameless_sword"
	var equipped_trinkets: Array = ["trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard", "trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm", "trk_ch1_bridge_bell"]

	# 4.1 行囊：5 穿戴槽 + 6 饰品槽 + 2× 人物预览 + 右侧 64×64 网格
	await _open_room("camp_temple")
	_equip_set(equipped_weapon, "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak", equipped_trinkets)
	_fill_bag(bag_items)
	await _place_hero(205.0, 1)
	root.get_node("StoryToast").call("dismiss_all")
	panel.call("open_panel")
	await _frames(10)
	var img_bag: Image = await _grab()
	cells_wys.append(img_bag)
	print("[WYSIWYG] bag ", img_bag.get_size())
	panel.call("close_panel", true)
	await _frames(4)

	# 4.2 同套装备实机角色 + 地面掉落 + 宝匣奖励同源图标
	await _open_room("ch1_01")
	_hide_showcase_props()
	_equip_set(equipped_weapon, "arm_ch1_grey_shirt", "boot_ch1_ink_treads", "head_ch1_cloth_band", "clk_ch1_tattered_cloak", equipped_trinkets)
	await _place_hero(1200.0, -1)
	var world_drops: Array = [equipped_weapon, "arm_ch1_grey_shirt", "head_ch1_cloth_band", equipped_trinkets[0], equipped_trinkets[5]]
	for i in range(world_drops.size()):
		_spawn_drop(str(world_drops[i]), 1080.0 + float(i) * 24.0, 223.0)
	hero.call("debug_hold_weapon_in_hand_ms", 60000)
	root.get_node("StoryToast").call("dismiss_all")
	_hide_hud_toast()
	await _frames(6)
	if popup != null:
		var pitems2: Array = []
		for pid in [equipped_weapon, "arm_ch1_grey_shirt", "head_ch1_cloth_band", "trk_ch1_blank_tag", "trk_ch1_bridge_bell"]:
			var d2: Dictionary = dl.call("get_item", pid) as Dictionary
			pitems2.append({"item_id": pid, "name": str(d2.get("name", pid)), "icon_path": str(d2.get("icon_path", "")), "rarity": str(d2.get("rarity", "common")), "quantity": 1})
		popup.call("set_auto_dismiss_seconds", 60.0)
		popup.call("show_rewards", {"title": "宝匣所得", "chest_rarity": "unique", "bonus_energy": 0, "items": pitems2})
	await _frames(10)
	root.get_node("StoryToast").call("dismiss_all")
	_hide_hud_toast()
	await _frames(2)
	_hide_hud_toast()
	var img_wow: Image = await _grab()
	cells_wys.append(img_wow)
	print("[WYSIWYG] world ", img_wow.get_size())
	if popup != null:
		popup.call("dismiss")
	hero.call("debug_expire_hand_hold")
	_make_grid(cells_wys, 2, 1, "t043-final-wysiwyg.png")

	if room != null:
		room.queue_free()
		await _frames(4)
	for ap in root.get_node("AudioManager").get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.stream = null
	await _frames(4)
	print("T043 FINAL CAPTURE ALL DONE")
	quit(0)
