extends CanvasLayer
class_name SkillBoardPanel
## 《墨劫》五墨灵盘面板（K 打开，打开时自动暂停游戏）：
## - 5 分支星盘/节点连线展示（玄墨·断岳 / 飞白·逐影 / 苍青·驭气 / 琥珀·引魂 / 朱砂·绝墨）；
## - 悬停预览节点详情、点击点亮节点、底部 3:1 跨色墨能兑换条。

signal panel_opened()
signal panel_closed()

const COLOR_BG_BACKDROP: Color = Color(0.025, 0.032, 0.042, 0.74)
const COLOR_INK_BASE: Color = Color(0.062, 0.078, 0.096, 0.96)
const COLOR_INK_CARD: Color = Color(0.088, 0.108, 0.130, 0.96)
const COLOR_BORDER_COOL: Color = Color(0.39, 0.49, 0.53, 0.85)
const COLOR_PAPER_WHITE: Color = Color(0.92, 0.89, 0.83, 1.0)
const COLOR_AMBER: Color = Color(0.84, 0.63, 0.30, 1.0)
const COLOR_VERMILION: Color = Color(0.86, 0.31, 0.23, 1.0)

const TYPE_LABELS: Dictionary = {
	"stat": "属性小节",
	"skill": "主动招式",
	"blueprint": "古锻图谱",
	"mechanic": "核心机制",
}


