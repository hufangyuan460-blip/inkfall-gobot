extends CanvasLayer
class_name SkillWheelOverlay
## 《墨劫》V8.3 时停技能轮盘（按住 Q / 手柄 RT 触发）：
## - 暗墨晕影 + 冷灰去色后处理（skill_wheel_vignette.gdshader）+ V8.4 真·全时停（SceneTree.paused + 暂停源栈，time_scale 恒 1.0）；
## - 四向对应 4 分类单槽位：上=blade_wave / 右=dash_step / 下=seal_break / 左=lantern_ward；
## - 锁定映射：手柄 RT+Y/B/A/X（上Y/右B/下A/左X），键盘 Q+1/I、2/J、3/K、4/L；
## - 每槽显示真实技能图标、名称、耗墨意、冷却、键位 glyph；底部提示 LB/↑ 葫芦、←/→ 丹药；反馈条显示时停嗑药 UI；
## - 冷却中 / 墨意不足灰显并变红提示但不可释放；暂停/模态/切房/死亡由 GameState 自动关闭。

const SLOT_COUNT: int = 4
const SLOT_DIR_NAMES: Array[String] = ["Up", "Right", "Down", "Left"]
const SLOT_OFFSETS: Array[Vector2] = [
	Vector2(0.0, -44.0),
	Vector2(68.0, 0.0),
	Vector2(0.0, 44.0),
	Vector2(-68.0, 0.0),
]
const CARD_SIZE: Vector2 = Vector2(70.0, 32.0)

var player_ref: Node2D = null
var _root: Control = null
var _vignette: ColorRect = null
var _vignette_mat: ShaderMaterial = null
var _canvas: Control = null
var _slot_panels: Array[PanelContainer] = []
var _slot_icons: Array[TextureRect] = []
var _slot_name_labels: Array[Label] = []
var _slot_cost_labels: Array[Label] = []
var _slot_cd_labels: Array[Label] = []
var _slot_key_labels: Array[Label] = []
var _slot_data: Array[Dictionary] = []
var _item_hint_panel: PanelContainer = null
var _gourd_hint_label: Label = null
var _consumable_hint_label: Label = null
var _feedback_panel: PanelContainer = null
var _feedback_label: Label = null
var _wheel_center: Vector2 = Vector2(240.0, 135.0)
var _active: bool = false
var _time: float = 0.0
var _ink_pulse: float = 0.0


class InkWheelCanvas extends Control:
	var center: Vector2 = Vector2(240.0, 135.0)
	var active: bool = false
	var pulse: float = 0.0
	var slot_ready: Array[bool] = [true, true, true, true]

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if not active:
			return
		var c: Vector2 = center
		var arm: float = 30.0 + 2.0 * sin(pulse * 3.2)
		# 水墨十字轮盘：外环墨晕 + 四向墨笔
		draw_circle(c, 28.0, Color(0.04, 0.065, 0.08, 0.22))
		draw_arc(c, 27.0, 0.0, TAU, 32, Color(0.58, 0.74, 0.78, 0.42), 1.4)
		draw_arc(c, 17.0, 0.0, TAU, 24, Color(0.80, 0.90, 0.92, 0.28), 1.0)
		draw_circle(c, 4.2, Color(0.10, 0.15, 0.18, 0.82))
		draw_circle(c, 2.2, Color(0.82, 0.94, 0.94, 0.80))
		# Cross arms with ink taper
		draw_line(c + Vector2(0.0, -8.0), c + Vector2(0.0, -arm - 12.0), Color(0.12, 0.17, 0.20, 0.80), 3.4)
		draw_line(c + Vector2(0.0, 8.0), c + Vector2(0.0, arm + 12.0), Color(0.12, 0.17, 0.20, 0.80), 3.4)
		draw_line(c + Vector2(-8.0, 0.0), c + Vector2(-arm - 12.0, 0.0), Color(0.12, 0.17, 0.20, 0.80), 3.4)
		draw_line(c + Vector2(8.0, 0.0), c + Vector2(arm + 12.0, 0.0), Color(0.12, 0.17, 0.20, 0.80), 3.4)
		# Soft ink wash along cross
		for i in range(4):
			var dir: Vector2 = [Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0)][i] as Vector2
			var col: Color = Color(0.70, 0.86, 0.88, 0.55) if slot_ready[i] else Color(0.86, 0.38, 0.30, 0.72)
			draw_line(c + dir * 12.0, c + dir * (arm + 10.0), col, 1.3)
			draw_arc(c + dir * 33.0, 5.0, 0.0, TAU, 14, Color(col.r, col.g, col.b, 0.65), 1.2)


