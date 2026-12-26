extends CanvasLayer
class_name InventoryPanel
## 《墨劫》行囊与装备面板（Tab / I / B 打开，打开时自动暂停游戏）：
## - 70/20/10 暗黑水墨配色（深墨灰底、宣纸白字、冷青灰边、琥珀/朱砂金点缀）；
## - 左侧：纸娃娃预览 + 兵刃/法袍/2~6饰品槽（支持点击卸下与拖拽穿戴）+ 4项核心属性；
## - 右侧：4分类页签（装备/匣钥消耗/素材墨晶/图纸遗物）+ 6×5 网格（稀有度边框/精通朱砂印/锁定图标）
##   + 悬停红绿属性对比 + 右键装备或开箱 + 整理/一键分解凡品/锁定。

signal panel_opened()
signal panel_closed()
signal lore_review_requested()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.72)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.96)
const COLOR_INK_CARD: Color = Color(0.092, 0.114, 0.136, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

const STAT_LABELS: Dictionary = {
	"attack": "攻击",
	"attack_pct": "攻击加成",
	"defense": "防御",
	"max_hp": "气血",
	"max_hp_pct": "气血加成",
	"crit_chance": "暴击率",
	"crit_damage": "暴伤",
	"heavy_bonus_dmg": "终结处决",
	"dash_crit_bonus": "闪避暴击",
	"attack_speed": "攻速",
	"move_speed": "移速",
	"drop_rate": "掉率",
	"cooldown_reduction": "调息",
	"execute_threshold": "处决阈值",
}

const PERCENT_STATS: Array[String] = ["attack_pct", "max_hp_pct", "crit_chance", "crit_damage", "heavy_bonus_dmg", "dash_crit_bonus", "attack_speed", "move_speed", "drop_rate", "cooldown_reduction", "execute_threshold"]


class EquipSlotWidget extends PanelContainer:
	var slot_key: String = ""
	var slot_title: String = ""
	var unlocked: bool = true
	var on_clicked: Callable
	var on_hovered: Callable
	var on_dropped: Callable

	var _label: Label
	var _badge: Label
	var _icon: TextureRect
	var _last_inst: Dictionary = {}
	var _last_unlocked: bool = true
	var _unique_overlay: Panel = null
	var _breath_t: float = 0.0

	func setup(p_key: String, p_title: String, p_click: Callable, p_hover: Callable, p_drop: Callable) -> void:
		focus_mode = Control.FOCUS_ALL
		slot_key = p_key
		slot_title = p_title
		on_clicked = p_click
		on_hovered = p_hover
		on_dropped = p_drop
		mouse_filter = Control.MOUSE_FILTER_STOP
		set_process(true)

		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var accessory := slot_key.begins_with("trinket_")
		row.add_theme_constant_override("separation", 2 if accessory else 3)
		add_child(row)
		# One line per slot: crisp 2x icon + name (trinket slots use a 2-char short name to fit 50px).
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_badge = Label.new()
		_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_badge.add_theme_font_size_override("font_size", 12)
		_badge.add_theme_color_override("font_color", Color(0.62, 0.72, 0.75, 0.90))
		_badge.clip_text = false
		_badge.text = str(int(slot_key.trim_prefix("trinket_")) + 1) if accessory else slot_title
		row.add_child(_badge)

		_icon = TextureRect.new()
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.custom_minimum_size = Vector2(14, 14) if accessory else Vector2(16, 16)
		_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.visible = false
		row.add_child(_icon)
		_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER

		_label = Label.new()
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.clip_text = false
		_label.add_theme_font_size_override("font_size", 12)
		row.add_child(_label)

		_unique_overlay = UiThemeFactory.make_unique_breath_overlay()
		_unique_overlay.visible = false
		add_child(_unique_overlay)
		# Keep the pulse at the edge. A translucent shadow fills the entire
		# slot behind the text when the overlay has a transparent center.
		var rim := _unique_overlay.get_theme_stylebox("panel") as StyleBoxFlat
		rim.shadow_size = 0
		move_child(_unique_overlay, 0)

		mouse_entered.connect(func() -> void:
			if on_hovered.is_valid():
				on_hovered.call(slot_key)
		)
		focus_entered.connect(func() -> void:
			if on_hovered.is_valid():
				on_hovered.call(slot_key)
			refresh(_last_inst, _last_unlocked)
		)
		focus_exited.connect(func() -> void:
			refresh(_last_inst, _last_unlocked)
		)

	func refresh(inst: Dictionary, is_unlocked: bool) -> void:
		unlocked = is_unlocked
		_last_inst = inst.duplicate(true)
		_last_unlocked = is_unlocked
		set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
		var sb: StyleBox = UiThemeFactory.make_cell_style(has_focus(), unlocked and not inst.is_empty())
		var accessory := slot_key.begins_with("trinket_")
		_label.visible = true
		_badge.visible = accessory or inst.is_empty() or not unlocked
		tooltip_text = slot_title
		if not unlocked:
			_label.text = "锁"
			tooltip_text += " · 灵盘解锁"
			_label.add_theme_color_override("font_color", Color(0.65, 0.70, 0.72, 0.95))
			if _icon != null: _icon.visible = false
			if _unique_overlay != null: _unique_overlay.visible = false
			set_meta("rarity", "common")
		elif inst.is_empty():
			_label.text = "空"
			_label.add_theme_color_override("font_color", Color(0.55, 0.62, 0.66, 0.85))
			if _icon != null: _icon.visible = false
			if _unique_overlay != null: _unique_overlay.visible = false
			set_meta("rarity", "common")
		else:
			var iid: String = str(inst.get("item_id", ""))
			var def: Dictionary = DataLoader.get_item(iid)
			var rarity: String = str(def.get("rarity", "common"))
			var rcol: Color = UiThemeFactory.rarity_color(rarity)
			sb = UiThemeFactory.make_rarity_card_style(rarity, has_focus())
			set_meta("rarity", rarity)
			set_meta("border_px", UiThemeFactory.FOCUS_BORDER_PX if has_focus() else UiThemeFactory.RARITY_BORDER_PX)
			var mastered: bool = MasterySystem.is_item_mastered(iid)
			var short_name: String = UiThemeFactory.display_name(def.get("name"), "无名物")
			var enh_lvl: int = int(inst.get("enhance_level", 0))
			if _icon != null:
				var ic: Texture2D = IconLibrary.get_item_icon(iid)
				_icon.texture = ic
				_icon.visible = ic != null
				_icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_label.text = short_name if not accessory else short_name.right(2)
			_label.visible = true
			var mastery := "已精通" if mastered else "精通 %d%%" % int(round(MasterySystem.get_mastery_ratio(iid) * 100.0))
			tooltip_text = "%s · %s +%d · %s" % [slot_title, short_name, enh_lvl, mastery]
			_badge.add_theme_color_override("font_color", Color("ffd49a") if mastered else Color("d8e4ea"))
			_label.add_theme_color_override("font_color", rcol.lerp(Color.WHITE, 0.62))
			if _unique_overlay != null:
				_unique_overlay.visible = rarity == "unique"
		if sb is StyleBoxFlat:
			sb.content_margin_top = 1
			sb.content_margin_bottom = 1
			sb.content_margin_left = 2
			sb.content_margin_right = 2
		add_theme_stylebox_override("panel", sb)

	func _process(delta: float) -> void:
		if _unique_overlay == null or not _unique_overlay.visible:
			return
		_breath_t += delta
		_unique_overlay.modulate.a = 0.55 + 0.42 * (0.5 + 0.5 * sin(_breath_t * 4.2))

	func get_unique_breath_overlay() -> Panel:
		return _unique_overlay

	func _gui_input(event: InputEvent) -> void:
		if not unlocked:
			return
		if event.is_action_pressed("ui_accept"):
			accept_event()
			if on_clicked.is_valid():
				on_clicked.call(slot_key, MOUSE_BUTTON_LEFT)
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and (mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT):
				if on_clicked.is_valid():
					on_clicked.call(slot_key, mb.button_index)

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not unlocked or typeof(data) != TYPE_DICTIONARY:
			return false
		var d: Dictionary = data as Dictionary
		if str(d.get("kind", "")) != "equipment":
			return false
		return InventorySystem.can_equip_to_slot(str(d.get("uid", "")), slot_key)

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if typeof(data) != TYPE_DICTIONARY:
			return
		var uid: String = str((data as Dictionary).get("uid", ""))
		if not uid.is_empty() and on_dropped.is_valid():
			on_dropped.call(uid, slot_key)


## V8.3 精致小锁图标（程序绘制锁梁 + 锁体 + 锁孔，替代生硬「锁」字方块）
class LockBadge extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_meta("lock_badge_icon", true)
		set_meta("lock_text_removed", true)
		custom_minimum_size = Vector2(9.0, 10.0)

	func _draw() -> void:
		var col: Color = Color(1.0, 0.80, 0.38, 0.98)
		var dark: Color = Color(0.06, 0.07, 0.08, 0.96)
		# 锁梁（弧形）
		draw_arc(Vector2(4.5, 4.0), 2.6, PI, TAU, 10, dark, 2.4)
		draw_arc(Vector2(4.5, 4.0), 2.6, PI, TAU, 10, col, 1.2)
		# 锁体
		var body: Rect2 = Rect2(1.0, 4.0, 7.0, 5.5)
		draw_rect(body, dark)
		draw_rect(body, col, false, 1.2)
		# 锁孔
		draw_circle(Vector2(4.5, 6.4), 1.2, dark)
		draw_circle(Vector2(4.5, 6.4), 0.8, col)


class BagGridCell extends PanelContainer:
	var entry: Dictionary = {}
	var is_selected: bool = false
	var cell_index: int = 0
	var on_left_click: Callable
	var on_right_click: Callable
	var on_hover: Callable
	var on_accept: Callable
	var on_focus: Callable

	var _main_label: Label
	var _corner_label: Label
	var _mastery_bar: ColorRect
	var _icon: TextureRect
	var _icon_plate: Panel
	var _unique_overlay: Panel
	var _lock_badge: LockBadge
	var _breath_t: float = 0.0
	var _last_rarity: String = "common"

	func setup(p_left: Callable, p_right: Callable, p_hover: Callable, p_accept: Callable = Callable(), p_focus: Callable = Callable()) -> void:
		on_left_click = p_left
		on_right_click = p_right
		on_hover = p_hover
		on_accept = p_accept
		on_focus = p_focus
		custom_minimum_size = Vector2(40, 20)
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL
		set_process(true)

		var overlay: Control = Control.new()
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(overlay)

		# 统一暗底图标板：压暗不同来源图标的背景方块感，真实像素图标叠在上层
		_icon_plate = UiThemeFactory.make_icon_plate(Vector2(25, 18))
		_icon_plate.position = Vector2(7, 0)
		overlay.add_child(_icon_plate)

		_icon = TextureRect.new()
		_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon.position = Vector2(10.0, 1.0)
		_icon.size = Vector2(18.0, 14.0)
		_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_icon.visible = false
		overlay.add_child(_icon)

		_main_label = Label.new()
		_main_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_main_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_main_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_main_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_main_label.clip_text = true
		_main_label.add_theme_font_size_override("font_size", 12)
		overlay.add_child(_main_label)

		_corner_label = Label.new()
		_corner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_corner_label.position = Vector2(0.0, 1.0)
		_corner_label.size = Vector2(31.0, 13.0)
		_corner_label.add_theme_constant_override("outline_size", 1)
		_corner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_corner_label.add_theme_font_size_override("font_size", 12)
		overlay.add_child(_corner_label)

		_lock_badge = LockBadge.new()
		_lock_badge.name = "LockIconBadge"
		_lock_badge.position = Vector2(30, 0)
		_lock_badge.size = Vector2(9.0, 10.0)
		_lock_badge.visible = false
		overlay.add_child(_lock_badge)

		_unique_overlay = UiThemeFactory.make_unique_breath_overlay()
		_unique_overlay.visible = false
		add_child(_unique_overlay)
		move_child(_unique_overlay, 0)

		_mastery_bar = ColorRect.new()
		_mastery_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mastery_bar.position = Vector2(1, 17)
		_mastery_bar.size = Vector2(0.0, 2.0)
		_mastery_bar.visible = false
		overlay.add_child(_mastery_bar)

		mouse_entered.connect(func() -> void:
			if not entry.is_empty() and on_hover.is_valid():
				on_hover.call(entry)
		)
		focus_entered.connect(func() -> void:
			if on_focus.is_valid():
				on_focus.call(cell_index)
			set_entry(entry, is_selected)
			if on_hover.is_valid():
				on_hover.call(entry)
		)
		focus_exited.connect(func() -> void:
			set_entry(entry, is_selected)
		)

	func set_entry(p_entry: Dictionary, selected: bool) -> void:
		entry = p_entry
		is_selected = selected
		set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
		if entry.is_empty():
			var sb_empty: StyleBox = UiThemeFactory.make_cell_style(has_focus() or selected, false)
			_main_label.text = ""
			_corner_label.text = ""
			_mastery_bar.visible = false
			_icon.visible = false
			if _icon_plate != null: _icon_plate.visible = false
			if _lock_badge != null: _lock_badge.visible = false
			if _unique_overlay != null: _unique_overlay.visible = false
			_last_rarity = "common"
			set_meta("rarity", "common")
			add_theme_stylebox_override("panel", sb_empty)
			return

		var def: Dictionary = entry.get("def", {}) as Dictionary
		var iid: String = str(entry.get("item_id", ""))
		var rarity: String = str(def.get("rarity", "common"))
		_last_rarity = rarity
		var rcol: Color = UiThemeFactory.rarity_color(rarity)
		var focused: bool = has_focus() or selected
		var sb: StyleBoxFlat = UiThemeFactory.make_rarity_cell_style(rarity, focused, true, selected)
		set_meta("rarity", rarity)
		set_meta("border_px", UiThemeFactory.FOCUS_BORDER_PX if focused else UiThemeFactory.RARITY_BORDER_PX)
		set_meta("focus_frame", focused)
		set_meta("has_lock_icon_badge", bool(entry.get("locked", false)))
		add_theme_stylebox_override("panel", sb)

		var glyph: String = str(def.get("icon_glyph", UiThemeFactory.display_name(def.get("name"), "无名物").left(2)))
		var item_icon: Texture2D = IconLibrary.get_item_icon(iid)
		if _icon_plate != null:
			_icon_plate.visible = true
		if item_icon != null:
			_icon.texture = item_icon
			UiThemeFactory.fit_item_icon(_icon, Rect2(10, 0, 18, 18))
			_icon.visible = true
			_icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_main_label.text = ""
		else:
			_icon.visible = false
			_main_label.text = glyph
		_main_label.add_theme_color_override("font_color", rcol)

		var kind: String = str(entry.get("kind", "stack"))
		if kind == "equipment":
			var marks: String = ""
			var enh_l: int = int(entry.get("enhance_level", 0))
			if enh_l > 0:
				marks += "+%d" % enh_l
			if MasterySystem.is_item_mastered(iid):
				marks += "精"
			_corner_label.text = marks
			_corner_label.add_theme_color_override("font_color", Color(0.92, 0.34, 0.25, 1.0) if marks.contains("精") else Color(0.86, 0.70, 0.38, 1.0))
			if _lock_badge != null:
				_lock_badge.visible = bool(entry.get("locked", false))
				_lock_badge.queue_redraw()
			var ratio: float = MasterySystem.get_mastery_ratio(iid)
			_mastery_bar.visible = ratio > 0.0
			_mastery_bar.size.x = round(38.0 * ratio)
			_mastery_bar.color = Color(0.88, 0.31, 0.23, 0.95) if ratio >= 1.0 else Color(0.84, 0.65, 0.32, 0.88)
		else:
			_corner_label.text = "×%d" % int(entry.get("count", 1))
			_corner_label.add_theme_color_override("font_color", Color(0.90, 0.87, 0.80, 0.95))
			_mastery_bar.visible = false
			if _lock_badge != null:
				_lock_badge.visible = false
		if _unique_overlay != null:
			_unique_overlay.visible = rarity == "unique"

	func _process(delta: float) -> void:
		if _unique_overlay == null or not _unique_overlay.visible:
			return
		_breath_t += delta
		_unique_overlay.modulate.a = 0.55 + 0.42 * (0.5 + 0.5 * sin(_breath_t * 4.2))

	func get_unique_breath_overlay() -> Panel:
		return _unique_overlay

	func get_lock_badge() -> LockBadge:
		return _lock_badge

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept"):
			accept_event()
			if not entry.is_empty():
				if on_accept.is_valid():
					on_accept.call(entry)
				elif on_left_click.is_valid():
					on_left_click.call(entry)
			return
		if entry.is_empty():
			return
		if event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_cancel"):
			return
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if not mb.pressed:
				return
			if mb.button_index == MOUSE_BUTTON_LEFT and on_left_click.is_valid():
				on_left_click.call(entry)
			elif mb.button_index == MOUSE_BUTTON_RIGHT and on_right_click.is_valid():
				on_right_click.call(entry)

	func _get_drag_data(_at_position: Vector2) -> Variant:
		if entry.is_empty() or str(entry.get("kind", "")) != "equipment":
			return null
		var preview: Label = Label.new()
		var def: Dictionary = entry.get("def", {}) as Dictionary
		preview.text = "◈ %s" % str(def.get("name", ""))
		preview.add_theme_font_size_override("font_size", 12)
		preview.add_theme_color_override("font_color", Color(0.95, 0.88, 0.68, 1.0))
		set_drag_preview(preview)
		return {"kind": "equipment", "uid": str(entry.get("uid", "")), "item_id": str(entry.get("item_id", ""))}


var _backdrop: ColorRect
var _current_tab: String = InventorySystem.TAB_EQUIPMENT
var _selected_entry: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _equip_slots: Dictionary = {}
var _grid_cells: Array[BagGridCell] = []
var _stats_label: Label
var _potential_row: HBoxContainer
var _potential_buttons: Dictionary = {}
var _inspector_rtl: RichTextLabel
var _detail_stick_held := false
var _doll_tex: TextureRect
var _seal_icon: TextureRect
var _btn_lock: Button
var _btn_primary: Button
var _selected_cell_index: int = 0
var _action_menu_panel: PanelContainer = null
var _action_menu_open: bool = false
var _action_menu_buttons: Dictionary = {}
var _action_menu_order: Array[String] = []
var _action_menu_entry: Dictionary = {}
var _action_menu_index: int = 0
var _stick_last_ms: int = 0


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	InventorySystem.inventory_updated.connect(_refresh_all)
	GameState.stats_recalculated.connect(_on_stats_recalculated)
	MasterySystem.mastery_progressed.connect(_on_mastery_changed)
	MasterySystem.passives_changed.connect(_refresh_all)


func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var page := 0
	if event is InputEventKey and event.pressed and event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		page = 1 if event.keycode == KEY_PAGEDOWN else -1
	elif event is InputEventJoypadMotion and event.axis == JOY_AXIS_RIGHT_Y:
		if absf(event.axis_value) < 0.35:
			_detail_stick_held = false
		elif not _detail_stick_held and absf(event.axis_value) > 0.65:
			_detail_stick_held = true
			page = 1 if event.axis_value > 0 else -1
	if page != 0 and not _action_menu_open:
		var scroll := _inspector_rtl.get_v_scroll_bar()
		scroll.value += page * 15 * maxi(1, floori(scroll.page / 15.0) - 1)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		if _action_menu_open:
			close_action_menu()
			get_viewport().set_input_as_handled()
		return
	# X 快捷切换锁定（手柄 X / 键盘 X）
	if event is InputEventJoypadButton:
		var jbx: InputEventJoypadButton = event as InputEventJoypadButton
		if jbx.pressed and int(jbx.button_index) == JOY_BUTTON_X:
			if not _action_menu_open:
				_toggle_selected_lock_shortcut()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventKey:
		var kx: InputEventKey = event as InputEventKey
		var cx: int = int(kx.keycode) if int(kx.keycode) != 0 else int(kx.physical_keycode)
		if kx.pressed and not kx.echo and cx == KEY_X:
			if not _action_menu_open:
				_toggle_selected_lock_shortcut()
				get_viewport().set_input_as_handled()
				return
	if _action_menu_open:
		return
	# 2D 网格邻居移动（仅当焦点在背包格子上；摇杆/十字键/方向键均可控）
	if not _is_focus_on_grid():
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return
		match int(jb.button_index):
			JOY_BUTTON_DPAD_LEFT:
				_move_grid_selection(-1, 0)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_RIGHT:
				_move_grid_selection(1, 0)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_UP:
				_move_grid_selection(0, -1)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_DPAD_DOWN:
				_move_grid_selection(0, 1)
				get_viewport().set_input_as_handled()
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm.axis_value) >= 0.62:
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - _stick_last_ms >= 150:
				var dx: int = 0
				var dy: int = 0
				if int(jm.axis) == JOY_AXIS_LEFT_X:
					dx = 1 if jm.axis_value > 0.0 else -1
				elif int(jm.axis) == JOY_AXIS_LEFT_Y:
					dy = 1 if jm.axis_value > 0.0 else -1
				if dx != 0 or dy != 0:
					_stick_last_ms = now_ms
					_move_grid_selection(dx, dy)
					get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		var code: int = int(kev.keycode) if int(kev.keycode) != 0 else int(kev.physical_keycode)
		match code:
			KEY_LEFT:
				_move_grid_selection(-1, 0)
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				_move_grid_selection(1, 0)
				get_viewport().set_input_as_handled()
			KEY_UP:
				_move_grid_selection(0, -1)
				get_viewport().set_input_as_handled()
			KEY_DOWN:
				_move_grid_selection(0, 1)
				get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if InventorySystem.inventory_updated.is_connected(_refresh_all):
		InventorySystem.inventory_updated.disconnect(_refresh_all)
	if GameState.stats_recalculated.is_connected(_on_stats_recalculated):
		GameState.stats_recalculated.disconnect(_on_stats_recalculated)
	if MasterySystem.mastery_progressed.is_connected(_on_mastery_changed):
		MasterySystem.mastery_progressed.disconnect(_on_mastery_changed)
	if MasterySystem.passives_changed.is_connected(_refresh_all):
		MasterySystem.passives_changed.disconnect(_refresh_all)


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_panel() -> void:
	_detail_stick_held = false
	if is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("inventory_open")
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()
	panel_opened.emit()
	_focus_inventory_default.call_deferred()


