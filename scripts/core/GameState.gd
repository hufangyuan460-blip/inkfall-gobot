extends Node
## 《墨劫》全局状态中心（Autoload）：
## - 维护五种墨能、当前章节/房间、引魂灯存档点、已解锁机制/技能/图纸、实时汇总属性；
## - 本地 JSON 存读档（v2 完整聚合 GameState + SkillBoardSystem + InventorySystem + MasterySystem）；
## - 死亡保留全部战利品、墨能、灵盘与精通进度；仅在引魂灯休整时回血存盘并刷新普通小怪；
## - 完全向后兼容 V1/V2 既有信号、接口与顿帧/震屏契约。

signal hp_changed(current_hp: int, max_hp: int)
signal shield_changed(current_shield: int, max_shield: int)
signal stamina_changed(current_stamina: float, max_stamina: float)
signal ink_intent_changed(current_ink: float, max_ink: float)
signal xp_changed(level: int, xp: int, xp_to_next: int, potential_points: int)
signal leveled_up(new_level: int, potential_points: int)
signal inventory_changed(items: Dictionary)
signal ink_energies_changed(energies: Dictionary)
signal stats_recalculated(stats: Dictionary)
signal mechanics_changed(mechanics: Dictionary)
signal chapter_changed(chapter_id: String)
signal shrine_rested()
signal input_reset_requested(reason: String)
signal toast_requested(message: String)
signal hurt_vignette_requested(strength: float)
signal screen_shake_requested(strength: float, direction: Vector2)
signal micro_zoom_requested(amount: float)
signal difficulty_changed(difficulty_id: String)
signal gourd_changed(charges: int, max_charges: int)
signal lore_collected(lore_id: String)
signal shortcut_unlocked(shortcut_id: String)
signal corruption_level_changed(level: int)
signal bounties_changed()
signal skill_runes_changed()
signal ferry_trial_updated(info: Dictionary)
signal skill_wheel_changed(active: bool)
signal quick_item_used(item_id: String, item_name: String, effect_text: String)
signal skill_iframe_changed(active: bool)
signal world_object_consumed(world_id: String)
signal save_blocked(reason: String)
signal save_slots_changed()
signal prologue_guide_requested(key: String, text: String, duration: float)
signal teleport_unlocked(room_id: String)
## V9.1 配对双向便捷传送点：point_b 开启写入 unlocked_warp_pairs 并广播
signal warp_pair_unlocked(pair_id: String)
signal warp_pair_used(pair_id: String, from_end: String, to_room: String)
signal execution_force_reset(reason: String)

## V8: 3 独立存档槽位（旧 user://inkfall_save.json 自动无损迁移至 slot_1）
const LEGACY_SAVE_PATH: String = "user://inkfall_save.json"
const SAVE_SLOT_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
]
const SAVE_SLOT_COUNT: int = 3
const SAVE_PATH: String = "user://inkfall_save_slot_1.json"
const SAVE_VERSION: int = 5
const SAVE_BLOCKED_BOSS_REASON: String = "劫战未歇，不可落灯"
const SAVE_BLOCKED_COMBAT_REASON: String = "激战正酣，不可落灯"
## V9.1 配对传送点常量：未开启提示 / 门禁拒传 / 落点短无敌
const WARP_LOCKED_REASON: String = "需先激活后方石碑"
const WARP_GATE_BLOCKED_REASON: String = "山门未开，此途不通"
const WARP_LANDING_INVULN_SEC: float = 0.45
## V9.4 单一真相源时间缩放管理器硬上限（hitstop <=220ms / slowmo <=450ms / 下限防 0 死锁）
const TIME_SCALE_MIN: float = 0.04
const HITSTOP_HARD_MAX_MS: int = 220
const SLOWMO_HARD_MAX_MS: int = 450
const TIME_SCALE_TAG_HITSTOP: String = "hitstop"
const TIME_SCALE_TAG_SLOWMO: String = "slowmo"
## V9.2 旧捷径铁门 → 新配对传送石碑 永久进度迁移映射
const LEGACY_SHORTCUT_PAIR_MAP: Dictionary = {
	"pro_03_shortcut": "pro_03_duanbi_pair",
	"ch1_01_lamp_shortcut": "ch1_01_lamp_pair",
	"ch1_03_ferry_shortcut": "ch1_03_ferry_pair",
}
const EXECUTION_GUARD_TIMEOUT_MS: int = 3000
## V8.3 慢动作旧参数（V8.4 技能轮盘已改用 SceneTree.paused 真时停，常量保留兼容读取）
const TIME_STOP_TARGET_SCALE: float = 0.04
const TIME_STOP_BLEND_IN_SEC: float = 0.11
const TIME_STOP_BLEND_OUT_SEC: float = 0.16
const EXECUTE_CONFIG_DEFAULTS: Dictionary = {
	"execute_boss_pct": 0.15,
	"execute_mob_kill": false,
	"execute_mob_hp_pct": 0.20,
	"execute_mob_damage_pct": 0.35,
	"execute_mob_panel_mult": 3.0,
	"execute_boss_panel_mult": 16.0,
	"execute_boss_max_pct": 0.35,
}
const GOURD_HEAL_RATIO_DEFAULT: float = 1.0
## V8.2 弹反韧性衰减 / 硬直 / 韧性回复冷却与血量阶梯
const PARRY_CONFIG_DEFAULTS: Dictionary = {
	"parry_boss_poise_pct": 0.32,
	"parry_stagger_sec": 1.1,
	"posture_regen_delay": 4.5,
}
const POSTURE_REGEN_DELAY_DEFAULT: float = 4.5
const POSTURE_REGEN_FULL_SECONDS: float = 16.0
const PARRY_CHAIN_BONUS_PCT: float = 0.06
const BASE_MAX_HP: int = 120
const BASE_MAX_STAMINA: float = 100.0
const STAMINA_REGEN_RATE: float = 52.0
const STAMINA_REGEN_DELAY: float = 0.28
const BASE_MAX_INK_INTENT: float = 100.0
const INK_BRANCH_IDS: Array[String] = ["xuanmo", "feibai", "cangqing", "hupo", "zhusha"]

var max_hp: int = BASE_MAX_HP
var current_hp: int = BASE_MAX_HP
var shield_hp: int = 0
var max_shield_hp: int = 0
var shield_counter_poise: float = 0.0
var _shield_timer: float = 0.0

var max_stamina: float = BASE_MAX_STAMINA
var stamina: float = BASE_MAX_STAMINA
var _stamina_regen_delay: float = 0.0

var max_ink_intent: float = BASE_MAX_INK_INTENT
var ink_intent: float = 50.0

var level: int = 1
var xp: int = 0
var xp_to_next: int = 100
var potential_points: int = 0
var potential_stats: Dictionary = {"str": 0, "agi": 0, "vit": 0, "ink": 0}
var prologue_sword_drawn: bool = false
var prologue_cleared: bool = false
var seen_micro_hints: Dictionary = {}
## V8.1 序章事件微引导（仅 pro_01..pro_04 有效；离开序章永不显示）
var prologue_guides_seen: Dictionary = {}
## V8.1 传送严格解锁制：仅记录实际到达/点亮/激活过的引魂灯房间 id
var unlocked_teleport_ids: Dictionary = {}
var last_teleport_blocked_reason: String = ""
## V9.1 配对双向便捷传送点：仅记录已在后侧 point_b 开启的 pair_id（与引魂灯 unlocked_teleport_ids 完全独立）
var unlocked_warp_pairs: Dictionary = {}
var last_warp_blocked_reason: String = ""
## 配对传送落地：请求成功时写入目标落点，由下一房间 _spawn_player 消费（淡入淡出 + 短无敌）
var pending_warp_landing: Vector2 = Vector2.ZERO
var has_pending_warp_landing: bool = false

# V7 系统状态
var difficulty_id: String = "normal"
var combat_active: bool = false
var gourd_charges: int = 3
var gourd_max_charges: int = 3
var collected_lore_ids: Dictionary = {}
var unlocked_shortcuts: Dictionary = {}
var chapter2_seal_opened: bool = false

# V8 一次性地图物件永久消耗状态（房间+物件类型+配置 id，切图/读档/休整永不重生）
var consumed_world_ids: Dictionary = {}
## V9.7 门禁真理源：Boss 击杀永久标记（与 consumable/teleport 状态清晰隔离；pro_boss_gatekeeper 控制序章→第一章）
var boss_defeated_ids: Dictionary = {}
# V8 Boss 战状态（进行中禁止存档；Boss 门前存档点仅可在开战前使用）
var boss_fight_active: bool = false
var last_save_blocked_reason: String = ""
# V8 3 槽位存档
var active_save_slot: int = 1
var playtime_seconds: float = 0.0
var last_saved_at: int = 0
# V8.4 多源暂停栈：区分模态菜单暂停与技能轮盘时停，恢复时仅当无其它暂停源才解除 SceneTree 暂停
var _pause_sources: Dictionary = {}
## V9.7 时停 freeze 源栈（技能轮盘时通过唯一 TimeScale 管理器写 time_scale=0.0 + paused=true）
var _freeze_sources: Dictionary = {}
var _freeze_active: bool = false
# V8.4 Boss 战前自动存档 / 门前附近复活点
var boss_checkpoint_room_id: String = ""
var boss_checkpoint_pos: Vector2 = Vector2.ZERO
var last_auto_save_info: Dictionary = {}
# V8 时停技能轮盘 / 技能无敌帧状态
var skill_wheel_active: bool = false
var last_skill_cast_id: String = ""
var last_skill_cast_slot: int = -1
var quick_consumable_index: int = 0
var last_quick_item_result: Dictionary = {}
var _time_stop_scale_current: float = 1.0
var _time_stop_restoring: bool = false
var _time_stop_last_ms: int = 0
var _slowmo_active: bool = false
var _slowmo_active_scale: float = 1.0
## V9.4 时间缩放请求表（tag -> {tag, scale, expire_ms, started_ms, duration_ms, kind}），真实单调时钟到期
var _time_scale_requests: Dictionary = {}
var last_time_scale_reset_reason: String = ""
var time_scale_reset_count: int = 0
# V8 精确坐标恢复（读档 100% 还原角色位置）
var pending_restore_pos: Vector2 = Vector2.ZERO
var has_pending_restore_pos: bool = false
var last_player_pos: Vector2 = Vector2(92.0, 230.0)

var current_chapter_id: String = "ch1"
var current_room_id: String = "camp_temple"
var shrine_checkpoint_room_id: String = "camp_temple"
var shrine_checkpoint_lit := false
var prologue_checkpoint_room_id: String = ""
var pending_spawn_key: String = "default"
var execution_active: bool = false
var last_hitstop_duration_ms: int = 0
var defeated_enemies: Dictionary = {}
var defeated_permanent_enemies: Dictionary = {}
var opened_chests: Dictionary = {}
var inventory: Dictionary = {}
var visited_rooms: Dictionary = {"camp_temple": true}

var ink_energies: Dictionary = {
	"xuanmo": 0,
	"feibai": 0,
	"cangqing": 0,
	"hupo": 0,
	"zhusha": 0,
}

var unlocked_mechanics: Dictionary = {}
var unlocked_skills: Array[String] = []
var unlocked_blueprints: Array[String] = []

# T-040 阶段 3 持久化玩法状态（劫墨蚀度 / 断琴盲女微悬赏 / 阴阳墨盘符文变体 / 渡口试炼）
var ink_corruption_level: int = 0
var bounty_progress: Dictionary = {}
var claimed_bounty_ids: Dictionary = {}
var unlocked_skill_runes: Dictionary = {}
var equipped_skill_runes: Dictionary = {}
var ferry_trial_clears: int = 0
var ferry_trial_best_wave: int = 0

# 仅开发构建生效的 GM 调试开关（发布构建 OS.is_debug_build() == false 时自动忽略）
var debug_god_mode: bool = false
var debug_one_hit_kill: bool = false
var debug_loot_mode: String = "1x" # "1x" | "5x" | "100_chest"
var debug_mind_capacity_bonus: int = 0
var _skill_board_gourd_bonus: int = 0

var computed_stats: Dictionary = {
	"max_hp": BASE_MAX_HP,
	"max_hp_pct": 0.0,
	"attack": 0,
	"attack_pct": 0.0,
	"defense": 0,
	"crit_chance": 0.0,
	"crit_damage": 0.0,
	"heavy_bonus_dmg": 0.0,
	"dash_crit_bonus": 0.0,
	"attack_speed": 1.0,
	"move_speed": 1.0,
	"drop_rate": 0.0,
	"cooldown_reduction": 0.0,
	"execute_threshold": 0.0,
	"trinket_slots": 2,
	"mind_capacity": 6,
	"gourd_max": 3,
}

var _hitstop_token: int = 0
var _is_hitstop_active: bool = false
var _slowmo_token: int = 0
var _exec_guard_active: bool = false
var _exec_guard_started_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_time_stop_last_ms = Time.get_ticks_msec()
	_apply_time_scale(1.0)
	call_deferred("_post_ready_sync")


func _exit_tree() -> void:
	# V9.4 场景/应用退出强制保底复位，杜绝任何低 time_scale / paused 残留
	reset_all_time_scale_and_pause("exit_tree")


func _process(delta: float) -> void:
	var ts_now_ms: int = Time.get_ticks_msec()
	var real_dt: float = clampf(float(ts_now_ms - _time_stop_last_ms) / 1000.0, 0.0, 0.05)
	_time_stop_last_ms = ts_now_ms
	# V9.4 时间缩放管理器每帧按真实单调时钟清理过期请求；paused 期间本节点 PROCESS_MODE_ALWAYS 仍持续收口
	_tick_time_scale_requests()
	if skill_wheel_active and (is_modal_paused() or current_hp <= 0 or execution_active):
		set_skill_wheel_active(false)
	_process_time_stop_blend(real_dt)
	# V8.1 GameState.execution_active 硬保底超时：即便演出被异常中断也强制复位
	if execution_active:
		var now_ms: int = Time.get_ticks_msec()
		if not _exec_guard_active:
			_exec_guard_active = true
			_exec_guard_started_ms = now_ms
		elif now_ms - _exec_guard_started_ms >= EXECUTION_GUARD_TIMEOUT_MS:
			force_abort_execution("timeout")
	else:
		_exec_guard_active = false
	if get_tree().paused:
		return
	if current_hp > 0 and not boss_fight_active:
		playtime_seconds += delta
	elif current_hp > 0 and boss_fight_active:
		playtime_seconds += delta
	if shield_hp > 0 and _shield_timer > 0.0:
		_shield_timer = maxf(0.0, _shield_timer - delta)
		if _shield_timer <= 0.0:
			clear_shield()
	if _stamina_regen_delay > 0.0:
		_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	elif stamina < max_stamina:
		stamina = minf(max_stamina, stamina + STAMINA_REGEN_RATE * delta)
		stamina_changed.emit(stamina, max_stamina)


func _post_ready_sync() -> void:
	_migrate_legacy_save_if_needed()
	var inv_sys: Node = _get_inventory_system()
	if inv_sys != null and int(inv_sys.call("get_equipment_count")) == 0 and int(inv_sys.call("get_total_item_count")) == 0:
		inv_sys.call("reset_for_new_journey", current_chapter_id)
	recalculate_player_stats()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		request_input_reset("focus_out")


func _get_skill_board_system() -> Node:
	return get_node_or_null("/root/SkillBoardSystem")


func _get_inventory_system() -> Node:
	return get_node_or_null("/root/InventorySystem")


func _get_mastery_system() -> Node:
	return get_node_or_null("/root/MasterySystem")


func _get_story_toast() -> Node:
	return get_node_or_null("/root/StoryToast")


func _get_active_skill_system() -> Node:
	return get_node_or_null("/root/ActiveSkillSystem")


func _reset_energies() -> void:
	ink_energies = {
		"xuanmo": 0,
		"feibai": 0,
		"cangqing": 0,
		"hupo": 0,
		"zhusha": 0,
	}


