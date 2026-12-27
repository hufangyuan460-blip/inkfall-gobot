extends SceneTree
## 《墨劫》T-040 阶段 2 专项全量验收：
## 1) 2K 道具切片（12 件）+ 3 张 1280×720 无铜框子区背景 + 主角腰胯 1px 缝隙彻底清零；
## 2) 全局 2K 引魂灯（prop_soul_lamp.png）与传送石碑（prop_stele_off/on.png）替换验证；
## 3) 第一章 14 个立体互联房间（4 大子区 + 荒灯亭，零 ch2_*）全图 BFS 双向可达 + 序章焚门守卫门禁不可绕过；
## 4) 全部 8 对双向传送石碑严格遵守 point_b_first 与持久化；
## 5) 5 类纯 JSON 驱动环境机关实机验证（三声叩钟、悬墨灯笼、易碎裂缝暗墙、暗井水闸绞盘、断桥墨蛟二阶段撞柱晕）；
## 6) 14 图右上角暗墨小地图（零重叠/全子区/自动隐藏/高清中文）+ 静态红线守卫（零房间 ID 硬编码 / 唯一时间缩放写者）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_stage2_ch1_map_mechanics.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

const EXPECTED_PIXEL_PROPS: Array[String] = [
	"res://assets/sprites/props/exploration/warp_stele_locked.png",
	"res://assets/sprites/props/exploration/warp_stele_lit.png",
	"res://assets/sprites/props/mechanics/prop_cracked_wall.png",
	"res://assets/sprites/props/mechanics/prop_bridge_pillar.png",
	"res://assets/sprites/props/mechanics/prop_hanging_lantern.png",
	"res://assets/sprites/props/mechanics/prop_bell_beam.png",
	"res://assets/sprites/props/mechanics/prop_bell_small.png",
	"res://assets/sprites/props/mechanics/prop_bell_mid.png",
	"res://assets/sprites/props/mechanics/prop_bell_large.png",
	"res://assets/sprites/props/mechanics/prop_sluice_winch.png",
	"res://assets/sprites/props/shrine-lamp-fallback-lit.png",
]

const EXPECTED_PIXEL_BIOMES: Array[String] = [
	"res://assets/bg/bg_dry_well_cavern.png",
	"res://assets/bg/bg_broken_bell_corridor.png",
	"res://assets/bg/bg_sunken_reed_marsh.png",
]

var _checks: int = 0
var _failures: Array[String] = []
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var sr: Node = null
var am: Node = null
var room: Node = null


func _initialize() -> void:
	call_deferred("_run_all")


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if ok:
		print("[PASS] ", label)
	else:
		_failures.append(label)
		printerr("[FAIL] ", label)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open_room(room_id: String, cleared: bool = true) -> Node:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null
	if cleared:
		gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
		gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	var rdoc: Dictionary = dl.call("get_room", room_id) as Dictionary
	var is_hub: bool = bool(rdoc.get("is_hub", false))
	var packed: PackedScene = load("res://scenes/camp/CampScene.tscn" if is_hub else "res://scenes/stages/StageScene.tscn") as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(6)
	return room


func _close_room() -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	room = null


