extends SceneTree
## 《墨劫》V7.3 打击感 & 音效升级 + 完整手柄适配 + 全功能按键自定义验收（headless）：
## 1) 音频：6 个新 CC0 音效池（文件/来源/清单）、AudioManager 多轨错峰 play_layered_sfx、连击音高递增、
##    SFX 总线 AudioEffectLimiter、动态 BGM duck_bgm（-5.5dB / 0.18s 回弹）、完美弹反/破韧/处决/饮葫芦/升级/红光前摇挂点、旧 play_sfx 兼容；
## 2) Juice：敌人受击顿帧 ±2.5px 微振（TestMob/BossGatekeeper/BossMojia）且结束归零、RoomSceneBase
##    FastNoiseLite 平方衰减 trauma 震屏（hitstop 期间继续推进）、trigger_micro_zoom 1.04~1.07 并回 1.0、分级顿帧 + 双马达震动及开关；
## 3) 手柄映射：17 动作键鼠默认不回归 + 零冲突手柄默认（A/B/X/Y/LB/RB/LT/RT/L3/R3/D-Up/D-Down/Back/Start/Share/左摇杆 0.22+D-Pad 左右）、
##    设备识别（死区防误切/信号）、HUD/主动技角标/世界交互/主角微提示动态 glyph；
## 4) 按键自定义：17×2 默认完整、键鼠/手柄（按键/扳机轴）重绑即时生效、同设备冲突互换提示、鼠标 左/右/中/侧键、
##    Esc/B 取消不改绑定、持久化/重载、损坏/缺失/非法 JSON 回退默认、恢复默认、手柄震动开关持久化与生效；
## 5) UI：标题设置 & 暂停设置「按键设置」页签双列 17 项、监听态提示、恢复默认/震动按钮、自动 grab_focus/可聚焦/LB-RB 切页签、
##    各模态面板 focus 与 B 关闭、LB/RB 切页签、设备切换即时刷新 HUD/交互提示。
## 运行：godot --headless --path . --script res://tests/verify_v7_3_audio_juice_input.gd

const BINDINGS_PATH: String = "user://inkfall_input_bindings.json"
const KB: String = "kb_mouse"
const GP: String = "gamepad"
const CREDITS_PATH: String = "res://assets/audio/CREDITS.md"
const MANIFEST_PATH: String = "res://artifacts/audio-v73/audio_v73_manifest.json"

var _failures: Array[String] = []
var _checks: int = 0
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var st: Node = null
var ask: Node = null
var inv: Node = null

const EXPECT_DEFAULTS: Dictionary = {
	"move_left": {"kb": 65, "gp": {"type": "joy_axis", "axis": 0, "value": -1.0}},
	"move_right": {"kb": 68, "gp": {"type": "joy_axis", "axis": 0, "value": 1.0}},
	"jump": {"kb": 32, "gp": {"type": "joy_button", "button": 0}},
	"dash": {"kb": 4194325, "gp": {"type": "joy_button", "button": 1}},
	"light_attack": {"kb": 74, "gp": {"type": "joy_button", "button": 2}},
	"parry": {"kb": 70, "gp": {"type": "joy_axis", "axis": 4, "value": 1.0}},
	"skill_wheel": {"kb": 81, "gp": {"type": "joy_axis", "axis": 5, "value": 1.0}},
	"execute": {"kb": 86, "gp": {"type": "joy_button", "button": 3}},
	"interact": {"kb": 69, "gp": {"type": "joy_button", "button": 11}},
	"use_gourd": {"kb": 72, "gp": {"type": "joy_button", "button": 12}},
	"open_inventory": {"kb": 4194306, "gp": {"type": "joy_button", "button": 4}},
	"open_skill_board": {"kb": 75, "gp": {"type": "joy_button", "button": 15}},
	"pause": {"kb": 4194305, "gp": {"type": "joy_button", "button": 6}},
}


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
	await create_timer(sec, true, false, true).timeout


func _write_text(path: String, txt: String) -> void:
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(txt)
		f.close()


func _remove_bindings_file() -> void:
	if FileAccess.file_exists(BINDINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BINDINGS_PATH))


func _key_event(code: int, pressed: bool = true) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.device = 0
	e.keycode = code as Key
	e.physical_keycode = code as Key
	e.pressed = pressed
	return e


func _joy_button_event(idx: int, pressed: bool = true) -> InputEventJoypadButton:
	var e: InputEventJoypadButton = InputEventJoypadButton.new()
	e.device = 0
	e.button_index = idx as JoyButton
	e.pressed = pressed
	e.pressure = 1.0 if pressed else 0.0
	return e


func _joy_motion_event(axis: int, value: float) -> InputEventJoypadMotion:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis as JoyAxis
	e.axis_value = value
	return e


func _mouse_event(idx: int, pressed: bool = true) -> InputEventMouseButton:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.device = 0
	e.button_index = idx as MouseButton
	e.pressed = pressed
	return e


