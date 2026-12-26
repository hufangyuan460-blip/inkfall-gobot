extends StaticBody2D
class_name BreakableWall
## 序章第 3 幕显眼裂纹石墙：
## - 使用真实青石砖贴图砌筑 + 暖琥珀裂纹呼吸高光（无硬边几何遮罩）；
## - 靠近自动浮现「[左键/J] 劈碎裂墙」微提示，一剑劈碎后打开隐藏暗室（暖光石龛与秘匣残简显露）。

signal wall_broken(wall_id: String)

const HINT_RADIUS: float = 72.0
const TEX_BRICK: String = "res://assets/sprites/tiles/stone_brick.png"
const ART_2X_SCALE: float = 0.5

var wall_id: String = "pro_act3_cracked_wall"
var trigger_key: String = "prologue_secret_room"
var chamber_x: float = 356.0
var chamber_w: float = 248.0
var hp: int = 1
var is_broken: bool = false
var world_id: String = ""

var _col: CollisionShape2D
var _secret_veil: Node2D
var _hint: PanelContainer
var _hint_label: Label = null
var _player_near: bool = false
var _time: float = 0.0
var _wall_visual: Node2D = null
var _debris: Node2D = null


func configure(cfg: Dictionary) -> void:
	wall_id = str(cfg.get("id", "pro_act3_cracked_wall"))
	trigger_key = str(cfg.get("trigger", "prologue_secret_room"))
	chamber_x = float(cfg.get("chamber_x", 356.0))
	chamber_w = float(cfg.get("chamber_w", 248.0))
	global_position = Vector2(float(cfg.get("x", 348.0)), float(cfg.get("y", 230.0)))
	world_id = GameState.make_world_id("wall", wall_id, GameState.current_room_id)
	is_broken = GameState.is_world_consumed(world_id)


func _ready() -> void:
	add_to_group("destructibles")
	collision_layer = 1 | 4
	collision_mask = 0

	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	var wall_h: float = 68.0
	var cut0: Texture2D = IconLibrary.get_prop_texture("cracked_wall")
	if cut0 != null:
		wall_h = float(cut0.get_height()) * ART_2X_SCALE
	rect.size = Vector2(24.0, wall_h)
	_col.shape = rect
	_col.position = Vector2(0.0, -wall_h * 0.5)
	add_child(_col)

	_build_wall_visual()
	_build_secret_veil()
	_build_hint()
	queue_redraw()


func _build_wall_visual() -> void:
	_wall_visual = Node2D.new()
	_wall_visual.name = "WallBricks"
	add_child(_wall_visual)
	# 新切图：裂纹暗室砖墙（真实透明 PNG，彻底移除砖块拼装占位）
	var cut_tex: Texture2D = IconLibrary.get_prop_texture("cracked_wall")
	if cut_tex != null:
		var sp_wall: Sprite2D = Sprite2D.new()
		sp_wall.name = "CrackedWallCutout"
		sp_wall.texture = cut_tex
		sp_wall.centered = false
		var wall_h: float = float(cut_tex.get_height()) * ART_2X_SCALE
		var wall_w: float = float(cut_tex.get_width()) * ART_2X_SCALE
		sp_wall.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
		sp_wall.position = Vector2(-wall_w * 0.5, -wall_h)
		sp_wall.modulate = Color(0.88, 0.92, 0.92, 1.0)
		_wall_visual.add_child(sp_wall)
		return
	var brick: Texture2D = null
	if ResourceLoader.exists(TEX_BRICK):
		brick = load(TEX_BRICK) as Texture2D
	if brick == null:
		return
	for row in range(3):
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = brick
		sp.centered = false
		sp.position = Vector2(-16.0 - float(row % 2) * 3.0, -96.0 + float(row) * 32.0)
		sp.modulate = Color(0.56, 0.62, 0.64, 1.0) if row % 2 == 0 else Color(0.48, 0.54, 0.57, 1.0)
		_wall_visual.add_child(sp)


func _build_secret_veil() -> void:
	_secret_veil = Node2D.new()
	_secret_veil.name = "SecretVeil"
	_secret_veil.z_index = 14
	var rel_x: float = chamber_x - global_position.x
	var veil: Sprite2D = Sprite2D.new()
	veil.texture = VfxTextures.get_soft_ink_veil()
	veil.centered = false
	veil.position = Vector2(rel_x - 10.0, -104.0)
	veil.scale = Vector2((chamber_w + 26.0) / 96.0, 112.0 / 96.0)
	veil.modulate = Color(0.82, 0.88, 0.92, 0.86)
	_secret_veil.add_child(veil)

	# 暗室深处隐约暖灯微光（柔和径向渐变，吸引玩家一剑劈开）
	var glow: SoftGlowFlicker = SoftGlowFlicker.new()
	glow.position = Vector2(rel_x + chamber_w * 0.55, -34.0)
	glow.configure_glow(0.36, VfxTextures.get_radial_glow(), Vector2(1.45, 0.95), Color(0.92, 0.70, 0.38, 1.0), 2.4, 0.18)
	_secret_veil.add_child(glow)
	add_child(_secret_veil)


func _build_hint() -> void:
	_hint = PanelContainer.new()
	_hint.visible = false
	_hint.z_index = 24
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.position = Vector2(-46.0, -86.0)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.055, 0.072, 0.088, 0.92)
	sb.border_color = Color(0.92, 0.72, 0.38, 0.95)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	_hint.add_theme_stylebox_override("panel", sb)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.97, 0.90, 0.72, 1.0))
	_hint.add_child(lbl)
	add_child(_hint)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s 劈碎裂墙" % InputConfigSystem.get_action_glyph_compound("light_attack")


