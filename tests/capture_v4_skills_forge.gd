extends SceneTree
## 截取第一章主动招式实战（青岚剑气+护心魂盾+右下 Q/R 徽章）、五墨灵盘装槽与引魂灯器炉锻造 1440×810 真机画面。

func _initialize() -> void:
	call_deferred("_run_capture")


func _save_shot(filename: String) -> void:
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
	var ask: Node = root.get_node("ActiveSkillSystem")

	# 1. StageScene 满配号实战：释放「引魂护心灯」魂盾 + 「青岚剑气」穿透月弧
	gs.call("start_new_journey")
	gs.call("set_current_room", "mountain_steps")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var stage_inst: Node = stage_packed.instantiate()
	root.add_child(stage_inst)
	await process_frame

	var dbg: Node = stage_inst.get("debug_panel")
	dbg.call("load_preset_maxed")
	var player: Node2D = stage_inst.get("player") as Node2D
	player.global_position = Vector2(260.0, 230.0)
	player.call("set_facing", 1)
	ask.call("equip_skill", 0, "skill_hupo_ward", true)
	ask.call("equip_skill", 1, "skill_cangqing_wave", true)
	player.call("try_cast_active_skill", 0)
	player.call("try_cast_active_skill", 1)
	await physics_frame
	await physics_frame
	await physics_frame
	await _save_shot("v4-active-skill-wave-hud.png")

	# 2. 五墨灵盘：选中已解锁主动招式节点展示 [Q]/[R] 装配按钮
	var sb_panel: Node = stage_inst.get("skill_board_panel")
	sb_panel.call("open_panel")
	sb_panel.call("_on_node_selected", "cq_t2_sword_wave")
	await _save_shot("v4-skill-board-bind.png")
	sb_panel.call("close_panel")
	stage_inst.queue_free()
	await process_frame

	# 3. 栖云观引魂灯：打开「器炉锻造」页签展示图谱锻造与残墨晶洗练
	gs.call("set_current_room", "camp_temple")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	var shrine_menu: Node = camp_inst.get("shrine_menu")
	shrine_menu.call("open_menu", "forge")
	await _save_shot("v4-shrine-forge.png")
	shrine_menu.call("close_menu")
	camp_inst.queue_free()
	await process_frame

	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	quit(0)
