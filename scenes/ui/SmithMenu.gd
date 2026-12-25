extends CanvasLayer
class_name SmithMenu
## 营地「失名铸匠」交互面板（E 打开，自动暂停）：
## - 墨晶强化：每件装备 +1~+5，每级 +12% 基础属性，逐级消耗墨晶/残墨晶/渊墨玄丹；
## - 钥匙 3 合 1 合炼（复用 LootChestSystem 正式接口）；
## - 分解凡品（复用 InventorySystem.dismantle_common_equipment）与单件分解。

signal menu_opened()
signal menu_closed()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.74)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.97)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

var _backdrop: ColorRect
var _resource_label: Label
var _equip_vbox: VBoxContainer
var _key_row: HBoxContainer
var _status_label: Label
var _selected_uid: String = ""
var _btn_close: Button = null
var _restore_focus_key: String = ""
var _enhance_in_progress: bool = false
var _reforge_uid: String = ""
var _locked_affix_index: int = -1
var _btn_reforge_select: Button = null
var _affix_lock_vbox: VBoxContainer = null
var _btn_reforge_execute: Button = null
var _btn_shard_craft: Button = null


func _ready() -> void:
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	InventorySystem.inventory_updated.connect(_on_inventory_updated)


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if InventorySystem.inventory_updated.is_connected(_on_inventory_updated):
		InventorySystem.inventory_updated.disconnect(_on_inventory_updated)


func _on_inventory_updated() -> void:
	if is_open() and not _enhance_in_progress:
		refresh()


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_menu() -> void:
	if is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("smith_menu_open")
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()
	menu_opened.emit()
	_focus_smith_default.call_deferred()


func _focus_smith_default() -> void:
	if not is_open():
		return
	for c in _equip_vbox.get_children():
		if c is Button and (c as Button).is_visible_in_tree() and not c.is_queued_for_deletion():
			(c as Button).grab_focus()
			return
	if _btn_close != null:
		_btn_close.grab_focus()


## LB/RB：在墨晶淬兵列表按钮间循环焦点
func cycle_tab(dir: int) -> void:
	if not is_open():
		return
	var btns: Array[Button] = []
	for c in _equip_vbox.get_children():
		if c is Button and not c.is_queued_for_deletion():
			btns.append(c as Button)
	if btns.is_empty():
		return
	var cur: int = btns.find(get_viewport().gui_get_focus_owner() as Button)
	cur = posmod(cur + (1 if dir >= 0 else -1), btns.size()) if cur >= 0 else 0
	btns[cur].grab_focus()
	AudioManager.play_sfx("ui_click", 0.04)


