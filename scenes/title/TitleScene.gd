extends Control
## 《墨劫》极简全屏标题页：100% 展示 camp-temple-bg.jpg + 「墨劫」标题 + 开始/继续/设置 3 按钮，零后台数值条。

@onready var btn_start: Button = $CenterMenu/VBox/BtnStart
@onready var btn_continue: Button = $CenterMenu/VBox/BtnContinue
@onready var btn_settings: Button = $CenterMenu/VBox/BtnSettings
@onready var settings_backdrop: ColorRect = $SettingsBackdrop
@onready var master_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowMaster/SliderMaster
@onready var bgm_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowBgm/SliderBgm
@onready var sfx_slider: HSlider = $SettingsBackdrop/Center/Panel/VBox/RowSfx/SliderSfx
@onready var btn_close_settings: Button = $SettingsBackdrop/Center/Panel/VBox/BtnClose
var _difficulty_btns: Dictionary = {}
var _difficulty_desc: Label = null
var _settings_vbox: VBoxContainer = null
# V7.3 设置页签：基础设置 | 按键设置（标题与游戏内暂停共用 KeybindSettingsPanel）
var _settings_tab: String = "basic"
var _settings_tab_buttons: Dictionary = {}
var _basic_controls: Array[Control] = []
var _keybind_panel: KeybindSettingsPanel = null
var _settings_panel_node: Control = null


func _ready() -> void:
	AudioManager.play_bgm("camp")
	settings_backdrop.visible = false
	btn_continue.disabled = not GameState.has_save_file()
	_settings_vbox = settings_backdrop.get_node("Center/Panel/VBox") as VBoxContainer
	var hdr: Label = settings_backdrop.get_node_or_null("Center/Panel/VBox/Header") as Label
	if hdr != null:
		hdr.text = "设 置 · 难度 / 音 量"
	var panel_node: Control = settings_backdrop.get_node("Center/Panel") as Control
	if panel_node != null:
		panel_node.custom_minimum_size = Vector2(228.0, 186.0)

	btn_start.pressed.connect(_on_start_pressed)
	btn_continue.pressed.connect(_on_continue_pressed)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_close_settings.pressed.connect(_on_close_settings)

	master_slider.value = AudioManager.master_volume
	bgm_slider.value = AudioManager.bgm_volume
	sfx_slider.value = AudioManager.sfx_volume
	master_slider.value_changed.connect(_on_volume_changed)
	bgm_slider.value_changed.connect(_on_volume_changed)
	sfx_slider.value_changed.connect(_on_volume_changed)

	_build_difficulty_selector()
	_build_settings_tabs()
	GameState.difficulty_changed.connect(_refresh_difficulty_selector)
	_refresh_difficulty_selector(GameState.difficulty_id)
	btn_start.grab_focus()


func _build_settings_tabs() -> void:
	if _settings_vbox == null:
		return
	_settings_panel_node = settings_backdrop.get_node_or_null("Center/Panel") as Control
	_basic_controls.clear()
	for c in _settings_vbox.get_children():
		if c is Control and str(c.name) != "Header" and str(c.name) != "SettingsTabs":
			_basic_controls.append(c as Control)
	# 页签行（紧随标题）
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "SettingsTabs"
	tab_row.add_theme_constant_override("separation", 5)
	_settings_vbox.add_child(tab_row)
	_settings_vbox.move_child(tab_row, 1)
	_settings_tab_buttons.clear()
	for pair in [["basic", "基础设置"], ["keybind", "按键设置"]]:
		var tid: String = str(pair[0])
		var tbtn: Button = Button.new()
		tbtn.name = "SettingsTab_%s" % tid
		tbtn.text = str(pair[1])
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.custom_minimum_size = Vector2(0.0, 18.0)
		tbtn.add_theme_font_size_override("font_size", 8)
		tbtn.focus_mode = Control.FOCUS_ALL
		var captured: String = tid
		tbtn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", 0.04)
			set_settings_tab(captured)
		)
		tab_row.add_child(tbtn)
		_settings_tab_buttons[tid] = tbtn
	# 按键设置组件（双列 17 项）
	_keybind_panel = KeybindSettingsPanel.new()
	_keybind_panel.name = "TitleKeybindPanel"
	_keybind_panel.visible = false
	_keybind_panel.closed_requested.connect(func() -> void: set_settings_tab("basic"))
	_settings_vbox.add_child(_keybind_panel)
	_apply_settings_tab()


func get_settings_tab() -> String:
	return _settings_tab


func is_keybind_tab_active() -> bool:
	return _settings_tab == "keybind"


func get_keybind_panel() -> KeybindSettingsPanel:
	return _keybind_panel


func set_settings_tab(tab: String) -> void:
	if tab != "keybind":
		tab = "basic"
	if InputConfigSystem.is_listening() and tab != _settings_tab:
		InputConfigSystem.cancel_listen()
	_settings_tab = tab
	_apply_settings_tab()
	if not settings_backdrop.visible:
		return
	if tab == "keybind" and _keybind_panel != null:
		_keybind_panel.focus_first_binding.call_deferred()
	else:
		btn_close_settings.grab_focus.call_deferred()


func cycle_settings_tab(dir: int) -> void:
	if InputConfigSystem.is_listening():
		return
	AudioManager.play_sfx("ui_click", 0.04)
	set_settings_tab("keybind" if _settings_tab == "basic" else "basic")