func _ready() -> void:
	layer = 54
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	visible = false
	if not GameState.skill_wheel_changed.is_connected(_on_wheel_changed):
		GameState.skill_wheel_changed.connect(_on_wheel_changed)
	if not ActiveSkillSystem.slots_changed.is_connected(_on_slots_changed):
		ActiveSkillSystem.slots_changed.connect(_on_slots_changed)
	if not ActiveSkillSystem.cooldown_updated.is_connected(_on_cooldown_updated):
		ActiveSkillSystem.cooldown_updated.connect(_on_cooldown_updated)
	if not InputConfigSystem.input_device_changed.is_connected(_on_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_device_changed)


func _exit_tree() -> void:
	if GameState.skill_wheel_changed.is_connected(_on_wheel_changed):
		GameState.skill_wheel_changed.disconnect(_on_wheel_changed)
	if ActiveSkillSystem.slots_changed.is_connected(_on_slots_changed):
		ActiveSkillSystem.slots_changed.disconnect(_on_slots_changed)
	if ActiveSkillSystem.cooldown_updated.is_connected(_on_cooldown_updated):
		ActiveSkillSystem.cooldown_updated.disconnect(_on_cooldown_updated)
	if InputConfigSystem.input_device_changed.is_connected(_on_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_device_changed)


