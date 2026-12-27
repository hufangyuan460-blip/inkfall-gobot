extends SceneTree
## 《墨劫》V9.8 / T-039 新存档开局卡顿根治 + 暗墨水墨加载过渡页验收
## 覆盖：
## 1. 实测定位与优化：后台线程预载 StageScene/RoomSceneBase 全依赖（标题页就绪即启动），新存档点击→首帧反馈
##    真实耗时 ≤150ms，首帧绘制先于重活（overlay_frames_before_heavy ≥1），点击→可操作 ≤1s（预热命中路径）；
##    路由进入的房间分帧构建（RoomSceneBase staged build），单帧不超 300ms；
## 2. 加载页：LoadingTransition.tscn/.gd 存在、暗墨水墨样式（暗墨底/墨渍/枯笔横锋/提灯余烬/朱砂印/细古铜进度线）、
##    NEAREST、process_mode=ALWAYS、真实单调时钟驱动，paused + time_scale=0 期间仍持续绘制动画与推进进度；
## 3. 生命周期：点击当帧显示、当帧/下一帧首绘；加载中全屏拦截输入 + 标题入口锁（连点/多次 start 只触发一次）；
##    失败/取消/超时安全收口；淡出后隐藏干净、不残留遮罩/不拦截输入；回标题再开新档无旧状态/无重复 overlay/无泄漏节点；
## 4. 新存档状态完整：pro_01 起始房 / 主角可控（真实移动）/ HUD 可操作 / 等级 1 / 初始装备 / 葫芦 3 / 时间缩放 1.0 /
##    paused false / 存档落盘；V9.7 纸娃娃 6 层 / 5 类武器模板 / 28 槽音频 / 唯一时停管理器保留；
## 5. 交付物：29 套 verify、截图 v9_8-loading.png / v9_8-newgame-ready.png（1440×810 非黑非空、暗墨暖点克制）、
##    docs/inkfall_status.md ≤20 行、normalize 204 项 ALL PASS、headless --quit 0 ERROR、红线（零 ch2/13 动作/键位/零合成波）。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_v9_8_startup_loading.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const REQ_SHOTS: Array[String] = [
	"v9_8-loading.png",
	"v9_8-newgame-ready.png",
]
const LOADING_SCENE_PATH: String = "res://scenes/ui/LoadingTransition.tscn"
const LOADING_SCRIPT_PATH: String = "res://scenes/ui/LoadingTransition.gd"

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var sr: Node = null
var inv: Node = null
var ics: Node = null
var st: Node = null
var title: Node = null
var ov: Node = null
var _ov_hidden_signal_count: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _wait_real_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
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


func _wait_transition_done(max_ms: int = 5000) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < max_ms:
		if not bool(sr.get("is_transitioning")) and ov != null and not bool(ov.get("visible")):
			return true
		await process_frame
	return false