func start_new_journey(start_room_id: String = "") -> void:
	var resolved_start: String = start_room_id
	if not resolved_start.is_empty() and not DataLoader.get_room(resolved_start).is_empty():
		current_room_id = DataLoader.resolve_room_id(resolved_start)
		current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	else:
		current_room_id = DataLoader.get_default_hub_id()
		current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	shrine_checkpoint_room_id = current_room_id
	shrine_checkpoint_lit = false
	prologue_checkpoint_room_id = current_room_id if DataLoader.is_prologue_room(current_room_id) else ""
	pending_spawn_key = "default"
	execution_active = false
	reset_all_time_scale_and_pause("new_journey")
	boss_checkpoint_room_id = ""
	boss_checkpoint_pos = Vector2.ZERO
	last_auto_save_info = {}
	defeated_enemies.clear()
	defeated_permanent_enemies.clear()
	opened_chests.clear()
	consumed_world_ids.clear()
	boss_fight_active = false
	last_save_blocked_reason = ""
	playtime_seconds = 0.0
	last_saved_at = 0
	has_pending_restore_pos = false
	pending_restore_pos = Vector2.ZERO
	last_skill_cast_id = ""
	last_skill_cast_slot = -1
	set_skill_wheel_active(false)
	inventory.clear()
	visited_rooms = {current_room_id: true}
	_unlock_teleport_for_room(current_room_id)
	_reset_energies()
	unlocked_mechanics.clear()
	unlocked_skills.clear()
	unlocked_blueprints.clear()
	debug_mind_capacity_bonus = 0
	level = 1
	xp = 0
	xp_to_next = 100
	potential_points = 0
	potential_stats = {"str": 0, "agi": 0, "vit": 0, "ink": 0}
	stamina = BASE_MAX_STAMINA
	max_stamina = BASE_MAX_STAMINA
	ink_intent = 40.0
	max_ink_intent = BASE_MAX_INK_INTENT
	prologue_sword_drawn = false
	prologue_cleared = false
	seen_micro_hints.clear()
	prologue_guides_seen.clear()
	unlocked_teleport_ids.clear()
	last_teleport_blocked_reason = ""
	unlocked_warp_pairs.clear()
	last_warp_blocked_reason = ""
	boss_defeated_ids.clear()
	has_pending_warp_landing = false
	pending_warp_landing = Vector2.ZERO
	execution_active = false
	_exec_guard_active = false
	collected_lore_ids.clear()
	unlocked_shortcuts.clear()
	chapter2_seal_opened = false
	combat_active = false
	gourd_max_charges = 3
	gourd_charges = 3
	quick_consumable_index = 0
	last_quick_item_result = {}
	ink_corruption_level = 0
	bounty_progress.clear()
	claimed_bounty_ids.clear()
	unlocked_skill_runes.clear()
	equipped_skill_runes.clear()
	ferry_trial_clears = 0
	ferry_trial_best_wave = 0
	if DataLoader.get_difficulty(difficulty_id).is_empty():
		difficulty_id = DataLoader.get_default_difficulty()

	var sb: Node = _get_skill_board_system()
	if sb != null:
		sb.call("reset")
	var ms: Node = _get_mastery_system()
	if ms != null:
		ms.call("reset")
	var inv: Node = _get_inventory_system()
	if inv != null:
		inv.call("reset_for_new_journey", current_chapter_id)
	var ask: Node = _get_active_skill_system()
	if ask != null:
		ask.call("reset")
	clear_shield()

	recalculate_player_stats()
	current_hp = max_hp
	save_game()
	hp_changed.emit(current_hp, max_hp)
	stamina_changed.emit(stamina, max_stamina)
	ink_intent_changed.emit(ink_intent, max_ink_intent)
	xp_changed.emit(level, xp, xp_to_next, potential_points)
	ink_energies_changed.emit(ink_energies.duplicate())
	chapter_changed.emit(current_chapter_id)
	inventory_changed.emit(inventory.duplicate())


func set_current_room(room_id: String) -> void:
	var rid: String = DataLoader.resolve_room_id(room_id)
	current_room_id = rid
	visited_rooms[rid] = true
	_unlock_teleport_for_room(rid)
	# 序章检查点：进入任意 pro_01..pro_04 即记录为最近激活的序章检查点
	if DataLoader.is_prologue_room(rid):
		prologue_checkpoint_room_id = rid
	var next_ch: String = DataLoader.get_room_chapter_id(rid)
	if next_ch != current_chapter_id:
		current_chapter_id = next_ch
		chapter_changed.emit(current_chapter_id)


func get_save_slot_path(slot: int) -> String:
	return SAVE_SLOT_PATHS[clampi(slot, 1, SAVE_SLOT_COUNT) - 1]


func get_active_save_path() -> String:
	return get_save_slot_path(active_save_slot)


func has_save_file(path: String = "") -> bool:
	if path.is_empty():
		path = get_active_save_path()
	return FileAccess.file_exists(path)


func _migrate_legacy_save_if_needed() -> bool:
	# 旧版单文件存档 user://inkfall_save.json 仅在 slot_1 不存在时无损迁移
	if FileAccess.file_exists(LEGACY_SAVE_PATH) and not FileAccess.file_exists(get_save_slot_path(1)):
		var text: String = FileAccess.get_file_as_string(LEGACY_SAVE_PATH)
		if not text.strip_edges().is_empty():
			var f: FileAccess = FileAccess.open(get_save_slot_path(1), FileAccess.WRITE)
			if f != null:
				f.store_string(text)
				f.close()
				return true
	return false


func _capture_player_position() -> Vector2:
	var pos: Vector2 = last_player_pos
	for n in get_tree().get_nodes_in_group("player"):
		if n is Node2D and is_instance_valid(n):
			pos = (n as Node2D).global_position
			break
	last_player_pos = pos
	return pos


func consume_pending_restore_position(room_id: String) -> Variant:
	if not has_pending_restore_pos:
		return null
	has_pending_restore_pos = false
	if DataLoader.resolve_room_id(room_id) != DataLoader.resolve_room_id(current_room_id):
		return null
	return pending_restore_pos


func save_game(path: String = "", ignore_combat_guard: bool = false, pos_override: Variant = null) -> bool:
	if path.is_empty():
		path = get_active_save_path()
	if not ignore_combat_guard:
		var save_check: Dictionary = can_save_now()
		if not bool(save_check.get("ok", false)):
			var reason: String = str(save_check.get("reason", SAVE_BLOCKED_COMBAT_REASON))
			last_save_blocked_reason = reason
			save_blocked.emit(reason)
			toast_requested.emit(reason)
			return false
	last_save_blocked_reason = ""
	var sb: Node = _get_skill_board_system()
	var inv: Node = _get_inventory_system()
	var ms: Node = _get_mastery_system()
	var ask: Node = _get_active_skill_system()
	var ppos: Vector2 = _capture_player_position()
	if typeof(pos_override) == TYPE_VECTOR2:
		ppos = pos_override as Vector2
	last_player_pos = ppos
	var now_ts: int = int(Time.get_unix_time_from_system())
	last_saved_at = now_ts

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"save_slot": active_save_slot,
		"difficulty_id": difficulty_id,
		"gourd_charges": gourd_charges,
		"gourd_max_charges": gourd_max_charges,
		"quick_consumable_index": quick_consumable_index,
		"collected_lore_ids": collected_lore_ids,
		"unlocked_shortcuts": unlocked_shortcuts,
		"consumed_world_ids": consumed_world_ids,
		"chapter2_seal_opened": chapter2_seal_opened,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"current_chapter_id": current_chapter_id,
		"current_room_id": current_room_id,
		"shrine_checkpoint_room_id": shrine_checkpoint_room_id,
		"shrine_checkpoint_lit": shrine_checkpoint_lit,
		"prologue_checkpoint_room_id": prologue_checkpoint_room_id,
		"boss_checkpoint_room_id": boss_checkpoint_room_id,
		"boss_checkpoint_pos_x": boss_checkpoint_pos.x,
		"boss_checkpoint_pos_y": boss_checkpoint_pos.y,
		"pending_spawn_key": pending_spawn_key,
		"player_pos_x": ppos.x,
		"player_pos_y": ppos.y,
		"playtime_seconds": playtime_seconds,
		"last_saved_at": now_ts,
		"defeated_enemies": defeated_enemies,
		"defeated_permanent_enemies": defeated_permanent_enemies,
		"opened_chests": opened_chests,
		"inventory": inventory,
		"visited_rooms": visited_rooms,
		"ink_energies": ink_energies,
		"level": level,
		"xp": xp,
		"xp_to_next": xp_to_next,
		"potential_points": potential_points,
		"potential_stats": potential_stats,
		"ink_intent": ink_intent,
		"prologue_sword_drawn": prologue_sword_drawn,
		"prologue_cleared": prologue_cleared,
		"boss_defeated_ids": boss_defeated_ids,
		"seen_micro_hints": seen_micro_hints,
		"prologue_guides_seen": prologue_guides_seen,
		"unlocked_teleport_ids": unlocked_teleport_ids,
		"unlocked_warp_pairs": unlocked_warp_pairs,
		"unlocked_mechanics": unlocked_mechanics,
		"unlocked_skills": unlocked_skills,
		"unlocked_blueprints": unlocked_blueprints,
		"ink_corruption_level": ink_corruption_level,
		"bounty_progress": bounty_progress,
		"claimed_bounty_ids": claimed_bounty_ids,
		"unlocked_skill_runes": unlocked_skill_runes,
		"equipped_skill_runes": equipped_skill_runes,
		"ferry_trial_clears": ferry_trial_clears,
		"ferry_trial_best_wave": ferry_trial_best_wave,
		"skill_board": sb.call("serialize") if sb != null else {},
		"inventory_system": inv.call("serialize") if inv != null else {},
		"mastery_system": ms.call("serialize") if ms != null else {},
		"active_skills": ask.call("serialize") if ask != null else {},
	}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("GameState: failed to open save file for write: %s" % path)
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	if path == get_active_save_path():
		save_slots_changed.emit()
	return true


