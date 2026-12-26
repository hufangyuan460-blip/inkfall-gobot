extends "res://tests/capture_director.gd"
## T-042 实机 4 张高清验收截图（以 1440×810 窗口在 canvas_items + fractional 下原生呈现 2× 112px 精绘主角与全装备）
## 运行：
##   $env:APPDATA = "$env:TEMP\inkfall-review-t042"
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t042_refined.gd

const DEST := "res://artifacts/screenshots/t042_refined/"
const STYLES := [
	["arm_ch1_stop_raincoat", "boot_ch1_cloth_wraps", "head_ch1_bamboo_hat", "clk_ch1_tattered_cloak"],
	["arm_ch1_ink_heavy_armor", "boot_ch1_iron_greaves", "head_ch1_ink_crown", "clk_ch1_ink_cloak"],
	["arm_ch1_cinnabar_wraps", "boot_ch1_cinnabar_greaves", "head_ch1_jade_crown", "clk_ch1_cloud_cloak"],
]
const WEAPONS := ["wpn_ch1_nameless_sword", "wpn_ch1_patrol_spear", "wpn_ch1_warhammer"]

var data: Node


func _grab(count: int = 4) -> Image:
	await _frames(count)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _save_png(img: Image, filename: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(DEST + filename)
	if img.save_png(abs_p) != OK:
		push_error("Failed to save " + abs_p)
		quit(3)


func _dress_style(index: int) -> void:
	for slot in ["armor", "boots", "head", "cloak"]:
		inv.unequip_slot(slot, true)
	for id in STYLES[index]:
		_equip(id, data.get_item(id).slot)


func _crop_centered(img: Image, center: Vector2i, sz: Vector2i) -> Image:
	var x0: int = clampi(center.x - sz.x / 2, 0, maxi(0, img.get_width() - sz.x))
	var y0: int = clampi(center.y - sz.y / 2, 0, maxi(0, img.get_height() - sz.y))
	var cw: int = mini(sz.x, img.get_width() - x0)
	var ch: int = mini(sz.y, img.get_height() - y0)
	var out := Image.create(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.08, 0.10, 0.12, 1.0))
	out.blit_rect(img, Rect2i(x0, y0, cw, ch), Vector2i((sz.x - cw) / 2, (sz.y - ch) / 2))
	return out