func _focus_inventory_default() -> void:
	if not is_open():
		return
	if _focus_first_usable_cell():
		return
	var first_tab: Button = _tab_buttons.get(_current_tab, null) as Button
	if first_tab != null:
		first_tab.grab_focus()
	else:
		InputConfigSystem.focus_first_in(_backdrop)


func _focus_first_usable_cell() -> bool:
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	if entries.is_empty() or _grid_cells.is_empty():
		return false
	_selected_entry = entries[0]
	_selected_cell_index = 0
	_grid_cells[0].grab_focus()
	_on_cell_focused(0)
	return true


func cycle_tab(dir: int) -> void:
	if not is_open() or _action_menu_open:
		return
	var ids: Array[String] = []
	for t in [InventorySystem.TAB_EQUIPMENT, InventorySystem.TAB_CHEST_KEY, InventorySystem.TAB_MATERIAL, InventorySystem.TAB_BLUEPRINT]:
		ids.append(str(t))
	var cur: int = ids.find(_current_tab)
	if cur < 0:
		cur = 0
	cur = posmod(cur + (1 if dir >= 0 else -1), ids.size())
	_switch_tab(ids[cur])
	AudioManager.play_sfx("ui_click", 0.04)
	if _focus_first_usable_cell():
		return
	var tb: Button = _tab_buttons.get(_current_tab, null) as Button
	if tb != null:
		tb.grab_focus()


