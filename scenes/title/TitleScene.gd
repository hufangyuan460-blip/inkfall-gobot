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
	GameState.difficulty_changed.connect(_refresh_difficulty_selector)
	_refresh_difficulty_selector(GameState.difficulty_id)
	btn_start.grab_focus()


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


func _unhandled_input(event: InputEvent) -> void:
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
	master_slider.value = AudioManager.master_volume
	bgm_slider.value = AudioManager.bgm_volume
	sfx_slider.value = AudioManager.sfx_volume
	_refresh_difficulty_selector(GameState.difficulty_id)
	settings_backdrop.visible = true
	btn_close_settings.grab_focus()


func _on_close_settings() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	settings_backdrop.visible = false
	btn_settings.grab_focus()


func _on_volume_changed(_val: float) -> void:
	AudioManager.set_volumes(master_slider.value, bgm_slider.value, sfx_slider.value)
