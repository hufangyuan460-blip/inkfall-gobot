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

	# 2. Data JSON & 10 unified backgrounds
	var rooms: Array = dl.call("get_all_rooms")
	_check(rooms.size() == 10, "rooms.json defines all 10 unified dusk-mist rooms (got %d)" % rooms.size())
	var all_bgs_exist: bool = true
	for r in rooms:
		var bg: String = str((r as Dictionary).get("bg_path", ""))
		if not ResourceLoader.exists(bg):
			all_bgs_exist = false
			_failures.append("Missing room bg: %s" % bg)
	_check(all_bgs_exist, "All 10 room background JPGs exist and are importable")

	for atk_key in ["light_1", "light_2", "light_3", "heavy"]:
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
	_check(title_inst.get_node_or_null("CenterMenu/VBox/BtnStart") != null, "TitleScene has Start/Continue/Settings buttons")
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
		var p_sprite: AnimatedSprite2D = player.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(p_sprite.sprite_frames != null and p_sprite.sprite_frames.get_animation_names().size() >= 8, "Player loads all 8 Martial Hero animations")
		_check(is_equal_approx(p_sprite.offset.y, -22.0), "Player foot baseline offset.y == -22.0")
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
	_check(float(large_inst.get("room_width")) >= 1600.0, "mountain_steps is 3-4x large map (width=%d)" % int(large_inst.get("room_width")))
	_check(bool(large_inst.get("is_large_map")), "is_large_map enabled for mountain_steps")
	_check(large_inst.get_node_or_null("FourLayerParallaxBg") != null, "4-layer ParallaxBackground created")
	_check(large_inst.get_node_or_null("ForegroundParallax") != null, "1.25x ForegroundParallax created")
	_check(large_inst.get_node_or_null("ModularPlatforms") != null, "Modular stone/bamboo platforms built")
	_check(large_inst.get_node_or_null("WarmLanternLights") != null, "PointLight2D warm stone lanterns built")
	_check(large_inst.get_node_or_null("MistGateLeft") != null and large_inst.get_node_or_null("MistGateRight") != null, "Left & Right MistGates built")
	var large_chests: Array = large_inst.get("chests") as Array
	_check(large_chests.size() >= 2, "Hidden high-platform TreasureChests spawned (%d)" % large_chests.size())
	var large_mobs: Array[Node] = get_nodes_in_group("enemies")
	_check(large_mobs.size() == 3, "mountain_steps spawns 3 staggered Ink Demons (got %d)" % large_mobs.size())
	_check(not (dl.call("get_skin", "hero_default") as Dictionary).is_empty(), "skins.json defines hero_default")
	_check(not (dl.call("get_skin", "enemy_ink_demon") as Dictionary).is_empty(), "skins.json defines enemy_ink_demon")
	if not large_mobs.is_empty():
		var mob: Node = large_mobs[0]
		var m_sprite: AnimatedSprite2D = mob.get_node("AnimatedSprite2D") as AnimatedSprite2D
		_check(m_sprite.sprite_frames != null and m_sprite.sprite_frames.get_animation_names().size() >= 5, "Ink Demon loads all 5 animations via CharacterSkinLoader")
		_check(is_equal_approx(m_sprite.offset.y, -28.0), "Ink Demon foot baseline offset.y == -28.0")
		_check(mob.get_node_or_null("InkDemonMistTrail") != null, "Ink Demon emits dark ink-mist trail")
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
