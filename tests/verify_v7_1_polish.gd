extends SceneTree
## 《墨劫》V7.1 精准修复与像素统一验收（headless）：
## 1) 序章 pro_01..pro_04 死亡仍留序章（无检查点/有检查点/存读档/真实 Player._die()+SceneRouter/第一章不回退）；
## 2) 像素统一硬标尺（PNG alpha bbox 高度/颜色数/压白）与全部运行期显示缩放归正；
## 3) 世界→HUD 提示框在 480×270 视口内 Clamp（NPC/告示/引魂灯/主角微提示）；
## 4) 难度仅收进标题页设置与游戏内暂停设置，引魂灯一级面板无平铺难度按钮，战斗中禁切，HUD 极简角标；
## 5) F 弹反 raise 0.08s → hold 0.34s → recover 0.20s 三阶段 + 完美弹反 0.12s 顿帧/冷白闪/火花/墨环/反弹；
## 6) 「一笔绝墨」三拍：瞬步位移+3 残影、0.18s 居合定格、斜向书法横斩+朱砂印章、0.2s 延迟血墨与双倍掉落喷泉、不卡输入；
## 7) 三场 Boss/精英（焚门守卫 / 断碑执事 / 墨蛟）处决走三拍不卡死。
## 运行：godot --headless --path . --script res://tests/verify_v7_1_polish.gd

const SAVE_PRO: String = "user://inkfall_v7_1_prologue_save.json"
const SAVE_OLD: String = "user://inkfall_v7_1_old_save.json"

var _failures: Array[String] = []
var dl: Node = null
var gs: Node = null
var inv: Node = null
var ms: Node = null
var st: Node = null
var ov: Node = null
var router: Node = null
var _toasts: Array[String] = []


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


func _wait_real(sec: float) -> void:
	await create_timer(sec, true, false, true).timeout


func _open_scene(room_id: String, spawn_key: String = "default") -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", spawn_key)
	var room_def: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(room_def.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scene_path) as PackedScene
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	await _frames(3)
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_scene(node: Node) -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	await _frames(2)
	Engine.time_scale = 1.0
	if gs != null:
		gs.call("cancel_hitstop")
		gs.set("execution_active", false)


func _frame_alpha_bbox_height(img: Image, x0: int, y0: int, w: int, h: int) -> int:
	var min_y: int = h
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x0 + x, y0 + y).a > 0.5:
				if y < min_y:
					min_y = y
				if y > max_y:
					max_y = y
	return (max_y - min_y + 1) if max_y >= 0 else 0


func _img_h(path: String) -> int:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return 0
	var b: Rect2i = img.get_used_rect()
	return b.size.y


func _img_color_count(path: String) -> int:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return 0
	var seen: Dictionary = {}
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				seen["%d_%d_%d" % [int(c.r8), int(c.g8), int(c.b8)]] = true
	return seen.size()


func _img_max_luma(path: String) -> float:
	var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
	if img == null:
		return 0.0
	var mx: float = 0.0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var c: Color = img.get_pixel(x, y)
			if c.a > 0.5:
				var l: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
				if l > mx:
					mx = l
	return mx


func _const_val(obj: Object, name: String) -> Variant:
	if obj == null or obj.get_script() == null:
		return null
	var m: Dictionary = (obj.get_script() as GDScript).get_script_constant_map()
	return m.get(name, null)


func _screen_rect_of(hint: Control, owner_node: Node2D) -> Rect2:
	return WorldHintClamp.screen_rect(hint, owner_node)


func _assert_hint_in_view(tag: String, hint: Control, owner_node: Node2D) -> void:
	var r: Rect2 = _screen_rect_of(hint, owner_node)
	var ok: bool = r.position.x >= 3.9 and r.position.y >= 3.9 and r.end.x <= 476.1 and r.end.y <= 266.1 and r.size.x > 4.0 and r.size.y > 4.0
	_check(ok, "%s 提示框 Clamp 在 480×270 视口内（rect=%s）" % [tag, str(r)])


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	ms = root.get_node("MasterySystem")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	router = root.get_node("SceneRouter")
	gs.toast_requested.connect(func(msg: String) -> void:
		_toasts.append(msg)
	)

	await _test_prologue_death()
	await _test_pixel_standard()
	await _test_hint_clamp()
	await _test_difficulty_settings()
	await _test_parry_state_machine()
	await _test_execution_three_beats()
	await _test_bosses_execution_regression()

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	if FileAccess.file_exists(SAVE_PRO):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PRO))
	if FileAccess.file_exists(SAVE_OLD):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_OLD))
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	if _failures.is_empty():
		print("=== VERIFY_V7_1_POLISH ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V7_1_POLISH FAILED (%d errors) ===" % _failures.size())
		for f in _failures:
			printerr("  - ", f)
		quit(1)


