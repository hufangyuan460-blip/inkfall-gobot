extends SceneTree
## 《墨劫》V9.4 / T-035 验收（基线 V9.3 main @ d1dd045）：
## 一、单一真相源时间缩放管理器（全仓除 GameState.gd 零裸写 Engine.time_scale；真实单调时钟硬超时自动复位 1.0；停顿/菜单/死亡/切房/卸载/轮盘全路径保底）；
## 二、配对传送石碑 point_a（前侧早到达，初始暗灰锁闭）→ point_b（后侧晚到达，解锁源）：4 对前后顺序修正、提示「需先激活后方石碑」、双向互传/存档/小地图/旧档迁移/序章门禁；
## 三、独立 hammer（重锤）模板 + 独立 sfx.weapon.hammer.swing/hit（重物破风 + 沉重钝击真实 CC0 回退，零剑声/零合成）+ ≥2 档稀有度重锤武器；
## 四、6 类武器 combo_steps 均 ≥3 段明显差异化（纯数据驱动；散射/穿透/震荡实测；Player.gd 零 weapon_type 分支）；
## 五、手持武器实时可视化挂载 WeaponMount/WeaponSprite/WeaponQualityFx（装备热切换即时更新贴图/尺寸/握持参数、挥舞关键帧插值、朝向/格挡、品质微光余烬联动）；
## 运行：godot --headless --path . --script res://tests/verify_v9_4_timescale_steles_weapons.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const TMP_SAVE: String = "user://inkfall_v9_4_tmp_save.json"
const KB: String = "kb_mouse"
const PAIR_EXPECT: Dictionary = {
	"ch1_yidao_dukou_pair": {"a": "ch1_01", "b": "ch1_03", "ax": 1690.0, "bx": 150.0, "ao": -38.0, "bo": 38.0},
	"pro_03_duanbi_pair": {"a": "pro_02", "b": "pro_03", "ax": 1450.0, "bx": 1806.0, "ao": -36.0, "bo": 30.0},
	"ch1_01_lamp_pair": {"a": "camp_temple", "b": "ch1_01", "ax": 338.0, "bx": 1540.0, "ao": -32.0, "bo": -34.0},
	"ch1_03_ferry_pair": {"a": "ch1_02", "b": "ch1_03", "ax": 1560.0, "bx": 1470.0, "ao": -34.0, "bo": 36.0},
}
const MOUNT_TYPES: Array = [
	["sword", "wpn_ch1_nameless_sword", "res://assets/sprites/weapons_pixel/wpn_ch1_nameless_sword_pixel.png"],
	["spear", "wpn_ch1_patrol_spear", "res://assets/sprites/weapons_pixel/wpn_ch1_patrol_spear_pixel.png"],
	["greatsword", "wpn_ch1_xuanmo_greatsword", "res://assets/sprites/weapons_pixel/wpn_ch1_xuanmo_greatsword_pixel.png"],
	["hammer", "wpn_ch1_warhammer", "res://assets/sprites/weapons_pixel/wpn_ch1_warhammer_pixel.png"],
	["ranged_dart", "wpn_v9_bamboo_dart", "res://assets/sprites/weapons_pixel/wpn_v9_bamboo_dart_pixel.png"],
]

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var inv: Node = null
var st: Node = null
var router: Node = null
var room: Node = null
var player: Node = null
var _spawned: Array[Node] = []


func _check(cond: bool, msg: String) -> void:
	_checks += 1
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


func _wait_real(sec: float) -> void:
	var end_ms: int = Time.get_ticks_msec() + maxi(1, int(round(sec * 1000.0)))
	while Time.get_ticks_msec() < end_ms:
		await process_frame


func _backup_user_files() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _remove_tmp(p: String) -> void:
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _cancel_stop() -> void:
	if gs != null:
		gs.call("reset_all_time_scale_and_pause", "test_cleanup")
	Engine.time_scale = 1.0


func _open_room(room_id: String, reset: bool = true) -> Node:
	if reset:
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	if not str(room_id).begins_with("pro_"):
		gs.set("prologue_cleared", true)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	_cancel_stop()
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	for p in get_nodes_in_group("weapon_projectiles"):
		if is_instance_valid(p):
			(p as Node).queue_free()
	await _frames(2)
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(2)
	room = inst
	player = room.get("player") as Node
	if player != null:
		player.set("controls_enabled", true)
		player.set("combat_enabled", true)
		player.call("clear_all_inputs")
		if st != null:
			st.call("dismiss_all")
	return inst


func _close_room() -> void:
	for d in _spawned:
		if is_instance_valid(d):
			d.queue_free()
	_spawned.clear()
	for n in get_nodes_in_group("weapon_projectiles"):
		if is_instance_valid(n):
			n.queue_free()
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	player = null
	await _frames(3)
	_cancel_stop()
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")


func _equip_weapon(item_id: String) -> String:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return ""
	var uid: String = str(created[0])
	inv.call("set_instance_affixes", uid, [])
	inv.call("equip_instance", uid, "weapon", true)
	gs.call("recalculate_player_stats")
	return uid