func load_game(path: String = "") -> bool:
	if path.is_empty():
		path = get_active_save_path()
	if boss_fight_active:
		last_save_blocked_reason = SAVE_BLOCKED_BOSS_REASON
		save_blocked.emit(SAVE_BLOCKED_BOSS_REASON)
		toast_requested.emit(SAVE_BLOCKED_BOSS_REASON)
		return false
	if not has_save_file(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed as Dictionary

	var saved_room: String = str(data.get("current_room_id", DataLoader.get_default_hub_id()))
	if DataLoader.get_room(saved_room).is_empty():
		saved_room = DataLoader.get_default_hub_id()
	current_room_id = DataLoader.resolve_room_id(saved_room)
	current_chapter_id = str(data.get("current_chapter_id", DataLoader.get_room_chapter_id(current_room_id)))
	if current_chapter_id.is_empty():
		current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	var saved_cp: String = str(data.get("shrine_checkpoint_room_id", DataLoader.get_default_hub_id()))
	if DataLoader.get_room(saved_cp).is_empty():
		saved_cp = DataLoader.get_default_hub_id()
	shrine_checkpoint_room_id = DataLoader.resolve_room_id(saved_cp)
	# 旧档兼容：无 prologue_checkpoint_room_id 字段时不崩；若当前正在序章则回落到该房间
	var saved_pro_cp: String = str(data.get("prologue_checkpoint_room_id", ""))
	if not saved_pro_cp.is_empty() and DataLoader.is_prologue_room(saved_pro_cp) and not DataLoader.get_room(saved_pro_cp).is_empty():
		prologue_checkpoint_room_id = DataLoader.resolve_room_id(saved_pro_cp)
	elif DataLoader.is_prologue_room(current_room_id):
		prologue_checkpoint_room_id = DataLoader.resolve_room_id(current_room_id)
	else:
		prologue_checkpoint_room_id = ""
	pending_spawn_key = str(data.get("pending_spawn_key", "default"))
	if pending_spawn_key.is_empty():
		pending_spawn_key = "default"
	var saved_boss_cp: String = str(data.get("boss_checkpoint_room_id", ""))
	if not saved_boss_cp.is_empty() and not DataLoader.get_room(saved_boss_cp).is_empty():
		boss_checkpoint_room_id = DataLoader.resolve_room_id(saved_boss_cp)
		boss_checkpoint_pos = Vector2(float(data.get("boss_checkpoint_pos_x", 0.0)), float(data.get("boss_checkpoint_pos_y", 230.0)))
	else:
		boss_checkpoint_room_id = ""
		boss_checkpoint_pos = Vector2.ZERO
	last_auto_save_info = {}
	execution_active = false
	boss_fight_active = false
	last_save_blocked_reason = ""
	reset_all_time_scale_and_pause("load_game")
	last_skill_cast_id = ""
	last_skill_cast_slot = -1

	# 坐标恢复（旧档缺失坐标则允许回默认出生点）
	if data.has("player_pos_x") and data.has("player_pos_y"):
		var px: float = float(data.get("player_pos_x", 0.0))
		var py: float = float(data.get("player_pos_y", 230.0))
		pending_restore_pos = Vector2(px, py)
		last_player_pos = pending_restore_pos
		has_pending_restore_pos = true
	else:
		has_pending_restore_pos = false
		pending_restore_pos = Vector2.ZERO
	playtime_seconds = maxf(0.0, float(data.get("playtime_seconds", 0.0)))
	last_saved_at = int(data.get("last_saved_at", 0))

	defeated_enemies = (data.get("defeated_enemies", {}) as Dictionary).duplicate()
	defeated_permanent_enemies = (data.get("defeated_permanent_enemies", {}) as Dictionary).duplicate()
	opened_chests = (data.get("opened_chests", {}) as Dictionary).duplicate()
	visited_rooms = (data.get("visited_rooms", {current_room_id: true}) as Dictionary).duplicate()
	prologue_guides_seen = (data.get("prologue_guides_seen", {}) as Dictionary).duplicate()
	unlocked_teleport_ids.clear()
	var saved_tp: Variant = data.get("unlocked_teleport_ids", null)
	if typeof(saved_tp) == TYPE_DICTIONARY:
		for tid in (saved_tp as Dictionary).keys():
			if bool((saved_tp as Dictionary)[tid]):
				unlocked_teleport_ids[str(tid)] = true
	elif typeof(saved_tp) == TYPE_ARRAY:
		for tid2 in (saved_tp as Array):
			unlocked_teleport_ids[str(tid2)] = true
	else:
		# 旧档兼容：仅迁移已到达过且本就有引魂灯/前哨灯台的房间，绝不凭空解锁未去地点
		_migrate_teleport_unlocks_from_visited()
	# 一次性世界物件状态 + 旧 opened_chests 迁移
	consumed_world_ids.clear()
	var saved_consumed: Variant = data.get("consumed_world_ids", {})
	if typeof(saved_consumed) == TYPE_DICTIONARY:
		for wid in (saved_consumed as Dictionary).keys():
			if bool((saved_consumed as Dictionary)[wid]):
				consumed_world_ids[str(wid)] = true
	for cid in opened_chests.keys():
		if bool(opened_chests[cid]):
			var cid_s: String = str(cid)
			if not cid_s.begins_with("chest:"):
				consumed_world_ids["chest:%s" % cid_s] = true
			consumed_world_ids[str(cid)] = true

	# V9.1 配对传送点永久状态：旧档缺字段自动兼容为空集合；与 consumed_world_ids("warp:") 双源互齐
	unlocked_warp_pairs.clear()
	var saved_warp: Variant = data.get("unlocked_warp_pairs", null)
	if typeof(saved_warp) == TYPE_DICTIONARY:
		for wid_p in (saved_warp as Dictionary).keys():
			if bool((saved_warp as Dictionary)[wid_p]) and is_warp_pair_valid(str(wid_p)):
				unlocked_warp_pairs[str(wid_p)] = true
	elif typeof(saved_warp) == TYPE_ARRAY:
		for wid_p2 in (saved_warp as Array):
			if is_warp_pair_valid(str(wid_p2)):
				unlocked_warp_pairs[str(wid_p2)] = true
	_sync_warp_dual_state()
	has_pending_warp_landing = false
	pending_warp_landing = Vector2.ZERO

	_reset_energies()
	var saved_energies: Variant = data.get("ink_energies", {})
	if typeof(saved_energies) == TYPE_DICTIONARY:
		for br in INK_BRANCH_IDS:
			ink_energies[br] = maxi(0, int((saved_energies as Dictionary).get(br, 0)))

	level = maxi(1, int(data.get("level", 1)))
	xp = maxi(0, int(data.get("xp", 0)))
	xp_to_next = maxi(50, int(data.get("xp_to_next", 100 + (level - 1) * 55)))
	potential_points = maxi(0, int(data.get("potential_points", 0)))
	potential_stats = {"str": 0, "agi": 0, "vit": 0, "ink": 0}
	var saved_pot: Variant = data.get("potential_stats", {})
	if typeof(saved_pot) == TYPE_DICTIONARY:
		for pk in ["str", "agi", "vit", "ink"]:
			potential_stats[pk] = maxi(0, int((saved_pot as Dictionary).get(pk, 0)))
	ink_intent = clampf(float(data.get("ink_intent", 40.0)), 0.0, max_ink_intent)
	prologue_sword_drawn = bool(data.get("prologue_sword_drawn", false))
	prologue_cleared = bool(data.get("prologue_cleared", false))
	boss_defeated_ids.clear()
	var saved_boss_ids: Variant = data.get("boss_defeated_ids", {})
	if typeof(saved_boss_ids) == TYPE_DICTIONARY:
		for bid in (saved_boss_ids as Dictionary).keys():
			if bool((saved_boss_ids as Dictionary)[bid]):
				boss_defeated_ids[str(bid)] = true
	elif typeof(saved_boss_ids) == TYPE_ARRAY:
		for bid2 in (saved_boss_ids as Array):
			boss_defeated_ids[str(bid2)] = true
	if prologue_cleared and not boss_defeated_ids.has("pro_boss_gatekeeper"):
		boss_defeated_ids["pro_boss_gatekeeper"] = true
	shrine_checkpoint_lit = (bool(data.get("shrine_checkpoint_lit", data.has("shrine_checkpoint_room_id")))
			and not DataLoader.get_room(str(data.get("shrine_checkpoint_room_id", ""))).is_empty()
			and _room_has_teleport_lamp(shrine_checkpoint_room_id))
	if is_prologue_boss_defeated():
		ensure_chapter_lamp()
		# 兼容焚门守卫刚倒下、尚未播放完转场时写入的旧存档。
		if DataLoader.is_prologue_room(current_room_id):
			_prepare_lamp_respawn()
	seen_micro_hints = (data.get("seen_micro_hints", {}) as Dictionary).duplicate()
	var saved_diff: String = str(data.get("difficulty_id", DataLoader.get_default_difficulty()))
	if DataLoader.get_difficulty(saved_diff).is_empty() or str(DataLoader.get_difficulty(saved_diff).get("id", "")) != saved_diff:
		saved_diff = DataLoader.get_default_difficulty()
	difficulty_id = saved_diff
	var saved_gourd_max: int = clampi(int(data.get("gourd_max_charges", 3)), 3, 5)
	var saved_gourd_charges: int = clampi(int(data.get("gourd_charges", saved_gourd_max)), 0, saved_gourd_max)
	gourd_max_charges = saved_gourd_max
	gourd_charges = saved_gourd_charges
	quick_consumable_index = maxi(0, int(data.get("quick_consumable_index", 0)))
	collected_lore_ids = (data.get("collected_lore_ids", {}) as Dictionary).duplicate()
	unlocked_shortcuts = (data.get("unlocked_shortcuts", {}) as Dictionary).duplicate()
	_sync_shortcut_dual_state()
	chapter2_seal_opened = bool(data.get("chapter2_seal_opened", false))
	ink_corruption_level = clampi(int(data.get("ink_corruption_level", 0)), 0, 3)
	bounty_progress = (data.get("bounty_progress", {}) as Dictionary).duplicate(true)
	claimed_bounty_ids = (data.get("claimed_bounty_ids", {}) as Dictionary).duplicate(true)
	unlocked_skill_runes = (data.get("unlocked_skill_runes", {}) as Dictionary).duplicate(true)
	equipped_skill_runes = (data.get("equipped_skill_runes", {}) as Dictionary).duplicate(true)
	ferry_trial_clears = maxi(0, int(data.get("ferry_trial_clears", 0)))
	ferry_trial_best_wave = maxi(0, int(data.get("ferry_trial_best_wave", 0)))
	combat_active = false
	stamina = max_stamina

	var sb: Node = _get_skill_board_system()
	if sb != null:
		var sb_data: Variant = data.get("skill_board", {})
		sb.call("deserialize", sb_data if typeof(sb_data) == TYPE_DICTIONARY else {})

	var ms: Node = _get_mastery_system()
	if ms != null:
		var ms_data: Variant = data.get("mastery_system", {})
		ms.call("deserialize", ms_data if typeof(ms_data) == TYPE_DICTIONARY else {})

	var inv: Node = _get_inventory_system()
	if inv != null:
		var inv_data: Variant = data.get("inventory_system", {})
		if typeof(inv_data) == TYPE_DICTIONARY and not (inv_data as Dictionary).is_empty():
			inv.call("deserialize", inv_data as Dictionary)
		else:
			inv.call("reset_for_new_journey", current_chapter_id)
			var legacy_inv: Variant = data.get("inventory", {})
			if typeof(legacy_inv) == TYPE_DICTIONARY:
				for k in (legacy_inv as Dictionary).keys():
					inv.call("add_item", normalize_item_id(str(k)), int((legacy_inv as Dictionary)[k]), true)
	else:
		inventory = {}
		var legacy_map: Variant = data.get("inventory", {})
		if typeof(legacy_map) == TYPE_DICTIONARY:
			for k2 in (legacy_map as Dictionary).keys():
				var cid: String = normalize_item_id(str(k2))
				inventory[cid] = int(inventory.get(cid, 0)) + int((legacy_map as Dictionary)[k2])

	recalculate_player_stats()
	# 存档字段完整性：灯油葫芦上限/当前值 100% 还原（不被等级基础公式覆盖）
	gourd_max_charges = clampi(saved_gourd_max, 3, 5)
	gourd_charges = clampi(saved_gourd_charges, 0, gourd_max_charges)
	gourd_changed.emit(gourd_charges, gourd_max_charges)
	var ask: Node = _get_active_skill_system()
	if ask != null:
		var ask_data: Variant = data.get("active_skills", {})
		ask.call("deserialize", ask_data if typeof(ask_data) == TYPE_DICTIONARY else {})
	clear_shield()
	var saved_hp: int = int(data.get("current_hp", max_hp))
	current_hp = clampi(saved_hp, 1, max_hp)
	gourd_charges = clampi(gourd_charges, 0, gourd_max_charges)

	hp_changed.emit(current_hp, max_hp)
	stamina_changed.emit(stamina, max_stamina)
	ink_intent_changed.emit(ink_intent, max_ink_intent)
	xp_changed.emit(level, xp, xp_to_next, potential_points)
	ink_energies_changed.emit(ink_energies.duplicate())
	chapter_changed.emit(current_chapter_id)
	inventory_changed.emit(inventory.duplicate())
	difficulty_changed.emit(difficulty_id)
	gourd_changed.emit(gourd_charges, gourd_max_charges)
	save_slots_changed.emit()
	return true


# ---- V8 3 槽位存档接口 ----

func save_to_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var prev: int = active_save_slot
	active_save_slot = slot
	var ok: bool = save_game(get_save_slot_path(slot))
	if not ok:
		active_save_slot = prev
		return false
	save_slots_changed.emit()
	return true


func load_save_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	active_save_slot = slot
	var ok: bool = load_game(get_save_slot_path(slot))
	if not ok:
		return false
	save_slots_changed.emit()
	return true


func start_new_save_in_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	active_save_slot = slot
	var pro_start: String = DataLoader.get_prologue_start_id()
	if pro_start.is_empty() or DataLoader.get_room(pro_start).is_empty():
		pro_start = "pro_01"
	# V9.8：active_save_slot 已先设为目标槽位，start_new_journey 末尾的 save_game() 已写入该槽位；
	# 删除此处重复的整份 JSON 序列化 + 写盘（原实现连续写盘两次）。
	start_new_journey(pro_start)
	active_save_slot = slot
	save_slots_changed.emit()
	return true


func delete_save_slot(slot: int) -> bool:
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return false
	var p: String = get_save_slot_path(slot)
	if not FileAccess.file_exists(p):
		return false
	var err: int = DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if err != OK:
		return false
	save_slots_changed.emit()
	return true


func get_save_slot_summary(slot: int) -> Dictionary:
	var out: Dictionary = {
		"slot": slot, "exists": false, "path": get_save_slot_path(slot),
		"chapter_id": "", "chapter_name": "", "room_id": "", "room_name": "",
		"level": 1, "difficulty_id": "", "difficulty_name": "", "difficulty_badge": "",
		"playtime_seconds": 0.0, "last_saved_at": 0, "last_saved_text": "",
	}
	if slot < 1 or slot > SAVE_SLOT_COUNT:
		return out
	var p: String = get_save_slot_path(slot)
	if not FileAccess.file_exists(p):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return out
	var d: Dictionary = parsed as Dictionary
	var rid: String = DataLoader.resolve_room_id(str(d.get("current_room_id", "")))
	var rdef: Dictionary = DataLoader.get_room(rid)
	var cid: String = str(d.get("current_chapter_id", DataLoader.get_room_chapter_id(rid)))
	var chdef: Dictionary = DataLoader.get_chapter(cid)
	var did: String = str(d.get("difficulty_id", "normal"))
	var ddef: Dictionary = DataLoader.get_difficulty(did)
	var ts: int = int(d.get("last_saved_at", 0))
	out["exists"] = true
	out["chapter_id"] = cid
	out["chapter_name"] = str(chdef.get("name", cid))
	out["room_id"] = rid
	out["room_name"] = str(rdef.get("name", rid))
	out["level"] = int(d.get("level", 1))
	out["difficulty_id"] = did
	out["difficulty_name"] = str(ddef.get("name", did))
	out["difficulty_badge"] = str(ddef.get("badge", ddef.get("name", did)))
	out["playtime_seconds"] = float(d.get("playtime_seconds", 0.0))
	out["last_saved_at"] = ts
	if ts > 0:
		out["last_saved_text"] = Time.get_datetime_string_from_unix_time(ts, true)
	return out


func get_save_slots_info() -> Array[Dictionary]:
	var arr: Array[Dictionary] = []
	for s in range(1, SAVE_SLOT_COUNT + 1):
		arr.append(get_save_slot_summary(s))
	return arr


# ---- V8 一次性世界物件 consumed_world_ids 统一 API ----

func make_world_id(kind: String, config_id: String, room_id: String = "", index: int = -1) -> String:
	var rid: String = room_id if not room_id.is_empty() else current_room_id
	if index >= 0:
		return "%s:%s:%s:%d" % [kind, rid, config_id, index]
	return "%s:%s:%s" % [kind, rid, config_id]


func mark_world_consumed(world_id: String, save_now: bool = true) -> bool:
	if world_id.is_empty():
		return false
	if bool(consumed_world_ids.get(world_id, false)):
		return false
	consumed_world_ids[world_id] = true
	world_object_consumed.emit(world_id)
	if save_now:
		save_game()
	return true


func is_world_consumed(world_id: String) -> bool:
	if world_id.is_empty():
		return false
	return bool(consumed_world_ids.get(world_id, false))


func is_world_object_consumed(kind: String, config_id: String, room_id: String = "", index: int = -1) -> bool:
	if is_world_consumed(make_world_id(kind, config_id, room_id, index)):
		return true
	if kind == "chest" and is_world_consumed("chest:%s" % config_id):
		return true
	return false


func story_world_id(room_id: String, trigger_key: String) -> String:
	return make_world_id("story", trigger_key, room_id)


func consume_story_trigger_once(room_id: String, trigger_key: String) -> bool:
	# 返回 true 表示首次触发（可展示/执行）；on_enter/on_shrine 等常驻提示不在此列
	if trigger_key.is_empty() or trigger_key == "on_enter" or trigger_key == "on_shrine":
		return true
	var wid: String = story_world_id(room_id, trigger_key)
	if is_world_consumed(wid):
		return false
	mark_world_consumed(wid, true)
	return true


# ---- V8 Boss 战禁存 / 时停技能轮盘 ----

func set_boss_fight_active(active: bool) -> void:
	boss_fight_active = active
	if not active:
		last_save_blocked_reason = ""


# ---- V9.4 单一真相源时间缩放管理器（全工程唯一允许写 Engine.time_scale 的位置） ----
## 所有短时顿帧/慢动作带真实单调时钟硬截止；无活跃请求无条件恢复 1.0；禁止各脚本裸写 Engine.time_scale。
func _apply_time_scale(scale_val: float) -> void:
	var clamped: float = 0.0 if _freeze_active else clampf(scale_val, TIME_SCALE_MIN, 1.0)
	_time_stop_scale_current = clamped
	Engine.time_scale = clamped


func _put_time_scale_request(tag: String, scale_val: float, expire_ms: int, duration_ms: int, kind: String) -> float:
	if tag.is_empty():
		return Engine.time_scale
	var clamped: float = clampf(scale_val, TIME_SCALE_MIN, 1.0)
	_time_scale_requests[tag] = {
		"tag": tag,
		"scale": clamped,
		"expire_ms": maxi(0, expire_ms),
		"started_ms": Time.get_ticks_msec(),
		"duration_ms": maxi(1, duration_ms),
		"kind": kind,
	}
	_tick_time_scale_requests()
	return clamped


## 公共请求接口：tag 可并发/覆盖；hitstop<=220ms、slowmo<=450ms 硬夹紧；scale 下限夹紧防 0 死锁。
func request_time_scale(tag: String, scale_val: float, duration_ms: int, kind: String = "generic") -> float:
	if tag.is_empty():
		return Engine.time_scale
	var dur: int = maxi(1, duration_ms)
	if kind == "hitstop":
		dur = mini(dur, HITSTOP_HARD_MAX_MS)
	else:
		dur = mini(dur, SLOWMO_HARD_MAX_MS)
	return _put_time_scale_request(tag, scale_val, Time.get_ticks_msec() + dur, dur, kind)


func release_time_scale(tag: String) -> void:
	if _time_scale_requests.has(tag):
		_time_scale_requests.erase(tag)
		_tick_time_scale_requests()


## 强制复位全部时间缩放请求与暂停源（切房/受击打断/死亡/场景卸载/关闭菜单/退出轮盘统一调用）。
func reset_all_time_scale_and_pause(reason: String = "") -> void:
	_time_scale_requests.clear()
	_is_hitstop_active = false
	_slowmo_active = false
	_slowmo_active_scale = 1.0
	_time_stop_restoring = false
	_hitstop_token += 1
	_slowmo_token += 1
	last_time_scale_reset_reason = reason
	time_scale_reset_count += 1
	if skill_wheel_active:
		skill_wheel_active = false
		skill_wheel_changed.emit(false)
	_freeze_sources.clear()
	_freeze_active = false
	_pause_sources.clear()
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	_apply_time_scale(1.0)


func clear_time_scale_requests(reason: String = "") -> void:
	_time_scale_requests.clear()
	_is_hitstop_active = false
	_slowmo_active = false
	_slowmo_active_scale = 1.0
	if not reason.is_empty():
		last_time_scale_reset_reason = reason
	_tick_time_scale_requests()


func _tick_time_scale_requests() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if not _time_scale_requests.is_empty():
		for key in _time_scale_requests.keys():
			var req: Dictionary = _time_scale_requests[key] as Dictionary
			if int(req.get("expire_ms", 0)) <= now_ms:
				_time_scale_requests.erase(key)
	_is_hitstop_active = _time_scale_requests.has(TIME_SCALE_TAG_HITSTOP)
	_slowmo_active = _time_scale_requests.has(TIME_SCALE_TAG_SLOWMO)
	if _slowmo_active:
		_slowmo_active_scale = float((_time_scale_requests[TIME_SCALE_TAG_SLOWMO] as Dictionary).get("scale", 1.0))
	if _freeze_active or not _freeze_sources.is_empty():
		# V9.7 技能轮盘真时停：经唯一 TimeScale 管理器 freeze 通道写 time_scale=0.0 且 paused=true
		_freeze_active = not _freeze_sources.is_empty()
		_apply_time_scale(0.0)
		return
	if _time_scale_requests.is_empty():
		_apply_time_scale(1.0)
		return
	var active_scale: float = 1.0
	for key2 in _time_scale_requests.keys():
		var req2: Dictionary = _time_scale_requests[key2] as Dictionary
		active_scale = minf(active_scale, float(req2.get("scale", 1.0)))
	_apply_time_scale(active_scale)


func get_active_time_scale_requests() -> Array[Dictionary]:
	_tick_time_scale_requests()
	var out: Array[Dictionary] = []
	for key in _time_scale_requests.keys():
		out.append((_time_scale_requests[key] as Dictionary).duplicate(true))
	return out


func has_time_scale_request(tag: String) -> bool:
	_tick_time_scale_requests()
	return _time_scale_requests.has(tag)


func get_time_scale_deadline_ms(tag: String) -> int:
	if not _time_scale_requests.has(tag):
		return -1
	return int((_time_scale_requests[tag] as Dictionary).get("expire_ms", -1))


func get_time_scale_request_scale(tag: String) -> float:
	if not _time_scale_requests.has(tag):
		return 1.0
	return float((_time_scale_requests[tag] as Dictionary).get("scale", 1.0))


# ---- V8.4 多源暂停栈（SceneTree.paused 真时停） ----
func push_pause_source(source: String) -> void:
	if source.is_empty():
		return
	_pause_sources[source] = true
	_sync_tree_paused()


func pop_pause_source(source: String) -> void:
	if source.is_empty():
		return
	_pause_sources.erase(source)
	_sync_tree_paused()


func has_pause_source(source: String) -> bool:
	return bool(_pause_sources.get(source, false))


func has_other_pause_source(source: String) -> bool:
	for k in _pause_sources.keys():
		if str(k) != source and bool(_pause_sources[k]):
			return true
	return false


func get_pause_sources() -> Array[String]:
	var out: Array[String] = []
	for k in _pause_sources.keys():
		if bool(_pause_sources[k]):
			out.append(str(k))
	return out


func is_modal_paused() -> bool:
	return has_pause_source("modal")


func set_modal_pause(active: bool) -> void:
	if active:
		push_pause_source("modal")
	else:
		pop_pause_source("modal")
		# V9.4 关闭菜单保底：释放短时缩放残留并确保 time_scale=1.0；仅无其它暂停源时解除树暂停
		if not has_pause_source("skill_wheel"):
			clear_time_scale_requests("modal_close")


func _sync_tree_paused() -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = not _pause_sources.is_empty()


func clear_pause_sources() -> void:
	_pause_sources.clear()
	_freeze_sources.clear()
	_freeze_active = false
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = false
	# V9.4 清暂停源同时清时间缩放请求并复位 1.0
	clear_time_scale_requests("clear_pause_sources")
	_apply_time_scale(1.0)


func is_boss_fight_active() -> bool:
	return boss_fight_active


func can_save_now() -> Dictionary:
	if boss_fight_active:
		return {"ok": false, "reason": SAVE_BLOCKED_BOSS_REASON}
	if is_in_active_combat():
		return {"ok": false, "reason": SAVE_BLOCKED_COMBAT_REASON}
	return {"ok": true, "reason": ""}


## V8.1 非战斗随时可存：Boss 战或存在已警觉/追击/交战的敌怪时视为战斗中
func is_in_active_combat() -> bool:
	if boss_fight_active:
		return true
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	for node in tree.get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		if node is Node2D and (node as Node2D).is_queued_for_deletion():
			continue
		if node.has_method("is_dead_state") and bool(node.call("is_dead_state")):
			continue
		if node.has_method("is_in_active_combat") and bool(node.call("is_in_active_combat")):
			return true
		var alert_v: Variant = node.get("_alerted")
		if alert_v != null and bool(alert_v):
			return true
		if node.is_in_group("bosses") and node.get("awake") != null and bool(node.get("awake")):
			return true
	return false


## V8.1 传送解锁制 API
func _room_has_teleport_lamp(room_id: String) -> bool:
	var rid: String = DataLoader.resolve_room_id(room_id)
	var r: Dictionary = DataLoader.get_room(rid)
	if r.is_empty():
		return false
	if bool(r.get("has_shrine_lamp", false)):
		return true
	var bc: Variant = r.get("boss_checkpoint", null)
	return typeof(bc) == TYPE_DICTIONARY and not (bc as Dictionary).is_empty()


func _unlock_teleport_for_room(room_id: String) -> bool:
	var rid: String = DataLoader.resolve_room_id(room_id)
	if not _room_has_teleport_lamp(rid):
		return false
	return unlock_teleport(rid, false)


func _migrate_teleport_unlocks_from_visited() -> void:
	for rid_v in visited_rooms.keys():
		var rid: String = str(rid_v)
		if bool(visited_rooms[rid_v]) and _room_has_teleport_lamp(rid):
			unlocked_teleport_ids[DataLoader.resolve_room_id(rid)] = true


func unlock_teleport(room_id: String, save_now: bool = false) -> bool:
	if room_id.is_empty():
		return false
	var rid: String = DataLoader.resolve_room_id(room_id)
	if DataLoader.get_room(rid).is_empty():
		return false
	if bool(unlocked_teleport_ids.get(rid, false)):
		return false
	unlocked_teleport_ids[rid] = true
	teleport_unlocked.emit(rid)
	if save_now:
		save_game()
	return true


func is_teleport_unlocked(room_id: String) -> bool:
	var rid: String = DataLoader.resolve_room_id(room_id)
	return bool(unlocked_teleport_ids.get(rid, false))


func get_unlocked_teleport_ids() -> Array[String]:
	var out: Array[String] = []
	for rid_v in unlocked_teleport_ids.keys():
		if bool(unlocked_teleport_ids[rid_v]):
			out.append(str(rid_v))
	return out


func request_teleport(room_id: String) -> bool:
	var rid: String = DataLoader.resolve_room_id(room_id)
	if DataLoader.get_room(rid).is_empty():
		last_teleport_blocked_reason = "未知的引魂灯"
		return false
	if boss_fight_active:
		last_teleport_blocked_reason = SAVE_BLOCKED_BOSS_REASON
		toast_requested.emit(SAVE_BLOCKED_BOSS_REASON)
		return false
	# V9.7 门禁真理源：未击败序章 Boss「焚门守卫」前，传送菜单绝不可跳往 camp_temple / ch1_*
	if not is_prologue_boss_defeated() and not DataLoader.is_prologue_room(rid):
		last_teleport_blocked_reason = WARP_GATE_BLOCKED_REASON
		toast_requested.emit("山门未开 · 需先击败序章焚门守卫")
		return false
	if not is_teleport_unlocked(rid):
		last_teleport_blocked_reason = "灯未点亮"
		toast_requested.emit("灯未点亮 · 尚不可传送")
		return false
	var from_rid: String = DataLoader.resolve_room_id(current_room_id)
	if rid == from_rid:
		last_teleport_blocked_reason = "已在当前灯位"
		return false
	# V8.4 双向互传：出发/目标两盏已点亮引魂灯均保持登记，往返永不失效
	if _room_has_teleport_lamp(from_rid):
		unlocked_teleport_ids[from_rid] = true
	unlocked_teleport_ids[rid] = true
	last_teleport_blocked_reason = ""
	current_room_id = rid
	visited_rooms[rid] = true
	pending_spawn_key = "default"
	var ch_id: String = DataLoader.get_room_chapter_id(rid)
	if not ch_id.is_empty() and ch_id != current_chapter_id:
		current_chapter_id = ch_id
		chapter_changed.emit(current_chapter_id)
	return true


## V8.4 传送可达性查询（UI/测试共用：当前所在灯禁用自传，未点亮拒传，其余已点亮节点均可互传）
func get_teleport_status(room_id: String) -> Dictionary:
	var rid: String = DataLoader.resolve_room_id(room_id)
	if DataLoader.get_room(rid).is_empty():
		return {"ok": false, "reason": "未知的引魂灯", "unlocked": false, "is_current": false}
	var cur: bool = rid == DataLoader.resolve_room_id(current_room_id)
	if boss_fight_active:
		return {"ok": false, "reason": SAVE_BLOCKED_BOSS_REASON, "unlocked": is_teleport_unlocked(rid), "is_current": cur}
	if not is_teleport_unlocked(rid):
		return {"ok": false, "reason": "灯未点亮", "unlocked": false, "is_current": cur}
	if cur:
		return {"ok": false, "reason": "已在当前灯位", "unlocked": true, "is_current": true}
	return {"ok": true, "reason": "", "unlocked": true, "is_current": false}


# ---- V9.1 配对双向便捷传送点（先到 point_b 开启 → 两端永久双向互传；与引魂灯规则互相独立） ----

func get_warp_world_id(pair_id: String) -> String:
	return "warp:%s" % pair_id


func is_warp_pair_valid(pair_id: String) -> bool:
	if pair_id.is_empty():
		return false
	var pair: Dictionary = DataLoader.get_warp_pair(pair_id)
	if pair.is_empty():
		return false
	return DataLoader.validate_warp_pair(pair)


## 硬门禁：V9.2 允许同章内部配对通行（含序章内部 pro_*↔pro_*），仍绝不跨序章↔第一章
func is_warp_passage_allowed(room_a: String, room_b: String) -> bool:
	var ra: String = DataLoader.resolve_room_id(room_a)
	var rb: String = DataLoader.resolve_room_id(room_b)
	if DataLoader.get_room(ra).is_empty() or DataLoader.get_room(rb).is_empty():
		return false
	if ra == rb:
		return false
	var ca: String = DataLoader.get_room_chapter_id(ra)
	var cb: String = DataLoader.get_room_chapter_id(rb)
	if ca.is_empty() or cb.is_empty() or ca != cb:
		return false
	# 红线：绝不允许序章与第一章跨章通行
	if DataLoader.is_prologue_room(ra) != DataLoader.is_prologue_room(rb):
		return false
	if ra.begins_with("pro_") != rb.begins_with("pro_"):
		return false
	return true


## 在 point_b 开启配对传送点：永久写入 unlocked_warp_pairs + consumed_world_ids("warp:<pair_id>")
func unlock_warp_pair(pair_id: String, save_now: bool = true) -> bool:
	if not is_warp_pair_valid(pair_id):
		return false
	if is_warp_pair_unlocked(pair_id):
		return false
	unlocked_warp_pairs[pair_id] = true
	consumed_world_ids[get_warp_world_id(pair_id)] = true
	warp_pair_unlocked.emit(pair_id)
	if save_now and bool(can_save_now().get("ok", false)):
		save_game()
	return true


func is_warp_pair_unlocked(pair_id: String) -> bool:
	if pair_id.is_empty():
		return false
	if bool(unlocked_warp_pairs.get(pair_id, false)):
		return true
	if bool(consumed_world_ids.get(get_warp_world_id(pair_id), false)):
		return true
	return false


func get_unlocked_warp_pair_ids() -> Array[String]:
	var out: Array[String] = []
	for pid_v in unlocked_warp_pairs.keys():
		if bool(unlocked_warp_pairs[pid_v]) and is_warp_pair_valid(str(pid_v)) and not out.has(str(pid_v)):
			out.append(str(pid_v))
	for wid_v in consumed_world_ids.keys():
		var wid: String = str(wid_v)
		if bool(consumed_world_ids[wid_v]) and wid.begins_with("warp:"):
			var pid2: String = wid.substr("warp:".length())
			if is_warp_pair_valid(pid2) and not out.has(pid2):
				out.append(pid2)
	out.sort()
	return out


func _sync_warp_dual_state() -> void:
	# 双源互齐：unlocked_warp_pairs ↔ consumed_world_ids("warp:<pair_id>")，非法/跨序章条目剔除
	for pid_v in unlocked_warp_pairs.keys():
		var pid: String = str(pid_v)
		if bool(unlocked_warp_pairs[pid_v]) and is_warp_pair_valid(pid):
			consumed_world_ids[get_warp_world_id(pid)] = true
		elif not is_warp_pair_valid(pid):
			unlocked_warp_pairs.erase(pid_v)
	for wid_v in consumed_world_ids.keys():
		var wid: String = str(wid_v)
		if not bool(consumed_world_ids[wid_v]) or not wid.begins_with("warp:"):
			continue
		var pid2: String = wid.substr("warp:".length())
		if is_warp_pair_valid(pid2):
			unlocked_warp_pairs[pid2] = true


func get_warp_pair_status(pair_id: String) -> Dictionary:
	if not is_warp_pair_valid(pair_id):
		return {"valid": false, "unlocked": false, "reason": WARP_GATE_BLOCKED_REASON}
	var unlocked: bool = is_warp_pair_unlocked(pair_id)
	return {"valid": true, "unlocked": unlocked, "reason": "" if unlocked else WARP_LOCKED_REASON}


## 配对传送请求：from_end = "a"/"b"；成功时登记当前房间 + 目标落点，由 SceneRouter 接管墨水淡入淡出
func request_warp_pair(pair_id: String, from_end: String) -> bool:
	last_warp_blocked_reason = ""
	var end_key: String = "point_a" if from_end == "a" else ("point_b" if from_end == "b" else "")
	if end_key.is_empty() or not is_warp_pair_valid(pair_id):
		last_warp_blocked_reason = WARP_GATE_BLOCKED_REASON
		return false
	if boss_fight_active:
		last_warp_blocked_reason = SAVE_BLOCKED_BOSS_REASON
		toast_requested.emit(SAVE_BLOCKED_BOSS_REASON)
		return false
	if not is_warp_pair_unlocked(pair_id):
		last_warp_blocked_reason = WARP_LOCKED_REASON
		return false
	var pair: Dictionary = DataLoader.get_warp_pair(pair_id)
	var from_ep: Dictionary = pair.get(end_key, {}) as Dictionary
	var to_ep: Dictionary = pair.get("point_b" if from_end == "a" else "point_a", {}) as Dictionary
	var from_room: String = DataLoader.resolve_room_id(str(from_ep.get("room_id", "")))
	var to_room: String = DataLoader.resolve_room_id(str(to_ep.get("room_id", "")))
	if DataLoader.resolve_room_id(current_room_id) != from_room:
		last_warp_blocked_reason = "位置不符"
		return false
	# 红线门禁：严禁跨越序章↔第一章；未击败焚门守卫前绝无提前进入 camp_temple/第一章通道
	if not is_warp_passage_allowed(from_room, to_room):
		last_warp_blocked_reason = WARP_GATE_BLOCKED_REASON
		return false
	if not is_prologue_boss_defeated() and not DataLoader.is_prologue_room(to_room):
		last_warp_blocked_reason = WARP_GATE_BLOCKED_REASON
		return false
	if not is_prologue_boss_defeated() and (DataLoader.is_prologue_room(from_room) and not DataLoader.is_prologue_room(to_room)):
		last_warp_blocked_reason = WARP_GATE_BLOCKED_REASON
		return false
	# 未击败序章 Boss 焚门守卫：仅允许两端均属序章的序章内部配对；绝不落 camp_temple/ch1_*
	if not is_prologue_boss_defeated() and (not DataLoader.is_prologue_room(from_room) or not DataLoader.is_prologue_room(to_room)):
		if DataLoader.is_prologue_room(from_room) or DataLoader.is_prologue_room(to_room):
			last_warp_blocked_reason = WARP_GATE_BLOCKED_REASON
			return false
	var target_x: float = float(to_ep.get("x", 0.0)) + float(to_ep.get("landing_offset_x", 0.0))
	var target_y: float = float(to_ep.get("y", 230.0))
	pending_warp_landing = Vector2(target_x, target_y)
	has_pending_warp_landing = true
	current_room_id = to_room
	visited_rooms[to_room] = true
	pending_spawn_key = "default"
	var ch_id: String = DataLoader.get_room_chapter_id(to_room)
	if not ch_id.is_empty() and ch_id != current_chapter_id:
		current_chapter_id = ch_id
		chapter_changed.emit(current_chapter_id)
	last_warp_blocked_reason = ""
	warp_pair_used.emit(pair_id, from_end, to_room)
	return true


func consume_pending_warp_landing(room_id: String) -> Variant:
	if not has_pending_warp_landing:
		return null
	has_pending_warp_landing = false
	if DataLoader.resolve_room_id(room_id) != DataLoader.resolve_room_id(current_room_id):
		return null
	return pending_warp_landing


## V8.1 序章事件驱动微引导：只在序章房间显示，首次触发后记录，离开序章不再显示
func request_prologue_guide(key: String, text: String, duration: float = 2.8) -> bool:
	if key.is_empty() or text.is_empty():
		return false
	if not DataLoader.is_prologue_room(current_room_id):
		return false
	if bool(prologue_guides_seen.get(key, false)):
		return false
	prologue_guides_seen[key] = true
	prologue_guide_requested.emit(key, text, duration)
	return true


func has_seen_prologue_guide(key: String) -> bool:
	return bool(prologue_guides_seen.get(key, false))


func force_abort_execution(reason: String = "timeout") -> void:
	execution_active = false
	_exec_guard_active = false
	execution_force_reset.emit(reason)
	if not skill_wheel_active:
		clear_time_scale_requests("abort_execution")


func can_load_now() -> Dictionary:
	if boss_fight_active:
		return {"ok": false, "reason": SAVE_BLOCKED_BOSS_REASON}
	return {"ok": true, "reason": ""}


func get_boss_save_block_reason() -> String:
	return SAVE_BLOCKED_BOSS_REASON if boss_fight_active else ""


func get_execute_boss_pct() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("execute_boss_pct", EXECUTE_CONFIG_DEFAULTS["execute_boss_pct"])), 0.0, 1.0)