func _style_card(accent: Color, disabled: bool = false) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.052, 0.065, 0.88) if not disabled else Color(0.045, 0.052, 0.058, 0.72)
	sb.border_color = accent if not disabled else Color(0.42, 0.34, 0.30, 0.75)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 3.0
	sb.content_margin_right = 3.0
	sb.content_margin_top = 1.0
	sb.content_margin_bottom = 1.0
	return sb


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "SkillWheelRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_vignette = ColorRect.new()
	_vignette.name = "SkillWheelVignette"
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.color = Color(1.0, 1.0, 1.0, 1.0)
	if ResourceLoader.exists("res://shaders/skill_wheel_vignette.gdshader"):
		_vignette_mat = ShaderMaterial.new()
		_vignette_mat.shader = load("res://shaders/skill_wheel_vignette.gdshader")
		_vignette_mat.set_shader_parameter("active", 0.0)
		_vignette.material = _vignette_mat
	else:
		_vignette.color = Color(0.035, 0.065, 0.085, 0.0)
	_root.add_child(_vignette)

	_canvas = InkWheelCanvas.new()
	_canvas.name = "SkillWheelInkCanvas"
	_root.add_child(_canvas)

	_slot_panels.clear()
	_slot_icons.clear()
	_slot_name_labels.clear()
	_slot_cost_labels.clear()
	_slot_cd_labels.clear()
	_slot_key_labels.clear()
	_slot_data.clear()
	for i in range(SLOT_COUNT):
		_slot_data.append({})
		var card: PanelContainer = PanelContainer.new()
		card.name = "SkillSlot_%d_%s" % [i, SLOT_DIR_NAMES[i]]
		card.custom_minimum_size = CARD_SIZE
		card.size = CARD_SIZE
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", _style_card(Color(0.56, 0.72, 0.76, 0.85)))
		_root.add_child(card)
		_slot_panels.append(card)

		var vb: VBoxContainer = VBoxContainer.new()
		vb.name = "SlotBody"
		vb.add_theme_constant_override("separation", 0)
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(vb)

		var top_row: HBoxContainer = HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 2)
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(top_row)

		var icon: TextureRect = TextureRect.new()
		icon.name = "SlotIcon"
		icon.custom_minimum_size = Vector2(14.0, 14.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(icon)
		_slot_icons.append(icon)

		var name_lbl: Label = Label.new()
		name_lbl.name = "SlotName"
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 7)
		name_lbl.add_theme_color_override("font_color", Color(0.94, 0.92, 0.84, 1.0))
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_row.add_child(name_lbl)
		_slot_name_labels.append(name_lbl)

		var second_row: HBoxContainer = HBoxContainer.new()
		second_row.add_theme_constant_override("separation", 2)
		second_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(second_row)

		var cost_lbl: Label = Label.new()
		cost_lbl.name = "SlotCost"
		cost_lbl.add_theme_font_size_override("font_size", 6)
		cost_lbl.add_theme_color_override("font_color", Color(0.52, 0.86, 0.84, 0.96))
		cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		second_row.add_child(cost_lbl)
		_slot_cost_labels.append(cost_lbl)

		var cd_lbl: Label = Label.new()
		cd_lbl.name = "SlotCooldown"
		cd_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cd_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cd_lbl.clip_text = true
		cd_lbl.add_theme_font_size_override("font_size", 6)
		cd_lbl.add_theme_color_override("font_color", Color(0.78, 0.82, 0.82, 0.94))
		cd_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		second_row.add_child(cd_lbl)
		_slot_cd_labels.append(cd_lbl)

		var key_lbl: Label = Label.new()
		key_lbl.name = "SlotKey"
		key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_lbl.add_theme_font_size_override("font_size", 6)
		key_lbl.add_theme_color_override("font_color", Color(0.96, 0.80, 0.46, 0.98))
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(key_lbl)
		_slot_key_labels.append(key_lbl)

	# 底部道具提示条：LB/↑ 葫芦 + ←/→ 丹药
	_item_hint_panel = PanelContainer.new()
	_item_hint_panel.name = "WheelItemHintPanel"
	_item_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_hint_panel.position = Vector2(86.0, 214.0)
	_item_hint_panel.custom_minimum_size = Vector2(308.0, 24.0)
	var item_sb: StyleBoxFlat = _style_card(Color(0.84, 0.63, 0.30, 0.90), false)
	item_sb.bg_color = Color(0.035, 0.052, 0.065, 0.92)
	item_sb.set_border_width_all(2)
	_item_hint_panel.add_theme_stylebox_override("panel", item_sb)
	_root.add_child(_item_hint_panel)
	var hint_hb: HBoxContainer = HBoxContainer.new()
	hint_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hint_hb.add_theme_constant_override("separation", 10)
	hint_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_hint_panel.add_child(hint_hb)
	_gourd_hint_label = Label.new()
	_gourd_hint_label.name = "WheelGourdHint"
	_gourd_hint_label.add_theme_font_size_override("font_size", 7)
	_gourd_hint_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.54, 0.98))
	_gourd_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_hb.add_child(_gourd_hint_label)
	_consumable_hint_label = Label.new()
	_consumable_hint_label.name = "WheelConsumableHint"
	_consumable_hint_label.add_theme_font_size_override("font_size", 7)
	_consumable_hint_label.add_theme_color_override("font_color", Color(0.62, 0.92, 0.84, 0.98))
	_consumable_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_hb.add_child(_consumable_hint_label)

	# 时停嗑药 / 空存量反馈条
	_feedback_panel = PanelContainer.new()
	_feedback_panel.name = "WheelFeedbackPanel"
	_feedback_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_panel.position = Vector2(96.0, 242.0)
	_feedback_panel.custom_minimum_size = Vector2(288.0, 20.0)
	_feedback_panel.visible = false
	var fb_sb: StyleBoxFlat = _style_card(Color(0.90, 0.74, 0.36, 0.95), false)
	fb_sb.bg_color = Color(0.06, 0.075, 0.088, 0.94)
	fb_sb.set_border_width_all(2)
	_feedback_panel.add_theme_stylebox_override("panel", fb_sb)
	_root.add_child(_feedback_panel)
	_feedback_label = Label.new()
	_feedback_label.name = "WheelFeedbackLabel"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback_label.clip_text = true
	_feedback_label.add_theme_font_size_override("font_size", 7)
	_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	_feedback_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feedback_panel.add_child(_feedback_label)