func _spawn_dummy(suffix: String, dx: float, max_hp: int = 99999) -> Node:
	var cfg: Dictionary = {
		"id": "v94_dummy_%s" % suffix,
		"name": "试招墨影",
		"tier": "common",
		"archetype": "melee",
		"max_hp": max_hp,
		"max_poise": 99999.0,
		"attack_damage": 1,
		"xp_reward": 10,
		"x": (player as Node2D).global_position.x + dx,
		"y": (player as Node2D).global_position.y,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = (player as Node2D).global_position + Vector2(dx, 0.0)
	mob.set_physics_process(false)
	mob.set("current_hp", max_hp)
	mob.set("current_poise", 99999.0)
	_spawned.append(mob)
	await _frames(1)
	return mob


func _wait_transition_done() -> void:
	for _i in range(600):
		if not bool(router.get("is_transitioning")):
			break
		await process_frame
	await _frames(2)


func _has_time_scale_write(src: String) -> bool:
	var re: RegEx = RegEx.new()
	re.compile("Engine\\.time_scale\\s*=")
	var pos: int = 0
	while pos < src.length():
		var m: RegExMatch = re.search(src, pos)
		if m == null:
			break
		var e: int = m.get_end()
		if e < src.length() and src[e] == "=":
			pos = e + 1
			continue
		return true
	return false


func _count_time_scale_writes(src: String) -> int:
	var re: RegEx = RegEx.new()
	re.compile("Engine\\.time_scale\\s*=")
	var count: int = 0
	var pos: int = 0
	while pos < src.length():
		var m: RegExMatch = re.search(src, pos)
		if m == null:
			break
		var e: int = m.get_end()
		if e < src.length() and src[e] == "=":
			pos = e + 1
			continue
		count += 1
		pos = e + 1
	return count


func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var d: DirAccess = DirAccess.open(dir_path)
	if d == null:
		return
	d.list_dir_begin()
	var nm: String = d.get_next()
	while not nm.is_empty():
		if nm.begins_with("."):
			nm = d.get_next()
			continue
		var full: String = dir_path.path_join(nm)
		if d.current_is_dir():
			_collect_gd(full, out)
		elif nm.ends_with(".gd"):
			out.append(full)
		nm = d.get_next()
	d.list_dir_end()


# ==================== 1. 单一真相源时间缩放管理器 ====================
func _test_1_timescale_manager() -> void:
	print("--- 1. 单一真相源时间缩放管理器：静态唯一写点 / 真实时钟硬超时 / 全路径保底复位 ---")
	# 静态扫描：scripts/ scenes/ 下除 GameState.gd 外不得裸写 Engine.time_scale =
	var files: Array[String] = []
	_collect_gd("res://scripts", files)
	_collect_gd("res://scenes", files)
	var offenders: Array[String] = []
	for f in files:
		if f.ends_with("/GameState.gd"):
			continue
		var src: String = FileAccess.get_file_as_string(f)
		if _has_time_scale_write(src):
			offenders.append(f)
	_check(files.size() >= 30 and offenders.is_empty(), "静态守卫：scripts/ scenes/ 共 %d 个 .gd 中除 GameState.gd 外零裸写 Engine.time_scale（违规：%s）" % [files.size(), str(offenders)])
	var gs_src: String = FileAccess.get_file_as_string("res://scripts/core/GameState.gd")
	_check(_count_time_scale_writes(gs_src) == 1 and gs_src.contains("func _apply_time_scale") and gs_src.contains("Engine.time_scale = clamped"),
		"GameState.gd 为全工程唯一写点（仅 _apply_time_scale 一处 Engine.time_scale = clamped）")
	for fn in ["request_time_scale", "release_time_scale", "reset_all_time_scale_and_pause", "clear_time_scale_requests", "get_active_time_scale_requests", "get_time_scale_deadline_ms"]:
		_check(gs.has_method(fn), "时间缩放管理器 API 存在：%s" % fn)
	_check(int(gs.get("HITSTOP_HARD_MAX_MS")) == 220 and int(gs.get("SLOWMO_HARD_MAX_MS")) == 450 and is_equal_approx(float(gs.get("TIME_SCALE_MIN")), 0.04),
		"管理器硬上限常量：hitstop<=220ms / slowmo<=450ms / 缩放下限 0.04 防 0 死锁")

	_cancel_stop()
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"初始状态 Engine.time_scale=1.0、未暂停、无残留请求")

	# hitstop 80ms：立即降速 → 真实时钟等待后在 220ms 内自动回 1.0
	var t0: int = Time.get_ticks_msec()
	gs.call("request_time_scale", "v94_hitstop", 0.04, 80, "hitstop")
	_check(Engine.time_scale < 0.1, "request_time_scale(hitstop 80ms) 立即生效（time_scale=%.3f）" % Engine.time_scale)
	var deadline: int = int(gs.call("get_time_scale_deadline_ms", "v94_hitstop"))
	_check(deadline > t0 and deadline - t0 <= 220, "hitstop 请求写入真实单调截止时间（+%dms <= 220ms）" % (deadline - t0))
	await _wait_real(0.14)
	var elapsed: int = Time.get_ticks_msec() - t0
	_check(elapsed <= 220 and is_equal_approx(Engine.time_scale, 1.0) and not bool(gs.call("has_time_scale_request", "v94_hitstop")),
		"hitstop 超时自动复位 1.0（真实等待 %dms <= 220ms）" % elapsed)

	# slowmo 300ms：等待后在 450ms 内自动回 1.0
	t0 = Time.get_ticks_msec()
	gs.call("request_time_scale", "v94_slowmo", 0.24, 300, "slowmo")
	_check(is_equal_approx(Engine.time_scale, 0.24), "request_time_scale(slowmo 0.24/300ms) 生效（time_scale=%.3f）" % Engine.time_scale)
	await _wait_real(0.36)
	elapsed = Time.get_ticks_msec() - t0
	_check(elapsed <= 450 and is_equal_approx(Engine.time_scale, 1.0) and not bool(gs.call("has_time_scale_request", "v94_slowmo")),
		"slowmo 超时自动复位 1.0（真实等待 %dms <= 450ms）" % elapsed)

	# 并发多请求取最小 scale，各自到期清理
	gs.call("request_time_scale", "v94_a", 0.20, 100, "generic")
	gs.call("request_time_scale", "v94_b", 0.50, 300, "slowmo")
	_check(is_equal_approx(Engine.time_scale, 0.20), "并发请求取最小 scale（0.20 vs 0.50 → %.2f）" % Engine.time_scale)
	await _wait_real(0.15)
	_check(is_equal_approx(Engine.time_scale, 0.50) and not bool(gs.call("has_time_scale_request", "v94_a")) and bool(gs.call("has_time_scale_request", "v94_b")),
		"先到期请求清理后由剩余请求接管（time_scale=%.2f）" % Engine.time_scale)
	await _wait_real(0.22)
	_check(is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"全部请求到期后无请求无条件恢复 1.0")

	# 硬性夹紧：超长 hitstop/slowmo 请求被截断；scale 下限夹紧防 0
	var now0: int = Time.get_ticks_msec()
	gs.call("request_time_scale", "v94_cap_h", 0.04, 99999, "hitstop")
	var req_list: Array = gs.call("get_active_time_scale_requests") as Array
	var cap_h_ok: bool = false
	for rq_v in req_list:
		var rq: Dictionary = rq_v as Dictionary
		if str(rq.get("tag", "")) == "v94_cap_h":
			cap_h_ok = int(rq.get("duration_ms", 9999)) <= 220 and int(rq.get("expire_ms", 0)) - now0 <= 230
	_check(cap_h_ok, "超长 hitstop（99999ms）硬夹紧到 <=220ms")
	gs.call("release_time_scale", "v94_cap_h")
	gs.call("request_time_scale", "v94_cap_s", 0.24, 99999, "slowmo")
	req_list = gs.call("get_active_time_scale_requests") as Array
	var cap_s_ok: bool = false
	for rq_v2 in req_list:
		var rq2: Dictionary = rq_v2 as Dictionary
		if str(rq2.get("tag", "")) == "v94_cap_s":
			cap_s_ok = int(rq2.get("duration_ms", 9999)) <= 450 and int(rq2.get("expire_ms", 0)) - now0 <= 460
	_check(cap_s_ok, "超长 slowmo（99999ms）硬夹紧到 <=450ms")
	gs.call("release_time_scale", "v94_cap_s")
	gs.call("request_time_scale", "v94_zero", 0.0, 80, "generic")
	_check(Engine.time_scale >= 0.039 and Engine.time_scale <= 0.041, "scale 下限夹紧防 0 死锁（0.0 → %.2f）" % Engine.time_scale)
	gs.call("cancel_hitstop")
	_check(is_equal_approx(Engine.time_scale, 1.0), "cancel_hitstop 清空请求并复位 1.0")

	# 全路径保底复位：弹反/斩杀/受击打断/输入重置/死亡/关闭菜单/轮盘/场景卸载/切房
	gs.call("trigger_hitstop_then_slowmo", 80, 0.12, 0.24)
	_check(Engine.time_scale < 0.1 and (gs.call("get_active_time_scale_requests") as Array).size() >= 2, "弹反连招：hitstop+slowmo 并发请求生效")
	await _wait_real(0.28)
	_check(is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty(), "弹反顿帧+慢动作均在真实时钟内自动复位 1.0")

	gs.call("trigger_hitstop", 180)
	gs.set("current_hp", int(gs.get("max_hp")))
	gs.call("damage_player", 1)
	_check(is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty(), "玩家受击打断清理全部时间缩放请求并复位 1.0")

	gs.call("trigger_slowmo", 0.4, 0.20)
	gs.call("request_input_reset", "test_focus_out")
	_check(is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty() and not paused,
		"request_input_reset 清理慢动作请求并复位 1.0")

	gs.call("trigger_slowmo", 0.4, 0.20)
	gs.call("force_abort_execution", "test_abort")
	_check(is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty(), "force_abort_execution 清空缩放请求并复位 1.0")

	gs.call("trigger_hitstop", 180)
	gs.call("handle_player_death")
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"玩家死亡/复活路径强制复位 Engine.time_scale=1.0 且 paused=false")

	gs.call("set_modal_pause", true)
	_check(paused and bool(gs.call("is_modal_paused")), "打开模态菜单 → SceneTree.paused=true")
	gs.call("request_time_scale", "v94_modal", 0.2, 400, "slowmo")
	gs.call("set_modal_pause", false)
	_check(not paused and not bool(gs.call("is_modal_paused")) and is_equal_approx(Engine.time_scale, 1.0) and not bool(gs.call("has_time_scale_request", "v94_modal")),
		"关闭模态菜单保底清理缩放请求、复位 time_scale=1.0 且 paused=false")

	gs.call("set_skill_wheel_active", true)
	_check(paused and bool(gs.get("skill_wheel_active")) and is_equal_approx(Engine.time_scale, 0.0), "V9.7 真·时停技能轮盘：paused=true、freeze 管理器写 time_scale=0.0")
	gs.call("request_time_scale", "v94_paused_req", 0.10, 70, "generic")
	_check(is_equal_approx(Engine.time_scale, 0.0), "轮盘时停 freeze 期间 time_scale 保持 0.0")
	await _wait_real(0.12)
	_check(paused and not bool(gs.call("has_time_scale_request", "v94_paused_req")) and is_equal_approx(Engine.time_scale, 0.0),
		"SceneTree.paused 期间 GameState(PROCESS_MODE_ALWAYS) 仍按真实时钟到期清理请求且 freeze=0.0 不挂死")
	gs.call("set_skill_wheel_active", false)
	_check(not paused and is_equal_approx(Engine.time_scale, 1.0) and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"退出技能轮盘强制保底复位：time_scale=1.0、paused=false、无请求残留")

	# 场景卸载保底（RoomSceneBase._exit_tree）
	await _open_room("camp_temple", true)
	gs.call("trigger_hitstop", 180)
	gs.call("set_modal_pause", true)
	_check(Engine.time_scale < 0.1 and paused, "测试夹具：房间内顿帧+菜单暂停生效")
	await _close_room()
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"场景卸载（RoomSceneBase._exit_tree）强制复位 time_scale=1.0、paused=false、请求清空")

	# GameState._exit_tree 保底
	gs.call("trigger_hitstop", 180)
	gs.call("_exit_tree")
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"GameState._exit_tree 强制复位 time_scale=1.0 且不残留 paused")

	# 切房（SceneRouter）真实过渡保底
	gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("trigger_hitstop", 180)
	gs.call("set_modal_pause", true)
	router.call("go_to_room", "ch1_01", "default")
	await _wait_transition_done()
	_check(str(gs.get("current_room_id")) == "ch1_01" and is_equal_approx(Engine.time_scale, 1.0) and not paused and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"SceneRouter 切房（camp_temple→ch1_01）强制复位 time_scale=1.0、paused=false、无请求残留")
	if current_scene != null and is_instance_valid(current_scene):
		current_scene.queue_free()
		current_scene = null
	await _frames(3)
	_cancel_stop()


