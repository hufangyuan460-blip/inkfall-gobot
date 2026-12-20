extends RoomSceneBase
## 《墨劫》唯一破庙主城场景（栖云观）：单一点亮引魂灯 + 休整/启程菜单 + 右侧出城连入 10 景。


func _ready() -> void:
	if GameState.current_room_id.is_empty():
		GameState.current_room_id = DataLoader.get_default_hub_id()
	super._ready()
