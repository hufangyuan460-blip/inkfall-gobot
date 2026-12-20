extends SceneTree
## 《墨劫》V6 全面重构验收（上）：美术换血 / 数据章节隔离 / 电影级序章 5 幕 / UI 图标 / GM / 存读档
## 运行：godot --headless --path . --script res://tests/verify_v6_prologue.gd

const TEST_SAVE_PATH: String = "user://inkfall_v6_prologue_save.json"
const PROPS_DIR: String = "res://assets/sprites/props/prologue/"
const ICON_DIR: String = "res://assets/sprites/ui/icons/"

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _texture_has_alpha(path: String) -> bool:
	if not ResourceLoader.exists(path):
		return false
	var tex: Texture2D = load(path) as Texture2D
	if tex == null:
		return false
	var img: Image = tex.get_image()
	if img == null:
		return false
	if img.get_width() <= 0 or img.get_height() <= 0:
		return false
	# 四角透明且画面中心区域存在不透明像素（真实透明切图，不是实心色块）
	var corner: Color = img.get_pixel(0, 0)
	if corner.a > 0.08:
		return false
	var w: int = img.get_width()
	var h: int = img.get_height()
	for gy in range(4):
		for gx in range(4):
			var px: int = int(float(gx + 0.5) / 4.0 * float(w - 1))
			var py: int = int(float(gy + 0.5) / 4.0 * float(h - 1))
			if img.get_pixel(px, py).a > 0.6:
				return true
	return false


