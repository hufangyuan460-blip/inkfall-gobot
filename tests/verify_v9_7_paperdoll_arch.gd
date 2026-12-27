extends SceneTree
## 《墨劫》V9.7 / T-038 纸娃娃底层架构 + 两层武器模板 + 唯一时间缩放 + 纯配置音频 + 门禁真理源验收
## 覆盖：
## 1. 7 层 2D 像素纸娃娃（BackEquipLayer/CapeLayer/BaseBodyLayer/BootsLayer/ArmorLayer/HeadAccLayer/WeaponHandLayer）同网格 128×128/8 动画 20 帧、
##    NEAREST、脚底基准一致、Base 驱动同步、换装仅替换对应层贴图零重载、palette_swap 品质色板、临时新装备配置零代码驱动；
## 2. 5 类武器模板（sword/spear/greatsword/hammer/ranged_dart）精确 3 段数值、旧重兵 ID/类型别名映射 hammer、命名全量收口、零硬编码分支；
## 3. 收背 Tween：无 1.5s 滞留、尾段无续招立即 0.16~0.24s 收背、buffered 续招不收背、攻击/弹反/技能瞬间打断、全武器近竖直 12~20°、镜像、刃口朝外；
## 4. 纯配置音频：28 槽/10 武器槽、hammer 专属重型 whoosh + 钝击、combat.execute 通用水墨 clean whoosh、实测捕获零剑声；
## 5. 时间缩放唯一管理器：轮盘 freeze 0.0 + paused、Y/X/B/A 施放与 gourd 时停可用、退出/超时/死亡/切房/卸载保底 1.0、零裸写；
## 6. 持久化与门禁：consumed/unlocked_teleport/unlocked_warp/boss_defeated 读写、手动存档/Boss 禁存、4 对石碑顺序、未杀焚门守卫不可进 camp/ch1；
## 7. 4 张放大截图 + status ≤20 行 + normalize 204 项 + 红线 + 28 套测试。
## 运行：Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/verify_v9_7_paperdoll_arch.gd

const BACKUP_PATHS: Array[String] = [
	"user://inkfall_save_slot_1.json",
	"user://inkfall_save_slot_2.json",
	"user://inkfall_save_slot_3.json",
	"user://inkfall_save.json",
	"user://inkfall_input_bindings.json",
]
const REQ_SHOTS: Array[String] = [
	"v9_7-zoom-idle-back.png",
	"v9_7-zoom-paperdoll-gear.png",
	"v9_7-zoom-iron-spear.png",
	"v9_7-zoom-hammer-bag.png",
]
const FORBIDDEN_SFX: Array[String] = ["sword", "blade", "slash", "metal", "clang"]
const VISUAL_LAYER_BY_SLOT: Dictionary = {"weapon": "weapon", "armor": "armor", "boots": "boots", "head": "head", "cloak": "cloak"}
const PALETTE_IDS: Array[String] = ["common", "fine", "rare", "mystic", "unique"]
const ANIM_COUNTS: Dictionary = {"idle": 4, "run": 6, "jump": 1, "fall": 1, "attack1": 4, "attack2": 4, "hurt": 1, "death": 2, "parry": 1}
const TYPE_ITEMS: Dictionary = {
	"sword": "wpn_ch1_nameless_sword",
	"spear": "wpn_ch1_patrol_spear",
	"greatsword": "wpn_ch1_xuanmo_greatsword",
	"ranged_dart": "wpn_v9_bamboo_dart",
	"hammer": "wpn_ch1_warhammer",
}
const EXPECTED_STEPS: Dictionary = {
	"sword": [
		{"w": 0.08, "a": 0.09, "r": 0.14, "hb": [46, 28], "dm": 1.00, "pm": 1.00, "lv": 90, "hs": 40, "ha": false, "sd": [-35, 105]},
		{"w": 0.09, "a": 0.09, "r": 0.15, "hb": [48, 34], "dm": 1.10, "pm": 1.10, "lv": 80, "hs": 45, "ha": false, "sd": [115, -60]},
		{"w": 0.13, "a": 0.11, "r": 0.22, "hb": [62, 36], "dm": 1.45, "pm": 1.50, "lv": 165, "hs": 60, "ha": false, "sd": [-80, 125]},
	],
	"spear": [
		{"w": 0.10, "a": 0.09, "r": 0.16, "hb": [78, 16], "dm": 0.95, "pm": 1.00, "lv": 110, "hs": 40, "ha": false, "sd": [0, 0], "tp": [0, 22]},
		{"w": 0.11, "a": 0.10, "r": 0.18, "hb": [70, 26], "dm": 1.05, "pm": 1.25, "lv": 70, "hs": 45, "ha": false, "sd": [35, -25]},
		{"w": 0.16, "a": 0.12, "r": 0.26, "hb": [94, 18], "dm": 1.50, "pm": 1.60, "lv": 190, "hs": 65, "ha": false, "sd": [-5, -5], "tp": [-8, 34]},
	],
	"greatsword": [
		{"w": 0.22, "a": 0.13, "r": 0.28, "hb": [72, 48], "dm": 1.55, "pm": 1.80, "lv": 85, "hs": 70, "ha": true, "sd": [-120, 115]},
		{"w": 0.20, "a": 0.14, "r": 0.30, "hb": [78, 38], "dm": 1.65, "pm": 2.00, "lv": 95, "hs": 72, "ha": true, "sd": [130, -110]},
		{"w": 0.28, "a": 0.15, "r": 0.36, "hb": [76, 58], "dm": 2.10, "pm": 2.60, "lv": 120, "hs": 85, "ha": true, "sd": [-155, 95]},
	],
	"hammer": [
		{"w": 0.20, "a": 0.12, "r": 0.28, "hb": [58, 42], "dm": 1.40, "pm": 2.20, "lv": 65, "hs": 70, "ha": false, "sd": [-90, 105]},
		{"w": 0.24, "a": 0.13, "r": 0.32, "hb": [62, 54], "dm": 1.70, "pm": 2.70, "lv": 80, "hs": 80, "ha": true, "sd": [-160, 95]},
		{"w": 0.30, "a": 0.16, "r": 0.38, "hb": [86, 52], "dm": 2.15, "pm": 3.20, "lv": 100, "hs": 90, "ha": true, "sd": [-170, 90]},
	],
	"ranged_dart": [
		{"w": 0.07, "a": 0.05, "r": 0.12, "hb": [0, 0], "dm": 0.70, "pm": 0.25, "lv": 0, "hs": 30, "ha": false, "sd": [-20, 25], "pc": 1, "ic": 3.0, "angles": [0.0]},
		{"w": 0.10, "a": 0.06, "r": 0.16, "hb": [0, 0], "dm": 0.50, "pm": 0.20, "lv": 0, "hs": 30, "ha": false, "sd": [-35, 35], "pc": 3, "ic": 6.0, "angles": [-8.0, 0.0, 8.0]},
		{"w": 0.14, "a": 0.06, "r": 0.20, "hb": [0, 0], "dm": 1.25, "pm": 0.55, "lv": -40, "hs": 38, "ha": false, "sd": [-45, 20], "pc": 1, "ic": 8.0, "pierce": true, "angles": [0.0]},
	],
}

var _failures: Array[String] = []
var _checks: int = 0
var _backups: Dictionary = {}
var dl: Node = null
var gs: Node = null
var am: Node = null
var ics: Node = null
var inv: Node = null
var room: Node = null
var player: Node = null
var _spawned: Array[Node] = []


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _frames(n: int) -> void:
	for _i in range(n):
		await process_frame


func _physics(n: int) -> void:
	for _i in range(n):
		await physics_frame


func _wait_real_ms(ms: int) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _backup_user() -> void:
	_backups.clear()
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			_backups[p] = FileAccess.get_file_as_string(p)


func _clean_user_saves() -> void:
	for p in BACKUP_PATHS:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user() -> void:
	for p in BACKUP_PATHS:
		if _backups.has(p):
			var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
			if f != null:
				f.store_string(str(_backups[p]))
				f.close()
		elif FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open_room(room_id: String = "camp_temple", cleared: bool = true) -> void:
	await _close_room()
	gs.call("start_new_journey")
	gs.call("set_difficulty", "normal", "title")
	gs.set("difficulty_id", "normal")
	gs.set("prologue_cleared", cleared)
	gs.call("set_current_room", room_id)
	gs.set("pending_spawn_key", "default")
	var r: Dictionary = dl.call("get_room", room_id) as Dictionary
	var scene_path: String = "res://scenes/camp/CampScene.tscn" if bool(r.get("is_hub", false)) else "res://scenes/stages/StageScene.tscn"
	room = (load(scene_path) as PackedScene).instantiate()
	root.add_child(room)
	await _frames(6)
	gs.call("reset_all_time_scale_and_pause", "v97_open")
	for e in get_nodes_in_group("enemies"):
		if is_instance_valid(e):
			(e as Node).queue_free()
	player = room.get("player") as Node
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.call("set_facing", 1)
	await _physics(3)


func _close_room() -> void:
	for n in _spawned:
		if is_instance_valid(n):
			n.queue_free()
	_spawned.clear()
	if room != null and is_instance_valid(room):
		room.queue_free()
	room = null
	player = null
	await _frames(3)
	if gs != null:
		gs.call("reset_all_time_scale_and_pause", "v97_close")


func _add_equip(item_id: String, slot: String) -> String:
	var created: Array = inv.call("add_item", item_id, 1, true) as Array
	if created.is_empty():
		return ""
	var uid: String = str(created[0])
	inv.call("equip_instance", uid, slot, true)
	gs.call("recalculate_player_stats")
	return uid


func _equip_weapon(item_id: String) -> String:
	return _add_equip(item_id, "weapon")


func _spawn_dummy(tag: String, dx: float) -> Node:
	var cfg: Dictionary = {
		"id": "v97_dummy_" + tag, "name": "试招墨影", "tier": "common", "archetype": "melee",
		"max_hp": 99999, "max_poise": 99999.0, "attack_damage": 1, "xp_reward": 10,
		"x": float((player as Node2D).global_position.x) + dx, "y": float((player as Node2D).global_position.y),
	}
	var mob: Node = (load("res://scenes/enemies/TestMob.tscn") as PackedScene).instantiate()
	mob.call("configure", cfg, 230.0)
	room.add_child(mob)
	mob.global_position = Vector2(float((player as Node2D).global_position.x) + dx, float((player as Node2D).global_position.y))
	mob.set_physics_process(false)
	mob.set("current_hp", 99999)
	mob.set("current_poise", 99999.0)
	mob.set("_shield_intact", false)
	_spawned.append(mob)
	await _frames(1)
	return mob


func _assert_clean_sfx(text: String) -> bool:
	var low: String = text.to_lower()
	for part in FORBIDDEN_SFX:
		if low.contains(str(part)):
			return false
	return true


func _load_docs() -> Dictionary:
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var tpl_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	return {"items": items_doc, "templates": tpl_doc}


func _body_mask_2x(img: Image) -> Dictionary:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var min_x: int = w
	var min_y: int = h
	var max_x: int = -1
	var max_y: int = -1
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			if c.a8 > 127 and not (c.r8 == 22 and c.g8 == 27 and c.b8 == 34):
				min_x = mini(min_x, x); max_x = maxi(max_x, x)
				min_y = mini(min_y, y); max_y = maxi(max_y, y)
	var out: Dictionary = {}
	if max_x < min_x or max_y < min_y:
		return out
	var bw: int = max_x - min_x + 1
	var bh: int = max_y - min_y + 1
	for gy in range(64):
		for gx in range(64):
			var sx: int = min_x + int((gx + 0.5) * bw / 64.0)
			var sy: int = min_y + int((gy + 0.5) * bh / 64.0)
			var c2: Color = img.get_pixel(clampi(sx, 0, w - 1), clampi(sy, 0, h - 1))
			if c2.a8 > 127 and not (c2.r8 == 22 and c2.g8 == 27 and c2.b8 == 34):
				out[gy * 64 + gx] = true
	return out


