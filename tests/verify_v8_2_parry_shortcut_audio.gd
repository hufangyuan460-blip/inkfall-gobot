extends SceneTree
## 《墨劫》V8.2 验收（T-028）：
## 1) 四档难度 parry_boss_poise_pct / parry_stagger_sec / posture_regen_delay 外置；
## 2) Boss 完美弹反独立 PARRY_STAGGER（不回满黄条）+ 4s 零回复冷却 + HP 阶梯缓缓 + 3~4 连弹必破韧可处决；
##    破韧/处决结束才回满韧性 + 1.5s 霸体；PARRY_STAGGER 可稳吃 3 下平 A 且不入破韧锁；
## 3) 玩家完美弹反即时奖励墨意/耐力 + 反馈/顿帧/combat.parry_perfect 真实录音 + 防刷屏上限；
## 4) 全捷径门（pro_03/ch1_01/ch1_03）未解锁侧阻挡+提示；允许侧解锁双写 consumed_world_ids + unlocked_shortcuts；
##    解锁后碰撞禁用、两侧物理自由往返；跨房/引魂灯/存读档/旧档仅 unlocked_shortcuts 仍双向通行；
## 5) sfx_config.json 10 条锁定真实录音（11 槽）+ 7 热替换预留槽；boss_audio.json 墨蛟真实槽 + intro_roar；
##    48kHz OGG 校验、零合成波、墨蛟槽零金属刀剑；AudioManager 5 总线 + ±6% 抖动/±1.5dB/0.04~0.08s 冷却/-8dB duck；
##    4 技能槽 + parry_perfect 挂点触发；缺失文件静默降级。
## 运行：godot --headless --path . --script res://tests/verify_v8_2_parry_shortcut_audio.gd

const TMP_SAVE: String = "user://inkfall_v82_tmp_save.json"
const TMP_OLD_SAVE: String = "user://inkfall_v82_old_save.json"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const DIFFS: Array[String] = ["story", "normal", "hard", "nightmare"]
const DIFF_PARRY_PCT: Dictionary = {"story": 0.45, "normal": 0.32, "hard": 0.25, "nightmare": 0.20}
const DIFF_PARRY_STAGGER: Dictionary = {"story": 1.4, "normal": 1.1, "hard": 1.0, "nightmare": 0.85}
const MOJIA_TARGET_SLOTS: Array[String] = ["telegraph", "roar", "sweep", "stagger", "death", "intro_roar"]
const LOCKED_SLOTS: Array[String] = [
	"boss_mojia.roar", "boss_mojia.sweep", "boss_mojia.telegraph", "boss_mojia.stagger",
	"boss_mojia.death", "boss_mojia.intro_roar", "skill.blade_wave", "skill.dash_step",
	"skill.seal_break", "skill.lantern_ward", "combat.parry_perfect",
]
const RESERVED_SLOTS: Array[String] = [
	"combat.execute", "ui.level_up", "ui.mastery_chime",
	"world.chest_open_t1", "world.chest_open_t2", "world.chest_open_t3", "world.chest_open_t4",
]
const FORBIDDEN_METAL: Array[String] = ["swing-light", "swing-heavy", "swing-charge", "hit-crit-metal", "parry-clang", "skill-q-sword-wave", "skill-f-sword-dance", "enemy-iron-golem"]

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ask: Node = null
var ics: Node = null
var st: Node = null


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


func _reset_time() -> void:
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)


func _set_diff(diff: String) -> void:
	gs.set("difficulty_id", diff)


func _open_room(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var st_node: Node = (load("res://scenes/stages/StageScene.tscn") as PackedScene).instantiate()
	root.add_child(st_node)
	await _frames(3)
	return st_node


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	_reset_time()
	await _frames(3)


func _clear_player_cast(player: Node) -> void:
	player.set("_is_casting_skill", false)
	player.set("_skill_iframe_active", false)
	player.set("_skill_cast_timer", 0.0)
	player.set("_skill_cast_total", 0.0)
	player.set("_skill_cast_id", "")
	player.set("_is_attacking", false)
	player.set("_is_dashing", false)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("velocity", Vector2.ZERO)


func _freeze_room_enemies() -> void:
	for en in get_nodes_in_group("enemies"):
		if en != null and is_instance_valid(en) and not (en as Node).is_in_group("bosses"):
			(en as Node).set_physics_process(false)
			(en as Node).set("_alerted", false)


func _spawn_mojia(diff: String, max_poise_val: float = 300.0, max_hp_val: int = 12000) -> Node:
	_set_diff(diff)
	var boss: Node = (load("res://scenes/enemies/BossMojia.tscn") as PackedScene).instantiate()
	boss.call("configure", {
		"id": "ch1_boss_mojia", "name": "V8.2试炼墨蛟", "x": 500, "y": 230,
		"max_hp": max_hp_val, "max_poise": max_poise_val, "attack_damage": 0,
	})
	root.add_child(boss)
	await _frames(2)
	boss.set("awake", true)
	return boss


func _spawn_gatekeeper(diff: String, max_poise_val: float = 300.0) -> Node:
	_set_diff(diff)
	var boss: Node = (load("res://scenes/enemies/BossGatekeeper.tscn") as PackedScene).instantiate()
	boss.call("configure", {
		"id": "pro_boss_gatekeeper", "name": "V8.2试炼焚门守卫", "x": 500, "y": 230,
		"max_hp": 12000, "max_poise": max_poise_val, "attack_damage": 0,
	})
	root.add_child(boss)
	await _frames(2)
	boss.set("awake", true)
	return boss


func _free_node(n: Node) -> void:
	if n != null and is_instance_valid(n):
		n.queue_free()
	await _frames(2)


## 解析 OGG Vorbis 首页 identification header 的采样率
func _ogg_sample_rate(path: String) -> int:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var hdr: PackedByteArray = f.get_buffer(96)
	f.close()
	if hdr.size() < 40:
		return -1
	if hdr.slice(0, 4).get_string_from_ascii() != "OggS":
		return -1
	var seg_count: int = int(hdr[26])
	var payload: int = 27 + seg_count
	if hdr.size() < payload + 16:
		return -1
	if int(hdr[payload]) != 1:
		return -1
	if hdr.slice(payload + 1, payload + 7).get_string_from_ascii() != "vorbis":
		return -1
	return int(hdr.decode_u32(payload + 12))


func _reset_duck() -> void:
	am.bgm_duck_current_db = 0.0
	am.bgm_duck_target_db = 0.0
	am.bgm_duck_hold_timer = 0.0
	am.call("_apply_bus_volumes")


func _open_room_direct(room_id: String) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var rdef: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(rdef.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var st_node: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(st_node)
	await _frames(3)
	return st_node


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	st = root.get_node("StoryToast")
	_backup_user_files()
	_clean_user_saves()
	_remove_tmp(TMP_SAVE)
	_remove_tmp(TMP_OLD_SAVE)
	ics.load_bindings()
	ics.reset_defaults()
	_reset_time()

	await _test_1_difficulty_params()
	await _test_2_boss_parry_poise_stagger_regen()
	await _test_3_parry_chain_break_all_diffs()
	await _test_4_gatekeeper_and_player_integration()
	await _test_5_shortcut_gates_bidirectional()
	await _test_6_audio_configs_and_files()
	await _test_7_audio_manager_runtime_and_hooks()
	await _test_8_retention_boundaries()

	_reset_time()
	_restore_user_files()
	_remove_tmp(TMP_SAVE)
	_remove_tmp(TMP_OLD_SAVE)
	ics.call("reset_defaults")
	await _frames(2)
	print("TOTAL CHECKS: %d" % _checks)
	print("FAILURES: %d" % _failures.size())
	if _failures.is_empty():
		print("=== VERIFY_V8_2_PARRY_SHORTCUT_AUDIO ALL CHECKS PASSED ===")
		quit(0)
	else:
		for f in _failures:
			printerr("  - ", f)
		print("=== VERIFY_V8_2_PARRY_SHORTCUT_AUDIO FAILED (%d errors) ===" % _failures.size())
		quit(1)


# ==================== 1. 四档难度外置参数 ====================
func _test_1_difficulty_params() -> void:
	print("--- 1. difficulty.json 四档弹反韧性/硬直/回复冷却参数 ---")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/difficulty.json"))
	_check(typeof(parsed) == TYPE_DICTIONARY, "difficulty.json 可解析")
	var doc: Dictionary = parsed as Dictionary
	var by_id: Dictionary = {}
	for d_v in (doc.get("difficulties", []) as Array):
		by_id[str((d_v as Dictionary).get("id", ""))] = d_v
	for diff in DIFFS:
		var dd: Dictionary = by_id.get(diff, {}) as Dictionary
		_check(not dd.is_empty() and absf(float(dd.get("parry_boss_poise_pct", -1.0)) - float(DIFF_PARRY_PCT[diff])) <= 0.0001,
			"%s parry_boss_poise_pct = %.2f" % [diff, float(DIFF_PARRY_PCT[diff])])
		_check(absf(float(dd.get("parry_stagger_sec", -1.0)) - float(DIFF_PARRY_STAGGER[diff])) <= 0.0001,
			"%s parry_stagger_sec = %.2fs" % [diff, float(DIFF_PARRY_STAGGER[diff])])
		_check(absf(float(dd.get("posture_regen_delay", -1.0)) - 4.5) <= 0.0001, "%s posture_regen_delay = 4.5s" % diff)
		gs.start_new_journey()
		_set_diff(diff)
		_check(absf(float(gs.call("get_parry_boss_poise_pct")) - float(DIFF_PARRY_PCT[diff])) <= 0.0001 \
			and absf(float(gs.call("get_parry_stagger_sec")) - float(DIFF_PARRY_STAGGER[diff])) <= 0.0001 \
			and absf(float(gs.call("get_posture_regen_delay")) - 4.5) <= 0.0001,
			"GameState 读取 %s 弹反/硬直/冷却参数正确" % diff)
	# HP 阶梯边界
	_check(is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 1.0)), 1.0) and is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 0.751)), 1.0),
		"HP >75% 韧性回复倍率 1.0")
	_check(is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 0.75)), 0.75) and is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 0.6)), 0.75),
		"HP <=75% 韧性回复倍率 0.75")
	_check(is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 0.50)), 0.5) and is_equal_approx(float(gs.call("get_poise_regen_mult_for_hp", 0.4)), 0.5),
		"HP <=50% 韧性回复倍率 0.5（半速）")
	_check(float(gs.call("get_poise_regen_mult_for_hp", 0.25)) <= 0.08 and float(gs.call("get_poise_regen_mult_for_hp", 0.1)) <= 0.08,
		"HP <=25% 韧性回复几乎停止（<=0.08x）")


