extends SceneTree
## 截取第一章「外山·禁渡」全部 4 张立体地图 1440×810 真机画面用于视觉核验。

func _initialize() -> void:
	call_deferred("_run_capture")


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img != null:
		var abs_path: String = ProjectSettings.globalize_path("res://artifacts/screenshots/" + filename)
		img.save_png(abs_path)
		print("Saved screenshot: ", abs_path, " (", img.get_width(), "x", img.get_height(), ")")


func _run_capture() -> void:
	await process_frame
	var gs: Node = root.get_node("GameState")
	gs.call("start_new_journey")

	# 1. camp_temple（荒灯亭：残破山门 + 告示牌 + 引魂灯）
	gs.call("set_current_room", "camp_temple")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	var p0: Node2D = camp_inst.get("player") as Node2D
	p0.global_position = Vector2(126.0, 230.0)
	var boards: Array = camp_inst.get("notice_boards") as Array
	if not boards.is_empty():
		boards[0].call("set_player_near", true)
		boards[0].call("try_read")
	await _save_shot("ch1-01-camp-notice.png")
	camp_inst.queue_free()
	await process_frame

	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")

	# 2. mountain_steps（绝迹石阶：第 2 屏上下分叉，上台素木匣 + 下层执钥杂役）
	gs.call("set_current_room", "mountain_steps")
	gs.set("pending_spawn_key", "from_left")
	var s1: Node = stage_packed.instantiate()
	root.add_child(s1)
	await process_frame
	var p1: Node2D = s1.get("player") as Node2D
	p1.global_position = Vector2(616.0, 230.0)
	s1.call("_snap_camera_to_player")
	await _save_shot("ch1-02-mountain-steps.png")
	s1.queue_free()
	await process_frame

	# 3. bamboo_mist（禁渡竹林：精英「断碑执事」守关擂台）
	gs.call("set_current_room", "bamboo_mist")
	gs.set("pending_spawn_key", "from_left")
	var s2: Node = stage_packed.instantiate()
	root.add_child(s2)
	await process_frame
	var p2: Node2D = s2.get("player") as Node2D
	p2.global_position = Vector2(1290.0, 230.0)
	s2.call("_snap_camera_to_player")
	await _save_shot("ch1-03-bamboo-elite.png")
	s2.queue_free()
	await process_frame

	# 4. stone_bridge（断桥：二阶段 Boss「守桥人·墨蛟」+ 断崖白茫茫空墨雾 + Boss 血条）
	gs.call("set_current_room", "stone_bridge")
	gs.set("pending_spawn_key", "from_left")
	var s3: Node = stage_packed.instantiate()
	root.add_child(s3)
	await process_frame
	var p3: Node2D = s3.get("player") as Node2D
	p3.global_position = Vector2(215.0, 230.0)
	s3.call("_snap_camera_to_player")
	await _save_shot("ch1-04-bridge-boss-mojia.png")
	s3.queue_free()
	await process_frame

	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	quit(0)
