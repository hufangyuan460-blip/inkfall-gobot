extends RoomMechanicBase
class_name BellPuzzleMechanic
## 《墨劫》T-040 阶段 2 环境机关：三声叩钟微解谜（纯 JSON 驱动，零房间 ID 硬编码）。
## - 使用 2K 独立切片 prop_bell_beam.png + prop_bell_small/mid/large.png（TEXTURE_FILTER_NEAREST, scale=0.375）；
## - 玩家挥砍或投掷暗器击中任意一口裂钟：钟体独立阻尼摆动、按配置音高播放真实 OGG 钟声（零正弦波）、扩散水墨声波环；
## - 错序则沉闷回响并重置进度；正序三声解锁，永久写入 GameState.consumed_world_ids 并显露隐藏宝匣/奖励。

signal bell_rung(bell_index: int, matched: bool)
signal puzzle_reset(mechanic_id: String)
signal puzzle_solved(mechanic_id: String)

const TEX_BEAM: String = "res://assets/sprites/props/mechanics/prop_bell_beam.png"
const TEX_BELLS: Array[String] = [
	"res://assets/sprites/props/mechanics/prop_bell_small.png",
	"res://assets/sprites/props/mechanics/prop_bell_mid.png",
	"res://assets/sprites/props/mechanics/prop_bell_large.png",
]
## T-043：2× 机关贴图统一 scale=0.5 → 逻辑屏幕占位/碰撞范围与 1× 完全一致
const PIXEL_SCALE: float = 0.5
const BELL_OFFSETS: Array[Vector2] = [
	Vector2(-32.0, 5.0),
	Vector2(-4.0, 5.0),
	Vector2(28.0, 5.0),
]

class BellHitArea:
	extends Area2D
	var bell_index: int = 0
	var owner_puzzle: BellPuzzleMechanic = null

	func hit_by_player(hit_dir: int = 1, _is_heavy: bool = false) -> bool:
		if owner_puzzle != null and is_instance_valid(owner_puzzle):
			return owner_puzzle.strike_bell(bell_index, hit_dir)
		return false


var target_sequence: Array[int] = [2, 0, 1]
var bell_pitches: Array[float] = [1.38, 1.04, 0.74]
var reward_text: String = "三声定魂 · 暗龛随钟声洞开！"
var solved: bool = false
var progress: Array[int] = []
var wrong_reset_count: int = 0
var ring_count: int = 0
var last_pitch: float = 1.0

var _beam_sprite: Sprite2D = null
var _bell_pivots: Array[Node2D] = []
var _bell_sprites: Array[Sprite2D] = []
var _bell_areas: Array[BellHitArea] = []
var _bell_angles: Array[float] = [0.0, 0.0, 0.0]
var _bell_vels: Array[float] = [0.0, 0.0, 0.0]
var _bell_flash: Array[float] = [0.0, 0.0, 0.0]
var _rings: Array[Dictionary] = []
var _error_flash: float = 0.0


func configure(cfg: Dictionary, p_room_id: String) -> void:
	super.configure(cfg, p_room_id)
	target_sequence.clear()
	var seq_v: Variant = cfg.get("sequence", [2, 0, 1])
	if typeof(seq_v) == TYPE_ARRAY and not (seq_v as Array).is_empty():
		for v in (seq_v as Array):
			target_sequence.append(clampi(int(v), 0, 2))
	else:
		target_sequence = [2, 0, 1]
	bell_pitches.clear()
	var pitch_v: Variant = cfg.get("pitches", [1.38, 1.04, 0.74])
	if typeof(pitch_v) == TYPE_ARRAY and (pitch_v as Array).size() >= 3:
		for i in range(3):
			bell_pitches.append(clampf(float((pitch_v as Array)[i]), 0.5, 2.0))
	else:
		bell_pitches = [1.38, 1.04, 0.74]
	reward_text = str(cfg.get("reward_text", "三声定魂 · 暗龛随钟声洞开！"))
	solved = GameState.is_world_consumed(world_id)
	if solved:
		progress = target_sequence.duplicate()


