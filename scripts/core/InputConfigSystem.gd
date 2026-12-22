extends Node
## 《墨劫》V8 输入配置系统（Autoload，13 动作）：
## - 实时识别键鼠 / 手柄输入设备并切换 last_input_device（带死区防误切），发 input_device_changed；
## - 13 项核心操作 × 键鼠/手柄双列 canonical 绑定（已移除旧蓄力重攻与单键技能；skill_wheel=Q/RT，parry=F/LT，execute=V/Y）；
## - 手柄零冲突默认方案：A 跳 / B 闪 / X 轻击 / LT 格挡弹反 / RT 技能轮盘 / Y 绝墨（按住 RT 时 Y 为上槽墨技） /
##   D-Up 交互 / D-Down 葫芦 / Back 行囊 / Start 暂停 / 左摇杆 X(死区0.22)+D-Pad 左右移动 /
##   MISC1(Share) 五墨灵盘（旧款手柄无此键时可在「设置→按键设置」重绑）；
## - 全功能重绑：监听态、Esc/B 取消、同设备冲突自动互换、持久化到 user://inkfall_input_bindings.json，
##   文件缺失/损坏/非法值自动回退默认；恢复默认一键重置；
## - 手柄双马达震动（Input.start_joy_vibration），开关持久化，记录 get_last_vibration() 供调试/测试；
## - 动态字形 glyph：get_action_glyph(action) / glyphize(template)，供 HUD / 世界交互提示随设备即时刷新。

signal input_device_changed(device: String)
signal bindings_changed()
signal listen_started(action: String, device: String)
signal listen_ended(action: String, device: String, result: Dictionary)
signal vibration_changed(enabled: bool)

const BINDINGS_PATH: String = "user://inkfall_input_bindings.json"
const DEVICE_KB: String = "kb_mouse"
const DEVICE_GP: String = "gamepad"
const BINDINGS_VERSION: int = 3
const STICK_DEADZONE: float = 0.22
const TRIGGER_DEADZONE: float = 0.30
const DEVICE_SWITCH_AXIS_THRESHOLD: float = 0.30
const LISTEN_TRIGGER_THRESHOLD: float = 0.55

const JOY_AXIS_LX: int = 0
const JOY_AXIS_TRIGGER_L: int = 4
const JOY_AXIS_TRIGGER_R: int = 5

## 13 项核心操作（V8：移除旧蓄力重攻与单键 1-4 技能，新增组合键技能轮盘；顺序即 UI 列表顺序）。
## kb：键鼠主绑定；kb_extra：默认附加键位；gp：手柄主绑定；gp_extra：手柄附加（D-Pad 左右移动）。
const ACTIONS: Array[Dictionary] = [
	{
		"id": "move_left", "name": "向左移动",
		"kb": {"type": "key", "code": KEY_A},
		"kb_extra": [{"type": "key", "code": KEY_LEFT}],
		"gp": {"type": "joy_axis", "axis": 0, "value": -1.0},
		"gp_extra": [{"type": "joy_button", "button": JOY_BUTTON_DPAD_LEFT}],
	},
	{
		"id": "move_right", "name": "向右移动",
		"kb": {"type": "key", "code": KEY_D},
		"kb_extra": [{"type": "key", "code": KEY_RIGHT}],
		"gp": {"type": "joy_axis", "axis": 0, "value": 1.0},
		"gp_extra": [{"type": "joy_button", "button": JOY_BUTTON_DPAD_RIGHT}],
	},
	{
		"id": "jump", "name": "跳跃",
		"kb": {"type": "key", "code": KEY_SPACE},
		"kb_extra": [{"type": "key", "code": KEY_W}, {"type": "key", "code": KEY_UP}],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_A},
		"gp_extra": [],
	},
	{
		"id": "dash", "name": "闪避",
		"kb": {"type": "key", "code": KEY_SHIFT},
		"kb_extra": [],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_B},
		"gp_extra": [],
	},
	{
		"id": "light_attack", "name": "轻击",
		"kb": {"type": "key", "code": KEY_J},
		"kb_extra": [{"type": "mouse", "button": MOUSE_BUTTON_LEFT}],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_X},
		"gp_extra": [],
	},
	{
		"id": "parry", "name": "格挡弹反",
		"kb": {"type": "key", "code": KEY_F},
		"kb_extra": [{"type": "key", "code": KEY_C}],
		"gp": {"type": "joy_axis", "axis": JOY_AXIS_TRIGGER_L, "value": 1.0},
		"gp_extra": [],
	},
	{
		"id": "skill_wheel", "name": "技能轮盘",
		"kb": {"type": "key", "code": KEY_Q},
		"kb_extra": [],
		"gp": {"type": "joy_axis", "axis": JOY_AXIS_TRIGGER_R, "value": 1.0},
		"gp_extra": [],
	},
	{
		"id": "execute", "name": "一笔绝墨处决",
		"kb": {"type": "key", "code": KEY_V},
		"kb_extra": [],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_Y},
		"gp_extra": [],
	},
	{
		"id": "interact", "name": "交互",
		"kb": {"type": "key", "code": KEY_E},
		"kb_extra": [],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_DPAD_UP},
		"gp_extra": [],
	},
	{
		"id": "use_gourd", "name": "灯油葫芦",
		"kb": {"type": "key", "code": KEY_H},
		"kb_extra": [{"type": "key", "code": KEY_5}],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_DPAD_DOWN},
		"gp_extra": [],
	},
	{
		"id": "open_inventory", "name": "行囊",
		"kb": {"type": "key", "code": KEY_TAB},
		"kb_extra": [{"type": "key", "code": KEY_I}, {"type": "key", "code": KEY_B}],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_BACK},
		"gp_extra": [],
	},
	{
		"id": "open_skill_board", "name": "五墨灵盘",
		"kb": {"type": "key", "code": KEY_K},
		"kb_extra": [],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_MISC1},
		"gp_extra": [],
	},
	{
		"id": "pause", "name": "暂停/设置",
		"kb": {"type": "key", "code": KEY_ESCAPE},
		"kb_extra": [],
		"gp": {"type": "joy_button", "button": JOY_BUTTON_START},
		"gp_extra": [],
	},
]
const LEGACY_ACTIONS_TO_ERASE: Array[String] = ["heavy_attack", "active_skill_1", "active_skill_2", "active_skill_3", "active_skill_4"]

