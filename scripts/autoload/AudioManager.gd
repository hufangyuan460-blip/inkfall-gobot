extends Node
## 《墨劫》独立 AudioBus 音频管家（Master / BGM / SFX / UI / Ambience 五总线）：
## - BGM 压低作为阴暮氛围垫底，支持平滑淡入淡出、循环与动态 ducking；
## - SFX 清晰靠前，支持 play_sfx(pool, pitch_jitter=0.06) 多变体防机械重复；
## - V8.2 sfx_config.json 外置槽位：±6% 音高抖动 / ±1.5dB 音量微调 / 0.04~0.08s 同音冷却 / Boss 开场吼 -8dB duck；
## - 缺失文件静默降级，绝不报错或播放廉价电子音/合成波。

const SETTINGS_PATH: String = "user://inkfall_settings.json"
const SFX_PLAYER_POOL_SIZE: int = 12
const SFX_CONFIG_PATH: String = "res://data/sfx_config.json"
const SFX_CONFIG_DEFAULT_JITTER: float = 0.06
const SFX_CONFIG_DEFAULT_VOL_JITTER_DB: float = 1.5
const SFX_CONFIG_DEFAULT_MIN_INTERVAL: float = 0.05
const SFX_SLOT_LOG_MAX: int = 256
const SFX_SLOT_MIN_COOLDOWN_SEC: float = 0.04
const SFX_SLOT_MAX_COOLDOWN_SEC: float = 0.08

const BGM_PATHS: Dictionary = {
	"camp": "res://assets/audio/bgm/camp-temple.ogg",
	"battle": "res://assets/audio/bgm/bridge-battle.ogg",
}

const BOSS_AUDIO_PATH: String = "res://data/boss_audio.json"
const BOSS_AUDIO_DEFAULT_BUS: String = "SFX"
const BOSS_AUDIO_JITTER: float = 0.06
const BOSS_SFX_LOG_MAX: int = 128

var _boss_audio_cache: Dictionary = {}
var _boss_audio_loaded: bool = false
var boss_slot_log: Array = []
var last_boss_slot_log: Dictionary = {}
var boss_slot_call_count: int = 0
var boss_slot_missing_count: int = 0
var _sfx_config_cache: Dictionary = {}
var _sfx_config_loaded: bool = false
var sfx_slot_log: Array = []
var last_sfx_slot_log: Dictionary = {}
var sfx_slot_call_count: int = 0
var sfx_slot_missing_count: int = 0
var sfx_slot_cooldown_skip_count: int = 0
var _sfx_slot_last_ms: Dictionary = {}

const SFX_POOLS: Dictionary = {
	"swing_light": [
		"res://assets/audio/sfx/swing-light-1.ogg",
		"res://assets/audio/sfx/swing-light-2.ogg",
		"res://assets/audio/sfx/swing-light-3.ogg",
		"res://assets/audio/sfx/swing-light-4.ogg",
	],
	"swing_heavy": [
		"res://assets/audio/sfx/swing-heavy-1.ogg",
		"res://assets/audio/sfx/swing-heavy-2.ogg",
		"res://assets/audio/sfx/swing-heavy-3.ogg",
		"res://assets/audio/sfx/swing-heavy-4.ogg",
	],
	"swing_charge": [
		"res://assets/audio/sfx/swing-charge-1.ogg",
		"res://assets/audio/sfx/swing-charge-2.ogg",
		"res://assets/audio/sfx/swing-charge-3.ogg",
		"res://assets/audio/sfx/swing-charge-4.ogg",
	],
	"hit_flesh": [
		"res://assets/audio/sfx/hit-flesh-1.ogg",
		"res://assets/audio/sfx/hit-flesh-2.ogg",
		"res://assets/audio/sfx/hit-flesh-3.ogg",
		"res://assets/audio/sfx/hit-flesh-4.ogg",
	],
	"hit_crit_metal": [
		"res://assets/audio/sfx/hit-crit-metal-1.ogg",
		"res://assets/audio/sfx/hit-crit-metal-2.ogg",
		"res://assets/audio/sfx/hit-crit-metal-3.ogg",
		"res://assets/audio/sfx/hit-crit-metal-4.ogg",
	],
	"hit_poise_break": [
		"res://assets/audio/sfx/hit-poise-break-1.ogg",
		"res://assets/audio/sfx/hit-poise-break-2.ogg",
		"res://assets/audio/sfx/hit-poise-break-3.ogg",
		"res://assets/audio/sfx/hit-poise-break-4.ogg",
	],
	"execute_ink": [
		"res://assets/audio/sfx/execute-ink-whoosh-1.ogg",
		"res://assets/audio/sfx/execute-ink-whoosh-2.ogg",
		"res://assets/audio/sfx/execute-ink-whoosh-3.ogg",
		"res://assets/audio/sfx/execute-ink-whoosh-4.ogg",
	],
	"dash_whoosh": [
		"res://assets/audio/sfx/dash-whoosh-1.ogg",
		"res://assets/audio/sfx/dash-whoosh-2.ogg",
		"res://assets/audio/sfx/dash-whoosh-3.ogg",
		"res://assets/audio/sfx/dash-whoosh-4.ogg",
	],
	"step_stone": [
		"res://assets/audio/sfx/step-stone-1.ogg",
		"res://assets/audio/sfx/step-stone-2.ogg",
		"res://assets/audio/sfx/step-stone-3.ogg",
		"res://assets/audio/sfx/step-stone-4.ogg",
	],
	"jump_cloth": [
		"res://assets/audio/sfx/jump-cloth-1.ogg",
		"res://assets/audio/sfx/jump-cloth-2.ogg",
		"res://assets/audio/sfx/jump-cloth-3.ogg",
		"res://assets/audio/sfx/jump-cloth-4.ogg",
	],
	"land_stone": [
		"res://assets/audio/sfx/land-stone-1.ogg",
		"res://assets/audio/sfx/land-stone-2.ogg",
		"res://assets/audio/sfx/land-stone-3.ogg",
		"res://assets/audio/sfx/land-stone-4.ogg",
	],
	"player_hurt": [
		"res://assets/audio/sfx/player-hurt-1.ogg",
		"res://assets/audio/sfx/player-hurt-2.ogg",
		"res://assets/audio/sfx/player-hurt-3.ogg",
		"res://assets/audio/sfx/player-hurt-4.ogg",
	],
	"ui_click": [
		"res://assets/audio/sfx/ui-click-1.ogg",
		"res://assets/audio/sfx/ui-click-2.ogg",
		"res://assets/audio/sfx/ui-click-3.ogg",
		"res://assets/audio/sfx/ui-click-4.ogg",
	],
	"ui_equip": [
		"res://assets/audio/sfx/ui-equip-1.ogg",
		"res://assets/audio/sfx/ui-equip-2.ogg",
		"res://assets/audio/sfx/ui-equip-3.ogg",
		"res://assets/audio/sfx/ui-equip-4.ogg",
	],
	"ui_unequip": [
		"res://assets/audio/sfx/ui-unequip-1.ogg",
		"res://assets/audio/sfx/ui-unequip-2.ogg",
		"res://assets/audio/sfx/ui-unequip-3.ogg",
		"res://assets/audio/sfx/ui-unequip-4.ogg",
	],
	# ---- V7.3 新增 6 池真实 CC0 录音（详见 assets/audio/CREDITS.md 与 artifacts/audio-v73/）----
	"parry_clang": [
		"res://assets/audio/sfx/parry-clang-1.ogg",
		"res://assets/audio/sfx/parry-clang-2.ogg",
		"res://assets/audio/sfx/parry-clang-3.ogg",
		"res://assets/audio/sfx/parry-clang-4.ogg",
	],
	"hit_heavy_thud": [
		"res://assets/audio/sfx/hit-heavy-thud-1.ogg",
		"res://assets/audio/sfx/hit-heavy-thud-2.ogg",
		"res://assets/audio/sfx/hit-heavy-thud-3.ogg",
		"res://assets/audio/sfx/hit-heavy-thud-4.ogg",
	],
	"guard_block": [
		"res://assets/audio/sfx/guard-block-1.ogg",
		"res://assets/audio/sfx/guard-block-2.ogg",
		"res://assets/audio/sfx/guard-block-3.ogg",
		"res://assets/audio/sfx/guard-block-4.ogg",
	],
	"gourd_drink": [
		"res://assets/audio/sfx/gourd-drink-1.ogg",
		"res://assets/audio/sfx/gourd-drink-2.ogg",
		"res://assets/audio/sfx/gourd-drink-3.ogg",
		"res://assets/audio/sfx/gourd-drink-4.ogg",
	],
	"level_up_gong": [
		"res://assets/audio/sfx/level-up-gong-1.ogg",
		"res://assets/audio/sfx/level-up-gong-2.ogg",
		"res://assets/audio/sfx/level-up-gong-3.ogg",
		"res://assets/audio/sfx/level-up-gong-4.ogg",
	],
	"red_glint_warn": [
		"res://assets/audio/sfx/red-glint-warn-1.ogg",
		"res://assets/audio/sfx/red-glint-warn-2.ogg",
		"res://assets/audio/sfx/red-glint-warn-3.ogg",
		"res://assets/audio/sfx/red-glint-warn-4.ogg",
	],
}