func close_panel(force: bool = false) -> void:
	if not is_open():
		return
	# V8.3 B 逐层返回：子菜单开启时只关闭子菜单并回焦原格，不关闭背包
	if _action_menu_open and not force:
		close_action_menu(true)
		return
	if _action_menu_open:
		close_action_menu(false)
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("inventory_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	panel_closed.emit()


func toggle_panel() -> void:
	if is_open():
		close_panel()
	else:
		open_panel()


func _make_box_style(bg: Color, border: Color, pad: float = 4.0) -> StyleBoxFlat:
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


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "InventoryBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "InventoryFrame"
	frame.position = Vector2(4.0, 3.0)
	frame.size = Vector2(472.0, 264.0)
	frame.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_BASE, COLOR_BORDER_COOL, 6.0))
	UiThemeFactory.apply_panel(frame, "panel")
	_backdrop.add_child(frame)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 2)
	frame.add_child(root_vbox)

	# 顶部标题栏
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_vbox.add_child(header)

	var title: Label = Label.new()
	title.text = "行 囊"
	title.add_theme_font_size_override("font_size", 12)
	title.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	header.add_child(title)

	_seal_icon = TextureRect.new()
	_seal_icon.name = "MasterySealIcon"
	_seal_icon.custom_minimum_size = Vector2(16.0, 16.0)
	_seal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_seal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_seal_icon.texture = IconLibrary.get_seal_icon()
	_seal_icon.visible = false
	header.add_child(_seal_icon)

	var sub: Label = Label.new()
	sub.text = "右键使用 · 拖拽穿戴 · 滚轮或右摇杆翻页"
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.64, 0.72, 0.75, 0.88))
	header.add_child(sub)

	var btn_lore: Button = Button.new()
	btn_lore.name = "BtnLoreReview"
	btn_lore.text = "残卷 %d/%d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	btn_lore.custom_minimum_size = Vector2(64.0, 16.0)
	btn_lore.add_theme_font_size_override("font_size", 12)
	btn_lore.focus_mode = Control.FOCUS_ALL
	btn_lore.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		lore_review_requested.emit()
	)
	header.add_child(btn_lore)

	var btn_close: Button = Button.new()
	btn_close.text = "关闭 [Tab]"
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	btn_close.add_theme_font_size_override("font_size", 12)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_panel)
	header.add_child(btn_close)

	# 主体双栏
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root_vbox.add_child(body)

	# ---- 左栏：纸娃娃 + 装备槽 + 核心 4 属性 ----
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(176.0, 0.0)
	UiThemeFactory.apply_panel(left_panel, "inset")
	body.add_child(left_panel)

	var lvbox: VBoxContainer = VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 2)
	left_panel.add_child(lvbox)

	# 纸娃娃 + 兵刃/法袍
	var doll_row: HBoxContainer = HBoxContainer.new()
	doll_row.add_theme_constant_override("separation", 2)
	lvbox.add_child(doll_row)

	var left_slots_v: VBoxContainer = VBoxContainer.new()
	left_slots_v.add_theme_constant_override("separation", 1)
	doll_row.add_child(left_slots_v)

	var wpn_slot: EquipSlotWidget = EquipSlotWidget.new()
	wpn_slot.custom_minimum_size = Vector2(96, 20)
	wpn_slot.setup("weapon", "兵刃", _on_equip_slot_clicked, _on_equip_slot_hovered, _on_equip_slot_dropped)
	left_slots_v.add_child(wpn_slot)
	_equip_slots["weapon"] = wpn_slot

	var arm_slot: EquipSlotWidget = EquipSlotWidget.new()
	arm_slot.custom_minimum_size = Vector2(96, 20)
	arm_slot.setup("armor", "法袍", _on_equip_slot_clicked, _on_equip_slot_hovered, _on_equip_slot_dropped)
	left_slots_v.add_child(arm_slot)
	_equip_slots["armor"] = arm_slot

	# V9.7 纸娃娃分层槽：靴子 / 头饰 / 披风
	for extra_info in [["boots", "靴履"], ["head", "头饰"], ["cloak", "披风"]]:
		var ex_slot: EquipSlotWidget = EquipSlotWidget.new()
		ex_slot.custom_minimum_size = Vector2(96, 20)
		ex_slot.setup(str(extra_info[0]), str(extra_info[1]), _on_equip_slot_clicked, _on_equip_slot_hovered, _on_equip_slot_dropped)
		left_slots_v.add_child(ex_slot)
		_equip_slots[str(extra_info[0])] = ex_slot

	var doll_frame: PanelContainer = PanelContainer.new()
	doll_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	doll_frame.custom_minimum_size = Vector2(52.0, 68.0)
	UiThemeFactory.apply_panel(doll_frame, "inset")
	doll_row.add_child(doll_frame)

	_doll_tex = TextureRect.new()
	_doll_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_doll_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_doll_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_doll_tex.resized.connect(_refresh_equipped_preview)
	doll_frame.add_child(_doll_tex)

	# 6 个饰品槽（2 基础 + 4 灵盘扩展）
	var trk_grid: GridContainer = GridContainer.new()
	trk_grid.columns = 3
	trk_grid.add_theme_constant_override("h_separation", 4)
	trk_grid.add_theme_constant_override("v_separation", 1)
	lvbox.add_child(trk_grid)

	for i in range(6):
		var sk: String = "trinket_%d" % i
		var slot_w: EquipSlotWidget = EquipSlotWidget.new()
		slot_w.custom_minimum_size = Vector2(50.0, 19.0)
		slot_w.tooltip_text = "饰品槽 · 可由五墨灵盘拓至 6 槽"
		slot_w.setup(sk, "饰品 %d" % (i + 1), _on_equip_slot_clicked, _on_equip_slot_hovered, _on_equip_slot_dropped)
		trk_grid.add_child(slot_w)
		_equip_slots[sk] = slot_w

	# 4 项核心属性 + 独立等级四维潜能点（力/敏/体/墨）
	var stat_box: PanelContainer = PanelContainer.new()
	stat_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_panel(stat_box, "inset")
	lvbox.add_child(stat_box)

	var stat_v: VBoxContainer = VBoxContainer.new()
	stat_v.add_theme_constant_override("separation", 3)
	stat_box.add_child(stat_v)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 12)
	_stats_label.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	_stats_label.add_theme_constant_override("line_spacing", 1)
	stat_v.add_child(_stats_label)

	_potential_row = HBoxContainer.new()
	_potential_row.add_theme_constant_override("separation", 2)
	stat_v.add_child(_potential_row)

	for pair in [["str", "+力"], ["agi", "+敏"], ["vit", "+体"], ["ink", "+墨"]]:
		var pk: String = str(pair[0])
		var pbtn: Button = Button.new()
		pbtn.text = str(pair[1])
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0.0, 17.0)
		pbtn.add_theme_font_size_override("font_size", 12)
		pbtn.focus_mode = Control.FOCUS_ALL
		pbtn.pressed.connect(func() -> void:
			if GameState.allocate_potential(pk):
				AudioManager.play_sfx("ui_equip", 0.05)
				_refresh_all()
		)
		_potential_row.add_child(pbtn)
		_potential_buttons[pk] = pbtn

	# ---- 右栏：4 页签 + 6×5 网格 + 红绿对比详情 + 操作栏 ----
	var right_v: VBoxContainer = VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 1)
	body.add_child(right_v)

	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	right_v.add_child(tab_row)

	var tabs_meta: Array = [
		[InventorySystem.TAB_EQUIPMENT, "装 备"],
		[InventorySystem.TAB_CHEST_KEY, "匣钥消耗"],
		[InventorySystem.TAB_MATERIAL, "素材墨晶"],
		[InventorySystem.TAB_BLUEPRINT, "图纸遗物"],
	]
	for t in tabs_meta:
		var tid: String = str(t[0])
		var btn: Button = Button.new()
		btn.name = "InvTab_%s" % tid
		btn.text = str(t[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 17.0)
		btn.add_theme_font_size_override("font_size", 12)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			_switch_tab(tid)
		)
		tab_row.add_child(btn)
		_tab_buttons[tid] = btn

	# 6×5 网格
	var grid_panel: PanelContainer = PanelContainer.new()
	UiThemeFactory.apply_panel(grid_panel, "inset")
	right_v.add_child(grid_panel)

	var grid: GridContainer = GridContainer.new()
	grid.columns = InventorySystem.GRID_COLS
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 0)
	grid_panel.add_child(grid)

	_grid_cells.clear()
	for _idx in range(InventorySystem.GRID_SIZE):
		var cell: BagGridCell = BagGridCell.new()
		cell.cell_index = _idx
		cell.setup(_on_cell_left_clicked, _on_cell_right_clicked, _on_cell_hovered, _on_cell_accept, _on_cell_focused)
		grid.add_child(cell)
		_grid_cells.append(cell)

	# 悬停详情 + 红绿属性对比
	var insp_panel: PanelContainer = PanelContainer.new()
	insp_panel.custom_minimum_size = Vector2(0.0, 48.0)
	insp_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_panel(insp_panel, "inset")
	right_v.add_child(insp_panel)

	_inspector_rtl = RichTextLabel.new()
	_inspector_rtl.bbcode_enabled = true
	# Keep the native 13px font + 2px leading on a five-line viewport.
	_inspector_rtl.custom_minimum_size.y = 75
	_inspector_rtl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_inspector_rtl.add_theme_constant_override("line_separation", 2)
	_inspector_rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspector_rtl.fit_content = false
	_inspector_rtl.scroll_active = true
	_inspector_rtl.add_theme_font_size_override("normal_font_size", 12)
	_inspector_rtl.add_theme_color_override("default_color", COLOR_PAPER_WHITE)
	insp_panel.add_child(_inspector_rtl)

	# 底部操作按钮条
	var actions: HBoxContainer = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 4)
	right_v.add_child(actions)

	var btn_sort: Button = Button.new()
	btn_sort.text = "整理"
	btn_sort.custom_minimum_size = Vector2(44.0, 17.0)
	btn_sort.add_theme_font_size_override("font_size", 12)
	btn_sort.focus_mode = Control.FOCUS_ALL
	btn_sort.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		InventorySystem.sort_tab(_current_tab)
	)
	actions.add_child(btn_sort)

	var btn_dismantle: Button = Button.new()
	btn_dismantle.text = "一键分解凡品"
	btn_dismantle.custom_minimum_size = Vector2(84.0, 17.0)
	btn_dismantle.add_theme_font_size_override("font_size", 12)
	btn_dismantle.focus_mode = Control.FOCUS_ALL
	btn_dismantle.pressed.connect(_on_dismantle_common_pressed)
	actions.add_child(btn_dismantle)

	_btn_lock = Button.new()
	_btn_lock.text = "锁定"
	_btn_lock.custom_minimum_size = Vector2(44.0, 17.0)
	_btn_lock.add_theme_font_size_override("font_size", 12)
	_btn_lock.focus_mode = Control.FOCUS_ALL
	_btn_lock.pressed.connect(_on_toggle_lock_pressed)
	actions.add_child(_btn_lock)

	_btn_primary = Button.new()
	_btn_primary.text = "穿戴 / 开匣"
	_btn_primary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_primary.custom_minimum_size = Vector2(72.0, 17.0)
	_btn_primary.add_theme_font_size_override("font_size", 12)
	_btn_primary.focus_mode = Control.FOCUS_ALL
	_btn_primary.pressed.connect(_on_primary_action_pressed)
	actions.add_child(_btn_primary)
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