## V8.3 时停技能轮盘锁定映射（槽位 0上/1右/2下/3左）：
## 手柄 RT + Y/X/B/A（上Y / 右B / 下A / 左X）；键盘 Q + 1/2/3/4 或 I/J/K/L
const WHEEL_SLOT_PAD_BUTTONS: Array[int] = [JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_A, JOY_BUTTON_X]
const WHEEL_SLOT_PAD_LABELS: Array[String] = ["Y", "B", "A", "X"]
const WHEEL_SLOT_KB_PRIMARY: Array[int] = [KEY_1, KEY_2, KEY_3, KEY_4]
const WHEEL_SLOT_KB_SECONDARY: Array[int] = [KEY_I, KEY_J, KEY_K, KEY_L]
const WHEEL_SLOT_KB_LABELS: Array[String] = ["1/I", "2/J", "3/K", "4/L"]
const WHEEL_TIME_STOP_GOURD_KEY: int = KEY_H
const WHEEL_TIME_STOP_CONSUMABLE_PREV_KEY: int = KEY_Z
const WHEEL_TIME_STOP_CONSUMABLE_NEXT_KEY: int = KEY_C

const JOY_BUTTON_NAMES: Dictionary = {
	JOY_BUTTON_A: "A",
	JOY_BUTTON_B: "B",
	JOY_BUTTON_X: "X",
	JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_GUIDE: "Guide",
	JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-Up",
	JOY_BUTTON_DPAD_DOWN: "D-Down",
	JOY_BUTTON_DPAD_LEFT: "D-Left",
	JOY_BUTTON_DPAD_RIGHT: "D-Right",
	JOY_BUTTON_MISC1: "Share",
}

const KEY_NAMES: Dictionary = {
	KEY_SPACE: "Space",
	KEY_SHIFT: "Shift",
	KEY_CTRL: "Ctrl",
	KEY_ALT: "Alt",
	KEY_TAB: "Tab",
	KEY_ESCAPE: "Esc",
	KEY_ENTER: "Enter",
	KEY_BACKSPACE: "Back",
	KEY_UP: "↑",
	KEY_DOWN: "↓",
	KEY_LEFT: "←",
	KEY_RIGHT: "→",
	KEY_INSERT: "Ins",
	KEY_DELETE: "Del",
	KEY_HOME: "Home",
	KEY_END: "End",
	KEY_PAGEUP: "PgUp",
	KEY_PAGEDOWN: "PgDn",
	KEY_CAPSLOCK: "Caps",
	KEY_COMMA: ",",
	KEY_PERIOD: ".",
	KEY_SLASH: "/",
	KEY_SEMICOLON: ";",
	KEY_APOSTROPHE: "'",
	KEY_BRACKETLEFT: "[",
	KEY_BRACKETRIGHT: "]",
	KEY_BACKSLASH: "\\",
	KEY_MINUS: "-",
	KEY_EQUAL: "=",
	KEY_QUOTELEFT: "`",
}

const MOUSE_BUTTON_NAMES: Dictionary = {
	MOUSE_BUTTON_LEFT: "左键",
	MOUSE_BUTTON_RIGHT: "右键",
	MOUSE_BUTTON_MIDDLE: "中键",
	MOUSE_BUTTON_XBUTTON1: "侧键1",
	MOUSE_BUTTON_XBUTTON2: "侧键2",
}

var last_input_device: String = "kb_mouse"
var vibration_enabled: bool = true
var last_load_status: String = "defaults"
var last_swap_message: String = ""

var _kb: Dictionary = {}
var _gp: Dictionary = {}
var _kb_custom: Dictionary = {}
var _gp_custom: Dictionary = {}
var _listening_action: String = ""
var _listening_device: String = ""
var _last_vibration: Dictionary = {}
var _vib_last_ms: Dictionary = {}
var _vibration_call_count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_init_default_bindings()
	load_bindings()
	_apply_all_to_inputmap()


## Godot 4.8 内置 ui_accept / ui_cancel 默认仅含键盘事件：补全手柄 A=确认 / B=返回（幂等）
func _ensure_ui_gamepad_defaults() -> void:
	_ensure_ui_joy_button("ui_accept", JOY_BUTTON_A)
	_ensure_ui_joy_button("ui_cancel", JOY_BUTTON_B)


