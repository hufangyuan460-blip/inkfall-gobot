extends "res://tests/director/verify_director.gd"
## Run headless, --fixed-fps 60, in an isolated inkfall-review APPDATA directory.
const SCREEN := Rect2(0, 0, 480, 270)


func _fits(c: Control) -> bool:
	var font := c.get_theme_font("font")
	var px := c.get_theme_font_size("font_size")
	var width := c.size.x
	if c is Button:
		width -= c.get_theme_stylebox("normal").get_minimum_size().x
	if c is OptionButton:
		width -= c.get_theme_icon("arrow").get_width() + c.get_theme_constant("h_separation")
	if px < 12 or c.size.y < font.get_height(px) or not c.get_global_transform_with_canvas().get_scale().is_equal_approx(Vector2.ONE):
		return false
	for line in str(c.get("text")).split("\n"):
		if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width + 0.1:
			return false
	return true


func _gm(gm: Node) -> void:
	_tap(KEY_F1)
	await _frames(6)
	var frame := gm.find_child("DebugFrame", true, false) as Control
	_check(gm.is_open() and paused and SCREEN.encloses(frame.get_global_rect()), "F1 opens within native viewport")
	var controls := frame.find_children("*", "Button", true, false)
	_check(controls.size() >= 34, "all GM controls present")
	controls.append_array(frame.find_children("*", "Label", true, false))
	for c: Control in controls:
		_check(_fits(c) and frame.get_global_rect().encloses(c.get_global_rect()), "GM measured " + str(c.get("text")))
	var label: Label = gm._status_label
	var font := label.get_theme_font("font")
	_check(font is SystemFont and font.antialiasing == TextServer.FONT_ANTIALIASING_NONE and not font.disable_embedded_bitmaps and is_equal_approx(font.oversampling, 1.0), "embedded bitmap strike, no smoothing or oversampling")
	for opt: OptionButton in [gm._chapter_select, gm._room_select]:
		opt.grab_focus()
		opt.show_popup()
		var popup := opt.get_popup()
		popup.set_focused_item(1)
		await _frames(4)
		var px := popup.get_theme_font_size("font_size")
		_check(popup.visible and popup.get_focused_item() == 1 and px >= 12 and SCREEN.encloses(Rect2(popup.position, popup.size)), "expanded popup focus, font and bounds " + opt.text)
		for i in popup.item_count:
			var text := popup.get_item_text(i)
			var w := popup.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			_check(w + 30 <= popup.size.x, "popup radio and text " + text)
		popup.hide()
		await _frames(3)
	for i in gm._chapter_ids.size():
		gm._chapter_select.select(i)
		gm._on_chapter_selected(i)
		await _frames(3)
		_check(SCREEN.encloses(frame.get_global_rect()) and _fits(gm._chapter_select) and _fits(gm._room_select), "chapter selection " + gm._chapter_ids[i])
	gm.unlock_all_four_ink_arts()
	await _frames(4)
	_check(label.text.contains("Q+4/L") and _fits(label) and SCREEN.encloses(frame.get_global_rect()), "active slots reflect the actual keyboard binding")
	gm._weapon_pack_btn.grab_focus()
	gm._weapon_pack_btn.pressed.emit()
	await _frames(4)
	_check(gm._weapon_pack_btn.has_focus() and label.text.contains("新增") and _fits(label), "focused weapon pack and result")
	gm.load_preset_maxed()
	await _frames(6)
	_check(label.text.contains("残卷%d/%d" % [gs.get_collected_lore_count(), gs.get_lore_total()]) and _fits(label) and SCREEN.encloses(frame.get_global_rect()), "maxed preset receipt uses live totals")
	_tap(KEY_F1)
	await _frames(6)
	_check(not gm.is_open() and not paused, "F1 closes and releases pause")
	root.get_node("StoryToast").dismiss_all()


func _world() -> void:
	_key(KEY_F, true)
	await _frames(2)
	hero.take_hit(15, hero.global_position.x + 24)
	_key(KEY_F, false)
	await _frames(5)
	var hint: Label = hero._micro_hint_label
	_check(hint.text.contains("完美弹反") and hint.is_visible_in_tree() and _fits(hint), "native parry reward")
	await _frames(42)
	hero._begin_skill_cast({"id": "review", "cast_duration": 0.42}, 0)
	room.trigger_micro_zoom(1.06)
	await _frames(6)
	_check(hero._skill_iframe_tag.is_visible_in_tree() and _fits(hero._skill_iframe_tag), "skill iframe tag during zoom")
	var tag_rect := WorldHintClamp.screen_rect(hero._skill_iframe_tag_panel, hero)
	_check(_fits(hint) and not tag_rect.intersects(WorldHintClamp.screen_rect(hero._micro_hint_panel, hero)), "camera zoom leaves text unscaled and separated")
	await _frames(90)
	var burst := InkSplatterBurst.new()
	room.add_child(burst)
	burst.position = hero.position + Vector2(65, -45)
	burst.setup(12345, true, 1)
	await _frames(3)
	_check(_fits(burst._label) and burst._label.text.contains("12345"), "critical hit shares native font")
	await _frames(30)
	gs.set_skill_wheel_active(true)
	await _frames(8)
	var wheel: Node = room.skill_wheel_overlay
	var areas: Array[Rect2] = [wheel.get_item_hint_panel().get_global_rect()]
	for i in 4:
		var card: Control = wheel.get_slot_panel(i)
		var area := card.get_global_rect()
		_check(card.is_visible_in_tree() and SCREEN.encloses(area) and not areas.any(func(r: Rect2) -> bool: return r.intersects(area)), "wheel slot spacing %d" % i)
		areas.append(area)
		for lbl: Label in wheel.get_slot_labels(i).values():
			_check(_fits(lbl) and area.encloses(lbl.get_global_rect()), "slot %d " % i + lbl.text)
	gs.set_skill_wheel_active(false)
	await _frames(6)
	var toast := root.get_node("StoryToast")
	toast.show_notice("任务更新 · 在断桥尽头寻找失落的残碑，返回破庙向盲眼乐师打听旧事。")
	await _frames(15)
	_check(toast._poem_label.get_line_count() >= 2 and toast._poem_panel.size.y <= 43 and _fits_height(toast._poem_label), "long notice wraps below HUD")
	toast.dismiss_all()


