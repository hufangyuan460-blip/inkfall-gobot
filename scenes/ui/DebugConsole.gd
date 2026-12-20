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
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

var _backdrop: ColorRect
var _chapter_select: OptionButton
var _room_select: OptionButton
var _god_toggle: CheckButton
var _ohk_toggle: CheckButton
var _loot_mode_buttons: Dictionary = {}
var _status_label: Label
var _chapter_ids: Array[String] = []
var _room_ids: Array[String] = []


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


func open_panel() -> void:
	if not OS.is_debug_build() or is_open():
		return
	_backdrop.visible = true
	get_tree().paused = true
	GameState.request_input_reset("debug_panel_open")
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_controls()
	panel_opened.emit()


func close_panel() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	get_tree().paused = false
	GameState.request_input_reset("debug_panel_close")
	AudioManager.play_sfx("ui_click", 0.04)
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
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", COLOR_AMBER)
	return lbl


func _make_btn(text: String, cb: Callable, min_h: float = 17.0) -> Button:
	var btn: Button = Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0.0, min_h)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 7)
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
	frame.position = Vector2(14.0, 6.0)
	frame.size = Vector2(452.0, 258.0)
	frame.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_BASE, COLOR_VERMILION, 5.0))
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 3)
	frame.add_child(root_v)

	# 顶部标题栏
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "GM 调 试 控 制 台 [DEV ONLY]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 9)
	title.add_theme_color_override("font_color", COLOR_VERMILION)
	header.add_child(title)

	var btn_close: Button = _make_btn("收起 [F1]", close_panel, 16.0)
	btn_close.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn_close.custom_minimum_size = Vector2(54.0, 16.0)
	header.add_child(btn_close)

	# 主体双栏
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root_v.add_child(body)

	# ---- 左栏：1.资源发放 / 2.进度直达 / 3.预设快照 ----
	var left_card: PanelContainer = PanelContainer.new()
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_card.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_CARD, COLOR_BORDER_COOL, 5.0))
	body.add_child(left_card)

	var lv: VBoxContainer = VBoxContainer.new()
	lv.add_theme_constant_override("separation", 3)
	left_card.add_child(lv)

	lv.add_child(_make_section_label("一、资源发放"))
	lv.add_child(_make_btn("五种墨能各 +50", func() -> void: grant_all_energies(50)))
	lv.add_child(_make_btn("四级宝箱与对应钥匙各 +5", func() -> void: grant_all_chests_and_keys(5)))
	lv.add_child(_make_btn("补满神识测试值 (20) + 满墨意", func() -> void: fill_mind_capacity_test(20)))

	lv.add_child(_make_section_label("二、进度直达"))
	var prog_row1: HBoxContainer = HBoxContainer.new()
	prog_row1.add_theme_constant_override("separation", 4)
	lv.add_child(prog_row1)
	prog_row1.add_child(_make_btn("刷满穿戴熟练度", func() -> void: max_equipped_mastery()))
	prog_row1.add_child(_make_btn("一键升级 +1", func() -> void: debug_level_up()))

	lv.add_child(_make_btn("一键满级 Lv.20（刷满升级）", func() -> void: debug_max_level(20)))

	var prog_row2: HBoxContainer = HBoxContainer.new()
	prog_row2.add_theme_constant_override("separation", 4)
	lv.add_child(prog_row2)
	prog_row2.add_child(_make_btn("解锁 4 主动墨技", func() -> void: unlock_all_four_ink_arts()))
	prog_row2.add_child(_make_btn("解锁全部灵盘", func() -> void: unlock_all_skill_nodes()))

	lv.add_child(_make_btn("一键重置存档（回归初始）", func() -> void: reset_save_to_fresh(true)))

	lv.add_child(_make_section_label("三、预设快照"))
	var preset_row: HBoxContainer = HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 4)
	lv.add_child(preset_row)
	preset_row.add_child(_make_btn("开局号", func() -> void: load_preset_starter(true)))
	preset_row.add_child(_make_btn("满配体验号", func() -> void: load_preset_maxed()))

	# ---- 右栏：4.场景跳转 / 5.战斗开关 ----
	var right_card: PanelContainer = PanelContainer.new()
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_card.add_theme_stylebox_override("panel", _make_box_style(COLOR_INK_CARD, COLOR_BORDER_COOL, 5.0))
	body.add_child(right_card)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	right_card.add_child(rv)

	rv.add_child(_make_section_label("四、场景跳转（chapter_id + room_id）"))

	_chapter_select = OptionButton.new()
	_chapter_select.custom_minimum_size = Vector2(0.0, 18.0)
	_chapter_select.add_theme_font_size_override("font_size", 7)
	_chapter_select.item_selected.connect(_on_chapter_selected)
	rv.add_child(_chapter_select)

	_room_select = OptionButton.new()
	_room_select.custom_minimum_size = Vector2(0.0, 18.0)
	_room_select.add_theme_font_size_override("font_size", 7)
	rv.add_child(_room_select)

	var tp_row: HBoxContainer = HBoxContainer.new()
	tp_row.add_theme_constant_override("separation", 4)
	rv.add_child(tp_row)
	tp_row.add_child(_make_btn("直跳选中房间", _on_teleport_selected_pressed))
	tp_row.add_child(_make_btn("直达 Boss 房", _on_teleport_boss_pressed))

	# 序章 5 幕一键直达（走正式 SceneRouter 接口）
	var pro_row: HBoxContainer = HBoxContainer.new()
	pro_row.add_theme_constant_override("separation", 2)
	rv.add_child(pro_row)
	for act_i in range(1, 6):
		var rid: String = "prologue_act%d" % act_i
		var act_btn: Button = _make_btn("序%d" % act_i, func() -> void: teleport_to_room(rid), 15.0)
		pro_row.add_child(act_btn)

	rv.add_child(_make_section_label("五、战斗开关"))

	_god_toggle = CheckButton.new()
	_god_toggle.text = "无敌模式（免疫受击）"
	_god_toggle.add_theme_font_size_override("font_size", 7)
	_god_toggle.toggled.connect(func(pressed: bool) -> void:
		set_god_mode(pressed)
	)
	rv.add_child(_god_toggle)

	_ohk_toggle = CheckButton.new()
	_ohk_toggle.text = "秒杀模式（一击必斩）"
	_ohk_toggle.add_theme_font_size_override("font_size", 7)
	_ohk_toggle.toggled.connect(func(pressed: bool) -> void:
		set_one_hit_kill(pressed)
	)
	rv.add_child(_ohk_toggle)

	var loot_lbl: Label = Label.new()
	loot_lbl.text = "掉率倍率："
	loot_lbl.add_theme_font_size_override("font_size", 7)
	loot_lbl.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	rv.add_child(loot_lbl)

	var loot_row: HBoxContainer = HBoxContainer.new()
	loot_row.add_theme_constant_override("separation", 4)
	rv.add_child(loot_row)

	var modes: Array = [["1x", "1x"], ["5x", "5x"], ["100_chest", "100% 掉箱"]]
	for m in modes:
		var mid: String = str(m[0])
		var mbtn: Button = _make_btn(str(m[1]), func() -> void:
			set_loot_mode(mid)
		, 17.0)
		loot_row.add_child(mbtn)
		_loot_mode_buttons[mid] = mbtn

	# 底部状态行
	var status_bar: PanelContainer = PanelContainer.new()
	status_bar.add_theme_stylebox_override("panel", _make_box_style(Color(0.048, 0.062, 0.076, 0.96), Color(0.32, 0.42, 0.46, 0.70), 3.0))
	root_v.add_child(status_bar)

	_status_label = Label.new()
	_status_label.text = "就绪 · 全部指令均走正式系统接口 · 发布构建自动禁用"
	_status_label.add_theme_font_size_override("font_size", 7)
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
		var label: String = "%s [%s]" % [str(ch.get("name", cid)), cid]
		_chapter_select.add_item(label, i)
		if cid == GameState.current_chapter_id:
			target_ch_idx = i
	if not _chapter_ids.is_empty():
		_chapter_select.select(target_ch_idx)
		_populate_rooms_for_chapter(_chapter_ids[target_ch_idx])

	_god_toggle.set_pressed_no_signal(GameState.debug_god_mode)
	_ohk_toggle.set_pressed_no_signal(GameState.debug_one_hit_kill)
	_refresh_loot_mode_buttons()