# Paused idle pose. Share textures, palette shaders, anchors and the actual
# draw order, even if the panel was opened part-way through an attack.
func _refresh_equipped_preview() -> void:
	if not is_inside_tree() or not is_open():
		return
	var actor := get_tree().get_first_node_in_group("player")
	if actor == null or not actor.has_method("idle_back_transform"):
		return
	var doll: Node = actor.get_node("PaperDoll")
	var feet := (_doll_tex.size * 0.5 + Vector2(6, 30)).round()
	for path in ["CapeLayer", "BackEquipLayer/BackSocket/BackWeaponSprite", "BaseBodyLayer", "BootsLayer", "ArmorLayer", "HeadAccLayer"]:
		var source := doll.get_node(path) as Node2D
		var part := _doll_tex.get_node_or_null(NodePath(source.name)) as Sprite2D
		if part == null:
			part = Sprite2D.new()
			part.name = source.name
			_doll_tex.add_child(part)
		part.transform = Transform2D.IDENTITY
		part.texture = null
		part.material = source.material
		part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		part.position = feet
		if source is Sprite2D:
			part.texture = source.texture
			part.centered = source.centered
			part.offset = source.offset
			part.transform *= actor.idle_back_transform() * source.transform
		elif source is AnimatedSprite2D and source.visible and source.sprite_frames != null:
			part.texture = source.sprite_frames.get_frame_texture("idle", 0)
			part.offset = source.offset
			part.scale = Vector2(absf(actor._sprite_base_scale.x), absf(actor._sprite_base_scale.y))
	# T-043 Batch3：手持武器 2× 预览（暂停瞬间若正持握/挥砍，与实机同一贴图/HandSocket 变换；待机时隐藏）
	var hand_socket := doll.get_node_or_null("WeaponHandLayer/HandSocket") as Node2D
	var hand_src := doll.get_node_or_null("WeaponHandLayer/HandSocket/WeaponSprite") as Sprite2D
	var hand_part := _doll_tex.get_node_or_null("PreviewHandWeapon") as Sprite2D
	if hand_part == null:
		hand_part = Sprite2D.new()
		hand_part.name = "PreviewHandWeapon"
		_doll_tex.add_child(hand_part)
	hand_part.transform = Transform2D.IDENTITY
	hand_part.texture = null
	hand_part.visible = false
	if hand_socket != null and hand_src != null and hand_src.texture != null and hand_src.visible and hand_socket.visible:
		hand_part.texture = hand_src.texture
		hand_part.material = hand_src.material
		hand_part.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hand_part.centered = hand_src.centered
		hand_part.offset = hand_src.offset
		hand_part.position = feet
		hand_part.transform *= hand_socket.transform * hand_src.transform
		hand_part.visible = true


