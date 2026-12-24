extends SceneTree
## 《墨劫》V9.1 / T-032 配对双向便捷传送点 + 角落紧凑小地图 验收：
## 1) 数据层：rooms.json 顶层 paired_warp_points schema 完整、两端房间实体索引、同章且绝不跨序章↔第一章；
## 2) 未开启 point_b 前：point_a 暗淡锁闭（锁闭贴图/暖光关闭/实体可见），靠近仅提示「需先激活后方石碑」，按 E 拒传且不改房间；
## 3) 到达后侧 point_b 按 E 开启：pair_id 永久写入 unlocked_warp_pairs + consumed_world_ids，存档落盘/旧档兼容/双源互齐/非法条目剔除；
## 4) 解锁后 A↔B 双向互传：真实交互键 E + SceneRouter 水墨淡入淡出，落点 = 另一端坐标 + landing_offset_x，安全落点 + ~0.45s 短无敌；
## 5) 小地图：104×54 半透明暗墨铜框位于右上安全区，不与顶行 HUD/血条/技能槽/开箱 Toast 重叠；
##    房间节点/连线、当前房高亮 + 玩家相对位置、引魂灯与配对传送点亮/暗/锁闭图标、已连通配对虚线；
## 6) 打开任意全屏/模态 UI（行囊/暂停/灵盘/引魂灯/铸匠/盲女/对话/存档/GM/技能轮盘/处决/标题演出）自动隐藏小地图；
## 7) 切房与读档后双向传送点实体与小地图图标状态保持一致；
## 8) 序章→第一章 Boss 门禁锁未破坏 + 既有引魂灯 unlocked_teleport_ids 规则保持独立不变。
## 运行：godot --headless --path . --script res://tests/verify_v9_1_warps_minimap.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const OLD_SAVE_PATH: String = "user://inkfall_v9_1_old_save.json"
const VIEW_RECT: Rect2 = Rect2(0.0, 0.0, 480.0, 270.0)

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var st: Node = null
var ov: Node = null
var router: Node = null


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


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _backup_user_files() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_files() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if FileAccess.file_exists(OLD_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_SAVE_PATH))


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if FileAccess.file_exists(OLD_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_SAVE_PATH))


func _write_json(path: String, doc: Dictionary) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(doc, "  "))
		f.close()


func _interact_key() -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = 0
	e.keycode = KEY_E
	e.physical_keycode = KEY_E
	e.pressed = true
	return e


func _ctrl_rect(c: Control) -> Rect2:
	if c == null or not is_instance_valid(c):
		return Rect2()
	var sz: Vector2 = c.size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = c.get_combined_minimum_size()
	return Rect2(c.global_position, sz)


func _cancel_stop() -> void:
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0


func _open_room(room_id: String, reset: bool = true) -> Node:
	if reset:
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	# V9.7 门禁真理源：自动化测试直接打开第一章房间时视为序章已通关（序章房间保持未通关）
	if not str(room_id).begins_with("pro_"):
		gs.set("prologue_cleared", true)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	_cancel_stop()
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room) and not room.is_queued_for_deletion():
		room.queue_free()
	if current_scene != null and is_instance_valid(current_scene) and not current_scene.is_queued_for_deletion():
		current_scene.queue_free()
	current_scene = null
	await _frames(3)
	_cancel_stop()
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	gs.call("clear_pause_sources")
	if ov != null:
		ov.set("_is_playing_title", false)
		var title_root: Control = ov.get("_title_root") as Control
		if title_root != null:
			title_root.visible = false
		var ec: Node = ov.get("_exec_canvas") as Node
		if ec != null:
			ec.set("active", false)
			if ec is CanvasItem:
				(ec as CanvasItem).visible = false
	await _wait_real(0.08)
	_cancel_stop()


func _clear_enemies() -> void:
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _frames(2)


