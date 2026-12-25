extends CanvasLayer
class_name DebugConsole
## 《墨劫》开发期 GM 调试面板（res://scenes/ui/DebugPanel.tscn + DebugConsole.gd）：
## - 严格由 OS.is_debug_build() 控制，发布构建自动禁用；
## - 按 F1 呼出/收起（打开时自动暂停游戏，Esc 也可收起）；
## - 全部快捷操作 100% 复用正式系统接口（GameState / SkillBoardSystem / InventorySystem / MasterySystem / LootChestSystem / SceneRouter），零旁路逻辑。

signal panel_opened()
signal panel_closed()
signal action_executed(summary: String)

const COLOR_BG_BACKDROP: Color = Color(0.020, 0.028, 0.036, 0.72)
const COLOR_INK_BASE: Color = Color(0.060, 0.076, 0.094, 0.96)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color("ffcf82")
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

var _backdrop: ColorRect
var _chapter_select: OptionButton
var _room_select: OptionButton
var _god_toggle: CheckButton
var _ohk_toggle: CheckButton
var _loot_mode_buttons: Dictionary = {}
var _difficulty_buttons: Dictionary = {}
var _status_label: Label
var _chapter_ids: Array[String] = []
var _room_ids: Array[String] = []
var _refresh_boss_btn: Button = null
var _weapon_pack_btn: Button = null


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	layer = 62
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false


func is_open() -> bool:
	return OS.is_debug_build() and _backdrop != null and _backdrop.visible

func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)


func open_panel() -> void:
	if not OS.is_debug_build() or is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("debug_panel_open")
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_controls()
	panel_opened.emit()
	_focus_debug_default.call_deferred()


func _focus_debug_default() -> void:
	if not is_open():
		return
	InputConfigSystem.focus_first_in(_backdrop)


## LB/RB：GM 面板无页签，循环焦点到首个可交互控件
func cycle_tab(_dir: int) -> void:
	if not is_open():
		return
	var focus_owner: Control = get_viewport().gui_get_focus_owner()
	var btns: Array = []
	for b in find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and not (b as Button).disabled:
			btns.append(b)
	if btns.is_empty():
		return
	var idx: int = btns.find(focus_owner)
	idx = posmod(idx + (1 if _dir >= 0 else -1), btns.size()) if idx >= 0 else 0
	(btns[idx] as Button).grab_focus()


func close_panel() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("debug_panel_close")
	AudioManager.play_sfx("ui_click", 0.04)
	InputConfigSystem.release_focus()
	panel_closed.emit()


func toggle_panel() -> void:
	if not OS.is_debug_build():
		return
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


func _make_section_label(text: String) -> Label:
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", COLOR_AMBER)
	return lbl


# The 12px theme uses the embedded CJK strike. Save space on padding, never type.
func _style_control(btn: Button) -> void:
	var normal := _make_box_style(Color("172129"), Color("455b66"), 2)
	var hover := _make_box_style(Color("253947"), Color("90acb7"), 2)
	var focus := _make_box_style(Color.TRANSPARENT, Color("ffe2a1"), 2)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	btn.add_theme_stylebox_override("focus", focus)


