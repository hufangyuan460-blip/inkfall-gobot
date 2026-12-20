extends CanvasLayer
class_name GameHud
## 《墨劫》极简全屏 ARPG HUD（类神之天平/Diablo 克制布局）：
## 左上细血条 + 当前景名；右上极简行囊计数与静音态；底部短提示；Esc 紧凑暂停/音量面板。

var _hp_fill: ColorRect
var _hp_label: Label
var _room_label: Label
var _loot_label: Label
var _mute_label: Label
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween = null

var _pause_backdrop: ColorRect
var _pause_panel: PanelContainer
var _master_slider: HSlider
var _bgm_slider: HSlider
var _sfx_slider: HSlider
var _is_hub: bool = false


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()
	_build_pause_overlay()
	GameState.hp_changed.connect(_on_hp_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.toast_requested.connect(show_toast)
	_on_hp_changed(GameState.current_hp, GameState.max_hp)
	_on_inventory_changed(GameState.inventory)


func _exit_tree() -> void:
	if GameState.hp_changed.is_connected(_on_hp_changed):
		GameState.hp_changed.disconnect(_on_hp_changed)
	if GameState.inventory_changed.is_connected(_on_inventory_changed):
		GameState.inventory_changed.disconnect(_on_inventory_changed)
	if GameState.toast_requested.is_connected(show_toast):
		GameState.toast_requested.disconnect(show_toast)


func set_room_info(room_name: String, is_hub: bool) -> void:
	_is_hub = is_hub
	if _room_label != null:
		_room_label.text = room_name


func is_pause_open() -> bool:
	return _pause_backdrop != null and _pause_backdrop.visible


func toggle_pause() -> void:
	if SceneRouter.is_transitioning:
		return
	var next_open: bool = not _pause_backdrop.visible
	_pause_backdrop.visible = next_open
	get_tree().paused = next_open
	GameState.request_input_reset("pause" if next_open else "resume")
	AudioManager.play_sfx("ui_click", 0.04)
	if next_open:
		_master_slider.value = AudioManager.master_volume
		_bgm_slider.value = AudioManager.bgm_volume
		_sfx_slider.value = AudioManager.sfx_volume


func _process(_delta: float) -> void:
	if _mute_label != null:
		_mute_label.text = "[M] 静音" if AudioManager.muted else "[M] 音"


func _build_hud() -> void:
	var root: Control = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 左上角：极简血条 + 景名
	var hp_bg: ColorRect = ColorRect.new()
	hp_bg.position = Vector2(10, 9)
	hp_bg.size = Vector2(106, 7)
	hp_bg.color = Color(0.055, 0.067, 0.082, 0.88)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.position = Vector2(11, 10)
	_hp_fill.size = Vector2(104, 5)
	_hp_fill.color = Color(0.76, 0.22, 0.20, 0.96)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hp_fill)

	_hp_label = Label.new()
	_hp_label.position = Vector2(120, 6)
	_hp_label.add_theme_font_size_override("font_size", 8)
	_hp_label.add_theme_color_override("font_color", Color(0.92, 0.89, 0.84, 0.95))
	root.add_child(_hp_label)

	_room_label = Label.new()
	_room_label.position = Vector2(10, 18)
	_room_label.add_theme_font_size_override("font_size", 8)
	_room_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.84, 0.90))
	root.add_child(_room_label)

	# 右上角：行囊拾取数 + 静音提示
	_loot_label = Label.new()
	_loot_label.position = Vector2(358, 7)
	_loot_label.size = Vector2(72, 14)
	_loot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_loot_label.add_theme_font_size_override("font_size", 8)
	_loot_label.add_theme_color_override("font_color", Color(0.84, 0.80, 0.68, 0.92))
	root.add_child(_loot_label)

	_mute_label = Label.new()
	_mute_label.position = Vector2(432, 7)
	_mute_label.size = Vector2(40, 14)
	_mute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mute_label.add_theme_font_size_override("font_size", 8)
	_mute_label.add_theme_color_override("font_color", Color(0.70, 0.78, 0.80, 0.85))
	root.add_child(_mute_label)

	# 左下极简操作角标
	var keys_hint: Label = Label.new()
	keys_hint.text = "A/D 移 · Space 跳 · Shift 闪 · 左/J 轻 · 右/L 重 · Esc 暂停"
	keys_hint.position = Vector2(10, 255)
	keys_hint.add_theme_font_size_override("font_size", 7)
	keys_hint.add_theme_color_override("font_color", Color(0.76, 0.80, 0.82, 0.68))
	root.add_child(keys_hint)

	# 底部居中淡入淡出提示条
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.position = Vector2(115, 224)
	_toast_panel.custom_minimum_size = Vector2(250, 20)
	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 8)
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82, 1.0))
	_toast_panel.add_child(_toast_label)
	root.add_child(_toast_panel)


func _build_pause_overlay() -> void:
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.visible = false
	_pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.03, 0.04, 0.05, 0.68)
	add_child(_pause_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(190, 148)
	center.add_child(_pause_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_pause_panel.add_child(vbox)

	var title: Label = Label.new()
	title.text = "暂 停 · 设 置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 11)
	vbox.add_child(title)

	_master_slider = _add_slider_row(vbox, "总音量", AudioManager.master_volume)
	_bgm_slider = _add_slider_row(vbox, "音 乐", AudioManager.bgm_volume)
	_sfx_slider = _add_slider_row(vbox, "音 效", AudioManager.sfx_volume)

	var btn_resume: Button = Button.new()
	btn_resume.text = "继续修行"
	btn_resume.pressed.connect(toggle_pause)
	vbox.add_child(btn_resume)

	var btn_hub: Button = Button.new()
	btn_hub.text = "归返栖云观"
	btn_hub.pressed.connect(func() -> void:
		if is_pause_open():
			toggle_pause()
		if not _is_hub:
			SceneRouter.go_to_hub("default")
	)
	vbox.add_child(btn_hub)

	var btn_title: Button = Button.new()
	btn_title.text = "返回标题"
	btn_title.pressed.connect(func() -> void:
		if is_pause_open():
			toggle_pause()
		SceneRouter.go_to_title()
	)
	vbox.add_child(btn_title)


func _add_slider_row(parent: VBoxContainer, label_text: String, initial_val: float) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(36, 0)
	lbl.add_theme_font_size_override("font_size", 8)
	row.add_child(lbl)

	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial_val
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(_v: float) -> void:
		AudioManager.set_volumes(_master_slider.value, _bgm_slider.value, _sfx_slider.value)
	)
	row.add_child(slider)
	parent.add_child(row)
	return slider


func _on_hp_changed(cur: int, mx: int) -> void:
	if _hp_fill == null:
		return
	var ratio: float = clampf(float(cur) / float(maxi(1, mx)), 0.0, 1.0)
	_hp_fill.size.x = round(104.0 * ratio)
	_hp_label.text = "%d/%d" % [cur, mx]


func _on_inventory_changed(_items: Dictionary) -> void:
	if _loot_label == null:
		return
	_loot_label.text = "行囊：%d" % GameState.get_total_item_count()


func show_toast(message: String) -> void:
	if _toast_panel == null:
		return
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.85)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.35)
	_toast_tween.tween_callback(func() -> void:
		_toast_panel.visible = false
	)