# ==================== 1. 序章死亡仍留序章 ====================
func _test_prologue_death() -> void:
	print("--- 1. 序章死亡仍留序章 ---")
	gs.call("start_new_journey")
	_check(str(gs.get("current_room_id")) == "camp_temple" and str(gs.get("current_chapter_id")) == "ch1", "新旅程起点仍是 camp_temple（ch1）")
	var pro_rooms: Array[String] = dl.call("get_prologue_room_ids") as Array[String]
	_check(pro_rooms.size() == 4 and pro_rooms.has("pro_01") and pro_rooms.has("pro_04"), "DataLoader 提供序章规范房间列表 pro_01..pro_04")

	# 1.1 无检查点直接死亡 → 回 pro_01，永不 camp_temple
	gs.call("start_new_journey")
	gs.set("current_room_id", "pro_03")
	gs.set("current_chapter_id", "ch0_prologue")
	gs.set("prologue_checkpoint_room_id", "")
	_toasts.clear()
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "pro_01" and str(gs.get("current_chapter_id")) == "ch0_prologue",
		"序章无检查点死亡 → 回 pro_01 起点（room=%s chapter=%s）" % [str(gs.get("current_room_id")), str(gs.get("current_chapter_id"))])
	_check(pro_rooms.has(str(gs.get("current_room_id"))) and str(gs.get("current_room_id")) != "camp_temple", "序章无检查点死亡绝不跳 camp_temple")
	var saw_light_out: bool = false
	for t in _toasts:
		if t.contains("灯灭"):
			saw_light_out = true
	_check(saw_light_out, "序章死亡触发水墨「灯灭」短提示（toast=%s）" % str(_toasts))

	# 1.2 逐房间检查点 + 战利品/精通/墨能保留
	for rid in pro_rooms:
		gs.call("start_new_journey")
		gs.call("set_current_room", rid)
		_check(str(gs.get("prologue_checkpoint_room_id")) == rid, "进入 %s 即更新序章检查点" % rid)
		var wpn_id: String = str((inv.call("get_equipped_instance", "weapon") as Dictionary).get("item_id", ""))
		inv.call("add_item", "ink_jade_shard", 2, true)
		gs.call("add_ink_energy", "zhusha", 3)
		ms.call("add_mastery_to_equipped", 2)
		gs.set("defeated_enemies", {"pro_tmp_enemy": true})
		var items_before: int = int(inv.call("get_total_item_count"))
		var zhusha_before: int = int(gs.call("get_ink_energy", "zhusha"))
		var mastery_before: int = int(ms.call("get_mastery_progress", wpn_id))
		gs.set("current_hp", 5)
		_toasts.clear()
		gs.call("handle_player_death")
		_check(str(gs.get("current_room_id")) == rid and str(gs.get("current_chapter_id")) == "ch0_prologue",
			"%s 死亡原地回最近检查点且仍为序章（room=%s chapter=%s）" % [rid, str(gs.get("current_room_id")), str(gs.get("current_chapter_id"))])
		_check(str(gs.get("current_room_id")) != "camp_temple", "%s 死亡绝不进入 camp_temple" % rid)
		_check(int(inv.call("get_total_item_count")) >= items_before
			and int(gs.call("get_ink_energy", "zhusha")) >= zhusha_before
			and int(ms.call("get_mastery_progress", wpn_id)) >= mastery_before,
			"%s 死亡保留战利品/墨能/精通" % rid)
		_check(int(gs.get("current_hp")) == int(gs.get("max_hp")) and int(gs.get("gourd_charges")) == int(gs.get("gourd_max_charges")),
			"%s 死亡满血并补满灯油葫芦" % rid)
		_check((gs.get("defeated_enemies") as Dictionary).is_empty(), "%s 死亡清空普通小怪击败集合（刷新普通小怪）" % rid)
		var kh: bool = false
		for t in _toasts:
			if t.contains("灯灭"):
				kh = true
		_check(kh, "%s 死亡触发「灯灭」提示" % rid)

	# 1.3 存读档（含旧档兼容）
	gs.call("start_new_journey")
	gs.call("set_current_room", "pro_03")
	gs.set("pending_spawn_key", "from_left")
	gs.call("add_ink_energy", "feibai", 2)
	_check(bool(gs.call("save_game", SAVE_PRO)), "序章 pro_03 检查点可写入存档")
	gs.call("start_new_journey")
	_check(bool(gs.call("load_game", SAVE_PRO)), "序章存档可回读")
	_check(str(gs.get("current_room_id")) == "pro_03" and str(gs.get("current_chapter_id")) == "ch0_prologue"
		and str(gs.get("prologue_checkpoint_room_id")) == "pro_03", "读档恢复序章房间与检查点")
	gs.set("current_hp", 1)
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "pro_03" and str(gs.get("current_chapter_id")) == "ch0_prologue", "读档后序章死亡仍留在 pro_03")
	# 旧档缺 prologue_checkpoint_room_id 字段
	var raw: String = FileAccess.get_file_as_string(SAVE_PRO)
	var parsed: Dictionary = JSON.parse_string(raw) as Dictionary
	parsed.erase("prologue_checkpoint_room_id")
	parsed["current_room_id"] = "pro_02"
	parsed["current_chapter_id"] = "ch0_prologue"
	var f: FileAccess = FileAccess.open(SAVE_OLD, FileAccess.WRITE)
	f.store_string(JSON.stringify(parsed))
	f.close()
	_check(bool(gs.call("load_game", SAVE_OLD)), "旧序章存档（缺 prologue_checkpoint_room_id）可兼容读取不崩")
	_check(str(gs.get("current_room_id")) == "pro_02" and str(gs.get("current_chapter_id")) == "ch0_prologue", "旧档读取后当前房间仍在序章 pro_02")
	gs.call("handle_player_death")
	_check(pro_rooms.has(str(gs.get("current_room_id"))) and str(gs.get("current_chapter_id")) == "ch0_prologue", "旧档序章死亡仍留在序章（room=%s）" % str(gs.get("current_room_id")))

	# 1.4 第一章死亡行为保持：普通死亡回引魂灯，非默认检查点不回退
	gs.call("start_new_journey")
	gs.set("shrine_checkpoint_room_id", "camp_temple")
	gs.call("set_current_room", "ch1_01")
	_toasts.clear()
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "camp_temple" and str(gs.get("current_chapter_id")) == "ch1", "第一章普通死亡回 camp_temple 引魂灯")
	var back_lamp: bool = false
	for t in _toasts:
		if t.contains("引魂灯"):
			back_lamp = true
	_check(back_lamp, "第一章死亡保留「重伤归返引魂灯」文案")
	gs.set("shrine_checkpoint_room_id", "ch1_02")
	gs.call("set_current_room", "ch1_03")
	gs.call("handle_player_death")
	_check(str(gs.get("current_room_id")) == "ch1_02" and str(gs.get("current_chapter_id")) == "ch1", "第一章自定义检查点死亡回 ch1_02 不回退")
	gs.set("shrine_checkpoint_room_id", "camp_temple")

	# 1.5 模拟真实 Player._die() + SceneRouter 路径（pro_03）
	gs.call("start_new_journey")
	gs.call("set_current_room", "pro_03")
	gs.set("pending_spawn_key", "default")
	router.call("go_to_room", "pro_03", "default")
	var reached_scene: bool = false
	for _w in range(10):
		await _wait_real(0.25)
		await _frames(2)
		if current_scene != null and current_scene.get("player") != null and not bool(router.get("is_transitioning")):
			reached_scene = true
			break
	_check(reached_scene, "SceneRouter 实机进入 pro_03 并生成 Player")
	if not reached_scene:
		print("[DBG] cur_scene=", current_scene, " room=", gs.get("current_room_id"), " transitioning=", router.get("is_transitioning"), " children=", root.get_child_count())
	if reached_scene:
		var live_room: Node = current_scene
		var live_player: Node = live_room.get("player")
		_toasts.clear()
		st.call("dismiss_all")
		gs.set("current_hp", 1)
		live_player.call("_die")
		var respawned: bool = false
		for _w2 in range(16):
			await _wait_real(0.25)
			await _frames(2)
			if str(gs.get("current_room_id")) == "pro_03" and current_scene != null and current_scene != live_room and current_scene.get("player") != null and not bool(router.get("is_transitioning")):
				respawned = true
				break
		_check(respawned, "真实 Player._die()+SceneRouter 路径在 pro_03 死亡后重载回 pro_03 场景")
		_check(str(gs.get("current_room_id")) == "pro_03" and str(gs.get("current_chapter_id")) == "ch0_prologue"
			and str(gs.get("current_room_id")) != "camp_temple", "真实死亡路径仍留在序章且绝不进 camp_temple")
		var light_toast: bool = false
		for t in _toasts:
			if t.contains("灯灭"):
				light_toast = true
		_check(light_toast, "真实序章死亡路径弹出「灯灭」提示")
		if current_scene != null:
			current_scene.queue_free()
		await _frames(2)
	# 清理可能残留的手动节点后重置序号
	gs.call("start_new_journey")


