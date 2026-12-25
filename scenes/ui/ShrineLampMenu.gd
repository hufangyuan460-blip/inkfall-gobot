extends CanvasLayer
class_name ShrineLampMenu
## 《墨劫》引魂灯交互菜单（与 shrine-lamp-prop.png 按 [E] 交互触发，打开时自动暂停游戏）：
## - 四大页签：休整存盘 / 章节传送（预留 Ch2/Ch3 接口）/ 神识被动装配（2 预设）/ 钥匙 3 合 1 合炼；
## - 严格遵循 70/20/10 暗黑水墨配色，无后台仪表盘感。

signal menu_opened()
signal menu_closed()
signal rest_triggered()
signal room_teleport_requested(room_id: String)
signal settings_requested()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.72)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.96)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

const TAB_ORDER: Array[String] = ["rest", "teleport", "passives", "keys", "forge"]

var _backdrop: ColorRect
var _current_tab: String = "rest"
var _tab_buttons: Dictionary = {}
var _tab_containers: Dictionary = {}
var _btn_close: Button = null

# Tab 1: Rest
var _rest_info_label: Label
# Tab 2: Teleport
var _chapter_row: HBoxContainer
var _room_grid: GridContainer
var _selected_chapter_id: String = "ch1"
# Tab 3: Passives
var _mind_cap_label: Label
var _preset_buttons: Array[Button] = []
var _passive_list_vbox: VBoxContainer
# Tab 4: Key Craft
var _key_craft_vbox: VBoxContainer
# Tab 5: Forge & Reforge (器炉锻造与词条洗练)
var _forge_vbox: VBoxContainer
var _reforge_vbox: VBoxContainer
var _difficulty_buttons: Dictionary = {}
var _difficulty_info: Label
var _save_menu: SaveMenuPanel = null
var _btn_save_menu: Button = null
var _corruption_buttons: Dictionary = {}
var _corruption_desc_label: Label = null


func _ready() -> void:
	layer = 58
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	MasterySystem.passives_changed.connect(_on_data_changed)
	InventorySystem.inventory_updated.connect(_on_data_changed)
	GameState.corruption_level_changed.connect(_on_corruption_changed)


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if MasterySystem.passives_changed.is_connected(_on_data_changed):
		MasterySystem.passives_changed.disconnect(_on_data_changed)
	if InventorySystem.inventory_updated.is_connected(_on_data_changed):
		InventorySystem.inventory_updated.disconnect(_on_data_changed)
	if GameState.corruption_level_changed.is_connected(_on_corruption_changed):
		GameState.corruption_level_changed.disconnect(_on_corruption_changed)


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_menu(initial_tab: String = "rest") -> void:
	if is_open():
		return
	_current_tab = initial_tab
	_selected_chapter_id = GameState.current_chapter_id
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("shrine_menu_open")
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()
	menu_opened.emit()
	_focus_shrine_default.call_deferred()


func _focus_shrine_default() -> void:
	if not is_open():
		return
	var tb: Button = _tab_buttons.get(_current_tab, null) as Button
	if tb != null:
		tb.grab_focus()


## LB/RB 切换 5 个页签
func cycle_tab(dir: int) -> void:
	if not is_open():
		return
	var cur: int = TAB_ORDER.find(_current_tab)
	if cur < 0:
		cur = 0
	cur = posmod(cur + (1 if dir >= 0 else -1), TAB_ORDER.size())
	_current_tab = TAB_ORDER[cur]
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()
	_focus_shrine_default.call_deferred()


func set_save_menu(menu: SaveMenuPanel) -> void:
	_save_menu = menu


func get_current_tab() -> String:
	return _current_tab


