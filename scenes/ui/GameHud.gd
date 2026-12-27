extends CanvasLayer
class_name GameHud
## 《墨劫》V9.2 暗墨古铜紧凑五区 HUD（T-033，480×270 逻辑像素）：
## - 左上状态坞：菱形等级徽章 + 暗红血/青玉墨/琥珀耐力条 + 底边纤细经验线 + 框底淡墨地区副字；
## - 右上贴边半透明小地图 + 正下方紧凑资源小条（残卷/行囊/静音图标+数字/难度角标）；
## - 左下单个古铜方槽灯油葫芦（图标 + 左上小键帽 H/手柄 + 右下大号余量数字）；
## - 右下四个紧挨古铜方槽墨技（仅图标 + 角落极简键帽 1/Y 2/X 3/B 4/A + 冷却/墨能状态发光边）；
## - 底部居中提示条 / 序章事件微引导；Esc 紧凑暂停/音量/按键设置面板。

const HUD_VIEW_SIZE: Vector2 = Vector2(480.0, 270.0)
const STATUS_DOCK_POS: Vector2 = Vector2(4.0, 4.0)
const STATUS_DOCK_SIZE: Vector2 = Vector2(136.0, 49.0)
# 顶角使用同一倍率，保留原始绘制网格。四周边距和面板间隔不参与缩放。
const CORNER_SCALE := 0.75
const CORNER_TEXT_SCALE := 0.72
const TOP_GAP := 2.0
const RESOURCE_STRIP_SIZE: Vector2 = Vector2(104.0, 34.0)
const GOURD_SLOT_POS: Vector2 = Vector2(4.0, 236.0)
const GOURD_SLOT_SIZE: Vector2 = Vector2(30.0, 30.0)
const SKILL_SLOT_SIZE: float = 28.0
const SKILL_SLOT_GAP: float = 3.0
const SKILL_ROW_SIZE: Vector2 = Vector2(121.0, 28.0)
const SKILL_ROW_POS: Vector2 = Vector2(355.0, 238.0)
const SKILL_KEYCAPS: Array[String] = ["1/Y", "2/X", "3/B", "4/A"]
const BAR_FILL_W: float = 96.0
const HP_BAR_W: float = 98.0


## 菱形等级徽章（自绘暗墨底 + 古铜细边 + 内菱纹）
class DiamondBadge:
	extends Control
	var accent: Color = Color(0.90, 0.73, 0.44, 1.0)

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.0
		var pts: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -r), c + Vector2(r, 0.0), c + Vector2(0.0, r), c + Vector2(-r, 0.0),
		])
		draw_colored_polygon(pts, Color(0.045, 0.058, 0.070, 0.96))
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), accent, 1.2)
		var r2: float = r * 0.72
		var inner: PackedVector2Array = PackedVector2Array([
			c + Vector2(0.0, -r2), c + Vector2(r2, 0.0), c + Vector2(0.0, r2), c + Vector2(-r2, 0.0),
		])
		draw_polyline(PackedVector2Array([inner[0], inner[1], inner[2], inner[3], inner[0]]), Color(accent.r, accent.g, accent.b, 0.34), 0.7)
		draw_circle(c, 1.1, Color(accent.r, accent.g, accent.b, 0.85))


## 静音小图标（喇叭 + 声波/朱砂斜杠；纯矢量小尺寸像素风，不占文字位）
class SpeakerGlyph:
	extends Control
	var muted: bool = false

	func set_muted(v: bool) -> void:
		if muted == v:
			return
		muted = v
		queue_redraw()

	func _draw() -> void:
		var col: Color = Color(0.84, 0.80, 0.68, 0.92) if not muted else Color(0.62, 0.58, 0.52, 0.82)
		draw_rect(Rect2(1.2, 3.4, 2.2, 3.2), col)
		draw_colored_polygon(PackedVector2Array([Vector2(3.2, 3.0), Vector2(6.4, 1.2), Vector2(6.4, 8.8), Vector2(3.2, 7.0)]), col)
		if muted:
			draw_line(Vector2(1.0, 1.0), Vector2(9.0, 9.0), Color(0.94, 0.38, 0.30, 0.96), 1.3)
			draw_line(Vector2(9.0, 1.0), Vector2(1.0, 9.0), Color(0.94, 0.38, 0.30, 0.96), 1.3)
		else:
			draw_arc(Vector2(6.2, 5.0), 2.3, -0.85, 0.85, 6, col, 0.8)


var _hud_root: Control = null
var _status_dock: Panel = null
var _resource_strip: Panel = null
var _gourd_slot: Panel = null
var _skill_row: HBoxContainer = null
var _level_badge: Control = null
var _echoes: Array[ColorRect] = []
var _docks: Array[Control] = []
var _hero: Node2D
var _hp_fill: ColorRect
var _shield_fill: ColorRect
var _stamina_fill: ColorRect
var _ink_fill: ColorRect
var _xp_fill: ColorRect
var _hp_label: Label
var _level_label: Label
var _room_label: Label
var _loot_label: Label
var _mute_label: Label
var _lore_label: Label = null
var _loot_icon: TextureRect = null
var _lore_icon: TextureRect = null
var _mute_icon: SpeakerGlyph = null
var _skill_badges: Array[Control] = []
var _skill_labels: Array[Label] = []
var _skill_icons: Array[TextureRect] = []
var _skill_glows: Array[Panel] = []
var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween = null
var _difficulty_label: Label = null
var _corruption_badge: Label = null
var _gourd_label: Label = null
var _gourd_icon: TextureRect = null
var _gourd_keycap_label: Label = null
var _gourd_tooltip_text: String = ""
var _room_full_name: String = ""

var _pause_backdrop: ColorRect
var _pause_panel: PanelContainer
var _master_slider: HSlider
var _bgm_slider: HSlider
var _sfx_slider: HSlider
var _pause_diff_buttons: Dictionary = {}
var _pause_diff_desc: Label = null
var _pause_diff_hint: Label = null
var _is_hub: bool = false

# V7.3：设置页签（基础设置 | 按键设置）+ 手柄焦点导航
var _pause_vbox: VBoxContainer = null
var _pause_scroll: ScrollContainer = null
var _pause_basic_controls: Array[Control] = []
var _pause_tab_buttons: Dictionary = {}
var _keybind_panel: KeybindSettingsPanel = null
var _settings_tab: String = "basic"
# V8.1 序章事件微引导（非序章不显示）
var _prologue_guide_panel: PanelContainer = null
var _prologue_guide_label: Label = null
var _prologue_guide_tween: Tween = null
var _prologue_guide_raw: String = ""
var _prologue_guide_visible_flag: bool = false
# V8 完整存档菜单 + Boss 战禁存提示
var _save_menu: SaveMenuPanel = null
var _btn_pause_save: Button = null
var _btn_pause_quick_save: Button = null
var _pause_boss_save_hint: Label = null
# V9.1 角落紧凑水墨小地图（右上安全区，与顶行 HUD / ChestRewardPopup 互不重叠）
var _minimap: MiniMapWidget = null
var _minimap_blocker_provider: Callable = Callable()


