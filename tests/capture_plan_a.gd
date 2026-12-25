extends SceneTree
## 《墨劫》T-041 方案 A（main 统一 480×270 像素画风 + T-040 全量内容）5 张 1440×810 实机验收截图脚本：
## 落盘至 artifacts/screenshots/plan_a/：
## 1. pa_camp_unified_pixel.png : 荒灯亭实机（100% 保留 main 统一 480×270 像素画风 + 14 图小地图 + 40° 斜背）
## 2. pa_back_sling_sheath.png  : 原 56px 主角左右 40° 斜背 & 挥斩 & +0.25s 回背特写四宫格
## 3. pa_biomes_mechanics.png   : 断钟残廊 / 枯井墨窟 / 沉船苇荡 / 断桥墨蛟 + 5 类机关（统一像素风四宫格）
## 4. pa_elites_mobs.png        : 4 名隐藏精英 + 新机制怪与 56px 主角同屏战斗（同像素密度零拼贴感）
## 5. pa_gameplay_ui.png        : 残页摹写 / 劫墨蚀度 / 断琴盲女 6 悬赏 / 阴阳墨盘+6 符文（480×270 原生 12px 像素中文 UI）
## 运行：Godot_v4.8-stable_win64_console.exe --path . --resolution 1440x810 --script res://tests/capture_plan_a.gd

const OUT_REL: String = "res://artifacts/screenshots/plan_a/"
const FULL_W: int = 1440
const FULL_H: int = 810
const TILE_W: int = 720
const TILE_H: int = 405
const LOGICAL_SIZE: Vector2i = Vector2i(480, 270)
const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]

var dl: Node = null
var gs: Node = null
var st: Node = null
var inv: Node = null
var lcs: Node = null
var sbs: Node = null
var ask: Node = null
var ics: Node = null
var _backups: Dictionary = {}
var _vp_full: SubViewport = null
var _vp_tile: SubViewport = null
var _zoom_cam: Camera2D = null


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _wait_real_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _make_vp(vp_name: String, w: int, h: int) -> SubViewport:
	var vp: SubViewport = SubViewport.new()
	vp.name = vp_name
	vp.size = Vector2i(w, h)
	vp.size_2d_override = LOGICAL_SIZE
	vp.size_2d_override_stretch = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	vp.disable_3d = true
	root.add_child(vp)
	return vp


func _setup_viewports() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1440, 810))
	_vp_full = _make_vp("CapPlanAFull", FULL_W, FULL_H)
	_vp_tile = _make_vp("CapPlanATile", TILE_W, TILE_H)
	await _frames(4)


func _prepare_ch1_state(corruption_lv: int = 0) -> void:
	gs.call("start_new_journey", "camp_temple")
	gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
	gs.set("prologue_cleared", true)
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.call("set_ink_corruption_level", corruption_lv, false)
	gs.call("set_player_hp", int(gs.get("max_hp")))
	gs.call("refill_stamina")
	gs.call("refill_ink_intent")
	ask.call("unlock_all_four_ink_arts")
	ask.call("clear_all_cooldowns")
	var vis: Dictionary = gs.get("visited_rooms") as Dictionary
	for rid in [
		"camp_temple", "ch1_01", "ch1_05_broken_bell_corridor", "ch1_06_stone_stele_terrace",
		"ch1_02", "ch1_07_sword_grave", "ch1_08_dry_well_cavern", "ch1_09_well_sluice_chamber",
		"ch1_03", "ch1_10_sunken_reed_marsh", "ch1_11_ghost_ferry_shoal", "ch1_12_bridge_outpost",
	]:
		vis[rid] = true
	gs.call("unlock_teleport", "camp_temple")
	gs.call("unlock_teleport", "ch1_02")
	gs.call("unlock_teleport", "ch1_03")
	gs.call("unlock_warp_pair", "ch1_01_lamp_pair", false)
	gs.call("unlock_warp_pair", "ch1_bell_terrace_pair", false)
	if ics != null:
		ics.call("simulate_device_input", "kb_mouse")
		if ics.has_method("set_active_device"):
			ics.call("set_active_device", "kb_mouse")