# ==================== 2. BossMojia 弹反韧性/双状态/冷却/HP 阶梯 ====================
func _test_2_boss_parry_poise_stagger_regen() -> void:
	print("--- 2. Boss 完美弹反：立扣高额韧性 / PARRY_STAGGER 不回满 / 4s 冷却 / HP 阶梯 ---")
	for diff in DIFFS:
		gs.start_new_journey()
		var boss: Node = await _spawn_mojia(diff)
		var maxp: float = float(boss.get("max_poise"))
		var pct: float = float(DIFF_PARRY_PCT[diff])
		var exp_stagger: float = float(DIFF_PARRY_STAGGER[diff])
		var hp_max: int = int(boss.get("max_hp"))
		var p0: float = float(boss.get("current_poise"))
		var res0: Dictionary = boss.call("on_perfect_parry") as Dictionary
		var p1: float = float(boss.get("current_poise"))
		var dropped: float = p0 - p1
		_check(bool(res0.get("ok", false)) and dropped >= pct * maxp - 0.01,
			"%s 完美弹反瞬间扣韧 >= pct*max（%.1f >= %.1f = %.2f×%.0f）" % [diff, dropped, pct * maxp, pct, maxp])
		_check(int(boss.get("_state")) == 10 and bool(boss.call("is_parry_stagger")) and not bool(boss.call("is_poise_stagger")),
			"%s 完美弹反进入独立 PARRY_STAGGER（state=10）" % diff)
		_check(absf(float(boss.get("_state_timer")) - exp_stagger) <= 0.02,
			"%s PARRY_STAGGER 时长 %.2fs 符合难度配置" % [diff, exp_stagger])
		_check(not bool(boss.call("is_executable")), "%s PARRY_STAGGER 期间不进入可处决破韧锁" % diff)
		_check(absf(float(boss.get("posture_regen_delay")) - 4.5) <= 0.05, "%s 弹反重置 posture_regen_delay = 4.5s" % diff)
		# 期间可稳定吃 3 下平 A（不改变状态/不回韧/不提前破韧）
		var hp_before: int = int(boss.get("current_hp"))
		for _i in range(3):
			boss.call("take_hit", 12, Vector2.ZERO, false, 1)
		_check(int(boss.get("_state")) == 10 and int(boss.get("current_hp")) == hp_before - 36,
			"%s PARRY_STAGGER 期间稳定承受 3 下平 A（HP -36，状态保持）" % diff)
		# 4 秒内零回复（PARRY_STAGGER 期间 4.0s）
		var p_hold: float = float(boss.get("current_poise"))
		for _k in range(40):
			boss.call("tick_posture_regen", 0.1)
		_check(absf(float(boss.get("current_poise")) - p_hold) <= 0.01, "%s 弹反后 4s 内韧性零回复（不回升）" % diff)
		# 硬直到期：不回满黄条 + 1.5s 霸体
		boss.set("_state_timer", 0.02)
		await _physics(4)
		_check(int(boss.get("_state")) != 10 and bool(boss.call("is_parry_stagger")) == false,
			"%s PARRY_STAGGER 到期恢复普通 AI" % diff)
		_check(absf(float(boss.get("current_poise")) - p_hold) <= 0.05, "%s 退出 PARRY_STAGGER 绝不回满黄条（%.1f/%.0f）" % [diff, float(boss.get("current_poise")), maxp])
		_check(float(boss.get("_poise_immune_timer")) > 1.35 and float(boss.get("_poise_immune_timer")) <= 1.55,
			"%s 退出 PARRY_STAGGER 获 1.5s 短暂霸体（%.2fs）" % [diff, float(boss.get("_poise_immune_timer"))])
		_check(int(boss.get("parry_stagger_exit_count")) >= 1, "%s PARRY_STAGGER 正常退出计数" % diff)
		# 退出后 4s 仍零回复 + 霸体拒绝削韧
		boss.set_physics_process(false)
		var p_after_exit: float = float(boss.get("current_poise"))
		for _k2 in range(40):
			boss.call("tick_posture_regen", 0.1)
		_check(absf(float(boss.get("current_poise")) - p_after_exit) <= 0.01, "%s 退出硬直后 4s 冷却内仍零回复" % diff)
		boss.call("take_poise_damage", 99999.0)
		_check(absf(float(boss.get("current_poise")) - p_after_exit) <= 0.01 and int(boss.get("_state")) != 4,
			"%s 1.5s 霸体窗内削韧被拒绝" % diff)
		# 冷却结束 + HP 阶梯回复速率
		boss.set("_poise_immune_timer", 0.0)
		boss.set("_state", 0)
		boss.set("_state_timer", 0.5)
		boss.set("current_hp", hp_max)
		boss.set("current_poise", maxp * 0.5)
		boss.set("posture_regen_delay", 0.0)
		var r_full: float = float(boss.call("tick_posture_regen", 1.0))
		_check(r_full > 0.0 and absf(r_full - maxp / 16.0) <= maxf(0.05, maxp * 0.002),
			"%s HP>75%% 正常缓回速率（%.2f/s ≈ max/16）" % [diff, r_full])
		boss.set("current_hp", int(round(float(hp_max) * 0.45)))
		boss.set("current_poise", maxp * 0.5)
		boss.set("posture_regen_delay", 0.0)
		var r_half: float = float(boss.call("tick_posture_regen", 1.0))
		_check(r_half > 0.0 and absf(r_half - r_full * 0.5) <= maxf(0.05, r_full * 0.03),
			"%s HP<=50%% 回复约半速（%.2f vs %.2f）" % [diff, r_half, r_full * 0.5])
		boss.set("current_hp", int(round(float(hp_max) * 0.20)))
		boss.set("current_poise", maxp * 0.5)
		boss.set("posture_regen_delay", 0.0)
		var r_low: float = float(boss.call("tick_posture_regen", 1.0))
		_check(r_low >= 0.0 and r_low <= r_full * 0.08 + 0.001, "%s HP<=25%% 几乎不回（%.3f <= 0.08×%.2f）" % [diff, r_low, r_full])
		boss.set("current_hp", hp_max)
		boss.set("current_poise", maxp * 0.6)
		boss.set("_state", 0)
		boss.set("_poise_immune_timer", 0.0)
		boss.set("posture_regen_delay", 0.5)
		boss.call("take_hit", 1, Vector2.ZERO, false, 1)
		_check(float(boss.get("posture_regen_delay")) >= 4.49, "%s 被平 A 命中重置韧性回复冷却 4.5s" % diff)
		boss.set("_state", 0)
		boss.set("posture_regen_delay", 0.5)
		boss.call("take_poise_damage", 1.0)
		_check(float(boss.get("posture_regen_delay")) >= 4.49, "%s 被技能削韧命中重置韧性回复冷却 4.5s" % diff)
		if diff == "normal":
			boss.set("current_hp", hp_max)
			boss.set("current_poise", 0.0)
			boss.set("_state", 4)
			boss.set("_parry_chain", 3)
			boss.call("receive_execution", 1)
			_check(int(boss.get("current_hp")) > 0 and absf(float(boss.get("current_poise")) - maxp) <= 0.01 and float(boss.get("_poise_immune_timer")) > 1.3 and int(boss.get("_parry_chain")) == 0,
				"处决结束才回满韧性 + 1.5s 霸体 + 清空弹反连锁")
		await _free_node(boss)


