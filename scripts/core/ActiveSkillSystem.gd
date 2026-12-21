extends Node
## 《墨劫》V8 主动墨技与调息系统（Autoload）：
## - 4 大分类固定槽位：上 blade_wave / 右 dash_step / 下 seal_break / 左 lantern_ward；
## - 同类严格单槽位（同类已解锁技能切换自动替换旧招，跨类装配被拒）；
## - 正常新开局仅持有 1 个初始基础技能「墨波」（skill_ink_wave），其余经残简 / 灵盘 / Boss / GM 解锁；
## - 冷却自动受 GameState.computed_stats["cooldown_reduction"] 缩减（封顶 50%），支持存档序列化与旧档兼容。

signal slots_changed(slots: Array)
signal skill_cast(slot_index: int, skill_id: String, cooldown_sec: float)
signal cooldown_updated()
signal ink_art_unlocked(skill_id: String)
signal skill_unlocked(skill_id: String)

const SLOT_COUNT: int = 4
const SAVE_VERSION: int = 2
const SLOT_CATEGORIES: Array[String] = ["blade_wave", "dash_step", "seal_break", "lantern_ward"]
const CATEGORY_TO_SLOT: Dictionary = {
	"blade_wave": 0,
	"dash_step": 1,
	"seal_break": 2,
	"lantern_ward": 3,
}
const CATEGORY_NAMES: Dictionary = {
	"blade_wave": "御剑 · 上",
	"dash_step": "身法 · 右",
	"seal_break": "震岳 · 下",
	"lantern_ward": "灯火 · 左",
}
const CATEGORY_DIR_KEYS: Dictionary = {
	"blade_wave": "W",
	"dash_step": "D",
	"seal_break": "S",
	"lantern_ward": "A",
}
const CORE_INK_ARTS: Array[String] = [
	"skill_ink_wave",
	"skill_feibai_dash",
	"skill_zhenyue_seal",
	"skill_soul_ward",
]
const INITIAL_SKILL_ID: String = "skill_ink_wave"
const SKILL_ALIASES: Dictionary = {}

var equipped_slots: Array[String] = ["", "", "", ""]
var unlocked_ink_arts: Dictionary = {}
var cooldowns: Dictionary = {}
var cooldown_max: Dictionary = {}
var cast_count: int = 0
var last_cast_skill_id: String = ""


func _ready() -> void:
	_ensure_initial_defaults()
	call_deferred("_connect_signals")


func _connect_signals() -> void:
	var sb: Node = get_node_or_null("/root/SkillBoardSystem")
	if sb != null and not sb.node_unlocked.is_connected(_on_skill_node_unlocked):
		sb.node_unlocked.connect(_on_skill_node_unlocked)


func _ensure_initial_defaults() -> void:
	if equipped_slots.size() != SLOT_COUNT:
		equipped_slots = ["", "", "", ""]
	if not unlocked_ink_arts.has(INITIAL_SKILL_ID):
		unlocked_ink_arts[INITIAL_SKILL_ID] = true
	if equipped_slots[0].is_empty() and not unlocked_ink_arts.is_empty():
		equipped_slots[0] = INITIAL_SKILL_ID


func normalize_skill_id(skill_id: String) -> String:
	if skill_id.is_empty():
		return ""
	var sid: String = skill_id
	if SKILL_ALIASES.has(sid):
		sid = str(SKILL_ALIASES[sid])
	if not DataLoader.get_active_skill(sid).is_empty():
		return sid
	return ""


func reset() -> void:
	equipped_slots = ["", "", "", ""]
	unlocked_ink_arts.clear()
	cooldowns.clear()
	cooldown_max.clear()
	cast_count = 0
	last_cast_skill_id = ""
	# 正常新开局：仅 1 个初始基础技能（墨波），其余必须探索 / 灵盘 / Boss 解锁
	unlocked_ink_arts[INITIAL_SKILL_ID] = true
	equipped_slots[0] = INITIAL_SKILL_ID
	slots_changed.emit(equipped_slots.duplicate())


func _process(delta: float) -> void:
	if cooldowns.is_empty():
		return
	var changed: bool = false
	var done_keys: Array[String] = []
	for sid in cooldowns.keys():
		var rem: float = maxf(0.0, float(cooldowns[sid]) - delta)
		cooldowns[sid] = rem
		changed = true
		if rem <= 0.0:
			done_keys.append(str(sid))
	for k in done_keys:
		cooldowns.erase(k)
	if changed:
		cooldown_updated.emit()


func _on_skill_node_unlocked(node_id: String) -> void:
	var nd: Dictionary = DataLoader.get_skill_node(node_id)
	var eff: Dictionary = nd.get("effects", {}) as Dictionary
	var sid: String = normalize_skill_id(str(eff.get("unlock_skill", "")))
	if sid.is_empty():
		return
	unlock_ink_art(sid, true)


