extends Node
class_name FerryTrialManager
## 《墨劫》T-040 阶段 3「渡口试炼」可重复多波次竞技场管理器：
## - 外置 data/ferry_trial.json 驱动 3 波递增波次（波 1~2 新机制怪组合，波 3 含精英先锋）；
## - 支持开始、清波递增、胜利结算（残墨晶 + 赤印钥碎片）与失败/离场安全复位；
## - 严禁直接写 Engine.time_scale 或 SceneTree.paused（完全走 GameState 统一入口）。

signal trial_started(total_waves: int)
signal wave_started(wave_index: int, total_waves: int, title: String)
signal wave_cleared(wave_index: int, total_waves: int)
signal trial_completed(rewards: Dictionary)
signal trial_reset(reason: String)

const TEST_MOB_SCENE: PackedScene = preload("res://scenes/enemies/TestMob.tscn")

var is_active: bool = false
var current_wave_index: int = 0
var total_waves: int = 0
var center_x: float = 860.0
var ground_y: float = 230.0
var room_width: float = 1680.0
var last_rewards: Dictionary = {}

var _room: Node = null
var _trial_def: Dictionary = {}
var _wave_enemies: Array[Node] = []
var _wave_counter: int = 0


func setup(room_node: Node, anchor_x: float, floor_y: float, width: float) -> void:
	_room = room_node
	center_x = anchor_x
	ground_y = floor_y
	room_width = width
	_trial_def = DataLoader.get_ferry_trial_def()
	var waves: Array = _trial_def.get("waves", []) as Array
	total_waves = waves.size()


func start_trial() -> bool:
	if is_active or _room == null:
		return false
	_trial_def = DataLoader.get_ferry_trial_def()
	var waves: Array = _trial_def.get("waves", []) as Array
	if waves.is_empty():
		return false
	total_waves = waves.size()
	is_active = true
	current_wave_index = 0
	last_rewards = {}
	trial_started.emit(total_waves)
	StoryToast.show_notice("【渡口试炼开启】共 %d 波墨潮 · 守住渡口！" % total_waves, Color(0.92, 0.72, 0.36, 1.0))
	_spawn_wave(0)
	return true


func _spawn_wave(wave_idx: int) -> void:
	_clear_wave_nodes()
	var waves: Array = _trial_def.get("waves", []) as Array
	if wave_idx < 0 or wave_idx >= waves.size():
		_complete_trial()
		return
	current_wave_index = wave_idx + 1
	var wdef: Dictionary = waves[wave_idx] as Dictionary
	var wtitle: String = str(wdef.get("title", "第 %d 波" % current_wave_index))
	var spawns: Array = wdef.get("spawns", []) as Array
	_wave_counter += 1
	for i in range(spawns.size()):
		var sp: Dictionary = spawns[i] as Dictionary
		var def_id: String = str(sp.get("enemy_def_id", "enemy_fire_puppet"))
		var edef: Dictionary = DataLoader.get_enemy_def(def_id)
		if edef.is_empty():
			continue
		var cfg: Dictionary = edef.duplicate(true)
		cfg["id"] = "ferry_trial_w%d_%d_%d" % [_wave_counter, current_wave_index, i]
		cfg["enemy_def_id"] = def_id
		cfg["permanent"] = bool(sp.get("override_permanent", false))
		cfg["persist_defeat"] = false
		if sp.has("override_name"):
			cfg["name"] = str(sp.get("override_name"))
		if sp.has("override_hp"):
			cfg["max_hp"] = int(sp.get("override_hp"))
		cfg["x"] = clampf(center_x + float(sp.get("offset_x", 0.0)), 64.0, maxf(120.0, room_width - 64.0))
		cfg["y"] = ground_y
		var mob: TestMob = TEST_MOB_SCENE.instantiate() as TestMob
		mob.name = "TrialEnemy_%s" % str(cfg["id"])
		mob.z_index = 9
		mob.configure(cfg, ground_y)
		mob.set_meta("ferry_trial_mob", true)
		mob.defeated.connect(_on_trial_enemy_defeated)
		_room.add_child(mob)
		_wave_enemies.append(mob)
	wave_started.emit(current_wave_index, total_waves, wtitle)
	StoryToast.show_lamp_tip("渡口试炼 %d/%d：%s" % [current_wave_index, total_waves, wtitle])


func _on_trial_enemy_defeated(_eid: String, _drop_id: String, _pos: Vector2) -> void:
	if not is_active:
		return
	var alive: int = 0
	for n in _wave_enemies:
		if n != null and is_instance_valid(n) and not bool(n.call("is_dead_state")):
			alive += 1
	if alive > 0:
		return
	var waves: Array = _trial_def.get("waves", []) as Array
	var wdef: Dictionary = waves[current_wave_index - 1] as Dictionary if (current_wave_index - 1) < waves.size() else {}
	var wbonus: Dictionary = wdef.get("wave_bonus", {}) as Dictionary
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null:
		for item_id in wbonus.keys():
			inv.call("add_item", str(item_id), int(wbonus[item_id]), true)
	wave_cleared.emit(current_wave_index, total_waves)
	GameState.record_ferry_trial_result(current_wave_index, false)
	if current_wave_index >= total_waves:
		_complete_trial()
	else:
		_spawn_wave(current_wave_index)


func _complete_trial() -> void:
	is_active = false
	_clear_wave_nodes()
	var rewards: Dictionary = (_trial_def.get("clear_rewards", {"ink_crystal": 8, "key_seal_shard": 2}) as Dictionary).duplicate(true)
	var inv: Node = get_node_or_null("/root/InventorySystem")
	if inv != null:
		for k in rewards.keys():
			if not DataLoader.is_cinnabar_vault_only(str(k)):
				inv.call("add_item", str(k), int(rewards[k]), true)
	last_rewards = rewards
	GameState.record_ferry_trial_result(total_waves, true)
	AudioManager.play_sfx("level_up_gong", 0.06, -1.0)
	StoryToast.show_notice("【渡口试炼通关】获残墨晶 ×%d · 赤印钥碎片 ×%d（3 枚可合炼赤印钥）" % [
		int(rewards.get("ink_crystal", 0)),
		int(rewards.get("key_seal_shard", 0)),
	], Color(0.96, 0.80, 0.42, 1.0))
	trial_completed.emit(rewards)


func abort_trial(reason: String = "retreat") -> void:
	if not is_active and _wave_enemies.is_empty():
		return
	is_active = false
	current_wave_index = 0
	_clear_wave_nodes()
	trial_reset.emit(reason)


func get_active_wave_enemies() -> Array[Node]:
	var out: Array[Node] = []
	for n in _wave_enemies:
		if n != null and is_instance_valid(n) and not bool(n.call("is_dead_state")):
			out.append(n)
	return out


func get_status() -> Dictionary:
	return {
		"active": is_active,
		"current_wave": current_wave_index,
		"total_waves": total_waves,
		"alive_count": get_active_wave_enemies().size(),
		"clears": GameState.ferry_trial_clears,
		"best_wave": GameState.ferry_trial_best_wave,
	}


func _clear_wave_nodes() -> void:
	for n in _wave_enemies:
		if n != null and is_instance_valid(n):
			n.queue_free()
	_wave_enemies.clear()
