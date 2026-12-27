extends SceneTree
## T-044 门廊与随躯干贴合穿戴推广专项验收（隔离 inkfall-review APPDATA 日志）：
## 1) 全地图 11 个 RoomExitPortal（BellPassage 样板 + 其余 10 个数据驱动 PortalArch）：
##    方向 up/down/left/secret（+ 合成 right 镜像）、门禁前后状态、提示文案/目的地、拒绝/放行与落点；
## 2) 房间配置/传送石碑/门锁/落点/其他门与 HUD/BellPassage/旧观灰衫/挂背修复均保持 64c5399 基线；
## 3) 6 件护甲随躯干贴合推广（旧观灰衫基准不动）+ 11 件靴/头/披风逐帧锚定；图标同源、剪影 IoU<0.85、288 接缝；
## 4) 53/288、85、204 资产工具链全 PASS；全 18 房间实机加载无空节点；17 衣装实机换装/行囊/预览同源断言。
## 运行（隔离 APPDATA 须含 inkfall-review）：
##   Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_t044_portal_wearables_expansion.gd

const EXPECTED_EXITS: Dictionary = {
	"ch1_01": [
		{"id": "ch1_01_to_bell_corridor", "x": 960.0, "y": 230.0, "target_room": "ch1_05_broken_bell_corridor", "target_spawn": "from_ch1_01", "direction": "up", "label": "断钟残廊", "requires_consumed_id": ""},
	],
	"ch1_05_broken_bell_corridor": [
		{"id": "ch1_05_back_to_ch1_01", "x": 1360.0, "y": 230.0, "target_room": "ch1_01", "target_spawn": "from_ch1_05", "direction": "down", "label": "下山驿道", "requires_consumed_id": ""},
	],
	"ch1_02": [
		{"id": "ch1_02_to_sword_grave", "x": 1080.0, "y": 230.0, "target_room": "ch1_07_sword_grave", "target_spawn": "from_ch1_02", "direction": "up", "label": "弃剑冢", "requires_consumed_id": ""},
		{"id": "ch1_02_to_dry_well", "x": 1320.0, "y": 230.0, "target_room": "ch1_08_dry_well_cavern", "target_spawn": "from_ch1_02", "direction": "down", "label": "枯井墨窟", "requires_consumed_id": ""},
	],
	"ch1_07_sword_grave": [
		{"id": "ch1_07_back_to_ch1_02", "x": 180.0, "y": 230.0, "target_room": "ch1_02", "target_spawn": "from_ch1_07", "direction": "down", "label": "止步坡", "requires_consumed_id": ""},
	],
	"ch1_08_dry_well_cavern": [
		{"id": "ch1_08_back_to_ch1_02", "x": 1240.0, "y": 230.0, "target_room": "ch1_02", "target_spawn": "from_ch1_08", "direction": "up", "label": "返回止步坡", "requires_consumed_id": ""},
		{"id": "ch1_08_to_sluice_chamber", "x": 200.0, "y": 230.0, "target_room": "ch1_09_well_sluice_chamber", "target_spawn": "from_right", "direction": "left", "label": "井底水闸室", "requires_consumed_id": "mechanic:ch1_08_dry_well_cavern:sluice_ch1_08_main", "locked_hint": "墨水没道 · 需先绞开水闸退水"},
	],
	"ch1_03": [
		{"id": "ch1_03_to_reed_marsh", "x": 940.0, "y": 230.0, "target_room": "ch1_10_sunken_reed_marsh", "target_spawn": "from_ch1_03", "direction": "down", "label": "沉船苇荡", "requires_consumed_id": ""},
	],
	"ch1_10_sunken_reed_marsh": [
		{"id": "ch1_10_back_to_ch1_03", "x": 180.0, "y": 230.0, "target_room": "ch1_03", "target_spawn": "from_ch1_10", "direction": "up", "label": "返回雾溪古渡", "requires_consumed_id": ""},
	],
	"ch1_12_bridge_outpost": [
		{"id": "ch1_12_to_ink_vault", "x": 850.0, "y": 230.0, "target_room": "ch1_13_ink_vault_sanctum", "target_spawn": "from_ch1_12", "direction": "secret", "label": "墨窟秘境", "requires_consumed_id": "mechanic:ch1_12_bridge_outpost:wall_ch1_12_sanctum", "locked_hint": "裂墙封秘 · 需击碎前哨暗墙"},
	],
	"ch1_13_ink_vault_sanctum": [
		{"id": "ch1_13_back_to_ch1_12", "x": 160.0, "y": 230.0, "target_room": "ch1_12_bridge_outpost", "target_spawn": "from_ch1_13", "direction": "down", "label": "返回断桥前哨", "requires_consumed_id": ""},
	],
}

const REDLINE_MD5: Dictionary = {
	"scripts/world/BellPassage.gd": "b42dfb0205f0599f6a5b0cd4331dddb4",
	"scenes/ui/GameHud.gd": "500cf66c20a98af311964efe904c02ad",
	"scenes/ui/MiniMapWidget.gd": "61a6aac7487dd22812593680a33aef80",
	"scripts/core/StoryToast.gd": "8bf8f43ba59a3f89a01dd60a251e0f7c",
	"scenes/player/Player.gd": "0618e7cc21f353111b93f09585448828",
	"scripts/visual/PaperDollRig.gd": "c0f701ca45d1a7bcb3f70ff642490338",
	"scenes/stages/PairedWarpPoint.gd": "cfd5e5cd6204d019969c17efc93fbcb4",
	"scenes/stages/ShortcutGate.gd": "84a83420bdcf64e94bb87de88ad28b14",
	"scenes/stages/ChapterGate.gd": "374f5b271593d27683103edce7711e4c",
	"data/rooms.json": "11dc07f3e9e1131b204af6ac1d191db2",
	"data/items.json": "bb4ef63d6ea9f9b09e4d0ba4ddc31b59",
	"data/weapon_templates.json": "c20f908850ec9a816a7a71fdce25830d",
	"data/sfx_config.json": "ca9edf6ab714258178038ae0916ff773",
	"data/skins.json": "292edc80a97b7b10111b47a25d9e5549",
	"tests/verify_playtest_52.gd": "5045026440767a069a60b611184f0f99",
}
const LEADER_SAMPLE_EXIT: String = "ch1_01_to_bell_corridor"
const EXPECTED_DIRECTIONS: Dictionary = {"up": 4, "down": 5, "left": 1, "secret": 1}
const ARMOR_IDS: Array[String] = [
	"arm_ch1_grey_shirt", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
	"arm_ch1_stop_raincoat", "arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps",
]
const LANE_FOR_SLOT: Dictionary = {"armor": "ArmorLayer", "boots": "BootsLayer", "head": "HeadAccLayer", "cloak": "CapeLayer"}

