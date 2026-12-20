extends Node
## 《墨劫》独立 AudioBus 音频管家（Master / BGM / SFX）：
## - BGM 压低作为阴暮氛围垫底，支持平滑淡入淡出与循环；
## - SFX 清晰靠前，支持 play_sfx(pool, pitch_jitter=0.06) 多变体防机械重复；
## - 缺失文件静默降级，绝不报错或播放廉价电子音。

const SETTINGS_PATH: String = "user://inkfall_settings.json"
const SFX_PLAYER_POOL_SIZE: int = 12

const BGM_PATHS: Dictionary = {
	"camp": "res://assets/audio/bgm/camp-temple.ogg",
	"battle": "res://assets/audio/bgm/bridge-battle.ogg",
}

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
		"res://assets/audio/sfx/execute-ink-1.ogg",
		"res://assets/audio/sfx/execute-ink-2.ogg",
		"res://assets/audio/sfx/execute-ink-3.ogg",
		"res://assets/audio/sfx/execute-ink-4.ogg",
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
}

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
	if AudioServer.get_bus_index(&"BGM") == -1:
		AudioServer.add_bus()
		var idx: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, &"BGM")
		AudioServer.set_bus_send(idx, &"Master")
	if AudioServer.get_bus_index(&"SFX") == -1:
		AudioServer.add_bus()
		var idx2: int = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx2, &"SFX")
		AudioServer.set_bus_send(idx2, &"Master")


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


func play_sfx(pool: String, pitch_jitter: float = 0.06, volume_db: float = 0.0) -> void:
	if muted or DisplayServer.get_name() == "headless":
		return
	if not SFX_POOLS.has(pool):
		return
	var paths: Array = SFX_POOLS[pool]
	if paths.is_empty():
		return
	var count: int = paths.size()
	var chosen_idx: int = _rng.randi_range(0, count - 1)
	if count > 1 and int(_last_pool_idx.get(pool, -1)) == chosen_idx:
		chosen_idx = (chosen_idx + 1 + _rng.randi_range(0, count - 2)) % count
	_last_pool_idx[pool] = chosen_idx
	var stream: AudioStream = _get_cached_stream(str(paths[chosen_idx]))
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = clampf(1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter), 0.72, 1.35)
	player.play()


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
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(maxf(0.0001, master_volume)))
	if bgm_idx >= 0:
		# BGM 默认再压低 -8dB 做阴暮氛围垫底，突出冷兵器 SFX 打击感
		AudioServer.set_bus_volume_db(bgm_idx, linear_to_db(maxf(0.0001, bgm_volume)) - 8.0)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(0.0001, sfx_volume)))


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