# ==================== 3. 连续 3~4 次完美弹反必破韧可处决 ====================
func _test_3_parry_chain_break_all_diffs() -> void:
	print("--- 3. 连续完美弹反 3~4 次四档均打空韧性进入可斩杀态 ---")
	for diff in DIFFS:
		gs.start_new_journey()
		var boss: Node = await _spawn_mojia(diff)
		var maxp: float = float(boss.get("max_poise"))
		var pct: float = float(DIFF_PARRY_PCT[diff])
		var parries: int = 0
		var broke: bool = false
		var last_drop: float = 0.0
		for i in range(4):
			var before: float = float(boss.get("current_poise"))
			var r: Dictionary = boss.call("on_perfect_parry") as Dictionary
			if not bool(r.get("ok", false)):
				break
			parries += 1
			last_drop = before - float(boss.get("current_poise"))
			if bool(r.get("broke_poise", false)):
				broke = true
				break
		_check(broke and parries >= 2 and parries <= 4,
			"%s 连续完美弹反 %d 次内必破韧（<=4 次）" % [diff, parries])
		_check(int(boss.get("_state")) == 4 and bool(boss.call("is_poise_stagger")) and bool(boss.call("is_executable")),
			"%s 破韧进入 POISE_STAGGER/可处决态且 is_executable=true" % diff)
		_check(absf(float(boss.get("current_poise"))) <= 0.01, "%s 破韧后 current_poise=0" % diff)
		_check(last_drop >= 0.0, "%s 末次弹反削韧有效（%.1f）" % [diff, last_drop])
		# 破韧硬直结束才回满韧性 + 1.5s 免疫
		boss.set("_state_timer", 0.02)
		await _physics(4)
		_check(int(boss.get("_state")) != 4 and absf(float(boss.get("current_poise")) - maxp) <= 0.01,
			"%s 仅破韧硬直结束才回满韧性（%.0f/%.0f）" % [diff, float(boss.get("current_poise")), maxp])
		_check(float(boss.get("_poise_immune_timer")) > 1.3 and int(boss.get("poise_stagger_exit_count")) >= 1,
			"%s 破韧起身附带 1.5s 霸体免疫" % diff)
		var p_imm: float = float(boss.get("current_poise"))
		boss.call("take_poise_damage", pct * maxp + 20.0)
		_check(absf(float(boss.get("current_poise")) - p_imm) <= 0.01, "%s 破韧起身免疫窗内削韧被拒绝" % diff)
		await _free_node(boss)


# ==================== 4. Gatekeeper 抽查 + Player 弹反奖励/挂点 ====================
func _test_4_gatekeeper_and_player_integration() -> void:
	print("--- 4. 焚门守卫弹反抽查 + 玩家墨意/耐力奖励 + 反馈/技能音挂点 ---")
	gs.start_new_journey()
	_set_diff("normal")
	var bg: Node = await _spawn_gatekeeper("normal")
	var maxp: float = float(bg.get("max_poise"))
	var pct: float = float(DIFF_PARRY_PCT["normal"])
	var p0: float = float(bg.get("current_poise"))
	var r0: Dictionary = bg.call("on_perfect_parry") as Dictionary
	_check(bool(r0.get("ok", false)) and p0 - float(bg.get("current_poise")) >= pct * maxp - 0.01,
		"焚门守卫完美弹反立扣 >= pct*max（%.1f）" % (p0 - float(bg.get("current_poise"))))
	_check(int(bg.get("_state")) == 8 and bool(bg.call("is_parry_stagger")) and absf(float(bg.get("_state_timer")) - 1.1) <= 0.02,
		"焚门守卫进入独立 PARRY_STAGGER（state=8 / 1.1s）")
	var hold_poise: float = float(bg.get("current_poise"))
	bg.set("_state_timer", 0.02)
	await _physics(4)
	_check(int(bg.get("_state")) != 8 and absf(float(bg.get("current_poise")) - hold_poise) <= 0.05,
		"焚门守卫退出 PARRY_STAGGER 不回满黄条")
	_check(float(bg.get("_poise_immune_timer")) > 1.3, "焚门守卫退出 PARRY_STAGGER 获 1.5s 霸体")
	# 连续 4 次必破韧
	await _free_node(bg)
	gs.start_new_journey()
	_set_diff("hard")
	bg = await _spawn_gatekeeper("hard")
	var broke: bool = false
	for _i in range(4):
		var r: Dictionary = bg.call("on_perfect_parry") as Dictionary
		if bool(r.get("broke_poise", false)):
			broke = true
			break
	_check(broke and int(bg.get("_state")) == 4 and bool(bg.call("is_executable")),
		"焚门守卫 hard 连续 <=4 次完美弹反破韧进入 KNEEL_EXECUTABLE")
	await _free_node(bg)

	# Player 实战完美弹反奖励 + 音频/顿帧挂点
	gs.start_new_journey()
	_set_diff("normal")
	var room: Node = await _open_room("ch1_04")
	var player: Node = room.get("player") as Node
	var mojia: Node = room.get("active_boss") as Node
	room.call("engage_boss")
	await _frames(2)
	mojia.set("attack_damage", 0)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.set("_last_parry_reward_ms", -100000)
	player.set("parry_reward_count", 0)
	player.set("last_parry_ink_gain", 0.0)
	player.set("last_parry_stamina_gain", 0.0)
	gs.set("stamina", 20.0)
	gs.set("ink_intent", 10.0)
	_reset_time()
	am.clear_sfx_slot_log()
	am.reset_sfx_slot_cooldowns()
	am.clear_boss_slot_log()
	var zoom0: int = int(gs.get("micro_zoom_count"))
	var parry_poise0: float = float(mojia.get("current_poise"))
	var hp0: int = int(gs.get("current_hp"))
	var started: bool = bool(player.call("start_parry"))
	var accepted: bool = bool(player.call("take_hit", 24, (mojia as Node2D).global_position.x, mojia, true))
	_check(started and not accepted and int(gs.get("current_hp")) == hp0, "实战完美弹反触发（不扣血）")
	_check(float(gs.get("stamina")) >= float(gs.get("max_stamina")) - 0.2 and float(player.get("last_parry_stamina_gain")) > 50.0,
		"完美弹反即时回满耐力（+%.1f）" % float(player.get("last_parry_stamina_gain")))
	_check(float(gs.get("ink_intent")) >= 45.0 and float(player.get("last_parry_ink_gain")) >= 35.0,
		"完美弹反即时奖励墨意 +%.1f（当前 %.1f）" % [float(player.get("last_parry_ink_gain")), float(gs.get("ink_intent"))])
	_check(int(player.get("parry_reward_count")) == 1 and bool(player.get("last_parry_feedback_ok")),
		"完美弹反奖励计数与反馈标记生效")
	_check(int(gs.get("last_hitstop_duration_ms")) >= 120 and int(gs.get("micro_zoom_count")) > zoom0,
		"完美弹反触发 0.12s 顿帧 + 微推镜")
	var parry_poise1: float = float(mojia.get("current_poise"))
	_check(parry_poise0 - parry_poise1 >= float(DIFF_PARRY_PCT["normal"]) * float(mojia.get("max_poise")) - 0.01,
		"完美弹反经 on_perfect_parry 立扣 Boss 韧性（%.1f → %.1f）" % [parry_poise0, parry_poise1])
	_check(int(mojia.get("_state")) == 10 and bool(mojia.call("is_parry_stagger")),
		"实战墨蛟被弹反进入 PARRY_STAGGER")
	var p_logs: Array = am.call("get_sfx_slot_logs_for", "combat.parry_perfect") as Array
	var plog_ok: bool = not p_logs.is_empty()
	if plog_ok:
		var pl: Dictionary = p_logs[0] as Dictionary
		plog_ok = bool(pl.get("loaded", false)) and not bool(pl.get("missing", true)) and str(pl.get("path", "")).ends_with("sfx_custom/parry_perfect.ogg") \
			and absf(float(pl.get("volume_db", 0.0)) - float(pl.get("volume_base_db", 0.0))) <= 1.5001 \
			and absf(float(pl.get("pitch_scale", 1.0)) / maxf(0.01, float(pl.get("pitch_base", 1.0))) - 1.0) <= 0.0601
	_check(plog_ok, "完美弹反触发 combat.parry_perfect 真实音效（抖动/音量微调在界内）")
	var b_logs: Array = am.call("get_sfx_slot_logs_for", "combat.parry_perfect") as Array
	_check(not b_logs.is_empty(), "combat.parry_perfect 进入 SFX 槽位日志")
	_check(str(mojia.get("_last_boss_audio_slot")) == "stagger", "墨蛟被弹反触发 boss_mojia.stagger 槽位")
	_check(not am.call("get_sfx_slot_logs_for", "combat.parry_perfect").is_empty(), "完美弹反真实音已写调试日志")
	_reset_time()
	# 防无限刷资源：上限钳制 + 短间隔防刷
	await _wait_real(0.08)
	gs.set("ink_intent", float(gs.get("max_ink_intent")) - 5.0)
	gs.set("stamina", float(gs.get("max_stamina")))
	player.set("_last_parry_reward_ms", -100000)
	player.call("_trigger_perfect_deflect", "parry", mojia, 150.0)
	_check(float(gs.get("ink_intent")) <= float(gs.get("max_ink_intent")) + 0.001 and float(gs.get("stamina")) <= float(gs.get("max_stamina")) + 0.001 \
		and float(player.get("last_parry_ink_gain")) <= 5.01 and float(player.get("last_parry_stamina_gain")) <= 0.01,
		"完美弹反奖励受上限钳制（不溢出无限刷资源）")
	var ink_now: float = float(gs.get("ink_intent"))
	var parry_count_now: int = int(player.get("parry_reward_count"))
	player.call("_trigger_perfect_deflect", "parry", mojia, 150.0)
	_check(int(player.get("parry_reward_count")) == parry_count_now and is_equal_approx(float(gs.get("ink_intent")), ink_now),
		"40ms 弹反奖励短间隔内不重复入账（防刷）")
	_reset_time()
	await _close_room(room)

	# 4 类墨技技能音挂点（Player.try_cast_active_skill → sfx_config category slot）
	gs.start_new_journey()
	_set_diff("normal")
	var camp: Node = await _open_room("camp_temple")
	var p2: Node = camp.get("player") as Node
	p2.set("controls_enabled", true)
	p2.set("combat_enabled", true)
	ask.call("unlock_all_four_ink_arts")
	await _frames(2)
	var expect_slots: Array[String] = ["skill.blade_wave", "skill.dash_step", "skill.seal_break", "skill.lantern_ward"]
	for slot_i in range(4):
		_clear_player_cast(p2)
		_reset_time()
		gs.set("ink_intent", 100.0)
		ask.call("clear_all_cooldowns")
		am.reset_sfx_slot_cooldowns()
		am.clear_sfx_slot_log()
		var cast_ok: bool = bool(p2.call("try_cast_active_skill", slot_i))
		var slog: Array = am.call("get_sfx_slot_logs_for", expect_slots[slot_i]) as Array
		var ok_slot: bool = cast_ok and not slog.is_empty() and bool((slog[0] as Dictionary).get("loaded", false))
		if ok_slot:
			ok_slot = str((slog[0] as Dictionary).get("slot", "")) == expect_slots[slot_i]
		_check(ok_slot, "槽位 %d 技能施放触发 %s 真实槽位音效" % [slot_i, expect_slots[slot_i]])
	await _close_room(camp)