func close_menu() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("smith_menu_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	menu_closed.emit()


func _style(bg: Color, border: Color, pad: float = 4.0) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad
	sb.content_margin_bottom = pad
	return sb


func _icon_rect(tex: Texture2D, sz: float = 20.0) -> TextureRect:
	var tr: TextureRect = TextureRect.new()
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = tex
	return tr


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "SmithBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "SmithFrame"
	frame.position = Vector2(18.0, 12.0)
	frame.size = Vector2(444.0, 246.0)
	UiThemeFactory.apply_panel(frame, "panel")
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	frame.add_child(root_v)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)
	var icon: TextureRect = _icon_rect(load("res://assets/sprites/bosses_npcs/npc_blacksmith.png"), 24.0)
	header.add_child(icon)
	var title: Label = Label.new()
	title.text = "失名铸匠 · 炉火尚温"
	title.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(title)
	_resource_label = Label.new()
	_resource_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resource_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.84, 0.95))
	root_v.add_child(_resource_label)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var btn_close: Button = Button.new()
	btn_close.name = "SmithCloseButton"
	btn_close.text = "离开 [Esc]"
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_menu)
	header.add_child(btn_close)
	_btn_close = btn_close

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root_v.add_child(body)

	# 左栏：强化列表
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_panel(left_panel, "inset")
	body.add_child(left_panel)
	var left_v: VBoxContainer = VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 3)
	left_panel.add_child(left_v)
	var eh: Label = Label.new()
	eh.text = "淬兵 +1~+5 · 每级基础属性 +12%"
	eh.add_theme_color_override("font_color", COLOR_AMBER)
	left_v.add_child(eh)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(scroll)
	_equip_vbox = VBoxContainer.new()
	_equip_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_vbox.add_theme_constant_override("separation", 2)
	scroll.add_child(_equip_vbox)

	# 右栏（可滚动）：残页摹写 + 钥匙合炼/碎片合炼 + 分解 + 状态
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(194.0, 0.0)
	UiThemeFactory.apply_panel(right_panel, "inset")
	body.add_child(right_panel)
	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.follow_focus = true
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_panel.add_child(right_scroll)
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 3)
	right_scroll.add_child(right_v)

	var rh: Label = Label.new()
	rh.text = "二、残页摹写（锁1词条重洗）"
	rh.add_theme_color_override("font_color", COLOR_AMBER)
	right_v.add_child(rh)

	_btn_reforge_select = Button.new()
	_btn_reforge_select.name = "SmithReforgeSelectBtn"
	_btn_reforge_select.text = "切换摹写装备"
	_btn_reforge_select.custom_minimum_size = Vector2(0.0, 17.0)
	_btn_reforge_select.focus_mode = Control.FOCUS_ALL
	_btn_reforge_select.pressed.connect(func() -> void: cycle_reforge_equipment(1))
	right_v.add_child(_btn_reforge_select)

	_affix_lock_vbox = VBoxContainer.new()
	_affix_lock_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_affix_lock_vbox.add_theme_constant_override("separation", 2)
	right_v.add_child(_affix_lock_vbox)

	_btn_reforge_execute = Button.new()
	_btn_reforge_execute.name = "SmithReforgeExecuteBtn"
	_btn_reforge_execute.text = "摹写重洗"
	_btn_reforge_execute.custom_minimum_size = Vector2(0.0, 18.0)
	_btn_reforge_execute.focus_mode = Control.FOCUS_ALL
	_btn_reforge_execute.pressed.connect(func() -> void: reforge_locked_current())
	right_v.add_child(_btn_reforge_execute)

	var kh: Label = Label.new()
	kh.text = "三、钥匙 3 合 1 / 赤印碎片"
	kh.add_theme_color_override("font_color", COLOR_AMBER)
	right_v.add_child(kh)
	_key_row = HBoxContainer.new()
	_key_row.add_theme_constant_override("separation", 3)
	right_v.add_child(_key_row)

	_btn_shard_craft = Button.new()
	_btn_shard_craft.name = "SmithShardCraftBtn"
	_btn_shard_craft.text = "3 赤印碎片 → 1 赤印钥"
	_btn_shard_craft.custom_minimum_size = Vector2(0.0, 17.0)
	_btn_shard_craft.focus_mode = Control.FOCUS_ALL
	_btn_shard_craft.pressed.connect(func() -> void: craft_key_from_shards())
	right_v.add_child(_btn_shard_craft)

	var dh: Label = Label.new()
	dh.text = "四、分解凡品换墨晶"
	dh.add_theme_color_override("font_color", COLOR_AMBER)
	right_v.add_child(dh)

	var btn_dismantle: Button = Button.new()
	btn_dismantle.name = "SmithDismantleButton"
	btn_dismantle.text = "一键分解凡品（未锁定）"
	btn_dismantle.custom_minimum_size = Vector2(0.0, 18.0)
	btn_dismantle.focus_mode = Control.FOCUS_ALL
	btn_dismantle.pressed.connect(func() -> void:
		dismantle_commons()
	)
	right_v.add_child(btn_dismantle)

	var tip: Label = Label.new()
	tip.name = "SmithLoreTip"
	tip.text = "「残铁回炉，去芜存菁。」\n「墨晶给我，我替你把旧兵再淬一层。」"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", Color(0.68, 0.76, 0.78, 0.88))
	right_v.add_child(tip)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.custom_minimum_size.y = 14
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.58, 0.95))
	root_v.add_child(_status_label)
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


func _set_status(txt: String) -> void:
	if _status_label != null:
		_status_label.text = txt