func unlock_ink_art(skill_id: String, auto_equip: bool = true) -> bool:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		return false
	var sk: Dictionary = DataLoader.get_active_skill(sid)
	var is_new: bool = not bool(unlocked_ink_arts.get(sid, false))
	unlocked_ink_arts[sid] = true
	if auto_equip:
		var cat: String = str(sk.get("category", ""))
		var slot: int = int(CATEGORY_TO_SLOT.get(cat, -1))
		if slot >= 0:
			# 同类单槽位：新招自动替换同分类旧招
			equip_skill(slot, sid, true)
	if is_new:
		ink_art_unlocked.emit(sid)
		skill_unlocked.emit(sid)
		slots_changed.emit(equipped_slots.duplicate())
	GameState.save_game()
	return true


## 兼容旧接口：解锁 4 个基础主动墨技并按 4 大分类装配
func unlock_all_four_ink_arts() -> void:
	for i in range(CORE_INK_ARTS.size()):
		var sid: String = CORE_INK_ARTS[i]
		unlocked_ink_arts[sid] = true
		equip_skill(i, sid, true)
	slots_changed.emit(equipped_slots.duplicate())
	GameState.save_game()


## GM 一键解锁全部既有主动招式（不扩写新技能）
func unlock_all_active_skills() -> int:
	var count: int = 0
	for sk_v in DataLoader.get_all_active_skills():
		if typeof(sk_v) != TYPE_DICTIONARY:
			continue
		var sid: String = normalize_skill_id(str((sk_v as Dictionary).get("id", "")))
		if sid.is_empty():
			continue
		unlocked_ink_arts[sid] = true
		count += 1
	# 4 基础槽位保证装上核心招，其余已解锁可在轮盘/灵盘同类切换
	for i in range(CORE_INK_ARTS.size()):
		var core_sid: String = CORE_INK_ARTS[i]
		if not equipped_slots[i].is_empty() and is_skill_unlocked(equipped_slots[i]):
			continue
		equipped_slots[i] = core_sid
	slots_changed.emit(equipped_slots.duplicate())
	GameState.save_game()
	return count


func is_skill_unlocked(skill_id: String) -> bool:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		return false
	if bool(unlocked_ink_arts.get(sid, false)):
		return true
	if bool(unlocked_ink_arts.get(skill_id, false)):
		return true
	if GameState.unlocked_skills.has(sid) or GameState.unlocked_skills.has(skill_id):
		return true
	return false


func get_unlocked_active_skills() -> Array[String]:
	var out: Array[String] = []
	for sk_v in DataLoader.get_all_active_skills():
		if typeof(sk_v) != TYPE_DICTIONARY:
			continue
		var sid: String = str((sk_v as Dictionary).get("id", ""))
		if is_skill_unlocked(sid) and not out.has(sid):
			out.append(sid)
	return out