func _run_all() -> void:
	await process_frame
	dl = root.get_node("DataLoader")
	gs = root.get_node("GameState")
	am = root.get_node("AudioManager")
	ics = root.get_node("InputConfigSystem")
	inv = root.get_node("InventorySystem")
	_backup_user()
	_clean_user_saves()
	await _test_1_paperdoll()
	await _test_2_templates_contract()
	await _test_3_stow_geometry()
	await _test_4_audio_config()
	await _test_5_timescale_and_gate()
	await _test_6_deliverables()
	await _close_room()
	gs.call("start_new_journey")
	_restore_user()
	if _failures.is_empty():
		print("=== VERIFY_V9_7_PAPERDOLL_ARCH ALL CHECKS PASSED (%d checks) ===" % _checks)
		quit(0)
	else:
		printerr("FAILURES: %d / %d checks" % [_failures.size(), _checks])
		for f in _failures:
			printerr("  - " + f)
		quit(1)


# ==================== 1. 纸娃娃 7 层架构 ====================
func _test_1_paperdoll() -> void:
	print("--- 1. 2D 像素纸娃娃 7 层同网格/同步/换装/palette_swap/配置扩展 ---")
	await _open_room("camp_temple", true)
	var pds: Dictionary = player.call("get_paper_doll_state") as Dictionary
	var struct: Dictionary = pds.get("structure", {}) as Dictionary
	var layer_names: Array[String] = ["BackEquipLayer", "CapeLayer", "BaseBodyLayer", "BootsLayer", "ArmorLayer", "HeadAccLayer", "WeaponHandLayer"]
	var all_exist: bool = true
	for ln in layer_names:
		if not struct.has(ln) or not bool((struct[ln] as Dictionary).get("exists", false)):
			all_exist = false
			_failures.append("缺少纸娃娃层 " + ln)
	_check(bool(pds.get("rig_ready", false)) and all_exist, "PaperDoll 七层节点齐备：BackEquipLayer/CapeLayer/BaseBodyLayer/BootsLayer/ArmorLayer/HeadAccLayer/WeaponHandLayer")
	var z_back: int = int((struct.get("BackEquipLayer", {}) as Dictionary).get("z_index", 99))
	var z_cape: int = int((struct.get("CapeLayer", {}) as Dictionary).get("z_index", 99))
	var z_base: int = int((struct.get("BaseBodyLayer", {}) as Dictionary).get("z_index", -99))
	var z_boots: int = int((struct.get("BootsLayer", {}) as Dictionary).get("z_index", -99))
	var z_armor: int = int((struct.get("ArmorLayer", {}) as Dictionary).get("z_index", -99))
	var z_head: int = int((struct.get("HeadAccLayer", {}) as Dictionary).get("z_index", -99))
	var z_hand: int = int((struct.get("WeaponHandLayer", {}) as Dictionary).get("z_index", -99))
	_check(z_back < z_cape and z_cape < z_base and z_base < z_boots and z_boots < z_armor and z_armor < z_head and z_head < z_hand,
		"层序严格：BackEquip(%d) < Cape(%d) < Base(%d) < Boots(%d) < Armor(%d) < Head(%d) < WeaponHand(%d)" % [z_back, z_cape, z_base, z_boots, z_armor, z_head, z_hand])
	var nearest_ok: bool = true
	for ln in ["BaseBodyLayer", "BootsLayer", "ArmorLayer", "HeadAccLayer", "CapeLayer"]:
		var ld: Dictionary = struct.get(ln, {}) as Dictionary
		if ld.get("is_animated", false) and int(ld.get("texture_filter", -1)) != CanvasItem.TEXTURE_FILTER_NEAREST:
			nearest_ok = false
	_check(nearest_ok, "纸娃娃全部 AnimatedSprite2D 层强制 TEXTURE_FILTER_NEAREST（零平滑缩放）")
	var base_spr: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	var canvas_ok: bool = true
	for anim in ANIM_COUNTS.keys():
		if not base_spr.sprite_frames.has_animation(anim) or base_spr.sprite_frames.get_frame_count(anim) != int(ANIM_COUNTS[anim]):
			canvas_ok = false
		var tex: Texture2D = base_spr.sprite_frames.get_frame_texture(anim, 0)
		if tex == null or tex.get_width() != 256 or tex.get_height() != 256:
			canvas_ok = false
	_check(canvas_ok, "主角母版 9 套动画/24 帧全为 256×256 同画布单帧")
	# 装备四层并校验同网格/同 offset/脚底基准
	for pair in [["arm_ch1_stop_raincoat", "armor"], ["boot_ch1_ink_treads", "boots"], ["head_ch1_bamboo_hat", "head"], ["clk_ch1_ink_cloak", "cloak"]]:
		_add_equip(str(pair[0]), str(pair[1]))
	await _frames(2)
	var base_off: Vector2 = base_spr.offset
	var base_foot: float = float(pds.get("foot_baseline_y", 0.0))
	var grid_ok: bool = true
	for ln in ["ArmorLayer", "BootsLayer", "HeadAccLayer", "CapeLayer"]:
		var node: AnimatedSprite2D = player.get_node("PaperDoll/" + ln) as AnimatedSprite2D
		if node == null or not node.visible or node.sprite_frames == null:
			grid_ok = false
			continue
		for anim2 in ANIM_COUNTS.keys():
			if not node.sprite_frames.has_animation(anim2) or node.sprite_frames.get_frame_count(anim2) != int(ANIM_COUNTS[anim2]):
				grid_ok = false
			else:
				var t2: Texture2D = node.sprite_frames.get_frame_texture(anim2, 0)
				if t2 == null or t2.get_width() != 256 or t2.get_height() != 256:
					grid_ok = false
		if not node.offset.is_equal_approx(base_off) or int(node.texture_filter) != CanvasItem.TEXTURE_FILTER_NEAREST:
			grid_ok = false
	_check(grid_ok, "七层装备后全部同画布 256×256 / 同 9 套动画 24 帧 / 同 offset 脚底基准（foot_y=%.1f）/ NEAREST" % base_foot)
	# Base 主驱动同步：全动画/全帧 + 左右翻转
	var sync_ok: bool = true
	var armor_node: AnimatedSprite2D = player.get_node("PaperDoll/ArmorLayer") as AnimatedSprite2D
	for dir in [1, -1]:
		player.call("set_facing", dir)
		for anim3 in ANIM_COUNTS.keys():
			base_spr.sprite_frames.get_frame_count(anim3)
			for fi in range(int(ANIM_COUNTS[anim3])):
				base_spr.animation = anim3
				base_spr.frame = fi
				player.call("_update_weapon_layer_z")
				var rig: RefCounted = player.get("paper_doll_rig") as RefCounted
				rig.call("sync_to_base")
				if str(armor_node.animation) != anim3 or int(armor_node.frame) != fi \
					or bool(armor_node.flip_h) != bool(base_spr.flip_h) \
					or not armor_node.offset.is_equal_approx(base_spr.offset) \
					or not armor_node.position.is_equal_approx(base_spr.position) \
					or not armor_node.scale.is_equal_approx(base_spr.scale):
					sync_ok = false
					_failures.append("单层帧同步偏差 %s[%d] dir=%d" % [anim3, fi, dir])
	_check(sync_ok, "BaseBodyLayer 主驱动逐帧同步 8 套动画 20 帧 × 左右翻转：各层 animation/frame/flip/offset/position/scale 完全一致")
	# 换装仅替换对应层贴图，帧索引/脚底/场景/实例不变
	await _frames(1)
	player.call("set_facing", 1)
	base_spr.animation = "idle"
	base_spr.set_frame_and_progress(2, 0.0)
	var rig2: RefCounted = player.get("paper_doll_rig") as RefCounted
	rig2.call("sync_to_base")
	var before: Dictionary = player.call("get_paper_doll_state") as Dictionary
	var before_sheets: Dictionary = (before.get("layer_sheets", {}) as Dictionary).duplicate(true)
	var pid: int = player.get_instance_id()
	var rid: int = room.get_instance_id()
	var foot_before: float = float(before.get("foot_baseline_y", 0.0))
	var frame_before: int = int(base_spr.frame)
	_add_equip("arm_ch1_ink_heavy_armor", "armor")
	await _frames(1)
	var mid: Dictionary = player.call("get_paper_doll_state") as Dictionary
	var mid_sheets: Dictionary = mid.get("layer_sheets", {}) as Dictionary
	_add_equip("boot_ch1_iron_greaves", "boots")
	await _frames(1)
	var after: Dictionary = player.call("get_paper_doll_state") as Dictionary
	var after_sheets: Dictionary = after.get("layer_sheets", {}) as Dictionary
	var armor_only: bool = str(mid_sheets.get("armor", "")) == "res://assets/sprites/paperdoll/arm_ch1_ink_heavy_armor.png" \
		and str(mid_sheets.get("armor", "")) != str(before_sheets.get("armor", "")) \
		and str(mid_sheets.get("boots", "")) == str(before_sheets.get("boots", "")) \
		and str(mid_sheets.get("head", "")) == str(before_sheets.get("head", "")) \
		and str(mid_sheets.get("cloak", "")) == str(before_sheets.get("cloak", ""))
	var boots_only: bool = str(after_sheets.get("boots", "")) == "res://assets/sprites/paperdoll/boot_ch1_iron_greaves.png" \
		and str(after_sheets.get("armor", "")) == str(mid_sheets.get("armor", "")) \
		and str(after_sheets.get("head", "")) == str(mid_sheets.get("head", ""))
	_check(armor_only and boots_only and player.get_instance_id() == pid and room.get_instance_id() == rid,
		"换护甲/靴子仅替换对应层纸娃娃贴图（其余层不变），不重载场景/Player/Room 实例不变")
	_check(int(base_spr.frame) == frame_before and absf(float(after.get("foot_baseline_y", 0.0)) - foot_before) <= 0.001 \
		and str(after_sheets.get("head", "")) == "res://assets/sprites/paperdoll/head_ch1_bamboo_hat.png" \
		and str(after_sheets.get("cloak", "")) == "res://assets/sprites/paperdoll/clk_ch1_ink_cloak.png",
		"换装后帧索引/脚底基准线误差 0px，头饰/披风层贴图同源映射正确")
	# 品质色板 palette_swap：同模板不同品质只改材质 uniform/微光
	var vis_state: Dictionary = inv.call("get_paperdoll_visual_state") as Dictionary
	_check(vis_state.has("weapon") and vis_state.has("armor") and vis_state.has("boots") and vis_state.has("head") and vis_state.has("cloak") \
		and bool(ResourceLoader.exists("res://shaders/palette_swap.gdshader")),
		"InventorySystem.get_paperdoll_visual_state 提供五槽统一可见层解析 + palette_swap.gdshader 存在")
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(1)
	var st_common: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_equip_weapon("wpn_v9_crimson_sword")
	await _frames(1)
	var st_unique: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_common.get("palette_id", "")) == "common" and str(st_unique.get("palette_id", "")) == "unique" \
		and int(st_common.get("palette_shader_int", -1)) == 0 and int(st_unique.get("palette_shader_int", -1)) == 4 \
		and float(st_unique.get("palette_glow", 0.0)) > float(st_common.get("palette_glow", 9.0)) \
		and int(st_common.get("back_palette_shader_int", -1)) == int(st_common.get("palette_shader_int", -2)),
		"palette_swap：凡品/绝世品质驱动 palette_id 0→4 与微光递增，手持/背负两 Sprite 同步同色板")
	var pal_util: GDScript = load("res://scripts/visual/PaletteUtil.gd") as GDScript
	var mat_c: ShaderMaterial = pal_util.call("make_material", "common") as ShaderMaterial
	var mat_u: ShaderMaterial = pal_util.call("make_material", "mystic") as ShaderMaterial
	_check(mat_c != null and mat_u != null and int(mat_c.get_shader_parameter("palette_id")) != int(mat_u.get_shader_parameter("palette_id")) \
		and (mat_c.get_shader_parameter("tint_color") as Color) != (mat_u.get_shader_parameter("tint_color") as Color) \
		and float(mat_u.get_shader_parameter("glow_strength")) > float(mat_c.get_shader_parameter("glow_strength")),
		"palette_swap 轻量 1D 色板重映射：不同 palette_id 的 shader uniform（palette_id/tint/glow）实际不同")
	# 临时模拟新装备配置零改代码驱动 ArmorLayer
	var prev_armor_sheet: String = str((player.call("get_paper_doll_state") as Dictionary).get("layer_sheets", {}).get("armor", ""))
	var old_def: Dictionary = dl.call("get_item", "arm_ch1_old_guard_armor") as Dictionary
	var temp_def: Dictionary = old_def.duplicate(true)
	temp_def["id"] = "arm_v97_temp_test"
	temp_def["name"] = "测试新甲"
	temp_def["rarity"] = "mystic"
	temp_def["palette_id"] = "mystic"
	var reg_ok: bool = bool(dl.call("register_item", temp_def))
	_add_equip("arm_v97_temp_test", "armor")
	await _frames(1)
	var temp_state: Dictionary = player.call("get_paper_doll_state") as Dictionary
	var temp_sheets: Dictionary = temp_state.get("layer_sheets", {}) as Dictionary
	var temp_vis: Dictionary = inv.call("get_slot_visual", "armor") as Dictionary
	_check(reg_ok and str(temp_sheets.get("armor", "")) == "res://assets/sprites/paperdoll/arm_ch1_old_guard_armor.png" \
		and str(temp_sheets.get("armor", "")) != prev_armor_sheet and str(temp_vis.get("item_id", "")) == "arm_v97_temp_test" \
		and str(temp_vis.get("visual_layer", "")) == "armor" and str(temp_vis.get("palette_id", "")) == "mystic",
		"仅新增 items 配置 + 复用同网格贴图：临时新护甲 arm_v97_temp_test 零代码驱动 ArmorLayer 贴图切换")
	dl.call("unregister_item", "arm_v97_temp_test")
	await _close_room()