func set_player_near(near: bool) -> void:
	_player_near = near and not is_broken
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	var wall_h: float = 68.0
	var cut_tex: Texture2D = IconLibrary.get_prop_texture("cracked_wall")
	if cut_tex != null:
		wall_h = float(cut_tex.get_height()) * ART_2X_SCALE
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -wall_h - 18.0 + sin(_time * 3.6) * 1.5))


func _process(delta: float) -> void:
	_time += delta
	if not is_broken:
		queue_redraw()
		if _hint != null and _hint.visible:
			_clamp_hint()


func hit_by_player(hit_dir: int = 1, _is_heavy: bool = false) -> bool:
	if is_broken:
		return false
	hp -= 1
	if hp > 0:
		AudioManager.play_sfx("hit_crit_metal", 0.06)
		GameState.trigger_screen_shake(3.0, Vector2(hit_dir, 0.0))
		return true

	is_broken = true
	GameState.mark_world_consumed(world_id if not world_id.is_empty() else GameState.make_world_id("wall", wall_id, GameState.current_room_id))
	collision_layer = 0
	if _col != null:
		_col.set_deferred("disabled", true)
	if _hint != null:
		_hint.visible = false
	AudioManager.play_sfx("hit_poise_break", 0.05, 1.5)
	GameState.trigger_hitstop(55)
	GameState.trigger_screen_shake(6.2, Vector2(hit_dir, -0.2))
	StoryToast.show_room_poem(GameState.current_room_id, trigger_key)

	if _wall_visual != null:
		_wall_visual.visible = false
	_build_debris(hit_dir)

	# 碎石飞溅粒子
	var parent_node: Node = get_parent()
	if parent_node != null:
		var particles: CPUParticles2D = CPUParticles2D.new()
		particles.global_position = global_position + Vector2(0.0, -42.0)
		particles.one_shot = true
		particles.explosiveness = 0.92
		particles.amount = 24
		particles.lifetime = 0.62
		particles.direction = Vector2(float(hit_dir), -0.45).normalized()
		particles.spread = 58.0
		particles.gravity = Vector2(0.0, 440.0)
		particles.initial_velocity_min = 75.0
		particles.initial_velocity_max = 170.0
		particles.scale_amount_min = 2.5
		particles.scale_amount_max = 5.5
		particles.color = Color(0.32, 0.37, 0.40, 0.95)
		parent_node.add_child(particles)
		particles.emitting = true
		var pt: SceneTreeTimer = get_tree().create_timer(0.8, false)
		pt.timeout.connect(particles.queue_free)

	if _secret_veil != null:
		var tw: Tween = create_tween()
		tw.tween_property(_secret_veil, "modulate:a", 0.0, 0.55)
		tw.tween_callback(_secret_veil.queue_free)

	wall_broken.emit(wall_id)
	queue_redraw()
	return true


func _build_debris(hit_dir: int) -> void:
	_debris = Node2D.new()
	_debris.name = "WallDebris"
	add_child(_debris)
	var brick: Texture2D = null
	if ResourceLoader.exists(TEX_BRICK):
		brick = load(TEX_BRICK) as Texture2D
	if brick == null:
		return
	var specs: Array = [
		[Vector2(-14.0, -7.0), Vector2(0.85, 0.42), -0.15],
		[Vector2(2.0, -10.0), Vector2(0.95, 0.55), 0.22],
		[Vector2(16.0, -5.0), Vector2(0.62, 0.35), -0.32],
	]
	for spc in specs:
		var sp: Sprite2D = Sprite2D.new()
		sp.texture = brick
		sp.centered = false
		sp.position = spc[0]
		sp.scale = Vector2(float((spc[1] as Vector2).x) * ART_2X_SCALE * float(hit_dir), float((spc[1] as Vector2).y) * ART_2X_SCALE)
		sp.rotation = float(spc[2]) * float(hit_dir)
		sp.modulate = Color(0.42, 0.47, 0.50, 0.96)
		_debris.add_child(sp)


func _draw() -> void:
	if is_broken:
		return
	if _wall_visual != null and _wall_visual.get_node_or_null("CrackedWallCutout") != null:
		return
	var pulse: float = 0.68 + 0.32 * sin(_time * 4.2)
	# 顶部残缺石檐
	draw_rect(Rect2(-14, -99, 28, 5), Color(0.13, 0.16, 0.18, 0.96))
	# 醒目暖琥珀透光裂缝（随呼吸明暗闪烁，一眼看出可劈碎）
	var crack: PackedVector2Array = PackedVector2Array([
		Vector2(-2, -90), Vector2(4, -70), Vector2(-5, -52),
		Vector2(5, -34), Vector2(-3, -14),
	])
	draw_polyline(crack, Color(0.98, 0.78, 0.38, 0.30 * pulse), 5.0)
	draw_polyline(crack, Color(0.98, 0.84, 0.48, 0.92 * pulse), 2.0)
	draw_polyline(crack, Color(0.06, 0.07, 0.08, 0.90), 0.9)
	draw_line(Vector2(4, -70), Vector2(10, -62), Color(0.96, 0.80, 0.44, 0.75 * pulse), 1.3)
	draw_line(Vector2(-5, -52), Vector2(-10, -44), Color(0.96, 0.80, 0.44, 0.75 * pulse), 1.3)