class StarBoardCanvas extends Control:
	var selected_node_id: String = ""
	var hovered_node_id: String = ""
	var on_node_selected: Callable
	var on_node_clicked: Callable
	var _node_screen_pos: Dictionary = {}

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_ALL

	func _get_center() -> Vector2:
		return size * 0.5

	func _get_radius() -> float:
		return minf(size.x, size.y) * 0.46

	func _compute_positions() -> void:
		_node_screen_pos.clear()
		var center: Vector2 = _get_center()
		var rad: float = _get_radius()
		for nd in DataLoader.get_all_skill_nodes():
			var nid: String = str(nd.get("id", ""))
			var p_arr: Array = nd.get("pos", [0.0, 0.0]) as Array
			var px: float = float(p_arr[0]) if p_arr.size() >= 1 else 0.0
			var py: float = float(p_arr[1]) if p_arr.size() >= 2 else 0.0
			_node_screen_pos[nid] = center + Vector2(px * rad * 1.15, py * rad * 0.95)

	func _draw() -> void:
		_compute_positions()
		var center: Vector2 = _get_center()
		var rad: float = _get_radius()

		# 背景暗墨星盘同心圆
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.058, 0.072, 0.96), true)
		draw_arc(center, rad * 0.36, 0.0, TAU, 48, Color(0.26, 0.34, 0.38, 0.42), 1.0)
		draw_arc(center, rad * 0.66, 0.0, TAU, 56, Color(0.26, 0.34, 0.38, 0.35), 1.0)
		draw_arc(center, rad * 0.96, 0.0, TAU, 64, Color(0.32, 0.40, 0.44, 0.35), 1.0)

		# 5 分支中轴放射线
		var branches: Array[Dictionary] = DataLoader.get_skill_branches()
		for br in branches:
			var ang: float = deg_to_rad(float(br.get("angle_deg", 0.0)))
			var bcol: Color = Color.from_string(str(br.get("color_hex", "#8899a0")), Color(0.6, 0.7, 0.75))
			var dir: Vector2 = Vector2(cos(ang), sin(ang))
			draw_line(center, center + dir * (rad * 0.98), Color(bcol.r, bcol.g, bcol.b, 0.16), 1.0)

		# 节点连线
		var all_nodes: Array[Dictionary] = DataLoader.get_all_skill_nodes()
		for nd in all_nodes:
			var nid: String = str(nd.get("id", ""))
			var p_to: Vector2 = _node_screen_pos.get(nid, center) as Vector2
			var br_def: Dictionary = DataLoader.get_skill_branch(str(nd.get("branch", "")))
			var bcol: Color = Color.from_string(str(br_def.get("color_hex", "#8899a0")), Color(0.6, 0.7, 0.75))
			var unlocked: bool = SkillBoardSystem.is_node_unlocked(nid)
			var reqs: Array = nd.get("requires", []) as Array
			if reqs.is_empty():
				var lcol: Color = Color(bcol.r, bcol.g, bcol.b, 0.85) if unlocked else Color(0.32, 0.40, 0.44, 0.48)
				draw_line(center, p_to, lcol, 1.5 if unlocked else 1.0)
			else:
				for r in reqs:
					var rid: String = str(r)
					var p_from: Vector2 = _node_screen_pos.get(rid, center) as Vector2
					var both: bool = unlocked and SkillBoardSystem.is_node_unlocked(rid)
					var lcol2: Color = Color(bcol.r, bcol.g, bcol.b, 0.88) if both else Color(0.32, 0.40, 0.44, 0.50)
					draw_line(p_from, p_to, lcol2, 1.6 if both else 1.0)

		# 中心太极/墨池印
		draw_circle(center, 7.0, Color(0.08, 0.10, 0.12, 1.0))
		draw_arc(center, 7.5, 0.0, TAU, 24, Color(0.84, 0.65, 0.34, 0.88), 1.2)
		draw_circle(center, 2.5, Color(0.88, 0.34, 0.25, 0.90))

		# 绘制所有节点（大节点：双环菱形/圆；小节点：单圆）
		for nd in all_nodes:
			var nid: String = str(nd.get("id", ""))
			var pos: Vector2 = _node_screen_pos.get(nid, center) as Vector2
			var br_def: Dictionary = DataLoader.get_skill_branch(str(nd.get("branch", "")))
			var bcol: Color = Color.from_string(str(br_def.get("color_hex", "#8899a0")), Color(0.6, 0.7, 0.75))
			var acol: Color = Color.from_string(str(br_def.get("accent_hex", "#d8e0e4")), Color(0.9, 0.9, 0.9))
			var is_major: bool = str(nd.get("type", "stat")) != "stat"
			var r: float = 6.5 if is_major else 4.5
			var unlocked: bool = SkillBoardSystem.is_node_unlocked(nid)
			var check: Dictionary = SkillBoardSystem.can_unlock_node(nid)
			var can_unlock: bool = bool(check.get("ok", false))
			var is_focus: bool = (nid == selected_node_id or nid == hovered_node_id)

			if unlocked:
				draw_circle(pos, r + 3.0, Color(bcol.r, bcol.g, bcol.b, 0.24))
				draw_circle(pos, r, bcol)
				draw_arc(pos, r + 0.8, 0.0, TAU, 20, acol, 1.2)
			elif can_unlock:
				draw_circle(pos, r, Color(0.11, 0.14, 0.17, 1.0))
				draw_arc(pos, r + 0.6, 0.0, TAU, 20, acol, 1.4)
				draw_circle(pos, 2.0, acol)
			else:
				draw_circle(pos, r, Color(0.075, 0.095, 0.115, 0.96))
				draw_arc(pos, r, 0.0, TAU, 16, Color(bcol.r, bcol.g, bcol.b, 0.42), 1.0)

			if is_major:
				var diamond: PackedVector2Array = PackedVector2Array([
					pos + Vector2(0, -(r + 2.5)),
					pos + Vector2(r + 2.5, 0),
					pos + Vector2(0, r + 2.5),
					pos + Vector2(-(r + 2.5), 0),
					pos + Vector2(0, -(r + 2.5)),
				])
				draw_polyline(diamond, acol if (unlocked or is_focus) else Color(bcol.r, bcol.g, bcol.b, 0.45), 1.0)

			if is_focus:
				draw_arc(pos, r + 4.0, 0.0, TAU, 24, Color(0.95, 0.84, 0.52, 0.95), 1.2)

			# 主动墨技大节点：直接绘制新切图图标（墨波/飞白掠/镇岳印/引魂障）
			var node_icon: Texture2D = IconLibrary.get_skill_icon_for_node(nd)
			if node_icon != null:
				var icon_half: float = 11.0 if is_focus else 9.5
				draw_rect(Rect2(pos - Vector2(icon_half, icon_half), Vector2(icon_half * 2.0, icon_half * 2.0)), Color(0.035, 0.045, 0.058, 0.96), true)
				draw_texture_rect(node_icon, Rect2(pos - Vector2(icon_half - 1.0, icon_half - 1.0), Vector2(icon_half * 2.0 - 2.0, icon_half * 2.0 - 2.0)), false, Color(1.0, 1.0, 1.0, 1.0 if (unlocked or is_focus) else 0.62))
				draw_rect(Rect2(pos - Vector2(icon_half, icon_half), Vector2(icon_half * 2.0, icon_half * 2.0)), acol if (unlocked or is_focus) else Color(bcol.r, bcol.g, bcol.b, 0.62), false, 1.1)

	func _find_node_in_dir(from_id: String, dx: float, dy: float) -> String:
		_compute_positions()
		var center: Vector2 = _get_center()
		var cur: Vector2 = _node_screen_pos.get(from_id, center) as Vector2
		var best_id: String = ""
		var best_score: float = 1e12
		for nid_v in _node_screen_pos.keys():
			var nid: String = str(nid_v)
			if nid == from_id:
				continue
			var p: Vector2 = _node_screen_pos[nid] as Vector2
			var d: Vector2 = p - cur
			var along: float = d.x * dx + d.y * dy
			if along <= 1.0:
				continue
			var perp: float = absf(-d.x * dy + d.y * dx)
			var score: float = along + perp * 2.2
			if score < best_score:
				best_score = score
				best_id = nid
		if best_id.is_empty():
			# 退回顺序轮转，保证永远可导航
			var all_ids: Array[String] = []
			for nd in DataLoader.get_all_skill_nodes():
				all_ids.append(str(nd.get("id", "")))
			if not all_ids.is_empty():
				var idx: int = all_ids.find(from_id)
				idx = posmod(idx + (1 if (dx + dy) >= 0.0 else -1), all_ids.size())
				best_id = all_ids[idx]
		return best_id

	func _find_node_at(local_pos: Vector2) -> String:
		var best_id: String = ""
		var best_dist: float = 13.0
		for nid in _node_screen_pos.keys():
			var d: float = local_pos.distance_to(_node_screen_pos[nid] as Vector2)
			if d < best_dist:
				best_dist = d
				best_id = str(nid)
		return best_id

	func _gui_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_accept"):
			accept_event()
			if not selected_node_id.is_empty() and on_node_clicked.is_valid():
				on_node_clicked.call(selected_node_id)
			elif on_node_clicked.is_valid():
				var nodes: Array[Dictionary] = DataLoader.get_all_skill_nodes()
				if not nodes.is_empty():
					selected_node_id = str(nodes[0].get("id", ""))
					on_node_clicked.call(selected_node_id)
			return
		if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			accept_event()
			if on_node_selected.is_valid():
				var dx: float = -1.0 if event.is_action_pressed("ui_left") else (1.0 if event.is_action_pressed("ui_right") else 0.0)
				var dy: float = -1.0 if event.is_action_pressed("ui_up") else (1.0 if event.is_action_pressed("ui_down") else 0.0)
				var next_id: String = _find_node_in_dir(selected_node_id, dx, dy)
				if not next_id.is_empty():
					selected_node_id = next_id
					on_node_selected.call(next_id)
					if event is InputEventJoypadButton or event.is_action_pressed("ui_accept"):
						pass
				queue_redraw()
			return
		if event is InputEventMouseMotion:
			var nid: String = _find_node_at((event as InputEventMouseMotion).position)
			if nid != hovered_node_id:
				hovered_node_id = nid
				if not nid.is_empty() and on_node_selected.is_valid():
					on_node_selected.call(nid)
				queue_redraw()
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				var nid2: String = _find_node_at(mb.position)
				if not nid2.is_empty():
					selected_node_id = nid2
					if on_node_clicked.is_valid():
						on_node_clicked.call(nid2)
					queue_redraw()