func _ready() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()
	_build_pause_overlay()
	_docks = [_status_dock, _minimap, _resource_strip, _gourd_slot, _skill_row]
	_status_dock.draw.connect(_draw_brass)
	GameState.hp_changed.connect(_on_hp_changed)
	GameState.shield_changed.connect(_on_shield_changed)
	GameState.stamina_changed.connect(_on_stamina_changed)
	GameState.ink_intent_changed.connect(_on_ink_intent_changed)
	GameState.xp_changed.connect(_on_xp_changed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.toast_requested.connect(show_toast)
	GameState.difficulty_changed.connect(_on_difficulty_changed)
	GameState.corruption_level_changed.connect(_on_ink_corruption_changed)
	GameState.gourd_changed.connect(_on_gourd_changed)
	GameState.lore_collected.connect(_on_lore_changed)
	if not GameState.prologue_guide_requested.is_connected(_on_prologue_guide_requested):
		GameState.prologue_guide_requested.connect(_on_prologue_guide_requested)
	ActiveSkillSystem.slots_changed.connect(_on_skill_slots_changed)
	_on_hp_changed(GameState.current_hp, GameState.max_hp)
	_on_shield_changed(GameState.shield_hp, GameState.max_shield_hp)
	_on_stamina_changed(GameState.stamina, GameState.max_stamina)
	_on_ink_intent_changed(GameState.ink_intent, GameState.max_ink_intent)
	_on_xp_changed(GameState.level, GameState.xp, GameState.xp_to_next, GameState.potential_points)
	_on_inventory_changed(GameState.inventory)
	_refresh_skill_badges()
	_on_difficulty_changed(GameState.difficulty_id)
	_on_ink_corruption_changed(GameState.ink_corruption_level)
	_on_gourd_changed(GameState.gourd_charges, GameState.gourd_max_charges)
	_on_lore_changed("")
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	if not InputConfigSystem.bindings_changed.is_connected(_on_input_bindings_changed):
		InputConfigSystem.bindings_changed.connect(_on_input_bindings_changed)
	_on_input_device_changed(InputConfigSystem.last_input_device)


func _exit_tree() -> void:
	if is_pause_open():
		GameState.set_modal_pause(false)
	if GameState.hp_changed.is_connected(_on_hp_changed):
		GameState.hp_changed.disconnect(_on_hp_changed)
	if GameState.shield_changed.is_connected(_on_shield_changed):
		GameState.shield_changed.disconnect(_on_shield_changed)
	if GameState.stamina_changed.is_connected(_on_stamina_changed):
		GameState.stamina_changed.disconnect(_on_stamina_changed)
	if GameState.ink_intent_changed.is_connected(_on_ink_intent_changed):
		GameState.ink_intent_changed.disconnect(_on_ink_intent_changed)
	if GameState.xp_changed.is_connected(_on_xp_changed):
		GameState.xp_changed.disconnect(_on_xp_changed)
	if GameState.inventory_changed.is_connected(_on_inventory_changed):
		GameState.inventory_changed.disconnect(_on_inventory_changed)
	if GameState.toast_requested.is_connected(show_toast):
		GameState.toast_requested.disconnect(show_toast)
	if GameState.difficulty_changed.is_connected(_on_difficulty_changed):
		GameState.difficulty_changed.disconnect(_on_difficulty_changed)
	if GameState.corruption_level_changed.is_connected(_on_ink_corruption_changed):
		GameState.corruption_level_changed.disconnect(_on_ink_corruption_changed)
	if GameState.gourd_changed.is_connected(_on_gourd_changed):
		GameState.gourd_changed.disconnect(_on_gourd_changed)
	if GameState.lore_collected.is_connected(_on_lore_changed):
		GameState.lore_collected.disconnect(_on_lore_changed)
	if GameState.prologue_guide_requested.is_connected(_on_prologue_guide_requested):
		GameState.prologue_guide_requested.disconnect(_on_prologue_guide_requested)
	if ActiveSkillSystem.slots_changed.is_connected(_on_skill_slots_changed):
		ActiveSkillSystem.slots_changed.disconnect(_on_skill_slots_changed)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)
	if InputConfigSystem.bindings_changed.is_connected(_on_input_bindings_changed):
		InputConfigSystem.bindings_changed.disconnect(_on_input_bindings_changed)


func set_room_info(room_name: String, is_hub: bool) -> void:
	_is_hub = is_hub
	_room_full_name = room_name
	if _room_label != null:
		# V9.2 紧凑地区副字：仅显示厅/景短名（如 绝迹石阶 / 外山牌楼），禁止大号浮空字
		_room_label.tooltip_text = room_name
		_room_label.text = MiniMapWidget.compact_room_name(room_name)
	if not DataLoader.is_prologue_room(GameState.current_room_id):
		_hide_prologue_guide()


func is_pause_open() -> bool:
	return _pause_backdrop != null and _pause_backdrop.visible


func toggle_pause() -> void:
	if SceneRouter.is_transitioning:
		return
	var next_open: bool = not _pause_backdrop.visible
	if not next_open and InputConfigSystem.is_listening():
		InputConfigSystem.cancel_listen()
	_pause_backdrop.visible = next_open
	GameState.set_modal_pause(next_open)
	GameState.request_input_reset("pause" if next_open else "resume")
	AudioManager.play_sfx("ui_click", 0.04)
	if next_open:
		_master_slider.value = AudioManager.master_volume
		_bgm_slider.value = AudioManager.bgm_volume
		_sfx_slider.value = AudioManager.sfx_volume
		_refresh_pause_difficulty()
		_refresh_pause_save_state()
		if _pause_diff_hint != null:
			_pause_diff_hint.text = ""
		set_settings_tab("basic")
		_fit_pause_panel_to_viewport()
		_focus_pause_default.call_deferred()
	else:
		InputConfigSystem.release_focus()


func _focus_pause_default() -> void:
	if _pause_backdrop == null or not _pause_backdrop.visible:
		return
	if _settings_tab == "keybind" and _keybind_panel != null:
		_keybind_panel.focus_first_binding()
		return
	var first: Control = InputConfigSystem.focus_first_in(_pause_reserved_scope())
	if first == null:
		first = InputConfigSystem.focus_first_in(_pause_backdrop)
	if first != null:
		first.grab_focus()


func _pause_reserved_scope() -> Node:
	return _pause_panel


func is_keybind_tab_active() -> bool:
	return _settings_tab == "keybind"


func get_keybind_panel() -> KeybindSettingsPanel:
	return _keybind_panel


func get_settings_tab() -> String:
	return _settings_tab


func set_settings_tab(tab: String) -> void:
	if tab != "keybind":
		tab = "basic"
	if InputConfigSystem.is_listening() and tab != _settings_tab:
		InputConfigSystem.cancel_listen()
	_settings_tab = tab
	var show_basic: bool = (tab == "basic")
	for c in _pause_basic_controls:
		if c != null and is_instance_valid(c):
			c.visible = show_basic
	if _keybind_panel != null and is_instance_valid(_keybind_panel):
		_keybind_panel.visible = not show_basic
	if _pause_panel != null:
		_fit_pause_panel_to_viewport()
	_ui_style_pause_buttons()
	for tid in _pause_tab_buttons.keys():
		var btn: Button = _pause_tab_buttons[tid] as Button
		if btn == null:
			continue
		var active: bool = str(tid) == tab
		btn.add_theme_color_override("font_color", Color(0.96, 0.78, 0.42, 1.0) if active else Color(0.72, 0.76, 0.78, 0.92))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.86, 0.88, 0.90, 0.90)
	if not show_basic and _keybind_panel != null:
		_ui_style_keybind_buttons()
	if _pause_backdrop != null and _pause_backdrop.visible:
		_focus_pause_default.call_deferred()


func cycle_settings_tab(dir: int) -> void:
	if InputConfigSystem.is_listening():
		return
	AudioManager.play_sfx("ui_click", 0.04)
	set_settings_tab("keybind" if _settings_tab == "basic" else "basic")


func _on_settings_tab_pressed(tab: String) -> void:
	if InputConfigSystem.is_listening():
		return
	AudioManager.play_sfx("ui_click", 0.04)
	set_settings_tab(tab)


func _draw_brass() -> void:
	for y in [6,16,22]:
		_status_dock.draw_line(Vector2(31,y),Vector2(130,y),Color(0.70,0.53,0.31,0.44))
		_status_dock.draw_rect(Rect2(30,y,1,3),Color(0.93,0.74,0.44,0.75))
	_status_dock.draw_line(Vector2(5,32),Vector2(129,32),Color(0.64,0.49,0.29,0.42))

func _add_echo(fill: ColorRect) -> void:
	var echo := ColorRect.new()
	echo.name = str(fill.name) + "Echo"
	echo.position = fill.position
	echo.size = Vector2(0,fill.size.y)
	echo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(echo)
	_echoes.append(echo)

func _set_meter(index: int, fill: ColorRect, width: float) -> void:
	var echo := _echoes[index]
	if fill.has_meta("primed") and width < fill.size.x:
		echo.size.x = maxf(echo.size.x,fill.size.x)
		echo.set_meta("hold",0.145)
	elif width > fill.size.x:
		echo.size.x = 0
	fill.size.x = width
	fill.set_meta("primed",true)

