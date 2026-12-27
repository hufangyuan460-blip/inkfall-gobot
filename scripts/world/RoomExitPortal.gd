extends Node2D
class_name RoomExitPortal
## 《墨劫》T-040 阶段 2 数据驱动分支通路入口（rooms.json `exits` 数组驱动）：
## - 仅由 JSON 配置坐标、目标房间、目标落点键、方向、中文标签与可选 `requires_consumed_id` 门禁；
## - 渲染暗墨石拱雾隙与方向微光：未解锁（门禁未破）呈深墨封阻态并拒传，破除机关后实时淡开；
## - 靠近自动浮现纯中文交互提示（WorldHintClamp 安全夹取，绝不遮挡点击），按 [E] 经 SceneRouter 切房。

signal portal_entered(exit_id: String, target_room: String)

const INTERACT_RADIUS: float = 44.0

var exit_id: String = ""
var target_room: String = ""
var target_spawn: String = "default"
var direction: String = "up" # "up" | "down" | "left" | "right" | "secret"
var label: String = "幽径"
var requires_consumed_id: String = ""
var locked_hint: String = "前路受阻"

var _player_near: bool = false
var _time: float = 0.0
var _glow: SoftGlowFlicker = null
var _hint: PanelContainer = null
var _hint_label: Label = null
var _arch_draw: Node2D = null
var _bell_passage: Node2D
var _arch_variant: Node2D = null


func configure(cfg: Dictionary) -> void:
	exit_id = str(cfg.get("id", "exit_portal"))
	target_room = str(cfg.get("target_room", ""))
	target_spawn = str(cfg.get("target_spawn", "default"))
	direction = str(cfg.get("direction", "up"))
	label = str(cfg.get("label", "幽径"))
	requires_consumed_id = str(cfg.get("requires_consumed_id", ""))
	locked_hint = str(cfg.get("locked_hint", "前路受阻"))
	position = Vector2(float(cfg.get("x", 480.0)), float(cfg.get("y", 230.0)))


func _ready() -> void:
	add_to_group("room_exit_portals")
	z_index = 4
	_build_visuals()
	if not GameState.world_object_consumed.is_connected(_on_world_object_consumed):
		GameState.world_object_consumed.connect(_on_world_object_consumed)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_sync_state()


func _exit_tree() -> void:
	if GameState.world_object_consumed.is_connected(_on_world_object_consumed):
		GameState.world_object_consumed.disconnect(_on_world_object_consumed)
	if InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.disconnect(_on_input_device_changed)


func is_unlocked() -> bool:
	if requires_consumed_id.is_empty():
		return true
	return GameState.is_world_consumed(requires_consumed_id)


func _on_world_object_consumed(wid: String) -> void:
	if not requires_consumed_id.is_empty() and wid == requires_consumed_id:
		_sync_state()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _build_visuals() -> void:
	_glow = SoftGlowFlicker.new()
	_glow.name = "PortalGlow"
	_glow.position = Vector2(0.0, -30.0)
	_glow.configure_glow(0.30, VfxTextures.get_radial_glow(), Vector2(0.76, 1.10), Color(0.78, 0.72, 0.56, 1.0), 2.1, 0.14)
	add_child(_glow)

	if exit_id == "ch1_01_to_bell_corridor":
		_bell_passage = preload("res://scripts/world/BellPassage.gd").new()
		_bell_passage.scale = Vector2.ONE * 0.5
		add_child(_bell_passage)
	else:
		_arch_variant = preload("res://scripts/world/PortalArch.gd").new()
		_arch_variant.name = "PortalArch3D"
		_arch_variant.scale = Vector2.ONE * 0.5
		_arch_variant.configure(direction, is_unlocked(), _seal_style())
		add_child(_arch_variant)

	_arch_draw = Node2D.new()
	_arch_draw.name = "PortalArchVisual"
	_arch_draw.draw.connect(_draw_arch)
	add_child(_arch_draw)

	_hint = PanelContainer.new()
	_hint.name = "PortalHint"
	_hint.visible = false
	_hint.z_index = WorldHintClamp.HINT_Z_INDEX
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-46.0, -76.0)
	UiThemeFactory.apply_panel(_hint, "hint")
	_hint_label = Label.new()
	_hint_label.name = "HintLabel"
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(0.96, 0.90, 0.74, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)