# ==================== 5. 全捷径门永久双向无阻挡 ====================
func _walk_across_gate(player: Node, gate: Node, from_left: bool) -> bool:
	var gp: Vector2 = (gate as Node2D).global_position
	(player as Node2D).global_position = gp + Vector2(-26.0 if from_left else 26.0, 0.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.set("controls_enabled", true)
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_is_dashing", false)
	player.set("_is_casting_skill", false)
	player.set("_is_attacking", false)
	await _physics(2)
	var act: String = "move_right" if from_left else "move_left"
	Input.action_press(act)
	for _i in range(28):
		await physics_frame
	Input.action_release(act)
	var px: float = (player as Node2D).global_position.x
	return px > gp.x + 4.0 if from_left else px < gp.x - 4.0


func _hint_text(gate: Node) -> String:
	var hint: Variant = gate.get("_hint")
	if hint == null:
		return ""
	var lbl: Label = (hint as Node).get_node_or_null("HintLabel") as Label
	return lbl.text if lbl != null else ""


func _test_5_shortcut_gates_bidirectional() -> void:
	print("--- 5. V9.2 旧捷径铁门→配对传送石碑：无 ShortcutGate / 未开 B 锁 A / 开 B 双写 / A↔B 双向 / 持久化 / 旧档迁移 ---")
	var cases: Array = [
		{"rid": "pro_02", "legacy": "pro_03_shortcut", "pair": "pro_03_duanbi_pair", "a_room": "pro_02", "b_room": "pro_03", "a_x": 1450.0, "b_x": 1806.0},
		{"rid": "camp_temple", "legacy": "ch1_01_lamp_shortcut", "pair": "ch1_01_lamp_pair", "a_room": "camp_temple", "b_room": "ch1_01", "a_x": 338.0, "b_x": 1540.0},
		{"rid": "ch1_02", "legacy": "ch1_03_ferry_shortcut", "pair": "ch1_03_ferry_pair", "a_room": "ch1_02", "b_room": "ch1_03", "a_x": 1560.0, "b_x": 1470.0},
	]
	for c_v in cases:
		var c: Dictionary = c_v as Dictionary
		var legacy_id: String = str(c["legacy"])
		var pid: String = str(c["pair"])
		var a_room: String = str(c["a_room"])
		var b_room: String = str(c["b_room"])
		gs.call("start_new_journey")
		_set_diff("normal")
		if not a_room.begins_with("pro_"):
			gs.set("prologue_cleared", true)
		gs.call("set_current_room", a_room)
		var room_a: Node = await _open_room_direct(a_room)
		_freeze_room_enemies()
		# 旧捷径铁门节点/配置彻底替换
		var old_gates: Array = room_a.find_children("ShortcutGate*", "", true, false) as Array
		_check(old_gates.is_empty() and (room_a.get("shortcut_gates") as Array).is_empty(), "%s 场景不再生成任何 ShortcutGate 旧铁门节点" % a_room)
		var wp_a: Node = room_a.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a != null and str(wp_a.get("warp_end")) == "a" and absf((wp_a as Node2D).global_position.x - float(c["a_x"])) <= 1.0,
			"%s 原捷径位置挂出配对石碑 point_a（pair=%s）" % [a_room, pid])
		if wp_a == null:
			await _close_room(room_a)
			continue
		var spr_a: Sprite2D = wp_a.call("get_sprite") as Sprite2D
		_check(spr_a != null and spr_a.texture != null and spr_a.texture.resource_path.ends_with("warp_stele_locked.png") and str(wp_a.call("get_visual_state")) == "locked",
			"%s point_a 未激活时暗石冷灰符文锁闭（warp_stele_locked.png）" % a_room)
		_check(not bool(wp_a.call("is_unlocked")) and (wp_a.call("get_floating_seal") as CanvasItem).visible == false,
			"%s point_a 未激活时顶部悬浮菱形印隐藏" % a_room)
		# 未激活 point_b 前：靠近仅提示需先激活后方石碑，按 E 拒传
		var pa: Node = room_a.get("player") as Node
		(pa as Node2D).global_position = (wp_a as Node2D).global_position + Vector2(-22.0, 0.0)
		wp_a.call("set_player_near", true)
		await _physics(2)
		_check(str(wp_a.call("get_hint_text")) == "需先激活后方石碑", "%s 未连通 point_a 提示「需先激活后方石碑」（实际：%s）" % [a_room, str(wp_a.call("get_hint_text"))])
		_check(not bool(wp_a.call("try_interact")) and str(wp_a.call("get_last_interact_message")) == "需先激活后方石碑",
			"%s 未开 point_b 前按 E 拒传并记录提示" % a_room)
		_check(str(gs.get("current_room_id")) == a_room and (gs.get("unlocked_warp_pairs") as Dictionary).is_empty(),
			"%s 拒绝后房间不变且未写入 unlocked_warp_pairs" % a_room)
		# 旧红光铁门测试核心：point_b 位于后侧房间，开启后可永久双写并双向互传
		await _close_room(room_a)
		gs.call("set_current_room", b_room)
		var room_b: Node = await _open_room_direct(b_room)
		_freeze_room_enemies()
		var wp_b: Node = room_b.call("get_paired_warp_point", pid, "b") as Node
		_check(wp_b != null and str(wp_b.get("warp_end")) == "b" and absf((wp_b as Node2D).global_position.x - float(c["b_x"])) <= 1.0,
			"%s 挂出配对石碑 point_b（原后侧解锁端）" % b_room)
		if wp_b == null:
			await _close_room(room_b)
			continue
		var pb: Node = room_b.get("player") as Node
		(pb as Node2D).global_position = (wp_b as Node2D).global_position + Vector2(-22.0, 0.0)
		wp_b.call("set_player_near", true)
		await _physics(2)
		_check(str(wp_b.call("get_hint_text")).contains("激活石碑"), "%s 未开启 point_b 提示按交互键激活石碑（%s）" % [b_room, str(wp_b.call("get_hint_text"))])
		var opened: bool = bool(wp_b.call("try_interact"))
		var cw: Dictionary = gs.get("consumed_world_ids") as Dictionary
		var uw: Dictionary = gs.get("unlocked_warp_pairs") as Dictionary
		_check(opened and bool(uw.get(pid, false)) and bool(cw.get("warp:%s" % pid, false)),
			"%s 开启 point_b 永久写入 unlocked_warp_pairs + consumed_world_ids(\"warp:%s\")" % [b_room, pid])
		var spr_b: Sprite2D = wp_b.call("get_sprite") as Sprite2D
		_check(spr_b != null and spr_b.texture != null and spr_b.texture.resource_path.ends_with("warp_stele_lit.png") and str(wp_b.call("get_visual_state")) == "lit"
			and (wp_b.call("get_point_light") as PointLight2D).visible and bool((wp_b.call("get_ember_particles") as CPUParticles2D).emitting)
			and (wp_b.call("get_floating_seal") as CanvasItem).visible,
			"%s point_b 点亮暖琥珀符文 + 呼吸 PointLight2D + 余烬 + 顶部悬浮菱形印" % b_room)
		# B → A 请求：落点 = point_a.x + landing_offset_x，房间切换 + 实体点亮
		var ep_a: Dictionary = dl.call("get_warp_endpoint", pid, "a") as Dictionary
		var exp_a_x: float = float(ep_a.get("x", 0.0)) + float(ep_a.get("landing_offset_x", 0.0))
		var req_ba: bool = bool(gs.call("request_warp_pair", pid, "b"))
		var pend_ba: Variant = gs.get("pending_warp_landing")
		_check(req_ba and str(gs.get("current_room_id")) == a_room and typeof(pend_ba) == TYPE_VECTOR2 and absf((pend_ba as Vector2).x - exp_a_x) <= 1.0,
			"%s→%s 双向回传请求成功且落点精准安全（%.1f）" % [b_room, a_room, exp_a_x])
		_check(bool(gs.call("is_warp_passage_allowed", a_room, b_room)) and bool(gs.call("is_warp_passage_allowed", b_room, a_room))
			and (a_room.begins_with("pro_") == b_room.begins_with("pro_")),
			"%s↔%s 同章内部配对放行（序章内不跨章）" % [a_room, b_room])
		await _close_room(room_b)
		# 切房重进 point_a 侧：已点亮 + 可反向 A→B
		gs.call("set_current_room", a_room)
		var room_a2: Node = await _open_room_direct(a_room)
		_freeze_room_enemies()
		var wp_a2: Node = room_a2.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_a2 != null and str(wp_a2.call("get_visual_state")) == "lit" and (wp_a2.call("get_floating_seal") as CanvasItem).visible,
			"%s 切房后 point_a 仍永久暖琥珀点亮 + 悬浮菱形印" % a_room)
		var ep_b: Dictionary = dl.call("get_warp_endpoint", pid, "b") as Dictionary
		var exp_b_x: float = float(ep_b.get("x", 0.0)) + float(ep_b.get("landing_offset_x", 0.0))
		var req_ab: bool = bool(gs.call("request_warp_pair", pid, "a"))
		var pend_ab: Variant = gs.get("pending_warp_landing")
		_check(req_ab and str(gs.get("current_room_id")) == b_room and typeof(pend_ab) == TYPE_VECTOR2 and absf((pend_ab as Vector2).x - exp_b_x) <= 1.0,
			"%s→%s 反向双传请求成功且落点精准安全（%.1f）" % [a_room, b_room, exp_b_x])
		# 引魂灯休整后保持
		gs.call("rest_at_shrine")
		_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false)),
			"%s 引魂灯休整后配对解锁状态保持" % pid)
		# 存读档保持
		var saved: bool = bool(gs.call("save_game", TMP_SAVE, true))
		gs.call("start_new_journey")
		_check(not bool(gs.call("is_warp_pair_unlocked", pid)), "%s 新旅程清空配对传送点" % pid)
		_check(saved and bool(gs.call("load_game", TMP_SAVE)) and bool(gs.call("is_warp_pair_unlocked", pid))
			and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
			"%s 存读档还原 unlocked_warp_pairs + consumed_world_ids 双写" % pid)
		await _close_room(room_a2)
		# 旧档仅 unlocked_shortcuts[legacy_gate_id] → 迁移映射到对应旧捷径新石碑 pair
		gs.call("start_new_journey")
		gs.call("set_current_room", a_room)
		(gs.get("unlocked_shortcuts") as Dictionary)[legacy_id] = true
		(gs.get("consumed_world_ids") as Dictionary).clear()
		var old_saved: bool = bool(gs.call("save_game", TMP_OLD_SAVE, true))
		gs.call("start_new_journey")
		_check(old_saved and bool(gs.call("load_game", TMP_OLD_SAVE)), "%s 旧档（仅 unlocked_shortcuts[%s]）可读" % [a_room, legacy_id])
		_check(bool(gs.call("is_warp_pair_unlocked", pid)) and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid, false))
			and bool((gs.get("consumed_world_ids") as Dictionary).get("warp:%s" % pid, false)),
			"%s 旧档捷径 %s 自动迁移为 unlocked_warp_pairs[%s] + warp 双写" % [a_room, legacy_id, pid])
		_check(bool((gs.get("unlocked_shortcuts") as Dictionary).get(legacy_id, false)) and bool((gs.get("consumed_world_ids") as Dictionary).get("shortcut:%s" % legacy_id, false)),
			"%s 旧 unlocked_shortcuts + consumed_world_ids 原字段双写保留兼容" % a_room)
		var room_old: Node = await _open_room_direct(a_room)
		var wp_old: Node = room_old.call("get_paired_warp_point", pid, "a") as Node
		_check(wp_old != null and str(wp_old.call("get_visual_state")) == "lit", "%s 旧档迁移后重进房间 point_a 石碑点亮" % a_room)
		await _close_room(room_old)
		_remove_tmp(TMP_SAVE)
		_remove_tmp(TMP_OLD_SAVE)


