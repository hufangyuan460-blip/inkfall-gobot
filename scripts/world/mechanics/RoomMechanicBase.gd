extends Node2D
class_name RoomMechanicBase
## 《墨劫》T-040 阶段 2 数据驱动房间环境机关基类（纯 JSON 配置，零房间 ID 硬编码）。

signal mechanic_triggered(mechanic_id: String, mechanic_type: String)

var mechanic_id: String = ""
var mechanic_type: String = ""
var room_id: String = ""
var world_id: String = ""
var config: Dictionary = {}

var _player_near: bool = false


func configure(cfg: Dictionary, p_room_id: String) -> void:
	config = cfg.duplicate(true)
	mechanic_id = str(cfg.get("id", "mechanic"))
	mechanic_type = str(cfg.get("type", "unknown"))
	room_id = p_room_id
	world_id = GameState.make_world_id("mechanic", mechanic_id, room_id)
	position = Vector2(float(cfg.get("x", 0.0)), float(cfg.get("y", 230.0)))


func get_interact_radius() -> float:
	return 46.0


func set_player_near(near: bool) -> void:
	_player_near = near


func is_player_near() -> bool:
	return _player_near


func try_interact() -> bool:
	return false


func reset_for_boss_retry() -> void:
	pass


func get_mechanic_state() -> Dictionary:
	return {
		"id": mechanic_id,
		"type": mechanic_type,
		"room_id": room_id,
		"world_id": world_id,
	}