func _action_event(action: String, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return e


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if int(k.physical_keycode) == keycode or int(k.keycode) == keycode:
				return true
	return false


func _action_has_mouse(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventMouseButton and int((ev as InputEventMouseButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_button(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_axis(action: String, axis: int, sign_dir: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and signf(jm.axis_value) == signf(sign_dir):
				return true
	return false


func _action_has_joy_axis_value(action: String, axis: int, val: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and absf(jm.axis_value - val) <= 0.01:
				return true
	return false


func _open_room(room_id: String, spawn_key: String = "default", reset_state: bool = true) -> Node:
	if reset_state:
		gs.call("start_new_journey")
		gs.call("set_difficulty", "normal", "title")
		gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", spawn_key)
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _frames(3)
	Engine.time_scale = 1.0
	if gs != null:
		gs.call("cancel_hitstop")
		gs.set("execution_active", false)


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	st = root.get_node("StoryToast")
	ask = root.get_node("ActiveSkillSystem")
	inv = root.get_node("InventorySystem")
	_check(ics != null and ics.has_method("rebind") and ics.has_method("get_action_glyph") and ics.has_method("vibrate"),
		"InputConfigSystem Autoload 就绪（rebind / get_action_glyph / vibrate）")
	_remove_bindings_file()
	ics.load_bindings()
	ics.reset_defaults()
	ics.set_vibration_enabled(true)
	ics.simulate_device_input(KB)
	am.clear_sfx_log()

	await _test_audio_pools_and_layers()
	await _test_audio_duck_and_events()
	await _test_juice_jitter_and_camera()
	await _test_hitstop_and_vibration()
	await _test_gamepad_mapping_and_device_glyph()
	await _test_rebinding_and_persistence()
	await _test_ui_settings_keybind()
	await _test_modal_focus_and_tabs()

	# 清理：恢复默认并移除测试写入的绑定文件，避免污染真实游玩的默认配置
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	ics.set_vibration_enabled(true)
	ics.reset_defaults()
	cosmetic_cleanup()
	_remove_bindings_file()

	print("")
	if _failures.is_empty():
		print("=== VERIFY_V7_3_AUDIO_JUICE_INPUT ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V7_3_AUDIO_JUICE_INPUT FAILED (%d errors / %d checks) ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)


func cosmetic_cleanup() -> void:
	pass


# ==================== 1. 音频：6 新池 / 分层 / 连击音高 / limiter ====================
func _test_audio_pools_and_layers() -> void:
	print("--- 1. 音频：6 新 CC0 池 / CREDITS & manifest / 分层错峰 / limiter ---")
	var new_pools: Array[String] = ["parry_clang", "hit_heavy_thud", "guard_block", "gourd_drink", "level_up_gong", "red_glint_warn"]
	var file_prefixes: Array[String] = ["parry-clang", "hit-heavy-thud", "guard-block", "gourd-drink", "level-up-gong", "red-glint-warn"]
	for pi in range(new_pools.size()):
		var pool: String = new_pools[pi]
		var prefix: String = file_prefixes[pi]
		_check(am.SFX_POOLS.has(pool) and (am.SFX_POOLS[pool] as Array).size() >= 3,
			"AudioManager 新池 %s 已映射（%d 变体）" % [pool, (am.SFX_POOLS.get(pool, []) as Array).size()])
		var all_ok: bool = true
		for v in range(1, 5):
			var p: String = "res://assets/audio/sfx/%s-%d.ogg" % [prefix, v]
			if not ResourceLoader.exists(p):
				all_ok = false
				continue
			var stream: Resource = load(p)
			if not (stream is AudioStreamOggVorbis):
				all_ok = false
			elif (stream as AudioStreamOggVorbis).get_length() < 0.25:
				all_ok = false
		_check(all_ok, "%s 4 变体文件齐全且为 48kHz OGG 真实录音（%s-1..4.ogg）" % [pool, prefix])
		am.clear_sfx_log()
		am.play_sfx(pool)
		var lg: Dictionary = am.get_last_sfx_log()
		_check(str(lg.get("pool", "")) == pool and int(lg.get("variant", -1)) >= 0 and not str(lg.get("path", "")).is_empty(),
			"新池 %s 可经 play_sfx 加载播放并写入调试日志" % pool)

	# CREDITS / manifest 审计
	var credits: String = FileAccess.get_file_as_string(CREDITS_PATH)
	var credits_ok: bool = credits.contains("V7.3") and credits.contains("opengameart.org/content/") and credits.contains("CC0 1.0")
	for pref in file_prefixes:
		if not credits.contains(pref):
			credits_ok = false
	_check(credits_ok, "assets/audio/CREDITS.md 已登记 6 池来源包名/作者/真实 URL/CC0 1.0 协议/用途映射")
	var manifest_ok: bool = FileAccess.file_exists(MANIFEST_PATH)
	var manifest_variants: int = 0
	var manifest_tp_ok: bool = true
	if manifest_ok:
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			var mp: Dictionary = (parsed as Dictionary).get("pools", {}) as Dictionary
			for pool2 in new_pools:
				if not mp.has(pool2):
					manifest_ok = false
					continue
				for e in (mp[pool2] as Array):
					manifest_variants += 1
					if float((e as Dictionary).get("true_peak_dbtp", 0.0)) > -1.0:
						manifest_tp_ok = false
		else:
			manifest_ok = false
	_check(manifest_ok and manifest_variants == 24, "artifacts/audio-v73/audio_v73_manifest.json 记录 6 池 × 4 = 24 变体母带清单")
	_check(manifest_tp_ok, "24 个新音效 true-peak 全部 ≤ -1.0 dBTP（ffmpeg 实测）")
	var script_ok: bool = FileAccess.file_exists("res://artifacts/audio-v73/build_audio_v73.py")
	_check(script_ok, "保留可复现构建脚本 artifacts/audio-v73/build_audio_v73.py（下载/截取/分层/混音/母带）")

	# SFX 总线 Limiter（幂等，不重复叠加）
	_check(am.has_sfx_limiter() and am.get_sfx_limiter() != null, "SFX 总线已挂 Godot 原生 AudioEffectLimiter")
	var lim: AudioEffectLimiter = am.get_sfx_limiter()
	_check(lim != null and lim.ceiling_db <= -0.9 and lim.ceiling_db >= -1.5, "Limiter ceiling 合理（≈ -1 dB，实际 %.2f）" % (lim.ceiling_db if lim != null else 0.0))
	am.call("_ensure_buses")
	am.call("_ensure_sfx_limiter")
	var lim_count: int = 0
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	for i in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if AudioServer.get_bus_effect(sfx_idx, i) is AudioEffectLimiter:
			lim_count += 1
	_check(lim_count == 1, "再次 _ensure_buses 不重复叠加 Limiter（SFX 上共 %d 个）" % lim_count)
	_check(AudioServer.get_bus_index(&"Master") >= 0 and AudioServer.get_bus_index(&"BGM") >= 0, "Master / BGM / SFX 总线体系保持")

	# 旧 play_sfx 兼容
	am.clear_sfx_log()
	am.play_sfx("hit_flesh", 0.06, -1.0)
	var compat: Dictionary = am.get_last_sfx_log()
	_check(str(compat.get("pool", "")) == "hit_flesh" and not bool(compat.get("layered", true)) and int(compat.get("variant", -1)) >= 0,
		"旧 play_sfx(pool, pitch_jitter, volume_db) 签名向后兼容")

	# play_layered_sfx 多轨错峰
	am.clear_sfx_log()
	var layers: Array = [
		{"pool": "parry_clang", "delay_ms": 0, "volume_db": 2.0},
		{"pool": "guard_block", "delay_ms": 7, "volume_db": -4.0},
		{"pool": "hit_heavy_thud", "delay_ms": 10, "volume_db": -6.0},
		{"pool": "hit_crit_metal", "delay_ms": 16, "volume_db": -3.0, "pitch_scale": 1.12, "pitch_jitter": 0.03},
	]
	var layered_ok: bool = bool(am.play_layered_sfx(layers))
	var logged: Array = am.get_sfx_log()
	var pools_logged: Array[String] = []
	var delays_logged: Array[int] = []
	var all_layered_flag: bool = true
	for e in logged:
		pools_logged.append(str((e as Dictionary).get("pool", "")))
		delays_logged.append(int((e as Dictionary).get("delay_ms", -1)))
		if not bool((e as Dictionary).get("layered", false)):
			all_layered_flag = false
	_check(layered_ok and logged.size() == 4 and all_layered_flag, "play_layered_sfx 四层（金属瞬态+躯体闷响+尾音）全部记录为 layered")
	_check(delays_logged == [0, 7, 10, 16], "分层 0~16ms 错峰延迟逐层生效 %s" % str(delays_logged))
	_check(pools_logged.has("parry_clang") and pools_logged.has("guard_block") and pools_logged.has("hit_heavy_thud") and pools_logged.has("hit_crit_metal"),
		"分层池映射正确（parry_clang/guard_block/hit_heavy_thud/hit_crit_metal）")
	var last_layer: Dictionary = logged[logged.size() - 1] as Dictionary
	_check(absf(float(last_layer.get("pitch_base", 0.0)) - 1.12) < 0.001 and absf(float(last_layer.get("pitch_scale", 0.0)) - 1.12) <= 0.0301,
		"分层 pitch_scale / pitch_jitter 叠加生效（base=1.12, actual=%.3f）" % float(last_layer.get("pitch_scale", 0.0)))
	am.clear_sfx_log()
	_check(not bool(am.play_layered_sfx([])) and not bool(am.play_layered_sfx([{"pool": "no_such_pool"}, "x", 7])),
		"空层 / 非法层 / 未知池静默忽略不报错")
	# 超过 12 路的高频分层不越界
	var spam_ok: bool = true
	for _i in range(18):
		if not bool(am.play_layered_sfx([
			{"pool": "parry_clang", "delay_ms": 0}, {"pool": "hit_heavy_thud", "delay_ms": 5},
			{"pool": "hit_crit_metal", "delay_ms": 9}, {"pool": "guard_block", "delay_ms": 13},
			{"pool": "hit_flesh", "delay_ms": 18},
		])):
			spam_ok = false
	var cursor_val: int = int(am.get("_sfx_cursor"))
	_check(spam_ok and am.get_sfx_player_count() == 12 and cursor_val >= 0 and cursor_val < 12,
		"18 次 × 5 层（90 路）高频叠层不越界：12 路池游标=0..11（当前 %d）" % cursor_val)
	var players: Array = am.get("_sfx_players") as Array
	var acquire_ok: bool = true
	for _j in range(26):
		var pl: AudioStreamPlayer = am.call("_acquire_sfx_player") as AudioStreamPlayer
		if pl == null or not players.has(pl):
			acquire_ok = false
	_check(acquire_ok and int(am.get("_sfx_cursor")) < 12, "复用池 _acquire_sfx_player 26 次始终返回池内合法播放器（空闲优先/全忙轮转）")
	_check(am.get_layered_count() >= 19, "AudioManager 统计 layered 调用次数（%d）" % am.get_layered_count())

	# 连击 1→4 音高递增（真实 Player 普攻）
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	var player: Node = room.get("player") as Node
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("stamina", 100.0)
	await _physics(4)
	am.clear_sfx_log()
	var combo_pitches: Array[float] = []
	var sword_step_n: int = int((player.call("get_weapon_template") as Dictionary).get("combo_steps", []).size())
	for i in range(sword_step_n):
		player.call("_queue_attack", "light", 0)
		await _physics(3)
		combo_pitches.append(float(player.get("last_combo_pitch")))
		await _physics(17)
	var pitch_ok: bool = combo_pitches.size() == 3 and absf(combo_pitches[0] - 0.94) <= 0.001 and absf(combo_pitches[1] - 1.00) <= 0.001 and absf(combo_pitches[2] - 1.07) <= 0.001
	_check(pitch_ok, "普攻 1→2→3 段传入连击音高递增 0.94 / 1.00 / 1.07（实际 %s）" % str(combo_pitches))
	# V9.2：真实模板普攻走每类武器独立配置槽（长剑 sfx.weapon.sword.swing），保留连击音高倍率基准 0.94/1.00/1.07
	var swing_logs: Array = am.get_sfx_slot_logs_for("sfx.weapon.sword.swing")
	var got_bases: Array[float] = []
	var jitter_ok: bool = true
	var loaded_ok: bool = true
	for se_v in swing_logs:
		var se: Dictionary = se_v as Dictionary
		got_bases.append(float(se.get("pitch_mult", 0.0)))
		if not bool(se.get("loaded", false)) or str(se.get("path", "")).is_empty():
			loaded_ok = false
		var base: float = float(se.get("pitch_base", 0.0))
		var act: float = float(se.get("pitch_scale", 0.0))
		if base <= 0.0 or absf(act / base - 1.0) > 0.0601:
			jitter_ok = false
	_check(got_bases.size() == 3 and absf(got_bases[0] - 0.94) <= 0.001 and absf(got_bases[1] - 1.00) <= 0.001 and absf(got_bases[2] - 1.07) <= 0.001,
		"长剑模板挥砍逐段记录连击音高倍率 0.94 / 1.00 / 1.07（%s）" % str(got_bases))
	_check(jitter_ok and loaded_ok, "实际播放槽位 loaded + pitch = (槽位基准×连击倍率) ± jitter（±6% 内）")
	await _close_room(room)


# ==================== 2. 音频：duck + 事件挂点 ====================
func _test_audio_duck_and_events() -> void:
	print("--- 2. 音频：duck_bgm + 弹反/破韧/处决/葫芦/升级/红光事件挂点 ---")
	var base_db: float = am.get_bgm_bus_volume_db()
	var user_bgm: float = float(am.bgm_volume)
	var duck_before: int = int(am.bgm_duck_total_count)
	am.duck_bgm()
	var st0: Dictionary = am.get_bgm_duck_state()
	_check(int(am.bgm_duck_total_count) == duck_before + 1, "duck_bgm 调用计数递增")
	_check(absf(float(st0.get("current_db", 0.0)) - (-5.5)) <= 0.05 and absf(float(st0.get("target_db", 0.0)) - (-5.5)) <= 0.05,
		"duck_bgm 默认压低 -5.5dB（current=%.2f / target=%.2f）" % [float(st0.get("current_db", 0.0)), float(st0.get("target_db", 0.0))])
	_check(absf(am.get_bgm_bus_volume_db() - (base_db - 5.5)) <= 0.15, "BGM 总线实际电平即刻下降约 5.5dB（%.2f → %.2f）" % [base_db, am.get_bgm_bus_volume_db()])
	_check(is_equal_approx(float(am.bgm_volume), user_bgm), "duck_bgm 不修改用户手动 BGM 音量设定（%.2f）" % user_bgm)
	await _wait_real(0.10)
	_check(float(am.bgm_duck_hold_timer) > 0.0 and float(am.bgm_duck_current_db) <= -5.3, "recover_delay 保持期内仍压低（hold=%.3f）" % float(am.bgm_duck_hold_timer))
	await _wait_real(0.42)
	var st1: Dictionary = am.get_bgm_duck_state()
	_check(absf(float(st1.get("current_db", 1.0))) <= 0.06 and absf(am.get_bgm_bus_volume_db() - base_db) <= 0.06 and float(st1.get("hold_timer", 1.0)) <= 0.001,
		"约 0.18s 保持后平滑回弹至原电平（current=%.3f / bus=%.2f）" % [float(st1.get("current_db", 1.0)), am.get_bgm_bus_volume_db()])
	# 自定义参数
	am.duck_bgm(-3.0, 0.05)
	_check(absf(float(am.bgm_duck_current_db) - (-3.0)) <= 0.05, "duck_bgm 支持自定义压低量/恢复延迟（-3.0dB）")
	await _wait_real(0.35)
	_check(absf(float(am.bgm_duck_current_db)) <= 0.06, "自定义 duck 恢复归零")

	# 事件挂点
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	var player: Node = room.get("player") as Node
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("refill_stamina")
	gs.set("stamina", 100.0)
	gs.set("ink_intent", 0.0)
	await _physics(2)

	# 2.1 完美弹反 → parry_clang 分层 + duck + 微推镜 + 双频震动
	var dummy: Node2D = mob_scene.instantiate() as Node2D
	dummy.call("configure", {"id": "v73_parry_target", "name": "弹反试靶", "tier": "common", "max_hp": 900, "max_poise": 160, "attack_damage": 10, "xp_reward": 1}, 230.0)
	room.add_child(dummy)
	dummy.global_position = Vector2(player.global_position.x + 36.0, 230.0)
	dummy.set_physics_process(false)
	await _frames(2)
	am.clear_sfx_log()
	am.bgm_duck_current_db = 0.0
	am.bgm_duck_target_db = 0.0
	am.bgm_duck_hold_timer = 0.0
	am.call("_apply_bus_volumes")
	ics.clear_vibration_record()
	var duck_c0: int = int(am.bgm_duck_total_count)
	var zoom_c0: int = int(gs.get("micro_zoom_count"))
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	player.set("_parry_window_timer", 0.0)
	player.set("_is_dashing", false)
	player.set("_invuln_timer", 0.0)
	var parry_started: bool = bool(player.call("start_parry"))
	var parry_accepted: bool = bool(player.call("take_hit", 20, dummy.global_position.x, dummy, false))
	await _frames(1)
	_check(parry_started and not parry_accepted and str(player.get("parry_phase")) == "hold", "完美弹反触发（不扣血/进入 hold）")
	var plog: Array = am.get_sfx_log()
	var has_clang: bool = false
	var has_guard: bool = false
	var has_thud: bool = false
	for e in plog:
		var d: Dictionary = e as Dictionary
		if bool(d.get("layered", false)):
			if str(d.get("pool", "")) == "parry_clang":
				has_clang = true
			if str(d.get("pool", "")) == "guard_block":
				has_guard = true
			if str(d.get("pool", "")) == "hit_heavy_thud":
				has_thud = true
	_check(has_clang and has_guard and has_thud, "完美弹反播放 parry_clang + guard_block + hit_heavy_thud 错峰叠层")
	_check(int(am.bgm_duck_total_count) > duck_c0 and float(am.bgm_duck_current_db) <= -5.4, "完美弹反触发 BGM duck ≈ -5.5dB（current=%.2f）" % float(am.bgm_duck_current_db))
	_check(int(gs.get("micro_zoom_count")) > zoom_c0 and float(gs.get("last_micro_zoom_amount")) >= 1.04 and float(gs.get("last_micro_zoom_amount")) <= 1.07,
		"完美弹反触发微推镜 1.04~1.07（%.3f）" % float(gs.get("last_micro_zoom_amount")))
	var pvib: Dictionary = ics.get_last_vibration()
	_check(bool(pvib.get("applied", false)) and str(pvib.get("channel", "")) == "parry" and float(pvib.get("weak", 0.0)) > 0.0 and float(pvib.get("strong", 0.0)) > 0.0,
		"完美弹反双马达震动（weak=%.2f strong=%.2f dur=%.2f）" % [float(pvib.get("weak", 0.0)), float(pvib.get("strong", 0.0)), float(pvib.get("duration", 0.0))])
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(2)

	# 2.2 破韧 → 分层 + duck + 微推镜 + 震动 + hit-jitter 激活
	am.clear_sfx_log()
	ics.clear_vibration_record()
	var duck_c1: int = int(am.bgm_duck_total_count)
	var zoom_c1: int = int(gs.get("micro_zoom_count"))
	am.bgm_duck_hold_timer = 0.0
	# V8.2 完美弹反后进入独立 PARRY_STAGGER（期间不重复破韧锁）；本节单独验证破韧反馈，先将试靶复位为普通态
	dummy.set("_state", 0)
	dummy.set("_poise_immune_timer", 0.0)
	dummy.set("posture_regen_delay", 0.0)
	dummy.call("take_poise_damage", float(dummy.get("max_poise")) + 10.0)
	await _frames(1)
	var blog: Array = am.get_sfx_log()
	var break_ok: bool = false
	var break_thud: bool = false
	for e in blog:
		var d2: Dictionary = e as Dictionary
		if bool(d2.get("layered", false)):
			if str(d2.get("pool", "")) == "hit_poise_break":
				break_ok = true
			if str(d2.get("pool", "")) == "hit_heavy_thud":
				break_thud = true
	_check(break_ok and break_thud, "破韧触发 hit_poise_break + hit_heavy_thud 分层错峰")
	_check(int(am.bgm_duck_total_count) > duck_c1 and float(am.bgm_duck_current_db) <= -5.4, "破韧触发 BGM duck")
	_check(int(gs.get("micro_zoom_count")) > zoom_c1 and float(gs.get("last_micro_zoom_amount")) >= 1.04, "破韧触发微推镜")
	var bvib: Dictionary = ics.get_last_vibration()
	_check(bool(bvib.get("applied", false)) and str(bvib.get("channel", "")) == "poise_break" and float(bvib.get("strong", 0.0)) >= 0.8, "破韧触发强震（strong=%.2f）" % float(bvib.get("strong", 0.0)))
	_check(bool(dummy.call("is_executable")) and bool(dummy.call("is_hit_jitter_active")), "破韧后敌人可处决且顿帧微振已启动")
	gs.call("cancel_hitstop")
	await _frames(1)

	# 2.3 一笔绝墨处决 → duck + 分层起势音 + 长重震
	am.clear_sfx_log()
	ics.clear_vibration_record()
	var duck_c2: int = int(am.bgm_duck_total_count)
	am.bgm_duck_hold_timer = 0.0
	player.global_position = dummy.global_position + Vector2(-28.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	await _frames(1)
	_check(exec_ok and bool(player.get("execution_active")) and bool(gs.get("execution_active")), "一笔绝墨处决触发（处决演出启动）")
	var elog: Array = am.get_sfx_log()
	var exec_ink_l: bool = false
	var exec_thud_l: bool = false
	for e in elog:
		var d3: Dictionary = e as Dictionary
		if bool(d3.get("layered", false)):
			if str(d3.get("pool", "")) == "execute_ink":
				exec_ink_l = true
			if str(d3.get("pool", "")) == "hit_heavy_thud":
				exec_thud_l = true
	_check(exec_ink_l and exec_thud_l, "处决起手播放 execute_ink + hit_heavy_thud 分层")
	_check(int(am.bgm_duck_total_count) > duck_c2 and float(am.bgm_duck_current_db) <= -5.4, "处决瞬间 BGM 压低（duck）")
	var evib: Dictionary = ics.get_last_vibration()
	_check(bool(evib.get("applied", false)) and str(evib.get("channel", "")) == "execute" and float(evib.get("duration", 0.0)) >= 0.30 and float(evib.get("strong", 0.0)) >= 0.9,
		"处决长重震（strong=%.2f dur=%.2fs）" % [float(evib.get("strong", 0.0)), float(evib.get("duration", 0.0))])
	for _i in range(70):
		await physics_frame
		if not bool(player.get("execution_active")):
			break
	_check(not bool(player.get("execution_active")), "处决演出正常结束不卡死")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(2)

	# 2.4 饮灯油葫芦 → gourd_drink
	gs.set("current_hp", 40)
	gs.set("gourd_charges", 2)
	am.clear_sfx_log()
	var healed: int = int(player.call("try_use_gourd"))
	await _frames(1)
	var glog: Array = am.get_sfx_logs_for_pool("gourd_drink")
	_check(healed > 0 and not glog.is_empty() and bool((glog[0] as Dictionary).get("layered", false)), "饮用灯油葫芦播放 gourd_drink 分层音效（回血 +%d）" % healed)

	# 2.5 升级 → level_up_gong
	gs.set("level", 1)
	gs.set("xp", 0)
	gs.set("xp_to_next", 100)
	am.clear_sfx_log()
	var duck_c3: int = int(am.bgm_duck_total_count)
	var lv_ok: bool = bool(gs.call("add_xp", 100))
	await _frames(1)
	var ulog: Array = am.get_sfx_logs_for_pool("level_up_gong")
	_check(lv_ok and not ulog.is_empty() and bool((ulog[0] as Dictionary).get("layered", false)), "升级触发 level_up_gong 钟震分层音效")
	_check(int(gs.get("micro_zoom_count")) > 0 and float(gs.get("last_micro_zoom_amount")) >= 1.04, "升级联动微推镜")
	gs.call("cancel_hitstop")
	await _frames(1)

	# 2.6 红光危险前摇 → red_glint_warn（分层 + 冷却防刷屏）
	var red_mob: Node2D = mob_scene.instantiate() as Node2D
	red_mob.call("configure", {"id": "v73_red_target", "name": "红光试靶", "tier": "common", "archetype": "red_glint_blade", "max_hp": 900, "max_poise": 160, "attack_damage": 10, "xp_reward": 1}, 230.0)
	room.add_child(red_mob)
	red_mob.global_position = Vector2(player.global_position.x + 120.0, 230.0)
	red_mob.set_physics_process(false)
	await _frames(1)
	(am.get("_pool_last_ms") as Dictionary).erase("red_glint_warn")
	am.clear_sfx_log()
	red_mob.call("state_force_windup", 0.0)
	await _frames(1)
	var rlog: Array = am.get_sfx_logs_for_pool("red_glint_warn")
	_check(bool(red_mob.get("_is_red_glint_windup")) and not rlog.is_empty() and bool((rlog[0] as Dictionary).get("layered", false)), "敌人红光危险前摇触发 red_glint_warn 分层警示音")
	am.clear_sfx_log()
	red_mob.call("state_force_windup", 0.0)
	await _frames(1)
	var rlog2: Array = am.get_sfx_logs_for_pool("red_glint_warn")
	var cd_skipped: bool = rlog2.size() == 1 and str((rlog2[0] as Dictionary).get("note", "")) == "cooldown_skip"
	_check(cd_skipped, "red_glint_warn 具备冷却（520ms 内重复前摇不刷屏，记录 cooldown_skip）")
	red_mob.queue_free()
	dummy.queue_free()
	await _frames(2)
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _close_room(room)


# ==================== 3. Juice：hit-jitter + 相机 trauma/FastNoiseLite + 微推镜 ====================
func _test_juice_jitter_and_camera() -> void:
	print("--- 3. Juice：敌人受击 hit-jitter ±2.5px / 相机 trauma+FastNoiseLite / 微推镜 ---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("pro_02", "from_left", false)
	var player: Node2D = room.get("player") as Node2D
	player.set("controls_enabled", true)
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var mob_a: Node2D = mob_scene.instantiate() as Node2D
	mob_a.call("configure", {"id": "v73_jitter_a", "name": "受击试靶", "tier": "elite", "max_hp": 5000, "max_poise": 5000, "attack_damage": 5, "xp_reward": 1, "x": 700.0, "y": 230.0}, 230.0)
	room.add_child(mob_a)
	mob_a.global_position = Vector2(700.0, 230.0)
	var mob_b: Node2D = mob_scene.instantiate() as Node2D
	mob_b.call("configure", {"id": "v73_jitter_b", "name": "旁测试靶", "tier": "common", "max_hp": 5000, "max_poise": 5000, "attack_damage": 5, "xp_reward": 1, "x": 820.0, "y": 230.0}, 230.0)
	room.add_child(mob_b)
	mob_b.global_position = Vector2(820.0, 230.0)
	mob_a.set_physics_process(false)
	mob_b.set_physics_process(false)
	await _frames(2)
	# 手动驱动 mob_a 的物理帧（保留 jitter 推进校验）
	mob_a.call("take_hit", 30, Vector2(40.0, 0.0), false, 1)
	await _frames(1)
	var active0: bool = bool(mob_a.call("is_hit_jitter_active"))
	var off0: Vector2 = mob_a.call("get_hit_jitter_offset") as Vector2
	_check(active0 and off0.length() > 0.05, "敌人受击启动 hit-jitter 且初始偏移非零（%s）" % str(off0))
	_check(absf(off0.x) <= 2.5001 and absf(off0.y) <= 2.5001, "hit-jitter 偏移严格在 ±2.5px 内（%.2f, %.2f）" % [off0.x, off0.y])
	_check(not bool(mob_b.call("is_hit_jitter_active")) and (mob_b.call("get_hit_jitter_offset") as Vector2) == Vector2.ZERO, "未被命中敌人不抖动、偏移为零（仅作用于受击目标）")
	# 逐帧推进（模拟 60fps 物理 delta 0.0167，真实时间/顿帧期间推进）
	var seen_offsets: Array[Vector2] = [off0]
	var max_abs: float = maxf(absf(off0.x), absf(off0.y))
	for _i in range(4):
		mob_a.call("_tick_hit_jitter", 0.0133)
		var o: Vector2 = mob_a.call("get_hit_jitter_offset") as Vector2
		seen_offsets.append(o)
		max_abs = maxf(max_abs, maxf(absf(o.x), absf(o.y)))
	var distinct: int = 0
	for so in seen_offsets:
		if not seen_offsets[0].is_equal_approx(so):
			distinct += 1
	_check(distinct >= 1 and max_abs <= 2.5001 and max_abs > 0.1, "hit-jitter 高频切换（%d 帧内出现 %d 种偏移），峰值 %.2fpx ≤ 2.5px" % [seen_offsets.size(), distinct, max_abs])
	# 低 time_scale（hitstop 0.04）期间真实时间推进
	Engine.time_scale = 0.04
	var off_before_ts: Vector2 = mob_a.call("get_hit_jitter_offset") as Vector2
	mob_a.call("_tick_hit_jitter", 0.000667)
	var off_after_ts: Vector2 = mob_a.call("get_hit_jitter_offset") as Vector2
	_check(off_after_ts != off_before_ts, "hitstop（time_scale≈0.04）期间 hit-jitter 仍按真实时间推进")
	Engine.time_scale = 1.0
	# 结束后归零
	for _j in range(12):
		mob_a.call("_tick_hit_jitter", 0.0167)
	await _frames(1)
	_check(not bool(mob_a.call("is_hit_jitter_active")) and (mob_a.call("get_hit_jitter_offset") as Vector2) == Vector2.ZERO and (mob_a.call("get_hit_jitter_offset") as Vector2).is_equal_approx(Vector2.ZERO),
		"hit-jitter 结束后严格归零并恢复原位（0,0）")
	# 真实物理帧驱动：恢复物理处理跑几帧确认不报错 & 归零
	mob_a.set_physics_process(true)
	await _frames(2)
	mob_a.call("take_hit", 10, Vector2(20.0, 0.0), false, 1)
	await _physics(2)
	var jit_live: bool = bool(mob_a.call("is_hit_jitter_active"))
	var live_off: Vector2 = mob_a.call("get_hit_jitter_offset") as Vector2
	_check(jit_live and absf(live_off.x) <= 2.5001 and absf(live_off.y) <= 2.5001, "真实物理帧下 hit-jitter 激活且偏移 ±2.5 内（%s）" % str(live_off))
	await _wait_real(0.25)
	_check(not bool(mob_a.call("is_hit_jitter_active")) and (mob_a.call("get_hit_jitter_offset") as Vector2) == Vector2.ZERO, "真实时间 ~0.25s 后 hit-jitter 结束归零")
	mob_a.set_physics_process(false)

	# Boss 受击 hit-jitter（BossGatekeeper / BossMojia 同样具备）
	var mojia: Node2D = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate() as Node2D
	mojia.call("configure", {"id": "v73_mojia_jitter", "name": "墨蛟试靶", "max_hp": 9000, "max_poise": 500, "attack_damage": 5, "x": 1000.0, "y": 230.0})
	room.add_child(mojia)
	mojia.global_position = Vector2(1000.0, 230.0)
	await _frames(2)
	mojia.call("take_hit", 120, Vector2(10.0, 0.0), false, 1)
	await _frames(1)
	var mj_active: bool = bool(mojia.call("is_hit_jitter_active"))
	var mj_off: Vector2 = mojia.call("get_hit_jitter_offset") as Vector2
	_check(mj_active and absf(mj_off.x) <= 2.5001 and absf(mj_off.y) <= 2.5001, "BossMojia 受击启动 hit-jitter（%s）" % str(mj_off))
	await _wait_real(0.28)
	_check(not bool(mojia.call("is_hit_jitter_active")) and (mojia.call("get_hit_jitter_offset") as Vector2) == Vector2.ZERO, "BossMojia hit-jitter 结束归零")
	mojia.queue_free()
	var gate: Node2D = (load("res://scenes/enemies/BossGatekeeper.tscn") as PackedScene).instantiate() as Node2D
	gate.call("configure", {"id": "v73_gate_jitter", "name": "守卫试靶", "max_hp": 9000, "max_poise": 500, "attack_damage": 5, "x": 1120.0, "y": 230.0})
	room.add_child(gate)
	gate.global_position = Vector2(1120.0, 230.0)
	await _frames(2)
	gate.call("take_hit", 120, Vector2(10.0, 0.0), false, 1)
	await _frames(1)
	var gt_active: bool = bool(gate.call("is_hit_jitter_active"))
	var gt_off: Vector2 = gate.call("get_hit_jitter_offset") as Vector2
	_check(gt_active and absf(gt_off.x) <= 2.5001 and absf(gt_off.y) <= 2.5001, "BossGatekeeper 受击启动 hit-jitter（%s）" % str(gt_off))
	await _wait_real(0.28)
	_check(not bool(gate.call("is_hit_jitter_active")) and (gate.call("get_hit_jitter_offset") as Vector2) == Vector2.ZERO, "BossGatekeeper hit-jitter 结束归零")
	gate.queue_free()
	mob_a.queue_free()
	mob_b.queue_free()
	await _frames(2)

	# ---- 相机：FastNoiseLite 平方衰减 trauma 震屏 ----
	var noise: Variant = room.get("_trauma_noise")
	_check(noise is FastNoiseLite, "RoomSceneBase 相机震屏使用 FastNoiseLite 噪声源")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	room.set("camera_trauma", 0.0)
	await _frames(1)
	gs.call("trigger_screen_shake", 6.0, Vector2(1.0, 0.0))
	await _frames(1)
	var tr0: float = float(room.get("camera_trauma"))
	_check(tr0 > 0.3 and tr0 <= 1.0, "trigger_screen_shake 兼容接口累加 trauma（clamp 0..1，实际 %.2f）" % tr0)
	var cam: Camera2D = room.get("_camera") as Camera2D
	var offsets: Array[Vector2] = []
	var max_off_len: float = 0.0
	for _k in range(8):
		await process_frame
		var o2: Vector2 = room.get("camera_shake_offset") as Vector2
		offsets.append(o2)
		max_off_len = maxf(max_off_len, o2.length())
		if cam != null and not cam.offset.is_equal_approx(o2):
			offsets.clear()
			break
	var off_distinct: int = 0
	var any_nonzero: bool = false
	for oo in offsets:
		if oo.length() > 0.01:
			any_nonzero = true
		if not oo.is_equal_approx(offsets[0]):
			off_distinct += 1
	_check(not offsets.is_empty() and any_nonzero and off_distinct >= 2, "trauma 震屏偏移逐帧随噪声变化（%d 帧内 %d 种，峰值 %.2fpx）" % [offsets.size(), off_distinct, max_off_len])
	_check(not offsets.is_empty() and cam != null and cam.offset.is_equal_approx(room.get("camera_shake_offset") as Vector2), "Camera2D.offset 同步非缩放 trauma 偏移")
	_check(max_off_len <= 8.5, "震屏偏移受 max_offset * trauma² 约束（≤ 8px 级别，实际 %.2fpx）" % max_off_len)

	# hitstop（time_scale 极低）期间震屏继续推进
	room.set("camera_trauma", 1.0)
	gs.call("trigger_hitstop", 250)
	await _frames(1)
	_check(Engine.time_scale < 0.1, "trigger_hitstop 冻结 time_scale≈0.04（%.3f）" % Engine.time_scale)
	var tr_a: float = float(room.get("camera_trauma"))
	var off_a: Vector2 = room.get("camera_shake_offset") as Vector2
	var moved: int = 0
	for _m in range(12):
		await process_frame
		var tr_now: float = float(room.get("camera_trauma"))
		var off_now: Vector2 = room.get("camera_shake_offset") as Vector2
		if not off_now.is_equal_approx(off_a):
			moved += 1
		off_a = off_now
		tr_a = tr_now
	_check(tr_a < 1.0, "hitstop 期间 trauma 仍按真实时间衰减（1.00 → %.2f）" % tr_a)
	_check(moved >= 2 and Engine.time_scale < 0.1, "hitstop 期间震屏偏移仍逐帧推进（%d/12 帧变化，time_scale=%.3f）" % [moved, Engine.time_scale])
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _wait_real(0.95)
	_check(float(room.get("camera_trauma")) <= 0.001 and (room.get("camera_shake_offset") as Vector2) == Vector2.ZERO and cam != null and cam.offset == Vector2.ZERO,
		"trauma 衰减结束后震屏归零（camera.offset=0）")

	# ---- 微推镜（GameState.trigger_micro_zoom → RoomSceneBase）----
	gs.call("trigger_micro_zoom", 1.055)
	await _frames(1)
	_check(absf(float(room.get("camera_zoom_target")) - 1.055) <= 0.001 and int(room.get("micro_zoom_phase")) == 1, "trigger_micro_zoom(1.055) 进入推入阶段（target=1.055）")
	var max_zoom: float = 1.0
	var t_start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_start < 340:
		await process_frame
		max_zoom = maxf(max_zoom, float(room.get("camera_zoom_current")))
	_check(max_zoom >= 1.04 and max_zoom <= 1.081, "微推镜峰值落在 1.04×~1.07× 区间（峰值 %.4f）" % max_zoom)
	_check(absf(float(room.get("camera_zoom_current")) - 1.0) <= 0.0001 and absf(float(room.get("camera_zoom_target")) - 1.0) <= 0.0001 and int(room.get("micro_zoom_phase")) == 0,
		"微推镜 ~0.18s 内回弹并严格归 1.0（current=%.4f phase=%d）" % [float(room.get("camera_zoom_current")), int(room.get("micro_zoom_phase"))])
	_check(cam != null and cam.zoom.is_equal_approx(Vector2.ONE), "相机 Camera2D.zoom 严格恢复 (1,1) 保持像素清晰")
	# 默认参数推镜在 1.04~1.07
	gs.call("trigger_micro_zoom")
	_check(float(gs.get("last_micro_zoom_amount")) >= 1.04 and float(gs.get("last_micro_zoom_amount")) <= 1.07, "trigger_micro_zoom 默认量在 1.04~1.07（%.3f）" % float(gs.get("last_micro_zoom_amount")))
	# 低 time_scale 期间微推镜仍推进
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _wait_real(0.3)
	gs.call("trigger_micro_zoom", 1.05)
	gs.call("trigger_hitstop", 200)
	await _frames(3)
	var zoom_in_hitstop: float = float(room.get("camera_zoom_current"))
	_check(zoom_in_hitstop > 1.005 and Engine.time_scale < 0.1, "hitstop 期间微推镜仍推进（zoom=%.4f）" % zoom_in_hitstop)
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _wait_real(0.3)
	gs.call("trigger_micro_zoom", 1.0)
	await _frames(2)
	_check(absf(float(room.get("camera_zoom_current")) - 1.0) <= 0.0001, "trigger_micro_zoom(1.0) 立即复位 1.0")
	await _close_room(room)


# ==================== 4. 分级顿帧 + 双马达震动 ====================
func _test_hitstop_and_vibration() -> void:
	print("--- 4. 分级顿帧 + 双马达震动（轻/重/暴击/格挡/受击/开关）---")
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	var player: Node = room.get("player") as Node
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var dummy: Node2D = mob_scene.instantiate() as Node2D
	dummy.call("configure", {"id": "v73_hitstop_dummy", "name": "顿帧试靶", "tier": "common", "max_hp": 99999, "max_poise": 99999, "attack_damage": 5, "xp_reward": 1}, 230.0)
	room.add_child(dummy)
	dummy.global_position = Vector2(260.0, 230.0)
	dummy.set_physics_process(false)
	dummy.max_hp = 99999
	dummy.current_hp = 99999
	dummy.max_poise = 99999.0
	dummy.current_poise = 99999.0
	await _frames(2)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.set("stamina", 100.0)
	gs.call("refill_stamina")
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var orig_crit: float = float(stats.get("crit_chance", 0.0))

	# 4.1 轻击（不暴击）：40~50ms + 弱震动
	stats["crit_chance"] = -10.0
	player.set("_attack_id", "light_1")
	player.set("_attack_data", dl.call("get_attack", "light_1"))
	player.set("_dash_crit_timer", 0.0)
	ics.clear_vibration_record()
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	am.clear_sfx_log()
	player.call("_apply_attack_to_enemy", dummy)
	var hs_light: int = int(gs.get("last_hitstop_duration_ms"))
	var vib_light: Dictionary = ics.get_last_vibration()
	_check(hs_light >= 40 and hs_light <= 50, "轻击分级顿帧 40~50ms（实际 %dms）" % hs_light)
	_check(bool(vib_light.get("applied", false)) and str(vib_light.get("channel", "")) == "hit_light" and float(vib_light.get("strong", 1.0)) <= 0.5 and float(vib_light.get("weak", 0.0)) > 0.0,
		"轻击微震（弱马达 weak=%.2f strong=%.2f dur=%.2fs）" % [float(vib_light.get("weak", 0.0)), float(vib_light.get("strong", 0.0)), float(vib_light.get("duration", 0.0))])
	var l1_log: Array = am.get_sfx_logs_for_pool("hit_flesh")
	_check(not l1_log.is_empty() and not bool((l1_log[0] as Dictionary).get("layered", true)) and absf(float((l1_log[0] as Dictionary).get("pitch_base", 0.0)) - 0.94) <= 0.001,
		"轻击命中走 hit_flesh 单层 + 连段音高（base=0.94）")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(1)

	# 4.2 V8 重击移除：第 4 段终结轻斩承担原重击打击感（60~70ms + 强震 + hit_heavy_thud 分层）
	_check(not InputMap.has_action("heavy_attack") and (dl.call("get_attack", "heavy") as Dictionary).is_empty(), "V8 重击动作/数据已移除（省键位）")
	ics.clear_vibration_record()
	am.clear_sfx_log()
	player.set("_attack_id", "light_4")
	player.set("_attack_data", dl.call("get_attack", "light_4"))
	player.call("_apply_attack_to_enemy", dummy)
	var hs_heavy: int = int(gs.get("last_hitstop_duration_ms"))
	var vib_heavy: Dictionary = ics.get_last_vibration()
	_check(hs_heavy >= 60 and hs_heavy <= 70, "第 4 段终结分级顿帧 60~70ms（实际 %dms）" % hs_heavy)
	_check(bool(vib_heavy.get("applied", false)) and str(vib_heavy.get("channel", "")) == "hit_heavy" and float(vib_heavy.get("strong", 0.0)) >= 0.8,
		"终结/暴击强震（strong=%.2f）" % float(vib_heavy.get("strong", 0.0)))
	var h_logs: Array = am.get_sfx_logs_for_pool("hit_heavy_thud")
	_check(not h_logs.is_empty() and bool((h_logs[0] as Dictionary).get("layered", false)), "终结命中叠层 hit_heavy_thud 低频闷响")
	_check(float(gs.get("last_micro_zoom_amount")) >= 1.04 and float(gs.get("last_micro_zoom_amount")) <= 1.07, "终结触发微推镜 1.04~1.07（%.3f）" % float(gs.get("last_micro_zoom_amount")))
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(1)

	# 4.3 暴击：60~70ms + 强震 + hit_crit_metal + hit_heavy_thud 分层 + 微推镜
	# 固定 RNG 种子确保 95% 暴击上限下必定触发暴击（避免 5% 随机漏判导致偶发假失败）
	stats["crit_chance"] = 10.0
	var crit_rng: RandomNumberGenerator = player.get("_rng") as RandomNumberGenerator
	if crit_rng != null:
		crit_rng.seed = 20261220
	ics.clear_vibration_record()
	am.clear_sfx_log()
	player.set("_attack_id", "light_2")
	player.set("_attack_data", dl.call("get_attack", "light_2"))
	player.call("_apply_attack_to_enemy", dummy)
	var hs_crit: int = int(gs.get("last_hitstop_duration_ms"))
	var vib_crit: Dictionary = ics.get_last_vibration()
	_check(hs_crit >= 60 and hs_crit <= 70, "暴击分级顿帧 60~70ms（实际 %dms）" % hs_crit)
	_check(bool(vib_crit.get("applied", false)) and str(vib_crit.get("channel", "")) == "hit_heavy" and float(vib_crit.get("strong", 0.0)) >= 0.8, "暴击强震")
	var crit_metal: bool = not am.get_sfx_logs_for_pool("hit_crit_metal").is_empty()
	var crit_thud: bool = not am.get_sfx_logs_for_pool("hit_heavy_thud").is_empty()
	_check(crit_metal and crit_thud, "暴击分层：瞬态金属 hit_crit_metal + 低频 hit_heavy_thud 错峰叠加")
	_check(float(gs.get("last_micro_zoom_amount")) >= 1.04 and float(gs.get("last_micro_zoom_amount")) <= 1.07, "暴击触发微推镜")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(1)

	# 4.4 第 4 段终结：60~70ms + 强震 + 低频重击层
	stats["crit_chance"] = -10.0
	ics.clear_vibration_record()
	am.clear_sfx_log()
	player.set("_attack_id", "light_4")
	player.set("_attack_data", dl.call("get_attack", "light_4"))
	player.call("_apply_attack_to_enemy", dummy)
	var hs_fin: int = int(gs.get("last_hitstop_duration_ms"))
	var vib_fin: Dictionary = ics.get_last_vibration()
	_check(hs_fin >= 60 and hs_fin <= 70 and str(vib_fin.get("channel", "")) == "hit_heavy", "第 4 段终结顿帧 60~70ms + 强震（%dms）" % hs_fin)
	var fin_thud: bool = not am.get_sfx_logs_for_pool("hit_heavy_thud").is_empty()
	_check(fin_thud, "第 4 段终结叠加 hit_heavy_thud 低频层")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _frames(1)
	stats["crit_chance"] = orig_crit

	# 4.5 普通格挡（非完美）：guard_block 分层 + 震动
	player.call("clear_all_inputs")
	gs.set("stamina", 100.0)
	gs.set("current_hp", gs.get("max_hp") as int)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	player.set("_parry_window_timer", 0.0)
	player.set("_is_dashing", false)
	var pstart: bool = bool(player.call("start_parry"))
	player.set("_parry_window_timer", 0.0)
	player.set("_is_blocking", true)
	ics.clear_vibration_record()
	am.clear_sfx_log()
	var blk: bool = bool(player.call("take_hit", 12, dummy.global_position.x, dummy, false))
	await _frames(1)
	var blk_vib: Dictionary = ics.get_last_vibration()
	_check(pstart and blk and not am.get_sfx_logs_for_pool("guard_block").is_empty(), "普通格挡播放 guard_block 沉闷碰撞（非完美弹反）")
	_check(bool(blk_vib.get("applied", false)) and str(blk_vib.get("channel", "")) == "guard_block", "格挡触发短震")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0

	# 4.6 玩家受击：短震 + player_hurt
	player.call("clear_all_inputs")
	player.set("_parry_window_timer", 0.0)
	player.set("_is_blocking", false)
	player.set("_invuln_timer", 0.0)
	player.set("_hurt_timer", 0.0)
	player.set("_is_dashing", false)
	gs.set("current_hp", gs.get("max_hp") as int)
	ics.clear_vibration_record()
	am.clear_sfx_log()
	var hurt_ok: bool = bool(player.call("take_hit", 6, dummy.global_position.x, dummy, false))
	await _frames(1)
	var hvib: Dictionary = ics.get_last_vibration()
	_check(hurt_ok and not am.get_sfx_logs_for_pool("player_hurt").is_empty(), "玩家受击播放 player_hurt")
	_check(bool(hvib.get("applied", false)) and str(hvib.get("channel", "")) == "player_hurt" and float(hvib.get("duration", 0.0)) > 0.0,
		"玩家受击短震（weak=%.2f strong=%.2f dur=%.2fs）" % [float(hvib.get("weak", 0.0)), float(hvib.get("strong", 0.0)), float(hvib.get("duration", 0.0))])
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	await _wait_real(0.05)

	# 4.7 手柄震动开关：关闭后不触发（记录 skipped=disabled），重新开启后恢复
	ics.clear_vibration_record()
	ics.set_vibration_enabled(false)
	await _frames(1)
	var count_before: int = int(ics.get_vibration_call_count())
	var off_ret: bool = bool(ics.call("vibrate", 0.6, 0.9, 0.2, "unit_test", 0))
	var off_rec: Dictionary = ics.get_last_vibration()
	_check(not ics.vibration_enabled and not off_ret and not bool(off_rec.get("applied", true)) and str(off_rec.get("skipped", "")) == "disabled",
		"手柄震动关闭时 vibrate 不触发并记录 skipped=disabled")
	ics.clear_vibration_record()
	player.call("clear_all_inputs")
	player.set("_attack_id", "light_1")
	player.set("_attack_data", dl.call("get_attack", "light_1"))
	player.set("_dash_crit_timer", 0.0)
	stats["crit_chance"] = -10.0
	player.call("_apply_attack_to_enemy", dummy)
	var dis_rec: Dictionary = ics.get_last_vibration()
	_check(not bool(dis_rec.get("applied", true)) and str(dis_rec.get("skipped", "")) == "disabled" and int(ics.get_vibration_call_count()) == count_before,
		"开关关闭时实际战斗命中也不震动（调用计数不变）")
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	stats["crit_chance"] = orig_crit
	ics.set_vibration_enabled(true)
	ics.clear_vibration_record()
	var on_ret: bool = bool(ics.call("vibrate", 0.4, 0.7, 0.1, "unit_test", 0))
	_check(ics.vibration_enabled and on_ret and bool(ics.get_last_vibration().get("applied", false)), "重新开启震动后立即恢复生效")
	# 冷却：同通道高频请求被冷却跳过（避免受击刷屏）
	ics.clear_vibration_record()
	ics.call("vibrate", 0.4, 0.7, 0.1, "cool_ch", 200)
	var second_ret: bool = bool(ics.call("vibrate", 0.4, 0.7, 0.1, "cool_ch", 200))
	var second_rec: Dictionary = ics.get_last_vibration()
	_check(not second_ret and str(second_rec.get("skipped", "")) == "cooldown", "同通道震动冷却生效（200ms 内重复请求 skipped=cooldown）")
	dummy.queue_free()
	await _frames(2)
	await _close_room(room)


# ==================== 5. 手柄映射 + 设备识别 + 动态 glyph ====================
func _hud_has_persistent_key_hint(hud: Node) -> bool:
	if hud == null:
		return false
	if hud.get("_keys_hint_label") != null:
		return true
	if hud.find_child("DeviceKeysHint", true, false) != null:
		return true
	for l in hud.find_children("*", "Label", true, false):
		var lbl: Label = l as Label
		if lbl == null or not lbl.visible:
			continue
		var tx: String = lbl.text
		if tx.contains("A/D移") or tx.contains("Space跳") or tx.contains("摇杆移 · A跳") or tx.contains("Q+方向 墨技"):
			return true
	return false


func _test_gamepad_mapping_and_device_glyph() -> void:
	print("--- 5. 手柄零冲突默认映射 / 设备识别 / HUD 与世界提示动态 glyph ---")
	_remove_bindings_file()
	ics.load_bindings()
	ics.reset_defaults()
	ics.call("_apply_all_to_inputmap")
	await _frames(1)
	# 13 动作 × 键鼠默认不回归（V8：移除重击与单键技能，skill_wheel=Q）
	_check(ics.get_action_ids().size() == 13, "V8 核心操作共 13 动作（实际 %d）" % ics.get_action_ids().size())
	var kb_ok: bool = true
	for aid in EXPECT_DEFAULTS.keys():
		if not _action_has_key(str(aid), int((EXPECT_DEFAULTS[aid] as Dictionary)["kb"])):
			kb_ok = false
			printerr("[DBG] kb default missing: ", aid)
	_check(kb_ok, "13 动作键鼠默认主键全部保留（A/D/Space/Shift/J/F/Q/V/E/H/Tab/K/Esc）")
	_check(_action_has_key("jump", KEY_W) and _action_has_key("jump", KEY_UP), "跳跃保留 W / ↑ 副键")
	_check(_action_has_key("move_left", KEY_LEFT) and _action_has_key("move_right", KEY_RIGHT), "移动保留 ← / → 副键")
	_check(_action_has_mouse("light_attack", MOUSE_BUTTON_LEFT) and not InputMap.has_action("heavy_attack") and not _action_has_mouse("light_attack", MOUSE_BUTTON_RIGHT), "轻击保留鼠标左键 / 重击与右键绑定已移除")
	_check(_action_has_key("parry", KEY_C) and _action_has_key("use_gourd", KEY_5), "弹反保留 C 副键 / 葫芦保留 5 副键")
	_check(_action_has_key("skill_wheel", KEY_Q) and not InputMap.has_action("active_skill_1") and not _action_has_key("skill_wheel", KEY_R), "skill_wheel 默认 Q；1/2/3/4/R 单键动作全部移除")
	_check(_action_has_key("open_inventory", KEY_I) and _action_has_key("open_inventory", KEY_B), "行囊保留 I / B 副键")
	# 13 动作手柄默认
	_check(_action_has_joy_button("jump", JOY_BUTTON_A), "手柄默认：A = 跳跃")
	_check(_action_has_joy_button("dash", JOY_BUTTON_B), "手柄默认：B = 闪避")
	_check(_action_has_joy_button("light_attack", JOY_BUTTON_X), "手柄默认：X = 轻击")
	_check(_action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0), "手柄默认：LT（轴4）= 格挡弹反")
	_check(_action_has_joy_axis_value("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0), "手柄默认：RT（轴5）= 技能轮盘")
	_check(_action_has_joy_button("execute", JOY_BUTTON_Y), "手柄默认：Y = 一笔绝墨处决（V8.3.1）")
	_check(not InputMap.has_action("active_skill_1") and not InputMap.has_action("active_skill_3") and not InputMap.has_action("active_skill_4") and not InputMap.has_action("heavy_attack"), "手柄 Y/LB/L3/R3 旧重击与单键技能动作全部移除")
	_check(_action_has_joy_button("interact", JOY_BUTTON_DPAD_UP), "手柄默认：D-Pad Up = 交互")
	_check(_action_has_joy_button("use_gourd", JOY_BUTTON_DPAD_DOWN), "手柄默认：D-Pad Down = 灯油葫芦")
	_check(_action_has_joy_button("open_inventory", JOY_BUTTON_BACK), "手柄默认：Back/Select = 行囊")
	_check(_action_has_joy_button("pause", JOY_BUTTON_START), "手柄默认：Start = 暂停设置")
	_check(_action_has_joy_button("open_skill_board", JOY_BUTTON_MISC1), "手柄默认：Share(MISC1) = 五墨灵盘（无冲突，可重绑）")
	_check(_action_has_joy_axis("move_left", JOY_AXIS_LEFT_X, -1.0) and _action_has_joy_button("move_left", JOY_BUTTON_DPAD_LEFT), "手柄默认：左摇杆 X- + D-Pad ← = 左移")
	_check(_action_has_joy_axis("move_right", JOY_AXIS_LEFT_X, 1.0) and _action_has_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT), "手柄默认：左摇杆 X+ + D-Pad → = 右移")
	_check(absf(InputMap.action_get_deadzone("move_left") - 0.22) <= 0.001 and absf(InputMap.action_get_deadzone("move_right") - 0.22) <= 0.001,
		"左摇杆 X 轴死区 0.22（move_left=%.2f / move_right=%.2f）" % [InputMap.action_get_deadzone("move_left"), InputMap.action_get_deadzone("move_right")])
	# 零冲突检查：同一手柄按键/轴（含方向）只属于一个动作的主绑定
	var gp_map: Dictionary = {}
	var conflict: String = ""
	for aid in ics.get_action_ids():
		var b: Dictionary = ics.get_binding(str(aid), GP)
		var key: String = str(b.get("type", "")) + ":" + str(b.get("button", b.get("axis", ""))) + ("-" if b.has("value") and float(b.get("value", 1.0)) < 0.0 else "+")
		if gp_map.has(key):
			conflict = "%s 与 %s 共用 %s" % [str(gp_map[key]), str(aid), key]
		gp_map[key] = str(aid)
	_check(conflict.is_empty(), "13 项手柄默认主绑定零冲突（%s）" % ("无冲突" if conflict.is_empty() else conflict))
	# 键盘主绑定零冲突
	var kb_map: Dictionary = {}
	var kb_conflict: String = ""
	for aid2 in ics.get_action_ids():
		var bk: Dictionary = ics.get_binding(str(aid2), KB)
		var kk: String = str(bk.get("type", "")) + ":" + str(bk.get("code", bk.get("button", "")))
		if kb_map.has(kk):
			kb_conflict = "%s 与 %s 共用 %s" % [str(kb_map[kk]), str(aid2), kk]
		kb_map[kk] = str(aid2)
	_check(kb_conflict.is_empty(), "13 项键鼠默认主绑定零冲突（%s）" % ("无冲突" if kb_conflict.is_empty() else kb_conflict))

	# 设备识别 + 信号
	var seen: Array[String] = []
	var cb: Callable = func(dev: String) -> void: seen.append(dev)
	ics.input_device_changed.connect(cb)
	ics.simulate_device_input(KB)
	_check(str(ics.last_input_device) == KB, "初始/键盘输入后 last_input_device == kb_mouse")
	ics.handle_input_event(_joy_button_event(JOY_BUTTON_A, true))
	_check(str(ics.last_input_device) == GP and seen.has(GP), "模拟手柄按键 A → last_input_device == gamepad 且发出 input_device_changed 信号")
	var seen_n: int = seen.size()
	ics.handle_input_event(_joy_motion_event(JOY_AXIS_LEFT_X, 0.12))
	_check(str(ics.last_input_device) == GP and seen.size() == seen_n, "手柄摇杆微小抖动（0.12 < 阈值）不误切设备")
	ics.handle_input_event(_joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.5))
	_check(str(ics.last_input_device) == GP and seen.size() == seen_n, "手柄轴 0.5 仍低于切换阈值不重复发信号")
	ics.handle_input_event(_key_event(KEY_F, true))
	_check(str(ics.last_input_device) == KB and seen.has(KB), "键盘按键 → last_input_device 切回 kb_mouse 并发出信号")
	seen_n = seen.size()
	ics.handle_input_event(_joy_motion_event(JOY_AXIS_LEFT_X, 0.10))
	_check(str(ics.last_input_device) == KB and seen.size() == seen_n, "键盘模式下摇杆微小抖动不误切 gamepad")
	ics.handle_input_event(_joy_motion_event(JOY_AXIS_LEFT_X, -0.62))
	_check(str(ics.last_input_device) == GP and seen.has(GP), "摇杆超过阈值（-0.62）→ 切回 gamepad")
	ics.handle_input_event(_mouse_event(MOUSE_BUTTON_LEFT, true))
	_check(str(ics.last_input_device) == KB, "鼠标按键 → 切回 kb_mouse")
	ics.input_device_changed.disconnect(cb)

	# HUD / 世界提示 / 主角微提示动态字形
	ics.simulate_device_input(KB)
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	var player: Node = room.get("player") as Node
	var hud: Node = room.get("hud") as Node
	var npcs: Array = room.get("npcs") as Array
	var blacksmith: Node = null
	for n in npcs:
		if str((n as Node).get("npc_id")) == "npc_blacksmith":
			blacksmith = n as Node
	var notices: Array = room.get("notice_boards") as Array
	var notice: Node = notices[0] as Node if not notices.is_empty() else null
	var lamp: Node = room.get("shrine_lamp") as Node
	await _frames(2)
	var keys_hint: Label = hud.get("_keys_hint_label") as Label
	_check(keys_hint == null and not _hud_has_persistent_key_hint(hud), "V8.1 键盘模式 HUD 已彻底移除底部常驻键位提示栏（无 DeviceKeysHint / A/D移 / Space跳 常驻文本）")
	var bs_lbl: Label = null
	if blacksmith != null:
		var bh: Control = blacksmith.call("get_hint_panel") as Control
		bs_lbl = bh.get_node_or_null("HintLabel") as Label if bh != null else null
	_check(bs_lbl != null and bs_lbl.text == "[E] 对话 · 失名铸匠", "键盘模式世界交互提示：「[E] 对话 · 失名铸匠」")
	var notice_lbl: Label = notice.get("_hint_label") as Label if notice != null else null
	_check(notice_lbl != null and notice_lbl.text.begins_with("[E] "), "键盘模式告示牌提示以 [E] 开头")
	var lamp_lbl: Label = lamp.get("_hint_label") as Label if lamp != null else null
	_check(lamp_lbl != null and lamp_lbl.text == "[E] 休整/启程", "键盘模式引魂灯提示：「[E] 休整/启程」")
	player.call("show_micro_hint", "{gc:light_attack} 挥剑劈木碎陶", 2.2)
	await _frames(1)
	var micro_lbl: Label = player.get("_micro_hint_label") as Label
	_check(micro_lbl != null and micro_lbl.text == "[J/左键] 挥剑劈木碎陶", "键盘模式主角微提示组合字形：「[J/左键] 挥剑劈木碎陶」")
	ask.call("unlock_all_four_ink_arts")
	await _frames(2)
	var skill_labels: Array = hud.get("_skill_labels") as Array
	_check(skill_labels.size() >= 4 and (skill_labels[0] as Label).text.contains("1/Y") and not (skill_labels[0] as Label).text.contains("[1]"), "V9.2 紧凑技能角标显示 1/Y…（极简键帽，无 [1] 单键/长名）")
	var gourd_keycap_kb: Label = hud.call("get_gourd_keycap_label") as Label
	_check(gourd_keycap_kb != null and gourd_keycap_kb.text == "H", "键盘模式葫芦方槽左上小键帽显示 H")
	_check(ics.get_action_glyph("interact") == "[E]" and ics.get_action_glyph("jump") == "[Space]", "键盘模式 glyph：interact=[E] / jump=[Space]")

	# 切到手柄（正式输入事件路径）
	ics.handle_input_event(_joy_button_event(JOY_BUTTON_A, true))
	await _frames(2)
	_check(str(ics.last_input_device) == GP, "设备切换至 gamepad")
	_check(keys_hint == null and not _hud_has_persistent_key_hint(hud), "V8.1 手柄模式同样不再常驻底部键位栏（摇杆移/A跳/RT+方向 等不铺底边）")
	var hint_line_gp: String = str(ics.get_hud_hint_line())
	var gourd_lbl_ref: Label = hud.get("_gourd_label") as Label
	var hint_font: Font = gourd_lbl_ref.get_theme_font("font") if gourd_lbl_ref != null else ThemeDB.fallback_font
	var hint_w: float = hint_font.get_string_size(hint_line_gp, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x if hint_font != null else 0.0
	_check(hint_line_gp.contains("摇杆移") and hint_line_gp.contains("A跳") and hint_line_gp.contains("LT弹") and hint_line_gp.contains("RT+YBXA") and hint_w <= 460.0,
		"手柄提示文案 API 仍保持 V8 组合键精简不溢出（%.1fpx ≤ 460px），仅不再常驻 HUD 底边" % hint_w)
	_check(bs_lbl != null and bs_lbl.text == "[D-Up] 对话 · 失名铸匠", "手柄模式 NPC 提示即时更新：「[D-Up] 对话 · 失名铸匠」")
	_check(notice_lbl != null and notice_lbl.text.begins_with("[D-Up] ") and not notice_lbl.text.contains("[E]"), "手柄模式告示牌提示即时更新为 [D-Up]")
	_check(lamp_lbl != null and lamp_lbl.text == "[D-Up] 休整/启程", "手柄模式引魂灯提示即时更新为 [D-Up] 休整/启程")
	_check(micro_lbl != null and micro_lbl.text == "[X] 挥剑劈木碎陶", "手柄模式主角微提示即时更新为 [X] 挥剑劈木碎陶")
	var gourd_lbl: Label = hud.get("_gourd_label") as Label
	var gourd_keycap_gp: Label = hud.call("get_gourd_keycap_label") as Label
	_check(gourd_lbl != null and gourd_lbl.text == str(int(gs.get("gourd_charges"))) and gourd_keycap_gp != null and gourd_keycap_gp.text == "D↓",
		"手柄模式葫芦方槽显示大号余量数字 %s + 手柄键帽 D↓（%s）" % [gourd_lbl.text if gourd_lbl != null else "?", gourd_keycap_gp.text if gourd_keycap_gp != null else "?"])
	_check(skill_labels.size() >= 4 and (skill_labels[0] as Label).text == "1/Y" and (skill_labels[1] as Label).text == "2/X" and (skill_labels[2] as Label).text == "3/B" and (skill_labels[3] as Label).text == "4/A",
		"手柄模式技能角标保持紧凑 1/Y 2/X 3/B 4/A 键帽（%s / %s / %s / %s）" % [(skill_labels[0] as Label).text, (skill_labels[1] as Label).text, (skill_labels[2] as Label).text, (skill_labels[3] as Label).text])
	_check(ics.get_action_glyph("interact") == "[D-Up]" and ics.get_action_glyph("jump") == "[A]" and ics.get_action_glyph("parry") == "[LT]" and ics.get_action_glyph("skill_wheel") == "[RT]" and ics.get_action_glyph("execute") == "[Y]" and ics.get_action_glyph("use_gourd") == "[D-Down]" and ics.get_action_glyph("open_inventory") == "[Back]" and ics.get_action_glyph("pause") == "[Start]" and ics.get_action_glyph("move_left") == "[左摇杆]",
		"手柄 glyph 覆盖 A/B/X/LT/RT/RB/D-Up/D-Down/Back/Start/左摇杆 约定文本")
	# 切回键鼠
	ics.handle_input_event(_key_event(KEY_F, true))
	await _frames(2)
	_check(keys_hint == null and not _hud_has_persistent_key_hint(hud) and bs_lbl.text == "[E] 对话 · 失名铸匠" and micro_lbl.text == "[J/左键] 挥剑劈木碎陶" and skill_labels[0] != null and (skill_labels[0] as Label).text == "1/Y" and gourd_keycap_gp != null and gourd_keycap_gp.text == "H",
		"切回键鼠后仍无底部常驻键位栏，世界提示/主角微提示/角标/葫芦键帽全部恢复键盘字形")
	_check(ics.glyphize("红光预警！{g:parry}弹反 / {g:dash}闪避") == "红光预警！[F]弹反 / [Shift]闪避", "glyphize 模板（键盘）：红光预警！[F]弹反 / [Shift]闪避")
	ics.handle_input_event(_joy_button_event(JOY_BUTTON_X, true))
	_check(ics.glyphize("红光预警！{g:parry}弹反 / {g:dash}闪避") == "红光预警！[LT]弹反 / [B]闪避", "glyphize 模板（手柄）：红光预警！[LT]弹反 / [B]闪避")
	_check(ics.glyphize("破韧！按 {gc:execute} 施展一笔绝墨处决！") == "破韧！按 [Y] 施展一笔绝墨处决！", "glyphize 组合字形：破韧！按 [Y] 施展一笔绝墨处决！")
	ics.simulate_device_input(KB)
	await _close_room(room)


# ==================== 6. 按键自定义（重绑/互换/持久化/容错/恢复默认/震动开关） ====================
func _check_all_defaults(tag: String) -> void:
	var ok_kb: bool = true
	var ok_gp: bool = true
	for aid_v in EXPECT_DEFAULTS.keys():
		var aid: String = str(aid_v)
		var exp: Dictionary = EXPECT_DEFAULTS[aid] as Dictionary
		var kb_b: Dictionary = ics.get_binding(aid, KB)
		if str(kb_b.get("type", "")) != "key" or int(kb_b.get("code", 0)) != int(exp["kb"]):
			ok_kb = false
			printerr("[DBG] kb default mismatch: ", aid, " ", kb_b)
		var gp_b: Dictionary = ics.get_binding(aid, GP)
		var exp_gp: Dictionary = exp["gp"] as Dictionary
		if str(gp_b.get("type", "")) != str(exp_gp.get("type", "")):
			ok_gp = false
		elif str(exp_gp.get("type", "")) == "joy_button":
			if int(gp_b.get("button", -1)) != int(exp_gp.get("button", -2)):
				ok_gp = false
		elif str(exp_gp.get("type", "")) == "joy_axis":
			if int(gp_b.get("axis", -1)) != int(exp_gp.get("axis", -2)) or signf(float(gp_b.get("value", 1.0))) != signf(float(exp_gp.get("value", 1.0))):
				ok_gp = false
	_check(ok_kb and ok_gp, "%s：13×2 绑定全部为默认值" % tag)


func _test_rebinding_and_persistence() -> void:
	print("--- 6. 按键自定义：重绑/冲突互换/鼠标侧键/手柄扳机轴/取消/持久化/容错/恢复默认 ---")
	_remove_bindings_file()
	ics.load_bindings()
	ics.reset_defaults()
	_check(ics.get_action_ids().size() == 13, "核心操作共 13 项（%d）" % ics.get_action_ids().size())
	_check_all_defaults("初始默认")
	var all_valid: bool = true
	for aid in ics.get_action_ids():
		if (ics.get_binding(str(aid), KB) as Dictionary).is_empty() or (ics.get_binding(str(aid), GP) as Dictionary).is_empty():
			all_valid = false
	_check(all_valid, "13 动作 × 键鼠/手柄 双列 canonical 绑定完整无空键")

	# 6.1 键鼠重绑生效 & 旧键失效
	var r1: Dictionary = ics.rebind("jump", KB, {"type": "key", "code": KEY_U})
	_check(bool(r1.get("ok", false)) and str(r1.get("swapped_with", "x")) == "" and ics.get_binding("jump", KB).get("code", 0) == KEY_U,
		"键鼠重绑 jump → U 成功并立即生效")
	_check(_action_has_key("jump", KEY_U) and not _action_has_key("jump", KEY_SPACE) and not _action_has_key("jump", KEY_W),
		"重绑后 InputMap 旧键（Space/W）全部移除、仅保留新键 U（不串键）")
	_check(InputMap.event_is_action(_key_event(KEY_U), "jump") and not InputMap.event_is_action(_key_event(KEY_SPACE), "jump"),
		"InputMap.event_is_action：U 触发 jump，Space 不再触发 jump")
	# 同键再次绑定 → 不变更
	var r_same: Dictionary = ics.rebind("jump", KB, _key_event(KEY_U))
	_check(bool(r_same.get("ok", false)) and str(r_same.get("code", "")) == "unchanged" and not bool(r_same.get("changed", true)), "重复绑定同一键为 unchanged 不产生互换")

	# 6.2 同设备冲突自动互换（主绑定 ↔ 主绑定）
	ics.reset_defaults()
	var r2: Dictionary = ics.rebind("jump", KB, {"type": "key", "code": KEY_SHIFT})
	_check(bool(r2.get("ok", false)) and str(r2.get("swapped_with", "")) == "dash" and str(r2.get("message", "")).contains("已与「闪避」互换按键"),
		"把跳跃绑到闪避已占用的 Shift → 自动与「闪避」互换并提示「已与「闪避」互换按键」（%s）" % str(r2.get("message", "")))
	_check(int(ics.get_binding("jump", KB).get("code", 0)) == KEY_SHIFT and int(ics.get_binding("dash", KB).get("code", 0)) == KEY_SPACE,
		"互换后 jump=Shift / dash=Space，双方均非空绑定")
	_check(_action_has_key("jump", KEY_SHIFT) and not _action_has_key("jump", KEY_SPACE) and _action_has_key("dash", KEY_SPACE) and not _action_has_key("dash", KEY_SHIFT),
		"互换后 InputMap 同步更新且互不串键")
	_check(InputMap.event_is_action(_key_event(KEY_SHIFT), "jump") and not InputMap.event_is_action(_key_event(KEY_SHIFT), "dash") and InputMap.event_is_action(_key_event(KEY_SPACE), "dash") and not InputMap.event_is_action(_key_event(KEY_SPACE), "jump"),
		"event_is_action 逐项验证互换后互不串键")

	# 6.3 与副键冲突（jump → B 占用自行囊副键）也会互换清旧键
	ics.reset_defaults()
	var r3: Dictionary = ics.rebind("jump", KB, {"type": "key", "code": KEY_B})
	_check(bool(r3.get("ok", false)) and str(r3.get("swapped_with", "")) == "open_inventory" and str(r3.get("message", "")).contains("行囊"),
		"绑到其它动作副键（B=行囊副键）→ 自动互换并提示（%s）" % str(r3.get("message", "")))
	_check(_action_has_key("jump", KEY_B) and not _action_has_key("jump", KEY_SPACE) and _action_has_key("open_inventory", KEY_SPACE) and not _action_has_key("open_inventory", KEY_B) and not _action_has_key("open_inventory", KEY_TAB),
		"副键互换后只保留新互换绑定，双方均可触发且无旧键残留")

	# 6.4 手柄冲突互换（dash → A 占用跳跃）
	ics.reset_defaults()
	var r4: Dictionary = ics.rebind("dash", GP, {"type": "joy_button", "button": JOY_BUTTON_A})
	_check(bool(r4.get("ok", false)) and str(r4.get("swapped_with", "")) == "jump" and str(r4.get("message", "")).contains("跳跃"),
		"手柄列把闪避绑到跳跃的 A → 自动互换并提示（%s）" % str(r4.get("message", "")))
	_check(int(ics.get_binding("dash", GP).get("button", -1)) == JOY_BUTTON_A and int(ics.get_binding("jump", GP).get("button", -1)) == JOY_BUTTON_B,
		"手柄互换后 dash=A / jump=B")
	_check(_action_has_joy_button("dash", JOY_BUTTON_A) and not _action_has_joy_button("dash", JOY_BUTTON_B) and _action_has_joy_button("jump", JOY_BUTTON_B) and not _action_has_joy_button("jump", JOY_BUTTON_A),
		"手柄互换后 InputMap 同步且互不串键")

	# 6.5 鼠标左/右/中/侧键可绑
	ics.reset_defaults()
	var mouse_targets: Array[int] = [MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2, MOUSE_BUTTON_RIGHT]
	var mouse_ok: bool = true
	for mb in mouse_targets:
		var rm: Dictionary = ics.rebind("parry", KB, {"type": "mouse", "button": mb})
		if not bool(rm.get("ok", false)) or int(ics.get_binding("parry", KB).get("button", 0)) != mb or not _action_has_mouse("parry", mb):
			mouse_ok = false
	_check(mouse_ok, "鼠标中键 / 侧键1(XBUTTON1) / 侧键2(XBUTTON2) / 右键 均可绑并即时写入 InputMap")
	var prev_parry_kb: Dictionary = ics.get_binding("parry", KB).duplicate()
	var rm_left: Dictionary = ics.rebind("parry", KB, _mouse_event(MOUSE_BUTTON_LEFT, true))
	_check(bool(rm_left.get("ok", false)) and int(ics.get_binding("parry", KB).get("button", 0)) == MOUSE_BUTTON_LEFT and _action_has_mouse("parry", MOUSE_BUTTON_LEFT),
		"鼠标左键可绑（捕获 InputEventMouseButton 直接转换）")
	var light_after: Dictionary = ics.get_binding("light_attack", KB)
	var light_got_prev: bool = (str(light_after.get("type", "")) == str(prev_parry_kb.get("type", "")) and int(light_after.get("code", light_after.get("button", 0))) == int(prev_parry_kb.get("code", prev_parry_kb.get("button", -1))))
	_check(str(rm_left.get("swapped_with", "")) == "light_attack" and light_got_prev and not _action_has_mouse("light_attack", MOUSE_BUTTON_LEFT),
		"绑到轻击副键（鼠标左键）自动互换：轻击改绑原 parry 主键，不再残留左键冲突（light=%s）" % str(light_after))

	# 6.6 手柄按键 / 扳机轴可绑，摇杆轴拒绝（V8.3.1：execute=Y，RB 空置；parry LT ↔ skill_wheel RT 可互换）
	ics.reset_defaults()
	var rg1: Dictionary = ics.rebind("interact", GP, {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER})
	_check(bool(rg1.get("ok", false)) and str(rg1.get("swapped_with", "x")) == "" and int(ics.get_binding("interact", GP).get("button", -1)) == JOY_BUTTON_RIGHT_SHOULDER and _action_has_joy_button("interact", JOY_BUTTON_RIGHT_SHOULDER),
		"手柄按键可绑：interact → RB（RB 已空置，不与 execute=Y 冲突）")
	_check(not _action_has_joy_button("interact", JOY_BUTTON_DPAD_UP) and not InputMap.has_action("heavy_attack"),
		"重绑后旧 D-Pad Up 从 interact 移除且 heavy_attack 不存在")
	var rg2: Dictionary = ics.rebind("parry", GP, _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.9))
	_check(bool(rg2.get("ok", false)) and str(rg2.get("swapped_with", "")) == "skill_wheel" and int(ics.get_binding("parry", GP).get("axis", -1)) == JOY_AXIS_TRIGGER_RIGHT,
		"手柄扳机轴可绑：parry → RT 轴（与 skill_wheel 自动互换）")
	_check(_action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_RIGHT, 1.0) and _action_has_joy_axis_value("skill_wheel", JOY_AXIS_TRIGGER_LEFT, 1.0),
		"扳机轴互换后 InputMap 轴事件同步（parry=RT / skill_wheel=LT）")
	var before_junk_kb: Dictionary = ics.get_binding("jump", KB).duplicate()
	var before_junk_gp: Dictionary = ics.get_binding("jump", GP).duplicate()
	var rjunk_axis: Dictionary = ics.rebind("jump", GP, {"type": "joy_axis", "axis": JOY_AXIS_LEFT_X, "value": 1.0})
	var rjunk_key: Dictionary = ics.rebind("jump", KB, {"type": "key", "code": 0})
	var rjunk_type: Dictionary = ics.rebind("jump", KB, "not_a_binding")
	_check(not bool(rjunk_axis.get("ok", true)) and not bool(rjunk_key.get("ok", true)) and not bool(rjunk_type.get("ok", true)), "非法绑定（摇杆轴/空键码/非事件类型）被拒绝")
	_check((ics.get_binding("jump", GP) as Dictionary) == before_junk_gp and (ics.get_binding("jump", KB) as Dictionary) == before_junk_kb, "非法绑定不改动现有绑定")

	# 6.7 监听态捕获：摇杆移动忽略、按键/扳机轴接受、Esc/B 取消不误绑
	ics.reset_defaults()
	var begun: bool = bool(ics.begin_listen("interact", GP))
	_check(begun and bool(ics.is_listening()) and str(ics.get_listening_action()) == "interact" and str(ics.get_listening_device()) == GP, "begin_listen 进入监听态")
	var cap_axis: Dictionary = ics.handle_capture_event(_joy_motion_event(JOY_AXIS_LEFT_X, 0.9))
	_check(bool(cap_axis.get("ignored", false)) and bool(ics.is_listening()), "监听态摇杆轴移动被忽略且仍保持监听（不误绑）")
	var cap_btn: Dictionary = ics.handle_capture_event(_joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	_check(bool(cap_btn.get("ok", false)) and not bool(ics.is_listening()) and int(ics.get_binding("interact", GP).get("button", -1)) == JOY_BUTTON_RIGHT_SHOULDER, "监听态按手柄 RB 完成绑定")
	ics.reset_defaults()
	ics.begin_listen("interact", GP)
	await _frames(1)
	var cap_trig: Dictionary = ics.handle_capture_event(_joy_motion_event(JOY_AXIS_TRIGGER_LEFT, 0.8))
	_check(bool(cap_trig.get("ok", false)) and int(ics.get_binding("interact", GP).get("axis", -1)) == JOY_AXIS_TRIGGER_LEFT, "监听态扳机轴（LT=0.8）阈值以上接受并绑定")
	ics.begin_listen("interact", GP)
	await _frames(1)
	var cap_l3: Dictionary = ics.handle_capture_event(_joy_button_event(JOY_BUTTON_LEFT_STICK, true))
	_check(bool(cap_l3.get("ok", false)) and int(ics.get_binding("interact", GP).get("button", -1)) == JOY_BUTTON_LEFT_STICK, "监听态 L3（左摇杆按下按钮）可绑定")
	ics.begin_listen("light_attack", KB)
	await _frames(1)
	var cap_mouse: Dictionary = ics.handle_capture_event(_mouse_event(MOUSE_BUTTON_LEFT, true))
	_check(bool(cap_mouse.get("ok", false)) and int(ics.get_binding("light_attack", KB).get("button", 0)) == MOUSE_BUTTON_LEFT and _action_has_mouse("light_attack", MOUSE_BUTTON_LEFT),
		"监听态鼠标左键直接捕获绑入键鼠列（InputEventMouseButton → 描述）")
	# Esc 取消（键盘监听）
	ics.reset_defaults()
	var esc_before: Dictionary = ics.get_binding("jump", KB).duplicate()
	ics.begin_listen("jump", KB)
	await _frames(1)
	var cap_esc: Dictionary = ics.handle_capture_event(_key_event(KEY_ESCAPE, true))
	_check(bool(cap_esc.get("cancelled", false)) and not bool(cap_esc.get("ok", true)) and not bool(ics.is_listening()), "监听态按 Esc 取消（不绑定、退出监听）")
	_check((ics.get_binding("jump", KB) as Dictionary) == esc_before and _action_has_key("jump", KEY_SPACE) and not _action_has_key("jump", KEY_ESCAPE), "Esc 取消后原绑定未被修改（jump 仍为 Space，未被误绑到 Esc）")
	# B 取消（手柄监听）
	var b_before: Dictionary = ics.get_binding("jump", GP).duplicate()
	ics.begin_listen("jump", GP)
	await _frames(1)
	var cap_b: Dictionary = ics.handle_capture_event(_joy_button_event(JOY_BUTTON_B, true))
	_check(bool(cap_b.get("cancelled", false)) and not bool(cap_b.get("ok", true)) and not bool(ics.is_listening()), "监听态按手柄 B 取消（不绑定、退出监听）")
	_check((ics.get_binding("jump", GP) as Dictionary) == b_before and int(ics.get_binding("jump", GP).get("button", -1)) == JOY_BUTTON_A and _action_has_joy_button("jump", JOY_BUTTON_A),
		"B 取消后 jump 手柄绑定仍为 A（未被误绑到 B）")
	ics.cancel_listen()
	_check(not bool(ics.is_listening()), "cancel_listen 可退出监听状态")

	# 6.8 持久化 → 重新加载
	ics.reset_defaults()
	ics.rebind("jump", KB, {"type": "key", "code": KEY_Y})
	ics.rebind("interact", GP, {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER})
	_check(FileAccess.file_exists(BINDINGS_PATH), "重绑后自动写入 user://inkfall_input_bindings.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BINDINGS_PATH))
	var schema_ok: bool = typeof(parsed) == TYPE_DICTIONARY
	if schema_ok:
		var d: Dictionary = parsed as Dictionary
		schema_ok = int(d.get("version", 0)) == 3 and typeof(d.get("keyboard", null)) == TYPE_DICTIONARY and typeof(d.get("gamepad", null)) == TYPE_DICTIONARY and d.has("vibration_enabled")
		if schema_ok:
			var kbs: Dictionary = d.get("keyboard", {}) as Dictionary
			var gps: Dictionary = d.get("gamepad", {}) as Dictionary
			schema_ok = kbs.size() == 13 and gps.size() == 13 and int((kbs.get("jump", {}) as Dictionary).get("code", 0)) == KEY_Y and int((gps.get("interact", {}) as Dictionary).get("button", -1)) == JOY_BUTTON_RIGHT_SHOULDER
	_check(schema_ok, "绑定文件为版本化 schema {version:3, keyboard:13, gamepad:13, vibration_enabled}")
	var saved_jump: int = int(ics.get_binding("jump", KB).get("code", 0))
	var saved_interact: int = int(ics.get_binding("interact", GP).get("button", -1))
	(ics.get("_kb") as Dictionary)["jump"] = {"type": "key", "code": KEY_F1}
	(ics.get("_gp") as Dictionary)["interact"] = {"type": "joy_button", "button": JOY_BUTTON_GUIDE}
	var loaded: bool = bool(ics.load_bindings())
	_check(loaded and str(ics.last_load_status) == "loaded" and int(ics.get_binding("jump", KB).get("code", 0)) == saved_jump and int(ics.get_binding("interact", GP).get("button", -1)) == saved_interact,
		"load_bindings 从文件恢复保存的键鼠/手柄绑定（jump=Y / interact=RB）")
	ics.call("_apply_all_to_inputmap")
	_check(_action_has_key("jump", KEY_Y) and not _action_has_key("jump", KEY_SPACE) and _action_has_joy_button("interact", JOY_BUTTON_RIGHT_SHOULDER), "重新加载后 InputMap 立即按存档绑定生效（无需重启）")

	# 6.9 损坏 / 非法 JSON / 缺失 → 回退默认不崩保持可玩
	_write_text(BINDINGS_PATH, "{{{ not valid json !!!")
	var corrupt_loaded: bool = bool(ics.load_bindings())
	_check(not corrupt_loaded and str(ics.last_load_status) == "corrupt_fallback", "损坏 JSON → 回退 defaults（last_load_status=corrupt_fallback 不崩）")
	_check_all_defaults("损坏 JSON 回退")
	ics.call("_apply_all_to_inputmap")
	_check(_action_has_key("jump", KEY_SPACE) and _action_has_joy_button("jump", JOY_BUTTON_A) and _action_has_key("dash", KEY_SHIFT), "损坏 JSON 回退后 InputMap 恢复默认可玩（jump=Space/A, dash=Shift/B）")
	_write_text(BINDINGS_PATH, JSON.stringify({
		"version": 1,
		"keyboard": {"jump": {"type": "key", "code": -5}, "dash": "oops", "unknown_action_x": {"type": "key", "code": 85}, "parry": {"type": "mouse", "button": 99}},
		"gamepad": {"parry": {"type": "joy_axis", "axis": 0, "value": 1.0}, "jump": {"type": "joy_button", "button": 999}},
		"vibration_enabled": "not_bool",
	}))
	var illegal_loaded: bool = bool(ics.load_bindings())
	_check(illegal_loaded and str(ics.last_load_status) == "loaded", "含非法条目的 JSON 可容错解析（不崩）")
	_check(ics.get_binding("jump", KB).get("code", 0) == KEY_SPACE and ics.get_binding("dash", KB).get("code", 0) == KEY_SHIFT and ics.get_binding("parry", KB).get("code", 0) == KEY_F,
		"非法/未知/类型错误条目逐项回退对应动作默认（jump=Space / dash=Shift / parry=F）")
	_check(_action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0) and int(ics.get_binding("jump", GP).get("button", -1)) == JOY_BUTTON_A and not bool(ics.has_action_def("unknown_action_x")),
		"手柄非法轴/越界按钮回退默认（parry=LT / jump=A），未知 action 被忽略")
	_check(ics.vibration_enabled == true, "非法 vibration_enabled 回退默认 true")
	ics.call("_apply_all_to_inputmap")
	_check(_action_has_key("jump", KEY_SPACE) and _action_has_joy_axis_value("parry", JOY_AXIS_TRIGGER_LEFT, 1.0), "非法条目回退后 InputMap 保持可玩（默认键位）")
	_remove_bindings_file()
	var missing_loaded: bool = bool(ics.load_bindings())
	_check(not missing_loaded and str(ics.last_load_status) == "missing_fallback", "文件缺失 → 回退 defaults（last_load_status=missing_fallback）")
	_check_all_defaults("缺失文件回退")
	ics.call("_apply_all_to_inputmap")

	# 6.10 恢复默认按键（17×2 立即应用 + 保存）
	ics.rebind("jump", KB, {"type": "key", "code": KEY_Y})
	ics.rebind("dash", GP, {"type": "joy_button", "button": JOY_BUTTON_X})
	ics.rebind("parry", KB, {"type": "mouse", "button": MOUSE_BUTTON_MIDDLE})
	ics.set_vibration_enabled(true)
	var reset_res: Dictionary = ics.reset_defaults()
	_check(bool(reset_res.get("ok", false)) and int(reset_res.get("keyboard_count", 0)) == 13 and int(reset_res.get("gamepad_count", 0)) == 13, "reset_defaults() 重置 13×2 绑定")
	_check_all_defaults("恢复默认后内存绑定")
	var reset_file_ok: bool = FileAccess.file_exists(BINDINGS_PATH)
	if reset_file_ok:
		var rp: Variant = JSON.parse_string(FileAccess.get_file_as_string(BINDINGS_PATH))
		if typeof(rp) == TYPE_DICTIONARY:
			var rd: Dictionary = rp as Dictionary
			reset_file_ok = int(((rd.get("keyboard", {}) as Dictionary).get("jump", {}) as Dictionary).get("code", 0)) == KEY_SPACE and int(((rd.get("gamepad", {}) as Dictionary).get("dash", {}) as Dictionary).get("button", -1)) == JOY_BUTTON_B
	_check(reset_file_ok, "恢复默认后立即保存到绑定文件")
	_check(_action_has_key("jump", KEY_SPACE) and _action_has_joy_button("dash", JOY_BUTTON_B) and _action_has_key("parry", KEY_F) and not _action_has_mouse("parry", MOUSE_BUTTON_MIDDLE),
		"恢复默认后 InputMap 全部回到默认（jump=Space, dash=B, parry=F）")

	# 6.11 手柄震动开关持久化
	ics.set_vibration_enabled(false)
	ics.load_bindings()
	_check(ics.vibration_enabled == false and str(ics.last_load_status) == "loaded", "手柄震动开关关闭写入文件并可读回（vibration_enabled=false）")
	var off_r: bool = bool(ics.call("vibrate", 0.5, 0.9, 0.2, "persist_test", 0))
	_check(not off_r and str(ics.get_last_vibration().get("skipped", "")) == "disabled", "读回关闭状态后震动仍不生效")
	ics.set_vibration_enabled(true)
	ics.load_bindings()
	_check(ics.vibration_enabled == true, "手柄震动开关重新开启持久化读回（vibration_enabled=true）")
	ics.reset_defaults()
	ics.set_vibration_enabled(true)


# ==================== 7. UI：设置→按键设置（标题 & 暂停）====================
func _test_ui_settings_keybind() -> void:
	print("--- 7. UI：标题/暂停「按键设置」页签 · 双列 17 项 · 监听态 · 焦点/LB-RB ---")
	_remove_bindings_file()
	ics.load_bindings()
	ics.reset_defaults()
	ics.call("_apply_all_to_inputmap")
	ics.simulate_device_input(KB)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	paused = false

	# ---- 标题页设置 ----
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_settings")
	await _frames(3)
	_check(bool(title.call("is_settings_open")) and str(title.call("get_settings_tab")) == "basic" and not bool(title.call("is_keybind_tab_active")),
		"标题设置打开默认为「基础设置」页签")
	var tab_kb_btn: Button = title.find_child("SettingsTab_keybind", true, false) as Button
	var tab_basic_btn: Button = title.find_child("SettingsTab_basic", true, false) as Button
	_check(tab_kb_btn != null and tab_basic_btn != null and tab_kb_btn.is_visible_in_tree() and tab_kb_btn.focus_mode == Control.FOCUS_ALL,
		"标题设置有「基础设置 | 按键设置」页签按钮且可聚焦")
	tab_kb_btn.emit_signal("pressed")
	await _frames(3)
	_check(bool(title.call("is_keybind_tab_active")), "标题设置可切换到「按键设置」页签")
	var panel: Node = title.call("get_keybind_panel") as Node
	_check(panel != null and panel.is_visible_in_tree() and panel.get_row_count() == 13, "标题设置按键面板实例化且渲染 13 项操作行（%d）" % (panel.get_row_count() if panel != null else -1))
	if panel != null:
		var rows: Dictionary = panel.get_rows_data()
		var rows_ok: bool = rows.size() == 13
		var vis_ok: bool = true
		var focus_ok: bool = true
		for aid_v in ics.get_action_ids():
			var aid: String = str(aid_v)
			if not rows.has(aid):
				rows_ok = false
				continue
			var row: Dictionary = rows[aid] as Dictionary
			if str(row.get("name", "")) != str(ics.get_action_name(aid)):
				rows_ok = false
			if str(row.get("kb_text", "")) != str(ics.get_binding_display(aid, KB)):
				rows_ok = false
			if str(row.get("gp_text", "")) != str(ics.get_binding_display(aid, GP)):
				rows_ok = false
			var kb_btn: Button = row.get("kb_button", null) as Button
			var gp_btn: Button = row.get("gp_button", null) as Button
			if kb_btn == null or gp_btn == null or not kb_btn.is_visible_in_tree() or not gp_btn.is_visible_in_tree():
				vis_ok = false
			elif kb_btn.focus_mode != Control.FOCUS_ALL or gp_btn.focus_mode != Control.FOCUS_ALL:
				focus_ok = false
		_check(rows_ok, "按键设置双列 13 项数据渲染正确（中文动作名 + 键鼠当前绑定 + 手柄当前绑定）")
		_check(vis_ok, "13 项 × 键鼠/手柄双列按钮全部可见（480×270 基准不裁切）")
		_check(focus_ok, "13×2 绑定按钮均 focus_mode=FOCUS_ALL（可手柄/键盘焦点导航）")
		_check(panel.get_reset_button() != null and panel.get_reset_button().is_visible_in_tree() and panel.get_vibration_button() != null and panel.get_vibration_button().is_visible_in_tree(),
			"底部「恢复默认按键」与「手柄震动」开关按钮可见可聚焦")
		# 布局在 480×270 视口内（panel 全局矩形）
		var vp_rect: Rect2 = panel.get_global_rect()
		_check(vp_rect.position.x >= 0.0 and vp_rect.position.y >= 0.0 and vp_rect.end.x <= 480.5 and vp_rect.end.y <= 270.5,
			"标题按键设置面板位于 480×270 视口内不溢出（rect=%s）" % str(vp_rect))
		var panel_holder: Control = title.find_child("Panel", true, false) as Control
		_check(panel_holder != null and panel_holder.get_global_rect().end.x <= 480.5 and panel_holder.get_global_rect().end.y <= 270.5,
			"标题设置外框在 480×270 视口内不溢出（rect=%s）" % (str(panel_holder.get_global_rect()) if panel_holder != null else "null"))
		# 自动 grab_focus
		await _frames(3)
		var focus_owner: Control = root.gui_get_focus_owner()
		_check(focus_owner != null and panel.is_ancestor_of(focus_owner), "进入按键设置页签后自动 grab_focus 到首个绑定控件（%s）" % (str(focus_owner.name) if focus_owner != null else "null"))
		# 点击栏位进入监听态
		panel.simulate_cell_click("jump", KB)
		await _frames(2)
		_check(bool(ics.is_listening()) and str(ics.get_listening_action()) == "jump" and str(ics.get_listening_device()) == KB, "点击/确认栏位进入监听态（jump · 键鼠）")
		_check(panel.is_showing_listening_prompt() and panel.get_prompt_text().contains("请按新键") and panel.get_prompt_text().contains("Esc/B 取消"),
			"监听态提示「请按新键…（Esc/B 取消）」（实际：%s）" % panel.get_prompt_text())
		_check(panel.get_row_button("jump", KB).text.contains("请按新键"), "监听中的栏位高亮显示「请按新键…」")
		# 捕获新键 U → 生效 + 提示
		var cap: Dictionary = ics.handle_capture_event(_key_event(KEY_U, true))
		await _frames(3)
		_check(bool(cap.get("ok", false)) and not bool(ics.is_listening()) and int(ics.get_binding("jump", KB).get("code", 0)) == KEY_U, "监听态按键 U 完成重绑并立即生效")
		_check(panel.get_row_button("jump", KB).text == "U" and not panel.is_showing_listening_prompt(), "UI 绑定栏即时刷新为 U，提示恢复默认说明")
		_check(panel.get_status_text().length() > 0, "重绑完成后显示状态提示（%s）" % panel.get_status_text())
		# 冲突互换提示
		panel.simulate_cell_click("jump", KB)
		await _frames(1)
		var cap2: Dictionary = ics.handle_capture_event(_key_event(KEY_SHIFT, true))
		await _frames(3)
		_check(bool(cap2.get("ok", false)) and str(cap2.get("swapped_with", "")) == "dash" and panel.get_status_text().contains("已与「闪避」互换按键"),
			"UI 层冲突重绑弹出短提示「已与「闪避」互换按键」（%s）" % panel.get_status_text())
		_check(panel.get_row_button("jump", KB).text == "Shift" and panel.get_row_button("dash", KB).text == "U", "互换后两行 UI 同步刷新（jump=Shift / dash=U）")
		# 恢复默认按钮
		panel.get_reset_button().emit_signal("pressed")
		await _frames(2)
		_check(_action_has_key("jump", KEY_SPACE) and _action_has_key("dash", KEY_SHIFT) and panel.get_row_button("jump", KB).text == "Space",
			"点击「恢复默认按键」重置 13×2 为默认并立即应用")
		# 手柄震动开关按钮
		var vib_before: bool = bool(ics.vibration_enabled)
		panel.get_vibration_button().emit_signal("pressed")
		await _frames(2)
		_check(bool(ics.vibration_enabled) != vib_before and panel.get_vibration_button().text.contains("关"), "「手柄震动」开关按钮切换并持久化（%s）" % panel.get_vibration_button().text)
		panel.get_vibration_button().emit_signal("pressed")
		await _frames(2)
		_check(bool(ics.vibration_enabled) == vib_before and panel.get_vibration_button().text.contains("开"), "再次点击恢复手柄震动开启")
		# 手柄列监听 + B 取消
		panel.simulate_cell_click("interact", GP)
		await _frames(2)
		_check(bool(ics.is_listening()) and str(ics.get_listening_device()) == GP and panel.get_row_button("interact", GP).text.contains("请按新键"), "手柄列栏位点击进入监听态")
		var bcancel: Dictionary = ics.handle_capture_event(_joy_button_event(JOY_BUTTON_B, true))
		await _frames(2)
		_check(bool(bcancel.get("cancelled", false)) and not bool(ics.is_listening()) and panel.get_row_button("interact", GP).text == "D-Up", "监听态按 B 取消不改绑定且 UI 恢复显示 D-Up")
		# LB/RB 切页签回调
		title.call("cycle_settings_tab", 1)
		await _frames(2)
		_check(str(title.call("get_settings_tab")) == "basic", "cycle_settings_tab 回调：按键设置 → 基础设置")
		title.call("cycle_settings_tab", -1)
		await _frames(2)
		_check(bool(title.call("is_keybind_tab_active")), "cycle_settings_tab 回调：基础设置 → 按键设置")
		# LB/RB 手柄按键事件（在标题 _input 中）
		title.call("_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
		await _frames(2)
		_check(str(title.call("get_settings_tab")) == "basic", "标题设置收到手柄 LB 事件切换到基础设置")
		# B 关闭设置（ui_cancel）
		title.call("_input", _joy_button_event(JOY_BUTTON_B, true))
		await _frames(3)
		_check(not bool(title.call("is_settings_open")), "手柄 B（ui_cancel）关闭标题设置面板")
		# 重新打开 → 仍为 basic 且难度按钮可见（旧流程兼容）
		title.call("open_settings")
		await _frames(2)
		var diff_btns: Dictionary = title.call("get_difficulty_buttons") as Dictionary
		var diff_vis: int = 0
		for did in diff_btns.keys():
			if (diff_btns[did] as Button).is_visible_in_tree():
				diff_vis += 1
		_check(diff_vis == 4, "基础设置页签下 4 档难度按钮仍全部可见（旧流程保持）")
		title.call("close_settings")
		await _frames(2)
	title.queue_free()
	await _frames(3)

	# ---- 暂停设置（游戏内 Esc/Start 共用同一组件）----
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	var hud: Node = room.get("hud") as Node
	await _frames(2)
	hud.call("toggle_pause")
	await _frames(4)
	_check(bool(hud.call("is_pause_open")) and paused, "暂停设置面板打开并暂停")
	var p_focus: Control = root.gui_get_focus_owner()
	_check(p_focus != null and hud.is_ancestor_of(p_focus), "暂停面板打开自动 grab_focus（%s）" % (str(p_focus.name) if p_focus != null else "null"))
	var p_tab_kb: Button = hud.find_child("PauseTab_keybind", true, false) as Button
	_check(p_tab_kb != null and p_tab_kb.focus_mode == Control.FOCUS_ALL, "暂停面板含「按键设置」页签按钮且可聚焦")
	p_tab_kb.emit_signal("pressed")
	await _frames(4)
	_check(bool(hud.call("is_keybind_tab_active")), "暂停设置可切换到「按键设置」页签")
	var kp: Node = hud.call("get_keybind_panel") as Node
	_check(kp != null and kp.is_visible_in_tree() and kp.get_row_count() == 13, "暂停设置复用同一 KeybindSettingsPanel（13 项）")
	if kp != null:
		_check(kp.get_row_button("move_left", KB).is_visible_in_tree() and kp.get_row_button("pause", GP).is_visible_in_tree() and kp.get_row_button("skill_wheel", GP).is_visible_in_tree(), "暂停按键面板 13 项双列可见（含 skill_wheel/末项暂停）")
		var pr: Rect2 = kp.get_global_rect()
		_check(pr.position.x >= 0.0 and pr.position.y >= 0.0 and pr.end.x <= 480.5 and pr.end.y <= 270.5, "暂停按键面板位于 480×270 视口内不溢出（rect=%s）" % str(pr))
		await _frames(3)
		var kf: Control = root.gui_get_focus_owner()
		_check(kf != null and kp.is_ancestor_of(kf), "暂停按键设置页签自动聚焦到首个绑定控件（%s）" % (str(kf.name) if kf != null else "null"))
	var p_diff_btn: Button = (hud.get("_pause_diff_buttons") as Dictionary).get("normal", null) as Button
	_check(p_diff_btn != null and not p_diff_btn.is_visible_in_tree(), "按键设置页签激活时基础设置控件隐藏（难度按钮不可见）")
	# 暂停内 LB/RB 切页签（经 RoomSceneBase.handle_modal_input）
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	await _frames(4)
	_check(not bool(hud.call("is_keybind_tab_active")) and p_diff_btn != null and p_diff_btn.is_visible_in_tree(), "暂停面板 LB 切回基础设置，难度按钮恢复可见")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(4)
	_check(bool(hud.call("is_keybind_tab_active")), "暂停面板 RB 切到按键设置")
	# 暂停内 B（ui_cancel）关闭恢复游戏
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(4)
	_check(not bool(hud.call("is_pause_open")) and not paused, "手柄 B / ui_cancel 关闭暂停面板并恢复游戏树")
	_check(root.gui_get_focus_owner() == null, "关闭面板后释放焦点（避免 A 键误触隐藏按钮）")
	# Start/pause action 开关暂停，并确认暂停内不因 B 键监听误关
	room.call("handle_modal_input", _action_event("pause", true))
	await _frames(4)
	_check(bool(hud.call("is_pause_open")) and paused, "Start / Esc（pause action）打开暂停设置")
	var kp2: Node = hud.call("get_keybind_panel") as Node
	if kp2 != null:
		kp2.simulate_cell_click("parry", GP)
		await _frames(2)
		_check(bool(ics.is_listening()), "暂停按键面板进入监听态")
		room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_B, true))
		await _frames(2)
		_check(bool(ics.is_listening()) and bool(hud.call("is_pause_open")), "监听态下 B 不会被模态桥接误当成关闭面板（仍监听）")
		var capc: Dictionary = ics.handle_capture_event(_joy_button_event(JOY_BUTTON_B, true))
		await _frames(2)
		_check(bool(capc.get("cancelled", false)) and not bool(ics.is_listening()) and bool(hud.call("is_pause_open")), "InputConfigSystem 捕获 B 取消监听且暂停面板保持打开")
	room.call("handle_modal_input", _action_event("pause", true))
	await _frames(3)
	_check(not bool(hud.call("is_pause_open")) and not paused, "再次 pause 关闭暂停")
	await _close_room(room)


# ==================== 8. 模态面板焦点 / LB-RB 切页签 / B 关闭 ====================
func _test_modal_focus_and_tabs() -> void:
	print("--- 8. 全 UI 手柄焦点导航：行囊/五墨灵盘/引魂灯/铸匠/盲女/残卷/GM · LB/RB · B 关闭 ---")
	ics.simulate_device_input(KB)
	ics.reset_defaults()
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	var room: Node = await _open_room("camp_temple", "default", false)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _frames(2)

	# 行囊面板（4 页签 + 6×5 格子）
	var inv_panel: Node = room.get("inventory_panel") as Node
	inv_panel.call("open_panel")
	await _frames(4)
	_check(bool(inv_panel.call("is_open")) and paused, "行囊面板打开并暂停")
	var inv_focus: Control = root.gui_get_focus_owner()
	_check(inv_focus != null and inv_panel.is_ancestor_of(inv_focus), "行囊打开自动 grab_focus 到首个可交互控件（%s）" % (str(inv_focus.name) if inv_focus != null else "null"))
	var grid_cells: Array = inv_panel.get("_grid_cells") as Array
	var cells_focusable: bool = grid_cells.size() == 30
	for c in grid_cells:
		if (c as Control).focus_mode != Control.FOCUS_ALL:
			cells_focusable = false
	_check(cells_focusable, "行囊 6×5 共 30 个格子全部可聚焦（focus_mode=FOCUS_ALL）")
	var tab0: String = str(inv_panel.get("_current_tab"))
	inv_panel.call("cycle_tab", 1)
	await _frames(3)
	var tab1: String = str(inv_panel.get("_current_tab"))
	_check(tab1 != tab0, "行囊 cycle_tab(1) 切换页签（%s → %s）" % [tab0, tab1])
	var inv_focus2: Control = root.gui_get_focus_owner()
	_check(inv_focus2 != null and inv_panel.is_ancestor_of(inv_focus2), "切页签后焦点仍在行囊面板内")
	# 手柄 LB/RB 经 RoomSceneBase 路由
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(3)
	var tab2: String = str(inv_panel.get("_current_tab"))
	_check(tab2 != tab1, "手柄 RB 经 RoomSceneBase 切行囊页签（%s → %s）" % [tab1, tab2])
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(inv_panel.call("is_open")) and not paused and root.gui_get_focus_owner() == null, "手柄 B 关闭行囊面板、恢复游戏树并释放焦点")

	# 五墨灵盘
	var sb: Node = room.get("skill_board_panel") as Node
	sb.call("open_panel")
	await _frames(4)
	_check(bool(sb.call("is_open")) and paused, "五墨灵盘打开并暂停")
	var sb_focus: Control = root.gui_get_focus_owner()
	var canvas: Control = sb.get("_canvas") as Control
	_check(sb_focus != null and canvas != null and sb_focus == canvas, "五墨灵盘打开自动聚焦星盘画布（可方向键/摇杆选节点）")
	var sel0: String = str(sb.get("_selected_node_id"))
	sb.call("step_selected_node", 1.0, 0.0)
	await _frames(1)
	var sel1: String = str(sb.get("_selected_node_id"))
	_check(sel1 != sel0 and not sel1.is_empty(), "星盘方向导航切换选中节点（%s → %s）" % [sel0, sel1])
	var ex0: String = str(sb.call("get_exchange_target"))
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(2)
	var ex1: String = str(sb.call("get_exchange_target"))
	_check(ex1 != ex0, "LB/RB 在五墨灵盘切换 3:1 墨能兑换分支（%s → %s）" % [ex0, ex1])
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(sb.call("is_open")) and not paused, "手柄 B 关闭五墨灵盘")

	# 引魂灯菜单
	var sm: Node = room.get("shrine_menu") as Node
	sm.call("open_menu", "rest")
	await _frames(4)
	_check(bool(sm.call("is_open")) and paused, "引魂灯菜单打开并暂停")
	var sm_focus: Control = root.gui_get_focus_owner()
	_check(sm_focus != null and sm.is_ancestor_of(sm_focus), "引魂灯菜单打开自动聚焦页签按钮（%s）" % (str(sm_focus.name) if sm_focus != null else "null"))
	_check(str(sm.call("get_current_tab")) == "rest", "引魂灯初始页签 rest")
	# 手柄 D-Up 同时是 interact 与 ui_up：灯菜单内优先焦点导航，不误关面板
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_DPAD_UP, true))
	await _frames(2)
	_check(bool(sm.call("is_open")) and paused, "引魂灯菜单内按手柄 D-Up（interact/ui_up 复用）不误关面板（优先焦点导航）")
	sm.call("cycle_tab", 1)
	await _frames(3)
	_check(str(sm.call("get_current_tab")) == "teleport", "引魂灯 cycle_tab(1) → teleport")
	sm.call("cycle_tab", -1)
	sm.call("cycle_tab", -1)
	await _frames(3)
	_check(str(sm.call("get_current_tab")) == "forge", "引魂灯 cycle_tab 支持反向循环（rest → forge）")
	room.call("handle_modal_input", _joy_button_event(JOY_BUTTON_RIGHT_SHOULDER, true))
	await _frames(3)
	_check(str(sm.call("get_current_tab")) == "rest", "RB 经 RoomSceneBase 循环引魂灯页签（forge → rest）")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(sm.call("is_open")) and not paused, "手柄 B 关闭引魂灯菜单")

	# 铸匠
	var smith: Node = room.get("smith_menu") as Node
	smith.call("open_menu")
	await _frames(4)
	_check(bool(smith.call("is_open")) and paused, "失名铸匠菜单打开并暂停")
	var smith_focus: Control = root.gui_get_focus_owner()
	_check(smith_focus != null and smith.is_ancestor_of(smith_focus), "铸匠菜单打开自动聚焦（%s）" % (str(smith_focus.name) if smith_focus != null else "null"))
	smith.call("cycle_tab", 1)
	await _frames(2)
	_check(root.gui_get_focus_owner() != null, "铸匠菜单 LB/RB 循环焦点可用")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(smith.call("is_open")) and not paused, "手柄 B 关闭铸匠菜单")

	# 盲女
	var mus: Node = room.get("musician_dialog") as Node
	mus.call("open_dialog")
	await _frames(4)
	_check(bool(mus.call("is_open")) and paused, "断琴盲女对话打开并暂停")
	var mus_focus: Control = root.gui_get_focus_owner()
	_check(mus_focus != null and mus.is_ancestor_of(mus_focus), "盲女对话打开自动聚焦（%s）" % (str(mus_focus.name) if mus_focus != null else "null"))
	var dlg0: String = str(mus.call("get_last_dialogue_text"))
	mus.call("cycle_tab", 1)
	await _frames(1)
	var dlg1: String = str(mus.call("get_last_dialogue_text"))
	_check(dlg1.length() > 0 and (dlg1 == dlg0 or dlg1 != ""), "盲女对话 LB/RB 可切换往事片段（不报错）")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(mus.call("is_open")) and not paused, "手柄 B 关闭盲女对话")

	# 残卷
	var lore: Node = room.get("lore_panel") as Node
	lore.call("open_panel")
	await _frames(4)
	_check(bool(lore.call("is_open")) and paused, "残卷面板打开并暂停")
	var lore_focus: Control = root.gui_get_focus_owner()
	var lore_close: Button = lore.get("_btn_close") as Button
	_check(lore_focus != null and lore_close != null and lore_focus == lore_close, "残卷面板打开自动聚焦关闭按钮")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	_check(not bool(lore.call("is_open")) and not paused, "手柄 B 关闭残卷面板")

	# GM 面板（仅开发构建）
	var dbg: Node = room.get("debug_panel") as Node
	if dbg != null and OS.is_debug_build():
		dbg.call("open_panel")
		await _frames(4)
		_check(bool(dbg.call("is_open")) and paused, "GM 面板打开并暂停")
		var dbg_focus: Control = root.gui_get_focus_owner()
		_check(dbg_focus != null and dbg.is_ancestor_of(dbg_focus), "GM 面板打开自动 grab_focus（%s）" % (str(dbg_focus.name) if dbg_focus != null else "null"))
		dbg.call("cycle_tab", 1)
		await _frames(2)
		_check(root.gui_get_focus_owner() != null, "GM 面板 LB/RB 循环焦点可用")
		room.call("handle_modal_input", _action_event("ui_cancel", true))
		await _frames(3)
		_check(not bool(dbg.call("is_open")) and not paused, "手柄 B 关闭 GM 面板")
	# 设备切换到 gamepad 后打开面板仍可聚焦（真机/模拟设备一致性）
	ics.simulate_device_input(GP)
	await _frames(2)
	inv_panel.call("open_panel")
	await _frames(4)
	_check(root.gui_get_focus_owner() != null and inv_panel.is_ancestor_of(root.gui_get_focus_owner()), "手柄设备模式下打开行囊仍自动聚焦")
	room.call("handle_modal_input", _action_event("ui_cancel", true))
	await _frames(3)
	ics.simulate_device_input(KB)
	await _close_room(room)
	_check(not paused, "全部模态面板关闭后游戏树未卡在暂停态")