func _open_in_vp(vp: SubViewport, room_id: String, clear_mobs: bool = false) -> Node:
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var inst: Node = (load(scene_path) as PackedScene).instantiate()
	vp.add_child(inst)
	await _frames(8)
	gs.call("reset_all_time_scale_and_pause", "cap_plan_a_open")
	if clear_mobs:
		for e in get_nodes_in_group("enemies"):
			if is_instance_valid(e):
				(e as Node).queue_free()
		await _frames(2)
	if st != null:
		st.call("dismiss_all")
	return inst


func _grab_vp(vp: SubViewport, settle: int = 5) -> Image:
	for _i in range(settle):
		await process_frame
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


func _close_inst(inst: Node) -> void:
	if inst != null and is_instance_valid(inst):
		inst.queue_free()
		await _frames(4)


func _save_img(img: Image, filename: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_REL))
	var out_abs: String = ProjectSettings.globalize_path(OUT_REL + filename)
	var err: Error = img.save_png(out_abs)
	print("[CAP-PLAN-A] %s (%dx%d err=%d) -> %s" % [filename, img.get_width(), img.get_height(), err, out_abs])


func _stitch_quad(tl: Image, tr: Image, bl: Image, br: Image) -> Image:
	var out: Image = Image.create(FULL_W, FULL_H, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.05, 0.06, 0.08, 1.0))
	if tl != null:
		out.blit_rect(tl, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(0, 0))
	if tr != null:
		out.blit_rect(tr, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(TILE_W, 0))
	if bl != null:
		out.blit_rect(bl, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(0, TILE_H))
	if br != null:
		out.blit_rect(br, Rect2i(0, 0, TILE_W, TILE_H), Vector2i(TILE_W, TILE_H))
	var bronze: Color = Color(0.70, 0.55, 0.34, 1.0)
	var ink: Color = Color(0.04, 0.05, 0.07, 1.0)
	for x in range(FULL_W):
		for dy in range(-2, 3):
			out.set_pixel(x, TILE_H + dy, bronze if abs(dy) <= 1 else ink)
	for y in range(FULL_H):
		for dx in range(-2, 3):
			out.set_pixel(TILE_W + dx, y, bronze if abs(dx) <= 1 else ink)
	return out


func _equip_item(item_id: String, slot: String = "weapon") -> String:
	var created: Variant = inv.call("add_item", item_id, 1, true)
	if typeof(created) == TYPE_ARRAY and not (created as Array).is_empty():
		var uid: String = str((created as Array)[0])
		inv.call("equip_instance", uid, slot, true)
		gs.call("recalculate_player_stats")
		return uid
	return ""


func _place_and_snap(inst: Node, px: float, py: float = 230.0, facing: int = 1) -> Node:
	var pl: Node = inst.get("player") as Node
	if pl != null:
		pl.set("controls_enabled", false)
		pl.set("combat_enabled", true)
		pl.call("clear_all_inputs")
		(pl as Node2D).global_position = Vector2(px, py)
		pl.set("velocity", Vector2.ZERO)
		pl.call("set_facing", facing)
	inst.call("_snap_camera_to_player")
	return pl


func _set_hud_visible(room_node: Node, vis: bool) -> void:
	for child in room_node.get_children():
		if child is CanvasLayer:
			(child as CanvasLayer).visible = vis