var _backdrop: ColorRect
var _canvas: StarBoardCanvas
var _energy_labels: Dictionary = {}
var _detail_rtl: RichTextLabel
var _skill_icon_rect: TextureRect
var _btn_unlock: Button
var _skill_slot_row: GridContainer
var _btn_bind_q: Button
var _btn_bind_r: Button
var _btn_bind_slots: Dictionary = {}
var _exchange_target: String = "xuanmo"
var _exchange_buttons: Dictionary = {}
var _btn_exchange: Button
var _exchange_hint: Label
var _selected_node_id: String = ""
var _yinyang_label: Label = null
var _rune_vbox: VBoxContainer = null
var _rune_buttons: Dictionary = {}
var _right_mode: String = "node"
var _btn_mode_node: Button = null
var _btn_mode_runes: Button = null
var _node_detail_box: VBoxContainer = null
var _rune_scroll: ScrollContainer = null


func _ready() -> void:
	layer = 56
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	SkillBoardSystem.board_changed.connect(_refresh_all)
	GameState.ink_energies_changed.connect(_on_energies_changed)
	GameState.skill_runes_changed.connect(_on_runes_changed)


func _exit_tree() -> void:
	if is_open():
		GameState.set_modal_pause(false)
	if SkillBoardSystem.board_changed.is_connected(_refresh_all):
		SkillBoardSystem.board_changed.disconnect(_refresh_all)
	if GameState.ink_energies_changed.is_connected(_on_energies_changed):
		GameState.ink_energies_changed.disconnect(_on_energies_changed)
	if GameState.skill_runes_changed.is_connected(_on_runes_changed):
		GameState.skill_runes_changed.disconnect(_on_runes_changed)


func _on_runes_changed() -> void:
	if is_open():
		_refresh_all()


func is_open() -> bool:
	return _backdrop != null and _backdrop.visible