func set_player_ref(p: Node2D) -> void:
	player_ref = p


func _on_wheel_changed(active: bool) -> void:
	if active:
		_open_visual()
	else:
		_close_visual()


func _on_slots_changed(_slots: Array) -> void:
	if _active:
		_refresh()


func _on_cooldown_updated() -> void:
	if _active:
		_refresh()


func _on_device_changed(_device: String) -> void:
	if _active:
		_refresh()


func _open_visual() -> void:
	_active = true
	visible = true
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("active", 1.0)
	elif _vignette != null:
		_vignette.color = Color(0.035, 0.065, 0.085, 0.62)
	_update_center()
	_refresh()


func _close_visual() -> void:
	_active = false
	visible = false
	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("active", 0.0)
	elif _vignette != null:
		_vignette.color = Color(0.035, 0.065, 0.085, 0.0)


func is_wheel_visible() -> bool:
	return _active and visible


func get_vignette_strength() -> float:
	if _vignette_mat != null:
		return float(_vignette_mat.get_shader_parameter("active"))
	if _vignette != null:
		return _vignette.color.a
	return 0.0


func _update_center() -> void:
	var c: Vector2 = Vector2(240.0, 135.0)
	if player_ref != null and is_instance_valid(player_ref):
		var canvas_xf: Transform2D = player_ref.get_global_transform_with_canvas()
		var sp: Vector2 = canvas_xf.origin
		# 主角坐标位于脚下的世界点，稍微上移作为轮盘中心
		sp.y -= 22.0
		c = sp
	_wheel_center = Vector2(clampf(c.x, 104.0, 376.0), clampf(c.y, 64.0, 146.0))
	if _canvas != null:
		_canvas.set("center", _wheel_center)