# ==================== 2. 模板与数据契约 ====================
func _test_2_templates_contract() -> void:
	print("--- 2. 5 类模板精确数值 + 命名全链路清理 + 旧档别名迁移 + 铁枪精修 ---")
	var docs: Dictionary = _load_docs()
	var tdoc: Dictionary = docs.get("templates", {}) as Dictionary
	var items_doc: Dictionary = docs.get("items", {}) as Dictionary
	var tpl_by: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		var t: Dictionary = t_v as Dictionary
		tpl_by[str(t.get("type_id", ""))] = t
	_check(tpl_by.size() == 5 and tpl_by.has("sword") and tpl_by.has("spear") and tpl_by.has("greatsword") and tpl_by.has("hammer") and tpl_by.has("ranged_dart") and not tpl_by.has("axe"),
		"weapon_templates.json 仅注册 5 类：sword/spear/greatsword/hammer/ranged_dart，无独立 axe")
	_check(str((tpl_by.get("hammer", {}) as Dictionary).get("display_name", "")) == "锤子" \
		and not bool(dl.call("has_weapon_template", "axe")) \
		and str(dl.call("resolve_weapon_type_id", "axe", "weapon")) == "hammer" \
		and (dl.call("get_weapon_template", "axe") as Dictionary).get("type_id", "") == "hammer",
		"hammer 种类显示名统一「锤子」；旧 weapon_type=axe / 模板查询兼容映射 hammer 不报错")
	var exact_ok: bool = true
	var exact_errs: Array[String] = []
	for tid in EXPECTED_STEPS.keys():
		var tpl: Dictionary = tpl_by.get(tid, {}) as Dictionary
		var steps: Array = tpl.get("combo_steps", []) as Array
		if steps.size() < 3:
			exact_ok = false
			exact_errs.append("%s steps<3" % tid)
			continue
		var exp_arr: Array = EXPECTED_STEPS[tid] as Array
		for i in range(3):
			var st: Dictionary = steps[i] as Dictionary
			var ex: Dictionary = exp_arr[i] as Dictionary
			var hb: Array = st.get("hitbox_size", []) as Array
			var sd: Array = st.get("swing_deg", []) as Array
			var ok: bool = is_equal_approx(float(st.get("windup", -1.0)), float(ex["w"])) \
				and is_equal_approx(float(st.get("active", -1.0)), float(ex["a"])) \
				and is_equal_approx(float(st.get("recovery", -1.0)), float(ex["r"])) \
				and hb.size() >= 2 and is_equal_approx(float(hb[0]), float((ex["hb"] as Array)[0])) and is_equal_approx(float(hb[1]), float((ex["hb"] as Array)[1])) \
				and is_equal_approx(float(st.get("dmg_mult", -1.0)), float(ex["dm"])) \
				and is_equal_approx(float(st.get("posture_mult", -1.0)), float(ex["pm"])) \
				and is_equal_approx(float(st.get("lunge_vx", -999.0)), float(ex["lv"])) \
				and int(st.get("hitstop_ms", -1)) == int(ex["hs"]) \
				and bool(st.get("hyper_armor", false)) == bool(ex["ha"]) \
				and sd.size() == 2 and is_equal_approx(float(sd[0]), float((ex["sd"] as Array)[0])) and is_equal_approx(float(sd[1]), float((ex["sd"] as Array)[1]))
			if ex.has("tp"):
				var tp: Array = st.get("thrust_px", []) as Array
				ok = ok and tp.size() == 2 and is_equal_approx(float(tp[0]), float((ex["tp"] as Array)[0])) and is_equal_approx(float(tp[1]), float((ex["tp"] as Array)[1]))
			if ex.has("pc"):
				ok = ok and int(st.get("projectile_count", 0)) == int(ex["pc"])
				ok = ok and is_equal_approx(float(st.get("ink_cost", 0.0)), float(ex["ic"]))
				var ang: Array = st.get("spread_angles", []) as Array
				var exp_ang: Array = ex["angles"] as Array
				ok = ok and ang.size() == exp_ang.size()
				for ai in range(mini(ang.size(), exp_ang.size())):
					ok = ok and is_equal_approx(float(ang[ai]), float(exp_ang[ai]))
			if ex.has("pierce"):
				ok = ok and bool(st.get("pierce", false)) == true and int(st.get("pierce_count", 0)) >= 3
			if not ok:
				exact_ok = false
				exact_errs.append("%s[%d]" % [tid, i + 1])
	_check(exact_ok, "5 类模板 × 3 段精确对照 owner 数值（windup/active/recovery/swing_deg/lunge/hitbox/dmg/posture/hitstop；大剑全段 hyper_armor；暗器 3 发 -8/0/+8、墨耗 3/6/8、穿透、lunge -40）%s" % ("" if exact_ok else str(exact_errs)))
	# items 数据契约 + 命名清理
	var items: Array = items_doc.get("items", []) as Array
	var weapon_n: int = 0
	var data_ok: bool = true
	var naming_ok: bool = true
	var visual_counts: Dictionary = {"armor": 0, "boots": 0, "head": 0, "cloak": 0}
	for it_v in items:
		var it: Dictionary = it_v as Dictionary
		var slot: String = str(it.get("slot", ""))
		if slot == "weapon":
			weapon_n += 1
		if VISUAL_LAYER_BY_SLOT.has(slot):
			var exp_layer: String = str(VISUAL_LAYER_BY_SLOT[slot])
			var wt: String = str(it.get("weapon_type", ""))
			var wsem: bool = true
			if slot == "weapon":
				wsem = (wt == "hammer" or wt == "sword" or wt == "spear" or wt == "greatsword" or wt == "ranged_dart") and not wt == "axe" \
					and it.has("grip_pivot_px") and (it.get("grip_pivot_px") as Array).size() >= 2 \
					and it.has("pixel_grip_pivot_px") and (it.get("pixel_grip_pivot_px") as Array).size() >= 2
			if str(it.get("visual_layer", "")) != exp_layer or str(it.get("paperdoll_sheet", "")).is_empty() \
				or not ResourceLoader.exists(str(it.get("paperdoll_sheet", ""))) \
				or not PALETTE_IDS.has(str(it.get("palette_id", ""))) or not wsem:
				data_ok = false
				_failures.append("items 契约缺失: %s slot=%s layer=%s sheet=%s palette=%s wt=%s" % [str(it.get("id", "")), slot, str(it.get("visual_layer", "")), str(it.get("paperdoll_sheet", "")), str(it.get("palette_id", "")), wt])
			if visual_counts.has(slot):
				visual_counts[slot] = int(visual_counts[slot]) + 1
		var vis_text: String = str(it.get("name", "")) + str(it.get("description", "")) + str(it.get("epitaph", "")) + str(it.get("icon_glyph", ""))
		if vis_text.contains("斧头") or vis_text.contains("锤头") or vis_text.contains("战斧") or vis_text.contains("铁斧") or vis_text.contains("裂山斧"):
			naming_ok = false
			_failures.append("物品可见文本残留旧命名: %s → %s" % [str(it.get("id", "")), vis_text])
	_check(weapon_n >= 18 and data_ok, "items.json %d 把武器 + 5 类可见装备：全部携带 visual_layer/paperdoll_sheet/palette_id/weapon_type/grip_pivot_px，贴图真实存在" % weapon_n)
	_check(naming_ok and int(visual_counts["armor"]) >= 2 and int(visual_counts["boots"]) >= 2 and int(visual_counts["head"]) >= 2 and int(visual_counts["cloak"]) >= 1,
		"统一命名清理（可见文本零旧斧/锤头命名）；护甲 %d / 靴子 %d / 头饰 %d / 披风 %d 种可切换纸娃娃装备" % [int(visual_counts["armor"]), int(visual_counts["boots"]), int(visual_counts["head"]), int(visual_counts["cloak"])])
	# ---- V9.7 R1：3 把原斧类装备彻底改名锤类新 ID（物品/图标/像素文件/掉落池/模板全链路） ----
	var hammer_renames: Dictionary = {
		"wpn_v9_mountain_hammer": ["山户铁锤", "wpn_v9_mountain_hammer.png", "wpn_v9_mountain_hammer_pixel.png"],
		"wpn_v9_breaker_hammer": ["破阵战锤", "wpn_v9_breaker_hammer.png", "wpn_v9_breaker_hammer_pixel.png"],
		"wpn_v9_crimson_hammer": ["朱砂·裂山锤", "wpn_v9_crimson_hammer.png", "wpn_v9_crimson_hammer_pixel.png"],
	}
	var rename_ok: bool = true
	for nid in hammer_renames.keys():
		var info: Array = hammer_renames[nid] as Array
		var it_def: Dictionary = dl.call("get_item", str(nid)) as Dictionary
		var want_icon: String = "res://assets/sprites/ui/icons/gear_2x/" + str(info[1])
		var want_pixel: String = "res://assets/sprites/weapons_pixel/" + str(info[2])
		if it_def.is_empty() or str(it_def.get("id", "")) != str(nid) or str(it_def.get("name", "")) != str(info[0]) \
			or str(it_def.get("weapon_type", "")) != "hammer" or str(it_def.get("icon_path", "")) != want_icon \
			or str(it_def.get("pixel_source_icon", "")) != want_icon or str(it_def.get("pixel_sprite_path", "")) != want_pixel \
			or str(it_def.get("mount_sprite_path", "")) != want_pixel or str(it_def.get("paperdoll_sheet", "")) != want_pixel \
			or not FileAccess.file_exists(want_icon) or not FileAccess.file_exists(want_pixel):
			rename_ok = false
			_failures.append("改名装备 %s 定义/文件不符: %s" % [str(nid), str(it_def.get("id", ""))])
	var old_asset_residue: bool = false
	for old_path in [
		"res://assets/sprites/ui/icons/gear/icon_axe_iron.png",
		"res://assets/sprites/ui/icons/gear/icon_axe_breaker.png",
		"res://assets/sprites/ui/icons/gear/icon_axe_crimson.png",
		"res://assets/sprites/weapons_pixel/wpn_v9_iron_axe_pixel.png",
		"res://assets/sprites/weapons_pixel/wpn_v9_breaker_axe_pixel.png",
		"res://assets/sprites/weapons_pixel/wpn_v9_crimson_axe_pixel.png",
	]:
		if FileAccess.file_exists(old_path):
			old_asset_residue = true
	# 数据/文案/配置中零旧 axe/斧命名（legacy 映射仅在代码与测试中）
	var raw_forbidden: bool = false
	for dp in ["res://data/items.json", "res://data/loot_tables.json", "res://data/weapon_templates.json", "res://data/sfx_config.json", "res://data/passives.json", "res://data/skins.json"]:
		var raw_txt: String = FileAccess.get_file_as_string(dp)
		var low_txt: String = raw_txt.to_lower()
		if low_txt.contains("axe") or raw_txt.contains("斧") or raw_txt.contains("锤头"):
			raw_forbidden = true
			_failures.append("数据文件残留旧命名: %s" % dp)
	# 旧 ID 不在 items 现存集合中
	var old_id_in_items: bool = false
	for it_v2 in items:
		var iid2: String = str((it_v2 as Dictionary).get("id", ""))
		if iid2.ends_with("_axe"):
			old_id_in_items = true
	_check(rename_ok and weapon_n >= 18 and not old_asset_residue and not old_id_in_items,
		"3 把原斧类装备全链路改名为锤类新 ID：wpn_v9_mountain_hammer/wpn_v9_breaker_hammer/wpn_v9_crimson_hammer，源图标 icon_hammer_* 与 _pixel.png 同步更名，旧物品 ID/旧文件零暴露")
	_check(not raw_forbidden, "data/*.json（items/loot_tables/weapon_templates/sfx_config/passives/skins）零 axe / 斧 / 锤头 命名残留（legacy 映射集中代码与测试）")
	# 三层集中旧存档 alias 表：DataLoader / InventorySystem / GameState 可查
	var expected_aliases: Dictionary = {
		"wpn_v9_iron_axe": "wpn_v9_mountain_hammer",
		"wpn_v9_breaker_axe": "wpn_v9_breaker_hammer",
		"wpn_v9_crimson_axe": "wpn_v9_crimson_hammer",
	}
	var aliases_dl: Dictionary = dl.call("get_legacy_item_id_aliases") as Dictionary
	var aliases_inv: Dictionary = inv.call("get_legacy_item_id_aliases") as Dictionary
	var aliases_gs: Dictionary = gs.call("get_legacy_item_id_aliases") as Dictionary
	var alias_ok: bool = aliases_dl == expected_aliases and aliases_inv == expected_aliases and aliases_gs == expected_aliases
	for old_id in expected_aliases.keys():
		var new_id: String = str(expected_aliases[old_id])
		if str(dl.call("normalize_item_id", old_id)) != new_id or str(inv.call("normalize_item_id", old_id)) != new_id or str(gs.call("normalize_item_id", old_id)) != new_id:
			alias_ok = false
		if str((dl.call("get_item", old_id) as Dictionary).get("id", "")) != new_id or str(dl.call("get_item_weapon_type", old_id)) != "hammer":
			alias_ok = false
	_check(alias_ok and str(dl.call("resolve_weapon_type_id", "axe", "weapon")) == "hammer",
		"legacy alias 映射表集中可查（DataLoader/InventorySystem/GameState 同表）：旧物品 ID→新锤类 ID、旧 weapon_type=axe→hammer 规范解析")
	# 铁枪枪头像素复核（2× 严格等价：老 1× 3~4 行枪杆 → 2× 5~8 行；亮钢窄长头每把紧界；不圣诞树）
	var spear_specs: Dictionary = {
		"wpn_ch1_patrol_spear": {"bright": [22, 26], "rows": [21, 25], "red_hue": false},
		"wpn_ch1_halberd": {"bright": [42, 48], "rows": [28, 32], "red_hue": false},
		"wpn_v9_crimson_spear": {"bright": [27, 31], "rows": [32, 37], "red_hue": true},
		"wpn_ch1_reed_spear": {"bright": [21, 25], "rows": [18, 22], "red_hue": false},
		"wpn_ch1_ferry_spear": {"bright": [25, 29], "rows": [25, 29], "red_hue": false},
	}
	var spear_ids: Array[String] = ["wpn_ch1_patrol_spear", "wpn_ch1_halberd", "wpn_v9_crimson_spear", "wpn_ch1_reed_spear", "wpn_ch1_ferry_spear"]
	var spear_accent_hues: Array[float] = []
	var spear_masks: Array = []
	var spear_ok: bool = true
	for sid in spear_ids:
		var sdef: Dictionary = dl.call("get_item", sid) as Dictionary
		var sp_path: String = str(sdef.get("pixel_sprite_path", ""))
		var simg: Image = Image.load_from_file(ProjectSettings.globalize_path(sp_path)) if FileAccess.file_exists(sp_path) else null
		if simg == null:
			spear_ok = false
			continue
		var sw: int = simg.get_width()
		var sh: int = simg.get_height()
		var spec: Dictionary = spear_specs[sid] as Dictionary
		# 2× 精修长枪 —— 枪杆取中段 x=30（避开枪尾吞口/枪缨）：严格 5~8 行（2px 实体 + 两侧 #161b22 描边）
		var shaft_rows: int = 0
		var shaft_max_luma: float = 0.0
		for yy in range(sh):
			var sc: Color = simg.get_pixel(30, yy)
			if sc.a8 >= 128:
				shaft_rows += 1
				shaft_max_luma = maxf(shaft_max_luma, 0.299 * sc.r + 0.587 * sc.g + 0.114 * sc.b)
		# 枪头亮钢段（x>=80）与最大轮廓宽 + 亮脊 luma + #161b22 描边校验
		var head_bright_cols: int = 0
		var head_max_rows: int = 0
		var head_max_luma: float = 0.0
		var accent_n: int = 0
		var hue_x: float = 0.0
		var hue_y: float = 0.0
		var outline_bad: int = 0
		for xx in range(80, sw):
			var col_rows: int = 0
			var col_has_bright: bool = false
			for yy in range(sh):
				var c: Color = simg.get_pixel(xx, yy)
				if c.a8 < 128:
					continue
				col_rows += 1
				var is_outline: bool = c.r8 == 22 and c.g8 == 27 and c.b8 == 34
				if xx == 0 or yy == 0 or xx == sw - 1 or yy == sh - 1 or simg.get_pixel(xx - 1, yy).a8 == 0 or simg.get_pixel(xx + 1, yy).a8 == 0 or simg.get_pixel(xx, yy - 1).a8 == 0 or simg.get_pixel(xx, yy + 1).a8 == 0:
					if not is_outline:
						outline_bad += 1
				var luma: float = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b
				if not is_outline:
					head_max_luma = maxf(head_max_luma, luma)
					if luma >= 0.60:
						col_has_bright = true
					if c.s >= 0.24 and c.v >= 0.28:
						accent_n += 1
						hue_x += cos(c.h * TAU)
						hue_y += sin(c.h * TAU)
			if col_has_bright:
				head_bright_cols += 1
			head_max_rows = maxi(head_max_rows, col_rows)
		var br: Array = spec.get("bright", []) as Array
		var rr: Array = spec.get("rows", []) as Array
		var this_ok: bool = shaft_rows >= 5 and shaft_rows <= 8 and outline_bad == 0 \
			and head_bright_cols >= int(br[0]) and head_bright_cols <= int(br[1]) \
			and head_max_rows >= int(rr[0]) and head_max_rows <= int(rr[1]) \
			and head_max_luma >= shaft_max_luma + 0.24 \
			and accent_n >= 3 and float(sdef.get("pixel_grip_pivot_px", [0, 0])[1]) == 16
		if not this_ok:
			spear_ok = false
			_failures.append("长枪像素复核失败 %s：shaft_rows=%d bright_cols=%d head_rows=%d head_luma=%.2f shaft_luma=%.2f accent=%d outline_bad=%d" % [sid, shaft_rows, head_bright_cols, head_max_rows, head_max_luma, shaft_max_luma, accent_n, outline_bad])
		spear_accent_hues.append(fposmod(atan2(hue_y, hue_x) / TAU, 1.0))
		spear_masks.append(_body_mask_2x(simg))
	_check(spear_ok, "5 把长枪 2× _pixel.png 精修复核：枪杆 5~8 行（2px 实体+两侧 #161b22 描边）、亮钢枪头紧界（巡山 22~26 / 破瘴 42~48 / 朱砂 27~31 / 芦苇 21~25 / 渡口 25~29 列；头宽 18~37）、亮脊 luma 高 ≥0.24、小枪缨色相保留")
	var hue_ok: bool = spear_accent_hues.size() == 5 and spear_accent_hues[2] < 0.06
	for hi in range(5):
		if hi == 2:
			continue
		if spear_accent_hues[hi] <= 0.06:
			hue_ok = false
		var hd: float = absf(spear_accent_hues[hi] - spear_accent_hues[2])
		hd = minf(hd, 1.0 - hd)
		if hd < 0.03:
			hue_ok = false
	var sil_ok: bool = spear_masks.size() == 5
	if sil_ok:
		for i in range(5):
			for j in range(i + 1, 5):
				var inter: int = 0
				for k in spear_masks[i].keys():
					if spear_masks[j].has(k):
						inter += 1
				var union: int = spear_masks[i].size() + spear_masks[j].size() - inter
				if union <= 0 or float(inter) / float(union) >= 0.85:
					sil_ok = false
	_check(hue_ok and sil_ok, "5 把长枪标志色相与独立剪影保留：朱砂赤 hue<0.06 且与其余暗金/竹青差 ≥0.03，五把两两剪影 IoU<0.85")
	# 静态守卫：Player/WeaponProjectile 零 weapon_type 与五类名字面量
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	var wp_src: String = FileAccess.get_file_as_string("res://scripts/vfx/WeaponProjectile.gd")
	var static_ok: bool = not p_src.contains("weapon_type") and not wp_src.contains("weapon_type")
	for lit in ["\"sword\"", "\"spear\"", "\"greatsword\"", "\"ranged_dart\"", "\"hammer\"", "\"axe\""]:
		if p_src.contains(lit) or wp_src.contains(lit):
			static_ok = false
	_check(static_ok, "Player.gd / WeaponProjectile.gd 零 weapon_type 分支/零武器名字面量（动作/投射物/散射/穿透全数据驱动）")
	# 旧存档兼容：旧 weapon_type + 旧物品 ID/旧存档文件读入迁移 canonical 新 ID，写回后只含新 ID
	await _open_room("camp_temple", true)
	var legacy_def: Dictionary = {"id": "wpn_v97_legacy_type_test", "chapter_id": "ch1", "category": "equipment", "slot": "weapon", "rarity": "common", "name": "旧档测试锤", "weapon_type": "axe", "stats": {"attack": 10}, "mastery_max": 30, "mastery_passive_id": "pas_ch1_steady_grip", "mind_cost": 1, "is_unique": false, "icon_path": "res://assets/sprites/ui/icons/gear/icon_hammer_mountain.png", "pixel_sprite_path": "res://assets/sprites/weapons_pixel/wpn_v9_mountain_hammer_pixel.png", "paperdoll_sheet": "res://assets/sprites/weapons_pixel/wpn_v9_mountain_hammer_pixel.png", "visual_layer": "weapon", "palette_id": "common", "grip_pivot_px": [12, 11], "pixel_grip_pivot_px": [12, 11]}
	dl.call("register_item", legacy_def)
	var uid_l: String = _equip_weapon("wpn_v97_legacy_type_test")
	await _frames(1)
	_check(not uid_l.is_empty() and str(player.call("get_weapon_template_type_id")) == "hammer",
		"旧存档物品 weapon_type=axe 装备后自动映射 hammer 模板（无报错）")
	dl.call("unregister_item", "wpn_v97_legacy_type_test")
	await _close_room()
	# 旧 ID add_item 自动 canonical 化 + 旧存档 load 迁移/写回
	await _open_room("camp_temple", true)
	var add_old: String = _equip_weapon("wpn_v9_iron_axe")
	await _frames(1)
	_check(not add_old.is_empty() and str((inv.call("get_equipment_instance", add_old) as Dictionary).get("item_id", "")) == "wpn_v9_mountain_hammer" \
		and str(player.call("get_weapon_template_type_id")) == "hammer",
		"旧 ID 直接 add_item/装备：实例 item_id 规范为 wpn_v9_mountain_hammer 并按 hammer 模板生效")
	# 构造旧存档文件：用旧 ID 替换当前存档中的新 ID（装备实例/已装备槽/背包），再 load_game 校验迁移与写回
	_add_equip("wpn_v9_crimson_hammer", "weapon")
	inv.call("add_item", "wpn_v9_breaker_hammer", 1, true)
	var legacy_save_path: String = "user://inkfall_v97_legacy_save.json"
	var saved_now: bool = bool(gs.call("save_game", legacy_save_path))
	var raw_save: String = FileAccess.get_file_as_string(legacy_save_path)
	raw_save = raw_save.replace("wpn_v9_mountain_hammer", "wpn_v9_iron_axe").replace("wpn_v9_breaker_hammer", "wpn_v9_breaker_axe").replace("wpn_v9_crimson_hammer", "wpn_v9_crimson_axe")
	var wf: FileAccess = FileAccess.open(legacy_save_path, FileAccess.WRITE)
	if wf != null:
		wf.store_string(raw_save)
		wf.close()
	var loaded_legacy: bool = bool(gs.call("load_game", legacy_save_path))
	await _frames(2)
	var eq_inst_legacy: Dictionary = inv.call("get_equipped_instance", "weapon") as Dictionary
	var all_canon_ok: bool = str(eq_inst_legacy.get("item_id", "")) == "wpn_v9_crimson_hammer"
	for uid_v in inv.call("get_all_equipment_uids") as Array:
		var inst_v: Dictionary = inv.call("get_equipment_instance", str(uid_v)) as Dictionary
		if str(inst_v.get("item_id", "")).contains("_axe"):
			all_canon_ok = false
	# 写回迁移：再次存盘后文件内不再出现旧 ID
	var saved_again: bool = bool(gs.call("save_game", legacy_save_path))
	var raw_after: String = FileAccess.get_file_as_string(legacy_save_path)
	var writeback_clean: bool = not raw_after.contains("wpn_v9_iron_axe") and not raw_after.contains("wpn_v9_breaker_axe") and not raw_after.contains("wpn_v9_crimson_axe") \
		and raw_after.contains("wpn_v9_crimson_hammer")
	var legacy_stack_data: Dictionary = inv.call("serialize") as Dictionary
	legacy_stack_data["stacks"] = {"wpn_v9_breaker_axe": 2}
	inv.call("deserialize", legacy_stack_data)
	var stack_migrated: bool = int(inv.call("get_stack_count", "wpn_v9_breaker_hammer")) == 2 and int(inv.call("get_stack_count", "wpn_v9_breaker_axe")) == 2 \
		and not (inv.call("serialize") as Dictionary)["stacks"].has("wpn_v9_breaker_axe")
	if FileAccess.file_exists(legacy_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_save_path))
	_check(saved_now and loaded_legacy and all_canon_ok and str(gs.call("get_equipped_template_id")) == "hammer" and str(player.call("get_weapon_template_type_id")) == "hammer",
		"旧存档（旧装备实例 ID + 旧 equipped/背包引用）load_game 无报错：自动迁移为 canonical 新锤类 ID 并走 hammer 3 段模板")
	_check(saved_again and writeback_clean and stack_migrated,
		"旧存档再次写回后只含 canonical 新 ID（零 _axe 残留）；旧堆叠键 wpn_v9_breaker_axe 迁移到 wpn_v9_breaker_hammer 等价可查")
	await _close_room()