func refresh() -> void:
	if _equip_vbox == null:
		return
	_resource_label.text = "残墨晶 %d · 残墨玉片 %d · 渊墨玄丹 %d · 赤印碎片 %d" % [
		int(InventorySystem.get_stack_count("ink_crystal")),
		int(InventorySystem.get_stack_count("ink_jade_shard")),
		int(InventorySystem.get_stack_count("abyss_ink_core")),
		int(InventorySystem.get_stack_count("key_seal_shard")),
	]
	var keep_focus_key: String = _restore_focus_key
	if keep_focus_key.is_empty():
		keep_focus_key = _capture_focus_key()
	_restore_focus_key = ""
	for c in _equip_vbox.get_children():
		c.queue_free()
	var uids: Array[String] = InventorySystem.get_all_equipment_uids()
	var max_lvl: int = DataLoader.get_enhance_max_level()
	for uid in uids:
		var inst: Dictionary = InventorySystem.get_equipment_instance(uid)
		if inst.is_empty():
			continue
		var iid: String = str(inst.get("item_id", ""))
		var def: Dictionary = DataLoader.get_item(iid)
		var lvl: int = InventorySystem.get_instance_enhance_level(uid)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.add_child(_icon_rect(IconLibrary.get_item_icon(iid), 18.0))
		var eq_mark: String = " [穿]" if InventorySystem.is_instance_equipped(uid) else ""
		var name_lbl: Label = Label.new()
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		row.add_child(info)
		name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name_lbl.text = "%s +%d%s" % [str(def.get("name", iid)), lvl, eq_mark]
		name_lbl.add_theme_color_override("font_color", COLOR_AMBER if lvl > 0 else COLOR_PAPER_WHITE)
		info.add_child(name_lbl)

		var cost: Dictionary = InventorySystem.get_enhance_cost(uid)
		var cost_txt: String = "已满 +%d" % max_lvl if cost.is_empty() else _format_cost(cost)
		var cl: Label = Label.new()
		cl.text = cost_txt
		cl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.82, 0.90))
		cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(cl)

		var btn: Button = new_enhance_button(uid, lvl, max_lvl)
		row.add_child(btn)
		_equip_vbox.add_child(row)

	# 钥匙合炼按钮
	for c in _key_row.get_children():
		c.queue_free()
	for rec in DataLoader.get_key_recipes():
		var from_k: String = str(rec.get("from_key", ""))
		var to_k: String = str(rec.get("to_key", ""))
		var vb: VBoxContainer = VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		var icons: HBoxContainer = HBoxContainer.new()
		icons.add_theme_constant_override("separation", 1)
		icons.add_child(_icon_rect(IconLibrary.get_key_icon(from_k), 16.0))
		icons.add_child(_icon_rect(IconLibrary.get_key_icon(to_k), 16.0))
		vb.add_child(icons)
		var b: Button = Button.new()
		b.name = "SmithKeyCraft_%s" % from_k
		b.text = "%d合1" % int(rec.get("from_count", 3))
		b.custom_minimum_size = Vector2(0.0, 15.0)
		b.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_button(b, "tab")
		b.pressed.connect(func() -> void: craft_key(from_k))
		vb.add_child(b)
		_key_row.add_child(vb)
	if _btn_shard_craft != null:
		var shards_n: int = int(InventorySystem.get_stack_count("key_seal_shard"))
		_btn_shard_craft.text = "碎片合赤印钥（%d/3）" % shards_n
		UiThemeFactory.apply_button(_btn_shard_craft, "tab")
		_btn_shard_craft.add_theme_color_override("font_color", COLOR_AMBER if shards_n >= 3 else COLOR_PAPER_WHITE)
	_refresh_reforge_section()
	_wire_smith_focus_chain()
	if is_open() and not keep_focus_key.is_empty():
		_focus_after_refresh(keep_focus_key)


func _capture_focus_key() -> String:
	var fo: Control = get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if fo == null or not is_instance_valid(fo):
		return ""
	var nm: String = str(fo.name)
	if fo is Button and nm.begins_with("EnhanceBtn_"):
		return "enhance:" + nm.trim_prefix("EnhanceBtn_")
	if not nm.is_empty():
		return "name:" + nm
	return ""


func _focus_after_refresh(key: String) -> void:
	# 等待当前帧旧的已释放行真正移除后再回焦，保证手柄连按 A 焦点稳定落在新强化按钮
	await get_tree().process_frame
	if is_open():
		_apply_focus_key(key)


func _apply_focus_key(key: String) -> void:
	if not is_open() or key.is_empty():
		return
	if key.begins_with("enhance:"):
		var uid: String = key.trim_prefix("enhance:")
		var target: Button = find_child("EnhanceBtn_%s" % uid, true, false) as Button
		if target != null and is_instance_valid(target) and not target.disabled and target.is_visible_in_tree() and not target.is_queued_for_deletion():
			target.grab_focus()
			return
		# 原按钮已满级禁用时：仍留在强化列表内最近的可强化按钮，绝不跳去「离开」
		for c in _equip_vbox.get_children():
			if c == null or c.is_queued_for_deletion():
				continue
			for cc in c.get_children():
				if cc is Button and not (cc as Button).disabled and not cc.is_queued_for_deletion() and (cc as Button).is_visible_in_tree():
					(cc as Button).grab_focus()
					return
		return
	if key.begins_with("name:"):
		var nname: String = key.trim_prefix("name:")
		var n: Control = find_child(nname, true, false) as Control
		if n != null and is_instance_valid(n) and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			if not (n is BaseButton) or not (n as BaseButton).disabled:
				n.grab_focus()
				return
	_focus_smith_default()