func _fits_height(lbl: Label) -> bool:
	return lbl.get_theme_font_size("font_size") >= 12 and lbl.get_line_count() * lbl.get_line_height() <= lbl.size.y + 1


func _menus() -> void:
	await _room("camp_temple", 193)
	var stone: Node = room.paired_warp_points[0]
	await _place(roundi(stone.global_position.x))
	var panel: Control = stone.get_hint_panel()
	var lbl := panel.find_child("HintLabel", true, false) as Label
	_check(panel.visible and lbl != null and _fits(lbl) and SCREEN.encloses(WorldHintClamp.screen_rect(panel, stone)), "stele prompt on screen")
	var ui: Node = room.shrine_menu
	ui.open_menu()
	await _frames(8)
	for b: Button in ui._tab_containers.rest.find_children("*", "Button", true, false):
		_check(ui._tab_containers.rest.get_parent().get_global_rect().encloses(b.get_global_rect()) and _fits(b), "rest tab " + b.text)
	ui.close_menu()
	room.save_menu.open_menu("checkpoint", 1)
	await _frames(8)
	var save: Button = room.save_menu._slot_info_buttons[1]
	_check(_fits(save) and save.text.contains("\n") and save.size.y >= 26, "filled save metadata on two lines")
	room.save_menu.close_menu()
	room.smith_menu.open_menu()
	await _frames(8)
	var last := room.smith_menu.find_children("EnhanceBtn_*", "Button", true, false).back() as Button
	last.grab_focus()
	await _frames(5)
	_check(last.has_focus() and room.smith_menu._equip_vbox.get_parent().get_global_rect().encloses(last.get_global_rect()) and _fits(last), "smith scroll follows focus")
	room.smith_menu.close_menu()
	room.musician_dialog.open_dialog()
	for i in room.musician_dialog.get_fragments().size():
		room.musician_dialog._apply_fragment(i)
		await _frames(3)
		_check(_fits_height(room.musician_dialog._line_label) and SCREEN.encloses(room.musician_dialog._line_label.get_global_rect()), "dialogue fragment %d" % i)
	room.musician_dialog.close_dialog()
	var board: Node = room.skill_board_panel
	board.open_panel()
	for nd in root.get_node("DataLoader").get_all_skill_nodes():
		if not str(nd.get("effects", {}).get("unlock_skill", "")).is_empty():
			board._on_node_selected(nd.id)
			await _frames(4)
			var scroll: VScrollBar = board._detail_rtl.get_v_scroll_bar()
			_tap(KEY_PAGEDOWN)
			await _frames(3)
			_check(scroll.value > 0 and board._detail_rtl.get_theme_font_size("normal_font_size") >= 12, "active skill long detail pages")
			break
	board.close_panel()
	await _room("pro_01", 540)
	var hud: Node = room.hud
	hud.show_prologue_guide("parry", "红光预警！{g:parry} 格挡弹反 / {g:dash} 闪避")
	hud.show_toast("获得残墨晶 × 12 · 新的图谱已解锁，可在引魂灯处查看。")
	await _frames(8)
	var guide: Rect2 = hud._prologue_guide_panel.get_global_rect()
	var reward: Rect2 = hud._toast_panel.get_global_rect()
	_check(guide.position.y >= 190 and SCREEN.encloses(guide) and SCREEN.encloses(reward) and not guide.intersects(reward) and _fits_height(hud._prologue_guide_label) and _fits_height(hud._toast_label), "simultaneous tutorial and reward")


func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		quit(2)
		return
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	gs.start_new_journey()
	gs.prologue_cleared = true
	await _room("ch1_01", 1600)
	await _gm(room.debug_panel)
	await _world()
	await _menus()
	await _frames(140)
	room.queue_free()
	await _frames(6)
	print("TEXT ", passes, " pass, ", failures, " fail")
	quit(1 if failures else 0)