func get_execute_mob_kill() -> bool:
	var def: Dictionary = get_difficulty_def()
	return bool(def.get("execute_mob_kill", EXECUTE_CONFIG_DEFAULTS["execute_mob_kill"]))


func get_execute_mob_hp_pct() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("execute_mob_hp_pct", EXECUTE_CONFIG_DEFAULTS["execute_mob_hp_pct"])), 0.0, 1.0)


func get_execute_mob_damage_pct() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("execute_mob_damage_pct", EXECUTE_CONFIG_DEFAULTS["execute_mob_damage_pct"])), 0.0, 1.0)


func get_execute_mob_panel_mult() -> float:
	var def: Dictionary = get_difficulty_def()
	return maxf(1.0, float(def.get("execute_mob_panel_mult", EXECUTE_CONFIG_DEFAULTS["execute_mob_panel_mult"])))


func get_execute_boss_panel_mult() -> float:
	var def: Dictionary = get_difficulty_def()
	return maxf(1.0, float(def.get("execute_boss_panel_mult", EXECUTE_CONFIG_DEFAULTS["execute_boss_panel_mult"])))


func get_execute_boss_max_pct() -> float:
	var def: Dictionary = get_difficulty_def()
	var floor_pct: float = get_execute_boss_pct()
	return clampf(float(def.get("execute_boss_max_pct", EXECUTE_CONFIG_DEFAULTS["execute_boss_max_pct"])), floor_pct, 0.95)


