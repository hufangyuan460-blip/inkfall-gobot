extends SceneTree
## 《墨劫》V7.3 真机渲染截图脚本（非 headless，1440×810）：
## 输出 artifacts/screenshots/ 下 5 张：
## v7_3-settings-keybind-kbmouse.png / v7_3-settings-keybind-gamepad.png / v7_3-keybind-listening.png /
## v7_3-gamepad-hud-hints.png / v7_3-juice-hit.png
## 运行：Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture_v7_3.gd

const OUT_REL: String = "res://artifacts/screenshots/"

var dl: Node
var gs: Node
var st: Node
var ov: Node
var ics: Node
var am: Node
var ask: Node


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
	if ov != null:
		if ov.get("_exec_canvas") != null:
			(ov.get("_exec_canvas") as Node).set("active", false)
			(ov.get("_exec_canvas") as Node).set("visible", false)
		if ov.get("_seal_panel") != null:
			(ov.get("_seal_panel") as CanvasItem).visible = false
		ov.set("current_beat", 0)
		ov.set("burst_fired", false)


func _run() -> void:
	root.size = Vector2i(1440, 810)
	await _wait_frames(4)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	ov = root.get_node("InkExecutionOverlay")
	ics = root.get_node("InputConfigSystem")
	am = root.get_node("AudioManager")
	ask = root.get_node("ActiveSkillSystem")
	if FileAccess.file_exists("user://inkfall_input_bindings.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://inkfall_input_bindings.json"))
	ics.load_bindings()
	ics.reset_defaults()
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)

	await _shot_keybind_kbmouse()
	await _shot_keybind_gamepad()
	await _shot_listening()
	await _shot_gamepad_hud()
	await _shot_juice_hit()

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	gs.set("execution_active", false)
	if os_cleanup():
		pass
	print("[CAPTURE_V7_3] DONE")
	quit(0)


func os_cleanup() -> bool:
	if FileAccess.file_exists("user://inkfall_input_bindings.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://inkfall_input_bindings.json"))
	return true


# ---- 1. 标题设置 → 按键设置（键鼠列 17 项可见）----
func _shot_keybind_kbmouse() -> void:
	ics.simulate_device_input("kb_mouse")
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(6)
	title.call("open_settings")
	await _wait_frames(3)
	var tab_btn: Button = title.find_child("SettingsTab_keybind", true, false) as Button
	if tab_btn != null:
		tab_btn.emit_signal("pressed")
	await _wait_frames(6)
	var panel: Node = title.call("get_keybind_panel") as Node
	if panel != null:
		var first_btn: Button = panel.call("get_row_button", "move_left", "kb_mouse") as Button
		if first_btn != null:
			first_btn.grab_focus()
	await _wait_frames(4)
	await _save_shot("v7_3-settings-keybind-kbmouse.png")
	title.queue_free()
	await _wait_frames(4)


func _shot_keybind_gamepad() -> void:
	ics.simulate_device_input("gamepad")
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(6)
	title.call("open_settings")
	await _wait_frames(3)
	var tab_btn: Button = title.find_child("SettingsTab_keybind", true, false) as Button
	if tab_btn != null:
		tab_btn.emit_signal("pressed")
	await _wait_frames(6)
	var panel: Node = title.call("get_keybind_panel") as Node
	if panel != null:
		var gp_btn: Button = panel.call("get_row_button", "jump", "gamepad") as Button
		if gp_btn != null:
			gp_btn.grab_focus()
	await _wait_frames(4)
	await _save_shot("v7_3-settings-keybind-gamepad.png")
	title.queue_free()
	await _wait_frames(4)