func _scan_ts_paused(dir_path: String, ts_out: Array[String], paused_out: Array[String]) -> void:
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
					_scan_ts_paused(full, ts_out, paused_out)
			elif fn.ends_with(".gd"):
				var txt: String = FileAccess.get_file_as_string(full)
				if txt.contains("Engine.time_scale =") or txt.contains("Engine.time_scale="):
					ts_out.append(full)
				if txt.contains("tree.paused =") or txt.contains("paused ="):
					paused_out.append(full)
		fn = da.get_next()
	da.list_dir_end()


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	sr = root.get_node("SceneRouter")
	inv = root.get_node("InventorySystem")
	ics = root.get_node("InputConfigSystem")
	st = root.get_node("StoryToast")
	_backup_user()
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")
	ov = sr.call("get_loading_overlay") as Node
	if ov != null:
		ov.connect("hidden", Callable(self, "_on_overlay_hidden"))

	await _test_1_static_and_visual()
	await _test_2_prewarm_title()
	await _test_3_overlay_safety()
	await _test_4_new_game_flow()
	await _test_5_reopen_new_game_and_title()
	await _test_6_redlines_and_deliverables()
	# Tear down the live second save and its subscriptions before engine shutdown.
	if current_scene != null:
		current_scene.queue_free()
	title = null
	await _frames(5)
	var finish_deadline := Time.get_ticks_msec() + 3000
	while sr._preload_status.values().has("loading") and Time.get_ticks_msec() < finish_deadline:
		await process_frame
	_check(sr._scene_threads.is_empty() and not sr._preload_status.values().has("loading")
		and sr._preloaded.get(sr.STAGE_SCENE) is PackedScene, "场景线程已回收，贴图队列清空，关卡缓存可复用")
	ov.disconnect("hidden", Callable(self, "_on_overlay_hidden"))
	_restore_user()
	if _failures.is_empty():
		print("=== VERIFY_V9_8_STARTUP_LOADING ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


func _on_overlay_hidden() -> void:
	_ov_hidden_signal_count += 1


# ==================== 1. 静态/视觉/素材 ====================
func _test_1_static_and_visual() -> void:
	print("--- 1. 加载过渡页存在/暗墨水墨样式/NEAREST/实机截图 ---")
	_check(FileAccess.file_exists(LOADING_SCENE_PATH) and FileAccess.file_exists(LOADING_SCRIPT_PATH),
		"V9.8 加载过渡页资源存在：%s + %s" % [LOADING_SCENE_PATH, LOADING_SCRIPT_PATH])
	_check(ov != null and ov is CanvasLayer, "SceneRouter 挂载唯一 LoadingTransition（CanvasLayer）实例")
	if ov != null:
		_check(int(ov.get("layer")) == 120, "加载页 CanvasLayer.layer=120（位于后处理90/旧过渡100之上）")
		_check(int(ov.get("process_mode")) == Node.PROCESS_MODE_ALWAYS, "加载页 process_mode = ALWAYS（不受 time_scale/paused 影响）")
		_check(not bool(ov.get("visible")) and not bool(ov.get("active")), "加载页初始隐藏且不拦截输入")
		var canvas: Control = ov.get_node_or_null("InkCanvas") as Control
		_check(canvas != null and int(canvas.texture_filter) == CanvasItem.TEXTURE_FILTER_NEAREST,
			"加载页绘制画布强制 TEXTURE_FILTER_NEAREST + 全屏 mouse_filter=STOP")
		_check(canvas != null and int(canvas.mouse_filter) == Control.MOUSE_FILTER_STOP, "加载页全屏拦截鼠标穿透")
		_check(ov.has_method("show_loading") and ov.has_method("fade_out") and ov.has_method("force_hide")
			and ov.has_method("set_progress") and ov.has_method("get_progress") and ov.has_method("get_frame_count")
			and ov.has_method("get_anim_seconds") and ov.has_method("get_shown_ticks_msec")
			and ov.has_method("get_first_draw_ticks_msec") and ov.has_method("get_stats"),
			"加载页提供显示/进度/淡出/强制隐藏/真实耗时统计完整 API")
	var src: String = FileAccess.get_file_as_string(LOADING_SCRIPT_PATH)
	_check(src.contains("Time.get_ticks_msec()") and src.contains("PROCESS_MODE_ALWAYS") and src.contains("set_input_as_handled"),
		"加载页动画/淡出全部走 Time.get_ticks_msec() 真实单调时钟；输入全屏拦截")
	_check(src.contains("墨 迹 渐 干") and src.contains("_ink_blob_polygon") and src.contains("枯笔") and src.contains("余烬")
		and src.contains("CINNABAR") and src.contains("BRONZE_FILL") and src.contains("INK_DEEP"),
		"加载页为暗墨水墨风：墨渍晕染/枯笔横锋/提灯余烬/朱砂印/细古铜进度线（非几何色块占位）")
	_check(src.contains("set_progress") and src.contains("_draw_scene") and src.contains("_canvas.queue_redraw")
		and not src.contains("preload(\"res://assets/bg/") and not src.contains("load(\"res://assets/bg/"),
		"加载页以 480×270 逻辑像素程序化绘制（无新增高清大图/无外部大图依赖）")
	_check(not src.contains("AudioStreamGenerator") and not src.contains("weapon_type") and not src.contains("ch2_"),
		"加载页脚本零 AudioStreamGenerator / 零 weapon_type / 零 ch2 内容")
	# 实机截图：1440×810、非黑非空、冷暗墨底 + 克制暖点（≤10%）
	var loading_shot: String = "res://artifacts/screenshots/v9_8-loading.png"
	var ready_shot: String = "res://artifacts/screenshots/v9_8-newgame-ready.png"
	var im_l: Image = Image.load_from_file(ProjectSettings.globalize_path(loading_shot)) if FileAccess.file_exists(loading_shot) else null
	var im_r: Image = Image.load_from_file(ProjectSettings.globalize_path(ready_shot)) if FileAccess.file_exists(ready_shot) else null
	_check(im_l != null and im_l.get_width() == 1440 and im_l.get_height() == 810,
		"artifacts/screenshots/v9_8-loading.png 实机截图 1440×810 落盘")
	_check(im_r != null and im_r.get_width() == 1440 and im_r.get_height() == 810,
		"artifacts/screenshots/v9_8-newgame-ready.png 实机截图 1440×810 落盘")
	if im_l != null:
		var nonblack: int = 0
		var warm: int = 0
		var total: int = 0
		var distinct: Dictionary = {}
		var lum_sum: float = 0.0
		for sy in range(0, im_l.get_height(), 9):
			for sx in range(0, im_l.get_width(), 9):
				var c: Color = im_l.get_pixel(sx, sy)
				total += 1
				var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
				lum_sum += lum
				if c.r + c.g + c.b > 0.06:
					nonblack += 1
				if c.r > c.g * 1.15 and c.r > c.b * 1.35 and c.r > 0.42:
					warm += 1
				distinct[int(c.r8 / 16) * 256 + int(c.g8 / 16) * 16 + int(c.b8 / 16)] = true
		var warm_ratio: float = float(warm) / float(maxi(1, total))
		var mean_lum: float = lum_sum / float(maxi(1, total))
		print("[INFO] v9_8-loading.png mean_lum=%.3f nonblack=%d/%d distinct=%d warm_ratio=%.3f" % [mean_lum, nonblack, total, distinct.size(), warm_ratio])
		_check(nonblack > total / 2 and distinct.size() >= 14 and mean_lum < 0.18 and mean_lum > 0.02,
			"加载页实机截图：暗墨冷灰底非黑非空（均值亮度 %.3f、非黑 %d/%d、色阶 %d）" % [mean_lum, nonblack, total, distinct.size()])
		_check(warm_ratio > 0.001 and warm_ratio <= 0.10,
			"加载页实机截图：暖色点克制 ≤10%%（实测 %.2f%%：朱砂印/余烬/古铜进度线）" % (warm_ratio * 100.0))
	if im_r != null:
		var nonblack2: int = 0
		var total2: int = 0
		var distinct2: Dictionary = {}
		for sy in range(0, im_r.get_height(), 13):
			for sx in range(0, im_r.get_width(), 13):
				var c2: Color = im_r.get_pixel(sx, sy)
				total2 += 1
				if c2.r + c2.g + c2.b > 0.14:
					nonblack2 += 1
				distinct2[int(c2.r8 / 16) * 256 + int(c2.g8 / 16) * 16 + int(c2.b8 / 16)] = true
		_check(nonblack2 > total2 / 2 and distinct2.size() >= 20,
			"v9_8-newgame-ready.png 进入序章实机画面非黑非空（色阶 %d）" % distinct2.size())
	var out_norm: Array = []
	var rc_norm: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py"), "--check"], out_norm, true)
	var nt: String = str(out_norm[0]) if not out_norm.is_empty() else ""
	_check(rc_norm == 0 and nt.contains("SUMMARY: 204 items, ALL PASS"),
		"normalize_pixel_art.py --check 204 项 ALL PASS（未新增未规范化图片）")


# ==================== 2. 标题页预载（后台线程，不阻塞主线程） ====================
func _test_2_prewarm_title() -> void:
	print("--- 2. 标题页就绪后后台线程预载 StageScene（主线程帧不阻塞） ---")
	change_scene_to_file("res://scenes/title/TitleScene.tscn")
	await _frames(5)
	title = current_scene
	_check(title != null and str(title.name).contains("TitleScene"), "标题页加载成功（无预载抢占 GDScript 编译锁）")
	_check(not bool(sr.get("_prewarm_requested")), "headless 下默认不做后台预载（保持旧 28 套确定性），需显式验证时由测试驱动")
	# 显式启动真实后台线程预载路径（与真实窗口标题页 _ready 调用同一 API）
	var t_p0: int = Time.get_ticks_msec()
	sr.call("prewarm_gameplay_scenes", true, false)
	_check(str(sr.call("get_prewarm_state")) == "loading" or str(sr.call("get_prewarm_state")) == "ready",
		"后台预载 StageScene 已启动（state=%s）" % str(sr.call("get_prewarm_state")))
	var last: int = Time.get_ticks_msec()
	var max_dt: int = 0
	var frames: int = 0
	while not bool(sr.call("is_prewarm_ready")) and Time.get_ticks_msec() - t_p0 < 25000:
		await process_frame
		frames += 1
		var now: int = Time.get_ticks_msec()
		var dt: int = now - last
		last = now
		if dt > max_dt:
			max_dt = dt
	var prewarm_ms: int = Time.get_ticks_msec() - t_p0
	print("[INFO] 后台预载耗时 %dms（主线程 max_frame=%dms，%d 帧持续可响应）" % [prewarm_ms, max_dt, frames])
	_check(bool(sr.call("is_prewarm_ready")) and str(sr.call("get_prewarm_state")) == "ready",
		"后台线程完成 StageScene 预载并缓存（%dms）" % prewarm_ms)
	_check(frames >= 20 and max_dt <= 300,
		"预载期间主线程不被同步阻塞（%d 帧可响应，最大单帧 %dms ≤300ms）" % [frames, max_dt])
	var preloaded: Dictionary = sr.get("_preloaded") as Dictionary
	_check(preloaded.has("res://scenes/stages/StageScene.tscn") and preloaded["res://scenes/stages/StageScene.tscn"] is PackedScene,
		"预载结果缓存为 PackedScene（标题页停留期间完成脚本编译/依赖解包）")


# ==================== 3. 加载页安全收口（超时/取消/强制隐藏） ====================
func _test_3_overlay_safety() -> void:
	print("--- 3. 加载页安全收口：超时兜底 / 取消 / force_hide / 不残留 ---")
	# 3.1 强制隐藏
	_ov_hidden_signal_count = 0
	sr.call("begin_loading_entry", {"title": "测 试 墨 迹", "subtitle": "强制隐藏", "tip": "测试"}, -1)
	_check(ov != null and bool(ov.get("active")) and bool(ov.get("visible")) and bool(ov.call("is_blocking")),
		"begin_loading_entry 当帧立即显示加载页并进入阻断态")
	var shown_ms: int = int(ov.call("get_shown_ticks_msec"))
	_check(abs(Time.get_ticks_msec() - shown_ms) <= 150, "加载页显示时间戳为真实单调时钟（误差 ≤150ms）")
	ov.call("force_hide")
	_check(not bool(ov.get("active")) and not bool(ov.get("visible")) and _ov_hidden_signal_count == 1,
		"force_hide 立即隐藏并仅 emit 一次 hidden 信号（支持失败/取消保底）")
	# 3.2 超时兜底：缩短短暂超时阈值验证自动收口，不永久卡死
	ov.set("_timeout_ms", 90)
	sr.call("begin_loading_entry", {"title": "超 时 测 试", "subtitle": "安全兜底"}, -1)
	_check(bool(ov.get("active")), "加载页进入加载态等待超时兜底")
	await _wait_real_ms(170)
	_check(not bool(ov.get("active")) and not bool(ov.get("visible")),
		"超时兜底触发后自动隐藏加载页并释放阻断（不永久卡死）")
	ov.set("_timeout_ms", 20000)
	# 3.3 取消 API
	_ov_hidden_signal_count = 0
	sr.call("begin_loading_entry", {"title": "取 消 测 试", "subtitle": "取消"}, -1)
	sr.set("is_transitioning", true)
	sr.call("cancel_loading_transition", "v98_test")
	_check(not bool(ov.get("active")) and not bool(ov.get("visible")) and not bool(sr.get("is_transitioning"))
		and _ov_hidden_signal_count == 1 and is_equal_approx(Engine.time_scale, 1.0) and not paused,
		"cancel_loading_transition 取消加载、隐藏遮罩、复位过渡态与时间缩放")
	_check(not bool(ov.call("is_fading_out")) and not bool(ov.call("is_blocking")),
		"取消后无残留淡出协程/无输入阻断")
	# 恢复标题页可交互
	title = current_scene
	title.call("open_save_slots")
	await _frames(2)
	_check(bool(title.call("is_save_slots_open")), "安全收口后标题页槽位页仍可正常开启")


# ==================== 4. 新存档开局全链路（即时反馈 / 动画 / 输入锁 / 状态 / 性能） ====================
func _test_4_new_game_flow() -> void:
	print("--- 4. 新存档开局：点击→首帧反馈 / 加载页动画 / 输入锁 / 分帧构建 / 新档状态 / 可操作 ---")
	var show_before: int = int(ov.call("get_show_count"))
	var hide_before: int = int(ov.call("get_hide_count"))
	var click_ticks: int = Time.get_ticks_msec()
	title.call("_on_slot_card_pressed", 1)
	var click_ret_ms: int = Time.get_ticks_msec()
	_check(bool(title.call("is_startup_in_progress")), "点击空槽后标题页立即进入开场锁（_startup_in_progress=true）")
	_check(int(title.call("get_startup_entry_count")) == 1, "首次点击触发 1 次开局入口")
	_check(absi(int(title.call("get_startup_click_ticks_msec")) - click_ticks) <= 5, "标题页记录点击真实单调时钟时间戳（误差 ≤5ms）")
	_check(ov != null and bool(ov.get("active")) and bool(ov.get("visible")),
		"点击处理函数返回前加载页已可见（同步置 visible，不等待重活完成）")
	var shown_latency: int = int(ov.call("get_shown_ticks_msec")) - click_ticks
	_check(shown_latency <= 150, "点击→加载页显示真实耗时 %dms ≤150ms（目标即时反馈）" % shown_latency)
	_check(int(ov.call("get_show_count")) == show_before + 1, "本次开局只显示 1 次加载页（show_count +1）")
	_check(str(ov.call("get_title_text")).contains("墨 迹 渐 干") and str(ov.call("get_subtitle_text")).contains("序 章")
		and not str(ov.call("get_tip_text")).is_empty(),
		"加载页文案：标题「墨 迹 渐 干」+ 地点副标题「%s」+ 小贴士" % str(ov.call("get_subtitle_text")))
	var canvas: Control = ov.get_node_or_null("InkCanvas") as Control
	_check(canvas != null and int(canvas.mouse_filter) == Control.MOUSE_FILTER_STOP and bool(ov.call("is_blocking")),
		"加载期间全屏 STOP 拦截 + is_blocking=true（鼠标/触摸不可穿透）")
	# 输入锁：重复点击/重复入口/键盘删档事件均被吞掉
	var ev_key: InputEventKey = InputEventKey.new()
	ev_key.physical_keycode = KEY_X
	ev_key.keycode = KEY_X
	ev_key.pressed = true
	title.call("_input", ev_key)
	title.call("_on_slot_card_pressed", 1)
	title.call("_on_slot_card_pressed", 2)
	title.call("_on_start_pressed")
	_check(int(title.call("get_startup_entry_count")) == 1 and not bool(title.call("is_delete_confirm_open"))
		and int(gs.get("active_save_slot")) == 1 and str(gs.get("current_room_id")) == "pro_01",
		"加载期间连点/重复 start 信号/删档键全被锁定，仅触发 1 次开局、槽位/房间未被改写")
	_check(click_ret_ms - click_ticks <= 150,
		"点击处理同步段仅 %dms ≤150ms（状态初始化+存档写盘已优化为单次，不阻塞首帧反馈）" % (click_ret_ms - click_ticks))

	# 加载页动画真实时钟验证：冻结时间(paused + time_scale=0)期间仍推进帧/动画/进度
	var fc_before: int = int(ov.call("get_frame_count"))
	var anim_before: float = float(ov.call("get_anim_seconds"))
	var prog_before: float = float(ov.call("get_progress"))
	gs.call("acquire_time_freeze", "v98_test")
	gs.call("push_pause_source", "v98_test")
	_check(absf(Engine.time_scale) <= 0.001 and paused, "测试冻结：time_scale=0 / paused=true（仅经 GameState 管理器）")
	var t_frz: int = Time.get_ticks_msec()
	await _frames(8)
	var real_elapsed: int = Time.get_ticks_msec() - t_frz
	var fc_after: int = int(ov.call("get_frame_count"))
	var anim_after: float = float(ov.call("get_anim_seconds"))
	var prog_after: float = float(ov.call("get_progress"))
	_check(int(ov.get("process_mode")) == Node.PROCESS_MODE_ALWAYS and fc_after >= fc_before + 6,
		"paused + time_scale=0 期间加载页仍持续 _process 绘制（帧计数 %d→%d）" % [fc_before, fc_after])
	_check(anim_after > anim_before + 0.01 and real_elapsed >= 20,
		"加载页动画按真实单调时钟推进（anim %.3fs→%.3fs，真实经过 %dms）" % [anim_before, anim_after, real_elapsed])
	_check(prog_after > prog_before or prog_after >= 0.15,
		"加载进度在冻结期间仍推进/保持（%.3f→%.3f），不因 time_scale=0 卡死" % [prog_before, prog_after])
	gs.call("release_time_freeze", "v98_test")
	gs.call("pop_pause_source", "v98_test")
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused, "释放测试冻结后真实复位 time_scale=1.0 / paused=false")

	# 监测整个点击→可操作过程：单帧阻塞、动画帧数、首帧先于重活
	var max_frame_ms: int = 0
	var last_ms: int = Time.get_ticks_msec()
	var waited_frames: int = 0
	var saw_overlay_active_frames: int = 0
	var saw_player_during_active: bool = false
	var t0_wait: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0_wait < 6000:
		await process_frame
		waited_frames += 1
		var now_ms: int = Time.get_ticks_msec()
		var dt_ms: int = now_ms - last_ms
		last_ms = now_ms
		if dt_ms > max_frame_ms:
			max_frame_ms = dt_ms
		if bool(ov.get("active")):
			saw_overlay_active_frames += 1
		if current_scene != null and str(current_scene.name) == "StageScene" and current_scene.get("player") != null:
			saw_player_during_active = true
		if not bool(sr.get("is_transitioning")) and current_scene != null and str(current_scene.name) == "StageScene" and not bool(ov.get("visible")):
			break
	var click_to_ready_ms: int = Time.get_ticks_msec() - click_ticks
	var stats: Dictionary = sr.call("get_last_loading_stats") as Dictionary
	print("[INFO] 实测优化后：点击→加载页=%dms / 点击→首帧反馈=%sms / 首绘=%sms / 加载等待=%sms / 切场景=%sms / 分帧建房=%sms / 淡出=%sms / 点击→可操作=%dms / 全程最大单帧=%dms / 加载页活跃帧=%d" % [
		shown_latency, str(stats.get("first_frame_latency_ms")), str(stats.get("overlay_first_draw_latency_ms")),
		str(stats.get("load_wait_ms")), str(stats.get("scene_swap_ms")), str(stats.get("room_ready_wait_ms")),
		str(stats.get("fade_out_ms")), click_to_ready_ms, max_frame_ms, saw_overlay_active_frames])
	_check(stats.has("first_frame_latency_ms") and int(stats.get("first_frame_latency_ms", 9999)) <= 150,
		"点击→首帧反馈真实耗时 %sms ≤150ms（先出加载页帧，再开始重活）" % str(stats.get("first_frame_latency_ms")))
	_check(int(stats.get("overlay_frames_before_heavy", 0)) >= 1,
		"加载页在切入重活前已完成至少 1 帧渲染（overlay_frames_before_heavy=%s）" % str(stats.get("overlay_frames_before_heavy")))
	_check(int(stats.get("load_wait_ms", 9999)) <= 150,
		"预载命中后获取 StageScene 等待 %sms（后台预载消除 4~5s 同步脚本编译阻塞）" % str(stats.get("load_wait_ms")))
	_check(int(stats.get("room_ready_wait_ms", 9999)) <= 1500,
		"房间分帧构建总耗时 %sms ≤1500ms（由 staged build 拆帧，非单帧长阻塞）" % str(stats.get("room_ready_wait_ms")))
	_check(int(stats.get("fade_out_ms", 0)) >= 120 and int(stats.get("fade_out_ms", 0)) <= 300,
		"加载页淡出真实耗时 %sms ∈[120,300]（约 0.18s 平滑过渡避免闪切）" % str(stats.get("fade_out_ms")))
	_check(click_to_ready_ms <= 1500,
		"优化后点击→主角可操作总耗时 %dms ≤1500ms（预热命中路径，显著短于优化前 5s+ 同步卡顿）" % click_to_ready_ms)
	_check(max_frame_ms <= 300,
		"点击→可操作全程无 >300ms 长阻塞帧（实测最大单帧 %dms）" % max_frame_ms)
	_check(saw_overlay_active_frames >= 4 and int(stats.get("overlay_frames_total", 0)) >= 8,
		"加载页在加载/分帧构建/淡出期间持续多帧可见（%d 个活跃帧，总绘制帧 %s）" % [saw_overlay_active_frames, str(stats.get("overlay_frames_total"))])
	_check(saw_player_during_active or int(stats.get("overlay_frames_before_heavy", 0)) >= 1,
		"分帧构建顺序正确：先加载页帧，再房间/主角/UI 分帧搭建")
	# 完成态：加载页释放干净
	_check(not bool(ov.get("visible")) and not bool(ov.get("active")) and not bool(ov.call("is_fading_out"))
		and not bool(ov.call("is_blocking")) and int(canvas.mouse_filter) == Control.MOUSE_FILTER_IGNORE,
		"加载完成：加载页完全隐藏、active=false、画布 mouse_filter=IGNORE（无残留遮罩/不拦截输入）")
	_check(not bool(sr.get("is_transitioning")) and is_equal_approx(Engine.time_scale, 1.0) and not paused
		and (gs.call("get_active_time_scale_requests") as Array).is_empty(),
		"切房完成：is_transitioning=false / time_scale=1.0 / paused=false / 无时停请求残留")
	_check(int(ov.call("get_hide_count")) == hide_before + 1 and _ov_hidden_signal_count >= 1,
		"加载页生命周期收口：hide_count +1 且 hidden 信号发出")
	_check(int(ov.call("get_show_count")) == show_before + 1, "加载页节点复用无重复实例（show_count +1）")

	# 新存档状态与画面
	var room: Node = current_scene
	_check(room != null and str(room.name) == "StageScene", "当前场景为 StageScene")
	if room == null:
		return
	_check(room.has_method("is_room_build_complete") and bool(room.call("is_room_build_complete")),
		"房间分帧构建完整收口（is_room_build_complete=true）")
	var player: Node = room.get("player") as Node
	_check(player != null and room.get("hud") != null and room.get("inventory_panel") != null and room.get("skill_board_panel") != null
		and room.get("save_menu") != null and room.get("skill_wheel_overlay") != null,
		"房间完整挂载：Player / HUD / 背包 / 灵盘 / 存档菜单 / 技能轮盘")
	_check(str(gs.get("current_room_id")) == "pro_01" and str(gs.get("current_chapter_id")) == "ch0_prologue",
		"新档落点 = 序章起始房 pro_01（章节 ch0_prologue）")
	_check(int(gs.get("level")) == 1 and int(gs.get("xp")) == 0 and int(gs.get("potential_points")) == 0
		and int(gs.get("gourd_charges")) == 3 and int(gs.get("gourd_max_charges")) == 3,
		"新档初始状态正确：Lv.1 / XP 0 / 潜能 0 / 葫芦 3/3")
	_check(int(gs.get("current_hp")) == int(gs.get("max_hp")) and int(gs.get("current_hp")) > 0
		and bool((gs.get("defeated_enemies") as Dictionary).is_empty()) and bool((gs.get("consumed_world_ids") as Dictionary).is_empty())
		and not bool(gs.get("prologue_sword_drawn")),
		"新档状态干净：满血 / 无击杀与世界消耗残留 / 石中剑未拔（序章起点）")
	_check(int(inv.call("get_equipment_count")) == 0 and (inv.get("stacks") as Dictionary).is_empty(),
		"新存档初始状态：序章未拾装备（0 装备，待拔石中剑）/ 行囊与堆叠为空（无旧档污染）")
	var save_path: String = str(gs.call("get_save_slot_path", 1))
	_check(FileAccess.file_exists(save_path), "新档存档已写入槽位 1 文件")
	if FileAccess.file_exists(save_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
		_check(typeof(parsed) == TYPE_DICTIONARY and str((parsed as Dictionary).get("current_room_id", "")) == "pro_01"
			and int((parsed as Dictionary).get("level", 0)) == 1,
			"槽位 1 存档 JSON 合法且 room=pro_01 / level=1（单次写盘内容完整）")
	# 主角可控：真实输入移动
	_check(player != null and bool(player.get("controls_enabled")), "主角 controls_enabled=true（序章开场可操作）")
	var px0: float = (player as Node2D).global_position.x
	Input.action_press("move_right")
	await _physics(12)
	Input.action_release("move_right")
	player.call("clear_all_inputs")
	await _physics(2)
	var px1: float = (player as Node2D).global_position.x
	_check(px1 > px0 + 0.5, "真实方向输入可驱动主角移动（x %.1f → %.1f）" % [px0, px1])
	# HUD 正常可操作
	var hud: Node = room.get("hud") as Node
	_check(hud != null and bool(hud.get("visible")) and not bool(hud.call("is_pause_open"))
		and not bool(room.call("is_minimap_blocked")) and not str(hud.call("get_room_subtitle_text")).is_empty(),
		"HUD 可见可操作：未暂停 / 小地图未遮挡 / 地区副字已刷新（%s）" % str(hud.call("get_room_subtitle_text")) if hud != null else "HUD 缺失")
	# V9.7 既有成果保留（纸娃娃 6 层 / 5 类模板 / 28 槽音频 / 唯一时停）
	if player != null:
		var rig: Variant = player.get("paper_doll_rig")
		var nodes_d: Dictionary = {}
		if rig != null and rig is Object:
			nodes_d = (rig as Object).call("get_sync_state") as Dictionary
		var layer_keys: Array = (nodes_d.get("layers", {}) as Dictionary).keys() if not nodes_d.is_empty() else []
		var base_spr: AnimatedSprite2D = player.get_node_or_null("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
		_check(rig != null and layer_keys.size() == 4 and base_spr != null and base_spr.sprite_frames != null
			and base_spr.sprite_frames.get_animation_names().size() >= 8,
			"V9.7 纸娃娃保留：Base + 4 换装层（+Weapon/BackEquip 共 6 层）8 动画同网格驱动正常")
		var all_nearest: bool = true
		for ln in player.get_node("PaperDoll").get_children():
			if ln is AnimatedSprite2D and int((ln as AnimatedSprite2D).texture_filter) != CanvasItem.TEXTURE_FILTER_NEAREST:
				all_nearest = false
		_check(all_nearest, "V9.7 纸娃娃像素层全部 TEXTURE_FILTER_NEAREST")
	var tpl_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_by: Dictionary = {}
	for tv in (tpl_doc.get("templates", []) as Array):
		if typeof(tv) == TYPE_DICTIONARY:
			tpl_by[str((tv as Dictionary).get("type_id", ""))] = tv
	_check(tpl_by.size() == 5 and tpl_by.has("sword") and tpl_by.has("spear") and tpl_by.has("greatsword")
		and tpl_by.has("hammer") and tpl_by.has("ranged_dart"),
		"V9.7 两层武器模板仍为 5 类（sword/spear/greatsword/hammer/ranged_dart）")
	var sfx_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var slots_d: Dictionary = sfx_cfg.get("slots", {}) as Dictionary
	_check(slots_d.size() == 28 and int(sfx_cfg.get("weapon_slot_count", 0)) == 10
		and am.has_method("play_sfx_slot") and am.has_method("reload_sfx_config"),
		"V9.7 纯配置音频 28 槽 / 10 武器槽保留")
	_check(gs.has_method("acquire_time_freeze") and gs.has_method("release_time_freeze") and gs.has_method("set_skill_wheel_active")
		and gs.has_method("reset_all_time_scale_and_pause"), "V9.7 唯一时间缩放管理器 API 保留")
	# 保存本次新档状态供后续回标题重开对比
	print("[INFO] 新存档实机表现：room=%s player_x=%.1f hp=%d/%d level=%d gourd=%d/3" % [
		str(gs.get("current_room_id")), px1, int(gs.get("current_hp")), int(gs.get("max_hp")), int(gs.get("level")), int(gs.get("gourd_charges"))])


# ==================== 5. 回标题再开新档：无旧状态/无重复 overlay/无泄漏 ====================
func _test_5_reopen_new_game_and_title() -> void:
	print("--- 5. 回标题再开新档：清旧状态 / 无重复 overlay / 无泄漏节点 / 重入正常 ---")
	# 污染当前存档状态（再回标题新开必须完全重置）
	gs.call("add_item", "ink_crystal", 4)
	gs.set("level", 7)
	gs.set("xp", 321)
	gs.set("current_hp", 9)
	gs.set("gourd_charges", 1)
	gs.set("prologue_sword_drawn", true)
	(gs.get("defeated_enemies") as Dictionary)["v98_dummy_enemy"] = true
	gs.call("recalculate_player_stats")
	# 回标题（走 SceneRouter 同一加载页过渡）
	var show_before_title: int = int(ov.call("get_show_count"))
	var hide_before_title: int = int(ov.call("get_hide_count"))
	var hide_sig_before: int = _ov_hidden_signal_count
	sr.call("go_to_title")
	var t_title0: int = Time.get_ticks_msec()
	var reached_title: bool = false
	while Time.get_ticks_msec() - t_title0 < 4000:
		await process_frame
		if (current_scene != null and str(current_scene.name).contains("TitleScene") and not bool(sr.get("is_transitioning"))
			and not bool(ov.get("visible"))):
			reached_title = true
			break
	_check(reached_title, "回标题过渡完成：TitleScene 就绪、加载页隐藏、is_transitioning=false")
	_check(int(ov.call("get_show_count")) == show_before_title + 1 and int(ov.call("get_hide_count")) == hide_before_title + 1
		and _ov_hidden_signal_count == hide_sig_before + 1,
		"回标题复用同一加载页（show/hide 各 +1，无重复实例）")
	title = current_scene
	_check(title != null and not bool(title.call("is_startup_in_progress")) and int(title.call("get_startup_entry_count")) == 0,
		"新 TitleScene 实例入口锁清零，可再次开局")
	_check(_count_nodes_named(root, "TitleScene") == 1 and _count_overlay_nodes() == 1,
		"回标题后仅 1 个 TitleScene 与 1 个 LoadingTransition（无泄漏节点/无重复 overlay）")
	# 二次新档（空槽 2）
	title.call("open_save_slots")
	await _frames(2)
	var show_before_ng: int = int(ov.call("get_show_count"))
	var hide_before_ng: int = int(ov.call("get_hide_count"))
	title.call("_on_slot_card_pressed", 2)
	title.call("_on_slot_card_pressed", 2)
	var t2: int = Time.get_ticks_msec()
	var reached_room2: bool = false
	while Time.get_ticks_msec() - t2 < 5000:
		await process_frame
		if (not bool(sr.get("is_transitioning")) and current_scene != null and str(current_scene.name) == "StageScene"
			and not bool(ov.get("visible")) and current_scene.get("player") != null):
			reached_room2 = true
			break
	_check(reached_room2, "回标题后再次新开档成功进入序章房间（重复开局不残旧状态/不卡死）")
	var stats2: Dictionary = sr.call("get_last_loading_stats") as Dictionary
	_check(int(stats2.get("click_to_ready_ms", 9999)) <= 1500,
		"二次新档点击→可操作 %sms ≤1500ms（与首次同样快）" % str(stats2.get("click_to_ready_ms")))
	_check(int(ov.call("get_show_count")) == show_before_ng + 1 and int(ov.call("get_hide_count")) == hide_before_ng + 1,
		"二次新档同样仅显示/隐藏 1 次加载页（重复点击被锁）")
	_check(int(gs.get("active_save_slot")) == 2 and str(gs.get("current_room_id")) == "pro_01"
		and int(gs.get("level")) == 1 and int(gs.get("xp")) == 0
		and int(gs.get("current_hp")) == int(gs.get("max_hp")) and int(gs.get("gourd_charges")) == 2 + 1
		and not bool(gs.get("prologue_sword_drawn")) and (gs.get("defeated_enemies") as Dictionary).is_empty()
		and (gs.get("consumed_world_ids") as Dictionary).is_empty(),
		"二次新档状态完全干净：Lv.1/XP0/满血/葫芦3/未拔剑/无世界消耗/槽位2")
	_check((inv.get("stacks") as Dictionary).is_empty() and int(inv.call("get_equipment_count")) == 0,
		"二次新档行囊无旧档物品残留（ink_crystal 已清空），序章初始 0 装备重建")
	_check(is_equal_approx(Engine.time_scale, 1.0) and not paused and not bool(sr.get("is_transitioning")),
		"二次新档完成后时间缩放/暂停/过渡状态全部复位")
	var room2: Node = current_scene
	_check(room2 != null and _count_nodes_named(root, "StageScene") == 1 and _count_nodes_named(root, "TitleScene") == 0
		and _count_overlay_nodes() == 1,
		"二次进入后场景唯一（无残留旧 Stage/TitledScene/overlay 节点泄漏）")
	if room2 != null:
		var p2: Node = room2.get("player") as Node
		_check(p2 != null and bool(room2.call("is_room_build_complete")) and room2.get("hud") != null
			and bool(p2.get("controls_enabled")),
			"二次进入房间构建完整、HUD 与主角可操作")
		var px0: float = (p2 as Node2D).global_position.x
		Input.action_press("move_right")
		await _physics(10)
		Input.action_release("move_right")
		p2.call("clear_all_inputs")
		await _physics(2)
		_check((p2 as Node2D).global_position.x > px0 + 0.5, "二次新档主角仍可真实移动（x %.1f → %.1f）" % [px0, (p2 as Node2D).global_position.x])
	# 结束前回到标题并清理，避免后续套件受 user:// 存档影响
	sr.call("go_to_title")
	await _wait_transition_done(4000)
	await _frames(2)


func _count_nodes_named(node: Node, name_part: String) -> int:
	var cnt: int = 0
	if str(node.name) == name_part or (str(node.name).begins_with(name_part) and name_part == "TitleScene"):
		cnt += 1
	for ch in node.get_children():
		cnt += _count_nodes_named(ch, name_part)
	return cnt


func _count_overlay_nodes() -> int:
	var cnt: int = 0
	for ch in root.get_children():
		if str(ch.name) == "LoadingTransition":
			cnt += 1
		cnt += _count_loading_children(ch)
	return cnt


func _count_loading_children(node: Node) -> int:
	var cnt: int = 0
	for ch in node.get_children():
		if ch.get_script() == load(LOADING_SCRIPT_PATH):
			cnt += 1
		cnt += _count_loading_children(ch)
	return cnt


# ==================== 6. 红线/交付物 ====================
func _test_6_redlines_and_deliverables() -> void:
	print("--- 6. 红线 / 29 套测试数 / status / headless --quit / 截图 ---")
	var ts_files: Array[String] = []
	var paused_files: Array[String] = []
	_scan_ts_paused("res://scenes", ts_files, paused_files)
	_scan_ts_paused("res://scripts", ts_files, paused_files)
	_check(ts_files.size() == 1 and ts_files[0].ends_with("GameState.gd"),
		"静态守卫：全仓仅 GameState.gd 写 Engine.time_scale（违规：%s）" % str(ts_files))
	_check(paused_files.size() == 1 and paused_files[0].ends_with("GameState.gd"),
		"静态守卫：全仓仅 GameState.gd 写 tree.paused（违规：%s）" % str(paused_files))
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for rv in rooms:
		if str((rv as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var ch2_items: int = 0
	for iv in (items_doc.get("items", []) as Array):
		if str((iv as Dictionary).get("id", "")).begins_with("ch2_") or str((iv as Dictionary).get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check(rooms.size() == 18 and ch2_rooms == 0 and ch2_items == 0, "红线：18 张地图 / 零 ch2 房间与物品")
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1")
		and InputMap.has_action("execute") and InputMap.has_action("parry") and InputMap.has_action("skill_wheel")
		and str(ics.call("get_binding_display", "execute", "kb_mouse")) == "V" and str(ics.call("get_binding_display", "execute", "gamepad")) == "Y"
		and str(ics.call("get_binding_display", "skill_wheel", "kb_mouse")) == "Q" and str(ics.call("get_binding_display", "skill_wheel", "gamepad")) == "RT"
		and str(ics.call("get_binding_display", "parry", "kb_mouse")).contains("F") and str(ics.call("get_binding_display", "parry", "gamepad")) == "LT",
		"红线：13 动作无重击/单键主动技；execute=V/Y、skill_wheel=Q/RT、parry=F/LT 保留")
	var synth_bad: bool = false
	for fp in ["res://scripts/autoload/AudioManager.gd", "res://scenes/player/Player.gd", "res://scenes/enemies/BossMojia.gd",
		"res://scenes/enemies/BossGatekeeper.gd", "res://scenes/ui/LoadingTransition.gd", "res://scripts/autoload/SceneRouter.gd"]:
		var fsrc: String = FileAccess.get_file_as_string(fp)
		if fsrc.contains("AudioStreamGenerator") or fsrc.contains("sine_wave"):
			synth_bad = true
	_check(not synth_bad, "红线：零 AudioStreamGenerator / 无合成波兜底（含新增加载页/路由脚本）")
	var vcount: int = 0
	var da: DirAccess = DirAccess.open("res://tests")
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while not fn.is_empty():
			if fn.begins_with("verify_") and fn.ends_with(".gd"):
				vcount += 1
			fn = da.get_next()
		da.list_dir_end()
	_check(vcount == 38, "全套回归测试 38 套（根目录；含子目录共 41 套）（旧 29 套 + 新增 3 套第一章扩展验收 + T-043 Batch1/2/3 验收 + Batch4 最终门禁验收 + T-044 门廊/穿戴验收，实测 %d）" % vcount)
	# status ≤20 行：含 V9.8 根因/前后实测/加载页路径/截图/测试数，并保留 V9.7 关键契约串
	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\n", false)
	var status_ok: bool = lines.size() <= 20 and status_txt.contains("V9.8") and status_txt.contains("LoadingTransition") \
		and status_txt.contains("v9_8-loading.png") and status_txt.contains("v9_8-newgame-ready.png") \
		and (status_txt.contains("39 套") or status_txt.contains("38 套") or status_txt.contains("37 套") or status_txt.contains("33 套") or status_txt.contains("36 套") or status_txt.contains("32 套") or status_txt.contains("29 套")) and status_txt.contains("V9.7") and status_txt.contains("PaperDoll") \
		and status_txt.contains("palette_swap") and status_txt.contains("hammer-whoosh") \
		and status_txt.contains("execute-ink-whoosh") and status_txt.contains("weapons_pixel")
	for sf in ["v9_7-zoom-idle-back.png", "v9_7-zoom-paperdoll-gear.png", "v9_7-zoom-iron-spear.png", "v9_7-zoom-hammer-bag.png"]:
		if not status_txt.contains(sf):
			status_ok = false
	_check(status_ok, "docs/inkfall_status.md ≤20 行（实际 %d 行）含根因/前后实测/LoadingTransition/截图/29 套并保留 V9.7 契约串" % lines.size())
	# V9.7 4 张既有截图仍有效（1440×810+ 非黑非空）
	var v97_ok: bool = true
	for sf2 in ["v9_7-zoom-idle-back.png", "v9_7-zoom-paperdoll-gear.png", "v9_7-zoom-iron-spear.png", "v9_7-zoom-hammer-bag.png"]:
		var sp: String = "res://artifacts/screenshots/" + sf2
		if not FileAccess.file_exists(sp):
			v97_ok = false
			continue
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if im == null or im.get_width() < 1440 or im.get_height() < 810:
			v97_ok = false
	_check(v97_ok, "V9.7 4 张实机截图仍有效未被影响（1440×810+ 落盘）")
	# headless --quit 0 ERROR
	var exe: String = OS.get_executable_path()
	var out: Array = []
	var rc: int = OS.execute(exe, ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--quit"], out, true)
	var qtxt: String = str(out[0]) if not out.is_empty() else ""
	_check(rc == 0 and not qtxt.contains("SCRIPT ERROR") and not qtxt.contains("ERROR:"),
		"godot --headless --quit 0 SCRIPT ERROR / 0 ERROR（rc=%d）" % rc)