## 部分提示类音效冷却（毫秒），避免敌人连续前摇刷屏
const POOL_COOLDOWNS: Dictionary = {
	"red_glint_warn": 520,
	"ui_click": 42,
	"ui_equip": 55,
	"step_stone": 95,
	"execute_ink": 70,
}
const SFX_LOG_MAX: int = 128
const BGM_DUCK_DEFAULT_DB: float = -5.5
const BGM_DUCK_DEFAULT_RECOVER: float = 0.18
const BGM_DUCK_ATTACK_DB_PER_SEC: float = 160.0
const BGM_DUCK_RECOVER_DB_PER_SEC: float = 38.0
## V8.3 时停 BGM 低通 + 压低参数
const TIME_STOP_BGM_LOWPASS_HZ: float = 900.0
const TIME_STOP_BGM_LOWPASS_OPEN_HZ: float = 20500.0
const TIME_STOP_BGM_LOWPASS_IN_SEC: float = 0.12
const TIME_STOP_BGM_LOWPASS_OUT_SEC: float = 0.24
const TIME_STOP_BGM_GAIN_DB: float = -4.5

var master_volume: float = 0.9
var bgm_volume: float = 0.42
var sfx_volume: float = 0.92
var muted: bool = false

var _bgm_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _stream_cache: Dictionary = {}
var _last_pool_idx: Dictionary = {}
var _current_bgm_key: String = ""
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

