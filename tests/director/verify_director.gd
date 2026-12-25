extends "res://tests/capture_director.gd"
## Run with isolated APPDATA (folder name containing inkfall-review), --fixed-fps 60.
var failures := 0
var passes := 0

func _check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("[PASS] ", label)
	else:
		failures += 1
		printerr("[FAIL] ", label)

func _tap(code: Key) -> void:
	_key(code, true)
	_key(code, false)

func _chain(count: int, label: String) -> void:
	gs.refill_ink_intent()
	gs.refill_stamina()
	hero._combo_step = 0
	_tap(KEY_J)
	var next := 1
	var valid := true
	for tick in 240:
		if not hero._is_attacking:
			break
		valid = valid and not hero._stow_tween_active and hero.weapon_mount.visible and not hero.back_weapon_sprite.visible
		if next < count and hero._attack_step_index == next - 1 and hero._attack_phase == "active" and hero._attack_elapsed >= (hero._attack_windup + hero._attack_active - 0.028) * hero._attack_time_mult:
			_tap(KEY_J)
			next += 1
		await physics_frame
	var state: Dictionary = hero.get_stow_tween_info()
	var elapsed: float = hero._attack_elapsed
	print("END ",label," f=",Engine.get_physics_frames()," wall_ms=",Time.get_ticks_msec()," t=",elapsed," target=",hero._attack_duration," progress=",hero._stow_progress)
	_check(valid and hero._attack_step_index == count - 1 and next == count, label + " uninterrupted buffered inputs")
	_check(not hero._is_attacking and elapsed + 0.0001 >= hero._attack_duration and elapsed < hero._attack_duration + 0.017 and state.active and hero._stow_progress > 0.0 and hero.weapon_mount.position.distance_to(hero._stow_from_pos) > 0.4, label + " tail tick moves")

func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		printerr("Use an isolated inkfall-review APPDATA directory")
		quit(2)
		return
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	gs.start_new_journey()
	gs.prologue_cleared = true
	await _room("ch1_02", 500)
	await physics_frame
	for item in ["wpn_ch1_nameless_sword","wpn_ch1_xuanmo_greatsword","wpn_ch1_patrol_spear","wpn_ch1_warhammer","wpn_v9_bamboo_dart"]:
		_equip(item)
		for dir in [-1,1]:
			for count in range(1, hero.get_combo_step_count() + 1):
				var label := "%s/%d/%d" % [item,dir,count]
				await _place(500,dir)
				await physics_frame
				await _chain(count,label)
				var exclusive := true
				var crossed := false
				for frame in 16:
					exclusive = exclusive and hero.weapon_mount.visible != hero.back_weapon_sprite.visible
					if hero._stow_tween_active and hero.weapon_hand_layer.z_index < 0:
						crossed = true
					await physics_frame
				var state: Dictionary = hero.get_weapon_mount_state()
				_check(exclusive and crossed and state.stowed and state.back_grip_error_px < 0.5 and state.back_tilt_deg == {"sword":43, "spear":45, "greatsword":45, "hammer":38, "ranged_dart":41}[hero.get_weapon_template_type_id()] and hero.facing == dir and hero.back_weapon_sprite.z_as_relative, label + " behind shoulder and seated")
	_equip("wpn_ch1_nameless_sword")
	for code in [KEY_J,KEY_F,KEY_Q]:
		await _place(500)
		await physics_frame
		await _chain(1,"interrupt %d" % code)
		await _frames(5)
		_check(hero._stow_tween_active, "mid arc")
		if code == KEY_Q:
			_key(KEY_Q,true)
			_tap(KEY_1)
			_key(KEY_Q,false)
		else:
			_key(code,true)
		var active: bool = hero._is_attacking if code == KEY_J else (hero.parry_phase != "none" if code == KEY_F else hero.is_skill_casting())
		_check(active and not hero._stow_tween_active and hero.weapon_mount.visible and not hero.back_weapon_sprite.visible and hero.weapon_hand_layer.z_index >= 0, "interrupt immediately %d" % code)
		print("CUT ", code," ",hero.parry_phase," ",hero.weapon_hand_layer.z_index," ", hero._stow_tween_active, " ", hero.weapon_mount.visible)
		if code != KEY_Q:
			_key(code,false)
		await _frames(75)
	await _check_inputs_and_hud()
	room.queue_free()
	await _frames(4)
	print("DIRECTOR ", passes," passed, ",failures," failed")
	quit(1 if failures else 0)