func _ensure_ui_joy_button(action: String, button_index: int) -> void:
	if not InputMap.has_action(action):
		return
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button_index:
			return
	var jb: InputEventJoypadButton = InputEventJoypadButton.new()
	jb.device = -1
	jb.button_index = button_index as JoyButton
	jb.pressed = false
	InputMap.action_add_event(action, jb)


# ==================== Device tracking ====================

func _input(event: InputEvent) -> void:
	handle_input_event(event)


func handle_input_event(event: InputEvent) -> void:
	_track_device_from_event(event)
	if is_listening():
		handle_capture_event(event)


func _track_device_from_event(event: InputEvent) -> bool:
	var dev: String = ""
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		if k.pressed:
			dev = DEVICE_KB
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed:
			dev = DEVICE_KB
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.relative.length() >= 3.0:
			dev = DEVICE_KB
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed:
			dev = DEVICE_GP
	elif event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(jm.axis_value) >= DEVICE_SWITCH_AXIS_THRESHOLD:
			dev = DEVICE_GP
	if dev.is_empty() or dev == last_input_device:
		return false
	last_input_device = dev
	input_device_changed.emit(dev)
	return true


func get_input_device() -> String:
	return last_input_device


## 调试/无实机手柄演示：构造一条正式输入事件走完整设备识别路径（不直接改字段）。
func simulate_device_input(device: String) -> void:
	var ev: InputEvent = null
	if device == DEVICE_GP:
		var jb: InputEventJoypadButton = InputEventJoypadButton.new()
		jb.device = 0
		jb.button_index = JOY_BUTTON_A
		jb.pressed = true
		jb.pressure = 1.0
		ev = jb
	else:
		var k: InputEventKey = InputEventKey.new()
		k.device = 0
		k.keycode = KEY_F12
		k.physical_keycode = KEY_F12
		k.pressed = true
		ev = k
	if ev != null:
		handle_input_event(ev)


# ==================== Defaults / persistence ====================

func _init_default_bindings() -> void:
	_kb.clear()
	_gp.clear()
	_kb_custom.clear()
	_gp_custom.clear()
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		_kb[aid] = (def.get("kb", {}) as Dictionary).duplicate()
		_gp[aid] = (def.get("gp", {}) as Dictionary).duplicate()
		_kb_custom[aid] = false
		_gp_custom[aid] = false


func _default_of(action: String, device: String) -> Dictionary:
	var def: Dictionary = get_action_def(action)
	if def.is_empty():
		return {}
	var key: String = "kb" if device == DEVICE_KB else "gp"
	return (def.get(key, {}) as Dictionary).duplicate()


func load_bindings() -> bool:
	_init_default_bindings()
	vibration_enabled = true
	last_load_status = "missing_fallback"
	if not FileAccess.file_exists(BINDINGS_PATH):
		return false
	var text: String = FileAccess.get_file_as_string(BINDINGS_PATH)
	var parsed: Variant = null
	if not text.strip_edges().is_empty():
		# 使用 JSON 实例解析：损坏文件静默回退默认，不向引擎控制台刷 ERROR
		var jp: JSON = JSON.new()
		if jp.parse(text) == OK:
			parsed = jp.data
	if typeof(parsed) != TYPE_DICTIONARY:
		last_load_status = "corrupt_fallback"
		return false
	var d: Dictionary = parsed as Dictionary
	# 震动开关（容错：缺失/非法值回退 true）
	var vib_raw: Variant = d.get("vibration_enabled", true)
	if typeof(vib_raw) == TYPE_BOOL:
		vibration_enabled = bool(vib_raw)
	elif typeof(vib_raw) == TYPE_INT or typeof(vib_raw) == TYPE_FLOAT:
		vibration_enabled = int(vib_raw) != 0
	else:
		vibration_enabled = true
	_load_device_section(d.get("keyboard", null), _kb, _kb_custom, DEVICE_KB)
	_load_device_section(d.get("gamepad", null), _gp, _gp_custom, DEVICE_GP)
	var loaded_version: int = int(d.get("version", 1))
	# 旧 V7.3 (version 1) 兼容：旧默认 parry=LB 顺移为 V8 默认 LT；旧动作 heavy/active_skill_* 静默忽略；skill_wheel 自定义保留
	if loaded_version < 2:
		var parry_gp: Dictionary = _gp.get("parry", {}) as Dictionary
		if str(parry_gp.get("type", "")) == "joy_button" and int(parry_gp.get("button", -1)) == JOY_BUTTON_LEFT_SHOULDER:
			_gp["parry"] = _default_of("parry", DEVICE_GP)
			_gp_custom["parry"] = false
	# V8.3.1 (version <3) 手柄默认处决键 RB → Y 兼容迁移：
	# - 仅当旧档 execute 仍为旧默认 RB（未自定义）时迁移到新默认 Y；
	# - 若用户曾自定义 execute 为其它键（非 RB）则原样保留；
	# - 若旧档其它自定义动作占用了 Y，则保留旧 RB 避免覆盖用户自定义（仍可恢复默认得到 Y）。
	if loaded_version < 3:
		var ex_gp: Dictionary = _gp.get("execute", {}) as Dictionary
		if _desc_equals(ex_gp, {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER}):
			var y_owner: String = ""
			for aid_y in _gp.keys():
				if str(aid_y) == "execute":
					continue
				var y_desc: Dictionary = _gp[aid_y] as Dictionary
				if _desc_equals(y_desc, {"type": "joy_button", "button": JOY_BUTTON_Y}):
					y_owner = str(aid_y)
					break
			if y_owner.is_empty():
				_gp["execute"] = _default_of("execute", DEVICE_GP)
				_gp_custom["execute"] = false
			else:
				_gp_custom["execute"] = true
	# 防止任何旧档把 RT 轴/键位占用导致 skill_wheel 冲突：skill_wheel 自定义优先，其它动作若冲突则回落默认
	var wheel_gp: Dictionary = _gp.get("skill_wheel", {}) as Dictionary
	if not wheel_gp.is_empty():
		for aid_chk in _gp.keys():
			if str(aid_chk) == "skill_wheel":
				continue
			if _desc_equals(_gp.get(aid_chk, {}) as Dictionary, wheel_gp):
				var fb_desc: Dictionary = _default_of(str(aid_chk), DEVICE_GP)
				if _desc_equals(fb_desc, wheel_gp):
					# 该动作的新默认本身与自定义 skill_wheel 冲突：execute 退回避让键 RB；其它动作解绑避免双触发
					if str(aid_chk) == "execute":
						_gp[aid_chk] = {"type": "joy_button", "button": JOY_BUTTON_RIGHT_SHOULDER}
					else:
						_gp[aid_chk] = {}
					_gp_custom[aid_chk] = true
				else:
					_gp[aid_chk] = fb_desc
					_gp_custom[aid_chk] = false
	last_load_status = "loaded"
	return true