func _draw_arch() -> void:
	if _arch_draw == null:
		return
	var open_now: bool = is_unlocked()
	var pulse: float = 0.5 + 0.5 * sin(_time * 2.4)
	if _bell_passage != null and open_now:
		for i in 7:
			var phase := fposmod(_time * 0.24 + i * 0.37, 1.0)
			var x := roundf(9.0 * sin(i * 3.6 + phase))
			var y := roundf(-6 - 31 * phase)
			_arch_draw.draw_rect(Rect2(x, y, 0.75, 0.75), Color(1, 0.79, 0.44, sin(phase * PI)))
		var rise := -47.0 - roundf(1.0 * pulse)
		for i in 7:
			var point := Vector2(i - 3, rise + abs(i - 3))
			_arch_draw.draw_rect(Rect2(point - Vector2.ONE, Vector2(3, 3)), Color("233237"))
		for i in 7:
			_arch_draw.draw_rect(Rect2(i - 3, rise + abs(i - 3), 1, 1.5), Color("ffe3a3"))
		return
	if _arch_variant != null:
		_draw_arch_variant_dynamic(open_now, pulse)
		return
	# 暗墨拱门外廓
	var arch_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, 0.0),
		Vector2(-18.0, -40.0),
		Vector2(-12.0, -52.0),
		Vector2(0.0, -58.0),
		Vector2(12.0, -52.0),
		Vector2(18.0, -40.0),
		Vector2(18.0, 0.0),
	])
	var fill_col: Color = Color(0.04, 0.06, 0.08, 0.74) if open_now else Color(0.03, 0.04, 0.05, 0.48)
	var rim_col: Color = Color(0.76, 0.62, 0.38, 0.72 + 0.22 * pulse) if open_now else Color(0.36, 0.42, 0.46, 0.45)
	_arch_draw.draw_colored_polygon(arch_pts, fill_col)
	_arch_draw.draw_polyline(arch_pts, rim_col, 1.6)
	# 门内微光方向箭头（清晰指示上行/下行/秘径，绝不抢戏）
	var ay: float = -30.0 + sin(_time * 2.8) * 1.8
	if open_now:
		var arrow_col: Color = Color(0.98, 0.84, 0.52, 0.75 + 0.20 * pulse)
		if direction == "down":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-6.0, ay - 3.0), Vector2(0.0, ay + 4.0), Vector2(6.0, ay - 3.0)]), arrow_col, 1.8)
		elif direction == "left":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(3.0, ay - 5.0), Vector2(-4.0, ay), Vector2(3.0, ay + 5.0)]), arrow_col, 1.8)
		elif direction == "right":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-3.0, ay - 5.0), Vector2(4.0, ay), Vector2(-3.0, ay + 5.0)]), arrow_col, 1.8)
		else:
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-6.0, ay + 3.0), Vector2(0.0, ay - 4.0), Vector2(6.0, ay + 3.0)]), arrow_col, 1.8)
	else:
		# 封阻态：交叉暗纹
		var seal_col: Color = Color(0.52, 0.58, 0.64, 0.55)
		_arch_draw.draw_line(Vector2(-7.0, ay - 6.0), Vector2(7.0, ay + 6.0), seal_col, 1.4)
		_arch_draw.draw_line(Vector2(7.0, ay - 6.0), Vector2(-7.0, ay + 6.0), seal_col, 1.4)


func _seal_style() -> String:
	# Derived from the existing read-only requirement semantics; rooms.json stays untouched.
	if requires_consumed_id.contains("sluice") or requires_consumed_id.contains("water"):
		return "water"
	if requires_consumed_id.contains("wall") or requires_consumed_id.contains("break"):
		return "wall"
	return "rune"