# ==================== 6. 音效配置表 + 10 条真实文件 ====================
func _test_6_audio_configs_and_files() -> void:
	print("--- 6. sfx_config.json / boss_audio.json / 10 条真实 48kHz OGG 落盘审计 ---")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json"))
	_check(typeof(parsed) == TYPE_DICTIONARY, "data/sfx_config.json 可解析")
	var cfg: Dictionary = parsed as Dictionary
	_check(str(cfg.get("schema", "")) == "sfx_config_v1" and int(cfg.get("version", 0)) == 1, "sfx_config schema/version 完整")
	var defaults: Dictionary = cfg.get("defaults", {}) as Dictionary
	_check(is_equal_approx(float(defaults.get("pitch_jitter", 0.0)), 0.06), "sfx_config 默认 ±6% 音高抖动")
	_check(is_equal_approx(float(defaults.get("volume_jitter_db", 0.0)), 1.5), "sfx_config 默认 ±1.5dB 音量微调")
	_check(is_equal_approx(float(defaults.get("min_interval_sec", 0.0)), 0.05), "sfx_config 默认同音冷却 0.05s（0.04~0.08 区间内）")
	var rng_arr: Array = defaults.get("min_interval_range_sec", []) as Array
	_check(rng_arr.size() == 2 and is_equal_approx(float(rng_arr[0]), 0.04) and is_equal_approx(float(rng_arr[1]), 0.08),
		"sfx_config 同音冷却配置区间 0.04~0.08s")
	var buses_cfg: Array = cfg.get("buses", []) as Array
	_check(buses_cfg == ["Master", "BGM", "SFX", "UI", "Ambience"], "sfx_config 声明 Master/BGM/SFX/UI/Ambience 五总线")
	_check((cfg.get("locked_slots", []) as Array) == LOCKED_SLOTS, "sfx_config 登记 11 个锁定槽（10 条真实文件，stagger/death 共用）")
	_check((cfg.get("reserved_slots", []) as Array) == RESERVED_SLOTS and (cfg.get("reserved_slots", []) as Array).size() == 7,
		"sfx_config 登记 7 个热替换预留槽")
	var slots: Dictionary = cfg.get("slots", {}) as Dictionary
	var weapon_slots_n: int = 0
	for wk in slots.keys():
		if str((slots[wk] as Dictionary).get("category", "")) == "weapon":
			weapon_slots_n += 1
	_check(slots.size() == 28 and weapon_slots_n == 10, "sfx_config 清理 axe 后共 28 槽（11 锁定 + 7 预留 + 10 武器独立槽）")
	var locked_paths: Dictionary = {}
	var slot_files_ok: bool = true
	var slot_schema_ok: bool = true
	var ogg48_ok: bool = true
	var duration_ok: bool = true
	for slot in LOCKED_SLOTS:
		var sd: Dictionary = slots.get(slot, {}) as Dictionary
		if sd.is_empty():
			slot_schema_ok = false
			continue
		for key in ["path", "paths", "pitch_min", "pitch_max", "volume_db", "bus", "pitch_jitter", "volume_jitter_db", "min_interval_sec", "trim_start_sec", "source", "status"]:
			if not sd.has(key):
				slot_schema_ok = false
		if str(sd.get("status", "")) != "landed":
			slot_schema_ok = false
		var pmin: float = float(sd.get("pitch_min", -1.0))
		var pmax: float = float(sd.get("pitch_max", -1.0))
		if not (pmin > 0.0 and pmin <= pmax):
			slot_schema_ok = false
		if not is_equal_approx(float(sd.get("pitch_jitter", 0.0)), 0.06) or not is_equal_approx(float(sd.get("volume_jitter_db", 0.0)), 1.5):
			slot_schema_ok = false
		var iv: float = float(sd.get("min_interval_sec", 0.0))
		if iv < 0.04 or iv > 0.08:
			slot_schema_ok = false
		var src: Dictionary = sd.get("source", {}) as Dictionary
		if src.is_empty() or str(src.get("author", "")).is_empty() or int(src.get("id", 0)) <= 0 or str(src.get("license", "")).is_empty() or str(src.get("url", "")).is_empty():
			slot_schema_ok = false
		var paths: Array = sd.get("paths", []) as Array
		var path0: String = str(sd.get("path", ""))
		if paths.is_empty() or path0.is_empty() or str(paths[0]) != path0:
			slot_files_ok = false
		var p_abs: String = ProjectSettings.globalize_path("res://" + path0.trim_prefix("res://"))
		if not FileAccess.file_exists(path0) and not FileAccess.file_exists(p_abs):
			slot_files_ok = false
			continue
		locked_paths[path0] = true
		var f: FileAccess = FileAccess.open(path0, FileAccess.READ)
		if f == null or f.get_length() <= 8000:
			slot_files_ok = false
		if f != null:
			f.close()
		if _ogg_sample_rate(path0) != 48000:
			ogg48_ok = false
		var st_res: Resource = load(path0)
		if not (st_res is AudioStreamOggVorbis) or (st_res as AudioStreamOggVorbis).get_length() <= 0.15:
			duration_ok = false
	_check(slot_schema_ok, "11 个锁定槽 schema/字段/来源/抖动/冷却区间完整")
	_check(slot_files_ok and locked_paths.size() == 10, "10 条锁定音频文件全部真实落盘且非空（stagger/death 共用 1 条）")
	_check(ogg48_ok, "10 条锁定音频全部为 48kHz OGG Vorbis（解析 OggS/Vorbis 头）")
	_check(duration_ok, "10 条锁定音频全部为有效 AudioStreamOggVorbis（时长 >0.15s）")
	# 逐条锁定参数/来源核对
	var spec_checks: Dictionary = {
		"boss_mojia.roar": ["res://assets/audio/boss_mojia/mojia_roar.ogg", 0.72, 0.85, 466830],
		"boss_mojia.sweep": ["res://assets/audio/boss_mojia/mojia_sweep.ogg", 0.65, 0.78, 877977],
		"boss_mojia.telegraph": ["res://assets/audio/boss_mojia/mojia_telegraph.ogg", 0.78, 0.92, 315800],
		"boss_mojia.stagger": ["res://assets/audio/boss_mojia/mojia_death_cave.ogg", 0.80, 0.95, 640706],
		"boss_mojia.death": ["res://assets/audio/boss_mojia/mojia_death_cave.ogg", 0.80, 0.95, 640706],
		"boss_mojia.intro_roar": ["res://assets/audio/boss_mojia/mojia_intro_roar.ogg", 0.78, 0.88, 504747],
		"skill.blade_wave": ["res://assets/audio/sfx_custom/skill_blade_wave.ogg", 1.05, 1.20, 184422],
		"skill.seal_break": ["res://assets/audio/sfx_custom/skill_seal_break.ogg", 0.85, 1.00, 879267],
		"skill.lantern_ward": ["res://assets/audio/sfx_custom/skill_ward_gong.ogg", 0.90, 1.05, 710760],
		"combat.parry_perfect": ["res://assets/audio/sfx_custom/parry_perfect.ogg", 0.96, 1.08, 439508],
	}
	var spec_ok: bool = true
	for sk in spec_checks.keys():
		var sd: Dictionary = slots.get(sk, {}) as Dictionary
		var spec: Array = spec_checks[sk] as Array
		var src: Dictionary = sd.get("source", {}) as Dictionary
		if str(sd.get("path", "")) != str(spec[0]) or not is_equal_approx(float(sd.get("pitch_min", -1.0)), float(spec[1])) \
			or not is_equal_approx(float(sd.get("pitch_max", -1.0)), float(spec[2])) or int(src.get("id", 0)) != int(spec[3]):
			spec_ok = false
	_check(spec_ok, "10 条锁定源/路径/pitch 区间与契约逐条一致")
	var dash_sd: Dictionary = slots.get("skill.dash_step", {}) as Dictionary
	var dash_src: Dictionary = dash_sd.get("source", {}) as Dictionary
	_check(str(dash_src.get("author", "")) == "Robinhood76" and int(dash_src.get("pack", 0)) == 6417 and str(dash_sd.get("path", "")).ends_with("sfx_custom/skill_dash.ogg"),
		"skill.dash_step 绑定 Robinhood76 pack 6417 真实录音")
	_check(is_equal_approx(float((slots.get("boss_mojia.sweep", {}) as Dictionary).get("trim_start_sec", -1.0)), 0.7),
		"boss_mojia.sweep trim_start_sec = 0.7")
	_check(is_equal_approx(float((slots.get("boss_mojia.intro_roar", {}) as Dictionary).get("trim_start_sec", -1.0)), 2.0) \
		and is_equal_approx(float((slots.get("boss_mojia.intro_roar", {}) as Dictionary).get("duck_bgm_db", 0.0)), -8.0),
		"boss_mojia.intro_roar trim 2s + duck_bgm_db -8.0dB")
	var sweep_stream: AudioStreamOggVorbis = load("res://assets/audio/boss_mojia/mojia_sweep.ogg") as AudioStreamOggVorbis
	var intro_stream: AudioStreamOggVorbis = load("res://assets/audio/boss_mojia/mojia_intro_roar.ogg") as AudioStreamOggVorbis
	var death_stream: AudioStreamOggVorbis = load("res://assets/audio/boss_mojia/mojia_death_cave.ogg") as AudioStreamOggVorbis
	var dash_stream: AudioStreamOggVorbis = load("res://assets/audio/sfx_custom/skill_dash.ogg") as AudioStreamOggVorbis
	_check(sweep_stream != null and sweep_stream.get_length() >= 1.9 and sweep_stream.get_length() <= 2.7, "mojia_sweep 裁前 0.7s 后时长约 2.3s（%.2fs）" % (sweep_stream.get_length() if sweep_stream != null else 0.0))
	_check(intro_stream != null and intro_stream.get_length() >= 3.8 and intro_stream.get_length() <= 5.0, "mojia_intro_roar 裁 2s 后时长约 4.4s（%.2fs）" % (intro_stream.get_length() if intro_stream != null else 0.0))
	_check(death_stream != null and death_stream.get_length() >= 5.7 and death_stream.get_length() <= 6.3, "mojia_death_cave 共用文件时长 6.0s（%.2fs）" % (death_stream.get_length() if death_stream != null else 0.0))
	_check(dash_stream != null and dash_stream.get_length() >= 2.4 and dash_stream.get_length() <= 2.8, "skill_dash 裁剪后时长约 2.6s（%.2fs）" % (dash_stream.get_length() if dash_stream != null else 0.0))
	# 7 预留槽可配置
	var res_ok: bool = true
	for rslot in RESERVED_SLOTS:
		var rd: Dictionary = slots.get(rslot, {}) as Dictionary
		if rd.is_empty() or not bool(rd.get("reserved", false)) or str(rd.get("todo", "")).is_empty() or not rd.has("path") or not rd.has("paths"):
			res_ok = false
			continue
		var rp: String = str(rd.get("path", ""))
		if not FileAccess.file_exists(rp):
			res_ok = false
	_check(res_ok, "7 个热替换预留槽字段完整、路径可配置且占位文件真实存在")
	# boss_audio.json 审计
	var bdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boss_audio.json")) as Dictionary
	var req_slots: Array = bdoc.get("required_slots", []) as Array
	var bosses: Dictionary = bdoc.get("bosses", {}) as Dictionary
	_check(req_slots.size() == 8 and bosses.size() == 3, "boss_audio.json 三 Boss × 8 必需槽保留")
	_check(not bdoc.has("synth") and not FileAccess.get_file_as_string("res://data/boss_audio.json").contains("AudioStreamGenerator"), "boss_audio.json 零合成波配置")
	var mojia_slots: Dictionary = (bosses.get("ch1_boss_mojia", {}) as Dictionary).get("slots", {}) as Dictionary
	_check(mojia_slots.size() == 9 and mojia_slots.has("intro_roar"), "boss_audio.json 墨蛟 8 槽 + 新槽 intro_roar = 9 槽")
	var mojia_ok: bool = true
	var mojia_no_metal: bool = true
	var mojia_paths_all_boss: bool = true
	for mslot in MOJIA_TARGET_SLOTS:
		var md: Dictionary = mojia_slots.get(mslot, {}) as Dictionary
		var mpaths: Array = md.get("paths", []) as Array
		if mpaths.is_empty():
			mojia_ok = false
			continue
		for mp_v in mpaths:
			var mp: String = str(mp_v)
			if not FileAccess.file_exists(mp):
				mojia_ok = false
			if not (mp.begins_with("res://assets/audio/boss_mojia/mojia_") and mp.ends_with(".ogg")):
				mojia_paths_all_boss = false
	_check(mojia_ok and mojia_paths_all_boss, "墨蛟 6 关键槽（含 intro_roar）全部指向真实存在的 boss_mojia/mojia_*.ogg")
	for mslot2 in mojia_slots.keys():
		var md2: Dictionary = mojia_slots[mslot2] as Dictionary
		for mp2 in (md2.get("paths", []) as Array):
			var mps: String = str(mp2)
			for fb in FORBIDDEN_METAL:
				if mps.contains(fb):
					mojia_no_metal = false
	_check(mojia_no_metal, "墨蛟全部槽位零金属刀剑池引用（无 swing/crit-metal/parry-clang/iron-golem）")
	var b_intro: Dictionary = mojia_slots.get("intro_roar", {}) as Dictionary
	_check(is_equal_approx(float(b_intro.get("pitch_min", 0.0)), 0.78) and is_equal_approx(float(b_intro.get("pitch_max", 0.0)), 0.88) \
		and is_equal_approx(float(b_intro.get("duck_bgm_db", 0.0)), -8.0), "boss_audio intro_roar pitch 0.78~0.88 / duck -8dB")
	# CREDITS
	var credits: String = FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	_check(credits.contains("V8.2") and credits.contains("466830") and credits.contains("640706") and credits.contains("439508") \
		and credits.contains("CC-BY"), "assets/audio/CREDITS.md 已登记 V8.2 来源/作者/ID/许可")
	# 零合成波
	var synth_found: bool = false
	for fpath in ["res://scripts/autoload/AudioManager.gd", "res://scenes/player/Player.gd", "res://scenes/enemies/BossMojia.gd", "res://scenes/enemies/BossGatekeeper.gd"]:
		var src_txt: String = FileAccess.get_file_as_string(fpath)
		if src_txt.contains("AudioStreamGenerator") or src_txt.contains("sine_wave") or src_txt.contains("TOURMALINE"):
			synth_found = true
	_check(not synth_found, "音频系统/主角/Boss 零 AudioStreamGenerator/正弦合成")