func close_menu() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("shrine_menu_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	menu_closed.emit()


func _on_data_changed() -> void:
	if is_open():
		_refresh_all()


func _make_box_style(bg: Color, border: Color, pad: float = 5.0) -> StyleBoxFlat:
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
	_backdrop.name = "ShrineBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "ShrineFrame"
	frame.position = Vector2(30.0, 12.0)
	frame.size = Vector2(420.0, 246.0)
	UiThemeFactory.apply_panel(frame, "panel")
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	frame.add_child(root_v)

	# Header
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "引 魂 灯 · 长 明 归 尘"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", COLOR_AMBER)
	header.add_child(title)

	var btn_close: Button = Button.new()
	btn_close.name = "ShrineCloseButton"
	btn_close.text = "离开 [E / Esc]"
	btn_close.custom_minimum_size = Vector2(66.0, 16.0)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_menu)
	header.add_child(btn_close)
	_btn_close = btn_close

	# 4 Mode Tabs
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 4)
	root_v.add_child(tab_row)

	var tabs: Array = [
		["rest", "休整存盘"],
		["teleport", "章节传送"],
		["passives", "神识装配"],
		["keys", "钥匙合炼"],
		["forge", "器炉锻造"],
	]
	for t in tabs:
		var tid: String = str(t[0])
		var btn: Button = Button.new()
		btn.name = "ShrineTab_%s" % tid
		btn.text = str(t[1])
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(0.0, 18.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			_current_tab = tid
			AudioManager.play_sfx("ui_click", 0.04)
			_refresh_all()
		)
		tab_row.add_child(btn)
		_tab_buttons[tid] = btn

	var content_panel: PanelContainer = PanelContainer.new()
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_panel(content_panel, "inset")
	root_v.add_child(content_panel)

	var stack: Control = Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	content_panel.add_child(stack)

	# ---- Tab 1: Rest & Save ----
	var rest_box: VBoxContainer = VBoxContainer.new()
	rest_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	rest_box.add_theme_constant_override("separation", 3)
	stack.add_child(rest_box)
	_tab_containers["rest"] = rest_box

	_rest_info_label = Label.new()
	_rest_info_label.add_theme_constant_override("line_spacing", 1)
	_rest_info_label.add_theme_constant_override("paragraph_spacing", 3)
	_rest_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_rest_info_label.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	rest_box.add_child(_rest_info_label)

	var btn_rest: Button = Button.new()
	btn_rest.name = "ShrineRestButton"
	btn_rest.text = "拨亮引魂灯 · 休整存盘（满血并刷新普通妖邪）"
	btn_rest.custom_minimum_size = Vector2(0.0, 20.0)
	btn_rest.focus_mode = Control.FOCUS_ALL
	btn_rest.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_equip", 0.04)
		GameState.rest_at_shrine()
		rest_triggered.emit()
		close_menu()
	)
	rest_box.add_child(btn_rest)

	var util_row: HBoxContainer = HBoxContainer.new()
	util_row.add_theme_constant_override("separation", 4)
	rest_box.add_child(util_row)

	_btn_save_menu = Button.new()
	_btn_save_menu.name = "ShrineSaveMenuButton"
	_btn_save_menu.text = "存档 / 读档（3 槽）"
	_btn_save_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_save_menu.custom_minimum_size = Vector2(0.0, 18.0)
	_btn_save_menu.focus_mode = Control.FOCUS_ALL
	_btn_save_menu.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		if _save_menu != null:
			close_menu()
			_save_menu.open_menu("shrine", GameState.active_save_slot)
	)
	util_row.add_child(_btn_save_menu)

	var btn_settings: Button = Button.new()
	btn_settings.name = "LampSettingsButton"
	btn_settings.text = "设置（难度 / 音量）"
	btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_settings.custom_minimum_size = Vector2(0.0, 18.0)
	btn_settings.tooltip_text = "难度与音量调整已整合进设置面板（暂停菜单 / 标题页共用同一套设置）"
	btn_settings.focus_mode = Control.FOCUS_ALL
	btn_settings.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		settings_requested.emit()
	)
	util_row.add_child(btn_settings)

	# 劫墨蚀度 0~3 档开关（紧凑融入 480×270 休整页签）
	var corr_hdr: Label = Label.new()
	corr_hdr.text = "劫墨蚀度（高风险高回报 · 解锁遗言词条与葫芦回墨）"
	corr_hdr.add_theme_color_override("font_color", COLOR_AMBER)
	rest_box.add_child(corr_hdr)

	var corr_row: HBoxContainer = HBoxContainer.new()
	corr_row.add_theme_constant_override("separation", 3)
	rest_box.add_child(corr_row)
	_corruption_buttons.clear()
	for lv in range(4):
		var tier: Dictionary = DataLoader.get_corruption_tier(lv)
		var cbtn: Button = Button.new()
		cbtn.name = "CorruptionTierBtn_%d" % lv
		cbtn.text = "%d·%s" % [lv, str(tier.get("name", "蚀%d" % lv))]
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(0.0, 17.0)
		cbtn.focus_mode = Control.FOCUS_ALL
		var cap_lv: int = lv
		cbtn.pressed.connect(func() -> void: set_corruption_tier(cap_lv))
		corr_row.add_child(cbtn)
		_corruption_buttons[lv] = cbtn

	_corruption_desc_label = Label.new()
	_corruption_desc_label.name = "CorruptionDescLabel"
	_corruption_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_corruption_desc_label.add_theme_color_override("font_color", Color(0.84, 0.84, 0.78, 0.94))
	rest_box.add_child(_corruption_desc_label)

	# ---- Tab 2: Chapter Teleport ----
	var tp_box: VBoxContainer = VBoxContainer.new()
	tp_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	tp_box.add_theme_constant_override("separation", 5)
	stack.add_child(tp_box)
	_tab_containers["teleport"] = tp_box

	_chapter_row = HBoxContainer.new()
	_chapter_row.add_theme_constant_override("separation", 4)
	tp_box.add_child(_chapter_row)

	var tp_scroll: ScrollContainer = ScrollContainer.new()
	tp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tp_scroll.follow_focus = true
	tp_box.add_child(tp_scroll)

	_room_grid = GridContainer.new()
	_room_grid.columns = 2
	_room_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_grid.add_theme_constant_override("h_separation", 6)
	_room_grid.add_theme_constant_override("v_separation", 4)
	tp_scroll.add_child(_room_grid)

	# ---- Tab 3: Mastery Passives & 2 Presets ----
	var pas_box: VBoxContainer = VBoxContainer.new()
	pas_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	pas_box.add_theme_constant_override("separation", 4)
	stack.add_child(pas_box)
	_tab_containers["passives"] = pas_box

	var pas_top: HBoxContainer = HBoxContainer.new()
	pas_top.add_theme_constant_override("separation", 6)
	pas_box.add_child(pas_top)

	_mind_cap_label = Label.new()
	_mind_cap_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mind_cap_label.add_theme_color_override("font_color", COLOR_AMBER)
	pas_top.add_child(_mind_cap_label)

	_preset_buttons.clear()
	for p_idx in range(2):
		var pbtn: Button = Button.new()
		pbtn.text = "预设 %d" % (p_idx + 1)
		pbtn.custom_minimum_size = Vector2(46.0, 16.0)
		var captured_idx: int = p_idx
		pbtn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", 0.04)
			MasterySystem.switch_preset(captured_idx)
			_refresh_all()
		)
		pas_top.add_child(pbtn)
		_preset_buttons.append(pbtn)

	var pas_scroll: ScrollContainer = ScrollContainer.new()
	pas_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pas_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pas_scroll.follow_focus = true
	pas_box.add_child(pas_scroll)

	_passive_list_vbox = VBoxContainer.new()
	_passive_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_passive_list_vbox.add_theme_constant_override("separation", 3)
	pas_scroll.add_child(_passive_list_vbox)

	# ---- Tab 4: 3-to-1 Key Crafting ----
	var key_box: VBoxContainer = VBoxContainer.new()
	key_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	key_box.add_theme_constant_override("separation", 5)
	stack.add_child(key_box)
	_tab_containers["keys"] = key_box

	var key_tip: Label = Label.new()
	key_tip.text = "以引魂灯火合炼钥匙：3 把低阶钥匙可熔铸为 1 把高阶钥匙。"
	key_tip.add_theme_color_override("font_color", Color(0.74, 0.80, 0.82, 0.92))
	key_box.add_child(key_tip)

	_key_craft_vbox = VBoxContainer.new()
	_key_craft_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_key_craft_vbox.add_theme_constant_override("separation", 5)
	key_box.add_child(_key_craft_vbox)

	# ---- Tab 5: Forge & Affix Reforge ----
	var forge_scroll: ScrollContainer = ScrollContainer.new()
	forge_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	forge_scroll.follow_focus = true
	forge_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stack.add_child(forge_scroll)
	_tab_containers["forge"] = forge_scroll

	var forge_root: VBoxContainer = VBoxContainer.new()
	forge_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	forge_root.add_theme_constant_override("separation", 5)
	forge_scroll.add_child(forge_root)

	var f_hdr: Label = Label.new()
	f_hdr.text = "图谱锻造（消耗灵盘解锁图谱与章节素材）"
	f_hdr.add_theme_color_override("font_color", COLOR_AMBER)
	forge_root.add_child(f_hdr)

	_forge_vbox = VBoxContainer.new()
	_forge_vbox.add_theme_constant_override("separation", 3)
	forge_root.add_child(_forge_vbox)

	var r_hdr: Label = Label.new()
	r_hdr.text = "洗练 · 分解凡品得残墨晶，可重铸灵/玄/绝品副词条"
	r_hdr.add_theme_color_override("font_color", COLOR_AMBER)
	forge_root.add_child(r_hdr)

	_reforge_vbox = VBoxContainer.new()
	_reforge_vbox.add_theme_constant_override("separation", 3)
	forge_root.add_child(_reforge_vbox)
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


