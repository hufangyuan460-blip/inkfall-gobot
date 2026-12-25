extends "res://tests/capture_director.gd"
## Run --fixed-fps 60 with isolated APPDATA containing inkfall-review.
## No overlays, postprocessing or sprites added to the room. Only a zoom camera.
const DEST := "res://artifacts/screenshots/equipment/"
const STYLES := [
	["arm_ch1_stop_raincoat","boot_ch1_cloth_wraps","head_ch1_bamboo_hat","clk_ch1_tattered_cloak"],
	["arm_ch1_ink_heavy_armor","boot_ch1_iron_greaves","head_ch1_ink_crown","clk_ch1_ink_cloak"],
	["arm_ch1_cinnabar_wraps","boot_ch1_cinnabar_greaves","head_ch1_jade_crown","clk_ch1_cloud_cloak"],
]
const WEAPONS := ["wpn_ch1_nameless_sword","wpn_ch1_patrol_spear","wpn_ch1_warhammer",
	"wpn_ch1_xuanmo_greatsword","wpn_v9_crimson_dart"]
var data: Node


func _save(img: Image, name: String, scale: int) -> void:
	var copy := img.duplicate() as Image
	copy.resize(img.get_width()*scale, img.get_height()*scale, Image.INTERPOLATE_NEAREST)
	if copy.save_png(ProjectSettings.globalize_path(DEST + name + ".png")) != OK:
		push_error("Cannot write " + name)
		quit(3)


func _raw(label: String, count: int = 4) -> Image:
	await _frames(count)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	_save(img, "raw/" + label, 1)
	print("frame ", label, " ", hero.sprite.animation, " ", hero.sprite.frame)
	return img


func _triptych(images: Array[Image], filename: String) -> void:
	var sheet := Image.create(480,270,false,Image.FORMAT_RGBA8)
	for i in 3:
		sheet.blit_rect(images[i],Rect2i(160,0,160,270),Vector2i(i*160,0))
	_save(sheet,filename,3)


func _dress(index: int) -> void:
	for id in STYLES[index]:
		_equip(id,data.get_item(id).slot)


func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST+"raw"))
	seed(306)
	data = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	var input := root.get_node("InputConfigSystem")
	gs.start_new_journey()
	await _room("pro_03", 380)
	input.simulate_device_input("kb_mouse")
	gs.visited_rooms = {"pro_03": true}
	await _raw("single")
	for lore in data.get_lore_entries():
		gs.collected_lore_ids[lore.id] = true
	room.hud._on_lore_changed("")
	inv.add_item("ink_crystal",999999,true)
	gs.visited_rooms = {"pro_01":true,"pro_02":true,"pro_03":true}
	_save(await _raw("corridor",10),"01_hud",3)
	input.simulate_device_input("gamepad")
	await _raw("pad")
	input.simulate_device_input("kb_mouse")
	gs.start_new_journey()
	gs.prologue_cleared = true
	for id in data.get_chapter_room_ids("ch1"):
		gs.visited_rooms[id] = true
	await _room("ch1_02",500)
	await _raw("chapter")
	_dress(2)
	_equip("wpn_v9_crimson_hammer")
	_equip("trk_ch1_bridge_bell","trinket_0")
	_equip("trk_ch1_dragon_jade_pendant","trinket_1")
	for item in ["wpn_ch1_patrol_spear","wpn_ch1_bamboo_blade","wpn_ch1_bridge_remnant","wpn_v9_iron_hammer",
		"wpn_v9_crimson_dart","arm_ch1_night_vest","arm_ch1_ink_heavy_armor","arm_ch1_stop_raincoat",
		"arm_ch1_old_guard_armor","clk_ch1_cloud_cloak","clk_ch1_tattered_cloak","head_ch1_bamboo_hat",
		"head_ch1_jade_crown","head_ch1_ink_crown","boot_ch1_ink_treads","boot_ch1_iron_greaves",
		"boot_ch1_cinnabar_greaves","wpn_ch1_bell_greatsword","wpn_ch1_halberd","wpn_v9_frost_dart",
		"wpn_v9_breaker_hammer","wpn_ch1_frost_sword","wpn_v9_ink_dart","trk_ch1_cangqing_jade_ring",
		"trk_ch1_ink_jade_ring","trk_ch1_blank_tag","trk_ch1_bell_echo_charm","trk_ch1_ferry_lantern_jade"]:
		inv.add_item(item,1,true)
	room.inventory_panel.open_panel()
	await _frames(5)
	room.inventory_panel._focus_cell_or_first(4)
	_save(await _raw("bag"),"02_inventory",3)
	room.inventory_panel.close_panel()
	await _frames(3)
	for slot in ["armor","head","boots","cloak"]:
		inv.unequip_slot(slot,true)
	_equip("arm_ch1_grey_shirt","armor")
	for child in room.get_children():
		if child is CanvasLayer:
			child.visible = false
	var cam := Camera2D.new()
	room.add_child(cam)
	cam.zoom = Vector2(3,3)
	cam.global_position = hero.global_position + Vector2(-6,-31)
	cam.make_current()
	var blades: Array[Image] = []
	for id in WEAPONS:
		_equip(id)
		hero.set_facing(1)
		blades.append(await _raw(id))
		hero.set_facing(-1)
		await _raw(id + "_left")
	_triptych(blades,"03_mounts")
	hero.set_facing(1)
	var styles: Array[Image] = []
	for i in 3:
		_dress(i)
		_equip(WEAPONS[i])
		styles.append(await _raw("outfit%d" % i))
	_triptych(styles,"04_outfits")
	_key(KEY_D,true)
	await _raw("run",7)
	_key(KEY_D,false)
	_key(KEY_SPACE,true)
	await _frames(6)
	_key(KEY_SPACE,false)
	cam.global_position = hero.global_position + Vector2(0,-30)
	await _raw("jump",1)
	for i in 80:
		if hero.sprite.animation == &"fall":
			break
		await physics_frame
	cam.global_position = hero.global_position + Vector2(0,-30)
	await _raw("fall",1)
	await _frames(60)
	_equip(WEAPONS[0])
	_key(KEY_J,true)
	_key(KEY_J,false)
	await _frames(6)
	cam.global_position = hero.global_position + Vector2(6,-30)
	await _raw("swing",1)
	await _frames(15)
	await _raw("return",1)
	await _raw("seated",14)
	room.queue_free()
	# Drain the capture process' looping stream before the dummy mixer shuts down.
	for player in root.get_node("AudioManager").get_children():
		if player is AudioStreamPlayer:
			player.stop()
			player.stream = null
	await _frames(72)
	print("CAPTURE OK")
	quit()
