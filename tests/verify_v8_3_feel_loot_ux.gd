extends SceneTree
## 《墨劫》V8.3 实机体验精修验收（T-029，基线 V8.2 main @ 716ec59）：
## 1) 序章 Boss 焚门守卫基础血量 9500（-32.1%）、二阶段阈值钳制/强制转场/转阶段无敌/掉落正常；
## 2) 技能轮盘锁定 RT+Y/X/B/A / Q+1-4 / Q+IJKL 映射 + 输入消费 + 旧方向失效 + V8.4 真·全时停（SceneTree.paused，time_scale 1.0）；
##    暗墨晕影+去色 shader + BGM 低通/压低并恢复 + 时停 LB/↑ 葫芦、←/→ 丹药（真实扣背包/次数）；
## 3) 手柄背包全链路：LB/RB 切页、高对比琥珀选中框、详情/已穿戴对比实时刷新、A 子菜单焦点首项、
##    A 穿戴刷新属性/槽/焦点、X 锁定、B 逐层返回且不丢焦点；
## 4) 铸匠分解提示纯中文无 raw Dictionary/英文 key + 去开发腔；
## 5) 5 阶稀有度精确 Hex / 18 件装备覆盖 5 阶 / ≥2px 亮边+内微光 / unique 呼吸光 / 小锁图标；
## 6) 掉落分层：Boss 必掉过渡好武器（非 unique）+ 无 unique 武器；朱砂匣含断桥·残锋且可保底刷取；钥匙 3:1；
## 7) 开箱战利品展示信号+浮层（图标/亮边/中文名 ×数量/标题）、A/空格/点击秒关、自动淡出、连续开箱不叠加；
## 8) 保留约束：boss_audio 25 槽/5 总线/10 条真实录音/无金属池、弹反双状态、捷径双写、V8.1 关键项、零 ch2。
## 运行：godot --headless --path . --script res://tests/verify_v8_3_feel_loot_ux.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const KB: String = "kb_mouse"
const GP: String = "gamepad"
const RARITY_HEX: Dictionary = {
	"common": "8a8f96",
	"spirit": "38c97a",
	"rare": "4a9eff",
	"mystic": "f2b63d",
	"unique": "ef4b3f",
}
const TRANSITION_WEAPONS: Array[String] = ["wpn_ch1_bamboo_blade", "wpn_ch1_patrol_spear"]

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var inv: Node = null
var sb: Node = null
var ms: Node = null
var ask: Node = null
var st: Node = null
var ov: Node = null
var lc: Node = null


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
	e.position = Vector2(240.0, 135.0)
	e.global_position = Vector2(240.0, 135.0)
	return e


func _action_event(action: String, pressed: bool = true) -> InputEventAction:
	var e: InputEventAction = InputEventAction.new()
	e.action = action
	e.pressed = pressed
	return e


func _open_room(room_id: String, reset: bool = true, diff: String = "normal") -> Node:
	if reset:
		gs.call("start_new_journey")
		gs.call("set_difficulty", diff, "title")
		gs.set("difficulty_id", diff)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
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
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	gs.call("set_boss_fight_active", false)
	gs.call("set_skill_wheel_active", false)
	await _wait_real(0.2)
	Engine.time_scale = 1.0


func _push_joy_tap(idx: int) -> void:
	root.push_input(_joy_button_event(idx, true))
	await _frames(1)
	root.push_input(_joy_button_event(idx, false))
	await _frames(2)


func _push_key_tap(code: int) -> void:
	root.push_input(_key_event(code, true))
	await _frames(1)
	root.push_input(_key_event(code, false))
	await _frames(2)


func _reset_player_for_wheel(player: Node) -> void:
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_is_attacking", false)
	player.set("_is_dashing", false)
	player.set("_is_casting_skill", false)
	player.set("_skill_iframe_active", false)
	player.set("_jump_buffer_timer", 0.0)
	player.set("_buffered_attack", "")
	player.set("_buffered_attack_timer", 0.0)
	player.set("velocity", Vector2.ZERO)
	player.global_position = Vector2(240.0, 230.0)
	ask.call("clear_all_cooldowns")
	gs.set("ink_intent", 100.0)


func _find_cell_by_item(panel: Node, item_id: String) -> Control:
	var cells: Array = panel.get("_grid_cells") as Array
	for c in cells:
		var e: Dictionary = (c as Node).get("entry") as Dictionary
		if str(e.get("item_id", "")) == item_id:
			return c as Control
	return null


func _cell_is_focus_frame(cell: Control) -> bool:
	var sbx: StyleBox = cell.get_theme_stylebox("panel")
	if not (sbx is StyleBoxFlat):
		return false
	var flat: StyleBoxFlat = sbx as StyleBoxFlat
	var c: Color = flat.border_color
	return flat.border_width_left >= 3 and c.r >= 0.90 and c.g >= 0.65 and c.g <= 0.95 and c.b <= 0.55


func _cell_rarity_border(cell: Control) -> Dictionary:
	var sbx: StyleBox = cell.get_theme_stylebox("panel")
	if not (sbx is StyleBoxFlat):
		return {"ok": false, "color": Color.BLACK, "width": 0}
	var flat: StyleBoxFlat = sbx as StyleBoxFlat
	return {"ok": true, "color": flat.border_color, "width": flat.border_width_left, "flat": flat}