func _refresh_all() -> void:
	if _backdrop == null:
		return
	for tid in _tab_buttons.keys():
		var btn: Button = _tab_buttons[tid] as Button
		var active: bool = str(tid) == _current_tab
		btn.add_theme_color_override("font_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)
		(_tab_containers[tid] as Control).visible = active

	if _current_tab == "rest":
		_refresh_rest_tab()
	elif _current_tab == "teleport":
		_refresh_teleport_tab()
	elif _current_tab == "passives":
		_refresh_passives_tab()
	elif _current_tab == "keys":
		_refresh_keys_tab()
	elif _current_tab == "forge":
		_refresh_forge_tab()
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


func _refresh_rest_tab() -> void:
	var room: Dictionary = DataLoader.get_room(GameState.current_room_id)
	var rname: String = str(room.get("name", GameState.current_room_id))
	_rest_info_label.text = "所在：%s · 气血 %d/%d · 灯油葫芦 %d/%d（%s） · 残卷 %d/%d
重伤与休整均保留战利品、灵盘与精通；难度于设置调整。" % [
		rname,
		GameState.current_hp,
		GameState.max_hp,
		GameState.gourd_charges,
		GameState.gourd_max_charges,
		GameState.get_gourd_heal_short(),
		GameState.get_collected_lore_count(),
		GameState.get_lore_total(),
	]
	_refresh_corruption_controls()