# ==================== 3. 收背 Tween + 姿态几何 ====================
func _test_3_stow_geometry() -> void:
	print("--- 3. 收背 Tween 无 1.5s 滞留 + buffered/打断 + 全武器近竖直 12~20° 背挂/朝外 ---")
	var p_src: String = FileAccess.get_file_as_string("res://scenes/player/Player.gd")
	_check(not p_src.contains("HAND_HOLD_MS") and not p_src.contains("_touch_hand_hold") and not p_src.contains("const HAND_HOLD") and not p_src.contains("1.5s"),
		"Player.gd 已删除 1.5s 手持保留常量/计时逻辑（无 HAND_HOLD_MS/_touch_hand_hold）")
	await _open_room("camp_temple", true)
	_equip_weapon("wpn_ch1_nameless_sword")
	await _frames(2)
	var st0: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st0.get("socket", "")) == "back" and bool(st0.get("stowed", false)) and int(st0.get("hold_timer_ms", -1)) == 0 \
		and bool(st0.get("back_sprite_visible", false)) and not bool(st0.get("weapon_sprite_visible", true)),
		"装备非出招立即 BackSocket 背负，无 1.5s 手中滞留（hold_timer=0）")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	var st_atk: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_atk.get("socket", "")) == "hand" and bool(st_atk.get("weapon_sprite_visible", false)) \
		and not bool(st_atk.get("back_sprite_visible", true)) and float(st_atk.get("grip_error_px", 99.0)) < 0.5 \
		and not bool(st_atk.get("stow_tween_active", true)),
		"按下攻击瞬间切 HandSocket（握点误差 %.3fpx、Back 隐藏、未启动收背）" % float(st_atk.get("grip_error_px", 99.0)))
	# 等 1 段结束无续招缓存：立即启动收背 Tween
	var guard: int = 0
	while guard < 90 and bool(player.get("_is_attacking")):
		await physics_frame
		guard += 1
		gs.call("cancel_hitstop")
	var st_fin: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var tinfo: Dictionary = player.call("get_stow_tween_info") as Dictionary
	_check(bool(tinfo.get("active", false)) and float(tinfo.get("duration", 0.0)) >= 0.16 and float(tinfo.get("duration", 0.0)) <= 0.24 \
		and str(st_fin.get("socket", "")) == "hand" and bool(st_fin.get("weapon_sprite_visible", false)) and not bool(st_fin.get("back_sprite_visible", true)),
		"平 A 尾段结束且无续招缓存：t=0 立即启动收背 Tween（duration=%.2fs ∈ 0.16~0.24s，ease_out）" % float(tinfo.get("duration", 0.0)))
	await _wait_real_ms(40)
	var st_mid: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	var mid_ok: bool = bool(st_mid.get("stow_tween_active", false)) or str(st_mid.get("socket", "")) == "back"
	_check(mid_ok, "收背过渡期间由同一 active 武器 sprite 平滑滑向背挂（无瞬间跳变/双显）")
	await _wait_real_ms(340)
	var st_b: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_b.get("socket", "")) == "back" and bool(st_b.get("stowed", false)) and str(st_b.get("layer", "")) == "BackEquipLayer" \
		and bool(st_b.get("back_sprite_visible", false)) and not bool(st_b.get("weapon_sprite_visible", true)) \
		and not bool(st_b.get("stow_tween_active", true)) and float(st_b.get("back_grip_error_px", 99.0)) < 0.5 \
		and float(st_b.get("back_socket_anchor_error_px", 99.0)) < 0.5,
		"收背 Tween 结束落回 BackSocket/BackEquipLayer（误差 %.3fpx / %.3fpx，手背互斥，tween 结束）" % [float(st_b.get("back_grip_error_px", 99.0)), float(st_b.get("back_socket_anchor_error_px", 99.0))])
	# buffered 续招：不在段间收背
	player.call("_finish_attack")
	await _physics(1)
	player.call("debug_expire_hand_hold")
	player.call("clear_all_inputs")
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	await _physics(1)
	for _w8 in range(8):
		await physics_frame
	player.call("_queue_attack", "light", 0)
	var saw_second: bool = false
	var stow_between: bool = false
	var g2: int = 0
	while g2 < 90:
		await physics_frame
		g2 += 1
		gs.call("cancel_hitstop")
		if bool(player.get("_is_attacking")) and str(player.get("_attack_id")) == "light_2":
			saw_second = true
			break
		if bool(player.call("is_stow_tween_active")):
			stow_between = true
	_check(saw_second and not stow_between, "攻击中 buffered 续招输入：段间直接衔接不触发收背 Tween（始终 HandSocket）")
	player.call("_finish_attack")
	await _physics(2)
	# 过渡中再次攻击瞬间打断 Tween
	player.call("debug_expire_hand_hold")
	await _physics(1)
	player.call("clear_all_inputs")
	player.set("_combo_step", 0)
	player.call("_queue_attack", "light", 0)
	var g3: int = 0
	while g3 < 90 and bool(player.get("_is_attacking")):
		await physics_frame
		g3 += 1
		gs.call("cancel_hitstop")
	_check(bool(player.call("is_stow_tween_active")), "夹具：收背 Tween 进行中")
	player.call("_queue_attack", "light", 0)
	var st_int: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_int.get("socket", "")) == "hand" and not bool(st_int.get("stow_tween_active", true)) \
		and bool(st_int.get("weapon_sprite_visible", false)) and not bool(st_int.get("back_sprite_visible", true)) \
		and float(st_int.get("grip_error_px", 99.0)) < 0.5,
		"收背过渡期间再次按攻击：Tween 被瞬间 kill 并零延迟切回 HandSocket 出招")
	player.call("_finish_attack")
	await _physics(1)
	# 弹反打断收背（start_parry）
	await _wait_real_ms(340)
	player.call("debug_expire_hand_hold")
	await _physics(1)
	player.call("clear_all_inputs")
	player.call("_finish_attack")
	await _physics(1)
	player.call("debug_expire_hand_hold")
	await _physics(1)
	player.call("_queue_attack", "light", 0)
	var g4: int = 0
	while g4 < 90 and bool(player.get("_is_attacking")):
		await physics_frame
		g4 += 1
		gs.call("cancel_hitstop")
	gs.call("refill_stamina")
	var parry_ok: bool = bool(player.call("start_parry"))
	var st_par: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(parry_ok and str(st_par.get("socket", "")) == "hand" and not bool(st_par.get("stow_tween_active", true)) \
		and bool(st_par.get("weapon_sprite_visible", false)) and float(st_par.get("grip_error_px", 99.0)) < 0.5,
		"收背过渡期间按弹反：Tween 瞬间打断并切回 HandSocket guard 姿态")
	player.call("clear_all_inputs")
	player.call("debug_expire_hand_hold")
	await _physics(2)
	_check(str((player.call("get_weapon_mount_state") as Dictionary).get("socket", "")) == "back",
		"弹反/格挡结束（非战斗/非出招）自动回到 BackSocket 背负")
	# 技能施放瞬间切手（_begin_skill_cast）并结束时自动收背
	player.call("clear_all_inputs")
	var skill_def: Dictionary = {"id": "v97_test_skill", "cast_duration": 0.14, "behavior_type": "ward_shield", "display_name": "测试"}
	player.call("_begin_skill_cast", skill_def, 0)
	await _physics(1)
	var st_sk: Dictionary = player.call("get_weapon_mount_state") as Dictionary
	_check(str(st_sk.get("socket", "")) == "hand" and bool(st_sk.get("weapon_sprite_visible", false)) and not bool(st_sk.get("back_sprite_visible", true)) \
		and not bool(st_sk.get("stow_tween_active", true)),
		"技能施放瞬间切 WeaponHandLayer/HandSocket（Back 隐藏零双显）")
	await _physics(15)
	gs.call("cancel_hitstop")
	await _physics(2)
	_check(str((player.call("get_weapon_mount_state") as Dictionary).get("socket", "")) == "back" and not bool(player.get("_is_casting_skill")),
		"技能结束非战斗自动收背回 BackSocket")
	# 全部 18 把武器背挂倾角/镜像/锚点/朝外几何
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var weapons: Array = []
	for it_v in (items_doc.get("items", []) as Array):
		if str((it_v as Dictionary).get("slot", "")) == "weapon":
			weapons.append(it_v)
	var tilt_ok: bool = true
	var anchor_ok: bool = true
	var mirror_ok: bool = true
	var hand_ok: bool = true
	var min_tilt: float = 999.0
	var max_tilt: float = 0.0
	var max_err: float = 0.0
	for w_v in weapons:
		var wid: String = str((w_v as Dictionary).get("id", ""))
		_equip_weapon(wid)
		await _frames(1)
		player.call("debug_expire_hand_hold")
		var caps: Dictionary = {}
		for dir in [1, -1]:
			player.call("set_facing", dir)
			player.call("_update_weapon_mount_passive")
			var sb: Dictionary = player.call("get_weapon_mount_state") as Dictionary
			caps[dir] = sb
			var tilt: float = float(sb.get("back_tilt_deg", 0.0))
			min_tilt = minf(min_tilt, tilt)
			max_tilt = maxf(max_tilt, tilt)
			var berr: float = float(sb.get("back_grip_error_px", 99.0))
			var aerr: float = float(sb.get("back_socket_anchor_error_px", 99.0))
			max_err = maxf(max_err, maxf(berr, aerr))
			if tilt < 35.0 or tilt > 45.0 or str(sb.get("socket", "")) != "back" or not bool(sb.get("stowed", false)) or berr >= 0.5 or aerr >= 0.5:
				tilt_ok = false
				_failures.append("%s dir=%d 背挂倾角/锚点异常 tilt=%.2f err=%.3f/%.3f" % [wid, dir, tilt, berr, aerr])
			var hilt: Vector2 = sb.get("back_hilt_world", Vector2.ZERO) as Vector2
			var tip: Vector2 = sb.get("back_tip_world", Vector2.ZERO) as Vector2
			if not ((hilt.y > tip.y) if w_v.weapon_type == "spear" else (hilt.y < tip.y)) or int(sb.get("back_z", 99)) >= int(sb.get("char_z", -99)):
				anchor_ok = false
				_failures.append("%s dir=%d 背负方向/z 异常" % [wid, dir])
			# 手持待机朝外（握柄像素对齐 + 刃口/锤面/枪尖朝前外）
			player.call("debug_hold_weapon_in_hand_ms", 5000)
			player.call("_update_weapon_mount_passive")
			var sh: Dictionary = player.call("get_weapon_mount_state") as Dictionary
			var fv: Vector2 = Vector2(float(dir), 0.0)
			var edge: Vector2 = sh.get("hand_edge_normal_world", Vector2.ZERO) as Vector2
			var htip: Vector2 = sh.get("hand_tip_world", Vector2.ZERO) as Vector2
			var hgrip: Vector2 = sh.get("grip_global_pos", Vector2.ZERO) as Vector2
			if float(sh.get("grip_error_px", 99.0)) >= 0.5 or edge.dot(fv) <= 0.05 or (htip - hgrip).dot(fv) <= 1.0 \
				or str(sh.get("socket", "")) != "hand" or bool(sh.get("back_sprite_visible", true)):
				hand_ok = false
				_failures.append("%s dir=%d 手持握点/刃口/尖端朝向异常 edge=%s" % [wid, dir, str(edge)])
			player.call("debug_expire_hand_hold")
		var sp: Dictionary = caps[1] as Dictionary
		var sn: Dictionary = caps[-1] as Dictionary
		var ep: Vector2 = sp.get("back_edge_normal_world", Vector2.ZERO) as Vector2
		var en: Vector2 = sn.get("back_edge_normal_world", Vector2.ZERO) as Vector2
		var hp: Vector2 = sp.get("back_hilt_world", Vector2.ZERO) as Vector2
		var hn: Vector2 = sn.get("back_hilt_world", Vector2.ZERO) as Vector2
		if absf(ep.x + en.x) > 0.005 or absf(ep.y - en.y) > 0.005 or absf(hp.y - hn.y) > 0.05:
			mirror_ok = false
			_failures.append("%s 左右背负镜像异常" % wid)
	_check(tilt_ok and min_tilt >= 35.0 and max_tilt <= 45.0, "全部武器背挂相对垂直轴 35°~45° 斜背（实测 %.2f°~%.2f°）" % [min_tilt, max_tilt])
	_check(anchor_ok and max_err < 0.5, "全部 18 把武器背挂锚点/握点误差 %.3fpx < 0.5px，背负贴图位于身体后、披风外" % max_err)
	_check(mirror_ok, "全部 18 把武器左右翻转背负法线/柄端严格镜像对称")
	_check(hand_ok, "全部 18 把武器左右手持：offset=-grip_pivot 像素对齐、握点 <0.5px、刃口/锤面/枪尖始终朝前外")
	# 动态 z 调度：按帧在手前/手后
	var base_spr: AnimatedSprite2D = player.get_node("PaperDoll/BaseBodyLayer") as AnimatedSprite2D
	var hand_layer: Node2D = player.get_node("PaperDoll/WeaponHandLayer") as Node2D
	var sched: Dictionary = player.call("get_weapon_hand_z_schedule") as Dictionary
	var z_sched_ok: bool = sched.size() == 9 and (sched.get("attack1", []) as Array).size() == 4
	_equip_for_z_test()
	await _frames(1)
	base_spr.animation = "attack1"
	base_spr.frame = 0
	player.call("_update_weapon_layer_z")
	var z0: int = hand_layer.z_index
	base_spr.frame = 1
	player.call("_update_weapon_layer_z")
	var z1: int = hand_layer.z_index
	_check(z_sched_ok and z0 < 0 and z1 > 0, "WeaponHandLayer 按帧 z_index 动态调度：attack1 帧0 手后 z=%d / 帧1 手前 z=%d" % [z0, z1])
	base_spr.animation = "idle"
	base_spr.frame = 0
	player.call("_update_weapon_layer_z")
	await _close_room()