func _load_device_section(raw: Variant, target: Dictionary, custom: Dictionary, device: String) -> void:
	# 始终以默认起步，再叠加合法条目（未知 action / 非法描述自动回退该动作默认）
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		var def_desc: Dictionary = _default_of(aid, device)
		target[aid] = def_desc.duplicate()
		custom[aid] = false
	if typeof(raw) != TYPE_DICTIONARY:
		return
	var rd: Dictionary = raw as Dictionary
	for def in ACTIONS:
		var aid2: String = str(def.get("id", ""))
		if not rd.has(aid2):
			continue
		var desc: Dictionary = _normalize_desc(rd[aid2], device)
		if desc.is_empty():
			continue
		target[aid2] = desc
		custom[aid2] = not _desc_equals(desc, _default_of(aid2, device))


func save_bindings() -> bool:
	var payload: Dictionary = {
		"version": BINDINGS_VERSION,
		"keyboard": {},
		"gamepad": {},
		"vibration_enabled": vibration_enabled,
	}
	var kb_out: Dictionary = {}
	var gp_out: Dictionary = {}
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		kb_out[aid] = (_kb.get(aid, {}) as Dictionary).duplicate()
		gp_out[aid] = (_gp.get(aid, {}) as Dictionary).duplicate()
	payload["keyboard"] = kb_out
	payload["gamepad"] = gp_out
	var file: FileAccess = FileAccess.open(BINDINGS_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(payload, "  "))
	file.close()
	return true


func reset_defaults() -> Dictionary:
	_init_default_bindings()
	last_swap_message = "已恢复默认按键"
	_apply_all_to_inputmap()
	save_bindings()
	bindings_changed.emit()
	return {
		"ok": true,
		"keyboard_count": _kb.size(),
		"gamepad_count": _gp.size(),
		"message": last_swap_message,
	}


# ==================== InputMap application ====================

func _apply_all_to_inputmap() -> void:
	for legacy in LEGACY_ACTIONS_TO_ERASE:
		if InputMap.has_action(legacy):
			InputMap.erase_action(legacy)
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		if not InputMap.has_action(aid):
			InputMap.add_action(aid, STICK_DEADZONE)
		# 先移除该动作的全部设备事件（键/鼠标/手柄按键/手柄轴），再按 canonical 绑定重建
		for ev in InputMap.action_get_events(aid):
			if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(aid, ev)
		var dz: float = 0.2
		if aid == "move_left" or aid == "move_right":
			dz = STICK_DEADZONE
		elif aid == "skill_wheel" or aid == "parry":
			dz = TRIGGER_DEADZONE
		InputMap.action_set_deadzone(aid, dz)
		# 键盘 / 鼠标
		if bool(_kb_custom.get(aid, false)):
			_add_desc_event(aid, _kb.get(aid, {}) as Dictionary)
		else:
			_add_desc_event(aid, def.get("kb", {}) as Dictionary)
			for ex in (def.get("kb_extra", []) as Array):
				_add_desc_event(aid, ex as Dictionary)
		# 手柄
		if bool(_gp_custom.get(aid, false)):
			_add_desc_event(aid, _gp.get(aid, {}) as Dictionary)
		else:
			_add_desc_event(aid, def.get("gp", {}) as Dictionary)
			for ex2 in (def.get("gp_extra", []) as Array):
				_add_desc_event(aid, ex2 as Dictionary)
	_ensure_ui_gamepad_defaults()


func _add_desc_event(action: String, desc: Dictionary) -> void:
	var ev: InputEvent = desc_to_event(desc)
	if ev != null:
		InputMap.action_add_event(action, ev)