# V7.3 动态混音 / 调试记录（dev 与单测可读）
var sfx_log: Array = []
var last_sfx_log: Dictionary = {}
var _pool_last_ms: Dictionary = {}
var _layered_count: int = 0
var _limiter_added_count: int = 0
var bgm_duck_current_db: float = 0.0
var bgm_duck_target_db: float = 0.0
var bgm_duck_hold_timer: float = 0.0
var bgm_duck_recover_delay: float = BGM_DUCK_DEFAULT_RECOVER
var bgm_duck_requested_db: float = BGM_DUCK_DEFAULT_DB
var bgm_duck_total_count: int = 0
var _time_stop_audio_active: bool = false
var _bgm_lowpass_effect: AudioEffectLowPassFilter = null
var _bgm_lowpass_cutoff_hz: float = 20500.0
var _bgm_time_stop_gain_db: float = 0.0
var _bgm_lowpass_was_added: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_ensure_buses()
	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BgmPlayer"
	_bgm_player.bus = &"BGM"
	add_child(_bgm_player)

	for i in range(SFX_PLAYER_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SfxPlayer_%d" % i
		player.bus = &"SFX"
		add_child(player)
		_sfx_players.append(player)

	_load_settings()
	_apply_bus_volumes()


var _audio_real_last_ms: int = 0

func _process(_delta: float) -> void:
	# V9.7 动态混音按真实单调时钟推进（time_scale=0.0 时停/顿帧期间仍保持 BGM 低通/压低与回弹节奏）
	var now_ms: int = Time.get_ticks_msec()
	if _audio_real_last_ms <= 0:
		_audio_real_last_ms = now_ms
	var rdt: float = clampf(float(now_ms - _audio_real_last_ms) / 1000.0, 0.0, 0.05)
	_audio_real_last_ms = now_ms
	_process_time_stop_fx(rdt)
	if bgm_duck_hold_timer <= 0.0 and is_equal_approx(bgm_duck_current_db, 0.0) and is_equal_approx(bgm_duck_target_db, 0.0):
		return
	if bgm_duck_hold_timer > 0.0:
		bgm_duck_hold_timer = maxf(0.0, bgm_duck_hold_timer - rdt)
		bgm_duck_target_db = bgm_duck_requested_db
	else:
		bgm_duck_target_db = 0.0
	var prev: float = bgm_duck_current_db
	if bgm_duck_target_db < bgm_duck_current_db:
		bgm_duck_current_db = move_toward(bgm_duck_current_db, bgm_duck_target_db, BGM_DUCK_ATTACK_DB_PER_SEC * rdt)
	else:
		bgm_duck_current_db = move_toward(bgm_duck_current_db, bgm_duck_target_db, BGM_DUCK_RECOVER_DB_PER_SEC * rdt)
	if not is_equal_approx(prev, bgm_duck_current_db):
		_apply_bus_volumes()
	if bgm_duck_hold_timer <= 0.0 and absf(bgm_duck_current_db) < 0.01:
		bgm_duck_current_db = 0.0
		bgm_duck_target_db = 0.0
		_apply_bus_volumes()


func set_time_stop_audio_active(active: bool) -> void:
	if _time_stop_audio_active == active:
		return
	_time_stop_audio_active = active
	if active:
		_ensure_bgm_lowpass_effect()


func _ensure_bgm_lowpass_effect() -> void:
	if _bgm_lowpass_effect != null:
		return
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	if bgm_idx < 0:
		return
	var eff: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
	eff.cutoff_hz = _bgm_lowpass_cutoff_hz
	eff.resonance = 0.55
	AudioServer.add_bus_effect(bgm_idx, eff)
	_bgm_lowpass_effect = eff
	_bgm_lowpass_was_added = true


func _process_time_stop_fx(rdt: float) -> void:
	if _bgm_lowpass_effect == null and not _time_stop_audio_active:
		if _bgm_time_stop_gain_db != 0.0:
			_bgm_time_stop_gain_db = 0.0
			_apply_bus_volumes()
		return
	if _time_stop_audio_active and _bgm_lowpass_effect == null:
		_ensure_bgm_lowpass_effect()
	var target_cutoff: float = TIME_STOP_BGM_LOWPASS_HZ if _time_stop_audio_active else TIME_STOP_BGM_LOWPASS_OPEN_HZ
	var rate: float = (TIME_STOP_BGM_LOWPASS_OPEN_HZ - TIME_STOP_BGM_LOWPASS_HZ) / maxf(0.01, TIME_STOP_BGM_LOWPASS_IN_SEC if _time_stop_audio_active else TIME_STOP_BGM_LOWPASS_OUT_SEC)
	_bgm_lowpass_cutoff_hz = move_toward(_bgm_lowpass_cutoff_hz, target_cutoff, rate * rdt)
	var target_gain: float = TIME_STOP_BGM_GAIN_DB if _time_stop_audio_active else 0.0
	var prev_gain: float = _bgm_time_stop_gain_db
	_bgm_time_stop_gain_db = move_toward(_bgm_time_stop_gain_db, target_gain, 80.0 * rdt)
	if _bgm_lowpass_effect != null:
		_bgm_lowpass_effect.cutoff_hz = clampf(_bgm_lowpass_cutoff_hz, 80.0, TIME_STOP_BGM_LOWPASS_OPEN_HZ)
	if not _time_stop_audio_active and _bgm_lowpass_cutoff_hz >= TIME_STOP_BGM_LOWPASS_OPEN_HZ - 25.0:
		_bgm_lowpass_cutoff_hz = TIME_STOP_BGM_LOWPASS_OPEN_HZ
		_bgm_time_stop_gain_db = 0.0
		_remove_bgm_lowpass_effect()
		_apply_bus_volumes()
		return
	if not is_equal_approx(prev_gain, _bgm_time_stop_gain_db):
		_apply_bus_volumes()


func _remove_bgm_lowpass_effect() -> void:
	if _bgm_lowpass_effect == null:
		return
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	if bgm_idx >= 0:
		for i in range(AudioServer.get_bus_effect_count(bgm_idx) - 1, -1, -1):
			if AudioServer.get_bus_effect(bgm_idx, i) == _bgm_lowpass_effect:
				AudioServer.remove_bus_effect(bgm_idx, i)
				break
	_bgm_lowpass_effect = null
	_bgm_lowpass_was_added = false


func is_time_stop_bgm_lowpass_active() -> bool:
	return _bgm_lowpass_effect != null and _bgm_lowpass_cutoff_hz < 1600.0


func has_time_stop_lowpass_effect() -> bool:
	return _bgm_lowpass_effect != null


func get_bgm_lowpass_cutoff_hz() -> float:
	return _bgm_lowpass_cutoff_hz if _bgm_lowpass_effect != null else TIME_STOP_BGM_LOWPASS_OPEN_HZ


func get_time_stop_bgm_gain_db() -> float:
	return _bgm_time_stop_gain_db


func _exit_tree() -> void:
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for p in _sfx_players:
		if p != null:
			p.stop()
			p.stream = null
	_stream_cache.clear()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("mute") and not event.is_echo():
		toggle_mute()


func _ensure_buses() -> void:
	_ensure_named_bus(&"Master", &"")
	_ensure_named_bus(&"BGM", &"Master")
	_ensure_named_bus(&"SFX", &"Master")
	_ensure_named_bus(&"UI", &"Master")
	_ensure_named_bus(&"Ambience", &"Master")
	_ensure_sfx_limiter()


func _ensure_named_bus(bus_name: StringName, send_name: StringName) -> int:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, bus_name)
	if not send_name.is_empty() and String(send_name) != String(bus_name):
		AudioServer.set_bus_send(idx, send_name)
	return idx


## V8.2 五总线验收辅助
func has_required_buses() -> bool:
	for bn in [&"Master", &"BGM", &"SFX", &"UI", &"Ambience"]:
		if AudioServer.get_bus_index(bn) < 0:
			return false
	return true


## SFX 总线挂 Godot 原生 AudioEffectLimiter（幂等：不重复叠加）
func _ensure_sfx_limiter() -> void:
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	if sfx_idx < 0:
		return
	for i in range(AudioServer.get_bus_effect_count(sfx_idx)):
		if AudioServer.get_bus_effect(sfx_idx, i) is AudioEffectLimiter:
			return
	var limiter: AudioEffectLimiter = AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -3.5
	limiter.soft_clip_db = 1.5
	limiter.soft_clip_ratio = 8.0
	AudioServer.add_bus_effect(sfx_idx, limiter)
	_limiter_added_count += 1