func _switch_tab(tab_id: String) -> void:
	_current_tab = tab_id
	_selected_entry = {}
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()


func _on_stats_recalculated(_stats: Dictionary) -> void:
	if is_open():
		_refresh_all()


func _on_mastery_changed(_item_id: String, _cur: int, _mx: int) -> void:
	if is_open():
		_refresh_all()


func _refresh_all() -> void:
	if _backdrop == null:
		return
	_refresh_equipped_preview.call_deferred()
	var lore_btn_ref: Button = find_child("BtnLoreReview", true, false) as Button
	if lore_btn_ref != null:
		lore_btn_ref.text = "残卷 %d/%d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	# 页签高亮
	for tid in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid] as Button
		if str(tid) == _current_tab:
			btn.add_theme_color_override("font_color", COLOR_AMBER)
		else:
			btn.add_theme_color_override("font_color", COLOR_PAPER_WHITE)

	# 左侧装备槽
	var unlocked_trinkets: int = InventorySystem.get_trinket_slot_count()
	for sk in _equip_slots.keys():
		var widget: EquipSlotWidget = _equip_slots[sk] as EquipSlotWidget
		var is_u: bool = true
		if str(sk).begins_with("trinket_"):
			var idx: int = int(str(sk).trim_prefix("trinket_"))
			is_u = idx < unlocked_trinkets
		widget.refresh(InventorySystem.get_equipped_instance(str(sk)), is_u)

	# 左侧 4 核心属性 + 等级潜能点
	var st: Dictionary = GameState.computed_stats
	var crit_pct: int = int(round((0.20 + float(st.get("crit_chance", 0.0))) * 100.0))
	var crit_dmg_pct: int = int(round((1.65 + float(st.get("crit_damage", 0.0))) * 100.0))
	_stats_label.text = "等级%d  潜能%d  葫芦%d/%d\n攻+%d 防%d 血%d/%d\n暴击率%d%% 暴伤%d%%" % [
		GameState.level, GameState.potential_points, GameState.gourd_charges, GameState.gourd_max_charges,
		int(st.get("attack", 0)), int(st.get("defense", 0)), GameState.current_hp, GameState.max_hp,
		crit_pct, crit_dmg_pct,
	]
	if _potential_row != null:
		var has_pts: bool = GameState.potential_points > 0
		for pk in _potential_buttons.keys():
			var pbtn: Button = _potential_buttons[pk] as Button
			pbtn.disabled = not has_pts
			pbtn.add_theme_color_override("font_color", COLOR_AMBER if has_pts else Color(0.46, 0.54, 0.58, 0.72))

	# 右侧 6×5 网格
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	var sel_uid: String = str(_selected_entry.get("uid", ""))
	var sel_iid: String = str(_selected_entry.get("item_id", ""))
	var still_exists: bool = false
	for i in range(_grid_cells.size()):
		if i < entries.size():
			var e: Dictionary = entries[i]
			var is_sel: bool = false
			if not sel_uid.is_empty():
				is_sel = str(e.get("uid", "")) == sel_uid
			elif not sel_iid.is_empty():
				is_sel = str(e.get("item_id", "")) == sel_iid
			if is_sel:
				_selected_entry = e
				still_exists = true
				_selected_cell_index = i
			_grid_cells[i].set_entry(e, is_sel)
		else:
			_grid_cells[i].set_entry({}, false)

	if not still_exists:
		_selected_entry = entries[0] if not entries.is_empty() else {}
		_selected_cell_index = 0
		if not _selected_entry.is_empty() and not _grid_cells.is_empty():
			_grid_cells[0].set_entry(_selected_entry, true)

	_render_inspector(_selected_entry)
	if _seal_icon != null:
		var seal_iid: String = str(_selected_entry.get("item_id", ""))
		var sel_is_eq: bool = str(_selected_entry.get("kind", "")) == "equipment"
		_seal_icon.visible = sel_is_eq and MasterySystem.is_item_mastered(seal_iid)
		var seal_btn: Button = find_child("BtnLoreReview", true, false) as Button
		if seal_btn != null:
			seal_btn.text = "残卷 %d/%d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	_update_action_buttons()