func _tick_echoes(delta: float) -> void:
	for i in _echoes.size():
		var echo := _echoes[i]
		if echo.size.x <= 0:
			continue
		var target := _hp_fill.size.x if i == 0 else _ink_fill.size.x
		var hold := maxf(0, float(echo.get_meta("hold",0.0)) - delta)
		echo.set_meta("hold",hold)
		var low := Color("813536") if i == 0 else Color("365969")
		echo.color = low.lerp(Color("f8e4c4"),smoothstep(0.02,0.13,hold))
		if hold <= 0:
			echo.size.x = move_toward(echo.size.x,target,delta * 155)
			if echo.size.x <= target:
				echo.size.x = 0

func _protect_silhouette(delta: float) -> void:
	if not is_instance_valid(_hero):
		_hero = get_tree().get_first_node_in_group("player") as Node2D
	if _hero == null:
		return
	var feet := _hero.get_global_transform_with_canvas().origin
	var body := Rect2(feet - Vector2(20,62),Vector2(40,65))
	for dock in _docks:
		var overlap := body.intersects(dock.get_global_rect())
		dock.modulate.a = move_toward(dock.modulate.a,0.21 if overlap else 1.0,delta * (16 if overlap else 6))
	var reward_pos := Vector2(44, 230)
	if _prologue_guide_panel.visible:
		var width := _prologue_guide_panel.size.x
		var left := maxf(4.0,480.0 - width - 4.0)
		var guide := Rect2(Vector2(clampf(89, 4, left), 192),_prologue_guide_panel.size)
		if body.intersects(guide):
			guide.position.x = 4 if feet.x > 240 else left
		if body.intersects(guide):
			# Keep the guide in the lower band, between the gourd and skill slots.
			guide.position = Vector2(44, minf(236, 266 - guide.size.y))
		_prologue_guide_panel.position = guide.position
		if _toast_panel.visible and guide.intersects(Rect2(reward_pos, _toast_panel.size)):
			reward_pos = Vector2(89, 98)
	if _toast_panel.visible:
		_toast_panel.position = reward_pos

func _process(_delta: float) -> void:
	if not get_tree().paused:
		_tick_echoes(_delta)
		_protect_silhouette(_delta)
	if _mute_label != null:
		_mute_label.text = "" if InputConfigSystem.last_input_device == "gamepad" else "M"
		_mute_label.add_theme_color_override("font_color", Color(0.94, 0.42, 0.32, 0.96) if AudioManager.muted else Color(0.70, 0.68, 0.60, 0.85))
	if _mute_icon != null:
		_mute_icon.set_muted(AudioManager.muted)
	_refresh_skill_badges()
	if is_pause_open():
		_refresh_pause_save_state()


func _on_input_device_changed(_device: String) -> void:
	_refresh_device_hints()
	_refresh_skill_badges()


func _on_input_bindings_changed() -> void:
	_refresh_device_hints()
	_refresh_skill_badges()


func _refresh_device_hints() -> void:
	_refresh_gourd_display()
	if _prologue_guide_panel != null and _prologue_guide_panel.visible and not _prologue_guide_raw.is_empty():
		_prologue_guide_label.text = InputConfigSystem.glyphize(_prologue_guide_raw)


func _gourd_keycap_text() -> String:
	return "D↓" if str(InputConfigSystem.last_input_device) == "gamepad" else "H"


func _refresh_gourd_display() -> void:
	if _gourd_label != null:
		_gourd_label.text = str(GameState.gourd_charges)
		_gourd_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 1.0) if GameState.gourd_charges > 0 else Color(0.58, 0.55, 0.50, 0.78))
	if _gourd_keycap_label != null:
		_gourd_keycap_label.text = _gourd_keycap_text()
	if _gourd_icon != null:
		_gourd_icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if GameState.gourd_charges > 0 else Color(0.42, 0.44, 0.46, 0.72)
	_gourd_tooltip_text = "灯油葫芦 %d/%d · %s · %s" % [GameState.gourd_charges, GameState.gourd_max_charges, InputConfigSystem.get_action_glyph("use_gourd"), GameState.get_gourd_heal_short()]
	if _gourd_slot != null:
		_gourd_slot.tooltip_text = _gourd_tooltip_text
		_gourd_slot.set_meta("gourd_tooltip_text", _gourd_tooltip_text)