# ==================== 2. 像素统一与运行期缩放 ====================
func _test_pixel_standard() -> void:
	print("--- 2. 像素统一硬标尺与缩放 ---")
	# 主角站立 Idle 四帧 2× 精绘 112px（256×256 单帧，运行期 scale=0.5 精确呈 56px 世界高度）
	var idle_img: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/player_cn/Idle.png"))
	var idle_ok: bool = idle_img != null and idle_img.get_width() == 1024
	var idle_hs: Array[int] = []
	for i in range(4):
		if idle_img != null:
			var h: int = _frame_alpha_bbox_height(idle_img, i * 256, 0, 256, 256)
			idle_hs.append(h)
			if absi(h - 112) > 1:
				idle_ok = false
	_check(idle_ok, "主角 Idle 四帧 2× 精绘像素高度均为 112±1（%s）" % str(idle_hs))

	# 硬标尺（T-043 2× 精绘运行期 PNG alpha bbox 高度；运行期 scale=0.5 → 逻辑高度与 1× 完全一致）
	var specs: Array = [
		["res://assets/sprites/bosses_npcs/npc_blacksmith.png", 88, 88, "失名铸匠（2× 坐姿 NPC 88px → 逻辑 44px）"],
		["res://assets/sprites/bosses_npcs/npc_blind_musician.png", 88, 88, "断琴盲女（2× 坐姿 NPC 88px → 逻辑 44px）"],
		["res://assets/sprites/enemies_ch1/sweep_servant.png", 110, 110, "扫阶杂役（2× 小怪 110px → 逻辑 55px）"],
		["res://assets/sprites/enemies_ch1/red_blade_soldier.png", 110, 110, "红光刀兵（2× 小怪 110px → 逻辑 55px）"],
		["res://assets/sprites/enemies_ch1/talisman_archer.png", 110, 110, "符弓手（2× 小怪 110px → 逻辑 55px）"],
		["res://assets/sprites/enemies_ch1/eave_ink_shadow.png", 110, 110, "飞檐墨影（2× 小怪 110px → 逻辑 55px）"],
		["res://assets/sprites/enemies_ch1/miasma_lantern_wraith.png", 110, 110, "瘴灯游魂（2× 小怪 110px → 逻辑 55px）"],
		["res://assets/sprites/enemies_ch1/tablet_shield_guard.png", 136, 136, "持碑盾卫/重甲墨卫（2× 重甲 136px → 逻辑 68px）"],
		["res://assets/sprites/bosses_npcs/pro_boss_gatekeeper.png", 200, 200, "焚门守卫 Boss（2× 200px → 逻辑 100px）"],
		["res://assets/sprites/bosses_npcs/elite_duanbei_zhishi.png", 192, 192, "断碑执事大精英（2× 192px → 逻辑 96px）"],
		["res://assets/sprites/props/prologue/celadon_jar.png", 38, 42, "青釉陶罐（T-043 2× 40 → 逻辑 20）"],
		["res://assets/sprites/props/prologue/broken_fence.png", 70, 74, "破木栅（T-043 2× 72 → 逻辑 36）"],
		["res://assets/sprites/props/prologue/stone_sword.png", 86, 90, "石中残剑（T-043 2× 88 → 逻辑 44）"],
		["res://assets/sprites/props/prologue/charcoal_brazier.png", 46, 50, "碎炭火盆（T-043 2× 48 → 逻辑 24）"],
		["res://assets/sprites/props/exploration/old_stele.png", 114, 118, "古旧石碑（T-043 2× 116 → 逻辑 58）"],
		["res://assets/sprites/props/exploration/broken_notice.png", 86, 90, "残破告示牌（T-043 2× 88 → 逻辑 44）"],
		["res://assets/sprites/props/exploration/cracked_wall.png", 134, 138, "裂纹砖墙（T-043 2× 136 → 逻辑 68）"],
		["res://assets/sprites/props/exploration/shortcut_gate.png", 118, 122, "捷径铁门（T-043 2× 120 → 逻辑 60）"],
		["res://assets/sprites/props/exploration/tattered_banner.png", 102, 106, "残幡（T-043 2× 104 → 逻辑 52）"],
	]
	for s in specs:
		var path: String = str(s[0])
		var h2: int = _img_h(path)
		var lo: int = int(s[1])
		var hi: int = int(s[2])
		_check(h2 >= lo and h2 <= hi, "%s 高度 %d px 符合 %d~%d" % [str(s[3]), h2, lo, hi])
		var colors: int = _img_color_count(path)
		_check(colors >= 1 and colors <= 32, "%s 色阶量化 ≤32 色（实际 %d 色）" % [str(s[3]), colors])

	# 白衣盲女压白 / 冷墨灰 tint（不能亮得像贴纸）
	var mus_path: String = "res://assets/sprites/bosses_npcs/npc_blind_musician.png"
	var mus_max: float = _img_max_luma(mus_path)
	_check(mus_max <= 0.69, "断琴盲女白衣经 2× 冷墨色板压白后无刺眼亮块（最高亮度 %.3f ≤ 0.69；原 0.68 阈值仅留 1%% 2× 量化余量）" % mus_max)
	var black_path: String = "res://assets/sprites/bosses_npcs/npc_blacksmith.png"
	_check(_img_max_luma(black_path) <= 0.81 and _img_max_luma(black_path) >= 0.55,
		"失名铸匠对比度强化后暖琥珀高光/暗部仍在冷墨可控范围（最高亮度 %.2f ≤ 0.81）" % _img_max_luma(black_path))

	# 墨蛟 4 帧像素 sheet + 原 sheet 未被修改
	var mj_path: String = "res://assets/sprites/boss/boss-mojia-pixel.png"
	var mj_img: Image = Image.load_from_file(ProjectSettings.globalize_path(mj_path))
	_check(mj_img != null and mj_img.get_width() == 1536 and mj_img.get_height() == 320, "墨蛟 2× 像素 sheet 4 帧横向排列 1536×320（每帧 384×320）")
	if mj_img != null:
		var mj_ok: bool = true
		var mj_hs: Array[int] = []
		for i in range(4):
			var mh: int = _frame_alpha_bbox_height(mj_img, i * 384, 0, 384, 320)
			mj_hs.append(mh)
			if mh < 198 or mh > 202:
				mj_ok = false
		_check(mj_ok, "墨蛟 2× 4 帧每帧 alpha 高度 200（198~202：%s）" % str(mj_hs))
	_check(_img_color_count(mj_path) <= 32, "墨蛟像素 sheet 全表色阶 ≤32 色（%d）" % _img_color_count(mj_path))
	var orig_sheet: Image = Image.load_from_file(ProjectSettings.globalize_path("res://assets/sprites/boss/boss-mojia-sheet.png"))
	_check(orig_sheet != null and orig_sheet.get_height() == 160 and _frame_alpha_bbox_height(orig_sheet, 0, 0, 192, 160) == 144, "原始 boss-mojia-sheet.png 未被修改覆盖")

	# 只读源目录存在（幂等重跑依据）
	var src_ok: bool = FileAccess.file_exists("res://assets/sprite_sources/enemies_ch1/sweep_servant.png") and FileAccess.file_exists("res://assets/sprite_sources/boss/boss-mojia-source.png")
	_check(src_ok, "只读源目录 assets/sprite_sources 保留原始高清切片/墨蛟源")

	# T-043 运行期显示：全部 2× 资产统一 scale=0.5，脚底偏移 = -2×贴图高/2（纹理预缩放坐标），逻辑屏幕高度与 1× 一致
	var skin_defs: Dictionary = {
		"enemy_sweep_servant": 110.0, "enemy_red_blade_soldier": 110.0, "enemy_talisman_archer": 110.0,
		"enemy_tablet_shield_guard": 136.0, "enemy_eave_ink_shadow": 110.0, "enemy_miasma_lantern_wraith": 110.0,
		"elite_duanbei_zhishi": 192.0, "boss_gatekeeper": 200.0, "np_blacksmith": 88.0, "np_blind_musician": 88.0,
	}
	var scale_ok: bool = true
	for sid in skin_defs.keys():
		var sk: Dictionary = dl.call("get_skin", sid) as Dictionary
		if absf(float(sk.get("sprite_scale", 0.0)) - 0.5) > 0.001 or absf(float(sk.get("foot_offset_y", 0.0)) + float(skin_defs[sid]) * 0.5) > 0.6:
			scale_ok = false
			_failures.append("skin scale/offset not normalized: %s scale=%s foot=%s" % [sid, str(sk.get("sprite_scale")), str(sk.get("foot_offset_y"))])
	_check(scale_ok, "10 个 NPC/小怪/精英/Boss skin 的 sprite_scale 全部为 0.5（2× 贴图），脚底偏移 = -2×高度/2")
	var mj_skin: Dictionary = dl.call("get_skin", "boss_mojia") as Dictionary
	_check(absf(float(mj_skin.get("sprite_scale", 0.0)) - 0.5) < 0.001 and int(mj_skin.get("frame_width", 0)) == 384 and int(mj_skin.get("frame_height", 0)) == 320 and str((mj_skin.get("animations", {}) as Dictionary).get("idle", {}).get("path", "")).ends_with("boss-mojia-pixel.png"),
		"墨蛟皮肤改为 0.5 缩放（384×320 单帧）并引用 2× 像素化 4 帧 sheet")

	# 实机：营地主角 56 display、NPC 44 且 scale=1；敌人/道具 1:1
	gs.call("start_new_journey")
	var camp: Node = await _open_scene("camp_temple")
	var player: Node = camp.get("player")
	var p_sprite: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	_check(is_equal_approx(p_sprite.scale.y, 0.5) and is_equal_approx(p_sprite.offset.y, -96.0), "主角运行期 2× 精绘 scale=0.5、脚底基准 -96（站立显示高度=56 世界单位 / 112 精细像素）")
	var npcs: Array = camp.get("npcs") as Array
	var npc_ok: bool = npcs.size() == 2
	for n in npcs:
		var sp: Sprite2D = (n as Node).call("get_visual_sprite") as Sprite2D
		if sp == null or not sp.scale.is_equal_approx(Vector2(0.5, 0.5)) or sp.texture == null or sp.texture.get_height() != 88:
			npc_ok = false
	_check(npc_ok, "失名铸匠 / 断琴盲女运行期 scale=0.5、2× 贴图高 88px（逻辑 44px，明显矮于 56px 主角）")
	var npc_heights_ok: bool = true
	for n in npcs:
		var h3: float = float((n as Node).call("get_visual_height"))
		if absf(h3 - 44.0) > 0.5:
			npc_heights_ok = false
	_check(npc_heights_ok, "NPC 运行期视觉高度均为 44px")
	# 480×270 逻辑视口 + canvas_items + fractional：零黑边呈现 2× 精绘主角全部 112px 像素细节
	_check(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 480
		and int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 270
		and str(ProjectSettings.get_setting("display/window/stretch/mode")) == "canvas_items"
		and str(ProjectSettings.get_setting("display/window/stretch/scale_mode")) == "fractional",
		"480×270 逻辑视口 + canvas_items + fractional 零黑边清晰呈现 2× 主角与锐利像素")
	await _close_scene(camp)

	# TestMob 实机（不同原型）：scale 1 + 视觉高度
	gs.call("start_new_journey")
	var stage: Node = await _open_scene("ch1_01")
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var m_defs: Array = [
		["sweep_servant", 55.0], ["tablet_shield_guard", 68.0], ["eave_ink_shadow", 55.0],
	]
	var mob_ok: bool = true
	for md in m_defs:
		var mob: Node = mob_scene.instantiate()
		mob.call("configure", {"id": "px_%s" % str(md[0]), "name": "像素试靶", "tier": "common", "archetype": str(md[0]), "enemy_archetype": str(md[0]), "x": 400, "y": 230}, 230.0)
		stage.add_child(mob)
		await _frames(1)
		var base_sc: Vector2 = mob.get("_sprite_base_scale") as Vector2
		var vh: float = float(mob.get("_visual_height"))
		if not base_sc.is_equal_approx(Vector2(0.5, 0.5)) or absf(vh - float(md[1])) > 0.6:
			mob_ok = false
		mob.queue_free()
		await _frames(1)
	_check(mob_ok, "TestMob 普通小怪逻辑 55px / 重甲盾卫逻辑 68px（2× 贴图 scale=0.5，屏幕高度与 1× 一致）")
	# 序章道具场景（T-043 2× + scale=0.5）：残剑 88→逻辑 44 / 陶罐 40→20 / 木栅 72→36
	await _close_scene(stage)
	gs.call("start_new_journey")
	var pro1: Node = await _open_scene("pro_01")
	var sis: Node = pro1.get("sword_in_stone")
	var sis_spr: Sprite2D = sis.call("get_visual_sprite") as Sprite2D
	_check(sis_spr != null and sis_spr.scale.is_equal_approx(Vector2(0.5, 0.5)) and sis_spr.texture.get_height() == 88 and absf(float(sis.call("get_visual_sprite").get("offset").y) - 0.0) <= 0.01, "石中残剑运行期 2× 88px × scale=0.5 → 逻辑 44px")
	var dests: Array = pro1.get("destructibles") as Array
	var prop_ok: bool = dests.size() >= 5
	for d in dests:
		var dspr: Sprite2D = (d as Node).call("get_visual_sprite") as Sprite2D
		if dspr == null or not dspr.scale.is_equal_approx(Vector2(0.5, 0.5)):
			prop_ok = false
		else:
			var th: int = dspr.texture.get_height()
			if th != 40 and th != 72:
				prop_ok = false
	_check(prop_ok, "陶罐 40px / 木栅 72px 全部 2× 贴图 scale=0.5 → 逻辑 20/36px")
	# 探索道具场景 pro_03 裂墙 2× 136px × scale 0.5 → 逻辑 68
	await _close_scene(pro1)
	gs.call("start_new_journey")
	var pro3: Node = await _open_scene("pro_03")
	var walls: Array = pro3.get("breakable_walls") as Array
	var wall_ok: bool = not walls.is_empty()
	if wall_ok:
		var wvis: Node = (walls[0] as Node).get("_wall_visual") as Node
		var cut: Sprite2D = wvis.get_node_or_null("CrackedWallCutout") as Sprite2D if wvis != null else null
		wall_ok = cut != null and cut.scale.is_equal_approx(Vector2(0.5, 0.5)) and cut.texture.get_height() == 136
	_check(wall_ok, "裂纹砖墙运行期 2× 136px × scale=0.5 → 逻辑 68px（仍可劈碎）")
	await _close_scene(pro3)


