extends SceneTree
## 截取核心扩展框架三大水墨 UI 面板（背包 / 五墨灵盘 / 引魂灯菜单）1440×810 真机画面用于视觉核验。

func _initialize() -> void:
	call_deferred("_run_capture")


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		var abs_path: String = ProjectSettings.globalize_path("res://artifacts/screenshots/" + filename)
		img.save_png(abs_path)
		print("Saved screenshot: ", abs_path, " (", img.get_width(), "x", img.get_height(), ")")


func _run_capture() -> void:
	await process_frame
	var gs: Node = root.get_node("GameState")
	var sb: Node = root.get_node("SkillBoardSystem")
	var inv: Node = root.get_node("InventorySystem")
	var ms: Node = root.get_node("MasterySystem")
	var lc: Node = root.get_node("LootChestSystem")

	gs.call("start_new_journey")
	# 注入真实第一章测试数据以便展示完整视觉态
	gs.call("add_ink_energy", "xuanmo", 8)
	gs.call("add_ink_energy", "feibai", 6)
	gs.call("add_ink_energy", "cangqing", 4)
	gs.call("add_ink_energy", "hupo", 3)
	gs.call("add_ink_energy", "zhusha", 5)

	sb.call("unlock_node", "xm_t1_iron_body")
	sb.call("unlock_node", "xm_t2_trinket_slot")
	sb.call("unlock_node", "fb_t1_swift_step")

	inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true)
	inv.call("add_item", "wpn_ch1_vermilion_cleaver", 1, true)
	inv.call("add_item", "arm_ch1_amber_cuirass", 1, true)
	inv.call("add_item", "trk_ch1_wind_bell", 1, true)
	inv.call("add_item", "trk_ch1_soul_lantern_seal", 1, true)
	inv.call("add_item", "chest_wood", 2, true)
	inv.call("add_item", "chest_vermilion", 1, true)
	inv.call("add_item", "key_iron", 4, true)
	inv.call("add_item", "key_seal", 1, true)
	inv.call("add_item", "ink_crystal", 6, true)

	ms.call("add_mastery", "wpn_ch1_iron_jian", 100)
	ms.call("add_mastery", "arm_ch1_linen_robe", 100)
	ms.call("equip_passive", "pas_ch1_iron_edge", 0)

	gs.call("set_current_room", "camp_temple")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	await process_frame

	# 1. 背包面板（悬停对比朱砂金武器）
	var inv_panel: Node = camp_inst.get("inventory_panel")
	inv_panel.call("open_panel")
	await _save_shot("v3-inventory-panel.png")
	inv_panel.call("close_panel")

	# 2. 五墨灵盘面板
	var sb_panel: Node = camp_inst.get("skill_board_panel")
	sb_panel.call("open_panel")
	await _save_shot("v3-skill-board-panel.png")
	sb_panel.call("close_panel")

	# 3. 引魂灯菜单（神识装配页签 + 钥匙合炼页签）
	var shrine_menu: Node = camp_inst.get("shrine_menu")
	shrine_menu.call("open_menu", "passives")
	await _save_shot("v3-shrine-passives.png")
	shrine_menu.call("close_menu")

	shrine_menu.call("open_menu", "keys")
	await _save_shot("v3-shrine-keys.png")
	shrine_menu.call("close_menu")

	# 4. GM 调试面板（F1）
	var dbg_panel: Node = camp_inst.get("debug_panel")
	if dbg_panel != null:
		dbg_panel.call("open_panel")
		await _save_shot("v3-debug-panel.png")
		dbg_panel.call("close_panel")

	camp_inst.queue_free()
	await process_frame
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	quit(0)