func _build_hud() -> void:
	var root: Control = Control.new()
	root.name = "HudRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_hud_root = root

	# ==================== 1. 左上状态坞（菱形等级 + 血/墨/耐 + 细经验线 + 地区副字） ====================
	_status_dock = Panel.new()
	_status_dock.name = "StatusDock"
	_status_dock.position = STATUS_DOCK_POS
	_status_dock.scale = Vector2.ONE * CORNER_SCALE
	_status_dock.size = STATUS_DOCK_SIZE
	_status_dock.custom_minimum_size = STATUS_DOCK_SIZE
	_status_dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_status_dock, "inset")
	root.add_child(_status_dock)

	_level_badge = DiamondBadge.new()
	_level_badge.name = "LevelBadge"
	_level_badge.position = Vector2(5.0, 5.0)
	_level_badge.size = Vector2(24.0, 24.0)
	_level_badge.custom_minimum_size = Vector2(24.0, 24.0)
	_level_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(_level_badge)

	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.position = Vector2(0.0, 0.0)
	_level_label.size = Vector2(24.0, 24.0)
	_level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_level_label.add_theme_font_size_override("font_size", 12)
	_level_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.82, 1.0))
	_level_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.06, 0.96))
	_level_label.add_theme_constant_override("outline_size", 1)
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_badge.add_child(_level_label)

	# 暗红气血条（内嵌紧凑数值）
	var hp_bg: ColorRect = ColorRect.new()
	hp_bg.name = "HpBack"
	hp_bg.position = Vector2(32.0, 7.0)
	hp_bg.size = Vector2(HP_BAR_W, 8.0)
	hp_bg.color = Color(0.040, 0.050, 0.062, 0.92)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(hp_bg)

	_hp_fill = ColorRect.new()
	_hp_fill.name = "HpFill"
	_hp_fill.position = Vector2(33.0, 8.0)
	_hp_fill.size = Vector2(BAR_FILL_W, 6.0)
	_hp_fill.color = Color(0.72, 0.20, 0.18, 0.97)
	_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_echo(_hp_fill)
	_status_dock.add_child(_hp_fill)

	_shield_fill = ColorRect.new()
	_shield_fill.name = "ShieldFill"
	_shield_fill.position = Vector2(33.0, 8.0)
	_shield_fill.size = Vector2(0.0, 6.0)
	_shield_fill.color = Color(0.96, 0.78, 0.36, 0.88)
	_shield_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_fill.visible = false
	_status_dock.add_child(_shield_fill)

	_hp_label = Label.new()
	_hp_label.name = "HpLabel"
	_hp_label.position = Vector2(66.0, 32.0)
	_hp_label.size = Vector2(64.0, 13.0)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.clip_text = true
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 0.98))
	_hp_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.06, 0.96))
	_hp_label.add_theme_constant_override("outline_size", 0)
	_hp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(_hp_label)

	# 青玉墨意条
	var ink_bg: ColorRect = ColorRect.new()
	ink_bg.name = "InkBack"
	ink_bg.position = Vector2(32.0, 17.0)
	ink_bg.size = Vector2(HP_BAR_W, 5.0)
	ink_bg.color = Color(0.040, 0.050, 0.062, 0.90)
	ink_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(ink_bg)

	_ink_fill = ColorRect.new()
	_ink_fill.name = "InkFill"
	_ink_fill.position = Vector2(33.0, 18.0)
	_ink_fill.size = Vector2(BAR_FILL_W * 0.5, 3.0)
	_ink_fill.color = Color(0.34, 0.74, 0.70, 0.98)
	_ink_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_echo(_ink_fill)
	_status_dock.add_child(_ink_fill)

	# 琥珀耐力条
	var stam_bg: ColorRect = ColorRect.new()
	stam_bg.name = "StaminaBack"
	stam_bg.position = Vector2(32.0, 23.0)
	stam_bg.size = Vector2(HP_BAR_W, 5.0)
	stam_bg.color = Color(0.040, 0.050, 0.062, 0.90)
	stam_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(stam_bg)

	_stamina_fill = ColorRect.new()
	_stamina_fill.name = "StaminaFill"
	_stamina_fill.position = Vector2(33.0, 24.0)
	_stamina_fill.size = Vector2(BAR_FILL_W, 3.0)
	_stamina_fill.color = Color(0.92, 0.72, 0.36, 0.98)
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(_stamina_fill)

	# 最底边纤细经验线
	var xp_bg: ColorRect = ColorRect.new()
	xp_bg.name = "XpBack"
	xp_bg.position = Vector2(32, 29)
	xp_bg.size = Vector2(HP_BAR_W, 1.6)
	xp_bg.color = Color(0.040, 0.050, 0.062, 0.82)
	xp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(xp_bg)

	_xp_fill = ColorRect.new()
	_xp_fill.name = "XpFill"
	_xp_fill.position = Vector2(32, 29)
	_xp_fill.size = Vector2(0.0, 1.0)
	_xp_fill.color = Color(0.95, 0.78, 0.38, 0.98)
	_xp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(_xp_fill)

	# 地区名淡墨副字贴框底左下（禁止大号浮空字）
	_room_label = Label.new()
	_room_label.name = "RoomSubLabel"
	_room_label.position = Vector2(5.0, 32.0)
	_room_label.size = Vector2(60.0, 13.0)
	_room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_room_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_room_label.clip_text = true
	_room_label.add_theme_font_size_override("font_size", 7)
	# The legacy compact theme has a seven-point subtitle. Use a native
	# bitmap strike here, and measure its rendered bounds independently.
	_room_label.label_settings = LabelSettings.new()
	_room_label.label_settings.font = _status_dock.get_theme_default_font()
	_room_label.label_settings.font_size = 12
	_room_label.label_settings.font_color = Color("e1c997")
	_room_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_dock.add_child(_room_label)

	# 劫墨蚀度紧凑角标（位于左上状态坞正下方，12px 像素中文，0 档隐藏，与五区零重叠）
	_corruption_badge = Label.new()
	_corruption_badge.name = "CorruptionBadge"
	_corruption_badge.position = STATUS_DOCK_POS + Vector2.DOWN * (STATUS_DOCK_SIZE.y * CORNER_SCALE + TOP_GAP)
	_corruption_badge.scale = Vector2.ONE * CORNER_SCALE * CORNER_TEXT_SCALE
	_corruption_badge.size = Vector2(54.0, 14.0)
	_corruption_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_corruption_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_corruption_badge.add_theme_font_size_override("font_size", 12)
	_corruption_badge.add_theme_color_override("font_color", Color(0.92, 0.42, 0.30, 1.0))
	_corruption_badge.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.06, 0.96))
	_corruption_badge.add_theme_constant_override("outline_size", 1)
	_corruption_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_corruption_badge.visible = false
	root.add_child(_corruption_badge)

	# ==================== 2. 右上贴边小地图 + 正下方紧凑资源小条 ====================
	_minimap = MiniMapWidget.new()
	_minimap.name = "MiniMapWidget"
	_minimap.scale = Vector2.ONE * CORNER_SCALE
	_minimap.position = Vector2(HUD_VIEW_SIZE.x - STATUS_DOCK_POS.x - MiniMapWidget.PANEL_SIZE.x * CORNER_SCALE, STATUS_DOCK_POS.y)
	_minimap.set_blocked_checker(_minimap_blocker_provider)
	root.add_child(_minimap)

	_resource_strip = Panel.new()
	_resource_strip.name = "ResourceStrip"
	_resource_strip.scale = _minimap.scale
	_resource_strip.position = _minimap.position + Vector2.DOWN * (MiniMapWidget.PANEL_SIZE.y * CORNER_SCALE + TOP_GAP)
	_resource_strip.size = RESOURCE_STRIP_SIZE
	_resource_strip.custom_minimum_size = RESOURCE_STRIP_SIZE
	_resource_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_resource_strip, "inset")
	root.add_child(_resource_strip)

	_lore_icon = TextureRect.new()
	_lore_icon.name = "LoreIcon"
	_lore_icon.position = Vector2(2, 4)
	_lore_icon.size = Vector2(10.0, 10.0)
	_lore_icon.texture = IconLibrary.get_scroll_icon()
	_lore_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lore_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lore_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_lore_icon.modulate = Color(1.0, 0.96, 0.86, 0.96)
	_lore_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_lore_icon)

	_lore_label = Label.new()
	_lore_label.name = "LoreCount"
	_lore_label.position = Vector2(16, 3)
	_lore_label.size = Vector2(33, 13)
	_lore_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lore_label.clip_text = false
	_lore_label.add_theme_font_size_override("font_size", 12)
	_lore_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.66, 0.96))
	_lore_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_lore_label)

	var sep1: ColorRect = ColorRect.new()
	sep1.position = Vector2(50, 5)
	sep1.size = Vector2(1.0, 8.0)
	sep1.color = Color(0.62, 0.50, 0.30, 0.40)
	sep1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(sep1)

	_loot_icon = TextureRect.new()
	_loot_icon.name = "LootIcon"
	_loot_icon.position = Vector2(53, 4)
	_loot_icon.size = Vector2(10.0, 10.0)
	_loot_icon.texture = IconLibrary.get_gear_icon("icon_waist_tag")
	_loot_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_loot_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_loot_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_loot_icon.modulate = Color(0.98, 0.92, 0.80, 0.96)
	_loot_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_loot_icon)

	_loot_label = Label.new()
	_loot_label.name = "LootCount"
	_loot_label.position = Vector2(65, 3)
	_loot_label.size = Vector2(36, 13)
	_loot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loot_label.clip_text = false
	_loot_label.add_theme_font_size_override("font_size", 12)
	_loot_label.add_theme_color_override("font_color", Color(0.88, 0.86, 0.78, 0.95))
	_loot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_loot_label)

	var sep2: ColorRect = ColorRect.new()
	sep2.position = Vector2(50, 20)
	sep2.size = Vector2(1.0, 8.0)
	sep2.color = Color(0.62, 0.50, 0.30, 0.40)
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(sep2)

	_mute_icon = SpeakerGlyph.new()
	_mute_icon.name = "MuteIcon"
	_mute_icon.position = Vector2(5, 19)
	_mute_icon.size = Vector2(10.0, 10.0)
	_mute_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_mute_icon)

	_mute_label = Label.new()
	_mute_label.name = "MuteCount"
	_mute_label.position = Vector2(22, 18)
	_mute_label.size = Vector2(16, 13)
	_mute_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mute_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_mute_label.text = "" if InputConfigSystem.last_input_device == "gamepad" else "M"
	_mute_label.add_theme_font_size_override("font_size", 12)
	_mute_label.add_theme_color_override("font_color", Color(0.70, 0.68, 0.60, 0.85))
	_mute_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_resource_strip.add_child(_mute_label)

	_difficulty_label = Label.new()
	_difficulty_label.name = "DifficultyBadge"
	_difficulty_label.position = Vector2(51, 18)
	_difficulty_label.size = Vector2(48, 13)
	_difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_difficulty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_difficulty_label.clip_text = true
	_difficulty_label.add_theme_font_size_override("font_size", 12)
	_resource_strip.add_child(_difficulty_label)

	# ==================== 3. 左下单个紧凑古铜方槽：灯油葫芦（图标 + 左上小键帽 + 右下大号余量） ====================
	_gourd_slot = Panel.new()
	_gourd_slot.name = "GourdBadge"
	_gourd_slot.position = GOURD_SLOT_POS
	_gourd_slot.size = GOURD_SLOT_SIZE
	_gourd_slot.custom_minimum_size = GOURD_SLOT_SIZE
	_gourd_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_gourd_slot, "inset")
	_gourd_slot.set_meta("hud_compact_slot", true)
	root.add_child(_gourd_slot)

	_gourd_icon = TextureRect.new()
	_gourd_icon.name = "GourdIcon"
	_gourd_icon.position = Vector2(5.0, 5.0)
	_gourd_icon.size = Vector2(20.0, 20.0)
	_gourd_icon.texture = IconLibrary.get_gourd_icon()
	_gourd_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gourd_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_gourd_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_gourd_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gourd_slot.add_child(_gourd_icon)

	_gourd_keycap_label = Label.new()
	_gourd_keycap_label.name = "GourdKeycap"
	_gourd_keycap_label.position = Vector2(1.0, 1.0)
	_gourd_keycap_label.size = Vector2(19, 14)
	_gourd_keycap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gourd_keycap_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gourd_keycap_label.clip_text = false
	_gourd_keycap_label.add_theme_font_size_override("font_size", 12)
	_gourd_keycap_label.add_theme_color_override("font_color", Color(0.96, 0.84, 0.56, 0.98))
	var ksb: StyleBoxFlat = StyleBoxFlat.new()
	ksb.bg_color = Color(0.030, 0.040, 0.050, 0.86)
	ksb.border_color = Color(0.72, 0.56, 0.34, 0.72)
	ksb.set_border_width_all(1)
	ksb.set_corner_radius_all(1)
	ksb.content_margin_left = 0.5
	ksb.content_margin_right = 0.5
	ksb.content_margin_top = 0.0
	ksb.content_margin_bottom = 0.0
	_gourd_keycap_label.add_theme_stylebox_override("normal", ksb)
	_gourd_keycap_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gourd_slot.add_child(_gourd_keycap_label)

	_gourd_label = Label.new()
	_gourd_label.name = "GourdCount"
	_gourd_label.position = Vector2(9.0, 12.0)
	_gourd_label.size = Vector2(20.0, 17.0)
	_gourd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_gourd_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_gourd_label.clip_text = false
	_gourd_label.add_theme_font_size_override("font_size", 12)
	_gourd_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 1.0))
	_gourd_label.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.05, 0.98))
	_gourd_label.add_theme_constant_override("outline_size", 2)
	_gourd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gourd_slot.add_child(_gourd_label)

	# ==================== 4. 右下四个紧挨古铜方槽墨技（仅图标 + 极简角标 + 状态发光边） ====================
	_skill_row = HBoxContainer.new()
	_skill_row.name = "SkillSlotRow"
	_skill_row.position = SKILL_ROW_POS
	_skill_row.size = SKILL_ROW_SIZE
	_skill_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	_skill_row.add_theme_constant_override("separation", int(SKILL_SLOT_GAP))
	_skill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_skill_row)

	_skill_badges.clear()
	_skill_labels.clear()
	_skill_icons.clear()
	_skill_glows.clear()
	for i in range(4):
		var badge: Panel = Panel.new()
		badge.name = "SkillSlot_%d" % (i + 1)
		badge.custom_minimum_size = Vector2(SKILL_SLOT_SIZE, SKILL_SLOT_SIZE)
		badge.size = Vector2(SKILL_SLOT_SIZE, SKILL_SLOT_SIZE)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiThemeFactory.apply_panel(badge, "inset")
		badge.set_meta("skill_slot_index", i)
		badge.set_meta("hud_compact_slot", true)
		_skill_row.add_child(badge)

		var glow: Panel = Panel.new()
		glow.name = "SlotGlow"
		glow.position = Vector2.ZERO
		glow.size = Vector2(SKILL_SLOT_SIZE, SKILL_SLOT_SIZE)
		glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		glow.add_theme_stylebox_override("panel", _make_slot_glow_style("empty"))
		badge.add_child(glow)

		var icon: TextureRect = TextureRect.new()
		icon.name = "SkillIcon"
		icon.position = Vector2(4.0, 2.0)
		icon.size = Vector2(20.0, 20.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(icon)

		var slbl: Label = Label.new()
		slbl.name = "SkillKeycap"
		slbl.position = Vector2(0, 13)
		slbl.size = Vector2(SKILL_SLOT_SIZE - 2, 13)
		slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		slbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		slbl.clip_text = true
		slbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slbl.add_theme_font_size_override("font_size", 5)
		slbl.add_theme_color_override("font_outline_color", Color(0.025, 0.032, 0.040, 0.98))
		slbl.label_settings = LabelSettings.new()
		slbl.label_settings.font = badge.get_theme_default_font()
		slbl.label_settings.font_size = 12
		slbl.label_settings.outline_size = 2
		slbl.label_settings.outline_color = Color("0d1016")
		badge.add_child(slbl)
		_skill_badges.append(badge)
		_skill_labels.append(slbl)
		_skill_icons.append(icon)
		_skill_glows.append(glow)

	# 底部居中淡入淡出提示条
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastPanel"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.position = Vector2(44, 230)
	_toast_panel.custom_minimum_size = Vector2(302, 18)
	UiThemeFactory.apply_panel(_toast_panel, "hint")
	_toast_label = Label.new()
	_toast_label.custom_minimum_size.x = 282
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", Color(0.95, 0.91, 0.82, 1.0))
	_toast_panel.add_child(_toast_label)
	root.add_child(_toast_panel)

	# V8.1 序章事件微引导（仅 pro_01..pro_04 显示，非阻塞可淡出；不遮挡 HUD/技能栏）
	_prologue_guide_panel = PanelContainer.new()
	_prologue_guide_panel.name = "PrologueGuide"
	_prologue_guide_panel.visible = false
	_prologue_guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prologue_guide_panel.position = Vector2(89, 192)
	_prologue_guide_panel.custom_minimum_size = Vector2(302, 17)
	UiThemeFactory.apply_panel(_prologue_guide_panel, "hint")
	_prologue_guide_label = Label.new()
	_prologue_guide_label.name = "PrologueGuideLabel"
	_prologue_guide_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prologue_guide_label.custom_minimum_size.x = 282
	_prologue_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prologue_guide_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prologue_guide_label.add_theme_font_size_override("font_size", 12)
	_prologue_guide_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.66, 1.0))
	_prologue_guide_panel.add_child(_prologue_guide_label)
	root.add_child(_prologue_guide_panel)


	# 以原字形绘制，按对齐边缘缩小，保留中文笔画及原控件的布局范围。
	for item: Label in [_level_label, _hp_label, _room_label, _lore_label, _loot_label, _mute_label, _difficulty_label]:
		_compact_readout(item, CORNER_TEXT_SCALE)
	for item: Label in [_gourd_label, _gourd_keycap_label]:
		_compact_readout(item, 0.80)
	for key_label in _skill_labels:
		_compact_readout(key_label, 0.72)


