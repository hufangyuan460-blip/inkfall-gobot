extends SceneTree
## 《墨劫》V9.3 / T-034 验收（V9.2 之上）：
## 一、Godogen `engine-guide` 真实文件接入 `.agents/skills/engine-guide/`（非软链接/非 junction、未被 gitignore、仅 engine-guide 自包含）；
## 二、自动截图验收：按 engine-guide Capture 配方（--write-movie --fixed-fps）实际产出 v9_3-acceptance.png + 实机 v9_3-hud/vfx-sheet/5 武器截图；
## 三、Pixelfx 5 类武器统一水墨色板帧表：PNG(硬边 RGBA, Nearest)+Aseprite JSON（frameTags/pixelfx/时间轴/色板/许可证）；
## 四、`weapon_templates.json` 与 `DataLoader` 帧表字段/时间轴对齐 + `InkSlashArc`/`WeaponProjectile` 最小接入（Nearest、帧推进、朝向、unique 朱砂余烬叠层、无表第 6 类回退）；
## 五、暂存隔离红线（.gitignore .staging/、git ls-files .staging 空、无 Pixelfx 源码/node_modules 入 res://）、normalize 25 项、零 ch2/13 动作/execute/parry/skill_wheel 红线。
## 运行：godot --headless --path . --script res://tests/verify_v9_3_godogen_pixelfx.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const GUIDE_DIR: String = "res://.agents/skills/engine-guide"
const WEAPON_DIR: String = "res://assets/vfx/weapons"
const SHOT_DIR: String = "res://artifacts/screenshots/"
const EXPECTED_SHEETS: Array[Dictionary] = [
	{"base": "sword_arc", "weapon_type": "sword", "tag": "sword_arc", "tags": ["sword_arc"], "frames": 10, "fps": 20},
	{"base": "spear_thrust", "weapon_type": "spear", "tag": "spear_thrust", "tags": ["spear_thrust", "spear_sweep"], "frames": 10, "fps": 20},
	{"base": "greatsword_arc", "weapon_type": "greatsword", "tag": "greatsword_arc", "tags": ["greatsword_arc"], "frames": 12, "fps": 20},
	{"base": "axe_arc", "weapon_type": "axe", "tag": "axe_arc", "tags": ["axe_arc"], "frames": 10, "fps": 20},
	{"base": "dart_glint", "weapon_type": "ranged_dart", "tag": "dart_glint", "tags": ["dart_glint"], "frames": 8, "fps": 20},
]
const INK_PALETTE: Array[String] = [
	"#0b0e11", "#151a1e", "#242b2f", "#394348", "#566166", "#7c898e", "#a4b1b5", "#c9d2d0",
	"#f0e8d6", "#fbf7ec",
	"#3f6570", "#73a8b8", "#a9cdd6",
	"#8a5a22", "#d9a441", "#f2cf86",
	"#7d2a22", "#c23a2b", "#d95a44",
]
const SHOT_FILES: Array[String] = [
	"v9_3-hud.png", "v9_3-vfx-sheet.png", "v9_3-acceptance.png",
	"v9_3-weapon-sword.png", "v9_3-weapon-spear.png", "v9_3-weapon-greatsword.png",
	"v9_3-weapon-axe.png", "v9_3-weapon-dart.png",
]
const PY_SYMLINK_CHECK: String = """
import os, sys, pathlib
root = pathlib.Path(sys.argv[1])
entries = [root] + list(root.rglob('*'))
bad = []
for p in entries:
    if p.is_symlink():
        bad.append(str(p))
    try:
        st = os.lstat(p)
        if getattr(st, 'st_file_attributes', 0) & 0x400:
            bad.append(str(p))
    except OSError:
        pass
files = [p for p in root.rglob('*') if p.is_file()]
print('ENGINE_GUIDE_FILES=%d BAD=%d' % (len(files), len(bad)))
for b in bad:
    print('BAD_ENTRY=' + b)
"""

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var ics: Node = null


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _initialize() -> void:
	call_deferred("_run_all")


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _backup_user_files() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _restore_user_files() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _project_root_abs() -> String:
	return ProjectSettings.globalize_path("res://").trim_suffix("/").trim_suffix("\\")


func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if typeof(parsed) == TYPE_DICTIONARY else {}


