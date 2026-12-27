extends SceneTree
## T-044 evidence captures (1440x810 real engine frames, isolated inkfall-review APPDATA):
##   artifacts/screenshots/t044-portals-coverage.png  — 4x4 matrix: all 11 exits incl. BellPassage sample,
##       up/down/left/secret, sluice/ink-vault locked+unlocked, synthetic right mirror open/sealed,
##       and an untouched paired warp stele comparison.
##   artifacts/screenshots/t044-wearables-coverage.png — 3x6 matrix: all 17 garments equipped in bag
##       (left slot icon+name / right grid same icon / 2x preview) + approved grey robe live reference.
##   artifacts/screenshots/t044-wearables-motion.png  — 4x3 matrix: 6 armors live idle + left facing,
##       run, jump, attack1/attack2, parry live fit representatives.
## Run:
##   Godot_v4.8-stable_win64_console.exe --fixed-fps 60 --resolution 1440x810 --path . --script res://tests/capture_t044.gd

const DEST := "res://artifacts/screenshots/"
const CELL_W := 1440
const CELL_H := 810
const ARMORS: Array[String] = [
	"arm_ch1_grey_shirt", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
	"arm_ch1_stop_raincoat", "arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps",
]
const ALL_GARMENTS: Array[String] = [
	"arm_ch1_grey_shirt", "arm_ch1_night_vest", "arm_ch1_old_guard_armor",
	"arm_ch1_stop_raincoat", "arm_ch1_ink_heavy_armor", "arm_ch1_cinnabar_wraps",
	"boot_ch1_cloth_wraps", "boot_ch1_ink_treads", "boot_ch1_iron_greaves", "boot_ch1_cinnabar_greaves",
	"head_ch1_cloth_band", "head_ch1_bamboo_hat", "head_ch1_ink_crown", "head_ch1_jade_crown",
	"clk_ch1_tattered_cloak", "clk_ch1_ink_cloak", "clk_ch1_cloud_cloak",
]
const PORTAL_CELLS: Array = [
	{"room": "ch1_01", "exit": "ch1_01_to_bell_corridor"},
	{"room": "ch1_02", "exit": "ch1_02_to_sword_grave"},
	{"room": "ch1_08_dry_well_cavern", "exit": "ch1_08_back_to_ch1_02"},
	{"room": "ch1_10_sunken_reed_marsh", "exit": "ch1_10_back_to_ch1_03"},
	{"room": "ch1_05_broken_bell_corridor", "exit": "ch1_05_back_to_ch1_01"},
	{"room": "ch1_02", "exit": "ch1_02_to_dry_well"},
	{"room": "ch1_07_sword_grave", "exit": "ch1_07_back_to_ch1_02"},
	{"room": "ch1_03", "exit": "ch1_03_to_reed_marsh"},
	{"room": "ch1_13_ink_vault_sanctum", "exit": "ch1_13_back_to_ch1_12"},
	{"room": "ch1_08_dry_well_cavern", "exit": "ch1_08_to_sluice_chamber", "locked": true},
	{"room": "ch1_08_dry_well_cavern", "exit": "ch1_08_to_sluice_chamber", "unlock": true},
	{"room": "ch1_12_bridge_outpost", "exit": "ch1_12_to_ink_vault", "locked": true},
	{"room": "ch1_12_bridge_outpost", "exit": "ch1_12_to_ink_vault", "unlock": true},
	{"room": "ch1_05_broken_bell_corridor", "synthetic_right": true, "open": true},
	{"room": "ch1_05_broken_bell_corridor", "synthetic_right": true, "open": false},
	{"room": "ch1_01", "warp_stele": true},
]

var gs: Node
var dl: Node
var inv: Node
var router: Node
var room: Node
var hero: Node
var panel: Node
var toast: Node
var items: Dictionary = {}
var motion_cam: Camera2D = null
var last_capture_pose: String = ""


