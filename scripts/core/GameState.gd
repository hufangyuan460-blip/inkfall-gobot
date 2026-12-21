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

const SAVE_PATH: String = "user://inkfall_save.json"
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

# V7 系统状态
var difficulty_id: String = "normal"
var combat_active: bool = false
var gourd_charges: int = 3
var gourd_max_charges: int = 3
var collected_lore_ids: Dictionary = {}
var unlocked_shortcuts: Dictionary = {}
var chapter2_seal_opened: bool = false

var current_chapter_id: String = "ch1"
var current_room_id: String = "camp_temple"
var shrine_checkpoint_room_id: String = "camp_temple"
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_post_ready_sync")


func _process(delta: float) -> void:
	if get_tree().paused:
		return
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


func start_new_journey() -> void:
	current_room_id = DataLoader.get_default_hub_id()
	current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	shrine_checkpoint_room_id = current_room_id
	prologue_checkpoint_room_id = ""
	pending_spawn_key = "default"
	execution_active = false
	cancel_hitstop()
	defeated_enemies.clear()
	defeated_permanent_enemies.clear()
	opened_chests.clear()
	inventory.clear()
	visited_rooms = {current_room_id: true}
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
	collected_lore_ids.clear()
	unlocked_shortcuts.clear()
	chapter2_seal_opened = false
	combat_active = false
	gourd_max_charges = 3
	gourd_charges = 3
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
	# 序章检查点：进入任意 pro_01..pro_04 即记录为最近激活的序章检查点
	if DataLoader.is_prologue_room(rid):
		prologue_checkpoint_room_id = rid
	var next_ch: String = DataLoader.get_room_chapter_id(rid)
	if next_ch != current_chapter_id:
		current_chapter_id = next_ch
		chapter_changed.emit(current_chapter_id)


