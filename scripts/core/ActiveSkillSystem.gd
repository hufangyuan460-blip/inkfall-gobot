extends Node
## 《墨劫》主动墨技与调息系统（Autoload）：
## - 支持 4 个快捷槽位（0: 1/Q、1: 2/R、2: 3、3: 4），驱动 4 个武器无关主动墨技（墨波/飞白掠/镇岳印/引魂障，耗墨意）
##   及五墨灵盘分支主动招式；
## - 冷却自动受 GameState.computed_stats["cooldown_reduction"] 缩减（封顶 50%），支持存档序列化。

signal slots_changed(slots: Array)
signal skill_cast(slot_index: int, skill_id: String, cooldown_sec: float)
signal cooldown_updated()
signal ink_art_unlocked(skill_id: String)

const SLOT_COUNT: int = 4
const CORE_INK_ARTS: Array[String] = [
	"skill_ink_wave",
	"skill_feibai_dash",
	"skill_zhenyue_seal",
	"skill_soul_ward",
]

var equipped_slots: Array[String] = ["", "", "", ""]
var unlocked_ink_arts: Dictionary = {}
var cooldowns: Dictionary = {}
var cooldown_max: Dictionary = {}


func _ready() -> void:
	call_deferred("_connect_signals")


func _connect_signals() -> void:
	var sb: Node = get_node_or_null("/root/SkillBoardSystem")
	if sb != null and not sb.node_unlocked.is_connected(_on_skill_node_unlocked):
		sb.node_unlocked.connect(_on_skill_node_unlocked)


func reset() -> void:
	equipped_slots = ["", "", "", ""]
	unlocked_ink_arts.clear()
	cooldowns.clear()
	cooldown_max.clear()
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
	var sid: String = str(eff.get("unlock_skill", ""))
	if sid.is_empty() or DataLoader.get_active_skill(sid).is_empty():
		return
	if equipped_slots.has(sid):
		return
	for i in range(SLOT_COUNT):
		if equipped_slots[i].is_empty():
			equip_skill(i, sid, true)
			return


func unlock_ink_art(skill_id: String, auto_equip: bool = true) -> bool:
	var sk: Dictionary = DataLoader.get_active_skill(skill_id)
	if sk.is_empty():
		return false
	var is_new: bool = not bool(unlocked_ink_arts.get(skill_id, false))
	unlocked_ink_arts[skill_id] = true
	if auto_equip and not equipped_slots.has(skill_id):
		var pref_slot: int = int(sk.get("default_slot", -1))
		if pref_slot >= 0 and pref_slot < SLOT_COUNT and equipped_slots[pref_slot].is_empty():
			equip_skill(pref_slot, skill_id, true)
		else:
			for i in range(SLOT_COUNT):
				if equipped_slots[i].is_empty():
					equip_skill(i, skill_id, true)
					break
	if is_new:
		ink_art_unlocked.emit(skill_id)
	GameState.save_game()
	return true


func unlock_all_four_ink_arts() -> void:
	for i in range(CORE_INK_ARTS.size()):
		var sid: String = CORE_INK_ARTS[i]
		unlocked_ink_arts[sid] = true
		equip_skill(i, sid, true)
	GameState.save_game()


func is_skill_unlocked(skill_id: String) -> bool:
	return bool(unlocked_ink_arts.get(skill_id, false)) or GameState.unlocked_skills.has(skill_id)


func get_unlocked_active_skills() -> Array[String]:
	var out: Array[String] = []
	for sid in unlocked_ink_arts.keys():
		if bool(unlocked_ink_arts[sid]) and not DataLoader.get_active_skill(str(sid)).is_empty():
			out.append(str(sid))
	for sid in GameState.unlocked_skills:
		if not DataLoader.get_active_skill(sid).is_empty() and not out.has(sid):
			out.append(sid)
	return out


func get_slot_skill(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return ""
	return equipped_slots[slot_index]


func equip_skill(slot_index: int, skill_id: String, silent: bool = false) -> bool:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return false
	if not skill_id.is_empty():
		if DataLoader.get_active_skill(skill_id).is_empty():
			return false
		if not is_skill_unlocked(skill_id):
			return false
		for i in range(SLOT_COUNT):
			if i != slot_index and equipped_slots[i] == skill_id:
				equipped_slots[i] = equipped_slots[slot_index]
	equipped_slots[slot_index] = skill_id
	slots_changed.emit(equipped_slots.duplicate())
	if not silent:
		var am: Node = get_node_or_null("/root/AudioManager")
		if am != null:
			am.call("play_sfx", "ui_equip", 0.05)
		GameState.save_game()
	return true


func get_effective_cooldown(skill_id: String) -> float:
	var def: Dictionary = DataLoader.get_active_skill(skill_id)
	var base_cd: float = maxf(0.4, float(def.get("cooldown", 3.0)))
	var cdr: float = clampf(float(GameState.computed_stats.get("cooldown_reduction", 0.0)), 0.0, 0.50)
	return maxf(0.4, base_cd * (1.0 - cdr))


func get_remaining_cooldown(skill_id: String) -> float:
	return maxf(0.0, float(cooldowns.get(skill_id, 0.0)))


func get_cooldown_ratio(skill_id: String) -> float:
	var rem: float = get_remaining_cooldown(skill_id)
	if rem <= 0.0:
		return 0.0
	var mx: float = maxf(0.1, float(cooldown_max.get(skill_id, get_effective_cooldown(skill_id))))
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
			arts.append(str(k))
	return {
		"equipped_slots": equipped_slots.duplicate(),
		"unlocked_ink_arts": arts,
	}


func deserialize(data: Dictionary) -> void:
	equipped_slots = ["", "", "", ""]
	unlocked_ink_arts.clear()
	cooldowns.clear()
	cooldown_max.clear()
	var saved_arts: Variant = data.get("unlocked_ink_arts", [])
	if typeof(saved_arts) == TYPE_ARRAY:
		for a in (saved_arts as Array):
			unlocked_ink_arts[str(a)] = true
	var saved: Variant = data.get("equipped_slots", [])
	if typeof(saved) == TYPE_ARRAY:
		for i in range(mini(SLOT_COUNT, (saved as Array).size())):
			var sid: String = str((saved as Array)[i])
			if not sid.is_empty() and is_skill_unlocked(sid) and not DataLoader.get_active_skill(sid).is_empty():
				equipped_slots[i] = sid
	slots_changed.emit(equipped_slots.duplicate())
