extends RoomSceneBase
## 《墨劫》统一探索与战斗关卡场景（数据驱动加载 rooms.json 其余 9 张阴暮薄雾场景 + 测试怪 + 掉落）。


func _ready() -> void:
	if GameState.current_room_id.is_empty() or GameState.current_room_id == DataLoader.get_default_hub_id():
		GameState.current_room_id = "mountain_steps"
	super._ready()