func _draw_arch_variant_dynamic(open_now: bool, pulse: float) -> void:
	if _arch_draw == null:
		return
	var ay: float = -31.0 + sin(_time * 2.8) * 1.4
	if not open_now:
		# Sealed: cool crossed bindings over the slab, no embers, no direction cue.
		var seal_col: Color = Color(0.62, 0.72, 0.77, 0.72 + 0.12 * pulse)
		var bar_col: Color = Color(0.42, 0.52, 0.58, 0.42)
		_arch_draw.draw_line(Vector2(-7.0, ay - 7.0), Vector2(7.0, ay + 7.0), seal_col, 1.8)
		_arch_draw.draw_line(Vector2(7.0, ay - 7.0), Vector2(-7.0, ay + 7.0), seal_col, 1.8)
		_arch_draw.draw_rect(Rect2(-9.0, ay - 0.5, 18.0, 1.0), bar_col)
		_arch_draw.draw_rect(Rect2(-0.5, ay - 11.0, 1.0, 22.0), bar_col)
		return
	# Warm embers lifting off the lanterns and stone joints (same rhythm as the approved sample).
	for i in 7:
		var phase := fposmod(_time * 0.24 + i * 0.37, 1.0)
		var x := roundf(9.0 * sin(i * 3.6 + phase))
		var y := roundf(-6.0 - 31.0 * phase)
		_arch_draw.draw_rect(Rect2(x, y, 0.75, 0.75), Color(1.0, 0.79, 0.44, sin(phase * PI)))
	# Flicker on both lantern cores and the keystone.
	var flicker: float = 0.55 + 0.35 * sin(_time * 5.1)
	for side in [-1, 1]:
		_arch_draw.draw_rect(Rect2(side * 25.0 - 1.0, -20.0, 2.0, 2.0), Color(1.0, 0.86, 0.54, flicker * 0.55))
	_arch_draw.draw_rect(Rect2(-0.5, -61.0, 1.0, 1.0), Color(1.0, 0.88, 0.58, flicker * 0.7))
	var arrow_col: Color = Color(0.98, 0.84, 0.52, 0.78 + 0.18 * pulse)
	match direction:
		"down":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-6.0, ay - 3.0), Vector2(0.0, ay + 4.0), Vector2(6.0, ay - 3.0)]), arrow_col, 1.8)
		"left":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(3.0, ay - 5.0), Vector2(-4.0, ay), Vector2(3.0, ay + 5.0)]), arrow_col, 1.8)
		"right":
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-3.0, ay - 5.0), Vector2(4.0, ay), Vector2(-3.0, ay + 5.0)]), arrow_col, 1.8)
		"secret":
			# Hidden vault path points up into the rock, with a small sealed-rune diamond below.
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-6.0, ay + 3.0), Vector2(0.0, ay - 4.0), Vector2(6.0, ay + 3.0)]), arrow_col, 1.8)
			_arch_draw.draw_rect(Rect2(-1.0, ay + 5.0, 2.0, 2.0), Color(0.58, 0.78, 0.72, 0.7 + 0.2 * pulse))
		_:
			_arch_draw.draw_polyline(PackedVector2Array([Vector2(-6.0, ay + 3.0), Vector2(0.0, ay - 4.0), Vector2(6.0, ay + 3.0)]), arrow_col, 1.8)


func _sync_state() -> void:
	var open_now: bool = is_unlocked()
	if _glow != null:
		_glow.visible = open_now
	if _arch_draw != null:
		_arch_draw.queue_redraw()
	if _arch_variant != null:
		_arch_variant.set_open(open_now)
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label == null:
		return
	if is_unlocked():
		var glyph: String = InputConfigSystem.get_action_glyph("interact")
		var verb: String = "下行" if direction == "down" else ("踏入" if direction == "secret" else "前往")
		# A return route already includes its verb in the map label.
		var action := label if label.begins_with("返回") else "%s · %s" % [verb, label]
		_hint_label.text = "%s %s" % [glyph, action]
		_hint_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 1.0))
	else:
		_hint_label.text = locked_hint
		_hint_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.84, 0.92))


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint != null:
		_hint.visible = near
		if near:
			_refresh_hint_text()
			_clamp_hint()


func is_player_near() -> bool:
	return _player_near


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -72.0 + sin(_time * 3.0) * 1.2))
	if _bell_passage != null or _arch_variant != null:
		_hint.position += sz * _hint.scale * Vector2(0.1, 0.2)
		_hint.scale *= 0.8


func get_portal_arch() -> Node2D:
	return _arch_variant if _arch_variant != null else _bell_passage


func get_arch_kind() -> String:
	if _bell_passage != null:
		return "bell_passage"
	if _arch_variant != null:
		return "portal_arch"
	return "legacy"


func try_enter() -> bool:
	if not _player_near or target_room.is_empty():
		return false
	if not is_unlocked():
		AudioManager.play_sfx("ui_click", 0.04, -4.0)
		StoryToast.show_notice(locked_hint, Color(0.84, 0.72, 0.48, 1.0))
		return false
	if GameState.is_boss_fight_active():
		AudioManager.play_sfx("ui_click", 0.04, -4.0)
		StoryToast.show_notice("劫战未歇，不可离阵", Color(0.92, 0.42, 0.30, 1.0))
		return false
	AudioManager.play_sfx("dash_whoosh", 0.05, -2.0)
	portal_entered.emit(exit_id, target_room)
	return SceneRouter.go_to_room(target_room, target_spawn)


func _process(delta: float) -> void:
	_time += delta
	if _arch_draw != null:
		_arch_draw.queue_redraw()
	if _hint != null and _hint.visible:
		_clamp_hint()
