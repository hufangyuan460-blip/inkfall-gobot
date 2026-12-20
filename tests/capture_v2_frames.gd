extends SceneTree
## V2 立体大地图 + 水墨过渡 + 墨妖风格统一 4 张真机 1440×810 核验截图脚本

const OUT_DIR: String = "res://artifacts/screenshots"


func _initialize() -> void:
	call_deferred("_run_capture")


func _save_shot(filename: String) -> void:
	await process_frame
	await process_frame
	var img: Image = root.get_texture().get_image()
	if img == null:
		printerr("Failed to grab viewport image for ", filename)
		return
	var abs_dir: String = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var out_path: String = abs_dir.path_join(filename)
	img.save_png(out_path)
	print("[SHOT] ", out_path, " ", img.get_size())


func _run_capture() -> void:
	await process_frame
	var gs: Node = root.get_node("GameState")
	var sr: Node = root.get_node("SceneRouter")
	gs.call("start_new_journey")

	# 1. 栖云观主城（水墨调色融合主角 + 单引魂灯 + 右侧迷雾门石碑）
	gs.set("current_room_id", "camp_temple")
	gs.set("pending_spawn_key", "default")
	var camp: Node = (load("res://scenes/camp/CampScene.tscn") as PackedScene).instantiate()
	root.add_child(camp)
	var camp_player: Node2D = camp.get("player") as Node2D
	if camp_player != null:
		camp_player.global_position = Vector2(210.0, 230.0)
	for _i in range(8):
		await process_frame
	await _save_shot("v2-camp-mist-gate.png")

	# 2. 迷雾门水墨晕染过渡瞬间（非纯黑硬切）
	sr.call("set_ink_transition_progress", 0.38)
	for _i in range(4):
		await process_frame
	await _save_shot("v2-ink-transition.png")
	sr.call("set_ink_transition_progress", 0.0)
	camp.queue_free()
	await process_frame

	# 3. 1840px 立体大地图（4 层视差 + 青石/竹木三层高低平台 + 暖石灯 + 隐藏高台宝箱）
	gs.set("current_room_id", "mountain_steps")
	gs.set("pending_spawn_key", "from_left")
	var stage: Node = (load("res://scenes/stages/StageScene.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	await process_frame
	var st_player: Node2D = stage.get("player") as Node2D
	if st_player != null:
		# 把主角放在中后段二层高台（x=885, y=120 隐藏宝箱圣台旁），一览 4 层视差 + 多层竹木/石台 + PointLight2D 石灯 + 宝箱
		st_player.global_position = Vector2(886.0, 120.0)
		st_player.call("set_facing", 1)
		stage.call("_snap_camera_to_player")
	for _i in range(10):
		await process_frame
	await _save_shot("v2-large-map-platforms.png")

	# 4. 主角与改造后「墨瘴游魂 / 墨傀」在立体大地图石阶交战瞬间（水墨融合 + 墨雾尾迹 + 枯笔刀光 + 暴击溅墨）
	var mobs: Array[Node] = get_nodes_in_group("enemies")
	if st_player != null and not mobs.is_empty():
		var mob: Node2D = mobs[0] as Node2D
		mob.global_position = Vector2(564.0, 192.0)
		st_player.global_position = Vector2(520.0, 192.0)
		st_player.call("set_facing", 1)
		stage.call("_snap_camera_to_player")
		for _i in range(8):
			await process_frame
		# 让墨妖先保持墨傀原貌 1 帧展示深墨红眸，随后叠加挥砍弧光与溅墨（不完全纯白覆盖，便于直观评审墨妖改造造型！）
		st_player.call("_play_anim", "attack1", true)
		var p_sprite: AnimatedSprite2D = st_player.get_node("AnimatedSprite2D") as AnimatedSprite2D
		p_sprite.frame = 4
		var arc_script: GDScript = load("res://scripts/vfx/InkSlashArc.gd") as GDScript
		var arc: Node2D = arc_script.new() as Node2D
		arc.global_position = st_player.global_position + Vector2(14.0, -24.0)
		arc.call("setup", 1, "slash_cleave", true, true)
		stage.add_child(arc)
		var burst_script: GDScript = load("res://scripts/vfx/InkSplatterBurst.gd") as GDScript
		var burst: Node2D = burst_script.new() as Node2D
		burst.global_position = mob.global_position + Vector2(0.0, -24.0)
		burst.call("setup", 62, true, 1)
		stage.add_child(burst)
		# 墨妖后仰受击姿态 + 轻度闪白（0.25 便于同时看清墨妖黑雾红眸轮廓与受击反馈）
		mob.call("_play_anim", "hurt", true)
		var m_mat: ShaderMaterial = (mob.get_node("AnimatedSprite2D") as AnimatedSprite2D).material as ShaderMaterial
		if m_mat != null:
			m_mat.set_shader_parameter("flash_amount", 0.22)
	for _i in range(2):
		await process_frame
	await _save_shot("v2-ink-demon-combat.png")

	stage.queue_free()
	await process_frame
	await process_frame
	quit(0)