func _update_action_buttons() -> void:
	if _selected_entry.is_empty():
		_btn_lock.disabled = true
		_btn_primary.disabled = true
		_btn_primary.text = "无选中"
		return
	var kind: String = str(_selected_entry.get("kind", ""))
	var iid: String = str(_selected_entry.get("item_id", ""))
	if kind == "equipment":
		_btn_lock.disabled = false
		_btn_lock.text = "解锁" if bool(_selected_entry.get("locked", false)) else "锁定"
		_btn_primary.disabled = false
		_btn_primary.text = "穿戴"
	elif not DataLoader.get_chest_def(iid).is_empty():
		_btn_lock.disabled = true
		var check: Dictionary = LootChestSystem.can_open_chest(iid)
		_btn_primary.disabled = not bool(check.get("ok", false))
		_btn_primary.text = "开启宝匣" if bool(check.get("ok", false)) else "无法开启"
	else:
		_btn_lock.disabled = true
		_btn_primary.disabled = true
		_btn_primary.text = "查看"


func _format_stat_value(stat_key: String, val: float) -> String:
	if PERCENT_STATS.has(stat_key):
		return "%d%%" % int(round(val * 100.0))
	return "%d" % int(round(val))


func _get_weapon_detail_text(def: Dictionary) -> String:
	if str(def.get("slot", "")) != "weapon":
		return ""
	var iid: String = str(def.get("id", ""))
	var wt: String = DataLoader.get_item_weapon_type(iid)
	var tpl: Dictionary = DataLoader.get_weapon_template(wt)
	if tpl.is_empty():
		return ""
	var steps: Array = tpl.get("combo_steps", []) as Array
	return "武器种类：%s  连击段数：%d 段\n攻速：%s  范围：%s" % [
		str(tpl.get("display_name", wt)), steps.size(), str(tpl.get("speed_tag", "")), str(tpl.get("range_tag", ""))]


func _rarity_badge_text(rarity: String) -> String:
	match rarity:
		"common": return "凡品"
		"spirit": return "良品"
		"rare": return "稀有"
		"mystic": return "极品"
		"unique": return "绝世朱砂"
	return UiThemeFactory.rarity_label(rarity)


func _render_inspector(entry: Dictionary, from_equipped_slot: String = "") -> void:
	_inspector_rtl.get_v_scroll_bar().value = 0
	if entry.is_empty():
		_inspector_rtl.text = "[color=#9ab0b6]此页签暂无物品。击杀墨妖或开启宝匣以获取战利品。[/color]"
		return
	var def: Dictionary = entry.get("def", {}) as Dictionary
	var iid: String = str(entry.get("item_id", ""))
	var rarity: String = str(def.get("rarity", "common"))
	var rcol: Color = InventorySystem.RARITY_COLORS.get(rarity, COLOR_PAPER_WHITE) as Color
	var rhex: String = rcol.lerp(Color.WHITE, 0.30).to_html(false)
	var line1: String = "[color=#%s]%s[/color]" % [rhex, UiThemeFactory.display_name(def.get("name"), "无名物")]
	# V9 清晰品质亮框（5 阶精确色）+ 武器种类/连击段数/攻速/范围标签
	line1 = "[color=#%s]【%s】[/color] " % [rcol.to_html(false), _rarity_badge_text(rarity)] + line1

	if str(entry.get("kind", "")) == "equipment":
		var uid: String = str(entry.get("uid", ""))
		if bool(entry.get("locked", false)):
			line1 += "  [color=#f2b63d]【已锁定】[/color]"
		var target_slot: String = InventorySystem.resolve_target_slot_for(uid)
		if not target_slot.is_empty():
			var eq_inst: Dictionary = InventorySystem.get_equipped_instance(target_slot)
			if not eq_inst.is_empty() and str(eq_inst.get("uid", "")) != uid:
				var eq_def: Dictionary = DataLoader.get_item(str(eq_inst.get("item_id", "")))
				line1 += "\n[color=#b0c6cd]对比已穿戴「%s」[/color]" % UiThemeFactory.display_name(eq_def.get("name"), "无名物")
		var mastered: bool = MasterySystem.is_item_mastered(iid)
		var m_cur: int = MasterySystem.get_mastery_progress(iid)
		var m_max: int = MasterySystem.get_mastery_max(iid)
		var m_tag: String = "[color=#e0523f]【已精通】[/color]" if mastered else ("精通 %d/%d" % [m_cur, m_max])
		var enh_lvl_i: int = int(entry.get("enhance_level", 0))
		line1 += "  %s" % m_tag
		if enh_lvl_i > 0:
			line1 += "  [color=#f0c27b]+%d (+%d%%)[/color]" % [enh_lvl_i, int(round(float(enh_lvl_i) * DataLoader.get_enhance_bonus_pct() * 100.0))]

		var stat_parts: Array[String] = []
		if from_equipped_slot.is_empty():
			var diff: Dictionary = InventorySystem.compare_with_equipped(uid)
			for sk in diff.keys():
				var row: Dictionary = diff[sk] as Dictionary
				var cand: float = float(row.get("candidate", 0.0))
				var delta: float = float(row.get("delta", 0.0))
				var sname: String = str(STAT_LABELS.get(str(sk), "加成"))
				var base_txt: String = "%s %s" % [sname, _format_stat_value(str(sk), cand)]
				if delta > 0.0001:
					stat_parts.append("%s [color=#6fd18c](+%s)[/color]" % [base_txt, _format_stat_value(str(sk), delta)])
				elif delta < -0.0001:
					stat_parts.append("%s [color=#e36355](%s)[/color]" % [base_txt, _format_stat_value(str(sk), delta)])
				else:
					stat_parts.append(base_txt)
		else:
			var st: Dictionary = InventorySystem.get_instance_total_stats(uid)
			for sk in st.keys():
				stat_parts.append("%s +%s" % [str(STAT_LABELS.get(str(sk), "加成")), _format_stat_value(str(sk), float(st[sk]))])

		var inst_data: Dictionary = InventorySystem.get_equipment_instance(uid)
		var af_names: Array[String] = []
		for af_v in (inst_data.get("affixes", []) as Array):
			if typeof(af_v) == TYPE_DICTIONARY:
				af_names.append("「%s」" % str((af_v as Dictionary).get("name", "")))
		var affix_tag: String = (" [color=#72c2b9]%s[/color]" % "".join(af_names)) if not af_names.is_empty() else ""

		var pas_id: String = str(def.get("mastery_passive_id", ""))
		var pas_def: Dictionary = DataLoader.get_passive(pas_id)
		var pas_txt: String = "精通被动：%s（神识 %d）" % [UiThemeFactory.display_name(pas_def.get("name"), "未领悟"), int(def.get("mind_cost", 1))]
		var epi: String = str(def.get("epitaph", ""))
		var weapon_line: String = ""
		if str(def.get("slot", "")) == "weapon":
			var wtxt: String = _get_weapon_detail_text(def)
			if not wtxt.is_empty():
				weapon_line = "\n[color=#d7c08a]%s[/color]" % wtxt
		_inspector_rtl.text = "%s%s%s\n%s\n[color=#c9b07a]%s[/color]  [color=#8e9ea3]%s[/color]" % [
			line1,
			affix_tag,
			weapon_line,
			"\n".join(stat_parts),
			pas_txt,
			epi,
		]
	else:
		var desc: String = str(def.get("description", ""))
		var extra: String = ""
		var chest_def: Dictionary = DataLoader.get_chest_def(iid)
		if not chest_def.is_empty():
			var check: Dictionary = LootChestSystem.can_open_chest(iid)
			extra = "\n[color=#6fd18c]右键立即开启[/color]" if bool(check.get("ok", false)) else ("\n[color=#e36355]%s[/color]" % str(check.get("reason", "")))
		_inspector_rtl.text = "%s ×%d\n[color=#b8c4c8]%s[/color]%s" % [line1, int(entry.get("count", 1)), desc, extra]