func _wire_smith_focus_chain() -> void:
	var enh_btns: Array[Button] = []
	for row in _equip_vbox.get_children():
		if row == null or row.is_queued_for_deletion():
			continue
		for c in row.get_children():
			if c is Button and not c.is_queued_for_deletion():
				enh_btns.append(c as Button)
	for i in range(enh_btns.size()):
		if i > 0:
			enh_btns[i].focus_neighbor_top = enh_btns[i].get_path_to(enh_btns[i - 1])
		if i < enh_btns.size() - 1:
			enh_btns[i].focus_neighbor_bottom = enh_btns[i].get_path_to(enh_btns[i + 1])
	var key_btns: Array[Button] = []
	for vb in _key_row.get_children():
		if vb == null or vb.is_queued_for_deletion():
			continue
		for c in vb.get_children():
			if c is Button and not c.is_queued_for_deletion():
				key_btns.append(c as Button)
	for i in range(key_btns.size()):
		if i > 0:
			key_btns[i].focus_neighbor_top = key_btns[i].get_path_to(key_btns[i - 1])
		if i < key_btns.size() - 1:
			key_btns[i].focus_neighbor_bottom = key_btns[i].get_path_to(key_btns[i + 1])


func get_focus_key() -> String:
	return _capture_focus_key()


func new_enhance_button(uid: String, lvl: int, max_lvl: int) -> Button:
	var btn: Button = Button.new()
	btn.name = "EnhanceBtn_%s" % uid
	btn.text = "已满" if lvl >= max_lvl else "强化+1"
	btn.disabled = lvl >= max_lvl
	btn.custom_minimum_size = Vector2(48.0, 15.0)
	btn.focus_mode = Control.FOCUS_ALL
	UiThemeFactory.apply_button(btn, "tab")
	btn.pressed.connect(func() -> void: enhance_uid(uid))
	return btn


func _format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for mid in cost.keys():
		parts.append("%s ×%d" % [InventorySystem.get_material_display_name(str(mid)), int(cost[mid])])
	return "、".join(parts)


func enhance_uid(uid: String) -> bool:
	# V8.4 强化前记录当前焦点键（装备 UID + 强化按钮），刷新后原地回焦，支持手柄连按 A 连续强化
	_restore_focus_key = "enhance:%s" % uid
	_enhance_in_progress = true
	var res: Dictionary = InventorySystem.enhance_instance(uid)
	_enhance_in_progress = false
	if bool(res.get("ok", false)):
		_set_status("淬火已成 —— %s +%d" % [str(res.get("name", "")), int(res.get("new_level", 0))])
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.5)
		refresh()
		return true
	_set_status("无法强化：%s" % str(res.get("reason", "")))
	var keep_key: String = _restore_focus_key
	_restore_focus_key = ""
	_focus_after_refresh(keep_key)
	return false


func craft_key(from_key_id: String) -> bool:
	_restore_focus_key = "name:SmithKeyCraft_%s" % from_key_id
	_enhance_in_progress = true
	var res: Dictionary = LootChestSystem.craft_key(from_key_id)
	_enhance_in_progress = false
	if bool(res.get("ok", false)):
		var from_def: Dictionary = DataLoader.get_key_def(from_key_id)
		var to_def: Dictionary = DataLoader.get_key_def(str(res.get("to_key", res.get("to_key_id", ""))))
		_set_status("钥匙合炼成功：%s → %s" % [str(from_def.get("name", "低阶钥")), str(to_def.get("name", "高阶钥"))])
		refresh()
		return true
	_set_status("合炼失败：%s" % str(res.get("reason", "")))
	var keep_key: String = _restore_focus_key
	_restore_focus_key = ""
	_focus_after_refresh(keep_key)
	return false


func dismantle_commons() -> Dictionary:
	_restore_focus_key = "name:SmithDismantleButton"
	_enhance_in_progress = true
	var res: Dictionary = InventorySystem.dismantle_common_equipment()
	_enhance_in_progress = false
	_set_status(InventorySystem.format_dismantle_result_message(res))
	refresh()
	return res


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func get_lore_tip_text() -> String:
	var tip: Label = find_child("SmithLoreTip", true, false) as Label
	return tip.text if tip != null else ""