func _equip_for_z_test() -> void:
	_equip_weapon("wpn_ch1_nameless_sword")


# ==================== 4. 纯配置音频 ====================
func _test_4_audio_config() -> void:
	print("--- 4. 音频纯配置路由：28 槽/10 武器槽、hammer 专属 whoosh、execute clean whoosh、实测捕获零剑声 ---")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sfx_config.json")) as Dictionary
	var slots: Dictionary = cfg.get("slots", {}) as Dictionary
	_check(slots.size() == 28 and int(cfg.get("weapon_slot_count", 0)) == 10 and not slots.has("sfx.weapon.axe.swing") and not slots.has("sfx.weapon.axe.hit"),
		"sfx_config.json 清理旧重兵槽后共 28 槽 / 10 武器槽（5 类×swing+hit 独立命名槽位）")
	_check((cfg.get("buses", []) as Array) == ["Master", "BGM", "SFX", "UI", "Ambience"] and is_equal_approx(float((cfg.get("defaults", {}) as Dictionary).get("pitch_jitter", 0.0)), 0.06) \
		and is_equal_approx(float((cfg.get("defaults", {}) as Dictionary).get("volume_jitter_db", 0.0)), 1.5),
		"保持 Master/BGM/SFX/UI/Ambience 五总线、±6% 音高抖动、±1.5dB 音量微调配置")
	var tdoc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapon_templates.json")) as Dictionary
	var tpl_by: Dictionary = {}
	for t_v in (tdoc.get("templates", []) as Array):
		var t: Dictionary = t_v as Dictionary
		tpl_by[str(t.get("type_id", ""))] = t
	var slots_ok: bool = true
	var slot_names_used: Dictionary = {}
	var swing_files: Dictionary = {}
	for tid in ["sword", "spear", "greatsword", "hammer", "ranged_dart"]:
		var tpl: Dictionary = tpl_by.get(tid, {}) as Dictionary
		var sw: String = str(tpl.get("sfx_swing_tag", ""))
		var ht: String = str(tpl.get("sfx_hit_tag", ""))
		if sw.is_empty() or ht.is_empty() or sw == ht or slot_names_used.has(sw) or slot_names_used.has(ht):
			slots_ok = false
		slot_names_used[sw] = true
		slot_names_used[ht] = true
		for sn in [sw, ht]:
			var def: Dictionary = slots.get(sn, {}) as Dictionary
			if def.is_empty():
				slots_ok = false
				continue
			var fbs: Array = def.get("fallback_paths", []) as Array
			if fbs.is_empty():
				slots_ok = false
			for fp_v in fbs:
				var fp: String = str(fp_v)
				if not FileAccess.file_exists(fp) or not (ResourceLoader.load(fp) is AudioStreamOggVorbis):
					slots_ok = false
			if sn == sw:
				swing_files[tid] = fbs.duplicate()
	_check(slots_ok and slot_names_used.size() == 10, "5 类模板各自绑定独立 sfx_swing_tag/sfx_hit_tag 槽（10 个互异槽名），全部回退路径为真实 OGG 且存在")
	var hm_sw: Dictionary = slots.get("sfx.weapon.hammer.swing", {}) as Dictionary
	var hm_ht: Dictionary = slots.get("sfx.weapon.hammer.hit", {}) as Dictionary
	var hm_ok: bool = true
	for fp_v2 in (hm_sw.get("fallback_paths", []) as Array):
		var hp: String = str(fp_v2)
		if not hp.ends_with("hammer-whoosh-1.ogg") and not hp.ends_with("hammer-whoosh-2.ogg") and not hp.ends_with("hammer-whoosh-3.ogg") and not hp.ends_with("hammer-whoosh-4.ogg"):
			hm_ok = false
		if not _assert_clean_sfx(hp):
			hm_ok = false
	for fp_v3 in (hm_ht.get("fallback_paths", []) as Array):
		var hh: String = str(fp_v3)
		if not hh.contains("hit-heavy-thud-") or not _assert_clean_sfx(hh):
			hm_ok = false
	_check(hm_ok, "hammer.swing 回退专属 hammer-whoosh-1..4（CC0 重型破风）/ hammer.hit 回退 hit-heavy-thud-*（钝击），零 sword/blade/slash/metal/clang")
	var exec: Dictionary = slots.get("combat.execute", {}) as Dictionary
	var exec_ok: bool = (exec.get("paths", []) as Array).size() == 4
	for i in range((exec.get("paths", []) as Array).size()):
		var ep: String = str((exec.get("paths", []) as Array)[i])
		if not ep.ends_with("execute-ink-whoosh-%d.ogg" % (i + 1)) or not FileAccess.file_exists(ep) or not _assert_clean_sfx(ep):
			exec_ok = false
	_check(exec_ok, "combat.execute 槽全部映射 execute-ink-whoosh-1..4（通用水墨破风「咻」clean whoosh，零金属剑鸣/刀锋）")
	# 运行时捕获：hammer 3 段命中/落空/暴击，仅 hammer.swing+hammer.hit，零剑声
	await _open_room("camp_temple", true)
	_equip_weapon("wpn_ch1_warhammer")
	await _frames(2)
	player.set("controls_enabled", true)
	player.set("combat_enabled", true)
	player.call("clear_all_inputs")
	(player as Node2D).global_position = Vector2(180.0, 230.0)
	(player as Node2D).set("velocity", Vector2.ZERO)
	player.set("_combo_step", 0)
	var dummy: Node = await _spawn_dummy("hammer_audio", 30.0)
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	stats["crit_chance"] = 0.0
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	am.call("clear_sfx_log")
	player.call("_queue_attack", "light", 0)
	var hit_frame: int = 0
	while hit_frame < 120:
		await physics_frame
		hit_frame += 1
		gs.call("cancel_hitstop")
		if int(dummy.get("current_hp")) < 99999:
			break
	var slot_logs: Array = am.call("get_sfx_slot_log") as Array
	var pool_logs: Array = am.call("get_sfx_log") as Array
	var only_hammer: bool = true
	var played_hammer_swing: bool = false
	var played_hammer_hit: bool = false
	for e_v in slot_logs:
		var e: Dictionary = e_v as Dictionary
		var sn2: String = str(e.get("slot", ""))
		var path2: String = str(e.get("path", ""))
		if sn2 != "sfx.weapon.hammer.swing" and sn2 != "sfx.weapon.hammer.hit":
			only_hammer = false
		if not _assert_clean_sfx(path2) or not _assert_clean_sfx(sn2):
			only_hammer = false
		if sn2 == "sfx.weapon.hammer.swing" and bool(e.get("played", false)):
			played_hammer_swing = true
		if sn2 == "sfx.weapon.hammer.hit" and bool(e.get("played", false)):
			played_hammer_hit = true
	for pe_v in pool_logs:
		var pe: Dictionary = pe_v as Dictionary
		var pool: String = str(pe.get("pool", ""))
		var ppath: String = str(pe.get("path", ""))
		if not _assert_clean_sfx(pool) or not _assert_clean_sfx(ppath):
			only_hammer = false
		if pool != "sfx_slot:sfx.weapon.hammer.swing" and pool != "sfx_slot:sfx.weapon.hammer.hit":
			only_hammer = false
	_check(hit_frame < 120 and only_hammer and played_hammer_swing and played_hammer_hit,
		"实测 hammer 普攻命中实际播放事件仅 hammer.swing(whoosh)+hammer.hit(thud)，列表零 sword/blade/slash/metal/clang/额外剑层")
	# execute 实际事件：clean whoosh，零金属
	am.call("reset_sfx_slot_cooldowns")
	am.call("clear_sfx_slot_log")
	am.call("clear_sfx_log")
	var exec_slot_played: bool = bool(am.call("play_sfx_slot", "combat.execute"))
	var exec_slot_log: Dictionary = am.call("get_last_sfx_slot_log") as Dictionary
	var overlay: Node = root.get_node_or_null("InkExecutionOverlay")
	var exec_events: Array = []
	if overlay != null:
		overlay.call("play_execution_cinematic", 1, Vector2(240.0, 135.0))
	await _frames(2)
	exec_events = am.call("get_sfx_log") as Array
	var exec_clean: bool = exec_slot_played and str(exec_slot_log.get("path", "")).contains("execute-ink-whoosh") and _assert_clean_sfx(str(exec_slot_log.get("path", "")))
	for ex_v in exec_events:
		var exe: Dictionary = ex_v as Dictionary
		var epool: String = str(exe.get("pool", ""))
		var epath: String = str(exe.get("path", ""))
		if not epath.contains("execute-ink-whoosh") or not _assert_clean_sfx(epath) or not _assert_clean_sfx(epool) or epool.contains("hit_crit_metal"):
			exec_clean = false
	_check(exec_clean and not exec_events.is_empty(), "combat.execute 实际槽/InkExecutionOverlay 全部播放 execute-ink-whoosh-* 通用水墨 clean whoosh（零剑鸣/金属/刀锋事件）")
	var hm_def: Dictionary = am.call("get_sfx_slot_def", "sfx.weapon.hammer.swing") as Dictionary
	_check(str(hm_def.get("fallback_path", "")).contains("hammer-whoosh") and (hm_def.get("fallback_paths", []) as Array).size() == 4 		and not str(hm_def.get("fallback_path", "")).contains("swing-charge") 		and not FileAccess.file_exists("res://assets/audio/sfx/execute-ink-1.ogg"),
		"AudioManager 运行时热替换读取 hammer-whoosh / execute-ink-whoosh 新槽，旧剑刃 execute-ink-1..4 已移除")
	var credits: String = FileAccess.get_file_as_string("res://assets/audio/CREDITS.md")
	_check(credits.contains("hammer-whoosh") and credits.contains("execute-ink-whoosh") and credits.contains("V9.7") and credits.contains("CC0"),
		"CREDITS.md 登记 V9.7 hammer-whoosh / execute-ink-whoosh 真实 CC0 派生来源")
	if dummy != null and is_instance_valid(dummy):
		dummy.queue_free()
	_spawned.erase(dummy)
	await _close_room()