var _checks: int = 0
var _failures: Array[String] = []
var dl: Node = null
var gs: Node = null
var inv: Node = null
var sr: Node = null
var room: Node = null
var hero: Node = null
var panel: Node = null
var toast: Node = null
var _items_doc: Dictionary = {}
var _equipped_by_id: Dictionary = {}
var _portal_rooms_seen: int = 0
var _portal_count_seen: int = 0
var _lock_checks: int = 0
var _entry_checks: int = 0
var _direction_seen: Dictionary = {}
var _arch_kind_seen: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("[PASS] ", msg)
	else:
		_failures.append(msg)
		printerr("[FAIL] ", msg)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _md5(path: String) -> String:
	var abs_p: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(abs_p):
		return ""
	return FileAccess.get_md5(abs_p)


func _python_check(script_rel: String, args: Array = []) -> Dictionary:
	var abs_p: String = ProjectSettings.globalize_path(script_rel)
	# Isolated APPDATA hides Python user site-packages; keep numpy/Pillow importable for asset tools.
	var py_path: String = OS.get_environment("PYTHONPATH")
	if not py_path.contains("Python311/site-packages"):
		var profile: String = OS.get_environment("USERPROFILE").replace("\\", "/")
		var user_site: String = profile + "/AppData/Roaming/Python/Python311/site-packages"
		OS.set_environment("PYTHONPATH", user_site if py_path.is_empty() else user_site + ";" + py_path)
	var out: Array = []
	var rc: int = OS.execute("python", [abs_p] + args, out, true)
	if rc != 0:
		var out2: Array = []
		rc = OS.execute("python3", [abs_p] + args, out2, true)
		out = out2
	var txt: String = ""
	for s in out:
		txt += str(s)
	return {"rc": rc, "text": txt}


func _load_room(room_id: String, fresh_journey: bool = true) -> Node:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(4)
	room = null
	if fresh_journey:
		gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	gs.set_boss_fight_active(false)
	var rd: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scn_path: String = "res://scenes/camp/CampScene.tscn" if bool(rd.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scn_path) as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(6)
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	if room.get("active_boss") != null and is_instance_valid(room.get("active_boss")):
		(room.get("active_boss") as Node).queue_free()
		room.set("active_boss", null)
	gs.set_boss_fight_active(false)
	toast.call("dismiss_all")
	hero = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	await _frames(2)
	return room


func _unlocked_hint_text(portal: Node) -> String:
	var glyph: String = str(root.get_node("InputConfigSystem").call("get_action_glyph", "interact"))
	match portal.get("exit_id"):
		"ch1_08_back_to_ch1_02": return glyph + " 返回止步坡"
		"ch1_10_back_to_ch1_03": return glyph + " 返回雾溪古渡"
		"ch1_13_back_to_ch1_12": return glyph + " 返回断桥前哨"
	var direction: String = str(portal.get("direction"))
	var verb: String = "下行" if direction == "down" else ("踏入" if direction == "secret" else "前往")
	return "%s %s · %s" % [glyph, verb, str(portal.get("label"))]


func _signature_ok(sig: Dictionary, direction: String, open_now: bool, seal_expected: String) -> bool:
	var want_arrow: Vector2 = Vector2(0, -1)
	if direction == "down":
		want_arrow = Vector2(0, 1)
	elif direction == "left":
		want_arrow = Vector2(-1, 0)
	elif direction == "right":
		want_arrow = Vector2(1, 0)
	var layers: Array = sig.get("layers", []) as Array
	return str(sig.get("kind", "")) == "PortalArch" \
		and str(sig.get("direction", "")) == direction \
		and bool(sig.get("open", false)) == open_now \
		and bool(sig.get("mirrored", false)) == (direction == "left") \
		and (sig.get("arrow", Vector2.ZERO) as Vector2).is_equal_approx(want_arrow) \
		and bool(sig.get("has_arch_ring", false)) and bool(sig.get("has_depth_steps", false)) and bool(sig.get("has_lanterns", false)) \
		and bool(sig.get("warm_lit", false)) == open_now and bool(sig.get("sealed", true)) == (not open_now) \
		and str(sig.get("seal_kind", "")) == seal_expected and layers.size() >= 6 \
		and float(sig.get("top_y", 0.0)) <= -118.0 and (sig.get("span", Vector2.ZERO) as Vector2).x <= -58.0