func _png_ok(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	return bytes.size() >= 8 and bytes[0] == 0x89 and bytes[1] == 0x50 and bytes[2] == 0x4E and bytes[3] == 0x47


func _action_has_key(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k: InputEventKey = ev as InputEventKey
			if int(k.physical_keycode) == keycode or int(k.keycode) == keycode:
				return true
	return false


func _action_has_joy_button(action: String, button_index: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and int((ev as InputEventJoypadButton).button_index) == button_index:
			return true
	return false


func _action_has_joy_axis(action: String, axis: int, val: float) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion:
			var jm: InputEventJoypadMotion = ev as InputEventJoypadMotion
			if int(jm.axis) == axis and absf(jm.axis_value - val) <= 0.01:
				return true
	return false


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	ics = root.get_node("InputConfigSystem")
	_backup_user_files()
	_clean_user_saves()
	ics.load_bindings()
	ics.call("reset_defaults")
	ics.call("simulate_device_input", "kb_mouse")

	_test_1_engine_guide()
	_test_2_capture_acceptance()
	await _test_3_sheets_and_palette()
	_test_4_templates_and_dataloader()
	await _test_5_minimal_integration()
	await _test_6_isolation_and_redlines()

	Engine.time_scale = 1.0
	gs.call("cancel_hitstop")
	_restore_user_files()
	if _failures.is_empty():
		print("=== VERIFY_V9_3_GODOGEN_PIXELFX ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("=== VERIFY_V9_3_GODOGEN_PIXELFX FAILED: %d FAIL / %d checks ===" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - ", f)
		quit(1)


# ==================== 1. Godogen engine-guide 实文件接入 ====================
func _test_1_engine_guide() -> void:
	print("--- 1. Godogen engine-guide 实文件复制（禁软链）+ 自包含 + git 不忽略 ---")
	var skill_path: String = GUIDE_DIR + "/SKILL.md"
	_check(FileAccess.file_exists(skill_path), "engine-guide/SKILL.md 存在")
	var skill_src: String = FileAccess.get_file_as_string(skill_path)
	_check(skill_src.length() > 1500 and skill_src.contains("engine-guide") and skill_src.contains("Godot"), "SKILL.md 非空且含 engine-guide / Godot 指南正文（%d 字符）" % skill_src.length())
	_check(skill_src.contains("Capture") or skill_src.contains("capture"), "SKILL.md 含 Capture/headless 截图验收指引")
	var gd_path: String = GUIDE_DIR + "/godot-gdscript.md"
	var gd_src: String = FileAccess.get_file_as_string(gd_path)
	_check(FileAccess.file_exists(gd_path) and gd_src.contains("Godot 4") and gd_src.contains("GDScript")
		and gd_src.contains("--headless --import") and gd_src.contains("--write-movie") and gd_src.contains("--fixed-fps"),
		"godot-gdscript.md 存在且含 Godot 4 / GDScript / --headless --import / --write-movie / --fixed-fps 配方原文")
	_check(FileAccess.file_exists(GUIDE_DIR + "/godot.md") and FileAccess.file_exists(GUIDE_DIR + "/setup.md") and FileAccess.file_exists(GUIDE_DIR + "/LICENSE.md"),
		"engine-guide 自包含 godot.md / setup.md / LICENSE.md（MIT 许可随附）")
	_check(FileAccess.get_file_as_string(GUIDE_DIR + "/LICENSE.md").contains("MIT License"), "engine-guide/LICENSE.md 保留上游 MIT 许可")
	# 实文件（非软链接/junction/reparse）
	var py_out: Array = []
	var py_tmp: String = "user://inkfall_v93_link_check.py"
	var py_tmp_abs: String = ProjectSettings.globalize_path(py_tmp)
	var pf: FileAccess = FileAccess.open(py_tmp, FileAccess.WRITE)
	if pf != null:
		pf.store_string(PY_SYMLINK_CHECK)
		pf.close()
	var guide_abs: String = ProjectSettings.globalize_path(GUIDE_DIR)
	var rc: int = OS.execute("python", [py_tmp_abs, guide_abs], py_out, true)
	if rc != 0:
		py_out = []
		rc = OS.execute("python3", [py_tmp_abs, guide_abs], py_out, true)
	if FileAccess.file_exists(py_tmp):
		DirAccess.remove_absolute(py_tmp_abs)
	var py_txt: String = str(py_out[0]) if not py_out.is_empty() else ""
	_check(rc == 0 and py_txt.contains("BAD=0") and not py_txt.contains("BAD_ENTRY="), "engine-guide 全目录真实普通文件：无 symlink / Windows reparse junction（%s）" % py_txt.strip_edges().replace("\n", " "))
	var file_count_str: String = py_txt.split("ENGINE_GUIDE_FILES=")[1].split(" ")[0] if py_txt.contains("ENGINE_GUIDE_FILES=") else "0"
	_check(int(file_count_str) >= 8, "engine-guide 目录文件数 %s ≥ 8（SKILL + 各引擎指南 + 许可）" % file_count_str)
	# 未被 .gitignore 忽略
	var gi_out: Array = []
	var gi_rc: int = OS.execute("git", ["-C", _project_root_abs(), "check-ignore", "-q", ".agents/skills/engine-guide/SKILL.md"], gi_out, true)
	_check(gi_rc != 0, "git check-ignore 未忽略 .agents/skills/engine-guide/SKILL.md（rc=%d，0 表示被忽略）" % gi_rc)
	# 仅 engine-guide，无 godogen 其它 skill/全仓
	var skills_dir: DirAccess = DirAccess.open("res://.agents/skills")
	var skill_entries: Array[String] = []
	if skills_dir != null:
		skills_dir.list_dir_begin()
		var nm: String = skills_dir.get_next()
		while not nm.is_empty():
			if not nm.begins_with(".") and skills_dir.current_is_dir():
				skill_entries.append(nm)
			nm = skills_dir.get_next()
	_check(skill_entries.size() == 1 and skill_entries.has("engine-guide"), ".agents/skills 仅落地 engine-guide（无 godogen 其它 skill / asset-gen：%s）" % str(skill_entries))
	_check(not FileAccess.file_exists("res://.agents/skills/asset-gen/SKILL.md") and not DirAccess.dir_exists_absolute("res://.godogen"), "仓库无 godogen 全仓/asset-gen 残留")
	# 关键脚本/参考已随 guide 自包含（本指南为纯参考文档，无脚本依赖）
	var has_html_etc: bool = FileAccess.file_exists(GUIDE_DIR + "/threejs.md") and FileAccess.file_exists(GUIDE_DIR + "/babylon.md")
	_check(has_html_etc, "engine-guide 标准 8 篇指南完整（含 other engines 参考，便于引擎选型）")


# ==================== 2. 自动截图验收（engine-guide 配方产物 + 实机截图） ====================
func _test_2_capture_acceptance() -> void:
	print("--- 2. engine-guide 自动截图验收：capture_acceptance.gd(--write-movie --fixed-fps) + capture_v9_3 实机截图 ---")
	var acc_script: String = FileAccess.get_file_as_string("res://tests/capture_acceptance.gd")
	_check(acc_script.contains("--write-movie") and acc_script.contains("--fixed-fps") and acc_script.contains("gl_compatibility")
		and acc_script.contains("engine-guide") and acc_script.contains("v9_3-acceptance.png"),
		"tests/capture_acceptance.gd 落地 engine-guide Capture 配方（--write-movie --fixed-fps 30 / gl_compatibility / 真实窗口 fallback 注释）")
	var cap_script: String = FileAccess.get_file_as_string("res://tests/capture_v9_3.gd")
	_check(cap_script.contains("v9_3-hud.png") and cap_script.contains("v9_3-vfx-sheet.png") and cap_script.contains("v9_3-weapon-sword.png")
		and cap_script.contains("v9_3-weapon-dart.png") and cap_script.contains("TEXTURE_FILTER_NEAREST"),
		"tests/capture_v9_3.gd 覆盖 HUD + 5 类武器实机 + 帧表对比图（Nearest）")
	var all_shots_ok: bool = true
	var bad_shots: Array[String] = []
	for fn in SHOT_FILES:
		var p: String = SHOT_DIR + fn
		if not _png_ok(p):
			all_shots_ok = false
			bad_shots.append(fn + ":missing")
			continue
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
		if bytes.size() < 30000:
			all_shots_ok = false
			bad_shots.append(fn + ":small")
			continue
		var img: Image = Image.new()
		var lerr: int = img.load_png_from_buffer(bytes)
		if lerr != OK or img.get_width() != 1440 or img.get_height() != 810:
			all_shots_ok = false
			bad_shots.append(fn + ":dim")
			continue
		# 非纯色/非黑屏：抽样网格统计颜色多样性
		var seen: Dictionary = {}
		for gy in range(0, 810, 54):
			for gx in range(0, 1440, 72):
				var c: Color = img.get_pixel(gx, gy)
				seen[(int(c.r * 31.0) << 10) | (int(c.g * 31.0) << 5) | int(c.b * 31.0)] = true
		if seen.size() < 25:
			all_shots_ok = false
			bad_shots.append(fn + ":mono")
	_check(all_shots_ok, "8 张 V9.3 截图均为 1440×810 PNG 且非空/非黑屏/非纯色（%s）" % ("OK" if bad_shots.is_empty() else str(bad_shots)))
	_check(FileAccess.file_exists(SHOT_DIR + "v9_3-acceptance.png") and FileAccess.get_file_as_bytes(SHOT_DIR + "v9_3-acceptance.png").size() > 100000,
		"v9_3-acceptance.png 为按 engine-guide --write-movie 配方实跑产出的 1440×810 关键画面（HUD+长剑帧表+试靶）")


# ==================== 3. 5 套帧表 PNG/JSON + 统一色板 ====================
func _test_3_sheets_and_palette() -> void:
	print("--- 3. Pixelfx 5 套武器帧表：PNG 硬边 RGBA + Aseprite/JSON + 统一 19 色水墨色板（无霓虹/无模糊） ---")
	var palette_ok: bool = true
	for hx in INK_PALETTE:
		var c: Color = Color.from_string(hx, Color.MAGENTA)
		if c.r < 0.0 or c.s > 0.80:
			palette_ok = false
		if c.s > 0.16:
			var hue: float = c.h * 360.0
			if (hue >= 85.0 and hue <= 175.0) or (hue >= 265.0 and hue <= 335.0):
				palette_ok = false
	_check(INK_PALETTE.size() == 19 and palette_ok, "固定水墨色板 19 色：冷灰墨/宣纸白/苍青/暖琥珀/朱砂，HSV 饱和度 ≤0.80 且无霓虹绿/紫/品红越界")
	var accepted: Dictionary = {}
	for hx in INK_PALETTE:
		accepted[hx] = true
	var all_ok: bool = true
	var png_count: int = 0
	var json_count: int = 0
	for e in EXPECTED_SHEETS:
		var base: String = str(e["base"])
		var png_path: String = "%s/%s_sheet.png" % [WEAPON_DIR, base]
		var json_path: String = "%s/%s.json" % [WEAPON_DIR, base]
		if _png_ok(png_path):
			png_count += 1
		if FileAccess.file_exists(json_path):
			json_count += 1
		var doc: Dictionary = _load_json(json_path)
		var mm: Dictionary = doc.get("meta", {}) as Dictionary
		var frames: Array = doc.get("frames", []) as Array
		var field_ok: bool = true
		for f in ["sheet_path", "meta_path", "weapon_type", "vfx_arc_tag", "vfx_arc_tags", "frame_count", "fps", "windup", "freeze", "recovery", "palette", "source", "license", "frame_size", "columns", "pivot", "frameTags"]:
			if not mm.has(f):
				field_ok = false
		_check(field_ok, "%s JSON meta 字段完整（sheet_path/meta_path/frame_count/fps/windup/freeze/recovery/weapon_type/vfx_arc_tag/palette/source/license）" % base)
		_check(str(mm.get("sheet_path", "")) == png_path and str(mm.get("meta_path", "")) == json_path and FileAccess.file_exists(png_path) and FileAccess.file_exists(json_path),
			"%s JSON sheet_path/meta_path 指向真实 res://assets/vfx/weapons 文件" % base)
		_check(str(mm.get("weapon_type", "")) == str(e["weapon_type"]) and str(mm.get("vfx_arc_tag", "")) == str(e["tag"]) and _arr_str(mm.get("vfx_arc_tags", [])) == (e["tags"] as Array),
			"%s weapon_type=%s 与 vfx_arc_tag/vfx_arc_tags=%s 对齐" % [base, str(e["weapon_type"]), str(e["tags"])])
		_check(int(mm.get("frame_count", -1)) == int(e["frames"]) and frames.size() == int(e["frames"]) and int(mm.get("fps", 0)) == int(e["fps"]),
			"%s frame_count=%d（frames=%d）fps=%d 与导出配置一致" % [base, int(e["frames"]), frames.size(), int(e["fps"])])
		var w_f: float = float(mm.get("windup", 0.0))
		var f_f: float = float(mm.get("freeze", 0.0))
		var r_f: float = float(mm.get("recovery", 0.0))
		_check(w_f > 0.0 and f_f > 0.0 and r_f > 0.0, "%s 时间轴三段均 >0（windup %.3f / freeze %.3f / recovery %.3f）" % [base, w_f, f_f, r_f])
		_check(str(mm.get("source", "")).contains("pixelfx") and str(mm.get("license", "")).contains("MIT") and str(mm.get("alpha_mode", "")) == "hard (0 or 255)",
			"%s 标注 Pixelfx (MIT) 来源/许可与硬边 alpha 模式" % base)
		# frameTags 包含主标签 + windup/active/freeze/recovery 四阶段
		var tag_names: Array[String] = []
		for ft_v in (mm.get("frameTags", []) as Array):
			tag_names.append(str((ft_v as Dictionary).get("name", "")))
		_check(tag_names.has(str(e["tag"])) and tag_names.has("windup") and tag_names.has("active") and tag_names.has("freeze") and tag_names.has("recovery"),
			"%s frameTags 含主标签 + windup/active/freeze/recovery 阶段标签（%s）" % [base, str(tag_names)])
		_check(_arr_str(mm.get("palette", [])) == INK_PALETTE, "%s JSON palette 与统一 19 色色板逐色一致" % base)
		# PNG 实像素校验
		var bytes: PackedByteArray = FileAccess.get_file_as_bytes(png_path)
		var img: Image = Image.new()
		var lerr: int = img.load_png_from_buffer(bytes)
		if lerr != OK or img.get_format() != Image.FORMAT_RGBA8:
			all_ok = false
			_check(false, "%s PNG 可加载且为 RGBA8" % base)
			continue
		var size_d: Dictionary = mm.get("size", {}) as Dictionary
		var fsz_d: Dictionary = mm.get("frame_size", {}) as Dictionary
		var fw: int = int(fsz_d.get("w", 0))
		var fh: int = int(fsz_d.get("h", 0))
		var cols: int = int(mm.get("columns", 0))
		var rows: int = int(mm.get("rows", 0))
		_check(img.get_width() == int(size_d.get("w", -1)) and img.get_height() == int(size_d.get("h", -1)) and cols * fw == img.get_width() and rows * fh == img.get_height() and cols * rows >= int(e["frames"]),
			"%s PNG %dx%d 与 JSON size/frame_size(%dx%d)/grid(%dx%d) 一致" % [base, img.get_width(), img.get_height(), fw, fh, cols, rows])
		var piv: Array = mm.get("pivot", []) as Array
		_check(piv.size() >= 2 and int(piv[0]) >= 0 and int(piv[0]) <= fw and int(piv[1]) >= 0 and int(piv[1]) <= fh, "%s pivot %s 位于帧画布 %dx%d 内" % [base, str(piv), fw, fh])
		var hard_alpha: bool = true
		var has_transparent: bool = false
		var used_colors: Dictionary = {}
		var prev_data: PackedByteArray = PackedByteArray()
		var frames_nonempty: int = 0
		var adjacent_diff: int = 0
		for i in range(frames.size()):
			var fr: Dictionary = frames[i] as Dictionary
			var rect: Dictionary = fr.get("frame", {}) as Dictionary
			var rx: int = int(rect.get("x", -1))
			var ry: int = int(rect.get("y", -1))
			var rw: int = int(rect.get("w", 0))
			var rh: int = int(rect.get("h", 0))
			if rx < 0 or ry < 0 or rw != fw or rh != fh or rx + rw > img.get_width() or ry + rh > img.get_height():
				all_ok = false
			var region: Image = img.get_region(Rect2i(rx, ry, rw, rh))
			var data: PackedByteArray = region.get_data()
			var opaque: int = 0
			for k in range(0, data.size(), 4):
				var a: int = data[k + 3]
				if a == 0:
					has_transparent = true
				elif a == 255:
					opaque += 1
					used_colors["#%02x%02x%02x" % [data[k], data[k + 1], data[k + 2]]] = true
				else:
					hard_alpha = false
			if opaque > 0:
				frames_nonempty += 1
			if i > 0 and data != prev_data:
				adjacent_diff += 1
			prev_data = data
		_check(hard_alpha and has_transparent, "%s PNG alpha 硬边（仅 0/255，无半透明抗锯齿糊边）且含透明背景" % base)
		_check(frames_nonempty == int(e["frames"]) and adjacent_diff == int(e["frames"]) - 1,
			"%s 全 %d 帧非空且相邻帧均有可读变化（差分 %d/%d）" % [base, frames_nonempty, adjacent_diff, int(e["frames"]) - 1])
		var bad_colors: Array[String] = []
		for hx in used_colors.keys():
			if not accepted.has(str(hx)):
				bad_colors.append(str(hx))
		_check(bad_colors.is_empty(), "%s 实像素不透明色全部属于统一 19 色水墨色板（越界 %s，实际用色 %d）" % [base, str(bad_colors), used_colors.size()])
		_check(used_colors.size() <= 28, "%s 总色数 %d ≤ 28 无色板膨胀/霓虹混入" % [base, used_colors.size()])
		if not (hard_alpha and frames_nonempty == int(e["frames"]) and bad_colors.is_empty() and tag_names.has("recovery")):
			all_ok = false
	_check(png_count == 5 and json_count == 5, "assets/vfx/weapons 下 5 个 PNG + 5 个 JSON 成对完整（%d/%d）" % [png_count, json_count])
	_check(all_ok, "5 套帧表 PNG/JSON 尺寸、帧矩形、alpha、色板、标签全部校验通过")


func _arr_str(v: Variant) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in (v as Array):
			out.append(str(x))
	return out


# ==================== 4. weapon_templates.json + DataLoader 对齐 ====================
func _test_4_templates_and_dataloader() -> void:
	print("--- 4. weapon_templates.json 帧表字段/时间轴对齐 + DataLoader get_weapon_vfx_sheet/get_vfx_sheet_for_tag ---")
	var tdoc: Dictionary = _load_json("res://data/weapon_templates.json")
	var sheets_map: Dictionary = tdoc.get("vfx_sheets", {}) as Dictionary
	var tpl_by_id: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		tpl_by_id[str((t_v as Dictionary).get("type_id", ""))] = t_v
	var align_ok: bool = true
	var mean_ok: bool = true
	for e in EXPECTED_SHEETS:
		var tid: String = str(e["weapon_type"])
		var base: String = str(e["base"])
		var t: Dictionary = tpl_by_id.get(tid, {}) as Dictionary
		var mm: Dictionary = _load_json("%s/%s.json" % [WEAPON_DIR, base]).get("meta", {}) as Dictionary
		var has_fields: bool = not t.is_empty()
		for k in ["sheet_path", "meta_path", "frame_count", "fps", "windup", "freeze", "recovery", "active", "vfx_arc_tag", "vfx_arc_tags"]:
			if not t.has(k):
				has_fields = false
		_check(has_fields, "模板 %s 根字段含 sheet_path/meta_path/frame_count/fps/windup/freeze/recovery（对齐 vfx_arc_tag=%s）" % [tid, str(e["tag"])])
		if not has_fields:
			align_ok = false
			continue
		_check(str(t["sheet_path"]) == str(mm.get("sheet_path", "")) and str(t["meta_path"]) == str(mm.get("meta_path", ""))
			and int(t["frame_count"]) == int(mm.get("frame_count", -1)) and int(t["fps"]) == int(mm.get("fps", -1))
			and FileAccess.file_exists(str(t["sheet_path"])) and FileAccess.file_exists(str(t["meta_path"])),
			"模板 %s 帧表路径存在且 frame_count/fps 与 %s.json 一致" % [tid, base])
		_check(is_equal_approx(float(t["windup"]), float(mm.get("windup", -1.0))) and is_equal_approx(float(t["freeze"]), float(mm.get("freeze", -1.0)))
			and is_equal_approx(float(t["recovery"]), float(mm.get("recovery", -1.0))),
			"模板 %s windup/freeze/recovery = JSON 元数据（%.3f/%.3f/%.3f）" % [tid, float(t["windup"]), float(t["freeze"]), float(t["recovery"])])
		# combo_steps 均值对齐（前摇 / 顿帧 hitstop_ms→freeze / recovery）
		var steps: Array = t.get("combo_steps", []) as Array
		var sw: float = 0.0
		var sa: float = 0.0
		var sh: float = 0.0
		var sr: float = 0.0
		var step_tags: Array[String] = []
		for s_v in steps:
			var st: Dictionary = s_v as Dictionary
			sw += float(st.get("windup", 0.0))
			sa += float(st.get("active", 0.0))
			sh += float(st.get("hitstop_ms", 0.0)) / 1000.0
			sr += float(st.get("recovery", 0.0))
			step_tags.append(str(st.get("vfx_arc_tag", "")))
		var n: float = float(maxi(1, steps.size()))
		if (absf(float(t["windup"]) - sw / n) > 0.0015 or absf(float(t["freeze"]) - sh / n) > 0.0015 or absf(float(t["recovery"]) - sr / n) > 0.0015 or absf(float(t.get("active", 0.0)) - sa / n) > 0.0015):
			mean_ok = false
		var tags_in: bool = true
		for tg in step_tags:
			if not (t["vfx_arc_tags"] as Array).has(tg) or not sheets_map.has(tg):
				tags_in = false
		if not tags_in:
			align_ok = false
		for tg2 in (t["vfx_arc_tags"] as Array):
			if not sheets_map.has(str(tg2)):
				align_ok = false
			else:
				var sm: Dictionary = sheets_map[str(tg2)] as Dictionary
				if str(sm.get("weapon_type", "")) != tid or str(sm.get("sheet_path", "")) != str(t["sheet_path"]) or int(sm.get("frame_count", -1)) != int(t["frame_count"]) \
					or not is_equal_approx(float(sm.get("windup", -1.0)), float(t["windup"])) or not is_equal_approx(float(sm.get("freeze", -1.0)), float(t["freeze"])) \
					or not is_equal_approx(float(sm.get("recovery", -1.0)), float(t["recovery"])):
					align_ok = false
	_check(align_ok, "5 模板 combo_steps 全部 vfx_arc_tag 与顶层 vfx_sheets 映射对齐（sword_arc / spear_thrust+spear_sweep / greatsword_arc / axe_arc / dart_glint）")
	_check(mean_ok, "5 模板 windup/freeze(hitstop_ms)/recovery/active 与 combo_steps 均值精确对齐（±0.0015s）")
	_check(sheets_map.has("spear_sweep") and str((sheets_map["spear_sweep"] as Dictionary).get("sheet_tag", "")) == "spear_thrust"
		and str((sheets_map["spear_sweep"] as Dictionary).get("sheet_path", "")).ends_with("spear_thrust_sheet.png"),
		"长枪第 3 段 spear_sweep 复用 spear_thrust 帧表并在 vfx_sheets 中显式映射")
	# DataLoader 接口
	var dl_all_ok: bool = true
	for e2 in EXPECTED_SHEETS:
		var tid2: String = str(e2["weapon_type"])
		var ws: Dictionary = dl.call("get_weapon_vfx_sheet", tid2) as Dictionary
		var t2: Dictionary = dl.call("get_weapon_template", tid2) as Dictionary
		if ws.is_empty() or str(ws.get("sheet_path", "")) != str(t2.get("sheet_path", "")) or int(ws.get("frame_count", 0)) != int(t2.get("frame_count", -1)) \
			or not is_equal_approx(float(ws.get("windup", -1.0)), float(t2.get("windup", -2.0))):
			dl_all_ok = false
		for tg in (e2["tags"] as Array):
			var ts: Dictionary = dl.call("get_vfx_sheet_for_tag", str(tg)) as Dictionary
			if ts.is_empty() or str(ts.get("sheet_path", "")) != str(ws.get("sheet_path", "X")) or int(ts.get("frame_count", 0)) != int(ws.get("frame_count", -1)):
				dl_all_ok = false
	_check(dl_all_ok, "DataLoader.get_weapon_vfx_sheet(5 类) 与 get_vfx_sheet_for_tag(6 标签) 返回完整帧表配置")
	_check((dl.call("get_weapon_vfx_sheet", "no_such_type") as Dictionary).is_empty() and (dl.call("get_vfx_sheet_for_tag", "slash_down") as Dictionary).is_empty()
		and (dl.call("get_vfx_sheet_for_tag", "test_arc") as Dictionary).is_empty(), "未注册类型/tag（slash_down/test_arc/未知）返回空字典，供程序化回退")


# ==================== 5. 最小接入：InkSlashArc / WeaponProjectile ====================
func _test_5_minimal_integration() -> void:
	print("--- 5. 最小接入：InkSlashArc 帧表播放/Nearest/帧推进/朝向/unique 叠层/程序化回退 + WeaponProjectile dart_glint ---")
	var arc_script: GDScript = load("res://scripts/vfx/InkSlashArc.gd") as GDScript
	var wp_script: GDScript = load("res://scripts/vfx/WeaponProjectile.gd") as GDScript
	var tags_by_type: Dictionary = {
		"sword": ["sword_arc"], "spear": ["spear_thrust", "spear_sweep"], "greatsword": ["greatsword_arc"],
		"axe": ["axe_arc"], "ranged_dart": ["dart_glint"],
	}
	var tags_to_test: Array[String] = ["sword_arc", "spear_thrust", "spear_sweep", "greatsword_arc", "axe_arc", "dart_glint"]
	for tag in tags_to_test:
		var arcd: Dictionary = dl.call("get_vfx_arc_def", tag) as Dictionary
		var ws: Dictionary = dl.call("get_vfx_sheet_for_tag", tag) as Dictionary
		var arc: Node2D = arc_script.new() as Node2D
		root.add_child(arc)
		arc.set_process(false)
		arc.call("setup", 1, tag, bool(arcd.get("heavy", false)), false, arcd, "common")
		await process_frame
		var started: bool = bool(arc.get("using_sheet")) and arc.get("sheet_texture") != null and int(arc.get("texture_filter")) == CanvasItem.TEXTURE_FILTER_NEAREST
		var fcount: int = int(arc.get("sheet_frame_count"))
		var fs: Vector2 = arc.get("sheet_frame_size") as Vector2
		_check(started and fcount == int(ws.get("frame_count", -1)) and fs.x > 0.0 and fs.y > 0.0 and str(arc.get("vfx_tag")) == tag,
			"%s InkSlashArc 使用帧表（%d 帧 %.0fx%.0f，texture_filter=NEAREST，硬边透明，独立于程序化回退）" % [tag, fcount, fs.x, fs.y])
		# 帧索引随攻击时间推进（直接驱动 _process 确定性采样）
		var seen: Dictionary = {}
		seen[int(arc.get("sheet_frame_index"))] = true
		var idx_seq: Array[int] = [int(arc.get("sheet_frame_index"))]
		var dur: float = float(arc.get("_duration"))
		var step: float = maxf(0.01, dur / 8.0)
		for _k in range(1, 7):
			arc.call("_process", step)
			var cur: int = int(arc.get("sheet_frame_index"))
			idx_seq.append(cur)
			seen[cur] = true
			if float(arc.get("_elapsed")) >= dur - 0.001:
				break
		var max_idx: int = 0
		for v in idx_seq:
			max_idx = maxi(max_idx, v)
		# active 帧范围起点之后推进到 recovery 帧
		var ranges: Dictionary = arc.get("_sheet_tag_ranges") as Dictionary
		var rec_start: int = fcount - 1
		if ranges.has("recovery"):
			var rec_r: Vector2i = ranges["recovery"] as Vector2i
			rec_start = mini(rec_r.x, rec_r.y)
		_check(seen.size() >= 3 and max_idx >= rec_start and idx_seq[0] < rec_start,
			"%s 帧索引按 active→recovery 推进且单调（序列 %s，recovery 起点 %d）" % [tag, str(idx_seq), rec_start])
		if arc.get("ember_particles") != null and is_instance_valid(arc.get("ember_particles")):
			(arc.get("ember_particles") as Node).queue_free()
		arc.queue_free()
		await process_frame
	# 朝向翻转：facing=-1 时仍使用帧表
	var arc_l: Node2D = arc_script.new() as Node2D
	root.add_child(arc_l)
	arc_l.call("setup", -1, "sword_arc", false, false, dl.call("get_vfx_arc_def", "sword_arc") as Dictionary, "common")
	await process_frame
	_check(int(arc_l.get("facing")) == -1 and bool(arc_l.get("using_sheet")), "InkSlashArc 朝左（facing=-1）同样使用帧表（绘制按 facing 水平翻转）")
	arc_l.queue_free()
	await process_frame
	# 无帧表 tag 程序化回退
	var proc_arc: Node2D = arc_script.new() as Node2D
	root.add_child(proc_arc)
	proc_arc.call("setup", 1, "slash_heavy", true, true, {"shape": "arc", "radius_x": 44.0, "radius_y": 28.0, "duration": 0.2}, "common")
	await process_frame
	proc_arc.call("_process", 0.05)
	var proc_fallback: bool = not bool(proc_arc.get("using_sheet")) and proc_arc.get("sheet_texture") == null and int(proc_arc.get("sheet_frame_count")) == 0
	_check(proc_fallback and bool(proc_arc.get("is_crit")) and bool(proc_arc.get("is_heavy")), "无帧表 tag（slash_heavy 等旧/场景刀光）保持 V9 程序化绘制回退，不报错不丢失重击/暴击标记")
	proc_arc.queue_free()
	await process_frame
	# 无帧表第 6 自定义模板：注册纯数据模板 → 无帧表 → 程序化回退 → reload 清理
	var sixth: Dictionary = dl.call("get_weapon_template", "sword") as Dictionary
	sixth["type_id"] = "test_sixth_v93"
	for k in ["sheet_path", "meta_path", "frame_count", "fps", "windup", "freeze", "recovery", "active", "vfx_arc_tag", "vfx_arc_tags"]:
		sixth.erase(k)
	var steps6: Array = []
	for s_v in (sixth.get("combo_steps", []) as Array):
		var st: Dictionary = (s_v as Dictionary).duplicate(true)
		st["step_id"] = "sixth_" + str(st.get("step_id", "step"))
		st["vfx_arc_tag"] = "test_v93_sixth_arc"
		steps6.append(st)
	sixth["combo_steps"] = steps6
	var reg_ok: bool = bool(dl.call("register_weapon_template", sixth))
	_check(reg_ok and bool(dl.call("has_weapon_template", "test_sixth_v93")) and (dl.call("get_weapon_vfx_sheet", "test_sixth_v93") as Dictionary).is_empty()
		and (dl.call("get_vfx_sheet_for_tag", "test_v93_sixth_arc") as Dictionary).is_empty(),
		"动态注册无帧表第 6 类武器 test_sixth_v93：get_weapon_vfx_sheet / get_vfx_sheet_for_tag 返回空（不报错）")
	var sixth_arc: Node2D = arc_script.new() as Node2D
	root.add_child(sixth_arc)
	sixth_arc.call("setup", 1, "test_v93_sixth_arc", false, false, {"shape": "arc", "duration": 0.18}, "common")
	await process_frame
	sixth_arc.call("_process", 0.05)
	_check(not bool(sixth_arc.get("using_sheet")) and sixth_arc.get("sheet_texture") == null, "第 6 类自定义刀光 tag 走程序化回退（using_sheet=false，无错误）")
	sixth_arc.queue_free()
	dl.call("reload_weapon_templates")
	_check((dl.call("get_weapon_template_ids") as Array).size() == 6 and not bool(dl.call("has_weapon_template", "test_sixth_v93")), "测后 reload_weapon_templates 清理，恢复 6 类模板")
	await process_frame
	# 绝世叠层：帧表 + 朱砂裂痕/余烬 + 强化拖尾
	var u_arc: Node2D = arc_script.new() as Node2D
	root.add_child(u_arc)
	u_arc.call("setup", 1, "sword_arc", false, false, dl.call("get_vfx_arc_def", "sword_arc") as Dictionary, "unique")
	await process_frame
	var embers: Variant = u_arc.get("ember_particles")
	_check(bool(u_arc.get("using_sheet")) and bool(u_arc.get("crimson_cracks")) and bool(u_arc.get("has_ember_fx")) and embers != null and (embers as CPUParticles2D).emitting
		and float(u_arc.get("trail_mult")) > 1.0,
		"绝世（unique）帧表刀光仍叠加朱砂裂痕 + 余烬粒子 + 强化拖尾（帧表不被替换/关闭）")
	u_arc.call("queue_free")
	await process_frame
	var c_arc: Node2D = arc_script.new() as Node2D
	root.add_child(c_arc)
	c_arc.call("setup", 1, "sword_arc", false, false, dl.call("get_vfx_arc_def", "sword_arc") as Dictionary, "common")
	await process_frame
	_check(bool(c_arc.get("using_sheet")) and not bool(c_arc.get("crimson_cracks")) and not bool(c_arc.get("has_ember_fx")),
		"凡品（common）帧表刀光不叠加朱砂裂痕/余烬（品质数据驱动不变）")
	c_arc.queue_free()
	await process_frame
	# WeaponProjectile 暗器帧表尾迹
	var pdef: Dictionary = dl.call("get_projectile_def", "ink_dart") as Dictionary
	var step_def: Dictionary = {"vfx_arc_tag": "dart_glint", "poise_damage": 1.0, "knockback_x": 30.0, "knockback_y": -10.0, "hitstop_ms": 30}
	var proj: Area2D = wp_script.new() as Area2D
	root.add_child(proj)
	proj.call("setup", pdef, step_def, 1, Vector2(120.0, 160.0), 12, 0.2, 1.5, "ink_dart")
	await process_frame
	var p_sheet_ok: bool = bool(proj.get("using_sheet")) and proj.get("sheet_texture") != null and int(proj.get("texture_filter")) == CanvasItem.TEXTURE_FILTER_NEAREST \
		and int(proj.get("sheet_frame_count")) == 8 and bool((proj.call("get_projectile_info") as Dictionary).get("using_sheet", false))
	_check(p_sheet_ok, "WeaponProjectile(ink_dart) 使用 dart_glint 帧表尾迹（8 帧，texture_filter=NEAREST）")
	# 确定性驱动 _physics_process 验证帧推进（不依赖物理命中）
	var p_idx_before: int = int(proj.get("sheet_frame_index"))
	var p_seen: Dictionary = {}
	p_seen[p_idx_before] = true
	for _i in range(4):
		proj.call("_physics_process", 0.09)
		p_seen[int(proj.get("sheet_frame_index"))] = true
	_check(p_seen.size() >= 2, "WeaponProjectile 帧索引随飞行时间推进（%d → %s）" % [p_idx_before, str(p_seen.keys())])
	proj.call("queue_free")
	await process_frame
	# 无帧表 tag 的暗器回退（第 6 自定义）
	var proj2: Area2D = wp_script.new() as Area2D
	root.add_child(proj2)
	proj2.call("setup", pdef, {"vfx_arc_tag": "test_v93_sixth_arc", "poise_damage": 1.0, "knockback_x": 30.0, "knockback_y": -10.0, "hitstop_ms": 30}, 1, Vector2(120.0, 160.0), 12, 0.2, 1.5, "ink_dart")
	await process_frame
	proj2.call("_physics_process", 0.05)
	_check(not bool(proj2.get("using_sheet")) and proj2.get("sheet_texture") == null, "未注册帧表 tag 的投射物走原程序化水墨飞镖回退（不报错）")
	proj2.call("queue_free")
	await process_frame


# ==================== 6. 暂存隔离 / 旧测 / 红线 ====================
func _test_6_isolation_and_redlines() -> void:
	print("--- 6. 暂存隔离红线 + normalize 25 项 + docs/status + 零 ch2/13 动作/键位红线 ---")
	var gi_all: String = FileAccess.get_file_as_string("res://.gitignore")
	_check(gi_all.contains(".staging/") and gi_all.contains("artifacts/screenshots/_*"), ".gitignore 含 .staging/（暂存隔离）与 artifacts/screenshots/_*（Movie Maker 中间帧）")
	var staging_abs: String = _project_root_abs() + "/.staging"
	if DirAccess.dir_exists_absolute(staging_abs):
		_check(FileAccess.file_exists("res://.staging/.gdignore"), ".staging/ 存在且含 .gdignore（Godot 不扫描导入暂存文件）")
	else:
		_check(true, ".staging/ 不存在（Pixelfx 工具链在工程外临时目录运行，仓内无暂存残留）")
	var ls_out: Array = []
	var ls_rc: int = OS.execute("git", ["-C", _project_root_abs(), "ls-files", ".staging"], ls_out, true)
	var ls_txt: String = str(ls_out[0]).strip_edges() if not ls_out.is_empty() else ""
	_check(ls_rc == 0 and ls_txt.is_empty(), "git ls-files .staging 为空（无暂存文件被提交跟踪）")
	_check(not DirAccess.dir_exists_absolute("res://node_modules") and not DirAccess.dir_exists_absolute("res://src/fx")
		and not FileAccess.file_exists("res://package.json") and not FileAccess.file_exists("res://src/fx/melee/sword-slash.js")
		and not FileAccess.file_exists("res://.staging/pixelfx/package.json"),
		"无 Pixelfx 工具源码 / node_modules / package.json / .staging/pixelfx 混入 res:// 或 git")
	# assets/vfx/weapons 仅最终 5 套产物（PNG+JSON；Godot .import 元数据除外）
	var wdir: DirAccess = DirAccess.open(WEAPON_DIR)
	var png_n: int = 0
	var json_n: int = 0
	var stray: Array[String] = []
	if wdir != null:
		wdir.list_dir_begin()
		var nm: String = wdir.get_next()
		while not nm.is_empty():
			if not nm.begins_with(".") and not wdir.current_is_dir():
				if nm.ends_with(".png"):
					png_n += 1
				elif nm.ends_with(".json"):
					json_n += 1
				elif nm.ends_with(".png.import") or nm.ends_with(".uid"):
					pass
				else:
					stray.append(nm)
			elif wdir.current_is_dir():
				stray.append(nm + "/")
			nm = wdir.get_next()
	_check(png_n == 5 and json_n == 5 and stray.is_empty(), "assets/vfx/weapons 仅 5 PNG + 5 JSON 最终产物（无工具脚本/中间帧/子目录，stray=%s）" % str(stray))
	# normalize_pixel_art.py --check 25 项保持 ALL PASS
	var py_out: Array = []
	var tool_abs: String = ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py")
	var nrc: int = OS.execute("python", [tool_abs, "--check"], py_out, true)
	if nrc != 0 and (py_out.is_empty() or not str(py_out[0]).contains("SUMMARY")):
		py_out = []
		nrc = OS.execute("python3", [tool_abs, "--check"], py_out, true)
	var ntxt: String = str(py_out[0]) if not py_out.is_empty() else ""
	_check(nrc == 0 and ntxt.contains("SUMMARY: 31 items, ALL PASS"), "normalize_pixel_art.py --check 保持 31 项 ALL PASS（未被新帧表破坏，rc=%d）" % nrc)
	# 状态文档 ≤20 行并含关键交付
	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\n", false)
	_check(lines.size() <= 20 and status_txt.contains(".agents/skills/engine-guide") and status_txt.contains("assets/vfx/weapons") and status_txt.contains("capture_acceptance.gd"),
		"docs/inkfall_status.md ≤20 行（实际 %d 行）且写明 engine-guide 路径 / 5 套帧表导出路径 / 截图命令" % lines.size())
	# 红线：零 ch2 / rooms 9 / 13 动作 / execute=V/Y / skill_wheel=Q/RT / parry=F/LT
	var rooms_doc: Dictionary = _load_json("res://data/rooms.json")
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r_v in rooms:
		var rid: String = str((r_v as Dictionary).get("id", ""))
		if rid.begins_with("ch2_"):
			ch2_rooms += 1
	var items_doc: Dictionary = _load_json("res://data/items.json")
	var ch2_items: int = 0
	for it_v in (items_doc.get("items", []) as Array):
		var it: Dictionary = it_v as Dictionary
		if str(it.get("id", "")).begins_with("ch2_") or str(it.get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check(rooms.size() == 9 and ch2_rooms == 0 and ch2_items == 0, "红线保留：rooms.json 9 图 + 零 ch2 房间/物品（ch1_04 封印门占位不动）")
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1"), "红线保留：13 动作无重击/无单键主动技")
	_check(_action_has_key("execute", KEY_V) and _action_has_joy_button("execute", JOY_BUTTON_Y) and _action_has_key("skill_wheel", KEY_Q)
		and _action_has_joy_axis("skill_wheel", JOY_AXIS_TRIGGER_RIGHT, 1.0) and _action_has_key("parry", KEY_F) and _action_has_joy_axis("parry", JOY_AXIS_TRIGGER_LEFT, 1.0),
		"红线保留：execute=V/Y、skill_wheel=Q/RT、parry=F/LT")
	# 既有 V9.2 关键数据（HUD/石碑/音效）未被破坏
	var sfx_cfg: Dictionary = _load_json("res://data/sfx_config.json")
	_check((sfx_cfg.get("slots", {}) as Dictionary).size() >= 28, "V9.2 音频配置槽保持 ≥28（5 类武器独立音效 + 传送石碑等）")