# ==================== 3. 世界→HUD 提示框 Clamp ====================
func _test_hint_clamp() -> void:
	print("--- 3. 世界→HUD 提示框屏幕 Clamp ---")
	gs.call("start_new_journey")
	var camp: Node = await _open_scene("camp_temple")
	var player: Node2D = camp.get("player") as Node2D
	var npcs: Array = camp.get("npcs") as Array
	var blacksmith: Node2D = null
	for n in npcs:
		if str((n as Node).get("npc_id")) == "npc_blacksmith":
			blacksmith = n as Node2D
	_check(blacksmith != null, "营地存在失名铸匠 NPC")
	if blacksmith != null:
		# 故意把 NPC 挪到左边缘（模拟截图裁切场景）
		blacksmith.global_position = Vector2(10.0, 230.0)
		player.global_position = Vector2(46.0, 230.0)
		blacksmith.call("set_player_near", true)
		await _frames(3)
		var hint: Control = blacksmith.call("get_hint_panel") as Control
		var lbl: Label = hint.get_node_or_null("HintLabel") as Label if hint != null else null
		_check(hint != null and lbl != null and lbl.text.contains("失名铸匠"), "失名铸匠提示文本为「[E] 对话 · 失名铸匠」")
		_assert_hint_in_view("左边缘 NPC 失名铸匠", hint, blacksmith)
		# 右边缘
		blacksmith.global_position = Vector2(470.0, 230.0)
		player.global_position = Vector2(430.0, 230.0)
		blacksmith.call("set_player_near", true)
		await _frames(3)
		_assert_hint_in_view("右边缘 NPC 失名铸匠", hint, blacksmith)
		blacksmith.global_position = Vector2(142.0, 230.0)

	# 告示牌左边缘
	var notices: Array = camp.get("notice_boards") as Array
	if not notices.is_empty():
		var nb: Node2D = notices[0] as Node2D
		nb.global_position = Vector2(12.0, 230.0)
		player.global_position = Vector2(40.0, 230.0)
		nb.call("set_player_near", true)
		await _frames(3)
		var nhint: Control = nb.get("_hint") as Control
		_assert_hint_in_view("左边缘告示牌", nhint, nb)
		nb.call("set_player_near", false)
	# 引魂灯左边缘
	var lamp: Node2D = camp.get("shrine_lamp") as Node2D
	if lamp != null:
		lamp.global_position = Vector2(16.0, 230.0)
		player.global_position = Vector2(50.0, 230.0)
		lamp.call("set_player_near", true)
		await _frames(3)
		var lhint: Control = lamp.get("_hint_panel") as Control
		_assert_hint_in_view("左边缘引魂灯", lhint, lamp)
		lamp.call("set_player_near", false)
		lamp.global_position = Vector2(244.0, 230.0)
	# 主角微提示（Screen edge）
	player.global_position = Vector2(14.0, 230.0)
	player.call("show_micro_hint", "[J/左键] 挥剑劈木碎陶", 2.2)
	await _frames(2)
	var mhint: Control = player.get("_micro_hint_panel") as Control
	_assert_hint_in_view("左边缘主角微提示", mhint, player)
	await _close_scene(camp)


