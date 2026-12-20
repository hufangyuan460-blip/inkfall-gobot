extends SceneTree
## 《墨劫》V7 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/v7-*.png 共 22 张，覆盖 9 图 / 新敌人 / 探索道具 / UI / 3 场处决。

const OUT_REL: String = "res://artifacts/screenshots/"

var dl: Node
var gs: Node
var inv: Node
var ask: Node
var sb: Node
var ms: Node
var lc: Node
var st: Node
var exec_ov: Node
var camp_packed: PackedScene
var stage_packed: PackedScene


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


func _open_room(room_id: String, spawn_key: String = "default") -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", spawn_key)
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(4)
	st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _wait_frames(3)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")


func _fresh(room_id: String = "pro_01", difficulty: String = "normal") -> void:
	gs.call("start_new_journey")
	gs.call("set_difficulty", difficulty, "title")
	gs.set("difficulty_id", difficulty)
	gs.call("set_current_room", room_id)


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await _wait_frames(3)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	ask = root.get_node("ActiveSkillSystem")
	sb = root.get_node("SkillBoardSystem")
	ms = root.get_node("MasterySystem")
	lc = root.get_node("LootChestSystem")
	st = root.get_node("StoryToast")
	exec_ov = root.get_node("InkExecutionOverlay")
	camp_packed = load("res://scenes/camp/CampScene.tscn")
	stage_packed = load("res://scenes/stages/StageScene.tscn")

	# ---------------- 1. pro_01 提灯与石中残剑 ----------------
	_fresh("pro_01")
	var r1: Node = await _open_room("pro_01")
	var p1: Node2D = r1.get("player") as Node2D
	p1.global_position = Vector2(286.0, 230.0)
	p1.call("set_facing", 1)
	var sis: Node = r1.get("sword_in_stone")
	if sis != null:
		sis.call("set_player_near", true)
	await _wait_frames(26)
	st.call("dismiss_all")
	await _save_shot("v7-pro-01-lamp-sword.png")
	await _close_room(r1)

	# ---------------- 2. pro_02 雨中石阶 · 红光弹反 ----------------
	gs.set("prologue_sword_drawn", true)
	var r2: Node = await _open_room("pro_02", "from_left")
	var p2: Node2D = r2.get("player") as Node2D
	p2.global_position = Vector2(960.0, 230.0)
	p2.call("set_facing", 1)
	p2.call("set", "lantern_aura_enabled", false)
	var red: Node = r2.get_node_or_null("Enemy_pro_act2_red_blade")
	if red != null:
		red.global_position = Vector2(1040.0, 230.0)
		red.call("state_force_windup", 0.2)
		red.call("set_physics_process", false)
	await _wait_frames(10)
	st.call("dismiss_all")
	await _save_shot("v7-pro-02-steps.png")
	await _close_room(r2)

	# ---------------- 3. pro_03 断墙竹廊 · 裂墙暗室与墨波 ----------------
	var r3: Node = await _open_room("pro_03", "from_left")
	var p3: Node2D = r3.get("player") as Node2D
	var walls3: Array = r3.get("breakable_walls") as Array
	if not walls3.is_empty():
		walls3[0].call("hit_by_player", 1, true)
	await _wait_frames(16)
	if p3 != null:
		p3.global_position = Vector2(430.0, 230.0)
		p3.call("set_facing", 1)
	var chests3: Array = r3.get("chests") as Array
	if not chests3.is_empty():
		chests3[0].call("set_player_near", true)
	await _wait_frames(14)
	st.call("dismiss_all")
	await _save_shot("v7-pro-03-corridor-secret.png")
	await _close_room(r3)

	# ---------------- 4. pro_04 残门 Boss 广场 ----------------
	_fresh("pro_04")
	var r4: Node = await _open_room("pro_04", "from_left")
	var p4: Node2D = r4.get("player") as Node2D
	var bg4: Node = r4.get("active_boss") as Node
	if p4 != null:
		p4.global_position = Vector2(470.0, 230.0)
		p4.call("set_facing", 1)
	if bg4 != null:
		bg4.call("take_hit", int(round(float(bg4.get("max_hp")) * 0.52)), Vector2(30, 0), true, 1)
		await _wait_frames(12)
		bg4.set("_state", 1)
		bg4.set("_state_timer", 0.5)
		bg4.call("_update_pose", 0.016)
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v7-pro-04-boss-gate.png")

	# ---------------- 4b. 处决焚门守卫（全屏一笔绝墨） ----------------
	if bg4 != null:
		await _wait_frames(8)
		bg4.call("take_hit", int(bg4.get("current_hp")), Vector2(30, 0), true, 1)
		if p4 != null and bg4 is Node2D:
			p4.global_position = (bg4 as Node2D).global_position + Vector2(-34.0, 0.0)
		st.call("dismiss_all")
		exec_ov.call("play_execution_cinematic")
		await _wait_frames(9)
		await _save_shot("v7-execute-pro-boss.png")
		Engine.time_scale = 1.0
		gs.call("cancel_hitstop")
		if exec_ov.get("_exec_canvas") != null:
			exec_ov.get("_exec_canvas").call("set", "active", false)
			exec_ov.get("_exec_canvas").call("set", "visible", false)
		if exec_ov.get("_seal_label") != null:
			exec_ov.get("_seal_label").call("set", "visible", false)
		await _wait_frames(3)

	# ---------------- 5. 山门洞开 + 《墨劫》标题 + 栖云观全貌 ----------------
	var door_panel: Node = r4.find_child("GateDoorPanels", true, false)
	if door_panel is CanvasItem:
		(door_panel as CanvasItem).modulate.a = 0.0
	exec_ov.call("play_prologue_title_reveal", "")
	await create_timer(1.65).timeout
	await _save_shot("v7-pro-04-title-camp.png")
	if exec_ov.get("_title_root") != null:
		var tr: Control = exec_ov.get("_title_root") as Control
		tr.visible = false
	exec_ov.set("_is_playing_title", false)
	await _close_room(r4)

	# ---------------- 6. 营地荒灯亭 · 引魂灯 + 失名铸匠 + 断琴盲女 ----------------
	_fresh("camp_temple")
	var camp: Node = await _open_room("camp_temple")
	var pc: Node2D = camp.get("player") as Node2D
	if pc != null:
		pc.global_position = Vector2(322.0, 230.0)
	await _wait_frames(20)
	st.call("dismiss_all")
	await _save_shot("v7-camp-npcs.png")

	# ---------------- 7. 难度选择（引魂灯） ----------------
	var shrine_menu: Node = camp.get("shrine_menu")
	if shrine_menu != null:
		shrine_menu.call("open_menu", "rest")
		await _wait_frames(5)
		await _save_shot("v7-difficulty-select.png")
		shrine_menu.call("close_menu")
		await _wait_frames(2)
	# 关闭 camp，后续用新场景

	# ---------------- 8. ch1_01 绝迹石阶 · 下山驿道 ----------------
	await _close_room(camp)
	_fresh("ch1_01")
	var rc1: Node = await _open_room("ch1_01", "from_left")
	var pc1: Node2D = rc1.get("player") as Node2D
	if pc1 != null:
		pc1.global_position = Vector2(560.0, 230.0)
		pc1.call("set_facing", 1)
	await _wait_frames(18)
	st.call("dismiss_all")
	await _save_shot("v7-ch1-01-steps.png")
	await _close_room(rc1)

	# ---------------- 9. ch1_02 禁渡竹林 · 弃剑冢精英 ----------------
	_fresh("ch1_02")
	var rc2: Node = await _open_room("ch1_02", "from_left")
	var w2: Array = rc2.get("breakable_walls") as Array
	if not w2.is_empty():
		w2[0].call("hit_by_player", 1, true)
	await _wait_frames(14)
	var pc2: Node2D = rc2.get("player") as Node2D
	if pc2 != null:
		pc2.global_position = Vector2(1640.0, 230.0)
		pc2.call("set_facing", 1)
	var elite: Node = rc2.get_node_or_null("Enemy_ch1_elite_stele_warden")
	if elite != null:
		elite.call("state_force_windup", 0.15)
		await _wait_frames(6)
		elite.call("set_physics_process", false)
	await _wait_frames(10)
	st.call("dismiss_all")
	await _save_shot("v7-ch1-02-bamboo-elite.png")

	# ---------------- 9b. 处决断碑执事 ----------------
	if elite != null:
		elite.call("take_poise_damage", float(elite.get("max_poise")) + 10.0)
		if pc2 != null:
			pc2.global_position = (elite as Node2D).global_position + Vector2(-34.0, 0.0)
		st.call("dismiss_all")
		exec_ov.call("play_execution_cinematic")
		await _wait_frames(9)
		await _save_shot("v7-execute-elite.png")
		Engine.time_scale = 1.0
		gs.call("cancel_hitstop")
		if exec_ov.get("_exec_canvas") != null:
			exec_ov.get("_exec_canvas").call("set", "active", false)
			exec_ov.get("_exec_canvas").call("set", "visible", false)
		if exec_ov.get("_seal_label") != null:
			exec_ov.get("_seal_label").call("set", "visible", false)
		await _wait_frames(3)
	await _close_room(rc2)

	# ---------------- 10. ch1_03 雾溪古渡 · 重甲墨卫 ----------------
	_fresh("ch1_03")
	var rc3: Node = await _open_room("ch1_03", "from_left")
	var pc3: Node2D = rc3.get("player") as Node2D
	if pc3 != null:
		pc3.global_position = Vector2(1250.0, 230.0)
		pc3.call("set_facing", 1)
	var heavy: Node = rc3.get_node_or_null("Enemy_ch1_ferry_heavy_guard")
	if heavy != null:
		heavy.call("state_force_windup", 0.15)
	await _wait_frames(12)
	st.call("dismiss_all")
	await _save_shot("v7-ch1-03-ferry-guard.png")
	await _close_room(rc3)

	# ---------------- 11. ch1_04 断桥 · 墨蛟 ----------------
	_fresh("ch1_04")
	var rc4: Node = await _open_room("ch1_04", "from_left")
	var pc4: Node2D = rc4.get("player") as Node2D
	var bm: Node = rc4.get("active_boss") as Node
	if pc4 != null:
		pc4.global_position = Vector2(400.0, 230.0)
		pc4.call("set_facing", 1)
	if bm != null:
		bm.call("take_hit", int(round(float(bm.get("max_hp")) * 0.52)), Vector2(40, 0), true, 1)
		await _wait_frames(22)
		bm.set("_state", 1)
		bm.set("_state_timer", 0.6)
		bm.call("_update_pose", 0.016)
	await _wait_frames(6)
	st.call("dismiss_all")
	await _save_shot("v7-ch1-04-bridge-boss.png")

	# ---------------- 11b. 处决守桥人·墨蛟 ----------------
	if bm != null:
		bm.call("take_hit", int(round(float(bm.get("max_hp")) * 0.34)), Vector2(40, 0), true, 1)
		await _wait_frames(8)
		bm.call("take_poise_damage", float(bm.get("max_poise")) + 40.0)
		if pc4 != null:
			pc4.global_position = (bm as Node2D).global_position + Vector2(-34.0, 0.0)
		st.call("dismiss_all")
		exec_ov.call("play_execution_cinematic")
		await _wait_frames(9)
		await _save_shot("v7-execute-mojia.png")
		Engine.time_scale = 1.0
		gs.call("cancel_hitstop")
		if exec_ov.get("_exec_canvas") != null:
			exec_ov.get("_exec_canvas").call("set", "active", false)
			exec_ov.get("_exec_canvas").call("set", "visible", false)
		if exec_ov.get("_seal_label") != null:
			exec_ov.get("_seal_label").call("set", "visible", false)
		await _wait_frames(3)
	await _close_room(rc4)

	# ---------------- 12. 新敌人图鉴展示 ----------------
	await _showcase_enemies()

	# ---------------- 13. 探索道具 5 件切图展示 ----------------
	await _showcase_exploration_props()

	# ---------------- 14. 行囊 18 件装备 / 强化 / 图标 ----------------
	await _showcase_inventory()

	# ---------------- 15. 五墨灵盘 25 节点 ----------------
	await _showcase_skillboard()

	# ---------------- 16. 标题页难度选择 ----------------
	await _showcase_title()

	# ---------------- 17. 失名铸匠菜单 ----------------
	_fresh("camp_temple")
	var camp_s: Node = await _open_room("camp_temple")
	inv.call("add_item", "ink_crystal", 40, true)
	inv.call("add_item", "ink_jade_shard", 20, true)
	inv.call("add_item", "abyss_ink_core", 5, true)
	inv.call("add_item", "key_iron", 3, true)
	inv.call("add_item", "key_bronze", 3, true)
	inv.call("add_item", "wpn_ch1_bridge_remnant", 1, true)
	inv.call("add_item", "arm_ch1_old_guard_armor", 1, true)
	inv.call("add_item", "trk_ch1_lone_lamp_shard", 1, true)
	for uid in inv.call("get_all_equipment_uids") as Array:
		if bool(inv.call("is_instance_equipped", uid)):
			inv.call("enhance_instance", uid)
	var smith: Node = camp_s.get("smith_menu")
	if smith != null:
		smith.call("open_menu")
		await _wait_frames(5)
		await _save_shot("v7-smith-menu.png")
		smith.call("close_menu")
		await _wait_frames(2)

	# ---------------- 18. 断琴盲女 · 往事碎片与残卷回看 ----------------
	gs.call("collect_lore", "lore_ch1_04_bridge")
	gs.call("collect_lore", "lore_ch1_04_paper")
	gs.call("collect_lore", "lore_pro_03_ear")
	var mus: Node = camp_s.get("musician_dialog")
	if mus != null:
		mus.call("open_dialog")
		await _wait_frames(5)
		await _save_shot("v7-musician-lore.png")
		mus.call("close_dialog")
		await _wait_frames(2)

	# ---------------- 19. GM 调试面板 V7 ----------------
	var dbg: Node = camp_s.get("debug_panel")
	if dbg != null:
		dbg.call("open_panel")
		await _wait_frames(5)
		await _save_shot("v7-debug-panel-v7.png")
		dbg.call("close_panel")
		await _wait_frames(2)
	await _close_room(camp_s)

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	quit(0)


