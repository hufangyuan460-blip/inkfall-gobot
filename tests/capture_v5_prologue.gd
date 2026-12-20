extends SceneTree
## 《墨劫》序章「破雾·执灯」+ A+B 融合战斗内核实机视觉截图验证脚本（1440×810）
## 输出 4 张真实渲染帧：
## 1. v5-prologue-act1-fog-sword.png（第 1 幕黑雾孤灯 + 石中无名铁剑 + 烂木栅栏与旧陶罐 + 新 HUD）
## 2. v5-prologue-act3-secret-wall.png（第 3 幕破开裂纹暗室 + 宝箱/残简 + 4 主动墨技槽）
## 3. v5-prologue-act5-gatekeeper-exec.png（第 5 幕残破山门 + 焚门守卫 + 「一笔绝墨」全屏书法处决）
## 4. v5-prologue-title-reveal.png（序章终幕「《墨 劫》」巨型水墨标题亮相）

const OUT_DIR: String = "E:/项目/game/inkfall-godot/tests/screenshots"


func _initialize() -> void:
	call_deferred("_run")


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("[SHOT] null image for ", filename)
		return
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var full_path: String = OUT_DIR + "/" + filename
	var err: Error = img.save_png(full_path)
	print("[SHOT] saved %s (%dx%d, err=%d)" % [full_path, img.get_width(), img.get_height(), err])


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await process_frame
	await process_frame

	var gs: Node = root.get_node("GameState")
	var ask: Node = root.get_node("ActiveSkillSystem")
	var exec_ov: Node = root.get_node("InkExecutionOverlay")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")

	# 1. 第 1 幕：漆黑墨雾 + 腰间残灯 + 石中无名铁剑 [E] 拔剑
	gs.call("start_new_journey")
	gs.set("current_room_id", "prologue_act1")
	gs.set("pending_spawn_key", "default")
	var act1: Node = stage_packed.instantiate()
	root.add_child(act1)
	await process_frame
	await process_frame
	var p1: Node = act1.get("player")
	var sis: Node = act1.get("sword_in_stone")
	if p1 != null and sis != null:
		p1.global_position = Vector2(sis.global_position.x - 24.0, 230.0)
		sis.call("set_player_near", true)
	for _i in range(8):
		await process_frame
	await _save_shot("v5-prologue-act1-fog-sword.png")
	act1.queue_free()
	await process_frame

	# 2. 第 3 幕：破墙暗室 + 宝箱 + 残简 + 4 主动墨技槽
	gs.set("prologue_sword_drawn", true)
	ask.call("unlock_all_four_ink_arts")
	gs.call("add_ink_intent", 100.0)
	gs.call("add_xp", 120)
	gs.set("current_room_id", "prologue_act3")
	gs.set("pending_spawn_key", "from_left")
	var act3: Node = stage_packed.instantiate()
	root.add_child(act3)
	await process_frame
	await process_frame
	var p3: Node = act3.get("player")
	var walls: Array = act3.get("breakable_walls")
	if p3 != null and not walls.is_empty():
		p3.global_position = Vector2(walls[0].global_position.x - 28.0, 230.0)
		p3.call("set_facing", 1)
		walls[0].call("set_player_near", true)
	for _i in range(6):
		await process_frame
	await _save_shot("v5-prologue-act3-cracked-wall-hint.png")
	if p3 != null:
		p3.call("_queue_attack", "light", 1)
	await create_timer(0.85).timeout
	if p3 != null:
		p3.global_position = Vector2(468.0, 230.0)
		p3.call("set_facing", 1)
	await process_frame
	await _save_shot("v5-prologue-act3-secret-wall.png")
	act3.queue_free()
	await process_frame

	# 3. 第 5 幕：焚门守卫 + 「一笔绝墨」全屏宣纸黑墨书法处决
	gs.set("current_room_id", "prologue_act5")
	gs.set("pending_spawn_key", "from_left")
	var act5: Node = stage_packed.instantiate()
	root.add_child(act5)
	await process_frame
	await process_frame
	var p5: Node = act5.get("player")
	var boss: Node = act5.get("active_boss")
	if p5 != null and boss != null:
		boss.call("take_hit", 320, Vector2(30.0, 0.0), true, 1)
		p5.global_position = boss.global_position + Vector2(-34.0, 0.0)
		p5.call("set_facing", 1)
		exec_ov.call("play_execution_cinematic")
	for _i in range(10):
		await process_frame
	await _save_shot("v5-prologue-act5-gatekeeper-exec.png")

	# 4. 序章终幕：「《墨 劫》」巨型水墨标题亮相
	exec_ov.call("play_prologue_title_reveal", "")
	await create_timer(1.55).timeout
	await _save_shot("v5-prologue-title-reveal.png")

	Engine.time_scale = 1.0
	act5.queue_free()
	await process_frame
	quit(0)