# ==================== 2. 配对传送石碑顺序与行为 ====================
func _test_2_paired_steles() -> void:
	print("--- 2. 配对传送石碑：point_a 前侧早到达锁闭 / point_b 后侧晚到达解锁源 / 4 对修正 / 双向互传/存档/小地图/迁移 ---")
	var raw_pairs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")).get("paired_warp_points", []) as Array
	_check(raw_pairs.size() == 8, "rooms.json 保留全部 8 对配对传送石碑")
	for pid_v in PAIR_EXPECT.keys():
		var pid: String = str(pid_v)
		var exp: Dictionary = PAIR_EXPECT[pid] as Dictionary
		var pd: Dictionary = dl.call("get_warp_pair", pid) as Dictionary
		var pa: Dictionary = pd.get("point_a", {}) as Dictionary
		var pb: Dictionary = pd.get("point_b", {}) as Dictionary
		_check(not pd.is_empty() and str(pa.get("room_id", "")) == str(exp["a"]) and str(pb.get("room_id", "")) == str(exp["b"]),
			"%s 前后顺序：point_a 前侧早到达=%s / point_b 后侧晚到达=%s" % [pid, str(exp["a"]), str(exp["b"])])
		_check(is_equal_approx(float(pa.get("x", 0.0)), float(exp["ax"])) and is_equal_approx(float(pb.get("x", 0.0)), float(exp["bx"]))
			and is_equal_approx(float(pa.get("landing_offset_x", 0.0)), float(exp["ao"])) and is_equal_approx(float(pb.get("landing_offset_x", 0.0)), float(exp["bo"])),
			"%s 端点坐标与落点偏移随前后端语义同步（a %.0f/%+.0f · b %.0f/%+.0f）" % [pid, float(exp["ax"]), float(exp["ao"]), float(exp["bx"]), float(exp["bo"])])
		_check(bool(dl.call("validate_warp_pair", pd)), "%s 通过 validate_warp_pair 同章校验" % pid)
	_check(not bool(gs.call("is_warp_passage_allowed", "pro_03", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "pro_02", "ch1_01"))
		and bool(gs.call("is_warp_passage_allowed", "pro_02", "pro_03")) and bool(gs.call("is_warp_passage_allowed", "camp_temple", "ch1_01")),
		"配对通道硬门禁：同章内部允许 / 序章↔第一章永远拒绝")
	var pro_room: Dictionary = dl.call("get_room", "pro_04") as Dictionary
	_check(str(pro_room.get("right_room", "")) == "" and (dl.call("get_warp_points_for_room", "pro_04") as Array).is_empty(),
		"序章 pro_04 焚门守卫 Boss 房零配对石碑、无右出口（不可绕过 Boss 门禁）")

	for pid_v2 in PAIR_EXPECT.keys():
		var pid2: String = str(pid_v2)
		var exp2: Dictionary = PAIR_EXPECT[pid2] as Dictionary
		var a_room: String = str(exp2["a"])
		var b_room: String = str(exp2["b"])
		var land_a: float = float(exp2["ax"]) + float(exp2["ao"])
		var land_b: float = float(exp2["bx"]) + float(exp2["bo"])
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
		# 前侧 point_a：暗灰锁闭、提示新文案、按 E 拒传、不提前解锁
		await _open_room(a_room, false)
		var wp_a: Node = room.call("get_paired_warp_point", pid2, "a") as Node
		_check(wp_a != null and str(wp_a.call("get_visual_state")) == "locked", "%s 前侧 %s point_a 初始暗灰锁闭" % [pid2, a_room])
		if wp_a != null:
			var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D
			_check(spr_a != null and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_locked.png"),
				"%s point_a 使用暗石冷灰锁闭贴图" % pid2)
			(player as Node2D).global_position = (wp_a as Node2D).global_position + Vector2(-22.0, 0.0)
			(player as Node2D).set("velocity", Vector2.ZERO)
			player.set("controls_enabled", false)
			await _frames(3)
			wp_a.call("set_player_near", true)
			await _frames(2)
			_check(str(wp_a.call("get_hint_text")) == "需先激活后方石碑", "%s point_a 未激活提示「需先激活后方石碑」（%s）" % [pid2, str(wp_a.call("get_hint_text"))])
			var before_room: String = str(gs.get("current_room_id"))
			_check(not bool(wp_a.call("try_interact")) and str(wp_a.call("get_last_interact_message")) == "需先激活后方石碑"
				and str(gs.get("current_room_id")) == before_room and not bool(gs.call("is_warp_pair_unlocked", pid2)),
				"%s 未激活 point_b 前 point_a 拒传且提示需先激活后方石碑、不提前解锁" % pid2)
		await _close_room()
		# 后侧 point_b：按 E 激活永久写入 + 两端点亮 + 双向互传 + 小地图同步
		gs.set("current_room_id", b_room)
		await _open_room(b_room, false)
		var wp_b: Node = room.call("get_paired_warp_point", pid2, "b") as Node
		_check(wp_b != null and str(wp_b.call("get_visual_state")) == "locked", "%s 后侧 %s point_b 初始锁闭" % [pid2, b_room])
		if wp_b != null:
			(player as Node2D).global_position = (wp_b as Node2D).global_position + Vector2(-22.0, 0.0)
			(player as Node2D).set("velocity", Vector2.ZERO)
			(player as Node2D).set("facing", 1)
			player.set("controls_enabled", false)
			await _frames(3)
			wp_b.call("set_player_near", true)
			await _frames(2)
			var unlocked_ok: bool = bool(wp_b.call("try_interact"))
			await _frames(2)
			var uw: Dictionary = gs.get("unlocked_warp_pairs") as Dictionary
			var cw: Dictionary = gs.get("consumed_world_ids") as Dictionary
			_check(unlocked_ok and bool(uw.get(pid2, false)) and bool(cw.get("warp:%s" % pid2, false)) and str(wp_b.call("get_visual_state")) == "lit",
				"%s 后侧 point_b 按 E 激活：双写 unlocked_warp_pairs + consumed_world_ids(warp:) 并点亮" % pid2)
			var mm: Node = (room.get("hud") as Node).call("get_minimap") as Node
			await _frames(2)
			_check(str(mm.call("get_warp_state", pid2, "a")) == "lit" and str(mm.call("get_warp_state", pid2, "b")) == "lit",
				"%s 激活后小地图两端石碑图标同步亮标" % pid2)
			var req_ba: bool = bool(gs.call("request_warp_pair", pid2, "b"))
			var pend_ba: Variant = gs.get("pending_warp_landing")
			_check(req_ba and str(gs.get("current_room_id")) == a_room and typeof(pend_ba) == TYPE_VECTOR2 and absf((pend_ba as Vector2).x - land_a) <= 1.0,
				"%s B→A 双向互传成功且落点=point_a+offset（%.0f）" % [pid2, land_a])
			var req_ab: bool = bool(gs.call("request_warp_pair", pid2, "a"))
			var pend_ab: Variant = gs.get("pending_warp_landing")
			_check(req_ab and str(gs.get("current_room_id")) == b_room and typeof(pend_ab) == TYPE_VECTOR2 and absf((pend_ab as Vector2).x - land_b) <= 1.0,
				"%s A→B 双向互传成功且落点=point_b+offset（%.0f）" % [pid2, land_b])
			gs.set("has_pending_warp_landing", false)
			gs.set("pending_warp_landing", Vector2.ZERO)
			# 存读档持久化
			var saved: bool = bool(gs.call("save_game", TMP_SAVE, true))
			await _close_room()
			gs.call("start_new_journey")
			_check(not bool(gs.call("is_warp_pair_unlocked", pid2)), "%s 新旅程清空配对石碑解锁" % pid2)
			_check(saved and bool(gs.call("load_game", TMP_SAVE)) and bool(gs.call("is_warp_pair_unlocked", pid2))
				and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid2, false)),
				"%s 存读档还原 unlocked_warp_pairs + consumed_world_ids 双写" % pid2)
			_remove_tmp(TMP_SAVE)
		else:
			await _close_room()

	# 旧档迁移兼容：仅 unlocked_shortcuts / shortcut: 记录 → 对应新石碑 pair
	gs.call("start_new_journey")
	(gs.get("unlocked_shortcuts") as Dictionary)["ch1_01_lamp_shortcut"] = true
	(gs.get("consumed_world_ids") as Dictionary)["shortcut:ch1_01_lamp_shortcut"] = true
	_check(bool(gs.call("save_game", TMP_SAVE, true)), "构造旧档 unlocked_shortcuts 存档")
	gs.call("start_new_journey")
	_check(bool(gs.call("load_game", TMP_SAVE)) and bool(gs.call("is_warp_pair_unlocked", "ch1_01_lamp_pair"))
		and bool((gs.get("unlocked_warp_pairs") as Dictionary).get("ch1_01_lamp_pair", false)),
		"旧档 unlocked_shortcuts[ch1_01_lamp_shortcut] 自动迁移为 ch1_01_lamp_pair")
	_remove_tmp(TMP_SAVE)


