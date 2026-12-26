extends Node2D
class_name ShrineLamp
## 《墨劫》V8.1 高亮引魂灯（复活点 + 传送眼）：
## - 优先加载经 normalize_pixel_art.py 像素化到 56px（52~58）的 shrine-lamp-v2.png；
##   素材缺失时使用同规格暖琥珀提亮的 shrine-lamp-fallback-lit.png 兜底（热替换路径保留）；
## - 叠加柔和呼吸 PointLight2D + Additive 径向辉光 + 上升余烬粒子（实际启用可见），
##   暖琥珀高对比突出于暗墨背景；[E] 休整/启程 提示。

const INTERACT_RADIUS: float = 42.0

var _lamp_sprite: Sprite2D
var _light_pulse: Tween
var _rest: Tween
var _glow_sprite: Sprite2D
var _point_light: WarmPointLight
var _motes: CPUParticles2D
var _hint_panel: PanelContainer
var _hint_label: Label = null
var _time: float = 0.0
var _player_near: bool = false


func _ready() -> void:
	_build_visuals()


const ART_2X_SCALE: float = 0.5


func _build_visuals() -> void:
	var tex: Texture2D = UiThemeFactory.get_lamp_texture()
	var use_v2: bool = UiThemeFactory.get_lamp_texture_path() == UiThemeFactory.LAMP_V2_PATH
	var tex_h: float = float(tex.get_height()) if tex != null else 112.0
	var tex_w: float = float(tex.get_width()) if tex != null else 56.0
	# T-043：2× 贴图（56×112 画布）统一 scale=0.5 → 逻辑视觉高 56px（与原 1× 完全一致）
	var lamp_h: float = tex_h * ART_2X_SCALE
	var lamp_w: float = tex_w * ART_2X_SCALE

	# 1. 柔和径向暖光（Additive 混合，平滑衰减，彻底杜绝方形色块假火）
	_glow_sprite = Sprite2D.new()
	_glow_sprite.name = "WarmBreathGlow"
	_glow_sprite.texture = _create_radial_glow_texture(112)
	_glow_sprite.position = Vector2(0.0, -lamp_h * 0.50)
	var glow_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	glow_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow_sprite.material = glow_mat
	_glow_sprite.modulate = Color(1.0, 0.72, 0.34, 0.58)
	_glow_sprite.scale = Vector2(1.36, 1.36)
	add_child(_glow_sprite)

	# 2. 引魂灯实体：像素化 56px 亮灯贴图（暖琥珀高对比，脚底精确落于 y=0）
	_lamp_sprite = Sprite2D.new()
	_lamp_sprite.name = "ShrineLampSprite"
	_lamp_sprite.texture = tex
	_lamp_sprite.centered = true
	_lamp_sprite.scale = Vector2(ART_2X_SCALE, ART_2X_SCALE)
	# offset 为贴图像素坐标（会被 scale 缩放）：-tex_h*0.5 → 世界 -lamp_h*0.5，脚底精确落于 y=0
	_lamp_sprite.offset = Vector2(0.0, -tex_h * 0.5)
	_lamp_sprite.modulate = Color(1.0, 0.96, 0.88, 1.0) if use_v2 else Color(1.10, 1.02, 0.88, 1.0)
	_lamp_sprite.set_meta("lamp_visual_height", lamp_h)
	_lamp_sprite.set_meta("lamp_visual_width", lamp_w)
	_lamp_sprite.set_meta("lamp_uses_v2", use_v2)
	add_child(_lamp_sprite)

	# 2b. 真实 PointLight2D 呼吸暖琥珀光（照亮地面与近景）
	_point_light = WarmPointLight.new()
	_point_light.name = "ShrineLampPointLight"
	_point_light.position = Vector2(0.0, -lamp_h * 0.52)
	_point_light.configure_light(0.68, VfxTextures.get_radial_glow(), 1.58, Color(1.0, 0.74, 0.36, 1.0), 2.35, 0.16)
	_point_light.visible = true
	add_child(_point_light)
	_point_light.add_floor_reflection(112.0)

	# 3. 飘升暖金余烬粒子（真实启用可见）
	_motes = CPUParticles2D.new()
	_motes.name = "WarmEmberMotes"
	_motes.texture = VfxTextures.get_spark_dot()
	_motes.position = Vector2(0.0, -lamp_h * 0.55)
	_motes.amount = 20
	_motes.lifetime = 2.1
	_motes.preprocess = 1.1
	_motes.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_motes.emission_rect_extents = Vector2(9.0, 5.0)
	_motes.direction = Vector2(0.0, -1.0)
	_motes.spread = 26.0
	_motes.gravity = Vector2(0.0, -12.0)
	_motes.initial_velocity_min = 8.0
	_motes.initial_velocity_max = 20.0
	_motes.scale_amount_min = 1.4
	_motes.scale_amount_max = 2.6
	_motes.color = Color(1.0, 0.76, 0.34, 0.92)
	_motes.emitting = true
	add_child(_motes)

	# 4. 靠近提示：[E] 休整/启程（MOUSE_FILTER_IGNORE 绝不阻挡鼠标挥砍）
	_hint_panel = PanelContainer.new()
	_hint_panel.name = "InteractHint"
	_hint_panel.visible = false
	_hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_panel.position = Vector2(-38.0, -66.0)
	UiThemeFactory.apply_panel(_hint_panel, "hint")
	var lbl: Label = Label.new()
	lbl.name = "HintLabel"
	_hint_label = lbl
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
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
			var alpha: float = pow(falloff, 2.15)
			img.set_pixel(x, y, Color(1.0, 0.80, 0.44, alpha))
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
	if _rest != null and _rest.is_valid():
		_rest.kill()
	if _glow_sprite != null:
		_rest = create_tween()
		var tw := _rest
		tw.tween_property(_glow_sprite, "scale", Vector2(1.90, 1.90), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_glow_sprite, "scale", Vector2(1.36, 1.36), 0.42).set_trans(Tween.TRANS_SINE)
	if _point_light != null:
		if _light_pulse != null and _light_pulse.is_valid():
			_light_pulse.kill()
		_light_pulse = create_tween()
		var pl_tw := _light_pulse
		pl_tw.tween_property(_point_light, "base_energy", 1.08, 0.16)
		pl_tw.tween_property(_point_light, "base_energy", 0.68, 0.44)


func get_point_light() -> PointLight2D:
	return _point_light


func get_ember_particles() -> CPUParticles2D:
	return _motes


func get_lamp_sprite_effective_height() -> float:
	if _lamp_sprite == null or _lamp_sprite.texture == null:
		return 0.0
	return float(_lamp_sprite.texture.get_height()) * absf(_lamp_sprite.scale.y)


func get_lamp_sprite() -> Sprite2D:
	return _lamp_sprite


func _process(delta: float) -> void:
	_time += delta
	var breath: float = 0.5 + 0.5 * sin(_time * 2.4)
	if _glow_sprite != null:
		_glow_sprite.modulate.a = lerpf(0.20, 0.36, breath)
		if _rest == null or not _rest.is_running():
			_glow_sprite.scale = Vector2.ONE * lerpf(1.28, 1.46, breath)
	if _hint_panel != null and _hint_panel.visible:
		_clamp_hint()
