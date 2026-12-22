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


func _ready() -> void:
	layer = 61
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	InventorySystem.inventory_updated.connect(_on_inventory_updated)


func _exit_tree() -> void:
	if InventorySystem.inventory_updated.is_connected(_on_inventory_updated):
		InventorySystem.inventory_updated.disconnect(_on_inventory_updated)


func _on_inventory_updated() -> void:
	if is_open():
		refresh()


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_menu() -> void:
	if is_open():
		return
	_backdrop.visible = true
	get_tree().paused = true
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
	get_tree().paused = false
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
	title.text = "失 名 铸 匠 · 炉 火 尚 温"
	title.add_theme_font_size_override("font_size", 10)
	title.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(title)
	_resource_label = Label.new()
	_resource_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resource_label.add_theme_font_size_override("font_size", 7)
	_resource_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.84, 0.95))
	header.add_child(_resource_label)
	var btn_close: Button = Button.new()
	btn_close.name = "SmithCloseButton"
	btn_close.text = "离开 [Esc]"
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	btn_close.add_theme_font_size_override("font_size", 7)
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
	eh.text = "一、墨晶淬兵（+1~+5 · 每级基础属性 +12%）"
	eh.add_theme_font_size_override("font_size", 8)
	eh.add_theme_color_override("font_color", COLOR_AMBER)
	left_v.add_child(eh)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_v.add_child(scroll)
	_equip_vbox = VBoxContainer.new()
	_equip_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_equip_vbox.add_theme_constant_override("separation", 2)
	scroll.add_child(_equip_vbox)

	# 右栏：钥匙合炼 + 分解 + 状态
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(168.0, 0.0)
	UiThemeFactory.apply_panel(right_panel, "inset")
	body.add_child(right_panel)
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.add_theme_constant_override("separation", 4)
	right_panel.add_child(right_v)

	var kh: Label = Label.new()
	kh.text = "二、钥匙 3 合 1"
	kh.add_theme_font_size_override("font_size", 8)
	kh.add_theme_color_override("font_color", COLOR_AMBER)
	right_v.add_child(kh)
	_key_row = HBoxContainer.new()
	_key_row.add_theme_constant_override("separation", 3)
	right_v.add_child(_key_row)

	var dh: Label = Label.new()
	dh.text = "三、分解凡品换墨晶"
	dh.add_theme_font_size_override("font_size", 8)
	dh.add_theme_color_override("font_color", COLOR_AMBER)
	right_v.add_child(dh)

	var btn_dismantle: Button = Button.new()
	btn_dismantle.text = "一键分解凡品（未锁定）"
	btn_dismantle.custom_minimum_size = Vector2(0.0, 18.0)
	btn_dismantle.add_theme_font_size_override("font_size", 7)
	btn_dismantle.focus_mode = Control.FOCUS_ALL
	btn_dismantle.pressed.connect(func() -> void:
		var res: Dictionary = InventorySystem.dismantle_common_equipment()
		_set_status(InventorySystem.format_dismantle_result_message(res))
		refresh()
	)
	right_v.add_child(btn_dismantle)

	var tip: Label = Label.new()
	tip.name = "SmithLoreTip"
	tip.text = "「残铁回炉，去芜存菁。」\n「墨晶给我，我替你把旧兵再淬一层。」"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 7)
	tip.add_theme_color_override("font_color", Color(0.68, 0.76, 0.78, 0.88))
	right_v.add_child(tip)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 7)
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.82, 0.58, 0.95))
	right_v.add_child(_status_label)
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


func _set_status(txt: String) -> void:
	if _status_label != null:
		_status_label.text = txt


func refresh() -> void:
	if _equip_vbox == null:
		return
	_resource_label.text = "残墨晶 %d · 残墨玉片 %d · 渊墨玄丹 %d" % [
		int(InventorySystem.get_stack_count("ink_crystal")),
		int(InventorySystem.get_stack_count("ink_jade_shard")),
		int(InventorySystem.get_stack_count("abyss_ink_core")),
	]
	var focus_was_in_list: bool = _equip_vbox.is_ancestor_of(get_viewport().gui_get_focus_owner()) if get_viewport().gui_get_focus_owner() != null else false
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
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.text = "%s +%d%s" % [str(def.get("name", iid)), lvl, eq_mark]
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", COLOR_AMBER if lvl > 0 else COLOR_PAPER_WHITE)
		row.add_child(name_lbl)

		var cost: Dictionary = InventorySystem.get_enhance_cost(uid)
		var cost_txt: String = "已满 +%d" % max_lvl if cost.is_empty() else _format_cost(cost)
		var cl: Label = Label.new()
		cl.text = cost_txt
		cl.add_theme_font_size_override("font_size", 7)
		cl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.82, 0.90))
		row.add_child(cl)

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
		b.text = "%d合1" % int(rec.get("from_count", 3))
		b.custom_minimum_size = Vector2(0.0, 15.0)
		b.add_theme_font_size_override("font_size", 6)
		b.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_button(b, "tab")
		b.pressed.connect(func() -> void: craft_key(from_k))
		vb.add_child(b)
		_key_row.add_child(vb)
	if focus_was_in_list and is_open():
		_focus_smith_default.call_deferred()


func new_enhance_button(uid: String, lvl: int, max_lvl: int) -> Button:
	var btn: Button = Button.new()
	btn.name = "EnhanceBtn_%s" % uid
	btn.text = "已满" if lvl >= max_lvl else "强化+1"
	btn.disabled = lvl >= max_lvl
	btn.custom_minimum_size = Vector2(48.0, 15.0)
	btn.add_theme_font_size_override("font_size", 7)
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
	var res: Dictionary = InventorySystem.enhance_instance(uid)
	if bool(res.get("ok", false)):
		_set_status("淬火已成 —— %s +%d" % [str(res.get("name", "")), int(res.get("new_level", 0))])
		AudioManager.play_sfx("hit_poise_break", 0.05, 1.5)
		refresh()
		return true
	_set_status("无法强化：%s" % str(res.get("reason", "")))
	return false


func craft_key(from_key_id: String) -> bool:
	var res: Dictionary = LootChestSystem.craft_key(from_key_id)
	if bool(res.get("ok", false)):
		var from_def: Dictionary = DataLoader.get_key_def(from_key_id)
		var to_def: Dictionary = DataLoader.get_key_def(str(res.get("to_key", res.get("to_key_id", ""))))
		_set_status("钥匙合炼成功：%s → %s" % [str(from_def.get("name", "低阶钥")), str(to_def.get("name", "高阶钥"))])
		refresh()
		return true
	_set_status("合炼失败：%s" % str(res.get("reason", "")))
	return false


func dismantle_commons() -> Dictionary:
	var res: Dictionary = InventorySystem.dismantle_common_equipment()
	_set_status(InventorySystem.format_dismantle_result_message(res))
	refresh()
	return res


func get_status_text() -> String:
	return _status_label.text if _status_label != null else ""


func get_lore_tip_text() -> String:
	var tip: Label = find_child("SmithLoreTip", true, false) as Label
	return tip.text if tip != null else ""