func _refresh() -> void:
	slot_ready_reset()
	for i in range(SLOT_COUNT):
		var sid: String = ActiveSkillSystem.get_slot_skill(i)
		var panel: PanelContainer = _slot_panels[i]
		var icon: TextureRect = _slot_icons[i]
		var name_lbl: Label = _slot_name_labels[i]
		var cost_lbl: Label = _slot_cost_labels[i]
		var cd_lbl: Label = _slot_cd_labels[i]
		var key_lbl: Label = _slot_key_labels[i]
		key_lbl.text = InputConfigSystem.get_wheel_combo_label(i)
		var data: Dictionary = {
			"slot": i,
			"skill_id": sid,
			"keystroke": key_lbl.text,
			"pad_key": InputConfigSystem.get_wheel_pad_label(i),
			"kb_key": InputConfigSystem.get_wheel_kb_label(i),
			"pad_combo": "RT+%s" % InputConfigSystem.get_wheel_pad_label(i),
			"kb_combo": "Q+%s" % InputConfigSystem.get_wheel_kb_label(i),
			"category": ActiveSkillSystem.get_slot_category(i),
		}
		if sid.is_empty():
			name_lbl.text = "未装配"
			cost_lbl.text = "—"
			cd_lbl.text = "空"
			icon.texture = null
			panel.add_theme_stylebox_override("panel", _style_card(Color(0.38, 0.42, 0.44, 0.72), true))
			data["available"] = false
			data["reason"] = "槽位未装配"
			data["name"] = name_lbl.text
			data["cost_text"] = cost_lbl.text
			data["cooldown_text"] = cd_lbl.text
			_slot_data[i] = data
			continue
		var sk: Dictionary = DataLoader.get_active_skill(sid)
		var sk_name: String = str(sk.get("short_name", sk.get("name", sid)))
		name_lbl.text = sk_name
		var ink_cost: int = int(sk.get("ink_cost", 0))
		cost_lbl.text = "墨 %d" % ink_cost
		icon.texture = IconLibrary.get_skill_icon(sid)
		var rem: float = ActiveSkillSystem.get_remaining_cooldown(sid)
		var max_cd: float = ActiveSkillSystem.get_effective_cooldown(sid)
		var no_ink: bool = ink_cost > 0 and float(GameState.ink_intent) < float(ink_cost)
		var on_cd: bool = rem > 0.0
		var can_cast: bool = not on_cd and not no_ink
		var accent: Color = Color.from_string(str(sk.get("accent_hex", "#9ef0e6")), Color(0.62, 0.94, 0.90))
		if on_cd:
			cd_lbl.text = "调息 %.1fs" % rem
			cd_lbl.add_theme_color_override("font_color", Color(0.86, 0.44, 0.36, 0.96))
			icon.modulate = Color(0.38, 0.42, 0.46, 0.72)
			name_lbl.add_theme_color_override("font_color", Color(0.58, 0.62, 0.64, 0.90))
			panel.add_theme_stylebox_override("panel", _style_card(Color(0.68, 0.34, 0.28, 0.72), true))
			data["reason"] = "调息中"
		elif no_ink:
			cd_lbl.text = "墨意不足"
			cd_lbl.add_theme_color_override("font_color", Color(0.92, 0.42, 0.32, 0.98))
			icon.modulate = Color(0.42, 0.40, 0.40, 0.70)
			name_lbl.add_theme_color_override("font_color", Color(0.72, 0.56, 0.52, 0.92))
			cost_lbl.add_theme_color_override("font_color", Color(0.94, 0.42, 0.32, 0.98))
			panel.add_theme_stylebox_override("panel", _style_card(Color(0.72, 0.32, 0.26, 0.82), true))
			data["reason"] = "墨意不足"
		else:
			cd_lbl.text = "就绪 %.1fs" % max_cd
			cd_lbl.add_theme_color_override("font_color", Color(0.64, 0.88, 0.78, 0.94))
			cost_lbl.add_theme_color_override("font_color", Color(0.52, 0.86, 0.84, 0.96))
			icon.modulate = Color(1.0, 1.0, 1.0, 1.0)
			name_lbl.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 1.0))
			panel.add_theme_stylebox_override("panel", _style_card(accent, false))
		if can_cast:
			set_slot_ready(i, true)
		data["available"] = can_cast
		data["on_cooldown"] = on_cd
		data["no_ink"] = no_ink
		data["remaining"] = rem
		data["max_cooldown"] = max_cd
		data["ink_cost"] = ink_cost
		data["name"] = name_lbl.text
		data["cost_text"] = cost_lbl.text
		data["cooldown_text"] = cd_lbl.text
		data["icon_path"] = str(sk.get("icon_path", ""))
		data["has_icon"] = icon.texture != null
		data["direction"] = ["up", "right", "down", "left"][i]
		_slot_data[i] = data
	_layout_slots()
	_refresh_item_hints()
	if _canvas != null:
		_canvas.queue_redraw()