func _compact_readout(item: Label, ratio: float) -> void:
	var anchor := 0.5 if item.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 0.0
	if item.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT:
		anchor = 1.0
	item.pivot_offset = item.size * Vector2(anchor, 0.5)
	item.scale = Vector2.ONE * ratio


func _make_slot_glow_style(state: String) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb.set_corner_radius_all(2)
	sb.set_border_width_all(1)
	match state:
		"ready":
			sb.border_color = Color(1.0, 0.82, 0.46, 0.96)
			sb.shadow_color = Color(1.0, 0.74, 0.36, 0.34)
			sb.shadow_size = 2
		"cooldown":
			sb.border_color = Color(0.42, 0.52, 0.58, 0.82)
		"no_ink":
			sb.border_color = Color(0.78, 0.32, 0.24, 0.86)
			sb.shadow_color = Color(0.78, 0.28, 0.20, 0.26)
			sb.shadow_size = 1
		_:
			sb.border_color = Color(0.30, 0.33, 0.36, 0.55)
	return sb


func _set_skill_slot_state(index: int, state: String) -> void:
	if index < 0 or index >= _skill_glows.size():
		return
	var glow: Panel = _skill_glows[index]
	if glow != null and is_instance_valid(glow):
		glow.add_theme_stylebox_override("panel", _make_slot_glow_style(state))
	if index < _skill_badges.size():
		var badge: Control = _skill_badges[index]
		if badge != null and is_instance_valid(badge):
			badge.set_meta("slot_state", state)


func set_minimap_blocker(provider: Callable) -> void:
	_minimap_blocker_provider = provider
	if _minimap != null:
		_minimap.set_blocked_checker(provider)


func get_minimap() -> MiniMapWidget:
	return _minimap


func get_corruption_badge() -> Label:
	return _corruption_badge


func _on_ink_corruption_changed(level: int) -> void:
	if _corruption_badge == null:
		return
	var tier: Dictionary = DataLoader.get_corruption_tier(level)
	var badge_txt: String = str(tier.get("hud_badge", ""))
	_corruption_badge.text = badge_txt
	_corruption_badge.visible = level > 0 and not badge_txt.is_empty()
	var col: Color = Color.from_string(str(tier.get("color_hex", "#d86b3c")), Color(0.85, 0.42, 0.24, 1.0))
	_corruption_badge.add_theme_color_override("font_color", col)


