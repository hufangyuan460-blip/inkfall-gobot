extends SceneTree
## 《墨劫》V7.1 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/v7_1-*.png 共 11 张：
## camp-pixel-harmony / camp-blacksmith-prompt / title-settings-difficulty / pause-settings /
## parry-raise-hold-recover / execute-beat1-dash / execute-beat2-iaido / execute-beat3-slash-seal /
## execute-burst-loot / prologue-death-toast / enemies-pixel.

const OUT_REL: String = "res://artifacts/screenshots/"

var dl: Node
var gs: Node
var st: Node
var ov: Node
var player_scene: PackedScene
var mob_scene: PackedScene
var stage_scene: PackedScene
var camp_scene: PackedScene


func _initialize() -> void:
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _save_shot(filename: String, settle_frames: int = 2) -> void:
	for _i in range(settle_frames):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("[SHOT] null image for ", filename)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var abs_path: String = ProjectSettings.globalize_path(OUT_REL + filename)
	var err: Error = img.save_png(abs_path)
	print("[SHOT] saved %s (%dx%d, err=%d)" % [abs_path, img.get_width(), img.get_height(), err])


func _fresh(room_id: String) -> void:
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")


func _open_room(room_id: String, spawn_key: String = "default", reset_state: bool = true) -> Node:
	if reset_state:
		_fresh(room_id)
	else:
		gs.call("set_current_room", room_id)
		gs.set("pending_spawn_key", spawn_key)
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	root.add_child(inst)
	await _wait_frames(4)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	if st != null:
		st.call("dismiss_all")
	return inst


func _close_room(room: Node) -> void:
	if room != null and is_instance_valid(room):
		room.queue_free()
	await _wait_frames(3)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	_reset_overlay()


func _reset_overlay() -> void:
	if ov == null:
		return
	if ov.get("_exec_canvas") != null:
		var c: Node = ov.get("_exec_canvas") as Node
		c.set("active", false)
		c.set("visible", false)
	if ov.get("_seal_panel") != null:
		(ov.get("_seal_panel") as CanvasItem).visible = false
	if ov.get("_seal_label") != null:
		(ov.get("_seal_label") as CanvasItem).visible = false
	ov.set("current_beat", 0)
	ov.set("burst_fired", false)


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await _wait_frames(4)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	player_scene = load("res://scenes/player/Player.tscn") as PackedScene
	mob_scene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	stage_scene = load("res://scenes/stages/StageScene.tscn") as PackedScene
	camp_scene = load("res://scenes/camp/CampScene.tscn") as PackedScene
	await _wait_frames(2)

	await _shot_camp_harmony()
	await _shot_blacksmith_prompt()
	await _shot_title_settings()
	await _shot_pause_settings()
	await _shot_parry()
	for beat_name in ["beat1", "beat2", "beat3", "burst"]:
		await _shot_execute_beat(beat_name)
	await _shot_prologue_death_toast()
	await _shot_enemies_pixel()

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	var am: Node = root.get_node_or_null("AudioManager")
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()
	print("[CAPTURE_V7_1] DONE")
	quit(0)