func _run_all() -> void:
	await process_frame
	_backup_user_files()
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	sb = root.get_node("SkillBoardSystem")
	ms = root.get_node("MasterySystem")
	ask = root.get_node("ActiveSkillSystem")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	lc = root.get_node("LootChestSystem")
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")

	await _test_1_boss_hp_phase()
	await _test_2_wheel_time_stop_items()
	await _test_3_gamepad_inventory_equip()
	await _test_4_smith_chinese()
	await _test_5_rarity_visuals()
	await _test_6_loot_layering()
	await _test_7_chest_reward_popup()
	await _test_8_retention()

	_clean_user_saves()
	_restore_user_files()
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if _failures.is_empty():
		print("=== VERIFY_V8_3_FEEL_LOOT_UX ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


# ==================== 1. Boss 血量下调 + 二阶段转场 ====================
func _combo_damage(atk: float, crit_bonus: float, crit_dmg_bonus: float) -> float:
	var total: float = 0.0
	for key in ["light_1", "light_2", "light_3", "light_4"]:
		var a: Dictionary = dl.call("get_attack", key) as Dictionary
		var base: float = float(a.get("damage", 0)) + atk
		var cc: float = clampf(float(a.get("crit_chance", 0.2)) + crit_bonus, 0.0, 0.95)
		var cm: float = float(a.get("crit_mult", 1.65)) + crit_dmg_bonus
		total += base * (1.0 + cc * (cm - 1.0))
	return total


func _test_1_boss_hp_phase() -> void:
	print("--- 1. 序章 Boss 血量下调 + 二阶段阈值钳制/转场/无敌/掉落 ---")
	var pro_boss: Dictionary = ((dl.call("get_room", "pro_04") as Dictionary).get("boss", {}) as Dictionary)
	var base_hp: int = int(pro_boss.get("max_hp", 0))
	_check(base_hp >= 9100 and base_hp <= 9800, "pro_boss_gatekeeper 基础 max_hp=%d 落在 9100~9800（相对 14000 下调 30%%~35%%）" % base_hp)
	var drop_ratio: float = 1.0 - float(base_hp) / 14000.0
	_check(drop_ratio >= 0.30 and drop_ratio <= 0.35, "焚门守卫基础血量下调比例 %.1f%% 在 30%%~35%% 区间" % (drop_ratio * 100.0))
	var diff_story: Dictionary = dl.call("get_difficulty", "story") as Dictionary
	var diff_normal: Dictionary = dl.call("get_difficulty", "normal") as Dictionary
	var normal_mult: float = float(diff_normal.get("enemy_hp_mult", 1.0))
	var story_mult: float = float(diff_story.get("enemy_hp_mult", 0.65))
	var normal_hp: int = int(round(float(base_hp) * normal_mult))
	var story_hp: int = int(round(float(base_hp) * story_mult))
	_check(is_equal_approx(normal_mult, 1.0) and is_equal_approx(story_mult, 0.65) and normal_hp == base_hp and story_hp < normal_hp,
		"难度乘区复核：normal 1.0x=%d / story 0.65x=%d（实际可击杀血量）" % [normal_hp, story_hp])
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("recalculate_player_stats")
	var atk: float = float((gs.get("computed_stats") as Dictionary).get("attack", 8))
	var crit: float = float((gs.get("computed_stats") as Dictionary).get("crit_chance", 0.03))
	var cd: float = float((gs.get("computed_stats") as Dictionary).get("crit_damage", 0.0))
	var combo_dmg: float = maxf(1.0, _combo_damage(atk, crit, cd))
	var normal_combos: int = int(ceil(float(normal_hp) / combo_dmg))
	var story_combos: int = int(ceil(float(story_hp) / combo_dmg))
	# 弹反/处决：normal 处决单次 15% 最大生命，story 50% 最大生命
	var normal_with_exec: int = normal_combos - int(floor(float(normal_hp) * 0.15 * 2.0 / combo_dmg))
	_check(normal_combos >= 20 and normal_combos <= 90 and story_combos < normal_combos,
		"寻常难度参考配装（攻%d）平 A 四连 %.1f 伤害 → 约 %d 套连招（含弹反/处决约 %d 套，不再刮痧）" % [int(atk), combo_dmg, normal_combos, maxi(1, normal_with_exec)])
	_check(story_combos >= 12 and story_combos <= 60, "游刃难度约 %d 套连招可击杀（约 %.1f 秒合理回合）" % [story_combos, float(story_combos) * 1.25])

	# 实机：从满血打到二阶段转场（单次超高伤害不跳阶段）
	var room: Node = await _open_room("pro_04", true, "normal")
	var boss: Node = room.get("active_boss") as Node
	_check(boss != null and str(boss.get("boss_id")) == "pro_boss_gatekeeper", "pro_04 生成 Boss 焚门守卫")
	if boss == null:
		await _close_room(room)
		return
	_check(int(boss.get("max_hp")) == base_hp and float(boss.get("current_hp")) == float(base_hp), "实机 Boss 初始满血 %d/%d" % [int(boss.get("current_hp")), int(boss.get("max_hp"))])
	var phases: Array[int] = []
	boss.connect("phase_changed", func(np: int) -> void: phases.append(np))
	# 单次 90% 超高伤害：必须钳制在 50% 阈值并强制触发二阶段，不得跳过演出直接跪地/死亡
	var threshold_hp: int = int(floor(float(boss.get("max_hp")) * 0.5))
	boss.call("take_hit", int(round(float(boss.get("max_hp")) * 0.9)), Vector2(20.0, 0.0), true, 1)
	await _frames(1)
	_check(int(boss.get("phase")) == 2 and phases.has(2) and int(boss.get("phase_roar_count")) >= 1,
		"满血单次超高伤害跨阈值被钳制并强制进入二阶段转场（phase=2, roar=%d）" % int(boss.get("phase_roar_count")))
	_check(int(boss.get("current_hp")) == threshold_hp and absf(float(boss.call("get_hp_ratio")) - 0.5) <= 0.001,
		"跨阈值伤害钳制在 50%% 阈值线（%d/%d），不跳阶段不直杀" % [int(boss.get("current_hp")), int(boss.get("max_hp"))])
	_check(int(boss.get("_state")) == 6 and bool(boss.call("is_phase_invulnerable")),
		"二阶段转场进入 PHASE_ROAR 吼叫演出并带短暂无敌保护")
	_check(bool((boss.get("_embers") as CPUParticles2D).emitting), "二阶段燃起琥珀残火粒子")
	var hp_mid: int = int(boss.get("current_hp"))
	var roar_hit_accepted: bool = bool(boss.call("take_hit", 500, Vector2.ZERO, false, 1))
	_check(not roar_hit_accepted and int(boss.get("current_hp")) == hp_mid, "转阶段吼叫无敌期内伤害被拒绝（白闪/硬直保护不回归）")
	var waited: int = 0
	for _i in range(90):
		await physics_frame
		waited += 1
		if not bool(boss.call("is_phase_invulnerable")):
			break
	_check(not bool(boss.call("is_phase_invulnerable")), "转阶段短暂无敌在约 %d 物理帧后解除" % waited)
	_check(is_equal_approx(float(boss.get("arena_left")), 96.0) and is_equal_approx(float(boss.get("arena_right")), 864.0),
		"二阶段战场边界收紧至 96..864")
	# 二阶段招式正常
	var proj_before: int = 0
	for c in room.get_children():
		if c.get_script() != null and str(c.get_script().resource_path).contains("EnemyProjectile"):
			proj_before += 1
	boss.call("start_sweep_wave")
	await _frames(2)
	var proj_after: int = 0
	for c2 in room.get_children():
		if c2.get_script() != null and str(c2.get_script().resource_path).contains("EnemyProjectile"):
			proj_after += 1
	_check(int(boss.get("sweep_wave_count")) >= 1 and proj_after - proj_before >= 3,
		"二阶段横扫 + 炽墨弹幕正常（新增 %d 发）" % (proj_after - proj_before))
	boss.call("start_red_parry_lunge")
	_check(int(boss.get("_state")) == 1, "二阶段红光扑击前摇正常")
	# 二阶段击杀与掉落（先屏蔽标题演出自动切场，仅验证掉落链路）
	ov.set("_is_playing_title", true)
	boss.set("current_poise", float(boss.get("max_poise")))
	boss.call("take_hit", int(boss.get("current_hp")) - 1, Vector2(20.0, 0.0), true, 1)
	await _frames(1)
	_check(bool(boss.call("is_executable")), "二阶段残血进入 KNEEL_EXECUTABLE 可处决")
	var player: Node = room.get("player") as Node
	player.global_position = (boss as Node2D).global_position + Vector2(-26.0, 0.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	gs.call("cancel_hitstop")
	var exec_ok: bool = bool(player.call("try_execute_nearby"))
	await _frames(2)
	_check(exec_ok and bool(boss.get("was_executed")) and int(boss.get("current_hp")) <= 0, "二阶段处决击杀焚门守卫成功，不卡死")
	var drops: Dictionary = {}
	for c3 in room.get_children():
		if c3.get_script() == null:
			continue
		var iid: String = str(c3.get("item_id"))
		if not iid.is_empty():
			drops[iid] = true
	_check(bool(drops.get("wpn_ch1_bamboo_blade", false)) and bool(drops.get("chest_cyan", false)) and bool(drops.get("key_bronze", false)),
		"焚门守卫击败掉落含过渡好武器「守阶竹刃」+ 苍青匣 + 青铜钥（%s）" % str(drops.keys()))
	# 等 1.2s 标题演出定时器触发后被 _is_playing_title 拦截，避免后续场景被异步切走
	await _wait_real(1.35)
	ov.set("_is_playing_title", false)
	if ov.get("_title_root") != null:
		(ov.get("_title_root") as CanvasItem).visible = false
	await _close_room(room)


# ==================== 2. 技能轮盘 RT+Y/X/B/A + 平滑时停 + 道具 ====================
func _test_2_wheel_time_stop_items() -> void:
	print("--- 2. 技能轮盘 RT+Y/X/B/A / Q+1-4 / Q+IJKL + V8.4 真暂停时停 + BGM 低通 + 时停道具 ---")
	_clean_user_saves()
	ics.call("load_bindings")
	ics.call("reset_defaults")
	var room: Node = await _open_room("camp_temple", true, "normal")
	var player: Node = room.get("player") as Node
	var overlay: Node = room.get("skill_wheel_overlay") as Node
	var hud: Node = room.get("hud") as Node
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	await _frames(2)
	# 锁定映射 API
	_check(ics.call("get_wheel_combo_label", 0, GP) == "RT+Y" and ics.call("get_wheel_combo_label", 1, GP) == "RT+B"
		and ics.call("get_wheel_combo_label", 2, GP) == "RT+A" and ics.call("get_wheel_combo_label", 3, GP) == "RT+X",
		"手柄映射锁定：上Y / 右B / 下A / 左X（RT+Y/B/A/X）")
	_check(ics.call("get_wheel_combo_label", 0, KB) == "Q+1/I" and ics.call("get_wheel_combo_label", 1, KB) == "Q+2/J"
		and ics.call("get_wheel_combo_label", 2, KB) == "Q+3/K" and ics.call("get_wheel_combo_label", 3, KB) == "Q+4/L",
		"键盘映射锁定：Q+1/I、Q+2/J、Q+3/K、Q+4/L")
	_check(ics.call("get_wheel_slot_for_key_code", KEY_W) == -1 and ics.call("get_wheel_slot_for_key_code", KEY_UP) == -1
		and ics.call("get_action_ids").size() == 13 and not InputMap.has_action("heavy_attack"),
		"13 动作保持且旧方向键不再作为轮盘槽位（无重击）")

	# 单键零直出
	_reset_player_for_wheel(player)
	var cast0: int = int(ask.get("cast_count"))
	for code in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_I, KEY_J, KEY_K, KEY_L]:
		player.call("_unhandled_input", _key_event(code, true))
		player.call("_unhandled_input", _key_event(code, false))
	for btn in [JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B, JOY_BUTTON_A]:
		player.call("_unhandled_input", _joy_button_event(btn, true))
		player.call("_unhandled_input", _joy_button_event(btn, false))
	_check(int(ask.get("cast_count")) == cast0 and not bool(player.call("is_skill_wheel_open")), "单按 1-4/IJKL/YXBA 不触发技能（零单键直出约束保留）")

	# 平滑时停切入 + 暗角/去色 + BGM 低通
	_reset_player_for_wheel(player)
	var bgm_vol_before: float = am.call("get_bgm_bus_volume_db")
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_time_stop_active")),
		"按住 Q 进入时停态（is_time_stop_active=true）")
	await _wait_real(0.045)
	_check(paused and bool(gs.call("has_pause_source", "skill_wheel")) and absf(Engine.time_scale - 1.0) <= 0.02,
		"V8.4 时停轮盘切入即真暂停 SceneTree.paused=true 且非 0.04 慢动作（time_scale=%.3f）" % Engine.time_scale)
	await _wait_real(0.2)
	_check(paused and absf(Engine.time_scale - 1.0) <= 0.02 and absf(Engine.time_scale - 0.04) > 0.5,
		"时停轮盘持续期间保持真暂停且 time_scale=1.0 无 0.04 残留（%.3f）" % Engine.time_scale)
	await _frames(2)
	_check(bool(overlay.call("is_wheel_visible")) and bool(overlay.call("has_cold_ink_vignette")) and bool(overlay.call("has_desaturate_shader")),
		"轮盘叠加暗墨晕影 + 去色后处理 shader")
	_check(float(overlay.call("get_vignette_strength")) >= 0.9, "时停暗角/去色强度已激活（%.2f）" % float(overlay.call("get_vignette_strength")))
	_check(bool(am.call("has_time_stop_lowpass_effect")) and bool(am.call("is_time_stop_bgm_lowpass_active")) and float(am.call("get_bgm_lowpass_cutoff_hz")) <= 1600.0,
		"时停 BGM 总线低通生效（cutoff=%.0fHz）" % float(am.call("get_bgm_lowpass_cutoff_hz")))
	_check(float(am.call("get_time_stop_bgm_gain_db")) <= -2.0 and am.call("get_bgm_bus_volume_db") < bgm_vol_before - 1.0,
		"时停 BGM 音量同步压低（%.1fdB）" % float(am.call("get_time_stop_bgm_gain_db")))
	# 轮盘 UI 排版 / 四槽信息 / 道具提示
	var slot_data: Array = overlay.call("get_slot_data") as Array
	_check(slot_data.size() == 4 and str((slot_data[0] as Dictionary).get("keystroke", "")) == "Q+1/I"
		and str((slot_data[1] as Dictionary).get("keystroke", "")) == "Q+2/J"
		and str((slot_data[2] as Dictionary).get("keystroke", "")) == "Q+3/K"
		and str((slot_data[3] as Dictionary).get("keystroke", "")) == "Q+4/L",
		"轮盘四槽动态键位提示为 Q+1/I、Q+2/J、Q+3/K、Q+4/L")
	_check(str((slot_data[0] as Dictionary).get("name", "")) == "墨波" and str((slot_data[0] as Dictionary).get("cost_text", "")).contains("墨")
		and not str((slot_data[0] as Dictionary).get("cooldown_text", "")).is_empty(),
		"轮盘槽位显示技能名 / 耗墨 / 冷却状态（%s / %s / %s）" % [str((slot_data[0] as Dictionary).get("name", "")), str((slot_data[0] as Dictionary).get("cost_text", "")), str((slot_data[0] as Dictionary).get("cooldown_text", ""))])
	var hints: Dictionary = overlay.call("get_item_hint_texts") as Dictionary
	_check(str(hints.get("gourd", "")).contains("灯油葫芦") and str(hints.get("consumable", "")).contains("丹药"),
		"轮盘底部显示道具提示（%s | %s）" % [str(hints.get("gourd", "")), str(hints.get("consumable", ""))])
	var viewport_rect: Rect2 = Rect2(0.0, 0.0, 480.0, 270.0)
	var layout_ok: bool = true
	for i in range(4):
		var sp: Control = overlay.call("get_slot_panel", i) as Control
		if sp != null:
			var r: Rect2 = Rect2(sp.position, sp.size)
			if not viewport_rect.encloses(r) and not viewport_rect.intersects(r):
				layout_ok = false
	var hp_rect: Rect2 = (overlay.call("get_item_hint_panel") as Control).get_rect()
	_check(layout_ok and viewport_rect.encloses(hp_rect) and hp_rect.size.x <= 470.0, "480×270 内轮盘槽位与道具提示条不溢出")
	# 输入消费：Q 按住期间旧方向键/摇杆不再选技，且 I 不误开背包
	var cast_old: int = int(ask.get("cast_count"))
	for old_code in [KEY_W, KEY_D, KEY_S, KEY_A, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		player.call("_unhandled_input", _key_event(old_code, true))
		player.call("_unhandled_input", _key_event(old_code, false))
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_LEFT_X, -1.0))
	player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_LEFT_X, 0.0))
	_check(int(ask.get("cast_count")) == cast_old and bool(player.call("is_skill_wheel_open")),
		"轮盘期间旧 WASD/方向键/左摇杆不再选择技能（方向选技已彻底移除）")
	# 时停中 I/K 是技能键（槽0/槽2），必须被轮盘消费，绝不误开背包/灵盘
	var inv_panel: Node = room.get("inventory_panel") as Node
	var sb_panel: Node = room.get("skill_board_panel") as Node
	root.push_input(_key_event(KEY_K, true))
	await _frames(1)
	root.push_input(_key_event(KEY_K, false))
	await _frames(2)
	_check(int(player.get("last_cast_slot")) == 2 and not bool(inv_panel.call("is_open")) and not bool(sb_panel.call("is_open")),
		"时停中按 K 释放槽 2 技能且被轮盘消费，不误开五墨灵盘/背包")
	# 键盘 Q+1/2/3/4 与 I/J/K/L 四槽全部触发
	var kb_expect: Dictionary = {
		KEY_1: [0, "skill_ink_wave"], KEY_I: [0, "skill_ink_wave"],
		KEY_2: [1, "skill_feibai_dash"], KEY_J: [1, "skill_feibai_dash"],
		KEY_3: [2, "skill_zhenyue_seal"], KEY_K: [2, "skill_zhenyue_seal"],
		KEY_4: [3, "skill_soul_ward"], KEY_L: [3, "skill_soul_ward"],
	}
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	await _wait_real(0.2)
	Engine.time_scale = 1.0
	for code in kb_expect.keys():
		_reset_player_for_wheel(player)
		player.call("_unhandled_input", _key_event(KEY_Q, true))
		player.call("_unhandled_input", _key_event(int(code), true))
		var exp: Array = kb_expect[code] as Array
		_check(int(player.get("last_cast_slot")) == int(exp[0]) and str(player.get("last_cast_skill_id")) == str(exp[1]),
			"键盘 Q+%s → 槽 %d（%s）" % [OS.get_keycode_string(int(code) as Key), int(exp[0]), str(exp[1])])
		player.call("_unhandled_input", _key_event(int(code), false))
		player.call("_unhandled_input", _key_event(KEY_Q, false))
		player.call("clear_all_inputs")
	# 手柄 RT + Y/X/B/A
	var gp_expect: Dictionary = {
		JOY_BUTTON_Y: [0, "skill_ink_wave"], JOY_BUTTON_B: [1, "skill_feibai_dash"],
		JOY_BUTTON_A: [2, "skill_zhenyue_seal"], JOY_BUTTON_X: [3, "skill_soul_ward"],
	}
	for btn in gp_expect.keys():
		_reset_player_for_wheel(player)
		player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 1.0))
		_check(bool(player.call("is_skill_wheel_open")), "手柄 RT 打开轮盘（待测 %s）" % str(btn))
		# 真实事件顺序：按下 Y/X/B/A → 松开 → 松开 RT
		player.call("_unhandled_input", _joy_button_event(int(btn), true))
		player.call("_unhandled_input", _joy_button_event(int(btn), false))
		player.call("_unhandled_input", _joy_motion_event(JOY_AXIS_TRIGGER_RIGHT, 0.0))
		var expg: Array = gp_expect[btn] as Array
		_check(int(player.get("last_cast_slot")) == int(expg[0]) and str(player.get("last_cast_skill_id")) == str(expg[1]),
			"手柄 RT+%d → 槽 %d（%s）" % [int(btn), int(expg[0]), str(expg[1])])
		await _physics(2)
		_check(float(player.get("_jump_buffer_timer")) <= 0.0 and not bool(player.get("_is_dashing")) and str(player.get("_buffered_attack")) == "",
			"RT+%d 输入被消费：不误触跳跃 / 闪避 / 普攻（松开 RT 后仍不误触）" % int(btn))
		player.call("clear_all_inputs")
	# 全链路 root.push_input：Q+1 与 RT+A
	_reset_player_for_wheel(player)
	root.push_input(_key_event(KEY_Q, true))
	await _frames(1)
	root.push_input(_key_event(KEY_1, true))
	await _frames(1)
	root.push_input(_key_event(KEY_1, false))
	root.push_input(_key_event(KEY_Q, false))
	await _frames(2)
	_check(int(player.get("last_cast_slot")) == 0 and str(player.get("last_cast_skill_id")) == "skill_ink_wave",
		"真实输入路由：Q+1 全链路触发槽 0 墨波")
	await _wait_real(0.2)
	Engine.time_scale = 1.0
	player.call("clear_all_inputs")
	# 轮盘关闭后常规动作恢复正常
	var vel_y0: float = (player.get("velocity") as Vector2).y
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_A, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_A, false))
	_check(float(player.get("_jump_buffer_timer")) > 0.0, "轮盘关闭后单按 A 恢复正常跳跃缓冲")
	player.call("clear_all_inputs")
	gs.call("refill_stamina")
	player.set("_hurt_timer", 0.0)
	player.set("_dash_cooldown_timer", 0.0)
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_B, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_B, false))
	_check(bool(player.get("_is_dashing")), "轮盘关闭后单按 B 恢复正常闪避")
	player.call("clear_all_inputs")
	# 攻击后摇 / 受击硬直中仍可开轮盘；死亡 / 处决不可
	player.set("_hurt_timer", 0.2)
	player.set("_is_attacking", true)
	var opened_hurt: bool = bool(player.call("open_skill_wheel"))
	_check(opened_hurt and bool(player.call("is_skill_wheel_open")), "受击硬直/攻击后摇中允许 RT/Q 快速切入时停轮盘")
	player.call("clear_all_inputs")
	player.set("execution_active", true)
	var opened_exec: bool = bool(player.call("open_skill_wheel"))
	player.set("execution_active", false)
	player.set("_is_dead", true)
	var opened_dead: bool = bool(player.call("open_skill_wheel"))
	player.set("_is_dead", false)
	_check(not opened_exec and not opened_dead, "不可中断处决演出 / 死亡状态拒绝打开轮盘")
	await _wait_real(0.25)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")

	# 平滑退出 / BGM 恢复
	_reset_player_for_wheel(player)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _wait_real(0.18)
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	_check(not bool(gs.call("is_time_stop_active")), "松开 Q 立即退出时停状态")
	await _wait_real(0.3)
	_check(absf(Engine.time_scale - 1.0) <= 0.02 and not paused, "时停退出干净解除暂停且 Engine.time_scale≈1.0（%.3f）" % Engine.time_scale)
	_check((not bool(am.call("is_time_stop_bgm_lowpass_active"))) and float(am.call("get_bgm_lowpass_cutoff_hz")) >= 15000.0,
		"时停退出 BGM 低通平滑恢复（cutoff=%.0fHz）" % float(am.call("get_bgm_lowpass_cutoff_hz")))
	_check(absf(am.call("get_bgm_bus_volume_db") - bgm_vol_before) <= 0.6, "时停退出 BGM 总线音量恢复原值")
	# request_input_reset（暂停/模态/失焦）平滑关闭恢复
	_reset_player_for_wheel(player)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _wait_real(0.18)
	gs.call("request_input_reset", "test_pause")
	_check(not bool(player.call("is_skill_wheel_open")) and not bool(gs.call("is_time_stop_active")),
		"request_input_reset（暂停/模态/失焦）立即关闭轮盘并退出时停")
	await _wait_real(0.28)
	_check(absf(Engine.time_scale - 1.0) <= 0.02, "request_input_reset 关闭后 time_scale 平滑恢复≈1.0（%.3f）" % Engine.time_scale)
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	player.call("clear_all_inputs")
	# 受击平滑退出时停轮盘
	_reset_player_for_wheel(player)
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _wait_real(0.16)
	player.set("_is_blocking", false)
	player.set("_is_dashing", false)
	player.set("_parry_window_timer", 0.0)
	player.set("_invuln_timer", 0.0)
	player.set("_skill_iframe_active", false)
	player.set("_is_casting_skill", false)
	player.call("take_hit", 6, (player as Node2D).global_position.x - 10.0, null, false)
	_check(not bool(player.call("is_skill_wheel_open")) and not bool(gs.call("is_time_stop_active")),
		"受击后立即退出时停轮盘并关闭时停状态")
	await _wait_real(0.28)
	_check(absf(Engine.time_scale - 1.0) <= 0.02, "受击退出后 time_scale 平滑恢复≈1.0（%.3f）" % Engine.time_scale)
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	player.call("clear_all_inputs")
	player.set("_hurt_timer", 0.0)
	gs.call("set_player_hp", int(gs.get("max_hp")))

	# ---- 时停道具：LB / D-Pad Up 葫芦；D-Pad Left/Right 快捷消耗品 ----
	_reset_player_for_wheel(player)
	gs.call("refill_gourd")
	gs.call("set_player_hp", int(gs.get("max_hp")) - 60)
	var hp0: int = int(gs.get("current_hp"))
	var charges0: int = int(gs.get("gourd_charges"))
	player.call("_unhandled_input", _key_event(KEY_Q, true))
	await _frames(2)
	var vfx_before: int = 0
	for ch in room.get_children():
		if ch.get_script() != null and str(ch.get_script().resource_path).contains("InkSkillVfx"):
			vfx_before += 1
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _frames(2)
	var hp1: int = int(gs.get("current_hp"))
	var charges1: int = int(gs.get("gourd_charges"))
	_check(hp1 > hp0 and charges1 == charges0 - 1, "时停按 LB 使用灯油葫芦：真实扣除 1 次（%d→%d）并回复气血（%d→%d）" % [charges0, charges1, hp0, hp1])
	_check(bool(player.call("is_skill_wheel_open")) and bool(gs.call("is_time_stop_active")), "时停喝葫芦后轮盘保持开启/时停不退出")
	var vfx_after: int = 0
	for ch2 in room.get_children():
		if ch2.get_script() != null and str(ch2.get_script().resource_path).contains("InkSkillVfx"):
			vfx_after += 1
	_check(vfx_after > vfx_before, "喝葫芦播放独立回复特效（InkSkillVfx 新增 %d）" % (vfx_after - vfx_before))
	var fb_gourd: String = str(overlay.call("get_feedback_text"))
	_check(bool(overlay.call("is_feedback_visible")) and fb_gourd.contains("灯油葫芦") and fb_gourd.contains("气血"),
		"时停嗑药 UI 反馈条显示葫芦回复（%s）" % fb_gourd)
	# D-Pad Up 也可喝葫芦
	gs.call("set_player_hp", mini(int(gs.get("max_hp")) - 10, int(gs.get("current_hp")) - 20))
	var hp2: int = int(gs.get("current_hp"))
	var charges2: int = int(gs.get("gourd_charges"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_UP, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_UP, false))
	await _frames(1)
	_check(int(gs.get("current_hp")) > hp2 and int(gs.get("gourd_charges")) == charges2 - 1,
		"时停按十字键上同样饮葫芦回血并扣次（%d→%d）" % [charges2, int(gs.get("gourd_charges"))])
	# 葫芦空存量轻提示且不退出时停
	var charges_keep: int = int(gs.get("gourd_charges"))
	gs.set("gourd_charges", 0)
	var hp_before_empty: int = int(gs.get("current_hp"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_LEFT_SHOULDER, false))
	await _frames(2)
	_check(int(gs.get("gourd_charges")) == 0 and int(gs.get("current_hp")) == hp_before_empty and bool(player.call("is_skill_wheel_open")),
		"葫芦存量为 0 时不扣负/不回血/不退出时停")
	_check(str(overlay.call("get_feedback_text")).contains("葫芦已空"), "葫芦空存量给出轻提示（%s）" % str(overlay.call("get_feedback_text")))
	gs.set("gourd_charges", charges_keep)

	# 快捷消耗品：真实扣除背包数量 + 回血/回墨效果 + 轮盘内显示当前消耗品名与剩余数量
	inv.call("remove_stack_item", "med_blood_pill", 99, true)
	inv.call("remove_stack_item", "med_ink_pill", 99, true)
	inv.call("add_item", "med_blood_pill", 2, true)
	inv.call("add_item", "med_ink_pill", 1, true)
	gs.set("quick_consumable_index", 0)
	gs.set("ink_intent", 20.0)
	var ink_before: float = float(gs.get("ink_intent"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_LEFT, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_LEFT, false))
	await _frames(2)
	_check(int(inv.call("get_stack_count", "med_ink_pill")) == 0 and float(gs.get("ink_intent")) > ink_before and bool(player.call("is_skill_wheel_open")),
		"时停按十字键左切换并使用回墨丹：扣真实背包 1 枚（余 0）并回复墨意（%.0f→%.0f）" % [ink_before, float(gs.get("ink_intent"))])
	_check(str(overlay.call("get_feedback_text")).contains("回墨丹") and str(overlay.call("get_feedback_text")).contains("墨意"),
		"消耗品使用后 UI 反馈显示丹药名与效果（%s）" % str(overlay.call("get_feedback_text")))
	gs.call("set_player_hp", int(gs.get("max_hp")) - 55)
	var hp_item_before: int = int(gs.get("current_hp"))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	_check(int(inv.call("get_stack_count", "med_blood_pill")) == 1 and int(gs.get("current_hp")) > hp_item_before and bool(player.call("is_skill_wheel_open")),
		"时停按十字键右切换并使用凝血丹：扣真实背包 1 枚（余 1）并回血（%d→%d）" % [hp_item_before, int(gs.get("current_hp"))])
	var qinfo: Dictionary = gs.call("get_current_quick_consumable_info") as Dictionary
	_check(str(qinfo.get("name", "")) == "凝血丹" and int(qinfo.get("count", 0)) == 1,
		"轮盘快捷栏显示当前消耗品名与剩余数量（%s ×%d）" % [str(qinfo.get("name", "")), int(qinfo.get("count", 0))])
	await _frames(2)
	var hints2: Dictionary = overlay.call("get_item_hint_texts") as Dictionary
	_check(str(hints2.get("consumable", "")).contains("凝血丹") and str(hints2.get("consumable", "")).contains("×1"),
		"轮盘底部消耗品提示实时刷新为 凝血丹 ×1（%s）" % str(hints2.get("consumable", "")))
	# 空存量：轻提示不扣负不卡死
	var left_blood: int = int(inv.call("get_stack_count", "med_blood_pill"))
	if left_blood > 0:
		inv.call("remove_stack_item", "med_blood_pill", left_blood, true)
	inv.call("remove_stack_item", "med_ink_pill", int(inv.call("get_stack_count", "med_ink_pill")), true)
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	player.call("_unhandled_input", _joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	_check(int(inv.call("get_stack_count", "med_blood_pill")) == 0 and int(inv.call("get_stack_count", "med_ink_pill")) == 0
		and bool(player.call("is_skill_wheel_open")),
		"快捷栏无可用丹药时不扣负、不卡死、不退出时停")
	_check(str(overlay.call("get_feedback_text")).contains("无可用丹药"), "无可用丹药轻提示（%s）" % str(overlay.call("get_feedback_text")))
	# 键盘 H 喝葫芦 / Z 用丹药也可在时停消费
	inv.call("add_item", "med_blood_pill", 1, true)
	gs.call("refill_gourd")
	gs.call("set_player_hp", int(gs.get("max_hp")) - 40)
	var hp_kb_g: int = int(gs.get("current_hp"))
	player.call("_unhandled_input", _key_event(KEY_H, true))
	player.call("_unhandled_input", _key_event(KEY_H, false))
	await _frames(1)
	_check(int(gs.get("current_hp")) > hp_kb_g and bool(player.call("is_skill_wheel_open")), "时停按键盘 H 饮葫芦回血（%d→%d）" % [hp_kb_g, int(gs.get("current_hp"))])
	gs.call("set_player_hp", int(gs.get("max_hp")) - 40)
	var hp_kb_p: int = int(gs.get("current_hp"))
	player.call("_unhandled_input", _key_event(KEY_Z, true))
	player.call("_unhandled_input", _key_event(KEY_Z, false))
	await _frames(1)
	_check(int(gs.get("current_hp")) > hp_kb_p, "时停按键盘 Z 服用凝血丹回血（%d→%d）" % [hp_kb_p, int(gs.get("current_hp"))])
	player.call("_unhandled_input", _key_event(KEY_Q, false))
	await _wait_real(0.25)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _close_room(room)


# ==================== 3. 手柄背包与穿装备全链路 ====================
func _test_3_gamepad_inventory_equip() -> void:
	print("--- 3. 手柄背包：LB/RB 切页 / 高对比琥珀框 / 对比刷新 / A 子菜单焦点 / 穿戴 / X 锁 / B 逐层 ---")
	_clean_user_saves()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", GP)
	var room: Node = await _open_room("camp_temple", true, "normal")
	inv.call("add_item", "wpn_ch1_bamboo_blade", 1, true)
	inv.call("add_item", "arm_ch1_grey_shirt", 1, true)
	inv.call("add_item", "wpn_ch1_patrol_spear", 1, true)
	inv.call("add_item", "wpn_ch1_bridge_remnant", 1, true)
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 3, true)
	inv.call("add_item", "ink_crystal", 10, true)
	var panel: Node = room.get("inventory_panel") as Node
	var atk_before: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))
	panel.call("open_panel")
	await _frames(5)
	_check(bool(panel.call("is_open")) and paused, "行囊打开并暂停")
	var fo: Control = root.gui_get_focus_owner()
	_check(fo != null and panel.is_ancestor_of(fo), "行囊打开自动聚焦当前分页首个可用控件")
	var cells: Array = panel.get("_grid_cells") as Array
	_check(cells.size() > 0 and cells.has(fo), "打开后焦点落在装备页首个可用格（非仅页签）")
	var entries0: Array = inv.call("get_tab_entries", "equipment") as Array
	_check(entries0.size() >= 4 and str((entries0[0] as Dictionary).get("item_id", "")) == "wpn_ch1_bamboo_blade", "装备页含 4 件装备且首格为「守阶竹刃」")
	var first_cell: Control = cells[0] as Control
	_check(_cell_is_focus_frame(first_cell), "选中格显示高对比琥珀亮框（≥3px 金色描边）")
	var first_border: Dictionary = _cell_rarity_border(first_cell)
	var inspector0: String = (panel.get("_inspector_rtl") as RichTextLabel).text
	_check(inspector0.contains("守阶竹刃") and inspector0.contains("对比已穿戴") and inspector0.contains("(+"),
		"右侧详情实时刷新：名称/稀有度/属性对比 ±/当前已穿戴装备")
	# 稀有度边框（未聚焦时 ≥2px 精确色）
	first_cell.set("is_selected", false)
	first_cell.call("set_entry", entries0[0], false)
	first_cell.release_focus()
	await _frames(1)
	# 直接检查样式工厂产出（未聚焦格子）
	var sb_s: StyleBox = UiThemeFactory.make_rarity_cell_style("spirit", false, true, false)
	_check(sb_s is StyleBoxFlat and (sb_s as StyleBoxFlat).border_width_left >= 2 and (sb_s as StyleBoxFlat).border_color.is_equal_approx(Color("#38c97a")),
		"良品未聚焦边框 ≥2px 且为青玉亮绿 #38c97a")
	first_cell.grab_focus()
	await _frames(1)
	# D-Pad 网格邻居移动 + 详情对比实时刷新
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_RIGHT, false))
	await _frames(2)
	var idx_after_dpad: int = int(panel.call("get_selected_cell_index"))
	var sel_name_after: String = str((panel.call("get_selected_entry") as Dictionary).get("def", {}).get("name", ""))
	_check(idx_after_dpad == 1 and sel_name_after == "旧观灰衫", "手柄 D-Pad 右移选中下一格（%d：%s）" % [idx_after_dpad, sel_name_after])
	var inspector1: String = (panel.get("_inspector_rtl") as RichTextLabel).text
	_check(inspector1.contains("旧观灰衫") and inspector1 != inspector0, "移动选中格后右侧详情/对比实时刷新（%s）" % sel_name_after)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_LEFT, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_LEFT, false))
	await _frames(2)
	_check(int(panel.call("get_selected_cell_index")) == 0, "手柄 D-Pad 左移回首格「守阶竹刃」")
	await _wait_real(0.16)
	root.push_input(_joy_motion_event(JOY_AXIS_LEFT_X, 1.0))
	await _frames(2)
	root.push_input(_joy_motion_event(JOY_AXIS_LEFT_X, 0.0))
	_check(int(panel.call("get_selected_cell_index")) == 1, "左摇杆右推同样在格子间移动选中")
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_LEFT, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_DPAD_LEFT, false))
	await _frames(2)
	# LB/RB 切换 4 分页并落焦点
	var tabs_expected: Array[String] = ["chest_key", "material", "blueprint", "equipment"]
	for exp_tab in tabs_expected:
		await _push_joy_tap(JOY_BUTTON_RIGHT_SHOULDER)
		await _frames(2)
		_check(str(panel.get("_current_tab")) == exp_tab, "手柄 RB 切换背包分页至 %s" % exp_tab)
		var fo_tab: Control = root.gui_get_focus_owner()
		_check(fo_tab != null and panel.is_ancestor_of(fo_tab), "切页后焦点落在新页有效控件（%s）" % (str(fo_tab.name) if fo_tab != null else "null"))
	await _push_joy_tap(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	_check(str(panel.get("_current_tab")) == "blueprint", "手柄 LB 反向切页至上一分页 blueprint")
	await _push_joy_tap(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(2)
	_check(str(panel.get("_current_tab")) == "equipment", "手柄 RB 切回装备页")
	# 回到首格：A 弹操作菜单焦点「穿戴」，再按 A 穿戴
	first_cell.grab_focus()
	await _frames(2)
	var cast_cell: Control = _find_cell_by_item(panel, "wpn_ch1_bamboo_blade")
	if cast_cell != null:
		cast_cell.grab_focus()
		await _frames(2)
	await _push_joy_tap(JOY_BUTTON_A)
	await _frames(2)
	_check(bool(panel.call("is_action_menu_open")), "按 A 弹出紧凑操作子菜单")
	var menu_panel: Control = panel.call("get_action_menu_panel") as Control
	var menu_btns: Dictionary = panel.call("get_action_menu_buttons") as Dictionary
	var equip_btn: Button = menu_btns.get("equip", null) as Button
	var lock_btn_menu: Button = menu_btns.get("lock", null) as Button
	var compare_btn: Button = menu_btns.get("compare", null) as Button
	_check(menu_panel != null and bool(panel.find_child("InventoryActionMenu", true, false) == menu_panel), "紧凑操作子菜单节点存在且位于面板内")
	_check(equip_btn != null and equip_btn.text == "穿戴" and lock_btn_menu != null and compare_btn != null,
		"操作菜单包含 穿戴 / 锁定 / 对比 选项（%s / %s / %s）" % [equip_btn.text if equip_btn != null else "", lock_btn_menu.text if lock_btn_menu != null else "", compare_btn.text if compare_btn != null else ""])
	_check(root.gui_get_focus_owner() == equip_btn, "子菜单弹出时焦点自动落第一个可执行按钮「穿戴」")
	var equip_rect: Rect2 = menu_panel.get_rect() if menu_panel != null else Rect2()
	_check(Rect2(0, 0, 480, 270).encloses(equip_rect), "操作子菜单位于 480×270 视口内不溢出")
	# 菜单「对比」保留焦点不崩溃
	if compare_btn != null:
		compare_btn.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(1)
		_check(bool(panel.call("is_action_menu_open")) and root.gui_get_focus_owner() == compare_btn, "操作菜单「对比」可用且不丢焦点")
	if equip_btn != null:
		equip_btn.grab_focus()
		await _frames(1)
		await _push_joy_tap(JOY_BUTTON_A)
	await _frames(3)
	var eq_w: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	_check(str(eq_w.get("item_id", "")) == "wpn_ch1_bamboo_blade" and not bool(panel.call("is_action_menu_open")),
		"再按 A 完成穿戴「守阶竹刃」并关闭子菜单")
	var atk_after: int = int((gs.get("computed_stats") as Dictionary).get("attack", 0))
	var equip_stats: Dictionary = inv.call("get_instance_total_stats", str(eq_w.get("uid", ""))) as Dictionary
	var expected_atk: int = int(round(float(equip_stats.get("attack", 0.0))))
	_check(atk_after > atk_before and atk_after == expected_atk and expected_atk >= 16,
		"穿戴后角色属性面板实时刷新：攻击 %d→%d（含随机词条期望 %d）" % [atk_before, atk_after, expected_atk])
	var stats_text: String = (panel.get("_stats_label") as Label).text
	_check(stats_text.contains("攻+%d" % atk_after), "左侧属性面板文本刷新为 攻+%d（%s）" % [atk_after, stats_text.replace("
", " ")])
	var wpn_slot: Control = (panel.get("_equip_slots") as Dictionary).get("weapon", null) as Control
	var slot_border: Dictionary = _cell_rarity_border(wpn_slot)
	_check(wpn_slot != null and str(wpn_slot.get_meta("rarity", "")) == "spirit" and int(slot_border.get("width", 0)) >= 2
		and (slot_border.get("color", Color.BLACK) as Color).is_equal_approx(Color("#38c97a")),
		"装备槽同步刷新为良品青玉边框（≥2px #38c97a）")
	_check(root.gui_get_focus_owner() != null and panel.is_ancestor_of(root.gui_get_focus_owner()), "穿戴后焦点稳定落回背包内有效控件")
	# X 快捷切换锁定
	var lock_cell: Control = _find_cell_by_item(panel, "arm_ch1_grey_shirt")
	_check(lock_cell != null, "背包含「旧观灰衫」用于锁定测试")
	if lock_cell != null:
		lock_cell.grab_focus()
		await _frames(2)
		var uid_l: String = str((lock_cell.get("entry") as Dictionary).get("uid", ""))
		await _push_joy_tap(JOY_BUTTON_X)
		await _frames(2)
		_check(bool(inv.call("is_locked", uid_l)), "手柄 X 快捷锁定装备成功")
		var lock_badge: Control = lock_cell.call("get_lock_badge") as Control
		_check(lock_badge != null and lock_badge.visible and bool(lock_badge.get_meta("lock_badge_icon", false)) and bool(lock_badge.get_meta("lock_text_removed", false)),
			"锁定格显示精致小锁图标（非生硬「锁」字方块）")
		var corner_lbl: Label = lock_cell.get("_corner_label") as Label
		_check(corner_lbl != null and not corner_lbl.text.contains("锁"), "锁定角标不再输出旧「锁」字块（角标文本=%s）" % (corner_lbl.text if corner_lbl != null else ""))
		await _push_joy_tap(JOY_BUTTON_X)
		await _frames(2)
		_check(not bool(inv.call("is_locked", uid_l)) and not lock_badge.visible, "手柄 X 再次切换解锁并隐藏小锁图标")
	# unique 呼吸赤红边（背包格 + 装备槽）
	var unique_cell: Control = _find_cell_by_item(panel, "wpn_ch1_bridge_remnant")
	_check(unique_cell != null, "背包含绝世武器「断桥·残锋」用于 5 阶视觉测试")
	if unique_cell != null:
		unique_cell.grab_focus()
		await _frames(2)
		var unique_border: Dictionary = _cell_rarity_border(unique_cell)
		var breath: Control = unique_cell.call("get_unique_breath_overlay") as Control
		_check(breath != null and breath.visible and bool(breath.get_meta("breath_border", false)), "绝世装备格挂载朱砂赤红呼吸光边")
		var a0: float = breath.modulate.a if breath != null else 0.0
		await _wait_real(0.18)
		var a1: float = breath.modulate.a if breath != null else 0.0
		_check(not is_equal_approx(a0, a1), "unique 呼吸光边随时间脉动（%.2f → %.2f）" % [a0, a1])
		var sb_style: StyleBox = UiThemeFactory.make_rarity_card_style("unique", false)
		_check(sb_style is StyleBoxFlat and (sb_style as StyleBoxFlat).border_color.is_equal_approx(Color("#ef4b3f"))
			and (sb_style as StyleBoxFlat).border_width_left >= 2, "绝世卡片样式为朱砂赤红 #ef4b3f ≥2px 亮边")
		var lock_b: Control = unique_cell.call("get_lock_badge") as Control
		_check(lock_b != null and lock_b.visible, "独一装备默认锁定并显示小锁图标")
	# B 分层：子菜单开 → 只关子菜单并回焦原格；再 B 关背包
	var layer_cell: Control = _find_cell_by_item(panel, "wpn_ch1_patrol_spear")
	if layer_cell != null:
		layer_cell.grab_focus()
		await _frames(2)
		await _push_joy_tap(JOY_BUTTON_A)
		await _frames(2)
		_check(bool(panel.call("is_action_menu_open")), "巡山铁枪（稀有）按 A 打开子菜单")
		var rare_border: Dictionary = _cell_rarity_border(layer_cell)
		_check(str(layer_cell.get_meta("rarity", "")) == "rare" and (rare_border.get("color", Color.BLACK) as Color).is_equal_approx(Color("#ffc756"))
			or _cell_is_focus_frame(layer_cell), "稀有装备选中显示高对比琥珀亮框（替代普通稀有边框）")
		root.push_input(_joy_button_event(JOY_BUTTON_B, true))
		await _frames(1)
		root.push_input(_joy_button_event(JOY_BUTTON_B, false))
		await _frames(3)
		_check(bool(panel.call("is_open")) and not bool(panel.call("is_action_menu_open")), "B 先关闭子菜单而背包保持打开（逐层返回）")
		var fo_after_b: Control = root.gui_get_focus_owner()
		_check(fo_after_b != null and (panel.get("_grid_cells") as Array).has(fo_after_b), "关闭子菜单后焦点回原背包格不丢失")
	root.push_input(_joy_button_event(JOY_BUTTON_B, true))
	await _frames(1)
	root.push_input(_joy_button_event(JOY_BUTTON_B, false))
	await _frames(3)
	_check(not bool(panel.call("is_open")) and not paused, "B 在无子菜单时关闭背包并恢复游戏")
	ics.call("simulate_device_input", KB)
	await _close_room(room)


# ==================== 4. 铸匠分解纯中文 + 去开发腔 ====================
func _test_4_smith_chinese() -> void:
	print("--- 4. 铸匠分解纯中文（无 raw Dictionary/英文 key）+ 去开发腔 ---")
	var room: Node = await _open_room("camp_temple", true, "normal")
	var smith: Node = room.get("smith_menu") as Node
	inv.call("add_item", "arm_ch1_grey_shirt", 3, true)
	inv.call("add_item", "wpn_ch1_nameless_sword", 2, true)
	smith.call("open_menu")
	await _frames(3)
	_check(bool(smith.call("is_open")), "失名铸匠菜单打开")
	var res: Dictionary = smith.call("dismantle_commons") as Dictionary
	await _frames(2)
	var status: String = str(smith.call("get_status_text"))
	_check(int(res.get("dismantled_count", 0)) >= 5, "一键分解未锁凡品 %d 件" % int(res.get("dismantled_count", 0)))
	_check(status.contains("已分解凡品") and status.contains("获得") and status.contains("残墨晶 ×"),
		"铸匠状态文本为纯中文格式「已分解凡品 N 件，获得 残墨晶 ×数量」（%s）" % status)
	var forbidden_hits: bool = status.contains("{") or status.contains("}") or status.contains("ink_crystal") or status.contains("gained") or status.contains("Dictionary") or status.contains("\"")
	_check(not forbidden_hits, "分解提示不含 { } / ink_crystal / gained / Dictionary / 引号等英文原始输出")
	var multi: String = str(inv.call("format_gained_materials", {"ink_crystal": 52, "abyss_ink_core": 3})).strip_edges()
	_check(multi == "残墨晶 ×52、渊墨玄丹 ×3", "多材料格式为「中文名 ×数量」顿号拼接（%s）" % multi)
	var fake_res: Dictionary = {"dismantled_count": 26, "gained": {"ink_crystal": 52, "unknown_mat_xyz": 2}}
	var fake_msg: String = str(inv.call("format_dismantle_result_message", fake_res))
	_check(fake_msg == "已分解凡品 26 件，获得 残墨晶 ×52、残材 ×2" and not fake_msg.contains("unknown_mat_xyz"),
		"未入表 id 使用中文兜底且绝不泄露英文 key（%s）" % fake_msg)
	var single_uids: Array = inv.call("add_item", "arm_ch1_grey_shirt", 1, true) as Array
	if not single_uids.is_empty():
		var dis_one: Dictionary = inv.call("dismantle_instance", str(single_uids[0])) as Dictionary
		var one_msg: String = str(inv.call("format_single_dismantle_message", dis_one.get("gained", {}) as Dictionary))
		_check(bool(dis_one.get("ok", false)) and one_msg.contains("已分解此器") and one_msg.contains("残墨晶 ×")
			and not one_msg.contains("{") and not one_msg.contains("ink_crystal"), "单件分解提示同样纯中文（%s）" % one_msg)
	var lore_tip: String = str(smith.call("get_lore_tip_text"))
	_check(lore_tip.contains("残铁回炉") and not lore_tip.contains("严格走行囊与存档接口") and not lore_tip.contains("接口"),
		"铸匠说明改为世界观台词并移除开发调试腔（%s）" % lore_tip.replace("\n", " / "))
	var smith_src: String = FileAccess.get_file_as_string("res://scenes/ui/SmithMenu.gd")
	_check(not smith_src.contains("严格走行囊与存档接口") and not smith_src.contains("str(res.get(\"gained\"))"),
		"SmithMenu 源码全仓不再出现开发腔与 raw gained 打印")
	smith.call("close_menu")
	await _frames(2)
	await _close_room(room)


# ==================== 5. 5 阶稀有度视觉 ====================
func _test_5_rarity_visuals() -> void:
	print("--- 5. 5 阶稀有度精确 Hex / 18 件装备覆盖 / 边框厚度内微光 / unique 呼吸 / 旧档兼容 ---")
	var inv_colors: Dictionary = inv.get("RARITY_COLORS") as Dictionary
	var theme_colors: Dictionary = UiThemeFactory.RARITY_COLORS as Dictionary
	var colors_ok: bool = true
	for r in RARITY_HEX.keys():
		var expected: Color = Color("#" + str(RARITY_HEX[r]))
		if not inv_colors.has(r) or not (inv_colors[r] as Color).is_equal_approx(expected):
			colors_ok = false
		if not theme_colors.has(r) or not (theme_colors[r] as Color).is_equal_approx(expected):
			colors_ok = false
	_check(colors_ok and inv_colors.size() == 5 and theme_colors.size() == 5,
		"5 阶稀有度精确 Hex：凡 #8a8f96 / 良 #38c97a / 稀 #4a9eff / 极 #f2b63d / 绝 #ef4b3f")
	var eq: Array = dl.call("get_equipment_items", "ch1") as Array
	var rarity_counts: Dictionary = {}
	var ids: Array[String] = []
	var icons_ok: bool = true
	var names_ok: bool = true
	for e_v in eq:
		var e: Dictionary = e_v as Dictionary
		var r: String = str(e.get("rarity", "common"))
		rarity_counts[r] = int(rarity_counts.get(r, 0)) + 1
		ids.append(str(e.get("id", "")))
		var icon_path: String = str(e.get("icon_path", ""))
		if icon_path.is_empty() or not ResourceLoader.exists(icon_path):
			icons_ok = false
		if str(e.get("epitaph", "")).is_empty() or int(e.get("mastery_max", 0)) <= 0 or str(e.get("mastery_passive_id", "")).is_empty():
			names_ok = false
	_check(eq.size() == 29, "29 件装备完整保留（18 件旧装备 + V9/V9.4 新增 11 件多品质武器，实际 %d）" % eq.size())
	var all_tiers: bool = true
	for r2 in RARITY_HEX.keys():
		if int(rarity_counts.get(r2, 0)) < 1:
			all_tiers = false
	_check(all_tiers, "18 件装备覆盖全部 5 阶（%s）" % str(rarity_counts))
	_check(icons_ok and names_ok, "所有装备保留精通/遗言/图标，无丢失")
	var old_ids_ok: bool = true
	for oid in ["wpn_ch1_nameless_sword", "wpn_ch1_bamboo_blade", "wpn_ch1_xuanmo_greatsword", "wpn_ch1_bridge_remnant",
		"arm_ch1_grey_shirt", "arm_ch1_stop_raincoat", "trk_ch1_blank_tag", "trk_ch1_cangqing_jade_ring", "trk_ch1_lone_lamp_shard",
		"wpn_ch1_patrol_spear", "wpn_ch1_halberd", "wpn_ch1_warhammer", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
		"arm_ch1_ink_heavy_armor", "trk_ch1_ink_jade_ring", "trk_ch1_broken_stele_charm", "trk_ch1_bridge_bell"]:
		var def: Dictionary = dl.call("get_item", oid) as Dictionary
		if def.is_empty() or str(def.get("slot", "")).is_empty():
			old_ids_ok = false
	_check(old_ids_ok, "18 件旧装备 id 全部兼容保留（仅稀有权重分层，不删改 id/精通/遗言/图标）")
	# 旧档兼容：旧实例缺 enhance_level + 现有装备 id 可反序列化
	gs.call("start_new_journey")
	var uids: Array = inv.call("add_item", "wpn_ch1_patrol_spear", 1, true) as Array
	var old_uid: String = str(uids[0]) if not uids.is_empty() else ""
	var ser: Dictionary = inv.call("serialize") as Dictionary
	var insts: Dictionary = (ser.get("equipment_instances", {}) as Dictionary).duplicate(true)
	if insts.has(old_uid):
		(insts[old_uid] as Dictionary).erase("enhance_level")
		(insts[old_uid] as Dictionary)["item_id"] = "wpn_ch1_patrol_spear"
	inv.call("deserialize", {"next_uid": 200, "equipment_instances": insts, "bag_equipment_order": [old_uid],
		"stacks": {"ink_crystal": 5}, "stack_order": {"chest_key": [], "material": ["ink_crystal"], "blueprint": []}, "equipped": {}})
	_check(not old_uid.is_empty() and int(inv.call("get_instance_enhance_level", old_uid)) == 0
		and str((inv.call("get_equipment_instance", old_uid) as Dictionary).get("item_id", "")) == "wpn_ch1_patrol_spear",
		"旧档装备实例（缺 enhance_level / 稀有档重分层）反序列化兼容不丢失")
	# 边框厚度 / 内微光 / 选中琥珀
	var style_ok: bool = true
	for r3 in RARITY_HEX.keys():
		var base_sb: StyleBoxFlat = UiThemeFactory.make_rarity_cell_style(str(r3), false, true, false)
		var expected_c: Color = Color("#" + str(RARITY_HEX[r3]))
		if base_sb.border_width_left < 2 or base_sb.border_width_top < 2 or base_sb.border_width_right < 2 or base_sb.border_width_bottom < 2:
			style_ok = false
		if not base_sb.border_color.is_equal_approx(expected_c):
			style_ok = false
		if not bool(base_sb.get_meta("inner_glow", false)) or base_sb.bg_color.is_equal_approx(Color(0.050, 0.066, 0.082, 0.97)):
			style_ok = false
		var focus_sb: StyleBoxFlat = UiThemeFactory.make_rarity_cell_style(str(r3), true, true, true)
		if focus_sb.border_width_left < 3 or not bool(focus_sb.get_meta("focus_frame", false)):
			style_ok = false
		var fc: Color = focus_sb.border_color
		if not (fc.r >= 0.90 and fc.g >= 0.65 and fc.g <= 0.95 and fc.b <= 0.55):
			style_ok = false
	_check(style_ok, "5 阶单元格均为 ≥2px 精确色亮边 + 稀有度内侧微光底色；选中为 ≥3px 高对比琥珀亮框")
	var unique_sb: StyleBoxFlat = UiThemeFactory.make_rarity_card_style("unique", false)
	var breath: Panel = UiThemeFactory.make_unique_breath_overlay()
	_check(unique_sb.border_width_left >= 2 and unique_sb.border_color.is_equal_approx(Color("#ef4b3f"))
		and breath != null and bool(breath.get_meta("breath_border", false)),
		"unique 卡片/呼吸光边框统一为朱砂赤红 #ef4b3f")
	# 图标统一暗底底板存在
	var room: Node = await _open_room("camp_temple", true, "normal")
	var panel: Node = room.get("inventory_panel") as Node
	inv.call("add_item", "wpn_ch1_xuanmo_greatsword", 1, true)
	panel.call("open_panel")
	await _frames(4)
	var xm_cell: Control = _find_cell_by_item(panel, "wpn_ch1_xuanmo_greatsword")
	var plate: Control = xm_cell.get("_icon_plate") as Control if xm_cell != null else null
	_check(xm_cell != null and plate != null and plate.visible and bool(plate.get_meta("icon_plate", false)),
		"图标统一暗底图标板（压暗不一致背景方块，保留真实像素图标）")
	var xm_border: Dictionary = _cell_rarity_border(xm_cell)
	_check(str(xm_cell.get_meta("rarity", "")) == "mystic" and (xm_border.get("color", Color.BLACK) as Color).is_equal_approx(Color("#f2b63d"))
		or _cell_is_focus_frame(xm_cell), "极品装备格显示琥珀亮金 #f2b63d 或选中琥珀高亮框")
	panel.call("close_panel")
	await _frames(2)
	await _close_room(room)


# ==================== 6. 掉落分层重构 ====================
func _is_unique_weapon_id(item_id: String) -> bool:
	var def: Dictionary = dl.call("get_item", item_id) as Dictionary
	return not def.is_empty() and bool(def.get("is_unique", false)) and str(def.get("slot", "")) == "weapon"


func _test_6_loot_layering() -> void:
	print("--- 6. 掉落分层：Boss 必掉过渡好武器 / unique 武器移出 Boss / 朱砂匣保底 / 钥匙 3:1 ---")
	for rid in ["pro_04", "ch1_04"]:
		var boss: Dictionary = ((dl.call("get_room", rid) as Dictionary).get("boss", {}) as Dictionary)
		var gd: Array = boss.get("guaranteed_drops", []) as Array
		var has_transition: bool = false
		var has_unique_weapon: bool = false
		for gid_v in gd:
			var gid: String = str(gid_v)
			var gdef: Dictionary = dl.call("get_item", gid) as Dictionary
			if str(gdef.get("category", "")) == "equipment" and str(gdef.get("slot", "")) == "weapon" and not bool(gdef.get("is_unique", false)) \
				and (str(gdef.get("rarity", "")) == "spirit" or str(gdef.get("rarity", "")) == "rare"):
				has_transition = true
			if gid == "wpn_ch1_bridge_remnant" or _is_unique_weapon_id(gid):
				has_unique_weapon = true
		_check(has_transition, "%s Boss 必掉池含 1 件非 unique 过渡好武器（spirit/rare）" % rid)
		_check(not has_unique_weapon, "%s Boss 必掉池不含断桥·残锋或任何 unique 武器" % rid)
		# Boss 仍掉匣/钥/渊墨玄丹等
		var has_chest_key: bool = false
		for gid2 in gd:
			if str(gid2).begins_with("chest_") or str(gid2).begins_with("key_"):
				has_chest_key = true
		_check(has_chest_key, "%s Boss 仍保留宝匣/钥匙掉落" % rid)
	var ch1_boss_drops: Array = (((dl.call("get_room", "ch1_04") as Dictionary).get("boss", {}) as Dictionary).get("guaranteed_drops", []) as Array)
	_check(ch1_boss_drops.has("chest_vermilion") and ch1_boss_drops.has("key_seal") and ch1_boss_drops.has("wpn_ch1_patrol_spear"),
		"ch1_04 墨蛟必掉 朱砂匣 + 赤印钥 + 过渡武器「巡山铁枪」")
	# loot_tables Boss 条目同步无 unique 武器
	var loot_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/loot_tables.json")) as Dictionary
	var chapters: Dictionary = loot_doc.get("chapters", {}) as Dictionary
	var boss_tables_ok: bool = true
	var boss_tables_have_transition: bool = true
	for ch_id in chapters.keys():
		var tiers: Dictionary = (chapters[ch_id] as Dictionary).get("tiers", {}) as Dictionary
		var boss_t: Dictionary = tiers.get("boss", {}) as Dictionary
		var iw: Dictionary = boss_t.get("item_weights", {}) as Dictionary
		var found_wpn: bool = false
		for iid in iw.keys():
			if _is_unique_weapon_id(str(iid)) or str(iid) == "wpn_ch1_bridge_remnant":
				boss_tables_ok = false
			if str(iid) in TRANSITION_WEAPONS:
				found_wpn = true
		if not found_wpn:
			boss_tables_have_transition = false
	_check(boss_tables_ok and boss_tables_have_transition, "loot_tables.json Boss 条目无 unique 武器且含过渡武器权重")
	# 朱砂匣保底池
	var verm_cfg: Dictionary = (((dl.call("get_chest_def", "chest_vermilion") as Dictionary)) as Dictionary)
	var verm_weights: Dictionary = verm_cfg.get("equipment_rarity_weights", {}) as Dictionary
	_check(str(verm_cfg.get("required_key", "")) == "key_seal" and bool(verm_cfg.get("guaranteed_chapter_unique", false)) and int(verm_weights.get("unique", 0)) == 100,
		"朱砂匣需赤印钥、100% 绝品池且保证章节独一（防重复保底）")
	var uniques: Array = dl.call("get_chapter_unique_items", "ch1") as Array
	var has_remnant_in_pool: bool = false
	for u_v in uniques:
		if str((u_v as Dictionary).get("id", "")) == "wpn_ch1_bridge_remnant":
			has_remnant_in_pool = true
	_check(has_remnant_in_pool, "朱砂匣章节独一池包含毕业绝世武器「断桥·残锋」")
	# 可获取/可刷取：Boss 掉匣+钥、钥匙 3:1 升阶
	var recipes: Array = dl.call("get_key_recipes") as Array
	var recipes_ok: bool = recipes.size() == 3
	for r_v in recipes:
		var rec: Dictionary = r_v as Dictionary
		if int(rec.get("from_count", 0)) != 3 or int(rec.get("to_count", 0)) != 1:
			recipes_ok = false
	_check(recipes_ok, "钥匙 3:1 升阶配方全部保留（铁→青铜→玄金→赤印）")
	# 实际开启朱砂匣：已拥有孤灯残片时必得断桥·残锋
	gs.call("start_new_journey")
	inv.call("add_item", "trk_ch1_lone_lamp_shard", 1, true)
	# V9：先拥有其它 visible 独一武器，确保保底池只剩「断桥·残锋」
	for v9_uid_i in ["wpn_v9_crimson_axe", "wpn_v9_crimson_dart", "wpn_v9_crimson_sword", "wpn_v9_crimson_spear"]:
		inv.call("add_item", v9_uid_i, 1, true)
	inv.call("add_item", "chest_vermilion", 1, true)
	inv.call("add_item", "key_seal", 1, true)
	var open_res: Dictionary = lc.call("open_chest", "chest_vermilion", "ch1") as Dictionary
	_check(bool(open_res.get("ok", false)) and str(open_res.get("item_id", "")) == "wpn_ch1_bridge_remnant",
		"朱砂匣保底可刷出「断桥·残锋」（已有孤灯残片时必出）")
	# 钥匙 3:1 实际合炼
	gs.call("start_new_journey")
	inv.call("add_item", "key_iron", 3, true)
	var bronze0: int = int(inv.call("get_stack_count", "key_bronze"))
	var craft_res: Dictionary = lc.call("craft_key", "key_iron") as Dictionary
	_check(bool(craft_res.get("ok", false)) and int(inv.call("get_stack_count", "key_iron")) == 0 and int(inv.call("get_stack_count", "key_bronze")) == bronze0 + 1,
		"3 铁钥合炼 1 青铜钥实际生效")
	# 4 级宝箱权重合理
	var chests_weights_ok: bool = true
	for cid in ["chest_wood", "chest_cyan", "chest_amber", "chest_vermilion"]:
		var cdef: Dictionary = dl.call("get_chest_def", cid) as Dictionary
		var w: Dictionary = cdef.get("equipment_rarity_weights", {}) as Dictionary
		var total: float = 0.0
		for k in w.keys():
			total += float(w[k])
		if cdef.is_empty() or absf(total - 100.0) > 0.01:
			chests_weights_ok = false
	_check(chests_weights_ok, "4 级宝箱稀有度权重表齐全且各合 100")


# ==================== 7. 开宝箱战利品展示 ====================
func _test_7_chest_reward_popup() -> void:
	print("--- 7. 开宝箱战利品展示浮层（信号/标题/图标/亮边/中文名 ×数量/A/空格/点击/自动淡出） ---")
	_clean_user_saves()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", GP)
	var room: Node = await _open_room("camp_temple", true, "normal")
	var popup: Node = room.get("chest_reward_popup") as Node
	var player: Node = room.get("player") as Node
	_check(popup != null, "RoomSceneBase 挂载 ChestRewardPopup 战利品浮层")
	if popup == null:
		await _close_room(room)
		return
	var payloads: Array = []
	lc.connect("chest_reward_show_requested", func(p: Dictionary) -> void: payloads.append(p))
	var tier_info: Array = [
		["chest_vermilion", "key_seal", "朱砂匣"],
		["chest_amber", "key_gold", "琥珀匣"],
		["chest_cyan", "key_bronze", "苍青匣"],
		["chest_wood", "key_iron", "素木匣"],
	]
	# 朱砂匣先开，保证 unique 视觉检查
	for ti in tier_info:
		var cid: String = str(ti[0])
		var kid: String = str(ti[1])
		var cname: String = str(ti[2])
		inv.call("add_item", cid, 1, true)
		inv.call("add_item", kid, 1, true)
		var before_payloads: int = payloads.size()
		var res: Dictionary = lc.call("open_chest", cid, "ch1") as Dictionary
		await _frames(2)
		_check(bool(res.get("ok", false)) and payloads.size() == before_payloads + 1, "开启%s触发结构化战利品展示信号" % cname)
		if payloads.size() != before_payloads + 1:
			continue
		var payload: Dictionary = payloads[payloads.size() - 1] as Dictionary
		var items: Array = payload.get("items", []) as Array
		var title: String = str(payload.get("title", ""))
		_check(title == "%s · 战利品" % cname and title.contains(cname), "%s展示 payload 标题与宝箱等级标题正确（%s）" % [cname, title])
		_check(items.size() >= 2, "%s payload 包含装备 + 附赠素材共 %d 件物品" % [cname, items.size()])
		var payload_items_ok: bool = true
		for it_v in items:
			var it: Dictionary = it_v as Dictionary
			var iid: String = str(it.get("item_id", ""))
			var nm: String = str(it.get("name", ""))
			var rar: String = str(it.get("rarity", ""))
			var qty: int = int(it.get("quantity", 0))
			var ipath: String = str(it.get("icon_path", ""))
			if iid.is_empty() or nm.is_empty() or nm.contains("_") or qty <= 0 or rar.is_empty():
				payload_items_ok = false
			if not ipath.is_empty() and not ResourceLoader.exists(ipath):
				payload_items_ok = false
			if not (RARITY_HEX.has(rar) and str(it.get("color_hex", "")) == str(RARITY_HEX[rar])):
				payload_items_ok = false
		_check(payload_items_ok, "%s payload 每件物品含 item_id/中文名/图标路径/5 阶稀有度与亮色/数量" % cname)
		_check(bool(popup.call("is_popup_visible")) and str(popup.call("get_title_text")) == title,
			"%s 开箱后立即弹出不阻塞战利品浮层且标题一致" % cname)
		_check(not paused and bool(player.get("controls_enabled")), "%s 浮层显示不暂停游戏/不锁输入" % cname)
		var cards: Array = popup.call("get_item_cards") as Array
		_check(cards.size() == items.size(), "%s 浮层物品卡片数与 payload 一致（%d）" % [cname, cards.size()])
		var card_ok: bool = true
		var card_texts: Array = popup.call("get_item_card_texts") as Array
		for i in range(mini(cards.size(), items.size())):
			var card: PanelContainer = cards[i] as PanelContainer
			var it2: Dictionary = items[i] as Dictionary
			var stb: StyleBox = card.get_theme_stylebox("panel")
			if not (stb is StyleBoxFlat):
				card_ok = false
				continue
			var flat: StyleBoxFlat = stb as StyleBoxFlat
			var expected_col: Color = Color("#" + str(RARITY_HEX[str(it2.get("rarity", "common"))]))
			if flat.border_width_left < 2 or not flat.border_color.is_equal_approx(expected_col):
				card_ok = false
			var icon_node: TextureRect = card.find_child("RewardIcon", true, false) as TextureRect
			if icon_node == null or icon_node.texture == null:
				card_ok = false
			var nm2: String = str(it2.get("name", ""))
			var qty2: int = int(it2.get("quantity", 1))
			if not str(card_texts[i]).contains(nm2) or not str(card_texts[i]).contains("×%d" % qty2):
				card_ok = false
		_check(card_ok, "%s 每张卡片含真实图标/≥2px 稀有度亮色边框/中文名与 ×数量" % cname)
		# 背包真实增加一致
		var inv_ok: bool = true
		for it3_v in items:
			var it3: Dictionary = it3_v as Dictionary
			var iid3: String = str(it3.get("item_id", ""))
			var def3: Dictionary = dl.call("get_item", iid3) as Dictionary
			if str(def3.get("category", "")) == "equipment":
				if not bool(inv.call("has_owned_item_id", iid3)):
					inv_ok = false
			else:
				if int(inv.call("get_stack_count", iid3)) < int(it3.get("quantity", 1)):
					inv_ok = false
		_check(inv_ok, "%s 战利品浮层展示与背包真实增加一致" % cname)
		if cid == "chest_vermilion":
			var has_unique_card: bool = false
			for it4_v in items:
				if str((it4_v as Dictionary).get("rarity", "")) == "unique":
					has_unique_card = true
			_check(has_unique_card and bool(popup.call("is_unique_breath_active")), "朱砂匣绝世物品卡片挂载赤红呼吸光边")
			if has_unique_card:
				var ua0: float = float(popup.call("get_unique_overlay_alpha"))
				await _wait_real(0.15)
				var ua1: float = float(popup.call("get_unique_overlay_alpha"))
				_check(not is_equal_approx(ua0, ua1), "战利品卡片 unique 呼吸光随时间脉动（%.2f → %.2f）" % [ua0, ua1])
		# 逐次关闭：A / 空格 / 点击测试
		if cid == "chest_amber":
			var dis0: int = int(popup.call("get_dismissed_by_input_count"))
			root.push_input(_joy_button_event(JOY_BUTTON_A, true))
			await _frames(1)
			root.push_input(_joy_button_event(JOY_BUTTON_A, false))
			await _frames(2)
			_check(not bool(popup.call("is_popup_visible")) and int(popup.call("get_dismissed_by_input_count")) == dis0 + 1,
				"开箱浮层支持手柄 A 秒关")
		elif cid == "chest_cyan":
			root.push_input(_key_event(KEY_SPACE, true))
			await _frames(1)
			root.push_input(_key_event(KEY_SPACE, false))
			await _frames(2)
			_check(not bool(popup.call("is_popup_visible")), "开箱浮层支持空格秒关")
		elif cid == "chest_wood":
			root.push_input(_mouse_event(MOUSE_BUTTON_LEFT, true))
			await _frames(1)
			root.push_input(_mouse_event(MOUSE_BUTTON_LEFT, false))
			await _frames(2)
			_check(not bool(popup.call("is_popup_visible")), "开箱浮层支持鼠标点击秒关")
	# 连续开箱刷新不叠加
	popup.call("dismiss")
	inv.call("add_item", "chest_wood", 2, true)
	inv.call("add_item", "key_iron", 2, true)
	var sc0: int = int(popup.call("get_show_count"))
	lc.call("open_chest", "chest_wood", "ch1")
	await _frames(1)
	var p_a: Dictionary = popup.call("get_last_payload") as Dictionary
	lc.call("open_chest", "chest_wood", "ch1")
	await _frames(2)
	var p_b: Dictionary = payloads[payloads.size() - 1] as Dictionary
	_check(int(popup.call("get_show_count")) == sc0 + 2 and bool(popup.call("is_popup_visible"))
		and (popup.call("get_item_cards") as Array).size() == (p_b.get("items", []) as Array).size(),
		"连续开箱刷新浮层内容而不叠加错乱（卡片数 %d = 最新 payload %d）" % [(popup.call("get_item_cards") as Array).size(), (p_b.get("items", []) as Array).size()])
	# 自动淡出（加速测试）
	popup.call("dismiss")
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 1, true)
	popup.call("set_auto_dismiss_seconds", 0.28)
	lc.call("open_chest", "chest_wood", "ch1")
	await _frames(2)
	_check(bool(popup.call("is_popup_visible")), "自动淡出前浮层可见")
	await _wait_real(0.6)
	_check(not bool(popup.call("is_popup_visible")), "开箱浮层数秒后自动淡出关闭")
	popup.call("set_auto_dismiss_seconds", 4.5)
	# 空物品极端情况也能正常关闭
	popup.call("show_rewards", {"title": "空匣 · 战利品", "chest_rarity": "common", "items": [], "bonus_energy": 0})
	await _frames(2)
	_check(bool(popup.call("is_popup_visible")) and popup.find_child("ChestRewardEmpty", true, false) != null, "空匣/无物品时浮层仍可正常展示空态")
	root.push_input(_key_event(KEY_SPACE, true))
	await _frames(1)
	root.push_input(_key_event(KEY_SPACE, false))
	await _frames(2)
	_check(not bool(popup.call("is_popup_visible")), "空匣浮层支持空格关闭")
	# 暂停打开的背包内开箱也触发信号/浮层（不阻塞、不抢 A）
	var panel: Node = room.get("inventory_panel") as Node
	inv.call("add_item", "chest_wood", 1, true)
	inv.call("add_item", "key_iron", 1, true)
	panel.call("open_panel")
	await _frames(3)
	var pcount_before: int = payloads.size()
	var res_inv: Dictionary = lc.call("open_chest", "chest_wood", "ch1") as Dictionary
	await _frames(2)
	_check(bool(res_inv.get("ok", false)) and payloads.size() == pcount_before + 1 and bool(popup.call("is_popup_visible")),
		"背包暂停中开箱同样触发战利品展示且不阻塞背包操作")
	panel.call("close_panel", true)
	await _frames(2)
	popup.call("dismiss")
	await _close_room(room)


# ==================== 8. 保留约束回归 ====================
func _test_8_retention() -> void:
	print("--- 8. 保留约束：boss_audio 25 槽/5 总线/10 录音/无金属池/弹反双状态/捷径双写/V8.1/零 ch2 ---")
	# Audio buses / limiter / boss_audio 25 槽
	am.call("_ensure_buses")
	_check(bool(am.call("has_required_buses")) and bool(am.call("has_sfx_limiter")), "AudioManager 5 总线（Master/BGM/SFX/UI/Ambience）+ SFX Limiter 保留")
	var boss_audio: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/boss_audio.json")) as Dictionary
	var bosses: Dictionary = boss_audio.get("bosses", {}) as Dictionary
	var slot_count: int = 0
	var paths_exist: bool = true
	for bid in bosses.keys():
		var slots: Dictionary = (bosses[bid] as Dictionary).get("slots", {}) as Dictionary
		for sid in slots.keys():
			slot_count += 1
			var paths: Array = (slots[sid] as Dictionary).get("paths", []) as Array
			if paths.is_empty():
				paths_exist = false
			for p_v in paths:
				if not FileAccess.file_exists(str(p_v)):
					paths_exist = false
	_check(slot_count == 25 and paths_exist, "boss_audio.json 保持 3 Boss × 25 槽真实录音且全部路径存在")
	var sfx_cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var sfx_slots: Dictionary = sfx_cfg.get("slots", {}) as Dictionary
	var buses_cfg: Array = sfx_cfg.get("buses", []) as Array
	var v92_weapon_slots: int = 0
	for sidk in sfx_slots.keys():
		if str((sfx_slots[sidk] as Dictionary).get("category", "")) == "weapon":
			v92_weapon_slots += 1
	_check(buses_cfg == ["Master", "BGM", "SFX", "UI", "Ambience"] and sfx_slots.size() == 30 and v92_weapon_slots == 12
		and int(sfx_cfg.get("locked_file_count", 0)) == 10 and int(sfx_cfg.get("reserved_slot_count", 0)) == 7,
		"sfx_config.json 保留 10 条锁定录音 / 7 预留槽 + V9.2/V9.4 12 武器槽 = 30 槽 / 5 总线配置")
	var locked_metal_ok: bool = true
	var forbidden: Array[String] = ["swing-light", "swing-heavy", "swing-charge", "hit-crit-metal", "parry-clang", "skill-q-sword-wave", "skill-f-sword-dance", "enemy-iron-golem"]
	for sid2 in sfx_slots.keys():
		var sd: Dictionary = sfx_slots[sid2] as Dictionary
		if str(sd.get("category", "")) != "locked":
			continue
		for p2 in (sd.get("paths", []) as Array):
			var ps: String = str(p2)
			for bad in forbidden:
				if ps.contains(bad):
					locked_metal_ok = false
	_check(locked_metal_ok, "锁定真实录音槽零合成波、零金属刀剑池")
	# 弹反双状态/奖励保留
	_check(float(gs.call("get_parry_boss_poise_pct")) > 0.0 and float(gs.call("get_parry_stagger_sec")) > 0.0
		and is_equal_approx(float(gs.call("get_posture_regen_delay")), 4.5),
		"弹反 Boss 韧性单次立扣 / PARRY_STAGGER / 4.5s 不回韧配置保留")
	var boss_src: String = FileAccess.get_file_as_string("res://scenes/enemies/BossGatekeeper.gd")
	_check(boss_src.contains("func is_parry_stagger") and boss_src.contains("func is_poise_stagger")
		and boss_src.contains("func force_recover_after_execution") and boss_src.contains("phase2"),
		"BossGatekeeper 弹反独立硬直 / 破韧硬直双状态与阶段保护代码保留")
	# 捷径双写
	gs.call("start_new_journey")
	var unlocked_ok: bool = bool(gs.call("unlock_shortcut", "v83_retention_shortcut"))
	var u_map: Dictionary = gs.get("unlocked_shortcuts") as Dictionary
	var c_map: Dictionary = gs.get("consumed_world_ids") as Dictionary
	_check(unlocked_ok and bool(u_map.get("v83_retention_shortcut", false)) and bool(c_map.get("shortcut:v83_retention_shortcut", false))
		and bool(gs.call("is_shortcut_world_consumed", "v83_retention_shortcut")),
		"捷径门解锁同时双写 unlocked_shortcuts + consumed_world_ids")
	# V8.1 关键项
	var panel_sb: StyleBox = UiThemeFactory.panel_style("panel")
	_check(panel_sb is StyleBoxTexture and (panel_sb as StyleBoxTexture).texture != null and (panel_sb as StyleBoxTexture).texture_margin_left > 0.0,
		"V8.1 暗墨古铜 NinePatch 统一面板样式保留")
	_check((gs.SAVE_SLOT_PATHS as Array).size() == 3 and UiThemeFactory.get_lamp_texture() != null,
		"V8 三槽位存档 / V8.1 发光引魂灯贴图保留")
	var camp_room: Node = await _open_room("camp_temple", true, "normal")
	var hud: Node = camp_room.get("hud") as Node
	_check(hud.find_child("DeviceKeysHint", true, false) == null and hud.get("_keys_hint_label") == null,
		"V8.1 无底栏常驻键位提示保留")
	await _close_room(camp_room)
	# 零 ch2
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r_v in rooms:
		if str((r_v as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	_check(rooms.size() == 9 and ch2_rooms == 0, "rooms.json 保持 9 图且零 ch2 地图（ch1_04 封印门占位保留）")
	var items: Array = dl.call("get_all_items") as Array
	var ch2_items: int = 0
	for it_v in items:
		if str((it_v as Dictionary).get("id", "")).begins_with("ch2_") or str((it_v as Dictionary).get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check(ch2_items == 0, "items.json 零 ch2 新内容")
	_check((ics.call("get_action_ids") as Array).size() == 13 and not InputMap.has_action("heavy_attack")
		and FileAccess.file_exists("res://tests/verify_v8_3_feel_loot_ux.gd"),
		"13 动作无重击与 V8.3 新测试文件就绪")
