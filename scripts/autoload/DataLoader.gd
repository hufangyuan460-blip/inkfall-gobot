extends Node
## 《墨劫》统一 JSON 数据加载器（rooms / items / skills / story）。

var _rooms_by_id: Dictionary = {}
var _room_order: Array[String] = []
var _default_hub_id: String = "camp_temple"
var _items_by_id: Dictionary = {}
var _attacks_by_id: Dictionary = {}
var _skins_by_id: Dictionary = {}
var _active_hero_skin_id: String = "hero_default"
var _story: Dictionary = {}


func _ready() -> void:
	reload_all()


func reload_all() -> void:
	_load_rooms()
	_load_items()
	_load_skills()
	_load_skins()
	_load_story()


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataLoader: missing JSON file: %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataLoader: invalid JSON root dictionary in %s" % path)
		return {}
	return parsed as Dictionary


func _load_rooms() -> void:
	_rooms_by_id.clear()
	_room_order.clear()
	var doc: Dictionary = _read_json("res://data/rooms.json")
	_default_hub_id = str(doc.get("default_hub_id", "camp_temple"))
	var rooms: Array = doc.get("rooms", [])
	for entry in rooms:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var room: Dictionary = entry as Dictionary
		var rid: String = str(room.get("id", ""))
		if rid.is_empty():
			continue
		_rooms_by_id[rid] = room
		_room_order.append(rid)


func _load_items() -> void:
	_items_by_id.clear()
	var doc: Dictionary = _read_json("res://data/items.json")
	var items: Array = doc.get("items", [])
	for entry in items:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var item: Dictionary = entry as Dictionary
		var iid: String = str(item.get("id", ""))
		if not iid.is_empty():
			_items_by_id[iid] = item


func _load_skills() -> void:
	_attacks_by_id.clear()
	var doc: Dictionary = _read_json("res://data/skills.json")
	var attacks: Variant = doc.get("attacks", {})
	if typeof(attacks) == TYPE_DICTIONARY:
		_attacks_by_id = (attacks as Dictionary).duplicate(true)


func _load_skins() -> void:
	_skins_by_id.clear()
	var doc: Dictionary = _read_json("res://data/skins.json")
	_active_hero_skin_id = str(doc.get("active_hero_skin", "hero_default"))
	var skins: Variant = doc.get("skins", {})
	if typeof(skins) == TYPE_DICTIONARY:
		_skins_by_id = (skins as Dictionary).duplicate(true)


func _load_story() -> void:
	_story = _read_json("res://data/story.json")


func get_default_hub_id() -> String:
	return _default_hub_id


func get_room(room_id: String) -> Dictionary:
	if _rooms_by_id.has(room_id):
		return _rooms_by_id[room_id] as Dictionary
	return {}


func get_all_rooms() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for rid in _room_order:
		out.append(_rooms_by_id[rid] as Dictionary)
	return out


func get_room_count() -> int:
	return _room_order.size()


func get_item(item_id: String) -> Dictionary:
	if _items_by_id.has(item_id):
		return _items_by_id[item_id] as Dictionary
	return {}


func get_attack(attack_id: String) -> Dictionary:
	if _attacks_by_id.has(attack_id):
		return _attacks_by_id[attack_id] as Dictionary
	return {}


func get_skin(skin_id: String) -> Dictionary:
	if _skins_by_id.has(skin_id):
		return _skins_by_id[skin_id] as Dictionary
	return {}


func get_active_hero_skin_id() -> String:
	return _active_hero_skin_id


func get_story() -> Dictionary:
	return _story