func get_slot_skill(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return ""
	return equipped_slots[slot_index]


func get_slot_category(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return ""
	return SLOT_CATEGORIES[slot_index]


func get_category_slot(category: String) -> int:
	return int(CATEGORY_TO_SLOT.get(category, -1))


func get_equipped_by_category(category: String) -> String:
	var slot: int = get_category_slot(category)
	if slot < 0:
		return ""
	return equipped_slots[slot]


func equip_skill(slot_index: int, skill_id: String, silent: bool = false) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if skill_id.is_empty():
		equipped_slots[slot_index] = ""
		slots_changed.emit(equipped_slots.duplicate())
		return true
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		return false
	var def: Dictionary = DataLoader.get_active_skill(sid)
	if def.is_empty():
		return false
	if not is_skill_unlocked(sid):
		return false
	var cat: String = str(def.get("category", ""))
	var required_slot: int = int(CATEGORY_TO_SLOT.get(cat, -1))
	if required_slot < 0 or required_slot != slot_index:
		return false
	# 同类单槽位：清除其它槽位残留的同一 id，再覆盖本分类槽位
	for i in range(SLOT_COUNT):
		if i != slot_index and equipped_slots[i] == sid:
			equipped_slots[i] = ""
	equipped_slots[slot_index] = sid
	slots_changed.emit(equipped_slots.duplicate())
	if not silent:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "ui_equip", 0.05)
		GameState.save_game()
	return true


func equip_by_category(category: String, skill_id: String, silent: bool = false) -> bool:
	var slot: int = get_category_slot(category)
	if slot < 0:
		return false
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		return false
	var def: Dictionary = DataLoader.get_active_skill(sid)
	if str(def.get("category", "")) != category:
		return false
	return equip_skill(slot, sid, silent)


func can_equip_skill_to_slot(skill_id: String, slot_index: int) -> bool:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty() or slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if not is_skill_unlocked(sid):
		return false
	var cat: String = str(DataLoader.get_active_skill(sid).get("category", ""))
	return int(CATEGORY_TO_SLOT.get(cat, -1)) == slot_index


func get_effective_cooldown(skill_id: String) -> float:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		sid = skill_id
	var def: Dictionary = DataLoader.get_active_skill(sid)
	var base_cd: float = maxf(0.4, float(def.get("cooldown", 3.0)))
	var cdr: float = clampf(float(GameState.computed_stats.get("cooldown_reduction", 0.0)), 0.0, 0.50)
	return maxf(0.4, base_cd * (1.0 - cdr))


func get_remaining_cooldown(skill_id: String) -> float:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		sid = skill_id
	return maxf(0.0, float(cooldowns.get(sid, 0.0)))


func get_cooldown_ratio(skill_id: String) -> float:
	var sid: String = normalize_skill_id(skill_id)
	if sid.is_empty():
		sid = skill_id
	var rem: float = get_remaining_cooldown(sid)
	if rem <= 0.0:
		return 0.0
	var mx: float = maxf(0.1, float(cooldown_max.get(sid, get_effective_cooldown(sid))))
	return clampf(rem / mx, 0.0, 1.0)


func can_cast_slot(slot_index: int) -> Dictionary:
	var sid: String = get_slot_skill(slot_index)
	if sid.is_empty():
		return {"ok": false, "reason": "槽位未装配招式", "skill_id": ""}
	if not is_skill_unlocked(sid):
		return {"ok": false, "reason": "招式尚未解锁", "skill_id": sid}
	var rem: float = get_remaining_cooldown(sid)
	if rem > 0.0:
		return {"ok": false, "reason": "调息中 (%.1fs)" % rem, "skill_id": sid}
	var def: Dictionary = DataLoader.get_active_skill(sid)
	var ink_cost: float = float(def.get("ink_cost", 0.0))
	if ink_cost > 0.0 and GameState.ink_intent < ink_cost:
		return {"ok": false, "reason": "墨意不足（需 %d）" % int(ink_cost), "skill_id": sid}
	return {"ok": true, "reason": "可施放", "skill_id": sid}


func consume_cooldown_for_slot(slot_index: int) -> Dictionary:
	var check: Dictionary = can_cast_slot(slot_index)
	if not bool(check.get("ok", false)):
		return {}
	var sid: String = str(check.get("skill_id", ""))
	var def: Dictionary = DataLoader.get_active_skill(sid)
	var ink_cost: float = float(def.get("ink_cost", 0.0))
	if ink_cost > 0.0:
		if not GameState.consume_ink_intent(ink_cost):
			return {}
	var cd: float = get_effective_cooldown(sid)
	cooldowns[sid] = cd
	cooldown_max[sid] = cd
	cast_count += 1
	last_cast_skill_id = sid
	skill_cast.emit(slot_index, sid, cd)
	cooldown_updated.emit()
	return def


func clear_all_cooldowns() -> void:
	cooldowns.clear()
	cooldown_max.clear()
	cooldown_updated.emit()


func serialize() -> Dictionary:
	var arts: Array[String] = []
	for k in unlocked_ink_arts.keys():
		if bool(unlocked_ink_arts[k]):
			var sid: String = normalize_skill_id(str(k))
			if not sid.is_empty() and not arts.has(sid):
				arts.append(sid)
	return {
		"version": SAVE_VERSION,
		"equipped_slots": equipped_slots.duplicate(),
		"unlocked_ink_arts": arts,
	}


func deserialize(data: Dictionary) -> void:
	equipped_slots = ["", "", "", ""]
	unlocked_ink_arts.clear()
	cooldowns.clear()
	cooldown_max.clear()
	cast_count = 0
	last_cast_skill_id = ""
	if data.is_empty():
		reset()
		return
	var saved_arts: Variant = data.get("unlocked_ink_arts", [])
	if typeof(saved_arts) == TYPE_ARRAY:
		for a in (saved_arts as Array):
			var sid: String = normalize_skill_id(str(a))
			if not sid.is_empty():
				unlocked_ink_arts[sid] = true
	var saved: Variant = data.get("equipped_slots", [])
	if typeof(saved) == TYPE_ARRAY:
		var saved_arr: Array = saved as Array
		# 第一遍：严格分类匹配槽位
		for i in range(mini(SLOT_COUNT, saved_arr.size())):
			var sid2: String = normalize_skill_id(str(saved_arr[i]))
			if sid2.is_empty() or not is_skill_unlocked(sid2):
				continue
			var cat: String = str(DataLoader.get_active_skill(sid2).get("category", ""))
			if int(CATEGORY_TO_SLOT.get(cat, -1)) == i:
				equipped_slots[i] = sid2
		# 第二遍：旧档错槽 / 分类归位（同类仅保留首个）
		for i2 in range(mini(SLOT_COUNT, saved_arr.size())):
			var sid3: String = normalize_skill_id(str(saved_arr[i2]))
			if sid3.is_empty() or not is_skill_unlocked(sid3):
				continue
			var cat2: String = str(DataLoader.get_active_skill(sid3).get("category", ""))
			var target_slot: int = int(CATEGORY_TO_SLOT.get(cat2, -1))
			if target_slot < 0 or not equipped_slots[target_slot].is_empty():
				continue
			equipped_slots[target_slot] = sid3
	# 旧版 V7.3 四槽全空且存档未含技能时，保持 0 技能（≤1 符合新契约）
	slots_changed.emit(equipped_slots.duplicate())
