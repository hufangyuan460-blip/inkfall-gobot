extends CanvasLayer
class_name ChestRewardPopup
## 《墨劫》V8.3 开宝箱战利品展示浮层（不阻塞操作 / 不暂停 / 不锁输入）：
## - 监听 LootChestSystem.chest_reward_show_requested(payload) 立即呈现宝箱标题与全部物品；
## - 每件物品展示真实像素图标（统一暗底图标板）、5 阶稀有度亮色边框 + 内侧微光、unique 赤红呼吸光边、
##   中文名称与「×数量」；多件并排展示，底部显示附赠墨能；
## - V8.4 精简为右上角紧凑 Toast 小卡：1.8s 自动淡出；连续开箱立刻中断旧展示并原地替换为新内容（单一展示槽）。

signal reward_shown(payload: Dictionary)
signal reward_dismissed()

const BASE_PANEL_POS: Vector2 = Vector2(4.0, 56.0)
const BASE_PANEL_SIZE: Vector2 = Vector2(134, 92)
const DEFAULT_AUTO_DISMISS_SEC: float = 1.8
const FADE_OUT_SEC: float = 0.22

var _root: Control = null
var _panel: PanelContainer = null
var _title_label: Label = null
var _sub_label: Label = null
var _items_row: GridContainer = null
var _footer_label: Label = null
var _hint_label: Label = null
var _unique_overlays: Array[Panel] = []
var _visible: bool = false
var _payload: Dictionary = {}
var _last_payload: Dictionary = {}
var _show_count: int = 0
var _shown_at_ms: int = 0
var _auto_dismiss_sec: float = DEFAULT_AUTO_DISMISS_SEC
var _dismissed_by_input: int = 0
var _time_sec: float = 0.0
var _active_fade_tween: Tween = null
var _tween_kill_count: int = 0
var _replace_count: int = 0


func _ready() -> void:
	layer = 58
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_panel.visible = false
	if not LootChestSystem.chest_reward_show_requested.is_connected(_on_reward_requested):
		LootChestSystem.chest_reward_show_requested.connect(_on_reward_requested)


func _exit_tree() -> void:
	if LootChestSystem.chest_reward_show_requested.is_connected(_on_reward_requested):
		LootChestSystem.chest_reward_show_requested.disconnect(_on_reward_requested)


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "ChestRewardRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_panel = PanelContainer.new()
	_panel.name = "ChestRewardCard"
	_panel.position = BASE_PANEL_POS
	_panel.custom_minimum_size = BASE_PANEL_SIZE
	_panel.size = BASE_PANEL_SIZE
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_panel_style("common")
	_root.add_child(_panel)
	_panel.minimum_size_changed.connect(_panel.reset_size, CONNECT_DEFERRED)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.name = "ChestRewardBody"
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(vb)

	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 3)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)

	_title_label = Label.new()
	_title_label.name = "ChestRewardTitle"
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.custom_minimum_size = Vector2(0.0, 0.0)
	_title_label.add_theme_font_size_override("font_size", 12)
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.92, 0.78, 1.0))
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_title_label)

	_sub_label = Label.new()
	_sub_label.name = "ChestRewardSubtitle"
	_sub_label.visible = false
	_sub_label.add_theme_font_size_override("font_size", 12)
	_sub_label.clip_text = true
	_sub_label.add_theme_color_override("font_color", Color(0.78, 0.86, 0.86, 0.92))
	_sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_child(_sub_label)

	_items_row = GridContainer.new()
	_items_row.name = "ChestRewardItems"
	_items_row.columns = 2
	_items_row.add_theme_constant_override("h_separation", 2)
	_items_row.add_theme_constant_override("v_separation", 1)
	_items_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_items_row)

	_footer_label = Label.new()
	_footer_label.name = "ChestRewardFooter"
	_footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_label.custom_minimum_size = Vector2(0.0, 0.0)
	_footer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_label.add_theme_font_size_override("font_size", 12)
	_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_label.add_theme_color_override("font_color", Color(0.72, 0.90, 0.84, 0.95))
	_footer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_footer_label)

	_hint_label = Label.new()
	_hint_label.name = "ChestRewardHint"
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.text = "A / 空格收起"
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.62, 0.68, 0.70, 0.86))
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hint_label)


func _apply_panel_style(chest_rarity: String) -> void:
	var chest_col: Color = UiThemeFactory.rarity_color(chest_rarity)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.045, 0.058, 0.95)
	sb.border_color = chest_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.shadow_color = Color(chest_col.r, chest_col.g, chest_col.b, 0.42)
	sb.shadow_size = 3
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	sb.set_meta("ink_ui_skin", UiThemeFactory.SKIN_ID)
	sb.set_meta("chest_rarity", chest_rarity)
	_panel.add_theme_stylebox_override("panel", sb)


func _on_reward_requested(payload: Dictionary) -> void:
	show_rewards(payload)


