extends Node
## 《墨劫》全局状态中心：玩家血量、房间与出生点、普通怪击杀记录（坐引魂灯才重置）、背包掉落与全局顿帧。

signal hp_changed(current_hp: int, max_hp: int)
signal inventory_changed(items: Dictionary)
signal shrine_rested()
signal input_reset_requested(reason: String)
signal toast_requested(message: String)
signal hurt_vignette_requested(strength: float)
signal screen_shake_requested(strength: float, direction: Vector2)

const SAVE_PATH: String = "user://inkfall_save.json"

var max_hp: int = 120
var current_hp: int = 120
var current_room_id: String = "camp_temple"
var pending_spawn_key: String = "default"
var defeated_enemies: Dictionary = {}
var opened_chests: Dictionary = {}
var inventory: Dictionary = {}
var visited_rooms: Dictionary = {"camp_temple": true}

var _hitstop_token: int = 0
var _is_hitstop_active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		request_input_reset("focus_out")


func start_new_journey() -> void:
	max_hp = 120
	current_hp = max_hp
	current_room_id = DataLoader.get_default_hub_id()
	pending_spawn_key = "default"
	defeated_enemies.clear()
	opened_chests.clear()
	inventory.clear()
	visited_rooms = {current_room_id: true}
	save_game()
	hp_changed.emit(current_hp, max_hp)
	inventory_changed.emit(inventory.duplicate())


func has_save_file() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func save_game() -> void:
	var payload: Dictionary = {
		"version": 1,
		"max_hp": max_hp,
		"current_hp": current_hp,
		"current_room_id": current_room_id,
		"defeated_enemies": defeated_enemies,
		"opened_chests": opened_chests,
		"inventory": inventory,
		"visited_rooms": visited_rooms,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(payload, "  "))
		file.close()


func load_game() -> bool:
	if not has_save_file():
		return false
	var text: String = FileAccess.get_file_as_string(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed as Dictionary
	max_hp = maxi(60, int(data.get("max_hp", 120)))
	current_hp = clampi(int(data.get("current_hp", max_hp)), 1, max_hp)
	var saved_room: String = str(data.get("current_room_id", DataLoader.get_default_hub_id()))
	if DataLoader.get_room(saved_room).is_empty():
		saved_room = DataLoader.get_default_hub_id()
	current_room_id = saved_room
	pending_spawn_key = "default"
	defeated_enemies = (data.get("defeated_enemies", {}) as Dictionary).duplicate()
	opened_chests = (data.get("opened_chests", {}) as Dictionary).duplicate()
	inventory = (data.get("inventory", {}) as Dictionary).duplicate()
	visited_rooms = (data.get("visited_rooms", {current_room_id: true}) as Dictionary).duplicate()
	hp_changed.emit(current_hp, max_hp)
	inventory_changed.emit(inventory.duplicate())
	return true


func set_player_hp(new_hp: int) -> void:
	current_hp = clampi(new_hp, 0, max_hp)
	hp_changed.emit(current_hp, max_hp)


func damage_player(amount: int) -> int:
	if amount <= 0:
		return current_hp
	current_hp = maxi(0, current_hp - amount)
	hp_changed.emit(current_hp, max_hp)
	hurt_vignette_requested.emit(0.75)
	return current_hp


func mark_enemy_defeated(enemy_id: String) -> void:
	if enemy_id.is_empty():
		return
	defeated_enemies[enemy_id] = true


func is_enemy_defeated(enemy_id: String) -> bool:
	return bool(defeated_enemies.get(enemy_id, false))


func mark_chest_opened(chest_id: String) -> void:
	if chest_id.is_empty():
		return
	opened_chests[chest_id] = true
	save_game()


func is_chest_opened(chest_id: String) -> bool:
	return bool(opened_chests.get(chest_id, false))


func add_item(item_id: String, count: int = 1) -> void:
	if item_id.is_empty() or count <= 0:
		return
	inventory[item_id] = int(inventory.get(item_id, 0)) + count
	inventory_changed.emit(inventory.duplicate())
	var item_def: Dictionary = DataLoader.get_item(item_id)
	var item_name: String = str(item_def.get("name", item_id))
	toast_requested.emit("拾得「%s」×%d" % [item_name, count])
	save_game()


func get_total_item_count() -> int:
	var total: int = 0
	for k in inventory.keys():
		total += int(inventory[k])
	return total


func rest_at_shrine() -> void:
	current_hp = max_hp
	defeated_enemies.clear()
	save_game()
	hp_changed.emit(current_hp, max_hp)
	shrine_rested.emit()
	toast_requested.emit("引魂灯暖 · 气血回满 · 妖邪已重置 · 已存盘")


func handle_player_death() -> void:
	current_hp = max_hp
	defeated_enemies.clear()
	current_room_id = DataLoader.get_default_hub_id()
	pending_spawn_key = "default"
	save_game()
	hp_changed.emit(current_hp, max_hp)
	toast_requested.emit("重伤归返栖云观 · 气血已复")


func request_input_reset(reason: String) -> void:
	input_reset_requested.emit(reason)


func trigger_screen_shake(strength: float, direction: Vector2 = Vector2.RIGHT) -> void:
	screen_shake_requested.emit(strength, direction)


func trigger_hitstop(duration_ms: int) -> void:
	if duration_ms <= 0:
		return
	_hitstop_token += 1
	var my_token: int = _hitstop_token
	_is_hitstop_active = true
	Engine.time_scale = 0.04
	var timer: SceneTreeTimer = get_tree().create_timer(float(duration_ms) / 1000.0, true, false, true)
	timer.timeout.connect(func() -> void:
		if _hitstop_token == my_token:
			Engine.time_scale = 1.0
			_is_hitstop_active = false
	)


func cancel_hitstop() -> void:
	_hitstop_token += 1
	Engine.time_scale = 1.0
	_is_hitstop_active = false