func _build_pause_overlay() -> void:
	_pause_backdrop = ColorRect.new()
	_pause_backdrop.name = "PauseBackdrop"
	_pause_backdrop.visible = false
	_pause_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.color = Color(0.03, 0.04, 0.05, 0.68)
	add_child(_pause_backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_backdrop.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.name = "PausePanel"
	_pause_panel.custom_minimum_size = Vector2(216, 252)
	_pause_panel.clip_contents = true
	UiThemeFactory.apply_panel(_pause_panel, "panel")
	center.add_child(_pause_panel)

	# V8.1 自适应视口高度滚动容器：最低端按钮始终可滚动到达/完整可见
	_pause_scroll = ScrollContainer.new()
	_pause_scroll.name = "PauseScroll"
	_pause_scroll.custom_minimum_size = Vector2(0.0, 232.0)
	_pause_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_scroll.focus_mode = Control.FOCUS_NONE
	UiThemeFactory.apply_scroll(_pause_scroll)
	_pause_panel.add_child(_pause_scroll)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "PauseVBox"
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	_pause_scroll.add_child(vbox)
	_pause_vbox = vbox
	_pause_basic_controls.clear()

	var title: Label = Label.new()
	title.text = "暂 停 · 设 置"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 12)
	vbox.add_child(title)

	# V7.3 设置页签：基础设置 | 按键设置（LB/RB 切页签）
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.name = "PauseSettingsTabs"
	tab_row.add_theme_constant_override("separation", 4)
	vbox.add_child(tab_row)
	_pause_tab_buttons.clear()
	for pair in [["basic", "基础设置"], ["keybind", "按键设置"]]:
		var tid: String = str(pair[0])
		var tbtn: Button = Button.new()
		tbtn.name = "PauseTab_%s" % tid
		tbtn.text = str(pair[1])
		tbtn.custom_minimum_size = Vector2(0.0, 16.0)
		tbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tbtn.add_theme_font_size_override("font_size", 12)
		tbtn.focus_mode = Control.FOCUS_ALL
		var captured_tid: String = tid
		tbtn.pressed.connect(func() -> void: _on_settings_tab_pressed(captured_tid))
		tab_row.add_child(tbtn)
		_pause_tab_buttons[tid] = tbtn

	# 难度四档收进设置面板（战斗中尝试切换会被 GameState 拒绝并提示）
	var diff_box: PanelContainer = PanelContainer.new()
	diff_box.name = "PauseDifficultySection"
	UiThemeFactory.apply_panel(diff_box, "inset")
	vbox.add_child(diff_box)
	_pause_basic_controls.append(diff_box)
	var dvc: VBoxContainer = VBoxContainer.new()
	dvc.add_theme_constant_override("separation", 2)
	diff_box.add_child(dvc)
	var dlbl: Label = Label.new()
	dlbl.text = "难度（四档 · 战斗中锁定）"
	dlbl.add_theme_font_size_override("font_size", 12)
	dlbl.add_theme_color_override("font_color", Color(0.84, 0.63, 0.30, 1.0))
	dvc.add_child(dlbl)
	var drow: HBoxContainer = HBoxContainer.new()
	drow.name = "PauseDifficultyRow"
	drow.add_theme_constant_override("separation", 3)
	dvc.add_child(drow)
	_pause_diff_buttons.clear()
	for def in DataLoader.get_difficulty_defs():
		var did: String = str(def.get("id", ""))
		var dbtn: Button = Button.new()
		dbtn.name = "PauseDiff_%s" % did
		dbtn.text = str(def.get("name", did))
		dbtn.custom_minimum_size = Vector2(46.0, 17.0)
		dbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dbtn.add_theme_font_size_override("font_size", 12)
		dbtn.focus_mode = Control.FOCUS_ALL
		dbtn.tooltip_text = str(def.get("subtitle", ""))
		dbtn.pressed.connect(func() -> void:
			_on_pause_difficulty_pressed(did)
		)
		drow.add_child(dbtn)
		_pause_diff_buttons[did] = dbtn
	_pause_diff_desc = Label.new()
	_pause_diff_desc.name = "PauseDifficultyDesc"
	_pause_diff_desc.add_theme_font_size_override("font_size", 12)
	_pause_diff_desc.add_theme_color_override("font_color", Color(0.78, 0.84, 0.84, 0.92))
	_pause_diff_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_diff_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dvc.add_child(_pause_diff_desc)
	_pause_diff_hint = Label.new()
	_pause_diff_hint.name = "PauseDifficultyHint"
	_pause_diff_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_diff_hint.add_theme_font_size_override("font_size", 12)
	_pause_diff_hint.add_theme_color_override("font_color", Color(0.92, 0.42, 0.30, 0.96))
	_pause_diff_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_diff_hint.text = ""
	dvc.add_child(_pause_diff_hint)

	_master_slider = _add_slider_row(vbox, "总音量", AudioManager.master_volume)
	_bgm_slider = _add_slider_row(vbox, "音 乐", AudioManager.bgm_volume)
	_sfx_slider = _add_slider_row(vbox, "音 效", AudioManager.sfx_volume)
	for sl in [_master_slider, _bgm_slider, _sfx_slider]:
		if sl != null and sl.get_parent() is Control:
			var row_c: Control = sl.get_parent() as Control
			if not _pause_basic_controls.has(row_c):
				_pause_basic_controls.append(row_c)

	_pause_boss_save_hint = Label.new()
	_pause_boss_save_hint.name = "PauseBossSaveHint"
	_pause_boss_save_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_boss_save_hint.add_theme_font_size_override("font_size", 12)
	_pause_boss_save_hint.add_theme_color_override("font_color", Color(0.92, 0.42, 0.30, 0.98))
	_pause_boss_save_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_boss_save_hint.visible = false
	vbox.add_child(_pause_boss_save_hint)
	_pause_basic_controls.append(_pause_boss_save_hint)

	var save_row := HBoxContainer.new()
	var travel_row := HBoxContainer.new()
	_pause_basic_controls.append(save_row)
	_pause_basic_controls.append(travel_row)
	vbox.add_child(save_row)
	_btn_pause_save = Button.new()
	_btn_pause_save.add_theme_font_size_override("font_size", 12)
	_btn_pause_save.name = "BtnSaveMenu"
	_btn_pause_save.text = "存档 / 读档"
	_btn_pause_save.focus_mode = Control.FOCUS_ALL
	_btn_pause_save.pressed.connect(_on_pause_save_menu_pressed)
	_btn_pause_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_btn_pause_save)

	_btn_pause_quick_save = Button.new()
	_btn_pause_quick_save.add_theme_font_size_override("font_size", 12)
	_btn_pause_quick_save.name = "BtnQuickSave"
	_btn_pause_quick_save.text = "落灯存档（当前槽位）"
	_btn_pause_quick_save.focus_mode = Control.FOCUS_ALL
	_btn_pause_quick_save.pressed.connect(_on_pause_quick_save_pressed)
	_btn_pause_quick_save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_row.add_child(_btn_pause_quick_save)

	vbox.add_child(travel_row)
	var btn_resume: Button = Button.new()
	btn_resume.add_theme_font_size_override("font_size", 12)
	btn_resume.name = "BtnResume"
	btn_resume.text = "继续修行"
	btn_resume.focus_mode = Control.FOCUS_ALL
	btn_resume.pressed.connect(toggle_pause)
	btn_resume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	travel_row.add_child(btn_resume)

	var btn_hub: Button = Button.new()
	btn_hub.add_theme_font_size_override("font_size", 12)
	btn_hub.text = "归返栖云观"
	btn_hub.focus_mode = Control.FOCUS_ALL
	btn_hub.pressed.connect(func() -> void:
		if is_pause_open():
			toggle_pause()
		if not _is_hub:
			SceneRouter.go_to_hub("default")
	)
	btn_hub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	travel_row.add_child(btn_hub)

	var btn_title: Button = Button.new()
	btn_title.add_theme_font_size_override("font_size", 12)
	btn_title.text = "返回标题"
	btn_title.focus_mode = Control.FOCUS_ALL
	btn_title.pressed.connect(func() -> void:
		if is_pause_open():
			toggle_pause()
		SceneRouter.go_to_title()
	)
	btn_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	travel_row.add_child(btn_title)

	# 按键设置页签（与标题页设置共用同一组件）
	_keybind_panel = KeybindSettingsPanel.new()
	_keybind_panel.name = "PauseKeybindPanel"
	_keybind_panel.visible = false
	_keybind_panel.closed_requested.connect(func() -> void: set_settings_tab("basic"))
	vbox.add_child(_keybind_panel)

	_refresh_pause_difficulty()
	set_settings_tab_silent("basic")
	_fit_pause_panel_to_viewport()
	_ui_style_pause_buttons()