func _shot_camp_harmony() -> void:
	var camp: Node = await _open_room("camp_temple")
	var player: Node2D = camp.get("player") as Node2D
	player.global_position = Vector2(314.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	st.call("dismiss_all")
	await _wait_frames(16)
	st.call("dismiss_all")
	await _wait_frames(2)
	await _save_shot("v7_1-camp-pixel-harmony.png")
	await _close_room(camp)


func _shot_blacksmith_prompt() -> void:
	var camp: Node = await _open_room("camp_temple")
	var player: Node2D = camp.get("player") as Node2D
	var npcs: Array = camp.get("npcs") as Array
	for n in npcs:
		if str((n as Node).get("npc_id")) == "npc_blacksmith":
			(n as Node2D).global_position = Vector2(64.0, 230.0)
	player.global_position = Vector2(102.0, 230.0)
	player.call("set_facing", -1)
	player.call("clear_all_inputs")
	# 挪开告示牌避免同时出现两条提示
	var notices: Array = camp.get("notice_boards") as Array
	for nb in notices:
		(nb as Node2D).global_position = Vector2(438.0, 230.0)
	st.call("dismiss_all")
	await _wait_frames(14)
	st.call("dismiss_all")
	await _wait_frames(2)
	await _save_shot("v7_1-camp-blacksmith-prompt.png")
	await _close_room(camp)


func _shot_title_settings() -> void:
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(5)
	title.call("open_settings")
	await _wait_frames(5)
	await _save_shot("v7_1-title-settings-difficulty.png")
	title.queue_free()
	await _wait_frames(3)


func _shot_pause_settings() -> void:
	var camp: Node = await _open_room("camp_temple")
	var hud: Node = camp.get("hud") as Node
	await _wait_frames(6)
	hud.call("toggle_pause")
	await _wait_frames(6)
	await _save_shot("v7_1-pause-settings.png")
	hud.call("toggle_pause")
	await _wait_frames(3)
	await _close_room(camp)


func _shot_parry() -> void:
	var room: Node = await _open_room("pro_02", "from_left")
	var player: Node = room.get("player") as Node
	player.global_position = Vector2(960.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	# 将宿主敌人编为一列入镜，暂停 AI 避免打断摆拍
	var mobs: Array = get_nodes_in_group("enemies")
	var red: Node2D = null
	var idx: int = 0
	for m in mobs:
		if m is Node2D:
			(m as Node).set_physics_process(false)
			if idx == 0:
				red = m as Node2D
				red.global_position = Vector2(1004.0, 230.0)
				red.call("_set_facing", -1)
			else:
				(m as Node2D).global_position = Vector2(1170.0 + float(idx) * 46.0, 230.0)
			idx += 1
	room.call("_snap_camera_to_player")
	await _wait_frames(4)
	room.call("_snap_camera_to_player")
	await _wait_frames(2)
	gs.call("refill_stamina")
	gs.set("stamina", 100.0)
	gs.set("ink_intent", 35.0)
	player.set("combat_enabled", true)
	player.call("start_parry")
	var atk: Node = red if red != null else player
	player.call("take_hit", 20, atk.global_position.x, atk, true)
	# 完美弹反瞬间：冷白闪 + 十字金属火花 + 墨环 + 架势（顿帧期间截取）
	await _save_shot("v7_1-parry-raise-hold-recover.png", 1)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	await _wait_frames(2)
	await _close_room(room)


func _setup_exec_room() -> Array:
	_fresh("ch1_01")
	var room: Node = await _open_room("ch1_01", "from_left", false)
	var player: Node2D = room.get("player") as Node2D
	# 隐藏宿主杂兵，避免干扰演出镜头
	for e in get_nodes_in_group("enemies"):
		if e is Node2D:
			(e as Node).set_physics_process(false)
			(e as Node2D).visible = false
			(e as Node2D).global_position = Vector2(-4000.0, 230.0)
	player.global_position = Vector2(760.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	player.set("combat_enabled", true)
	player.set("controls_enabled", true)
	var cfg: Dictionary = {
		"id": "shot_exec_dummy", "name": "断碑执事影", "tier": "common", "enemy_archetype": "red_blade_soldier",
		"skin_id": "enemy_red_blade_soldier", "max_hp": 500, "max_poise": 40, "attack_damage": 8,
		"xp_reward": 20, "x": 820, "y": 230, "drop_item_id": "ink_jade_shard",
		"guaranteed_drops": ["key_iron"],
	}
	var dummy: Node2D = mob_scene.instantiate() as Node2D
	dummy.call("configure", cfg, 230.0)
	room.add_child(dummy)
	(room.get("_enemy_cfg_by_id") as Dictionary)["shot_exec_dummy"] = cfg
	(room.get("_enemy_nodes_by_id") as Dictionary)["shot_exec_dummy"] = dummy
	dummy.connect("defeated", Callable(room, "_on_enemy_defeated"))
	dummy.set_physics_process(false)
	# 镜头直接对齐主角，避免平滑移动导致截不到人/人贴边
	room.call("_snap_camera_to_player")
	await _wait_frames(3)
	room.call("_snap_camera_to_player")
	await _wait_frames(1)
	dummy.call("take_poise_damage", 999.0)
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	_reset_overlay()
	st.call("dismiss_all")
	await _wait_frames(2)
	return [room, player, dummy]


func _shot_execute_beat(beat_name: String) -> void:
	var arr: Array = await _setup_exec_room()
	var room: Node = arr[0] as Node
	var player: Node = arr[1] as Node
	var ok: bool = bool(player.call("try_execute_nearby"))
	if not ok:
		printerr("[CAPTURE] execute failed for ", beat_name)
		await _close_room(room)
		return
	if beat_name == "beat1":
		var guard: int = 0
		while int(player.get("execution_afterimages_spawned")) < 3 and int(player.get("execution_beat")) == 1 and guard < 30:
			await process_frame
			guard += 1
		await _save_shot("v7_1-execute-beat1-dash.png", 0)
	elif beat_name == "beat2":
		var guard2: int = 0
		while int(player.get("execution_beat")) < 2 and guard2 < 60:
			await process_frame
			guard2 += 1
		await _wait_frames(1)
		await _save_shot("v7_1-execute-beat2-iaido.png", 0)
	elif beat_name == "beat3":
		var seal: Control = ov.get("_seal_panel") as Control
		var guard3: int = 0
		while (seal == null or not seal.visible) and guard3 < 120:
			await process_frame
			guard3 += 1
		# 等盖章下压到接近落定，横斩与印章同框
		while seal != null and seal.visible and seal.scale.x > 1.18 and guard3 < 160:
			await process_frame
			guard3 += 1
		await _save_shot("v7_1-execute-beat3-slash-seal.png", 0)
	else:
		var guard4: int = 0
		while not bool(player.get("execution_burst_fired")) and guard4 < 160:
			await process_frame
			guard4 += 1
		await _wait_frames(3)
		await _save_shot("v7_1-execute-burst-loot.png", 0)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	_reset_overlay()
	await _close_room(room)


func _shot_prologue_death_toast() -> void:
	var room: Node = await _open_room("pro_03", "from_left")
	var player: Node = room.get("player") as Node
	st.call("dismiss_all")
	await _wait_frames(4)
	# 模拟真实序章死亡结算：仍回 pro_03（灯灭 + 重生态）
	gs.call("handle_player_death")
	player.set("_is_dead", true)
	player.set("controls_enabled", false)
	player.call("_play_anim", "death", true)
	await _wait_frames(4)
	await _save_shot("v7_1-prologue-death-toast.png", 2)
	await _close_room(room)


func _shot_enemies_pixel() -> void:
	var room: Node = await _open_room("ch1_02", "from_left")
	var player: Node2D = room.get("player") as Node2D
	var mobs: Array = get_nodes_in_group("enemies")
	var placements: Array = [610.0, 672.0, 832.0, 900.0, 966.0]
	var idx: int = 0
	for m in mobs:
		if m is Node2D:
			var n2d: Node2D = m as Node2D
			n2d.set_physics_process(false)
			var px: float = placements[idx] if idx < placements.size() else (600.0 + float(idx) * 60.0)
			var py: float = 206.0 if str(n2d.get("_behavior")) == "wraith" else 230.0
			n2d.global_position = Vector2(px, py)
			if n2d.has_method("_set_facing"):
				n2d.call("_set_facing", 1 if idx % 2 == 0 else -1)
			idx += 1
	player.global_position = Vector2(782.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	room.call("_snap_camera_to_player")
	room.set("ground_y", 230.0)
	await _wait_frames(10)
	room.call("_snap_camera_to_player")
	st.call("dismiss_all")
	await _wait_frames(2)
	await _save_shot("v7_1-enemies-pixel.png")
	await _close_room(room)