func _showcase_enemies() -> void:
	var host: Node2D = Node2D.new()
	host.name = "EnemyShowcase"
	root.add_child(host)
	var bg: TextureRect = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load("res://assets/bg/prologue-03-corridor-bg.jpg")
	host.add_child(bg)
	var tint: ColorRect = ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.03, 0.04, 0.05, 0.42)
	host.add_child(tint)
	var title: Label = Label.new()
	title.text = "V7 墨妖图鉴 · 新切图立绘 + 程序化骨架动作"
	title.position = Vector2(0, 4)
	title.size = Vector2(480, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.52, 1.0))
	host.add_child(title)
	var defs: Array = [
		["enemy_sweep_servant", "扫阶杂役", 56, 244, -1, 0],
		["enemy_red_blade_soldier", "红光刀兵", 144, 248, -1, 2],
		["enemy_talisman_archer", "符弓手", 238, 148, -1, 0],
		["enemy_tablet_shield_guard", "持碑盾卫", 338, 152, -1, 0],
		["elite_duanbei_zhishi", "断碑执事", 438, 132, -1, 2],
		["enemy_eave_ink_shadow", "飞檐墨影", 250, 250, 1, 0],
		["enemy_miasma_lantern_wraith", "瘴灯游魂", 350, 236, 1, 0],
	]
	for d in defs:
		var sid: String = str(d[0])
		var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
		sprite.position = Vector2(float(d[2]), float(d[3]))
		host.add_child(sprite)
		var skin_mat: ShaderMaterial = CharacterSkinLoader.apply_skin(sprite, sid)
		if skin_mat != null:
			sprite.material = skin_mat
		var anim_names: PackedStringArray = sprite.sprite_frames.get_animation_names()
		if anim_names.size() > 0:
			sprite.play("idle")
			sprite.frame = 0
		var sk: Dictionary = dl.call("get_skin", sid) as Dictionary
		var sc: float = float(sk.get("sprite_scale", 0.28))
		sprite.scale = Vector2(sc, sc) * (1.0 if int(d[5]) != 2 else 1.02)
		sprite.flip_h = bool(int(d[4]) > 0)
		var name_lbl: Label = Label.new()
		name_lbl.text = str(d[1])
		name_lbl.position = Vector2(float(d[2]) - 32.0, minf(262.0, float(d[3]) + 1.0))
		name_lbl.size = Vector2(64.0, 10.0)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color(0.88, 0.84, 0.72, 0.98))
		host.add_child(name_lbl)
	await _wait_frames(8)
	st.call("dismiss_all")
	await _save_shot("v7-enemies-showcase.png")
	host.queue_free()
	await _wait_frames(3)