func open_panel() -> void:
	if is_open():
		return
	_backdrop.visible = true
	GameState.set_modal_pause(true)
	GameState.request_input_reset("skill_board_open")
	AudioManager.play_sfx("ui_click", 0.04)
	if _selected_node_id.is_empty():
		var nodes: Array[Dictionary] = DataLoader.get_all_skill_nodes()
		if not nodes.is_empty():
			_selected_node_id = str(nodes[0].get("id", ""))
	_refresh_all()
	panel_opened.emit()
	_focus_skillboard_default.call_deferred()


func _input(event: InputEvent) -> void:
	if not is_open() or not event is InputEventKey or not event.pressed:
		return
	if event.keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		var scroll := _detail_rtl.get_v_scroll_bar()
		scroll.value += (1 if event.keycode == KEY_PAGEDOWN else -1) * maxf(13, scroll.page - 13)
		get_viewport().set_input_as_handled()


func _focus_skillboard_default() -> void:
	if not is_open():
		return
	if _canvas != null:
		_canvas.grab_focus()


## LB/RB：切换底部 3:1 墨能兑换目标分支（五墨灵盘无页签，改作分支切换）
func cycle_tab(dir: int) -> void:
	if not is_open():
		return
	var ids: Array[String] = []
	for br in DataLoader.get_skill_branches():
		ids.append(str(br.get("id", "")))
	if ids.is_empty():
		return
	var cur: int = ids.find(_exchange_target)
	if cur < 0:
		cur = 0
	cur = posmod(cur + (1 if dir >= 0 else -1), ids.size())
	_exchange_target = ids[cur]
	AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()
	if _canvas != null:
		_canvas.grab_focus()


func get_exchange_target() -> String:
	return _exchange_target


## 供手柄方向导航/单测使用：按方向切换当前选中节点
func step_selected_node(dx: float, dy: float) -> String:
	var next_id: String = _canvas._find_node_in_dir(_selected_node_id, dx, dy)
	if not next_id.is_empty():
		_on_node_selected(next_id)
	return _selected_node_id


