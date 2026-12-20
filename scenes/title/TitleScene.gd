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


func _ready() -> void:
	AudioManager.play_bgm("camp")
	settings_backdrop.visible = false
	btn_continue.disabled = not GameState.has_save_file()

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

	btn_start.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if settings_backdrop.visible and event.is_action_pressed("pause"):
		_on_close_settings()


func _on_start_pressed() -> void:
	AudioManager.play_sfx("ui_equip", 0.04)
	GameState.start_new_journey()
	if not DataLoader.get_room("prologue_act1").is_empty():
		SceneRouter.go_to_room("prologue_act1", "default")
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
	settings_backdrop.visible = true
	btn_close_settings.grab_focus()


func _on_close_settings() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	settings_backdrop.visible = false
	btn_settings.grab_focus()


func _on_volume_changed(_val: float) -> void:
	AudioManager.set_volumes(master_slider.value, bgm_slider.value, sfx_slider.value)