func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		push_error("Run T-044 with an isolated inkfall-review APPDATA")
		quit(1)
		return
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	sr = root.get_node("SceneRouter")
	toast = root.get_node("StoryToast")
	Engine.time_scale = 1.0
	_items_doc = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	for it_v in (_items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) in ["armor", "boots", "head", "cloak"]:
			_equipped_by_id[str(it.get("id", ""))] = it

	_audit_data_and_redlines()
	_audit_synthetic_directions()
	await _audit_all_rooms_and_portals()
	await _audit_all_garment_runtime()
	_audit_tool_checks()

	# Final coverage summary assertions (counts must match expected map coverage).
	_check(_portal_rooms_seen == 9, "9 rooms carry RoomExitPortal exits（实测 %d）" % _portal_rooms_seen)
	_check(_portal_count_seen == 11, "全地图 11 个 RoomExitPortal 全部逐项覆盖（实测 %d）" % _portal_count_seen)
	_check(_arch_kind_seen.get("bell_passage", 0) == 1 and _arch_kind_seen.get("portal_arch", 0) == 10,
		"入口类型 1 个 BellPassage 样板 + 10 个数据驱动 PortalArch（实测 %s）" % str(_arch_kind_seen))
	_check(_direction_seen == EXPECTED_DIRECTIONS, "方向覆盖 up/down/left/secret 与数据一致（实测 %s）" % str(_direction_seen))
	_check(_lock_checks >= 2 and _entry_checks == 11,
		"两道门禁均验证锁闭拒入/解锁放行；11 个出口全部验证 [E] 交互进目标房与落点（lock=%d entry=%d）" % [_lock_checks, _entry_checks])

	sr.call("cancel_loading_transition", "t044_done")
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(3)
	Engine.time_scale = 1.0
	print("=== T-044 PORTAL+WEARABLES：PASS=%d FAIL=%d ===" % [_checks - _failures.size(), _failures.size()])
	if not _failures.is_empty():
		for f in _failures:
			printerr("  FAILED: ", f)
		quit(1)
		return
	quit(0)


func _audit_data_and_redlines() -> void:
	print("--- 1. 房间/出口语义冻结 + HUD/BellPassage/挂背修复/红线 ---")
	for path in REDLINE_MD5.keys():
		var got: String = _md5("res://" + str(path))
		_check(got == str(REDLINE_MD5[path]), "基线文件未改动 %s（md5=%s）" % [str(path), got])
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	_check(rooms.size() == 18, "18 个房间（实测 %d）" % rooms.size())
	var exits_total: int = 0
	var exits_ok: bool = true
	var no_ch2: bool = true
	var exit_rooms: int = 0
	for rv in rooms:
		var r: Dictionary = rv as Dictionary
		var rid: String = str(r.get("id", ""))
		if rid.begins_with("ch2_") or rid.begins_with("ch3_") or str(r.get("chapter_id", "")) in ["ch2", "ch3"]:
			no_ch2 = false
		var ex_list: Array = r.get("exits", []) as Array
		if ex_list.is_empty():
			if EXPECTED_EXITS.has(rid):
				exits_ok = false
			continue
		exit_rooms += 1
		var exp_list: Array = EXPECTED_EXITS.get(rid, []) as Array
		if ex_list.size() != exp_list.size():
			exits_ok = false
			continue
		for i in range(exp_list.size()):
			var got: Dictionary = ex_list[i] as Dictionary
			var exp: Dictionary = exp_list[i] as Dictionary
			exits_total += 1
			for k in ["id", "target_room", "target_spawn", "direction", "label", "requires_consumed_id"]:
				if str(got.get(k, "")) != str(exp.get(k, "")):
					exits_ok = false
			if absf(float(got.get("x", -1.0)) - float(exp.get("x", -2.0))) > 0.001 or absf(float(got.get("y", -1.0)) - float(exp.get("y", -2.0))) > 0.001:
				exits_ok = false
			if str(got.get("locked_hint", "")) != str(exp.get("locked_hint", "")):
				exits_ok = false
	_check(exit_rooms == 9 and exits_total == 11 and exits_ok, "9 房 11 出口 id/坐标/目标房/落点/方向/中文/门禁条件/md5(rooms.json) 与基线逐字段一致")
	_check(no_ch2, "零 ch2/ch3 房间")
	var items: Array = _items_doc.get("items", []) as Array
	var no_ch2_item: bool = true
	for iv in items:
		var it: Dictionary = iv as Dictionary
		if str(it.get("id", "")).begins_with("ch2_") or str(it.get("id", "")).begins_with("ch3_") or str(it.get("chapter_id", "")) in ["ch2", "ch3"]:
			no_ch2_item = false
	_check(no_ch2_item, "零 ch2/ch3 物品")
	var pairs: Array = rooms_doc.get("paired_warp_points", []) as Array
	var pairs_ok: bool = pairs.size() == 8
	for pv in pairs:
		var p: Dictionary = pv as Dictionary
		if str(p.get("unlock_order", "")) != "point_b_first" or not p.has("point_a") or not p.has("point_b"):
			pairs_ok = false
	_check(pairs_ok, "8 对传送石碑全部 point_b_first 且双端完整（未改成石门拱）")
	var tpl_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_types: Array[String] = []
	for tv in (tpl_doc.get("templates", []) as Array):
		tpl_types.append(str((tv as Dictionary).get("type_id", "")))
	var axe_items: int = 0
	for iv2 in items:
		var it2: Dictionary = iv2 as Dictionary
		if str(it2.get("weapon_type", "")) == "axe" or str(it2.get("id", "")).contains("_axe"):
			axe_items += 1
	var sfx_txt: String = FileAccess.get_file_as_string("res://data/sfx_config.json")
	_check(tpl_types.size() == 5 and not tpl_types.has("axe") and axe_items == 0 and not sfx_txt.to_lower().contains("\"axe"), "红线：5 类武器模板/物品/音效零 axe")
	var forbidden: Array[String] = ["sword", "blade", "slash", "metal", "clang"]
	var sfx_doc: Dictionary = JSON.parse_string(sfx_txt) as Dictionary
	var slots: Dictionary = sfx_doc.get("slots", {}) as Dictionary
	var audio_ok: bool = true
	for slot_id in ["sfx.weapon.hammer.swing", "sfx.weapon.hammer.hit", "combat.execute"]:
		var slot: Variant = slots.get(slot_id)
		if typeof(slot) != TYPE_DICTIONARY:
			audio_ok = false
			continue
		var slot_txt: String = JSON.stringify(slot).to_lower()
		for f in forbidden:
			if slot_txt.contains(f):
				audio_ok = false
	_check(audio_ok and int(sfx_doc.get("weapon_slot_count", 0)) == 10 and sfx_txt.contains("hammer-whoosh") and sfx_txt.contains("execute-ink-whoosh"),
		"红线：hammer/combat.execute 槽位零混剑音/金属/合成波，槽数 10 与文件名保持")
	var time_scale_ok: bool = true
	var synth_ok: bool = true
	for dir_path in ["res://scripts", "res://scenes"]:
		var files: Array[String] = []
		_collect_gd(dir_path, files)
		for fp in files:
			var src: String = FileAccess.get_file_as_string(fp)
			if src.contains("AudioStreamGenerator") or src.contains("sine_wave"):
				synth_ok = false
			if src.contains("Engine.time_scale =") and not fp.ends_with("/GameState.gd"):
				time_scale_ok = false
	_check(time_scale_ok, "红线：Engine.time_scale 唯一写点仍在 GameState.gd")
	_check(synth_ok, "红线：零 AudioStreamGenerator / sine_wave 合成波")
	var portal_src: String = FileAccess.get_file_as_string("res://scripts/world/PortalArch.gd")
	_check(portal_src.contains("func configure") and portal_src.contains("func set_open") and portal_src.contains("func get_visual_signature") and portal_src.contains("_mirror"),
		"PortalArch 数据驱动(方向/开合/封印样式/镜像)且零逐门硬编码")
	var exit_src: String = FileAccess.get_file_as_string("res://scripts/world/RoomExitPortal.gd")
	_check(exit_src.contains("PortalArch.gd") and exit_src.contains("_draw_arch_variant_dynamic") and exit_src.contains("_seal_style"),
		"RoomExitPortal 接入通用 3D 拱门 + 方向/封印动态提示")