func has_save_file(path: String = SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(path: String = SAVE_PATH) -> bool:
	var sb: Node = _get_skill_board_system()
	var inv: Node = _get_inventory_system()
	var ms: Node = _get_mastery_system()
	var ask: Node = _get_active_skill_system()

	var payload: Dictionary = {
		"version": 3,
		"difficulty_id": difficulty_id,
		"gourd_charges": gourd_charges,
		"gourd_max_charges": gourd_max_charges,
		"collected_lore_ids": collected_lore_ids,
		"unlocked_shortcuts": unlocked_shortcuts,
		"chapter2_seal_opened": chapter2_seal_opened,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"current_chapter_id": current_chapter_id,
		"current_room_id": current_room_id,
		"shrine_checkpoint_room_id": shrine_checkpoint_room_id,
		"prologue_checkpoint_room_id": prologue_checkpoint_room_id,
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
	return true


func load_game(path: String = SAVE_PATH) -> bool:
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
	current_room_id = saved_room
	current_chapter_id = str(data.get("current_chapter_id", DataLoader.get_room_chapter_id(current_room_id)))
	var saved_cp: String = str(data.get("shrine_checkpoint_room_id", DataLoader.get_default_hub_id()))
	if DataLoader.get_room(saved_cp).is_empty():
		saved_cp = DataLoader.get_default_hub_id()
	shrine_checkpoint_room_id = saved_cp
	# 旧档兼容：无 prologue_checkpoint_room_id 字段时不崩；若当前正在序章则回落到该房间
	var saved_pro_cp: String = str(data.get("prologue_checkpoint_room_id", ""))
	if not saved_pro_cp.is_empty() and DataLoader.is_prologue_room(saved_pro_cp) and not DataLoader.get_room(saved_pro_cp).is_empty():
		prologue_checkpoint_room_id = DataLoader.resolve_room_id(saved_pro_cp)
	elif DataLoader.is_prologue_room(current_room_id):
		prologue_checkpoint_room_id = DataLoader.resolve_room_id(current_room_id)
	else:
		prologue_checkpoint_room_id = ""
	pending_spawn_key = "default"
	execution_active = false

	defeated_enemies = (data.get("defeated_enemies", {}) as Dictionary).duplicate()
	defeated_permanent_enemies = (data.get("defeated_permanent_enemies", {}) as Dictionary).duplicate()
	opened_chests = (data.get("opened_chests", {}) as Dictionary).duplicate()
	visited_rooms = (data.get("visited_rooms", {current_room_id: true}) as Dictionary).duplicate()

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
	var saved_diff: String = str(data.get("difficulty_id", DataLoader.get_default_difficulty()))
	if DataLoader.get_difficulty(saved_diff).is_empty() or str(DataLoader.get_difficulty(saved_diff).get("id", "")) != saved_diff:
		saved_diff = DataLoader.get_default_difficulty()
	difficulty_id = saved_diff
	gourd_max_charges = clampi(int(data.get("gourd_max_charges", 3)), 3, 5)
	gourd_charges = clampi(int(data.get("gourd_charges", gourd_max_charges)), 0, gourd_max_charges)
	collected_lore_ids = (data.get("collected_lore_ids", {}) as Dictionary).duplicate()
	unlocked_shortcuts = (data.get("unlocked_shortcuts", {}) as Dictionary).duplicate()
	chapter2_seal_opened = bool(data.get("chapter2_seal_opened", false))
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
					inv.call("add_item", str(k), int((legacy_inv as Dictionary)[k]), true)
	else:
		inventory = (data.get("inventory", {}) as Dictionary).duplicate()

	recalculate_player_stats()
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
	return true


# ---- Difficulty / Gourd / Lore / Shortcuts (V7) ----

func get_difficulty_def() -> Dictionary:
	return DataLoader.get_difficulty(difficulty_id)


func get_difficulty_mult(key: String, default_value: float = 1.0) -> float:
	var def: Dictionary = get_difficulty_def()
	return float(def.get(key, default_value)) if not def.is_empty() else default_value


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


func use_gourd() -> int:
	if gourd_charges <= 0 or current_hp <= 0:
		return 0
	gourd_charges -= 1
	var before: int = current_hp
	var heal_amt: int = maxi(1, int(round(float(max_hp) * 0.38)))
	heal_player(heal_amt)
	gourd_changed.emit(gourd_charges, gourd_max_charges)
	save_game()
	return current_hp - before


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


func unlock_shortcut(shortcut_id: String) -> bool:
	if shortcut_id.is_empty() or bool(unlocked_shortcuts.get(shortcut_id, false)):
		return false
	unlocked_shortcuts[shortcut_id] = true
	shortcut_unlocked.emit(shortcut_id)
	save_game()
	return true


func is_shortcut_unlocked(shortcut_id: String) -> bool:
	return bool(unlocked_shortcuts.get(shortcut_id, false))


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
	_slowmo_token += 1
	var my_token: int = _slowmo_token
	Engine.time_scale = clampf(scale_val, 0.08, 0.85)
	var timer: SceneTreeTimer = get_tree().create_timer(duration_sec, true, false, true)
	timer.timeout.connect(func() -> void:
		if _slowmo_token == my_token and not _is_hitstop_active:
			Engine.time_scale = 1.0
	)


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


func mark_chest_opened(chest_id: String) -> void:
	if chest_id.is_empty():
		return
	opened_chests[chest_id] = true
	save_game()


func is_chest_opened(chest_id: String) -> bool:
	return bool(opened_chests.get(chest_id, false))


func sync_legacy_inventory_snapshot(summary: Dictionary) -> void:
	inventory = summary.duplicate()
	inventory_changed.emit(inventory.duplicate())


func add_item(item_id: String, count: int = 1) -> void:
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


func rest_at_shrine() -> void:
	shrine_checkpoint_room_id = current_room_id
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


func handle_player_death() -> void:
	# 铁律：死亡保留全部战利品、墨能、灵盘与精通进度；重置普通小怪、满血并补满葫芦
	current_hp = max_hp
	defeated_enemies.clear()
	refill_gourd()
	execution_active = false
	var in_prologue: bool = DataLoader.is_prologue_room(current_room_id) or current_chapter_id == "ch0_prologue"
	if in_prologue:
		# 序章铁律：绝不可跳到第一章营地 camp_temple；原地回最近激活的序章检查点（无则回 pro_01 起点）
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
		save_game()
		hp_changed.emit(current_hp, max_hp)
		var room_name: String = str(DataLoader.get_room(current_room_id).get("name", current_room_id)).split(" · ")[0]
		toast_requested.emit("灯灭 · 序章残灯重燃于「%s」 · 战利品与精通尽数保留" % room_name)
		var st_pro: Node = _get_story_toast()
		if st_pro != null:
			st_pro.call("show_notice", "灯灭 · 残灯未熄，重燃于「%s」" % room_name, Color(0.86, 0.78, 0.62, 1.0))
		return
	# 第一章及以后：回返引魂灯检查点（默认第一章营地 camp_temple）
	current_room_id = shrine_checkpoint_room_id if not DataLoader.get_room(shrine_checkpoint_room_id).is_empty() else DataLoader.get_default_hub_id()
	current_chapter_id = DataLoader.get_room_chapter_id(current_room_id)
	pending_spawn_key = "default"
	save_game()
	hp_changed.emit(current_hp, max_hp)
	toast_requested.emit("重伤归返引魂灯 · 战利品与精通尽数保留")


func request_input_reset(reason: String) -> void:
	input_reset_requested.emit(reason)


func trigger_screen_shake(strength: float, direction: Vector2 = Vector2.RIGHT) -> void:
	screen_shake_requested.emit(strength, direction)


## V7.3 瞬时微推镜（重击终结 / 暴击 / 完美弹反 / 破韧）：amount 为目标 zoom 倍率（1.04~1.07），1.0 表示复位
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
	var my_token: int = _hitstop_token
	_is_hitstop_active = true
	last_hitstop_duration_ms = duration_ms
	Engine.time_scale = 0.04
	var timer: SceneTreeTimer = get_tree().create_timer(float(duration_ms) / 1000.0, true, false, true)
	timer.timeout.connect(func() -> void:
		if _hitstop_token == my_token:
			Engine.time_scale = 1.0
			_is_hitstop_active = false
	)


func trigger_hitstop_then_slowmo(duration_ms: int, slowmo_sec: float = 0.15, slowmo_scale: float = 0.24) -> void:
	# 完美弹反专属：0.12s 顿帧（time_scale≈0.04）结束后接 0.15s 慢动作，随后恢复 1.0
	if duration_ms <= 0:
		trigger_slowmo(slowmo_sec, slowmo_scale)
		return
	_slowmo_token += 1
	var my_slow: int = _slowmo_token
	_hitstop_token += 1
	var my_hit: int = _hitstop_token
	_is_hitstop_active = true
	last_hitstop_duration_ms = duration_ms
	Engine.time_scale = 0.04
	var hit_timer: SceneTreeTimer = get_tree().create_timer(float(duration_ms) / 1000.0, true, false, true)
	hit_timer.timeout.connect(func() -> void:
		if _hitstop_token != my_hit:
			return
		_is_hitstop_active = false
		if slowmo_sec <= 0.0:
			Engine.time_scale = 1.0
			return
		Engine.time_scale = clampf(slowmo_scale, 0.08, 0.85)
		var slow_timer: SceneTreeTimer = get_tree().create_timer(slowmo_sec, true, false, true)
		slow_timer.timeout.connect(func() -> void:
			if _slowmo_token == my_slow and not _is_hitstop_active:
				Engine.time_scale = 1.0
		)
	)


func cancel_hitstop() -> void:
	_hitstop_token += 1
	_slowmo_token += 1
	Engine.time_scale = 1.0
	_is_hitstop_active = false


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