func show_rewards(payload: Dictionary) -> void:
	# V8.4 新开即跳：中断/跳过上一条展示，原地替换为新宝箱内容（同一实例单一展示槽，无排队无叠层）
	if _visible or _active_fade_tween != null:
		_replace_count += 1
	_kill_active_tween()
	_payload = payload.duplicate(true)
	_last_payload = _payload
	_show_count += 1
	_shown_at_ms = Time.get_ticks_msec()
	_visible = true
	_time_sec = 0.0
	_panel.visible = true
	_root.visible = true
	_root.modulate.a = 1.0
	_apply_panel_style(str(payload.get("chest_rarity", "common")))
	_title_label.text = UiThemeFactory.display_name(payload.get("title"), "宝匣 · 战利品")
	var chest_rarity: String = str(payload.get("chest_rarity", "common"))
	_sub_label.text = "%s · %s" % [UiThemeFactory.rarity_label(chest_rarity), "获得物品清单"]
	_rebuild_item_cards(payload.get("items", []) as Array)
	var bonus_energy: int = int(payload.get("bonus_energy", 0))
	if bonus_energy > 0:
		_footer_label.text = "墨能 %s ×%d" % [UiThemeFactory.display_name(payload.get("bonus_branch_name"), "墨能"), bonus_energy]
	else:
		_footer_label.text = ""
	_footer_label.visible = bonus_energy > 0
	_start_lifecycle_tween()
	reward_shown.emit(_payload)


func _kill_active_tween() -> void:
	if _active_fade_tween != null and _active_fade_tween.is_valid():
		_active_fade_tween.kill()
		_tween_kill_count += 1
	_active_fade_tween = null


func _start_lifecycle_tween() -> void:
	_kill_active_tween()
	_active_fade_tween = create_tween()
	_active_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	var hold_sec: float = maxf(0.01, _auto_dismiss_sec - FADE_OUT_SEC)
	_active_fade_tween.tween_interval(hold_sec)
	_active_fade_tween.tween_property(_root, "modulate:a", 0.0, FADE_OUT_SEC)
	_active_fade_tween.tween_callback(dismiss)


func _rebuild_item_cards(items: Array) -> void:
	for c in _items_row.get_children():
		_items_row.remove_child(c)
		c.queue_free()
	_items_row.columns = mini(2, maxi(1, items.size()))
	_panel.size = BASE_PANEL_SIZE
	_unique_overlays.clear()
	if items.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.name = "ChestRewardEmpty"
		empty_lbl.text = "空匣 · 唯余墨息"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", Color(0.74, 0.80, 0.82, 0.92))
		_items_row.add_child(empty_lbl)
		return
	for it_v in items:
		if typeof(it_v) != TYPE_DICTIONARY:
			continue
		var it: Dictionary = it_v as Dictionary
		var card := _make_item_card(it)
		_items_row.add_child(card)
		card.modulate.a = 0.25
		var reveal := card.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		reveal.tween_property(card,"modulate:a",1.0,0.12).set_delay(minf(0.12,0.025 * (_items_row.get_child_count()-1)))