func _on_corruption_changed(_lv: int) -> void:
	if is_open():
		_refresh_corruption_controls()


func _refresh_corruption_controls() -> void:
	var cur_lv: int = GameState.ink_corruption_level
	for lv_v in _corruption_buttons.keys():
		var lv: int = int(lv_v)
		var b: Button = _corruption_buttons[lv] as Button
		if b == null:
			continue
		var active: bool = (lv == cur_lv)
		var tier: Dictionary = DataLoader.get_corruption_tier(lv)
		var col: Color = Color.from_string(str(tier.get("color_hex", "#d49b4b")), COLOR_AMBER)
		b.add_theme_color_override("font_color", col if active else COLOR_PAPER_WHITE)
	if _corruption_desc_label != null:
		var t_cur: Dictionary = DataLoader.get_corruption_tier(cur_lv)
		_corruption_desc_label.text = "当前【%s】：%s" % [str(t_cur.get("name", "清明")), str(t_cur.get("description", ""))]


func set_corruption_tier(level: int) -> bool:
	var lv: int = clampi(level, 0, 3)
	GameState.set_ink_corruption_level(lv, true)
	AudioManager.play_sfx("ui_click", 0.05)
	_refresh_corruption_controls()
	var btn: Button = _corruption_buttons.get(lv, null) as Button
	if btn != null and is_instance_valid(btn):
		btn.grab_focus()
	return true