func _hero_screen_center(img: Image) -> Vector2i:
	var xf: Transform2D = hero.get_global_transform_with_canvas()
	var sc: Vector2 = xf.get_scale()
	var origin: Vector2 = xf.origin
	# Convert from logical 480x270 canvas coords to actual rendered viewport pixel coords (e.g. 1440x810)
	var vp_scale := Vector2(float(img.get_width()) / 480.0, float(img.get_height()) / 270.0)
	var p := Vector2(origin.x * vp_scale.x, (origin.y - 28.0 * sc.y) * vp_scale.y)
	return Vector2i(roundi(p.x), roundi(p.y))


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t042_refined.gd must run with display (not --headless)")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	seed(420)
	data = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	var input_sys: Node = root.get_node("InputConfigSystem")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("BGM"), true)

	gs.start_new_journey()
	gs.prologue_cleared = true
	for id in data.get_chapter_room_ids("ch1"):
		gs.visited_rooms[id] = true
	for lore in data.get_lore_entries():
		gs.collected_lore_ids[lore.id] = true
	inv.add_item("ink_crystal", 999999, true)
	input_sys.simulate_device_input("kb_mouse")

	# ============ 4) t042_inventory_hud.png (Camp HUD + Inventory Panel at native 1440x810) ============
	await _room("camp_temple", 210)
	room.hud._on_lore_changed("")
	_dress_style(2)
	_equip("wpn_ch1_warhammer")
	_equip("trk_ch1_bridge_bell", "trinket_0")
	_equip("trk_ch1_dragon_jade_pendant", "trinket_1")
	for extra_id in [
		"wpn_ch1_nameless_sword", "wpn_ch1_patrol_spear", "wpn_ch1_xuanmo_greatsword",
		"wpn_v9_crimson_hammer", "wpn_v9_crimson_dart", "arm_ch1_stop_raincoat",
		"arm_ch1_ink_heavy_armor", "arm_ch1_old_guard_armor", "arm_ch1_night_vest",
		"arm_ch1_cinnabar_wraps", "head_ch1_bamboo_hat", "head_ch1_ink_crown",
		"head_ch1_jade_crown", "head_ch1_cloth_band", "clk_ch1_ink_cloak",
		"clk_ch1_cloud_cloak", "clk_ch1_tattered_cloak", "boot_ch1_cloth_wraps",
		"boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves", "boot_ch1_ink_treads",
	]:
		inv.add_item(extra_id, 1, true)
	await _frames(8)
	var camp_hud_img: Image = await _grab(4)
	room.inventory_panel.open_panel()
	await _frames(6)
	room.inventory_panel._focus_cell_or_first(0)
	var camp_inv_img: Image = await _grab(4)
	room.inventory_panel.close_panel()
	await _frames(4)
	# Stack live HUD (top) + Inventory Panel (bottom) at full 1440x810 each -> 1440x1620
	var hw: int = camp_hud_img.get_width()
	var hh: int = camp_hud_img.get_height()
	var hud_inv_sheet := Image.create(hw, hh * 2, false, Image.FORMAT_RGBA8)
	hud_inv_sheet.blit_rect(camp_hud_img, Rect2i(0, 0, hw, hh), Vector2i(0, 0))
	hud_inv_sheet.blit_rect(camp_inv_img, Rect2i(0, 0, hw, hh), Vector2i(0, hh))
	_save_png(hud_inv_sheet, "t042_inventory_hud.png")
	print("Saved t042_inventory_hud.png ", hud_inv_sheet.get_size())

	# ============ 1) t042_3outfits_idle.png (Bamboo grove ch1_02: gameplay 1x + 3x closeup) ============
	await _room("ch1_02", 500)
	for child in room.get_children():
		if child is CanvasLayer:
			child.visible = false
	var gameplay_panels: Array[Image] = []
	for i in 3:
		_dress_style(i)
		_equip(WEAPONS[i])
		hero.set_facing(1)
		hero.debug_expire_hand_hold()
		await _frames(6)
		var gimg: Image = await _grab(3)
		gameplay_panels.append(_crop_centered(gimg, _hero_screen_center(gimg), Vector2i(480, 420)))

	var cam := Camera2D.new()
	room.add_child(cam)
	cam.zoom = Vector2(3.0, 3.0)
	cam.global_position = hero.global_position + Vector2(0, -30)
	cam.make_current()
	var zoom_panels: Array[Image] = []
	for i in 3:
		_dress_style(i)
		_equip(WEAPONS[i])
		hero.set_facing(1)
		hero.debug_expire_hand_hold()
		await _frames(6)
		var zimg: Image = await _grab(3)
		zoom_panels.append(_crop_centered(zimg, Vector2i(zimg.get_width() / 2, zimg.get_height() / 2), Vector2i(480, 540)))

	var outfits_sheet := Image.create(480 * 3, 420 + 540, false, Image.FORMAT_RGBA8)
	for i in 3:
		outfits_sheet.blit_rect(gameplay_panels[i], Rect2i(0, 0, 480, 420), Vector2i(i * 480, 0))
		outfits_sheet.blit_rect(zoom_panels[i], Rect2i(0, 0, 480, 540), Vector2i(i * 480, 420))
	_save_png(outfits_sheet, "t042_3outfits_idle.png")
	print("Saved t042_3outfits_idle.png ", outfits_sheet.get_size())

	# ============ 2) t042_mounts_lr.png (Sword/Spear/Hammer L & R + Post-Attack 0.25s Stow) ============
	_dress_style(1)
	var mounts_sheet := Image.create(480 * 3, 480 * 3, false, Image.FORMAT_RGBA8)
	for wi in 3:
		_equip(WEAPONS[wi])
		hero.debug_expire_hand_hold()
		# Row 0: Facing Right
		hero.set_facing(1)
		await _frames(4)
		var rimg: Image = await _grab(3)
		mounts_sheet.blit_rect(_crop_centered(rimg, Vector2i(rimg.get_width() / 2, rimg.get_height() / 2), Vector2i(480, 480)), Rect2i(0, 0, 480, 480), Vector2i(wi * 480, 0))
		# Row 1: Facing Left
		hero.set_facing(-1)
		await _frames(4)
		var limg: Image = await _grab(3)
		mounts_sheet.blit_rect(_crop_centered(limg, Vector2i(limg.get_width() / 2, limg.get_height() / 2), Vector2i(480, 480)), Rect2i(0, 0, 480, 480), Vector2i(wi * 480, 480))
		# Row 2: Attack -> finish -> wait 0.25s (15 physics frames at 60fps) -> verify stowed back
		hero.set_facing(1)
		await _place(500, 1)
		cam.global_position = hero.global_position + Vector2(0, -30)
		hero.set("_combo_step", 0)
		hero.call("_queue_attack", "light", 0)
		for _f in range(120):
			await physics_frame
			gs.call("cancel_hitstop")
			if not bool(hero.get("_is_attacking")):
				break
		await _frames(15)
		cam.global_position = hero.global_position + Vector2(0, -30)
		var simg: Image = await _grab(2)
		mounts_sheet.blit_rect(_crop_centered(simg, Vector2i(simg.get_width() / 2, simg.get_height() / 2), Vector2i(480, 480)), Rect2i(0, 0, 480, 480), Vector2i(wi * 480, 960))
		print("Stow check ", WEAPONS[wi], " socket=", hero.call("get_weapon_socket_mode"), " stowed=", hero.call("is_weapon_stowed"))
	_save_png(mounts_sheet, "t042_mounts_lr.png")
	print("Saved t042_mounts_lr.png ", mounts_sheet.get_size())

	# ============ 3) t042_actions_run_attack.png (Run / Jump / Attack Active / Parry) ============
	cam.zoom = Vector2(2.6, 2.6)
	_dress_style(1)
	_equip("wpn_ch1_nameless_sword")
	await _place(480, 1)
	# Run
	_key(KEY_D, true)
	await _frames(10)
	cam.global_position = hero.global_position + Vector2(0, -28)
	var run_img: Image = await _grab(2)
	_key(KEY_D, false)
	await _place(500, 1)
	# Jump
	_key(KEY_SPACE, true)
	await _frames(6)
	_key(KEY_SPACE, false)
	cam.global_position = hero.global_position + Vector2(0, -28)
	var jump_img: Image = await _grab(1)
	await _frames(45)
	await _place(500, 1)
	# Attack Active Swing (hand locked 0.00px)
	hero.set("_combo_step", 0)
	hero.call("_queue_attack", "light", 0)
	await _frames(7)
	cam.global_position = hero.global_position + Vector2(8, -28)
	var atk_img: Image = await _grab(1)
	var atk_st: Dictionary = hero.call("get_weapon_mount_state") as Dictionary
	print("Attack active state: socket=", atk_st.get("socket"), " grip_err=", atk_st.get("grip_error_px"), " anim=", hero.sprite.animation, " frame=", hero.sprite.frame)
	await _frames(35)
	await _place(500, 1)
	# Parry / Guard
	gs.refill_stamina()
	hero.call("start_parry")
	await _frames(6)
	cam.global_position = hero.global_position + Vector2(0, -28)
	var parry_img: Image = await _grab(1)
	print("Parry state: phase=", hero.get("parry_phase"), " anim=", hero.sprite.animation, " socket=", hero.call("get_weapon_socket_mode"))

	var acts := Image.create(720 * 2, 540 * 2, false, Image.FORMAT_RGBA8)
	var panels_act: Array[Image] = [run_img, jump_img, atk_img, parry_img]
	for idx in 4:
		var r: int = idx / 2
		var c: int = idx % 2
		var pi: Image = panels_act[idx]
		var crop := _crop_centered(pi, Vector2i(pi.get_width() / 2, pi.get_height() / 2), Vector2i(720, 540))
		acts.blit_rect(crop, Rect2i(0, 0, 720, 540), Vector2i(c * 720, r * 540))
	_save_png(acts, "t042_actions_run_attack.png")
	print("Saved t042_actions_run_attack.png ", acts.get_size())

	room.queue_free()
	for ap in root.get_node("AudioManager").get_children():
		if ap is AudioStreamPlayer:
			ap.stop()
			ap.stream = null
	await _frames(20)
	print("T042 CAPTURE ALL DONE")
	quit(0)