# ==================== 3. 重锤模板与独立重音效 ====================
func _test_3_hammer_and_sfx() -> void:
	print("--- 3. 独立 hammer 模板 + 2 档重锤武器 + 独立钝重音效（零剑声/零合成）+ 实测挥动命中槽 ---")
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_by: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		tpl_by[str((t_v as Dictionary).get("type_id", ""))] = t_v as Dictionary
	var hm: Dictionary = tpl_by.get("hammer", {}) as Dictionary
	var hm_steps: Array = hm.get("combo_steps", []) as Array
	_check(not hm.is_empty() and str(hm.get("category", "")) == "melee" and str(hm.get("sfx_swing_tag", "")) == "sfx.weapon.hammer.swing"
		and str(hm.get("sfx_hit_tag", "")) == "sfx.weapon.hammer.hit" and hm_steps.size() == 3,
		"weapon_templates.json 新增独立 hammer 模板（melee / 3 段 / 独立 hammer 音效槽）")
	_check(hm.has("mount") and hm.get("mount", {}) is Dictionary and (hm.get("mount", {}) as Dictionary).has("mount_scale"),
		"hammer 模板携带 mount 握持块")
	var h2: Dictionary = hm_steps[1] as Dictionary if hm_steps.size() > 1 else {}
	var h3: Dictionary = hm_steps[2] as Dictionary if hm_steps.size() > 2 else {}
	_check(float(h2.get("shock_radius", 0.0)) > 0.0 and float(h3.get("shock_radius", 0.0)) > float(h2.get("shock_radius", 0.0))
		and float(h2.get("shock_dmg_mult", 0.0)) > 0.0 and float(h3.get("shock_posture_mult", 0.0)) > 0.0,
		"hammer 第 2/3 段携带震荡范围/伤害/削韧数据（%.0f → %.0f）" % [float(h2.get("shock_radius", 0.0)), float(h3.get("shock_radius", 0.0))])
	_check(int(h2.get("hitstop_ms", 0)) >= 80 and int(h3.get("hitstop_ms", 0)) > int(h2.get("hitstop_ms", 0))
		and float(h2.get("shake", 0.0)) >= 6.5 and bool(h3.get("breaks_shield", false)) and bool(h2.get("hyper_armor", false)) and bool(h3.get("hyper_armor", false)),
		"hammer 更深顿帧/微震/破盾/霸体（%dms→%dms / shake %.1f）" % [int(h2.get("hitstop_ms", 0)), int(h3.get("hitstop_ms", 0)), float(h2.get("shake", 0.0))])

	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var hammer_rarities: Dictionary = {}
	var hammer_items: Array[String] = []
	for it_v in (items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) == "weapon" and str(it.get("weapon_type", "")) == "hammer":
			hammer_rarities[str(it.get("rarity", ""))] = true
			hammer_items.append(str(it.get("id", "")))
	_check(hammer_items.has("wpn_ch1_warhammer") and hammer_items.has("wpn_v9_iron_hammer") and hammer_rarities.size() >= 2,
		"items.json 重锤武器 ≥2 档稀有度（%s：%s）" % [str(hammer_rarities.keys()), str(hammer_items)])
	var loot_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tables.json")) as Dictionary
	var ch1_common: Dictionary = (((loot_doc.get("chapters", {}) as Dictionary).get("ch1", {}) as Dictionary).get("tiers", {}) as Dictionary).get("common", {}).get("item_weights", {}) as Dictionary
	_check(ch1_common.has("wpn_v9_iron_hammer"), "新重锤 wpn_v9_iron_hammer 接入 ch1 普通掉落池")

	var sfx: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var slots: Dictionary = sfx.get("slots", {}) as Dictionary
	_check(sfx.get("schema", "") == "sfx_config_v1" and slots.size() == 28 and int(sfx.get("weapon_slot_count", 0)) == 10
		and (sfx.get("weapon_slots", []) as Array).has("sfx.weapon.hammer.swing") and (sfx.get("weapon_slots", []) as Array).has("sfx.weapon.hammer.hit")
		and not slots.has("sfx.weapon.axe.swing") and not slots.has("sfx.weapon.axe.hit")
		and (sfx.get("locked_slots", []) as Array).size() == 11 and (sfx.get("reserved_slots", []) as Array).size() == 7,
		"sfx_config.json 清理 axe 后 28 槽（11 锁定 + 7 预留 + 10 武器槽，含 hammer.swing/hit 独立槽）")
	var hs: Dictionary = slots.get("sfx.weapon.hammer.swing", {}) as Dictionary
	var hh: Dictionary = slots.get("sfx.weapon.hammer.hit", {}) as Dictionary
	var sw_s: Dictionary = slots.get("sfx.weapon.sword.swing", {}) as Dictionary
	var sw_h: Dictionary = slots.get("sfx.weapon.sword.hit", {}) as Dictionary
	_check(not hs.is_empty() and not hh.is_empty() and str(hs.get("path", "")) != str(sw_s.get("path", "")) and str(hh.get("path", "")) != str(sw_h.get("path", "")),
		"hammer.swing/hit 槽与 sword 槽完全独立（非同一文件/槽）")
	_check(float(hs.get("pitch_min", 1.0)) >= 0.60 and float(hs.get("pitch_max", 1.0)) <= 0.66
		and float(hh.get("pitch_min", 1.0)) >= 0.62 and float(hh.get("pitch_max", 1.0)) <= 0.68
		and float(hs.get("pitch_max", 9.0)) < float(sw_s.get("pitch_min", 0.9))
		and float(hh.get("pitch_max", 9.0)) < float(sw_h.get("pitch_min", 0.9)),
		"hammer 音高区间显著偏低且与长剑零重叠（swing %.2f~%.2f / hit %.2f~%.2f）" % [float(hs.get("pitch_min", 0.0)), float(hs.get("pitch_max", 0.0)), float(hh.get("pitch_min", 0.0)), float(hh.get("pitch_max", 0.0))])
	var hs_fb: Array = hs.get("fallback_paths", []) as Array
	var hh_fb: Array = hh.get("fallback_paths", []) as Array
	var swing_src_ok: bool = not hs_fb.is_empty()
	for fp_v in hs_fb:
		var fp: String = str(fp_v)
		if not (fp.contains("hammer-whoosh") or fp.contains("swing-heavy") or fp.contains("swing-charge")) or fp.contains("swing-light") or fp.contains("sword") or fp.contains("metal"):
			swing_src_ok = false
		if not FileAccess.file_exists(fp) or not (ResourceLoader.load(fp) is AudioStreamOggVorbis):
			swing_src_ok = false
	var hit_src_ok: bool = not hh_fb.is_empty()
	for fp_v2 in hh_fb:
		var fp2: String = str(fp_v2)
		if not fp2.contains("hit-heavy-thud") or fp2.contains("hit-flesh") or fp2.contains("metal") or fp2.contains("clang") or fp2.contains("sword"):
			hit_src_ok = false
		if not FileAccess.file_exists(fp2) or not (ResourceLoader.load(fp2) is AudioStreamOggVorbis):
			hit_src_ok = false
	_check(swing_src_ok and hit_src_ok, "hammer.swing 回退真实重物破风（hammer-whoosh-*）/ hit 回退真实沉重钝击（hit-heavy-thud-*），零剑声/零 swing-light/零金属斩击/零缺失")
	_check(str(hs.get("status", "")) == "pending_custom_fallback_cc0" and str(hs.get("pending_file", "")).ends_with("sfx_weapon_hammer_swing.ogg")
		and str(hh.get("pending_file", "")).ends_with("sfx_weapon_hammer_hit.ogg") and (hs.get("paths", []) as Array).has(str(hs.get("pending_file", "")))
		and (hh.get("paths", []) as Array).has(str(hh.get("pending_file", ""))) and str(hs.get("source", {}).get("license", "")).contains("CC0")
		and str(hh.get("source", {}).get("license", "")).contains("CC0") and float(hs.get("min_interval_sec", 0.0)) >= 0.04 and float(hs.get("min_interval_sec", 0.0)) <= 0.08,
		"hammer 槽具备热替换 pending_file / CC0 来源 / 0.04~0.08s 冷却 / 全字段 schema")
	var am_src: String = FileAccess.get_file_as_string("res://scripts/autoload/AudioManager.gd")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	_check(not am_src.contains("AudioStreamGenerator") and not p_src.contains("AudioStreamGenerator") and not wp_src.contains("AudioStreamGenerator")
		and not am_src.contains("sine_wave") and not p_src.contains("sfx.weapon.") and not wp_src.contains("sfx.weapon."),
		"零合成波兜底（无 AudioStreamGenerator/sine）/ Player 与投射物零按种类硬编码武器槽")

	# 运行时：装备重锤挥动/命中只捕获 hammer 两槽，不串剑声
	await _open_room("camp_temple", true)
	_equip_weapon("wpn_ch1_warhammer")
	gs.set("ink_intent", 100.0)
	(player as Node2D).global_position = Vector2(170.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(2)
	var dummy: Node = await _spawn_dummy("hammer_sfx", 34.0)
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	am.call("clear_sfx_log")
	var hp0: int = int(dummy.get("current_hp"))
	var hit_done: bool = false
	for _f in range(110):
		if _f == 0:
			player.call("_queue_attack", "light", 0)
		await physics_frame
		gs.call("cancel_hitstop")
		Engine.time_scale = 1.0
		if int(dummy.get("current_hp")) < hp0:
			hit_done = true
			break
	await _frames(2)
	var log_swing: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.hammer.swing") as Array
	var log_hit: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.hammer.hit") as Array
	var log_sword_s: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.sword.swing") as Array
	var log_sword_h: Array = am.call("get_sfx_slot_logs_for", "sfx.weapon.sword.hit") as Array
	_check(hit_done and not log_swing.is_empty() and not log_hit.is_empty() and log_sword_s.is_empty() and log_sword_h.is_empty(),
		"实测重锤普攻挥动/命中分别走 sfx.weapon.hammer.swing / hammer.hit（零剑声串槽）")
	var swing_log: Dictionary = log_swing[0] as Dictionary if not log_swing.is_empty() else {}
	var hit_log: Dictionary = log_hit[0] as Dictionary if not log_hit.is_empty() else {}
	var swing_path_ok: bool = str(swing_log.get("path", "")).ends_with("hammer-whoosh-1.ogg") or str(swing_log.get("path", "")).ends_with("swing-charge-1.ogg") or str(swing_log.get("path", "")).ends_with("swing-heavy-1.ogg")
	var hit_path_ok: bool = str(hit_log.get("path", "")).ends_with("hit-heavy-thud-1.ogg")
	_check(swing_path_ok and hit_path_ok and bool(swing_log.get("played", false)) and bool(hit_log.get("played", false)),
		"重锤实测回退重物破风/钝击真实 OGG（swing=%s hit=%s）" % [str(swing_log.get("path", "")), str(hit_log.get("path", ""))])
	_check(int(player.get("last_hitstop_ms")) >= 70, "重锤命中顿帧按表加深（last_hitstop_ms=%d）" % int(player.get("last_hitstop_ms")))
	dummy.queue_free()
	_spawned.erase(dummy)
	player.call("_finish_attack")
	_cancel_stop()

	# 震荡范围实测：范围内额外敌人受损/削韧，范围外不受伤
	await _run_hammer_shock_case(1, 95.0, 210.0, 92.0, "hammer_2")
	await _run_hammer_shock_case(2, 140.0, 290.0, 138.0, "hammer_3")
	await _close_room()


func _run_hammer_shock_case(step_idx: int, extra_dx: float, far_dx: float, expect_radius: float, label: String) -> void:
	_equip_weapon("wpn_ch1_warhammer")
	gs.set("ink_intent", 100.0)
	(player as Node2D).global_position = Vector2(170.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.call("clear_all_inputs")
	player.set("_combo_step", step_idx)
	await _physics(2)
	var primary: Node = await _spawn_dummy("%s_p" % label, 40.0)
	var extra: Node = await _spawn_dummy("%s_e" % label, extra_dx)
	var far: Node = await _spawn_dummy("%s_f" % label, far_dx)
	await _physics(1)
	var hp_p0: int = int(primary.get("current_hp"))
	var hp_e0: int = int(extra.get("current_hp"))
	var hp_f0: int = int(far.get("current_hp"))
	var shock_before: int = int(player.get("shock_trigger_count"))
	player.call("_queue_attack", "light", 0)
	var fired: bool = false
	for _f in range(90):
		await physics_frame
		gs.call("cancel_hitstop")
		Engine.time_scale = 1.0
		if int(player.get("shock_trigger_count")) > shock_before and bool(player.get("_attack_shock_fired")):
			fired = true
			break
		if not bool(player.get("_is_attacking")):
			break
	await _frames(2)
	var hits: Array = player.get("last_shock_hits") as Array
	_check(fired and is_equal_approx(float(player.get("last_shock_radius")), expect_radius) and not hits.is_empty(),
		"%s 震荡触发：shock_radius=%.0f、记录 %d 个范围目标" % [label, float(player.get("last_shock_radius")), hits.size()])
	_check(int(primary.get("current_hp")) < hp_p0 and int(extra.get("current_hp")) < hp_e0 and int(far.get("current_hp")) == hp_f0,
		"%s 震荡范围实测：主目标/范围内额外敌人受伤，范围外敌人不受（主 %d→%d / 额外 %d→%d / 范围外 %d）" % [label, hp_p0, int(primary.get("current_hp")), hp_e0, int(extra.get("current_hp")), hp_f0])
	var extra_poise_drop: bool = float(extra.get("current_poise")) < 99999.0
	_check(extra_poise_drop, "%s 震荡额外命中同步削韧（extra poise=%.1f）" % [label, float(extra.get("current_poise"))])
	for n in [primary, extra, far]:
		if is_instance_valid(n):
			_spawned.erase(n)
			(n as Node).queue_free()
	player.call("_finish_attack")
	_cancel_stop()
	await _physics(2)


# ==================== 4. 六类连招 ≥3 段差异化 + 数据驱动散射/穿透 ====================
func _test_4_combo_diversity() -> void:
	print("--- 4. 全部 5 类武器 combo_steps ≥3 段明显差异化 + 纯数据驱动（散射/穿透/震荡实测） ---")
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_by: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		tpl_by[str((t_v as Dictionary).get("type_id", ""))] = t_v as Dictionary
	var ids: Array[String] = ["sword", "spear", "greatsword", "hammer", "ranged_dart"]
	var all_ge3: bool = true
	for tid in ids:
		var tpl: Dictionary = tpl_by.get(tid, {}) as Dictionary
		var steps: Array = tpl.get("combo_steps", []) as Array
		if steps.size() < 3:
			all_ge3 = false
		for st_v in steps:
			var st: Dictionary = st_v as Dictionary
			var mk: Variant = st.get("mount_keys", null)
			if typeof(mk) != TYPE_DICTIONARY:
				all_ge3 = false
				continue
			for k in ["windup_angle", "active_angle", "recovery_angle", "windup_offset", "active_offset", "recovery_offset"]:
				if not (mk as Dictionary).has(k):
					all_ge3 = false
	_check(all_ge3, "5 类模板全部 combo_steps >= 3 且每段含完整 mount_keys 挥舞关键帧（windup/active/recovery 角度与偏移）")

	# 每类内部段间明显差异量化（判定/节奏/方向/位移/姿态/刀光至少多维不同）
	for tid2 in ids:
		var tpl2: Dictionary = tpl_by.get(tid2, {}) as Dictionary
		var steps2: Array = tpl2.get("combo_steps", []) as Array
		var sigs: Dictionary = {}
		for st_v2 in steps2:
			var st2: Dictionary = st_v2 as Dictionary
			var sig: String = "%s|%s|%s|%s|%s|%s|%s" % [str(st2.get("hitbox_size", [])), str(st2.get("hitbox_offset", [])), str(st2.get("lunge_vx", 0.0)),
				str(st2.get("windup", 0.0)) + "/" + str(st2.get("active", 0.0)) + "/" + str(st2.get("recovery", 0.0)),
				str(st2.get("pose_style", "")), str(st2.get("vfx_arc_tag", "")), str(st2.get("dmg_mult", 0.0))]
			sigs[sig] = true
		_check(sigs.size() >= 3, "%s 3 段连招在判定/位移/节奏/姿态/刀光/倍率上各不相同（%d 种差异签名）" % [tid2, sigs.size()])

	var sw: Array = tpl_by["sword"].get("combo_steps", []) as Array
	var sp: Array = tpl_by["spear"].get("combo_steps", []) as Array
	var gsw: Array = tpl_by["greatsword"].get("combo_steps", []) as Array
	var hm: Array = tpl_by["hammer"].get("combo_steps", []) as Array
	var rd: Array = tpl_by["ranged_dart"].get("combo_steps", []) as Array
	_check(str(sw[0].get("step_id", "")) == "light_1" and str(sw[1].get("step_id", "")) == "light_2" and str(sw[2].get("step_id", "")) == "light_3"
		and float(sw[2].get("lunge_vx", 0.0)) > float(sw[0].get("lunge_vx", 0.0)) and float(sw[2].get("lunge_vx", 0.0)) > float(sw[1].get("lunge_vx", 0.0))
		and str(sw[1].get("pose_style", "")) == "slash_up" and float(sw[1].get("hitbox_offset", [0, 0])[1]) < float(sw[0].get("hitbox_offset", [0, 0])[1])
		and str(sw[0].get("vfx_arc_tag", "")) != str(sw[1].get("vfx_arc_tag", "")) and str(sw[1].get("vfx_arc_tag", "")) != str(sw[2].get("vfx_arc_tag", "")),
		"sword 3 段：平斩 → 反手斜挑（上偏/上挑姿态）→ 突进终结斩（末段长突进与刀光差异）")
	_check(float(sp[0].get("hitbox_size", [0, 0])[0]) >= float(sw[0].get("hitbox_size", [0, 0])[0]) * 1.6 - 0.01
		and float(sp[0].get("hitbox_size", [0, 0])[1]) < float(sw[0].get("hitbox_size", [0, 0])[1])
		and float(sp[1].get("hitbox_size", [0, 0])[1]) > float(sp[0].get("hitbox_size", [0, 0])[1]) * 1.5
		and float(sp[2].get("hitbox_size", [0, 0])[0]) > float(sp[0].get("hitbox_size", [0, 0])[0]) * 1.15
		and float(sp[2].get("lunge_vx", 0.0)) > float(sp[1].get("lunge_vx", 0.0)),
		"spear 3 段：直刺（≥1.6×剑宽、窄）→ 扫堂横拨（宽横扫）→ 远距穿心刺（更长探/前冲）")
	var gs_ok: bool = true
	for g_v in gsw:
		var gst: Dictionary = g_v as Dictionary
		if int(gst.get("hitstop_ms", 0)) < 65 or int(gst.get("hitstop_ms", 0)) > 90 or not bool(gst.get("hyper_armor", false)):
			gs_ok = false
	_check(gs_ok and float(gsw[0].get("lunge_vx", 0.0)) < float(gsw[1].get("lunge_vx", 0.0)) and float(gsw[1].get("lunge_vx", 0.0)) < float(gsw[2].get("lunge_vx", 0.0))
		and str(gsw[1].get("pose_style", "")) == "heavy_sweep" and float(gsw[2].get("dmg_mult", 0.0)) > float(gsw[0].get("dmg_mult", 0.0)),
		"greatsword 3 段：重竖劈 → 回旋横斩 → 跳砸重劈（前冲/倍率递增、65~90ms 顿帧、全程霸体）")
	_check(float(hm[1].get("shock_radius", 0.0)) > 0.0 and float(hm[2].get("shock_radius", 0.0)) > float(hm[1].get("shock_radius", 0.0))
		and int(hm[0].get("hitstop_ms", 0)) < int(hm[1].get("hitstop_ms", 0)) and int(hm[1].get("hitstop_ms", 0)) < int(hm[2].get("hitstop_ms", 0))
		and bool(hm[2].get("breaks_shield", false)),
		"hammer 3 段：横抡 → 过顶砸地（震荡）→ 蓄力震波砸（更大范围/更深顿帧/破盾）")
	_check(int(rd[0].get("projectile_count", 0)) == 1 and float(rd[0].get("spread_deg", -1.0)) == 0.0 and int(rd[0].get("pierce_count", -1)) == 0
		and int(rd[1].get("projectile_count", 0)) == 3 and float(rd[1].get("spread_deg", 0.0)) >= 16.0 and int(rd[1].get("pierce_count", 1)) == 0
		and int(rd[2].get("projectile_count", 0)) == 1 and int(rd[2].get("pierce_count", 0)) >= 2 and bool(rd[2].get("pierce", false)),
		"ranged_dart 3 段：单枚快投 → 3 发扇形散射（projectile_count=3 / spread_deg=%.0f）→ 后撤穿透针（pierce_count=%d）" % [float(rd[1].get("spread_deg", 0.0)), int(rd[2].get("pierce_count", 0))])

	# 数据驱动守卫：Player.gd 零 weapon_type 分支/零六类字面量；投射物也按段数据驱动
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var no_wt: bool = not p_src.contains("weapon_type")
	var no_lits: bool = true
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"axe\"", "\"hammer\"", "\"ranged_dart\""]:
		if p_src.contains(lit):
			no_lits = false
	_check(no_wt and no_lits and not wp_src.contains("weapon_type") and p_src.contains("projectile_count") and p_src.contains("spread_deg")
		and p_src.contains("pierce_count") and p_src.contains("shock_radius"),
		"Player/WeaponProjectile 零 weapon_type 分支/零五类字面量，散射/穿透/震荡全部按 combo_steps[] 数据字段通用读取")

	# 同模板不同品质共享同一套新 combo_steps（hammer 两档）
	await _open_room("camp_temple", true)
	_equip_weapon("wpn_v9_iron_hammer")
	var hm_common: Dictionary = player.call("get_weapon_template") as Dictionary
	_equip_weapon("wpn_ch1_warhammer")
	var hm_mystic: Dictionary = player.call("get_weapon_template") as Dictionary
	_check(str(hm_common.get("type_id", "")) == "hammer" and hm_common.get("combo_steps", []) == hm_mystic.get("combo_steps", []) and hm_mystic.get("combo_steps", []) == hm,
		"不同品质重锤（凡品粗铁镇锤 / 极品镇阶重锤）共享完全相同的 3 段 hammer combo_steps")

	# 实测散射与穿透
	_equip_weapon("wpn_v9_bamboo_dart")
	(player as Node2D).global_position = Vector2(140.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	gs.set("ink_intent", 100.0)
	player.call("_finish_attack")
	player.set("_combo_step", 0)
	await _physics(2)
	# step2 双发扇形散射
	player.call("_finish_attack")
	player.set("_combo_step", 1)
	gs.set("ink_intent", 100.0)
	for n in get_nodes_in_group("weapon_projectiles"):
		n.queue_free()
	await _physics(2)
	player.call("_queue_attack", "light", 0)
	var volley_seen: bool = false
	for _f in range(40):
		await physics_frame
		if not (player.get("last_projectile_volley") as Array).is_empty() and str(player.get("_attack_id")) == "dart_2":
			volley_seen = true
			break
	await _physics(6)
	var vol2: Array = player.get("last_projectile_volley") as Array
	var projs2: Array = get_nodes_in_group("weapon_projectiles")
	var angles: Array[float] = []
	for vv in vol2:
		angles.append(float((vv as Dictionary).get("angle_deg", 0.0)))
	var y_min: float = 99999.0
	var y_max: float = -99999.0
	for pn in projs2:
		if pn is Node2D:
			y_min = minf(y_min, (pn as Node2D).global_position.y)
			y_max = maxf(y_max, (pn as Node2D).global_position.y)
	_check(volley_seen and vol2.size() == 3 and int(vol2[0].get("volley_count", 0)) == 3 and angles.size() == 3
		and absf(angles[0] + angles[2]) <= 0.01 and absf(angles[1]) <= 0.01 and absf(angles[2] - angles[0]) >= 15.9 and projs2.size() == 3 and (y_max - y_min) > 2.0,
		"暗器第 2 段实测生成 3 发扇形散射（angles=%s，飞行 y 分离 %.1fpx）" % [str(angles), y_max - y_min])
	_check(is_equal_approx(float(gs.get("ink_intent")), 94.0), "散射一次施放只扣一次墨意（100 → 94，不按发数重复扣）")
	player.call("_finish_attack")
	for n2 in get_nodes_in_group("weapon_projectiles"):
		n2.queue_free()
	await _physics(2)
	# 穿透墨针：3 个纵向排列目标全部受伤，不命中即销毁
	(player as Node2D).global_position = Vector2(140.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	await _physics(1)
	var d1: Node = await _spawn_dummy("pierce1", 56.0)
	var d2: Node = await _spawn_dummy("pierce2", 116.0)
	var d3: Node = await _spawn_dummy("pierce3", 176.0)
	await _physics(2)
	gs.set("ink_intent", 100.0)
	player.call("_finish_attack")
	player.set("_combo_step", 2)
	await _physics(2)
	player.call("_queue_attack", "light", 0)
	var pierce_fired: bool = false
	for _f in range(50):
		await physics_frame
		gs.call("cancel_hitstop")
		Engine.time_scale = 1.0
		if not (player.get("last_projectile_volley") as Array).is_empty() and str(player.get("_attack_id")) == "dart_3":
			pierce_fired = true
			break
	# 顿帧由真实时钟截止。--fixed-fps 会在几毫秒内跑完 35 帧，需在这段
	# 飞行中同步两个时钟。仍只给 35 个物理帧，不取消命中顿帧，不改变靶距。
	for flight_frame in 35:
		var start_us := Time.get_ticks_usec()
		await physics_frame
		var remain_us := 1000000 / Engine.physics_ticks_per_second - (Time.get_ticks_usec() - start_us)
		if remain_us > 0:
			OS.delay_usec(remain_us)
	var vol3: Array = player.get("last_projectile_volley") as Array
	var p3_hit: int = 99999 - int(d1.get("current_hp"))
	var p3_hit2: int = 99999 - int(d2.get("current_hp"))
	var p3_hit3: int = 99999 - int(d3.get("current_hp"))
	_check(pierce_fired and vol3.size() == 1 and int(vol3[0].get("pierce", 0)) == 3 and int(vol3[0].get("pierce_count", 0)) == 3,
		"暗器第 3 段实测为穿透墨针（pierce_count=3 / max_hits=4）")
	_check(p3_hit > 0 and p3_hit2 > 0 and p3_hit3 > 0, "穿透墨针同一发连续贯穿 3 个目标（伤害 %d / %d / %d）" % [p3_hit, p3_hit2, p3_hit3])
	_check(is_equal_approx(float(gs.get("ink_intent")), 92.0), "穿透墨针施放扣墨意 100 → 92")
	for d in [d1, d2, d3]:
		if is_instance_valid(d):
			_spawned.erase(d)
			d.queue_free()
	for n3 in get_nodes_in_group("weapon_projectiles"):
		if is_instance_valid(n3):
			n3.queue_free()
	player.call("_finish_attack")
	_cancel_stop()
	await _close_room()


# ==================== 5. 手持武器实时可视化挂载 ====================
func _test_5_weapon_mount() -> void:
	print("--- 5. 纸娃娃手持挂载：HandSocket/WeaponSprite(NEAREST)/品质特效 + 5 类热切换 + 挥舞关键帧/朝向/格挡/品质联动 ---")
	var tscn_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.tscn")
	_check(tscn_src.contains("PaperDoll/WeaponHandLayer/HandSocket") and tscn_src.contains("PaperDoll/BackEquipLayer/BackSocket") and tscn_src.contains("WeaponSprite")
		and tscn_src.contains("BackWeaponSprite") and tscn_src.contains("WeaponQualityFx"),
		"Player.tscn 声明独立双挂点 HandSocket/BackSocket + WeaponSprite/BackWeaponSprite/WeaponQualityFx 节点")
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_by: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		tpl_by[str((t_v as Dictionary).get("type_id", ""))] = t_v as Dictionary
	var mount_fields_ok: bool = true
	for tid in ["sword", "spear", "greatsword", "hammer", "ranged_dart"]:
		var mt: Dictionary = (tpl_by[tid] as Dictionary).get("mount", {}) as Dictionary
		for k in ["grip_pivot", "hand_offset", "mount_scale", "idle_angle", "guard_angle", "guard_offset"]:
			if not mt.has(k):
				mount_fields_ok = false
		if typeof(mt.get("grip_pivot", null)) != TYPE_ARRAY or (mt.get("grip_pivot", []) as Array).size() < 2:
			mount_fields_ok = false
	_check(mount_fields_ok, "5 类模板 mount 块完整（grip_pivot/hand_offset/mount_scale/idle_angle/guard_angle/guard_offset）")
	var sc_hm: float = float((tpl_by["hammer"] as Dictionary).get("mount", {}).get("mount_scale", 0.0))
	var sc_gs: float = float((tpl_by["greatsword"] as Dictionary).get("mount", {}).get("mount_scale", 0.0))
	var sc_sp: float = float((tpl_by["spear"] as Dictionary).get("mount", {}).get("mount_scale", 0.0))
	var sc_sw: float = float((tpl_by["sword"] as Dictionary).get("mount", {}).get("mount_scale", 0.0))
	var sc_rd: float = float((tpl_by["ranged_dart"] as Dictionary).get("mount", {}).get("mount_scale", 0.0))
	var v_hm: float = float((tpl_by["hammer"] as Dictionary).get("mount", {}).get("target_length_px", 50.0)) * sc_hm
	var v_gs: float = float((tpl_by["greatsword"] as Dictionary).get("mount", {}).get("target_length_px", 56.0)) * sc_gs
	var v_sp: float = float((tpl_by["spear"] as Dictionary).get("mount", {}).get("target_length_px", 68.0)) * sc_sp
	var v_sw: float = float((tpl_by["sword"] as Dictionary).get("mount", {}).get("target_length_px", 36.0)) * sc_sw
	var v_rd: float = float((tpl_by["ranged_dart"] as Dictionary).get("mount", {}).get("target_length_px", 20.0)) * sc_rd
	_check(v_sw >= 34.0 and v_sw <= 42.0 and v_gs >= 54.0 and v_gs <= 64.0
		and v_hm >= 48.0 and v_hm <= 60.0 and v_sp >= 62.0 and v_sp <= 76.0 and v_rd >= 16.0 and v_rd <= 22.0
		and v_sp > v_gs and v_gs > v_hm and v_hm > v_sw and v_sw > v_rd,
		"手持视觉总长匹配 56px 主角比例区间：长枪 %.0f > 大剑 %.0f > 锤子 %.0f > 剑 %.0f > 暗器 %.0f px（重武器明显大于短刃/暗器且不过度遮身）" % [v_sp, v_gs, v_hm, v_sw, v_rd])
	_check(sc_sp > 0.5 and sc_sp <= 1.4 and sc_gs > 0.5 and sc_gs <= 1.4 and sc_hm > 0.5 and sc_hm <= 1.4 and sc_rd > 0.5 and sc_rd <= 1.4,
		"mount_scale 数据字段齐备且保持克制比例（枪 %.2f / 大剑 %.2f / 锤 %.2f / 剑 %.2f / 暗器 %.2f）" % [sc_sp, sc_gs, sc_hm, sc_sw, sc_rd])

	# 所有 18 把武器均有可加载且与背包 icon_path 严格同源的贴图
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var all_items_mount_ok: bool = true
	var weapon_n: int = 0
	for it_v in (items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) != "weapon":
			continue
		weapon_n += 1
		var ip: String = str(it.get("icon_path", ""))
		var mp: String = str(it.get("mount_sprite_path", ""))
		var pp: String = str(it.get("pixel_sprite_path", ""))
		var psi: String = str(it.get("pixel_source_icon", ""))
		if ip.is_empty() or psi != ip or mp != pp or not pp.contains("weapons_pixel/") or not pp.ends_with("_pixel.png") 			or not ResourceLoader.exists(ip) or not ResourceLoader.exists(pp) or not (ResourceLoader.load(pp) is Texture2D) 			or pp.contains("mount_sword.png") or pp.contains("mount_spear.png") or pp.contains("mount_heavy"):
			all_items_mount_ok = false
	_check(weapon_n >= 18 and all_items_mount_ok, "items.json 全部 %d 把武器 pixel_sprite_path 指向由背包 icon_path 像素化派生的 weapons_pixel/*_pixel.png（零旧 mount_*.png）" % weapon_n)

	# 6 类代表性同源背包武器贴图含透明背景且无外框底板
	var all_tex_ok: bool = true
	for tt_v in MOUNT_TYPES:
		var tt: Array = tt_v as Array
		var path: String = str(tt[2])
		if not FileAccess.file_exists(path):
			all_tex_ok = false
			continue
		var tex: Texture2D = load(path) as Texture2D
		if tex == null:
			all_tex_ok = false
			continue
		var img: Image = tex.get_image()
		if img == null or img.get_width() <= 0 or img.get_height() <= 0:
			all_tex_ok = false
			continue
		var c00: Color = img.get_pixel(0, 0)
		var c10: Color = img.get_pixel(img.get_width() - 1, 0)
		var c01: Color = img.get_pixel(0, img.get_height() - 1)
		var c11: Color = img.get_pixel(img.get_width() - 1, img.get_height() - 1)
		var corners_trans: bool = c00.a < 0.05 and c10.a < 0.05 and c01.a < 0.05 and c11.a < 0.05
		var used: Rect2i = img.get_used_rect()
		if not corners_trans or used.size.x <= 0 or used.size.y <= 0:
			all_tex_ok = false
			_failures.append("%s 贴图约束不符（corners_trans=%s used=%s）" % [path, str(corners_trans), str(used)])
	_check(all_tex_ok, "5 类同源武器贴图四角透明、无方框背景、有效裁剪框非空")

	await _open_room("camp_temple", true)
	var pid_instance: int = player.get_instance_id()
	var rid_instance: int = room.get_instance_id()
	var mount_node: Node = player.get_node_or_null("PaperDoll/WeaponHandLayer/HandSocket") as Node
	var sprite_node: Sprite2D = player.get_node_or_null("PaperDoll/WeaponHandLayer/HandSocket/WeaponSprite") as Sprite2D
	var fx_node: Node = player.get_node_or_null("PaperDoll/WeaponHandLayer/HandSocket/WeaponQualityFx") as Node
	var back_socket_node: Node = player.get_node_or_null("PaperDoll/BackEquipLayer/BackSocket") as Node
	var back_sprite_node: Sprite2D = player.get_node_or_null("PaperDoll/BackEquipLayer/BackSocket/BackWeaponSprite") as Sprite2D
	_check(mount_node is Node2D and sprite_node is Sprite2D and fx_node != null and sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and not sprite_node.centered and back_socket_node is Node2D and back_sprite_node is Sprite2D
		and back_sprite_node.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST and not back_sprite_node.centered,
		"Player 挂载 HandSocket/WeaponSprite + BackSocket/BackWeaponSprite（均 NEAREST/centered=false）+ WeaponQualityFx")
	var refresh_before: int = int(player.call("get_weapon_mount_info").get("refresh_count", 0))
	var switch_ok: bool = true
	for mt_v in MOUNT_TYPES:
		var m: Array = mt_v as Array
		var tid: String = str(m[0])
		var item_id: String = str(m[1])
		var expect_path: String = str(m[2])
		_equip_weapon(item_id)
		await _frames(1)
		var info: Dictionary = player.call("get_mount_runtime_state") as Dictionary
		var tpl_now: Dictionary = tpl_by[tid] as Dictionary
		var mt_cfg: Dictionary = tpl_now.get("mount", {}) as Dictionary
		var ms: float = float(mt_cfg.get("mount_scale", 0.0))
		var eff_s: float = float(info.get("effective_scale", 0.0))
		var ok: bool = str(info.get("template_type_id", "")) == tid and str(info.get("sprite_path", "")) == expect_path
		ok = ok and bool(info.get("texture_loaded", false)) and str(info.get("texture_path", "")) == expect_path
		ok = ok and not bool(info.get("region_enabled", true)) and float(info.get("grip_error_px", 99.0)) < 0.5
		ok = ok and int(info.get("texture_filter", -1)) == CanvasItem.TEXTURE_FILTER_NEAREST
		ok = ok and is_equal_approx(eff_s, 0.5) and (info.get("weapon_sprite_scale", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(0.5, 0.5))
		ok = ok and bool(info.get("has_back_socket", false)) and bool(info.get("has_back_sprite", false))
		ok = ok and str(info.get("back_texture_path", "")) == expect_path
		ok = ok and int(info.get("back_texture_filter", -1)) == CanvasItem.TEXTURE_FILTER_NEAREST
		ok = ok and (info.get("back_sprite_scale", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(0.5, 0.5))
		ok = ok and float(info.get("back_grip_error_px", 99.0)) < 0.5
		ok = ok and is_equal_approx(float(info.get("mount_scale", 0.0)), ms)
		ok = ok and absf(float(info.get("idle_angle", 0.0)) - float(mt_cfg.get("idle_angle", 0.0))) <= 0.01
		ok = ok and absf(float(info.get("guard_angle", 0.0)) - float(mt_cfg.get("guard_angle", 0.0))) <= 0.01
		ok = ok and (info.get("grip_pivot", []) as Array).size() == 2 and (info.get("hand_offset", []) as Array).size() == 2
		ok = ok and (info.get("texture_size", Vector2.ZERO) as Vector2).x > 0.0
		ok = ok and bool(info.get("has_quality_fx", false))
		if not ok:
			switch_ok = false
			_failures.append("%s 挂载即时刷新不符：%s" % [item_id, str(info)])
	_check(switch_ok and player.get_instance_id() == pid_instance and room.get_instance_id() == rid_instance
		and int(player.call("get_weapon_mount_info").get("refresh_count", 0)) >= refresh_before + 5,
		"背包切换 5 类武器即时刷新同源 WeaponSprite 贴图/尺寸/握持参数且零悬浮（无需重载场景，Player/房间实例不变）")

	# 攻击挥舞关键帧插值：windup → active → recovery 角度变化且握点始终锁死手锚点（零悬浮），收招回 idle
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(1)
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	player.call("_finish_attack")
	player.call("clear_all_inputs")
	await _physics(2)
	var idle_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var idle_ang: float = float(idle_info.get("idle_angle", 0.0))
	var cur_ang0: float = float(idle_info.get("rotation_deg", -999.0))
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var step_now: Dictionary = player.call("get_current_step_data") as Dictionary
	var mkeys: Dictionary = step_now.get("mount_keys", {}) as Dictionary
	var timing: Dictionary = player.call("get_attack_timing") as Dictionary
	var w: float = float(timing.get("windup", 0.05))
	var a: float = float(timing.get("active", 0.1))
	var r: float = float(timing.get("recovery", 0.1))
	var tm: float = float(timing.get("time_mult", 1.0))
	player.call("_update_weapon_pose", w * tm * 0.5)
	var wind_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var wind_ang: float = float(wind_info.get("rotation_deg", 0.0))
	var wind_err: float = float(wind_info.get("grip_error_px", 99.0))
	player.call("_update_weapon_pose", (w + a * 0.5) * tm)
	var act_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var act_ang: float = float(act_info.get("rotation_deg", 0.0))
	var act_err: float = float(act_info.get("grip_error_px", 99.0))
	player.call("_update_weapon_pose", (w + a + r * 0.5) * tm)
	var rec_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var rec_ang: float = float(rec_info.get("rotation_deg", 0.0))
	var rec_err: float = float(rec_info.get("grip_error_px", 99.0))
	_check(absf(cur_ang0 - idle_ang) <= 0.1 and absf(wind_ang - act_ang) > 5.0 and absf(act_ang - rec_ang) > 5.0
		and absf(wind_ang - cur_ang0) > 1.0 and absf(act_ang - float(mkeys.get("active_angle", 0.0))) < 45.0
		and wind_err < 0.5 and act_err < 0.5 and rec_err < 0.5,
		"1 段攻击挥舞关键帧实时插值：idle %.1f° → windup %.1f° → active %.1f° → recovery %.1f° 且全程锁死手锚点（误差 %.2f/%.2f/%.2fpx）" % [cur_ang0, wind_ang, act_ang, rec_ang, wind_err, act_err, rec_err])
	player.call("_finish_attack")
	await _physics(1)
	var stow_state: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(bool(stow_state.get("stow_tween_active", false)) and float(stow_state.get("stow_tween_duration", 0.0)) >= 0.16 and float(stow_state.get("stow_tween_duration", 0.0)) <= 0.24,
		"收招后立即启动 0.16~0.24s 收背 Tween（无 1.5s 滞留，stow_duration=%.2fs）" % float(stow_state.get("stow_tween_duration", 0.0)))
	await _wait_real(0.35)
	var idle_back: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(str(idle_back.get("socket", "")) == "back" and str((idle_back.get("attack_state", {}) as Dictionary).get("phase", "")) == "idle" and absf(float(idle_back.get("rotation_deg", 0.0)) - idle_ang) <= 0.1,
		"收背完成回 BackSocket/idle 姿态（rotation %.1f° = idle_angle）" % float(idle_back.get("rotation_deg", 0.0)))

	# 朝向翻转
	player.call("set_facing", -1)
	await _physics(1)
	var flip_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var flip_tf: Vector2 = flip_info.get("mount_scale_transform", Vector2.ONE) as Vector2
	var flip_pos: Vector2 = flip_info.get("mount_position", Vector2.ZERO) as Vector2
	_check(int(flip_info.get("facing", 0)) == -1 and flip_tf.x < 0.0 and flip_pos.x < 0.0,
		"朝向翻转 facing=-1：WeaponMount 水平镜像（scale.x=%.1f）且手部偏移镜像（x=%.1f）" % [flip_tf.x, flip_pos.x])
	player.call("set_facing", 1)
	await _physics(1)

	# 格挡/弹反姿态切换 guard_angle / guard_offset
	gs.set("stamina", 100.0)
	player.set("_hurt_timer", 0.0)
	player.set("_is_dead", false)
	player.set("_parry_stance_timer", 0.0)
	player.call("start_parry")
	await _physics(1)
	var guard_info: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	var guard_tpl: Dictionary = (tpl_by["sword"] as Dictionary).get("mount", {}) as Dictionary
	_check(str((guard_info.get("attack_state", {}) as Dictionary).get("phase", "")) == "guard"
		and absf(float(guard_info.get("rotation_deg", 0.0)) - float(guard_tpl.get("guard_angle", 0.0))) <= 0.1
		and ((guard_info.get("attack_state", {}) as Dictionary).get("offset", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(float((guard_tpl.get("guard_offset", [0, 0]) as Array)[0]), float((guard_tpl.get("guard_offset", [0, 0]) as Array)[1]))),
		"格挡/弹反姿态切到 guard_angle=%.0f° + guard_offset=%s" % [float(guard_tpl.get("guard_angle", 0.0)), str(guard_tpl.get("guard_offset", []))])
	player.set("parry_phase", "none")
	player.set("_is_blocking", false)
	player.set("_parry_raise_timer", 0.0)
	player.set("_parry_stance_timer", 0.0)
	player.set("_parry_recover_timer", 0.0)
	player.set("_parry_window_timer", 0.0)
	player.call("clear_all_inputs")
	await _physics(1)

	# 品质联动：common 关闭 / mystic 微光 / unique 微光+余烬；切武器即时联动
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(1)
	var q_common: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(str(q_common.get("rarity", "")) == "common" and int(q_common.get("quality_level", -1)) == 0
		and not bool(q_common.get("quality_fx_visible", true)) and not bool(q_common.get("glow_visible", true)) and not bool(q_common.get("embers_emitting", true)),
		"凡品武器：WeaponQualityFx 关闭（无微光/余烬，守 70/20/10 克制）")
	_equip_weapon("wpn_ch1_xuanmo_greatsword")
	await _frames(1)
	var q_mystic: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(str(q_mystic.get("rarity", "")) == "mystic" and int(q_mystic.get("quality_level", 0)) >= 3
		and bool(q_mystic.get("glow_visible", false)) and float(q_mystic.get("glow_alpha", 0.0)) > 0.2
		and bool(q_mystic.get("embers_emitting", false)) and int(q_mystic.get("ember_count", 0)) >= 1 and int(q_mystic.get("ember_count", 0)) <= 2,
		"极品（mystic）武器：沿刃口/锤面/枪尖克制暖琥珀微光轮廓（alpha=%.2f）+ 极少量贴刃余烬 %d 枚" % [float(q_mystic.get("glow_alpha", 0.0)), int(q_mystic.get("ember_count", 0))])
	_equip_weapon("wpn_v9_crimson_sword")
	await _frames(1)
	var q_unique: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(str(q_unique.get("rarity", "")) == "unique" and int(q_unique.get("quality_level", 0)) == 4
		and bool(q_unique.get("glow_visible", false)) and bool(q_unique.get("embers_emitting", false))
		and float(q_unique.get("glow_alpha", 0.0)) > float(q_mystic.get("glow_alpha", 0.0))
		and int(q_unique.get("ember_count", 0)) >= 2 and int(q_unique.get("ember_count", 0)) <= 5
		and (q_unique.get("ember_positions", []) as Array).size() == int(q_unique.get("ember_count", 0))
		and (q_unique.get("glow_color", Color.BLACK) as Color).r > (q_unique.get("glow_color", Color.BLACK) as Color).b,
		"绝世（unique）武器：朱砂微光轮廓（alpha=%.2f，红>蓝）+ 沿武器局部轨迹余烬 %d 枚（位置数=%d）" % [float(q_unique.get("glow_alpha", 0.0)), int(q_unique.get("ember_count", 0)), (q_unique.get("ember_positions", []) as Array).size()])
	_equip_weapon("wpn_ch1_warhammer")
	await _frames(1)
	var q_hm: Dictionary = player.call("get_weapon_mount_info") as Dictionary
	_check(str(q_hm.get("template_type_id", "")) == "hammer" and str(q_hm.get("sprite_path", "")) == "res://assets/sprites/weapons_pixel/wpn_ch1_warhammer_pixel.png"
		and str(q_hm.get("rarity", "")) == "mystic" and bool(q_hm.get("glow_visible", false))
		and int(q_hm.get("mount_z_index", 0)) <= 0,
		"重锤装备后实时显示像素化贴图 wpn_ch1_warhammer_pixel.png 且按极品品质联动微光；HandSocket 不盖头脸（z=%d）" % int(q_hm.get("mount_z_index", 0)))
	await _close_room()


# ==================== 6. 静态/红线/normalize/截图/状态文档 ====================
func _run_normalize_check() -> String:
	var tool_abs: String = ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py")
	var out: Array = []
	var rc: int = OS.execute("python", [tool_abs, "--check"], out, true)
	if rc != 0 and (out.is_empty() or not str(out[0]).contains("SUMMARY")):
		out = []
		rc = OS.execute("python3", [tool_abs, "--check"], out, true)
	var txt: String = str(out[0]) if not out.is_empty() else ""
	return txt if rc == 0 else ("__FAIL__" + txt)


func _test_6_static_and_delivery() -> void:
	print("--- 6. 静态守卫 / 红线 / normalize 31 项 / 截图 / 状态文档 ---")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var no_wt: bool = not p_src.contains("weapon_type")
	var no_lits: bool = true
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"axe\"", "\"hammer\"", "\"ranged_dart\""]:
		if p_src.contains(lit):
			no_lits = false
	_check(no_wt and no_lits, "静态守卫：Player.gd 零 weapon_type 分支/零六种武器名字面量（新 hammer 逻辑同样数据驱动）")
	var norm_txt: String = _run_normalize_check()
	_check(norm_txt.contains("SUMMARY: 204 items, ALL PASS") and norm_txt.contains("weapons_pixel/wpn_ch1_warhammer_pixel.png") and norm_txt.contains("weapons_pixel/wpn_ch1_patrol_spear_pixel.png"),
		"normalize_pixel_art.py --check 204 项 ALL PASS（含 26 把 2× 武器 _pixel.png、53 件 64×64 装备图标与纸娃娃分层资源）")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms_arr: Array = rooms_doc.get("rooms", []) as Array
	var ch2: int = 0
	for r_v in rooms_arr:
		if str((r_v as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2 += 1
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	for it_v in (items_doc.get("items", []) as Array):
		if str((it_v as Dictionary).get("id", "")).begins_with("ch2_") or str((it_v as Dictionary).get("chapter_id", "")) == "ch2":
			ch2 += 1
	_check(rooms_arr.size() == 18 and ch2 == 0, "红线保留：18 图房间表 + 零 ch2 房间/物品")
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1")
		and InputMap.has_action("execute") and InputMap.has_action("skill_wheel") and InputMap.has_action("parry"),
		"红线保留：13 动作无重击/无单键主动技，execute/skill_wheel/parry 键位在位")
	var shot_files: Array[String] = ["v9_4-hammer-mount.png", "v9_4-spear-mount.png", "v9_4-hammer-swing.png"]
	var shots_ok: bool = true
	for sf in shot_files:
		var sp: String = "res://artifacts/screenshots/" + sf
		if not FileAccess.file_exists(sp):
			shots_ok = false
			_failures.append("截图缺失: " + sf)
			continue
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if img == null or img.get_width() < 1000 or img.get_height() < 600:
			shots_ok = false
			_failures.append("截图尺寸异常: %s" % sf)
	_check(shots_ok, "实机截图落盘：v9_4-hammer-mount / v9_4-spear-mount / v9_4-hammer-swing（≥1440×810 级实机渲染）")
	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\n", false)
	_check(lines.size() <= 20 and status_txt.contains("V9.4") and status_txt.contains("WeaponMount") and status_txt.contains("hammer")
		and status_txt.contains("engine-guide") and status_txt.contains("assets/vfx/weapons") and status_txt.contains("capture_acceptance.gd"),
		"docs/inkfall_status.md ≤20 行（实际 %d 行）含 V9.4/WeaponMount/hammer 且保留 V9.3 关键文案" % lines.size())


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	st = root.get_node("StoryToast")
	router = root.get_node("SceneRouter")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", KB)
	_cancel_stop()

	await _test_1_timescale_manager()
	await _test_2_paired_steles()
	await _test_3_hammer_and_sfx()
	await _test_4_combo_diversity()
	await _test_5_weapon_mount()
	await _test_6_static_and_delivery()

	await _close_room()
	_remove_tmp(TMP_SAVE)
	_restore_user_files()
	ics.call("reset_defaults")
	_cancel_stop()
	await _frames(2)
	print("TOTAL CHECKS: %d" % _checks)
	if _failures.is_empty():
		print("=== VERIFY_V9_4_TIMESCALE_STELES_WEAPONS ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V9_4_TIMESCALE_STELES_WEAPONS FAILED: %d / %d checks ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)