func _make_btn(text: String, cb: Callable, min_h: float = 17.0) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0.0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_control(btn)
	btn.focus_mode = Control.FOCUS_ALL
	btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", 0.04)
		cb.call()
	)
	return btn


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "DebugBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "DebugFrame"
	frame.position = Vector2(4, 3)
	frame.size = Vector2(472, 264)
	frame.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_BASE, COLOR_VERMILION, 4.0))
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 3)
	frame.add_child(root_v)

	# 顶部标题栏
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "GM 调试控制台  ·  仅开发版"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color("ffad8b"))
	header.add_child(title)

	var btn_close: Button = _make_btn("收起 [F1]", close_panel, 16.0)
	btn_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn_close.custom_minimum_size = Vector2(84, 17)
	header.add_child(btn_close)

	# 主体双栏
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root_v.add_child(body)

	# ---- 左栏：1.资源发放 / 2.进度直达 / 3.预设快照 ----
	var left_card: PanelContainer = PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_CARD, COLOR_BORDER_COOL, 3.0))
	body.add_child(left_card)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 2)
	left_card.add_child(lv)

	lv.add_child(_make_section_label("一、资源发放"))
	lv.add_child(_make_btn("五墨能各 +50 · 四阶宝箱钥匙各 +5", func() -> void:
		grant_all_energies(50)
		grant_all_chests_and_keys(5)
	, 15.0))
	var res_row: HBoxContainer = HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 3)
	lv.add_child(res_row)
	res_row.add_child(_make_btn("神识 20 + 满墨意", func() -> void: fill_mind_capacity_test(20), 15.0))
	res_row.add_child(_make_btn("补满葫芦", func() -> void: refill_gourd_full(), 15.0))

	lv.add_child(_make_section_label("二、进度直达"))
	var prog_row1: HBoxContainer = HBoxContainer.new()
	prog_row1.add_theme_constant_override("separation", 3)
	lv.add_child(prog_row1)
	prog_row1.add_child(_make_btn("满熟练度", func() -> void: max_equipped_mastery(), 15.0))
	prog_row1.add_child(_make_btn("升级 +1", func() -> void: debug_level_up(), 15.0))
	prog_row1.add_child(_make_btn("满级 Lv.20", func() -> void: debug_max_level(20), 15.0))

	var prog_row2: HBoxContainer = HBoxContainer.new()
	prog_row2.add_theme_constant_override("separation", 3)
	lv.add_child(prog_row2)
	prog_row2.add_child(_make_btn("解锁 4 主动", func() -> void: unlock_all_four_ink_arts(), 15.0))
	prog_row2.add_child(_make_btn("解锁整盘", func() -> void: unlock_all_skill_nodes(), 15.0))
	prog_row2.add_child(_make_btn("集齐残卷", func() -> void: collect_all_lore(), 15.0))

	lv.add_child(_make_section_label("三、满配 · 全套+3 / 灵盘 / 残卷"))
	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 3)
	lv.add_child(preset_row)
	preset_row.add_child(_make_btn("开局号", func() -> void: load_preset_starter(true), 16.0))
	preset_row.add_child(_make_btn("满配 Lv.15", func() -> void: load_preset_maxed(), 16.0))
	preset_row.add_child(_make_btn("重置", func() -> void: reset_save_to_fresh(true), 16.0))

	lv.add_child(_make_section_label("四、战斗开关"))
	var combat_row: HBoxContainer = HBoxContainer.new()
	combat_row.add_theme_constant_override("separation", 4)
	lv.add_child(combat_row)
	_god_toggle = CheckButton.new()
	_god_toggle.text = "无敌"
	_god_toggle.custom_minimum_size = Vector2(0.0, 16.0)
	_god_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_control(_god_toggle)
	_god_toggle.focus_mode = Control.FOCUS_ALL
	_god_toggle.toggled.connect(func(pressed: bool) -> void:
		set_god_mode(pressed)
	)
	combat_row.add_child(_god_toggle)
	_ohk_toggle = CheckButton.new()
	_ohk_toggle.text = "秒杀"
	_ohk_toggle.custom_minimum_size = Vector2(0.0, 16.0)
	_ohk_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_control(_ohk_toggle)
	_ohk_toggle.focus_mode = Control.FOCUS_ALL
	_ohk_toggle.toggled.connect(func(pressed: bool) -> void:
		set_one_hit_kill(pressed)
	)
	combat_row.add_child(_ohk_toggle)

	var loot_row: HBoxContainer = HBoxContainer.new()
	loot_row.add_theme_constant_override("separation", 3)
	lv.add_child(loot_row)
	var loot_lbl: Label = Label.new()
	loot_lbl.text = "掉率"
	loot_lbl.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	loot_row.add_child(loot_lbl)
	var modes: Array = [["1x", "1x"], ["5x", "5x"], ["100_chest", "100% 掉箱"]]
	for m in modes:
		var mid: String = str(m[0])
		var mbtn: Button = _make_btn(str(m[1]), func() -> void:
			set_loot_mode(mid)
		, 16.0)
		loot_row.add_child(mbtn)
		_loot_mode_buttons[mid] = mbtn

	# ---- 右栏：难度 / 场景跳转 ----
	var right_card: PanelContainer = PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_CARD, COLOR_BORDER_COOL, 3.0))
	body.add_child(right_card)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 3)
	right_card.add_child(rv)

	rv.add_child(_make_section_label("五、难度（战斗中锁定）"))
	var diff_row: HBoxContainer = HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 2)
	rv.add_child(diff_row)
	for ddef in DataLoader.get_difficulty_defs():
		var did: String = str(ddef.get("id", ""))
		var dbtn: Button = _make_btn(str(ddef.get("name", did)), func() -> void: set_difficulty_shortcut(did), 15.0)
		diff_row.add_child(dbtn)
		_difficulty_buttons[did] = dbtn

	rv.add_child(_make_section_label("六、场景跳转 · 共 9 图"))
	_chapter_select = OptionButton.new()
	_chapter_select.custom_minimum_size = Vector2(0.0, 16.0)
	_style_control(_chapter_select)
	_chapter_select.focus_mode = Control.FOCUS_ALL
	_chapter_select.item_selected.connect(_on_chapter_selected)
	rv.add_child(_chapter_select)

	_room_select = OptionButton.new()
	_room_select.custom_minimum_size = Vector2(0.0, 16.0)
	_style_control(_room_select)
	_room_select.focus_mode = Control.FOCUS_ALL
	rv.add_child(_room_select)

	var tp_row: HBoxContainer = HBoxContainer.new()
	tp_row.add_theme_constant_override("separation", 3)
	rv.add_child(tp_row)
	tp_row.add_child(_make_btn("直跳选中房间", _on_teleport_selected_pressed, 15.0))
	tp_row.add_child(_make_btn("直达 Boss 房", _on_teleport_boss_pressed, 15.0))
	var boss_restart_row: HBoxContainer = HBoxContainer.new()
	boss_restart_row.add_theme_constant_override("separation", 3)
	rv.add_child(boss_restart_row)
	var refresh_btn: Button = _make_btn("刷新 Boss（测试重置）", func() -> void: refresh_current_boss(), 15.0)
	refresh_btn.name = "DebugRefreshBossButton"
	boss_restart_row.add_child(refresh_btn)
	_refresh_boss_btn = refresh_btn
	# V9 多武器模板：一键发放 5 类×多品质示例武器 + 墨意回满（仅调试构建可见可用）
	var weapon_pack_row: HBoxContainer = HBoxContainer.new()
	weapon_pack_row.add_theme_constant_override("separation", 3)
	rv.add_child(weapon_pack_row)
	var weapon_pack_btn: Button = _make_btn("发放 5 类武器测试包", func() -> void: grant_weapon_test_pack(), 15.0)
	weapon_pack_btn.name = "DebugGrantWeaponPackButton"
	weapon_pack_btn.visible = OS.is_debug_build()
	weapon_pack_row.add_child(weapon_pack_btn)
	_weapon_pack_btn = weapon_pack_btn

	var quick_labels: Array = [
		["pro_01", "序1"], ["pro_02", "序2"], ["pro_03", "序3"], ["pro_04", "序4"],
		["camp_temple", "营地"], ["ch1_01", "1-1"], ["ch1_02", "1-2"], ["ch1_03", "1-3"], ["ch1_04", "1-4"],
	]
	var quick_row1: HBoxContainer = HBoxContainer.new()
	quick_row1.add_theme_constant_override("separation", 2)
	rv.add_child(quick_row1)
	for qi in range(5):
		var qid: String = str(quick_labels[qi][0])
		quick_row1.add_child(_make_btn(str(quick_labels[qi][1]), func() -> void: teleport_to_room(qid), 15.0))
	var quick_row2: HBoxContainer = HBoxContainer.new()
	quick_row2.add_theme_constant_override("separation", 2)
	rv.add_child(quick_row2)
	for qi in range(5, 9):
		var qid2: String = str(quick_labels[qi][0])
		quick_row2.add_child(_make_btn(str(quick_labels[qi][1]), func() -> void: teleport_to_room(qid2), 15.0))
	# 底部状态行
	var status_bar: PanelContainer = PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.048, 0.062, 0.076, 0.96), Color(0.32, 0.42, 0.46, 0.70), 3.0))
	root_v.add_child(status_bar)

	_status_label = Label.new()
	_status_label.text = "就绪 · 全部指令均走正式系统接口 · 发布构建自动禁用"
	_status_label.add_theme_color_override("font_color", Color(0.74, 0.84, 0.86, 0.95))
	status_bar.add_child(_status_label)