## V9.7 旧存档物品 ID 兼容入口（与 DataLoader/InventorySystem 共用同一张映射表）。
func normalize_item_id(item_id: String) -> String:
	return DataLoader.normalize_item_id(item_id)


func get_legacy_item_id_aliases() -> Dictionary:
	return DataLoader.get_legacy_item_id_aliases()


## V9 当前装备武器模板 id：从装备实例 -> items.json weapon_type -> 模板表解析；未知/缺失回退 "sword"。
func get_equipped_template_id() -> String:
	var inv: Node = _get_inventory_system()
	if inv == null:
		return "sword"
	var inst: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	if inst.is_empty():
		return "sword"
	var iid: String = str(inst.get("item_id", ""))
	return DataLoader.resolve_weapon_type_id(str((DataLoader.get_item(iid) as Dictionary).get("weapon_type", "")), "weapon")


func get_equipped_weapon_def() -> Dictionary:
	var inv: Node = _get_inventory_system()
	if inv == null:
		return {}
	var inst: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	if inst.is_empty():
		return {}
	return DataLoader.get_item(str(inst.get("item_id", "")))


func get_equipped_weapon_rarity() -> String:
	var def: Dictionary = get_equipped_weapon_def()
	return str(def.get("rarity", "common"))


## V9 两层架构：伤害 = (面板基础攻击 × 招式 dmg_mult + 招式固定底值) × (1+attack_pct) × 终结加成；品质只通过武器面板/词条缩放，不改招式。
func compute_weapon_step_damage(step: Dictionary, is_crit: bool = false) -> int:
	var st: Dictionary = computed_stats
	var atk_pct_mult: float = 1.0 + maxf(0.0, float(st.get("attack_pct", 0.0)))
	var atk_val: float = float(int(st.get("attack", 0)))
	var dmg_mult: float = float(step.get("dmg_mult", 1.0))
	var flat: float = float(step.get("flat_damage", step.get("damage", 0.0)))
	var heavy_mult: float = 1.0
	if bool(step.get("is_finisher", false)):
		heavy_mult = 1.0 + maxf(0.0, float(st.get("heavy_bonus_dmg", 0.0)))
	var base_damage: int = int(round((atk_val * dmg_mult + flat) * atk_pct_mult * heavy_mult))
	if not is_crit:
		return maxi(1, base_damage)
	var crit_mult: float = float(step.get("crit_mult", 1.65)) + float(st.get("crit_damage", 0.0))
	return maxi(1, int(round(float(base_damage) * crit_mult)))


func refill_ink_intent() -> void:
	ink_intent = max_ink_intent
	ink_intent_changed.emit(ink_intent, max_ink_intent)


## V8.4 当前实际面板攻击力（统一口径：武器基础/强化/灵盘/词条/潜能汇总后的 attack × (1+attack_pct)）
func get_panel_attack() -> float:
	var st: Dictionary = computed_stats
	var base_atk: float = maxf(0.0, float(st.get("attack", 0)))
	var pct_mult: float = 1.0 + maxf(0.0, float(st.get("attack_pct", 0.0)))
	return base_atk * pct_mult


## 与 Player 普攻完全同口径的单次非暴击伤害（用于斩杀伤害下限，杜绝平 A 能秒而斩杀杀不死）
func compute_light_attack_damage(attack_id: String = "light_1", is_crit: bool = false) -> int:
	var data: Dictionary = DataLoader.get_attack(attack_id)
	if data.is_empty():
		return 0
	var st: Dictionary = computed_stats
	var atk_pct_mult: float = 1.0 + maxf(0.0, float(st.get("attack_pct", 0.0)))
	var is_heavy_atk: bool = (attack_id == "light_4" or attack_id == "plunge")
	var heavy_mult: float = (1.0 + maxf(0.0, float(st.get("heavy_bonus_dmg", 0.0)))) if is_heavy_atk else 1.0
	var base_damage: int = int(round(float(int(data.get("damage", 24)) + int(st.get("attack", 0))) * atk_pct_mult * heavy_mult))
	if not is_crit:
		return maxi(1, base_damage)
	var crit_mult: float = float(data.get("crit_mult", 1.65)) + float(st.get("crit_damage", 0.0))
	return maxi(1, int(round(float(base_damage) * crit_mult)))


func get_light_attack_reference_damage() -> int:
	var best: int = 1
	for aid in ["light_1", "light_2", "light_3", "light_4", "air_1", "air_2", "plunge"]:
		best = maxi(best, compute_light_attack_damage(str(aid), false))
	return best


## V8.4 「一笔绝墨」统一伤害公式：严格挂钩实际面板攻击力 + 配置倍率/保底/上限
func compute_execute_damage(target_max_hp: int, is_boss: bool = false, _target_current_hp: int = 0) -> int:
	var mx: int = maxi(1, target_max_hp)
	var panel_atk: float = get_panel_attack()
	if is_boss:
		var pct_dmg: int = int(round(float(mx) * get_execute_boss_pct()))
		var panel_dmg: int = int(round(panel_atk * get_execute_boss_panel_mult()))
		var dmg_b: int = maxi(pct_dmg, panel_dmg)
		# 高难上限约束：绝不从满血一刀融化 Boss（保留 V8.2 不秒杀定位）
		var cap_b: int = maxi(1, int(floor(float(mx) * get_execute_boss_max_pct())))
		dmg_b = mini(dmg_b, maxi(pct_dmg, cap_b))
		return maxi(1, dmg_b)
	var pct_dmg_m: int = int(round(float(mx) * get_execute_mob_damage_pct()))
	var panel_dmg_m: int = int(round(panel_atk * get_execute_mob_panel_mult()))
	var light_floor: int = get_light_attack_reference_damage()
	return maxi(1, maxi(maxi(panel_dmg_m, pct_dmg_m), light_floor))


func set_skill_wheel_active(active: bool) -> void:
	if active:
		if skill_wheel_active:
			return
		if current_hp <= 0 or execution_active:
			return
		if has_other_pause_source("skill_wheel"):
			return
		var router: Node = get_node_or_null("/root/SceneRouter")
		if router != null and bool(router.get("is_transitioning")):
			return
		# V9.7 真·全时停：清空顿帧/慢动作请求后经唯一 freeze API 写 time_scale=0.0 + paused=true
		clear_time_scale_requests("skill_wheel_open")
		_time_stop_restoring = false
		skill_wheel_active = true
		acquire_time_freeze("skill_wheel")
		push_pause_source("skill_wheel")
		_set_time_stop_audio(true)
		skill_wheel_changed.emit(true)
		return
	var was: bool = skill_wheel_active
	skill_wheel_active = false
	release_time_freeze("skill_wheel")
	pop_pause_source("skill_wheel")
	if was:
		_time_stop_restoring = false
		_set_time_stop_audio(false)
		# 退出轮盘强制保底复位：清理所有时间缩放残留并确保 1.0
		clear_time_scale_requests("skill_wheel_close")
		_freeze_active = false
		_apply_time_scale(1.0)
		skill_wheel_changed.emit(false)


func _process_time_stop_blend(_real_dt: float) -> void:
	# V9.7 真时停由 freeze 通道统一写 0.0；非时停自动复位 1.0
	if _freeze_active or not _freeze_sources.is_empty():
		_freeze_active = not _freeze_sources.is_empty()
		_apply_time_scale(0.0)


## V9.7 唯一 TimeScale 管理器 freeze API：技能轮盘时停（time_scale=0.0 + paused=true），退出/打断即释放复位 1.0。
func acquire_time_freeze(source: String = "skill_wheel") -> bool:
	if source.is_empty():
		return false
	_freeze_sources[source] = true
	_freeze_active = true
	_apply_time_scale(0.0)
	return true


func release_time_freeze(source: String = "skill_wheel") -> void:
	if source.is_empty():
		return
	_freeze_sources.erase(source)
	if _freeze_sources.is_empty():
		_freeze_active = false
		_apply_time_scale(1.0)


func is_time_frozen() -> bool:
	return not _freeze_sources.is_empty()


func get_time_freeze_sources() -> Array[String]:
	var out: Array[String] = []
	for k in _freeze_sources.keys():
		if bool(_freeze_sources[k]):
			out.append(str(k))
	return out


func mark_boss_defeated(boss_id: String) -> void:
	if boss_id.is_empty():
		return
	boss_defeated_ids[boss_id] = true


func is_boss_defeated(boss_id: String) -> bool:
	return bool(boss_defeated_ids.get(boss_id, false))


func is_prologue_boss_defeated() -> bool:
	return prologue_cleared or bool(boss_defeated_ids.get("pro_boss_gatekeeper", false))


func _set_time_stop_audio(active: bool) -> void:
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("set_time_stop_audio_active"):
		am.call("set_time_stop_audio_active", active)


func _restore_time_scale() -> void:
	_tick_time_scale_requests()


func is_skill_wheel_active() -> bool:
	return skill_wheel_active


func is_time_stop_active() -> bool:
	return skill_wheel_active


func is_time_stop_restoring() -> bool:
	return _time_stop_restoring


func get_time_stop_blend_scale() -> float:
	return _time_stop_scale_current


# ---- Difficulty / Gourd / Lore / Shortcuts (V7) ----

func get_difficulty_def() -> Dictionary:
	return DataLoader.get_difficulty(difficulty_id)


func get_difficulty_mult(key: String, default_value: float = 1.0) -> float:
	var def: Dictionary = get_difficulty_def()
	return float(def.get(key, default_value)) if not def.is_empty() else default_value


## V8.2 弹反 Boss 韧性单次立扣比例（按难度外置 data/difficulty.json）
func get_parry_boss_poise_pct() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("parry_boss_poise_pct", PARRY_CONFIG_DEFAULTS["parry_boss_poise_pct"])), 0.05, 1.0)


## V8.2 完美弹反硬直窗口（story 1.4 / normal 1.1 / hard 1.0 / nightmare 0.85）
func get_parry_stagger_sec() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("parry_stagger_sec", PARRY_CONFIG_DEFAULTS["parry_stagger_sec"])), 0.3, 2.2)


## V8.2 韧性回复冷却秒数（弹反/受击/硬直后重置，默认 4.5s）
func get_posture_regen_delay() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("posture_regen_delay", POSTURE_REGEN_DELAY_DEFAULT)), 0.0, 12.0)


## V8.2 韧性回复速率血量阶梯：>75% 正常；<=75% 0.75x；<=50% 0.5x；<=25% 0.05x（几乎不回）
func get_poise_regen_mult_for_hp(hp_ratio: float) -> float:
	var r: float = clampf(hp_ratio, 0.0, 1.0)
	if r <= 0.25:
		return 0.05
	if r <= 0.50:
		return 0.5
	if r <= 0.75:
		return 0.75
	return 1.0


## V8.2 统一韧性缓回速率（满管约 16 秒；再乘血量阶梯）
func get_poise_regen_rate_for(max_poise_value: float, hp_ratio: float) -> float:
	return (maxf(1.0, max_poise_value) / POSTURE_REGEN_FULL_SECONDS) * get_poise_regen_mult_for_hp(hp_ratio)


func can_switch_difficulty(context: String = "") -> Dictionary:
	# 标题页 / 引魂灯 / 营地 / GM 菜单等显式非战斗上下文允许（兼容旧 V7 契约）
	if context in ["title", "shrine", "camp", "menu"]:
		return {"ok": true, "reason": "可切换难度"}
	# 战斗/暂停设置面板在 combat_active（Boss、敌人警戒/存活）时拒绝
	if combat_active or context == "combat":
		return {"ok": false, "reason": "战斗中不可切换难度"}
	return {"ok": true, "reason": "可切换难度"}


func set_difficulty(id: String, context: String = "") -> bool:
	var def: Dictionary = DataLoader.get_difficulty(id)
	if def.is_empty() or str(def.get("id", "")) != id:
		return false
	var check: Dictionary = can_switch_difficulty(context)
	if not bool(check.get("ok", false)):
		var reason: String = str(check.get("reason", "战斗中不可切换难度"))
		toast_requested.emit(reason)
		var st_block: Node = _get_story_toast()
		if st_block != null:
			st_block.call("show_notice", reason, Color(0.86, 0.40, 0.28, 1.0))
		var am_block: Node = get_node_or_null("/root/AudioManager")
		if am_block != null:
			am_block.call("play_sfx", "ui_click", 0.04)
		return false
	if id == difficulty_id:
		difficulty_changed.emit(difficulty_id)
		return true
	difficulty_id = id
	difficulty_changed.emit(difficulty_id)
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	var st: Node = _get_story_toast()
	if st != null:
		st.call("show_notice", "难度已切换：%s" % str(def.get("title", def.get("name", id))), Color(0.84, 0.63, 0.30, 1.0))
	save_game()
	return true