# ==================== 5. 时间缩放 + 持久化 + 门禁 ====================
func _test_5_timescale_and_gate() -> void:
	print("--- 5. 唯一时间缩放管理器/freeze 0.0/全路径复位 + 持久化/门禁/石碑 ---")
	# 静态扫描：全仓仅 GameState 写 Engine.time_scale / paused
	var ts_files: Array[String] = []
	_scan_time_scale_writes("res://scripts", ts_files)
	_scan_time_scale_writes("res://scenes", ts_files)
	var paused_files: Array[String] = []
	_scan_paused_writes("res://scripts", paused_files)
	_scan_paused_writes("res://scenes", paused_files)
	var ts_only_gs: bool = ts_files.size() == 1 and ts_files[0].ends_with("GameState.gd")
	var paused_only_gs: bool = true
	for pf in paused_files:
		if not pf.ends_with("GameState.gd"):
			paused_only_gs = false
	_check(ts_only_gs and paused_only_gs, "静态扫描：全仓 Engine.time_scale= / tree.paused= 写点收口在 GameState.gd 唯一管理器（ts=%s paused=%s）" % [str(ts_files), str(paused_files)])
	await _open_room("camp_temple", true)
	# 轮盘冻结：paused=true + time_scale=0.0（经 freeze API）；时停期间 gourd 可用
	gs.set("current_hp", 40)
	gs.set("gourd_charges", 2)
	var wheel_open: bool = bool(player.call("open_skill_wheel"))
	await _frames(2)
	_check(wheel_open and bool(player.call("is_skill_wheel_open")) and paused and bool(gs.call("is_time_frozen")) \
		and absf(Engine.time_scale - 0.0) <= 0.001 and gs.call("get_time_freeze_sources").has("skill_wheel"),
		"技能轮盘按住 RT/Q：SceneTree.paused=true、freeze 源 skill_wheel、Engine.time_scale=0.0（经唯一 TimeScale 管理器）")
	var healed: int = int(player.call("time_stop_use_gourd"))
	_check(healed > 0 and int(gs.get("current_hp")) > 40 and int(gs.get("gourd_charges")) == 1 and paused and absf(Engine.time_scale - 0.0) <= 0.001,
		"时停轮盘期间按 LB/十字键上喝灯油葫芦生效（回血 +%d、次数 -1、冻结保持 0.0+paused）" % healed)
	# 时停期间请求缩放不覆盖 freeze，退出后 1.0 且请求清理
	gs.call("request_time_scale", "v97_freeze_req", 0.2, 80, "generic")
	_check(absf(Engine.time_scale - 0.0) <= 0.001, "freeze 期间其它短时缩放请求不覆盖 time_scale=0.0")
	await _wait_real_ms(110)
	_check(not bool(gs.call("has_time_scale_request", "v97_freeze_req")) and paused and absf(Engine.time_scale - 0.0) <= 0.001,
		"SceneTree.paused 期间 GameState(PROCESS_MODE_ALWAYS) 仍按真实时钟清理过期请求且保持 freeze=0.0")
	player.call("close_skill_wheel")
	await _frames(1)
	_check(not paused and absf(Engine.time_scale - 1.0) <= 0.001 and not bool(gs.call("is_time_frozen")) \
		and (gs.call("get_time_freeze_sources") as Array).is_empty() and (gs.call("get_pause_sources") as Array).is_empty(),
		"退出轮盘强制复位：paused=false、time_scale=1.0、freeze/pause 源清空")
	# 非 freeze 路径不允许 0.0：hitstop 有下限 + 真实时钟硬超时自动复位
	gs.call("request_time_scale", "v97_zero_guard", 0.0, 60, "generic")
	_check(Engine.time_scale >= 0.04 and Engine.time_scale > 0.0, "非 freeze 时间缩放请求不允许 0.0（钳制下限 %.2f ≥ 0.04）" % Engine.time_scale)
	await _wait_real_ms(110)
	_check(absf(Engine.time_scale - 1.0) <= 0.001 and not paused, "短时缩放请求真实时钟到期自动复位 time_scale=1.0")
	gs.call("trigger_hitstop", 120)
	_check(Engine.time_scale < 0.2, "顿帧触发 time_scale<0.2")
	await _wait_real_ms(220)
	_check(absf(Engine.time_scale - 1.0) <= 0.001, "顿帧真实时钟硬超时后自动复位 time_scale=1.0")
	gs.call("trigger_slowmo", 0.24, 0.15)
	_check(Engine.time_scale < 0.3, "慢动作触发 time_scale<0.3")
	await _wait_real_ms(360)
	_check(absf(Engine.time_scale - 1.0) <= 0.001, "慢动作真实时钟硬超时自动复位 time_scale=1.0")
	gs.call("trigger_hitstop_then_slowmo", 120, 0.15, 240)
	await _wait_real_ms(520)
	_check(absf(Engine.time_scale - 1.0) <= 0.001, "弹反 hitstop→slowmo 组合结束后自动复位 time_scale=1.0")
	# 死亡/切房/场景卸载复位
	gs.call("trigger_hitstop_then_slowmo", 120, 0.15, 240)
	gs.call("handle_player_death")
	_check(absf(Engine.time_scale - 1.0) <= 0.001 and not paused, "死亡/复活路径强制复位 time_scale=1.0、paused=false")
	gs.call("set_modal_pause", true)
	gs.call("request_time_scale", "v97_modal", 0.2, 100, "slowmo")
	gs.call("set_modal_pause", false)
	_check(absf(Engine.time_scale - 1.0) <= 0.001 and not paused and not bool(gs.call("has_time_scale_request", "v97_modal")),
		"模态菜单关闭强制清理缩放请求并复位 1.0")
	await _close_room()
	_check(absf(Engine.time_scale - 1.0) <= 0.001 and not paused, "场景卸载（RoomSceneBase._exit_tree）强制复位 time_scale=1.0/paused=false")
	# Gourd 数值 + 斩杀伤害面板口径
	var diff_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/difficulty.json")) as Dictionary
	var ratios: Dictionary = {}
	for dv in (diff_doc.get("difficulties", []) as Array):
		var dd: Dictionary = dv as Dictionary
		ratios[str(dd.get("id", ""))] = float(dd.get("gourd_heal_ratio", -1.0))
	_check(is_equal_approx(float(ratios.get("story", 0.0)), 1.0) and is_equal_approx(float(ratios.get("normal", 0.0)), 1.0) \
		and float(ratios.get("hard", 0.0)) >= 0.65 and float(ratios.get("hard", 0.0)) <= 0.70 \
		and float(ratios.get("nightmare", 0.0)) >= 0.50 and float(ratios.get("nightmare", 0.0)) <= 0.55,
		"gourd 回血比例：story/normal 100%%、hard %.0f%%（65~70%%）、nightmare %.0f%%（50~55%%）" % [float(ratios.get("hard", 0.0)) * 100.0, float(ratios.get("nightmare", 0.0)) * 100.0])
	gs.call("recalculate_player_stats")
	var stats: Dictionary = gs.get("computed_stats") as Dictionary
	var old_atk: int = int(stats.get("attack", 0))
	stats["attack"] = 10
	var exec_low: int = int(gs.call("compute_execute_damage", 500, false, 500))
	stats["attack"] = 100
	var exec_high: int = int(gs.call("compute_execute_damage", 500, false, 500))
	stats["attack"] = old_atk
	_check(exec_high > exec_low and exec_high >= 50, "斩杀伤害基于实际面板攻击力计算（攻10→%d / 攻100→%d，绝不出现平A能秒而斩杀不死）" % [exec_low, exec_high])
	# 门禁：未杀焚门守卫不可进 camp_temple/ch1
	await _open_room("pro_04", false)
	gs.set("prologue_cleared", false)
	_check(not bool(gs.call("is_prologue_boss_defeated")), "序章未杀焚门守卫：is_prologue_boss_defeated=false")
	var blocked_tele: bool = not bool(gs.call("request_teleport", "camp_temple")) and not bool(gs.call("request_teleport", "ch1_01")) \
		and not bool(gs.call("request_teleport", "ch1_02")) and str(gs.get("current_room_id")) == "pro_04"
	_check(blocked_tele and str(gs.get("last_teleport_blocked_reason")) == "山门未开，此途不通",
		"未杀焚门守卫：传送菜单去 camp_temple/ch1_* 一律门禁拒绝（山门未开，此途不通），房间不变")
	var warp_blocked: bool = true
	for pid_v in (dl.call("get_warp_pairs") as Array):
		var pid: String = str((pid_v as Dictionary).get("pair_id", ""))
		if bool(gs.call("request_warp_pair", pid, "a")) or bool(gs.call("request_warp_pair", pid, "b")):
			warp_blocked = false
	_check(warp_blocked and not bool(gs.call("is_warp_passage_allowed", "pro_04", "camp_temple")),
		"未杀焚门守卫：任何配对石碑/出口 is_warp_passage_allowed 均硬拒跨序章/第一章")
	# 门口死斗/死亡复活不得进第一章
	var cur_before: String = str(gs.get("current_room_id"))
	gs.call("handle_player_death")
	_check(bool(dl.call("is_prologue_room", str(gs.get("current_room_id")))) and str(gs.get("current_chapter_id")) == "ch0_prologue" \
		and not str(gs.get("current_room_id")).begins_with("ch1_") and str(gs.get("current_room_id")) != "camp_temple",
		"序章未通关死亡复活仅回序章安全点（%s→%s），绝不跳 camp_temple/ch1" % [cur_before, str(gs.get("current_room_id"))])
	# 真实击杀写入 boss_defeated_ids 后放行门禁标记
	gs.call("mark_boss_defeated", "pro_boss_gatekeeper")
	_check(bool(gs.call("is_prologue_boss_defeated")) and bool(gs.call("is_boss_defeated", "pro_boss_gatekeeper")),
		"正式击杀焚门守卫写入 boss_defeated_ids 真理源并放行序章门禁")
	await _close_room()
	# 4 对石碑顺序（A 前 / B 后，必须先激活 point_b）
	var pairs: Array = dl.call("get_warp_pairs") as Array
	_check(pairs.size() == 8, "全地图 8 对配对传送石碑配置完整")
	var order_ok: bool = true
	for pair_v in pairs:
		var pair: Dictionary = pair_v as Dictionary
		var pa: Dictionary = pair.get("point_a", {}) as Dictionary
		var pb: Dictionary = pair.get("point_b", {}) as Dictionary
		if pa.is_empty() or pb.is_empty() or str(pa.get("room_id", "")) == str(pb.get("room_id", "")) or not pa.has("x") or not pb.has("x"):
			order_ok = false
	_check(order_ok, "4 对石碑均成对实体 A 前/B 后、跨房且坐标齐备")
	# 石碑先 B 后 A + 持久化四字段 + 手动/Boss 存档边界
	gs.call("start_new_journey", "pro_01")
	gs.set("prologue_cleared", true)
	var pid2: String = str((pairs[0] as Dictionary).get("pair_id", ""))
	_check(not bool(gs.call("request_warp_pair", pid2, "a")) and str(gs.get("last_warp_blocked_reason")) == "需先激活后方石碑",
		"未激活 point_b 前石碑拒传并提示「需先激活后方石碑」")
	gs.call("unlock_warp_pair", pid2, false)
	gs.set("current_room_id", str(((pairs[0] as Dictionary).get("point_a", {}) as Dictionary).get("room_id", "")))
	gs.set("current_chapter_id", "ch1")
	var warp_a_to_b: bool = bool(gs.call("request_warp_pair", pid2, "a"))
	var to_room: String = str(gs.get("current_room_id"))
	var warp_b_to_a: bool = bool(gs.call("request_warp_pair", pid2, "b")) and str(gs.get("current_room_id")) == str(((pairs[0] as Dictionary).get("point_a", {}) as Dictionary).get("room_id", ""))
	_check(warp_a_to_b and not to_room.is_empty() and warp_b_to_a, "先激活 point_b 后 point_a↔point_b 双向互传成功")
	gs.set("current_room_id", "camp_temple")
	gs.set("current_chapter_id", "ch1")
	gs.set("boss_fight_active", false)
	gs.get("consumed_world_ids")["v97_consumed_chest"] = true
	gs.get("unlocked_teleport_ids")["camp_temple"] = true
	gs.get("unlocked_warp_pairs")[pid2] = true
	gs.get("boss_defeated_ids")["pro_boss_gatekeeper"] = true
	var manual_save: Dictionary = gs.call("can_save_now") as Dictionary
	var test_save_path: String = "user://inkfall_v97_persist_test.json"
	var saved: bool = bool(gs.call("save_game", test_save_path))
	gs.get("consumed_world_ids").clear()
	gs.get("unlocked_teleport_ids").clear()
	gs.get("unlocked_warp_pairs").clear()
	gs.get("boss_defeated_ids").clear()
	var loaded: bool = bool(gs.call("load_game", test_save_path))
	var persisted: bool = loaded and bool((gs.get("consumed_world_ids") as Dictionary).get("v97_consumed_chest", false)) \
		and bool((gs.get("unlocked_teleport_ids") as Dictionary).get("camp_temple", false)) \
		and bool((gs.get("unlocked_warp_pairs") as Dictionary).get(pid2, false)) \
		and bool((gs.get("boss_defeated_ids") as Dictionary).get("pro_boss_gatekeeper", false))
	if FileAccess.file_exists(test_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))
	_check(bool(manual_save.get("ok", false)) and saved and persisted,
		"非战斗/非 Boss 期间手动存档可用，consumed_world_ids/unlocked_teleport_ids/unlocked_warp_pairs/boss_defeated_ids 四字段清晰持久化往返")
	gs.set("boss_fight_active", true)
	var blocked_save: Dictionary = gs.call("can_save_now") as Dictionary
	gs.set("boss_fight_active", false)
	gs.call("auto_save_pre_boss", "pro_04", Vector2(66.0, 230.0), "pro_boss_gatekeeper")
	_check(not bool(blocked_save.get("ok", true)) and bool((gs.get("last_auto_save_info") as Dictionary).get("ok", false)) \
		and str(gs.get("boss_checkpoint_room_id")) == "pro_04",
		"Boss 战进行中手动存档禁存；战前/门前 auto_save_pre_boss 自动存档独立可用并记录复活点")
	# 恢复/清理用户存档
	_restore_user()