func desc_to_event(desc: Dictionary) -> InputEvent:
	if desc.is_empty():
		return null
	var t: String = str(desc.get("type", ""))
	match t:
		"key":
			var code: int = int(desc.get("code", 0))
			if code == 0:
				return null
			var kev: InputEventKey = InputEventKey.new()
			kev.device = -1
			kev.physical_keycode = code as Key
			kev.keycode = code as Key
			return kev
		"mouse":
			var bi: int = int(desc.get("button", 0))
			if bi <= 0:
				return null
			var mev: InputEventMouseButton = InputEventMouseButton.new()
			mev.device = -1
			mev.button_index = bi as MouseButton
			return mev
		"joy_button":
			var jbi: int = int(desc.get("button", -1))
			if jbi < 0:
				return null
			var jbev: InputEventJoypadButton = InputEventJoypadButton.new()
			jbev.device = -1
			jbev.button_index = jbi as JoyButton
			return jbev
		"joy_axis":
			var ax: int = int(desc.get("axis", -1))
			if ax < 0:
				return null
			var jmev: InputEventJoypadMotion = InputEventJoypadMotion.new()
			jmev.device = -1
			jmev.axis = ax as JoyAxis
			jmev.axis_value = clampf(float(desc.get("value", 1.0)), -1.0, 1.0)
			return jmev
	return null


## 把外部输入（InputEvent 或描述 Dictionary）规范化为合法描述；非法返回空字典。
func _normalize_desc(value: Variant, device: String) -> Dictionary:
	if value is InputEvent:
		return event_to_desc(value as InputEvent, device)
	if typeof(value) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = value as Dictionary
	var t: String = str(d.get("type", ""))
	if device == DEVICE_KB:
		if t == "key":
			var code: int = int(d.get("code", d.get("keycode", 0)))
			if code <= 0 or code > 0x7FFFFFFF:
				return {}
			return {"type": "key", "code": code}
		if t == "mouse":
			var bi: int = int(d.get("button", 0))
			if not (bi in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]):
				return {}
			return {"type": "mouse", "button": bi}
		return {}
	# gamepad
	if t == "joy_button":
		var jb: int = int(d.get("button", -1))
		if jb < 0 or jb > 30:
			return {}
		return {"type": "joy_button", "button": jb}
	if t == "joy_axis":
		var ax: int = int(d.get("axis", -1))
		if not (ax in [JOY_AXIS_TRIGGER_L, JOY_AXIS_TRIGGER_R]):
			return {}
		var v: float = float(d.get("value", 1.0))
		return {"type": "joy_axis", "axis": ax, "value": 1.0 if v >= 0.0 else -1.0}
	return {}


func event_to_desc(event: InputEvent, device: String) -> Dictionary:
	if event == null:
		return {}
	if device == DEVICE_KB:
		if event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			var code: int = int(kev.physical_keycode)
			if code == 0:
				code = int(kev.keycode)
			if code == 0:
				return {}
			return {"type": "key", "code": code}
		if event is InputEventMouseButton:
			var bi: int = int((event as InputEventMouseButton).button_index)
			if bi in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
				return {"type": "mouse", "button": bi}
		return {}
	if event is InputEventJoypadButton:
		var jb: int = int((event as InputEventJoypadButton).button_index)
		if jb >= 0:
			return {"type": "joy_button", "button": jb}
		return {}
	if event is InputEventJoypadMotion:
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if int(jm.axis) in [JOY_AXIS_TRIGGER_L, JOY_AXIS_TRIGGER_R] and absf(jm.axis_value) >= LISTEN_TRIGGER_THRESHOLD:
			return {"type": "joy_axis", "axis": int(jm.axis), "value": 1.0 if jm.axis_value >= 0.0 else -1.0}
	return {}


