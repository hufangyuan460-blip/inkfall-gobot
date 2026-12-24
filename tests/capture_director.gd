extends SceneTree
## --fixed-fps 60 --resolution 480x270 --script tests/capture_director.gd
## Use an isolated APPDATA containing inkfall-review, set INK_SHOTS to output directory.
var gs: Node
var inv: Node
var room: Node
var hero: Node
var out: String


func _initialize() -> void:
	call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.resize(1440, 810, Image.INTERPOLATE_NEAREST)
	assert(img.save_png(out.path_join(label + ".png")) == OK)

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
	out = OS.get_environment("INK_SHOTS")
	if out.is_empty() or not OS.get_user_data_dir().contains("inkfall-review"):
		quit(2)
		return
	seed(101)
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)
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
	await _frames(5)
	await _shot("hud")
	await _frames(36)
	_equip("arm_ch1_stop_raincoat", "armor")
	_equip("boot_ch1_iron_greaves", "boots")
	_equip("head_ch1_bamboo_hat", "head")
	_equip("clk_ch1_ink_cloak", "cloak")
	_equip("wpn_ch1_xuanmo_greatsword")
	await _place(500,-1)
	await _shot("gear")
	room.queue_free()
	await _frames(4)
	quit()
