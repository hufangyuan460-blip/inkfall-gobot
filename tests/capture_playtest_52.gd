extends "res://tests/capture_t043_batch3.gd"

func snap(label: String) -> void:
	var image := await _grab()
	var path := OS.get_environment("APPDATA") + "/" + OS.get_environment("PHASE") + label + ".png"
	print(path, " ", image.get_size())
	assert(image.save_png(path) == OK)

func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		push_error("Run with an isolated inkfall-review APPDATA")
		quit(1)
		return
	seed(52)
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	AudioServer.set_bus_mute(0, true)
	await _open_room("pro_02")
	await _place_hero(420)
	await snap("hud")
	if OS.get_environment("HUD_ONLY") == "1":
		await _open_room("ch1_01")
		await _place_hero(926)
		await snap("near")
		for rid in dl.get_chapter_room_ids("ch1"):
			gs.visited_rooms[rid] = true
		for entry in dl.get_lore_entries():
			gs.collected_lore_ids[entry.id] = true
		gs.lore_collected.emit("")
		gs.set_ink_corruption_level(3, false)
		root.get_node("StoryToast").call("dismiss_all")
		await _place_hero(710)
		await _frames(20)
		await snap("explored")
		room.queue_free()
		await _frames(8)
		quit()
		return
	_equip_item("wpn_v9_breaker_hammer", "weapon")
	_equip_item("arm_ch1_grey_shirt", "armor")
	_equip_item("boot_ch1_cloth_wraps", "boots")
	await _frames(8)
	root.get_node("MasterySystem").call("add_mastery", "wpn_v9_breaker_hammer", 999)
	await _frames(22)
	await snap("mastery")
	root.get_node("StoryToast").call("dismiss_all")
	panel.call("open_panel")
	await _frames(8)
	await snap("bag")
	panel.call("close_panel")
	await _frames(8)
	await snap("idle")
	hero.set("combat_enabled", true)
	hero.set("controls_enabled", true)
	hero.call("_queue_attack", "normal", 1)
	for i in 36:
		await _frames(1)
		if hero.call("get_attack_phase") == "active":
			await snap("attack")
			break
	await _open_room("ch1_01")
	await _place_hero(894)
	await snap("gate")
	await _place_hero(926)
	await snap("near")
	room.queue_free()
	await _frames(8)
	quit()