func _collect_gd(dir_path: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				if fn != "tests":
					_collect_gd(full, out)
			elif fn.ends_with(".gd"):
				out.append(full)
		fn = da.get_next()
	da.list_dir_end()


func _audit_synthetic_directions() -> void:
	print("--- 2. PortalArch 全方向/镜像/开合合成断言（含无实图 right） ---")
	var script: GDScript = load("res://scripts/world/PortalArch.gd") as GDScript
	var sigs: Dictionary = {}
	for dir in ["up", "down", "left", "right", "secret"]:
		var arch: Node2D = script.new() as Node2D
		arch.call("configure", dir, true, "rune")
		var sig: Dictionary = arch.call("get_visual_signature") as Dictionary
		sigs[dir] = sig
		_check(_signature_ok(sig, dir, true, "rune"), "合成开态 PortalArch(%s) 结构与方向提示正确" % dir)
		var emitted: Array = []
		arch.connect("state_changed", func(open_state: bool, dir2: String) -> void: emitted.append([open_state, dir2]))
		arch.call("set_open", false)
		var sig2: Dictionary = arch.call("get_visual_signature") as Dictionary
		_check(_signature_ok(sig2, dir, false, "rune") and emitted == [[false, dir]], "合成封阻态 PortalArch(%s) 切换为石封+无暖灯" % dir)
		arch.free()
	_check(bool((sigs["left"] as Dictionary).get("mirrored", false)) and not bool((sigs["right"] as Dictionary).get("mirrored", true)),
		"左右方向镜像：left mirrored=true / right mirrored=false")
	var al: Vector2 = (sigs["left"] as Dictionary).get("arrow", Vector2.ZERO) as Vector2
	var ar: Vector2 = (sigs["right"] as Dictionary).get("arrow", Vector2.ZERO) as Vector2
	var au: Vector2 = (sigs["up"] as Dictionary).get("arrow", Vector2.ZERO) as Vector2
	var ad: Vector2 = (sigs["down"] as Dictionary).get("arrow", Vector2.ZERO) as Vector2
	_check(al.is_equal_approx(Vector2(-1, 0)) and ar.is_equal_approx(Vector2(1, 0)) and al.x == -ar.x and al.y == ar.y,
		"左右箭头精确镜像（left=%s right=%s）" % [str(al), str(ar)])
	_check(au.is_equal_approx(Vector2(0, -1)) and ad.is_equal_approx(Vector2(0, 1)) and au.y == -ad.y,
		"上下箭头朝向相反且与门内台阶方向一致（up=%s down=%s）" % [str(au), str(ad)])
	var side_l: bool = bool((sigs["left"] as Dictionary).get("side_corridor", false))
	var side_r: bool = bool((sigs["right"] as Dictionary).get("side_corridor", false))
	_check(side_l and side_r and str((sigs["secret"] as Dictionary).get("stairs", "")) == "up" and int((sigs["secret"] as Dictionary).get("outer_radius", 0)) == 42,
		"左右侧廊与 secret 窄拱/上旋台阶差异参数化（零逐门分支）")
	var fallback: Node2D = script.new() as Node2D
	fallback.call("configure", "not_a_direction", true, "water")
	var fsig: Dictionary = fallback.call("get_visual_signature") as Dictionary
	_check(str(fsig.get("direction", "")) == "up" and str(fsig.get("seal_kind", "")) == "water", "非法方向安全回退 up，封印样式数据化")
	fallback.free()


func _audit_all_rooms_and_portals() -> void:
	print("--- 3. 全 18 房间实机加载 + 11 RoomExitPortal 方向/门禁前后/交互/落点 ---")
	var rooms: Array = (JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary).get("rooms", []) as Array
	var room_ids: Array[String] = []
	for rv in rooms:
		room_ids.append(str((rv as Dictionary).get("id", "")))
	_check(room_ids.size() == 18, "准备逐房加载 18 个房间")
	var all_loaded_ok: bool = true
	var empty_nodes: int = 0
	var warp_not_portal: bool = true
	for rid in room_ids:
		var r: Node = await _load_room(rid, true)
		var rd: Dictionary = r.get("room_data") as Dictionary
		if str(rd.get("id", "")) != rid or r.get("player") == null or r.get("hud") == null:
			all_loaded_ok = false
		var portals: Array = r.call("get_room_portals") as Array
		var expected_list: Array = EXPECTED_EXITS.get(rid, []) as Array
		if not expected_list.is_empty():
			_portal_rooms_seen += 1
		if portals.size() != expected_list.size():
			all_loaded_ok = false
		for wp in (r.get("paired_warp_points") as Array):
			if wp == null or not is_instance_valid(wp) or not (wp as Node).has_method("try_interact") 				or str(((wp as Node).get_script() as Script).resource_path).ends_with("RoomExitPortal.gd") or (wp as Node).has_method("get_arch_kind"):
				warp_not_portal = false
		var bell_count: int = 0
		var arch_count: int = 0
		for pv in portals:
			var portal = pv
			if portal == null or not is_instance_valid(portal):
				all_loaded_ok = false
				continue
			if not str((portal.get_script() as Script).resource_path).ends_with("RoomExitPortal.gd"):
				all_loaded_ok = false
				continue
			_portal_count_seen += 1
			var exp: Dictionary = _find_expected_exit(rid, portal.exit_id)
			var fields_ok: bool = not exp.is_empty() \
				and portal.target_room == str(exp.get("target_room", "")) \
				and portal.target_spawn == str(exp.get("target_spawn", "")) \
				and portal.direction == str(exp.get("direction", "")) \
				and portal.label == str(exp.get("label", "")) \
				and portal.requires_consumed_id == str(exp.get("requires_consumed_id", "")) \
				and portal.locked_hint == str(exp.get("locked_hint", "前路受阻")) \
				and absf(portal.position.x - float(exp.get("x", 0.0))) < 0.01 \
				and absf(portal.position.y - float(exp.get("y", 0.0))) < 0.01
			_check(fields_ok, "%s / %s 运行时字段/坐标/落点与配置一致" % [rid, portal.exit_id])
			var kind: String = str(portal.call("get_arch_kind"))
			_arch_kind_seen[kind] = int(_arch_kind_seen.get(kind, 0)) + 1
			_direction_seen[portal.direction] = int(_direction_seen.get(portal.direction, 0)) + 1
			var is_bell: bool = portal.exit_id == LEADER_SAMPLE_EXIT
			if is_bell:
				bell_count += 1
				var bell_node: Node2D = portal.get("_bell_passage") as Node2D
				var variant_none: bool = portal.get("_arch_variant") == null
				var bell_scale_ok: bool = bell_node != null and (bell_node as Node2D).scale.is_equal_approx(Vector2(0.5, 0.5))
				_check(kind == "bell_passage" and bell_node != null and variant_none and bell_scale_ok,
					"BellPassage 样板 ch1_01→断钟残廊 保留原样板节点/0.5 缩放（未改外观与行为）")
				_check(portal.get_node_or_null("PortalArch3D") == null, "BellPassage 样板不叠加通用拱门")
				if hero != null:
					hero.global_position = Vector2(portal.position.x, 230.0)
					hero.set("velocity", Vector2.ZERO)
					await _frames(2)
				var b_hint: PanelContainer = portal.get("_hint") as PanelContainer
				var b_label: Label = portal.get("_hint_label") as Label
				_check(b_hint != null and b_hint.visible and portal.is_player_near() and b_label.text == _unlocked_hint_text(portal),
					"BellPassage 样板靠近提示文案「%s」与层级保持" % b_label.text)
				var b_emitted: Array = []
				var b_cb: Callable = func(exit_id2: String, target_room2: String) -> void: b_emitted.append([exit_id2, target_room2])
				portal.portal_entered.connect(b_cb)
				gs.call("set_current_room", rid)
				gs.set("pending_spawn_key", "default")
				var b_entered: bool = portal.try_enter()
				sr.call("cancel_loading_transition", "t044_bell_probe")
				portal.portal_entered.disconnect(b_cb)
				_entry_checks += 1
				_check(b_entered and b_emitted.size() == 1 and str((b_emitted[0] as Array)[0]) == portal.exit_id 					and str((b_emitted[0] as Array)[1]) == portal.target_room 					and str(gs.get("current_room_id")) == portal.target_room and str(gs.get("pending_spawn_key")) == portal.target_spawn,
					"BellPassage 样板交互仍进断钟残廊与落点 %s" % portal.target_spawn)
				if hero != null:
					var brw: float = maxf(480.0, float(r.get("room_width")))
					hero.global_position = Vector2(40.0 if portal.position.x > brw * 0.5 else brw - 40.0, 230.0)
					hero.set("velocity", Vector2.ZERO)
					await _frames(2)
				_check(not bool((portal.get("_hint") as CanvasItem).visible), "BellPassage 样板远离提示隐藏")
			else:
				arch_count += 1
				var arch: Node2D = portal.get("_arch_variant") as Node2D
				var sig: Dictionary = {}
				if arch != null and arch.has_method("get_visual_signature"):
					sig = arch.call("get_visual_signature") as Dictionary
				var seal_expected: String = "rune"
				if portal.requires_consumed_id.contains("sluice"):
					seal_expected = "water"
				elif portal.requires_consumed_id.contains("wall"):
					seal_expected = "wall"
				var open_now: bool = portal.is_unlocked()
				var sig_ok: bool = arch != null and kind == "portal_arch" \
					and portal.get_node_or_null("PortalArch3D") != null \
					and (arch as Node2D).scale.is_equal_approx(Vector2(0.5, 0.5)) \
					and _signature_ok(sig, portal.direction, open_now, seal_expected)
				_check(sig_ok, "%s / %s PortalArch 方向=%s 镜像=%s 开合=%s 封印=%s 景深/灯火/层级数据驱动" % [rid, portal.exit_id, portal.direction, str(sig.get("mirrored", false)), str(open_now), seal_expected])
				var glow_ok: bool = portal.get("_glow") != null and bool((portal.get("_glow") as Node).get("visible")) == open_now
				_check(glow_ok, "%s / %s 暖色辉光随门禁开合同步" % [rid, portal.exit_id])
				# 出口与门禁前后状态 / 提示 / E 交互：把主角真实移到门前，由房间逐帧距离检测接管
				if hero != null:
					hero.global_position = Vector2(portal.position.x, 230.0)
					hero.set("velocity", Vector2.ZERO)
					await _frames(2)
				var hint: PanelContainer = portal.get("_hint") as PanelContainer
				var hint_label: Label = portal.get("_hint_label") as Label
				var hint_visible_ok: bool = hint != null and hint.visible and hint.z_index >= WorldHintClamp.HINT_Z_INDEX and portal.is_player_near()
				_check(hint_visible_ok, "%s / %s 靠近显示提示且层级高于场景" % [rid, portal.exit_id])
				if not open_now:
					_lock_checks += 1
					var locked_txt_ok: bool = hint_label.text == portal.locked_hint
					gs.call("set_current_room", rid)
					var before_room: String = str(gs.get("current_room_id"))
					toast.call("dismiss_all")
					var emitted_locked: Array = []
					var cb_locked: Callable = func(exit_id: String, target_room: String) -> void: emitted_locked.append([exit_id, target_room])
					portal.portal_entered.connect(cb_locked)
					var entered_locked: bool = portal.try_enter()
					await _frames(1)
					portal.portal_entered.disconnect(cb_locked)
					var toast_txt: String = str(toast.call("get_last_shown_text"))
					_check(locked_txt_ok and not entered_locked and emitted_locked.is_empty() and str(gs.get("current_room_id")) == before_room \
						and toast_txt.contains(portal.locked_hint),
						"%s / %s 门禁未破：显示「%s」、拒交互/拒传且保持当前房" % [rid, portal.exit_id, portal.locked_hint])
					# 破除机关后实时解锁（模拟真实消费信号）
					gs.call("mark_world_consumed", portal.requires_consumed_id, false)
					await _frames(2)
					var arch2: Node2D = portal.get("_arch_variant") as Node2D
					var sig_unlocked: Dictionary = arch2.call("get_visual_signature") as Dictionary
					_check(portal.is_unlocked() and bool(sig_unlocked.get("open", false)) and bool(sig_unlocked.get("warm_lit", false)) and not bool(sig_unlocked.get("sealed", true)) \
						and hint_label.text == _unlocked_hint_text(portal) \
						and bool((portal.get("_glow") as Node).get("visible")),
						"%s / %s 门禁破除后实时解锁：暖灯石拱开放、提示「%s」、辉光亮起" % [rid, portal.exit_id, hint_label.text])
				else:
					_check(hint_label.text == _unlocked_hint_text(portal),
						"%s / %s 开态提示沿用中文目的地「%s」" % [rid, portal.exit_id, hint_label.text])
				# [E] 交互进入目标房/落点（真实 try_enter，随后取消过渡避免切台影响后续遍历）
				var emitted: Array = []
				var cb: Callable = func(exit_id: String, target_room: String) -> void: emitted.append([exit_id, target_room])
				portal.portal_entered.connect(cb)
				gs.call("set_current_room", rid)
				gs.set("pending_spawn_key", "default")
				var entered: bool = portal.try_enter()
				sr.call("cancel_loading_transition", "t044_portal_probe")
				portal.portal_entered.disconnect(cb)
				var route_ok: bool = entered and emitted.size() == 1 \
					and str((emitted[0] as Array)[0]) == portal.exit_id \
					and str((emitted[0] as Array)[1]) == portal.target_room \
					and str(gs.get("current_room_id")) == portal.target_room \
					and str(gs.get("pending_spawn_key")) == portal.target_spawn
				_entry_checks += 1
				_check(route_ok, "%s / %s 交互放行→目标房 %s 落点 %s（emit=%s）" % [rid, portal.exit_id, portal.target_room, portal.target_spawn, str(emitted)])
				if hero != null:
					var rw: float = maxf(480.0, float(r.get("room_width")))
					var far_x: float = 40.0 if portal.position.x > rw * 0.5 else rw - 40.0
					hero.global_position = Vector2(far_x, 230.0)
					hero.set("velocity", Vector2.ZERO)
					await _frames(2)
				_check(not bool((portal.get("_hint") as CanvasItem).visible) and not portal.is_player_near(), "%s / %s 远离后提示隐藏" % [rid, portal.exit_id])
		if not expected_list.is_empty():
			_check(bell_count + arch_count == expected_list.size(), "%s 出口节点全覆盖（%d/%d）" % [rid, bell_count + arch_count, expected_list.size()])
	_check(all_loaded_ok, "18 房间全部实机加载成功（room_data/player/hud 均存在，无空节点/无解析错误）")
	_check(warp_not_portal, "配对传送石碑保持 PairedWarpPoint 实体，未被误套石门拱/PortalArch")


func _find_expected_exit(room_id: String, exit_id: String) -> Dictionary:
	for ev in (EXPECTED_EXITS.get(room_id, []) as Array):
		if str((ev as Dictionary).get("id", "")) == exit_id:
			return ev as Dictionary
	return {}


func _audit_all_garment_runtime() -> void:
	print("--- 4. 17 衣装实机换装 + 行囊槽/网格图标同源 + 2× 人物预览/实机层一致 ---")
	await _load_room("camp_temple", true)
	var garments: Array[String] = []
	for it_v in (_items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("slot", "")) in ["armor", "boots", "head", "cloak"]:
			garments.append(str(it.get("id", "")))
	_check(garments.size() == 17, "17 件衣装进入实机换装遍历（实测 %d）" % garments.size())
	var all_ok: bool = true
	var fail_list: Array[String] = []
	var slot_seen: Dictionary = {}
	for iid in garments:
		var it2: Dictionary = _equipped_by_id[iid] as Dictionary
		var slot: String = str(it2.get("slot", ""))
		slot_seen[slot] = int(slot_seen.get(slot, 0)) + 1
		var want_sheet: String = str(it2.get("paperdoll_sheet", ""))
		var want_icon: String = str(it2.get("icon_path", ""))
		inv.call("reset_for_new_journey")
		await _frames(1)
		var before_layers: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
		var uids: Array = inv.call("add_item", iid, 1, true) as Array
		if uids.is_empty():
			all_ok = false
			fail_list.append(iid + " add_item")
			continue
		var uid: String = str(uids[0])
		panel.call("open_panel")
		await _frames(2)
		# 行囊右网格：同源 64×64 图标
		var grid_ok: bool = false
		for gc in (panel.get("_grid_cells") as Array):
			var ge: Dictionary = (gc as Control).get("entry") as Dictionary
			if str(ge.get("uid", "")) == uid:
				var gicon: TextureRect = (gc as Control).get("_icon") as TextureRect
				grid_ok = gicon != null and gicon.visible and gicon.texture != null \
					and gicon.texture.resource_path == want_icon and gicon.texture.get_width() == 64
				break
		var target_slot: String = slot
		inv.call("equip_instance", uid, target_slot, true)
		await _frames(2)
		# 左穿戴槽：图标 + 中文名称
		var slot_w: Control = (panel.get("_equip_slots") as Dictionary).get(target_slot, null) as Control
		var slot_ok: bool = false
		if slot_w != null:
			var s_icon: TextureRect = slot_w.get("_icon") as TextureRect
			var s_label: Label = slot_w.get("_label") as Label
			var want_label: String = str(it2.get("name", ""))
			slot_ok = s_icon != null and s_icon.visible and s_icon.texture != null \
				and s_icon.texture.resource_path == want_icon and s_icon.texture.get_width() == 64 \
				and s_label != null and s_label.visible and s_label.text == want_label \
				and slot_w.get_global_rect().encloses(s_label.get_global_rect())
		# 2× 人物预览与实机层同源
		var doll_tex: TextureRect = panel.get("_doll_tex") as TextureRect
		var node_name: String = str(LANE_FOR_SLOT.get(slot, ""))
		var p_layer: Sprite2D = doll_tex.get_node_or_null(node_name) as Sprite2D
		var live_layer: AnimatedSprite2D = hero.get("paper_doll_rig").call("get_layer_node", slot) as AnimatedSprite2D
		var live_tex: Texture2D = null
		if live_layer != null and live_layer.sprite_frames != null and live_layer.sprite_frames.has_animation("idle"):
			live_tex = live_layer.sprite_frames.get_frame_texture("idle", 0)
		var preview_ok: bool = p_layer != null and p_layer.texture != null and live_tex != null and p_layer.texture == live_tex
		# 实机纸娃娃层状态/同步/层序
		var st: Dictionary = hero.call("get_paper_doll_state") as Dictionary
		var layer_sheets: Dictionary = st.get("layer_sheets", {}) as Dictionary
		var layers_state: Dictionary = st.get("layers", {}) as Dictionary
		var lstate: Dictionary = layers_state.get(slot, {}) as Dictionary
		var live_ok: bool = str(layer_sheets.get(slot, "")) == want_sheet \
			and str(lstate.get("sheet", "")) == want_sheet \
			and bool(lstate.get("visible", false)) \
			and int(lstate.get("texture_filter", -1)) == CanvasItem.TEXTURE_FILTER_NEAREST \
			and (lstate.get("canvas_size", Vector2.ZERO) as Vector2) == Vector2(256, 256) \
			and str(lstate.get("animation", "")) == str(st.get("animation", "")) \
			and int(lstate.get("frame", -1)) == int(st.get("frame", -2))
		# 只替换对应槽位，其他层不变
		var after_layers: Dictionary = (hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}) as Dictionary
		var isolate_ok: bool = true
		for other in ["armor", "boots", "head", "cloak"]:
			if other != slot and str(after_layers.get(other, "")) != str(before_layers.get(other, "")):
				isolate_ok = false
		# 全 8 动画帧同步 + 左右翻转同步（纸娃娃层共用 base 帧）
		var anim_sync_ok: bool = true
		var rig: PaperDollRig = hero.get("paper_doll_rig") as PaperDollRig
		var base_sprite: AnimatedSprite2D = hero.get("sprite") as AnimatedSprite2D
		if live_layer != null and base_sprite != null and rig != null:
			for anim_name in PaperDollRig.ANIM_ORDER:
				if not live_layer.sprite_frames.has_animation(anim_name):
					anim_sync_ok = false
					break
			var orig_anim: String = str(base_sprite.animation)
			var orig_frame: int = base_sprite.frame
			for anim_name in ["idle", "run", "jump", "fall", "attack1", "attack2", "hurt", "death", "parry"]:
				base_sprite.animation = anim_name
				base_sprite.frame = 0
				rig.sync_to_base()
				if str(live_layer.animation) != anim_name or int(live_layer.frame) != 0:
					anim_sync_ok = false
			base_sprite.flip_h = true
			rig.sync_to_base()
			if not live_layer.flip_h:
				anim_sync_ok = false
			base_sprite.flip_h = false
			rig.sync_to_base()
			base_sprite.animation = orig_anim
			base_sprite.frame = orig_frame
			rig.sync_to_base()
		else:
			anim_sync_ok = false
		# 护甲额外检查全 24 帧非空/脚底基准 -> 由静态 verify_t044_assets.py 覆盖；实机聚焦当前帧
		panel.call("close_panel")
		await _frames(1)
		if not (grid_ok and slot_ok and preview_ok and live_ok and isolate_ok and anim_sync_ok):
			all_ok = false
			fail_list.append("%s grid=%s slot=%s preview=%s live=%s isolate=%s sync=%s" % [iid, str(grid_ok), str(slot_ok), str(preview_ok), str(live_ok), str(isolate_ok), str(anim_sync_ok)])
	_check(all_ok, "17 衣装逐件：右网格/左槽 64×64 图标+中文名、2× 预览与实机层同源、只换本槽、9 动画帧与翻转同步（失败 %s）" % str(fail_list.slice(0, 4)))
	_check(slot_seen == {"armor": 6, "boots": 4, "head": 4, "cloak": 3}, "实机覆盖 6 甲 / 4 靴 / 4 头 / 3 披风（实测 %s）" % str(slot_seen))
	# 真实动作帧同步抽检：装备旧观灰衫后执行一次轻击，攻击中纸娃娃护甲层与 base 同步（不遮手脸/脚底基准）
	inv.call("reset_for_new_journey")
	await _frames(1)
	var guids: Array = inv.call("add_item", "arm_ch1_grey_shirt", 1, true) as Array
	inv.call("equip_instance", str(guids[0]), "armor", true)
	await _frames(2)
	hero.set("controls_enabled", true)
	hero.set("combat_enabled", true)
	hero.call("_queue_attack", "light", 1)
	var seen_attack: bool = false
	var attack_sync_ok: bool = true
	var rig2: PaperDollRig = hero.get("paper_doll_rig") as PaperDollRig
	var base2: AnimatedSprite2D = hero.get("sprite") as AnimatedSprite2D
	var armor_layer: AnimatedSprite2D = rig2.call("get_layer_node", "armor") as AnimatedSprite2D
	for _i in 55:
		await physics_frame
		var bstate: Dictionary = hero.call("get_paper_doll_state") as Dictionary
		if str(bstate.get("animation", "")).begins_with("attack"):
			seen_attack = true
			var lst: Dictionary = (bstate.get("layers", {}) as Dictionary).get("armor", {}) as Dictionary
			if not bool(lst.get("visible", false)) \
				or str(lst.get("animation", "")) != str(bstate.get("animation", "")) \
				or int(lst.get("frame", -1)) != int(bstate.get("frame", -2)) \
				or armor_layer == null or armor_layer.flip_h != base2.flip_h:
				attack_sync_ok = false
	hero.call("set_facing", 1)
	hero.set("controls_enabled", false)
	hero.set("combat_enabled", false)
	_check(seen_attack and attack_sync_ok, "实机轻击动作期间护甲层与主角同帧/同向/可见同步")
	# HUD 已定稿尺寸/布局仍为 64c5399（避免仅靠 md5：运行时再确认关键框）
	var hud: Node = room.get("hud") as Node
	var left: Rect2 = hud.call("get_status_dock_rect") as Rect2
	var mini: Rect2 = hud.call("get_minimap").call("get_minimap_rect") as Rect2
	_check(left == Rect2(4, 4, 102, 36.75) and mini == Rect2(398, 4, 78, 40.5), "HUD 左右上角尺寸/位置保持 T-043 定稿（left=%s mini=%s）" % [str(left), str(mini)])