func _make_item_card(it: Dictionary) -> PanelContainer:
	var rarity: String = str(it.get("rarity", "common"))
	var rcol: Color = UiThemeFactory.rarity_color(rarity)
	var card: PanelContainer = PanelContainer.new()
	card.name = "RewardItem_%s" % str(it.get("item_id", "item"))
	card.custom_minimum_size = Vector2(60, 40)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", UiThemeFactory.make_rarity_card_style(rarity, false))
	card.set_meta("rarity", rarity)
	card.set_meta("item_id", str(it.get("item_id", "")))
	card.set_meta("icon_border_px", UiThemeFactory.RARITY_BORDER_PX)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var icon_holder: Control = Control.new()
	icon_holder.custom_minimum_size = Vector2(16.0, 15.0)
	icon_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(icon_holder)

	var plate: Panel = UiThemeFactory.make_icon_plate(Vector2(16.0, 15.0))
	plate.position = Vector2(0.0, 0.0)
	icon_holder.add_child(plate)

	var icon: TextureRect = TextureRect.new()
	icon.name = "RewardIcon"
	icon.position = Vector2(2, 1)
	icon.size = Vector2(13.0, 13.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_path: String = str(it.get("icon_path", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		icon.texture = load(icon_path) as Texture2D
	if icon.texture == null:
		icon.texture = IconLibrary.get_item_icon(str(it.get("item_id", "")))
	UiThemeFactory.fit_item_icon(icon, Rect2(2, 1, 13, 13))
	icon_holder.add_child(icon)

	var name_lbl: Label = Label.new()
	name_lbl.name = "RewardItemName"
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name_lbl.text = UiThemeFactory.display_name(it.get("name"), "未知物")
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", rcol.lerp(Color.WHITE, 0.42))
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(name_lbl)

	var qty_lbl: Label = Label.new()
	qty_lbl.name = "RewardItemQty"
	qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_lbl.text = "×%d" % maxi(1, int(it.get("quantity", 1)))
	qty_lbl.add_theme_font_size_override("font_size", 12)
	qty_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.86, 0.98))
	qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(qty_lbl)

	if rarity == "unique":
		var breath: Panel = UiThemeFactory.make_unique_breath_overlay()
		card.add_child(breath)
		card.move_child(breath, 0)
		_unique_overlays.append(breath)
	return card


func dismiss() -> void:
	if not _visible:
		return
	_kill_active_tween()
	_visible = false
	_panel.visible = false
	_root.modulate.a = 1.0
	reward_dismissed.emit()


func _input(event: InputEvent) -> void:
	if not _visible:
		return
	# 背包暂停中由面板自身接收 A/点击；浮层不抢输入，仍自动淡出
	if get_tree() != null and get_tree().paused:
		return
	var do_dismiss: bool = false
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and int(jb.button_index) == JOY_BUTTON_A:
			do_dismiss = true
	elif event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		var code: int = int(kev.keycode) if int(kev.keycode) != 0 else int(kev.physical_keycode)
		if kev.pressed and not kev.echo and code == KEY_SPACE:
			do_dismiss = true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and int(mb.button_index) == MOUSE_BUTTON_LEFT:
			do_dismiss = true
	if do_dismiss:
		_dismissed_by_input += 1
		dismiss()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _visible:
		return
	_time_sec += delta
	for card in _items_row.get_children():
		if card is PanelContainer and card.get_meta("rarity","") in ["rare","mystic","unique"]:
			var panel := card.get_theme_stylebox("panel") as StyleBoxFlat
			if panel != null:
				var glow := UiThemeFactory.rarity_color(str(card.get_meta("rarity")))
				glow.a = 0.24 + 0.15 * sin(_time_sec * 3.5 + card.get_index())
				panel.shadow_color = glow
				panel.shadow_size = 3
	# unique 赤红呼吸光边
	for i in range(_unique_overlays.size()):
		var ov: Panel = _unique_overlays[i]
		if ov != null and is_instance_valid(ov):
			ov.modulate.a = 0.55 + 0.42 * (0.5 + 0.5 * sin(_time_sec * 4.2 + float(i) * 0.7))
	# 自动淡出由 TWEEN_PAUSE_PROCESS 生命周期 Tween 驱动；此处仅维护 unique 呼吸光相位


# ---- 测试/调试接口 ----
func is_popup_visible() -> bool:
	return _visible and _panel != null and _panel.visible


func get_last_payload() -> Dictionary:
	return _last_payload.duplicate(true)


func get_title_text() -> String:
	return _title_label.text if _title_label != null else ""


func get_footer_text() -> String:
	return _footer_label.text if _footer_label != null else ""


func get_item_cards() -> Array[PanelContainer]:
	var out: Array[PanelContainer] = []
	for c in _items_row.get_children():
		if c is PanelContainer and not c.is_queued_for_deletion():
			out.append(c as PanelContainer)
	return out


func get_item_card_texts() -> Array[String]:
	var out: Array[String] = []
	for card in get_item_cards():
		var nl: Label = card.find_child("RewardItemName", true, false) as Label
		var ql: Label = card.find_child("RewardItemQty", true, false) as Label
		out.append("%s %s" % [nl.text if nl != null else "", ql.text if ql != null else ""])
	return out


func get_show_count() -> int:
	return _show_count


func get_visible_alpha() -> float:
	return _root.modulate.a if _visible and _root != null else 0.0


func get_dismissed_by_input_count() -> int:
	return _dismissed_by_input


func get_panel_rect() -> Rect2:
	if _panel == null:
		return Rect2()
	return Rect2(_panel.position, _panel.size)


func get_panel_position() -> Vector2:
	return _panel.position if _panel != null else Vector2.ZERO


func get_panel_size() -> Vector2:
	return _panel.size if _panel != null else Vector2.ZERO


func get_default_auto_dismiss_sec() -> float:
	return DEFAULT_AUTO_DISMISS_SEC


func get_auto_dismiss_seconds() -> float:
	return _auto_dismiss_sec


func get_tween_kill_count() -> int:
	return _tween_kill_count


func get_replace_count() -> int:
	return _replace_count


func has_active_tween() -> bool:
	return _active_fade_tween != null and _active_fade_tween.is_valid()


func set_auto_dismiss_seconds(sec: float) -> void:
	_auto_dismiss_sec = maxf(0.05, sec)
	if _visible:
		_start_lifecycle_tween()


func is_unique_breath_active() -> bool:
	return not _unique_overlays.is_empty()


func get_unique_overlay_alpha() -> float:
	if _unique_overlays.is_empty():
		return 0.0
	return _unique_overlays[0].modulate.a