func _fit_pause_panel_to_viewport() -> void:
	if _pause_panel == null:
		return
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = Vector2(480.0, 270.0)
	if vp != null:
		vp_size = vp.get_visible_rect().size
	var show_basic: bool = (_settings_tab != "keybind")
	var max_h: float = maxf(120.0, vp_size.y - 12.0)
	var max_w: float = maxf(200.0, vp_size.x - 16.0)
	var want_w: float = 346.0 if show_basic else 460.0
	var want_h: float = 230.0 if show_basic else 248.0
	var w: float = minf(want_w, max_w)
	var h: float = minf(want_h, max_h)
	_pause_panel.custom_minimum_size = Vector2(w, h)
	if _pause_scroll != null:
		_pause_scroll.custom_minimum_size = Vector2(0.0, maxf(60.0, h - 24.0))
		_pause_scroll.size = Vector2(maxf(40.0, w - 16.0), maxf(60.0, h - 12.0))


func _ui_style_pause_buttons() -> void:
	if _pause_vbox != null:
		UiThemeFactory.apply_buttons_recursive(_pause_vbox, "normal")
	for tid in _pause_tab_buttons.keys():
		var tbtn: Button = _pause_tab_buttons[tid] as Button
		if tbtn != null:
			UiThemeFactory.apply_button(tbtn, "tab")


func _ui_style_keybind_buttons() -> void:
	if _keybind_panel != null:
		UiThemeFactory.apply_buttons_recursive(_keybind_panel, "tab")


func get_pause_scroll() -> ScrollContainer:
	return _pause_scroll


func get_pause_panel() -> PanelContainer:
	return _pause_panel


func get_pause_bottom_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for n in [_btn_pause_quick_save, _btn_pause_save]:
		if n is Button:
			out.append(n as Button)
	if _pause_vbox != null:
		for c in _pause_vbox.find_children("*", "Button", true, false):
			if c.name != "BtnResume" and c.text not in ["归返栖云观", "返回标题"]:
				continue
			if c is Button and not out.has(c as Button):
				out.append(c as Button)
	return out


func set_settings_tab_silent(tab: String) -> void:
	_settings_tab = "basic" if tab != "keybind" else "keybind"
	var show_basic: bool = (_settings_tab == "basic")
	for c in _pause_basic_controls:
		if c != null and is_instance_valid(c):
			c.visible = show_basic
	if _keybind_panel != null and is_instance_valid(_keybind_panel):
		_keybind_panel.visible = not show_basic
	_fit_pause_panel_to_viewport()


func set_save_menu(menu: SaveMenuPanel) -> void:
	_save_menu = menu


func _on_pause_save_menu_pressed() -> void:
	AudioManager.play_sfx("ui_click", 0.04)
	if _save_menu == null:
		return
	if is_pause_open():
		toggle_pause()
	_save_menu.open_menu("pause", GameState.active_save_slot)


func _on_pause_quick_save_pressed() -> void:
	if not bool(GameState.can_save_now().get("ok", false)):
		_refresh_pause_save_state()
		return
	var ok: bool = GameState.save_to_slot(GameState.active_save_slot)
	if ok:
		AudioManager.play_sfx("ui_equip", 0.05)
		GameState.toast_requested.emit("落灯存盘成功 · 存档 %d" % GameState.active_save_slot)
	else:
		AudioManager.play_sfx("ui_click", 0.04)
		var reason: String = GameState.last_save_blocked_reason if not GameState.last_save_blocked_reason.is_empty() else "存档失败"
		GameState.toast_requested.emit(reason)
	_refresh_pause_save_state()


func _refresh_pause_save_state() -> void:
	var check: Dictionary = GameState.can_save_now()
	var blocked: bool = not bool(check.get("ok", true))
	var reason: String = str(check.get("reason", ""))
	if _btn_pause_quick_save != null:
		_btn_pause_quick_save.disabled = blocked
		_btn_pause_quick_save.add_theme_color_override("font_color", Color(0.52, 0.58, 0.60, 0.62) if blocked else Color(0.92, 0.89, 0.83, 1.0))
	if _pause_boss_save_hint != null:
		_pause_boss_save_hint.visible = blocked
		_pause_boss_save_hint.text = reason if blocked else ""
	if _btn_pause_save != null:
		var combat_block: bool = blocked and reason == GameState.SAVE_BLOCKED_COMBAT_REASON
		_btn_pause_save.text = ("存档 / 读档（战中禁存）" if GameState.is_boss_fight_active() else ("存档 / 读档（激战中禁存）" if combat_block else "存档 / 读档"))


func _on_pause_difficulty_pressed(difficulty_id: String) -> void:
	var ok: bool = GameState.set_difficulty(difficulty_id, "pause")
	if ok:
		AudioManager.play_sfx("ui_equip", 0.04)
		if _pause_diff_hint != null:
			_pause_diff_hint.add_theme_color_override("font_color", Color(0.62, 0.84, 0.72, 0.96))
			_pause_diff_hint.text = "已切换难度：%s" % str(GameState.get_difficulty_def().get("name", difficulty_id))
	else:
		AudioManager.play_sfx("ui_click", 0.04)
		if _pause_diff_hint != null:
			_pause_diff_hint.add_theme_color_override("font_color", Color(0.92, 0.42, 0.30, 0.96))
			_pause_diff_hint.text = "战斗中不可切换难度"
	_refresh_pause_difficulty()


func _refresh_pause_difficulty() -> void:
	if _pause_diff_desc != null:
		var def: Dictionary = GameState.get_difficulty_def()
		var crimson: String = str(def.get("crimson_title", ""))
		_pause_diff_desc.text = "%s · %s%s" % [
			str(def.get("title", def.get("name", ""))),
			str(def.get("subtitle", "")),
			(" · 「%s」" % crimson) if not crimson.is_empty() else "",
		]
	for did in _pause_diff_buttons.keys():
		var btn: Button = _pause_diff_buttons[did] as Button
		var active: bool = str(did) == GameState.difficulty_id
		var d: Dictionary = DataLoader.get_difficulty(str(did))
		btn.add_theme_color_override("font_color", Color.from_string(str(d.get("title_color", "#e6d7b8")), Color(0.9, 0.9, 0.9)) if active else Color(0.66, 0.72, 0.74, 0.88))
		btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if active else Color(0.82, 0.86, 0.88, 0.86)


func _add_slider_row(parent: VBoxContainer, label_text: String, initial_val: float) -> HSlider:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(36, 0)
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)

	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial_val
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.focus_mode = Control.FOCUS_ALL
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
	_set_meter(0, _hp_fill, roundf(BAR_FILL_W * ratio))
	var shield_txt: String = ("+%d" % GameState.shield_hp) if GameState.shield_hp > 0 else ""
	_hp_label.text = "%d/%d%s" % [cur, mx, shield_txt]


func _on_shield_changed(cur_shield: int, mx_shield: int) -> void:
	if _shield_fill == null:
		return
	if cur_shield <= 0:
		_shield_fill.visible = false
		_shield_fill.size.x = 0.0
	else:
		_shield_fill.visible = true
		var ratio: float = clampf(float(cur_shield) / float(maxi(1, mx_shield)), 0.0, 1.0)
		_shield_fill.size.x = round(BAR_FILL_W * ratio)
	_on_hp_changed(GameState.current_hp, GameState.max_hp)