func _refresh_teleport_tab() -> void:
	for c in _chapter_row.get_children():
		c.queue_free()
	for c in _room_grid.get_children():
		c.queue_free()

	# V8.1 传送严格解锁制：只列出实际到达并点亮/激活过的引魂灯节点
	var unlocked_by_chapter: Dictionary = {}
	var has_any_unlocked: bool = false
	for ch in DataLoader.get_chapters():
		var cid_chk: String = str(ch.get("id", ""))
		var ids_chk: Array = ch.get("rooms", []) as Array
		for rid_chk_v in ids_chk:
			var rid_chk: String = str(rid_chk_v)
			if GameState.is_teleport_unlocked(rid_chk):
				if not unlocked_by_chapter.has(cid_chk):
					unlocked_by_chapter[cid_chk] = []
				(unlocked_by_chapter[cid_chk] as Array).append(rid_chk)
				has_any_unlocked = true
	if not has_any_unlocked:
		var none_lbl: Label = Label.new()
		none_lbl.name = "TeleportNoUnlockedHint"
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.text = "尚未点亮任何引魂灯。\n抵达并点亮灯室（休整/交互激活）后，此处才会出现可传送的灯眼。"
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_color_override("font_color", Color(0.78, 0.80, 0.76, 0.92))
		_room_grid.columns = 1
		_room_grid.add_child(none_lbl)
		return
	_room_grid.columns = 2
	if not unlocked_by_chapter.has(_selected_chapter_id):
		_selected_chapter_id = str((unlocked_by_chapter.keys())[0])
	for ch in DataLoader.get_chapters():
		var cid: String = str(ch.get("id", ""))
		if not unlocked_by_chapter.has(cid):
			continue
		var btn: Button = Button.new()
		btn.text = str(ch.get("name", cid))
		btn.disabled = false
		btn.custom_minimum_size = Vector2(0.0, 17.0)
		btn.focus_mode = Control.FOCUS_ALL
		if cid == _selected_chapter_id:
			btn.add_theme_color_override("font_color", COLOR_AMBER)
		btn.pressed.connect(func() -> void:
			_selected_chapter_id = cid
			AudioManager.play_sfx("ui_click", 0.04)
			_refresh_teleport_tab()
		)
		_chapter_row.add_child(btn)

	var unlocked_rooms: Array = unlocked_by_chapter.get(_selected_chapter_id, []) as Array
	for rid_v in unlocked_rooms:
		var rid: String = str(rid_v)
		if not GameState.is_teleport_unlocked(rid):
			continue
		var r: Dictionary = DataLoader.get_room(rid)
		if r.is_empty():
			continue
		var rname: String = str(r.get("name", rid)).split(" · ")[0]
		var is_here: bool = rid == DataLoader.resolve_room_id(GameState.current_room_id)
		var rbtn: Button = Button.new()
		rbtn.name = "TeleportRoom_%s" % rid
		rbtn.set_meta("teleport_room_id", rid)
		rbtn.set_meta("is_current_room", is_here)
		rbtn.text = ("◈ 当前所在 · " + rname) if is_here else rname
		rbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rbtn.custom_minimum_size = Vector2(0.0, 18.0)
		rbtn.focus_mode = Control.FOCUS_ALL
		# V8.4 已点亮节点全部保留展示；仅当前所在灯禁用自传，其余（含刚离开节点）均可双向互传
		rbtn.disabled = is_here
		rbtn.pressed.connect(func() -> void:
			if rid == DataLoader.resolve_room_id(GameState.current_room_id):
				StoryToast.show_lamp_tip("当前已在「%s」" % rname)
				return
			if not GameState.request_teleport(rid):
				StoryToast.show_lamp_tip(GameState.last_teleport_blocked_reason if not GameState.last_teleport_blocked_reason.is_empty() else "灯未点亮")
				_refresh_teleport_tab()
				return
			AudioManager.play_sfx("ui_equip", 0.04)
			close_menu()
			room_teleport_requested.emit(rid)
			SceneRouter.go_to_room(rid, "default")
		)
		_room_grid.add_child(rbtn)


