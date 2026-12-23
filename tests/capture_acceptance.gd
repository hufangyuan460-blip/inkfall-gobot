extends SceneTree
## 《墨劫》V9.3 自动截图验收脚本 —— 按 Godogen `engine-guide/godot-gdscript.md` 的 Capture 配方：
##   1) godot --headless --path . --import
##   2) godot --path . --rendering-method gl_compatibility \
##        --write-movie artifacts/screenshots/_v9_3-acceptance/frame.png --fixed-fps 30 \
##        --script res://tests/capture_acceptance.gd
## 说明：engine-guide 指出 --write-movie 与 --headless 同用会中止（Parameter "t" is null），
## 因此本机 Windows + Godot 4.8 采用同配方等价 fallback：gl_compatibility 真实窗口 + --write-movie --fixed-fps 30，
## 由脚本驱动输入（不读键盘），在 active 帧自动抓取关键画面并保存 artifacts/screenshots/v9_3-acceptance.png。
## Movie Maker 同时把逐帧帧序列写入 artifacts/screenshots/_v9_3-acceptance/（_ 前缀已在 .gitignore，不提交）。

const OUT_REL: String = "res://artifacts/screenshots/"
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _restore_or_clean() -> void:
	pass


func _run() -> void:
	await process_frame
	var dl: Node = root.get_node("DataLoader")
	var gs: Node = root.get_node("GameState")
	var inv: Node = root.get_node("InventorySystem")
	var st: Node = root.get_node("StoryToast")
	var ics: Node = root.get_node("InputConfigSystem")
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")
	Engine.time_scale = 1.0
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_current_room", "ch1_01")
	gs.set("pending_spawn_key", "default")
	var room_scene: PackedScene = load("res://scenes/stages/StageScene.tscn") as PackedScene
	var room: Node = room_scene.instantiate()
	root.add_child(room)
	await _frames(5)
	gs.call("cancel_hitstop")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	await _frames(2)
	# 脚本驱动输入：装备长剑并出招（第一个渲染帧前完成机位/角色定位）
	var created: Array = inv.call("add_item", "wpn_v9_crimson_sword", 1, true) as Array
	if not created.is_empty():
		var uid: String = str(created[0])
		inv.call("set_instance_affixes", uid, [])
		inv.call("equip_instance", uid, "weapon", true)
		gs.call("recalculate_player_stats")
	var player: Node2D = room.get("player") as Node2D
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	player.global_position = Vector2(430.0, 230.0)
	player.velocity = Vector2.ZERO
	player.call("set_facing", 1)
	await _physics(3)
	var cfg: Dictionary = {
		"id": "v9_3_acceptance_dummy", "name": "试招墨影", "tier": "common", "archetype": "melee",
		"max_hp": 99999, "max_poise": 99999.0, "attack_damage": 1, "xp_reward": 10, "x": 472.0, "y": 230.0,
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = Vector2(472.0, 230.0)
	mob.set_physics_process(false)
	mob.set("current_hp", 99999)
	await _physics(2)
	gs.set("ink_intent", 100.0)
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	var guard: int = 0
	while str(player.call("get_attack_phase")) != "active" and guard < 40:
		await physics_frame
		guard += 1
	await _physics(2)
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	st.call("dismiss_all")
	await _frames(1)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var err: int = -1
	if img != null:
		err = int(img.save_png(ProjectSettings.globalize_path(OUT_REL + "v9_3-acceptance.png")))
		print("[ACCEPTANCE] v9_3-acceptance.png saved %dx%d err=%d (movie-writer recipe)" % [img.get_width(), img.get_height(), err])
	else:
		printerr("[ACCEPTANCE] null viewport image")
	print("=== CAPTURE_ACCEPTANCE DONE ===")
	quit(0)
