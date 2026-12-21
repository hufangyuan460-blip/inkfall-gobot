extends RefCounted
class_name HitJitterState
## V7.3 受击顿帧微振（Per-Target Hit-Jitter）：仅在敌人自身受击顿帧期间做 ±2.5px 高频微振，
## 按真实时间推进（delta / max(0.05, time_scale)），不与位移/击退/镜头耦合；结束严格归零。

const MAX_OFFSET_PX: float = 2.5
const PHASE_STEP: float = 0.0125

var active: bool = false
var timer: float = 0.0
var total: float = 0.0
var max_px: float = MAX_OFFSET_PX
var offset: Vector2 = Vector2.ZERO
var elapsed: float = 0.0
var seed_val: int = 1


func start(duration_ms: float = 60.0, max_offset: float = MAX_OFFSET_PX, rng_seed: int = 0) -> void:
	if rng_seed != 0:
		seed_val = rng_seed
	max_px = clampf(max_offset, 0.4, MAX_OFFSET_PX)
	total = clampf(duration_ms / 1000.0, 0.03, 0.30)
	timer = total
	elapsed = 0.0
	active = true
	_update_offset()


func tick(realdt: float) -> void:
	if not active:
		return
	elapsed += maxf(0.0, realdt)
	timer = maxf(0.0, total - elapsed)
	if timer <= 0.0:
		active = false
		offset = Vector2.ZERO
		return
	_update_offset()


func _update_offset() -> void:
	var tick_idx: int = int(elapsed / PHASE_STEP)
	var h1: int = absi(hash(Vector2i(tick_idx, seed_val)))
	var h2: int = absi(hash(Vector2i(seed_val + 97, tick_idx + 13)))
	var fx: float = (float(h1 % 2001) / 1000.0) - 1.0
	var fy: float = (float(h2 % 2001) / 1000.0) - 1.0
	# 保证每相都有明显偏移（不贴 0），同时严格限制在 ±max_px
	if absf(fx) < 0.35:
		fx = 0.7 * (1.0 if fx >= 0.0 else -1.0)
	if absf(fy) < 0.35:
		fy = 0.7 * (1.0 if fy >= 0.0 else -1.0)
	offset = Vector2(clampf(fx, -1.0, 1.0), clampf(fy, -1.0, 1.0)) * max_px


func reset() -> void:
	active = false
	timer = 0.0
	total = 0.0
	elapsed = 0.0
	offset = Vector2.ZERO