func get_gourd_max() -> int:
	return clampi(gourd_max_charges, 3, 5)


## V8.4 灯油葫芦回血比例唯一数据源：res://data/difficulty.json -> gourd_heal_ratio
func get_gourd_heal_ratio() -> float:
	var def: Dictionary = get_difficulty_def()
	return clampf(float(def.get("gourd_heal_ratio", GOURD_HEAL_RATIO_DEFAULT)), 0.05, 1.0)


func get_gourd_heal_percent() -> int:
	return clampi(int(round(get_gourd_heal_ratio() * 100.0)), 1, 100)


func get_gourd_heal_text() -> String:
	var pct: int = get_gourd_heal_percent()
	if get_gourd_heal_ratio() >= 0.999:
		return "回满气血（%d%%）" % pct
	return "回复 %d%% 气血" % pct


func get_gourd_heal_short() -> String:
	var pct: int = get_gourd_heal_percent()
	if get_gourd_heal_ratio() >= 0.999:
		return "回满%d%%" % pct
	return "回复%d%%" % pct


func get_gourd_description() -> String:
	return "灯油葫芦 · %s" % get_gourd_heal_text()


func use_gourd() -> int:
	if gourd_charges <= 0 or current_hp <= 0:
		return 0
	gourd_charges -= 1
	var before: int = current_hp
	var ratio: float = get_gourd_heal_ratio() * get_corruption_gourd_heal_mult()
	var heal_amt: int = max_hp if ratio >= 0.999 else maxi(1, int(round(float(max_hp) * ratio)))
	heal_player(heal_amt)
	var ink_restore: float = get_corruption_gourd_ink_restore()
	if ink_restore > 0.0:
		add_ink_intent(ink_restore)
	gourd_changed.emit(gourd_charges, gourd_max_charges)
	save_game()
	return current_hp - before


func get_quick_consumable_defs() -> Array[Dictionary]:
	return DataLoader.get_consumable_items()


func get_current_quick_consumable_def() -> Dictionary:
	var defs: Array[Dictionary] = get_quick_consumable_defs()
	if defs.is_empty():
		return {}
	var idx: int = clampi(quick_consumable_index, 0, defs.size() - 1)
	quick_consumable_index = idx
	return defs[idx]


func get_current_quick_consumable_info() -> Dictionary:
	var def: Dictionary = get_current_quick_consumable_def()
	if def.is_empty():
		return {"item_id": "", "name": "无丹药", "count": 0, "rarity": "common"}
	var iid: String = str(def.get("id", ""))
	var inv: Node = _get_inventory_system()
	var cnt: int = int(inv.call("get_stack_count", iid)) if inv != null else 0
	return {
		"item_id": iid,
		"name": str(def.get("name", iid)),
		"count": cnt,
		"rarity": str(def.get("rarity", "common")),
		"description": str(def.get("description", "")),
	}


func cycle_quick_consumable(dir: int) -> String:
	var defs: Array[Dictionary] = get_quick_consumable_defs()
	if defs.is_empty():
		return ""
	var n: int = defs.size()
	quick_consumable_index = posmod(clampi(quick_consumable_index, 0, n - 1) + (1 if dir >= 0 else -1), n)
	return str(defs[quick_consumable_index].get("id", ""))


## V8.3 时停/快捷栏消耗品：dir=0 用当前；dir=±1 切换并优先使用有库存的下一枚丹药。
func use_quick_consumable(dir: int = 0) -> Dictionary:
	var defs: Array[Dictionary] = get_quick_consumable_defs()
	if defs.is_empty():
		return {"ok": false, "reason": "无可用丹药"}
	var inv: Node = _get_inventory_system()
	if inv == null:
		return {"ok": false, "reason": "无可用丹药"}
	var n: int = defs.size()
	var base_idx: int = clampi(quick_consumable_index, 0, n - 1)
	var target_idx: int = -1
	if dir == 0:
		var cur_def: Dictionary = defs[base_idx]
		if int(inv.call("get_stack_count", str(cur_def.get("id", "")))) > 0:
			target_idx = base_idx
	else:
		var step_dir: int = 1 if dir > 0 else -1
		for k in range(1, n + 1):
			var probe: int = posmod(base_idx + step_dir * k, n)
			var probe_id: String = str(defs[probe].get("id", ""))
			if int(inv.call("get_stack_count", probe_id)) > 0:
				target_idx = probe
				break
		if target_idx < 0:
			quick_consumable_index = posmod(base_idx + step_dir, n)
			return {"ok": false, "reason": "无可用丹药", "item_id": str(defs[quick_consumable_index].get("id", ""))}
	if target_idx < 0:
		return {"ok": false, "reason": "无可用丹药"}
	quick_consumable_index = target_idx
	var def: Dictionary = defs[target_idx]
	var iid: String = str(def.get("id", ""))
	var item_name: String = str(def.get("name", iid))
	if not bool(inv.call("remove_stack_item", iid, 1, true)):
		return {"ok": false, "reason": "无可用丹药", "item_id": iid, "name": item_name}
	var eff: Dictionary = def.get("use_effect", {}) as Dictionary
	var effect_parts: Array[String] = []
	var healed_amt: int = 0
	var ink_amt: int = 0
	if eff.has("heal_hp"):
		var before_hp: int = current_hp
		heal_player(int(eff.get("heal_hp", 0)))
		healed_amt = current_hp - before_hp
		effect_parts.append("气血 +%d" % healed_amt)
	if eff.has("heal_ink"):
		var before_ink: float = ink_intent
		ink_intent = clampf(ink_intent + float(eff.get("heal_ink", 0)), 0.0, max_ink_intent)
		ink_amt = int(round(ink_intent - before_ink))
		ink_intent_changed.emit(ink_intent, max_ink_intent)
		effect_parts.append("墨意 +%d" % ink_amt)
	if eff.has("heal_stamina"):
		var before_st: float = stamina
		stamina = clampf(stamina + float(eff.get("heal_stamina", 0)), 0.0, max_stamina)
		stamina_changed.emit(stamina, max_stamina)
		effect_parts.append("耐力 +%d" % int(round(stamina - before_st)))
	var effect_text: String = " · ".join(effect_parts)
	if effect_text.is_empty():
		effect_text = "药力已散"
	var remaining: int = int(inv.call("get_stack_count", iid))
	var result: Dictionary = {
		"ok": true,
		"item_id": iid,
		"name": item_name,
		"effect_text": effect_text,
		"healed": healed_amt,
		"ink_gained": ink_amt,
		"remaining": remaining,
		"quantity_after": remaining,
	}
	last_quick_item_result = result
	save_game()
	quick_item_used.emit(iid, item_name, effect_text)
	return result


func use_consumable_item(item_id: String) -> Dictionary:
	var def: Dictionary = DataLoader.get_item(item_id)
	if def.is_empty():
		return {"ok": false, "reason": "无可用丹药"}
	var cat: String = str(def.get("category", ""))
	if cat != "consumable" and cat != "medicine" and cat != "pill":
		return {"ok": false, "reason": "无可用丹药"}
	var inv: Node = _get_inventory_system()
	if inv == null or int(inv.call("get_stack_count", item_id)) <= 0:
		return {"ok": false, "reason": "无可用丹药", "item_id": item_id}
	# 找到对应快捷栏索引并复用 use_quick_consumable，保证真实扣背包与一致反馈
	var defs: Array[Dictionary] = get_quick_consumable_defs()
	for i in range(defs.size()):
		if str(defs[i].get("id", "")) == item_id:
			quick_consumable_index = i
			break
	return use_quick_consumable(0)


func refill_gourd() -> void:
	gourd_max_charges = clampi(gourd_max_charges, 3, 5)
	gourd_charges = gourd_max_charges
	gourd_changed.emit(gourd_charges, gourd_max_charges)


func set_gourd_max_charges(new_max: int, refill: bool = false) -> void:
	gourd_max_charges = clampi(new_max, 3, 5)
	if refill:
		gourd_charges = gourd_max_charges
	gourd_charges = clampi(gourd_charges, 0, gourd_max_charges)
	gourd_changed.emit(gourd_charges, gourd_max_charges)


func collect_lore(lore_id: String) -> bool:
	if DataLoader.get_lore_entry(lore_id).is_empty():
		return false
	if bool(collected_lore_ids.get(lore_id, false)):
		return false
	collected_lore_ids[lore_id] = true
	lore_collected.emit(lore_id)
	report_bounty_event("collect_lore", 1)
	save_game()
	return true


func is_lore_collected(lore_id: String) -> bool:
	return bool(collected_lore_ids.get(lore_id, false))


func get_collected_lore_count() -> int:
	var n: int = 0
	for k in collected_lore_ids.keys():
		if bool(collected_lore_ids[k]):
			n += 1
	return n


func get_lore_total() -> int:
	return DataLoader.get_lore_entries().size()


## V8.2 捷径门永久双向通行：解锁时同时双写 unlocked_shortcuts 与 consumed_world_ids
func get_shortcut_world_id(shortcut_id: String, room_id: String = "") -> String:
	if room_id.is_empty():
		return "shortcut:%s" % shortcut_id
	return make_world_id("shortcut", shortcut_id, room_id)


func unlock_shortcut(shortcut_id: String, room_id: String = "", save_now: bool = true) -> bool:
	if shortcut_id.is_empty() or bool(unlocked_shortcuts.get(shortcut_id, false)):
		return false
	if bool(consumed_world_ids.get("shortcut:%s" % shortcut_id, false)):
		return false
	unlocked_shortcuts[shortcut_id] = true
	consumed_world_ids["shortcut:%s" % shortcut_id] = true
	if not room_id.is_empty():
		consumed_world_ids[get_shortcut_world_id(shortcut_id, room_id)] = true
	shortcut_unlocked.emit(shortcut_id)
	if save_now:
		save_game()
	return true


func is_shortcut_unlocked(shortcut_id: String) -> bool:
	if shortcut_id.is_empty():
		return false
	if bool(unlocked_shortcuts.get(shortcut_id, false)):
		return true
	if bool(consumed_world_ids.get("shortcut:%s" % shortcut_id, false)):
		return true
	for k in consumed_world_ids.keys():
		var ks: String = str(k)
		if ks.begins_with("shortcut:") and ks.ends_with(":%s" % shortcut_id) and bool(consumed_world_ids[k]):
			return true
	return false


func is_shortcut_world_consumed(shortcut_id: String, room_id: String = "") -> bool:
	if shortcut_id.is_empty():
		return false
	if bool(consumed_world_ids.get("shortcut:%s" % shortcut_id, false)):
		return true
	if room_id.is_empty():
		return false
	return bool(consumed_world_ids.get(get_shortcut_world_id(shortcut_id, room_id), false))


func _sync_shortcut_dual_state() -> void:
	# 旧档兼容：仅 unlocked_shortcuts 或仅 consumed_world_ids 的捷径均补齐双写并永久双向通行
	for sid_v in unlocked_shortcuts.keys():
		var sid: String = str(sid_v)
		if bool(unlocked_shortcuts[sid_v]) and not sid.is_empty():
			consumed_world_ids["shortcut:%s" % sid] = true
			_migrate_legacy_shortcut_to_warp(sid)
	for wid_v in consumed_world_ids.keys():
		var wid: String = str(wid_v)
		if not bool(consumed_world_ids[wid_v]) or not wid.begins_with("shortcut:"):
			continue
		var rest: String = wid.substr("shortcut:".length())
		var parts: PackedStringArray = rest.split(":")
		if parts.size() >= 2:
			unlocked_shortcuts[parts[parts.size() - 1]] = true
			consumed_world_ids["shortcut:%s" % parts[parts.size() - 1]] = true
			_migrate_legacy_shortcut_to_warp(parts[parts.size() - 1])
		elif not rest.is_empty():
			unlocked_shortcuts[rest] = true
			_migrate_legacy_shortcut_to_warp(rest)


## V9.2 旧档迁移：旧捷径铁门 id 已解锁 → 对应新传送石碑 pair_id 永久写入 unlocked_warp_pairs + consumed_world_ids
func _migrate_legacy_shortcut_to_warp(shortcut_id: String) -> void:
	if shortcut_id.is_empty() or not LEGACY_SHORTCUT_PAIR_MAP.has(shortcut_id):
		return
	var pid: String = str(LEGACY_SHORTCUT_PAIR_MAP[shortcut_id])
	if not is_warp_pair_valid(pid):
		return
	unlocked_warp_pairs[pid] = true
	consumed_world_ids[get_warp_world_id(pid)] = true


func mark_chapter2_seal_opened() -> void:
	if chapter2_seal_opened:
		return
	chapter2_seal_opened = true
	save_game()


func is_chapter2_seal_opened() -> bool:
	return chapter2_seal_opened


# ---- Ink Energies ----

func get_ink_energy(branch_id: String) -> int:
	return int(ink_energies.get(branch_id, 0))


func add_ink_energy(branch_id: String, amount: int) -> void:
	if amount <= 0 or not ink_energies.has(branch_id):
		return
	ink_energies[branch_id] = int(ink_energies[branch_id]) + amount
	ink_energies_changed.emit(ink_energies.duplicate())


func spend_ink_energy(branch_id: String, amount: int) -> bool:
	if amount < 0 or not ink_energies.has(branch_id):
		return false
	if int(ink_energies[branch_id]) < amount:
		return false
	ink_energies[branch_id] = int(ink_energies[branch_id]) - amount
	ink_energies_changed.emit(ink_energies.duplicate())
	return true


func get_total_ink_energy() -> int:
	var sum: int = 0
	for br in INK_BRANCH_IDS:
		sum += int(ink_energies.get(br, 0))
	return sum


# ---- Stats & Mechanics Aggregation ----

func has_mechanic(mechanic_id: String) -> bool:
	return bool(unlocked_mechanics.get(mechanic_id, false))


