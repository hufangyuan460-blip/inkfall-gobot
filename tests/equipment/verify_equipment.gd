extends "res://tests/director/verify_director.gd"
## Run isolated with --fixed-fps 60. Inspect texture alpha and rendered transforms,
## independently of the pose diagnostics on Player.
const TILT := {"sword": 43, "spear": 45, "hammer": 38, "greatsword": 45, "ranged_dart": 41}
const LAYERS := {"armor":"ArmorLayer","cloak":"CapeLayer","boots":"BootsLayer","head":"HeadAccLayer"}


func _verify_axis(item: Dictionary) -> void:
	var art: Sprite2D = hero.back_weapon_sprite
	var image := art.texture.get_image()
	var pivot := Vector2i(item.pixel_grip_pivot_px[0], item.pixel_grip_pivot_px[1])
	var left := 0
	var right := image.get_width()-1
	while left < pivot.x and image.get_pixel(left, pivot.y).a8 == 0:
		left += 1
	while right > pivot.x and image.get_pixel(right,pivot.y).a8 == 0:
		right -= 1
	var kind: String = item.weapon_type
	var valid := image.get_pixelv(pivot).a8 == 255 and left < pivot.x and right > pivot.x
	var prev := Vector2.ZERO
	var mount: Dictionary = hero.get_weapon_template().mount
	valid = valid and mount.grip_pivot == item.pixel_grip_pivot_px and mount.back_scale == 1
	for dir in [1,-1]:
		hero.set_facing(dir)
		hero._update_weapon_mount_passive()
		var a := art.to_global(art.offset + Vector2(left,pivot.y))
		var b := art.to_global(art.offset + Vector2(right,pivot.y))
		var grip := art.to_global(art.offset + Vector2(pivot))
		var axis := (b-a).normalized()
		var dy := -1 if kind == "spear" else 1
		valid = valid and art.visible and not hero.weapon_sprite.visible and art.texture == hero.weapon_sprite.texture
		valid = valid and grip.distance_to(hero.get_back_socket_global_pos()) < 0.5 and absf(rad_to_deg(acos(absf(axis.y))) - TILT[kind]) < 0.05
		valid = valid and axis.x*dir*dy < -0.55 and axis.y*dy > 0.65
		if kind == "spear":
			valid = valid and b.y < hero.global_position.y-54 and a.y > hero.global_position.y-18
		elif kind == "ranged_dart":
			valid = valid and absf(grip.y-hero.global_position.y+28) <= 2
		else:
			valid = valid and (a.x-hero.global_position.x)*dir > 9 and a.y < hero.global_position.y-46
			if kind=="greatsword":
				valid = valid and art.global_transform.basis_xform(Vector2.DOWN).x*dir < -0.6
		var v: Vector2 = b-hero.global_position
		if dir==-1:
			valid = valid and prev.distance_to(Vector2(-v.x,v.y)) < 0.05
		prev=v
	_check(valid, "opaque endpoints mirror and grip " + item.id)


func _inventory() -> void:
	var seen := {}
	var panel: Node = room.inventory_panel
	var defs: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")).items
	for item in defs:
		if item.category != "equipment":
			continue
		var target: String = "trinket_0" if item.slot == "trinket" else item.slot
		_equip(item.id,target)
		if item.slot == "weapon":
			_verify_axis(item)
		panel.open_panel()
		await _frames(2)
		var cell: Control = panel._equip_slots[target]
		var texture := IconLibrary.get_item_icon(item.id)
		var valid: bool = texture != null and cell._icon.visible and cell._icon.texture == texture and not seen.has(item.icon_path)
		seen[item.icon_path] = true
		if item.slot != "trinket":
			valid = valid and cell._label.visible and cell._label.text == item.name and cell.get_global_rect().encloses(cell._label.get_global_rect())
			var node_name: String = LAYERS.get(item.slot,"BackWeaponSprite")
			var sample := panel._doll_tex.get_node(node_name) as Sprite2D
			if item.slot == "weapon":
				valid = valid and sample.texture == hero.back_weapon_sprite.texture
			else:
				var layer := hero.get_node("PaperDoll/"+node_name) as AnimatedSprite2D
				valid = valid and sample.texture == layer.sprite_frames.get_frame_texture("idle",0)
		var grid: Control = panel._grid_cells[0]
		valid = valid and grid._icon.texture == IconLibrary.get_item_icon(grid.entry.item_id)
		_check(valid,"independent icon and fitted slot "+item.id)
		panel.close_panel()
		await _frames(1)
	_check(seen.size()==53,"all 53 equipment IDs")


func _hud() -> void:
	var hud: Node = room.hud
	var mm: Node = hud.get_minimap()
	gs.visited_rooms = {gs.current_room_id:true}
	var one: Rect2 = mm.get_room_node(gs.current_room_id).rect
	_check(one.size.x >= 90 and absf(one.get_center().x-52)<1,"one room fills and centers")
	for id in root.get_node("DataLoader").get_chapter_room_ids("ch1"):
		gs.visited_rooms[id] = true
	var nodes: Array = mm.get_room_nodes()
	var bounds := Rect2()
	var inside := nodes.size()==14
	for model in nodes:
		var rect: Rect2 = model.rect
		inside = inside and Rect2(4,16,96,36).encloses(rect)
		bounds = bounds.merge(rect) if bounds.has_area() else rect
	_check(inside and bounds.size.x >= 90 and bounds.size.y >= 28 and bounds.get_center().x == 52,"14 rooms fitted")
	var lore: Label = hud._lore_label
	var font := lore.get_theme_font("font")
	_check(font.get_string_size("15/15",HORIZONTAL_ALIGNMENT_LEFT,-1,12).x <= lore.size.x and not lore.get_rect().intersects(hud._loot_icon.get_rect()),"15/15 fits before bag icon")
	for n in [999999,1000000,99999999,2147483647]:
		_check(font.get_string_size(hud.compact_count(n),HORIZONTAL_ALIGNMENT_LEFT,-1,12).x <= hud._loot_label.size.x,"count %d fits" % n)
	for device in ["kb_mouse","gamepad"]:
		root.get_node("InputConfigSystem").simulate_device_input(device)
		await _frames(2)
		_check(not hud._mute_icon.get_rect().intersects(hud._mute_label.get_rect()) and hud._gourd_keycap_label.text == ("H" if device=="kb_mouse" else "D↓"),device+" hints")


func _run() -> void:
	if not OS.get_user_data_dir().contains("inkfall-review"):
		quit(2)
		return
	gs = root.get_node("GameState")
	inv = root.get_node("InventorySystem")
	gs.start_new_journey()
	gs.prologue_cleared = true
	await _room("ch1_02",500)
	var names := []
	for node in hero.get_node("PaperDoll").get_children():
		names.append(str(node.name))
	_check(names == ["BackEquipLayer","CapeLayer","BaseBodyLayer","BootsLayer","ArmorLayer","HeadAccLayer","WeaponHandLayer"],"seven layer skeleton")
	var ys := {}
	for tick in 48:
		await process_frame
		ys[hero.back_socket.position.y] = true
	_check(ys.size() >= 2,"idle breathing moves back mount")
	await _hud()
	await _inventory()
	room.queue_free()
	await _frames(8)
	print("EQUIPMENT ",passes," passed, ",failures," failed")
	quit(1 if failures else 0)