func _refresh_passives_tab() -> void:
	var used: int = MasterySystem.get_used_mind_cost()
	var cap: int = MasterySystem.get_mind_capacity()
	_mind_cap_label.text = "神识容量：%d / %d  （当前：预设 %d）" % [used, cap, MasterySystem.active_preset_index + 1]

	for i in range(_preset_buttons.size()):
		var active: bool = i == MasterySystem.active_preset_index
		_preset_buttons[i].add_theme_color_override("font_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)

	for c in _passive_list_vbox.get_children():
		c.queue_free()

	var unlocked_ids: Array[String] = MasterySystem.get_unlocked_passive_ids()
	if unlocked_ids.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.text = "尚未精通任何装备。穿戴装备击杀妖邪，熟练度满 100% 即可永久提取被动！"
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", Color(0.66, 0.74, 0.77, 0.90))
		_passive_list_vbox.add_child(empty_lbl)
		return

	for pid in unlocked_ids:
		var pas: Dictionary = DataLoader.get_passive(pid)
		if pas.is_empty():
			continue
		var equipped_now: bool = MasterySystem.is_passive_equipped(pid)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s [神识 %d] — %s" % [
			str(pas.get("name", pid)),
			int(pas.get("mind_cost", 1)),
			str(pas.get("description", "")),
		]
		lbl.add_theme_color_override("font_color", COLOR_AMBER if equipped_now else COLOR_PAPER_WHITE)
		row.add_child(lbl)

		var btn: Button = Button.new()
		btn.text = "卸下" if equipped_now else "装配"
		btn.custom_minimum_size = Vector2(44.0, 16.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			if equipped_now:
				MasterySystem.unequip_passive(pid)
				AudioManager.play_sfx("ui_unequip", 0.04)
			else:
				var res: Dictionary = MasterySystem.equip_passive(pid)
				if bool(res.get("ok", false)):
					AudioManager.play_sfx("ui_equip", 0.04)
				else:
					StoryToast.show_notice(str(res.get("reason", "神识不足")), COLOR_VERMILION)
			_refresh_passives_tab()
		)
		row.add_child(btn)
		_passive_list_vbox.add_child(row)


func _refresh_keys_tab() -> void:
	for c in _key_craft_vbox.get_children():
		c.queue_free()

	for rec in DataLoader.get_key_recipes():
		var from_k: String = str(rec.get("from_key", ""))
		var to_k: String = str(rec.get("to_key", ""))
		var need: int = int(rec.get("from_count", 3))
		var from_def: Dictionary = DataLoader.get_key_def(from_k)
		var to_def: Dictionary = DataLoader.get_key_def(to_k)
		var owned_from: int = InventorySystem.get_stack_count(from_k)
		var owned_to: int = InventorySystem.get_stack_count(to_k)

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)

		var from_icon: TextureRect = TextureRect.new()
		from_icon.custom_minimum_size = Vector2(20.0, 20.0)
		from_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		from_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		from_icon.texture = IconLibrary.get_key_icon(from_k)
		row.add_child(from_icon)

		var arrow_lbl: Label = Label.new()
		arrow_lbl.text = "→"
		arrow_lbl.add_theme_color_override("font_color", COLOR_AMBER)
		row.add_child(arrow_lbl)

		var to_icon: TextureRect = TextureRect.new()
		to_icon.custom_minimum_size = Vector2(20.0, 20.0)
		to_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		to_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		to_icon.texture = IconLibrary.get_key_icon(to_k)
		row.add_child(to_icon)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.text = "%s（%d/%d） →  %s（现有 %d）" % [
			str(from_def.get("name", from_k)),
			owned_from,
			need,
			str(to_def.get("name", to_k)),
			owned_to,
		]
		lbl.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
		row.add_child(lbl)

		var btn: Button = Button.new()
		btn.text = "合炼 ×1"
		btn.disabled = owned_from < need
		btn.custom_minimum_size = Vector2(56.0, 18.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			LootChestSystem.craft_key(from_k)
			_refresh_keys_tab()
		)
		row.add_child(btn)
		_key_craft_vbox.add_child(row)