func _refresh_item_hints() -> void:
	if _gourd_hint_label != null:
		var gourd_mode: String = "LB/↑" if InputConfigSystem.last_input_device == InputConfigSystem.DEVICE_GP else "H"
		_gourd_hint_label.text = "[%s] 灯油葫芦 %d/%d · %s" % [gourd_mode, GameState.gourd_charges, GameState.gourd_max_charges, GameState.get_gourd_heal_short()]
	if _consumable_hint_label != null:
		var info: Dictionary = GameState.get_current_quick_consumable_info()
		var cnt: int = int(info.get("count", 0))
		var cons_mode: String = "←/→" if InputConfigSystem.last_input_device == InputConfigSystem.DEVICE_GP else "Z/C"
		if cnt > 0:
			_consumable_hint_label.text = "[%s] %s ×%d" % [cons_mode, str(info.get("name", "丹药")), cnt]
		else:
			_consumable_hint_label.text = "[%s] 无可用丹药" % cons_mode
	if _feedback_panel != null and _feedback_label != null:
		var txt: String = ""
		if player_ref != null and is_instance_valid(player_ref) and player_ref.has_method("get_wheel_feedback_text"):
			txt = str(player_ref.call("get_wheel_feedback_text"))
		_feedback_panel.visible = not txt.is_empty()
		_feedback_label.text = txt


func slot_ready_reset() -> void:
	if _canvas != null:
		_canvas.set("slot_ready", [true, true, true, true])


func set_slot_ready(slot_index: int, ready: bool) -> void:
	if _canvas == null:
		return
	var arr: Array = (_canvas.get("slot_ready") as Array).duplicate()
	if slot_index >= 0 and slot_index < arr.size():
		arr[slot_index] = ready
		_canvas.set("slot_ready", arr)


func _layout_slots() -> void:
	var half: Vector2 = CARD_SIZE * 0.5
	for i in range(SLOT_COUNT):
		var p: Vector2 = _wheel_center + SLOT_OFFSETS[i] - half
		_slot_panels[i].position = Vector2(round(p.x), round(p.y))
		_slot_panels[i].size = CARD_SIZE


func _process(delta: float) -> void:
	if not _active:
		return
	if not GameState.skill_wheel_active:
		_close_visual()
		return
	_time += delta / maxf(0.05, Engine.time_scale)
	_update_center()
	_layout_slots()
	_refresh()
	if _canvas != null:
		_canvas.set("active", true)
		_canvas.set("pulse", _time)
		_canvas.queue_redraw()


# ---- 测试/调试可读接口 ----
func get_slot_data() -> Array[Dictionary]:
	return _slot_data.duplicate(true)


func get_slot_panel(slot_index: int) -> PanelContainer:
	if slot_index >= 0 and slot_index < _slot_panels.size():
		return _slot_panels[slot_index]
	return null


func get_slot_icon(slot_index: int) -> TextureRect:
	if slot_index >= 0 and slot_index < _slot_icons.size():
		return _slot_icons[slot_index]
	return null


func get_slot_labels(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= SLOT_COUNT:
		return {}
	return {
		"name": _slot_name_labels[slot_index],
		"cost": _slot_cost_labels[slot_index],
		"cooldown": _slot_cd_labels[slot_index],
		"key": _slot_key_labels[slot_index],
	}


func get_wheel_center() -> Vector2:
	return _wheel_center


func get_canvas_node() -> Control:
	return _canvas


func has_cold_ink_vignette() -> bool:
	return _vignette != null and _vignette_mat != null


func has_desaturate_shader() -> bool:
	return _vignette_mat != null and _vignette_mat.shader != null and _vignette_mat.shader.code.contains("desaturate_amount")


func get_vignette_alpha() -> float:
	if _vignette_mat != null:
		return float(_vignette_mat.get_shader_parameter("active"))
	return 0.0


func get_item_hint_texts() -> Dictionary:
	return {
		"gourd": _gourd_hint_label.text if _gourd_hint_label != null else "",
		"consumable": _consumable_hint_label.text if _consumable_hint_label != null else "",
	}


func get_feedback_text() -> String:
	return _feedback_label.text if _feedback_label != null and _feedback_panel != null and _feedback_panel.visible else ""


func is_feedback_visible() -> bool:
	return _feedback_panel != null and _feedback_panel.visible


func get_item_hint_panel() -> PanelContainer:
	return _item_hint_panel


func get_feedback_panel() -> PanelContainer:
	return _feedback_panel