func has_sfx_limiter() -> bool:
	return get_sfx_limiter() != null


func get_sfx_limiter() -> AudioEffectLimiter:
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	if sfx_idx < 0:
		return null
	for i in range(AudioServer.get_bus_effect_count(sfx_idx)):
		var eff: AudioEffect = AudioServer.get_bus_effect(sfx_idx, i)
		if eff is AudioEffectLimiter:
			return eff as AudioEffectLimiter
	return null


func _get_cached_stream(res_path: String) -> AudioStream:
	if _stream_cache.has(res_path):
		return _stream_cache[res_path] as AudioStream
	if not ResourceLoader.exists(res_path):
		return null
	var stream: Resource = ResourceLoader.load(res_path)
	if stream is AudioStream:
		_stream_cache[res_path] = stream
		return stream as AudioStream
	return null


func play_bgm(bgm_key: String) -> void:
	if "--sfx-only" in OS.get_cmdline_user_args():
		return
	# Headless 无音频输出环境直接跳过播放，避免退出时残留音频流播放实例
	if DisplayServer.get_name() == "headless":
		_current_bgm_key = bgm_key
		return
	if bgm_key == _current_bgm_key and _bgm_player.playing:
		return
	var path: String = str(BGM_PATHS.get(bgm_key, ""))
	if path.is_empty():
		return
	var stream: AudioStream = _get_cached_stream(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_current_bgm_key = bgm_key
	_bgm_player.stream = stream
	_bgm_player.volume_db = -18.0
	_bgm_player.play()
	var tw: Tween = create_tween()
	tw.tween_property(_bgm_player, "volume_db", 0.0, 0.55)


func play_sfx(pool: String, pitch_jitter: float = 0.06, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	# 兼容旧签名：前 3 个参数保持不变；第 4 个可选 pitch_scale 供普攻连段音高递增等使用
	if not SFX_POOLS.has(pool):
		return
	if _is_pool_on_cooldown(pool):
		_record_sfx(pool, -1, "", pitch_scale, volume_db, pitch_jitter, false, 0, "cooldown_skip", pitch_scale)
		return
	var chosen_idx: int = _pick_variant_index(pool)
	if chosen_idx < 0:
		return
	var player_pitch: float = clampf(pitch_scale + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.72, 1.6)
	_record_sfx(pool, chosen_idx, str((SFX_POOLS[pool] as Array)[chosen_idx]), player_pitch, volume_db, pitch_jitter, false, 0, "", pitch_scale)
	_record_pool_ms(pool)
	if muted or DisplayServer.get_name() == "headless":
		return
	_play_on_pool(pool, chosen_idx, player_pitch, volume_db)


func _pick_variant_index(pool: String) -> int:
	if not SFX_POOLS.has(pool):
		return -1
	var paths: Array = SFX_POOLS[pool]
	if paths.is_empty():
		return -1
	var count: int = paths.size()
	var chosen_idx: int = _rng.randi_range(0, count - 1)
	if count > 1 and int(_last_pool_idx.get(pool, -1)) == chosen_idx:
		chosen_idx = (chosen_idx + 1 + _rng.randi_range(0, count - 2)) % count
	_last_pool_idx[pool] = chosen_idx
	return chosen_idx


func _acquire_sfx_player() -> AudioStreamPlayer:
	# 池空闲优先（不打断正在播放的多轨/连击层），全忙时按游标轮转复用，永不越界（固定 12 路）
	if _sfx_players.is_empty():
		return null
	for i in range(_sfx_players.size()):
		var idx: int = (_sfx_cursor + i) % _sfx_players.size()
		var p: AudioStreamPlayer = _sfx_players[idx]
		if p != null and not p.playing:
			_sfx_cursor = (idx + 1) % _sfx_players.size()
			return p
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor % _sfx_players.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	return player


func _play_on_pool(pool: String, chosen_idx: int, pitch_val: float, volume_db: float) -> bool:
	if not SFX_POOLS.has(pool):
		return false
	var paths: Array = SFX_POOLS[pool]
	if chosen_idx < 0 or chosen_idx >= paths.size():
		return false
	var stream: AudioStream = _get_cached_stream(str(paths[chosen_idx]))
	if stream == null:
		return false
	var player: AudioStreamPlayer = _acquire_sfx_player()
	if player == null:
		return false
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(pitch_val, 0.6, 1.8)
	player.play()
	return true


## 多轨错峰叠加播放（常用 0~22ms，允许 0~250ms）：
## layers 每层：{pool, delay_ms, volume_db, pitch_scale, pitch_jitter}
## 例：瞬态金属声 + 低频躯体闷响 + 尾音错峰叠加。返回是否有合法层。
func play_layered_sfx(layers: Array) -> bool:
	if layers.is_empty():
		return false
	var any_valid: bool = false
	var entries: Array = []
	for i in range(layers.size()):
		var raw: Variant = layers[i]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var layer: Dictionary = raw as Dictionary
		var pool: String = str(layer.get("pool", ""))
		if not SFX_POOLS.has(pool):
			continue
		any_valid = true
		var delay_ms: int = clampi(int(layer.get("delay_ms", 0)), 0, 250)
		if _is_pool_on_cooldown(pool):
			_record_sfx(pool, -1, "", float(layer.get("pitch_scale", 1.0)), float(layer.get("volume_db", 0.0)), float(layer.get("pitch_jitter", 0.05)), true, delay_ms, "cooldown_skip", float(layer.get("pitch_scale", 1.0)))
			continue
		var chosen_idx: int = _pick_variant_index(pool)
		if chosen_idx < 0:
			continue
		var jitter: float = clampf(float(layer.get("pitch_jitter", 0.05)), 0.0, 0.3)
		var base_pitch: float = clampf(float(layer.get("pitch_scale", 1.0)), 0.5, 1.7)
		var pitch_val: float = clampf(base_pitch + _rng.randf_range(-jitter, jitter), 0.72, 1.6)
		var vol: float = float(layer.get("volume_db", 0.0))
		_record_sfx(pool, chosen_idx, str((SFX_POOLS[pool] as Array)[chosen_idx]), pitch_val, vol, jitter, true, delay_ms, "", base_pitch)
		_record_pool_ms(pool)
		entries.append({"pool": pool, "idx": chosen_idx, "pitch": pitch_val, "vol": vol, "delay_ms": delay_ms})
	_layered_count += 1
	if entries.is_empty():
		return false
	if muted or DisplayServer.get_name() == "headless":
		return any_valid
	for e in entries:
		var d_ms: int = int((e as Dictionary).get("delay_ms", 0))
		var pool2: String = str((e as Dictionary)["pool"])
		var idx2: int = int((e as Dictionary)["idx"])
		var pitch2: float = float((e as Dictionary)["pitch"])
		var vol2: float = float((e as Dictionary)["vol"])
		if d_ms <= 0:
			_play_on_pool(pool2, idx2, pitch2, vol2)
		else:
			var timer: SceneTreeTimer = get_tree().create_timer(float(d_ms) / 1000.0, true, false, true)
			timer.timeout.connect(func() -> void:
				if is_inside_tree():
					_play_on_pool(pool2, idx2, pitch2, vol2)
			)
	return any_valid


func _is_pool_on_cooldown(pool: String) -> bool:
	if not POOL_COOLDOWNS.has(pool):
		return false
	var cd_ms: int = int(POOL_COOLDOWNS[pool])
	if cd_ms <= 0:
		return false
	if _pool_last_ms.has(pool) and Time.get_ticks_msec() - int(_pool_last_ms[pool]) < cd_ms:
		return true
	return false


func _record_pool_ms(pool: String) -> void:
	if POOL_COOLDOWNS.has(pool):
		_pool_last_ms[pool] = Time.get_ticks_msec()


func _record_sfx(pool: String, variant: int, path: String, pitch_val: float, vol: float, jitter: float, layered: bool, delay_ms: int, note: String, pitch_base: float = 1.0) -> void:
	var entry: Dictionary = {
		"pool": pool,
		"variant": variant,
		"path": path,
		"pitch_scale": pitch_val,
		"pitch_base": pitch_base,
		"volume_db": vol,
		"pitch_jitter": jitter,
		"layered": layered,
		"delay_ms": delay_ms,
		"note": note,
		"time_ms": Time.get_ticks_msec(),
	}
	last_sfx_log = entry
	sfx_log.append(entry)
	if sfx_log.size() > SFX_LOG_MAX:
		sfx_log = sfx_log.slice(sfx_log.size() - SFX_LOG_MAX)


func get_last_sfx_log() -> Dictionary:
	return last_sfx_log.duplicate(true)


func get_sfx_log() -> Array:
	return sfx_log.duplicate(true)


func clear_sfx_log() -> void:
	sfx_log.clear()
	last_sfx_log = {}


func get_sfx_logs_for_pool(pool: String) -> Array:
	var out: Array = []
	for e in sfx_log:
		if str((e as Dictionary).get("pool", "")) == pool:
			out.append((e as Dictionary).duplicate(true))
	return out


func get_sfx_player_count() -> int:
	return _sfx_players.size()


func get_layered_count() -> int:
	return _layered_count


## 动态 BGM Ducking：把 BGM 总线瞬时压低 duck_db，保持 recover_delay 后平滑回弹；
## 不修改用户手动设置的 bgm_volume；无 BGM 播放时也安全（仅调整总线电平）。
func duck_bgm(duck_db: float = BGM_DUCK_DEFAULT_DB, recover_delay: float = BGM_DUCK_DEFAULT_RECOVER) -> void:
	bgm_duck_requested_db = clampf(duck_db, -18.0, 0.0)
	bgm_duck_recover_delay = maxf(0.0, recover_delay)
	bgm_duck_hold_timer = maxf(bgm_duck_hold_timer, bgm_duck_recover_delay)
	bgm_duck_target_db = bgm_duck_requested_db
	bgm_duck_current_db = minf(bgm_duck_current_db, bgm_duck_requested_db)
	bgm_duck_total_count += 1
	_apply_bus_volumes()


func get_bgm_duck_state() -> Dictionary:
	return {
		"current_db": bgm_duck_current_db,
		"target_db": bgm_duck_target_db,
		"hold_timer": bgm_duck_hold_timer,
		"requested_db": bgm_duck_requested_db,
		"recover_delay": bgm_duck_recover_delay,
		"count": bgm_duck_total_count,
		"active": bgm_duck_hold_timer > 0.0 or absf(bgm_duck_current_db) > 0.05,
	}


func get_bgm_bus_volume_db() -> float:
	var idx: int = AudioServer.get_bus_index(&"BGM")
	if idx < 0:
		return 0.0
	return AudioServer.get_bus_volume_db(idx)


func get_sfx_bus_volume_db() -> float:
	var idx: int = AudioServer.get_bus_index(&"SFX")
	if idx < 0:
		return 0.0
	return AudioServer.get_bus_volume_db(idx)


func set_volumes(master_val: float, bgm_val: float, sfx_val: float) -> void:
	master_volume = clampf(master_val, 0.0, 1.0)
	bgm_volume = clampf(bgm_val, 0.0, 1.0)
	sfx_volume = clampf(sfx_val, 0.0, 1.0)
	_apply_bus_volumes()
	_save_settings()


func toggle_mute() -> void:
	muted = not muted
	_apply_bus_volumes()
	_save_settings()
	GameState.toast_requested.emit("音效：已静音" if muted else "音效：已恢复")


func _apply_bus_volumes() -> void:
	var master_idx: int = AudioServer.get_bus_index(&"Master")
	var bgm_idx: int = AudioServer.get_bus_index(&"BGM")
	var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
	var ui_idx: int = AudioServer.get_bus_index(&"UI")
	var amb_idx: int = AudioServer.get_bus_index(&"Ambience")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.0001, master_volume)))
	if bgm_idx >= 0:
		# BGM 默认再压低 -8dB 做阴暮氛围垫底，突出冷兵器 SFX 打击感；叠加动态 ducking 偏移（不改用户设定）
		AudioServer.set_bus_volume_db(bgm_idx, linear_to_db(maxf(0.0001, bgm_volume)) - 8.0 + bgm_duck_current_db + _bgm_time_stop_gain_db)
	if sfx_idx >= 0:
		# Leave headroom for coincident parry transients and codec interpolation.
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.0001, sfx_volume)) - 3.0)
	if ui_idx >= 0:
		AudioServer.set_bus_volume_db(ui_idx, linear_to_db(maxf(0.0001, sfx_volume)) - 2.0)
	if amb_idx >= 0:
		AudioServer.set_bus_volume_db(amb_idx, linear_to_db(maxf(0.0001, bgm_volume)) - 6.0 + bgm_duck_current_db * 0.5)



