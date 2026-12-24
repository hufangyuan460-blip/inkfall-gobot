extends SceneTree
## --fixed-fps 60 --resolution 480x270 --script tests/capture_director.gd -- --sfx-only
## Use an isolated APPDATA containing inkfall-review, set INK_SHOTS to output directory.
var gs: Node
var inv: Node
var room: Node
var hero: Node
var out: String
var sound: Node
var movie := false


func _initialize() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(label: String) -> void:
	if movie:
		print("MARK ", label, " ", Engine.get_frames_drawn())
		return
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	assert(img.get_size() == Vector2i(480, 270))
	var result := img.save_png(out.path_join(label + ".png"))
	if result != OK:
		push_error("Screenshot save failed: " + label)
		quit(3)

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _place(x: int, dir: int = 1) -> void:
	hero.global_position = Vector2(x, 230)
	hero.velocity = Vector2.ZERO
	hero.set_facing(dir)
	hero.controls_enabled = true
	hero.combat_enabled = true
	room._snap_camera_to_player()
	await _frames(12)

func _room(id: String, x: int) -> void:
	if room != null:
		room.queue_free()
		await _frames(3)
	gs.set_current_room(id)
	gs.pending_spawn_key = "default"
	var path := "res://scenes/camp/CampScene.tscn" if id == "camp_temple" else "res://scenes/stages/StageScene.tscn"
	room = load(path).instantiate()
	root.add_child(room)
	await _frames(6)
	gs.reset_all_time_scale_and_pause("review")
	for mob in get_nodes_in_group("enemies"):
		mob.queue_free()
	hero = room.player
	await _place(x)
	root.get_node("StoryToast").dismiss_all()
	await _frames(5)
	if DisplayServer.get_name() != "headless" and not out.is_empty():
		await _shot(id)

func _equip(item: String, slot: String = "weapon") -> void:
	var uid: String = inv.add_item(item, 1, true)[0]
	inv.set_instance_affixes(uid, [])
	inv.equip_instance(uid, slot, true)
	gs.recalculate_player_stats()