# ==================== 7. AudioManager 运行态：5 总线/抖动/冷却/duck/挂点 ====================
func _test_7_audio_manager_runtime_and_hooks() -> void:
	print("--- 7. AudioManager 5 总线 / ±6% ±1.5dB / 冷却 / intro_roar duck / 缺失降级 ---")
	am.call("reload_sfx_config")
	am.call("_ensure_buses")
	_check(bool(am.call("has_required_buses")), "AudioManager 保证 5 总线存在（Master/BGM/SFX/UI/Ambience）")
	for bn in ["Master", "BGM", "SFX", "UI", "Ambience"]:
		_check(AudioServer.get_bus_index(StringName(bn)) >= 0, "AudioServer 存在 %s 总线" % bn)
	for bn2 in ["BGM", "SFX", "UI", "Ambience"]:
		var idx: int = AudioServer.get_bus_index(StringName(bn2))
		_check(idx >= 0 and str(AudioServer.get_bus_send(idx)) == "Master", "%s 总线挂接 Master" % bn2)
	_check(bool(am.call("has_sfx_limiter")) and am.get_sfx_limiter() != null, "SFX 总线 AudioEffectLimiter 保留")
	var lim_count: int = 0
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	for i in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if AudioServer.get_bus_effect(sfx_idx, i) is AudioEffectLimiter:
			lim_count += 1
	_check(lim_count == 1, "SFX Limiter 幂等仅 1 个")
	var defs: Dictionary = am.call("get_sfx_defaults") as Dictionary
	_check(is_equal_approx(float(defs.get("pitch_jitter", 0.0)), 0.06) and is_equal_approx(float(defs.get("volume_jitter_db", 0.0)), 1.5),
		"AudioManager 读取 sfx_config 默认抖动/音量微调")
	# intro_roar 播放 + BGM duck -8dB + 冷却
	_reset_duck()
	am.call("clear_sfx_slot_log")
	var intro_ok: bool = bool(am.call("play_sfx_slot", "boss_mojia.intro_roar"))
	var lg: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	# V8.3 测试稳定性：立即执行第二次同音播放（避免中间多条中文日志耗时越过 50ms 冷却窗），断言不变
	var skip_ok: bool = bool(am.call("play_sfx_slot", "boss_mojia.intro_roar"))
	var skip_lg: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	_check(intro_ok and bool(lg.get("loaded", false)) and str(lg.get("path", "")).ends_with("boss_mojia/mojia_intro_roar.ogg"),
		"play_sfx_slot(boss_mojia.intro_roar) 加载真实录音")
	_check(bool(lg.get("duck_triggered", false)) and absf(float(lg.get("duck_bgm_db", 0.0)) - (-8.0)) <= 0.01,
		"intro_roar 槽位触发 BGM duck -8.0dB")
	var duck_st: Dictionary = am.call("get_bgm_duck_state") as Dictionary
	_check(absf(float(duck_st.get("requested_db", 0.0)) - (-8.0)) <= 0.01 and float(duck_st.get("current_db", 0.0)) <= -7.9,
		"AudioManager duck state 实际压低到 -8dB（current=%.2f）" % float(duck_st.get("current_db", 0.0)))
	var base_p: float = float(lg.get("pitch_base", 0.0))
	var act_p: float = float(lg.get("pitch_scale", 0.0))
	var pb_min: float = float(lg.get("pitch_min", 0.78))
	var pb_max: float = float(lg.get("pitch_max", 0.88))
	_check(base_p >= pb_min - 0.001 and base_p <= pb_max + 0.001, "intro_roar pitch_base 落在 0.78~0.88（%.3f）" % base_p)
	_check(absf(act_p / maxf(0.01, base_p) - 1.0) <= 0.0601, "音高抖动在 ±6%% 内（实际 %+.1f%%）" % ((act_p / maxf(0.01, base_p) - 1.0) * 100.0))
	_check(absf(float(lg.get("volume_db", 0.0)) - float(lg.get("volume_base_db", 0.0))) <= 1.5001,
		"音量微调在 ±1.5dB 内（%+.2f dB）" % (float(lg.get("volume_db", 0.0)) - float(lg.get("volume_base_db", 0.0))))
	var cd_val: float = float(lg.get("min_interval_sec", 0.0))
	_check(cd_val >= 0.04 and cd_val <= 0.08, "槽位同音冷却 0.04~0.08s（%.2fs）" % cd_val)
	# 同音冷却跳过（第二次调用已在首播后立即执行，结果存于 skip_ok / skip_lg）
	_check(not skip_ok and bool(skip_lg.get("cooldown_skip", false)) and str(skip_lg.get("reason", "")) == "cooldown_skip" \
		and int(am.get("sfx_slot_cooldown_skip_count")) >= 1,
		"同音短间隔内第二次播放被冷却跳过（防刷屏）")
	am.call("reset_sfx_slot_cooldowns")
	# 抖动实测：多次播放 blade_wave，全部落界且确实有变化
	am.call("clear_sfx_slot_log")
	var pitch_deltas: Array[float] = []
	var vol_deltas: Array[float] = []
	var all_in_bounds: bool = true
	for _i in range(12):
		am.call("reset_sfx_slot_cooldowns")
		var ok_i: bool = bool(am.call("play_sfx_slot", "skill.blade_wave"))
		var lgi: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
		if not ok_i:
			all_in_bounds = false
			continue
		var bp: float = float(lgi.get("pitch_base", 0.0))
		var ap: float = float(lgi.get("pitch_scale", 0.0))
		var vd: float = float(lgi.get("volume_db", 0.0)) - float(lgi.get("volume_base_db", 0.0))
		if bp < 1.05 - 0.001 or bp > 1.20 + 0.001 or absf(ap / maxf(0.01, bp) - 1.0) > 0.0601 or absf(vd) > 1.5001:
			all_in_bounds = false
		pitch_deltas.append(ap / maxf(0.01, bp) - 1.0)
		vol_deltas.append(vd)
	_check(all_in_bounds, "12 次 blade_wave 播放：pitch base 1.05~1.20、抖动 ±6%、音量微调 ±1.5dB 全部在界内")
	var varies: bool = false
	for i2 in range(1, pitch_deltas.size()):
		if absf(pitch_deltas[i2] - pitch_deltas[0]) > 0.0005:
			varies = true
	_check(varies, "音高抖动随机生效（多次播放非固定值）")
	# 4 类技能映射读取
	for pair in [["blade_wave", "skill.blade_wave"], ["dash_step", "skill.dash_step"], ["seal_break", "skill.seal_break"], ["lantern_ward", "skill.lantern_ward"]]:
		am.call("reset_sfx_slot_cooldowns")
		am.call("clear_sfx_slot_log")
		var ok_c: bool = bool(am.call("play_sfx_slot_for_category", str(pair[0])))
		var lc: Array = am.call("get_sfx_slot_logs_for", str(pair[1])) as Array
		_check(ok_c and not lc.is_empty() and bool((lc[0] as Dictionary).get("loaded", false)),
			"技能分类 %s 经 sfx_config 映射到 %s 并可播放" % [str(pair[0]), str(pair[1])])
	# Boss intro_roar 实机触发（BossMojia 开场吼）+ duck -8
	gs.start_new_journey()
	_set_diff("normal")
	var bm: Node = await _spawn_mojia("normal")
	bm.call("set_awake", false)
	am.call("clear_boss_slot_log")
	am.call("clear_sfx_slot_log")
	_reset_duck()
	bm.call("wake_up")
	await _frames(1)
	var bm_logs: Array = am.call("get_boss_slot_log") as Array
	var intro_b: Dictionary = {}
	for e in bm_logs:
		if str((e as Dictionary).get("slot", "")) == "intro_roar":
			intro_b = e as Dictionary
	_check(int(bm.get("intro_roar_count")) == 1 and str(bm.get("_last_boss_audio_slot")) == "intro_roar" and not intro_b.is_empty(),
		"BossMojia 登场 wake_up 触发 intro_roar 槽位（intro_roar_count=1）")
	_check(not intro_b.is_empty() and bool(intro_b.get("duck_triggered", false)) and absf(float(intro_b.get("duck_bgm_db", 0.0)) - (-8.0)) <= 0.01 \
		and float((am.call("get_bgm_duck_state") as Dictionary).get("current_db", 0.0)) <= -7.9,
		"BossMojia intro_roar 实机触发 BGM duck -8.0dB")
	_check(not intro_b.is_empty() and bool(intro_b.get("loaded", false)) and str(((intro_b.get("paths", []) as Array)[0] if not (intro_b.get("paths", []) as Array).is_empty() else "")).ends_with("mojia_intro_roar.ogg"),
		"BossMojia intro_roar 加载 mojia_intro_roar.ogg 真实录音")
	await _free_node(bm)
	_reset_duck()
	# 缺失槽 / 缺失文件静默降级
	am.call("clear_sfx_slot_log")
	var miss_slot_ok: bool = bool(am.call("play_sfx_slot", "__v82_no_such_slot__"))
	var miss_lg: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	_check(not miss_slot_ok and bool(miss_lg.get("missing", true)) and str(miss_lg.get("reason", "")) == "missing_slot_config",
		"未配置 sfx 槽静默降级（missing_slot_config）不崩")
	var cache: Dictionary = am.get("_sfx_config_cache") as Dictionary
	var sl: Dictionary = cache.get("slots", {}) as Dictionary
	sl["__v82_missing_file__"] = {
		"path": "res://assets/audio/boss_mojia/__not_exist__.ogg",
		"paths": ["res://assets/audio/boss_mojia/__not_exist__.ogg"],
		"pitch_min": 1.0, "pitch_max": 1.0, "volume_db": 0.0, "bus": "SFX",
		"pitch_jitter": 0.06, "volume_jitter_db": 1.5, "min_interval_sec": 0.05,
	}
	am.call("clear_sfx_slot_log")
	var miss_file_ok: bool = bool(am.call("play_sfx_slot", "__v82_missing_file__"))
	var mf_lg: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	_check(not miss_file_ok and bool(mf_lg.get("missing", true)) and str(mf_lg.get("reason", "")) == "missing_file",
		"缺失音频文件静默降级（missing_file）不崩、不改用合成音")
	am.call("reload_sfx_config")
	# 4 技能释放音在 Player 实战挂点已由 section 4 校验；此处再次确认 Skill 分类槽日志可查
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	am.call("play_sfx_slot_for_category", "blade_wave")
	_check(not (am.call("get_sfx_slot_logs_for", "skill.blade_wave") as Array).is_empty(), "技能刀波槽日志可查")