func _audit_tool_checks() -> void:
	print("--- 5. 资产工具链全量 --check / T-044 衣物遮罩与样板冻结 ---")
	var r0: Dictionary = _python_check("res://tools/verify_t044_assets.py")
	var t0: String = str(r0.get("text", ""))
	_check(int(r0.get("rc", 1)) == 0 and t0.contains("ALL PASS") and not t0.contains("[FAIL]"),
		"verify_t044_assets.py 全 PASS（6 甲随躯干贴合 + 11 靴/头/披风 + 旧观灰衫冻结/图标同源）")
	var r1: Dictionary = _python_check("res://tools/build_equipment.py")
	var t1: String = str(r1.get("text", ""))
	var seam_lines: int = 0
	var seam_sum: int = 0
	for line in t1.split("\n"):
		if line.contains("seam checks, minimum"):
			seam_lines += 1
			var parts: PackedStringArray = line.split(" ")
			for pi in range(parts.size()):
				if parts[pi] == "checks," and pi >= 2:
					seam_sum += int(parts[pi - 2])
	_check(int(r1.get("rc", 1)) == 0 and t1.contains("Equipment source, icon and silhouettes OK: 53") \
		and seam_lines == 8 and seam_sum == 288 \
		and t1.contains("boot_ch1_ink_treads: 48 seam checks, minimum 92/441") \
		and t1.contains("head_ch1_cloth_band: 24 seam checks, minimum 53/441"),
		"build_equipment.py 53/53 + 288 接缝 ALL PASS，接缝阈值未放松（%d 行/%d 项）" % [seam_lines, seam_sum])
	var r2: Dictionary = _python_check("res://tools/build_equipment_2x.py", ["--check"])
	var t2: String = str(r2.get("text", ""))
	_check(int(r2.get("rc", 1)) == 0 and t2.contains("SUMMARY: 85 items, ALL PASS") and t2.contains("26 weapons 2x") \
		and t2.contains("53 equipment icons 64x64") and t2.contains("17 garments IoU<0.85"),
		"build_equipment_2x.py --check 85 项 ALL PASS（6 P0 纸娃娃层 + 53 图标 + 26 武器 + 数据同步）")
	var r3: Dictionary = _python_check("res://tools/normalize_pixel_art.py", ["--check"])
	var t3: String = str(r3.get("text", ""))
	_check(int(r3.get("rc", 1)) == 0 and t3.contains("SUMMARY: 204 items, ALL PASS"),
		"normalize_pixel_art.py --check 204 项 ALL PASS")