func recalculate_player_stats() -> Dictionary:
	var prev_max_hp: int = max_hp
	var stats: Dictionary = {
		"max_hp": BASE_MAX_HP,
		"max_hp_pct": 0.0,
		"attack": 0,
		"attack_pct": 0.0,
		"defense": 0,
		"crit_chance": 0.0,
		"crit_damage": 0.0,
		"heavy_bonus_dmg": 0.0,
		"dash_crit_bonus": 0.0,
		"attack_speed": 1.0,
		"move_speed": 1.0,
		"drop_rate": 0.0,
		"cooldown_reduction": 0.0,
		"execute_threshold": 0.0,
		"trinket_slots": 2,
		"mind_capacity": DataLoader.get_default_mind_capacity(),
	}
	unlocked_mechanics.clear()
	unlocked_skills.clear()
	unlocked_blueprints.clear()

	# 1. SkillBoard bonuses
	var sb: Node = _get_skill_board_system()
	if sb != null:
		var bonus: Dictionary = sb.call("get_aggregated_bonuses") as Dictionary
		_merge_stat_delta(stats, bonus.get("stats", {}) as Dictionary)
		stats["trinket_slots"] = clampi(int(stats["trinket_slots"]) + int(bonus.get("trinket_slots_bonus", 0)), 2, 6)
		stats["mind_capacity"] = maxi(1, int(stats["mind_capacity"]) + int(bonus.get("mind_capacity_bonus", 0)))
		for mech in (bonus.get("mechanics", []) as Array):
			unlocked_mechanics[str(mech)] = true
		for sk in (bonus.get("skills", []) as Array):
			unlocked_skills.append(str(sk))
		for bp in (bonus.get("blueprints", []) as Array):
			unlocked_blueprints.append(str(bp))
		_skill_board_gourd_bonus = int(bonus.get("gourd_max_bonus", 0))

	# 2. Equipped gear bonuses
	var inv: Node = _get_inventory_system()
	if inv != null:
		var eq_stats: Dictionary = inv.call("get_equipped_stats") as Dictionary
		_merge_stat_delta(stats, eq_stats)

	# 3. Equipped Mastery passives bonuses
	var ms: Node = _get_mastery_system()
	if ms != null:
		var pas_stats: Dictionary = ms.call("get_aggregated_passive_stats") as Dictionary
		_merge_stat_delta(stats, pas_stats)

	# 4. 独立等级与四维潜能点加成（力/敏/体/墨）
	var p_str: int = int(potential_stats.get("str", 0))
	var p_agi: int = int(potential_stats.get("agi", 0))
	var p_vit: int = int(potential_stats.get("vit", 0))
	var p_ink: int = int(potential_stats.get("ink", 0))
	stats["attack"] = int(stats["attack"]) + (level - 1) * 2 + p_str * 4
	stats["crit_chance"] = float(stats["crit_chance"]) + float(p_agi) * 0.025
	stats["attack_speed"] = float(stats["attack_speed"]) + float(p_agi) * 0.025
	stats["max_hp"] = int(stats["max_hp"]) + (level - 1) * 8 + p_vit * 14
	stats["defense"] = int(stats["defense"]) + p_vit * 2
	stats["crit_damage"] = float(stats["crit_damage"]) + float(p_ink) * 0.05
	max_ink_intent = BASE_MAX_INK_INTENT + float(p_ink) * 10.0

	# 5. 仅开发期生效的神识测试加成（走统一 stats_recalculated 管线）
	if OS.is_debug_build() and debug_mind_capacity_bonus > 0:
		stats["mind_capacity"] = int(stats["mind_capacity"]) + debug_mind_capacity_bonus

	# 6. 灯油葫芦容量：初始 3，升级/灵盘可升至 5
	var level_gourd_bonus: int = (1 if level >= 7 else 0) + (1 if level >= 14 else 0)
	var target_gourd_max: int = clampi(3 + level_gourd_bonus + _skill_board_gourd_bonus, 3, 5)
	if target_gourd_max > gourd_max_charges:
		gourd_charges = mini(target_gourd_max, gourd_charges + (target_gourd_max - gourd_max_charges))
	gourd_max_charges = target_gourd_max
	gourd_charges = clampi(gourd_charges, 0, gourd_max_charges)
	stats["gourd_max"] = gourd_max_charges
	stats["gourd_charges"] = gourd_charges

	computed_stats = stats
	var raw_hp: float = float(stats.get("max_hp", BASE_MAX_HP)) * (1.0 + maxf(0.0, float(stats.get("max_hp_pct", 0.0))))
	max_hp = maxi(60, int(round(raw_hp)))
	stats["max_hp"] = max_hp
	if max_hp > prev_max_hp:
		current_hp = mini(max_hp, current_hp + (max_hp - prev_max_hp))
	else:
		current_hp = clampi(current_hp, 1 if current_hp > 0 else 0, max_hp)

	stats_recalculated.emit(computed_stats.duplicate(true))
	mechanics_changed.emit(unlocked_mechanics.duplicate())
	hp_changed.emit(current_hp, max_hp)
	gourd_changed.emit(gourd_charges, gourd_max_charges)
	return computed_stats


func _merge_stat_delta(target: Dictionary, delta: Dictionary) -> void:
	target["max_hp"] = int(target["max_hp"]) + int(delta.get("max_hp", 0))
	target["max_hp_pct"] = float(target["max_hp_pct"]) + float(delta.get("max_hp_pct", 0.0))
	target["attack"] = int(target["attack"]) + int(delta.get("attack", 0))
	target["attack_pct"] = float(target["attack_pct"]) + float(delta.get("attack_pct", 0.0))
	target["defense"] = int(target["defense"]) + int(delta.get("defense", 0))
	target["crit_chance"] = float(target["crit_chance"]) + float(delta.get("crit_chance", 0.0))
	target["crit_damage"] = float(target["crit_damage"]) + float(delta.get("crit_damage", 0.0))
	target["heavy_bonus_dmg"] = float(target["heavy_bonus_dmg"]) + float(delta.get("heavy_bonus_dmg", 0.0))
	target["dash_crit_bonus"] = float(target["dash_crit_bonus"]) + float(delta.get("dash_crit_bonus", 0.0))
	target["attack_speed"] = float(target["attack_speed"]) + float(delta.get("attack_speed", 0.0))
	target["move_speed"] = float(target["move_speed"]) + float(delta.get("move_speed", 0.0))
	target["drop_rate"] = float(target["drop_rate"]) + float(delta.get("drop_rate", 0.0))
	target["cooldown_reduction"] = clampf(float(target["cooldown_reduction"]) + float(delta.get("cooldown_reduction", 0.0)), 0.0, 0.50)
	target["execute_threshold"] = float(target["execute_threshold"]) + float(delta.get("execute_threshold", 0.0))


# ---- HP, Enemies, Chests, Items ----

func set_player_hp(new_hp: int) -> void:
	current_hp = clampi(new_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)


func heal_player(amount: int) -> int:
	if amount <= 0:
		return current_hp
	current_hp = mini(max_hp, current_hp + amount)
	hp_changed.emit(current_hp, max_hp)
	return current_hp


func grant_shield(amount: int, duration_sec: float = 10.0, counter_poise: float = 0.0) -> void:
	if amount <= 0:
		return
	shield_hp = maxi(shield_hp, amount)
	max_shield_hp = maxi(max_shield_hp, shield_hp)
	shield_counter_poise = maxf(shield_counter_poise, counter_poise)
	_shield_timer = maxf(1.0, duration_sec)
	shield_changed.emit(shield_hp, max_shield_hp)


func clear_shield() -> void:
	shield_hp = 0
	max_shield_hp = 0
	shield_counter_poise = 0.0
	_shield_timer = 0.0
	shield_changed.emit(0, 0)


# ---- Stamina / Ink Intent / Level & Potential ----