func close_panel() -> void:
	if not is_open():
		return
	_backdrop.visible = false
	GameState.set_modal_pause(false)
	GameState.request_input_reset("skill_board_close")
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
	_backdrop.name = "SkillBoardBackdrop"
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = COLOR_BG_BACKDROP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	var frame: PanelContainer = PanelContainer.new()
	frame.name = "SkillBoardFrame"
	frame.position = Vector2(10.0, 8.0)
	frame.size = Vector2(460.0, 254.0)
	UiThemeFactory.apply_panel(frame, "panel")
	_backdrop.add_child(frame)

	var root_v: VBoxContainer = VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 4)
	frame.add_child(root_v)

	# 顶部栏：标题 + 五墨能量计数 + 关闭
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 5)
	root_v.add_child(header)

	var title: Label = Label.new()
	title.text = "五 墨 灵 盘"
	title.add_theme_color_override("font_color", COLOR_PAPER_WHITE)
	header.add_child(title)

	var energy_row: HBoxContainer = HBoxContainer.new()
	energy_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	energy_row.add_theme_constant_override("separation", 6)
	header.add_child(energy_row)

	for br in DataLoader.get_skill_branches():
		var bid: String = str(br.get("id", ""))
		var bcol: Color = Color.from_string(str(br.get("accent_hex", "#dcdcdc")), COLOR_PAPER_WHITE)
		var lbl: Label = Label.new()
		lbl.add_theme_color_override("font_color", bcol)
		energy_row.add_child(lbl)
		_energy_labels[bid] = lbl

	var btn_close: Button = Button.new()
	btn_close.text = "关闭 [K]"
	btn_close.custom_minimum_size = Vector2(46.0, 16.0)
	btn_close.focus_mode = Control.FOCUS_ALL
	btn_close.pressed.connect(close_panel)
	header.add_child(btn_close)

	# 中部：星盘画布 + 右侧节点详情
	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 6)
	root_v.add_child(body)

	var canvas_frame: PanelContainer = PanelContainer.new()
	canvas_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiThemeFactory.apply_panel(canvas_frame, "inset")
	body.add_child(canvas_frame)

	_canvas = StarBoardCanvas.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.on_node_selected = _on_node_selected
	_canvas.on_node_clicked = _on_node_clicked
	canvas_frame.add_child(_canvas)

	# 右侧节点预览卡
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(206, 0)
	UiThemeFactory.apply_panel(right_panel, "inset")
	body.add_child(right_panel)

	var rvbox: VBoxContainer = VBoxContainer.new()
	rvbox.add_theme_constant_override("separation", 3)
	right_panel.add_child(rvbox)

	# 阴阳墨盘共鸣状态条（紧凑 12px 像素字）
	_yinyang_label = Label.new()
	_yinyang_label.name = "YinYangSummaryLabel"
	_yinyang_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_yinyang_label.add_theme_color_override("font_color", COLOR_AMBER)
	rvbox.add_child(_yinyang_label)

	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 3)
	rvbox.add_child(mode_row)
	_btn_mode_node = Button.new()
	_btn_mode_node.name = "SkillBoardModeNodeBtn"
	_btn_mode_node.text = "灵盘节点"
	_btn_mode_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mode_node.custom_minimum_size = Vector2(0.0, 16.0)
	_btn_mode_node.focus_mode = Control.FOCUS_ALL
	_btn_mode_node.pressed.connect(func() -> void: set_right_mode("node"))
	mode_row.add_child(_btn_mode_node)
	_btn_mode_runes = Button.new()
	_btn_mode_runes.name = "SkillBoardModeRunesBtn"
	_btn_mode_runes.text = "墨技符文(6)"
	_btn_mode_runes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_mode_runes.custom_minimum_size = Vector2(0.0, 16.0)
	_btn_mode_runes.focus_mode = Control.FOCUS_ALL
	_btn_mode_runes.pressed.connect(func() -> void: set_right_mode("runes"))
	mode_row.add_child(_btn_mode_runes)

	_node_detail_box = VBoxContainer.new()
	_node_detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_node_detail_box.add_theme_constant_override("separation", 3)
	rvbox.add_child(_node_detail_box)

	var legend: Label = Label.new()
	legend.text = "点击点亮 · 滚轮或翻页键查看"
	legend.add_theme_color_override("font_color", Color(0.68, 0.76, 0.78, 0.90))
	_node_detail_box.add_child(legend)

	# 四大武器无关主动墨技图标总览（墨波 / 飞白掠 / 镇岳印 / 引魂障）
	var core_icon_row: HBoxContainer = HBoxContainer.new()
	core_icon_row.add_theme_constant_override("separation", 4)
	core_icon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_node_detail_box.add_child(core_icon_row)
	for core_sid in ActiveSkillSystem.CORE_INK_ARTS:
		var core_icon: TextureRect = TextureRect.new()
		core_icon.custom_minimum_size = Vector2(22.0, 22.0)
		core_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		core_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		core_icon.texture = IconLibrary.get_skill_icon(core_sid)
		core_icon.tooltip_text = str((DataLoader.get_active_skill(core_sid) as Dictionary).get("name", core_sid))
		core_icon_row.add_child(core_icon)

	_skill_icon_rect = TextureRect.new()
	_skill_icon_rect.custom_minimum_size = Vector2(22, 22)
	_skill_icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_skill_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_skill_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_skill_icon_rect.visible = false
	core_icon_row.add_child(_skill_icon_rect)

	_detail_rtl = RichTextLabel.new()
	_detail_rtl.bbcode_enabled = true
	_detail_rtl.add_theme_constant_override("line_separation", 0)
	_detail_rtl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail_rtl.add_theme_font_size_override("normal_font_size", 12)
	_detail_rtl.add_theme_color_override("default_color", COLOR_PAPER_WHITE)
	_node_detail_box.add_child(_detail_rtl)

	_btn_unlock = Button.new()
	_btn_unlock.text = "点亮节点"
	_btn_unlock.custom_minimum_size = Vector2(0.0, 18.0)
	_btn_unlock.focus_mode = Control.FOCUS_ALL
	_btn_unlock.pressed.connect(_on_unlock_button_pressed)
	_node_detail_box.add_child(_btn_unlock)

	_skill_slot_row = GridContainer.new()
	_skill_slot_row.columns = 2
	_skill_slot_row.visible = false
	_skill_slot_row.add_theme_constant_override("v_separation", 2)
	_node_detail_box.add_child(_skill_slot_row)

	_btn_bind_slots.clear()
	for slot_i in range(4):
		var bind_btn: Button = Button.new()
		bind_btn.name = "SkillBindSlot_%d" % slot_i
		bind_btn.text = "装配 %s" % InputConfigSystem.get_wheel_combo_label(slot_i)
		bind_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bind_btn.custom_minimum_size = Vector2(0.0, 16.0)
		bind_btn.focus_mode = Control.FOCUS_ALL
		var captured_slot: int = slot_i
		bind_btn.pressed.connect(func() -> void: _bind_selected_skill(captured_slot))
		_skill_slot_row.add_child(bind_btn)
		_btn_bind_slots[slot_i] = bind_btn
	_btn_bind_q = _btn_bind_slots.get(0, null) as Button
	_btn_bind_r = _btn_bind_slots.get(1, null) as Button

	# 6 枚形态符文变体滚动区
	_rune_scroll = ScrollContainer.new()
	_rune_scroll.name = "SkillRuneScroll"
	_rune_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rune_scroll.follow_focus = true
	_rune_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rune_scroll.visible = false
	rvbox.add_child(_rune_scroll)
	_rune_vbox = VBoxContainer.new()
	_rune_vbox.name = "SkillRuneList"
	_rune_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rune_vbox.add_theme_constant_override("separation", 2)
	_rune_scroll.add_child(_rune_vbox)

	# 底部 3:1 跨色墨能兑换条
	var ex_panel: PanelContainer = PanelContainer.new()
	UiThemeFactory.apply_panel(ex_panel, "inset")
	root_v.add_child(ex_panel)

	var ex_row: HBoxContainer = HBoxContainer.new()
	ex_row.add_theme_constant_override("separation", 4)
	ex_panel.add_child(ex_row)

	var ex_lbl: Label = Label.new()
	ex_lbl.text = "3:1 墨能兑换 →"
	ex_lbl.add_theme_color_override("font_color", COLOR_AMBER)
	ex_row.add_child(ex_lbl)

	for br in DataLoader.get_skill_branches():
		var bid: String = str(br.get("id", ""))
		var btn: Button = Button.new()
		btn.text = str(br.get("short_name", bid))
		btn.custom_minimum_size = Vector2(36.0, 17.0)
		btn.focus_mode = Control.FOCUS_ALL
		btn.pressed.connect(func() -> void:
			_exchange_target = bid
			AudioManager.play_sfx("ui_click", 0.04)
			_refresh_all()
		)
		ex_row.add_child(btn)
		_exchange_buttons[bid] = btn

	_exchange_hint = Label.new()
	_exchange_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_exchange_hint.add_theme_color_override("font_color", Color(0.74, 0.80, 0.82, 0.90))
	ex_row.add_child(_exchange_hint)

	_btn_exchange = Button.new()
	_btn_exchange.text = "炼化 +1"
	_btn_exchange.custom_minimum_size = Vector2(56.0, 17.0)
	_btn_exchange.focus_mode = Control.FOCUS_ALL
	_btn_exchange.pressed.connect(_on_exchange_pressed)
	ex_row.add_child(_btn_exchange)
	UiThemeFactory.apply_buttons_recursive(_backdrop, "tab")


