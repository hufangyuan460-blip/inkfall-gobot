extends SceneTree
## Run with an isolated inkfall-review APPDATA, as in the T-043 gates.

var passed := 0
var failed := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, note: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", note)
	else:
		failed += 1
		push_error("[FAIL] " + note)

func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		push_error("Use a separate inkfall-review user data directory")
		quit(1)
		return
	var gs := root.get_node("GameState")
	var st := root.get_node("StoryToast")
	gs.start_new_journey()
	gs.set_current_room("pro_03")
	gs.handle_player_death()
	check(gs.current_room_id == "pro_03", "守卫存活时保留序章检查点")
	gs.set_current_room("pro_04")
	gs.light_current_lamp(false)
	gs.prologue_cleared = true
	gs.save_game()
	check(gs.load_game() and gs.current_room_id == "camp_temple", "通关转场中途读档回荒灯亭")
	gs.set_current_room("ch1_01")
	gs.handle_player_death()
	check(gs.current_room_id == "camp_temple" and gs.pending_restore_pos == Vector2(188,230), "尚未点灯走营地默认入口")
	gs.light_current_lamp()
	gs.set_current_room("ch1_02")
	gs.handle_player_death()
	check(gs.current_room_id == "camp_temple" and gs.pending_restore_pos == Vector2(252,230), "荒灯亭点灯后按灯座定位")
	gs.set_current_room("ch1_02")
	gs.light_current_lamp()
	check(gs.load_game() and gs.shrine_checkpoint_room_id == "ch1_02", "跨存读保留前哨灯台")
	gs.set_current_room("ch1_04")
	gs.auto_save_pre_boss("ch1_04", Vector2(84,230))
	gs.set_boss_fight_active(true)
	gs.handle_player_death()
	check(gs.current_room_id == "ch1_02" and gs.pending_restore_pos == Vector2(1460,230), "战前记录不替换亲手点过的灯")
	check(gs.load_game() and gs.pending_restore_pos == Vector2(1460,230), "复活写入灯位，读档不使用死亡坐标")
	gs.set_current_room("ch1_04")
	gs.light_current_lamp()
	gs.set_current_room("ch1_03")
	gs.handle_player_death()
	check(gs.current_room_id == "ch1_04" and gs.pending_restore_pos == Vector2(66,230), "新灯覆盖旧灯")
	gs.start_new_journey()
	check(not gs.shrine_checkpoint_lit and not gs.is_prologue_boss_defeated(), "新档不继承通关或已点灯状态")
	var banner: Control = st.get("_epitaph_panel")
	for line in ["阵破了，掌旗的人却没能回来。", "旧约早已看不清了。".repeat(6), "雨停了。"]:
		st.show_epitaph("破阵战锤", line, "扫尘")
		await process_frame
		await process_frame
		var box := banner.get_global_rect()
		check(box.size.x <= 226 and box.end.y < 140 and absf(box.get_center().x - 240.0) <= 1.0, "精通横幅居中、受限且不截字 %s" % box)
		check(st.get_last_shown_text().contains(line), "保留完整遗言")
	st.dismiss_all()
	gs.prologue_cleared = true
	gs.set_current_room("ch1_01")
	var room: Node = load("res://scenes/stages/StageScene.tscn").instantiate()
	root.add_child(room)
	for i in 8:
		await process_frame
	var door := room.find_child("Portal_ch1_01_to_bell_corridor", true, false)
	check(door != null and door.get("_bell_passage") != null and door.is_unlocked()
			and door.target_room == "ch1_05_broken_bell_corridor", "残廊门渲染与目的地")
	var hud: Node = room.get("hud")
	var left: Rect2 = hud.get_status_dock_rect()
	var mini: Rect2 = hud.get_minimap().get_minimap_rect()
	var strip: Rect2 = hud.get_resource_strip_rect()
	check(left == Rect2(4, 4, 102, 36.75), "左上状态面板缩小四分之一")
	check(mini == Rect2(398, 4, 78, 40.5) and strip == Rect2(398, 46.5, 78, 25.5), "右上地图和资源栏等宽，间隔 2px")
	for field in ["_level_label", "_room_label", "_hp_label", "_lore_label", "_loot_label", "_mute_label", "_difficulty_label"]:
		var label: Label = hud.get(field)
		var bounds := left if field in ["_level_label", "_room_label", "_hp_label"] else strip
		check(is_equal_approx(label.get_global_transform().get_scale().x, 0.54) and bounds.encloses(label.get_global_rect()), "缩小后仍在边框内 " + field)
	check(hud.get("_room_label").label_settings.font_size == 12, "保留原有中文字形")
	gs.set_ink_corruption_level(3, false)
	var badge: Label = hud.get_corruption_badge()
	check(badge.visible and is_equal_approx(badge.scale.x, 0.54) and badge.global_position.y == left.end.y + 2, "蚀度角标随面板同步收紧")
	var inv := root.get_node("InventorySystem")
	var player: Node = room.get("player")
	var uid: String = inv.add_item("wpn_v9_breaker_hammer", 1, true)[0]
	inv.equip_instance(uid, "weapon", true)
	await process_frame
	var back: Sprite2D = player.get_back_weapon_sprite()
	var hand: Sprite2D = player.get_hand_weapon_sprite()
	check(back.is_visible_in_tree() and back.texture.resource_path.contains("breaker_hammer"), "正确背负破阵战锤")
	player.call("_queue_attack", "light", 1)
	var seen := false
	var consistent := true
	for frame in 55:
		await physics_frame
		if player.get_attack_phase() == "active":
			seen = true
			consistent = consistent and hand.is_visible_in_tree() and back.texture == hand.texture and hand.material == back.material and hand.scale == back.scale and not player.get("weapon_quality_fx").is_visible_in_tree()
	check(seen and consistent, "挥击与背负使用相同材质、纹理、尺寸，攻击无额外提亮")
	room.queue_free()
	for i in 4:
		await process_frame
	print("PASS total ", passed, " failures ", failed)
	quit(1 if failed else 0)
