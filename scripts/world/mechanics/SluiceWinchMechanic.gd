extends RoomMechanicBase
class_name SluiceWinchMechanic
## 《墨劫》T-040 阶段 2 环境机关：暗井水闸绞盘（纯 JSON 驱动，零房间 ID 硬编码）。
## - 使用 2K 切片 prop_sluice_winch.png（scale=0.375, TEXTURE_FILTER_NEAREST）+ 真实 StaticBody2D 墨水挡道；
## - 玩家靠近按 [E] 绞开水闸：绞盘震鸣、墨水屏障永久退去（写入 GameState.consumed_world_ids），
##   同步解除水闸阻挡碰撞并自动放行关联的井底通道入口。

signal sluice_drained(mechanic_id: String)

const TEX_WINCH: String = "res://assets/sprites/props/mechanics/prop_sluice_winch.png"
## T-043：2× 机关贴图统一 scale=0.5 → 逻辑屏幕占位/碰撞范围与 1× 完全一致
const PIXEL_SCALE: float = 0.5

var drained: bool = false
var flood_world_x: float = 360.0
var flood_width: float = 150.0
var flood_height: float = 118.0
var drain_text: String = "绞盘轰鸣，黑墨退水，井底通道已然显露！"

var _sprite: Sprite2D = null
var _glow: SoftGlowFlicker = null
var _hint: PanelContainer = null
var _hint_label: Label = null
var _flood_root: Node2D = null
var _flood_body: StaticBody2D = null
var _flood_col: CollisionShape2D = null
var _flood_water_level: float = 1.0
var _time: float = 0.0
var _crank_anim: float = 0.0


func configure(cfg: Dictionary, p_room_id: String) -> void:
	super.configure(cfg, p_room_id)
	flood_world_x = float(cfg.get("flood_x", position.x - 320.0))
	flood_width = maxf(48.0, float(cfg.get("flood_width", 150.0)))
	flood_height = maxf(48.0, float(cfg.get("flood_height", 118.0)))
	drain_text = str(cfg.get("drain_text", "绞盘轰鸣，黑墨退水，井底通道已然显露！"))
	drained = GameState.is_world_consumed(world_id)
	_flood_water_level = 0.0 if drained else 1.0


func get_interact_radius() -> float:
	return 52.0


func _ready() -> void:
	add_to_group("room_mechanics")
	add_to_group("sluice_winches")
	z_index = 6
	_build_visuals()
	_sync_drained_state()


func _build_visuals() -> void:
	var tex: Texture2D = load(TEX_WINCH) as Texture2D if ResourceLoader.exists(TEX_WINCH) else null

	_glow = SoftGlowFlicker.new()
	_glow.name = "WinchGlow"
	_glow.position = Vector2(0.0, -28.0)
	_glow.configure_glow(0.32, VfxTextures.get_radial_glow(), Vector2(1.10, 0.95), Color(0.92, 0.76, 0.42, 1.0), 2.2, 0.14)
	add_child(_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "SluiceWinchSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = tex
	_sprite.centered = true
	_sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	if tex != null:
		_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	add_child(_sprite)

	# 暗井墨水封道屏障（位于 flood_world_x，未退水前物理阻挡通行）
	_flood_root = Node2D.new()
	_flood_root.name = "InkFloodBarrier"
	_flood_root.position = Vector2(flood_world_x - position.x, 0.0)
	_flood_root.z_index = 8
	_flood_root.draw.connect(_draw_flood_barrier)
	add_child(_flood_root)

	_flood_body = StaticBody2D.new()
	_flood_body.name = "FloodBarrierBody"
	_flood_body.collision_layer = 1
	_flood_body.collision_mask = 0
	_flood_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(flood_width * 0.72, flood_height)
	_flood_col.shape = rect
	_flood_col.position = Vector2(0.0, -flood_height * 0.5)
	_flood_body.add_child(_flood_col)
	_flood_root.add_child(_flood_body)

	_hint = PanelContainer.new()
	_hint.name = "WinchHint"
	_hint.visible = false
	_hint.z_index = WorldHintClamp.HINT_Z_INDEX
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiThemeFactory.apply_panel(_hint, "hint")
	_hint_label = Label.new()
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.add_theme_color_override("font_color", Color(0.98, 0.90, 0.72, 1.0))
	_hint.add_child(_hint_label)
	add_child(_hint)
	_refresh_hint_text()


func _refresh_hint_text() -> void:
	if _hint_label != null:
		if drained:
			_hint_label.text = "水闸已启 · 墨水退尽"
		else:
			_hint_label.text = "%s 绞开暗井水闸" % InputConfigSystem.get_action_glyph("interact")


func set_player_near(near: bool) -> void:
	super.set_player_near(near and not drained)
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_refresh_hint_text()
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -70.0 + sin(_time * 3.0) * 1.2))