func _setup_zoom_camera(room_node: Node, center: Vector2, zoom_val: float) -> void:
	var old_cam: Node = room_node.get_node_or_null("MainCamera")
	if old_cam is Camera2D:
		(old_cam as Camera2D).enabled = false
	if _zoom_cam == null or not is_instance_valid(_zoom_cam):
		_zoom_cam = Camera2D.new()
		_zoom_cam.name = "PlanAZoomCam"
		_zoom_cam.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
		_zoom_cam.position_smoothing_enabled = false
		_zoom_cam.limit_left = -100000
		_zoom_cam.limit_right = 100000
		_zoom_cam.limit_top = -100000
		_zoom_cam.limit_bottom = 100000
		room_node.add_child(_zoom_cam)
	_zoom_cam.global_position = center
	_zoom_cam.zoom = Vector2(zoom_val, zoom_val)
	_zoom_cam.enabled = true
	_zoom_cam.make_current()


func _add_tag(room_node: Node, text: String) -> CanvasLayer:
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = "CaptureTag"
	cl.layer = 90
	var pnl: PanelContainer = PanelContainer.new()
	pnl.position = Vector2(6.0, 6.0)
	pnl.custom_minimum_size = Vector2(180.0, 18.0)
	UiThemeFactory.apply_panel(pnl, "hint")
	cl.add_child(pnl)
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color("f0e2c0"))
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.055, 0.96))
	lbl.add_theme_constant_override("outline_size", 2)
	pnl.add_child(lbl)
	room_node.add_child(cl)
	return cl


func _capture_1_camp_unified_pixel() -> void:
	_prepare_ch1_state(1)
	_equip_item("wpn_ch1_nameless_sword", "weapon")
	_equip_item("arm_ch1_stop_raincoat", "armor")
	_equip_item("clk_ch1_ink_cloak", "cloak")
	var inst: Node = await _open_in_vp(_vp_full, "camp_temple", false)
	var pl: Node = _place_and_snap(inst, 218.0, 230.0, 1)
	if pl != null:
		pl.call("debug_expire_hand_hold")
		pl.call("_update_weapon_mount_passive")
	var img: Image = await _grab_vp(_vp_full, 6)
	_save_img(img, "pa_camp_unified_pixel.png")
	await _close_inst(inst)


func _capture_2_back_sling_sheath() -> void:
	_prepare_ch1_state(0)
	_equip_item("wpn_ch1_nameless_sword", "weapon")
	_equip_item("arm_ch1_stop_raincoat", "armor")
	var inst: Node = await _open_in_vp(_vp_tile, "camp_temple", true)
	_set_hud_visible(inst, false)
	var pl: Node = _place_and_snap(inst, 295.0, 230.0, 1)
	_setup_zoom_camera(inst, Vector2(295.0, 200.0), 2.8)
	for ctrl in inst.find_children("*", "PanelContainer", true, false):
		if ctrl is Control:
			(ctrl as Control).visible = false
	pl.call("debug_expire_hand_hold")
	pl.call("_update_weapon_mount_passive")
	var tag1: CanvasLayer = _add_tag(inst, "右向静立 · 40°斜背")
	var tl: Image = await _grab_vp(_vp_tile, 5)
	tag1.queue_free()

	pl.call("set_facing", -1)
	pl.call("debug_expire_hand_hold")
	pl.call("_update_weapon_mount_passive")
	var tag2: CanvasLayer = _add_tag(inst, "左向静立 · 镜像 40°斜背")
	var tr: Image = await _grab_vp(_vp_tile, 5)
	tag2.queue_free()

	pl.call("set_facing", 1)
	pl.call("_queue_attack", "light", 0)
	await _physics(4)
	var tag3: CanvasLayer = _add_tag(inst, "平 A 出招 · HandSocket 手持")
	var bl: Image = await _grab_vp(_vp_tile, 2)
	tag3.queue_free()

	pl.call("_finish_attack")
	await _physics(18)
	var tag4: CanvasLayer = _add_tag(inst, "平 A 结束 +0.25s · 已回背")
	var br: Image = await _grab_vp(_vp_tile, 4)
	tag4.queue_free()

	_save_img(_stitch_quad(tl, tr, bl, br), "pa_back_sling_sheath.png")
	await _close_inst(inst)