func _place_player_near(room: Node, wp: Node, dx: float) -> Node:
	var player: Node = room.get("player") as Node
	player.set("controls_enabled", false)
	player.call("clear_all_inputs")
	(player as Node2D).global_position = (wp as Node2D).global_position + Vector2(dx, 0.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	await _frames(4)
	return player


func _wait_transition_done() -> void:
	for _i in range(400):
		if not bool(router.get("is_transitioning")):
			break
		await process_frame
	await _frames(2)


func _landing_safe(room_id: String, land_x: float) -> bool:
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	if r.is_empty():
		return false
	var w: float = float(r.get("width", 0.0))
	if land_x < 24.0 or land_x > w - 24.0:
		return false
	if float(r.get("bridge_cliff_x", 0.0)) > 0.0:
		return false
	for g in (r.get("floor_gaps", []) as Array):
		var gap: Array = g as Array
		if gap.size() >= 2 and land_x >= float(gap[0]) - 16.0 and land_x <= float(gap[1]) + 16.0:
			return false
	return true


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	router = root.get_node("SceneRouter")
	_backup_user_files()
	_clean_user_files()
	_cancel_stop()

	await _test_1_data_layer()
	await _test_2_point_a_locked_refusal()
	await _test_3_point_b_activate_persist()
	await _test_4_bidirectional_warp()
	await _test_5_minimap_states()
	await _test_6_minimap_hidden_on_ui()
	await _test_7_minimap_no_overlap_chest()
	await _test_8_room_switch_and_reload_consistency()
	await _test_9_prologue_gate_and_lamp_rules()

	await _close_room(null)
	_cancel_stop()
	gs.call("start_new_journey")
	_restore_user_files()
	_cancel_stop()
	if _failures.is_empty():
		print("=== VERIFY_V9_1_WARPS_MINIMAP ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


# ==================== 1. 数据层 + 门禁校验 ====================
func _test_1_data_layer() -> void:
	print("--- 1. 数据层 paired_warp_points + DataLoader 索引/校验 + 初始锁闭态 ---")
	_check(FileAccess.file_exists("res://data/rooms.json"), "rooms.json 存在")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var raw_pairs: Array = doc.get("paired_warp_points", []) as Array
	_check(raw_pairs.size() >= 1, "rooms.json 顶层新增 paired_warp_points（%d 对）" % raw_pairs.size())
	var pair: Dictionary = raw_pairs[0] as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var pa: Dictionary = pair.get("point_a", {}) as Dictionary
	var pb: Dictionary = pair.get("point_b", {}) as Dictionary
	var schema_ok: bool = not pid.is_empty() and str(pair.get("chapter_id", "")) == "ch1" and not pa.is_empty() and not pb.is_empty()
	for k in ["room_id", "x", "y", "label", "landing_offset_x"]:
		if not pa.has(k) or not pb.has(k):
			schema_ok = false
			_failures.append("配对端点缺字段 %s" % k)
	_check(schema_ok, "配对 schema 完整：pair_id/chapter_id + point_a/point_b（room_id, x, y, label, landing_offset_x）")

	var ra: String = str(pa.get("room_id", ""))
	var rb: String = str(pb.get("room_id", ""))
	var pairs_dl: Array = dl.call("get_warp_pairs") as Array
	_check(pairs_dl.size() == raw_pairs.size() and not (dl.call("get_warp_pair", pid) as Dictionary).is_empty(), "DataLoader.get_warp_pairs / get_warp_pair 读取全部配对（%d 对）" % pairs_dl.size())
	var all_valid: bool = true
	for p_v in pairs_dl:
		if not bool(dl.call("validate_warp_pair", p_v as Dictionary)):
			all_valid = false
	_check(all_valid, "当前数据中全部配对通过 validate_warp_pair 校验")

	var a_list: Array = dl.call("get_warp_points_for_room", ra) as Array
	var b_list: Array = dl.call("get_warp_points_for_room", rb) as Array
	var a_ep: Dictionary = {}
	for ep_v in a_list:
		if str((ep_v as Dictionary).get("pair_id", "")) == pid and str((ep_v as Dictionary).get("end", "")) == "a":
			a_ep = ep_v as Dictionary
	var b_ep: Dictionary = {}
	for ep_v2 in b_list:
		if str((ep_v2 as Dictionary).get("pair_id", "")) == pid and str((ep_v2 as Dictionary).get("end", "")) == "b":
			b_ep = ep_v2 as Dictionary
	# V9.2：ch1_01 / ch1_03 除 V9.1 驿道-古渡对外还挂旧捷径替换的石碑端点（各 2 个），按 pair_id 取回校验
	_check(not a_ep.is_empty() and not b_ep.is_empty() and a_list.size() >= 1 and b_list.size() >= 1,
		"两端房间挂出配对 %s 的实体端点（%s 共 %d 端点 / %s 共 %d 端点）" % [pid, ra, a_list.size(), rb, b_list.size()])
	_check(str(a_ep.get("end", "")) == "a" and str(a_ep.get("target_room", "")) == rb and str(b_ep.get("end", "")) == "b" and str(b_ep.get("target_room", "")) == ra,
		"get_warp_points_for_room 双端互指：a→%s / b→%s" % [rb, ra])
	_check(is_equal_approx(float(a_ep.get("x", 0.0)), float(pa["x"])) and is_equal_approx(float(b_ep.get("x", 0.0)), float(pb["x"]))
		and is_equal_approx(float(a_ep.get("landing_offset_x", 0.0)), float(pa["landing_offset_x"])) and is_equal_approx(float(b_ep.get("landing_offset_x", 0.0)), float(pb["landing_offset_x"]))
		and is_equal_approx(float(a_ep.get("target_landing_offset_x", 0.0)), float(pb["landing_offset_x"])) and is_equal_approx(float(b_ep.get("target_landing_offset_x", 0.0)), float(pa["landing_offset_x"])),
		"端点坐标 / 落点偏移 landing_offset_x 与数据一致（a 落点偏移 %.0f / b 落点偏移 %.0f）" % [float(a_ep.get("landing_offset_x", 0.0)), float(b_ep.get("landing_offset_x", 0.0))])
	_check(str(a_ep.get("label", "")) == str(pa["label"]) and str(b_ep.get("label", "")) == str(pb["label"])
		and str(a_ep.get("target_label", "")) == str(pb["label"]) and str(b_ep.get("target_label", "")) == str(pa["label"]),
		"两端提示名 label 与互指目标正确（%s ↔ %s）" % [str(a_ep.get("label", "")), str(b_ep.get("label", ""))])

	# V9.2 契约：全图原 3 条捷径铁门统一替换为同章内成对传送石碑（pro_03 序章内部；ch1_01↔camp；ch1_03↔ch1_02）
	var legacy_pairs: Array = ["pro_03_duanbi_pair", "ch1_01_lamp_pair", "ch1_03_ferry_pair"]
	var legacy_ok: bool = true
	for lpid_v in legacy_pairs:
		var lpair: Dictionary = dl.call("get_warp_pair", str(lpid_v)) as Dictionary
		if lpair.is_empty():
			legacy_ok = false
			continue
		var lra: String = str((lpair.get("point_a", {}) as Dictionary).get("room_id", ""))
		var lrb: String = str((lpair.get("point_b", {}) as Dictionary).get("room_id", ""))
		if str(dl.call("get_room_chapter_id", lra)) != str(dl.call("get_room_chapter_id", lrb)):
			legacy_ok = false
	_check(legacy_ok, "原 3 条捷径铁门全部替换为同章内成对传送石碑（pro_03 序章内部 / ch1_01↔camp / ch1_03↔ch1_02）")
	var no_gates_ok: bool = true
	for rid_chk in ["pro_01", "pro_02", "pro_03", "pro_04", "camp_temple", "ch1_01", "ch1_02", "ch1_03", "ch1_04"]:
		var rdoc: Dictionary = dl.call("get_room", rid_chk) as Dictionary
		if rdoc.has("shortcut_gates") and not (rdoc.get("shortcut_gates", []) as Array).is_empty():
			no_gates_ok = false
		for ep_c in (dl.call("get_warp_points_for_room", rid_chk) as Array):
			var ca_ep: String = str(dl.call("get_room_chapter_id", rid_chk))
			var cb_ep: String = str(dl.call("get_room_chapter_id", str((ep_c as Dictionary).get("target_room", ""))))
			if ca_ep != cb_ep:
				no_gates_ok = false
	_check(no_gates_ok, "rooms.json 无旧 shortcut_gates 残留；全部石碑端点半径同章（零跨序章↔第一章）")
	var pro_empty: bool = true
	for rid_chk2 in ["pro_01", "pro_04", "ch1_04"]:
		if not (dl.call("get_warp_points_for_room", rid_chk2) as Array).is_empty():
			pro_empty = false
			_failures.append("非配对房间出现端点: %s" % rid_chk2)
	_check(pro_empty, "pro_01/pro_04/ch1_04 无任何配对传送实体（序章 pro_04 Boss 房零传送）")
	_check(str(dl.call("get_room_chapter_id", ra)) == "ch1" and str(dl.call("get_room_chapter_id", rb)) == "ch1"
		and not bool(dl.call("is_prologue_room", ra)) and not bool(dl.call("is_prologue_room", rb)),
		"V9.1 配对两端均位于第一章 ch1，绝不触碰序章 ch0_prologue")

	# 非法配对：跨序章↔第一章 / 同房自连 / 缺字段 / chapter_id 不符
	var fake_cross_ab: Dictionary = {"pair_id": "fake_pro_to_ch1", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "pro_04", "x": 66, "y": 230, "label": "a", "landing_offset_x": 10}, "point_b": {"room_id": "camp_temple", "x": 188, "y": 230, "label": "b", "landing_offset_x": 10}}
	var fake_cross_ba: Dictionary = {"pair_id": "fake_ch1_to_pro", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "camp_temple", "x": 188, "y": 230, "label": "a", "landing_offset_x": 10}, "point_b": {"room_id": "pro_03", "x": 1806, "y": 230, "label": "b", "landing_offset_x": 10}}
	var fake_same: Dictionary = {"pair_id": "fake_same_room", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "ch1_01", "x": 400, "y": 230, "label": "a", "landing_offset_x": 10}, "point_b": {"room_id": "ch1_01", "x": 900, "y": 230, "label": "b", "landing_offset_x": 10}}
	var fake_missing: Dictionary = {"pair_id": "fake_missing", "chapter_id": "ch1", "point_a": {"room_id": "ch1_01", "x": 400, "y": 230}, "point_b": {"room_id": "ch1_03", "x": 150, "y": 230, "label": "b", "landing_offset_x": 10}}
	var fake_ch_mismatch: Dictionary = {"pair_id": "fake_ch_mismatch", "chapter_id": "ch0_prologue", "label": "x", "point_a": {"room_id": "ch1_01", "x": 400, "y": 230, "label": "a", "landing_offset_x": 10}, "point_b": {"room_id": "ch1_03", "x": 150, "y": 230, "label": "b", "landing_offset_x": 10}}
	var fake_unknown: Dictionary = {"pair_id": "fake_unknown_room", "chapter_id": "ch1", "label": "x", "point_a": {"room_id": "ch1_01", "x": 400, "y": 230, "label": "a", "landing_offset_x": 10}, "point_b": {"room_id": "ch9_99", "x": 150, "y": 230, "label": "b", "landing_offset_x": 10}}
	_check(not bool(dl.call("validate_warp_pair", fake_cross_ab)), "validate_warp_pair 拒绝跨序章→第一章非法配对（pro_04↔camp_temple）")
	_check(not bool(dl.call("validate_warp_pair", fake_cross_ba)), "validate_warp_pair 拒绝跨第一章→序章非法配对（camp_temple↔pro_03）")
	_check(not bool(dl.call("validate_warp_pair", fake_same)) and not bool(dl.call("validate_warp_pair", fake_missing))
		and not bool(dl.call("validate_warp_pair", fake_ch_mismatch)) and not bool(dl.call("validate_warp_pair", fake_unknown)),
		"validate_warp_pair 拒绝同房自连 / 缺字段 / chapter_id 不符 / 未知房间")

	_check(not bool(gs.call("is_warp_passage_allowed", "pro_04", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "camp_temple", "pro_03"))
		and bool(gs.call("is_warp_passage_allowed", "pro_01", "pro_02")) and bool(gs.call("is_warp_passage_allowed", ra, rb)),
		"is_warp_passage_allowed：任何序章↔第一章硬拒；同章内部（含序章 pro_01↔pro_02 / 第一章）允许")

	# 新档初始状态：配对锁闭 + 引魂灯规则独立
	gs.call("start_new_journey", "pro_01")
	_check((gs.get("unlocked_warp_pairs") as Dictionary).is_empty() and (gs.get("unlocked_teleport_ids") as Dictionary).is_empty(),
		"新档 unlocked_warp_pairs / unlocked_teleport_ids 均为空（不预解锁）")
	_check(bool(gs.call("is_warp_pair_valid", pid)) and not bool(gs.call("is_warp_pair_unlocked", pid)), "配对默认有效但未连通")
	var wst: Dictionary = gs.call("get_warp_pair_status", pid) as Dictionary
	_check(not bool(wst.get("unlocked", true)) and str(wst.get("reason", "")) == "需先激活后方石碑", "初始状态 reason=需先激活后方石碑")
	gs.call("set_current_room", ra)
	_check(not bool(gs.call("request_warp_pair", pid, "a")) and str(gs.get("last_warp_blocked_reason")) == "需先激活后方石碑" and str(gs.get("current_room_id")) == ra,
		"未激活 point_b 前 request_warp_pair(a) 拒传且原因=需先激活后方石碑，房间不变")
	_check(not bool(gs.call("request_warp_pair", pid, "b")) and str(gs.get("current_room_id")) == ra, "从错误端点（当前不在 b 房）请求同样被拒绝")
	_check(not bool(gs.call("unlock_warp_pair", "nonexistent_pair_xyz")) and not bool(gs.call("unlock_warp_pair", "fake_pro_to_ch1")), "不存在的 / 伪造跨序章 pair_id 不可解锁")
	_check(not bool(gs.call("get_warp_pair_status", "fake_pro_to_ch1").get("valid", true)), "伪造 pair 状态 valid=false")