func _on_stamina_changed(cur: float, mx: float) -> void:
	if _stamina_fill == null:
		return
	var ratio: float = clampf(cur / maxf(1.0, mx), 0.0, 1.0)
	_stamina_fill.size.x = round(BAR_FILL_W * ratio)


func _on_ink_intent_changed(cur: float, mx: float) -> void:
	if _ink_fill == null:
		return
	var ratio: float = clampf(cur / maxf(1.0, mx), 0.0, 1.0)
	_set_meter(1, _ink_fill, roundf(BAR_FILL_W * ratio))


func _on_xp_changed(lv: int, cur_xp: int, next_xp: int, pts: int) -> void:
	if _level_label == null:
		return
	# V9.2 菱形徽章内仅显示等级数字（经验/潜能写入 tooltip，不铺长字）
	_level_label.text = str(lv)
	if _level_badge != null:
		_level_badge.tooltip_text = "Lv.%d · 经验 %d/%d · 潜能 +%d" % [lv, cur_xp, next_xp, pts]
	if _xp_fill != null:
		var ratio: float = clampf(float(cur_xp) / float(maxi(1, next_xp)), 0.0, 1.0)
		_xp_fill.size.x = round((BAR_FILL_W + 1.0) * ratio)


func _on_skill_slots_changed(_slots: Array) -> void:
	_refresh_skill_badges()


func _refresh_skill_badges() -> void:
	if _skill_badges.size() < 4:
		return
	# V9.2 紧凑方槽：仅技能图标 + 角落极简键帽 1/Y 2/X 3/B 4/A；冷却中角标改显示剩余秒数；状态由发光边区分
	for i in range(4):
		var keycap: String = SKILL_KEYCAPS[i]
		var sid: String = ActiveSkillSystem.get_slot_skill(i)
		if sid.is_empty():
			_skill_badges[i].visible = true
			_skill_labels[i].text = keycap
			_skill_labels[i].label_settings.font_color = Color(0.64, 0.70, 0.74, 0.92)
			_skill_icons[i].visible = false
			_set_skill_slot_state(i, "empty")
			continue
		_skill_badges[i].visible = true
		var sk: Dictionary = DataLoader.get_active_skill(sid)
		var rem: float = ActiveSkillSystem.get_remaining_cooldown(sid)
		var ink_cost: float = float(sk.get("ink_cost", 0.0))
		var icon_tex: Texture2D = IconLibrary.get_skill_icon(sid)
		if icon_tex != null:
			_skill_icons[i].texture = icon_tex
			_skill_icons[i].visible = true
		else:
			_skill_icons[i].visible = false
		var no_ink: bool = ink_cost > 0.0 and GameState.ink_intent < ink_cost
		if rem > 0.0:
			_skill_labels[i].text = "%.1fs" % rem
			_skill_labels[i].label_settings.font_color = Color(0.62, 0.72, 0.78, 0.92)
			_skill_icons[i].modulate = Color(0.34, 0.38, 0.42, 0.80)
			_set_skill_slot_state(i, "cooldown")
		elif no_ink:
			_skill_labels[i].text = keycap
			_skill_labels[i].label_settings.font_color = Color(0.72, 0.50, 0.44, 0.86)
			_skill_icons[i].modulate = Color(0.42, 0.46, 0.50, 0.78)
			_set_skill_slot_state(i, "no_ink")
		else:
			_skill_labels[i].text = keycap
			var col: Color = Color.from_string(str(sk.get("accent_hex", "#eae4d6")), Color(0.92, 0.89, 0.83))
			_skill_labels[i].label_settings.font_color = col
			_skill_icons[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
			_set_skill_slot_state(i, "ready")


func _on_difficulty_changed(_difficulty_id: String) -> void:
	if _difficulty_label == null:
		return
	var def: Dictionary = GameState.get_difficulty_def()
	var col: Color = Color.from_string(str(def.get("title_color", "#e6d7b8")), Color(0.90, 0.84, 0.72, 1.0))
	var badge: String = str(def.get("badge", def.get("name", "寻常")))
	# 极简角标：仅显示两字档位（如 寻常 / 苦劫 / 无间），不拥挤
	_difficulty_label.text = badge
	_difficulty_label.add_theme_color_override("font_color", col)
	_refresh_device_hints_for_difficulty()
	if is_pause_open() or _pause_diff_desc != null:
		_refresh_pause_difficulty()


func _refresh_device_hints_for_difficulty() -> void:
	_refresh_gourd_display()


func _on_gourd_changed(_charges: int, _max_charges: int) -> void:
	_refresh_gourd_display()


func _on_lore_changed(_lore_id: String) -> void:
	if _lore_label == null:
		return
	# 紧凑资源小条：仅图标 + 数字（去掉天上散落白字）
	_lore_label.text = "%d/%d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]
	_lore_label.tooltip_text = "残卷 %d/%d" % [GameState.get_collected_lore_count(), GameState.get_lore_total()]


func _on_inventory_changed(_items: Dictionary) -> void:
	if _loot_label == null:
		return
	var count := GameState.get_total_item_count()
	_loot_label.text = compact_count(count)
	_loot_label.tooltip_text = "行囊 %d" % count


static func compact_count(count: int) -> String:
	if count < 1000000:
		return str(count)
	if count < 100000000:
		return "%d万" % int(count / 10000.0)
	return "%d亿" % int(count / 100000000.0)


func get_status_dock_rect() -> Rect2:
	if _status_dock == null:
		return Rect2()
	return _status_dock.get_global_rect()


func get_resource_strip_rect() -> Rect2:
	if _resource_strip == null:
		return Rect2()
	return _resource_strip.get_global_rect()


func get_gourd_slot_rect() -> Rect2:
	if _gourd_slot == null:
		return Rect2()
	return Rect2(_gourd_slot.global_position, _gourd_slot.size)


func get_skill_row_rect() -> Rect2:
	if _skill_row == null:
		return Rect2()
	return Rect2(_skill_row.global_position, _skill_row.size)


func get_gourd_tooltip_text() -> String:
	return _gourd_tooltip_text


func get_gourd_keycap_label() -> Label:
	return _gourd_keycap_label


func get_room_subtitle_text() -> String:
	return _room_label.text if _room_label != null else ""


func show_toast(message: String) -> void:
	if _toast_panel == null:
		return
	_toast_label.text = message
	_toast_panel.reset_size.call_deferred()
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


# ==================== V8.1 序章事件驱动微引导 ====================

func _on_prologue_guide_requested(key: String, text: String, duration: float) -> void:
	show_prologue_guide(key, text, duration)


func show_prologue_guide(key: String, text: String, duration: float = 2.8) -> bool:
	if not DataLoader.is_prologue_room(GameState.current_room_id):
		return false
	if _prologue_guide_panel == null or text.is_empty():
		return false
	_prologue_guide_raw = text
	_prologue_guide_label.text = InputConfigSystem.glyphize(text)
	_prologue_guide_panel.reset_size.call_deferred()
	_prologue_guide_visible_flag = true
	_prologue_guide_panel.visible = true
	_prologue_guide_panel.modulate.a = 1.0
	_prologue_guide_panel.set_meta("guide_key", key)
	if _prologue_guide_tween != null and _prologue_guide_tween.is_valid():
		_prologue_guide_tween.kill()
	_prologue_guide_tween = create_tween()
	_prologue_guide_tween.tween_interval(maxf(0.05, duration))
	_prologue_guide_tween.tween_property(_prologue_guide_panel, "modulate:a", 0.0, 0.32)
	_prologue_guide_tween.tween_callback(func() -> void:
		if _prologue_guide_panel != null:
			_prologue_guide_panel.visible = false
		_prologue_guide_visible_flag = false
	)
	return true


func _hide_prologue_guide() -> void:
	if _prologue_guide_tween != null and _prologue_guide_tween.is_valid():
		_prologue_guide_tween.kill()
	if _prologue_guide_panel != null:
		_prologue_guide_panel.visible = false
	_prologue_guide_visible_flag = false


func is_prologue_guide_visible() -> bool:
	return _prologue_guide_panel != null and _prologue_guide_panel.visible


func get_prologue_guide_text() -> String:
	return _prologue_guide_label.text if _prologue_guide_label != null else ""


func get_prologue_guide_alpha() -> float:
	return _prologue_guide_panel.modulate.a if _prologue_guide_panel != null else 0.0
