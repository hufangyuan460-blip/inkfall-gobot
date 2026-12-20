extends SceneTree
## 真机窗口截图验收脚本（渲染 Title / Camp 单引魂灯 / Stage 水墨挥砍命中 3 张实机画面供目视审查）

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
	gs.call("start_new_journey")

	# 1. Title Scene
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	for _i in range(6):
		await process_frame
	await _save_shot("v1-title.png")
	title.queue_free()
	await process_frame

	# 2. Camp Scene (single glowing Shrine Lamp + hero standing near lamp with [E] hint)
	gs.set("current_room_id", "camp_temple")
	gs.set("pending_spawn_key", "default")
	var camp: Node = (load("res://scenes/camp/CampScene.tscn") as PackedScene).instantiate()
	root.add_child(camp)
	var camp_player: Node2D = camp.get("player") as Node2D
	if camp_player != null:
		camp_player.global_position = Vector2(208.0, 230.0)
	for _i in range(8):
		await process_frame
	await _save_shot("v1-camp-shrine.png")
	camp.queue_free()
	await process_frame

	# 3. Stage Scene (stone_bridge + player mid ink-slash + white-flash enemy + ink splatter burst)
	gs.set("current_room_id", "stone_bridge")
	gs.set("pending_spawn_key", "from_left")
	var stage: Node = (load("res://scenes/stages/StageScene.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	await process_frame
	var st_player: Node2D = stage.get("player") as Node2D
	var mobs: Array[Node] = get_nodes_in_group("enemies")
	if st_player != null and not mobs.is_empty():
		var mob: Node2D = mobs[0] as Node2D
		mob.global_position = Vector2(268.0, 230.0)
		st_player.global_position = Vector2(226.0, 230.0)
		st_player.call("set_facing", 1)
		st_player.call("_play_anim", "attack1", true)
		var p_sprite: AnimatedSprite2D = st_player.get_node("AnimatedSprite2D") as AnimatedSprite2D
		p_sprite.frame = 4
		var arc_script: GDScript = load("res://scripts/vfx/InkSlashArc.gd") as GDScript
		var arc: Node2D = arc_script.new() as Node2D
		arc.global_position = st_player.global_position + Vector2(14.0, -24.0)
		arc.call("setup", 1, "slash_cleave", true, true)
		stage.add_child(arc)
		mob.call("take_hit", 44, Vector2(95.0, -25.0), true, 1)
		var burst_script: GDScript = load("res://scripts/vfx/InkSplatterBurst.gd") as GDScript
		var burst: Node2D = burst_script.new() as Node2D
		burst.global_position = mob.global_position + Vector2(0.0, -24.0)
		burst.call("setup", 44, true, 1)
		stage.add_child(burst)
	for _i in range(2):
		await process_frame
	await _save_shot("v1-stage-combat.png")
	stage.queue_free()
	await process_frame
	await process_frame

	quit(0)
