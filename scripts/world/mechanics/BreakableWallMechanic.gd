extends RoomMechanicBase
class_name BreakableWallMechanic
## 《墨劫》T-040 阶段 2 环境机关：2K 易碎裂缝暗墙（纯 JSON 驱动，零房间 ID 硬编码）。
## - 使用 2K 切片 prop_cracked_wall.png（scale=0.375, TEXTURE_FILTER_NEAREST）+ 真实 StaticBody2D 阻挡；
## - 普通轻击需 3 击劈碎；重型武器/破盾招式（is_heavy=true，由数据字段驱动）2 击即碎；
## - 击碎后碎石粒子飞溅 + 音效 + 顿帧，永久写入 GameState.consumed_world_ids（联动解锁暗门/密室通路）。

signal wall_damaged(mechanic_id: String, hp_left: int)
signal wall_destroyed(mechanic_id: String)

const TEX_WALL: String = "res://assets/sprites/props/mechanics/prop_cracked_wall.png"
## T-043：2× 机关贴图统一 scale=0.5 → 逻辑屏幕占位/碰撞范围与 1× 完全一致
const PIXEL_SCALE: float = 0.5

class WallStaticBody:
	extends StaticBody2D
	var owner_wall: BreakableWallMechanic = null

	func hit_by_player(hit_dir: int = 1, is_heavy: bool = false) -> bool:
		if owner_wall != null and is_instance_valid(owner_wall):
			return owner_wall.apply_player_hit(hit_dir, is_heavy)
		return false


var max_hp: int = 3
var current_hp: int = 3
var heavy_damage: int = 2
var is_broken: bool = false
var reward_text: String = "裂缝暗墙轰然坍落，暗道洞开！"

var _body: WallStaticBody = null
var _col: CollisionShape2D = null
var _sprite: Sprite2D = null
var _crack_glow: SoftGlowFlicker = null
var _hint: PanelContainer = null
var _hint_label: Label = null
var _shake_timer: float = 0.0
var _time: float = 0.0


func configure(cfg: Dictionary, p_room_id: String) -> void:
	super.configure(cfg, p_room_id)
	max_hp = maxi(1, int(cfg.get("hp", 3)))
	heavy_damage = maxi(1, int(cfg.get("heavy_damage", 2)))
	reward_text = str(cfg.get("reward_text", "裂缝暗墙轰然坍落，暗道洞开！"))
	is_broken = GameState.is_world_consumed(world_id)
	current_hp = 0 if is_broken else max_hp


func get_interact_radius() -> float:
	return 68.0


func _ready() -> void:
	add_to_group("room_mechanics")
	add_to_group("breakable_wall_mechanics")
	z_index = 6
	_build_visuals()
	_sync_broken_state()


func _build_visuals() -> void:
	var wall_h: float = 68.25
	var wall_w: float = 32.0
	var tex: Texture2D = load(TEX_WALL) as Texture2D if ResourceLoader.exists(TEX_WALL) else null
	if tex != null:
		wall_h = float(tex.get_height()) * PIXEL_SCALE

	_body = WallStaticBody.new()
	_body.name = "BreakableWallBody"
	_body.owner_wall = self
	_body.add_to_group("destructibles")
	_body.collision_layer = 1 | 4
	_body.collision_mask = 0
	_col = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(wall_w, wall_h)
	_col.shape = rect
	_col.position = Vector2(0.0, -wall_h * 0.5)
	_body.add_child(_col)
	add_child(_body)

	_crack_glow = SoftGlowFlicker.new()
	_crack_glow.name = "WallCrackGlow"
	_crack_glow.position = Vector2(0.0, -wall_h * 0.45)
	_crack_glow.configure_glow(0.32, VfxTextures.get_radial_glow(), Vector2(1.05, 0.92), Color(1.0, 0.72, 0.32, 1.0), 2.4, 0.18)
	add_child(_crack_glow)

	_sprite = Sprite2D.new()
	_sprite.name = "CrackedWallSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = tex
	_sprite.centered = true
	_sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	if tex != null:
		_sprite.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
	add_child(_sprite)

	_hint = PanelContainer.new()
	_hint.name = "WallHint"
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
		_hint_label.text = "%s 劈碎暗墙（%d/%d）" % [InputConfigSystem.get_action_glyph_compound("light_attack"), current_hp, max_hp]