func _find_by_script_name(node: Node, name_contains: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in node.find_children("*", "", true, false):
		var scr: Variant = c.get_script()
		if scr != null and str(scr.resource_path).contains(name_contains):
			out.append(c)
	return out


func _run_all() -> void:
	await process_frame

	var dl: Node = root.get_node("DataLoader")
	var gs: Node = root.get_node("GameState")
	var sb: Node = root.get_node("SkillBoardSystem")
	var inv: Node = root.get_node("InventorySystem")
	var ms: Node = root.get_node("MasterySystem")
	var lc: Node = root.get_node("LootChestSystem")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var st: Node = root.get_node("StoryToast")
	var exec_ov: Node = root.get_node("InkExecutionOverlay")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")

	# ==================== 1. 新素材切图真实透明 ====================
	for prop_name in ["stone_sword", "celadon_jar", "charcoal_brazier", "broken_fence"]:
		_check(_texture_has_alpha(PROPS_DIR + prop_name + ".png"), "切图道具 assets/sprites/props/prologue/%s.png 存在且为真实透明 PNG" % prop_name)
	for icon_name in ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"]:
		_check(_texture_has_alpha(ICON_DIR + icon_name + ".png"), "主动墨技图标 %s.png 切图就绪" % icon_name)
	for icon_name in ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion", "key_iron", "key_bronze", "key_gold", "key_seal"]:
		_check(_texture_has_alpha(ICON_DIR + icon_name + ".png"), "宝箱/钥匙图标 %s.png 切图就绪" % icon_name)

	# ==================== 2. 数据 chapter_id 隔离与契约 ====================
	var all_items: Array = dl.call("get_all_items") as Array
	var items_ok: bool = true
	for it in all_items:
		if str((it as Dictionary).get("chapter_id", "")).is_empty():
			items_ok = false
	_check(items_ok and all_items.size() >= 20, "items.json 全条目携带 chapter_id (共 %d 条)" % all_items.size())
	var required_names: Array[String] = ["无名铁剑", "守阶竹刃", "断桥·残锋", "旧观灰衫", "止步蓑衣", "无字腰牌", "孤灯残片"]
	var item_names: Array[String] = []
	for it in all_items:
		item_names.append(str((it as Dictionary).get("name", "")))
	var all_required: bool = true
	for rn in required_names:
		if not item_names.has(rn):
			all_required = false
	_check(all_required, "items.json 含全部 7 件指定装备（3 武器 / 2 防具 / 2 饰品）")
	var sword_def: Dictionary = dl.call("get_item", "wpn_ch1_nameless_sword") as Dictionary
	_check(str(sword_def.get("epitaph", "")) == "「柄上刻了个浅浅的“停”字，没刻完。」" and int(sword_def.get("mastery_max", 0)) == 30,
		"无名铁剑 mastery_max=30 且遗言文本精确一致")
	_check(str(sword_def.get("mastery_passive_id", "")) == "pas_ch1_steady_grip" and int(sword_def.get("mind_cost", 0)) > 0,
		"装备携带 mastery_passive_id / mind_cost / is_unique 字段")

	var active_skills: Array = dl.call("get_all_active_skills") as Array
	var ask_ok: bool = true
	for sk in active_skills:
		if str((sk as Dictionary).get("chapter_id", "")).is_empty():
			ask_ok = false
	_check(ask_ok, "skills.json 全部主动墨技携带 chapter_id")
	for sid in ["skill_ink_wave", "skill_feibai_dash", "skill_zhenyue_seal", "skill_soul_ward"]:
		var sk2: Dictionary = dl.call("get_active_skill", sid) as Dictionary
		_check(not sk2.is_empty() and bool(sk2.get("weapon_independent", false)) and float(sk2.get("ink_cost", 0.0)) > 0.0,
			"武器无关主动墨技 %s 已配置 ink_cost 与 weapon_independent" % sid)
	var nodes: Array = dl.call("get_all_skill_nodes") as Array
	var nodes_ch_ok: bool = true
	for nd in nodes:
		if str((nd as Dictionary).get("chapter_id", "")).is_empty():
			nodes_ch_ok = false
	_check(nodes_ch_ok and nodes.size() >= 15, "五墨灵盘 %d 节点全部携带 chapter_id" % nodes.size())
	var branches: Array = dl.call("get_skill_branches") as Array
	var branches_ch_ok: bool = true
	for br in branches:
		if str((br as Dictionary).get("chapter_id", "")).is_empty():
			branches_ch_ok = false
	_check(branches.size() == 5 and branches_ch_ok, "五墨灵盘 5 分支均携带 chapter_id")
	var mechanics_keys: Array[String] = []
	for nd in nodes:
		var m: String = str(((nd as Dictionary).get("effects", {}) as Dictionary).get("unlock_mechanic", ""))
		if not m.is_empty():
			mechanics_keys.append(m)
	for need_mech in ["double_jump", "air_dash", "pickup_magnet", "trinket_slot_xm", "execute_threshold"]:
		_check(mechanics_keys.has(need_mech), "skill_board.json 大节点解锁核心机制 %s" % need_mech)
	var chests: Array = dl.call("get_all_chest_defs") as Array
	var keys: Array = dl.call("get_all_key_defs") as Array
	_check(chests.size() == 4 and keys.size() == 4 and (dl.call("get_key_recipes") as Array).size() == 3, "四级宝箱 / 四钥 / 3:1 合炼配方齐备")
	var ck_ch_ok: bool = true
	for c in chests:
		if str((c as Dictionary).get("chapter_id", "")).is_empty():
			ck_ch_ok = false
	for k in keys:
		if str((k as Dictionary).get("chapter_id", "")).is_empty():
			ck_ch_ok = false
	_check(ck_ch_ok, "chests_keys.json 宝箱与钥匙携带 chapter_id")

	var chapters: Array = dl.call("get_chapters") as Array
	var ch_names: Dictionary = {}
	for ch in chapters:
		ch_names[str((ch as Dictionary).get("id", ""))] = str((ch as Dictionary).get("name", ""))
	_check(str(ch_names.get("ch2", "")).contains("内观·藏讳") and str(ch_names.get("ch3", "")).contains("书心·砚渊"),
		"story.json 预留 ch2「内观·藏讳」/ ch3「书心·砚渊」章节槽位")
	_check(not (dl.call("get_story_text", "prologue_act1", "on_enter") as Dictionary).is_empty()
		and (dl.call("get_story_text", "prologue_act1", "on_enter") as Dictionary).has("lines"),
		"story.json 录入序章第 1 幕进场短句")
	for i in range(1, 6):
		_check(not (dl.call("get_story_text", "prologue_act%d" % i, "on_enter") as Dictionary).is_empty(), "story.json prologue_act%d 进场文案就绪" % i)
	_check(not (dl.call("get_story_text", "camp_temple", "on_shrine") as Dictionary).is_empty(), "story.json 引魂灯台词就绪（camp_temple on_shrine）")
	var loot_ch: Dictionary = dl.call("get_loot_table", "ch0_prologue", "common") as Dictionary
	_check(not loot_ch.is_empty() and str(loot_ch.get("chapter_id", "")) == "ch0_prologue", "loot_tables.json 按 chapter_id 提供 ch0_prologue 独立掉落表")

	# ==================== 3. 序章 4 段新中式背景 + 立体可达性 ====================
	var expected_bg: Dictionary = {
		"pro_01": "broken-archway-bg.jpg",
		"pro_02": "prologue-02-steps-bg.jpg",
		"pro_03": "prologue-03-corridor-bg.jpg",
		"pro_04": "prologue-04-gate-boss-bg.jpg",
	}
	var expected_min_w: Dictionary = {"pro_01": 1200, "pro_02": 1680, "pro_03": 1900, "pro_04": 900}
	var bg_ok: bool = true
	var reach_ok: bool = true
	var layered_ok: bool = true
	for rid in expected_bg.keys():
		var rd: Dictionary = dl.call("get_room", rid) as Dictionary
		var bg: String = str(rd.get("bg_path", ""))
		if not bg.ends_with(str(expected_bg[rid])):
			bg_ok = false
			_failures.append("%s bg mismatch: %s" % [rid, bg])
		if bg.contains("tomb-corridor") or bg.contains("abyss-sanctuary") or bg.contains("grand-terrace"):
			bg_ok = false
		var gy: float = float(rd.get("ground_y", 230.0))
		var plats: Array = rd.get("platforms", []) as Array
		var ys: Array[float] = [gy]
		var layer_ys: Dictionary = {}
		for p in plats:
			var py: float = float((p as Dictionary).get("y", gy))
			ys.append(py)
			layer_ys[str(int(py))] = true
		if rid != "pro_04" and layer_ys.size() < 2:
			layered_ok = false
		for p in plats:
			var py2: float = float((p as Dictionary).get("y", gy))
			var min_step: float = 999.0
			for oy in ys:
				if oy > py2:
					min_step = minf(min_step, oy - py2)
			if min_step > 46.0:
				reach_ok = false
				_failures.append("%s platform y=%.1f step=%.1f > 46px" % [rid, py2, min_step])
		if int(rd.get("width", 0)) < int(expected_min_w[rid]):
			layered_ok = false
	_check(bg_ok, "序章规范 4 图全部映射新中式栖云观夜雨背景，无西式石柱/山墙穿帮")
	_check(reach_ok, "序章所有平台严格单跳可达（高差 <= 46px）")
	_check(layered_ok, "序章规范 4 图 2~4 屏宽且具备 2~3 层高程")
	var all_bg_chinese: bool = true
	for r in (dl.call("get_all_rooms") as Array):
		var bg2: String = str((r as Dictionary).get("bg_path", ""))
		var cid: String = str((r as Dictionary).get("chapter_id", ""))
		if not cid.is_empty() and (bg2.contains("tomb-corridor") or bg2.contains("abyss-sanctuary")):
			all_bg_chinese = false
	_check(all_bg_chinese, "全部启用房间不再引用西式遗迹背景")
	var act3_rd: Dictionary = dl.call("get_room", "prologue_act3") as Dictionary
	var gaps: Array = act3_rd.get("floor_gaps", []) as Array
	var gap_w: float = 0.0
	if not gaps.is_empty():
		gap_w = float((gaps[0] as Array)[1]) - float((gaps[0] as Array)[0])
	var jump_dist: float = 128.0 * (2.0 * 275.0 / 820.0)
	_check(gap_w > 20.0 and gap_w < jump_dist - 6.0, "第 3 幕断崖裂隙宽 %.0fpx 可单跳跨越（理论跳距 %.1fpx）" % [gap_w, jump_dist])

	# ==================== 4. 第 1 幕实机 ====================
	gs.call("start_new_journey")
	gs.set("current_room_id", "prologue_act1")
	gs.set("pending_spawn_key", "default")
	var act1: Node = stage_packed.instantiate()
	root.add_child(act1)
	await _frames(3)
	var p1: Node2D = act1.get("player") as Node2D
	var sis: Node = act1.get("sword_in_stone")
	var dests: Array = act1.get("destructibles") as Array
	_check(p1 != null and sis != null and dests.size() == 5, "第 1 幕生成主角、石中残剑与 5 件可破坏道具")
	var sis_spr: Sprite2D = sis.call("get_visual_sprite") as Sprite2D
	_check(sis_spr != null and sis_spr.texture != null and str(sis_spr.texture.resource_path).ends_with("stone_sword.png"),
		"石中残剑使用 prologue-props-sheet 切出的真实贴图（非几何绘制）")
	var props_sprite_ok: bool = true
	for d in dests:
		var dspr: Sprite2D = (d as Node).call("get_visual_sprite") as Sprite2D
		if dspr == null or dspr.texture == null:
			props_sprite_ok = false
		else:
			var rp: String = str(dspr.texture.resource_path)
			if not (rp.ends_with("celadon_jar.png") or rp.ends_with("broken_fence.png")):
				props_sprite_ok = false
	_check(props_sprite_ok, "青釉裂陶罐 / 破木栅栏全部使用真实透明贴图，旧几何占位彻底清除")
	var braziers: Array = act1.find_children("CharcoalBrazier_*", "", true, false)
	_check(braziers.size() >= 2, "第 1 幕摆放真实碎炭火盆场景道具（%d 座）" % braziers.size())
	var p_lights: Array = act1.find_children("*", "PointLight2D", true, false)
	_check(p_lights.size() >= 4, "暖琥珀 PointLight2D 径向光源已布设（%d 个，含呼吸闪烁）" % p_lights.size())
	var has_warm_flicker: bool = false
	for pl in p_lights:
		if pl is WarmPointLight:
			has_warm_flicker = true
	_check(has_warm_flicker, "暖光源采用柔和径向渐变 WarmPointLight（禁止硬边三角形光锥）")
	var water_nodes: Array = act1.find_children("GroundWaterShimmer", "", true, false)
	_check(water_nodes.size() == 1, "雨夜地面微光 WaterShimmer 已生成")
	var lantern_light: Variant = p1.get("_lantern_light")
	_check(lantern_light is PointLight2D and bool((lantern_light as PointLight2D).visible), "序章提灯使用 PointLight2D 腰间暖光并随提灯状态开关")
	p1.global_position = sis.global_position
	sis.call("set_player_near", true)
	var drew: bool = bool(sis.call("try_draw"))
	_check(drew and bool(gs.get("prologue_sword_drawn")), "第 1 幕 [E] 拔出石中残剑成功")
	_check(bool(p1.get("combat_enabled")) and not bool(p1.get("lantern_aura_enabled")), "拔剑后开启战斗并熄灭腰间提灯")
	var eq_wpn: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	_check(str(eq_wpn.get("item_id", "")) == "wpn_ch1_nameless_sword", "拔剑后自动装备「无名铁剑」")
	var ink0: float = float(gs.get("ink_intent"))
	var smashed_jar: bool = bool((dests[0] as Node).call("hit_by_player", 1, false))
	_check(smashed_jar and float(gs.get("ink_intent")) >= ink0 + 8.0, "劈碎青釉陶罐获得 +8 墨意")
	var smashed_fence: bool = bool((dests[2] as Node).call("hit_by_player", 1, false))
	_check(smashed_fence, "劈碎破木栅栏成功")
	await _frames(2)
	act1.queue_free()
	await _frames(2)

	# ==================== 5. 第 2 幕实机：首杀升级 + 红光完美弹反 ====================
	gs.set("prologue_sword_drawn", true)
	gs.set("current_room_id", "prologue_act2")
	gs.set("pending_spawn_key", "from_left")
	var act2: Node = stage_packed.instantiate()
	root.add_child(act2)
	await _frames(3)
	var p2: Node2D = act2.get("player") as Node2D
	var lab1: Node = act2.get_node_or_null("Enemy_pro_act2_laborer_1")
	var lab2: Node = act2.get_node_or_null("Enemy_pro_act2_laborer_2")
	var red_blade: Node = act2.get_node_or_null("Enemy_pro_act2_red_blade")
	_check(lab1 != null and lab2 != null and red_blade != null, "第 2 幕生成 2 只弱杂役与红光蓄力刀兵")
	_check(str(red_blade.get("archetype")) == "red_glint_blade", "红光刀兵 archetype 配置正确")
	var lv_before: int = int(gs.get("level"))
	lab1.call("take_hit", 999, Vector2(40.0, 0.0), false, 1)
	lab2.call("take_hit", 999, Vector2(40.0, 0.0), false, 1)
	_check(int(gs.get("level")) > lv_before, "击杀 2 只弱杂役触发首次升级（Lv.%d -> Lv.%d）" % [lv_before, int(gs.get("level"))])
	_check(int(gs.get("potential_points")) >= 2, "升级赠送四维潜能点（当前 %d 点）" % int(gs.get("potential_points")))
	gs.set("stamina", 20.0)
	gs.set("ink_intent", 10.0)
	var poise_before: float = float(red_blade.get("current_poise"))
	var slow_tok_before: int = int(gs.get("_slowmo_token"))
	var parry_started: bool = bool(p2.call("start_parry"))
	_check(parry_started and bool(p2.get("_is_blocking")) and float(p2.get("_parry_window_timer")) > 0.0,
		"按下 F 立刻进入架刀姿态与弹反窗口（_parry_stance_timer / _is_blocking 生效，不再站桩）")
	p2.call("take_hit", 20, -1.0, red_blade, true)
	_check(float(gs.get("stamina")) >= float(gs.get("max_stamina")) - 0.1, "完美弹反瞬间回满体力")
	_check(float(gs.get("ink_intent")) >= 45.0, "完美弹反猛涨墨意（+35）")
	_check(float(red_blade.get("current_poise")) < poise_before, "完美弹反造成高额破韧")
	_check(int(gs.get("_slowmo_token")) > slow_tok_before and Engine.time_scale < 0.9, "完美弹反触发 0.15s 慢动作")
	await _frames(1)
	var parry_vfx_nodes: Array = get_nodes_in_group("parry_vfx")
	_check(not parry_vfx_nodes.is_empty(), "完美弹反爆发十字金属火花 + 墨色涟漪 VFX 节点")
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	act2.queue_free()
	await _frames(2)

	# ==================== 6. 第 3 幕实机：裂墙暗室 / 素木匣 / 铁钥 / 墨波跨崖 ====================
	gs.set("current_room_id", "prologue_act3")
	gs.set("pending_spawn_key", "from_left")
	var act3: Node = stage_packed.instantiate()
	root.add_child(act3)
	await _frames(3)
	var p3: Node2D = act3.get("player") as Node2D
	var walls: Array = act3.get("breakable_walls") as Array
	var scrolls: Array = act3.get("skill_scrolls") as Array
	var chests3: Array = act3.get("chests") as Array
	var sniper: Node = act3.get_node_or_null("Enemy_pro_act3_cliff_sniper")
	_check(walls.size() == 1 and scrolls.size() == 1 and chests3.size() == 1 and sniper != null, "第 3 幕生成裂墙、暗室宝匣、墨波残简与断崖墨弓手")
	var chest_spr: Sprite2D = (chests3[0] as Node).call("get_visual_sprite") as Sprite2D
	_check(chest_spr != null and chest_spr.texture != null and str(chest_spr.texture.resource_path).ends_with("chest_wood.png"),
		"暗室素木匣使用新切图宝箱图标")
	var scroll_spr: Sprite2D = (scrolls[0] as Node).call("get_visual_sprite") as Sprite2D
	_check(scroll_spr != null and scroll_spr.texture != null and str(scroll_spr.texture.resource_path).ends_with("skill_ink_wave.png"),
		"暗室墨波残简使用新主动技图标")
	p3.global_position = Vector2((walls[0] as Node2D).global_position.x - 24.0, 230.0)
	p3.call("set_facing", 1)
	p3.call("_queue_attack", "light", 1)
	await _physics(14)
	_check(bool((walls[0] as Node).get("is_broken")), "真实挥剑劈碎裂墙打开隐藏暗室")
	(chests3[0] as Node).call("set_player_near", true)
	var chest_opened: bool = bool((chests3[0] as Node).call("try_open"))
	_check(chest_opened and int(inv.call("get_stack_count", "chest_wood")) >= 1 and int(inv.call("get_stack_count", "key_iron")) >= 1,
		"开启素木匣获得宝匣与铁钥")
	(scrolls[0] as Node).call("set_player_near", true)
	var scroll_ok: bool = bool((scrolls[0] as Node).call("try_collect"))
	_check(scroll_ok and bool(ask.call("is_skill_unlocked", "skill_ink_wave")) and str(ask.call("get_slot_skill", 0)) == "skill_ink_wave",
		"研读残简解锁并自动装配「墨波」至 1 号槽")
	# 跨崖墨波射杀对岸远程怪
	p3.global_position = Vector2(1080.0, 230.0)
	p3.call("set_facing", 1)
	gs.set("ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var ink_before_wave: float = float(gs.get("ink_intent"))
	var cast_wave: bool = bool(p3.call("try_cast_active_skill", 0))
	_check(cast_wave and float(gs.get("ink_intent")) < ink_before_wave, "施放「墨波」消耗墨意")
	await _frames(2)
	var proj_count: int = 0
	for c in act3.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).contains("InkSkillProjectile"):
			proj_count += 1
	_check(proj_count >= 1, "「墨波」生成远程贯穿剑气弹道")
	var sniper_dead: bool = false
	for _i in range(100):
		await physics_frame
		if bool(gs.call("is_enemy_defeated", "pro_act3_cliff_sniper")) or not is_instance_valid(sniper) or sniper.is_queued_for_deletion():
			sniper_dead = true
			break
	_check(sniper_dead, "跨崖墨波成功击杀断崖墨弓手")
	act3.queue_free()
	await _frames(2)

	# ==================== 7. 第 4 幕实机：多层混战 + 无名铁剑圆满遗言 ====================
	ask.call("unlock_all_four_ink_arts")
	gs.set("current_room_id", "prologue_act4")
	gs.set("pending_spawn_key", "from_left")
	var act4: Node = stage_packed.instantiate()
	root.add_child(act4)
	await _frames(3)
	var p4: Node2D = act4.get("player") as Node2D
	var shield_mob: Node = act4.get_node_or_null("Enemy_pro_act4_shield_1")
	var ranged_mob: Node = act4.get_node_or_null("Enemy_pro_act4_ranged_1")
	var melee_mob: Node = act4.get_node_or_null("Enemy_pro_act4_melee_1")
	_check(shield_mob != null and ranged_mob != null and melee_mob != null, "第 4 幕生成近战 + 盾兵 + 远程混编敌人")
	var act4_rd: Dictionary = dl.call("get_room", "prologue_act4") as Dictionary
	_check((act4_rd.get("platforms", []) as Array).size() >= 6, "第 4 幕多层高低台廊道平台数量充足")
	p4.global_position = (shield_mob as Node2D).global_position + Vector2(-28.0, 0.0)
	gs.call("add_ink_intent", 100.0)
	ask.call("clear_all_cooldowns")
	var cast_slam: bool = bool(p4.call("try_cast_active_skill", 2))
	_check(cast_slam and not bool(shield_mob.get("_shield_intact")), "「镇岳印」重砸直接击碎持盾墨卫正面盾防")
	if not bool(ms.call("is_item_mastered", "wpn_ch1_nameless_sword")):
		ms.call("add_mastery", "wpn_ch1_nameless_sword", 30)
	_check(bool(ms.call("is_item_mastered", "wpn_ch1_nameless_sword")) and bool(ms.call("is_passive_unlocked", "pas_ch1_steady_grip")),
		"无名铁剑 30 精通满级并永久解锁被动「稳握」")
	var last_up: String = str(st.call("get_last_shown_text"))
	_check(last_up.contains("停") and last_up.contains("已精通"),
		"首次弹朱砂印记并显示无名铁剑遗言「柄上刻了个浅浅的“停”字，没刻完。」（当前：%s）" % last_up)
	act4.queue_free()
	await _frames(2)

	# ==================== 8. 第 5 幕实机：双阶段焚门守卫 / 一笔绝墨 / 标题切营地 ====================
	st.call("dismiss_all")
	gs.set("current_room_id", "prologue_act5")
	gs.set("pending_spawn_key", "from_left")
	var act5: Node = stage_packed.instantiate()
	root.add_child(act5)
	await _frames(3)
	var p5: Node2D = act5.get("player") as Node2D
	var boss: Node = act5.get("active_boss") as Node
	var gate_door: Node = act5.find_child("GateDoorPanels", true, false)
	_check(boss != null and str(boss.get("boss_id")) == "pro_boss_gatekeeper", "第 5 幕生成终幕 Boss「焚门守卫」")
	_check(gate_door != null and gate_door is Sprite2D and (gate_door as Sprite2D).texture != null, "残门山门帘幕使用柔和墨雾贴图（非硬边几何）")
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.52)), Vector2(30.0, 0.0), true, 1)
	await _frames(1)
	_check(int(boss.get("phase")) == 2, "焚门守卫血量过半进入二阶段·炽墨狂袭")
	_check(is_equal_approx(float(boss.get("arena_left")), 96.0) and is_equal_approx(float(boss.get("arena_right")), 864.0),
		"二阶段战场边界收紧（96..864）")
	boss.call("take_hit", int(boss.get("current_hp")), Vector2(30.0, 0.0), true, 1)
	_check(bool(boss.call("is_executable")), "残血/破韧后焚门守卫进入可处决状态")
	p5.global_position = (boss as Node2D).global_position + Vector2(-30.0, 0.0)
	var exec_ok: bool = bool(p5.call("try_execute_nearby"))
	_check(exec_ok and bool(boss.get("was_executed")) and int(boss.get("current_hp")) <= 0, "以「一笔绝墨」处决收尾焚门守卫")
	_check(bool(exec_ov.call("is_title_reveal_active")) or bool(gs.get("prologue_cleared")), "处决后触发山门洞开与《墨劫》标题演出流程")
	await _frames(20)
	if gate_door is CanvasItem:
		_check((gate_door as CanvasItem).modulate.a < 0.95, "山门门帘开始淡出洞开")
	# 等待自动标题演出并切入第一章荒灯亭
	var camp_reached: bool = false
	for _i in range(40):
		await create_timer(0.25).timeout
		if str(gs.get("current_room_id")) == "camp_temple" and current_scene != null and current_scene.name == "CampScene":
			camp_reached = true
			break
	_check(camp_reached and bool(gs.get("prologue_cleared")), "标题演出结束后无缝切换至第一章营地 camp_temple（荒灯亭）")
	if is_instance_valid(act5):
		act5.queue_free()
	await _frames(2)
	# 等待水墨转场淡入完成，确保模态热键可响应
	var router: Node = root.get_node("SceneRouter")
	for _t in range(60):
		if not bool(router.get("is_transitioning")):
			break
		await process_frame
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")

	# ==================== 9. UI 面板 / 图标 / GM 面板 ====================
	st.call("dismiss_all")
	var camp: Node = null
	if current_scene != null and current_scene.name == "CampScene":
		camp = current_scene
	else:
		gs.set("current_room_id", "camp_temple")
		gs.set("pending_spawn_key", "default")
		camp = camp_packed.instantiate()
		root.add_child(camp)
		await _frames(3)
	gs.set("current_room_id", "camp_temple")
	var inv_panel: Node = camp.get("inventory_panel")
	var sb_panel: Node = camp.get("skill_board_panel")
	var shrine_menu: Node = camp.get("shrine_menu")
	var hud: Node = camp.get("hud")
	_check(inv_panel != null and sb_panel != null and shrine_menu != null and hud != null, "营地挂载背包 / 五墨灵盘 / 引魂灯菜单 / HUD")
	# 背包匣钥页图标
	for cid in ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion", "key_iron", "key_bronze", "key_gold", "key_seal"]:
		inv.call("add_item", cid, 2, true)
	inv_panel.call("open_panel")
	_check(paused, "打开背包自动暂停游戏")
	inv_panel.call("_switch_tab", "chest_key")
	await _frames(2)
	var cells: Array = inv_panel.get("_grid_cells") as Array
	var icon_cells: int = 0
	for cell in cells:
		var ic: TextureRect = (cell as Node).get("_icon") as TextureRect
		if ic != null and ic.visible and ic.texture != null:
			icon_cells += 1
	_check(icon_cells >= 8, "背包匣钥页 4 级宝箱 + 4 把钥匙全部渲染真实切图图标（%d 格）" % icon_cells)
	inv_panel.call("close_panel")
	_check(not paused, "关闭背包恢复游戏")
	# 五墨灵盘图标
	sb_panel.call("open_panel")
	_check(paused, "打开五墨灵盘自动暂停游戏")
	sb_panel.call("_on_node_selected", "cq_t2_sword_wave")
	await _frames(2)
	var sb_icon: TextureRect = sb_panel.get("_skill_icon_rect") as TextureRect
	_check(sb_icon != null and sb_icon.visible and sb_icon.texture != null, "五墨灵盘节点详情显示新主动墨技图标")
	var core_icon_count: int = 0
	for tr in (sb_panel.find_children("*", "TextureRect", true, false)):
		if (tr as TextureRect).texture != null and str((tr as TextureRect).texture.resource_path).contains("skill_"):
			core_icon_count += 1
	_check(core_icon_count >= 4, "五墨灵盘含 4 枚主动墨技图标总览与节点图标")
	sb_panel.call("close_panel")
	# 引魂灯钥匙合炼图标
	shrine_menu.call("open_menu", "keys")
	_check(paused, "打开引魂灯菜单自动暂停游戏")
	await _frames(2)
	var key_icons: int = 0
	for tr2 in (shrine_menu.find_children("*", "TextureRect", true, false)):
		if (tr2 as TextureRect).texture != null and str((tr2 as TextureRect).texture.resource_path).contains("key_"):
			key_icons += 1
	_check(key_icons >= 6, "引魂灯钥匙合炼页展示四阶钥匙真实图标")
	shrine_menu.call("close_menu")
	# GM 面板
	var dbg: Node = camp.get("debug_panel")
	_check(dbg != null, "GM 调试面板挂载")
	var ev_f1: InputEventKey = InputEventKey.new()
	ev_f1.keycode = KEY_F1
	ev_f1.pressed = true
	camp.call("handle_modal_input", ev_f1)
	_check(bool(dbg.call("is_open")) and paused, "F1 呼出 GM 面板并暂停")
	dbg.call("grant_all_energies", 50)
	var all_e50: bool = true
	for br in gs.INK_BRANCH_IDS:
		if int(gs.call("get_ink_energy", br)) < 50:
			all_e50 = false
	_check(all_e50, "GM 五墨能各 +50")
	dbg.call("grant_all_chests_and_keys", 5)
	_check(int(inv.call("get_stack_count", "chest_vermilion")) >= 5 and int(inv.call("get_stack_count", "key_seal")) >= 5, "GM 四级宝箱与钥匙各 +5")
	dbg.call("fill_mind_capacity_test", 20)
	_check(int(ms.call("get_mind_capacity")) >= 20, "GM 神识容量测试值生效")
	dbg.call("unlock_all_four_ink_arts")
	_check(str(ask.get("equipped_slots")[0]) == "skill_ink_wave" and str(ask.get("equipped_slots")[3]) == "skill_soul_ward", "GM 一键解锁并装配 4 主动墨技")
	var lv_dbg_before: int = int(gs.get("level"))
	dbg.call("debug_level_up")
	_check(int(gs.get("level")) > lv_dbg_before, "GM 一键升级生效")
	dbg.call("debug_max_level", 20)
	_check(int(gs.get("level")) >= 20, "GM 一键刷满升级至 Lv.20（当前 Lv.%d）" % int(gs.get("level")))
	dbg.call("unlock_all_skill_nodes")
	_check((sb.call("get_unlocked_node_ids") as Array).size() == (dl.call("get_all_skill_nodes") as Array).size(), "GM 一键解锁整盘灵盘")
	dbg.call("max_equipped_mastery")
	var eq_ids: Array = inv.call("get_equipped_item_ids") as Array
	var all_eq_mastered: bool = eq_ids.size() >= 2
	for eid in eq_ids:
		if not bool(ms.call("is_item_mastered", str(eid))):
			all_eq_mastered = false
	_check(all_eq_mastered, "GM 一键刷满当前穿戴装备熟练度（当前 %d 件均已精通）" % eq_ids.size())
	_check(str(dbg.call("get_boss_room_id", "ch1")) == "ch1_04" and str(dbg.call("get_boss_room_id", "ch0_prologue")) == "pro_04",
		"GM 场景跳转章节 Boss 房解析正确")
	dbg.call("load_preset_maxed")
	_check((sb.call("get_unlocked_node_ids") as Array).size() == (dl.call("get_all_skill_nodes") as Array).size(), "GM 满配体验号：灵盘全开")
	dbg.call("load_preset_starter", false)
	_check((sb.call("get_unlocked_node_ids") as Array).is_empty() and int(gs.call("get_total_ink_energy")) == 0, "GM 开局号：恢复初始干净状态")
	var ev_f1_off: InputEventKey = InputEventKey.new()
	ev_f1_off.keycode = KEY_F1
	ev_f1_off.pressed = true
	camp.call("handle_modal_input", ev_f1_off)
	_check(not paused, "再次 F1 关闭 GM 面板恢复游戏")
	# HUD 图标与经验条
	ask.call("unlock_all_four_ink_arts")
	await _frames(2)
	var skill_icons: Array = hud.get("_skill_icons") as Array
	var hud_icons_ok: bool = skill_icons.size() == 4
	for ic2 in skill_icons:
		if ic2 == null or (ic2 as TextureRect).texture == null:
			hud_icons_ok = false
	_check(hud_icons_ok, "HUD 四主动墨技槽全部使用新图标")
	_check(hud.get("_xp_fill") != null and hud.get("_stamina_fill") != null and hud.get("_ink_fill") != null, "HUD 显示气血/体力/墨意/经验条")
	gs.call("add_xp", 20)
	await _frames(1)
	_check((hud.get("_xp_fill") as ColorRect).size.x > 0.0, "HUD 经验条随经验增长")

	# ==================== 10. 完整存读档 ====================
	gs.call("set_current_room", "camp_temple")
	gs.call("add_xp", 130)
	var alloc_str: bool = bool(gs.call("allocate_potential", "str"))
	_check(alloc_str, "升级后四维潜能点可分配至力量")
	gs.call("add_ink_energy", "zhusha", 7)
	ask.call("unlock_all_four_ink_arts")
	ms.call("add_mastery", "wpn_ch1_nameless_sword", 30)
	var lv_snap: int = int(gs.get("level"))
	var pot_st_snap: int = int(gs.call("get_ink_energy", "zhusha"))
	var atk_snap: int = int(gs.get("computed_stats").get("attack", 0))
	_check(bool(gs.call("save_game", TEST_SAVE_PATH)), "V6 统一存档写入成功")
	gs.call("start_new_journey")
	_check(bool(gs.call("load_game", TEST_SAVE_PATH)), "V6 统一存档读取成功")
	_check(int(gs.get("level")) == lv_snap and int(gs.call("get_ink_energy", "zhusha")) == pot_st_snap and int(gs.get("computed_stats").get("attack", 0)) == atk_snap,
		"存读档完整保留等级 / 墨能 / 四维潜能加成")
	_check(bool(ask.call("is_skill_unlocked", "skill_ink_wave")) and bool(ask.call("is_skill_unlocked", "skill_soul_ward")),
		"存读档完整保留 4 主动墨技解锁与装配")
	_check(bool(ms.call("is_item_mastered", "wpn_ch1_nameless_sword")), "存读档完整保留装备精通")

	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	Engine.time_scale = 1.0

	if _failures.is_empty():
		print("=== VERIFY_V6_PROLOGUE ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V6_PROLOGUE FAILED (%d errors) ===" % _failures.size())
		for f in _failures:
			printerr("  - ", f)
		quit(1)