func _showcase_exploration_props() -> void:
	var host: Node2D = Node2D.new()
	host.name = "ExplorationPropsShowcase"
	root.add_child(host)
	var bg: TextureRect = TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = load("res://assets/bg/prologue-03-corridor-bg.jpg")
	host.add_child(bg)
	var tint: ColorRect = ColorRect.new()
	tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.03, 0.04, 0.05, 0.45)
	host.add_child(tint)
	var title: Label = Label.new()
	title.text = "V7 探索道具 · 5 件透明切图（裂墙 / 捷径门 / 古碑 / 告示牌 / 残幡）"
	title.position = Vector2(0, 6)
	title.size = Vector2(480, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", Color(0.92, 0.78, 0.52, 1.0))
	host.add_child(title)
	var props: Array = [
		["cracked_wall", "裂纹暗室砖墙", 52.0],
		["shortcut_gate", "回灯捷径铁门", 146.0],
		["old_stele", "古旧石碑", 246.0],
		["broken_notice", "残破木告示牌", 346.0],
		["tattered_banner", "残幡", 430.0],
	]
	for pdata in props:
		var tex: Texture2D = IconLibrary.get_prop_texture(str(pdata[0]))
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = tex
		sp.centered = false
		var target_h: float = 128.0
		var sc: float = target_h / float(maxi(1, tex.get_height()))
		sp.scale = Vector2(sc, sc)
		sp.position = Vector2(float(pdata[2]) - float(tex.get_width()) * sc * 0.5, 244.0 - target_h)
		host.add_child(sp)
		var lbl: Label = Label.new()
		lbl.text = str(pdata[1])
		lbl.position = Vector2(float(pdata[2]) - 42.0, 248.0)
		lbl.size = Vector2(84.0, 10.0)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 7)
		lbl.add_theme_color_override("font_color", Color(0.90, 0.86, 0.74, 0.98))
		host.add_child(lbl)
	await _wait_frames(8)
	st.call("dismiss_all")
	await _save_shot("v7-exploration-props.png")
	host.queue_free()
	await _wait_frames(3)