func _on_energies_changed(_energies: Dictionary) -> void:
	if is_open():
		_refresh_all()


func _on_node_selected(node_id: String) -> void:
	_selected_node_id = node_id
	_canvas.selected_node_id = node_id
	_render_node_detail(node_id)


func _on_node_clicked(node_id: String) -> void:
	_selected_node_id = node_id
	_canvas.selected_node_id = node_id
	var check: Dictionary = SkillBoardSystem.can_unlock_node(node_id)
	if bool(check.get("ok", false)):
		if SkillBoardSystem.unlock_node(node_id):
			AudioManager.play_sfx("ui_equip", 0.05)
	else:
		AudioManager.play_sfx("ui_click", 0.04)
	_refresh_all()


func _on_unlock_button_pressed() -> void:
	if _selected_node_id.is_empty():
		return
	if SkillBoardSystem.unlock_node(_selected_node_id):
		AudioManager.play_sfx("ui_equip", 0.05)
		_refresh_all()


func _on_exchange_pressed() -> void:
	if SkillBoardSystem.exchange_energy(_exchange_target):
		AudioManager.play_sfx("ui_equip", 0.05)
		var br_def: Dictionary = DataLoader.get_skill_branch(_exchange_target)
		StoryToast.show_notice("3:1 炼化成功：获得【%s】墨能 +1" % str(br_def.get("short_name", _exchange_target)), COLOR_AMBER)
		_refresh_all()


func _refresh_all() -> void:
	if _backdrop == null:
		return
	for br in DataLoader.get_skill_branches():
		var bid: String = str(br.get("id", ""))
		if _energy_labels.has(bid):
			(_energy_labels[bid] as Label).text = "%s:%d" % [str(br.get("short_name", bid)), GameState.get_ink_energy(bid)]
		if _exchange_buttons.has(bid):
			var btn: Button = _exchange_buttons[bid] as Button
			if bid == _exchange_target:
				btn.add_theme_color_override("font_color", COLOR_AMBER)
			else:
				btn.add_theme_color_override("font_color", COLOR_PAPER_WHITE)

	var ex_check: Dictionary = SkillBoardSystem.can_exchange_energy(_exchange_target)
	var avail_other: int = SkillBoardSystem.get_available_other_energy(_exchange_target)
	var rule: Dictionary = DataLoader.get_skill_exchange_rule()
	var cost_need: int = int(rule.get("cost_other_energy", 3))
	_exchange_hint.text = "余墨 %d/%d" % [avail_other, cost_need]
	_btn_exchange.disabled = not bool(ex_check.get("ok", false))

	_canvas.selected_node_id = _selected_node_id
	_canvas.queue_redraw()
	_render_node_detail(_selected_node_id)
	_refresh_yinyang_and_runes()