func _on_cell_left_clicked(entry: Dictionary) -> void:
	_selected_entry = entry
	AudioManager.play_sfx("ui_click", 0.04)
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	for i in range(entries.size()):
		if str(entries[i].get("uid", "")) == str(entry.get("uid", "")) and str(entries[i].get("item_id", "")) == str(entry.get("item_id", "")):
			_selected_cell_index = i
			break
	_refresh_all()


func _is_focus_on_grid() -> bool:
	var fo: Control = get_viewport().gui_get_focus_owner()
	return fo is BagGridCell and _grid_cells.has(fo as BagGridCell)


func _move_grid_selection(dx: int, dy: int) -> void:
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	if entries.is_empty() or _grid_cells.is_empty():
		return
	var cur: int = _selected_cell_index
	var fo: Control = get_viewport().gui_get_focus_owner()
	if fo is BagGridCell:
		cur = (fo as BagGridCell).cell_index
	cur = clampi(cur, 0, entries.size() - 1)
	var col: int = cur % InventorySystem.GRID_COLS
	var row: int = cur / InventorySystem.GRID_COLS
	var nc: int = clampi(col + dx, 0, InventorySystem.GRID_COLS - 1)
	var nr: int = clampi(row + dy, 0, InventorySystem.GRID_ROWS - 1)
	var target: int = nr * InventorySystem.GRID_COLS + nc
	if target >= entries.size():
		target = entries.size() - 1
	AudioManager.play_sfx("ui_click", 0.04)
	_grid_cells[target].grab_focus()
	_on_cell_focused(target)


func _on_cell_focused(index: int) -> void:
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	if entries.is_empty() or index < 0 or index >= entries.size():
		return
	_selected_entry = entries[index]
	_selected_cell_index = index
	for i in range(_grid_cells.size()):
		if i < entries.size():
			_grid_cells[i].set_entry(entries[i], i == index)
		else:
			_grid_cells[i].set_entry({}, false)
	_render_inspector(_selected_entry)
	_update_action_buttons()


func _on_cell_accept(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	_selected_entry = entry
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	for i in range(entries.size()):
		if str(entries[i].get("uid", "")) == str(entry.get("uid", "")) and str(entries[i].get("item_id", "")) == str(entry.get("item_id", "")):
			_selected_cell_index = i
			break
	AudioManager.play_sfx("ui_click", 0.04)
	_open_action_menu(entry, _selected_cell_index)


func _open_action_menu(entry: Dictionary, index: int) -> void:
	close_action_menu(false)
	_action_menu_entry = entry.duplicate(true)
	_action_menu_index = index
	_action_menu_buttons.clear()
	_action_menu_order.clear()
	_action_menu_open = true

	_action_menu_panel = PanelContainer.new()
	_action_menu_panel.name = "InventoryActionMenu"
	_action_menu_panel.position = Vector2(230.0, 54.0)
	_action_menu_panel.custom_minimum_size = Vector2(226.0, 0.0)
	_action_menu_panel.focus_mode = Control.FOCUS_NONE
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.050, 0.064, 0.98)
	sb.border_color = UiThemeFactory.FOCUS_AMBER
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(1.0, 0.78, 0.34, 0.40)
	sb.shadow_size = 4
	sb.content_margin_left = 4.0
	sb.content_margin_right = 4.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	sb.set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
	sb.set_meta("action_menu", true)
	_action_menu_panel.add_theme_stylebox_override("panel", sb)
	_backdrop.add_child(_action_menu_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	_action_menu_panel.add_child(vb)

	var kind: String = str(entry.get("kind", "stack"))
	var iid: String = str(entry.get("item_id", ""))
	var weapon_info_line: String = ""
	if kind == "equipment":
		weapon_info_line = _get_weapon_detail_text(entry.get("def", {}) as Dictionary)
	var menu_extra_h: float = 0.0
	if not weapon_info_line.is_empty():
		var info_lbl: Label = Label.new()
		info_lbl.name = "InvActionWeaponInfo"
		info_lbl.text = weapon_info_line
		info_lbl.custom_minimum_size = Vector2(122.0, 0.0)
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.add_theme_font_size_override("font_size", 12)
		var wrcol: Color = InventorySystem.RARITY_COLORS.get(str((entry.get("def", {}) as Dictionary).get("rarity", "common")), COLOR_PAPER_WHITE) as Color
		info_lbl.add_theme_color_override("font_color", wrcol.lerp(Color.WHITE, 0.3))
		vb.add_child(info_lbl)
		menu_extra_h = 22.0
	var specs: Array = []
	if kind == "equipment":
		var uid: String = str(entry.get("uid", ""))
		var equipped: bool = InventorySystem.is_instance_equipped(uid)
		specs.append(["equip", "卸下" if equipped else "穿戴", not uid.is_empty()])
		specs.append(["lock", "解锁" if bool(entry.get("locked", false)) else "锁定", true])
		specs.append(["compare", "对比", true])
		specs.append(["cancel", "返回", true])
	elif not DataLoader.get_chest_def(iid).is_empty():
		var check: Dictionary = LootChestSystem.can_open_chest(iid)
		specs.append(["use", "开启宝匣", bool(check.get("ok", false))])
		specs.append(["compare", "对比", true])
		specs.append(["cancel", "返回", true])
	elif str((entry.get("def", {}) as Dictionary).get("category", "")) == "consumable":
		var cnt_now: int = int(InventorySystem.get_stack_count(iid))
		specs.append(["use", "服用", cnt_now > 0])
		specs.append(["compare", "对比", true])
		specs.append(["cancel", "返回", true])
	else:
		specs.append(["compare", "对比", true])
		specs.append(["cancel", "返回", true])

	var first_enabled: Button = null
	for sp in specs:
		var key: String = str(sp[0])
		var btn: Button = Button.new()
		btn.name = "InvAction_%s" % key
		btn.text = str(sp[1])
		btn.disabled = not bool(sp[2])
		btn.custom_minimum_size = Vector2(122.0, 14.0)
		btn.add_theme_font_size_override("font_size", 12)
		btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_button(btn, "tab")
		var focus_sb: StyleBoxFlat = StyleBoxFlat.new()
		focus_sb.bg_color = Color(0.21, 0.16, 0.085, 0.98)
		focus_sb.border_color = UiThemeFactory.FOCUS_AMBER
		focus_sb.set_border_width_all(2)
		focus_sb.set_corner_radius_all(2)
		focus_sb.shadow_color = Color(1.0, 0.78, 0.34, 0.45)
		focus_sb.shadow_size = 2
		btn.add_theme_stylebox_override("focus", focus_sb)
		btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.74, 1.0))
		btn.pressed.connect(_on_action_menu_pressed.bind(key))
		vb.add_child(btn)
		_action_menu_buttons[key] = btn
		_action_menu_order.append(key)
		if first_enabled == null and not btn.disabled:
			first_enabled = btn
	_action_menu_panel.size = Vector2(226.0, float(specs.size()) * 16.0 + 8.0 + menu_extra_h)
	_action_menu_panel.position = Vector2(230, 54)
	if first_enabled != null:
		first_enabled.grab_focus()