func _get_affixed_equipment_uids() -> Array[String]:
	var out: Array[String] = []
	for uid in InventorySystem.get_all_equipment_uids():
		var inst: Dictionary = InventorySystem.get_equipment_instance(uid)
		var affixes: Array = inst.get("affixes", []) as Array
		if not affixes.is_empty():
			out.append(uid)
	return out


func _format_affix_stats_cn(stats: Dictionary) -> String:
	var parts: Array[String] = []
	for k in stats.keys():
		var ks: String = str(k)
		var v: float = float(stats[k])
		match ks:
			"attack":
				parts.append("攻+%d" % int(round(v)))
			"defense":
				parts.append("防+%d" % int(round(v)))
			"max_hp":
				parts.append("血+%d" % int(round(v)))
			"crit_chance":
				parts.append("暴+%d%%" % int(round(v * 100.0)))
			"crit_damage":
				parts.append("暴伤+%d%%" % int(round(v * 100.0)))
			"attack_speed":
				parts.append("攻速+%d%%" % int(round(v * 100.0)))
			"move_speed":
				parts.append("移速+%d%%" % int(round(v * 100.0)))
			"cooldown_reduction":
				parts.append("冷却-%d%%" % int(round(v * 100.0)))
			"drop_rate":
				parts.append("掉率+%d%%" % int(round(v * 100.0)))
			"execute_threshold":
				parts.append("斩杀+%d%%" % int(round(v * 100.0)))
			_:
				parts.append("%s+%s" % [ks, str(v)])
	return " ".join(parts)


func _refresh_reforge_section() -> void:
	if _affix_lock_vbox == null or _btn_reforge_select == null or _btn_reforge_execute == null:
		return
	for c in _affix_lock_vbox.get_children():
		c.queue_free()
	var affixed_uids: Array[String] = _get_affixed_equipment_uids()
	if affixed_uids.is_empty():
		_reforge_uid = ""
		_locked_affix_index = -1
		_btn_reforge_select.text = "暂无带词条装备"
		_btn_reforge_select.disabled = true
		_btn_reforge_execute.text = "无词条可摹写"
		_btn_reforge_execute.disabled = true
		UiThemeFactory.apply_button(_btn_reforge_select, "tab")
		UiThemeFactory.apply_button(_btn_reforge_execute, "tab")
		return
	if not affixed_uids.has(_reforge_uid):
		_reforge_uid = affixed_uids[0]
		_locked_affix_index = -1
	var inst: Dictionary = InventorySystem.get_equipment_instance(_reforge_uid)
	var iid: String = str(inst.get("item_id", ""))
	var def: Dictionary = DataLoader.get_item(iid)
	var affixes: Array = inst.get("affixes", []) as Array
	if _locked_affix_index >= affixes.size():
		_locked_affix_index = -1
	var idx_in_list: int = affixed_uids.find(_reforge_uid) + 1
	var eq_mark: String = "[穿]" if InventorySystem.is_instance_equipped(_reforge_uid) else ""
	_btn_reforge_select.disabled = false
	_btn_reforge_select.text = "(%d/%d) %s%s" % [idx_in_list, affixed_uids.size(), eq_mark, str(def.get("name", iid))]
	UiThemeFactory.apply_button(_btn_reforge_select, "tab")

	for i in range(affixes.size()):
		var af: Dictionary = affixes[i] as Dictionary
		var aname: String = str(af.get("name", "词条"))
		var stats_txt: String = _format_affix_stats_cn(af.get("stats", {}) as Dictionary)
		var is_locked: bool = (i == _locked_affix_index)
		var lock_tag: String = "[锁]" if is_locked else "[未锁]"
		var abtn: Button = Button.new()
		abtn.name = "SmithLockAffixBtn_%d" % i
		abtn.text = "%s %s %s" % [lock_tag, aname, stats_txt]
		abtn.custom_minimum_size = Vector2(0.0, 17.0)
		abtn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_button(abtn, "tab")
		abtn.add_theme_color_override("font_color", COLOR_AMBER if is_locked else (COLOR_VERMILION if bool(af.get("is_epitaph_affix", false)) else COLOR_PAPER_WHITE))
		var cap_idx: int = i
		abtn.pressed.connect(func() -> void: toggle_lock_affix(cap_idx))
		_affix_lock_vbox.add_child(abtn)

	var cost_info: Dictionary = CraftingSystem.get_locked_reforge_cost(_reforge_uid, _locked_affix_index)
	var cost_val: int = int(cost_info.get("cost", 2))
	var mode_txt: String = "锁词摹写重洗" if _locked_affix_index >= 0 else "全词摹写重洗"
	_btn_reforge_execute.disabled = false
	_btn_reforge_execute.text = "%s · 残墨晶×%d" % [mode_txt, cost_val]
	UiThemeFactory.apply_button(_btn_reforge_execute, "tab")
	_btn_reforge_execute.add_theme_color_override("font_color", COLOR_AMBER if _locked_affix_index >= 0 else COLOR_PAPER_WHITE)