func set_right_mode(mode: String) -> void:
	_right_mode = "runes" if mode == "runes" else "node"
	var show_runes: bool = (_right_mode == "runes")
	if _node_detail_box != null:
		_node_detail_box.visible = not show_runes
	if _rune_scroll != null:
		_rune_scroll.visible = show_runes
	if _btn_mode_node != null:
		_btn_mode_node.add_theme_color_override("font_color", COLOR_AMBER if not show_runes else COLOR_PAPER_WHITE)
	if _btn_mode_runes != null:
		_btn_mode_runes.add_theme_color_override("font_color", COLOR_AMBER if show_runes else COLOR_PAPER_WHITE)


func _refresh_yinyang_and_runes() -> void:
	var yy: Dictionary = SkillBoardSystem.get_yin_yang_state()
	var yin_v: int = int(yy.get("yin", 0))
	var yang_v: int = int(yy.get("yang", 0))
	var active_res: Array = yy.get("active_resonances", []) as Array
	var res_names: Array[String] = []
	for rv in active_res:
		if typeof(rv) == TYPE_DICTIONARY:
			res_names.append(str((rv as Dictionary).get("short_name", "")))
	var res_txt: String = "·".join(res_names) if not res_names.is_empty() else "未共鸣"
	if _yinyang_label != null:
		_yinyang_label.text = "阴%d / 阳%d · %s" % [yin_v, yang_v, res_txt]

	if _rune_vbox == null:
		return
	for c in _rune_vbox.get_children():
		c.queue_free()
	_rune_buttons.clear()
	for r_v in DataLoader.get_all_skill_runes():
		var rdef: Dictionary = r_v as Dictionary
		var rid: String = str(rdef.get("id", ""))
		var unlocked: bool = GameState.is_skill_rune_unlocked(rid)
		var equipped: bool = GameState.is_skill_rune_equipped(rid)
		var pol_txt: String = "阴" if str(rdef.get("polarity", "")) == "yin" else "阳"
		var btn: Button = Button.new()
		btn.name = "SkillRuneBtn_%s" % rid
		var tag: String = "[已嵌]" if equipped else ("[可嵌]" if unlocked else "[未得]")
		btn.text = "%s %s(%s) · %s" % [tag, str(rdef.get("name", rid)), pol_txt, str(rdef.get("short_tag", ""))]
		btn.tooltip_text = str(rdef.get("description", ""))
		btn.disabled = not unlocked
		btn.custom_minimum_size = Vector2(0.0, 17.0)
		btn.focus_mode = Control.FOCUS_ALL
		UiThemeFactory.apply_button(btn, "tab")
		btn.add_theme_color_override("font_color", COLOR_AMBER if equipped else (COLOR_PAPER_WHITE if unlocked else Color(0.56, 0.60, 0.64, 0.85)))
		var cap_rid: String = rid
		btn.pressed.connect(func() -> void: toggle_rune(cap_rid))
		_rune_vbox.add_child(btn)
		_rune_buttons[rid] = btn
	set_right_mode(_right_mode)


func toggle_rune(rune_id: String) -> bool:
	var rdef: Dictionary = DataLoader.get_skill_rune(rune_id)
	if rdef.is_empty():
		return false
	if GameState.is_skill_rune_equipped(rune_id):
		var ok_u: bool = GameState.unequip_skill_rune(str(rdef.get("target_skill_id", "")), true)
		AudioManager.play_sfx("ui_unequip", 0.04)
		_refresh_all()
		return ok_u
	var ok_e: bool = GameState.equip_skill_rune(rune_id, true)
	if ok_e:
		AudioManager.play_sfx("ui_equip", 0.04)
	_refresh_all()
	return ok_e


func get_rune_button_count() -> int:
	return _rune_buttons.size()


func get_yinyang_summary_text() -> String:
	return _yinyang_label.text if _yinyang_label != null else ""