func _refresh_loot_mode_buttons() -> void:
	for mid in _loot_mode_buttons.keys():
		var btn: Button = _loot_mode_buttons[mid] as Button
		var active: bool = str(mid) == GameState.debug_loot_mode
		btn.add_theme_color_override("font_color", COLOR_AMBER if active else COLOR_PAPER_WHITE)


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
		var rname: String = str(r.get("name", rid)).split(" · ")[0]
		var boss_tag: String = " [Boss房]" if i == rooms.size() - 1 else ""
		_room_select.add_item("%s (%s)%s" % [rname, rid, boss_tag], _room_ids.size() - 1)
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
	ActiveSkillSystem.unlock_all_four_ink_arts()
	GameState.add_ink_intent(GameState.max_ink_intent)
	_log_action("已解锁并装配全部 4 个主动墨技（1墨波 / 2飞白掠 / 3镇岳印 / 4引魂障）")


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

	# 1. 解锁全部灵盘节点（含 6 饰品槽 + 全部核心机制）
	unlock_all_skill_nodes()
	# 2. 发放测试资源（五墨能 +50、四阶匣/钥各 +5、锻造洗练素材）
	grant_all_energies(50)
	grant_all_chests_and_keys(5)
	InventorySystem.add_item("ink_crystal", 20, true)
	InventorySystem.add_item("crimson_ink_seal", 4, true)
	InventorySystem.add_item("ink_jade_shard", 6, true)
	# 3. 数据驱动获取当前章节全部装备，并挑最高品质穿戴满全部槽位（零硬编码 ID）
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

	# 4. 刷满穿戴装备熟练度、补满神识容量并自动装配已解锁被动 + 全部 4 个主动墨技
	max_equipped_mastery()
	fill_mind_capacity_test(20)
	for pid in MasterySystem.get_unlocked_passive_ids():
		MasterySystem.equip_passive(pid, 0)
	ActiveSkillSystem.unlock_all_four_ink_arts()
	GameState.add_ink_intent(GameState.max_ink_intent)

	GameState.recalculate_player_stats()
	GameState.set_player_hp(GameState.max_hp)
	GameState.save_game()
	_refresh_controls()
	_log_action("已载入预设快照【满配体验号】（全灵盘/Q&R主动招式/6饰品槽/高阶词条装/已精通被动）")


# ==============================================================================
# 4. 场景跳转（按 chapter_id + room_id 直跳任意房间或 Boss 房）
# ==============================================================================

func get_boss_room_id(chapter_id: String = "") -> String:
	var cid: String = chapter_id if not chapter_id.is_empty() else GameState.current_chapter_id
	var ch: Dictionary = DataLoader.get_chapter(cid)
	var rooms: Array = ch.get("rooms", []) as Array
	if rooms.is_empty():
		return ""
	return str(rooms[rooms.size() - 1])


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