func _initialize() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _grab() -> Image:
	for _i in 3:
		if motion_cam != null and hero != null and is_instance_valid(hero):
			motion_cam.global_position = hero.global_position + Vector2(-6.0, -28.0)
		await process_frame
	if motion_cam != null and hero != null and is_instance_valid(hero):
		motion_cam.global_position = hero.global_position + Vector2(-6.0, -28.0)
	await RenderingServer.frame_post_draw
	if motion_cam != null:
		last_capture_pose = str(hero.get("sprite").get("animation"))
	var im: Image = root.get_texture().get_image()
	im.convert(Image.FORMAT_RGBA8)
	return im


func _save_png(img: Image, filename: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(DEST + filename)
	if img.save_png(abs_p) != OK:
		push_error("Failed to save " + abs_p)
		quit(3)


func _make_grid(cells: Array, cols: int, rows: int, filename: String) -> void:
	if cells.size() != cols * rows:
		push_error("grid cell mismatch %d != %d for %s" % [cells.size(), cols * rows, filename])
		quit(5)
		return
	var sheet: Image = Image.create(CELL_W * cols, CELL_H * rows, false, Image.FORMAT_RGBA8)
	for i in range(cells.size()):
		sheet.blit_rect(cells[i] as Image, Rect2i(0, 0, CELL_W, CELL_H), Vector2i((i % cols) * CELL_W, (i / cols) * CELL_H))
	_save_png(sheet, filename)
	print("SAVED ", filename, " ", sheet.get_size(), " cells=", cells.size())


func _key(code: Key, down: bool) -> void:
	var e: InputEventKey = InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _open_room(room_id: String, prereq: String = "", fresh: bool = true) -> Node:
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(4)
	room = null
	if fresh:
		gs.call("start_new_journey")
	gs.set("prologue_cleared", true)
	if not prereq.is_empty():
		gs.call("mark_world_consumed", prereq, false)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	gs.set_boss_fight_active(false)
	var rd: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scn_path: String = "res://scenes/camp/CampScene.tscn" if bool(rd.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	var packed: PackedScene = load(scn_path) as PackedScene
	room = packed.instantiate()
	root.add_child(room)
	await _frames(8)
	gs.call("reset_all_time_scale_and_pause", "t044_capture")
	Engine.time_scale = 1.0
	hero = room.get("player") as Node
	panel = room.get("inventory_panel") as Node
	toast.call("dismiss_all")
	for n in get_nodes_in_group("enemies"):
		if is_instance_valid(n):
			n.queue_free()
	if room.get("active_boss") != null and is_instance_valid(room.get("active_boss")):
		(room.get("active_boss") as Node).queue_free()
		room.set("active_boss", null)
	gs.set_boss_fight_active(false)
	await _frames(3)
	return room


func _place_hero(x: float, facing: int = 1, controls: bool = false) -> void:
	if hero == null:
		return
	hero.global_position = Vector2(x, 230.0)
	hero.set("velocity", Vector2.ZERO)
	hero.call("set_facing", facing)
	hero.set("controls_enabled", controls)
	hero.set("combat_enabled", controls)
	await _frames(3)
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	await _frames(3)


func _find_portal(exit_id: String) -> Node:
	for pt in (room.call("get_room_portals") as Array):
		if str(pt.get("exit_id")) == exit_id:
			return pt as Node
	return null


func _capture_portal(cfg: Dictionary) -> Image:
	var rid: String = str(cfg.get("room", ""))
	var prereq: String = ""
	if bool(cfg.get("unlock", false)):
		var exp_list: Array = _expected_exits(rid)
		for ev in exp_list:
			if str((ev as Dictionary).get("id", "")) == str(cfg.get("exit", "")):
				prereq = str((ev as Dictionary).get("requires_consumed_id", ""))
	await _open_room(rid, prereq, true)
	var rw: float = maxf(480.0, float(room.get("room_width")))
	if bool(cfg.get("synthetic_right", false)):
		# Temporary data-driven right exit in a real room (map has no right exit in rooms.json).
		var portal_script: GDScript = load("res://scripts/world/RoomExitPortal.gd") as GDScript
		var sp: Node2D = portal_script.new() as Node2D
		sp.name = "SyntheticRightPortal"
		var open_state: bool = bool(cfg.get("open", true))
		sp.call("configure", {
			"id": "t044_synthetic_right",
			"x": 650.0, "y": 230.0,
			"target_room": "ch1_03", "target_spawn": "default",
			"direction": "right", "label": "试炼幽径",
			"requires_consumed_id": "" if open_state else "mechanic:t044:right_demo_lock",
			"locked_hint": "前路受阻",
		})
		room.add_child(sp)
		await _frames(4)
		sp.call("set_player_near", true)
		await _place_hero(614.0, 1, false)
		await _frames(4)
		return await _grab()
	if bool(cfg.get("warp_stele", false)):
		var warps: Array = room.get("paired_warp_points") as Array
		if warps.is_empty():
			push_error("no paired warp point in " + rid)
			quit(4)
			return await _grab()
		var wp: Node2D = warps[0] as Node2D
		var wx: float = wp.global_position.x
		var side: float = 1.0 if wx < 240.0 else -1.0
		await _place_hero(clampf(wx + side * 34.0, 50.0, rw - 50.0), -int(side), false)
		await _frames(4)
		return await _grab()
	var portal: Node = _find_portal(str(cfg.get("exit", "")))
	if portal == null:
		push_error("portal not found %s %s" % [rid, str(cfg.get("exit", ""))])
		quit(4)
		return await _grab()
	var direction: String = str(portal.get("direction"))
	var px: float = (portal as Node2D).position.x
	var side2: float = 1.0 if px < 240.0 else -1.0
	if direction == "left" or direction == "secret":
		side2 = 1.0
	elif direction == "right":
		side2 = -1.0
	var hx: float = clampf(px + side2 * 36.0, 50.0, rw - 50.0)
	await _place_hero(hx, -int(side2), false)
	await _frames(4)
	var img: Image = await _grab()
	print("portal cell ", rid, " ", str(portal.get("exit_id")), " dir=", direction, " unlocked=", portal.call("is_unlocked"),
		" hint=", (portal.get("_hint_label") as Label).text)
	return img


func _expected_exits(rid: String) -> Array:
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	for rv in (doc.get("rooms", []) as Array):
		var r: Dictionary = rv as Dictionary
		if str(r.get("id", "")) == rid:
			return r.get("exits", []) as Array
	return []


func _capture_portals_coverage() -> void:
	var cells: Array = []
	for cfg in PORTAL_CELLS:
		cells.append(await _capture_portal(cfg as Dictionary))
	_make_grid(cells, 4, 4, "t044-portals-coverage.png")


func _bag_cell(item_id: String, reference_live: bool = false) -> Image:
	if room == null or not is_instance_valid(room):
		await _open_room("camp_temple", "", true)
	# drive from clean inventory on a single camp room; reset per item
	inv.call("reset_for_new_journey")
	await _frames(1)
	var def: Dictionary = items[item_id] as Dictionary
	var slot: String = str(def.get("slot", ""))
	# one worn, one same-ID spare in the bag grid (icon same-source check)
	var uids: Array = inv.call("add_item", item_id, 2, true) as Array
	if uids.is_empty():
		push_error("add_item failed " + item_id)
		quit(5)
		return await _grab()
	inv.call("equip_instance", str(uids[0]), slot, true)
	if reference_live and item_id == "arm_ch1_grey_shirt":
		var wuids: Array = inv.call("add_item", "wpn_v9_breaker_hammer", 1, true) as Array
		if not wuids.is_empty():
			inv.call("equip_instance", str(wuids[0]), "weapon", true)
	await _frames(3)
	hero.call("set_facing", 1)
	panel.call("open_panel")
	await _frames(5)
	panel.call("_refresh_equipped_preview")
	await _frames(4)
	var img: Image = await _grab()
	panel.call("close_panel", true)
	await _frames(2)
	print("bag cell ", item_id, " slot=", slot, " sheet=", str((hero.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}).get(slot, "")))
	return img


func _capture_wearables_coverage() -> void:
	await _open_room("camp_temple", "", true)
	var cells: Array = []
	for iid in ALL_GARMENTS:
		cells.append(await _bag_cell(iid))
	# 18th cell: approved grey robe live sample reference (bag cell uses same approved sheet).
	cells.append(await _bag_cell("arm_ch1_grey_shirt", true))
	_make_grid(cells, 3, 6, "t044-wearables-coverage.png")


func _prep_live(armor_id: String) -> void:
	inv.call("reset_for_new_journey")
	await _frames(1)
	var uids: Array = inv.call("add_item", armor_id, 1, true) as Array
	if not uids.is_empty():
		inv.call("equip_instance", str(uids[0]), "armor", true)
	toast.call("dismiss_all")
	await _frames(2)
	hero.set("controls_enabled", false)
	hero.set("combat_enabled", false)
	hero.call("set_facing", 1)
	await _place_hero(520.0, 1, false)
	await _frames(2)


func _live_idle(armor_id: String, facing: int) -> Image:
	await _prep_live(armor_id)
	hero.call("set_facing", facing)
	await _frames(6)
	return await _grab()


func _live_run(armor_id: String, facing: int) -> Image:
	await _prep_live(armor_id)
	hero.set("controls_enabled", true)
	hero.set("combat_enabled", true)
	hero.call("set_facing", facing)
	await _place_hero(420.0 if facing > 0 else 560.0, facing, true)
	_key(KEY_D if facing > 0 else KEY_A, true)
	await _frames(12)
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	var img: Image = await _grab()
	_key(KEY_D if facing > 0 else KEY_A, false)
	await _frames(3)
	print("motion run ", armor_id, " anim=", hero.get("sprite").get("animation"))
	return img


func _live_jump(armor_id: String) -> Image:
	await _prep_live(armor_id)
	hero.set("controls_enabled", true)
	hero.set("combat_enabled", true)
	hero.call("set_facing", 1)
	await _place_hero(520.0, 1, true)
	_key(KEY_SPACE, true)
	await _frames(2)
	_key(KEY_SPACE, false)
	for _i in 14:
		await physics_frame
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	var img: Image = await _grab()
	print("motion jump ", armor_id, " anim=", hero.get("sprite").get("animation"), " y=", hero.global_position.y)
	return img


func _live_attack(armor_id: String, want_anim: String) -> Image:
	await _prep_live(armor_id)
	hero.set("controls_enabled", true)
	hero.set("combat_enabled", true)
	hero.call("set_facing", 1)
	await _place_hero(520.0, 1, true)
	var captured: Image = null
	for attempt in 4:
		hero.call("_queue_attack", "light", 1)
		var seen_active: bool = false
		for _i in 45:
			await physics_frame
			if str(hero.call("get_attack_phase")) == "active":
				seen_active = true
				if str(hero.get("sprite").get("animation")) == want_anim and captured == null:
					if room.has_method("_snap_camera_to_player"):
						room.call("_snap_camera_to_player")
					captured = await _grab()
					break
			if seen_active and str(hero.call("get_attack_phase")) == "none":
				break
		if captured != null:
			break
		# let recovery finish before next combo step
		for _j in 20:
			await physics_frame
			if str(hero.call("get_attack_phase")) == "none":
				break
	if captured == null:
		captured = await _grab()
	print("motion attack ", armor_id, " want=", want_anim, " got=", hero.get("sprite").get("animation"))
	return captured


func _live_parry(armor_id: String) -> Image:
	await _prep_live(armor_id)
	hero.set("controls_enabled", true)
	hero.set("combat_enabled", true)
	hero.call("set_facing", 1)
	await _place_hero(520.0, 1, true)
	hero.call("start_parry")
	await _frames(2)
	if room.has_method("_snap_camera_to_player"):
		room.call("_snap_camera_to_player")
	var img: Image = await _grab()
	print("motion parry ", armor_id, " anim=", hero.get("sprite").get("animation"), " phase=", hero.get("parry_phase"))
	return img


func _start_motion_camera() -> void:
	await _open_room("ch1_02", "", true)
	motion_cam = Camera2D.new()
	motion_cam.name = "T044MotionCam"
	motion_cam.zoom = Vector2(2.0, 2.0)
	room.add_child(motion_cam)
	motion_cam.global_position = (hero as Node2D).global_position + Vector2(-6.0, -28.0)
	motion_cam.make_current()


func _capture_wearables_motion() -> void:
	await _start_motion_camera()
	var cells: Array = []
	# Row 1: all four front armors standing idle right (last two rows continue the 6 armors).
	cells.append(await _live_idle(ARMORS[0], 1))
	cells.append(await _live_idle(ARMORS[1], 1))
	cells.append(await _live_idle(ARMORS[2], 1))
	cells.append(await _live_idle(ARMORS[3], 1))
	# Row 2: remaining two armors + left-facing grey reference + run representative.
	cells.append(await _live_idle(ARMORS[4], 1))
	cells.append(await _live_idle(ARMORS[5], 1))
	cells.append(await _live_idle(ARMORS[0], -1))
	cells.append(await _live_run(ARMORS[3], 1))
	# Row 3: jump + attack1 + attack2 + parry representatives across the promoted armors.
	cells.append(await _live_jump(ARMORS[2]))
	cells.append(await _live_attack(ARMORS[4], "attack1"))
	cells.append(await _live_attack(ARMORS[5], "attack2"))
	cells.append(await _live_parry(ARMORS[0]))
	_make_grid(cells, 4, 3, "t044-wearables-motion.png")
	motion_cam = null


# Keep the four poses on the same camera for each outfit. Start from a
# fresh room so the previous row's parry can't turn the next idle into a guard.
func _capture_fit_checks() -> void:
	var sheet := Image.create(4 * 480, 3 * 460, false, Image.FORMAT_RGBA8)
	for i in ARMORS.size():
		await _start_motion_camera()
		var id := ARMORS[i]
		for col in 4:
			var shot: Image
			var expected: String = ["idle", "run", "attack1", "parry"][col]
			match col:
				0: shot = await _live_idle(id, 1)
				1: shot = await _live_run(id, 1)
				2: shot = await _live_attack(id, "attack1")
				3: shot = await _live_parry(id)
			if last_capture_pose != expected:
				push_error("%s expected %s, captured %s" % [id, expected, last_capture_pose])
				quit(6)
				return
			sheet.blit_rect(shot, Rect2i(520, 175, 480, 460), Vector2i(col * 480, (i % 3) * 460))
		motion_cam = null
		if i % 3 == 2:
			_save_png(sheet, "t044-fit-%d.png" % (1 + i / 3))


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("capture_t044.gd needs a display")
		quit(2)
		return
	if not OS.get_user_data_dir().contains("inkfall-review"):
		push_error("Run capture_t044.gd with isolated inkfall-review APPDATA")
		quit(2)
		return
	seed(440)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	router = root.get_node("SceneRouter")
	toast = root.get_node("StoryToast")
	AudioServer.set_bus_mute(0, true)
	root.get_node("InputConfigSystem").call("simulate_device_input", "kb_mouse")
	for iv in (JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary).get("items", []):
		var it: Dictionary = iv as Dictionary
		items[str(it.get("id", ""))] = it
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	await _capture_portals_coverage()
	await _capture_wearables_coverage()
	await _capture_wearables_motion()
	await _capture_fit_checks()
	if room != null and is_instance_valid(room):
		room.queue_free()
		await _frames(6)
	print("T-044 CAPTURE OK")
	quit(0)