func _render_node_detail(node_id: String) -> void:
	var nd: Dictionary = DataLoader.get_skill_node(node_id)
	_detail_rtl.get_v_scroll_bar().value = 0
	if nd.is_empty():
		_detail_rtl.text = "[color=#9ab0b6]将鼠标移至灵盘节点查看详情。[/color]"
		_btn_unlock.disabled = true
		if _skill_icon_rect != null:
			_skill_icon_rect.visible = false
		return

	var node_icon: Texture2D = IconLibrary.get_skill_icon_for_node(nd)
	if _skill_icon_rect != null:
		if node_icon != null:
			_skill_icon_rect.texture = node_icon
			_skill_icon_rect.visible = true
		else:
			_skill_icon_rect.visible = false

	var br_id: String = str(nd.get("branch", ""))
	var br_def: Dictionary = DataLoader.get_skill_branch(br_id)
	var bhex: String = str(br_def.get("accent_hex", "#eae4d6")).trim_prefix("#")
	var unlocked: bool = SkillBoardSystem.is_node_unlocked(node_id)
	var check: Dictionary = SkillBoardSystem.can_unlock_node(node_id)
	var status_txt: String = "[color=#6fd18c]已点亮[/color]" if unlocked else (
		"[color=#f0c27b]可点亮[/color]" if bool(check.get("ok", false)) else ("[color=#e36355]%s[/color]" % str(check.get("reason", "")))
	)

	var type_label: String = str(TYPE_LABELS.get(str(nd.get("type", "stat")), "节点"))
	_detail_rtl.text = "[color=#%s]%s[/color]\n[color=#95acb2]%s · %d阶 · %s[/color]\n消耗：%s墨能 ×%d\n效果：%s\n状态：%s" % [
		bhex,
		str(nd.get("name", node_id)),
		str(br_def.get("name", br_id)),
		int(nd.get("tier", 1)),
		type_label,
		str(br_def.get("short_name", br_id)),
		int(nd.get("cost_energy", 1)),
		str(nd.get("description", "")),
		status_txt,
	]
	_btn_unlock.disabled = not bool(check.get("ok", false))
	_btn_unlock.text = "已点亮" if unlocked else ("点亮节点" if bool(check.get("ok", false)) else "条件未满")

	var eff: Dictionary = nd.get("effects", {}) as Dictionary
	var sid: String = str(eff.get("unlock_skill", ""))
	if unlocked and not sid.is_empty() and not DataLoader.get_active_skill(sid).is_empty():
		var sk: Dictionary = DataLoader.get_active_skill(sid)
		var eff_cd: float = ActiveSkillSystem.get_effective_cooldown(sid)
		_detail_rtl.text += "\n[color=#d49b4b]主动招式：%s（调息 %.1fs）[/color]\n[color=#a9bcc2]%s[/color]" % [
			str(sk.get("name", sid)),
			eff_cd,
			str(sk.get("description", "")),
		]
		_skill_slot_row.visible = true
		var target_cat: String = str(sk.get("category", ""))
		var target_slot: int = ActiveSkillSystem.get_category_slot(target_cat)
		for slot_i in range(4):
			var bb: Button = _btn_bind_slots.get(slot_i, null) as Button
			if bb == null:
				continue
			var combo_txt: String = InputConfigSystem.get_wheel_combo_label(slot_i)
			var is_target: bool = slot_i == target_slot
			var in_slot: bool = ActiveSkillSystem.get_slot_skill(slot_i) == sid
			bb.disabled = not is_target
			if is_target:
				if in_slot:
					bb.text = "已装 %s" % combo_txt
				else:
					bb.text = "装至 %s" % combo_txt
			else:
				bb.text = "%s 异类" % combo_txt
			bb.add_theme_color_override("font_color", COLOR_AMBER if (in_slot and is_target) else (COLOR_PAPER_WHITE if is_target else Color(0.62, 0.66, 0.68, 1.0)))
	else:
		_skill_slot_row.visible = false


func _bind_selected_skill(slot_idx: int) -> bool:
	var nd: Dictionary = DataLoader.get_skill_node(_selected_node_id)
	var sid: String = str((nd.get("effects", {}) as Dictionary).get("unlock_skill", ""))
	if sid.is_empty():
		return false
	# 仅允许装配到技能所属分类槽位（同类单槽，跨类拒绝）
	if ActiveSkillSystem.equip_skill(slot_idx, sid):
		var sk: Dictionary = DataLoader.get_active_skill(sid)
		StoryToast.show_notice("已将「%s」装配至组合键 %s" % [str(sk.get("name", sid)), InputConfigSystem.get_wheel_combo_label(slot_idx)], COLOR_AMBER)
		_render_node_detail(_selected_node_id)
		return true
	StoryToast.show_notice("跨分类/未解锁招式不可装配（同类仅 1 槽）", COLOR_VERMILION)
	return false


func equip_selected_skill_to_category(category: String) -> bool:
	var nd: Dictionary = DataLoader.get_skill_node(_selected_node_id)
	var sid: String = str((nd.get("effects", {}) as Dictionary).get("unlock_skill", ""))
	if sid.is_empty():
		return false
	var slot_idx: int = ActiveSkillSystem.get_category_slot(category)
	return _bind_selected_skill(slot_idx)


func get_bind_buttons() -> Dictionary:
	return _btn_bind_slots
