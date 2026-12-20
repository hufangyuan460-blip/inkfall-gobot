extends SceneTree
## 《墨劫》V6 全面重构真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/v6-*.png 共 11 张，逐张目视验收美术换血 / 5 幕序章 / 战斗特效 / UI 图标 / GM 面板。

const OUT_REL: String = "res://artifacts/screenshots/"


func _initialize() -> void:
	call_deferred("_run")


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("[SHOT] null image for ", filename)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var abs_path: String = ProjectSettings.globalize_path(OUT_REL + filename)
	var err: Error = img.save_png(abs_path)
	print("[SHOT] saved %s (%dx%d, err=%d)" % [abs_path, img.get_width(), img.get_height(), err])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await _wait_frames(3)

	var gs: Node = root.get_node("GameState")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var inv: Node = root.get_node("InventorySystem")
	var ms: Node = root.get_node("MasterySystem")
	var exec_ov: Node = root.get_node("InkExecutionOverlay")
	var st: Node = root.get_node("StoryToast")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")

	# ---------------- 1. 第 1 幕 · 提灯拔剑 ----------------
	gs.call("start_new_journey")
	gs.set("current_room_id", "prologue_act1")
	gs.set("pending_spawn_key", "default")
	var act1: Node = stage_packed.instantiate()
	root.add_child(act1)
	await _wait_frames(3)
	var p1: Node2D = act1.get("player") as Node2D
	var sis: Node = act1.get("sword_in_stone")
	if p1 != null:
		p1.global_position = Vector2(286.0, 230.0)
		p1.call("set_facing", 1)
	if sis != null:
		sis.call("set_player_near", true)
	await _wait_frames(36)
	await _save_shot("v6-act1-fog-sword.png")
	act1.queue_free()
	await _wait_frames(2)

	# ---------------- 2. 第 2 幕 · 雨夜石阶红光弹反 ----------------
	gs.set("prologue_sword_drawn", true)
	gs.set("current_room_id", "prologue_act2")
	gs.set("pending_spawn_key", "from_left")
	var act2: Node = stage_packed.instantiate()
	root.add_child(act2)
	await _wait_frames(3)
	var p2: Node2D = act2.get("player") as Node2D
	var red_blade: Node = act2.get_node_or_null("Enemy_pro_act2_red_blade")
	if p2 != null:
		p2.global_position = Vector2(982.0, 230.0)
		p2.call("set_facing", 1)
		p2.call("set", "lantern_aura_enabled", false)
		gs.set("stamina", 72.0)
		p2.call("start_parry")
	if red_blade != null:
		red_blade.global_position = Vector2(1042.0, 230.0)
		red_blade.set("_state", 2) # WINDUP
		red_blade.set("_is_red_glint_windup", true)
		red_blade.set("_state_timer", 0.40)
		red_blade.set("_facing", -1)
		red_blade.set("_anim_clock", 0.12)
	if p2 != null and red_blade != null:
		var vfx: ParryDeflectVfx = ParryDeflectVfx.new()
		vfx.global_position = p2.global_position + Vector2(18.0, -24.0)
		vfx.setup("parry", 1)
		act2.add_child(vfx)
	await _wait_frames(30)
	if p2 != null:
		p2.call("start_parry")
		var vfx2: ParryDeflectVfx = ParryDeflectVfx.new()
		vfx2.global_position = p2.global_position + Vector2(18.0, -24.0)
		vfx2.setup("parry", 1)
		act2.add_child(vfx2)
	if red_blade != null:
		red_blade.global_position = Vector2(1042.0, 230.0)
		red_blade.set("_state", 2)
		red_blade.set("_is_red_glint_windup", true)
		red_blade.set("_state_timer", 0.40)
		red_blade.set("_facing", -1)
		red_blade.set("_anim_clock", 0.12)
	await _wait_frames(2)
	await _save_shot("v6-act2-steps-parry.png")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	act2.queue_free()
	await _wait_frames(2)

	# ---------------- 3. 第 3 幕 · 断墙竹廊暗室与墨波 ----------------
	ask.call("unlock_all_four_ink_arts")
	gs.call("add_ink_intent", 100.0)
	gs.set("current_room_id", "prologue_act3")
	gs.set("pending_spawn_key", "from_left")
	var act3: Node = stage_packed.instantiate()
	root.add_child(act3)
	await _wait_frames(3)
	var p3: Node2D = act3.get("player") as Node2D
	# 为了让截图同时展现四枚技能图标与场上墨波残简，强制恢复残简展示态
	var scrolls3: Array = act3.get("skill_scrolls")
	if not scrolls3.is_empty():
		scrolls3[0].set("is_collected", false)
		var sc_icon: Variant = scrolls3[0].get("_icon")
		if sc_icon is CanvasItem:
			(sc_icon as CanvasItem).visible = true
		var sc_glow: Variant = scrolls3[0].get("_glow")
		if sc_glow is CanvasItem:
			(sc_glow as CanvasItem).visible = true
	var walls: Array = act3.get("breakable_walls")
	if not walls.is_empty():
		walls[0].call("hit_by_player", 1, false)
	await _wait_frames(20)
	if p3 != null:
		p3.global_position = Vector2(408.0, 230.0)
		p3.call("set_facing", 1)
		gs.call("add_ink_intent", 100.0)
	var chests3: Array = act3.get("chests")
	if not chests3.is_empty():
		chests3[0].call("set_player_near", true)
	var scrolls3b: Array = scrolls3
	if not scrolls3b.is_empty():
		scrolls3b[0].call("set_player_near", false)
	var key_pickup: Node = (load("res://scenes/enemies/LootPickup.gd") as GDScript).new()
	key_pickup.z_index = 8
	key_pickup.call("setup", "key_iron", Vector2(468.0, 224.0), 230.0)
	act3.add_child(key_pickup)
	await _wait_frames(44)
	await _save_shot("v6-act3-corridor-secret.png")
	act3.queue_free()
	await _wait_frames(2)

	# ---------------- 4. 第 4 幕 · 立体混战 + 精通遗言 ----------------
	gs.set("current_room_id", "prologue_act4")
	gs.set("pending_spawn_key", "from_left")
	var act4: Node = stage_packed.instantiate()
	root.add_child(act4)
	await _wait_frames(3)
	var p4: Node2D = act4.get("player") as Node2D
	if p4 != null:
		p4.global_position = Vector2(618.0, 192.0)
		p4.call("set_facing", 1)
	if not ms.call("is_item_mastered", "wpn_ch1_nameless_sword"):
		ms.call("add_mastery", "wpn_ch1_nameless_sword", 30)
	await _wait_frames(22)
	if p4 != null:
		p4.call("_queue_attack", "light", 1)
	await _wait_frames(5)
	await _save_shot("v6-act4-melee-mastery.png")
	act4.queue_free()
	await _wait_frames(2)

	# ---------------- 5. 第 5 幕 · 残门 Boss 一笔绝墨处决 ----------------
	st.call("dismiss_all")
	gs.set("current_room_id", "prologue_act5")
	gs.set("pending_spawn_key", "from_left")
	var act5: Node = stage_packed.instantiate()
	root.add_child(act5)
	await _wait_frames(3)
	var p5: Node2D = act5.get("player") as Node2D
	var boss: Node = act5.get("active_boss")
	if p5 != null:
		p5.global_position = Vector2(520.0, 230.0)
		p5.call("set_facing", 1)
	if boss != null:
		boss.call("take_hit", 320, Vector2(30.0, 0.0), true, 1)
		await _wait_frames(18)
		if p5 != null:
			p5.global_position = boss.global_position + Vector2(-34.0, 0.0)
	st.call("dismiss_all")
	exec_ov.call("play_execution_cinematic")
	await _wait_frames(9)
	await _save_shot("v6-act5-gate-boss-execute.png")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _wait_frames(4)

	# ---------------- 6. 第 5 幕终 · 山门洞开 + 《墨劫》标题 ----------------
	if boss != null:
		boss.call("receive_execution", 1)
		await _wait_frames(10)
	var door_panel: Node = act5.find_child("GateDoorPanels", true, false)
	if door_panel is CanvasItem:
		(door_panel as CanvasItem).modulate.a = 0.0
	exec_ov.call("play_prologue_title_reveal", "")
	await create_timer(1.62).timeout
	await _save_shot("v6-act5-title-reveal.png")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	# 立即关闭标题层，避免其自动跳转干扰后续截图
	if exec_ov.get("_title_root") != null:
		var tr: Control = exec_ov.get("_title_root") as Control
		tr.visible = false
	exec_ov.set("_is_playing_title", false)
	act5.queue_free()
	await _wait_frames(4)

	# ---------------- 7. 第一章营地 · 荒灯亭 ----------------
	st.call("dismiss_all")
	gs.call("start_new_journey")
	gs.set("current_room_id", "camp_temple")
	gs.set("pending_spawn_key", "default")
	gs.call("set_current_room", "camp_temple")
	gs.call("add_xp", 130)
	var camp: Node = camp_packed.instantiate()
	root.add_child(camp)
	await _wait_frames(26)
	await _save_shot("v6-ch1-camp.png")

	# ---------------- 8. 水墨飞白刀光 + 黑墨飞溅 + 朱砂暴击 ----------------
	await _wait_frames(2)
	# 临时切回第 2 幕演示战斗特效
	camp.queue_free()
	await _wait_frames(2)
	st.call("dismiss_all")
	gs.set("current_room_id", "prologue_act2")
	gs.set("pending_spawn_key", "from_left")
	ask.call("unlock_all_four_ink_arts")
	gs.call("add_ink_intent", 100.0)
	var act2b: Node = stage_packed.instantiate()
	root.add_child(act2b)
	await _wait_frames(4)
	st.call("dismiss_all")
	var p2b: Node2D = act2b.get("player") as Node2D
	var lab: Node = act2b.get_node_or_null("Enemy_pro_act2_laborer_1")
	if p2b != null:
		p2b.global_position = Vector2(300.0, 230.0)
		p2b.call("set_facing", 1)
		p2b.call("_queue_attack", "light", 1)
		await _wait_frames(4)
		var slash: InkSlashArc = InkSlashArc.new()
		slash.global_position = p2b.global_position + Vector2(16.0, -24.0)
		slash.setup(1, "slash_heavy", true, true)
		act2b.add_child(slash)
	if lab != null:
		lab.global_position = Vector2(356.0, 230.0)
		var burst: InkSplatterBurst = InkSplatterBurst.new()
		burst.global_position = lab.global_position + Vector2(0.0, -24.0)
		burst.setup(186, true, 1)
		act2b.add_child(burst)
		lab.call("take_hit", 48, Vector2(120.0, -40.0), true, 1)
	await _wait_frames(3)
	await _save_shot("v6-combat-ink-slash.png")
	act2b.queue_free()
	await _wait_frames(2)

	# ---------------- 9. 背包匣钥页真实图标 ----------------
	st.call("dismiss_all")
	gs.call("start_new_journey")
	gs.set("current_room_id", "camp_temple")
	gs.call("set_current_room", "camp_temple")
	for cid in ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion", "key_iron", "key_bronze", "key_gold", "key_seal"]:
		inv.call("add_item", cid, 2, true)
	var camp2: Node = camp_packed.instantiate()
	root.add_child(camp2)
	await _wait_frames(3)
	var inv_panel: Node = camp2.get("inventory_panel")
	inv_panel.call("open_panel")
	inv_panel.call("_switch_tab", "chest_key")
	await _wait_frames(4)
	await _save_shot("v6-inventory-icons.png")
	inv_panel.call("close_panel")

	# ---------------- 10. 五墨灵盘 + 新主动技图标 ----------------
	gs.call("add_ink_energy", "xuanmo", 8)
	gs.call("add_ink_energy", "feibai", 6)
	gs.call("add_ink_energy", "cangqing", 6)
	gs.call("add_ink_energy", "hupo", 4)
	gs.call("add_ink_energy", "zhusha", 3)
	ask.call("unlock_all_four_ink_arts")
	var sb_panel: Node = camp2.get("skill_board_panel")
	sb_panel.call("open_panel")
	sb_panel.call("_on_node_selected", "cq_t2_sword_wave")
	await _wait_frames(4)
	await _save_shot("v6-skillboard-icons.png")
	sb_panel.call("close_panel")

	# ---------------- 11. GM 调试面板 ----------------
	var dbg: Node = camp2.get("debug_panel")
	if dbg != null:
		dbg.call("open_panel")
		await _wait_frames(4)
		await _save_shot("v6-debug-panel.png")
		dbg.call("close_panel")
	camp2.queue_free()
	await _wait_frames(2)

	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	Engine.time_scale = 1.0
	quit(0)