func _on_action_menu_pressed(key: String) -> void:
	var entry: Dictionary = _action_menu_entry
	var idx: int = _action_menu_index
	var kind: String = str(entry.get("kind", "stack"))
	var iid: String = str(entry.get("item_id", ""))
	var uid: String = str(entry.get("uid", ""))
	match key:
		"equip":
			close_action_menu(false)
			InventorySystem.equip_instance(uid)
			AudioManager.play_sfx("ui_equip", 0.05)
			_refresh_all()
			_focus_cell_or_first(idx)
		"lock":
			close_action_menu(false)
			InventorySystem.toggle_lock(uid)
			AudioManager.play_sfx("ui_click", 0.04)
			_refresh_all()
			_focus_cell_or_first(idx)
		"compare":
			_render_inspector(entry)
			AudioManager.play_sfx("ui_click", 0.04)
			var b: Button = _action_menu_buttons.get("compare", null) as Button
			if b != null:
				b.grab_focus()
		"use":
			close_action_menu(false)
			if not DataLoader.get_chest_def(iid).is_empty():
				var res: Dictionary = LootChestSystem.open_chest(iid, GameState.current_chapter_id)
				if not bool(res.get("ok", false)):
					StoryToast.show_notice(str(res.get("reason", "无法开启")), COLOR_VERMILION)
			elif str((entry.get("def", {}) as Dictionary).get("category", "")) == "consumable":
				if GameState != null and GameState.has_method("use_consumable_item"):
					GameState.call("use_consumable_item", iid)
			_refresh_all()
			_focus_cell_or_first(idx)
		"cancel":
			close_action_menu(true)
		_:
			close_action_menu(true)


func close_action_menu(return_focus: bool = true) -> void:
	if _action_menu_panel != null and is_instance_valid(_action_menu_panel):
		_action_menu_panel.queue_free()
	_action_menu_panel = null
	_action_menu_open = false
	_action_menu_buttons.clear()
	_action_menu_order.clear()
	if return_focus and is_open():
		_focus_cell_or_first(_action_menu_index)


func _focus_cell_or_first(preferred_index: int) -> void:
	if not is_open():
		return
	var entries: Array[Dictionary] = InventorySystem.get_tab_entries(_current_tab)
	if entries.is_empty():
		var tb: Button = _tab_buttons.get(_current_tab, null) as Button
		if tb != null:
			tb.grab_focus()
		return
	var idx: int = clampi(preferred_index, 0, entries.size() - 1)
	_selected_entry = entries[idx]
	_selected_cell_index = idx
	for i in range(_grid_cells.size()):
		if i < entries.size():
			_grid_cells[i].set_entry(entries[i], i == idx)
		else:
			_grid_cells[i].set_entry({}, false)
	_render_inspector(_selected_entry)
	_update_action_buttons()
	_grid_cells[idx].grab_focus()


func _toggle_selected_lock_shortcut() -> void:
	if _selected_entry.is_empty():
		return
	if str(_selected_entry.get("kind", "")) != "equipment":
		return
	var uid: String = str(_selected_entry.get("uid", ""))
	if uid.is_empty():
		return
	InventorySystem.toggle_lock(uid)
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()
	_focus_cell_or_first(_selected_cell_index)


func is_action_menu_open() -> bool:
	return _action_menu_open


func get_action_menu_panel() -> PanelContainer:
	return _action_menu_panel


func get_action_menu_buttons() -> Dictionary:
	return _action_menu_buttons


func get_selected_entry() -> Dictionary:
	return _selected_entry.duplicate(true)


func get_selected_cell_index() -> int:
	return _selected_cell_index


func _on_cell_right_clicked(entry: Dictionary) -> void:
	_selected_entry = entry
	var kind: String = str(entry.get("kind", ""))
	if kind == "equipment":
		InventorySystem.equip_instance(str(entry.get("uid", "")))
		_refresh_all()
	else:
		var iid: String = str(entry.get("item_id", ""))
		if not DataLoader.get_chest_def(iid).is_empty():
			var res: Dictionary = LootChestSystem.open_chest(iid, GameState.current_chapter_id)
			if not bool(res.get("ok", false)):
				StoryToast.show_notice(str(res.get("reason", "无法开启")), COLOR_VERMILION)
			_refresh_all()


func _on_cell_hovered(entry: Dictionary) -> void:
	_render_inspector(entry)


func _on_equip_slot_clicked(slot_key: String, _button_index: int) -> void:
	var inst: Dictionary = InventorySystem.get_equipped_instance(slot_key)
	if not inst.is_empty():
		InventorySystem.unequip_slot(slot_key)
		_refresh_all()


func _on_equip_slot_hovered(slot_key: String) -> void:
	var inst: Dictionary = InventorySystem.get_equipped_instance(slot_key)
	if inst.is_empty():
		return
	var iid: String = str(inst.get("item_id", ""))
	_render_inspector({
		"kind": "equipment",
		"uid": str(inst.get("uid", "")),
		"item_id": iid,
		"locked": bool(inst.get("locked", false)),
		"def": DataLoader.get_item(iid),
	}, slot_key)


func _on_equip_slot_dropped(uid: String, slot_key: String) -> void:
	InventorySystem.equip_instance(uid, slot_key)
	_refresh_all()


func _on_toggle_lock_pressed() -> void:
	_toggle_selected_lock_shortcut()


func _on_dismantle_common_pressed() -> void:
	var res: Dictionary = InventorySystem.dismantle_common_equipment()
	var cnt: int = int(res.get("dismantled_count", 0))
	if cnt > 0:
		StoryToast.show_notice(InventorySystem.format_dismantle_result_message(res), COLOR_AMBER)
	else:
		StoryToast.show_notice("无可分解的未锁定凡品装备", Color(0.74, 0.80, 0.82, 1.0))
	_refresh_all()


func _on_primary_action_pressed() -> void:
	if not _selected_entry.is_empty():
		_on_cell_right_clicked(_selected_entry)