func _refresh_controls() -> void:
	if not OS.is_debug_build() or _chapter_select == null:
		return

	_chapter_select.clear()
	_chapter_ids.clear()
	var chapters: Array[Dictionary] = DataLoader.get_chapters()
	var target_ch_idx: int = 0
	for i in range(chapters.size()):
		var ch: Dictionary = chapters[i]
		var cid: String = str(ch.get("id", ""))
		_chapter_ids.append(cid)
		var label: String = str(ch.get("name", cid))
		_chapter_select.add_item(label, i)
		_chapter_select.get_popup().set_item_tooltip(i, cid)
		if cid == GameState.current_chapter_id:
			target_ch_idx = i
	if not _chapter_ids.is_empty():
		_chapter_select.select(target_ch_idx)
		_populate_rooms_for_chapter(_chapter_ids[target_ch_idx])

	for did in _difficulty_buttons.keys():
		var dbtn: Button = _difficulty_buttons[did] as Button
		var active: bool = str(did) == GameState.difficulty_id
		dbtn.add_theme_color_override("font_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)
		dbtn.add_theme_color_override("font_focus_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)
	_god_toggle.set_pressed_no_signal(GameState.debug_god_mode)
	_ohk_toggle.set_pressed_no_signal(GameState.debug_one_hit_kill)
	_refresh_loot_mode_buttons()


func _refresh_loot_mode_buttons() -> void:
	for mid in _loot_mode_buttons.keys():
		var btn: Button = _loot_mode_buttons[mid] as Button
		var active: bool = str(mid) == GameState.debug_loot_mode
		btn.add_theme_color_override("font_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)
		btn.add_theme_color_override("font_focus_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)


func _on_chapter_selected(idx: int) -> void:
	if idx >= 0 and idx < _chapter_ids.size():
		_populate_rooms_for_chapter(_chapter_ids[idx])


func _populate_rooms_for_chapter(chapter_id: String) -> void:
	_room_select.clear()
	_room_ids.clear()
	var ch: Dictionary = DataLoader.get_chapter(chapter_id)
	var rooms: Array = ch.get("rooms", []) as Array
	var cur_idx: int = 0
	for i in range(rooms.size()):
		var rid: String = str(rooms[i])
		var r: Dictionary = DataLoader.get_room(rid)
		if r.is_empty():
			continue
		_room_ids.append(rid)
		var rname: String = str(r.get("name", rid))
		var boss_tag: String = " [Boss房]" if i == rooms.size() - 1 else ""
		_room_select.add_item(rname + boss_tag, _room_ids.size() - 1)
		_room_select.get_popup().set_item_tooltip(_room_ids.size() - 1, rid)
		if rid == GameState.current_room_id:
			cur_idx = _room_ids.size() - 1
	if _room_ids.is_empty():
		_room_select.add_item("（该章节尚未配置房间）", 0)
		_room_select.disabled = true
	else:
		_room_select.disabled = false
		_room_select.select(cur_idx)


func _log_action(msg: String, emit_toast: bool = true) -> void:
	if _status_label != null:
		_status_label.text = "[GM] %s" % msg
	if emit_toast:
		StoryToast.show_notice("[GM] %s" % msg, COLOR_AMBER)
	action_executed.emit(msg)


# ==============================================================================
# 1. 资源发放（复用 GameState / InventorySystem / DataLoader 正式接口）
# ==============================================================================

func is_weapon_test_pack_available() -> bool:
	return OS.is_debug_build()


func get_weapon_test_pack_button() -> Button:
	return _weapon_pack_btn


## V9 GM 测试包：发放 5 类武器×多品质示例（每类≥2 品质，含 unique）+ 墨意回满；重复发放不重复叠加。
func grant_weapon_test_pack() -> Dictionary:
	if not is_weapon_test_pack_available():
		return {"ok": false, "reason": "release_build", "granted": []}
	var granted: Array[String] = []
	var skipped: Array[String] = []
	var ids: Array[String] = DataLoader.get_weapon_test_pack_item_ids()
	for iid in ids:
		if InventorySystem.has_owned_item_id(iid):
			skipped.append(iid)
			continue
		var created: Array = InventorySystem.add_item(iid, 1, true) as Array
		if not created.is_empty():
			granted.append(iid)
	GameState.refill_ink_intent()
	InventorySystem.inventory_updated.emit()
	_log_action("已发放 5 类武器测试包 · 新增%d件 · 跳过%d件 · 墨意回满" % [granted.size(), skipped.size()])
	return {"ok": true, "granted": granted, "skipped": skipped, "ink_intent": GameState.ink_intent, "total_ids": ids.size()}


func grant_all_energies(amount: int = 50) -> void:
	if not OS.is_debug_build():
		return
	for br in GameState.INK_BRANCH_IDS:
		GameState.add_ink_energy(br, amount)
	GameState.save_game()
	_log_action("五种墨能各 +%d" % amount)


func grant_all_chests_and_keys(count: int = 5) -> void:
	if not OS.is_debug_build():
		return
	for ch in DataLoader.get_all_chest_defs():
		InventorySystem.add_item(str(ch.get("id", "")), count, true)
	for ky in DataLoader.get_all_key_defs():
		InventorySystem.add_item(str(ky.get("id", "")), count, true)
	GameState.save_game()
	_log_action("四级宝箱与对应钥匙各 +%d" % count)


func fill_mind_capacity_test(target_capacity: int = 20) -> void:
	if not OS.is_debug_build():
		return
	var base_cap: int = MasterySystem.get_mind_capacity() - GameState.debug_mind_capacity_bonus
	var need_bonus: int = maxi(0, target_capacity - base_cap)
	GameState.set_debug_mind_capacity_bonus(need_bonus)
	GameState.add_ink_intent(GameState.max_ink_intent)
	_log_action("神识容量已补满至 %d · 墨意已满" % MasterySystem.get_mind_capacity())


func unlock_all_four_ink_arts() -> void:
	if not OS.is_debug_build():
		return
	# GM 一键解锁全部既有主动招式（4 基础 + 5 进阶），并装配 4 个基础分类槽位
	ActiveSkillSystem.unlock_all_active_skills()
	ActiveSkillSystem.unlock_all_four_ink_arts()
	GameState.add_ink_intent(GameState.max_ink_intent)
	var keys := InputConfigSystem.get_wheel_combo_labels()
	_log_action("主动招式全解锁 · 已装配 4 槽 · %s" % " / ".join(keys))


func debug_level_up() -> void:
	if not OS.is_debug_build():
		return
	var need: int = maxi(1, GameState.xp_to_next - GameState.xp)
	GameState.add_xp(need)
	_log_action("已升级至 Lv.%d（剩余潜能点 %d）" % [GameState.level, GameState.potential_points])


func debug_max_level(target_level: int = 20) -> void:
	if not OS.is_debug_build():
		return
	var target: int = clampi(target_level, 1, 60)
	var guard: int = 0
	while GameState.level < target and guard < 200:
		var need: int = maxi(1, GameState.xp_to_next - GameState.xp)
		GameState.add_xp(need)
		guard += 1
	GameState.recalculate_player_stats()
	GameState.set_player_hp(GameState.max_hp)
	GameState.save_game()
	_log_action("已刷满升级至 Lv.%d（累计潜能点 %d）" % [GameState.level, GameState.potential_points])


# ==============================================================================
# 2. 进度直达（复用 MasterySystem / SkillBoardSystem / GameState 正式接口）
# ==============================================================================

func max_equipped_mastery() -> Array[String]:
	var mastered_now: Array[String] = []
	if not OS.is_debug_build():
		return mastered_now
	var equipped_ids: Array[String] = InventorySystem.get_equipped_item_ids()
	for iid in equipped_ids:
		var mx: int = MasterySystem.get_mastery_max(iid)
		if MasterySystem.add_mastery(iid, mx):
			mastered_now.append(iid)
	_log_action("当前穿戴 %d 件装备熟练度已刷满（新精通 %d 件）" % [equipped_ids.size(), mastered_now.size()], mastered_now.is_empty())
	return mastered_now


func unlock_all_skill_nodes() -> int:
	if not OS.is_debug_build():
		return 0
	var all_nodes: Array[Dictionary] = DataLoader.get_all_skill_nodes()
	var unlocked_count: int = 0
	# 按前置依赖迭代点亮，严格复用 SkillBoardSystem.unlock_node() 与 GameState.add_ink_energy()
	for _pass in range(all_nodes.size() + 1):
		var progressed: bool = false
		for nd in all_nodes:
			var nid: String = str(nd.get("id", ""))
			if SkillBoardSystem.is_node_unlocked(nid):
				continue
			var reqs: Array = nd.get("requires", []) as Array
			var reqs_ok: bool = true
			for r in reqs:
				if not SkillBoardSystem.is_node_unlocked(str(r)):
					reqs_ok = false
					break
			if not reqs_ok:
				continue
			var br: String = str(nd.get("branch", ""))
			var cost: int = maxi(0, int(nd.get("cost_energy", 1)))
			var owned: int = GameState.get_ink_energy(br)
			if owned < cost:
				GameState.add_ink_energy(br, cost - owned)
			if SkillBoardSystem.unlock_node(nid):
				unlocked_count += 1
				progressed = true
		if not progressed:
			break
	_log_action("五墨灵盘全部节点已解锁（新点亮 %d 个，共 %d 个）" % [unlocked_count, SkillBoardSystem.get_unlocked_node_ids().size()])
	return unlocked_count


func reset_save_to_fresh(navigate_to_hub: bool = false) -> void:
	if not OS.is_debug_build():
		return
	GameState.reset_debug_flags()
	GameState.start_new_journey()
	_refresh_controls()
	_log_action("存档已重置为初始状态")
	if navigate_to_hub:
		close_panel()
		SceneRouter.go_to_hub("default")


func set_difficulty_shortcut(difficulty_id: String) -> bool:
	if not OS.is_debug_build():
		return false
	var ok: bool = GameState.set_difficulty(difficulty_id, "menu")
	_log_action("难度切换 → %s（%s）" % [difficulty_id, "成功" if ok else "被战斗中锁定"])
	_refresh_controls()
	return ok


func refill_gourd_full() -> void:
	if not OS.is_debug_build():
		return
	GameState.set_gourd_max_charges(5, true)
	GameState.refill_gourd()
	_log_action("灯油葫芦已补满 5/5（满级上限）")


func collect_all_lore() -> int:
	if not OS.is_debug_build():
		return 0
	var added: int = 0
	for entry in DataLoader.get_lore_entries():
		if GameState.collect_lore(str(entry.get("id", ""))):
			added += 1
	_log_action("残碑/残卷已集齐 %d / %d（新增 %d）" % [GameState.get_collected_lore_count(), GameState.get_lore_total(), added])
	return added


func enhance_equipped_to(target_level: int = 3) -> int:
	if not OS.is_debug_build():
		return 0
	var cnt: int = 0
	for uid in InventorySystem.get_all_equipment_uids():
		var inst: Dictionary = InventorySystem.get_equipment_instance(uid)
		if inst.is_empty() or not InventorySystem.is_instance_equipped(uid):
			continue
		while InventorySystem.get_instance_enhance_level(uid) < target_level:
			var check: Dictionary = InventorySystem.can_enhance_instance(uid)
			if not bool(check.get("ok", false)):
				break
			var res: Dictionary = InventorySystem.enhance_instance(uid)
			if not bool(res.get("ok", false)):
				break
			cnt += 1
	_log_action("当前穿戴装备已强化至 +%d（共 %d 次）" % [target_level, cnt])
	return cnt


# ==============================================================================
# 3. 预设快照（「开局号」/「满配体验号」，全走正式系统接口）
# ==============================================================================

func load_preset_starter(navigate_to_hub: bool = false) -> void:
	if not OS.is_debug_build():
		return
	GameState.reset_debug_flags()
	GameState.start_new_journey()
	_refresh_controls()
	_log_action("已载入预设快照【开局号】")
	if navigate_to_hub:
		close_panel()
		SceneRouter.go_to_hub("default")


func load_preset_maxed() -> void:
	if not OS.is_debug_build():
		return
	GameState.reset_debug_flags()
	GameState.start_new_journey()

	# 1. Lv.15 + 解锁全部 25 节点灵盘（6 饰品槽 + 5 大核心机制）
	debug_max_level(15)
	unlock_all_skill_nodes()
	# 2. 发放测试资源（五墨能 +50、四阶匣/钥各 +5、强化素材）
	grant_all_energies(50)
	grant_all_chests_and_keys(5)
	for mid in ["ink_crystal", "ink_jade_shard", "abyss_ink_core", "crimson_ink_seal"]:
		InventorySystem.add_item(mid, 100, true)
	# 3. 数据驱动获取当前章节全部装备，挑最高品质穿戴满全部槽位
	var ch: String = GameState.current_chapter_id
	var all_eq: Array[Dictionary] = DataLoader.get_equipment_items(ch)
	all_eq.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: int = int(InventorySystem.RARITY_RANK.get(str(a.get("rarity", "common")), 0))
		var rb: int = int(InventorySystem.RARITY_RANK.get(str(b.get("rarity", "common")), 0))
		return ra > rb
	)
	var equipped_wpn: bool = false
	var equipped_arm: bool = false
	var trinket_idx: int = 0
	var max_trinkets: int = InventorySystem.get_trinket_slot_count()
	for eq in all_eq:
		var iid: String = str(eq.get("id", ""))
		var uids: Array[String] = InventorySystem.add_item(iid, 1, true)
		if uids.is_empty():
			continue
		var slot: String = str(eq.get("slot", ""))
		if slot == "weapon" and not equipped_wpn:
			InventorySystem.equip_instance(uids[0], "weapon", true)
			equipped_wpn = true
		elif slot == "armor" and not equipped_arm:
			InventorySystem.equip_instance(uids[0], "armor", true)
			equipped_arm = true
		elif slot == "trinket" and trinket_idx < max_trinkets:
			InventorySystem.equip_instance(uids[0], "trinket_%d" % trinket_idx, true)
			trinket_idx += 1

	# 4. 强化 +3 全套 / 满熟练度 / 补满神识并装配被动 / 4 主动墨技 / 8 残卷
	enhance_equipped_to(3)
	max_equipped_mastery()
	fill_mind_capacity_test(20)
	for pid in MasterySystem.get_unlocked_passive_ids():
		MasterySystem.equip_passive(pid, 0)
	ActiveSkillSystem.unlock_all_four_ink_arts()
	collect_all_lore()
	GameState.refill_gourd()
	GameState.add_ink_intent(GameState.max_ink_intent)

	GameState.recalculate_player_stats()
	GameState.set_player_hp(GameState.max_hp)
	GameState.save_game()
	_refresh_controls()
	_log_action("满配 Lv.%d 全套+3 全灵盘 4主动 残卷%d/%d 葫芦%d/%d" % [
		GameState.level, GameState.get_collected_lore_count(), GameState.get_lore_total(),
		GameState.gourd_charges, GameState.gourd_max_charges
	])


# ==============================================================================
# 4. 场景跳转（按 chapter_id + room_id 直跳任意房间或 Boss 房）
# ==============================================================================

func get_boss_room_id(chapter_id: String = "") -> String:
	var cid: String = chapter_id if not chapter_id.is_empty() else GameState.current_chapter_id
	var ch: Dictionary = DataLoader.get_chapter(cid)
	var rooms: Array = ch.get("rooms", []) as Array
	if rooms.is_empty():
		return ""
	for i in range(rooms.size() - 1, -1, -1):
		var rid: String = DataLoader.resolve_room_id(str(rooms[i]))
		var r: Dictionary = DataLoader.get_room(rid)
		if not (r.get("boss", {}) as Dictionary).is_empty():
			return rid
	return DataLoader.resolve_room_id(str(rooms[rooms.size() - 1]))


func teleport_to_room(room_id: String) -> bool:
	if not OS.is_debug_build() or room_id.is_empty():
		return false
	if DataLoader.get_room(room_id).is_empty():
		return false
	_log_action("传送至房间：%s" % room_id)
	close_panel()
	SceneRouter.go_to_room(room_id, "default")
	return true


func _on_teleport_selected_pressed() -> void:
	var idx: int = _room_select.selected
	if idx >= 0 and idx < _room_ids.size():
		teleport_to_room(_room_ids[idx])


func _find_room_scene() -> Node:
	var n: Node = get_parent()
	while n != null:
		if n.has_method("debug_refresh_boss"):
			return n
		n = n.get_parent()
	var cur: Node = get_tree().current_scene if get_tree() != null else null
	if cur != null and cur.has_method("debug_refresh_boss"):
		return cur
	return null


func is_refresh_boss_available() -> bool:
	if not OS.is_debug_build():
		return false
	var room: Node = _find_room_scene()
	return room != null and not (room.get("_boss_cfg") as Dictionary).is_empty()


func refresh_current_boss(boss_id: String = "") -> bool:
	if not OS.is_debug_build():
		return false
	var room: Node = _find_room_scene()
	if room == null or not room.has_method("debug_refresh_boss"):
		_log_action("当前无房间可刷新 Boss")
		return false
	var ok: bool = bool(room.call("debug_refresh_boss", boss_id))
	if ok:
		_log_action("已刷新 Boss · 保留正式进度和永久击杀标记")
	else:
		_log_action("当前房间无 Boss 可刷新")
	return ok


func _on_teleport_boss_pressed() -> void:
	var ch_idx: int = _chapter_select.selected
	var cid: String = _chapter_ids[ch_idx] if (ch_idx >= 0 and ch_idx < _chapter_ids.size()) else GameState.current_chapter_id
	var boss_rid: String = get_boss_room_id(cid)
	if boss_rid.is_empty():
		_log_action("所选章节暂无可用 Boss 房")
		return
	teleport_to_room(boss_rid)


# ==============================================================================
# 5. 战斗开关（无敌 / 秒杀 / 掉率倍率 1x / 5x / 100% 掉箱）
# ==============================================================================

func set_god_mode(enabled: bool) -> void:
	if not OS.is_debug_build():
		return
	GameState.set_debug_god_mode(enabled)
	if _god_toggle != null:
		_god_toggle.set_pressed_no_signal(GameState.debug_god_mode)
	_log_action("无敌模式：%s" % ("开启" if GameState.debug_god_mode else "关闭"))


func set_one_hit_kill(enabled: bool) -> void:
	if not OS.is_debug_build():
		return
	GameState.set_debug_one_hit_kill(enabled)
	if _ohk_toggle != null:
		_ohk_toggle.set_pressed_no_signal(GameState.debug_one_hit_kill)
	_log_action("秒杀模式：%s" % ("开启" if GameState.debug_one_hit_kill else "关闭"))


func set_loot_mode(mode: String) -> void:
	if not OS.is_debug_build():
		return
	GameState.set_debug_loot_mode(mode)
	_refresh_loot_mode_buttons()
	var label_map: Dictionary = {"1x": "1x 默认", "5x": "5x 掉率", "100_chest": "100% 必掉箱+钥"}
	_log_action("掉率倍率切换为：%s" % str(label_map.get(GameState.debug_loot_mode, GameState.debug_loot_mode)))