func _capture_3_biomes_mechanics() -> void:
	_prepare_ch1_state(0)
	_equip_item("wpn_v9_crimson_sword", "weapon")
	_equip_item("arm_ch1_stop_raincoat", "armor")

	# TL: 断钟残廊（三声叩钟 + 悬墨灯笼）
	var r1: Node = await _open_in_vp(_vp_tile, "ch1_05_broken_bell_corridor", true)
	var p1: Node = _place_and_snap(r1, 860.0, 230.0, 1)
	if p1 != null:
		p1.call("debug_expire_hand_hold")
		p1.call("_update_weapon_mount_passive")
	var tl: Image = await _grab_vp(_vp_tile, 6)
	await _close_inst(r1)

	# TR: 枯井墨窟（水闸绞盘 + 蓄水墨障）
	var r2: Node = await _open_in_vp(_vp_tile, "ch1_08_dry_well_cavern", true)
	var p2: Node = _place_and_snap(r2, 650.0, 230.0, 1)
	if p2 != null:
		p2.call("debug_expire_hand_hold")
		p2.call("_update_weapon_mount_passive")
	var tr: Image = await _grab_vp(_vp_tile, 6)
	await _close_inst(r2)

	# BL: 沉船苇荡（易碎暗墙 + 芦苇沉船）
	var r3: Node = await _open_in_vp(_vp_tile, "ch1_10_sunken_reed_marsh", false)
	var p3: Node = _place_and_snap(r3, 1020.0, 230.0, 1)
	if p3 != null:
		p3.call("debug_expire_hand_hold")
		p3.call("_update_weapon_mount_passive")
	var bl: Image = await _grab_vp(_vp_tile, 6)
	await _close_inst(r3)

	# BR: 断桥墨蛟 + 可引撞晕石柱
	var r4: Node = await _open_in_vp(_vp_tile, "ch1_04", false)
	var p4: Node = _place_and_snap(r4, 340.0, 230.0, 1)
	if p4 != null:
		p4.call("debug_expire_hand_hold")
		p4.call("_update_weapon_mount_passive")
	var br: Image = await _grab_vp(_vp_tile, 6)
	await _close_inst(r4)

	_save_img(_stitch_quad(tl, tr, bl, br), "pa_biomes_mechanics.png")


func _capture_4_elites_mobs() -> void:
	_prepare_ch1_state(2)
	_equip_item("wpn_v9_crimson_spear", "weapon")
	_equip_item("arm_ch1_cinnabar_wraps", "armor")
	_equip_item("head_ch1_jade_crown", "head")
	_equip_item("clk_ch1_cloud_cloak", "cloak")

	var panels: Array[Image] = []
	var specs: Array = [
		["ch1_05_broken_bell_corridor", "Enemy_elite_faceless_bellringer", 475.0, 540.0],
		["ch1_09_well_sluice_chamber", "Enemy_elite_well_warden", 610.0, 680.0],
		["ch1_11_ghost_ferry_shoal", "Enemy_elite_marsh_helmsman", 650.0, 720.0],
		["ch1_13_ink_vault_sanctum", "Enemy_elite_stele_deacon_ex", 455.0, 520.0],
	]
	for sp in specs:
		var r: Node = await _open_in_vp(_vp_tile, str(sp[0]), false)
		var p: Node = _place_and_snap(r, float(sp[2]), 230.0, 1)
		var el: Node = r.get_node_or_null(str(sp[1]))
		if el is Node2D:
			(el as Node2D).global_position = Vector2(float(sp[3]), 230.0)
			el.call("take_hit", 25, Vector2(10.0, 0.0), false, 1)
		if p != null:
			p.call("debug_expire_hand_hold")
			p.call("_update_weapon_mount_passive")
		await _physics(4)
		var img: Image = await _grab_vp(_vp_tile, 4)
		panels.append(img)
		await _close_inst(r)

	_save_img(_stitch_quad(panels[0], panels[1], panels[2], panels[3]), "pa_elites_mobs.png")