func _run() -> void:
	movie = "--demo" in OS.get_cmdline_user_args()
	out = OS.get_environment("INK_SHOTS")
	if out.is_empty() or not OS.get_user_data_dir().contains("inkfall-review"):
		quit(2)
		return
	seed(101)
	sound = root.get_node("AudioManager")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
	sound._rng.seed = 321
	sound.clear_sfx_log()
	sound.clear_sfx_slot_log()
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	gs.start_new_journey()
	gs.prologue_cleared = true
	gs.unlock_warp_pair("ch1_01_lamp_pair", false)
	await _room("camp_temple", 193)
	await _frames(38)
	await _room("ch1_01", 1600)
	await _frames(36)
	await _room("ch1_02", 500)
	hero._rng.seed = 1427
	for item in ["wpn_ch1_nameless_sword","wpn_ch1_xuanmo_greatsword","wpn_ch1_patrol_spear","wpn_ch1_warhammer","wpn_v9_bamboo_dart"]:
		_equip(item)
		gs.refill_stamina()
		await _place(500)
		_key(KEY_J, true)
		for i in 58:
			await process_frame
			if i == 1:
				_key(KEY_J, false)
			print("%s,%02d,%d,%d,%.3f,%s,%s,%d,%s,%s,%s,%s" % [item,i,Engine.get_physics_frames(),Time.get_ticks_msec(),hero._attack_elapsed,hero._attack_phase,hero.sprite.animation,hero.sprite.frame,hero._stow_tween_active,hero.weapon_mount.position,hero.weapon_mount.visible,hero.back_weapon_sprite.visible])
			if (item.ends_with("nameless_sword") and i <= 36) or i in [6,9,12,15,18,45]:
				await _shot("%s_%02d" % [item,i])
	hero.take_hit(30, hero.global_position.x + 24)
	gs.consume_ink_intent(30)
	await _frames(1)
	await _shot("hurt_flash")
	await _frames(4)
	await _shot("hud")
	await _frames(36)
	_equip("arm_ch1_stop_raincoat", "armor")
	_equip("boot_ch1_iron_greaves", "boots")
	_equip("head_ch1_bamboo_hat", "head")
	_equip("clk_ch1_ink_cloak", "cloak")
	_equip("wpn_ch1_xuanmo_greatsword")
	await _place(500,-1)
	await _shot("gear")
	_key(KEY_A,true)
	await _frames(22)
	_key(KEY_SPACE,true)
	await _frames(11)
	_key(KEY_SPACE,false)
	await _frames(18)
	_key(KEY_A,false)
	await _frames(23)
	_key(KEY_SHIFT,true)
	await _frames(4)
	_key(KEY_SHIFT,false)
	await _shot("dash")
	await _frames(22)
	_equip("wpn_ch1_warhammer")
	await _place(500)
	var mob: Node = load("res://scenes/enemies/TestMob.tscn").instantiate()
	mob.configure({"id":"ink_witness","name":"试招墨影","tier":"common","archetype":"melee","max_hp":9999,"max_poise":9999,"x":541,"y":230},230)
	mob.z_index = 9
	room.add_child(mob)
	mob.global_position = hero.global_position + Vector2(41,0)
	mob.set_physics_process(false)
	await _frames(10)
	_key(KEY_J,true)
	_key(KEY_J,false)
	var queued := false
	var marked := false
	for frame in 140:
		await process_frame
		if not queued and hero._attack_phase == "active" and hero._attack_elapsed >= (hero._attack_windup + hero._attack_active - 0.028) * hero._attack_time_mult:
			queued = true
			_key(KEY_J,true)
			_key(KEY_J,false)
			await _shot("impact")
		if not marked and hero.get("_wake") != null and hero._wake.ground_age < 0.29 and hero._wake.ground_age > 0.06:
			marked = true
			await _shot("slam")
		if queued and hero.is_weapon_stowed():
			break
	_key(KEY_F,true)
	await _frames(2)
	hero.take_hit(15,mob.global_position.x,mob)
	_key(KEY_F,false)
	await _frames(4)
	await _shot("parry")
	await _frames(56)
	mob.current_hp = 1
	mob._enter_poise_broken()
	await _frames(6)
	_key(KEY_V,true)
	_key(KEY_V,false)
	await _frames(34)
	await _shot("execution")
	await _frames(80)
	var panel: Node = room.inventory_panel
	panel.open_panel()
	await _frames(15)
	await _shot("inventory")
	print("INVENTORY ",panel.find_child("InventoryFrame",true,false).get_global_rect())
	if movie:
		await _frames(65)
		_key(KEY_PAGEDOWN,true)
		_key(KEY_PAGEDOWN,false)
		await _frames(50)
	else:
		print("INSPECTOR ",panel._inspector_rtl.get_global_rect(), " content ",panel._inspector_rtl.get_content_height())
		_key(KEY_PAGEDOWN,true)
		_key(KEY_PAGEDOWN,false)
		await _frames(3)
		await _shot("details")
		_key(KEY_PAGEDOWN,true)
		_key(KEY_PAGEDOWN,false)
		await _frames(3)
		await _shot("details_end")
		_key(KEY_PAGEUP,true)
		_key(KEY_PAGEUP,false)
		_key(KEY_PAGEUP,true)
		_key(KEY_PAGEUP,false)
		panel._open_action_menu(panel.get_selected_entry(),panel.get_selected_cell_index())
		await _frames(6)
		await _shot("actions")
		panel.close_action_menu()
	await _frames(16)
	panel.close_panel()
	room.chest_reward_popup.show_rewards({"title":"渡口遗匣","chest_rarity":"rare","items":[{"item_id":"wpn_ch1_patrol_spear","name":"巡山铁枪","rarity":"rare"},{"item_id":"wpn_ch1_bridge_remnant","name":"断桥残刃","rarity":"unique"}]})
	await _frames(14)
	await _shot("chest")
	await _frames(76 if movie else 35)
	if not movie:
		room.chest_reward_popup.dismiss()
		room.hud.toggle_pause()
		await _frames(15)
		await _shot("pause")
		room.hud.toggle_pause()
		room.queue_free()
		await _frames(4)
		room = load("res://scenes/title/TitleScene.tscn").instantiate()
		root.add_child(room)
		await _frames(40)
		await _shot("title")
		room.open_settings()
		await _frames(12)
		await _shot("settings")
		room.set_settings_tab("keybind")
		await _frames(8)
		await _shot("bindings")
		room.close_settings()
		room.open_save_slots()
		await _frames(10)
		await _shot("slots")
	print("SOUND ",JSON.stringify(sound.get_sfx_log()))
	print("SLOTS ",JSON.stringify(sound.get_sfx_slot_log()))
	print("BGM muted=",AudioServer.is_bus_mute(AudioServer.get_bus_index("BGM"))," playing=",sound._bgm_player.playing)
	room.queue_free()
	await _frames(4)
	quit()