# ==================== 2. point_a 未开启前：暗淡锁闭 + 仅提示 + 拒传 ====================
func _test_2_point_a_locked_refusal() -> void:
	print("--- 2. 实体 point_a：未开启前暗淡锁闭、靠近仅提示需先激活后方石碑、按 E 不可传送 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var pa: Dictionary = pair.get("point_a", {}) as Dictionary
	var pb: Dictionary = pair.get("point_b", {}) as Dictionary
	var ra: String = str(pa.get("room_id", ""))
	var room: Node = await _open_room(ra)
	await _clear_enemies()
	var pts: Array = room.get("paired_warp_points") as Array
	var wp: Node = room.call("get_paired_warp_point", pid, "a") as Node
	_check(not pts.is_empty() and wp != null, "ch1_01 场景挂出配对 %s 的 point_a 实体（本房共 %d 个石碑端点）" % [pid, pts.size()])
	if wp == null:
		await _close_room(room)
		return
	_check(str(wp.get("pair_id")) == pid and str(wp.get("warp_end")) == "a"
		and (wp as Node2D).global_position.is_equal_approx(Vector2(float(pa["x"]), float(pa["y"]))),
		"point_a 实体落位 (%d,%d)，pair_id/warp_end 数据一致" % [int(pa["x"]), int(pa["y"])])
	var spr: Sprite2D = wp.call("get_sprite") as Sprite2D
	_check(spr != null and spr.visible and spr.texture != null and spr.texture.resource_path.ends_with("warp_stele_locked.png") and str(wp.call("get_visual_state")) == "locked",
		"未连通 point_a 使用清晰可见的暗淡锁闭态像素石碑（warp_stele_locked.png）")
	_check(not bool(wp.call("is_lit")) and not (wp.call("get_point_light") as PointLight2D).visible and not bool((wp.call("get_ember_particles") as CPUParticles2D).emitting),
		"未连通态暖琥珀点光/余烬关闭（非点亮态），但石碑实体非隐形")
	var hint_panel: Control = wp.call("get_hint_panel") as Control
	_check(not bool(wp.call("is_player_near")) and hint_panel != null and not hint_panel.visible, "远离时不显示交互提示")
	var player: Node = await _place_player_near(room, wp, -24.0)
	_check(bool(wp.call("is_player_near")) and hint_panel.visible, "玩家靠近 point_a 自动显示交互提示")
	_check(str(wp.call("get_hint_text")) == "需先激活后方石碑", "未连通 point_a 提示文本=「需先激活后方石碑」（实际：%s）" % str(wp.call("get_hint_text")))
	var before_room: String = str(gs.get("current_room_id"))
	room.call("handle_modal_input", _interact_key())
	await _frames(3)
	_check(str(gs.get("current_room_id")) == before_room and not bool(gs.call("is_warp_pair_unlocked", pid)) and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty(),
		"按 E 交互：未开启前无法传送，pair 仍锁闭，房间不变")
	_check(str(wp.call("get_last_interact_message")) == "需先激活后方石碑", "拒绝交互并记录提示「需先激活后方石碑」")
	_check((player as Node2D).global_position.is_equal_approx((wp as Node2D).global_position + Vector2(-24.0, 0.0)), "拒传后玩家位置未被瞬移")
	_check((room.call("get_paired_warp_point", pid, "a") as Node) == wp and room.call("get_paired_warp_point", pid, "b") == null, "get_paired_warp_point 端点查询正确")
	_check((player as Node2D).global_position.x > 0.0 and (player as Node2D).global_position.x < float((dl.call("get_room", ra) as Dictionary).get("width", 1.0)), "测试夹具：玩家位于可走地面")
	await _close_room(room)


# ==================== 3. point_b 开启 → 持久化 + 旧档兼容 ====================
func _test_3_point_b_activate_persist() -> void:
	print("--- 3. 实体 point_b：按 E 开启 → 永久写入 unlocked_warp_pairs/存档；旧档兼容/双源互齐 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var pa: Dictionary = pair.get("point_a", {}) as Dictionary
	var pb: Dictionary = pair.get("point_b", {}) as Dictionary
	var ra: String = str(pa.get("room_id", ""))
	var rb: String = str(pb.get("room_id", ""))
	var room: Node = await _open_room(rb)
	await _clear_enemies()
	var pts: Array = room.get("paired_warp_points") as Array
	var wp: Node = room.call("get_paired_warp_point", pid, "b") as Node
	_check(not pts.is_empty() and wp != null and str(wp.get("warp_end")) == "b", "ch1_03 场景挂出配对 %s 的 point_b 后侧解锁端实体（本房共 %d 个石碑端点）" % [pid, pts.size()])
	if wp == null:
		await _close_room(room)
		return
	var spr: Sprite2D = wp.call("get_sprite") as Sprite2D
	_check(spr != null and spr.visible and spr.texture != null and spr.texture.resource_path.ends_with("warp_stele_locked.png") and str(wp.call("get_visual_state")) == "locked",
		"开启前 point_b 同为清晰可见的暗淡锁闭态石碑（两端均进场景，非单侧实体）")
	var player: Node = await _place_player_near(room, wp, 24.0)
	_check(bool(wp.call("is_player_near")), "玩家靠近 point_b 生效")
	var glyph: String = str(ics.call("get_action_glyph", "interact"))
	_check(str(wp.call("get_hint_text")) == "%s 激活石碑 · %s" % [glyph, str(pb["label"])], "未开启 point_b 提示按交互键激活石碑（%s）" % str(wp.call("get_hint_text")))
	_check(bool(gs.call("can_save_now").get("ok", false)), "开启瞬间处于可落盘状态（非战斗/非 Boss 战）")
	room.call("handle_modal_input", _interact_key())
	await _frames(3)
	_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false)),
		"按 E 开启 point_b：pair_id 永久写入 GameState.unlocked_warp_pairs")
	_check(bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)), "同步登记 consumed_world_ids[\"warp:<pair_id>\"] 兼容持久")
	_check(str(wp.call("get_visual_state")) == "lit" and spr.texture != null and spr.texture.resource_path.ends_with("warp_stele_lit.png"),
		"开启后 point_b 切换暖琥珀点亮贴图（warp_stele_lit.png）")
	_check((wp.call("get_point_light") as PointLight2D).visible and bool((wp.call("get_ember_particles") as CPUParticles2D).emitting), "开启后暖琥珀呼吸点光 + 余烬粒子点亮")
	_check(str(wp.call("get_last_interact_message")) == "传送点已连通" and str(wp.call("get_hint_text")).contains("传送"), "开启后提示升级为可传送（%s）" % str(wp.call("get_hint_text")))
	_check(not bool(gs.call("is_teleport_unlocked", ra)) and not bool(gs.call("is_teleport_unlocked", rb)), "与引魂灯规则独立：配对解锁不污染 unlocked_teleport_ids")
	_check(not bool(gs.call("unlock_warp_pair", pid)), "重复开启同一 pair 幂等返回 false")

	# 存档 JSON 落盘
	var save_path: String = str(gs.call("get_active_save_path"))
	var save_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(save_path)) as Dictionary
	_check(bool((save_doc.get("unlocked_warp_pairs", {}) as Dictionary).get(pid, false)) and bool((save_doc.get("consumed_world_ids", {}) as Dictionary).get("warp:%s" % pid, false)),
		"存档 JSON 同时落盘 unlocked_warp_pairs 与 consumed_world_ids(warp:<pair_id>)")
	# 内存抹掉后读档恢复
	(gs.get("unlocked_warp_pairs") as Dictionary).clear()
	(gs.get("consumed_world_ids") as Dictionary).erase("warp:%s" % pid)
	_check(bool(gs.call("load_game", save_path)) and bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false)),
		"读档后 pair 永久解锁状态保持（unlocked_warp_pairs 还原）")
	_check((gs.get("unlocked_warp_pairs") as Dictionary).size() == 1 and (gs.get("unlocked_teleport_ids") as Dictionary).is_empty(), "读档后配对集合与引魂灯集合互不串扰")

	# 旧档兼容：无 unlocked_warp_pairs 字段
	var old_doc: Dictionary = {"version": 5, "difficulty_id": "normal", "current_room_id": rb, "current_chapter_id": "ch1", "visited_rooms": {ra: true, rb: true}, "unlocked_teleport_ids": {}, "consumed_world_ids": {}}
	_write_json(OLD_SAVE_PATH, old_doc)
	_check(bool(gs.call("load_game", OLD_SAVE_PATH)) and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty() and not bool(gs.call("is_warp_pair_unlocked", pid)) and not bool(gs.get("has_pending_warp_landing")),
		"旧档缺 unlocked_warp_pairs 字段自动兼容为空集合（不凭空解锁）")
	# 仅 consumed_world_ids 单源记录 → 读档自动补齐 unlocked_warp_pairs
	var legacy2: Dictionary = old_doc.duplicate(true)
	legacy2["consumed_world_ids"] = {"warp:%s" % pid: true}
	_write_json(OLD_SAVE_PATH, legacy2)
	_check(bool(gs.call("load_game", OLD_SAVE_PATH)) and bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false)),
		"仅 consumed_world_ids 单源记录时读档自动补齐 unlocked_warp_pairs（双源互齐）")
	# 仅 unlocked_warp_pairs 单源记录 → 读档自动补齐 consumed_world_ids
	var legacy3: Dictionary = old_doc.duplicate(true)
	legacy3["unlocked_warp_pairs"] = {pid: true}
	_write_json(OLD_SAVE_PATH, legacy3)
	_check(bool(gs.call("load_game", OLD_SAVE_PATH)) and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
		"仅 unlocked_warp_pairs 单源记录时读档自动补齐 consumed_world_ids（双源互齐）")
	# 存档里的伪造跨序章条目读档被剔除
	var legacy4: Dictionary = old_doc.duplicate(true)
	legacy4["unlocked_warp_pairs"] = {"fake_pro_to_ch1": true}
	_write_json(OLD_SAVE_PATH, legacy4)
	_check(bool(gs.call("load_game", OLD_SAVE_PATH)) and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty(), "存档中伪造/跨序章 pair_id 读档被剔除")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_SAVE_PATH))
	_check((player as Node2D).global_position.x > 0.0, "测试夹具：玩家仍存于场景")
	await _close_room(room)