func _refresh_forge_tab() -> void:
	for c in _forge_vbox.get_children():
		c.queue_free()
	for c in _reforge_vbox.get_children():
		c.queue_free()

	for rec in DataLoader.get_forge_recipes(GameState.current_chapter_id):
		var rid: String = str(rec.get("id", ""))
		var check: Dictionary = CraftingSystem.can_forge(rid)
		var ok: bool = bool(check.get("ok", false))
		var mats: Dictionary = rec.get("materials", {}) as Dictionary
		var mat_parts: Array[String] = []
		for mid in mats.keys():
			var mdef: Dictionary = DataLoader.get_item(str(mid))
			mat_parts.append("%s %d/%d" % [str(mdef.get("name", mid)), InventorySystem.get_stack_count(str(mid)), int(mats[mid])])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)

		var lbl: Label = Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s（%s）" % [str(rec.get("name", rid)), " · ".join(mat_parts)]
		lbl.add_theme_color_override("font_color", COLOR_PAPER_WHITE if ok else Color(0.62, 0.69, 0.72, 0.90))
		row.add_child(lbl)

		var btn: Button = Button.new()
		btn.text = "锻造" if ok else "未齐"
		btn.disabled = not ok
		btn.custom_minimum_size = Vector2(46.0, 16.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			CraftingSystem.forge_recipe(rid)
			_refresh_forge_tab()
		)
		row.add_child(btn)
		_forge_vbox.add_child(row)

	var crystal_owned: int = InventorySystem.get_stack_count("ink_crystal")
	var shown: int = 0
	for uid in InventorySystem.get_all_equipment_uids():
		var inst: Dictionary = InventorySystem.get_equipment_instance(uid)
		var iid: String = str(inst.get("item_id", ""))
		var def: Dictionary = DataLoader.get_item(iid)
		var cost_info: Dictionary = CraftingSystem.get_reforge_cost(uid)
		if int(cost_info.get("affix_count", 0)) <= 0:
			continue
		shown += 1
		var af_names: Array[String] = []
		for af_v in (inst.get("affixes", []) as Array):
			if typeof(af_v) == TYPE_DICTIONARY:
				af_names.append(str((af_v as Dictionary).get("name", "")))
		var cost: int = int(cost_info.get("cost", 2))
		var eq_mark: String = "[已穿]" if InventorySystem.is_instance_equipped(uid) else ""

		var rrow: HBoxContainer = HBoxContainer.new()
		rrow.add_theme_constant_override("separation", 6)

		var rlbl: Label = Label.new()
		rlbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rlbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rlbl.text = "%s%s [%s]（耗残墨晶 %d/%d）" % [
			eq_mark,
			str(def.get("name", iid)),
			"·".join(af_names) if not af_names.is_empty() else "无",
			crystal_owned,
			cost,
		]
		rlbl.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
		rrow.add_child(rlbl)

		var rbtn: Button = Button.new()
		rbtn.text = "洗练"
		rbtn.disabled = crystal_owned < cost
		rbtn.custom_minimum_size = Vector2(46.0, 16.0)
		rbtn.focus_mode = Control.FOCUS_ALL
		var cap_uid: String = uid
		rbtn.pressed.connect(func() -> void:
			CraftingSystem.reforge_equipment(cap_uid)
			_refresh_forge_tab()
		)
		rrow.add_child(rbtn)
		_reforge_vbox.add_child(rrow)

	if shown == 0:
		var none_lbl: Label = Label.new()
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.text = "暂无灵品及以上装备可洗练（开启宝匣或锻造可获得带词条装备）。"
		none_lbl.add_theme_color_override("font_color", Color(0.64, 0.72, 0.75, 0.90))
		_reforge_vbox.add_child(none_lbl)
