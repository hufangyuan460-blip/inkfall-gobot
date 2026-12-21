extends Node2D
class_name ShrineLamp
## 唯一清晰点亮的栖云观引魂灯：shrine-lamp-prop.png 亮灯半幅 + 柔和径向呼吸暖光 + 飘升微尘 + [E] 休整/启程 提示。

const PROP_TEXTURE_PATH: String = "res://assets/sprites/props/shrine-lamp-prop.png"
const INTERACT_RADIUS: float = 42.0

var _lamp_sprite: Sprite2D
var _glow_sprite: Sprite2D
var _motes: CPUParticles2D
var _hint_panel: PanelContainer
var _hint_label: Label = null
var _time: float = 0.0
var _player_near: bool = false


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	# 1. 柔和径向暖光（Additive 混合，平滑衰减，彻底杜绝方形色块假火）
	_glow_sprite = Sprite2D.new()
	_glow_sprite.name = "WarmBreathGlow"
	_glow_sprite.texture = _create_radial_glow_texture(96)
	_glow_sprite.position = Vector2(0.0, -28.0)
	var glow_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_sprite.material = glow_mat
	_glow_sprite.modulate = Color(1.0, 0.78, 0.44, 0.42)
	add_child(_glow_sprite)

	# 2. 引魂灯实体（取 64×48 图右半幅 32×48 暖亮点亮态，脚底精确落于 y=0）
	_lamp_sprite = Sprite2D.new()
	_lamp_sprite.name = "ShrineLampSprite"
	if ResourceLoader.exists(PROP_TEXTURE_PATH):
		_lamp_sprite.texture = load(PROP_TEXTURE_PATH)
	_lamp_sprite.region_enabled = true
	_lamp_sprite.region_rect = Rect2(32, 0, 32, 48)
	_lamp_sprite.centered = true
	_lamp_sprite.offset = Vector2(0.0, -24.0)
	add_child(_lamp_sprite)

	# 3. 飘升暖金微尘粒子
	_motes = CPUParticles2D.new()
	_motes.name = "WarmEmberMotes"
	_motes.position = Vector2(0.0, -30.0)
	_motes.amount = 14
	_motes.lifetime = 2.0
	_motes.preprocess = 1.0
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.emission_rect_extents = Vector2(8.0, 3.0)
	_motes.direction = Vector2(0.0, -1.0)
	_motes.spread = 22.0
	_motes.gravity = Vector2(0.0, -6.0)
	_motes.initial_velocity_min = 6.0
	_motes.initial_velocity_max = 15.0
	_motes.scale_amount_min = 1.0
	_motes.scale_amount_max = 1.8
	_motes.color = Color(0.98, 0.82, 0.48, 0.72)
	add_child(_motes)

	# 4. 靠近提示：[E] 休整/启程（MOUSE_FILTER_IGNORE 绝不阻挡鼠标挥砍）
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "InteractHint"
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.position = Vector2(-38.0, -66.0)
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 8)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.90, 0.76, 1.0))
	_hint_panel.add_child(lbl)
	add_child(_hint_panel)
	if not InputConfigSystem.input_device_changed.is_connected(_on_input_device_changed):
		InputConfigSystem.input_device_changed.connect(_on_input_device_changed)
	_refresh_hint_text()


func _on_input_device_changed(_device: String) -> void:
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		_hint_label.text = "%s 休整/启程" % InputConfigSystem.get_action_glyph("interact")


func _create_radial_glow_texture(size_px: int) -> ImageTexture:
	var img: Image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
	var half: float = float(size_px) * 0.5
	for y in range(size_px):
		for x in range(size_px):
			var dx: float = (float(x) + 0.5 - half) / half
			var dy: float = (float(y) + 0.5 - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var falloff: float = clampf(1.0 - d, 0.0, 1.0)
			var alpha: float = pow(falloff, 2.3)
			img.set_pixel(x, y, Color(1.0, 0.84, 0.52, alpha))
	return ImageTexture.create_from_image(img)


func set_player_near(near: bool) -> void:
	_player_near = near
	if _hint_panel != null:
		_hint_panel.visible = near
		if near:
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint_panel == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint_panel)
	WorldHintClamp.apply(_hint_panel, self, Vector2(-sz.x * 0.5, -66.0 + sin(_time * 3.4) * 1.4))


func is_player_near() -> bool:
	return _player_near


func pulse_rest_glow() -> void:
	var tw: Tween = create_tween()
	tw.tween_property(_glow_sprite, "scale", Vector2(1.45, 1.45), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_glow_sprite, "scale", Vector2(1.0, 1.0), 0.42).set_trans(Tween.TRANS_SINE)


func _process(delta: float) -> void:
	_time += delta
	var breath: float = 0.5 + 0.5 * sin(_time * 2.4)
	_glow_sprite.modulate.a = lerpf(0.32, 0.52, breath)
	_glow_sprite.scale = Vector2.ONE * lerpf(0.95, 1.07, breath)
	if _hint_panel.visible:
		_clamp_hint()