# ==================== 4. 解锁后 A↔B 双向互传（真实 E + SceneRouter 过渡 + 落点 + 短无敌） ====================
func _test_4_bidirectional_warp() -> void:
	print("--- 4. 双向互传：A→B / B→A 真实交互键 + 淡入淡出 + 安全落点 + ~0.45s 短无敌 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var pa: Dictionary = pair.get("point_a", {}) as Dictionary
	var pb: Dictionary = pair.get("point_b", {}) as Dictionary
	var ra: String = str(pa.get("room_id", ""))
	var rb: String = str(pb.get("room_id", ""))
	var glyph: String = str(ics.call("get_action_glyph", "interact"))
	var land_b_x: float = float(pb["x"]) + float(pb["landing_offset_x"])
	var land_a_x: float = float(pa["x"]) + float(pa["landing_offset_x"])

	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	_check(bool(gs.call("unlock_warp_pair", pid, true)) and bool(gs.call("is_warp_pair_unlocked", pid)), "夹具：在 point_b 侧解锁 pair（真实流程见第 3 节）")

	# ---- A → B ----
	var room_1: Node = await _open_room(ra, false)
	await _clear_enemies()
	var wp_a: Node = room_1.call("get_paired_warp_point", pid, "a") as Node
	_check(wp_a != null and str(wp_a.call("get_visual_state")) == "lit", "解锁后 ch1_01 point_a 自动点亮")
	var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D
	_check(spr_a != null and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_lit.png") and (wp_a.call("get_point_light") as PointLight2D).visible,
		"point_a 点亮态：暖琥珀贴图 + 呼吸点光")
	await _place_player_near(room_1, wp_a, -24.0)
	_check(str(wp_a.call("get_hint_text")) == "%s 传送 · %s" % [glyph, str(pb["label"])], "已连通 point_a 提示传送至另一端（%s）" % str(wp_a.call("get_hint_text")))
	room_1.call("handle_modal_input", _interact_key())
	room_1.queue_free()
	await _wait_transition_done()
	var room_2: Node = current_scene
	_check(room_2 != null and is_instance_valid(room_2) and room_2.name == "StageScene" and str(gs.get("current_room_id")) == rb,
		"A→B：按 E 经 SceneRouter 水墨淡入淡出切至 ch1_03（%s）" % str(gs.get("current_room_id")))
	if room_2 == null:
		return
	await _frames(2)
	var p2: Node = room_2.get("player") as Node
	var pos_b: Vector2 = (p2 as Node2D).global_position
	_check(absf(pos_b.x - land_b_x) <= 2.0 and absf(pos_b.y - 230.0) <= 6.0, "A→B 落点精准=point_b.x+landing_offset_x（实际 %s，预期 x=%.1f）" % [str(pos_b), land_b_x])
	_check(_landing_safe(rb, land_b_x), "B 落点避开墙体/悬崖/裂隙（x=%.1f 位于可走地面）" % land_b_x)
	_check(bool(p2.call("is_invulnerable")) and float(p2.call("get_invulnerability_remaining")) > 0.20 and float(p2.call("get_invulnerability_remaining")) <= 0.50,
		"落地淡入后自带 ~0.45s 短无敌（剩余 %.2fs）" % float(p2.call("get_invulnerability_remaining")))
	var hp_before: int = int(gs.get("current_hp"))
	var hit_accepted: bool = bool(p2.call("take_hit", 20, pos_b.x - 30.0, null, false))
	_check(not hit_accepted and int(gs.get("current_hp")) == hp_before, "落点短无敌期间真实免疫受击（take_hit 被拒，HP 不变）")
	var wp_b: Node = room_2.call("get_paired_warp_point", pid, "b") as Node
	_check(wp_b != null and str(wp_b.call("get_visual_state")) == "lit" and (wp_b.call("get_point_light") as PointLight2D).visible, "切房后 ch1_03 point_b 仍保持暖琥珀点亮态")

	# ---- B → A ----
	await _clear_enemies()
	await _place_player_near(room_2, wp_b, 24.0)
	_check(bool(wp_b.call("is_player_near")) and str(wp_b.call("get_hint_text")) == "%s 传送 · %s" % [glyph, str(pa["label"])],
		"已连通 point_b 提示传送回另一端（%s）" % str(wp_b.call("get_hint_text")))
	room_2.call("handle_modal_input", _interact_key())
	await _wait_transition_done()
	var room_3: Node = current_scene
	_check(room_3 != null and is_instance_valid(room_3) and room_3 != room_2 and room_3.name == "StageScene" and str(gs.get("current_room_id")) == ra,
		"B→A：按 E 经 SceneRouter 淡入淡出切回 ch1_01（%s）" % str(gs.get("current_room_id")))
	if room_3 == null:
		return
	await _frames(2)
	var p3: Node = room_3.get("player") as Node
	var pos_a: Vector2 = (p3 as Node2D).global_position
	_check(absf(pos_a.x - land_a_x) <= 2.0 and absf(pos_a.y - 230.0) <= 6.0, "B→A 落点精准=point_a.x+landing_offset_x（实际 %s，预期 x=%.1f）" % [str(pos_a), land_a_x])
	_check(_landing_safe(ra, land_a_x) and bool(p3.call("is_invulnerable")) and float(p3.call("get_invulnerability_remaining")) > 0.20,
		"A 落点安全且自带短无敌（剩余 %.2fs）" % float(p3.call("get_invulnerability_remaining")))
	var wp_a3: Node = room_3.call("get_paired_warp_point", pid, "a") as Node
	_check(wp_a3 != null and str(wp_a3.call("get_visual_state")) == "lit" and (room_3.call("get_paired_warp_point", pid, "b") == null),
		"传回 ch1_01 后 point_a 保持点亮（且本房只有 a 端实体，无重复）")
	var mm3: Node = (room_3.get("hud") as Node).call("get_minimap") as Node
	await _frames(2)
	_check(str(mm3.call("get_current_room_highlight")) == ra and str(mm3.call("get_warp_state", pid, "a")) == "lit" and str(mm3.call("get_warp_state", pid, "b")) == "lit",
		"传送落地后小地图当前房高亮与两端亮标即时同步")
	await _close_room(room_3)


# ==================== 5. 小地图展示语义 ====================
func _test_5_minimap_states() -> void:
	print("--- 5. 小地图：尺寸/安全区/节点连线/当前房高亮+相对位置/引魂灯与传送点状态 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var ra: String = str((pair.get("point_a", {}) as Dictionary)["room_id"])
	var rb: String = str((pair.get("point_b", {}) as Dictionary)["room_id"])
	var room: Node = await _open_room("camp_temple")
	var hud: Node = room.get("hud") as Node
	var mm: Node = hud.call("get_minimap") as Node
	_check(mm != null and mm is Control, "GameHud 挂载 MiniMapWidget")
	if mm == null:
		await _close_room(room)
		return
	var mm_c: Control = mm as Control
	_check(mm_c.mouse_filter == Control.MOUSE_FILTER_IGNORE, "小地图整体 mouse_filter=IGNORE，不阻挡鼠标挥砍")
	var bg: Panel = mm.get("_bg") as Panel
	_check(bg != null and bg.has_theme_stylebox_override("panel") and str(bg.get_meta("ink_ui_skin", "")) == UiThemeFactory.SKIN_ID and str(bg.get_meta("ink_ui_variant", "")) == "inset",
		"小地图底框采用 ui-indie-kit 暗墨细铜框 inset 九宫格风格（ink_ui_skin=%s）" % str(bg.get_meta("ink_ui_skin", "")))
	_check(bg != null and bg.modulate.a < 1.0, "小地图为半透明水墨底（底框 alpha=%.2f）" % (bg.modulate.a if bg != null else 1.0))
	var mm_rect: Rect2 = mm.call("get_minimap_rect") as Rect2
	_check(mm_rect.size.is_equal_approx(Vector2(104.0, 54.0)), "小地图尺寸紧凑克制 104×54 逻辑像素（%s）" % str(mm_rect.size))
	_check(VIEW_RECT.encloses(mm_rect) and mm_rect.position.is_equal_approx(Vector2(372.0, 4.0)) and mm_rect.end.x <= 476.0 and mm_rect.position.y <= 4.0,
		"V9.2 小地图贴右上边缘（x=372,y=4，右边距 4px）（%s）" % str(mm_rect.position))

	# 与顶行 HUD / 血条 / 景名 / 葫芦 / 技能槽 / 提示条均不重叠
	var overlap_names: Array[String] = []
	var top_lbls: Array = [hud.get("_lore_label"), hud.get("_loot_label"), hud.get("_mute_label"), hud.get("_difficulty_label"), hud.get("_room_label")]
	for lv in top_lbls:
		var lc: Control = lv as Control
		if lc != null and mm_rect.intersects(_ctrl_rect(lc)):
			overlap_names.append(lc.name)
	var gourd_badge: Control = hud.find_child("GourdBadge", true, false) as Control
	var toast_panel: Control = hud.get("_toast_panel") as Control
	var skill_badges: Array = hud.get("_skill_badges") as Array
	var skill_row: Control = (skill_badges[0] as Control).get_parent() as Control if not skill_badges.is_empty() else null
	var guide: Control = hud.get("_prologue_guide_panel") as Control
	var res_strip: Control = hud.find_child("ResourceStrip", true, false) as Control
	for pair_ctl in [[gourd_badge, "葫芦"], [toast_panel, "底部提示条"], [skill_row, "技能槽"], [guide, "序章微引导"], [res_strip, "资源小条"]]:
		var cc: Control = pair_ctl[0] as Control
		if cc != null and mm_rect.intersects(_ctrl_rect(cc)):
			overlap_names.append(str(pair_ctl[1]))
	_check(overlap_names.is_empty(), "小地图与顶行 HUD（残卷/行囊/[M]音/难度/景名）/葫芦/提示条/技能槽/序章微引导均不重叠（重叠项：%s）" % str(overlap_names))

	# 章节房间节点与连线
	var nodes: Array = mm.call("get_room_nodes") as Array
	_check(nodes.size() == 5 and str((nodes[0] as Dictionary)["room_id"]) == "camp_temple" and str((nodes[4] as Dictionary)["room_id"]) == "ch1_04",
		"小地图显示当前章节 5 个房间节点（camp_temple → ch1_01..ch1_04）")
	var chain_linked: bool = true
	for i in range(nodes.size() - 1):
		var na: Dictionary = nodes[i] as Dictionary
		var nb: Dictionary = nodes[i + 1] as Dictionary
		if str(na.get("right_room", "")) != str(nb.get("room_id", "")):
			chain_linked = false
	_check(chain_linked, "房间节点按 rooms.json 左右通路互为邻接连线（camp_temple↔ch1_01↔ch1_02↔ch1_03↔ch1_04）")
	_check(str(mm.call("get_current_room_highlight")) == "camp_temple" and bool((mm.call("get_room_node", "camp_temple") as Dictionary)["is_current"]),
		"玩家当前所在房间高亮标记为 camp_temple")
	var node_camp: Dictionary = mm.call("get_room_node", "camp_temple") as Dictionary
	var node_ch1_01: Dictionary = mm.call("get_room_node", "ch1_01") as Dictionary
	_check(bool(node_camp["visited"]) and not bool(node_ch1_01["visited"]), "已探索 camp_temple 亮显；未到达 ch1_01 呈未探索暗格")

	# 玩家相对位置标记
	var player: Node = room.get("player") as Node
	player.set("controls_enabled", false)
	(player as Node2D).global_position = Vector2(240.0, 230.0)
	await _frames(4)
	var pm: Dictionary = mm.call("get_player_marker") as Dictionary
	var camp_rect: Rect2 = node_camp["rect"] as Rect2
	var expected_rel: float = 240.0 / 480.0
	_check(str(pm.get("room_id", "")) == "camp_temple" and absf(float(pm.get("rel_x", -1.0)) - expected_rel) < 0.05
		and camp_rect.grow(1.0).has_point(pm.get("pos", Vector2.ZERO) as Vector2),
		"玩家相对位置脉动圆点落在当前房节点内（rel_x=%.2f，预期 %.2f）" % [float(pm.get("rel_x", -1.0)), expected_rel])
	(player as Node2D).global_position = Vector2(60.0, 230.0)
	await _frames(4)
	var pm2: Dictionary = mm.call("get_player_marker") as Dictionary
	_check(absf(float(pm2.get("rel_x", -1.0)) - 60.0 / 480.0) < 0.05, "玩家房内左右移动，小地图相对位置标记同步（rel_x=%.2f）" % float(pm2.get("rel_x", -1.0)))
	(player as Node2D).global_position = Vector2(240.0, 230.0)
	await _frames(3)

	# 引魂灯状态：已解锁 vs 未解锁
	_check(str(mm.call("get_lamp_state", "camp_temple")) == "lit" and str(mm.call("get_lamp_state", "ch1_02")) == "locked" and str(mm.call("get_lamp_state", "ch1_04")) == "locked",
		"引魂灯图标：已到达解锁 camp_temple=暖琥珀亮标；未解锁 ch1_02/ch1_04 前哨灯台=暗灰锁闭标")
	_check(str(mm.call("get_lamp_state", "ch1_01")) == "none" and str(mm.call("get_lamp_state", "ch1_03")) == "none", "无灯房间不显示引魂灯图标")
	# 未解锁的配对传送点：两端暗灰锁闭标、无连线
	_check(str(mm.call("get_warp_state", pid, "a")) == "locked" and str(mm.call("get_warp_state", pid, "b")) == "locked", "未解锁时两端配对传送图标均为暗灰锁闭小标")
	_check((mm.call("get_pair_links") as Array).is_empty(), "未解锁时不绘制配对连通虚线")
	var wa: Array = (mm.call("get_room_node", ra) as Dictionary).get("warps", []) as Array
	var wb: Array = (mm.call("get_room_node", rb) as Dictionary).get("warps", []) as Array
	var wa_pair_n: int = 0
	var wb_pair_n: int = 0
	var wab_locked: bool = true
	for wv in wa:
		if str((wv as Dictionary).get("pair_id", "")) == pid:
			wa_pair_n += 1
			if str((wv as Dictionary).get("state", "")) != "locked":
				wab_locked = false
	for wv2 in wb:
		if str((wv2 as Dictionary).get("pair_id", "")) == pid:
			wb_pair_n += 1
			if str((wv2 as Dictionary).get("state", "")) != "locked":
				wab_locked = false
	_check(wa_pair_n == 1 and wb_pair_n == 1 and wab_locked,
		"两端房间节点均挂出配对 %s 传送点标记状态（locked）" % pid)

	# 仅到达前侧 point_a：仍锁闭（已到达但未连通）
	gs.call("set_current_room", ra)
	await _frames(4)
	_check(str(mm.call("get_current_room_highlight")) == ra and bool((mm.call("get_room_node", ra) as Dictionary)["visited"]), "切至 ch1_01 后当前房高亮随之切换，且已到达房间标记为已探索")
	_check(str(mm.call("get_warp_state", pid, "a")) == "locked" and str(mm.call("get_warp_state", pid, "b")) == "locked", "仅到达前侧 point_a、未开 point_b：两端仍暗灰锁闭")
	_check(str(mm.call("get_lamp_state", "ch1_02")) == "locked", "未到达的 ch1_02 前哨灯保持暗灰锁闭")

	# 到达后侧 point_b 并解锁 → 两端亮标 + 配对虚线
	gs.call("set_current_room", rb)
	gs.call("unlock_warp_pair", pid, true)
	await _frames(4)
	_check(str(mm.call("get_current_room_highlight")) == rb, "当前房高亮切至 ch1_03")
	_check(str(mm.call("get_warp_state", pid, "a")) == "lit" and str(mm.call("get_warp_state", pid, "b")) == "lit", "激活 point_b 后两端配对传送图标均转为暖琥珀亮标")
	var links: Array = mm.call("get_pair_links") as Array
	_check(links.size() == 1 and str((links[0] as Dictionary)["pair_id"]) == pid and str((links[0] as Dictionary)["a_room"]) == ra and str((links[0] as Dictionary)["b_room"]) == rb,
		"已连通配对绘制两端细虚线配对连通（%d 条）" % links.size())
	if not links.is_empty():
		var lf: Vector2 = (links[0] as Dictionary).get("from", Vector2.ZERO) as Vector2
		var lt: Vector2 = (links[0] as Dictionary).get("to", Vector2.ZERO) as Vector2
		_check(lf.x < lt.x and lf.y > 34.0 and lt.y > 34.0, "配对虚线两端落在两端房间节点下方图标位（%s → %s）" % [str(lf), str(lt)])
	# 到达 ch1_02 前哨灯 → 该灯图标转暖琥珀亮标
	gs.call("set_current_room", "ch1_02")
	await _frames(4)
	_check(str(mm.call("get_lamp_state", "ch1_02")) == "lit" and str(mm.call("get_lamp_state", "ch1_04")) == "locked", "到达 ch1_02 前哨灯台后其引魂灯图标点亮（ch1_04 仍未解锁暗灰）")

	# 序章章节小地图
	gs.call("start_new_journey", "pro_01")
	await _frames(4)
	var pn: Array = mm.call("get_room_nodes") as Array
	_check(pn.size() == 4 and str((pn[0] as Dictionary)["room_id"]) == "pro_01" and str((pn[3] as Dictionary)["room_id"]) == "pro_04", "序章章节小地图显示 4 个序章房间节点（pro_01..pro_04）")
	_check(str(mm.call("get_lamp_state", "pro_04")) == "locked" and str(mm.call("get_lamp_state", "pro_01")) == "none" and (mm.call("get_pair_links") as Array).is_empty()
		and str(mm.call("get_warp_state", "pro_03_duanbi_pair", "a")) == "locked" and str(mm.call("get_warp_state", "pro_03_duanbi_pair", "b")) == "locked",
		"序章 pro_04 前哨灯未到达=暗灰标；序章内部石碑对未激活=两端暗灰锁闭且无连线")
	gs.call("set_current_room", "pro_04")
	await _frames(4)
	_check(str(mm.call("get_lamp_state", "pro_04")) == "lit" and str(mm.call("get_current_room_highlight")) == "pro_04", "到达 pro_04 后前哨灯图标亮起且当前房高亮正确")
	await _close_room(room)


# ==================== 6. 全屏/模态 UI 自动隐藏小地图 ====================
func _test_6_minimap_hidden_on_ui() -> void:
	print("--- 6. 小地图自动隐藏：行囊/暂停/灵盘/引魂灯/铸匠/盲女/对话/存档/GM/技能轮盘/处决/标题演出 ---")
	var room: Node = await _open_room("camp_temple")
	var hud: Node = room.get("hud") as Node
	var mm: Node = hud.call("get_minimap") as Node
	await _frames(3)
	_check(mm.visible and not bool(mm.call("is_hidden_by_ui")), "正常探索态小地图可见（is_hidden_by_ui=false）")

	var inv_panel: Node = room.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _frames(3)
	_check(not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开行囊（背包）全屏 UI → 小地图自动隐藏")
	inv_panel.call("close_panel", true)
	await _frames(3)
	_check(mm.visible and not bool(mm.call("is_hidden_by_ui")), "关闭行囊后小地图自动恢复显示")

	var shrine_menu: Node = room.get("shrine_menu") as Node
	shrine_menu.call("open_menu", "rest")
	await _frames(3)
	_check(not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开引魂灯菜单 → 小地图自动隐藏")
	shrine_menu.call("close_menu")
	await _frames(3)
	_check(mm.visible, "关闭引魂灯菜单后小地图恢复")

	hud.call("toggle_pause")
	await _frames(3)
	_check(bool(hud.call("is_pause_open")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开暂停/设置 → 小地图自动隐藏")
	hud.call("toggle_pause")
	await _frames(3)
	_check(not bool(hud.call("is_pause_open")) and mm.visible, "关闭暂停后小地图恢复")

	var modal_cases: Array = [
		["五墨灵盘（技能盘）", room.get("skill_board_panel"), "open_panel", "close_panel"],
		["铸匠", room.get("smith_menu"), "open_menu", "close_menu"],
		["盲女对话", room.get("musician_dialog"), "open_dialog", "close_dialog"],
		["残卷/剧情对话", room.get("lore_panel"), "open_panel", "close_panel"],
		["存档菜单", room.get("save_menu"), "open_menu", "close_menu"],
		["GM 调试台", room.get("debug_panel"), "open_panel", "close_panel"],
	]
	for mc_v in modal_cases:
		var mc: Array = mc_v as Array
		var panel: Node = mc[1] as Node
		var label: String = str(mc[0])
		if panel == null:
			_check(false, "%s 面板未挂载" % label)
			continue
		panel.call(str(mc[2]))
		await _frames(3)
		_check(bool(panel.call("is_open")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开%s → 小地图自动隐藏" % label)
		panel.call(str(mc[3]))
		await _frames(3)
		_check(not bool(panel.call("is_open")) and mm.visible, "关闭%s后小地图自动恢复" % label)

	# 技能轮盘时停
	gs.call("set_skill_wheel_active", true)
	await _frames(3)
	_check(bool(gs.get("skill_wheel_active")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "打开技能轮盘（真时停）→ 小地图自动隐藏")
	gs.call("set_skill_wheel_active", false)
	await _frames(3)
	_check(mm.visible, "关闭技能轮盘后小地图恢复")

	# 处决演出
	ov.call("play_execution_cinematic", 1, Vector2(240.0, 135.0))
	await _frames(3)
	_check(bool(ov.call("is_execution_active")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "触发处决演出 → 小地图自动隐藏")
	var ec: Node = ov.get("_exec_canvas") as Node
	if ec != null:
		ec.set("active", false)
		if ec is CanvasItem:
			(ec as CanvasItem).visible = false
	gs.set("execution_active", false)
	await _frames(3)
	_check(not bool(ov.call("is_execution_active")) and mm.visible, "处决演出结束后小地图恢复")

	# 序章终幕标题演出
	ov.call("play_prologue_title_reveal", "")
	await _frames(3)
	_check(bool(ov.call("is_title_reveal_active")) and not mm.visible and bool(mm.call("is_hidden_by_ui")), "触发《墨劫》标题演出 → 小地图自动隐藏")
	ov.set("_is_playing_title", false)
	var title_root: Control = ov.get("_title_root") as Control
	if title_root != null:
		title_root.visible = false
	await _frames(3)
	_check(not bool(ov.call("is_title_reveal_active")) and mm.visible, "标题演出结束后小地图恢复")
	gs.set("prologue_cleared", false)
	await _close_room(room)


# ==================== 7. 小地图与开箱 Toast 不重叠 ====================
func _test_7_minimap_no_overlap_chest() -> void:
	print("--- 7. 小地图与开箱战利品 Toast 互不重叠；Toast 显示时小地图保持可见 ---")
	var room: Node = await _open_room("camp_temple")
	var hud: Node = room.get("hud") as Node
	var mm: Node = hud.call("get_minimap") as Node
	var popup: Node = room.get("chest_reward_popup") as Node
	_check(popup != null, "RoomSceneBase 挂载 ChestRewardPopup")
	if popup == null:
		await _close_room(room)
		return
	var payload: Dictionary = {
		"title": "朱砂匣 · 战利品", "chest_rarity": "unique", "bonus_energy": 3, "bonus_branch_name": "朱砂",
		"items": [
			{"item_id": "wpn_ch1_nameless_sword", "name": "无名铁剑", "icon_path": "res://assets/sprites/ui/icons/gear/icon_iron_sword.png", "rarity": "unique", "quantity": 1},
			{"item_id": "ink_crystal", "name": "残墨晶", "icon_path": "", "rarity": "mystic", "quantity": 8},
			{"item_id": "key_seal", "name": "赤印钥", "icon_path": "", "rarity": "rare", "quantity": 1},
		],
	}
	popup.call("show_rewards", payload)
	await _frames(4)
	var mm_rect: Rect2 = mm.call("get_minimap_rect") as Rect2
	var pop_rect: Rect2 = popup.call("get_panel_rect") as Rect2
	_check(bool(popup.call("is_popup_visible")), "开箱战利品 Toast 显示")
	_check(not mm_rect.intersects(pop_rect), "开箱 Toast (%s) 与小地图 (%s) 坐标互不重叠" % [str(pop_rect), str(mm_rect)])
	_check(VIEW_RECT.encloses(pop_rect) and VIEW_RECT.encloses(mm_rect), "ChestRewardPopup 与小地图均完整位于 480×270 视口内")
	_check(mm.visible and not bool(mm.call("is_hidden_by_ui")), "非模态开箱 Toast 展示期间小地图保持可见（不误隐藏）")
	var hud_node: Node = room.get("hud") as Node
	var dock_rect: Rect2 = hud_node.call("get_status_dock_rect") as Rect2
	var res_rect: Rect2 = hud_node.call("get_resource_strip_rect") as Rect2
	_check(not pop_rect.intersects(dock_rect) and not pop_rect.intersects(res_rect) and pop_rect.end.x <= mm_rect.position.x and pop_rect.end.y >= 40.0,
		"V9.2 Toast 位于左上状态坞下方安全位（%s），与小地图/资源条/状态坞互不重叠" % str(pop_rect))
	popup.call("dismiss")
	await _frames(3)
	await _close_room(room)


# ==================== 8. 切房/读档后状态与小地图一致 ====================
func _test_8_room_switch_and_reload_consistency() -> void:
	print("--- 8. 切房与读档后：双向传送点实体与小地图图标状态保持一致 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	var pa: Dictionary = pair.get("point_a", {}) as Dictionary
	var pb: Dictionary = pair.get("point_b", {}) as Dictionary
	var ra: String = str(pa.get("room_id", ""))
	var rb: String = str(pb.get("room_id", ""))
	var exp_land: Vector2 = Vector2(float(pb["x"]) + float(pb["landing_offset_x"]), float(pb["y"]))

	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("unlock_warp_pair", pid, false)
	gs.call("save_game")

	# 切房 → ch1_01
	var room_a: Node = await _open_room(ra, false)
	await _frames(3)
	var mm_a: Node = (room_a.get("hud") as Node).call("get_minimap") as Node
	var wp_a: Node = room_a.call("get_paired_warp_point", pid, "a") as Node
	_check(wp_a != null and str(wp_a.call("get_visual_state")) == "lit", "切房到 ch1_01：point_a 实体为暖琥珀点亮态")
	_check(str(mm_a.call("get_current_room_highlight")) == ra and str(mm_a.call("get_warp_state", pid, "a")) == "lit" and str(mm_a.call("get_warp_state", pid, "b")) == "lit"
		and (mm_a.call("get_pair_links") as Array).size() == 1, "切房到 ch1_01：小地图当前房高亮 + 两端亮标 + 配对虚线保持已连通")
	await _close_room(room_a)

	# 切房 → ch1_03
	var room_b: Node = await _open_room(rb, false)
	await _frames(3)
	var mm_b: Node = (room_b.get("hud") as Node).call("get_minimap") as Node
	var wp_b: Node = room_b.call("get_paired_warp_point", pid, "b") as Node
	_check(wp_b != null and str(wp_b.call("get_visual_state")) == "lit" and (wp_b.call("get_point_light") as PointLight2D).visible, "切房到 ch1_03：point_b 实体保持暖琥珀点亮态")
	_check(str(mm_b.call("get_current_room_highlight")) == rb and str(mm_b.call("get_warp_state", pid, "a")) == "lit" and str(mm_b.call("get_warp_state", pid, "b")) == "lit"
		and (mm_b.call("get_pair_links") as Array).size() == 1, "切房到 ch1_03：小地图当前房高亮 + 两端亮标 + 配对虚线保持一致")
	await _close_room(room_b)

	# 抹掉内存 → 读档 → 再开房
	(gs.get("unlocked_warp_pairs") as Dictionary).clear()
	(gs.get("consumed_world_ids") as Dictionary).erase("warp:%s" % pid)
	_check(bool(gs.call("load_game")) and bool(gs.call("is_warp_pair_unlocked", pid)), "读档恢复 unlocked_warp_pairs")
	var room_b2: Node = await _open_room(rb, false)
	await _frames(3)
	var mm_b2: Node = (room_b2.get("hud") as Node).call("get_minimap") as Node
	var wp_b2: Node = room_b2.call("get_paired_warp_point", pid, "b") as Node
	_check(wp_b2 != null and str(wp_b2.call("get_visual_state")) == "lit", "读档后 ch1_03 的 point_b 实体仍为点亮态")
	_check(str(mm_b2.call("get_warp_state", pid, "a")) == "lit" and str(mm_b2.call("get_warp_state", pid, "b")) == "lit" and (mm_b2.call("get_pair_links") as Array).size() == 1,
		"读档后小地图传送点图标 / 配对虚线与实体状态一致")
	await _close_room(room_b2)

	# 读档后从 ch1_01 仍可请求双向传送且落点登记正确
	gs.call("set_current_room", ra)
	var req_ok: bool = bool(gs.call("request_warp_pair", pid, "a"))
	_check(req_ok and str(gs.get("current_room_id")) == rb and bool(gs.get("has_pending_warp_landing")) and (gs.get("pending_warp_landing") as Vector2).is_equal_approx(exp_land),
		"读档后 request_warp_pair(a) 仍成功：目标 %s、落点 %s（预期 %s）" % [rb, str(gs.get("pending_warp_landing")), str(exp_land)])
	gs.set("has_pending_warp_landing", false)
	gs.set("pending_warp_landing", Vector2.ZERO)


# ==================== 9. 序章→第一章 Boss 门禁 + 既有引魂灯规则 ====================
func _test_9_prologue_gate_and_lamp_rules() -> void:
	print("--- 9. 序章→第一章 Boss 门禁未破坏 + 既有引魂灯 unlocked_teleport_ids 规则保持 ---")
	var pair: Dictionary = dl.call("get_warp_pair", "ch1_yidao_dukou_pair") as Dictionary
	var pid: String = str(pair.get("pair_id", ""))
	gs.call("start_new_journey", "pro_01")
	_check(str(gs.get("current_room_id")) == "pro_01" and str(gs.get("current_chapter_id")) == "ch0_prologue" and not bool(gs.get("prologue_cleared")),
		"新档自序章 pro_01 开始，prologue_cleared=false")
	_check((gs.call("get_unlocked_teleport_ids") as Array).is_empty() and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty(),
		"序章开局 unlocked_teleport_ids / unlocked_warp_pairs 均为空")
	_check(not bool(gs.call("is_teleport_unlocked", "camp_temple")) and not bool(gs.call("is_teleport_unlocked", "ch1_01")) and not bool(gs.call("is_teleport_unlocked", "ch1_02")),
		"未击败焚门守卫前第一章引魂灯/前哨灯均未点亮")
	_check(not bool(gs.call("request_teleport", "camp_temple")) and not bool(gs.call("request_teleport", "ch1_01")) and str(gs.get("last_teleport_blocked_reason")) == "山门未开，此途不通",
		"序章未杀焚门守卫：request_teleport 去 camp_temple/第一章被门禁硬拒（山门未开，此途不通），unlocked_teleport_ids 不变")
	_check(not bool(gs.call("request_teleport", "pro_04")) and str(gs.get("current_room_id")) == "pro_01", "未到达序章后段时亦不可借引魂灯跳到 pro_04")
	_check(not bool(gs.call("request_warp_pair", pid, "a")) and not bool(gs.call("request_warp_pair", pid, "b")) and str(gs.get("current_room_id")) == "pro_01",
		"序章中请求配对传送（a/b）一律被拒，房间不变")

	# 序章终幕 pro_04：焚门守卫仍在场，无配对传送实体、无第一章出口
	var room: Node = await _open_room("pro_04", false)
	await _frames(2)
	_check((room.get("paired_warp_points") as Array).is_empty(), "序章 pro_04 场景无任何配对传送点实体（零提前通行/回退通道）")
	var boss: Node = room.get("active_boss") as Node
	_check(boss != null and str(boss.get("boss_id")) == "pro_boss_gatekeeper" and not bool(gs.get("prologue_cleared")), "pro_04 仍生成「焚门守卫」Boss 且序章未通关")
	_check(str((dl.call("get_room", "pro_04") as Dictionary).get("right_room", "")) == "" and room.get("chapter_gate") == null,
		"pro_04 无右出口 / 无第一章通道（击杀焚门守卫前绝无提前通行）")
	_check(bool(room.call("_is_left_gate_locked")), "pro_04 Boss 战期间左退雾门锁闭（不可回退 pro_03）")
	_check(not bool(gs.call("is_warp_passage_allowed", "pro_04", "camp_temple")) and not bool(gs.call("is_warp_passage_allowed", "camp_temple", "pro_04")),
		"即使序章/第一章房间相邻判定，is_warp_passage_allowed 也硬拒 pro_04↔camp_temple")
	# 序章 Boss 门前灯台可达（既有规则）：pro_04 作为 boss_checkpoint 进房即登记已点亮；但不产生任何跨章配对
	_check(bool(gs.call("is_teleport_unlocked", "pro_04")) and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty(), "pro_04 前哨灯沿用既有登记规则；配对集合仍为空")
	_check(not bool(gs.call("is_teleport_unlocked", "camp_temple")), "序章期间第一章 camp_temple 仍未解锁（不可借灯提前进第一章）")
	# 模拟序章通关后：仍需真实到达才会解锁对应灯/配对，绝不凭空开门
	gs.set("prologue_cleared", true)
	_check((gs.get("unlocked_warp_pairs") as Dictionary).is_empty() and not bool(gs.call("is_teleport_unlocked", "ch1_01")),
		"序章通关标记本身不会凭空解锁第一章配对传送点或引魂灯")
	_check(not bool(gs.call("request_warp_pair", pid, "a")), "序章通关后、未真实到达并开启 point_b 前，配对传送仍不可用")
	await _close_room(room)

	# 第一章新旅程：既有引魂灯规则保持 + 与配对传送点互不干扰
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.set("prologue_cleared", true)
	_check(str(gs.get("current_room_id")) == "camp_temple" and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty() and (gs.call("get_unlocked_teleport_ids") as Array).is_empty(),
		"第一章新旅程仍从 camp_temple 开始；新档配对传送与引魂灯均不预解锁")
	gs.call("set_current_room", "camp_temple")
	_check(bool(gs.call("is_teleport_unlocked", "camp_temple")), "到达/进入 camp_temple 后按既有规则点亮其引魂灯")
	gs.call("unlock_teleport", "ch1_02")
	_check(bool(gs.call("is_teleport_unlocked", "ch1_02")) and not bool(gs.call("is_teleport_unlocked", "ch1_01")) and not bool(gs.call("is_teleport_unlocked", "ch1_03")),
		"引魂灯仍严格按到达/点亮解锁（未到达的 ch1_01/ch1_03 保持未解锁）")
	_check(not bool(gs.call("request_teleport", "ch1_01")) and str(gs.get("last_teleport_blocked_reason")) == "灯未点亮", "未点灯的 ch1_01 仍不可经引魂灯传送")
	_check(bool(gs.call("request_teleport", "ch1_02")) and str(gs.get("current_room_id")) == "ch1_02", "已点亮引魂灯 ch1_02 仍可按既有规则传送")
	gs.call("unlock_warp_pair", pid, true)
	_check(not bool(gs.call("is_teleport_unlocked", "ch1_01")) and not bool(gs.call("is_teleport_unlocked", "ch1_03")) and (gs.call("get_unlocked_warp_pair_ids") as Array).has(pid),
		"解锁配对传送点不会把 ch1_01/ch1_03 写入 unlocked_teleport_ids（两套规则完全独立）")
	_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool(gs.call("is_teleport_unlocked", "camp_temple")) and bool(gs.call("is_teleport_unlocked", "ch1_02")),
		"配对传送解锁后既有已点亮引魂灯集合保持完整不变")