# ==================== 4. 难度收进设置面板 / HUD 极简角标 ====================
func _test_difficulty_settings() -> void:
	print("--- 4. 难度仅从设置/暂停面板切换 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	# 4.1 标题页
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(3)
	var diff_btns: Dictionary = title.call("get_difficulty_buttons") as Dictionary
	_check(diff_btns.size() == 4, "标题页设置面板内整合 4 档难度按钮")
	# 主菜单未打开设置时不显示任何难度按钮
	var main_visible_diff: int = 0
	for did in diff_btns.keys():
		if (diff_btns[did] as Button).is_visible_in_tree():
			main_visible_diff += 1
	_check(main_visible_diff == 0 and not bool(title.call("is_settings_open")), "标题主菜单无平铺难度按钮/难度行（设置面板关闭时不可见）")
	_check(title.get_node_or_null("DifficultySelector") == null, "标题页根节点不再挂载旧平铺 DifficultySelector")
	title.call("open_settings")
	await _frames(2)
	_check(bool(title.call("is_settings_open")), "标题页「设置」可打开设置面板")
	var visible_diff: int = 0
	for did in diff_btns.keys():
		if (diff_btns[did] as Button).is_visible_in_tree():
			visible_diff += 1
	_check(visible_diff == 4, "设置面板打开后 4 档难度按钮全部可见")
	# 点击 hard 按钮（走正式接口 GameState.set_difficulty(id, "title")）
	(diff_btns["hard"] as Button).emit_signal("pressed")
	await _frames(1)
	_check(str(gs.get("difficulty_id")) == "hard", "标题设置面板可切换难度 → hard")
	(diff_btns["nightmare"] as Button).emit_signal("pressed")
	await _frames(1)
	_check(str(gs.get("difficulty_id")) == "nightmare", "标题设置面板可切换难度 → nightmare")
	var desc: Label = title.get("_difficulty_desc") as Label
	_check(desc != null and desc.text.contains("无间"), "设置面板难度说明同步刷新（%s）" % (desc.text if desc != null else ""))
	title.call("close_settings")
	await _frames(1)
	_check(not bool(title.call("is_settings_open")), "标题设置面板可关闭")
	gs.call("set_difficulty", "normal", "title")
	title.queue_free()
	await _frames(2)

	# 4.2 引魂灯一级面板：无平铺难度按钮，保留设置入口
	var camp: Node = await _open_scene("camp_temple")
	var menu: Node = camp.get("shrine_menu") as Node
	var hud: Node = camp.get("hud") as Node
	var player: Node = camp.get("player") as Node
	gs.set("combat_active", false)
	menu.call("open_menu", "rest")
	await _frames(2)
	var lamp_diff_count: int = 0
	for c in menu.find_children("LampDiff_*", "Button", true, false):
		lamp_diff_count += 1
	_check(lamp_diff_count == 0, "引魂灯一级面板移除平铺 4 档难度按钮")
	var lamp_settings_btn: Button = menu.find_child("LampSettingsButton", true, false) as Button
	_check(lamp_settings_btn != null, "引魂灯一级面板保留单一「设置」入口按钮")
	var rest_info: Label = menu.get("_rest_info_label") as Label
	_check(rest_info != null and not rest_info.text.contains("当前难度"), "引魂灯一级面板不再平铺当前难度信息")
	lamp_settings_btn.emit_signal("pressed")
	await _frames(2)
	_check(not bool(menu.call("is_open")) and bool(hud.call("is_pause_open")) and paused, "引魂灯「设置」入口关闭灯菜单并打开统一暂停设置面板（paused）")
	# 4.3 暂停设置面板 4 档难度 + 音量
	var pbtns: Dictionary = hud.get("_pause_diff_buttons") as Dictionary
	var pvis: int = 0
	for did in pbtns.keys():
		if (pbtns[did] as Button).is_visible_in_tree():
			pvis += 1
	_check(pbtns.size() == 4 and pvis == 4, "游戏内暂停设置面板包含 4 档难度按钮且可见")
	_check(hud.get("_master_slider") != null and hud.get("_bgm_slider") != null and hud.get("_sfx_slider") != null, "游戏内暂停设置面板保留总音量/音乐/音效滑块")
	var before_btn_text: String = str((pbtns["story"] as Button).text)
	(pbtns["story"] as Button).emit_signal("pressed")
	await _frames(1)
	var phint: Label = hud.get("_pause_diff_hint") as Label
	_check(str(gs.get("difficulty_id")) == "story" and phint != null and phint.text.contains("已切换"), "非战斗暂停设置可切换难度 → story（%s）" % (phint.text if phint != null else ""))
	# 战斗中禁切
	gs.set("combat_active", true)
	(pbtns["nightmare"] as Button).emit_signal("pressed")
	await _frames(1)
	_check(str(gs.get("difficulty_id")) == "story", "战斗中暂停设置切换难度被 GameState.set_difficulty 拒绝")
	_check(phint != null and phint.text.contains("战斗中不可切换难度"), "战斗中切换难度给出提示（%s）" % (phint.text if phint != null else ""))
	gs.set("combat_active", false)
	# HUD 极简角标
	hud.call("_on_difficulty_changed", str(gs.get("difficulty_id")))
	var badge_lbl: Label = hud.get("_difficulty_label") as Label
	_check(badge_lbl != null and badge_lbl.text == "游刃", "HUD 仅保留极简难度角标（当前『游刃』，无『难度：』前缀与拥挤长称号）")
	gs.call("set_difficulty", "normal", "menu")
	hud.call("_on_difficulty_changed", str(gs.get("difficulty_id")))
	_check(badge_lbl.text == "寻常", "HUD 极简角标随难度切换 → 寻常")
	# Esc 关闭暂停恢复输入
	var ev: InputEventAction = InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	camp.call("handle_modal_input", ev)
	await _frames(2)
	_check(not bool(hud.call("is_pause_open")) and not paused, "Esc 关闭暂停设置面板并恢复游戏树")
	player.call("clear_all_inputs")
	_check(bool(player.get("controls_enabled")) and not bool(player.get("_is_dead")), "关闭暂停后输入恢复不卡死")
	gs.call("set_difficulty", "normal", "title")
	await _close_scene(camp)

	# 4.4 源码检查平铺难度已收进设置组件
	var tsrc: String = FileAccess.get_file_as_string("res://scenes/title/TitleScene.gd")
	var ssrc: String = FileAccess.get_file_as_string("res://scenes/ui/ShrineLampMenu.gd")
	_check(tsrc.contains("SettingsBackdrop") and tsrc.contains("_settings_vbox"), "标题页难度按钮挂载于 SettingsBackdrop 设置 VBox")
	_check(not ssrc.contains("LampDiff_"), "引魂灯菜单源码不再生成 LampDiff_* 平铺按钮")


# ==================== 5. F 弹反/完美弹反三段状态机 ====================
func _test_parry_state_machine() -> void:
	print("--- 5. 格挡/弹反三段状态机与完美弹反演出 ---")
	# 源码无几何占位线
	for path in ["res://scenes/player/Player.gd", "res://scripts/vfx/ParryDeflectVfx.gd", "res://scripts/vfx/InkExecutionOverlay.gd"]:
		var src: String = FileAccess.get_file_as_string(path)
		_check(not src.contains("draw_line") and not src.contains("Line2D"), "%s 无 draw_line / Line2D 占位几何线" % path.get_file())

	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var stage: Node = await _open_scene("camp_temple")
	var player: Node = stage.get("player") as Node
	var sprite: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("refill_stamina")
	gs.set("stamina", 100.0)
	var started: bool = bool(player.call("start_parry"))
	_check(started and str(player.get("parry_phase")) == "raise" and bool(player.get("_is_blocking")), "F 起手立刻进入 parry_phase=raise 且架刀格挡态")
	_check(absf(float(player.get("_parry_raise_timer")) - 0.08) <= 0.01, "raise 阶段计时器 = 0.08s（实际 %.3f）" % float(player.get("_parry_raise_timer")))
	_check(absf(float(player.get("_parry_stance_timer")) - 0.34) <= 0.01, "hold 阶段预设 PARRY_STANCE_TIME = 0.34s（实际 %.3f）" % float(player.get("_parry_stance_timer")))
	_check(absf(float(_const_val(player, "PARRY_RECOVER_TIME")) - 0.20) <= 0.01, "recover 阶段常量 PARRY_RECOVER_TIME = 0.20s")
	await _physics(2)
	_check(sprite.position != (player.get("_sprite_base_pos") as Vector2) or absf(sprite.rotation) > 0.001, "raise 阶段身体微沉/后倾姿态生效（sprite pos=%s rot=%.3f）" % [str(sprite.position), sprite.rotation])
	_check(not get_nodes_in_group("parry_ghosts").is_empty(), "举刀起手生成真实主角帧半透明残影（parry_ghosts）")
	_check(not get_nodes_in_group("parry_dust").is_empty(), "脚底微尘滑动粒子已生成（CPUParticles2D）")
	var glint: Sprite2D = player.get("_parry_blade_glint") as Sprite2D
	_check(glint != null and glint.visible and glint.texture != null and glint.modulate.a > 0.05, "刀身斜横反光 Sprite 可见（纹理高光，非几何线）")
	_check((sprite.animation == "parry" and sprite.frame == 0) or (sprite.animation == "attack1" and (sprite.frame == 0 or sprite.frame == 2)), "举刀/架势使用主角真实像素帧（%s frame=%d）" % [str(sprite.animation), sprite.frame])

	# 逐帧统计三阶段顺序与模拟帧数（60Hz physics）
	var phases_seen: Array[String] = ["raise"]
	var phase_frames: Dictionary = {"raise": 0, "hold": 0, "recover": 0}
	var hold_start_stance: float = -1.0
	var rec_start_recover: float = -1.0
	var guard_i: int = 0
	while guard_i < 200:
		await physics_frame
		guard_i += 1
		var ph: String = str(player.get("parry_phase"))
		if ph != phases_seen[phases_seen.size() - 1]:
			phases_seen.append(ph)
		if phase_frames.has(ph):
			phase_frames[ph] = int(phase_frames[ph]) + 1
		if ph == "hold" and hold_start_stance < 0.0:
			hold_start_stance = float(player.get("_parry_stance_timer"))
		if ph == "recover" and rec_start_recover < 0.0:
			rec_start_recover = float(player.get("_parry_recover_timer"))
		if ph == "none":
			break
	_check(phases_seen == ["raise", "hold", "recover", "none"], "F 触发后严格依次进入 raise → hold → recover → none（实际 %s）" % str(phases_seen))
	var raise_f: int = int(phase_frames["raise"])
	var hold_f: int = int(phase_frames["hold"])
	var rec_f: int = int(phase_frames["recover"])
	_check(raise_f >= 3 and raise_f <= 7, "raise 持续约 0.08s（%d 物理帧 ≈ %.3fs）" % [raise_f, float(raise_f) / 60.0])
	_check(hold_f >= 17 and hold_f <= 25, "hold 持续约 0.34s（%d 物理帧 ≈ %.3fs）" % [hold_f, float(hold_f) / 60.0])
	_check(rec_f >= 9 and rec_f <= 15, "recover 持续约 0.20s（%d 物理帧 ≈ %.3fs）" % [rec_f, float(rec_f) / 60.0])
	_check(hold_start_stance >= 0.32 and hold_start_stance <= 0.35, "进入 hold 时姿态计时器约 0.34s（%.3f）" % hold_start_stance)
	_check(rec_start_recover >= 0.18 and rec_start_recover <= 0.21, "进入 recover 时后摇计时器约 0.20s（%.3f）" % rec_start_recover)
	_check(sprite.position.is_equal_approx(player.get("_sprite_base_pos") as Vector2) and absf(sprite.rotation) < 0.001 and sprite.scale.is_equal_approx(player.get("_sprite_base_scale") as Vector2), "recover 结束收刀回稳（sprite 姿态/缩放复位）")

	# 完美弹反：0.12s 顿帧 + 冷白闪屏 + 十字火花粒子 + 墨色冲击波环 + 振臂反弹
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var dummy: Node = mob_scene.instantiate()
	var dcfg: Dictionary = {"id": "v71_parry_dummy", "name": "弹反试靶", "tier": "common", "max_hp": 500, "max_poise": 140, "attack_damage": 20, "xp_reward": 1, "x": 268, "y": 230}
	dummy.call("configure", dcfg, 230.0)
	stage.add_child(dummy)
	(stage.get("_enemy_cfg_by_id") as Dictionary)[str(dcfg["id"])] = dcfg
	(stage.get("_enemy_nodes_by_id") as Dictionary)[str(dcfg["id"])] = dummy
	dummy.connect("defeated", Callable(stage, "_on_enemy_defeated"))
	dummy.set_physics_process(false)
	await _frames(2)
	player.global_position = Vector2(226.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("refill_stamina")
	gs.set("stamina", 100.0)
	gs.set("ink_intent", 0.0)
	player.set("_parry_window_timer", 0.0)
	player.set("_is_dashing", false)
	gs.call("cancel_hitstop")
	var poise_before: float = float(dummy.get("current_poise"))
	var slow_tok_before: int = int(gs.get("_slowmo_token"))
	var parry_ok: bool = bool(player.call("start_parry"))
	var accepted: bool = bool(player.call("take_hit", 20, dummy.global_position.x, dummy, false))
	# V8.3 稳定性：触发瞬间采样 + 轮询观测 hitstop→slowmo→恢复，避免实时计时/日志 I/O 抖动造成偶发假失败
	var ts_trigger: float = Engine.time_scale
	var slow_tok_after: int = int(gs.get("_slowmo_token"))
	var poise_after: float = float(dummy.get("current_poise"))
	var hud_ht_ms: int = int(player.get("_parry_hitstop_ms"))
	var gs_ht_ms: int = int(gs.get("last_hitstop_duration_ms"))
	var flash_rect: ColorRect = player.get("_parry_flash_rect") as ColorRect
	var flash_count0: int = int(player.get("_parry_flash_count"))
	var flash_visible0: bool = flash_rect != null and flash_rect.visible and flash_rect.color.a > 0.1
	var flash_color_r: float = flash_rect.color.r if flash_rect != null else 0.0
	var flash_color_g: float = flash_rect.color.g if flash_rect != null else 0.0
	var flash_color_b: float = flash_rect.color.b if flash_rect != null else 0.0
	var flash_color_a: float = flash_rect.color.a if flash_rect != null else 0.0
	var parry_phase0: String = str(player.get("parry_phase"))
	var parry_bounce0: float = float(player.get("_parry_bounce_timer"))
	var vfx_list: Array = get_nodes_in_group("parry_vfx")
	var vfx_spark_ok: bool = false
	var vfx_ring_ok: bool = false
	if not vfx_list.is_empty():
		var vfx: Node = vfx_list[vfx_list.size() - 1]
		var cross_spr: Sprite2D = vfx.get("_cross") as Sprite2D
		var ring_spr: Sprite2D = vfx.get("_ring") as Sprite2D
		var sparks: CPUParticles2D = vfx.get("spark_particles") as CPUParticles2D
		var inkp: CPUParticles2D = vfx.get("ink_particles") as CPUParticles2D
		vfx_spark_ok = cross_spr != null and cross_spr.texture != null and cross_spr.texture.get_width() >= 24 and sparks != null and sparks.texture != null and int(sparks.amount) >= 16
		vfx_ring_ok = ring_spr != null and ring_spr.texture != null and ring_spr.texture.get_width() >= 64 and inkp != null and inkp.texture != null
	var t_start_ms: int = Time.get_ticks_msec()
	var flash_faded: bool = false
	var flash_hidden_before_slowmo: bool = false
	var slowmo_seen: bool = false
	var restored_seen: bool = false
	var ts_slow_sample: float = 0.0
	var ts_restored_sample: float = 0.0
	while Time.get_ticks_msec() - t_start_ms < 900:
		await process_frame
		var ts_now: float = Engine.time_scale
		var flash_now: bool = flash_rect != null and flash_rect.visible and flash_rect.color.a >= 0.02
		if not flash_now:
			flash_faded = true
		if ts_now > 0.10 and ts_now < 0.90:
			if not slowmo_seen:
				ts_slow_sample = ts_now
				flash_hidden_before_slowmo = not flash_now
			slowmo_seen = true
		if ts_now >= 0.95 and slowmo_seen:
			restored_seen = true
			ts_restored_sample = ts_now
			break
	_check(parry_ok and not accepted, "弹反窗口内受击完全格挡（不扣血）")
	_check(is_equal_approx(float(gs.get("stamina")), float(gs.get("max_stamina"))), "完美弹反瞬间回满体力")
	_check(float(gs.get("ink_intent")) >= 35.0, "完美弹反猛涨墨意（+%.0f）" % float(gs.get("ink_intent")))
	_check(poise_after <= poise_before - 100.0, "完美弹反高额破韧（%.0f → %.0f）" % [poise_before, poise_after])
	_check(hud_ht_ms == 120 and gs_ht_ms == 120, "完美弹反触发 0.12s 顿帧（_parry_hitstop_ms=120 / GameState.last_hitstop_duration_ms=120）")
	_check(absf(ts_trigger - 0.04) < 0.06, "完美弹反顿帧瞬间 time_scale 进入≈0.04 冻结（%.3f）" % ts_trigger)
	_check(slow_tok_after > slow_tok_before, "完美弹反后续 0.15s 慢动作 token 已排队（不被顿帧吞掉）")
	_check(flash_count0 >= 1 and flash_rect != null and flash_visible0, "极短冷白闪屏已触发（CanvasLayer 全屏 ColorRect）")
	_check(flash_rect != null and flash_color_b > flash_color_r and flash_color_g > 0.85, "闪屏为冷白（非刺眼纯白久留）：color=(%.2f,%.2f,%.2f,%.2f)" % [flash_color_r, flash_color_g, flash_color_b, flash_color_a])
	_check(parry_phase0 == "hold" and parry_bounce0 > 0.0, "完美弹反切入反弹振臂状态（parry_phase=hold, bounce>0）")
	_check(not vfx_list.is_empty(), "完美弹反生成专属 ParryDeflectVfx 节点")
	_check(vfx_spark_ok, "刀刃交击十字金属火花：程序纹理十字星芒 Sprite + 火花粒子 CPUParticles2D")
	_check(vfx_ring_ok, "墨色冲击波环：程序纹理枯笔墨环 Sprite + 墨滴飞溅粒子")
	_check(flash_faded, "冷白闪屏约 0.06s 内快速消退（不久留刺眼）")
	_check(ts_trigger < 0.08, "完美弹反顿帧瞬间保持冻结（time_scale=%.2f）" % ts_trigger)
	_check(slowmo_seen and ts_slow_sample > 0.10 and ts_slow_sample < 0.90, "0.12s 顿帧结束后进入 0.15s 慢动作（time_scale=%.2f）" % ts_slow_sample)
	_check(restored_seen and absf(ts_restored_sample - 1.0) < 0.08, "慢动作结束后恢复 time_scale=1.0（实际 %.2f）" % ts_restored_sample)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	dummy.queue_free()
	await _frames(2)
	await _close_scene(stage)


# ==================== 6. 「一笔绝墨」三拍处决 ====================
func _test_execution_three_beats() -> void:
	print("--- 6. 一笔绝墨三拍演出与延迟血墨/战利品喷泉 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "story", "title")
	gs.set("difficulty_id", "story")
	var stage: Node = await _open_scene("camp_temple")
	var player: Node = stage.get("player") as Node
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var cfg: Dictionary = {"id": "v71_exec_dummy", "name": "试斩墨影", "tier": "common", "archetype": "melee", "max_hp": 420, "max_poise": 30, "attack_damage": 4, "xp_reward": 40, "drop_item_id": "ink_jade_shard", "guaranteed_drops": ["key_iron"], "x": 300, "y": 230}
	var dummy: Node2D = mob_scene.instantiate() as Node2D
	dummy.call("configure", cfg, 230.0)
	stage.add_child(dummy)
	(stage.get("_enemy_cfg_by_id") as Dictionary)[str(cfg["id"])] = cfg
	(stage.get("_enemy_nodes_by_id") as Dictionary)[str(cfg["id"])] = dummy
	dummy.connect("defeated", Callable(stage, "_on_enemy_defeated"))
	dummy.set_physics_process(false)
	await _frames(2)
	player.global_position = Vector2(240.0, 230.0)
	player.call("set_facing", 1)
	dummy.call("take_poise_damage", 999.0)
	_check(bool(dummy.call("is_executable")), "试靶打空韧性可处决")
	var start_player_x: float = player.global_position.x
	var target_x: float = dummy.global_position.x
	# 预热书法飞白纹理（正式运行在 Overlay _ready 已预热，测试进程同样提前生成避免同步卡顿影响节拍测量）
	var slash_tex_pre: Texture2D = VfxTextures.get_execution_slash(false)
	_check(slash_tex_pre != null and slash_tex_pre.get_width() >= 480 and slash_tex_pre.get_height() >= 270, "Beat3 巨型斜向书法飞白横斩程序化纹理就绪（%dx%d）" % [slash_tex_pre.get_width() if slash_tex_pre != null else 0, slash_tex_pre.get_height() if slash_tex_pre != null else 0])
	var xp_before: int = int(gs.get("xp"))
	var lvl_before: int = int(gs.get("level"))
	var energies_before: int = int(gs.call("get_total_ink_energy"))
	_toasts.clear()
	# 重置技能树影响（避免等级/机制干扰）
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	_check(exec_ok and bool(dummy.get("was_executed")) and int(dummy.get("current_hp")) <= 0, "「一笔绝墨」命中并立即判定敌人死亡（不站桩）")
	_check(str(gs.get("current_chapter_id")) != "" and bool(gs.get("execution_active")), "处决开启演出锁（GameState.execution_active）")
	_check(bool(player.get("execution_active")) and int(player.get("execution_beat")) == 1, "Beat1 瞬步突进开始：execution_active=true, execution_beat=1")
	var canvas_obj: Variant = ov.get("_exec_canvas")
	_check(canvas_obj != null and bool((canvas_obj as Node).get("active")) and int(ov.call("get_current_beat")) == 1, "InkExecutionOverlay 三拍画布启动且处于 Beat1（旧 _exec_canvas.active 兼容）")
	_check(absf(float(_const_val(ov, "EXEC_DASH_TIME")) - 0.14) <= 0.001 and absf(float(_const_val(ov, "EXEC_IAIDO_HOLD")) - 0.18) <= 0.001 and absf(float(_const_val(ov, "EXEC_BURST_DELAY")) - 0.20) <= 0.001,
		"处决节拍常量：DASH=0.14s / IAIDO_HOLD=0.18s / BURST_DELAY=0.20s")
	_check(int(_const_val(player, "EXEC_AFTERIMAGE_COUNT")) == 3, "三段黑墨残影数量常量 = 3")
	# 双倍经验/掉落立即入账兼容旧测试
	var xp_gained: int = int(gs.get("xp")) - xp_before + (int(gs.get("level")) - lvl_before) * 100
	_check(xp_gained >= 80, "处决双倍经验立即入账（xp/level 增量≥80，实际 %d）" % xp_gained)
	var saw_double_toast: bool = false
	for t in _toasts:
		if t.contains("双倍掉落"):
			saw_double_toast = true
	_check(saw_double_toast and int(gs.call("get_total_ink_energy")) > energies_before, "处决双倍掉落生效（墨能提升 + 弹出双倍掉落提示）")
	# 掉落拾取节点立即存在但延迟 0.2s 才显形
	var hidden_pickups: int = 0
	var total_pickups: int = 0
	for c in stage.get_children():
		if c.get_script() != null and c is Area2D and c.get("item_id") != null and not str(c.get("item_id")).is_empty():
			total_pickups += 1
			if not (c as CanvasItem).visible or bool(c.get("_delayed")):
				hidden_pickups += 1
	_check(total_pickups >= 1 and hidden_pickups == total_pickups, "双倍战利品 LootPickup 已创建但视觉/拾取延迟（隐藏 %d/%d）" % [hidden_pickups, total_pickups])
	_check(int(stage.get("execution_fountain_count")) == 0, "延迟 0.2s 前战利品喷泉尚未爆发（count=0）")

	# 等待 Beat2 居合定格
	var beat2_frames: int = 0
	var dash_frames: int = 0
	while int(player.get("execution_beat")) == 1 and dash_frames < 40:
		await physics_frame
		dash_frames += 1
	var at_beat2: bool = int(player.get("execution_beat")) == 2
	_check(at_beat2 and dash_frames >= 4 and dash_frames <= 13, "Beat1 瞬步突进持续约 0.14s（%d 物理帧 ≈ %.3fs）" % [dash_frames, float(dash_frames) / 60.0])
	var moved: float = absf(player.global_position.x - start_player_x)
	var standoff_ok: bool = player.global_position.x < target_x and absf(player.global_position.x - (target_x - 30.0)) <= 3.0
	_check(moved >= 20.0 and standoff_ok, "Beat1 玩家实际突进贴近敌人身前（位移 %.1fpx，停于目标前 %.1fpx，不穿模不越过）" % [moved, target_x - player.global_position.x])
	_check(int(player.get("execution_afterimages_spawned")) == 3 and get_nodes_in_group("execution_afterimages").size() >= 1, "瞬步留下 3 帧黑墨残影（spawned=%d，当前存活 %d）" % [int(player.get("execution_afterimages_spawned")), get_nodes_in_group("execution_afterimages").size()])
	await _frames(1)
	_check(int(ov.call("get_current_beat")) == 2, "Overlay 同步进入 Beat2 居合定格")
	var p_sprite: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	_check(p_sprite.animation == "attack2" and p_sprite.frame == 0 and absf(p_sprite.scale.y) < 0.96, "Beat2 反手居合定格使用主角真实 attack2 帧 + 压低重心挤压（scale.y=%.2f）" % p_sprite.scale.y)
	# 居中计时 0.18s 定格（约 11 物理帧）
	while int(player.get("execution_beat")) == 2 and beat2_frames < 40:
		await physics_frame
		beat2_frames += 1
	_check(int(player.get("execution_beat")) == 3 and beat2_frames >= 8 and beat2_frames <= 15, "Beat2 蓄势居合定格约 0.18s（%d 物理帧 ≈ %.3fs）" % [beat2_frames, float(beat2_frames) / 60.0])
	# Beat3：巨型斜向书法飞白横斩贯屏 + 朱砂落款印章重重盖下
	await _frames(1)
	_check(int(ov.call("get_current_beat")) == 3 and p_sprite.animation == "attack1", "Beat3 横斩收势使用主角真实 attack1 帧且 Overlay 节拍=3")
	# 印章出现并重重盖下（缩放从 >1.2 压至 ~1.0）
	var seal_panel: PanelContainer = ov.get("_seal_panel") as PanelContainer
	var seal_label: Label = ov.get("_seal_label") as Label
	var seal_seen: bool = false
	var seal_scale_peak: float = 0.0
	for _i in range(20):
		await physics_frame
		if seal_panel != null and seal_panel.visible:
			seal_seen = true
			seal_scale_peak = maxf(seal_scale_peak, seal_panel.scale.x)
			break
	_check(seal_seen and seal_label != null and seal_label.visible and seal_label.text.contains("一笔") and seal_label.text.contains("绝墨"), "Beat3 朱砂落款印章「一笔绝墨」出现")
	_check(seal_scale_peak >= 1.2, "朱砂印章带重重盖下压印冲击（首次出现 scale=%.2f ≥ 1.2）" % seal_scale_peak)
	var seal_bg: StyleBoxFlat = seal_panel.get_theme_stylebox("panel") as StyleBoxFlat if seal_panel != null else null
	_check(seal_bg != null and seal_bg.bg_color.r > 0.6 and seal_bg.bg_color.g < 0.35 and seal_bg.bg_color.b < 0.3, "印章为 PALETTE 朱砂红底 + 宣纸白字（bg=%s）" % (str(seal_bg.bg_color) if seal_bg != null else "null"))
	# 0.2s 延迟：印章/横斩后先无血色爆发，延迟到点后血墨炸裂 + 双倍战利品喷泉
	var pre_burst_ok: bool = not bool(player.get("execution_burst_fired")) and int(stage.get("execution_fountain_count")) == 0 and get_nodes_in_group("execution_burst_vfx").is_empty()
	_check(pre_burst_ok, "Beat3 横斩/印章后 0.2s 延迟窗口内血墨与喷泉尚未爆发")
	var delay_frames: int = 0
	while not bool(player.get("execution_burst_fired")) and delay_frames < 40:
		await physics_frame
		delay_frames += 1
	_check(bool(player.get("execution_burst_fired")) and delay_frames >= 6 and delay_frames <= 18, "延迟约 0.2s 后触发血墨炸裂（%d 物理帧 ≈ %.3fs）" % [delay_frames, float(delay_frames) / 60.0])
	_check(int(stage.get("execution_fountain_count")) >= 1, "RoomSceneBase.on_execution_burst 触发双倍战利品喷泉")
	_check(not get_nodes_in_group("execution_burst_vfx").is_empty(), "血墨炸裂粒子节点已生成（黑墨+朱砂+暗红墨雾）")
	_check(not get_nodes_in_group("execution_loot_fountain").is_empty(), "双倍战利品喷泉节点已生成（光柱+物品图标弹跳）")
	var burst_vfx: Node = get_nodes_in_group("execution_burst_vfx")[0]
	_check(burst_vfx.get("blood_particles") != null and burst_vfx.get("crimson_particles") != null and burst_vfx.get("mist_particles") != null, "血墨炸裂包含血墨/朱砂/墨雾三层粒子")
	var pickup_visible_after: int = 0
	for c in stage.get_children():
		if c.get_script() != null and c is Area2D and c.get("item_id") != null and not str(c.get("item_id")).is_empty():
			if (c as CanvasItem).visible and not bool(c.get("_delayed")):
				pickup_visible_after += 1
	_check(pickup_visible_after >= 1, "延迟到点后战利品 LootPickup 显形可拾取（%d 个）" % pickup_visible_after)
	# 操作恢复与不卡死
	var finish_frames: int = 0
	while bool(player.get("execution_active")) and finish_frames < 60:
		await physics_frame
		finish_frames += 1
	_check(not bool(player.get("execution_active")) and int(player.get("execution_beat")) == 0 and not bool(gs.get("execution_active")), "处决演出约 0.6s 内结束并释放演出锁")
	_check(finish_frames >= 4 and finish_frames <= 22, "延迟炸裂余波后约 0.08s 恢复操作（%d 物理帧）" % finish_frames)
	_check(bool(player.get("controls_enabled")) and not bool(player.get("_is_dead")), "处决结束玩家存活且控制恢复")
	player.call("set_facing", 1)
	player.call("_queue_attack", "light", 1)
	_check(bool(player.get("_is_attacking")), "处决后立即可接普通攻击（无输入卡死）")
	player.call("clear_all_inputs")
	# 清理残留 Overlay 演出
	if canvas_obj != null:
		(canvas_obj as Node).set("active", false)
		(canvas_obj as Node).set("visible", false)
	if seal_panel != null:
		seal_panel.visible = false
	if seal_label != null:
		seal_label.visible = false
	await _close_scene(stage)


# ==================== 7. 三场 Boss/精英处决三拍回归 ====================
func _test_bosses_execution_regression() -> void:
	print("--- 7. 三场 Boss/精英处决三拍不卡死回归 ---")
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene

	# 7.1 断碑执事（ch1_02 精英）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room_c2: Node = await _open_scene("ch1_02")
	var elite: Node = room_c2.get_node_or_null("Enemy_ch1_elite_stele_warden")
	_check(elite != null, "ch1_02 生成精英断碑执事")
	if elite != null:
		var elite_spr: AnimatedSprite2D = elite.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(elite_spr != null and absf(elite_spr.scale.x - 0.5) <= 0.08 and absf(elite_spr.scale.y - 0.5) <= 0.08 and absf(float(elite.get("_visual_height")) - 96.0) <= 1.0, "断碑执事运行期 2× 贴图 scale=0.5，逻辑显示 96px")
		elite.call("take_poise_damage", float(elite.get("max_poise")) + 10.0)
		var pc2: Node = room_c2.get("player") as Node
		pc2.global_position = (elite as Node2D).global_position + Vector2(-26.0, 0.0)
		pc2.call("set_facing", 1)
		pc2.call("clear_all_inputs")
		gs.call("cancel_hitstop")
		var ok_e: bool = bool(pc2.call("try_execute_nearby"))
		_check(ok_e and bool(elite.get("was_executed")) and bool(pc2.get("execution_active")) and int(pc2.get("execution_beat")) == 1, "断碑执事处决触发三拍 Beat1（瞬步突进）")
		for _i in range(70):
			await physics_frame
			if not bool(pc2.get("execution_active")):
				break
		_check(not bool(pc2.get("execution_active")) and bool(pc2.get("controls_enabled")), "断碑执事处决三拍走完不卡死")
	await _close_scene(room_c2)

	# 7.2 守桥人·墨蛟（ch1_04 Boss）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room_c4: Node = await _open_scene("ch1_04")
	var bm: Node = room_c4.get("active_boss") as Node
	_check(bm != null, "ch1_04 生成守桥人·墨蛟 Boss")
	if bm != null:
		var m_spr: Sprite2D = bm.get("_sprite") as Sprite2D
		_check(m_spr != null and absf(m_spr.scale.x - 0.5) <= 0.08 and absf(m_spr.scale.y - 0.5) <= 0.08 and m_spr.texture != null and m_spr.texture.resource_path.ends_with("boss-mojia-pixel.png") and m_spr.texture.get_width() == 1536 and m_spr.texture.get_height() == 320, "墨蛟运行期 2× 像素 sheet（1536×320）scale≈0.5，逻辑高度 100px")
		var m_hp: int = int(bm.get("max_hp"))
		bm.call("take_hit", int(round(float(m_hp) * 0.52)), Vector2(40, 0), true, 1)
		bm.call("take_hit", int(round(float(m_hp) * 0.33)), Vector2(40, 0), true, 1)
		bm.call("take_poise_damage", float(bm.get("max_poise")) + 60.0)
		var pc4: Node = room_c4.get("player") as Node
		pc4.global_position = (bm as Node2D).global_position + Vector2(-30.0, 0.0)
		pc4.call("set_facing", 1)
		pc4.call("clear_all_inputs")
		gs.call("cancel_hitstop")
		var ok_m: bool = bool(pc4.call("try_execute_nearby"))
		_check(ok_m and bool(bm.get("was_executed")) and bool(pc4.get("execution_active")) and int(pc4.get("execution_beat")) == 1, "墨蛟处决触发三拍 Beat1")
		for _i in range(70):
			await physics_frame
			if not bool(pc4.get("execution_active")):
				break
		_check(not bool(pc4.get("execution_active")) and bool(pc4.get("controls_enabled")) and bool(gs.call("is_chapter2_seal_opened")), "墨蛟处决三拍走完、不卡死且章末封印门逻辑正常")
	await _close_scene(room_c4)

	# 7.3 焚门守卫（pro_04 序章 Boss）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room_pro4: Node = await _open_scene("pro_04")
	var bg: Node = room_pro4.get("active_boss") as Node
	_check(bg != null, "pro_04 生成序章 Boss 焚门守卫")
	if bg != null:
		var gspr: AnimatedSprite2D = bg.get("_sprite") as AnimatedSprite2D
		_check(gspr != null and absf(gspr.scale.x - 0.5) <= 0.08 and absf(gspr.scale.y - 0.5) <= 0.08 and gspr.sprite_frames != null, "焚门守卫运行期 2× 贴图 scale≈0.5（逻辑 100px）")
		bg.call("take_hit", int(round(float(bg.get("max_hp")) * 0.52)), Vector2(30, 0), true, 1)
		for _w in range(60):
			await physics_frame
			if not bool(bg.call("is_phase_invulnerable")):
				break
		bg.call("take_hit", int(bg.get("current_hp")), Vector2(30, 0), true, 1)
		_check(bool(bg.call("is_executable")), "焚门守卫残血破韧可处决")
		var pg: Node = room_pro4.get("player") as Node
		pg.global_position = (bg as Node2D).global_position + Vector2(-28.0, 0.0)
		pg.call("set_facing", 1)
		pg.call("clear_all_inputs")
		gs.call("cancel_hitstop")
		var ok_g: bool = bool(pg.call("try_execute_nearby"))
		_check(ok_g and bool(bg.get("was_executed")) and int(bg.get("current_hp")) <= 0 and bool(pg.get("execution_active")) and int(pg.get("execution_beat")) == 1, "焚门守卫处决触发三拍 Beat1 并立即判定击败")
		_check(bool(gs.get("prologue_cleared")), "处决焚门守卫后标记序章通关")
		# 屏蔽 1.2s 后自动标题演出，避免测试末尾触发场景切换
		ov.set("_is_playing_title", true)
		for _i in range(70):
			await physics_frame
			if not bool(pg.get("execution_active")):
				break
		_check(not bool(pg.get("execution_active")) and bool(pg.get("controls_enabled")), "焚门守卫处决三拍走完不卡死")
		await _wait_real(0.35)
		ov.set("_is_playing_title", false)
		if ov.get("_exec_canvas") != null:
			(ov.get("_exec_canvas") as Node).set("active", false)
			(ov.get("_exec_canvas") as Node).set("visible", false)
		if ov.get("_seal_panel") != null:
			(ov.get("_seal_panel") as CanvasItem).visible = false
	await _close_scene(room_pro4)
	gs.call("start_new_journey")