# ==================== V8 Boss 音频外置配置表（data/boss_audio.json） ====================

func _ensure_boss_audio() -> void:
	if _boss_audio_loaded:
		return
	_boss_audio_loaded = true
	_boss_audio_cache.clear()
	if not FileAccess.file_exists(BOSS_AUDIO_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOSS_AUDIO_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_boss_audio_cache = parsed as Dictionary


func reload_boss_audio() -> Dictionary:
	_boss_audio_loaded = false
	_ensure_boss_audio()
	return _boss_audio_cache.duplicate(true)


func get_boss_audio_data() -> Dictionary:
	_ensure_boss_audio()
	return _boss_audio_cache.duplicate(true)


func get_boss_audio_slot_def(boss_id: String, slot: String) -> Dictionary:
	_ensure_boss_audio()
	var bosses: Dictionary = _boss_audio_cache.get("bosses", {}) as Dictionary
	var bdef: Dictionary = bosses.get(boss_id, {}) as Dictionary
	if bdef.is_empty():
		return {}
	var slots: Dictionary = bdef.get("slots", {}) as Dictionary
	return (slots.get(slot, {}) as Dictionary).duplicate(true)


func get_boss_audio_slots(boss_id: String) -> Dictionary:
	_ensure_boss_audio()
	var bosses: Dictionary = _boss_audio_cache.get("bosses", {}) as Dictionary
	var bdef: Dictionary = bosses.get(boss_id, {}) as Dictionary
	return (bdef.get("slots", {}) as Dictionary).duplicate(true)


func get_boss_ids() -> Array[String]:
	_ensure_boss_audio()
	var out: Array[String] = []
	for k in (_boss_audio_cache.get("bosses", {}) as Dictionary).keys():
		out.append(str(k))
	return out


func get_boss_slot_log() -> Array:
	return boss_slot_log.duplicate(true)


func get_last_boss_slot_log() -> Dictionary:
	return last_boss_slot_log.duplicate(true)


func clear_boss_slot_log() -> void:
	boss_slot_log.clear()
	last_boss_slot_log = {}
	boss_slot_call_count = 0
	boss_slot_missing_count = 0


## 按外置配置播放 Boss 槽位（boss_id + slot）：
## - 读取 data/boss_audio.json 中 paths（多轨叠层）/ pitch_min~pitch_max / volume_db / bus；
## - 空槽 / 缺文件静默降级（不合成、不报错、不崩）；
## - 全部播放参数写入 boss_slot_log 供验收读取。
func play_boss_slot(boss_id: String, slot: String, extra: Dictionary = {}) -> bool:
	var def: Dictionary = get_boss_audio_slot_def(boss_id, slot)
	boss_slot_call_count += 1
	var log_entry: Dictionary = {
		"boss_id": boss_id,
		"slot": slot,
		"time_ms": Time.get_ticks_msec(),
		"loaded": false,
		"missing": true,
		"reason": "",
		"paths": [],
		"tracks": [],
		"pitch_min": float(def.get("pitch_min", 0.55)),
		"pitch_max": float(def.get("pitch_max", 0.75)),
		"volume_db": float(def.get("volume_db", 0.0)) + float(extra.get("volume_db", 0.0)),
		"bus": str(def.get("bus", BOSS_AUDIO_DEFAULT_BUS)),
		"trim_start_sec": float(def.get("trim_start_sec", 0.0)),
		"duck_bgm_db": float(def.get("duck_bgm_db", 0.0)),
		"duck_triggered": false,
		"source": str(def.get("source", "")),
	}
	if def.is_empty():
		log_entry["reason"] = "missing_slot_config"
		_finalize_boss_log(log_entry)
		return false
	var paths_raw: Array = def.get("paths", []) as Array
	if paths_raw.is_empty():
		boss_slot_missing_count += 1
		log_entry["reason"] = str(def.get("todo", "empty_slot_todo"))
		_finalize_boss_log(log_entry)
		return false
	var pmin: float = clampf(float(def.get("pitch_min", 0.55)), 0.1, 2.0)
	var pmax: float = clampf(float(def.get("pitch_max", 0.75)), pmin, 2.0)
	var bus_name: String = str(def.get("bus", BOSS_AUDIO_DEFAULT_BUS))
	if bus_name.is_empty():
		bus_name = BOSS_AUDIO_DEFAULT_BUS
	var bus_idx: int = AudioServer.get_bus_index(bus_name)
	if bus_idx < 0:
		bus_name = BOSS_AUDIO_DEFAULT_BUS
		bus_idx = AudioServer.get_bus_index(bus_name)
	var vol_base: float = float(def.get("volume_db", 0.0)) + float(extra.get("volume_db", 0.0))
	var loaded_any: bool = false
	var any_missing: bool = false
	for i in range(paths_raw.size()):
		var path: String = str(paths_raw[i])
		var base_pitch: float = _rng.randf_range(pmin, pmax)
		var jittered: float = base_pitch * (1.0 + _rng.randf_range(-BOSS_AUDIO_JITTER, BOSS_AUDIO_JITTER))
		var final_pitch: float = clampf(jittered, pmin, pmax)
		var track: Dictionary = {
			"index": i,
			"path": path,
			"pitch_base": base_pitch,
			"pitch_scale": final_pitch,
			"volume_db": vol_base,
			"bus": bus_name,
			"exists": ResourceLoader.exists(path),
			"played": false,
		}
		if not bool(track["exists"]):
			any_missing = true
			(log_entry["paths"] as Array).append(path)
			(log_entry["tracks"] as Array).append(track)
			continue
		loaded_any = true
		(log_entry["paths"] as Array).append(path)
		_record_sfx("boss_slot:%s:%s" % [boss_id, slot], i, path, final_pitch, vol_base, BOSS_AUDIO_JITTER, paths_raw.size() > 1, 0, "boss_slot", base_pitch)
		if not muted and DisplayServer.get_name() != "headless":
			var stream: AudioStream = _get_cached_stream(path)
			if stream != null:
				var player: AudioStreamPlayer = _acquire_sfx_player()
				if player != null:
					player.stream = stream
					player.bus = StringName(bus_name)
					player.volume_db = float(track["volume_db"])
					player.pitch_scale = final_pitch
					player.play()
					track["played"] = true
		else:
			# Headless/静音环境仍按真实播放参数记日志证据
			track["played"] = not muted
		(log_entry["tracks"] as Array).append(track)
	if loaded_any:
		log_entry["loaded"] = true
		log_entry["missing"] = false
		log_entry["reason"] = "ok" if not any_missing else "partial_missing_files"
		var duck_db: float = float(def.get("duck_bgm_db", 0.0))
		if duck_db < 0.0:
			duck_bgm(duck_db, maxf(0.1, float(def.get("duck_hold_sec", 0.9))))
			log_entry["duck_triggered"] = true
		_finalize_boss_log(log_entry)
		return true
	boss_slot_missing_count += 1
	log_entry["missing"] = true
	log_entry["reason"] = "missing_files"
	_finalize_boss_log(log_entry)
	return false


func _finalize_boss_log(entry: Dictionary) -> void:
	last_boss_slot_log = entry
	boss_slot_log.append(entry)
	if boss_slot_log.size() > BOSS_SFX_LOG_MAX:
		boss_slot_log = boss_slot_log.slice(boss_slot_log.size() - BOSS_SFX_LOG_MAX)


# ==================== V8.2 SFX 外置配置表（data/sfx_config.json） ====================

func _ensure_sfx_config() -> void:
	if _sfx_config_loaded:
		return
	_sfx_config_loaded = true
	_sfx_config_cache.clear()
	if not FileAccess.file_exists(SFX_CONFIG_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SFX_CONFIG_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		_sfx_config_cache = parsed as Dictionary


func reload_sfx_config() -> Dictionary:
	_sfx_config_loaded = false
	_ensure_sfx_config()
	return _sfx_config_cache.duplicate(true)


func get_sfx_config_data() -> Dictionary:
	_ensure_sfx_config()
	return _sfx_config_cache.duplicate(true)


func get_sfx_slot_def(slot: String) -> Dictionary:
	_ensure_sfx_config()
	var slots: Dictionary = _sfx_config_cache.get("slots", {}) as Dictionary
	return (slots.get(slot, {}) as Dictionary).duplicate(true)


func get_sfx_slot_ids() -> Array[String]:
	_ensure_sfx_config()
	var out: Array[String] = []
	for k in (_sfx_config_cache.get("slots", {}) as Dictionary).keys():
		out.append(str(k))
	return out


func get_sfx_category_slot(category: String) -> String:
	_ensure_sfx_config()
	var map: Dictionary = _sfx_config_cache.get("skill_category_slots", {}) as Dictionary
	return str(map.get(category, ""))


func get_sfx_defaults() -> Dictionary:
	_ensure_sfx_config()
	return (_sfx_config_cache.get("defaults", {}) as Dictionary).duplicate(true)


func get_sfx_slot_log() -> Array:
	return sfx_slot_log.duplicate(true)


func get_last_sfx_slot_log() -> Dictionary:
	return last_sfx_slot_log.duplicate(true)


func get_sfx_slot_logs_for(slot: String) -> Array:
	var out: Array = []
	for e in sfx_slot_log:
		if str((e as Dictionary).get("slot", "")) == slot:
			out.append((e as Dictionary).duplicate(true))
	return out


func clear_sfx_slot_log() -> void:
	sfx_slot_log.clear()
	last_sfx_slot_log = {}
	sfx_slot_call_count = 0
	sfx_slot_missing_count = 0
	sfx_slot_cooldown_skip_count = 0


func reset_sfx_slot_cooldowns() -> void:
	_sfx_slot_last_ms.clear()


func _finalize_sfx_slot_log(entry: Dictionary) -> void:
	last_sfx_slot_log = entry
	sfx_slot_log.append(entry)
	if sfx_slot_log.size() > SFX_SLOT_LOG_MAX:
		sfx_slot_log = sfx_slot_log.slice(sfx_slot_log.size() - SFX_SLOT_LOG_MAX)


## V8.2 按 sfx_config.json 槽位播放：
## - ±6% pitch jitter / ±1.5dB volume jitter / 0.04~0.08s 同音冷却 / 可选 duck_bgm_db；
## - 缺文件/缺槽静默降级（不合成、不报错）。
func play_sfx_slot(slot: String, extra: Dictionary = {}) -> bool:
	_ensure_sfx_config()
	var defaults: Dictionary = _sfx_config_cache.get("defaults", {}) as Dictionary
	var def: Dictionary = get_sfx_slot_def(slot)
	sfx_slot_call_count += 1
	var log_entry: Dictionary = {
		"slot": slot,
		"time_ms": Time.get_ticks_msec(),
		"loaded": false,
		"missing": true,
		"reason": "",
		"path": "",
		"paths": [],
		"pitch_min": 1.0,
		"pitch_max": 1.0,
		"pitch_base": 1.0,
		"pitch_scale": 1.0,
		"pitch_mult": 1.0,
		"pitch_jitter": clampf(float(defaults.get("pitch_jitter", SFX_CONFIG_DEFAULT_JITTER)), 0.0, 0.3),
		"volume_base_db": 0.0,
		"volume_jitter_db": clampf(float(defaults.get("volume_jitter_db", SFX_CONFIG_DEFAULT_VOL_JITTER_DB)), 0.0, 6.0),
		"volume_delta_db": 0.0,
		"volume_db": 0.0,
		"bus": str(defaults.get("default_bus", "SFX")),
		"min_interval_sec": clampf(float(defaults.get("min_interval_sec", SFX_CONFIG_DEFAULT_MIN_INTERVAL)), SFX_SLOT_MIN_COOLDOWN_SEC, SFX_SLOT_MAX_COOLDOWN_SEC),
		"cooldown_skip": false,
		"played": false,
		"duck_bgm_db": 0.0,
		"duck_triggered": false,
		"trim_start_sec": 0.0,
		"status": "",
		"source": {},
	}
	if def.is_empty():
		log_entry["reason"] = "missing_slot_config"
		_finalize_sfx_slot_log(log_entry)
		return false
	var raw_paths: Array = []
	if typeof(def.get("paths")) == TYPE_ARRAY:
		raw_paths = (def.get("paths") as Array).duplicate()
	if raw_paths.is_empty() and def.has("path"):
		raw_paths = [str(def.get("path", ""))]
	var pmin: float = clampf(float(def.get("pitch_min", 1.0)), 0.1, 2.0)
	var pmax: float = clampf(float(def.get("pitch_max", pmin)), pmin, 2.0)
	var jitter_amount: float = clampf(float(def.get("pitch_jitter", log_entry["pitch_jitter"])), 0.0, 0.3)
	var vol_base: float = float(def.get("volume_db", 0.0)) + float(extra.get("volume_db", 0.0))
	var vol_jitter_cfg: float = clampf(float(def.get("volume_jitter_db", log_entry["volume_jitter_db"])), 0.0, 6.0)
	var cd_sec: float = clampf(float(def.get("min_interval_sec", log_entry["min_interval_sec"])), SFX_SLOT_MIN_COOLDOWN_SEC, SFX_SLOT_MAX_COOLDOWN_SEC)
	log_entry["paths"] = raw_paths.duplicate()
	log_entry["pitch_min"] = pmin
	log_entry["pitch_max"] = pmax
	log_entry["pitch_jitter"] = jitter_amount
	log_entry["volume_base_db"] = vol_base
	log_entry["volume_jitter_db"] = vol_jitter_cfg
	log_entry["min_interval_sec"] = cd_sec
	log_entry["trim_start_sec"] = float(def.get("trim_start_sec", 0.0))
	log_entry["status"] = str(def.get("status", ""))
	log_entry["source"] = def.get("source", {})
	if raw_paths.is_empty():
		sfx_slot_missing_count += 1
		log_entry["reason"] = str(def.get("todo", "empty_slot"))
		_finalize_sfx_slot_log(log_entry)
		return false
	# 同音防刷屏冷却（0.04~0.08s）
	var cd_ms: int = int(round(cd_sec * 1000.0))
	if _sfx_slot_last_ms.has(slot) and Time.get_ticks_msec() - int(_sfx_slot_last_ms[slot]) < cd_ms:
		sfx_slot_cooldown_skip_count += 1
		log_entry["cooldown_skip"] = true
		log_entry["missing"] = false
		log_entry["reason"] = "cooldown_skip"
		_finalize_sfx_slot_log(log_entry)
		return false
	var chosen_path: String = ""
	for p_v in raw_paths:
		var p: String = str(p_v)
		if ResourceLoader.exists(p) or FileAccess.file_exists(p):
			chosen_path = p
			break
	if chosen_path.is_empty():
		sfx_slot_missing_count += 1
		log_entry["reason"] = "missing_file"
		_finalize_sfx_slot_log(log_entry)
		return false
	var stream: AudioStream = _get_cached_stream(chosen_path)
	if stream == null:
		sfx_slot_missing_count += 1
		log_entry["reason"] = "missing_resource"
		_finalize_sfx_slot_log(log_entry)
		return false
	log_entry["path"] = chosen_path
	# V9.2 槽位可叠加连击音高倍率（0.94/1.00/1.07...），槽位自身 pitch_min/max 负责武器轻重差异
	var pitch_mult: float = clampf(float(extra.get("pitch_mult", 1.0)), 0.5, 2.0)
	var base_pitch: float = clampf(_rng.randf_range(pmin, pmax) * pitch_mult, 0.1, 2.0)
	var jitter_ratio: float = _rng.randf_range(-jitter_amount, jitter_amount)
	var final_pitch: float = clampf(base_pitch * (1.0 + jitter_ratio), 0.1, 2.0)
	var vol_delta: float = _rng.randf_range(-vol_jitter_cfg, vol_jitter_cfg)
	var final_vol: float = clampf(vol_base + vol_delta, -40.0, 12.0)
	log_entry["pitch_base"] = base_pitch
	log_entry["pitch_mult"] = pitch_mult
	log_entry["pitch_scale"] = final_pitch
	log_entry["volume_delta_db"] = vol_delta
	log_entry["volume_db"] = final_vol
	var duck_db: float = float(def.get("duck_bgm_db", 0.0))
	if duck_db < 0.0 and not bool(extra.get("suppress_duck", false)):
		duck_bgm(duck_db, maxf(0.1, float(def.get("duck_hold_sec", 0.9))))
		log_entry["duck_bgm_db"] = duck_db
		log_entry["duck_triggered"] = true
	var bus_name: String = str(def.get("bus", defaults.get("default_bus", "SFX")))
	if bus_name.is_empty() or AudioServer.get_bus_index(StringName(bus_name)) < 0:
		bus_name = "SFX"
	log_entry["bus"] = bus_name
	if muted or DisplayServer.get_name() == "headless":
		log_entry["played"] = not muted
	else:
		var player: AudioStreamPlayer = _acquire_sfx_player()
		if player != null:
			player.stream = stream
			player.bus = StringName(bus_name)
			player.volume_db = final_vol
			player.pitch_scale = final_pitch
			player.play()
			log_entry["played"] = true
	_sfx_slot_last_ms[slot] = Time.get_ticks_msec()
	log_entry["loaded"] = true
	log_entry["missing"] = false
	log_entry["reason"] = "ok"
	_record_sfx("sfx_slot:%s" % slot, 0, chosen_path, final_pitch, final_vol, jitter_amount, false, 0, "sfx_slot", base_pitch)
	_finalize_sfx_slot_log(log_entry)
	return true


## 4 类主动墨技技能音：读取 sfx_config.json 的 skill_category_slots 映射
func play_sfx_slot_for_category(category: String, extra: Dictionary = {}) -> bool:
	var slot: String = get_sfx_category_slot(category)
	if slot.is_empty():
		return false
	return play_sfx_slot(slot, extra)


func _save_settings() -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({
			"master": master_volume,
			"bgm": bgm_volume,
			"sfx": sfx_volume,
			"muted": muted,
		}))
		file.close()


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed as Dictionary
	master_volume = clampf(float(d.get("master", 0.9)), 0.0, 1.0)
	bgm_volume = clampf(float(d.get("bgm", 0.42)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx", 0.92)), 0.0, 1.0)
	muted = bool(d.get("muted", false))