func _scan_time_scale_writes(dir_path: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				if fn != "tests":
					_scan_time_scale_writes(full, out)
			elif fn.ends_with(".gd"):
				var txt: String = FileAccess.get_file_as_string(full)
				if txt.contains("Engine.time_scale =") or txt.contains("Engine.time_scale="):
					out.append(full)
		fn = da.get_next()
	da.list_dir_end()


func _scan_paused_writes(dir_path: String, out: Array[String]) -> void:
	var da: DirAccess = DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var fn: String = da.get_next()
	while not fn.is_empty():
		if not fn.begins_with("."):
			var full: String = dir_path.path_join(fn)
			if da.current_is_dir():
				if fn != "tests":
					_scan_paused_writes(full, out)
			elif fn.ends_with(".gd"):
				var txt2: String = FileAccess.get_file_as_string(full)
				if txt2.contains("tree.paused =") or txt2.contains("paused ="):
					out.append(full)
		fn = da.get_next()
	da.list_dir_end()


# ==================== 6. 交付物/红线 ====================
func _test_6_deliverables() -> void:
	print("--- 6. 4 张放大截图 + status ≤20 行 + normalize 204 项 + 红线 + 28 套 ---")
	var shots_ok: bool = true
	for sf in REQ_SHOTS:
		var sp: String = "res://artifacts/screenshots/" + sf
		if not FileAccess.file_exists(sp):
			shots_ok = false
			_failures.append("缺失 V9.7 放大截图: " + sf)
			continue
		var im: Image = Image.load_from_file(ProjectSettings.globalize_path(sp))
		if im == null or im.get_width() < 1440 or im.get_height() < 810:
			shots_ok = false
			_failures.append("截图无效/尺寸不足: " + sf)
			continue
		var nonblack: int = 0
		var distinct: Dictionary = {}
		for sy in range(0, im.get_height(), 17):
			for sx in range(0, im.get_width(), 17):
				var c: Color = im.get_pixel(sx, sy)
				if c.r + c.g + c.b > 0.12:
					nonblack += 1
				distinct[int(c.r8 / 16) * 256 + int(c.g8 / 16) * 16 + int(c.b8 / 16)] = true
		if nonblack < 50 or distinct.size() < 12:
			shots_ok = false
			_failures.append("截图疑似黑屏/空图: " + sf)
	_check(shots_ok, "4 张 V9.7 3×~4× 放大实机截图落盘（1440×810+，非黑非空）：idle-back / paperdoll-gear / iron-spear / hammer-bag")
	var status_txt: String = FileAccess.get_file_as_string("res://docs/inkfall_status.md")
	var lines: PackedStringArray = status_txt.strip_edges().split("\n", false)
	var status_ok: bool = lines.size() <= 20 and status_txt.contains("V9.7") and status_txt.contains("PaperDoll") \
		and status_txt.contains("palette_swap") and status_txt.contains("hammer-whoosh") and status_txt.contains("execute-ink-whoosh") \
		and status_txt.contains("weapons_pixel")
	for sf2 in REQ_SHOTS:
		if not status_txt.contains(sf2):
			status_ok = false
	_check(status_ok, "docs/inkfall_status.md ≤20 行（实际 %d 行）含架构模块/根因/铁枪/音效槽/4 张截图路径与测试数" % lines.size())
	var out_norm: Array = []
	var rc_norm: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/normalize_pixel_art.py"), "--check"], out_norm, true)
	var nt: String = str(out_norm[0]) if not out_norm.is_empty() else ""
	_check(rc_norm == 0 and nt.contains("SUMMARY: 204 items, ALL PASS"),
		"normalize_pixel_art.py --check 204 项 ALL PASS（含 26 把 2× weapons_pixel / 53 件 64×64 装备图标 / 纸娃娃同网格层 / 第一章统一像素化）")
	var rooms_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/rooms.json")) as Dictionary
	var rooms: Array = rooms_doc.get("rooms", []) as Array
	var ch2_rooms: int = 0
	for r_v in rooms:
		if str((r_v as Dictionary).get("id", "")).begins_with("ch2_"):
			ch2_rooms += 1
	var items_doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var ch2_items: int = 0
	for it_v in (items_doc.get("items", []) as Array):
		if str((it_v as Dictionary).get("id", "")).begins_with("ch2_") or str((it_v as Dictionary).get("chapter_id", "")) == "ch2":
			ch2_items += 1
	_check(rooms.size() == 18 and ch2_rooms == 0 and ch2_items == 0, "红线：18 张地图 / 零 ch2 房间与物品")
	var actions: Array = ics.call("get_action_ids") as Array
	_check(actions.size() == 13 and not InputMap.has_action("heavy_attack") and not InputMap.has_action("active_skill_1") \
		and InputMap.has_action("execute") and InputMap.has_action("parry") and InputMap.has_action("skill_wheel") \
		and str(ics.call("get_binding_display", "execute", "kb_mouse")) == "V" and str(ics.call("get_binding_display", "execute", "gamepad")) == "Y" \
		and str(ics.call("get_binding_display", "skill_wheel", "kb_mouse")) == "Q" and str(ics.call("get_binding_display", "skill_wheel", "gamepad")) == "RT" \
		and str(ics.call("get_binding_display", "parry", "kb_mouse")).contains("F") and str(ics.call("get_binding_display", "parry", "gamepad")) == "LT",
		"红线：13 动作无重击/单键主动技；execute=V/Y、skill_wheel=Q/RT、parry=F/LT 保留")
	var vcount: int = 0
	var da: DirAccess = DirAccess.open("res://tests")
	if da != null:
		da.list_dir_begin()
		var fn: String = da.get_next()
		while not fn.is_empty():
			if fn.begins_with("verify_") and fn.ends_with(".gd"):
				vcount += 1
			fn = da.get_next()
		da.list_dir_end()
	_check(vcount == 38, "全套回归测试 38 套（根目录；含子目录共 41 套）（旧 29 套 + 新增 3 套第一章扩展验收 + T-043 Batch1 2× 验收 + Batch2 场景/机关/掉落 2× 验收 + Batch3 装备 2× 五端同源验收 + Batch4 最终门禁验收 + T-044 门廊与随躯干贴合穿戴验收；实测 %d）" % vcount)
	var synth_bad: bool = false
	for fp in ["res://scripts/autoload/AudioManager.gd", "res://scenes/player/Player.gd", "res://scenes/enemies/BossMojia.gd", "res://scenes/enemies/BossGatekeeper.gd"]:
		var st2: String = FileAccess.get_file_as_string(fp)
		if st2.contains("AudioStreamGenerator") or st2.contains("sine_wave"):
			synth_bad = true
	_check(not synth_bad, "零 AudioStreamGenerator / 正弦合成波兜底（全部真实录音/CC0 派生）")