func set_player_near(near: bool) -> void:
	super.set_player_near(near and not is_broken)
	if _hint != null:
		_hint.visible = _player_near
		if _player_near:
			_refresh_hint_text()
			_clamp_hint()


func _clamp_hint() -> void:
	if _hint == null:
		return
	var sz: Vector2 = WorldHintClamp.measure(_hint)
	WorldHintClamp.apply(_hint, self, Vector2(-sz.x * 0.5, -82.0 + sin(_time * 3.4) * 1.4))


func apply_player_hit(hit_dir: int = 1, is_heavy: bool = false) -> bool:
	if is_broken:
		return false
	var step_dmg: int = heavy_damage if is_heavy else 1
	current_hp = maxi(0, current_hp - step_dmg)
	_shake_timer = 0.16
	if current_hp > 0:
		AudioManager.play_sfx("hit_crit_metal", 0.06, 0.0, 0.86)
		GameState.trigger_screen_shake(3.2, Vector2(float(hit_dir), 0.0))
		_refresh_hint_text()
		if _crack_glow != null:
			_crack_glow.base_alpha = 0.56
		wall_damaged.emit(mechanic_id, current_hp)
		return true

	is_broken = true
	GameState.mark_world_consumed(world_id, false)
	_sync_broken_state()
	AudioManager.play_sfx("hit_poise_break", 0.05, 1.6, 0.86)
	GameState.trigger_hitstop(55)
	GameState.trigger_screen_shake(6.2, Vector2(float(hit_dir), -0.2))
	_spawn_rubble_particles(hit_dir)
	StoryToast.show_lamp_tip(reward_text)
	wall_destroyed.emit(mechanic_id)
	mechanic_triggered.emit(mechanic_id, mechanic_type)
	return true


func _sync_broken_state() -> void:
	if _body != null:
		_body.collision_layer = 0 if is_broken else (1 | 4)
	if _col != null:
		_col.set_deferred("disabled", is_broken)
	if _sprite != null:
		_sprite.visible = not is_broken
	if _crack_glow != null:
		_crack_glow.visible = not is_broken
	if _hint != null and is_broken:
		_hint.visible = false


func _spawn_rubble_particles(hit_dir: int) -> void:
	var debris: CPUParticles2D = CPUParticles2D.new()
	debris.name = "WallRubbleBurst"
	debris.position = Vector2(0.0, -32.0)
	debris.one_shot = true
	debris.explosiveness = 0.92
	debris.amount = 26
	debris.lifetime = 0.72
	debris.direction = Vector2(float(1 if hit_dir >= 0 else -1), -0.65)
	debris.spread = 52.0
	debris.gravity = Vector2(0.0, 480.0)
	debris.initial_velocity_min = 65.0
	debris.initial_velocity_max = 175.0
	debris.scale_amount_min = 2.6
	debris.scale_amount_max = 5.4
	debris.color = Color(0.46, 0.50, 0.48, 0.96)
	add_child(debris)
	debris.emitting = true


func _process(delta: float) -> void:
	_time += delta
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
		if _sprite != null:
			_sprite.position.x = sin(_time * 90.0) * 3.2 * (_shake_timer / 0.16)
		if _shake_timer <= 0.0 and _sprite != null:
			_sprite.position.x = 0.0
	if _hint != null and _hint.visible:
		_clamp_hint()


func get_mechanic_state() -> Dictionary:
	var st: Dictionary = super.get_mechanic_state()
	st["max_hp"] = max_hp
	st["current_hp"] = current_hp
	st["heavy_damage"] = heavy_damage
	st["is_broken"] = is_broken
	st["collision_disabled"] = (_col == null or _col.disabled or (_body != null and _body.collision_layer == 0))
	return st