func _capture_5_gameplay_ui() -> void:
	_prepare_ch1_state(2)
	inv.call("add_item", "ink_crystal", 48, true)
	inv.call("add_item", "key_seal_shard", 6, true)
	var sw_uid: String = _equip_item("wpn_v9_crimson_sword", "weapon")
	if not sw_uid.is_empty():
		inv.call("set_instance_affixes", sw_uid, [
			{"id": "affix_ch1_atk_flat", "name": "锋锐", "stat": "attack", "value": 8},
			{"id": "affix_ch1_crit_pct", "name": "破绽", "stat": "crit_chance", "value": 0.06},
		])
	gs.call("report_bounty_event", "kill_ch1_new_mob", 6)
	gs.call("report_bounty_event", "bell_puzzle_solved", 1)
	for r_v in (dl.call("get_all_skill_runes") as Array):
		gs.call("unlock_skill_rune", str((r_v as Dictionary).get("id", "")), false)
	gs.call("equip_skill_rune", "rune_split_wave", false)
	gs.call("equip_skill_rune", "rune_aftershock_seal", false)
	gs.call("equip_skill_rune", "rune_shadow_return", false)
	gs.call("equip_skill_rune", "rune_frost_ward", false)

	var camp: Node = await _open_in_vp(_vp_tile, "camp_temple", true)
	_place_and_snap(camp, 210.0, 230.0, 1)

	# TL: 失名铸匠 · 残页摹写 + 赤印钥碎片合炼
	var sm: Node = camp.get("smith_menu") as Node
	sm.call("open_menu")
	await _frames(4)
	if not sw_uid.is_empty() and sm.has_method("select_reforge_uid"):
		sm.call("select_reforge_uid", sw_uid)
	await _frames(4)
	var tl: Image = await _grab_vp(_vp_tile, 4)
	sm.call("close_menu")
	await _frames(3)

	# TR: 引魂灯 · 劫墨蚀度 0~Ⅲ 档
	var sh: Node = camp.get("shrine_menu") as Node
	sh.call("open_menu", "rest")
	await _frames(4)
	var tr: Image = await _grab_vp(_vp_tile, 4)
	sh.call("close_menu")
	await _frames(3)

	# BL: 断琴盲女 · 外山微悬赏 6 项
	var md: Node = camp.get("musician_dialog") as Node
	md.call("open_dialog")
	await _frames(4)
	var bl: Image = await _grab_vp(_vp_tile, 4)
	md.call("close_dialog")
	await _frames(3)

	# BR: 五墨灵盘 · 阴阳墨盘共鸣 + 6 枚墨技符文变体
	var sb: Node = camp.get("skill_board_panel") as Node
	sb.call("open_panel")
	await _frames(3)
	sb.call("set_right_mode", "runes")
	await _frames(4)
	var br: Image = await _grab_vp(_vp_tile, 4)
	sb.call("close_panel")
	await _frames(3)

	_save_img(_stitch_quad(tl, tr, bl, br), "pa_gameplay_ui.png")
	await _close_inst(camp)


func _run() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	st = root.get_node("StoryToast")
	inv = root.get_node("InventorySystem")
	lcs = root.get_node("LootChestSystem")
	sbs = root.get_node("SkillBoardSystem")
	ask = root.get_node("ActiveSkillSystem")
	ics = root.get_node("InputConfigSystem")
	_backup_user()
	_clean_user()
	await _setup_viewports()

	await _capture_1_camp_unified_pixel()
	await _capture_2_back_sling_sheath()
	await _capture_3_biomes_mechanics()
	await _capture_4_elites_mobs()
	await _capture_5_gameplay_ui()

	_restore_user()
	print("[CAP-PLAN-A] ALL 5 SCREENSHOTS CAPTURED OK")
	quit(0)