func _ready() -> void:
	add_to_group("room_mechanics")
	add_to_group("bell_puzzles")
	z_index = 6
	_build_visuals()
	_sync_solved_visuals()


func _build_visuals() -> void:
	# 1. 悬钟横梁
	_beam_sprite = Sprite2D.new()
	_beam_sprite.name = "BellBeamSprite"
	_beam_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_beam_sprite.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
	if ResourceLoader.exists(TEX_BEAM):
		_beam_sprite.texture = load(TEX_BEAM) as Texture2D
	add_child(_beam_sprite)

	# 2. 三口独立裂钟（小 / 中 / 大）+ 独立打击 Area2D（支持近战挥砍与远程暗器敲响）
	_bell_pivots.clear()
	_bell_sprites.clear()
	_bell_areas.clear()
	var sizes: Array[Vector2] = [Vector2(24.0, 36.0), Vector2(28.0, 44.0), Vector2(36.0, 52.0)]
	for i in range(3):
		var pivot: Node2D = Node2D.new()
		pivot.name = "BellPivot_%d" % i
		pivot.position = BELL_OFFSETS[i]
		add_child(pivot)
		_bell_pivots.append(pivot)

		var sp: Sprite2D = Sprite2D.new()
		sp.name = "BellSprite_%d" % i
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sp.scale = Vector2(PIXEL_SCALE, PIXEL_SCALE)
		if ResourceLoader.exists(TEX_BELLS[i]):
			var tex: Texture2D = load(TEX_BELLS[i]) as Texture2D
			sp.texture = tex
			if tex != null:
				sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
		pivot.add_child(sp)
		_bell_sprites.append(sp)

		var hit_area: BellHitArea = BellHitArea.new()
		hit_area.name = "BellHitArea_%d" % i
		hit_area.bell_index = i
		hit_area.owner_puzzle = self
		hit_area.add_to_group("destructibles")
		hit_area.collision_layer = 4 | 8
		hit_area.collision_mask = 0
		var col: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = sizes[i]
		col.shape = rect
		col.position = Vector2(0.0, sizes[i].y * 0.5)
		hit_area.add_child(col)
		pivot.add_child(hit_area)
		_bell_areas.append(hit_area)


func strike_bell(bell_index: int, hit_dir: int = 1) -> bool:
	var idx: int = clampi(bell_index, 0, 2)
	ring_count += 1
	var dir_sign: float = 1.0 if hit_dir >= 0 else -1.0
	_bell_vels[idx] = clampf(_bell_vels[idx] + dir_sign * 4.4, -5.8, 5.8)
	_bell_flash[idx] = 1.0
	var pitch: float = bell_pitches[idx]
	last_pitch = pitch
	AudioManager.play_sfx("level_up_gong", 0.01, -1.5, pitch)
	_spawn_sound_ring(idx, Color(0.98, 0.84, 0.48, 0.88))

	if solved:
		bell_rung.emit(idx, true)
		return true

	var step_i: int = progress.size()
	var expected: int = target_sequence[step_i] if step_i < target_sequence.size() else -1
	if idx == expected:
		progress.append(idx)
		bell_rung.emit(idx, true)
		if progress.size() >= target_sequence.size():
			_complete_puzzle()
		else:
			StoryToast.show_notice("钟声清越（%d/%d）" % [progress.size(), target_sequence.size()], Color(0.96, 0.86, 0.62, 1.0))
	else:
		# 错序重置
		progress.clear()
		wrong_reset_count += 1
		_error_flash = 0.65
		AudioManager.play_sfx("hit_heavy_thud", 0.04, -1.0, 0.70)
		_spawn_sound_ring(idx, Color(0.86, 0.32, 0.24, 0.85))
		StoryToast.show_notice("钟韵错序 · 残声消散，请重叩三钟", Color(0.90, 0.44, 0.34, 1.0))
		bell_rung.emit(idx, false)
		puzzle_reset.emit(mechanic_id)
	_sync_solved_visuals()
	return true