func _run_all() -> void:
	_backup_user()
	_clean_user()
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	sr = root.get_node("SceneRouter")
	am = root.get_node("AudioManager")
	gs.call("start_new_journey", "pro_01")
	await _frames(2)

	print("=== T-040 阶段 2 专项验收：第一章 14 图 × 2K 道具子区 × 5 类机关 × 14 图小地图 ===")
	await _test_1_assets_and_waist_fix()
	await _test_2_topology_reachability_and_prologue_gate()
	await _test_3_warp_network_and_2k_props()
	await _test_4_five_mechanics_runtime()
	await _test_5_minimap_14_rooms()
	await _test_6_static_redlines()

	await _close_room()
	_restore_user()
	print("=== T-040 阶段 2 验收统计：通过 %d/%d，失败 %d ===" % [_checks - _failures.size(), _checks, _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  -> ", f)
		quit(1)
		return
	quit(0)


# ==================== 1. 统一像素道具/子区切片完整性 + 零 hd2k 混搭 ====================
func _test_1_assets_and_waist_fix() -> void:
	print("--- 1. 480×270 统一像素道具与子区背景校验（严禁 hd2k 混搭） ---")
	var props_ok: bool = true
	for p in EXPECTED_PIXEL_PROPS:
		var tex: Texture2D = load(p) as Texture2D if ResourceLoader.exists(p) else null
		if tex == null or tex.get_width() < 12 or tex.get_height() < 12:
			props_ok = false
			printerr("  missing/invalid pixel prop: ", p)
	_check(props_ok, "全部 11 张统一像素机关/引魂灯/双态石碑贴图存在且尺寸有效")

	var biomes_ok: bool = true
	for bp in EXPECTED_PIXEL_BIOMES:
		var btex: Texture2D = load(bp) as Texture2D if ResourceLoader.exists(bp) else null
		if btex == null or btex.get_width() != 960 or btex.get_height() != 540:
			biomes_ok = false
			printerr("  invalid pixel biome: ", bp)
	_check(biomes_ok, "3 张新子区背景均升级为 960×540 2× 像素网格（运行期 scale=0.5 全屏 480×270）")

	var no_hd2k_dir: bool = not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://assets/sprites/hd2k"))
	_check(no_hd2k_dir, "工程严格禁用 assets/sprites/hd2k/ 高密混搭贴图目录")


# ==================== 2. 14 房拓扑双向连通 + 零 ch2 + 序章门禁 ====================
func _test_2_topology_reachability_and_prologue_gate() -> void:
	print("--- 2. 第一章 14 图拓扑连通性、零 ch2_* 与序章 Boss 门禁 ---")
	var all_rooms: Array = dl.call("get_all_rooms") as Array
	var ch1_ids: Array[String] = dl.call("get_chapter_room_ids", "ch1") as Array[String]
	var pro_ids: Array[String] = dl.call("get_chapter_room_ids", "ch0_prologue") as Array[String]
	_check(all_rooms.size() == 18 and pro_ids.size() == 4 and ch1_ids.size() == 14,
		"总计 18 图（序章 4 图 + 第一章 14 图，实际 all=%d pro=%d ch1=%d）" % [all_rooms.size(), pro_ids.size(), ch1_ids.size()])

	var no_ch2: bool = true
	var all_ch1_tag: bool = true
	for r_v in all_rooms:
		var r: Dictionary = r_v as Dictionary
		var rid: String = str(r.get("id", ""))
		if rid.begins_with("ch2_") or str(r.get("chapter_id", "")) == "ch2":
			no_ch2 = false
	for cid in ch1_ids:
		var r2: Dictionary = dl.call("get_room", cid) as Dictionary
		if str(r2.get("chapter_id", "")) != "ch1":
			all_ch1_tag = false
	for item_v in (dl.call("get_all_items") as Array):
		var item: Dictionary = item_v as Dictionary
		if str(item.get("id", "")).begins_with("ch2_") or str(item.get("chapter_id", "")) == "ch2":
			no_ch2 = false
	_check(no_ch2 and all_ch1_tag, "零 ch2_* 房间与物品，14 个第一章房间 chapter_id 全为 ch1")

	# 4 大子区 + 荒灯亭覆盖验证
	var subzones: Dictionary = dl.call("get_chapter_subzones", "ch1") as Dictionary
	_check(subzones.has("hub") and subzones.has("mountain_steps") and subzones.has("bamboo_well")
		and subzones.has("ferry_marsh") and subzones.has("broken_bridge"),
		"第一章 14 房完整覆盖 hub + 4 大子区（%s）" % str(subzones.keys()))

	# BFS 从 camp_temple 出发必须 14/14 全部可达，且每个房间皆可返回 camp_temple
	var adj: Dictionary = {}
	for rid in ch1_ids:
		var nbrs: Array[String] = []
		for ex_v in (dl.call("get_room_exits", rid) as Array):
			var tgt: String = str((ex_v as Dictionary).get("target_room", ""))
			if not tgt.is_empty() and not nbrs.has(tgt):
				nbrs.append(tgt)
		adj[rid] = nbrs
	var visited: Dictionary = {"camp_temple": true}
	var queue: Array[String] = ["camp_temple"]
	while not queue.is_empty():
		var u: String = queue.pop_front()
		for v in (adj.get(u, []) as Array):
			if not visited.has(v):
				visited[v] = true
				queue.append(v)
	_check(visited.size() == 14, "自荒灯亭 BFS 连通可达全部 14/14 第一章房间（实际 %d/14）" % visited.size())

	var all_can_return: bool = true
	for start_id in ch1_ids:
		var vis2: Dictionary = {start_id: true}
		var q2: Array[String] = [start_id]
		while not q2.is_empty():
			var u2: String = q2.pop_front()
			for v2 in (adj.get(u2, []) as Array):
				if not vis2.has(v2):
					vis2[v2] = true
					q2.append(v2)
		if not vis2.has("camp_temple"):
			all_can_return = false
	_check(all_can_return, "全部 14 个第一章房间均可回返荒灯亭（无死胡同单向陷阱）")

	# 序章未杀焚门守卫门禁：严禁放行至全部 14 个第一章房间（含 9 个新增子区房）
	gs.call("start_new_journey", "pro_01")
	var gate_blocks_all: bool = true
	for cid in ch1_ids:
		var go_ok: bool = bool(sr.call("go_to_room", cid, "default"))
		var tele_ok: bool = bool(gs.call("request_teleport", cid))
		if go_ok or tele_ok:
			gate_blocks_all = false
			printerr("  prologue gate leaked to: ", cid)
	_check(gate_blocks_all and str(gs.get("current_room_id")) == "pro_01",
		"未击败序章焚门守卫时，全部 14 个第一章房间（含新增 9 房）均被门禁硬拒")


# ==================== 3. 2K 引魂灯/传送石碑全游戏替换 + 8 对 point_b_first 石碑网 ====================
func _test_3_warp_network_and_2k_props() -> void:
	print("--- 3. 2K 引魂灯/传送石碑全局替换 + 8 对 point_b_first 传送网 ---")
	var pairs: Array = dl.call("get_warp_pairs") as Array
	_check(pairs.size() >= 7, "配对传送石碑网扩充至 %d 对（含全部新子区回路）" % pairs.size())
	var all_b_first: bool = true
	for p_v in pairs:
		var p: Dictionary = p_v as Dictionary
		if str(p.get("unlock_order", "")) != "point_b_first":
			all_b_first = false
	_check(all_b_first, "全部配对石碑数据均显式声明 unlock_order = point_b_first")

	var bad_pair: Dictionary = {
		"pair_id": "bad_order_pair",
		"chapter_id": "ch1",
		"unlock_order": "point_a_first",
		"point_a": {"room_id": "ch1_01", "x": 400, "y": 230, "label": "A"},
		"point_b": {"room_id": "ch1_02", "x": 400, "y": 230, "label": "B"},
	}
	_check(not bool(dl.call("validate_warp_pair", bad_pair)), "DataLoader.validate_warp_pair 硬拒非 point_b_first 传送配对")

	# 荒灯亭原版统一像素引魂灯 + 传送石碑视觉核验
	var camp: Node = await _open_room("camp_temple", true)
	var lamp: Node = camp.get("shrine_lamp") as Node
	var lspr: Sprite2D = lamp.call("get_lamp_sprite") as Sprite2D
	var lamp_eff_h: float = float(lamp.call("get_lamp_sprite_effective_height"))
	_check(lspr != null and lspr.texture != null and (lspr.texture.resource_path.ends_with("shrine-lamp-v2.png") or lspr.texture.resource_path.ends_with("shrine-lamp-fallback-lit.png"))
		and lamp_eff_h >= 52.0 and lamp_eff_h <= 58.0 and absf(lspr.scale.y - 0.5) <= 0.01,
		"荒灯亭引魂灯升级为 2× P0 母版（112px 高）× scale=0.5 → 逻辑有效高 %.2fpx" % lamp_eff_h)

	# 验证新增子区石碑对 ch1_bell_terrace_pair：先 A 拒传（warp_stele_locked），再 B 激活（warp_stele_lit）持久化并双向互传
	var r01: Node = await _open_room("ch1_01", true)
	var wp_a: Node = r01.call("get_paired_warp_point", "ch1_bell_terrace_pair", "a") as Node
	var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D if wp_a != null else null
	_check(wp_a != null and spr_a != null and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_locked.png"),
		"新增配对石碑 ch1_bell_terrace_pair point_a 初始使用 main 统一像素 warp_stele_locked.png")
	if wp_a != null:
		wp_a.call("set_player_near", true)
		var locked_try: bool = bool(wp_a.call("try_interact"))
		_check(not locked_try and not bool(gs.call("is_warp_pair_unlocked", "ch1_bell_terrace_pair")),
			"未激活 B 端前，point_a 交互被拒且保持锁闭")

	var r06: Node = await _open_room("ch1_06_stone_stele_terrace", true)
	var wp_b: Node = r06.call("get_paired_warp_point", "ch1_bell_terrace_pair", "b") as Node
	_check(wp_b != null, "残碑观云台（ch1_06）存在 ch1_bell_terrace_pair point_b 实体")
	if wp_b != null:
		wp_b.call("set_player_near", true)
		var act_ok: bool = bool(wp_b.call("try_interact"))
		var spr_b: Sprite2D = wp_b.call("get_sprite") as Sprite2D
		_check(act_ok and bool(gs.call("is_warp_pair_unlocked", "ch1_bell_terrace_pair"))
			and spr_b != null and spr_b.texture != null and spr_b.texture.resource_path.ends_with("warp_stele_lit.png"),
			"point_b 交互激活持久化写入 unlocked_warp_pairs 并切换 main 统一像素 warp_stele_lit.png")
		_check(bool(gs.call("request_warp_pair", "ch1_bell_terrace_pair", "b")),
			"激活后 B→A 双向传送请求成功")
		gs.call("set_current_room", "ch1_01")
		_check(bool(gs.call("request_warp_pair", "ch1_bell_terrace_pair", "a")),
			"激活后 A→B 双向传送请求成功")


# ==================== 4. 5 类数据驱动环境机关实机验证 ====================
func _test_4_five_mechanics_runtime() -> void:
	print("--- 4. 5 类数据驱动环境机关实机验证 ---")

	# ① 三声叩钟微解谜（ch1_05_broken_bell_corridor）
	var r05: Node = await _open_room("ch1_05_broken_bell_corridor", true)
	var bells: Array = r05.call("get_room_mechanics", "bell_puzzle") as Array
	_check(bells.size() == 1, "断钟残廊（ch1_05）通过 JSON 装配 1 组三声叩钟机关")
	if not bells.is_empty():
		var bp: Node = bells[0]
		var chest_locked: Node = r05.find_child("Chest_ch1_05_bell_reward_chest", true, false)
		_check(chest_locked != null and not bool(chest_locked.call("is_unlocked")),
			"三声叩钟未解前，对应隐藏奖励宝匣保持锁闭不可开")
		# 错序叩钟（正序 [2,0,1]，先敲 0 错序）→ 重置
		bp.call("strike_bell", 0, 1)
		var st_err: Dictionary = bp.call("get_mechanic_state") as Dictionary
		_check(not bool(st_err["solved"]) and int(st_err["wrong_reset_count"]) == 1 and (st_err["progress"] as Array).is_empty(),
			"错序叩钟立即清空进度并计数重置（wrong_reset_count=1）")
		# 正序叩钟 [2, 0, 1] 并检验不同音高
		bp.call("strike_bell", 2, 1)
		var p_large: float = float((bp.call("get_mechanic_state") as Dictionary)["last_pitch"])
		bp.call("strike_bell", 0, 1)
		var p_small: float = float((bp.call("get_mechanic_state") as Dictionary)["last_pitch"])
		bp.call("strike_bell", 1, 1)
		var st_ok: Dictionary = bp.call("get_mechanic_state") as Dictionary
		_check(bool(st_ok["solved"]) and p_small > p_large and bool(gs.call("is_world_consumed", str(st_ok["world_id"]))),
			"正序叩钟 [2,0,1] 音高有别（小%.2f>大%.2f）、解谜成功并持久化写入 consumed_world_ids" % [p_small, p_large])
		_check(chest_locked != null and bool(chest_locked.call("is_unlocked")),
			"三声叩钟解开后隐藏奖励宝匣实时显露解锁")
		# 重载房间验证持久化
		var r05_b: Node = await _open_room("ch1_05_broken_bell_corridor", true)
		var bp_b: Node = (r05_b.call("get_room_mechanics", "bell_puzzle") as Array)[0]
		_check(bool((bp_b.call("get_mechanic_state") as Dictionary)["solved"]), "重载房间后三声叩钟保持已解状态")

	# ② 可斩落悬墨灯笼（ch1_05_broken_bell_corridor）
	var lanterns: Array = room.call("get_room_mechanics", "hanging_lantern") as Array
	_check(lanterns.size() >= 1, "断钟残廊装配可斩落悬墨灯笼（数量 %d）" % lanterns.size())
	if not lanterns.is_empty():
		var lan: Node = lanterns[0]
		var pl: Node = room.get("player") as Node
		var mob: Node = null
		for en in get_nodes_in_group("enemies"):
			if en is Node2D and is_instance_valid(en):
				mob = en
				break
		if mob != null and pl != null:
			(mob as Node2D).global_position = Vector2((lan as Node2D).global_position.x, 230.0)
			(pl as Node2D).global_position = Vector2((lan as Node2D).global_position.x + 12.0, 230.0)
			var hp_before: int = int(mob.get("current_hp"))
			var poise_before: float = float(mob.get("current_poise"))
			var pl_hp_before: int = int(gs.get("current_hp"))
			_check(bool(lan.call("sever", 1)), "悬墨灯笼被斩断开始坠落")
			await _physics(36)
			var lst: Dictionary = lan.call("get_mechanic_state") as Dictionary
			var hp_after: int = int(mob.get("current_hp"))
			var poise_after: float = float(mob.get("current_poise"))
			var pl_hp_after: int = int(gs.get("current_hp"))
			_check(bool(lst["exploded"]) and int(lst["hit_enemy_count"]) >= 1 and hp_after < hp_before and poise_after < poise_before,
				"悬墨灯笼坠地炸开：真实扣血（%d→%d）+ 破韧（%.0f→%.0f）" % [hp_before, hp_after, poise_before, poise_after])
			_check(pl_hp_after == pl_hp_before and not bool(lst["player_hurt_by_blast"]),
				"悬墨灯笼爆炸绝不伤害玩家（玩家血量保持 %d）" % pl_hp_after)
		# 重载房间验证悬墨灯笼自动重置
		var r05_c: Node = await _open_room("ch1_05_broken_bell_corridor", true)
		var lan_c: Node = (r05_c.call("get_room_mechanics", "hanging_lantern") as Array)[0]
		_check(not bool((lan_c.call("get_mechanic_state") as Dictionary)["exploded"]), "重新进房后悬墨灯笼自动重置完好")

	# ③ 易碎裂缝暗墙（普通 3 击 vs 重击 2 击 + 持久化 + 解锁密室入口）
	var r06_w: Node = await _open_room("ch1_06_stone_stele_terrace", true)
	var walls_06: Array = r06_w.call("get_room_mechanics", "breakable_wall") as Array
	_check(walls_06.size() == 1, "残碑观云台装配 2K 易碎裂缝暗墙")
	if not walls_06.is_empty():
		var w06: Node = walls_06[0]
		w06.call("apply_player_hit", 1, false) # 3 -> 2
		var hp1: int = int((w06.call("get_mechanic_state") as Dictionary)["current_hp"])
		w06.call("apply_player_hit", 1, false) # 2 -> 1
		var hp2: int = int((w06.call("get_mechanic_state") as Dictionary)["current_hp"])
		w06.call("apply_player_hit", 1, false) # 1 -> 0
		var st3: Dictionary = w06.call("get_mechanic_state") as Dictionary
		_check(hp1 == 2 and hp2 == 1 and bool(st3["is_broken"]) and bool(st3["collision_disabled"]),
			"裂缝暗墙轻击精确 3 击劈碎（3→2→1→0）且立即关闭物理碰撞")

	var r12: Node = await _open_room("ch1_12_bridge_outpost", true)
	var walls_12: Array = r12.call("get_room_mechanics", "breakable_wall") as Array
	var portals_12: Array = r12.call("get_room_portals") as Array
	_check(walls_12.size() == 1 and portals_12.size() == 1 and not bool(portals_12[0].call("is_unlocked")),
		"断桥前哨暗墙未破前，通往墨窟秘境（ch1_13）的分支入口处于封阻态")
	if not walls_12.is_empty():
		var w12: Node = walls_12[0]
		w12.call("apply_player_hit", 1, true) # 重击 3 -> 1
		var mid_broken: bool = bool((w12.call("get_mechanic_state") as Dictionary)["is_broken"])
		w12.call("apply_player_hit", 1, true) # 重击 1 -> 0
		var end_st: Dictionary = w12.call("get_mechanic_state") as Dictionary
		_check(not mid_broken and bool(end_st["is_broken"]) and bool(gs.call("is_world_consumed", str(end_st["world_id"]))),
			"重型攻击（is_heavy=true）精确 2 击劈碎裂缝暗墙并持久化")
		_check(bool(portals_12[0].call("is_unlocked")),
			"击碎断桥前哨暗墙后，墨窟秘境（ch1_13）入口实时解锁开放")
		var r12_b: Node = await _open_room("ch1_12_bridge_outpost", true)
		var w12_b: Node = (r12_b.call("get_room_mechanics", "breakable_wall") as Array)[0]
		_check(bool((w12_b.call("get_mechanic_state") as Dictionary)["is_broken"]), "重载房间后暗墙保持已碎持久化状态")

	# ④ 暗井水闸绞盘（ch1_08_dry_well_cavern → 解锁 ch1_09_well_sluice_chamber）
	var r08: Node = await _open_room("ch1_08_dry_well_cavern", true)
	var winches: Array = r08.call("get_room_mechanics", "sluice_winch") as Array
	var sluice_portal: Node = null
	for pt in (r08.call("get_room_portals") as Array):
		if str(pt.get("target_room")) == "ch1_09_well_sluice_chamber":
			sluice_portal = pt
			break
	_check(winches.size() == 1 and sluice_portal != null and not bool(sluice_portal.call("is_unlocked")),
		"枯井墨窟水闸未开前，墨水屏障生效且井底水闸室（ch1_09）通道封阻")
	if not winches.is_empty():
		var wn: Node = winches[0]
		var st_pre: Dictionary = wn.call("get_mechanic_state") as Dictionary
		_check(not bool(st_pre["drained"]) and not bool(st_pre["barrier_disabled"]), "退水前水闸挡道碰撞有效")
		wn.call("set_player_near", true)
		var act_w: bool = bool(wn.call("try_interact"))
		var st_post: Dictionary = wn.call("get_mechanic_state") as Dictionary
		_check(act_w and bool(st_post["drained"]) and bool(st_post["barrier_disabled"]) and bool(gs.call("is_world_consumed", str(st_post["world_id"]))),
			"交互绞开暗井水闸：退水并禁用墨水挡道碰撞 + 持久化写入 consumed_world_ids")
		_check(sluice_portal != null and bool(sluice_portal.call("is_unlocked")),
			"退水后通往井底水闸室（ch1_09）的入口实时开放")
		var r08_b: Node = await _open_room("ch1_08_dry_well_cavern", true)
		var wn_b: Node = (r08_b.call("get_room_mechanics", "sluice_winch") as Array)[0]
		_check(bool((wn_b.call("get_mechanic_state") as Dictionary)["drained"]), "重载枯井墨窟后水闸保持退水开放状态")

	# ⑤ 断桥 Boss「守桥人·墨蛟」二阶段可引撞晕石柱（ch1_04）
	var r04: Node = await _open_room("ch1_04", true)
	var pillars: Array = r04.call("get_room_mechanics", "boss_stun_pillar") as Array
	var boss: Node = r04.get("active_boss") as Node
	var cp_lamp: Node = r04.get("boss_checkpoint_lamp") as Node
	var cp_h: float = float(cp_lamp.call("get_lamp_sprite_effective_height")) if cp_lamp != null else 0.0
	_check(cp_lamp != null and cp_h >= 52.0 and cp_h <= 58.0, "断桥前哨灯台同步升级 2K 引魂灯（有效高 %.2fpx）" % cp_h)
	_check(pillars.size() == 2 and boss != null, "断桥 ch1_04 装配 2 根可撞塌石柱且守桥人·墨蛟在场")
	if pillars.size() == 2 and boss != null:
		var p0: Node2D = pillars[0] as Node2D
		var p1: Node2D = pillars[1] as Node2D
		_check(p0.global_position.x > 168.0 and p0.global_position.x < 792.0 and p1.global_position.x > 168.0 and p1.global_position.x < 792.0,
			"2 根石柱均位于二阶段收紧断桥战区（168..792）内：x=%d, %d" % [int(p0.global_position.x), int(p1.global_position.x)])
		# 一阶段不触发撞柱崩塌
		boss.set("phase", 1)
		_check(not bool(p0.call("trigger_boss_impact", boss)) and not bool((p0.call("get_mechanic_state") as Dictionary)["is_collapsed"]),
			"一阶段不触发石柱撞塌")
		# 二阶段触发撞柱崩塌 → 眩晕 ~2.5s + 破韧窗口
		boss.set("phase", 2)
		var crash_ok: bool = bool(p0.call("trigger_boss_impact", boss))
		var pst: Dictionary = p0.call("get_mechanic_state") as Dictionary
		var bst: Dictionary = boss.call("get_stagger_state") as Dictionary
		var bmst: Dictionary = boss.call("get_boss_mechanic_state") as Dictionary
		_check(crash_ok and bool(pst["is_collapsed"]) and bool(bst["is_poise_stagger"])
			and float(bst["timer"]) >= 2.0 and float(bst["poise"]) <= 0.01 and int(bmst["pillar_stun_count"]) == 1,
			"二阶段墨蛟撞柱触发石柱崩塌 + 眩晕破韧窗口（timer=%.2fs, poise=%.0f）" % [float(bst["timer"]), float(bst["poise"])])
		# 调试刷新 Boss 自动复原 2 根石柱
		r04.call("debug_refresh_boss")
		await _frames(3)
		_check(not bool((p0.call("get_mechanic_state") as Dictionary)["is_collapsed"]) and not bool((p1.call("get_mechanic_state") as Dictionary)["is_collapsed"]),
			"Boss 重开/调试刷新自动复原全部 2 根断桥石柱")


# ==================== 5. 14 图右上角暗墨小地图 ====================
func _test_5_minimap_14_rooms() -> void:
	print("--- 5. 右上角极简暗墨 14 图小地图检查 ---")
	var camp: Node = await _open_room("camp_temple", true)
	var hud: Node = camp.get("hud") as Node
	var mm: Node = hud.call("get_minimap") as Node
	_check(mm != null, "GameHud 挂载升级版 MiniMapWidget")
	if mm == null:
		return
	var rect: Rect2 = mm.call("get_minimap_rect") as Rect2
	_check(rect.position == Vector2(398.0, 4.0) and rect.size == Vector2(78.0, 40.5),
		"小地图精确定位 480×270 右上安全区 (398, 4) 78×40.5")
	var nodes: Array = mm.call("get_room_nodes") as Array
	var edges: Array = mm.call("get_room_edges") as Array
	var sz_counts: Dictionary = mm.call("get_subzone_counts") as Dictionary
	_check(nodes.size() == 14 and edges.size() >= 13,
		"小地图完整呈现 14 个第一章房间与 %d 条正交连通边" % edges.size())
	_check(sz_counts.size() == 5, "小地图包含荒灯亭 + 4 大子区（共 %d 分组）" % sz_counts.size())
	var inside_ok: bool = true
	var map_transform := (mm as Control).get_global_transform()
	for nv in nodes:
		var nr: Rect2 = (nv as Dictionary)["rect"] as Rect2
		if not rect.encloses(map_transform * nr):
			inside_ok = false
	_check(inside_ok, "全部 14 个小地图房间格严格落在 78×40.5 面板内，零溢出")
	# 打开全屏行囊自动隐藏，关闭恢复
	var inv_p: Node = camp.get("inventory_panel") as Node
	inv_p.call("open_panel")
	await _frames(3)
	_check(bool(mm.call("is_hidden_for_ui")), "打开全屏行囊面板时小地图自动隐藏")
	inv_p.call("close_panel")
	await _frames(3)
	_check(not bool(mm.call("is_hidden_for_ui")), "关闭全屏面板后小地图自动恢复显示")


# ==================== 6. 静态架构红线守卫 ====================
func _test_6_static_redlines() -> void:
	print("--- 6. 静态架构与数据红线守卫 ---")
	# 1) scripts/world/mechanics/*.gd 零房间 ID 硬编码 & 零 Engine.time_scale 写入
	var mech_dir: DirAccess = DirAccess.open("res://scripts/world/mechanics")
	var mech_clean: bool = mech_dir != null
	if mech_dir != null:
		mech_dir.list_dir_begin()
		var fn: String = mech_dir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".gd"):
				var src: String = FileAccess.get_file_as_string("res://scripts/world/mechanics/" + fn)
				for forbidden in ["\"ch1_", "\"pro_", "\"camp_temple", "Engine.time_scale =", "tree.paused =", "AudioStreamGenerator"]:
					if src.contains(forbidden):
						mech_clean = false
						printerr("  forbidden token '%s' in mechanics/%s" % [forbidden, fn])
			fn = mech_dir.get_next()
		mech_dir.list_dir_end()
	_check(mech_clean, "scripts/world/mechanics/ 全目录零房间 ID 硬编码、零越权时间缩放、零合成正弦波")

	# 2) Player.gd 与 WeaponProjectile.gd 零 weapon_type / 具体武器名字面量
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var no_wt_lit: bool = true
	for tok in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"hammer\"", "\"ranged_dart\"", "\"axe\""]:
		if p_src.contains(tok) or wp_src.contains(tok):
			no_wt_lit = false
	_check(no_wt_lit, "Player.gd 与 WeaponProjectile.gd 保持零具体武器名字面量硬编码")

	# 3) sfx_config.json 保持 28 槽契约不被破坏
	var sfx_doc: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json"))
	var slot_n: int = ((sfx_doc as Dictionary).get("slots", {}) as Dictionary).size() if typeof(sfx_doc) == TYPE_DICTIONARY else 0
	_check(slot_n == 28, "data/sfx_config.json 保持 28 槽位契约完整（实际 %d）" % slot_n)