func _desc_equals(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	if str(a.get("type", "")) != str(b.get("type", "")):
		return false
	match str(a.get("type", "")):
		"key":
			return int(a.get("code", 0)) == int(b.get("code", 0))
		"mouse":
			return int(a.get("button", 0)) == int(b.get("button", 0))
		"joy_button":
			return int(a.get("button", -1)) == int(b.get("button", -1))
		"joy_axis":
			return int(a.get("axis", -1)) == int(b.get("axis", -1)) and signf(float(a.get("value", 1.0))) == signf(float(b.get("value", 1.0)))
	return false


# ==================== Queries / display names ====================

func get_action_ids() -> Array[String]:
	var out: Array[String] = []
	for def in ACTIONS:
		out.append(str(def.get("id", "")))
	return out


func get_action_def(action: String) -> Dictionary:
	for def in ACTIONS:
		if str(def.get("id", "")) == action:
			return def
	return {}


func get_action_name(action: String) -> String:
	var def: Dictionary = get_action_def(action)
	return str(def.get("name", action))


func has_action_def(action: String) -> bool:
	return not get_action_def(action).is_empty()


func get_binding(action: String, device: String) -> Dictionary:
	if not has_action_def(action):
		return {}
	var table: Dictionary = _kb if device == DEVICE_KB else _gp
	return (table.get(action, {}) as Dictionary).duplicate()


func is_binding_customized(action: String, device: String) -> bool:
	var m: Dictionary = _kb_custom if device == DEVICE_KB else _gp_custom
	return bool(m.get(action, false))


func get_all_bindings() -> Dictionary:
	return {"keyboard": _kb.duplicate(true), "gamepad": _gp.duplicate(true)}


func _key_display_name(code: int) -> String:
	if KEY_NAMES.has(code):
		return str(KEY_NAMES[code])
	if code >= KEY_A and code <= KEY_Z:
		return char(code)
	if code >= KEY_0 and code <= KEY_9:
		return char(code)
	var s: String = OS.get_keycode_string(code as Key)
	if not s.is_empty():
		return s
	return "Key%d" % code


func get_binding_display(action: String, device: String) -> String:
	var desc: Dictionary = get_binding(action, device)
	return describe_binding(desc, device)


func describe_binding(desc: Dictionary, _device: String) -> String:
	if desc.is_empty():
		return "—"
	match str(desc.get("type", "")):
		"key":
			return _key_display_name(int(desc.get("code", 0)))
		"mouse":
			return str(MOUSE_BUTTON_NAMES.get(int(desc.get("button", 0)), "鼠标%d" % int(desc.get("button", 0))))
		"joy_button":
			return str(JOY_BUTTON_NAMES.get(int(desc.get("button", -1)), "Btn%d" % int(desc.get("button", -1))))
		"joy_axis":
			var ax: int = int(desc.get("axis", -1))
			if ax == JOY_AXIS_TRIGGER_L:
				return "LT"
			if ax == JOY_AXIS_TRIGGER_R:
				return "RT"
			if ax == JOY_AXIS_LX:
				return "左摇杆"
			return "轴%d" % ax
	return "—"


## 当前设备下该动作的按键提示文本（含方括号），如 "[E]" / "[D-Up]" / "[A]" / "[X]"。
func get_action_glyph(action: String) -> String:
	return get_action_glyph_for_device(action, last_input_device)


func get_action_glyph_for_device(action: String, device: String) -> String:
	var txt: String = get_binding_display(action, device)
	return "[%s]" % txt


## 组合字形：键鼠模式下保留旧文案习惯（[J/左键]）；手柄模式即普通字形。
func get_action_glyph_compound(action: String) -> String:
	if last_input_device == DEVICE_GP:
		return get_action_glyph_for_device(action, DEVICE_GP)
	var desc: Dictionary = get_binding(action, DEVICE_KB)
	if action == "light_attack" and _desc_equals(desc, {"type": "key", "code": KEY_J}):
		return "[J/左键]"
	return get_action_glyph_for_device(action, DEVICE_KB)


## 技能轮盘 4 槽组合键提示（V8.3：键鼠 Q+1/I、Q+2/J、Q+3/K、Q+4/L；手柄 RT+Y、RT+B、RT+A、RT+X）
func get_wheel_combo_label(slot_index: int, device: String = "") -> String:
	var dev: String = device if not device.is_empty() else last_input_device
	var idx: int = clampi(slot_index, 0, 3)
	if dev == DEVICE_GP:
		return "%s+%s" % [get_binding_display("skill_wheel", DEVICE_GP), WHEEL_SLOT_PAD_LABELS[idx]]
	return "%s+%s" % [get_binding_display("skill_wheel", DEVICE_KB), WHEEL_SLOT_KB_LABELS[idx]]

func get_wheel_pad_label(slot_index: int) -> String:
	return WHEEL_SLOT_PAD_LABELS[clampi(slot_index, 0, 3)]

func get_wheel_kb_label(slot_index: int) -> String:
	return WHEEL_SLOT_KB_LABELS[clampi(slot_index, 0, 3)]

## 原始事件 → 轮盘槽位（仅 Y/X/B/A 与 1-4/I/J/K/L；旧方向键/摇杆彻底移除）
func get_wheel_slot_for_joy_button(button_index: int) -> int:
	for i in range(WHEEL_SLOT_PAD_BUTTONS.size()):
		if WHEEL_SLOT_PAD_BUTTONS[i] == button_index:
			return i
	return -1

func get_wheel_slot_for_key_code(code: int) -> int:
	for i in range(WHEEL_SLOT_KB_PRIMARY.size()):
		if WHEEL_SLOT_KB_PRIMARY[i] == code or WHEEL_SLOT_KB_SECONDARY[i] == code:
			return i
	return -1

func is_wheel_slot_key_code(code: int) -> bool:
	return get_wheel_slot_for_key_code(code) >= 0

func is_wheel_slot_joy_button(button_index: int) -> bool:
	return get_wheel_slot_for_joy_button(button_index) >= 0


func get_wheel_combo_labels(device: String = "") -> Array[String]:
	var out: Array[String] = []
	for i in range(4):
		out.append(get_wheel_combo_label(i, device))
	return out


func get_wheel_combo_glyph(slot_index: int, device: String = "") -> String:
	return "[%s]" % get_wheel_combo_label(slot_index, device)


## 无方括号的按键名（HUD 底部提示栏用）。
func get_action_short_name(action: String) -> String:
	return get_binding_display(action, last_input_device)


## 把模板里的 {g:action} / {gc:action} / {kn:action} 替换为当前设备的按键字形。
func glyphize(template: String) -> String:
	var out: String = template
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		out = out.replace("{g:%s}" % aid, get_action_glyph(aid))
		out = out.replace("{gc:%s}" % aid, get_action_glyph_compound(aid))
		out = out.replace("{kn:%s}" % aid, get_action_short_name(aid))
		out = out.replace("{gm:%s}" % aid, get_action_glyph_for_device(aid, DEVICE_GP))
		out = out.replace("{km:%s}" % aid, get_action_glyph_for_device(aid, DEVICE_KB))
	return out


## HUD 底部极简操作提示（随设备切换；480 宽内不溢出）。
func get_hud_hint_line() -> String:
	if last_input_device == DEVICE_GP:
		return "摇杆移 · A跳 · B闪 · X攻 · LT弹 · RT+YBXA 墨技 · Y绝墨 · D↑交互 · D↓葫芦 · Back行囊 · Start暂停"
	return "A/D移 · Space跳 · Shift闪 · J攻 · F弹 · Q+1/2/3/4 墨技 · V绝墨 · H葫芦 · K灵盘 · Tab行囊"


# ==================== Listening / rebinding ====================

func is_listening() -> bool:
	return not _listening_action.is_empty()


func get_listening_action() -> String:
	return _listening_action


func get_listening_device() -> String:
	return _listening_device


func begin_listen(action: String, device: String) -> bool:
	if not has_action_def(action):
		return false
	if device != DEVICE_KB and device != DEVICE_GP:
		return false
	_listening_action = action
	_listening_device = device
	listen_started.emit(action, device)
	return true


func cancel_listen() -> void:
	if not is_listening():
		return
	var act: String = _listening_action
	var dev: String = _listening_device
	_listening_action = ""
	_listening_device = ""
	var res: Dictionary = {"ok": false, "cancelled": true, "action": act, "device": dev, "message": "已取消重绑", "binding": get_binding(act, dev)}
	listen_ended.emit(act, dev, res)


## 监听态捕获一条输入事件。Esc / 手柄 B 取消且不误绑；摇杆轴移动忽略；非法事件忽略。
func handle_capture_event(event: InputEvent) -> Dictionary:
	var ignored: Dictionary = {"handled": false, "ok": false, "cancelled": false, "ignored": true, "action": _listening_action, "device": _listening_device}
	if not is_listening():
		ignored["reason"] = "not_listening"
		return ignored
	var act: String = _listening_action
	var dev: String = _listening_device
	# 取消约定：Esc 键 / 手柄 B 键（按下瞬间取消，不绑定）
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if not kev.pressed or kev.echo:
			return ignored
		if int(kev.physical_keycode) == KEY_ESCAPE or int(kev.keycode) == KEY_ESCAPE:
			_cancel_listening_internal(act, dev)
			_consume_event()
			var res_c: Dictionary = {"handled": true, "ok": false, "cancelled": true, "ignored": false, "action": act, "device": dev, "message": "已取消重绑", "binding": get_binding(act, dev)}
			return res_c
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return ignored
		if int(jb.button_index) == JOY_BUTTON_B:
			_cancel_listening_internal(act, dev)
			_consume_event()
			var res_c2: Dictionary = {"handled": true, "ok": false, "cancelled": true, "ignored": false, "action": act, "device": dev, "message": "已取消重绑", "binding": get_binding(act, dev)}
			return res_c2
	elif event is InputEventMouseButton:
		if not (event as InputEventMouseButton).pressed:
			return ignored
	elif event is InputEventJoypadMotion:
		# 摇杆轴移动不作为绑定目标，仅扳机轴超过阈值才算按下
		var jm: InputEventJoypadMotion = event as InputEventJoypadMotion
		if int(jm.axis) in [JOY_AXIS_TRIGGER_L, JOY_AXIS_TRIGGER_R]:
			if absf(jm.axis_value) < LISTEN_TRIGGER_THRESHOLD:
				return ignored
		else:
			ignored["reason"] = "axis_not_bindable"
			return ignored
	if _event_device(event) != dev:
		ignored["reason"] = "device_mismatch"
		return ignored
	var desc: Dictionary = event_to_desc(event, dev)
	if desc.is_empty():
		ignored["reason"] = "invalid_event"
		return ignored
	var res: Dictionary = rebind(act, dev, desc)
	_listening_action = ""
	_listening_device = ""
	res["handled"] = true
	res["cancelled"] = false
	res["ignored"] = false
	listen_ended.emit(act, dev, res)
	_consume_event()
	return res


func _cancel_listening_internal(act: String, dev: String) -> void:
	_listening_action = ""
	_listening_device = ""
	listen_ended.emit(act, dev, {"ok": false, "cancelled": true, "action": act, "device": dev, "message": "已取消重绑", "binding": get_binding(act, dev)})


func _consume_event() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _event_device(event: InputEvent) -> String:
	if event is InputEventKey or event is InputEventMouseButton:
		return DEVICE_KB
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return DEVICE_GP
	return ""


## 重新绑定 action 在 device 列上的主绑定（可传 InputEvent 或描述字典）。
## 若新绑定已被同设备其它动作占用 → 两个动作自动互换绑定，返回 swapped_with 与提示文案。
func rebind(action: String, device: String, event_or_desc: Variant) -> Dictionary:
	var out: Dictionary = {
		"ok": false, "action": action, "device": device, "binding": {},
		"swapped_with": "", "message": "", "changed": false, "code": "",
	}
	if not has_action_def(action):
		out["code"] = "unknown_action"
		return out
	if device != DEVICE_KB and device != DEVICE_GP:
		out["code"] = "invalid_device"
		return out
	var desc: Dictionary = _normalize_desc(event_or_desc, device)
	if desc.is_empty():
		out["code"] = "invalid_binding"
		return out
	var table: Dictionary = _kb if device == DEVICE_KB else _gp
	var custom: Dictionary = _kb_custom if device == DEVICE_KB else _gp_custom
	var cur: Dictionary = (table.get(action, {}) as Dictionary).duplicate()
	if _desc_equals(cur, desc):
		out["ok"] = true
		out["code"] = "unchanged"
		out["binding"] = desc.duplicate()
		out["message"] = "按键未变更"
		return out
	var old_desc: Dictionary = cur.duplicate()
	var swapped: String = _find_conflict_owner(action, device, desc, table, custom)
	table[action] = desc.duplicate()
	custom[action] = not _desc_equals(desc, _default_of(action, device))
	if not swapped.is_empty():
		table[swapped] = old_desc.duplicate()
		custom[swapped] = not _desc_equals(old_desc, _default_of(swapped, device))
		out["swapped_with"] = swapped
		out["message"] = "已与「%s」互换按键" % get_action_name(swapped)
	else:
		out["message"] = "已绑定「%s」→ %s" % [get_action_name(action), describe_binding(desc, device)]
	out["ok"] = true
	out["changed"] = true
	out["binding"] = desc.duplicate()
	out["code"] = "ok"
	last_swap_message = str(out["message"])
	_apply_all_to_inputmap()
	save_bindings()
	bindings_changed.emit()
	return out


func _find_conflict_owner(action: String, device: String, desc: Dictionary, table: Dictionary, custom: Dictionary) -> String:
	# 先比对其它动作的主绑定
	for def in ACTIONS:
		var aid: String = str(def.get("id", ""))
		if aid == action:
			continue
		if _desc_equals(table.get(aid, {}) as Dictionary, desc):
			return aid
	# 再比对其它动作仍保留的默认附加绑定（如方向键 / W / 鼠标左右键 / Q R I B C 5）
	for def2 in ACTIONS:
		var aid2: String = str(def2.get("id", ""))
		if aid2 == action or bool(custom.get(aid2, false)):
			continue
		var extras: Array = (def2.get("kb_extra", []) as Array) if device == DEVICE_KB else (def2.get("gp_extra", []) as Array)
		for ex in extras:
			if _desc_equals(ex as Dictionary, desc):
				return aid2
	return ""


# ==================== Vibration ====================

func set_vibration_enabled(enabled: bool) -> void:
	if vibration_enabled == enabled:
		return
	vibration_enabled = enabled
	save_bindings()
	vibration_changed.emit(vibration_enabled)


func toggle_vibration() -> bool:
	set_vibration_enabled(not vibration_enabled)
	return vibration_enabled


func is_vibration_enabled() -> bool:
	return vibration_enabled


## 双马达震动：weak=弱马达(低频? 按 Godot 签名 weak 为小马达) / strong=强马达；带通道冷却避免刷屏。
## 返回是否真正触发；无论是否触发都会记录 last_vibration 供测试/调试读取。
func vibrate(weak: float, strong: float, duration_sec: float, channel: String = "default", cooldown_ms: int = 60) -> bool:
	var w: float = clampf(weak, 0.0, 1.0)
	var s: float = clampf(strong, 0.0, 1.0)
	var dur: float = clampf(duration_sec, 0.01, 2.0)
	var now: int = Time.get_ticks_msec()
	var rec: Dictionary = {
		"weak": w, "strong": s, "duration": dur, "channel": channel,
		"enabled": vibration_enabled, "applied": false, "skipped": "",
		"time_ms": now, "device": 0,
	}
	if not vibration_enabled:
		rec["skipped"] = "disabled"
		_last_vibration = rec
		return false
	if cooldown_ms > 0 and _vib_last_ms.has(channel) and now - int(_vib_last_ms[channel]) < cooldown_ms:
		rec["skipped"] = "cooldown"
		_last_vibration = rec
		return false
	_vib_last_ms[channel] = now
	var dev_id: int = 0
	var pads: PackedInt32Array = Input.get_connected_joypads()
	if pads.size() > 0:
		dev_id = int(pads[0])
	rec["device"] = dev_id
	Input.start_joy_vibration(dev_id, w, s, dur)
	rec["applied"] = true
	_vibration_call_count += 1
	_last_vibration = rec
	return true


func get_last_vibration() -> Dictionary:
	return _last_vibration.duplicate()


func get_vibration_call_count() -> int:
	return _vibration_call_count


func clear_vibration_record() -> void:
	_last_vibration = {}
	_vib_last_ms.clear()


# ==================== Focus helpers ====================

## 在 scope 子树里找到首个可见且可聚焦的控件并 grab_focus。
func focus_first_in(scope: Node) -> Control:
	if scope == null or not is_instance_valid(scope):
		return null
	var ctrl: Control = _find_first_focusable(scope)
	if ctrl != null:
		ctrl.grab_focus()
	return ctrl


func _find_first_focusable(node: Node) -> Control:
	if node is Control:
		var c: Control = node as Control
		if c.focus_mode == Control.FOCUS_ALL and c.is_visible_in_tree() and not c.is_queued_for_deletion():
			if c is BaseButton and (c as BaseButton).disabled:
				pass
			else:
				return c
	for ch in node.get_children():
		var r: Control = _find_first_focusable(ch)
		if r != null:
			return r
	return null


func release_focus() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		var owner_ctrl: Control = vp.gui_get_focus_owner()
		if owner_ctrl != null:
			owner_ctrl.release_focus()