func _complete_puzzle() -> void:
	solved = true
	GameState.mark_world_consumed(world_id, false)
	AudioManager.play_sfx("level_up_gong", 0.01, 1.0, 0.92)
	GameState.trigger_screen_shake(4.2, Vector2(0.0, 1.0))
	for i in range(3):
		_bell_flash[i] = 1.0
		_spawn_sound_ring(i, Color(1.0, 0.86, 0.50, 0.96))
	StoryToast.show_lamp_tip(reward_text)
	puzzle_solved.emit(mechanic_id)
	mechanic_triggered.emit(mechanic_id, mechanic_type)


func _spawn_sound_ring(bell_index: int, color: Color) -> void:
	var origin: Vector2 = BELL_OFFSETS[bell_index] + Vector2(0.0, 22.0)
	_rings.append({"pos": origin, "radius": 6.0, "max_r": 46.0 + float(bell_index) * 12.0, "color": color, "alpha": 0.90})


func _sync_solved_visuals() -> void:
	for i in range(_bell_sprites.size()):
		var sp: Sprite2D = _bell_sprites[i]
		if sp == null:
			continue
		if solved:
			sp.modulate = Color(1.10, 1.00, 0.78, 1.0)
		elif progress.has(i):
			sp.modulate = Color(1.06, 0.96, 0.76, 1.0)
		else:
			sp.modulate = Color(0.94, 0.96, 0.95, 1.0)


func _process(delta: float) -> void:
	var needs_redraw: bool = false
	for i in range(3):
		# 阻尼单摆回正
		var acc: float = -24.0 * _bell_angles[i] - 3.8 * _bell_vels[i]
		_bell_vels[i] += acc * delta
		_bell_angles[i] += _bell_vels[i] * delta
		if absf(_bell_angles[i]) < 0.002 and absf(_bell_vels[i]) < 0.005:
			_bell_angles[i] = 0.0
			_bell_vels[i] = 0.0
		if i < _bell_pivots.size() and _bell_pivots[i] != null:
			_bell_pivots[i].rotation = clampf(_bell_angles[i], -0.45, 0.45)
		if _bell_flash[i] > 0.0:
			_bell_flash[i] = maxf(0.0, _bell_flash[i] - delta * 2.4)
			if i < _bell_sprites.size() and _bell_sprites[i] != null:
				var f: float = _bell_flash[i]
				_bell_sprites[i].modulate = Color(1.0 + 0.35 * f, 0.96 + 0.25 * f, 0.78 + 0.12 * f, 1.0)
			if _bell_flash[i] <= 0.0:
				_sync_solved_visuals()
	if _error_flash > 0.0:
		_error_flash = maxf(0.0, _error_flash - delta * 2.0)
		needs_redraw = true
	for j in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[j]
		r["radius"] = float(r["radius"]) + 115.0 * delta
		r["alpha"] = maxf(0.0, float(r["alpha"]) - delta * 1.8)
		if float(r["alpha"]) <= 0.01 or float(r["radius"]) >= float(r["max_r"]):
			_rings.remove_at(j)
		else:
			_rings[j] = r
		needs_redraw = true
	if needs_redraw or not _rings.is_empty():
		queue_redraw()


func _draw() -> void:
	for r_v in _rings:
		var r: Dictionary = r_v as Dictionary
		var col: Color = r["color"] as Color
		col.a = float(r["alpha"])
		draw_arc(r["pos"] as Vector2, float(r["radius"]), 0.0, TAU, 28, col, 1.8)


func get_mechanic_state() -> Dictionary:
	var st: Dictionary = super.get_mechanic_state()
	st["solved"] = solved
	st["progress"] = progress.duplicate()
	st["sequence"] = target_sequence.duplicate()
	st["wrong_reset_count"] = wrong_reset_count
	st["ring_count"] = ring_count
	st["last_pitch"] = last_pitch
	return st