func consume_stamina(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if stamina < amount:
		return false
	stamina = maxf(0.0, stamina - amount)
	_stamina_regen_delay = STAMINA_REGEN_DELAY
	stamina_changed.emit(stamina, max_stamina)
	return true


func refill_stamina() -> void:
	stamina = max_stamina
	_stamina_regen_delay = 0.0
	stamina_changed.emit(stamina, max_stamina)


func add_ink_intent(amount: float) -> void:
	if amount <= 0.0:
		return
	ink_intent = minf(max_ink_intent, ink_intent + amount)
	ink_intent_changed.emit(ink_intent, max_ink_intent)


func consume_ink_intent(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if ink_intent < amount:
		return false
	ink_intent = maxf(0.0, ink_intent - amount)
	ink_intent_changed.emit(ink_intent, max_ink_intent)
	return true


func add_xp(amount: int) -> bool:
	if amount <= 0:
		return false
	xp += amount
	var did_level: bool = false
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = 100 + (level - 1) * 55
		potential_points += 2
		did_level = true
		recalculate_player_stats()
		current_hp = max_hp
		ink_intent = max_ink_intent
		refill_stamina()
		hp_changed.emit(current_hp, max_hp)
		ink_intent_changed.emit(ink_intent, max_ink_intent)
		leveled_up.emit(level, potential_points)
		var st: Node = _get_story_toast()
		if st != null:
			st.call("show_notice", "【境破升阶 · Lv.%d】气血墨意尽复 · 获潜能点 +2（行囊加点）" % level, Color(0.96, 0.80, 0.44, 1.0))
	xp_changed.emit(level, xp, xp_to_next, potential_points)
	return did_level


func allocate_potential(stat_key: String) -> bool:
	if potential_points <= 0 or not potential_stats.has(stat_key):
		return false
	potential_points -= 1
	potential_stats[stat_key] = int(potential_stats[stat_key]) + 1
	recalculate_player_stats()
	xp_changed.emit(level, xp, xp_to_next, potential_points)
	save_game()
	return true


func trigger_slowmo(duration_sec: float = 0.15, scale_val: float = 0.24) -> void:
	if duration_sec <= 0.0:
		return
	if skill_wheel_active:
		return
	_slowmo_token += 1
	var sc: float = clampf(scale_val, 0.08, 0.85)
	var dur_ms: int = mini(SLOWMO_HARD_MAX_MS, maxi(1, int(round(duration_sec * 1000.0))))
	request_time_scale(TIME_SCALE_TAG_SLOWMO, sc, dur_ms, "slowmo")


func damage_player(amount: int) -> int:
	if amount <= 0:
		return current_hp
	var remaining_dmg: int = amount
	if shield_hp > 0:
		var absorbed: int = mini(shield_hp, remaining_dmg)
		shield_hp -= absorbed
		remaining_dmg -= absorbed
		if shield_hp <= 0:
			max_shield_hp = 0
			_shield_timer = 0.0
		shield_changed.emit(shield_hp, max_shield_hp)
	if remaining_dmg > 0:
		current_hp = maxi(0, current_hp - remaining_dmg)
		hp_changed.emit(current_hp, max_hp)
		hurt_vignette_requested.emit(0.75)
		# V9.4 受击打断：清理所有短时缩放残留，防止顿帧/慢动作被异常中断后永久低 time_scale
		if not skill_wheel_active:
			clear_time_scale_requests("player_hurt")
	return current_hp


func mark_enemy_defeated(enemy_id: String) -> void:
	if enemy_id.is_empty():
		return
	defeated_enemies[enemy_id] = true


func is_enemy_defeated(enemy_id: String) -> bool:
	return bool(defeated_enemies.get(enemy_id, false)) or bool(defeated_permanent_enemies.get(enemy_id, false))


func mark_permanent_enemy_defeated(enemy_id: String) -> void:
	if enemy_id.is_empty():
		return
	defeated_permanent_enemies[enemy_id] = true
	save_game()


func is_permanent_enemy_defeated(enemy_id: String) -> bool:
	return bool(defeated_permanent_enemies.get(enemy_id, false))


func mark_chest_opened(chest_id: String, room_id: String = "") -> void:
	if chest_id.is_empty():
		return
	opened_chests[chest_id] = true
	var rid: String = room_id if not room_id.is_empty() else current_room_id
	consumed_world_ids[make_world_id("chest", chest_id, rid)] = true
	save_game()


func is_chest_opened(chest_id: String, room_id: String = "") -> bool:
	if bool(opened_chests.get(chest_id, false)):
		return true
	var rid: String = room_id if not room_id.is_empty() else current_room_id
	return is_world_object_consumed("chest", chest_id, rid)


func sync_legacy_inventory_snapshot(summary: Dictionary) -> void:
	inventory = {}
	for k in summary.keys():
		var cid: String = normalize_item_id(str(k))
		inventory[cid] = int(inventory.get(cid, 0)) + int(summary[k])
	inventory_changed.emit(inventory.duplicate())


func add_item(item_id: String, count: int = 1) -> void:
	item_id = normalize_item_id(item_id)
	if item_id.is_empty() or count <= 0:
		return
	var inv: Node = _get_inventory_system()
	if inv != null:
		inv.call("add_item", item_id, count, false)
	else:
		inventory[item_id] = int(inventory.get(item_id, 0)) + count
		inventory_changed.emit(inventory.duplicate())
	var item_def: Dictionary = DataLoader.get_item(item_id)
	var item_name: String = str(item_def.get("name", item_id))
	toast_requested.emit("拾得「%s」×%d" % [item_name, count])
	save_game()


func get_total_item_count() -> int:
	var inv: Node = _get_inventory_system()
	if inv != null:
		return int(inv.call("get_total_item_count"))
	var total: int = 0
	for k in inventory.keys():
		total += int(inventory[k])
	return total


func ensure_chapter_lamp() -> void:
	if not is_prologue_boss_defeated():
		return
	if DataLoader.is_prologue_room(shrine_checkpoint_room_id) or not _room_has_teleport_lamp(shrine_checkpoint_room_id):
		shrine_checkpoint_room_id = DataLoader.get_default_hub_id()
		shrine_checkpoint_lit = false


func light_current_lamp(persist: bool = true) -> void:
	if not _room_has_teleport_lamp(current_room_id):
		return
	if is_prologue_boss_defeated() and DataLoader.is_prologue_room(current_room_id):
		return
	shrine_checkpoint_room_id = current_room_id
	shrine_checkpoint_lit = true
	if persist and bool(can_save_now().get("ok", false)):
		save_game()


func _prepare_lamp_respawn() -> void:
	ensure_chapter_lamp()
	current_room_id = shrine_checkpoint_room_id
	current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	pending_spawn_key = "default"
	has_pending_warp_landing = false
	var room := DataLoader.get_room(current_room_id)
	var ground := float(room.get("ground_y", 230))
	var spawn := float(room.get("spawns", {}).get("default", 188))
	pending_restore_pos = Vector2(spawn, ground)
	if shrine_checkpoint_lit:
		var lamp: Dictionary = room.get("boss_checkpoint", {})
		pending_restore_pos = Vector2(float(lamp.get("x", room.get("shrine_lamp_x", spawn))), float(lamp.get("y", ground)))
	has_pending_restore_pos = true


func rest_at_shrine(checkpoint_stay: bool = false) -> void:
	if not checkpoint_stay:
		light_current_lamp(false)
	_unlock_teleport_for_room(current_room_id)
	current_hp = max_hp
	defeated_enemies.clear()
	refill_gourd()
	save_game()
	hp_changed.emit(current_hp, max_hp)
	shrine_rested.emit()
	toast_requested.emit("引魂灯暖 · 气血回满 · 妖邪已重置 · 已存盘")
	var st: Node = _get_story_toast()
	if st != null:
		var story_entry: Dictionary = DataLoader.get_story_text(current_room_id, "on_shrine")
		var lines: Array = story_entry.get("lines", []) as Array
		if not lines.is_empty():
			st.call("show_lamp_tip", str(lines[0]))
		else:
			st.call("show_lamp_tip", "引魂灯暖 · 行囊与精通俱存 · 已存盘")


## V8.4 Boss 战前自动存档：记录 Boss 门前安全坐标 + 当前槽位完整存档（不触发手动存档限制，战中手动存档仍禁）
func auto_save_pre_boss(room_id: String = "", safe_pos: Variant = null, boss_id: String = "") -> bool:
	var rid: String = DataLoader.resolve_room_id(room_id) if not room_id.is_empty() else DataLoader.resolve_room_id(current_room_id)
	if DataLoader.get_room(rid).is_empty():
		return false
	var safe: Vector2
	if typeof(safe_pos) == TYPE_VECTOR2:
		safe = safe_pos as Vector2
	else:
		var r: Dictionary = DataLoader.get_room(rid)
		var bc: Variant = r.get("boss_checkpoint", null)
		if typeof(bc) == TYPE_DICTIONARY and not (bc as Dictionary).is_empty():
			safe = Vector2(float((bc as Dictionary).get("x", 66.0)) + 20.0, float((bc as Dictionary).get("y", 230.0)))
		else:
			var b: Dictionary = r.get("boss", {}) as Dictionary
			safe = Vector2(maxf(40.0, float(b.get("x", 400.0)) - 120.0), float(r.get("ground_y", 230.0)))
	current_room_id = rid
	visited_rooms[rid] = true
	_unlock_teleport_for_room(rid)
	boss_checkpoint_room_id = rid
	boss_checkpoint_pos = safe
	pending_spawn_key = "default"
	# 战前自动存档走 ignore_combat_guard，绝不解除 Boss 战中的手动禁存规则
	var ok: bool = save_game("", true, safe)
	last_auto_save_info = {
		"ok": ok,
		"room_id": rid,
		"position": safe,
		"boss_id": boss_id,
		"slot": active_save_slot,
		"at_ms": Time.get_ticks_msec(),
	}
	if ok:
		toast_requested.emit("劫战将启 · 已在 Boss 门前自动落灯存档")
	return ok


func handle_player_death() -> void:
	# 铁律：死亡保留全部战利品、墨能、灵盘与精通进度；重置普通小怪、满血并补满葫芦
	reset_all_time_scale_and_pause("player_death")
	var was_boss_fight: bool = boss_fight_active
	var boss_cp_room: String = DataLoader.resolve_room_id(boss_checkpoint_room_id) if not boss_checkpoint_room_id.is_empty() else ""
	var boss_cp_pos: Vector2 = boss_checkpoint_pos
	var cur_rid: String = DataLoader.resolve_room_id(current_room_id)
	var cur_room: Dictionary = DataLoader.get_room(cur_rid)
	var cur_has_boss: bool = not (cur_room.get("boss", {}) as Dictionary).is_empty()
	var revive_near_boss: bool = (not boss_cp_room.is_empty()) and boss_cp_room == cur_rid and (was_boss_fight or cur_has_boss)
	set_skill_wheel_active(false)
	set_boss_fight_active(false)
	current_hp = max_hp
	defeated_enemies.clear()
	refill_gourd()
	execution_active = false
	# 战前自动存档仅用于读档。通关后，死亡重燃只认亲手点过的灯。
	if is_prologue_boss_defeated():
		_prepare_lamp_respawn()
		_exec_guard_active = false
		save_game("", true, pending_restore_pos)
		hp_changed.emit(current_hp, max_hp)
		toast_requested.emit("重伤归返引魂灯 · 战利品与精通尽数保留")
		return
	var in_prologue: bool = DataLoader.is_prologue_room(current_room_id) or current_chapter_id == "ch0_prologue"
	if in_prologue:
		# 序章铁律：绝不可跳到第一章营地 camp_temple；Boss 房阵亡优先于门前最近安全点重燃
		if revive_near_boss:
			current_room_id = boss_cp_room
			current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
			prologue_checkpoint_room_id = current_room_id
			pending_spawn_key = "default"
			pending_restore_pos = boss_cp_pos
			has_pending_restore_pos = true
			save_game("", true, boss_cp_pos)
			hp_changed.emit(current_hp, max_hp)
			var room_name_b: String = str(DataLoader.get_room(current_room_id).get("name", current_room_id)).split(" · ")[0]
			toast_requested.emit("灯灭 · 就近于 Boss 门前灯台「%s」重燃 · 战利品与精通尽数保留" % room_name_b)
			var st_pro_b: Node = _get_story_toast()
			if st_pro_b != null:
				st_pro_b.call("show_notice", "灯灭 · 残灯就近重燃于「%s」" % room_name_b, Color(0.86, 0.78, 0.62, 1.0))
			return
		var pro_cp: String = DataLoader.resolve_room_id(prologue_checkpoint_room_id)
		if pro_cp.is_empty() or DataLoader.get_room(pro_cp).is_empty() or not DataLoader.is_prologue_room(pro_cp):
			pro_cp = DataLoader.get_prologue_start_id()
			if pro_cp.is_empty() or DataLoader.get_room(pro_cp).is_empty():
				var pro_rooms: Array[String] = DataLoader.get_prologue_room_ids()
				pro_cp = pro_rooms[0] if not pro_rooms.is_empty() else "pro_01"
		current_room_id = DataLoader.resolve_room_id(pro_cp)
		current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
		prologue_checkpoint_room_id = current_room_id
		pending_spawn_key = "default"
		save_game("", true)
		hp_changed.emit(current_hp, max_hp)
		var room_name: String = str(DataLoader.get_room(current_room_id).get("name", current_room_id)).split(" · ")[0]
		toast_requested.emit("灯灭 · 序章残灯重燃于「%s」 · 战利品与精通尽数保留" % room_name)
		var st_pro: Node = _get_story_toast()
		if st_pro != null:
			st_pro.call("show_notice", "灯灭 · 残灯未熄，重燃于「%s」" % room_name, Color(0.86, 0.78, 0.62, 1.0))
		return
	# 第一章及以后：Boss 房阵亡优先回 Boss 门前最近安全点，其余回引魂灯检查点
	if revive_near_boss:
		current_room_id = boss_cp_room
		current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
		pending_spawn_key = "default"
		pending_restore_pos = boss_cp_pos
		has_pending_restore_pos = true
		_exec_guard_active = false
		save_game("", true, boss_cp_pos)
		hp_changed.emit(current_hp, max_hp)
		toast_requested.emit("重伤归返 Boss 门前灯台 · 战利品与精通尽数保留")
		return
	current_room_id = shrine_checkpoint_room_id if not DataLoader.get_room(shrine_checkpoint_room_id).is_empty() else DataLoader.get_default_hub_id()
	current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	pending_spawn_key = "default"
	_exec_guard_active = false
	save_game("", true)
	hp_changed.emit(current_hp, max_hp)
	toast_requested.emit("重伤归返引魂灯 · 战利品与精通尽数保留")


func request_input_reset(reason: String) -> void:
	if skill_wheel_active:
		set_skill_wheel_active(false)
	# V9.4 输入重置/失焦/切房统一释放所有短时时间缩放请求并复位 1.0
	clear_time_scale_requests("input_reset:%s" % reason)
	input_reset_requested.emit(reason)


func trigger_screen_shake(strength: float, direction: Vector2 = Vector2.RIGHT) -> void:
	screen_shake_requested.emit(strength, direction)


## V7.3 瞬时微推镜（终结招 / 暴击 / 完美弹反 / 破韧）：amount 为目标 zoom 倍率（1.04~1.07），1.0 表示复位
var last_micro_zoom_amount: float = 1.0
var micro_zoom_count: int = 0


func trigger_micro_zoom(amount: float = 1.05) -> void:
	var a: float = clampf(amount, 1.0, 1.08)
	last_micro_zoom_amount = a
	micro_zoom_count += 1
	micro_zoom_requested.emit(a)


func trigger_hitstop(duration_ms: int) -> void:
	if duration_ms <= 0:
		return
	_hitstop_token += 1
	var dur: int = mini(duration_ms, HITSTOP_HARD_MAX_MS)
	last_hitstop_duration_ms = dur
	request_time_scale(TIME_SCALE_TAG_HITSTOP, 0.04, dur, "hitstop")


func trigger_hitstop_then_slowmo(duration_ms: int, slowmo_sec: float = 0.15, slowmo_scale: float = 0.24) -> void:
	# 完美弹反专属：顿帧结束后接慢动作，全程由管理器按真实时钟硬截止（超时必复位）
	if duration_ms <= 0:
		trigger_slowmo(slowmo_sec, slowmo_scale)
		return
	_slowmo_token += 1
	_hitstop_token += 1
	var dur_hs: int = mini(duration_ms, HITSTOP_HARD_MAX_MS)
	last_hitstop_duration_ms = dur_hs
	request_time_scale(TIME_SCALE_TAG_HITSTOP, 0.04, dur_hs, "hitstop")
	if slowmo_sec > 0.0 and not skill_wheel_active:
		var sc: float = clampf(slowmo_scale, 0.08, 0.85)
		var sm_ms: int = mini(SLOWMO_HARD_MAX_MS, maxi(1, int(round(slowmo_sec * 1000.0))))
		var now_ms: int = Time.get_ticks_msec()
		# 慢动作请求在顿帧结束之后才开始起算有效时长（hitstop 更低 scale 先覆盖，到期后由慢动作接续）
		_put_time_scale_request(TIME_SCALE_TAG_SLOWMO, sc, now_ms + dur_hs + sm_ms, sm_ms, "slowmo")


func cancel_hitstop() -> void:
	_hitstop_token += 1
	_slowmo_token += 1
	if skill_wheel_active:
		_time_scale_requests.clear()
		_is_hitstop_active = false
		_slowmo_active = false
		_slowmo_active_scale = 1.0
		return
	clear_time_scale_requests("cancel_hitstop")


# ---- 开发期 GM 调试接口（发布构建自动禁用） ----

func set_debug_god_mode(enabled: bool) -> void:
	debug_god_mode = enabled if OS.is_debug_build() else false


func set_debug_one_hit_kill(enabled: bool) -> void:
	debug_one_hit_kill = enabled if OS.is_debug_build() else false


func set_debug_loot_mode(mode: String) -> void:
	if not OS.is_debug_build():
		debug_loot_mode = "1x"
		return
	if mode in ["1x", "5x", "100_chest"]:
		debug_loot_mode = mode
	else:
		debug_loot_mode = "1x"


func set_debug_mind_capacity_bonus(bonus: int) -> void:
	if not OS.is_debug_build():
		debug_mind_capacity_bonus = 0
		return
	debug_mind_capacity_bonus = maxi(0, bonus)
	recalculate_player_stats()


func reset_debug_flags() -> void:
	debug_god_mode = false
	debug_one_hit_kill = false
	debug_loot_mode = "1x"
	debug_mind_capacity_bonus = 0
	recalculate_player_stats()


# ---- T-040 阶段 3：劫墨蚀度 / 断琴盲女悬赏 / 阴阳墨盘符文变体 / 渡口试炼 ----

func get_corruption_tier_def(level_override: int = -1) -> Dictionary:
	var lv: int = ink_corruption_level if level_override < 0 else clampi(level_override, 0, 3)
	return DataLoader.get_corruption_tier(lv)


func set_ink_corruption_level(new_level: int, save_now: bool = true) -> bool:
	var lv: int = clampi(new_level, 0, 3)
	if lv == ink_corruption_level:
		corruption_level_changed.emit(ink_corruption_level)
		return true
	ink_corruption_level = lv
	corruption_level_changed.emit(ink_corruption_level)
	var tdef: Dictionary = get_corruption_tier_def(lv)
	var st: Node = _get_story_toast()
	if st != null:
		st.call("show_notice", "劫墨蚀度已调至【%s】· %s" % [str(tdef.get("name", "清明")), str(tdef.get("hud_badge", "常态"))], Color(0.88, 0.38, 0.28, 1.0))
	if save_now:
		save_game()
	return true


func get_corruption_enemy_hp_mult() -> float:
	return maxf(1.0, float(get_corruption_tier_def().get("enemy_hp_mult", 1.0)))


func get_corruption_enemy_atk_mult() -> float:
	return maxf(1.0, float(get_corruption_tier_def().get("enemy_atk_mult", 1.0)))


func get_corruption_drop_rate_bonus() -> float:
	return maxf(0.0, float(get_corruption_tier_def().get("drop_rate_bonus", 0.0)))


func get_corruption_high_tier_weight_mult() -> float:
	return maxf(1.0, float(get_corruption_tier_def().get("high_tier_weight_mult", 1.0)))


func is_epitaph_affix_unlocked() -> bool:
	return bool(get_corruption_tier_def().get("unlock_epitaph_affixes", false))


func get_corruption_gourd_heal_mult() -> float:
	return clampf(float(get_corruption_tier_def().get("gourd_heal_mult", 1.0)), 0.4, 1.0)


func get_corruption_gourd_ink_restore() -> float:
	return maxf(0.0, float(get_corruption_tier_def().get("gourd_ink_restore", 0.0)))


func report_bounty_event(event_key: String, amount: int = 1) -> void:
	if event_key.is_empty() or amount <= 0:
		return
	var changed: bool = false
	for b in DataLoader.get_ch1_bounties():
		var bid: String = str(b.get("id", ""))
		if bid.is_empty() or bool(claimed_bounty_ids.get(bid, false)):
			continue
		if str(b.get("event_key", "")) != event_key:
			continue
		var target_cnt: int = maxi(1, int(b.get("target_count", 1)))
		var cur: int = int(bounty_progress.get(bid, 0))
		var next_val: int = mini(target_cnt, cur + amount)
		if next_val != cur:
			bounty_progress[bid] = next_val
			changed = true
			if next_val >= target_cnt:
				var st: Node = _get_story_toast()
				if st != null:
					st.call("show_lamp_tip", "悬赏达成【%s】· 可赴荒灯亭断琴盲女处领赏" % str(b.get("title", bid)))
	if changed:
		bounties_changed.emit()


func get_bounty_progress(bounty_id: String) -> int:
	var bdef: Dictionary = DataLoader.get_bounty_def(bounty_id)
	if bdef.is_empty():
		return 0
	var target_cnt: int = maxi(1, int(bdef.get("target_count", 1)))
	if str(bdef.get("event_key", "")) == "collect_lore":
		return mini(target_cnt, maxi(int(bounty_progress.get(bounty_id, 0)), get_collected_lore_count()))
	return mini(target_cnt, int(bounty_progress.get(bounty_id, 0)))


func is_bounty_completed(bounty_id: String) -> bool:
	var bdef: Dictionary = DataLoader.get_bounty_def(bounty_id)
	if bdef.is_empty():
		return false
	return get_bounty_progress(bounty_id) >= maxi(1, int(bdef.get("target_count", 1)))


func is_bounty_claimed(bounty_id: String) -> bool:
	return bool(claimed_bounty_ids.get(bounty_id, false))


func claim_bounty_reward(bounty_id: String) -> Dictionary:
	var bdef: Dictionary = DataLoader.get_bounty_def(bounty_id)
	if bdef.is_empty():
		return {"ok": false, "reason": "悬赏不存在"}
	if is_bounty_claimed(bounty_id):
		return {"ok": false, "reason": "已领取该悬赏奖励"}
	if not is_bounty_completed(bounty_id):
		return {"ok": false, "reason": "悬赏尚未达成"}
	claimed_bounty_ids[bounty_id] = true
	var item_id: String = str(bdef.get("reward_item_id", ""))
	var item_qty: int = maxi(1, int(bdef.get("reward_item_qty", 1)))
	var rune_id: String = str(bdef.get("reward_rune_id", ""))
	if not item_id.is_empty() and not DataLoader.is_cinnabar_vault_only(item_id):
		var inv: Node = _get_inventory_system()
		if inv != null:
			inv.call("add_item", item_id, item_qty, true)
	if not rune_id.is_empty():
		unlock_skill_rune(rune_id, false)
	bounties_changed.emit()
	save_game()
	var am: Node = get_node_or_null("/root/AudioManager")
	if am != null:
		am.call("play_sfx", "ui_equip", 0.05)
	var st: Node = _get_story_toast()
	if st != null:
		st.call("show_notice", "断琴盲女悬赏领讫：%s" % str(bdef.get("reward_label", "")), Color(0.92, 0.78, 0.44, 1.0))
	return {"ok": true, "bounty_id": bounty_id, "item_id": item_id, "rune_id": rune_id}


func unlock_skill_rune(rune_id: String, save_now: bool = true) -> bool:
	var rdef: Dictionary = DataLoader.get_skill_rune(rune_id)
	if rdef.is_empty():
		return false
	unlocked_skill_runes[rune_id] = true
	skill_runes_changed.emit()
	if save_now:
		save_game()
	return true


func is_skill_rune_unlocked(rune_id: String) -> bool:
	return bool(unlocked_skill_runes.get(rune_id, false))


func equip_skill_rune(rune_id: String, save_now: bool = true) -> bool:
	var rdef: Dictionary = DataLoader.get_skill_rune(rune_id)
	if rdef.is_empty():
		return false
	if not is_skill_rune_unlocked(rune_id):
		return false
	var target_skill: String = str(rdef.get("target_skill_id", ""))
	if target_skill.is_empty():
		return false
	equipped_skill_runes[target_skill] = rune_id
	recalculate_player_stats()
	skill_runes_changed.emit()
	if save_now:
		save_game()
	return true


func unequip_skill_rune(target_skill_id: String, save_now: bool = true) -> bool:
	if not equipped_skill_runes.has(target_skill_id):
		return false
	equipped_skill_runes.erase(target_skill_id)
	recalculate_player_stats()
	skill_runes_changed.emit()
	if save_now:
		save_game()
	return true


func get_equipped_rune_for_skill(target_skill_id: String) -> String:
	return str(equipped_skill_runes.get(target_skill_id, ""))


func get_equipped_rune_def_for_skill(target_skill_id: String) -> Dictionary:
	var rid: String = get_equipped_rune_for_skill(target_skill_id)
	if rid.is_empty():
		return {}
	return DataLoader.get_skill_rune(rid)


func is_skill_rune_equipped(rune_id: String) -> bool:
	for v in equipped_skill_runes.values():
		if str(v) == rune_id:
			return true
	return false


func record_ferry_trial_result(wave_reached: int, cleared: bool) -> void:
	ferry_trial_best_wave = maxi(ferry_trial_best_wave, wave_reached)
	if cleared:
		ferry_trial_clears += 1
	ferry_trial_updated.emit({
		"best_wave": ferry_trial_best_wave,
		"clears": ferry_trial_clears,
		"cleared_now": cleared,
	})
	save_game()