func _apply_settings_tab() -> void:
	var show_basic: bool = (_settings_tab == "basic")
	for c in _basic_controls:
		if c != null and is_instance_valid(c):
			c.visible = show_basic
	if _keybind_panel != null and is_instance_valid(_keybind_panel):
		_keybind_panel.visible = not show_basic
	if _settings_panel_node != null:
		_settings_panel_node.custom_minimum_size = Vector2(228.0, 186.0) if show_basic else Vector2(466.0, 250.0)
	for tid in _settings_tab_buttons.keys():
		var btn: Button = _settings_tab_buttons[tid] as Button
		if btn == null:
			continue
		var active: bool = str(tid) == _settings_tab
		btn.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42, 1.0) if active else Color(0.74, 0.78, 0.80, 0.92))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.86, 0.88, 0.90, 0.90)


func _build_difficulty_selector() -> void:
	# 难度四档完全收进「设置」面板（主菜单不再平铺难度行）
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DifficultySection"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.070, 0.086, 0.78)
	sb.border_color = Color(0.44, 0.37, 0.27, 0.85)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 5.0
	sb.content_margin_right = 5.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 3.0
	panel.add_theme_stylebox_override("panel", sb)
	if _settings_vbox != null:
		_settings_vbox.add_child(panel)
		_settings_vbox.move_child(panel, 1)
	else:
		add_child(panel)
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var lbl: Label = Label.new()
	lbl.text = "难度 · 四档（战斗中锁定，非战斗可切）"
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.63, 0.30, 1.0))
	vb.add_child(lbl)
	var row: HBoxContainer = HBoxContainer.new()
	row.name = "DifficultyRow"
	row.add_theme_constant_override("separation", 3)
	vb.add_child(row)
	for def in DataLoader.get_difficulty_defs():
		var did: String = str(def.get("id", ""))
		var btn: Button = Button.new()
		btn.name = "BtnDiff_%s" % did
		btn.text = str(def.get("name", did))
		btn.custom_minimum_size = Vector2(50.0, 18.0)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.add_theme_font_size_override("font_size", 8)
		btn.tooltip_text = str(def.get("subtitle", ""))
		btn.pressed.connect(func() -> void:
			if GameState.set_difficulty(did, "title"):
				AudioManager.play_sfx("ui_equip", 0.05)
				_refresh_difficulty_selector(did)
			else:
				AudioManager.play_sfx("ui_click", 0.04)
		)
		row.add_child(btn)
		_difficulty_btns[did] = btn
	_difficulty_desc = Label.new()
	_difficulty_desc.name = "DifficultyDesc"
	_difficulty_desc.add_theme_font_size_override("font_size", 7)
	_difficulty_desc.add_theme_color_override("font_color", Color(0.78, 0.84, 0.84, 0.92))
	_difficulty_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_difficulty_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_difficulty_desc)


func _refresh_difficulty_selector(_id: String) -> void:
	var def: Dictionary = GameState.get_difficulty_def()
	for did in _difficulty_btns.keys():
		var btn: Button = _difficulty_btns[did] as Button
		var active: bool = str(did) == GameState.difficulty_id
		var d: Dictionary = DataLoader.get_difficulty(str(did))
		btn.add_theme_color_override("font_color", Color.from_string(str(d.get("title_color", "#e6d7b8")), Color(0.9, 0.9, 0.9)) if active else Color(0.66, 0.72, 0.74, 0.88))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.82, 0.86, 0.88, 0.86)
	if _difficulty_desc != null:
		_difficulty_desc.text = "%s · %s" % [str(def.get("title", def.get("name", ""))), str(def.get("subtitle", ""))]


func _input(event: InputEvent) -> void:
	if InputConfigSystem.is_listening():
		return
	if not settings_backdrop.visible:
		return
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and (int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER or int(jb.button_index) == JOY_BUTTON_RIGHT_SHOULDER):
			cycle_settings_tab(-1 if int(jb.button_index) == JOY_BUTTON_LEFT_SHOULDER else 1)
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		_on_close_settings()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if InputConfigSystem.is_listening():
		return
	if settings_backdrop.visible and event.is_action_pressed("pause"):
		_on_close_settings()


func is_settings_open() -> bool:
	return settings_backdrop != null and settings_backdrop.visible


func open_settings() -> void:
	_on_settings_pressed()


func close_settings() -> void:
	_on_close_settings()


func get_difficulty_buttons() -> Dictionary:
	return _difficulty_btns


func _on_start_pressed() -> void:
	AudioManager.play_sfx("ui_equip", 0.04)
	GameState.start_new_journey()
	var start_room: String = DataLoader.get_prologue_start_id()
	if not DataLoader.get_room(start_room).is_empty():
		SceneRouter.go_to_room(start_room, "default")
	else:
		SceneRouter.go_to_hub("default")


func _on_continue_pressed() -> void:
	AudioManager.play_sfx("ui_equip", 0.04)
	if GameState.load_game():
		SceneRouter.go_to_room(GameState.current_room_id, "default")
	else:
		GameState.start_new_journey()
		SceneRouter.go_to_hub("default")


func _on_settings_pressed() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	if settings_backdrop.visible:
		return
	master_slider.value = AudioManager.master_volume
	bgm_slider.value = AudioManager.bgm_volume
	sfx_slider.value = AudioManager.sfx_volume
	_refresh_difficulty_selector(GameState.difficulty_id)
	_settings_tab = "basic"
	_apply_settings_tab()
	settings_backdrop.visible = true
	btn_close_settings.grab_focus()


func _on_close_settings() -> void:
	if InputConfigSystem.is_listening():
		InputConfigSystem.cancel_listen()
	AudioManager.play_sfx("ui_click", 0.04)
	settings_backdrop.visible = false
	InputConfigSystem.release_focus()
	btn_settings.grab_focus()


func _on_volume_changed(_val: float) -> void:
	AudioManager.set_volumes(master_slider.value, bgm_slider.value, sfx_slider.value)