func _check_inputs_and_hud() -> void:
	var audio := root.get_node("AudioManager")
	for mouse in [true,false]:
		audio.clear_sfx_log()
		await _place(500)
		var event: InputEvent
		if mouse:
			var click := InputEventMouseButton.new()
			click.position = Vector2(370,170)
			click.button_index = MOUSE_BUTTON_LEFT
			event = click
		else:
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_X
			event = pad
		for down in [true,false]:
			var input := event.duplicate() as InputEvent
			input.set("pressed",down)
			Input.parse_input_event(input)
			Input.flush_buffered_events()
		_check(hero._is_attacking, "press/release through input map mouse=%s" % mouse)
		for tick in 60:
			await physics_frame
			if not hero._is_attacking:
				break
		_check(hero._stow_tween_active and hero._stow_progress > 0.0, "same tick stow")
		hero.set_facing(-hero.facing)
		_check(hero._stow_tween_active and hero.facing == hero._stow_facing, "turn keeps moving")
		await _frames(18)
		_check(hero.is_weapon_stowed() and audio.get_sfx_logs_for_pool("jump_cloth").size() == 1, "one seated cloth cue")
	var hud: Node = room.hud
	gs.refill_ink_intent()
	gs.set_player_hp(gs.max_hp)
	gs.set_player_hp(gs.max_hp - 30)
	gs.consume_ink_intent(30)
	await _frames(4)
	_check(hud._echoes[0].size.x > hud._hp_fill.size.x and hud._echoes[1].size.x > hud._ink_fill.size.x, "both loss echoes visible")
	await _frames(40)
	_check(hud._echoes[0].size.x == 0 and hud._echoes[1].size.x == 0, "both echoes clear")
	var popup: Node = room.chest_reward_popup
	popup.show_rewards({"title":{"name":"山匣"},"items":[{"name":{"display_name":"雨披"},"rarity":"rare"}]})
	await _frames(2)
	_check(popup.get_title_text() == "山匣" and str(popup.get_item_card_texts()).contains("雨披"), "structured award text")
	popup.dismiss()
	gs.trigger_hitstop_then_slowmo(75,0.15,0.24)
	gs.request_input_reset("focus_out")
	await _frames(2)
	_check(Engine.time_scale == 1.0 and not paused and gs.get_active_time_scale_requests().is_empty(), "focus loss clears nested slowdown")
	for equip in [["arm_ch1_stop_raincoat","armor"],["boot_ch1_iron_greaves","boots"],["head_ch1_bamboo_hat","head"],["clk_ch1_ink_cloak","cloak"]]:
		_equip(equip[0],equip[1])
	room.inventory_panel.open_panel()
	await _frames(5)
	var rect: Rect2 = room.inventory_panel.find_child("InventoryFrame",true,false).get_global_rect()
	_check(Rect2(0,0,480,270).encloses(rect), "equipped inventory fits logical canvas %s" % rect)
	var panel: Node = room.inventory_panel
	var inspector: RichTextLabel = panel._inspector_rtl
	_check(inspector.get_theme_font_size("normal_font_size") == 12 and inspector.size.y >= 75, "five 15px detail lines")
	var labels_fit := true
	for label: Label in panel.find_children("*", "Label", true, false):
		if label.is_visible_in_tree() and not label.text.is_empty() and not label.clip_text:
			labels_fit = labels_fit and label.get_theme_font_size("font_size") >= 12 and rect.encloses(label.get_global_rect())
	_check(labels_fit, "inventory labels inside frame at native size")
	for tab: Button in panel._tab_buttons.values():
		_check(tab.get_theme_font_size("font_size") == 12 and tab.size.x >= tab.text.length() * 12 + 6, "tab padding " + tab.text)
	var scroll := inspector.get_v_scroll_bar()
	_tap(KEY_PAGEDOWN)
	await _frames(2)
	_check(scroll.value > 0.0 and fmod(scroll.value, 15.0) == 0.0, "keyboard pages by whole lines")
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_Y
	stick.axis_value = -1
	root.push_input(stick)
	await _frames(2)
	_check(scroll.value == 0.0, "right stick returns to detail heading")
	room.inventory_panel.close_panel()
	var area: Label = hud._room_label
	var hp: Label = hud._hp_label
	var font := area.label_settings.font
	var size := area.label_settings.font_size
	_check(size == 12 and font.get_height(size) <= area.size.y and not area.get_rect().intersects(hp.get_rect()), "actual room label strike and HP separation")
	for room_name in ["序章二 · 雨中石阶与外院门楼", "序章三 · 断墙竹廊与耳房", "荒灯亭 · 外山安全区", "第一章一 · 绝迹石阶·下山驿道"]:
		hud.set_room_info(room_name, false)
		_check(font.get_string_size(area.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= area.size.x, "room fits " + area.text)
	_check(hp.get_theme_font_size("font_size") == 12 and font.get_string_size("9999/9999", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x <= hp.size.x, "four-digit meters fit")
	hud.toggle_pause()
	await _frames(5)
	for button in hud.get_pause_bottom_buttons():
		_check(hud.get_pause_scroll().get_global_rect().encloses(button.get_global_rect()), "pause action visible " + button.text)
	hud.toggle_pause()
	var mist: CPUParticles2D = root.get_node("SceneRouter/DuskRainMistLayer/LowDuskMistParticles")
	_check(mist.position.y - mist.emission_rect_extents.y - 12 * mist.scale_amount_max > 210, "foreground mist starts below chest")
	hero._trigger_white_flash(0.065)
	_check(hero._flash_mat.get_shader_parameter("flash_amount") == 1.0 and hero.armor_layer.material.get_shader_parameter("flash_amount") == 1.0, "hit overrides lighting on body and armor")
	await _frames(9)
	_check(hero.armor_layer.material.get_shader_parameter("flash_amount") == 0.0, "hit flash clears")
