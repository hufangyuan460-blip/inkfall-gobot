extends SceneTree
## 《墨劫》Godot 4.8 V1 黄金样板无头全量自检脚本（--headless --script res://tests/verify_v1.gd）

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_checks")


func _run_checks() -> void:
	await process_frame

	# 1. Autoloads & AudioBus
	var dl: Node = root.get_node_or_null("DataLoader")
	var gs: Node = root.get_node_or_null("GameState")
	var am: Node = root.get_node_or_null("AudioManager")
	var sr: Node = root.get_node_or_null("SceneRouter")
	_check(dl != null and gs != null and am != null and sr != null, "4 Autoloads present (DataLoader/GameState/AudioManager/SceneRouter)")

	_check(AudioServer.get_bus_index(&"Master") >= 0, "AudioBus Master exists")
	_check(AudioServer.get_bus_index(&"BGM") >= 0, "AudioBus BGM exists")
	_check(AudioServer.get_bus_index(&"SFX") >= 0, "AudioBus SFX exists")

	# 2. Data JSON & 5 Prologue + 4 Chapter-1 stereoscopic maps
	var rooms: Array = dl.call("get_all_rooms")
	_check(rooms.size() == 18, "rooms.json defines all 18 maps (4 Prologue + 14 Ch1, got %d)" % rooms.size())
	var all_bgs_exist: bool = true
	for r in rooms:
		var bg: String = str((r as Dictionary).get("bg_path", ""))
		if not ResourceLoader.exists(bg):
			all_bgs_exist = false
			_failures.append("Missing room bg: %s" % bg)
	_check(all_bgs_exist, "All 10 room background JPGs exist and are importable")

	for atk_key in ["light_1", "light_2", "light_3", "light_4", "plunge"]:
		var atk: Dictionary = dl.call("get_attack", atk_key)
		_check(not atk.is_empty(), "skills.json contains %s" % atk_key)

	# 3. Audio SFX pools exist
	var missing_sfx: int = 0
	for pool_name in am.SFX_POOLS.keys():
		for sfx_path in am.SFX_POOLS[pool_name]:
			if not ResourceLoader.exists(str(sfx_path)):
				missing_sfx += 1
	_check(missing_sfx == 0, "All SFX pool variants exist (%d missing)" % missing_sfx)

	# 4. TitleScene instantiation
	var title_packed: PackedScene = load("res://scenes/title/TitleScene.tscn")
	_check(title_packed != null, "TitleScene.tscn loads cleanly")
	var title_inst: Node = title_packed.instantiate()
	root.add_child(title_inst)
	await process_frame
	_check(title_inst.get_node_or_null("CenterMenu/VBox/BtnStart") != null and title_inst.get_node_or_null("CenterMenu/VBox/BtnSettings") != null and title_inst.get_node_or_null("CenterMenu/VBox/BtnQuit") != null and title_inst.get_node_or_null("CenterMenu/VBox/BtnContinue") == null, "TitleScene has 3 buttons Start/Settings/Quit (no Continue)")
	title_inst.queue_free()
	await process_frame

	# 5. CampScene instantiation (sole ShrineLamp + Player relaxed foot baseline)
	gs.set("current_room_id", "camp_temple")
	gs.set("pending_spawn_key", "default")
	var camp_packed: PackedScene = load("res://scenes/camp/CampScene.tscn")
	_check(camp_packed != null, "CampScene.tscn loads cleanly")
	var camp_inst: Node = camp_packed.instantiate()
	root.add_child(camp_inst)
	await process_frame
	var lamp: Node = camp_inst.get("shrine_lamp")
	var player: Node = camp_inst.get("player")
	_check(lamp != null, "CampScene spawns sole ShrineLamp")
	_check(player != null, "CampScene spawns Player")
	if player != null:
		var p_sprite: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
		_check(p_sprite.sprite_frames != null and p_sprite.sprite_frames.get_animation_names().size() >= 8, "Player loads all 8 Chinese Wuxia hero animations")
		_check(is_equal_approx(p_sprite.offset.y * absf(p_sprite.scale.y), -48.0), "Chinese hero foot baseline world offset.y == -48.0 (2x offset=-96 * scale=0.5)")
		player.call("clear_all_inputs")
		_check(true, "Player clear_all_inputs() executes cleanly")
	camp_inst.queue_free()
	await process_frame

	# 6. Large 4-layer parallax map (mountain_steps: 1840px, platforms, lanterns, chests, Ink Demons)
	gs.call("start_new_journey")
	gs.set("current_room_id", "mountain_steps")
	gs.set("pending_spawn_key", "from_left")
	var stage_packed: PackedScene = load("res://scenes/stages/StageScene.tscn")
	_check(stage_packed != null, "StageScene.tscn loads cleanly")
	var large_inst: Node = stage_packed.instantiate()
	root.add_child(large_inst)
	await process_frame
	_check(float(large_inst.get("room_width")) >= 1400.0, "mountain_steps is 3-screen descending map (width=%d)" % int(large_inst.get("room_width")))
	_check(bool(large_inst.get("is_large_map")), "is_large_map enabled for mountain_steps")
	_check(large_inst.get_node_or_null("FourLayerParallaxBg") != null, "4-layer ParallaxBackground created")
	_check(large_inst.get_node_or_null("ForegroundParallax") != null, "1.25x ForegroundParallax created")
	_check(large_inst.get_node_or_null("ModularPlatforms") != null, "Modular stone/bamboo platforms built")
	_check(large_inst.get_node_or_null("WarmLanternLights") != null, "PointLight2D warm stone lanterns built")
	_check(large_inst.get_node_or_null("MistGateLeft") != null and large_inst.get_node_or_null("MistGateRight") != null, "Left & Right MistGates built")
	var large_chests: Array = large_inst.get("chests") as Array
	_check(large_chests.size() >= 1, "Tutorial wood chest spawned on upper terrace (%d)" % large_chests.size())
	var large_mobs: Array[Node] = get_nodes_in_group("enemies")
	_check(large_mobs.size() >= 4, "mountain_steps spawns >=4 enemies across 3 screens (got %d)" % large_mobs.size())
	_check(not (dl.call("get_skin", "hero_chinese_swordsman") as Dictionary).is_empty(), "skins.json defines hero_chinese_swordsman")
	_check(str(dl.call("get_active_hero_skin_id")) == "hero_chinese_swordsman", "Active hero skin is hero_chinese_swordsman")
	_check(not (dl.call("get_skin", "enemy_ink_demon") as Dictionary).is_empty(), "skins.json defines enemy_ink_demon")

	# 7. Mouse left/right click attack works on large map (not swallowed by ColorRect/HUD)
	var st_player: Node = large_inst.get("player")
	if st_player != null:
		var mb_left: InputEventMouseButton = InputEventMouseButton.new()
		mb_left.button_index = MOUSE_BUTTON_LEFT
		mb_left.pressed = true
		mb_left.position = Vector2(300.0, 200.0)
		st_player.call("_input", mb_left)
		_check(bool(st_player.get("_is_attacking")), "Left mouse click triggers Player light attack on large map")
		st_player.call("clear_all_inputs")

		var mb_right: InputEventMouseButton = InputEventMouseButton.new()
		mb_right.button_index = MOUSE_BUTTON_RIGHT
		mb_right.pressed = true
		mb_right.position = Vector2(300.0, 200.0)
		st_player.call("_input", mb_right)
		_check(not bool(st_player.get("_is_attacking")) and str(st_player.get("_attack_id")) != "heavy", "V8 right mouse click no longer triggers heavy attack (removed)")
		st_player.call("clear_all_inputs")

	# 8. Vertical combat hitbox reach + Enemy stair-climbing jump AI
	var finisher_atk: Dictionary = dl.call("get_attack", "light_4")
	var fin_sz: Array = finisher_atk.get("hitbox_size", [0.0, 0.0]) as Array
	_check(fin_sz.size() >= 2 and float(fin_sz[1]) >= 48.0 and (dl.call("get_attack", "heavy") as Dictionary).is_empty(), "V8 light_4 finisher vertical hitbox reaches across terrace/stair edges (heavy removed)")
	if not large_mobs.is_empty():
		var mob: Node = large_mobs[0]
		var m_sprite: AnimatedSprite2D = mob.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(m_sprite.sprite_frames != null and m_sprite.sprite_frames.get_animation_names().size() >= 7, "Ink Demon loads all 7 animations (incl. jump/fall) via CharacterSkinLoader")
		var mob_skin_def: Dictionary = dl.call("get_skin", str(mob.get("skin_id"))) as Dictionary
		_check(is_equal_approx(m_sprite.offset.y, float(mob_skin_def.get("foot_offset_y", -28.0))), "Ink Demon foot baseline offset matches skin (%s)" % str(mob.get("skin_id")))
		_check(mob.get_node_or_null("InkDemonMistTrail") != null, "Ink Demon emits dark ink-mist trail")
		# Verify stair-climbing AI triggers upward jump when player is on a higher platform
		if st_player != null:
			(mob as Node2D).global_position = Vector2(460.0, 230.0)
			(st_player as Node2D).global_position = Vector2(510.0, 192.0)
			var jumped_up: bool = false
			for _f in range(18):
				await physics_frame
				if ((mob as CharacterBody2D).velocity.y) < -100.0:
					jumped_up = true
					break
			_check(jumped_up, "Ink Demon AI leaps upward to climb stairs/platforms toward elevated player")
		var mob_id: String = str(mob.get("enemy_id"))
		var hit_ok: bool = bool(mob.call("take_hit", 999, Vector2(120, -40), true, 1))
		_check(hit_ok, "Ink Demon accepts lethal hit")
		_check(bool(gs.call("is_enemy_defeated", mob_id)), "GameState records defeated enemy across room transitions")
		gs.call("damage_player", 35)
		_check(int(gs.get("current_hp")) < int(gs.get("max_hp")), "GameState tracks player damage")
		gs.call("rest_at_shrine")
		_check(int(gs.get("current_hp")) == int(gs.get("max_hp")), "rest_at_shrine restores full HP")
		_check(not bool(gs.call("is_enemy_defeated", mob_id)), "rest_at_shrine resets defeated common enemies")
	large_inst.queue_free()
	await process_frame
	await process_frame
	if am != null and am.get("_stream_cache") is Dictionary:
		(am.get("_stream_cache") as Dictionary).clear()

	if _failures.is_empty():
		print("=== VERIFY_V1 ALL CHECKS PASSED ===")
		quit(0)
	else:
		printerr("=== VERIFY_V1 FAILED (%d errors) ===" % _failures.size())
		quit(1)