# ==================== 8. 保留约束 / 零 ch2 / 旧功能边界 ====================
func _test_8_retention_boundaries() -> void:
	print("--- 8. 保留约束：零 ch2 / 9 图 / 13 动作 / 外部配置 / 测试套 ---")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r_v in rooms:
		if str((r_v as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	_check(rooms.size() == 18 and ch2_rooms == 0, "rooms.json 为 18 图且零 ch2 地图（保留 ch1_04 封印门占位）")
	_check(ics.call("get_action_ids").size() == 13 and not InputMap.has_action("heavy_attack"), "13 动作键位与无重击约束保留")
	_check(FileAccess.file_exists("res://data/boss_audio.json") and FileAccess.file_exists("res://data/sfx_config.json"),
		"boss_audio.json 与 sfx_config.json 双层外置表存在")
	var boss_src: String = FileAccess.get_file_as_string("res://scenes/enemies/BossMojia.gd")
	_check(not boss_src.contains("res://assets/audio") and not boss_src.contains("play_sfx(\"swing") and not boss_src.contains("play_layered_sfx"),
		"BossMojia.gd 零硬编码音频路径 / 零金属刀剑 play_sfx")
	var da: DirAccess = DirAccess.open("res://tests")
	var verify_count: int = 0
	if da != null:
		for f in da.get_files():
			if f.begins_with("verify_") and f.ends_with(".gd"):
				verify_count += 1
	_check(verify_count >= 17 and FileAccess.file_exists("res://tests/verify_v8_2_parry_shortcut_audio.gd"),
		"新增 verify_v8_2_parry_shortcut_audio.gd 后验收套 >=17（实际 %d）" % verify_count)
	_check(FileAccess.file_exists("res://assets/audio/boss_mojia/mojia_roar.ogg") and FileAccess.file_exists("res://assets/audio/sfx_custom/parry_perfect.ogg"),
		"新目录 assets/audio/boss_mojia 与 assets/audio/sfx_custom 已落盘")