func _showcase_inventory() -> void:
	_fresh("camp_temple")
	var camp: Node = await _open_room("camp_temple")
	var all_eq: Array = dl.call("get_equipment_items", "ch1") as Array
	for e in all_eq:
		var iid: String = str((e as Dictionary).get("id", ""))
		inv.call("add_item", iid, 1, true)
	inv.call("add_item", "ink_crystal", 12, true)
	inv.call("add_item", "ink_jade_shard", 8, true)
	inv.call("add_item", "chest_vermilion", 2, true)
	inv.call("add_item", "key_seal", 2, true)
	inv.call("add_item", "ch1_torn_seal_strip", 1, true)
	# 强化 +3 展示 +N 与朱砂印章
	inv.call("add_item", "ink_crystal", 80, true)
	inv.call("add_item", "ink_jade_shard", 40, true)
	gs.call("collect_lore", "lore_pro_01_seal")
	gs.call("collect_lore", "lore_pro_03_ear")
	for uid in inv.call("get_all_equipment_uids") as Array:
		if str((inv.call("get_equipment_instance", uid) as Dictionary).get("item_id", "")) == "wpn_ch1_bridge_remnant":
			for _i in range(3):
				inv.call("enhance_instance", uid)
			break
	# 精通一件以显示朱砂「已精通」印章图标
	ms.call("add_mastery", "wpn_ch1_bridge_remnant", 200)
	var panel: Node = camp.get("inventory_panel")
	panel.call("open_panel")
	await _wait_frames(4)
	var entries: Array = inv.call("get_tab_entries", "equipment") as Array
	for e in entries:
		if str((e as Dictionary).get("item_id", "")) == "wpn_ch1_bridge_remnant":
			panel.call("_on_cell_left_clicked", e)
			break
	await _wait_frames(6)
	await _save_shot("v7-inventory-gear-icons.png")
	panel.call("close_panel")
	await _wait_frames(2)
	await _close_room(camp)


func _showcase_skillboard() -> void:
	_fresh("camp_temple")
	var camp: Node = await _open_room("camp_temple")
	var dbg: Node = camp.get("debug_panel")
	if dbg != null:
		dbg.call("unlock_all_skill_nodes")
	for br in ["xuanmo", "feibai", "cangqing", "hupo", "zhusha"]:
		gs.call("add_ink_energy", br, 6)
	dbg = null
	var sbp: Node = camp.get("skill_board_panel")
	sbp.call("open_panel")
	sbp.call("_on_node_selected", "xm_t4_heavy_super_armor")
	await _wait_frames(6)
	await _save_shot("v7-skillboard-25.png")
	sbp.call("close_panel")
	await _wait_frames(2)
	await _close_room(camp)


func _showcase_title() -> void:
	_fresh("camp_temple")
	gs.call("set_difficulty", "hard", "title")
	var title_scene: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title_scene)
	await _wait_frames(8)
	st.call("dismiss_all")
	await _wait_frames(2)
	await _save_shot("v7-title-difficulty.png")
	title_scene.queue_free()
	await _wait_frames(3)
	gs.call("set_difficulty", "normal", "title")