func try_interact() -> bool:
	if not _player_near or drained:
		return false
	return activate_sluice()


func activate_sluice() -> bool:
	if drained:
		return false
	drained = true
	_crank_anim = 0.75
	GameState.mark_world_consumed(world_id, false)
	_sync_drained_state()
	AudioManager.play_sfx("hit_heavy_thud", 0.04, 1.2, 0.68)
	AudioManager.play_sfx("dash_whoosh", 0.05, 0.0, 0.74)
	GameState.trigger_screen_shake(5.2, Vector2(0.0, 1.0))
	var tw: Tween = create_tween()
	tw.tween_property(self, "_flood_water_level", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	StoryToast.show_lamp_tip(drain_text)
	sluice_drained.emit(mechanic_id)
	mechanic_triggered.emit(mechanic_id, mechanic_type)
	return true


func _sync_drained_state() -> void:
	if _flood_body != null:
		_flood_body.collision_layer = 0 if drained else 1
	if _flood_col != null:
		_flood_col.set_deferred("disabled", drained)
	if _glow != null:
		_glow.visible = not drained
	if _hint != null and drained:
		_hint.visible = false
	if _sprite != null:
		_sprite.modulate = Color(0.84, 0.88, 0.86, 1.0) if drained else Color(1.0, 0.98, 0.92, 1.0)
	if _flood_root != null:
		_flood_root.queue_redraw()


func _draw_flood_barrier() -> void:
	if _flood_root == null or _flood_water_level <= 0.01:
		return
	var h: float = flood_height * _flood_water_level
	var hw: float = flood_width * 0.5
	# 分层深墨水体 + 柔和左右羽化水雾边缘（避免硬直矩形切割感）
	var layers: int = 7
	for li in range(layers):
		var inset: float = float(layers - 1 - li) * 8.0
		var alpha: float = 0.08 + float(li) * 0.11
		var top_pad: float = float(layers - 1 - li) * 2.5
		_flood_root.draw_rect(Rect2(-hw - inset, -h + top_pad, flood_width + inset * 2.0, maxf(2.0, h - top_pad)), Color(0.035, 0.060, 0.078, alpha))
	# 垂落墨瀑丝缕 + 流动水波纹 + 冷青白水沫表层（两端自然渐隐）
	for col_i in range(-4, 5):
		var cx: float = float(col_i) * (flood_width / 9.0) + sin(_time * 1.8 + float(col_i)) * 2.2
		var edge_fade: float = clampf(1.0 - absf(float(col_i)) / 4.8, 0.25, 1.0)
		_flood_root.draw_line(Vector2(cx, -h + 4.0), Vector2(cx, 0.0), Color(0.20, 0.30, 0.36, 0.24 * edge_fade), 2.0)
	var segs: int = 20
	for i in range(segs):
		var t0: float = float(i) / float(segs)
		var t1: float = float(i + 1) / float(segs)
		var x0: float = -hw + t0 * flood_width
		var x1: float = -hw + t1 * flood_width
		var y0: float = -h + sin(_time * 3.6 + t0 * TAU * 1.8) * 2.6
		var y1: float = -h + sin(_time * 3.6 + t1 * TAU * 1.8) * 2.6
		var mid_t: float = (t0 + t1) * 0.5
		var edge_a: float = clampf(minf(mid_t, 1.0 - mid_t) * 6.5, 0.12, 1.0)
		_flood_root.draw_line(Vector2(x0, y0), Vector2(x1, y1), Color(0.56, 0.74, 0.78, 0.78 * edge_a), 2.2)
	for band in range(4):
		var by: float = -h * (0.18 + float(band) * 0.22)
		var bx: float = sin(_time * 2.2 + float(band) * 1.9) * (hw * 0.24)
		_flood_root.draw_line(Vector2(bx - hw * 0.32, by), Vector2(bx + hw * 0.32, by), Color(0.38, 0.54, 0.60, 0.42), 1.5)


func _process(delta: float) -> void:
	_time += delta
	if _crank_anim > 0.0:
		_crank_anim = maxf(0.0, _crank_anim - delta)
		if _sprite != null:
			_sprite.position.x = sin(_time * 60.0) * 1.8 * (_crank_anim / 0.75)
		if _crank_anim <= 0.0 and _sprite != null:
			_sprite.position.x = 0.0
	if _flood_root != null and _flood_water_level > 0.01:
		_flood_root.queue_redraw()
	if _hint != null and _hint.visible:
		_clamp_hint()


func get_mechanic_state() -> Dictionary:
	var st: Dictionary = super.get_mechanic_state()
	st["drained"] = drained
	st["flood_level"] = _flood_water_level
	st["barrier_disabled"] = (_flood_col == null or _flood_col.disabled or (_flood_body != null and _flood_body.collision_layer == 0))
	return st