# ---- 2. 监听态「请按新键…（Esc/B 取消）」----
func _shot_listening() -> void:
	ics.simulate_device_input("gamepad")
	var title: Node = (load("res://scenes/title/TitleScene.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _wait_frames(6)
	title.call("open_settings")
	await _wait_frames(3)
	var tab_btn: Button = title.find_child("SettingsTab_keybind", true, false) as Button
	if tab_btn != null:
		tab_btn.emit_signal("pressed")
	await _wait_frames(6)
	var panel: Node = title.call("get_keybind_panel") as Node
	if panel != null:
		panel.call("simulate_cell_click", "jump", "gamepad")
		await _wait_frames(4)
		var listening_btn: Button = panel.call("get_row_button", "jump", "gamepad") as Button
		if listening_btn != null:
			listening_btn.grab_focus()
	await _wait_frames(4)
	await _save_shot("v7_3-keybind-listening.png")
	ics.cancel_listen()
	await _wait_frames(2)
	title.queue_free()
	await _wait_frames(4)


# ---- 3. 手柄模式 HUD 底部提示 / 主动技角标 / 世界交互提示 ----
func _shot_gamepad_hud() -> void:
	_fresh("camp_temple")
	var camp: Node = await _open_room("camp_temple", "default", false)
	var player: Node2D = camp.get("player") as Node2D
	var npcs: Array = camp.get("npcs") as Array
	var smith: Node2D = null
	for n in npcs:
		if str((n as Node).get("npc_id")) == "npc_blacksmith":
			smith = n as Node2D
	if smith != null:
		smith.global_position = Vector2(148.0, 230.0)
	# 主角靠近铸匠（距引魂灯 > 42px，避免两条世界提示重叠），仅展示 [D-Up] 对话 · 失名铸匠
	player.global_position = Vector2(184.0, 230.0)
	player.call("set_facing", -1)
	player.call("clear_all_inputs")
	# 四主动墨技全解锁，展示手柄 LT/RT/L3/R3 角标
	ask.call("unlock_all_four_ink_arts")
	gs.call("refill_stamina")
	gs.set("gourd_charges", 2)
	gs.set("current_hp", gs.get("max_hp") as int)
	gs.set("seen_micro_hints", {"red_glint": true})
	# 正式输入事件路径切到手柄
	ics.simulate_device_input("kb_mouse")
	await _wait_frames(2)
	var jb: InputEventJoypadButton = InputEventJoypadButton.new()
	jb.device = 0
	jb.button_index = JOY_BUTTON_A
	jb.pressed = true
	ics.handle_input_event(jb)
	st.call("dismiss_all")
	await _wait_frames(16)
	st.call("dismiss_all")
	if smith != null:
		smith.call("set_player_near", true)
	await _wait_frames(4)
	await _save_shot("v7_3-gamepad-hud-hints.png")
	await _close_room(camp)


# ---- 4. 战斗重击/暴击命中瞬间（hit-jitter + 墨溅 + 震屏/微推镜）----
func _shot_juice_hit() -> void:
	_fresh("pro_02")
	gs.call("set_current_room", "pro_02")
	gs.set("pending_spawn_key", "from_left")
	var room: Node = await _open_room("pro_02", "from_left", false)
	var player: Node2D = room.get("player") as Node2D
	player.global_position = Vector2(960.0, 230.0)
	player.call("set_facing", 1)
	player.call("clear_all_inputs")
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	gs.call("refill_stamina")
	gs.set("stamina", 100.0)
	# 移走原生敌人（保留视线清晰）
	var idx: int = 0
	for m in get_nodes_in_group("enemies"):
		if m is Node2D:
			(m as Node).set_physics_process(false)
			(m as Node2D).global_position = Vector2(1240.0 + float(idx) * 44.0, 230.0)
			idx += 1
	# 受击试靶（精英重甲，血厚不死，确保命中瞬间在镜头内）
	var mob_scene: PackedScene = load("res://scenes/enemies/TestMob.tscn") as PackedScene
	var dummy: Node2D = mob_scene.instantiate() as Node2D
	dummy.call("configure", {"id": "v73_shot_target", "name": "墨甲守卫", "tier": "elite", "archetype": "duanbei_zhishi", "max_hp": 9000, "max_poise": 4000, "attack_damage": 5, "xp_reward": 1, "x": 1004.0, "y": 230.0}, 230.0)
	room.add_child(dummy)
	dummy.global_position = Vector2(1004.0, 230.0)
	dummy.set_physics_process(false)
	room.call("_snap_camera_to_player")
	await _wait_frames(5)
	room.call("_snap_camera_to_player")
	await _wait_frames(3)
	st.call("dismiss_all")
	gs.set("seen_micro_hints", {"red_glint": true})
	# 强制暴击重击（真实 Player._queue_attack → 命中 → hitstop/jitter/微推镜/墨溅/朱砂印）
	var stats_tmp: Dictionary = gs.get("computed_stats") as Dictionary
	stats_tmp["crit_chance"] = 9.0
	var hp_before: int = int(dummy.get("current_hp"))
	gs.call("cancel_hitstop")
	Engine.time_scale = 1.0
	player.call("_queue_attack", "heavy", 0)
	var hit_frames: int = 0
	for _i in range(46):
		await physics_frame
		hit_frames += 1
		if int(dummy.get("current_hp")) < hp_before:
			break
	# 命中瞬间：hitstop（time_scale≈0.04）冻结下立即截图（hit-jitter/墨溅/微推镜/震屏同帧可见）
	# 受击白闪保留 0.35 强度，既能看清敌人像素轮廓与微振偏移，又保留命中白闪质感
	var flash_mat: Variant = dummy.get("_flash_mat")
	if flash_mat is ShaderMaterial:
		(flash_mat as ShaderMaterial).set_shader_parameter("flash_amount", 0.35)
	await _save_shot("v7_3-juice-hit.png", 1)
	print("[SHOT] juice-hit frames=%d hp=%d->%d hitstop_ms=%d jitter=%s offset=%s zoom=%.4f trauma=%.2f" % [
		hit_frames, hp_before, int(dummy.get("current_hp")), int(gs.get("last_hitstop_duration_ms")),
		str(dummy.call("is_hit_jitter_active")), str(dummy.call("get_hit_jitter_offset")),
		float(room.get("camera_zoom_current")), float(room.get("camera_trauma")),
	])
	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	stats_tmp["crit_chance"] = 0.0
	await _wait_frames(3)
	await _close_room(room)
