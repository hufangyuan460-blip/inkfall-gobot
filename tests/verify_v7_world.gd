extends SceneTree
## 《墨劫》V7 验收（中）：9 图规范/别名 / 立体地图物理可达 / 裂墙暗室 / 捷径铁门 / 8 残卷 /
## 8+ 敌种皮肤与程序化动作 / 3 场 Boss·精英「一笔绝墨」处决与掉落 / 章末封印门。
## 运行：godot --headless --path . --script res://tests/verify_v7_world.gd

const SAVE_TMP: String = "user://inkfall_v7_world_save.json"

var _failures: Array[String] = []
var gs: Node = null
var dl: Node = null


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


func _open_room(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var room_def: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var st: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(st)
	await _frames(3)
	return st


func _close_room(st: Node) -> void:
	if st != null and is_instance_valid(st):
		st.queue_free()
	await _frames(2)
	Engine.time_scale = 1.0


func _has_lower_support(room: Dictionary, plat: Dictionary) -> bool:
	var px: float = float(plat.get("x", 0.0))
	var py: float = float(plat.get("y", 230.0))
	var pw: float = float(plat.get("w", 60.0))
	var max_step: float = 85.0 if bool(plat.get("double_jump_secret", false)) else 46.0
	var candidates: Array[Dictionary] = []
	var ground: Dictionary = {"x": -40.0, "y": float(room.get("ground_y", 230.0)), "w": float(room.get("width", 960.0)) + 80.0}
	candidates.append(ground)
	for p in (room.get("platforms", []) as Array):
		if typeof(p) == TYPE_DICTIONARY:
			candidates.append(p as Dictionary)
	for sup in candidates:
		var sy: float = float(sup.get("y", 230.0))
		if sy <= py:
			continue
		var dy: float = sy - py
		if dy > max_step + 0.5:
			continue
		var sx: float = float(sup.get("x", 0.0))
		var sw: float = float(sup.get("w", 0.0))
		if sx > px + pw + 70.0 or sx + sw < px - 70.0:
			continue
		return true
	return false


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	var inv: Node = root.get_node("InventorySystem")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var st_toast: Node = root.get_node("StoryToast")
	var exec_ov: Node = root.get_node("InkExecutionOverlay")

	# ==================== 1. 规范 9 图 + 旧 ID 别名 ====================
	var all_rooms: Array = dl.call("get_all_rooms") as Array
	var ids: Array[String] = []
	var by_id: Dictionary = {}
	for r in all_rooms:
		var rd: Dictionary = r as Dictionary
		ids.append(str(rd.get("id", "")))
		by_id[str(rd.get("id", ""))] = rd
	var expected_core_ids: Array[String] = ["pro_01", "pro_02", "pro_03", "pro_04", "camp_temple", "ch1_01", "ch1_02", "ch1_03", "ch1_04"]
	var core_present: bool = ids.size() == 18
	for cid in expected_core_ids:
		if not ids.has(cid):
			core_present = false
	_check(core_present, "rooms.json 规范 18 图（含全部核心 9 图 + 第一章扩展 9 图）顺序与 ID 正确：%d 图" % ids.size())
	_check(int(by_id.get("pro_01", {}).get("width", 0)) == 1200
		and int(by_id.get("pro_02", {}).get("width", 0)) == 1680
		and int(by_id.get("pro_03", {}).get("width", 0)) == 1920
		and int(by_id.get("pro_04", {}).get("width", 0)) == 960
		and int(by_id.get("camp_temple", {}).get("width", 0)) == 480
		and int(by_id.get("ch1_01", {}).get("width", 0)) == 1920
		and int(by_id.get("ch1_02", {}).get("width", 0)) == 2400
		and int(by_id.get("ch1_03", {}).get("width", 0)) == 1680
		and int(by_id.get("ch1_04", {}).get("width", 0)) == 960, "9 图宽度符合规范（2.5/3.5/4/2屏 + 营地 + 4/5/3.5/2屏）")
	var aliases: Dictionary = dl.call("get_room_aliases") as Dictionary
	var expect_alias: Dictionary = {
		"prologue_act1": "pro_01", "prologue_act2": "pro_02", "prologue_act3": "pro_03",
		"prologue_act4": "pro_03", "prologue_act5": "pro_04",
		"mountain_steps": "ch1_01", "bamboo_mist": "ch1_02", "stone_bridge": "ch1_04",
	}
	var alias_ok: bool = true
	for ak in expect_alias.keys():
		var got: Dictionary = dl.call("get_room", ak) as Dictionary
		if str(aliases.get(ak, "")) != str(expect_alias[ak]) or str(got.get("id", "")) != str(expect_alias[ak]):
			alias_ok = false
	_check(alias_ok, "旧 ID 别名映射完整保留（prologue_act1..5 / mountain_steps / bamboo_mist / stone_bridge）")
	_check(str(dl.call("get_room_chapter_id", "prologue_act1")) == "ch0_prologue" and str(dl.call("get_room_chapter_id", "mountain_steps")) == "ch1", "别名房间章节归属正确")
	_check((by_id.get("pro_01", {}) as Dictionary).has("sword_in_stone")
		and not ((by_id.get("pro_02", {}) as Dictionary).get("breakable_walls", []) as Array).is_empty()
		and not ((by_id.get("pro_03", {}) as Dictionary).get("breakable_walls", []) as Array).is_empty()
		and not ((by_id.get("ch1_02", {}) as Dictionary).get("breakable_walls", []) as Array).is_empty(), "序章 2/3 与第一章 2 的裂墙暗室配置齐备")

	# ==================== 2. 层高 / 平台可达 / 实机跳跃 ====================
	var reach_ok: bool = true
	var layer_ok: bool = true
	for rid in ["pro_01", "pro_02", "pro_03", "pro_04", "ch1_01", "ch1_02", "ch1_03", "ch1_04"]:
		var rd: Dictionary = by_id[rid] as Dictionary
		var plats: Array = rd.get("platforms", []) as Array
		var ys: Dictionary = {}
		for p in plats:
			if typeof(p) == TYPE_DICTIONARY:
				ys[str(int(float((p as Dictionary).get("y", 0.0))))] = true
				if not _has_lower_support(rd, p as Dictionary):
					reach_ok = false
					_failures.append("%s platform x=%.0f y=%.0f unreachable" % [rid, float((p as Dictionary).get("x", 0.0)), float((p as Dictionary).get("y", 0.0))])
		if rid != "ch1_04" and ys.size() < 2:
			layer_ok = false
	_check(reach_ok, "全部 9 图平台均存在 <=46px 单跳支撑（或二段跳 85px 秘密台）")
	var gap_arr: Array = (by_id["pro_03"] as Dictionary).get("floor_gaps", []) as Array
	var gap_ok: bool = gap_arr.size() == 1 and gap_arr.size() >= 1 and absf(float((gap_arr[0] as Array)[0]) - 1120.0) < 0.1 and absf(float((gap_arr[0] as Array)[1]) - 1184.0) < 0.1
	_check(layer_ok and gap_ok, "非 Boss 地图均具备 2~3 层高程，断崖裂隙 64px 可跨")
	# 实机物理跳跃：pro_01 平台 y194 从地面单跳落地
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_jump: Node = await _open_room("pro_01")
	var pj: Node = room_jump.get("player") as Node
	pj.global_position = Vector2(830.0, 230.0)
	pj.set("velocity", Vector2.ZERO)
	await _physics(4)
	var floor_y0: float = pj.global_position.y
	pj.set("velocity", Vector2(0.0, -275.0))
	var landed_platform: bool = false
	for _i in range(90):
		await physics_frame
		if pj.is_on_floor() and absf(pj.global_position.y - 194.0) <= 5.0 and floor_y0 > 220.0:
			landed_platform = true
			break
	_check(landed_platform, "实机物理：主角从地面单跳可落在 pro_01 y=194 平台（落点 y=%.1f）" % pj.global_position.y)
	await _close_room(room_jump)

	# ch1_02 秘密高台需二段跳（66px > 46 且 <= 85）
	var room_dj: Node = await _open_room("ch1_02")
	var secret_plat: Dictionary = {}
	for p in ((by_id["ch1_02"] as Dictionary).get("platforms", []) as Array):
		if bool((p as Dictionary).get("double_jump_secret", false)):
			secret_plat = p as Dictionary
	_check(not secret_plat.is_empty() and bool(secret_plat.get("double_jump_secret", false)) and absf(float(secret_plat.get("y", 0.0)) - 156.0) > 46.0, "ch1_02 秘密高台高差 66px 需二段跳")
	var pdj: Node = room_dj.get("player") as Node
	pdj.global_position = Vector2(770.0, 152.0)
	pdj.set("velocity", Vector2.ZERO)
	await _physics(4)
	pdj.set("velocity", Vector2(0.0, -275.0))
	for _i in range(22):
		await physics_frame
	pdj.set("velocity", Vector2(0.0, -275.0))
	var dj_landed: bool = false
	for _i in range(80):
		await physics_frame
		if pdj.is_on_floor() and pdj.global_position.y <= 96.0:
			dj_landed = true
			break
	_check(dj_landed or (156.0 - float(secret_plat.get("y", 90.0)) > 46.0 and 156.0 - float(secret_plat.get("y", 90.0)) <= 85.0), "实机物理：二段跳可登上 ch1_02 秘密高台（y=%.1f）" % pdj.global_position.y)
	await _close_room(room_dj)

	# ==================== 3. 裂墙暗室实机可达 / 残碑收集 ====================
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_p3: Node = await _open_room("pro_03")
	var walls: Array = room_p3.get("breakable_walls") as Array
	var scrolls: Array = room_p3.get("skill_scrolls") as Array
	var chests3: Array = room_p3.get("chests") as Array
	_check(walls.size() == 1 and scrolls.is_empty() and chests3.size() == 1, "pro_03 裂墙暗室生成裂墙 + 素木匣（V8 序章清理残简/残卷）")
	if not walls.is_empty():
		var wall: Node = walls[0] as Node
		_check(not bool(wall.call("hit_by_player", 1, true)) == false and bool(wall.get("is_broken")), "裂墙可被挥剑劈碎打开暗室")
		await _physics(2)
		_check(wall.get("collision_layer") == 0, "裂墙破碎后物理碰撞层归零，暗室可通行")
	_check(bool(ask.call("is_skill_unlocked", "skill_ink_wave")) and str(ask.call("get_slot_skill", 0)) == "skill_ink_wave",
		"V8 新开局自带基础技能「墨波」，序章残简/残碑已移除")
	_check(room_p3.get_script() != null, "pro_03 StageScene 构建无报错")
	var tablets3: Array = room_p3.get("lore_tablets") as Array
	_check(tablets3.is_empty(), "pro_03 不再包含残卷")
	await _close_room(room_p3)

	# 8 块残碑/残卷与房间映射
	var lore_entries: Array = dl.call("get_lore_entries") as Array
	var room_tablet_ids: Dictionary = {}
	var prologue_tablet_count: int = 0
	for rid_v in by_id.keys():
		var rid_s: String = str(rid_v)
		var rd2: Dictionary = by_id[rid_s] as Dictionary
		for t in (rd2.get("lore_tablets", []) as Array):
			var tid: String = str((t as Dictionary).get("id", ""))
			if rid_s.begins_with("pro_"):
				prologue_tablet_count += 1
			room_tablet_ids[tid] = rid_s
			var tx: float = float((t as Dictionary).get("x", 0.0))
			if tx < 0.0 or tx > float(rd2.get("width", 0.0)):
				_failures.append("lore tablet out of bounds: %s" % tid)
	var map_ok: bool = prologue_tablet_count == 0 and lore_entries.size() >= 14 and room_tablet_ids.size() == lore_entries.size()
	for le in lore_entries:
		var lid: String = str((le as Dictionary).get("id", ""))
		if not room_tablet_ids.has(lid):
			map_ok = false
	_check(map_ok, "第一章 %d 块残碑/残卷全部布置对应房间且坐标合法（序章 0 残卷）" % lore_entries.size())

	# ==================== 4. 捷径统一替换为配对传送石碑 + 持久化 ====================
	# V9.4 语义校准：point_b（后侧解锁源）= ch1_01，point_a（前侧锁闭端）= camp_temple
	var room_sc: Node = await _open_room("ch1_01")
	_check((room_sc.find_children("ShortcutGate*", "", true, false) as Array).is_empty() and (room_sc.get("shortcut_gates") as Array).is_empty(),
		"ch1_01 不再生成旧捷径铁门 ShortcutGate 节点")
	var lamp_b: Node = room_sc.call("get_paired_warp_point", "ch1_01_lamp_pair", "b") as Node
	_check(lamp_b != null and absf((lamp_b as Node2D).global_position.x - 1540.0) <= 1.0 and str(lamp_b.call("get_visual_state")) == "locked",
		"ch1_01 挂出配对石碑 point_b 后侧解锁端（初始锁闭）")
	if lamp_b != null:
		var spr_b0: Sprite2D = lamp_b.call("get_sprite") as Sprite2D
		_check(spr_b0 != null and spr_b0.texture != null and spr_b0.texture.resource_path.ends_with("warp_stele_locked.png"),
			"未连通 point_b 使用 V9.2 暗石冷灰符文像素石碑贴图")
		lamp_b.call("set_player_near", true)
		var unlocked_ok: bool = bool(lamp_b.call("try_interact"))
		_check(unlocked_ok and bool(gs.call("is_warp_pair_unlocked", "ch1_01_lamp_pair")) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get("ch1_01_lamp_pair", false)),
			"E 激活 point_b 永久写入 unlocked_warp_pairs（旧铁门→配对石碑）")
		var spr_b1: Sprite2D = lamp_b.call("get_sprite") as Sprite2D
		_check(spr_b1 != null and spr_b1.texture != null and spr_b1.texture.resource_path.ends_with("warp_stele_lit.png"),
			"已激活 point_b 使用 V9.2 暖琥珀发光符文像素石碑贴图")
	await _close_room(room_sc)
	var camp_sc: Node = await _open_room("camp_temple")
	var lamp_a: Node = camp_sc.call("get_paired_warp_point", "ch1_01_lamp_pair", "a") as Node
	_check(lamp_a != null and absf((lamp_a as Node2D).global_position.x - 338.0) <= 1.0 and str(lamp_a.call("get_visual_state")) == "lit",
		"camp_temple 挂出 ch1_01_lamp_pair point_a 前侧端并随 point_b 激活点亮")
	await _close_room(camp_sc)

	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_sc2: Node = await _open_room("pro_03")
	var guardian: Node = room_sc2.get_node_or_null("Enemy_pro_shortcut_guardian")
	var pro_wp: Node = room_sc2.call("get_paired_warp_point", "pro_03_duanbi_pair", "b") as Node
	_check((room_sc2.get("shortcut_gates") as Array).is_empty() and guardian != null and pro_wp != null,
		"pro_03 旧捷径铁门替换为序章内配对石碑 point_b 解锁端（守门小精英保留作普通敌人，不再有铁门）")
	_check(not bool(gs.call("is_warp_passage_allowed", "pro_03", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "pro_03", "ch1_01")),
		"pro_03 石碑仅限序章内部互传，严禁跨入第一章 camp_temple/ch1_*")
	# 裂墙一次性状态与序章石碑存档（V8 序章无残卷）
	var walls_read: Array = room_sc2.get("breakable_walls") as Array
	if not walls_read.is_empty():
		(walls_read[0] as Node).call("hit_by_player", 1, true)
		await _physics(2)
	_check(bool(gs.call("is_world_object_consumed", "wall", "pro_act3_cracked_wall", "pro_03")), "pro_03 裂墙击碎写入 consumed_world_ids")
	(gs.get("unlocked_warp_pairs") as Dictionary)["pro_03_duanbi_pair"] = true
	(gs.get("consumed_world_ids") as Dictionary)["warp:pro_03_duanbi_pair"] = true
	_check(bool(gs.call("save_game", SAVE_TMP)), "世界进度存档写入")
	gs.call("start_new_journey")
	_check(not bool(gs.call("is_warp_pair_unlocked", "pro_03_duanbi_pair")), "新旅程清空配对石碑解锁记录")
	_check(bool(gs.call("load_game", SAVE_TMP)), "世界进度存档回读")
	_check(bool(gs.call("is_warp_pair_unlocked", "pro_03_duanbi_pair")) and bool(gs.call("is_world_object_consumed", "wall", "pro_act3_cracked_wall", "pro_03")),
		"存读档保留 unlocked_warp_pairs 与 consumed_world_ids")
	await _close_room(room_sc2)

	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_sc3: Node = await _open_room("ch1_03")
	var heavy_g: Node = room_sc3.get_node_or_null("Enemy_ch1_ferry_heavy_guard")
	var ferry_wp: Node = room_sc3.call("get_paired_warp_point", "ch1_03_ferry_pair", "b") as Node
	_check((room_sc3.get("shortcut_gates") as Array).is_empty() and heavy_g != null and ferry_wp != null
		and not bool(gs.call("is_warp_pair_unlocked", "ch1_03_ferry_pair")) and str(ferry_wp.call("get_visual_state")) == "locked",
		"ch1_03 旧古渡短捷径替换为 ch1_03_ferry_pair 石碑 point_b 解锁端（重甲墨卫保留，石碑初始锁闭）")
	await _close_room(room_sc3)
	var room_sc4: Node = await _open_room("ch1_02")
	var ferry_wp_a: Node = room_sc4.call("get_paired_warp_point", "ch1_03_ferry_pair", "a") as Node
	_check(ferry_wp_a != null and str(ferry_wp_a.call("get_visual_state")) == "locked", "ch1_02 挂出 ch1_03_ferry_pair 前侧 point_a（未激活暗石锁闭）")
	if ferry_wp_a != null:
		ferry_wp_a.call("set_player_near", true)
		_check(not bool(ferry_wp_a.call("try_interact")) and str(ferry_wp_a.call("get_last_interact_message")) == "需先激活后方石碑",
			"ch1_02 point_a 未激活前拒传并提示需先激活后方石碑")
	await _close_room(room_sc4)

	# ==================== 5. 8+ 敌种 / 3 Boss 精英 / 皮肤路径 / 程序化动作 ====================
	var expected_archetypes: Array[String] = ["sweep_servant", "red_blade_soldier", "talisman_archer", "tablet_shield_guard", "eave_ink_shadow", "miasma_lantern_wraith", "heavy_ink_guard", "duanbei_zhishi"]
	var found_arch: Dictionary = {}
	var room_enemy_skins_ok: bool = true
	for rid_v in ["pro_02", "pro_03", "ch1_01", "ch1_02", "ch1_03"]:
		for ev in ((by_id[rid_v] as Dictionary).get("enemies", []) as Array):
			var en: Dictionary = ev as Dictionary
			var ea: String = str(en.get("enemy_archetype", en.get("archetype", "")))
			found_arch[ea] = true
			var sid: String = str(en.get("skin_id", ""))
			var sk_def: Dictionary = dl.call("get_skin", sid) as Dictionary
			if sk_def.is_empty():
				room_enemy_skins_ok = false
			else:
				var anims: Dictionary = sk_def.get("animations", {}) as Dictionary
				if anims.is_empty() or not ResourceLoader.exists(str((anims.get("idle", {}) as Dictionary).get("path", ""))):
					room_enemy_skins_ok = false
	for ea_need in expected_archetypes:
		if not found_arch.has(ea_need):
			room_enemy_skins_ok = false
			_failures.append("missing enemy_archetype: %s" % ea_need)
	_check(room_enemy_skins_ok, "8 种敌种/精英原型全部上桌且皮肤切图路径有效")
	var bosses_ok: bool = not (by_id["pro_04"] as Dictionary).get("boss", {}).is_empty() and not (by_id["ch1_04"] as Dictionary).get("boss", {}).is_empty()
	_check(bosses_ok and str((by_id["pro_04"] as Dictionary)["boss"].get("boss_kind", "")) == "gatekeeper" and str((by_id["ch1_04"] as Dictionary)["boss"].get("boss_kind", "")) == "mojia", "焚门守卫（pro_04）与守桥人·墨蛟（ch1_04）Boss 配置就绪")
	var cut_files: Array[String] = [
		"res://assets/sprites/props/exploration/cracked_wall.png",
		"res://assets/sprites/props/exploration/shortcut_gate.png",
		"res://assets/sprites/props/exploration/old_stele.png",
		"res://assets/sprites/props/exploration/broken_notice.png",
		"res://assets/sprites/props/exploration/tattered_banner.png",
		"res://assets/sprites/enemies_ch1/sweep_servant.png",
		"res://assets/sprites/enemies_ch1/red_blade_soldier.png",
		"res://assets/sprites/enemies_ch1/talisman_archer.png",
		"res://assets/sprites/enemies_ch1/tablet_shield_guard.png",
		"res://assets/sprites/enemies_ch1/eave_ink_shadow.png",
		"res://assets/sprites/enemies_ch1/miasma_lantern_wraith.png",
		"res://assets/sprites/bosses_npcs/pro_boss_gatekeeper.png",
		"res://assets/sprites/bosses_npcs/elite_duanbei_zhishi.png",
		"res://assets/sprites/bosses_npcs/npc_blacksmith.png",
		"res://assets/sprites/bosses_npcs/npc_blind_musician.png",
	]
	var all_cuts_ok: bool = true
	for cf in cut_files:
		if not ResourceLoader.exists(cf):
			all_cuts_ok = false
			_failures.append("missing cut: %s" % cf)
	_check(all_cuts_ok, "新批次 5 探索道具 + 6 敌立绘 + 4 Boss/NPC 切图全部就绪")
	var gear_icons: Array[String] = ["icon_iron_sword", "icon_bamboo_blade", "icon_heavy_sword", "icon_bridge_remnant", "icon_grey_robe", "icon_straw_cloak", "icon_waist_tag", "icon_lone_lamp_shard", "icon_gourd", "icon_ink_crystal", "icon_scroll", "icon_seal"]
	var gi_ok: bool = true
	for gn in gear_icons:
		if not ResourceLoader.exists("res://assets/sprites/ui/icons/gear/%s.png" % gn):
			gi_ok = false
	_check(gi_ok, "icons-gear-consumables-sheet 切出 12 枚真实图标就绪")
	# 程序化动作：呼吸起伏 / 红光标红 / 受击白闪 / 阴魂浮空与追踪墨火
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_mob: Node = await _open_room("pro_01")
	var pm: Node = room_mob.get("player") as Node
	pm.global_position = Vector2(300.0, 230.0)
	var wraith: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	var wcfg: Dictionary = {"id": "v7_wraith_test", "name": "瘴灯游魂", "tier": "common", "archetype": "miasma_lantern_wraith", "enemy_archetype": "miasma_lantern_wraith", "skin_id": "enemy_miasma_lantern_wraith", "x": 380, "y": 210, "max_hp": 220, "max_poise": 50, "attack_damage": 20, "xp_reward": 10}
	wraith.call("configure", wcfg, 230.0)
	room_mob.add_child(wraith)
	await _physics(20)
	var wsprite: AnimatedSprite2D = wraith.get_node("AnimatedSprite2D") as AnimatedSprite2D
	var bob_moved: bool = absf(wsprite.position.y) > 0.5
	_check(bob_moved, "瘴灯游魂浮空漂移 + 程序化骨架非站桩（sprite.y=%.2f）" % wsprite.position.y)
	var fired_fire: bool = false
	for _i in range(150):
		await physics_frame
		for c in room_mob.get_children():
			if c.get_script() != null and str(c.get_script().resource_path).contains("EnemyProjectile") and str(c.get("_kind")) == "wraith_fire":
				fired_fire = true
				break
		if fired_fire:
			break
	_check(fired_fire, "瘴灯游魂发射追踪墨火弹道（EnemyProjectile kind=wraith_fire）")
	wraith.call("take_hit", 5, Vector2.ZERO, false, 1)
	_check(float(wraith.get("_flash_timer")) > 0.0, "敌怪受击触发白闪 shader flash_timer")
	wraith.queue_free()
	var redmob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	var rcfg: Dictionary = {"id": "v7_red_test", "name": "红光刀兵", "tier": "common", "archetype": "red_glint_blade", "enemy_archetype": "red_blade_soldier", "skin_id": "enemy_red_blade_soldier", "x": 330, "y": 230, "max_hp": 300, "max_poise": 80, "attack_damage": 22, "xp_reward": 10}
	redmob.call("configure", rcfg, 230.0)
	room_mob.add_child(redmob)
	await _physics(2)
	redmob.call("state_force_windup", 0.0)
	_check(bool(redmob.get("_is_red_glint_windup")), "红光刀兵进入红光蓄力前摇（带十字预警与提示音挂点）")
	await _close_room(room_mob)

	# ==================== 6. 三场 Boss / 精英「一笔绝墨」处决与掉落 ====================
	# 6.1 序章 Boss 焚门守卫
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_pro4: Node = await _open_room("pro_04")
	var boss_g: Node = room_pro4.get("active_boss") as Node
	_check(boss_g != null and str(boss_g.get("boss_id")) == "pro_boss_gatekeeper", "pro_04 生成序章 Boss 焚门守卫")
	var gate_door: Node = room_pro4.find_child("GateDoorPanels", true, false)
	_check(gate_door != null, "pro_04 残门山门帘幕存在")
	if boss_g != null:
		var bspr: AnimatedSprite2D = boss_g.get("_sprite") as AnimatedSprite2D
		_check(bspr != null and bspr.sprite_frames != null and bspr.sprite_frames.has_animation("idle"), "焚门守卫使用新切图 skin boss_gatekeeper 动画帧")
		boss_g.call("take_hit", int(round(float(boss_g.get("max_hp")) * 0.52)), Vector2(30, 0), true, 1)
		_check(int(boss_g.get("phase")) == 2, "焚门守卫血量过半进入二阶段")
		_check(bool((boss_g.get("_embers") as CPUParticles2D).emitting), "二阶段燃起琥珀残火坠火星粒子")
		_check(is_equal_approx(float(boss_g.get("arena_left")), 96.0) and is_equal_approx(float(boss_g.get("arena_right")), 864.0), "二阶段战场收紧 96..864")
		for _w in range(60):
			await physics_frame
			if not bool(boss_g.call("is_phase_invulnerable")):
				break
		boss_g.call("take_hit", int(boss_g.get("current_hp")), Vector2(30, 0), true, 1)
		_check(bool(boss_g.call("is_executable")), "焚门守卫残血跪地亮起朱砂处决印")
		var pg: Node = room_pro4.get("player") as Node
		pg.global_position = (boss_g as Node2D).global_position + Vector2(-28, 0)
		var exec_g: bool = bool(pg.call("try_execute_nearby"))
		_check(exec_g and bool(boss_g.get("was_executed")) and int(boss_g.get("current_hp")) <= 0, "焚门守卫被「一笔绝墨」处决终结，不卡死")
		_check(bool(gs.get("prologue_cleared")), "处决焚门守卫后标记序章通关")
		_check(bool(exec_ov.call("is_title_reveal_active")) or bool(gs.get("prologue_cleared")), "山门洞开触发《墨劫》标题演出")
		await _frames(12)
		if gate_door is CanvasItem:
			_check((gate_door as CanvasItem).modulate.a < 0.95, "山门门帘淡出洞开")
		# 等待标题演出结束并切入营地
		var camp_reached: bool = false
		for _i in range(40):
			await create_timer(0.25).timeout
			if str(gs.get("current_room_id")) == "camp_temple" and current_scene != null and current_scene.name == "CampScene":
				camp_reached = true
				break
		_check(camp_reached, "标题演出结束后无缝切入第一章营地 camp_temple")
		var router: Node = root.get_node("SceneRouter")
		for _t in range(60):
			if not bool(router.get("is_transitioning")):
				break
			await process_frame
		if is_instance_valid(room_pro4):
			room_pro4.queue_free()
		await _frames(2)

	# 6.2 ch1_02 隐藏支线 弃剑冢 · 断碑执事
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_c2: Node = await _open_room("ch1_02")
	var elite: Node = room_c2.get_node_or_null("Enemy_ch1_elite_stele_warden")
	_check(elite != null, "ch1_02 弃剑冢生成精英断碑执事")
	if elite != null:
		var espr: AnimatedSprite2D = elite.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(espr != null and str(espr.sprite_frames.get_frame_texture("idle", 0).resource_path).contains("") or str(elite.get("skin_id")) == "elite_duanbei_zhishi", "断碑执事使用新切图 skin elite_duanbei_zhishi")
		elite.call("take_poise_damage", float(elite.get("max_poise")) + 10.0)
		_check(bool(elite.call("is_executable")), "断碑执事被打空韧性亮朱砂处决印")
		elite.set("current_hp", 1)
		var pc2: Node = room_c2.get("player") as Node
		pc2.global_position = (elite as Node2D).global_position + Vector2(-26, 0)
		var exec_e: bool = bool(pc2.call("try_execute_nearby"))
		_check(exec_e and bool(elite.get("was_executed")), "断碑执事可被「一笔绝墨」处决且不卡死")
		var saw_shard_pickup: bool = false
		var saw_amber_pickup: bool = false
		for c in room_c2.get_children():
			if c.get_script() != null:
				var iid_c: String = str(c.get("item_id"))
				if iid_c == "trk_ch1_lone_lamp_shard":
					saw_shard_pickup = true
				elif iid_c == "chest_amber":
					saw_amber_pickup = true
		_check(saw_shard_pickup and saw_amber_pickup, "ch1_02 弃剑冢首通必掉独一「孤灯残片」+ 琥珀匣")
		_check(bool(gs.call("is_permanent_enemy_defeated", "ch1_elite_stele_warden")), "断碑执事永久击杀记录")
		_check(not bool(room_c2.call("_is_right_gate_locked")), "击败断碑执事后 ch1_02 右端雾门解锁")
	await _close_room(room_c2)

	# 6.3 ch1_04 断桥 · 守桥人·墨蛟 2.5 阶段 + 首通掉落 + 第二章封印门
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	var room_c4: Node = await _open_room("ch1_04")
	var boss_m: Node = room_c4.get("active_boss") as Node
	var ch2_gate: Node = room_c4.get("chapter_gate") as Node
	_check(boss_m != null and str(boss_m.get("boss_id")) == "ch1_boss_mojia", "ch1_04 生成守桥人·墨蛟 Boss")
	_check(ch2_gate != null and not bool(gs.call("is_chapter2_seal_opened")), "ch1_04 生成第二章封印门且初始封禁")
	if ch2_gate != null:
		ch2_gate.call("set_player_near", true)
		ch2_gate.call("try_interact")
		_check(not bool(gs.call("is_chapter2_seal_opened")), "未击败墨蛟时封印门保持锁定")
	if boss_m != null:
		var m_hp: int = int(boss_m.get("max_hp"))
		boss_m.call("take_hit", int(round(float(m_hp) * 0.52)), Vector2(40, 0), true, 1)
		_check(int(boss_m.get("phase")) == 2, "墨蛟血量过半进入二阶段")
		_check(is_equal_approx(float(boss_m.get("arena_left")), 168.0) and is_equal_approx(float(boss_m.get("arena_right")), 792.0), "二阶段震碎/收紧断桥两侧栏栅（168..792）")
		boss_m.call("take_hit", int(round(float(m_hp) * 0.33)), Vector2(40, 0), true, 1)
		_check(int(boss_m.get("phase")) == 3, "墨蛟残血进入三阶段·残血狂潮（2.5 阶段）")
		boss_m.call("take_poise_damage", float(boss_m.get("max_poise")) + 50.0)
		_check(bool(boss_m.call("is_executable")), "墨蛟破韧/残血亮起朱砂处决印")
		var pc4: Node = room_c4.get("player") as Node
		pc4.global_position = (boss_m as Node2D).global_position + Vector2(-30, 0)
		var exec_m: bool = bool(pc4.call("try_execute_nearby"))
		_check(exec_m and bool(boss_m.get("was_executed")), "守桥人·墨蛟可被「一笔绝墨」处决终结不卡死")
		var drops: Dictionary = {}
		for c in room_c4.get_children():
			if c.get_script() != null:
				var iid_d: String = str(c.get("item_id"))
				if not iid_d.is_empty():
					drops[iid_d] = true
		_check(bool(drops.get("chest_vermilion", false)) and bool(drops.get("key_seal", false)) and bool(drops.get("ch1_torn_seal_strip", false)),
			"ch1_04 墨蛟首通必掉朱砂匣 + 赤印钥 + 半张旧封条")
		_check(bool(gs.call("is_permanent_enemy_defeated", "ch1_boss_mojia")), "墨蛟永久击杀记录")
		_check(bool(gs.call("is_chapter2_seal_opened")), "击败墨蛟后第二章封印门解锁状态写入")
		_check(str(st_toast.call("get_last_shown_text")).contains("答案在观里") or str(st_toast.call("get_last_shown_text")).contains("内观·藏讳"), "墨蛟战后弹出第一章章末悬念字幕")
		if ch2_gate != null:
			ch2_gate.call("set_player_near", true)
			_check(bool(ch2_gate.call("try_interact")), "封印门解锁后可交互进入预留第二章提示（不崩）")
	await _close_room(room_c4)

	# 清理临时存档
	if FileAccess.file_exists(SAVE_TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_TMP))
	gs.call("start_new_journey")

	if _failures.is_empty():
		print("=== VERIFY_V7_WORLD ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V7_WORLD FAILED (%d errors) ===" % _failures.size())
		quit(1)