func select_reforge_uid(uid: String) -> bool:
	var affixed_uids: Array[String] = _get_affixed_equipment_uids()
	if not affixed_uids.has(uid):
		return false
	_reforge_uid = uid
	_locked_affix_index = -1
	_restore_focus_key = "name:SmithReforgeSelectBtn"
	refresh()
	return true


func cycle_reforge_equipment(dir: int = 1) -> String:
	var affixed_uids: Array[String] = _get_affixed_equipment_uids()
	if affixed_uids.is_empty():
		return ""
	var cur: int = affixed_uids.find(_reforge_uid)
	cur = posmod((cur if cur >= 0 else 0) + (1 if dir >= 0 else -1), affixed_uids.size())
	_reforge_uid = affixed_uids[cur]
	_locked_affix_index = -1
	_restore_focus_key = "name:SmithReforgeSelectBtn"
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()
	return _reforge_uid


func toggle_lock_affix(idx: int) -> int:
	if _reforge_uid.is_empty():
		return -1
	var inst: Dictionary = InventorySystem.get_equipment_instance(_reforge_uid)
	var affixes: Array = inst.get("affixes", []) as Array
	if idx < 0 or idx >= affixes.size():
		return _locked_affix_index
	if _locked_affix_index == idx:
		_locked_affix_index = -1
		_set_status("已解除词条锁定")
	else:
		_locked_affix_index = idx
		var aname: String = str((affixes[idx] as Dictionary).get("name", ""))
		_set_status("已锁定词条「%s」，摹写仅重洗其余词条" % aname)
	_restore_focus_key = "name:SmithLockAffixBtn_%d" % idx
	AudioManager.play_sfx("ui_click", 0.04)
	refresh()
	return _locked_affix_index


func reforge_locked_current() -> Dictionary:
	# 红线：重洗后手柄焦点原地留在 SmithReforgeExecuteBtn，严禁跳去离开
	_restore_focus_key = "name:SmithReforgeExecuteBtn"
	if _reforge_uid.is_empty():
		_set_status("暂无可摹写的装备")
		_focus_after_refresh(_restore_focus_key)
		return {"ok": false, "reason": "暂无可摹写的装备"}
	_enhance_in_progress = true
	var res: Dictionary = CraftingSystem.reforge_equipment_locked(_reforge_uid, _locked_affix_index)
	_enhance_in_progress = false
	if bool(res.get("ok", false)):
		var af_names: Array[String] = []
		for af_v in (res.get("affixes", []) as Array):
			if typeof(af_v) == TYPE_DICTIONARY:
				af_names.append(str((af_v as Dictionary).get("name", "")))
		_set_status("残页摹写成章：【%s】" % "·".join(af_names))
		refresh()
		return res
	_set_status("无法摹写：%s" % str(res.get("reason", "")))
	var keep_key: String = _restore_focus_key
	_restore_focus_key = ""
	_focus_after_refresh(keep_key)
	return res


func craft_key_from_shards() -> bool:
	_restore_focus_key = "name:SmithShardCraftBtn"
	_enhance_in_progress = true
	var res: Dictionary = LootChestSystem.craft_key_from_shards()
	_enhance_in_progress = false
	if bool(res.get("ok", false)):
		_set_status("赤印钥碎片合炼成功：获得「赤印钥」×1")
		refresh()
		return true
	_set_status("合炼失败：%s" % str(res.get("reason", "")))
	var keep_key: String = _restore_focus_key
	_restore_focus_key = ""
	_focus_after_refresh(keep_key)
	return false


func get_reforge_uid() -> String:
	return _reforge_uid


func get_locked_affix_index() -> int:
	return _locked_affix_index
